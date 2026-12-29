extends SceneTree
## Teste da planta dos bairros em ESTRELA (SectorLayout.star, Fase 28.1), só contas, sem a
## cidade. Com 0, 1, 10, 200 e 400 jogos, em divisões diferentes: nenhum quarteirão
## repetido, fora da fatia da ponta, no chão do lugar próprio ou a menos de 62 m da fonte, e
## um jogo a mais numa ponta não move nenhum quarteirão das outras. Imprime o mapa dos 200
## jogos falsos.
## As propriedades da planta por anéis (território, vagas, cunhas, níveis por horas) saíram
## com ela na 28.3.

const FIXTURE := "res://tests/fixtures/planta_atual.json"
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_check_star()

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


## A estrela (28.1), com as pontas e os lugares do mundo de verdade.
func _check_star() -> void:
	var world := Profiles.world()
	var headings: Array[float] = []
	var homes: Array[int] = []  # os bairros que moram em quarteirões
	var village := Rect2()
	var place: PlaceSpec = null
	for i: int in world.districts.size():
		headings.append(world.tip_of(world.districts[i].id).heading)
		if world.districts[i].place == null:
			homes.append(i)
		else:
			place = world.districts[i].place
			village = VillagePlan.create(place).area
	var reserved := SectorLayout.reserved_by(place)
	_check("o chão guardado cobre a faixa da vila", reserved.any(func(rect: Rect2) -> bool: return rect.encloses(village)) and village.has_area())

	var center := CenterPlan.create(world)
	var rng := RandomNumberGenerator.new()
	rng.seed = 281
	var cases: int = 0
	var problems: Dictionary = {}
	var stirred: int = 0  # quantas vezes um jogo a mais mexeu num vizinho da mesma ponta
	var own_kept: bool = true
	var farthest: Dictionary = {}
	for games: int in [0, 1, 10, 200, 400]:
		for split: Array[int] in _splits(games, homes, headings, rng):
			cases += 1
			var plan := _star(split)
			for problem: String in _star_problems(plan, split, headings, village, place, center):
				problems[problem] = "%d jogos, %s" % [games, split]
			if not _same_plan(plan, _star(split)):
				problems["a mesma entrada deu outra planta"] = str(split)
			for sector: DistrictSector in plan:
				for cell: Vector2i in sector.blocks:
					farthest[games] = maxf(farthest.get(games, 0.0), CityLayout.block_center(cell).length())
			# Um quarteirão a mais em cada bairro, um de cada vez.
			for grown: int in homes:
				var more := split.duplicate()
				more[grown] += 1
				var after := _star(more)
				for i: int in homes:
					var kept: bool = after[i].blocks.slice(0, split[i]) == plan[i].blocks
					if headings[i] != headings[grown]:
						if not kept:
							problems["um jogo a mais moveu outra ponta"] = str(split)
					elif i == grown:
						own_kept = own_kept and kept
					elif mini(split[i], more[grown]) <= SectorLayout.STAR_KEPT_BLOCKS:
						stirred += int(not kept)
	for problem: String in problems:
		print("  exemplo (%s): %s" % [problem, problems[problem]])
	_check("%d bibliotecas de 0 a 400 jogos: nada repetido, fora da fatia, na vila, na montanha ou a menos de 62 m" % cases,
			problems.is_empty() and cases > 40)
	_check("o bairro que cresce mantém os quarteirões que já tinha", own_kept)
	_check("e os vizinhos da mesma ponta também, até %d quarteirões (%d vezes mexidos)" % [SectorLayout.STAR_KEPT_BLOCKS, stirred], stirred == 0)
	print("  o quarteirão mais longe, em metros da fonte: %s" % farthest)
	var fake := _fake_200_counts(Profiles.district_ids())
	for i: int in fake.size():
		fake[i] = fake[i] if i in homes else 0
	_print_map("a estrela com os 200 falsos (norte em cima)", _star(fake), Profiles.district_ids(), fake)


## A planta que a cidade usa, na ordem dos bairros do mundo (vazia para o que mora fora dela).
func _star(counts: Array[int]) -> Array[DistrictSector]:
	var needed: Dictionary[String, int] = {}
	var ids: Array[String] = Profiles.district_ids()
	for i: int in ids.size():
		if counts[i] > 0:
			needed[ids[i]] = counts[i]
	var plan := SectorLayout.of_world(needed)
	var result: Array[DistrictSector] = []
	for id: String in ids:
		result.append(plan.get(id, DistrictSector.new()))
	return result


