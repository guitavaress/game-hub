extends SceneTree
## Teste da mão na porta e no elevador (Fase 24.10), na casa de verdade (sem a cidade) e
## num elevador solto. A mão se lê no osso, depois dos modificadores (o skeleton_updated):
##   - na porta de casa, andando, por dentro e por fora, nas duas vistas e a 30, 60 e 144
##     quadros: a palma chega a 3 cm do puxador, a folha começa no toque ou no prazo, corre
##     com a mão, e acaba aberta; quem passa não perde tempo nenhum, e os olhos dele nunca
##     entram na folha; a mão mais perto é a que vai;
##   - a câmera faz o mesmo caminho com e sem a mão; os pés não perdem a trava;
##   - correndo, de costas, parado longe, com a mão ocupada, no foco ou na cama, a mão não vai,
##     e a porta abre como sempre abriu; trancada, nem a mão nem a folha;
##   - no meio do gesto, a mão solta por qualquer porta de entrada: correr, a porta trancar,
##     a casa mudar de lugar, o teleporte, a viagem, o foco e a cama;
##   - no elevador, o dedo aperta o botão de quem entra, e os tempos não mudam;
##   - o puxador: a pega a 1,25 m, dos dois lados, sem cobrir a placa da porta.
##
## RODA EM TEMPO ACELERADO, com --fixed-fps 60 (o run_tests.sh põe), e cada parte escolhe a
## taxa que mede (_set_rate). À mão, uma parte só:
## bash tools/godot_da_bateria.sh --headless --fixed-fps 60 --path . -s res://tests/check_maos.gd -- porta

const CONFIG := "user://config.cfg"
const RATES: Array[int] = [30, 60, 144]
## A distância (m) entre a mão e o ponto que conta como toque, com um fio de folga.
const TOUCH := 0.0301


## O contrato de uma tela 3D (Player.focus_on).
class FakeScreen:
	extends Node3D

	func get_camera_pose(_fov: float, _aspect: float) -> Transform3D:
		return global_transform

	func set_focused(_on: bool, _player: Node = null) -> void:
		pass


## O contrato da cama (Player.start_rest).
class FakeBed:
	extends Node3D

	func get_pillow_eye() -> Vector3:
		return global_position

	func cancel_now() -> void:
		pass


## Avisa depois do quadro do jogador e dos corpos: tudo como vai para a tela.
class After:
	extends Node
	signal ticked

	func _process(_delta: float) -> void:
		ticked.emit()


## O que se viu numa passagem.
class Passage:
	## A menor distância (m) da mão ao ponto; a maior depois de tocar, até soltar.
	var nearest: float = INF
	var lost: float = 0.0
	var touched: bool = false
	var hand: StringName = &""
	## Os momentos (s): a mão pedida, a folha saindo, a mão solta, o jogador na linha da folha.
	var asked: float = -1.0
	var opened: float = -1.0
	var full: float = -1.0
	var let_go: float = -1.0
	var crossed: float = -1.0
	var open_at_release: float = 0.0
	## A folga (m) entre os olhos e a borda da folha, na linha dela.
	var clear: float = INF
	## O menor braço (m) da câmera de trás.
	var arm: float = INF
	var releases: int = 0
	## Quanto o cotovelo fica acima do ombro (m; negativo = abaixo).
	var elbow: float = -INF


var failures := 0
## Sem os tipos do hub: este script compila antes dos autoloads que eles usam.
var app: Node
var player: CharacterBody3D
var camera: Camera3D
var home: Node3D
var after: After
var time := 0.0
var _hand_now := Vector3.INF
## O ponto que a mão procura, e a distância (m) até ele na pose pronta (e não no quadro
## seguinte, quando a folha já andou).
var _watched: Node3D
var _gap_now := INF
var _elbow_now := 0.0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	app = root.get_node("AppConfig")
	var backup := FileAccess.get_file_as_string(CONFIG)
	app.set_view("first")
	_build_world()
	await _seconds(0.5)
	var parts := OS.get_cmdline_user_args()
	for part: Array in [["puxador", _check_handle], ["porta", _check_door], ["camera", _check_camera], ["recusas", _check_refusals],
			["solta", _check_releases], ["elevador", _check_elevator]]:
		if parts.is_empty() or part[0] in parts:
			await (part[1] as Callable).call()
	Engine.time_scale = 1.0
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


