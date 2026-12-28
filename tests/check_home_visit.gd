extends SceneTree
## Teste da casa que recebe visita (Fase 21.5): o HomeVisit liga a casa ao
## encontro. Monta duas casas soltas (sem a cidade), cada uma ligada a uma
## MeetingSession (quem convida e quem visita), por 127.0.0.1, numa porta livre.
## Confere:
##   - sem encontro, a casa publica a própria sala no Meeting (o autoload);
##   - quem convida publica a sala (tema, disposição e cores, só textos);
##   - o visitante aparece na sala de quem convida (e quem convida, na do
##     visitante), com as cores dele, na pose relativa à sala, nas camadas do
##     interior e do reflexo (o espelho vê);
##   - a placa da porta mostra o estado, sem endereço nem código;
##   - a sala de quem visita troca para a de quem convida e volta ao sair;
##   - room_changed em rajada veste a casa uma vez só por quadro;
##   - nome fora do catálogo e cor fora do "#rrggbb" são ignorados;
##   - o gesto (Fase 24.12): o jogador dança na casa dele, e a casa da visita o vê dançar;
##     a visita que dança perto entra no compasso dele, e quem chega depois já vê a dança;
##     na 1ª pessoa, sentado no chão de costas para a parede ou para a cama, a visita o vê ali;
##   - a plaquinha (Fase 25.9): "Visita" para quem não se conhece; o nome e a foto da lista da
##     Steam para o amigo, também com a lista e a foto chegando depois; a opção a esconde; o
##     espelho não a mostra; nenhum nó leva o SteamID no nome;
##   - a troca de avatar (Fase 25.9.1): o corpo muda no lugar, dos dois lados, sem trocar o
##     visitante; e o jogador de visita abre o Provador do espelho da casa vestida;
##   - o config.cfg não muda.
## Guarda o config.cfg no começo e devolve no fim. Nenhum endereço ou código é impresso.

const Session := preload("res://autoload/meeting/meeting_session.gd")
const CONFIG := "user://config.cfg"
## As camadas do interior (20) e do reflexo (19). A Home e o HomeVisit usam
## autoloads e não podem ser citados pelo nome aqui (tests/README.md).
const INTERIOR_MASK := 1 << 19
const REFLECTION_MASK := 1 << 18
const LOCAL := "127.0.0.1"
## SteamIDs falsos.
const ID_HOST := "76561190000000001"
const ID_GUEST := "76561190000000002"
const AVATAR_A := {"version": 1, "body": "human", "colors": {"skin": "#c68e64", "eyes": "#2b1d14", "hair": "#3b2a20", "shirt": "#aa0000", "pants": "#2f3b52"}}
const AVATAR_B := {"version": 1, "body": "human", "colors": {"skin": "#c68e64", "eyes": "#2b1d14", "hair": "#3b2a20", "shirt": "#00aa00", "pants": "#2f3b52"}}
## A "casa de quem convida" (no lugar do config.cfg dele).
const HOST_CHOICES := {"theme": "cabana", "layout": "espelhada", "wall": "#336699", "neon": "#ff00aa"}
## As poses fixas de cada um (relativas à sala).
const HOST_POSE := {"p": Vector3(1.5, 0.0, -1.0), "y": 0.5, "v": 2.0, "f": true, "g": 0}
const GUEST_POSE := {"p": Vector3(-2.0, 0.0, 1.0), "y": -1.0, "v": 0.0, "f": true, "g": 0}

