extends SceneTree
## Teste da estante da biblioteca (Fase 9.4), com 200 jogos FALSOS e Steam falsa:
##   - caixas por página, páginas e filtro por bairro;
##   - o cartão da caixa é igual ao do portal do mesmo jogo;
##   - segurar E chama launch com a origem = estante;
##   - no session_ended o jogador continua em casa, na frente da estante, e a tela clareia.
##
## E a estante fora da casa (Fase 26.10), que recebe a lista de quem a monta: a capa
## apagada, a troca no meio, duas estantes, a vazia. O jogador de verdade olha e segura o
## botão diante de estantes sozinhas no vazio, com uma Steam que é uma pasta inventada
## (como no check_portal_state). Nenhum endereço steam:// é aberto.
##
## Um caso só: ... -s res://tests/check_shelf.gd -- segurar

const COUNT := 200
const FIRST := 990000         # ids e nomes inventados: 990001, 990002...
const START := 1790000000.0
const TOTAL := 1000000000     # 1 GB: 80 Mbps dão 1% por segundo
const STARTED_FLAGS := 1026
const READY_FLAGS := 4
## O tempo do jogo corre mais rápido que o do relógio: os mesmos segundos, menos espera.
const TIME_SCALE := 3.0
const HOLD := "Segure E para instalar"
const PLAY := "Segure E para jogar"

