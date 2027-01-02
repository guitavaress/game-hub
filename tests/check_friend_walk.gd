extends SceneTree
## Teste do PASSEIO dos amigos (Fase 27.5): 10 minutos simulados na vila de verdade, com 12 amigos
## andando ao mesmo tempo, a equipe da luz indo e vindo com downloads, e você no caminho.
##
## O que se confere, sempre pelo que se veria (onde cada corpo está), e nunca pelo que o passeio
## diz de si:
##   - ninguém entra em casa, banco, poste, caixote ou carroça;
##   - dois corpos (amigos, você e os robôs) nunca ficam a menos de 0,6 m;
##   - ninguém que quer andar fica mais de 20 s sem sair de um círculo de 1 m;
##   - ninguém pula, anda de costas pela rua, nem senta fora do banco;
##   - a 4, 60 e 144 quadros por segundo o passeio rende quase o mesmo;
##   - com você plantado no meio da volta estreita da praça, quase ninguém precisa sumir.
##
## O relógio é do teste: nada anda sozinho. Cada rodada tem a sua semente.
## Uma rodada só: ... -s res://tests/check_friend_walk.gd -- 4   (ou 60, 144, praca, andando, cercado, cantos)

const Probe := preload("res://tests/friend_places_probe.gd")
const MINUTES: float = 10.0
const CLOSEST: float = 0.6
## Quanto os 12 andam juntos em dez minutos (m), seja qual for a taxa de quadros.
const METERS: float = 8480.0
const STUCK: float = 20.0
## A folga até uma parede: o corpo tem 0,35 m, e os pés passam perto de um degrau.
const WALL: float = 0.3

var failures: int = 0
var city: Node
var crowd: Node3D
var village: Node
var crew: Node3D
var player: Node3D
## Onde se passeia agora.
var place: FriendPlace
var fake: GDScript


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	fake = load("res://tests/fake_library.gd")
	fake.install(root, 60, true, true)
	city = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	crowd = get_first_node_in_group("friend_crowd")
	village = get_first_node_in_group("game_place")
	crew = village.get_node("LightCrew")
	player = get_first_node_in_group("player")
	for node: Node in [crowd, crew, player]:
		node.set_process(false)
		node.set_physics_process(false)
	var only := _parts()
	if only != PackedStringArray(["praca"]):
		await _bring_friends(40, true)
	for part: Array in [["4", _stroll.bind(4.0, 11, false)], ["60", _stroll.bind(60.0, 22, false)],
			["144", _stroll.bind(144.0, 33, false)], ["andando", _stroll.bind(30.0, 44, true)]]:
		if part[0] in only:
			(part[1] as Callable).call()
	if "praca" in only:
		await _bring_friends(12, false)
		var vanished := 0
		for seed_number: int in range(51, 63):
			vanished += _stroll(30.0, seed_number, false, true)
		_check("e nas doze rodadas juntas, no máximo 3 (%d)" % vanished, vanished <= 3)
	if "cercado" in only:
		await _check_surrounded()
	if "cantos" in only:
		_check_corners()
	print("\nRESULTADO: ", "TUDO OK" if failures == 0 else "%d FALHA(S)" % failures)
	quit()


## As rodadas deste arquivo. A de 144 e a da praça têm o delas (check_friend_walk_144 e _praca), para
## correrem ao mesmo tempo na bateria.
func _parts() -> PackedStringArray:
	var only := OS.get_cmdline_user_args()
	return only if not only.is_empty() else PackedStringArray(["4", "60", "andando", "cercado", "cantos"])


func _check(what: String, passed: bool) -> void:
	print("  [%s] %s" % ["ok" if passed else "FALHOU", what])
	if not passed:
		failures += 1