# --- O puxador ------------------------------------------------------------------------------

func _check_handle() -> void:
	print("== O puxador ==")
	var leaf: Node3D = home.get_node("DoorLeaf")
	var status: Label3D = leaf.get_node("DoorStatus")
	for inside: bool in [true, false]:
		var grip: Node3D = home.get_handle_grip(inside)
		var bar: MeshInstance3D = grip.get_parent()
		var spot := home.to_local(grip.global_position)
		var size := (bar.mesh as BoxMesh).size
		_check("a pega fica a %.2f m do chão, do lado %s, numa barra de %.1f m" % [spot.y, "de dentro" if inside else "de fora", size.y],
				is_equal_approx(spot.y, 1.25) and size.y >= 0.8 and (spot.z < leaf.position.z) == inside)
		var into := home.global_basis.inverse() * -grip.global_basis.z
		_check("o ponto olha para a folha", into.dot(Vector3(0.0, 0.0, 1.0 if inside else -1.0)) > 0.999)
		_check("a barra não cobre a placa da porta (%.3f m do meio, e ela vai até %.3f)" % [absf(bar.position.x) - size.x / 2.0, home.DOOR_STATUS_WIDTH / 2.0],
				absf(bar.position.x - status.position.x) - size.x / 2.0 > home.DOOR_STATUS_WIDTH / 2.0)
		_check("aberta, ela cabe dentro da parede", absf(bar.position.z) + size.z / 2.0 < home.WALL_THICKNESS / 2.0)


# --- A porta --------------------------------------------------------------------------------

func _check_door() -> void:
	print("== A porta de casa, andando ==")
	for case: Array in [[true, "first"], [false, "first"], [true, "third"], [false, "third"]]:
		app.set_view(case[1])
		player._view = case[1]
		await _seconds(0.6)
		for rate in RATES:
			await _set_rate(rate)
			for shift: float in ([0.0, -0.1, 0.1] if rate == 60 else [0.0]):
				await _check_passage(case[0], shift, "%s, %sª pessoa, a %d quadros%s" % ["por dentro" if case[0] else "por fora",
						"1" if case[1] == "first" else "3", rate, "" if shift == 0.0 else ", %.0f cm de lado" % (shift * 100.0)])
			# Por fora, o jogador anda mais rápido: também já no passo, e não arrancando de perto.
			if not case[0]:
				await _check_passage(false, 0.0, "por fora, vindo de longe, %sª pessoa, a %d quadros" % ["1" if case[1] == "first" else "3", rate], 4.5)
				# E como no patamar da torre: sai do elevador e arranca a 1,35 m da folha.
				await _check_passage(false, 0.0, "por fora, do patamar, %sª pessoa, a %d quadros" % ["1" if case[1] == "first" else "3", rate], 1.35, true)
	app.set_view("first")
	player._view = "first"
	await _set_rate(60)
	await _seconds(0.6)


