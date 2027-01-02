extends SceneTree
## Teste do metrô (Fase 8.6), com a biblioteca de verdade e com 200 jogos falsos:
##   - uma estação por bairro, mais a "Central" na praça;
##   - pisar na entrada abre o painel de linhas, com as OUTRAS estações na
##     ordem do mundo;
##   - escolher leva até a saída da estação certa (tela escura e som do trem);
##   - chegar não reabre o painel; sair e voltar reabre; Esc fecha;
##   - com um jogo abrindo, o painel não abre;
##   - com 200 jogos, toda porta fica a no máximo 180 m (pelas ruas) de uma
##     estação do seu bairro;
##   - a estação da vila fica no largo do portão, também numa cidade só de RPGs (26.9);
##   - as estações aparecem no mapa (marcos do world_map);
##   - com até 40 amigos na praça, nenhum deles fica na saída de uma estação.

const MAX_WALK := 180.0

var failures := 0
## O guia da cidade de agora: ele conhece as ruas e a vila (26.9).
var _guide: Node


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)  # sem os amigos de verdade
	print("== biblioteca de verdade ==")
	var city: Node = await _new_city()
	_check_central_stone_mouth(city)
	await _check_ride(city)
	_check_reach(city)
	print("== praça cheia de amigos ==")
	await _check_plaza_friends(city)
	city.queue_free()
	await process_frame

	print("== 200 jogos falsos ==")
	var library_script: GDScript = load("res://tests/fake_library.gd")
	library_script.install(root, 200)
	city = await _new_city()
	_check_reach(city)
	city.queue_free()
	await process_frame

	# Só o bairro que mora fora da grade: um PC novo, com um jogo ou poucos.
	for count: int in [1, 8]:
		print("== só o bairro da vila: %d jogo(s) ==" % count)
		await _check_village_alone(library_script, count)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


func _check_ride(city: Node) -> void:
	var player = city.get_node("Player")
	var panel = player.get_transit_panel()
	var launcher = root.get_node("GameLauncher")
	var fade = root.get_node("ScreenFade")
	var stops := _stops()
	var district_ids: Array = []
	for area: Dictionary in get_first_node_in_group("world_map").get_map_data()["areas"]:
		district_ids.append(area["id"])
	_check("%d estações: Central + %d bairros" % [stops.size(), district_ids.size()],
			stops.size() >= district_ids.size() + 1 and stops[0].stop_name == "Central")

	print("== pisar na Central abre o painel ==")
	var central = stops[0]
	await _walk_into(player, central)
	_check("o painel abriu e pausou", panel.is_open() and paused)
	var expected: PackedStringArray = []
	for stop in stops.slice(1):
		expected.append(stop.stop_name)
	_check("lista = as outras estações, na ordem %s" % str(panel.get_stop_names()), panel.get_stop_names() == expected)
	_check("com o painel aberto, a busca e o mapa não abrem",
			not player.get_game_search().can_open() and not player.get_world_map().can_open())

	await _press("release_mouse")
	_check("Esc fechou sem abrir o menu de pausa", not panel.is_open() and not player.get_pause_menu().is_open() and not paused)
	await _frames(5)
	_check("parado na entrada, não reabre", not panel.is_open())
	player.global_position = central.get_exit_transform().origin + Vector3(0, 0.1, 0)
	await _frames(5)
	await _walk_into(player, central)
	_check("saiu e voltou: reabre", panel.is_open())

	print("== viajar ==")
	var target = stops[1]
	panel.choose(0)
	_check("escolher fecha o painel e começa a viagem", not panel.is_open() and player.is_traveling())
	_check("toca o som do trem", panel._ride.playing)
	await create_timer(0.6).timeout
	_check("a tela está escura, com o nome da linha", fade.get_amount() > 0.9 and fade._message.text.contains(target.stop_name))
	await create_timer(2.6).timeout
	_check("a viagem terminou e a tela clareou", not player.is_traveling() and fade.get_amount() < 0.05)
	var exit: Transform3D = target.get_exit_transform()
	var arrived: float = Vector2(player.global_position.x - exit.origin.x, player.global_position.z - exit.origin.z).length()
	_check("chegou na saída de \"%s\" (a %.2f m)" % [target.stop_name, arrived], arrived < 0.3)
	_check("virado para fora da estação", (-player.global_basis.z).dot(target.global_basis.z) > 0.98)
	await _frames(10)
	_check("chegar não abre o painel", not panel.is_open())

	print("== com jogo abrindo, não abre ==")
	launcher.state = launcher.State.LAUNCHING
	player.global_position = target.get_exit_transform().origin + Vector3(0, 0.1, 0)
	await _frames(3)
	await _walk_into(player, target)
	_check("painel fechado", not panel.is_open())
	launcher.state = launcher.State.IDLE
	player.global_position = target.get_exit_transform().origin + Vector3(0, 0.1, 0)
	await _frames(3)


