extends SceneTree
## Teste da busca com Tab e da faixa de luz até a porta (P2.18).
##
## Na vila (26.9): da praça, de outro bairro, do metrô, de dentro da vila, da trilha e da
## cabana, a rota chega à porta certa (uma casa ou o castelo) sem atravessar parede
## nenhuma; dali para a cidade, também. E a volta de um jogo apaga a faixa.
##
## A conta (26.13): com jogos inventados de cada tipo (pronto com casa e no castelo, para
## instalar com casa e no castelo, de outro bairro), pelo teclado e pelo controle. Os do
## castelo levam à estante, na página deles; nada é aberto nem pedido à Steam.

const BALATRO := 2379780
const CONFIG: String = "user://config.cfg"
const RouteWalls: GDScript = preload("res://tests/route_walls.gd")
const Pins := preload("res://tests/friend_pins.gd")
## Os jogos inventados da parte da conta: FIRST_ID + número.
const FIRST_ID: int = 9700000
## No castelo e no disco; com casa e no disco; o que perde o disco com a vila de pé.
const IN_HOUSE: int = FIRST_ID + 1
const DARK_HOUSE: int = FIRST_ID + 2
const IN_CASTLE: int = FIRST_ID + 24
const DARK_CASTLE: int = FIRST_ID + 26
## Só entra na conta com a busca aberta.
const LATE: int = FIRST_ID + 29
## De outro bairro: um no disco e um só na conta.
const OTHER: int = FIRST_ID + 100
const OTHER_AWAY: int = FIRST_ID + 101
const NAMES: Dictionary = {IN_HOUSE: "Sonda da Casa", DARK_HOUSE: "Sonda Apagada", IN_CASTLE: "Sonda do Salão",
		DARK_CASTLE: "Sonda do Baú", LATE: "Sonda que Chegou", OTHER: "Sonda de Cartas", OTHER_AWAY: "Sonda de Fora"}

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	if "amigos" in OS.get_cmdline_user_args():  # só a parte dos amigos, para quem mexe nela
		await _check_friends()
		print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
		quit()
		return
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(1.0).timeout  # a tela termina de clarear
	var player = city.get_node("Player")
	var search = player.get_game_search()
	var menu = player.get_pause_menu()
	var guide = city.get_node("RouteGuide")

	print("\n== Tab abre, Tab e Esc fecham ==")
	await _press("search_game")
	_check("abriu e pausou", search.is_open() and paused)
	print("   sem texto (mais perto primeiro): ", search.get_result_names().slice(0, 4))
	await _press("search_game")
	_check("Tab fechou", not search.is_open() and not paused)
	await _press("search_game")
	await _press("release_mouse")
	_check("Esc fechou a busca sem abrir o menu", not search.is_open() and not menu.is_open() and not paused)

	print("\n== filtro ==")
	search.open()
	search.set_query("bal")
	_check("'bal' -> Balatro primeiro", search.get_result_names().size() > 0 and search.get_result_names()[0] == "Balatro")
	search.set_query("BALATRO")
	_check("sem ligar para maiúsculas", search.get_result_names().size() == 1)
	_check("sem ligar para acentos", search._fold("Pokémon Açaí") == "pokemon acai")
	search.set_query("zzzz")
	_check("nada encontrado -> aviso", search.get_result_names().is_empty() and search._empty.visible)

	print("\n== escolher acende a faixa pelas ruas ==")
	search.set_query("balatro")
	search.choose_selected()
	await process_frame
	_check("fechou e acendeu a faixa", not search.is_open() and guide.has_route())
	var portal = city.get_node("Building_%d/GamePortal" % BALATRO)
	var points: PackedVector3Array = guide.route_points(player.global_position, portal)
	print("   rota: ", points)
	# Os caminhos da estrela (28.4): o meio de uma rua ou de um caminho do centro, os mesmos do mapa.
	var streets: Array = get_first_node_in_group("world_map").get_map_data()["streets"]
	var on_streets := true
	for i in range(1, points.size() - 2):
		var p := Vector2(points[i].x, points[i].z)
		on_streets = on_streets and (p.length() < CenterPlan.PLAZA_RADIUS or streets.any(func(street: Dictionary) -> bool:
			for k: int in street["line"].size() - 1:
				if Geometry2D.get_closest_point_to_segment(p, street["line"][k], street["line"][k + 1]).distance_to(p) < 0.2:
					return true
			return false))
	_check("pontos do meio no meio de uma rua", on_streets and points.size() > 4)
	var length: float = 0.0
	for i in points.size() - 1:
		length += points[i].distance_to(points[i + 1])
	print("   %.0f m, %d manchas" % [length, guide.get_mark_count()])
	_check("uma mancha a cada 2 m", absi(guide.get_mark_count() - roundi(length / 2.0)) <= 1)
	var mark: Decal = guide.get_child(0)
	var neon: Color = root.get_node("GameCategories").get_neon_color("cartas")
	_check("na cor do bairro", Color(mark.modulate, 1.0).is_equal_approx(neon))

	print("\n== some ao chegar ==")
	player.global_position = portal.global_position + portal.global_transform.basis.z * 1.0
	for i in 30:
		await process_frame
	_check("faixa apagou", not guide.has_route())

	print("\n== some depois de 60 s ==")
	guide.show_route(player, city.get_node("Building_413150/GamePortal"))
	var lifetime: float = guide._lifetime
	_check("a faixa dura 60 s, ou o tempo de andar até lá (%.0f s)" % lifetime, lifetime >= 60.0)
	guide._started_ms -= int(lifetime * 1000.0) - 5000
	for i in 5:
		await process_frame
	_check("5 s antes do fim, ela continua acesa", guide.has_route())
	guide._started_ms -= 6000
	for i in 5:
		await process_frame
	_check("faixa apagou", not guide.has_route())

	await _check_village(city, player, guide)
	city.queue_free()
	await process_frame
	await _check_account()
	await _check_friends()

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


