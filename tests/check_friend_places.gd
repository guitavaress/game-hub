extends SceneTree
## Teste das paradas e dos bancos por onde os amigos passeiam (Fase 27.4): o contrato FriendPlace
## e a vila montada sozinha. A cidade inteira, com a praça, é do check_friend_places_city.
##
## Cobre:
##   - só a conta, num lugar de brinquedo: rota de qualquer ponto, pelo lado mais curto da roda,
##     o ponto a 15 m da porta, e o que não tem caminho;
##   - a vila, nas três qualidades: seis bancos de dois lugares, as vistas, as
##     duplas e 24 ou mais em pé; nenhum em porta, poste, caixote, carroça ou caminho da equipe
##     da luz, conferido pela COLISÃO da vila montada;
##   - a pé entre as paradas, o portão, as portas e a estante, ida e volta na mão direita, sem
##     atravessar nada nem ninguém;
##   - a mesma entrada dá as mesmas paradas: com 1, 8 ou 200 jogos, com casa acesa ou apagada,
##     e em toda qualidade;
##   - os bancos se veem, têm colisão e altura de gente, e ficam na luz.
##
## Um caso só (ou alguns): ... -s res://tests/check_friend_places.gd -- contas vila

const PLACE_ID: String = "rpg"
const FIRST_ID: int = 9500000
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
	for part: Array in [["contas", _check_maths], ["vila", _check_villages], ["jogos", _check_games]]:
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


func _build(level: String) -> Node3D:
	var village: Node3D = load("res://worlds/city/village/village.gd").new()
	root.add_child(village)
	var profile := Profiles.district(PLACE_ID)
	village.setup(profile.place, PLACE_ID, profile.biome, level)
	while village.build_next():
		pass
	return village


# --- A conta --------------------------------------------------------------------

## Uma rua reta de 60 m para o norte, com um muro ao lado dela.
func _toy_street() -> FriendPlace:
	var place := FriendPlace.new()
	place.path = Curve3D.new()
	for z: float in [0.0, -30.0, -60.0]:
		place.path.add_point(Vector3(0.0, 0.0, z))
	place.reach = Vector2(0.0, 60.0)
	place.areas = [Rect2(-20.0, -60.0, 40.0, 60.0)]
	place.blocks = [[Transform3D(Basis.IDENTITY, Vector3(4.5, 0.0, -20.0)).affine_inverse(), Vector2(0.3, 0.3)]]
	return place


