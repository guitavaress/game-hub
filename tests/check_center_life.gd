extends SceneTree
## Teste da VIDA DO CENTRO (Fase 28.11): os 12 amigos, os 2 robozinhos (folhas e milho), o cachorro
## e o bando de pombos juntos na praça de pedra, com você parado na volta.
##   pontos     os lugares das tarefas, do milho (>= 2 m), dos pombos (céu livre até 9 m) e do cachorro;
##   milho      o robozinho varre folhas (com o monte) e o outro joga milho, chamando o bando;
##   desvio     FriendCrowd._look_around enxerga o grupo do cachorro (Dog.GROUP) e os amigos desviam dele;
##   4a, 4b     dez minutos simulados a 4 FPS (duas sementes) com todos juntos e você parado na volta;
##   60         dez minutos simulados a 60 FPS com todos juntos e você parado na volta;
##   144a, 144b dez minutos ao todo a 144 FPS (duas sementes de cinco minutos cada);
##   sozinhos   com 0 amigos a vida continua (robozinhos, cachorro e pombos), na Alta, na Leve e à noite;
##   custo      ms por quadro perto vs longe (na vila e longe do centro, nada roda nem gasta conta).
##
## O relógio é do teste. Uma parte só: ... -s res://tests/check_center_life.gd -- 60

const Probe := preload("res://tests/friend_places_probe.gd")
const MINUTES: float = 10.0
const FRIENDS_COUNT: int = 12
const STUCK_LIMIT: float = 20.0
## Distâncias mínimas horizontais entre os meios dos corpos no mesmo piso (m).
const BODY_CLOSEST: float = 0.58
const DOG_CLOSEST: float = 0.48
const PIGEON_CLOSEST: float = 0.48

var failures: int = 0
var fake: GDScript
var chores_script: GDScript
var city: Node3D
var center: Node3D
var village: Node3D
var crowd: Node3D
var caretakers: Node3D
var dog: Node3D
var pigeons: Node3D
var player: Node3D
var plan: CenterPlan
var place: FriendPlace
var _friends: Array[Node] = []
var _is_done: bool = false


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	fake = load("res://tests/fake_library.gd")
	chores_script = load("res://worlds/city/center/center_chores.gd")
	var only := OS.get_cmdline_user_args()
	if only.is_empty():
		only = _parts()
	await _build_city(35)
	for part: String in only:
		print("\n######## %s" % part)
		var began := Time.get_ticks_msec()
		_is_done = false
		match part:
			"pontos":
				_check_points()
			"milho":
				await _check_chores_and_corn()
			"desvio":
				await _check_friends_dodge_dog()
			"4a":
				await _simulate_life(4.0, MINUTES, 41)
			"4b":
				await _simulate_life(4.0, MINUTES, 42)
			"60":
				await _simulate_life(60.0, MINUTES, 60)
			"144a":
				await _simulate_life(144.0, MINUTES / 2.0, 144)
			"144b":
				await _simulate_life(144.0, MINUTES / 2.0, 145)
			"sozinhos":
				await _check_zero_friends_and_modes()
			"custo":
				await _check_cost_near_vs_far()
			_:
				_check("a parte \"%s\" existe" % part, false)
		_check("a parte \"%s\" foi até o fim (%.1f s)" % [part, (Time.get_ticks_msec() - began) / 1000.0], _is_done)
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


func _parts() -> PackedStringArray:
	return ["pontos", "milho", "desvio", "4a", "4b", "60", "sozinhos", "custo"]


func _check(what: String, passed: bool) -> void:
	print("  [%s] %s" % ["ok" if passed else "FALHOU", what])
	if not passed:
		failures += 1


func _build_city(game_count: int) -> void:
	if city != null:
		_friends.clear()
		city.free()
		await process_frame
	fake.install(root, game_count, true, true)
	city = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	for i: int in 4:
		await physics_frame
	player = get_first_node_in_group("player")
	crowd = get_first_node_in_group("friend_crowd")
	village = get_first_node_in_group("village")
	center = city.get_node("Center")
	plan = center.get_plan()
	place = city.get_friend_places()[0]
	pigeons = center.get_pigeons()
	dog = center.get_dog()
	caretakers = center.get_caretakers()
	_pause_realtime()
	# Na vila, desliga os robozinhos e a equipe para medirmos e simularmos o centro sem ruído.
	if village != null:
		village.get_node("Caretakers").set_process(false)
		village.get_node("LightCrew").set_process(false)


func _pause_realtime() -> void:
	if player.is_physics_processing():
		player.set_physics_process(false)
	if crowd.is_processing():
		crowd.set_process(false)
	if pigeons != null and pigeons.is_processing():
		pigeons.set_process(false)
	if dog != null and dog.is_processing():
		dog.set_process(false)
	if caretakers != null and caretakers.is_processing():
		caretakers.set_process(false)


func _advance_center(delta: float) -> void:
	crowd.advance(delta)
	caretakers.advance(delta)
	dog.advance(delta)
	pigeons.advance(delta)
	_pause_realtime()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Consulta física ignorando corpos de personagens (Player e FriendNpc), para achar só construção sólida.
