class_name FieldPlan
extends RefCounted
## A PLANTA DO CAMPO (Fase 28.3): só contas, nenhum nó. Entram os quarteirões de cada
## ponta e os lugares que já têm chão próprio; saem as ruas, a altura do chão, a neve e a
## borda do mundo. Quem desenha é o Field.
##
## Os pontos são Vector2(x, z) do mundo (norte = -Z), como no Heightfield.
##
## De dentro para fora, em qualquer rumo:
##   o campo plano, com as ruas e os quarteirões;
##   a MATA fechada, com a parede invisível dentro dela (wall_at), a WALL_GAP m ou mais do
##   último quarteirão;
##   as COLINAS, mais altas que os olhos de quem está no ponto mais alto a que se chega:
##   por isso ninguém vê o fim do mundo.
## Atrás de uma montanha, as colinas começam no fim dela.

## Da parede ao quarteirão mais perto, no mínimo (m), e até onde ela vem sem quarteirões.
const WALL_GAP: float = 45.0
const WALL_MIN: float = 150.0
## O quanto a mata fechada entra para dentro da parede, e passa dela (m).
const WOOD_INSIDE: float = 16.0
const WOOD_OUTSIDE: float = 40.0
## Quantos pontos tem a borda, em volta.
const STEPS: int = 180
## O quanto a borda anda para dentro, no máximo, a cada volta de 1 rad (fração do raio):
## um bairro grande não vira um corredor.
const WALL_TAPER: float = 1.2
## As colinas: começam tanto antes da parede, sobem até a crista e acabam atrás dela (m).
const HILL_BEFORE: float = 20.0
const HILL_CREST: float = 140.0
const HILL_END: float = 180.0
const HILL_HEIGHT: float = 47.0
const HILL_WAVES: float = 6.0
## Perto da montanha, as colinas recuam para trás dela. De quantos graus até quantos, para
## fora da beirada dela, isso acaba.
const HILL_TURN: Vector2 = Vector2(-7.0, 8.0)
## A ENCOSTA dos lados de um lugar próprio: até onde sobe, até onde desce e a altura (m).
const SHELTER_CREST: float = 42.0
const SHELTER_END: float = 86.0
const SHELTER_HEIGHT: float = 13.0
## Quem está dentro do lugar vê só os pinheiros dela até esta distância (m).
const SHELTER_WOOD: float = 48.0
## O chão desenhado fica este tanto abaixo do asfalto, que está em 0.
const SINK: float = 0.02
## Até onde a neve de um lugar nevado se espalha pelo campo (m).
const SNOW_REACH: float = 38.0
## A volta de asfalto de um quarteirão, do meio dele até fora da rua (m).
const SQUARE_HALF: float = CityLayout.BLOCK_SIZE / 2.0 + CityLayout.STREET_WIDTH
const ROAD_HALF: float = CenterPlan.STREET_HALF
## Quem anda na beira do jardim do centro passa a este tanto da fonte (m): por fora dos
## muros dele, que acabam antes do portão.
const GARDEN_WALK: float = CenterPlan.GATE_RADIUS + 0.8
## Em quantos trechos se divide o meio de uma rua que contorna o jardim.
const GARDEN_STEPS: int = 8


## UMA RUA reta entre a praça, um portão e os quarteirões.
class Road extends RefCounted:
	var from: Vector2
	var to: Vector2

	func distance_to(p: Vector2) -> float:
		return p.distance_to(Geometry2D.get_closest_point_to_segment(p, from, to))


## Os quarteirões, com a praça em (0, 0).
var blocks: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
var roads: Array[Road] = []
## O asfalto em volta dos quarteirões, em polígonos. A chave é o pedaço, numa grade de meio em
## meio quarteirão (par = o quarteirão, ímpar = a rua): dois vizinhos dividem a rua do meio, e
## ela entra uma vez só. A menos de 62 m da fonte é o jardim do centro: nenhuma rua de
## quarteirão entra nele (28.4), e o polígono acaba na volta dele.
var streets: Dictionary[Vector2i, Array] = {}
## O chão que outro nó desenha: os lugares próprios.
var places: Array[Rect2] = []
## O chão livre em frente a eles, até a praça.
var yards: Array[Rect2] = []
## A montanha (null = nenhuma).
var mountain: Heightfield
var center: CenterPlan