var failures := 0
var _sessions: Array = []
var _visit_script: GDScript


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_visit_script = load("res://worlds/home/home_visit.gd")
	var app := root.get_node("AppConfig")
	load("res://tests/quiet_friends.gd").install(root)
	var had_config := FileAccess.file_exists(CONFIG)
	var backup := FileAccess.get_file_as_bytes(CONFIG) if had_config else PackedByteArray()
	for setter in ["set_home_theme", "set_home_layout", "set_home_wall_color", "set_home_neon_color"]:
		app.call(setter, "")
	root.get_node("AppConfig").set_view("first")  # quem senta no chão só recua na 1ª pessoa
	var config_before := FileAccess.get_file_as_bytes(CONFIG)

	print("== montagem ==")
	var host_home: Node3D = load("res://worlds/home/home.gd").new()
	host_home.position = Vector3(200.0, 0.0, 0.0)
	var guest_home: Node3D = load("res://worlds/home/home.gd").new()
	# Girada: a pose é relativa à sala, e a conta tem de valer assim também.
	guest_home.position = Vector3(-200.0, 0.0, 50.0)
	guest_home.rotation.y = 0.4
	root.add_child(host_home)
	root.add_child(guest_home)
	await process_frame
	var host_visit: Node3D = host_home.get_visit()
	var guest_visit: Node3D = guest_home.get_visit()
	_check("a casa tem a visita, na origem dela", host_visit != null and host_visit.get_parent() == host_home
			and host_visit.transform.is_equal_approx(Transform3D.IDENTITY))
	_check("sem encontro, a casa publica a sala no Meeting", root.get_node("Meeting").get_room().get("theme") == "loft")
	_check("sem encontro, a placa fica vazia", guest_home.get_door_status() == "")

	host_home.set_choices(HOST_CHOICES)
	var host = _new_session()
	var guest = _new_session()
	host_visit.use_meeting(host)
	guest_visit.use_meeting(guest)
	host_visit.pose_source = func() -> Dictionary: return HOST_POSE
	guest_visit.pose_source = func() -> Dictionary: return GUEST_POSE
	await _pump(func() -> bool: return true)
	_check("quem visita começa com a própria sala", guest_home.get_profile().id == "loft")

	print("== abrir a casa ==")
	_check("abrir a casa dá OK", host.host(0, AVATAR_A, ID_HOST) == OK)
	await _pump(func() -> bool: return true)
	var room: Dictionary = host.get_room()
	_check("quem convida publica a sala", room == HOST_CHOICES)
	_check("a sala é só de textos", room.values().all(func(value: Variant) -> bool: return value is String))
	_check("a placa: casa aberta, sem visitas", host_home.get_door_status() == "Casa aberta · sem visitas")
	_check("a placa não mostra endereço nem código", _door_is_private(host_home, host))

	print("== a visita entra ==")
	guest.join("%s:%d" % [LOCAL, host.get_port()], host.get_code(), 1, AVATAR_B, ID_GUEST)
	await _pump(func() -> bool:
		return (guest.get_state() == Session.State.VISITING and host_visit.get_visitor_count() == 1
				and guest_visit.get_visitor_count() == 1 and guest_home.get_profile().id == "cabana"))
	var guest_id: int = host.get_peers()[0] if not host.get_peers().is_empty() else -1
	_check("a visita entrou", guest_id >= 2 and guest.get_state() == Session.State.VISITING)
	var visitor: Node3D = host_visit.get_visitor(guest_id)
	var host_seen: Node3D = guest_visit.get_visitor(1)
	_check("a visita aparece na sala de quem convida", visitor != null)
	_check("quem convida aparece na sala da visita", host_seen != null)
	await _pump(func() -> bool:
		return (visitor != null and host_seen != null and visitor.visible and host_seen.visible
				and visitor.position.distance_to(GUEST_POSE["p"]) < 0.01 and host_seen.position.distance_to(HOST_POSE["p"]) < 0.01))
	if visitor != null and host_seen != null:
		_check("a visita está na pose dela, relativa à sala", visitor.visible
				and visitor.global_position.distance_to(host_home.to_global(GUEST_POSE["p"])) < 0.01)
		_check("quem convida está na pose dele, na sala girada", host_seen.visible
				and host_seen.global_position.distance_to(guest_home.to_global(HOST_POSE["p"])) < 0.01)
		_check("o giro chega", is_equal_approx(visitor.rotation.y, GUEST_POSE["y"]))
		var palette: ShaderMaterial = visitor.get_body().get_palette()
		_check("a visita tem as cores dela", palette.get_shader_parameter("shirt_color") == Color("#00aa00"))
		_check("quem convida tem as cores dele", host_seen.get_body().get_palette().get_shader_parameter("shirt_color") == Color("#aa0000"))
		# A voz (21.8): cada visitante leva o alto-falante dele, na altura da boca.
		var speaker: Node3D = visitor.get_voice()
		_check("a visita leva o alto-falante da voz (na cabeça)", speaker != null
				and speaker.get_parent() == visitor and speaker.position.y > 1.4)
		_check("o alto-falante é o do Voice para essa pessoa",
				speaker != null and root.get_node("Voice").speaker_for(guest_id) == speaker)
		var layers: int = visitor.get_body().get_meshes()[0].layers
		_check("o corpo da visita fica no interior e no reflexo", layers == INTERIOR_MASK | REFLECTION_MASK)
		var mirror_camera: Camera3D = host_home.get_furniture("espelho").get_mirror_camera()
		_check("o espelho vê a visita", mirror_camera.cull_mask & layers != 0)
		_check("a visita está dentro da casa (filha da visita)", visitor.get_parent() == host_visit)
	_check("a placa de quem convida: 1 visita", host_home.get_door_status() == "Casa aberta · 1 visita")
	_check("a placa de quem visita: de visita", guest_home.get_door_status() == "De visita")
	_check("a placa não mostra endereço nem código (de visita)", _door_is_private(guest_home, host))

	_check_plates(host_home, guest_home, host, guest_id)
	await _check_dance(host_home, guest_home, host, guest)
	guest_id = host.get_peers()[0]  # ela saiu e entrou de novo

	print("== a sala de quem visita ==")
	_check("quem visita veste o tema de quem convida", guest_home.get_profile().id == "cabana")
	_check("e a disposição", guest_home.get_layout().id == "espelhada")
	_check("e as cores", guest_home.get_choices() == HOST_CHOICES)
	_check("o config.cfg não mudou (de visita)", FileAccess.get_file_as_bytes(CONFIG) == config_before)
	_check("o config.cfg continua com a escolha própria", app.get_home_theme() == "" and app.get_home_wall_color() == "")

	# Quem convida troca a casa: a visita acompanha.
	host_home.set_choices({"theme": "loft", "layout": "estante_na_entrada", "wall": "", "neon": "#00ffcc"})
	await _pump(func() -> bool: return guest_home.get_layout().id == "estante_na_entrada")
	_check("quem convida troca a casa, a visita acompanha", guest_home.get_profile().id == "loft"
			and guest_home.get_layout().id == "estante_na_entrada" and guest_home.get_choices()["neon"] == "#00ffcc")

	# Uma rajada de room_changed no mesmo quadro: a casa se veste uma vez só, com a última.
	var dressings := [0]
	guest_home.choices_changed.connect(func() -> void: dressings[0] += 1)
	for theme in ["cabana", "loft", "cabana"]:
		guest._visit_room = {"theme": theme, "layout": "padrao", "wall": "", "neon": ""}
		guest.room_changed.emit()
	await process_frame
	await process_frame
	_check("rajada de salas: veste uma vez só", dressings[0] == 1)
	_check("rajada de salas: vale a última", guest_home.get_profile().id == "cabana")

	print("== nomes fora do catálogo ==")
	var clean: Dictionary = _visit_script.clean_room({"theme": "../../etc/x", "layout": "res://profiles/homes/loft.tres",
			"wall": "red", "neon": "#12345", "extra": "x"})
	_check("tema, disposição e cores fora do catálogo são ignorados", clean.is_empty())
	clean = _visit_script.clean_room({"theme": "cabana", "layout": 7, "wall": "#A1b2C3", "neon": ""})
	_check("o que vale fica, o resto sai", clean == {"theme": "cabana", "wall": "#A1b2C3", "neon": ""})
	guest._visit_room = {"theme": "res://profiles/homes/cabana.tres", "layout": "nao_existe", "wall": "#zzzzzz", "neon": 3}
	guest.room_changed.emit()
	await process_frame
	await process_frame
	_check("sala só com nomes inválidos: a casa volta à própria", guest_home.get_profile().id == "loft"
			and guest_home.get_layout().id == "padrao" and guest_visit.get_dressed_room().is_empty())
	guest._visit_room = {"theme": "cabana", "layout": "nao_existe"}
	guest.room_changed.emit()
	await process_frame
	await process_frame
	_check("tema válido e disposição inválida: só o tema troca", guest_home.get_profile().id == "cabana"
			and guest_home.get_layout().id == "padrao")
	_check("o config.cfg não mudou (nomes inválidos)", FileAccess.get_file_as_bytes(CONFIG) == config_before)

	print("== o acabamento da visita ==")
	guest.leave()
	await _pump(func() -> bool: return host_visit.get_visitor_count() == 0)
	guest.join("%s:%d" % [LOCAL, host.get_port()], host.get_code(), 1, {"version": 2, "body": "human", "colors": AVATAR_B["colors"],
			"finish": AvatarSpec.MAX_FINISH, "walk": 0, "parts": PackedByteArray()}, ID_GUEST)
	await _pump(func() -> bool: return host_visit.get_visitor_count() == 1 and guest_visit.get_visitor_count() == 1)
	guest_id = host.get_peers()[0]
	var dressed: MeshInstance3D = host_visit.get_visitor(guest_id).get_body().get_meshes()[0]
	var plain: MeshInstance3D = guest_visit.get_visitor(1).get_body().get_meshes()[0]
	_check("quem convida vê o acabamento da visita (o Desenho)", dressed.get_surface_override_material(0) is ShaderMaterial
			and (dressed.get_surface_override_material(0) as ShaderMaterial).shader == load("res://components/avatar/avatar_finish_toon.gdshader"))
	_check("e quem não pôs nenhum fica sem", plain.get_surface_override_material(0) == null)

	print("== a troca de avatar ==")
	var before_swap: Node3D = host_visit.get_visitor(guest_id)
	var voice_before: Node3D = before_swap.get_voice()
	var plate_before: Node3D = host_visit._plates[guest_id]
	guest.set_avatar({"version": 2, "body": "cutesaurus", "colors": {}, "finish": 0, "walk": 2, "parts": PackedByteArray()})
	host.set_avatar(AVATAR_B)
	await _pump(func() -> bool:
		return (before_swap.get_body()._shown.key == "cutesaurus"
				and guest_visit.get_visitor(1).get_body().get_palette().get_shader_parameter("shirt_color") == Color("#00aa00")))
	_check("quem convida vê o corpo novo da visita", before_swap.get_body()._shown.key == "cutesaurus" and before_swap.get_body().spec.walk == 2)
	_check("e a visita vê as cores novas de quem convida",
			guest_visit.get_visitor(1).get_body().get_palette().get_shader_parameter("shirt_color") == Color("#00aa00"))
	_check("o visitante, a voz e a plaquinha são os mesmos", host_visit.get_visitor(guest_id) == before_swap
			and before_swap.get_voice() == voice_before and host_visit._plates[guest_id] == plate_before)
	_check("o corpo novo continua no interior e no reflexo", before_swap.get_body().get_meshes()[0].layers == INTERIOR_MASK | REFLECTION_MASK)
	await _check_dressing_room(guest_home, guest)

	print("== a visita sai ==")
	guest.leave()
	await _pump(func() -> bool: return host_visit.get_visitor_count() == 0 and guest_home.get_profile().id == "loft")
	_check("a visita some da sala de quem convida", host_visit.get_visitor_count() == 0 and host_visit.get_visitor(guest_id) == null)
	_check("quem convida some da sala da visita", guest_visit.get_visitor_count() == 0)
	_check("a casa de quem visitou volta a ser a dela", guest_home.get_profile().id == "loft"
			and guest_home.get_layout().id == "padrao" and guest_home.get_choices()["wall"] == ""
			and guest_visit.get_dressed_room().is_empty())
	_check("a placa de quem visitou fica vazia", guest_home.get_door_status() == "")
	_check("a placa de quem convida volta a: sem visitas", host_home.get_door_status() == "Casa aberta · sem visitas")
	_check("a casa de quem convida continua a dele", host_home.get_profile().id == "loft"
			and host_home.get_layout().id == "estante_na_entrada")
	host.leave()
	await _pump(func() -> bool: return true)
	_check("fechar a casa limpa a placa", host_home.get_door_status() == "")
	_check("a placa do mundo continua com o mundo", _world_line_survives(host_home))
	_check("o config.cfg não mudou (no fim)", FileAccess.get_file_as_bytes(CONFIG) == config_before)

	for session in _sessions:
		session.leave()
	host_home.free()
	guest_home.free()
	if had_config:
		var file := FileAccess.open(CONFIG, FileAccess.WRITE)
		file.store_buffer(backup)
		file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG))

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


