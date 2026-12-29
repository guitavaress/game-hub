class_name CenterWays
extends RefCounted
## POR ONDE SE ANDA NA ESTRELA (Fase 28.4): só contas, nenhum nó. Uma rede pequena de caminhos:
##
##   a volta da fonte e um atalho de um caminho da praça ao vizinho
##   os cinco arcos e as ruas curtas, até o portão de cada ponta (CenterPlan.lanes)
##   dali para fora, as ruas entre os quarteirões da ponta e as de volta deles (FieldPlan)
##
## De uma ponta à outra se passa pelo centro; só quando a biblioteca cresce até os
## quarteirões de duas pontas se encostarem é que a rua do meio liga as duas. As medidas
## vêm das duas plantas; aqui elas só se juntam. A vila tem o caminho dela (VillageRoute), e
## quem emenda os dois é o CityRouteGuide.
##
## Uso:
##   var ways := CenterWays.create(center, field)
##   ways.between(player.global_position, portal.global_transform)  # o caminho a pé

## O atalho entre dois caminhos vizinhos da praça: a que distância da fonte ele sai de um e
## chega no outro (m). Passa por dentro dos bancos e das árvores.
const SHORTCUT_RADIUS: float = 10.5
## Em quantos trechos a volta da fonte se divide.
const LOOP_STEPS: int = 30
## O chão livre em frente a uma porta: chega-se a ela de frente (m).
const FRONT: float = 1.5

var _center: CenterPlan
var _net: AStar2D = AStar2D.new()
var _ids: Dictionary[Vector2i, int] = {}
var _edges: Array[Vector2i] = []
## Por onde se entra na rede a partir de um ponto já perguntado: [o trecho, o ponto nele].
var _entries: Dictionary[Vector2, Array] = {}


static func create(center: CenterPlan, field: FieldPlan) -> CenterWays:
	var ways := CenterWays.new()
	ways._center = center
	for line: PackedVector2Array in field.street_lines():
		for i: int in line.size() - 1:
			ways._open(ways._node(line[i]), ways._node(line[i + 1]))
	var gates: Array[Vector2] = []
	for exit: CenterPlan.Exit in center.exits:
		gates.append(_flat(exit.gate.origin))
		# O portão pode estar na beira da rua de um quarteirão.
		if ways._gap_to_net(gates[-1]) < CityLayout.STREET_WIDTH:
			ways._hook(gates[-1])
	for road: FieldPlan.Road in field.roads:
		if not gates.has(road.to):  # a rua da praça ao portão é a do CenterPlan
			var at_gate := gates.filter(func(gate: Vector2) -> bool: return gate.distance_to(road.from) < 2.0)
			ways._open(ways._node(at_gate[0]) if not at_gate.is_empty() else ways._hook(road.from), ways._hook(road.to))
	ways._open_center()
	return ways


## O caminho a pé de um ponto até uma porta (a origem no chão, o +Z para fora): o próprio
## ponto, a rede e a porta.
func between(from: Vector3, door: Transform3D) -> PackedVector3Array:
	var out := Vector3(door.basis.z.x, 0.0, door.basis.z.z).normalized()
	var front := _flat(door.origin + out * FRONT)
	var points := PackedVector2Array([_flat(from)])
	# Dois lugares da praça: reto, sem ir até a volta.
	if maxf(points[0].length(), front.length()) > CenterPlan.ARCH_RADIUS:
		points.append_array(_through_net(points[0], front))
	points.append(front)
	var result := PackedVector3Array()
	for p: Vector2 in _without_middles(points):
		result.append(Vector3(p.x, 0.0, p.y))
	result.append(door.origin)
	return result


## Quanto se anda por ele (m).
func walk(from: Vector3, door: Transform3D) -> float:
	var points := between(from, door)
	var total := 0.0
	for i: int in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	return total


# --- A rede --------------------------------------------------------------------

