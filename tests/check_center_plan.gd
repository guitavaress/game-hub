extends SceneTree
## Teste da 28.1: a planta do centro (CenterPlan) e as pontas (TipSpec). Só contas, sem a
## cidade. O chão de cada coisa vira um polígono, e as conferências medem esses polígonos
## sem usar as contas que a própria planta faz para não errar.

## Quem passa: 2,2 m de altura e 0,35 m para cada lado.
const TALL: float = 2.2
const BODY: float = 0.35
const TOUCH: float = 0.001
const LOOKS: int = 3000

var failures: int = 0
var _names: Array = CenterPlan.Kind.keys()
## O polígono de cada coisa, medido uma vez só.
var _grounds: Dictionary[CenterPlan.Piece, Array] = {}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var world: WorldProfile = Profiles.world()
	print("-- as pontas")
	_check_tips(world)
	print("\n-- a planta")
	var plan := CenterPlan.create(world)
	_check_overlaps(plan)
	_check_walks(plan)
	_check_view(plan)
	_check_people(plan)
	_check_landmarks(plan)
	_check_looks(plan)
	print("\n-- as perguntas")
	_check_questions(plan)
	print("\n-- nada anda")
	_check_still(world, plan)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


# --- As pontas -------------------------------------------------------------------

func _check_tips(world: WorldProfile) -> void:
	var known: Array = world.districts.map(func(district: DistrictProfile) -> String: return district.id)
	var listed: Array = []
	var headings: Array = []
	var filled: bool = true
	for tip: TipSpec in world.tips:
		listed.append_array(tip.categories)
		headings.append(tip.heading)
		filled = filled and not tip.id.is_empty() and not tip.display_name.is_empty() and tip.arch == StringName("arch_" + tip.id)
	_check("cinco pontas, com id, nome e a peça do arco", world.tips.size() == 5 and filled)
	var once: bool = known.all(func(id: String) -> bool: return listed.count(id) == 1)
	_check("toda categoria está em uma ponta só, e nenhuma inventada (%d)" % known.size(), once and listed.size() == known.size())
	var even: bool = true
	for i: int in headings.size():
		even = even and is_equal_approx(fposmod(headings[(i + 1) % headings.size()] - headings[i], 360.0), 72.0)
	_check("os rumos seguem o relógio a partir do norte, de 72 em 72 graus", even and headings[0] == 0.0)
	_check("tip_of acha a ponta de toda categoria", known.all(func(id: String) -> bool: return (id in world.tip_of(id).categories))
			and world.tip_of("nao_existe") == null)
	var with_place: Array = world.districts.filter(func(district: DistrictProfile) -> bool: return district.place != null)
	_check("place_of acha o lugar próprio, e só na ponta dele", with_place.size() == 1 and world.tips.all(func(tip: TipSpec) -> bool:
		return (world.place_of(tip) == with_place[0].place) == (with_place[0].id in tip.categories)))


# --- A planta --------------------------------------------------------------------

func _check_overlaps(plan: CenterPlan) -> void:
	var pieces := plan.pieces()
	var crossing: PackedStringArray = []
	for i: int in pieces.size():
		for j: int in i:
			for a: PackedVector2Array in _ground(pieces[i]):
				for b: PackedVector2Array in _ground(pieces[j]):
					if _area(Geometry2D.intersect_polygons(a, b)) > TOUCH:
						crossing.append("%s x %s em %s" % [_name(pieces[i]), _name(pieces[j]), pieces[i].place.origin.round()])
	_check("nada se sobrepõe, em %d coisas de pé %s" % [pieces.size(), "; ".join(crossing)], crossing.is_empty() and pieces.size() > 60)
	# A copa das árvores não entra numa parede.
	var walls: Array = pieces.filter(func(piece: CenterPlan.Piece) -> bool: return (piece is CenterPlan.Facade
			or piece.kind in [CenterPlan.Kind.ARCH, CenterPlan.Kind.TOWER]))
	var trees: Array = pieces.filter(func(piece: CenterPlan.Piece) -> bool: return piece.kind == CenterPlan.Kind.TREE)
	_check("a copa das %d árvores não entra em parede" % trees.size(), trees.all(func(tree: CenterPlan.Piece) -> bool:
		return walls.all(func(wall: CenterPlan.Piece) -> bool: return _away(wall, tree.place.origin) >= tree.crown)))
	var lamps: Array = pieces.filter(func(piece: CenterPlan.Piece) -> bool: return piece.kind == CenterPlan.Kind.LAMP)
	_check("nem em cima de um dos %d lampiões" % lamps.size(), lamps.size() > 10 and trees.all(func(tree: CenterPlan.Piece) -> bool:
		return lamps.all(func(lamp: CenterPlan.Piece) -> bool: return _away(lamp, tree.place.origin) >= tree.crown)))


