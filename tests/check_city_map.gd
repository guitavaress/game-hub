extends SceneTree
## Teste da planta da cidade como dado (Fase 8.2), com a biblioteca de verdade
## e com 196 jogos falsos:
##   - o CityMap está no grupo "world_map";
##   - cada quarteirão pertence a um bairro só, sem sobrepor ninguém;
##   - os limites batem com o tamanho do mapa;
##   - area_name_at acerta a porta de cada jogo;
##   - (15.4) as zonas cobrem a cidade; cada bairro é contíguo e chega à borda;
##   - a faixa de luz conta o destino e avisa quando muda (route_changed);
##   - (19.9) com horas falsas, o bairro de nível 3 ganha território, o de
##     nível 0 não cresce, e a planta continua contígua e com borda;
##   - (26.9) a vila no mapa: o caminho, o castelo e um ponto por casa, cheio ou vazado
##     conforme o jogo; com 196 jogos, a rota chega a cada porta sem bater em nada;
##   - (26.10) o jogo sem casa está na estante do castelo: a frente dela fica no bairro
##     dele, e a rota chega lá.

const RouteWalls: GDScript = preload("res://tests/route_walls.gd")

var failures := 0
var _route_signals := 0
## Uma cidade grande, com 7 quarteirões de Ação e lugar para ela crescer. Com 200 jogos a
## borda é a mesma e já está quase cheia: a Ação pede 4 vagas e só acha 1 livre.
const COUNT: int = 196
## Um jogo que não está em nenhuma biblioteca de teste.
const NOT_INSTALLED_ID: int = 999999001
const Pins := preload("res://tests/friend_pins.gd")


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	print("== biblioteca de verdade ==")
	var city: Node = await _new_city()
	await _check_map(city, true)
	city.queue_free()
	await process_frame

	print("== %d jogos falsos ==" % COUNT)
	var library_script: GDScript = load("res://tests/fake_library.gd")
	library_script.install(root, COUNT)
	city = await _new_city()
	await _check_map(city, false)
	var without_hours: Dictionary = _town_zone_counts()
	var levels_ok := true
	for id: String in without_hours:
		levels_ok = levels_ok and city.district_level(id) == 0
	_check("sem horas, todo bairro no nível 0", levels_ok and not without_hours.is_empty())
	city.queue_free()
	await process_frame

	print("== %d jogos falsos, com horas falsas (19.9) ==" % COUNT)
	library_script.install(root, COUNT, true)
	city = await _new_city()
	await _check_map(city, false)
	_check_growth(city, without_hours)
	await _check_friends(city)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


