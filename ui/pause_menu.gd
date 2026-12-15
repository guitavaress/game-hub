class_name PauseMenu
extends CanvasLayer
## Menu de pausa (Esc): um painel de 580 px à esquerda, com a cidade atrás
## desfocada e escurecida. Abre numa LISTA curta de linhas grandes (Continuar,
## Casa, Encontro, Configurações, Sair do hub); cada linha abre a sua tela, com
## o "‹ Voltar" e o nome dela no topo (Fase 21.6.1). Esc ou B numa tela voltam
## à lista; Esc ou B na lista fecham o menu.
##
##   - Configurações: o SettingsView, com as abas Som e vídeo, Controles, Amigos
##     e, onde dá, Sistema (a Casa e o Sistema vieram do monitor do computador, 14.25);
##   - Casa: tema, móveis e cores (HomeSettingsView);
##   - Encontro: convidar e visitar amigos (MeetingView, Fase 21.6).
## "Contar o que achei" e a versão ficam numa linha pequena no pé.
##
## Com o menu aberto o mundo fica pausado. Ele não abre durante a espera na
## porta nem com um jogo abrindo ou rodando (aí o Esc é de outra coisa).
## Montado por código; medidas pensadas para 1280x720 (escala junto). Cores,
## fontes e caixas vêm do tema do hub (HubTheme).

signal opened
signal closed

## Qual tela está aparecendo. LIST é a lista de linhas grandes.
enum Screen { LIST, SETTINGS, HOME, MEETING }

## Larga o bastante para a linha "Clima" (cinco botões) e a tela Casa caberem sem alargar o painel.
const PANEL_WIDTH: float = 580.0
const BACKDROP_SHADER: Shader = preload("res://ui/pause_backdrop.gdshader")
## O título de cada tela (no lugar do "PAUSA").
const SCREEN_TITLES: Dictionary[int, String] = {
	Screen.LIST: "PAUSA",
	Screen.SETTINGS: "CONFIGURAÇÕES",
	Screen.HOME: "CASA",
	Screen.MEETING: "ENCONTRO",
}

var _settings: SettingsView
var _home_view: HomeSettingsView
var _system_view: SystemSettingsView
## A tela "Encontro": convidar e visitar amigos (Fase 21.6).
var _meeting_view: MeetingView
## As telas Casa e Encontro rolam quando não cabem (como as abas das Configurações).
var _home_scroll: ScrollContainer
var _meeting_scroll: ScrollContainer
var _screen: Screen = Screen.LIST
var _title: Label
var _header: Control
var _back_row: Control
var _back_button: Button
var _list: Control
## As linhas da lista: uma por tela, mais o Continuar e o Sair.
var _rows: Dictionary[int, Button] = {}
var _resume_button: Button
var _quit_button: Button
## O pé: "Contar o que achei · Game Hub 0.20.0".
var _foot: Control
## "Contar o que achei" (Fase 18.5): a tela de feedback troca de lugar com as telas.
var _feedback_button: Button
var _feedback_view: FeedbackView
## Sair com apps abertos pede um segundo clique (os apps fecham junto com o hub).
var _quit_armed: bool = false


func _ready() -> void:
	layer = 50
	# Continua funcionando com o mundo pausado (que é justamente quando aparece).
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop_material := ShaderMaterial.new()
	backdrop_material.shader = BACKDROP_SHADER
	backdrop.material = backdrop_material
	add_child(backdrop)

	var panel := PanelContainer.new()
	panel.theme = HubTheme.get_theme()
	panel.theme_type_variation = &"HubSidePanel"  # encostado na borda, sem cantos
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_right = PANEL_WIDTH
	add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	panel.add_child(column)

	column.add_child(_build_header())
	_list = _build_list()
	column.add_child(_list)

	_settings = SettingsView.new()
	_settings.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings.set_footer_controls([_back_button] as Array[Control])  # o ↓ da última linha chega no Voltar
	column.add_child(_settings)
	# A tela "Casa": tema, móveis e cores (Fase 13.8).
	_home_view = HomeSettingsView.new()
	_home_scroll = _add_screen(column, _home_view)
	# A tela "Encontro": abrir a casa para visita ou visitar um amigo (Fase 21.6).
	_meeting_view = MeetingView.new()
	_meeting_view.close_requested.connect(close)
	_meeting_view.layout_changed.connect(_on_meeting_layout_changed)
	_meeting_scroll = _add_screen(column, _meeting_view)
	# A aba "Sistema" das Configurações: abrir o hub ao entrar e o atalho. Só onde dá (Linux).
	_system_view = SystemSettingsView.new()
	if _system_view.autostart.supported():
		_settings.add_page("Sistema", _system_view)
	else:
		_system_view.free()
		_system_view = null

	_feedback_view = FeedbackView.new()
	_feedback_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_feedback_view.closed.connect(_on_feedback_closed)
	column.add_child(_feedback_view)
	column.add_child(HubTheme.line())
	_foot = _build_foot()
	column.add_child(_foot)

	_link_list()
	_apply_screen()
	GameLauncher.game_started.connect(_on_game_started)


