extends SceneTree
## Teste do DONO DOS CORPOS (FriendCrowd, Fase 27.5), na cidade montada:
##   - com 0, 1, 17, 40 e 64 amigos, com e sem a vila, nas três qualidades: um corpo por amigo NA
##     ÁRVORE INTEIRA, cada um onde a ordem da verdade manda, e nunca dois no mesmo ponto;
##   - a consulta igual não recria corpo, não muda destino e não faz ninguém piscar;
##   - todos os caminhos que mudam o destino de alguém: abrir e fechar um jogo, ficar ausente,
##     entrar e sair, esconder, o que jogou chegar depois, a qualidade, a cidade que se refaz, a
##     chave trocada, o hub dormir e acordar;
##   - where_is, hold e body_of;
##   - quem aparece nunca aparece em cima de você;
##   - os três pontos da revisão da 27.1: a turma da praça não se rearruma quando a lista muda; quem
##     está na porta não troca de personagem quando a casa muda; e da segunda fileira em diante os
##     pés ficam no chão.
##
## Este arquivo faz as contas (quantos e onde) na Alta. Os outros casos têm o arquivo deles, para
## correrem ao mesmo tempo na bateria: check_friend_crowd_qualidades (as contas na Média e na Leve),
## _caminhos, _portas (portas, voce, sono e casa), _praca e _praca_qualidades.
## Um caso só: ... -s res://tests/check_friend_crowd.gd -- caminhos
## Guarda o config.cfg antes e o devolve no fim (troca a qualidade).

const At := preload("res://tests/friends_at.gd")
const Probe := preload("res://tests/friend_places_probe.gd")
const CONFIG: String = "user://config.cfg"
const PLACE_ID: String = "rpg"
const NOWHERE_ID: int = 424242
## O mundo e as superfícies só dos pés (as calçadas).
const FEET: int = AvatarFeet.WORLD_MASK | (1 << (AvatarFeet.SURFACE_LAYER - 1))

var failures: int = 0
var fake: GDScript
var service: Node
var recents: Node
var app: Node
var city: Node
var crowd: Node3D
var village: Node
## Um jogo de RPG com porta, e um jogo de outra categoria com porta.
var rpg_door: Node3D
var other_door: Node3D


func _initialize() -> void:
	_run()


func _run() -> void:
	var backup := FileAccess.get_file_as_string(CONFIG)
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	fake = load("res://tests/fake_library.gd")
	service = root.get_node("FriendsService")
	recents = root.get_node("FriendRecents")
	app = root.get_node("AppConfig")
	app._config.set_value("steam", "hidden_friends", "")
	app.set_quality("alta")
	var only := _parts()
	var parts: Array[Array] = [["contas", _check_counts], ["qualidades", _check_other_qualities], ["caminhos", _check_paths], ["portas", _check_door_rows],
			["voce", _check_on_top_of_you], ["sono", _check_sleep], ["casa", _check_moving_house], ["dupla", _check_pair]]
	if not "praca" in only:
		await _make_city(true)
		for part: Array in parts:
			if part[0] in only:
				await (part[1] as Callable).call()
		await _drop_city()
	else:
		await _make_city(false)
		if "qualidades" in only:
			await _check_other_qualities()
		else:
			await _check_counts()
			_check_spares()
		await _drop_city()
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	print("\nRESULTADO: ", "TUDO OK" if failures == 0 else "%d FALHA(S)" % failures)
	quit()


## Os casos deste arquivo ("praca" = a cidade sem a vila).
func _parts() -> PackedStringArray:
	var only := OS.get_cmdline_user_args()
	return only if not only.is_empty() else PackedStringArray(["contas"])


func _check(what: String, passed: bool) -> void:
	print("  [%s] %s" % ["ok" if passed else "FALHOU", what])
	if not passed:
		failures += 1


func _make_city(with_village: bool) -> void:
	print("\n######## %s a vila" % ("com" if with_village else "sem"))
	var games: Array = fake.install(root, 60, true, true)
	if not with_village:
		var store := root.get_node("StoreInfo")
		for game: SteamGame in games:
			if root.get_node("GameCategories").get_category_id(game.app_id) == PLACE_ID:
				store._cache[str(game.app_id)]["tags"] = [Profiles.district("acao").tags[0]]
		fake.set_account(root, games)
	city = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await physics_frame
	crowd = At.crowd(self)
	crowd.set_process(false)  # o relógio é do teste
	village = null
	for place: Node in get_nodes_in_group("game_place"):
		village = place
	_check("a cidade tem um FriendCrowd só", get_nodes_in_group("friend_crowd").size() == 1 and (village != null) == with_village)
	rpg_door = null
	other_door = null
	for portal: Node3D in get_nodes_in_group("game_portal"):
		if portal.app_id <= 0:
			continue
		if root.get_node("GameCategories").get_category_id(portal.app_id) == PLACE_ID:
			rpg_door = portal if rpg_door == null else rpg_door
		else:
			other_door = portal if other_door == null else other_door


func _drop_city() -> void:
	service._set_friends([] as Array[SteamFriend])
	city.queue_free()
	await process_frame
	await process_frame


# --- Os amigos inventados ----------------------------------------------------------------

func _id(number: int) -> String:
	return "765611900000%05d" % (100 + number)


func _friend(number: int, game_id: int = 0, status: int = SteamFriend.Status.ONLINE) -> SteamFriend:
	var friend := SteamFriend.new()
	friend.steam_id = _id(number)
	friend.name = "Inventado %d" % number
	friend.status = status
	friend.game_id = game_id
	friend.game_name = "Jogo Inventado" if game_id > 0 else ""
	return friend


