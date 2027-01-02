extends SceneTree
## Teste da TORRE DO RELÓGIO / TORRE DA CASA (Fase 23.4; pedra, relógios e
## separação da casa na 28.6): "onde a casa está e o que o jogador recebe", andando.
## Com a biblioteca de teste (com RPG / com montanha):
##   - a torre de pedra: núcleo de 6 x 6 m no lugar do CenterPlan ((0, 0, 22)),
##     sala a 30 m (CenterPlan.TOWER_ROOM), janela e porta para o norte, nos
##     trechos reservados da roda de amigos, sem nada da rua no núcleo, na sala
##     ou no patamar; os 4 relógios (TowerClock), as janelinhas do fuste, a
##     janela da sala e a luz do saguão acendem à noite; o marco "Casa" fica na
##     entrada do saguão;
##   - a porta de madeira em arco no térreo com maçanetas à altura da mão; o
##     painel do elevador à altura da mão nas duas cabines; a porta da casa com
##     medida de gente;
##   - o CAMINHO, andando: praça → porta de madeira abre → saguão → cabine de
##     baixo → (o elevador sozinho) → cabine de cima → patamar → porta da casa
##     (abre sozinha com a mão no puxador) → sala ("em casa"); e a volta até a
##     praça. Sem tela preta, sem viagem e sem queda;
##   - TRANCADO enquanto a cidade monta: o elevador não viaja e mostra o motivo;
##     antes de a casa assentar no endereço, a porta da casa segura;
##   - COM A CABANA (com montanha): a torre CONTINUA de pé no mesmo lugar, com
##     os relógios e a janela da sala acesos à noite; a porta do térreo fecha e
##     tranca, segura quem tenta entrar, mostra a plaquinha "A casa está na
##     montanha" e o elevador fica travado; o marco "Casa" vai para a cabana;
##   - TROCA DE TEMA de todos os lugares, nos dois sentidos: na sala, no saguão,
##     no elevador (parado em baixo, parado em cima e andando), no patamar, na
##     praça, no quintal da cabana e numa visita. O jogador nunca fica preso, no
##     ar nem dentro de parede.
## Sem RPG (sem montanha) e com 0 jogos: a torre fica no mesmo lugar do CenterPlan
## ((0, 0, 22)), e a cabana também mora nela.
## Guarda o config.cfg no começo e devolve no fim.

const CONFIG := "user://config.cfg"
const VISITING := 3  # MeetingSession.State.VISITING
const OFF := 0
const AVATAR := {"version": 1, "body": "human", "colors": {"skin": "#c68e64", "eyes": "#2b1d14",
		"hair": "#3b2a20", "shirt": "#aa0000", "pants": "#2f3b52"}}

var failures := 0
## O que o caminho viu: a tela mais escura, se viajou e o ponto mais baixo.
var _darkest := 0.0
var _traveled := false
var _lowest := INF
## A mão do jogador encostou num ponto (24.10), desde a última vez que se zerou.
var _touched := false


## Encontro falso para testar a troca de tema durante visita, nos dois sentidos.
class FakeMeeting:
	extends RefCounted
	signal state_changed
	signal peer_joined(id: int)
	signal peer_left(id: int)
	signal peer_pose(id: int, pose: Dictionary)
	signal peer_friend_changed(id: int)
	signal peer_avatar_changed(id: int)
	signal room_changed
	var state: int = 0
	var room: Dictionary = {}
	var peers: Array[int] = []
	var left: int = 0

	func get_state() -> int:
		return state

	func get_peers() -> Array[int]:
		return peers

	func get_peer_avatar(_id: int) -> Dictionary:
		return AVATAR

	func get_peer_friend(_id: int) -> String:
		return ""

	func get_room() -> Dictionary:
		return room

	func set_room(new_room: Dictionary) -> void:
		if state != VISITING:
			room = new_room

	func send_pose(_pose: Dictionary) -> void:
		pass

	func leave() -> void:
		left += 1
		state = OFF
		state_changed.emit()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var had_config := FileAccess.file_exists(CONFIG)
	var backup := FileAccess.get_file_as_bytes(CONFIG) if had_config else PackedByteArray()
	var app := root.get_node("AppConfig")
	var original_view: String = app.get_view()
	for setter in ["set_home_theme", "set_home_layout", "set_home_wall_color", "set_home_neon_color"]:
		app.call(setter, "")
	app.set_view("first")
	load("res://tests/quiet_friends.gd").install(root)

	var city: Node = await _build_city()
	await _check_with_mountain(city, app)
	city.queue_free()
	await process_frame
	await process_frame
	app.set_home_theme("")

	# Sem jogo de RPG não há montanha: a torre fica no mesmo lugar do CenterPlan.
	for game: SteamGame in load("res://tests/fake_library.gd").install(root, 60, false, true):
		if root.get_node("GameCategories").get_category_id(game.app_id) == "rpg":
			root.get_node("StoreInfo")._cache[str(game.app_id)]["tags"] = [Profiles.district("acao").tags[0]]
	load("res://tests/fake_library.gd").set_account(root, [] as Array[SteamGame])
	city = await _build_city()
	_check_fixed_tower_no_mountain(city, app, "sem RPG (60 jogos)")
	city.queue_free()
	await process_frame
	await process_frame
	app.set_home_theme("")

	# Com 0 jogos (disco e conta vazios): a torre continua no mesmo lugar do CenterPlan.
	load("res://tests/fake_library.gd").install(root, 0, false, true)
	load("res://tests/fake_library.gd").set_account(root, [] as Array[SteamGame])
	city = await _build_city()
	_check_fixed_tower_no_mountain(city, app, "0 jogos")
	city.queue_free()
	await process_frame
	app.set_home_theme("")

	app.set_view(original_view)
	if had_config:
		var restore := FileAccess.open(CONFIG, FileAccess.WRITE)
		restore.store_buffer(backup)
		restore.close()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


func _build_city() -> Node:
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(1.0).timeout  # a tela termina de clarear
	root.get_node("GameLauncher")._poll_timer.paused = true
	return city


