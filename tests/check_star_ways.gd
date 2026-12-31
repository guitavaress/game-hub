extends SceneTree
## Teste da 28.4: os caminhos da estrela (CenterWays) e a faixa de luz por eles, com 0, 10 e
## 200 jogos inventados:
##   - a rede é uma só, e nenhuma rua de quarteirão entra no jardim do centro;
##   - o primeiro jogo de um bairro não tira nenhuma rua dos outros;
##   - de cada ponta, da torre e do metrô, a rota chega a cada porta das outras pontas, passa
##     pelo centro (só não passa quando as duas pontas têm uma rua em comum) e não atravessa
##     nada: a planta diz o que o centro tem ou vai ter de pé, e a física, o que já está;
##   - dentro do centro, ninguém anda mais de 1,4 vez a reta;
##   - quem começa no campo entra na rede sem atravessar casa;
##   - um corpo de verdade segue a faixa até uma porta de cada ponta;
##   - a volta do jogo é na mesma porta, de costas para ela;
##   - com o destino em casa, a faixa chega à torre e à cabana;
##   - a faixa acesa não se refaz a cada quadro, e fica de pé quando a montanha se refaz;
##   - o mapa e a bússola mostram a estrela.

const RouteWalls: GDScript = preload("res://tests/route_walls.gd")
const COUNTS: Array[int] = [0, 10, 200]
## O corpo que passa por uma peça da planta (m).
const BODY: float = 0.3
const DETOUR: float = 1.4
const STEP: float = 0.1
## Pontos do campo de onde se pede uma rota, com cada biblioteca.
const FIELD_STARTS: int = 300
## Bibliotecas sorteadas em que só as contas das ruas se conferem.
const PLANS: int = 30

var failures: int = 0
var _city: Node3D
var _guide: Node3D
var _streets: CenterWays
var _plan: FieldPlan
var _center: CenterPlan


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	for count: int in COUNTS:
		print("\n== %d jogos ==" % count)
		load("res://tests/fake_library.gd").install(root, count, false, true)
		if count == 0:
			load("res://tests/fake_library.gd").set_account(root, [] as Array[SteamGame])
		_city = load("res://worlds/city/city.tscn").instantiate()
		_city.play_intro = false
		root.add_child(_city)
		while not _city.is_city_ready():
			await process_frame
		for i: int in 5:
			await physics_frame
		_guide = _city.get_node("RouteGuide")
		_streets = _guide.streets
		_plan = _city.get_node("Field").get_plan()
		_center = _plan.center
		_check_net()
		_check_garden(count)
		_check_center()
		_check_routes(count)
		if count > 0:
			_check_field_starts()
		_check_walks()
		await _check_home(count)
		await _check_map(count)
		if count > 0:
			await _check_returns()
			await _check_lit_route()
		_city.queue_free()
		await process_frame
		await process_frame
	print("\n== pontas vazias e muros baixos (28.4 achados 1 e 4) ==")
	await _check_closed_tips()
	print("\n== só as contas ==")
	_check_plans()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


# --- A rede --------------------------------------------------------------------

func _check_net() -> void:
	var net: AStar2D = _streets._net
	var ids := net.get_point_ids()
	var apart := 0
	for id: int in ids:
		apart += int(net.get_id_path(ids[-1], id).is_empty())
	_check("a rede é uma só (%d pontos, %d trechos, %d soltos)" % [ids.size(), _streets._edges.size(), apart], apart == 0 and ids.size() > 30)


