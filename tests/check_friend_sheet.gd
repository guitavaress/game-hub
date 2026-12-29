extends SceneTree
## Teste da FICHA DO AMIGO (Fase 27.8), na cidade montada, com amigos e jogos inventados:
##   acoes      o cartão e o E abrem; o teclado, o controle e o mouse; Esc e B; a conversa pedida e a
##              recusada; a porta; a estante; esconder; a câmera parada e você parado;
##   acontece   cada coisa que pode acontecer com ela aberta: ela se atualiza ou fecha, e ninguém
##              fica preso;
##   caminho    quem é parado por trás, andando, se vira para você, e volta a andar sem tranco;
##   lugar      o painel não entra em nada do que se vê, nem fica atrás: nos bancos, em pé, nas
##              portas e no castelo, de vários ângulos, na 1ª e na 3ª pessoa;
##   fim        os corpos se vão com a ficha aberta (a cidade se refaz).
##
## Uma parte só: ... -s res://tests/check_friend_sheet.gd -- lugar
## Guarda o config.cfg antes e o devolve no fim.

const At := preload("res://tests/friends_at.gd")
const CONFIG: String = "user://config.cfg"
const NOWHERE_ID: int = 424242
const VIDEO: Vector2i = Vector2i(1280, 720)


## A Steam que recusa a conversa.
class Refuses extends SteamClientBackend:
	func open_chat(_steam_id: String) -> Error:
		return ERR_CANT_OPEN


var failures: int = 0
var service: Node
var recents: Node
var app: Node
var window: Node
var city: Node
var crowd: Node3D
var player: Node3D
var camera: Camera3D
var hud: Node
var steam: GDScript
var doors: Array[Node3D] = []
var castle: Node3D
## Um jogo que mora na estante do castelo.
var shelf_game: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var backup := FileAccess.get_file_as_string(CONFIG)
	await process_frame
	root.size = VIDEO
	load("res://tests/quiet_friends.gd").install(root)
	var fake: GDScript = load("res://tests/fake_library.gd")
	service = root.get_node("FriendsService")
	recents = root.get_node("FriendRecents")
	app = root.get_node("AppConfig")
	window = root.get_node("HubWindow")
	steam = load("res://autoload/platform/steam_client.gd")
	root.get_node("GameLauncher")._poll_timer.paused = true
	app._config.set_value("steam", "hidden_friends", "")
	app.set_quality("alta")
	app.set_view("first")
	fake.install(root, 60, true, true)
	city = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await _frames(3)
	crowd = At.crowd(self)
	player = city.get_node("Player")
	camera = player.get_node("Head/Camera3D")
	hud = player.get_hud()
	for door: Node3D in get_nodes_in_group("friend_door"):
		if door.is_in_group("game_portal"):
			if door.app_id > 0:
				doors.append(door)
		else:
			castle = door
	if castle != null:
		for game: SteamGame in castle.get_games():
			shelf_game = game.app_id
	_check("há portas (%d) e o castelo com jogos na estante" % doors.size(), doors.size() > 5 and shelf_game > 0)

	var only := OS.get_cmdline_user_args()
	for part: Array in [["acoes", _check_actions], ["acontece", _check_events], ["caminho", _check_on_the_way], ["lugar", _check_places], ["fim", _check_end]]:
		if only.is_empty() or part[0] in only:
			print("\n######## %s" % part[0])
			var began := Time.get_ticks_msec()
			# Um erro de script no meio larga a parte sem avisar: ela só vale se chegou ao fim.
			_check("a parte \"%s\" foi até o fim" % part[0], await (part[1] as Callable).call() == true)
			print("  (%.0f s)" % ((Time.get_ticks_msec() - began) / 1000.0))

	service._set_friends([] as Array[SteamFriend])
	if is_instance_valid(city):
		city.queue_free()
	await process_frame
	await process_frame
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	print("\nRESULTADO: ", "TUDO OK" if failures == 0 else "%d FALHA(S)" % failures)
	quit()


func _check(what: String, passed: bool) -> void:
	print("  [%s] %s" % ["ok" if passed else "FALHOU", what])
	if not passed:
		failures += 1


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame
	await process_frame


# --- Os amigos inventados -------------------------------------------------------------------

func _id(number: int) -> String:
	return "765611900000%05d" % (100 + number)


func _friend(number: int, game_id: int = 0, status: int = SteamFriend.Status.ONLINE) -> SteamFriend:
	var friend := SteamFriend.new()
	friend.steam_id = _id(number)
	friend.name = "Inventado %d" % number
	friend.status = status
	friend.game_id = game_id
	friend.game_name = "Jogo Inventado %d" % (game_id % 1000) if game_id > 0 else ""
	return friend


func _tell(friends: Array[SteamFriend]) -> void:
	service._set_friends(friends)


func _played(number: int, minutes: Array) -> void:
	var games: Array[RecentGame] = []
	for i: int in minutes.size():
		var game := RecentGame.new()
		game.app_id = NOWHERE_ID + i
		game.name = "Recente %d" % i
		game.minutes = minutes[i]
		games.append(game)
	recents._recent[_id(number)] = games


func _settle(number: int) -> Node3D:
	var limit := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < limit:
		var npc: Node3D = crowd.body_of(_id(number))
		if npc != null and npc.get_alpha() == 1.0 and not crowd._people[_id(number)].is_moving:
			return npc
		await process_frame
	return crowd.body_of(_id(number))


# --- Chegar perto e abrir -----------------------------------------------------------------------

