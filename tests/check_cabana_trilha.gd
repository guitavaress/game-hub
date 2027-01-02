extends SceneTree
## Teste da cabana no pé da trilha (Fase 23.8), com a biblioteca de teste (o
## RPG tem a montanha) e o tema da cabana desde a abertura. Confere:
##   - durante a montagem, com a cabana já em volta da sala, a porta da rua fica
##     trancada com "Montando a cidade… N%"; com a cidade pronta, ela abre;
##   - a cabana assentada: o chão da sala fica 0,51 m acima da neve (2 cm de
##     folga) em toda a pegada e no quintal, e a física concorda (a neve no pé
##     da escada e o deque da varanda no nível da sala);
##   - nada do bioma na cabana nem no caminho (pinheiros, rochas, lampiões e
##     paradas da trilha), a vista da janela longe da mureta e o portão da
##     trilha aberto;
##   - o telhado da chuva (a chuva para no telhado e na varanda, e não na frente
##     da janela; a caixa da sala desce até embaixo do telhado);
##   - a luz de noite (o vidro de fora, a janela e o lampião da varanda), fora
##     da camada de dentro da casa;
##   - o jogador sai pela porta até a neve e volta, andando (sem tela preta, sem
##     viagem e sem cair), e vai pelo caminho até a trilha;
##   - a superfície dos pés (24.8): os pés do corpo pisam nos dois degraus e na calçada, e
##     nada além deles a enxerga (o jogador, o olhar, o braço da câmera, as áreas); na
##     troca de cabine do elevador os pés vão junto, sem esticar a perna;
##   - a cabana some com o loft (o portão fecha) e volta com a cabana; quem
##     estava na varanda ou no quintal entra em casa (não fica preso);
##   - depois da troca de qualidade (a montanha refeita), a cabana continua no
##     pé da trilha, assentada, com o portão da montanha nova aberto;
##   - o tema vira cabana com a montanha ainda subindo (26.15.1): o portão termina aberto.
## (Scripts que usam autoloads vão por load(), sem o nome da classe.)

const CONFIG: String = "user://config.cfg"
## Folga do assentamento (m) e o quanto o chão da sala fica acima da neve.
const SETTLE_TOLERANCE: float = 0.02
const FLOOR_LIFT: float = 0.51
## De quantos pontos ele desce e sobe a escada, para ver onde os pés pisam.
const STAIR_STARTS: int = 6
## A distância mínima da parede da janela até a linha da mureta (m).
const WINDOW_TO_BORDER: float = 6.0
## A folga mínima de pinheiros, rochas e lampiões até a pegada da cabana e até o caminho.
const CABIN_GAP: float = 2.0
const PATH_GAP: float = 1.0

var failures: int = 0
## Carregados no _run, depois do primeiro quadro (com os autoloads já no lugar).
var _home_script: GDScript
var _dressing: GDScript
var _avatar_body: GDScript
var _darkest: float = 0.0
var _traveled: bool = false
var _lowest: float = INF
var _jump: float = 0.0
var _last: Vector3 = Vector3.INF


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_home_script = load("res://worlds/home/home.gd")
	_dressing = load("res://worlds/city/biome/trail_dressing.gd")
	_avatar_body = load("res://components/avatar/avatar_body.gd")
	var had_config := FileAccess.file_exists(CONFIG)
	var backup := FileAccess.get_file_as_bytes(CONFIG) if had_config else PackedByteArray()
	var app := root.get_node("AppConfig")
	var original_quality: String = app.get_quality()
	for setter in ["set_home_layout", "set_home_wall_color", "set_home_neon_color"]:
		app.call(setter, "")
	app.set_home_theme("cabana")
	load("res://tests/quiet_friends.gd").install(root)

	print("== a abertura com a cabana ==")
	var city: Node3D = await _build_city()
	var terrain: Node3D = city._backdrop_terrain()
	_check("a cidade de teste tem montanha", terrain != null)
	if terrain != null:
		_check_settled(city, "na abertura")
		_check_clear(city)
		_check_rain(city)
		_check_night(city)
		await _check_walk(city)
		await _check_feet(city)
		await _check_theme(city, app)
		await _check_quality(city, app, original_quality)
	city.queue_free()
	await process_frame
	await process_frame
	await _check_late_theme(app)

	app.set_home_theme("")
	app.set_quality(original_quality)
	if had_config:
		var restore := FileAccess.open(CONFIG, FileAccess.WRITE)
		restore.store_buffer(backup)
		restore.close()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