## Uma turma: de cada oito, um joga algo com porta, um joga algo que não está na cidade, um está
## ausente. Metade jogou RPG há pouco.
func _gang(count: int) -> Array[SteamFriend]:
	var friends: Array[SteamFriend] = []
	recents._recent.clear()
	for i: int in count:
		match i % 8:
			1:
				friends.append(_friend(i, other_door.app_id))
			3:
				friends.append(_friend(i, NOWHERE_ID))
			5:
				friends.append(_friend(i, 0, SteamFriend.Status.AWAY))
			_:
				friends.append(_friend(i))
		if i % 2 == 0:
			_played_rpg(i)
	return friends


func _played_rpg(number: int) -> void:
	var game := RecentGame.new()
	game.app_id = fake_rpg()
	game.minutes = 60
	recents._recent[_id(number)] = [game] as Array[RecentGame]


func fake_rpg() -> int:
	return rpg_door.app_id if rpg_door != null else NOWHERE_ID + 1


# --- O relógio e o que se vê ----------------------------------------------------------------

## Anda o tempo do passeio e dos corpos.
func _pass(seconds: float, step: float = 0.1) -> void:
	for i: int in ceili(seconds / step):
		crowd.advance(step)
		for person: RefCounted in crowd._people.values():
			person.npc._advance_fade(step)


## Espera todos aparecerem (os personagens carregam em outra linha).
func _settle() -> void:
	var limit := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < limit:
		_pass(0.2)
		await process_frame
		if crowd._people.values().all(func(person: RefCounted) -> bool: return person.npc.get_alpha() == 1.0):
			return


## Os corpos de amigo NA ÁRVORE INTEIRA, de quem quer que sejam.
func _all_bodies() -> Array:
	return root.find_children("*", "FriendNpc", true, false).filter(func(npc: Node) -> bool: return not npc.is_queued_for_deletion())


func _seen_bodies() -> Array:
	return _all_bodies().filter(func(npc: Node) -> bool: return npc.get_alpha() > 0.0)


func _place_of(steam_id: String) -> String:
	var spot: Vector3 = crowd.where_is(steam_id)
	if spot == Vector3.INF:
		return "nenhum"
	for door: Node in get_nodes_in_group("friend_door"):
		for i: int in 16:
			if door.friend_spot_at(i).origin.distance_to(spot) < 0.1:
				return "porta"
	for i: int in 56:
		if city._plaza_spare_spot(i).origin.distance_to(spot) < 0.01:
			return "sobra"
	for place: FriendPlace in city.get_friend_places():
		if place.holds(spot):
			return "vila" if not place.categories.is_empty() else "praça"
	return "perdido em %s" % spot


## Onde cada um está, e se é o lugar pedido.
func _snapshot() -> Dictionary:
	var all := {}
	for npc: Node in _all_bodies():
		var id: String = npc.friend.steam_id
		all[id] = [npc.get_instance_id(), npc.character, npc.get_alpha(), crowd.where_is(id), crowd._people[id].home, crowd._people[id].is_moving]
	return all


func _closest() -> float:
	var closest := INF
	var bodies := _seen_bodies()
	for a: int in bodies.size():
		for b: int in range(a + 1, bodies.size()):
			closest = minf(closest, bodies[a].global_position.distance_to(bodies[b].global_position))
	return closest


# --- Quantos e onde ------------------------------------------------------------------------------

func _check_counts() -> void:
	for count: int in [0, 1, 12, 17, 40, 64]:
		await _check_count(count, "alta")


func _check_other_qualities() -> void:
	for quality: String in ["media", "leve"]:
		app.set_quality(quality)
		for count: int in [0, 1, 12, 17, 40, 64]:
			await _check_count(count, quality)
	app.set_quality("alta")


func _check_count(count: int, quality: String) -> void:
	service._set_friends([] as Array[SteamFriend])
	_pass(1.0)
	await process_frame
	var friends := _gang(count)
	service._set_friends(friends)
	var wanted := mini(count, 56)
	var most: int = {"alta": 12, "media": 8, "leve": 4}[quality]
	# Onde cada um vai ficar, já na chegada (antes de alguém se mexer).
	var places := {}
	for friend: SteamFriend in friends:
		var place := _place_of(friend.steam_id)
		places[place] = places.get(place, 0) + 1
	print("  -- %d amigos, %s: %s" % [count, quality, places])
	_check("%d corpos na árvore, um por amigo" % wanted, _all_bodies().size() == wanted and _one_each())
	_check("cada um onde a ordem manda", _is_right(friends))
	await physics_frame
	var off := _off_ground()
	_check("na chegada, ninguém no ar nem enterrado %s" % [off], off.is_empty())
	await _settle()
	_check("todos à vista, e ninguém colado em ninguém (%.2f m)" % _closest(), _seen_bodies().size() == wanted and _closest() > 0.6)
	off = _off_ground()
	_check("e já passeando, ninguém no ar nem enterrado %s" % [off], off.is_empty())

	var before := _snapshot()
	service._set_friends(friends)
	var again: Array[SteamFriend] = []
	for friend: SteamFriend in friends:
		again.append(_friend(int(friend.steam_id.right(5)) - 100, friend.game_id, friend.status))
	again.reverse()
	service._set_friends(again)
	recents.changed.emit()
	crowd.ask_again()
	_check("a mesma lista, em outra ordem, não muda nada", _snapshot() == before)
	var busiest := 0
	for i: int in 300:
		_pass(0.1)
		# Quem está sumindo para mudar de lugar já não anda.
		busiest = maxi(busiest, crowd._people.values().filter(func(person: RefCounted) -> bool:
				return person.is_going() and not person.is_moving and not person.waits_turn).size())
	_check("até %d andando ao mesmo tempo (%d)" % [most, busiest], busiest <= most and (count < 40 or village == null or busiest == most))
	_check("e ainda um corpo por amigo", _all_bodies().size() == wanted and _one_each())
	await process_frame


