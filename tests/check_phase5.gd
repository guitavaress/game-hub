extends SceneTree
## Teste da Fase 5 com amigos FALSOS (não usa a chave de ninguém).

const FAKE_KEY := "CHAVE_FALSA_TESTE_123"
const DEFAULT_AVATAR := "https://avatars.steamstatic.com/fef49e7fa7e1997310d705b2a6158ff8dc1cdfeb_medium.jpg"

const FRIEND_LIST_JSON := """{"friendslist":{"friends":[
 {"steamid":"76561190000000001","relationship":"friend","friend_since":1},
 {"steamid":"76561190000000002","relationship":"friend","friend_since":1},
 {"steamid":"76561190000000003","relationship":"friend","friend_since":1}]}}"""

const SUMMARIES_JSON := """{"response":{"players":[
 {"steamid":"76561190000000001","personaname":"Ana","personastate":1,"gameid":"2379780","gameextrainfo":"Balatro","avatarmedium":"%s"},
 {"steamid":"76561190000000002","personaname":"Bruno","personastate":1,"gameid":"2379780","gameextrainfo":"Balatro"},
 {"steamid":"76561190000000003","personaname":"Carla","personastate":1,"gameid":"2379780","gameextrainfo":"Balatro"},
 {"steamid":"76561190000000004","personaname":"Duda","personastate":1},
 {"steamid":"76561190000000005","personaname":"Edu","personastate":3},
 {"steamid":"76561190000000006","personaname":"Fer","personastate":1,"gameid":"730","gameextrainfo":"Counter-Strike 2"},
 {"steamid":"76561190000000007","personaname":"Gabi","personastate":1,"gameid":"12884902733007126528","gameextrainfo":"Minecraft (fora da Steam)"},
 {"steamid":"76561190000000008","personaname":"Hugo","personastate":0},
 {"steamid":"76561190000000009","personaname":"Iris","personastate":6,"gameid":"489830","gameextrainfo":"The Elder Scrolls V: Skyrim Special Edition"}
]}}"""

const At := preload("res://tests/friends_at.gd")

