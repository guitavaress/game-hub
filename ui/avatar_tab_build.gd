class_name AvatarTabBuild
extends VBoxContainer
## A ABA MONTAR do Provador (Fase 25.15): uma pessoa feita por você, em cinco páginas curtas
## (Corpo, Rosto, Cabelo, Roupa e Cores), e o botão "Sortear" (AvatarRandom). O que dá para
## escolher, os nomes e as cores prontas vêm do catálogo (AvatarParts).
##
## Cada escolha é vestida e gravada na hora (Avatars.set_mine); o corpo de antes fica na tela
## enquanto o novo é montado. Um controle deslizante só veste quando para por REST_TIME, quando é
## solto ou quando o foco sai dele.
##
## A CAPA: com outro avatar em uso, a aba não mexe nele. Ela mostra o retrato da sua última pessoa
## montada (Avatars.last_built, ou uma sorteada), e as páginas só aparecem depois de "Usar esta pessoa".
##
## As miniaturas são de tools/gerar_miniaturas_montar.gd, e cada uma só é aberta quando aparece.
## Quem mostra a aba é o AvatarPanel, que diz no topo dele o que uma página precisa ter.

## As peças que aceitam o foco mudaram.
signal changed

const PAGE_NAMES: Array[String] = ["Corpo", "Rosto", "Cabelo", "Roupa", "Cores"]
const BODY_NAMES: Dictionary[String, String] = {"man": "Homem", "woman": "Mulher"}
const THUMBS: String = "res://assets/avatar_montar/"
## Os tipos com uma miniatura por corpo; nos outros, uma só serve aos dois.
const THUMB_PER_BODY: Array[String] = ["shape", "hair", "outfit"]
## As cores da receita que são da pessoa montada (a camiseta e a calça são do Clássico).
const OWN_COLORS: Array[String] = ["skin", "eyes", "hair", "outfit", "shoes", "hat"]
const LAST_TEXT: String = "Esta é a última pessoa que você montou."
const DRAWN_TEXT: String = "Uma pessoa sorteada, para você começar."
const RANDOM_TEXT: String = "Sortear"
const LOADING_TEXT: String = "Montando…"
## Só depois deste tempo (s) o botão diz que está montando.
const LOADING_DELAY: float = 0.4
## Quanto (s) um controle deslizante fica parado antes de a pessoa ser montada.
const REST_TIME: float = 0.25
const ROW_NAME_WIDTH: float = 84.0

var _parts: AvatarParts = AvatarParts.shared()
var _random: AvatarRandom = AvatarRandom.new()
## A pessoa que os controles mostram: a que está vestida ou, na capa, a do retrato.
var _person: AvatarSpec
## Ela só saiu do sorteio da capa, e ninguém a vestiu ainda.
var _is_drawn: bool = false
var _current: int = 0
var _loading_seconds: float = 0.0
var _rest: Timer

var _book: VBoxContainer
var _page_buttons: Array[Button] = []
var _random_button: Button
var _pages: Array[VBoxContainer] = []
## Por página, as linhas do foco: [as peças, quantas por linha].
var _lines: Array[Array] = []
var _body_buttons: Dictionary[String, Button] = {}
## tipo → os cartões de todas as peças dele (só os que servem ao corpo aparecem), com a peça.
var _cards: Dictionary[String, Dictionary] = {}
## tipo → o texto com o nome da peça escolhida, onde o cartão não tem lugar para ele.
var _names: Dictionary[String, Label] = {}
var _swatches: Dictionary[String, Array] = {}
var _sliders: Dictionary[String, HSlider] = {}
var _values: Dictionary[String, Label] = {}
## As miniaturas já abertas, pelo caminho: trocar de corpo não as busca no disco outra vez.
var _thumbs: Dictionary[String, Texture2D] = {}
var _face_scroll: ScrollContainer
## As combinações de cores que vão com a roupa de agora.
var _combos: Array[Button] = []

var _cover: VBoxContainer
var _cover_text: Label
var _portrait: TextureRect
var _use: Button
var _another: Button
## A receita do retrato que está na capa, e se há uma foto saindo.
var _pictured: Dictionary = {}
var _shooting: bool = false


func _init() -> void:
	add_theme_constant_override("separation", 8)
	_rest = Timer.new()
	_rest.one_shot = true
	_rest.wait_time = REST_TIME
	_rest.timeout.connect(_wear)
	add_child(_rest)
	_build_cover()
	_build_book()


## A miniatura de uma peça num corpo.
static func thumb_path(piece: AvatarPiece, body: String) -> String:
	return THUMBS + piece.kind + "_" + piece.id + ("_" + body if piece.kind in THUMB_PER_BODY else "") + ".webp"


