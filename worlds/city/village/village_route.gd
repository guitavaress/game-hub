class_name VillageRoute
extends RefCounted
## POR ONDE SE ANDA NA VILA (Fase 26.9): só contas, nenhum nó. O fio da rota é uma
## linha só: o caminho do VillagePlan, do largo ao fundo do castelo, e depois a trilha
## da montanha. Quem está fora dela entra pelo lugar mais perto, desviando das casas, e
## sai na frente da porta de destino.
##
## Todo lugar vem do VillagePlan (e a muralha, do VillageCastle). Quem conhece as ruas da
## cidade é o CityRouteGuide: ele leva até um ponto do largo e chama between().
##
## Uso:
##   var route := VillageRoute.new(plan)
##   route.set_ways(terrain.trail_world_points(), cabin.get_path_points())
##   route.between(player.global_position, portal.global_transform)

## A malha de desvio (m) e a folga do corpo até a parede (m).
const CELL: float = 0.5
const BODY_GAP: float = 0.6
## O fio tem um ponto a cada tanto (m).
const STEP: float = 1.0
## Do meio do caminho até aqui, o chão é livre: por dentro do portão e do castelo (m).
const FREE_HALF: float = 3.0
## Até onde se procura chão livre em volta de um ponto encostado numa parede (m).
const FREE_REACH: float = 4.0

var plan: VillagePlan
## O fio: o caminho e a trilha.
var _line: PackedVector3Array = PackedVector3Array()
var _path_line: PackedVector3Array = PackedVector3Array()
## O caminho da porta da cabana até a trilha (vazio sem a cabana).
var _cabin: PackedVector3Array = PackedVector3Array()
## As paredes da vila numa malha. Feita junto com a cidade: a primeira rota já a acha pronta.
var _grid: AStarGrid2D


func _init(village_plan: VillagePlan) -> void:
	plan = village_plan
	var length := plan.path.get_baked_length()
	var steps := ceili(length / STEP)
	for i: int in steps + 1:
		_path_line.append(plan.path.sample_baked(length * i / steps))
	_line = _path_line
	_build_grid()


## Os caminhos depois do castelo: a trilha, do pé para cima, e o da cabana, da escada
## dela até a trilha. Vazio = não existe.
func set_ways(trail: PackedVector3Array, cabin: PackedVector3Array) -> void:
	_line = _path_line + trail
	_cabin = cabin


## O ponto fica na vila ou depois dela (a trilha, a cabana)? O campo dos lados dela, onde
## também há quarteirões, não conta (28.3).
func holds(point: Vector3) -> bool:
	return plan.area.has_point(Vector2(point.x, point.z)) or point.z < plan.trail_start.z


## O ponto fica no largo, entre as duas ruas dos lados dele?
func holds_yard(point: Vector3) -> bool:
	return absf(point.x) < CityLayout.BLOCK_PITCH / 2.0 and point.z < VillagePlan.PATH_START_Z and not holds(point)


## A rota de um ponto da vila, do largo ou da montanha até uma porta (a origem no chão,
## o +Z para fora), nos dois sentidos do fio.
func between(from: Vector3, door: Transform3D) -> PackedVector3Array:
	var start := _join(from)
	var front := _front_of(door)
	var finish := _join(front)
	var points := PackedVector3Array([from])
	points.append_array(start["points"])
	var at: int = start["index"]
	var to: int = finish["index"]
	var step := 1 if to >= at else -1
	for i: int in range(at, to + step, step):
		points.append(_line[i])
	var way_out: PackedVector3Array = finish["points"]
	way_out.reverse()
	points.append_array(way_out)
	points.append(door.origin)
	return points


## Como se chega de um ponto ao fio: os pontos do desvio (o próprio ponto primeiro) e o
## índice do fio em que se entra.
func _join(point: Vector3) -> Dictionary:
	var index := _nearest(_line, point)
	var points := PackedVector3Array([point])
	if not _cabin.is_empty():
		var beside := _nearest(_cabin, point)
		if _flat_distance(_cabin[beside], point) < _flat_distance(_line[index], point):
			points.append_array(_cabin.slice(beside))
			return {"points": points, "index": _nearest(_line, _cabin[-1])}
	if not plan.area.has_point(Vector2(point.x, point.z)):
		return {"points": points, "index": index}  # no largo e na trilha não há casa

	# Na vila se entra pelo caminho dela: a trilha pode passar mais perto, do outro lado
	# da mureta.
	index = _nearest(_path_line, point)
	var free := _free_cell(point)
	var goal := _free_cell(_line[index])
	if _sees(free, goal):
		return {"points": points, "index": index}
	var cells := _grid.get_id_path(free, goal)
	# Sobra só até encontrar o fio, e sem os pontos do meio de cada reta.
	var last := cells.size() - 1
	for i: int in cells.size():
		var near := _nearest(_path_line, _ground(cells[i]))
		if _flat_distance(_path_line[near], _ground(cells[i])) < STEP:
			last = i
			index = near
			break
	var corner := 0
	while corner < last:
		var next := corner + 1
		while next < last and _sees(cells[corner], cells[next + 1]):
			next += 1
		points.append(_ground(cells[next]))
		corner = next
	return {"points": points, "index": index}