func _check_map(city: Node, with_route: bool) -> void:
	var maps := get_nodes_in_group("world_map")
	_check("um CityMap no grupo world_map", maps.size() == 1)
	var map = maps[0]
	var data: Dictionary = map.get_map_data()
	var areas: Array = data["areas"]
	var games: Array = root.get_node("SteamLibrary").get_installed_games()

	var all_rects: Array[Rect2] = [data["plaza"]]
	var blocks := 0
	var total_games := 0
	for area: Dictionary in areas:
		for rect: Rect2 in area["rects"]:
			all_rects.append(rect)
			blocks += 1
		total_games += int(area["games"])
	var overlaps := 0
	for i in all_rects.size():
		for j in range(i + 1, all_rects.size()):
			if all_rects[i].intersects(all_rects[j]):
				overlaps += 1
	_check("%d bairros, %d quarteirões, sem sobreposição (%d)" % [areas.size(), blocks, overlaps], overlaps == 0 and blocks > 0)
	_check("a soma dos jogos dos bairros = a biblioteca (%d)" % games.size(), total_games == games.size())

	var order: Array = root.get_node("GameCategories").get_category_ids()
	var in_world_order := true
	var last := -1
	for area: Dictionary in areas:
		var at: int = order.find(area["id"])
		in_world_order = in_world_order and at > last
		last = at
	_check("bairros na ordem do mundo", in_world_order)

	var bounds: Rect2 = data["bounds"]
	var inside := true
	for rect in all_rects:
		inside = inside and bounds.encloses(rect.grow(-0.01))
	_check("os limites cobrem tudo (%d m de lado)" % int(bounds.size.x), inside and is_equal_approx(bounds.size.x, bounds.size.y) and bounds.size.x > 0.0)
	_check("praça no meio do mapa", (data["plaza"] as Rect2).has_point(Vector2.ZERO) and map.area_name_at(Vector3.ZERO) == "Praça")
	_check("fora do mapa não há bairro", map.area_name_at(Vector3(bounds.end.x + 50.0, 0.0, 0.0)).is_empty())

	var wrong := 0
	var outside_wrong := 0
	var places := _places(games)
	_check("todo jogo da biblioteca tem um lugar (%d de %d)" % [places.size(), games.size()], places.size() == games.size())
	for game in games:
		var place: Vector3 = places.get(game.app_id, Vector3.INF)
		if not bounds.has_point(Vector2(place.x, place.z)) \
				and Profiles.district(root.get_node("GameCategories").get_category_id(game.app_id)).place == null:
			outside_wrong += 1
		var expected: String = root.get_node("GameCategories").get_category_name(root.get_node("GameCategories").get_category_id(game.app_id))
		if map.area_name_at(place) != expected:
			wrong += 1
	_check("area_name_at acerta o lugar de cada jogo (erros: %d)" % wrong, wrong == 0)

	_check("só um bairro com lugar próprio tem jogo fora da mureta", outside_wrong == 0)
	await _check_village(city, map, data, with_route)

	var gates_ok := true
	for area: Dictionary in areas:
		var gate: Vector2 = area["gate"]
		gates_ok = gates_ok and gate != Vector2.INF and bounds.has_point(gate)
	_check("todo bairro tem o pórtico no mapa", gates_ok)
	_check_zones(city, map, areas, bounds, games)

	var guide: Node = city.get_node("RouteGuide")
	var player: Node3D = city.get_node("Player")
	var portal = get_nodes_in_group("game_portal").filter(func(n: Node) -> bool: return n.app_id > 0)[0]
	_route_signals = 0
	guide.route_changed.connect(func() -> void: _route_signals += 1)
	guide.show_route(player, portal)
	_check("faixa acesa: destino = a porta escolhida", guide.has_route() and guide.get_target_position().is_equal_approx(portal.global_position))
	_check("route_changed avisou ao acender", _route_signals >= 1)
	var before := _route_signals
	guide.clear_route()
	_check("route_changed avisou ao apagar", _route_signals > before and not guide.has_route())