## "rushed" = não há tempo para a mão chegar: ela vai, mas a folha não a espera.
func _check_passage(inside: bool, shift: float, label: String, away: float = 2.45, rushed: bool = false) -> void:
	var free := await _pass(inside, shift, true, "", away)
	var seen := await _pass(inside, shift, false, "", away)
	print("   %s: palma a %.1f cm, pedida em %.2f, folha em %.2f, aberta em %.2f, solta em %.2f (%.0f%%), passou em %.2f (livre %.2f), folga %.2f m, perdeu %.1f cm, cotovelo %.2f, travas %d/%d" % [
			label, seen.nearest * 100.0, seen.asked, seen.opened, seen.full, seen.let_go, seen.open_at_release * 100.0, seen.crossed, free.crossed,
			seen.clear, seen.lost * 100.0, seen.elbow, seen.releases, free.releases])
	_check("%s: quem passa não perde tempo (%.2f s; livre, %.2f)" % [label, seen.crossed, free.crossed],
			seen.crossed > 0.0 and seen.crossed - free.crossed < 0.03)
	_check("%s: a folha não passa pelos olhos (%.2f m), nem encolhe o braço da câmera (%.2f m; livre, %.2f)" % [label, seen.clear, seen.arm, free.arm],
			seen.clear > 0.05 and seen.arm > free.arm - 0.03)
	if rushed:
		_check("%s: a mão vai (%.1f cm), solta, e a folha acaba aberta" % [label, seen.nearest * 100.0], seen.asked >= 0.0 and seen.let_go > 0.0 and seen.full > 0.0)
		return
	_check("%s: a palma chega ao puxador (%.1f cm), com a mão mais perto" % [label, seen.nearest * 100.0],
			seen.nearest <= TOUCH and seen.hand == (&"LeftHand" if inside else &"RightHand"))
	_check("%s: a folha sai no toque ou no prazo (%.2f s)" % [label, seen.opened - seen.asked],
			seen.asked >= 0.0 and seen.opened - seen.asked > 0.15 and seen.opened - seen.asked <= home.DOOR_HAND_SECONDS + 0.06)
	_check("%s: corre com a mão (%.1f cm) e acaba aberta" % [label, seen.lost * 100.0], seen.lost <= TOUCH and seen.full > 0.0)


## Anda até passar pela porta. "free" = a folha já aberta, sem a mão: o caminho livre.
func _pass(inside: bool, shift: float, free: bool, speed_action: String = "", away: float = 2.45) -> Passage:
	await _stand(inside, away, shift)
	if free:
		home._door_open = 1.0
		home._door_target = 1.0
		home._apply_door_leaf()
	var seen := Passage.new()
	var full: Node3D = player.get_avatar().get_full_body()
	seen.releases = -full.get_feet().releases
	Input.action_press("move_forward")
	if speed_action != "":
		Input.action_press(speed_action)
	var start := time
	var side := 1.0 if inside else -1.0
	var line: float = home.ROOM_SIZE.z / 2.0 + home.WALL_THICKNESS / 2.0
	var head: Node3D = player.get_node("Head")
	var before := side * (home.to_local(head.global_position).z - line)
	while time - start < 3.0:
		await after.ticked
		var now := time - start
		var grip: Node3D = home.get_handle_grip(inside)
		if player.is_hand_reaching():
			_watched = grip
			if seen.asked < 0.0:
				seen.asked = now
				seen.hand = full.get_hand().get_hand_bone()
			var gap := _gap_to(grip)
			seen.nearest = minf(seen.nearest, gap)
			seen.lost = maxf(seen.lost, gap) if seen.touched else 0.0
			seen.touched = seen.touched or gap <= TOUCH
			seen.elbow = maxf(seen.elbow, _elbow_now)
		elif seen.asked >= 0.0 and seen.let_go < 0.0:
			seen.let_go = now
			seen.open_at_release = smoothstep(0.0, 1.0, home.get_door_amount())
		if home.get_door_amount() > 0.0 and seen.opened < 0.0:
			seen.opened = now
		if home.get_door_amount() >= 1.0 and seen.full < 0.0:
			seen.full = now
		seen.arm = minf(seen.arm, player._arm_now)
		var eye := home.to_local(head.global_position)
		var ahead := side * (eye.z - line)
		if absf(ahead) < 0.12:
			var leaf: Node3D = home.get_node("DoorLeaf")
			seen.clear = minf(seen.clear, eye.x - leaf.position.x - home.DOOR_LEAF_SIZE.x / 2.0)
		if before < 0.0 and ahead >= 0.0:
			seen.crossed = now
		before = ahead
		if ahead > 1.0:
			break
	Input.action_release("move_forward")
	if speed_action != "":
		Input.action_release(speed_action)
	seen.releases += full.get_feet().releases
	return seen