## A volta da fonte, os caminhos que saem dela e os atalhos.
func _open_center() -> void:
	for i: int in LOOP_STEPS:
		_open(_node(Heightfield.direction_of(TAU * i / LOOP_STEPS) * CenterPlan.LOOP_RADIUS),
				_node(Heightfield.direction_of(TAU * (i + 1) / LOOP_STEPS) * CenterPlan.LOOP_RADIUS))
	var corners: Array[Vector2] = []
	for lane: CenterPlan.Lane in _center.lanes:
		var from := _flat(lane.from)
		var to := _flat(lane.to)
		if is_equal_approx(from.length(), CenterPlan.LOOP_RADIUS):
			var corner := from.normalized() * SHORTCUT_RADIUS
			_open(_hook(from), _node(corner))
			corners.append(corner)
			from = corner
		_open(_node(from), _node(to))
	corners.sort_custom(func(a: Vector2, b: Vector2) -> bool: return Heightfield.angle_of(a) < Heightfield.angle_of(b))
	for i: int in corners.size():
		_open(_node(corners[i - 1]), _node(corners[i]))


## O nó deste ponto, criado na primeira vez.
func _node(p: Vector2) -> int:
	var key := Vector2i((p * 100.0).round())
	if not _ids.has(key):
		_ids[key] = _net.get_available_point_id()
		_net.add_point(_ids[key], p)
	return _ids[key]


func _open(a: int, b: int) -> void:
	if a != b and not _net.are_points_connected(a, b):
		_net.connect_points(a, b)
		_edges.append(Vector2i(a, b))


## O nó deste ponto, ligado ao caminho mais perto que já existe.
func _hook(p: Vector2) -> int:
	var edge := _nearest_edge(p)
	var foot := _node(_foot(p, edge))
	if foot != edge.x and foot != edge.y:
		_net.disconnect_points(edge.x, edge.y)
		_edges.erase(edge)
		_open(edge.x, foot)
		_open(foot, edge.y)
	_open(foot, _node(p))
	return _node(p)


func _gap_to_net(p: Vector2) -> float:
	return INF if _edges.is_empty() else p.distance_to(_foot(p, _nearest_edge(p)))


func _foot(p: Vector2, edge: Vector2i) -> Vector2:
	return Geometry2D.get_closest_point_to_segment(p, _net.get_point_position(edge.x), _net.get_point_position(edge.y))


## O caminho mais perto de um ponto.
func _nearest_edge(p: Vector2) -> Vector2i:
	var best := _edges[0]
	var best_gap := INF
	for edge: Vector2i in _edges:
		var gap := p.distance_squared_to(_foot(p, edge))
		if gap < best_gap:
			best_gap = gap
			best = edge
	return best


# --- A pergunta ----------------------------------------------------------------

## Os pontos da rede entre dois pontos quaisquer, sem eles.
func _through_net(from: Vector2, to: Vector2) -> PackedVector2Array:
	var start := _entry(from)
	var finish := _entry(to)
	if start[0] == finish[0]:
		return PackedVector2Array([start[1], finish[1]])
	# Os dois pés entram na rede só durante a pergunta.
	var ends: Array[int] = []
	for entry: Array in [start, finish]:
		var id := _net.get_available_point_id()
		_net.add_point(id, entry[1])
		_net.connect_points(id, entry[0].x)
		_net.connect_points(id, entry[0].y)
		ends.append(id)
	var points := _net.get_point_path(ends[0], ends[1])
	for id: int in ends:
		_net.remove_point(id)
	return points


## Por onde se entra na rede: o caminho mais perto. A casa ou a árvore que estiver no meio é
## o CityRouteGuide que contorna.
func _entry(p: Vector2) -> Array:
	if not _entries.has(p):
		var edge := _nearest_edge(p)
		_entries[p] = [edge, _foot(p, edge)]
	return _entries[p]


## Tira os pontos repetidos e os do meio de uma reta.
static func _without_middles(points: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p: Vector2 in points:
		if not result.is_empty() and result[-1].distance_to(p) < 0.05:
			continue
		if result.size() >= 2 and (result[-1] - result[-2]).normalized().dot((p - result[-1]).normalized()) > 0.99999:
			result[-1] = p
		else:
			result.append(p)
	return result


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)
