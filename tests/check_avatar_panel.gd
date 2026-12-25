extends SceneTree
## Teste do provador (Fase 13.11; em abas, com a galeria, desde a 25.4). Guarda o
## config.cfg e devolve no fim.
##   - olhar o espelho mostra o cartão; E foca, a câmera chega à pose e o painel aparece;
##   - a câmera enquadra o corpo inteiro na parte livre da tela, do FOV 60 ao 100, e o HUD some;
##   - o avatar chega de frente para o vidro e se vira para a câmera; o mouse e o analógico
##     direito o giram, com inércia, e a câmera não se mexe;
##   - a luz do provador só existe com ele aberto, sem máscara restrita (24.1);
##   - a grade: um cartão por personagem, com retrato e nome; escolher troca o corpo, grava,
##     e guarda as cores; as cores e os visuais prontos só aparecem no Clássico;
##   - o cartão diz que carrega, e o corpo de antes fica; três escolhas seguidas ficam com a
##     última; sair no meio do carregamento não perde a escolha;
##   - o foco: pela grade inteira com o teclado e com o controle, e nunca se perde;
##   - o acabamento (25.10): com o mouse, o teclado e o controle; troca na hora, grava, segue de
##     um avatar para o outro, e "Nenhum" devolve o original;
##   - o jeito de andar (25.20): com o mouse, o teclado e o controle; grava, segue de um avatar para
##     o outro, e o avatar anda no lugar para mostrá-lo; a linha não espremeu a grade;
##   - uma aba só aparece quando existe; LB e RB trocam;
##   - o hub dormindo e um jogo que abre por fora fecham ou calam o provador;
##   - ao reabrir (cena nova), o corpo do jogador nasce com o avatar escolhido;
##   - no provador, o inteiro do jogador fica no lugar e a câmera do jogador o vê; o de
##     primeira pessoa some; ao sair, tudo volta.

