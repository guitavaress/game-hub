extends SceneTree
## Teste do CENTRO DE PEDRA (Fase 28.5), com a biblioteca inventada e a física de verdade.
##
## O centro sozinho, em cada qualidade:
##   - o que está de pé é o que a planta diz, e nada de sólido fica fora dela;
##   - nenhum telhado passa da altura da planta, e nada desenhado atravessa um caminho;
##   - nenhuma fachada tem porta que abre;
##   - a ponta sem jogo tem o portão fechado e nenhuma rua; a com jogo, a rua inteira;
##   - a biblioteca que muda abre e fecha o arco, sem mexer em mais nada, e só com o jogador longe;
##   - na Leve há menos luzes, e nenhuma faz sombra; trocar a qualidade vale na hora;
##   - de dia nenhuma luz está acesa; de noite, o meio da praça, os arcos e as ruas têm luz;
##   - nenhum pedaço da montagem trava um quadro.
## O centro na cidade, com 0 e com 200 jogos:
##   - um corpo dá a volta na praça e sai pelos arcos abertos; no fechado, ele para na grade;
##   - não há canto onde alguém fique preso: de todo chão livre se chega à volta da fonte;
##   - a praça antiga saiu inteira.

const PIECE_MS: float = 50.0
const BODY_RADIUS: float = 0.35
const BODY_HEIGHT: float = 1.7
## Quanto o que é sólido pode passar do chão da planta (m).
const SLACK: float = 0.32
## O passo da grade da busca de chão livre (m).
const GRID: float = 0.25

var failures: int = 0
var _fake: GDScript = load("res://tests/fake_library.gd")
var _plan: CenterPlan


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	_plan = CenterPlan.create(Profiles.world())
	var games: Array[SteamGame] = _fake.install(root, 200, false, true)
	for level: String in ["alta", "media", "leve"]:
		await _check_alone(level, games)
	for count: int in [0, 200]:
		await _check_in_city(count)
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


