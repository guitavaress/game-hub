extends SceneTree
## Teste do acabamento de câmera (Fase 22.4): a vinheta, o grão e a franja do
## CameraFinish, a opção "Efeito de câmera" e o debanding.
##
## A costura é "o que a câmera recebe": o teste mexe só pelo AppConfig (a
## qualidade, a opção e a visão) e pela entrada na casa, e confere o que o
## jogador realmente tem na tela:
##   - a camada fica abaixo do HUD e de toda outra camada da tela;
##   - aparece na Alta e na Média com a opção ligada, e some com a opção
##     desligada, na Leve e com o hub dormindo;
##   - o padrão é ligado (também sem a linha no arquivo), e a escolha fica salva;
##   - a caixa da tela de configurações fica apagada na Leve, com a dica;
##   - o debanding da janela acompanha a qualidade, e não a opção;
##   - dentro de casa e na 3ª pessoa, o acabamento continua.
## Roda no grupo da matriz (qualidade × horas × vista): o estado inicial é
## conferido contra a qualidade e a vista de onde ele partiu.
## Guarda o config.cfg no começo e devolve no fim.

const CONFIG := "user://config.cfg"
## Os valores de partida do shader (os do mock "combo2" da fase).
const SHADER_DEFAULTS: Dictionary = {"vignette": 0.35, "grain": 0.03, "fringe": 0.003}

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var backup := FileAccess.get_file_as_string(CONFIG)
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	var app := root.get_node("AppConfig")
	var hub_window := root.get_node("HubWindow")
	var finish_script: GDScript = load("res://components/camera_finish/camera_finish.gd")
	var start_quality: String = app.get_quality()
	var start_view: String = app.get_view()
	var start_effect: bool = app.get_camera_effect()

	print("== a opção no config.cfg ==")
	_check("o texto de quem instala tem camera_effect=true na seção [video]",
			app.DEFAULT_CONFIG_TEXT.contains("[video]") and app.VIDEO_SECTION_TEXT.contains("camera_effect=true"))
	# Um config.cfg de antes da opção não tem a linha: o padrão vem do getter.
	var memory: ConfigFile = app._config
	memory.erase_section_key("video", "camera_effect")
	_check("sem a linha no arquivo, o padrão é ligado", app.get_camera_effect() == true)
	memory.set_value("video", "camera_effect", start_effect)

	print("== o jogador na cidade ==")
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await process_frame
	var player = city.get_node("Player")
	var finish: CanvasLayer = player.get_camera_finish()
	var hud: CanvasLayer = player.get_hud()
	_check("o jogador criou o acabamento (CameraFinish)", finish != null and finish.get_script() == finish_script
			and finish.is_inside_tree())
	# Na matriz, parte da Leve ou da Alta, e da 1ª ou da 3ª pessoa.
	_check("partindo de %s, %s: aparece só com a luz de cinema e a opção (%s)" % [start_quality, start_view,
			"sim" if finish.visible else "não"],
			finish.visible == (start_effect and start_quality in ["alta", "media"]))
	_check("o debanding da janela parte da qualidade (%s)" % start_quality,
			root.use_debanding == (start_quality != "leve"))

	print("== a camada ==")
	_check("abaixo do HUD (%d < %d) e da tela padrão (0)" % [finish.layer, hud.layer],
			finish.layer < hud.layer and finish.layer < 0)
	var above: Array[String] = []
	for layer: Node in root.find_children("*", "CanvasLayer", true, false):
		if layer != finish and (layer as CanvasLayer).layer <= finish.layer:
			above.append("%s (%d)" % [layer.name, (layer as CanvasLayer).layer])
	_check("toda outra camada fica por cima (abaixo ou junto: %s)" % str(above), above.is_empty())
	var rect := finish.get_child(0) as ColorRect
	_check("uma tela inteira que deixa o clique passar", rect != null and finish.get_child_count() == 1
			and rect.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and rect.anchor_left == 0.0 and rect.anchor_top == 0.0 and rect.anchor_right == 1.0 and rect.anchor_bottom == 1.0)
	var material := rect.material as ShaderMaterial if rect != null else null
	var shader: Shader = material.shader if material != null else null
	_check("o shader lê a tela (canvas_item com hint_screen_texture)", shader != null
			and shader.code.contains("shader_type canvas_item") and shader.code.contains("hint_screen_texture"))
	# Sem janela, o servidor de desenho não devolve o padrão de um uniform: ele
	# é lido do código ("uniform float <nome> ... = <valor>;").
	for uniform_name: String in SHADER_DEFAULTS:
		var pattern := RegEx.create_from_string("uniform\\s+float\\s+%s\\b[^=;]*=\\s*([0-9.]+)\\s*;" % uniform_name)
		var found := pattern.search(shader.code) if shader != null else null
		var value: float = float(found.get_string(1)) if found != null else -1.0
		_check("o uniform %s parte de %s (%s)" % [uniform_name, str(SHADER_DEFAULTS[uniform_name]), str(value)],
				is_equal_approx(value, SHADER_DEFAULTS[uniform_name]))

	print("== a qualidade e a opção, pelo AppConfig ==")
	app.set_camera_effect(true)
	for level: String in ["alta", "media", "leve"]:
		app.set_quality(level)
		var cinema := level != "leve"
		_check("%s, ligado: %s" % [level, "aparece" if cinema else "some"], finish.visible == cinema)
		_check("%s: debanding %s" % [level, "ligado" if cinema else "desligado"], root.use_debanding == cinema)
		app.set_camera_effect(false)
		_check("%s, desligado: some" % level, not finish.visible)
		_check("%s: o debanding não segue a opção" % level, root.use_debanding == cinema)
		app.set_camera_effect(true)
	_check("na Leve e ligado, continua escondido", app.get_quality() == "leve" and not finish.visible)
	app.set_quality("alta")
	_check("de volta à Alta: aparece de novo, sem reabrir", finish.visible)

	print("== a escolha fica salva ==")
	app.set_camera_effect(false)
	_check("desligado: gravou camera_effect=false", "camera_effect=false" in FileAccess.get_file_as_string(CONFIG))
	_check("e na memória", app.get_camera_effect() == false)
	app.set_camera_effect(true)
	_check("ligado: gravou camera_effect=true", "camera_effect=true" in FileAccess.get_file_as_string(CONFIG))

	print("== a caixa \"Efeito de câmera\" ==")
	var view = load("res://ui/settings_view.gd").new()  # sem tipo: a classe usa autoloads
	root.add_child(view)
	await process_frame
	view.refresh()
	var check: CheckButton = view._camera_effect_check
	_check("a caixa existe e mostra a opção (ligada)", check != null and check.button_pressed)
	_check("na Alta: acesa, sem a dica", not check.disabled and not view._camera_effect_hint.visible)
	view._quality_buttons["leve"].pressed.emit()
	_check("na Leve (pelo botão da tela): apagada", app.get_quality() == "leve" and check.disabled)
	_check("com a dica \"só na Média e na Alta\"", view._camera_effect_hint.visible
			and view._camera_effect_hint.text == "só na Média e na Alta" and check.tooltip_text == view._camera_effect_hint.text)
	app.set_quality("media")
	view.refresh()
	_check("na Média (refresh): acesa de novo", not check.disabled and not view._camera_effect_hint.visible)
	check.button_pressed = false
	_check("desmarcar grava e esconde o acabamento na hora", app.get_camera_effect() == false and not finish.visible
			and "camera_effect=false" in FileAccess.get_file_as_string(CONFIG))
	check.button_pressed = true
	_check("marcar de novo o traz de volta", app.get_camera_effect() and finish.visible)
	app.set_camera_effect(false)
	view.refresh()
	_check("refresh() traz a opção desligada sem gravar de novo", not check.button_pressed and not app.get_camera_effect())
	app.set_camera_effect(true)
	view.queue_free()
	app.set_quality("alta")

	print("== o hub dormindo (um jogo aberto) ==")
	hub_window.sleep(false)
	await process_frame
	_check("dormindo: some (o grão com TIME redesenharia a janela coberta)", not finish.visible)
	hub_window.wake()
	await process_frame
	_check("acordado: volta", finish.visible)

	print("== dentro de casa ==")
	var home = city.get_home()
	player.teleport_to(home.get_spawn_transform())
	player.set_indoors(home.get_environment(), home.get_camera_attributes())
	await process_frame
	_check("em casa (set_indoors): o acabamento continua", player.is_indoors() and finish.visible
			and player.get_camera_finish() == finish)
	app.set_camera_effect(false)
	_check("em casa, a opção desligada esconde", not finish.visible)
	app.set_camera_effect(true)
	app.set_quality("leve")
	_check("em casa, na Leve, some", not finish.visible)
	app.set_quality("alta")

	print("== na 3ª pessoa ==")
	app.set_view("third")
	for i in 30:
		await process_frame
	_check("na 3ª pessoa: o acabamento continua", player.is_third_person() and finish.visible
			and player.get_camera_finish() == finish)
	app.set_view("first")
	for i in 30:
		await process_frame
	_check("de volta à 1ª pessoa: continua", not player.is_third_person() and finish.visible)

	print("== a captura (follow_config = false) ==")
	var frame := SubViewport.new()
	frame.size = Vector2i(64, 36)
	root.add_child(frame)
	var still: CanvasLayer = finish_script.new()
	still.set("follow_config", false)
	frame.add_child(still)
	_check("sem apply(), fica escondido", not still.visible)
	still.call("apply", "media", true)
	_check("apply(media, ligado): aparece", still.visible)
	app.set_camera_effect(false)
	_check("não segue o AppConfig (a opção da captura vale)", still.visible)
	app.set_camera_effect(true)
	still.call("apply", "leve", true)
	_check("apply(leve, ligado): some", not still.visible)
	frame.queue_free()

	# Devolve tudo como estava.
	app.set_quality(start_quality)
	app.set_view(start_view)
	app.set_camera_effect(start_effect)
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
