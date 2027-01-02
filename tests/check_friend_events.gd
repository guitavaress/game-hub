extends "res://tests/check_friend_crowd.gd"
## Teste da PORTA, DA CHEGADA E DA SAÍDA (Fase 27.7), na cidade montada, com amigos inventados.
##
## A TABELA: cada estado em que um amigo pode estar (_states) contra cada notícia que pode chegar
## (_news). Em cada par, do começo ao fim, pelo que se VÊ:
##   - ele acaba no lugar certo, de vez, com um corpo só;
##   - à vista, ele nunca salta: só anda;
##   - se dá para ir a pé (até 40 m pelo caminho), ele nunca some; se não dá, some, e surge a uns
##     15 m da porta quando há caminho até ela, ou já nela quando não há;
##   - a mesma notícia outra vez não muda nada.
## Um estado novo (a dupla, a ficha aberta) é uma linha em _states; uma notícia nova, em _news.
##
## Depois: você no caminho, a casa que troca de morador, a vila que some, a abertura e o sono.
## Uma parte só: ... -s res://tests/check_friend_events.gd -- tabela   (abre, chegada, juntos, voce, casa, sono,
## leve, cidade), e da tabela só alguns estados: -- tabela sentado "na porta"

const WALK_LIMIT: float = 40.0
const STEP: float = 0.1

## A última lista que a Steam deu.
var told: Array[SteamFriend] = []
var place: FriendPlace
var hall: Node3D
var player: Node3D
## Os modelos em uso ficam na memória: senão, cada corpo novo esperaria o disco.
var models: Array[Resource] = []
## O que se viu desde o _look(): o maior salto à vista (m), se ele sumiu, e onde reapareceu.
var jump: float = 0.0
var was_gone: bool = false
var back_at: Vector3 = Vector3.INF
## Ele estava à vista na vila quando se começou a olhar.
var from_village: bool = false
var last_spot: Vector3 = Vector3.INF
var last_alpha: float = 0.0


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
	await _make_city(true)
	_meet_city()
	var only := _parts()
	for part: Array in [["abre", _check_opening], ["tabela", _check_table], ["centro", _check_center_exit], ["chegada", _check_arrivals], ["juntos", _check_together], ["voce", _check_you_there],
			["casa", _check_house], ["sono", _check_waking], ["leve", _check_quality], ["cidade", _check_new_city]]:
		if part[0] in only:
			await (part[1] as Callable).call()
			_check("a parte \"%s\" foi até o fim" % part[0], true)
	await _drop_city()
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	print("\nRESULTADO: ", "TUDO OK" if failures == 0 else "%d FALHA(S)" % failures)
	quit()


func _parts() -> PackedStringArray:
	var only := OS.get_cmdline_user_args()
	return only if not only.is_empty() else PackedStringArray(["abre", "tabela", "centro", "chegada", "juntos", "voce", "casa", "sono", "leve", "cidade"])


func _meet_city() -> void:
	crowd.rng.seed = 27
	player = get_first_node_in_group("player")
	player.set_physics_process(false)
	player.global_position = Vector3(0.0, 0.0, 300.0)  # longe de tudo
	if village != null:
		place = village.get_friend_place()
		hall = village.get_castle().get_hall()


# --- O relógio, e o que se vê ----------------------------------------------------------------

func _tell(friends: Array[SteamFriend]) -> void:
	told = friends
	service._set_friends(friends)


func _one(game_id: int = 0, status: int = SteamFriend.Status.ONLINE) -> void:
	_tell([_friend(0, game_id, status)] as Array[SteamFriend])


func _who() -> RefCounted:
	return crowd._people.get(_id(0))


## Um passo de tempo, olhando para o amigo 0. (O _pass do outro teste varre a árvore toda.)
func _tick(step: float = STEP) -> void:
	crowd.advance(step)
	for person: RefCounted in crowd._people.values():
		person.npc._advance_fade(step)
	var person := _who()
	var alpha: float = person.npc.get_alpha() if person != null else 0.0
	if alpha == 0.0:
		was_gone = true
	else:
		var spot: Vector3 = person.npc.global_position
		if last_alpha > 0.0:
			jump = maxf(jump, _flat(spot, last_spot) - 1.7 * step)
		elif was_gone and back_at == Vector3.INF:
			back_at = spot
		last_spot = spot
	last_alpha = alpha


## Daqui em diante. "goes_on" = o salto de antes ainda conta.
func _look(goes_on: bool = false) -> void:
	var person := _who()
	last_alpha = person.npc.get_alpha() if person != null else 0.0
	last_spot = person.npc.global_position if person != null else Vector3.INF
	was_gone = last_alpha == 0.0
	back_at = Vector3.INF
	from_village = last_alpha > 0.0 and place != null and place.holds(last_spot)
	if not goes_on:
		jump = 0.0


## Anda o tempo até acontecer, ou até o limite (s). O personagem carrega em outra linha: um quadro de
## verdade enquanto ele não chega.
func _until(done: Callable, limit: float = 240.0) -> bool:
	var time := 0.0
	var stop := Time.get_ticks_msec() + 15000
	while time < limit and Time.get_ticks_msec() < stop:
		if done.call():
			return true
		_tick()
		if crowd._people.values().any(func(person: RefCounted) -> bool: return person.npc.is_shown() and not person.npc._arrived):
			await process_frame
		else:
			time += STEP
	return done.call()