## Toda porta perto de uma estação do seu bairro; estações no mapa.
func _check_reach(city: Node) -> void:
	var stops := _stops()
	var categories := root.get_node("GameCategories")
	var by_color: Dictionary = {}
	for stop in stops.slice(1):
		if not by_color.has(stop.color):
			by_color[stop.color] = []
		by_color[stop.color].append(stop)
	var worst := 0.0
	var far := 0
	# 26.5: o bairro que mora fora da grade tem uma estação só, no largo do portão (o
	# plano da vila): o limite dele é andar do largo ao castelo e até a ponta da muralha,
	# pela rota de verdade (26.9).
	var village := get_first_node_in_group(&"village")
	var in_village := 0
	var worst_in_village := 0.0
	for node in get_nodes_in_group("game_portal"):
		if node.app_id <= 0:
			continue
		var neon: Color = categories.get_neon_color(categories.get_category_id(node.app_id))
		var best := INF
		for stop in by_color.get(neon, []):
			best = minf(best, _walk(stop.get_exit_transform().origin, node))
		if village != null and village.is_ancestor_of(node):
			in_village += 1
			worst_in_village = maxf(worst_in_village, best)
			continue
		worst = maxf(worst, best)
		if best > MAX_WALK:
			far += 1
	print("   %d estações; a porta mais longe fica a %.0f m da estação do bairro" % [stops.size(), worst])
	print("   na vila: %d portas, a mais longe a %.0f m da estação do largo" % [in_village, worst_in_village])
	_check("na vila, nenhuma porta passa do castelo", in_village > 0
			and worst_in_village > 20.0
			and worst_in_village < village.get_plan().path.get_baked_length() + village.LIMIT_X)
	_check("a porta mais longe da cidade foi medida (%.0f m)" % worst, worst > 10.0)
	_check_yard_station(by_color, categories, village)
	_check("toda porta a no máximo %d m de uma estação do bairro (longe: %d)" % [MAX_WALK, far], far == 0)
	var landmarks: Array = get_first_node_in_group("world_map").get_map_data()["landmarks"] \
			.filter(func(landmark: Dictionary) -> bool: return landmark["kind"] == "metro")
	_check("cada estação é um marco no mapa", landmarks.size() == stops.size())
	_check_names_and_details(stops, by_color, categories)
	var blocked := _blocked_exits()
	_check("a saída de toda estação está livre (bloqueadas: %d)" % blocked, blocked == 0)
	_check_clearance(city, stops)


## Uma cidade em que todo jogo é do bairro da vila: a estação dele fica no largo, com o
## chão livre em volta e o céu em cima (e não embaixo da montanha).
func _check_village_alone(library_script: GDScript, count: int) -> void:
	var tag := 0
	for profile: DistrictProfile in Profiles.world().districts:
		if profile.place != null:
			tag = profile.tags[0]
	var store := root.get_node("StoreInfo")
	for game: SteamGame in library_script.install(root, count, false, true):
		store._cache[str(game.app_id)]["tags"] = [tag]
	var city := await _new_city()
	var categories := root.get_node("GameCategories")
	var village: Node3D = get_first_node_in_group(&"village")
	_check("a cidade tem a vila", village != null)
	if village == null:
		return
	var neon: Color = categories.get_neon_color(village.category_id)
	var by_color: Dictionary = {neon: _stops().filter(func(stop: Node3D) -> bool: return stop.color == neon)}
	_check_yard_station(by_color, categories, village)
	var bounds: Rect2 = get_first_node_in_group("world_map").get_map_data()["bounds"]
	for stop: Node3D in by_color[neon]:
		var out: Vector3 = stop.get_exit_transform().origin
		_check("a saída fica dentro do mapa da cidade", bounds.has_point(Vector2(out.x, out.z)))
		var highest := -INF
		for side: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var ray := PhysicsRayQueryParameters3D.create(out + side + Vector3.UP * 100.0, out + side + Vector3.DOWN * 5.0, 1)
			var hit := root.world_3d.direct_space_state.intersect_ray(ray)
			highest = maxf(highest, hit["position"].y if not hit.is_empty() else INF)
		_check("na saída só há chão, sem nada em cima (o mais alto a %.1f m)" % highest, highest < 0.3)
	var blocked := _blocked_exits()
	_check("a saída de toda estação está livre (bloqueadas: %d)" % blocked, blocked == 0)
	_check_clearance(city, _stops())
	city.queue_free()
	await process_frame


