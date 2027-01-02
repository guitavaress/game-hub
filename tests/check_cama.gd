extends SceneTree
## Teste da cama (Fase 23.12): dormir fecha o hub. Monta a cidade, com o jogador e
## a casa de verdade. Confere:
##   - a cama nos dois temas e em todas as disposições: dentro da sala, sem tocar
##     móvel nem enfeite, fora da frente da janela e da porta, com colisão, e com
##     lugar para ficar de pé dos dois lados;
##   - o cartão e o E; na 3ª pessoa o corpo deita com a cabeça no travesseiro, e a
##     câmera não sai do lugar nem gira; na 1ª, a câmera só troca de lugar com a
##     tela toda escura;
##   - andar, olhar em volta e Esc cancelam: o jogador fica de pé e nada fecha;
##   - sem mexer, o caminho do quit_hub é chamado, uma vez (o gancho de teste);
##   - com um app aberto (de mentira), o primeiro E só avisa;
##   - a casa muda de endereço com o jogador deitado: ele vai junto;
##   - a visita aparece deitada só com a pose de sempre;
##   - de verdade, noutra Godot ("-- --fechar <tema>"): o hub fecha com código 0.
## Guarda o config.cfg no começo e devolve no fim.

const CONFIG := "user://config.cfg"
const CLOSE_FLAG := "--fechar"
const FREE := 0  # HomeBed.State.FREE (a classe usa autoloads: não se cita aqui)
## Mais que isto (m) num quadro só é uma troca de lugar da câmera.
const JUMP := 0.25
const FAST := 3.0

var failures := 0
var city: Node
var player: Node3D
var home: Node3D
var bed: Node3D
var fade: Node
var _quits := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	var backup := FileAccess.get_file_as_bytes(CONFIG)
	city = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	player = city.get_node("Player")
	home = city.get_home()
	bed = home.get_bed()
	fade = root.get_node("ScreenFade")
	var args := OS.get_cmdline_user_args()
	if CLOSE_FLAG in args:
		await _close_for_real(args[args.size() - 1])
		return
	root.get_node("HubWindow").quit_override = func() -> void: _quits += 1

	await _check_places()
	home.set_choices({"theme": "loft", "layout": "padrao", "wall": "", "neon": ""})
	await _check_third_person()
	await _check_first_person()
	# Daqui em diante nada mede tempo: o relógio do jogo anda mais depressa.
	Engine.time_scale = FAST
	await _check_cancel()
	await _check_apps()
	await _check_move()
	await _check_visit()
	Engine.time_scale = 1.0
	await _check_real_close()

	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_buffer(backup)
	file.close()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


# --- Onde a cama fica ----------------------------------------------------------------

