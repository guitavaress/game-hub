extends SceneTree
## Teste da vila entre a cidade e a montanha (Fase 26.5).
##
## Cobre:
##   - 1, 8, 24 e 200 jogos no bairro: todo jogo tem UMA porta, os 24 mais jogados
##     moram nas casas da beira do caminho (o primeiro, a mais perto do portão), o
##     resto ganha a porta provisória do castelo, e dá para chegar a pé em todas;
##   - a mata não entra em casa nenhuma nem no caminho, e a Leve tem menos árvores e
##     menos luzes; nenhuma luz da vila faz sombra;
##   - a montanha atrás da vila existe da menor à maior cidade, com trilha;
##   - na cidade de verdade: o jogador anda da praça ao mirante sem parar em nada, a
##     volta do jogo cai na mesma porta, e trocar a qualidade refaz a montanha no
##     mesmo lugar;
##   - sem nenhum jogo do bairro, não há vila nem montanha, e a mureta fica inteira.

const PLACE_ID: String = "rpg"
## A meia-borda da cidade com 1 a 5 anéis de quarteirões (CityLayout.half_extent).
const HALVES: Array[float] = [62.0, 100.0, 138.0, 176.0, 214.0]
## A malha da busca de passagem (m) e o corpo que anda nela (o do jogador).
const GRID: float = 0.5
const BODY_RADIUS: float = 0.4
## O tempo da caminhada corre mais depressa, com o mesmo passo de física.
const WALK_SPEEDUP: int = 6

var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	var place := Profiles.district(PLACE_ID).place
	_check("o bairro mora num lugar próprio (o dado, no perfil)", place != null)
	if place != null:
		for count: int in [1, 8, 24, 200]:
			await _check_count(place, count)
		await _check_levels(place)
		_check_mountain(place)
		await _check_city()
		await _check_empty()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


# --- Só a vila ---------------------------------------------------------------

## "count" jogos de mentira; as horas são 100 x a ordem, embaralhadas, e os dois
## últimos empatam em -1 (a Steam não sabe).
func _games(count: int) -> Array[SteamGame]:
	var games: Array[SteamGame] = []
	var minutes := {}
	for i: int in count:
		var game := SteamGame.new()
		game.app_id = 9500000 + i
		game.name = "Jogo Falso %03d" % (i + 1)
		games.append(game)
		if i < count - 2:
			minutes[game.app_id] = 100 * ((i * 7) % count + 1)
	load("res://tests/fake_library.gd").set_playtimes(root, minutes)
	return games


func _build(place: PlaceSpec, half: float, games: Array[SteamGame], level: String) -> Node3D:
	var village: Node3D = load("res://worlds/city/village/village.gd").new()
	root.add_child(village)
	village.setup(place, half, PLACE_ID, games, Profiles.district(PLACE_ID).biome, level)
	while village.build_next():
		pass
	return village


