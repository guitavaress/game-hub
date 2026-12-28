extends SceneTree
## Teste da cabeça e da câmera (Fase 24.9), num chão liso, sem a cidade. A pose se lê no
## osso, depois dos modificadores (o skeleton_updated):
##   - o olhar do corpo (look_at_point): a cabeça aponta para o ponto dentro do limite, não
##     passa dele nem da velocidade máxima, igual a 30, 60 e 144 quadros; o tronco vai em
##     parte; o ponto nas costas não a faz trocar de lado; look_ahead() volta; serve ao
##     corpo que nunca anda (o amigo parado); na cama, nada vira;
##   - no jogador: a cabeça do corpo inteiro (a 3ª pessoa, o espelho e a sombra) segue a
##     mira, para os lados e na altura; parado, só ela e o tronco viram;
##   - a câmera da 1ª pessoa: andando, segue a cabeça com o teto por eixo, e o ponto olhado
##     (CameraFeel.GAZE_DISTANCE) não anda na tela; os letreiros, de 5 a 40 m, andam poucos
##     pixels; não dá saltos de um quadro para o outro a 60, 144 e 240; com
##     a opção desligada, não sai do repouso; virar e olhar para baixo não a arrastam;
##   - descendo a escada na velocidade da rua, a câmera não afunda com o quadril;
##   - no foco (a tela e a luneta), na viagem, na cama, na abertura e na 3ª pessoa, nada
##     disto mexe na câmera (uma conferência por porta de entrada);
##   - o teleporte, o elevador e a casa que muda de lugar não dão tranco na câmera, e a
##     cabeça do corpo viaja junto: em relação à sala, ela olha para o mesmo lado;
##   - na 1ª pessoa, o braço não sobe até o meio da tela, e numa meia-volta olhando para
##     baixo o ombro não passa na frente da câmera.
##
## RODA EM TEMPO ACELERADO, com --fixed-fps 60 (o run_tests.sh já passa; à mão:
## bash tools/godot_da_bateria.sh --headless --fixed-fps 60 --path . -s res://tests/check_cabeca.gd).
## Cada parte escolhe a taxa que mede (_set_rate), e o teste confere que é ela mesma.

const CONFIG := "user://config.cfg"
const RATES: Array[int] = [30, 60, 144]
const Passo := preload("res://tests/check_passo.gd")
## Quanto (graus) a animação ainda mexe a cabeça em volta do olhar.
const HEAD_LOOSE := 6.0
## Os tetos da câmera (m), com um fio de folga.
const SWAY_MAX := Vector3(0.0181, 0.0281, 0.0151)
## Onde fica a escada: o bico (z) e a altura da varanda.
const STAIR := Vector3(60.0, 0.51, 0.0)


## O contrato de uma tela 3D ou da luneta (Player.focus_on).
class FakeScreen:
	extends Node3D

	func get_camera_pose(_fov: float, _aspect: float) -> Transform3D:
		return global_transform

	func set_focused(_on: bool, _player: Node = null) -> void:
		pass


## O mais rápido (m/s) que o balanço anda, em qualquer taxa: 0,67, ao frear da corrida e ao
## chegar a outro lugar. Um salto de 2,6 cm num quadro dá 1,6 a 60 quadros e 6,2 a 240.
const RUN_SPEED := 0.8
## Quanto (pixels, de uma tela de 1080 linhas) um letreiro pode andar de cima a baixo ou de
## um lado ao outro, correndo, a cada distância (m).
const SIGNS: Dictionary[float, float] = {5.0: 4.5, 12.0: 0.1, 20.0: 1.5, 40.0: 2.5}

## Avisa depois do quadro do jogador: a câmera como ela vai para a tela.
class After:
	extends Node
	signal ticked

	func _process(_delta: float) -> void:
		ticked.emit()


## O contrato da cama (Player.start_rest).
class FakeBed:
	extends Node3D

	func get_pillow_eye() -> Vector3:
		return global_position

	func cancel_now() -> void:
		pass


var failures := 0
## Sem o tipo Player: este script compila antes dos autoloads que ele usa.
var player: CharacterBody3D
var camera: Camera3D
var app: Node
var feel: Node
var after: After


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	app = root.get_node("AppConfig")
	var backup := FileAccess.get_file_as_string(CONFIG)
	app.set_view("first")
	app.set_camera_motion(true)
	_build_floor()
	await _set_rate(60)
	if failures > 0:
		quit(1)
		return
	# Depois de "--", só estas partes (ex.: "-- camera braco"); sem nada, todas.
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty() or "olhar" in parts:
		for rate in RATES:
			await _check_look(rate)
		await _check_others()
	player = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	camera = player.get_node("Head/Camera3D")
	feel = player._camera_feel
	after = After.new()
	after.process_priority = 1000
	root.add_child(after)
	for part: Array in [["jogador", _check_player_look], ["camera", _check_camera], ["quadros", _check_smooth],
			["mudancas", _check_changes], ["escada", _check_stairs], ["estados", _check_states], ["lugar", _check_places], ["braco", _check_arms]]:
		if parts.is_empty() or part[0] in parts:
			await (part[1] as Callable).call()
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