var failures := 0
var folder: String
var now := START
var backend: SteamClientTestLibrary
var watch: Node
var launcher: Node
var fade: Node
var device: Node
var player: Node3D
var hud: Node
var shelf_script: GDScript
var shelf: Node3D
var games: Array[SteamGame] = []   # a lista de fora, que o teste muda
var opened: Array = []             # os endereços que o hub abriria
var focused := true                # a janela do hub está na frente?
var _mtimes: Dictionary[String, int] = {}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or "casa" in only:
		await _test_home()
	await _open_empty_world()
	for part: Array in [
			["lista", _test_list],
			["filtro", _test_filter],
			["pagina", _test_show_game],
			["apagada", _test_dark_cover],
			["segurar", _test_hold],
			["de_novo", _test_ask_again],
			["cartao", _test_card],
			["pronta", _test_ready_opens],
			["virou", _test_state_flips],
			["troca", _test_list_changes_on_hold],
			["duas", _test_two_shelves],
			["vazia", _test_empty],
			["sumiu", _test_shelf_goes_away],
			["capas", _test_art_budget],
	]:
		if only.is_empty() or part[0] in only:
			await (part[1] as Callable).call()
	_remove_folder(folder)
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## A estante da casa, na cidade de verdade: igual ao que era antes da 26.10.
func _test_home() -> void:
	var library_script: GDScript = load("res://tests/fake_library.gd")
	library_script.install(root, COUNT)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(1.0).timeout
	launcher = root.get_node("GameLauncher")
	launcher._poll_timer.paused = true
	launcher.state_reader = func(_id: int, _check: bool) -> Dictionary:
		return {"running_app_id": 0, "steam_running": true, "app_running": false, "app_updating": false}
	launcher.url_opener = func(url: String) -> int:
		opened.append(url)
		return OK
	# Os jogos são falsos: sem isto, o launcher procura o appmanifest no disco e
	# só passa se o jogo da caixa estiver instalado de verdade nesta máquina.
	launcher.install_checker = func(_id: int) -> bool: return true
	fade = root.get_node("ScreenFade")
	player = city.get_node("Player")
	hud = player.get_hud()
	var home = city.get_home()
	shelf = home.get_node("LibraryShelf")

	print("== Páginas ==")
	_check("a casa tem a estante", shelf != null and shelf.is_in_group("library_shelf"))
	_check("%d jogos na estante" % COUNT, shelf.get_total() == COUNT)
	_check("%d caixas na primeira página" % shelf.PER_PAGE, shelf.get_visible_app_ids().size() == shelf.PER_PAGE)
	_check("o número de páginas bate", shelf.get_page_count() == ceili(COUNT / float(shelf.PER_PAGE)))
	var first_page = shelf.get_visible_app_ids()
	shelf.next_page()
	var second_page = shelf.get_visible_app_ids()
	_check("a página 2 tem outros jogos", shelf.get_page() == 1 and second_page.size() == shelf.PER_PAGE
			and second_page[0] != first_page[0])
	for i in shelf.get_page_count() - 2:
		shelf.next_page()
	var last_expected = COUNT - (shelf.get_page_count() - 1) * shelf.PER_PAGE
	_check("a última página tem o que sobrou (%d)" % last_expected, shelf.get_visible_app_ids().size() == last_expected)
	shelf.next_page()
	_check("passar da última volta à primeira", shelf.get_page() == 0)
	shelf.previous_page()
	_check("e voltar da primeira vai à última", shelf.get_page() == shelf.get_page_count() - 1)
	shelf.next_page()
	var sorted_ok := true
	var last_played := 1 << 60
	for app_id in first_page:
		var played: int = root.get_node("SteamLibrary").get_last_played(app_id)
		if played > last_played:
			sorted_ok = false
		last_played = played
	_check("em ordem de jogado por último", sorted_ok)

	print("== Filtro ==")
	var options = shelf.get_filter_options()
	_check("o filtro tem Todos + os 10 bairros", options.size() == 11 and options[0] == "")
	var counts: Dictionary = library_script.count_by_district(root)
	var category: String = "cartas"
	shelf.set_filter(category)
	_check("filtrar mostra só o bairro (%d jogos)" % int(counts[category]), shelf.get_total() == int(counts[category]))
	var all_in_district := true
	for app_id in shelf.get_visible_app_ids():
		if root.get_node("GameCategories").get_category_id(app_id) != category:
			all_in_district = false
	_check("todas as caixas são do bairro", all_in_district and shelf.get_page() == 0)
	for i in options.size() - options.find(category):
		shelf.next_filter()
	_check("o filtro dá a volta até Todos", shelf.get_filter() == "" and shelf.get_total() == COUNT)

	print("== O cartão ==")
	var app_id: int = shelf.get_visible_app_ids()[0]
	var portal = city.get_node("Building_%d/GamePortal" % app_id)
	var box = shelf.get_box(app_id)
	var box_info: Dictionary = box.get_look_info()
	var portal_info: Dictionary = portal.get_look_info()
	# Tudo igual, menos a ação: o portal diz "Entre pela porta" e a caixa,
	# "Segure E" (de propósito).
	var same := true
	for key in portal_info:
		if key != "action" and box_info.get(key) != portal_info[key]:
			same = false
	_check("o cartão da caixa é igual ao do portal (menos a ação)", same)
	_check("o portal diz como entrar", portal_info.get("action", "") == "Entre pela porta para jogar")
	_check("a caixa pede para segurar E (o marcador {interact} vira E no teclado)", box_info.get("action", "") == "Segure {interact} para jogar")

	print("== A capa (16.1) ==")
	var cover_script = box.get_script()
	var horizontal: Vector2 = cover_script.cover_size(Vector2(0.4, 0.6), Vector2(460, 215))
	_check("capa horizontal cabe na área sem esticar (proporção da imagem)",
			horizontal.x <= 0.4 + 0.0001 and horizontal.y <= 0.6 + 0.0001
			and is_equal_approx(horizontal.x / horizontal.y, 460.0 / 215.0))
	var vertical: Vector2 = cover_script.cover_size(Vector2(0.4, 0.6), Vector2(600, 900))
	_check("capa em pé (600x900) preenche a área", vertical.is_equal_approx(Vector2(0.4, 0.6)))
	var test_tex := ImageTexture.create_from_image(Image.create_empty(460, 215, false, Image.FORMAT_RGB8))
	root.get_node("GameArt")._textures[app_id] = test_tex
	box.show_art()
	var cover: MeshInstance3D = box.find_child("Cover", true, false)
	_check("a caixa tem o quad Cover", cover != null and cover.mesh is QuadMesh)
	var cover_material := cover.material_override as StandardMaterial3D
	_check("o quad tem a textura da capa e aparece", cover_material != null
			and cover_material.albedo_texture == test_tex and cover.visible)
	var quad_size: Vector2 = (cover.mesh as QuadMesh).size
	_check("o quad tem a proporção da imagem e cabe na caixa",
			is_equal_approx(quad_size.x / quad_size.y, 460.0 / 215.0)
			and quad_size.x <= shelf.BOX_SIZE.x + 0.0001 and quad_size.y <= shelf.BOX_SIZE.y + 0.0001)
	_check("o quad fica na frente da caixa", cover.position.z > shelf.BOX_SIZE.z / 2.0)
	var body := cover.get_parent() as MeshInstance3D
	_check("o material da caixa não tem textura (só cor)",
			(body.material_override as StandardMaterial3D).albedo_texture == null)

	print("== Olhando a caixa ==")
	player.teleport_to(shelf.get_return_transform())
	player.set_indoors(true)
	_aim_at(player, shelf, box)
	await _frames(4)
	_check("o HUD mostra o cartão da caixa", hud.get_look_text().begins_with(portal.get_game_name()))
	_check("e a dica de segurar E", hud.get_look_action() == "Segure E para jogar")

	print("== Instrução da carga e cancelamento ==")
	device = root.get_node("InputDevice")
	device.set_gamepad(false)
	Input.action_press("interact")
	await create_timer(0.3).timeout
	_check("a estante pede para soltar E", fade.door_charge.visible and fade.door_charge._hint.text == "solte E para cancelar")
	device.set_gamepad(true)
	await _frames(2)
	_check("com controle a estante pede para soltar X", fade.door_charge._hint.text == "solte X para cancelar")
	Input.action_release("interact")
	await _frames(3)
	_check("soltar cancela a carga sem abrir o jogo", not fade.door_charge.visible and opened.is_empty())
	device.set_gamepad(false)

	print("== Segurar E ==")
	Input.action_press("interact")
	await create_timer(0.6).timeout
	_check("no meio da segurada a tela escurece (vinheta)", fade.door_charge.get_progress() > 0.2)
	_check("e nada foi aberto ainda", opened.is_empty())
	await create_timer(0.9).timeout
	Input.action_release("interact")
	_check("ao encher pediu o jogo à Steam", opened.size() == 1 and str(opened[0]).ends_with(str(app_id)))
	_check("a origem é a estante", launcher._source == shelf)
	_check("a cortina está preta", fade.get_amount() > 0.99)

	print("== O jogo fecha ==")
	player.teleport_to(Transform3D(Basis.IDENTITY, home.to_global(Vector3(3.0, 0.1, 3.0))))
	launcher.cancel_launch()
	await create_timer(1.3).timeout
	_check("o jogador continua em casa", player.is_indoors())
	_check("na frente da estante", player.global_position.distance_to(shelf.get_return_transform().origin) < 0.5)
	_check("a tela clareou", fade.get_amount() < 0.05)
	_check("os jogos falsos não estão no disco, e na casa nenhuma capa se apaga", not shelf.installable
			and shelf.get_visible_app_ids().all(func(id: int) -> bool: return shelf.is_game_ready(id)))
	root.remove_child(city)
	city.free()
	opened.clear()
	await process_frame