## O asfalto dos quarteirões acaba no portão, e o muro do jardim fica fora dele.
func _check_garden(count: int) -> void:
	var inside := 0
	for part: Vector2i in _plan.streets:
		if maxi(absi(part.x), absi(part.y)) <= 1:
			continue  # a rua da praça de hoje
		for shape: PackedVector2Array in _plan.streets[part]:
			for i: int in shape.size():
				var nearest := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, shape[i], shape[(i + 1) % shape.size()])
				inside += int(nearest.length() < CenterPlan.GATE_RADIUS - 0.05)
	_check("nenhuma rua de quarteirão entra a menos de 62 m da fonte (%d)" % inside, inside == 0)
	var lines_inside := 0
	for line: PackedVector2Array in _plan.street_lines():
		for i: int in line.size() - 1:
			lines_inside += int(Geometry2D.get_closest_point_to_segment(Vector2.ZERO, line[i], line[i + 1]).length() < CenterPlan.GATE_RADIUS)
	_check("nem o caminho pelo meio dela (%d)" % lines_inside, lines_inside == 0)
	var no_floor := 0
	var spots := 0
	for part: Vector2i in _plan.streets:
		for shape: PackedVector2Array in _plan.streets[part]:
			var corners := Geometry2D.triangulate_polygon(shape)
			for i: int in range(0, corners.size(), 3):
				var middle := (shape[corners[i]] + shape[corners[i + 1]] + shape[corners[i + 2]]) / 3.0
				spots += 1
				no_floor += int(not _under(Vector3(middle.x, 0.0, middle.y)).any(
						func(hit: Dictionary) -> bool: return hit["collider"].name == &"Streets"))
	_check("o asfalto inteiro tem chão de rua embaixo, também o cortado (%d de %d sem)" % [no_floor, spots],
			no_floor == 0 and (spots > 10 or count == 0))
	var crossed: Array[String] = []
	for exit: CenterPlan.Exit in _center.exits:
		for wall: CenterPlan.Piece in exit.walls:
			for share: float in range(0, 41).map(func(i: int) -> float: return i / 40.0):
				var spot := wall.place * Vector3(0.0, 0.0, lerpf(wall.rects[0].position.y, wall.rects[0].end.y, share))
				for hit: Dictionary in _under(spot):
					# A rua da praça ao portão passa entre os muros; só a dos quarteirões conta.
					if hit["collider"].name == &"Streets" and _on_block_street(_flat(spot)):
						crossed.append("%s em %s" % [exit.tip.id, spot.round()])
	_check("o muro do jardim não cruza rua nenhuma %s" % [crossed.slice(0, 4)], crossed.is_empty())


## Muitas bibliotecas, só nas contas: a rede é sempre uma só, e o primeiro jogo de um bairro
## não tira nenhuma rua que já existia nem estica o caminho até as portas dos outros.
func _check_plans() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2831
	var ids: Array[String] = []
	for profile: DistrictProfile in Profiles.districts():
		if profile.place == null:
			ids.append(profile.id)
	var apart := 0
	var cases := 0
	var links := 0
	var over := 0
	var lost: Array[String] = []
	var longer: Array[String] = []
	for turn: int in PLANS:
		var needed: Dictionary[String, int] = {}
		for id: String in ids:
			if rng.randf() < 0.6:
				needed[id] = rng.randi_range(1, [1, 3, 8][turn % 3])
		var before := _plan_of(needed)
		var ways := CenterWays.create(_center, before)
		var points := ways._net.get_point_ids()
		for id: int in points:
			apart += int(ways._net.get_id_path(points[-1], id).is_empty())
		for road: FieldPlan.Road in before.roads:
			if road.to.length() > CenterPlan.GATE_RADIUS + 0.1:
				links += 1
				for i: int in 21:
					over += int(before.block_gap(road.from.lerp(road.to, i / 20.0)) < FieldPlan.ROAD_HALF)
		var doors: Array[Transform3D] = []
		for cell: Vector2i in before.blocks:
			if cell != Vector2i.ZERO:
				doors.append(CityLayout.lot_transform(cell, 0))
		for id: String in ids:
			if needed.has(id):
				continue
			cases += 1
			var more := needed.duplicate()
			more[id] = 1
			var after := _plan_of(more)
			for part: Vector2i in before.streets:
				if after.streets.get(part) != before.streets[part]:
					lost.append("%s: %s" % [id, part])
			for road: FieldPlan.Road in before.roads:
				if not after.roads.any(func(other: FieldPlan.Road) -> bool: return other.from == road.from and other.to == road.to):
					lost.append("%s: %s -> %s" % [id, road.from.round(), road.to.round()])
			var after_ways := CenterWays.create(_center, after)
			var metro := _center.metro.place.origin
			for door: Transform3D in doors:
				if after_ways.walk(metro, door) > ways.walk(metro, door) + 1.0:
					longer.append("%s: %s" % [id, door.origin.round()])
	_check("em %d bibliotecas, a rede é uma só (%d soltos, %d ligações)" % [PLANS, apart, links], apart == 0 and links > PLANS)
	_check("nenhuma ligação passa por cima de quarteirão (%d)" % over, over == 0)
	_check("o primeiro jogo de um bairro não tira rua dos outros (%d casos) %s" % [cases, lost.slice(0, 4)], lost.is_empty() and cases > PLANS)
	_check("nem estica o caminho até as portas deles %s" % [longer.slice(0, 4)], longer.is_empty())