## Amigos inventados: os que jogaram RPG vão para a vila, e os outros, para a praça.
func _bring_friends(count: int, played_rpg: bool) -> void:
	place = village.get_friend_place() if played_rpg else city.get_friend_places()[0]
	var friends: Array[SteamFriend] = []
	var recents := root.get_node("FriendRecents")
	var rpg: int = village.get_game_ids()[0]
	for i: int in count:
		var friend := SteamFriend.new()
		friend.steam_id = "765611900000%05d" % (100 + i)
		friend.name = "Inventado %d" % i
		friend.status = SteamFriend.Status.ONLINE
		friends.append(friend)
		var game := RecentGame.new()
		game.app_id = rpg
		game.minutes = 60
		if played_rpg:
			recents._recent[friend.steam_id] = [game] as Array[RecentGame]
		else:
			recents._recent.erase(friend.steam_id)
	# A chegada é sempre a mesma: com a semente dela, você longe e o passeio parado enquanto os
	# personagens carregam. (Andando nesse meio-tempo, cada computador começaria de um ponto.)
	player.global_position = Vector3(0.0, 0.0, 60.0)
	crowd.rng.seed = 1
	crowd._chat_in = crowd.FIRST_CHAT.x
	root.get_node("FriendsService")._set_friends(friends)
	var limit := Time.get_ticks_msec() + 60000
	while not _npcs().all(func(npc: Node) -> bool: return npc.get_alpha() == 1.0) and Time.get_ticks_msec() < limit:
		crowd._turns_in = 0.0
		crowd.advance(0.0)
		await process_frame
	_check("os %d estão no lugar deles, à vista" % count, _npcs().size() == count and _npcs().all(func(npc: Node) -> bool:
			return npc.get_alpha() == 1.0 and place.holds(npc.global_position)))
	for npc: Node in _npcs():
		npc.set_process(false)
		npc._collision.disabled = true  # a conferência procura parede, e não gente


func _npcs() -> Array:
	return crowd.find_children("*", "FriendNpc", true, false)


func _walkers() -> Array:
	return crowd._people.values().filter(func(person: RefCounted) -> bool: return person.is_going())