# --- Com montanha (com RPG) --------------------------------------------------

func _check_with_mountain(city: Node, app: Node) -> void:
	var home: Node3D = city.get_home()
	var player: CharacterBody3D = city.get_node("Player")
	var tower: Node3D = city.get_home_tower()
	print("== a torre do relógio ==")
	_check("a torre existe com o loft", tower != null and tower.is_inside_tree() and tower.is_home_here())
	if tower == null:
		return
	_check_tower_place(city, home, tower)
	_check_nothing_crosses(city, home, tower, player)
	_check_clock_door_and_lights(city, home, tower)

	print("== o caminho: praça → porta de madeira → saguão → elevador → patamar → sala ==")
	await _check_way_in(city, home, tower, player)
	print("== a volta: sala → patamar → elevador → saguão → porta de madeira → praça ==")
	await _check_way_out(city, home, tower, player)

	print("== trancado enquanto a cidade monta ==")
	await _check_locked(city, home, tower, player)

	print("== com a cabana: torre de pé, porta fechada, plaquinha e janela acesa ==")
	await _check_cabin_state(city, app, home, tower, player)

	print("== troca de tema em todos os lugares, nos dois sentidos ==")
	await _check_theme_all_places(city, app, home, tower, player)


## O núcleo no lugar do CenterPlan (ao sul da praça), nos trechos reservados.
func _check_tower_place(city: Node, home: Node3D, tower: Node3D) -> void:
	var core: Rect2 = tower.core_rect()
	var center := core.get_center()
	_check("o meio do núcleo é o meio da sala (%.1f, %.1f)" % [center.x, center.y],
			center.distance_to(Vector2(home.global_position.x, home.global_position.z)) < 0.01)
	_check("o núcleo tem 6 x 6 m", core.size.is_equal_approx(Vector2(6.0, 6.0)))
	_check("o núcleo fica no lugar da torre do CenterPlan %s" % core,
			center.is_equal_approx(Vector2(0.0, CenterPlan.TOWER_RADIUS)))
	_check("longe da fonte (%.1f m da beira)" % (_rect_distance(core, Vector2.ZERO) - CenterPlan.FOUNTAIN_RADIUS),
			_rect_distance(core, Vector2.ZERO) - CenterPlan.FOUNTAIN_RADIUS >= 10.0)
	var central: Node3D = city.get_node("Metro_0")
	var metro := _world_rect(central, load("res://worlds/city/metro_entrance.gd").footprint())
	_check("longe da estação Central (%.1f m)" % _rects_distance(core, metro), _rects_distance(core, metro) >= 3.0)
	var reserved: Array = city._plaza_reserved
	var all_in := true
	for segment: Array in tower.reserved_segments():
		all_in = all_in and reserved.has(segment)
	_check("o núcleo está em _plaza_reserved", all_in and not tower.reserved_segments().is_empty())
	var friend_gap := INF
	var inside := 0
	var spots: Array[Vector3] = []
	for stop: FriendPlace.Stop in city.get_friend_places()[0].stops:
		spots.append(stop.spots[0].origin)
	for i: int in 56:
		spots.append(city._plaza_spare_spot(i).origin)
	for spot: Vector3 in spots:
		friend_gap = minf(friend_gap, _rect_distance(core, Vector2(spot.x, spot.z)))
		if core.has_point(Vector2(spot.x, spot.z)):
			inside += 1
	_check("a roda de amigos (as 8 paradas e os 56 de sobra) passa longe do núcleo (%.1f m) e ninguém fica dentro (%d)" % [friend_gap, inside],
			friend_gap >= 1.0 and inside == 0)
	var entrance: Transform3D = tower.get_entrance()
	var out := -entrance.basis.z
	_check("a entrada do saguão olha para o norte (para o centro da praça)", out.dot(Vector3.FORWARD) > 0.999)


## Nada da rua dentro do núcleo, da sala ou do patamar.
func _check_nothing_crosses(city: Node, home: Node3D, tower: Node3D, player: Node3D) -> void:
	var core: Rect2 = tower.core_rect()
	var core_box := Transform3D(Basis.IDENTITY, Vector3(core.get_center().x, 15.0, core.get_center().y))
	var strangers := _strangers(city, Vector3(core.size.x, 29.0, core.size.y), core_box, [tower, home, player])
	_check("nada da rua dentro do núcleo %s" % [strangers], strangers.is_empty())
	var upper := home.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.7, 1.15))
	strangers = _strangers(city, Vector3(9.9, 4.2, 10.3), upper, [tower, home, player])
	_check("nada da rua dentro da sala nem do patamar %s" % [strangers], strangers.is_empty())
	var light_gap := INF
	for node in city.find_children("*", "Node3D", true, false):
		if node.get_script() != null and node.get_script().get_global_name() == "StreetLight":
			light_gap = minf(light_gap, _rect_distance(core, Vector2(node.global_position.x, node.global_position.z)))
	_check("os postes ficam a mais de 1 m do núcleo (%.1f m)" % light_gap, light_gap >= 1.0)


func _strangers(city: Node, size: Vector3, place: Transform3D, owners: Array) -> Array[String]:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size
	query.shape = box
	query.transform = place
	query.collision_mask = 0xFFFFFFFF
	var found: Array[String] = []
	for hit in city.get_world_3d().direct_space_state.intersect_shape(query, 64):
		var node := hit["collider"] as Node
		var ours := false
		for owner: Node in owners:
			ours = ours or owner == node or owner.is_ancestor_of(node)
		if not ours:
			found.append(str(city.get_path_to(node)))
	return found


