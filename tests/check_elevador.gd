extends SceneTree
## Teste do elevador (Fase 23.3), numa cena própria, sem a cidade: um chão, o
## jogador de verdade (player.tscn) e um Elevator com a cabine de cima a 30 m
## e girada 90° (a pose tem de ser a mesma em relação à cabine, e não no mundo).
##   - entrar andando: as portas fecham sozinhas ~1 s depois, e não antes;
##   - com as portas fechadas, o jogador passa para a cabine de cima com a
##     mesma pose em relação a ela (lugar, giro, olhar para cima/baixo) e a
##     câmera com a mesma pose em relação à cabine;
##   - a viagem dura ~4 s, com o número do andar passando e o zumbido; as
##     portas fechadas seguram o jogador; nada gira a câmera durante a viagem;
##   - na chegada, as portas abrem e quem chegou não viaja de novo sozinho;
##   - a volta (de cima para baixo), pelo botão do painel (o E), na 3ª pessoa:
##     a câmera chega no mesmo lugar em relação à cabine, dentro dela;
##   - sair antes de fechar não viaja; voltar para a porta enquanto ela fecha
##     reabre;
##   - trancado, não viaja e o painel mostra o motivo; destrancado com o
##     jogador dentro, viaja;
##   - o painel fica à altura da mão (o meio entre 1,0 e 1,3 m);
##   - Elevator.carry mantém a velocidade em relação à cabine.
## Guarda o config.cfg (a visão muda) e devolve no fim.

const CONFIG := "user://config.cfg"
const TOP := Vector3(20.0, 30.0, -10.0)

