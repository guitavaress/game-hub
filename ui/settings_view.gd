class_name SettingsView
extends VBoxContainer
## As configurações do hub: três abas (Som e vídeo, Controles, Amigos) com os
## volumes, tela cheia, "Bússola e mapa", qualidade do 3D, hora da cidade, as
## teclas e a chave da Steam Web API. Cada mudança vale na hora e é gravada no
## config.cfg pelo AppConfig.
##
## É só a parte de dentro: quem decide onde ela aparece é quem a usa (hoje a
## tela "Configurações" do menu de pausa). Chame `refresh()` ao mostrar e
## `save_pending()` ao esconder. Cada página rola quando não cabe na altura
## (Fase 21.6.1), e o foco do teclado e do controle desce junto. Montado por código.
##
## Cores, fontes e caixas vêm do tema do hub (HubTheme, Fase 12): aqui só se
## escolhe a variação de cada peça.

const API_KEY_URL: String = "https://steamcommunity.com/dev/apikey"
## Espera (s) depois de mexer num volume antes de gravar no arquivo.
const VOLUME_SAVE_DELAY: float = 0.4
## O nome de um escondido que já não está na lista de amigos (o ID nunca aparece).
const UNKNOWN_FRIEND_NAME: String = "Amigo da Steam"
## Folga (px) à direita de cada página, para a barra de rolagem.
const SCROLL_GAP: int = 14

const TAB_NAMES: Array[String] = ["Som e vídeo", "Controles", "Amigos"]
## Os 3 passos para ligar os amigos (o mural da casa mostra os mesmos).
const FRIENDS_STEPS: Array[String] = [
	"1. Abra o link abaixo, entre com a sua conta Steam e peça a chave (em \"domínio\", escreva localhost).",
	"2. Cole a chave no campo abaixo. Ela é segredo e fica só neste PC.",
	"3. Clique em Salvar e conectar.",
]
## [canal de áudio, nome na tela]
## O "Voz" (Fase 21.8) é o volume dos amigos no encontro.
const VOLUME_ROWS: Array[Array] = [["Master", "Geral"], ["Efeitos", "Efeitos"], ["Ambiente", "Ambiente"], ["Música", "Música"],
		["Voz", "Voz"]]
## [valor no config.cfg, nome na tela]
const QUALITY_OPTIONS: Array[Array] = [["leve", "Leve"], ["media", "Média"], ["alta", "Alta"]]
const TIME_OPTIONS: Array[Array] = [["relogio", "Relógio"], ["ciclo", "Ciclo"], ["dia", "Dia"],
		["tarde", "Tarde"], ["noite", "Noite"]]
const TIME_HINT: String = "Ciclo: o dia inteiro passa em 1 hora."
const SKY_OPTIONS: Array[Array] = [["fotos", "Fotos"], ["sky3d", "Sky3D"]]
## O tempo da cidade (Fase 19.6): "dinâmico" muda sozinho; os outros ficam fixos.
const WEATHER_OPTIONS: Array[Array] = [["dinamico", "Dinâmico"], ["limpo", "Limpo"], ["nublado", "Nublado"],
		["chuva_fraca", "Chuva"], ["chuva_forte", "Forte"]]
## [tecla, botão do controle (Xbox), o que faz]. Esta lista mostra os dois
## ao mesmo tempo (as dicas soltas pela tela é que trocam conforme o aparelho).
## Textos curtos: cada linha cabe numa linha do painel.
const CONTROL_ROWS: Array[Array] = [
	[["WASD"], ["LS"], "andar"],
	[["Mouse"], ["RS"], "olhar em volta"],
	[["Shift"], ["L3"], "correr"],
	[["Espaço"], ["A"], "pular"],
	[["E"], ["X"], "interagir"],
	[["Tab"], ["Y"], "achar um jogo"],
	[["M"], ["View"], "mapa da cidade"],
	[["V"], ["R3"], "trocar a visão"],
	[["G"], ["↓"], "gestos (segure)"],
	[["T"], ["↑"], "microfone (no encontro)"],
	[["Shift+Enter"], ["X"], "na busca: ir até a porta"],
	[["←→"], ["LB", "RB"], "trocar de aba"],
	[["Esc"], ["Menu"], "pausa (este menu)"],
]
## Teclas que só existem no teclado, numa linha de dica embaixo da lista.
const KEYBOARD_ONLY_TIP: String = "F8 adianta o relógio · F11 tela cheia · L3/R3 = apertar o analógico"
## A visão do jogador (Fase 20): [valor no AppConfig, texto].
const VIEW_OPTIONS: Array[Array] = [["first", "Primeira pessoa"], ["third", "Terceira pessoa"]]
## A dica da caixa "Efeito de câmera" apagada na Leve (Fase 22.4).
const CAMERA_EFFECT_LOCKED_HINT: String = "só na Média e na Alta"

