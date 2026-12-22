extends SceneTree
## Prova COM JANELA da troca de casa (Fase 24.1): abre em casa, sai andando, vai
## à praça e troca o tema 4 vezes. O defeito da Godot 4.7.2 ("indexing did not
## unpair geometries from light" e queda) só aparece com janela e só abrindo em
## casa; a bateria (sem janela) não vê. Este script não enxerga o log da Godot
## nem a queda: quem julga é tools/provar_troca_de_casa.sh.
## Uso: bash tools/provar_troca_de_casa.sh

const TROCAS := 4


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
	city._day_night.apply_hour(14.8)
	var home: Node3D = city.get_home()
	var player: Node3D = city.get_node("Player")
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
		for i in 90:
			await physics_frame
			if not player.is_indoors():
				break
		Input.action_release("move_forward")
		for i in 10:
			await process_frame
		player.teleport_to(Transform3D(Basis.IDENTITY, city.PLAYER_SPAWN))
		for i in 10:
			await process_frame
		var next := "cabana" if home.get_profile().id == "loft" else "loft"
		say("troca %d: dentro %s -> %s; vai para %s" % [turn + 1, was, player.is_indoors(), next])
		app.set_home_theme(next)
		for i in 40:
			await process_frame
	say("FIM SEM CAIR")
	quit()
