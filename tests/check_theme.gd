extends SceneTree
## Teste do tema do hub (Fase 12.1):
##   - o tema tem as variações e só os 5 tamanhos de letra;
##   - o SettingsView sozinho, o menu de pausa e a tela do computador não têm
##     estilo solto (nenhuma cor, fonte, tamanho ou caixa escrita no nó);
##   - dentro do SubViewport do computador, o texto usa o mesmo tema;
##   - (12.2) a busca, o metrô, o mapa, os avisos e o cartão de controles
##     também ficam sem estilo solto. A única exceção é a cor que vem de dado
##     (o neon do bairro), marcada por HubTheme.tint;
##   - (25.15) o provador, com todas as abas, também;
##   - (12.3) o HUD (cartão do que se olha, bússola), o título do bairro, a
##     carga da porta, a tela "Abrindo"/"Jogando", o splash e a mensagem da
##     cortina também;
##   - (Ambiente E.6) toda raiz de UI é descoberta sozinha, sem lista à mão: os
##     scripts `extends CanvasLayer` de ui/, player/, components/ e worlds/ são
##     criados e varridos, e os que criam `CanvasLayer.new()` são lidos como
##     texto. Uma CanvasLayer não herda tema (o caso do aviso do microfone,
##     21.8.1): todo nó com texto precisa ter, acima dele, um Control com o
##     tema do hub.
## Os espaçamentos ("separation") podem ficar no nó: são arrumação, não estilo.

## Pastas varridas atrás de raízes de UI (CanvasLayer).
const UI_DIRS: Array[String] = ["res://ui", "res://player", "res://components", "res://worlds"]
## Sem lista de exceções: uma camada sem texto (o ColorRect do fade, o campo da
## luneta) passa pela própria regra, que só olha nós com texto. Se um dia
## precisar de exceção, escreva aqui o nome e o motivo.

const SIZES: Array[int] = [14, 16, 20, 28, 46]
const VARIATIONS: Dictionary = {
	&"HubCaption": &"Label", &"HubBody": &"Label", &"HubBodyLight": &"Label", &"HubValue": &"Label",
	&"HubLead": &"Label", &"HubTitle": &"Label", &"HubSection": &"Label", &"HubBrand": &"Label",
	&"HubKeyLabel": &"Label", &"HubStatusOk": &"Label", &"HubStatusError": &"Label",
	&"HubButtonPrimary": &"Button", &"HubTab": &"Button", &"HubSegment": &"Button",
	&"HubPanel": &"PanelContainer", &"HubPanelStrong": &"PanelContainer",
	&"HubSidePanel": &"PanelContainer", &"HubScreen": &"PanelContainer", &"HubKeyCap": &"PanelContainer",
	&"HubRow": &"PanelContainer", &"HubRowSelected": &"PanelContainer",
	&"HubToastInfo": &"PanelContainer", &"HubToastError": &"PanelContainer", &"HubToastSession": &"PanelContainer",
	&"HubOverlineInfo": &"Label", &"HubOverlineError": &"Label", &"HubOverlineSession": &"Label",
}

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var theme_script: GDScript = load("res://ui/hub_theme.gd")
	var theme: Theme = theme_script.get_theme()

	print("== O tema ==")
	_check("é sempre o mesmo objeto", theme == theme_script.get_theme())
	var missing: Array[String] = []
	for variation in VARIATIONS:
		if theme.get_type_variation_base(variation) != VARIATIONS[variation]:
			missing.append(String(variation))
	_check("as %d variações existem, cada uma com a base certa (faltando: %s)" % [VARIATIONS.size(), missing],
			missing.is_empty())
	var sizes := {}
	sizes[theme.default_font_size] = true
	for type in theme.get_font_size_type_list():
		for item in theme.get_font_size_list(type):
			sizes[theme.get_font_size(item, type)] = true
	# Os 5 tamanhos do hub, mais as constantes nomeadas das telas que cobrem tudo.
	var allowed: Array[int] = SIZES.duplicate()
	allowed.append_array([theme_script.SIZE_FULLSCREEN_BRAND, theme_script.SIZE_FULLSCREEN_NAME,
			theme_script.SIZE_FULLSCREEN_PLAYING, theme_script.SIZE_FULLSCREEN_NUMBER, theme_script.SIZE_FULLSCREEN_STATUS])
	var extra := sizes.keys().filter(func(size: int) -> bool: return not allowed.has(size))
	print("   tamanhos usados: ", sizes.keys())
	_check("só os 5 tamanhos de letra e os das telas cheias (fora da lista: %s)" % str(extra), extra.is_empty())
	var hub_sizes := sizes.keys().filter(func(size: int) -> bool: return size < 90 and size != 72 and size != 52 and size != 24)
	_check("fora das telas cheias, só os 5 tamanhos (%s)" % str(hub_sizes), hub_sizes.all(func(size: int) -> bool: return SIZES.has(size)))
	_check("um raio só nos botões e painéis", _radii(theme).size() <= 2)  # o raio e o 0 (sem canto)
	_check("o foco tem uma borda visível", theme.get_stylebox("focus", "Button") is StyleBoxFlat
			and (theme.get_stylebox("focus", "Button") as StyleBoxFlat).border_width_left >= 2)

	print("== SettingsView sozinho ==")
	var view = load("res://ui/settings_view.gd").new()  # sem tipo: usa autoloads
	root.add_child(view)
	await process_frame
	view.refresh()
	_check("usa o tema do hub", view.theme == theme)
	_check_clean("o SettingsView", view)
	_check("a aba escolhida usa a variação de aba", view._tab_buttons[0].theme_type_variation == &"HubTab")
	_check("o texto do deslizador resolve para 16 px", view._volume_values["Master"].get_theme_font_size("font_size") == 16)
	view.queue_free()

	print("== Menu de pausa ==")
	var menu = load("res://ui/pause_menu.gd").new()
	root.add_child(menu)
	await process_frame
	_check_clean("o menu de pausa", menu)
	var title := _find_label(menu, "PAUSA")
	_check("o título PAUSA usa o tamanho de título (28)", title != null
			and title.get_theme_font_size("font_size") == theme_script.SIZE_TITLE)
	menu.queue_free()

	print("== Tela do computador ==")
	var desk = load("res://worlds/home/computer_desk.gd").new()
	root.add_child(desk)
	await process_frame
	# Os monitores (14.28) desenham o "SEM SINAL" eles mesmos (DeskMonitorView), sem Label.
	_check("o conteúdo do monitor é a imagem da saída", desk.get_screen().get_content() is DeskMonitorView)
	_check("são três monitores", desk.get_screens().size() == 3)
	desk.queue_free()

	await _check_ui_roots(theme)
	await _check_panels(theme)
	await _check_hud_and_fullscreen(theme)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## Descobre sozinho as raízes de UI (E.6): caminho estático e dinâmico juntos.