func _input(event: InputEvent) -> void:
	# Aberto: Esc ou B (ui_cancel) voltam à lista, e na lista fecham.
	# Fechado: só o Esc abre.
	# Com a tela de feedback aberta, o Esc é dela (ela fecha só ela mesma).
	if visible and _feedback_view.visible:
		return
	if visible and (event.is_action_pressed("release_mouse") or event.is_action_pressed("ui_cancel")):
		if _screen == Screen.LIST:
			close()
		else:
			show_list()
		get_viewport().set_input_as_handled()
	elif not visible and event.is_action_pressed("release_mouse") and can_open():
		open()
		get_viewport().set_input_as_handled()


## Dá para abrir agora? Não durante a espera na porta, nem com o hub dormindo
## ou um jogo abrindo/rodando, nem durante a abertura.
func can_open() -> bool:
	var player := get_parent() as Player
	return not GameLauncher.is_busy() and not HubWindow.is_sleeping \
			and not ScreenFade.door_charge.visible and ScreenFade.get_amount() < 0.5 \
			and not (player != null and (player.in_intro or player.is_traveling() or player.is_overlay_open()))


## Abre sempre na lista, com o foco no Continuar.
func open() -> void:
	_disarm_quit()
	_feedback_view.close()
	_settings.refresh()
	_screen = Screen.LIST
	_apply_screen()
	visible = true
	_resume_button.grab_focus()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	opened.emit()


## Abre o menu já numa tela (ex.: "Amigos"), como o mural da casa pede.
## "Casa" e "Encontro" abrem a tela própria; "Som e vídeo", "Controles",
## "Amigos" e "Sistema" abrem as Configurações naquela aba. Devolve false se
## não dá para abrir agora ou se a tela não existe.
func open_tab(tab_name: String) -> bool:
	if visible or not can_open():
		return false
	var screen := Screen.SETTINGS
	if tab_name == "Casa":
		screen = Screen.HOME
	elif tab_name == "Encontro":
		screen = Screen.MEETING
	elif not _settings.has_tab(tab_name):
		return false
	open()
	_show_screen(screen)
	if screen == Screen.SETTINGS:
		_settings.show_tab(tab_name)
	return true


func close() -> void:
	if not visible:
		return
	_disarm_quit()
	_feedback_view.close()
	_settings.save_pending()
	_drop_focus()
	visible = false
	# Se o hub foi dormir com o menu aberto (jogo aberto por fora), quem cuida
	# da pausa e do mouse é o HubWindow.
	if not HubWindow.is_sleeping:
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func is_open() -> bool:
	return visible


## A tela que está aparecendo (LIST = a lista).
func get_screen() -> Screen:
	return _screen


## Volta à lista, com o foco na linha de onde se veio.
func show_list() -> void:
	_show_screen(Screen.LIST)


## As Configurações (abas Som e vídeo, Controles, Amigos e Sistema).
func get_settings() -> SettingsView:
	return _settings


## A tela "Casa" (tema, móveis e cores).
func get_home_view() -> HomeSettingsView:
	return _home_view


## A tela "Encontro" (convidar e visitar).
func get_meeting_view() -> MeetingView:
	return _meeting_view