# --- A lista de fora -----------------------------------------------------------

func _test_list() -> void:
	print("== a lista vem de fora ==")
	_new_shelf(60)
	_check("os jogos da lista, e só eles, sem nenhum no disco", shelf.get_total() == 60 and shelf.get_page_count() == 3)
	shelf.next_page()
	_check("em ordem de nome (ninguém jogou)", shelf.get_visible_app_ids() == _ids(25, 48))
	var boxes := _boxes()
	shelf.refresh()
	_check("avisar sem mudança não refaz caixa nenhuma", _boxes() == boxes)
	games.remove_at(29)  # o 990030 ganhou uma casa
	_check("a estante não muda antes do aviso", shelf.get_total() == 60)
	shelf.refresh()
	_check("depois do aviso ele some, na mesma página", shelf.get_total() == 59 and shelf.get_page() == 1
			and shelf.get_box(FIRST + 30) == null and shelf.get_visible_app_ids().size() == 24)
	_check("e só entrou uma caixa nova; as outras são as mesmas", _boxes().filter(
			func(box: Node) -> bool: return not box in boxes) == [shelf.get_box(FIRST + 49)])
	var places := {}
	for box: Node3D in _boxes():
		places[box.position] = true
	_check("cada uma no seu lugar", places.size() == 24)
	await process_frame
	_check("sem sobra de caixa velha", shelf.get_node("Slots").get_child_count() == 24)
	games.append(games[0])
	shelf.refresh()
	_check("o mesmo jogo duas vezes na lista conta uma", shelf.get_total() == 59)
	shelf.next_page()
	games.resize(30)
	shelf.refresh()
	_check("a página que deixou de existir vira a última", shelf.get_page() == 1 and shelf.get_page_count() == 2)