## A VILA NO MAPA (26.9): o caminho, o castelo e um ponto por casa de jogo saem da planta
## (VillagePlan); o ponto é cheio só com o jogo pronto, e muda na hora. Com 196 jogos, a
## rota de fora chega a cada porta sem bater em nada.
func _check_village(city: Node, map: Node, data: Dictionary, small: bool) -> void:
	var village: Node3D = get_first_node_in_group(&"village")
	var with_place: Array = (data["areas"] as Array).filter(func(area: Dictionary) -> bool: return not area["place"].is_empty())
	_check("um bairro com lugar próprio no mapa", with_place.size() == 1 and village != null)
	if with_place.size() != 1 or village == null:
		return
	var plan: VillagePlan = village.get_plan()
	var place: Dictionary = with_place[0]["place"]
	var path: PackedVector2Array = place["path"]
	var worst := 0.0
	for point: Vector2 in path:
		worst = maxf(worst, plan.distance_to_path(point))
	_check("o caminho do mapa é o da planta, do largo à trilha (%d pontos)" % path.size(), path.size() > 40 and worst < 1.0
			and path[-1].distance_to(Vector2(plan.trail_start.x, plan.trail_start.z)) < 1.0)
	_check("o castelo também", place["castle"].is_equal_approx(Vector2(plan.castle.place.origin.x, plan.castle.place.origin.z)))
	var extent: Rect2 = data["extent"]
	_check("o mapa grande mostra a cidade e a vila", extent.encloses(data["bounds"]) and extent.encloses(plan.area))
	var in_path := plan.path.sample_baked(plan.castle.offset - 30.0)
	_check("o nome do bairro vale dentro da vila", map.area_id_at(in_path) == with_place[0]["id"]
			and map.area_name_at(in_path) == with_place[0]["name"])

	# Um ponto por casa com jogo: nem as de cenário, nem os jogos da estante do castelo.
	var in_houses: Array[Node] = []
	for portal: Node in get_nodes_in_group("game_portal"):
		if portal.get_parent().get_parent() == village:
			in_houses.append(portal)
	var houses: Array = place["houses"]
	var spots: Array = houses.map(func(house: Dictionary) -> Vector2: return house["pos"])
	var expected := in_houses.map(func(portal: Node) -> Vector2:
			return Vector2(portal.get_parent().position.x, portal.get_parent().position.z))
	spots.sort()
	expected.sort()
	_check("um ponto por casa de jogo (%d), no lugar dela" % houses.size(), spots == expected and not houses.is_empty())
	var lit_spots: Array = houses.filter(func(house: Dictionary) -> bool: return house["lit"]).map(
			func(house: Dictionary) -> Vector2: return house["pos"])
	var ready := in_houses.filter(func(portal: Node) -> bool: return portal.get_state() == portal.State.READY).map(
			func(portal: Node) -> Vector2: return Vector2(portal.get_parent().position.x, portal.get_parent().position.z))
	lit_spots.sort()
	ready.sort()
	_check("cheio só onde o jogo está pronto (%d de %d)" % [ready.size(), houses.size()], lit_spots == ready and not ready.is_empty())
	await _check_lit(map, in_houses[0])

	if small:
		return
	var guide: Node = city.get_node("RouteGuide")
	var walls: Array[String] = []
	var starts: Array[Vector3] = [Vector3(0.0, 0.0, 8.0)]
	for stop: Node3D in get_nodes_in_group("transit_stop"):
		starts.append(stop.get_exit_transform().origin)
	var doors := get_nodes_in_group("game_portal").filter(func(portal: Node) -> bool: return village.is_ancestor_of(portal))
	for i: int in starts.size():
		# Da praça, todas as portas; das estações, uma amostra (uma em cada 5).
		for j: int in range(0 if i == 0 else i % 5, doors.size(), 1 if i == 0 else 5):
			var points: PackedVector3Array = guide.route_points(starts[i], doors[j])
			for hit: String in RouteWalls.hits(root.world_3d, points):
				walls.append("%v -> %s: %s" % [starts[i], doors[j].get_parent().name, hit])
			if not RouteWalls.crosses_gate_once(points, plan, village.GATE_OPENING) or points[-1] != doors[j].global_position:
				walls.append("%v -> %s: fora do portão ou da porta" % [starts[i], doors[j].get_parent().name])
	# O jogo da estante (26.10): o destino é a frente dela, dentro do salão.
	var on_shelf: Array = village.get_castle().get_hall().get_games()
	var spot: Dictionary = village.find_game(on_shelf[0].app_id)
	for from: Vector3 in starts:
		var points: PackedVector3Array = guide.points_to(from, spot["door"])
		for hit: String in RouteWalls.hits(root.world_3d, points):
			walls.append("%v -> estante: %s" % [from, hit])
		if not RouteWalls.crosses_gate_once(points, plan, village.GATE_OPENING) or points[-1] != spot["door"].origin:
			walls.append("%v -> estante: fora do portão ou da estante" % from)
	guide.show_route_to(city.get_node("Player"), spot["door"], Color.WHITE)
	_check("a faixa de luz acende até a estante", guide.has_route() and guide.get_target_position().is_equal_approx(spot["door"].origin))
	guide.clear_route()
	for line: String in walls.slice(0, 12):
		print("   ", line)
	_check("%d saídas, %d portas: nenhuma rota bate em nada (erros: %d)" % [starts.size(), doors.size(), walls.size()],
			walls.is_empty() and doors.size() >= 24)


