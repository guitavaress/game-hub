class_name Dog
extends Node3D
## O CACHORRO DE UM LUGAR (Fase 28.10): passeia, cheira um banco, senta ou deita, levanta, olha para
## quem chega, abana o rabo e sai da frente. O corpo (a malha, as patas) é o DogBody.
##
##   var dog := Dog.new()
##   dog.setup(place, sniffs, rests, is_free)     # antes do add_child
##   add_child(dog)
##
## O LUGAR ENTREGA OS PONTOS, e o cachorro não sabe que lugar é. O que se pede a ele:
##   place     por onde se anda (FriendPlace), o mesmo dos amigos;
##   sniffs    onde ele para para cheirar: a origem no chão, a uns 45 cm da coisa, e o +Z para ela;
##   rests     onde ele senta e deita, fora do caminho dos amigos: o +Z é para onde ele olha;
##   is_free   func(spot: Vector3) -> bool: cabe um cachorro com o meio aqui? Só o que não se mexe
##             (banco, fonte, parede), já com a folga do corpo (uns 35 cm). Gente ele vê sozinho.
##
## O CAMINHO tem pontas em curva (_curve): ele sai andando para onde já está virado e chega virado
## para onde vai ficar. Por isso não gira no lugar. O passo é a conta do FriendSteps, a dos amigos.
##
## QUEM SAI DA FRENTE É ELE. Se alguém vai passar por cima dele, larga o que faz e corre para um lado
## livre (_dodge). E ele não tem colisão: nunca prende ninguém.
##
## LONGE DE VOCÊ NÃO HÁ CACHORRO, como nos Caretakers: some, para o _process, sai do grupo, e um relógio
## pergunta duas vezes por segundo se você voltou. Com o hub dormindo a árvore está em pausa; ao
## acordar, ele já está num lugar que serve (_settle).
##
## Tudo anda por advance(delta). Um quadro comprido vira passos curtos, como no FriendSteps.

## Quem divide o chão com ele o acha por aqui (o PigeonFlock já procura). Longe de você, ele sai do grupo.
const GROUP: StringName = &"dog"
const PEOPLE: Array[StringName] = [&"player", CrewRobot.GROUP, FriendNpc.GROUP]

## Até onde ele existe (m), e a folga para não piscar na divisa.
const REACH: float = 50.0
const REACH_LOW: float = 32.0
const REACH_SLACK: float = 1.15
const POLL_INTERVAL: float = 0.5
## A velocidade de cada um sai de uma janela (s): o corpo anda nos passos da física, e não a cada quadro.
## Você arranca muito mais depressa que um amigo: a sua janela é a segunda.
const SPEED_WINDOW: Vector2 = Vector2(0.15, 0.09)
## Um salto maior que este (m), e mais rápido que este (m/s), não foi andando.
const JUMP: float = 1.2
const JUMP_SPEED: float = 15.0
## Quanto você é mais largo que um amigo (m), como para os amigos.
const PLAYER_GIRTH: float = 0.16

## O passo (m/s): de um passeio para outro ele muda um pouco.
const PACE: Vector2 = Vector2(0.8, 1.1)
## Quanto dura (s) cada parada.
const LIE: Vector2 = Vector2(22.0, 42.0)
const SIT: Vector2 = Vector2(8.0, 16.0)
const SNIFFS: Vector2i = Vector2i(1, 2)
## Alguém a menos disto (m) fecha o caminho há este tanto (s): vai a outro ponto. Nenhum serve: espera e
## tenta de novo (s).
const BLOCKED: float = 1.3
const GIVE_UP: float = 1.6
const TRY_AGAIN: float = 0.15
## As curvas das pontas: o raio (m), o quanto elas podem girar ao todo (rad; mais que isso é rodopio),
## quanto adiante ele entra no caminho do lugar (m) e de quanto em quanto se põe um ponto (m).
const RADIUS: float = 0.38
const MOST_TURN: float = 4.6
const JOINS: Array[float] = [1.2, 2.4, 3.8]
const FINE: float = 0.05
## No caminho do lugar, os pontos são mais espaçados. E o quanto ele gira andando (rad/s): na curva fechada
## o passo é mais lento.
const COARSE: float = 0.15
const CURVE_TURN: float = 1.7
## O quanto ele pode chegar torto na coisa que cheira ou no lugar de deitar (rad). Na coisa, nunca de
## frente: não haveria como sair dela andando.
const SNIFF_TURNS: Array[float] = [0.85, -0.85]
const REST_TURNS: Array[float] = [0.0, 0.8, -0.8]