## Dois corpos com o mesmo movimento, um com a mão num ponto e o outro sem: a cabeça que a
## câmera segue é a mesma, quadro a quadro. E a mão de verdade mexeu no ombro.
func _check_camera() -> void:
	print("== A câmera e os pés não sabem da mão ==")
	var bodies: Array[Node3D] = []
	for i in 2:
		var body: Node3D = load("res://components/avatar/avatar_body.gd").new()
		body.position = Vector3(30.0 + 3.0 * i, 0.0, 0.0)
		root.add_child(body)
		body.settle()
		body.set_process(false)
		bodies.append(body)
	var point := Node3D.new()
	bodies[0].add_child(point)
	point.position = Vector3(0.4, 1.25, 0.5)
	point.rotation.y = PI
	var shoulders: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	for i in 2:
		bodies[i].get_skeleton().skeleton_updated.connect(func() -> void:
			shoulders[i] = bodies[i].to_local(_bone(bodies[i].get_skeleton(), "LeftUpperArm").origin))
	var head := 0.0
	var shoulder := 0.0
	var reached := false
	for i in 90:
		if i == 20:
			bodies[0].reach(point)
			bodies[0].set_process(false)  # o reach() religa o processo, e o teste já anda o corpo
		elif i == 60:
			bodies[0].release_hand()
		for body in bodies:
			body.global_position.z += 1.8 / 60.0
			body.move(Vector3(0.0, 0.0, 1.8), true)
			body.advance(1.0 / 60.0)
		await after.ticked
		reached = reached or bodies[0].is_touching()
		head = maxf(head, bodies[0].get_walk_head().distance_to(bodies[1].get_walk_head()))
		shoulder = maxf(shoulder, shoulders[0].distance_to(shoulders[1]))
	_check("com a mão no ponto (%s) o ombro avança %.1f cm, e a cabeça que a câmera segue, %.4f mm" % [reached, shoulder * 100.0, head * 1000.0],
			reached and shoulder > 0.03 and head < 0.00001)
	for body in bodies:
		body.queue_free()
	await _set_rate(60)
	for inside: bool in [true, false]:
		var seen := await _pass(inside, 0.0, false)
		_check("%s: nenhum pé perde a trava (%d)" % ["por dentro" if inside else "por fora", seen.releases], seen.releases == 0 and seen.touched)
		# Parou logo depois de passar: o corpo volta para trás da câmera sem dar passinhos à toa.
		await _seconds(0.5)
		var steps: int = player.steps_played
		await _seconds(2.0)
		_check("parado depois da porta, no máximo um passinho de cada pé (%d)" % (player.steps_played - steps), player.steps_played - steps <= 2)


# --- Quando a mão não vai -----------------------------------------------------------------------