# --- Os amigos (27.10) ---------------------------------------------------------

func _check_friends() -> void:
	print("\n== os amigos na busca ==")
	load("res://tests/fake_library.gd").install(root, 60, true, true)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(1.0).timeout
	var player = city.get_node("Player")
	var search = player.get_game_search()
	var guide = city.get_node("RouteGuide")
	var crowd := get_first_node_in_group("friend_crowd")
	var map = get_first_node_in_group("world_map")
	var portal: Node3D = get_nodes_in_group("game_portal").filter(
			func(node: Node) -> bool: return node.app_id > 0 and not guide.village.holds(node.global_position))[0]
	var game: String = portal.get_game_name()
	var square := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 8.0))
	player.teleport_to(square)
	# O 3 tem o nome de um jogo que está na cidade.
	var friends: Array = [Pins.friend(1), Pins.friend(2), Pins.friend(3, 0, game), Pins.friend(4, portal.app_id)]
	await Pins.set_friends(self, friends, [2])

	await _press("search_game")
	search.set_query("inventado")
	_check("os três \"Inventado\", pelo nome", Array(search.get_result_names()).filter(
			func(found: String) -> bool: return found.begins_with("Inventado")).size() == 3)
	print("   ", search.get_result_names())
	for case: Array in [[1, "na praça"], [2, "na vila"], [4, "na porta de %s" % game]]:
		search.set_query("Inventado %02d" % case[0])
		_check("Inventado %02d: \"%s\", com a foto e a distância" % case, _row_texts(search, 0).has(case[1])
				and _row_has_face(search, 0) and _row_texts(search, 0).any(func(text: String) -> bool: return text.ends_with(" m")))
	search.set_query(game)
	var same: Array = range(search.get_result_names().size()).filter(
			func(i: int) -> bool: return search.get_result_names()[i] == game)
	_check("amigo e jogo de mesmo nome: os dois, e só o amigo tem foto", same.size() == 2
			and same.filter(func(i: int) -> bool: return _row_has_face(search, i)).size() == 1)

	print("\n== escolher: a faixa até ele, e ele espera ==")
	search.set_query("Inventado 01")
	await Pins.until_he_moves(self, Pins.id(1))  # escolhe-se quem está andando
	search.set_query("Inventado 01")
	await _key(KEY_ENTER)
	var spot: Vector3 = crowd.where_is(Pins.id(1))
	_check("Enter acende a faixa até onde ele está", not search.is_open() and guide.has_route()
			and guide.get_target_position().distance_to(spot) < 0.2)
	_check("a faixa dura os 2 minutos", guide._lifetime >= 120.0)
	_check("a faixa tem cor cheia, no tom do estado dele", guide.get_target_color().s > 0.7
			and absf(guide.get_target_color().h - crowd.body_of(Pins.id(1)).get_status_color().h) < 0.02)
	await Pins.pass_time(self, 100.0, 0.5)
	_check("100 s depois, ele continua lá", crowd.where_is(Pins.id(1)).distance_to(spot) < 0.5)
	# A ficha, ao fechar, solta o amigo: com a faixa acesa, a busca pede de novo.
	crowd.hold(Pins.id(1), 0.0)
	await create_timer(0.6).timeout
	_check("solto por outro com a faixa acesa, ele é segurado de novo", crowd._people[Pins.id(1)].hold > 0.0)
	search._process(119.0 - (120.0 - search._waiting_left))
	_check("aos 119 s ainda se espera", guide.has_route() and search._waiting_id == Pins.id(1))
	search._process(2.0)
	await create_timer(0.3).timeout
	_check("passados os 2 minutos: a faixa apaga e ele é solto", not guide.has_route() and search._waiting_id.is_empty()
			and crowd._people[Pins.id(1)].hold == 0.0)

	print("\n== chegar até ele ==")
	await _press("search_game")
	search.set_query("Inventado 01")
	await _pad(JOY_BUTTON_A)
	_check("A, no controle, também acende", guide.has_route())
	spot = crowd.where_is(Pins.id(1))
	player.teleport_to(Transform3D(Basis.IDENTITY, spot + Vector3(2.0, 0.1, 0.0)))
	await create_timer(0.8).timeout
	_check("você chegou: a faixa apaga, e a espera longa acaba", not guide.has_route() and search._waiting_id.is_empty()
			and crowd._people[Pins.id(1)].hold <= search.ARRIVED_GRACE)

	print("\n== o ausente ==")
	player.teleport_to(square)
	guide.clear_route()
	friends[1].status = SteamFriend.Status.AWAY
	await _press("search_game")
	search.set_query("Inventado 02")
	await _key(KEY_ENTER)
	_check("a faixa até o ausente é cinza, como a plaquinha dele (%.2f)" % guide.get_target_color().s, guide.has_route()
			and guide.get_target_color().s < 0.4)
	friends[1].status = SteamFriend.Status.ONLINE

	print("\n== na porta ==")
	player.teleport_to(square)
	await _press("search_game")
	search.set_query("Inventado 04")
	await _key(KEY_ENTER)
	await create_timer(0.6).timeout
	_check("quem está na porta: a faixa vai até a porta, e fica", guide.has_route()
			and guide.get_target_position().is_equal_approx(portal.global_position))

	print("\n== o atalho: perto, e não em cima ==")
	for case: Array in [[1, "shift"], [2, "controle"], [1, "casa"]]:
		player.teleport_to(square)
		guide.clear_route()
		if case[1] == "casa":
			player.teleport_to(city.get_home().get_spawn_transform())
			player.set_indoors(true)
		await _press("search_game")
		search.set_query("Inventado %02d" % case[0])
		spot = crowd.where_is(Pins.id(case[0]))
		if case[1] == "shift":
			await _shift_enter()
		elif case[1] == "controle":
			await _pad(JOY_BUTTON_X)
		else:
			_check("em casa a dica do Enter diz \"ir até perto\"", search._enter_hint.text == "ir até perto")
			await _key(KEY_ENTER)
		await create_timer(1.5).timeout
		var flat := Vector2(player.global_position.x - spot.x, player.global_position.z - spot.z)
		var ahead: Vector3 = -player.global_basis.z
		_check("%s: a %.1f m dele, olhando para ele" % [case[1], flat.length()], flat.length() > 1.2 and flat.length() < 2.5
				and Vector2(ahead.x, ahead.z).normalized().dot(-flat.normalized()) > 0.9)
		_check("e ele fica", crowd.where_is(Pins.id(case[0])).distance_to(spot) < 0.5)
		player.set_indoors(false)

	print("\n== quem sai ==")
	player.teleport_to(square)
	guide.clear_route()
	await _press("search_game")
	search.set_query("inventado")
	var chosen: String = search.get_result_names()[1]
	await _key(KEY_DOWN)
	var other: String = search.get_result_names()[0]
	friends = friends.filter(func(friend: SteamFriend) -> bool: return friend.name != other)
	await Pins.set_friends(self, friends, [2])
	await process_frame
	_check("sai outro com a busca aberta: some, e a escolha continua", not other in search.get_result_names()
			and search.get_result_names()[search.get_selected_index()] == chosen)
	friends = friends.filter(func(friend: SteamFriend) -> bool: return friend.name != chosen)
	await Pins.set_friends(self, friends, [2])
	await process_frame
	_check("sai o escolhido: a escolha continua numa linha que existe", not chosen in search.get_result_names()
			and search.get_selected_index() < search.get_result_names().size())
	search.set_query("Inventado")
	var last: String = search.get_result_names()[0]
	await _key(KEY_ENTER)
	_check("a faixa acesa até %s" % last, guide.has_route())
	await Pins.set_friends(self, friends.filter(func(friend: SteamFriend) -> bool: return friend.name != last), [2])
	await create_timer(0.6).timeout
	_check("sai o da faixa: ela apaga", not guide.has_route() and search._waiting_id.is_empty())
	var app := root.get_node("AppConfig")
	var hidden_before = app._config.get_value("steam", "hidden_friends", "")
	app._config.set_value("steam", "hidden_friends", Pins.id(3))
	await Pins.set_friends(self, [Pins.friend(3, 0, game)])
	await _press("search_game")
	search.set_query(game)
	_check("o escondido não aparece", search.get_result_names().size() == 1 and not _row_has_face(search, 0))
	await _press("search_game")
	app._config.set_value("steam", "hidden_friends", hidden_before)
	await Pins.set_friends(self, [])
	city.queue_free()
	await process_frame