## Cada página fica dentro de uma rolagem (ScrollContainer): _pages são as
## rolagens (o que aparece e some) e _contents são as páginas de dentro.
var _pages: Array[Control] = []
var _contents: Array[Control] = []
var _current_page: int = 0
var _footer_controls: Array[Control] = []
var _tab_buttons: Array[Button] = []
var _tabs_row: HBoxContainer
var _tab_group: ButtonGroup
var _pages_holder: Control
## Páginas extras de quem usa o SettingsView (ex.: a aba "Casa" do computador),
## pedidas antes de o nó entrar na árvore: [nome, página].
var _pending_pages: Array[Array] = []
var _volume_sliders: Dictionary[String, HSlider] = {}
var _volume_values: Dictionary[String, Label] = {}
var _volume_save_timer: Timer
var _volumes_changed: bool = false
## Canais mexidos que ainda esperam gravar (só estes vão para o arquivo).
var _changed_buses: Dictionary[String, bool] = {}
var _controls_changed: bool = false
var _fullscreen_check: CheckButton
var _map_check: CheckButton
var _motion_check: CheckButton
var _view_buttons: Dictionary[String, Button] = {}
var _sensitivity_slider: HSlider
var _stick_slider: HSlider
var _fov_slider: HSlider
var _sensitivity_value: Label
var _stick_value: Label
var _fov_value: Label
var _quality_buttons: Dictionary[String, Button] = {}
var _quality_hint: Label
## "Efeito de câmera" (Fase 22.4): apagada na Leve, com a dica.
var _camera_effect_check: CheckButton
var _camera_effect_hint: Label
var _time_buttons: Dictionary[String, Button] = {}
var _sky_buttons: Dictionary[String, Button] = {}
var _weather_buttons: Dictionary[String, Button] = {}
var _friends_check: CheckButton
var _plates_check: CheckButton
var _key_field: LineEdit
var _steam_id_field: LineEdit
var _forget_key_button: Button
var _friends_status: Label
## A lista "Escondidos" (Fase 27.3): o que está na tela, [SteamID, nome] de cada um, e as
## linhas dela. São filhas diretas da página, para o foco andar de uma em uma.
var _friends_page: VBoxContainer
var _hidden_shown: Array = []
var _hidden_rows: Array[Control] = []
var _hidden_buttons: Array[Button] = []
## true enquanto os controles estão sendo preenchidos (não é o usuário mexendo).
var _refreshing: bool = false


func _ready() -> void:
	# O tema vem junto: a tela fica certa sozinha (teste), no menu de pausa e
	# dentro da tela do computador.
	theme = HubTheme.get_theme()
	add_theme_constant_override("separation", 18)
	add_child(_build_tabs())

	_pages_holder = Control.new()
	_pages_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_pages_holder)
	for page in [_build_sound_page(), _build_controls_page(), _build_friends_page()]:
		_put_page(page)
	for extra in _pending_pages:
		_add_page_now(extra[0], extra[1])
	_pending_pages.clear()

	_volume_save_timer = Timer.new()
	_volume_save_timer.one_shot = true
	_volume_save_timer.wait_time = VOLUME_SAVE_DELAY
	_volume_save_timer.timeout.connect(_save_volumes)
	add_child(_volume_save_timer)

	FriendsService.friends_changed.connect(_update_friends_status)
	FriendsService.friends_changed.connect(_update_hidden_list)
	FriendsService.problem.connect(_on_friends_problem)
	_show_page(0)


## Grava já o que ainda espera (volumes mexidos) e tira o foco dos campos.
func save_pending() -> void:
	_save_volumes()


# --- Abas ----------------------------------------------------------------------

func _build_tabs() -> Control:
	_tabs_row = HBoxContainer.new()
	_tabs_row.add_theme_constant_override("separation", 22)
	_tab_group = ButtonGroup.new()
	for tab_name in TAB_NAMES:
		_add_tab(tab_name)
	return _tabs_row


