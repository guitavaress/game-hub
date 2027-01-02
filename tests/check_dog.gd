extends SceneTree
## Teste do CACHORRO (Fase 28.10), na planta de verdade do centro (CenterPlan), sem montar a cidade.
##   modelo      o tamanho, os movimentos, e nada debaixo do chão ao sentar, deitar e levantar;
##   patas       andando em curva, a várias velocidades, a pata de apoio não sai do lugar;
##   caminhos    o que ele planeja não passa por cima de nada nem gira no lugar;
##   trocas      interromper um movimento em qualquer ponto não dá salto;
##   4a, 4b, 60, 144  a vida a esta taxa de quadros, com 12 amigos andando e você andando, correndo e parando:
##               ninguém é atravessado, nada de banco nem fonte, nada de estalo, e ele faz de tudo;
##   cegos       a vida com amigos que não o veem: quem sai da frente é ele;
##   voce        você vai reto para cima dele, andando e correndo, com ele em pé, sentado e deitado;
##   chegar      você chega devagar: ele olha e abana o rabo;
##   longe       longe de você, nenhuma conta;
##   dormir      o hub acorda no meio do passo, e você chega de metrô em cima dele;
##   leve        na Leve ele continua lá, sem sombra.
##
## O relógio é do teste. Uma parte só: ... -s res://tests/check_dog.gd -- patas

const MINUTES: float = 10.0
const FRIENDS: int = 12
const WALK: float = 3.5
const SPRINT: float = 6.5
## O meio dele nunca chega mais perto do meio de uma pessoa (m).
const CLOSEST: float = 0.5
## A pata de apoio não anda mais que isto (m), do pisar ao levantar.
const SLIP: float = 0.02
## Quem quer andar e não sai de um círculo de 1 m (s).
const STUCK: float = 20.0

var failures: int = 0
var dog: Node3D
var you: Node3D
var plan: RefCounted
var place: RefCounted
var sniffs: Array[Transform3D] = []
var rests: Array[Transform3D] = []
var questions: int = 0
var _is_done: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Um amigo de mentira: a conta do passo de verdade, de parada em parada.
class Friend extends RefCounted:
	var walker: RefCounted
	var node: Node3D
	var berth: Array
	var rest: float = 0.0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	_build_place()
	var only := OS.get_cmdline_user_args()
	if only.is_empty():
		only = _parts()
	for part: String in only:
		print("\n######## %s" % part)
		var began := Time.get_ticks_msec()
		_is_done = false  # um erro de script no meio da parte a deixaria assim
		match part:
			"modelo":
				await _check_model()
			"patas":
				await _check_paws()
			"4a", "4b":
				await _live(4.0, MINUTES, 4 if part == "4a" else 5)
			"60":
				await _live(60.0, MINUTES, 60)
			"144":
				await _live(144.0, MINUTES / 2.0, 144)
			"cegos":
				await _live(30.0, MINUTES, 30, true)
			"voce":
				await _check_charge()
			"caminhos":
				await _check_ways()
			"trocas":
				await _check_changes()
			"chegar":
				await _check_greeting()
			"longe":
				await _check_far()
			"dormir":
				await _check_sleep()
			"leve":
				await _check_low()
			_:
				_check("a parte \"%s\" existe" % part, false)
		_check("a parte \"%s\" foi até o fim (%.1f s)" % [part, (Time.get_ticks_msec() - began) / 1000.0], _is_done)
	if dog != null:
		dog.free()
	print("\nRESULTADO: ", "TUDO OK" if failures == 0 else "%d FALHA(S)" % failures)
	quit()


## O que roda sem escolha. (O 60, o 144 e os cegos ficam nos check_dog_*, em outras pistas.)
func _parts() -> PackedStringArray:
	return ["modelo", "patas", "caminhos", "trocas", "4a", "4b", "voce", "chegar", "longe", "dormir", "leve"]


func _check(what: String, passed: bool) -> void:
	print("  [%s] %s" % ["ok" if passed else "FALHOU", what])
	if not passed:
		failures += 1


# --- A praça -------------------------------------------------------------------------------------