## Põe você a "away" metros dele, a "turn" graus da frente dele, olhando para ele. false = ali não
## cabe você, ou há algo no meio.
func _stand_by(npc: Node3D, away: float, turn: float = 0.0) -> bool:
	var way := npc.global_basis.z.rotated(Vector3.UP, deg_to_rad(turn))
	var at := npc.global_position + way * away
	var space := root.world_3d.direct_space_state
	var floor_ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.9, at + Vector3.DOWN * 0.6, 1)
	var ground := space.intersect_ray(floor_ray)
	if ground.is_empty() or (ground["normal"] as Vector3).y < 0.8:
		return false
	at.y = ground["position"].y + 0.02
	var body := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.39
	capsule.height = 1.7
	body.shape = capsule
	body.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
	body.collision_mask = 1
	if not space.intersect_shape(body, 1).is_empty():
		return false
	player.teleport_to(Transform3D(Basis.looking_at(-way), at))
	await _frames(2)
	var eye: Vector3 = player.get_node("Head").global_position
	var chest: Vector3 = npc.global_position + Vector3.UP * (npc._gaze_height - 0.35)
	var to: Vector3 = chest - eye
	player.get_node("Head").rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await _frames(3)
	var hit: Object = player._look_target()
	return hit != null and npc.is_ancestor_of(hit)


func _press_e() -> void:
	Input.action_press("interact")
	await _frames(2)
	Input.action_release("interact")
	await _frames(1)


func _sheet() -> Node3D:
	return player._sheet


## Um amigo só, parado em pé num lugar aberto, com a ficha dele aberta.
func _open_on(friend: SteamFriend) -> Node3D:
	if _sheet() != null:
		_sheet().close()
	if app.get_hidden_friends().has(friend.steam_id):
		app.show_friend(friend.steam_id)
	_tell([friend] as Array[SteamFriend])
	var number := int(friend.steam_id.right(5)) - 100
	var npc := await _settle(number)
	if not friend.is_playing() or friend.game_id >= NOWHERE_ID:
		At.stand(self, friend.steam_id)
		await _frames(2)
	for turn: float in [0.0, 30.0, -30.0, 60.0, -60.0]:
		for away: float in [2.0, 1.6, 2.6]:
			if await _stand_by(npc, away, turn):
				await _press_e()
				return _sheet()
	return null


# --- O que se vê na folha -----------------------------------------------------------------------

func _texts() -> String:
	var all := PackedStringArray()
	for label: Label in _sheet()._sheet.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			all.append(label.text)
	return " | ".join(all)


func _buttons() -> Array:
	return _sheet()._sheet.find_children("*", "Button", true, false).filter(func(button: Button) -> bool:
			return button.is_visible_in_tree()).map(func(button: Button) -> String: return button.text)


func _focused() -> String:
	var owner: Control = _sheet()._viewport.gui_get_focus_owner()
	return (owner as Button).text if owner is Button else ""


func _key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = keycode
		key.physical_keycode = keycode
		key.pressed = pressed
		root.push_input(key)
	await _frames(2)


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		event.pressure = 1.0 if pressed else 0.0
		root.push_input(event)
	await _frames(2)


func _click(text: String) -> void:
	for button: Button in _sheet()._sheet.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and button.text == text:
			await _click_at(camera.unproject_position(_sheet().pixel_to_world(button.get_global_rect().get_center())))
			return
	_check("há um botão \"%s\"" % text, false)


func _click_at(at: Vector2) -> void:
	at = root.get_final_transform() * at
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion)
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		click.position = at
		click.global_position = at
		root.push_input(click)
	await _frames(2)