## A estação do bairro que mora fora da grade (26.9): uma só, no largo, perto do portão
## (20 m) e com o caminho livre na frente dela.
func _check_yard_station(by_color: Dictionary, categories: Node, village: Node3D) -> void:
	var stations: Array = by_color.get(categories.get_neon_color(village.category_id), [])
	_check("a vila tem uma estação só", stations.size() == 1)
	var plan: VillagePlan = village.get_plan()
	var gate := plan.gate.place.origin
	for stop: Node3D in stations:
		var away := gate.distance_to(stop.global_position)
		_check("ela fica no largo do portão, do lado de fora (a %.0f m dele)" % away,
				stop.global_position.z > gate.z and absf(stop.global_position.x) < CityLayout.BLOCK_PITCH / 2.0 and away < 45.0)
		_check("sem tampar o caminho", plan.distance_to_path(Vector2(stop.global_position.x, stop.global_position.z))
				> VillagePlan.PATH_WIDTH / 2.0 + 2.0)


## Nome só com o bairro (sem "· 2"), detail com "praça", e a soma dos
## "N jogos perto" das estações do bairro = os jogos PRONTOS dele (26.10): os da estante do
## castelo entram, a porta apagada não.
func _check_names_and_details(stops: Array, by_color: Dictionary, categories: Node) -> void:
	var bad_name := 0
	var bad_detail := 0
	for stop in stops:
		if stop.stop_name.contains("·"):
			bad_name += 1
		if stop != stops[0] and not stop.detail.contains("praça"):
			bad_detail += 1
	_check("nenhum nome de estação tem \"·\" (%d)" % bad_name, bad_name == 0)
	_check("todo detail de estação de bairro diz \"praça\" (%d)" % bad_detail, bad_detail == 0)
	var ready: Dictionary = {}
	var watch := root.get_node("InstallWatch")
	for game: SteamGame in root.get_node("OwnedGames").get_games():
		if watch.state_of(game.app_id) == watch.State.READY:
			var neon: Color = categories.get_neon_color(categories.get_category_id(game.app_id))
			ready[neon] = int(ready.get(neon, 0)) + 1
	var regex := RegEx.create_from_string("(\\d+) jogos? perto")
	var wrong := 0
	for neon: Color in by_color:
		var sum := 0
		for stop in by_color[neon]:
			var found := regex.search(stop.detail)
			sum += int(found.get_string(1)) if found != null else 0
		if sum != int(ready.get(neon, 0)):
			wrong += 1
			print("   soma errada: ", sum, " x ", ready.get(neon, 0))
		if by_color[neon].size() >= 2:
			for stop in by_color[neon]:
				print("   ", stop.stop_name, " | ", stop.detail)
	_check("a soma dos \"jogos perto\" de cada bairro = os prontos dele (erros: %d)" % wrong, wrong == 0)
	# Ordem: dentro do bairro, a mais perto da praça (Central) vem primeiro e é
	# a "perto da praça"; o painel e os atalhos 1-9 seguem o "order".
	var plaza := Vector2(stops[0].position.x, stops[0].position.z)
	var out_of_order := 0
	for neon: Color in by_color:
		var line: Array = by_color[neon].duplicate()
		line.sort_custom(func(a, b) -> bool: return a.order < b.order)
		if not line[0].detail.begins_with("perto da praça"):
			out_of_order += 1
		for k in range(1, line.size()):
			var before := Vector2(line[k - 1].position.x, line[k - 1].position.z).distance_to(plaza)
			var after := Vector2(line[k].position.x, line[k].position.z).distance_to(plaza)
			if after < before:
				out_of_order += 1
				print("   fora de ordem: ", line[k].stop_name, " | ", line[k].detail)
	_check("estações do bairro em ordem crescente de distância da praça (erros: %d)" % out_of_order, out_of_order == 0)


