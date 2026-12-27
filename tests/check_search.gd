extends SceneTree
## Teste da busca com Tab e da faixa de luz até a porta (P2.18).
##
## Na vila (26.9): da praça, de outro bairro, do metrô, de dentro da vila, da trilha e da
## cabana, a rota chega à porta certa (uma casa ou o castelo) sem atravessar parede
## nenhuma; dali para a cidade, também. E a volta de um jogo apaga a faixa.

const BALATRO := 2379780
const PITCH := 38.0  # CityLayout.BLOCK_PITCH
const CONFIG: String = "user://config.cfg"
const RouteWalls: GDScript = preload("res://tests/route_walls.gd")

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(1.0).timeout  # a tela termina de clarear
	var player = city.get_node("Player")
	var search = player.get_game_search()
	var menu = player.get_pause_menu()
	var guide = city.get_node("RouteGuide")

	print("\n== Tab abre, Tab e Esc fecham ==")
	await _press("search_game")
	_check("abriu e pausou", search.is_open() and paused)
	print("   sem texto (mais perto primeiro): ", search.get_result_names().slice(0, 4))
	await _press("search_game")
	_check("Tab fechou", not search.is_open() and not paused)
	await _press("search_game")
	await _press("release_mouse")
	_check("Esc fechou a busca sem abrir o menu", not search.is_open() and not menu.is_open() and not paused)

	print("\n== filtro ==")
	search.open()
	search.set_query("bal")
	_check("'bal' -> Balatro primeiro", search.get_result_names().size() > 0 and search.get_result_names()[0] == "Balatro")
	search.set_query("BALATRO")
	_check("sem ligar para maiúsculas", search.get_result_names().size() == 1)
	_check("sem ligar para acentos", search._fold("Pokémon Açaí") == "pokemon acai")
	search.set_query("zzzz")
	_check("nada encontrado -> aviso", search.get_result_names().is_empty() and search._empty.visible)

	print("\n== escolher acende a faixa pelas ruas ==")
	search.set_query("balatro")
	search.choose_selected()
	await process_frame
	_check("fechou e acendeu a faixa", not search.is_open() and guide.has_route())
	var portal = city.get_node("Building_%d/GamePortal" % BALATRO)
	var points: PackedVector3Array = guide.route_points(player.global_position, portal)
	print("   rota: ", points)
	var straight := true
	for i in range(1, points.size() - 2):
		var a := points[i]
		var b := points[i + 1]
		if absf(a.x - b.x) > 0.01 and absf(a.z - b.z) > 0.01:
			straight = false
	_check("trechos pelas ruas só em linha reta (norte-sul ou leste-oeste)", straight)
	var on_streets := true
	for i in range(1, points.size() - 1):
		var p := points[i]
		if not (_on_street(p.x) or _on_street(p.z)):
			on_streets = false
	_check("pontos do meio no meio de uma rua", on_streets)
	var length: float = 0.0
	for i in points.size() - 1:
		length += points[i].distance_to(points[i + 1])
	print("   %.0f m, %d manchas" % [length, guide.get_mark_count()])
	_check("uma mancha a cada 2 m", absi(guide.get_mark_count() - roundi(length / 2.0)) <= 1)
	var mark: Decal = guide.get_child(0)
	var neon: Color = root.get_node("GameCategories").get_neon_color("cartas")
	_check("na cor do bairro", Color(mark.modulate, 1.0).is_equal_approx(neon))

	print("\n== some ao chegar ==")
	player.global_position = portal.global_position + portal.global_transform.basis.z * 1.0
	for i in 30:
		await process_frame
	_check("faixa apagou", not guide.has_route())

	print("\n== some depois de 60 s ==")
	guide.show_route(player, city.get_node("Building_413150/GamePortal"))
	var lifetime: float = guide._lifetime
	_check("a faixa dura 60 s, ou o tempo de andar até lá (%.0f s)" % lifetime, lifetime >= 60.0)
	guide._started_ms -= int(lifetime * 1000.0) - 5000
	for i in 5:
		await process_frame
	_check("5 s antes do fim, ela continua acesa", guide.has_route())
	guide._started_ms -= 6000
	for i in 5:
		await process_frame
	_check("faixa apagou", not guide.has_route())

	await _check_village(city, player, guide)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


# --- A vila (26.9) -------------------------------------------------------------