func _static_solid_at(spot: Vector3, radius: float, low_y: float = 0.3, height: float = 1.4) -> String:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	query.transform.origin = Vector3(spot.x, spot.y + low_y + height / 2.0, spot.z)
	var hits := root.world_3d.direct_space_state.intersect_shape(query, 8)
	for hit: Dictionary in hits:
		var collider: Object = hit["collider"]
		if collider is StaticBody3D:
			return "%s/%s" % [(collider as Node).get_parent().name, (collider as Node).name]
	return ""


# --- 1. Os pontos, o milho e o céu livre ------------------------------------------------

func _check_points() -> void:
	_check("o Center cria e expõe Fountain, Pigeons, Dog e Caretakers (pronto para a 28.12)",
			center.get_fountain() != null and pigeons != null and dog != null and caretakers != null
			and center.get_node_or_null("Pigeons") == pigeons and center.get_node_or_null("Fountain") == center.get_fountain()
			and pigeons.has_signal("took_off") and pigeons.has_signal("cooed"))
	if pigeons == null or dog == null or caretakers == null:
		return

	# A vila continua com os robozinhos dela (SNOW e LAMP).
	_check("a vila continua com os dois robozinhos dela",
			village != null and village.get_node_or_null("Caretakers") != null
			and village.get_node("Caretakers")._keepers.size() == 2)

	var chores: Array = caretakers._chores
	var leaves_count := 0
	var corn_count := 0
	var min_corn_throw := INF
	var bad_chores: Array[String] = []
	for i: int in chores.size():
		var chore: RefCounted = chores[i]
		var spot: Vector3 = chore.spot.origin
		if chore.kind == 2:  # Kind.LEAVES
			leaves_count += 1
			var pile_spot: Vector3 = chore.spot * Vector3(0.0, 0.0, caretakers.PILE_FROM)
			var pile_hit := _static_solid_at(pile_spot, 0.35)
			if pile_hit != "":
				bad_chores.append("monte da tarefa %d bate em %s" % [i, pile_hit])
		elif chore.kind == 3:  # Kind.CORN
			corn_count += 1
			var throw_dist := _flat(spot, chore.target)
			min_corn_throw = minf(min_corn_throw, throw_dist)
			if throw_dist < 2.0:
				bad_chores.append("milho %d cai a %.2f m (< 2,0 m)" % [i, throw_dist])
			var corn_hit := _static_solid_at(chore.target, 0.95)
			if corn_hit != "":
				bad_chores.append("roda do milho %d bate em %s" % [i, corn_hit])
		var hit := _static_solid_at(spot, 0.35)
		if hit != "" or not caretakers._place.is_open(spot):
			bad_chores.append("tarefa %d em %v: %s" % [i, spot, hit])
		for stop: FriendPlace.Stop in place.stops:
			for seat: Transform3D in stop.spots:
				if _flat(seat.origin, spot) < 1.4:
					bad_chores.append("tarefa %d perto demais de parada" % i)
		for k: int in range(i + 1, chores.size()):
			if chores[k].kind == chore.kind:
				var walk_err := Probe.bad_walk(root.world_3d, caretakers._place, spot, chores[k].spot.origin, "tarefas %d->%d" % [i, k])
				# Probe.solid_at vê o Player se ele estiver no meio; tiramos o jogador da praça antes.
				if not walk_err.is_empty():
					bad_chores.append_array(walk_err)
	_check("tarefas do centro: %d de varrer folhas e %d de jogar milho" % [leaves_count, corn_count],
			leaves_count >= 5 and corn_count >= 4 and caretakers._keepers.size() == 2)
	_check("o milho cai sempre a pelo menos 2,0 m do robozinho (menor: %.2f m)" % min_corn_throw,
			min_corn_throw >= 2.0 and min_corn_throw < 4.0)
	player.global_position = Vector3(0.0, 0.0, 120.0)
	bad_chores.clear()
	for i: int in chores.size():
		var chore: RefCounted = chores[i]
		var spot: Vector3 = chore.spot.origin
		if _static_solid_at(spot, 0.35) != "" or not caretakers._place.is_open(spot):
			bad_chores.append("tarefa %d sem chão livre" % i)
		for k: int in range(i + 1, chores.size()):
			if chores[k].kind == chore.kind:
				bad_chores.append_array(Probe.bad_walk(root.world_3d, caretakers._place, spot, chores[k].spot.origin, "tarefas %d->%d" % [i, k]))
	_check("todas as tarefas têm chão livre e rota de ida e volta entre si (%d erros)" % bad_chores.size(),
			bad_chores.is_empty())

	# Pontos de pouso e céu livre dos pombos (recomendação da 28.5: centro médio <= 1,0 m de (0, 0) e anel 5..7,5 m livre).
	var pts: PackedVector3Array = pigeons._points
	var middle: Vector3 = pigeons._middle
	var middle_dist := Vector2(middle.x, middle.z).length()
	_check("pontos de pouso dos pombos (%d) com centro médio a %.2f m de (0, 0) (<= 1,0 m)" % [pts.size(), middle_dist],
			pts.size() >= 3 and middle_dist <= 1.0)
	var bad_patches: Array[String] = []
	for i: int in pts.size():
		for step: int in 16:
			var sample := pts[i] + Vector3.BACK.rotated(Vector3.UP, TAU * step / 16.0) * 2.2
			if not pigeons._is_free.call(sample) or _static_solid_at(sample, 0.22) != "":
				bad_patches.append("pouso %d passo %d" % [i, step])
	_check("cada ponto de pouso tem 2,2 m de piso livre na física (%d erros)" % bad_patches.size(), bad_patches.is_empty())

	var sky_hits: Array[String] = []
	# Confere na física e contra as copas reais das árvores da praça (4,1 a 7,9 m de altura, raio 5,0 a 7,5 m).
	var orb_sphere := SphereShape3D.new()
	orb_sphere.radius = 0.45
	var orb_query := PhysicsShapeQueryParameters3D.new()
	orb_query.shape = orb_sphere
	orb_query.collision_mask = 1
	var tree_node: Node3D = center.get_node("Plaza/Trees")
	var crown_unit: float = tree_node.crown_radius()
	var model_h: float = tree_node.model_height()
	for angle_step: int in 36:
		var angle := TAU * angle_step / 36.0
		for radius: float in [5.0, 6.25, 7.5]:
			for height: float in [4.2, 5.8, 7.6]:
				var air := Vector3(middle.x + sin(angle) * radius, height, middle.z - cos(angle) * radius)
				orb_query.transform.origin = air
				for hit: Dictionary in root.world_3d.direct_space_state.intersect_shape(orb_query, 4):
					if hit["collider"] is StaticBody3D:
						sky_hits.append("física em %v" % air.snappedf(0.1))
				for tree: CenterPlan.Piece in plan.trees:
					var real_crown: float = (tree.height - float(center.PLANTER_SOIL)) / model_h * crown_unit
					if height <= tree.height + 0.3 and _flat(air, tree.place.origin) < real_crown + 0.2:
						sky_hits.append("copa em %v (dist %.2f < %.2f)" % [air.snappedf(0.1), _flat(air, tree.place.origin), real_crown])
	_check("céu livre na volta inteira do bando (raio 5..7,5 m, altura 4,2..7,6 m: %d colisões)" % sky_hits.size(),
			sky_hits.is_empty())
	_check("quatro beirais noturnos livres e virados para a praça (%d)" % pigeons._ledges.size(),
			pigeons._ledges.size() == 4 and pigeons._ledges.all(func(l: Transform3D) -> bool:
				return l.origin.y >= 3.0 and l.basis.z.dot(-Vector3(l.origin.x, 0.0, l.origin.z).normalized()) > 0.7))

	# Pontos do cachorro (sniffs e rests) livres na física e com curva de saída em todos os giros de chegada.
	var bad_dog: Array[String] = []
	for spot: Transform3D in dog._rests + dog._sniffs:
		if not dog._is_free.call(spot.origin) or _static_solid_at(spot.origin, 0.34) != "":
			bad_dog.append("%v" % spot.origin.snappedf(0.1))
	var dead_ends := 0
	for pair: Array in [[dog._sniffs, dog.SNIFF_TURNS], [dog._rests, dog.REST_TURNS]]:
		var spots: Array = pair[0]
		var turns: Array = pair[1]
		for spot: Transform3D in spots:
			for turn: float in turns:
				dog._steps.put(dog._walker, Transform3D(spot.basis * Basis(Vector3.UP, turn), spot.origin))
				var exits_ok := 0
				for goal: Transform3D in dog._rests + dog._sniffs:
					if _flat(goal.origin, spot.origin) > 1.5 \
							and dog._plan(goal, dog.SNIFF_TURNS if goal in dog._sniffs else dog.REST_TURNS) != null:
						exits_ok += 1
				if exits_ok < 8:
					dead_ends += 1
	dog._settle()
	dog.set_process(false)
	_check("pontos do cachorro (%d cheirar, %d deitar) todos em chão livre e sem beco (%d erros, %d becos)" % [
			dog._sniffs.size(), dog._rests.size(), bad_dog.size(), dead_ends],
			dog._sniffs.size() >= 8 and dog._rests.size() >= 4 and bad_dog.is_empty() and dead_ends == 0)
	_is_done = true