func _add_tab(tab_name: String) -> void:
	var index := _tab_buttons.size()
	var tab := Button.new()
	tab.text = tab_name
	tab.toggle_mode = true
	tab.button_group = _tab_group
	tab.theme_type_variation = &"HubTab"  # sublinhado claro na escolhida
	tab.pressed.connect(_show_page.bind(index))
	tab.gui_input.connect(_on_tab_input.bind(index))
	_tabs_row.add_child(tab)
	_tab_buttons.append(tab)


## Acrescenta uma aba depois das três de sempre (o menu de pausa não usa;
## o computador da casa põe a "Casa"). Se a página tiver refresh(), ele é
## chamado junto com o do SettingsView. Pode ser chamado antes de o nó entrar
## na árvore.
func add_page(tab_name: String, page: Control) -> void:
	if _pages_holder == null:
		_pending_pages.append([tab_name, page])
	else:
		_add_page_now(tab_name, page)


func _add_page_now(tab_name: String, page: Control) -> void:
	_add_tab(tab_name)
	_put_page(page).visible = false
	_link_focus()


## Põe a página dentro de uma rolagem que ocupa a área toda. A página estica
## na largura (sem rolagem para o lado) e a rolagem segue o foco: o item com
## foco nunca fica escondido. Devolve a rolagem.
func _put_page(page: Control) -> ScrollContainer:
	var scroll := make_scroll(page)
	_pages_holder.add_child(scroll)
	_pages.append(scroll)
	_contents.append(page)
	return scroll