func _wait(seconds: float) -> void:
	for i: int in roundi(seconds / STEP):
		_tick()


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _is_seen() -> bool:
	return _who() != null and _who().npc.get_alpha() == 1.0 and not _who().is_moving


func _is_settled() -> bool:
	return _is_seen() and not _who().is_going() and _flat(_who().npc.global_position, _who().home.origin) < 0.05


# --- As portas -----------------------------------------------------------------------------------

## Quanto há a pé daqui até o ponto do primeiro amigo desta porta (INF = não dá).
func _on_foot(door: Node3D, from: Vector3 = Vector3.INF) -> float:
	if from == Vector3.INF:
		from = crowd._steps.start_of(_who().walker) if _who() != null else Vector3.INF
	if from == Vector3.INF:
		return INF
	var route := place.route(from, door.friend_spot_at(0).origin)
	return route.length if route != null else INF


## A porta da vila cujo caminho daqui tem o comprimento mais perto deste (m), entre estes limites.
func _village_door(meters: float, least: float, most: float, but: int = 0) -> int:
	var best := 0
	var off := INF
	for house: Node3D in village._houses:
		if house.game == null or house.game.app_id == but:
			continue
		var length := _on_foot(house.portal)
		if length >= least and length <= most and absf(length - meters) < off:
			off = absf(length - meters)
			best = house.game.app_id
	return best


func _door_of(app_id: int) -> Node3D:
	for door: Node3D in get_nodes_in_group("friend_door"):
		if door.has_game(app_id):
			return door
	return null


# --- Os estados de partida --------------------------------------------------------------------------

## Cada um leva o amigo 0 (que jogou RPG) até o estado. false = não chegou.
func _states() -> Dictionary[String, Callable]:
	return {
		"em pé": _be_standing,
		"andando": _be_walking,
		"indo sentar": func() -> bool: return await _be_seated() and await _be_sitting_down(),
		"sentado": _be_seated,
		"levantando": func() -> bool: return await _be_seated() and await _be_rising(),
		"a caminho da porta": _be_on_the_way,
		"na porta": _be_at_door,
		"surgindo antes da porta": _be_before_door,
		"sumindo para sair": func() -> bool:
			if not await _be_walking():
				return false
			_tell([] as Array[SteamFriend])
			_wait(0.2)
			return _who() != null and _who().is_leaving and _who().npc.get_alpha() < 1.0,
		"sumindo para ir longe": func() -> bool:
			if not await _be_walking():
				return false
			_one(other_door.app_id)
			_wait(0.2)
			return _who().is_moving and _who().npc.get_alpha() < 1.0,
		"aparecendo": func() -> bool:
			_one()
			return await _until(func() -> bool: return _who().npc.get_alpha() > 0.1) and _who().npc.get_alpha() < 1.0,
		"em dupla": _be_paired,
		"segurado em pé": func() -> bool: return await _be_standing() and crowd.hold(_id(0), 6.0),
		"segurado no caminho": func() -> bool:
			if not await _be_walking():
				return false
			crowd.hold(_id(0), 6.0)
			_wait(2.0)
			return _who().walker.act == FriendSteps.Act.WALKING,
	}


func _be_standing() -> bool:
	_one()
	if not await _until(_is_seen):
		return false
	# Uma parada em pé do meio da rua, para haver porta perto e porta longe.
	var middle: Vector3 = place.path.sample_baked(lerpf(place.reach.x, place.reach.y, 0.4))
	var best: RefCounted = null
	for berth: RefCounted in crowd._berths:
		if berth.place == place and berth.stop.seat == 0.0 and (best == null
				or _flat(berth.entry(), middle) < _flat(best.entry(), middle)):
			best = berth
	crowd._take(_who(), best)
	crowd._place_now(_who())
	_who().rest = 1000.0
	return _is_settled()


## Conversando com outro (o amigo 1, que some da lista na notícia seguinte). Os dois saem de perto
## de uma parada de dupla: de longe, ninguém é chamado.
func _be_paired() -> bool:
	_played_rpg(1)
	_tell([_friend(0), _friend(1)] as Array[SteamFriend])
	if not await _until(func() -> bool: return crowd._people.size() == 2 and crowd._people.values().all(
			func(person: RefCounted) -> bool: return person.npc.get_alpha() == 1.0 and not person.is_going())):
		return false
	var spot: Vector3 = place.stops.filter(func(stop: FriendPlace.Stop) -> bool: return stop.kind == FriendPlace.Kind.PAIR)[0].place.origin
	var near: Array = crowd._berths.filter(func(berth: RefCounted) -> bool:
			return berth.place == place and berth.stop.kind == FriendPlace.Kind.STAND)
	near.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return _flat(a.entry(), spot) < _flat(b.entry(), spot))
	for person: RefCounted in crowd._people.values():
		crowd._let_go(person)
	var i := 0
	for person: RefCounted in crowd._people.values():
		crowd._take(person, near[i])
		crowd._place_now(person)
		person.rest = 1000.0
		i += 1
	crowd._chat_in = 0.0
	return await _until(func() -> bool: return crowd._chatting and crowd._pair.has(_who()))


func _be_walking() -> bool:
	if not await _be_standing():
		return false
	_who().rest = 0.0
	return await _until(func() -> bool: return (_who().walker.act == FriendSteps.Act.WALKING and _who().walker._walked > 3.0
			and _who().walker.left() > 6.0))


func _be_seated() -> bool:
	if not await _be_standing():
		return false
	_one(0, SteamFriend.Status.AWAY)
	return await _until(func() -> bool: return _is_settled() and _who().walker.seated == 1.0)