# --- 2. Folhas e milho chamando os pombos ----------------------------------------------

func _check_chores_and_corn() -> void:
	root.get_node("FriendsService")._set_friends([] as Array[SteamFriend])
	crowd.ask_again()
	city._day_night.hour_offset = 0.0
	city._day_night.hour_offset = 13.0 - city._day_night.current_hour()
	city._day_night.update_now()
	center.set_night(0.0)
	player.global_position = Vector3(0.0, 0.0, 14.5)
	caretakers.rng.seed = 2811
	pigeons.rng.seed = 2811
	dog.rng.seed = 2811
	pigeons._look_in = 0.0
	dog._look_in = 0.0
	caretakers._look_in = 0.0

	var fed_spots: Array[Vector3] = []
	var on_fed := func(at: Vector3) -> void: fed_spots.append(at)
	caretakers.fed.connect(on_fed)

	var leaf_pile_seen := false
	var corn_mesh_seen := false
	var max_eating := 0
	var closest_to_feeder := INF
	var time := 0.0
	while time < 28.0:
		time += 1.0 / 60.0
		_advance_center(1.0 / 60.0)
		if caretakers._pile.visible and caretakers._pile.scale.y > 0.04:
			leaf_pile_seen = true
		if caretakers._corn != null and caretakers._corn.visible:
			corn_mesh_seen = true
		if not fed_spots.is_empty():
			var corn_at := fed_spots[-1]
			var near_corn := 0
			var feeder: RefCounted = caretakers._keepers.filter(func(k: RefCounted) -> bool: return k.kind == 3).front()
			for bird: RefCounted in pigeons._birds:
				if bird.act == pigeons.Act.GROUND:
					if _flat(bird.spot, corn_at) < 1.35:
						near_corn += 1
					if feeder != null and feeder.robot.visible:
						closest_to_feeder = minf(closest_to_feeder, _flat(bird.spot, feeder.robot.global_position))
			max_eating = maxi(max_eating, near_corn)
	caretakers.fed.disconnect(on_fed)
	_check("o robozinho varredor junta um monte de folhas secas no chão",
			leaf_pile_seen and caretakers._pile.mesh.get_surface_count() == 2)
	_check("o robozinho do saquinho joga milho no chão (%d punhados) e desenha os grãos" % fed_spots.size(),
			fed_spots.size() >= 3 and corn_mesh_seen)
	_check("os pombos vêm comer o milho (%d em volta) sem encostar no robozinho (%.2f m)" % [max_eating, closest_to_feeder],
			max_eating >= 8 and closest_to_feeder >= PIGEON_CLOSEST)
	_is_done = true


