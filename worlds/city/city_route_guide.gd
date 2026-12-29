class_name CityRouteGuide
extends Node3D
## Faixa de luz no chão até a porta de um jogo (busca com Tab).
##
## A rota segue os CAMINHOS da estrela (CenterWays): do jogador até o mais perto, por eles
## até a rua da porta, e dali até a porta. No caminho, uma mancha de luz de 1 x 2 m a cada
## 2 m, na cor do bairro, projetada no chão (Decal). As manchas acendem em onda, a partir do
## jogador. A faixa some quando o jogador chega na porta, quando ele volta de um jogo ou
## depois de 60 s (mais, se a rota for longa).
##
## O bairro com lugar próprio (26.9) tem um caminho dele: a cidade entrega o
## VillageRoute em "village" e os caminhos da montanha em "ways".
##
## A busca não conhece a cidade: ela chama show_route() em quem estiver no
## grupo "route_guide". Cada mundo pode ter o seu guia (ou nenhum).

## O destino mudou: acendeu uma faixa nova ou a faixa apagou (a bússola e os
## mapas escutam).
signal route_changed

const MARK_SIZE: Vector2 = Vector2(1.0, 2.0)
const MARK_SPACING: float = 2.0
const MARK_ENERGY: float = 2.5
## A onda de acender leva no máximo isto (s), do começo ao fim da faixa.
const WAVE_SECONDS: float = 1.0
const MARK_FADE_SECONDS: float = 0.25
const LIFETIME_SECONDS: float = 60.0
## Numa rota longa, a faixa dura o tempo de andar até lá, com esta folga.
const LIFETIME_SLACK: float = 1.5
## Chegou: a faixa some quando o jogador fica a menos disto (m) da porta.
const ARRIVAL_DISTANCE: float = 3.0
## O desvio de um obstáculo: quanto para o lado se tenta (m), quanto se anda ao lado dele
## (m; 0 = é fino), quantos por trecho, o menor trecho que se confere (m) e o corpo que
## precisa passar.
const DODGE_REACHES: Array[float] = [1.0, 1.5, 2.2, 3.0, 4.5, 6.0, 8.0]
const DODGE_DEPTHS: Array[float] = [0.0, 3.0, 6.0, 9.0]
const DODGE_MAX: int = 10
const DODGE_MIN_LENGTH: float = 3.0
const BODY_RADIUS: float = 0.4
## Quem sai encostado em alguma coisa: até onde, e de quanto em quanto, se procura o chão livre (m).
const LEAN_MAX: float = 1.0
const LEAN_STEP: float = 0.25
const BODY_HEIGHT: float = 1.4
const BODY_MIDDLE: float = 0.95

## A rede de caminhos da cidade.
var streets: CenterWays
## O caminho da vila (null = nenhum bairro tem lugar próprio).
var village: VillageRoute
## Quem diz os caminhos depois da vila, a cada rota (a montanha se refaz e a casa muda
## de endereço): devolve [a trilha, o caminho da cabana], vazios se não existem.
var ways: Callable

var _marks: Array[Decal] = []
var _target: Vector3
var _target_color: Color = Color.WHITE
var _player: Node3D
var _started_ms: int = 0
var _lifetime: float = LIFETIME_SECONDS
var _mark_texture: Texture2D


func _ready() -> void:
	add_to_group("route_guide")
	_mark_texture = _make_mark_texture()
	# Quem volta de um jogo reaparece na porta dele: a faixa de antes não vale mais.
	GameLauncher.session_ended.connect(_on_session_ended)
	set_process(false)


func _on_session_ended(_app_id: int, _source: Node, _success: bool, _message: String) -> void:
	if has_route():
		clear_route()


## Acende a faixa do jogador até a porta do portal. Devolve o tamanho da rota (m).
func show_route(player: Node3D, portal: GamePortal) -> float:
	return show_route_to(player, portal.global_transform,
			GameCategories.get_neon_color(GameCategories.get_category_id(portal.app_id)))


