extends SceneTree
## Teste da 26.1: a planta da vila (VillagePlan) e o largo do portão no
## SectorLayout. Só contas, sem a cidade. As conferências medem o chão ponto a
## ponto, sem usar as contas que o próprio VillagePlan faz para não errar.

const HOUSES: int = 24
const RANDOM_LISTS: int = 200
const RANDOM_LOTS: int = 4000
## Uma casa olha para o caminho com no máximo este desvio (graus).
const MAX_OFF_PATH_DEGREES: float = 15.0

var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var place := PlaceSpec.new()
	print("-- a planta, nas bordas dos anéis 1 a 5")
	var shapes: Array[String] = []
	for ring: int in range(1, 6):
		var half := CityLayout.half_extent([Vector2i(0, -ring)] as Array[Vector2i])
		var plan := VillagePlan.create(place, half)
		_check_plan("anel %d" % ring, plan, half, place)
		_check("anel %d: a mesma entrada dá a mesma planta" % ring,
				_describe(plan, 0.0) == _describe(VillagePlan.create(place, half), 0.0))
		shapes.append(_describe(plan, half))
	_check("a vila tem a mesma forma em todas as bordas", shapes.count(shapes[0]) == shapes.size())
	_check_place_data(place)
	_check_shortcuts(place)

	print("\n-- o largo do portão no SectorLayout")
	_check_reserve()
	_check_profiles()

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


func _check_plan(label: String, plan: VillagePlan, half: float, place: PlaceSpec) -> void:
	_check("%s: %d casas" % [label, plan.houses.size()], plan.houses.size() == HOUSES)
	var path := _path_points(plan)
	var lots: Array[VillagePlan.Lot] = plan.houses.duplicate()
	lots.append(plan.gate)
	lots.append(plan.castle)
	var overlaps: int = 0
	for i: int in lots.size():
		for j: int in lots.size():
			if i != j and _covers_any(lots[i], _ground_points(lots[j])):
				overlaps += 1
	_check("%s: nenhum lugar cruza outro, nem o portão nem o castelo" % label, overlaps == 0)

	var nearest: float = INF
	var worst_turn: float = 0.0
	var inside: bool = true
	var left: int = 0
	var last_offset: float = plan.gate.offset
	var in_order: bool = true
	var offsets_ok: bool = true
	var sizes_ok: bool = true
	for lot: VillagePlan.Lot in plan.houses:
		var closest := _closest(path, lot.place.origin)
		for point: Vector3 in _ground_points(lot):
			nearest = minf(nearest, point.distance_to(_closest(path, point)))
			inside = inside and plan.area.has_point(Vector2(point.x, point.z)) and point.z < -half
		worst_turn = maxf(worst_turn, rad_to_deg(lot.place.basis.z.angle_to(closest - lot.place.origin)))
		# A frente tem de ser mesmo o lado do caminho.
		offsets_ok = offsets_ok and lot.front().distance_to(plan.path.sample_baked(lot.offset)) < 7.0
		# Empate vale: são duas casas frente a frente, uma de cada lado.
		in_order = in_order and lot.offset >= last_offset
		last_offset = lot.offset
		sizes_ok = sizes_ok and lot.walls().x >= 4.0 and lot.walls().y >= 4.0
		if closest.x > lot.place.origin.x:
			left += 1
	_check("%s: nenhuma casa pisa no caminho (a mais perto fica a %.2f m do meio)" % [label, nearest],
			nearest >= VillagePlan.PATH_WIDTH / 2.0)
	_check("%s: toda casa olha para o caminho (pior desvio: %.0f graus)" % [label, worst_turn],
			worst_turn < MAX_OFF_PATH_DEGREES)
	_check("%s: a frente de cada casa fica na beira do caminho, no ponto dela" % label, offsets_ok)
	_check("%s: em ordem, do portão ao castelo" % label, in_order and last_offset < plan.castle.offset)
	_check("%s: metade de cada lado (%d a oeste)" % [label, left], left == HOUSES / 2.0)
	_check("%s: toda casa dentro da vila, fora da mureta" % label, inside)
	_check("%s: as paredes têm tamanho de casa" % label, sizes_ok)

	_check("%s: o portão fica na mureta, no meio da coluna do norte" % label,
			plan.gate.place.origin.is_equal_approx(Vector3(0.0, 0.0, -half)))
	_check("%s: o portão olha para a cidade, e o castelo, para a vila" % label,
			plan.gate.front().z > -half and plan.castle.front().z > plan.castle.place.origin.z)
	_check("%s: o caminho passa pelo portão e pelo meio do castelo" % label,
			_closest(path, plan.gate.place.origin).distance_to(plan.gate.place.origin) < 0.1
			and _closest(path, plan.castle.place.origin).distance_to(plan.castle.place.origin) < 0.1
			and plan.path.sample_baked(plan.gate.offset).distance_to(plan.gate.place.origin) < 0.1
			and plan.path.sample_baked(plan.castle.offset).distance_to(plan.castle.place.origin) < 0.1)
	_check("%s: o caminho começa no largo, dentro da cidade" % label, path[0].z > -half and absf(path[0].x) < 0.01)
	var back: float = plan.castle.place.origin.z - plan.castle.size.y / 2.0
	_check("%s: a trilha começa depois do castelo, no fim do caminho e da vila" % label,
			plan.trail_start.z < back and path[path.size() - 1].distance_to(plan.trail_start) < 0.1
			and is_equal_approx(plan.trail_start.z, -half - place.depth))
	# A montanha recebe a borda somada à profundidade: a trilha dela tem de
	# sair do mesmo ponto em que o caminho acaba.
	var field := Heightfield.new()
	field.configure(half + place.depth, -0.6, 0.6)
	var trail := MountainTrail.plan_from_cell(field, Vector2i(0, -roundi((half - 24.0) / CityLayout.BLOCK_PITCH)))
	_check("%s: a trilha da montanha sai do fim do caminho" % label,
			trail.start.distance_to(Vector2(plan.trail_start.x, plan.trail_start.z)) < 0.01)


