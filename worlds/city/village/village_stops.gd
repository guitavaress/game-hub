class_name VillageStops
extends RefCounted
## AS PARADAS DA VILA (Fase 27.4): onde os amigos sentam, olham o castelo, conversam em dupla e
## ficam em pé. Só contas, nenhum nó: a mesma entrada dá as mesmas paradas. Quem constrói os
## bancos é a Village; quem usa as paradas é quem cuida dos amigos, pelo FriendPlace.
##
## Nada aqui é sorteado, nem muda com a qualidade gráfica: os caixotes, que mudam, é que
## desviam das paradas. Os números de gosto (quantos bancos...) são do PlaceSpec.
##
## Cada parada tem um motivo para estar onde está:
##   banco   na beira do caminho, virado para ele, ao lado de um lampião. Um por trecho: nunca
##           se anda muito sem achar onde sentar;
##   vista   onde nenhuma casa tampa a torre alta do castelo;
##   dupla   na beira, longe das portas, um de frente para o outro;
##   em pé   dois na lareira do salão, e o resto na beira, o mais espalhado possível.

## O banco: o modelo e o tamanho (m; bench_long, em benches.glb), e o tampo acima do chão.
const BENCH: String = "bench_long"
const BENCH_SIZE: Vector3 = Vector3(1.93, 0.9, 0.32)
const BENCH_SEAT: float = 0.44
## Do meio do caminho até o banco: o encosto fica na neve, e os pés de quem senta, na beira da
## pedra (m).
const BENCH_FROM_PATH: float = 3.95
## Do meio do banco até o de cada pessoa, e até onde ela para em pé antes de sentar (m).
const SEAT_X: float = 0.45
const SEAT_FRONT: float = 0.6
## A distância de um lampião em que o banco fica na luz, sem o poste na frente (m).
const LAMP_NEAR: Vector2 = Vector2(1.4, 3.2)

## As outras paradas: as distâncias tentadas até o meio do caminho (m).
const EDGES: Array[float] = [3.7, 4.2, 4.7]
## Entre os dois da dupla (m): perto para conversar, longe para os braços.
const PAIR_GAP: float = 1.15
## Duas pessoas de paradas diferentes nunca ficam mais perto que isto (m).
const APART: float = 1.5
## O que há de livre na frente de quem fica em pé na rua (m).
const VIEW_AHEAD: float = 1.4
## Antes do portão, as paradas vão até aqui dentro do largo (m). Mais para lá fica o metrô.
const YARD_REACH: float = 16.0
## Quantas paradas em pé se escolhem por quadro.
const STANDS_AT_ONCE: int = 9
## O portão e a boca do castelo ficam livres, para os dois lados (m).
const GATE_CLEAR: float = 5.0
const CASTLE_CLEAR: float = 14.0

## A folga até a porta e a frente dela, até um poste e até o caminho da equipe da luz (m).
const DOOR_GAP: float = 2.4
const LAMP_GAP: float = 0.8
const CREW_GAP: float = 0.85
## Onde os amigos ficam na porta do jogo deles (GamePortal), no espaço da porta: os quatro
## primeiros, e a folga até eles (m).
const DOOR_FRIENDS: Array[Vector3] = [Vector3(2.0, 0.0, 1.5), Vector3(-2.0, 0.0, 1.5), Vector3(3.5, 0.0, 1.5), Vector3(-3.5, 0.0, 1.5)]
const FRIEND_GAP: float = 1.0

## AS TAREFAS DOS ROBOZINHOS (27.11). A neve se varre na beira da rua, para fora dela, a cada tanto,
## alternando os lados: fica fora da mão de quem passa. O lampião se limpa do lado dele, a esta
## distância do vidro. Longe de quem para, para um não fechar o outro (m).
const SWEEP_EVERY: float = 8.0
const SWEEP_FROM_PATH: Array[float] = [2.45, 2.15, 2.75]
const SWEEP_TURN: float = 0.5
const DUST_FROM: float = 0.8
## Do meio do lampião até a face que ele limpa (m).
const GLASS_FACE: float = 0.22
const DUST_ANGLES: Array[float] = [PI / 2.0, -PI / 2.0, PI / 3.0, -PI / 3.0, PI / 6.0, -PI / 6.0, 0.0]
const CHORE_GAP: float = 0.4
const CHORE_APART: float = APART

