class_name CenterStops
extends RefCounted
## AS PARADAS DO CENTRO (Fase 28.8): onde os amigos sentam, conversam em dupla e passeiam em
## volta da fonte. Só contas, nenhum nó: tudo é perguntado ao CenterPlan. Substitui as PlazaStops
## e serve também de FriendPlace para o cachorro (28.10/28.11).
##
## São 18 lugares em 11 paradas, para até 12 amigos ao mesmo tempo (os lugares extras deixam
## sempre assento livre para passear entre um banco e a fonte, e os dois cantos de dupla livres
## para conversas):
##   5 bancos de dois lugares   10 assentos de frente para a fonte (Kind.BENCH, assento 0,44 m);
##   4 lugares na beira da fonte 4 assentos de costas para a água (Kind.BENCH, assento 0,44 m);
##   2 cantos de dupla           4 lugares, dois a dois de frente um para o outro (Kind.PAIR).
##
## O caminho é a volta da praça (CenterPlan.LOOP_RADIUS), com as ligações até cada parada e até
## cada arco aberto (exit_of): quem abre um jogo de uma ponta sai andando pelo arco dela e some
## aos poucos do outro lado, antes de surgir na porta do jogo com as regras da 27.7.

## Quantos amigos no máximo ficam no centro (8 na praça antiga → 12 no centro).
const LIMIT: int = 12
## A volta em torno da fonte: o meio dela e quanto há de livre para cada lado (m). Os 20 cm além
## da faixa de pedra (CenterPlan.LOOP_HALF) deixam desviar do jogador parado bem no meio da volta,
## onde o arredondamento da curva comeria 1 cm da folga do lado de fora.
const WALK_RADIUS: float = CenterPlan.LOOP_RADIUS
const WALK_HALF: float = CenterPlan.LOOP_HALF + 0.2
## O piso do centro que este lugar cobre (m, menor que VillagePlan.PATH_START_Z = 24 m para não
## invadir o largo da vila).
const AREA_HALF: float = 23.0
## Até onde quem abriu um jogo de uma ponta anda, já do lado de fora do arco, antes de sumir (m).
const EXIT_RADIUS: float = 22.0
## A altura do assento dos bancos e da beira da fonte (m; mesma pose de sentar de VillageStops).
const SEAT_HEIGHT: float = 0.44
## Nos bancos: afastamento lateral de cada pessoa, avanço do assento e onde se para em pé (m).
const BENCH_SEAT_X: float = 0.45
const BENCH_SEAT_Z: float = 0.05
const BENCH_FRONT: float = 0.75
## Na beira da fonte: onde se para em pé à frente do lugar (m; fora da borda de 3,1 m + corpo).
const FOUNTAIN_FRONT: float = 0.7
## Entre os dois de um canto de dupla (m), como na vila.
const PAIR_GAP: float = 1.15
## Peças redondas viram tantos quadrados girados, com meia largura nesta fração do raio: assim
## acompanham o círculo sem cantos falsos invadindo a beira da fonte nem os canteiros.
const ROUND_BLOCKS: int = 4
const ROUND_SHARE: float = 0.71
const LOOP_SIDES: int = 48


## Publica o centro como FriendPlace. "is_open(tip_id) -> bool" diz se o arco da ponta está
## aberto (sem passar, considera todos abertos); "category_of(app_id) -> String" traduz o jogo
## na categoria dele (sem passar, não há saída por arco).
static func publish(plan: CenterPlan, is_open: Callable = Callable(), category_of: Callable = Callable()) -> FriendPlace:
	var place := FriendPlace.new()
	place.limit = LIMIT
	place.ground = CityDecor.PLAZA_TOP
	place.areas = [Rect2(-AREA_HALF, -AREA_HALF, AREA_HALF * 2.0, AREA_HALF * 2.0)]
	place.half_width = WALK_HALF
	place.is_loop = true
	place.path = Curve3D.new()
	for i: int in LOOP_SIDES + 1:
		place.path.add_point(_around(TAU * i / LOOP_SIDES, WALK_RADIUS))
	place.reach = Vector2(0.0, place.path.get_baked_length())
	_add_blocks(place, plan)
	_add_stops(place, plan)
	if category_of.is_valid():
		place.exit_of = _exit_for.bind(plan, is_open, category_of, place.ground)
	return place