func _check(what: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", what])
	if not ok:
		failures += 1


# --- O centro sozinho --------------------------------------------------------------

func _check_alone(level: String, games: Array[SteamGame]) -> void:
	print("\n== o centro sozinho, na %s ==" % level)
	# Só jogos de uma ponta: as outras três começam fechadas, menos a do lugar próprio, que
	# abre com os jogos da conta.
	var by_tip := _games_by_tip(games)
	var first: CenterPlan.Exit = _plan.exits[1]
	var second: CenterPlan.Exit = _plan.exits[2]
	var on_disk: Array[SteamGame] = games.filter(func(game: SteamGame) -> bool: return game.app_id in by_tip[first.tip.id])
	var library := root.get_node("SteamLibrary")
	library._games = on_disk
	library._games_by_id.clear()
	for game: SteamGame in on_disk:
		library._games_by_id[game.app_id] = game
	_fake.set_account(root, games)
	_fake.set_on_disk(root, by_tip[first.tip.id])
	var center: Node3D = load("res://worlds/city/center/center.gd").new()
	root.add_child(center)
	center.setup(_plan, level)
	var slowest := 0.0
	var pieces := 0
	var more := true
	while more:
		var from := Time.get_ticks_usec()
		more = center.build_next()
		# A primeira chamada de cada peça lê o modelo do disco: fora da conta do quadro só no
		# primeiro centro.
		slowest = maxf(slowest, (Time.get_ticks_usec() - from) / 1000.0)
		pieces += 1
		await process_frame
	_check("nenhum pedaço da montagem trava um quadro (%d pedaços, o maior %.0f ms)" % [pieces, slowest], slowest < PIECE_MS)
	for i: int in 3:
		await physics_frame

	var own: CenterPlan.Exit = _plan.exits[0]
	_check("com jogo, o arco está aberto; sem nenhum, fechado",
			center.is_open(first.tip.id) and not center.is_open(second.tip.id)
			and not center.is_open(_plan.exits[3].tip.id) and not center.is_open(_plan.exits[4].tip.id))
	_check("a ponta com lugar próprio abre com os jogos da conta, sem nenhum no disco", center.is_open(own.tip.id))
	_check_standing(center, [first])
	_check_heights(center)
	_check_no_doors(center)
	_check_dressing(center, level)
	_check_lights(center, level)
	if level == "alta":
		await _check_flips(center, games, by_tip)
		await _check_quality(center)
	center.queue_free()
	await process_frame
	await process_frame


func _games_by_tip(games: Array[SteamGame]) -> Dictionary[String, Array]:
	var result: Dictionary[String, Array] = {}
	for exit: CenterPlan.Exit in _plan.exits:
		result[exit.tip.id] = []
		for game: SteamGame in games:
			if root.get_node("GameCategories").get_category_id(game.app_id) in exit.tip.categories:
				result[exit.tip.id].append(game.app_id)
	return result


## O que a planta põe no chão com estes arcos abertos.
func _expected(open_exits: Array) -> Array[CenterPlan.Piece]:
	var street: Array[CenterPlan.Piece] = []
	for exit: CenterPlan.Exit in _plan.exits:
		if exit in open_exits:
			continue
		for list: Array in [exit.houses, exit.walls, exit.lamps, exit.trees]:
			street.append_array(list)
	return _plan.pieces().filter(func(piece: CenterPlan.Piece) -> bool:
		return not piece in street and piece.kind != CenterPlan.Kind.TOWER and piece.kind != CenterPlan.Kind.METRO)


func _check_standing(center: Node3D, open_exits: Array) -> void:
	var expected := _expected(open_exits)
	var space := root.world_3d.direct_space_state
	var absent: Array[String] = []
	for piece: CenterPlan.Piece in expected:
		for rect: Rect2 in piece.rects:
			var middle := piece.place * Vector3(rect.get_center().x, 0.3, rect.get_center().y)
			if piece.kind == CenterPlan.Kind.FACADE and (piece as CenterPlan.Facade).has_arcade:
				middle += -piece.place.basis.z  # a galeria é oca
			if _solids_at(space, middle).is_empty():
				absent.append("%s em %v" % [CenterPlan.Kind.keys()[piece.kind], middle.snappedf(0.1)])
	_check("tudo o que a planta tem está de pé (%d coisas; faltam %s)" % [expected.size(), absent.slice(0, 4)], absent.is_empty())

	# O contrário, numa grade: todo sólido na altura de quem anda está num lugar da planta.
	var stray: Array[String] = []
	var gardens: Array[CenterPlan.Exit] = _plan.exits.filter(func(exit: CenterPlan.Exit) -> bool: return not center.is_open(exit.tip.id))
	for x: float in range(-128, 129):
		for z: float in range(-128, 129):
			var spot := Vector3(x / 2.0, 1.0, z / 2.0)
			for height: float in [0.3, 1.0]:
				spot.y = height
				if _solids_at(space, spot).is_empty():
					continue
				var is_ours := expected.any(func(piece: CenterPlan.Piece) -> bool: return piece.distance_to(spot) <= SLACK)
				# O portão fechado e as árvores do jardim atrás dele.
				is_ours = is_ours or gardens.any(func(exit: CenterPlan.Exit) -> bool:
					var local := exit.arch.place.affine_inverse() * spot
					return absf(local.x) < 6.0 and -local.z > -0.3 and -local.z < 13.0)
				if not is_ours:
					stray.append("%v" % spot)
	_check("e nada de sólido está fora dela %s" % [stray.slice(0, 5)], stray.is_empty())

	var closed: Array[String] = []
	var bare: Array[String] = []
	for exit: CenterPlan.Exit in _plan.exits:
		var gate_spot := exit.arch.place * Vector3(1.2, 1.2, 0.0)
		var is_shut := not _solids_at(space, gate_spot).is_empty()
		var street := center.get_node_or_null("Street_%s" % exit.tip.id)
		var garden := center.get_node_or_null("Garden_%s" % exit.tip.id)
		if is_shut == center.is_open(exit.tip.id) or (street != null) != center.is_open(exit.tip.id) or (garden == null) != center.is_open(exit.tip.id):
			closed.append(exit.tip.id)
		if not center.is_open(exit.tip.id):
			for piece: CenterPlan.Piece in exit.houses:
				if not _solids_at(space, piece.place * Vector3(0.0, 1.0, -3.0)).is_empty():
					bare.append(exit.tip.id)
	_check("portão de ferro só no arco fechado, rua só no aberto %s" % [closed], closed.is_empty())
	_check("nenhuma casa de pé na rua de um arco fechado %s" % [bare], bare.is_empty())


func _solids_at(space: PhysicsDirectSpaceState3D, spot: Vector3) -> Array[Dictionary]:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = spot
	query.collision_mask = 1
	return space.intersect_point(query, 4)


## Cada peça desenhada: [o lugar no mundo, a caixa dela no espaço da malha].
func _drawn(center: Node3D) -> Array[Array]:
	var pieces: Array[Array] = []
	for part: Node in center.get_children():
		if not ("placed" in part):
			continue
		for item: Array in part.placed:
			pieces.append([(part as Node3D).global_transform * (item[0] as Transform3D), item[1]])
	return pieces


func _check_heights(center: Node3D) -> void:
	var tall: Array[String] = []
	var in_way: Array[String] = []
	var houses: Array[CenterPlan.Facade] = _plan.facades.duplicate()
	houses.append_array(_plan.exits[1].houses)
	var drawn := _drawn(center)
	for item: Array in drawn:
		var box: AABB = (item[0] as Transform3D) * (item[1] as AABB)
		var middle := box.get_center()
		for house: CenterPlan.Facade in houses:
			if house.distance_to(middle) == 0.0 and box.end.y > house.height + 0.05:
				tall.append("%.1f de %.1f m em %v" % [box.end.y, house.height, middle.snappedf(0.1)])
	_check("nenhum telhado passa da altura da planta (%d peças; %s)" % [drawn.size(), tall.slice(0, 3)], tall.is_empty())
	# Um corpo em pé no meio de cada caminho não toca em nada desenhado (o arco passa por cima).
	for lane: CenterPlan.Lane in _plan.lanes:
		var length := lane.from.distance_to(lane.to)
		if lane.from.length() > CenterPlan.ARCH_RADIUS and not center.is_open(_tip_of_lane(lane)):
			continue
		var is_to_metro := absf(length - (CenterPlan.METRO_RADIUS - CenterPlan.METRO_RECT.end.y - CenterPlan.LOOP_RADIUS)) < 0.01
		for step: int in ceili(length / 0.5):
			var spot := lane.from.move_toward(lane.to, step * 0.5)
			var body := AABB(spot + Vector3(-0.3, 0.3, -0.3), Vector3(0.6, 1.5, 0.6))
			for item: Array in drawn:
				var place: Transform3D = item[0]
				var local: AABB = item[1]
				# O arco e o portão são maiores que o vão: a física já os confere.
				if local.size.y >= 5.0 or is_to_metro or not (place * local).intersects(body):
					continue
				var inv := place.affine_inverse()
				var local_body := AABB(inv * (spot + Vector3(0.0, 1.05, 0.0)) - Vector3(0.3, 0.75, 0.3), Vector3(0.6, 1.5, 0.6))
				if local.intersects(local_body):
					in_way.append("%v" % spot.snappedf(0.1))
	_check("e nada desenhado fica no meio de um caminho %s" % [in_way.slice(0, 4)], in_way.is_empty())


func _tip_of_lane(lane: CenterPlan.Lane) -> String:
	for exit: CenterPlan.Exit in _plan.exits:
		if exit.gate.origin.distance_to(lane.to) < 0.1:
			return exit.tip.id
	return ""


func _check_no_doors(center: Node3D) -> void:
	var portals := center.find_children("*", "", true, false).filter(func(node: Node) -> bool:
		return node is Area3D or node.is_in_group("game_portal") or node.is_in_group("interactable"))
	var space := root.world_3d.direct_space_state
	var open: Array[int] = []
	for i: int in _plan.facades.size():
		var facade := _plan.facades[i]
		for x: float in range(1, roundi(facade.size.x), 2):
			var from := facade.place * Vector3(x - facade.size.x / 2.0, 1.2, 1.0)
			var query := PhysicsRayQueryParameters3D.create(from, facade.place * Vector3(x - facade.size.x / 2.0, 1.2, -3.0), 1)
			if space.intersect_ray(query).is_empty():
				open.append(i)
	_check("nenhuma fachada tem porta que abre (%d portais, vãos em %s)" % [portals.size(), open], portals.is_empty() and open.is_empty())


# --- As luzes e a qualidade -----------------------------------------------------------

func _check_lights(center: Node3D, level: String) -> void:
	center.set_night(0.0)
	center.set_windows(0.0)
	var lights: Array[OmniLight3D] = center.get_lights()
	_check("de dia, nenhuma das %d luzes está acesa" % lights.size(), not lights.any(func(light: OmniLight3D) -> bool: return light.visible))
	center.set_night(1.0)
	center.set_windows(1.0)
	var lit := lights.filter(func(light: OmniLight3D) -> bool: return light.visible)
	var shadows := lit.filter(func(light: OmniLight3D) -> bool: return light.shadow_enabled)
	print("  na %s: %d luzes acesas, %d com sombra" % [level, lit.size(), shadows.size()])
	if level == "leve":
		_check("na Leve há menos luzes, e nenhuma faz sombra", lit.size() < lights.size() * 0.7 and shadows.is_empty())
	else:
		_check("todas acendem à noite, e só na Alta há sombra", lit.size() == lights.size() and shadows.is_empty() == (level != "alta"))
	var dark: Array[String] = []
	var spots: Dictionary[String, Vector3] = {"a volta": Vector3(0.0, 1.0, CenterPlan.LOOP_RADIUS), "a volta do outro lado": Vector3(0.0, 1.0, -CenterPlan.LOOP_RADIUS)}
	for exit: CenterPlan.Exit in _plan.exits:
		spots["o arco " + exit.tip.id] = exit.arch.place * Vector3(0.0, 1.0, 3.0)
	for along: float in [30.0, 42.0, 52.0, 60.0]:
		spots["a rua a %.0f m" % along] = CenterPlan.facing(_plan.exits[1].tip.heading, along).origin + Vector3.UP
	for spot: String in spots:
		if not lit.any(func(light: OmniLight3D) -> bool: return light.global_position.distance_to(spots[spot]) < light.omni_range * 0.85):
			dark.append(spot)
	_check("a volta, os arcos e a rua têm luz de noite %s" % [dark], dark.is_empty())
	_check("as luzes da praça não entram na casa da torre", lights.all(func(light: OmniLight3D) -> bool:
		return light.light_cull_mask & load("res://worlds/home/home.gd").INTERIOR_LAYER_MASK == 0))


func _check_quality(center: Node3D) -> void:
	var config := root.get_node("AppConfig")
	var before: String = config.get_quality()
	center.set_night(1.0)
	var dressing: Node3D = center.get_dressing()
	var counts: Array[int] = []
	var dress_counts: Array[int] = []
	var dress_shadows: Array[int] = []
	var dress_lights: Array[int] = []
	for level: String in ["leve", "alta"]:
		config.set_quality(level)
		await process_frame
		counts.append(center.get_lights().filter(func(light: OmniLight3D) -> bool: return light.visible).size())
		counts.append(center.get_lights().filter(func(light: OmniLight3D) -> bool: return light.visible and light.shadow_enabled).size())
		dress_counts.append(dressing.get_visible_instance_count())
		dress_shadows.append(dressing.get_shadow_casting_count())
		dress_lights.append((dressing.lights as Array).filter(func(light: OmniLight3D) -> bool: return light.visible).size())
	config.set_quality(before)
	_check("trocar a qualidade vale na hora (luzes e sombras na Leve e na Alta: %s)" % [counts],
			counts[0] < counts[2] and counts[1] == 0 and counts[3] > 0)
	_check("o acabamento troca na hora (enfeites %s, sombras %s, luzes fonte %s)" % [dress_counts, dress_shadows, dress_lights],
			dress_counts[0] > 0 and dress_counts[0] < dress_counts[1]
			and dress_shadows[0] == 0 and dress_shadows[1] > 0
			and dress_lights[0] == 0 and dress_lights[1] == dressing.lights.size())


# --- O acabamento do centro (28.13) ------------------------------------------------

func _check_dressing(center: Node3D, level: String) -> void:
	var dressing: Node3D = center.get_dressing()
	_check("CenterDressing montado em lotes MultiMesh (%s)" % level, dressing != null
			and dressing.get_core_root().get_child_count() > 0
			and dressing.get_extra_root().get_child_count() > 0
			and dressing.get_core_root().get_children().all(func(n: Node) -> bool: return n is MultiMeshInstance3D)
			and dressing.get_extra_root().get_children().all(func(n: Node) -> bool: return n is MultiMeshInstance3D))
	if dressing == null:
		return
	var kinds: Dictionary[StringName, int] = {}
	for item: Array in dressing.placed:
		var kind: StringName = item[2]
		kinds[kind] = kinds.get(kind, 0) + 1
	var needed: Array[StringName] = [&"awning", &"cafe_table", &"cafe_chair", &"flower_box", &"vine", &"grass", &"leaves"]
	var missing := needed.filter(func(k: StringName) -> bool: return kinds.get(k, 0) == 0)
	_check("todas as famílias de enfeites existem (%s; faltam %s)" % [kinds, missing], missing.is_empty())

	var visible_now: int = dressing.get_visible_instance_count()
	var total_placed: int = dressing.placed.size()
	var shadows_now: int = dressing.get_shadow_casting_count()
	center.set_night(1.0)
	var extra_lights: Array = dressing.lights
	var lit_extra := extra_lights.filter(func(light: OmniLight3D) -> bool: return light.visible)
	var shadow_extra := extra_lights.filter(func(light: OmniLight3D) -> bool: return light.shadow_enabled)
	if level == "leve":
		_check("na Leve reduz enfeites (%d de %d), zero luzes extras (%d) e zero sombras (%d)" % [visible_now, total_placed, lit_extra.size(), shadows_now],
				visible_now > 0 and visible_now < total_placed and lit_extra.is_empty() and shadows_now == 0 and shadow_extra.is_empty())
	else:
		_check("na %s mostra todos os %d enfeites e %d luzes quentes perto da fonte sem sombra" % [level, visible_now, lit_extra.size()],
				visible_now == total_placed and lit_extra.size() == extra_lights.size() and extra_lights.size() >= 2 and shadow_extra.is_empty())
	center.set_night(0.0)
	center.set_windows(0.0)
	_check("de dia, nenhuma luz extra da fonte fica acesa", not extra_lights.any(func(light: OmniLight3D) -> bool: return light.visible))

	# Conferência espacial contra caminhos, paradas, pombos, cachorro, robôs e portas.
	var chores_script: GDScript = load("res://worlds/city/center/center_chores.gd")
	var house_script: GDScript = load("res://worlds/city/center/center_house.gd")
	var caretakers_script: GDScript = load("res://components/caretakers/caretakers.gd")
	var life: RefCounted = chores_script.create(_plan)
	var stops := PackedVector3Array()
	for stop: FriendPlace.Stop in life.place.stops:
		for spot: Transform3D in stop.spots:
			stops.append(spot.origin)
		for entry: Vector3 in stop.entries:
			stops.append(entry)
	var chores := PackedVector3Array()
	for chore: RefCounted in life.chores:
		chores.append(chore.spot.origin)
		if chore.target.is_finite():
			chores.append(chore.target)
		if chore.kind == caretakers_script.Kind.LEAVES:
			chores.append(chore.spot * Vector3(0.0, 0.0, caretakers_script.PILE_FROM))
	var dog_spots := PackedVector3Array()
	for sniff: Transform3D in life.dog_sniffs:
		dog_spots.append(sniff.origin)
	for rest: Transform3D in life.dog_rests:
		dog_spots.append(rest.origin)

	var facade_doors: Array[Vector3] = []
	for facade: CenterPlan.Facade in _plan.facades:
		var door_x: float = (float(house_script.door_bay(facade)) + 0.5) * float(house_script.MODULE) - facade.size.x / 2.0
		facade_doors.append(facade.place * Vector3(door_x, 0.0, 0.6))
		if facade.has_arcade:
			facade_doors.append(facade.place * Vector3(door_x, 0.0, -CenterKit.ARCADE_GALLERY + 0.6))

	var bad_cafe: Array[String] = []
	var bad_awning: Array[String] = []
	var bad_sky: Array[String] = []
	var bad_ledge: Array[String] = []
	for item: Array in dressing.placed:
		var place: Transform3D = item[0]
		var local_box: AABB = item[1]
		var kind: StringName = item[2]
		var box := place * local_box
		var pos := place.origin
		var flat_r := Vector2(pos.x, pos.z).length()

		# Cilindro livre de voo dos pombos: raio 5..7,5 m e altura 4,6..7,4 m.
		if kind not in [&"grass", &"leaves"]:
			var box_r_min := INF
			var box_r_max := 0.0
			for cx: float in [box.position.x, box.end.x]:
				for cz: float in [box.position.z, box.end.z]:
					var cr := Vector2(cx, cz).length()
					box_r_min = minf(box_r_min, cr)
					box_r_max = maxf(box_r_max, cr)
			if box.end.y >= 4.6 and box.position.y <= 7.4 and box_r_max >= 5.0 and box_r_min <= 7.5:
				bad_sky.append("%s em %v" % [kind, pos.snappedf(0.1)])

		if kind in [&"cafe_table", &"cafe_chair"]:
			if _plan.is_on_path(pos, 0.5) or absf(flat_r - CenterStops.WALK_RADIUS) < CenterStops.WALK_HALF + 0.5:
				bad_cafe.append("caminho:%v" % pos.snappedf(0.1))
			if _min_flat(pos, stops) < 1.1:
				bad_cafe.append("parada:%v" % pos.snappedf(0.1))
			if _min_flat(pos, life.pigeon_points) < 1.2:
				bad_cafe.append("pombo:%v" % pos.snappedf(0.1))
			if _min_flat(pos, dog_spots) < 1.0:
				bad_cafe.append("cachorro:%v" % pos.snappedf(0.1))
			if _min_flat(pos, chores) < 1.0:
				bad_cafe.append("robo:%v" % pos.snappedf(0.1))
			if _min_flat_arr(pos, facade_doors) < 1.05 or _plan.tower.distance_to(pos) < 1.4 or _plan.metro.distance_to(pos) < 1.8:
				bad_cafe.append("porta:%v" % pos.snappedf(0.1))
			for exit: CenterPlan.Exit in _plan.exits:
				if Vector2(pos.x - exit.arch.place.origin.x, pos.z - exit.arch.place.origin.z).length() < 3.0:
					bad_cafe.append("arco:%v" % pos.snappedf(0.1))

		if kind == &"awning":
			# Nenhum toldo na frente de porta de fachada, torre, metrô ou arco.
			var front_center := place * Vector3(0.0, 0.0, 0.6)
			if _min_flat_arr(front_center, facade_doors) < 1.1 or _plan.tower.distance_to(front_center) < 1.2 or _plan.metro.distance_to(front_center) < 1.5:
				bad_awning.append("porta:%v" % front_center.snappedf(0.1))
			for exit: CenterPlan.Exit in _plan.exits:
				if Vector2(front_center.x - exit.arch.place.origin.x, front_center.z - exit.arch.place.origin.z).length() < 3.2:
					bad_awning.append("arco:%v" % front_center.snappedf(0.1))

		if kind == &"flower_box":
			for ledge: Transform3D in life.pigeon_ledges:
				if pos.distance_to(ledge.origin) < 0.85:
					bad_ledge.append("%v" % pos.snappedf(0.1))

	_check("mesas e cadeiras livres de caminhos, paradas, bichos, robôs e portas %s" % [bad_cafe.slice(0, 4)], bad_cafe.is_empty())
	_check("nenhum toldo na frente de porta, torre, metrô ou arco %s" % [bad_awning.slice(0, 4)], bad_awning.is_empty())
	_check("nenhum enfeite invade o céu livre de 5–7,5 m dos pombos %s" % [bad_sky.slice(0, 4)], bad_sky.is_empty())
	_check("nenhuma floreira ocupa um beiral noturno dos pombos %s" % [bad_ledge.slice(0, 4)], bad_ledge.is_empty())


static func _min_flat(point: Vector3, list: PackedVector3Array) -> float:
	var best := INF
	for other: Vector3 in list:
		best = minf(best, Vector2(point.x - other.x, point.z - other.z).length())
	return best


static func _min_flat_arr(point: Vector3, list: Array[Vector3]) -> float:
	var best := INF
	for other: Vector3 in list:
		best = minf(best, Vector2(point.x - other.x, point.z - other.z).length())
	return best


# --- A biblioteca que muda ----------------------------------------------------------------

## Onde está cada coisa: o nó e o lugar dele, menos os das pontas em "but".
func _photo(center: Node3D, but: Array[String]) -> Dictionary[int, Transform3D]:
	var result: Dictionary[int, Transform3D] = {}
	for part: Node in center.get_children():
		if part.name in [&"Pigeons", &"Dog", &"Caretakers"]:
			continue
		if but.any(func(id: String) -> bool: return String(part.name).ends_with("_" + id)):
			continue
		for node: Node in [part] + part.find_children("*", "Node3D", true, false):
			result[node.get_instance_id()] = (node as Node3D).global_transform
	return result


func _settle(center: Node3D, seconds: float = 20.0) -> float:
	var slowest := 0.0
	var until := Time.get_ticks_msec() + seconds * 1000.0
	await process_frame
	while center.is_processing() and Time.get_ticks_msec() < until:
		await process_frame
		slowest = maxf(slowest, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	for i: int in 3:
		await physics_frame
	return slowest


func _check_flips(center: Node3D, games: Array[SteamGame], by_tip: Dictionary[String, Array]) -> void:
	print("  -- a biblioteca muda --")
	var watch := root.get_node("InstallWatch")
	var tip: String = _plan.exits[2].tip.id
	var changes: Array = []
	center.exit_changed.connect(func(id: String, is_open: bool) -> void: changes.append([id, is_open]))
	center.set_night(1.0)
	var before := _photo(center, [tip])

	_fake.set_state(root, by_tip[tip][0], watch.State.DOWNLOADING)
	await _settle(center)
	_check("um jogo baixando ainda não abre o arco", not center.is_open(tip) and changes.is_empty())
	_fake.set_state(root, by_tip[tip][0], watch.State.READY)
	var slowest := await _settle(center)
	_check("o primeiro jogo pronto abre o arco e levanta a rua (o maior quadro: %.0f ms)" % slowest,
			center.is_open(tip) and changes == [[tip, true]] and slowest < PIECE_MS)
	_check("e nada mais anda", _photo(center, [tip]) == before)
	_check("a rua nova já nasce com a luz da hora", (center.get_node("Street_" + tip).lights as Array).any(
			func(light: OmniLight3D) -> bool: return light.visible and light.light_energy > 1.0))
	_check_standing(center, [_plan.exits[1], _plan.exits[2]])
	_fake.set_state(root, by_tip[tip][1], watch.State.READY)
	await _settle(center)
	_check("o segundo jogo não refaz nada", changes.size() == 1)

	# Com o jogador na rua, ela espera ele sair.
	var player := CharacterBody3D.new()
	player.add_to_group("player")
	root.add_child(player)
	player.global_position = CenterPlan.facing(_plan.exits[2].tip.heading, 35.0).origin
	for app_id: int in by_tip[tip].slice(0, 2):
		_fake.set_state(root, app_id, watch.State.NONE)
	await _settle(center, 1.5)
	_check("sem nenhum jogo, a rua espera o jogador sair dela", center.is_open(tip) and center.get_node_or_null("Street_" + tip) != null)
	paused = true
	player.global_position = Vector3(0.0, 0.0, 8.0)
	await _settle(center, 0.5)
	_check("com o mundo em pausa, nada muda", center.is_open(tip))
	paused = false
	await _settle(center)
	_check("com ele na praça, o arco fecha", not center.is_open(tip) and changes.size() == 2)
	_check("e nada mais andou", _photo(center, [tip]) == before)
	_check_standing(center, [_plan.exits[1]])

	# A biblioteca muda de ideia no meio da troca.
	_fake.set_state(root, by_tip[tip][0], watch.State.READY)
	for i: int in 4:
		await process_frame
	_fake.set_state(root, by_tip[tip][0], watch.State.NONE)
	await _settle(center)
	_check("quem instala e tira na mesma hora não deixa nada pela metade", not center.is_open(tip) and changes.size() == 2
			and center.get_node_or_null("Garden_" + tip) != null and center.get_child_count() == 11)

	# A conta chega sem RPG nenhum: a ponta do lugar próprio fecha.
	var own: String = _plan.exits[0].tip.id
	_fake.set_account(root, games.filter(func(game: SteamGame) -> bool: return not game.app_id in by_tip[own]))
	root.get_node("OwnedGames").loaded.emit()
	await _settle(center)
	_check("a conta sem jogo da ponta com lugar próprio fecha o arco dela", not center.is_open(own))
	_fake.set_account(root, games)
	root.get_node("OwnedGames").loaded.emit()
	await _settle(center)
	_check("e com ele de volta, abre", center.is_open(own))
	player.free()


# --- O centro na cidade ----------------------------------------------------------------------

func _check_in_city(count: int) -> void:
	print("\n== na cidade, com %d jogos ==" % count)
	_fake.install(root, count, false, true)
	if count == 0:
		_fake.set_account(root, [] as Array[SteamGame])
	var city: Node3D = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	for i: int in 5:
		await physics_frame
	var center: Node3D = city.get_node("Center")
	var open := _plan.exits.filter(func(exit: CenterPlan.Exit) -> bool: return center.is_open(exit.tip.id))
	_check("%d arcos abertos" % open.size(), open.size() == (0 if count == 0 else 5))
	_check("a coluna do relógio, o chafariz e as floreiras de antes saíram", city.get_node_or_null("ClockTower") == null
			and city.get_node_or_null("Fountain") == null and city.get_node_or_null("PlazaCornerPlanter") == null
			and city.find_children("*", "CSGShape3D", true, false).filter(func(node: Node3D) -> bool:
				return Vector2(node.global_position.x, node.global_position.z).length() < CenterPlan.PLAZA_RADIUS).is_empty())
	_check_floor()
	await _check_walk(center)
	_check_pockets(city)
	city.queue_free()
	await process_frame
	await process_frame


## Há chão embaixo de quem anda, no mesmo nível, da fonte até o portão de cada rua aberta.
func _check_floor() -> void:
	var space := root.world_3d.direct_space_state
	var holes: Array[String] = []
	for lane: CenterPlan.Lane in _plan.lanes:
		var length := lane.from.distance_to(lane.to)
		for step: int in ceili(length):
			var spot := lane.from.move_toward(lane.to, step)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.6, spot + Vector3.DOWN, 1))
			if hit.is_empty() or absf((hit["position"] as Vector3).y) > 0.1:
				holes.append("%v" % spot.snappedf(0.1))
	_check("o chão dos caminhos é plano, sem buraco nem degrau %s" % [holes.slice(0, 4)], holes.is_empty())