# --- O olhar do corpo -----------------------------------------------------------------------

func _check_look(rate: int) -> void:
	print("== O olhar do corpo, a %d quadros por segundo ==" % rate)
	var delta := 1.0 / rate
	var walker := Passo.Walker.new(root, "olhar")
	var body: AvatarBody = walker.body
	await _look_for(walker, delta, 0.5)
	_check("sem ninguém pedir, a cabeça olha para a frente (%s)" % _aim(walker), _aim(walker).length() < HEAD_LOOSE)
	for goal: Vector2 in [Vector2(40.0, 0.0), Vector2(-60.0, 20.0), Vector2(0.0, 40.0), Vector2(0.0, -45.0), Vector2(70.0, -30.0)]:
		body.look_at_point(_point(goal))
		await _look_for(walker, delta, 0.8)
		_check("ponto a %s graus: a cabeça aponta para %s" % [goal, _aim(walker)], _aim(walker).distance_to(goal) < HEAD_LOOSE)
	# (a pose parada já traz o peito um pouco virado)
	body.look_ahead()
	await _look_for(walker, delta, 1.0)
	var straight := await _yaw_from_rest(walker, AvatarClips.UPPER_CHEST)
	body.look_at_point(_point(Vector2(60.0, 0.0)))
	await _look_for(walker, delta, 1.0)
	var chest := await _yaw_from_rest(walker, AvatarClips.UPPER_CHEST) - straight
	_check("o tronco vai em parte (%.0f de 60°), e o quadril fica (%.0f°)" % [chest, rad_to_deg(body.get_hips_turn())],
			chest > 25.0 and chest < 40.0 and absf(body.get_hips_turn()) < 0.01)
	# Longe demais: para no limite. Com o ponto tremendo nas costas, não troca de lado.
	for goal: Vector2 in [Vector2(130.0, 0.0), Vector2(-120.0, 0.0), Vector2(0.0, 80.0), Vector2(0.0, -80.0)]:
		body.look_at_point(_point(goal))
		var most := await _look_for(walker, delta, 1.0)
		var limit := Vector2(clampf(goal.x, -75.0, 75.0), clampf(goal.y, -50.0, 45.0))
		_check("ponto a %s graus: para em %s, sem passar (até %s)" % [goal, _aim(walker), most.snappedf(1.0)],
				_aim(walker).distance_to(limit) < HEAD_LOOSE and most.x < 75.0 + HEAD_LOOSE and most.y < 50.0 + HEAD_LOOSE)
	body.look_at_point(_point(Vector2(150.0, 0.0)))
	await _look_for(walker, delta, 0.8)
	var side := 90.0
	for i in rate:
		body.look_at_point(_point(Vector2(180.0 + 8.0 * sin(i * 1.7), 0.0)))
		await _look_for(walker, delta, delta)
		side = minf(side, _aim(walker).x)
	_check("com o ponto tremendo nas costas, a cabeça não troca de lado (%.0f°)" % side, side > 75.0 - HEAD_LOOSE * 2.0)
	# A velocidade: de um limite ao outro.
	var before := _aim(walker).x
	var fastest := 0.0
	var took := 0.0
	body.look_at_point(_point(Vector2(-75.0, 0.0)))
	for i in rate:
		await _look_for(walker, delta, delta)
		var now := _aim(walker).x
		fastest = maxf(fastest, absf(now - before) / delta)
		before = now
		if now > -60.0:
			took = (i + 1) * delta
	_check("de um limite ao outro, até %.0f°/s, em %.2f s" % [fastest, took],
			fastest < rad_to_deg(AvatarLook.SPEED_MAX) * 1.1 and took > 0.2 and took < 0.42)
	body.look_ahead()
	await _look_for(walker, delta, 0.8)
	_check("look_ahead(): de volta para a frente (%s)" % _aim(walker), _aim(walker).length() < HEAD_LOOSE)
	body.queue_free()


