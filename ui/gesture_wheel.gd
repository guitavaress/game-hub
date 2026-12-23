class_name GestureWheel
extends Control
## A RODA DE GESTOS (Fase 24.11): segurar G (↓ no controle) mostra os gestos num círculo; o
## mouse ou o analógico direito escolhe; soltar faz; soltar no meio não faz nada.
##
## Ela só desenha e escolhe. Quem diz SE ela pode abrir, para onde se aponta e o que fazer
## com a escolha é o Player: hold() ao apertar, push() e tilt() enquanto segura, release()
## ao soltar (devolve o número do gesto, ou 0) e cancel() se algo a interrompe. Os gestos e
## os nomes vêm da tabela (AvatarGestures).
##
## Mora dentro do HUD: some junto com ele. Usa o tema do hub, e as medidas são de 1280x720
## (escalam com a janela). Pronto para VR: ela não lê o mouse nem a tela; recebe uma direção,
## que pode vir da mão, e é um Control só, que cabe num painel no mundo.

## Um toque mais curto que isto (s) não abre a roda, e não faz gesto nenhum.
const HOLD_SECONDS: float = 0.12
const FADE_SECONDS: float = 0.1
## Os raios (px): o miolo e o anel.
const CENTER_RADIUS: float = 84.0
const INNER_RADIUS: float = 90.0
const OUTER_RADIUS: float = 212.0
## O escolhido sai um pouco do anel (px).
const CHOSEN_OUT: float = 6.0
const GAP: float = deg_to_rad(1.6)
## O mouse: até onde (px) ele conta e a partir de onde escolhe. O analógico: a inclinação.
const MOUSE_REACH: float = 90.0
const MOUSE_DEAD: float = 32.0
const STICK_DEAD: float = 0.5
## Onde o desenho e o nome ficam na fatia (o raio e a altura, em px).
const LABEL_RADIUS: float = 156.0
const ICON_UP: float = 12.0
const NAME_DOWN: float = 26.0
const ICON_WIDTH: float = 2.5
const HEAD_RADIUS: float = 4.5

## O bonequinho de cada gesto, em px a partir do meio dele: a cabeça e as linhas.
const ICONS: Dictionary[int, Array] = {
	AvatarGestures.WAVE: [Vector2(0, -14), [[Vector2(0, -8), Vector2(0, 4)], [Vector2(-5, 17), Vector2(0, 4), Vector2(5, 17)],
			[Vector2(-8, 3), Vector2(0, -7), Vector2(9, -10), Vector2(11, -20)], [Vector2(16, -21), Vector2(18, -17)]]],
	AvatarGestures.POINT: [Vector2(-3, -14), [[Vector2(-3, -8), Vector2(-3, 4)], [Vector2(-8, 17), Vector2(-3, 4), Vector2(2, 17)],
			[Vector2(-10, 3), Vector2(-3, -7), Vector2(15, -9)]]],
	AvatarGestures.DANCE_1: [Vector2(5, -14), [[Vector2(3, -8), Vector2(-2, -2), Vector2(1, 4)],
			[Vector2(-5, 17), Vector2(-7, 9), Vector2(1, 4), Vector2(7, 10), Vector2(4, 17)],
			[Vector2(-12, -8), Vector2(-7, -2), Vector2(3, -7), Vector2(11, -2), Vector2(15, -9)]]],
	AvatarGestures.DANCE_2: [Vector2(1, -13), [[Vector2(1, -7), Vector2(0, 4)], [Vector2(-9, 17), Vector2(0, 4), Vector2(8, 10), Vector2(7, 17)],
			[Vector2(-10, -20), Vector2(-8, -11), Vector2(1, -6), Vector2(9, -1), Vector2(2, 4)]]],
	AvatarGestures.CHEER: [Vector2(0, -11), [[Vector2(0, -5), Vector2(0, 6)], [Vector2(-7, 18), Vector2(0, 6), Vector2(7, 18)],
			[Vector2(-11, -20), Vector2(-8, -9), Vector2(0, -4), Vector2(8, -9), Vector2(11, -20)]]],
	AvatarGestures.SIT: [Vector2(-5, -8), [[Vector2(-5, -2), Vector2(-7, 14)], [Vector2(-7, 14), Vector2(4, 5), Vector2(12, 15)],
			[Vector2(-5, 1), Vector2(-14, 14)]]],
}

var _ids: Array[int] = []
var _names: Array[Label] = []
var _held: bool = false
var _open: bool = false
var _seconds: float = 0.0
## Para onde se aponta (px; o meio = nada escolhido), e se foi o analógico.
var _pointer: Vector2 = Vector2.ZERO
var _by_stick: bool = false
## A fatia escolhida (-1 = nenhuma).
var _chosen: int = -1
var _title: Label
var _how: Control
var _do_it: Label
var _view_tip: Control


func _ready() -> void:
	name = "GestureWheel"
	theme = HubTheme.get_theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	visible = false
	for id: int in AvatarGestures.TABLE:
		_ids.append(id)
	for i in _ids.size():
		var label := HubTheme.label(AvatarGestures.name_of(_ids[i]), &"HubBody")
		_names.append(label)
		_place(label)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	_title = HubTheme.label("", &"HubLead")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_how = _hint("look", "escolhe")
	_do_it = HubTheme.label("solte para fazer", &"HubBodyLight")
	_do_it.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_view_tip = _hint("view", "para se ver")
	for part: Control in [_title, _how, _do_it, _view_tip]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(part)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(column)
	_refresh()


## Apertou a tecla. "first_person" = você não se vê: a roda lembra da tecla da visão.
func hold(first_person: bool) -> void:
	_held = true
	_open = false
	_seconds = 0.0
	_pointer = Vector2.ZERO
	_by_stick = false
	_view_tip.visible = first_person
	_choose(-1)


