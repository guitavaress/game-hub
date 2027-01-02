extends SceneTree
## Teste da casa e das portas (Fase 9.2):
##   - a viagem rápida para casa (a da visita) chega no ponto de nascer;
##   - em casa: ambiente da casa na câmera, câmera curta, sem bússola nem
##     minimapa, som do mundo abafado;
##   - a porta da rua é uma passagem (23.4): o cartão não pede tecla, e quem sai
##     andando por ela chega ao patamar da torre, e tudo volta ao normal;
##   - o som da porta da rua (23.10.2): o trinco ao abrir e a batida ao fechar;
##   - o sol da cidade não ilumina a camada do interior;
##   - o loft (9.9): nada fica fora da sala, dá para andar do ponto de nascer
##     até cada móvel e até a porta, e a janela acompanha a hora.
## (O quiosque "Casa" da praça saiu na 23.4: a torre, o caminho andando e o
## marco do mapa ficam no check_torre_casa.)
## A cabana (Fase 13.12): as mesmas conferências do loft e das 3 disposições, e
## a lareira, as poltronas e o vaso não tampam os móveis das disposições, a mesa
## do computador, a porta nem a janela. Guarda o config.cfg e devolve no fim.
## A sala do tamanho certo (Fase 17.4b): as zonas da porta e da janela e as
## passagens saem do tamanho da sala (Home.ROOM_SIZE), e os lugares prontos
## ficam dentro da sala, encostados na parede do nome deles.