func _be_sitting_down() -> bool:
	_one()
	_who().rest = 0.0
	await _until(func() -> bool: return _who().walker.act == FriendSteps.Act.WALKING)
	_one(0, SteamFriend.Status.AWAY)
	return await _until(func() -> bool: return _who().walker.act == FriendSteps.Act.SITTING and _who().walker.seated > 0.3)


func _be_rising() -> bool:
	_one()
	_who().rest = 0.0
	return await _until(func() -> bool: return _who().walker.act == FriendSteps.Act.RISING and _who().walker.seated < 0.7)


func _be_on_the_way() -> bool:
	if not await _be_standing():
		return false
	_one(_village_door(30.0, 20.0, WALK_LIMIT - 1.0))
	return await _until(func() -> bool: return _who().walker.act == FriendSteps.Act.WALKING and _who().walker._walked > 6.0)


func _be_at_door() -> bool:
	return await _be_on_the_way() and await _until(_is_settled)


func _be_before_door() -> bool:
	if not await _be_standing():
		return false
	_one(_village_door(100.0, 55.0, INF))
	await _until(func() -> bool: return _who().is_moving)
	return await _until(func() -> bool: return not _who().is_moving and _who().npc.get_alpha() > 0.1) and _who().npc.get_alpha() < 1.0


# --- As notícias ------------------------------------------------------------------------------------------

## Cada uma muda o mundo e devolve a conferência do fim: "" = certo, ou o que está errado.
func _news() -> Dictionary[String, Callable]:
	return {
		"abre um jogo a 30 m": func() -> Callable: return _open(_village_door(30.0, 12.0, WALK_LIMIT - 1.0, _game_now())),
		"abre um jogo a 100 m": func() -> Callable: return _open(_village_door(100.0, WALK_LIMIT + 3.0, INF, _game_now())),
		"abre um jogo do castelo": func() -> Callable: return _open(hall.get_games()[0].app_id),
		"abre um jogo da grade": func() -> Callable: return _open(other_door.app_id),
		"abre um jogo que não está no hub": func() -> Callable:
			_one(NOWHERE_ID)
			return _strolls,
		"fecha o jogo, ou volta": func() -> Callable:
			_one()
			return _strolls,
		"fica ausente": func() -> Callable:
			_one(0, SteamFriend.Status.AWAY)
			return func() -> String: return "" if await _until(func() -> bool: return _is_settled() and _who().walker.seated == 1.0) else "não sentou",
		"sai": func() -> Callable:
			_tell([] as Array[SteamFriend])
			return _is_gone,
		"é escondido": func() -> Callable:
			app.hide_friend(_id(0))
			return _is_gone,
		"abre perto e, no caminho, abre outro": func() -> Callable:
			_one(_village_door(30.0, 12.0, WALK_LIMIT - 1.0, _game_now()))
			_wait(4.0)
			return _open(_village_door(25.0, 8.0, WALK_LIMIT - 1.0, _game_now())),
		"abre perto e, no caminho, fecha": func() -> Callable:
			_one(_village_door(30.0, 12.0, WALK_LIMIT - 1.0, _game_now()))
			_wait(4.0)
			_one()
			return _strolls,
		"abre longe e, sumindo, fecha": func() -> Callable:
			_one(other_door.app_id)
			_wait(0.3)
			_one()
			_look(true)
			return _strolls,
		"sai e volta logo": func() -> Callable:
			_tell([] as Array[SteamFriend])
			_wait(0.3)
			_one()
			_look(true)
			return _strolls,
	}


func _game_now() -> int:
	return told[0].game_id if not told.is_empty() else 0


## Abre este jogo. A regra do caminho sai daqui, e não do FriendCrowd.
func _open(app_id: int) -> Callable:
	if app_id == 0:
		return func() -> String: return "não achei a porta para o teste"
	var door := _door_of(app_id)
	# De onde ele está: visível e na vila, conta o caminho; sem corpo, ou fora dela, é longe.
	var length := INF
	if _who() != null and _who().npc.get_alpha() > 0.0 and place.holds(_who().npc.global_position):
		length = _on_foot(door)
	_one(app_id)
	_look(true)
	return _is_at_door.bind(door, length)


func _is_at_door(door: Node3D, length: float) -> String:
	if not await _until(_is_settled):
		return "não chegou (%s)" % _where()
	_wait(0.3)  # a plaquinha é revista a cada tanto
	var home: Transform3D = door.friend_spot_at(0)
	if _flat(_who().npc.global_position, home.origin) > 0.05 or _who().npc.global_basis.z.dot(home.basis.z) < 0.999:
		return "parou fora do ponto, ou sem olhar a rua (%s)" % _where()
	if _who().npc.show_game_name != not door.is_in_group("game_portal"):
		return "a plaquinha não combina com a porta"
	if length <= WALK_LIMIT:
		return "" if not was_gone else "sumiu, e dava para ir a pé (%.0f m)" % length
	if not was_gone:
		return "não sumiu, e eram %.0f m" % length
	var left := place.route(back_at, home.origin) if place.holds(home.origin) else null
	if left == null:
		return "" if _flat(back_at, home.origin) < 0.05 else "surgiu longe da porta sem haver caminho"
	return "" if left.length > 11.0 and left.length < 19.5 else "surgiu a %.1f m da porta" % left.length