## Soltou: o gesto escolhido, ou 0 (soltou no meio, ou foi só um toque).
func release() -> int:
	var picked := _ids[_chosen] if _open and _chosen >= 0 else AvatarGestures.NONE
	cancel()
	return picked


## Fecha sem escolher nada.
func cancel() -> void:
	_held = false
	_open = false
	visible = false


## A tecla está segurada (a roda aberta, ou quase).
func is_held() -> bool:
	return _held


func is_open() -> bool:
	return _open


## O gesto debaixo do ponteiro (0 = nenhum).
func get_chosen() -> int:
	return _ids[_chosen] if _chosen >= 0 else AvatarGestures.NONE


## O mouse andou "motion" (px). Ele empurra um ponteiro que não sai da roda.
func push(motion: Vector2) -> void:
	if not _open:
		return
	_by_stick = false
	_pointer = (_pointer + motion).limit_length(MOUSE_REACH)
	_choose(_slice_at(_pointer) if _pointer.length() >= MOUSE_DEAD else -1)


## O analógico está em "stick" (0 a 1), a cada quadro. De volta ao meio, nada fica
## escolhido; parado no meio desde o começo, ele não desfaz a escolha do mouse.
func tilt(stick: Vector2) -> void:
	if not _open:
		return
	if stick.length() >= STICK_DEAD:
		_by_stick = true
		_choose(_slice_at(stick))
	elif _by_stick:
		_by_stick = false
		_pointer = Vector2.ZERO
		_choose(-1)


func _process(delta: float) -> void:
	if not _held:
		return
	_seconds += delta
	if not _open and _seconds >= HOLD_SECONDS:
		_open = true
		visible = true
	modulate.a = clampf((_seconds - HOLD_SECONDS) / FADE_SECONDS, 0.0, 1.0)


func _choose(slice: int) -> void:
	if slice != _chosen:
		_chosen = slice
		_refresh()


func _refresh() -> void:
	_title.text = AvatarGestures.name_of(get_chosen()) if _chosen >= 0 else "Gestos"
	_how.visible = _chosen < 0
	_do_it.visible = _chosen >= 0
	for i in _names.size():
		_names[i].theme_type_variation = &"HubBody" if i == _chosen else &"HubBodyLight"
		_move(_names[i], _middle(i) * (LABEL_RADIUS + (CHOSEN_OUT if i == _chosen else 0.0)) + Vector2(0.0, NAME_DOWN))
	queue_redraw()


## A primeira fatia fica em cima, e as outras seguem o relógio.
func _slice_at(way: Vector2) -> int:
	return posmod(roundi((way.angle() + PI / 2.0) / (TAU / _ids.size())), _ids.size())


func _middle(slice: int) -> Vector2:
	return Vector2.UP.rotated(TAU / _ids.size() * slice)


func _draw() -> void:
	draw_circle(Vector2.ZERO, CENTER_RADIUS, HubTheme.PANEL_COLOR, true, -1.0, true)
	for i in _ids.size():
		var chosen := i == _chosen
		var out := _middle(i) * (CHOSEN_OUT if chosen else 0.0)
		var shape := _slice_shape(i, out)
		draw_colored_polygon(shape, HubTheme.FIELD_HOVER_COLOR if chosen else HubTheme.PANEL_COLOR)
		if chosen:
			shape.append(shape[0])
			draw_polyline(shape, HubTheme.TEXT_COLOR, HubTheme.FOCUS_BORDER, true)
		_draw_icon(_ids[i], _middle(i) * LABEL_RADIUS - Vector2(0.0, ICON_UP) + out,
				HubTheme.TEXT_COLOR if chosen else HubTheme.SECONDARY_COLOR)


func _slice_shape(slice: int, out: Vector2) -> PackedVector2Array:
	var shape := PackedVector2Array()
	var half := TAU / _ids.size() / 2.0
	var from := _middle(slice).angle()
	const STEPS := 20
	for ring: Vector2 in [Vector2(OUTER_RADIUS, 1.0), Vector2(INNER_RADIUS, -1.0)]:
		# O mesmo vão (em px) por dentro e por fora.
		var edge := half - GAP * OUTER_RADIUS / ring.x
		for step in STEPS + 1:
			shape.append(Vector2.from_angle(from + ring.y * lerpf(-edge, edge, float(step) / STEPS)) * ring.x + out)
	return shape


func _draw_icon(id: int, at: Vector2, color: Color) -> void:
	if not ICONS.has(id):
		return
	draw_circle(at + (ICONS[id][0] as Vector2), HEAD_RADIUS, color, true, -1.0, true)
	for line: Array in ICONS[id][1]:
		var points := PackedVector2Array()
		for point: Vector2 in line:
			points.append(at + point)
		draw_polyline(points, color, ICON_WIDTH, true)


## Uma tecla desenhada e o que ela faz.
func _hint(key: String, text: String) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.add_child(KeyHint.create(key))
	var label := HubTheme.label(text, &"HubBodyLight")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	return row


## Põe uma peça com o meio dela no meio da roda.
func _place(part: Control) -> void:
	part.set_anchors_preset(Control.PRESET_CENTER)
	part.grow_horizontal = Control.GROW_DIRECTION_BOTH
	part.grow_vertical = Control.GROW_DIRECTION_BOTH
	part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(part)
	_move(part, Vector2.ZERO)


## Leva o meio dela a "at" (px, a partir do meio da roda). Sem largura nem altura: a peça
## cresce por igual para os dois lados, até o tamanho dela.
func _move(part: Control, at: Vector2) -> void:
	part.offset_left = at.x
	part.offset_right = at.x
	part.offset_top = at.y
	part.offset_bottom = at.y