## A plaquinha de cada um: o nome e a foto vêm da lista de quem olha.
func _check_plates(host_home: Node3D, guest_home: Node3D, host: Variant, guest_id: int) -> void:
	print("== a plaquinha ==")
	var service := root.get_node("FriendsService")
	var app := root.get_node("AppConfig")
	var plate: Node3D = host_home.get_visit()._plates[guest_id]
	var other: Node3D = guest_home.get_visit()._plates[1]
	_check("sem se conhecerem: \"Visita\", sem foto", _plate_says(plate) == ["Visita", "", false] and _plate_says(other) == ["Visita", "", false])
	var friend := SteamFriend.new()
	friend.steam_id = ID_GUEST
	friend.name = "Bia Falsa"
	friend.status = SteamFriend.Status.OFFLINE  # invisível na Steam: continua tendo nome
	friend.avatar_url = "falso.jpg"
	service._friends = [friend] as Array[SteamFriend]
	service._avatar_downloads[ID_GUEST] = null  # como se a foto já estivesse baixando (nada vai à rede)
	host.set_friends(PackedStringArray([ID_GUEST]))
	_check("a lista chega: o nome aparece, ainda sem a foto", _plate_says(plate) == ["Bia Falsa", "", false])
	var photo := ImageTexture.create_from_image(Image.create_empty(64, 64, false, Image.FORMAT_RGB8))
	service._avatars[ID_GUEST] = photo
	service.avatar_ready.emit("76561190000000009", photo)
	_check("a foto de outra pessoa não mexe nela", _plate_says(plate) == ["Bia Falsa", "", false])
	service.avatar_ready.emit(ID_GUEST, photo)
	_check("a foto chega depois e entra", _plate_says(plate) == ["Bia Falsa", "", true] and plate._photo.texture == photo)
	_check("cada um vê pela própria lista: do outro lado, ainda \"Visita\"", _plate_says(other) == ["Visita", "", false])
	friend.avatar_url = "https://x/" + SteamFriend.DEFAULT_AVATAR_HASH + ".jpg"
	host_home.get_visit()._update_plate(guest_id)
	_check("quem não tem foto na Steam fica só com o nome", _plate_says(plate) == ["Bia Falsa", "", false])

	var body: Node3D = host_home.get_visit().get_visitor(guest_id).get_body()
	_check("fica acima da cabeça", plate.global_position.y > body.global_position.y + body.height)
	_check("a da visita some a 5 m (a do amigo, a 8)", plate._plate.visibility_range_end == 5.0 and plate.size.y < 0.4)
	var mirror_camera: Camera3D = host_home.get_furniture("espelho").get_mirror_camera()
	_check("o espelho não a mostra (sairia ao contrário)", mirror_camera.cull_mask & plate._plate.layers == 0)
	# Só na memória: o config.cfg não pode mudar.
	app._config.set_value("steam", "friend_plates", false)
	app.settings_changed.emit("steam", "friend_plates")
	_check("a opção das Configurações a esconde", not plate.visible and not other.visible)
	app._config.erase_section_key("steam", "friend_plates")
	app.settings_changed.emit("steam", "friend_plates")
	_check("e a traz de volta", plate.visible and other.visible)
	_check("nenhum nó leva o SteamID no nome", root.find_children("*7656119*", "", true, false).is_empty())
	host.set_friends(PackedStringArray())
	_check("fora da lista, volta a \"Visita\", sem a foto", _plate_says(plate) == ["Visita", "", false])
	service._friends = [] as Array[SteamFriend]
	service._avatars.erase(ID_GUEST)
	service._avatar_downloads.erase(ID_GUEST)


