class_name VillagePlan
extends RefCounted
## A PLANTA DA VILA (Fase 26.1): só contas, nenhum nó. Entram o lugar do bairro
## (PlaceSpec) e a borda da cidade; saem o portão, o caminho, os lugares das
## casas, o castelo e o começo da trilha. A mesma entrada dá sempre a mesma
## planta, e a vila tem sempre a mesma forma: quando a cidade cresce, ela só vai
## mais para o norte.
##
## Tudo o que precisa saber onde as coisas da vila ficam pergunta aqui: a
## construção, o mapa, a rota, a busca e os testes.
##
## Vista de cima (norte em cima, a cidade embaixo):
##
##            montanha
##        ------ | ------   trail_start (a trilha começa aqui)
##          [ castelo ]     o caminho passa por dentro dele
##          []  /  []
##         []  (  []        24 casas, 12 de cada lado, de frente para o caminho
##          []  \  []
##     ====[ portão ]====   a mureta (a borda da cidade)
##               |          o largo do portão (a coluna do norte, SectorLayout)
##             praça
##
## Uso:
##   var plan := VillagePlan.create(profile.place, half)
##   plan.houses[0].front()                  # a frente da casa mais perto do portão
##   plan.path.sample_baked(plan.gate.offset)  # o caminho, no portão

## A faixa do caminho que fica livre de casas (m).
const PATH_WIDTH: float = 7.0
## O caminho começa na beira do quarteirão ao norte da praça.
const PATH_START_Z: float = -(CityLayout.BLOCK_SIZE / 2.0 + CityLayout.STREET_WIDTH)
## A largura da vila, de leste a oeste (as casas e a mata dos lados).
const AREA_WIDTH: float = 128.0
## O chão do portão (duas torres baixas) e o do castelo, com os telhados.
const GATE_SIZE: Vector2 = Vector2(18.0, 6.0)
const CASTLE_SIZE: Vector2 = Vector2(30.0, 20.0)
## Do fundo do castelo até o começo da trilha.
const CASTLE_BACK_GAP: float = 6.0
## O espaço aberto antes da primeira casa e o pátio na frente do castelo.
const GATE_YARD: float = 4.0
const CASTLE_YARD: float = 9.0
## As paredes das casas, em módulos de 2 m das peças do kit: x = a frente, y = o fundo.
const HOUSE_SIZES: Array[Vector2] = [Vector2(6, 8), Vector2(4, 6), Vector2(6, 10), Vector2(8, 10),
		Vector2(6, 6), Vector2(4, 8), Vector2(6, 8), Vector2(8, 12)]
## O telhado passa das paredes este tanto, dos quatro lados.
const EAVES: float = 1.0
## Cada casa recua do caminho até este tanto, e gira até este ângulo: uma rua
## antiga não é uma fila reta.
const MAX_SETBACK: float = 1.4
const MAX_TURN: float = 0.1
## A folga entre duas casas vizinhas: a menor aceita e a maior tentada.
const MIN_GAP: float = 0.6
const MAX_GAP: float = 12.0
const PLACE_STEP: float = 0.5
## Até onde se procura o caminho embaixo de uma casa, para a frente e para trás (m).
const NEARBY: int = 20
const LAYOUT_SEED: int = 2026
## A torre da curva, que se vê da entrada: o chão dela (com o telhado) e em que
## parte do caminho fica, do portão ao castelo.
const TOWER_SIZE: Vector2 = Vector2(6.0, 6.0)
const TOWER_SHARE: float = 0.4
## A segunda fila, só de cenário: a distância até o caminho, o passo entre duas e
## o quanto giram (m e rad). Ela dá miolo à vila, atrás das casas dos jogos.
const BACK_DISTANCE: Vector2 = Vector2(21.0, 27.0)
const BACK_STEP: Vector2 = Vector2(10.0, 16.0)
const BACK_TURN: float = 0.7
## Do fim da segunda fila até o castelo, o campo fica aberto.
const BACK_CLEAR: float = 34.0
## As casas de trás são pequenas.
const BACK_SIZES: Array[Vector2] = [Vector2(4, 8), Vector2(6, 8), Vector2(4, 6)]


## Um pedaço de chão com dono: uma casa, o portão ou o castelo.
class Lot extends RefCounted:
	## O meio do lugar, no chão. O +Z local é a frente.
	var place: Transform3D = Transform3D.IDENTITY
	## x = de um lado ao outro da frente; y = da frente ao fundo. Inclui o telhado.
	var size: Vector2 = Vector2.ZERO
	## A que distância fica no caminho (m, para path.sample_baked).
	var offset: float = 0.0

	## O meio da frente, no chão: onde se chega vindo pelo caminho.
	func front() -> Vector3:
		return place * Vector3(0.0, 0.0, size.y / 2.0)

	## O tamanho das paredes: o lugar sem a beirada do telhado.
	func walls() -> Vector2:
		return size - Vector2.ONE * EAVES * 2.0

	## Os quatro cantos no chão (x, z), com "margin" metros a mais de cada lado.
	func corners(margin: float = 0.0) -> PackedVector2Array:
		var half_size := size / 2.0 + Vector2.ONE * margin
		var result := PackedVector2Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var world := place * Vector3(corner.x * half_size.x, 0.0, corner.y * half_size.y)
			result.append(Vector2(world.x, world.z))
		return result