var FS
var city: Node
var player
var failures := 0
var problems: Array = []


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)  # sem os amigos de verdade
	city = load("res://worlds/city/city.tscn").instantiate()
	root.add_child(city)
	for i in 30:
		await process_frame
	FS = root.get_node("FriendsService")
	player = city.get_node("Player")
	FS.problem.connect(func(m): problems.append(m))

	print("== SteamID detectado: ", root.get_node("SteamLibrary").get_current_steam_id())
	print("== config: amigos ligados? ", root.get_node("AppConfig").are_friends_enabled(),
		" | chave configurada? ", not root.get_node("AppConfig").get_web_api_key().is_empty())

	print("\n== leitura das respostas da API ==")
	var ids: PackedStringArray = FS.parse_friend_ids(JSON.parse_string(FRIEND_LIST_JSON))
	_check("3 amigos na lista", ids.size() == 3)
	var friends: Array = FS.parse_players(JSON.parse_string(SUMMARIES_JSON % DEFAULT_AVATAR))
	_check("9 fichas", friends.size() == 9)
	for f in friends:
		print("   %-5s status=%d game_id=%-8d | %s" % [f.name, f.status, f.game_id, f.status_text()])
	_check("gameid gigante (fora da Steam) vira 0, mas o nome fica", friends[6].game_id == 0 and friends[6].is_playing())

	print("\n== amigos na cidade ==")
	var typed: Array[SteamFriend] = []
	typed.assign(friends)
	FS._set_friends(typed)
	await process_frame
	var balatro := _portal(2379780)
	var skyrim := _portal(489830)
	var at_balatro := _npcs(balatro)
	var at_skyrim := _npcs(skyrim)
	var at_plaza := At.nowhere(self)
	print("   Balatro: ", at_balatro.map(func(n): return "%s@(%.1f,%.1f)" % [n.friend.name, n.position.x, n.position.z]))
	print("   Skyrim:  ", at_skyrim.map(func(n): return n.friend.name))
	print("   praça:   ", at_plaza.map(func(n): return "%s@(%.1f,%.1f)" % [n.friend.name, n.position.x, n.position.z]))
	_check("3 amigos na porta do Balatro", at_balatro.size() == 3)
	_check("Iris na porta do Skyrim", at_skyrim.size() == 1 and at_skyrim[0].friend.name == "Iris")
	var plaza_names := at_plaza.map(func(n): return n.friend.name)
	plaza_names.sort()
	_check("praça: Duda, Edu, Fer (CS2), Gabi (fora da Steam)", plaza_names == ["Duda", "Edu", "Fer", "Gabi"])
	_check("Hugo (offline) não aparece", not "Hugo" in plaza_names)
	var door_clear := true
	for n in at_balatro:
		if absf(balatro.to_local(At.crowd(self).where_is(n.friend.steam_id)).x) < 1.9:
			door_clear = false
	_check("ninguém bloqueia a porta (|x| >= 1,9 m)", door_clear)

	print("\n== olhar para um amigo ==")
	var ana = at_balatro[0]
	var here_by := Time.get_ticks_msec() + 10000  # o personagem carrega, e ela aparece aos poucos
	while ana.get_alpha() < 1.0 and Time.get_ticks_msec() < here_by:
		await process_frame
	var ana_pos: Vector3 = ana.global_position
	var portal_forward: Vector3 = balatro.global_transform.basis.z
	player.global_position = ana_pos + portal_forward * 3.0
	player.rotation.y = atan2(portal_forward.x, portal_forward.z)  # vira para a Ana
	player.get_node("Head").rotation.x = 0.0
	for i in 5:
		await physics_frame
	var look: String = player.get_hud().get_look_text()
	print("   HUD: '", look, "'")
	_check("HUD mostra 'Ana — Jogando Balatro'", look == "Ana — Jogando Balatro")

	print("\n== atualização: Ana, Bruno e Carla saíram do jogo ==")
	for f in typed:
		if f.game_id == 2379780:
			f.game_id = 0
			f.game_name = ""
	FS._set_friends(typed)
	await process_frame
	_check("porta do Balatro vazia", _npcs(balatro).size() == 0)
	_check("praça agora com 7", At.nowhere(self).size() == 7)

	print("\n== avatar (baixa o avatar padrão público da Steam) ==")
	var test_friend = typed[0]
	var avatar_path := "user://cache/avatars/%s.jpg" % test_friend.steam_id
	DirAccess.remove_absolute(ProjectSettings.globalize_path(avatar_path))
	FS._avatars.erase(test_friend.steam_id)
	var arrived := []
	FS.avatar_ready.connect(func(id, tex): arrived.append("%s %dx%d" % [id, tex.get_width(), tex.get_height()]))
	var immediate = FS.get_avatar(test_friend)
	var avatar_deadline := Time.get_ticks_msec() + 20000  # por tempo, como as esperas abaixo
	while arrived.is_empty() and Time.get_ticks_msec() < avatar_deadline:
		await process_frame
	_check("baixou o avatar", not arrived.is_empty() and immediate == null)
	print("   ", arrived)
	# limpa os avatares falsos do cache
	for f in typed:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://cache/avatars/%s.jpg" % f.steam_id))

	print("\n== chave falsa -> erro 403, sem vazar a chave ==")
	problems.clear()
	FS._api_key = FAKE_KEY
	FS._steam_id = "76561197960435530"
	FS._enabled = true
	FS._friend_list_ms = -1
	FS._problem = ""
	# Se a consulta "de verdade" (com a sua chave do config.cfg) ainda estiver em
	# andamento, o refresh() seria ignorado: espera ela terminar primeiro.
	# As esperas são por TEMPO (até 20 s cada), e não por quadros: sem janela
	# a Godot roda centenas de quadros por segundo, e a Steam pode demorar.
	var deadline := Time.get_ticks_msec() + 20000
	while not FS._pending_kind.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	problems.clear()
	FS._problem = ""
	FS.refresh()
	deadline = Time.get_ticks_msec() + 20000
	while problems.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	print("   aviso: ", problems)
	_check("avisou chave inválida", not problems.is_empty() and "inválida" in problems[0])
	_check("parou de consultar", not FS._enabled)
	_check("a chave não aparece no aviso", not problems.is_empty() and not FAKE_KEY in problems[0])

	print("\n== sem chave: estado, não erro (Fase 18.4) ==")
	# Só na memória do AppConfig: o config.cfg e a chave do dono não são tocados.
	var app = root.get_node("AppConfig")
	var saved_key = app._config.get_value("steam", "web_api_key", "")
	var saved_enabled = app._config.get_value("steam", "friends_enabled", true)
	app._config.set_value("steam", "web_api_key", "")
	app._config.set_value("steam", "friends_enabled", true)
	while not FS._pending_kind.is_empty():
		await process_frame
	# A resposta da Steam com 3 amigos, e nenhum deles online (Fase 25.1).
	FS._set_friends([] as Array[SteamFriend])
	FS._pending_kind = "friends"
	FS._on_request_completed(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), FRIEND_LIST_JSON.to_utf8_buffer())
	_check("get_friend_ids() traz todos os amigos, também os offline", FS.get_friend_ids() == ids and FS.get_online_friends().is_empty())
	problems.clear()
	FS.restart()  # também cancela o pedido das fichas, que a resposta de cima começou
	_check("sem chave: get_friend_ids() fica vazio", FS.get_friend_ids().is_empty())
	await process_frame
	_check("sem chave: needs_key() é verdadeiro", FS.needs_key())
	_check("sem chave: nenhum aviso ao HUD", problems.is_empty() and FS.get_problem().is_empty())
	_check("sem chave: não consulta a Steam", not FS.is_enabled())
	app._config.set_value("steam", "friends_enabled", false)
	FS.restart()
	_check("amigos desligados de propósito: também sem aviso nem convite", not FS.needs_key() and problems.is_empty())
	app._config.set_value("steam", "web_api_key", saved_key)
	app._config.set_value("steam", "friends_enabled", saved_enabled)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## (Desde a 26.5 a porta de um RPG fica dentro da vila, e não direto na cidade.)
func _portal(app_id: int) -> Node:
	return city.find_child("Building_%d" % app_id, true, false).get_node("GamePortal")


func _npcs(portal: Node) -> Array:
	return At.door(self, portal)


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
