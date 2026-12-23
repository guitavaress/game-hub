extends SceneTree
## Filma o corpo do jogador em cada situação (Fase 24.14), pelo Movie Maker da Godot.
## Serve para a fase e para a `main`: usa só as ações do jogador (as do project.godot), a
## câmera e o que existe nos dois. O que é só da fase (gestos, espelho, elevador, amigos que
## acenam) é perguntado com has_method, e a cena é pulada quando não existe.
##
## Rode COM JANELA, no ambiente da bateria (amigos falsos, user:// só dela), na fila da Godot.
## Com --headless a Godot cai, e sem --fixed-fps o filme sai com o tempo errado:
##
##   bash tools/godot_da_bateria.sh --path . --resolution 1280x720 --fixed-fps 60 \
##       --write-movie <pasta>/<lote>.avi -s tools/filmar_corpo.gd -- <lote>
##
## Os lotes (cada um é uma Godot, porque o tema da casa muda no começo):
##   rua      praça: andar e parar, virar parado, curva, correr e frear, de lado, de ré,
##            olhar em volta (3ª e 1ª pessoa)
##   guia     a passagem da praça para a rua e de volta (a placa de 4 cm da calçada)
##   casa     o espelho, a porta da casa por dentro e por fora, o elevador (loft)
##   cabana   a escada da cabana (subir e descer) e a trilha da montanha
##   gestos   os seis gestos (3ª pessoa), e dois corpos na mesma dança
##   praca    a roda de amigos da praça: quem chega por fora e a roda vista de longe
##
## Cada cena escreve "CENA <nome> <quadro de> <quadro até>" no log: o recorte em .mp4 e as
## folhas ficam fora do repositório, lendo esse log. Os nomes começam com 1p_ (primeira
## pessoa), 3p_ (câmera atrás/ao lado) ou lado_ (câmera parada ao lado).

const FPS: int = 60
const HOUR: float = 14.0
## As ações do jogador que a ferramenta solta a cada cena.
const ACTIONS: Array[String] = ["move_forward", "move_back", "move_left", "move_right", "sprint", "jump"]
## Os nomes dos amigos falsos da praça (o id de cada um é feito no código, em _fake_friends).
const FRIEND_NAMES: Array[String] = ["Ana", "Beto", "Caio", "Duda", "Edu", "Fabi", "Gabi", "Hugo"]

var city: Node
var player: CharacterBody3D
var home: Node3D
var config: Node
var eye: Camera3D
var cam: Camera3D
var frame: int = 0
## "seguir": a câmera anda com o jogador (no lugar `side`, no espaço dele); "fixa": parada em
## `fixed_pos`, olhando o jogador (ou `fixed_look`, se houver).
var follow: bool = true
var side: Vector3 = Vector3(2.6, 1.1, -0.6)
var fixed_pos: Vector3 = Vector3.ZERO
var fixed_look: Variant = null
var look_height: float = 0.85


func _initialize() -> void:
	_go()


func _go() -> void:
	await process_frame
	process_frame.connect(func() -> void: frame += 1)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var lote: String = args[0] if args.size() > 0 else "rua"
	config = root.get_node("AppConfig")
	config.set_view("first")
	load("res://tests/quiet_friends.gd").install(root)
	if lote == "cabana":
		config.set_home_theme("cabana")
	city = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	var director: Node = city.get_node_or_null("WeatherDirector")
	if director != null:
		director.call("force", "limpo")
	player = city.get_node("Player")
	var dn: Node = city.get("_day_night")
	dn.set("hour_offset", HOUR - float(dn.call("current_hour")))
	dn.call("update_now")
	(player.get_hud() as CanvasLayer).visible = false
	home = city.get_home()
	eye = player.get_node("Head/Camera3D")
	cam = Camera3D.new()
	cam.cull_mask = eye.cull_mask
	cam.fov = 50.0
	root.add_child(cam)
	process_frame.connect(_follow)
	var start: Transform3D = player.global_transform
	print("INICIO lote ", lote, " praça ", start.origin, " frente ", -start.basis.z)
	# Um trecho livre da praça, andando para o oeste, sem a fonte na frente.
	var free_run := Transform3D(Basis(Vector3.UP, -PI / 2.0), start.origin + Vector3(-7.0, 0.0, 1.5))
	match lote:
		"rua":
			await _lote_rua(free_run)
		"guia":
			await _lote_guia(start)
		"casa":
			await _lote_casa()
		"cabana":
			await _lote_cabana()
		"gestos":
			await _lote_gestos(free_run)
		"praca":
			await _lote_praca(start)
		_:
			print("LOTE desconhecido: ", lote)
	config.set_view("first")
	quit()