## A planta das ruas desta biblioteca, como a cidade a monta (sem os lugares próprios).
func _plan_of(needed: Dictionary[String, int]) -> FieldPlan:
	var sectors := SectorLayout.of_world(needed)
	var tips: Array[Array] = []
	for exit: CenterPlan.Exit in _center.exits:
		tips.append(exit.tip.categories.filter(func(id: String) -> bool: return sectors.has(id)).map(
				func(id: String) -> Array: return sectors[id].blocks))
	return FieldPlan.create(_center, tips)


func _on_block_street(p: Vector2) -> bool:
	return maxf(absf(p.x), absf(p.y)) > FieldPlan.SQUARE_HALF and _plan.roads.all(
			func(road: FieldPlan.Road) -> bool: return road.distance_to(p) > FieldPlan.ROAD_HALF)


# --- As rotas ------------------------------------------------------------------

## Só o centro, pela planta: de portão a portão, da torre e do metrô a cada portão aberto.
func _check_center() -> void:
	var open_exits := _center.exits.filter(func(exit: CenterPlan.Exit) -> bool: return _streets.is_exit_open(exit.tip.id))
	if open_exits.is_empty():
		return
	var gates: Array[Transform3D] = []
	for exit: CenterPlan.Exit in open_exits:
		gates.append(exit.gate)
	var tower := _center.tower.place * Vector3(0.0, 0.0, CenterPlan.TOWER_SIZE / 2.0 + 0.5)
	var metro := _center.metro.place * Vector3(0.0, 0.0, 3.2)
	var worst := 0.0
	var bad: Array[String] = []
	for i: int in gates.size():
		for from: Vector3 in [tower, metro] + gates.map(func(gate: Transform3D) -> Vector3: return gate.origin):
			if from.is_equal_approx(gates[i].origin):
				continue
			var points := _streets.between(from, gates[i])
			var is_tip := from != tower and from != metro
			if is_tip and _nearest_to_fountain(points) > CenterPlan.ARCH_RADIUS:
				continue  # pela rua que as duas pontas têm em comum: o _check_routes confere
			# De ponta a ponta, a reta que se compara é a de arco a arco: fora dele, a rua curta
			# é o único caminho.
			var ratio: float = _length_inside(points) / _span_inside(points) if is_tip \
					else RouteWalls.length(points) / from.distance_to(gates[i].origin)
			worst = maxf(worst, ratio)
			for piece: String in _pieces_on(points):
				bad.append("%s -> %s: %s" % [from.round(), open_exits[i].tip.id, piece])
	_check("pelo centro, no máximo %.2f vez a reta" % worst, worst <= DETOUR and worst > 1.0)
	_check("e nada da planta do centro no caminho %s" % [bad.slice(0, 5)], bad.is_empty())


## A parte do caminho dentro do círculo dos arcos.
func _length_inside(points: PackedVector3Array) -> float:
	var total := 0.0
	for part: PackedVector2Array in _inside(points):
		total += part[0].distance_to(part[-1]) if part.size() == 2 else _length2(part)
	return total


func _span_inside(points: PackedVector3Array) -> float:
	var parts := _inside(points)
	return maxf(parts[0][0].distance_to(parts[-1][-1]), 0.01)


func _inside(points: PackedVector3Array) -> Array[PackedVector2Array]:
	var circle := PackedVector2Array()
	for i: int in 180:
		circle.append(Heightfield.direction_of(TAU * i / 180.0) * CenterPlan.ARCH_RADIUS)
	var line := PackedVector2Array()
	for point: Vector3 in points:
		line.append(_flat(point))
	return Geometry2D.intersect_polyline_with_polygon(line, circle)