## Uma rolagem que ocupa a área toda e leva a página dentro, esticada na
## largura (sem rolagem para o lado). Segue o foco: o item com foco nunca fica
## escondido. O menu de pausa usa a mesma para as telas Casa e Encontro.
static func make_scroll(page: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Uma folga à direita: a barra de rolagem não cobre os valores nem os botões.
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", SCROLL_GAP)
	margin.add_child(page)
	scroll.add_child(margin)
	return scroll


func _show_page(index: int) -> void:
	for i in _pages.size():
		_pages[i].visible = i == index
		_tab_buttons[i].set_pressed_no_signal(i == index)
	_current_page = index
	_link_focus()


## ←/→ numa aba trocam de aba (a página muda junto com o foco).
func _on_tab_input(event: InputEvent, index: int) -> void:
	if event.is_action_pressed("ui_right"):
		next_page()
	elif event.is_action_pressed("ui_left"):
		previous_page()
	else:
		return
	_tab_buttons[_current_page].accept_event()


## Os botões de trocar de aba do controle (LB e RB; ações criadas na 12.5),
## de qualquer lugar da tela.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventJoypadButton or event is InputEventKey):
		return
	if InputMap.has_action("tab_next") and event.is_action_pressed("tab_next"):
		next_page()
	elif InputMap.has_action("tab_prev") and event.is_action_pressed("tab_prev"):
		previous_page()
	else:
		return
	get_viewport().set_input_as_handled()


func next_page() -> void:
	_go_to_page(mini(_current_page + 1, _pages.size() - 1))


func previous_page() -> void:
	_go_to_page(maxi(_current_page - 1, 0))


func get_page() -> int:
	return _current_page


## Existe uma aba com esse nome?
func has_tab(tab_name: String) -> bool:
	for tab in _tab_buttons:
		if tab.text == tab_name:
			return true
	return false


## Vai para a aba de nome "tab_name" (ex.: "Amigos"). Devolve false se não existe.
func show_tab(tab_name: String) -> bool:
	for i in _tab_buttons.size():
		if _tab_buttons[i].text == tab_name:
			_go_to_page(i)
			return true
	return false


func _go_to_page(index: int) -> void:
	_show_page(index)
	_tab_buttons[index].grab_focus()


## Controles que ficam logo abaixo da última linha (o "‹ Voltar" do menu de
## pausa). O ↓ da última linha vai para o primeiro deles, e o ↑ deles volta
## para a última linha.
func set_footer_controls(controls: Array[Control]) -> void:
	_footer_controls = controls
	_link_focus()


## A ordem do foco por teclado e controle, montada à mão (a busca por
## geometria do Godot dá a volta pela tela e pula os botões lado a lado):
## a aba de agora › cada linha da página, de cima para baixo › o rodapé.
## ↓ e ↑ andam de linha em linha (para a primeira peça de cada uma); ←/→ andam
## dentro de uma linha de botões; num deslizador, ←/→ mudam o valor.
func _link_focus() -> void:
	if _pages.is_empty() or _tab_buttons.is_empty() or not is_inside_tree():
		return
	var tab := _tab_buttons[_current_page]
	var rows: Array[Array] = []  # cada linha: as peças focáveis dela, da esquerda para a direita
	for row in _contents[_current_page].get_children():
		var controls := focusable_in(row)
		if not controls.is_empty():
			rows.append(controls)
	var footer: Array[Control] = []
	for control in _footer_controls:
		if is_instance_valid(control) and control.visible and control.is_inside_tree():
			footer.append(control)
	# Do alto para baixo: [aba] [linhas...] [rodapé]
	var chain: Array[Array] = [[tab]]
	chain.append_array(rows)
	if not footer.is_empty():
		chain.append(footer)
	link_chain(chain)


## Liga a ordem do foco de uma lista de linhas (cada uma com as peças dela,
## da esquerda para a direita): ↓ e ↑ andam de linha em linha, dando a volta
## nas pontas; ←/→ andam dentro da linha e param nas pontas. Serve também às
## telas do menu de pausa (Casa, Encontro).
static func link_chain(chain: Array[Array]) -> void:
	for i in chain.size():
		var above: Control = chain[i - 1 if i > 0 else chain.size() - 1][0]
		var below: Control = chain[i + 1][0] if i + 1 < chain.size() else chain[0][0]
		var line: Array = chain[i]
		for j in line.size():
			var control: Control = line[j]
			control.focus_neighbor_top = control.get_path_to(above)
			control.focus_neighbor_bottom = control.get_path_to(below)
			if line.size() > 1:
				# Botões lado a lado: ←/→ param nas pontas (não saem da linha).
				control.focus_neighbor_left = control.get_path_to(line[maxi(j - 1, 0)])
				control.focus_neighbor_right = control.get_path_to(line[mini(j + 1, line.size() - 1)])


## As peças que aceitam foco debaixo de "node" (só as visíveis), em ordem.
static func focusable_in(node: Node) -> Array[Control]:
	var found: Array[Control] = []
	var control := node as Control
	if control != null:
		if not control.visible:
			return found
		if control.focus_mode != Control.FOCUS_NONE:
			found.append(control)
	for child in node.get_children():
		found.append_array(focusable_in(child))
	return found


## Ao abrir: o foco vai para a aba da página de agora (o teclado e o controle
## já começam daqui).
func grab_tab_focus() -> void:
	_tab_buttons[_current_page].grab_focus()


## Ao fechar: ninguém fica com o foco (as teclas voltam para o jogo).
func drop_focus() -> void:
	var owner := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if owner != null and is_ancestor_of(owner):
		owner.release_focus()


## Marca só o botão "value" num grupo de botões lado a lado.
func _choose(buttons: Dictionary[String, Button], value: String) -> void:
	for key in buttons:
		buttons[key].set_pressed_no_signal(key == value)


# --- Som e vídeo -----------------------------------------------------------------

func _build_sound_page() -> Control:
	var page := VBoxContainer.new()
	# 8 (era 12): com a linha Clima (19.6), a página ainda cabe numa tela de 900 px.
	page.add_theme_constant_override("separation", 8)
	page.add_child(_section("SOM"))
	for row_info in VOLUME_ROWS:
		var bus: String = row_info[0]
		var row := _row(row_info[1])
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 100.0
		slider.step = 1.0
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value_changed.connect(_on_volume_changed.bind(bus))
		row.add_child(slider)
		var value := HubTheme.label("", &"HubValue")
		value.custom_minimum_size = Vector2(36.0, 0.0)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value)
		page.add_child(row)
		_volume_sliders[bus] = slider
		_volume_values[bus] = value

	page.add_child(HubTheme.spacer(6))
	page.add_child(_section("VÍDEO"))
	var fullscreen_row := _row("Tela cheia")
	fullscreen_row.add_child(HubTheme.expander())
	_fullscreen_check = CheckButton.new()
	_fullscreen_check.toggled.connect(func(on: bool) -> void:
		if not _refreshing:
			HubWindow.set_fullscreen(on))
	fullscreen_row.add_child(_fullscreen_check)
	page.add_child(fullscreen_row)

	var map_row := _row("Bússola e mapa")
	map_row.add_child(HubTheme.expander())
	_map_check = CheckButton.new()
	_map_check.toggled.connect(func(on: bool) -> void:
		if not _refreshing:
			AppConfig.set_show_map(on))
	map_row.add_child(_map_check)
	page.add_child(map_row)

	var quality_row := _row("Qualidade")
	quality_row.add_child(_segmented(QUALITY_OPTIONS, _quality_buttons, _on_quality_chosen))
	page.add_child(quality_row)
	_quality_hint = HubTheme.label("", &"HubCaption")
	_quality_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_quality_hint)

	# Fase 22.4: a vinheta, o grão e a franja (CameraFinish). Só existem na
	# Média e na Alta: na Leve a caixa fica apagada, com a dica.
	var camera_effect_row := _row("Efeito de câmera")
	camera_effect_row.add_child(HubTheme.expander())
	# A dica fica na mesma linha (a página não cresce) e aparece só na Leve;
	# ela se lê também com o controle, que não mostra a dica do mouse.
	_camera_effect_hint = HubTheme.label(CAMERA_EFFECT_LOCKED_HINT, &"HubCaption")
	_camera_effect_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	camera_effect_row.add_child(_camera_effect_hint)
	_camera_effect_check = CheckButton.new()
	_camera_effect_check.toggled.connect(func(on: bool) -> void:
		if not _refreshing:
			AppConfig.set_camera_effect(on))
	camera_effect_row.add_child(_camera_effect_check)
	page.add_child(camera_effect_row)

	var time_row := _row("Hora")
	time_row.add_child(_segmented(TIME_OPTIONS, _time_buttons, _on_time_chosen))
	page.add_child(time_row)
	page.add_child(HubTheme.label(TIME_HINT, &"HubCaption"))

	var sky_row := _row("Céu")
	sky_row.add_child(_segmented(SKY_OPTIONS, _sky_buttons, AppConfig.set_sky))
	page.add_child(sky_row)

	var weather_row := _row("Clima")
	weather_row.add_child(_segmented(WEATHER_OPTIONS, _weather_buttons, AppConfig.set_weather))
	page.add_child(weather_row)
	return page