func _check_others() -> void:
	print("== O corpo que nunca anda, a visita e a cama ==")
	var still := AvatarBody.new()
	root.add_child(still)
	still.play_idle()
	for i in 5:
		await process_frame
	_check("o corpo parado que ninguém manda olhar não paga nada", not still.is_processing()
			and still.get_skeleton().get_node_or_null("Look") == null)
	var watch := Passo.Walker.new(root, "régua")
	watch.skeleton.skeleton_updated.disconnect(watch._measure)
	watch.skeleton = still.get_skeleton()
	watch.skeleton.skeleton_updated.connect(watch._measure)
	# O primeiro olhar já vai aos poucos: nada de virar tudo num quadro só.
	await process_frame
	await process_frame
	var idle := _aim(watch)
	var last := idle
	var snap := 0.0
	still.look_at_point(_point(Vector2(50.0, -20.0)))
	for i in 48:
		await process_frame
		snap = maxf(snap, _aim(watch).distance_to(last))
		last = _aim(watch)
	_check("o primeiro olhar não dá um estalo (até %.1f° num quadro)" % snap, snap > 2.0 and snap < rad_to_deg(AvatarLook.SPEED_MAX) / 60.0 + 1.5)
	_check("mandado, ele olha (%s)" % _aim(watch), _aim(watch).distance_to(Vector2(50.0, -20.0)) < HEAD_LOOSE)
	still.look_ahead()
	await _seconds(2.0)
	_check("e volta para a pose dele (%s, era %s)" % [_aim(watch), idle], _aim(watch).distance_to(idle) < 3.0)
	_check("de volta, ele para de fazer a conta", not still.is_processing()
			and not (still.get_skeleton().get_node("Look") as SkeletonModifier3D).active)
	still.rotation.y = 2.0
	still.look_at_point(still.global_position + still.global_basis * _point(Vector2(-40.0, 0.0)))
	await _seconds(0.8)
	_check("virado para outro lado e mandado de novo, ele olha (%s)" % _aim(watch), _aim(watch).distance_to(Vector2(-40.0, 0.0)) < HEAD_LOOSE)
	still.queue_free()
	watch.body.queue_free()
	# Na cama a pose é toda dela: olhar para o lado não muda osso nenhum.
	var bed := Passo.Walker.new(root, "cama")
	bed.body.set_rest(2.0)
	await _look_for(bed, 1.0 / 60.0, 0.3)
	var lying := bed.head
	bed.body.look_at_point(_point(Vector2(60.0, 30.0)))
	await _look_for(bed, 1.0 / 60.0, 0.5)
	_check("deitado, a cabeça não vira", lying.basis.is_equal_approx(bed.head.basis) and not bed.body.get_walk_head().is_finite())
	bed.body.queue_free()


# --- O jogador ----------------------------------------------------------------------------------

func _check_player_look() -> void:
	print("== O corpo do jogador olha para a mira ==")
	var full: AvatarBody = player.get_avatar().get_full_body()
	var first: AvatarBody = player.get_avatar().get_first_person_body()
	var ruler := Passo.Walker.new(root, "régua")
	ruler.skeleton.skeleton_updated.disconnect(ruler._measure)
	ruler.skeleton = full.get_skeleton()
	ruler.skeleton.skeleton_updated.connect(ruler._measure)
	for view: String in ["first", "third"]:
		app.set_view(view)
		await _place()
		await _seconds(0.6)
		for pitch: float in [-35.0, 30.0]:
			player.get_node("Head").rotation.x = deg_to_rad(pitch)
			await _seconds(0.5)
			_check("visão %s, olhando a %.0f°: a cabeça vai junto (%s)" % [view, pitch, _aim(ruler)],
					_aim(ruler).distance_to(Vector2(0.0, pitch)) < HEAD_LOOSE)
		player.get_node("Head").rotation.x = 0.0
		player.rotation.y = deg_to_rad(45.0)
		await _seconds(0.5)
		# O osso, no mundo: o corpo é filho do jogador, e olha para onde ele olha.
		_check("visão %s, virando 45° parado: a cabeça já olhou (%.0f°), e o quadril ficou (%.0f°)" % [view, _aim(ruler).x,
				rad_to_deg(full.get_hips_turn())], absf(_aim(ruler).x) < HEAD_LOOSE and absf(rad_to_deg(full.get_hips_turn()) + 45.0) < 1.0)
	app.set_view("first")
	await _seconds(0.6)
	# Olhando para baixo, o peito do corpo sem cabeça não vem para a frente da câmera.
	await _place()
	var chest := [Vector3.ZERO]
	var read := func() -> void:
		var skeleton := first.get_skeleton()
		chest[0] = first.to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(AvatarClips.NECK)).origin)
	first.get_skeleton().skeleton_updated.connect(read)
	await _seconds(0.5)
	var up: Vector3 = chest[0]
	player.get_node("Head").rotation.x = deg_to_rad(-80.0)
	await _seconds(0.5)
	_check("olhando para baixo, o pescoço do corpo da 1ª pessoa fica no lugar (%.1f cm)" % ((chest[0] - up).length() * 100.0),
			(chest[0] - up).length() < 0.015)
	first.get_skeleton().skeleton_updated.disconnect(read)
	ruler.skeleton.skeleton_updated.disconnect(ruler._measure)
	ruler.body.queue_free()


# --- A câmera -----------------------------------------------------------------------------------