## Passeia: está na vila, fora de porta, e em algum momento vai a outra parada.
func _strolls() -> String:
	if not await _until(func() -> bool: return _is_settled() and _who().berth != null):
		return "não parou em parada nenhuma (%s)" % _where()
	if was_gone and from_village:
		return "sumiu, e podia sair andando dali"
	if _place_of(_id(0)) != "vila" or not _who().npc.show_game_name:
		return "não está na vila (%s)" % _where()
	var from: Vector3 = _who().npc.global_position
	_who().rest = 0.0
	return "" if await _until(func() -> bool: return _flat(_who().npc.global_position, from) > 3.0) else "não passeia"


func _is_gone() -> String:
	if crowd.where_is(_id(0)) != Vector3.INF or crowd.body_of(_id(0)) != null:
		return "ainda responde que está"
	await _until(func() -> bool: return _who() == null, 5.0)
	await process_frame
	# (Quem conversava com ele continua aqui: conta só o corpo e o lugar do que saiu.)
	var bodies := _all_bodies().filter(func(npc: Node) -> bool: return npc.friend.steam_id == _id(0)).size()
	return "" if bodies == 0 and crowd._berths.all(func(berth: RefCounted) -> bool: return berth.held_by != _id(0)) \
			else "ficou um corpo (%d) ou um lugar tomado" % bodies


func _where() -> String:
	var person := _who()
	if person == null:
		return "não está"
	return "em %s, ato %d, indo a %s, alpha %.1f, segurado %.1f, sumindo %s" % [person.npc.global_position, person.walker.act, person.home.origin,
			person.npc.get_alpha(), person.hold, person.is_moving]


func _everything() -> Array:
	var person := _who()
	return [] if person == null else [person.npc.get_instance_id(), person.home, person.walker.act, person.walker.place(), person.is_moving,
			person.is_leaving, person.npc.is_shown(), person.npc.get_alpha(), person.hold, person.number, person.berth, person.walker._route]


# --- A tabela ---------------------------------------------------------------------------------------------------

func _check_table() -> void:
	print("\n== cada notícia, a partir de cada estado ==")
	var started := Time.get_ticks_msec()
	var only: Array = Array(OS.get_cmdline_user_args()).filter(func(word: String) -> bool: return _states().has(word))
	for state: String in _states():
		if not only.is_empty() and not state in only:
			continue
		var wrong: Array[String] = []
		var same := true
		for news: String in _news():
			await _start_over()
			if not await _states()[state].call():
				wrong.append("%s: não cheguei ao estado (%s)" % [news, _where()])
				continue
			if models.is_empty():
				models.append(load(AvatarGallery.shared().find(_who().npc.character).model))
			# A mesma notícia outra vez: nada muda.
			var before := _everything()
			_tell(told.duplicate())
			crowd.ask_again()
			recents.changed.emit()
			same = same and _everything() == before
			_look()
			var result: String = await ((await _news()[news].call()) as Callable).call()
			if result.is_empty() and jump > 0.02:
				result = "saltou %.2f m à vista" % jump
			if result.is_empty() and _who() != null and (not _one_each() or _all_bodies().size() != 1):
				result = "há mais de um corpo"
			if not result.is_empty():
				wrong.append("%s: %s" % [news, result])
		_check("%s: a mesma notícia não muda nada" % state, same)
		_check("%s: as %d notícias acabam certo %s" % [state, _news().size(), wrong], wrong.is_empty())
	print("  (%.0f s)" % ((Time.get_ticks_msec() - started) / 1000.0))


func _start_over() -> void:
	app.show_friend(_id(0))
	_tell([] as Array[SteamFriend])
	await _until(func() -> bool: return _who() == null, 5.0)
	await process_frame
	recents._recent.clear()
	_played_rpg(0)


# --- A abertura, a chegada e você no caminho -----------------------------------------------------------------

## Os 17 da turma, com jogo, sem jogo e ausentes, na primeira notícia: ninguém sai andando em fila.
func _check_opening() -> void:
	print("\n== o hub abre ==")
	var friends := _gang(17)
	friends[0].game_id = rpg_door.app_id
	_tell(friends)
	_check("cada um já está no lugar final (%d)" % crowd._people.size(), crowd._people.size() == 17
			and crowd._people.values().all(func(p: RefCounted) -> bool: return p.is_home() and not p.is_moving))
	await _settle()
	_check("  e aparece nele", At.door(self, rpg_door).size() == 1
			and _flat(crowd.body_of(_id(0)).global_position, rpg_door.friend_spot_at(0).origin) < 0.01)


func _check_arrivals() -> void:
	print("\n== quem fica online ==")
	await _start_over()
	var nearest := INF
	var slow := true
	var spot := Vector3.INF
	for i: int in 24:
		# Uma vez longe dele, para ver onde ele aparece; na seguinte, com o mesmo sorteio, você está ali.
		crowd.rng.seed = 100 + i / 2
		player.global_position = Vector3(0.0, 0.0, 300.0) if i % 2 == 0 else spot + Vector3(1.8, 0.0, 0.0)
		_tick()
		_one()
		_look()
		await _until(func() -> bool: return _who().npc.get_alpha() > 0.0)
		slow = slow and _who().npc.get_alpha() < 0.5
		spot = _who().npc.global_position
		nearest = minf(nearest, _flat(spot, player.global_position))
		_tell([] as Array[SteamFriend])
		await _until(func() -> bool: return _who() == null, 5.0)
		await process_frame
	_check("aparece aos poucos, e longe de você (o mais perto: %.1f m)" % nearest, slow and nearest > 3.9)
	player.global_position = Vector3(0.0, 0.0, 300.0)

	# Já chega jogando: vem andando, como quem estava longe.
	_one(rpg_door.app_id)
	_look()
	was_gone = true
	var result := await _is_at_door(rpg_door, INF)
	_check("fica online já com o jogo aberto: surge antes da porta e anda %s" % result, result.is_empty())


