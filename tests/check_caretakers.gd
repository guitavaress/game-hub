extends SceneTree
## Teste dos ROBOZINHOS SOLTOS (Fase 27.11): um varre a neve da vila, e o outro limpa os lampiões.
##   tarefas    as que a vila publica: no chão livre, com caminho entre elas, em cidade de todo tamanho;
##   4, 60, 144a, 144b  dez minutos simulados a esta taxa de quadros, com amigos andando, a equipe da luz com
##              downloads, e você no caminho: ninguém se cruza, e ninguém fica preso;
##   portas     a equipe da luz não encosta em quem está parado na porta em que trabalha, nem em você
##              e no amigo com quem conversa ali;
##   espera     quem espera atrás de alguém parado não se encosta nele aos pouquinhos, a 60, 144 e 240;
##   festa      a luz que acende faz os dois comemorarem, e só a de perto;
##   voce       chegar perto, andar para cima dele, cercar;
##   parado     por quem está parado no caminho, ele passa pelo lado;
##   cercado    ninguém fica preso para sempre;
##   sozinhos   sem chave e sem amigos estão lá; longe, nada roda; a Leve. (Sem vila eles não
##              existem: são filhos dela, e o check_village confere a cidade sem ela.)
##
## Como no check_friend_walk, só vale o que se veria (onde cada corpo está). O relógio é do teste.
## Uma parte só: ... -s res://tests/check_caretakers.gd -- 60

const Probe := preload("res://tests/friend_places_probe.gd")
const MINUTES: float = 10.0
## Dois corpos no mesmo chão: os amigos e você não chegam mais perto que isto (m); a equipe da luz,
## que não desvia e às vezes recua de lado, um pouco mais.
const CLOSEST: float = 0.6
const CREW_CLOSEST: float = 0.5
const STUCK: float = 20.0

var failures: int = 0
var fake: GDScript
var watch: Node
var city: Node
var village: Node3D
var keepers: Node3D
var crew: Node3D
var crowd: Node3D
var player: Node3D
var place: FriendPlace
## Você no meio da conta: [m andados na rua, sentido].
var _you: Array = [20.0, 1.0]
var _friends: Array[Node] = []
var _road: FriendPlace.Route
## Um sorteio para cada vez, sempre os mesmos na mesma ordem.
var _rounds: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	fake = load("res://tests/fake_library.gd")
	watch = root.get_node("InstallWatch")
	var only := OS.get_cmdline_user_args()
	if only.is_empty():
		only = _parts()
	await _build_city(60)
	for part: String in only:
		print("\n######## %s" % part)
		var began := Time.get_ticks_msec()
		var done: bool = false
		match part:
			"4", "60":
				done = await _stroll(float(part))
			"144a", "144b":  # os dez minutos em duas metades, cada uma com o seu sorteio
				done = await _stroll(144.0, MINUTES / 2.0, 144 if part == "144a" else 145)
			"portas":
				done = await _check_doors()
			"tarefas":
				done = await _check_chores()
			"espera":
				done = _check_waiting()
			"parado":
				done = await _check_in_the_way()
			"cercado":
				done = _check_surrounded()
			"festa":
				done = await _check_party()
			"voce":
				done = await _check_you()
			"sozinhos":
				done = await _check_alone()
		_check("a parte \"%s\" foi até o fim (%d s)" % [part, (Time.get_ticks_msec() - began) / 1000], done)
	print("\nRESULTADO: ", "TUDO OK" if failures == 0 else "%d FALHA(S)" % failures)
	quit()


## O que roda sem escolha. (O 60, o 144 e as portas ficam nos check_caretakers_*, em outras pistas.)
func _parts() -> PackedStringArray:
	return ["tarefas", "4", "espera", "cercado", "parado", "festa", "voce", "sozinhos"]


func _check(what: String, passed: bool) -> void:
	print("  [%s] %s" % ["ok" if passed else "FALHOU", what])
	if not passed:
		failures += 1


func _build_city(games: int) -> void:
	if city != null:
		_friends = []
		_road = null
		city.free()
		await process_frame
	fake.install(root, games, true, true)
	city = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await physics_frame
	await physics_frame
	player = get_first_node_in_group("player")
	crowd = get_first_node_in_group("friend_crowd")
	village = get_first_node_in_group("village")
	player.set_physics_process(false)
	crowd.set_process(false)
	if village == null:
		return
	keepers = village.get_node("Caretakers")
	crew = village.get_node("LightCrew")
	place = village.get_friend_place()
	keepers.set_process(false)
	crew.set_process(false)