## Esta é a aba do avatar vestido?
func shows(spec: AvatarSpec) -> bool:
	return spec.body in AvatarSpec.BUILT_BODIES


## Marca o que está valendo agora.
func refresh() -> void:
	_rest.stop()
	_loading_seconds = 0.0
	_random_button.text = RANDOM_TEXT
	var focused := _focused_here()
	var mine := Avatars.get_mine()
	var worn := shows(mine)
	if worn:
		_person = mine
		_is_drawn = false
	elif not _is_drawn:
		_person = Avatars.last_built()
		if _person == null:
			_pick_anyone()
	_cover.visible = not worn
	_book.visible = worn
	if worn:
		_mark()
	else:
		_show_cover()
	if focused != null and not focused.is_visible_in_tree():
		first_focus().grab_focus()  # o foco não some junto com a peça


func focus_rows() -> Array[Array]:
	if _cover.visible:
		return [[_use, _another]]
	var rows: Array[Array] = [_page_buttons + ([_random_button] as Array[Button])]
	for line: Array in _lines[_current]:
		var shown: Array = line[0].filter(func(control: Control) -> bool: return control.visible)
		for start in range(0, shown.size(), line[1]):
			rows.append(shown.slice(start, start + line[1]))
	return rows


func first_focus() -> Control:
	return _use if _cover.visible else _page_buttons[_current]


## A pessoa escolhida ainda está sendo montada? Chamada a cada quadro.
func set_loading(on: bool) -> void:
	_loading_seconds = _loading_seconds + get_process_delta_time() if on else 0.0
	_random_button.text = LOADING_TEXT if _loading_seconds > LOADING_DELAY else RANDOM_TEXT


## O provador fechou: o que faltava vestir é vestido, e a capa volta à última pessoa montada.
func close() -> void:
	_settle()
	_is_drawn = _is_drawn and Avatars.last_built() == null


func get_page_buttons() -> Array[Button]:
	return _page_buttons


func get_random_button() -> Button:
	return _random_button


func get_body_button(body: String) -> Button:
	return _body_buttons[body]


## O cartão de uma peça, pelo tipo e pelo número dela.
func get_card(kind: String, number: int) -> Button:
	for card: Button in _cards[kind]:
		if _cards[kind][card].number == number:
			return card
	return null


func get_cards(kind: String) -> Array:
	return _cards[kind].keys().filter(func(card: Button) -> bool: return card.visible)


func get_swatches(zone: String) -> Array:
	return _swatches[zone]


func get_slider(part: String) -> HSlider:
	return _sliders[part]


func get_combos() -> Array:
	return _combos.filter(func(combo: Button) -> bool: return combo.visible)


func is_cover() -> bool:
	return _cover.visible


func get_use_button() -> Button:
	return _use


func get_another_button() -> Button:
	return _another


# --- Escolher -------------------------------------------------------------------

func _wear() -> void:
	_rest.stop()
	Avatars.set_mine(_dressed())


## A pessoa como ela fica em você: o acabamento, o jeito de andar e as cores do Clássico são os seus.
func _dressed() -> AvatarSpec:
	var spec := Avatars.get_mine()
	spec.body = _person.body
	spec.parts = _person.parts
	for zone in OWN_COLORS:
		spec.set_color(zone, _person.get_color(zone))
	return spec


## Um controle que ainda esperava parar é vestido já.
func _settle() -> void:
	if not _rest.is_stopped():
		_wear()


## Troca o corpo. O rosto não existe no outro: fica o que ocupa o mesmo lugar na lista dele, e
## voltar devolve o de antes. Quem tinha a altura de fábrica recebe a do corpo novo.
func _choose_body(body: String) -> void:
	var before := _person.body
	if body != before:
		var at := _options_numbers("face", before).find(_person.get_part("face"))
		var tall := _person.get_part("height")
		_person.body = body
		_person.set_part("face", _options_numbers("face", body)[at])
		_person.set_part("height", AvatarSpec.DEFAULT_HEIGHTS[body] if tall == AvatarSpec.DEFAULT_HEIGHTS[before] else tall)
	_wear()


func _options_numbers(kind: String, body: String) -> Array:
	return _parts.options(kind, body).map(func(piece: AvatarPiece) -> int: return piece.number)


func _choose_piece(piece: AvatarPiece) -> void:
	_person.set_part(piece.kind, piece.number)
	_wear()


func _choose_color(zone: String, color: Color) -> void:
	_person.set_color(zone, color)
	_wear()