func _check_places() -> void:
	print("== A cama em todas as versões da casa ==")
	var catalog: Resource = load("res://profiles/home_catalog.tres")
	var room: Vector3 = home.ROOM_SIZE
	var was_indoors: bool = player.is_indoors()
	# O interior da casa fica oculto quando o jogador está longe na praça (28.14); aqui
	# conferimos a cama dentro da sala.
	player.set_indoors(true)
	for theme in ["loft", "cabana"]:
		for layout in catalog.layouts:
			home.set_choices({"theme": theme, "layout": layout.id, "wall": "", "neon": ""})
			await physics_frame
			await physics_frame
			var tag := "%s/%s" % [theme, layout.id]
			var box := _box(bed)
			_check("[%s] a cama tem o tamanho de uma cama, no chão, dentro da sala" % tag,
					box.size.x > 1.5 and box.size.z > 2.0 and absf(box.position.y) < 0.02
					and absf(box.position.x) < room.x / 2.0 and box.end.x < room.x / 2.0
					and absf(box.position.z) < room.z / 2.0 and box.end.z < room.z / 2.0)
			var touching: Array[String] = []
			for id in layout.placements:
				var piece: Node3D = home.get_furniture(id)
				if piece != null and box.intersects(_box(piece)):
					touching.append(id)
			for node in home.find_children("*", "Node3D", true, false):
				var kind := str(node.get_meta("loft_piece", node.get_meta("cabin_piece", "")))
				if not kind.is_empty() and kind != "tapete" and box.intersects(_box(node)):
					touching.append(kind)
			_check("[%s] não toca nenhum móvel nem enfeite %s" % [tag, touching], touching.is_empty())
			# A frente da janela (0,6 m) e a da porta (1,7 m), na largura delas.
			var window := AABB(Vector3(home.WINDOW_LEFT, 0.0, -room.z / 2.0), Vector3(home.WINDOW_SIZE.x, 3.0, 1.6))
			var door := AABB(Vector3(home.DOOR_X - home.DOOR_WIDTH / 2.0, 0.0, room.z / 2.0 - 1.7), Vector3(home.DOOR_WIDTH, 3.0, 1.7))
			_check("[%s] não tapa a janela nem a porta" % tag, not box.intersects(window) and not box.intersects(door))
			var hit := _ray(bed.to_global(Vector3(0.0, 2.0, -1.0)), bed.to_global(Vector3(0.0, 0.1, -1.0)))
			_check("[%s] tem colisão na altura do colchão" % tag, not hit.is_empty() and bed.is_ancestor_of(hit["collider"])
					and absf(home.to_local(hit["position"]).y - bed.get_mattress_top()) < 0.02)
			var free := true
			for side in [-1.0, 1.0]:
				free = free and _is_free(bed.to_global(Vector3(side * 1.31, 0.05, -1.1)))
			_check("[%s] dá para ficar de pé dos dois lados" % tag, free)
			var layers_ok := true
			for mesh in bed.find_children("*", "MeshInstance3D", true, false):
				layers_ok = layers_ok and mesh.layers == home.INTERIOR_LAYER_MASK
			_check("[%s] é desenhada na camada do interior" % tag, layers_ok)
	player.set_indoors(was_indoors)


# --- Deitar -------------------------------------------------------------------------

func _check_third_person() -> void:
	print("== 3ª pessoa ==")
	root.get_node("AppConfig").set_view("third")
	player._view = "third"
	await _face_bed(Vector3(-0.4, 0.05, 1.0))
	for i in 60:
		await process_frame
	_check("o cartão diz o que a cama faz", player._current_look_info.get("title", "") == "Cama"
			and str(player._current_look_info.get("action", "")).contains("para dormir"))
	var camera: Camera3D = root.get_camera_3d()
	var view := camera.global_transform
	var body: Node3D = player.get_avatar().get_full_body()
	var head := _attach_head(body)
	await _press_interact()
	_check("E começa a deitar, e o menu não abre por cima", player.is_resting() and player.is_overlay_open())
	var moved := 0.0
	var seated := false
	var through := false
	var start := Time.get_ticks_msec()
	while bed.get_state() != bed.State.CLOSING and Time.get_ticks_msec() - start < 12000:
		await process_frame
		moved = maxf(moved, camera.global_position.distance_to(view.origin))
		moved = maxf(moved, camera.global_basis.z.distance_to(view.basis.z))
		seated = seated or absf(body.get_rest() - 1.0) < 0.1
		# Andando, o corpo contorna a cama.
		var spot: Vector3 = bed.to_local(body.global_position)
		through = through or (bed.get_state() == bed.State.WALKING and spot.z < 0.0 and absf(spot.x) < 0.86)
	_check("o corpo senta antes de deitar, sem atravessar a cama", seated and not through)
	_check("a câmera não andou nem girou (%.3f)" % moved, moved < 0.02)
	_check("deitado de vez, na cama", body.get_rest() == 2.0 and absf(bed.to_local(body.global_position).x) < 0.7)
	_check_head(head)
	await _finish_sleep("na 3ª pessoa")


## A cabeça em cima de um dos travesseiros, e não dentro dele nem no ar.
func _check_head(head: Node3D) -> void:
	var spot: Vector3 = bed.to_local(head.global_position)
	print("   a cabeça, na cama: ", spot)
	_check("a cabeça está no travesseiro", absf(absf(spot.x) - 0.335) < 0.15 and absf(spot.z + 1.76) < 0.2
			and spot.y > 0.586 and spot.y < 0.8)