## De visita, o espelho abre o Provador: a casa é a de quem visita, só vestida com a sala do outro.
func _check_dressing_room(guest_home: Node3D, guest: Variant) -> void:
	var player: Node3D = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	var mirror: Node3D = guest_home.get_furniture("espelho")
	player.teleport_to(mirror.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 1.5)))
	player.set_indoors(true, guest_home.outside_hidden_layers)
	for i in 10:
		await process_frame
	mirror.interact(player)
	await _pump(func() -> bool: return mirror._focused)
	_check("de visita, o jogador abre o Provador na casa vestida", mirror._focused and guest.get_state() == Session.State.VISITING)
	player.leave_focus()
	await _pump(func() -> bool: return not mirror._focused)
	player.free()


func _plate_says(plate: Node3D) -> Array:
	return [plate._name_label.text, plate._state_label.text, plate._photo.visible]


## O jogador de verdade na casa de quem convida: o gesto sai dele, passa pela rede e chega ao
## corpo que a visita vê. No fim, tudo volta às poses fixas.
func _check_dance(host_home: Node3D, guest_home: Node3D, host: Variant, guest: Variant) -> void:
	print("== o gesto ==")
	var host_visit: Node3D = host_home.get_visit()
	var guest_visit: Node3D = guest_home.get_visit()
	var fixed_host: Callable = host_visit.pose_source
	var fixed_guest: Callable = guest_visit.pose_source
	var player: Node3D = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	player.teleport_to(host_home.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)))
	player.set_indoors(true, host_home.outside_hidden_layers)
	host_visit.pose_source = Callable()
	var guest_gesture := [0]
	guest_visit.pose_source = func() -> Dictionary:
		return {"p": Vector3(1.5, 0.0, 0.0), "y": 0.0, "v": 0.0, "f": true, "g": guest_gesture[0]}
	var visitor: Node3D = host_visit.get_visitor(host.get_peers()[0])
	await _pump(func() -> bool:
		return (visitor.position.distance_to(Vector3(1.5, 0.0, 0.0)) < 0.01
				and not host_visit._player_pose().is_empty() and guest_visit.get_visitor(1).position.length() < 0.2))
	var pose: Dictionary = host_visit._player_pose()
	_check("a pose do jogador leva só o número do gesto a mais", pose.keys() == ["p", "y", "v", "f", "g"]
			and typeof(pose["g"]) == TYPE_INT and pose["g"] == 0)
	await _pump(func() -> bool:
		player.play_gesture(3)  # até o corpo assentar da chegada
		return player.get_gesture() == 3)
	_check("dançando, a pose diz 3", host_visit._player_pose().get("g") == 3)
	await _pump(func() -> bool: return guest_visit.get_visitor(1).get_body().get_gesture() == 3)
	_check("a visita vê quem convida dançar", guest_visit.get_visitor(1).get_body().get_gesture() == 3)
	guest_gesture[0] = 3
	await _pump(func() -> bool: return visitor.get_body().get_gesture() == 3)
	var mine: Node3D = player.get_avatar().get_full_body()
	var apart := absf(wrapf(visitor.get_body().get_gesture_phase() - mine.get_gesture_phase(), -0.5, 0.5))
	_check("a visita dança perto do jogador, no compasso dele (a %.4f de volta)" % apart,
			visitor.get_body().get_gesture() == 3 and mine.get_gesture() == 3 and apart < 0.01)

	guest.leave()
	await _pump(func() -> bool: return host_visit.get_visitor_count() == 0 and guest_visit.get_visitor_count() == 0)
	guest.join("%s:%d" % [LOCAL, host.get_port()], host.get_code(), 1, AVATAR_B)
	await _pump(func() -> bool:
		return guest_visit.get_visitor(1) != null and guest_visit.get_visitor(1).get_body().get_gesture() == 3)
	_check("quem chega depois já vê a dança", guest_visit.get_visitor(1) != null
			and guest_visit.get_visitor(1).get_body().get_gesture() == 3)
	player.get_avatar().stop_gesture()
	await _pump(func() -> bool: return guest_visit.get_visitor(1).get_body().get_gesture() == 0)
	_check("o jogador para, e a visita o vê parar", guest_visit.get_visitor(1).get_body().get_gesture() == 0)

	await _check_sitting(player, host_home, guest_home, guest)
	player.free()
	host_visit.pose_source = fixed_host
	guest_visit.pose_source = fixed_guest
	await _pump(func() -> bool: return host_visit.get_visitor_count() == 1 and guest_home.get_profile().id == "cabana")