## Os textos da linha número "index" da janela.
func _row_texts(search: Node, index: int) -> Array:
	if index >= search._rows.size():
		return []
	return search._rows[index].find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)


func _row_has_face(search: Node, index: int) -> bool:
	return index < search._rows.size() and search._rows[index].get_child(0).get_children().any(
			func(child: Node) -> bool: return child.get_class() == "Control")


# --- A vila (26.9) -------------------------------------------------------------

func _check_village(city: Node, player: Node3D, guide: Node) -> void:
	print("\n== a rota na vila ==")
	var had_config := FileAccess.file_exists(CONFIG)
	var backup := FileAccess.get_file_as_bytes(CONFIG) if had_config else PackedByteArray()
	root.get_node("AppConfig").set_home_theme("cabana")
	for i in 600:
		if city.get_home_cabin() != null:
			break
		await process_frame
	for i in 5:
		await physics_frame
	var cabin: Node3D = city.get_home_cabin()
	var village: Node3D = get_first_node_in_group(&"village")
	_check("a cidade de teste tem a vila e a cabana", cabin != null and village != null)
	if cabin == null or village == null:
		return
	var plan: VillagePlan = village.get_plan()
	var terrain: Node3D = city._backdrop_terrain()
	var trail: PackedVector3Array = terrain.trail_world_points()
	var in_town: Array[Node] = []
	var in_village: Array[Node] = []
	for portal: Node in get_nodes_in_group("game_portal"):
		if portal.app_id > 0:
			(in_village if village.is_ancestor_of(portal) else in_town).append(portal)

	# De onde se sai. As da vila: no caminho e atrás de casas da primeira e da segunda fila.
	var from: Dictionary[String, Vector3] = {
		"praça": Vector3(0.0, 0.0, 8.0), "praça, a oeste": Vector3(-9.0, 0.0, 2.0),
		"o caminho da vila": plan.path.sample_baked(lerpf(plan.gate.offset, plan.castle.offset, 0.6)),
		"atrás da 6ª casa": plan.houses[5].place * Vector3(0.0, 0.0, -plan.houses[5].size.y / 2.0 - 1.0),
		"atrás da 20ª casa": plan.houses[19].place * Vector3(0.0, 0.0, -plan.houses[19].size.y / 2.0 - 1.0),
		"atrás da 2ª fila": plan.back_houses[1].place * Vector3(0.0, 0.0, -plan.back_houses[1].size.y / 2.0 - 1.0),
		"meio da trilha": trail[trail.size() / 2], "alto da trilha": trail[-1],
		"cabana": cabin.get_stairs_foot(),
	}
	for stop: Node3D in get_nodes_in_group("transit_stop"):
		from["metrô %s" % stop.name] = stop.get_exit_transform().origin
	for i: int in range(0, in_town.size(), 4):
		from["porta de outro bairro %d" % i] = in_town[i].get_return_transform().origin

	# Aonde se vai: toda porta da vila, as 24 casas (com ou sem jogo hoje) e o castelo.
	var to: Dictionary[String, Transform3D] = {
		"castelo": Transform3D(plan.castle.place.basis, plan.castle.front())}
	for i: int in plan.houses.size():
		to["%dª casa" % (i + 1)] = plan.houses[i].place.translated_local(Vector3(0.0, 0.0, plan.houses[i].walls().y / 2.0 + 0.7))
	for portal: Node in in_village:
		to["porta %d" % portal.app_id] = portal.global_transform
	_check("%d saídas e %d chegadas" % [from.size(), to.size()], from.size() >= 15 and in_village.size() >= 2)

	var walls: Array[String] = []
	var lost: Array[String] = []
	var wrong_gate: Array[String] = []
	var off_path: Array[String] = []
	for start: String in from:
		for goal: String in to:
			var points: PackedVector3Array = guide.points_to(from[start], to[goal])
			var label := "%s -> %s" % [start, goal]
			for hit: String in RouteWalls.hits(root.world_3d, points):
				walls.append("%s: %s" % [label, hit])
			if not points[0].is_equal_approx(from[start]) or not points[-1].is_equal_approx(to[goal].origin):
				lost.append(label)
			if from[start].z > plan.gate.place.origin.z:
				if not RouteWalls.crosses_gate_once(points, plan):
					wrong_gate.append(label)
				if goal == "castelo" and RouteWalls.share_on_path(points, plan) < 0.98:
					off_path.append(label)
	_report("nenhuma rota até a vila bate em parede, mureta, árvore ou poste", walls)
	_report("toda rota sai do jogador e acaba na porta escolhida", lost)
	_report("quem vem da cidade entra só pelo portão, uma vez", wrong_gate)
	_report("e segue a curva do caminho", off_path)
	var straight := Vector3(0.0, 0.0, 8.0).distance_to(plan.castle.front())
	var walked: float = RouteWalls.length(guide.points_to(Vector3(0.0, 0.0, 8.0), to["castelo"]))
	_check("da praça ao castelo, sem dar volta (%.0f m; em linha reta, %.0f m)" % [walked, straight], walked < straight * 1.25)

	# E da vila para a cidade.
	walls.clear()
	lost.clear()
	wrong_gate.clear()
	for start: String in ["o caminho da vila", "atrás da 6ª casa", "alto da trilha", "cabana"]:
		for portal: Node in in_town:
			var points: PackedVector3Array = guide.route_points(from[start], portal)
			var label := "%s -> %s" % [start, portal.get_parent().name]
			# Só até as ruas: dali em diante é a rota de sempre.
			var town := 0
			while points[town].z < plan.gate.place.origin.z + 3.0:
				town += 1
			for hit: String in RouteWalls.hits(root.world_3d, points.slice(0, town + 1)):
				walls.append("%s: %s" % [label, hit])
			if not RouteWalls.crosses_gate_once(points, plan):
				wrong_gate.append(label)
			if Vector2(points[-1].x - portal.global_position.x, points[-1].z - portal.global_position.z).length() > 0.01:
				lost.append(label)
	_report("da vila para a cidade, a rota também não bate em nada", walls)
	_report("sai só pelo portão", wrong_gate)
	_report("e chega à porta certa", lost)

	print("\n== a volta do jogo ==")
	var door: Node = in_village[-1]
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 8.0)))
	guide.show_route(player, in_town[0])
	_check("há uma faixa para outro lugar", guide.has_route())
	root.get_node("GameLauncher").session_ended.emit(door.app_id, null, true, "")
	await process_frame
	_check("o jogador volta à porta da casa do jogo", player.global_position.distance_to(door.get_return_transform().origin) < 0.5)
	_check("e a faixa antiga some", not guide.has_route())
	guide.show_route_to(player, to["castelo"], Color.WHITE)
	_check("a faixa até o castelo acende e aponta para ele", guide.has_route()
			and guide.get_target_position().is_equal_approx(plan.castle.front()))
	guide.clear_route()

	if had_config:
		var file := FileAccess.open(CONFIG, FileAccess.WRITE)
		file.store_buffer(backup)
		file.close()