## Os quatro relógios, a porta em arco com maçaneta à altura da mão, as luzes,
## as ameias/telhado, o marco do mapa e as medidas do elevador.
func _check_clock_door_and_lights(city: Node, home: Node3D, tower: Node3D) -> void:
	var clock: Node3D = tower.get_clock()
	_check("a torre tem o relógio de quatro mostradores", clock != null and clock.get_dial_count() == 4)
	_check("a torre tem ameias, telhado de telha e passa de 36 m (%.1f m)" % tower.get_top_y(),
			tower.find_child("Crenellations", true, false) != null
			and tower.find_child("TowerRoof", true, false) != null
			and tower.get_top_y() > 36.0)
	var shaft_trim: MeshInstance3D = tower.find_child("ShaftMasonryTrim", true, false)
	var annex_corbels: MeshInstance3D = tower.find_child("AnnexCorbels", true, false)
	_check("as mísulas do fuste e do patamar encostam no forro que apoiam (sem vão)",
			shaft_trim != null and is_equal_approx(shaft_trim.mesh.get_aabb().end.y, tower.core_height())
			and annex_corbels != null and is_equal_approx(annex_corbels.mesh.get_aabb().end.y, -home.WALL_THICKNESS - tower.SOFFIT))
	var handles: Array = tower.get_ground_door_handles()
	var handles_ok := handles.size() == 2
	for h: Node3D in handles:
		var y: float = h.global_position.y - tower.global_position.y
		handles_ok = handles_ok and y >= 0.9 and y <= 1.2
	_check("a porta de madeira tem 2 maçanetas à altura da mão (%.2f m)" % tower.DOOR_HANDLE_HEIGHT, handles_ok)
	var plaque: Label3D = tower.get_away_plaque()
	_check("com o loft, a plaquinha da montanha fica escondida",
			plaque != null and plaque.text == tower.AWAY_TEXT and not plaque.is_visible_in_tree())

	city._on_night_changed(0.0)
	city._on_windows_changed(0.0)
	var day_glow: float = tower.get_window_glow()
	var day_clock: float = clock.get_dial_glow()
	var day_shaft: float = tower.get_shaft_window_glow()
	var day_lobby: float = tower.get_lobby_light().light_energy
	city._on_night_changed(1.0)
	city._on_windows_changed(1.0)
	_check("à noite a janela da casa acende por fora (%.2f → %.2f)" % [day_glow, tower.get_window_glow()],
			day_glow < 0.01 and tower.get_window_glow() > 1.0)
	_check("à noite os relógios acendem (%.2f → %.2f)" % [day_clock, clock.get_dial_glow()],
			clock.get_dial_glow() > day_clock * 4.0 and clock.get_dial_glow() > 1.0)
	_check("à noite as janelinhas do fuste acendem (%.2f → %.2f)" % [day_shaft, tower.get_shaft_window_glow()],
			tower.get_shaft_window_glow() > day_shaft * 4.0)
	_check("à noite a luz do saguão fica mais forte", tower.get_lobby_light().light_energy > day_lobby * 2.0)
	city._on_night_changed(city._day_night.get_night())
	city._on_windows_changed(city._day_night.get_windows())

	var marks: Array = city._map.get_map_data()["landmarks"].filter(
			func(l: Dictionary) -> bool: return l["kind"] == "home")
	var entrance: Vector3 = tower.get_entrance().origin
	_check("um marco Casa só, na entrada do saguão", marks.size() == 1
			and (marks[0]["pos"] as Vector2).distance_to(Vector2(entrance.x, entrance.z)) < 0.01)

	var elevator: Node3D = tower.get_elevator()
	var low: Node3D = elevator.get_cab(0)
	var high: Node3D = elevator.get_cab(1)
	for cab: Node3D in [low, high]:
		var height: float = cab.to_local(cab.get_panel().global_position).y
		_check("o painel da cabine %s fica à altura da mão (%.2f m)" % [cab.name, height], height >= 1.0 and height <= 1.3)
	_check("a cabine de baixo fica no saguão", tower.core_rect().has_point(Vector2(low.global_position.x, low.global_position.z))
			and absf(low.global_position.y) < 0.1)
	_check("a cabine de cima fica no patamar, no nível do chão da sala", tower.holds_upper(high.global_position)
			and is_equal_approx(high.global_position.y, home.global_position.y))
	_check("a porta da casa tem medida de gente (%.2f x %.2f m)" % [home.DOOR_CLEAR_WIDTH, home.DOOR_CLEAR_HEIGHT],
			home.DOOR_CLEAR_WIDTH >= 0.9 and home.DOOR_CLEAR_WIDTH <= 1.2 and home.DOOR_CLEAR_HEIGHT >= 2.0 and home.DOOR_CLEAR_HEIGHT <= 2.3)
	var opening: Vector2 = tower.FRONT_OPENING
	_check("a abertura do saguão passa gente com folga (%.1f m)" % (opening.y - opening.x), opening.y - opening.x >= 2.0)


