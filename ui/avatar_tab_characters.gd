class_name AvatarTabCharacters
extends VBoxContainer
## A ABA PERSONAGENS do Provador (Fase 25.4): a grade com o retrato e o nome de cada avatar da
## galeria (AvatarGallery), que rola. Escolher um cartão troca o seu avatar na hora e grava
## (Avatars.set_mine). Só os retratos são carregados; o modelo, só o do escolhido.
##
## Com o CLÁSSICO escolhido, embaixo da grade aparecem os visuais prontos e as cores de cada
## parte (AvatarCatalog, profiles/avatar_catalog.tres). As cores são só dele: trocar de
## personagem não as apaga.
##
## Quem a mostra é o AvatarPanel, que diz no topo dele o que uma página precisa ter.

const CATALOG_PATH: String = "res://profiles/avatar_catalog.tres"
const COLUMNS: int = 3
const CARD_HEIGHT: float = 172.0
const SWATCH_SIZE: Vector2 = Vector2(36.0, 30.0)
## A largura (px) do nome de cada linha do Clássico.
const ROW_NAME_WIDTH: float = 70.0
const LOADING_TEXT: String = "Carregando…"
## Só depois deste tempo (s) o cartão diz que está carregando: quase sempre o modelo chega
## antes, e o texto só piscaria.
const LOADING_DELAY: float = 0.15

var _catalog: AvatarCatalog
var _scroll: ScrollContainer
## id do personagem → o cartão dele, na ordem da galeria.
var _cards: Dictionary[String, Button] = {}
## O que só o Clássico tem.
var _classic: VBoxContainer
var _preset_buttons: Array[Button] = []
## parte (AvatarSpec.ZONES) → botões de cor, na ordem da paleta.
var _swatches: Dictionary[String, Array] = {}
## O personagem de agora, e há quanto tempo (s) o modelo dele está carregando.
var _chosen: String = ""
var _loading_seconds: float = 0.0


func _init() -> void:
	_catalog = load(CATALOG_PATH) as AvatarCatalog
	add_theme_constant_override("separation", 10)
	_build_grid()
	_build_classic()


## Esta é a aba do avatar vestido? (O painel abre nela.)
func shows(spec: AvatarSpec) -> bool:
	return not spec.body in AvatarSpec.BUILT_BODIES and not AvatarModel.is_imported(spec.body)


## Marca o que está valendo agora.
func refresh() -> void:
	var spec := Avatars.get_mine()
	_name_card(_chosen, false)
	_chosen = spec.body
	_loading_seconds = 0.0
	for id in _cards:
		_cards[id].set_pressed_no_signal(id == _chosen)
	var classic := _chosen == AvatarSpec.CLASSIC
	if not classic and _has_focus_in(_classic):
		first_focus().grab_focus()  # as cores vão sumir: o foco não pode ir junto
	_classic.visible = classic
	for i in _preset_buttons.size():
		_preset_buttons[i].set_pressed_no_signal(classic and _same_colors(spec, _catalog.presets[i]))
	for zone in _swatches:
		var palette := _catalog.palette_of(zone)
		for i in _swatches[zone].size():
			(_swatches[zone][i] as Button).set_pressed_no_signal(palette[i].to_html(false) == spec.get_color(zone).to_html(false))
	if is_visible_in_tree():
		# As cores apareceram ou sumiram, e a grade mudou de altura: o escolhido fica à vista.
		_scroll.ensure_control_visible.call_deferred(first_focus())


func focus_rows() -> Array[Array]:
	var rows: Array[Array] = []
	var cards := _cards.values()
	for start in range(0, cards.size(), COLUMNS):
		rows.append(cards.slice(start, start + COLUMNS))
	if _classic.visible:
		rows.append(_preset_buttons)
		for zone in AvatarSpec.ZONES:
			rows.append(_swatches[zone])
	return rows


## O cartão do escolhido, ou o primeiro (com um avatar que não é da galeria).
func first_focus() -> Control:
	return _cards.get(_chosen, _cards.values()[0])


## O modelo do escolhido ainda está carregando? Chamada a cada quadro.
func set_loading(on: bool) -> void:
	_loading_seconds = _loading_seconds + get_process_delta_time() if on else 0.0
	_name_card(_chosen, _loading_seconds > LOADING_DELAY)


func get_card(id: String) -> Button:
	return _cards.get(id)


func get_classic_options() -> Control:
	return _classic


func get_preset_buttons() -> Array[Button]:
	return _preset_buttons