## Quanto antes (s) ele percebe que vão passar por cima dele: você e os outros, com ele de pé e sentado
## ou deitado (aí ainda precisa se levantar). Se você só vem chegando, devagar, ele espera mais (SLOW).
const AHEAD_YOU: Vector2 = Vector2(0.9, 1.5)
const SLOW: float = 0.7
const AHEAD_OTHERS: Vector2 = Vector2(0.6, 1.3)
## De quem só passa rente (m) ele não foge.
const GRAZE: float = 0.06
## A fuga: a velocidade (m/s) para sair da frente de você e dos outros, a arrancada (m/s²) e o giro (rad/s).
const DASH: Vector2 = Vector2(3.4, 1.8)
const DASH_PUSH: float = 15.0
const DASH_TURN: float = 6.5
const DASH_WAYS: int = 16
const HASTE: float = 2.5

## A que distância (m) ele repara em você e nos outros, e por quanto tempo (s) olha.
const NOTICE_YOU: float = 3.6
const NOTICE_OTHERS: float = 1.9
const NOTICE_SLACK: float = 1.5
const LOOK_YOU: Vector2 = Vector2(4.0, 7.0)
const LOOK_OTHERS: Vector2 = Vector2(1.4, 2.6)
## Você chegou devagar: ele para o passeio por este tempo (s), se você não passa desta velocidade (m/s).
const GREET: Vector2 = Vector2(2.2, 3.8)
const GREET_SPEED: float = 1.5
## Mais para trás que isto (rad), ele não vira a cabeça.
const BEHIND: float = 2.0
const EYES: float = 1.55

enum Errand { STROLL, SNIFF, LIE, SIT }
enum Doing { WAIT, WALK, SNIFF, REST, RISE, DODGE }

## Uma rodada: cada coisa aparece tantas vezes, embaralhadas.
const ROUND: Array[Errand] = [Errand.SNIFF, Errand.SNIFF, Errand.LIE, Errand.SIT, Errand.STROLL]


class Person extends FriendSteps.Someone:
	var is_you: bool = false
	var from: Vector3
	var to: Vector3
	var measured: Vector3
	var measured_for: float = 0.0
	## Já reparou nele desta vez, e por quanto tempo (s) ainda olha.
	var noticed: bool = false
	var interest: float = 0.0


var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var doing: Doing = Doing.WAIT
var errand: Errand = Errand.STROLL
var body: DogBody

var _place: FriendPlace
var _sniffs: Array[Transform3D] = []
var _rests: Array[Transform3D] = []
var _is_free: Callable
var _middle: Vector3 = Vector3.ZERO
var _steps: FriendSteps = FriendSteps.new()
var _walker: FriendSteps.Walker = FriendSteps.Walker.new()
var _people: Dictionary[Node3D, Person] = {}
var _bag: Array[Errand] = []
var _route: FriendPlace.Route
var _pace: float = 1.0
var _goal: Transform3D = Transform3D.IDENTITY
## Quanto falta (s, ou cheiradas) para acabar o que faz.
var _left: float = 0.0
var _greeting: float = 0.0
## A fuga: a velocidade de agora, para onde, até onde repensar (s) e há quanto tempo está calmo (s).
var _dash: Vector3 = Vector3.ZERO
var _dash_way: Vector3 = Vector3.ZERO
var _choose_in: float = 0.0
var _calm: float = 0.0
var _must_move: bool = false
var _wait_tries: int = 0
var _is_seen: bool = false
var _is_low: bool = false
var _look_in: float = 0.0
var _poll: Timer
var _owed: float = 0.0