func _advance(delta: float) -> void:
	crew.advance(delta)
	crowd.advance(delta)
	keepers.advance(delta)
	keepers.set_process(false)  # o relógio é do teste


func _here() -> Array:
	return keepers._keepers.filter(func(keeper: RefCounted) -> bool: return keeper.robot.visible)


func _on_road(walked: float, right: float) -> Vector3:
	if _road == null:
		_road = place.route(place.path.sample_baked(20.0) * Vector3(1, 0, 1), place.path.sample_baked(place.reach.y - 20.0) * Vector3(1, 0, 1))
	return _road.at(clampf(walked, 0.0, _road.length), right).origin


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- As tarefas -----------------------------------------------------------------------------

func _check_chores() -> bool:
	for games: int in [8, 200, 60]:
		await _build_city(games)
		print("== %d jogos ==" % games)
		var chores: Array = keepers._chores
		var counts := [0, 0]
		var wrong: Array[String] = []
		var world := root.world_3d
		for i: int in chores.size():
			var spot: Vector3 = chores[i].spot.origin
			counts[chores[i].kind] += 1
			var hit: String = Probe.solid_at(world, spot, 0.3)
			if hit != "" or not place.is_open(spot):
				wrong.append("tarefa %d em %s: %s" % [i, spot, hit])
			for stop: FriendPlace.Stop in place.stops:
				for person: Transform3D in stop.spots:
					if _flat(person.origin, spot) < 1.4:
						wrong.append("tarefa %d em cima de uma parada" % i)
			for way: PackedVector3Array in village._crew_paths:
				for point: Vector3 in way:
					if _flat(point, spot) < 0.75:
						wrong.append("tarefa %d no caminho da equipe" % i)
			for house: Node3D in village._houses:
				var door: Vector3 = house.transform * (house.portal_position() + Vector3(0.0, 0.0, 1.5))
				if _flat(door, spot) < 1.8:
					wrong.append("tarefa %d na frente de uma porta" % i)
			if chores[i].kind == 1:
				# O vidro que ele limpa é o de um lampião de verdade.
				var glass: Vector3 = chores[i].target
				if not village._lights.any(func(light: Node3D) -> bool: return light.global_position.distance_to(glass) < 0.35):
					wrong.append("o lampião da tarefa %d não está em %s" % [i, glass])
			for k: int in range(i + 1, chores.size()):
				if chores[k].kind == chores[i].kind and _flat(chores[k].spot.origin, spot) < 60.0:
					wrong.append_array(Probe.bad_walk(world, place, spot, chores[k].spot.origin, "tarefas %d e %d" % [i, k]))
		_check("neve para varrer (%d) e lampiões para limpar (%d) na rua toda" % counts, counts[0] >= 6 and counts[1] >= 5)
		_check("todas em chão livre, fora das portas, das paradas e do caminho da equipe, com rota entre elas (%d erros)" % wrong.size(), wrong.is_empty())
		for problem: String in wrong.slice(0, 5):
			print("      ", problem)
		# De qualquer ponto da rua há uma de cada ao alcance, também na Leve.
		var alone := 0
		var plan: RefCounted = village.get_plan()
		for along: int in range(int(plan.gate.offset), int(plan.castle.offset), 5):
			for kind: int in 2:
				var at := place.path.sample_baked(along)
				if not chores.any(func(chore: RefCounted) -> bool: return chore.kind == kind and _flat(chore.spot.origin, at) < 35.0):
					alone += 1
		_check("de qualquer ponto da rua se vê uma de cada (%d buracos)" % alone, alone == 0)
		var center_keepers: Node3D = city.get_node("Center").get_caretakers()
		var center_chores: Array = center_keepers._chores
		var center_counts := [0, 0]
		for chore: RefCounted in center_chores:
			if chore.kind == 2:
				center_counts[0] += 1
			elif chore.kind == 3:
				center_counts[1] += 1
		_check("no centro, o outro par cuida das folhas (%d) e do milho (%d)" % center_counts,
				center_keepers._keepers.size() == 2 and center_counts[0] >= 5 and center_counts[1] >= 4)
	return true


# --- Dez minutos --------------------------------------------------------------------------------

