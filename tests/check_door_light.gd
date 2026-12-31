extends SceneTree
## Teste da luz da porta (Fase 27.12): uma luz só, na porta do prédio da grade mais perto do
## jogador, e só à noite.

const FAR := Vector3(0.0, 0.0, 200.0)

var failures := 0
var light: Node3D
var player: Node3D


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	load("res://tests/fake_library.gd").install(root, 0, false, true)
	var stage := Node3D.new()
	root.add_child(stage)
	player = Node3D.new()
	player.add_to_group("player")
	stage.add_child(player)
	player.global_position = FAR
	# Dois prédios lado a lado, o segundo virado para o outro lado.
	var first := _shell("res://worlds/city/city_building.gd", 1, "esportes")
	var second := _shell("res://worlds/city/city_building.gd", 2, "acao")
	stage.add_child(first)
	stage.add_child(second)
	second.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(30.0, 0.0, 0.0))
	light = load("res://worlds/city/door_light.gd").new()
	stage.add_child(light)
	light.set_process(false)

	light.set_night(0.0)
	player.global_position = _front(first)
	_check("de dia ela fica apagada e nem procura", not light.visible and not light.is_processing())
	light.set_night(1.0)
	_check("à noite ela procura", light.is_processing())
	light.set_process(false)
	_pass(2.0)
	_check("à noite, na frente do primeiro: acesa na porta dele", light.visible and _is_at(first))
	_check("luz quente e sem sombra na porta (28.7)",
			not light.shadow_enabled
			and light.light_color.is_equal_approx(light.WARM_COLOR)
			and light.light_color.r > light.light_color.g
			and light.light_color.g > light.light_color.b)

	# A outra porta: ela apaga antes de mudar, e nunca pula acesa.
	player.global_position = _front(second)
	var jumped := false
	var dark := false
	for i in 120:
		var before := light.global_position
		var energy: float = light.light_energy
		light._process(1.0 / 60.0)
		jumped = jumped or (energy > 0.0 and light.light_energy > 0.0 and before.distance_to(light.global_position) > 0.01)
		dark = dark or not light.visible
	_check("na frente do segundo: ela mudou de porta, e apagou antes", _is_at(second) and light.visible and dark and not jumped)
	_check("continua quente e sem sombra em outro bairro",
			not light.shadow_enabled and light.light_color.is_equal_approx(light.WARM_COLOR))
	_check("ela fica na frente da fachada, e não dentro do prédio",
			(second.portal.global_transform.affine_inverse() * light.global_position).z > 1.0)

	player.global_position = FAR
	_pass(2.0)
	_check("longe de tudo, apaga", not light.visible)
	player.global_position = _front(second)
	_pass(2.0)
	second.free()
	_pass(2.0)
	_check("o prédio saiu da cidade: apaga, sem erro", not light.visible)

	# A vila e os arcos não usam: lá as portas têm luz própria.
	var arch := _shell("res://components/portal_shell/arch_shell.gd", 3, "cartas")
	stage.add_child(arch)
	arch.global_position = Vector3(60.0, 0.0, 0.0)
	player.global_position = _front(arch)
	_pass(2.0)
	_check("num portal que não é prédio da grade, ela não acende", not light.visible)

	stage.free()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


func _shell(path: String, app_id: int, category: String) -> Node3D:
	var shell: Node3D = load(path).new()
	var game := SteamGame.new()
	game.app_id = 9100000 + app_id
	game.name = "Jogo Falso %d" % app_id
	shell.game = game
	shell.category_id = category
	shell.size = Vector3(10.0, 14.0, 10.0)
	return shell


func _front(shell: Node3D) -> Vector3:
	return shell.portal.global_transform * Vector3(0.0, 0.0, 4.0)


func _is_at(shell: Node3D) -> bool:
	return Vector2(light.global_position.x - shell.portal.global_position.x,
			light.global_position.z - shell.portal.global_position.z).length() < 3.0


func _pass(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		light._process(1.0 / 60.0)


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
