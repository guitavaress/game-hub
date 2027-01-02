class_name NamePlate
extends Node3D
## A PLAQUINHA (Fase 25.7): a foto, o nome e o estado de alguém, acima da cabeça.
## A foto fica à esquerda, o nome e o estado à direita, numa placa escura, sempre
## virada para a câmera. Aparece e esmaece pela distância (max_distance).
## Quando uma cobre a outra na tela, a mais longe esmaece.
##
## Ela só recebe o que mostrar, pronto: não sabe o que é amigo, Steam nem encontro.
##   var plate := NamePlate.new()
##   plate.set_text("Ana", "Jogando agora", Color.GREEN)
##   plate.set_photo(textura)  # null = sem foto, só o texto
## A opção "Foto e nome acima dos amigos" (Configurações › Amigos) esconde todas.
##
## A origem deste nó é a base do texto, no meio da placa. Todas as peças nascem
## nesse mesmo ponto e são deslocadas na tela (offset): assim giram juntas.

const NAME_COLOR: Color = Color(0.95, 0.96, 0.98)
const PLATE_COLOR: Color = Color(9.0 / 255.0, 10.0 / 255.0, 13.0 / 255.0, 0.72)
## Folga da placa em volta do texto (m).
const PLATE_PADDING: Vector2 = Vector2(0.06, 0.03)
## Largura máxima do texto (m): o estado quebra a linha, o nome é cortado com "…".
const MAX_WIDTH: float = 1.1
const NAME_FONT_SIZE: int = 56
const NAME_PIXEL: float = 0.0025
const STATE_FONT_SIZE: int = 40
const STATE_PIXEL: float = 0.00225
## Onde o estado pode quebrar a linha, como o AUTOWRAP_WORD_SMART do texto: a
## medida tem de quebrar igual, até numa palavra sem espaço.
const STATE_BREAKS: int = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
## Vão entre o estado e o nome (m).
const LINE_GAP: float = 0.01
## A foto ocupa um quadrado a mais na placa (fração da altura dela), com esta folga (m).
const PHOTO_SIDE: float = 0.8
const PHOTO_INSET: float = 0.015
## O último trecho antes da max_distance (m), em que ela esmaece.
const FADE_DISTANCE: float = 1.0
## Coberta por uma mais perto, a placa fica com esta força (1 = inteira).
const COVERED_ALPHA: float = 0.12
## Quão depressa ela esmaece e volta (força por segundo).
const FADE_SPEED: float = 4.0
## FOLGAS CONTRA O PISCA-PISCA (frações da altura da placa): a outra precisa entrar
## esta folga para cobrir (encostar a borda não conta) e se afastar a mesma folga para
## descobrir. A coberta ainda conta como estando COVERED_BIAS metros mais longe.
const COVER_MARGIN: float = 0.1
const COVERED_BIAS: float = 0.2

const GROUP: StringName = &"name_plate"

## A placa some a partir desta distância da câmera (m).
var max_distance: float = 5.0:
	set(value):
		max_distance = value
		for piece: GeometryInstance3D in get_children():
			piece.visibility_range_end = value
## Falso = ela esmaece e fica apagada, sem cobrir as outras: a pessoa sumiu. (Quem a esconde
## pelas Configurações é o "visible".)
var shown: bool = true
## O tamanho da placa (m), com a foto.
var size: Vector2 = Vector2.ZERO
## Há outra plaquinha mais perto por cima desta?
var covered: bool = false

var _photo_texture: Texture2D
var _alpha: float = 1.0
var _plate: MeshInstance3D
var _quad: QuadMesh
var _material: StandardMaterial3D
var _name_label: Label3D
var _state_label: Label3D
var _photo: Sprite3D


func _init() -> void:
	_build()


func _ready() -> void:
	add_to_group(GROUP)
	if not shown:
		_set_alpha(0.0)
	visible = AppConfig.get_friend_plates()
	AppConfig.settings_changed.connect(_on_settings_changed)


## O nome, o estado (uma frase) e a cor do estado.
func set_text(title: String, state: String, state_color: Color) -> void:
	_name_label.text = _fit(title.replace("\n", " "))
	_state_label.text = state
	_state_label.modulate = Color(state_color, _alpha)
	_layout()


## A foto à esquerda; null tira (e a placa fica só com o texto, sem buraco).
func set_photo(texture: Texture2D) -> void:
	_photo_texture = texture
	_layout()


## O retângulo da placa na tela desta câmera; vazio se ela não aparece para ela.
func screen_rect(camera: Camera3D) -> Rect2:
	if not shown or not is_visible_in_tree() or camera.is_position_behind(global_position) \
			or camera.global_position.distance_to(global_position) > max_distance:
		return Rect2()
	var right := camera.global_basis.x
	var up := camera.global_basis.y
	var bottom := up * -PLATE_PADDING.y
	var low := camera.unproject_position(global_position + bottom - right * size.x / 2.0)
	var high := camera.unproject_position(global_position + bottom + up * size.y + right * size.x / 2.0)
	return Rect2(low, Vector2.ZERO).expand(high)