## A mesma faixa até um lugar que não é a porta de um jogo (o castelo): a origem no
## chão, o +Z para fora. A faixa dura ao menos "seconds" (27.10: quanto o amigo espera).
func show_route_to(player: Node3D, door: Transform3D, color: Color, seconds: float = 0.0) -> float:
	clear_route()
	var points := points_to(player.global_position, door)
	var length := 0.0
	var along := MARK_SPACING / 2.0  # a primeira mancha fica um pouco à frente do jogador
	var total := _polyline_length(points)
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var segment := a.distance_to(b)
		if segment < 0.01:
			continue
		var direction := (b - a) / segment
		while along <= length + segment:
			var mark := _add_mark(a + direction * (along - length), direction, color)
			# Onda: acende na ordem da rota.
			_fade_mark(mark, 1.0, WAVE_SECONDS * along / maxf(total, 1.0))
			along += MARK_SPACING
		length += segment
	_target = door.origin
	_lifetime = maxf(maxf(LIFETIME_SECONDS, seconds), total / PlayerMotion.STREET_WALK * LIFETIME_SLACK)
	_target_color = color
	_player = player
	_started_ms = Time.get_ticks_msec()
	set_process(true)
	route_changed.emit()
	return total


## Apaga a faixa (se houver).
func clear_route() -> void:
	for mark in _marks:
		if is_instance_valid(mark):
			mark.queue_free()
	_marks.clear()
	set_process(false)
	route_changed.emit()


func has_route() -> bool:
	return not _marks.is_empty()


## A cor do bairro do destino (só vale com has_route()).
func get_target_color() -> Color:
	return _target_color


## A porta de destino da faixa acesa (só vale com has_route()).
func get_target_position() -> Vector3:
	return _target


func get_mark_count() -> int:
	return _marks.size()


func _process(_delta: float) -> void:
	var arrived := is_instance_valid(_player) \
			and Vector2(_player.global_position.x - _target.x, _player.global_position.z - _target.z).length() < ARRIVAL_DISTANCE
	var expired := (Time.get_ticks_msec() - _started_ms) / 1000.0 > _lifetime
	if arrived or expired:
		_fade_out()


## Os pontos da rota de "from" até a porta do portal.
func route_points(from: Vector3, portal: GamePortal) -> PackedVector3Array:
	return points_to(from, portal.global_transform)


## Os pontos da rota de "from" até uma porta (a origem no chão, o +Z para fora). Na
## cidade, pela rede (CenterWays). Na vila e no largo do portão, pelo caminho deles
## (VillageRoute); de uma para a outra, pela rede até o largo e dali pela curva.
func points_to(from: Vector3, door: Transform3D) -> PackedVector3Array:
	var starts_there := _is_village(from)
	if not starts_there and not _is_village(door.origin):
		return _dodge(streets.between(from, door))
	if ways.is_valid():
		var found: Array[PackedVector3Array] = ways.call()
		village.set_ways(found[0], found[1])
	if starts_there and _is_village(door.origin):
		return _dodge(village.between(from, door))
	# O começo do caminho da vila, de frente para a praça.
	var mouth := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, VillagePlan.PATH_START_Z))
	if starts_there:
		var way_out := village.between(from, mouth)
		way_out.append_array(streets.between(mouth.origin, door).slice(1))
		return _dodge(way_out)
	var points := streets.between(from, mouth)
	# Quem vem do campo pode chegar ao largo antes do começo dele.
	var last := 0
	while last < points.size() - 1 and not village.holds_yard(points[last]):
		last += 1
	var way_in := points.slice(0, last)
	way_in.append_array(village.between(points[last], door))
	return _dodge(way_in)


## O ponto fica na vila, no largo dela ou na montanha?
func _is_village(point: Vector3) -> bool:
	return village != null and (village.holds(point) or village.holds_yard(point))


# --- O que está no meio das ruas e do largo ------------------------------------

## Contorna o que está em pé no meio de um trecho reto (o chafariz, a boca do metrô, um
## pinheiro do largo). Quem diz é a física, e não uma lista de lugares. O último trecho
## acaba na porta, encostado na parede dela: fica como está.
func _dodge(points: PackedVector3Array) -> PackedVector3Array:
	var result := PackedVector3Array([points[0]])
	for i: int in points.size() - 1:
		var b := points[i + 1]
		if i < points.size() - 2:
			for turn: int in DODGE_MAX:
				var around := _way_around(result[-1], b)
				if around.is_empty():
					break
				result.append_array(around)
		result.append(b)
	return result