## Chame antes do add_child.
func setup(place: FriendPlace, sniffs: Array[Transform3D], rests: Array[Transform3D], is_free: Callable) -> void:
	_place = place
	_sniffs = sniffs
	_rests = rests
	_is_free = is_free
	for rest: Transform3D in rests:
		_middle += rest.origin / rests.size()


func _ready() -> void:
	_is_low = AppConfig.get_quality() == "leve"
	body = DogBody.new()
	body.set_shadows(not _is_low)
	add_child(body)
	_poll = Timer.new()
	_poll.wait_time = POLL_INTERVAL
	_poll.timeout.connect(_look)
	add_child(_poll)
	AppConfig.settings_changed.connect(_on_settings_changed)
	HubWindow.woke_up.connect(_on_woke_up)
	visible = false
	set_process(false)
	_poll.start()
	_look.call_deferred()


func _process(delta: float) -> void:
	# A 120+ FPS, 60 Hz de perto e 30 Hz além de 18 m economizam CPU sem perda visual.
	_owed += delta
	var viewer := _viewer()
	var step := 1.0 / 60.0 if not viewer.is_finite() or viewer.distance_squared_to(_walker.spot) < 18.0 * 18.0 else 1.0 / 30.0
	if _owed + delta * 0.5 < step:
		return
	advance(_owed)
	_owed = 0.0


## A que velocidade ele anda agora (m/s), para quem divide o chão com ele.
func get_velocity() -> Vector3:
	return _dash if doing == Doing.DODGE else _walker.velocity


## Anda o tempo dele (o _process chama; os testes também).
func advance(delta: float) -> void:
	delta = minf(delta, FriendSteps.LONGEST_FRAME)
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = POLL_INTERVAL
		_look()
	if not _is_seen or delta <= 0.0:
		return
	if _meet_people(delta):
		_settle()
	var parts := maxi(ceili(delta / FriendSteps.LONGEST), 1)
	var part := delta / parts
	for i: int in parts:
		for person: Person in _people.values():
			person.spot = person.from.lerp(person.to, (i + 1.0) / parts)
		_think(part)
		_steps.advance([_walker], part)
		_notice(part)
		body.advance(_walker.place(), get_velocity(), part)
	global_transform = _walker.place()


# --- Ele existe agora? -------------------------------------------------------------------

func _look() -> void:
	var viewer := _viewer()
	var reach := (REACH_LOW if _is_low else REACH) * (REACH_SLACK if _is_seen else 1.0)
	var is_near := viewer.is_finite() and viewer.distance_to(_middle) < reach
	if is_near == _is_seen:
		return
	if is_near:
		_meet_people(0.0)
		_settle()
	else:
		_hide()


## Já está num lugar que serve, quieto: você acabou de chegar, ou o hub acordou. Sem lugar, ele não
## aparece, e o relógio tenta de novo.
func _settle() -> void:
	var places := _shuffled(_rests + _sniffs).filter(func(place: Transform3D) -> bool:
			return _is_free.call(place.origin) and _steps.is_clear(place.origin, _walker, 0.6))
	if places.is_empty():
		_hide()
		return
	_is_seen = true
	visible = true
	add_to_group(GROUP)
	set_process(true)
	_poll.stop()
	_goal = places[0]
	if _goal in _sniffs:
		_goal.basis *= Basis(Vector3.UP, SNIFF_TURNS[0])  # de lado para a coisa: dali ele sai andando
	_walker.is_paused = false
	_steps.put(_walker, _goal)
	_steps.look_again()
	_dash = Vector3.ZERO
	_greeting = 0.0
	body.haste = 1.0
	if _goal in _rests:
		errand = Errand.LIE
		doing = Doing.REST
		_left = rng.randf_range(0.2, 1.0) * LIE.y
		body.put(_goal, DogBody.LYING)
	else:
		_wait(rng.randf_range(0.5, 2.0))
		body.put(_goal)
	body.advance(_goal, Vector3.ZERO, 0.01)
	global_transform = _goal


func _hide() -> void:
	_is_seen = false
	visible = false
	if is_in_group(GROUP):
		remove_from_group(GROUP)
	set_process(false)
	_people.clear()
	_poll.start()