func _check_refusals() -> void:
	print("== Sem a mão, a porta abre como sempre ==")
	await _set_rate(60)
	# Correndo.
	var seen := await _pass(true, 0.0, false, "sprint")
	_check("correndo, a mão não vai, e a folha corre em %.2f s, já a 2,45 m (%.2f s)" % [seen.full - seen.opened, seen.opened],
			seen.asked < 0.0 and absf(seen.full - seen.opened - home.DOOR_SLIDE_SECONDS) < 0.04 and seen.opened < 0.1 and seen.crossed > 0.0)
	# De costas.
	await _stand(true, 3.2, 0.0)
	player.rotation.y += PI
	await _seconds(0.3)
	seen = await _back_in()
	_check("de costas, também (%.2f s)" % (seen.full - seen.opened), seen.asked < 0.0 and absf(seen.full - seen.opened - home.DOOR_SLIDE_SECONDS) < 0.04)
	# Parado: de longe a porta espera; a 1,25 m ela abre sozinha.
	await _stand(true, 1.7, 0.0)
	await _seconds(0.8)
	_check("parado a 1,7 m, de frente, ela espera fechada", home.get_door_amount() == 0.0 and not player.is_hand_reaching())
	await _stand(true, 1.2, 0.0)
	await _seconds(0.6)
	_check("parado a 1,2 m, longe para o braço, ela abre sem a mão", home.get_door_amount() == 1.0 and _hand_now == Vector3.INF)
	var grip: Node3D = home.get_handle_grip(true)
	_check("(e o jogador responde que não)", not player.reach_for(grip))
	# A mão ocupada, o foco, a cama e o provador.
	home.get_front_door().locked_reason = "Montando a cidade"
	await _stand(true, 0.62, 0.0)
	_check("parado com o puxador ao alcance, ele responde que sim", player.reach_for(grip))
	_check("com a mão ocupada, que não", not player.reach_for(grip) and not player.could_reach_for(grip))
	player.release_hand()
	_check("e solta, que sim outra vez", player.could_reach_for(grip))
	player.rotation.y -= PI / 2.0
	await _seconds(0.1)
	_check("de lado para o puxador, que não", not player.reach_for(grip))
	player.rotation.y += PI / 2.0
	await _seconds(0.1)
	for state: String in ["foco", "cama", "viagem", "provador", "abertura"]:
		await _enter(state)
		_check("%s: a mão não vai" % state, not player.could_reach_for(grip) and not player.reach_for(grip) and not player.is_hand_reaching())
		await _leave(state)
	# Trancada.
	seen = await _pass(true, 0.0, false)
	_check("trancada, nem a mão nem a folha se mexem, e ela segura o jogador", seen.asked < 0.0 and seen.opened < 0.0 and seen.crossed < 0.0)
	home.get_front_door().locked_reason = ""
	await _seconds(0.6)


## Anda de ré para a porta, de costas, até ela acabar de abrir.
func _back_in() -> Passage:
	var seen := Passage.new()
	var start := time
	Input.action_press("move_back")
	while time - start < 3.0 and seen.full < 0.0:
		await after.ticked
		if player.is_hand_reaching():
			seen.asked = time - start
		if home.get_door_amount() > 0.0 and seen.opened < 0.0:
			seen.opened = time - start
		if home.get_door_amount() >= 1.0:
			seen.full = time - start
	Input.action_release("move_back")
	return seen


# --- A mão solta no meio ----------------------------------------------------------------------

func _check_releases() -> void:
	print("== No meio do gesto, a mão solta ==")
	await _set_rate(60)
	var address := home.global_transform
	for state: String in ["correr", "trancar", "mudar de lugar", "teleporte", "foco", "cama", "viagem", "abertura"]:
		await _stand(true, 2.0, 0.0)
		Input.action_press("move_forward")
		var start := time
		while not player.is_hand_reaching() and time - start < 2.0:
			await after.ticked
		await _seconds(0.2)
		var going: bool = player.is_hand_reaching()
		var before := _in_body()
		match state:
			"correr":
				Input.action_press("sprint")
			"trancar":
				home.get_front_door().locked_reason = "Montando a cidade"
			"mudar de lugar":
				home.move_to(Transform3D(Basis(Vector3.UP, 1.2), Vector3(40.0, 0.0, 25.0)))
			"teleporte":
				player.teleport_to(home.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)))
			_:
				await _enter(state)
		var jump := 0.0
		if state != "teleporte":
			for i in 3:
				await after.ticked
				jump = maxf(jump, _in_body().distance_to(before))
				before = _in_body()
		await _seconds(0.05)
		_check("%s: a mão ia (%s) e soltou, sem salto (%.1f cm num quadro)" % [state, going, jump * 100.0],
				going and not player.is_hand_reaching() and jump < 0.08)
		if state == "teleporte":
			_check("e recomeça sem o gesto", player.get_avatar().get_full_body().get_hand()._weight == 0.0)
		Input.action_release("sprint")
		Input.action_release("move_forward")
		home.get_front_door().locked_reason = ""
		if state in ["foco", "cama", "viagem", "abertura"]:
			await _leave(state)
		home.move_to(address)
		await _seconds(0.5)