## Praça → sala, andando pela porta de madeira em arco.
func _check_way_in(_city: Node, home: Node3D, tower: Node3D, player: CharacterBody3D) -> void:
	var elevator: Node3D = tower.get_elevator()
	var low: Node3D = elevator.get_cab(0)
	var entrance: Transform3D = tower.get_entrance()
	var out := -entrance.basis.z
	player.teleport_to(Transform3D(Basis.looking_at(-out), entrance.origin + out * 4.5 + Vector3.UP * 0.1))
	await _physics(10)
	await create_timer(0.6).timeout
	_reset_trace()
	_check("começa na praça, fora de casa, porta de madeira fechada",
			not player.is_indoors() and tower.get_ground_door_amount() < 0.05)
	var ground_opened := [0.0]
	var watch_ground := func() -> void:
		ground_opened[0] = maxf(ground_opened[0], tower.get_ground_door_amount())
	_check("chega no saguão andando pela porta de madeira",
			await _walk_to(player, entrance.origin - out * 0.8, 0.3, watch_ground))
	_check("a porta de madeira abriu ao se aproximar (%.2f)" % ground_opened[0], ground_opened[0] > 0.7)
	_check("chega na frente da cabine de baixo", await _walk_to(player, low.global_transform * Vector3(0.0, 0.0, 1.4)))
	_check("entra na cabine", await _walk_to(player, low.global_position, 0.2))
	var ride := await _ride(elevator, player, 1)
	_check("o elevador sobe sozinho até a cabine de cima (%.1f s)" % ride, ride > 0.0 and ride < 12.0)
	_check("e o dedo dele apertou o botão", _touched and not player.is_hand_reaching())
	var high: Node3D = elevator.get_cab(1)
	_check("sai da cabine para o patamar", await _walk_to(player, high.global_transform * Vector3(0.0, 0.0, 1.3)))
	_check("e está no patamar, fora da sala", tower.holds_upper(player.global_position) and not home.holds(player.global_position))
	var door := _home_point(home, home.DOOR_X, 5.0)
	_check("vai até a frente da porta da casa", await _walk_to(player, door))
	var opened := [0.0]
	var reached := [false]
	var watch := func() -> void:
		opened[0] = maxf(opened[0], home.get_door_amount())
		reached[0] = reached[0] or player.is_hand_reaching()
	_check("passa pela porta e entra na sala", await _walk_to(player, _home_point(home, home.DOOR_X, 2.0), 0.25, watch))
	_check("a porta abriu na frente dele (%.2f), com a mão no puxador" % opened[0], opened[0] > 0.95 and reached[0] and not player.is_hand_reaching())
	await _physics(5)
	_check("está em casa (dentro da sala, \"em casa\")", home.holds(player.global_position) and player.is_indoors())
	_check("sem tela preta no caminho (%.3f)" % _darkest, _darkest < 0.01)
	_check("sem viagem (teletransporte) no caminho", not _traveled)
	_check("sem queda (o ponto mais baixo: %.2f m)" % _lowest, _lowest > -0.5)
	await _walk_to(player, home.get_spawn_transform().origin)
	await create_timer(0.6).timeout
	_check("longe dela, a porta fecha de novo (%.2f)" % home.get_door_amount(), home.get_door_amount() < 0.05)


## Sala → praça, andando.
func _check_way_out(_city: Node, home: Node3D, tower: Node3D, player: CharacterBody3D) -> void:
	var elevator: Node3D = tower.get_elevator()
	var high: Node3D = elevator.get_cab(1)
	_reset_trace()
	_check("sai pela porta para o patamar", await _walk_to(player, _home_point(home, home.DOOR_X, 2.0))
			and await _walk_to(player, _home_point(home, home.DOOR_X, 5.0)))
	await _physics(3)
	_check("a mão pegou o puxador e soltou", _touched and not player.is_hand_reaching())
	_check("fora da sala, não está mais \"em casa\"", not player.is_indoors())
	_check("entra na cabine de cima", await _walk_to(player, high.global_transform * Vector3(0.0, 0.0, 1.3))
			and await _walk_to(player, high.global_position, 0.2))
	var ride := await _ride(elevator, player, 0)
	_check("o elevador desce sozinho (%.1f s)" % ride, ride > 0.0 and ride < 12.0)
	var low: Node3D = elevator.get_cab(0)
	var entrance: Transform3D = tower.get_entrance()
	var out := -entrance.basis.z
	_check("sai da cabine para o saguão", await _walk_to(player, low.global_transform * Vector3(0.0, 0.0, 1.4)))
	_check("sai do saguão para a praça pela porta de madeira", await _walk_to(player, entrance.origin + out * 4.0))
	_check("está na praça, no chão, fora do núcleo", absf(player.global_position.y) < 0.3
			and not tower.core_rect().has_point(Vector2(player.global_position.x, player.global_position.z)))
	_check("sem tela preta, sem viagem e sem queda", _darkest < 0.01 and not _traveled and _lowest > -0.5)
	await create_timer(0.6).timeout
	_check("longe da entrada, a porta de madeira fecha de novo (%.2f)" % tower.get_ground_door_amount(),
			tower.get_ground_door_amount() < 0.05)


## Trancado: o elevador não viaja, e o painel diz por quê. A porta da casa fica
## fechada antes de a casa chegar ao endereço.
func _check_locked(city: Node, home: Node3D, tower: Node3D, player: CharacterBody3D) -> void:
	var elevator: Node3D = tower.get_elevator()
	var low: Node3D = elevator.get_cab(0)
	city._set_door_progress("Montando a cidade… 40%")
	await _physics(2)
	_check("o elevador trancado mostra o motivo no painel (\"%s\")" % low.get_panel_text(),
			elevator.is_locked() and low.get_panel_text().contains("Montando a cidade… 40%"))
	_check("com a casa no endereço, a porta da casa fica livre", home.get_front_door().locked_reason.is_empty())
	player.teleport_to(Transform3D(low.global_basis, low.global_position + Vector3.UP * 0.05))
	await create_timer(3.0).timeout
	_check("trancado, o elevador não viaja (%d)" % elevator.get_player_cab(), elevator.get_player_cab() == 0 and not elevator.is_busy())
	city._set_door_progress("")
	var ride := await _ride(elevator, player, 1)
	_check("destrancado, com o jogador dentro, viaja (%.1f s)" % ride, ride > 0.0)

	# Antes de a casa chegar ao endereço (o provisório da abertura): a porta fica fechada.
	city._home_settled = false
	city._set_door_progress("Montando a cidade… 10%")
	var high: Node3D = elevator.get_cab(1)
	await _walk_to(player, high.global_transform * Vector3(0.0, 0.0, 1.3))
	await _walk_to(player, _home_point(home, home.DOOR_X, 4.9))
	await _walk_to(player, _home_point(home, home.DOOR_X, 2.0), 0.25, Callable(), 4.0)
	_check("a porta fica fechada (%.2f) e segura quem tenta passar" % home.get_door_amount(),
			home.get_door_amount() < 0.01 and not home.holds(player.global_position))
	_check("o cartão da porta mostra o motivo, sem dica de E", home.get_front_door().get_look_info()["detail"].begins_with("Montando")
			and not home.get_front_door().get_look_info().has("action"))
	city._home_settled = true
	city._set_door_progress("")
	_check("destrancada, a porta abre", await _walk_to(player, _home_point(home, home.DOOR_X, 2.0)))