## A planta do centro, com o caminho em volta da fonte e as paradas dos amigos.
func _build_place() -> void:
	plan = load("res://worlds/city/center/center_plan.gd").create(load("res://profiles/profiles.gd").world())
	var maker: GDScript = load("res://components/friend_walk/friend_place.gd")
	place = maker.new()
	place.path = Curve3D.new()
	place.path.bake_interval = 0.1
	for i: int in 73:
		place.path.add_point(Vector3.FORWARD.rotated(Vector3.UP, -TAU * i / 72.0) * plan.LOOP_RADIUS)
	place.reach = Vector2(0.0, place.path.get_baked_length())
	place.is_loop = true
	place.half_width = plan.LOOP_HALF
	place.areas.append(Rect2(-16.0, -16.0, 32.0, 32.0))
	for piece: RefCounted in plan.pieces():
		if piece.place.origin.length() > 26.0:
			continue
		place.blocks.append_array(piece.blocks())
		if piece.radius > 0.0:  # o redondo vira três quadrados girados
			for i: int in 3:
				var turned: Transform3D = piece.place * Transform3D(Basis(Vector3.UP, TAU * i / 12.0), Vector3.ZERO)
				place.blocks.append([turned.affine_inverse(), Vector2.ONE * piece.radius * 0.76])
	var kinds: Dictionary = maker.get_script_constant_map()["Kind"]
	var stop_maker: GDScript = maker.get_script_constant_map()["Stop"]
	for bench: RefCounted in plan.benches:
		var spots: Array[Transform3D] = [Transform3D(Basis.IDENTITY, Vector3(-0.42, 0.0, 0.85)), Transform3D(Basis.IDENTITY, Vector3(0.42, 0.0, 0.85))]
		place.stops.append(stop_maker.create(kinds["VIEW"], bench.place, spots))
		for side: float in [-1.0, 1.0]:  # ele cheira a beira do banco, pela frente
			sniffs.append(bench.place * Transform3D(Basis(Vector3.UP, PI), Vector3(side * 0.75, 0.0, 0.85)))
	for tree: RefCounted in plan.trees:  # e o canteiro de cada árvore, pelo lado da fonte
		var to_middle: Vector3 = -tree.place.origin.normalized()
		sniffs.append(Transform3D(Basis(Vector3.UP, atan2(-to_middle.x, -to_middle.z)), tree.place.origin + to_middle * (plan.PLANTER_RADIUS + 0.45)))
	for pair: Transform3D in plan.pair_spots:
		var spots: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-0.55, 0.0, 0.0)), Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(0.55, 0.0, 0.0))]
		place.stops.append(stop_maker.create(kinds["PAIR"], pair, spots))
	for i: int in 5:  # perto da fonte, de costas para a água
		var out := Vector3.FORWARD.rotated(Vector3.UP, -TAU * (i + 0.5) / 5.0)
		rests.append(Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), out * 3.95))
		var beside := out.rotated(Vector3.UP, 0.55)
		var seat: Array[Transform3D] = [Transform3D.IDENTITY]
		place.stops.append(stop_maker.create(kinds["STAND"], Transform3D(Basis(Vector3.UP, atan2(beside.x, beside.z)), beside * 3.75), seat))
	you = Node3D.new()
	you.add_to_group("player")
	root.add_child(you)


## A resposta do lugar: com a folga do corpo dele.
func _is_free(spot: Vector3) -> bool:
	questions += 1
	return _is_open_floor(spot, 0.35)


func _is_open_floor(spot: Vector3, room: float) -> bool:
	return spot.length() < 16.0 - room and plan.piece_at(spot, room) == null


## Um cachorro novo, com você em "at".
func _fresh(seed_number: int, at: Vector3 = Vector3(0.0, 0.0, -15.0)) -> void:
	if dog != null:
		dog.free()
	you.global_position = at
	dog = load("res://components/critters/dog.gd").new()
	dog.setup(place, sniffs, rests, _is_free)
	dog.rng.seed = seed_number
	_rng.seed = seed_number
	# A primeira olhada vem no próximo quadro: sem isto, às vezes um passo de tempo real viria junto.
	dog.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(dog)
	await process_frame
	dog.set_process(false)
	dog.process_mode = Node.PROCESS_MODE_INHERIT


func _advance(seconds: float, fps: float = 60.0) -> void:
	for i: int in roundi(seconds * fps):
		dog.advance(1.0 / fps)
	dog.set_process(false)


static func _gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Os vértices da malha agora, no espaço do cachorro (a pele feita aqui: sem janela não há placa).
func _skin() -> PackedVector3Array:
	var mesh: ArrayMesh = dog.body._mesh.mesh
	var skin: Skin = dog.body._mesh.skin
	var skeleton: Skeleton3D = dog.body._skeleton
	var arrays := mesh.surface_get_arrays(0)
	var spots: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var turns: Array[Transform3D] = []
	for i: int in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		if bone < 0:
			bone = skeleton.find_bone(skin.get_bind_name(i))
		turns.append(skeleton.transform * skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(i))
	var each := bones.size() / spots.size()
	var result := PackedVector3Array()
	result.resize(spots.size())
	for i: int in spots.size():
		var spot := Vector3.ZERO
		for k: int in each:
			if weights[i * each + k] > 0.0:
				spot += turns[bones[i * each + k]] * spots[i] * weights[i * each + k]
		result[i] = spot
	return result


# --- O modelo ---------------------------------------------------------------------------------------