## Um corpo de verdade: a volta da fonte e, de cada arco, para fora e de volta.
func _check_walk(center: Node3D) -> void:
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY_RADIUS
	capsule.height = BODY_HEIGHT
	shape.shape = capsule
	shape.position.y = BODY_HEIGHT / 2.0
	body.add_child(shape)
	root.add_child(body)
	body.global_position = Vector3(0.0, 0.1, -CenterPlan.LOOP_RADIUS)
	await physics_frame
	var lost: Array[String] = []
	for i: int in range(1, 37):
		var ahead := Heightfield.direction_of(TAU * i / 36.0) * CenterPlan.LOOP_RADIUS
		if not await _walk_to(body, Vector3(ahead.x, 0.0, ahead.y)):
			lost.append("a volta, a %d graus" % (i * 10))
	for exit: CenterPlan.Exit in _plan.exits:
		var heading := exit.tip.heading
		body.global_position = CenterPlan.facing(heading, CenterPlan.LOOP_RADIUS).origin + Vector3.UP * 0.1
		var gets_out := await _walk_to(body, CenterPlan.facing(heading, 30.0).origin)
		if gets_out != center.is_open(exit.tip.id):
			lost.append("o arco %s" % exit.tip.id)
		if not gets_out and absf(body.global_position.length() - CenterPlan.ARCH_RADIUS + 0.5) > 0.2:
			lost.append("a grade de %s (parou a %.1f m)" % [exit.tip.id, body.global_position.length()])
	_check("um corpo dá a volta na fonte e sai pelos arcos abertos, e só por eles %s" % [lost], lost.is_empty())
	body.free()