## O dado manda: outro número de casas, outra profundidade e outra curva.
func _check_place_data(place: PlaceSpec) -> void:
	var half := 100.0
	var small := PlaceSpec.new()
	small.house_count = 5
	_check("house_count muda o número de casas", VillagePlan.create(small, half).houses.size() == 5)
	var straight := PlaceSpec.new()
	straight.path_bends = PackedVector2Array()
	var off_axis: float = 0.0
	for point: Vector3 in _path_points(VillagePlan.create(straight, half)):
		off_axis = maxf(off_axis, absf(point.x))
	_check("sem curvas, o caminho é reto", off_axis < 0.01)
	var reach := Vector2.ZERO
	for point: Vector3 in _path_points(VillagePlan.create(place, half)):
		reach = Vector2(minf(reach.x, point.x), maxf(reach.y, point.x))
	_check("as curvas do dado vão para os dois lados (de %.0f a %.0f m)" % [reach.x, reach.y],
			reach.x < -9.0 and reach.y > 9.0)
	var deep := PlaceSpec.new()
	deep.depth = 220.0
	_check("depth muda onde a trilha começa", VillagePlan.create(deep, half).trail_start.z == -320.0)


## Os atalhos da planta (26.9.1) decidem igual à conta inteira: dois lugares se cruzam
## (o polígono) e um lugar pisa no caminho (os 40 pontos perto dele).
func _check_shortcuts(place: PlaceSpec) -> void:
	var plan := VillagePlan.create(place, 100.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2691
	var wrong_free: int = 0
	var crossed: int = 0
	var wrong_path: int = 0
	var stepped: int = 0
	for i: int in RANDOM_LOTS:
		var lots: Array[VillagePlan.Lot] = []
		var on_path := plan.path.sample_baked(rng.randf_range(plan.gate.offset, plan.castle.offset))
		for k: int in 2:
			var lot := VillagePlan.Lot.new()
			lot.size = VillagePlan.HOUSE_SIZES[rng.randi_range(0, VillagePlan.HOUSE_SIZES.size() - 1)] + Vector2.ONE * 2.0
			lot.offset = plan.path.get_closest_offset(on_path)
			lot.place = Transform3D(Basis(Vector3.UP, rng.randf_range(-PI, PI)),
					on_path + Vector3(rng.randf_range(-14.0, 14.0), 0.0, rng.randf_range(-14.0, 14.0)))
			lots.append(lot)
		var margin := rng.randf_range(0.0, 6.0)
		var crosses := not Geometry2D.intersect_polygons(lots[0].corners(margin), lots[1].corners(0.6)).is_empty()
		crossed += int(crosses)
		wrong_free += int(VillagePlan._is_free(lots[0], margin, [lots[1]] as Array[VillagePlan.Lot], 0.6) == crosses)

		var to_lot := lots[0].place.affine_inverse()
		var steps_on := false
		for s: int in range(maxi(int(lots[0].offset) - VillagePlan.NEARBY, 0), int(lots[0].offset) + VillagePlan.NEARBY):
			var local := to_lot * plan.path.sample_baked(s)
			var outside := Vector2(absf(local.x), absf(local.z)) - lots[0].size / 2.0
			steps_on = steps_on or outside.max(Vector2.ZERO).length() < VillagePlan.PATH_WIDTH / 2.0 + 0.2
		stepped += int(steps_on)
		wrong_path += int(plan._is_on_path(lots[0]) != steps_on)
	_check("dois lugares se cruzam? igual ao polígono, em %d pares (%d cruzados, %d erros)" % [RANDOM_LOTS, crossed, wrong_free],
			wrong_free == 0 and crossed > RANDOM_LOTS / 5.0 and crossed < RANDOM_LOTS * 0.9)
	_check("o lugar pisa no caminho? igual à conta ponto a ponto (%d pisam, %d erros)" % [stepped, wrong_path],
			wrong_path == 0 and stepped > RANDOM_LOTS / 5.0 and stepped < RANDOM_LOTS * 0.9)


## Com o largo, a coluna do norte fica livre e nenhum bairro perde quarteirão.
func _check_reserve() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 26
	var problems: Dictionary[String, String] = {}
	for i: int in RANDOM_LISTS:
		var counts: Array[int] = []
		var levels: Array[int] = []
		for d: int in rng.randi_range(1, 10):
			counts.append(0 if rng.randf() < 0.15 else rng.randi_range(1, 40))
			levels.append(rng.randi_range(0, 3) if i % 2 == 1 else 0)
		_check_list(counts, rng.randi_range(0, counts.size() - 1), levels, problems)
	# Os casos do plano: 0, 1, 8 e 200 jogos de RPG, com e sem outros bairros.
	for own: int in [0, 1, 2, 50]:
		_check_list([own], 0, [3], problems)
		_check_list([own, 1], 0, [0, 0], problems)
		_check_list([3, own, 0, 2, 1, 1, 1, 1, 1, 1], 1, [], problems)
	for property: String in ["o norte do bairro de fora é a coluna inteira", "o bairro de fora não tem quarteirão",
			"nenhum outro bairro usa a coluna do norte", "nenhum bairro perde quarteirão",
			"todo quarteirão no território do bairro, sem repetir", "a cidade continua cheia até a borda",
			"todo bairro chega à borda", "a coluna do norte fica no meio da cunha", "a mesma lista dá a mesma planta"]:
		_check("%s%s" % [property, " (%s)" % problems[property] if problems.has(property) else ""], not problems.has(property))


func _check_list(counts: Array[int], outside: int, levels: Array[int], problems: Dictionary[String, String]) -> void:
	var plan: Array[DistrictSector] = SectorLayout.plan(counts, -1, levels, outside)
	var ring: int = 0
	var owners: Dictionary[Vector2i, int] = {}
	var cells: int = 0
	for i: int in plan.size():
		cells += plan[i].territory.size()
		for cell: Vector2i in plan[i].territory:
			ring = maxi(ring, CityLayout.ring_of(cell))
			owners[cell] = i
	var column: bool = ring > 0
	var others_off_column: bool = true
	for r: int in range(1, ring + 1):
		column = column and owners.get(Vector2i(0, -r), -1) == outside
	var blocks_kept: bool = plan.size() == counts.size()
	var blocks_inside: bool = true
	var reaches: bool = true
	var used: Dictionary[Vector2i, bool] = {}
	for i: int in plan.size():
		if i == outside:
			continue
		blocks_kept = blocks_kept and plan[i].blocks.size() == counts[i]
		reaches = reaches and (counts[i] == 0 or not plan[i].border_cells(ring).is_empty())
		for cell: Vector2i in plan[i].blocks:
			blocks_inside = blocks_inside and plan[i].territory.has(cell) and not used.has(cell)
			used[cell] = true
		for cell: Vector2i in plan[i].territory:
			others_off_column = others_off_column and not (cell.x == 0 and cell.y < 0)
	var again: Array[DistrictSector] = SectorLayout.plan(counts, -1, levels, outside)
	var same: bool = true
	for i: int in plan.size():
		same = same and plan[i].blocks == again[i].blocks and plan[i].territory == again[i].territory
	var results: Dictionary[String, bool] = {
		"o norte do bairro de fora é a coluna inteira": column,
		"o bairro de fora não tem quarteirão": plan[outside].blocks.is_empty(),
		"nenhum outro bairro usa a coluna do norte": others_off_column,
		"nenhum bairro perde quarteirão": blocks_kept,
		"todo quarteirão no território do bairro, sem repetir": blocks_inside,
		"a cidade continua cheia até a borda": cells == owners.size() and cells == 4 * ring * ring + 4 * ring,
		"todo bairro chega à borda": reaches,
		"a coluna do norte fica no meio da cunha": plan[outside].wedge.y > plan[outside].wedge.x
				and absf(wrapf(plan[outside].bisector(), -PI, PI)) < 0.001,
		"a mesma lista dá a mesma planta": same,
	}
	for property: String in results:
		if not results[property] and not problems.has(property):
			problems[property] = "%s, de fora: %d, níveis %s" % [counts, outside, levels]


## Nesta subetapa a tela não muda: nenhum bairro tem lugar próprio ainda.
func _check_profiles() -> void:
	var with_place: Array[String] = []
	for profile: DistrictProfile in Profiles.world().districts:
		if profile.place != null:
			with_place.append(profile.id)
	# Desde a 26.5 o RPG mora na vila; um segundo lugar próprio não tem onde ficar
	# (o SectorLayout reserva uma coluna só).
	_check("só um perfil usa o lugar próprio, o do RPG (%s)" % [with_place], with_place == (["rpg"] as Array[String]))


## O chão de um lugar, em pontos de meio em meio metro (com as bordas).
func _ground_points(lot: VillagePlan.Lot) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var steps := Vector2i((lot.size / 0.5).ceil())
	for x: int in steps.x + 1:
		for z: int in steps.y + 1:
			result.append(lot.place * Vector3((float(x) / steps.x - 0.5) * lot.size.x, 0.0, (float(z) / steps.y - 0.5) * lot.size.y))
	return result


func _covers_any(lot: VillagePlan.Lot, points: Array[Vector3]) -> bool:
	var to_lot := lot.place.affine_inverse()
	for point: Vector3 in points:
		var local := to_lot * point
		if absf(local.x) < lot.size.x / 2.0 and absf(local.z) < lot.size.y / 2.0:
			return true
	return false


func _path_points(plan: VillagePlan) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var length := plan.path.get_baked_length()
	var count := ceili(length / 0.25)
	for i: int in count + 1:
		result.append(plan.path.sample_baked(length * i / count))
	return result


func _closest(path: Array[Vector3], to: Vector3) -> Vector3:
	var best := path[0]
	for point: Vector3 in path:
		if point.distance_squared_to(to) < best.distance_squared_to(to):
			best = point
	return best


## A planta em texto, contada a partir da mureta ("half" = 0: a posição no mundo).
func _describe(plan: VillagePlan, half: float) -> String:
	var lines: PackedStringArray = ["%.2f" % (plan.trail_start.z + half)]
	var lots: Array[VillagePlan.Lot] = plan.houses.duplicate()
	lots.append(plan.castle)
	for lot: VillagePlan.Lot in lots:
		var spot := lot.place.origin
		lines.append("%.2f %.2f %.3f %s" % [spot.x, spot.z + half, lot.place.basis.get_euler().y, lot.size])
	return "\n".join(lines)


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
