class_name AvatarFace
extends Timer
## O ROSTO (Fase 25.5): pisca sozinho e mexe a boca com a voz (set_voice_level). As formas de
## cada personagem vêm do catálogo (AvatarCharacter.face_shapes); sem elas, nada acontece.
## Só o AvatarBody conhece esta peça.
##
## A espera entre duas piscadas é o próprio Timer: nela o rosto não roda código nenhum. Na
## hora de piscar, ele pergunta se alguém o vê; longe ou fora da câmera, só marca a próxima.

## De quanto em quanto tempo (s) pisca. O sorteio é de cada rosto: ninguém pisca em compasso.
const WAIT: Vector2 = Vector2(3.0, 6.0)
## O piscar (s): fechar, ficar fechado e abrir.
const CLOSE: float = 0.05
const HOLD: float = 0.035
const OPEN: float = 0.075
## A chance de piscar duas vezes seguidas, e a pausa (s) entre as duas.
const TWICE: float = 0.2
const TWICE_GAP: float = 0.12
## O teto da boca (em 100% ela exagera), e em quanto tempo (s) ela abre e fecha.
const MOUTH_MAX: float = 0.6
const MOUTH_OPENS: float = 0.04
const MOUTH_CLOSES: float = 0.09
## Mais longe que isto (m) da câmera, o rosto para. A menos de BESIDE, ele vale mesmo fora do
## quadro: é o seu corpo, que só o espelho mostra.
const SEEN: float = 12.0
const BESIDE: float = 3.0

var body: AvatarBody

## Expressão → [[malha, número da forma], ...].
var _shapes: Dictionary[String, Array] = {}
## Há quanto tempo (s) a piscada de agora começou (-1 = olho aberto).
var _blink_at: float = -1.0
var _again: bool = false
var _voice: float = 0.0
var _mouth: float = 0.0


func _init() -> void:
	one_shot = true
	timeout.connect(_on_due)
	set_process(false)


func _enter_tree() -> void:
	if is_stopped():
		_wait_first()


## O corpo vestiu um modelo, ou escondeu ou mostrou a cabeça: acha as formas de novo e recomeça
## de olho aberto e boca fechada. A malha sem cabeça não tem forma nenhuma, e o rosto para.
func setup(meshes: Array[MeshInstance3D], character: AvatarCharacter) -> void:
	rest()
	if character != null:
		for expression in character.face_shapes:
			for mesh in meshes:
				for shape in character.face_shapes[expression]:
					var index := mesh.find_blend_shape_by_name(shape)
					if index >= 0:
						_shapes.get_or_add(expression, []).append([mesh, index])
	_wait_first()


func _wait_first() -> void:
	if _shapes.has("blink") and is_inside_tree():
		start(randf_range(0.5, WAIT.y))


## Olho aberto, boca fechada, e esquece as formas. O corpo chama antes de trocar a malha.
func rest() -> void:
	stop()
	set_process(false)
	_blink_at = -1.0
	_again = false
	_mouth = 0.0
	_show("blink", 0.0)
	_show("a", 0.0)
	_shapes.clear()


## A força da voz (0 a 1), a cada quadro de quem fala. Zero fecha a boca aos poucos.
func set_voice_level(level: float) -> void:
	_voice = clampf(level, 0.0, 1.0) if is_finite(level) else 0.0
	if _voice > 0.0 and _shapes.has("a") and is_seen():
		set_process(true)


## Alguém vê este rosto? O detalhe do corpo manda; no normal, a distância e a câmera.
func is_seen() -> bool:
	if not body.is_visible_in_tree() or body.get_detail() == AvatarBody.Detail.SIMPLE:
		return false
	if body.get_detail() == AvatarBody.Detail.FULL:
		return true
	var camera := body.get_viewport().get_camera_3d()
	if camera == null:
		return false
	var head := body.to_global(Vector3(0.0, body.height * 0.9, 0.0))
	var away := camera.global_position.distance_to(head)
	return away < SEEN and (away < BESIDE or camera.is_position_in_frustum(head))


func _on_due() -> void:
	if is_seen():
		_blink_at = 0.0
		set_process(true)
	else:
		start(randf_range(WAIT.x, WAIT.y))


func _process(delta: float) -> void:
	if _blink_at >= 0.0:
		_blink_at += delta
		_show("blink", minf(smoothstep(0.0, CLOSE, _blink_at), 1.0 - smoothstep(CLOSE + HOLD, CLOSE + HOLD + OPEN, _blink_at)))
		if _blink_at >= CLOSE + HOLD + OPEN:
			_blink_at = -1.0
			_again = not _again and randf() < TWICE
			start(TWICE_GAP if _again else randf_range(WAIT.x, WAIT.y))
	if _voice > 0.0 or _mouth > 0.0:
		var goal := _voice * MOUTH_MAX if is_seen() else 0.0
		_mouth = lerpf(_mouth, goal, 1.0 - exp(-delta / (MOUTH_OPENS if goal > _mouth else MOUTH_CLOSES)))
		if goal == 0.0 and _mouth < 0.005:
			_mouth = 0.0
		_show("a", _mouth)
	if _blink_at < 0.0 and _mouth == 0.0:
		set_process(false)


func _show(expression: String, weight: float) -> void:
	for shape: Array in _shapes.get(expression, []):
		if is_instance_valid(shape[0]):
			(shape[0] as MeshInstance3D).set_blend_shape_value(shape[1], weight)