func _bring_friends(count: int) -> void:
	var friends: Array[SteamFriend] = []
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
		root.get_node("FriendRecents")._recent[friend.steam_id] = [game] as Array[RecentGame]
	root.get_node("FriendsService")._set_friends(friends)
	var npcs: Array = crowd.find_children("*", "FriendNpc", true, false)
	var limit := Time.get_ticks_msec() + 30000
	while not npcs.all(func(npc: Node) -> bool: return npc.get_alpha() == 1.0) and Time.get_ticks_msec() < limit:
		crowd.advance(0.3)
		await process_frame
	for npc: Node in npcs:
		npc.set_process(false)
		npc._collision.disabled = true  # a conferência procura parede, e não gente
	_friends = npcs


func _stroll(fps: float, minutes: float = MINUTES, seed_number: int = int(fps)) -> bool:
	if root.get_node("FriendsService").get_online_friends().is_empty():
		await _bring_friends(16)
	keepers.rng.seed = seed_number
	crowd.rng.seed = seed_number
	var share := minutes / MINUTES
	var delta := 1.0 / fps
	var road_length := place.reach.y - 45.0
	var houses: Array = village._houses.filter(func(house: Node3D) -> bool: return house.game != null)
	var id := 0
	var tight := {"amigo": INF, "você": INF, "equipe": INF, "o outro": INF}
	var where := {}
	var wall := ""
	var jump := ""
	var stuck := 0.0
	var anchors := {}
	var before := {}
	var chores_done := {}
	var worked := [0.0, 0.0]
	var crew_time := 0.0
	var time := 0.0
	var seen := 0.0
	var next_wall := 0.0
	var download := -1
	var sunk := 0
	var cost := 0
	var frames := 0
	while time < minutes * 60.0:
		time += delta
		frames += 1
		if int(time / 100.0) != download:
			download = int(time / 100.0)
			# Um download novo na casa mais perto de um deles: a equipe vem trabalhar ali.
			var near: Vector3 = keepers._keepers[download % 2].robot.global_position
			houses.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _flat(a.global_position, near) < _flat(b.global_position, near))
			id = houses[0].game.app_id
		fake.set_state(root, id, watch.State.DOWNLOADING if fmod(time, 100.0) < 60.0 else watch.State.READY, false)
		_walk_you(delta, road_length, fmod(time, 60.0) < 40.0)
		crew.advance(delta)
		crowd.advance(delta)
		var from := Time.get_ticks_usec()
		keepers.advance(delta)
		cost += Time.get_ticks_usec() - from
		for robot: Node3D in crew._robots:
			if robot.visible and robot.buried < 1.0:
				crew_time += delta / 3.0
		var bodies := _others()
		for i: int in keepers._keepers.size():
			var keeper: RefCounted = keepers._keepers[i]
			if not keeper.robot.visible or keeper.robot.buried >= 1.0:
				before.erase(i)
				anchors.erase(i)
				continue
			seen += delta / 2.0
			var spot: Vector3 = keeper.robot.global_position
			for body: Array in bodies:
				if body[1] == keeper.robot:
					continue
				var gap: float = _flat(body[2], spot)
				if gap < tight[body[0]] and absf(body[2].y - spot.y) < 1.5:
					tight[body[0]] = gap
					where[body[0]] = "%s aos %.0f s" % [["o que varre", "o que limpa"][i], time]
			if keeper.is_leaving:
				sunk += 1 if keeper.robot.buried < delta / keeper.robot.RISE_SECONDS * 1.5 else 0
			if keeper.is_working():
				anchors.erase(i)
				worked[i] += delta
				chores_done["%d em %s" % [i, spot.round()]] = true
				if spot.distance_to(keeper.chore.spot.origin) > 0.02:
					jump = "trabalha fora do lugar aos %.0f s" % time
			elif not anchors.has(i) or _flat(anchors[i][0], spot) > 1.0:
				anchors[i] = [spot, time]
			else:
				stuck = maxf(stuck, time - float(anchors[i][1]))
			if before.has(i) and _flat(before[i], spot) > 2.6 * minf(delta, 1.0) + 0.01:
				jump = "%.2f m num quadro aos %.0f s" % [_flat(before[i], spot), time]
			before[i] = spot
			if time >= next_wall:
				var hit: String = Probe.solid_at(root.world_3d, spot, 0.28)
				if hit != "":
					wall = "%s em %s, aos %.0f s" % [hit, spot, time]
		if time >= next_wall:
			next_wall = time + 0.5
	# O último quadro já passa dos dez minutos e abre mais um download: sem isto, ele ficava para a
	# parte seguinte, e a equipe ia trabalhar lá em vez de ir embora.
	fake.set_state(root, id, watch.State.NONE, false)
	print("   varreu %.0f s e limpou %.0f s | %d tarefas | %d vezes na neve | %.3f ms por quadro" % [worked[0], worked[1], chores_done.size(), sunk, cost / 1000.0 / frames])
	_check("os dois estiveram à vista o tempo todo (%.0f s)" % seen, seen > minutes * 60.0 * 0.95)
	_check("trabalharam quase metade do tempo, em várias tarefas", worked[0] > 200.0 * share and worked[1] > 200.0 * share and chores_done.size() >= 12 * share)
	_check("a equipe da luz esteve na rua (%.0f s)" % crew_time, crew_time > 120.0 * share)
	for who: String in tight:
		_check("o mais perto de %s: %.2f m (%s)" % [who, tight[who], where.get(who, "")], tight[who] >= (CREW_CLOSEST if who == "equipe" else CLOSEST) and tight[who] < 5.0)
	_check("não entram em nada %s" % wall, wall.is_empty())
	_check("não pulam %s" % jump, jump.is_empty())
	_check("ninguém fica preso (o que mais esperou: %.1f s; %d vezes na neve)" % [stuck, sunk], stuck <= STUCK and sunk <= ceili(2 * share))
	return true