## A ficha fechou, e os dois estão livres: você anda, o HUD voltou, e ele não está segurado.
func _check_free(what: String, id: String = "") -> void:
	await _frames(3)
	var sheets := root.find_children("*", "FriendSheet3D", true, false)
	var held: bool = crowd.body_of(id) != null and crowd._people[id].hold > 0.0
	var fine: bool = sheets.is_empty() and player._sheet == null and not player.is_overlay_open() and hud.visible
	_check("%s: fecha, o HUD volta, e ele não fica preso" % what, fine and not held)
	if DisplayServer.get_name() != "headless":
		_check("  o mouse é preso de novo", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	var from: Vector3 = player.global_position
	Input.action_press("move_back")
	await _frames(20)
	Input.action_release("move_back")
	await _frames(15)
	_check("  e você volta a andar (%.2f m)" % player.global_position.distance_to(from), player.global_position.distance_to(from) > 0.3)


# --- Abrir, escolher e fechar ---------------------------------------------------------------------

func _check_actions() -> bool:
	_played(1, [725, 300, 45, 30])
	var friend := _friend(1, doors[0].app_id)
	_tell([friend] as Array[SteamFriend])
	var npc := await _settle(1)

	print("== o cartão e o botão de usar ==")
	var far := await _stand_by(npc, 6.0)
	if far:
		_check("de longe, o cartão mostra quem é, sem a ação", hud.get_look_text().contains("Inventado 1") and hud.get_look_action() == "")
		await _press_e()
		_check("  e o E não abre", _sheet() == null)
	_check("de perto, ele está na mira", await _stand_by(npc, 1.9))
	await create_timer(0.3).timeout
	_check("  e o cartão diz o que o E faz (\"%s\")" % hud.get_look_action(), hud.get_look_action().contains("falar")
			and hud.get_look_text().contains("Inventado 1"))
	Input.action_press("move_right")
	await _frames(3)
	var still := camera.global_transform
	var spot: Vector3 = player.global_position
	await _press_e()
	_check("o E abre a ficha", _sheet() != null)
	if _sheet() == null:
		Input.action_release("move_right")
		return false
	_check("o HUD sai do caminho, e nenhum painel abre", not hud.visible and player.is_overlay_open())
	_check("ele é segurado, e a plaquinha dá lugar à ficha", crowd._people[_id(1)].hold > 0.0 and not npc._plate.shown)
	still = camera.global_transform
	spot = player.global_position
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(300.0, 80.0)
	motion.relative = motion.screen_relative
	motion.position = Vector2(200.0, 200.0)
	root.push_input(motion)
	Input.action_press("look_left")
	Input.action_press("jump")
	var moved := 0.0
	var turned := 0.0
	for i: int in 60:
		await process_frame
		moved = maxf(moved, camera.global_position.distance_to(still.origin))
		turned = maxf(turned, camera.global_basis.get_rotation_quaternion().angle_to(still.basis.get_rotation_quaternion()))
	for action: String in ["look_left", "jump", "move_right"]:
		Input.action_release(action)
	# Parada, a câmera ainda acompanha a respiração do corpo (24.9): alguns milímetros.
	_check("a câmera não se mexe com o mouse, o analógico e o andar (%.0f mm, %.2f graus)" % [moved * 1000.0, rad_to_deg(turned)],
			moved < 0.02 and turned < deg_to_rad(0.4))
	_check("e você fica parado", player.global_position.distance_to(spot) < 0.02)

	print("== o que ela mostra ==")
	print("  ", _texts())
	_check("o nome e o mesmo estado da plaquinha", _texts().contains("Inventado 1") and _texts().contains(friend.status_text()))
	_check("a cor do estado é a da plaquinha", _sheet()._sheet._state.get_theme_color("font_color") == npc._status_color())
	_check("três jogos, com as horas", _texts().contains("Recente 0 | 12 h | Recente 1 | 5 h | Recente 2 | 45 min")
			and not _texts().contains("Recente 3"))
	_check("as três ações", _buttons() == ["Conversar na Steam", "Ir até a porta do jogo", "Esconder este amigo"])
	_check("sem foto, a inicial", _sheet()._sheet._initial.text == "I" and _sheet()._sheet._plain.visible)
	var size: Vector2 = _sheet()._sheet.get_child(0).size
	_check("tudo cabe no espaço dela (%s)" % size, size.x == 400.0 and size.y <= 520.0)

	print("== teclado ==")
	_check("o foco começa em Conversar", _focused() == "Conversar na Steam")
	await _key(KEY_DOWN)
	_check("para baixo: a porta", _focused() == "Ir até a porta do jogo")
	await _key(KEY_DOWN)
	_check("para baixo: esconder", _focused() == "Esconder este amigo")
	await _key(KEY_UP)
	await _key(KEY_UP)
	_check("para cima: volta", _focused() == "Conversar na Steam")
	var asked: Array = steam._backend.chat_requests
	asked.clear()
	await _key(KEY_ENTER)
	_check("Enter pede a conversa à Steam, uma vez, e a ficha continua", asked == [_id(1)] and _sheet() != null)
	for key: Key in [KEY_TAB, KEY_M]:
		await _key(key)
	_check("o Tab e o M não abrem a busca nem o mapa", not player.get_game_search().is_open() and not player.get_world_map().is_open())
	await _key(KEY_ESCAPE)
	_check("o Esc fecha, e o menu não abre", not player.get_pause_menu().is_open())
	await _check_free("Esc", _id(1))
	_check("  e a plaquinha volta", npc._plate.shown)

	print("== controle ==")
	await _open_on(friend)
	asked.clear()
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check("o direcional anda", _focused() == "Ir até a porta do jogo")
	await _pad(JOY_BUTTON_DPAD_UP)
	await _pad(JOY_BUTTON_A)
	_check("A pede a conversa", asked == [_id(1)])
	for button: JoyButton in [JOY_BUTTON_Y, JOY_BUTTON_BACK]:
		await _pad(button)
	_check("Y e View não abrem nada", not player.get_game_search().is_open() and not player.get_world_map().is_open())
	await _pad(JOY_BUTTON_START)
	_check("Menu fecha a ficha, como o Esc, e não abre a pausa", not player.get_pause_menu().is_open())
	await _check_free("Menu", _id(1))
	await _open_on(friend)
	await _pad(JOY_BUTTON_B)
	await _check_free("B", _id(1))

	print("== mouse ==")
	await _open_on(friend)
	asked.clear()
	await _click_at(Vector2(4.0, 4.0))
	_check("um clique fora não faz nada", _sheet() != null and asked.is_empty())
	await _click("Conversar na Steam")
	_check("um clique pede a conversa", asked == [_id(1)])

	print("== a conversa recusada ==")
	var real: Object = steam._backend
	steam._backend = Refuses.new()
	await _click("Conversar na Steam")
	_check("diz que não deu, na própria ficha", _texts().contains("Não consegui abrir a conversa"))
	size = _sheet()._sheet.get_child(0).size
	_check("  e ainda cabe (%s)" % size, size.y <= 520.0)
	steam._backend = real
	await _click("Conversar na Steam")
	_check("deu certo depois: o aviso sai", not _texts().contains("Não consegui"))

	print("== a porta do jogo ==")
	var guide := get_first_node_in_group("route_guide")
	guide.clear_route()
	await _click("Ir até a porta do jogo")
	_check("a faixa de luz acende até a porta dele", guide.has_route()
			and guide.get_target_position().distance_to(doors[0].global_position) < 0.01)
	await _check_free("a porta", _id(1))
	guide.clear_route()
	await _open_on(_friend(1, NOWHERE_ID))
	_check("um jogo sem lugar no hub: sem a ação da porta", _buttons() == ["Conversar na Steam", "Esconder este amigo"])
	await _open_on(_friend(1))
	_check("sem jogo: também não", _buttons() == ["Conversar na Steam", "Esconder este amigo"])
	await _open_on(_friend(1, shelf_game))
	_check("um jogo da estante: a ação aparece", _sheet() != null and _buttons().size() == 3)
	if _sheet() != null:
		await _key(KEY_DOWN)
		await _key(KEY_ENTER)
		_check("  e a faixa vai até a estante", guide.has_route()
				and guide.get_target_position().distance_to(castle.get_shelf().global_position) < 0.01)
		guide.clear_route()

	print("== nomes estranhos ==")
	# Como a Steam os manda: quebras de linha de todo tipo, texto invertido, vazio, comprido.
	var strange: Dictionary[String, String] = {
			"Um\u2028Dois\u2028Tres\u2028Quatro\u2028Cinco\u2028Seis": "UmDoisTresQuatroCincoSeis",
			"Um\rDois\nTres\r\nQuatro\u0085Cinco": "UmDoisTresQuatroCinco",
			"\u202eodarT": "odarT", "": "?", "\n \u2029": "?", "[b]%s[/b]": "[b]%s[/b]", "W".repeat(32): "W".repeat(32)}
	for raw: String in strange:
		var told: Array[SteamFriend] = service.parse_players({"response": {"players": [{"steamid": _id(1), "personaname": raw,
				"personastate": 1, "gameextrainfo": "Jogo\nde\u2028fora\rda Steam"}]}})
		_check("\"%s\" chega limpo, e o jogo também" % raw.c_escape(), told[0].name == strange[raw]
				and told[0].game_name == "Jogodeforada Steam")
		told[0].game_id = NOWHERE_ID
		await _open_on(told[0])
		_check("  a ficha o mostra", _sheet() != null and _sheet()._sheet._name.text == strange[raw])
		_sheet()._sheet.ask_to_hide(true)
		await _frames(2)
		_check("  e cabe, também na pergunta (%.0f)" % _sheet()._sheet.get_child(0).size.y, _sheet()._sheet.get_child(0).size.y <= 520.0)
	_check("sem nome nenhum: \"?\"", service.parse_players({"response": {"players": [{"steamid": _id(1)}]}})[0].name == "?")

	print("== pulando e correndo ==")
	await _open_on(_friend(1))
	_sheet().close()
	npc = crowd.body_of(_id(1))
	await _frames(20)
	npc.interact(player)
	var wanted: Vector2 = _sheet().screen_size
	var there: Transform3D = _sheet().transform
	_sheet().close()
	await _frames(3)
	player._camera_feel._sprint_fov = 5.0
	camera.fov = 80.0  # como quem chega correndo
	npc.interact(player)
	_check("correndo, o painel nasce do mesmo tamanho e no mesmo lugar", _sheet() != null and _sheet().screen_size.is_equal_approx(wanted)
			and _sheet().transform.origin.distance_to(there.origin) < 0.02)
	_sheet().close()
	await _frames(30)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(8)
	_check("(você está no ar)", not player.is_on_floor())
	npc.interact(player)
	_check("no ar, ela não abre", _sheet() == null and hud.visible)
	await _frames(60)
	npc.interact(player)
	_check("de volta ao chão, abre", player.is_on_floor() and _sheet() != null)

	print("== sem nada para mostrar ==")
	recents._recent.clear()
	await _open_on(_friend(1))
	print("  ", _texts())
	_check("uma frase, e nenhum jogo inventado", _texts().contains("Nada das duas últimas semanas") and not _texts().contains(" h"))

	print("== esconder ==")
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	print("  ", _texts())
	_check("pergunta antes, e diz onde desfazer", _texts().contains("Configurações › Amigos") and _buttons() == ["Cancelar", "Esconder"])
	_check("  o foco começa em Cancelar", _focused() == "Cancelar")
	await _key(KEY_ESCAPE)
	_check("  Esc volta às ações, sem esconder", _sheet() != null and _buttons().size() == 2 and app.get_hidden_friends().is_empty())
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	_check("  Cancelar também", _sheet() != null and _buttons().size() == 2 and app.get_hidden_friends().is_empty())
	await _key(KEY_ENTER)
	await _key(KEY_DOWN)
	npc = crowd.body_of(_id(1))
	await _key(KEY_ENTER)
	_check("  Esconder: ele some aos poucos (%.2f)" % npc.get_alpha(), app.get_hidden_friends() == PackedStringArray([_id(1)])
			or app.get_hidden_friends().has(_id(1)))
	_check("  (o corpo não some de estalo)", npc.get_alpha() > 0.0 and not npc.is_shown())
	await _check_free("esconder", _id(1))
	app.show_friend(_id(1))
	return true


# --- O que acontece com ela aberta -------------------------------------------------------------------

func _check_events() -> bool:
	recents._recent.clear()
	var id := _id(2)
	print("== o amigo ==")
	await _open_on(_friend(2))
	_check("aberta", _sheet() != null)
	_tell([] as Array[SteamFriend])
	await _check_free("ele sai da Steam", id)

	await _open_on(_friend(2))
	_tell([_friend(2, doors[1].app_id)] as Array[SteamFriend])
	await _check_free("abre um jogo com porta, e vai para lá", id)

	await _open_on(_friend(2))
	_tell([_friend(2, NOWHERE_ID)] as Array[SteamFriend])
	await _frames(2)
	_check("abre um jogo sem lugar no hub: fica, e a ficha conta", _sheet() != null and _texts().contains("Jogando Jogo Inventado"))
	_tell([_friend(2, NOWHERE_ID + 7)] as Array[SteamFriend])
	await _frames(2)
	_check("troca por outro: também", _sheet() != null and _texts().contains("Jogo Inventado %d" % ((NOWHERE_ID + 7) % 1000)))
	_tell([_friend(2, 0, SteamFriend.Status.AWAY)] as Array[SteamFriend])
	await _frames(2)
	_check("em pé, fica ausente: vai para um banco, e ela fecha", _sheet() == null)
	await _check_free("ausente", id)
	_check("já sentado, ela abre", await _open_on_bench(_friend(2)))
	_tell([_friend(2, 0, SteamFriend.Status.AWAY)] as Array[SteamFriend])
	await _frames(2)
	_check("  fica ausente: ele não sai do lugar, e a ficha diz", _sheet() != null and _texts().contains("Ausente")
			and _sheet()._sheet._state.get_theme_color("font_color") == crowd.body_of(id)._status_color())
	_sheet().close()
	await _check_free("ausente no banco", id)

	await _open_on(_friend(2, doors[1].app_id))
	await _key(KEY_DOWN)
	_check("na porta, com o foco em \"Ir até a porta\"", _focused() == "Ir até a porta do jogo")
	_tell([_friend(2, doors[2].app_id)] as Array[SteamFriend])
	await _check_free("na porta, troca de jogo e vai para a outra", id)

	await _open_on(_friend(2))
	app.hide_friend(id)
	await _check_free("é escondido nas Configurações", id)
	app.show_friend(id)

	print("== o que chega depois ==")
	await _open_on(_friend(2))
	await _key(KEY_DOWN)
	_check("antes: sem jogos e sem foto", _texts().contains("Nada das duas") and _sheet()._sheet._plain.visible)
	_played(2, [60])
	recents.changed.emit()
	await _frames(2)
	_check("os jogos entram na ficha aberta, e o foco não se mexe", _texts().contains("Recente 0 | 1 h") and _focused() == "Esconder este amigo")
	var photo := ImageTexture.create_from_image(Image.create_empty(64, 64, false, Image.FORMAT_RGB8))
	service._avatars[id] = photo
	crowd.body_of(id).friend.avatar_url = "https://exemplo.invalido/foto.jpg"
	service.avatar_ready.emit(id, photo)
	await _frames(2)
	_check("a foto também", _sheet()._sheet._photo.texture == photo and not _sheet()._sheet._plain.visible)
	service._avatars.erase(id)
	# O jogo dele perde o lugar no hub com o foco no botão da porta.
	_sheet()._sheet.show_friend(_friend(2, 1), Color.WHITE, [] as Array[RecentGame], true)
	_sheet()._sheet._door.grab_focus()
	_sheet()._sheet.show_friend(_friend(2), Color.WHITE, [] as Array[RecentGame], false)
	_check("o botão da porta some com o foco nele: o foco volta para Conversar", _focused() == "Conversar na Steam")

	print("== o hub ==")
	_check("o menu, o mapa, a busca e o metrô não podem abrir por cima", _sheet() != null
			and [player.get_pause_menu(), player.get_world_map(), player.get_game_search(), player.get_transit_panel()].all(func(panel: Node) -> bool:
				return not panel.can_open()) and not player.get_pause_menu().open_tab("Casa"))
	_sheet().close()
	await _frames(3)
	_check("  (fechada, os quatro podem)", [player.get_pause_menu(), player.get_world_map(), player.get_game_search(),
			player.get_transit_panel()].all(func(panel: Node) -> bool: return panel.can_open()))
	await _check_behind(id)
	await _open_on(_friend(2))
	hud.show_message("Um aviso", "Que chega no meio", 0)
	await _frames(2)
	_check("um aviso que chega espera o HUD voltar", not hud.visible and _sheet() != null)
	window.sleep(false)
	for i: int in 5:
		await process_frame
	window.wake()
	await _check_free("o hub dorme e acorda", id)
	await _open_on(_friend(2))
	window.sleep(false)
	root.get_node("GameLauncher").game_started.emit(doors[0].app_id, null)
	_tell([_friend(2, doors[1].app_id)] as Array[SteamFriend])
	for i: int in 5:
		await process_frame
	window.wake()
	await _check_free("um jogo aberto por fora, e ele também mudou", id)
	hud.visible = false
	await _open_on(_friend(2))
	_check("com o HUD escondido, ela abre igual", _sheet() != null)
	await _key(KEY_ESCAPE)
	await _check_free("HUD escondido", id)

	print("== você ==")
	await _open_on(_friend(2))
	player.teleport_to(Transform3D(Basis.IDENTITY, player.global_position + Vector3(0.0, 0.1, 6.0)))
	await _check_free("você é levado para outro lugar", id)
	await _open_on(_friend(2))
	await player.travel_to(doors[0].get_arrival_transform(), "", 0.05, 0.05)
	await _check_free("uma viagem", id)
	app.set_view("third")
	await _frames(3)
	await _press_e()
	_check("no meio da troca de visão, ela não abre (a câmera ainda anda)", _sheet() == null)
	app.set_view("first")
	await create_timer(1.0).timeout

	print("== a cidade ==")
	await _open_on(_friend(2))
	app.set_quality("leve")
	await _frames(5)
	app.set_quality("alta")
	await _frames(5)
	_check("a qualidade troca, e ela continua", _sheet() != null)
	_sheet().queue_free()
	await _check_free("ela some sem avisar", id)
	await _open_on(_friend(2))
	service.restart()
	await _check_free("a chave trocada: ninguém mais está aqui", id)
	load("res://tests/quiet_friends.gd").install(root)
	await _open_on(_friend(2))
	_sheet().close()
	return true


## O hub atrás de outra janela (a conversa da Steam, um jogo de fora) com a ficha aberta.
func _check_behind(id: String) -> void:
	print("== o hub atrás de outra janela ==")
	await _open_on(_friend(2))
	var real: Callable = player.focus_checker
	var asked: Array = steam._backend.chat_requests
	asked.clear()
	var questions: Array[int] = [0]  # uma lista: a função de dentro não muda um número de fora
	player.focus_checker = func() -> bool:
		questions[0] += 1
		return false
	await _pad(JOY_BUTTON_A)
	_check("o A do controle não pede a conversa", asked.is_empty())
	await _pad(JOY_BUTTON_B)
	_check("  nem o B fecha a ficha", _sheet() != null)
	questions[0] = 0
	_tell([] as Array[SteamFriend])
	await _frames(3)
	# Sem janela, o modo do mouse não muda: aí só se vê que a pergunta foi feita.
	_check("ele sai da Steam: ela fecha, e o mouse continua solto", _sheet() == null and questions[0] == 1
			and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	player.focus_checker = real
	await _frames(3)
	_check("  de volta ao hub, ainda solto", Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	await _click_at(Vector2(200.0, 200.0))
	await _check_free("  e um clique na janela o prende", id)
	await _open_on(_friend(2))
	await _pad(JOY_BUTTON_A)
	_check("com o hub na frente, o A pede a conversa", asked == [id])
	_sheet().close()
	await _frames(3)


func _open_on_bench(friend: SteamFriend) -> bool:
	_tell([friend] as Array[SteamFriend])
	var person: RefCounted = crowd._people[friend.steam_id]
	await _settle(int(friend.steam_id.right(5)) - 100)
	for berth: RefCounted in crowd._berths:
		if berth.stop.seat <= 0.0 or not berth.held_by.is_empty():
			continue
		crowd._take(person, berth)
		crowd._place_now(person)
		crowd.hold(friend.steam_id, 100000.0)
		await _frames(2)
		for turn: float in [0.0, 30.0, -30.0, 60.0, -60.0]:
			if await _stand_by(person.npc, 1.9, turn):
				await _press_e()
				return _sheet() != null
	return false


## A cidade se refaz: os corpos se vão, todos, com a ficha aberta. É a última parte: não há mais amigos.
func _check_end() -> bool:
	await _open_on(_friend(2))
	_check("aberta", _sheet() != null)
	crowd.queue_free()
	await _frames(3)
	_check("os amigos se vão com a cidade: ela fecha, e você está livre", root.find_children("*", "FriendSheet3D", true, false).is_empty()
			and player._sheet == null and hud.visible and not player.is_overlay_open())
	return true


# --- Quem é parado no caminho ----------------------------------------------------------------------------

func _check_on_the_way() -> bool:
	recents._recent.clear()
	_tell([_friend(3)] as Array[SteamFriend])
	var npc := await _settle(3)
	var person: RefCounted = crowd._people[_id(3)]
	crowd.set_process(false)
	npc.set_process(false)
	for by_time: bool in [false, true]:
		print("== parado por trás, e solto %s ==" % ("pelo fim do tempo" if by_time else "ao fechar"))
		player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 400.0)))
		var limit := 4000
		while limit > 0 and not (person.walker.act == FriendSteps.Act.WALKING and person.walker.velocity.length() > 0.9
				and person.walker.left() > 6.0):
			_step(npc, 0.05)
			limit -= 1
		_check("ele está andando", limit > 0)
		var behind: Vector3 = npc.global_position - npc.global_basis.z * 1.6
		player.set_physics_process(false)
		player.teleport_to(Transform3D(Basis.looking_at(npc.global_basis.z), behind + Vector3.UP * 0.02))
		await process_frame
		_step(npc, 0.02)
		if by_time:
			crowd.hold(_id(3), 4.0)
		else:
			npc.interact(player)
			_check("a ficha abre", _sheet() != null)
			_sheet().set_process(false)  # o relógio é do teste
			crowd.hold(_id(3), 100.0)
		for i: int in 35:
			_step(npc, 0.1)
		var off := absf(wrapf(_figure_yaw(npc) - _yaw_to(npc, player), -PI, PI))
		_check("ele para e se vira para você (faltam %.0f graus)" % rad_to_deg(off), off < deg_to_rad(20.0)
				and person.walker.velocity.length() < 0.01)
		_check("  e não se dá por preso", person.walker.stuck == 0.0 and not person.is_moving)
		if not by_time:
			for i: int in 400:  # 40 s: mais que o GIVE_UP e o LAST_RESORT
				_step(npc, 0.1)
			_check("  nem depois de 40 s", person.walker.stuck == 0.0 and not person.is_moving and npc.get_alpha() == 1.0
					and person.hold > 0.0 and person.walker.act == FriendSteps.Act.WALKING)
			_sheet().close()
		# Você sai de trás dele, para ele ter por onde ir.
		player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 400.0)))
		var last := _figure_yaw(npc)
		var fastest := 0.0
		var backwards := 0.0
		var walked := 0.0
		for i: int in 400:
			_step(npc, 0.02)
			var yaw := _figure_yaw(npc)
			fastest = maxf(fastest, absf(wrapf(yaw - last, -PI, PI)) / 0.02)
			last = yaw
			var speed: Vector3 = person.walker.velocity
			walked += speed.length() * 0.02
			if speed.length() > 0.5:  # nos primeiros passos ele ainda está se virando, como sempre
				backwards = maxf(backwards, absf(wrapf(atan2(speed.x, speed.z) - yaw, -PI, PI)))
		_check("solto, volta a andar (%.1f m em 8 s)" % walked, walked > 3.0)
		_check("  sem tranco (gira no máximo a %.0f graus por segundo)" % rad_to_deg(fastest), fastest < deg_to_rad(320.0))
		_check("  e nunca de costas (no máximo a %.0f graus de para onde vai)" % rad_to_deg(backwards), backwards < deg_to_rad(90.0))
		player.set_physics_process(true)
	await _check_sitting(npc, person)
	npc.set_process(true)
	crowd.set_process(true)
	await _frames(2)
	return true