func _finish_sleep(label: String) -> void:
	_quits = 0
	var lids: Node = bed.get_lids()
	var most := 0.0
	var start := Time.get_ticks_msec()
	while _quits == 0 and Time.get_ticks_msec() - start < 8000:
		await process_frame
		most = maxf(most, lids.get_closed())
	var took := (Time.get_ticks_msec() - start) / 1000.0
	_check("%s, os olhos fecham (%.1f s) e o hub fecha pelo caminho do menu" % [label, took],
			_quits == 1 and most >= 1.0 and took > 2.0 and took < 5.0)
	for i in 20:
		await process_frame
	_check("o fechar é pedido uma vez só", _quits == 1)
	bed.cancel_now()
	await _wait_light()


func _check_first_person() -> void:
	print("== 1ª pessoa ==")
	root.get_node("AppConfig").set_view("first")
	player._view = "first"
	await create_timer(0.6).timeout
	await _face_bed(Vector3(1.8, 0.05, -0.8))
	# Medida desde antes do E: uma troca de lugar logo no começo também conta.
	var before := root.get_camera_3d().global_position
	await _press_interact()
	var watch := {"in_light": 0.0, "in_dark": 0.0}
	await _watch_camera(watch, bed.State.CLOSING, before)
	_check("a câmera só trocou de lugar com a tela escura (à vista, %.3f m)" % watch["in_light"],
			watch["in_light"] < JUMP and watch["in_dark"] > JUMP)
	var eye: Vector3 = bed.to_local(root.get_camera_3d().global_position)
	_check("os olhos abrem no travesseiro", absf(eye.z + 1.7) < 0.2 and eye.y > 0.65 and eye.y < 0.95)
	var forward := home.global_basis.inverse() * -root.get_camera_3d().global_basis.z
	_check("olhando para a janela e para cima", forward.z < -0.7 and forward.y > 0.15)
	_check("você vê o seu corpo deitado", player.get_avatar().get_first_person_body().get_rest() == 2.0)
	await _finish_sleep("na 1ª pessoa")


## Mede o maior pulo da câmera num quadro, à vista e no escuro, até "state".
## "last" é onde ela estava no começo.
func _watch_camera(watch: Dictionary, state: int, last: Vector3) -> void:
	var dark: bool = fade.get_amount() >= 1.0
	var start := Time.get_ticks_msec()
	while bed.get_state() != state and Time.get_ticks_msec() - start < 12000:
		await process_frame
		var now := root.get_camera_3d().global_position
		var now_dark: bool = fade.get_amount() >= 0.999
		var key := "in_dark" if dark or now_dark else "in_light"
		watch[key] = maxf(watch[key], now.distance_to(last))
		last = now
		dark = now_dark


# --- Não dormir -----------------------------------------------------------------------

func _check_cancel() -> void:
	print("== Mexer-se cancela ==")
	_quits = 0
	var ways: Dictionary[String, Callable] = {
		"andar": func() -> void: Input.action_press("move_forward"),
		"olhar com o mouse": func() -> void: _move_mouse(Vector2(60.0, 0.0)),
		"olhar com o controle": func() -> void: Input.action_press("look_left", 0.8),
		"Esc": func() -> void: _press_escape(),
	}
	for way in ways:
		await _face_bed(Vector3(1.8, 0.05, -0.8))
		await _press_interact()
		await _until(bed.State.CLOSING)
		await create_timer(1.0).timeout
		var shut: float = bed.get_lids().get_closed()
		var before := root.get_camera_3d().global_position
		ways[way].call()
		var watch := {"in_light": 0.0, "in_dark": 0.0}
		await _watch_camera(watch, FREE, before)
		Input.action_release("move_forward")
		Input.action_release("look_left")
		await _wait_light()
		_check("%s: os olhos abrem e o jogador se levanta, no escuro" % way, shut > 0.1 and not player.is_resting()
				and bed.get_lids().get_closed() == 0.0 and watch["in_light"] < JUMP)
		var spot: Vector3 = bed.to_local(player.global_position)
		_check("%s: de pé, ao lado da cama" % way, absf(spot.x) > 1.2 and absf(spot.x) < 1.6 and _is_free(player.global_position + Vector3.UP * 0.02)
				and not player.get_avatar().is_posed() and player.get_avatar().get_full_body().get_rest() == 0.0)
	await create_timer(3.5).timeout
	_check("nada fechou, e o menu não abriu com o Esc", _quits == 0 and not player.is_overlay_open())
	# Um esbarrão no mouse não acorda; olhar em volta antes de os olhos pesarem, também não.
	await _face_bed(Vector3(1.8, 0.05, -0.8))
	await _press_interact()
	await _until(bed.State.AWAKE)
	_move_mouse(Vector2(300.0, 0.0))
	await _until(bed.State.CLOSING)
	_move_mouse(Vector2(6.0, 0.0))
	for i in 5:
		await process_frame
	_check("olhar em volta antes, e um esbarrão depois, não cancelam", bed.get_state() == bed.State.CLOSING)
	bed.cancel()
	await _until(FREE)
	await _wait_light()