## Monta a cidade com a abertura de verdade (a montagem em muitos quadros),
## olhando a porta da rua a cada quadro: com a cabana já em volta da sala e a
## cidade ainda montando, ela fica trancada e fechada, com o progresso.
func _build_city() -> Node3D:
	var city: Node3D = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = true
	root.add_child(city)
	var with_cabin := 0
	var unlocked := 0
	var wrong_text := 0
	var slid := 0
	while not city.is_city_ready():
		await process_frame
		# (No quadro em que a cidade fica pronta, a porta já pode abrir.)
		if city.is_city_ready() or city.get_home_cabin() == null:
			continue
		with_cabin += 1
		var reason: String = city.get_home().get_front_door().locked_reason
		if reason.is_empty():
			unlocked += 1
		elif not reason.begins_with("Montando a cidade"):
			wrong_text += 1
		slid += 1 if city.get_home()._door_open > 0.0 else 0
	_check("a cabana aparece durante a montagem (%d quadros)" % with_cabin, with_cabin > 0)
	_check("e a porta da rua fica trancada nela (%d quadros abertos)" % unlocked, unlocked == 0)
	_check("a folha da porta não se mexe (%d quadros)" % slid, slid == 0)
	_check("com \"Montando a cidade… N%%\" na placa (%d quadros com outro texto)" % wrong_text, wrong_text == 0)
	await create_timer(1.0).timeout  # a tela termina de clarear
	_check("com a cidade pronta, a porta destranca",
			city.get_home().get_front_door().locked_reason.is_empty())
	root.get_node("GameLauncher")._poll_timer.paused = true
	return city


# --- Assentada ---------------------------------------------------------------------

## A cabana em volta da casa, em cima da clareira da montanha de agora: o chão da
## sala FLOOR_LIFT acima da neve em toda a pegada e no quintal (a neve plana), e
## a física concorda.
func _check_settled(city: Node3D, label: String) -> void:
	var cabin: Node3D = city.get_home_cabin()
	var home: Node3D = city.get_home()
	var terrain: Node3D = city._backdrop_terrain()
	_check("%s: a cabana existe, em volta da casa e na montanha de agora" % label, cabin != null
			and cabin.home_place.is_equal_approx(home.global_transform) and cabin.terrain == terrain
			and home.global_transform.is_equal_approx(city.home_address("trilha")))
	if cabin == null:
		return
	var floor_y := home.global_position.y
	# Em volta da cabana (a pegada com 1 m de folga), 2 cm; no resto do quintal,
	# a beira do lado da trilha encosta no acostamento dela, que sobe um pouco.
	var worst := _worst_settle(home, terrain, (cabin.footprint() as Rect2).grow(1.0))
	_check("%s: o chão da sala fica %.2f m acima da neve em volta da cabana toda (pior: %.3f m)" % [label, FLOOR_LIFT, worst],
			worst < SETTLE_TOLERANCE)
	var yard := _worst_settle(home, terrain, cabin.yard())
	_check("%s: e o quintal todo é quase plano (pior: %.2f m, na beira da trilha)" % [label, yard], yard < 0.25)
	var foot: Vector3 = cabin.get_stairs_foot()
	var snow := _ray_down(city, foot + Vector3(0.6, 0.0, 0.0))
	_check("%s: a física acha a neve no pé da escada (%.3f m abaixo da sala)" % [label, floor_y - snow.get("position", Vector3.INF).y],
			not snow.is_empty() and absf(floor_y - snow["position"].y - FLOOR_LIFT) < SETTLE_TOLERANCE + 0.01)
	var porch := _ray_down(city, home.to_global(Vector3(3.4, 0.0, 5.0)))
	_check("%s: e o deque da varanda no nível da sala, de madeira" % label, not porch.is_empty()
			and absf(porch["position"].y - floor_y) < 0.01 and porch["collider"].get_meta("footstep", "") == "wood")
	_check_ground_mesh(city, label)
	_check("%s: o portão da trilha aberto" % label, terrain.get_dressing().is_side_gate_open())