## Alguém de 2,2 m anda pela volta e por cada saída, no meio e nas duas beiras do caminho.
func _check_walks(plan: CenterPlan) -> void:
	var stuck: PackedStringArray = []
	var steps: int = 0
	for side: float in [-1.0, 0.0, 1.0]:
		var radius: float = CenterPlan.LOOP_RADIUS + side * (CenterPlan.LOOP_HALF - BODY)
		for degree: int in range(0, 360, 2):
			steps += 1
			var spot := Vector3(sin(deg_to_rad(degree)), 0.0, -cos(deg_to_rad(degree))) * radius
			stuck.append_array(_in_the_way(plan, spot))
		for lane: CenterPlan.Lane in plan.lanes:
			var along := (lane.to - lane.from).normalized()
			var walked: float = 0.0
			# Até encostar no fim: a porta da torre e o degrau do metrô são o fim do caminho.
			while walked <= lane.from.distance_to(lane.to) - BODY:
				steps += 1
				stuck.append_array(_in_the_way(plan, lane.from + along * walked + along.cross(Vector3.UP) * side * (lane.half - BODY)))
				walked += 0.25
	_check("na volta e nos caminhos, nada no meio de quem passa (%d pontos) %s" % [steps, "; ".join(stuck.slice(0, 5))],
			stuck.is_empty() and steps > 1000)
	for exit: CenterPlan.Exit in plan.exits:
		var arch := exit.arch.place
		var free: float = INF
		for ground: PackedVector2Array in _ground(exit.arch):
			for corner: Vector2 in ground:
				free = minf(free, absf((arch.affine_inverse() * Vector3(corner.x, 0.0, corner.y)).x))
		# Do meio da fonte ao portão, em linha reta, passando pelo meio do vão.
		var to_gate := Vector2(exit.gate.origin.x, exit.gate.origin.z)
		var off: float = absf(to_gate.normalized().cross(Vector2(arch.origin.x, arch.origin.z)))
		_check("%s: o arco tem %.1f m livres, no meio do caminho até o portão" % [exit.tip.display_name, free * 2.0],
				free * 2.0 >= CenterPlan.ARCH_OPENING.x - TOUCH and CenterPlan.ARCH_OPENING.y > TALL and off < TOUCH)
		_check("%s: há caminho da volta até o portão, sem falha" % exit.tip.display_name, _reaches(plan, exit.gate.origin))