func _check_model() -> void:
	await _fresh(1)
	var body: Node3D = dog.body
	body.put(Transform3D.IDENTITY)
	body.advance(Transform3D.IDENTITY, Vector3.ZERO, 0.01)
	var mesh: Mesh = body._mesh.mesh
	var triangles: int = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3
	_check("uma malha só, com um material, e até 2.000 triângulos (%d)" % triangles, mesh.get_surface_count() == 1 and triangles <= 2000)
	_check("os onze movimentos %s" % [body._library.keys()], body._library.size() == 11)
	var box := AABB(_skin()[0], Vector3.ZERO)
	for spot: Vector3 in _skin():
		box = box.expand(spot)
	_check("tamanho de Shiba: %.2f m de altura com a cabeça, %.2f do focinho ao rabo" % [box.size.y, box.size.z],
			box.size.y > 0.5 and box.size.y < 0.72 and box.size.z > 0.5 and box.size.z < 0.9)
	_check("virado para +Z: a cabeça na frente do quadril", body.get_head().z > 0.1)
	# Cada movimento inteiro: nada afunda, e quem apoia toca o chão.
	for names: Array in [["idle"], ["eat"], ["head_low"], ["sit_down", "sitting", "sit_up"], ["lie_down", "lying", "get_up"]]:
		body.put(Transform3D.IDENTITY)
		var lowest := INF
		var highest_low := -INF
		var top := INF
		for name: String in names:
			body.play(name)
			for i: int in ceili(body._layers[-1].clip.length * 15.0):
				body.advance(Transform3D.IDENTITY, Vector3.ZERO, 1.0 / 15.0)
				var low := INF
				var high := -INF
				for spot: Vector3 in _skin():
					low = minf(low, spot.y)
					high = maxf(high, spot.y)
				lowest = minf(lowest, low)
				highest_low = maxf(highest_low, low)
				top = minf(top, high)
		print("   %s: o ponto mais baixo entre %.3f e %.3f m; a altura chega a %.2f m" % [names, lowest, highest_low, top])
		_check("%s: nada dentro do chão, nem solto no ar" % names[0], lowest > -0.012 and highest_low < 0.012)
		if names[0] == "lie_down":
			_check("  deitado, ele é baixo (%.2f m)" % top, top < 0.42)
	_is_done = true


# --- As patas -----------------------------------------------------------------------------------------

## Quanto a sola de cada pata andou enquanto apoiava, medida nos ossos, no mundo.
class Paws extends RefCounted:
	var down: Array = [null, null, null, null]
	var worst: float = 0.0
	var lowest: float = INF
	var steps: int = 0

	func watch(dog_body: Node3D, at: Transform3D) -> void:
		for i: int in 4:
			var leg: RefCounted = dog_body.legs[i]
			var toe: Vector3 = at * (dog_body._skeleton.transform * dog_body._skeleton.get_bone_global_pose(leg.toe).origin)
			lowest = minf(lowest, toe.y - at.origin.y - leg.toe_at.y)
			if not leg.is_down or String(dog_body.now()) not in ["idle", "eat", "head_low"]:
				down[i] = null
			elif down[i] == null:
				down[i] = toe
				steps += 1
			else:
				worst = maxf(worst, Vector2(toe.x - down[i].x, toe.z - down[i].z).length())


func _check_paws() -> void:
	await _fresh(2)
	var body: Node3D = dog.body
	for fps: float in [30.0, 60.0, 144.0]:  # o Dog nunca lhe dá um passo maior que 1/30 s
		for speed: float in [0.5, 0.95, 1.8, 3.2]:
			for turning: float in [0.0, 1.5]:
				var at := Transform3D.IDENTITY
				body.put(at)
				var paws := Paws.new()
				var shortfall := 0.0
				var folded := INF
				var now := 0.0
				for i: int in roundi(6.0 * fps):
					# Arranca, anda e freia.
					var seconds := i / fps
					now = move_toward(now, speed if seconds < 3.5 else 0.0, 2.0 / fps)
					at.basis = at.basis.rotated(Vector3.UP, turning * minf(now, 1.0) / fps)
					var velocity := at.basis.z * now
					at.origin += velocity / fps
					body.advance(at, velocity, 1.0 / fps)
					paws.watch(body, at)
					shortfall = maxf(shortfall, body.shortfall)
					var bones := _bones()
					for leg: RefCounted in body.legs.slice(2):
						folded = minf(folded, bones[leg.hip].distance_to(bones[leg.hock]))
				var length := at.origin.length()
				var what := "a %d FPS, %.2f m/s%s" % [fps, speed, ", em curva" if turning > 0.0 else ""]
				print("   %s: escorrega %.3f m, a perna fica curta %.3f m, %d pisadas, parou assentado: %s" % [what, paws.worst, shortfall, paws.steps, body.is_settled()])
				_check("%s: a pata de apoio não anda, a perna alcança e nada afunda" % what, paws.worst < SLIP and shortfall < (0.03 if speed < 1.2 else 0.055) and paws.lowest > -0.005)
				if speed < 1.2:
					_check("  andando, a coxa não se dobra para dentro da barriga (%.3f m do quadril ao jarrete)" % folded, folded > 0.15)
				_check("  ele deu passos de verdade (%d) e parou com as quatro no lugar" % paws.steps, paws.steps > 12 and body.is_settled() and length > 0.2)
	_is_done = true