func _process(delta: float) -> void:
	if not visible:
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null and shown and _alpha == 1.0 and not covered \
			and camera.global_position.distance_squared_to(global_position) > max_distance * max_distance:
		return
	covered = camera != null and _is_covered(camera)
	var target := 0.0 if not shown else COVERED_ALPHA if covered else 1.0
	if _alpha != target:
		_set_alpha(move_toward(_alpha, target, FADE_SPEED * delta))


## Alguma plaquinha mais perto da câmera cai em cima desta? A ordem (distância,
## com o empurrão de quem já está coberta) é a mesma para as duas: nunca se
## escondem uma à outra ao mesmo tempo.
func _is_covered(camera: Camera3D) -> bool:
	var mine := screen_rect(camera)
	if not mine.has_area():
		return false
	mine = mine.grow(mine.size.y * (COVER_MARGIN if covered else -COVER_MARGIN))
	var my_key := _depth_key(camera)
	for node in get_tree().get_nodes_in_group(GROUP):
		var other := node as NamePlate
		if other == self or other.get_viewport() != get_viewport():
			continue
		var key := other._depth_key(camera)
		var in_front := key < my_key or (key == my_key and other.get_instance_id() < get_instance_id())
		if in_front and mine.intersects(other.screen_rect(camera)):
			return true
	return false


func _depth_key(camera: Camera3D) -> float:
	return camera.global_position.distance_to(global_position) + (COVERED_BIAS if covered else 0.0)


func _set_alpha(value: float) -> void:
	_alpha = value
	_material.albedo_color.a = PLATE_COLOR.a * value
	_name_label.modulate.a = value
	_state_label.modulate.a = value
	_photo.modulate.a = value


func _on_settings_changed(section: String, key: String) -> void:
	if section == "steam" and key == "friend_plates":
		visible = AppConfig.get_friend_plates()


## O nome cortado para caber na largura máxima.
func _fit(title: String) -> String:
	if _width_of(title) <= MAX_WIDTH:
		return title
	var cut := title
	while not cut.is_empty() and _width_of(cut + "…") > MAX_WIDTH:
		cut = cut.left(-1)
	return cut.strip_edges(false, true) + "…"


func _width_of(title: String) -> float:
	return HubFonts.TEXT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE).x * NAME_PIXEL


## Mede os textos e põe cada peça no lugar. Tudo é calculado em metros e
## convertido para os pixels de cada peça.
func _layout() -> void:
	var state_size := HubFonts.LIGHT.get_multiline_string_size(_state_label.text, HORIZONTAL_ALIGNMENT_CENTER,
			_state_label.width, STATE_FONT_SIZE, -1, STATE_BREAKS) * STATE_PIXEL
	var name_size := HubFonts.TEXT.get_string_size(_name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			NAME_FONT_SIZE) * NAME_PIXEL
	var text_width := maxf(name_size.x, state_size.x) + PLATE_PADDING.x * 2.0
	var height := name_size.y + state_size.y + LINE_GAP + PLATE_PADDING.y * 2.0
	var side := height * PHOTO_SIDE if _photo_texture != null else 0.0
	size = Vector2(text_width + side, height)
	_quad.size = size
	_quad.center_offset = Vector3(0.0, height / 2.0 - PLATE_PADDING.y, 0.0)
	# O texto anda para a direita para a foto caber à esquerda, com tudo no meio.
	var shift := side / 2.0
	_state_label.offset = Vector2(shift / STATE_PIXEL, 0.0)
	_name_label.offset = Vector2(shift / NAME_PIXEL, (state_size.y + LINE_GAP) / NAME_PIXEL)
	_photo.texture = _photo_texture
	_photo.visible = _photo_texture != null
	if _photo_texture != null:
		_photo.pixel_size = (side - PHOTO_INSET) / float(_photo_texture.get_width())
		_photo.offset = Vector2(-(text_width / 2.0 - 0.01), _quad.center_offset.y) / _photo.pixel_size


func _build() -> void:
	_quad = QuadMesh.new()
	_material = StandardMaterial3D.new()
	_material.albedo_color = PLATE_COLOR
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_material.render_priority = -1  # desenhada antes dos textos
	_plate = MeshInstance3D.new()
	_plate.mesh = _quad
	_plate.material_override = _material
	_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_piece(_plate)

	_state_label = _make_label(HubFonts.LIGHT, STATE_FONT_SIZE, STATE_PIXEL, NAME_COLOR)
	_state_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_state_label.width = MAX_WIDTH / STATE_PIXEL
	_name_label = _make_label(HubFonts.TEXT, NAME_FONT_SIZE, NAME_PIXEL, NAME_COLOR)

	_photo = Sprite3D.new()
	_photo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_photo.render_priority = 1
	_photo.visible = false
	_add_piece(_photo)


## Texto sem contorno (a placa já dá a leitura), com a base no ponto da peça.
func _make_label(font: Font, font_size: int, pixel_size: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.font = font
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.outline_size = 0
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.render_priority = 1
	_add_piece(label)
	return label


func _add_piece(piece: GeometryInstance3D) -> void:
	piece.visibility_range_end = max_distance
	piece.visibility_range_end_margin = FADE_DISTANCE
	piece.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(piece)