const INTERIOR_MASK := 1 << 19  # camada de render 20 (Home.INTERIOR_LAYER)
const REFLECTION_MASK := 1 << 18  # camada 19 (AvatarBody.REFLECTION_LAYER): o corpo do espelho
const CONFIG := "user://config.cfg"
## Quanto (m) na frente de cada móvel, da janela e da porta as passagens chegam.
const REACH := 1.2

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	# A casa começa no padrão, seja qual for o config.cfg de quem roda o teste
	# (tema, disposição e cores); o arquivo volta igual no fim.
	var start_backup := FileAccess.get_file_as_string(CONFIG)
	_reset_home_choices()
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(1.0).timeout  # a tela termina de clarear
	var launcher = root.get_node("GameLauncher")
	launcher._poll_timer.paused = true
	var player = city.get_node("Player")
	var hud = player.get_hud()
	var camera: Camera3D = player.get_node("Head/Camera3D")
	var home = city.get_home()
	var front_door = home.get_front_door()
	var outdoor_far := camera.far
	var show_map: bool = root.get_node("AppConfig").get_show_map()

	print("== Montagem ==")
	# 23.2: a casa mora no endereço do tema (o loft, no alto da torre da praça);
	# o lugar exato é do check_endereco_casa.
	_check("a casa existe, no grupo home, no alto da torre da praça", home != null and home.is_in_group("home")
			and is_equal_approx(home.global_position.y, CenterPlan.TOWER_ROOM)
			and Vector2(home.global_position.x, home.global_position.z).is_equal_approx(Vector2(0.0, CenterPlan.TOWER_RADIUS)))
	var sun: DirectionalLight3D = city.get_node("Sun")
	_check("o sol não ilumina a camada do interior", sun.light_cull_mask & INTERIOR_MASK == 0)
	_check("o sol continua iluminando a cidade (camada 1)", sun.light_cull_mask & 1 == 1)
	var meshes := _geometry(home)
	var all_interior := not meshes.is_empty()
	var reflection_only := 0
	for mesh in meshes:
		if mesh == home.get_mirror_view():
			continue  # 23.5: o retrato que só o espelho vê (conferido abaixo)
		if mesh.layers == REFLECTION_MASK:
			reflection_only += 1  # até a 20.3, o corpo do espelho morava aqui
		elif mesh.layers != INTERIOR_MASK:
			all_interior = false
	_check("tudo o que a casa desenha está na camada do interior (%d peças)" % meshes.size(), all_interior)
	# 20.3: o espelho usa o corpo do jogador (PlayerAvatar); a casa não tem corpo.
	_check("a casa não tem corpo próprio na camada do reflexo (%d malhas)" % reflection_only, reflection_only == 0)
	_check("o retrato da janela que o espelho vê fica só na camada do reflexo (23.5)",
			home.get_mirror_view() != null and home.get_mirror_view().layers == REFLECTION_MASK)
	_check("o sol não ilumina o corpo do espelho", sun.light_cull_mask & REFLECTION_MASK == 0)
	_check("a porta da rua está destrancada", front_door.is_open())

	print("== Praça → casa (a viagem rápida, como a da visita) ==")
	player.travel_to(home.get_spawn_transform(), "Casa")
	await create_timer(0.2).timeout
	_check("viajando", player.is_traveling())
	await create_timer(1.3).timeout
	var spawn: Transform3D = home.get_spawn_transform()
	_check("chegou no ponto de nascer da casa", player.global_position.distance_to(spawn.origin) < 0.5)
	_check("está em casa", player.is_indoors())
	# Fase 23.5 (um ambiente só): a câmera continua com o ambiente, a exposição e
	# o alcance da cidade; o que muda é a oclusão.
	_check("a câmera continua com o ambiente e a exposição da cidade (sem os dela)",
			camera.environment == null and camera.attributes == null)
	_check("a câmera continua enxergando longe (o vidro mostra a cidade)", is_equal_approx(camera.far, outdoor_far))
	_check("em casa, o viewport usa a oclusão", camera.get_viewport().use_occlusion_culling)
	_check("sem bússola", not hud.get_compass().visible)
	_check("sem minimapa", not hud.get_minimap().visible)
	_check("som do mundo abafado", _ambience_muffled())
	# O "norte" é o da sala (a parede da janela, o -Z da casa; 23.2: a casa gira).
	var forward: Vector3 = home.global_basis.inverse() * -player.global_basis.z
	# Fase 10.8: virado ~35° do norte para o oeste, entre a janela e a estante.
	var from_north := absf(rad_to_deg(Vector2(forward.x, forward.z).angle_to(Vector2(0.0, -1.0))))
	_check("entre a janela e a estante (%.0f° do norte para o oeste)" % from_north,
			forward.x < 0.0 and from_north > 20.0 and from_north < 50.0)

	print("== Casa → patamar, pela porta (23.4: uma passagem) ==")
	# Vira para a porta da rua (na parede sul, perto do canto sudeste).
	var to_door: Vector3 = front_door.global_position - player.global_position
	player.rotation.y = atan2(-to_door.x, -to_door.z)
	await _frames(3)
	_check("olhando a porta da rua", hud.get_look_text().begins_with(front_door.door_name))
	_check("a porta não pede tecla (ela abre sozinha)", hud.get_look_action() == "")
	_check("saiu andando pela porta", await _walk_to(player, home.global_transform * Vector3(home.DOOR_X, 0.1, 2.5))
			and await _walk_to(player, home.global_transform * Vector3(home.DOOR_X, 0.1, 5.0)))
	await _frames(3)
	_check("está no patamar da torre", city.get_home_tower().holds_upper(player.global_position))
	_check("não está mais em casa", not player.is_indoors())
	_check("a câmera continua com o ambiente e os atributos da cidade", camera.environment == null
			and camera.attributes == null and is_equal_approx(camera.far, outdoor_far))
	_check("fora, o viewport deixa a oclusão", not camera.get_viewport().use_occlusion_culling)
	_check("a bússola volta (se a opção estiver ligada)", hud.get_compass().visible == show_map)
	_check("o minimapa volta (se a opção estiver ligada)", hud.get_minimap().visible == show_map)
	_check("o som do mundo volta ao normal", not _ambience_muffled())
	player.teleport_to(home.get_spawn_transform())
	await _frames(5)

	await _check_door_sound(home, player)
	_check_anchors(home)
	await _check_loft(home, player)
	_check_loft_corner_sconces(home)
	await _check_layouts(home, player)
	await _check_cabin(home, player)

	var restore := FileAccess.open(CONFIG, FileAccess.WRITE)
	restore.store_string(start_backup)
	restore.close()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## O som da porta da rua (23.10.2): o trinco quando ela sai do fechado, e a