## Parado enquanto recua até o banco: ele termina de sentar, sem se virar para você no meio.
func _check_sitting(npc: Node3D, person: RefCounted) -> void:
	print("== parado enquanto senta ==")
	player.set_physics_process(false)
	var walker: RefCounted = person.walker
	var tried := 0
	for berth: RefCounted in crowd._berths:
		if berth.stop.seat <= 0.0 or not berth.held_by.is_empty() or tried == 4:
			continue
		tried += 1
		crowd._take(person, berth)
		crowd._place_now(person)
		walker.spot = berth.entry()
		walker._back = 0.0
		walker.seated = 0.0
		crowd._steps._begin(walker, FriendSteps.Act.SITTING)
		crowd._set_hold(person, 0.0)
		crowd._show_pose(person)
		var side: Vector3 = berth.spot().basis.z.rotated(Vector3.UP, deg_to_rad(80.0))
		player.teleport_to(Transform3D(Basis.looking_at(-side), npc.global_position + side * 1.6))
		await process_frame
		_step(npc, 0.02)
		_step(npc, 0.02)
		crowd.hold(_id(3), 100.0)
		var last := _figure_yaw(npc)
		var most := 0.0
		for i: int in 250:
			_step(npc, 0.02)
			var yaw := _figure_yaw(npc)
			most = maxf(most, absf(wrapf(yaw - last, -PI, PI)))
			last = yaw
		_check("banco %d: sentou, sem tranco (no máximo %.1f graus num quadro)" % [tried, rad_to_deg(most)],
				walker.seated == 1.0 and most < deg_to_rad(5.0))
	_check("quatro bancos", tried == 4)
	crowd.hold(_id(3), 0.0)
	player.set_physics_process(true)