var failures := 0
var _departures: Array = []
var _arrivals: Array = []


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var app = root.get_node("AppConfig")
	var backup := FileAccess.get_file_as_string(CONFIG)
	app.set_view("first")

	var world := Node3D.new()
	world.name = "World"
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(shape)
	world.add_child(ground)

	var elevator: Node3D = load("res://components/elevator/elevator.gd").new()
	world.add_child(elevator)
	elevator.setup(Transform3D.IDENTITY, Transform3D(Basis(Vector3.UP, PI / 2.0), TOP), "T", "10")
	elevator.departed.connect(func(a: int, b: int) -> void: _departures.append([a, b]))
	elevator.arrived.connect(func(b: int) -> void: _arrivals.append(b))
	var low: Node3D = elevator.get_cab(0)
	var high: Node3D = elevator.get_cab(1)

	var player: CharacterBody3D = load("res://player/player.tscn").instantiate()
	world.add_child(player)
	var head: Node3D = player.get_node("Head")
	var camera: Camera3D = player.get_node("Head/Camera3D")
	# Do lado de fora, a 2 m da porta, virado para dentro da cabine (-Z).
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 2.2)))
	await _physics(10)

	print("== a cabine ==")
	var panel: Node3D = low.get_panel()
	var panel_height: float = low.to_local(panel.global_position).y
	_check("o painel fica à altura da mão (o meio a %.2f m)" % panel_height, panel_height >= 1.0 and panel_height <= 1.3)
	_check("o painel está dentro da cabine, numa parede do lado", absf(low.to_local(panel.global_position).x) > 0.7
			and absf(low.to_local(panel.global_position).x) < 0.8 and low.contains(Vector3(0.0, 0.0, 0.0)))
	_check("as portas começam abertas e o painel mostra o andar (%s | %s)" % [low.get_panel_text(), high.get_panel_text()],
			low.are_doors_open() and high.are_doors_open() and low.get_panel_text() == "T" and high.get_panel_text() == "10")

	print("== sair antes de fechar não viaja ==")
	await _walk(player, "move_forward", func() -> bool: return low.contains(player.global_position))
	await _seconds(0.5)
	_check("meio segundo dentro, as portas seguem abertas", low.are_doors_open())
	await _walk(player, "move_back", func() -> bool: return player.global_position.z > 1.6)
	await _seconds(2.0)
	_check("saiu: as portas seguem abertas e ninguém viajou", low.are_doors_open() and _departures.is_empty())

	print("== voltar para a porta enquanto fecha reabre ==")
	await _walk(player, "move_forward", func() -> bool: return low.contains(player.global_position))
	await _until(func() -> bool: return low.get_door_amount() < 0.8, 3.0)
	await _walk(player, "move_back", func() -> bool: return not low.contains(player.global_position))
	await _until(func() -> bool: return low.are_doors_open(), 3.0)
	_check("as portas abriram de novo e ninguém viajou", low.are_doors_open() and _departures.is_empty())
	await _walk(player, "move_back", func() -> bool: return player.global_position.z > 1.6)
	await _seconds(0.3)

	print("== trancado ==")
	elevator.locked_reason = "Montando a cidade… 40%"
	await _walk(player, "move_forward", func() -> bool: return low.contains(player.global_position))
	await _seconds(2.5)
	_check("trancado, as portas não fecham e ninguém viaja", low.are_doors_open() and _departures.is_empty())
	_check("o painel mostra o motivo (%s)" % low.get_panel_text().replace("\n", " | "),
			low.get_panel_text().contains("Montando a cidade… 40%"))
	_check("o cartão do botão mostra o motivo", low.get_button_info().get("detail", "") == "Montando a cidade… 40%"
			and not low.get_button_info().has("action"))
	low.press_button(player)
	await _physics(5)
	_check("o botão não fecha trancado", low.are_doors_open())

	print("== a ida (destrancado com o jogador dentro) ==")
	# Uma pose qualquer: no canto, girado e olhando para baixo.
	player.global_position = low.to_global(Vector3(0.3, 0.05, -0.2))
	player.rotation.y = 0.7
	head.rotation.x = -0.35
	await _physics(4)
	var start_ms := Time.get_ticks_msec()
	elevator.locked_reason = ""
	_check("destrancado, o painel some com o motivo", low.get_panel_text() == "T")
	var closing_ms := await _until(func() -> bool: return not low.are_doors_open(), 3.0)
	print("   as portas começaram a fechar %.2f s depois" % (closing_ms / 1000.0))
	_check("as portas fecham sozinhas ~1 s depois (%.2f s)" % (closing_ms / 1000.0), closing_ms >= 900 and closing_ms <= 1400)
	# A pose em relação à cabine, logo antes da troca.
	var pose := {}
	var traveled_ms := await _until(func() -> bool:
		if low.are_doors_closed() and _departures.is_empty():
			pose.merge(_pose(low, player, head, camera), true)
		return not _departures.is_empty(), 4.0)
	_check("partiu da de baixo para a de cima", _departures == [[0, 1]])
	var after := _pose(high, player, head, camera)
	_check_pose("a ida", pose, after)
	_check("a cabine de cima está fechada e a de baixo ficou fechada", high.are_doors_closed() and low.are_doors_closed())

	print("== a viagem ==")
	var travel_start := Time.get_ticks_msec()
	var seen := {}
	var max_turn := 0.0
	var last_basis := camera.global_basis
	var humming := false
	while _arrivals.is_empty() and Time.get_ticks_msec() - travel_start < 6000:
		await physics_frame
		seen[high.get_panel_text()] = true
		humming = humming or high.is_humming()
		max_turn = maxf(max_turn, _angle(last_basis, camera.global_basis))
		last_basis = camera.global_basis
	var travel_s := (Time.get_ticks_msec() - travel_start) / 1000.0
	_check("a viagem dura ~4 s (%.2f s)" % travel_s, travel_s >= 3.7 and travel_s <= 4.5)
	_check("o número do andar passa no painel (%s)" % str(seen.keys()), seen.has("T") and seen.has("5") and seen.has("10"))
	_check("o zumbido toca na viagem", humming)
	_check("nada gira a câmera durante a viagem (%.5f rad)" % max_turn, max_turn < 0.0001)
	_check("chegou em cima, com o \"plim\"", _arrivals == [1])
	await _until(func() -> bool: return high.are_doors_open(), 2.0)
	_check("as portas de cima abrem, e as de baixo também", high.are_doors_open() and low.are_doors_open())
	_check("o jogador está na cabine de cima", high.contains(player.global_position) and elevator.get_player_cab() == 1)
	await _seconds(2.0)
	_check("quem chegou não viaja de novo sozinho", _departures.size() == 1 and high.are_doors_open())
	print("   (%.1f s do destrancar à chegada)" % ((Time.get_ticks_msec() - start_ms) / 1000.0))

	print("== as portas seguram o jogador ==")
	# Virado para a porta (+Z da cabine), para andar contra ela na viagem.
	player.rotation.y = high.global_rotation.y + PI
	head.rotation.x = 0.0
	await _physics(2)
	high.press_button(player)
	await _until(func() -> bool: return _departures.size() == 2, 3.0)
	_check("o botão (E) fecha as portas na hora e viaja", _departures.size() == 2 and _departures[1] == [1, 0])
	await _walk_for(player, "move_forward", 1.0)
	var local_z: float = low.to_local(player.global_position).z
	_check("andando para a porta fechada, o jogador fica dentro (z = %.2f m)" % local_z, local_z < 0.8)
	await _until(func() -> bool: return _arrivals.size() == 2, 6.0)
	await _until(func() -> bool: return low.are_doors_open(), 2.0)
	var back: Vector3 = low.to_local(player.global_position)
	_check("voltou para baixo, dentro da cabine (%.2f, %.2f, %.2f)" % [back.x, back.y, back.z], _arrivals == [1, 0]
			and absf(back.x) < 0.8 and absf(back.z) < 0.8 and absf(back.y) < 0.2)

	print("== a volta na 3ª pessoa ==")
	player.rotation.y = low.global_rotation.y + PI
	head.rotation.x = 0.0
	await _physics(2)
	await _walk(player, "move_forward", func() -> bool: return low.to_local(player.global_position).z > 1.8)
	player.rotation.y = low.global_rotation.y
	await _seconds(0.3)
	app.set_view("third")
	await _until(func() -> bool: return player.is_view_settled(), 2.0)
	await _walk(player, "move_forward", func() -> bool: return low.contains(player.global_position))
	await _physics(3)
	player.global_position = low.to_global(Vector3(-0.1, 0.05, 0.0))
	player.rotation.y = low.global_rotation.y + 0.4
	head.rotation.x = 0.25
	await _physics(4)
	var pose3 := {}
	await _until(func() -> bool:
		if low.are_doors_closed() and _departures.size() == 2:
			pose3.merge(_pose(low, player, head, camera), true)
		return _departures.size() == 3, 4.0)
	var after3 := _pose(high, player, head, camera)
	_check_pose("a ida na 3ª pessoa", pose3, after3)
	await _physics(2)
	var cam_local: Vector3 = high.to_local(camera.global_position)
	_check("a câmera cabe na cabine (%.2f, %.2f, %.2f)" % [cam_local.x, cam_local.y, cam_local.z],
			absf(cam_local.x) < 0.8 and absf(cam_local.z) < 0.8 and cam_local.y > 0.0 and cam_local.y < 2.4)
	var arm_before: float = pose3.get("arm", 0.0)
	_check("o braço encolheu na parede e ficou igual na troca (%.2f -> %.2f m)" % [arm_before, player.get_arm_length()],
			arm_before > 0.2 and arm_before < 2.0 and absf(arm_before - player.get_arm_length()) < 0.05)
	await _until(func() -> bool: return _arrivals.size() == 3, 6.0)

	print("== a velocidade vai junto ==")
	var a := Node3D.new()
	var b := Node3D.new()
	world.add_child(a)
	world.add_child(b)
	a.global_transform = Transform3D(Basis.IDENTITY, Vector3(5.0, 0.0, 5.0))
	b.global_transform = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-5.0, 10.0, 0.0))
	player.global_position = Vector3(5.0, 0.05, 4.0)
	player.velocity = Vector3(0.0, 0.0, -2.0)
	load("res://components/elevator/elevator.gd").carry(player, a, b)
	var relative: Vector3 = b.global_basis.inverse() * player.velocity
	_check("a velocidade em relação ao lugar é a mesma (%s)" % str(relative), relative.distance_to(Vector3(0.0, 0.0, -2.0)) < 0.001)
	_check("e o lugar em relação a ele também (%s)" % str(b.to_local(player.global_position)),
			b.to_local(player.global_position).distance_to(Vector3(0.0, 0.05, -1.0)) < 0.001)

	app.set_view("first")
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## A pose do jogador e da câmera em relação a uma cabine.
func _pose(cab: Node3D, player, head: Node3D, camera: Camera3D) -> Dictionary:
	var place := cab.global_transform.affine_inverse()
	return {
		"body": place * player.global_transform,
		"pitch": head.rotation.x,
		"camera": place * camera.global_transform,
		"arm": player.get_arm_length(),
	}