func _choose_combo(index: int) -> void:
	var tones := _combo_tones(index)
	for zone: String in tones:
		_person.set_color(zone, tones[zone])
	_wear()


func _on_slider(value: float, part: String) -> void:
	_person.set_part(part, int(value))
	_write_value(part)
	_rest.start()


func _draw_person() -> void:
	_person = _random.person()
	_wear()


func _draw_for_cover() -> void:
	_pick_anyone()
	_show_cover()


func _pick_anyone() -> void:
	_person = _random.person()
	_is_drawn = true


# --- Mostrar --------------------------------------------------------------------

func _show_page(index: int) -> void:
	_current = index
	_mark()
	changed.emit()


func _mark() -> void:
	for i in _pages.size():
		_pages[i].visible = i == _current
		_page_buttons[i].set_pressed_no_signal(i == _current)
	for body in _body_buttons:
		_body_buttons[body].set_pressed_no_signal(body == _person.body)
	for kind in _cards:
		_mark_cards(kind)
	for part in _sliders:
		_sliders[part].set_value_no_signal(_person.get_part(part))
		_write_value(part)
	for zone in _swatches:
		var palette := _parts.palettes[zone]
		for i in palette.size():
			(_swatches[zone][i] as Button).set_pressed_no_signal(_same(palette[i], _person.get_color(zone)))
	_mark_combos()


func _mark_cards(kind: String) -> void:
	var chosen := _person.get_part(kind)
	for card: Button in _cards[kind]:
		var piece: AvatarPiece = _cards[kind][card]
		card.visible = _person.body in piece.bodies
		card.set_pressed_no_signal(piece.number == chosen)
		if card.visible and card.is_visible_in_tree():
			_show_thumb(card, thumb_path(piece, _person.body))
			if card.button_pressed and kind == "face":
				_face_scroll.ensure_control_visible.call_deferred(card)
	if _names.has(kind):
		_write_name(kind)


func _show_thumb(card: Button, path: String) -> void:
	if card.get_meta(&"thumb", "") == path:
		return
	card.set_meta(&"thumb", path)
	if not _thumbs.has(path):
		_thumbs[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	card.icon = _thumbs[path]


## A altura em metros; um controle do rosto, de -10 a +10.
func _write_value(part: String) -> void:
	var number := _person.get_part(part)
	if part == "height":
		_values[part].text = ("%.2f m" % AvatarSpec.height_of(number)).replace(".", ",")
	else:
		_values[part].text = "%+d" % (number - AvatarSpec.MIDDLE_CONTROL_PART) if number != AvatarSpec.MIDDLE_CONTROL_PART else "0"


## As cores que vão com a roupa de agora, da mesma tabela do sorteio.
func _mark_combos() -> void:
	var count := AvatarRandom.colors_for(_person.get_part("outfit")).size()
	for i in _combos.size():
		var combo := _combos[i]
		combo.visible = i < count
		if not combo.visible:
			continue
		var tones := _combo_tones(i)
		var bands := combo.get_child(0).get_children()
		for j in bands.size():
			(bands[j] as ColorRect).color = tones.values()[j]
		combo.set_pressed_no_signal(tones.keys().all(func(zone: String) -> bool: return _same(tones[zone], _person.get_color(zone))))


## As três cores de uma combinação: a parte da receita → a cor.
func _combo_tones(index: int) -> Dictionary:
	var trio: Array = AvatarRandom.colors_for(_person.get_part("outfit"))[index]
	return {"outfit": _parts.palettes["outfit"][trio[0]], "shoes": _parts.palettes["shoes"][trio[1]], "hat": _parts.palettes["hat"][trio[2]]}


static func _same(a: Color, b: Color) -> bool:
	return a.to_html(false) == b.to_html(false)


func _focused_here() -> Control:
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return focused if focused != null and is_ancestor_of(focused) else null


# --- A capa ---------------------------------------------------------------------

func _show_cover() -> void:
	_cover_text.text = DRAWN_TEXT if _is_drawn else LAST_TEXT
	if _dressed().to_dict() != _pictured:
		_portrait.texture = null  # nunca o retrato de outra pessoa ao lado do "Usar"
	_shoot()


## Tira o retrato de quem está na capa. Trocar de pessoa no meio pede outro, até não faltar. O
## estúdio só existe enquanto há foto a tirar.
func _shoot() -> void:
	if _shooting:
		return
	_shooting = true
	var studio: AvatarStudio = null
	while is_visible_in_tree() and _cover.visible and _dressed().to_dict() != _pictured:
		if studio == null:
			studio = AvatarStudio.new()
			add_child(studio)
		await get_tree().process_frame
		var spec := _dressed()
		var photo: Image = await studio.photograph(spec)
		if not is_inside_tree():
			break
		if spec.to_dict() == _dressed().to_dict():
			_pictured = spec.to_dict()  # sem foto também: não se tenta de novo a mesma pessoa
			_portrait.texture = ImageTexture.create_from_image(photo) if photo != null else null
	if studio != null:
		studio.queue_free()
	_shooting = false


# --- Montagem -------------------------------------------------------------------

func _build_cover() -> void:
	_cover = VBoxContainer.new()
	_cover.add_theme_constant_override("separation", 8)
	_cover.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cover_text = HubTheme.label("", &"HubBody")
	_cover_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cover.add_child(_cover_text)
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cover.add_child(_portrait)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_use = _make_button("Usar esta pessoa", &"HubButtonPrimary", _wear)
	_another = _make_button("Sortear outra", &"HubSegment", _draw_for_cover)
	for button: Button in [_use, _another]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
	_cover.add_child(row)
	add_child(_cover)


func _build_book() -> void:
	_book = VBoxContainer.new()
	_book.add_theme_constant_override("separation", 8)
	_book.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var group := ButtonGroup.new()
	for i in PAGE_NAMES.size():
		var button := _make_choice(PAGE_NAMES[i], &"HubSegment", group, _show_page.bind(i))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
		_page_buttons.append(button)
	row.add_child(HubTheme.spacer(0.0))
	_random_button = _make_button(RANDOM_TEXT, &"HubSegment", _draw_person)
	_random_button.custom_minimum_size.x = 96.0  # cabe o "Montando…": a fileira não pula
	row.add_child(_random_button)
	_book.add_child(row)
	for page_name in PAGE_NAMES:
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 6)
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_pages.append(page)
		_lines.append([])
		_book.add_child(page)
	_build_body(0)
	_build_face(1)
	_build_hair(2)
	_build_clothes(3)
	_build_colors(4)
	add_child(_book)