## A boca de cada estação não encosta em nada sólido nem em poste, placa,
## pórtico ou porta; a calçada na frente dela continua livre.
func _check_clearance(city: Node, stops: Array) -> void:
	var footprint: Rect2 = load("res://worlds/city/metro_entrance.gd").footprint()
	var touching := 0
	var sidewalk_blocked := 0
	for stop in stops:
		var own: RID = stop.get_node("Body").get_rid()
		if _overlaps(stop, footprint, own):
			touching += 1
			print("   encosta em algo: ", stop.stop_name)
		# Calçada na frente da boca: da fachada até a beira da rua (2 m).
		if _overlaps(stop, Rect2(-1.6, 0.0, 3.2, 2.0), own):
			sidewalk_blocked += 1
			print("   calçada bloqueada: ", stop.stop_name)
	_check("nenhuma boca de estação encosta em algo sólido (%d)" % touching, touching == 0)
	_check("a calçada na frente de cada estação está livre (%d)" % sidewalk_blocked, sidewalk_blocked == 0)

	# Prédios: pela planta (o tamanho de cada casca), e não pela física, porque a
	# colisão do prédio é só a casca de fora (uma caixa de teste pode cair entre
	# as paredes sem tocar nenhuma).
	var over_buildings := 0
	for node in get_nodes_in_group("game_portal"):
		var shell: Node3D = node.get_parent()
		if not ("size" in shell):
			continue
		for stop in stops:
			var corners: Array[Vector2] = []
			for corner in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
				var world: Vector3 = shell.global_transform * (corner * shell.size / 2.0)
				var local: Vector3 = stop.global_transform.affine_inverse() * world
				corners.append(Vector2(local.x, local.z))
			var rect := Rect2(corners[0], Vector2.ZERO)
			for corner in corners:
				rect = rect.expand(corner)
			if rect.intersects(footprint.grow(0.3)):
				over_buildings += 1
				print("   em cima de um prédio: ", stop.stop_name)
	_check("nenhuma boca de estação a menos de 30 cm de um prédio (%d)" % over_buildings, over_buildings == 0)

	var near := {"StreetLight": 1.5, "StreetSign": 1.5, "DistrictGate": 2.5, "GamePortal": 3.0}
	var too_close: Array[String] = []
	for node in city.find_children("*", "Node3D", true, false):
		var script: Script = node.get_script()
		if script == null or not near.has(script.get_global_name()):
			continue
		for stop in stops:
			var local: Vector3 = stop.global_transform.affine_inverse() * node.global_position
			var distance := _rect_distance(footprint, Vector2(local.x, local.z))
			if distance < near[script.get_global_name()]:
				too_close.append("%s perto de %s (%.1f m)" % [stop.stop_name, script.get_global_name(), distance])
	for line in too_close.slice(0, 5):
		print("   ", line)
	_check("longe de postes, placas, pórticos e portas (%d)" % too_close.size(), too_close.is_empty())


func _overlaps(stop, rect: Rect2, own: RID) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(rect.size.x, 1.6, rect.size.y)
	query.shape = box
	var center := Vector3(rect.get_center().x, 1.0, rect.get_center().y)
	query.transform = Transform3D(stop.global_basis, stop.global_transform * center)
	query.collision_mask = 1
	query.exclude = [own]
	return not stop.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Distância de um ponto até um retângulo (0 se estiver dentro).
static func _rect_distance(rect: Rect2, point: Vector2) -> float:
	var dx := maxf(maxf(rect.position.x - point.x, 0.0), point.x - rect.end.x)
	var dy := maxf(maxf(rect.position.y - point.y, 0.0), point.y - rect.end.y)
	return Vector2(dx, dy).length()


func _walk(from: Vector3, portal) -> float:
	var points: PackedVector3Array = _guide.route_points(from, portal)
	var length := 0.0
	for k in points.size() - 1:
		length += points[k].distance_to(points[k + 1])
	return length


