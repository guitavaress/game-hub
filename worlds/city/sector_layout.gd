class_name SectorLayout
extends RefCounted
## Planta dos bairros em ESTRELA (Fase 28.1; em uso desde a 28.3): cada bairro espera na
## ponta do centro onde fica o lugar que vai trocá-lo (TipSpec), em quarteirões a partir dos
## portões. Só contas, nenhum nó. A mesma entrada dá sempre a mesma planta (empates se
## decidem por x e depois por z).

## Folga para comparar ângulos (uma célula exatamente em cima do limite).
const ANGLE_EPSILON: float = 1e-6
## A estrela: quanto a fatia de uma ponta abre para cada lado do rumo dela (graus), e o
## primeiro anel com quarteirões. O chão dele começa a 62 m da fonte, nos portões.
const STAR_HALF_SLICE: float = 36.0
const STAR_FIRST_RING: int = 2
## Até este tanto de quarteirões, a célula de cada bairro fica guardada mesmo vazia (32
## jogos por bairro). Dali em diante, só escolhe quem precisa: com 400 jogos num bairro só,
## guardar sempre levaria o último quarteirão a 1 km da fonte.
const STAR_KEPT_BLOCKS: int = 8


## A planta da cidade: os bairros do mundo que moram em quarteirões, por id. "needed" diz de
## quantos quarteirões cada um precisa; quem não está nela está vazio.
##
## A conta olha SEMPRE todos os bairros e todos os lugares próprios dos perfis, com ou sem
## jogo (28.3.1): se ela só visse os que existem, o primeiro jogo de um bairro levaria embora
## as portas dos outros.
static func of_world(needed: Dictionary[String, int]) -> Dictionary[String, DistrictSector]:
	var counts: Array[int] = []
	var headings: Array[float] = []
	var reserved: Array[Rect2] = []
	for profile: DistrictProfile in Profiles.districts():
		headings.append(Profiles.world().tip_of(profile.id).heading)
		if profile.place != null:
			counts.append(0)
			reserved.append_array(reserved_by(profile.place))
		else:
			counts.append(maxi(needed.get(profile.id, 0), 1))
	var sectors: Array[DistrictSector] = star(counts, headings, reserved)
	var result: Dictionary[String, DistrictSector] = {}
	var ids: Array[String] = Profiles.district_ids()
	for i: int in ids.size():
		if counts[i] == 0:
			continue
		sectors[i].first = sectors[i].blocks[0]
		if needed.get(ids[i], 0) == 0:
			sectors[i].blocks.clear()
		result[ids[i]] = sectors[i]
	return result


## A PLANTA EM ESTRELA (28.1): um setor por entrada de "counts" (quarteirões por bairro),
## na mesma ordem. "headings" é o rumo da ponta de cada bairro (graus; TipSpec.heading):
## bairros do mesmo rumo dividem a mesma fatia. "reserved" é o chão (x, z) em que nenhum
## quarteirão pisa (veja reserved_by). Quem mora num lugar próprio entra com 0.
##
## As células da fatia têm dono certo, escolhido SEM olhar as contagens: os bairros da
## ponta escolhem uma por vez, em rodízio, cada um a mais perto da fonte e do lado dele da
## fatia. Um bairro com 5 quarteirões fica com as 5 primeiras dele, e a célula guardada
## para um bairro vazio é campo. Por isso nenhum quarteirão já dado se move quando a
## biblioteca cresce: nunca nas outras pontas nem no próprio bairro, e no vizinho da mesma
## ponta só quando os dois passam de STAR_KEPT_BLOCKS.
##
## A linha bem no meio de duas fatias (o sul, atrás da torre) não é de ninguém.
static func star(counts: Array[int], headings: Array[float], reserved: Array[Rect2] = []) -> Array[DistrictSector]:
	var result: Array[DistrictSector] = _empty_plan(counts.size())
	var slices: Dictionary[float, Array] = {}
	for i: int in counts.size():
		slices.get_or_add(headings[i], []).append(i)
	for heading: float in slices:
		_share_slice(heading, slices[heading], counts, reserved, result)
	return result