func _on_volume_changed(value: float, bus: String) -> void:
	_volume_values[bus].text = str(int(value))
	if _refreshing:
		return
	AppConfig.set_volume(bus, value / 100.0, false)  # ouve na hora...
	_volumes_changed = true
	_changed_buses[bus] = true
	_volume_save_timer.start()                         # ...e grava daqui a pouco


## Grava no config.cfg os volumes mexidos (se algum foi mexido).
func _save_volumes() -> void:
	_volume_save_timer.stop()
	if _volumes_changed:
		_volumes_changed = false
		for bus in _changed_buses:
			AppConfig.set_volume(bus, _volume_sliders[bus].value / 100.0)
		_changed_buses.clear()
	if _controls_changed:
		_controls_changed = false
		AppConfig.set_mouse_sensitivity(_sensitivity_slider.value / 100.0)
		AppConfig.set_stick_sensitivity(_stick_slider.value / 100.0)
		AppConfig.set_fov(_fov_slider.value)


func _on_quality_chosen(level: String) -> void:
	AppConfig.set_quality(level)
	_quality_hint.text = GraphicsQuality.describe(level)
	_update_camera_effect_lock(level)


## A caixa "Efeito de câmera" só vale com a luz de cinema (Média e Alta): na
## Leve ela fica apagada e a dica diz por quê. A marca continua a escolha salva.
func _update_camera_effect_lock(level: String) -> void:
	var allowed := GraphicsQuality.cinema_light(level)
	_camera_effect_check.disabled = not allowed
	_camera_effect_check.tooltip_text = "" if allowed else CAMERA_EFFECT_LOCKED_HINT
	_camera_effect_hint.visible = not allowed


func _on_time_chosen(mode: String) -> void:
	AppConfig.set_time_of_day(mode)


# --- Controles -----------------------------------------------------------------