## O chão DE VERDADE (a malha, com o passo da qualidade: 4 m na Leve), e não só
## a conta: junto da mureta ele não mergulha embaixo do asfalto, e as estacas da
## cerca ficam no chão (nem enterradas nem no ar).
func _check_ground_mesh(city: Node3D, label: String) -> void:
	var terrain: Node3D = city._backdrop_terrain()
	var area: Rect2 = terrain.trailhead_area()
	var floor_y: float = city.get_home().global_position.y
	var worst := 0.0
	for i in 16:
		for along: float in [1.0, 2.0, 3.0]:
			var p: Vector3 = terrain.trail_frame_point(Vector2(lerpf(5.0, area.end.x - 0.5, i / 15.0), along))
			var hit := _ray_down(city, p)
			worst = maxf(worst, absf(floor_y - FLOOR_LIFT - hit["position"].y) if not hit.is_empty() else INF)
	_check("%s: o chão junto da mureta é a neve plana (pior: %.3f m)" % [label, worst], worst < 0.05)
	var buried := 0.0
	var checked := 0
	for post: Vector3 in city.get_home_cabin().get_fence_points():
		var flat: Vector2 = terrain.trail_frame(_flat(post))
		if flat.x < 5.0 or flat.y < 1.0:
			continue  # perto da trilha, o chão é o acostamento dela; a primeira fica dentro da mureta
		checked += 1
		# 10 cm para dentro do quintal: em cima da cerca, o raio pega a parede dela.
		var inward: Vector3 = terrain.trail_frame_point(flat - Vector2(0.1, 0.1).min(flat))
		var hit := _ray_down(city, inward)
		buried = maxf(buried, absf(hit["position"].y - post.y) if not hit.is_empty() else INF)
	_check("%s: as %d estacas da cerca no chão (pior: %.3f m)" % [label, checked, buried], checked > 8 and buried < 0.05)


## O pior desvio (m) do "chão da sala menos neve" para FLOOR_LIFT num retângulo
## do espaço da casa.
func _worst_settle(home: Node3D, terrain: Node3D, rect: Rect2) -> float:
	var worst := 0.0
	for i in 25:
		for k in 25:
			var local := rect.position + rect.size * Vector2(i / 24.0, k / 24.0)
			var p := home.to_global(Vector3(local.x, 0.0, local.y))
			worst = maxf(worst, absf(home.global_position.y - terrain.height_at(_flat(p)) - FLOOR_LIFT))
	return worst


## Nada do bioma na cabana nem no caminho; a vista da janela longe da mureta.
func _check_clear(city: Node3D) -> void:
	print("== nada do bioma na cabana nem no caminho ==")
	var cabin: Node3D = city.get_home_cabin()
	var home: Node3D = city.get_home()
	var terrain: Node3D = city._backdrop_terrain()
	var field = terrain.field
	var trail = terrain.trail
	var footprint: Rect2 = cabin.footprint()
	var path: PackedVector3Array = cabin.get_path_points()
	_check("o caminho pisado vai da escada (%d pontos)" % path.size(), path.size() > 10
			and Vector2(path[0].x, path[0].z).distance_to(_flat(cabin.get_stairs_foot())) < 0.1)
	var last := path[path.size() - 1]
	var last_flat: Vector2 = terrain.trail_frame(Vector2(last.x, last.z))
	_check("até o meio da trilha, depois do portão (%.1f m para o lado)" % last_flat.x, absf(last_flat.x) < 1.0)
	# A cerca fecha o quintal: da mureta até a parede da trilha (que faz a curva).
	var fence: PackedVector3Array = cabin.get_fence_points()
	var fence_end: float = trail.closest(_flat(fence[fence.size() - 1])).x
	_check("a cerca do quintal começa na mureta e acaba na parede da trilha (%.2f m do meio)" % fence_end,
			terrain.trail_frame(_flat(fence[0])).y < 0.5 and absf(fence_end - _dressing.WALL_OFFSET) < 0.15)
	var scatter = terrain.get_scatter()
	var near_cabin := 0
	var on_path := 0
	var in_clearing := 0
	var count := 0
	for index: int in terrain.slope_families():
		for item: Transform3D in scatter.get_transforms(index):
			count += 1
			var spot := Vector2(item.origin.x, item.origin.z)
			if field.clearing_weight(spot) > 0.0:
				in_clearing += 1
			if _rect_distance(footprint, _local(home, item.origin)) < CABIN_GAP:
				near_cabin += 1
			if _path_distance(path, spot) < PATH_GAP:
				on_path += 1
	_check("pinheiros e rochas: nenhum na clareira (%d de %d)" % [in_clearing, count], count > 0 and in_clearing == 0)
	_check("nenhum a menos de %.0f m da cabana (%d)" % [CABIN_GAP, near_cabin], near_cabin == 0)
	_check("nenhum no caminho (%d)" % on_path, on_path == 0)
	var lamps_near := 0
	for lamp: Vector2 in _dressing.lamp_spots(field, trail):
		if _rect_distance(footprint, _local(home, Vector3(lamp.x, 0.0, lamp.y))) < CABIN_GAP or _path_distance(path, lamp) < PATH_GAP:
			lamps_near += 1
	_check("os lampiões da trilha longe da cabana e do caminho (%d perto)" % lamps_near, lamps_near == 0)
	var stops_near := 0
	for stop: Dictionary in _dressing.stop_spots(field, trail):
		for p: Vector2 in _dressing.outer_points(stop):
			if _rect_distance(footprint, _local(home, Vector3(p.x, 0.0, p.y))) < CABIN_GAP:
				stops_near += 1
	_check("as paradas da trilha longe da cabana (%d pontos perto)" % stops_near, stops_near == 0)
	# A janela: a parede dela fica longe da mureta do fundo da vila, onde a montanha
	# começa (a grade fica baixa na vista), e olha a praça.
	var half: float = field.half
	var nearest := INF
	for x: float in [_home_script.WINDOW_LEFT, _home_script.WINDOW_RIGHT]:
		var p: Vector3 = home.to_global(Vector3(x, 0.0, -_home_script.ROOM_SIZE.z / 2.0 - _home_script.WALL_THICKNESS))
		nearest = minf(nearest, maxf(absf(p.x), absf(p.z)) - half)
	_check("a janela fica a %.1f m da mureta (mínimo %.0f)" % [nearest, WINDOW_TO_BORDER], nearest >= WINDOW_TO_BORDER)
	var forward := -home.global_basis.z
	var to_plaza := -Vector2(home.global_position.x, home.global_position.z).normalized()
	_check("e olha a praça", Vector2(forward.x, forward.z).normalized().dot(to_plaza) > 0.999)
	_check("a casa fica em pé (só o giro em Y)", home.global_basis.y.is_equal_approx(Vector3.UP))
	_check("na zona da montanha (a neve do bairro)",
			city._map.zone_id_at(home.global_position) == city._backdrop_district)


