extends SceneTree
## Teste do SettingsView (Fase 9.6): monta a tela de configurações sozinha,
## sem menu de pausa, e confere que mexer nela grava no config.cfg.
## Guarda o config.cfg antes e devolve no fim. Nunca salva uma chave de API.

const CONFIG := "user://config.cfg"

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var backup := FileAccess.get_file_as_string(CONFIG)
	await process_frame
	var app = root.get_node("AppConfig")
	var view_script: GDScript = load("res://ui/settings_view.gd")
	var view = view_script.new()  # sem tipo: a classe usa autoloads
	root.add_child(view)
	await process_frame

	print("\n== montagem ==")
	_check("três abas e três páginas, cinco volumes (com a Voz, 21.8)", view._tab_buttons.size() == 3 and view._pages.size() == 3
		and view._volume_sliders.size() == 5 and view._volume_sliders.has("Música") and view._volume_sliders.has("Voz"))
	_check("só a primeira página aparece", view._pages[0].visible and not view._pages[1].visible)
	view.refresh()
	var shown: bool = app.get_show_map()
	_check("refresh() traz o valor do config", view._map_check.button_pressed == shown)

	print("\n== o volume da voz (21.8) ==")
	var voice_bus := AudioServer.get_bus_index("Voz")
	_check("o barramento Voz existe (o Voice cria)", voice_bus >= 0 and AudioServer.get_bus_send(voice_bus) == &"Master")
	var old_voice: float = app.get_volume("Voz")
	view._volume_sliders["Voz"].value = 40.0
	_check("vale na hora (memória e canal)", is_equal_approx(app.get_volume("Voz"), 0.4)
		and absf(AudioServer.get_bus_volume_db(voice_bus) - linear_to_db(0.4)) < 0.01)
	view.save_pending()
	_check("gravou voice_volume no config.cfg", "voice_volume=0.4" in FileAccess.get_file_as_string(CONFIG))
	app.set_volume("Voz", old_voice)
	view.refresh()
	_check("refresh() traz o volume da voz", is_equal_approx(view._volume_sliders["Voz"].value, roundf(old_voice * 100.0)))

	print("\n== qualidade ==")
	var old_quality: String = app.get_quality()
	var other := "leve" if old_quality != "leve" else "alta"
	view._quality_buttons[other].pressed.emit()
	_check("mudou na memória", app.get_quality() == other)
	_check("gravou no config.cfg", ('quality="%s"' % other) in FileAccess.get_file_as_string(CONFIG))

	print("\n== clima (19.6) ==")
	_check("a linha Clima tem os modos do AppConfig", view._weather_buttons.keys() == Array(app.WEATHER_MODES))
	view._weather_buttons["limpo"].pressed.emit()
	_check("sempre limpo: mudou na memória", app.get_weather() == "limpo")
	_check("gravou no config.cfg", 'weather="limpo"' in FileAccess.get_file_as_string(CONFIG))
	view.refresh()
	_check("refresh() marca o modo escolhido", view._weather_buttons["limpo"].button_pressed)
	view._weather_buttons["dinamico"].pressed.emit()
	_check("dinâmico de novo", app.get_weather() == "dinamico")

	print("\n== bússola e mapa ==")
	view._map_check.button_pressed = not shown
	_check("mudou na memória", app.get_show_map() == (not shown))
	_check("gravou no config.cfg", ("show_map=%s" % str(not shown).to_lower()) in FileAccess.get_file_as_string(CONFIG))

	print("\n== foto e nome acima dos amigos (25.7) ==")
	_check("ligada de fábrica", app.get_friend_plates() and view._plates_check.button_pressed)
	view._plates_check.button_pressed = false
	_check("desligar vale na hora", not app.get_friend_plates())
	_check("gravou no config.cfg", "friend_plates=false" in FileAccess.get_file_as_string(CONFIG))
	view.refresh()
	_check("refresh() traz a opção", not view._plates_check.button_pressed)
	view._plates_check.button_pressed = true
	_check("ligada de novo", app.get_friend_plates())

	print("\n== sensibilidade e campo de visão ==")
	view._sensitivity_slider.value = 150.0
	_check("sensibilidade vale na hora", is_equal_approx(app.get_mouse_sensitivity(), 1.5))
	view._fov_slider.value = 90.0
	_check("FOV vale na hora", is_equal_approx(app.get_fov(), 90.0))
	_check("o texto mostra o valor", view._fov_value.text == "90°" and view._sensitivity_value.text.begins_with("1.50"))
	view.save_pending()
	var text := FileAccess.get_file_as_string(CONFIG)
	_check("gravou no config.cfg", "mouse_sensitivity=1.5" in text and "fov=90.0" in text)
	app.set_fov(500.0, false)
	app.set_mouse_sensitivity(0.0, false)
	_check("os limites valem", is_equal_approx(app.get_fov(), 100.0) and is_equal_approx(app.get_mouse_sensitivity(), 0.5))
	app.set_fov(75.0)
	app.set_mouse_sensitivity(1.0)
	view.refresh()
	_check("refresh() traz os valores", is_equal_approx(view._fov_slider.value, 75.0) and is_equal_approx(view._sensitivity_slider.value, 100.0))

	print("\n== teclas ==")
	var has_interact := false
	for row in view_script.CONTROL_ROWS:
		if row[0] == ["E"] and row[1] == ["X"]:
			has_interact = true
	_check("linha nova do E (interagir)", has_interact)
	var has_mic := false
	for row in view_script.CONTROL_ROWS:
		if row[0] == ["T"] and row[1] == ["↑"]:
			has_mic = true
	_check("linha do microfone (T e ↑, 21.8)", has_mic)

	print("\n== aba Amigos: os 3 passos (Fase 18.4) ==")
	_check("show_tab vai para Amigos", view.show_tab("Amigos") and view.get_page() == 2 and view._pages[2].visible)
	_check("aba que não existe devolve false", not view.show_tab("Nada"))
	var steps := 0
	for label in view._pages[2].find_children("*", "Label", true, false):
		var line_text: String = (label as Label).text
		if line_text.begins_with("1. ") or line_text.begins_with("2. ") or line_text.begins_with("3. "):
			steps += 1
	_check("três passos numerados", steps == 3 and view_script.FRIENDS_STEPS.size() == 3)

	view.queue_free()
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	_check("config.cfg restaurado", FileAccess.get_file_as_string(CONFIG) == backup)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