func _test_filter() -> void:
	print("== com e sem o filtro ==")
	_new_shelf(30, {"has_filter": false, "title": "OS OUTROS JOGOS"})
	_check("sem filtro, não há a placa do bairro", shelf.get_node_or_null("Filter") == null
			and shelf.get_node("NextPage").visible)
	_check("e o alto da estante diz o que veio de fora", shelf._filter_label.text == "OS OUTROS JOGOS")
	_new_shelf(30)
	var store := root.get_node("StoreInfo")
	var saved: Dictionary = store._cache.duplicate()
	var profile: DistrictProfile = Profiles.district("cartas")
	for id: int in [FIRST + 3, FIRST + 4]:
		store._cache[str(id)] = {"tags": [profile.tags[0]]}
	_check("o filtro conta os bairros da lista", shelf.get_node("Filter").visible
			and shelf.get_filter_options() == ["", "cartas", "outros"])
	shelf.set_filter("cartas")
	_check("e mostra os do bairro", shelf.get_visible_app_ids() == _ids(3, 4))
	games.remove_at(3)
	shelf.refresh()
	_check("a lista muda, e o filtro fica", shelf.get_filter() == "cartas" and shelf.get_visible_app_ids() == _ids(3, 3))
	games.remove_at(2)
	shelf.refresh()
	_check("o bairro acabou: volta a todos", shelf.get_filter() == "" and shelf.get_total() == 28)
	store._cache = saved


func _test_show_game() -> void:
	print("== abrir na página de um jogo ==")
	_new_shelf(60)
	_check("vai à página dele", shelf.show_game(FIRST + 50) and shelf.get_page() == 2 and shelf.get_box(FIRST + 50) != null)
	_check("quem não está na lista não muda nada", not shelf.show_game(FIRST + 999) and shelf.get_page() == 2)
	games.append(_game(0))
	games.append(_game(-1))
	games.append(_game(-2))
	shelf.show_game(FIRST + 48)
	shelf.refresh()  # três entraram na frente: o 48 passou para a página seguinte
	_check("a lista mudou, e a página continua sendo a dele", shelf.get_page() == 2 and shelf.get_box(FIRST + 48) != null)
	shelf.previous_page()
	shelf.refresh()
	_check("depois de mexer nas placas, ela não volta para ele", shelf.get_page() == 1)
	shelf.set_filter("cartas")
	_check("o filtro que esconde o jogo sai", shelf.show_game(FIRST + 5) and shelf.get_filter() == ""
			and shelf.get_box(FIRST + 5) != null)


# --- A capa apagada ------------------------------------------------------------

func _test_dark_cover() -> void:
	print("== a capa apagada ==")
	var art := ImageTexture.create_from_image(Image.create_empty(300, 450, false, Image.FORMAT_RGB8))
	root.get_node("GameArt")._textures[FIRST + 1] = art
	_install(FIRST + 2)
	_new_shelf(3)
	_check("fora do disco, com geada e a capa", _is_frosted(1) and _cover(1).visible
			and _cover(1).material_override.get_shader_parameter("art") == art)
	_check("no disco, colorida", not _is_frosted(2))
	_check("sem capa ainda, a geada vai no nome", _is_frosted(3) and _cover(3).visible
			and shelf.get_box(FIRST + 3)._title.visible and shelf.get_box(FIRST + 3)._title.text == "Jogo Inventado 03")
	var box: Node = shelf.get_box(FIRST + 1)
	_download(FIRST + 1, 0)
	_check("baixando, continua apagada", _is_frosted(1))
	_install(FIRST + 1)
	_check("ficou pronto: acende na hora, na mesma caixa", not _is_frosted(1) and shelf.get_box(FIRST + 1) == box
			and (_cover(1).material_override as StandardMaterial3D).albedo_texture == art)
	_uninstall(FIRST + 1)
	_check("desinstalado por fora: apaga", _is_frosted(1))
	_install(FIRST + 3)
	_check("sem capa e pronto: só o nome", not _is_frosted(3) and not _cover(3).visible)
	_new_shelf(3, {"installable": false})
	_check("sem \"installable\", nada se apaga nem ouve a Steam", not _is_frosted(1)
			and not watch.state_changed.is_connected(shelf._on_install_state_changed))
	_uninstall(FIRST + 2)
	_uninstall(FIRST + 3)
	root.get_node("GameArt")._textures.erase(FIRST + 1)