# --- A chuva e a luz ------------------------------------------------------------------

## A chuva para no telhado e na varanda, não na frente da janela, e a caixa
## da sala desce até embaixo do telhado.
func _check_rain(city: Node3D) -> void:
	print("== o telhado da chuva ==")
	var cabin: Node3D = city.get_home_cabin()
	var home: Node3D = city.get_home()
	var boxes: Array[GPUParticlesCollisionBox3D] = []
	for child in cabin.get_children():
		if child is GPUParticlesCollisionBox3D:
			boxes.append(child)
	_check("as caixas da chuva da cabana (%d)" % boxes.size(), boxes.size() == 3)
	var roof := tan(deg_to_rad(36.0))
	var under_roof := 0
	var above_roof := 0
	for z: float in [-4.5, -3.0, -1.5, 1.5, 3.0, 4.5]:
		for x: float in [-5.5, 0.0, 5.5]:
			var top := 6.8 - roof * absf(z)
			if _in_any(boxes, cabin.to_global(Vector3(x, top - 0.1, z))):
				under_roof += 1
			if _in_any(boxes, cabin.to_global(Vector3(x, top + 0.25, z))):
				above_roof += 1
	_check("a chuva para na neve do telhado (%d de 18 pontos)" % under_roof, under_roof == 18)
	_check("e não para no ar acima dele (%d)" % above_roof, above_roof == 0)
	var porch := 0
	for p: Vector3 in [Vector3(2.4, 0.5, 4.4), Vector3(4.4, 2.0, 5.7), Vector3(3.4, 1.0, 5.0)]:
		porch += 1 if _in_any(boxes, cabin.to_global(p)) else 0
	_check("a varanda fica seca (%d de 3 pontos)" % porch, porch == 3)
	var open := 0
	for p: Vector3 in [Vector3(0.0, 1.5, -6.0), Vector3(3.8, 0.5, 7.4), Vector3(-6.5, 1.0, 0.0)]:
		open += 1 if not _in_any(boxes, cabin.to_global(p)) else 0
	_check("a neve cai na frente da janela, ao pé da escada e do lado (%d de 3)" % open, open == 3)
	var room: GPUParticlesCollisionBox3D = home.get_rain_roof()
	var room_top := room.position.y + room.size.y / 2.0
	_check("a caixa da sala vai até %.2f m (embaixo do telhado)" % room_top, is_equal_approx(room_top, cabin.ROOM_RAIN_TOP))