# --- 3. Prova dos dois lados: os amigos desviam do cachorro (Dog.GROUP) ----------------

func _bring_center_friends(count: int) -> void:
	var list: Array[SteamFriend] = []
	var recents := root.get_node("FriendRecents")
	for i: int in count:
		var friend := SteamFriend.new()
		friend.steam_id = "765611900000%05d" % (500 + i)
		friend.name = "Amigo %d" % i
		friend.status = SteamFriend.Status.ONLINE
		list.append(friend)
		recents._recent.erase(friend.steam_id)  # sem RPG recente -> o direito dele é o centro
	player.global_position = Vector3(0.0, 0.0, 80.0)
	crowd.rng.seed = 28
	crowd._chat_in = crowd.FIRST_CHAT.x
	root.get_node("FriendsService")._set_friends(list)
	var limit := Time.get_ticks_msec() + 45000
	while Time.get_ticks_msec() < limit:
		var npcs := crowd.find_children("*", "FriendNpc", true, false)
		if npcs.size() == count and npcs.all(func(npc: Node) -> bool: return npc.get_alpha() == 1.0):
			break
		crowd._turns_in = 0.0
		crowd.advance(0.1)
		await process_frame
	_friends.assign(crowd.find_children("*", "FriendNpc", true, false))
	for npc: Node in _friends:
		npc.set_process(false)
		npc._collision.disabled = true
	_pause_realtime()


func _check_friends_dodge_dog() -> void:
	await _bring_center_friends(1)
	player.global_position = Vector3(0.0, 0.0, 15.0)
	dog._look_in = 0.0
	dog.advance(0.05)
	dog.set_process(false)
	_check("o cachorro visível está no grupo Dog.GROUP", dog.visible and dog.is_in_group(&"dog"))

	# Escolhe um amigo que esteja andando na volta com bastante caminho pela frente.
	crowd.rng.seed = 77
	var mover: RefCounted = null
	for step: int in 400:
		crowd.advance(0.1)
		for person: RefCounted in crowd._people.values():
			if person.is_going() and person.walker.act == FriendSteps.Act.WALKING \
					and person.walker._walked > 2.0 and person.walker.left() > 10.0:
				mover = person
				break
		if mover != null:
			break
	_check("há um amigo caminhando na volta para testar o desvio", mover != null)
	if mover == null:
		return

	# Planta o cachorro PARADO bem na frente da mão em que o amigo vem.
	var obstacle_at: Transform3D = mover.walker._route.at(mover.walker._walked + 3.5, mover.walker._right)
	dog.visible = true
	if not dog.is_in_group(&"dog"):
		dog.add_to_group(&"dog")
	dog._dash = Vector3.ZERO
	dog._walker.velocity = Vector3.ZERO
	dog.global_transform = obstacle_at
	# Só o FriendCrowd avança (o cachorro fica congelado no ponto): se o FriendCrowd não enxergar Dog.GROUP,
	# o amigo passa reto por cima de obstacle_at (< 0,25 m).
	var nearest := INF
	for frame: int in 60 * 8:
		crowd.advance(1.0 / 60.0)
		nearest = minf(nearest, _flat(mover.npc.global_position, dog.global_position))
	var passed := _flat(mover.npc.global_position, dog.global_position) > 1.4
	_check("FriendCrowd._look_around registra o cachorro e o amigo desvia dele (mais perto: %.2f m, passou: %s)" % [
			nearest, passed], crowd._dogs.has(dog) and nearest >= FriendSteps.TOUCH - 0.02 and nearest < 1.8 and passed)
	dog._settle()
	dog.set_process(false)
	_is_done = true