func _walk_to(body: CharacterBody3D, goal: Vector3) -> bool:
	const SPEED: float = 9.0
	var stuck := 0
	while stuck < 12:
		var ahead := goal - body.global_position
		ahead.y = 0.0
		if ahead.length() < 0.25:
			return true
		var from := body.global_position
		body.velocity = ahead.normalized() * minf(SPEED, ahead.length() * 60.0) + Vector3.DOWN * 3.0
		body.move_and_slide()
		stuck = stuck + 1 if body.global_position.distance_to(from) < 0.02 else 0
		await physics_frame
	return false


## O chão livre em volta da praça é um só: a busca sai da volta da fonte, e nenhum pedaço em que
## um corpo cabe fica de fora. O tanque da fonte não conta: dele se sai pulando a beira.
func _check_pockets(city: Node3D) -> void:
	var space := root.world_3d.direct_space_state
	var cylinder := CylinderShape3D.new()
	cylinder.radius = BODY_RADIUS
	cylinder.height = 1.2
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = cylinder
	query.collision_mask = 1
	var skip: Array[RID] = []
	for node: Node in get_nodes_in_group("player"):
		skip.append((node as CollisionObject3D).get_rid())
	query.exclude = skip
	var half := roundi(34.0 / GRID)
	var free: Dictionary[Vector2i, bool] = {}
	for x: int in range(-half, half + 1):
		for z: int in range(-half, half + 1):
			var spot := Vector3(x * GRID, 0.95, z * GRID)
			if Vector2(spot.x, spot.z).length() < CenterPlan.FOUNTAIN_RADIUS:
				continue
			query.transform.origin = spot
			if space.intersect_shape(query, 1).is_empty():
				free[Vector2i(x, z)] = true
	var start := Vector2i(roundi(CenterPlan.LOOP_RADIUS / GRID), 0)
	var queue: Array[Vector2i] = [start]
	var seen: Dictionary[Vector2i, bool] = {start: true}
	var steps: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN,
			Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]
	while not queue.is_empty():
		var at: Vector2i = queue.pop_back()
		for side: Vector2i in steps:
			var next := at + side
			if not free.has(next) or seen.has(next):
				continue
			if side.x != 0 and side.y != 0:
				query.transform.origin = Vector3((at.x + side.x * 0.5) * GRID, 0.95, (at.y + side.y * 0.5) * GRID)
				if not space.intersect_shape(query, 1).is_empty():
					continue
			seen[next] = true
			queue.append(next)
	# O saguão e a cabine da torre têm porta própria: não são canto do centro.
	var tower := _plan.tower
	var lost := free.keys().filter(func(cell: Vector2i) -> bool:
		return not seen.has(cell) and tower.distance_to(Vector3(cell.x * GRID, 0.0, cell.y * GRID)) > 0.0)
	var where: Array = lost.slice(0, 200).map(func(cell: Vector2i) -> Vector2: return Vector2(cell) * GRID)
	_check("de todo chão livre se chega à volta da fonte (%d de %d pontos presos: %s)" % [lost.size(), free.size(), where.slice(0, 5)],
			lost.is_empty() if _is_any_open(city) else _is_outside(where))


func _is_any_open(city: Node3D) -> bool:
	return _plan.exits.any(func(exit: CenterPlan.Exit) -> bool: return city.get_node("Center").is_open(exit.tip.id))


## Sem nenhum arco aberto, a praça é fechada: o que sobra tem de estar todo do lado de fora.
func _is_outside(spots: Array) -> bool:
	return spots.all(func(spot: Vector2) -> bool: return spot.length() > CenterPlan.PLAZA_RADIUS)