## O ponto de saída além do arco desta ponta, no piso da praça (Vector3.INF se não existe).
static func exit_spot(plan: CenterPlan, tip_id: String, ground: float = CityDecor.PLAZA_TOP) -> Vector3:
	for exit: CenterPlan.Exit in plan.exits:
		if exit.tip.id == tip_id:
			return CenterPlan.facing(exit.tip.heading, EXIT_RADIUS).origin + Vector3.UP * ground
	return Vector3.INF


static func _add_blocks(place: FriendPlace, plan: CenterPlan) -> void:
	for piece: CenterPlan.Piece in plan.pieces():
		if piece.distance_to(Vector3.ZERO) > AREA_HALF:
			continue
		if piece.radius > 0.0:
			for i: int in ROUND_BLOCKS:
				var turned := Transform3D(Basis(Vector3.UP, i * PI / 2.0 / ROUND_BLOCKS), piece.place.origin)
				place.blocks.append([turned.affine_inverse(), Vector2.ONE * piece.radius * ROUND_SHARE])
		else:
			place.blocks.append_array(piece.blocks())


static func _add_stops(place: FriendPlace, plan: CenterPlan) -> void:
	var lift := Vector3.UP * place.ground
	for bench: CenterPlan.Piece in plan.benches:
		var base := Transform3D(bench.place.basis, bench.place.origin + lift)
		var offsets: Array[Transform3D] = []
		for x: float in [-BENCH_SEAT_X, BENCH_SEAT_X]:
			offsets.append(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, BENCH_SEAT_Z)))
		var stop := FriendPlace.Stop.create(FriendPlace.Kind.BENCH, base, offsets)
		stop.seat = SEAT_HEIGHT
		for i: int in stop.spots.size():
			stop.entries[i] = base * Vector3(offsets[i].origin.x, 0.0, BENCH_FRONT)
		place.stops.append(stop)
	for seat: Transform3D in plan.fountain_seats:
		var base := Transform3D(seat.basis, seat.origin + lift)
		var stop := FriendPlace.Stop.create(FriendPlace.Kind.BENCH, base, [Transform3D.IDENTITY])
		stop.seat = SEAT_HEIGHT
		stop.entries[0] = base * Vector3(0.0, 0.0, FOUNTAIN_FRONT)
		place.stops.append(stop)
	for pair: Transform3D in plan.pair_spots:
		var base := Transform3D(pair.basis, pair.origin + lift)
		var offsets: Array[Transform3D] = []
		for side: float in [-1.0, 1.0]:
			offsets.append(Transform3D(Basis(Vector3.UP, -side * PI / 2.0), Vector3(side * PAIR_GAP / 2.0, 0.0, 0.0)))
		place.stops.append(FriendPlace.Stop.create(FriendPlace.Kind.PAIR, base, offsets))


## Por qual arco sai quem abriu este jogo (Vector3.INF se o arco está fechado ou sem ponta).
static func _exit_for(app_id: int, plan: CenterPlan, is_open: Callable, category_of: Callable, ground: float) -> Vector3:
	if app_id <= 0:
		return Vector3.INF
	var category: String = category_of.call(app_id)
	for exit: CenterPlan.Exit in plan.exits:
		if category in exit.tip.categories:
			if is_open.is_valid() and not is_open.call(exit.tip.id):
				return Vector3.INF
			return CenterPlan.facing(exit.tip.heading, EXIT_RADIUS).origin + Vector3.UP * ground
	return Vector3.INF


## Um ponto da roda, a partir do norte.
static func _around(angle: float, radius: float) -> Vector3:
	return Vector3(sin(angle) * radius, 0.0, -cos(angle) * radius)