func _check_ui_roots(theme: Theme) -> void:
	print("== Raízes de UI descobertas ==")
	var layer_scripts: Array[String] = []
	var creators: Array[String] = []
	for dir in UI_DIRS:
		_scan_scripts(dir, layer_scripts, creators)
	print("   scripts que são CanvasLayer: ", layer_scripts.size(), "; que criam CanvasLayer.new(): ", creators)
	_check("a descoberta achou as camadas conhecidas (%d)" % layer_scripts.size(), layer_scripts.size() >= 8)

	# Estático: quem cria uma CanvasLayer por código tem que pôr o tema do hub.
	for path in creators:
		var text := FileAccess.get_file_as_string(path)
		_check("%s cria CanvasLayer e põe o tema do hub" % path, text.contains("get_theme()"))

	# Dinâmico: cria cada camada, deixa montar e varre.
	for path in layer_scripts:
		var script: GDScript = load(path)
		var layer = script.new() if script.can_instantiate() else null
		if layer == null:
			_check("%s pôde ser criado sem argumentos" % path, false)
			continue
		root.add_child(layer)
		await process_frame
		await process_frame
		_check_layer_theme(path, layer, theme)
		layer.queue_free()
	# A camada global do fade (autoload) e as peças que ela guarda.
	_check_layer_theme("ScreenFade (autoload)", root.get_node("ScreenFade"), theme)


## Todo nó com texto debaixo da camada precisa de um Control com o tema do hub acima.
func _check_layer_theme(what: String, layer: Node, theme: Theme) -> void:
	var bad: Array[String] = []
	for child in layer.get_children():
		_find_unthemed(child, false, theme, bad)
	if not bad.is_empty():
		print("   sem o tema do hub: ", bad.slice(0, 12))
	_check("%s: todo texto tem o tema do hub (%d sem)" % [what, bad.size()], bad.is_empty())