## Os dois da lareira do salão, no espaço do castelo (x, z), virados para o fogo.
const HEARTH: Array[Vector2] = [Vector2(-2.55, 0.6), Vector2(-2.55, -1.4)]
## O alto da torre do farol (no espaço do castelo) e a altura de uma casa com o telhado: a vista
## é boa quando se vê a torre dali para cima (m).
const TOWER_SEEN: Vector3 = Vector3(9.2, 40.0, -4.8)
const HOUSE_TOP: float = 13.0
const EYES: float = 1.6
## Até onde se passeia dentro do salão, a partir do meio do castelo (m).
const HALL_REACH: float = 5.0

## O lugar que sai daqui, com as paradas já postas, e o que há para os robozinhos fazerem nele.
var published: FriendPlace
var chores: Array[Caretakers.Chore] = []
var _plan: VillagePlan
var _steps: Array[Callable] = []
var _doors: Array[Transform3D] = []
var _lamps: Array[Vector3] = []
var _crew: Array[PackedVector3Array] = []
## Onde já há alguém.
var _people: PackedVector3Array = PackedVector3Array()
## Todos os lugares da beira do caminho, do largo ao castelo, virados para ele.
var _edge: Array[Transform3D] = []


## O passeio da vila, ainda sem paradas: elas entram com put_next(). "blocks" é a lista viva do que
## ninguém atravessa (Village._blocks): o que a vila puser nela depois também vale. "doors" são
## todas as portas da beira do caminho, com ou sem morador, "lamps" os postes e "crew" por onde a
## equipe da luz anda.
static func create(plan: VillagePlan, spec: PlaceSpec, category_id: String, blocks: Array[Array],
		doors: Array[Transform3D], lamps: Array[Vector3], crew: Array[PackedVector3Array]) -> VillageStops:
	var place := FriendPlace.new()
	place.categories = [category_id]
	place.path = plan.path
	place.reach = Vector2(1.0, plan.castle.offset + HALL_REACH)
	place.half_width = VillageRoute.FREE_HALF
	place.blocks = blocks
	place.ground = Village.GROUND_TOP
	var hall := plan.castle.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, VillageHall.MIDDLE_Z))
	place.floors = [[hall.affine_inverse(),
			Vector2(VillageHall.WALL_X + 0.4, (VillageHall.FRONT_Z - VillageHall.BACK_Z) / 2.0 + 0.3), VillageHall.FLOOR_TOP]]
	var yard := CityLayout.BLOCK_PITCH / 2.0  # o largo, como no VillageRoute.holds_yard
	place.areas = [plan.area, Rect2(-yard, plan.area.end.y, yard * 2.0, VillagePlan.PATH_START_Z - plan.area.end.y)]

	var stops := VillageStops.new()
	stops.published = place
	stops._plan = plan
	stops._doors = doors
	stops._lamps = lamps
	stops._crew = crew
	for i: int in spec.bench_count:
		stops._steps.append(stops._put_bench.bind(i, spec.bench_count))
	stops._steps.append(stops._put_hearth)
	stops._steps.append(stops._find_edge)
	stops._steps.append(stops._put_views.bind(spec.view_count))
	stops._steps.append(stops._put_spread.bind(FriendPlace.Kind.PAIR, spec.pair_count))
	var left := spec.stand_count
	while left > 0:
		stops._steps.append(stops._put_spread.bind(FriendPlace.Kind.STAND, mini(left, STANDS_AT_ONCE)))
		left -= STANDS_AT_ONCE
	stops._steps.append(stops._put_chores)
	return stops