## A aba "Sistema" (null onde o sistema não sabe abrir o hub ao entrar).
func get_system_view() -> SystemSettingsView:
	return _system_view


func _on_game_started(_app_id: int, _source: Node) -> void:
	close()


# --- Telas ---------------------------------------------------------------------

## O topo: o "‹ Voltar" (só nas telas) e o nome da tela no lugar do PAUSA.
func _build_header() -> Control:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	_header = header
	var back := HBoxContainer.new()
	back.add_theme_constant_override("separation", 8)
	_back_button = HubTheme.button("‹ Voltar")
	_back_button.pressed.connect(show_list)
	back.add_child(_back_button)
	back.add_child(KeyHint.create("back"))
	_back_row = back
	header.add_child(back)
	_title = HubTheme.label(SCREEN_TITLES[Screen.LIST], &"HubTitle")
	header.add_child(_title)
	return header


## Uma tela do menu (Casa, Encontro): o conteúdo dentro de uma rolagem.
func _add_screen(column: Control, content: Control) -> ScrollContainer:
	var scroll := SettingsView.make_scroll(content)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	return scroll


## Mostra a tela "screen" e leva o foco para ela.
func _show_screen(screen: Screen) -> void:
	var previous := _screen
	if previous == Screen.SETTINGS and screen != Screen.SETTINGS:
		_settings.save_pending()
	_screen = screen
	_apply_screen()
	match screen:
		Screen.LIST:
			# O foco volta para a linha de onde se veio.
			var origin: Button = _rows.get(previous, _resume_button)
			origin.grab_focus()
		Screen.SETTINGS:
			_settings.refresh()
			_settings.grab_tab_focus()
		Screen.HOME:
			_home_view.refresh()
			_focus_screen(_home_view)
		Screen.MEETING:
			_meeting_view.refresh()
			_focus_screen(_meeting_view)


## Só a tela de agora aparece (e o topo e o pé).
func _apply_screen() -> void:
	_header.visible = true
	_foot.visible = true
	_back_row.visible = _screen != Screen.LIST
	_title.text = SCREEN_TITLES[_screen]
	_list.visible = _screen == Screen.LIST
	_settings.visible = _screen == Screen.SETTINGS
	_home_scroll.visible = _screen == Screen.HOME
	_meeting_scroll.visible = _screen == Screen.MEETING


## A tela de dentro (a página da rolagem) que está aparecendo, ou null na lista.
func _screen_content() -> Control:
	match _screen:
		Screen.HOME:
			return _home_view
		Screen.MEETING:
			return _meeting_view
	return null


## Monta a ordem do foco da tela: o Voltar, depois cada linha de cima para
## baixo (←/→ andam dentro da linha), e o ↓ da última volta ao Voltar. Devolve as linhas.
func _link_screen(content: Control) -> Array[Array]:
	var chain: Array[Array] = [[_back_button]]
	for row in content.get_children():
		var controls := SettingsView.focusable_in(row)
		if not controls.is_empty():
			chain.append(controls)
	SettingsView.link_chain(chain)
	return chain


## O foco começa na primeira peça da tela (ou no Voltar, se a tela não tem nenhuma).
func _focus_screen(content: Control) -> void:
	var chain := _link_screen(content)
	var first: Control = chain[1][0] if chain.size() > 1 else _back_button
	first.grab_focus()


## O Encontro mostra e esconde botões (aberto, visitando...): refaz a ordem do foco.
func _on_meeting_layout_changed() -> void:
	if _screen == Screen.MEETING:
		_link_screen(_meeting_view)


## Ninguém fica com o foco quando o menu fecha (as teclas voltam para o jogo).
func _drop_focus() -> void:
	var owner := get_viewport().gui_get_focus_owner()
	if owner != null and is_ancestor_of(owner):
		owner.release_focus()


# --- A lista -------------------------------------------------------------------

func _build_list() -> Control:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_resume_button = _list_row("Continuar", KeyHint.create("back"))
	_resume_button.pressed.connect(close)
	list.add_child(_resume_button)
	list.add_child(HubTheme.spacer(4))
	for entry: Array in [["Casa", Screen.HOME], ["Encontro", Screen.MEETING], ["Configurações", Screen.SETTINGS]]:
		var row := _list_row(entry[0], _arrow())
		row.pressed.connect(_show_screen.bind(entry[1]))
		list.add_child(row)
		_rows[entry[1]] = row
	list.add_child(HubTheme.spacer(4))
	_quit_button = _list_row("Sair do hub")
	_quit_button.pressed.connect(_on_quit_pressed)
	list.add_child(_quit_button)
	return list