## Os raios em volta (m), a partir do norte: a parede e onde a colina começa.
var _wall: PackedFloat32Array
var _hill: PackedFloat32Array
var _wall_line: PackedVector2Array


## "tips": para cada saída de "for_center", na mesma ordem, os bairros dela: as células dos
## quarteirões de cada um. Cada bairro tem as ligações dele até o portão, sem olhar os outros:
## o primeiro jogo de um não tira a rua que já servia o vizinho (28.3.1).
static func create(for_center: CenterPlan, tips: Array[Array], own_places: Array[Rect2] = [],
		own_yards: Array[Rect2] = [], behind: Heightfield = null) -> FieldPlan:
	var plan := FieldPlan.new()
	plan.center = for_center
	plan.places = own_places
	plan.yards = own_yards
	for i: int in for_center.exits.size():
		var gate := Vector2(for_center.exits[i].gate.origin.x, for_center.exits[i].gate.origin.z)
		# O caminho até um lugar próprio é dele.
		if own_places.any(func(place: Rect2) -> bool: return place.grow(1.0).has_point(gate)):
			continue
		plan._open_road(gate * (SQUARE_HALF - 2.0) / maxf(absf(gate.x), absf(gate.y)), gate)
		for cells: Array in tips[i]:
			plan._reach_blocks(gate, cells)
	plan._cut_roads()
	plan._lay_streets()
	plan.set_mountain(behind)
	return plan


## A montanha atrás dos lugares: a borda do mundo se refaz com ela. As ruas não mudam.
func set_mountain(behind: Heightfield) -> void:
	mountain = behind
	_draw_edge()


# --- As ruas -----------------------------------------------------------------

func _open_road(from: Vector2, to: Vector2) -> void:
	if roads.any(func(other: Road) -> bool: return other.from == from and other.to == to):
		return  # dois bairros com a mesma ligação
	var road := Road.new()
	road.from = from
	road.to = to
	roads.append(road)


## Liga o portão a todos os quarteirões de um bairro, sempre pelo trecho mais curto que falta.
func _reach_blocks(gate: Vector2, cells: Array) -> void:
	var nearest: Dictionary[Vector2i, Rect2] = {}
	for cell: Vector2i in cells:
		blocks[cell] = true
		nearest[cell] = Rect2(gate, Vector2.ZERO)
	while not nearest.is_empty():
		var next: Vector2i = nearest.keys()[0]
		for cell: Vector2i in nearest:
			if _gap(square(cell), nearest[cell]) < _gap(square(next), nearest[next]):
				next = cell
		var here := square(next)
		if _gap(here, nearest[next]) > 0.0:
			var from := _facing_point(nearest[next], here)
			var to := _facing_point(here, nearest[next])
			var ahead := (to - from).normalized()
			_open_road(from - ahead, to + ahead)
		nearest.erase(next)
		for cell: Vector2i in nearest:
			if _gap(square(cell), here) < _gap(square(cell), nearest[cell]):
				nearest[cell] = here


## Uma ligação que passaria por dentro do quarteirão de outro bairro para na rua dele, que
## já dá a volta.
func _cut_roads() -> void:
	var whole := roads.duplicate()
	roads.clear()
	for road: Road in whole:
		var lines: Array[PackedVector2Array] = [PackedVector2Array([road.from, road.to])]
		var ahead := (road.to - road.from).normalized()
		for cell: Vector2i in blocks:
			if cell == Vector2i.ZERO or Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([road.from, road.to]),
					_corners(square(cell).grow(-CityLayout.STREET_WIDTH))).is_empty():
				continue
			var left: Array[PackedVector2Array] = []
			for line: PackedVector2Array in lines:
				left.append_array(Geometry2D.clip_polyline_with_polygon(line, _corners(square(cell).grow(-1.0))))
			lines = left
		for line: PackedVector2Array in lines:
			if line[0].distance_to(line[-1]) > 2.0:
				_open_road(line[0] if (line[-1] - line[0]).dot(ahead) > 0.0 else line[-1],
						line[-1] if (line[-1] - line[0]).dot(ahead) > 0.0 else line[0])