## Uma porta que instala, no lugar da de uma casa: vazado, vazado baixando e cheio na
## hora em que o jogo fica pronto.
func _check_lit(map: Node, portal: Node) -> void:
	var watch := root.get_node("InstallWatch")
	var here := Vector2(portal.get_parent().position.x, portal.get_parent().position.z)
	var fake: Node3D = load("res://components/game_portal/game_portal.tscn").instantiate()
	fake.app_id = NOT_INSTALLED_ID
	fake.installable = true
	portal.get_parent().add_child(fake)
	fake.global_transform = portal.global_transform
	portal.remove_from_group("game_portal")
	var lit := func() -> Array:
		var marks: Array = map.get_map_data()["areas"].filter(
				func(area: Dictionary) -> bool: return not area["place"].is_empty())[0]["place"]["houses"]
		return marks.filter(func(house: Dictionary) -> bool: return house["pos"].is_equal_approx(here)) \
				.map(func(house: Dictionary) -> bool: return house["lit"])
	_check("fora do disco: ponto vazado", lit.call() == [false])
	# O mesmo jogo, do pedido ao pronto (os estados do InstallWatch, sem esperar por ele).
	var install: RefCounted = watch.get_script().Install.new()
	watch._installs[NOT_INSTALLED_ID] = install
	var hollow := true
	for state: int in [watch.State.REQUESTED, watch.State.QUEUED, watch.State.DOWNLOADING, watch.State.PAUSED]:
		install.state = state
		hollow = hollow and lit.call() == [false]
	_check("pedido, na fila, baixando e pausado: ainda vazado", hollow)
	install.state = watch.State.READY
	_check("o jogo ficou pronto: ponto cheio, sem reabrir o mapa", lit.call() == [true])
	watch._installs.erase(NOT_INSTALLED_ID)
	_check("desinstalado: vazado de novo", lit.call() == [false])
	portal.add_to_group("game_portal")
	fake.free()
	await process_frame


## Fase 15.4, setores: as zonas (quarteirões e vagas) cobrem a cidade inteira
## sem sobra; cada bairro é uma área contígua, com borda e com o pórtico no
## anel mais perto da praça.
func _check_zones(city: Node, map: Node, areas: Array, bounds: Rect2, games: Array) -> void:
	var owner: Dictionary[Vector2i, String] = {}
	var repeated := 0
	var rects_in_zones := true
	for area: Dictionary in areas:
		for rect: Rect2 in area["zones"]:
			# A montanha (15.9) também é zona, mas fica fora da mureta: aqui só a cidade.
			if not bounds.encloses(rect):
				continue
			var cell := _cell_of(rect.get_center())
			if owner.has(cell):
				repeated += 1
			owner[cell] = area["id"]
		for rect: Rect2 in area["rects"]:
			rects_in_zones = rects_in_zones and (area["zones"] as Array).has(rect)
	var ring := 0
	for cell: Vector2i in owner:
		ring = maxi(ring, CityLayout.ring_of(cell))
	var expected_cells := 4 * ring * ring + 4 * ring
	_check("as zonas cobrem os anéis 1..%d sem sobra (%d de %d, repetidas: %d)" % [ring, owner.size(), expected_cells, repeated],
			repeated == 0 and owner.size() == expected_cells and not owner.has(Vector2i.ZERO))
	_check("todo quarteirão é zona do seu bairro", rects_in_zones)
	var half: float = bounds.size.x / 2.0
	_check("o mapa vai até a borda das zonas", is_equal_approx(half, ring * CityLayout.BLOCK_PITCH + CityLayout.BLOCK_SIZE / 2.0 + CityLayout.STREET_WIDTH))

	var contiguous := true
	var with_border := true
	var gate_inside := true
	for area: Dictionary in areas:
		var id: String = area["id"]
		var cells: Array[Vector2i] = []
		for rect: Rect2 in area["zones"]:
			if bounds.encloses(rect):
				cells.append(_cell_of(rect.get_center()))
		contiguous = contiguous and _is_connected(cells)
		with_border = with_border and cells.any(func(c: Vector2i) -> bool: return CityLayout.ring_of(c) == ring)
		# O primeiro quarteirão do bairro no mapa (o do RPG, desde a 26.5, é o largo do portão).
		var gate_ring := CityLayout.ring_of(_cell_of((area["rects"] as Array)[0].get_center()))
		for cell in cells:
			gate_inside = gate_inside and CityLayout.ring_of(cell) >= gate_ring
	_check("cada bairro é uma área contígua", contiguous)
	_check("cada bairro chega à borda da cidade", with_border)
	_check("o pórtico fica no anel do bairro mais perto da praça", gate_inside)

	var wrong := 0
	var places := _places(games)
	for game in games:
		if map.zone_id_at(places.get(game.app_id, Vector3.INF)) != root.get_node("GameCategories").get_category_id(game.app_id):
			wrong += 1
	_check("zone_id_at acerta o lugar de cada jogo (erros: %d)" % wrong, wrong == 0)
	_check("na praça não há zona", map.zone_id_at(Vector3.ZERO).is_empty())