## O chão que o lugar próprio ao norte ocupa, para o "reserved" da estrela: a faixa dele,
## a partir do portão, e a montanha atrás, com o que ela se abre para os lados.
static func reserved_by(place: PlaceSpec) -> Array[Rect2]:
	var back: float = CenterPlan.GATE_RADIUS + place.depth
	var top: float = back + place.mountain_room
	# A montanha contorna o quadrado que vai até o fundo do lugar: na abertura dela, ela
	# desce pelos lados até este z.
	var foot: float = back * minf(1.0 / tan(deg_to_rad(place.mountain_spread_degrees)), 1.0)
	return [Rect2(-VillagePlan.AREA_WIDTH / 2.0, -back, VillagePlan.AREA_WIDTH, place.depth),
			Rect2(-top, -top, top * 2.0, top - foot)]


## Os quarteirões dos bairros de uma ponta ("members", índices de "result"), em rodízio.
static func _share_slice(heading: float, members: Array, counts: Array[int], reserved: Array[Rect2], result: Array[DistrictSector]) -> void:
	var rounds: int = 0
	for i: int in members:
		rounds = maxi(rounds, counts[i])
	var ring: int = STAR_FIRST_RING
	var is_settled: bool = rounds == 0
	while not is_settled:
		ring *= 2
		var cells: Array[Vector2i] = _slice_cells(heading, ring, reserved)
		var taken: Dictionary[Vector2i, bool] = {}
		var picks: Array[Array] = []
		var lists: Array[Array] = []
		var next: Array[int] = []  # até onde cada lista já foi lida
		for k: int in members.size():
			# O lado de cada um: a fatia repartida por igual, na ordem da lista.
			var side: float = deg_to_rad(heading + STAR_HALF_SLICE * ((2.0 * k + 1.0) / members.size() - 1.0))
			lists.append(cells.map(func(cell: Vector2i) -> Array: return _star_key(cell, side)))
			lists[k].sort()
			picks.append([])
			next.append(0)
		# Uma célula fora dos anéis tentados fica a mais que isto da fonte: enquanto toda
		# escolha custar menos, mais anéis não mudariam nenhuma.
		var limit: float = (ring + 1) * CityLayout.BLOCK_PITCH
		is_settled = true
		for pick: int in rounds * members.size():
			var k: int = pick % members.size()
			if floori(float(pick) / members.size()) >= maxi(counts[members[k]], STAR_KEPT_BLOCKS):
				continue
			while next[k] < lists[k].size() and taken.has(Vector2i(lists[k][next[k]][1], lists[k][next[k]][2])):
				next[k] += 1
			if next[k] == lists[k].size() or lists[k][next[k]][0] >= limit:
				is_settled = false
				break
			var cell := Vector2i(lists[k][next[k]][1], lists[k][next[k]][2])
			taken[cell] = true
			picks[k].append(cell)
		if is_settled:
			for k: int in members.size():
				result[members[k]].blocks.assign(picks[k].slice(0, maxi(counts[members[k]], 0)))


## As células da fatia, do primeiro anel até "ring", fora do chão reservado.
static func _slice_cells(heading: float, ring: int, reserved: Array[Rect2]) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var half: float = deg_to_rad(STAR_HALF_SLICE) - ANGLE_EPSILON
	for x: int in range(-ring, ring + 1):
		for z: int in range(-ring, ring + 1):
			var cell := Vector2i(x, z)
			if CityLayout.ring_of(cell) < STAR_FIRST_RING \
					or absf(wrapf(CityLayout.clockwise_angle(Vector2(cell)) - deg_to_rad(heading), -PI, PI)) >= half:
				continue
			var corner := Vector2(cell) * CityLayout.BLOCK_PITCH - Vector2.ONE * CityLayout.BLOCK_SIZE / 2.0
			var ground := Rect2(corner, Vector2.ONE * CityLayout.BLOCK_SIZE)
			if not reserved.any(func(rect: Rect2) -> bool: return rect.intersects(ground)):
				cells.append(cell)
	return cells


## A ordem de escolha: a distância da fonte mais a metade do quanto se sai do próprio lado
## (m), ao milímetro; no empate, x e z.
static func _star_key(cell: Vector2i, side: float) -> Array:
	var away: float = Vector2(cell).length() * CityLayout.BLOCK_PITCH
	var aside: float = absf(wrapf(CityLayout.clockwise_angle(Vector2(cell)) - side, -PI, PI)) * away
	return [snappedf(away + aside / 2.0, 0.001), cell.x, cell.y]


static func _empty_plan(size: int) -> Array[DistrictSector]:
	var result: Array[DistrictSector] = []
	for i: int in size:
		result.append(DistrictSector.new())
	return result