## Na 1ª pessoa, o corpo de quem senta no chão recua 0,66 m para trás da câmera. De costas para
## a parede ele sai da sala, e de costas para a cama cai no lugar de quem deita: a visita tem
## de ver o jogador onde ele está, e sentado no chão.
func _check_sitting(player: Node3D, host_home: Node3D, guest_home: Node3D, guest: Variant) -> void:
	print("== sentado no chão, na 1ª pessoa ==")
	var host_visit: Node3D = host_home.get_visit()
	var full: Node3D = player.get_avatar().get_full_body()
	var bed: Node3D = host_home.get_bed()
	var arrived: Array = []
	var listen := func(id: int, pose: Dictionary) -> void:
		if id == 1:
			arrived.append(pose)
	guest.peer_pose.connect(listen)
	_check("o jogador está na 1ª pessoa", player.get_avatar().get_view() == "first")
	for theme: String in ["loft", "cabana"]:
		host_home.set_choices({"theme": theme, "layout": "padrao", "wall": "", "neon": ""})
		await _pump(func() -> bool: return guest_home.get_profile().id == theme)
		# (o jogador olha para -Z: as costas ficam para o +Z dele)
		var by_wall := host_home.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, host_home.ROOM_SIZE.z / 2.0 - 0.45))
		var by_bed := bed.global_transform * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(bed._half_width() + 0.45, 0.05, bed._hips_z()))
		for place: Array in [["a parede", by_wall], ["a cama", by_bed]]:
			player.teleport_to(place[1])
			await _pump(func() -> bool:
				player.play_gesture(6)  # até o corpo assentar da chegada
				return player.get_gesture() == 6 and full.get_gestures().weight == 1.0)
			# O caso é mesmo o do defeito? O corpo recuado está fora da sala, ou no lugar da cama.
			var astray: bool = bed.amount_at(full.global_position) > 0.0 if place[0] == "a cama" \
					else host_home.to_local(full.global_position).z > host_home.ROOM_SIZE.z / 2.0
			arrived.clear()
			await _pump(func() -> bool: return arrived.size() >= 5)
			var seen: Node3D = guest_home.get_visit().get_visitor(1)
			var away: float = seen.position.distance_to(host_home.to_local(player.global_position))
			_check("%s, de costas para %s: o corpo recuado está fora do lugar, e a pose sai com o 6" % [theme, place[0]], astray
					and host_visit._player_pose().get("g") == 6 and arrived.size() >= 5 and arrived.back()["g"] == 6)
			_check("  a visita o vê sentado no chão, onde ele está (a %.1f cm)" % (away * 100.0), seen.visible and away < 0.02
					and seen.get_body().get_gesture() == 6 and seen.get_body().get_rest() == 0.0)
			player.get_avatar().stop_gesture()
	guest.peer_pose.disconnect(listen)
	# No provador, o corpo está solto do jogador: aí vale o lugar do corpo, e não os pés.
	var stand := host_home.global_transform * Transform3D(Basis.IDENTITY, Vector3(1.0, 0.0, 1.0))
	player.get_avatar().hold_pose(stand)
	_check("no provador, a pose leva o lugar do corpo solto", player.get_avatar().is_posed()
			and (host_visit._player_pose().get("p", Vector3.INF) as Vector3).distance_to(Vector3(1.0, 0.0, 1.0)) < 0.01
			and host_home.to_local(player.global_position).distance_to(Vector3(1.0, 0.0, 1.0)) > 0.5)
	player.get_avatar().release_pose()
	host_home.set_choices(HOST_CHOICES)