## Da porta da torre se vê o vão do arco do norte inteiro, por cima da fonte.
func _check_view(plan: CenterPlan) -> void:
	var door := plan.tower.place * Vector3(0.0, 0.0, CenterPlan.TOWER_SIZE / 2.0)
	var eye := door + Vector3.UP * 1.6
	var north: CenterPlan.Exit = plan.exits.filter(func(exit: CenterPlan.Exit) -> bool: return exit.tip.heading == 0.0)[0]
	var blocked: PackedStringArray = []
	var rays: int = 0
	for x: int in range(-5, 6):
		# Do chão da rua, logo depois do arco, ao alto do vão.
		for height: float in [1.6, 3.0, 4.5]:
			rays += 1
			var target := north.arch.place * Vector3(x * CenterPlan.ARCH_OPENING.x / 2.0 / 5.5, height, 0.0)
			for piece: CenterPlan.Piece in plan.pieces():
				if piece == north.arch or piece == plan.tower:
					continue
				for i: int in 100:
					var point := eye.lerp(target, i / 100.0)
					if point.y <= piece.height and _away(piece, point) <= maxf(piece.crown - piece.radius, 0.0):
						blocked.append("%s a %.0f m" % [_name(piece), eye.distance_to(point)])
						break
	_check("da porta da torre se vê a vila pelo arco (%d linhas) %s" % [rays, "; ".join(blocked.slice(0, 4))], blocked.is_empty())
	_check("e a linha passa por cima da fonte, que tem %.1f m" % plan.fountain.height, plan.fountain.height < eye.y
			and _away(plan.fountain, eye.lerp(north.arch.place.origin, door.z / (door.z - north.arch.place.origin.z))) == 0.0)


## Quem senta e quem conversa cabe: ninguém dentro de uma coisa, nem parado na volta.
func _check_people(plan: CenterPlan) -> void:
	_check("bancos, beira da fonte e cantos de dupla: %d, %d e %d" % [plan.benches.size(), plan.fountain_seats.size(), plan.pair_spots.size()],
			plan.benches.size() == 5 and plan.fountain_seats.size() == 4 and plan.pair_spots.size() == 2)
	var spots: Array[Vector3] = []
	for seat: Transform3D in plan.fountain_seats:
		spots.append(seat * Vector3(0.0, 0.0, 0.6))  # em pé na frente do lugar
	for pair: Transform3D in plan.pair_spots:
		spots.append_array([pair * Vector3(-0.6, 0.0, 0.0), pair * Vector3(0.6, 0.0, 0.0)] as Array[Vector3])
	for bench: CenterPlan.Piece in plan.benches:
		spots.append_array([bench.place * Vector3(-0.45, 0.0, 0.75), bench.place * Vector3(0.45, 0.0, 0.75)] as Array[Vector3])
	_check("há chão livre onde cada um dos %d para" % spots.size(), spots.all(func(spot: Vector3) -> bool:
		return _in_the_way(plan, spot, BODY).is_empty()))
	_check("e ninguém fica parado no caminho dos outros", spots.all(func(spot: Vector3) -> bool: return not plan.is_on_path(spot)))
	_check("quem senta na fonte está na beira dela, de costas para a água", plan.fountain_seats.all(func(seat: Transform3D) -> bool:
		return (_away(plan.fountain, seat.origin) == 0.0 and _away(plan.fountain, seat * Vector3(0.0, 0.0, 0.3)) > 0.0
				and seat.basis.z.dot(seat.origin) > 0.0)))
	_check("quem senta no banco olha para a fonte", plan.benches.all(func(bench: CenterPlan.Piece) -> bool:
		return bench.place.basis.z.dot(bench.place.origin) < 0.0))


func _check_landmarks(plan: CenterPlan) -> void:
	_check("os cinco portões ficam a 62 m, de frente para a fonte", plan.exits.size() == 5 and plan.exits.all(func(exit: CenterPlan.Exit) -> bool:
		return absf(exit.gate.origin.length() - 62.0) < TOUCH and exit.gate.basis.z.dot(exit.gate.origin.normalized()) < -0.999))
	var tower := plan.tower.place
	_check("a torre fica ao sul, com a porta para o norte e a sala no alto", absf(tower.origin.x) < TOUCH and tower.origin.z > CenterPlan.PLAZA_RADIUS
			and tower.basis.z.z < -0.999 and CenterPlan.TOWER_ROOM == 30.0 and plan.tower.height > CenterPlan.TOWER_ROOM)
	var metro := plan.metro.place
	_check("o metrô fica a oeste, a 15 m, com a escada de frente para a fonte", metro.origin.x < -10.0
			and absf(metro.origin.length() - 15.0) < TOUCH and metro.basis.z.dot(metro.origin) < 0.0)
	_check("o chão do metrô é o da estação de verdade", plan.metro.rects[0].is_equal_approx(load("res://worlds/city/metro_entrance.gd").footprint()))
	var behind := metro * Vector3(0.0, 0.0, -6.0)
	_check("atrás do metrô há uma fachada, recuada", plan.facades.any(func(facade: CenterPlan.Facade) -> bool:
		return _away(facade, behind) == 0.0 and facade.place.origin.length() > CenterPlan.PLAZA_RADIUS + 1.0))