# --- Os lotes -------------------------------------------------------------------------

func _lote_rua(spot: Transform3D) -> void:
	player.set_indoors(false)
	_third()
	await _wait(1.0)
	await _scene("3p_andar_parar", spot, func(t: float) -> void: _keys(["move_forward"] if t > 0.4 and t < 1.7 else []), 3.4)
	await _scene("3p_correr_frear", spot, func(t: float) -> void: _keys(["move_forward", "sprint"] if t > 0.4 and t < 1.5 else []), 3.0)
	await _scene("3p_curva", spot, func(t: float) -> void:
		_keys(["move_forward"] if t < 2.8 else [])
		if t < 2.8:
			player.rotation.y += 1.6 / 60.0, 3.6)
	side = Vector3(0.9, 1.2, -2.6)
	await _scene("3p_de_lado", spot, func(t: float) -> void:
		_keys(["move_right"] if t > 0.3 and t < 1.4 else ["move_left"] if t > 1.6 and t < 2.7 else []), 3.6)
	side = Vector3(2.4, 1.1, -1.2)
	await _scene("3p_de_re", spot, func(t: float) -> void: _keys(["move_back"] if t > 0.3 and t < 1.8 else []), 3.0)
	side = Vector3(2.6, 1.1, -0.6)
	follow = false
	fixed_pos = spot * Vector3(1.8, 1.3, -2.8)
	await _scene("3p_virar_parado", spot, func(t: float) -> void:
		_keys([])
		if t > 0.4 and t < 0.75:
			player.rotation.y += deg_to_rad(45.0) / 21.0
		if t > 1.4 and t < 1.75:
			player.rotation.y += deg_to_rad(75.0) / 21.0, 3.2)
	var look := func(t: float) -> void:
		_keys(["move_forward"] if t > 3.6 and t < 4.6 else [])
		player.rotation.y = spot.basis.get_euler().y + deg_to_rad(50.0) * sin(clampf(t - 0.3, 0.0, 1.6) / 1.6 * TAU)
		player.get_node("Head").rotation.x = deg_to_rad(35.0) * sin(clampf(t - 2.0, 0.0, 1.4) / 1.4 * TAU)
	fixed_pos = spot * Vector3(3.2, 1.5, -0.6)
	cam.fov = 42.0
	look_height = 1.35
	await _scene("3p_olhar_em_volta", spot, look, 5.2)
	follow = true
	look_height = 0.85
	cam.fov = 50.0
	# A primeira pessoa: o que o dono vê andando.
	_first()
	await _wait(0.6)
	await _scene("1p_andar_parar", spot, func(t: float) -> void: _keys(["move_forward"] if t > 0.4 and t < 2.0 else []), 3.4, -10.0)
	await _scene("1p_correr_frear", spot, func(t: float) -> void: _keys(["move_forward", "sprint"] if t > 0.4 and t < 1.5 else []), 3.0, -12.0)
	await _scene("1p_olhar_em_volta", spot, look, 5.2)
	await _scene("1p_virar_parado", spot, func(t: float) -> void:
		_keys([])
		if t > 0.4 and t < 0.75:
			player.rotation.y += deg_to_rad(45.0) / 21.0
		if t > 1.4 and t < 1.75:
			player.rotation.y += deg_to_rad(75.0) / 21.0, 3.2, -55.0)


