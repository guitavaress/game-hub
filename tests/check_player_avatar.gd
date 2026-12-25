extends SceneTree
## Teste do seu corpo em primeira pessoa (Fase 20.3). Guarda o config.cfg e
## devolve no fim.
##   - o rig tem dois corpos: o de primeira pessoa (sem cabeça, sem sombra) e o
##     inteiro (com cabeça), com a sombra numa cópia "só sombra";
##   - a câmera do jogador vê o de primeira pessoa e a sombra do inteiro, mas
##     não o inteiro; a do espelho vê o inteiro e não o de primeira pessoa; a da
##     janela não vê nenhum;
##   - as camadas trocam ao entrar e ao sair de casa; o sol do mundo não acende
##     o corpo em casa, e as luzes da casa acendem;
##   - o corpo anda quando o jogador anda, e para quando ele para; os dois corpos
##     estão sempre na mesma fase do passo, nas duas visões (24.6);
##   - parado, olhar em volta não arrasta os corpos (24.6), e num giro de 180° o corpo
##     sem cabeça não entra na frente da câmera, parado nem andando;
##   - o teleporte e o provador chegam já na pose de parado, sem o fim do passo;
##   - o V no meio do pulo não põe o corpo em pé no ar, e parado não mexe os pés;
##   - na viagem e na abertura, o de primeira pessoa some e volta;
##   - o provador põe o inteiro no lugar, visto pela câmera, e o devolve;
##   - a terceira pessoa (o jogador manda no set_view, 20.4) mostra o inteiro;
##   - trocar as cores no config.cfg pinta os dois corpos.

const CONFIG := "user://config.cfg"
const INSIDE := 1 << 15    # AvatarBody.INDOOR_VIEW_LAYER (16)
const OUTSIDE := 1 << 16   # AvatarBody.VIEW_LAYER (17)
const REFLECTION := 1 << 18
const INTERIOR := 1 << 19