const CONFIG := "user://config.cfg"
const FOLDER := "user://teste_provador"
const SOURCE := "user://arquivo_de_fulano.vrm"
## A altura (px) mínima da grade com o Clássico escolhido: uma fileira inteira de cartões.
const GRID_HEIGHT := 172.0

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	# Sem janela, a tela nasce pequena e quadrada, e a grade caberia inteira, sem rolar.
	root.size = Vector2i(1280, 720)
	var app = root.get_node("AppConfig")
	var backup := FileAccess.get_file_as_string(CONFIG)
	for setter in ["set_home_theme", "set_home_layout", "set_home_wall_color", "set_home_neon_color"]:
		app.call(setter, "")
	app.set_avatar(AvatarSpec.new().to_dict())  # começa no avatar padrão
	load("res://tests/quiet_friends.gd").install(root)
	# A fila do teste numa pasta só dele, vazia.
	var avatars := root.get_node("Avatars")
	_clean_folder()
	avatars.folder = FOLDER
	avatars._saved.fill({})
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(1.0).timeout
	root.get_node("GameLauncher")._poll_timer.paused = true
	var player = city.get_node("Player")
	var hud = player.get_hud()
	var camera: Camera3D = player.get_node("Head/Camera3D")
	var home = city.get_home()
	var mirror = home.get_furniture("espelho")
	var panel = mirror.get_panel()
	var tab = panel.get_page()
	var catalog := load("res://profiles/avatar_catalog.tres") as AvatarCatalog

	print("== o catálogo ==")
	_check("a tela do teste é 1280 × 720", root.get_visible_rect().size == Vector2(1280.0, 720.0))
	_check("5 visuais prontos, com nome", catalog.presets.size() == 5 and catalog.preset_names.size() == 5)
	var palettes_ok := true
	for zone in AvatarSpec.ZONES:
		palettes_ok = palettes_ok and catalog.palette_of(zone).size() >= 6
	_check("cada uma das 5 partes tem pelo menos 6 cores prontas", palettes_ok)
	var different := {}
	for preset in catalog.presets:
		different[JSON.stringify(preset.to_dict())] = true
	_check("os visuais são diferentes entre si", different.size() == 5)

	print("== olhar e apertar E ==")
	var normal: Vector3 = mirror.get_normal()
	var feet: Vector3 = mirror.global_position + normal * 1.6
	feet.y = home.global_position.y + 0.1
	player.teleport_to(Transform3D(Basis.looking_at(-normal), feet))
	player.get_node("Head").rotation.x = 0.0
	await _frames(5)
	_check("em casa", player.is_indoors())
	_check("o cartão mostra o espelho com a dica do E", hud.get_look_text().begins_with("Espelho") and hud.get_look_action() != "")
	_check("o painel está escondido", not panel.visible)
	_check("a luz do provador não existe ainda", not mirror.has_node("FittingLight"))
	await _press_e()
	var body = mirror.get_body()
	_check("o corpo chega de frente para o vidro", body.global_basis.z.normalized().dot(-normal) > 0.9)
	await create_timer(1.6).timeout
	_check("está com o foco no espelho", player.is_focused() and mirror.is_focused())
	var pose: Transform3D = mirror.get_camera_pose(camera.fov, root.get_visible_rect().size.aspect())
	_check("a câmera chegou à pose", camera.global_position.distance_to(pose.origin) < 0.01)
	_check("o HUD some", not player.get_hud().visible)
	_check("o painel apareceu", panel.visible)
	_check("o corpo está no lugar dele, na frente do vidro",
			body.global_position.distance_to(mirror.to_global(mirror.FITTING_SPOT)) < 0.01)
	_check("e virou para a câmera (%.0f°)" % rad_to_deg(_off_camera(body, camera)), absf(_off_camera(body, camera)) < 0.03)
	var light: SpotLight3D = mirror.get_node("FittingLight")
	_check("a luz do provador acendeu, sem máscara restrita (24.1) e sem o espelho a ver", light.light_energy > 0.0
			and light.light_cull_mask == 0xFFFFFFFF and light.layers & camera.cull_mask != 0
			and light.layers & mirror.get_mirror_camera().cull_mask == 0)
	_check_frames(mirror, panel)
	_check("o espelho desenha", mirror.is_active())
	var avatar = player.get_avatar()
	_check("o corpo pediu a pose do provador", avatar.is_posed())
	_check("a câmera do jogador vê o inteiro (e o espelho também)",
			mirror.get_body().get_meshes()[0].layers & camera.cull_mask != 0
			and mirror.get_body().get_meshes()[0].layers & mirror.get_mirror_camera().cull_mask != 0)
	_check("o corpo de primeira pessoa some", not avatar.get_first_person_body().visible)
	var focus_owner := root.gui_get_focus_owner()
	_check("o foco começa no cartão do escolhido (o Clássico)", focus_owner == tab.get_card("human"))
	_check("com duas abas, a fileira aparece: Personagens e Trazer", panel.get_tabs_row().visible
			and panel._tab_buttons.map(func(b: Button) -> String: return b.text) == ["Personagens", "Trazer"])

	print("== clicar numa amostra ==")
	var shirts: Array = tab.get_swatches("shirt")
	var green: Button = null
	for swatch: Button in shirts:
		if swatch.tooltip_text == "#4aa860":
			green = swatch
	_check("a paleta tem o verde", green != null)
	await _click(camera, green)
	var shirt: Color = mirror.get_body().get_palette().get_shader_parameter("shirt_color")
	_check("a camiseta do corpo do espelho ficou verde", shirt.to_html(false) == "4aa860")
	_check("e gravou no config.cfg", app.get_avatar()["colors"]["shirt"] == "#4aa860" and "shirt=" in FileAccess.get_file_as_string(CONFIG))
	_check("a amostra ficou marcada", green.button_pressed)
	_check("a calça não mudou", (mirror.get_body().get_palette().get_shader_parameter("pants_color") as Color).to_html(false) == "2f3b52")

	print("== um visual pronto ==")
	await _click(camera, tab.get_preset_buttons()[3])  # "Solar"
	var solar: AvatarSpec = catalog.presets[3]
	var all_zones := true
	for zone in AvatarSpec.ZONES:
		var painted: Color = mirror.get_body().get_palette().get_shader_parameter(zone + "_color")
		all_zones = all_zones and painted.to_html(false) == solar.get_color(zone).to_html(false)
	_check("as 5 cores trocaram de uma vez", all_zones)
	_check("o config.cfg tem o visual", AvatarSpec.from_dict(app.get_avatar()).to_dict() == solar.to_dict())
	_check("o botão do visual ficou marcado", tab.get_preset_buttons()[3].button_pressed and not tab.get_preset_buttons()[0].button_pressed)

	print("== o teclado, no Clássico ==")
	var gallery: Array = AvatarGallery.shared().characters
	var grid_rows: int = ceili(gallery.size() / 3.0)
	tab.get_card("human").grab_focus()
	for i in grid_rows:
		await _key(KEY_DOWN)
	_check("↓ desce a grade e chega aos visuais", root.gui_get_focus_owner() == tab.get_preset_buttons()[0])
	await _key(KEY_DOWN)
	var skin: Array = tab.get_swatches("skin")
	_check("↓ chega na primeira amostra da pele", root.gui_get_focus_owner() == skin[0])
	for i in 3:
		await _key(KEY_RIGHT)
	_check("→ anda pelas amostras", root.gui_get_focus_owner() == skin[3])
	await _key(KEY_ENTER)
	_check("Enter escolhe a amostra (e é diferente do visual anterior)", app.get_avatar()["colors"]["skin"] == "#" + catalog.palette_of("skin")[3].to_html(false)
			and catalog.palette_of("skin")[3].to_html(false) != solar.get_color("skin").to_html(false))
	for i in 5:
		await _key(KEY_DOWN)
	_check("↓ depois das cores vem o acabamento, na mesma coluna", root.gui_get_focus_owner() == panel.get_finish_buttons()[3])
	await _key(KEY_DOWN)
	_check("depois dele, o jeito de andar", root.gui_get_focus_owner() == panel.get_walk_buttons()[3])
	await _key(KEY_DOWN)
	_check("depois dele, a fila Meus avatares", root.gui_get_focus_owner() == panel.get_closet().get_slot_buttons()[3])
	await _key(KEY_DOWN)
	_check("dela volta às abas", root.gui_get_focus_owner() == panel._tab_buttons[1])
	await _key(KEY_DOWN)
	_check("e delas ao alto da grade",
			root.gui_get_focus_owner() == tab.get_card(gallery[1].id))
	await _check_finishes(camera, app, body, panel, tab)
	await _check_walks(camera, app, body, panel, tab, avatar)

	await _check_closet(camera, app, body, panel, tab, mirror)

	print("== a grade ==")
	var cards_ok := true
	for character in gallery:
		var card: Button = tab.get_card(character.id)
		cards_ok = cards_ok and card != null and card.icon != null and card.text == character.display_name
	_check("um cartão por personagem (%d), com retrato e nome" % gallery.size(), cards_ok and gallery.size() == 17)
	var cut := []
	for character in gallery:
		var card: Button = tab.get_card(character.id)
		var room := card.size.x - card.get_theme_stylebox("normal").get_minimum_size().x
		if card.get_theme_font("font").get_string_size(card.text, HORIZONTAL_ALIGNMENT_LEFT, -1, card.get_theme_font_size("font_size")).x > room:
			cut.append(card.text)
	_check("nenhum nome sai cortado %s" % str(cut), cut.is_empty())
	var chosen_colors: Dictionary = app.get_avatar()["colors"]
	await _click(camera, tab.get_card("astronauta"))
	_check("o clique grava o Astronauta", app.get_avatar()["body"] == "astronauta" and "astronauta" in FileAccess.get_file_as_string(CONFIG))
	_check("o cartão dele fica marcado, e só ele", _pressed_cards(tab, gallery) == ["astronauta"])
	_check("as cores do Clássico somem", not tab.get_classic_options().visible)
	await _arrive(body)
	_check("o corpo virou o Astronauta (%.2f m)" % body.height, absf(body.height - AvatarGallery.shared().find("astronauta").height) < 0.001)
	_check("no mesmo lugar, visto pela câmera", body.global_position.distance_to(mirror.to_global(mirror.FITTING_SPOT)) < 0.01
			and body.get_meshes()[0].layers & camera.cull_mask != 0)
	_check("as cores escolhidas continuam na receita", app.get_avatar()["colors"] == chosen_colors)
	_check("a roda do mouse rola a grade", await _wheel_scrolls(tab))

	print("== o foco pela grade inteira ==")
	tab.get_card("human").grab_focus()
	var seen := {}
	var scrolled_ok := true
	for row in grid_rows:
		for column in 3:
			var owner := root.gui_get_focus_owner()
			seen[owner] = true
			await _frames(1)
			var scroll: Control = tab._scroll
			scrolled_ok = scrolled_ok and scroll.get_global_rect().grow(2.0).encloses(owner.get_global_rect())
			if column < 2:
				await _pad(JOY_BUTTON_DPAD_RIGHT)
		for column in 2:
			await _pad(JOY_BUTTON_DPAD_LEFT)
		await _pad(JOY_BUTTON_DPAD_DOWN)
	_check("o direcional passa por todos os cartões (%d)" % seen.size(), seen.size() == gallery.size())
	_check("e o cartão com o foco está sempre à vista", scrolled_ok)
	_check("↓ da última linha vai ao acabamento (sem as cores)", root.gui_get_focus_owner() == panel.get_finish_buttons()[0])
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check("e ao jeito de andar", root.gui_get_focus_owner() == panel.get_walk_buttons()[0])
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check("e à fila", root.gui_get_focus_owner() == panel.get_closet().get_slot_buttons()[0])
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check("dela volta às abas", root.gui_get_focus_owner() == panel._tab_buttons[0])
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check("e delas ao primeiro", root.gui_get_focus_owner() == tab.get_card("human"))

	print("== escolher com o controle ==")
	tab.get_card("cooltiger").grab_focus()
	await _pad(JOY_BUTTON_A)
	_check("A escolhe o Tigre", app.get_avatar()["body"] == "cooltiger")
	await _arrive(body)
	_check("o foco continua no cartão depois da troca", root.gui_get_focus_owner() == tab.get_card("cooltiger"))
	tab.get_card("human").grab_focus()
	await _pad(JOY_BUTTON_A)
	_check("de volta ao Clássico, as cores aparecem", tab.get_classic_options().visible and not body.is_loading())
	(tab.get_swatches("hair")[0] as Button).grab_focus()
	var outside := AvatarSpec.from_dict(app.get_avatar())
	outside.body = "skelly"
	root.get_node("Avatars").set_mine(outside)
	await process_frame
	_check("as cores somem com o foco nelas: ele vai para o cartão do escolhido",
			root.gui_get_focus_owner() == tab.get_card("skelly"))
	await _arrive(body)

	print("== o carregamento ==")
	mirror.set_process(false)  # é ele que diz, a cada quadro, se o modelo carrega
	tab.set_loading(true)
	_check("um carregamento curto não pisca texto no cartão", tab.get_card("skelly").text == "Esqueleto")
	var until := Time.get_ticks_msec() + 300
	while Time.get_ticks_msec() < until:
		tab.set_loading(true)
		await process_frame
	_check("um demorado diz que está carregando", tab.get_card("skelly").text == tab.LOADING_TEXT)
	tab.set_loading(false)
	_check("e o nome volta", tab.get_card("skelly").text == "Esqueleto")
	mirror.set_process(true)
	var bodies_seen: Array[float] = []
	var on_change := func() -> void: bodies_seen.append(body.height)
	body.model_changed.connect(on_change)
	var before: float = body.height
	for id: String in ["yetidude", "avocado", "meganthefox"]:
		tab.get_card(id).pressed.emit()
	_check("três escolhas seguidas: a de antes fica enquanto carrega", body.is_loading() and body.height == before)
	await _arrive(body)
	await create_timer(1.0).timeout
	_check("e só a última veste (%s)" % str(bodies_seen), bodies_seen == [AvatarGallery.shared().find("meganthefox").height]
			and app.get_avatar()["body"] == "meganthefox" and _pressed_cards(tab, gallery) == ["meganthefox"])
	body.model_changed.disconnect(on_change)

	print("== girar ==")
	var camera_before := camera.global_transform
	var facing := _off_camera(body, camera)
	_stick(JOY_AXIS_RIGHT_X, 1.0)
	await create_timer(0.4).timeout
	var turned := wrapf(_off_camera(body, camera) - facing, -PI, PI)
	_check("o analógico direito gira o avatar (%.0f°)" % rad_to_deg(turned), turned > 0.5)
	_stick(JOY_AXIS_RIGHT_X, 0.0)
	await _frames(1)
	var released := _off_camera(body, camera)
	await create_timer(1.5).timeout
	var coasted := wrapf(_off_camera(body, camera) - released, -PI, PI)
	_check("solto, ele ainda anda um pouco e para (%.0f°)" % rad_to_deg(coasted), coasted > 0.02 and coasted < 1.6)
	var rest := _off_camera(body, camera)
	await create_timer(0.3).timeout
	_check("e fica parado", absf(wrapf(_off_camera(body, camera) - rest, -PI, PI)) < 0.002)
	await _drag(panel.get_stage(), 100.0)
	turned = wrapf(_off_camera(body, camera) - rest, -PI, PI)
	_check("arrastar 100 px gira para o mesmo lado (%.0f°)" % rad_to_deg(turned), turned > 0.9 * 100.0 * mirror.DRAG_TURN
			and turned < 100.0 * mirror.DRAG_TURN + mirror.SPIN_MAX * mirror.SPIN_TIME + 0.1)
	_check("inteiro, sem torcer o quadril", absf(body.get_hips_turn()) < 0.02)
	rest = _off_camera(body, camera)
	await _drag(tab.get_card("human"), 60.0)
	_check("arrastar em cima do painel não gira", absf(wrapf(_off_camera(body, camera) - rest, -PI, PI)) < 0.01)
	_check("a câmera não se mexeu", camera.global_transform.is_equal_approx(camera_before))
	if app.get_avatar()["body"] != "meganthefox":
		tab.get_card("meganthefox").pressed.emit()
		await _arrive(body)

	print("== as abas ==")
	var other = tab.get_script().new()
	panel.add_tab("Teste", other)
	var import: Node = panel.get_import_tab()
	_check("com mais uma aba, a fileira continua", panel.get_tabs_row().visible and panel.get_page() == tab)
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	_check("RB vai para a Trazer, com o foco no botão", panel.get_page() == import and root.gui_get_focus_owner() == import.get_choose_button())
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	_check("o acabamento continua à mostra na outra aba", panel.get_finish_buttons()[0].is_visible_in_tree())
	_check("RB vai para a outra, com o foco nela", panel.get_page() == other and other.visible and not tab.visible
			and other.is_ancestor_of(root.gui_get_focus_owner()))
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	_check("RB na última fica nela", panel.get_page() == other)
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	_check("LB volta", panel.get_page() == tab and tab.visible and tab.is_ancestor_of(root.gui_get_focus_owner()))

	await _check_import(camera, app, body, panel, mirror, player)

	print("== o hub dorme com o provador aberto ==")
	var window := root.get_node("HubWindow")
	window.sleep(false)
	rest = _off_camera(body, camera)
	var body_before: String = app.get_avatar()["body"]
	_stick(JOY_AXIS_RIGHT_X, 1.0)
	tab.get_card("skelly").grab_focus()
	await _pad(JOY_BUTTON_A)
	await create_timer(0.3).timeout
	_stick(JOY_AXIS_RIGHT_X, 0.0)
	_check("dormindo, nada gira nem troca", absf(wrapf(_off_camera(body, camera) - rest, -PI, PI)) < 0.001
			and app.get_avatar()["body"] == body_before)
	window.wake()
	await create_timer(1.2).timeout
	_check("acordou no provador, com o foco", mirror.is_focused() and panel.visible and root.gui_get_focus_owner() != null)
	root.get_node("GameLauncher").game_started.emit(440, null)
	await _frames(2)
	_check("um jogo que abre por fora fecha o provador", not mirror.is_focused() and not panel.visible and not mirror.has_node("FittingLight"))
	await create_timer(0.3).timeout
	player.teleport_to(Transform3D(Basis.looking_at(-normal), feet))
	await _frames(5)
	player.focus_on(mirror)
	await create_timer(1.0).timeout

	print("== sair no meio do carregamento ==")
	tab.get_card("goodknight").pressed.emit()
	_check("está carregando", body.is_loading())
	print("== Esc e o menu de pausa ==")
	_check("o menu de pausa não abre durante o foco", not player.get_pause_menu().is_open())
	await _key(KEY_ESCAPE)
	await create_timer(0.8).timeout
	_check("o Esc devolve a câmera", not player.is_focused() and not mirror.is_focused())
	_check("o HUD volta", player.get_hud().visible)
	_check("o painel some, e a luz também", not panel.visible and not mirror.has_node("FittingLight"))
	await _arrive(body)
	await _frames(2)
	_check("o Cavaleiro chegou depois de sair, fora da câmera", app.get_avatar()["body"] == "goodknight"
			and absf(body.height - AvatarGallery.shared().find("goodknight").height) < 0.001)
	_check("o menu de pausa não abriu com esse Esc", not player.get_pause_menu().is_open())
	# A matriz roda este teste nas duas vistas: só na primeira pessoa o corpo inteiro fica
	# recuado e escondido da câmera, com o corpo sem cabeça no lugar dele.
	var first: bool = avatar.get_view() == "first"
	var back := Vector3(0.0, 0.0, avatar.FIRST_PERSON_BACK if first else 0.0)
	_check("o corpo voltou a seguir o jogador", not avatar.is_posed()
			and mirror.get_body().global_position.distance_to(player.to_global(back)) < 0.05)
	_check("a câmera do jogador só vê o inteiro na terceira pessoa",
			(mirror.get_body().get_meshes()[0].layers & camera.cull_mask == 0) == first)
	_check("o de primeira pessoa só volta na primeira pessoa", avatar.get_first_person_body().visible == first)

	print("== reabrir a casa ==")
	var saved := AvatarSpec.from_dict(app.get_avatar())
	city.queue_free()
	await _frames(3)
	var again: Node3D = (load("res://player/player_avatar.gd") as GDScript).new()
	root.add_child(again)
	await _frames(3)
	await _arrive(again.get_full_body())
	_check("o avatar escolhido continua", saved.body == "goodknight"
			and absf(again.get_full_body().height - AvatarGallery.shared().find("goodknight").height) < 0.001)

	_clean_folder()
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	app.set_avatar(AvatarSpec.from_dict(app.get_avatar()).to_dict())  # só para a memória reler o arquivo logo abaixo
	var restore := FileAccess.open(CONFIG, FileAccess.WRITE)
	restore.store_string(backup)
	restore.close()
	_check("config.cfg restaurado", FileAccess.get_file_as_string(CONFIG) == backup)
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


