class_name CenterPlan
extends RefCounted
## A PLANTA DO CENTRO (Fase 28.1): só contas, nenhum nó. Entra o mundo (as cinco pontas do
## WorldProfile) e sai onde fica cada coisa. A biblioteca NÃO entra aqui: é por isso que
## nada do centro anda quando um jogo é instalado, com ou sem horas e em qualquer qualidade.
##
## Quem precisa saber onde algo fica pergunta a ela: a construção, a torre, o mapa, a rota,
## as paradas dos amigos, o campo e os testes.
##
## Vista de cima (norte em cima):
##
##                 Vila (0°)
##                 | portão, a 62 m
##                 |
##              []( )[]        ( ) os arcos, a 19,6 m
##   Sobrados ( )     ( ) Mata
##    (288°)  []   o   []      o = a fonte; [] = as 11 fachadas, a 17 m
##       metrô >[]   []
##   Torres   ( )[T]( ) Galpões
##   (216°)    a torre  (144°)
##
## Uso:
##   var plan := CenterPlan.create(Profiles.world())
##   plan.exits[2].arch.place          # onde fica o arco dos Galpões
##   plan.is_on_path(ponto)            # este ponto está no caminho?
##   plan.piece_at(ponto, 1.0)         # o que ocupa este chão, a 1 m ou menos? (null = nada)
##
## Todo lugar tem a origem no chão e o +Z para a frente, como as peças do kit. No centro, a
## frente é o lado da fonte. Os rumos são graus a partir do norte, no sentido do relógio.

enum Kind { FOUNTAIN, FACADE, ARCH, HOUSE, WALL, BENCH, LAMP, TREE, TOWER, METRO }
## A parede da construção. No reboco, o térreo é de pedra ou tijolo.
enum Finish { STONE, BRICK, PLASTER }

## Da fonte até a linha das fachadas (m).
const PLAZA_RADIUS: float = 17.0
## Até onde vai o piso de pedra: por baixo das casas, um passo para fora do fundo delas (m).
const FLOOR_RADIUS: float = 24.0
const FOUNTAIN_RADIUS: float = 3.1
const FOUNTAIN_HEIGHT: float = 1.1
## A volta em torno da fonte: o meio dela, e quanto há de livre para cada lado (m).
const LOOP_RADIUS: float = 6.0
const LOOP_HALF: float = 1.2
## O meio do arco, e o vão dele: largura e altura (m).
const ARCH_RADIUS: float = 19.6
const ARCH_OPENING: Vector2 = Vector2(5.5, 5.7)
## O chão de um pilar, para fora do vão e de fundo (m): o do arco mais largo, o da mata.
const ARCH_PILLAR: Vector2 = Vector2(1.7, 2.4)
## Os portões das pontas, onde os lugares começam. Nunca muda: os 62 m são a borda que a
## cidade em grade tinha com um anel só.
const GATE_RADIUS: float = 62.0
## Metade da largura do caminho livre: na praça e na rua curta (m).
const PLAZA_LANE_HALF: float = 2.0
const STREET_HALF: float = 3.3
## A torre da casa: de frente para o norte, e a altura do chão da sala (m).
const TOWER_HEADING: float = 180.0
const TOWER_RADIUS: float = 22.0
const TOWER_SIZE: float = 6.0
const TOWER_ROOM: float = 30.0
const TOWER_HEIGHT: float = 34.4
## A boca do metrô: a origem é a linha da frente da escada. O chão dela é o do
## MetroEntrance.footprint() (o teste compara os dois).
const METRO_HEADING: float = 252.0
const METRO_RADIUS: float = 15.0
const METRO_RECT: Rect2 = Rect2(-1.4, -2.68, 2.8, 3.28)