func _step(npc: Node3D, delta: float) -> void:
	crowd.advance(delta)
	npc._process(delta)


func _figure_yaw(npc: Node3D) -> float:
	return AvatarMotion.yaw_of(npc._figure.global_basis)


func _yaw_to(npc: Node3D, who: Node3D) -> float:
	var way := who.global_position - npc.global_position
	return atan2(way.x, way.z)


# --- O lugar do painel ----------------------------------------------------------------------------------------

## O que se vê na cidade: [malha, lugar, caixa no mundo].
var _things: Array[Array] = []
var _faces: Dictionary[Mesh, PackedVector3Array] = {}
## Quantas fichas não couberam no lado direito, à distância preferida.
var _squeezed: int = 0


func _check_places() -> bool:
	recents._recent.clear()
	_gather(city)
	print("  %d malhas na cidade" % _things.size())
	Engine.physics_ticks_per_second = 240  # só para o teste andar mais depressa
	_tell([_friend(4)] as Array[SteamFriend])
	await _settle(4)
	var id := _id(4)
	var person: RefCounted = crowd._people[id]
	for third: bool in [false, true]:
		app.set_view("third" if third else "first")
		await create_timer(1.0).timeout
		_tell([_friend(4)] as Array[SteamFriend])
		await _settle(4)
		for place: FriendPlace in city.get_friend_places():
			for kind: FriendPlace.Kind in [FriendPlace.Kind.BENCH, FriendPlace.Kind.VIEW, FriendPlace.Kind.PAIR, FriendPlace.Kind.STAND]:
				var berths: Array = crowd._berths.filter(func(berth: RefCounted) -> bool:
						return berth.place == place and berth.stop.kind == kind and (berth.held_by.is_empty() or berth.held_by == id))
				if berths.is_empty():
					continue
				var tried: Array = []
				for i: int in range(0, berths.size(), maxi(berths.size() / 4, 1)):
					crowd._let_go(person)
					crowd._take(person, berths[i])
					crowd._place_now(person)
					crowd.hold(id, 100000.0)
					person.npc.vanish()
					person.npc.fade_in()
					person.npc._advance_fade(1.0)
					tried.append_array(await _try_around(person.npc))
				_report("%s, %s %s" % ["3ª pessoa" if third else "1ª pessoa", "vila" if not place.categories.is_empty() else "praça",
						FriendPlace.Kind.keys()[kind]], tried)
		var at_doors: Array = []
		for i: int in range(0, doors.size(), maxi(doors.size() / 14, 1)):
			_tell([_friend(4, doors[i].app_id)] as Array[SteamFriend])
			person.npc._advance_fade(1.0)
			at_doors.append_array(await _try_around(await _settle(4)))
		_report("%s, portas" % ("3ª pessoa" if third else "1ª pessoa"), at_doors)
		_tell([_friend(4, shelf_game)] as Array[SteamFriend])
		person.npc._advance_fade(1.0)
		_report("%s, castelo" % ("3ª pessoa" if third else "1ª pessoa"), await _try_around(await _settle(4)))
	app.set_view("first")
	Engine.physics_ticks_per_second = 60
	_check("em lugares apertados, ela procurou outro lugar (%d vezes)" % _squeezed, _squeezed >= 5)
	return true