static func _length2(line: PackedVector2Array) -> float:
	var total := 0.0
	for i: int in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	return total


## As peças do CenterPlan em que o caminho encosta.
func _pieces_on(points: PackedVector3Array) -> Array[String]:
	var found: Array[String] = []
	for i: int in points.size() - 1:
		for step: int in ceili(points[i].distance_to(points[i + 1]) / 0.25) + 1:
			var spot := points[i].move_toward(points[i + 1], step * 0.25)
			if _flat(spot).length() > CenterPlan.GATE_RADIUS:
				continue
			var piece := _center.piece_at(spot, BODY)
			if piece != null:
				found.append("%s em %s" % [CenterPlan.Kind.keys()[piece.kind], spot.round()])
				break
	return found


## De uma porta de cada ponta, da praça, da torre e do metrô de hoje, a cada porta das outras.
func _check_routes(count: int) -> void:
	var doors := _doors()
	var starts: Dictionary[String, Vector3] = {"praça": Vector3(0.0, 0.0, 8.0)}
	for stop: Node3D in get_nodes_in_group("transit_stop"):
		if stop.stop_name == "Central":
			starts["metrô"] = stop.get_exit_transform().origin
	_check("a estação Central fica onde a planta do centro diz", starts.has("metrô")
			and starts["metrô"].distance_to(_center.metro.place * Vector3(0.0, 0.0, 3.2)) < 0.1)
	var tower: Node3D = _city.get_home_tower()
	if tower != null:
		starts["torre"] = tower.get_entrance() * Vector3(0.0, 0.0, -1.0)
	for exit: CenterPlan.Exit in _center.exits:
		if _streets.is_exit_open(exit.tip.id):
			starts["portão %s" % exit.tip.id] = exit.gate.origin
	for tip: String in doors:
		starts["ponta " + tip] = (doors[tip][-1] as Node3D).get_return_transform().origin
	var shared := _shared_streets()
	var by_street := 0
	var asked := 0
	var bad: Array[String] = []
	for from: String in starts:
		for tip: String in doors:
			for portal: Node3D in doors[tip]:
				var points: PackedVector3Array = _guide.route_points(starts[from], portal)
				asked += 1
				var where := "%s -> %s" % [from, portal.get_parent().name]
				if points[0].distance_to(starts[from]) > 0.6 or points[-1] != portal.global_position:
					bad.append(where + ": não chega")
				for hit: String in RouteWalls.hits(root.world_3d, points):
					bad.append("%s: %s" % [where, hit])
				# O caminho desenhado, antes do desvio, também respeita o que a 28.5 vai pôr de pé.
				if from != "praça" and from.get_slice(" ", 1) != tip:
					var nearest := _nearest_to_fountain(points)
					var is_shared: bool = shared.has(from.get_slice(" ", 1) + " " + tip)
					by_street += int(nearest > CenterPlan.PLAZA_RADIUS)
					if (nearest > CenterPlan.PLAZA_RADIUS and not is_shared) or nearest < CenterPlan.FOUNTAIN_RADIUS + BODY:
						bad.append("%s: a %.1f m da fonte" % [where, nearest])
	_check("%d rotas de %d lugares a portas de %d pontas: todas chegam e nenhuma bate em nada (%d) %s" % [asked, starts.size(),
			doors.size(), bad.size(), bad.slice(0, 8)], bad.is_empty() and (asked > 100 or count < 100))
	_check("sem passar pelo centro, só entre pontas que têm uma rua em comum (%d rotas, %s)" % [by_street, shared.keys()],
			count > 10 or by_street == 0)
	_check("com jogos, há portas nas cinco pontas (%d)" % doors.size(), doors.size() == 5 or count == 0)


static func _nearest_to_fountain(points: PackedVector3Array) -> float:
	var nearest := INF
	for i: int in points.size() - 1:
		nearest = minf(nearest, Geometry3D.get_closest_point_to_segment(Vector3.ZERO, points[i], points[i + 1]).length())
	return nearest