func _build_controls_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.add_child(_section("TECLAS E CONTROLE"))
	var keys_box := VBoxContainer.new()
	keys_box.add_theme_constant_override("separation", 5)
	for control_info in CONTROL_ROWS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.add_theme_constant_override("separation", 10)
		row.add_child(_caps(control_info[0], false, 112.0))  # teclado
		row.add_child(_caps(control_info[1], true, 74.0))    # controle
		# A frase quebra a linha em vez de alargar o painel.
		var description := HubTheme.label(control_info[2], &"HubBodyLight")
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(description)
		keys_box.add_child(row)
	page.add_child(keys_box)
	var keyboard_tip := HubTheme.label(KEYBOARD_ONLY_TIP, &"HubCaption")
	keyboard_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(keyboard_tip)
	page.add_child(HubTheme.spacer(6))
	page.add_child(_section("CÂMERA"))
	var motion_row := _row("Balanço da câmera")
	motion_row.add_child(HubTheme.expander())
	_motion_check = CheckButton.new()
	_motion_check.toggled.connect(func(on: bool) -> void:
		if not _refreshing:
			AppConfig.set_camera_motion(on))
	motion_row.add_child(_motion_check)
	page.add_child(motion_row)
	var motion_hint := HubTheme.label("Balança ao andar, afunda ao pousar e abre a visão correndo. Desligue se der enjoo.",
			&"HubCaption")
	motion_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(motion_hint)
	var view_row := _row("Visão")
	view_row.add_child(_segmented(VIEW_OPTIONS, _view_buttons, AppConfig.set_view))
	page.add_child(view_row)
	_sensitivity_slider = _controls_slider(page, "Sensibilidade do mouse",
			AppConfig.MOUSE_SENSITIVITY_RANGE * 100.0, 5.0, _on_sensitivity_changed)
	_sensitivity_value = _last_slider_value
	_stick_slider = _controls_slider(page, "Sensibilidade do controle",
			AppConfig.MOUSE_SENSITIVITY_RANGE * 100.0, 5.0, _on_stick_changed)
	_stick_value = _last_slider_value
	_fov_slider = _controls_slider(page, "Campo de visão",
			AppConfig.FOV_RANGE, 1.0, _on_fov_changed)
	_fov_value = _last_slider_value
	return page


## Uma linha "nome — deslizador — valor" da aba Controles.
var _last_slider_value: Label

func _controls_slider(page: Control, title: String, limits: Vector2, step: float, on_change: Callable) -> HSlider:
	var row := _row(title)
	var slider := HSlider.new()
	slider.min_value = limits.x
	slider.max_value = limits.y
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(on_change)
	row.add_child(slider)
	_last_slider_value = HubTheme.label("", &"HubValue")
	_last_slider_value.custom_minimum_size = Vector2(48.0, 0.0)
	_last_slider_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_last_slider_value)
	page.add_child(row)
	return slider


func _on_sensitivity_changed(value: float) -> void:
	_sensitivity_value.text = "%.2f×" % (value / 100.0)
	if _refreshing:
		return
	AppConfig.set_mouse_sensitivity(value / 100.0, false)  # vale na hora...
	_controls_changed = true
	_volume_save_timer.start()                               # ...e grava daqui a pouco


func _on_stick_changed(value: float) -> void:
	_stick_value.text = "%.2f×" % (value / 100.0)
	if _refreshing:
		return
	AppConfig.set_stick_sensitivity(value / 100.0, false)
	_controls_changed = true
	_volume_save_timer.start()


func _on_fov_changed(value: float) -> void:
	_fov_value.text = "%d°" % int(value)
	if _refreshing:
		return
	AppConfig.set_fov(value, false)
	_controls_changed = true
	_volume_save_timer.start()


# --- Amigos --------------------------------------------------------------------

func _build_friends_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	var intro := HubTheme.label("Veja seus amigos na cidade: na porta do jogo que estão jogando, ou passeando pela vila e pela praça. "
			+ "É de graça e leva um minuto:", &"HubBodyLight")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(intro)
	# Os mesmos 3 passos do mural da casa (Fase 18.4).
	for step in FRIENDS_STEPS:
		var line := HubTheme.label(step, &"HubCaption")
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		page.add_child(line)

	var toggle_row := _row("Mostrar amigos")
	toggle_row.add_child(HubTheme.expander())
	_friends_check = CheckButton.new()
	_friends_check.toggled.connect(_on_friends_toggled)
	toggle_row.add_child(_friends_check)
	page.add_child(toggle_row)

	var plates_row := _row("Foto e nome acima dos amigos")
	plates_row.add_child(HubTheme.expander())
	_plates_check = CheckButton.new()
	_plates_check.toggled.connect(func(on: bool) -> void:
		if not _refreshing:
			AppConfig.set_friend_plates(on))
	plates_row.add_child(_plates_check)
	page.add_child(plates_row)

	page.add_child(HubTheme.label("Chave da Steam Web API"))
	_key_field = LineEdit.new()
	_key_field.secret = true  # é segredo: aparece como bolinhas
	page.add_child(_key_field)
	var link := LinkButton.new()
	link.text = "Pegar uma chave: steamcommunity.com/dev/apikey"
	link.pressed.connect(func() -> void: OS.shell_open(API_KEY_URL))
	page.add_child(link)

	page.add_child(HubTheme.spacer(4))
	page.add_child(HubTheme.label("ID Steam (opcional)"))
	_steam_id_field = LineEdit.new()
	_steam_id_field.placeholder_text = "vazio = descobrir sozinho pela Steam"
	page.add_child(_steam_id_field)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	var save := HubTheme.button("Salvar e conectar", true)
	save.pressed.connect(_save_friends)
	buttons.add_child(save)
	_forget_key_button = HubTheme.button("Apagar chave")
	_forget_key_button.pressed.connect(_forget_key)
	buttons.add_child(_forget_key_button)
	page.add_child(buttons)

	_friends_status = HubTheme.label("", &"HubCaption")
	_friends_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_friends_status)
	_friends_page = page
	return page