func _lote_guia(start: Transform3D) -> void:
	# A cidade não tem guia alta: a calçada e a praça são placas de 4 cm que só os pés veem, e o
	# jogador (cápsula) não sobe um degrau seco de 12 cm (testado: trava na quina). A "guia da
	# calçada" que dá para filmar é a passagem da praça para a rua e de volta.
	player.set_indoors(false)
	var west := Transform3D(Basis(Vector3.UP, PI), start.origin + Vector3(2.0, 0.0, 0.0))
	var east := Transform3D(Basis.IDENTITY, start.origin + Vector3(2.0, 0.0, 14.0))
	_third()
	side = Vector3(2.8, 1.2, -0.8)
	await _wait(1.0)
	await _scene("3p_calcada_para_rua", west, func(t: float) -> void: _keys(["move_forward"] if t > 0.3 and t < 5.0 else []), 5.6)
	await _scene("3p_rua_para_calcada", east, func(t: float) -> void: _keys(["move_forward"] if t > 0.3 and t < 5.0 else []), 5.6)
	_first()
	await _wait(0.6)
	await _scene("1p_calcada_para_rua", west, func(t: float) -> void: _keys(["move_forward"] if t > 0.3 and t < 5.0 else []), 5.6, -25.0)


func _lote_casa() -> void:
	# O espelho (só existe na fase).
	if home.has_method("get_furniture"):
		var mirror: Node3D = home.get_furniture("espelho")
		if mirror != null:
			player.set_indoors(true, int(home.get("outside_hidden_layers")))
			var normal: Vector3 = mirror.get_normal()
			var feet: Vector3 = mirror.global_position + normal * 1.9
			feet.y = home.global_position.y + 0.05
			var spot := Transform3D(Basis.looking_at(-normal), feet)
			player.teleport_to(spot)
			_first()
			var eye_fov: float = eye.fov
			eye.fov = 45.0
			await _wait(1.0)
			await _scene("1p_espelho_andar_re", spot, func(t: float) -> void: _keys(["move_forward"] if t > 0.4 and t < 0.55 else ["move_back"] if t > 1.3 and t < 1.55 else []), 3.0, -12.0)
			await _scene("1p_espelho_de_lado", spot, func(t: float) -> void: _keys(["move_right"] if t > 0.3 and t < 0.4 else ["move_left"] if t > 1.2 and t < 1.38 else []), 3.4, -12.0)
			await _scene("1p_espelho_virar_parado", spot, func(t: float) -> void:
				_keys([])
				if t < 0.05:
					player.rotation.y = spot.basis.get_euler().y + deg_to_rad(35.0)
				if t > 0.4 and t < 1.0:
					player.rotation.y -= deg_to_rad(70.0) / 36.0, 3.0, -12.0)
			await _scene("1p_espelho_olhar_em_volta", spot, func(t: float) -> void:
				_keys([])
				player.rotation.y = spot.basis.get_euler().y + deg_to_rad(35.0) * sin(clampf(t - 0.3, 0.0, 2.0) / 2.0 * TAU)
				player.get_node("Head").rotation.x = deg_to_rad(-5.0 + 22.0 * sin(clampf(t - 2.4, 0.0, 1.6) / 1.6 * TAU)), 4.3, -5.0)
			eye.fov = eye_fov
		else:
			print("PULEI espelho: a casa não tem espelho")
	else:
		print("PULEI espelho: sem get_furniture")
	# A porta da casa, por dentro e por fora: na 1ª pessoa e de uma câmera parada ao lado
	# (a câmera de trás cairia dentro da parede do vão).
	var line: float = 3.65
	var hidden: int = int(home.get("outside_hidden_layers"))
	for view: String in ["first", "lado"]:
		for inside: bool in [true, false]:
			if view == "lado" and not inside:
				continue  # o patamar do loft é estreito: a câmera cai na parede (a porta de fora, no lote cabana)
			player.set_indoors(inside, hidden if inside else 0)
			var s: float = 1.0 if inside else -1.0
			var door := home.global_transform * Transform3D(Basis(Vector3.UP, PI if inside else 0.0), Vector3(home.DOOR_X, 0.05, line - s * (2.6 if inside else 1.35)))
			if view == "first":
				_first()
			else:
				_side(home.global_transform * Vector3(home.DOOR_X - 1.9, 1.5, line - s * 1.7),
						home.global_transform * Vector3(home.DOOR_X + 0.2, 1.15, line - s * 0.4), 60.0)
			await _wait(1.2)
			var tag: String = ("1p" if view == "first" else "lado") + "_porta_" + ("dentro" if inside else "fora")
			await _scene(tag, door, func(t: float) -> void: _keys(["move_forward"] if t > 0.3 and t < (2.2 if inside else 1.7) else []), 3.2 if inside else 2.6, -7.0)
	# O elevador da torre (loft).
	var tower: Node = city.get_home_tower() if city.has_method("get_home_tower") else null
	if tower != null and tower.has_method("get_elevator") and tower.get_elevator() != null and tower.get_elevator().has_method("get_cab"):
		var cab: Node3D = tower.get_elevator().get_cab(0)
		for view: String in ["first", "lado"]:
			player.set_indoors(false)
			var spot := cab.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 3.2))
			if view == "first":
				_first()
			else:
				_side(cab.global_transform * Vector3(0.7, 1.75, -0.7), cab.global_transform * Vector3(-0.5, 1.1, 0.7), 75.0)
			player.teleport_to(spot)
			await _wait(1.5)
			await _scene(("1p" if view == "first" else "lado") + "_elevador", spot, func(t: float) -> void: _keys(["move_forward"] if t > 0.3 and t < 1.2 else []), 4.5, -9.0)
			await _wait(6.0)
	else:
		print("PULEI elevador: sem torre ou sem elevador")


