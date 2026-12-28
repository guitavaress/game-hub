extends SceneTree
## Teste do menu de pausa (P2.12). Guarda o config.cfg antes e devolve no fim.
## NUNCA salva uma chave de API (só testa a recusa de uma chave inválida).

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
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	for i in 60:
		await process_frame
	var app = root.get_node("AppConfig")
	var fade = root.get_node("ScreenFade")
	var player = city.get_node("Player")
	var menu = player.get_pause_menu()
	var lines_before := FileAccess.get_file_as_string(CONFIG).split("\n").size()

	print("\n== a UI escala com a janela (Fase 10.3) ==")
	_check("stretch canvas_items", root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS)
	_check("aspecto expand", root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND)
	_check("base 1280 × 720", root.content_scale_size == Vector2i(1280, 720))

	print("\n== Esc abre e fecha ==")
	await _esc()
	_check("abriu e pausou", menu.is_open() and paused)
	await _esc()
	_check("fechou e despausou", not menu.is_open() and not paused)

	print("\n== não abre durante a espera na porta ==")
	fade.set_door_charge(0.5, "Teste", Color.WHITE)
	await _esc()
	_check("continua fechado", not menu.is_open())
	fade.set_door_charge(0.0)

	print("\n== Configurações, Casa e Sistema (Fase 14.25, 21.6.1) ==")
	var tabs: Array = menu.get_settings()._tab_buttons.map(func(b: Button) -> String: return b.text)
	_check("as Configurações têm Som e vídeo, Controles e Amigos (%s)" % str(tabs),
			tabs.size() >= 3 and tabs.slice(0, 3) == ["Som e vídeo", "Controles", "Amigos"])
	_check("a Casa e o Encontro não são abas: são telas do menu", not tabs.has("Casa") and not tabs.has("Encontro"))
	_check("a tela Casa tem tema, móveis, paredes e néon", menu.get_home_view() != null
			and not menu.get_home_view()._theme_buttons.is_empty() and not menu.get_home_view()._neon_buttons.is_empty())
	var system_view = menu.get_system_view()
	_check("o Sistema só existe onde o hub abre ao entrar", (system_view != null) == (tabs.size() == 4 and tabs[3] == "Sistema"))

	print("\n== volume ==")
	menu.open()
	menu.get_row(SCREEN.SETTINGS).pressed.emit()
	var old_effects: float = app.get_volume("Efeitos")
	menu._settings._volume_sliders["Efeitos"].value = 37.0
	var bus := AudioServer.get_bus_index("Efeitos")
	_check("vale na hora (memória e canal)", is_equal_approx(app.get_volume("Efeitos"), 0.37)
		and absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(0.37)) < 0.01)
	_check("ainda não gravou", not "effects_volume=0.37" in FileAccess.get_file_as_string(CONFIG))
	menu.close()
	var text := FileAccess.get_file_as_string(CONFIG)
	_check("gravou ao fechar", "effects_volume=0.37" in text)
	_check("comentários preservados", "; Passos, portal, avisos." in text and "; Chave da Steam Web API" in text)

	print("\n== qualidade ==")
	menu.open()
	var env: Environment = city._environment
	menu._settings._quality_buttons["leve"].pressed.emit()
	_check("leve: sem SSR/SSAO, 3D em 50%", app.get_quality() == "leve" and not env.ssr_enabled
		and not env.ssao_enabled and is_equal_approx(root.scaling_3d_scale, 0.5))
	menu._settings._quality_buttons["media"].pressed.emit()
	_check("média: SSAO sim, SSR não, 3D 100%", not env.ssr_enabled and env.ssao_enabled
		and is_equal_approx(root.scaling_3d_scale, 1.0))
	menu._settings._quality_buttons["alta"].pressed.emit()
	_check("alta: tudo ligado", env.ssr_enabled and env.ssao_enabled)
	_check("gravou quality=\"alta\"", "quality=\"alta\"" in FileAccess.get_file_as_string(CONFIG))
	print("   dica: ", menu._settings._quality_hint.text)

	print("\n== hora ==")
	var times: Dictionary = menu._settings._time_buttons
	_check("cinco botões, os modos do AppConfig", times.keys() == Array(app.TIME_OF_DAY_MODES))
	await process_frame
	var row: Control = times["relogio"].get_parent()
	var last: Button = times["noite"]
	var page_edge: float = menu._settings._pages[0].get_global_rect().end.x
	var clipped: Array = times.values().filter(func(b: Button) -> bool: return b.size.x < b.get_minimum_size().x)
	_check("cabem na largura do painel (%.0f de %.0f)" % [last.get_global_rect().end.x, page_edge],
			last.get_global_rect().end.x <= page_edge and clipped.is_empty() and row.size.x > 0.0)
	var clock: Node = city._day_night
	# Parte sempre das 17h30: do relógio de verdade, às 22 h a noite já teria chegado.
	times["tarde"].pressed.emit()
	clock._process(clock.PASSAGE_MAX_SECONDS)
	for mode: Array in [["noite", 22.0], ["dia", 14.0], ["tarde", 17.5]]:
		times[mode[0]].pressed.emit()
		_check("%s: o tempo passa, em vez de cortar" % mode[0], clock.is_advancing() and app.get_time_of_day() == mode[0])
		clock._process(clock.PASSAGE_MAX_SECONDS)
		_check("   e para às %.1f h" % mode[1], absf(clock.current_hour() - float(mode[1])) < 0.01)
	_check("à tarde os postes ainda estão apagados", clock.get_night() < 0.01)
	times["ciclo"].pressed.emit()
	_check("ciclo: gravou no config.cfg e parte da hora da tela", "time_of_day=\"ciclo\"" in FileAccess.get_file_as_string(CONFIG)
			and absf(clock.current_hour() - 17.5) < 0.05)
	menu._settings._time_buttons["relogio"].pressed.emit()
	_check("volta ao relógio", app.get_time_of_day() == "relogio")

	print("\n== amigos: chave inválida é recusada ==")
	var key_before: String = app.get_web_api_key()
	menu._settings._show_page(2)
	_check("só a aba Amigos marcada", menu._settings._tab_buttons[2].button_pressed
		and not menu._settings._tab_buttons[0].button_pressed and menu._settings._pages[2].visible and not menu._settings._pages[0].visible)
	menu._settings._key_field.text = "abc"
	menu._settings._save_friends()
	_check("recusou sem gravar", app.get_web_api_key() == key_before and "32" in menu._settings._friends_status.text)
	print("   status: ", menu._settings._friends_status.text)
	_check("campo da chave é secreto", menu._settings._key_field.secret)
	menu._settings._key_field.text = ""
	menu.close()

	var lines_after := FileAccess.get_file_as_string(CONFIG).split("\n").size()
	_check("arquivo com o mesmo número de linhas", lines_after == lines_before)

	# Devolve o config.cfg como estava.
	app.set_volume("Efeitos", old_effects, false)
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	_check("config.cfg restaurado", FileAccess.get_file_as_string(CONFIG) == backup)

	print("\n== Sair com apps abertos pede confirmação (Fase 14.22) ==")
	var quit_button: Button = menu.get_quit_button()
	_check("sem apps abertos, o botão é o de sempre", quit_button.text == "Sair do hub")
	menu._quit_armed = false
	var sessions = root.get_node("AppSessions")
	sessions._titles[99] = "Terminal"  # um app "aberto" de mentira
	menu._on_quit_pressed()
	_check("1º clique só avisa", menu._quit_armed and quit_button.text.contains("vai fechar"))
	sessions._titles.erase(99)
	menu._disarm_quit()
	_check("fechar o menu desarma o aviso", quit_button.text == "Sair do hub" and not menu._quit_armed)

	print("\n== versão no pé (Fase 18.1, 21.6.1) ==")
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	var version_label := menu.find_child("VersionLabel", true, false) as Label
	_check("a versão existe no project.godot", version != "")
	_check("o pé mostra 'Game Hub ' + a versão", version_label != null
			and version_label.text == "Game Hub " + version)
	_check("o rótulo da versão não pega foco", version_label != null
			and version_label.focus_mode == Control.FOCUS_NONE)

	print("\n== Contar o que achei (Fase 18.5) ==")
	var fb_button: Button = menu.get_feedback_button()
	var fb_view: FeedbackView = menu.get_feedback_view()
	_check("o botão existe e a tela começa fechada", fb_button != null and fb_view != null and not fb_view.visible)
	await _esc()
	_check("pausa aberta", menu.is_open() and paused)
	fb_button.pressed.emit()
	await process_frame
	_check("o botão abre a tela e esconde a lista, o topo e o pé", fb_view.visible and not menu._list.visible
			and not menu._foot.visible and not menu._header.visible)
	await _esc()
	_check("o Esc fecha só a tela, não a pausa", not fb_view.visible and menu.is_open() and paused
			and menu._list.visible and menu._foot.visible)
	_check("o foco volta para o botão", fb_button.has_focus())
	fb_button.pressed.emit()
	await process_frame
	fb_view._back.pressed.emit()
	await process_frame
	_check("Voltar também devolve o foco", not fb_view.visible and fb_button.has_focus())
	await _esc()
	_check("outro Esc fecha a pausa", not menu.is_open() and not paused)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


func _esc() -> void:
	var esc := InputEventAction.new()
	esc.action = "release_mouse"
	esc.pressed = true
	Input.parse_input_event(esc)
	await process_frame
	await process_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