# --- A conta (26.13) -------------------------------------------------------------

func _check_account() -> void:
	load("res://tests/quiet_friends.gd").install(root)
	var fake: GDScript = load("res://tests/fake_library.gd")
	var watch: Node = root.get_node("InstallWatch")
	var launcher: Node = root.get_node("GameLauncher")
	var owned: Node = root.get_node("OwnedGames")
	var urls: Array[String] = []
	launcher.url_opener = func(url: String) -> int:
		urls.append(url)
		return OK

	# 29 RPGs na conta (26 no disco: 24 com casa e 2 no castelo), 40 para a estante ter
	# mais de uma página, e dois de cartas.
	var rpgs: Array[SteamGame] = []
	for i: int in 30:
		rpgs.append(_game(FIRST_ID + i, "rpg"))
	var account: Array[SteamGame] = rpgs.slice(0, 29)
	for i: int in 40:
		account.append(_game(FIRST_ID + 200 + i, "rpg"))
	var card_game := _game(OTHER, "cartas")
	account.append_array([card_game, _game(OTHER_AWAY, "cartas")])
	var disk: Array[SteamGame] = rpgs.slice(0, 26)
	disk.append(card_game)
	var library := root.get_node("SteamLibrary")
	library._games = disk
	library._games_by_id.clear()
	var minutes := {}
	for game: SteamGame in disk:
		library._games_by_id[game.app_id] = game
		minutes[game.app_id] = 10 * (FIRST_ID + 1000 - game.app_id)
	library._games_loaded = true
	root.get_node("GameArt").allow_downloads = false
	fake.set_account(root, account)
	fake.set_on_disk(root, disk.map(func(game: SteamGame) -> int: return game.app_id))
	fake.set_playtimes(root, minutes)
	fake.forget_residents()

	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(1.0).timeout
	var player = city.get_node("Player")
	var search = player.get_game_search()
	var guide = city.get_node("RouteGuide")
	var village: Node3D = get_first_node_in_group(&"village")
	fake.set_state(root, DARK_HOUSE, watch.State.NONE)
	await physics_frame
	var shelf: Node3D = village.get_castle().get_hall().get_shelf()
	_check("um de cada: com casa (acesa e apagada) e na estante (pronto e para instalar)",
			village.find_game(IN_HOUSE).get("shelf", 1) == null and village.find_game(DARK_HOUSE).get("shelf", 1) == null
			and village.find_game(IN_CASTLE).get("shelf") == shelf and village.find_game(DARK_CASTLE).get("shelf") == shelf)
	var square := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 8.0))
	player.teleport_to(square)

	print("\n== a conta: o que aparece ==")
	await _press("search_game")
	search.set_query("sonda")
	var names: Array = Array(search.get_result_names())
	print("   ", names)
	_check("os prontos primeiro, depois os para instalar; o de outro bairro fora do disco não entra",
			_same(names.slice(0, 3), [IN_HOUSE, IN_CASTLE, OTHER]) and _same(names.slice(3), [DARK_HOUSE, DARK_CASTLE]))
	for id: int in [IN_HOUSE, IN_CASTLE, OTHER]:
		_check("%s: sem marca, com distância" % NAMES[id], not _row_has(search, id, "para instalar")
				and not _row_has(search, id, "instalando") and _row_has(search, id, " m"))
	for id: int in [DARK_HOUSE, DARK_CASTLE]:
		_check("%s: \"para instalar\", com distância" % NAMES[id], _row_has(search, id, "para instalar")
				and _row_has(search, id, " m"))
	await _press("search_game")
	fake.set_state(root, DARK_CASTLE, watch.State.DOWNLOADING)
	await _press("search_game")
	search.set_query("sonda")
	_check("baixando: a linha diz \"instalando\"", _row_has(search, DARK_CASTLE, "instalando")
			and not _row_has(search, DARK_CASTLE, "para instalar"))
	await _press("search_game")
	fake.set_state(root, DARK_CASTLE, watch.State.NONE)
	await physics_frame
	# Instalando, ele pegou a casa apagada; cancelado, cada um volta ao seu lugar.
	_check("cancelado o download, a casa apagada e a estante voltam como antes",
			village.find_game(DARK_HOUSE).get("shelf", 1) == null and village.find_game(DARK_CASTLE).get("shelf") == shelf)

	print("\n== pelo teclado ==")
	for id: int in [IN_CASTLE, DARK_CASTLE]:
		player.teleport_to(square)
		guide.clear_route()
		_turn_away(shelf, id)
		await _press("search_game")
		search.set_query(NAMES[id])
		await _key(KEY_ENTER)
		var spot: Dictionary = village.find_game(id)
		_check("Enter em %s: a faixa vai até a estante, aberta na página dele" % NAMES[id], not search.is_open()
				and guide.has_route() and guide.get_target_position().is_equal_approx(spot["door"].origin)
				and shelf.get_box(id) != null and not player.is_traveling())
		var walls: Array = RouteWalls.hits(root.world_3d, guide.points_to(square.origin, spot["door"]))
		_check("e a rota não atravessa parede (%d)" % walls.size(), walls.is_empty())
	guide.clear_route()
	player.teleport_to(square)
	await _press("search_game")
	search.set_query("sonda")
	for i: int in 4:
		await _key(KEY_DOWN)
	var chosen: String = search.get_result_names()[search.get_selected_index()]
	_check("a seta desce até o 5º (%s)" % chosen, search.get_selected_index() == 4)
	await _shift_enter()
	await create_timer(1.5).timeout
	var chosen_id: int = NAMES.find_key(chosen)
	_check("Shift+Enter leva até lá", not search.is_open()
			and player.global_position.distance_to(village.find_game(chosen_id)["arrival"].origin) < 0.5)
	player.teleport_to(square)
	await _press("search_game")
	search.set_query(NAMES[DARK_HOUSE])
	await _key(KEY_ENTER)
	_check("Enter na casa apagada: a faixa vai até a porta dela", guide.has_route()
			and guide.get_target_position().is_equal_approx(village.find_game(DARK_HOUSE)["door"].origin))

	print("\n== pelo controle ==")
	for id: int in [DARK_CASTLE, DARK_HOUSE, IN_HOUSE, IN_CASTLE]:
		player.teleport_to(square)
		_turn_away(shelf, id)
		await _pad(JOY_BUTTON_Y)
		search.set_query(NAMES[id])
		await _pad(JOY_BUTTON_X)
		await create_timer(1.5).timeout
		var spot: Dictionary = village.find_game(id)
		_check("X em %s leva até lá" % NAMES[id], not search.is_open()
				and player.global_position.distance_to(spot["arrival"].origin) < 0.5
				and (spot["shelf"] == null or shelf.get_box(id) != null))
	player.teleport_to(square)
	guide.clear_route()
	_turn_away(shelf, DARK_CASTLE)
	await _pad(JOY_BUTTON_Y)
	search.set_query(NAMES[DARK_CASTLE])
	await _pad(JOY_BUTTON_A)
	await process_frame
	_check("A acende o caminho até a estante", guide.has_route() and shelf.get_box(DARK_CASTLE) != null)

	print("\n== em casa ==")
	player.teleport_to(city.get_home().get_spawn_transform())
	player.set_indoors(true)
	_turn_away(shelf, DARK_CASTLE)
	await _press("search_game")
	search.set_query(NAMES[DARK_CASTLE])
	await _key(KEY_ENTER)
	await create_timer(1.5).timeout
	_check("Enter leva de casa até a estante do castelo", shelf.get_box(DARK_CASTLE) != null
			and player.global_position.distance_to(shelf.get_return_transform().origin) < 0.5)
	player.set_indoors(false)
	_check("nada foi aberto nem pedido à Steam", urls.is_empty() and not launcher.is_busy()
			and watch.state_of(DARK_CASTLE) == watch.State.NONE and watch.state_of(DARK_HOUSE) == watch.State.NONE)

	print("\n== um amigo no castelo ==")
	await Pins.set_friends(self, [Pins.friend(5, IN_CASTLE)])
	player.teleport_to(square)
	guide.clear_route()
	_turn_away(shelf, IN_CASTLE)
	await _press("search_game")
	search.set_query("Inventado 05")
	_check("jogando um da estante: \"no castelo\"", _row_texts(search, 0).has("no castelo"))
	await _key(KEY_ENTER)
	_check("Enter: a faixa vai até a estante, aberta na página do jogo", guide.has_route()
			and guide.get_target_position().is_equal_approx(village.find_game(IN_CASTLE)["door"].origin)
			and shelf.get_box(IN_CASTLE) != null)
	await Pins.set_friends(self, [])

	print("\n== a conta chega com a busca aberta ==")
	player.teleport_to(square)
	guide.clear_route()
	await _press("search_game")
	search.set_query("sonda")
	var before: int = search.get_result_names().size()
	await _key(KEY_DOWN)
	chosen = search.get_result_names()[search.get_selected_index()]
	account.append(rpgs[29])
	fake.set_account(root, account)
	owned.loaded.emit()
	await process_frame
	await process_frame
	_check("o jogo novo entra, sem perder o texto nem a escolha", search.get_result_names().size() == before + 1
			and NAMES[LATE] in search.get_result_names()
			and search.get_result_names()[search.get_selected_index()] == chosen)
	search.set_query(NAMES[LATE])
	await _key(KEY_ENTER)
	for i: int in 5:
		await process_frame
	_check("e dá para ir até ele: a estante se refez depois da pausa", guide.has_route()
			and shelf.get_box(LATE) != null)

	print("\n== centenas de jogos ==")
	guide.clear_route()
	for i: int in 600:
		account.append(_game(FIRST_ID + 1000 + i, "rpg"))
	fake.set_account(root, account)
	owned.loaded.emit()
	await process_frame
	await _press("search_game")
	var started := Time.get_ticks_usec()
	for text: String in ["j", "jo", "jog", "jogo", "jogo ", "jogo i"]:
		search.set_query(text)
	var each := (Time.get_ticks_usec() - started) / 6000.0
	_check("%d na lista; cada letra digitada leva %.1f ms" % [search.get_result_names().size(), each],
			search.get_result_names().size() > 600 and each < 50.0)
	await _press("search_game")
	city.queue_free()
	await process_frame