## Com a cabana (e montanha): a torre continua de pé no lugar do CenterPlan, a
## porta fica fechada com a plaquinha "A casa está na montanha", o elevador
## trava, e a janela da sala e os relógios continuam acesos à noite.
func _check_cabin_state(city: Node, app: Node, home: Node3D, tower: Node3D, player: CharacterBody3D) -> void:
	var entrance: Transform3D = tower.get_entrance()
	var out := -entrance.basis.z
	player.teleport_to(Transform3D(Basis.looking_at(-out), entrance.origin + out * 3.5 + Vector3.UP * 0.1))
	await _physics(5)
	var reserved_before: Array = tower.reserved_segments()
	app.set_home_theme("cabana")
	await _physics(3)

	_check("com a cabana, a torre continua de pé no mesmo lugar",
			city.get_home_tower() == tower and tower.is_inside_tree() and not tower.is_home_here()
			and tower.core_rect().get_center().is_equal_approx(Vector2(0.0, CenterPlan.TOWER_RADIUS)))
	var still_reserved := true
	for segment in reserved_before:
		still_reserved = still_reserved and city._plaza_reserved.has(segment)
	_check("a torre continua nos trechos reservados da praça", still_reserved)

	var plaque: Label3D = tower.get_away_plaque()
	var plaque_face: Vector3 = plaque.global_basis.z
	_check("a plaquinha diz \"A casa está na montanha\", visível e voltada para a praça",
			plaque.is_visible_in_tree() and plaque.text == "A casa está na montanha"
			and Vector3(plaque_face.x, 0.0, plaque_face.z).normalized().dot(Vector3.FORWARD) > 0.99)
	var target_area: Area3D = tower.get_node("GroundDoorTarget")
	_check("o olhar na porta fechada mostra o aviso da montanha",
			target_area.monitorable and target_area.get_look_info().get("detail", "") == "A casa está na montanha")

	# Tentar entrar andando na torre fechada: a porta não abre e segura o jogador fora.
	var entered := await _walk_to(player, entrance.origin - out * 1.0, 0.3, Callable(), 3.0)
	_check("a porta fica fechada e segura quem tenta entrar (abertura %.2f)" % tower.get_ground_door_amount(),
			not entered and tower.get_ground_door_amount() < 0.01 and not tower.holds_lobby(player.global_position))

	# O elevador fica travado com o texto da montanha e não viaja.
	var elevator: Node3D = tower.get_elevator()
	var low: Node3D = elevator.get_cab(0)
	_check("com a cabana, o elevador fica travado com o aviso da montanha",
			elevator.is_locked() and elevator.locked_reason == "A casa está na montanha"
			and low.get_panel_text().contains("A casa está na montanha"))
	player.teleport_to(Transform3D(low.global_basis, low.global_position + Vector3.UP * 0.05))
	await create_timer(2.0).timeout
	_check("mesmo dentro da cabine, o elevador não viaja com a cabana", not elevator.is_busy())
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 8.0)))
	await _physics(3)

	# À noite, com a cabana, a janela da sala e os relógios da torre continuam acesos.
	city._on_night_changed(1.0)
	_check("com a cabana à noite, a janela da sala e os relógios acendem (%.2f, %.2f)" % [tower.get_window_glow(), tower.get_clock().get_dial_glow()],
			tower.get_window_glow() > 1.0 and tower.get_clock().get_dial_glow() > 1.0)
	city._on_night_changed(city._day_night.get_night())

	# O marco Casa do mapa vai para a porta da cabana.
	var marks: Array = city._map.get_map_data()["landmarks"].filter(func(l: Dictionary) -> bool: return l["kind"] == "home")
	var door: Vector3 = home.get_front_door().global_position
	_check("o marco Casa vai para a porta da cabana", marks.size() == 1
			and (marks[0]["pos"] as Vector2).distance_to(Vector2(door.x, door.z)) < 0.01)

	# Volta para o loft e confere que a torre destrava e volta a abrir.
	app.set_home_theme("")
	await _physics(3)
	_check("de volta ao loft, a torre destrava e a plaquinha some",
			tower.is_home_here() and not plaque.is_visible_in_tree() and not elevator.is_locked())