func _stops() -> Array:
	var stops: Array = get_nodes_in_group("transit_stop")
	stops.sort_custom(func(a, b) -> bool: return a.order < b.order)
	return stops


## Leva o jogador para o meio da entrada e espera a física perceber.
func _walk_into(player, stop) -> void:
	player.global_position = stop.get_entry_position()
	await _frames(4)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	await process_frame


## De 1 a 40 amigos online na praça (fora de qualquer jogo): nenhum fica em
## cima da saída de uma estação. Com mais de 10, a roda ganha uma segunda
## volta, que passa pela saída da Central. Devolve os amigos de antes.
func _check_plaza_friends(city: Node) -> void:
	var service = root.get_node("FriendsService")
	var before: Array[SteamFriend] = []
	before.assign(service.get_online_friends())
	var worst_total := 0
	for total in [1, 10, 11, 15, 20, 30, 40]:
		var friends: Array[SteamFriend] = []
		for i in total:
			var friend := SteamFriend.new()
			friend.steam_id = "765611900000%05d" % i
			friend.name = "Amigo %d" % i
			friend.status = SteamFriend.Status.ONLINE
			friends.append(friend)
		service._set_friends(friends)
		await physics_frame
		await physics_frame
		if _blocked_exits() > 0 and worst_total == 0:
			worst_total = total
	_check("com até 40 amigos na praça, nenhuma saída de estação fica bloqueada (falhou com %d)" % worst_total,
			worst_total == 0)
	service._set_friends(before)
	await physics_frame


