extends SceneTree
## Teste do menu de pausa em lista (Fase 21.6.1). Confere:
##   - o Esc abre numa lista de linhas grandes (Continuar, Casa, Encontro,
##     Configurações, Sair do hub), com o foco no Continuar e o título PAUSA;
##   - cada linha abre a sua tela, com o "‹ Voltar" e o nome da tela no topo;
##   - Esc e Voltar levam de volta à lista, com o foco na linha de onde veio;
##     Esc na lista fecha o menu;
##   - open_tab continua abrindo cada tela (e a aba certa das Configurações);
##   - "Contar o que achei" e a versão ficam numa linha pequena no pé;
##   - nada passa por baixo de nada: a página que não cabe rola, e o item com
##     foco fica dentro da área visível (acima do pé).
## Não grava nada no config.cfg.


## As telas do menu (PauseMenu.Screen). A classe não pode ser citada num teste (usa autoload).
const SCREEN := {"LIST": 0, "SETTINGS": 1, "HOME": 2, "MEETING": 3}

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	for i in 60:
		await process_frame
	var player = city.get_node("Player")
	var menu = player.get_pause_menu()

	print("== a lista ==")
	await _esc()
	_check("o Esc abre na lista", menu.is_open() and menu.get_screen() == SCREEN.LIST and menu._list.visible)
	_check("o título é PAUSA e não há Voltar", menu._title.text == "PAUSA" and not menu._back_row.visible)
	var texts: Array = [menu.get_resume_button().text, menu.get_row(SCREEN.HOME).text,
			menu.get_row(SCREEN.MEETING).text, menu.get_row(SCREEN.SETTINGS).text, menu.get_quit_button().text]
	_check("cinco linhas: %s" % str(texts), texts == ["Continuar", "Casa", "Encontro", "Configurações", "Sair do hub"])
	_check("as linhas usam o estilo grande do tema", menu.get_resume_button().theme_type_variation == &"HubListRow"
			and menu.get_row(SCREEN.HOME).theme_type_variation == &"HubListRow")
	_check("o foco começa no Continuar", root.gui_get_focus_owner() == menu.get_resume_button())
	_check("nenhuma tela aparece junto da lista", not menu.get_settings().visible and not menu._home_scroll.visible
			and not menu._meeting_scroll.visible)

	print("== o pé ==")
	var foot_link: Button = menu.get_feedback_button()
	var version_label := menu.find_child("VersionLabel", true, false) as Label
	_check("'Contar o que achei' é um link pequeno e focável", foot_link.text == "Contar o que achei"
			and foot_link.theme_type_variation == &"HubFootLink" and foot_link.focus_mode == Control.FOCUS_ALL)
	_check("a versão está na mesma linha e não pega foco", version_label != null
			and version_label.get_parent() == foot_link.get_parent() and version_label.focus_mode == Control.FOCUS_NONE)
	_check("o pé fica abaixo da lista", menu._foot.get_global_rect().position.y
			>= menu.get_quit_button().get_global_rect().end.y)

	print("== cada linha abre a sua tela ==")
	var cases: Array = [
		[SCREEN.HOME, "CASA", menu._home_scroll],
		[SCREEN.MEETING, "ENCONTRO", menu._meeting_scroll],
		[SCREEN.SETTINGS, "CONFIGURAÇÕES", menu.get_settings()],
	]
	for entry: Array in cases:
		var screen: int = entry[0]
		menu.get_row(screen).pressed.emit()
		await process_frame
		var content: Control = entry[2]
		_check("%s: abre a tela, com o nome no lugar do PAUSA e o Voltar" % entry[1], menu.get_screen() == screen
				and menu._title.text == entry[1] and menu._back_row.visible and content.visible and not menu._list.visible)
		await _esc()
		_check("%s: Esc volta à lista, sem fechar o menu" % entry[1], menu.is_open() and menu.get_screen() == SCREEN.LIST
				and menu._title.text == "PAUSA")
		_check("%s: o foco volta para a linha de onde veio" % entry[1], root.gui_get_focus_owner() == menu.get_row(screen))
		menu.get_row(screen).pressed.emit()
		await process_frame
		menu.get_back_button().pressed.emit()
		await process_frame
		_check("%s: o Voltar também volta à lista, no mesmo foco" % entry[1], menu.get_screen() == SCREEN.LIST
				and root.gui_get_focus_owner() == menu.get_row(screen))
	_check("Casa: o foco começa numa peça da tela", _open_and_focus(menu, SCREEN.HOME))
	menu.show_list()
	_check("B (ui_cancel) também volta à lista", await _cancel_from(menu, SCREEN.SETTINGS))
	await _esc()
	_check("Esc na lista fecha o menu", not menu.is_open() and not paused)

	print("== open_tab continua valendo ==")
	var settings = menu.get_settings()
	for entry: Array in [["Amigos", 2], ["Som e vídeo", 0], ["Controles", 1]]:
		var opened: bool = menu.open_tab(entry[0])
		await process_frame
		_check("open_tab(%s) abre as Configurações naquela aba" % entry[0], opened and menu.is_open()
				and menu.get_screen() == SCREEN.SETTINGS and settings.get_page() == entry[1] and settings.visible)
		menu.close()
	_check("open_tab(Casa) abre a tela Casa", menu.open_tab("Casa") and menu.get_screen() == SCREEN.HOME
			and menu._home_scroll.visible)
	menu.close()
	_check("open_tab(Encontro) abre a tela Encontro", menu.open_tab("Encontro") and menu.get_screen() == SCREEN.MEETING
			and menu._meeting_scroll.visible)
	menu.close()
	if menu.get_system_view() != null:
		_check("open_tab(Sistema) abre as Configurações no Sistema", menu.open_tab("Sistema")
				and menu.get_screen() == SCREEN.SETTINGS and settings.get_page() == 3)
		menu.close()
	_check("uma tela que não existe devolve false e não abre", not menu.open_tab("Nada") and not menu.is_open())
	menu.open()
	_check("reabrir começa sempre na lista", menu.get_screen() == SCREEN.LIST)
	menu.close()

	print("== nada passa por baixo de nada ==")
	var panel_width: float = menu._list.get_parent().get_parent().size.x
	var widened: Array = []
	for screen: int in [SCREEN.LIST, SCREEN.HOME, SCREEN.MEETING, SCREEN.SETTINGS]:
		menu.open()
		if screen != SCREEN.LIST:
			menu.get_row(screen).pressed.emit()
		for tab in ["Som e vídeo", "Controles", "Amigos"]:
			if screen == SCREEN.SETTINGS:
				menu.get_settings().show_tab(tab)
			await _frames(3)
			if absf(menu._list.get_parent().get_parent().size.x - 580.0) > 0.5:
				widened.append("%d/%s" % [screen, tab])
		menu.close()
	_check("nenhuma tela alarga o painel além dos 580 px (%s)" % str(widened), widened.is_empty() and panel_width == 580.0)
	root.size = Vector2i(1280, 720)  # a janela de base: é onde a página de Controles não cabe
	await _frames(4)
	menu.open_tab("Controles")
	await _frames(4)
	var page_scroll: ScrollContainer = settings._pages[1]
	var foot_top: float = menu._foot.get_global_rect().position.y
	_check("a área das Configurações termina acima do pé", page_scroll.get_global_rect().end.y <= foot_top + 1.0)
	var last_slider: Control = settings._fov_slider
	last_slider.grab_focus()
	await _frames(6)
	var slider_rect := last_slider.get_global_rect()
	var scroll_rect := page_scroll.get_global_rect()
	_check("a página de Controles rola (não cabe na altura)", page_scroll.get_v_scroll_bar().max_value
			> page_scroll.get_v_scroll_bar().page + 1.0)
	_check("o último item (campo de visão) fica visível dentro da área, acima do pé",
			slider_rect.position.y >= scroll_rect.position.y - 1.0 and slider_rect.end.y <= scroll_rect.end.y + 1.0
			and slider_rect.end.y <= foot_top + 1.0)
	print("   rolagem: %d de %d (área %d)" % [page_scroll.scroll_vertical, page_scroll.get_v_scroll_bar().max_value,
			page_scroll.size.y])
	settings._tab_buttons[0].grab_focus()
	await _frames(2)
	menu.close()

	_check("SABOTAGEM de propósito: o job final tem que ficar vermelho", false)
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## Abre a tela pela linha e devolve se o foco está dentro dela (e não no Voltar).
func _open_and_focus(menu, screen: int) -> bool:
	menu.get_row(screen).pressed.emit()
	var owner := root.gui_get_focus_owner()
	return owner != null and owner != menu.get_back_button() and menu._screen_content().is_ancestor_of(owner)


## Abre a tela e aperta B (ui_cancel): volta à lista?
func _cancel_from(menu, screen: int) -> bool:
	menu.get_row(screen).pressed.emit()
	await process_frame
	var event := InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	await process_frame
	return menu.is_open() and menu.get_screen() == SCREEN.LIST


func _esc() -> void:
	var esc := InputEventAction.new()
	esc.action = "release_mouse"
	esc.pressed = true
	Input.parse_input_event(esc)
	await process_frame
	await process_frame


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