func _check_count(place: PlaceSpec, count: int) -> void:
	print("\n== %d jogo(s) ==" % count)
	var games := _games(count)
	var library := root.get_node("SteamLibrary")
	var village := _build(place, HALVES[0], games, "alta")
	var plan: VillagePlan = village.get_plan()

	var by_house: Array[Node] = []
	var by_wall: Array[Node] = []
	var ids := {}
	for portal: Node in get_nodes_in_group("game_portal"):
		var shell := portal.get_parent()
		ids[portal.get("app_id")] = true
		if shell.get_parent() == village:
			by_house.append(shell)
		else:
			by_wall.append(shell)
	_check("cada jogo tem a sua porta, e só uma", ids.size() == count and by_house.size() + by_wall.size() == count)
	_check("%d nas casas e %d no castelo" % [by_house.size(), by_wall.size()],
			by_house.size() == mini(count, plan.houses.size()))
	var scenery := village.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("SceneryHouse_"))
	_check("as casas que sobram são de cenário",
			scenery.size() == plan.houses.size() - by_house.size() + plan.back_houses.size())

	# As casas na ordem do caminho: as horas só descem, e a primeira tem o maior número.
	var in_order := true
	for i: int in by_house.size():
		var app_id: int = by_house[i].game.app_id
		in_order = in_order and (by_house[i] as Node3D).position.is_equal_approx(plan.houses[i].place.origin)
		if i > 0:
			in_order = in_order and maxi(library.get_playtime_minutes(app_id), 0) \
					<= maxi(library.get_playtime_minutes(by_house[i - 1].game.app_id), 0)
	_check("a casa mais perto do portão é a do jogo com mais horas", in_order)

	await physics_frame
	await physics_frame
	var reached := _walkable(plan)
	var closed: Array[String] = []
	for portal: Node in get_nodes_in_group("game_portal"):
		var spot: Vector3 = portal.get_return_transform().origin
		if not reached.has(_cell(Vector2(spot.x, spot.z))):
			closed.append(portal.get_parent().name)
	_check("dá para chegar a pé em toda porta %s" % [closed], closed.is_empty())
	_check("e atravessar o castelo até o pé da trilha", reached.has(_cell(Vector2(0.0, plan.trail_start.z + 1.5))))
	_check("ninguém sai da vila para o vazio", not reached.keys().any(func(cell: Vector2i) -> bool:
			return absf(cell.x * GRID) > village.LIMIT_X))
	village.free()
	await process_frame


## A mata e as luzes, por qualidade gráfica.
func _check_levels(place: PlaceSpec) -> void:
	print("\n== a mata e as luzes ==")
	var trees: Array[int] = []
	var lit: Array[int] = []
	for level: String in ["leve", "media", "alta"]:
		var village := _build(place, HALVES[0], _games(8), level)
		var plan: VillagePlan = village.get_plan()
		var forest: Node3D = village.get_trees()
		var spots: Array = forest.get_transforms()
		trees.append(spots.size())
		village.set_night(1.0)
		var lights := village.find_children("*", "OmniLight3D", true, false)
		lit.append(lights.filter(func(l: Light3D) -> bool: return l.is_visible_in_tree() and l.light_energy > 0.0).size())
		if level == "alta":
			var lots: Array[VillagePlan.Lot] = plan.houses + plan.back_houses + ([plan.tower, plan.gate, plan.castle] as Array[VillagePlan.Lot])
			var in_house := 0
			var on_path := 0
			for tree: Transform3D in spots:
				var at := Vector2(tree.origin.x, tree.origin.z)
				var crown: float = tree.basis.x.length() * forest.crown_radius()
				if at.y < plan.gate.place.origin.z and plan.distance_to_path(at) < crown + VillagePlan.PATH_WIDTH / 2.0 - 0.5:
					on_path += 1
				for lot: VillagePlan.Lot in lots:
					var local: Vector3 = lot.place.affine_inverse() * tree.origin
					if absf(local.x) < lot.size.x / 2.0 + crown - 0.01 and absf(local.z) < lot.size.y / 2.0 + crown - 0.01:
						in_house += 1
			_check("nenhuma copa dentro de casa, torre ou castelo (%d de %d)" % [in_house, spots.size()], in_house == 0 and spots.size() > 200)
			_check("nem por cima do caminho (%d)" % on_path, on_path == 0)
			_check("nenhuma luz da vila faz sombra, e todas têm alcance curto", lights.all(func(l: OmniLight3D) -> bool:
					return not l.shadow_enabled and l.omni_range <= 20.0 and l.distance_fade_enabled))
			village.set_night(0.0)
			village.set_windows(0.0)
			_check("de dia, os lampiões da rua ficam apagados", village._lights.all(func(l: Light3D) -> bool: return not l.visible))
		village.free()
		await process_frame
	print("   árvores: %s; luzes acesas à noite: %s" % [trees, lit])
	_check_details(place)
	_check("menos árvores na Leve que na Média, e na Média que na Alta", trees[0] < trees[1] and trees[1] < trees[2])
	_check("menos luzes na Leve", lit[0] < lit[2])