func _build_body(index: int) -> void:
	var page := _pages[index]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var group := ButtonGroup.new()
	for body in AvatarSpec.BUILT_BODIES:
		var button := _make_choice(BODY_NAMES[body], &"HubSegment", group, _choose_body.bind(body))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
		_body_buttons[body] = button
	page.add_child(row)
	_lines[index].append([_body_buttons.values(), 2])
	var shapes := _make_grid(index, "shape", 4, 0.0, true)
	shapes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for card: Button in _cards["shape"]:
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(shapes)
	_add_slider(page, index, "height", "ALTURA", AvatarSpec.MAX_HEIGHT_PART)
	_add_swatches(page, index, "skin", "PELE")


func _build_face(index: int) -> void:
	var page := _pages[index]
	_face_scroll = SettingsView.make_scroll(_make_grid(index, "face", 3, 156.0, true))
	_face_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(_face_scroll)
	# Duas colunas de três. O foco desce a da esquerda e depois a da direita: ←/→ mexem no controle.
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	for start: int in [0, 3]:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 0)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for control in AvatarSpec.CONTROLS.slice(start, start + 3):
			_add_slider(column, index, control, _parts.controls[control].to_upper(), AvatarSpec.MAX_CONTROL_PART)
		columns.add_child(column)
	page.add_child(columns)
	_add_swatches(page, index, "eyes", "COR DOS OLHOS")
	_add_pieces(page, index, "eyebrows", "SOBRANCELHA", 8, 34.0)


func _build_hair(index: int) -> void:
	_add_pieces(_pages[index], index, "hair", "CABELO", 5, 124.0)
	_add_swatches(_pages[index], index, "hair", "COR")


func _build_clothes(index: int) -> void:
	_add_pieces(_pages[index], index, "outfit", "CONJUNTO", 4, 100.0)
	_add_pieces(_pages[index], index, "shoes", "CALÇADO", 6, 44.0)
	_add_pieces(_pages[index], index, "hat", "CHAPÉU", 4, 58.0)