# --- A vida ---------------------------------------------------------------------------------------------

func _live(fps: float, minutes: float, seed_number: int, is_blind: bool = false) -> void:
	await _fresh(seed_number)
	var steps: RefCounted = load("res://components/friend_walk/friend_steps.gd").new()
	var friends := _bring_friends(steps)
	dog._meet_people(0.0)
	dog._settle()
	dog.set_process(false)
	var to_dog: RefCounted = load("res://components/friend_walk/friend_steps.gd").get_script_constant_map()["Someone"].new()
	var to_you: RefCounted = to_dog.get_script().new()
	to_you.girth = 0.16
	var walkers: Array = friends.map(func(friend: Friend) -> RefCounted: return friend.walker)
	var typed: Array[FriendSteps.Walker] = []
	typed.assign(walkers)

	var delta := 1.0 / fps
	var time := 0.0
	var ticks := 0
	var your_goal := you.global_position
	var your_speed := WALK
	var your_rest := 0.0
	var trips := 0
	var your_velocity := Vector3.ZERO
	var closest := INF
	var closest_when := ""
	var your_start := you.global_position
	var close_start := INF
	var on_top := 0.0
	var longest_on_top := 0.0
	var wrong := {}
	var did := {}
	var paws := Paws.new()
	var paw_track := fps >= 30.0
	var last := Transform3D(Basis(Vector3.UP, dog._walker.yaw), dog._walker.spot)
	var last_bones: PackedVector3Array = PackedVector3Array()
	var pop := 0.0
	var calm_pop := 0.0
	var calm_when := ""
	var pop_when := ""
	var anchor := dog.global_position
	var waited := 0.0
	var longest_wait := 0.0
	var pivot := 0.0
	var pivot_from := dog.global_position
	var worst_pivot := 0.0
	var pivot_when := ""
	var wait_when := ""
	var walked := 0.0
	var before_doing := -1
	var cost := 0
	var costs := PackedInt32Array()
	var frames := 0
	while time < minutes * 60.0:
		time += delta
		frames += 1
		while ticks < floori(time * 60.0):
			ticks += 1
			# Você: anda, corre, para na volta, e às vezes vai direto a ele.
			var way := your_goal - you.global_position
			way.y = 0.0
			if way.length() < 0.6 and your_rest <= 0.0:
				trips += 1
				your_speed = SPRINT if trips % 4 == 0 else WALK
				your_goal = dog.global_position if trips % 3 == 0 else _random_floor()
				for i: int in 40:  # como no hub, você não atravessa banco nem fonte
					if _is_way_open(you.global_position, your_goal):
						break
					your_goal = _random_floor()
				your_rest = _rng.randf_range(2.0, 14.0) if _rng.randf() < 0.6 else 0.05
			your_rest -= 1.0 / 60.0
			# A arrancada e a freada do PlayerMotion.
			var wanted := way.normalized() * your_speed if your_rest <= 0.0 else Vector3.ZERO
			if your_velocity == Vector3.ZERO:
				your_start = you.global_position
			your_velocity = your_velocity.move_toward(wanted, your_speed / PlayerMotion.START_SECONDS / 60.0)
			you.global_position += your_velocity / 60.0
			if ticks % 2 == 0:
				to_dog.velocity = dog.get_velocity()
				to_dog.spot = dog.global_position
				to_you.velocity = your_velocity
				to_you.spot = you.global_position
				steps.around.assign([to_you] + walkers + ([] if is_blind else [to_dog]))
				steps.advance(typed, 1.0 / 30.0)
				for friend: Friend in friends:
					_live_friend(friend, friends, steps, 1.0 / 30.0)
		var from := Time.get_ticks_usec()
		dog.advance(delta)
		var spent := Time.get_ticks_usec() - from
		cost += spent
		costs.append(spent)
		if not dog.visible or not dog.global_position.is_finite():
			wrong["sumiu"] = time
			break
		var at := Transform3D(Basis(Vector3.UP, dog._walker.yaw), dog._walker.spot)
		if dog.doing != before_doing:
			before_doing = dog.doing
		if not did.has(String(dog.body.now())):
			did[String(dog.body.now())] = 0.0
		did[String(dog.body.now())] += delta
		for person: Node3D in [you] + friends.map(func(friend: Friend) -> Node3D: return friend.node):
			var gap := _gap(person.global_position, at.origin)
			if person == you:
				# Você arrancou a menos de 2,5 m, em cima dele: não há tempo de sair antes. Vale sair logo.
				on_top = on_top + delta if gap < CLOSEST else 0.0
				longest_on_top = maxf(longest_on_top, on_top)
				if _gap(your_start, at.origin) < 2.5:
					close_start = minf(close_start, gap)
					continue
			if gap < closest:
				closest = gap
				closest_when = "aos %.1f s, %s a %.1f m/s, %s" % [time, "você" if person == you else "um amigo", your_velocity.length(), _describe()]
		if not _is_open_floor(at.origin, 0.25):
			wrong["dentro de alguma coisa: %s, %s" % [at.origin, _describe()]] = time
		var moved := _gap(at.origin, last.origin)
		walked += moved
		if moved > 3.5 * delta + 0.02:
			wrong["pulou %.2f m, %s" % [moved, _describe()]] = time
		var turn := wrapf(dog._walker.yaw - atan2(last.basis.z.x, last.basis.z.z), -PI, PI)
		var turned := absf(turn)
		if fps > 10.0 and turned > 7.0 * delta + 0.01:
			wrong["girou de estalo %.2f, %s" % [turned, _describe()]] = time
		# O peão: quanto ele gira sem sair de um círculo de 15 cm.
		if _gap(at.origin, pivot_from) > 0.15:
			pivot_from = at.origin
			pivot = 0.0
		else:
			pivot += turn
		if absf(pivot) > worst_pivot:
			worst_pivot = absf(pivot)
			pivot_when = "aos %.1f s, %s" % [time, _describe()]
		# Preso: quer andar e não sai do lugar.
		var is_busy: bool = dog.doing in [dog.Doing.SNIFF, dog.Doing.REST, dog.Doing.RISE] or dog._greeting > 0.0
		if is_busy or _gap(at.origin, anchor) > 1.0:
			anchor = at.origin
			waited = 0.0
		else:
			waited += delta
			if waited > longest_wait:
				longest_wait = waited
				wait_when = "aos %.1f s, %s" % [time, _describe()]
		if paw_track:
			paws.watch(dog.body, at)
			var bones := _bones()
			if not last_bones.is_empty():
				for i: int in bones.size():
					var far := (at * bones[i]).distance_to(last * last_bones[i])
					if dog.doing != dog.Doing.DODGE and dog.body.haste == 1.0:
						if far > calm_pop:
							calm_when = "%s aos %.1f s, %s" % [dog.body._skeleton.get_bone_name(i), time, _describe()]
						calm_pop = maxf(calm_pop, far)
					if far > pop:
						pop = far
						pop_when = "%s aos %.1f s, %s" % [dog.body._skeleton.get_bone_name(i), time, _describe()]
			last_bones = bones
		last = at
	for friend: Friend in friends:
		friend.node.free()
	print("   andou %.0f m; fez %s s" % [walked, did.keys().map(func(name: String) -> String: return "%s %.0f" % [name, did[name]])])
	print("   o mais perto %.2f m (%s) " % [closest, closest_when])
	print("   a maior espera %.1f s (%s) | o maior giro parado %.0f graus (%s)" % [longest_wait, wait_when, rad_to_deg(worst_pivot), pivot_when])
	costs.sort()
	print("   %.3f ms por quadro; 999 em cada 1.000 até %.2f ms, o pior %.2f" % [cost / 1000.0 / frames, costs[int(frames * 0.999)] / 1000.0, costs[-1] / 1000.0])
	_check("nada de errado em %.0f minutos a %d FPS %s" % [minutes, fps, wrong.keys().slice(0, 4)], wrong.is_empty())
	_check("ninguém é atravessado: o mais perto foi %.2f m" % closest, closest >= CLOSEST and closest < 1.0)
	_check("você arrancou colado nele: ele sai de baixo logo (%.2f s; o mais perto, %.2f m)" % [longest_on_top, close_start], longest_on_top < 0.6)
	_check("nunca preso (a maior espera foi de %.1f s)" % longest_wait, longest_wait < STUCK)
	_check("ele faz de tudo: passeia, cheira, senta, deita e levanta", walked > 12.0 * minutes
			and ["sit_down", "sitting", "sit_up", "lie_down", "lying", "get_up"].all(func(name: String) -> bool: return did.has(name))
			and float(did.get("eat", 0.0)) + float(did.get("head_low", 0.0)) > 2.0 * minutes)
	_check("não gira no lugar como um peão (%.0f graus)" % rad_to_deg(worst_pivot), worst_pivot < deg_to_rad(110.0))
	if paw_track:
		print("   o maior salto de um osso num quadro: %.3f m (%s); sem susto, %.3f m (%s)" % [pop, pop_when, calm_pop, calm_when])
		_check("a pata de apoio não escorrega (%.3f m em %d pisadas)" % [paws.worst, paws.steps], paws.worst < SLIP and paws.steps > 100)
		# Na corrida a pata vai para a frente a 9 a 12 m/s, em qualquer taxa; um salto seria maior a 144 FPS.
		_check("nada salta de um quadro para o outro (%.3f m; fugindo, %.3f m)" % [calm_pop, pop], calm_pop < 0.02 + 5.0 * delta and pop < 0.02 + 11.0 * delta)
	_is_done = true