## A aba Trazer (25.18): começa e termina com a fila vazia, no Personagens.
func _check_import(camera: Camera3D, app: Node, body: Node3D, panel: Node, mirror: Node3D, player: Node) -> void:
	print("== trazer um arquivo ==")
	var avatars := root.get_node("Avatars")
	var closet: Node = panel.get_closet()
	var import: Node = panel.get_import_tab()
	var slots: Array = closet.get_slot_buttons()
	var before: Dictionary = app.get_avatar()
	var maker: Object = load("res://tests/check_vrm.gd").new()
	var bytes: PackedByteArray = maker._doll().glb()
	maker.free()
	var file := FileAccess.open(SOURCE, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	await _click(camera, panel._tab_buttons[1])
	_check("o aviso sobre os amigos está na tela", import.find_children("*", "Label", true, false).any(func(l: Label) -> bool:
			return l.text == import.NOTICE and l.is_visible_in_tree()))

	# A janela de arquivos: a da Godot com o controle, e B a fecha sem sair do provador.
	_check("com o controle, nunca a janela do sistema", not import.wants_native(true))
	import.get_choose_button().grab_focus()
	await _pad(JOY_BUTTON_A)
	var dialog: FileDialog = import.get_dialog()
	_check("o botão abre a janela, só para .vrm, com o tema do hub", dialog != null and dialog.visible and dialog.filters == PackedStringArray([import.FILTER])
			and dialog.theme == HubTheme.get_theme() and dialog.access == FileDialog.ACCESS_FILESYSTEM and not dialog.use_native_dialog)
	await _key(KEY_ESCAPE)
	await _frames(3)
	_check("Esc fecha a janela, e o provador continua", import.get_dialog() == null and mirror.is_focused() and panel.visible)

	import.inspect_file("res://project.godot")
	await _until(func() -> bool: return not import._busy)
	_check("um arquivo recusado mostra o motivo, sem código", import.get_status_text() == VrmReader.REASONS["nao_vrm"] and import.get_card_texts().is_empty())

	import.inspect_file(SOURCE)
	await _until(func() -> bool: return not import._busy)
	_check("um bom mostra o nome, o autor e a licença %s" % str(import.get_card_texts()),
			import.get_card_texts() == PackedStringArray(["Boneco", "Autor: Ninguém", "Licença: CC0"]))
	_check("com o foco no Usar, e nada copiado ainda", root.gui_get_focus_owner() == import.get_use_button() and _copies().is_empty())
	await _pad(JOY_BUTTON_A)
	await _until(func() -> bool: return AvatarModel.is_imported(avatars.get_mine().body))
	var id: String = avatars.get_mine().body
	_check("Usar copia, veste e guarda no primeiro lugar", AvatarModel.is_imported(id) and _copies().size() == 1
			and avatars.get_saved(0) != null and avatars.get_saved(0).body == id and slots[0].button_pressed)
	await _arrive(body)
	await _portrait(closet, 0)
	_check("o corpo é o do arquivo (%.2f m), com retrato na fila" % body.height, absf(body.height - 1.75) < 0.01 and closet.get_portrait(0) != null)
	await _frames(3)  # o espelho diz a cada quadro se o modelo ainda carrega
	_check("a aba continua a Trazer, e diz que está em uso (%s)" % import.get_status_text(), panel.get_page() == import and import.get_status_text() == import.WEARING)
	_check("a receita da rede não cita o arquivo", not AvatarModel.IMPORT_PREFIX in str(avatars.network_recipe()))
	_check("e o config.cfg continua com o do hub", app.get_avatar()["body"] == before["body"])

	panel.show_panel(false)
	panel._show_page(0)
	panel.show_panel(true)
	_check("o provador reabre na aba do avatar vestido", panel.get_page() == import)

	# Fila cheia: escolhe qual trocar.
	var other := AvatarSpec.new()
	other.body = "skelly"
	for slot in range(1, 6):
		avatars.save_to(slot, other)
	import.inspect_file(SOURCE)
	await _until(func() -> bool: return not import._busy)
	import.get_use_button().pressed.emit()
	await _frames(2)
	_check("cheia, a tela explica e pede um lugar", import.get_status_text() == import.FULL and root.gui_get_focus_owner() == slots[0]
			and closet.get_replace_button().disabled)
	await _pad(JOY_BUTTON_B)
	_check("B desiste, e o arquivo continua à espera", not import.get_card_texts().is_empty() and _copies().size() == 1 and mirror.is_focused())
	import.get_use_button().pressed.emit()
	await _frames(2)
	await _click(camera, import.get_cancel_button())
	_check("Cancelar também desiste do lugar, e o Usar volta a valer", import.get_status_text() != import.FULL
			and not import.get_card_texts().is_empty() and not closet.get_replace_button().disabled
			and root.gui_get_focus_owner() == import.get_cancel_button() and not import._busy)
	import.get_use_button().pressed.emit()
	await _frames(2)
	slots[2].pressed.emit()
	closet.get_yes_button().pressed.emit()
	await _until(func() -> bool: return avatars.get_mine().body != id)
	var second: String = avatars.get_mine().body
	_check("o lugar escolhido recebe o novo", AvatarModel.is_imported(second) and avatars.get_saved(2).body == second
			and avatars.get_saved(0).body == id and _copies().size() == 2)
	await _arrive(body)

	# Fechar no meio da cópia: nada é guardado nem sobra.
	avatars.erase_saved(5)
	import.inspect_file(SOURCE)
	await _until(func() -> bool: return not import._busy)
	import.get_use_button().pressed.emit()
	panel.show_panel(false)
	await create_timer(1.0).timeout
	_check("fechar no meio descarta o que chega depois", avatars.get_saved(5) == null and avatars.get_mine().body == second and _copies().size() == 2)
	panel.show_panel(true)

	# Apagar o que está em uso, pela fila.
	await _click(camera, closet.get_erase_button())
	await _click(camera, slots[2])
	await _click(camera, closet.get_yes_button())
	_check("apagar o que está em uso volta ao último do hub, sem a cópia", AvatarSpec.from_dict(app.get_avatar()).to_dict() == avatars.get_mine().to_dict()
			and not AvatarModel.is_imported(avatars.get_mine().body) and _copies().size() == 1)

	for slot in 6:
		avatars.erase_saved(slot)
	_check("sem nada na fila, nenhuma cópia sobra", _copies().is_empty())
	DirAccess.remove_absolute(SOURCE)
	panel._show_page(0)
	await _arrive(body)


func _copies() -> Array:
	return Array(DirAccess.get_files_at(FOLDER)).filter(func(n: String) -> bool: return ".vrm" in n)


## Espera (até 10 s) a condição valer.
func _until(done: Callable) -> void:
	var until := Time.get_ticks_msec() + 10000
	while not done.call() and Time.get_ticks_msec() < until:
		await process_frame


## A fila Meus avatares (25.16): começa e termina vazia, com o Clássico vestido.
func _check_closet(camera: Camera3D, app: Node, body: Node3D, panel: Node, tab: Node, mirror: Node3D) -> void:
	print("== meus avatares ==")
	var avatars := root.get_node("Avatars")
	var closet: Node = panel.get_closet()
	var slots: Array = closet.get_slot_buttons()
	var recipe: Dictionary = app.get_avatar()
	_check("seis lugares, todos vazios, na tela e dentro do painel", slots.size() == 6 and slots.all(func(b: Button) -> bool:
			return b.text == "+" and panel._panel.get_global_rect().encloses(b.get_global_rect())))
	_check("e sem retrato", range(6).all(func(i: int) -> bool: return closet.get_portrait(i) == null))
	_check("sem nada guardado, Trocar e Apagar não valem", closet.get_replace_button().disabled and closet.get_erase_button().disabled)
	_check("a grade ainda mostra uma fileira inteira (%.0f px)" % tab._scroll.size.y, tab._scroll.size.y >= GRID_HEIGHT)
	await _click(camera, slots[0])
	_check("o lugar vazio guarda o avatar em uso", avatars.get_saved(0) != null and avatars.get_saved(0).to_dict() == avatars.get_mine().to_dict())
	await _portrait(closet, 0)
	_check("e ganha um retrato, gravado na pasta", closet.get_portrait(0) != null and slots[0].text == "" and slots[0].button_pressed
			and FileAccess.file_exists(avatars.portrait_path(0)))
	await process_frame
	_check("tirada a foto, o estúdio (com as luzes dele) sai do hub",
			closet.get_children().all(func(child: Node) -> bool: return child is not AvatarStudio))

	# Um retrato que sumiu é tirado de novo na próxima abertura.
	var portrait: String = avatars.portrait_path(0)
	DirAccess.remove_absolute(portrait)
	panel.show_panel(false)
	panel.show_panel(true)
	await _portrait(closet, 0)
	_check("retrato que sumiu é refeito sozinho", FileAccess.file_exists(portrait))

	tab.get_card("skelly").pressed.emit()
	panel.get_finish_buttons()[2].pressed.emit()
	panel.get_walk_buttons()[1].pressed.emit()
	await _arrive(body)
	var skelly: Dictionary = app.get_avatar()
	slots[1].grab_focus()
	await _pad(JOY_BUTTON_A)
	_check("com o controle, guarda no segundo lugar", avatars.get_saved(1) != null and avatars.get_saved(1).to_dict() == avatars.get_mine().to_dict())
	await _click(camera, slots[0])
	_check("escolher um cheio veste a receita inteira", app.get_avatar() == recipe and slots[0].button_pressed and not slots[1].button_pressed)
	await _arrive(body)
	slots[1].grab_focus()
	await _pad(JOY_BUTTON_A)
	_check("e de volta, com o acabamento e o andar", app.get_avatar() == skelly)
	await _arrive(body)

	# Trocar: o lugar escolhido pede confirmação.
	await _click(camera, slots[0])
	await _arrive(body)
	await _click(camera, closet.get_replace_button())
	_check("escolhendo o lugar para trocar, os vazios não valem", slots[2].disabled and not slots[1].disabled)
	await _click(camera, slots[1])
	_check("pergunta antes, com o foco no Não", closet.is_asking() and root.gui_get_focus_owner() == closet.get_no_button()
			and avatars.get_saved(1).body == "skelly")
	await _pad(JOY_BUTTON_B)
	_check("B desiste da pergunta, e o provador continua", not closet.is_asking() and mirror.is_focused() and panel.visible
			and avatars.get_saved(1).body == "skelly" and root.gui_get_focus_owner() == slots[1])
	await _click(camera, closet.get_replace_button())
	await _click(camera, slots[1])
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	await _pad(JOY_BUTTON_A)
	_check("com o Sim, o lugar recebe o avatar em uso", not closet.is_asking() and avatars.get_saved(1).to_dict() == avatars.get_mine().to_dict())

	# Apagar.
	closet.get_erase_button().grab_focus()
	await _pad(JOY_BUTTON_A)
	await _key(KEY_ESCAPE)
	_check("Esc sai da escolha, e o provador continua", mirror.is_focused() and not closet.get_erase_button().button_pressed)
	await _click(camera, closet.get_erase_button())
	await _click(camera, slots[0])
	await _key(KEY_ENTER)
	_check("Enter logo de cara é o Não: nada some", avatars.get_saved(0) != null and not closet.is_asking())
	var worn: Dictionary = app.get_avatar()
	for slot in [0, 1]:
		var path: String = avatars.portrait_path(slot)
		await _click(camera, closet.get_erase_button())
		await _click(camera, slots[slot])
		await _click(camera, closet.get_yes_button())
		_check("apagado o lugar %d" % slot, avatars.get_saved(slot) == null and slots[slot].text == "+")
		if slot == 1:
			_check("sem nenhum lugar com ele, o retrato some", not FileAccess.file_exists(path))
	_check("apagar o que está vestido não troca o avatar", app.get_avatar() == worn)

	# Cheia.
	for slot in 6:
		await _click(camera, slots[slot])
	_check("os seis se enchem", range(6).all(func(i: int) -> bool: return avatars.get_saved(i) != null))
	for slot in 6:
		avatars.erase_saved(slot)

	# De volta ao Clássico, como a fila encontrou.
	await _click(camera, tab.get_card("human"))
	await _click(camera, panel.get_finish_buttons()[0])
	await _click(camera, panel.get_walk_buttons()[0])
	await _arrive(body)
	await create_timer(5.0).timeout
	_check("o Clássico volta como estava", app.get_avatar() == recipe)


## Espera o retrato de um lugar (até 5 s).
func _portrait(closet: Node, slot: int) -> void:
	var until := Time.get_ticks_msec() + 5000
	while closet.get_portrait(slot) == null and Time.get_ticks_msec() < until:
		await process_frame


func _clean_folder() -> void:
	var dir := DirAccess.open(FOLDER)
	if dir == null:
		return
	for file_name in dir.get_files():
		dir.remove(file_name)


## A linha do acabamento, que começa em "Nenhum" e no Clássico, e termina assim.
func _check_finishes(camera: Camera3D, app: Node, body: Node3D, panel: Node, tab: Node) -> void:
	print("== o acabamento ==")
	var buttons: Array = panel.get_finish_buttons()
	_check("cinco escolhas, na ordem dos números", buttons.map(func(b: Button) -> String: return b.text)
			== ["Nenhum", "Neon", "Ouro", "Argila", "Desenho"])
	_check("cabem na tela", buttons.all(func(b: Button) -> bool: return root.get_visible_rect().encloses(b.get_global_rect())))
	_check("e no painel, na mesma linha do nome deles, alinhados com os do andar", buttons.all(func(b: Button) -> bool:
			return panel._panel.get_global_rect().encloses(b.get_global_rect()))
			and buttons[0].get_parent().get_child(0).text == "ACABAMENTO"
			and buttons[0].global_position.x == panel.get_walk_buttons()[0].global_position.x
			and panel._panel.size.x == panel.PANEL_WIDTH)
	_check("começa em Nenhum", _pressed(buttons) == [0])
	var recipe: Dictionary = app.get_avatar()
	await _click(camera, buttons[2])
	_check("o clique no Ouro grava", app.get_avatar()["finish"] == 2 and AvatarSpec.from_dict(app.get_avatar()).finish == 2)
	_check("e só ele fica marcado", _pressed(buttons) == [2])
	_check("o corpo veste na hora", _finish_of(body) == 2)
	await _click(camera, tab.get_card("astronauta"))
	await _arrive(body)
	_check("outro personagem chega de ouro", app.get_avatar()["body"] == "astronauta" and _finish_of(body) == 2 and _pressed(buttons) == [2])
	buttons[2].grab_focus()
	await _pad(JOY_BUTTON_DPAD_LEFT)
	await _pad(JOY_BUTTON_A)
	_check("com o controle: ← e A escolhem o Neon, e o foco fica", _finish_of(body) == 1 and _pressed(buttons) == [1]
			and root.gui_get_focus_owner() == buttons[1])
	for i in 4:
		await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	_check("com o teclado: → para no último, e Enter escolhe o Desenho", app.get_avatar()["finish"] == 4 and _pressed(buttons) == [4])
	await _click(camera, tab.get_card("human"))
	await _click(camera, buttons[0])
	_check("Nenhum devolve o Clássico, com a receita de antes", _finish_of(body) == 0
			and body.get_meshes()[0].material_override == body.get_palette() and app.get_avatar() == recipe)


## A linha do andar, que começa em "Normal" e no Clássico, e termina assim.
func _check_walks(camera: Camera3D, app: Node, body: Node3D, panel: Node, tab: Node, avatar: Node3D) -> void:
	print("== o jeito de andar ==")
	var buttons: Array = panel.get_walk_buttons()
	_check("quatro escolhas, na ordem dos números", buttons.map(func(b: Button) -> String: return b.text)
			== ["Normal", "Relaxado", "Formal", "Feliz"])
	_check("cabem na tela e no painel, sem sair cortadas", buttons.all(func(b: Button) -> bool:
			return root.get_visible_rect().encloses(b.get_global_rect()) and panel._panel.get_global_rect().encloses(b.get_global_rect())))
	_check("com o Clássico, a grade tem a altura de antes da linha (%.0f px, eram %.0f)" % [tab._scroll.size.y, GRID_HEIGHT],
			tab._scroll.size.y >= GRID_HEIGHT)
	_check("começa em Normal, com o avatar parado", _pressed(buttons) == [0] and body.get_step_phase() < 0.0)
	var recipe: Dictionary = app.get_avatar()
	var skeleton: Skeleton3D = body.get_skeleton()
	var seat: Vector3 = body.global_position
	await _click(camera, buttons[3])
	_check("o clique no Feliz grava", app.get_avatar()["walk"] == 3 and AvatarSpec.from_dict(app.get_avatar()).walk == 3)
	_check("e só ele fica marcado", _pressed(buttons) == [3])
	await create_timer(0.8).timeout
	_check("o avatar anda no lugar, com o jeito e o mesmo corpo", body.get_step_phase() >= 0.0 and body._motion._manner == 3
			and body.get_skeleton() == skeleton and body.global_position.is_equal_approx(seat))
	await create_timer(4.2).timeout
	_check("e para sozinho", body.get_step_phase() < 0.0)
	await _click(camera, buttons[3])
	_check("clicar de novo no mesmo mostra outra vez", avatar.is_walking_in_place() and _pressed(buttons) == [3])
	tab.get_card("skelly").pressed.emit()
	panel.get_walk_buttons()[2].pressed.emit()
	_check("trocar o jeito com o modelo a caminho", body.is_loading())
	await _arrive(body)
	await create_timer(0.6).timeout
	_check("o Esqueleto chega formal", app.get_avatar()["body"] == "skelly" and app.get_avatar()["walk"] == 2 and body._motion._manner == 2)
	buttons[2].grab_focus()
	await _pad(JOY_BUTTON_DPAD_LEFT)
	await _pad(JOY_BUTTON_A)
	_check("com o controle: ← e A escolhem o Relaxado, e o foco fica", app.get_avatar()["walk"] == 1 and root.gui_get_focus_owner() == buttons[1])
	for i in 3:
		await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	_check("com o teclado: → para no último, e Enter escolhe o Feliz", app.get_avatar()["walk"] == 3 and _pressed(buttons) == [3])
	tab._scroll.scroll_vertical = 0  # o Esqueleto fica no fim da grade: o Clássico saiu da vista
	await _frames(2)
	await _click(camera, tab.get_card("human"))
	await _click(camera, buttons[0])
	await create_timer(5.0).timeout
	_check("Normal devolve a receita de antes, com o avatar parado", app.get_avatar() == recipe and body._motion._manner == 0
			and body.get_step_phase() < 0.0)


func _pressed(buttons: Array) -> Array:
	return range(buttons.size()).filter(func(i: int) -> bool: return buttons[i].button_pressed)


## O acabamento que a malha mostra (e não o que a receita pede).
func _finish_of(body: Node3D) -> int:
	var made := body.get_meshes()[0].get_surface_override_material(0) as ShaderMaterial
	if made == null:
		return 0
	var number: Variant = made.get_shader_parameter("finish")
	return number if number != null else 4


## Do FOV 60 ao 100, o corpo mais alto cabe inteiro na parte livre da tela.
func _check_frames(mirror: Node3D, panel: Node) -> void:
	var probe := Camera3D.new()
	root.add_child(probe)
	var aspect: float = root.get_visible_rect().size.aspect()
	for fov: float in [60.0, 75.0, 100.0]:
		probe.fov = fov
		probe.global_transform = mirror.get_camera_pose(fov, aspect)
		var size: Vector2 = root.get_visible_rect().size
		var inside := true
		for x: float in [-0.5, 0.5]:
			for y: float in [0.0, 2.1]:
				var spot: Vector3 = mirror.to_global(mirror.FITTING_SPOT) + probe.global_basis.x * x + Vector3.UP * y
				var at := probe.unproject_position(spot) / size
				inside = inside and at.x > 0.0 and at.x < panel.free_share() and at.y > 0.0 and at.y < 1.0
		var middle := probe.unproject_position(mirror.to_global(mirror.FITTING_SPOT) + Vector3.UP).x / size.x
		_check("FOV %d: um corpo de 2,1 m por 1 m cabe na parte livre, no meio dela (%.2f de %.2f)" % [fov, middle, panel.free_share()],
				inside and absf(middle - panel.free_share() / 2.0) < 0.02)
	probe.queue_free()


## Quanto (rad) a frente do corpo está virada em relação à câmera, visto de cima.
func _off_camera(body: Node3D, camera: Camera3D) -> float:
	var to_camera := camera.global_position - body.global_position
	return wrapf(atan2(body.global_basis.z.x, body.global_basis.z.z) - atan2(to_camera.x, to_camera.z), -PI, PI)


## Espera o modelo pedido chegar (até 10 s).
func _arrive(body: Node3D) -> void:
	var until := Time.get_ticks_msec() + 10000
	while body.is_loading() and Time.get_ticks_msec() < until:
		await process_frame


func _pressed_cards(tab: Node, gallery: Array) -> Array:
	var pressed := []
	for character in gallery:
		if tab.get_card(character.id).button_pressed:
			pressed.append(character.id)
	return pressed


func _wheel_scrolls(tab: Node) -> bool:
	var scroll: ScrollContainer = tab._scroll
	scroll.scroll_vertical = 0
	await process_frame
	var at: Vector2 = root.get_final_transform() * scroll.get_global_rect().get_center()
	for i in 3:
		for pressed in [true, false]:
			var wheel := InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
			wheel.pressed = pressed
			wheel.factor = 1.0
			wheel.position = at
			wheel.global_position = at
			root.push_input(wheel)
	await process_frame
	return scroll.scroll_vertical > 0


## Um botão do controle, apertado e solto.
func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		event.pressure = 1.0 if pressed else 0.0
		root.push_input(event)
	await _frames(1)


func _stick(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)


## Arrasta o mouse "pixels" para a direita, a partir do meio de "from", em 10 passos.
func _drag(from: Control, pixels: float) -> void:
	var at: Vector2 = root.get_final_transform() * from.get_global_rect().get_center()
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		click.position = at
		click.global_position = at
		Input.parse_input_event(click)
		await process_frame
		await process_frame
		if pressed:
			for i in 10:
				var motion := InputEventMouseMotion.new()
				at.x += pixels / 10.0
				motion.position = at
				motion.global_position = at
				motion.relative = Vector2(pixels / 10.0, 0.0)
				motion.screen_relative = motion.relative
				motion.button_mask = MOUSE_BUTTON_MASK_LEFT
				Input.parse_input_event(motion)
				await process_frame
	await create_timer(1.5).timeout


## Clique de verdade (mouse) no meio do botão: o painel é 2D, na janela.
func _click(camera: Camera3D, control: Control) -> void:
	var at: Vector2 = root.get_final_transform() * control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion)
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		click.position = at
		click.global_position = at
		root.push_input(click)
	await _frames(2)


func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		root.push_input(event)
	await _frames(2)


func _press_e() -> void:
	Input.action_press("interact")
	await _frames(3)
	Input.action_release("interact")
	await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