## O primeiro chão livre na frente da porta: sai-se dela reto, e não de lado.
func _front_of(door: Transform3D) -> Vector3:
	var out := door.basis.z
	out.y = 0.0
	out = out.normalized()
	var spot := door.origin
	if not plan.area.has_point(Vector2(spot.x, spot.z)):
		return spot
	for i: int in ceili(FREE_REACH / CELL):
		if not _is_solid(_cell(spot)):
			return spot
		spot += out * CELL
	return spot


# --- A malha de desvio -------------------------------------------------------

func _build_grid() -> void:
	_grid = AStarGrid2D.new()
	var width := ceili((Village.LIMIT_X - BODY_GAP) / CELL)
	var north := floori(plan.area.position.y / CELL)
	_grid.region = Rect2i(-width, north, width * 2 + 1, ceili(plan.area.end.y / CELL) - north + 1)
	_grid.cell_size = Vector2.ONE * CELL
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	var lots: Array[VillagePlan.Lot] = [plan.gate, plan.tower, plan.castle]
	for lot: VillagePlan.Lot in lots + plan.houses + plan.back_houses:
		_fill(lot.place, lot.walls() / 2.0)
	# A muralha, de lado a lado.
	_fill(plan.castle.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, VillageCastle.TOWERS[0].y)),
			Vector2(Village.LIMIT_X, VillageCastle.WALL_DEPTH))
	# O caminho passa por dentro do portão e do castelo. Um círculo livre em volta de cada
	# ponto dele, em faixas de leste a oeste.
	var reach := roundi(FREE_HALF / CELL)
	for point: Vector3 in _path_line:
		var middle := _cell(point)
		for z: int in range(-reach, reach + 1):
			var half_row := floori(sqrt(reach * reach - z * z))
			_grid.fill_solid_region(Rect2i(middle.x - half_row, middle.y + z, half_row * 2 + 1, 1) \
					.intersection(_grid.region), false)


## Marca como parede um retângulo do chão, com a folga do corpo em volta. Vai em faixas
## de leste a oeste, uma por linha da malha: em cada linha, a parede é um trecho só.
func _fill(place: Transform3D, half_size: Vector2) -> void:
	var half := half_size + Vector2.ONE * BODY_GAP
	var to_local := place.affine_inverse()
	# Quanto as medidas do lugar (para o lado, para a frente) mudam por metro a leste.
	var slope := Vector2(to_local.basis.x.x, to_local.basis.x.z)
	var reach := absf(place.basis.x.z) * half.x + absf(place.basis.z.z) * half.y
	for z: int in range(ceili((place.origin.z - reach) / CELL), floori((place.origin.z + reach) / CELL) + 1):
		var local := to_local * Vector3(0.0, 0.0, z * CELL)
		var west := -INF
		var east := INF
		for side: Vector3 in [Vector3(local.x, slope.x, half.x), Vector3(local.z, slope.y, half.y)]:
			if absf(side.y) < 0.00001:
				continue  # este lado corre de leste a oeste: não limita a faixa
			var one := (-side.z - side.x) / side.y
			var two := (side.z - side.x) / side.y
			west = maxf(west, minf(one, two))
			east = minf(east, maxf(one, two))
		var first := ceili(west / CELL)
		var last := floori(east / CELL)
		if last >= first:
			_grid.fill_solid_region(Rect2i(first, z, last - first + 1, 1).intersection(_grid.region))


func _cell(point: Vector3) -> Vector2i:
	return Vector2i(roundi(point.x / CELL), roundi(point.z / CELL))


func _ground(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * CELL, 0.0, cell.y * CELL)


func _is_solid(cell: Vector2i) -> bool:
	return not _grid.region.has_point(cell) or _grid.is_point_solid(cell)


## O quadrado livre mais perto do ponto (quem está encostado numa parede).
func _free_cell(point: Vector3) -> Vector2i:
	var middle := _cell(point)
	var best := middle
	var nearest := INF
	var reach := ceili(FREE_REACH / CELL)
	if not _is_solid(middle):
		return middle
	for x: int in range(-reach, reach + 1):
		for z: int in range(-reach, reach + 1):
			var cell := middle + Vector2i(x, z)
			if Vector2(x, z).length() < nearest and not _is_solid(cell):
				nearest = Vector2(x, z).length()
				best = cell
	return best


## Dá para ir reto de um quadrado ao outro?
func _sees(from: Vector2i, to: Vector2i) -> bool:
	var steps := maxi(ceili(Vector2(to - from).length() * 2.0), 1)
	for i: int in steps + 1:
		if _is_solid(Vector2i(Vector2(from).lerp(Vector2(to), float(i) / steps).round())):
			return false
	return true


static func _nearest(line: PackedVector3Array, point: Vector3) -> int:
	var best := 0
	for i: int in line.size():
		if _flat_distance(line[i], point) < _flat_distance(line[best], point):
			best = i
	return best


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