func _find_unthemed(node: Node, themed: bool, theme: Theme, bad: Array[String]) -> void:
	var control := node as Control
	if control != null and control.theme == theme:
		themed = true
	if not themed and (node is Label or node is BaseButton or node is LineEdit or node is TextEdit
			or node is RichTextLabel or node is ItemList or node is Tree):
		bad.append(str(node.get_path()) if node.is_inside_tree() else str(node.name))
	for child in node.get_children():
		_find_unthemed(child, themed, theme, bad)


func _scan_scripts(dir: String, layer_scripts: Array[String], creators: Array[String]) -> void:
	for sub in DirAccess.get_directories_at(dir):
		_scan_scripts(dir + "/" + sub, layer_scripts, creators)
	for file in DirAccess.get_files_at(dir):
		if not file.ends_with(".gd"):
			continue
		var path := dir + "/" + file
		var text := FileAccess.get_file_as_string(path)
		if text.contains("\nextends CanvasLayer") or text.begins_with("extends CanvasLayer"):
			layer_scripts.append(path)
		if text.contains("CanvasLayer.new()"):
			creators.append(path)


## A busca, o metrô, o mapa, os avisos e o cartão de controles (Fase 12.2).
func _check_panels(theme: Theme) -> void:
	print("== Painéis ==")
	var search = load("res://ui/game_search.gd").new()
	root.add_child(search)
	await process_frame
	_check_clean("a busca", search)
	_check("o campo da busca usa o tema (16 px)", search._field.get_theme_font_size("font_size") == 16)

	var transit = load("res://ui/transit_panel.gd").new()
	root.add_child(transit)
	await process_frame
	_check_clean("o painel do metrô", transit)

	var world_map = load("res://ui/world_map.gd").new()
	root.add_child(world_map)
	await process_frame
	_check_clean("o mapa grande", world_map)

	var hint = load("res://ui/controls_hint.gd").new()
	root.add_child(hint)
	await process_frame
	_check_clean("o cartão de controles", hint)
	_check("o cartão de controles usa o painel do tema", hint.get_theme_stylebox("panel") == theme.get_stylebox("panel", &"HubPanel"))
	hint.set_process(false)  # não grava "visto" no config.cfg

	var wheel = load("res://ui/gesture_wheel.gd").new()
	root.add_child(wheel)
	await process_frame
	_check_clean("a roda de gestos", wheel)
	wheel.queue_free()

	# O provador, com as três abas e a fila (25.15: a aba Montar). As cores das amostras são dado.
	var fitting = load("res://ui/avatar_panel.gd").new()
	root.add_child(fitting)
	await process_frame
	_check_clean("o provador", fitting)
	fitting.queue_free()

	# A ficha do amigo (27.8), com jogos e com a pergunta de esconder. A cor do estado é dado.
	var sheet = load("res://ui/friend_sheet.gd").new()
	root.add_child(sheet)
	var friend := SteamFriend.new()
	friend.steam_id = "76561190000000001"
	friend.name = "Inventado"
	friend.status = SteamFriend.Status.ONLINE
	var game := RecentGame.new()
	game.name = "Jogo Falso"
	game.minutes = 90
	sheet.show_friend(friend, Color.GREEN, [game] as Array[RecentGame], true)
	sheet.show_problem("Um aviso")
	await process_frame
	_check_clean("a ficha do amigo", sheet)
	_check("a ficha usa o tema", sheet.theme == theme)
	sheet.queue_free()

	var toast_script: GDScript = load("res://ui/toast.gd")
	var colors := {}
	for kind in 3:
		var toast = toast_script.create("Título", "Frase", kind, 30.0, "ROTULO")
		root.add_child(toast)
		await process_frame
		_check_clean("o aviso do tipo %d" % kind, toast)
		colors[toast._panel.get_theme_stylebox("panel").border_color] = true
		toast.queue_free()
	_check("cada tipo de aviso tem a sua cor", colors.size() == 3)

	# O neon do bairro (dado) passa; qualquer outra cor solta, não.
	var marked := Label.new()
	root.add_child(marked)
	HubTheme.tint(marked, Color.RED)
	var loose := Label.new()
	root.add_child(loose)
	loose.add_theme_color_override("font_color", Color.RED)
	var found: Array[String] = []
	_collect_overrides(marked, found)
	_check("a cor de dado (tint) é aceita", found.is_empty())
	_collect_overrides(loose, found)
	_check("uma cor solta qualquer é acusada", found.size() == 1)
	for node in [search, transit, world_map, hint, marked, loose]:
		node.queue_free()