## De longe, a vila larga só a peça miúda: parede, canto e telhado se desenham sempre.
func _check_details(place: PlaceSpec) -> void:
	var village := _build(place, 100.0, _games(24), "alta")
	var big: Array[Mesh] = []
	for piece: StringName in VillageKit.piece_names():
		if String(piece).begins_with("Wall_") or String(piece).begins_with("Roof_") or String(piece).begins_with("Corner_"):
			big.append(VillageKit.mesh(piece))
	var lost := 0
	var small := 0
	for lot: Node in village.get_children():
		if lot is MultiMeshInstance3D and (lot as MultiMeshInstance3D).visibility_range_end > 0.0:
			small += 1
			if (lot as MultiMeshInstance3D).multimesh.mesh in big:
				lost += 1
	_check("a peça miúda some de longe (%d lotes), a parede e o telhado não (%d)" % [small, lost], small > 50 and lost == 0)
	village.free()


func _cell(point: Vector2) -> Vector2i:
	return Vector2i((point / GRID).round())


## Os pontos do chão onde o corpo do jogador cabe e a que se chega do portão.
func _walkable(plan: VillagePlan) -> Dictionary[Vector2i, bool]:
	var body := CylinderShape3D.new()
	body.radius = BODY_RADIUS
	body.height = 1.5
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	var space := root.world_3d.direct_space_state
	# Só os lados: ao sul fica a mureta da cidade e ao norte a trilha, que aqui não existem.
	var area := plan.area.grow_individual(4.0, 0.0, 4.0, 0.0)
	var start := _cell(Vector2(plan.gate.place.origin.x, plan.gate.place.origin.z))
	var reached: Dictionary[Vector2i, bool] = {start: true}
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var from: Vector2i = open.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var to := from + step
			if reached.has(to) or not area.has_point(Vector2(to) * GRID):
				continue
			query.transform.origin = Vector3(to.x * GRID, 1.05, to.y * GRID)
			if space.intersect_shape(query, 1).is_empty():
				reached[to] = true
				open.append(to)
	return reached


# --- A montanha atrás dela ---------------------------------------------------

func _check_mountain(place: PlaceSpec) -> void:
	print("\n== a montanha recuada, da menor à maior cidade ==")
	var spec := Profiles.district(PLACE_ID).biome.backdrop
	var counts: Array[int] = [4, 4]
	var sector: DistrictSector = SectorLayout.plan(counts, 0, [], 0)[0]
	var first_chunks := 0
	for half: float in HALVES:
		var terrain: Node3D = load("res://worlds/city/biome/backdrop_terrain.gd").new()
		var ok: bool = terrain.setup(spec, sector, half, place)
		_check("borda a %.0f m: tem montanha e trilha" % half, ok)
		if ok:
			var plan := VillagePlan.create(place, half)
			var points: PackedVector3Array = terrain.trail_world_points()
			var foot := Vector2(points[0].x, points[0].z).distance_to(Vector2(plan.trail_start.x, plan.trail_start.z))
			var chunks: int = terrain._coords.size()
			if first_chunks == 0:
				first_chunks = chunks
			print("   raio %.0f a %.0f m, %d pedaços, a trilha a %.1f m do fim do caminho, mirante a %.0f m de altura"
					% [half + place.depth, terrain.field.outer_radius, chunks, foot, terrain.lookout_world().y])
			_check("a trilha começa onde o caminho da vila acaba", foot < 3.0)
			_check("a montanha não encolhe", terrain.field.outer_radius - half - place.depth >= place.mountain_room - 0.1)
			_check("nem dobra de custo", chunks < first_chunks * 2)
			_check_lookout(terrain)
		terrain.free()