## Põe mais algumas paradas, uma pequena parte por quadro. false = acabou.
func put_next() -> bool:
	if not _steps.is_empty():
		(_steps.pop_front() as Callable).call()
	return not _steps.is_empty()


# --- Os bancos ---------------------------------------------------------------

## O caminho das casas se divide em tantos trechos quantos bancos, e cada trecho dá o melhor
## lugar dele.
func _put_bench(index: int, count: int) -> void:
	var from := _plan.gate.offset + GATE_CLEAR
	var section := (_plan.castle.offset - CASTLE_CLEAR - from) / count
	from += index * section
	var best: FriendPlace.Stop = null
	var best_score := -INF
	var along := from
	while along < from + section:
		for side: float in [1.0, -1.0]:
			var stop := _bench(along, side)
			# Na luz primeiro; entre os da luz, o mais perto do meio do trecho.
			var score := _light(stop.place.origin) - 0.4 * absf(along - from - section / 2.0) / section
			if score > best_score and _bench_fits(stop.place) and _fits(stop):
				best = stop
				best_score = score
		along += 0.5
	if best != null:
		_add(best)


func _bench(along: float, side: float) -> FriendPlace.Stop:
	var seats: Array[Transform3D] = []
	for x: float in [-SEAT_X, SEAT_X]:
		seats.append(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.0)))
	var stop := FriendPlace.Stop.create(FriendPlace.Kind.BENCH, _beside(along, side, BENCH_FROM_PATH), seats)
	stop.seat = BENCH_SEAT
	for i: int in stop.spots.size():
		stop.entries[i] = stop.spots[i] * Vector3(0.0, 0.0, SEAT_FRONT)
	return stop


## O banco inteiro, e não só quem senta, fica longe das paredes, dos postes e da equipe.
func _bench_fits(place: Transform3D) -> bool:
	for x: float in [-BENCH_SIZE.x / 2.0, 0.0, BENCH_SIZE.x / 2.0]:
		if not _is_free(place * Vector3(x, 0.0, 0.0), 0.3):
			return false
	return true


## 1 = na luz de um lampião; daí para longe, cai até 0.
func _light(point: Vector3) -> float:
	var nearest := INF
	for lamp: Vector3 in _lamps:
		nearest = minf(nearest, point.distance_to(lamp))
	return 1.0 - smoothstep(LAMP_NEAR.y, LAMP_NEAR.y * 3.0, nearest) if nearest > LAMP_NEAR.x else 0.0


# --- As outras paradas ---------------------------------------------------------

func _put_hearth() -> void:
	for spot: Vector2 in HEARTH:
		var place := _plan.castle.place * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(spot.x, 0.0, spot.y))
		place.origin.y = VillageHall.FLOOR_TOP
		_add(_standing(FriendPlace.Kind.STAND, place))


## As vistas ficam entre os lugares de onde a torre aparece, viradas para ela.
func _put_views(count: int) -> void:
	var tower := _plan.castle.place * TOWER_SEEN
	var choices: Array[FriendPlace.Stop] = []
	for place: Transform3D in _edge:
		var to_tower := tower - place.origin
		place.basis = Basis(Vector3.UP, atan2(to_tower.x, to_tower.z))
		choices.append(_standing(FriendPlace.Kind.VIEW, place))
	_spread(choices, count)


## Quem fica em pé olha a rua, um pouco para o lado de onde ela vem ou para onde ela vai.
func _put_spread(kind: FriendPlace.Kind, count: int) -> void:
	var choices: Array[FriendPlace.Stop] = []
	var turn := 0.45
	for place: Transform3D in _edge:
		if kind == FriendPlace.Kind.STAND:
			turn = -turn
			place = place * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
		choices.append(_standing(kind, place))
	_spread(choices, count)