func get_swatches(zone: String) -> Array:
	return _swatches.get(zone, [])


func _name_card(id: String, loading: bool) -> void:
	if _cards.has(id):
		_cards[id].text = LOADING_TEXT if loading else AvatarGallery.shared().find(id).display_name


func _has_focus_in(node: Control) -> bool:
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return focused != null and node.is_ancestor_of(focused)


func _same_colors(a: AvatarSpec, b: AvatarSpec) -> bool:
	return AvatarSpec.ZONES.all(func(zone: String) -> bool:
		return a.get_color(zone).to_html(false) == b.get_color(zone).to_html(false))


## O resto da receita (as cores, o acabamento, o jeito de andar) segue com você.
func _choose_character(id: String) -> void:
	var spec := Avatars.get_mine()
	spec.body = id
	Avatars.set_mine(spec)


func _choose_preset(index: int) -> void:
	var spec := Avatars.get_mine()
	for zone in AvatarSpec.ZONES:
		spec.set_color(zone, _catalog.presets[index].get_color(zone))
	Avatars.set_mine(spec)


func _choose_color(zone: String, color: Color) -> void:
	var spec := Avatars.get_mine()
	spec.set_color(zone, color)
	Avatars.set_mine(spec)


# --- Montagem -------------------------------------------------------------------

func _build_grid() -> void:
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var group := ButtonGroup.new()
	for character in AvatarGallery.shared().characters:
		var card := Button.new()
		card.text = character.display_name
		card.icon = load(character.portrait) as Texture2D if character.portrait != "" else null
		card.expand_icon = true
		card.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		card.clip_text = true
		card.toggle_mode = true
		card.button_group = group
		card.theme_type_variation = &"HubPortrait"
		card.custom_minimum_size.y = CARD_HEIGHT
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(_choose_character.bind(character.id))
		grid.add_child(card)
		_cards[character.id] = card
	_scroll = SettingsView.make_scroll(grid)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_scroll)


func _build_classic() -> void:
	_classic = VBoxContainer.new()
	_classic.add_theme_constant_override("separation", 6)
	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 4)
	var group := ButtonGroup.new()
	for i in _catalog.presets.size():
		var button := Button.new()
		button.text = _catalog.preset_names[i]
		button.toggle_mode = true
		button.button_group = group
		button.theme_type_variation = &"HubSegment"
		button.pressed.connect(_choose_preset.bind(i))
		presets.add_child(button)
		_preset_buttons.append(button)
	_classic.add_child(presets)
	for zone in AvatarSpec.ZONES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var zone_name := HubTheme.label(AvatarSpec.ZONE_NAMES[zone].to_upper(), &"HubSection")
		zone_name.custom_minimum_size.x = ROW_NAME_WIDTH
		row.add_child(zone_name)
		_swatches[zone] = _make_swatches(zone)
		for swatch: Button in _swatches[zone]:
			row.add_child(swatch)
		_classic.add_child(row)
	add_child(_classic)


func _make_swatches(zone: String) -> Array:
	var group := ButtonGroup.new()
	var buttons: Array = []
	for color in _catalog.palette_of(zone):
		var swatch := make_swatch(color, group)
		swatch.pressed.connect(_choose_color.bind(zone, color))
		buttons.append(swatch)
	return buttons


## Uma amostra de cor, para as duas abas que têm cores (esta e a Montar).
static func make_swatch(color: Color, group: ButtonGroup) -> Button:
	var swatch := Button.new()
	swatch.toggle_mode = true
	swatch.button_group = group
	swatch.custom_minimum_size = SWATCH_SIZE
	swatch.tooltip_text = "#" + color.to_html(false)
	swatch.set_meta("hub_data_color", true)  # a cor vem da paleta (dado), não é estilo solto
	swatch.add_theme_stylebox_override("normal", HubTheme.box(color, 6, Color(0, 0, 0, 0.35), 2, Vector4(0, 0, 0, 0)))
	swatch.add_theme_stylebox_override("hover", HubTheme.box(color.lightened(0.15), 6, Color(1, 1, 1, 0.6), 2, Vector4(0, 0, 0, 0)))
	swatch.add_theme_stylebox_override("pressed", HubTheme.box(color, 6, Color.WHITE, 4, Vector4(0, 0, 0, 0)))
	swatch.add_theme_stylebox_override("focus", HubTheme.box(color, 6, Color(1.0, 0.8, 0.3), 4, Vector4(0, 0, 0, 0)))
	return swatch
