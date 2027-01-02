class_name CenterWays
extends RefCounted
## POR ONDE SE ANDA NA ESTRELA (Fase 28.4): só contas, nenhum nó. Uma rede pequena de caminhos:
##
##   a volta da fonte e um atalho de um caminho da praça ao vizinho
##   os arcos abertos e as ruas curtas deles, até o portão da ponta (CenterPlan.lanes)
##   dali para fora, as ruas entre os quarteirões da ponta e as de volta deles (FieldPlan)
##
## Ponta sem jogo tem o portão de ferro fechado (28.5): o arco e a rua curta dela não entram na
## rede, e quem pede rota do campo ou do jardim passa só pelos arcos abertos, sem atravessar muro
## nem fachada. Quando um arco abre ou fecha com o hub aberto, set_exit_open() refaz a rede.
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
## A folga para contornar a ponta do muro baixo e o fundo das casas de uma rua curta (m).
const WALL_CLEAR_OUT: float = 1.5
const WALL_CLEAR_SIDE: float = 1.6
const HOUSE_OUT: float = CenterPlan.STREET_HALF + CenterPlan.HOUSE_SETBACK + CenterPlan.FACADE_DEPTH
## Raio seguro por fora das fachadas, dos arcos e da torre da casa (m).
const RING_CLEAR: float = 26.8

var _center: CenterPlan
var _field: FieldPlan
var _open_tips: Dictionary[String, bool] = {}
var _net: AStar2D = AStar2D.new()
var _ids: Dictionary[Vector2i, int] = {}
var _edges: Array[Vector2i] = []
## Trechos de dentro da praça (e de dentro dos arcos): quem está no campo não entra neles por cima
## das fachadas nem da torre.
var _plaza_edges: Dictionary[Vector2i, bool] = {}
## Trechos das ruas curtas fechadas por casas e muro: quem está no campo entra pelo portão.
var _street_edges: Dictionary[Vector2i, CenterPlan.Exit] = {}
var _has_exterior: bool = false
## Por onde se entra na rede a partir de um ponto já perguntado: [o trecho, o ponto nele].
var _entries: Dictionary[Vector2, Array] = {}


## "open_tips": os ids das pontas com o arco aberto. Sem passar (null), valem todas abertas.
static func create(center: CenterPlan, field: FieldPlan, open_tips: Variant = null) -> CenterWays:
	var ways := CenterWays.new()
	ways._center = center
	ways._field = field
	for exit: CenterPlan.Exit in center.exits:
		ways._open_tips[exit.tip.id] = open_tips == null or exit.tip.id in open_tips
	ways._rebuild()
	return ways


## Troca de uma vez quais pontas estão abertas e refaz a rede só se algo mudou.
func set_open_tips(tips: Array[String]) -> void:
	var changed := false
	for exit: CenterPlan.Exit in _center.exits:
		var want := exit.tip.id in tips
		if _open_tips.get(exit.tip.id, false) != want:
			_open_tips[exit.tip.id] = want
			changed = true
	if changed:
		_rebuild()


## Atualiza a rede quando um arco abre ou fecha com o hub aberto (Center.exit_changed).
func set_exit_open(tip_id: String, is_open: bool) -> void:
	if _open_tips.get(tip_id, false) == is_open:
		return
	_open_tips[tip_id] = is_open
	_rebuild()


func is_exit_open(tip_id: String) -> bool:
	return _open_tips.get(tip_id, false)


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

func _rebuild() -> void:
	_net = AStar2D.new()
	_ids.clear()
	_edges.clear()
	_plaza_edges.clear()
	_street_edges.clear()
	_entries.clear()
	for line: PackedVector2Array in _field.street_lines():
		for i: int in line.size() - 1:
			_open(_node(line[i]), _node(line[i + 1]))
	var gates: Array[Vector2] = []
	for exit: CenterPlan.Exit in _center.exits:
		if not _open_tips.get(exit.tip.id, false):
			continue
		gates.append(_flat(exit.gate.origin))
		# O portão pode estar na beira da rua de um quarteirão.
		if _gap_to_net(gates[-1]) < CityLayout.STREET_WIDTH:
			_hook(gates[-1])
	for road: FieldPlan.Road in _field.roads:
		var at_gate := gates.filter(func(gate: Vector2) -> bool: return gate.distance_to(road.from) < 2.0)
		_open(_node(at_gate[0]) if not at_gate.is_empty() else _hook(road.from), _hook(road.to))
	_open_center()
	_has_exterior = _edges.size() > _plaza_edges.size()