## Deixa a estante numa página sem este jogo: só a busca pode trazê-lo de volta.
func _turn_away(shelf: Node, app_id: int) -> void:
	while shelf.get_box(app_id) != null:
		shelf.next_page()


## Um jogo inventado, com a tag do bairro dado.
func _game(app_id: int, district: String) -> SteamGame:
	var game := SteamGame.new()
	game.app_id = app_id
	game.name = NAMES.get(app_id, "Jogo Inventado %04d" % (app_id - FIRST_ID))
	root.get_node("StoreInfo")._cache[str(app_id)] = {"fetched": int(Time.get_unix_time_from_system()), "hero": "",
			"header": "", "tags": [Profiles.district(district).tags[0]], "capsule": "", "capsule_2x": ""}
	return game


## Os nomes são os destes jogos, em qualquer ordem?
func _same(names: Array, ids: Array) -> bool:
	var wanted: Array = ids.map(func(id: int) -> String: return NAMES[id])
	wanted.sort()
	var got := names.duplicate()
	got.sort()
	return got == wanted


## A linha deste jogo, entre as que a busca mostra, tem um texto com este pedaço?
func _row_has(search: Node, app_id: int, piece: String) -> bool:
	var index := Array(search.get_result_names()).find(NAMES[app_id]) - int(search._scroll)
	if index < 0 or index >= search._rows.size():
		return false
	return search._rows[index].find_children("*", "Label", true, false).slice(1).any(
			func(label: Label) -> bool: return label.text.contains(piece))


func _key(code: Key, shift: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.shift_pressed = shift
		event.pressed = pressed
		root.push_input(event)
	await process_frame
	await process_frame


## Shift+Enter: a busca pergunta ao Input se o Shift está apertado.
func _shift_enter() -> void:
	_hold_shift(true)
	await _key(KEY_ENTER, true)
	_hold_shift(false)


func _hold_shift(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SHIFT
	event.physical_keycode = KEY_SHIFT
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _pad(index: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = index
		event.pressed = pressed
		root.push_input(event)
	await process_frame
	await process_frame


## Uma lista de erros vazia = certo. Mostra só os primeiros.
func _report(label: String, wrong: Array[String]) -> void:
	for line: String in wrong.slice(0, 6):
		print("   ", line)
	_check("%s (erros: %d)" % [label, wrong.size()], wrong.is_empty())


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	await process_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