## O retângulo da vila no chão (x, z), da mureta até a montanha.
var area: Rect2 = Rect2()
## O meio do caminho, no chão: do largo do portão, por dentro do castelo, até a trilha.
var path: Curve3D = Curve3D.new()
## O portão, bem na mureta, com a frente para a cidade.
var gate: Lot = Lot.new()
## Os lugares das casas, do mais perto do portão ao mais perto do castelo.
var houses: Array[Lot] = []
## As casas de cenário da segunda fila.
var back_houses: Array[Lot] = []
## A torre da curva.
var tower: Lot = Lot.new()
## O castelo, com a frente para a vila.
var castle: Lot = Lot.new()
## Onde o caminho acaba e a trilha da montanha começa.
var trail_start: Vector3 = Vector3.ZERO

## O caminho em pontos de 1 em 1 m (x, z), para conferir quem pisa nele.
var _path_points: PackedVector2Array = PackedVector2Array()


## A planta da vila de "place" numa cidade que vai até "half" metros do centro
## (a mureta; CityLayout.half_extent).
static func create(place: PlaceSpec, half: float) -> VillagePlan:
	var plan := VillagePlan.new()
	plan.area = Rect2(-AREA_WIDTH / 2.0, -half - place.depth, AREA_WIDTH, place.depth)
	plan.trail_start = Vector3(0.0, 0.0, -half - place.depth)
	plan._draw_path(place.path_bends, half)
	plan._place_houses(place.house_count)
	plan._place_background()
	return plan


## O caminho: reto no largo, em curva entre as casas e reto de novo dentro do
## castelo, para chegar de frente à trilha.
func _draw_path(bends: PackedVector2Array, half: float) -> void:
	gate.place.origin = Vector3(0.0, 0.0, -half)
	gate.size = GATE_SIZE
	castle.place.origin = trail_start + Vector3(0.0, 0.0, CASTLE_BACK_GAP + CASTLE_SIZE.y / 2.0)
	castle.size = CASTLE_SIZE

	var stops: Array[Vector3] = [Vector3(0.0, 0.0, PATH_START_Z), gate.place.origin]
	for bend: Vector2 in bends:
		stops.append(gate.place.origin.lerp(castle.front(), bend.x) + Vector3(bend.y, 0.0, 0.0))
	stops.append(castle.front())
	stops.append(trail_start)
	path.bake_interval = 0.5
	for i: int in stops.size():
		var before := stops[maxi(i - 1, 0)]
		var after := stops[mini(i + 1, stops.size() - 1)]
		# Nos trechos retos (o largo e o castelo), o caminho entra e sai de frente.
		var is_bend: bool = i > 1 and i < stops.size() - 2
		var heading := (after - before).normalized() if is_bend else Vector3.FORWARD
		path.add_point(stops[i], -heading * before.distance_to(stops[i]) * 0.4,
				heading * after.distance_to(stops[i]) * 0.4)
	gate.offset = path.get_closest_offset(gate.place.origin)
	castle.offset = path.get_closest_offset(castle.place.origin)
	for s: int in ceili(path.get_baked_length()):
		var point := path.sample_baked(s)
		_path_points.append(Vector2(point.x, point.z))


## As casas, metade de cada lado do caminho, em ordem do portão ao castelo.
func _place_houses(count: int) -> void:
	# O sorteio vem inteiro antes: ele não muda com a folga tentada.
	var rng := RandomNumberGenerator.new()
	rng.seed = LAYOUT_SEED
	var sides: Array[Array] = [[], []]
	for i: int in count:
		sides[i % 2].append({"size": HOUSE_SIZES[rng.randi_range(0, HOUSE_SIZES.size() - 1)] + Vector2.ONE * EAVES * 2.0,
				"setback": rng.randf_range(0.0, MAX_SETBACK), "turn": rng.randf_range(-MAX_TURN, MAX_TURN)})
	houses = _spread(sides[0], 1.0) + _spread(sides[1], -1.0)
	houses.sort_custom(func(a: Lot, b: Lot) -> bool: return a.offset < b.offset)
	if houses.size() < count:
		push_warning("VillagePlan: só couberam %d de %d casas" % [houses.size(), count])