func _on_settings_changed(section: String, key: String) -> void:
	if section == "video" and key == "quality":
		_is_low = AppConfig.get_quality() == "leve"
		body.set_shadows(not _is_low)


func _on_woke_up() -> void:
	if _is_seen:
		_meet_people(0.0)
		_settle()


## Os pés de quem olha: o jogador ou, sem ele, a câmera. Vector3.INF = ninguém.
func _viewer() -> Vector3:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player != null:
		return player.global_position
	var camera := get_viewport().get_camera_3d()
	return camera.global_position if camera != null else Vector3.INF


# --- As pessoas --------------------------------------------------------------------------

## Quem está neste chão agora, e a que velocidade anda. true = você surgiu em cima dele (o metrô, a
## volta de um jogo).
func _meet_people(delta: float) -> bool:
	var before := _people
	_people = {}
	_steps.around.clear()
	_steps.around.append(_walker)
	var is_on_him := false
	for group: StringName in PEOPLE:
		for node: Node in get_tree().get_nodes_in_group(group):
			var someone := node as Node3D
			var at := someone.global_position
			if at.distance_squared_to(_middle) > REACH * REACH or not _is_there(someone):
				continue
			var person: Person = before.get(someone)
			var has_jumped := person == null or person.to.distance_to(at) > maxf(JUMP, JUMP_SPEED * delta)
			if has_jumped:
				person = Person.new()
				person.is_you = group == &"player"
				person.girth = PLAYER_GIRTH if person.is_you else 0.0
				person.to = at
				person.measured = at
				is_on_him = is_on_him or (person.is_you and FriendSteps._flat(at, _walker.spot) < FriendSteps.TOUCH \
						and FriendSteps._same_floor(at, _walker))
			person.from = person.to
			person.to = at
			person.spot = at
			person.measured_for += delta
			if person.measured_for >= (SPEED_WINDOW.y if person.is_you else SPEED_WINDOW.x):
				person.velocity = _flat(at - person.measured) / person.measured_for
				person.measured = at
				person.measured_for = 0.0
			_people[someone] = person
			_steps.around.append(person)
	return is_on_him


## Um amigo que ainda não apareceu e um robô debaixo da neve não ocupam lugar.
static func _is_there(someone: Node3D) -> bool:
	if someone is FriendNpc:
		return (someone as FriendNpc).get_alpha() > 0.0
	if someone is CrewRobot:
		return someone.visible and (someone as CrewRobot).buried < 1.0
	return true


## Quem chega perto ganha um olhar e o rabo abanando, uma vez. Se é você, devagar, ele para o passeio.
func _notice(delta: float) -> void:
	var watched: Person = null
	for person: Person in _people.values():
		var near := NOTICE_YOU if person.is_you else NOTICE_OTHERS
		var away := FriendSteps._flat(person.spot, _walker.spot)
		person.interest -= delta
		if away > near + NOTICE_SLACK or not FriendSteps._same_floor(_walker.spot, person):
			person.noticed = false
			person.interest = 0.0
		elif away < near and not person.noticed and doing != Doing.DODGE:
			person.noticed = true
			var seconds := LOOK_YOU if person.is_you else LOOK_OTHERS
			person.interest = rng.randf_range(seconds.x, seconds.y)
			if person.is_you and person.velocity.length() < GREET_SPEED:
				_greeting = rng.randf_range(GREET.x, GREET.y)
		if person.interest > 0.0 and (watched == null or person.is_you):
			watched = person
	body.wag = 0.0
	body.gaze = Vector2.ZERO
	if watched == null or doing == Doing.SNIFF or doing == Doing.DODGE:
		return
	body.wag = 1.0 if watched.is_you else 0.5
	var to := _walker.place().affine_inverse() * (watched.spot + Vector3.UP * EYES) - Vector3.UP * 0.45
	var yaw := atan2(to.x, to.z)
	if absf(yaw) < BEHIND:
		body.gaze = Vector2(yaw, atan2(to.y, Vector2(to.x, to.z).length()))


# --- O que ele faz -------------------------------------------------------------------------