## Os pares de pontas com quarteirões encostados: "mata galpoes".
func _shared_streets() -> Dictionary[String, bool]:
	var result: Dictionary[String, bool] = {}
	var tip_of: Dictionary[Vector2i, String] = {}
	for category: String in _city._district_cells:
		for cell: Vector2i in _city._district_cells[category]:
			tip_of[cell] = Profiles.world().tip_of(category).id
	for cell: Vector2i in tip_of:
		for x: int in [-1, 0, 1]:
			for z: int in [-1, 0, 1]:
				var other: String = tip_of.get(cell + Vector2i(x, z), tip_of[cell])
				if other != tip_of[cell]:
					result[tip_of[cell] + " " + other] = true
	return result


## As portas dos jogos, por ponta.
func _doors() -> Dictionary[String, Array]:
	var result: Dictionary[String, Array] = {}
	for portal: Node3D in get_nodes_in_group("game_portal"):
		if portal.app_id > 0 and _city.is_ancestor_of(portal):
			var category: String = root.get_node("GameCategories").get_category_id(portal.app_id)
			result.get_or_add(Profiles.world().tip_of(category).id, []).append(portal)
	return result


## Do meio do campo, a rota até um portão aberto entra na rede sem atravessar prédio, muro nem portão.
func _check_field_starts() -> void:
	var open_exits := _center.exits.filter(func(exit: CenterPlan.Exit) -> bool: return _streets.is_exit_open(exit.tip.id))
	if open_exits.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 284
	var through: Array[String] = []
	var blocked: Array[String] = []
	var asked := 0
	while asked < FIELD_STARTS:
		var p := Heightfield.direction_of(rng.randf() * TAU) * rng.randf_range(30.0, 260.0)
		if p.length() > _plan.wall_at(p) - FieldPlan.WOOD_INSIDE or _plan.height_at(p) > 0.5 or _plan.on_mountain(p) \
				or _plan.places.any(func(place: Rect2) -> bool: return place.grow(6.0).has_point(p)) or not _is_free(p):
			continue
		asked += 1
		var gate: Transform3D = open_exits[asked % open_exits.size()].gate
		var points: PackedVector3Array = _guide.points_to(Vector3(p.x, 0.0, p.y), gate)
		for hit: String in RouteWalls.hits(root.world_3d, points):
			(through if hit.contains("Building") or hit.contains("Core") else blocked).append("%s: %s" % [p.round(), hit])
	_check("de %d pontos do campo, nenhuma rota atravessa casa %s" % [asked, through.slice(0, 4)], through.is_empty())
	_check("nem árvore nem poste (%d) %s" % [blocked.size(), blocked.slice(0, 4)], blocked.is_empty())


func _is_free(p: Vector2) -> bool:
	return _guide._free_share(Vector3(p.x, 0.0, p.y), Vector3(p.x + 0.5, 0.0, p.y)) >= 1.0


# --- A pé ----------------------------------------------------------------------

## O corpo do jogador, com a física, atrás da faixa: da praça até uma porta de cada ponta, e
## de lá até a ponta seguinte.
func _check_walks() -> void:
	var walker := CharacterBody3D.new()
	walker.collision_layer = 0
	walker.collision_mask = 1
	walker.add_child(_city.get_node("Player/CollisionShape3D").duplicate())
	root.add_child(walker)
	var doors := _doors()
	var from := Vector3(0.0, 0.1, 8.0)
	var bad: Array[String] = []
	var walked := 0.0
	for tip: String in doors:
		var portal: Node3D = doors[tip][0]
		var points: PackedVector3Array = _guide.route_points(from, portal)
		walker.global_position = from + Vector3.UP * 0.2
		walked += RouteWalls.length(points)
		var problem := _follow(walker, points)
		if not problem.is_empty():
			bad.append("%s: %s" % [tip, problem])
		from = portal.get_return_transform().origin
	_check("a pé pela faixa, %d m até uma porta de cada ponta %s" % [walked, bad], bad.is_empty())
	walker.free()