func _new_session() -> Variant:
	var session := Session.new()
	_sessions.append(session)
	return session


## Roda a rede e os quadros até "done" dar true (ou 5 s), e mais alguns quadros.
func _pump(done: Callable) -> void:
	var deadline := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		for session in _sessions:
			session.poll()
		await process_frame
		if done.call():
			break
	for i in 3:
		for session in _sessions:
			session.poll()
		await process_frame


## A placa não tem o endereço, a porta nem o código de quem convida.
func _door_is_private(home: Node3D, host: Variant) -> bool:
	var text: String = home.get_door_status()
	var port := str(host.get_port())
	var code: String = host.get_code()
	return not text.contains(LOCAL) and (port == "0" or not text.contains(port)) \
			and (code.is_empty() or not text.contains(code))


## A linha do mundo (set_door_status) e a da visita não se apagam.
func _world_line_survives(home: Node3D) -> bool:
	home.set_door_status("Montando a cidade… 40%")
	home.set_visit_status("Casa aberta · 1 visita")
	var both: bool = home.get_door_status() == "Casa aberta · 1 visita\nMontando a cidade… 40%"
	home.set_visit_status("")
	var world_only: bool = home.get_door_status() == "Montando a cidade… 40%"
	home.set_door_status("")
	return both and world_only and home.get_door_status() == ""


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