## O HUD e as telas que cobrem tudo (Fase 12.3).
func _check_hud_and_fullscreen(theme: Theme) -> void:
	print("== HUD e telas cheias ==")
	var hud = load("res://ui/hud.gd").new()
	root.add_child(hud)
	await process_frame
	hud.set_look_info({"label": "CARTAS", "label_color": Color.GREEN, "title": "Balatro", "detail": "24 h jogadas",
			"friends": "Ana jogando agora", "action": "E para usar", "accent": Color.GREEN})
	_check_clean("o HUD", hud)
	_check("o cartão do que se olha usa o painel do tema", hud._look_card.get_theme_stylebox("panel") \
			== theme.get_stylebox("panel", &"HubCard"))
	_check("o nome no cartão resolve para 28 px", hud._look_title.get_theme_font_size("font_size") == 28)
	_check("a cor do bairro no rótulo é dado (tint)", hud._look_label.has_meta("hub_data_color"))
	hud.set_look_info({"title": "Outro"})
	_check("sem cor de dado, o rótulo volta à cor do tema", not hud._look_label.has_meta("hub_data_color")
			and not hud._look_label.has_theme_color_override("font_color"))
	hud.queue_free()

	var district = load("res://ui/district_title.gd").new()
	root.add_child(district)
	await process_frame
	district.show_title("RPG e Fantasia", 12, Color.PURPLE)
	_check_clean("o título do bairro", district)
	_check("o título do bairro resolve para 46 px", district._title.get_theme_font_size("font_size") == 46)
	district.queue_free()

	var fade = root.get_node("ScreenFade")
	_check_clean("a carga da porta", fade.door_charge)
	_check_clean("a tela Abrindo/Jogando", fade.game_screen)
	_check_clean("o splash", fade.splash)
	_check_clean("a mensagem da cortina", fade._message)
	_check("o nome do jogo na tela cheia usa a constante de tela cheia", fade.game_screen._name_label \
			.get_theme_font_size("font_size") == HubTheme.SIZE_FULLSCREEN_NAME)
	fade.splash.complete_stage("biblioteca")
	_check("etapa pronta do splash usa a variação verde", fade.splash._stage_labels["biblioteca"].theme_type_variation == &"HubStageDone")

	var compass = load("res://ui/compass.gd").new()
	root.add_child(compass)
	await process_frame
	_check_clean("a bússola", compass)
	compass.queue_free()


## Nenhum Control debaixo de "node" tem cor, fonte, tamanho ou caixa própria.
func _check_clean(what: String, node: Node) -> void:
	var dirty: Array[String] = []
	_collect_overrides(node, dirty)
	if not dirty.is_empty():
		print("   estilo solto: ", dirty.slice(0, 12))
	_check("%s não tem estilo solto (%d)" % [what, dirty.size()], dirty.is_empty())


func _collect_overrides(node: Node, dirty: Array[String]) -> void:
	var control := node as Control
	if control != null:
		var defaults := ThemeDB.get_default_theme()
		var type := control.get_class()
		while type != "":
			for item in defaults.get_color_list(type):
				if control.has_theme_color_override(item) and not control.has_meta("hub_data_color"):
					dirty.append("%s.color.%s" % [control.name, item])
			for item in defaults.get_font_list(type):
				if control.has_theme_font_override(item):
					dirty.append("%s.font.%s" % [control.name, item])
			for item in defaults.get_font_size_list(type):
				if control.has_theme_font_size_override(item):
					dirty.append("%s.font_size.%s" % [control.name, item])
			for item in defaults.get_stylebox_list(type):
				# Amostra de cor (13.8): a cor da caixa vem de dado (a paleta da casa), como o neon do bairro.
				if control.has_theme_stylebox_override(item) and not control.has_meta("hub_data_color"):
					dirty.append("%s.stylebox.%s" % [control.name, item])
			type = ClassDB.get_parent_class(type)
	for child in node.get_children():
		_collect_overrides(child, dirty)


func _find_label(node: Node, text: String) -> Label:
	if node is Label and (node as Label).text == text:
		return node
	for child in node.get_children():
		var found := _find_label(child, text)
		if found != null:
			return found
	return null


## Os raios de canto das caixas do tema.
func _radii(theme: Theme) -> Dictionary:
	var radii := {}
	for type in ["Button", "HubButtonPrimary", "HubSegment", "LineEdit", "HubPanel", "HubPanelStrong", "HubKeyCap"]:
		for item in theme.get_stylebox_list(type):
			var style := theme.get_stylebox(item, type) as StyleBoxFlat
			if style != null and style.draw_center:
				radii[style.corner_radius_top_left] = true
	return radii


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