func _check_village(city: Node, player: Node3D, guide: Node) -> void:
	print("\n== a rota na vila ==")
	var had_config := FileAccess.file_exists(CONFIG)
	var backup := FileAccess.get_file_as_bytes(CONFIG) if had_config else PackedByteArray()
	root.get_node("AppConfig").set_home_theme("cabana")
	for i in 600:
		if city.get_home_cabin() != null:
			break
		await process_frame
	for i in 5:
		await physics_frame
	var cabin: Node3D = city.get_home_cabin()
	var village: Node3D = get_first_node_in_group(&"village")
	_check("a cidade de teste tem a vila e a cabana", cabin != null and village != null)
	if cabin == null or village == null:
		return
	var plan: VillagePlan = village.get_plan()
	var terrain: Node3D = city._backdrop_terrain()
	var trail: PackedVector3Array = terrain.trail_world_points()
	var in_town: Array[Node] = []
	var in_village: Array[Node] = []
	for portal: Node in get_nodes_in_group("game_portal"):
		if portal.app_id > 0:
			(in_village if village.is_ancestor_of(portal) else in_town).append(portal)

	# De onde se sai. As da vila: no caminho e atrás de casas da primeira e da segunda fila.
	var from: Dictionary[String, Vector3] = {
		"praça": Vector3(0.0, 0.0, 8.0), "praça, a oeste": Vector3(-9.0, 0.0, 2.0),
		"o caminho da vila": plan.path.sample_baked(lerpf(plan.gate.offset, plan.castle.offset, 0.6)),
		"atrás da 6ª casa": plan.houses[5].place * Vector3(0.0, 0.0, -plan.houses[5].size.y / 2.0 - 1.0),
		"atrás da 20ª casa": plan.houses[19].place * Vector3(0.0, 0.0, -plan.houses[19].size.y / 2.0 - 1.0),
		"atrás da 2ª fila": plan.back_houses[1].place * Vector3(0.0, 0.0, -plan.back_houses[1].size.y / 2.0 - 1.0),
		"meio da trilha": trail[trail.size() / 2], "alto da trilha": trail[-1],
		"cabana": cabin.get_stairs_foot(),
	}
	for stop: Node3D in get_nodes_in_group("transit_stop"):
		from["metrô %s" % stop.name] = stop.get_exit_transform().origin
	for i: int in range(0, in_town.size(), 4):
		from["porta de outro bairro %d" % i] = in_town[i].get_return_transform().origin

	# Aonde se vai: toda porta da vila, as 24 casas (com ou sem jogo hoje) e o castelo.
	var to: Dictionary[String, Transform3D] = {
		"castelo": Transform3D(plan.castle.place.basis, plan.castle.front())}
	for i: int in plan.houses.size():
		to["%dª casa" % (i + 1)] = plan.houses[i].place.translated_local(Vector3(0.0, 0.0, plan.houses[i].walls().y / 2.0 + 0.7))
	for portal: Node in in_village:
		to["porta %d" % portal.app_id] = portal.global_transform
	_check("%d saídas e %d chegadas" % [from.size(), to.size()], from.size() >= 15 and in_village.size() >= 2)

	var walls: Array[String] = []
	var lost: Array[String] = []
	var wrong_gate: Array[String] = []
	var off_path: Array[String] = []
	for start: String in from:
		for goal: String in to:
			var points: PackedVector3Array = guide.points_to(from[start], to[goal])
			var label := "%s -> %s" % [start, goal]
			for hit: String in RouteWalls.hits(root.world_3d, points):
				walls.append("%s: %s" % [label, hit])
			if not points[0].is_equal_approx(from[start]) or not points[-1].is_equal_approx(to[goal].origin):
				lost.append(label)
			if from[start].z > plan.gate.place.origin.z:
				if not RouteWalls.crosses_gate_once(points, plan, village.GATE_OPENING):
					wrong_gate.append(label)
				if goal == "castelo" and RouteWalls.share_on_path(points, plan) < 0.98:
					off_path.append(label)
	_report("nenhuma rota até a vila bate em parede, mureta, árvore ou poste", walls)
	_report("toda rota sai do jogador e acaba na porta escolhida", lost)
	_report("quem vem da cidade entra só pelo portão, uma vez", wrong_gate)
	_report("e segue a curva do caminho", off_path)
	var straight := Vector3(0.0, 0.0, 8.0).distance_to(plan.castle.front())
	var walked: float = RouteWalls.length(guide.points_to(Vector3(0.0, 0.0, 8.0), to["castelo"]))
	_check("da praça ao castelo, sem dar volta (%.0f m; em linha reta, %.0f m)" % [walked, straight], walked < straight * 1.25)

	# E da vila para a cidade.
	walls.clear()
	lost.clear()
	wrong_gate.clear()
	for start: String in ["o caminho da vila", "atrás da 6ª casa", "alto da trilha", "cabana"]:
		for portal: Node in in_town:
			var points: PackedVector3Array = guide.route_points(from[start], portal)
			var label := "%s -> %s" % [start, portal.get_parent().name]
			# Só até as ruas: dali em diante é a rota de sempre.
			var town := 0
			while points[town].z < plan.gate.place.origin.z + 3.0:
				town += 1
			for hit: String in RouteWalls.hits(root.world_3d, points.slice(0, town + 1)):
				walls.append("%s: %s" % [label, hit])
			if not RouteWalls.crosses_gate_once(points, plan, village.GATE_OPENING):
				wrong_gate.append(label)
			if Vector2(points[-1].x - portal.global_position.x, points[-1].z - portal.global_position.z).length() > 0.01:
				lost.append(label)
	_report("da vila para a cidade, a rota também não bate em nada", walls)
	_report("sai só pelo portão", wrong_gate)
	_report("e chega à porta certa", lost)

	print("\n== a volta do jogo ==")
	var door: Node = in_village[-1]
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 8.0)))
	guide.show_route(player, in_town[0])
	_check("há uma faixa para outro lugar", guide.has_route())
	root.get_node("GameLauncher").session_ended.emit(door.app_id, null, true, "")
	await process_frame
	_check("o jogador volta à porta da casa do jogo", player.global_position.distance_to(door.get_return_transform().origin) < 0.5)
	_check("e a faixa antiga some", not guide.has_route())
	guide.show_route_to(player, to["castelo"], Color.WHITE)
	_check("a faixa até o castelo acende e aponta para ele", guide.has_route()
			and guide.get_target_position().is_equal_approx(plan.castle.front()))
	guide.clear_route()

	if had_config:
		var file := FileAccess.open(CONFIG, FileAccess.WRITE)
		file.store_buffer(backup)
		file.close()


## Uma lista de erros vazia = certo. Mostra só os primeiros.
func _report(label: String, wrong: Array[String]) -> void:
	for line: String in wrong.slice(0, 6):
		print("   ", line)
	_check("%s (erros: %d)" % [label, wrong.size()], wrong.is_empty())


func _on_street(value: float) -> bool:
	var k := value / PITCH - 0.5
	return absf(k - roundf(k)) < 0.001


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	await process_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
