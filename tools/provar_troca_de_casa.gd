extends SceneTree
## Prova COM JANELA da troca de casa (Fase 24.1): abre em casa, sai andando, vai
## à praça e troca o tema 4 vezes. O defeito da Godot 4.7.2 ("indexing did not
## unpair geometries from light" e queda) só aparece com janela e só abrindo em
## casa; a bateria (sem janela) não vê. Este script não enxerga o log da Godot
## nem a queda: quem julga é tools/provar_troca_de_casa.sh.
## Roda sempre às 22h do hub (Fase 24.2): as luzes da praça (a torre do relógio)
## só acendem no escuro, e luz apagada não acusa nada. De dia, a prova passava
## com o defeito lá. Sem nenhuma luz da praça acesa, ela sai com erro.
## Na praça há amigos inventados (Fase 27.1), com corpo e sombra: a cada troca, metade deles
## está sumindo e a outra metade aparecendo, junto das luzes.
## Uso: bash tools/provar_troca_de_casa.sh

const TROCAS := 4
const HORA := 22.0
const AMIGOS := 12


func say(s: String) -> void:
	printerr("[PROVA] " + s)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var app := root.get_node("AppConfig")
	app.set_quality("alta")
	app.set_sky("sky3d")
	app.set_home_theme("loft")
	load("res://tests/quiet_friends.gd").install(root)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	root.get_node("GameLauncher")._poll_timer.paused = true
	# Pelo hour_offset: o relógio do hub desfaz um apply_hour no passo seguinte.
	city._day_night.hour_offset = HORA - float(city._day_night.current_hour())
	city._day_night.update_now()
	var home: Node3D = city.get_home()
	var player: Node3D = city.get_node("Player")
	_set_friends(1)
	for i in 30:
		await process_frame
	for turn in TROCAS:
		# Começa DENTRO da casa e sai andando pela porta (é o que reproduz).
		var inside: Vector3 = home.to_global(Vector3(home.DOOR_X, 0.1, home.ROOM_SIZE.z / 2.0 - 1.6))
		player.teleport_to(Transform3D(home.global_basis * Basis(Vector3.UP, PI), inside))
		for i in 30:
			await physics_frame
		var was: bool = player.is_indoors()
		Input.action_press("move_forward")
		for i in 600:  # folga: quem decide é sair da casa
			await physics_frame
			if not player.is_indoors():
				break
		Input.action_release("move_forward")
		for i in 10:
			await process_frame
		player.teleport_to(Transform3D(Basis.IDENTITY, city.PLAYER_SPAWN))
		for i in 10:
			await process_frame
		_set_friends(turn % 2)
		for i in 10:
			await process_frame
		var next := "cabana" if home.get_profile().id == "loft" else "loft"
		say("troca %d: dentro %s -> %s; vai para %s" % [turn + 1, was, player.is_indoors(), next])
		app.set_home_theme(next)
		for i in 40:
			await process_frame
	# Conta no fim: vale para as 4 trocas, porque a hora não volta para o dia.
	var lit := 0
	for light: Light3D in city.get_node("ClockTower").get_night_lights():
		if light.is_visible_in_tree():
			lit += 1
	var bodies := get_nodes_in_group(&"friend_npc").filter(func(npc: Node) -> bool: return npc.get_alpha() > 0.0)
	say("amigos na praça: %d" % bodies.size())
	if bodies.is_empty():
		say("sem amigo na praça, a prova não confere os corpos")
		quit(1)
		return
	say("hora do hub: %.1f; luzes da praça acesas: %d" % [city._day_night.current_hour(), lit])
	if lit == 0:
		say("sem luz da praça acesa, a prova não confere nada")
		quit(1)
		return
	say("FIM SEM CAIR")
	quit()


## Metade dos amigos inventados online: os pares ou os ímpares.
func _set_friends(half: int) -> void:
	var online: Array[SteamFriend] = []
	for i in range(half, AMIGOS, 2):
		var friend := SteamFriend.new()
		friend.steam_id = "765611900000%05d" % (500 + i)
		friend.name = "Amigo %d" % i
		friend.status = SteamFriend.Status.ONLINE
		online.append(friend)
	root.get_node("FriendsService")._set_friends(online)