func _report(what: String, tried: Array) -> void:
	var wrong := tried.filter(func(problem: String) -> bool: return not problem.is_empty())
	_check("%s: %d fichas, %d com problema" % [what, tried.size(), wrong.size()], tried.size() > 1 and wrong.is_empty())
	for problem: String in wrong.slice(0, 6):
		print("      ", problem)


## Abre a ficha de alguns pontos em volta dele. "" = tudo certo; senão, o problema.
func _try_around(npc: Node3D) -> Array:
	var problems: Array = []
	for view: Vector2 in [Vector2(1.9, 0.0), Vector2(1.3, 40.0), Vector2(2.8, -50.0), Vector2(1.0, 80.0), Vector2(1.6, -80.0),
			Vector2(3.2, 70.0), Vector2(1.4, 120.0), Vector2(1.4, -120.0)]:
		if not await _stand_by(npc, view.x, view.y):
			continue
		npc._update_attention(0.05)
		npc.interact(player)
		if _sheet() == null:
			problems.append("não abriu a %s de %s" % [view, npc.global_position])
			continue
		problems.append(_problem_with(npc, _sheet(), "%s, %.1f m, %.0f graus" % [npc.global_position, view.x, view.y]))
		var there: Vector3 = camera.global_transform.affine_inverse() * _sheet().global_position
		if there.x < 0.0 or there.z > -_sheet().DISTANCES[0] + 0.01:
			_squeezed += 1
		_sheet().close()
	return problems