func _test_hold() -> void:
	print("== segurar E na apagada ==")
	_new_shelf(3)
	for pad: bool in [false, true]:
		var how := "controle" if pad else "teclado"
		device.set_gamepad(pad)
		backend.install_requests.clear()
		await _aim(1)
		_check("%s: o cartão diz o botão certo" % how, hud.get_look_text().begins_with("Jogo Inventado 01")
				and hud.get_look_action() == ("Segure X para instalar" if pad else HOLD))
		await _press(pad, true)
		await _wait(0.6)
		_check("%s: no meio, o círculo diz INSTALAR" % how, fade.door_charge.get_progress() > 0.25
				and fade.door_charge.get_title() == "INSTALAR JOGO INVENTADO 01" and backend.install_requests.is_empty())
		_check("%s: diz como desistir" % how,
				fade.door_charge._hint.text == ("solte X para cancelar" if pad else "solte E para cancelar"))
		await _press(pad, false)
		_check("%s: soltar antes não pede nada" % how, not fade.door_charge.visible and backend.install_requests.is_empty())
		await _press(pad, true)
		await _wait(3.0)
		_check("%s: até o fim, e continuar segurando, faz um pedido só" % how, backend.install_requests == [FIRST + 1])
		_check("%s: o círculo some, e a tela não fica preta" % how, not fade.door_charge.visible and fade.get_amount() == 0.0)
		await _press(pad, false)
		_forget_requests()
	device.set_gamepad(false)
	_check("nenhum jogo foi aberto", opened.is_empty())


func _test_ask_again() -> void:
	print("== pedir de novo ==")
	_new_shelf(3)
	await _aim(1)
	await _hold_through()
	_check("pediu, e o cartão manda confirmar", backend.install_requests == [FIRST + 1]
			and hud.get_look_action() == "Confirme na janela da Steam" and _is_frosted(1))
	focused = false  # a janela da Steam está na frente
	await _hold_through()
	_check("com a janela da Steam na frente, não pede", backend.install_requests.size() == 1)
	await _press(true, true)
	await _wait(0.5)
	focused = true
	await _wait(2.0)
	_check("voltar com o botão ainda apertado não pede", backend.install_requests.size() == 1 and not fade.door_charge.visible)
	await _press(true, false)
	device.set_gamepad(false)
	await _hold_through()
	_check("segurar de novo reabre a janela", backend.install_requests == [FIRST + 1, FIRST + 1])
	_download(FIRST + 1, 0)
	await _hold_through()
	_check("baixando, segurar não pede nada", backend.install_requests.size() == 2 and not fade.door_charge.visible)
	_uninstall(FIRST + 1)


func _test_card() -> void:
	print("== o cartão durante o download ==")
	_new_shelf(3)
	await _aim(1)
	_download(FIRST + 1, 0)
	await _card_says("sem velocidade ainda", "Baixando")
	_download(FIRST + 1, 410000000)
	now += 1.0
	_write_log("Current download rate: 80.000 Mbps")
	_look(0.0)
	await _card_says("42%", "Baixando, cerca de 42%")
	_check("igual ao da porta", shelf.get_box(FIRST + 1).get_look_info()["action"]
			== load("res://components/game_portal/game_info.gd").install_text(FIRST + 1))
	_install(FIRST + 1)
	await _card_says("pronto", PLAY)
	_uninstall(FIRST + 1)
	await _card_says("desinstalado", HOLD)


func _test_ready_opens() -> void:
	print("== a colorida abre ==")
	_install(FIRST + 2)
	_new_shelf(3)
	await _aim(2)
	_check("o cartão diz jogar", hud.get_look_action() == PLAY)
	await _press(false, true)
	await _wait(0.6)
	_check("o círculo é o de entrar", fade.door_charge.get_title() == "ENTRANDO EM JOGO INVENTADO 02")
	await _wait(1.0)
	await _press(false, false)
	_check("abre o jogo, com a origem na estante, sem pedir instalação", opened == ["steam://rungameid/%d" % (FIRST + 2)]
			and launcher._source == shelf and backend.install_requests.is_empty())
	launcher.cancel_launch()
	await _wait(1.2)
	_check("e a tela volta", fade.get_amount() < 0.05)
	opened.clear()
	_uninstall(FIRST + 2)


func _test_state_flips() -> void:
	print("== o jogo muda de estado no meio da segurada ==")
	_new_shelf(3)
	await _aim(1)
	await _press(false, true)
	await _wait(0.5)
	var seen: bool = fade.door_charge.visible
	_install(FIRST + 1)
	await _wait(2.0)
	_check("ficou pronto: a segurada de instalar não abre o jogo", seen and opened.is_empty()
			and backend.install_requests.is_empty() and not fade.door_charge.visible)
	await _press(false, false)
	await _press(false, true)
	await _wait(0.5)
	seen = fade.door_charge.visible
	_uninstall(FIRST + 1)
	await _wait(2.0)
	_check("saiu do disco: a de jogar não abre nem pede a instalação", seen and opened.is_empty()
			and backend.install_requests.is_empty() and not fade.door_charge.visible)
	await _press(false, false)