func _check_apps() -> void:
	print("== Com um app aberto ==")
	var sessions := root.get_node("AppSessions")
	sessions._titles[99] = "Terminal"
	await _face_bed(Vector3(1.8, 0.05, -0.8))
	await _press_interact()
	for i in 5:
		await physics_frame
	_check("o primeiro E só avisa", not player.is_resting()
			and str(player._current_look_info.get("detail", "")) == "1 app aberto vai fechar")
	await _press_interact()
	_check("o segundo deita", player.is_resting())
	bed.cancel()
	await _until(FREE)
	await _wait_light()
	sessions._titles.erase(99)


func _check_move() -> void:
	print("== A casa muda de endereço com o jogador deitado ==")
	await _face_bed(Vector3(1.8, 0.05, -0.8))
	await _press_interact()
	await _until(bed.State.AWAKE)
	await _wait_light()
	var body: Node3D = player.get_avatar().get_full_body()
	var camera := root.get_camera_3d()
	var old: Transform3D = home.global_transform
	var body_before := old.affine_inverse() * body.global_transform
	var eye_before := old.affine_inverse() * camera.global_transform
	home.move_to(Transform3D(old.basis * Basis(Vector3.UP, 1.1), old.origin + Vector3(40.0, 3.0, -25.0)))
	await process_frame
	await process_frame
	var back: Transform3D = home.global_transform.affine_inverse()
	_check("o corpo vai junto", body_before.is_equal_approx(back * body.global_transform))
	_check("e a câmera, sem mudar a vista", (back * camera.global_transform).origin.distance_to(eye_before.origin) < 0.01
			and (back * camera.global_transform).basis.z.distance_to(eye_before.basis.z) < 0.01)
	_check("o jogador continua dentro da casa", home.holds(player.global_position))
	home.move_to(old)
	bed.cancel()
	await _until(FREE)
	await _wait_light()


func _check_visit() -> void:
	print("== A visita vê deitado ==")
	var visit: Node = home.get_visit()
	visit._on_peer_joined(7)
	var visitor: Node3D = visit.get_visitor(7)
	await _face_bed(Vector3(1.8, 0.05, -0.8))
	var standing: Dictionary = visit._player_pose()
	visitor.push_pose(standing)
	for i in 30:
		await process_frame
	_check("em pé, a visita aparece em pé", visitor.get_body().get_rest() == 0.0)
	await _press_interact()
	await _until(bed.State.AWAKE)
	var pose: Dictionary = visit._player_pose()
	_check("a pose tem só os campos de sempre", pose.size() == 5 and pose.has_all(["p", "y", "v", "f", "g"]))
	var protocol: GDScript = load("res://autoload/meeting/meeting_protocol.gd")
	var clean: Dictionary = protocol.clean_pose(pose)
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 500:
		visitor.push_pose(clean)
		await process_frame
	_check("deitado, a visita aparece deitada, no mesmo lugar", absf(visitor.get_body().get_rest() - 2.0) < 0.001  # (chega perto aos poucos)
			and visitor.global_position.distance_to(player.get_avatar().get_full_body().global_position) < 0.02)
	bed.cancel()
	await _until(FREE)
	await _wait_light()
	visit._on_peer_left(7)