func _check_camera() -> void:
	print("== A câmera segue a cabeça ==")
	var full: AvatarBody = player.get_avatar().get_full_body()
	for case: Array in [["em casa", true, ["move_forward"]], ["na rua", false, ["move_forward"]],
			["correndo", false, ["move_forward", "sprint"]], ["de lado", false, ["move_right"]]]:
		player.set_indoors(case[1])
		await _place()
		await _seconds(1.0)
		for action: String in case[2]:
			Input.action_press(action)
		await _seconds(1.5)
		var low := Vector3.INF
		var high := -Vector3.INF
		var spots: Dictionary[float, Rect2] = {}
		var together := 0.0
		var heads := 0.0
		var middle := full.get_walk_head().y
		for i in 90:
			await process_frame
			var offset: Vector3 = feel.get_offset()
			low = low.min(offset)
			high = high.max(offset)
			for far: float in SIGNS:
				var spot := _on_screen(far)
				spots[far] = spots[far].expand(spot) if far in spots else Rect2(spot, Vector2.ZERO)
			# Sobe quando a cabeça sobe? (a mesma pose: a do quadro anterior)
			middle = lerpf(middle, feel._head.y, 0.03)
			together += offset.y * (feel._head.y - middle)
			heads += absf(offset.y * (feel._head.y - middle))
		_check("%s: balança %s cm, dentro do teto" % [case[0], ((high - low) * 100.0).snappedf(0.1)],
				(high - low).y > 0.008 and _inside(low) and _inside(high))
		_check("%s: junto com a cabeça (%.2f)" % [case[0], together / heads], together / heads > 0.5)  # ela chega um pouco depois (SWAY_SMOOTH)
		var told: Array[String] = []
		var firm := true
		for far: float in SIGNS:
			var moves := maxf(spots[far].size.x, spots[far].size.y)
			told.append("%.0f m: %.1f" % [far, moves])
			firm = firm and moves < SIGNS[far]
		_check("%s: o letreiro anda na tela, em pixels, a %s" % [case[0], ", ".join(told)], firm and feel.GAZE_DISTANCE in SIGNS)
		app.set_camera_motion(false)
		var moved := 0.0
		for i in 40:
			await process_frame
			moved = maxf(moved, _from_rest())
		_check("%s, com a opção desligada: a câmera não sai do repouso" % case[0], moved == 0.0 and feel.get_offset() == Vector3.ZERO)
		app.set_camera_motion(true)
		for action: String in case[2]:
			Input.action_release(action)
		await _seconds(0.5)
	player.set_indoors(false)
	await _place()
	await _seconds(1.5)
	# Parado: virar e olhar para baixo mexem a cabeça do corpo, e não a câmera.
	var still := 0.0
	var turning := 0.0
	for i in 60:
		await process_frame
		still = maxf(still, feel.get_offset().length())
	for i in 60:
		player.rotation.y += 0.05
		player.get_node("Head").rotation.x = -0.02 * i
		await process_frame
		turning = maxf(turning, feel.get_offset().length())
	_check("parado: a respiração mexe a câmera até %.1f mm; virando e olhando para baixo, %.1f mm" % [still * 1000.0, turning * 1000.0],
			still < 0.009 and turning < 0.012)


## De um quadro para o outro, a câmera anda o que a velocidade manda e mais um pouco de
## balanço: nenhum salto, em nenhuma taxa.
func _check_smooth() -> void:
	print("== A câmera, quadro a quadro ==")
	for case: Array in [[60, false], [144, false], [240, false], [60, true], [240, true]]:
		var rate: int = case[0]
		await _set_rate(rate)
		await _place()
		Input.action_press("move_forward")
		if case[1]:
			Input.action_press("sprint")
		await _seconds(1.0)
		var fastest := 0.0
		var off := 0.0
		var frames := 0
		var offset: Vector3 = feel.get_offset()
		var spot := camera.global_position
		await after.ticked
		offset = feel.get_offset()
		spot = camera.global_position
		var run := 0.0
		while run < 1.5:
			await after.ticked
			var delta := root.get_process_delta_time()
			run += delta
			var now: Vector3 = feel.get_offset()
			fastest = maxf(fastest, (now - offset).length() / root.get_process_delta_time())
			off = maxf(off, absf((camera.global_position - spot).y - (now - offset).y))
			offset = now
			spot = camera.global_position
			frames += 1
		Input.action_release("move_forward")
		Input.action_release("sprint")
		_check("a %d quadros, %s: o balanço anda até %.2f m/s (%d quadros), e nada mais a mexe na altura (%.2f mm)" % [rate,
				"correndo" if case[1] else "andando", fastest, frames, off * 1000.0], absi(frames - roundi(rate * 1.5)) <= 1 and fastest < (RUN_SPEED if case[1] else 0.3) and off < 0.0005)
		await _seconds(0.4)
	await _set_rate(60)