## A volta da fonte, os caminhos que saem dela e os atalhos. Ponta fechada fica só com o canto
## de dentro da praça, sem cruzar o arco nem abrir a rua curta.
func _open_center() -> void:
	for i: int in LOOP_STEPS:
		var edge := _open(_node(Heightfield.direction_of(TAU * i / LOOP_STEPS) * CenterPlan.LOOP_RADIUS),
				_node(Heightfield.direction_of(TAU * (i + 1) / LOOP_STEPS) * CenterPlan.LOOP_RADIUS))
		_mark_plaza(edge)
	var corners: Array[Vector2] = []
	for lane: CenterPlan.Lane in _center.lanes:
		var from := _flat(lane.from)
		var to := _flat(lane.to)
		var exit := _exit_of_lane(to)
		var is_open: bool = exit == null or bool(_open_tips.get(exit.tip.id, false))
		if is_equal_approx(from.length(), CenterPlan.LOOP_RADIUS):
			var corner := from.normalized() * SHORTCUT_RADIUS
			_mark_plaza(_hook(from, corner) as Vector2i)
			corners.append(corner)
			if not is_open:
				continue
			from = corner
		elif not is_open:
			continue
		var edge := _open(_node(from), _node(to))
		if edge == Vector2i(-1, -1):
			continue
		if maxf(from.length(), to.length()) <= CenterPlan.ARCH_RADIUS + 0.5:
			_mark_plaza(edge)
		elif exit != null:
			if from.length() < CenterPlan.ARCH_RADIUS:
				_mark_plaza(edge)  # dentro do arco: quem está no campo não entra pelos pilares
			else:
				_street_edges[edge] = exit
	corners.sort_custom(func(a: Vector2, b: Vector2) -> bool: return Heightfield.angle_of(a) < Heightfield.angle_of(b))
	for i: int in corners.size():
		_mark_plaza(_open(_node(corners[i - 1]), _node(corners[i])))


## A saída que este trecho serve (null = torre ou metrô).
func _exit_of_lane(to: Vector2) -> CenterPlan.Exit:
	var dir := to.normalized()
	for exit: CenterPlan.Exit in _center.exits:
		if dir.dot(_flat(exit.gate.origin).normalized()) > 0.999:
			return exit
	return null


func _mark_plaza(edge: Vector2i) -> void:
	if edge != Vector2i(-1, -1):
		_plaza_edges[edge] = true


## O nó deste ponto, criado na primeira vez.
func _node(p: Vector2) -> int:
	var key := Vector2i((p * 100.0).round())
	if not _ids.has(key):
		_ids[key] = _net.get_available_point_id()
		_net.add_point(_ids[key], p)
	return _ids[key]


func _open(a: int, b: int) -> Vector2i:
	if a != b and not _net.are_points_connected(a, b):
		_net.connect_points(a, b)
		var edge := Vector2i(a, b)
		_edges.append(edge)
		return edge
	return Vector2i(-1, -1)


## O nó deste ponto, ligado ao caminho mais perto que já existe (e, se "to" for passado, também
## devolve o trecho de "p" até "to").
func _hook(p: Vector2, to: Vector2 = Vector2.INF) -> Variant:
	var edge := _nearest_edge(p)
	var was_plaza := _plaza_edges.has(edge)
	var foot := _node(_foot(p, edge))
	if foot != edge.x and foot != edge.y:
		_net.disconnect_points(edge.x, edge.y)
		_edges.erase(edge)
		_plaza_edges.erase(edge)
		var first := _open(edge.x, foot)
		var second := _open(foot, edge.y)
		if was_plaza:
			_mark_plaza(first)
			_mark_plaza(second)
	var link := _open(foot, _node(p))
	if was_plaza:
		_mark_plaza(link)
	if to != Vector2.INF:
		return _open(_node(p), _node(to))
	return _node(p)


func _gap_to_net(p: Vector2) -> float:
	return INF if _edges.is_empty() else p.distance_to(_foot(p, _nearest_edge(p)))


func _foot(p: Vector2, edge: Vector2i) -> Vector2:
	return Geometry2D.get_closest_point_to_segment(p, _net.get_point_position(edge.x), _net.get_point_position(edge.y))


## O caminho mais perto de um ponto, na rede inteira.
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
	var mid: PackedVector2Array
	if start[0] == finish[0]:
		mid = PackedVector2Array([start[1], finish[1]])
	else:
		# Os dois pés entram na rede só durante a pergunta.
		var ends: Array[int] = []
		for entry: Array in [start, finish]:
			var id := _net.get_available_point_id()
			_net.add_point(id, entry[1])
			_net.connect_points(id, entry[0].x)
			_net.connect_points(id, entry[0].y)
			ends.append(id)
		mid = _net.get_point_path(ends[0], ends[1])
		for id: int in ends:
			_net.remove_point(id)
	var result := PackedVector2Array()
	if not mid.is_empty():
		result.append_array(_around_walls(from, mid[0]))
		result.append_array(mid)
		result.append_array(_around_walls(mid[-1], to))
	return result