## Dez minutos na vila, ou cinco na volta da praça.
func _stroll(fps: float, seed_number: int, you_walk: bool, in_plaza: bool = false) -> int:
	print("\n== %s, %d quadros por segundo, %s ==" % ["na praça" if in_plaza else "na vila", fps,
			"você andando de frente para eles" if you_walk else "você parado na mão direita"])
	var minutes := MINUTES / 2.0 if in_plaza else MINUTES
	var started := Time.get_ticks_msec()
	crowd.rng.seed = seed_number
	var road := place.route(place.path.sample_baked(20.0) * Vector3(1, 0, 1), place.path.sample_baked(place.reach.y - 20.0) * Vector3(1, 0, 1))
	var you := 20.0
	var you_way := 1.0
	if not you_walk:
		you = road.length * 0.45
	player.global_position = road.at(you, 1.0).origin
	var along := place.reach.x + fposmod(seed_number * 5.0, place.reach.y - place.reach.x)
	if in_plaza:
		player.global_position = place.path.sample_baked(along) * Vector3(1, 0, 1)
	# Ninguém surge em cima de ninguém: se há um amigo ali, você fica um pouco adiante.
	while _bodies(false).any(func(body: Array) -> bool: return _flat(body[1], player.global_position) < 1.0):
		if in_plaza:
			along = place.reach.x + fposmod(along - place.reach.x + 0.5, place.reach.y - place.reach.x)
			player.global_position = place.path.sample_baked(along) * Vector3(1, 0, 1)
		else:
			you += 0.5
			player.global_position = road.at(you, 1.0).origin
	# As casas perto de você: de longe, a equipe não vem.
	var houses: Array = village._houses.filter(func(house: Node3D) -> bool: return house.game != null)
	houses.sort_custom(func(a: Node3D, b: Node3D) -> bool:
			return _flat(a.global_position, road.at(road.length * 0.45, 0.0).origin) < _flat(b.global_position, road.at(road.length * 0.45, 0.0).origin))
	var crew_ids: Array[int] = [houses[2].game.app_id, houses[5].game.app_id, houses[8].game.app_id]

	var delta := 1.0 / fps
	var tight := ["", INF]
	var stuck := ["", 0.0]
	var wall := ""
	var jump := ""
	# De costas só se dá um passo, para sair da frente de alguém: o mais longo de cada um (s).
	var backs: Dictionary[String, float] = {}
	var backwards := 0.0
	var off_bench := ""
	var total := 0.0
	var busiest := 0
	var walking_sum := 0
	var rescues := 0
	var cost := 0
	var before: Dictionary = {}
	var anchors: Dictionary = {}
	var crew_time := 0.0
	var time := 0.0
	var next_wall := 0.0
	var download := -1
	var frames := 0
	while time < minutes * 60.0:
		time += delta
		frames += 1
		# Um download atrás do outro: a equipe vem, trabalha, comemora e vai embora.
		if in_plaza:
			pass
		elif int(time / 100.0) != download:
			if download >= 0:
				fake.set_state(root, crew_ids[download % 3], root.get_node("InstallWatch").State.READY)
			download = int(time / 100.0)
		if in_plaza:
			pass
		elif fmod(time, 100.0) < 60.0:
			fake.set_state(root, crew_ids[download % 3], root.get_node("InstallWatch").State.DOWNLOADING, false)
		else:
			fake.set_state(root, crew_ids[download % 3], root.get_node("InstallWatch").State.READY, false)
		if you_walk:
			# Você anda reto pela rua, na contramão, e para quando encosta em alguém.
			var next := you + you_way * 2.5 * delta
			var next_way := you_way
			if next < 5.0 or next > road.length - 5.0:
				next = you
				next_way = -you_way  # e atravessa a rua, se não houver ninguém do outro lado
			var spot := road.at(next, -next_way).origin
			if _bodies(false).all(func(body: Array) -> bool:
					return _flat(body[1], spot) >= minf(0.76, _flat(body[1], player.global_position))):
				you = next
				you_way = next_way
				player.global_position = spot
		crew.advance(delta)
		var from := Time.get_ticks_usec()
		crowd.advance(delta)
		cost += Time.get_ticks_usec() - from

		# Cada um que anda contra todos: dois parados não mudam de distância.
		var bodies := _bodies(true)
		for a: Array in bodies:
			if not a[3]:
				continue
			for b: Array in bodies:
				if a[0] == b[0] or (a[2] and (b[2] or b[0] == "você")) or (b[2] and a[0] == "você"):
					continue  # os robôs entre si e com você: é com a equipe (check_light_crew)
				var gap: float = (a[1] as Vector3).distance_to(b[1])
				if gap < tight[1]:
					tight = ["%s e %s aos %.0f s" % [a[0], b[0], time], gap]
		for robot: Node3D in crew._robots:
			if robot.buried < 1.0:
				crew_time += delta / 3.0
		var going := 0
		for id: String in crowd._people:
			var person: RefCounted = crowd._people[id]
			var walker: RefCounted = person.walker
			var spot: Vector3 = crowd.body_of(id).global_position
			if person.is_moving:
				rescues += 1
				print("   socorro: %s aos %.0f s, em %s; perto: %s" % [person.npc.friend.name, time, spot, bodies.filter(func(body: Array) -> bool:
						return _flat(body[1], spot) < 2.0 and body[0] != person.npc.friend.name).map(func(body: Array) -> String: return "%s %s" % [body[0], body[1]])])
				person.is_moving = false
				crowd._place_now(person)
				before.erase(id)
				continue
			if person.is_going():
				going += 1
				if not anchors.has(id) or _flat(anchors[id][0], spot) > 1.0:
					anchors[id] = [spot, time]
				elif time - float(anchors[id][1]) > stuck[1]:
					stuck = ["%s aos %.0f s, em %s" % [person.npc.friend.name, time, spot], time - float(anchors[id][1])]
			else:
				anchors.erase(id)
				var stop: FriendPlace.Stop = person.berth.stop
				if spot.distance_to(person.berth.spot().origin) > 0.02 or (stop.seat > 0.0) != (walker.seated == 1.0):
					off_bench = "%s: %s" % [person.npc.friend.name, spot]
			if before.has(id):
				var step: Vector3 = spot - before[id]
				step.y = 0.0
				total += step.length()
				# De longe da câmera, ele junta uns quadros num passo só, até LONGEST.
				var most: float = maxf(delta, FriendSteps.LONGEST) if walker.is_far else delta
				if step.length() > 1.7 * minf(most, 1.0) + 0.01:
					jump = "%s: %.2f m num quadro, aos %.0f s" % [person.npc.friend.name, step.length(), time]
				if step.length() > 0.6 * most and step.normalized().dot(person.npc.global_basis.z) < -0.3 and walker._back == 0.0:
					backs[id] = backs.get(id, 0.0) + most
					backwards = maxf(backwards, backs[id])
				elif walker.owed == 0.0:  # de longe, há quadros em que ele nem se mexe
					backs[id] = 0.0
			before[id] = spot
		busiest = maxi(busiest, going)
		walking_sum += going
		if time >= next_wall:
			next_wall = time + 0.5
			for id: String in crowd._people:
				var person: RefCounted = crowd._people[id]
				if person.is_going() and person.walker._back == 0.0:
					var hit: String = Probe.solid_at(root.world_3d, person.walker.spot, WALL)
					if hit != "":
						wall = "%s dentro de %s, aos %.0f s" % [person.npc.friend.name, hit, time]
	print("   %.0f m andados | %.1f andando em média | %d socorros | %.2f ms por quadro | %.0f s de relógio" % [total, walking_sum / float(frames), rescues,
			cost / 1000.0 / frames, (Time.get_ticks_msec() - started) / 1000.0])
	if not in_plaza:
		_check("12 andando ao mesmo tempo, e nunca mais (%d)" % busiest, busiest == 12 and walking_sum / float(frames) > 10.0)
		_check("rende o mesmo passeio em qualquer computador (%.0f m)" % total, absf(total - METERS) < METERS * 0.05)
	_check("a equipe da luz esteve na rua por %.0f s" % crew_time, crew_time > 120.0 or in_plaza)
	_check("ninguém entra em nada %s" % wall, wall.is_empty())
	_check("o mais perto que dois corpos chegaram: %.2f m (%s)" % [tight[1], tight[0]], tight[1] >= CLOSEST)
	_check("o que mais esperou: %.1f s (%s)" % [stuck[1], stuck[0]], stuck[1] <= STUCK)
	_check("ninguém pula %s" % jump, jump.is_empty())
	_check("ninguém anda de costas mais que um passo (%.1f s)" % backwards, backwards <= 1.0)
	_check("quem parou está no lugar dele, e só senta no banco %s" % off_bench, off_bench.is_empty())
	if in_plaza:
		# O pior ponto do hub: você plantado no meio de uma rua de 2,4 m, com gente indo e vindo por ela.
		# Só um lado passa, um de cada vez, e às vezes alguém desiste; sem os desvios, são dezenas.
		_check("quase ninguém precisou sumir para sair do lugar (%d)" % rescues, rescues <= 3)
	elif you_walk:
		# Este "você" nunca dá um passo para o lado. Cara a cara com alguém, os dois podem ficar um
		# esperando o outro: aí o amigo some e reaparece no lugar dele, como tem de ser.
		_check("no máximo um precisou sumir para sair do lugar (%d)" % rescues, rescues <= 1)
	else:
		_check("ninguém precisou sumir para sair do lugar (%d)" % rescues, rescues == 0)
	return rescues