## Arrancar, frear e dar meia-volta afundam, inclinam e giram o quadril: a câmera só segue o
## balanço do passo. Em várias fases do passo, que é onde o quadril dava trancos.
func _check_changes() -> void:
	print("== Arrancar, frear e dar meia-volta ==")
	for case: Array in [["arrancar andando", [["move_forward"], ["move_right"], ["move_back"]]],
			["arrancar correndo", [["move_forward", "sprint"], ["move_left", "sprint"]]],
			["parar de andar", [["move_forward"]]], ["parar de correr", [["move_forward", "sprint"]]],
			["meia-volta parado", [[]]], ["meia-volta andando", [["move_forward"]]]]:
		var fastest := 0.0
		var low := Vector3.INF
		var high := -Vector3.INF
		var keys: Array = case[1]
		var starting: bool = keys.size() > 1
		for i in 4:
			await _place()
			await _seconds(0.3)
			var pressed: Array = keys[i % keys.size()]
			if not starting:
				for action: String in pressed:
					Input.action_press(action)
				await _seconds(0.7 + 0.07 * i)
			await after.ticked
			var before: Vector3 = feel.get_offset()
			var turned := 0.0
			for action: String in pressed:
				if starting:
					Input.action_press(action)
				elif str(case[0]).begins_with("parar"):
					Input.action_release(action)
			var time := 0.0
			while time < 0.6:
				if str(case[0]).begins_with("meia-volta") and turned < PI:
					var step := minf(PI - turned, root.get_process_delta_time() * PI / 0.25)
					player.rotation.y += step
					turned += step
				await after.ticked
				time += root.get_process_delta_time()
				fastest = maxf(fastest, feel.get_offset().distance_to(before) / root.get_process_delta_time())
				before = feel.get_offset()
				low = low.min(before)
				high = high.max(before)
			for action: String in pressed:
				Input.action_release(action)
		_check("%s: a câmera anda até %.2f m/s, entre %s e %s cm" % [case[0], fastest, (low * 100.0).snappedf(0.1), (high * 100.0).snappedf(0.1)],
				fastest < RUN_SPEED and _inside(low) and _inside(high))


func _check_stairs() -> void:
	print("== A escada, na velocidade da rua ==")
	var full: AvatarBody = player.get_avatar().get_full_body()
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(STAIR.x, STAIR.y + 0.02, 5.0)))
	await _seconds(0.5)
	Input.action_press("move_forward")
	var lowest := 0.0
	var sunk := 0.0
	var start := full.get_walk_head().y
	var head := 0.0
	var fastest := 0.0
	await after.ticked
	var before: Vector3 = feel.get_offset()
	for i in 1500:
		await after.ticked
		fastest = maxf(fastest, feel.get_offset().distance_to(before) / root.get_process_delta_time())
		before = feel.get_offset()
		lowest = minf(lowest, before.y)
		sunk = minf(sunk, full._legs._drop)
		head = minf(head, full.get_walk_head().y - start)
		if player.global_position.z < -3.0:
			break
	Input.action_release("move_forward")
	_check("o quadril desce até %.0f cm para o pé alcançar o degrau; o passo que a câmera lê, %.1f, e ela, %.1f, sem salto (%.2f m/s)" % [
			-sunk * 100.0, -head * 100.0, -lowest * 100.0, fastest], player.global_position.y < 0.1 and sunk < -0.08 and head > -0.06 and lowest >= -SWAY_MAX.y and fastest < RUN_SPEED)
	await _seconds(0.4)


# --- Quem manda na câmera -------------------------------------------------------------------------

## Uma conferência por porta de entrada. Sempre chegando de uma corrida: a cabeça ainda se
## mexe, e quem lesse a cabeça mexeria a câmera.
func _check_states() -> void:
	print("== Quando a câmera é de outro ==")
	for who: String in ["a tela", "a luneta"]:
		var screen := FakeScreen.new()
		root.add_child(screen)
		await _run_up()
		screen.global_transform = Transform3D(Basis.IDENTITY, player.global_position + Vector3(0.3, 1.5, -1.0 if who == "a tela" else -40.0))
		player.focus_on(screen)
		await create_timer(0.6).timeout
		_stop()
		var moved := 0.0
		for i in 40:
			await process_frame
			moved = maxf(moved, camera.global_position.distance_to(screen.global_position))
		_check("no foco (%s), a câmera fica na pose dela (%.4f m)" % [who, moved], player.is_focused() and moved < 0.0001
				and feel.get_offset() == Vector3.ZERO)
		player.leave_focus(true)
		screen.queue_free()
		await _seconds(0.3)

	await _run_up()
	await _check_handover("na viagem", func() -> void:
		player.travel_to(Transform3D(Basis.IDENTITY, Vector3(5.0, 0.02, 5.0)), "", 0.6, 0.6))
	_check("(ainda viajando)", player.is_traveling())
	_stop()
	while player.is_traveling():
		await process_frame
	await _seconds(0.3)

	await _run_up()
	await _check_handover("na abertura", player.start_intro)
	player.finish_intro()
	_stop()
	await _seconds(0.3)

	var bed := FakeBed.new()
	root.add_child(bed)
	bed.global_position = Vector3(2.0, 0.7, 2.0)
	await _run_up()
	await _check_handover("indo para a cama", func() -> void:
		_check("(a cama aceita o jogador)", player.start_rest(bed))
		_stop())
	player.lie_on_pillow(Transform3D(Basis.IDENTITY, Vector3(1.0, 0.02, 2.0)))
	var worst := 0.0
	for i in 30:
		await after.ticked
		worst = maxf(worst, camera.global_position.distance_to(bed.global_position))
	_check("e no travesseiro, nele (%.4f m)" % worst, worst < 0.0001)
	player.end_rest(Vector3(1.0, 0.02, 2.0))
	bed.queue_free()
	await _seconds(0.3)

	app.set_view("third")
	await _seconds(0.6)
	await _run_up()
	worst = 0.0
	for i in 60:
		await process_frame
		worst = maxf(worst, feel.get_offset().length())
	_stop()
	_check("na terceira pessoa, correndo, nada balança (%.4f m)" % worst, worst == 0.0)
	app.set_view("first")
	await _seconds(0.6)