## Fase 19.9: com as horas falsas (o RPG com mais da metade), os níveis vêm do
## LibraryStats, o bairro de nível 3 tem mais território do que sem horas e o
## de nível 0 não ganha nada. "before" = as zonas de cada bairro sem horas.
func _check_growth(city: Node, before: Dictionary) -> void:
	var after: Dictionary = _town_zone_counts()
	var expected: Dictionary = {"rpg": 3, "acao": 2, "aventura": 1, "sobrevivencia": 0}
	var levels_ok := true
	for id: String in expected:
		levels_ok = levels_ok and city.district_level(id) == expected[id]
	_check("os níveis das horas falsas: RPG 3, Ação 2, Aventura 1, Sobrevivência 0", levels_ok)
	# 26.5: o RPG saiu da grade e o lugar dele não cresce com as horas. Quem prova o
	# crescimento agora é a Ação (nível 2).
	_check("a Ação (nível 2) ganhou território (%d → %d zonas)" % [before.get("acao", 0), after.get("acao", 0)],
			int(after.get("acao", 0)) > int(before.get("acao", 0)))
	# As fatias mudam de forma (um bairro pequeno pode ganhar uma célula); juntos,
	# os de nível 0 cedem território aos que subiram.
	var level0_before := 0
	var level0_after := 0
	for id: String in before:
		if city.district_level(id) == 0:
			level0_before += int(before[id])
			level0_after += int(after.get(id, 0))
	_check("os bairros de nível 0, juntos, não cresceram (%d → %d zonas)" % [level0_before, level0_after],
			level0_after <= level0_before)
	var blocks: int = (city._district_cells["acao"] as Array).size()
	_check("a Ação tem vagas além dos quarteirões (%d zonas, %d quarteirões)" % [after.get("acao", 0), blocks],
			int(after.get("acao", 0)) >= blocks + 2)
	_check("o RPG não monta quarteirão nenhum na grade", not city._district_cells.has("rpg"))


## O lugar de cada jogo no mundo, por App ID: a porta (na grade e na vila) ou, sem ela, a
## frente da estante do castelo.
func _places(games: Array) -> Dictionary:
	var result: Dictionary = {}
	for portal: Node in get_nodes_in_group("game_portal"):
		result[portal.app_id] = portal.global_position
	for game in games:
		for village: Node in get_nodes_in_group(&"game_place"):
			var spot: Dictionary = village.find_game(game.app_id)
			if not result.has(game.app_id) and not spot.is_empty():
				result[game.app_id] = spot["arrival"].origin
	for app_id: int in result.keys():
		if not games.any(func(game) -> bool: return game.app_id == app_id):
			result.erase(app_id)  # as portas de quem é para instalar
	return result