## Troca de tema com o jogador em cada lugar pedido pela 28.6, nos dois sentidos:
## sala, saguão, elevador (parado em baixo, parado em cima e andando), patamar,
## praça, quintal da cabana e visita. Nunca preso, no ar nem dentro de parede.
func _check_theme_all_places(city: Node, app: Node, home: Node3D, tower: Node3D, player: CharacterBody3D) -> void:
	var elevator: Node3D = tower.get_elevator()
	var low: Node3D = elevator.get_cab(0)
	var high: Node3D = elevator.get_cab(1)

	# 1. NA SALA (loft → cabana → loft)
	await _put_player(player, home.get_spawn_transform())
	_check("1. na sala: começa no loft", home.holds(player.global_position) and player.is_indoors())
	await _switch_theme(app, "cabana")
	_check("1. na sala (loft → cabana): foi junto para a cabana, sem ficar preso",
			home.get_profile().id == "cabana" and home.holds(player.global_position) and player.is_indoors()
			and _player_is_free(city, home, player, true))
	await _switch_theme(app, "")
	_check("1. na sala (cabana → loft): voltou junto para o loft, sem ficar preso",
			home.get_profile().id == "loft" and home.holds(player.global_position) and player.is_indoors()
			and _player_is_free(city, home, player, true))

	# 2. NO SAGUÃO (loft → cabana → loft)
	await _put_player(player, Transform3D(tower.global_basis, tower.to_global(Vector3(0.5, 0.12, -0.5))))
	_check("2. no saguão: dentro do saguão da torre", tower.holds_lobby(player.global_position))
	await _switch_theme(app, "cabana")
	_check("2. no saguão (loft → cabana): entra na cabana (não fica preso no saguão trancado)",
			home.holds(player.global_position) and player.is_indoors() and not tower.is_home_here()
			and _player_is_free(city, home, player, true))
	await _switch_theme(app, "")
	_check("2. no saguão (cabana → loft): volta ao loft",
			home.holds(player.global_position) and player.is_indoors() and tower.is_home_here()
			and _player_is_free(city, home, player, true))

	# 3. NO PATAMAR (loft → cabana → loft)
	await _put_player(player, Transform3D(home.global_basis, _home_point(home, home.DOOR_X, 5.2)))
	_check("3. no patamar: fora da sala, no patamar", tower.holds_upper(player.global_position) and not home.holds(player.global_position))
	await _switch_theme(app, "cabana")
	_check("3. no patamar (loft → cabana): entra na cabana, sem ficar no ar",
			home.holds(player.global_position) and player.is_indoors()
			and _player_is_free(city, home, player, true))
	await _switch_theme(app, "")
	_check("3. no patamar (cabana → loft): volta ao loft",
			home.holds(player.global_position) and player.is_indoors()
			and _player_is_free(city, home, player, true))

	# 4. NO ELEVADOR PARADO (cabine de baixo e cabine de cima, loft → cabana → loft)
	for cab_idx: int in [0, 1]:
		var cab: Node3D = elevator.get_cab(cab_idx)
		await _put_player(player, Transform3D(cab.global_basis, cab.global_position + Vector3.UP * 0.05))
		_check("4.%d no elevador parado (%s): dentro da cabine" % [cab_idx, cab.name],
				elevator.get_player_cab() == cab_idx and not elevator.is_traveling())
		await _switch_theme(app, "cabana")
		_check("4.%d no elevador parado (loft → cabana): entra na cabana e elevador cancela/trava" % cab_idx,
				home.holds(player.global_position) and player.is_indoors()
				and not elevator.is_busy() and elevator.is_locked() and elevator.get_player_cab() == -1
				and _player_is_free(city, home, player, true))
		await _switch_theme(app, "")
		_check("4.%d no elevador parado (cabana → loft): volta ao loft com elevador livre" % cab_idx,
				home.holds(player.global_position) and player.is_indoors()
				and not elevator.is_locked() and not elevator.is_busy()
				and _player_is_free(city, home, player, true))

	# 5. NO ELEVADOR ANDANDO (State.TRAVELING, loft → cabana → loft, e elevador funciona depois)
	await _put_player(player, Transform3D(low.global_basis, low.global_position + Vector3.UP * 0.05))
	elevator.press_button(low, player)
	var wait_ms := Time.get_ticks_msec()
	while not elevator.is_traveling() and Time.get_ticks_msec() - wait_ms < 5000:
		await physics_frame
	_check("5. no elevador andando: viagem em andamento", elevator.is_traveling())
	await _switch_theme(app, "cabana")
	_check("5. no elevador andando (loft → cabana): viagem cancelada, zumbido parado, jogador na cabana",
			home.holds(player.global_position) and player.is_indoors()
			and not elevator.is_busy() and elevator.is_locked()
			and not low._hum_player.playing and not high._hum_player.playing
			and _player_is_free(city, home, player, true))
	await _switch_theme(app, "")
	_check("5. no elevador andando (cabana → loft): volta ao loft e elevador pronto",
			home.holds(player.global_position) and player.is_indoors()
			and not elevator.is_locked() and not elevator.is_busy()
			and _player_is_free(city, home, player, true))
	# Prova que o elevador ainda viaja normalmente depois de um cancelamento no meio da viagem.
	await _put_player(player, Transform3D(low.global_basis, low.global_position + Vector3.UP * 0.05))
	var ride_after := await _ride(elevator, player, 1)
	_check("5. depois do cancelamento, o elevador volta a viajar normalmente (%.1f s)" % ride_after,
			ride_after > 0.0 and ride_after < 12.0)

	# 6. NA PRAÇA (loft → cabana → loft, sem escurecer)
	var plaza_spot := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 8.0))
	await _put_player(player, plaza_spot)
	app.set_home_theme("cabana")
	await _physics(4)
	_check("6. na praça (loft → cabana): fica no mesmo lugar da praça, sem escurecer, fora de parede",
			player.global_position.distance_to(plaza_spot.origin) < 0.2
			and root.get_node("ScreenFade").get_amount() < 0.05 and not tower.is_home_here()
			and _player_is_free(city, home, player, false))
	app.set_home_theme("")
	await _physics(4)
	_check("6. na praça (cabana → loft): fica no mesmo lugar da praça, torre destrava",
			player.global_position.distance_to(plaza_spot.origin) < 0.2
			and root.get_node("ScreenFade").get_amount() < 0.05 and tower.is_home_here()
			and _player_is_free(city, home, player, false))

	# 7. NO QUINTAL DA CABANA (cabana → loft → cabana)
	app.set_home_theme("cabana")
	await _physics(4)
	var cabin: Node3D = city.get_home_cabin()
	var yard_spot := Transform3D(home.global_basis, _home_point(home, home.DOOR_X, 5.2))
	await _put_player(player, yard_spot)
	_check("7. no quintal da cabana: fora da sala, no quintal",
			cabin != null and cabin.holds_yard(player.global_position) and not home.holds(player.global_position))
	await _switch_theme(app, "")
	_check("7. no quintal da cabana (cabana → loft): entra no loft, sem cair nem ficar preso",
			home.get_profile().id == "loft" and home.holds(player.global_position) and player.is_indoors()
			and city.get_home_cabin() == null and _player_is_free(city, home, player, true))
	await _switch_theme(app, "cabana")
	_check("7. no quintal da cabana (loft → cabana): volta para a cabana",
			home.get_profile().id == "cabana" and home.holds(player.global_position) and player.is_indoors()
			and city.get_home_cabin() != null and _player_is_free(city, home, player, true))
	await _switch_theme(app, "")

	# 8. NUMA VISITA (dois sentidos: dono loft visitando cabana, e dono cabana visitando loft)
	var visit: Node3D = home.get_visit()
	var meeting := FakeMeeting.new()
	visit.use_meeting(meeting)

	# 8a. Dono com loft, visita anfitrião com cabana (na sala e saindo pelo quintal)
	await _put_player(player, home.get_spawn_transform())
	meeting.state = VISITING
	meeting.room = {"theme": "cabana", "layout": "", "wall": "", "neon": ""}
	meeting.state_changed.emit()
	meeting.room_changed.emit()
	await create_timer(0.9).timeout
	await _physics(4)
	_check("8a. visita (loft → cabana do anfitrião): foi para a cabana e visita continua",
			home.get_profile().id == "cabana" and home.holds(player.global_position) and player.is_indoors()
			and meeting.left == 0 and not tower.is_home_here() and _player_is_free(city, home, player, true))
	# Sai para o quintal durante a visita e encerra a visita: volta para dentro do loft.
	await _put_player(player, Transform3D(home.global_basis, _home_point(home, home.DOOR_X, 5.2)))
	meeting.state = OFF
	meeting.state_changed.emit()
	await create_timer(0.9).timeout
	await _physics(4)
	_check("8a. fim da visita no quintal (cabana → loft): volta para dentro do loft, sem ficar preso",
			home.get_profile().id == "loft" and home.holds(player.global_position) and player.is_indoors()
			and tower.is_home_here() and _player_is_free(city, home, player, true))

	# 8b. Dono com cabana, visita anfitrião com loft (na sala e saindo pelo patamar)
	await _switch_theme(app, "cabana")
	meeting.left = 0
	meeting.state = VISITING
	meeting.room = {"theme": "loft", "layout": "", "wall": "", "neon": ""}
	meeting.state_changed.emit()
	meeting.room_changed.emit()
	await create_timer(0.9).timeout
	await _physics(4)
	_check("8b. visita (cabana → loft do anfitrião): foi para a torre e visita continua",
			home.get_profile().id == "loft" and home.holds(player.global_position) and player.is_indoors()
			and meeting.left == 0 and tower.is_home_here() and _player_is_free(city, home, player, true))
	# Sai para o patamar durante a visita e encerra a visita: volta para dentro da cabana.
	await _put_player(player, Transform3D(home.global_basis, _home_point(home, home.DOOR_X, 5.2)))
	meeting.state = OFF
	meeting.state_changed.emit()
	await create_timer(0.9).timeout
	await _physics(4)
	_check("8b. fim da visita no patamar (loft → cabana): volta para dentro da cabana, sem ficar preso",
			home.get_profile().id == "cabana" and home.holds(player.global_position) and player.is_indoors()
			and not tower.is_home_here() and _player_is_free(city, home, player, true))

	visit.use_meeting(root.get_node("Meeting"))
	await _switch_theme(app, "")

	# 9. BORDAS DA REVISÃO DE RISCO (28.6.1): batente superior, soleira externa,
	#    dupla troca durante o ScreenFade e HubWindow.sleep() durante o ScreenFade.
	for jamb_z: float in [3.55, 3.65, 3.75]:
		await _switch_theme(app, "")
		# Abre a porta da rua do loft antes de parar no vão de 30 cm do batente.
		await _put_player(player, Transform3D(home.global_basis, _home_point(home, home.DOOR_X, 3.0)))
		await create_timer(0.6).timeout
		await _physics(4)
		await _put_player(player, Transform3D(home.global_basis, _home_point(home, home.DOOR_X, jamb_z)))
		var held_upper: bool = tower.holds_upper(player.global_position)
		await _switch_theme(app, "cabana")
		await _physics(20)
		_check("9a. batente da porta superior (z=%.2f, loft → cabana): vai para a cabana sem ficar a 30 m" % jamb_z,
				held_upper and home.get_profile().id == "cabana" and home.holds(player.global_position)
				and player.is_indoors() and _player_is_free(city, home, player, true))

	await _switch_theme(app, "")
	await _put_player(player, Transform3D(tower.global_basis, tower.to_global(Vector3(0.0, 0.1, -3.22))))
	await create_timer(0.6).timeout
	await _physics(4)
	var held_threshold: bool = tower.holds_lobby(player.global_position)
	await _switch_theme(app, "cabana")
	_check("9b. soleira externa do térreo (z=-3.22, loft → cabana): entra na cabana sem fechar porta sobre o jogador",
			held_threshold and home.get_profile().id == "cabana" and home.holds(player.global_position)
			and player.is_indoors() and _player_is_free(city, home, player, true))

	# 9c. Dupla troca durante o ScreenFade (na sala e no elevador andando).
	await _switch_theme(app, "")
	await _put_player(player, home.get_spawn_transform())
	app.set_home_theme("cabana")
	await create_timer(0.10).timeout
	app.set_home_theme("")
	await create_timer(0.9).timeout
	await _physics(4)
	_check("9c. dupla troca na sala durante ScreenFade (loft → cabana → loft): permanece no loft, tela limpa",
			home.get_profile().id == "loft" and city.is_home_in_tower() and tower.is_home_here()
			and home.holds(player.global_position) and _player_is_free(city, home, player, true))

	await _put_player(player, Transform3D(low.global_basis, low.global_position + Vector3.UP * 0.05))
	elevator.press_button(low, player)
	var wait_double_ms := Time.get_ticks_msec()
	while not elevator.is_traveling() and Time.get_ticks_msec() - wait_double_ms < 5000:
		await physics_frame
	app.set_home_theme("cabana")
	await create_timer(0.10).timeout
	app.set_home_theme("")
	var ride_double := await _ride(elevator, player, 1)
	await create_timer(0.6).timeout
	await _physics(4)
	_check("9c. dupla troca no elevador andando (loft → cabana → loft): termina viagem em cima, sem prender",
			ride_double > 0.0 and not elevator.is_busy() and high.are_doors_open()
			and root.get_node("ScreenFade").get_amount() < 0.05)

	# 9d. HubWindow.sleep() durante os 0,25 s do ScreenFade de _place_home(): cortina fica fechada.
	var hub_window: Node = root.get_node("HubWindow")
	var fade: Node = root.get_node("ScreenFade")
	await _put_player(player, home.get_spawn_transform())
	app.set_home_theme("cabana")
	await create_timer(0.08).timeout
	hub_window.sleep(false)
	await create_timer(0.6).timeout
	var fade_while_sleeping: float = fade.get_amount()
	var moved_while_sleeping: bool = not city.is_home_in_tower() and home.holds(player.global_position)
	hub_window.wake()
	await create_timer(1.0).timeout
	await _physics(4)
	_check("9d. HubWindow.sleep() durante ScreenFade: cortina fica fechada (%.2f) e acorda limpa" % fade_while_sleeping,
			is_equal_approx(fade_while_sleeping, 1.0) and moved_while_sleeping
			and not hub_window.is_sleeping and fade.get_amount() < 0.05)
	await _switch_theme(app, "")