## No meio de uma corrida, a câmera passa a ser de outro: o balanço se desfaz sem salto, já
## no primeiro quadro, e 0,3 s depois ela está no repouso.
func _check_handover(label: String, take: Callable) -> void:
	# Num quadro em que ela está bem fora do repouso: é onde o salto apareceria.
	for i in 60:
		await after.ticked
		if feel.get_offset().length() > 0.02:
			break
	var before: Vector3 = feel.get_offset()
	var was := before.length()
	take.call()
	var fastest := 0.0
	for i in 18:
		await after.ticked
		var now: Vector3 = camera.position - player._view_rest().origin
		fastest = maxf(fastest, now.distance_to(before) / root.get_process_delta_time())
		before = now
	var worst := await _worst_from_rest(12)
	_check("%s, os %.1f cm do balanço se desfazem sem salto (%.2f m/s), até o repouso (%.2f mm)" % [label, was * 100.0, fastest, worst * 1000.0],
			fastest < RUN_SPEED and worst < 0.0002)


func _check_places() -> void:
	print("== Um lugar novo ==")
	await _run_up()
	await after.ticked
	var before: Vector3 = feel.get_offset()
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(-20.0, 0.02, 10.0)))
	var jump := 0.0
	for i in 60:
		await after.ticked
		jump = maxf(jump, feel.get_offset().distance_to(before) / root.get_process_delta_time())
		before = feel.get_offset()
	_check("o teleporte no meio da corrida: a câmera recomeça sem tranco (até %.2f m/s)" % jump, jump < RUN_SPEED)
	jump = 0.0
	before = feel.get_offset()
	for i in 60:
		if i % 10 == 0:
			player.shift_by(Transform3D(Basis(Vector3.UP, 1.3), Vector3(9.0, 0.0, -4.0)))
		await after.ticked
		jump = maxf(jump, feel.get_offset().distance_to(before) / root.get_process_delta_time())
		before = feel.get_offset()
	_check("a casa muda de lugar com ele correndo: idem (até %.2f m/s)" % jump, jump < RUN_SPEED)
	# A cabine do elevador: o teleport_to, com o olhar e a velocidade devolvidos.
	var cabs: Array[Node3D] = [Node3D.new(), Node3D.new()]
	for cab in cabs:
		root.add_child(cab)
	cabs[1].transform = Transform3D(Basis(Vector3.UP, 2.0), Vector3(30.0, 0.0, -30.0))
	jump = 0.0
	before = feel.get_offset()
	for i in 60:
		if i % 20 == 0:
			Elevator.carry(player, cabs[i / 20 % 2], cabs[(i / 20 + 1) % 2])
		await after.ticked
		jump = maxf(jump, feel.get_offset().distance_to(before) / root.get_process_delta_time())
		before = feel.get_offset()
	_stop()
	_check("o elevador, com ele correndo na cabine: idem (até %.2f m/s)" % jump, jump < RUN_SPEED)
	await _seconds(0.4)
	# A cabeça do corpo: torta 45° e olhando para cima, a sala vai para longe e gira.
	var full: AvatarBody = player.get_avatar().get_full_body()
	var ruler := Passo.Walker.new(root, "régua")
	ruler.skeleton.skeleton_updated.disconnect(ruler._measure)
	ruler.skeleton = full.get_skeleton()
	ruler.skeleton.skeleton_updated.connect(ruler._measure)
	for who: String in ["a casa que muda de lugar", "o elevador"]:
		await _place()
		await _seconds(0.5)
		player.rotation.y = deg_to_rad(45.0)
		player.get_node("Head").rotation.x = deg_to_rad(25.0)
		await _seconds(0.6)
		var aimed := _aim(ruler)
		var worst := 0.0
		for i in 30:
			if i == 5:
				if who == "o elevador":
					Elevator.carry(player, cabs[0], cabs[1])
				else:
					player.shift_by(cabs[1].transform)
			await process_frame
			worst = maxf(worst, _aim(ruler).distance_to(aimed))
		_check("%s: em relação à sala, a cabeça olha para o mesmo lado (%s, muda até %.1f°)" % [who, aimed, worst],
				worst < 3.0 and aimed.distance_to(Vector2(0.0, 25.0)) < HEAD_LOOSE)
	ruler.skeleton.skeleton_updated.disconnect(ruler._measure)
	ruler.body.queue_free()
	for cab in cabs:
		cab.queue_free()