func _follow(walker: CharacterBody3D, points: PackedVector3Array) -> String:
	var delta := walker.get_physics_process_delta_time()
	for i: int in range(1, points.size()):
		# A porta para o corpo a menos de 1 m dela.
		var close := 1.2 if i == points.size() - 1 else 0.3
		var stuck := 0
		while _flat(walker.global_position).distance_to(_flat(points[i])) > close:
			var before := _flat(walker.global_position)
			var ahead := (_flat(points[i]) - before).normalized()
			walker.velocity = Vector3(ahead.x * STEP, -0.04, ahead.y * STEP) / delta
			walker.move_and_slide()
			if walker.global_position.y < -0.2:
				return "caiu em %s" % walker.global_position.round()
			stuck = stuck + 1 if before.distance_to(_flat(walker.global_position)) < STEP * 0.3 else 0
			if stuck > 5:
				return "parou em %s, a caminho de %s" % [walker.global_position.round(), points[i].round()]
	return ""


# --- A volta do jogo e a casa ----------------------------------------------------

## O jogo que fechou devolve você à porta dele, de costas para ela, em cada ponta.
func _check_returns() -> void:
	var player: Node3D = _city.get_node("Player")
	var doors := _doors()
	var bad: Array[String] = []
	for tip: String in doors:
		var portal: Node3D = doors[tip][-1]
		player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 8.0)))
		root.get_node("GameLauncher").session_ended.emit(portal.app_id, portal, true, "")
		await process_frame
		var local: Vector3 = portal.global_transform.affine_inverse() * player.global_position
		var looks: float = (-player.global_basis.z).dot(portal.global_basis.z)
		if absf(local.x) > 0.3 or local.z < 1.0 or local.z > 4.0 or looks < 0.99:
			bad.append("%s: %s, mira %.2f" % [tip, local.snappedf(0.1), looks])
	_check("a volta do jogo é na mesma porta, com a mira para fora, em %d pontas %s" % [doors.size(), bad], bad.is_empty())
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 8.0)))


## O destino em casa: a torre e, havendo montanha, a cabana.
func _check_home(count: int) -> void:
	var from := _center.exits[2].gate.origin if count > 0 else Vector3(0.0, 0.0, 8.0)
	var bad: Array[String] = []
	var reached: Array[String] = []
	for theme: String in ["", "cabana"]:
		if not theme.is_empty():
			if _city._backdrop_terrain() == null:
				continue
			root.get_node("AppConfig").set_home_theme(theme)
			for i: int in 600:
				if _city.get_home_cabin() != null:
					break
				await process_frame
			for i: int in 5:
				await physics_frame
		var door: Transform3D
		if _city.get_home_cabin() != null:
			door = _city.get_home().get_front_door().global_transform
			reached.append("cabana")
		elif _city.get_home_tower() != null:
			door = _city.get_home_tower().get_entrance().rotated_local(Vector3.UP, PI)
			reached.append("torre")
		var points: PackedVector3Array = _guide.points_to(from, door)
		if points[-1] != door.origin:
			bad.append("não chega")
		if reached[-1] == "torre":
			bad.append_array(RouteWalls.hits(root.world_3d, points))
	root.get_node("AppConfig").set_home_theme("")
	for i: int in 600:
		if _city.get_home_tower() != null:
			break
		await process_frame
	_check("com o destino em casa, a faixa chega: %s %s" % [reached, bad], bad.is_empty() and reached.has("torre"))


# --- A faixa acesa ---------------------------------------------------------------

func _check_lit_route() -> void:
	var player: Node3D = _city.get_node("Player")
	var doors := _doors()
	var portal: Node3D = doors[doors.keys()[-1]][0]
	_guide.show_route(player, portal)
	var marks: Array = _guide._marks.duplicate()
	for i: int in 30:
		await process_frame
	_check("a faixa acesa não se refaz a cada quadro", _guide._marks == marks and marks.size() > 20)
	if _city._backdrop_terrain() == null:
		return
	var config := root.get_node("AppConfig")
	var level: String = config.get_quality()
	var old: Node = _city._backdrop_terrain()
	config.set_quality("leve" if level != "leve" else "alta")
	for i: int in 3000:
		await process_frame
		if _city._backdrop_terrain() != old and not _city._backdrop_rebuilding:
			break
	_check("a montanha se refez com a faixa acesa, e ela continua", _city._backdrop_terrain() != old and _guide.has_route()
			and _guide._marks == marks and _guide.get_target_position().is_equal_approx(portal.global_position))
	var again: PackedVector3Array = _guide.route_points(player.global_position, portal)
	_check("e a rota pedida de novo chega", again[-1] == portal.global_position)
	config.set_quality(level)
	for i: int in 3000:
		await process_frame
		if not _city._backdrop_rebuilding:
			break
	_guide.clear_route()