## Teleporta o jogador e espera alguns quadros de física para áreas e elevador atualizarem.
func _put_player(player: CharacterBody3D, where: Transform3D) -> void:
	player.teleport_to(where)
	await _physics(5)


## Troca o tema e espera o escurecer e o clarear terminarem.
func _switch_theme(app: Node, theme: String) -> void:
	app.set_home_theme(theme)
	await create_timer(0.9).timeout
	await _physics(4)


## Confere que o jogador não ficou preso em parede, não está no ar e a tela clareou.
func _player_is_free(city: Node, home: Node3D, player: CharacterBody3D, expect_inside: bool) -> bool:
	if root.get_node("ScreenFade").get_amount() >= 0.05:
		return false
	if expect_inside:
		var local_y: float = home.to_local(player.global_position).y
		if absf(local_y) > 0.35:
			return false
	else:
		if absf(player.global_position.y) > 0.5:
			return false
	# O corpo do jogador não está sobreposto a nenhuma colisão estática (10 cm acima do piso).
	var col: CollisionShape3D = player.get_node("CollisionShape3D")
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = col.shape
	query.transform = col.global_transform.translated(Vector3.UP * 0.1)
	query.collision_mask = 1
	query.exclude = [player.get_rid()]
	var hits: Array = city.get_world_3d().direct_space_state.intersect_shape(query, 8)
	return hits.is_empty()


