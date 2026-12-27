extends SceneTree
## Teste do peso da câmera (Fase 11.2): a câmera que segue a cabeça (24.9, aqui com uma
## cabeça de mentira; a do corpo é do check_cabeca), a afundada ao pousar, o FOV
## correndo, a opção que desliga tudo e a câmera parada durante o foco.
## Guarda o config.cfg antes e devolve no fim.

const CONFIG := "user://config.cfg"

## Uma cabeça que sobe a cada passo e vai de um lado para o outro a cada dois (m).
const HEAD := Vector3(0.0, 1.47, 0.0)
const HEAD_SWING := Vector3(0.03, 0.025, 0.02)

var failures := 0
var _time := 0.0


func _initialize() -> void:
	_run()


func _run() -> void:
	var backup := FileAccess.get_file_as_string(CONFIG)
	await process_frame
	var app = root.get_node("AppConfig")
	app.set_camera_motion(true)
	app.set_view("first")  # a parte "no jogador" supõe a primeira pessoa

	var camera := Camera3D.new()
	camera.fov = 75.0
	root.add_child(camera)
	var rest := camera.transform
	var feel = load("res://player/camera_feel.gd").new()
	root.add_child(feel)
	feel.setup(camera, rest)
	var delta := 1.0 / 60.0

	print("\n== andando ==")
	var low := Vector3.ZERO
	var high := Vector3.ZERO
	var drift := 0.0
	for i in 600:
		_walk(feel, delta, 5.0, false)
		low = low.min(feel.get_offset())
		high = high.max(feel.get_offset())
		# O ponto olhado, visto pela câmera: continua no meio da tela.
		var seen: Vector3 = camera.transform.affine_inverse() * (rest * Vector3(0.0, 0.0, -feel.GAZE_DISTANCE))
		drift = maxf(drift, Vector2(seen.x, seen.y).length())
	print("   de %s a %s cm" % [(low * 100.0).snappedf(0.1), (high * 100.0).snappedf(0.1)])
	_check("a câmera segue a cabeça nos três eixos", (high - low).x > 0.02 and (high - low).y > 0.03 and (high - low).z > 0.008)
	_check("e não passa do teto (1,8, 2,8 e 1,5 cm)", _inside(low) and _inside(high))
	_check("o ponto olhado a %.0f m não sai do meio da tela (%.5f m)" % [feel.GAZE_DISTANCE, drift], drift < 0.0001)
	_check("a câmera acompanha o deslocamento", camera.position.is_equal_approx(rest.origin + feel.get_offset()))
	_check("andando, o FOV continua o base", is_equal_approx(camera.fov, 75.0))

	print("\n== a mesma coisa em qualquer taxa de quadros ==")
	var ranges: Array[Vector3] = []
	for rate: int in [30, 60, 144]:
		feel.update(1.0 / rate, 0.0, true, false, false)  # recomeça do zero
		_time = 0.0
		low = Vector3.ZERO
		high = Vector3.ZERO
		for i in rate * 6:
			_walk(feel, 1.0 / rate, 5.0, false)
			if i > rate * 2:
				low = low.min(feel.get_offset())
				high = high.max(feel.get_offset())
		ranges.append((high - low) * 100.0)
	_check("a 30, 60 e 144 quadros, o mesmo balanço: %s cm" % [ranges.map(func(r: Vector3) -> Vector3: return r.snappedf(0.01))],
			ranges[0].distance_to(ranges[2]) < 0.25 and ranges[1].distance_to(ranges[2]) < 0.1)

	print("\n== o corpo agacha, vira e olha ==")
	_stand(feel, delta, 180, HEAD)
	var worst := 0.0
	for i in 60:
		_stand(feel, delta, 1, HEAD + Vector3(0.0, -0.26 * minf(i / 20.0, 1.0), 0.0))
		worst = minf(worst, feel.get_offset().y)
	_check("o corpo desce 26 cm (a escada): a câmera, no máximo 2,8 (%.1f cm)" % (worst * 100.0), worst < -0.02 and worst >= -0.028)
	_stand(feel, delta, 180, HEAD + Vector3(0.0, -0.26, 0.0))
	_check("e volta para a altura dela (%.2f cm)" % (feel.get_offset().y * 100.0), absf(feel.get_offset().y) < 0.001)
	_stand(feel, delta, 180, HEAD)
	worst = 0.0
	for i in 60:
		feel.follow_head(HEAD + Vector3(0.05, 0.0, 0.05), i * 0.1, -0.5)
		feel.update(delta, 0.0, true, false, true)
	_stand(feel, delta, 240, HEAD + Vector3(0.05, 0.0, 0.05))
	for i in 60:
		feel.follow_head(HEAD + Vector3(0.05, 0.0, 0.05), i * 0.1, i * -0.02)
		feel.update(delta, 0.0, true, false, true)
		worst = maxf(worst, feel.get_offset().length())
	_check("virar o olhar não arrasta a câmera (%.3f cm)" % (worst * 100.0), worst < 0.0005)
	_stand(feel, delta, 180, HEAD)
	for i in 6:
		feel.follow_head(HEAD + Vector3(0.0, 0.02, 0.0), 0.0, deg_to_rad(-60.0))
		feel.update(delta, 0.0, true, false, true)
	var lift: Vector3 = Basis(Vector3.RIGHT, deg_to_rad(-60.0)) * feel.get_offset()
	_check("olhando para baixo, a cabeça que sobe ainda sobe no mundo (%s)" % lift, lift.y > 0.01 and Vector2(lift.x, lift.z).length() < 0.0001)
	# O lado: a frente do corpo é o +Z, então a esquerda dele (+X) é o -X da câmera.
	for case: Array in [["a cabeça vai para a esquerda", Vector3(0.02, 0.0, 0.0), 0.0],
			["o quadril virado 90°, e a cabeça vai para a frente dele", Vector3(0.0, 0.0, 0.02), PI / 2.0]]:
		feel.update(delta, 0.0, true, false, false)  # recomeça do zero
		for i in 60:
			feel.follow_head(HEAD, case[2], 0.0)
			feel.update(delta, 0.0, true, false, true)
		for i in 6:
			feel.follow_head(HEAD + case[1], case[2], 0.0)
			feel.update(delta, 0.0, true, false, true)
		var aside: Vector3 = feel.get_offset()
		_check("%s: a câmera vai para a esquerda (%.1f mm)" % [case[0], aside.x * 1000.0], aside.x < -0.003 and absf(aside.z) < 0.001)
	# A chegada a outro lugar no meio do balanço (o elevador): sem um salto da câmera.
	for i in 37:
		_walk(feel, delta, 5.0, false)
	var swinging: Vector3 = feel.get_offset()
	var jump := 0.0
	for i in 60:
		var last: Vector3 = feel.get_offset()
		_stand(feel, delta, 1, Vector3.INF if i == 0 else HEAD + Vector3(0.2, -0.3, 0.2))
		jump = maxf(jump, feel.get_offset().distance_to(last))
	_check("chegou a outro lugar: o balanço de %.1f cm se desfaz sem salto (%.2f cm num quadro)" % [swinging.length() * 100.0, jump * 100.0],
			swinging.length() > 0.01 and jump < swinging.length() * 0.4 and feel.get_offset().length() < 0.0001)

	print("\n== parando ==")
	_stand(feel, delta, 180)
	_check("parado, o deslocamento some", feel.get_offset().length() < 0.002)

	print("\n== pousando ==")
	feel.land(8.0)
	var lowest := 0.0
	for i in 12:
		_stand(feel, delta, 1)
		lowest = minf(lowest, feel.get_offset().y)
	print("   mais fundo: %.3f" % lowest)
	_check("afunda até ~5 cm", lowest <= -0.04 and lowest >= -0.0501)
	for i in 30:  # +0,5 s
		_stand(feel, delta, 1)
	_check("e volta ao lugar", absf(feel.get_offset().y) < 0.003)
	feel.land(0.5)
	_stand(feel, delta, 1)
	_check("queda mansa não afunda", absf(feel.get_offset().y) < 0.001)
	for fps: float in [15.0, 4.0, 1.0]:  # o computador que engasga
		feel.land(8.0)
		var farthest := 0.0
		for i in 12:
			_stand(feel, 1.0 / fps, 1)
			farthest = maxf(farthest, absf(feel.get_offset().y))
		_check("a %d FPS, a câmera também só afunda e volta (%.3f m)" % [int(fps), farthest],
				farthest <= 0.0501 and absf(feel.get_offset().y) < 0.003)

	print("\n== correndo ==")
	for i in 120:
		_walk(feel, delta, 9.0, true)
	print("   FOV %.2f" % camera.fov)
	_check("FOV = base + 5", absf(camera.fov - 80.0) < 0.1)
	for i in 120:
		_stand(feel, delta, 1)
	_check("parou: o FOV volta ao base", absf(camera.fov - 75.0) < 0.1)

	print("\n== opção desligada ==")
	app.set_camera_motion(false)
	for i in 120:
		_walk(feel, delta, 9.0, true)
	feel.land(8.0)
	_walk(feel, delta, 9.0, true)
	_check("deslocamento 0 e FOV base", feel.get_offset() == Vector3.ZERO and is_equal_approx(camera.fov, 75.0)
		and camera.transform == rest)
	app.set_camera_motion(true)

	print("\n== o repouso vem de quem manda (20.4, terceira pessoa) ==")
	var arm_rest := Transform3D(Basis.IDENTITY, Vector3(0.3, 0.25, 3.0))
	feel.set_rest(arm_rest, 0.0)
	_stand(feel, delta, 1)
	_check("set_rest move a câmera para o novo repouso", camera.transform.origin.is_equal_approx(arm_rest.origin)
		and feel.get_rest() == arm_rest)
	var bob_max := 0.0
	for i in 300:
		_walk(feel, delta, 5.0, false)
		bob_max = maxf(bob_max, Vector2(feel.get_offset().x, feel.get_offset().y).length())
	_check("com o balanço em 0, andar não balança (%.4f m)" % bob_max, bob_max < 0.0005)
	feel.land(8.0)
	var dip := 0.0
	for i in 12:
		_stand(feel, delta, 1)
		dip = minf(dip, feel.get_offset().y)
	_check("mas o pouso continua (%.3f m)" % dip, dip <= -0.04)
	for i in 120:
		_walk(feel, delta, 9.0, true)
	_check("e o FOV da corrida também", absf(camera.fov - 80.0) < 0.1)
	for i in 120:
		_stand(feel, delta, 1)
	feel.set_rest(rest, 0.5)
	var half_max := 0.0
	for i in 300:
		_walk(feel, delta, 5.0, false)
		half_max = maxf(half_max, absf(feel.get_offset().y))
	_check("no meio da passagem, meio balanço (%.4f m)" % half_max, half_max > 0.005 and half_max <= 0.014)
	feel.set_rest(rest, 1.0)
	for i in 120:
		_stand(feel, delta, 1)

	print("\n== inativo (foco / viagem) ==")
	_walk(feel, delta, 5.0, false)
	var parked := Transform3D(Basis.IDENTITY, Vector3(3.0, 2.0, 1.0))
	camera.transform = parked
	feel.update(delta, 5.0, true, true, false)
	_check("com active = false a câmera não é tocada", camera.transform == parked)
	camera.queue_free()
	feel.queue_free()

	print("\n== no jogador ==")
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(0.5).timeout
	var player = city.get_node("Player")
	var pcam: Camera3D = player.get_node("Head/Camera3D")
	var rest_y: float = player._camera_rest.origin.y
	_check("o jogador tem o CameraFeel", player._camera_feel != null)
	_check("AIR_CONTROL de 0,35", is_equal_approx(PlayerMotion.AIR_CONTROL, 0.35))
	# FOV do config e sensibilidade.
	app.set_fov(90.0)
	await process_frame
	await process_frame
	_check("o FOV base segue o config", is_equal_approx(player._camera_feel.get_base_fov(), 90.0)
		and absf(pcam.fov - 90.0) < 0.1)
	var motion := Vector2(100.0, 0.0)
	var before: float = player.rotation.y
	player.look_by(motion)
	var turn_1: float = player.rotation.y - before
	app.set_mouse_sensitivity(2.0)
	before = player.rotation.y
	player.look_by(motion)
	var turn_2: float = player.rotation.y - before
	print("   giro %.4f -> %.4f" % [turn_1, turn_2])
	_check("o giro dobra com o multiplicador 2,0", absf(turn_1) > 0.0 and absf(turn_2 / turn_1 - 2.0) < 0.01)
	app.set_mouse_sensitivity(1.0)
	app.set_fov(75.0)
	# Foco: a câmera fica onde o _slide_camera a deixou.
	var moved := Transform3D(Basis.IDENTITY, Vector3(10.0, 5.0, 10.0))
	player._focus_screen = city  # só para marcar "em foco"
	pcam.global_transform = moved
	player._focus_leaving = true
	for i in 10:
		await process_frame
	_check("em foco, a câmera não é mexida", pcam.global_transform.origin.is_equal_approx(moved.origin))
	player._focus_screen = null
	player._focus_leaving = false
	player._end_focus()
	_check("fim do foco devolve a câmera ao repouso", is_equal_approx(pcam.position.y, rest_y))

	city.queue_free()
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	_check("config.cfg restaurado", FileAccess.get_file_as_string(CONFIG) == backup)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## Um quadro andando: a cabeça de mentira balança (2 passos por segundo).
func _walk(feel: Node, delta: float, speed: float, sprint: bool) -> void:
	_time += delta
	var swing := Vector3(sin(_time * TAU), sin(_time * TAU * 2.0), cos(_time * TAU * 2.0))
	feel.follow_head(HEAD + swing * HEAD_SWING, 0.0, 0.0)
	feel.update(delta, speed, true, sprint, true)


## Parado por "frames" quadros, com a cabeça em "head".
func _stand(feel: Node, delta: float, frames: int, head: Vector3 = HEAD) -> void:
	for i in frames:
		feel.follow_head(head, 0.0, 0.0)
		feel.update(delta, 0.0, true, false, true)


func _inside(offset: Vector3) -> bool:
	return absf(offset.x) <= 0.018 and absf(offset.y) <= 0.028 and absf(offset.z) <= 0.015


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