func _think(delta: float) -> void:
	_greeting -= delta
	if doing == Doing.DODGE:
		_dodge(delta)
		return
	if _is_in_the_way():
		_escape()
		return
	match doing:
		Doing.WAIT:
			_left -= delta
			if _left <= 0.0 and not _set_out():
				_wait_tries += 1
				if _wait_tries >= ROUND.size() and _is_blocked():
					_wait_tries = 0
					_start_dash(true)
				else:
					_left = TRY_AGAIN
		Doing.WALK:
			_walker.is_paused = _greeting > 0.0
			_walker.pace = _curve_pace()
			if _walker.act == FriendSteps.Act.STILL:
				_arrive()
			elif ((_walker.stuck > GIVE_UP and _is_blocked()) or _is_taken()) and not _set_out():
				_wait(TRY_AGAIN)
		Doing.SNIFF:
			if body.is_done():
				_left -= 1.0
				if _left <= 0.0:
					body.play(DogBody.STAND)
					_wait(0.4)
				else:
					body.play(DogBody.HEAD_LOW if body.now() == DogBody.EAT else DogBody.EAT)
		Doing.REST:
			_rest(delta)
		Doing.RISE:
			if body.is_done():
				body.haste = 1.0
				body.play(DogBody.STAND)
				_wait(0.25)


## Parado em pé, onde estiver (no meio do caminho, ele freia).
func _wait(seconds: float) -> void:
	doing = Doing.WAIT
	_left = seconds
	_wait_tries = 0
	_walker.is_paused = true


## O passo de agora: o do passeio, ou o que a curva logo à frente deixa.
func _curve_pace() -> float:
	var walked := _route.length - _walker.left()
	var bend := _route.at(walked, 0.0).basis.z.angle_to(_route.at(walked + 0.3, 0.0).basis.z) / 0.3
	return minf(_pace, CURVE_TURN / maxf(bend, 0.01))


func _arrive() -> void:
	match errand:
		Errand.SNIFF:
			doing = Doing.SNIFF
			_left = rng.randi_range(SNIFFS.x, SNIFFS.y)
			body.play(DogBody.HEAD_LOW if rng.randf() < 0.5 else DogBody.EAT)
		Errand.LIE, Errand.SIT:
			doing = Doing.REST
			var seconds := LIE if errand == Errand.LIE else SIT
			_left = rng.randf_range(seconds.x, seconds.y)
		Errand.STROLL:
			_wait(0.0)


## Com as quatro patas no lugar, desce; fica; e levanta.
func _rest(delta: float) -> void:
	match body.now():
		DogBody.STAND:
			if body.is_settled():
				body.play(DogBody.LIE_DOWN if errand == Errand.LIE else DogBody.SIT_DOWN)
		DogBody.LIE_DOWN, DogBody.SIT_DOWN:
			if body.is_done():
				body.play(DogBody.LYING if errand == Errand.LIE else DogBody.SITTING)
		_:
			if _greeting <= 0.0:  # não se levanta na sua cara
				_left -= delta
			if _left <= 0.0:
				_rise()


## Levanta, de onde estiver: quem desiste no meio da descida sobe dali.
func _rise() -> void:
	doing = Doing.RISE
	var from := 1.0 - body.progress() if body.now() in [DogBody.LIE_DOWN, DogBody.SIT_DOWN] else 0.0
	body.play(DogBody.GET_UP if body.now() in [DogBody.LIE_DOWN, DogBody.LYING] else DogBody.SIT_UP, from)


func _is_blocked() -> bool:
	return _people.values().any(func(person: Person) -> bool: return FriendSteps._flat(person.spot, _walker.spot) < BLOCKED)


## O lugar para onde ele ia foi ocupado?
func _is_taken() -> bool:
	return _walker.left() < 2.5 and not _steps.is_clear(_goal.origin, _walker)


# --- Aonde ele vai ---------------------------------------------------------------------------