## As fachadas de cada vão entre dois arcos, no sentido do relógio a partir do norte, em
## módulos de 2 m: a largura, os andares, se o térreo tem arcada e quanto ela recua da
## linha (m). Num vão cabem 14 m. No do sul, a torre fica no meio, atrás da linha (0 andares
## = só o espaço).
const GAPS: Array[Array] = [
	[[4, 3, false, 0.0], [10, 2, true, 0.0]],
	[[8, 2, true, 0.0], [6, 3, false, 0.0]],
	[[4, 3, false, 0.0], [5.5, 0, false, 0.0], [4, 3, false, 0.0]],
	[[4, 3, false, 0.0], [6, 3, true, 2.5], [4, 2, false, 0.0]],
	[[8, 2, true, 0.0], [6, 3, false, 0.0]],
]
const FACADE_DEPTH: float = 6.0
const FLOOR_HEIGHT: float = 3.0
## O telhado passa das paredes, em altura, no máximo este tanto (m).
const ROOF_HEIGHT: float = 4.0
## Só há telhado de ponta para casa até esta largura, com 6 m de fundo (m).
const GABLE_WIDTH: float = 6.0
## Uma ponta de telhado a cada tantas fachadas. As outras têm o beiral para a praça.
const GABLE_EVERY: int = 3

## A rua curta: de cada lado, uma casa de 4 m e outra de 6 m (o começo e a largura, m), e
## quanto o lado direito anda para fora, para uma porta não ficar de frente para a outra.
const STREET_HOUSES: Array[Vector2] = [Vector2(24.0, 4.0), Vector2(29.5, 6.0)]
const STREET_SHIFT: float = 1.5
const HOUSE_FLOORS: int = 2
## Da beira da rua até a frente das casas (m).
const HOUSE_SETBACK: float = 0.7
## O muro baixo do jardim, do fim das casas ao portão: de onde até onde, a distância do
## meio da rua, a altura e a grossura (m).
const WALL_SPAN: Vector2 = Vector2(39.5, 61.5)
const WALL_SIDE: float = 4.05
const WALL_HEIGHT: float = 0.8
const WALL_THICKNESS: float = 0.45
const STREET_LAMPS: Array[float] = [41.0, 51.0, 60.5]
const STREET_TREES: Array[float] = [43.5, 49.5, 56.0]
const STREET_TREE_SIDE: float = 6.7

## Os móveis da praça, contados do meio de cada vão (x = graus, y = m até a fonte). No vão
## da torre e no do metrô, o meio é caminho: o banco e a árvore vão mais para o lado.
const BENCH_SPOT: Vector2 = Vector2(0.0, 12.4)
const BENCH_ASIDE: float = -19.0
## Um lampião de cada lado de cada arco, fora da copa das árvores.
const LAMP_SPOT: Vector2 = Vector2(24.0, 14.2)
const TREE_SPOT: Vector2 = Vector2(14.0, 12.0)
const TREE_ASIDE: float = 17.0
## O chão do banco de dois lugares e o canteiro da árvore (m).
const BENCH_RECT: Rect2 = Rect2(-0.95, -0.4, 1.9, 0.75)
const PLANTER_RADIUS: float = 1.15
const TRUNK_RADIUS: float = 0.3
const LAMP_RADIUS: float = 0.25
## O raio da copa, para cada metro de altura da árvore.
const CROWN: float = 0.34
## Quem senta na beira da fonte: a distância do meio dela (m). O rumo é o do meio de cada
## vão, menos o da torre: dali se olha a vila.
const SEAT_RADIUS: float = 2.9
## Os cantos de dupla (x = o rumo em graus, y = m até a fonte): dois amigos de frente um
## para o outro, um em cada ponta do X do lugar.
const PAIR_SPOTS: Array[Vector2] = [Vector2(90.0, 10.2), Vector2(306.0, 10.2)]

## A semente do que varia sem mudar o tamanho de nada (parede, sacada, ponta do telhado).
const LOOK_SEED: int = 28