func _enter(state: String) -> void:
	match state:
		"foco":
			var screen := FakeScreen.new()
			screen.name = "FakeScreen"
			root.add_child(screen)
			screen.global_position = player.global_position + Vector3(0.0, 1.5, -1.0)
			player.focus_on(screen)
		"cama":
			var bed := FakeBed.new()
			bed.name = "FakeBed"
			root.add_child(bed)
			player.start_rest(bed)
		"viagem":
			player.travel_to(player.global_transform, "", 0.2, 0.1)
		"provador":
			player.get_avatar().hold_pose(player.global_transform)
		"abertura":
			player.start_intro()
	await after.ticked


func _leave(state: String) -> void:
	match state:
		"foco":
			player.leave_focus(true)
			root.get_node("FakeScreen").queue_free()
		"cama":
			player.end_rest(player.global_position)
			root.get_node("FakeBed").queue_free()
		"viagem":
			while player.is_traveling():
				await process_frame
		"provador":
			player.get_avatar().release_pose()
		"abertura":
			player.finish_intro()
	await _seconds(0.1)


# --- O elevador -------------------------------------------------------------------------------

func _check_elevator() -> void:
	print("== O botão do elevador ==")
	var elevator: Node3D = load("res://components/elevator/elevator.gd").new()
	root.add_child(elevator)
	elevator.position = Vector3(0.0, 0.0, 60.0)
	elevator.setup(Transform3D.IDENTITY, Transform3D(Basis.IDENTITY, Vector3(0.0, 30.0, 0.0)), "T", "10")
	for case: Array in [["first", 30, ""], ["first", 60, ""], ["first", 144, ""], ["third", 60, ""], ["first", 60, "sprint"], ["first", 60, "trancado"]]:
		app.set_view(case[0])
		player._view = case[0]
		await _set_rate(case[1])
		var cab: Node3D = elevator.get_cab(0)
		elevator.locked_reason = "Montando" if case[2] == "trancado" else ""
		player.teleport_to(cab.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 3.6)))
		await _seconds(0.7)
		var nearest := INF
		var asked := -1.0
		var pushed := false
		var inside := -1.0
		var closing := -1.0
		var hand := &""
		var elbow := -INF
		var start := time
		Input.action_press("move_forward")
		if case[2] == "sprint":
			Input.action_press("sprint")
		while time - start < 4.0 and closing < 0.0:
			await after.ticked
			if player.is_hand_reaching():
				asked = time - start if asked < 0.0 else asked
				hand = player.get_avatar().get_full_body().get_hand().get_hand_bone()
				_watched = cab.get_press_point()
				nearest = minf(nearest, _gap_to(_watched))
				elbow = maxf(elbow, _elbow_now)
			pushed = pushed or cab.is_button_pushed()
			if inside < 0.0 and elevator.get_player_cab() == 0:
				inside = time - start
			if inside >= 0.0 and cab.to_local(player.global_position).z < 0.0:
				Input.action_release("move_forward")
				Input.action_release("sprint")
			if not cab.are_doors_open():
				closing = time - start
		var label := "%sª pessoa, a %d quadros%s" % ["1" if case[0] == "first" else "3", case[1], "" if case[2] == "" else ", " + case[2]]
		print("   %s: dedo a %.1f cm, pedido em %.2f, dentro em %.2f, portas em %.2f, cotovelo %.2f" % [label, nearest * 100.0, asked, inside, closing, elbow])
		if case[2] == "":
			_check("%s: o dedo aperta o botão (%.1f cm), e ele acende" % [label, nearest * 100.0], nearest <= TOUCH and pushed and hand == &"LeftHand")
		else:
			_check("%s: a mão não vai, e o botão fica como está" % label, asked < 0.0 and not pushed)
		if case[2] == "trancado":
			_check("trancado, as portas não fecham", closing < 0.0)
		else:
			_check("%s: as portas fecham no tempo de sempre (%.2f s depois de entrar)" % [label, closing - inside],
					absf(closing - inside - elevator.DOOR_DELAY) < 0.08)
		Input.action_release("move_forward")
		Input.action_release("sprint")
		player.teleport_to(cab.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 3.6)))
		await _seconds(2.2)
	app.set_view("first")
	player._view = "first"
	elevator.queue_free()