## Por onde se entra na rede: o caminho mais perto que dá para alcançar sem cruzar fachada, portão
## fechado nem muro baixo. Quem está no campo entra pelas ruas de fora ou pelo portão de uma ponta
## aberta. A árvore ou o poste que estiver no meio é o CityRouteGuide que contorna.
func _entry(p: Vector2) -> Array:
	if _entries.has(p):
		return _entries[p]
	var outside := _has_exterior and p.length() > CenterPlan.ARCH_RADIUS and _street_at(p) == null
	var best_edge := _edges[0]
	var best_foot := Vector2.ZERO
	var best_gap := INF
	for edge: Vector2i in _edges:
		if outside and _plaza_edges.has(edge):
			continue
		var spot := _flat((_street_edges[edge] as CenterPlan.Exit).gate.origin) \
				if outside and _street_edges.has(edge) else _foot(p, edge)
		var gap := p.distance_squared_to(spot)
		if gap < best_gap:
			best_gap = gap
			best_edge = edge
			best_foot = spot
	_entries[p] = [best_edge, best_foot]
	return _entries[p]


## A rua curta aberta em que "p" está por dentro (entre as casas e os muros, ou no largo do lugar
## próprio), ou null.
func _street_at(p: Vector2) -> CenterPlan.Exit:
	for exit: CenterPlan.Exit in _center.exits:
		if not _open_tips.get(exit.tip.id, false):
			continue
		var dir := _flat(exit.gate.origin).normalized()
		var along := p.dot(dir)
		var side := absf(p.dot(Vector2(-dir.y, dir.x)))
		var half := CenterPlan.STREET_HALF + 0.8 if not exit.houses.is_empty() else CityLayout.BLOCK_SIZE / 2.0
		if along >= CenterPlan.ARCH_RADIUS - 0.5 and along <= CenterPlan.GATE_RADIUS + 0.5 and side <= half:
			return exit
	return null


## Se a reta de entrada ou saída cruza o anel das fachadas, as casas ou o muro baixo de uma rua
## curta aberta, passa por fora deles.
func _around_walls(a: Vector2, b: Vector2) -> PackedVector2Array:
	if a.distance_to(b) < 0.5:
		return PackedVector2Array()
	var points: Array[Vector2] = []
	if minf(a.length(), b.length()) > CenterPlan.ARCH_RADIUS:
		var closest := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, a, b)
		if closest.length() < RING_CLEAR and closest.length() > 0.1:
			points.append(closest.normalized() * (RING_CLEAR + 1.0))
	for exit: CenterPlan.Exit in _center.exits:
		if exit.walls.is_empty() or not _open_tips.get(exit.tip.id, false):
			continue
		var dir := _flat(exit.gate.origin).normalized()
		var right := Vector2(-dir.y, dir.x)
		for side: float in [-1.0, 1.0]:
			var house_back := dir * 38.0 + right * side * (HOUSE_OUT + 0.4)
			var house_front := dir * (CenterPlan.ARCH_RADIUS + 2.0) + right * side * (HOUSE_OUT + 0.4)
			var house_end := dir * 38.0 + right * side * CenterPlan.WALL_SIDE
			if Geometry2D.segment_intersects_segment(a, b, house_front, house_back) != null \
					or Geometry2D.segment_intersects_segment(a, b, house_end, house_back) != null:
				points.append(dir * 38.8 + right * side * (HOUSE_OUT + 1.4))
			var wall_start := dir * (CenterPlan.WALL_SPAN.x - 1.5) + right * side * CenterPlan.WALL_SIDE
			var wall_end := dir * (CenterPlan.WALL_SPAN.y + 0.5) + right * side * CenterPlan.WALL_SIDE
			if Geometry2D.segment_intersects_segment(a, b, wall_start, wall_end) != null:
				points.append(dir * (CenterPlan.WALL_SPAN.y + WALL_CLEAR_OUT)
						+ right * side * (CenterPlan.WALL_SIDE + WALL_CLEAR_SIDE))
	points.sort_custom(func(p: Vector2, q: Vector2) -> bool: return a.distance_squared_to(p) < a.distance_squared_to(q))
	return PackedVector2Array(points)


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