# --- A troca, as duas, a vazia ---------------------------------------------------

func _test_list_changes_on_hold() -> void:
	print("== a lista muda no meio da segurada ==")
	_new_shelf(30)
	await _aim(9)
	var box: Node = shelf.get_box(FIRST + 9)
	await _press(false, true)
	await _wait(0.4)
	games.remove_at(8)  # o jogo da mira saiu da lista
	shelf.refresh()
	await _wait(0.3)
	_check("a caixa da mira não troca", shelf.get_box(FIRST + 9) == box and is_instance_valid(box)
			and fade.door_charge.get_title() == "INSTALAR JOGO INVENTADO 09" and fade.door_charge.visible)
	await _wait(3.0)
	_check("encheu e o botão continua apertado: ela ainda não trocou, e só ele foi pedido",
			shelf.get_box(FIRST + 9) == box and backend.install_requests == [FIRST + 9])
	await _press(false, false)
	_check("soltou: a lista nova entra", shelf.get_box(FIRST + 9) == null and shelf.get_total() == 29)
	_forget_requests()
	backend.install_requests.clear()
	await _aim(1)
	await _press(false, true)
	await _wait(0.4)
	games.remove_at(0)
	shelf.refresh()
	await _press(false, false)
	_check("soltar antes de encher também a deixa entrar", shelf.get_box(FIRST + 1) == null
			and backend.install_requests.is_empty())
	await _aim(2)
	await _press(false, true)
	await _wait(0.4)
	games.remove_at(0)
	shelf.refresh()
	shelf.show_game(FIRST + 30)  # a página muda no meio, e a caixa segurada some
	await process_frame
	_check("a página que muda no meio também a deixa entrar, sem círculo preso", shelf.get_total() == 27
			and not fade.door_charge.visible)
	await _press(false, false)


func _test_two_shelves() -> void:
	print("== duas estantes no mundo ==")
	_install(FIRST + 30)
	_new_shelf(60, {"installable": false})
	var other := shelf
	games = games.duplicate()
	_new_shelf(60, {}, Vector3(20.0, 0.0, 5.0), false)
	shelf.show_game(FIRST + 30)
	await _aim(30)
	await _hold_through()
	_check("abriu pela segunda", launcher._source == shelf and opened.size() == 1)
	for i in 30:  # enquanto o jogo roda, a lista muda e o empurra para outra página
		games.append(_game(-i))
	shelf.previous_page()
	shelf.refresh()
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(-8.0, 0.05, 8.0)))
	launcher.cancel_launch()
	await _wait(1.2)
	_check("a volta cai na frente dela", _flat(player.global_position).distance_to(
			_flat(shelf.get_return_transform().origin)) < 0.5)
	_check("na página do jogo", shelf.get_box(FIRST + 30) != null and shelf.get_page() == 2)
	_check("a outra não se mexe", other.get_page() == 0 and not other._waiting_for_game)
	_check("a tela clareou", fade.get_amount() < 0.05)
	other.free()
	opened.clear()
	_uninstall(FIRST + 30)


func _test_empty() -> void:
	print("== a estante vazia ==")
	_new_shelf(0, {"empty_text": "Todos os jogos já têm casa"})
	var plate: Node3D = shelf.get_node("EmptyPlate")
	_check("a placa diz o texto de fora", plate.visible and shelf._empty_label.visible
			and shelf._empty_label.text == "Todos os jogos já têm casa")
	_check("e não há placa de página para olhar", shelf.get_node("NextPage").collision_layer == 0
			and not shelf.get_node("NextPage").visible and not shelf._page_label.visible)
	games.append(_game(1))
	shelf.refresh()
	_check("chegou um jogo: a placa sai e as outras voltam", not plate.visible and not shelf._empty_label.visible
			and shelf.get_node("NextPage").collision_layer == 4 and shelf.get_node("NextPage").visible)
	_new_shelf(0)
	_check("sem texto, sem placa", not shelf.get_node("EmptyPlate").visible and shelf.get_node("NextPage").visible)


func _test_shelf_goes_away() -> void:
	print("== a estante some no meio da segurada ==")
	_new_shelf(3)
	await _aim(1)
	await _press(false, true)
	await _wait(0.5)
	var seen: bool = fade.door_charge.visible
	shelf.free()
	await _frames(3)
	_check("o círculo não fica na tela", seen and not fade.door_charge.visible)
	await _press(false, false)