func _standing(kind: FriendPlace.Kind, place: Transform3D) -> FriendPlace.Stop:
	var offsets: Array[Transform3D] = [Transform3D.IDENTITY]
	if kind == FriendPlace.Kind.PAIR:
		offsets.clear()
		for side: float in [-1.0, 1.0]:
			offsets.append(Transform3D(Basis(Vector3.UP, -side * PI / 2.0), Vector3(side * PAIR_GAP / 2.0, 0.0, 0.0)))
	return FriendPlace.Stop.create(kind, place, offsets)


func _find_edge() -> void:
	var along := _plan.gate.offset - YARD_REACH
	while along < _plan.castle.offset - CASTLE_CLEAR + 2.0:
		if absf(along - _plan.gate.offset) >= GATE_CLEAR:
			for side: float in [1.0, -1.0]:
				var near := _beside(along, side, 0.0)
				for distance: float in EDGES:
					_edge.append(near.translated_local(Vector3(0.0, 0.0, -distance)))
		along += 1.0


## Escolhe "count" paradas, sempre a mais longe de quem já tem lugar.
func _spread(choices: Array[FriendPlace.Stop], count: int) -> void:
	var gaps := PackedFloat32Array()
	for stop: FriendPlace.Stop in choices:
		var gap := INF
		for person: Vector3 in _people:
			gap = minf(gap, stop.place.origin.distance_to(person))
		gaps.append(gap)
	while count > 0:
		var best := -1
		for i: int in choices.size():
			if gaps[i] >= APART and (best < 0 or gaps[i] > gaps[best] + 0.01):
				best = i
		if best < 0:
			return
		var stop := choices[best]
		if not _fits(stop):
			gaps[best] = 0.0  # o lugar não serve: fora da lista
			continue
		_add(stop)
		count -= 1
		for i: int in choices.size():
			for spot: Transform3D in stop.spots:
				gaps[i] = minf(gaps[i], choices[i].place.origin.distance_to(spot.origin))


# --- As tarefas dos robozinhos ---------------------------------------------------

## Vêm por último: não mudam parada nenhuma. Do portão ao castelo, onde há casas.
func _put_chores() -> void:
	var along := _plan.gate.offset + GATE_CLEAR
	var side := 1.0
	while along < _plan.castle.offset - CASTLE_CLEAR:
		var spot := _sweep_spot(along, side)
		if spot == Transform3D.IDENTITY:
			along += 1.0
			continue
		chores.append(Caretakers.Chore.create(Caretakers.Kind.SNOW, spot))
		along += SWEEP_EVERY
		side = -side
	for lamp: Vector3 in _lamps:
		var at := _plan.path.get_closest_offset(Vector3(lamp.x, 0.0, lamp.z))
		if at < _plan.gate.offset + GATE_CLEAR:
			continue
		var to_road := _plan.path.sample_baked(at) - lamp
		to_road = Vector3(to_road.x, 0.0, to_road.z).normalized()
		var glass := lamp + to_road * Village.LAMP_REACH + Vector3.UP * Village.LAMP_GLASS
		for angle: float in DUST_ANGLES:
			var spot := Vector3(glass.x, Village.GROUND_TOP, glass.z) + to_road.rotated(Vector3.UP, angle) * DUST_FROM
			if _chore_fits(spot):
				var turned := Basis(Vector3.UP, atan2(glass.x - spot.x, glass.z - spot.z))
				chores.append(Caretakers.Chore.create(Caretakers.Kind.LAMP, Transform3D(turned, spot), glass - turned.z * GLASS_FACE))
				break


## Onde se varre neste ponto do caminho: de costas para a rua, na diagonal, com a beira livre na
## frente. IDENTITY = em lugar nenhum.
func _sweep_spot(along: float, side: float) -> Transform3D:
	for turn: float in [SWEEP_TURN, -SWEEP_TURN]:
		for distance: float in SWEEP_FROM_PATH:
			var spot := _beside(along, side, distance) * Transform3D(Basis(Vector3.UP, PI + turn), Vector3.ZERO)
			if _chore_fits(spot.origin) and _is_free(spot * Vector3(0.0, 0.0, 1.0), 0.0):
				return spot
	return Transform3D.IDENTITY