# --- 4. Os 10 minutos do "Pronto quando" a 4, 60 e 144 FPS -----------------------------

func _simulate_life(fps: float, minutes: float, seed_number: int) -> void:
	if _friends.size() != FRIENDS_COUNT:
		await _bring_center_friends(FRIENDS_COUNT)
	city._day_night.hour_offset = 0.0
	city._day_night.hour_offset = 13.0 - city._day_night.current_hour()
	city._day_night.update_now()
	center.set_night(0.0)

	crowd.rng.seed = seed_number
	caretakers.rng.seed = seed_number + 100
	dog.rng.seed = seed_number + 200
	pigeons.rng.seed = seed_number + 300

	# Você parado bem no meio da volta da praça, num ponto livre no início da rodada.
	var along := place.reach.x + fposmod(seed_number * 4.7, place.reach.y - place.reach.x)
	var player_spot := place.path.sample_baked(along)
	player_spot.y = place.ground
	for step: int in 40:
		var candidate := place.path.sample_baked(fposmod(along + step * 0.8, place.reach.y))
		candidate.y = place.ground
		var clear := _friends.all(func(npc: Node3D) -> bool: return _flat(npc.global_position, candidate) > 1.1)
		if clear:
			player_spot = candidate
			break
	player.global_position = player_spot

	# Acorda os três sistemas do centro já com os 12 amigos e você na praça, e posiciona o cachorro limpo para esta semente.
	pigeons._look_in = 0.0
	dog._look_in = 0.0
	caretakers._look_in = 0.0
	_advance_center(0.05)
	dog._meet_people(0.0)
	dog._settle()
	dog.set_process(false)

	var delta := 1.0 / fps
	var share := minutes / MINUTES
	var time := 0.0
	var next_physics := 0.0
	var frames := 0
	var cost_us := 0

	var min_human := INF
	var min_human_who := ""
	var min_dog := INF
	var min_dog_who := ""
	var min_pigeon := INF
	var min_pigeon_who := ""
	var max_player_drift := 0.0

	var friend_anchors: Dictionary = {}
	var keeper_anchors: Dictionary = {}
	var dog_anchor: Vector3 = dog.global_position
	var dog_wait := 0.0
	var max_friend_stuck := 0.0
	var max_keeper_stuck := 0.0
	var max_dog_stuck := 0.0

	var friend_walked := 0.0
	var friend_prev: Dictionary = {}
	var dog_walked := 0.0
	var dog_prev := dog.global_position
	var keeper_worked := [0.0, 0.0]
	var pigeon_flights: Dictionary = {}
	var max_flight := 0.0
	var pigeon_pecks := 0
	var corn_counter := [0]
	var on_fed := func(_at: Vector3) -> void: corn_counter[0] += 1
	caretakers.fed.connect(on_fed)

	var bad_walls: Array[String] = []
	var bad_pigeons: Array[String] = []

	while time < minutes * 60.0:
		time += delta
		frames += 1
		var t0 := Time.get_ticks_usec()
		crowd.advance(delta)
		caretakers.advance(delta)
		dog.advance(delta)
		pigeons.advance(delta)
		cost_us += Time.get_ticks_usec() - t0
		_pause_realtime()

		max_player_drift = maxf(max_player_drift, player.global_position.distance_to(player_spot))

		# Coleta todos os corpos humanos/robôs visíveis no centro (sem alocar tuplas por quadro).
		var human_pos := PackedVector3Array([player.global_position])
		var human_names := PackedStringArray(["você"])
		for id: String in crowd._people:
			var person: RefCounted = crowd._people[id]
			if person.is_moving or person.is_leaving or person.npc.get_alpha() <= 0.0:
				friend_anchors.erase(id)
				friend_prev.erase(id)
				continue
			var pos: Vector3 = person.npc.global_position
			human_pos.append(pos)
			human_names.append(person.npc.friend.name)
			if friend_prev.has(id):
				friend_walked += _flat(pos, friend_prev[id])
			friend_prev[id] = pos
			if person.is_going() and not person.walker.is_paused:
				if not friend_anchors.has(id) or _flat(friend_anchors[id][0], pos) > 1.0:
					friend_anchors[id] = [pos, time]
				else:
					max_friend_stuck = maxf(max_friend_stuck, time - float(friend_anchors[id][1]))
			else:
				friend_anchors.erase(id)

		for idx: int in caretakers._keepers.size():
			var keeper: RefCounted = caretakers._keepers[idx]
			if not keeper.is_here or not keeper.robot.visible or keeper.robot.buried >= 0.5:
				keeper_anchors.erase(idx)
				continue
			var kpos: Vector3 = keeper.robot.global_position
			human_pos.append(kpos)
			human_names.append("robô_%d" % idx)
			if keeper.is_working():
				keeper_worked[idx] += delta
				keeper_anchors.erase(idx)
			elif not keeper.walker.is_paused:
				if not keeper_anchors.has(idx) or _flat(keeper_anchors[idx][0], kpos) > 1.0:
					keeper_anchors[idx] = [kpos, time]
				else:
					max_keeper_stuck = maxf(max_keeper_stuck, time - float(keeper_anchors[idx][1]))

		# Distâncias entre humanos/robôs/você.
		var human_count := human_pos.size()
		for i: int in human_count:
			var pi := human_pos[i]
			for j: int in range(i + 1, human_count):
				var pj := human_pos[j]
				var gap := Vector2(pi.x - pj.x, pi.z - pj.z).length()
				if gap < min_human:
					min_human = gap
					min_human_who = "%s x %s aos %.1f s" % [human_names[i], human_names[j], time]

		# Cachorro contra todos e progresso dele.
		if dog.visible:
			var dpos := dog.global_position
			dog_walked += _flat(dpos, dog_prev)
			dog_prev = dpos
			var dog_busy: bool = dog.doing in [dog.Doing.SNIFF, dog.Doing.REST, dog.Doing.RISE] or dog._greeting > 0.0
			if dog_busy or _flat(dpos, dog_anchor) > 1.0:
				dog_anchor = dpos
				dog_wait = 0.0
			else:
				dog_wait += delta
				max_dog_stuck = maxf(max_dog_stuck, dog_wait)
			for i: int in human_count:
				var pi := human_pos[i]
				var gap := Vector2(dpos.x - pi.x, dpos.z - pi.z).length()
				if gap < min_dog:
					min_dog = gap
					min_dog_who = "cachorro x %s aos %.1f s" % [human_names[i], time]
			human_pos.append(dpos)
			human_names.append("cachorro")

		# Pombos no chão e no ar contra todos (amigos, robôs, você e cachorro).
		var all_count := human_pos.size()
		for b_idx: int in pigeons._birds.size():
			var bird: RefCounted = pigeons._birds[b_idx]
			if bird.act == pigeons.Act.GONE:
				pigeon_flights.erase(b_idx)
				continue
			if bird.act == pigeons.Act.AIR:
				if not pigeon_flights.has(b_idx):
					pigeon_flights[b_idx] = time
				else:
					max_flight = maxf(max_flight, time - float(pigeon_flights[b_idx]))
			else:
				pigeon_flights.erase(b_idx)
			if bird.act == pigeons.Act.GROUND:
				if bird.doing == pigeons.Doing.PECK:
					pigeon_pecks += 1
				var bpos: Vector3 = bird.spot
				if not pigeons._is_free.call(bpos):
					if bad_pigeons.size() < 4:
						bad_pigeons.append("pombo %d fora do piso livre em %v aos %.1f s" % [b_idx, bpos.snappedf(0.1), time])
				for i: int in all_count:
					var pi := human_pos[i]
					var gap := Vector2(bpos.x - pi.x, bpos.z - pi.z).length()
					if gap < min_pigeon:
						min_pigeon = gap
						min_pigeon_who = "pombo %d x %s aos %.1f s" % [b_idx, human_names[i], time]

		# Checagem física contra bancos, fonte, canteiros e paredes a cada 0,5 s simulado.
		if time >= next_physics:
			next_physics = time + 0.5
			for id: String in crowd._people:
				var person: RefCounted = crowd._people[id]
				if person.is_going() and not person.is_moving and person.walker._back == 0.0:
					var hit := _static_solid_at(person.walker.spot, 0.28)
					if hit != "" and bad_walls.size() < 4:
						bad_walls.append("amigo em %s aos %.0f s" % [hit, time])
			for keeper: RefCounted in caretakers._keepers:
				if keeper.is_here and keeper.robot.visible and keeper.robot.buried < 0.2:
					var hit := _static_solid_at(keeper.robot.global_position, 0.26)
					if hit != "" and bad_walls.size() < 4:
						bad_walls.append("robô em %s aos %.0f s" % [hit, time])
			if dog.visible:
				var hit := _static_solid_at(dog.global_position, 0.25)
				if hit != "" and bad_walls.size() < 4:
					bad_walls.append("cachorro em %s aos %.0f s" % [hit, time])
			for b_idx: int in pigeons._birds.size():
				var bird: RefCounted = pigeons._birds[b_idx]
				if bird.act == pigeons.Act.GROUND:
					var hit := _static_solid_at(bird.spot, 0.16)
					if hit != "" and bad_pigeons.size() < 4:
						bad_pigeons.append("pombo %d em %s aos %.0f s" % [b_idx, hit, time])

	caretakers.fed.disconnect(on_fed)
	var corn_tosses: int = corn_counter[0]
	var ms_per_frame := cost_us / 1000.0 / maxi(frames, 1)
	print("   %.0f FPS (semente %d, %.0f min): amigos=%.0f m | cão=%.0f m | robôs=%.0f/%.0f s (%d milhos) | %.3f ms/quadro" % [
			fps, seed_number, minutes, friend_walked, dog_walked, keeper_worked[0], keeper_worked[1], corn_tosses, ms_per_frame])
	print("   menores distâncias: gente/robôs=%.2f m (%s) | cão=%.2f m (%s) | pombos=%.2f m (%s)" % [
			min_human, min_human_who, min_dog, min_dog_who, min_pigeon, min_pigeon_who])
	print("   maiores esperas: amigo=%.1f s | robô=%.1f s | cão=%.1f s | maior voo=%.1f s" % [
			max_friend_stuck, max_keeper_stuck, max_dog_stuck, max_flight])

	_check("ninguém atravessa ninguém: gente/robôs >= %.2f m (%.2f m) e cachorro >= %.2f m (%.2f m)" % [
			BODY_CLOSEST, min_human, DOG_CLOSEST, min_dog],
			min_human >= BODY_CLOSEST and min_dog >= DOG_CLOSEST)
	_check("ninguém fica preso por mais de 20 s (amigo %.1f s, robô %.1f s, cachorro %.1f s)" % [
			max_friend_stuck, max_keeper_stuck, max_dog_stuck],
			max_friend_stuck <= STUCK_LIMIT and max_keeper_stuck <= STUCK_LIMIT and max_dog_stuck <= STUCK_LIMIT)
	_check("pombos nunca pousam nem ficam em cima de alguém (%.2f m) ou de banco/fonte %s" % [
			min_pigeon, bad_pigeons],
			min_pigeon >= PIGEON_CLOSEST and bad_pigeons.is_empty() and max_flight < 60.0)
	_check("ninguém entra em banco, fonte, canteiro ou parede %s" % [bad_walls], bad_walls.is_empty())
	_check("você nunca é empurrado (desvio: %.4f m)" % max_player_drift, max_player_drift < 0.001)
	_check("todos trabalharam e passearam de verdade",
			friend_walked > 900.0 * share and dog_walked > 80.0 * share
			and keeper_worked[0] > 120.0 * share and keeper_worked[1] > 120.0 * share
			and corn_tosses >= int(20 * share) and pigeon_pecks > 0)
	_is_done = true