## UMA COISA DE PÉ no centro.
class Piece extends RefCounted:
	var kind: Kind
	## A origem dela no mundo: a mesma da peça do kit (na casa, o meio da frente).
	var place: Transform3D
	## O chão que ela ocupa, no espaço dela (x, z). O arco tem dois: um por pilar.
	var rects: Array[Rect2] = []
	## O chão dela é redondo, com este raio (0 = vale o retângulo).
	var radius: float = 0.0
	var height: float = 0.0
	## Até onde ela chega por cima de quem passa (a copa da árvore; m).
	var crown: float = 0.0

	## Quanto falta até o chão dela (m; 0 = em cima dela).
	func distance_to(point: Vector3) -> float:
		var local := place.affine_inverse() * point
		var flat := Vector2(local.x, local.z)
		if radius > 0.0:
			return maxf(flat.length() - radius, 0.0)
		var nearest := INF
		for rect: Rect2 in rects:
			nearest = minf(nearest, flat.distance_to(flat.clamp(rect.position, rect.end)))
		return nearest

	## O chão dela no formato do FriendPlace.blocks: [o inverso do lugar, a metade do tamanho].
	func blocks() -> Array[Array]:
		var result: Array[Array] = []
		for rect: Rect2 in rects:
			var middle := place * Transform3D(Basis.IDENTITY, Vector3(rect.get_center().x, 0.0, rect.get_center().y))
			result.append([middle.affine_inverse(), rect.size / 2.0])
		return result


## UMA FACHADA da praça, ou uma casa da rua curta. O "place" é o meio da frente.
class Facade extends Piece:
	## A largura da frente e o fundo (m).
	var size: Vector2
	var floors: int
	var has_arcade: bool = false
	var finish: Finish = Finish.STONE
	var has_balcony: bool = false
	## O telhado mostra a ponta (true) ou o beiral (false) para a frente.
	var is_gable: bool = false
	## Para sortear as miudezas dela (a janela acesa, a veneziana, o tom) sempre do mesmo jeito.
	var look_seed: int = 0


## UMA SAÍDA: o arco e o que há até o portão da ponta.
class Exit extends RefCounted:
	var tip: TipSpec
	var arch: Piece
	## O meio do portão, no chão, com o +Z para a fonte.
	var gate: Transform3D
	## A rua curta. Tudo vazio na ponta que já tem lugar próprio: ali o largo é dele. Quem
	## monta só a põe de pé com o arco aberto, mas o chão dela fica guardado do mesmo jeito.
	var houses: Array[Facade] = []
	var walls: Array[Piece] = []
	var lamps: Array[Piece] = []
	var trees: Array[Piece] = []


## UM CAMINHO reto, no chão, com o que há de livre para cada lado do meio (m).
class Lane extends RefCounted:
	var from: Vector3
	var to: Vector3
	var half: float

	## Quanto falta até ele (m; 0 = em cima dele). As pontas são retas.
	func distance_to(point: Vector3) -> float:
		var ahead := (to - from).normalized()
		var offset := point - from
		var along := offset.dot(ahead)
		var past := maxf(maxf(-along, along - from.distance_to(to)), 0.0)
		return Vector2(past, maxf(absf(offset.dot(ahead.cross(Vector3.UP))) - half, 0.0)).length()


var fountain: Piece
## As fachadas, no sentido do relógio a partir do norte.
var facades: Array[Facade] = []
## As saídas, na ordem das pontas do mundo.
var exits: Array[Exit] = []
## A torre da casa (o núcleo). A sala fica a TOWER_ROOM do chão, em cima dele.
var tower: Piece
var metro: Piece
## Os móveis da praça; os das ruas curtas ficam em cada saída.
var benches: Array[Piece] = []
var lamps: Array[Piece] = []
var trees: Array[Piece] = []
## Quem senta na beira da fonte, de costas para a água, e os cantos de dupla.
var fountain_seats: Array[Transform3D] = []
var pair_spots: Array[Transform3D] = []
## Os caminhos que saem da volta: um por saída até o arco e outro até o portão, o da porta
## da torre e o do metrô. A volta é o círculo de LOOP_RADIUS.
var lanes: Array[Lane] = []