# --- O braço na primeira pessoa --------------------------------------------------------------------

## O ponto mais alto do antebraço e da mão na tela (0 = em cima, 1 = embaixo).
func _check_arms() -> void:
	print("== O braço na tela, na primeira pessoa ==")
	var first: AvatarBody = player.get_avatar().get_first_person_body()
	var skeleton := first.get_skeleton()
	var top := [9.0]
	var read := func() -> void:
		for side: String in ["Left", "Right"]:
			var elbow: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(side + "LowerArm")).origin
			var hand: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(side + "Hand")).origin
			var tip := hand + (hand - elbow).normalized() * 0.17  # a ponta dos dedos
			for i in 9:
				var seen: Vector3 = camera.global_transform.affine_inverse() * elbow.lerp(tip, i / 8.0)
				if seen.z > -camera.near:
					continue
				var half := tan(deg_to_rad(camera.fov / 2.0))
				var spot := Vector2(seen.x / -seen.z / half * 9.0 / 16.0, -seen.y / -seen.z / half)
				if absf(spot.x) < 1.0 and absf(spot.y) < 1.0:
					top[0] = minf(top[0], 0.5 + spot.y / 2.0)
	skeleton.skeleton_updated.connect(read)
	for case: Array in [["andando", ["move_forward"]], ["correndo", ["move_forward", "sprint"]],
			["para a direita", ["move_right"]], ["para a esquerda", ["move_left"]]]:
		for pitch: float in [0.0, -30.0, -55.0]:
			await _place()
			player.get_node("Head").rotation.x = deg_to_rad(pitch)
			for action: String in case[1]:
				Input.action_press(action)
			await _seconds(0.8)
			top[0] = 9.0
			await _seconds(1.2)
			for action: String in case[1]:
				Input.action_release(action)
			var limit: float = {0.0: 1.0, -30.0: 0.85, -55.0: 0.64}[pitch]
			_check("%s, olhando a %.0f°: a mão sobe até %s" % [case[0], pitch,
					"%.0f%% da tela" % (top[0] * 100.0) if top[0] < 2.0 else "ficar fora da tela"], top[0] > limit)
			if pitch == -55.0:
				_check("  mas o corpo continua à vista", top[0] < 1.0)
	skeleton.skeleton_updated.disconnect(read)
	# Numa meia-volta de 0,25 s, o peito do corpo sem cabeça não fica mais longe do olhar que o quadril.
	var late := [0.0, 0.0]
	var chest := func() -> void:
		var line: Vector3 = (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(AvatarClips.LEFT_UPPER_ARM)).origin
				- skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(AvatarClips.RIGHT_UPPER_ARM)).origin)
		line.y = 0.0
		late[0] = maxf(late[0], rad_to_deg(line.angle_to(-player.global_basis.x)))
		late[1] = maxf(late[1], absf(rad_to_deg(first.get_hips_turn())))
	for way: float in [1.0, -1.0]:
		await _run_up()
		player.get_node("Head").rotation.x = deg_to_rad(-55.0)
		skeleton.skeleton_updated.connect(chest)
		for i in 30:
			player.rotation.y += PI / 15.0 * way if i < 15 else 0.0
			await process_frame
		skeleton.skeleton_updated.disconnect(chest)
		_stop()
	_check("na meia-volta, os ombros ficam até %.0f° para trás do olhar, e o quadril, %.0f°" % late, late[1] > 40.0 and late[0] < late[1])


# --- Ajudas --------------------------------------------------------------------------------------------

## Um ponto a 6 m da cabeça da régua, a tantos graus para o lado (+ = a esquerda do corpo)
## e para cima.
func _point(goal: Vector2) -> Vector3:
	var way := Vector3.BACK.rotated(Vector3.RIGHT, -deg_to_rad(goal.y)).rotated(Vector3.UP, deg_to_rad(goal.x))
	return Vector3(0.0, 1.5, 0.0) + way * 6.0


## Anda o corpo da régua por "seconds"; devolve o mais longe (graus) que a cabeça foi.
func _look_for(walker: Passo.Walker, delta: float, seconds: float) -> Vector2:
	var most := Vector2.ZERO
	for i in maxi(roundi(seconds / delta), 1):
		walker.step(delta)
		await process_frame
		most = most.max(_aim(walker).abs())
	return most


## Para onde a cabeça aponta (graus): o lado, a partir da frente do corpo dono, e a altura.
func _aim(walker: Passo.Walker) -> Vector2:
	var way := _bone_front(walker, AvatarClips.HEAD, walker.head)
	return Vector2(rad_to_deg(atan2(way.x, way.z)), rad_to_deg(asin(clampf(way.y, -1.0, 1.0)))).snappedf(0.1)