# --- 5. Com 0 amigos, qualidade Leve/Alta e noite --------------------------------------

func _check_zero_friends_and_modes() -> void:
	var config := root.get_node("AppConfig")
	var saved_quality: String = config.get_quality()

	for npc: Node in _friends:
		npc.set_process(true)
	root.get_node("FriendsService")._set_friends([] as Array[SteamFriend])
	crowd.ask_again()
	# Aumenta de 40 para 200 (20s) para garantir que o fade_out complete
	# (vanish usa INF mas o _process do NPC precisa rodar frames reais)
	for i: int in 200:
		crowd.advance(0.1)
		await process_frame
	_friends.clear()
	player.global_position = Vector3(0.0, 0.0, 12.0)
	pigeons._look_in = 0.0
	dog._look_in = 0.0
	caretakers._look_in = 0.0
	for i: int in 120:
		_advance_center(1.0 / 30.0)

	var visible_robots: int = caretakers._keepers.filter(func(k: RefCounted) -> bool: return k.robot.visible).size()
	var day_birds: int = pigeons._birds.filter(func(b: RefCounted) -> bool: return b.act != pigeons.Act.GONE).size()
	_check("com 0 amigos, a vida continua no centro: 2 robozinhos (%d), cachorro (%s) e 12 pombos (%d)" % [
			visible_robots, dog.visible, day_birds],
			crowd._people.is_empty() and visible_robots == 2 and dog.visible and day_birds == 12)

	# Qualidade Leve: 6 pombos de dia, cachorro e robozinhos presentes sem sombra.
	config.set_quality("leve")
	await process_frame
	_advance_center(0.1)
	var low_birds: int = pigeons._birds.filter(func(b: RefCounted) -> bool: return b.act != pigeons.Act.GONE).size()
	_check("na qualidade Leve: 6 pombos (%d), cachorro e 2 robozinhos sem sombra" % low_birds,
			low_birds == 6 and dog.visible and caretakers._keepers.all(func(k: RefCounted) -> bool: return k.robot.visible))

	config.set_quality("alta")
	await process_frame
	_advance_center(0.1)

	# À noite: os pombos vão dormir nos 4 beirais da praça.
	center.set_night(1.0)
	for i: int in 30 * 35:
		_advance_center(1.0 / 30.0)
	var perched: int = pigeons._birds.filter(func(b: RefCounted) -> bool: return b.act == pigeons.Act.LEDGE).size()
	var gone: int = pigeons._birds.filter(func(b: RefCounted) -> bool: return b.act == pigeons.Act.GONE).size()
	_check("de noite no centro: 4 pombos dormindo nos beirais (%d) e 8 recolhidos (%d)" % [perched, gone],
			perched == 4 and gone == 8)

	center.set_night(0.0)
	config.set_quality(saved_quality)
	await process_frame
	pigeons._settle()
	_pause_realtime()
	_is_done = true