func _check_maths() -> void:
	print("\n== só a conta ==")
	var street := _toy_street()
	var straight := street.route(Vector3(0.0, 0.0, -5.0), Vector3(0.0, 0.0, -45.0))
	_check("numa rua reta, 40 m são 40 m (%.2f)" % straight.length, absf(straight.length - 40.0) < 0.1)
	_check("quem vai para o norte anda a leste do meio", is_equal_approx(straight.at(20.0).origin.x, FriendPlace.LANE))
	_check("e olha para onde vai", straight.at(20.0).basis.z.is_equal_approx(Vector3.FORWARD))
	_check("quem quer desviar mais do que cabe para na beira", absf(straight.at(20.0, 9.0).origin.x) <= street.half_width - FriendPlace.BODY + 0.01)
	var around := street.route(Vector3(8.0, 0.0, -20.0), Vector3(0.0, 0.0, -50.0))
	_check("de trás de um muro, dá a volta nele", around != null and Array(around.points).all(func(p: Vector3) -> bool:
			return FriendPlace._gap(street.blocks[0], p) > FriendPlace.BODY))
	_check("fora do lugar não há rota", street.route(Vector3(50.0, 0.0, 0.0), Vector3.ZERO) == null)
	street.blocks.append([Transform3D(Basis.IDENTITY, Vector3(-6.0, 0.0, -30.0)).affine_inverse(), Vector2(0.5, 40.0)])
	_check("nem de trás de uma parede inteira", street.route(Vector3(-9.0, 0.0, -30.0), Vector3.ZERO) == null)
	var alone := _toy_street()
	var past := alone.route(Vector3(4.0, 0.0, -40.0), Vector3(0.0, 0.0, -10.0))
	alone.stops.append(FriendPlace.Stop.create(FriendPlace.Kind.STAND, Transform3D(Basis.IDENTITY, Vector3(3.0, 0.0, -40.0)), [Transform3D.IDENTITY]))
	var around_one := alone.route(Vector3(4.0, 0.0, -40.0), Vector3(0.0, 0.0, -10.0))
	var nearest := func(way: FriendPlace.Route) -> float:
		return Array(way.points).map(func(p: Vector3) -> float: return p.distance_to(Vector3(3.0, 0.0, -40.0))).min()
	_check("há alguém parado no meio da saída: passa ao lado dele (%.2f m, e não %.2f)" % [nearest.call(around_one), nearest.call(past)],
			nearest.call(past) < 0.3 and nearest.call(around_one) > FriendPlace.BODY * 2.0)
	var here := alone.route(Vector3(0.0, 0.0, -9.0), Vector3(0.0, 0.0, -9.0))
	_check("de um ponto a ele mesmo, fica nele", here.length == 0.0 and here.at(1.0).origin.is_equal_approx(Vector3(0.0, 0.0, -9.0)))
	for door: Vector3 in [Vector3(4.0, 0.0, -40.0), Vector3(4.0, 0.0, -6.0)]:
		var spot := street.spot_before(door, 15.0)
		var way := street.route(spot.origin, door)
		_check("surge a 15 m da porta em z=%d (%.1f), virado para ela" % [door.z, way.length], absf(way.length - 15.0) < 0.8
				and spot.basis.z.dot(way.at(1.0).basis.z) > 0.7)
	# O limite do lugar pode ser menor que o número de pontos das paradas.
	var capped := _toy_street()
	for z: float in [-10.0, -20.0, -30.0]:
		capped.stops.append(FriendPlace.Stop.create(FriendPlace.Kind.STAND, Transform3D(Basis.IDENTITY, Vector3(3.0, 0.0, z)), [Transform3D.IDENTITY]))
	_check("sem limit, capacity conta todas as paradas", capped.capacity() == 3)
	capped.limit = 2
	_check("com limit, capacity respeita o limite", capped.capacity() == 2)

	var plan := CenterPlan.create(Profiles.world())
	var open_map: Dictionary[String, bool] = {}
	for exit: CenterPlan.Exit in plan.exits:
		open_map[exit.tip.id] = true
	var center := CenterStops.publish(plan, func(tip_id: String) -> bool: return open_map.get(tip_id, false),
			func(app_id: int) -> String: return plan.exits[app_id % plan.exits.size()].tip.categories[0])
	var bench_spots := 0
	var fountain_spots := 0
	var pair_spots := 0
	var good_seats := true
	var good_pairs := true
	for stop: FriendPlace.Stop in center.stops:
		if stop.kind == FriendPlace.Kind.BENCH:
			good_seats = good_seats and is_equal_approx(stop.seat, CenterStops.SEAT_HEIGHT)
			if stop.spots.size() == 2:
				bench_spots += 2
				# Banco olha para a fonte.
				good_seats = good_seats and stop.place.basis.z.dot(-Vector3(stop.place.origin.x, 0.0, stop.place.origin.z).normalized()) > 0.9
			elif stop.spots.size() == 1:
				fountain_spots += 1
				# Beira da fonte: de costas para a água.
				good_seats = good_seats and stop.place.basis.z.dot(Vector3(stop.place.origin.x, 0.0, stop.place.origin.z).normalized()) > 0.99
		elif stop.kind == FriendPlace.Kind.PAIR:
			pair_spots += stop.spots.size()
			var apart := stop.spots[0].origin.distance_to(stop.spots[1].origin)
			var facing := stop.spots[0].basis.z.dot((stop.spots[1].origin - stop.spots[0].origin).normalized())
			good_pairs = good_pairs and stop.seat == 0.0 and absf(apart - CenterStops.PAIR_GAP) < 0.01 and facing > 0.99
	var village_seat: float = load("res://worlds/city/village/village_stops.gd").BENCH_SEAT
	_check("no centro: 10 assentos em 5 bancos, 4 na beira da fonte e 2 cantos de dupla, para 12 amigos",
			center.capacity() == 12 and bench_spots == 10 and fountain_spots == 4 and pair_spots == 4
			and good_seats and good_pairs and is_equal_approx(CenterStops.SEAT_HEIGHT, village_seat))
	var entries: Array[Vector3] = []
	for stop: FriendPlace.Stop in center.stops:
		for entry: Vector3 in stop.entries:
			entries.append(entry)
	var longest := 0.0
	var missing_routes := 0
	for a: Vector3 in entries:
		for b: Vector3 in entries:
			if a != b:
				var route := center.route(a, b)
				if route == null:
					missing_routes += 1
				else:
					longest = maxf(longest, route.length)
	_check("há rota entre todas as paradas, pelo lado mais curto (a maior, %.1f m)" % longest,
			missing_routes == 0 and longest < PI * CenterStops.WALK_RADIUS + 18.0)
	var exits_ok := true
	for i: int in plan.exits.size():
		var exit_at := center.exit_for(i + 1)
		var tip := plan.exits[(i + 1) % plan.exits.size()].tip
		var expected := CenterStops.exit_spot(plan, tip.id)
		exits_ok = exits_ok and exit_at.distance_to(expected) < 0.01 and center.route(entries[0], exit_at) != null
		open_map[tip.id] = false
		exits_ok = exits_ok and center.exit_for(i + 1) == Vector3.INF
		open_map[tip.id] = true
	_check("exit_for aponta para o arco certo quando aberto e INF quando fechado", exits_ok and center.exit_for(0) == Vector3.INF)
	_check("a mesma entrada, as mesmas paradas", Probe.print_of(center) == Probe.print_of(CenterStops.publish(plan)))