static func _corners(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])


func _lay_streets() -> void:
	var garden := PackedVector2Array()
	for i: int in STEPS:
		garden.append(Heightfield.direction_of(TAU * i / STEPS) * CenterPlan.GATE_RADIUS)
	for cell: Vector2i in blocks:
		for x: int in range(-1, 2):
			for z: int in range(-1, 2):
				var part := cell * 2 + Vector2i(x, z)
				if (x == 0 and z == 0) or streets.has(part):
					continue
				var half := Vector2(CityLayout.BLOCK_SIZE if x == 0 else CityLayout.STREET_WIDTH,
						CityLayout.BLOCK_SIZE if z == 0 else CityLayout.STREET_WIDTH) / 2.0
				var middle := Vector2(part) * CityLayout.BLOCK_PITCH / 2.0
				var whole := PackedVector2Array([middle - half, middle + Vector2(half.x, -half.y),
						middle + half, middle + Vector2(-half.x, half.y)])
				# A praça de hoje fica no meio do jardim, com a rua dela inteira.
				if cell == Vector2i.ZERO or middle.length() - half.length() > CenterPlan.GATE_RADIUS:
					streets[part] = [whole]
					continue
				streets[part] = Geometry2D.clip_polygons(whole, garden).map(func(shape: PackedVector2Array) -> PackedVector2Array:
					# Sempre na mesma volta: quem desenha sabe que lado é o de fora.
					if Geometry2D.is_polygon_clockwise(shape) != Geometry2D.is_polygon_clockwise(whole):
						shape.reverse()
					return shape)


## O meio das ruas em volta dos quarteirões, uma linha por lado, sem as da praça. Onde a rua
## entraria no jardim do centro, a linha passa pela beira dele.
func street_lines() -> Array[PackedVector2Array]:
	var lines: Dictionary[Vector2i, PackedVector2Array] = {}
	for cell: Vector2i in blocks:
		if cell == Vector2i.ZERO:
			continue
		for side: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var part := cell * 2 + side
			if lines.has(part):
				continue
			var middle := Vector2(part) * CityLayout.BLOCK_PITCH / 2.0
			var ahead := Vector2(side).orthogonal().abs() * CityLayout.BLOCK_PITCH / 2.0
			var nearest := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, middle - ahead, middle + ahead)
			var count := GARDEN_STEPS if nearest.length() < GARDEN_WALK else 1
			var line := PackedVector2Array()
			for i: int in count + 1:
				var p := middle + ahead * (2.0 * i / count - 1.0)
				line.append(p if p.length() >= GARDEN_WALK else p.normalized() * GARDEN_WALK)
			lines[part] = line
	return lines.values()


## O quarteirão com a rua inteira em volta.
static func square(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell) * CityLayout.BLOCK_PITCH, Vector2.ZERO).grow(SQUARE_HALF)


static func _gap(a: Rect2, b: Rect2) -> float:
	return _facing_point(a, b).distance_to(_facing_point(b, a))


## O ponto de "a" mais perto de "b"; se eles se olham de frente, o do meio do trecho comum.
static func _facing_point(a: Rect2, b: Rect2) -> Vector2:
	var result := Vector2.ZERO
	for axis: int in 2:
		var low := maxf(a.position[axis], b.position[axis])
		var high := minf(a.end[axis], b.end[axis])
		result[axis] = clampf((low + high) / 2.0, a.position[axis], a.end[axis])
	return result


## Quanto falta até o quarteirão mais perto (sem a rua dele). Só enxerga até ~40 m.
func block_gap(p: Vector2) -> float:
	var home := Vector2i((p / CityLayout.BLOCK_PITCH).round())
	var nearest := INF
	for x: int in range(home.x - 1, home.x + 2):
		for z: int in range(home.y - 1, home.y + 2):
			if blocks.has(Vector2i(x, z)):
				var away := (p - Vector2(x, z) * CityLayout.BLOCK_PITCH).abs() - Vector2.ONE * CityLayout.BLOCK_SIZE / 2.0
				nearest = minf(nearest, away.max(Vector2.ZERO).length())
	return nearest