## batida perto do fim do caminho, para soar junto com a folha encostando.
func _check_door_sound(home: Node3D, player: CharacterBody3D) -> void:
	print("== O som da porta da rua ==")
	var sound: AudioStreamPlayer3D = home.get_node("DoorSound")
	await create_timer(1.5).timeout
	_check("longe dela, a porta está fechada e em silêncio", home.get_door_amount() == 0.0 and not sound.playing)
	player.teleport_to(home.global_transform * Transform3D(Basis.IDENTITY, Vector3(home.DOOR_X, 0.1, 2.0)))
	while home.get_door_amount() == 0.0:
		await physics_frame
	_check("ao abrir, soa o trinco", sound.playing and sound.stream == home.DOOR_OPEN_SOUND)
	while home.get_door_amount() < 1.0:
		await physics_frame
	player.teleport_to(home.get_spawn_transform())
	while home.get_door_amount() == 1.0:
		await physics_frame
	_check("começando a fechar, a batida ainda não soa", sound.stream == home.DOOR_OPEN_SOUND)
	while sound.stream != home.DOOR_CLOSE_SOUND and home.get_door_amount() > 0.0:
		await physics_frame
	var left: float = home.get_door_amount() * home.DOOR_SLIDE_SECONDS
	_check("a batida começa um instante antes de a folha encostar (%.2f s)" % left,
			sound.playing and sound.stream == home.DOOR_CLOSE_SOUND
			and left <= home.DOOR_SLAM_LEAD and left > home.DOOR_SLAM_LEAD - 0.05)


## Tema, disposição e cores da casa no padrão (só na memória e no arquivo do teste).
func _reset_home_choices() -> void:
	var app = root.get_node("AppConfig")
	app.set_home_theme("")
	app.set_home_layout("")
	app.set_home_wall_color("")
	app.set_home_neon_color("")
	app.set_sky("fotos")  # o teste procura o sol do céu de fotos ("Sun")


## Anda (segurando "para a frente" e virando o corpo para o alvo) até chegar a
## menos de 0,3 m do alvo, no chão. Devolve se chegou (o limite de 20 s é folga).
func _walk_to(player: CharacterBody3D, target: Vector3) -> bool:
	Input.action_press("move_forward")
	var start := Time.get_ticks_msec()
	var arrived := false
	while Time.get_ticks_msec() - start < 20000:
		var to := target - player.global_position
		to.y = 0.0
		if to.length() < 0.3:
			arrived = true
			break
		player.rotation.y = atan2(-to.x, -to.z)
		await physics_frame
	Input.action_release("move_forward")
	player.velocity = Vector3.ZERO
	return arrived


func _ambience_muffled() -> bool:
	var bus := AudioServer.get_bus_index(&"Ambiente")
	var muffled := AudioServer.get_bus_effect_count(bus) > 0
	for i in AudioServer.get_bus_effect_count(bus):
		if not AudioServer.is_bus_effect_enabled(bus, i):
			muffled = false
	return muffled