func _one_each() -> bool:
	var seen := {}
	for npc: Node in _all_bodies():
		seen[npc.friend.steam_id] = true
	return seen.size() == _all_bodies().size()


## A ordem da verdade, refeita aqui.
func _is_right(friends: Array[SteamFriend]) -> bool:
	var plaza := 0
	var spare := 0
	var fine := true
	for friend: SteamFriend in friends:
		var place := _place_of(friend.steam_id)
		plaza += 1 if place == "praça" else 0
		spare += 1 if place == "sobra" else 0
		if friend.game_id == other_door.app_id:
			fine = fine and place == "porta"
		elif friends.size() > 56 and place == "nenhum":
			fine = fine and not friend.is_playing()
		elif friend.status == SteamFriend.Status.AWAY:
			fine = fine and (place in ["vila", "praça"] or village == null)
		elif village != null and recents.played_category(friend.steam_id, PLACE_ID):
			fine = fine and place == "vila"
		elif place == "vila":
			fine = fine and village != null
	if village != null:
		# Só transborda para a vila quem não coube no centro (limite 12).
		var strangers := 0
		for friend: SteamFriend in friends:
			if _place_of(friend.steam_id) == "vila" and friend.status == SteamFriend.Status.ONLINE \
					and not recents.played_category(friend.steam_id, PLACE_ID):
				strangers += 1
		return fine and plaza <= 12 and spare == 0 and (strangers == 0 or plaza == 12)
	return fine and plaza <= 12 and (spare == 0 or plaza == 12)


## Quem não tem o chão a 1 cm dos pés (sentado, os pés do lugar também ficam no chão). Quem ANDA sobe
## e desce o meio-fio por uma rampinha de um ponto da rota ao outro (FriendPlace.FINE): só ele pode
## estar entre os dois pisos, e só onde o piso muda a essa distância dos pés.
func _off_ground() -> Array[String]:
	var wrong: Array[String] = []
	for npc: Node3D in _all_bodies():
		var at := npc.global_position
		var person: RefCounted = crowd._people[npc.friend.steam_id]
		# Sentado (no banco ou na beira da fonte), o corpo recua SIT_BACK e os pés ficam à frente.
		var feet := npc.global_transform * Vector3(0.0, 0.0, AvatarRest.SIT_BACK * person.walker.seated)
		var low := _floor_under(npc, feet)
		var high := low
		if person.walker.act == crowd._steps.Act.WALKING and low != -INF:
			for i: int in 16:
				var side := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * (0.2 if i < 8 else 0.4)
				var near := _floor_under(npc, at + side)
				if near != -INF:
					low = minf(low, near)
					high = maxf(high, near)
		if at.y < low - 0.011 or at.y > high + 0.011:
			wrong.append("%s: %.3f" % [npc.friend.name, at.y - low])
	return wrong


func _floor_under(npc: Node3D, at: Vector3) -> float:
	var crossed: Array[RID] = []
	# O banco e a gente ficam por cima do chão: procura até o piso.
	for i: int in 8:
		var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.25, at + Vector3.DOWN * 0.6, FEET)
		query.exclude = crossed
		var hit := npc.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			break
		if hit["position"].y - at.y < 0.1:
			return hit["position"].y
		crossed.append(hit["rid"])
	return -INF


# --- Cada caminho que muda o destino -----------------------------------------------------------------