func _save_friends() -> void:
	var key := _key_field.text.strip_edges()
	if key.is_empty():
		key = AppConfig.get_web_api_key()  # campo vazio = manter a chave salva
	elif not (key.length() == 32 and key.is_valid_hex_number()):
		_set_friends_status("A chave tem 32 letras e números (0-9 e A-F). Confira e cole de novo.", &"HubStatusError")
		return
	var steam_id := _steam_id_field.text.strip_edges()
	if not steam_id.is_empty() and not (steam_id.length() == 17 and steam_id.is_valid_int()):
		_set_friends_status("O ID Steam tem 17 números (ex.: 7656119…). Ou deixe vazio.", &"HubStatusError")
		return
	AppConfig.set_friends_settings(key, steam_id, _friends_check.button_pressed)
	_key_field.text = ""
	FriendsService.restart()
	_refresh_friends_fields()
	_update_friends_status()


## "Mostrar amigos" vale na hora (não precisa clicar em Salvar).
func _on_friends_toggled(on: bool) -> void:
	if _refreshing:
		return
	AppConfig.set_friends_settings(AppConfig.get_web_api_key(), AppConfig.get_steam_id_override(), on)
	FriendsService.restart()
	_update_friends_status()


func _forget_key() -> void:
	AppConfig.set_friends_settings("", AppConfig.get_steam_id_override(), AppConfig.are_friends_enabled())
	FriendsService.restart()
	_refresh_friends_fields()
	_update_friends_status()


func _on_friends_problem(_message: String) -> void:
	_update_friends_status()


## Uma linha dizendo como estão os amigos agora.
func _update_friends_status() -> void:
	if _friends_status == null:
		return
	if not AppConfig.are_friends_enabled():
		_set_friends_status("Amigos desligados.", &"HubCaption")
	elif AppConfig.get_web_api_key().is_empty():
		_set_friends_status("Sem chave: cole a sua acima e clique em Salvar.", &"HubCaption")
	elif not FriendsService.get_problem().is_empty():
		_set_friends_status(FriendsService.get_problem().replace("\n", ". "), &"HubStatusError")
	elif FriendsService.is_enabled():
		var online := FriendsService.get_online_friends().size()
		_set_friends_status("Conectado · %d amigo%s online" % [online, "" if online == 1 else "s"], &"HubStatusOk")
	else:
		_set_friends_status("Conectando…", &"HubCaption")


## "variation": HubCaption (neutro), HubStatusOk ou HubStatusError.
func _set_friends_status(text: String, variation: StringName) -> void:
	_friends_status.text = text
	_friends_status.theme_type_variation = variation


## Refaz a lista "Escondidos", que só aparece com alguém nela. Os amigos chegam a cada minuto:
## se nada mudou, as linhas ficam como estão e o foco não se perde.
func _update_hidden_list() -> void:
	var entries: Array = []
	for steam_id in AppConfig.get_hidden_friends():
		var friend := FriendsService.get_friend(steam_id)
		entries.append([steam_id, friend.name if friend != null else UNKNOWN_FRIEND_NAME])
	if entries == _hidden_shown:
		return
	_hidden_shown = entries

	var with_focus := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var focused := _hidden_buttons.find(with_focus)
	for row in _hidden_rows:
		_friends_page.remove_child(row)
		row.queue_free()
	_hidden_rows.clear()
	_hidden_buttons.clear()

	if not entries.is_empty():
		_hidden_rows.append(HubTheme.spacer(4))
		_hidden_rows.append(_section("ESCONDIDOS"))
	for entry in entries:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var name_label := HubTheme.label(entry[1])
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(name_label)
		var button := HubTheme.button("Mostrar de novo")
		button.pressed.connect(AppConfig.show_friend.bind(entry[0]))
		row.add_child(button)
		_hidden_buttons.append(button)
		_hidden_rows.append(row)
	for row in _hidden_rows:
		_friends_page.add_child(row)
	_link_focus()

	# O foco estava num botão que saiu: vai para o do mesmo lugar, ou para a aba.
	if focused >= 0:
		if _hidden_buttons.is_empty():
			grab_tab_focus()
		else:
			_hidden_buttons[mini(focused, _hidden_buttons.size() - 1)].grab_focus()