func _describe() -> String:
	return "%s para %s, %s, em %s a %.1f m/s" % [dog.Doing.keys()[dog.doing], dog.Errand.keys()[dog.errand], dog.body.now(),
			dog._walker.spot.snappedf(0.01), dog.get_velocity().length()]


func _bones() -> PackedVector3Array:
	var result := PackedVector3Array()
	for bone: int in dog.body._skeleton.get_bone_count():
		result.append(dog.body._skeleton.transform * dog.body._skeleton.get_bone_global_pose(bone).origin)
	return result


func _bring_friends(steps: RefCounted) -> Array[Friend]:
	var berths: Array = _berths()
	var friends: Array[Friend] = []
	for i: int in FRIENDS:
		var friend := Friend.new()
		friend.walker = FriendSteps.Walker.new()
		friend.walker.rank = i
		friend.berth = berths[i]
		friend.rest = _rng.randf_range(0.0, 20.0)
		friend.node = Node3D.new()
		friend.node.add_to_group("friend_npc")
		root.add_child(friend.node)
		steps.put(friend.walker, berths[i][0])
		friend.node.global_position = friend.walker.spot
		friends.append(friend)
	return friends


## Todos os lugares de todas as paradas, embaralhados: [o lugar].
func _berths() -> Array:
	var all := []
	for stop: RefCounted in place.stops:
		for i: int in stop.spots.size():
			all.append([stop.spots[i]])
	for i: int in range(all.size() - 1, 0, -1):
		var other := _rng.randi_range(0, i)
		var kept: Array = all[i]
		all[i] = all[other]
		all[other] = kept
	return all