## Escolhe a próxima coisa e o caminho até ela. false = agora não dá, e ela vai para o fim da fila.
func _set_out() -> bool:
	if _bag.is_empty():
		_bag.assign(_shuffled(ROUND))
	var next: Errand = _bag.pop_front()
	var goals := _sniffs if next == Errand.SNIFF else _rests
	var turns := SNIFF_TURNS if next == Errand.SNIFF else REST_TURNS
	if next == Errand.STROLL:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		goals = [_on_path(rng.randf_range(_place.reach.x, _place.reach.y), side)]
		turns = [0.0, PI]
	var open: Array = _shuffled(goals).filter(func(goal: Transform3D) -> bool:
			return FriendSteps._flat(goal.origin, _walker.spot) > 1.5 and _steps.is_clear(goal.origin, _walker))
	# Um plano por vez: procurar todos os caminhos num quadro só seria um engasgo.
	var route := _plan(open[0], turns) if not open.is_empty() else null
	if route != null and _steps.is_open(_walker, route):
		if doing == Doing.WALK:
			_bag.append(errand)  # o que ele ia fazer fica para depois
		errand = next
		doing = Doing.WALK
		_walker.is_paused = false
		_route = route
		_pace = rng.randf_range(PACE.x, PACE.y)
		_steps.go(_walker, route, _goal)
		return true
	_bag.append(next)
	return false


## O caminho até lá (null = não há): uma curva até o caminho do lugar, um trecho dele e outra curva até o
## ponto. Se o ponto é logo ali, uma curva só. "_goal" fica com o jeito de chegar.
func _plan(goal: Transform3D, turns: Array[float]) -> FriendPlace.Route:
	var here := _walker.place()
	var ends: Array[Transform3D] = []
	for turn: float in turns:
		ends.append(Transform3D(goal.basis * Basis(Vector3.UP, turn), goal.origin))
	var from := _place.path.get_closest_offset(_flat(here.origin))
	var ahead := _place.path.get_closest_offset(_flat(goal.origin)) - from
	if _place.is_loop:
		var around := _place.reach.y - _place.reach.x
		ahead = wrapf(ahead, -around / 2.0, around / 2.0)
	if absf(ahead) < JOINS[0] * 2.0 + 0.5:
		var points := _first_curve([here], ends)
		return FriendPlace.Route.new(points, _narrow(points)) if not points.is_empty() else null

	# Entra no caminho um pouco adiante e sai dele um pouco antes: onde a curva couber.
	var gates: Array[Transform3D] = []
	var exits: Array[Transform3D] = []
	for join: float in JOINS:
		if absf(ahead) > join + JOINS[0] + 0.4:
			gates.append(_on_path(from + join * signf(ahead), ahead))
			exits.append(_on_path(from + ahead - join * signf(ahead), ahead))
	var points := _first_curve([here], gates)
	if points.is_empty():
		return null
	var arrival := _first_curve(exits, ends)
	if arrival.is_empty():
		return null
	var way := _place.route(points[-1], arrival[0])
	if way == null:
		return null
	var rooms := _narrow(points)
	var walked := COARSE
	while walked < way.length:
		# A largura livre volta aos poucos: a mão direita não puxa o corpo de lado.
		points.append(way.at(walked, 0.0).origin)
		rooms.append(minf(way.room_at(walked), FriendPlace.BODY + minf(walked, way.length - walked) * 0.5))
		walked += COARSE
	points.append_array(arrival)
	rooms.append_array(_narrow(arrival))
	return FriendPlace.Route.new(points, rooms)


## Um ponto do caminho do lugar, virado para onde se vai.
func _on_path(along: float, way: float) -> Transform3D:
	var spot := _place._on_floor(_place._sample(along))
	var next := _place._sample(along + 0.1 * signf(way))
	return Transform3D(Basis(Vector3.UP, atan2(next.x - spot.x, next.z - spot.z)), spot)


## A primeira curva que cabe, de um destes lugares a um daqueles.
func _first_curve(starts: Array[Transform3D], ends: Array[Transform3D]) -> PackedVector3Array:
	for start: Transform3D in starts:
		for end: Transform3D in ends:
			var points := _curve(start, end)
			if not points.is_empty():
				_goal = end
				return points
	return PackedVector3Array()