## Fase 28.7: a Central usa a boca de pedra e ferro (CenterKit.metro_mouth) no lugar
## do CenterPlan.metro, com a escada livre até 2,25 m e duas luzes quentes sem sombra
## (desligadas na qualidade Leve, trocando na hora); as dos bairros continuam modernas.
func _check_central_stone_mouth(city: Node) -> void:
	var stops := _stops()
	var central: Node3D = stops[0]
	var plan_metro: Transform3D = city._center.metro.place
	_check("a Central fica exatamente onde o CenterPlan.metro manda",
			central.is_central()
			and central.global_position.distance_to(plan_metro.origin) < 0.01
			and central.global_basis.z.is_equal_approx(plan_metro.basis.z))
	_check("as estações dos bairros não são centrais",
			stops.slice(1).all(func(s: Node) -> bool: return not s.is_central()))

	var mouth_mesh := CenterKit.mesh(&"metro_mouth")
	var glass_mesh := CenterKit.glass(&"metro_mouth")
	var has_mouth := false
	var has_glass_no_shadow := false
	var box_meshes := 0
	for child: Node in central.get_children():
		if child is MultiMeshInstance3D:
			var mm := (child as MultiMeshInstance3D).multimesh
			if mm != null and mm.mesh == mouth_mesh and mm.instance_count == 1:
				has_mouth = true
			elif mm != null and mm.mesh == glass_mesh and mm.instance_count == 1:
				has_glass_no_shadow = (child as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif child is MeshInstance3D and (child as MeshInstance3D).mesh is BoxMesh:
			box_meshes += 1
	_check("a Central usa metro_mouth e o vidro sem sombra, sem o guarda-corpo antigo",
			has_mouth and has_glass_no_shadow and box_meshes == 0)
	var front_sign: Label3D = central.get_node_or_null("StationName")
	var back_sign: Label3D = central.get_node_or_null("StationNameBack")
	_check("a placa esmaltada da Central tem o nome dos dois lados",
			front_sign != null and back_sign != null
			and front_sign.text.contains("CENTRAL") and back_sign.text == front_sign.text)

	var district_modern := true
	for stop: Node3D in stops.slice(1):
		var has_totem_boxes := false
		for child: Node in stop.find_children("*", "MeshInstance3D", true, false):
			if (child as MeshInstance3D).mesh is BoxMesh:
				has_totem_boxes = true
		var has_stone := not stop.find_children("*", "MultiMeshInstance3D", true, false).is_empty()
		var has_lights := not stop.find_children("*", "Light3D", true, false).is_empty()
		district_modern = district_modern and has_totem_boxes and not has_stone and not has_lights
	_check("as estações dos bairros continuam modernas e sem luz extra", district_modern)

	# Escada da Central livre até 2,25 m: tanto na malha montada quanto na física (Body e cidade).
	var metro_script: GDScript = load("res://worlds/city/metro_entrance.gd")
	var opening: Vector2 = metro_script.OPENING
	var solid_faces := mouth_mesh.get_faces()
	for idx: int in solid_faces.size():
		solid_faces[idx] *= 100.0
	var tri := TriangleMesh.new()
	tri.create_from_faces(solid_faces)
	var space := central.get_world_3d().direct_space_state
	var blocked_mesh := 0
	var blocked_phys := 0
	for ix: int in 12:
		var x := lerpf(-opening.x / 2.0 + 0.03, opening.x / 2.0 - 0.03, float(ix) / 11.0)
		for iz: int in 20:
			var z := lerpf(-opening.y + 0.17, 0.5, float(iz) / 19.0)
			if not tri.intersect_segment(Vector3(x, 0.02, z) * 100.0, Vector3(x, 2.25, z) * 100.0).is_empty():
				blocked_mesh += 1
			var from_w := central.to_global(Vector3(x, 0.12, z))
			var to_w := central.to_global(Vector3(x, 2.25, z))
			var ray := PhysicsRayQueryParameters3D.create(from_w, to_w, 1)
			ray.hit_from_inside = true
			if not space.intersect_ray(ray).is_empty():
				blocked_phys += 1
	_check("escada da Central livre até 2,25 m na malha (%d) e na colisão (%d)" % [blocked_mesh, blocked_phys],
			blocked_mesh == 0 and blocked_phys == 0)

	# Luzes da boca da Central: 2 quentes, sem sombra, apagadas de dia e na Leve (ao vivo).
	var lights: Array = central.find_children("*", "OmniLight3D", false, false)
	_check("a Central tem 2 luzes quentes nos botões de vidro, sem sombra",
			lights.size() == CenterKit.METRO_LIGHTS.size()
			and lights.all(func(l: OmniLight3D) -> bool:
				return not l.shadow_enabled and l.light_color.r > l.light_color.g and l.light_color.g > l.light_color.b))
	var app := root.get_node("AppConfig")
	var backup := FileAccess.get_file_as_string("user://config.cfg")
	var old_quality: String = app.get_quality()
	var old_night: float = city._day_night.get_night()
	app.set_quality("alta")
	city._on_night_changed(0.0)
	_check("de dia as luzes da Central ficam apagadas",
			lights.all(func(l: OmniLight3D) -> bool: return not l.visible))
	city._on_night_changed(1.0)
	_check("à noite na Alta as 2 luzes da Central acendem sem sombra",
			lights.all(func(l: OmniLight3D) -> bool: return l.visible and l.light_energy > 0.5 and not l.shadow_enabled))
	app.set_quality("media")
	_check("à noite na Média continuam acesas sem sombra",
			lights.all(func(l: OmniLight3D) -> bool: return l.visible and not l.shadow_enabled))
	app.set_quality("leve")
	_check("na Leve as luzes da Central apagam na hora (sem luz extra)",
			lights.all(func(l: OmniLight3D) -> bool: return not l.visible))
	app.set_quality("alta")
	_check("voltando à Alta reacendem na hora",
			lights.all(func(l: OmniLight3D) -> bool: return l.visible and not l.shadow_enabled))
	city._on_night_changed(old_night)
	app.set_quality(old_quality)
	var restore := FileAccess.open("user://config.cfg", FileAccess.WRITE)
	restore.store_string(backup)
	restore.close()


func _new_city() -> Node:
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(1.0).timeout
	_guide = city.get_node("RouteGuide")
	return city


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1


## Quantas saídas de estação têm alguma coisa sólida em cima.
func _blocked_exits() -> int:
	var blocked := 0
	for stop in get_nodes_in_group("transit_stop"):
		var space: PhysicsDirectSpaceState3D = stop.get_world_3d().direct_space_state
		var query := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.6, 1.6, 0.6)
		query.shape = box
		query.transform = Transform3D(Basis.IDENTITY, stop.get_exit_transform().origin + Vector3(0, 1.0, 0))
		query.collision_mask = 1
		if not space.intersect_shape(query, 1).is_empty():
			blocked += 1
	return blocked
