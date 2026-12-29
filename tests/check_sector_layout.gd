extends SceneTree
## Teste da 15.3: a planta em setores (SectorLayout), só contas, sem a cidade.
## Confere casos fixos, os 200 jogos falsos (com e sem foco) e listas
## sorteadas, e imprime o mapa ASCII da planta dos 200 falsos.
## Fase 19.9 (o bairro cresce com as horas): os níveis por bairro. Sem nível
## (ou tudo 0) a planta é idêntica; com nível, as mesmas propriedades valem e o
## bairro de nível 3 tem mais território. Revisão de risco da 19.9: com nível,
## o anel R, as cunhas e a borda de cada bairro são os da planta sem nível (a
## mureta, o metrô e a montanha não mudam), e nenhum bairro de nível 0 ganha
## mais de 1 célula.
## Fase 28.1 (a estrela): SectorLayout.star, que a cidade usa a partir da 28.3. Com 0, 1,
## 10, 200 e 400 jogos, em divisões diferentes: nenhum quarteirão repetido, fora da fatia
## da ponta, no chão do lugar próprio ou a menos de 62 m da fonte, e um jogo a mais numa
## ponta não move nenhum quarteirão das outras.

const FIXTURE := "res://tests/fixtures/planta_atual.json"
const RANDOM_LISTS := 300
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const NEIGHBORS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	print("-- casos fixos")
	var fixed: Dictionary = {
		"[1]": [1],
		"[1,1,1,1]": [1, 1, 1, 1],
		"[1,2]": [1, 2],
		"10 x [1]": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
		"[30,1,...]": [30, 1, 1, 1, 1, 1, 1, 1, 1, 1],
		"zeros no meio": [4, 0, 7, 0, 2],
		"só zeros": [0, 0],
	}
	for label: String in fixed:
		var counts: Array[int] = []
		counts.assign(fixed[label])
		_check_report(label, _verify(counts, -1))
		var zeros: Array[int] = []
		zeros.resize(counts.size())
		_check("%s: sem nível = nível 0 = a planta de antes" % label,
				_same_plan(SectorLayout.plan(counts), SectorLayout.plan(counts, -1, zeros)))
	_check("lista vazia dá planta vazia", SectorLayout.plan([]).is_empty())
	_check_demands()

	print("\n-- 200 jogos falsos")
	var ids: Array[String] = []
	for profile: DistrictProfile in Profiles.world().districts:
		ids.append(profile.id)
	var fake: Array[int] = _fake_200_counts(ids)
	var total: int = 0
	for count: int in fake:
		total += count
	_check("contagens lidas do retrato (54 quarteirões)", total == 54)
	var rpg: int = ids.find("rpg")
	var largest: int = fake.find(fake.max())
	_check_report("200 falsos", _verify(fake, -1))
	_check_report("200 falsos, foco no RPG", _verify(fake, rpg))
	for focus: int in [-1, rpg]:
		var plan: Array[DistrictSector] = SectorLayout.plan(fake, focus)
		# Só informativo: os quarteirões crescem de dentro para fora e as vagas
		# ficam perto da borda, então o maior bairro pode parar antes dela.
		print("  200 falsos%s: o maior bairro (%s) %s à borda" % [" com foco" if focus >= 0 else "",
				ids[largest], "chega" if _reaches_border(plan, largest) else "não chega (vagas no anel de fora)"])
		_print_map("200 falsos%s" % (", foco no RPG (norte em cima)" if focus >= 0 else ", sem foco"), plan, ids, fake)
	_check_fake_levels(fake, ids, rpg)

	print("\n-- %d listas sorteadas" % RANDOM_LISTS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 15
	var level_rng := RandomNumberGenerator.new()
	level_rng.seed = 19
	var problems: Dictionary = {}
	var growth: Dictionary = {}
	var reached: int = 0
	var started_us: int = Time.get_ticks_usec()
	for i: int in RANDOM_LISTS:
		var counts: Array[int] = []
		for d: int in rng.randi_range(1, 10):
			counts.append(0 if rng.randf() < 0.1 else rng.randi_range(1, 40))
		var focus: int = rng.randi_range(0, counts.size() - 1) if i % 2 == 1 else -1
		# Metade das listas ganha níveis sorteados (19.9), com outro sorteio
		# (o "rng" das listas continua igual ao de antes).
		var levels: Array[int] = []
		if i % 4 >= 2:
			for d: int in counts.size():
				levels.append(level_rng.randi_range(0, 3))
		var result: Dictionary = _verify(counts, focus, levels)
		for property: String in result["checks"]:
			if not result["checks"][property]:
				problems[property] = int(problems.get(property, 0)) + 1
				if int(problems[property]) == 1:
					print("  exemplo que falhou (%s): %s, foco %d, níveis %s" % [property, counts, focus, levels])
		growth[result["growth"]] = int(growth.get(result["growth"], 0)) + 1
		if counts.max() > 0 and _reaches_border(result["plan"], counts.find(counts.max())):
			reached += 1
	for property: String in _property_names():
		_check("%d listas: %s" % [RANDOM_LISTS, property], not problems.has(property))
	var keys: Array = growth.keys()
	keys.sort()
	for extra: int in keys:
		print("  R cresceu %d vez(es): %d listas" % [extra, growth[extra]])
	print("  o maior bairro chegou à borda em %d de %d listas (só informativo)" % [reached, RANDOM_LISTS])
	print("  tempo: %.0f ms" % ((Time.get_ticks_usec() - started_us) / 1000.0))

	print("\n-- a estrela")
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
			village = VillagePlan.create(place, CenterPlan.GATE_RADIUS).area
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
			var plan := SectorLayout.star(split, headings, reserved)
			for problem: String in _star_problems(plan, split, headings, village, place, center):
				problems[problem] = "%d jogos, %s" % [games, split]
			if not _same_plan(plan, SectorLayout.star(split, headings, reserved)):
				problems["a mesma entrada deu outra planta"] = str(split)
			for sector: DistrictSector in plan:
				for cell: Vector2i in sector.blocks:
					farthest[games] = maxf(farthest.get(games, 0.0), CityLayout.block_center(cell).length())
			# Um quarteirão a mais em cada bairro, um de cada vez.
			for grown: int in homes:
				var more := split.duplicate()
				more[grown] += 1
				var after := SectorLayout.star(more, headings, reserved)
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
	_print_map("a estrela com os 200 falsos (norte em cima)", SectorLayout.star(fake, headings, reserved), Profiles.district_ids(), fake)


## O que está errado numa planta em estrela, medido pelo chão de cada quarteirão.
func _star_problems(plan: Array[DistrictSector], counts: Array[int], headings: Array[float], village: Rect2, place: PlaceSpec, center: CenterPlan) -> PackedStringArray:
	var result: PackedStringArray = []
	var seen: Dictionary[Vector2i, bool] = {}
	if plan.size() != counts.size():
		return ["um setor por bairro"]
	for i: int in plan.size():
		if plan[i].blocks.size() != counts[i] or plan[i].territory != plan[i].blocks:
			result.append("a conta de quarteirões")
		if absf(wrapf(plan[i].bisector() - deg_to_rad(headings[i]), -PI, PI)) > 0.001:
			result.append("o rumo do setor")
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


func _property_names() -> Array[String]:
	return ["um setor por bairro, vazio onde a contagem é 0",
			"contagens certas e nenhuma célula repetida",
			"quarteirões dentro do território",
			"territórios cobrem os anéis 1..R sem sobra",
			"quarteirões e território contínuos",
			"pórtico no menor anel do bairro",
			"todo território com borda no anel R",
			"bissetrizes em ordem horária",
			"mesma lista, mesma planta",
			"R cresceu no máximo 2",
			"foco centrado no norte",
			"com nível: o mesmo R da planta sem nível",
			"com nível: as mesmas cunhas e a mesma borda",
			"com nível: nível 0 ganha no máximo 1 célula"]


## Confere todas as propriedades de uma planta. Devolve {"checks", "growth", "plan"}.
## "levels" (19.9): o nível de horas de cada bairro (vazio = nenhum).
func _verify(counts: Array[int], focus: int, levels: Array[int] = []) -> Dictionary:
	var names: Array[String] = _property_names()
	var checks: Dictionary = {}
	for name: String in names:
		# As comparações "com nível" só entram quando a lista tem níveis.
		if levels.is_empty() and name.begins_with("com nível"):
			continue
		checks[name] = true
	var plan: Array[DistrictSector] = SectorLayout.plan(counts, focus, levels)
	var base: int = SectorLayout.base_ring(counts)
	var ring: int = 0
	for sector: DistrictSector in plan:
		for cell: Vector2i in sector.territory:
			ring = maxi(ring, CityLayout.ring_of(cell))

	# Formato: um setor por entrada; contagem 0 dá setor vazio.
	var shape_ok: bool = plan.size() == counts.size()
	var counts_ok: bool = true
	var inside_ok: bool = true
	var connected_ok: bool = true
	var gate_ok: bool = true
	var border_ok: bool = true
	var all_blocks: Dictionary[Vector2i, bool] = {}
	var all_territory: Dictionary[Vector2i, bool] = {}
	var territory_cells: int = 0
	var bisectors: Array[float] = []
	for i: int in mini(plan.size(), counts.size()):
		var sector: DistrictSector = plan[i]
		if counts[i] <= 0:
			shape_ok = shape_ok and sector.blocks.is_empty() and sector.territory.is_empty() and sector.wedge == Vector2.ZERO
			continue
		counts_ok = counts_ok and sector.blocks.size() == counts[i]
		for cell: Vector2i in sector.blocks:
			counts_ok = counts_ok and not all_blocks.has(cell) and cell != Vector2i.ZERO
			all_blocks[cell] = true
			inside_ok = inside_ok and sector.territory.has(cell)
		for cell: Vector2i in sector.territory:
			all_territory[cell] = true
		territory_cells += sector.territory.size()
		connected_ok = connected_ok and _connected(sector.blocks) and _connected(sector.territory)
		var lowest: int = ring
		for cell: Vector2i in sector.blocks:
			lowest = mini(lowest, CityLayout.ring_of(cell))
		gate_ok = gate_ok and CityLayout.ring_of(sector.blocks[0]) == lowest
		border_ok = border_ok and not sector.border_cells(ring).is_empty()
		bisectors.append(sector.bisector())
	checks[names[0]] = shape_ok
	checks[names[1]] = counts_ok
	checks[names[2]] = inside_ok
	checks[names[3]] = all_territory.size() == territory_cells and territory_cells == 4 * ring * ring + 4 * ring
	checks[names[4]] = connected_ok
	checks[names[5]] = gate_ok
	checks[names[6]] = border_ok
	# Em ordem horária: dando a volta, o ângulo só "cai" uma vez (ao passar pelo norte).
	var drops: int = 0
	for i: int in bisectors.size():
		if bisectors[(i + 1) % bisectors.size()] < bisectors[i]:
			drops += 1
	checks[names[7]] = bisectors.size() < 2 or drops == 1
	checks[names[8]] = _same_plan(plan, SectorLayout.plan(counts, focus, levels))
	checks[names[9]] = ring - base <= 2
	if focus >= 0 and focus < counts.size() and counts[focus] > 0:
		var off_north: float = absf(wrapf(plan[focus].bisector(), -PI, PI))
		checks[names[10]] = off_north <= atan2(0.5, float(ring)) + 1e-4
	if not levels.is_empty():
		# Com nível, comparado com a mesma lista sem nível (revisão da 19.9).
		var plain: Array[DistrictSector] = SectorLayout.plan(counts, focus)
		var plain_ring: int = 0
		for sector: DistrictSector in plain:
			for cell: Vector2i in sector.territory:
				plain_ring = maxi(plain_ring, CityLayout.ring_of(cell))
		checks[names[11]] = ring == plain_ring
		var slices_ok: bool = plain.size() == plan.size()
		var level0_ok: bool = true
		for i: int in mini(plan.size(), plain.size()):
			slices_ok = slices_ok and plan[i].wedge == plain[i].wedge 					and _sorted(plan[i].border_cells(ring)) == _sorted(plain[i].border_cells(plain_ring))
			var level: int = levels[i] if i < levels.size() else 0
			if level <= 0:
				level0_ok = level0_ok and plan[i].territory.size() <= plain[i].territory.size() + 1
		checks[names[12]] = slices_ok
		checks[names[13]] = level0_ok
	return {"checks": checks, "growth": ring - base, "plan": plan}


## A demanda de cada nível (19.9): +25% dos quarteirões por nível, arredondado
## para cima, e no mínimo uma vaga por nível; contagem 0 pede 0.
func _check_demands() -> void:
	var counts: Array[int] = [8, 1, 16, 0, 5]
	var levels: Array[int] = [1, 3, 3, 3, 0]
	var wanted: Array[int] = SectorLayout.demands(counts, levels)
	_check("demanda por nível (%s)" % [wanted], wanted == ([10, 4, 28, 0, 5] as Array[int]))
	_check("demanda sem nível = os quarteirões", SectorLayout.demands(counts) == counts)
	var short: Array[int] = [2]
	_check("lista de níveis curta: o que falta é 0", SectorLayout.demands(counts, short) == ([12, 1, 16, 0, 5] as Array[int]))
	var wild: Array[int] = [9, -2, 0, 0, 0]
	_check("nível fora de 0..3 é cortado", SectorLayout.demands(counts, wild) == ([14, 1, 16, 0, 5] as Array[int]))


## Os 200 falsos com os níveis das horas falsas (RPG 3, Ação 2, Aventura 1, o
## resto 0; veja tests/fake_library.gd): as propriedades valem com e sem foco,
## o RPG tem mais território do que sem horas, e os de nível 0, juntos, não crescem.
func _check_fake_levels(fake: Array[int], ids: Array[String], rpg: int) -> void:
	var levels: Array[int] = []
	var by_id: Dictionary = {"rpg": 3, "acao": 2, "aventura": 1}
	for id: String in ids:
		levels.append(by_id.get(id, 0))
	_check_report("200 falsos com horas", _verify(fake, -1, levels))
	_check_report("200 falsos com horas, foco no RPG", _verify(fake, rpg, levels))
	var before: Array[DistrictSector] = SectorLayout.plan(fake, rpg)
	var after: Array[DistrictSector] = SectorLayout.plan(fake, rpg, levels)
	_check("com horas, o RPG (nível 3) tem mais território (%d → %d)" % [before[rpg].territory.size(), after[rpg].territory.size()],
			after[rpg].territory.size() > before[rpg].territory.size())
	_check("com horas, o RPG mantém os quarteirões", after[rpg].blocks.size() == fake[rpg])
	# As fatias mudam de forma, então um bairro pequeno de nível 0 pode ganhar
	# uma célula na troca; juntos, os de nível 0 cedem território aos que subiram.
	var level0_before: int = 0
	var level0_after: int = 0
	for i: int in fake.size():
		if fake[i] > 0 and levels[i] == 0:
			level0_before += before[i].territory.size()
			level0_after += after[i].territory.size()
	_check("com horas, os de nível 0 juntos não crescem (%d → %d)" % [level0_before, level0_after],
			level0_after <= level0_before)
	# Nível 3 x nível 0: a fração de vagas do RPG é maior que a de qualquer bairro de nível 0.
	var rpg_ratio: float = float(after[rpg].territory.size()) / fake[rpg]
	var bigger_ratio: bool = true
	for i: int in fake.size():
		if fake[i] > 0 and levels[i] == 0:
			bigger_ratio = bigger_ratio and rpg_ratio > float(after[i].territory.size()) / fake[i]
	_check("com horas, o RPG tem mais território por quarteirão que os de nível 0", bigger_ratio)
	_print_map("200 falsos com horas falsas, foco no RPG (norte em cima)", after, ids, fake)


func _check_report(label: String, result: Dictionary) -> void:
	for property: String in result["checks"]:
		_check("%s: %s" % [label, property], result["checks"][property])
	print("  %s: R cresceu %d vez(es)" % [label, result["growth"]])


## Células ligadas pelo lado ou pelo canto (8 vizinhos)?
func _connected(cells: Array[Vector2i]) -> bool:
	if cells.is_empty():
		return true
	var pending: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in cells:
		pending[cell] = true
	var queue: Array[Vector2i] = [cells[0]]
	pending.erase(cells[0])
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for step: Vector2i in NEIGHBORS:
			if pending.has(cell + step):
				pending.erase(cell + step)
				queue.append(cell + step)
	return pending.is_empty()


func _sorted(cells: Array[Vector2i]) -> Array[Vector2i]:
	var result: Array[Vector2i] = cells.duplicate()
	result.sort()
	return result


func _same_plan(a: Array[DistrictSector], b: Array[DistrictSector]) -> bool:
	if a.size() != b.size():
		return false
	for i: int in a.size():
		if a[i].blocks != b[i].blocks or a[i].territory != b[i].territory or a[i].wedge != b[i].wedge:
			return false
	return true


func _reaches_border(plan: Array[DistrictSector], index: int) -> bool:
	var ring: int = 0
	for sector: DistrictSector in plan:
		for cell: Vector2i in sector.territory:
			ring = maxi(ring, CityLayout.ring_of(cell))
	for cell: Vector2i in plan[index].blocks:
		if CityLayout.ring_of(cell) == ring:
			return true
	return false


## Quarteirões por bairro com 200 jogos falsos, lidos do retrato da 15.2, na
## ordem do world_profile (bairro sem jogos = 0).
func _fake_200_counts(ids: Array[String]) -> Array[int]:
	var portrait: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	var districts: Dictionary = portrait["cases"]["200"]["districts"]
	var counts: Array[int] = []
	for id: String in ids:
		counts.append(districts[id]["blocks"].size() if districts.has(id) else 0)
	return counts


## Planta vista de cima (norte em cima): maiúscula = quarteirão, minúscula =
## vaga, # = pórtico, + = praça.
func _print_map(label: String, plan: Array[DistrictSector], ids: Array[String], counts: Array[int]) -> void:
	var symbol: Dictionary[Vector2i, String] = {}
	var ring: int = 0
	for i: int in plan.size():
		var letter: String = LETTERS[i % LETTERS.length()]
		for cell: Vector2i in plan[i].territory:
			symbol[cell] = letter.to_lower()
			ring = maxi(ring, CityLayout.ring_of(cell))
		for cell: Vector2i in plan[i].blocks:
			symbol[cell] = letter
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