## A luz de noite: o vidro de fora, a janela e o lampião da varanda acendem, e
## nenhuma luz de fora entra na sala.
func _check_night(city: Node3D) -> void:
	print("== a noite ==")
	var cabin: Node3D = city.get_home_cabin()
	var lamps: Array[OmniLight3D] = cabin.get_lamps()
	cabin.set_night(1.0)
	var lit := 0
	for lamp in lamps:
		lit += 1 if lamp.visible and lamp.light_energy > 0.5 else 0
	_check("de noite, o vidro de fora acende (%.2f)" % cabin.get_window_glow(), cabin.get_window_glow() > 1.0)
	_check("e as luzes de fora acendem (%d de %d)" % [lit, lamps.size()], lamps.size() == 2 and lit == 2)
	var inside := 0
	var shadows := 0
	for lamp in lamps:
		if lamp.light_cull_mask & (_home_script.INTERIOR_LAYER_MASK | _avatar_body.indoor_layers()):
			inside += 1
		shadows += 1 if lamp.shadow_enabled else 0
	_check("elas não entram na sala nem no corpo de dentro (%d)" % inside, inside == 0)
	_check("e não fazem sombra (%d)" % shadows, shadows == 0)
	cabin.set_night(0.0)
	var dark := 0
	for lamp in lamps:
		dark += 1 if not lamp.visible else 0
	_check("de dia, tudo apagado", cabin.get_window_glow() == 0.0 and dark == lamps.size())
	cabin.set_night(city._day_night.get_night())


# --- Andando ---------------------------------------------------------------------------

## O jogador sai pela porta até a neve e volta, andando; depois vai pelo
## caminho até a trilha. Sem tela preta, sem viagem e sem cair.
func _check_walk(city: Node3D) -> void:
	print("== pela porta até a neve, e de volta ==")
	var home: Node3D = city.get_home()
	var cabin: Node3D = city.get_home_cabin()
	var terrain: Node3D = city._backdrop_terrain()
	var player: CharacterBody3D = city.get_node("Player")
	player.teleport_to(home.get_spawn_transform())
	var started := Time.get_ticks_msec()
	while not player.is_indoors() and Time.get_ticks_msec() - started < 2000:
		await physics_frame
	await _physics(5)
	_check("o jogador começa em casa", player.is_indoors())
	_reset_trace()
	var door_in: Vector3 = home.to_global(Vector3(_home_script.DOOR_X, 0.0, _home_script.ROOM_SIZE.z / 2.0 - 0.8))
	var porch: Vector3 = home.to_global(Vector3(_home_script.DOOR_X, 0.0, 5.0))
	var snow := home.to_global(Vector3(3.8, -FLOOR_LIFT, 7.6))
	var reached := await _walk_through(player, terrain, [door_in, porch])
	_check("ele passa pela porta até a varanda", reached and not home.holds(player.global_position))
	reached = await _walk_to(player, terrain, snow)
	_check("e desce a escada até a neve", reached)
	var ground: float = terrain.height_at(_flat(player.global_position))
	_check("na neve, em pé no chão (%.2f m acima)" % (player.global_position.y - ground),
			absf(player.global_position.y - ground) < 0.15)
	_check("lá fora, fora de casa", not player.is_indoors())
	reached = await _walk_through(player, terrain, [porch, door_in, home.to_global(Vector3(0.0, 0.0, 0.5))])
	await _physics(5)
	_check("e volta para dentro pela escada e pela porta", reached and player.is_indoors())
	_check_trace("de casa à neve e de volta")

	print("== pelo caminho até a trilha ==")
	_reset_trace()
	var path: PackedVector3Array = cabin.get_path_points()
	var stops: Array[Vector3] = [door_in, porch]
	for i in range(0, path.size(), 3):
		stops.append(path[i])
	stops.append(path[path.size() - 1])
	reached = await _walk_through(player, terrain, stops, 0.6)
	var flat: Vector2 = terrain.trail_frame(_flat(player.global_position))
	_check("o jogador segue o caminho, passa pelo portão e chega à trilha (%.1f m do meio)" % flat.x,
			reached and absf(flat.x) < terrain.field.trail_width / 2.0)
	_check_trace("pelo caminho")


# --- A superfície dos pés (Fase 24.8) ------------------------------------------------------