func _check_looks(plan: CenterPlan) -> void:
	var facades := plan.facades
	_check("11 fachadas e 16 casas nas ruas curtas", facades.size() == 11 and plan.exits.reduce(func(sum: int, exit: CenterPlan.Exit) -> int:
		return sum + exit.houses.size(), 0) == 16)
	var alike: int = 0
	for i: int in facades.size():
		alike += int(facades[i].finish == facades[i - 1].finish)
	var finishes: Dictionary = {}
	for facade: CenterPlan.Facade in facades:
		finishes[facade.finish] = true
	_check("nenhuma fachada tem a parede da vizinha, e há de pedra, de tijolo e de reboco", alike == 0 and finishes.size() == 3)
	var houses: Array = plan.exits.reduce(func(all: Array, exit: CenterPlan.Exit) -> Array: return all + exit.houses, [])
	var gables: Array = facades.filter(func(facade: CenterPlan.Facade) -> bool: return facade.is_gable)
	_check("uma ponta de telhado a cada três fachadas, mais ou menos (%d)" % gables.size(), gables.size() in [3, 4])
	# Os telhados que o kit tem: a ponta é "<largura>x<fundo>", e o beiral, "<fundo>x<largura>".
	var kit: Array = [Vector2(4, 6), Vector2(6, 4), Vector2(6, 6), Vector2(6, 8), Vector2(6, 10)]
	_check("todo telhado existe no kit", (facades + houses).all(func(house: CenterPlan.Facade) -> bool:
		return (house.size if house.is_gable else Vector2(house.size.y, house.size.x)) in kit))
	var balconies: Array = facades.filter(func(facade: CenterPlan.Facade) -> bool: return facade.has_balcony)
	_check("a sacada fica sempre em cima de uma arcada, e nem toda arcada tem (%d)" % balconies.size(), balconies.size() >= 2
			and balconies.all(func(facade: CenterPlan.Facade) -> bool: return (facade.has_arcade))
			and facades.any(func(facade: CenterPlan.Facade) -> bool: return facade.has_arcade and not facade.has_balcony))
	for facade: CenterPlan.Facade in facades:
		print("  %4.0f°  %2.0f m, %d andares, %s%s%s%s" % [rad_to_deg(CityLayout.clockwise_angle(Vector2(facade.place.origin.x, facade.place.origin.z))),
				facade.size.x, facade.floors, CenterPlan.Finish.keys()[facade.finish], ", arcada" if facade.has_arcade else "",
				", sacada" if facade.has_balcony else "", ", ponta" if facade.is_gable else ""])


# --- As perguntas ----------------------------------------------------------------