# --- Sem montanha (sem RPG e 0 jogos) ----------------------------------------

func _check_fixed_tower_no_mountain(city: Node, app: Node, label: String) -> void:
	print("== %s (sem montanha) ==" % label)
	var tower: Node3D = city.get_home_tower()
	var core: Rect2 = tower.core_rect() if tower != null else Rect2()
	_check("%s: a torre fica no lugar do CenterPlan %s" % [label, core],
			tower != null and core.get_center().is_equal_approx(Vector2(0.0, CenterPlan.TOWER_RADIUS))
			and tower.is_home_here())
	app.set_home_theme("cabana")
	_check("%s: sem montanha, a cabana também mora na torre e ela continua no mesmo lugar" % label,
			city.get_home_tower() == tower and tower.is_home_here()
			and tower.core_rect().get_center().is_equal_approx(Vector2(0.0, CenterPlan.TOWER_RADIUS)))


# --- Andar --------------------------------------------------------------------

func _reset_trace() -> void:
	_touched = false
	_darkest = 0.0
	_traveled = false
	_lowest = INF


func _trace(player: CharacterBody3D) -> void:
	_touched = _touched or player.is_hand_touching()
	_darkest = maxf(_darkest, root.get_node("ScreenFade").get_amount())
	_traveled = _traveled or player.is_traveling()
	_lowest = minf(_lowest, player.global_position.y - _floor_under(player))


## Quanto o jogador está acima (ou abaixo) do chão em que deveria estar: a
## praça (0) ou o chão da sala e do patamar (30 m), o que for mais perto.
func _floor_under(player: CharacterBody3D) -> float:
	var y := player.global_position.y
	return 0.0 if y < 15.0 else CenterPlan.TOWER_ROOM


## Anda (segurando "para a frente" e virando o corpo para o alvo) até chegar a
## menos de "near" m do alvo, no chão. Devolve se chegou no tempo.
func _walk_to(player: CharacterBody3D, target: Vector3, near: float = 0.3, each_frame: Callable = Callable(),
		limit: float = 25.0) -> bool:
	Input.action_press("move_forward")
	var start := Time.get_ticks_msec()
	var arrived := false
	while Time.get_ticks_msec() - start < int(limit * 1000.0):
		var to := target - player.global_position
		to.y = 0.0
		if to.length() < near:
			arrived = true
			break
		player.rotation.y = atan2(-to.x, -to.z)
		await physics_frame
		_trace(player)
		if each_frame.is_valid():
			each_frame.call()
	Input.action_release("move_forward")
	player.velocity = Vector3(0.0, player.velocity.y, 0.0)
	await _physics(2)
	return arrived


## Espera o elevador levar o jogador até a cabine "to" e abrir as portas.
## Devolve quanto tempo levou (s), ou -1 se não chegou.
func _ride(elevator: Node3D, player: CharacterBody3D, to: int) -> float:
	var start := Time.get_ticks_msec()
	var cab: Node3D = elevator.get_cab(to)
	while Time.get_ticks_msec() - start < 14000:
		await physics_frame
		_trace(player)
		if elevator.get_player_cab() == to and not elevator.is_busy() and cab.are_doors_open():
			return (Time.get_ticks_msec() - start) / 1000.0
	return -1.0


## Um ponto do chão da casa (x, z no espaço dela), no mundo.
func _home_point(home: Node3D, x: float, z: float) -> Vector3:
	return home.global_transform * Vector3(x, 0.1, z)


# --- Retângulos -----------------------------------------------------------------

func _world_rect(node: Node3D, local: Rect2) -> Rect2:
	var rect := Rect2()
	for i in 4:
		var corner := Vector3(local.position.x + local.size.x * (i % 2), 0.0, local.position.y + local.size.y * floori(i / 2.0))
		var world := node.global_transform * corner
		if i == 0:
			rect = Rect2(Vector2(world.x, world.z), Vector2.ZERO)
		else:
			rect = rect.expand(Vector2(world.x, world.z))
	return rect


func _rect_distance(rect: Rect2, point: Vector2) -> float:
	var closest := point.clamp(rect.position, rect.end)
	return closest.distance_to(point)


func _rects_distance(a: Rect2, b: Rect2) -> float:
	var dx := maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
	var dy := maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))
	return Vector2(dx, dy).length()


func _physics(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