## O mirante e o pé da trilha servem em toda cidade: a plataforma existe, com a vista
## livre de lanterna, e o quintal da cabana cabe e é plano.
func _check_lookout(terrain: Node3D) -> void:
	var deck_script: GDScript = load("res://worlds/city/biome/lookout_deck.gd")
	var along: Vector2 = deck_script.direction(terrain.field, terrain.trail)
	_check("o mirante tem a plataforma", along != Vector2.ZERO)
	var eye: Vector3 = deck_script.view_spot(terrain.field, terrain.trail, along)
	var closest := INF
	for lantern: Vector3 in deck_script.layout(deck_script.site(terrain.field, terrain.trail))["lanterns"]:
		closest = minf(closest, Vector2(lantern.x - eye.x, lantern.z - eye.z).length())
	_check("nenhuma lanterna na frente da vista (%.1f m)" % closest, closest >= 2.0)
	var yard: Rect2 = load("res://worlds/city/home_cabin.gd").yard()
	var fits: bool = terrain.reserve_trailhead(yard)
	_check("a cabana cabe no pé da trilha", fits)
	if not fits:
		return
	var spot: Transform3D = terrain.trailhead_spot()
	var worst := 0.0
	for i: int in 9:
		for j: int in 9:
			var p := spot * Vector3(yard.position.x + yard.size.x * i / 8.0, 0.0, yard.position.y + yard.size.y * j / 8.0)
			worst = maxf(worst, absf(terrain.field.surface_at(Vector2(p.x, p.z)) - spot.origin.y))
	_check("com o quintal plano (pior: %.2f m)" % worst, worst < 0.25)


# --- Na cidade ---------------------------------------------------------------

func _make_city(count: int, without_place: bool) -> Node:
	var games: Array = load("res://tests/fake_library.gd").install(root, count, true, true)
	if without_place:
		var store := root.get_node("StoreInfo")
		for game: SteamGame in games:
			if root.get_node("GameCategories").get_category_id(game.app_id) == PLACE_ID:
				store._cache[str(game.app_id)]["tags"] = [Profiles.district("acao").tags[0]]
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	return city


func _barriers(city: Node) -> int:
	return city.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Barrier")).size()


func _check_city() -> void:
	print("\n== na cidade ==")
	var city := await _make_city(27, false)
	var villages := get_nodes_in_group(&"village")
	_check("a cidade tem a vila", villages.size() == 1)
	if villages.is_empty():
		city.free()
		return
	var village: Node3D = villages[0]
	var plan: VillagePlan = village.get_plan()
	var half: float = city._backdrop_half
	_check("a vila começa na mureta da cidade", is_equal_approx(plan.gate.place.origin.z, -half))
	_check("a mureta tem um vão só, o do portão", _barriers(city) == 5)
	_check("o mapa conhece o chão da vila", city._map.zone_rects(PLACE_ID).any(
			func(zone: Rect2) -> bool: return zone.is_equal_approx(plan.area)))
	_check("nenhum prédio do bairro na grade", not city._district_cells.has(PLACE_ID)
			and city.get_node_or_null("DistrictGate_%s" % PLACE_ID) == null)

	await _check_return(city, village)
	await _check_quality(city, plan)
	await _check_walk(city, plan)
	city.queue_free()
	await process_frame
	await process_frame


func _check_return(city: Node, village: Node3D) -> void:
	var player = city.get_node("Player")
	var launcher := root.get_node("GameLauncher")
	var wrong: Array[String] = []
	for portal: Node in get_nodes_in_group("game_portal"):
		if not village.is_ancestor_of(portal):
			continue
		player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)))
		launcher.session_ended.emit(portal.get("app_id"), null, true, "")
		await physics_frame
		var door: Vector3 = portal.global_position
		var here: Vector3 = player.global_position
		if Vector2(here.x - door.x, here.z - door.z).length() > 3.5:
			wrong.append(portal.get_parent().name)
	_check("a volta do jogo cai na mesma porta %s" % [wrong], wrong.is_empty())