func _check_paths() -> void:
	print("\n== cada caminho que muda alguém de lugar ==")
	recents._recent.clear()
	var friends: Array[SteamFriend] = [_friend(0), _friend(1), _friend(2), _friend(3)]
	_played_rpg(0)
	service._set_friends(friends)
	await _settle()
	var id := _id(0)
	_check("quem jogou RPG está na vila, e os outros na praça", _place_of(id) == "vila"
			and range(1, 4).all(func(i: int) -> bool: return _place_of(_id(i)) == "praça"))
	var body: Node = crowd.body_of(id)
	# Os outros esperam: um passeio deles não é mudança de lugar.
	for i: int in range(1, 4):
		crowd.hold(_id(i), 100000.0)
	var others := _snapshot()
	others.erase(id)
	var rest_same := func() -> bool:
		var now := _snapshot()
		return others.keys().all(func(key: String) -> bool: return now[key][0] == others[key][0] and now[key][4] == others[key][4])

	friends[0].game_id = other_door.app_id
	service._set_friends(friends)
	_check("abriu um jogo: o destino dele já é a porta, e o corpo ainda some", _place_of(id) == "porta"
			and crowd.body_of(id) == body and body.get_alpha() == 1.0)
	_pass(0.2)
	_check("  (sumindo: %.1f)" % body.get_alpha(), body.get_alpha() < 1.0)
	await _settle()
	_check("  e aparece lá, o mesmo corpo", crowd.body_of(id) == body and body.global_position.distance_to(crowd.where_is(id)) < 0.01)
	_check("  na porta, a plaquinha não repete o nome do jogo", not body.show_game_name)
	_check("  e ninguém mais mudou de lugar", rest_same.call())
	for i: int in range(1, 4):
		crowd.hold(_id(i), 0.0)
	friends[0].game_id = 0
	service._set_friends(friends)
	await _settle()
	_check("fechou: volta para a vila", _place_of(id) == "vila" and crowd.body_of(id) == body and body.show_game_name)

	recents._recent.clear()
	recents.changed.emit()
	await _settle()
	_check("o RPG saiu das duas semanas: vai para a praça", _place_of(id) == "praça")
	_played_rpg(0)
	recents.changed.emit()
	await _settle()
	_check("e chegou depois: volta para a vila", _place_of(id) == "vila")

	friends[0].status = SteamFriend.Status.AWAY
	service._set_friends(friends)
	_pass(400.0)
	_check("ausente: senta e fica (%s)" % crowd.where_is(id), crowd._people[id].walker.seated == 1.0
			and crowd._people[id].walker.act == FriendSteps.Act.STILL and crowd.body_of(id) == body)
	var seat: Vector3 = crowd.where_is(id)
	service._set_friends(friends)
	_pass(400.0)
	_check("e não se levanta mais, nem com a lista de novo", crowd.where_is(id) == seat)
	friends[0].status = SteamFriend.Status.ONLINE
	service._set_friends(friends)
	_check("voltou: não some, só volta a passear", crowd.where_is(id) == seat and body.get_alpha() == 1.0)
	_pass(200.0)
	_check("  e passeia", crowd.where_is(id) != seat)

	app.hide_friend(id)
	_check("escondido: já não está aqui, e some aos poucos", crowd.where_is(id) == Vector3.INF and crowd.body_of(id) == null
			and is_instance_valid(body) and not body.is_queued_for_deletion())
	_pass(0.2)
	app.show_friend(id)
	service._set_friends(friends)
	_check("mostrado no meio do sumir: o mesmo corpo volta", crowd.body_of(id) == body and _all_bodies().size() == 4 and _one_each())
	await _settle()
	app.hide_friend(id)
	_pass(2.0)
	await process_frame
	_check("escondido de vez: o corpo se foi", _all_bodies().size() == 3)
	app.show_friend(id)
	service._set_friends(friends)
	await _settle()

	print("\n== segurar ==")
	_pass(60.0)
	_check("hold de quem não está: não", not crowd.hold("76561190000000999", 5.0) and crowd.where_is("76561190000000999") == Vector3.INF
			and crowd.body_of("76561190000000999") == null)
	var limit := 0.0
	while crowd._people[id].walker.act != FriendSteps.Act.WALKING and limit < 200.0:
		_pass(0.1)
		limit += 0.1
	_check("ele está andando", crowd._people[id].walker.act == FriendSteps.Act.WALKING)
	crowd.hold(id, 20.0)
	_pass(2.0)
	var at: Vector3 = crowd.where_is(id)
	_pass(16.0)
	_check("segurado: fica onde estava", crowd.where_is(id).distance_to(at) < 0.01)
	_pass(8.0)
	_check("solto pelo tempo: anda", crowd.where_is(id).distance_to(at) > 1.0)
	limit = 0.0
	while crowd._people[id].walker.velocity.length() < 1.0 and limit < 200.0:
		_pass(0.1)
		limit += 0.1
	var walker: Node = crowd.body_of(id)
	var going: bool = walker._velocity.length() > 1.0
	app.hide_friend(id)
	_check("some no meio do passo: as pernas param com ele", going and walker._velocity == Vector3.ZERO)
	app.show_friend(id)
	service._set_friends(friends)
	await _settle()
	await _check_no_bench()

	print("\n== a qualidade no meio do passeio ==")
	service._set_friends(_gang(40))
	await _settle()
	_pass(40.0)
	var bodies := _all_bodies()
	app.set_quality("leve")
	var walking := func() -> int: return crowd._people.values().filter(func(person: RefCounted) -> bool:
			return person.is_going() and not person.waits_turn and not person.is_moving).size()
	_check("da Alta para a Leve: vale na hora (%d andando), sem apagar ninguém" % walking.call(), walking.call() <= 5 and _all_bodies() == bodies)
	_pass(60.0)
	app.set_quality("alta")
	_pass(60.0)
	_check("de volta: 12 (%d)" % walking.call(), walking.call() >= 10 and _all_bodies() == bodies)

	print("\n== a chave trocada, e os amigos desligados ==")
	service.restart()  # o que as Configurações chamam ao trocar a chave ou desligar os amigos
	_check("na hora, ninguém mais está aqui", _all_bodies().all(func(npc: Node) -> bool: return crowd.body_of(npc.friend.steam_id) == null))
	_pass(2.0)
	await process_frame
	_check("  e os corpos se vão", _all_bodies().is_empty())
	load("res://tests/quiet_friends.gd").install(root)



## Um ausente sem banco, em pé: ele olha para você, você vai embora, e ele volta para a frente dele.
## No centro cabem 12 sentados (10 bancos + 4 fonte, limite 12) e na vila 12: com 25, sobra 1 em pé.
func _check_no_bench() -> void:
	print("\n== o ausente sem banco ==")
	var friends: Array[SteamFriend] = []
	for i: int in 25:
		friends.append(_friend(i, 0, SteamFriend.Status.AWAY))
	service._set_friends(friends)
	await _settle()
	_pass(120.0)
	var standing: Array = crowd._people.values().filter(func(p: RefCounted) -> bool: return p.walker.seated == 0.0 and not p.is_going())
	_check("há um ausente em pé (%d)" % standing.size(), standing.size() == 1)
	if standing.is_empty():
		return
	var person: RefCounted = standing[0]
	var player: Node3D = get_first_node_in_group("player")
	var home := player.global_position
	player.set_physics_process(false)
	player.global_position = person.home * Vector3(1.6, 0.0, 0.6)
	var unmoved := 0.0
	var waved := false
	for i: int in 80:
		_pass(0.1)
		person.npc._update_attention(0.1)
		unmoved = maxf(unmoved, absf(person.npc._turn))
		waved = waved or person.npc._body.get_gesture() == AvatarGestures.WAVE
	_check("o ausente não se vira nem acena para você, e fica de cabeça baixa (%.0f graus)" % rad_to_deg(person.npc._gaze_pitch),
			unmoved == 0.0 and not waved and person.npc._gaze_pitch < -0.6)
	# Com a ficha dele aberta (é a ficha que esconde a plaquinha), aí sim ele é seu.
	person.npc.hide_plate(true)
	var most := 0.0
	for i: int in 80:
		_pass(0.1)
		person.npc._update_attention(0.1)
		most = maxf(most, absf(person.npc._turn))
	_check("  com a ficha aberta, levanta os olhos", person.npc._gaze_pitch > -0.3)
	person.npc.hide_plate(false)
	player.global_position = home
	for i: int in 80:
		_pass(0.1)
		person.npc._update_attention(0.1)
	var off: float = absf(wrapf(AvatarMotion.yaw_of(person.npc._figure.global_basis) - AvatarMotion.yaw_of(person.home.basis), -PI, PI))
	_check("ele se virou para você (%.0f graus) e voltou (%.1f)" % [rad_to_deg(most), rad_to_deg(off)], most > 0.7 and off < 0.02)
	player.set_physics_process(true)