## Os quatro pontos que contornam a primeira coisa entre "a" e "b" (vazio = nada no
## caminho, trecho curto ou sem jeito).
func _way_around(a: Vector3, b: Vector3) -> PackedVector3Array:
	var length := a.distance_to(b)
	if length < DODGE_MIN_LENGTH:
		return PackedVector3Array()
	var free := _free_share(a, b)
	if free >= 1.0:
		return PackedVector3Array()
	var ahead := (b - a) / length
	var side := ahead.cross(Vector3.UP)
	var hit := length * free
	for reach: float in DODGE_REACHES:
		for depth: float in DODGE_DEPTHS:
			for turn: float in [1.0, -1.0]:
				var before := a + ahead * maxf(hit - reach, 0.0)
				var beside := a + ahead * hit + side * turn * reach
				var beyond := beside + ahead * minf(depth, length - hit)
				var after := a + ahead * minf(hit + depth + reach + 1.0, length)
				if _free_share(before, beside) >= 1.0 and _free_share(beside, beyond) >= 1.0 and _free_share(beyond, after) >= 1.0:
					return PackedVector3Array([before, beside, beyond, after])
	return PackedVector3Array()


## Que parte do trecho (0 a 1) um corpo anda antes de bater em alguma coisa.
func _free_share(a: Vector3, b: Vector3) -> float:
	if a.is_equal_approx(b):
		return 1.0
	# Quem está encostado num tronco ou numa parede: a física não vê nada a partir de um corpo
	# que já toca em algo. Conta-se do primeiro passo livre.
	var from := a
	while _is_solid(from):
		if from.distance_to(a) >= LEAN_MAX or from.is_equal_approx(b):
			return 0.0
		from = from.move_toward(b, LEAN_STEP)
	var query := _body_at(from)
	query.motion = b - from
	var free: float = get_world_3d().direct_space_state.cast_motion(query)[0]
	return 1.0 if free >= 1.0 else a.distance_to(from.lerp(b, free)) / a.distance_to(b)


func _is_solid(point: Vector3) -> bool:
	return not get_world_3d().direct_space_state.intersect_shape(_body_at(point), 1).is_empty()


## O corpo de quem anda, em pé neste ponto.
func _body_at(point: Vector3) -> PhysicsShapeQueryParameters3D:
	var body := CylinderShape3D.new()
	body.radius = BODY_RADIUS
	body.height = BODY_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = 1  # só o mundo
	query.transform.origin = point + Vector3.UP * BODY_MIDDLE
	return query


static func _polyline_length(points: PackedVector3Array) -> float:
	var total := 0.0
	for i in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	return total


## Uma mancha de luz projetada no chão, comprida no sentido da rota.
func _add_mark(where: Vector3, direction: Vector3, color: Color) -> Decal:
	var mark := Decal.new()
	mark.size = Vector3(MARK_SIZE.x, 2.0, MARK_SIZE.y)
	mark.texture_albedo = _mark_texture
	mark.texture_emission = _mark_texture
	mark.emission_energy = MARK_ENERGY
	mark.modulate = Color(color, 0.0)
	mark.albedo_mix = 1.0
	mark.cull_mask = 1  # só o mundo (camada 1)
	add_child(mark)
	mark.global_position = where + Vector3.UP * 0.5
	mark.rotation.y = atan2(direction.x, direction.z)
	_marks.append(mark)
	return mark


func _fade_mark(mark: Decal, alpha: float, delay: float) -> void:
	var tween := mark.create_tween()
	tween.tween_interval(delay)
	tween.tween_property(mark, "modulate:a", alpha, MARK_FADE_SECONDS)


func _fade_out() -> void:
	set_process(false)
	var marks: Array[Decal] = _marks.duplicate()
	_marks.clear()
	for mark in marks:
		if is_instance_valid(mark):
			var tween := mark.create_tween()
			tween.tween_property(mark, "modulate:a", 0.0, MARK_FADE_SECONDS * 2.0)
			tween.tween_callback(mark.queue_free)
	route_changed.emit()


## Textura da mancha: um retângulo de pontas arredondadas com borda suave.
static func _make_mark_texture() -> Texture2D:
	var image := Image.create(32, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 32:
			# Distância até a "cápsula" (0 dentro, cresce para fora).
			var px := (x + 0.5) / 32.0 * 2.0 - 1.0
			var py := (y + 0.5) / 64.0 * 2.0 - 1.0
			var dy := maxf(absf(py) - 0.5, 0.0) * 2.0
			var distance := sqrt(px * px + dy * dy)
			var alpha := 1.0 - smoothstep(0.55, 1.0, distance)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(image)