# --- Fechar de verdade -----------------------------------------------------------------

## As duas ao mesmo tempo, cada uma com o seu log (o código de saída é o que vale).
func _check_real_close() -> void:
	print("== O hub fecha de verdade, a partir da cama ==")
	var pids: Dictionary[String, int] = {}
	for theme in ["loft", "cabana"]:
		pids[theme] = OS.create_process(OS.get_executable_path(), ["--headless", "--log-file", _close_log(theme),
				"--path", ProjectSettings.globalize_path("res://"), "-s", "res://tests/check_cama.gd", "--", CLOSE_FLAG, theme])
	var start := Time.get_ticks_msec()
	for theme in pids:
		while OS.is_process_running(pids[theme]) and Time.get_ticks_msec() - start < 90000:
			await create_timer(0.1).timeout
		var code := OS.get_process_exit_code(pids[theme])
		var text := FileAccess.get_file_as_string(_close_log(theme))
		_check("[%s] fecha com código 0, sem erro de script (código %d)" % [theme, code],
				code == 0 and text.contains("DORMIU") and not text.contains("NÃO DORMIU") and not text.contains("SCRIPT ERROR"))
		if code == -1:
			OS.kill(pids[theme])
		DirAccess.remove_absolute(_close_log(theme))


func _close_log(theme: String) -> String:
	return ProjectSettings.globalize_path("user://cama_%s.log" % theme)


func _close_for_real(theme: String) -> void:
	home.set_choices({"theme": theme, "layout": "padrao", "wall": "", "neon": ""})
	await _face_bed(Vector3(1.8, 0.05, -0.8))
	await _press_interact()
	await _until(bed.State.ASLEEP)
	print("DORMIU" if bed.get_state() == bed.State.ASLEEP else "NÃO DORMIU")
	await create_timer(5.0).timeout
	quit(3)  # o quit_hub não fechou


# --- Ajudantes ------------------------------------------------------------------------

## Põe o jogador num ponto da cama (no espaço dela), olhando para o colchão.
func _face_bed(spot: Vector3) -> void:
	var feet: Vector3 = bed.to_global(spot)
	var target: Vector3 = bed.to_global(Vector3(0.0, 0.4, -0.9))
	player.teleport_to(Transform3D(Basis.looking_at((target - feet) * Vector3(1.0, 0.0, 1.0)), feet))
	player.set_indoors(true)
	var eye: Vector3 = player._head.global_position
	player._head.rotation.x = -atan2(eye.y - target.y, Vector2(eye.x - target.x, eye.z - target.z).length())
	for i in 6:
		await physics_frame


func _press_interact() -> void:
	Input.action_press("interact")
	for i in 3:
		await physics_frame
	Input.action_release("interact")
	for i in 2:
		await physics_frame


func _press_escape() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_ESCAPE
	key.keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key)


func _move_mouse(pixels: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.relative = pixels
	motion.screen_relative = pixels
	root.push_input(motion)


func _until(state: int) -> void:
	var start := Time.get_ticks_msec()
	while bed.get_state() != state and Time.get_ticks_msec() - start < 12000:
		await process_frame


func _wait_light() -> void:
	var start := Time.get_ticks_msec()
	while fade.get_amount() > 0.0 and Time.get_ticks_msec() - start < 3000:
		await process_frame


func _attach_head(body: Node3D) -> Node3D:
	var holder := BoneAttachment3D.new()
	holder.bone_name = AvatarClips.HEAD
	body.get_skeleton().add_child(holder)
	return holder


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return home.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


## Cabe a cápsula do jogador, em pé, com os pés em "feet"?
func _is_free(feet: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.39
	capsule.height = 1.75
	query.shape = capsule
	query.collision_mask = 1
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * 0.9)
	return home.get_world_3d().direct_space_state.intersect_shape(query).is_empty()


## A caixa de tudo que "node" desenha, no espaço da casa.
func _box(node: Node3D) -> AABB:
	var result := AABB()
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or mesh.mesh == null:
			continue
		var box := home.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		result = box if result.size == Vector3.ZERO else result.merge(box)
	return result


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
