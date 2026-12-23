extends SceneTree
## Teste do peso do jogador (Fase 24.7), num chão liso, sem a cidade:
##   - as contas (PlayerMotion): 0,30 s até a velocidade cheia e 0,25 s até parar, em
##     todas as velocidades, iguais a 30, 60 e 144 quadros por segundo;
##   - a velocidade cheia em casa e na rua, com e sem Shift, na diagonal, de lado e de ré;
##   - o analógico proporcional: meio caminho anda à metade, e o quase nada não anda;
##   - peso não é atraso: anda no primeiro passo da física, e a câmera vira na hora;
##   - a porta de casa muda a velocidade aos poucos;
##   - o som sai quando o pé toca o chão, nas duas visões;
##   - a 144 quadros por segundo, a câmera anda em todo quadro (a física anda a 60) e o
##     pé não escorrega por causa disso;
##   - um salto de lugar não deixa a câmera para trás.

const CONFIG := "user://config.cfg"
const RATES: Array[int] = [30, 60, 144]
## A régua do pé é a do check_passo.
const Passo := preload("res://tests/check_passo.gd")


## Onde quem lê a câmera no _process (como o espelho) a acha, mesmo vindo antes do jogador
## na árvore. (O sinal process_frame não serve: sai antes, com a cabeça por alisar.)
class Reader:
	extends Node
	var camera: Camera3D
	## Por quadro: quanto a câmera andou (m), e o tempo dele (s).
	var steps: Array[Vector2] = []
	var _last: Vector3

	func _init(eye: Camera3D) -> void:
		camera = eye
		_last = eye.global_position

	func _process(delta: float) -> void:
		steps.append(Vector2(_last.z - camera.global_position.z, delta))
		_last = camera.global_position


var failures := 0
## Sem o tipo Player: este script compila antes dos autoloads que ele usa.
var player: CharacterBody3D
var camera: Camera3D


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var app = root.get_node("AppConfig")
	var backup := FileAccess.get_file_as_string(CONFIG)
	app.set_view("first")
	_check_numbers()
	_build_floor()
	player = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	camera = player.get_node("Head/Camera3D")
	await _place()
	await _check_speeds()
	await _check_stick()
	await _check_no_delay()
	await _check_door()
	await _check_sound(app)
	await _check_smooth()
	await _check_place()
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


# --- As contas ---------------------------------------------------------------------------

func _check_numbers() -> void:
	print("== O tempo até a velocidade cheia e até parar ==")
	for full: float in [PlayerMotion.HOME_WALK, PlayerMotion.HOME_SPRINT, PlayerMotion.STREET_WALK, PlayerMotion.STREET_SPRINT, 1.0]:
		for rate in RATES:
			var start := _time_to(Vector2.ZERO, Vector2(full, 0.0), rate)
			var stop := _time_to(Vector2(full, 0.0), Vector2.ZERO, rate)
			_check("%.1f m/s a %d quadros: chega em %.2f s e para em %.2f s" % [full, rate, start, stop],
					absf(start - 0.30) <= 1.01 / rate and absf(stop - 0.25) <= 1.01 / rate)
	# O mesmo tempo dá a mesma velocidade no meio do caminho, no chão e no ar.
	for on_floor: bool in [true, false]:
		var middle: Array[float] = []
		for rate: int in [30, 60, 150]:
			var velocity := Vector2.ZERO
			for i in int(0.2 * rate):
				velocity = PlayerMotion.advance(velocity, Vector2(3.5, 0.0), 3.5, on_floor, 1.0 / rate)
			middle.append(velocity.x)
		_check("aos 0,2 s %s, a mesma velocidade em qualquer taxa (%s)" % ["no chão" if on_floor else "no ar", middle],
				middle.max() - middle.min() < 0.001)


func _time_to(velocity: Vector2, wanted: Vector2, rate: int) -> float:
	var peak := 0.0
	var steps := 0
	while not velocity.is_equal_approx(wanted) and steps < rate * 3:
		peak = PlayerMotion.peak(peak, velocity, wanted)
		velocity = PlayerMotion.advance(velocity, wanted, peak, true, 1.0 / rate)
		steps += 1
	return float(steps) / rate


# --- O jogador ----------------------------------------------------------------------------