# --- A dupla e o ausente (Fase 27.9) -----------------------------------------------------------------

func _check_pair() -> void:
	print("\n== a dupla ==")
	var player: Node3D = get_first_node_in_group("player")
	player.set_physics_process(false)
	var home := player.global_position
	player.global_position = Vector3(0.0, 0.0, 300.0)
	crowd.rng.seed = 279
	recents._recent.clear()
	var friends: Array[SteamFriend] = []
	for i: int in 6:
		friends.append(_friend(i))
		_played_rpg(i)
	service._set_friends(friends)
	await _settle()
	if not await _start_pair():
		_check("uma dupla se formou", false)
		return
	var pair: Array = crowd._pair.duplicate()
	var bodies: Array = pair.map(func(person: RefCounted) -> Node3D: return person.npc)
	var between: Vector3 = bodies[1].global_position - bodies[0].global_position
	_check("uma dupla se formou, numa parada de dupla, a %.2f m" % between.length(), pair.size() == 2
			and crowd._pair_stop.kind == FriendPlace.Kind.PAIR and between.length() > 0.9 and between.length() < 1.4)
	_check("um virado para o outro", _facing(bodies[0], bodies[1]) > 0.95 and _facing(bodies[1], bodies[0]) > 0.95)
	# Os outros quatro, ao lado de outra parada de dupla: uma segunda dupla teria com quem se formar.
	_put_near_another_pair_stop(crowd._people.values().filter(func(person: RefCounted) -> bool: return person not in pair))
	var said := {}
	var most := 0
	var always := true
	var stays_on := true
	for i: int in 150:
		_pass(0.1)
		var chatting: Array = _all_bodies().filter(func(npc: Node) -> bool: return npc._chat != &"")
		most = maxi(most, chatting.size())
		stays_on = stays_on and crowd._chatting and crowd._pair == pair
		if crowd._chatting:
			always = always and chatting.size() == 2 and chatting[0]._chat != chatting[1]._chat
			said[pair[0].npc._chat] = true
	_check("uma dupla por vez: são os mesmos dois até o fim, e mais ninguém (%d)" % most, most == 2 and stays_on)
	_check("enquanto um fala, o outro ouve, e trocam", always and said.has(AvatarClips.TALK) and said.has(AvatarClips.IDLE_LISTENING))
	for npc: Node in bodies:
		npc._body.advance(1.0)
	_check("o corpo faz a pose da conversa", bodies.all(func(npc: Node) -> bool: return npc._body._motion.chat == npc._chat \
			and npc._body._motion._chat_share == 1.0))

	# Você chega perto, ao lado dos dois.
	var side := between.normalized().cross(Vector3.UP)
	player.global_position = bodies[0].global_position + between * 0.5 + side * 2.2
	var waves := {}
	var turned := 0.0
	for i: int in 30:
		_pass(0.1)
		for npc: Node in bodies:
			npc._update_attention(0.1)
			turned = maxf(turned, absf(npc._turn))
			if npc._body.get_gesture() == AvatarGestures.WAVE:
				waves[npc] = true
	_check("você chega perto: os dois olham, um só acena (%d), sem virar o corpo" % waves.size(), waves.size() == 1 and turned == 0.0
			and bodies.all(func(npc: Node) -> bool: return npc._gazing))
	_check("  e a conversa continua", crowd._chatting and crowd._pair == pair)
	player.global_position = Vector3(0.0, 0.0, 300.0)

	for news: String in ["joga", "joga sem porta", "fica ausente", "sai", "é escondido"]:
		if not await _start_pair():
			_check("%s: uma dupla se formou" % news, false)
			continue
		pair = crowd._pair.duplicate()
		var leaver: RefCounted = pair[0]
		var stays: RefCounted = pair[1]
		var number := int(leaver.steam_id.right(5)) - 100
		var now := friends.duplicate()
		match news:
			"joga":
				now[number] = _friend(number, other_door.app_id)
			"joga sem porta":
				now[number] = _friend(number, NOWHERE_ID)
			"fica ausente":
				now[number] = _friend(number, 0, SteamFriend.Status.AWAY)
			"sai":
				now.remove_at(number)
			"é escondido":
				app.hide_friend(leaver.steam_id)
		if news != "é escondido":
			service._set_friends(now)
		_pass(0.2)
		var from: Vector3 = stays.walker.spot
		var spoke: bool = is_instance_valid(stays.npc) and stays.npc._chat != &""
		_check("%s: a dupla se desfaz, e o outro para de conversar" % news, not crowd._pair.has(leaver) and not crowd._pair.has(stays) and not spoke)
		var moved := false
		for i: int in 200:
			_pass(0.1)
			moved = moved or stays.walker.spot.distance_to(from) > 1.0
		_check("  e segue o passeio", moved)
		if news == "fica ausente":
			await _check_away_seated(leaver)
		app.show_friend(leaver.steam_id)
		service._set_friends(friends)
		await _settle()

	print("\n== uma dupla por vez ==")
	crowd._end_pair()
	var none: Array = crowd._pair.slice(0, 0)
	_put_near_another_pair_stop(crowd._people.values())
	_pass(0.1)
	crowd._chat_in = 0.0
	var first: bool = crowd._invite(none, 12)
	var two: Array = crowd._pair.duplicate()
	_put_near_another_pair_stop(crowd._people.values().filter(func(person: RefCounted) -> bool: return person not in two))
	_pass(0.1)
	crowd._chat_in = 0.0
	var second: bool = crowd._invite(none, 12)
	_check("com uma dupla chamada, outros dois ao lado de outra parada não são", first and two.size() == 2 and not second and crowd._pair == two)

	print("\n== a dupla no centro ==")
	crowd._end_pair()
	recents._recent.clear()
	var center_friends: Array[SteamFriend] = []
	for i: int in 6:
		center_friends.append(_friend(i))
	service._set_friends(center_friends)
	await _settle()
	_check("os seis estão no centro", center_friends.all(func(f: SteamFriend) -> bool: return _place_of(f.steam_id) == "praça"))
	if await _start_pair():
		var center_pair: Array = crowd._pair.duplicate()
		var center_bodies: Array = center_pair.map(func(person: RefCounted) -> Node3D: return person.npc)
		var gap: float = (center_bodies[1].global_position - center_bodies[0].global_position).length()
		_check("uma dupla se formou no centro, num canto de dupla, a %.2f m" % gap,
				center_pair.size() == 2 and crowd._pair_stop.kind == FriendPlace.Kind.PAIR
				and city.get_friend_places()[0].holds(crowd._pair_stop.place.origin)
				and gap > 0.9 and gap < 1.4
				and _facing(center_bodies[0], center_bodies[1]) > 0.95 and _facing(center_bodies[1], center_bodies[0]) > 0.95)
	else:
		_check("uma dupla se formou no centro", false)
	service._set_friends(friends)
	for i: int in 6:
		_played_rpg(i)
	recents.changed.emit()
	await _settle()

	print("\n== os passos ==")
	crowd._end_pair()
	crowd._chat_in = INF
	for person: RefCounted in crowd._people.values():
		person.rest = 0.0
	_pass(5.0)
	var walking := func() -> Array: return crowd._people.values().filter(func(person: RefCounted) -> bool:
			return person.walker.act == FriendSteps.Act.WALKING)
	var camera := root.get_camera_3d()
	player.global_position = Vector3(0.0, 0.0, 300.0)
	await physics_frame
	var before: int = crowd.steps_played
	_walk_bodies(6.0)
	_check("longe de todos, nenhum passo soa", crowd.steps_played == before)
	var walker: RefCounted = walking.call()[0]
	player.global_position = walker.walker.spot + Vector3(1.5, 0.0, 0.0)
	await physics_frame
	await process_frame
	_walk_bodies(3.0)
	_check("perto de quem anda, o passo soa (%d), no canal Passos" % (crowd.steps_played - before), crowd.steps_played > before
			and crowd._voices.size() == crowd.STEP_VOICES and crowd._voices.all(func(v: AudioStreamPlayer3D) -> bool: return v.bus == &"Passos"))
	_check("  e é de neve, como o seu ali", crowd._voices.any(func(v: AudioStreamPlayer3D) -> bool:
			return load("res://player/player.gd").FOOTSTEP_SURFACES["snow"].has(v.stream)))
	# O chão é o mesmo que você ouviria: neve na rua da vila, pedra na praça.
	var at: Vector3 = walker.walker.spot
	var street: Vector3 = crowd._places.filter(func(one: FriendPlace) -> bool: return not one.categories.is_empty())[0].path.sample_baked(40.0)
	walker.walker.spot = Vector3(street.x, at.y, street.z)
	var on_street: String = crowd._surface_at(walker)
	walker.walker.spot = Vector3(0.0, CityDecor.PLAZA_TOP, 5.0)
	var on_plaza: String = crowd._surface_at(walker)
	walker.walker.spot = at
	_check("  na rua da vila é %s, e na praça %s" % [on_street, on_plaza], on_street == "snow" and on_plaza == "concrete")
	# Todos andando em volta de você, cada um a uma distância: só os três mais perto soam.
	var everyone: Array = crowd._people.values()
	var spots: Array[Vector3] = []
	for i: int in everyone.size():
		everyone[i].walker.act = FriendSteps.Act.WALKING
		spots.append(camera.global_position + Vector3(1.0 + i, 0.0, 0.0))
		everyone[i].walker.spot = spots[i]
		everyone[i].npc._body.take_step()
	var heard := {}
	for i: int in 120:
		for person: RefCounted in everyone:
			person.npc._body.move(Vector3(0.0, 0.0, 1.25), true)
			person.npc._body.advance(0.05)
		crowd._play_steps()
		for voice: AudioStreamPlayer3D in crowd._voices:
			for near: int in spots.size():
				if voice.global_position.distance_to(spots[near]) < 0.01:
					heard[near] = true
	var who: Array = heard.keys()
	who.sort()
	_check("só os %d mais perto soam %s" % [crowd.STEP_VOICES, who], everyone.size() > crowd.STEP_VOICES and who == [0, 1, 2])
	player.global_position = home
	player.set_physics_process(true)