func _check_pose(what: String, before: Dictionary, after: Dictionary) -> void:
	if before.is_empty():
		_check("%s: a pose antes da troca foi medida" % what, false)
		return
	var body_a: Transform3D = before.body
	var body_b: Transform3D = after.body
	var cam_a: Transform3D = before.camera
	var cam_b: Transform3D = after.camera
	_check("%s: o mesmo lugar na cabine (%.4f m)" % [what, body_a.origin.distance_to(body_b.origin)],
			body_a.origin.distance_to(body_b.origin) < 0.02)
	_check("%s: o mesmo giro do corpo (%.4f rad)" % [what, _angle(body_a.basis, body_b.basis)],
			_angle(body_a.basis, body_b.basis) < 0.001)
	_check("%s: o mesmo olhar para cima/baixo (%.3f -> %.3f)" % [what, before.pitch, after.pitch],
			absf(before.pitch - after.pitch) < 0.0001 and absf(before.pitch) > 0.2)
	_check("%s: a câmera no mesmo lugar e olhando para o mesmo lado na cabine (%.4f m, %.4f rad)"
			% [what, cam_a.origin.distance_to(cam_b.origin), _angle(cam_a.basis, cam_b.basis)],
			cam_a.origin.distance_to(cam_b.origin) < 0.02 and _angle(cam_a.basis, cam_b.basis) < 0.001)


## O ângulo (rad) entre duas orientações.
func _angle(a: Basis, b: Basis) -> float:
	var q := (a.orthonormalized().inverse() * b.orthonormalized()).get_rotation_quaternion()
	return absf(q.get_angle())


## Anda segurando uma ação até "done" ficar verdadeiro (ou 4 s).
func _walk(player: Node, action: String, done: Callable) -> void:
	Input.action_press(action)
	var start := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - start < 12000:
		await physics_frame
	Input.action_release(action)
	player.velocity = Vector3.ZERO


func _walk_for(_player: Node, action: String, seconds: float) -> void:
	Input.action_press(action)
	await _seconds(seconds)
	Input.action_release(action)


## Espera "done" (ou o limite) e devolve quantos ms levou.
func _until(done: Callable, limit: float) -> int:
	var start := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - start < int(limit * 1000.0):
		await physics_frame
	return Time.get_ticks_msec() - start


func _seconds(seconds: float) -> void:
	await create_timer(seconds).timeout


func _physics(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