## Quanto falta até o asfalto mais perto (0 = em cima dele).
func street_gap(p: Vector2) -> float:
	# O asfalto dos quarteirões não entra no jardim do centro; o da praça de hoje é à parte.
	var nearest := maxf(maxf(block_gap(p) - CityLayout.STREET_WIDTH, CenterPlan.GATE_RADIUS - p.length()), 0.0)
	nearest = minf(nearest, (p.abs() - Vector2.ONE * SQUARE_HALF).max(Vector2.ZERO).length())
	for road: Road in roads:
		nearest = minf(nearest, maxf(road.distance_to(p) - ROAD_HALF, 0.0))
	return nearest


# --- A borda -----------------------------------------------------------------

func _draw_edge() -> void:
	_wall_line.clear()
	# Cada quarteirão pede um círculo em volta dele: da quina, mais a folga.
	var reach := CityLayout.BLOCK_SIZE / sqrt(2.0) + WALL_GAP + 3.0
	var needed := PackedFloat32Array()
	needed.resize(STEPS)
	for cell: Vector2i in blocks:
		var middle := Vector2(cell) * CityLayout.BLOCK_PITCH
		for i: int in STEPS:
			var ahead := Heightfield.direction_of(TAU * i / STEPS)
			var aside := middle.cross(ahead)
			if absf(aside) < reach:
				needed[i] = maxf(needed[i], middle.dot(ahead) + sqrt(reach * reach - aside * aside))
	_wall = needed.duplicate()
	var keep := 1.0 - WALL_TAPER * TAU / STEPS
	for way: int in [1, -1]:
		for i: int in STEPS * 2:
			var at := posmod(i * way, STEPS)
			_wall[at] = maxf(maxf(_wall[at], WALL_MIN), _wall[posmod(at - way, STEPS)] * keep)
	# Sem quinas: cada ponto vai para a média dos vizinhos, sem perder a folga.
	for turn: int in 6:
		var last := _wall.duplicate()
		for i: int in STEPS:
			_wall[i] = maxf(needed[i], (last[i - 1] + last[i] * 2.0 + last[(i + 1) % STEPS]) / 4.0)

	_hill = _wall.duplicate()
	for i: int in STEPS:
		var angle := TAU * i / STEPS
		var aside := _past_mountain(angle)
		var behind := 1.0 - smoothstep(HILL_TURN.x, HILL_TURN.y, aside)
		_hill[i] -= HILL_BEFORE
		if behind > 0.0:
			_hill[i] = lerpf(_hill[i], maxf(_hill[i], mountain.outer_radius - 10.0), behind)
		# A parede não sobe a montanha, a não ser que um quarteirão precise.
		if aside < 0.0:
			var ahead := Heightfield.direction_of(angle).abs()
			_wall[i] = maxf(needed[i], minf(_wall[i], (mountain.half - 6.0) / maxf(ahead.x, ahead.y)))
	for i: int in STEPS + 1:
		_wall_line.append(Heightfield.direction_of(TAU * i / STEPS) * _wall[i % STEPS])


## Quantos graus este rumo passa da beirada da montanha (negativo = nela).
func _past_mountain(angle: float) -> float:
	if mountain == null:
		return INF
	return rad_to_deg(absf(wrapf(angle - mountain.wedge_center, -PI, PI)) - mountain.wedge_half)


static func _around(table: PackedFloat32Array, p: Vector2) -> float:
	var at := Heightfield.angle_of(p) / TAU * STEPS
	var i := int(at) % STEPS
	return lerpf(table[i], table[(i + 1) % STEPS], at - floorf(at))


## A que distância da fonte a parede fica, no rumo de "p".
func wall_at(p: Vector2) -> float:
	return _around(_wall, p)


## A volta inteira da parede, um ponto por rumo.
func edge_line() -> PackedVector2Array:
	return _wall_line.slice(0, STEPS)


## A parede, em linhas abertas: o que cai dentro de um lugar próprio não entra (a mureta
## dele fecha o vão).
func wall_lines() -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = [_wall_line]
	for place: Rect2 in places:
		var inner := place.grow(-2.0)
		var corners := PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end,
				Vector2(inner.position.x, inner.end.y)])
		var left: Array[PackedVector2Array] = []
		for line: PackedVector2Array in lines:
			left.append_array(Geometry2D.clip_polyline_with_polygon(line, corners))
		lines = left
	return lines