func _lote_cabana() -> void:
	# A escada da cabana: o bico da varanda e a neve embaixo.
	var porch: Vector3 = home.to_global(Vector3(3.8, 0.05, 5.2))
	var snow: Vector3 = home.to_global(Vector3(3.8, -0.5, 7.9))
	var way: Vector3 = snow - porch
	way.y = 0.0
	way = way.normalized()
	player.set_indoors(false)
	_third()
	await _wait(1.0)
	side = Vector3(2.8, 1.2, -0.4)
	await _scene("3p_escada_descer", Transform3D(Basis.looking_at(way), porch), func(t: float) -> void: _keys(["move_forward"] if t > 0.3 and t < 2.2 else []), 3.4)
	side.x = -side.x  # subindo, a parede da cabana fica à direita
	await _scene("3p_escada_subir", Transform3D(Basis.looking_at(-way), snow + way * 1.0), func(t: float) -> void: _keys(["move_forward"] if t > 0.3 and t < 2.4 else []), 3.8)
	side.x = -side.x
	await _scene("3p_escada_descer_correndo", Transform3D(Basis.looking_at(way), porch), func(t: float) -> void: _keys(["move_forward", "sprint"] if t > 0.3 and t < 1.6 else []), 3.0)
	_first()
	await _wait(0.6)
	await _scene("1p_escada_descer", Transform3D(Basis.looking_at(way), porch), func(t: float) -> void: _keys(["move_forward"] if t > 0.3 and t < 1.9 else []), 2.8, -15.0)
	await _scene("1p_escada_subir", Transform3D(Basis.looking_at(-way), snow + way * 1.0), func(t: float) -> void: _keys(["move_forward"] if t > 0.3 and t < 1.9 else []), 3.2, -35.0)
	# A porta da cabana por fora (a varanda deixa a câmera ao lado ver a mão na barra).
	var door_line: float = 3.65
	var door := home.global_transform * Transform3D(Basis.IDENTITY, Vector3(home.DOOR_X, 0.05, door_line + 2.6))
	var walk := func(t: float) -> void: _keys(["move_forward"] if t > 0.3 and t < 2.4 else [])
	_side(home.global_transform * Vector3(home.DOOR_X - 2.0, 1.5, door_line + 1.9),
			home.global_transform * Vector3(home.DOOR_X + 0.1, 1.15, door_line + 0.4), 60.0)
	await _wait(1.0)
	await _scene("lado_porta_fora_cabana", door, walk, 3.4, -7.0)
	_first()
	await _wait(0.6)
	await _scene("1p_porta_fora_cabana", door, walk, 3.4, -7.0)
	# A trilha da montanha (a rampa): o jogador anda e vira para o próximo ponto.
	var trail: Node = null
	for candidate: Node in get_nodes_in_group(&"mountain_trail"):
		if city.is_ancestor_of(candidate) and candidate.has_method("trail_world_points"):
			trail = candidate
			break
	if trail == null:
		print("PULEI trilha: sem montanha")
		return
	var path: PackedVector3Array = trail.call("trail_world_points")
	if path.size() < 3:
		print("PULEI trilha: poucos pontos")
		return
	# Começa onde ela já sobe: junto do portão o chão é plano.
	var foot: int = 0
	while foot < path.size() - 3 and path[foot].y < path[0].y + 1.0:
		foot += 1
	var first_leg: Vector3 = path[foot + 1] - path[foot]
	first_leg.y = 0.0
	var begin := Transform3D(Basis.looking_at(first_leg.normalized()), path[foot] + Vector3.UP * 0.1)
	var next: Array[int] = [foot + 1]
	var steer := func(t: float) -> void:
		_keys(["move_forward"])
		if t <= 0.0:
			next[0] = foot + 1
		while next[0] < path.size() - 1 and Vector2(player.global_position.x - path[next[0]].x, player.global_position.z - path[next[0]].z).length() < 1.2:
			next[0] += 1
		var aim: Vector3 = path[next[0]] - player.global_position
		var want: float = atan2(-aim.x, -aim.z)
		player.rotation.y = lerp_angle(player.rotation.y, want, 0.12)
	_third()
	await _wait(0.6)
	side = Vector3(2.4, 1.3, 0.8)
	await _scene("3p_trilha_subir", begin, steer, 8.0)
	_first()
	await _wait(0.6)
	await _scene("1p_trilha_subir", begin, steer, 8.0, -14.0)