# --- Preencher com os valores atuais -----------------------------------------------

func refresh() -> void:
	_refreshing = true
	for bus in _volume_sliders:
		_volume_sliders[bus].value = roundf(AppConfig.get_volume(bus) * 100.0)
		_volume_values[bus].text = str(int(_volume_sliders[bus].value))
	_fullscreen_check.button_pressed = HubWindow.is_fullscreen()
	_map_check.button_pressed = AppConfig.get_show_map()
	_motion_check.button_pressed = AppConfig.get_camera_motion()
	_choose(_view_buttons, AppConfig.get_view())
	_sensitivity_slider.value = roundf(AppConfig.get_mouse_sensitivity() * 100.0)
	_stick_slider.value = roundf(AppConfig.get_stick_sensitivity() * 100.0)
	_fov_slider.value = AppConfig.get_fov()
	var quality := AppConfig.get_quality()
	_choose(_quality_buttons, quality)
	_quality_hint.text = GraphicsQuality.describe(quality)
	_camera_effect_check.button_pressed = AppConfig.get_camera_effect()
	_update_camera_effect_lock(quality)
	_choose(_time_buttons, AppConfig.get_time_of_day())
	_choose(_sky_buttons, AppConfig.get_sky())
	_choose(_weather_buttons, AppConfig.get_weather())
	_plates_check.button_pressed = AppConfig.get_friend_plates()
	_refresh_friends_fields()
	_update_friends_status()
	_update_hidden_list()
	for i in range(TAB_NAMES.size(), _pages.size()):
		if _contents[i].has_method("refresh"):
			_contents[i].call("refresh")
	_refreshing = false
	_link_focus()


func _refresh_friends_fields() -> void:
	_friends_check.set_pressed_no_signal(AppConfig.are_friends_enabled())
	var has_key := not AppConfig.get_web_api_key().is_empty()
	# A chave salva NUNCA volta para a tela: o campo fica vazio e avisa.
	_key_field.text = ""
	_key_field.placeholder_text = "chave salva (deixe vazio para manter)" if has_key else "cole a chave aqui"
	_forget_key_button.visible = has_key
	_steam_id_field.text = AppConfig.get_steam_id_override()


# --- Peças de interface --------------------------------------------------------------

func _section(text: String) -> Label:
	return HubTheme.label(text, &"HubSection")


## Uma coluna de teclas desenhadas (do teclado, ou do controle com as cores do
## Xbox), com uma largura mínima para as colunas alinharem.
func _caps(labels: Array, pad: bool, width: float) -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	box.custom_minimum_size = Vector2(width, 0.0)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for key_label: String in labels:
		var cap := GameScreen.make_key_cap(key_label)
		if pad and InputDevice.PAD_COLORS.has(key_label):
			HubTheme.tint(cap.get_child(0), InputDevice.PAD_COLORS[key_label])
		box.add_child(cap)
	return box


## Linha "Nome ....... [controle]": o nome tem largura fixa.
func _row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var name_label := HubTheme.label(title)
	name_label.custom_minimum_size = Vector2(96.0, 0.0)
	row.add_child(name_label)
	return row


## Botões lado a lado em que só um fica escolhido (ex.: Leve | Média | Alta).
func _segmented(options: Array[Array], buttons: Dictionary[String, Button], on_choose: Callable) -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var group := ButtonGroup.new()
	for option in options:
		var button := Button.new()
		button.text = option[1]
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.theme_type_variation = &"HubSegment"  # o escolhido fica claro
		var value: String = option[0]
		button.pressed.connect(func() -> void:
			if not _refreshing:
				on_choose.call(value))
		box.add_child(button)
		buttons[value] = button
	return box