## Quanto falta até a parede, em qualquer direção (m).
func wall_gap(p: Vector2) -> float:
	var nearest := INF
	# Só os trechos dos rumos perto do dele: a parede dá uma volta só.
	var home := roundi(Heightfield.angle_of(p) / TAU * STEPS)
	for i: int in range(home - 12, home + 12):
		var at := posmod(i, STEPS)
		nearest = minf(nearest, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, _wall_line[at], _wall_line[at + 1])))
	return sqrt(nearest)


## O raio de fora de tudo (m).
func reach() -> float:
	var farthest := 0.0
	for radius: float in _hill:
		farthest = maxf(farthest, radius)
	return farthest + HILL_END


## O chão ainda é do campo, ou já passou do fim das colinas?
func holds(p: Vector2) -> bool:
	return p.length() < _around(_hill, p) + HILL_END


# --- O chão ------------------------------------------------------------------

## A altura do campo (m), sem a montanha.
func height_at(p: Vector2) -> float:
	var away := p.length() - _around(_hill, p)
	var height := 0.0
	if away > 0.0:
		var waves := sin(p.x * 0.021 + 1.3) * cos(p.y * 0.017) + 0.5 * sin(p.x * 0.047 - p.y * 0.039)
		height = (HILL_HEIGHT + HILL_WAVES * waves / 1.5) * smoothstep(0.0, HILL_CREST, away)
	for place: Rect2 in places:
		height += _shelter(place, p)
	return height


## A encosta dos lados de um lugar próprio: esconde o campo de quem está dentro dele, e o
## muro dele de quem está fora. Some antes da frente, do fundo e dos quarteirões.
func _shelter(place: Rect2, p: Vector2) -> float:
	var out := maxf(place.position.x - p.x, p.x - place.end.x)
	if out <= 0.0 or out >= SHELTER_END or p.y <= place.position.y or p.y >= place.end.y:
		return 0.0
	var rise := smoothstep(0.0, SHELTER_CREST, out) * (1.0 - smoothstep(SHELTER_CREST + 8.0, SHELTER_END, out))
	var along := smoothstep(4.0, 34.0, place.end.y - p.y) * smoothstep(6.0, 46.0, p.y - place.position.y)
	var waves := 1.0 + 0.22 * sin(p.y * 0.061 + signf(p.x) * 1.9) + 0.12 * sin(p.y * 0.137 + p.x * 0.05)
	return SHELTER_HEIGHT * rise * along * waves * smoothstep(12.0, 40.0, block_gap(p))


## A montanha desenha o chão neste ponto?
func on_mountain(p: Vector2) -> bool:
	return mountain != null and mountain.square_distance(p) >= 0.0 and mountain.foot_snow(p) >= 0.99


## Onde se pisa: o campo ou, se ela estiver por cima, a montanha.
func ground_at(p: Vector2) -> float:
	var height := height_at(p) - SINK
	return maxf(height, mountain.surface_at(p)) if on_mountain(p) else height


## Outro nó cobre o campo aqui?
func is_covered(p: Vector2) -> bool:
	for place: Rect2 in places:
		if place.grow(-4.0).has_point(p):
			return true
	if not on_mountain(p):
		return false
	var height := height_at(p)
	return height < 0.1 or height < mountain.surface_at(p) - 1.0


## Quanto de neve há (0 a 1): cheia nos lugares nevados e na montanha, sumindo em volta. A
## borda torta é do desenho (field.gdshader).
func snow_at(p: Vector2) -> float:
	var away := INF
	for rect: Rect2 in places + yards:
		away = minf(away, p.distance_to(p.clamp(rect.position, rect.end)))
	if mountain != null:
		away = minf(away, maxf(maxf(-mountain.square_distance(p), -mountain.edge_distance(p)), p.length() - mountain.outer_radius))
	return (1.0 - smoothstep(0.0, SNOW_REACH, away)) * smoothstep(0.0, 24.0, block_gap(p))