## De parada em parada, como o FriendCrowd: escolhe um lugar vazio com caminho aberto.
func _live_friend(friend: Friend, friends: Array[Friend], steps: RefCounted, delta: float) -> void:
	friend.node.global_position = friend.walker.spot
	friend.rest -= delta if friend.walker.act == FriendSteps.Act.STILL else 0.0
	if friend.walker.act == FriendSteps.Act.WALKING and friend.walker.stuck > 8.0:
		friend.rest = 0.0
	elif friend.walker.act != FriendSteps.Act.STILL or friend.rest > 0.0:
		return
	for berth: Array in _berths().slice(0, 3):
		if friends.any(func(other: Friend) -> bool: return _gap(other.berth[0].origin, berth[0].origin) < 0.1):
			continue
		var route: FriendPlace.Route = place.route(friend.walker.spot, berth[0].origin)
		if route != null and steps.is_open(friend.walker, route):
			steps.go(friend.walker, route, berth[0])
			friend.berth = berth
			friend.rest = _rng.randf_range(6.0, 30.0)
			return
	friend.rest = 1.0
	friend.walker.stuck = 0.0


func _is_way_open(from: Vector3, to: Vector3) -> bool:
	return range(1, 31).all(func(i: int) -> bool: return _is_open_floor(from.lerp(to, i / 30.0), 0.15))


func _random_floor() -> Vector3:
	while true:
		var spot := Vector3.BACK.rotated(Vector3.UP, _rng.randf_range(-PI, PI)) * _rng.randf_range(4.0, 14.0)
		if _is_open_floor(spot, 0.4):
			return spot
	return Vector3.ZERO


# --- Você -----------------------------------------------------------------------------------------------

func _check_charge() -> void:
	for fps: float in [4.0, 60.0]:
		for speed: float in [WALK, SPRINT]:
			for state: String in ["andando", "sentado", "deitado", "cheirando"]:
				var closest := INF
				var tries := 0
				var is_inside := false
				for seed_number: int in 10:
					await _fresh(200 + seed_number)
					if not _bring_to(state):
						continue
					tries += 1
					var target: Vector3 = dog.global_position
					var way := Vector3.BACK.rotated(Vector3.UP, TAU * seed_number / 10.0)
					var time := 0.0
					while time < 14.0 / speed:
						time += 1.0 / fps
						if time < 4.0 / speed and state == "andando":
							target = dog.global_position
						you.global_position = target + way * (floorf(time * 60.0) / 60.0 * speed - 8.0)
						dog.advance(1.0 / fps)
						closest = minf(closest, _gap(dog.global_position, you.global_position))
						is_inside = is_inside or not _is_open_floor(dog.global_position, 0.25)
				_check("a %d FPS, você a %.1f m/s, ele %s: sai da frente (%.2f m, %d vezes)" % [fps, speed, state, closest, tries],
						closest >= CLOSEST - (0.1 if fps < 10.0 else 0.0) and closest < 2.0 and tries == 10 and not is_inside)
	_is_done = true