func _check_questions(plan: CenterPlan) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 281
	var wrong_ground: int = 0
	var wrong_path: int = 0
	var taken: int = 0
	var walked: int = 0
	for i: int in LOOKS:
		var point := Vector3(rng.randf_range(-66.0, 66.0), rng.randf_range(0.0, 3.0), rng.randf_range(-66.0, 66.0)) * (0.35 if i % 2 == 0 else 1.0)
		var margin: float = [0.0, 0.5, 2.0][i % 3]
		var nearest: float = INF
		for piece: CenterPlan.Piece in plan.pieces():
			nearest = minf(nearest, _away(piece, point))
		var found := plan.piece_at(point, margin)
		taken += int(found != null)
		# Uma roda vira um polígono de 32 lados: até 2 cm de diferença.
		if absf(nearest - margin) > 0.02 and nearest > 0.0:
			wrong_ground += int((found != null) != (nearest <= margin) or (found != null and _away(found, point) > nearest + 0.02))
		var on_path: bool = _on_path(plan, point, margin)
		walked += int(on_path)
		wrong_path += int(plan.is_on_path(point, margin) != on_path)
	_check("piece_at diz o que ocupa o chão, em %d pontos (%d ocupados)" % [LOOKS, taken], wrong_ground == 0 and taken > 100 and taken < LOOKS - 100)
	_check("is_on_path diz se é caminho, nos mesmos pontos (%d no caminho)" % walked, wrong_path == 0 and walked > 100 and walked < LOOKS - 100)
	var matching: bool = true
	for piece: CenterPlan.Piece in plan.pieces():
		for block: Array in piece.blocks():
			var middle: Vector3 = (block[0] as Transform3D).affine_inverse().origin
			var half: Vector2 = block[1]
			matching = matching and _away(piece, middle) == 0.0 and half.x > 0.0 and half.y > 0.0
	_check("blocks() dá o chão no formato das paradas dos amigos", matching)


# --- Nada anda -------------------------------------------------------------------

func _check_still(world: WorldProfile, plan: CenterPlan) -> void:
	var before := _describe(plan)
	_check("a mesma entrada dá a mesma planta", _describe(CenterPlan.create(world)) == before)
	var library: GDScript = load("res://tests/fake_library.gd")
	var same: bool = true
	for count: int in [1, 200]:
		library.install(root, count, count > 1)
		same = same and _describe(CenterPlan.create(world)) == before
	_check("a biblioteca e as horas não mexem na planta", same)
	var config := root.get_node("AppConfig")
	var backup := FileAccess.get_file_as_string("user://config.cfg")
	for quality: String in ["leve", "media", "alta"]:
		config.set_quality(quality)
		same = same and _describe(CenterPlan.create(world)) == before
	var file := FileAccess.open("user://config.cfg", FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	_check("nem a qualidade", same)

	# Uma ponta ganha lugar próprio: a rua curta dela sai, e o resto fica igual.
	for changed: TipSpec in world.tips:
		if world.place_of(changed) != null:
			continue
		var other := world.duplicate() as WorldProfile
		other.districts = world.districts.duplicate()
		for i: int in other.districts.size():
			if other.districts[i].id == changed.categories[0]:
				other.districts[i] = other.districts[i].duplicate() as DistrictProfile
				other.districts[i].place = PlaceSpec.new()
		var after := CenterPlan.create(other)
		var untouched: bool = _describe(after, true) == _describe(plan, true)
		var emptied: bool = false
		for i: int in plan.exits.size():
			if plan.exits[i].tip == changed:
				emptied = after.exits[i].houses.is_empty() and after.exits[i].walls.is_empty() and not plan.exits[i].houses.is_empty()
			else:
				untouched = untouched and _describe_exit(after.exits[i]) == _describe_exit(plan.exits[i])
		_check("lugar próprio em %s: a rua curta dela sai, e nada mais se mexe" % changed.display_name, untouched and emptied)


# --- As medidas do teste -----------------------------------------------------------

## O chão de uma coisa, no mundo (x, z). A roda vira um polígono de 32 lados.
func _ground(piece: CenterPlan.Piece) -> Array:
	if not _grounds.has(piece):
		_grounds[piece] = _measure_ground(piece)
	return _grounds[piece]


func _measure_ground(piece: CenterPlan.Piece) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	if piece.radius > 0.0:
		var ring := PackedVector2Array()
		for i: int in 32:
			ring.append(Vector2(piece.place.origin.x, piece.place.origin.z) + Vector2.from_angle(TAU * i / 32.0) * piece.radius)
		return [ring]
	for rect: Rect2 in piece.rects:
		var corners := PackedVector2Array()
		for corner: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
			var spot := piece.place * Vector3(corner.x, 0.0, corner.y)
			corners.append(Vector2(spot.x, spot.z))
		result.append(corners)
	return result


## A distância de um ponto até o chão de uma coisa (0 = em cima dela).
func _away(piece: CenterPlan.Piece, point: Vector3) -> float:
	var flat := Vector2(point.x, point.z)
	var nearest: float = INF
	for ground: PackedVector2Array in _ground(piece):
		if Geometry2D.is_point_in_polygon(flat, ground):
			return 0.0
		for i: int in ground.size():
			nearest = minf(nearest, flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, ground[i - 1], ground[i])))
	return nearest