func _check_speeds() -> void:
	print("== A velocidade cheia ==")
	for case: Array in [
		["na rua", false, ["move_forward"], 3.5], ["na rua, com Shift", false, ["move_forward", "sprint"], 6.5],
		["na diagonal", false, ["move_forward", "move_right"], 3.5], ["de lado", false, ["move_right"], 3.5],
		["de ré", false, ["move_back"], 2.1], ["de ré, com Shift", false, ["move_back", "sprint"], 3.9],
		["de ré, na diagonal", false, ["move_back", "move_left"], 2.1],
		["em casa", true, ["move_forward"], 1.8], ["em casa, com Shift", true, ["move_forward", "sprint"], 3.5],
		["em casa, de ré", true, ["move_back"], 1.08],
	]:
		if player.is_indoors() != case[1]:
			player.set_indoors(case[1])
			await _seconds(1.0)  # a passagem da porta
		await _place()
		for action: String in case[2]:
			Input.action_press(action)
		await _seconds(0.6)
		_check("%s: %.2f m/s (esperado %.2f)" % [case[0], _speed(), case[3]], absf(_speed() - float(case[3])) < 0.02)
		for action: String in case[2]:
			Input.action_release(action)
		await _seconds(0.4)
		_check("%s: soltou, parou" % case[0], _speed() == 0.0)
	player.set_indoors(false)
	await _seconds(1.0)


func _check_stick() -> void:
	print("== O analógico ==")
	for case: Array in [[1.0, 3.5], [0.6, 1.75], [0.3, 0.4375], [0.15, 0.0]]:
		await _place()
		Input.action_press("move_forward", case[0])
		await _seconds(0.6)
		_check("inclinado %.0f%%: %.2f m/s" % [case[0] * 100.0, _speed()], absf(_speed() - float(case[1])) < 0.02)
		Input.action_release("move_forward")
		await _seconds(0.4)
	# Na diagonal, a zona morta é um círculo: a direção não gruda nos eixos.
	await _place()
	Input.action_press("move_forward", 0.6)
	Input.action_press("move_right", 0.15)
	await _seconds(0.6)
	var way := rad_to_deg(atan2(player.velocity.x, -player.velocity.z))
	_check("quase reto (14°), anda quase reto (%.0f°)" % way, absf(way - 14.0) < 2.0)
	Input.action_release("move_forward")
	Input.action_release("move_right")
	await _seconds(0.4)


func _check_no_delay() -> void:
	print("== Peso não é atraso ==")
	await _place()
	await physics_frame
	var before := player.global_position
	Input.action_press("move_forward")
	await physics_frame  # avisa antes do passo...
	await physics_frame  # ...e este já o viu acontecer
	_check("anda no primeiro passo da física (%.1f mm)" % (before.distance_to(player.global_position) * 1000.0),
			player.global_position.z < before.z - 0.001)
	await _seconds(0.5)
	var facing := -camera.global_basis.z
	player.look_by(Vector2(300.0, 0.0))
	var turned := rad_to_deg(facing.angle_to(-camera.global_basis.z))
	_check("correndo ou andando, o mouse vira a câmera na mesma hora (%.0f°)" % turned, turned > 20.0)
	Input.action_release("move_forward")
	await _seconds(0.4)


func _check_door() -> void:
	print("== A porta de casa ==")
	for sprint: bool in [false, true]:
		for leaving: bool in [true, false]:
			player.set_indoors(leaving)
			await _place()
			await _seconds(1.0)
			if sprint:
				Input.action_press("sprint")
			Input.action_press("move_forward")
			await _seconds(0.6)
			var last := _speed()
			var first := last
			var jump := 0.0
			player.set_indoors(not leaving)
			for i in 60:
				await physics_frame
				jump = maxf(jump, absf(_speed() - last))
				last = _speed()
			_check("%s%s: de %.1f a %.1f m/s, no máximo %.2f por passo da física" % ["saindo" if leaving else "entrando",
					", correndo" if sprint else "", first, last, jump], absf(last - first) > 1.5 and jump < 0.1)
			Input.action_release("move_forward")
			Input.action_release("sprint")
			await _seconds(0.4)
	player.set_indoors(false)
	await _seconds(1.0)


func _check_sound(app: Node) -> void:
	print("== O som do passo ==")
	var full: AvatarBody = player.get_avatar().get_full_body()
	for view: String in ["first", "third"]:
		app.set_view(view)
		for sprint: bool in [false, true]:
			await _place()
			if sprint:
				Input.action_press("sprint")
			Input.action_press("move_forward")
			await _seconds(0.6)
			var contacts: Array = full._motion._gait(_speed())["contacts"]
			var before: int = player.steps_played
			var heard := 0
			var off_beat := 0
			var turns := 0.0
			var phase := full.get_step_phase()
			for i in 120:
				await physics_frame
				turns += fposmod(full.get_step_phase() - phase, 1.0)
				phase = full.get_step_phase()
				if player.steps_played != before:
					heard += player.steps_played - before
					before = player.steps_played
					if not contacts.any(func(c: float) -> bool: return absf(wrapf(phase - c, -0.5, 0.5)) < 0.12):
						off_beat += 1
			Input.action_release("move_forward")
			Input.action_release("sprint")
			_check("visão %s%s: %d sons em %.1f voltas (dois por volta), %d fora do contato" % [view, ", correndo" if sprint else "",
					heard, turns, off_beat], heard >= 4 and absf(heard - turns * 2.0) <= 1.5 and off_beat == 0)
			await _seconds(0.5)
	app.set_view("first")
	await _seconds(0.6)