## Seis abrem o mesmo jogo longe, na mesma notícia: surgem antes da porta, e nunca um dentro do outro.
func _check_together() -> void:
	print("\n== seis juntos ==")
	var close: Array[String] = []
	var late: Array[String] = []
	var doors := 0
	for house: Node3D in village._houses:
		if house.game == null:
			continue
		doors += 1
		await _start_over()
		var idle: Array[SteamFriend] = []
		var friends: Array[SteamFriend] = []
		for i: int in 6:
			idle.append(_friend(i))
			friends.append(_friend(i, house.game.app_id))
		_tell(idle)
		await _until(func() -> bool: return crowd._people.values().all(func(person: RefCounted) -> bool:
				return person.npc.get_alpha() == 1.0 and not person.is_moving), 20.0)
		_tell(friends)
		var nearest := [INF]
		var arrived := await _until(func() -> bool:
				var seen: Array = crowd._people.values().filter(func(person: RefCounted) -> bool: return person.npc.get_alpha() > 0.0)
				for i: int in seen.size():
					for k: int in i:
						nearest[0] = minf(nearest[0], _flat(seen[i].npc.global_position, seen[k].npc.global_position))
				return seen.size() == 6 and seen.all(func(person: RefCounted) -> bool: return person.is_home()), 90.0)
		if nearest[0] < 0.6:
			close.append("casa %d: %.2f m" % [doors, nearest[0]])
		if not arrived:
			late.append("casa %d" % doors)
	_check("em %d portas, ninguém surge dentro de outro %s" % [doors, close], doors >= 15 and close.is_empty())
	_check("  e os seis chegam %s" % [late], late.is_empty())


func _check_you_there() -> void:
	print("\n== você no caminho ==")
	await _start_over()
	await _be_standing()
	var app_id := _village_door(30.0, 20.0, WALK_LIMIT - 1.0)
	var door := _door_of(app_id)
	player.global_position = door.friend_spot_at(0).origin
	_one(app_id)
	var closest := [INF]
	var arrived := await _until(func() -> bool:
			if _who().npc.get_alpha() > 0.0:
				closest[0] = minf(closest[0], _flat(_who().npc.global_position, player.global_position))
			return _is_settled())
	_check("no ponto dele: ele fica no seguinte (%.2f m de você)" % closest[0], arrived and closest[0] > 0.75
			and _flat(_who().npc.global_position, door.friend_spot_at(1).origin) < 0.05)

	# Você fala com ele no banco (o hold da ficha): ele só se levanta quando for solto.
	player.global_position = Vector3(0.0, 0.0, 300.0)
	await _start_over()
	await _be_seated()
	crowd.hold(_id(0), 5.0)
	var held: Vector3 = _who().npc.global_position
	_one(_village_door(30.0, 20.0, WALK_LIMIT - 1.0))
	_look()
	_wait(4.5)
	var stayed: bool = _flat(_who().npc.global_position, held) < 0.01
	arrived = await _until(_is_settled)
	_check("segurado no banco, ele não se levanta; solto, vai até a porta", stayed and arrived and not was_gone
			and _flat(_who().npc.global_position, held) > 5.0)

	# Segurado, ele escolheu outra parada, a mais longe da vila: solto, vai a pé.
	await _start_over()
	await _be_standing()
	crowd.hold(_id(0), 1.0)
	var free: Array = crowd._free_berths(_who())
	var far := func(berth: RefCounted) -> float: return place.route(_who().walker.spot, berth.entry()).length
	free.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return far.call(a) > far.call(b))
	var meters: float = far.call(free[0])
	crowd._take(_who(), free[0])
	_look()
	arrived = await _until(_is_settled)
	_check("solto, vai a pé até a parada que escolheu, por longe que seja (%.0f m)" % meters, meters > 90.0 and arrived and not was_gone)

	# Você chega ao ponto dele com ele já a caminho.
	player.global_position = Vector3(0.0, 0.0, 300.0)
	await _be_on_the_way()
	door = _door_of(_game_now())
	player.global_position = door.friend_spot_at(0).origin
	_look()
	arrived = await _until(_is_settled)
	_check("e se você chega antes dele: também, sem sumir (%s)" % _where(), arrived and not was_gone
			and _flat(_who().npc.global_position, door.friend_spot_at(1).origin) < 0.05)

	# Você a 15 m da porta, onde ele surgiria.
	player.global_position = Vector3(0.0, 0.0, 300.0)
	await _start_over()
	await _be_standing()
	app_id = _village_door(100.0, 55.0, INF)
	door = _door_of(app_id)
	player.global_position = place.spot_before(door.friend_spot_at(0).origin, 15.0).origin + Vector3(1.8, 0.0, 0.0)
	_one(app_id)
	_look()
	closest[0] = INF
	arrived = await _until(func() -> bool:
			if was_gone and closest[0] == INF and back_at != Vector3.INF:
				closest[0] = _flat(back_at, player.global_position)
			return _is_settled())
	_check("onde ele surgiria: surge noutro lugar, a %.1f m de você, e chega" % closest[0], arrived and closest[0] > 3.9 and jump < 0.02)
	player.global_position = Vector3(0.0, 0.0, 300.0)