## Todos os corpos à vista: [quem, onde, é robô, anda].
func _bodies(with_you: bool) -> Array[Array]:
	var bodies: Array[Array] = []
	for person: RefCounted in crowd._people.values():
		if not person.is_moving:
			bodies.append([person.npc.friend.name, person.npc.global_position, false, person.is_going()])
	for robot: Node3D in crew._robots:
		if robot.buried < 1.0:
			bodies.append([robot.name, robot.global_position, true, true])
	if with_you:
		bodies.append(["você", player.global_position, false, true])
	return bodies


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## CERCADO: você, sentado, com gente parada em volta de todo lado, e uma parede de gente no meio
## da rua. Quem quer andar não pode ficar preso mais que o prometido, e sai de lá sumindo.
func _check_surrounded() -> void:
	print("\n== cercado ==")
	crowd.rng.seed = 5
	var person: RefCounted = null
	# Com caminho pela frente: quem está quase na parada chega, e nunca fica preso.
	for i: int in 200:
		if person != null:
			break
		crowd.advance(0.1)
		for other: RefCounted in crowd._people.values():
			if person == null and other.is_going() and other.walker.act == FriendSteps.Act.WALKING and other.walker.left() > 15.0:
				person = other
	_check("há alguém andando para cercar", person != null)
	if person == null:
		return
	# Seis corpos firmes no lugar, em volta dele, e que nunca saem: não há por onde passar.
	var cage: Array[FriendSteps.Someone] = []
	var middle: Vector3 = person.walker.spot
	for i: int in 6:
		var post := FriendSteps.Someone.new()
		post.spot = middle + Vector3(sin(i * TAU / 6.0), 0.0, cos(i * TAU / 6.0)) * 0.9
		cage.append(post)
	player.global_position = middle + Vector3(0.0, 0.0, 60.0)
	var waited := 0.0
	var closest := INF
	while not person.is_moving and waited < 60.0:
		crowd._steps.around.append_array(cage)
		_advance_with(cage, 1.0 / 30.0)
		waited += 1.0 / 30.0
		for post: FriendSteps.Someone in cage:
			closest = minf(closest, _flat(person.walker.spot, post.spot))
	_check("preso de todo lado, ele some para sair (em %.1f s)" % waited, waited <= STUCK and person.is_moving)
	_check("e não atravessou ninguém (%.2f m)" % closest, closest >= CLOSEST)
	var limit := Time.get_ticks_msec() + 5000
	while (person.is_moving or person.npc.get_alpha() < 1.0) and Time.get_ticks_msec() < limit:
		person.npc._advance_fade(0.1)
		crowd.advance(0.1)
		await process_frame
	_check("reapareceu no lugar dele, fora da roda", not person.is_moving and person.npc.get_alpha() == 1.0
			and _flat(person.walker.spot, middle) > 2.0)

	# Com a rua aberta, quem chega aos 5 s preso troca de caminho já, e não aos 6. Só fica no
	# mesmo quem não tem para onde ir: nenhuma parada livre à distância de um passeio. São dez
	# momentos, de 3 em 3 s.
	var asked := 0
	var could := 0
	var stayed: Array[String] = []
	for moment: int in 10:
		for other: RefCounted in crowd._people.values():
			if other.is_going() and other.berth != null and other.walker.act == FriendSteps.Act.WALKING and other.walker.left() > 15.0:
				var route: FriendPlace.Route = other.walker._route
				var has_choice := _has_choice(other)
				other.walker.stuck = crowd.GIVE_UP + 0.1
				crowd._give_turns()
				asked += 1
				could += int(has_choice)
				if has_choice and other.walker._route == route:
					stayed.append("%s no momento %d" % [other.npc.friend.name, moment])
				other.walker.stuck = 0.0
		for i: int in 30:
			crowd.advance(0.1)
	_check("aos 5 s preso, quem tem para onde ir troca de caminho (%d de %d tinham) %s" % [could, asked, stayed],
			stayed.is_empty() and could > asked / 2)