## Uma linha grande da lista. "tail" (opcional) é a peça pequena à direita
## (a seta de uma tela, ou a dica da tecla).
func _list_row(text: String, tail: Control = null) -> Button:
	var row := Button.new()
	row.text = text
	row.theme_type_variation = &"HubListRow"
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if tail != null:
		var overlay := HBoxContainer.new()
		overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		overlay.offset_left = 20.0
		overlay.offset_right = -20.0
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.add_child(HubTheme.expander())
		tail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		overlay.add_child(tail)
		row.add_child(overlay)
	return row


## A setinha que diz "abre uma tela".
func _arrow() -> Label:
	var arrow := HubTheme.label("›", &"HubLead")
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return arrow


## A ordem do foco da lista: de cima para baixo, dando a volta.
func _link_list() -> void:
	var chain: Array[Array] = [[_resume_button]]
	for screen: int in [Screen.HOME, Screen.MEETING, Screen.SETTINGS]:
		chain.append([_rows[screen]])
	chain.append([_quit_button])
	chain.append([_feedback_button])
	SettingsView.link_chain(chain)


# --- O pé ----------------------------------------------------------------------

## "Contar o que achei · Game Hub 0.20.0": uma linha pequena e discreta. Só o
## primeiro pedaço é botão (com foco); a versão não pega foco.
func _build_foot() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_feedback_button = Button.new()
	_feedback_button.text = "Contar o que achei"
	_feedback_button.theme_type_variation = &"HubFootLink"
	_feedback_button.pressed.connect(_open_feedback)
	row.add_child(_feedback_button)
	var dot := HubTheme.label("·", &"HubCaption")
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(dot)
	row.add_child(_build_version_label())
	return row


## A versão do hub, pequena e discreta no pé do menu. Vem do project.godot
## (application/config/version), nunca escrita aqui. Não pega foco.
func _build_version_label() -> Label:
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	var label := HubTheme.label("Game Hub %s" % version, &"HubCaption")
	label.name = "VersionLabel"
	label.focus_mode = Control.FOCUS_NONE
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Troca a tela de agora (e o topo e o pé) pela tela "Contar o que achei".
func _open_feedback() -> void:
	_disarm_quit()
	_settings.save_pending()
	_drop_focus()
	_header.visible = false
	_foot.visible = false
	_list.visible = false
	_settings.visible = false
	_home_scroll.visible = false
	_meeting_scroll.visible = false
	_feedback_view.open()


## A tela fechou: a tela de antes volta e o foco volta para o botão.
func _on_feedback_closed() -> void:
	_apply_screen()
	if visible:
		_feedback_button.grab_focus()


func get_feedback_view() -> FeedbackView:
	return _feedback_view


func get_feedback_button() -> Button:
	return _feedback_button


func get_quit_button() -> Button:
	return _quit_button


## O Continuar (a primeira linha da lista).
func get_resume_button() -> Button:
	return _resume_button


## A linha da lista que abre a tela "screen" (Screen.HOME, MEETING ou SETTINGS).
func get_row(screen: Screen) -> Button:
	return _rows[screen]


## O "‹ Voltar" do topo das telas.
func get_back_button() -> Button:
	return _back_button


## Sem apps nos telões, sai na hora. Com apps, o primeiro clique avisa
## ("3 apps abertos vão fechar") e o segundo sai.
func _on_quit_pressed() -> void:
	var count := AppSessions.window_count()
	if count > 0 and not _quit_armed:
		_quit_armed = true
		_quit_button.text = "%d apps abertos vão fechar. Sair?" % count if count > 1 else "1 app aberto vai fechar. Sair?"
		return
	HubWindow.quit_hub()


func _disarm_quit() -> void:
	_quit_armed = false
	if _quit_button != null:
		_quit_button.text = "Sair do hub"
