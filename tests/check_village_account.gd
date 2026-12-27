extends SceneTree
## Teste da vila de quem não tem nenhum RPG no disco (Fase 26.8.1).
##
## Cobre:
##   - 5 RPGs só na conta, com outros jogos no disco: a vila existe, com 5 portas apagadas, a
##     estação no largo, a rota, a busca, o mapa, o título, a montanha e o lugar da cabana;
##   - desinstalar o último RPG com o hub aberto não tira a vila, e reabrir também não;
##   - só RPGs na conta e nenhum jogo instalado: a cidade é o largo e a vila, e nem o aviso nem
##     a placa da porta dizem que ela está vazia;
##   - um bairro da grade, só com jogos na conta, continua sem existir; sem RPG no disco nem na
##     conta, não há vila.

const RouteWalls: GDScript = preload("res://tests/route_walls.gd")
const FIRST_ID: int = 9600000

var failures: int = 0
var fake: GDScript
var place_id: String = ""
var grid_ids: Array[String] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	fake = load("res://tests/fake_library.gd")
	for profile: DistrictProfile in Profiles.world().districts:
		if profile.place != null:
			place_id = profile.id
		elif not profile.tags.is_empty():
			grid_ids.append(profile.id)
	await _check_account_only()
	await _check_last_one()
	await _check_nothing_installed()
	await _check_none()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


## Jogos inventados do bairro, com 100 minutos cada.
func _make(first: int, count: int, district: String) -> Array[SteamGame]:
	var games: Array[SteamGame] = []
	for i: int in count:
		var game := SteamGame.new()
		game.app_id = FIRST_ID + first + i
		game.name = "Jogo Falso %d" % (first + i)
		games.append(game)
		root.get_node("StoreInfo")._cache[str(game.app_id)] = {"fetched": int(Time.get_unix_time_from_system()),
				"tags": [Profiles.district(district).tags[0]], "hero": "", "header": "", "capsule": "", "capsule_2x": ""}
	return games


## Abre a cidade com estes jogos no disco e na conta. Os moradores gravados continuam.
func _open_city(disk: Array[SteamGame], away: Array[SteamGame]) -> Node:
	var library := root.get_node("SteamLibrary")
	library._games = disk
	library._games_by_id.clear()
	var minutes := {}
	for game: SteamGame in disk + away:
		minutes[game.app_id] = 100
	for game: SteamGame in disk:
		library._games_by_id[game.app_id] = game
	library._games_loaded = true
	root.get_node("GameArt").allow_downloads = false
	fake.set_account(root, disk + away)
	fake.set_on_disk(root, disk.map(func(game: SteamGame) -> int: return game.app_id))
	fake.set_playtimes(root, minutes)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await physics_frame
	await physics_frame
	return city


func _close(city: Node) -> void:
	city.queue_free()
	await process_frame
	await process_frame


func _set_state(app_id: int, state: String) -> void:
	fake.set_state(root, app_id, root.get_node("InstallWatch").State[state])


func _village() -> Node3D:
	return get_first_node_in_group(&"village")


func _doors() -> Array:
	return get_nodes_in_group("game_portal").filter(func(portal: Node) -> bool: return _village().is_ancestor_of(portal))


func _ids(games: Array) -> Array:
	var ids: Array = games.map(func(game: Variant) -> int: return game.app_id)
	ids.sort()
	return ids


func _stations() -> Array:
	var neon: Color = root.get_node("GameCategories").get_neon_color(place_id)
	return get_nodes_in_group("transit_stop").filter(func(stop: Node) -> bool: return stop.color == neon)


## O que o título diz ao entrar na vila.
func _title(city: Node) -> String:
	var title: Node = city.get_node("Player").get_hud().get_district_title()
	var player: Node3D = city.get_node("Player")
	var plan: VillagePlan = _village().get_plan()
	player.global_position = Vector3(0.0, 0.5, 0.0)
	title.poll()
	title._last_shown_ms.clear()
	player.global_position = plan.path.sample_baked(plan.gate.offset + 6.0) + Vector3.UP * 0.5
	title.poll()
	return title.get_subtitle()


func _check_account_only() -> void:
	print("\n== 5 RPGs na conta, nenhum no disco ==")
	fake.forget_residents()
	var away := _make(0, 5, place_id)
	var city := await _open_city(_make(100, 6, grid_ids[0]), away + _make(200, 4, grid_ids[1]))
	_check("a vila existe", _village() != null)
	if _village() == null:
		await _close(city)
		return
	_check_places(city, away)
	_check("o bairro da grade só com jogos na conta continua sem existir",
			city._map.zone_rects(grid_ids[1]).is_empty() and city._sectors.size() == 2)
	_check("os do disco têm a porta deles na cidade", get_nodes_in_group("game_portal").size() == 11)
	_check("o título diz o que dá para fazer (%s)" % _title(city), _title(city) == "jogos para instalar")
	_check("a estação também (%s)" % _stations()[0].detail, _stations()[0].detail == "perto da praça · jogos para instalar")
	_set_state(away[2].app_id, "READY")
	_check("instalou um: o título e a estação contam (%s; %s)" % [_title(city), _stations()[0].detail],
			_title(city) == "1 jogo" and _stations()[0].detail.ends_with("1 jogo perto") and city._map.area_games(place_id) == 1)
	await _close(city)