func _yaw_from_rest(walker: Passo.Walker, bone: StringName) -> float:
	var pose := [walker.head]
	var read := func() -> void: pose[0] = walker.bone(bone)
	walker.skeleton.skeleton_updated.connect(read)
	walker.step(1.0 / 60.0)
	await process_frame
	walker.skeleton.skeleton_updated.disconnect(read)
	var way := _bone_front(walker, bone, pose[0])
	return rad_to_deg(atan2(way.x, way.z))


## A frente de um osso no espaço do corpo: no descanso (a pose em T), ela é o +Z.
func _bone_front(walker: Passo.Walker, bone: StringName, pose: Transform3D) -> Vector3:
	var skeleton := walker.skeleton
	var body: Node = skeleton
	while not body is AvatarBody:
		body = body.get_parent()
	var owner_basis := (body as AvatarBody).global_basis.orthonormalized()
	var rest := (skeleton.global_basis * skeleton.get_bone_global_rest(skeleton.find_bone(bone)).basis).orthonormalized()
	return owner_basis.inverse() * (pose.basis.orthonormalized() * rest.inverse()) * owner_basis.z


## Onde (pixels, a partir do meio, numa tela de 1080 linhas) está o ponto que fica no meio
## da mira, a tantos metros, quando a câmera está no repouso.
func _on_screen(far: float) -> Vector2:
	var rest: Transform3D = player.get_node("Head").global_transform * player._view_rest()
	var seen := camera.global_transform.affine_inverse() * (rest * Vector3(0.0, 0.0, -far))
	return Vector2(seen.x, seen.y) / -seen.z * 540.0 / tan(deg_to_rad(feel.get_base_fov() / 2.0))


## Quanto (m) a câmera está fora do repouso.
func _from_rest() -> float:
	return camera.position.distance_to(player._view_rest().origin) + camera.basis.z.distance_to(player._view_rest().basis.z)


func _worst_from_rest(frames: int) -> float:
	var worst := 0.0
	for i in frames:
		await process_frame
		worst = maxf(worst, _from_rest())
	return worst


func _inside(offset: Vector3) -> bool:
	return absf(offset.x) <= SWAY_MAX.x and absf(offset.y) <= SWAY_MAX.y and absf(offset.z) <= SWAY_MAX.z


## Um chão liso e, ao lado, a escada da cabana: a varanda, a rampa invisível em que o
## jogador anda e os dois degraus, só dos pés.
func _build_floor() -> void:
	var ground := StaticBody3D.new()
	root.add_child(ground)
	_box(ground, Vector3(0.0, -0.5, 0.0), Vector3(400.0, 1.0, 400.0))
	_box(ground, Vector3(STAIR.x, STAIR.y / 2.0, 5.0), Vector3(4.0, STAIR.y, 10.0))
	var ramp := StaticBody3D.new()
	AvatarFeet.hide_from_feet(ramp)
	root.add_child(ramp)
	var hull := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for x: float in [STAIR.x - 2.0, STAIR.x + 2.0]:
		points.append_array([Vector3(x, 0.0, 0.0), Vector3(x, STAIR.y, 0.0), Vector3(x, 0.0, -1.0)])
	hull.points = points
	var slope := CollisionShape3D.new()
	slope.shape = hull
	ramp.add_child(slope)
	var steps := AvatarFeet.make_surface()
	root.add_child(steps)
	for i: int in [1, 2]:
		var height := STAIR.y - 0.17 * i
		_box(steps, Vector3(STAIR.x, height / 2.0, -0.28 * i + 0.14), Vector3(4.0, height, 0.28))


func _box(body: StaticBody3D, middle: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	shape.position = middle
	body.add_child(shape)


func _place() -> void:
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, 0.0)))
	for i in 5:
		await physics_frame


## Correndo, no meio do passo.
func _run_up() -> void:
	await _place()
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _seconds(0.8)


func _stop() -> void:
	Input.action_release("move_forward")
	Input.action_release("sprint")


func _seconds(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await physics_frame


## Quantos quadros por segundo de jogo. Com --fixed-fps 60, o time_scale faz cada quadro
## valer 1/rate s; a física continua a 60 por segundo de jogo. Confere que pegou.
func _set_rate(rate: int) -> void:
	Engine.time_scale = 60.0 / rate
	Engine.physics_ticks_per_second = roundi(3600.0 / rate)
	# A Godot leva alguns quadros para assentar na taxa nova.
	var delta := 0.0
	for i in 60:
		await process_frame
		delta = root.get_process_delta_time()
		if is_equal_approx(delta, 1.0 / rate):
			break
	if not is_equal_approx(delta, 1.0 / rate):
		_check("a taxa é mesmo de %d quadros (o quadro dura %.2f ms; rodou com --fixed-fps 60?)" % [rate, delta * 1000.0], false)


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