func _put_near_another_pair_stop(people: Array) -> void:
	var place: FriendPlace = people[0].answer.place
	var free: Array = crowd._berths.filter(func(berth: RefCounted) -> bool:
			return berth.place == place and berth.stop.kind == FriendPlace.Kind.PAIR and berth.stop != crowd._pair_stop)
	var spot: Vector3 = free[0].stop.place.origin
	var near: Array = crowd._berths.filter(func(berth: RefCounted) -> bool:
			return berth.place == place and berth.stop.kind == FriendPlace.Kind.STAND)
	if near.is_empty():
		near = crowd._berths.filter(func(berth: RefCounted) -> bool:
				return berth.place == place and berth.stop.kind != FriendPlace.Kind.PAIR)
	near.sort_custom(func(a: RefCounted, b: RefCounted) -> bool:
			return a.entry().distance_to(spot) < b.entry().distance_to(spot))
	for person: RefCounted in people:
		crowd._let_go(person)
	for i: int in people.size():
		crowd._take(people[i], near[i])
		crowd._place_now(people[i])
		people[i].rest = 1000.0


## O que ficou ausente: senta, baixa a cabeça, não acena para você, e ao voltar levanta a cabeça.
func _check_away_seated(person: RefCounted) -> void:
	var player: Node3D = get_first_node_in_group("player")
	var time := 0.0
	while (person.walker.seated < 1.0 or person.is_going()) and time < 200.0:
		_pass(0.1)
		time += 0.1
	player.global_position = person.npc.global_transform * Vector3(1.0, 0.0, 1.5)
	var waved := false
	for i: int in 60:
		person.npc._update_attention(0.1)
		waved = waved or person.npc._body.get_gesture() == AvatarGestures.WAVE
	_check("o ausente senta e baixa a cabeça (%.0f graus), sem acenar" % rad_to_deg(person.npc._gaze_pitch),
			person.walker.seated == 1.0 and person.npc._gaze_pitch < -0.6 and not waved)
	var number := int(person.steam_id.right(5)) - 100
	service._set_friends([_friend(number)] as Array[SteamFriend])
	for i: int in 60:
		person.npc._update_attention(0.1)
	_check("  ao voltar, levanta a cabeça (%.0f graus)" % rad_to_deg(person.npc._gaze_pitch), person.npc._gaze_pitch > -0.3)
	player.global_position = Vector3(0.0, 0.0, 300.0)
	await process_frame