# --- A porta que muda ----------------------------------------------------------------------------------------------

func _check_house() -> void:
	print("\n== a casa muda com ele a caminho ==")
	for state: String in ["a caminho da porta", "na porta", "surgindo antes da porta"]:
		await _start_over()
		_check("ele está %s" % state, await _states()[state].call())
		var app_id := _game_now()
		var house: Node3D = village._houses.filter(func(h: Node3D) -> bool: return h.game != null and h.game.app_id == app_id)[0]
		var index: int = village._houses.find(house)
		var body: Node = crowd.body_of(_id(0))
		village._settle(index, null)
		village.homes_changed.emit()
		_look()
		var gone := await _until(func() -> bool: return _is_settled() and _who().berth != null)
		_check("  a casa esvaziou: ele volta a passear, sem saltar (%.2f m)" % jump, gone and jump < 0.02)
		village._settle(index, village._game_of(app_id))
		village.homes_changed.emit()
		_look()
		var back := await _until(_is_settled)
		_check("  a casa voltou: ele vai até ela, o mesmo corpo", back and jump < 0.02 and crowd.body_of(_id(0)) == body
				and _flat(body.global_position, _door_of(app_id).friend_spot_at(0).origin) < 0.05)

	# O jogo do castelo começa a baixar e ganha casa; depois o download é cancelado, com ele no caminho.
	await _start_over()
	await _be_standing()
	var app: int = hall.get_games()[0].app_id
	_one(app)
	await _until(_is_settled)
	var in_hall: bool = At.door(self, hall).size() == 1
	fake.set_state(root, app, root.get_node("InstallWatch").State.DOWNLOADING)
	await _house_changes(app, false)
	var at_house: bool = _door_of(app) != hall and At.door(self, _door_of(app)).size() == 1
	_look()
	_wait(3.0)
	fake.set_state(root, app, root.get_node("InstallWatch").State.NONE)
	await _house_changes(app, true)
	var returned := await _until(_is_settled)
	_check("o jogo do castelo ganha casa e a perde com ele no meio: volta à estante %s" % [[in_hall, at_house, returned, At.door(self, hall).size(), _where()]], in_hall and at_house and returned
			and At.door(self, hall).size() == 1 and jump < 0.02)


## A casa só troca de dono quando a logo de quem chega já foi lida.
func _house_changes(app_id: int, to_hall: bool) -> void:
	var limit := Time.get_ticks_msec() + 10000
	while (_door_of(app_id) == hall) != to_hall and Time.get_ticks_msec() < limit:
		await process_frame


## O hub dorme e acorda com notícia velha, de cada estado: já no lugar, e a pé só na notícia seguinte.
func _check_waking() -> void:
	print("\n== o hub acorda ==")
	var hub := root.get_node("HubWindow")
	var wrong: Array[String] = []
	for state: String in _states():
		for app_id: int in [0, rpg_door.app_id]:
			await _start_over()
			if not await _states()[state].call():
				wrong.append("%s: não cheguei ao estado" % state)
				continue
			hub.is_sleeping = true
			_one(app_id)
			hub.is_sleeping = false
			hub.woke_up.emit()
			var person := _who()
			if person == null or not person.is_home() or person.is_moving or person.is_leaving \
					or _flat(person.npc.global_position, person.home.origin) > 0.05:
				wrong.append("%s, jogo %d: %s" % [state, app_id, _where()])
	_check("de cada estado, já no lugar final %s" % [wrong], wrong.is_empty())

	for delay: float in [0.0, 25.0]:  # a Steam pode demorar a responder
		await _start_over()
		await _be_standing()
		hub.is_sleeping = true
		hub.is_sleeping = false
		hub.woke_up.emit()
		_who().rest = 1000.0  # ele não sai para passear nessa espera
		_wait(delay)
		var app_near := _village_door(30.0, 20.0, WALK_LIMIT - 1.0)
		_one(app_near)
		_look()
		var walked := false
		for i: int in 30:
			_tick()
			walked = walked or _who().is_going()
		_check("a primeira notícia, %.0f s depois de acordar: some e já surge na porta, sem andar" % delay, not walked and _is_settled()
				and jump < 0.02 and _flat(back_at, _door_of(app_near).friend_spot_at(0).origin) < 0.05)
	_one()
	_look()
	_wait(3.0)
	_check("a segunda: sai andando", not was_gone and _who().is_going())