# --- 6. Custo ms/quadro perto vs longe (vila e longe do centro) ------------------------

func _check_cost_near_vs_far() -> void:
	await _bring_center_friends(FRIENDS_COUNT)
	player.global_position = Vector3(0.0, 0.0, 10.0)
	var cam: Camera3D = player.get_node_or_null("Head/Camera3D")
	if cam != null:
		cam.make_current()
	pigeons._look_in = 0.0
	dog._look_in = 0.0
	caretakers._look_in = 0.0
	_advance_center(0.1)

	# Mede 600 quadros a 60 FPS de perto (os 4 sistemas juntos).
	var near_crowd_us := 0
	var near_keepers_us := 0
	var near_dog_us := 0
	var near_pigeons_us := 0
	const SAMPLE_FRAMES: int = 600
	for i: int in SAMPLE_FRAMES:
		var t0 := Time.get_ticks_usec()
		crowd.advance(1.0 / 60.0)
		var t1 := Time.get_ticks_usec()
		caretakers.advance(1.0 / 60.0)
		var t2 := Time.get_ticks_usec()
		dog.advance(1.0 / 60.0)
		var t3 := Time.get_ticks_usec()
		pigeons.advance(1.0 / 60.0)
		var t4 := Time.get_ticks_usec()
		near_crowd_us += t1 - t0
		near_keepers_us += t2 - t1
		near_dog_us += t3 - t2
		near_pigeons_us += t4 - t3
	_pause_realtime()
	var near_life_ms := (near_keepers_us + near_dog_us + near_pigeons_us) / 1000.0 / SAMPLE_FRAMES
	var near_total_ms := (near_crowd_us + near_keepers_us + near_dog_us + near_pigeons_us) / 1000.0 / SAMPLE_FRAMES
	print("   CUSTO PERTO (600 quadros, 60 FPS): amigos=%.3f ms | robôs=%.3f ms | cão=%.3f ms | pombos=%.3f ms | vida_28.11=%.3f ms | total=%.3f ms" % [
			near_crowd_us / 1000.0 / SAMPLE_FRAMES,
			near_keepers_us / 1000.0 / SAMPLE_FRAMES,
			near_dog_us / 1000.0 / SAMPLE_FRAMES,
			near_pigeons_us / 1000.0 / SAMPLE_FRAMES,
			near_life_ms, near_total_ms])
	_check("custo perto da vida do centro é leve (%.3f ms/quadro para robôs+cão+pombos)" % near_life_ms,
			near_life_ms < 1.5)

	# Longe do centro (na vila, a 120 m da fonte, e longe no campo, a 150 m): acorda perto primeiro, depois afasta e deixa adormecerem.
	for spot_info: Array in [["na vila (z = -120 m)", Vector3(0.0, 0.1, -120.0)], ["longe no campo (z = 150 m)", Vector3(0.0, 0.1, 150.0)]]:
		player.global_position = Vector3(0.0, 0.1, 10.0)
		pigeons._look_in = 0.0
		dog._look_in = 0.0
		caretakers._look_in = 0.0
		pigeons.advance(0.1)
		dog.advance(0.1)
		caretakers.advance(0.1)

		player.global_position = spot_info[1]
		pigeons._look_in = 0.0
		dog._look_in = 0.0
		caretakers._look_in = 0.0
		for i: int in 4:
			pigeons.advance(0.3)
			dog.advance(0.3)
			caretakers.advance(0.3)
		var all_asleep: bool = (not pigeons.is_processing() and not pigeons._lot.visible
				and not dog.is_processing() and not dog.visible and not dog.is_in_group(&"dog")
				and not caretakers.is_processing()
				and caretakers._keepers.all(func(k: RefCounted) -> bool: return not k.robot.visible))
		# Com _process desligado nos três, o custo por quadro de pombos + cachorro + robozinhos do centro é zero.
		var far_us := 0
		for i: int in SAMPLE_FRAMES:
			var t0 := Time.get_ticks_usec()
			if caretakers.is_processing():
				caretakers.advance(1.0 / 60.0)
			if dog.is_processing():
				dog.advance(1.0 / 60.0)
			if pigeons.is_processing():
				pigeons.advance(1.0 / 60.0)
			far_us += Time.get_ticks_usec() - t0
		var far_ms := far_us / 1000.0 / SAMPLE_FRAMES
		print("   CUSTO LONGE %s: processando=[pombos:%s, cão:%s, robôs:%s] | vida_28.11=%.4f ms/quadro" % [
				spot_info[0], pigeons.is_processing(), dog.is_processing(), caretakers.is_processing(), far_ms])
		_check("longe %s: pombos, cachorro e robozinhos somem e param o _process (%.4f ms/quadro)" % [
				spot_info[0], far_ms], all_asleep and far_ms < 0.005)
	_pause_realtime()
	_is_done = true