## O loft (9.9): tudo dentro da sala, passagens livres e a janela com a hora.
func _check_loft(home: Node3D, player: CharacterBody3D, title: String = "O loft") -> void:
	print("== %s ==" % title)
	var room: Vector3 = home.ROOM_SIZE
	var inner := AABB(Vector3(-room.x / 2.0, 0.0, -room.z / 2.0), room).grow(0.03)
	# 24.2: a janela mora na face de fora da parede. Só as peças "Window*" podem
	# entrar no vão: o retângulo dela, na espessura da parede norte (a mesma folga).
	var reveal := AABB(Vector3(home.WINDOW_LEFT, home.WINDOW_SILL_Y, -room.z / 2.0 - home.WALL_THICKNESS),
			Vector3(home.WINDOW_SIZE.x, home.WINDOW_SIZE.y, home.WALL_THICKNESS)).grow(0.0301)
	var in_reveal := 0
	var outside: Array[String] = []
	var pieces := 0
	for mesh in _geometry(home):
		if mesh.name.begins_with("Floor") or mesh.name.begins_with("Ceiling") or mesh.name.begins_with("Wall"):
			continue  # a casca da sala fica do lado de fora de propósito
		if home.get_node("DoorLeaf").is_ancestor_of(mesh):
			continue  # 23.4: a folha da porta corre dentro da parede (é casca também)
		pieces += 1
		# 23.2: em coordenadas da casa (ela mora girada, olhando a montanha).
		var box: AABB = (home.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		if String(mesh.name).begins_with("Window") and reveal.encloses(box):
			in_reveal += 1
			continue
		if not inner.encloses(box):
			outside.append(String(mesh.name))
	if not outside.is_empty():
		print("   fora da sala: ", outside)
	_check("a janela fica no vão da parede (%d peças)" % in_reveal, in_reveal > 0)
	_check("nada fica fora da sala (%d peças)" % pieces, outside.is_empty())

	# Passagens: o corpo do jogador anda em linha reta de ponto em ponto
	# (coordenadas da casa, em x e z), sem bater em nada.
	# Do ponto de nascer, ao longo de x e depois de z, até REACH na frente de cada coisa.
	var shape: Shape3D = player.get_node("CollisionShape3D").shape
	var spawn := Vector2(home.SPAWN_SPOT.x, home.SPAWN_SPOT.z)
	var routes := {}
	for target: Array in [["estante", "oeste"], ["mural", "leste"], ["computador", home.COMPUTER_ANCHOR]]:
		var anchor: Transform3D = home.get_anchor_transform(target[1])
		var front := anchor.origin + anchor.basis.z * REACH
		routes[target[0]] = [spawn, Vector2(front.x, spawn.y), Vector2(front.x, front.z)]
	var window_x: float = home.WINDOW_CENTER_X
	routes["janela"] = [spawn, Vector2(window_x, spawn.y), Vector2(window_x, -room.z / 2.0 + REACH)]
	var door: Vector3 = home.to_local(home.get_front_door().global_position)
	routes["porta da rua"] = [spawn, Vector2(door.x, spawn.y), Vector2(door.x, door.z - REACH / 2.0)]
	var space := player.get_world_3d().direct_space_state
	for target in routes:
		var points: Array = routes[target]
		var free := true
		for i in points.size() - 1:
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = shape
			query.collision_mask = 1
			query.exclude = [player.get_rid()]
			var from: Vector2 = points[i]
			var to: Vector2 = points[i + 1]
			query.transform = Transform3D(Basis.IDENTITY, home.to_global(Vector3(from.x, 1.05, from.y)))
			query.motion = home.global_basis * Vector3(to.x - from.x, 0.0, to.y - from.y)
			if space.cast_motion(query)[0] < 1.0:
				free = false
		_check("passagem livre até: %s" % target, free)

	_check("a casa ouve a hora (grupo city_night)", home.is_in_group("city_night"))
	var night_before: float = home.get_night()
	var window: ShaderMaterial = home.get_node("WindowView").material_override
	var sun: SpotLight3D = home.get_sunlight()
	var probe: ReflectionProbe = home.get_probe()
	# 23.5: a luz do dia falsa saiu; o sol falso entra pela direção do de
	# verdade (aqui, de cima, para dentro da sala).
	home.set_sun_direction(home.global_basis * Vector3(0.0, -0.6, 0.8))
	home.set_night(0.0)
	_check("de dia: janela clara e o sol entrando", window.get_shader_parameter("night") == 0.0
			and sun.visible and sun.light_energy > 1.0)
	var day_ambient: Color = probe.ambient_color
	home.set_night(1.0)
	_check("de noite: janela escura e sem sol", window.get_shader_parameter("night") == 1.0
			and not sun.visible)
	_check("a luz ambiente da sonda vai da cor do dia para a da noite do tema",
			day_ambient.is_equal_approx(home.get_profile().ambient_day_color)
			and probe.ambient_color.is_equal_approx(home.get_profile().ambient_night_color))
	home.set_night(night_before)


## Fase 28.7: no loft montado na cidade, os 4 cantos têm luz quente à noite com fonte
## visível, as 3 arandelas não batem nos móveis de nenhuma disposição, nenhuma luz nova
## faz sombra, e na Leve ficam só as cúpulas (sem luz extra).
func _check_loft_corner_sconces(home: Node3D) -> void:
	print("== Os cantos do loft à noite (28.7) ==")
	var app := root.get_node("AppConfig")
	var old_quality: String = app.get_quality()
	var night_before: float = home.get_night()
	app.set_quality("alta")
	home.set_night(1.0)

	var sconces: Array[Node3D] = []
	var corner_lights: Array[OmniLight3D] = []
	for child: Node in home.get_children():
		if child is Node3D and child.get_meta("loft_piece", "") == "arandela":
			sconces.append(child as Node3D)
			var cl: OmniLight3D = child.get_node_or_null("CornerLight")
			if cl != null:
				corner_lights.append(cl)
	var half := Vector2(home.ROOM_SIZE.x, home.ROOM_SIZE.z) / 2.0
	var corners: Array[Vector2] = [
		Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
		Vector2(-half.x, half.y), Vector2(half.x, half.y),
	]
	var omnis: Array[Node] = home.find_children("*", "OmniLight3D", true, false)
	var lit := 0
	for corner: Vector2 in corners:
		for n: Node in omnis:
			var l := n as OmniLight3D
			var p := home.to_local(l.global_position)
			var d := Vector2(p.x, p.z).distance_to(corner)
			if l.visible and l.light_energy > 0.1 and d < 1.0 and d < l.omni_range * 0.35 \
					and l.light_color.r > l.light_color.g and l.light_color.g > l.light_color.b:
				lit += 1
				break
	_check("os 4 cantos da sala têm luz quente acesa à noite (%d de 4)" % lit, lit == 4)
	_check("nenhuma das 3 luzes novas dos cantos faz sombra",
			corner_lights.size() == 3 and corner_lights.all(func(l: OmniLight3D) -> bool: return not l.shadow_enabled))

	var clashes: Array[String] = []
	var desk_box := _bounds(home.get_node("ComputerDesk"), home)
	var door_box := _door_zone(home)
	var win_box := _window_zone(home)
	for sconce: Node3D in sconces:
		var box := _bounds(sconce, home)
		if box.intersects(desk_box) or box.intersects(door_box) or box.intersects(win_box):
			clashes.append("%s: mesa/porta/janela" % sconce.name)
		for layout in Profiles.home_catalog().layouts:
			for id: String in layout.placements:
				var furniture: Node3D = home.get_furniture(id)
				if furniture == null:
					continue
				furniture.transform = home.get_anchor_transform(layout.placements[id])
				if box.intersects(_bounds(furniture, home)):
					clashes.append("%s x %s (%s)" % [sconce.name, id, layout.id])
	home._place_furniture()
	_check("as 3 arandelas ficam livres dos móveis nas 3 disposições, da porta e da janela %s" % str(clashes),
			sconces.size() == 3 and clashes.is_empty())

	app.set_quality("leve")
	_check("na Leve, nenhuma luz extra nos cantos fica acesa",
			corner_lights.all(func(l: OmniLight3D) -> bool: return not l.visible))
	app.set_quality(old_quality)
	home.set_night(night_before)


## As disposições dos móveis (13.4): para cada uma, trocar em jogo move os
## móveis, nada sai da sala, ninguém cobre a porta, a janela ou o outro, e há
## passagem livre até a frente de cada móvel (e até o ponto de volta da estante).
func _check_layouts(home: Node3D, player: CharacterBody3D, title: String = "Disposições dos móveis") -> void:
	print("== %s ==" % title)
	var app = root.get_node("AppConfig")
	var original: String = app.get_home_layout()
	var catalog := Profiles.home_catalog()
	_check("o catálogo tem as 3 disposições", catalog.layouts.size() == 3)
	var room: Vector3 = home.ROOM_SIZE
	var inner := AABB(Vector3(-room.x / 2.0, 0.0, -room.z / 2.0), room).grow(0.03)
	# A porta da rua e a janela (coordenadas da casa).
	var door_zone := _door_zone(home)
	var window_zone := _window_zone(home)
	var shape: Shape3D = player.get_node("CollisionShape3D").shape
	var space := player.get_world_3d().direct_space_state
	var positions := {}
	for layout in catalog.layouts:
		app.set_home_layout(layout.id)
		await process_frame
		_check("[%s] a casa usa a disposição" % layout.id, home.get_layout() == layout)
		var boxes := {}
		for id in ["estante", "mural", "estatisticas", "espelho"]:
			var piece: Node3D = home.get_furniture(id)
			var anchor: Transform3D = home.get_anchor_transform(layout.placements[id])
			_check("[%s] %s está na âncora %s" % [layout.id, id, layout.placements[id]],
					piece.position.is_equal_approx(anchor.origin) and piece.transform.basis.is_equal_approx(anchor.basis))
			positions["%s|%s" % [layout.id, id]] = piece.position
			var box := _bounds(piece, home)
			boxes[id] = box
			_check("[%s] %s fica dentro da sala" % [layout.id, id], inner.encloses(box))
			_check("[%s] %s não cobre a porta nem a janela" % [layout.id, id],
					not box.intersects(door_zone) and not box.intersects(window_zone))
		var desk_box := _bounds(home.get_node("ComputerDesk"), home)
		var ids: Array = boxes.keys()
		var overlap := false
		for i in ids.size():
			overlap = overlap or boxes[ids[i]].intersects(desk_box)
			for j in range(i + 1, ids.size()):
				overlap = overlap or boxes[ids[i]].intersects(boxes[ids[j]])
		_check("[%s] os móveis não se tocam, nem a mesa" % layout.id, not overlap)
		_check("[%s] o computador não saiu de norte_direita" % layout.id,
				home.get_node("ComputerDesk").position.is_equal_approx(home.get_anchor_transform("norte_direita").origin))
		# Passagem: do ponto de nascer, ao longo de x e depois de z, até 1,4 m na frente de cada móvel.
		var spawn := Vector2(home.SPAWN_SPOT.x, home.SPAWN_SPOT.z)
		for id in ["estante", "mural", "estatisticas", "espelho"]:
			var anchor: Transform3D = home.get_anchor_transform(layout.placements[id])
			var front := anchor.origin + anchor.basis.z * 1.4
			var points: Array[Vector2] = [spawn, Vector2(front.x, spawn.y), Vector2(front.x, front.z)]
			_check("[%s] passagem livre até: %s" % [layout.id, id], _walk_is_free(home, space, shape, player, points))
		var back: Vector3 = home.to_local(home.get_furniture("estante").get_return_transform().origin)
		_check("[%s] o ponto de volta da estante está dentro e livre" % layout.id, inner.has_point(Vector3(back.x, 1.0, back.z))
				and _walk_is_free(home, space, shape, player, [Vector2(back.x, back.z), Vector2(back.x, back.z + 0.01)] as Array[Vector2]))
		var spawn_tf: Transform3D = home.get_spawn_transform()
		_check("[%s] o giro de quem nasce é o da disposição" % layout.id,
				absf(rad_to_deg(Basis(Vector3.UP, deg_to_rad(layout.spawn_turn_degrees)).get_euler().y - (home.global_basis.inverse() * spawn_tf.basis).get_euler().y)) < 0.5)
	_check("trocar a disposição moveu a estante", positions["padrao|estante"] != positions["espelhada|estante"]
			and positions["padrao|estante"] != positions["estante_na_entrada|estante"])
	app.set_home_layout("nao_existe")
	await process_frame
	_check("disposição desconhecida cai na padrão", home.get_layout() == catalog.layouts[0])
	app.set_home_layout(original)
	await process_frame


## A cabana: troca o tema pelo config.cfg, repete as conferências do loft e das
## disposições, e confere que o enfeite não tampa nenhum lugar pronto.
func _check_cabin(home: Node3D, player: CharacterBody3D) -> void:
	var app = root.get_node("AppConfig")
	var backup := FileAccess.get_file_as_string(CONFIG)
	var original_theme: String = app.get_home_theme()
	app.set_home_theme("cabana")
	await _frames(3)
	print("== A cabana ==")
	_check("a casa virou a cabana", home.get_profile().id == "cabana")
	await _check_loft(home, player, "A cabana: sala e passagens")
	await _check_layouts(home, player, "A cabana: disposições dos móveis")

	print("== A cabana: o enfeite não tampa nada ==")
	var pieces: Array[Node3D] = []
	for child in home.get_children():
		if child.has_meta("cabin_piece") and child.get_meta("cabin_piece") in ["lareira", "poltrona", "vaso", "mesinha", "lenha"]:
			pieces.append(child)
	_check("lareira, duas poltronas, o vaso, o toco e a lenha (%d peças)" % pieces.size(), pieces.size() == 6)
	var blocked: Array[String] = []
	var desk_box := _bounds(home.get_node("ComputerDesk"), home)
	for piece in pieces:
		var box := _bounds(piece, home)
		var kind: String = piece.get_meta("cabin_piece")
		if box.intersects(_door_zone(home)) or box.intersects(_window_zone(home)) or box.intersects(desk_box):
			blocked.append("%s: porta, janela ou mesa" % kind)
		# Cada móvel no lugar de cada disposição do catálogo. (Até a 17.4, valia
		# para os 6 lugares; na sala de 9 x 7 m, o mural de 5 m não cabe em todos,
		# e o que vale são as disposições de verdade.)
		for layout in Profiles.home_catalog().layouts:
			for id in layout.placements:
				var furniture: Node3D = home.get_furniture(id)
				if furniture == null:
					continue
				furniture.transform = home.get_anchor_transform(layout.placements[id])
				if box.intersects(_bounds(furniture, home)):
					blocked.append("%s x %s (%s)" % [kind, id, layout.id])
	home._place_furniture()  # cada móvel volta para o lugar da disposição
	if not blocked.is_empty():
		print("   tampando: ", blocked)
	_check("a lareira, as poltronas e o vaso não tampam os móveis das disposições, a mesa, a porta nem a janela",
			blocked.is_empty())

	app.set_home_theme(original_theme)
	await _frames(3)
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	_check("o tema de antes voltou e o config.cfg foi devolvido",
			home.get_profile() == Profiles.home(original_theme) and FileAccess.get_file_as_string(CONFIG) == backup)


## A porta da rua (coordenadas da casa): da folha até 0,6 m para dentro, com o
## batente e um pouco mais. Nada pode ficar aí.
func _door_zone(home: Node3D) -> AABB:
	var door: Vector3 = home.to_local(home.get_front_door().global_position)
	var width: float = home.DOOR_WIDTH + 0.1
	var wall: float = home.ROOM_SIZE.z / 2.0
	return AABB(Vector3(door.x - width / 2.0, 0.0, wall - 0.6), Vector3(width, 2.4, 0.8))


## A janela (coordenadas da casa): o vão e 10 cm de cada lado, do lado de fora
## da parede até 0,5 m para dentro. Nenhum móvel (nem o enfeite da cabana) fica aí.
func _window_zone(home: Node3D) -> AABB:
	var size: Vector2 = home.WINDOW_SIZE
	var room: Vector3 = home.ROOM_SIZE
	return AABB(Vector3(home.WINDOW_CENTER_X - size.x / 2.0 - 0.1, 0.0, -room.z / 2.0 - 0.1), Vector3(size.x + 0.2, room.y, 0.6))


## Os lugares prontos (17.4b): para o ROOM_SIZE de agora, cada um fica dentro da
## sala e encostado na parede do nome dele, com a frente para dentro; os dois da
## parede sul ficam entre o canto oeste e a porta, cada um com espaço para o
## móvel mais largo; e a janela, o canto de estar e a mesa dividem a parede norte
## sem se encostar.
func _check_anchors(home: Node3D) -> void:
	print("== Os lugares prontos e o tamanho da sala ==")
	var room: Vector3 = home.ROOM_SIZE
	var half := Vector2(room.x, room.z) / 2.0
	print("   sala de %.1f x %.1f m, teto de %.1f m" % [room.x, room.z, room.y])
	var desk_size: Vector3 = home.get_node("ComputerDesk").DESK_SIZE
	var walls := {"oeste": Vector2(-1.0, 0.0), "leste": Vector2(1.0, 0.0), "sul": Vector2(0.0, 1.0), "norte": Vector2(0.0, -1.0)}
	var anchors: Array[String] = load("res://profiles/home_layout.gd").ANCHORS
	_check("a casa tem os %d lugares que as disposições conhecem" % anchors.size(),
			anchors.all(func(a: String) -> bool: return home.ANCHORS.has(a)) and home.ANCHORS.size() == anchors.size())
	for anchor in anchors:
		var place: Transform3D = home.get_anchor_transform(anchor)
		var spot := Vector2(place.origin.x, place.origin.z)
		var outward: Vector2 = walls[anchor.get_slice("_", 0)]
		var back := -Vector2(place.basis.z.x, place.basis.z.z)
		# O fundo do móvel: no próprio lugar; na mesa do computador, atrás do tampo.
		var depth: float = desk_size.z / 2.0 if anchor == home.COMPUTER_ANCHOR else 0.0
		var rear := spot + back * depth
		var wall_gap := absf(absf(rear.dot(outward)) - absf(half.dot(outward)))
		var inside := absf(spot.x) <= half.x + 0.001 and absf(spot.y) <= half.y + 0.001
		_check("%s: dentro da sala, encostado na parede %s (folga %.2f m), de frente para dentro" % [anchor, anchor.get_slice("_", 0), wall_gap],
				inside and back.is_equal_approx(outward) and rear.dot(outward) > 0.0 and wall_gap <= 0.1)
	var left: Transform3D = home.get_anchor_transform("sul_esquerda")
	var right: Transform3D = home.get_anchor_transform("sul_direita")
	var door: Vector3 = home.to_local(home.get_front_door().global_position)
	var wide: float = home.WIDE_PIECE
	_check("na parede sul: canto oeste, sul_esquerda, sul_direita e a porta, cada lugar com %.1f m" % wide,
			left.origin.x - wide / 2.0 >= -half.x - 0.001 and right.origin.x + wide / 2.0 <= door.x - home.DOOR_WIDTH / 2.0 + 0.001
			and right.origin.x > left.origin.x and door.x + home.DOOR_WIDTH / 2.0 <= half.x)
	var desk: Transform3D = home.get_anchor_transform(home.COMPUTER_ANCHOR)
	var window_left: float = home.WINDOW_CENTER_X - home.WINDOW_SIZE.x / 2.0
	var window_right: float = home.WINDOW_CENTER_X + home.WINDOW_SIZE.x / 2.0
	_check("na parede norte: o canto de estar, a janela (%.2f m) e a mesa, sem se encostar" % home.WINDOW_SIZE.x,
			is_equal_approx(window_left, -half.x + home.LIVING_CORNER_WIDTH)
			and window_right < desk.origin.x - desk_size.x / 2.0
			and desk.origin.x + desk_size.x / 2.0 < half.x)
	_check("a janela fica entre o chão e o teto (%.2f a %.2f m)" % [home.WINDOW_SILL_Y, home.WINDOW_SILL_Y + home.WINDOW_SIZE.y],
			home.WINDOW_SILL_Y > 0.0 and home.WINDOW_SILL_Y + home.WINDOW_SIZE.y < room.y)
	var spawn: Vector3 = home.SPAWN_SPOT
	_check("o ponto de nascer fica dentro da sala, longe da porta e das paredes",
			absf(spawn.x) < half.x - 1.0 and absf(spawn.z) < half.y - 1.0 and not _door_zone(home).has_point(Vector3(spawn.x, 1.0, spawn.z)))


## Caixa de tudo o que o móvel desenha, em coordenadas da casa.
func _bounds(piece: Node3D, home: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for mesh in _geometry(piece):
		if not mesh.is_visible_in_tree():
			continue  # o corpo do espelho, escondido enquanto ninguém se olha
		var box: AABB = (home.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result


## O corpo do jogador anda de ponto em ponto (x, z da casa) sem bater em nada.
func _walk_is_free(home: Node3D, space: PhysicsDirectSpaceState3D, shape: Shape3D, player: CharacterBody3D, points: Array[Vector2]) -> bool:
	for i in points.size() - 1:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.collision_mask = 1
		query.exclude = [player.get_rid()]
		query.transform = Transform3D(Basis.IDENTITY, home.to_global(Vector3(points[i].x, 1.05, points[i].y)))
		var step := points[i + 1] - points[i]
		query.motion = home.global_basis * Vector3(step.x, 0.0, step.y)
		if space.cast_motion(query)[0] < 1.0:
			return false
	return true


func _geometry(node: Node) -> Array[GeometryInstance3D]:
	var found: Array[GeometryInstance3D] = []
	if node is GeometryInstance3D:
		found.append(node)
	for child in node.get_children():
		found.append_array(_geometry(child))
	return found


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
