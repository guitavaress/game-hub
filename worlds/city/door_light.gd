class_name DoorLight
extends OmniLight3D
## A LUZ DA PORTA MAIS PERTO (Fase 27.12): à noite, a fachada dos prédios da grade é preta, e o
## amigo parado na porta e os retratos do rastro sumiam nela. É uma luz só para a cidade inteira:
## ela fica na porta de prédio mais perto do jogador, e apaga antes de mudar de porta.
## A vila não usa: cada casa dela já tem os seus lampiões. Sai junto com o último prédio da grade.

## Até onde ela procura uma porta (m), e de quanto em quanto tempo (s).
const REACH: float = 16.0
const LOOK_EVERY: float = 0.4
## Na frente da porta, acima da cabeça de quem está nela.
const PLACE: Vector3 = Vector3(0.0, 2.7, 2.3)
const ENERGY: float = 5.0
const RANGE: float = 7.5
const FADE_SECONDS: float = 0.5
## Luz quente nas portas dos bairros antigos (Fase 28.7): conversa com os
## lampiões do centro e deixa a roupa e os retratos com tom natural.
const WARM_COLOR: Color = Color(1.0, 0.74, 0.44)

var _building: CityBuilding
var _night: float = 0.0
## 0..1: quanto ela está acesa nesta porta.
var _on: float = 0.0
## Outra porta ficou mais perto (ou nenhuma): ela apaga aqui primeiro.
var _leaving: bool = false
var _wait: float = 0.0


func _ready() -> void:
	omni_range = RANGE
	omni_attenuation = 1.2
	shadow_enabled = false
	add_to_group(&"city_night")
	set_night(0.0)


## 0 = dia, 1 = noite (o mesmo passo do néon das fachadas). De dia ela nem procura.
func set_night(night: float) -> void:
	_night = smoothstep(0.15, 0.85, night)
	set_process(_night > 0.0)
	_apply()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = LOOK_EVERY
		_look_around()
	_on = move_toward(_on, 0.0 if _leaving else 1.0, delta / FADE_SECONDS)
	_apply()


func _look_around() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var nearest := _nearest_to(player.global_position) if player != null else null
	# O prédio pode ter saído da cidade (a biblioteca mudou): não há o que apagar.
	if _on == 0.0 or not is_instance_valid(_building):
		_on = 0.0
		_building = nearest
		if nearest != null:
			global_transform = nearest.portal.global_transform * Transform3D(Basis.IDENTITY, PLACE)
			light_color = WARM_COLOR
	_leaving = nearest == null or nearest != _building


func _nearest_to(spot: Vector3) -> CityBuilding:
	var nearest: CityBuilding = null
	var best := REACH
	for node: Node in get_tree().get_nodes_in_group(&"game_portal"):
		var building := node.get_parent() as CityBuilding
		if building == null:
			continue
		var away := building.portal.global_position.distance_to(spot)
		if away < best:
			best = away
			nearest = building
	return nearest


func _apply() -> void:
	light_energy = ENERGY * _night * _on
	visible = light_energy > 0.0
