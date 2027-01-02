extends SceneTree
## Teste dos lugares do passeio na CIDADE montada (Fase 27.4): a praça e o largo da vila, com o
## metrô, as torres, os canteiros e o que mais a cidade põe por cima do plano. A vila sozinha é
## do check_friend_places.
##
## Cobre, sempre pela colisão do que foi construído:
##   - sem nenhum jogo do bairro da vila, a praça é o único lugar do passeio;
##   - na cidade pequena e na grande (200 jogos, com horas), as oito paradas da praça e as do
##     largo estão livres, e a volta da praça não passa pelo chafariz, pela torre do relógio,
##     pela saída do metrô, pela torre da casa nem por canteiro;
##   - TODOS os caminhos que mexem na cidade pronta deixam as paradas no lugar e livres: trocar a
##     qualidade, voltar de um jogo, a conta relida com um jogo novo, um jogo instalado e
##     removido, e a casa mudar de endereço nos dois sentidos.
##
## Um caso só (ou alguns): ... -s res://tests/check_friend_places_city.gd -- pequena grande

const PLACE_ID: String = "rpg"
const FIRST_ID: int = 9000000
const Probe := preload("res://tests/friend_places_probe.gd")

var failures: int = 0
var fake: GDScript


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	fake = load("res://tests/fake_library.gd")
	var only := OS.get_cmdline_user_args()
	for part: Array in [["vazia", _check_empty], ["pequena", _check_small], ["grande", _check_big]]:
		if only.is_empty() or part[0] in only:
			await (part[1] as Callable).call()
	print("\nRESULTADO: ", "TUDO OK" if failures == 0 else "%d FALHA(S)" % failures)
	quit(failures)


func _check(what: String, passed: bool) -> void:
	print("[ok] " if passed else "[FALHOU] ", what)
	if not passed:
		failures += 1


func _report(what: String, wrong: Array[String]) -> void:
	_check("%s%s" % [what, "" if wrong.is_empty() else " (%d) %s" % [wrong.size(), wrong.slice(0, 6)]], wrong.is_empty())


func _make_city(count: int, without_place: bool = false, with_hours: bool = true) -> Node:
	var games: Array = fake.install(root, count, with_hours, true)
	if without_place:
		var store := root.get_node("StoreInfo")
		for game: SteamGame in games:
			if root.get_node("GameCategories").get_category_id(game.app_id) == PLACE_ID:
				store._cache[str(game.app_id)]["tags"] = [Profiles.district("acao").tags[0]]
		fake.set_account(root, games)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await physics_frame
	await physics_frame
	return city


func _check_empty() -> void:
	print("\n== nenhum jogo do bairro da vila (sem horas) ==")
	var city := await _make_city(12, true, false)
	var places: Array = city.get_friend_places()
	_check("só o centro, com 12 lugares (18 pontos em 11 paradas), para quem vier de qualquer jogo",
			places.size() == 1 and places[0].capacity() == 12 and places[0].stops.size() == 11
			and places[0].categories.is_empty())
	var rpg_fake_id := FIRST_ID + 777
	root.get_node("StoreInfo")._cache[str(rpg_fake_id)] = {"fetched": int(Time.get_unix_time_from_system()),
			"hero": "", "header": "", "tags": [Profiles.district(PLACE_ID).tags[0]], "capsule": "", "capsule_2x": ""}
	_check("sem jogos na ponta da vila, o arco dela está fechado e exit_for devolve INF",
			places[0].exit_for(rpg_fake_id) == Vector3.INF)
	_check_places(city, "sem vila")
	city.free()


func _check_big() -> void:
	print("\n== 200 jogos, com horas ==")
	var city := await _make_city(200)
	_check_places(city, "a cidade grande")
	city.free()