## Anda o passeio e também as pernas, que o teste não deixa no relógio do motor.
func _walk_bodies(seconds: float) -> void:
	for i: int in ceili(seconds / 0.05):
		crowd.advance(0.05)
		for person: RefCounted in crowd._people.values():
			person.npc._advance_fade(0.05)
			person.npc._body.move(person.npc._body.global_basis.inverse() * person.npc._velocity, true)
			person.npc._body.advance(0.05)


## Quanto (1 = de frente) o primeiro está virado para o segundo.
func _facing(one: Node3D, other: Node3D) -> float:
	var way := other.global_position - one.global_position
	return one._figure.global_basis.z.dot(Vector3(way.x, 0.0, way.z).normalized())


## Espera a próxima conversa começar.
func _start_pair() -> bool:
	if not crowd._pair.is_empty():
		crowd._end_pair()
	crowd._chat_in = 0.0
	var time := 0.0
	while not crowd._chatting and time < 200.0:
		_pass(0.1)
		time += 0.1
		await process_frame
	return crowd._chatting


func _check_spares() -> void:
	print("\n== a praça não se rearruma ==")
	recents._recent.clear()
	var many: Array[SteamFriend] = []
	for i: int in 45:
		many.append(_friend(i))
	service._set_friends(many)
	_pass(0.1)
	var spares := {}
	for friend: SteamFriend in many:
		if crowd._people[friend.steam_id].answer.place == null:
			spares[friend.steam_id] = crowd.where_is(friend.steam_id)
	_check("há gente de sobra na praça para o teste (%d)" % spares.size(), spares.size() > 1)
	if spares.is_empty():
		return
	var first: String = spares.keys()[0]
	service._set_friends(many.filter(func(f: SteamFriend) -> bool: return f.steam_id != first))
	_check("um dos %d de sobra sai: os outros não se mexem" % spares.size(), spares.keys().slice(1).all(func(key: String) -> bool:
			return crowd.where_is(key) == spares[key]))


# --- A porta com muita gente ---------------------------------------------------------------------------

func _check_door_rows() -> void:
	print("\n== doze na mesma porta ==")
	for door: Node3D in [other_door, rpg_door]:
		var friends: Array[SteamFriend] = []
		for i: int in 12:
			friends.append(_friend(i, door.app_id))
		service._set_friends(friends)
		await _settle()
		_check("os doze na porta, com os pés no chão %s" % [_off_ground()], At.door(self, door).size() == 12 and _off_ground().is_empty()
				and _closest() > 0.6)
		var third: Vector3 = crowd.where_is(_id(2))
		friends.remove_at(0)
		service._set_friends(friends)
		_check("o primeiro sai: os outros ficam", crowd.where_is(_id(2)) == third)
	service._set_friends([] as Array[SteamFriend])
	_pass(1.0)
	await process_frame
	await physics_frame
	var inside: Array[String] = []
	for portal: Node3D in get_nodes_in_group("game_portal"):
		for i: int in 12:
			var hit := Probe.solid_at(root.world_3d, portal.friend_spot_at(i).origin, 0.33)
			if hit != "":
				inside.append("%s nº %d em %s" % [portal.get_parent().name, i, hit])
	_check("nenhum dos doze pontos de porta nenhuma dentro de algo %s" % [inside.slice(0, 3)], inside.is_empty())
	_check_far_spares()