## Na Leve andam quatro: quem abriu um jogo passa na frente, e todos chegam.
func _check_quality() -> void:
	print("\n== muitos ao mesmo tempo, na Leve ==")
	await _start_over()
	app.set_quality("leve")
	var friends := _gang(24)
	for i: int in friends.size():
		friends[i] = _friend(i)
		_played_rpg(i)
	_tell(friends)
	await _until(func() -> bool: return crowd._people.values().all(func(p: RefCounted) -> bool: return p.npc.get_alpha() == 1.0), 60.0)
	_wait(20.0)
	# Um deles, com quatro passeando perto do fim: é ele quem tem mais caminho, e mesmo assim passa.
	At.stand(self, _id(0))
	crowd.hold(_id(0), 0.0)
	_who().rest = 1000.0
	var app_id := _village_door(38.0, 30.0, WALK_LIMIT)
	var going := func() -> Array: return crowd._people.values().filter(func(p: RefCounted) -> bool:
			return p.is_going() and not p.is_moving and not p.waits_turn)
	var full := await _until(func() -> bool: return going.call().size() == 4 and going.call().all(func(p: RefCounted) -> bool:
			return p.walker.left() > 6.0 and p.walker.left() < 28.0), 1200.0)
	friends[0].game_id = app_id
	_tell(friends)
	_wait(1.0)
	_check("com quatro passeando, quem abre um jogo sai na hora, e outro espera (%d)" % app_id, app_id != 0 and full and _who().is_going()
			and not _who().waits_turn and going.call().size() <= 4)
	var doors: Array = village.get_game_ids()
	for i: int in 9:
		friends[i].game_id = doors[(i * 5) % doors.size()]
	_tell(friends)
	var busiest := 0
	var closest := INF
	var arrived := false
	for i: int in 4000:
		_tick()
		busiest = maxi(busiest, crowd._people.values().filter(func(p: RefCounted) -> bool:
				return p.is_going() and not p.is_moving and not p.waits_turn).size())
		var seen: Array = crowd._people.values().filter(func(p: RefCounted) -> bool: return p.npc.get_alpha() > 0.0 and not p.is_moving)
		for a: RefCounted in seen:
			if a.is_going():
				for b: RefCounted in seen:
					if a != b:
						closest = minf(closest, _flat(a.npc.global_position, b.npc.global_position))
		if friends.slice(0, 9).all(func(f: SteamFriend) -> bool: return crowd._people[f.steam_id].is_home()):
			arrived = true
			break
	var missing: Array = range(9).filter(func(i: int) -> bool: return (not crowd._people[_id(i)].is_home()
			or not At.door(self, _door_of(friends[i].game_id)).any(func(npc: Node) -> bool: return npc.friend.steam_id == _id(i))))
	var why: Array = missing.map(func(i: int) -> String:
			var p: RefCounted = crowd._people[_id(i)]
			return ("%d: em %s, indo a %s, ato %d, alpha %.1f, espera %s, parado há %.0f s" % [i, p.npc.global_position, p.home.origin, p.walker.act,
					p.npc.get_alpha(), p.waits_turn, p.walker.stuck]))
	_check("os nove chegam às portas %s" % [why], arrived and missing.is_empty())
	_check("e nunca mais de quatro andando (%d), nem colados (%.2f m)" % [busiest, closest], busiest <= 4 and closest > 0.6)
	app.set_quality("alta")


## A cidade é refeita, sem a vila, com ele a caminho de uma porta dela.
func _check_new_city() -> void:
	await _start_over()
	_check("ele está a caminho de uma porta da vila", await _be_on_the_way())
	city.queue_free()
	await process_frame
	await process_frame
	await _make_city(false)
	_meet_city()
	# Sem a vila, o jogo dele tem prédio na grade.
	var where := _place_of(_id(0))
	_check("na cidade nova, sem a vila: já na porta da grade, um corpo só (%s)" % where, where == ("porta" if _door_of(_game_now()) != null else "praça")
			and _who().is_home() and _all_bodies().size() == 1)
	var shown := await _until(_is_settled)
	_check("  e aparece", shown)
	_one()
	await _until(func() -> bool: return _is_settled() and _place_of(_id(0)) == "praça")
	_check("  fecha o jogo: vai à praça", _place_of(_id(0)) == "praça")
	_one(other_door.app_id)
	_look()
	var there := await _until(func() -> bool: return _is_settled() and _who().berth == null)
	_check("  e ainda vai às portas da grade", there and jump < 0.02
			and _flat(_who().npc.global_position, other_door.friend_spot_at(0).origin) < 0.05)


# --- Quem abre um jogo de uma ponta sai andando pelo arco do centro (Fase 28.8) --------------------