func _in_the_way(plan: CenterPlan, spot: Vector3, body: float = BODY) -> PackedStringArray:
	var result: PackedStringArray = []
	for piece: CenterPlan.Piece in plan.pieces():
		if _away(piece, spot) < body - TOUCH:
			result.append("%s em %s" % [_name(piece), spot.round()])
	return result


func _on_path(plan: CenterPlan, point: Vector3, margin: float) -> bool:
	var flat := Vector2(point.x, point.z)
	if absf(flat.length() - CenterPlan.LOOP_RADIUS) <= CenterPlan.LOOP_HALF + margin:
		return true
	for lane: CenterPlan.Lane in plan.lanes:
		var from := Vector2(lane.from.x, lane.from.z)
		var to := Vector2(lane.to.x, lane.to.z)
		var side := (to - from).normalized().orthogonal() * lane.half
		var ground := PackedVector2Array([from - side, to - side, to + side, from + side])
		if Geometry2D.is_point_in_polygon(flat, ground):
			return true
		for i: int in 4:
			if flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, ground[i - 1], ground[i])) <= margin:
				return true
	return false


## Da volta até o portão, em linha reta, tudo é caminho.
func _reaches(plan: CenterPlan, gate: Vector3) -> bool:
	for i: int in 200:
		var spot := gate * lerpf(CenterPlan.LOOP_RADIUS / gate.length(), 1.0, i / 199.0)
		if not _on_path(plan, spot, 0.0):
			return false
	return true


func _area(polygons: Array[PackedVector2Array]) -> float:
	var total: float = 0.0
	for polygon: PackedVector2Array in polygons:
		for i: int in polygon.size():
			total += polygon[i - 1].cross(polygon[i]) / 2.0
	return absf(total)


func _name(piece: CenterPlan.Piece) -> String:
	return _names[piece.kind]


func _describe(plan: CenterPlan, only_plaza: bool = false) -> String:
	var lines: PackedStringArray = [str(plan.fountain_seats), str(plan.pair_spots)]
	for group: Array in [plan.facades, plan.benches, plan.lamps, plan.trees, [plan.fountain, plan.tower, plan.metro]]:
		for piece: CenterPlan.Piece in group:
			lines.append(_describe_piece(piece))
	for lane: CenterPlan.Lane in plan.lanes:
		lines.append("%s %s %s" % [lane.from, lane.to, lane.half])
	if not only_plaza:
		for exit: CenterPlan.Exit in plan.exits:
			lines.append(_describe_exit(exit))
	return "\n".join(lines)


func _describe_exit(exit: CenterPlan.Exit) -> String:
	var lines: PackedStringArray = [exit.tip.id, str(exit.gate), _describe_piece(exit.arch)]
	for group: Array in [exit.houses, exit.walls, exit.lamps, exit.trees]:
		for piece: CenterPlan.Piece in group:
			lines.append(_describe_piece(piece))
	return "\n".join(lines)


func _describe_piece(piece: CenterPlan.Piece) -> String:
	var text := "%s %s %s %s %s %s" % [piece.kind, var_to_str(piece.place), piece.rects, piece.radius, piece.height, piece.crown]
	var facade := piece as CenterPlan.Facade
	if facade != null:
		text += " %s %s %s %s %s %s %s" % [facade.size, facade.floors, facade.has_arcade, facade.finish, facade.has_balcony, facade.is_gable, facade.look_seed]
	return text


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