## A praça e o largo, contra tudo o que a cidade construiu.
func _check_places(city: Node, what: String) -> void:
	var places: Array = city.get_friend_places()
	var world: World3D = root.world_3d
	var center_place: FriendPlace = places[0]
	var center_node: Node3D = city.get_node("Center")
	var plan: CenterPlan = center_node.get_plan()
	var hops: Array[int] = [1, 2, 4, 7]
	_report("%s: as paradas do centro livres" % what, Probe.bad_stops(world, center_place))
	_report("%s: a volta do centro, ida e volta" % what, Probe.bad_walks(world, center_place, hops))
	var exit_wrong: Array[String] = []
	for exit: CenterPlan.Exit in plan.exits:
		if not center_node.is_open(exit.tip.id):
			continue
		var out := CenterStops.exit_spot(plan, exit.tip.id)
		for idx: int in [0, 5, 9]:
			var stop := center_place.stops[idx]
			exit_wrong.append_array(Probe.bad_walk(world, center_place, stop.entries[0], out,
					"%s → arco %s" % [Probe.label(center_place, idx), exit.tip.id]))
	_report("%s: das paradas até cada arco aberto, sem bater em nada" % what, exit_wrong)
	if places.size() < 2:
		return
	var yard: FriendPlace = places[1]
	_report("%s: as paradas da vila livres" % what, Probe.bad_stops(world, yard))
	var wrong: Array[String] = []
	var south := yard.path.sample_baked(yard.reach.x) + Vector3.UP * yard.ground
	for i: int in yard.stops.size():
		var entry := yard.stops[i].entries[0]
		if entry.z > -CenterPlan.GATE_RADIUS - 12.0:  # as do largo e as primeiras de dentro
			wrong.append_array(Probe.bad_walk(world, yard, south, entry, "praça → " + Probe.label(yard, i)))
	_report("%s: do começo do largo até elas, longe do metrô" % what, wrong)
	_check("%s: nenhum ponto é dos dois lugares" % what, places[0].stops.all(func(stop: FriendPlace.Stop) -> bool:
			return not yard.holds(stop.place.origin)))


func _check_small() -> void:
	print("\n== a cidade pequena, e o que muda nela ==")
	var city := await _make_city(27)
	var config := root.get_node("AppConfig")
	_check_places(city, "ao nascer")
	var places: Array = city.get_friend_places().duplicate()  # a de agora, para comparar depois
	var born: Array = places.map(func(place: FriendPlace) -> String: return Probe.print_of(place))
	var village: Node3D = get_nodes_in_group(&"village")[0]
	var same := func(what: String) -> void:
		await physics_frame
		await physics_frame
		var now: Array = city.get_friend_places()
		_check("%s: os mesmos lugares" % what, now.size() == places.size() and now[0] == places[0] and now[1] == places[1]
				and now.map(func(place: FriendPlace) -> String: return Probe.print_of(place)) == born)
		_report("%s: a praça livre" % what, Probe.bad_stops(root.world_3d, places[0]) + Probe.bad_walks(root.world_3d, places[0], [1, 4] as Array[int]))
		_report("%s: a vila livre" % what, Probe.bad_stops(root.world_3d, places[1]))

	var original: String = config.get_quality()
	for level: String in ["leve", "alta", original]:
		config.set_quality(level)
		await process_frame
		while city._backdrop_rebuilding:
			await process_frame
		await same.call("qualidade " + level)

	var app_id: int = village._houses[1].game.app_id
	root.get_node("GameLauncher").session_ended.emit(app_id, null, true, "")
	await process_frame
	await same.call("a volta de um jogo")

	for state: String in ["DOWNLOADING", "READY", "NONE"]:
		fake.set_state(root, app_id, root.get_node("InstallWatch").State[state])
	await same.call("um jogo instalado e removido")

	var game := SteamGame.new()
	game.app_id = 9999001
	game.name = "Jogo Que Chegou"
	root.get_node("StoreInfo")._cache[str(game.app_id)] = root.get_node("StoreInfo")._cache[str(village._houses[0].game.app_id)].duplicate()
	var account: Array[SteamGame] = root.get_node("OwnedGames")._account.duplicate()
	account.append(game)
	fake.set_account(root, account)
	await same.call("a conta relida com um jogo novo")

	var address: String = config.get_home_theme()
	var in_tower := {}
	var reserved := {}
	for theme: String in ["cabana", "", address]:
		config.set_home_theme(theme)
		await create_timer(0.3).timeout
		in_tower[city.is_home_in_tower()] = true
		reserved[city._plaza_reserved.size()] = true
		await same.call("a casa em '%s'" % theme)
	_check("a casa mudou de endereço e a torre permaneceu reservada na praça %s" % [reserved.keys()],
			in_tower.size() > 1 and reserved.size() == 1 and not city._tower_reserved.is_empty()
			and city.get_home_tower() != null)
	city.free()
