class_name AvatarFace
extends Timer
## O ROSTO (Fase 25.5): pisca sozinho e mexe a boca com a voz (set_voice_level). As formas de
## cada personagem vêm do catálogo (AvatarCharacter.face_shapes); sem elas, nada acontece.
## Só o AvatarBody conhece esta peça.
##
## A voz que é LUZ (Fase 25.6): quem o catálogo diz (AvatarCharacter.voice_light) acende essa
## parte da pintura, no lugar da boca. O material é dividido entre os corpos: quem fala ganha uma
## cópia só dele, que sai quando a voz acaba. Com outro material na malha (um holograma, um
## acabamento) ou sem cabeça, não acende, e não é erro.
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
## A luz da voz: a cor e a força no grito. Abaixo de 1, o brilho do céu (glow) não a espalha.
const LIGHT_COLOR: Color = Color(0.35, 0.75, 1.0)
const LIGHT_MAX: float = 0.5

var body: AvatarBody

## Expressão → [[malha, número da forma], ...].
var _shapes: Dictionary[String, Array] = {}
## Há quanto tempo (s) a piscada de agora começou (-1 = olho aberto).
var _blink_at: float = -1.0
var _again: bool = false
var _voice: float = 0.0
## A abertura da boca, ou a força da luz (0 a MOUTH_MAX).
var _mouth: float = 0.0
## A máscara da luz ("" = a voz não é luz), as malhas que a podem levar e, aceso, o que cada
## uma ganhou: [[malha, cópia do material], ...].
var _light_path: String = ""
var _light_meshes: Array[MeshInstance3D] = []
var _lit: Array[Array] = []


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
		if not character.voice_light.is_empty() and not body.is_head_hidden():
			_light_path = character.voice_light
			_light_meshes.assign(meshes)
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
	_shine(0.0)
	_light_path = ""
	_light_meshes.clear()


## A força da voz (0 a 1), a cada quadro de quem fala. Zero fecha a boca aos poucos.
func set_voice_level(level: float) -> void:
	_voice = clampf(level, 0.0, 1.0) if is_finite(level) else 0.0
	if _voice > 0.0 and (_shapes.has("a") or not _light_path.is_empty()) and is_seen():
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
		_shine(_mouth / MOUTH_MAX)
	if _blink_at < 0.0 and _mouth == 0.0:
		set_process(false)


## Acende a parte da voz com esta força (0 a 1); zero devolve o material de antes.
func _shine(strength: float) -> void:
	if strength <= 0.0:
		for pair: Array in _lit:
			var mesh := pair[0] as MeshInstance3D
			if is_instance_valid(mesh) and mesh.get_surface_override_material(0) == pair[1]:
				mesh.set_surface_override_material(0, null)
		_lit.clear()
		return
	if _lit.is_empty() and not _light_path.is_empty():
		_light_up()
	for pair: Array in _lit:
		(pair[1] as BaseMaterial3D).emission_energy_multiplier = strength * LIGHT_MAX


## A cópia do material, só para este corpo. Só sobre o original do modelo.
func _light_up() -> void:
	var mask := load(_light_path) as Texture2D
	if mask == null:
		return
	for mesh in _light_meshes:
		if not is_instance_valid(mesh) or mesh.material_override != null or mesh.get_surface_override_material(0) != null:
			continue
		var original := mesh.mesh.surface_get_material(0) as BaseMaterial3D
		if original == null:
			continue
		var copy := original.duplicate() as BaseMaterial3D
		copy.emission_enabled = true
		copy.emission = LIGHT_COLOR
		# Multiplica: onde a máscara é preta, nada acende.
		copy.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		copy.emission_texture = mask
		mesh.set_surface_override_material(0, copy)
		_lit.append([mesh, copy])


func _show(expression: String, weight: float) -> void:
	for shape: Array in _shapes.get(expression, []):
		if is_instance_valid(shape[0]):
			(shape[0] as MeshInstance3D).set_blend_shape_value(shape[1], weight)