## Você vai e volta pela rua; de tempos em tempos, para. Encostou em alguém: espera.
func _walk_you(delta: float, length: float, walks: bool) -> void:
	if walks:
		var next: float = _you[0] + _you[1] * 2.5 * delta
		if next < 5.0 or next > length - 5.0:
			_you[1] = -_you[1]
			next = _you[0]
		var spot := _on_road(next, _you[1])
		if _others().all(func(body: Array) -> bool: return body[0] == "você" or _flat(body[2], spot) >= minf(0.76, _flat(body[2], player.global_position))):
			_you[0] = next
			player.global_position = spot


## Todos os corpos: [que tipo, o nó, onde].
func _others() -> Array[Array]:
	var bodies: Array[Array] = [["você", player, player.global_position]]
	for npc: Node3D in _friends:
		if npc.get_alpha() > 0.0:
			bodies.append(["amigo", npc, npc.global_position])
	for robot: Node3D in crew._robots:
		if robot.visible and robot.buried < 1.0:
			bodies.append(["equipe", robot, robot.global_position])
	for keeper: RefCounted in keepers._keepers:
		if keeper.robot.visible and keeper.robot.buried < 1.0:
			bodies.append(["o outro", keeper.robot, keeper.robot.global_position])
	return bodies


# --- A porta que baixa ---------------------------------------------------------------------------

## Quatro e seis amigos parados em cada porta da vila, e a equipe chega, trabalha, comemora e vai
## embora.
func _check_doors() -> bool:
	await _bring_friends(6)
	for count: int in [4, 6]:
		await _check_doors_with(count)
	await _check_talk_at_doors()
	return true