func _check_quality(city: Node, plan: VillagePlan) -> void:
	var config := root.get_node("AppConfig")
	var original: String = config.get_quality()
	var before: Node3D = city.get_node("BackdropTerrain_%s" % PLACE_ID)
	var foot: Vector3 = before.trail_world_points()[0]
	var trees: Node = city.get_node("Village_%s/Forest" % PLACE_ID)
	var far: float = trees.swap_distance(original, true)
	var other := "leve" if original != "leve" else "alta"
	config.set_quality(other)
	while city._backdrop_rebuilding:
		await process_frame
	var after: Node3D = city.get_node("BackdropTerrain_%s" % PLACE_ID)
	_check("trocar a qualidade refaz a montanha", after != before)
	_check("no mesmo lugar, atrás da vila", after.trail_world_points()[0].distance_to(foot) < 1.0
			and after.field.outer_radius > absf(plan.trail_start.z) + 200.0)
	_check("a mata da vila troca a árvore pela foto mais perto na Leve",
			(trees.swap_distance(other, true) < far) == (other == "leve"))
	config.set_quality(original)
	while city._backdrop_rebuilding:
		await process_frame


## Da praça ao mirante, correndo, com a física e as teclas de verdade.
func _check_walk(city: Node, plan: VillagePlan) -> void:
	var terrain: Node3D = city.get_node("BackdropTerrain_%s" % PLACE_ID)
	var route: PackedVector3Array = plan.path.get_baked_points()
	route.append_array(terrain.trail_world_points())
	var player = city.get_node("Player")
	player.set_indoors(false)
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, -15.0)))
	for i: int in 10:
		await physics_frame
	var ticks := Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = ticks * WALK_SPEEDUP
	Engine.time_scale = WALK_SPEEDUP
	Input.action_press("sprint")
	Input.action_press("move_forward")
	var near := 0
	var slowest := INF  # o menor avanço num segundo de caminhada (m)
	var slow_at := Vector3.ZERO
	var second_ago: Array[Vector3] = []
	var worst_off := 0.0
	var goal: Vector3 = terrain.lookout_world()
	for frame: int in ticks * 240:
		await physics_frame
		var here: Vector3 = player.global_position
		var best := INF
		for i: int in range(near, mini(near + 24, route.size())):
			var distance := Vector2(here.x - route[i].x, here.z - route[i].z).length()
			if distance < best:
				best = distance
				near = i
		if near > 0:
			worst_off = maxf(worst_off, best)
		second_ago.append(here)
		if second_ago.size() > ticks:
			var advance := here.distance_to(second_ago.pop_front())
			if advance < slowest and frame > ticks * 2:
				slowest = advance
				slow_at = here
		if near >= route.size() - 2 or here.distance_to(goal) < 4.0 or slowest < 0.2:
			break
		var ahead := near
		while ahead < route.size() - 1 and Vector2(here.x - route[ahead].x, here.z - route[ahead].z).length() < 1.8:
			ahead += 1
		player.rotation.y = atan2(here.x - route[ahead].x, here.z - route[ahead].z)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = ticks
	print("   chegou a %.1f m do mirante; o segundo mais lento: %.1f m, em %v; o mais longe do meio: %.2f m"
			% [player.global_position.distance_to(goal), slowest, slow_at, worst_off])
	_check("o jogador anda da praça ao mirante", near >= route.size() - 2 or player.global_position.distance_to(goal) < 4.0)
	_check("sem parar em nada (sempre mais de 2 m por segundo)", slowest > 2.0)


# --- Sem jogo do bairro ------------------------------------------------------

func _check_empty() -> void:
	print("\n== nenhum jogo do bairro ==")
	var city := await _make_city(12, true)
	_check("sem vila", get_nodes_in_group(&"village").is_empty())
	_check("sem montanha nem trilha", get_nodes_in_group(&"mountain_trail").is_empty())
	_check("a mureta fica inteira", _barriers(city) == 4)
	_check("cada jogo continua com a sua porta", get_nodes_in_group("game_portal").size() == 12)
	city.free()


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