var _pieces: Array[Piece] = []


static func create(world: WorldProfile) -> CenterPlan:
	var plan := CenterPlan.new()
	plan.fountain = plan._round(Kind.FOUNTAIN, Transform3D.IDENTITY, FOUNTAIN_RADIUS, FOUNTAIN_HEIGHT)
	plan._place_landmarks()
	for i: int in world.tips.size():
		plan._place_exit(world.tips[i], i, world.place_of(world.tips[i]) == null)
		plan._place_gap(world.tips[i].heading + 180.0 / world.tips.size(), i)
	plan._choose_looks()
	for spot: Vector2 in PAIR_SPOTS:
		plan.pair_spots.append(facing(spot.x, spot.y))
	return plan


## Um lugar a "away" metros da fonte, no rumo "heading" (graus), de frente para ela.
static func facing(heading: float, away: float) -> Transform3D:
	var turn := Basis(Vector3.UP, -deg_to_rad(heading))
	return Transform3D(turn, turn * Vector3(0.0, 0.0, -away))


## Tudo o que está de pé, com as ruas curtas.
func pieces() -> Array[Piece]:
	return _pieces.duplicate()


## Este ponto está no caminho de quem anda pelo centro, ou a "margin" metros dele?
func is_on_path(point: Vector3, margin: float = 0.0) -> bool:
	var flat := Vector3(point.x, 0.0, point.z)
	if absf(flat.length() - LOOP_RADIUS) <= LOOP_HALF + margin:
		return true
	return lanes.any(func(lane: Lane) -> bool: return lane.distance_to(flat) <= margin)


## O que ocupa este chão, a "margin" metros ou menos (null = está livre). Havendo mais de
## uma coisa, a mais perto.
func piece_at(point: Vector3, margin: float = 0.0) -> Piece:
	var found: Piece = null
	var nearest := margin
	for piece: Piece in _pieces:
		var away := piece.distance_to(point)
		if away <= nearest:
			found = piece
			nearest = away
	return found


# --- A conta -------------------------------------------------------------------

func _place_landmarks() -> void:
	var half := TOWER_SIZE / 2.0
	tower = _solid(Piece.new(), Kind.TOWER, facing(TOWER_HEADING, TOWER_RADIUS),
			[Rect2(-half, -half, TOWER_SIZE, TOWER_SIZE)], TOWER_HEIGHT)
	_open_lane(TOWER_HEADING, LOOP_RADIUS, TOWER_RADIUS - half, PLAZA_LANE_HALF)
	metro = _solid(Piece.new(), Kind.METRO, facing(METRO_HEADING, METRO_RADIUS), [METRO_RECT], 3.1)
	_open_lane(METRO_HEADING, LOOP_RADIUS, METRO_RADIUS - METRO_RECT.end.y, LOOP_HALF)