## Na curva só cabe ele.
static func _narrow(points: PackedVector3Array) -> PackedFloat32Array:
	var rooms := PackedFloat32Array()
	rooms.resize(points.size())
	rooms.fill(FriendPlace.BODY)
	return rooms


## Um arco, uma reta e outro arco, de um lugar a outro, saindo e chegando na direção de cada um: o
## mais curto que caiba no chão livre. Vazio = nenhum cabe.
func _curve(from: Transform3D, to: Transform3D) -> PackedVector3Array:
	var yaw_from := AvatarMotion.yaw_of(from.basis)
	var yaw_to := AvatarMotion.yaw_of(to.basis)
	var ways: Array[Array] = []
	for turns: Vector2 in [Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
		# O meio de cada arco, e a reta que encosta nos dois.
		var first := from.origin + _side(yaw_from) * RADIUS * turns.x
		var second := to.origin + _side(yaw_to) * RADIUS * turns.y
		var way := _flat(second - first)
		var gap := way.length()
		var yaw := atan2(way.x, way.z)
		if turns.x != turns.y:
			if gap < RADIUS * 2.0:
				continue
			yaw += turns.x * asin(RADIUS * 2.0 / gap)
			gap = sqrt(gap * gap - RADIUS * RADIUS * 4.0)
		var before := _turn_left(turns.x * (yaw - yaw_from))
		var after := _turn_left(turns.y * (yaw_to - yaw))
		if before + after < MOST_TURN:
			ways.append([(before + after) * RADIUS + gap, turns, before, gap, after])
	ways.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for way: Array in ways:
		var points := _trace(from.origin, yaw_from, way)
		if _fits(points):
			for i: int in points.size():
				points[i].y = lerpf(from.origin.y, to.origin.y, i / (points.size() - 1.0))
			return points
	return PackedVector3Array()


## Tudo no chão livre? Pelas pontas primeiro: é junto das coisas que uma curva não cabe.
func _fits(points: PackedVector3Array) -> bool:
	for i: int in range(1, ceili(points.size() / 2.0) + 1, 3):
		if not _is_free.call(points[-i]) or not _is_free.call(points[mini(i, points.size() - 1)]):
			return false
	return true


## Os pontos de um arco, reta e arco.
static func _trace(from: Vector3, yaw: float, way: Array) -> PackedVector3Array:
	var points := PackedVector3Array([from])
	var turns: Vector2 = way[1]
	var spot := from
	for arc: Vector2 in [Vector2(turns.x, way[2]), Vector2(0.0, way[3]), Vector2(turns.y, way[4])]:
		var length := arc.y * (RADIUS if arc.x != 0.0 else 1.0)
		var count := ceili(length / FINE)
		var middle := spot + _side(yaw) * RADIUS * arc.x
		for i: int in count:
			var share := (i + 1.0) / count
			if arc.x == 0.0:
				points.append(spot + Vector3(sin(yaw), 0.0, cos(yaw)) * length * share)
			else:
				points.append(middle - _side(yaw + arc.x * arc.y * share) * RADIUS * arc.x)
		yaw += arc.x * arc.y
		spot = points[-1]
	return points


## O lado para onde se gira quando o ângulo cresce.
static func _side(yaw: float) -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))


## O giro que falta (rad), sempre para o mesmo lado. Quase uma volta inteira é só arredondamento.
static func _turn_left(angle: float) -> float:
	var turn := fposmod(angle, TAU)
	return turn if turn < TAU - 0.02 else 0.0