func _check_feet(city: Node3D) -> void:
	print("== a superfície dos pés ==")
	var feet_script: GDScript = load("res://components/avatar/avatar_feet.gd")
	var mask: int = feet_script.surface_mask()
	var home: Node3D = city.get_home()
	var cabin: Node3D = city.get_home_cabin()
	var terrain: Node3D = city._backdrop_terrain()
	var player: CharacterBody3D = city.get_node("Player")
	var steps: StaticBody3D = cabin.get_node("CabinSteps")
	var pads: StaticBody3D = city.get_node("FeetPads")
	var was := player.global_transform
	_check("os degraus e as placas da rua são só dos pés, num corpo cada (%d placas)" % pads.get_shape_owners().size(),
			steps.collision_layer == mask and pads.collision_layer == mask and pads.get_shape_owners().size() > 20)
	# Ninguém mais procura nessa camada: nem o jogador, nem o olhar, nem a câmera.
	var seers: Array[String] = []
	var asked := 0
	for node in root.find_children("*", "Node3D", true, false):
		if node is CollisionObject3D or node is RayCast3D or node is SpringArm3D or node is ShapeCast3D:
			asked += 1
			if node.get("collision_mask") & mask:
				seers.append(String(node.name))
	_check("nenhum dos %d corpos, áreas, raios e braços a procura (%s)" % [asked, seers], asked > 50 and seers.is_empty()
			and player.get_camera_arm().collision_mask & mask == 0
			and player.get_node("Head/Camera3D/LookRay").collision_mask & mask == 0)
	# O chão de cada um no meio de cada degrau: o jogador na rampa, os pés no degrau.
	var body: Node3D = player._avatar.get_full_body()
	var feet: RefCounted = body.get_feet()
	for i: int in [1, 2]:
		var spot := home.to_global(Vector3(3.8, 0.0, 5.9 + 0.28 * (i - 0.5)))
		player.teleport_to(Transform3D(home.global_basis, spot + Vector3.UP * 0.1))
		await _physics(20)
		var stands: float = player.global_position.y - home.global_position.y
		var steps_on: float = feet._ground(spot, player.global_position.y).y - home.global_position.y
		_check("no degrau %d, o jogador fica na rampa (%.2f m) e o pé no degrau (%.2f)" % [i, stands, steps_on],
				absf(steps_on + 0.17 * i) < 0.005 and stands > steps_on + 0.02)
	var sidewalk := Vector3(0.0, 0.0, 8.0)
	_check("na praça, o pé pisa na placa (%.3f m)" % feet._ground(sidewalk, 0.0).y, absf(feet._ground(sidewalk, 0.0).y - 0.045) < 0.002)
	# Descendo e subindo de verdade. O passo da rua (1,3 m) pode pular os dois degraus, que
	# somam 56 cm: são STAIR_STARTS pontos de partida, espalhados por um passo inteiro. Somados,
	# os dois degraus são usados; em todos, o pé que pisa ali está na altura de um degrau, e
	# não na da rampa, e a trava não solta.
	for down: bool in [true, false]:
		var used: Dictionary[int, bool] = {}
		var before: int = feet.releases
		var off := [0.0]
		var watch := func() -> void:
			for foot: RefCounted in feet.feet:
				var local := home.to_local(foot.spot)
				# Subindo, o tornozelo fica atrás do degrau (que acaba em 6,46), com a ponta nele.
				if foot.down and local.z > 5.9 and local.z < 6.66:
					var height: float = (home.global_position.y - foot.level) / 0.17
					used[roundi(height)] = true
					if local.z < 6.46:
						off[0] = maxf(off[0], absf(height - roundf(height)) * 0.17)
		var reached := 0
		for i in STAIR_STARTS:
			var shift := 1.3 * i / STAIR_STARTS
			var from := home.to_global(Vector3(3.8, 0.05, 4.55 + shift) if down else Vector3(3.8, 0.1 - FLOOR_LIFT, 8.6 - shift))
			var to := home.to_global(Vector3(3.8, -FLOOR_LIFT, 7.6) if down else Vector3(3.8, 0.0, 5.0))
			# Já virado para onde vai: meia-volta num quadro só solta o pé (na 3ª pessoa), e aqui
			# só interessa o que a escada faz com a trava.
			var facing: Basis = home.global_basis * Basis(Vector3.UP, PI if down else 0.0)
			player.teleport_to(Transform3D(facing, from))
			await _physics(20)
			process_frame.connect(watch)
			reached += 1 if await _walk_to(player, terrain, to) else 0
			process_frame.disconnect(watch)
		_check("%s a escada %d vezes, os pés usam os dois degraus (%s), a até %.1f cm da altura deles, e a trava não solta (%d)" % [
				"descendo" if down else "subindo", reached, used.keys(), off[0] * 100.0, feet.releases - before],
				reached == STAIR_STARTS and used.has(1) and used.has(2) and off[0] < 0.01 and feet.releases == before)
	# O elevador é um teleporte de uma cabine para a outra: os pés vão junto.
	var from := Node3D.new()
	var to := Node3D.new()
	city.add_child(from)
	city.add_child(to)
	from.global_transform = player.global_transform
	to.global_transform = Transform3D(Basis(Vector3.UP, 1.0), player.global_position + Vector3(3.0, 30.0, 0.0))
	load("res://components/elevator/elevator.gd").carry(player, from, to)
	await process_frame
	await process_frame
	var far := 0.0
	for foot: RefCounted in feet.feet:
		far = maxf(far, foot.spot.distance_to(body.global_position))
	_check("na troca de cabine, os pés chegam com o corpo (a %.2f m dele)" % far, far < 0.6)
	from.queue_free()
	to.queue_free()
	player.teleport_to(was)  # lá fora: dentro de casa, a troca do tema passa pelo escuro
	await _physics(5)