func _test_art_budget() -> void:
	print("== as capas chegam sem travar um quadro ==")
	var image := Image.create_empty(600, 900, false, Image.FORMAT_RGB8)
	image.fill(Color(0.8, 0.4, 0.1))
	for i in range(1, 49):
		var art_folder := "%s/appcache/librarycache/%d" % [folder, FIRST + i]
		DirAccess.make_dir_recursive_absolute(art_folder)
		image.save_jpg(art_folder + "/library_600x900.jpg")
	_new_shelf(48)
	var at_once := _covers_loaded()
	_check("no primeiro quadro, só as que couberam no tempo (%d de 24)" % at_once, at_once >= 1 and at_once < 24)
	var limit := Time.get_ticks_msec() + 10000
	while _covers_loaded() < 24 and Time.get_ticks_msec() < limit:
		await process_frame
	_check("depois, todas", _covers_loaded() == 24)
	await process_frame
	_check("e a estante para de trabalhar", not shelf.is_processing())
	shelf.next_page()
	shelf.previous_page()
	_check("as que já estão na memória voltam no mesmo quadro", _covers_loaded() == 24)
	for i in range(1, 49):
		root.get_node("GameArt")._textures.erase(FIRST + i)


# --- A estante no vazio ----------------------------------------------------------

## Uma estante nova, com os jogos 990001 a 990000+count na lista. "options" são as
## variáveis que quem monta escolhe.
func _new_shelf(count: int, options: Dictionary = {}, at: Vector3 = Vector3.ZERO, alone: bool = true) -> void:
	if alone and is_instance_valid(shelf):
		shelf.free()
	games = []
	for i in range(1, count + 1):
		games.append(_game(i))
	var list := games
	shelf = shelf_script.new()
	shelf.position = at
	shelf.game_source = func() -> Array[SteamGame]: return list
	shelf.installable = true
	for key: String in options:
		shelf.set(key, options[key])
	shelf.install_hold.focus_checker = func() -> bool: return focused
	backend.install_requests.clear()
	root.add_child(shelf)


func _game(index: int) -> SteamGame:
	var account := root.get_node("OwnedGames")
	if not account._account_by_id.has(FIRST + index):
		var game := SteamGame.new()
		game.app_id = FIRST + index
		# De 0 para baixo, o nome entra na frente de todos na ordem alfabética.
		game.name = ("Jogo Inventado %02d" if index > 0 else "Aventura Nova %02d") % absi(index)
		account._account_by_id[game.app_id] = game
	return account._account_by_id[FIRST + index]


func _ids(from: int, to: int) -> Array[int]:
	var ids: Array[int] = []
	for i in range(from, to + 1):
		ids.append(FIRST + i)
	return ids


func _boxes() -> Array:
	return shelf.get_visible_app_ids().map(func(id: int) -> Node: return shelf.get_box(id))


func _cover(index: int) -> MeshInstance3D:
	return shelf.get_box(FIRST + index).find_child("Cover", true, false)


func _is_frosted(index: int) -> bool:
	var material := _cover(index).material_override as ShaderMaterial
	return material != null and material.shader == shelf.COVER_FROST


func _covers_loaded() -> int:
	return _boxes().filter(func(box: Node) -> bool: return box._art != null).size()


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


# --- O jogador ---------------------------------------------------------------------

func _aim(index: int) -> void:
	_aim_at(player, shelf, shelf.get_box(FIRST + index))
	await _frames(6)


func _press(pad: bool, pressed: bool) -> void:
	if pad:
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_X
		button.pressed = pressed
		Input.parse_input_event(button)
	else:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_E
		key.keycode = KEY_E
		key.pressed = pressed
		Input.parse_input_event(key)
	await _frames(3)


func _hold_through() -> void:
	await _press(false, true)
	await _wait(shelf.HOLD_SECONDS + 0.4)
	await _press(false, false)


func _card_says(when: String, text: String) -> void:
	await _frames(3)
	_check("%s: \"%s\" (veio \"%s\")" % [when, text, hud.get_look_action()], hud.get_look_action() == text)


func _open_empty_world() -> void:
	load("res://tests/quiet_friends.gd").install(root)
	root.get_node("GameArt").allow_downloads = false
	launcher = root.get_node("GameLauncher")
	fade = root.get_node("ScreenFade")
	device = root.get_node("InputDevice")
	watch = root.get_node("InstallWatch")
	shelf_script = load("res://components/library_shelf/library_shelf.gd")
	Engine.time_scale = TIME_SCALE
	_fake_steam()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 60.0)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	root.add_child(floor_body)
	player = load("res://player/player.tscn").instantiate()
	player.position = Vector3(0.0, 0.05, 3.0)
	root.add_child(player)
	hud = player.get_hud()
	await _frames(5)