# --- O alisado entre dois passos da física --------------------------------------------------

func _check_smooth() -> void:
	print("== A 144 quadros por segundo ==")
	Engine.max_fps = 144
	var ruler := Passo.Walker.new(root, "régua")
	ruler.skeleton.skeleton_updated.disconnect(ruler._measure)
	ruler.skeleton = player.get_avatar().get_full_body().get_skeleton()
	ruler.body.visible = false
	for sprint: bool in [false, true]:
		await _place()
		if sprint:
			Input.action_press("sprint")
		Input.action_press("move_forward")
		await _seconds(0.8)
		ruler.touched.fill(Vector3.INF)
		ruler.slip = [0.0, 0.0]
		ruler.skeleton.skeleton_updated.connect(ruler._measure)
		var eye := Reader.new(camera)
		root.add_child(eye)
		root.move_child(eye, 0)
		var speed := _speed()
		await _seconds(2.0)
		ruler.skeleton.skeleton_updated.disconnect(ruler._measure)
		Input.action_release("move_forward")
		Input.action_release("sprint")
		var slip := maxf(ruler.slip[0], ruler.slip[1]) * 100.0
		# Em cada quadro, a câmera anda o que a velocidade manda no tempo dele.
		eye.steps.remove_at(0)
		var off := 0
		var worst := 0.0
		for step in eye.steps:
			var error := absf(step.x - speed * step.y)
			worst = maxf(worst, error)
			off += 1 if error > speed / 60.0 * 0.3 else 0
		_check("%.1f m/s: a câmera anda por igual (%d de %d quadros fora, o pior por %.1f cm)" % [speed, off,
				eye.steps.size(), worst * 100.0], eye.steps.size() > 60 and off * 50 < eye.steps.size())
		eye.queue_free()
		_check("e o pé escorrega até %.1f cm" % slip, ruler.poses > 60 and slip < 5.5)
		await _seconds(0.4)
	ruler.body.queue_free()
	Engine.max_fps = 0


func _check_place() -> void:
	print("== Um salto de lugar, andando ==")
	await _place()
	Input.action_press("move_forward")
	await _seconds(0.5)
	# A sala muda de endereço: a câmera fica no mesmo lugar dela.
	var worst := 0.0
	for i in 20:
		var room := Transform3D(Basis(Vector3.UP, 0.4 * i), Vector3(3.0 * i, 0.0, -2.0))
		await process_frame
		player._smooth_motion()  # a câmera como está na tela, no meio do caminho
		var before := camera.global_transform
		player.shift_by(room)
		player._smooth_motion()
		worst = maxf(worst, (room * before).origin.distance_to(camera.global_position))
	_check("shift_by: a câmera segue na sala (%.2f mm)" % (worst * 1000.0), worst < 0.0005)
	# O teleporte, e quem põe o jogador num lugar à mão: ninguém precisa avisar.
	worst = 0.0
	for i in 20:
		await process_frame
		var spot := Vector3(5.0 * i - 50.0, 0.02, 30.0)
		if i % 2 == 0:
			player.teleport_to(Transform3D(Basis.IDENTITY, spot))
		else:
			player.global_position = spot
		player._smooth_motion()  # o que o quadro seguinte faz, sem passo da física no meio
		worst = maxf(worst, (camera.global_position - spot).slide(Vector3.UP).length())
	_check("teleporte: a câmera já chega no lugar (%.1f cm, do balanço)" % (worst * 100.0), worst < 0.02)
	Input.action_release("move_forward")
	await _seconds(0.4)


# --- Ajudas -----------------------------------------------------------------------------------

func _build_floor() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(400.0, 1.0, 400.0)
	shape.position.y = -0.5
	ground.add_child(shape)
	root.add_child(ground)


## O jogador parado no meio do chão, olhando para -Z.
func _place() -> void:
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, 0.0)))
	for i in 10:
		await physics_frame


func _speed() -> float:
	return Vector2(player.velocity.x, player.velocity.z).length()


func _seconds(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await physics_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