# --- O mapa e a bússola ------------------------------------------------------------

func _check_map(count: int) -> void:
	var map: Node = get_first_node_in_group("world_map")
	var data: Dictionary = map.get_map_data()
	var named := true
	for i: int in _center.exits.size():
		var exit: CenterPlan.Exit = _center.exits[i]
		named = named and data["tips"][i]["name"] == exit.tip.display_name \
				and data["tips"][i]["gate"].is_equal_approx(_flat(exit.gate.origin)) \
				and (i == 0 or map.area_name_at(exit.gate.origin * 0.7) == exit.tip.display_name)
	_check("o mapa tem as cinco pontas, com o nome e o portão, e o nome vale na rua delas", named and data["tips"].size() == 5)
	var lost := 0
	for tip: Array in _doors().values():
		for portal: Node3D in tip:
			var out := _flat(portal.global_position + portal.global_basis.z * 7.0)
			var on_street: bool = data["streets"].any(func(street: Dictionary) -> bool:
				for i: int in street["line"].size() - 1:
					if Geometry2D.get_closest_point_to_segment(out, street["line"][i], street["line"][i + 1]).distance_to(out) < 0.6:
						return true
				return false)
			var in_village: bool = _guide.village != null and _guide.village.holds(portal.global_position)
			lost += int(not on_street and not in_village)
	_check("toda porta de fora da vila dá para uma rua do mapa (%d)" % lost, lost == 0)
	var edge: PackedVector2Array = data["edge"]
	var extent: Rect2 = data["extent"]
	var outside := 0
	for area: Dictionary in data["areas"]:
		for rect: Rect2 in area["rects"]:
			for corner: Vector2 in [rect.position, rect.end]:
				outside += int(not Geometry2D.is_point_in_polygon(corner, edge) or not extent.has_point(corner))
	_check("a borda dá a volta em todos os quarteirões, e o mapa grande mostra tudo", edge.size() > 100 and outside == 0)

	var player: Node3D = _city.get_node("Player")
	var compass: Control = player.get_hud().get_compass()
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 8.0)))
	await process_frame
	await process_frame
	var right := 0
	for tip: Dictionary in compass.get_tips():
		for exit: CenterPlan.Exit in _center.exits:
			var want: float = compass.bearing_of(exit.gate.origin - player.global_position)
			right += int(exit.tip.display_name == tip["name"] and absf(wrapf(tip["bearing"] - want, -180.0, 180.0)) < 1.0)
	_check("a bússola aponta as cinco pontas (%d)" % right, right == 5)
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 8.0)))


# --- Pontas vazias e muros baixos (revisão da 28.4, achados 1 e 4) -------------