func _check_center_exit() -> void:
	print("\n== saindo pelo arco do centro ==")
	var center_node: Node3D = city.get_node("Center")
	var plan: CenterPlan = center_node.get_plan()
	var center_place: FriendPlace = city.get_friend_places()[0]

	# 1) Amigo no centro (sem RPG recente) abre um jogo de uma ponta da grade: sai andando pelo arco dela.
	await _start_over()
	recents._recent.clear()
	_one()
	await _until(_is_settled)
	_check("amigo 0 está sentado no centro", center_place.holds(_who().npc.global_position) and _who().walker.seated == 1.0)
	var other_cat: String = root.get_node("GameCategories").get_category_id(other_door.app_id)
	var other_tip: TipSpec = Profiles.world().tip_of(other_cat)
	var arch_pos: Vector3 = plan.exits.filter(func(e: CenterPlan.Exit) -> bool: return e.tip.id == other_tip.id)[0].arch.place.origin
	_one(other_door.app_id)
	_look()
	var min_to_arch := [INF]
	var faded_r := [0.0]
	var left_center := await _until(func() -> bool:
			var spot: Vector3 = _who().npc.global_position
			if not was_gone and _who().npc.get_alpha() > 0.0:
				min_to_arch[0] = minf(min_to_arch[0], _flat(spot, arch_pos))
				if _who().is_moving and faded_r[0] == 0.0:
					faded_r[0] = Vector2(spot.x, spot.z).length()
			return _is_settled())
	_check("jogo da grade (%s): saiu andando pelo arco dela (a %.1f m do meio, sumiu a %.1f m) e chegou na porta" % [other_tip.id, min_to_arch[0], faded_r[0]],
			left_center and min_to_arch[0] < 1.5 and faded_r[0] > CenterPlan.ARCH_RADIUS
			and _flat(_who().npc.global_position, other_door.friend_spot_at(0).origin) < 0.05 and jump < 0.02)

	# 2) Amigo no centro abre um jogo da vila: sai pelo arco da vila e surge ~15 m antes da porta (27.7).
	await _start_over()
	recents._recent.clear()
	_one()
	await _until(_is_settled)
	var vila_arch: Vector3 = plan.exits[0].arch.place.origin
	_one(rpg_door.app_id)
	_look()
	min_to_arch[0] = INF
	var reached_rpg := await _until(func() -> bool:
			if not was_gone and _who().npc.get_alpha() > 0.0:
				min_to_arch[0] = minf(min_to_arch[0], _flat(_who().npc.global_position, vila_arch))
			return _is_settled())
	var rpg_walk := place.route(back_at, rpg_door.friend_spot_at(0).origin) if back_at.is_finite() and place.holds(back_at) else null
	_check("jogo da vila: saiu pelo arco da vila (a %.1f m), surgiu a %.1f m da porta e foi a pé" % [min_to_arch[0], rpg_walk.length if rpg_walk != null else -1.0],
			reached_rpg and min_to_arch[0] < 1.5 and was_gone and rpg_walk != null and rpg_walk.length > 11.0 and rpg_walk.length < 19.5
			and _flat(_who().npc.global_position, rpg_door.friend_spot_at(0).origin) < 0.05 and jump < 0.02)

	# 3) Fecha o jogo no meio do caminho até o arco: volta para o centro sem sumir.
	await _start_over()
	recents._recent.clear()
	_one()
	await _until(_is_settled)
	_one(other_door.app_id)
	_look()
	await _until(func() -> bool: return _who().is_exiting and _who().walker.act == FriendSteps.Act.WALKING and _who().walker._walked > 2.0)
	_one()
	var back_in_center := await _until(func() -> bool: return _is_settled() and _who().berth != null and center_place.holds(_who().npc.global_position))
	_check("fechou o jogo no meio da saída pelo arco: voltou ao centro sem sumir", back_in_center and not was_gone and jump < 0.02)

	# 4) Troca de jogo no meio da saída para outro de outra ponta: desvia para o outro arco.
	await _start_over()
	recents._recent.clear()
	_one()
	await _until(_is_settled)
	_one(other_door.app_id)
	_look()
	await _until(func() -> bool: return _who().is_exiting and _who().walker.act == FriendSteps.Act.WALKING and _who().walker._walked > 2.0)
	_one(rpg_door.app_id)
	min_to_arch[0] = INF
	var switched := await _until(func() -> bool:
			if not was_gone and _who().npc.get_alpha() > 0.0:
				min_to_arch[0] = minf(min_to_arch[0], _flat(_who().npc.global_position, vila_arch))
			return _is_settled())
	_check("trocou para jogo de outra ponta no meio: foi pelo arco da vila (a %.1f m) e chegou" % min_to_arch[0],
			switched and min_to_arch[0] < 1.5 and _flat(_who().npc.global_position, rpg_door.friend_spot_at(0).origin) < 0.05 and jump < 0.02)

	# 5) Arco fechado: não tenta atravessar a grade; some no lugar e surge na porta.
	await _start_over()
	recents._recent.clear()
	_one()
	await _until(_is_settled)
	var saved_exit := center_place.exit_of
	center_place.exit_of = func(_app_id: int) -> Vector3: return Vector3.INF
	_one(other_door.app_id)
	_look()
	var closed_ok := await _until(_is_settled)
	center_place.exit_of = saved_exit
	_check("com o arco fechado, some sem ir contra a grade e chega na porta",
			closed_ok and was_gone and _flat(_who().npc.global_position, other_door.friend_spot_at(0).origin) < 0.05 and jump < 0.02)

	# 6) Acordando do sono (is_late): pula a caminhada pelo arco e já surge na porta.
	await _start_over()
	recents._recent.clear()
	_one()
	await _until(_is_settled)
	var hub := root.get_node("HubWindow")
	hub.is_sleeping = true
	hub.is_sleeping = false
	hub.woke_up.emit()
	_who().rest = 1000.0
	_one(other_door.app_id)
	_look()
	var walked_late := false
	for i: int in 30:
		_tick()
		walked_late = walked_late or _who().is_exiting or _who().is_going()
	_check("ao acordar do sono, pula o arco e surge direto na porta",
			not walked_late and _is_settled() and _flat(_who().npc.global_position, other_door.friend_spot_at(0).origin) < 0.05 and jump < 0.02)

	# 7) Segurado no banco do centro: espera ser solto para sair andando pelo arco.
	await _start_over()
	recents._recent.clear()
	_one()
	await _until(_is_settled)
	crowd.hold(_id(0), 5.0)
	var held_at: Vector3 = _who().npc.global_position
	_one(other_door.app_id)
	_look()
	_wait(4.5)
	var stayed_held: bool = _flat(_who().npc.global_position, held_at) < 0.01
	min_to_arch[0] = INF
	var exited_after := await _until(func() -> bool:
			if not was_gone and _who().npc.get_alpha() > 0.0:
				min_to_arch[0] = minf(min_to_arch[0], _flat(_who().npc.global_position, arch_pos))
			return _is_settled())
	_check("segurado no centro, só sai pelo arco depois de solto (a %.1f m do meio)" % min_to_arch[0],
			stayed_held and exited_after and min_to_arch[0] < 1.5
			and _flat(_who().npc.global_position, other_door.friend_spot_at(0).origin) < 0.05 and jump < 0.02)