# --- A vila montada -----------------------------------------------------------------

func _check_villages() -> void:
	fake.install(root, 60, false)
	var prints: Array[String] = []
	for level: String in ["alta", "media", "leve"]:
		print("\n== a vila, na %s ==" % level)
		var village := _build(level)
		await physics_frame
		await physics_frame
		_check_stops(village, level)
		_check_ways(village, level == "alta")
		prints.append(Probe.print_of(village.get_friend_place()))
		village.free()
		await process_frame
	_check("as mesmas paradas em toda qualidade", prints.all(func(text: String) -> bool: return text == prints[0]))


func _check_stops(village: Node3D, level: String) -> void:
	var place: FriendPlace = village.get_friend_place()
	var plan: VillagePlan = village.get_plan()
	var spots := PackedInt32Array([0, 0, 0, 0])
	for stop: FriendPlace.Stop in place.stops:
		spots[stop.kind] += stop.spots.size()
	_check("12 lugares em 6 bancos, vistas, duplas e 24 ou mais em pé %s" % [spots],
			spots[0] == 12 and spots[1] >= 3 and spots[2] >= 6 and spots[3] >= 24)
	_check("quem traz gente para cá é o bairro", place.categories == [PLACE_ID])
	_report("toda parada está livre, com caminho até ela", Probe.bad_stops(root.world_3d, place))
	var wrong: Array[String] = []
	for i: int in place.stops.size():
		var stop := place.stops[i]
		for spot: Transform3D in stop.spots:
			for house: Node3D in village._houses:
				var local: Vector3 = (house.transform * Transform3D(Basis.IDENTITY, house.portal_position())).affine_inverse() * spot.origin
				if absf(local.x) < 1.6 and local.z > -1.0 and local.z < 4.0:
					wrong.append("%s na porta de %s" % [Probe.label(place, i), house.name])
			for lamp: Vector3 in village._lamp_spots:
				if spot.origin.distance_to(lamp) < 0.7:
					wrong.append("%s no poste" % Probe.label(place, i))
			for site: RefCounted in village._crew._sites:
				for step: Vector3 in site.path.get_baked_points():
					if Vector2(step.x - spot.origin.x, step.z - spot.origin.z).length() < 0.75:
						wrong.append("%s no caminho da equipe" % Probe.label(place, i))
						break
		if absf(plan.path.get_closest_offset(stop.place.origin) - plan.gate.offset) < 4.0:
			wrong.append("%s no portão" % Probe.label(place, i))
	_report("nenhuma na porta, no poste, no portão nem no caminho da equipe da luz", wrong)
	wrong.clear()
	for i: int in place.stops.size():
		var stop := place.stops[i]
		# No castelo, quem está em pé olha o fogo.
		if stop.kind != FriendPlace.Kind.STAND or plan.path.get_closest_offset(stop.place.origin) > plan.castle.offset - 8.0:
			continue
		var eyes := stop.place.origin + Vector3.UP * 1.3
		if not root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, eyes + stop.place.basis.z * 2.0, 1)).is_empty():
			wrong.append("%s de cara para uma parede" % Probe.label(place, i))
	_report("quem fica em pé na rua tem 2 m livres na frente dos olhos", wrong)
	_check_benches(village, place, level)