## Todo caminho que ele planeja, de um lugar livre qualquer, passa só por chão livre, sai para onde ele
## está virado e chega sem rodopio.
func _check_ways() -> void:
	await _fresh(8)
	var found := 0
	var inside := 0
	var spins := 0
	for i: int in 400:
		var from := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), _random_floor())
		if not _is_free(from.origin):
			continue
		dog._steps.put(dog._walker, from)
		var goals: Array[Transform3D] = sniffs if i % 2 == 0 else rests
		var turns: Array[float] = [0.85, -0.85]
		var route: RefCounted = dog._plan(goals[_rng.randi() % goals.size()], turns)
		if route == null:
			continue
		found += 1
		for point: Vector3 in route.points:
			if not _is_open_floor(point, 0.3):
				inside += 1
				break
		# Quanto o caminho gira num trecho de 20 cm.
		var worst := absf(wrapf(AvatarMotion.yaw_of(route.at(0.0, 0.0).basis) - AvatarMotion.yaw_of(from.basis), -PI, PI))
		for k: int in floori(route.length / 0.1):
			worst = maxf(worst, route.at(k * 0.1, 0.0).basis.z.angle_to(route.at(k * 0.1 + 0.2, 0.0).basis.z))
		spins += 1 if worst > 0.75 else 0
	_check("%d caminhos: nenhum passa por cima de banco ou fonte (%d)" % [found, inside], found > 150 and inside == 0)
	_check("nenhum gira no lugar (%d)" % spins, spins == 0)
	_is_done = true


## Trocar de movimento em qualquer ponto não dá salto.
func _check_changes() -> void:
	await _fresh(9)
	var body: Node3D = dog.body
	for pair: Array in [["eat", "idle"], ["head_low", "idle"], ["eat", "head_low"], ["sit_down", "sit_up"], ["lie_down", "get_up"]]:
		var worst := 0.0
		for moment: float in [0.1, 0.3, 0.6, 1.0]:
			body.put(Transform3D.IDENTITY)
			var last := PackedVector3Array()
			body.play(pair[0])
			for i: int in 144 * 3:
				if i == roundi(moment * 144.0):
					body.play(pair[1], 1.0 - body.progress() if pair[0] in ["sit_down", "lie_down"] else 0.0)
				body.advance(Transform3D.IDENTITY, Vector3.ZERO, 1.0 / 144.0)
				var bones := _bones()
				for k: int in last.size():
					worst = maxf(worst, bones[k].distance_to(last[k]))
				last = bones
		_check("de %s para %s, em qualquer ponto, nada salta (%.3f m por quadro a 144 FPS)" % [pair[0], pair[1], worst], worst < 0.02)
	_is_done = true


## Leva o cachorro até ele estar assim. false = não deu em 5 minutos.
func _bring_to(state: String) -> bool:
	dog._left = minf(dog._left, 1.0)
	dog._bag.push_front({"andando": dog.Errand.STROLL, "sentado": dog.Errand.SIT, "deitado": dog.Errand.LIE, "cheirando": dog.Errand.SNIFF}[state])
	var names: Array = {"andando": ["idle"], "sentado": ["sitting"], "deitado": ["lying"], "cheirando": ["eat", "head_low"]}[state]
	for i: int in 300 * 30:
		dog.advance(1.0 / 30.0)
		if String(dog.body.now()) in names and (state != "andando" or dog.get_velocity().length() > 0.7):
			dog.set_process(false)
			return true
	return false


func _check_greeting() -> void:
	for state: String in ["andando", "deitado", "sentado"]:
		var greeted := 0
		var ran := 0
		var shortest := INF
		for seed_number: int in 8:
			await _fresh(300 + seed_number)
			if not _bring_to(state):
				continue
			# Você chega devagar pela frente dele, meio de lado, e para a 2 m.
			var side := 0.7 if seed_number % 2 == 0 else -0.7
			var away := 5.5
			var looked := 0.0
			for i: int in 60 * 6:
				if away > 2.0:
					away -= 1.2 / 60.0
				if away > 3.3:  # ele ainda anda: você continua pela frente
					you.global_position = dog.global_position + dog.global_basis.z.rotated(Vector3.UP, side) * away
				elif away > 2.0:
					you.global_position -= (you.global_position - dog.global_position).normalized() * 1.2 / 60.0
				dog.advance(1.0 / 60.0)
				if dog.doing == dog.Doing.DODGE:
					ran += 1
				# O focinho aponta para o seu rosto, e o rabo abana.
				if dog.body._wagging > 0.6 and _face_off() < deg_to_rad(20.0):
					looked += 1.0 / 60.0
			shortest = minf(shortest, looked)
			greeted += 1 if looked > 1.5 else 0
		_check("você chega devagar, ele %s: olha para o seu rosto e abana o rabo (%d de 8; ao menos %.1f s), e não foge (%d)" % [state, greeted, shortest, ran],
				greeted == 8 and ran == 0)
	_is_done = true


## Quanto (rad) o focinho está fora do seu rosto.
func _face_off() -> float:
	var skeleton: Skeleton3D = dog.body._skeleton
	var bone := skeleton.find_bone("Head")
	var turn: Basis = (dog.global_basis * skeleton.get_bone_global_pose(bone).basis * skeleton.get_bone_global_rest(bone).basis.inverse()).orthonormalized()
	return turn.z.angle_to(you.global_position + Vector3.UP * 1.55 - dog.body.get_head())