## Há uma parada boa para ele agora? Vazia, sem ninguém a 3 m dela, a 8 m ou mais e a 90 m ou
## menos daqui, e com o começo do caminho livre. O ausente só quer um banco.
func _has_choice(person: RefCounted) -> bool:
	var from: Vector3 = crowd._steps.start_of(person.walker)
	var open := 0
	var closed := 0
	for berth: RefCounted in crowd._berths:
		var entry: Vector3 = berth.entry()
		if berth.place != person.answer.place or not berth.held_by.is_empty() or berth.stop.kind == FriendPlace.Kind.PAIR \
				or (person.answer.kind == crowd.Kind.SEAT and berth.stop.seat == 0.0) \
				or _flat(from, entry) < 8.0 or _flat(from, entry) > 90.0:
			continue
		var route: FriendPlace.Route = berth.place.route(from, entry)
		if route == null or not crowd._steps.is_open(person.walker, route):
			closed += 1
		elif _bodies(true).all(func(body: Array) -> bool:
				return body[0] == person.npc.friend.name or (_flat(body[1], entry) > 3.0 and _flat(body[1], berth.spot().origin) > 3.0)):
			open += 1
	# Ele só tenta quatro: com quatro caminhos fechados, pode não chegar ao aberto.
	return open > 0 and closed < crowd.CHOICES