# --- A Steam inventada (como no check_portal_state) ---------------------------------

func _fake_steam() -> void:
	folder = OS.get_temp_dir().replace("\\", "/").path_join("game_hub_estante_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(folder + "/steamapps")
	DirAccess.make_dir_recursive_absolute(folder + "/logs")
	backend = SteamClientTestLibrary.new(folder, "teste")
	load("res://autoload/platform/steam_client.gd")._backend = backend
	root.get_node("SteamLibrary").reload()
	load("res://tests/fake_library.gd").set_playtimes(root, {})
	# O vigia de verdade, olhando a pasta inventada, com o relógio do teste.
	if watch._timer != null:
		watch._timer.stop()
	watch._installs.clear()
	watch.clock = func() -> float: return now
	watch._files = watch.SteamFiles.new(folder, func(path: String) -> int: return _mtimes.get(path, 0))
	launcher._poll_timer.paused = true
	launcher.state_reader = func(_id: int, _check_steam: bool) -> Dictionary:
		return {"running_app_id": 0, "steam_running": true, "app_running": false, "app_updating": false}
	launcher.url_opener = func(url: String) -> int:
		opened.append(url)
		return OK
	launcher.install_checker = func(_id: int) -> bool: return true


## Adianta o relógio e faz uma conferida do vigia, sem thread.
func _look(seconds: float) -> void:
	now += seconds
	watch._files.read()
	watch._update_installs(true)


func _download(app_id: int, bytes: int) -> void:
	backend.updating[app_id] = true
	_write_manifest(app_id, STARTED_FLAGS, bytes)
	_look(0.0)


func _install(app_id: int) -> void:
	_write_manifest(app_id, READY_FLAGS, TOTAL)
	_look(2.0)


## Desinstalado ou cancelado: o manifesto some.
func _uninstall(app_id: int) -> void:
	DirAccess.remove_absolute(_manifest_path(app_id))
	_look(2.0)


## Os pedidos vencem sem a pessoa confirmar.
func _forget_requests() -> void:
	_look(watch.REQUEST_TIMEOUT + 1.0)


func _manifest_path(app_id: int) -> String:
	return "%s/steamapps/appmanifest_%d.acf" % [folder, app_id]


func _write_manifest(app_id: int, flags: int, downloaded: int) -> void:
	var path := _manifest_path(app_id)
	var text := "\"AppState\"\n{\n"
	var fields := {"appid": app_id, "name": "Jogo Inventado", "StateFlags": flags, "installdir": "inventado",
			"BytesToDownload": TOTAL, "BytesDownloaded": downloaded}
	for key: String in fields:
		text += "\t\"%s\"\t\t\"%s\"\n" % [key, fields[key]]
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text + "}\n")
	file.close()
	_mtimes[path] = int(now)


func _write_log(text: String) -> void:
	var local := int(now) + int(Time.get_time_zone_from_system()["bias"]) * 60
	var file := FileAccess.open(folder + "/logs/content_log.txt", FileAccess.WRITE)
	file.store_string("[%s] %s\n" % [Time.get_datetime_string_from_unix_time(local, true), text])
	file.close()


func _remove_folder(path: String) -> void:
	for sub in DirAccess.get_directories_at(path):
		_remove_folder(path + "/" + sub)
	for file_name in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + "/" + file_name)
	DirAccess.remove_absolute(path)


# --- Utilidades ----------------------------------------------------------------------

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## Põe o jogador a 1,5 m da caixa, olhando para ela.
func _aim_at(who: Node3D, wall: Node3D, box: Node3D) -> void:
	var front: Vector3 = wall.global_basis.z
	# No chão da casa (o móvel fica no chão; 23.2: a casa pode morar no alto da torre).
	who.global_position = Vector3(box.global_position.x, wall.global_position.y + 0.1, box.global_position.z) + front * 1.5
	who.rotation = Vector3(0.0, atan2(front.x, front.z), 0.0)
	# Em 3ª pessoa a mira sai do ombro, e não dos olhos (Player._look_ray): o jogador dá esse
	# passo para o lado. Em 1ª, o ombro é zero.
	var shoulder: Vector3 = who.get_camera_arm().position
	who.global_position -= who.global_basis.x * shoulder.x
	var head: Node3D = who.get_node("Head")
	head.rotation.x = atan2(box.global_position.y - head.global_position.y - shoulder.y, 1.5)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
