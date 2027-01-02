extends SceneTree
## Teste dos passos por superfície e do eco em casa (Fase 11.10).

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(0.5).timeout
	var player = city.get_node("Player")
	var home = city.get_home()

	print("== canal Passos ==")
	var bus := AudioServer.get_bus_index("Passos")
	_check("o canal Passos existe e envia para Efeitos", bus > 0 and AudioServer.get_bus_send(bus) == &"Efeitos")
	_check("passos e pulo tocam no canal Passos", player._steps_player.bus == &"Passos" and player._body_player.bus == &"Passos")

	print("\n== chão da casa: madeira ==")
	player.global_position = home.global_position + Vector3(0.0, 0.3, 1.5)
	player.velocity = Vector3.ZERO
	for i in 20:
		await physics_frame
	_check("a superfície em casa é \"wood\"", player.get_surface() == "wood")
	Input.action_press("move_forward")
	var wood_ok := false
	for i in 90:
		await physics_frame
		if player.FOOTSTEP_SURFACES["wood"].has(player._steps_player.stream):
			wood_ok = true
	Input.action_release("move_forward")
	_check("o passo sai da lista de madeira", wood_ok)

	print("\n== eco ==")
	var reverb_on := func() -> bool:
		for i in AudioServer.get_bus_effect_count(bus):
			if AudioServer.get_bus_effect(bus, i) is AudioEffectReverb:
				return AudioServer.is_bus_effect_enabled(bus, i)
		return false
	player.set_indoors(true)
	_check("set_indoors(true) liga o eco", reverb_on.call())
	player.set_indoors(false)
	_check("set_indoors(false) desliga o eco", not reverb_on.call())

	print("\n== o chão de fora: concreto na rua, grama no campo ==")
	player.teleport_to(city.get_node("Player").global_transform)
	# A rua em volta da praça e, logo depois dela, o campo (28.3).
	for place: Array in [["na rua", 19.0, "concrete"], ["no campo", 40.0, "grass"]]:
		player.global_position = Vector3(0.0, 0.5, place[1])
		player.velocity = Vector3.ZERO
		for i in 30:
			await physics_frame
		_check("%s a superfície é \"%s\" (%s)" % [place[0], place[2], player.get_surface()], player.get_surface() == place[2])

	print("\n== chão de neve (15.6) ==")
	_check("a neve tem passos próprios", player.FOOTSTEP_SURFACES.has("snow")
			and player.FOOTSTEP_SURFACES["snow"].size() == player.FOOTSTEP_SURFACES["concrete"].size())
	# Um chão com a marca "snow", longe da cidade (como o setor coberto do bioma).
	var snow := StaticBody3D.new()
	snow.set_meta("footstep", "snow")
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(40.0, 0.02, 40.0)
	snow.add_child(shape)
	snow.position = Vector3(3000.0, 0.01, 0.0)
	city.add_child(snow)
	player.global_position = Vector3(3000.0, 0.5, 0.0)
	player.velocity = Vector3.ZERO
	for i in 30:
		await physics_frame
	_check("na neve a superfície é \"snow\"", player.get_surface() == "snow")
	Input.action_press("move_forward")
	var snow_ok := false
	for i in 90:
		await physics_frame
		if player.FOOTSTEP_SURFACES["snow"].has(player._steps_player.stream):
			snow_ok = true
	Input.action_release("move_forward")
	_check("o passo sai da lista de neve", snow_ok)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