## Do 51º amigo da praça em diante, o ponto de sobra ainda está no chão e não tapa arco,
## porta, banco, parada nem a vista da vila.
func _check_far_spares() -> void:
	var wrong := 0
	var blocked := 0
	var plan: CenterPlan = city.get_node("Center").get_plan()
	var center_place: FriendPlace = city.get_friend_places()[0]
	for i: int in 56:
		var spot: Transform3D = city._plaza_spare_spot(i)
		var query := PhysicsRayQueryParameters3D.create(spot.origin + Vector3.UP * 0.25, spot.origin + Vector3.DOWN * 0.6, FEET)
		var hit := root.world_3d.direct_space_state.intersect_ray(query)
		if hit.is_empty() or absf(hit["position"].y - spot.origin.y) > 0.011:
			wrong += 1
		if plan.is_on_path(spot.origin, FriendPlace.BODY - 0.01) or plan.piece_at(spot.origin, FriendPlace.BODY - 0.01) != null:
			blocked += 1
		for stop: FriendPlace.Stop in center_place.stops:
			for entry: Vector3 in stop.entries:
				if Vector2(spot.origin.x - entry.x, spot.origin.z - entry.z).length() < 1.0:
					blocked += 1
	_check("os 56 pontos de sobra do centro estão no chão (%d fora) e fora de arcos, bancos, paradas e vista (%d)" % [wrong, blocked],
			wrong == 0 and blocked == 0)


# --- Você no lugar dele -------------------------------------------------------------------------------------

func _check_on_top_of_you() -> void:
	print("\n== ninguém aparece em cima de você ==")
	service._set_friends([] as Array[SteamFriend])
	_pass(1.0)
	await process_frame
	var player: Node3D = get_first_node_in_group("player")
	player.set_physics_process(false)
	var home := player.global_position
	player.global_position = other_door.friend_spot_at(0).origin
	service._set_friends([_friend(0, other_door.app_id)] as Array[SteamFriend])
	for i: int in 60:
		_pass(0.1)
		await process_frame
	var npc: Node = crowd.body_of(_id(0))
	_check("com você no lugar dele, ele espera sem corpo", npc != null and npc.get_alpha() == 0.0 and npc._collision.disabled)
	player.global_position = home
	await _settle()
	_check("você saiu: ele aparece", npc.get_alpha() == 1.0 and not npc._collision.disabled)
	player.set_physics_process(true)


# --- O hub dorme e acorda --------------------------------------------------------------------------------------

func _check_sleep() -> void:
	print("\n== dormindo e acordando ==")
	var hub := root.get_node("HubWindow")
	var friends := _gang(17)
	service._set_friends(friends)
	await _settle()
	_pass(30.0)
	var before := _snapshot()
	hub.is_sleeping = true
	friends[0].game_id = other_door.app_id
	service._set_friends(friends)
	crowd.ask_again()
	_check("dormindo, nada muda", _snapshot() == before)
	hub.is_sleeping = false
	hub.woke_up.emit()
	_check("acordou: já na porta, sem sumir no caminho", _place_of(_id(0)) == "porta"
			and crowd.body_of(_id(0)).global_position.distance_to(crowd.where_is(_id(0))) < 0.01)
	_check("e ninguém no meio da rua", crowd._people.values().all(func(person: RefCounted) -> bool:
			return not person.is_going() and not person.is_moving))
	friends[2].game_id = other_door.app_id
	service._set_friends(friends)
	_pass(1.5)
	_check("a primeira notícia depois de acordar não é encenada: ele já surge na porta", _place_of(_id(2)) == "porta"
			and crowd.body_of(_id(2)).global_position.distance_to(crowd.where_is(_id(2))) < 0.01)
	await _settle()
	friends[4].game_id = other_door.app_id
	service._set_friends(friends)
	_check("e a segunda já se vê acontecer", crowd._people[_id(4)].is_moving)
	await _settle()

	# Você em pé na parada para onde alguém ia.
	var player: Node3D = get_first_node_in_group("player")
	var home := player.global_position
	player.set_physics_process(false)
	var goer: RefCounted = null
	for i: int in 2000:
		_pass(0.1)
		for person: RefCounted in crowd._people.values():
			if person.is_going() and not person.is_moving and person.walker.left() > 6.0:
				goer = person
		if goer != null:
			break
	player.global_position = goer.home.origin
	hub.is_sleeping = true
	hub.is_sleeping = false
	hub.woke_up.emit()
	var on_you := func() -> bool: return crowd._people.values().any(func(person: RefCounted) -> bool:
			return not person.npc._collision.disabled and person.npc.global_position.distance_to(player.global_position) < 0.7)
	var ever: bool = on_you.call()
	for i: int in 30:
		_pass(0.1)
		ever = ever or on_you.call()
	_check("acordou com você na parada de alguém: ninguém surge em cima de você", not ever)
	player.global_position = home
	await _settle()
	_check("  você saiu: ele aparece", goer.npc.get_alpha() == 1.0)
	player.set_physics_process(true)


# --- A casa troca de morador ----------------------------------------------------------------------------------------

func _check_moving_house() -> void:
	print("\n== a casa troca de morador ==")
	var house: Node3D = village._houses.filter(func(h: Node3D) -> bool: return h.game != null)[0]
	var app_id: int = house.game.app_id
	service._set_friends([_friend(0, app_id), _friend(1, app_id)] as Array[SteamFriend])
	await _settle()
	var body: Node = crowd.body_of(_id(0))
	var worn: String = body.character
	_check("os dois na porta da casa", At.door(self, house.portal).size() == 2)
	# O jogo perde a casa: a porta dele passa a ser a da estante do castelo, ou nenhuma.
	village._settle(village._houses.find(house), null)
	village.homes_changed.emit()
	await _settle()
	_check("a casa esvaziou: saem da porta (%s), com o mesmo corpo e personagem" % _place_of(_id(0)),
			_place_of(_id(0)) != "porta" and crowd.body_of(_id(0)) == body and body.character == worn)
	village._settle(village._houses.find(house), village._game_of(app_id))
	village.homes_changed.emit()
	await _settle()
	_check("e voltam com ela, ainda os mesmos", At.door(self, house.portal).size() == 2 and body.character == worn
			and _all_bodies().size() == 2)