# --- Ajudantes ----------------------------------------------------------------------------------

func _build_world() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	root.add_child(ground)
	home = load("res://worlds/home/home.gd").new()
	root.add_child(home)
	player = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	camera = player.get_node("Head/Camera3D")
	after = After.new()
	after.process_priority = 1000
	root.add_child(after)
	after.ticked.connect(func() -> void: time += root.get_process_delta_time())
	var full: Node3D = player.get_avatar().get_full_body()
	full.get_skeleton().skeleton_updated.connect(_read_hand.bind(full))


## A mão e o cotovelo do corpo inteiro, no mundo, na pose pronta.
func _read_hand(body: Node3D) -> void:
	_hand_now = Vector3.INF
	_gap_now = INF
	if not body.is_reaching():
		return
	var skeleton: Skeleton3D = body.get_skeleton()
	var hand: Node = body.get_hand()
	var bone: StringName = hand.get_hand_bone()
	var pose := _bone(skeleton, bone)
	_hand_now = pose.origin + pose.basis.orthonormalized() * hand.get_contact()
	if is_instance_valid(_watched):
		_gap_now = _hand_now.distance_to(_watched.global_position)
	var side := String(bone).trim_suffix("Hand")
	_elbow_now = _bone(skeleton, side + "LowerArm").origin.y - _bone(skeleton, side + "UpperArm").origin.y


## A distância da mão ao ponto na última pose. (No 1º quadro ainda não há medida.)
func _gap_to(_point: Node3D) -> float:
	return _gap_now


func _bone(skeleton: Skeleton3D, bone: String) -> Transform3D:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))


## A mão no espaço do corpo, na última pose (para achar um salto).
func _in_body() -> Vector3:
	var body: Node3D = player.get_avatar().get_full_body()
	return body.to_local(_bone(body.get_skeleton(), "LeftHand").origin)


## O jogador de frente para a porta, a "away" m da folha e "shift" m do meio do vão.
func _stand(inside: bool, away: float, shift: float) -> void:
	player.teleport_to(home.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, -1.0)))
	var start := time
	while home.get_door_amount() > 0.0 and time - start < 3.0:
		await after.ticked
	var line: float = home.ROOM_SIZE.z / 2.0 + home.WALL_THICKNESS / 2.0
	var side := 1.0 if inside else -1.0
	player.teleport_to(home.global_transform * Transform3D(Basis(Vector3.UP, PI if inside else 0.0), Vector3(home.DOOR_X + shift, 0.05, line - side * away)))
	await _seconds(0.9)


## A taxa de quadros: com --fixed-fps 60, a escala do tempo dá a duração de cada quadro.
func _set_rate(rate: int) -> void:
	Engine.time_scale = 60.0 / rate
	await after.ticked
	await after.ticked
	_check("(o quadro dura 1/%d s)" % rate, absf(root.get_process_delta_time() * rate - 1.0) < 0.01)


func _seconds(seconds: float) -> void:
	var start := time
	while time - start < seconds:
		await after.ticked


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