func _lote_gestos(spot: Transform3D) -> void:
	player.set_indoors(false)
	var body: Node = player.get("_avatar") as Node
	if body == null or not body.has_method("play_gesture"):
		print("PULEI gestos: o corpo não faz gestos")
		return
	_third()
	side = Vector3(0.7, 1.3, -2.9)
	await _wait(1.0)
	var table: Array = [["1_acenar", 1, 3.6], ["2_apontar", 2, 4.0], ["3_danca1", 3, 6.0], ["4_danca2", 4, 6.0], ["5_comemorar", 5, 4.0], ["6_sentar", 6, 5.0]]
	for g: Array in table:
		await _scene("3p_gesto_" + String(g[0]), spot, func(t: float) -> void:
			_keys([])
			if t > 0.5 and t < 0.55:
				body.call("play_gesture", int(g[1]))
			if g[1] == 3 or g[1] == 4 or g[1] == 6:
				if t > float(g[2]) - 1.3 and t < float(g[2]) - 1.25:
					body.call("play_gesture", 0)
			, float(g[2]))
		body.call("play_gesture", 0)
	# A mesma dança vista na 1ª pessoa, e dois corpos na mesma dança (o outro é um avatar de rede).
	_first()
	await _wait(0.6)
	await _scene("1p_gesto_3_danca1", spot, func(t: float) -> void:
		_keys([])
		if t > 0.5 and t < 0.55:
			body.call("play_gesture", 3), 5.0, -35.0)
	body.call("play_gesture", 0)
	var remote_script: Script = load("res://components/remote_avatar/remote_avatar.gd")
	if remote_script == null:
		return
	var other: Node3D = remote_script.new()
	root.add_child(other)
	other.call("setup", {})
	var other_spot: Vector3 = spot * Vector3(2.0, 0.0, 0.0)
	_third()
	side = Vector3(1.0, 1.4, -4.6)
	var pushed := [0]
	var feed := func() -> void:
		other.call("push_pose", {"p": other_spot, "y": spot.basis.get_euler().y, "v": 0.0, "f": true, "g": pushed[0]})
	process_frame.connect(feed)
	for g: int in [3, 4]:
		await _scene("3p_dois_na_danca_%d" % (g - 2), spot, func(t: float) -> void:
			_keys([])
			if t > 0.5 and t < 0.55:
				body.call("play_gesture", g)
			if t > 1.7 and t < 1.75:
				pushed[0] = g, 6.0)
		body.call("play_gesture", 0)
		pushed[0] = 0
		await _wait(1.0)
	process_frame.disconnect(feed)