func _reset_trace() -> void:
	_darkest = 0.0
	_traveled = false
	_lowest = INF
	_jump = 0.0
	_last = Vector3.INF


func _check_trace(label: String) -> void:
	_check("%s: a tela não escureceu (%.2f)" % [label, _darkest], _darkest < 0.01)
	_check("%s: sem viagem nem pulo (o maior passo: %.2f m)" % [label, _jump], not _traveled and _jump < 0.5)
	_check("%s: sem cair (o mais baixo: %.2f m em relação à neve)" % [label, _lowest], _lowest > -0.15)


func _trace(player: CharacterBody3D, terrain: Node3D) -> void:
	_darkest = maxf(_darkest, root.get_node("ScreenFade").get_amount())
	_traveled = _traveled or player.is_traveling()
	var at := player.global_position
	_lowest = minf(_lowest, at.y - terrain.height_at(_flat(at)))
	if _last != Vector3.INF:
		_jump = maxf(_jump, at.distance_to(_last))
	_last = at


## Anda por todos os pontos, um depois do outro (para no primeiro que não alcança).
func _walk_through(player: CharacterBody3D, terrain: Node3D, points: Array[Vector3], near: float = 0.3) -> bool:
	for point in points:
		if not await _walk_to(player, terrain, point, near):
			print("    (parou antes de %s; está em %s)" % [point, player.global_position])
			return false
	return true


## Anda (segurando "para a frente" e virando o corpo para o alvo) até chegar a
## menos de "near" m do alvo, no chão. Devolve se chegou no tempo (o critério do
## check_torre_casa).
func _walk_to(player: CharacterBody3D, terrain: Node3D, target: Vector3, near: float = 0.3,
		limit: float = 30.0) -> bool:
	Input.action_press("move_forward")
	var start := Time.get_ticks_msec()
	var arrived := false
	while Time.get_ticks_msec() - start < int(limit * 1000.0):
		var to := target - player.global_position
		to.y = 0.0
		if to.length() < near:
			arrived = true
			break
		player.rotation.y = atan2(-to.x, -to.z)
		await physics_frame
		_trace(player, terrain)
	Input.action_release("move_forward")
	player.velocity = Vector3(0.0, player.velocity.y, 0.0)
	await _physics(2)
	return arrived


# --- O tema e a qualidade -------------------------------------------------------------

## O loft leva a casa para a torre: a cabana sai e o portão fecha. A cabana
## volta com o tema dela (o jogador fora de casa: a mudança é na hora).
func _check_theme(city: Node3D, app: Node) -> void:
	print("== a cabana segue o tema ==")
	var terrain: Node3D = city._backdrop_terrain()
	var home: Node3D = city.get_home()
	app.set_home_theme("")
	await _physics(3)
	var room: GPUParticlesCollisionBox3D = home.get_rain_roof()
	var room_top := room.position.y + room.size.y / 2.0
	_check("com o loft, a cabana sai", city.get_home_cabin() == null and city.get_home_tower() != null
			and city.get_home_tower().is_home_here())
	_check("o portão da trilha fecha", not terrain.get_dressing().is_side_gate_open())
	_check("e a caixa da chuva da sala volta ao padrão (%.2f m)" % room_top,
			room_top > _home_script.ROOM_SIZE.y + _home_script.WALL_THICKNESS + 0.5)
	app.set_home_theme("cabana")
	await _physics(3)
	# O jogador na varanda ou no quintal (quem sai da cabana de um amigo encerra a
	# visita ali): sem a cabana o portão fecha, então ele entra em casa, no escuro.
	var player: CharacterBody3D = city.get_node("Player")
	for spot: Vector3 in [Vector3(3.4, 0.1, 5.0), Vector3(-7.0, 0.1 - FLOOR_LIFT, 0.0), Vector3(0.0, 0.1 - FLOOR_LIFT, -9.0)]:
		player.teleport_to(Transform3D(Basis.IDENTITY, home.to_global(spot)))
		await _physics(5)
		var outside: bool = not player.is_indoors()
		app.set_home_theme("")
		await create_timer(0.9).timeout
		_check("quem está em %s vai para dentro do loft, e não fica preso no quintal" % spot, outside
				and city.get_home_cabin() == null and home.holds(player.global_position) and player.is_indoors())
		player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 8.0)))
		await _physics(5)
		app.set_home_theme("cabana")
		await _physics(3)
	var on_trail: Vector3 = terrain.trail_frame_point(Vector2(0.0, 5.0))
	_check("quem está na trilha não está no quintal", not city.get_home_cabin().holds_yard(on_trail))
	_check("com a cabana, ela volta e a torre fica fechada", city.get_home_cabin() != null
			and city.get_home_tower() != null and not city.get_home_tower().is_home_here())
	_check_settled(city, "de volta")