func _check_doors_with(count: int) -> void:
	var tight := [INF, INF, INF, INF, INF, INF]
	var close: Array[String] = []
	var undone: Array[String] = []
	var walls: Array[String] = []
	var number := 0
	for house: Node3D in village._houses:
		if house.game == null:
			continue
		number += 1
		var id: int = house.game.app_id
		var at := place.path.get_closest_offset(house.global_position * Vector3(1, 0, 1))
		player.global_position = place.path.sample_baked(at + 16.0) * Vector3(1, 0, 1)
		await physics_frame
		for i: int in 6:
			# Um sim, um não está no meio de um passeio, sem ter para onde sair: é igual.
			_friends[i].pose(house.portal.friend_spot_at(i) if i < count else Transform3D(Basis.IDENTITY, Vector3(3000.0 + i * 5.0, 0.0, 0.0)),
					Vector3.ZERO, 0.0, 0.0, i % 2 == 1)
		var nearest := INF
		var worked := false
		for state: Array in [[watch.State.NONE, 1.0], [watch.State.DOWNLOADING, 45.0], [watch.State.READY, 60.0]]:
			fake.set_state(root, id, state[0], false)
			var time := 0.0
			var enough := INF
			while time < float(state[1]) and time < enough:
				time += 1.0 / 30.0
				crew.advance(1.0 / 30.0)
				if state[0] == watch.State.DOWNLOADING and crew._robots.size() == 3 and enough == INF \
						and crew._robots[0].climbed > 0.3 and crew._robots.all(func(robot: Node3D) -> bool: return robot.is_settled()):
					worked = true
					enough = time + 8.0
				if state[0] == watch.State.READY and time > 1.0 and crew.get_mode() == crew.Mode.AWAY:
					enough = time
				for robot: Node3D in crew._robots:
					if not robot.visible or robot.buried >= 1.0 or robot.climbed > 0.0:
						continue
					var hit: String = Probe.solid_at(root.world_3d, robot.global_position, 0.2) if fmod(time, 0.3) < 1.0 / 30.0 else ""
					if hit != "":
						walls.append("casa %d: %s" % [number, hit])
					for i: int in count:
						var gap := _flat(robot.global_position, _friends[i].global_position)
						tight[i] = minf(tight[i], gap)
						nearest = minf(nearest, gap)
			if state[0] == watch.State.READY and crew.get_mode() != crew.Mode.AWAY:
				undone.append("casa %d: não foi embora" % number)
		if not worked:
			undone.append("casa %d: não chegou a trabalhar" % number)
		if nearest < CLOSEST:
			close.append("casa %d: %.2f m" % [number, nearest])
	print("   %d amigos; o mais perto de cada um: " % count, tight.slice(0, count).map(func(gap: float) -> String: return "%.2f" % gap))
	_check("em %d portas com %d amigos, a equipe não encosta em ninguém %s" % [number, count, close], number >= 15 and close.is_empty())
	_check("  nem entra em parede, ao dar a volta %s" % [walls.slice(0, 5)], walls.is_empty())
	_check("  e trabalha, comemora e vai embora do mesmo jeito %s" % [undone], undone.is_empty())


## Você conversa com um amigo parado na porta. A 1,2 m dele, entre os dois não cabe um robô, e a
## equipe dá a volta nos dois; a 2 m, cabe. Na saída ela corre, porque outra casa espera por ela.
func _check_talk_at_doors() -> void:
	var houses: Array = village._houses.filter(func(house: Node3D) -> bool: return house.game != null)
	var close: Array[String] = []
	var stayed: Array[String] = []
	var number := 0
	var tight := INF
	for friend: Node3D in _friends:
		friend.pose(Transform3D(Basis.IDENTITY, Vector3(3000.0, 0.0, 0.0)))
	for i: int in houses.size():
		var id: int = houses[i].game.app_id
		var next: int = houses[(i + 1) % houses.size()].game.app_id
		await physics_frame
		var side: float = [0.0, 0.8, -0.8][i % 3]  # de frente para ele, ou um pouco de lado
		var spot: Vector3 = houses[i].portal.friend_spot_at(i % 4).origin
		var you: Vector3 = spot + houses[i].portal.global_basis.z.normalized().rotated(Vector3.UP, side) * (1.2 if i % 2 == 0 else 2.0)
		if Probe.solid_at(root.world_3d, you, 0.3) != "":
			continue
		number += 1
		_friends[0].pose(Transform3D(Basis.IDENTITY, spot))
		player.global_position = you
		crew._vanish()
		var nearest := INF
		var left := false
		for state: Array in [[watch.State.DOWNLOADING, 25.0], [watch.State.READY, 40.0]]:
			fake.set_state(root, id, state[0], false)
			if state[0] == watch.State.READY:
				fake.set_state(root, next, watch.State.DOWNLOADING, false)
			for frame: int in int(state[1] * 30.0):
				crew.advance(1.0 / 30.0)
				left = state[0] == watch.State.READY and frame > 30 and crew.get_portal() != houses[i].portal
				if left:
					break
				for robot: Node3D in crew._robots:
					if robot.visible and robot.buried < 1.0 and robot.climbed <= 0.0:
						nearest = minf(nearest, minf(_flat(robot.global_position, spot), _flat(robot.global_position, you)))
		fake.set_state(root, id, watch.State.NONE, false)
		fake.set_state(root, next, watch.State.NONE, false)
		tight = minf(tight, nearest)
		if nearest < CLOSEST:
			close.append("casa %d: %.2f m" % [i + 1, nearest])
		if not left:
			stayed.append("casa %d" % (i + 1))
	crew._vanish()
	_check("você conversa na porta, %d vezes: a equipe não encosta nos dois, nem correndo (%.2f m) %s" % [number, tight, close], number >= 20 and close.is_empty())
	_check("  e vai embora do mesmo jeito %s" % [stayed], stayed.is_empty())