func _lote_praca(start: Transform3D) -> void:
	var friends_service: Node = root.get_node("FriendsService")
	var typed: Array[SteamFriend] = []
	typed.assign(friends_service.parse_players(JSON.parse_string(_fake_friends())))
	friends_service._set_friends(typed)
	for i in 30:
		await process_frame
	player.set_indoors(false)
	# Chega por fora: de longe, a pé, até a roda, vindo do sul.
	var from := Transform3D(Basis.looking_at(Vector3.FORWARD), Vector3(0.0, start.origin.y, 14.0))
	_third()
	side = Vector3(2.8, 1.5, 1.4)
	await _wait(1.0)
	await _scene("3p_praca_chega_por_fora", from, func(t: float) -> void: _keys(["move_forward"] if t > 0.4 and t < 4.4 else []), 8.0)
	_first()
	await _wait(0.6)
	await _scene("1p_praca_chega_por_fora", from, func(t: float) -> void: _keys(["move_forward"] if t > 0.4 and t < 3.6 else []), 8.0, -4.0)
	# A roda vista de longe, com o jogador entrando nela.
	_side(Vector3(5.0, start.origin.y + 1.7, 11.5), Vector3(0.0, start.origin.y + 1.2, 4.0), 50.0)
	await _wait(1.0)
	await _scene("lado_praca_roda_de_amigos", from, func(t: float) -> void: _keys(["move_forward"] if t > 0.4 and t < 5.0 else []), 9.0)


## O JSON de perfis (formato da Steam) com os amigos falsos, todos online e fora de jogo.
func _fake_friends() -> String:
	var players: Array = []
	for i in FRIEND_NAMES.size():
		players.append({"steamid": str(1000 + i), "personaname": FRIEND_NAMES[i], "personastate": 1})
	return JSON.stringify({"response": {"players": players}})


# --- Câmera e entrada -----------------------------------------------------------------

func _third() -> void:
	config.set_view("third")
	follow = true
	cam.cull_mask = eye.cull_mask
	cam.make_current()


## Uma câmera parada em `at`, olhando `target`, que também vê o que o corpo esconde de si.
func _side(at: Vector3, target: Vector3, fov: float) -> void:
	config.set_view("third")  # o corpo na 1ª pessoa não tem cabeça: a câmera de fora filma a 3ª
	follow = false
	fixed_pos = at
	fixed_look = target
	cam.fov = fov
	cam.cull_mask = eye.cull_mask | 0xFFFFF
	cam.make_current()


func _first() -> void:
	follow = true
	cam.fov = 50.0
	config.set_view("first")
	eye.make_current()


func _follow() -> void:
	if player == null or not cam.current:
		return
	if follow:
		cam.global_position = player.global_position + player.global_basis * side
	else:
		cam.global_position = fixed_pos
	var target: Vector3 = fixed_look if fixed_look != null and not follow else player.global_position + Vector3.UP * look_height
	cam.look_at(target)


func _wait(seconds: float) -> void:
	for i in int(seconds * FPS):
		await process_frame


func _keys(on: Array) -> void:
	for a: String in ACTIONS:
		if a in on:
			if not Input.is_action_pressed(a):
				Input.action_press(a)
		elif Input.is_action_pressed(a):
			Input.action_release(a)


## Uma cena: põe o jogador no ponto, deixa assentar 0,4 s, roda `drive(t)` a cada quadro por
## `seconds` e escreve a linha CENA com o quadro de começo e de fim.
func _scene(scene_name: String, spot: Transform3D, drive: Callable, seconds: float, pitch: float = 0.0) -> void:
	_keys([])
	player.teleport_to(spot)
	player.get_node("Head").rotation.x = deg_to_rad(pitch)
	await _wait(0.4)
	var from: int = frame
	for i in int(seconds * FPS):
		drive.call(i / float(FPS))
		await process_frame
	_keys([])
	print("CENA %s %d %d" % [scene_name, from, frame])
	print("  %s: de %s até %s" % [scene_name, spot.origin, player.global_position])