func _problem_with(npc: Node3D, sheet: Node3D, where: String) -> String:
	var size: Vector2 = sheet.screen_size
	var box := AABB(Vector3(-size.x / 2.0, -size.y / 2.0, -0.005), Vector3(size.x, size.y, 0.01))
	var to_sheet := sheet.global_transform.affine_inverse()
	var eye := to_sheet * camera.global_position
	# A janela: inteiro à vista, de frente, e o texto do tamanho do HUD.
	var frame := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	var seen := Rect2(camera.unproject_position(sheet.global_position), Vector2.ZERO)
	for x: float in [-0.5, 0.5]:
		for y: float in [-0.5, 0.5]:
			seen = seen.expand(camera.unproject_position(sheet.to_global(Vector3(x * size.x, y * size.y, 0.0))))
	if not frame.encloses(seen):
		return "%s: sai da janela %s" % [where, seen]
	if absf(seen.size.y / sheet.PIXELS.y - 1.0) > 0.15:
		return "%s: o texto fica a %.2f do tamanho do HUD" % [where, seen.size.y / sheet.PIXELS.y]
	if eye.normalized().z < cos(deg_to_rad(30.0)):
		return "%s: não está virado para você" % where
	# Olhando para baixo (ele sentado, ou de perto), o painel desce junto para caber na janela.
	if absf(sheet.global_position.y - camera.global_position.y) > 0.55:
		return "%s: fora da altura dos olhos (%.2f m)" % [where, sheet.global_position.y - camera.global_position.y]
	# O corpo dele: não entra nele, nem o tapa.
	var top := npc.global_position + Vector3.UP * float(npc._gaze_height)
	var chest := npc.global_position + Vector3.UP * (float(npc._gaze_height) - 0.35)
	var covered := func(point: Vector3) -> bool: return seen.has_point(camera.unproject_position(point))
	if covered.call(top) or covered.call(chest):
		return "%s: tapa o amigo" % where
	for h: float in [0.2, 0.6, 1.0, 1.4]:
		if box.grow(0.25).has_point(to_sheet * (npc.global_position + Vector3.UP * h)):
			return "%s: entra no corpo dele" % where
	# O que se vê: nada atravessa o painel, e nada passa entre ele e os seus olhos.
	var sight := box.expand(eye)
	var points: Array[Vector3] = []
	for x: float in [-0.48, 0.0, 0.48]:
		for y: float in [-0.48, 0.0, 0.48]:
			points.append(Vector3(x * size.x, y * size.y, 0.0))
	var world_sight := sheet.global_transform * sight
	for thing: Array in _things:
		if not (thing[2] as AABB).intersects(world_sight) or not is_instance_valid(thing[0]) or not thing[0].is_visible_in_tree():
			continue
		var place: Transform3D = to_sheet * (thing[0] as Node3D).global_transform
		var mesh: Mesh = thing[1]
		if not (place * mesh.get_aabb()).intersects(sight):
			continue
		if not _faces.has(mesh):
			_faces[mesh] = mesh.get_faces()
		var faces := _faces[mesh]
		for f: int in range(0, faces.size(), 3):
			var a := place * faces[f]
			var b := place * faces[f + 1]
			var c := place * faces[f + 2]
			if not AABB(a, Vector3.ZERO).expand(b).expand(c).grow(0.0001).intersects(sight):
				continue
			if _touches(box, a, b, c):
				return "%s: entra em %s" % [where, (thing[0] as Node).get_path().get_concatenated_names().right(110)]
			for point: Vector3 in points:
				if Geometry3D.segment_intersects_triangle(eye, point, a, b, c) != null and _is_solid(sheet, point):
					return "%s: fica atrás de %s" % [where, (thing[0] as Node).get_path().get_concatenated_names().right(110)]
	return ""