## O que está errado numa planta em estrela, medido pelo chão de cada quarteirão.
func _star_problems(plan: Array[DistrictSector], counts: Array[int], headings: Array[float], village: Rect2, place: PlaceSpec, center: CenterPlan) -> PackedStringArray:
	var result: PackedStringArray = []
	var seen: Dictionary[Vector2i, bool] = {}
	if plan.size() != counts.size():
		return ["um setor por bairro"]
	for i: int in plan.size():
		if plan[i].blocks.size() != counts[i]:
			result.append("a conta de quarteirões")
		for cell: Vector2i in plan[i].blocks:
			if seen.has(cell):
				result.append("quarteirão repetido")
			seen[cell] = true
			var middle := CityLayout.block_center(cell)
			var ground := Rect2(middle.x - 14.0, middle.z - 14.0, 28.0, 28.0)
			if Vector2.ZERO.distance_to(Vector2.ZERO.clamp(ground.position, ground.end)) < 62.0 - 0.001:
				result.append("a menos de 62 m")
			var heading := Vector2.UP.rotated(deg_to_rad(headings[i]))
			if absf(heading.angle_to(ground.get_center())) >= deg_to_rad(36.0):
				result.append("fora da fatia")
			if ground.intersects(village):
				result.append("na faixa da vila")
			# A montanha: do fundo da faixa para fora, na abertura e no fundo que ela tem.
			for step: int in 25:
				var spot := ground.position + ground.size * Vector2(step % 5, floori(step / 5.0)) / 4.0
				var past: float = maxf(absf(spot.x), absf(spot.y)) + village.position.y
				if past > 0.001 and past < place.mountain_room \
						and absf(rad_to_deg(Vector2.UP.angle_to(spot))) < place.mountain_spread_degrees:
					result.append("na montanha")
			for piece: CenterPlan.Piece in center.pieces():
				if ground.has_point(Vector2(piece.place.origin.x, piece.place.origin.z)):
					result.append("em cima do centro")
	return result


## As divisões de uma biblioteca de "games" jogos: por igual, tudo numa ponta, tudo num
## bairro e sorteadas. Cada bairro tem os quarteirões dos jogos dele, de 4 em 4.
func _splits(games: int, homes: Array[int], headings: Array[float], rng: RandomNumberGenerator) -> Array[Array]:
	var groups: Array[Array] = [homes]
	for heading: float in [72.0, 144.0, 216.0, 288.0]:
		groups.append(homes.filter(func(i: int) -> bool: return headings[i] == heading))
	groups.append([homes[0]])
	groups.append([homes[-1]])
	for k: int in 6:
		groups.append(homes.filter(func(_i: int) -> bool: return rng.randf() < 0.6))
	var result: Array[Array] = []
	for g: int in groups.size():
		var group: Array = groups[g]
		var is_even: bool = g < 7
		var split: Array[int] = []
		split.resize(headings.size())
		for game: int in games:
			if not group.is_empty():
				split[group[game % group.size() if is_even else rng.randi_range(0, group.size() - 1)]] += 1
		for i: int in split.size():
			split[i] = ceili(split[i] / 4.0)
		result.append(split)
	return result


func _same_plan(a: Array[DistrictSector], b: Array[DistrictSector]) -> bool:
	if a.size() != b.size():
		return false
	for i: int in a.size():
		if a[i].blocks != b[i].blocks:
			return false
	return true


## Quarteirões por bairro com 200 jogos falsos, lidos do retrato da 15.2, na
## ordem do world_profile (bairro sem jogos = 0).
func _fake_200_counts(ids: Array[String]) -> Array[int]:
	var portrait: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	var districts: Dictionary = portrait["cases"]["200"]["districts"]
	var counts: Array[int] = []
	for id: String in ids:
		counts.append(districts[id]["blocks"].size() if districts.has(id) else 0)
	return counts


## Planta vista de cima (norte em cima): letra = quarteirão, # = pórtico, + = praça.
func _print_map(label: String, plan: Array[DistrictSector], ids: Array[String], counts: Array[int]) -> void:
	var symbol: Dictionary[Vector2i, String] = {}
	var ring: int = 0
	for i: int in plan.size():
		var letter: String = LETTERS[i % LETTERS.length()]
		for cell: Vector2i in plan[i].blocks:
			symbol[cell] = letter
			ring = maxi(ring, CityLayout.ring_of(cell))
		if not plan[i].blocks.is_empty():
			symbol[plan[i].blocks[0]] = "#"
	print("\n  Mapa: %s" % label)
	for z: int in range(-ring, ring + 1):
		var row: PackedStringArray = []
		for x: int in range(-ring, ring + 1):
			row.append("+" if Vector2i(x, z) == Vector2i.ZERO else symbol.get(Vector2i(x, z), "."))
		print("    " + " ".join(row))
	var legend: PackedStringArray = []
	for i: int in plan.size():
		legend.append("%s=%s(%d)" % [LETTERS[i % LETTERS.length()], ids[i] if i < ids.size() else "?", counts[i]])
	print("    " + "  ".join(legend))


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