# --- Quem espera ---------------------------------------------------------------------------------

## Só a conta do passo, num corredor em que não se passa por quem está parado. (A folga era por
## passo: com muitos quadros por segundo, ele chegava a 0,43 m em 40 s.)
func _check_waiting() -> bool:
	for fps: float in [60.0, 144.0, 240.0]:
		var steps := FriendSteps.new()
		var points := PackedVector3Array()
		var rooms := PackedFloat32Array()
		for i: int in 60:
			points.append(Vector3(0.0, 0.0, i * 0.2))
			rooms.append(FriendPlace.BODY)
		var walker := FriendSteps.Walker.new()
		var other := FriendSteps.Someone.new()
		other.spot = Vector3(0.0, 0.0, 3.0)
		steps.put(walker, Transform3D.IDENTITY)
		steps.go(walker, FriendPlace.Route.new(points, rooms), Transform3D(Basis.IDENTITY, points[-1]))
		steps.around = [walker, other]
		for i: int in int(fps) * 40:
			steps.advance([walker] as Array[FriendSteps.Walker], 1.0 / fps)
		var gap := _flat(walker.spot, other.spot)
		_check("a %.0f FPS, 40 s depois, ele espera a %.2f m" % [fps, gap], gap >= CLOSEST and gap < 1.0)
	return true


# --- A luz que acende ----------------------------------------------------------------------------

## Você no caminho, a "distance" metros da tarefa do meio, com os dois já à vista e ninguém mais.
func _alone_with_them() -> void:
	root.get_node("FriendsService")._set_friends([] as Array[SteamFriend])
	for house: Node3D in village._houses:
		if house.game != null:
			fake.set_state(root, house.game.app_id, watch.State.READY, false)
	player.global_position = _on_road(80.0, 0.0)
	_rounds += 1
	keepers.rng.seed = _rounds
	_run_for(12.0)


func _run_for(seconds: float, delta: float = 1.0 / 60.0) -> void:
	for i: int in roundi(seconds / delta):
		_advance(delta)


func _check_party() -> bool:
	_alone_with_them()
	_check("os dois estão lá", _here().size() == 2)
	var middle: Vector3 = (keepers._keepers[0].robot.global_position + keepers._keepers[1].robot.global_position) / 2.0
	keepers.cheer(middle + Vector3(0.0, 0.0, 200.0))
	_check("uma luz longe não os chama", keepers._keepers.all(func(k: RefCounted) -> bool: return k.cheering == INF))
	# A luz de verdade: o aviso de uma casa da vila, e não o cheer() à mão.
	var house: Node3D = village._houses[0]
	for other: Node3D in village._houses:
		if _flat(other.global_position, middle) < _flat(house.global_position, middle):
			house = other
	for keeper: RefCounted in keepers._keepers:
		if _flat(keeper.walker.spot, house.global_position) > 20.0:  # longe dela: vem para perto, de vez
			var spot := _on_road(clampf(_near_house(house), 5.0, 400.0), 1.0 if keeper.kind == 0 else -1.0)
			keepers._steps.put(keeper.walker, Transform3D(Basis.IDENTITY, spot))
			keeper.robot.rise_at(spot, 0.0)
			_run_for(0.6)
	house.light_came_on.emit()
	var hops := [0, 0]
	var lifted := [0.0, 0.0]
	var faces := [false, false]
	var walked := 0.0
	var spots: Array = keepers._keepers.map(func(k: RefCounted) -> Vector3: return k.walker.spot)
	for i: int in 60 * 5:
		_advance(1.0 / 60.0)
		for k: int in 2:
			var robot: Node3D = keepers._keepers[k].robot
			lifted[k] = maxf(lifted[k], robot.body.global_position.y - robot.global_position.y)
			if robot.is_playing():
				hops[k] += 1
			var to: Vector3 = house.global_position - robot.global_position
			if robot.global_basis.z.dot(Vector3(to.x, 0.0, to.z).normalized()) > 0.9:
				faces[k] = true
			walked = maxf(walked, _flat(spots[k], keepers._keepers[k].walker.spot))
	_check("a luz da casa acendeu: os dois pulam (%.2f e %.2f m) e fazem a festa" % lifted, lifted.min() > 0.3 and hops.min() > 120)
	_check("  de frente para ela, sem sair do lugar (%.2f m)" % walked, faces == [true, true] and walked < 0.2)  # a freada de quem vinha andando: 0,11 m
	_run_for(3.0)
	_check("  e voltam ao que faziam", keepers._keepers.all(func(k: RefCounted) -> bool: return k.cheering == INF and not k.walker.is_paused))
	return true