## O que vale em toda cidade com a vila só com jogos da conta.
func _check_places(city: Node, away: Array[SteamGame]) -> void:
	var village := _village()
	var plan: VillagePlan = village.get_plan()
	var doors := _doors()
	_check("com uma porta por jogo, todas apagadas", _ids(doors) == _ids(away)
			and doors.all(func(portal: Node) -> bool: return portal.get_state() == portal.State.NOT_INSTALLED))
	var stations := _stations()
	_check("uma estação, no largo do portão", stations.size() == 1 and stations[0].global_position.z > plan.gate.place.origin.z
			and absf(stations[0].global_position.x) < CityLayout.BLOCK_PITCH / 2.0)
	var guide: Node = city.get_node("RouteGuide")
	var wrong: Array[String] = []
	for from: Vector3 in [Vector3(0.0, 0.0, 8.0), stations[0].get_exit_transform().origin]:
		for portal: Node in doors:
			var points: PackedVector3Array = guide.route_points(from, portal)
			if not RouteWalls.crosses_gate_once(points, plan, village.GATE_OPENING) or points[-1] != portal.global_position:
				wrong.append("%s: fora do portão ou da porta" % portal.get_parent().name)
			wrong.append_array(RouteWalls.hits(root.world_3d, points))
	_check("a rota chega a cada porta, da praça e da estação, sem bater em nada %s" % [wrong], wrong.is_empty())
	var search: Node = city.get_node("Player").get_game_search()
	search._gather()
	var found: Array = search._entries.map(func(entry: RefCounted) -> int: return entry.app_id)
	_check("a busca acha todos", away.all(func(game: SteamGame) -> bool: return found.count(game.app_id) == 1))
	var areas: Array = city._map.get_map_data()["areas"].filter(func(area: Dictionary) -> bool: return area["id"] == place_id)
	_check("o mapa tem a vila, com um ponto vazado por porta", areas.size() == 1
			and areas[0]["place"]["houses"].size() == away.size()
			and areas[0]["place"]["houses"].all(func(house: Dictionary) -> bool: return not house["lit"]))
	_check("a montanha está lá, com a trilha e o lugar da cabana",
			city.get_node_or_null("BackdropTerrain_%s" % place_id) != null and city._trail_home_address() != null)


func _check_last_one() -> void:
	print("\n== o último RPG do disco sai ==")
	fake.forget_residents()
	var others := _make(100, 6, grid_ids[0])
	var rpgs := _make(0, 5, place_id)
	var city := await _open_city(others + rpgs.slice(0, 1), rpgs.slice(1))
	var village := _village()
	_check("com um no disco, a vila tem uma porta acesa", village != null
			and _doors().filter(func(portal: Node) -> bool: return portal.get_state() == portal.State.READY).size() == 1)
	if village == null:
		await _close(city)
		return
	var homes := _doors().map(func(portal: Node) -> int: return portal.app_id)
	_set_state(rpgs[0].app_id, "NONE")
	await process_frame
	_check("desinstalou com o hub aberto: a vila fica, com todos em casa", _village() == village
			and _doors().map(func(portal: Node) -> int: return portal.app_id) == homes)
	_check("e o título não conta mais ninguém (%s)" % _title(city), _title(city) == "jogos para instalar")
	await _close(city)
	city = await _open_city(others, rpgs)
	_check("reabriu o hub: a vila está lá, com cada um na mesma casa", _village() != null
			and _doors().map(func(portal: Node) -> int: return portal.app_id) == homes)
	await _close(city)


func _check_nothing_installed() -> void:
	print("\n== 5 RPGs na conta, nenhum jogo instalado ==")
	fake.forget_residents()
	var away := _make(0, 5, place_id)
	var city := await _open_city([] as Array[SteamGame], away)
	_check("a vila existe, e é o único bairro", _village() != null and city._sectors.keys() == [place_id])
	if _village() == null:
		await _close(city)
		return
	_check_places(city, away)
	await process_frame
	var messages := Array(city.get_node("Player").get_hud().get_messages())
	var district: String = root.get_node("GameCategories").get_category_name(place_id)
	_check("o aviso diz onde instalar %s" % [messages], messages.any(func(text: String) -> bool:
			return text.begins_with("Nenhum jogo instalado") and district in text and "para instalar" in text))
	city._show_city_state_at_door()
	_check("a placa da porta não diz que a cidade está vazia", city.get_home().get_door_status().is_empty()
			and not "vazia" in city.get_home().get_front_door().detail)
	await _close(city)


func _check_none() -> void:
	print("\n== nenhum RPG, nem no disco nem na conta ==")
	fake.forget_residents()
	var city := await _open_city(_make(100, 6, grid_ids[0]), _make(200, 4, grid_ids[1]))
	_check("sem vila, sem montanha e sem estação", _village() == null and _stations().is_empty()
			and get_nodes_in_group(&"mountain_trail").is_empty() and city._sectors.keys() == [grid_ids[0]])
	await _close(city)


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