## Os amigos na planta (27.10): quem, onde e em que palavras; segue quem anda; o escondido e
## quem saiu não vêm.
func _check_friends(city: Node) -> void:
	print("\n== os amigos na planta ==")
	var map = get_nodes_in_group("world_map")[0]
	var crowd := get_first_node_in_group("friend_crowd")
	var portal: Node3D = get_nodes_in_group("game_portal").filter(
			func(node: Node) -> bool: return node.app_id > 0 and not city.get_node("RouteGuide").village.holds(node.global_position))[0]
	var app := root.get_node("AppConfig")
	var hidden_before = app._config.get_value("steam", "hidden_friends", "")
	app._config.set_value("steam", "hidden_friends", Pins.id(4))
	await Pins.set_friends(self, [Pins.friend(1), Pins.friend(2), Pins.friend(3, portal.app_id), Pins.friend(4)], [2])
	var by_id := func() -> Dictionary:
		var found := {}
		for entry: Dictionary in map.get_map_data()["friends"]:
			found[entry["id"]] = entry
		return found
	var now: Dictionary = by_id.call()
	_check("três na planta: o escondido não vem", now.size() == 3 and not now.has(Pins.id(4)))
	_check("o lugar de cada um: \"%s\", \"%s\", \"%s\"" % [now[Pins.id(1)]["where"], now[Pins.id(2)]["where"], now[Pins.id(3)]["where"]],
			now[Pins.id(1)]["where"] == "na praça" and now[Pins.id(2)]["where"] == "na vila"
			and now[Pins.id(3)]["where"] == "na porta de %s" % portal.get_game_name())
	_check("no largo antes do portão também é \"na vila\"",
			map._where_name(Vector3(0.0, 0.0, VillagePlan.PATH_START_Z - 2.0)) == "na vila")
	_check("só quem está na porta leva a porta", now[Pins.id(1)]["door"].is_empty() and now[Pins.id(2)]["door"].is_empty()
			and now[Pins.id(3)]["door"]["door"].origin.is_equal_approx(portal.global_position))
	var exact := true
	for id: String in now:
		var spot: Vector3 = crowd.where_is(id)
		exact = exact and now[id]["spot"].is_equal_approx(spot) and now[id]["pos"].is_equal_approx(Vector2(spot.x, spot.z))
	_check("o ponto é onde o corpo está", exact)
	var from: Vector2 = now[Pins.id(1)]["pos"]
	var walked: bool = await Pins.until_he_moves(self, Pins.id(1))
	var after: Vector2 = by_id.call()[Pins.id(1)]["pos"]
	_check("e segue quem anda (%.1f m)" % from.distance_to(after), walked and from.distance_to(after) > 1.0)
	await Pins.set_friends(self, [Pins.friend(1)])
	_check("quem saiu não fica na planta", by_id.call().keys() == [Pins.id(1)])
	await Pins.set_friends(self, [])
	app._config.set_value("steam", "hidden_friends", hidden_before)


## Quantas zonas (dentro da mureta) cada bairro tem no mapa de agora.
func _town_zone_counts() -> Dictionary:
	var map = get_nodes_in_group("world_map")[0]
	var data: Dictionary = map.get_map_data()
	var bounds: Rect2 = data["bounds"]
	var counts: Dictionary = {}
	for area: Dictionary in data["areas"]:
		counts[area["id"]] = (area["zones"] as Array).filter(func(r: Rect2) -> bool: return bounds.encloses(r)).size()
	return counts


## Todas as células ligadas por lado ou canto (8 vizinhos)?
func _is_connected(cells: Array[Vector2i]) -> bool:
	if cells.is_empty():
		return false
	var seen: Dictionary[Vector2i, bool] = {cells[0]: true}
	var queue: Array[Vector2i] = [cells[0]]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var next := cell + Vector2i(dx, dz)
				if cells.has(next) and not seen.has(next):
					seen[next] = true
					queue.append(next)
	return seen.size() == cells.size()


static func _cell_of(point: Vector2) -> Vector2i:
	return Vector2i(roundi(point.x / CityLayout.BLOCK_PITCH), roundi(point.y / CityLayout.BLOCK_PITCH))


func _new_city() -> Node:
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	for i in 5:
		await process_frame
	return city


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