## O que há no caminho até o painel segura uma pessoa? O que não segura não o tapa: ele é
## desenhado por cima.
func _is_solid(sheet: Node3D, point: Vector3) -> bool:
	if not sheet._quad.material_override.no_depth_test:
		return true
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, sheet.to_global(point), 1)
	ray.hit_from_inside = true
	return not root.world_3d.direct_space_state.intersect_ray(ray).is_empty()


func _touches(box: AABB, a: Vector3, b: Vector3, c: Vector3) -> bool:
	var shape := PackedVector3Array([a, b, c])
	for axis: int in 3:
		var way := Vector3.ZERO
		way[axis] = 1.0
		for plane: Plane in [Plane(way, box.end[axis]), Plane(-way, -box.position[axis])]:
			shape = Geometry3D.clip_polygon(shape, plane)
			if shape.is_empty():
				return false
	return true


## Todas as malhas paradas da cidade, menos gente (que se mexe: a física cuida dela).
func _gather(node: Node) -> void:
	var script := node.get_script() as Script
	if node == player or (script != null and script.get_global_name() in [&"FriendNpc", &"CrewRobot"]):
		return
	var piece := node as MeshInstance3D
	if piece != null and piece.mesh != null and piece.skin == null and piece.is_visible_in_tree():
		_things.append([piece, piece.mesh, piece.global_transform * piece.mesh.get_aabb()])
	for child: Node in node.get_children():
		_gather(child)