func _check_benches(village: Node3D, place: FriendPlace, level: String) -> void:
	var wrong: Array[String] = []
	var along: Array[float] = []
	var here: Array[Vector2i] = []
	var plan: VillagePlan = village.get_plan()
	for i: int in place.stops.size():
		var stop := place.stops[i]
		if stop.kind != FriendPlace.Kind.BENCH:
			continue
		var name := Probe.label(place, i)
		along.append(plan.path.get_closest_offset(stop.place.origin))
		if Probe.solid_at(root.world_3d, stop.place.origin, 0.1) == "":
			wrong.append(name + " sem colisão")
		if _shapes_in(stop.place) != 2:
			wrong.append("%s: %d formas sólidas no lugar dele, e não só o assento e o encosto" % [name, _shapes_in(stop.place)])
		if stop.seat < 0.4 or stop.seat > 0.5:
			wrong.append(name + " fora da altura de gente")
		if stop.place.basis.z.dot((plan.path.get_closest_point(stop.place.origin) - stop.place.origin).normalized()) < 0.95:
			wrong.append(name + " não olha o caminho")
		if village._lamp_spots.map(func(lamp: Vector3) -> float: return lamp.distance_to(stop.place.origin)).min() > 5.0:
			wrong.append(name + " no escuro")
		here.append(Vector2i((stop.place.origin / VillageKit.CELL).floor().x, (stop.place.origin / VillageKit.CELL).floor().z))
	var drawn := _drawn_benches(village)
	here.sort()
	drawn.sort()
	if drawn != here:
		wrong.append("modelos nas áreas %s, e não em %s" % [drawn, here])
	_report("os bancos se veem, seguram o corpo e olham o caminho, na luz (%s)" % level, wrong)
	along.sort()
	var gaps: Array[float] = []
	for i: int in along.size() - 1:
		gaps.append(along[i + 1] - along[i])
	_check("espalhados pela rua (de %.0f a %.0f m entre um e outro)" % [gaps.min(), gaps.max()], gaps.min() > 8.0 and gaps.max() < 60.0)


## Quantas formas sólidas há no espaço de um banco.
func _shapes_in(bench: Transform3D) -> int:
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 0.6, 0.3)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = 1
	query.transform = bench * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.4, 0.0))
	return root.world_3d.direct_space_state.intersect_shape(query, 8).size()


## A área do lote de cada modelo de banco da vila. (Sem janela, a Godot não guarda a posição de
## cada cópia: o lugar exato é das fotos.)
func _drawn_benches(village: Node3D) -> Array[Vector2i]:
	var size := TrailModels.mesh("benches", "bench_long").get_aabb().size
	var cells: Array[Vector2i] = []
	for node: MultiMeshInstance3D in village.find_children("*", "MultiMeshInstance3D", true, false):
		if node.multimesh == null or not node.multimesh.mesh.get_aabb().size.is_equal_approx(size):
			continue
		for i: int in node.multimesh.instance_count:
			cells.append(Vector2i((node.position / VillageKit.CELL).floor().x, (node.position / VillageKit.CELL).floor().z))
	return cells