## Quanto se anda na rua (m) até o ponto mais perto desta casa.
func _near_house(house: Node3D) -> float:
	var best := 0.0
	var least := INF
	for walked: int in range(0, int(place.reach.y) - 40, 2):
		var gap := _flat(_on_road(walked, 0.0), house.global_position)
		if gap < least:
			least = gap
			best = walked
	return best


# --- Você -------------------------------------------------------------------------------------------

func _check_you() -> bool:
	_alone_with_them()
	for turn: int in 6:
		var keeper: RefCounted = keepers._keepers[turn % 2]
		var speed: float = [1.4, 3.0, 6.0][turn / 2]
		print("== o que %s, e você a %.1f m/s ==" % [["varre", "limpa"][keeper.kind], speed])
		_run_until(func() -> bool: return keeper.is_working() and keeper.work_left > 8.0, 120.0)
		var robot: Node3D = keeper.robot
		var spot: Vector3 = robot.global_position
		var chore: RefCounted = keeper.chore
		# Longe do lado dele, para não estar no caminho: a 3,5 m, para o meio da rua.
		var road := place.path.sample_baked(place.path.get_closest_offset(spot * Vector3(1, 0, 1)))
		var out := (Vector3(road.x, spot.y, road.z) - spot).normalized()
		player.global_position = spot + out * 9.0
		_run_for(0.5)
		player.global_position = spot + out * 3.5
		var waved := 0
		for i: int in 60 * 6:
			keeper.work_left = maxf(keeper.work_left, 5.0)
			_advance(1.0 / 60.0)
			waved += 1 if robot.is_playing() else 0
		_check("você chega perto: ele acena (%.1f s) e continua a tarefa" % (waved / 60.0),
				waved > 20 and waved < 200 and keeper.chore == chore and keeper.is_working())
		_run_for(3.0)
		_check("  uma vez só", not robot.is_playing())
		# Andando reto para cima dele.
		var nearest := INF
		for i: int in 60 * 6:
			if i < 60 * 4.2 / speed:  # até passar de onde ele estava
				player.global_position += out * -speed / 60.0
			_advance(1.0 / 60.0)
			if robot.buried < 0.5:  # mergulhando, ele já não está ali
				nearest = minf(nearest, _flat(robot.global_position, player.global_position))
		_check("você anda para cima dele: ele sai da frente (%.2f m) e vai a outra tarefa" % nearest, nearest >= CLOSEST and keeper.chore != chore)
	return true


## Cercado no meio do caminho por gente que não sai (seis da equipe, de pé): some na neve e brota
## em outra tarefa. Aberto o cerco antes disso, ele só segue.
func _check_surrounded() -> bool:
	_alone_with_them()
	for opens: bool in [true, false]:
		var keeper: RefCounted = keepers._keepers[0]
		keeper.work_left = 0.0
		_run_until(func() -> bool: return keeper.walker.act == FriendSteps.Act.WALKING and keeper.walker._walked > 1.5 and keeper.walker.left() > 4.0, 60.0)
		var center: Vector3 = keeper.robot.global_position
		var wall: Array[Node] = []
		for i: int in 6:
			var robot := CrewRobot.create(CrewRobot.Role.BOX)
			village.add_child(robot)
			robot.rise_at(center + Vector3.BACK.rotated(Vector3.UP, TAU * i / 6.0) * 0.72, 0.0)
			robot.buried = 0.0
			wall.append(robot)
		_run_for(8.0)
		_check("cercado há 8 s, ele espera ali (%.2f m)" % _flat(keeper.robot.global_position, center), _flat(keeper.robot.global_position, center) < 0.3 and not keeper.is_leaving)
		if opens:
			for robot: Node in wall:
				robot.free()
			_run_for(6.0)
			_check("  abriram: ele segue andando", _flat(keeper.robot.global_position, center) > 1.5)
			continue
		_run_until(func() -> bool: return keeper.is_leaving, 10.0)
		var sank: bool = keeper.is_leaving
		_run_for(3.0)
		_check("  não abriram: some na neve e trabalha em outro lugar (a %.0f m)" % _flat(keeper.robot.global_position, center),
				sank and _flat(keeper.robot.global_position, center) > 1.0 and keeper.is_here and not keeper.is_leaving and keeper.robot.buried == 0.0)
		for robot: Node in wall:
			robot.free()
	return true