func _shuffled(list: Array) -> Array:
	var result := list.duplicate()
	for i: int in range(result.size() - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var kept: Variant = result[i]
		result[i] = result[other]
		result[other] = kept
	return result


# --- Sair da frente -----------------------------------------------------------------------------

## Alguém vai passar por cima dele já, já?
func _is_in_the_way() -> bool:
	var is_down := body.now() in DogBody.ON_FLOOR
	for person: Person in _people.values():
		if not FriendSteps._same_floor(_walker.spot, person):
			continue
		var room := FriendSteps.TOUCH + person.girth
		var apart := _flat(_walker.spot - person.spot)
		if apart.length() < room - 0.1 and apart.dot(person.velocity) >= 0.0:
			return true  # já está em cima, e não se afasta
		if person.velocity.length() < 0.2:
			continue  # de quem está parado, o passo desvia
		var ahead := AHEAD_YOU if person.is_you else AHEAD_OTHERS
		var closing := person.velocity - get_velocity()
		var horizon := ahead.y if is_down else ahead.x
		if person.velocity.length() < GREET_SPEED:
			horizon *= SLOW
		var when := clampf(apart.dot(closing) / maxf(closing.length_squared(), 0.01), 0.0, horizon)
		if when > 0.0 and (apart - closing * when).length() < room - GRAZE:
			return true
	return false


## Larga o que faz. Sentado ou deitado, primeiro se levanta, depressa.
func _escape() -> void:
	_greeting = 0.0
	if body.now() in DogBody.ON_FLOOR:
		body.haste = HASTE
		if doing != Doing.RISE:
			_rise()
		elif body.is_done():
			body.haste = 1.0
			body.play(DogBody.STAND)
			_start_dash()
		return
	if body.now() != DogBody.STAND:
		body.play(DogBody.STAND)
	_start_dash()


func _start_dash(must_move: bool = false) -> void:
	if doing == Doing.WALK:
		_bag.push_front(errand)  # passado o susto, ele vai fazer o que ia
	_dash = _walker.velocity
	doing = Doing.DODGE
	_must_move = must_move
	_choose_in = 0.0
	_calm = 0.0


## Corre para o lado livre e, quando ninguém mais vem, freia.
func _dodge(delta: float) -> void:
	_calm = 0.0 if _is_in_the_way() else _calm + delta
	_choose_in -= delta
	if _choose_in <= 0.0:
		_choose_in = 0.1
		_dash_way = _way_out(_must_move) if _calm < 0.25 else Vector3.ZERO
	_dash = _dash.move_toward(_dash_way, DASH_PUSH * delta)
	var yaw := _walker.yaw
	if _dash.length() > 0.3:
		yaw = rotate_toward(yaw, atan2(_dash.x, _dash.z), DASH_TURN * delta)
	var to := _walker.spot + _dash * delta
	if not _is_free.call(to) and _is_free.call(_walker.spot):
		to = _walker.spot
		_dash = Vector3.ZERO
	_steps.put(_walker, Transform3D(Basis(Vector3.UP, yaw), to))
	if _calm > 0.25 and _dash.length() < 0.05:
		_dash = Vector3.ZERO
		_must_move = false
		_wait(0.3)


## Para que lado, e a que velocidade: o que mais o afasta de todos no próximo segundo.
func _way_out(must_move: bool = false) -> Vector3:
	var best := Vector3.ZERO
	var best_score := -INF if must_move else _room_along(Vector3.ZERO)
	var hurry := DASH.y
	for person: Person in _people.values():
		if person.is_you and FriendSteps._flat(person.spot, _walker.spot) < 7.0:
			hurry = DASH.x
	for i: int in DASH_WAYS:
		var yaw := _walker.yaw + TAU * i / DASH_WAYS
		var way := Vector3(sin(yaw), 0.0, cos(yaw))
		if not [0.25, 0.5, 0.8].all(func(far: float) -> bool: return _is_free.call(_walker.spot + way * far)):
			continue
		# Entre dois lados bons, o que pede menos volta do corpo.
		var score := _room_along(way * hurry) - 0.12 * absf(wrapf(yaw - _walker.yaw, -PI, PI))
		if score > best_score:
			best_score = score
			best = way * hurry
	return best


## O mais perto (m) que alguém chega dele no próximo segundo, se ele for por aqui.
func _room_along(velocity: Vector3) -> float:
	var nearest := 1.6
	for person: Person in _people.values():
		if not FriendSteps._same_floor(_walker.spot, person):
			continue
		for i: int in 6:
			var seconds := (i + 1) * 0.16
			var me := _walker.spot + velocity * minf(seconds, 0.8 / maxf(velocity.length(), 0.1))
			nearest = minf(nearest, FriendSteps._flat(me, person.spot + person.velocity * seconds) - person.girth)
	return nearest


static func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)