## A troca de qualidade refaz a montanha: a cabana é refeita em cima da nova.
func _check_quality(city: Node3D, app: Node, original_quality: String) -> void:
	print("== a troca de qualidade refaz a montanha ==")
	var old_terrain: Node3D = city._backdrop_terrain()
	var old_cabin: Node3D = city.get_home_cabin()
	var quality := "leve" if original_quality != "leve" else "alta"
	app.set_quality(quality)
	var started := Time.get_ticks_msec()
	while (city._backdrop_terrain() == old_terrain or city._backdrop_rebuilding) and Time.get_ticks_msec() - started < 60000:
		await process_frame
	await _physics(3)
	var fresh: Node3D = city._backdrop_terrain()
	_check("a montanha foi refeita (%s → %s)" % [original_quality, quality], fresh != null and fresh != old_terrain)
	_check("a cabana foi refeita", city.get_home_cabin() != null and city.get_home_cabin() != old_cabin)
	_check_settled(city, "qualidade trocada")
	app.set_quality(original_quality)
	started = Time.get_ticks_msec()
	while (city._backdrop_terrain() == fresh or city._backdrop_rebuilding) and Time.get_ticks_msec() - started < 60000:
		await process_frame
	await _physics(3)


## A abertura com a casa na torre, e o jogador troca para a cabana com a malha da montanha
## ainda subindo: a cabana chega antes de a trilha ter portão, e ele termina aberto.
func _check_late_theme(app: Node) -> void:
	print("== o tema vira cabana com a montanha subindo ==")
	app.set_home_theme("")
	var city: Node3D = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = true
	root.add_child(city)
	var early := false
	while not city.is_city_ready():
		await process_frame
		var terrain: Node3D = city._backdrop_terrain()
		if not early and terrain != null and terrain._next > 0 and terrain.get_dressing() == null:
			app.set_home_theme("cabana")
			early = city.get_home_cabin() != null
	_check("a cabana chegou antes de a trilha ter portão", early)
	var dressing: Node3D = city._backdrop_terrain().get_dressing()
	_check("com a cidade pronta, o portão da trilha está aberto, e a parede dele, desligada",
			dressing.is_side_gate_open() and dressing._gate_wall.disabled)
	city.queue_free()
	await process_frame
	await process_frame


# --- Utilidades ------------------------------------------------------------------------

func _ray_down(city: Node3D, at: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at - Vector3.UP * 3.0)
	var player: CollisionObject3D = city.get_node("Player")
	query.exclude = [player.get_rid()]
	return city.get_world_3d().direct_space_state.intersect_ray(query)


func _in_any(boxes: Array[GPUParticlesCollisionBox3D], point: Vector3) -> bool:
	for box in boxes:
		var local := box.to_local(point)
		var half := box.size / 2.0
		if absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z:
			return true
	return false


func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## Um ponto do mundo no chão da casa (x, z).
func _local(home: Node3D, p: Vector3) -> Vector2:
	var local := home.to_local(Vector3(p.x, home.global_position.y, p.z))
	return Vector2(local.x, local.z)


## A distância de um ponto até um retângulo (0 dentro).
func _rect_distance(rect: Rect2, p: Vector2) -> float:
	var nearest := p.clamp(rect.position, rect.end)
	return p.distance_to(nearest)


func _path_distance(path: PackedVector3Array, p: Vector2) -> float:
	var best := INF
	for i in path.size() - 1:
		var a := _flat(path[i])
		var b := _flat(path[i + 1])
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