## Um amigo e um da equipe, parados no caminho dele: ele passa pelo lado. (Nos dez minutos os amigos
## também desviam, e esconderiam um robozinho que não os visse.)
func _check_in_the_way() -> bool:
	_alone_with_them()
	await _bring_friends(1)
	var robot := CrewRobot.create(CrewRobot.Role.BOX)
	village.add_child(robot)
	robot.buried = 0.0
	for who: Array in [["um amigo", _friends[0]], ["um da equipe", robot]]:
		var keeper: RefCounted = keepers._keepers[0]
		var body: Node3D = who[1]
		(_friends[0] as Node3D).global_position = Vector3(3000.0, 0.0, 0.0)
		robot.global_position = Vector3(3000.0, 0.0, 9.0)
		keeper.work_left = 0.0
		_run_until(func() -> bool: return keeper.walker.act == FriendSteps.Act.WALKING and keeper.walker._walked > 1.0 and keeper.walker.left() > 6.0, 60.0)
		var spot: Vector3 = keeper.walker._route.at(keeper.walker._walked + 3.0).origin
		body.global_position = spot
		if body == _friends[0]:
			_friends[0].pose(Transform3D(Basis.IDENTITY, spot))  # parado: ele podia vir andando
		var nearest := INF
		for i: int in 60 * 9:
			keepers.advance(1.0 / 60.0)  # só ele: o amigo não sai do lugar
			nearest = minf(nearest, _flat(keeper.robot.global_position, body.global_position))
		_check("%s parado no caminho: ele passa pelo lado (%.2f m)" % [who[0], nearest], nearest >= CLOSEST and nearest < 2.0
				and _flat(keeper.robot.global_position, body.global_position) > 1.5)
	robot.free()
	return true


func _run_until(done: Callable, limit: float) -> void:
	var time := 0.0
	while not done.call() and time < limit:
		_advance(1.0 / 60.0)
		time += 1.0 / 60.0


# --- Sozinhos ------------------------------------------------------------------------------------------

func _check_alone() -> bool:
	var config := root.get_node("AppConfig")
	var quality: String = config.get_quality()
	for level: String in ["alta", "leve"]:
		config.set_quality(level)
		await _build_city(60)
		_alone_with_them()
		_check("%s: sem amigos e sem download, os dois estão na rua" % level, _here().size() == 2)
		var reach := 60.0 if level == "alta" else 35.0
		_check("%s: a até %.0f m de você" % [level, reach], _here().all(func(k: RefCounted) -> bool: return _flat(k.robot.global_position, player.global_position) < reach * 1.16))
		_check("%s: a neve que levanta é da qualidade" % level, keepers._puff.emitting == (level == "alta"))
	# Longe: nada por quadro, com o _process de verdade e a árvore andando.
	player.global_position = Vector3(5000.0, 0.0, 5000.0)
	keepers.set_process(true)
	for i: int in 3:
		keepers.advance(0.3)
	_check("longe de você eles somem", _here().is_empty())
	_check("  e nada roda por quadro: só o relógio", not keepers.is_processing() and not keepers._poll.is_stopped())
	_check("  nem o corpo deles", keepers._keepers.all(func(k: RefCounted) -> bool: return not k.robot.is_processing() and not k.robot.is_physics_processing()))
	paused = true
	var left: float = keepers._poll.time_left
	player.global_position = _on_road(80.0, 0.0)
	for i: int in 20:
		await create_timer(0.05).timeout
	_check("com o hub dormindo, nem o relógio anda", is_equal_approx(left, keepers._poll.time_left) and _here().is_empty())
	paused = false
	var limit := Time.get_ticks_msec() + 5000
	while _here().is_empty() and Time.get_ticks_msec() < limit:
		await process_frame
	_check("você volta: o relógio os traz, e o quadro volta a rodar", _here().size() == 2 and keepers.is_processing())
	_check("  brotando longe de você (%.0f m)" % _here().map(func(k: RefCounted) -> float: return _flat(k.robot.global_position, player.global_position)).min(),
			_here().all(func(k: RefCounted) -> bool: return _flat(k.robot.global_position, player.global_position) > 15.0))
	config.set_quality(quality)
	return true