func _chore_fits(spot: Vector3) -> bool:
	return _is_free(spot, CHORE_GAP) and published.is_open(spot) \
			and Array(_people).all(func(person: Vector3) -> bool: return FriendPlace._flat(spot, person) >= CHORE_APART) \
			and chores.all(func(chore: Caretakers.Chore) -> bool: return FriendPlace._flat(spot, chore.spot.origin) >= CHORE_APART)


func _add(stop: FriendPlace.Stop) -> void:
	published.stops.append(stop)
	for spot: Transform3D in stop.spots:
		_people.append(spot.origin)


# --- O que atrapalha -----------------------------------------------------------

## Cada pessoa da parada tem o lugar dela livre, longe das outras, e chega nele a pé?
func _fits(stop: FriendPlace.Stop) -> bool:
	if stop.kind == FriendPlace.Kind.VIEW and not _sees(stop.place.origin, _plan.castle.place * TOWER_SEEN):
		return false
	# Quem fica em pé olhando a rua não encara uma parede.
	if stop.kind == FriendPlace.Kind.STAND:
		for block: Array in published.blocks:
			if FriendPlace._gap(block, stop.place * Vector3(0.0, 0.0, VIEW_AHEAD)) < VIEW_AHEAD / 2.0:
				return false
	for i: int in stop.spots.size():
		var spot := stop.spots[i].origin
		if not _is_free(spot, FriendPlace.BODY + 0.05):
			return false
		for person: Vector3 in _people:
			if spot.distance_to(person) < APART:
				return false
	for entry: Vector3 in stop.entries:
		if not published.is_open(entry):
			return false
	return true


## Longe das paredes ("gap"), das portas, dos amigos que ficam nelas, dos postes e da equipe?
func _is_free(point: Vector3, gap: float) -> bool:
	for lamp: Vector3 in _lamps:
		if FriendPlace._flat(point, lamp) < LAMP_GAP:
			return false
	for door: Transform3D in _doors:
		var local := door.affine_inverse() * point
		if local.length() > 9.0:
			continue
		# A porta e os 3 m na frente dela, onde o jogador reaparece.
		if FriendPlace._flat(local, Vector3(0.0, 0.0, clampf(local.z, 0.0, 3.0))) < DOOR_GAP:
			return false
		for friend: Vector3 in DOOR_FRIENDS:
			if FriendPlace._flat(local, friend) < FRIEND_GAP:
				return false
	for block: Array in published.blocks:
		if FriendPlace._gap(block, point) < gap:
			return false
	for way: PackedVector3Array in _crew:
		if FriendPlace._flat(way[0], point) > 30.0:
			continue
		for i: int in way.size() - 1:
			if FriendPlace._flat(Geometry3D.get_closest_point_to_segment(point, way[i], way[i + 1]), point) < CREW_GAP:
				return false
	return true


## Nenhuma casa tampa a torre, para quem está neste ponto?
func _sees(point: Vector3, tower: Vector3) -> bool:
	var from := Vector2(point.x, point.z)
	var to := Vector2(tower.x, tower.z)
	for lot: VillagePlan.Lot in _plan.houses + _plan.back_houses + ([_plan.tower] as Array[VillagePlan.Lot]):
		for crossed: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([from, to]), lot.corners()):
			var share := from.distance_to(crossed[0]) / from.distance_to(to)
			if lot == _plan.tower or lerpf(EYES, tower.y, share) < HOUSE_TOP:
				return false
	return true


func _beside(along: float, side: float, distance: float) -> Transform3D:
	var place := _plan.beside(along, side, distance)
	place.origin.y = Village.GROUND_TOP
	return place