## O passeio com mais gente em volta do que o crowd conhece.
func _advance_with(extra: Array[FriendSteps.Someone], delta: float) -> void:
	crowd._look_around(delta)
	crowd._steps.around.append_array(extra)
	crowd._turns_in -= delta
	if crowd._turns_in <= 0.0:
		crowd._turns_in = 0.25
		crowd._give_turns()
	var going: Array[FriendSteps.Walker] = []
	for person: RefCounted in _walkers():
		if not person.is_moving:
			going.append(person.walker)
	crowd._steps.advance(going, delta)
	for person: RefCounted in crowd._people.values():
		if going.has(person.walker):
			crowd._follow(person)


## CANTOS: três numa rua sem saída, só com a conta do passo. Dois de frente um para o outro, um
## atrás do outro, e três que se cruzam no mesmo ponto: todos chegam.
func _check_corners() -> void:
	print("\n== de frente, em fila e três no mesmo ponto ==")
	for what: String in ["frente a frente, no estreito", "em fila", "três no mesmo ponto"]:
		var steps := FriendSteps.new()
		var walkers: Array[FriendSteps.Walker] = []
		var paths: Array = {"frente a frente, no estreito": [[Vector3(0, 0, -6), Vector3(0, 0, 6)], [Vector3(0, 0, 6), Vector3(0, 0, -6)]],
				"em fila": [[Vector3(0, 0, -6), Vector3(0, 0, 6)], [Vector3(0, 0, -7), Vector3(0.9, 0, 6)], [Vector3(0, 0, -8), Vector3(-0.9, 0, 6)]],
				"três no mesmo ponto": [[Vector3(-6, 0, 0), Vector3(6, 0, 0)], [Vector3(0, 0, -6), Vector3(0, 0, 6)], [Vector3(6, 0, 6), Vector3(-6, 0, -6)]]}[what]
		for i: int in paths.size():
			var walker := FriendSteps.Walker.new()
			walker.rank = i
			steps.put(walker, Transform3D(Basis.IDENTITY, paths[i][0]))
			walkers.append(walker)
			steps.around.append(walker)
		for i: int in paths.size():
			steps.go(walkers[i], _straight(paths[i][0], paths[i][1], 1.3), Transform3D(Basis.IDENTITY, paths[i][1]))
		var closest := INF
		var worst := 0.0
		var time := 0.0
		while time < 60.0 and walkers.any(func(walker: FriendSteps.Walker) -> bool: return walker.act != FriendSteps.Act.STILL):
			steps.advance(walkers, 1.0 / 60.0)
			time += 1.0 / 60.0
			for a: int in walkers.size():
				worst = maxf(worst, walkers[a].stuck)
				for b: int in range(a + 1, walkers.size()):
					closest = minf(closest, _flat(walkers[a].spot, walkers[b].spot))
		_check("%s: todos chegam (%.0f s, espera de até %.1f s, %.2f m)" % [what, time, worst, closest],
				time < 40.0 and worst < 10.0 and closest >= CLOSEST)

	# O NÓ DA PRAÇA: você plantado quase no meio da rua estreita, e dois de frente um para o outro ao
	# seu lado, onde só passa um. Quem não tem a vez se vira e volta por onde veio, de frente para onde
	# vai. (Que isso solta os dois, quem diz é a soma das rodadas da praça.)
	for fps: float in [60.0, 4.0]:
		var least := INF
		var worst_side := 1.0
		var nearest_two := INF
		for late: float in [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]:
			var steps := FriendSteps.new()
			var you := FriendSteps.Someone.new()
			you.spot = Vector3(-0.2, 0, 0)
			steps.around = [you]
			var walkers: Array[FriendSteps.Walker] = []
			for path: Array in [[Vector3(0, 0, -6), Vector3(0, 0, 6)], [Vector3(0, 0, 6 + late), Vector3(0, 0, -6)]]:
				var walker := FriendSteps.Walker.new()
				walker.rank = 1 - walkers.size()
				steps.put(walker, Transform3D(Basis.IDENTITY, path[0]))
				steps.go(walker, _straight(path[0], path[1], 1.2), Transform3D(Basis.IDENTITY, path[1]))
				walkers.append(walker)
				steps.around.append(walker)
			var farthest := -INF
			var went_back := 0.0
			for i: int in int(20.0 * fps):
				steps.advance(walkers, 1.0 / fps)
				nearest_two = minf(nearest_two, _flat(walkers[0].spot, walkers[1].spot))
				# O primeiro anda para +Z, e é ele quem não tem a vez.
				farthest = maxf(farthest, walkers[0].spot.z)
				went_back = maxf(went_back, farthest - walkers[0].spot.z)
				if walkers[0].velocity.z < -0.3:
					worst_side = minf(worst_side, walkers[0].velocity.normalized().dot(Vector3(sin(walkers[0].yaw), 0.0, cos(walkers[0].yaw))))
			least = minf(least, went_back)
		_check("no aperto ao seu lado, a %.0f quadros: quem não tem a vez volta (%.2f m) e abre espaço (%.2f m)" % [fps, least, nearest_two],
				least > 0.6 and nearest_two >= CLOSEST)
		_check("e volta de frente para onde vai, e não de costas (%.2f)" % worst_side, worst_side > 0.0)

	# Um robô da equipe vem reto para cima dele, por três pontos da rua, e não desvia: ele sai.
	var nearest := INF
	var walked_on := true
	for side: float in [-1.0, -0.3, 0.4, 1.0]:
		var steps := FriendSteps.new()
		var walker := FriendSteps.Walker.new()
		steps.put(walker, Transform3D(Basis.IDENTITY, Vector3(0, 0, -8)))
		steps.go(walker, _straight(Vector3(0, 0, -8), Vector3(0, 0, 8), 2.0), Transform3D(Basis.IDENTITY, Vector3(0, 0, 8)))
		var robot := FriendSteps.Someone.new()
		robot.is_firm = true
		robot.spot = Vector3(side, 0, 9)
		steps.around = [walker, robot]
		for i: int in 60 * 40:
			robot.velocity = Vector3(0, 0, -1.1)
			robot.spot += robot.velocity / 60.0
			steps.advance([walker] as Array[FriendSteps.Walker], 1.0 / 60.0)
			nearest = minf(nearest, _flat(walker.spot, robot.spot))
		walked_on = walked_on and walker.act == FriendSteps.Act.STILL
	_check("o robô vem reto para cima dele: ele sai da frente e chega (%.2f m)" % nearest, nearest >= CLOSEST and walked_on)

	# E quem espera em pé no meio da rua (hold) também sai da frente dele.
	var rules := FriendSteps.new()
	var waiting := FriendSteps.Walker.new()
	rules.put(waiting, Transform3D(Basis.IDENTITY, Vector3(0, 0, -8)))
	rules.go(waiting, _straight(Vector3(0, 0, -8), Vector3(0, 0, 8), 2.0), Transform3D(Basis.IDENTITY, Vector3(0, 0, 8)))
	for i: int in 60 * 6:
		rules.advance([waiting] as Array[FriendSteps.Walker], 1.0 / 60.0)
	waiting.is_paused = true
	var marcher := FriendSteps.Someone.new()
	marcher.is_firm = true
	marcher.spot = Vector3(waiting.spot.x, 0, 9)
	rules.around = [waiting, marcher]
	nearest = INF
	for i: int in 60 * 20:
		marcher.velocity = Vector3(0, 0, -1.1)
		marcher.spot += marcher.velocity / 60.0
		rules.advance([waiting] as Array[FriendSteps.Walker], 1.0 / 60.0)
		nearest = minf(nearest, _flat(waiting.spot, marcher.spot))
	_check("quem espera em pé também abre caminho (%.2f m)" % nearest, nearest >= CLOSEST and waiting.act == FriendSteps.Act.WALKING)

	# Alguém surge a 0,7 m, bem na frente de quem anda: ele o vê já, e não na próxima olhada.
	nearest = INF
	for wait: int in 12:
		var steps := FriendSteps.new()
		var walker := FriendSteps.Walker.new()
		steps.put(walker, Transform3D(Basis.IDENTITY, Vector3(0, 0, -8)))
		steps.go(walker, _straight(Vector3(0, 0, -8), Vector3(0, 0, 8), 1.3), Transform3D(Basis.IDENTITY, Vector3(0, 0, 8)))
		steps.around = [walker]
		for i: int in 60 * 3 + wait:
			steps.advance([walker] as Array[FriendSteps.Walker], 1.0 / 60.0)
		var newcomer := FriendSteps.Someone.new()
		newcomer.spot = walker.spot + walker.velocity.normalized() * 0.7
		steps.around.append(newcomer)
		steps.look_again()
		for i: int in 60:
			steps.advance([walker] as Array[FriendSteps.Walker], 1.0 / 60.0)
			nearest = minf(nearest, _flat(walker.spot, newcomer.spot))
	_check("alguém surge na frente dele: ele para (%.2f m)" % nearest, nearest >= CLOSEST)

	# O quadro comprido é dividido: aos 5 s, quem anda sozinho está no mesmo ponto a 4 e a 120 quadros.
	var reached: Array[float] = []
	for fps: float in [4.0, 120.0]:
		var steps := FriendSteps.new()
		var walker := FriendSteps.Walker.new()
		steps.put(walker, Transform3D(Basis(Vector3.UP, 1.5), Vector3(0, 0, -6)))
		steps.go(walker, _straight(Vector3(0, 0, -6), Vector3(0, 0, 6), 1.3), Transform3D(Basis.IDENTITY, Vector3(0, 0, 6)))
		for i: int in int(fps * 5.0):
			steps.advance([walker] as Array[FriendSteps.Walker], 1.0 / fps)
		reached.append(walker.spot.z + 6.0)
	_check("em 5 s, a 4 e a 120 quadros, anda o mesmo tanto (%.2f e %.2f m)" % reached, absf(reached[0] - reached[1]) < 0.05)


## Uma rua reta, com esta folga de cada lado do meio, que fecha nas pontas (como a do FriendPlace).
static func _straight(from: Vector3, to: Vector3, room: float) -> FriendPlace.Route:
	var points := PackedVector3Array()
	var rooms := PackedFloat32Array()
	var length := from.distance_to(to)
	var count := ceili(length / 0.3)
	for i: int in count + 1:
		var walked := length * i / count
		points.append(from.lerp(to, i / float(count)))
		rooms.append(minf(room, FriendPlace.BODY + minf(walked, length - walked)))
	return FriendPlace.Route.new(points, rooms)