## Entre as paradas, e delas ao portão, às portas (também as dos fundos) e à estante do castelo.
func _check_ways(village: Node3D, is_whole: bool) -> void:
	var place: FriendPlace = village.get_friend_place()
	var plan: VillagePlan = village.get_plan()
	var hops: Array[int] = [5]
	if is_whole:
		hops = [1, 9, 27]
	_report("a pé entre as paradas, ida e volta", Probe.bad_walks(root.world_3d, place, hops))
	var wrong: Array[String] = []
	var gate := plan.path.sample_baked(plan.gate.offset - 20.0) + Vector3.UP * place.ground
	var ends: Array[Array] = []
	for house: Node3D in village._houses:
		var door: Transform3D = house.transform * Transform3D(Basis.IDENTITY, house.portal_position())
		for side: float in [2.0, -2.0]:
			ends.append(["%s, amigo em x=%d" % [house.name, side], door * Vector3(side, 0.0, 1.5)])
	var hall: Node3D = village.get_castle().get_hall()
	for z: float in [3.0, -3.0]:
		var shelf := hall.global_transform * Vector3(hall.WALL_X - 0.95, 0.0, z)
		ends.append(["estante, z=%d" % z, Vector3(shelf.x, hall.FLOOR_TOP, shelf.z)])
	for i: int in ends.size():
		wrong.append_array(Probe.bad_walk(root.world_3d, place, gate, ends[i][1], "largo → " + ends[i][0]))
		var stop := place.stops[(i * 5) % place.stops.size()]
		wrong.append_array(Probe.bad_walk(root.world_3d, place, stop.entries[0], ends[i][1], "%s → %s" % [Probe.label(place, (i * 5) % place.stops.size()), ends[i][0]]))
		var surge := place.spot_before(ends[i][1], 15.0)
		var way := place.route(surge.origin, ends[i][1])
		if way == null or absf(way.length - 15.0) > 1.0 or Probe.solid_at(root.world_3d, surge.origin) != "":
			wrong.append("%s: surge a %.1f m" % [ends[i][0], way.length if way != null else -1.0])
	_report("do largo e das paradas até as %d portas e a estante, e quem surge a 15 m delas" % ends.size(), wrong)


# --- A biblioteca muda, as paradas não ----------------------------------------------------

func _check_games() -> void:
	print("\n== 1, 8 e 200 jogos ==")
	var prints: Array[String] = []
	for count: int in [1, 8, 200]:
		_games(count)
		var village := _build("alta")
		var place: FriendPlace = village.get_friend_place()
		prints.append(Probe.print_of(place))
		await physics_frame
		await physics_frame
		_report("%d jogo(s): toda parada livre" % count, Probe.bad_stops(root.world_3d, place))
		if count == 200:
			var app_id: int = village._houses[5].game.app_id
			for state: String in ["DOWNLOADING", "NONE"]:
				fake.set_state(root, app_id, root.get_node("InstallWatch").State[state])
				await process_frame
				_check("a casa mudou para %s: o mesmo lugar" % state, village.get_friend_place() == place
						and Probe.print_of(place) == prints[-1])
		village.free()
		await process_frame
	_check("as mesmas paradas com qualquer biblioteca", prints[0] == prints[1] and prints[1] == prints[2])


func _games(count: int) -> void:
	var games: Array[SteamGame] = []
	var minutes := {}
	var store := root.get_node("StoreInfo")
	for i: int in count:
		var game := SteamGame.new()
		game.app_id = FIRST_ID + i
		game.name = "Jogo Falso %03d" % (i + 1)
		games.append(game)
		minutes[game.app_id] = 100 * (i + 1)
		store._cache[str(game.app_id)] = {"fetched": int(Time.get_unix_time_from_system()), "hero": "", "header": "",
				"tags": [Profiles.district(PLACE_ID).tags[0]], "capsule": "", "capsule_2x": ""}
	var library := root.get_node("SteamLibrary")
	library._games = games.slice(0, 5)
	library._games_by_id.clear()
	for game: SteamGame in library._games:
		library._games_by_id[game.app_id] = game
	library._games_loaded = true
	root.get_node("GameArt").allow_downloads = false
	fake.set_playtimes(root, minutes)
	fake.set_account(root, games)