## Biblioteca só com Ação (Galpões), Aventura (Mata) e RPG (Vila): Torres e Sobrados ficam
## fechadas com portão de ferro. Nenhuma rota vinda do campo, de trás dos jardins fechados ou
## ao lado dos muros baixos de 22 m atravessa portão fechado nem muro; abrir/fechar um arco
## com o hub aberto atualiza a rede.
func _check_closed_tips() -> void:
	var fake: GDScript = load("res://tests/fake_library.gd")
	var games: Array[SteamGame] = fake.install(root, 40, false, true)
	var store := root.get_node("StoreInfo")
	var kept: Array[String] = ["rpg", "aventura", "acao"]
	for i: int in games.size():
		store._cache[str(games[i].app_id)]["tags"] = [Profiles.district(kept[i % kept.size()]).tags[0]]
	fake.set_account(root, games)
	_city = load("res://worlds/city/city.tscn").instantiate()
	_city.play_intro = false
	root.add_child(_city)
	while not _city.is_city_ready():
		await process_frame
	for i: int in 5:
		await physics_frame
	_guide = _city.get_node("RouteGuide")
	_streets = _guide.streets
	_plan = _city.get_node("Field").get_plan()
	_center = _plan.center
	var center: Node3D = _city.get_node("Center")

	_check("três arcos abertos (vila, mata, galpoes) e dois fechados (torres, sobrados)",
			center.is_open("vila") and center.is_open("mata") and center.is_open("galpoes")
			and not center.is_open("torres") and not center.is_open("sobrados")
			and _streets.is_exit_open("vila") and _streets.is_exit_open("mata") and _streets.is_exit_open("galpoes")
			and not _streets.is_exit_open("torres") and not _streets.is_exit_open("sobrados"))
	_check_net()

	var doors := _doors()
	var targets: Array[Transform3D] = []
	for tip: String in doors:
		targets.append((doors[tip][0] as Node3D).global_transform)
	targets.append(_city.get_home_tower().get_entrance().rotated_local(Vector3.UP, PI))

	var starts: Array[Vector3] = []
	# Atrás dos portões fechados (jardim e campo) e ao lado dos muros baixos de 22 m.
	for exit: CenterPlan.Exit in _center.exits:
		if not center.is_open(exit.tip.id):
			for away: float in [34.0, 44.0, 56.0, 68.0]:
				for side: float in [-8.0, 0.0, 8.0]:
					starts.append(CenterPlan.facing(exit.tip.heading, away).translated_local(Vector3(side, 0.0, 0.0)).origin)
		elif not exit.walls.is_empty():
			for away: float in [44.0, 50.0, 56.0]:
				for side: float in [-8.0, 8.0]:
					starts.append(CenterPlan.facing(exit.tip.heading, away).translated_local(Vector3(side, 0.0, 0.0)).origin)

	var bad: Array[String] = []
	var tested := 0
	for from: Vector3 in starts:
		if not _is_free(_flat(from)):
			continue
		for goal: Transform3D in targets:
			tested += 1
			var points: PackedVector3Array = _guide.points_to(from, goal)
			for hit: String in RouteWalls.hits(root.world_3d, points):
				bad.append("%s -> %s: %s" % [from.round(), goal.origin.round(), hit])
	_check("com pontas fechadas e muros baixos, nenhuma de %d rotas atravessa portão nem muro (%d) %s"
			% [tested, bad.size(), bad.slice(0, 6)], bad.is_empty() and tested > 40)

	# Abrir um arco fechado com o hub aberto atualiza a rede na hora.
	var watch := root.get_node("InstallWatch")
	var torres_cat: String = _center.exits[3].tip.categories[0]
	var extra := SteamGame.new()
	extra.app_id = 9800001
	extra.name = "Jogo das Torres"
	store._cache[str(extra.app_id)] = {"fetched": int(Time.get_unix_time_from_system()),
			"tags": [Profiles.district(torres_cat).tags[0]], "capsule": "", "capsule_2x": "", "hero": "", "header": ""}
	var account: Array[SteamGame] = games.duplicate()
	account.append(extra)
	fake.set_account(root, account)
	fake.set_state(root, extra.app_id, watch.State.READY)
	for i: int in 120:
		if not center.is_processing():
			break
		await process_frame
	_check("abrir um arco fechado abre o trecho dele na rede", center.is_open("torres") and _streets.is_exit_open("torres"))
	fake.set_state(root, extra.app_id, watch.State.NONE)
	for i: int in 120:
		if not center.is_processing():
			break
		await process_frame
	_check("fechar de volta tira o trecho dele da rede", not center.is_open("torres") and not _streets.is_exit_open("torres"))

	_city.queue_free()
	await process_frame
	await process_frame


# --- Peças ---------------------------------------------------------------------

func _under(spot: Vector3) -> Array[Dictionary]:
	var query := PhysicsRayQueryParameters3D.create(Vector3(spot.x, 0.4, spot.z), Vector3(spot.x, -0.4, spot.z), 1)
	var found: Array[Dictionary] = []
	for i: int in 6:
		var hit := root.world_3d.direct_space_state.intersect_ray(query)
		if hit.is_empty():
			break
		found.append(hit)
		query.exclude = query.exclude + [hit["rid"]]
	return found


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