func _build_colors(index: int) -> void:
	var page := _pages[index]
	page.add_child(HubTheme.label("COMBINAM COM ESTA ROUPA", &"HubSection"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var group := ButtonGroup.new()
	for i in AvatarRandom.most_colors():
		var combo := _make_choice("", &"HubPortrait", group, _choose_combo.bind(i))
		combo.custom_minimum_size.y = 84.0
		combo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		combo.add_child(_make_bands())
		row.add_child(combo)
		_combos.append(combo)
	page.add_child(row)
	_lines[index].append([_combos, _combos.size()])
	page.add_child(HubTheme.spacer(4.0))
	for zone: Array in [["outfit", "ROUPA"], ["shoes", "CALÇADO"], ["hat", "CHAPÉU"]]:
		_add_swatches(page, index, zone[0], zone[1])


## As três faixas de uma combinação: a roupa, mais larga, o calçado e o chapéu.
func _make_bands() -> Control:
	var bands := HBoxContainer.new()
	bands.add_theme_constant_override("separation", 0)
	bands.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
	bands.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for share: float in [2.0, 1.0, 1.0]:
		var band := ColorRect.new()
		band.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		band.size_flags_stretch_ratio = share
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bands.add_child(band)
	return bands


## Uma grade de cartões com a miniatura e, se "named", o nome embaixo.
func _make_grid(index: int, kind: String, columns: int, height: float, named: bool) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	for card in _make_cards(kind, named):
		card.custom_minimum_size.y = height
		grid.add_child(card)
	_lines[index].append([_cards[kind].keys(), columns])
	return grid


## Uma grade em que o cartão é só o desenho. O nome vai em cima, ao lado do tipo: o da peça com o
## foco ou, sem foco nela, o da escolhida.
func _add_pieces(page: Control, index: int, kind: String, title: String, columns: int, height: float) -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(HubTheme.label(title, &"HubSection"))
	_names[kind] = HubTheme.label("", &"HubKeyLabel")
	head.add_child(_names[kind])
	var both := VBoxContainer.new()
	both.add_theme_constant_override("separation", 0)
	both.add_child(head)
	both.add_child(_make_grid(index, kind, columns, height, false))
	page.add_child(both)
	for card: Button in _cards[kind]:
		card.focus_entered.connect(_write_name.bind(kind))
		card.focus_exited.connect(_write_name.bind(kind))


func _write_name(kind: String) -> void:
	var named := _parts.find(kind, _person.get_part(kind))
	for card: Button in _cards[kind]:
		if card.has_focus():
			named = _cards[kind][card]
	_names[kind].text = named.display_name


## Um cartão por peça deste tipo, dos dois corpos: o _mark mostra só os que servem.
func _make_cards(kind: String, named: bool) -> Array[Button]:
	var made: Dictionary[Button, AvatarPiece] = {}
	var cards: Array[Button] = []
	var group := ButtonGroup.new()
	for piece in _parts.pieces:
		if piece.kind != kind:
			continue
		var card := _make_choice(piece.display_name if named else "", &"HubPortrait", group, _choose_piece.bind(piece))
		card.tooltip_text = piece.display_name
		card.expand_icon = true
		card.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP if named else VERTICAL_ALIGNMENT_CENTER
		card.clip_text = true
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		made[card] = piece
		cards.append(card)
	_cards[kind] = made
	return cards


func _add_swatches(page: Control, index: int, zone: String, title: String) -> void:
	var row := _make_row(title)
	row.add_theme_constant_override("separation", 6)
	var group := ButtonGroup.new()
	var buttons: Array[Button] = []
	for color in _parts.palettes[zone]:
		var swatch := AvatarTabCharacters.make_swatch(color, group)
		swatch.pressed.connect(_choose_color.bind(zone, color))
		row.add_child(swatch)
		buttons.append(swatch)
	_swatches[zone] = buttons
	page.add_child(row)
	_lines[index].append([buttons, buttons.size()])


func _add_slider(page: Control, index: int, part: String, title: String, most: int) -> void:
	var row := _make_row(title)
	var slider := HSlider.new()
	slider.min_value = 1.0
	slider.max_value = most
	slider.step = 1.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(_on_slider.bind(part))
	slider.drag_ended.connect(func(_moved: bool) -> void: _settle())
	slider.focus_exited.connect(_settle)
	row.add_child(slider)
	var value := HubTheme.label("", &"HubValue")
	value.custom_minimum_size.x = 52.0 if part == "height" else 28.0
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	page.add_child(row)
	_sliders[part] = slider
	_values[part] = value
	_lines[index].append([[slider], 1])


## Uma linha com o nome à esquerda.
func _make_row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var row_name := HubTheme.label(title, &"HubSection")
	row_name.custom_minimum_size.x = ROW_NAME_WIDTH
	row.add_child(row_name)
	return row


## Um botão de um grupo em que só um fica marcado.
func _make_choice(text: String, variation: StringName, group: ButtonGroup, choose: Callable) -> Button:
	var button := _make_button(text, variation, choose)
	button.toggle_mode = true
	button.button_group = group
	return button


func _make_button(text: String, variation: StringName, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = variation
	button.pressed.connect(pressed)
	return button