## A torre da curva e a segunda fila de casas, no que sobrou atrás da primeira.
func _place_background() -> void:
	var taken: Array[PackedVector2Array] = [gate.corners(), castle.corners()]
	for house: Lot in houses:
		taken.append(house.corners(MIN_GAP))
	tower = _beside_path(lerpf(gate.offset, castle.offset, TOWER_SHARE), 1.0,
			{"size": TOWER_SIZE, "setback": 0.0, "turn": 0.0})
	var away := -tower.place.basis.z
	while not _is_free(tower.corners(), taken):
		tower.place.origin += away * PLACE_STEP
	taken.append(tower.corners(MIN_GAP))

	var rng := RandomNumberGenerator.new()
	rng.seed = LAYOUT_SEED + 1
	for side: float in [1.0, -1.0]:
		var at := gate.offset + BACK_STEP.x
		while at < castle.offset - BACK_CLEAR:
			var distance := rng.randf_range(BACK_DISTANCE.x, BACK_DISTANCE.y)
			var lot := _beside_path(at, side, {"setback": distance - PATH_WIDTH / 2.0, "turn": rng.randf_range(-BACK_TURN, BACK_TURN),
					"size": BACK_SIZES[rng.randi_range(0, BACK_SIZES.size() - 1)] + Vector2.ONE * EAVES * 2.0})
			if _is_free(lot.corners(MIN_GAP), taken):
				back_houses.append(lot)
				taken.append(lot.corners(MIN_GAP))
			at += rng.randf_range(BACK_STEP.x, BACK_STEP.y)


## A que distância do meio do caminho fica um ponto do chão (x, z). O caminho tem um
## ponto por metro: o erro não passa de uns centímetros longe dele.
func distance_to_path(point: Vector2) -> float:
	var nearest := INF
	for along: Vector2 in _path_points:
		nearest = minf(nearest, point.distance_squared_to(along))
	return sqrt(nearest)


## As casas de um lado (1 = leste, -1 = oeste), com a maior folga em que todas
## cabem: assim elas ocupam o caminho inteiro, e não só o começo.
func _spread(shapes: Array, side: float) -> Array[Lot]:
	var best: Array[Lot] = _line_up(shapes, side, MIN_GAP)
	var low := MIN_GAP
	var high := MAX_GAP
	while best.size() == shapes.size() and high - low > 0.1:
		var gap := (low + high) / 2.0
		var tried: Array[Lot] = _line_up(shapes, side, gap)
		if tried.size() == shapes.size():
			best = tried
			low = gap
		else:
			high = gap
	return best


## Uma fila de casas com pelo menos "gap" metros entre vizinhas. Devolve menos
## casas quando o caminho acaba antes.
func _line_up(shapes: Array, side: float, gap: float) -> Array[Lot]:
	var line: Array[Lot] = []
	var taken: Array[PackedVector2Array] = [gate.corners(), castle.corners()]
	var at := gate.offset + GATE_YARD
	var last := castle.offset - CASTLE_SIZE.y / 2.0 - CASTLE_YARD
	for shape: Dictionary in shapes:
		var width: float = shape["size"].x
		while true:
			if at + width > last:
				return line
			var lot := _beside_path(at + width / 2.0, side, shape)
			if _is_free(lot.corners(gap), taken):
				line.append(lot)
				taken.append(lot.corners())
				at += width
				break
			at += PLACE_STEP
	return line


## O lugar ao lado do caminho, a "offset" metros do começo dele, de frente para
## ele. Por dentro de uma curva, o lugar recua até o caminho ficar livre.
func _beside_path(offset: float, side: float, shape: Dictionary) -> Lot:
	var heading := (path.sample_baked(offset + 1.0) - path.sample_baked(offset - 1.0)).normalized()
	var away := heading.cross(Vector3.UP) * side
	var lot := Lot.new()
	lot.offset = offset
	lot.size = shape["size"]
	lot.place.basis = Basis(Vector3.UP, atan2(-away.x, -away.z) + shape["turn"])
	var distance: float = PATH_WIDTH / 2.0 + shape["setback"] + lot.size.y / 2.0
	lot.place.origin = path.sample_baked(offset) + away * distance
	while _is_on_path(lot):
		lot.place.origin += away * 0.25
	return lot


func _is_on_path(lot: Lot) -> bool:
	var to_lot := lot.place.affine_inverse()
	# Só o pedaço do caminho perto dela: há um ponto por metro.
	var nearby := _path_points.slice(maxi(int(lot.offset) - NEARBY, 0), int(lot.offset) + NEARBY)
	for point: Vector2 in nearby:
		var local := to_lot * Vector3(point.x, 0.0, point.y)
		var outside := Vector2(absf(local.x), absf(local.z)) - lot.size / 2.0
		# 0,2 m de sobra: entre dois pontos de 1 em 1 m, a curva chega mais perto.
		if outside.max(Vector2.ZERO).length() < PATH_WIDTH / 2.0 + 0.2:
			return true
	return false


static func _is_free(corners: PackedVector2Array, taken: Array[PackedVector2Array]) -> bool:
	for other: PackedVector2Array in taken:
		if not Geometry2D.intersect_polygons(corners, other).is_empty():
			return false
	return true
