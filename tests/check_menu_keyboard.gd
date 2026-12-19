extends SceneTree
## Teste do menu pelo teclado (Fase 12.4). Guarda o config.cfg antes e devolve
## no fim. Nunca grava uma chave de API.
##   - ao abrir a pausa, o foco começa no Continuar da lista; Enter nas
##     Configurações leva o foco para a aba; Esc volta à lista (Fase 21.6.1);
##   - setas e Enter fazem tudo: ↓ vai até o volume Geral, → sobe o volume;
##     ←/→ numa aba trocam de aba; Enter liga e desliga uma opção;
##   - Esc fecha; Tab e as setas não vazam para o jogo (a busca não abre);
##   - B (ui_cancel) fecha a busca, o mapa e o menu;
##   - no computador da casa, o teclado também navega, e o primeiro Esc só
##     tira o foco de um campo de texto (senão, devolve a câmera).

## As telas do menu (PauseMenu.Screen). A classe não pode ser citada num teste (usa autoload).
const SCREEN := {"LIST": 0, "SETTINGS": 1, "HOME": 2, "MEETING": 3}

const CONFIG := "user://config.cfg"

var failures := 0
var backup := ""


func _initialize() -> void:
	_run()


func _run() -> void:
	backup = FileAccess.get_file_as_string(CONFIG)
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(1.0).timeout
	var launcher = root.get_node("GameLauncher")
	launcher._poll_timer.paused = true
	var app = root.get_node("AppConfig")
	var player = city.get_node("Player")
	var menu = player.get_pause_menu()
	var settings = menu.get_settings()

	print("== Foco ao abrir ==")
	await _key(KEY_ESCAPE)
	_check("o menu abriu", menu.is_open())
	_check("a lista abre com o foco no Continuar", _focus() == menu.get_resume_button()
			and menu.get_screen() == SCREEN.LIST)
	await _key(KEY_DOWN)
	_check("↓ vai para a Casa", _focus() == menu.get_row(SCREEN.HOME))
	await _key(KEY_DOWN)
	_check("↓ vai para o Encontro", _focus() == menu.get_row(SCREEN.MEETING))
	await _key(KEY_DOWN)
	_check("↓ vai para as Configurações", _focus() == menu.get_row(SCREEN.SETTINGS))
	await _key(KEY_ENTER)
	_check("Enter abre as Configurações, com o foco na aba da página de agora",
			menu.get_screen() == SCREEN.SETTINGS and _focus() == settings._tab_buttons[0])

	print("== Setas e Enter ==")
	var volume_before: float = settings._volume_sliders["Master"].value
	await _key(KEY_DOWN)
	_check("↓ vai até o volume Geral", _focus() == settings._volume_sliders["Master"])
	await _key(KEY_LEFT)
	_check("← baixa o volume", settings._volume_sliders["Master"].value == volume_before - 1.0)
	_check("e vale na hora (config)", is_equal_approx(app.get_volume("Master"), (volume_before - 1.0) / 100.0))
	await _key(KEY_RIGHT)
	_check("→ sobe de volta", settings._volume_sliders["Master"].value == volume_before)
	await _key(KEY_UP)
	_check("↑ volta para a aba", _focus() == settings._tab_buttons[0])
	await _key(KEY_RIGHT)
	_check("→ na aba troca para Controles", settings.get_page() == 1 and settings._pages[1].visible
			and _focus() == settings._tab_buttons[1])
	var motion_before: bool = app.get_camera_motion()
	var steps := 0
	while _focus() != settings._motion_check and steps < 12:
		await _key(KEY_DOWN)
		steps += 1
	_check("↓ chega no 'Balanço da câmera' (em %d passos)" % steps, _focus() == settings._motion_check)
	await _key(KEY_ENTER)
	_check("Enter liga e desliga a opção", app.get_camera_motion() == (not motion_before))
	await _key(KEY_ENTER)
	_check("e de novo, volta", app.get_camera_motion() == motion_before)
	# Fase 20.2: a linha "Visão" (duas escolhas) pelo teclado.
	var view_before: String = app.get_view()
	var other_view := "third" if view_before == "first" else "first"
	await _key(KEY_DOWN)
	_check("↓ chega na linha 'Visão'", settings._view_buttons.values().has(_focus()))
	steps = 0
	while _focus() != settings._view_buttons[other_view] and steps < 3:
		await _key(KEY_RIGHT if other_view == "third" else KEY_LEFT)
		steps += 1
	_check("←/→ chegam em '%s'" % other_view, _focus() == settings._view_buttons[other_view])
	await _key(KEY_ENTER)
	_check("Enter escolhe a visão", app.get_view() == other_view)
	app.set_view(view_before)
	await _go_to(settings, settings._motion_check, KEY_UP)
	await _go_to(settings, settings._tab_buttons[1], KEY_UP)
	await _key(KEY_LEFT)
	_check("← na aba volta para Som e vídeo", settings.get_page() == 0)
	var quality_before: String = app.get_quality()
	var target := "media" if quality_before != "media" else "leve"
	steps = 0
	while not _is_quality_button(settings, _focus()) and steps < 12:
		await _key(KEY_DOWN)
		steps += 1
	_check("↓ chega na linha de qualidade (em %d passos)" % steps, _is_quality_button(settings, _focus()))
	steps = 0
	while _focus() != settings._quality_buttons[target] and steps < 4:
		await _key(KEY_RIGHT if _focus() == settings._quality_buttons["leve"] or target == "alta" else KEY_LEFT)
		steps += 1
	_check("←/→ chegam no botão '%s'" % target, _focus() == settings._quality_buttons[target])
	await _key(KEY_ENTER)
	_check("Enter escolhe a qualidade", app.get_quality() == target)
	app.set_quality(quality_before)

	print("== Tab e fechar ==")
	var search = player.get_game_search()
	await _key(KEY_TAB)
	_check("Tab não abre a busca com o menu aberto", not search.is_open())
	await _key(KEY_ESCAPE)
	_check("Esc nas Configurações volta à lista, sem fechar o menu", menu.is_open()
			and menu.get_screen() == SCREEN.LIST)
	_check("com o foco na linha de onde veio", _focus() == menu.get_row(SCREEN.SETTINGS))
	await _key(KEY_ESCAPE)
	_check("Esc na lista fecha o menu", not menu.is_open())
	_check("e ninguém fica com o foco", _focus() == null)

	print("== Voltar e a lista ==")
	menu.open()
	await process_frame
	await _key(KEY_ENTER)
	_check("Enter no Continuar fecha o menu", not menu.is_open())
	menu.open()
	await process_frame
	await _key(KEY_UP)
	_check("↑ do Continuar dá a volta até o 'Contar o que achei'", _focus() == menu.get_feedback_button())
	await _key(KEY_UP)
	_check("↑ vai para o 'Sair do hub'", _focus() == menu.get_quit_button())
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	_check("↓ duas vezes dá a volta até o Continuar", _focus() == menu.get_resume_button())
	menu.get_row(SCREEN.SETTINGS).grab_focus()
	await _key(KEY_ENTER)
	steps = 0
	while _focus() != menu.get_back_button() and steps < 40:
		await _key(KEY_DOWN)
		steps += 1
	_check("↓ da última linha das Configurações chega no 'Voltar' (em %d passos)" % steps,
			_focus() == menu.get_back_button())
	await _key(KEY_DOWN)
	_check("↓ do Voltar dá a volta até a aba", _focus() == settings._tab_buttons[settings.get_page()])
	await _key(KEY_UP)
	_check("↑ da aba vai para o Voltar", _focus() == menu.get_back_button())
	await _key(KEY_ENTER)
	_check("Enter no Voltar volta à lista, no foco das Configurações", menu.get_screen() == SCREEN.LIST
			and _focus() == menu.get_row(SCREEN.SETTINGS))
	menu.close()
	await process_frame

	print("== B (ui_cancel) fecha os painéis ==")
	menu.open()
	await process_frame
	await _action("ui_cancel")
	_check("B fecha o menu de pausa", not menu.is_open())
	search.open()
	await _action("ui_cancel")
	_check("B fecha a busca", not search.is_open())
	player.get_world_map().open()
	await _action("ui_cancel")
	_check("B fecha o mapa", not player.get_world_map().is_open())
	_check("sem painel aberto, B não abre o menu", not menu.is_open())

	print("== Computador da casa ==")
	var home = city.get_home()
	var fixture = load("res://tests/settings_screen.gd").install(home)
	var screen = fixture.screen
	var desk_settings = fixture.settings
	player.teleport_to(home.get_spawn_transform())
	player.set_indoors(home.get_environment(), home.get_camera_attributes())
	await _frames(3)
	player.focus_on(screen)
	await create_timer(1.0).timeout
	_check("o jogador está focado na tela", player.is_focused())
	var viewport: Viewport = screen._viewport
	_check("o foco do teclado começa na aba, dentro da tela", viewport.gui_get_focus_owner() == desk_settings._tab_buttons[0])
	var show_map_before: bool = app.get_show_map()
	steps = 0
	while viewport.gui_get_focus_owner() != desk_settings._map_check and steps < 12:
		await _key(KEY_DOWN)
		steps += 1
	_check("↓ chega no 'Bússola e mapa' (em %d passos)" % steps, viewport.gui_get_focus_owner() == desk_settings._map_check)
	await _key(KEY_ENTER)
	_check("Enter troca a opção", app.get_show_map() == (not show_map_before))
	await _key(KEY_ENTER)
	app.set_show_map(show_map_before)
	_check("o menu de pausa não abriu por baixo", not menu.is_open())
	await _key(KEY_ESCAPE)
	await create_timer(1.0).timeout
	_check("Esc sem campo de texto devolve a câmera de uma vez", not player.is_focused())
	_check("e o foco da tela foi solto", viewport.gui_get_focus_owner() == null)

	# Devolve o config.cfg como estava.
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## A tecla apertada e solta, entregue pela janela (como o teclado de verdade).
func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		root.push_input(event)
	await _frames(2)


## O toque de uma ação (como o botão B do controle): um evento de ação entregue
## à janela, igual ao que um InputEventJoypadButton vira.
func _action(action: String) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		root.push_input(event)
	await _frames(2)


## Aperta "keycode" até o foco chegar em "target" (no máximo 10 vezes).
func _go_to(_settings, target: Control, keycode: Key) -> void:
	var steps := 0
	while _focus() != target and steps < 10:
		await _key(keycode)
		steps += 1


## O botão está entre os de qualidade? (Sem usar "has" na lista tipada: o foco pode ser um deslizador.)
func _is_quality_button(settings, control: Control) -> bool:
	for button in settings._quality_buttons.values():
		if button == control:
			return true
	return false


func _focus() -> Control:
	return root.gui_get_focus_owner()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