func _place_exit(tip: TipSpec, index: int, has_street: bool) -> void:
	var exit := Exit.new()
	exit.tip = tip
	var opening := ARCH_OPENING.x / 2.0
	exit.arch = _solid(Piece.new(), Kind.ARCH, facing(tip.heading, ARCH_RADIUS),
			[Rect2(-opening - ARCH_PILLAR.x, -ARCH_PILLAR.y / 2.0, ARCH_PILLAR.x, ARCH_PILLAR.y),
			Rect2(opening, -ARCH_PILLAR.y / 2.0, ARCH_PILLAR.x, ARCH_PILLAR.y)], 6.5)
	exit.gate = facing(tip.heading, GATE_RADIUS)
	# A rua só alarga um passo depois dos pilares: dentro do arco, vale a largura da praça.
	var behind := ARCH_RADIUS + ARCH_PILLAR.y / 2.0 + 0.4
	_open_lane(tip.heading, LOOP_RADIUS, behind, PLAZA_LANE_HALF)
	_open_lane(tip.heading, behind, GATE_RADIUS, STREET_HALF)
	exits.append(exit)
	if not has_street:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = LOOK_SEED + 100 + index  # uma semente por rua: mexer numa não muda as outras
	for side: float in [-1.0, 1.0]:
		for spec: Vector2 in STREET_HOUSES:
			var along := spec.x + spec.y / 2.0 + (STREET_SHIFT if side > 0.0 else 0.0)
			# De frente para a rua: um quarto de volta em relação a quem olha a fonte.
			var front := facing(tip.heading, along) * Transform3D(Basis(Vector3.UP, -side * PI / 2.0),
					Vector3(side * (STREET_HALF + HOUSE_SETBACK), 0.0, 0.0))
			exit.houses.append(_facade(Kind.HOUSE, front, spec.y, HOUSE_FLOORS))
		var middle := (WALL_SPAN.x + WALL_SPAN.y) / 2.0
		var length := WALL_SPAN.y - WALL_SPAN.x
		exit.walls.append(_solid(Piece.new(), Kind.WALL, _beside(tip.heading, middle, side * WALL_SIDE),
				[Rect2(-WALL_THICKNESS / 2.0, -length / 2.0, WALL_THICKNESS, length)], WALL_HEIGHT))
		for away: float in STREET_LAMPS:
			exit.lamps.append(_lamp(_beside(tip.heading, away, side * (STREET_HALF + 0.25))))
		for away: float in STREET_TREES:
			exit.trees.append(_tree(_beside(tip.heading, away + rng.randf_range(-1.0, 1.0), side * STREET_TREE_SIDE),
					TRUNK_RADIUS, rng.randf_range(5.5, 7.5)))
	# Vizinhas, e uma de frente para a outra, não têm a mesma parede.
	var finishes: Array = _shuffled([Finish.STONE, Finish.BRICK, Finish.PLASTER, rng.randi_range(0, 2)], rng, func(order: Array) -> bool:
		return order[0] != order[1] and order[2] != order[3] and order[0] != order[2] and order[1] != order[3])
	for i: int in exit.houses.size():
		exit.houses[i].finish = finishes[i]
		exit.houses[i].is_gable = rng.randi_range(1, GABLE_EVERY) == 1
		exit.houses[i].look_seed = rng.randi()


## O vão entre dois arcos: as fachadas lado a lado, encostadas pela frente, e os móveis.
func _place_gap(middle: float, index: int) -> void:
	var wide := func(spec: Array) -> float: return rad_to_deg(2.0 * atan(spec[0] / 2.0 / (PLAZA_RADIUS + spec[3])))
	var row: Array = GAPS[index]
	var at: float = middle - row.reduce(func(sum: float, spec: Array) -> float: return sum + wide.call(spec), 0.0) / 2.0
	for spec: Array in row:
		at += wide.call(spec) / 2.0
		if spec[1] > 0:
			var facade := _facade(Kind.FACADE, facing(at, PLAZA_RADIUS + spec[3]), spec[0], spec[1])
			facade.has_arcade = spec[2]
			facades.append(facade)
		at += wide.call(spec) / 2.0

	var is_way: bool = [TOWER_HEADING, METRO_HEADING].any(func(heading: float) -> bool: return is_equal_approx(heading, middle))
	benches.append(_solid(Piece.new(), Kind.BENCH, facing(middle + (BENCH_ASIDE if is_way else BENCH_SPOT.x), BENCH_SPOT.y),
			[BENCH_RECT], 0.95))
	for side: float in [-1.0, 1.0]:
		lamps.append(_lamp(facing(middle + side * LAMP_SPOT.x, LAMP_SPOT.y)))
	var rng := RandomNumberGenerator.new()
	rng.seed = LOOK_SEED + 200 + index
	trees.append(_tree(facing(middle + (TREE_ASIDE if is_way else TREE_SPOT.x), TREE_SPOT.y), PLANTER_RADIUS, rng.randf_range(5.6, 6.8)))
	if not is_equal_approx(middle, TOWER_HEADING):
		var seat := facing(middle, SEAT_RADIUS)
		fountain_seats.append(seat.rotated_local(Vector3.UP, PI))