# --- Longe, dormindo e na Leve ------------------------------------------------------------------------------

func _check_far() -> void:
	await _fresh(3)
	_check("perto, ele está lá, no grupo e no chão livre", dog.visible and dog.is_in_group("dog") and _is_open_floor(dog.global_position, 0.3))
	_bring_to("andando")
	dog.set_process(true)  # como no hub: é ele que tem de parar
	you.global_position = Vector3(0.0, 0.0, 90.0)
	dog.advance(0.6)
	_check("longe de você ele some, sai do grupo, e o _process para", not dog.visible and not dog.is_in_group("dog") and not dog.is_processing() and not dog._poll.is_stopped())
	questions = 0
	var spot: Vector3 = dog._walker.spot
	var clock: float = dog.body._layers[-1].time
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 1300:
		await process_frame
	_check("nenhuma conta em 1,3 s de verdade, só o relógio", questions == 0 and not dog.is_processing() and spot == dog._walker.spot and clock == dog.body._layers[-1].time)
	you.global_position = Vector3(0.0, 0.0, -13.0)
	from = Time.get_ticks_msec()
	while not dog.visible and Time.get_ticks_msec() - from < 3000:
		await process_frame
	_check("você volta, e ele já está num lugar que serve", dog.visible and dog.is_processing() and dog.is_in_group("dog") and _is_open_floor(dog.global_position, 0.3))
	# Com todos os lugares ocupados, ele espera para aparecer.
	var crowd: Array[Node3D] = []
	for goal: Transform3D in sniffs + rests:
		var someone := Node3D.new()
		someone.add_to_group("friend_npc")
		root.add_child(someone)
		someone.global_position = goal.origin
		crowd.append(someone)
	await _fresh(4)
	_check("sem nenhum lugar livre ele não aparece em cima de ninguém", not dog.visible and not dog._poll.is_stopped())
	for someone: Node3D in crowd:
		someone.free()
	dog._look()
	_check("  e aparece quando um se abre", dog.visible)
	_is_done = true


func _check_sleep() -> void:
	for state: String in ["andando", "cheirando", "deitado"]:
		await _fresh(40 + state.length())
		_bring_to(state)
		# Enquanto o hub dormia, um amigo parou em cima dele.
		var someone := Node3D.new()
		someone.add_to_group("friend_npc")
		root.add_child(someone)
		someone.global_position = dog.global_position
		root.get_node("HubWindow").woke_up.emit()
		dog.set_process(false)
		_check("acordar com ele %s: num lugar que serve, longe do amigo (%.1f m)" % [state, _gap(someone.global_position, dog.global_position)],
				_gap(someone.global_position, dog.global_position) > 1.0 and _is_open_floor(dog.global_position, 0.3) and dog.get_velocity() == Vector3.ZERO)
		var before: Vector3 = dog.global_position
		dog.advance(0.25)
		_check("  e o primeiro quadro não o arrasta (%.2f m)" % _gap(before, dog.global_position), _gap(before, dog.global_position) < 0.1)
		someone.free()
	# O metrô deixa você em cima dele.
	await _fresh(50)
	_bring_to("andando")
	you.global_position = dog.global_position
	dog.advance(1.0 / 60.0)
	_check("você chega de repente em cima dele: ele já está em outro lugar (%.1f m)" % _gap(you.global_position, dog.global_position),
			_gap(you.global_position, dog.global_position) > 1.0 and _is_open_floor(dog.global_position, 0.3))
	_is_done = true


func _check_low() -> void:
	var config := root.get_node("AppConfig")
	var saved := FileAccess.get_file_as_bytes("user://config.cfg")
	config.set_quality("alta")
	await _fresh(5)
	var mesh: MeshInstance3D = dog.body._mesh
	_check("na Alta ele faz sombra", dog.visible and mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	config.set_quality("leve")
	_check("o menu troca para a Leve: ele continua, sem sombra", dog.visible and mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	await _fresh(6)
	_check("aberto já na Leve, ele está lá, sem sombra", dog.visible and dog.body._mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	you.global_position = Vector3(0.0, 0.0, 45.0)
	dog.advance(0.6)
	_check("  e a 45 m, não", not dog.visible)
	config.set_quality("alta")
	await _fresh(6, Vector3(0.0, 0.0, 45.0))
	_check("  na Alta, a 45 m, está", dog.visible)
	for i: int in 2:  # a troca de volta também grava
		var file := FileAccess.open("user://config.cfg", FileAccess.WRITE)
		file.store_buffer(saved)
		file.close()
		config.set_quality("alta")
	var file := FileAccess.open("user://config.cfg", FileAccess.WRITE)
	file.store_buffer(saved)
	file.close()
	_is_done = true