## O que não pode aparecer na câmera da primeira pessoa num giro rápido.
const IN_THE_WAY: Array[StringName] = [AvatarClips.HIPS, AvatarClips.CHEST, AvatarClips.UPPER_CHEST, AvatarClips.NECK,
		AvatarClips.LEFT_SHOULDER, AvatarClips.RIGHT_SHOULDER, AvatarClips.LEFT_UPPER_ARM, AvatarClips.RIGHT_UPPER_ARM]

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var app = root.get_node("AppConfig")
	var backup := FileAccess.get_file_as_string(CONFIG)
	for setter in ["set_home_theme", "set_home_layout", "set_home_wall_color", "set_home_neon_color"]:
		app.call(setter, "")
	app.set_view("first")
	load("res://tests/quiet_friends.gd").install(root)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(1.0).timeout
	root.get_node("GameLauncher")._poll_timer.paused = true
	var player = city.get_node("Player")
	var camera: Camera3D = player.get_node("Head/Camera3D")
	var home = city.get_home()
	var mirror = home.get_furniture("espelho")
	var avatar = player.get_avatar()
	var first = avatar.get_first_person_body()
	var full = avatar.get_full_body()

	var plaza: Transform3D = player.global_transform

	print("== os dois corpos ==")
	_check("o jogador tem o corpo (filho dele)", avatar != null and avatar.get_parent() == player)
	_check("o de primeira pessoa está sem cabeça; o inteiro, com", first.is_head_hidden() and not full.is_head_hidden())
	_check("o de primeira pessoa não faz sombra", _all_cast(first.get_meshes(), GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	_check("a sombra é do inteiro, numa cópia só sombra", not full.get_shadow_twins().is_empty()
			and _all_cast(full.get_shadow_twins(), GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
			and full.get_shadow_twins().all(func(t: MeshInstance3D) -> bool: return t.visible))
	_check("o corpo fica um pouco atrás da câmera (%.2f m)" % avatar.FIRST_PERSON_BACK,
			first.position.is_equal_approx(Vector3(0.0, 0.0, avatar.FIRST_PERSON_BACK))
			and full.position.is_equal_approx(first.position))
	var forward: Vector3 = -player.global_basis.z
	_check("os dois olham para onde o jogador olha", first.global_basis.z.normalized().dot(forward) > 0.999
			and full.global_basis.z.normalized().dot(forward) > 0.999)

	print("== na rua ==")
	player.set_indoors(false)
	await _frames(2)
	_check("a câmera do jogador vê o de primeira pessoa", _layers(first) & camera.cull_mask != 0)
	_check("e não vê o inteiro", _layers(full) & camera.cull_mask == 0)
	_check("mas vê a sombra dele (a Godot só faz sombra do que a câmera vê)",
			full.get_shadow_twin_layers() & camera.cull_mask != 0)
	_check("de primeira pessoa e sombra na camada de fora (17)", _layers(first) == OUTSIDE and full.get_shadow_twin_layers() == OUTSIDE)
	_check("o inteiro na camada do reflexo", _layers(full) == REFLECTION)
	var sky_masks := _sky_masks(city)
	_check("o sol (e a lua) do mundo acendem o corpo na rua", not sky_masks.is_empty()
			and sky_masks.all(func(mask: int) -> bool: return mask & OUTSIDE != 0))
	_check("a câmera do espelho não vê o de primeira pessoa nem a sombra",
			mirror.get_mirror_camera().cull_mask & (INSIDE | OUTSIDE) == 0)
	var window_hidden: int = home.get_window_view().hidden_layers
	_check("a janela da casa não retrata nenhum corpo", window_hidden & (INSIDE | OUTSIDE | REFLECTION) == INSIDE | OUTSIDE | REFLECTION)

	print("== andar ==")
	_check("parado: sem passo", first.get_step_phase() < 0.0 and full.get_step_phase() < 0.0)
	Input.action_press("move_forward")
	await create_timer(0.8).timeout
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	_check("andando (%.1f m/s): o corpo anda" % speed, speed > 3.0 and first.get_step_phase() >= 0.0)
	_check("os dois na mesma fase do passo", first.get_step_phase() == full.get_step_phase())
	Input.action_release("move_forward")
	await create_timer(1.0).timeout
	_check("parou: sem passo de novo", first.get_step_phase() < 0.0 and full.get_step_phase() < 0.0)
	# Olhar 40° para o lado: o quadril espera, e os corpos ficam atrás dele.
	var stood: Vector3 = first.global_position
	player.rotation.y += deg_to_rad(40.0)
	await _settle()
	_check("virando 40° parado, o quadril fica (%.0f°)" % rad_to_deg(first.get_hips_turn()),
			absf(rad_to_deg(first.get_hips_turn()) + 40.0) < 6.0 and first.get_hips_turn() == full.get_hips_turn())
	_check("e os corpos não são arrastados (%.1f cm)" % (first.global_position.distance_to(stood) * 100.0),
			first.global_position.distance_to(stood) < 0.02 and full.global_position.is_equal_approx(first.global_position))

	# Na corrida rápida o tronco vai à frente: o pescoço não pode chegar à câmera.
	var lead := [-1.0]
	var skeleton: Skeleton3D = first.get_skeleton()
	var measure := func() -> void:
		var neck := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(AvatarClips.NECK))
		lead[0] = maxf(lead[0], -(player.global_transform.affine_inverse() * neck.origin).z)
	skeleton.skeleton_updated.connect(measure)
	player.teleport_to(player.global_transform)
	Input.action_press("sprint")
	Input.action_press("move_forward")
	await create_timer(0.7).timeout
	var fastest := Vector2(player.velocity.x, player.velocity.z).length()
	Input.action_release("move_forward")
	Input.action_release("sprint")
	skeleton.skeleton_updated.disconnect(measure)
	_check("correndo a %.1f m/s, o pescoço fica atrás da câmera (%.0f cm)" % [fastest, -lead[0] * 100.0], fastest > 6.0 and lead[0] < -0.05)
	await create_timer(0.6).timeout

	print("== o giro rápido, na primeira pessoa ==")
	# Com poucos quadros por segundo também: ali o olhar anda muito de um quadro para o outro.
	for turn: Array in [[false, 1.0, 0], [false, -1.0, 0], [true, 1.0, 0], [true, -1.0, 0],
			[true, 1.0, 60], [true, -1.0, 60], [true, 1.0, 25], [true, -1.0, 25]]:
		var walking: bool = turn[0]
		Engine.max_fps = turn[2]
		player.teleport_to(plaza)
		if walking:
			Input.action_press("move_forward")
		await create_timer(0.5).timeout
		var seen: Dictionary[StringName, bool] = {}
		var frames := [0]
		var look := func() -> void:
			frames[0] += 1
			for bone in IN_THE_WAY:
				var spot: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
				if camera.is_position_in_frustum(spot):
					seen[bone] = true
		skeleton.skeleton_updated.connect(look)
		player.get_node("Head").rotation.x = deg_to_rad(-20.0)
		var from: float = player.rotation.y
		var t := 0.0
		while t < 1.0:
			t += root.get_process_delta_time()
			player.rotation.y = from + PI * turn[1] * minf(t / 0.25, 1.0)
			await process_frame
		skeleton.skeleton_updated.disconnect(look)
		Input.action_release("move_forward")
		_check("180° em 0,25 s para a %s, %s, %s: nenhuma junta do tronco ou do ombro na tela %s" % [
				"esquerda" if turn[1] > 0.0 else "direita", "andando" if walking else "parado",
				"a %d quadros/s" % turn[2] if turn[2] > 0 else "sem limite de quadros", seen.keys()], seen.is_empty() and frames[0] > 15)
	Engine.max_fps = 0

	print("== chegar a um lugar novo ==")
	player.teleport_to(plaza)
	await create_timer(0.5).timeout
	Input.action_press("move_forward")
	await create_timer(0.5).timeout
	Input.action_release("move_forward")
	player.teleport_to(plaza)
	var gap := await _arrival_gap(full)
	_check("o teleporte no meio do passo chega já parado (%.1f cm até a pose de parado)" % (gap * 100.0), gap < 0.03)
	Input.action_press("move_forward")
	await create_timer(0.5).timeout
	Input.action_release("move_forward")
	var stand := Transform3D(plaza.basis.rotated(Vector3.UP, PI), plaza.origin)
	avatar.hold_pose(stand)
	gap = await _arrival_gap(full)
	_check("o provador no meio do passo também (%.1f cm)" % (gap * 100.0), gap < 0.03)
	# Saindo dele: o inteiro volta de onde estava, virado 25° em relação ao jogador.
	avatar.hold_pose(Transform3D(first.global_basis.rotated(Vector3.UP, deg_to_rad(25.0)), first.global_position))
	await create_timer(0.3).timeout
	avatar.release_pose()
	await _settle()
	_check("e na saída os dois corpos olham para o mesmo lado (%.0f° e %.0f°)" % [rad_to_deg(first.get_hips_turn()),
			rad_to_deg(full.get_hips_turn())], absf(first.get_hips_turn() - full.get_hips_turn()) < 0.01)

	print("== o V no meio do pulo, e parado ==")
	player.teleport_to(plaza)
	await create_timer(0.5).timeout
	var highest := [0.0]
	var full_skeleton: Skeleton3D = full.get_skeleton()
	var feet := func() -> void:
		highest[0] = 0.0
		for bone: StringName in [AvatarClips.LEFT_FOOT, AvatarClips.RIGHT_FOOT]:
			highest[0] = maxf(highest[0], full.to_local(full_skeleton.global_transform
					* full_skeleton.get_bone_global_pose(full_skeleton.find_bone(bone)).origin).y)
	full_skeleton.skeleton_updated.connect(feet)
	Input.action_press("jump")
	await create_timer(0.3).timeout
	Input.action_release("jump")
	var before: float = highest[0]
	player.toggle_view()
	await _settle()
	_check("no ar, o pé segue encolhido (%.0f cm antes, %.0f depois)" % [before * 100.0, highest[0] * 100.0],
			not player.is_on_floor() and before > 0.15 and highest[0] > before - 0.05)
	await create_timer(1.5).timeout
	# A altura de antes, e não uma fixa: na praça, o pé está em cima da placa (24.8).
	var standing: float = highest[0]
	player.toggle_view()
	var moved := 0.0
	var until := Time.get_ticks_msec() + 900
	while Time.get_ticks_msec() < until:
		await process_frame
		moved = maxf(moved, absf(highest[0] - standing))
	_check("parado, a troca de visão não mexe os pés (o tornozelo, a %.1f cm, muda até %.1f cm em toda a transição)" % [
			standing * 100.0, moved * 100.0], standing > 0.03 and moved < 0.01)
	full_skeleton.skeleton_updated.disconnect(feet)

	print("== em casa ==")
	player.teleport_to(home.get_spawn_transform())
	player.set_indoors(true)
	await _frames(3)
	_check("em casa", player.is_indoors() and avatar.is_indoors())
	_check("de primeira pessoa e sombra na camada de dentro (16)", _layers(first) == INSIDE and full.get_shadow_twin_layers() == INSIDE)
	_check("a câmera do jogador vê o de primeira pessoa e não o inteiro",
			_layers(first) & camera.cull_mask != 0 and _layers(full) & camera.cull_mask == 0)
	_check("a câmera do espelho vê o inteiro e não o de primeira pessoa",
			_layers(full) & mirror.get_mirror_camera().cull_mask != 0 and _layers(first) & mirror.get_mirror_camera().cull_mask == 0)
	_check("o sol do mundo não acende o corpo em casa",
			sky_masks.all(func(mask: int) -> bool: return mask & (INSIDE | REFLECTION | INTERIOR) == 0))
	var sunlight: Light3D = home.get_sunlight()
	_check("o sol da janela acende o corpo em casa", sunlight.light_cull_mask & (INSIDE | REFLECTION) == INSIDE | REFLECTION)
	var lamps_ok := true
	for lamp: Light3D in home.get_lamps():
		lamps_ok = lamps_ok and lamp.light_cull_mask & (INSIDE | REFLECTION) == INSIDE | REFLECTION
	_check("as luminárias acendem o corpo em casa", lamps_ok and not home.get_lamps().is_empty())
	player.set_indoors(false)
	await _frames(2)
	_check("ao sair, volta à camada de fora", _layers(first) == OUTSIDE and full.get_shadow_twin_layers() == OUTSIDE)
	player.set_indoors(true)
	await _frames(2)

	print("== provador ==")
	_stand_in_front(player, home, mirror, 1.6)
	await _frames(4)
	player.focus_on(mirror)
	await create_timer(0.6).timeout
	var spot: Vector3 = mirror.to_global(mirror.FITTING_SPOT)
	_check("o foco no espelho pede a pose", player.is_focused() and avatar.is_posed())
	_check("o inteiro está no lugar", full.global_position.distance_to(spot) < 0.01)
	_check("e a câmera do jogador o vê, com sombra", _layers(full) & camera.cull_mask != 0
			and _all_cast(full.get_meshes(), GeometryInstance3D.SHADOW_CASTING_SETTING_ON) and full.get_shadow_twin_layers() == 0)
	_check("o de primeira pessoa some", not first.visible)
	player.leave_focus(true)
	await _settle()
	_check("ao sair, o inteiro volta para o jogador", not avatar.is_posed()
			and full.global_position.distance_to(player.to_global(Vector3(0.0, 0.0, avatar.FIRST_PERSON_BACK))) < 0.01)
	_check("e some da câmera do jogador de novo", _layers(full) & camera.cull_mask == 0 and first.visible)

	await _check_eyes(player, home, mirror, camera)

	print("== viagem e abertura ==")
	var there := Transform3D(player.global_basis, player.global_position + player.global_basis.x * 0.5)
	player.travel_to(there, "", 0.1, 0.05)
	await _settle()
	_check("na viagem, o de primeira pessoa some", not first.visible)
	await create_timer(0.6).timeout
	_check("depois da viagem, volta", first.visible and not player.is_traveling())
	player.start_intro()
	await _settle()
	_check("na abertura, some", not first.visible)
	player.finish_intro()
	await _settle()
	_check("depois da abertura, volta", first.visible)

	print("== a visão (a terceira pessoa da 20.4 chama o set_view) ==")
	player.toggle_view()
	await create_timer(0.6).timeout
	await _frames(1)
	_check("o jogador passou o corpo para a terceira pessoa", avatar.get_view() == "third")
	_check("terceira pessoa: o de primeira pessoa some", not first.visible)
	_check("e a câmera do jogador vê o inteiro, que faz a própria sombra", _layers(full) & camera.cull_mask != 0
			and _all_cast(full.get_meshes(), GeometryInstance3D.SHADOW_CASTING_SETTING_ON) and full.get_shadow_twin_layers() == 0)
	_check("em casa, o espelho também o vê", _layers(full) & mirror.get_mirror_camera().cull_mask != 0)
	_check("o inteiro fica no meio do jogador (sem o recuo)", full.position.is_equal_approx(Vector3.ZERO))
	# 20.3.1: escondido (viagem, foco), a terceira pessoa também tira o inteiro
	# da câmera; a sombra fica na cópia. E o provador o mostra mesmo escondido.
	var near := Transform3D(player.global_basis, player.global_position + player.global_basis.x * 0.3)
	player.travel_to(near, "", 0.1, 0.05)
	await _settle()
	_check("terceira pessoa + viagem: o inteiro sai da câmera, a sombra fica", avatar.is_hidden()
			and _layers(full) & camera.cull_mask == 0 and full.get_shadow_twin_layers() == INSIDE)
	await create_timer(0.6).timeout
	_check("depois da viagem, o inteiro volta para a câmera", not avatar.is_hidden()
			and _layers(full) & camera.cull_mask != 0 and full.get_shadow_twin_layers() == 0)
	_stand_in_front(player, home, mirror, 1.6)
	await _frames(4)
	player.focus_on(mirror)
	await create_timer(0.6).timeout
	_check("terceira pessoa + provador (escondido): o inteiro posado, visto e com sombra",
			avatar.is_hidden() and avatar.is_posed() and _layers(full) & camera.cull_mask != 0
			and _all_cast(full.get_meshes(), GeometryInstance3D.SHADOW_CASTING_SETTING_ON))
	_check("no provador, o inteiro está parado", full.get_step_phase() < 0.0)
	avatar.settle()
	var before_turn: Basis = full.global_basis
	avatar.turn_pose(0.6)
	_check("turn_pose gira o inteiro posado, sem torcer", before_turn.z.signed_angle_to(full.global_basis.z, Vector3.UP) > 0.59
			and absf(full.get_hips_turn()) < 0.01)
	await _check_walk_in_place(player, avatar)
	player.leave_focus(true)
	await _settle()
	_check("o provador fechou no meio do andar: para na hora, e os pés voltam ao chão", not avatar.is_walking_in_place()
			and full.get_step_phase() < 0.0 and full.get_detail() == AvatarBody.Detail.AUTO)
	avatar.walk_in_place()
	_check("fora do provador, não anda no lugar", not avatar.is_walking_in_place())
	before_turn = full.global_basis
	avatar.turn_pose(0.6)
	_check("fora do provador, turn_pose não faz nada", full.global_basis.is_equal_approx(before_turn))
	_check("saindo do provador na terceira pessoa, o inteiro segue visto", not avatar.is_posed()
			and _layers(full) & camera.cull_mask != 0)
	avatar.set_view("lado")
	_check("visão inválida é ignorada", avatar.get_view() == "third")
	player.toggle_view()
	await create_timer(0.6).timeout
	await _frames(1)
	_check("de volta à primeira pessoa", first.visible and _layers(full) & camera.cull_mask == 0
			and full.get_shadow_twin_layers() == INSIDE)

	print("== de lado, de ré e a troca de visão andando (24.6) ==")
	player.teleport_to(plaza)  # em casa, ele encostava num móvel logo no começo
	await _settle()
	Input.action_press("move_right")
	var turned := 0.0
	var together := true
	for i in 40:
		await physics_frame
		turned = minf(turned, rad_to_deg(full.get_hips_turn()))
		together = together and first.get_hips_turn() == full.get_hips_turn()
	_check("de lado, o quadril acompanha em parte (%.0f°), nos dois corpos" % turned, turned < -30.0 and turned > -60.0 and together)
	Input.action_release("move_right")
	Input.action_press("move_back")
	await create_timer(0.4).timeout
	_check("de ré, o corpo não se vira (%.0f°)" % rad_to_deg(full.get_hips_turn()),
			absf(rad_to_deg(full.get_hips_turn())) < 25.0 and full.get_step_phase() >= 0.0)
	Input.action_release("move_back")
	player.teleport_to(home.get_spawn_transform())
	Input.action_press("move_forward")
	player.toggle_view()
	await create_timer(0.5).timeout
	_check("na terceira pessoa, o corpo escondido segue na mesma fase", not first.visible
			and first.get_step_phase() >= 0.0 and first.get_step_phase() == full.get_step_phase())
	player.toggle_view()
	Input.action_release("move_forward")
	await create_timer(0.6).timeout
	_check("e na volta também", first.visible and first.get_step_phase() == full.get_step_phase())

	print("== cores ==")
	var data: Dictionary = app.get_avatar().duplicate(true)
	data["colors"] = (data.get("colors", {}) as Dictionary).duplicate()
	data["colors"]["shirt"] = "#c0392b"
	app.set_avatar(data)
	await _frames(1)
	_check("os dois corpos trocam de camiseta na hora",
			(first.get_palette().get_shader_parameter("shirt_color") as Color).to_html(false) == "c0392b"
			and (full.get_palette().get_shader_parameter("shirt_color") as Color).to_html(false) == "c0392b")

	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


## As camadas das malhas desenhadas de um corpo (-1 se forem diferentes).
func _layers(body: Node) -> int:
	var layers := -1
	for mesh: MeshInstance3D in body.get_meshes():
		layers = mesh.layers if layers == -1 or layers == mesh.layers else -2
	return layers if layers >= 0 else -1


func _all_cast(meshes: Array, setting: int) -> bool:
	return not meshes.is_empty() and meshes.all(func(m: MeshInstance3D) -> bool: return m.cast_shadow == setting)


## As máscaras de luz do céu (o sol e a lua: os DirectionalLight3D da cidade).
func _sky_masks(city: Node) -> Array[int]:
	var masks: Array[int] = []
	for node in city.find_children("*", "DirectionalLight3D", true, false):
		masks.append((node as DirectionalLight3D).light_cull_mask)
	return masks


## O jogador a "meters" do vidro, olhando para ele.
func _stand_in_front(player: Node3D, home: Node3D, mirror: Node3D, meters: float) -> void:
	var normal: Vector3 = mirror.get_normal()
	var feet: Vector3 = mirror.global_position + normal * meters
	feet.y = home.global_position.y + 0.1
	player.teleport_to(Transform3D(Basis.looking_at(-normal), feet))
	player.get_node("Head").rotation.x = 0.0


## O quanto (m) a pose dos primeiros quadros depois de chegar está longe da de 1 s
## depois, nos pés e no quadril, em relação ao corpo.
func _arrival_gap(body: AvatarBody) -> float:
	var skeleton := body.get_skeleton()
	var now: Array[Vector3] = []
	var read := func() -> void:
		now.clear()
		for bone: StringName in [AvatarClips.HIPS, AvatarClips.LEFT_FOOT, AvatarClips.RIGHT_FOOT]:
			now.append(body.to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin))
	skeleton.skeleton_updated.connect(read)
	await _settle()
	var early := now.duplicate()
	await create_timer(1.0).timeout
	skeleton.skeleton_updated.disconnect(read)
	var gap := 0.0
	for i in early.size():
		gap = maxf(gap, now[i].distance_to(early[i]))
	return gap if early.size() == 3 else INF


## Espera o _process do jogador rodar (sem janela, vários quadros de física
## cabem numa volta só, e o _process ainda não rodou).
func _settle() -> void:
	for i in 3:
		await process_frame


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


## A CÂMERA NA ALTURA DOS OLHOS do avatar, e parada no provador enquanto se troca de avatar.
func _check_eyes(player: Node3D, home: Node3D, mirror: Node3D, camera: Camera3D) -> void:
	print("== a câmera na altura dos olhos ==")
	var avatars := root.get_node("Avatars")
	var before: AvatarSpec = avatars.get_mine()
	var body: AvatarBody = player.get_avatar().get_full_body()
	for row: Array in [["astronauta", 0.0], ["cooltiger", 0.0], ["man", 0.0], ["avocado", player.EYES_MIN], ["human", AvatarBody.DEFAULT_EYES]]:
		await _wear(avatars, body, row[0])
		var wanted: float = row[1] if row[1] > 0.0 else body.eyes
		var eye := camera.global_position.y - player.global_position.y
		_check("%s: a câmera a %.2f m (olhos a %.2f)" % [row[0], eye, body.eyes], body.spec.body == row[0] and absf(eye - wanted) < 0.03)
	_stand_in_front(player, home, mirror, 1.6)
	await _frames(4)
	player.focus_on(mirror)
	await create_timer(0.8).timeout
	var pose := camera.global_transform
	await _wear(avatars, body, "astronauta")
	_check("no provador, trocar de avatar não mexe a câmera (%.3f m)" % camera.global_position.distance_to(pose.origin),
			camera.global_transform.is_equal_approx(pose))
	player.leave_focus()
	await create_timer(0.8).timeout
	_check("e, ao sair, ela já está nos olhos do novo (%.2f m)" % (camera.global_position.y - player.global_position.y),
			not player.is_focused() and absf(camera.global_position.y - player.global_position.y - body.eyes) < 0.03)
	avatars.set_mine(before)
	while body.is_loading():
		await process_frame
	await _settle()


func _wear(avatars: Node, body: AvatarBody, id: String) -> void:
	var spec := AvatarSpec.new()
	spec.body = id
	avatars.set_mine(spec)
	await process_frame
	while body.is_loading():
		await process_frame
	await _frames(3)


## O ANDAR NO LUGAR (25.20): o inteiro anda sem sair do lugar e sem som, e para sozinho. No fim,
## fica andando, para quem chama fechar o provador no meio.
func _check_walk_in_place(player: Node, avatar: Node3D) -> void:
	var full: AvatarBody = avatar.get_full_body()
	var spot := full.global_position
	var sounds: int = player.steps_played
	avatar.walk_in_place()
	await create_timer(1.2).timeout
	_check("andar no lugar: anda, no mesmo lugar", full.get_step_phase() >= 0.0 and full.global_position.is_equal_approx(spot))
	_check("com os pés soltos do chão (o peso da trava: %.1f)" % full.get_feet().weight, full.get_feet().weight == 0.0)
	# Virados para lados diferentes, as contas dos dois podem diferir no arredondamento.
	var apart: float = avatar.get_first_person_body().get_step_phase() - full.get_step_phase()
	_check("e os dois corpos na mesma fase (%.6f)" % apart, absf(apart) < 0.001)
	avatar.turn_pose(0.3)
	await _frames(2)
	_check("girar com o mouse não o para", full.get_step_phase() >= 0.0 and avatar.is_walking_in_place())
	await create_timer(4.0).timeout
	_check("depois de uns segundos, para sozinho, e os pés voltam ao chão", not avatar.is_walking_in_place()
			and full.get_step_phase() < 0.0 and full.get_feet().weight == 1.0)
	_check("sem nenhum som de passo", player.steps_played == sounds)
	avatar.walk_in_place()
	await create_timer(0.6).timeout
	avatar.set_view(AppConfig.VIEW_FIRST)
	await _frames(2)
	_check("trocar de vista também o para", not avatar.is_walking_in_place() and full.get_step_phase() < 0.0)
	avatar.set_view(AppConfig.VIEW_THIRD)
	avatar.walk_in_place()
	await create_timer(0.6).timeout


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