## A parede, a sacada e a ponta do telhado das 11 fachadas.
func _choose_looks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = LOOK_SEED
	# Uma volta de paredes: a mesma quantidade de cada, sem duas iguais lado a lado.
	var bag: Array = range(facades.size()).map(func(i: int) -> int: return i % Finish.size())
	bag = _shuffled(bag, rng, func(order: Array) -> bool:
		return range(order.size()).all(func(i: int) -> bool: return order[i] != order[i - 1]))
	for i: int in facades.size():
		facades[i].finish = bag[i]
		facades[i].look_seed = rng.randi()
	# Uma ponta em cada trio de fachadas, entre as que cabem num telhado de ponta.
	for from: int in range(0, facades.size(), GABLE_EVERY):
		var narrow: Array[Facade] = facades.slice(from, from + GABLE_EVERY).filter(func(facade: Facade) -> bool:
			return facade.size.x <= GABLE_WIDTH and not facade.has_arcade)
		if not narrow.is_empty():
			narrow[rng.randi_range(0, narrow.size() - 1)].is_gable = true
	# A sacada fica em cima da arcada. Uma das arcadas, sorteada, não tem.
	var arcades: Array[Facade] = facades.filter(func(facade: Facade) -> bool: return facade.has_arcade)
	for facade: Facade in arcades:
		facade.has_balcony = true
	arcades[rng.randi_range(0, arcades.size() - 1)].has_balcony = false


## Embaralha até a ordem servir. A semente é fixa: o resultado é sempre o mesmo.
static func _shuffled(items: Array, rng: RandomNumberGenerator, is_good: Callable) -> Array:
	while true:
		for i: int in range(items.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var held: Variant = items[i]
			items[i] = items[j]
			items[j] = held
		if is_good.call(items):
			break
	return items


## Um lugar na rua de um rumo: a "away" metros da fonte e "side" para o lado (positivo = à
## direita de quem olha a fonte), de frente para ela.
static func _beside(heading: float, away: float, side: float) -> Transform3D:
	return facing(heading, away).translated_local(Vector3(side, 0.0, 0.0))


func _open_lane(heading: float, from: float, to: float, half: float) -> void:
	var lane := Lane.new()
	lane.from = facing(heading, from).origin
	lane.to = facing(heading, to).origin
	lane.half = half
	lanes.append(lane)


func _facade(kind: Kind, front: Transform3D, width: float, floors: int) -> Facade:
	var facade := Facade.new()
	facade.size = Vector2(width, FACADE_DEPTH)
	facade.floors = floors
	_solid(facade, kind, front, [Rect2(-width / 2.0, -FACADE_DEPTH, width, FACADE_DEPTH)], floors * FLOOR_HEIGHT + ROOF_HEIGHT)
	return facade


func _lamp(place: Transform3D) -> Piece:
	return _round(Kind.LAMP, place, LAMP_RADIUS, 3.6)


func _tree(place: Transform3D, radius: float, height: float) -> Piece:
	var tree := _round(Kind.TREE, place, radius, height)
	tree.crown = height * CROWN
	return tree


func _round(kind: Kind, place: Transform3D, radius: float, height: float) -> Piece:
	var piece := Piece.new()
	piece.radius = radius
	return _solid(piece, kind, place, [Rect2(-radius, -radius, radius * 2.0, radius * 2.0)], height)


func _solid(piece: Piece, kind: Kind, place: Transform3D, rects: Array[Rect2], height: float) -> Piece:
	piece.kind = kind
	piece.place = place
	piece.rects = rects
	piece.height = height
	_pieces.append(piece)
	return piece
