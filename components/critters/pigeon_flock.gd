class_name PigeonFlock
extends Node3D
## UM BANDO DE POMBOS (Fase 28.9): ciscam, abrem caminho para quem anda e levantam voo quando
## alguém corre. Dão a volta por cima e pousam em outro ponto. De noite são poucos, num beiral.
##
##   var flock := PigeonFlock.new()
##   flock.setup(points, ledges, is_free)     # onde pousam, onde dormem, e "este chão está livre?"
##   add_child(flock)
##   flock.feed_at(corn)                      # caiu milho aqui: eles vêm comer
##
## O LUGAR ENTREGA OS PONTOS, e o bando não sabe que lugar é. O que se pede a ele:
##   points    o meio de cada ponto de pouso, no chão: três ou mais, a mais de 3 m um do outro, com o
##             chão plano em volta (PATCH). O bando dá a volta em torno do meio deles (ORBIT), entre
##             4,5 e 7,5 m de altura: ali não pode haver copa de árvore nem parede;
##   ledges    um lugar por pombo da noite: a origem no beiral, e o +Z para fora;
##   is_free   func(spot: Vector3) -> bool: não há banco, fonte nem parede neste ponto do chão. A
##             folga de um corpo (uns 20 cm) é do lugar.
##
## NINGUÉM ATRAVESSA GENTE. No chão, um passo que chegaria perto demais não é dado (_may), e quem foi
## alcançado dá um pulo com as asas (_hop). No ar, baixo, ele passa por fora (_keep_off).
##
## LONGE DE VOCÊ NÃO HÁ NENHUM, como nos Caretakers: some o lote, para o _process, e um relógio
## pergunta duas vezes por segundo se você voltou. Com o hub dormindo a árvore está em pausa; ao
## acordar, ninguém está no meio do voo.
##
## Tudo anda por advance(delta). Um quadro comprido vira passos curtos (LONGEST), como no FriendSteps.

## O bando levantou, daqui (o som da revoada). Um pombo sozinho que só pula não avisa.
signal took_off(at: Vector3)
## Este arrulhou.
signal cooed(at: Vector3)

const MODEL: PackedScene = preload("res://assets/models/critters/pigeon.glb")
const SHADER: Shader = preload("res://components/critters/pigeon.gdshader")
const TAKEOFF_SOUND: AudioStream = preload("res://assets/generated/pigeon_takeoff.wav")
const COO_SOUNDS: Array[AudioStream] = [
	preload("res://assets/generated/pigeon_coo_1.wav"),
	preload("res://assets/generated/pigeon_coo_2.wav"),
	preload("res://assets/generated/pigeon_coo_3.wav"),
]
## Sons no canal "Ambiente": revoada e arrulho baixo (só de dia).
const TAKEOFF_VOLUME_DB: float = -8.0
const TAKEOFF_UNIT_SIZE: float = 6.0
const TAKEOFF_MAX_DISTANCE: float = 30.0
const TAKEOFF_PITCH: Vector2 = Vector2(0.95, 1.05)
const COO_VOLUME_DB: float = -16.0
const COO_UNIT_SIZE: float = 3.0
const COO_MAX_DISTANCE: float = 14.0
const COO_PITCH: Vector2 = Vector2(0.93, 1.07)
## Quem ocupa lugar no chão. O cachorro (28.10) entra neste grupo.
const DOG_GROUP: StringName = &"dog"
const PEOPLE: Array[StringName] = [&"player", CrewRobot.GROUP, FriendNpc.GROUP, DOG_GROUP]

const COUNT: int = 12
const COUNT_LOW: int = 6
const COUNT_NIGHT: int = 4
## Até onde eles existem (m), e a folga para não piscar na divisa.
const REACH: float = 55.0
const REACH_LOW: float = 35.0
const REACH_SLACK: float = 1.15
const POLL_INTERVAL: float = 0.5
const LONGEST: float = 1.0 / 30.0
const LONGEST_FRAME: float = 1.0
## A noite começa e acaba em pontos diferentes, para não ir e voltar na divisa.
const NIGHT_FROM: float = 0.6
const NIGHT_TO: float = 0.4

## Mais depressa que isto (m/s), é correr: fica entre você andando (3,5) e correndo (6,5).
const RUN: float = 4.8
const SCARE: float = 4.0
## A velocidade de cada um sai de uma janela (s): o corpo anda nos passos da física, e não a cada quadro.
const SPEED_WINDOW: float = 0.15
## Um salto maior que este (m), e mais rápido que este (m/s), não foi andando.
const JUMP: float = 1.2
const JUMP_SPEED: float = 15.0
## O meio de um pombo nunca chega mais perto do meio de uma pessoa que isto (m), no chão e no ar.
const TOUCH: float = 0.55
const AIR_TOUCH: float = 0.7
## Até esta altura (m) há gente.
const HEAD_HIGH: float = 2.2
## Dois pombos: no chão, e entre dois lugares de pouso (m).
const APART: float = 0.24
const SPOT_APART: float = 0.42
## Abrir caminho: quanto antes (s), a que distância de onde a pessoa vai passar e de quem está parado (m).
const YIELD_AHEAD: float = 1.4
const YIELD_ROOM: float = 1.0
const STILL_ROOM: float = 0.75

## O raio em que o bando se espalha (m).
const PATCH: float = 2.4
const PACE: Vector2 = Vector2(0.2, 0.36)
const HASTE: float = 1.7
const TURN: float = 7.0
const THINK_EVERY: float = 0.12
## O milho os interessa por este tempo (s).
const EAGER: float = 20.0
const COO_EVERY: Vector2 = Vector2(9.0, 22.0)

## A volta: o raio (m), a altura (m), a velocidade (m/s) e quanto dura (s) antes de pensar em descer.
const ORBIT: Vector2 = Vector2(5.0, 7.5)
const ORBIT_HEIGHT: Vector2 = Vector2(4.6, 7.4)
const CRUISE: Vector2 = Vector2(7.4, 9.2)
const ORBIT_SECONDS: Vector2 = Vector2(2.4, 4.4)
## Quem vai embora sobe até aqui antes de sair (m), e some a esta distância de você (m).
const LEAVE_HEIGHT: float = 15.0
const LEAVE_REACH: float = 60.0
## O meio do corpo, em volta do qual ele se inclina no voo (m).
const BODY: Vector3 = Vector3(0.0, 0.1, 0.0)
const GRAVITY: float = 9.8

enum Act { GROUND, AIR, LEDGE, GONE }
enum Doing { STAND, PECK, WALK }
enum Leg { CLIMB, CIRCLE, LAND, LEAVE }
enum Goal { FLOOR, LEDGE, AWAY }


class Person extends RefCounted:
	var from: Vector3
	var to: Vector3
	var spot: Vector3
	var velocity: Vector3 = Vector3.ZERO
	var measured: Vector3
	var measured_for: float = 0.0


class Bird extends RefCounted:
	var act: Act = Act.GONE
	var goal: Goal = Goal.FLOOR
	var spot: Vector3 = Vector3.ZERO
	var velocity: Vector3 = Vector3.ZERO
	var yaw: float = 0.0
	var tone: float = 0.0
	## Quanto falta (s) para ele levantar voo ou, longe, para chegar (INF = não vai), e de quem ele foge.
	var wait: float = INF
	var fear: Vector3 = Vector3.INF

	# No chão.
	var doing: Doing = Doing.STAND
	var left: float = 0.0
	var pace: float = 0.0
	var speed: float = 0.0
	var walk_to: Vector3 = Vector3.ZERO
	var think_in: float = 0.0
	var peck_at: float = 0.0
	var gaze: float = 0.0
	var gaze_left: float = 0.0
	var bow: float = 0.0

	# No ar: o trecho, há quanto tempo, a direção da subida, a volta de cada um e o pouso.
	var leg: Leg = Leg.CLIMB
	var time: float = 0.0
	var heading: Vector3 = Vector3.ZERO
	var radius: float = 0.0
	var height: float = 0.0
	var cruise: float = 0.0
	var patience: float = 0.0
	var tries: int = 0
	var land_at: Vector3 = Vector3.INF
	var land_way: Vector3 = Vector3.ZERO
	var land_in: float = 0.0
	var ledge: int = -1

	# A pose, como o shader a lê.
	var pitch: float = 0.0
	var roll: float = 0.0
	var open: float = 0.0
	var power: float = 0.0
	var beat: float = 0.0
	var step: float = 0.0
	var stride: float = 0.0
	var peck: float = 0.0
	var push: float = 0.0
	var look: float = 0.0


var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _points: PackedVector3Array = PackedVector3Array()
var _ledges: Array[Transform3D] = []
var _is_free: Callable
## O meio dos pontos, no chão: é em volta dele que o bando voa.
var _middle: Vector3 = Vector3.ZERO
## Onde o bando está agora, ou para onde vai.
var _here: Vector3 = Vector3.ZERO
var _birds: Array[Bird] = []
var _people: Dictionary[Node3D, Person] = {}
var _near: Array[Person] = []
var _is_seen: bool = false
var _is_night: bool = false
var _night: float = 0.0
var _is_low: bool = false
var _sense: float = 1.0
var _eager: float = 0.0
var _coo_in: float = 5.0
var _look_in: float = 0.0
var _poll: Timer
var _lot: MultiMeshInstance3D
var _takeoff_sound: AudioStreamPlayer3D
var _coo_sound: AudioStreamPlayer3D
var _sound_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _sound_seed_source: int = 0
var _sound_seeded: bool = false
var _last_coo: int = -1
var _owed: float = 0.0


## Chame antes do add_child.
func setup(points: PackedVector3Array, ledges: Array[Transform3D], is_free: Callable) -> void:
	_points = points
	_ledges = ledges
	_is_free = is_free
	for point: Vector3 in points:
		_middle += point / points.size()
	_here = points[0]


func _ready() -> void:
	add_to_group("city_night")  # o relógio do mundo avisa a hora por este grupo
	_is_low = AppConfig.get_quality() == "leve"
	for i: int in COUNT:
		var bird := Bird.new()
		# Espalhados na faixa dos tons: há sempre cinzas, claros e malhados, também com 6 e com 4.
		bird.tone = fmod(0.31 + i * 0.381966, 1.0)
		_birds.append(bird)
	_make_lot()
	_make_sounds()
	took_off.connect(_on_took_off)
	cooed.connect(_on_cooed)
	_poll = Timer.new()
	_poll.wait_time = POLL_INTERVAL
	_poll.timeout.connect(_look)
	add_child(_poll)
	AppConfig.settings_changed.connect(_on_settings_changed)
	HubWindow.woke_up.connect(_on_woke_up)
	_poll.start()
	set_process(false)
	_look.call_deferred()


func _exit_tree() -> void:
	_stop_sounds()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and HubWindow.is_sleeping:
		_stop_sounds()


func _process(delta: float) -> void:
	# A 120+ FPS, 60 Hz de perto e 30 Hz além de 18 m mantêm o voo suave com menos CPU.
	_owed += delta
	var viewer := _viewer()
	var step := 1.0 / 60.0 if not viewer.is_finite() or viewer.distance_squared_to(_middle) < 18.0 * 18.0 else 1.0 / 30.0
	if _owed + delta * 0.5 < step:
		return
	advance(_owed)
	_owed = 0.0


## 0 = dia, 1 = noite (grupo "city_night").
func set_night(night: float) -> void:
	_night = clampf(night, 0.0, 1.0)
	if _night > 0.01 and _coo_sound != null and _coo_sound.playing:
		_coo_sound.stop()
	var is_night := _night > (NIGHT_TO if _is_night else NIGHT_FROM)
	if is_night == _is_night:
		return
	_is_night = is_night
	if _is_night and _coo_sound != null and _coo_sound.playing:
		_coo_sound.stop()
	if _is_seen:
		_change_shift()


## Caiu milho aqui: quem está no chão vem comer, e quem está no ar pousa em volta. De noite, ninguém.
func feed_at(spot: Vector3) -> void:
	if _is_night or not _is_seen:
		return
	_here = Vector3(spot.x, _middle.y, spot.z)
	_eager = EAGER
	for bird: Bird in _birds:
		if bird.act == Act.GROUND:
			bird.left = minf(bird.left, rng.randf_range(0.1, 1.2))  # um repara antes do outro


## Anda o tempo deles (o _process chama; os testes também).
func advance(delta: float) -> void:
	if HubWindow.is_sleeping:
		_stop_sounds()
		return
	delta = minf(delta, LONGEST_FRAME)
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = POLL_INTERVAL
		_look()
	if not _is_seen:
		return
	if _meet_people(delta):
		_settle()
	_eager -= delta
	var parts := maxi(ceili(delta / LONGEST), 1)
	for i: int in parts:
		for person: Person in _near:
			person.spot = person.from.lerp(person.to, (i + 1.0) / parts)
		_watch()
		for bird: Bird in _birds:
			_step(bird, delta / parts)
	_coo(delta)
	_write()


# --- Quem existe agora -----------------------------------------------------------------

func _look() -> void:
	var viewer := _viewer()
	var reach := REACH_LOW if _is_low else REACH
	var is_seen := viewer.is_finite() and viewer.distance_to(_middle) < reach * (REACH_SLACK if _is_seen else 1.0)
	if is_seen == _is_seen:
		return
	_is_seen = is_seen
	_lot.visible = is_seen
	set_process(is_seen)
	if is_seen:
		_poll.stop()
		_settle()
	else:
		_stop_sounds()
		_poll.start()
		_people.clear()
		_near.clear()


## Todos já nos seus lugares, sem voo: você acabou de chegar, ou o hub acordou.
func _settle() -> void:
	_meet_people(0.0)
	_eager = 0.0
	if not _is_night:
		_here = _pick_point(Vector3.INF)
	for bird: Bird in _birds:
		bird.act = Act.GONE
	_share_goals()
	for bird: Bird in _birds:
		_put(bird)
	_write()


## Quem fica, quem dorme no beiral e quem vai embora.
func _share_goals() -> void:
	var count := COUNT_LOW if _is_low else COUNT
	for i: int in _birds.size():
		var bird := _birds[i]
		bird.wait = INF
		bird.ledge = -1
		if i >= count:
			bird.goal = Goal.AWAY
		elif not _is_night:
			bird.goal = Goal.FLOOR
		elif i < mini(COUNT_NIGHT, _ledges.size()):
			bird.goal = Goal.LEDGE
			bird.ledge = i
		else:
			bird.goal = Goal.AWAY


## Já está onde devia.
func _put(bird: Bird) -> void:
	bird.act = Act.GONE
	bird.velocity = Vector3.ZERO
	bird.speed = 0.0
	bird.open = 0.0
	bird.power = 0.0
	bird.pitch = 0.0
	bird.roll = 0.0
	bird.stride = 0.0
	bird.peck = 0.0
	bird.push = 0.0
	match bird.goal:
		Goal.FLOOR:
			var spot := _find_spot(bird, _here, PATCH)
			if spot.is_finite():
				bird.act = Act.GROUND
				bird.spot = spot
				bird.yaw = rng.randf_range(-PI, PI)
				_stand(bird, rng.randf_range(0.1, 2.0))
			else:
				bird.wait = 0.0  # não cabe agora: chega voando
		Goal.LEDGE:
			_perch(bird)
			bird.yaw = AvatarMotion.yaw_of(_ledges[bird.ledge].basis)
			bird.peck = -1.0


## Anoiteceu, ou amanheceu, com você olhando: eles vão e voltam voando, um de cada vez.
func _change_shift() -> void:
	_eager = 0.0
	var before: Array[Goal] = []
	for bird: Bird in _birds:
		before.append(bird.goal)
	_share_goals()
	if not _is_night:
		_here = _pick_point(Vector3.INF)
	for i: int in _birds.size():
		var bird := _birds[i]
		if bird.goal == before[i]:
			continue
		bird.fear = Vector3.INF
		if bird.act == Act.AIR:
			_go_around(bird)
		else:
			bird.wait = rng.randf_range(0.2, 7.0)


## Trocar a qualidade vale na hora: quem sobra some, e quem falta aparece ciscando.
func _on_settings_changed(section: String, key: String) -> void:
	if section != "video" or key != "quality" or _is_low == (AppConfig.get_quality() == "leve"):
		return
	_is_low = not _is_low
	_lot.cast_shadow = _shadows()
	if not _is_seen:
		return
	for i: int in range(COUNT_LOW, COUNT):
		_birds[i].goal = Goal.AWAY if _is_low or _is_night else Goal.FLOOR
		_birds[i].wait = INF
		_put(_birds[i])
	_write()


func _on_woke_up() -> void:
	_stop_sounds()
	if _is_seen:
		_settle()


func get_takeoff_sound() -> AudioStreamPlayer3D:
	return _takeoff_sound


func get_coo_sound() -> AudioStreamPlayer3D:
	return _coo_sound


## Os pés de quem olha: o jogador ou, sem ele, a câmera. Vector3.INF = ninguém.
func _viewer() -> Vector3:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player != null:
		return player.global_position
	var camera := get_viewport().get_camera_3d()
	return camera.global_position if camera != null else Vector3.INF


# --- As pessoas --------------------------------------------------------------------------

## Quem está neste chão agora: onde estava, onde está e a que velocidade anda. true = você chegou de
## repente (o metrô, a volta de um jogo) em cima deles.
func _meet_people(delta: float) -> bool:
	var before := _people
	_people = {}
	_near.clear()
	var has_jumped := false
	for group: StringName in PEOPLE:
		for node: Node in get_tree().get_nodes_in_group(group):
			var body := node as Node3D
			var at := body.global_position
			if absf(at.y - _middle.y) > HEAD_HIGH or at.distance_squared_to(_middle) > REACH * REACH or not _is_there(body):
				continue
			var person: Person = before.get(body)
			if person != null and person.to.distance_to(at) > maxf(JUMP, JUMP_SPEED * delta):
				person = null
				has_jumped = has_jumped or group == &"player"
			if person == null:
				person = Person.new()
				person.to = at
				person.measured = at
			person.from = person.to
			person.to = at
			person.spot = at
			person.measured_for += delta
			if person.measured_for >= SPEED_WINDOW:
				person.velocity = _flat(at - person.measured) / person.measured_for
				person.measured = at
				person.measured_for = 0.0
			_people[body] = person
			_near.append(person)
	return has_jumped and _birds.any(func(bird: Bird) -> bool: return bird.act != Act.GONE \
			and bird.spot.y < _middle.y + HEAD_HIGH and _gap(bird.spot, _viewer()) < SCARE * 0.5)


## Um amigo que ainda não apareceu e um robô debaixo da neve não ocupam lugar.
static func _is_there(body: Node3D) -> bool:
	if body is FriendNpc:
		return (body as FriendNpc).get_alpha() > 0.0
	if body is CrewRobot:
		return body.visible and (body as CrewRobot).buried < 1.0
	return true


## Alguém corre perto de quem está no chão: o bando levanta. Perto de onde ele ia pousar: vai a outro ponto.
func _watch() -> void:
	for person: Person in _near:
		if person.velocity.length() < RUN:
			continue
		var is_close := false
		var is_flying := false
		for bird: Bird in _birds:
			is_close = is_close or (bird.act == Act.GROUND and bird.wait > 1.0 and _gap(bird.spot, person.spot) < SCARE)
			is_flying = is_flying or (bird.act == Act.AIR and bird.goal == Goal.FLOOR)
		if is_close:
			_scare(person.spot)
		elif is_flying and _gap(_here, person.spot) < SCARE:
			_go_elsewhere(person.spot)


## O susto corre pelo bando como uma onda: primeiro quem está mais perto.
func _scare(from: Vector3) -> void:
	_sense = 1.0 if rng.randf() < 0.5 else -1.0
	var first: Bird = null
	for bird: Bird in _birds:
		if bird.act != Act.GROUND:
			continue
		var gap := _gap(bird.spot, from)
		bird.fear = from
		bird.wait = minf(bird.wait, 0.02 + 0.075 * gap + rng.randf_range(0.0, 0.16) * minf(gap / SCARE, 1.0))
		if first == null or gap < _gap(first.spot, from):
			first = bird
	_go_elsewhere(from)
	took_off.emit(first.spot)


func _go_elsewhere(from: Vector3) -> void:
	_eager = 0.0
	_here = _pick_point(from)
	for bird: Bird in _birds:
		if bird.act == Act.AIR and bird.goal == Goal.FLOOR and bird.leg == Leg.LAND:
			_go_around(bird)


## Outro ponto de pouso: longe de quem os espantou, e com pouca gente.
func _pick_point(from: Vector3) -> Vector3:
	var best := _here
	var best_score := -INF
	for point: Vector3 in _points:
		if _gap(point, _here) < 3.0 and _points.size() > 1 and from.is_finite():
			continue
		var score := rng.randf_range(0.0, 3.0) + (minf(_gap(point, from), 14.0) if from.is_finite() else 0.0)
		for person: Person in _near:
			if _gap(point, person.spot) < PATCH + 1.0:
				score -= 3.0
		if score > best_score:
			best = point
			best_score = score
	return best


# --- Um pombo, um passo ------------------------------------------------------------------

func _step(bird: Bird, delta: float) -> void:
	bird.wait -= delta
	match bird.act:
		Act.GONE:
			if bird.wait <= 0.0 and bird.goal != Goal.AWAY:
				_arrive(bird)
		Act.LEDGE:
			_doze(bird, delta)
			if bird.wait <= 0.0:
				_take_off(bird)
		Act.GROUND:
			_forage(bird, delta)
			if bird.act == Act.GROUND and bird.wait <= 0.0:
				_take_off(bird)
		Act.AIR:
			_fly(bird, delta)


# --- No chão ------------------------------------------------------------------------------

func _stand(bird: Bird, seconds: float) -> void:
	bird.doing = Doing.STAND
	bird.left = seconds


func _forage(bird: Bird, delta: float) -> void:
	if _is_caught(bird):
		_hop(bird)
		return
	bird.think_in -= delta
	if bird.think_in <= 0.0:
		bird.think_in += THINK_EVERY
		_give_way(bird)
	bird.left -= delta
	if bird.left <= 0.0:
		_choose(bird)
		if bird.act != Act.GROUND:
			return
	_walk(bird, delta)
	# A cabeça: a bicada, o vaivém de quem anda e as olhadas para os lados.
	var peck := 0.0
	if bird.doing == Doing.PECK:
		var before := bird.peck_at
		bird.peck_at += delta / 0.46
		if floori(before) != floori(bird.peck_at):
			bird.gaze = rng.randf_range(-0.35, 0.35)
		var at := fposmod(bird.peck_at, 1.0)
		peck = 0.42 + 0.58 * smoothstep(0.0, 0.24, at) * (1.0 - smoothstep(0.34, 0.62, at))
	elif bird.bow > 0.0:
		bird.bow -= delta
		peck = 0.16 + 0.12 * sin(bird.bow * 9.0)
	bird.peck = lerpf(bird.peck, peck, 1.0 - exp(-delta * 26.0))
	bird.gaze_left -= delta
	if bird.gaze_left <= 0.0:
		bird.gaze_left = rng.randf_range(0.35, 1.5)
		bird.gaze = rng.randf_range(-0.9, 0.9) if bird.doing == Doing.STAND else 0.0
	bird.look = lerpf(bird.look, bird.gaze, 1.0 - exp(-delta * 16.0))
	_rest_wings(bird, delta)


## O que fazer agora: ciscar, dar uns passos ou olhar em volta.
func _choose(bird: Bird) -> void:
	var away := _gap(bird.spot, _here)
	if away > PATCH * 2.0:  # o milho caiu longe, ou ele ficou para trás
		var spot := _find_spot(bird, _here, 1.1 if _eager > 0.0 else PATCH)
		if spot.is_finite() and _is_low_way_open(bird.spot, spot):
			_hop_to(bird, spot)
		else:
			bird.fear = Vector3.INF
			_take_off(bird)
		return
	var is_eager := _eager > 0.0
	var room := 1.0 if is_eager else PATCH
	var dice := rng.randf()
	if away > room or dice < (0.25 if is_eager else 0.42):
		for i: int in 5:
			var way := Vector3.BACK.rotated(Vector3.UP, rng.randf_range(-PI, PI))
			var to := bird.spot + way * rng.randf_range(0.15, 0.8)
			if away > room:
				to = _here + way * rng.randf_range(0.15, room * 0.8)
				to = bird.spot + (to - bird.spot).limit_length(1.4)
			if _can_walk(bird, to):
				_walk_to(bird, to, rng.randf_range(PACE.x, PACE.y) * (2.0 if is_eager and away > room else 1.0))
				return
	if dice < (0.97 if is_eager else 0.85):
		bird.doing = Doing.PECK
		bird.peck_at = 0.0
		bird.left = 0.46 * rng.randi_range(2, 7)
	else:
		_stand(bird, rng.randf_range(0.6, 2.4))


func _walk_to(bird: Bird, to: Vector3, pace: float) -> void:
	bird.doing = Doing.WALK
	bird.walk_to = to
	bird.pace = pace
	bird.left = _gap(bird.spot, to) / pace + 1.0


## Vira-se e anda, sem nunca andar de lado.
func _walk(bird: Bird, delta: float) -> void:
	if bird.doing != Doing.WALK and bird.stride < 0.001:
		return
	var wanted := 0.0
	if bird.doing == Doing.WALK:
		var way := _flat(bird.walk_to - bird.spot)
		if way.length() < 0.04:
			bird.left = 0.0
		else:
			var off := wrapf(atan2(way.x, way.z) - bird.yaw, -PI, PI)
			var turn := TURN * (1.0 if bird.pace > PACE.y else 0.6)
			bird.yaw = wrapf(bird.yaw + clampf(off * 10.0, -turn, turn) * delta, -PI, PI)
			wanted = bird.pace * smoothstep(0.5, 0.95, cos(off))
	bird.speed = move_toward(bird.speed, wanted, (9.0 if bird.pace > PACE.y else 3.0) * delta)
	bird.velocity = _ahead(bird) * bird.speed
	var before := bird.step
	if bird.speed > 0.001:
		var to := bird.spot + bird.velocity * delta
		if _may(bird, to):
			bird.spot = to
			bird.stride = lerpf(bird.stride, 0.055 + 0.055 * bird.speed, 1.0 - exp(-delta * 14.0))
			bird.step += bird.speed * delta / (2.0 * bird.stride)
		else:
			bird.speed = 0.0
			bird.left = minf(bird.left, 0.1)
	else:
		bird.stride = maxf(bird.stride - delta * 0.5, 0.0)
	# A cada passo, confere o chão adiante.
	if floori(before * 2.0) != floori(bird.step * 2.0) and not _is_free.call(bird.spot + _ahead(bird) * 0.12):
		bird.speed = 0.0
		bird.left = 0.0
	bird.step = fposmod(bird.step, 1.0)
	# A cabeça fica parada no mundo enquanto o corpo passa, e então dispara para a frente.
	var at := fposmod(bird.step * 2.0, 1.0)
	var bob := lerpf(1.0, -1.0, at / 0.7) if at < 0.7 else lerpf(-1.0, 1.0, smoothstep(0.7, 1.0, at))
	bird.push = bob * 0.35 * bird.stride


## Quem vem andando passa, e quem está parado fica com o lugar dele: o pombo é que sai.
func _give_way(bird: Bird) -> void:
	var worst := 0.0
	var away := Vector3.ZERO
	for person: Person in _near:
		var speed := person.velocity.length()
		var room := YIELD_ROOM if speed > 0.15 else STILL_ROOM
		if _gap(bird.spot, person.spot) > room + speed * YIELD_AHEAD:
			continue
		var closest := Geometry3D.get_closest_point_to_segment(bird.spot, person.spot, person.spot + person.velocity * YIELD_AHEAD)
		var off := _flat(bird.spot - closest)
		if off.length() >= room:
			continue
		# Quanto antes ele chega, mais depressa se sai.
		var seconds := _gap(closest, person.spot) / speed if speed > 0.15 else YIELD_AHEAD
		var rush := 1.0 - seconds / YIELD_AHEAD * 0.75
		if rush > worst:
			worst = rush
			away = off.normalized() if off.length() > 0.02 else person.velocity.cross(Vector3.UP).normalized()
			if speed > 0.15:
				away = (away + person.velocity.normalized() * 0.35).normalized()
	if worst <= 0.0:
		return
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
		var to := bird.spot + away.rotated(Vector3.UP, turn) * 0.5
		if _can_walk(bird, to):
			_walk_to(bird, to, lerpf(0.5, HASTE, worst))
			return


## Não deu tempo de sair andando.
func _is_caught(bird: Bird) -> bool:
	for person: Person in _near:
		if bird.spot.distance_squared_to(person.spot) > 2.6:  # na conta de baixo, nem correndo
			continue
		var gap := _gap(bird.spot, person.spot)
		if gap < TOUCH + 0.02:
			return true
		var closing := person.velocity.dot(_flat(bird.spot - person.spot)) / maxf(gap, 0.01)
		if closing > 0.5 and gap - TOUCH < closing * 0.13:
			return true
	return false


## Um pulo com as asas, para um lugar livre ali perto.
func _hop(bird: Bird) -> void:
	for reach: float in [1.6, 2.6]:
		var spot := _find_spot(bird, bird.spot, reach, 0.8)
		if spot.is_finite() and _is_low_way_open(bird.spot, spot):
			_hop_to(bird, spot)
			return
	bird.fear = Vector3.INF
	_take_off(bird)


## Um voo baixo em linha reta até ali não passa por cima da fonte nem de um banco?
func _is_low_way_open(from: Vector3, to: Vector3) -> bool:
	var parts := ceili(_gap(from, to) / 0.5)
	return range(1, parts).all(func(i: int) -> bool: return _is_free.call(from.lerp(to, float(i) / parts)))


func _hop_to(bird: Bird, spot: Vector3) -> void:
	var way := _flat(spot - bird.spot)
	bird.act = Act.AIR
	bird.wait = INF
	_new_orbit(bird)  # se não der para pousar ali, ele dá a volta
	bird.velocity = way.normalized() * minf(way.length(), 2.0) + Vector3.UP * minf(2.2 + way.length() * 0.35, 4.5)
	_land(bird, spot, way.normalized(), 0.55 + way.length() * 0.22)


## Este passo cabe? Quem já está perto pode se afastar.
func _may(bird: Bird, to: Vector3) -> bool:
	for person: Person in _near:
		var gap := _gap(to, person.spot)
		if gap < TOUCH and gap < _gap(bird.spot, person.spot):
			return false
	for other: Bird in _birds:
		if other != bird and _is_too_close(bird, to, other, APART):
			return false
	return true


func _can_walk(bird: Bird, to: Vector3) -> bool:
	for person: Person in _near:
		var gap := _gap(to, person.spot)
		if gap < STILL_ROOM and gap < _gap(bird.spot, person.spot):
			return false
	for other: Bird in _birds:
		if other != bird and _is_too_close(bird, to, other, APART * 1.3):
			return false
	for i: int in [1, 2, 3]:
		if not _is_free.call(bird.spot.lerp(to, i / 3.0)):
			return false
	return true


## Um lugar livre no chão, a até "reach" metros de "around". Vector3.INF = não achou desta vez.
func _find_spot(bird: Bird, around: Vector3, reach: float, from: float = 0.0) -> Vector3:
	for i: int in 14:
		var away := sqrt(rng.randf_range(pow(from / reach, 2.0), 1.0)) * reach
		var spot := around + Vector3.BACK.rotated(Vector3.UP, rng.randf_range(-PI, PI)) * away
		if _is_clear(bird, spot) and _is_free.call(spot):
			return spot
	return Vector3.INF


## Ninguém ali, nem vindo para ali nestes segundos, e nenhum outro pombo.
func _is_clear(bird: Bird, spot: Vector3, ahead: float = 1.0, apart: float = SPOT_APART) -> bool:
	for person: Person in _near:
		if _gap(spot, Geometry3D.get_closest_point_to_segment(spot, person.spot, person.spot + person.velocity * ahead)) < YIELD_ROOM:
			return false
	for other: Bird in _birds:
		if other != bird and _gap(_place_of(other), spot) < apart:
			return false
	return true


## O lugar dele no chão, ou onde ele vai pousar. Vector3.INF = nenhum.
static func _place_of(bird: Bird) -> Vector3:
	if bird.act == Act.GROUND:
		return bird.spot
	return bird.land_at if bird.act == Act.AIR and bird.leg == Leg.LAND else Vector3.INF


static func _is_too_close(bird: Bird, to: Vector3, other: Bird, room: float) -> bool:
	var there := _place_of(other)
	return _gap(to, there) < room and _gap(to, there) < _gap(bird.spot, there)


## De tempos em tempos, um que está parado arrulha, com uma reverência.
func _coo(delta: float) -> void:
	_coo_in -= delta
	if _coo_in > 0.0:
		return
	_coo_in = rng.randf_range(COO_EVERY.x, COO_EVERY.y)
	var calm := _birds.filter(func(bird: Bird) -> bool: return bird.act == Act.GROUND and bird.doing == Doing.STAND)
	if not calm.is_empty():
		var bird: Bird = calm[rng.randi_range(0, calm.size() - 1)]
		bird.bow = 1.6
		bird.left = maxf(bird.left, 1.7)
		cooed.emit(bird.spot)


# --- No beiral -----------------------------------------------------------------------------

func _perch(bird: Bird) -> void:
	bird.act = Act.LEDGE
	bird.spot = _ledges[bird.ledge].origin
	bird.velocity = Vector3.ZERO
	bird.left = rng.randf_range(4.0, 20.0)


## Vira-se para fora, encolhe a cabeça e dorme. De vez em quando dá uma olhada.
func _doze(bird: Bird, delta: float) -> void:
	_rest_wings(bird, delta)
	bird.stride = lerpf(bird.stride, 0.0, 1.0 - exp(-delta * 14.0))
	var off := wrapf(AvatarMotion.yaw_of(_ledges[bird.ledge].basis) - bird.yaw, -PI, PI)
	bird.yaw += clampf(off * 4.0, -2.5, 2.5) * delta
	bird.left -= delta
	if bird.left < -2.5:
		bird.left = rng.randf_range(8.0, 30.0)
		bird.gaze = rng.randf_range(-0.8, 0.8)
	var is_awake := bird.left < 0.0
	bird.peck = lerpf(bird.peck, -0.35 if is_awake else -1.0, 1.0 - exp(-delta * 3.0))
	bird.look = lerpf(bird.look, bird.gaze if is_awake else 0.0, 1.0 - exp(-delta * 6.0))


# --- No ar -----------------------------------------------------------------------------------

func _take_off(bird: Bird) -> void:
	bird.wait = INF
	bird.heading = _way_out(bird)
	bird.act = Act.AIR
	bird.leg = Leg.CLIMB
	bird.time = 0.0
	bird.velocity = bird.velocity * 0.5 + bird.heading * 1.2 + Vector3.UP * rng.randf_range(2.6, 3.4)
	_new_orbit(bird)


## Para longe de quem o espantou, cada um no seu rumo: é o leque. ZERO = sem saída, sobe reto.
func _way_out(bird: Bird) -> Vector3:
	if bird.act == Act.LEDGE:
		return _ledges[bird.ledge].basis.z
	var away := _flat(bird.spot - bird.fear) if bird.fear.is_finite() else _ahead(bird)
	away = away.normalized() if away.length() > 0.05 else _ahead(bird)
	away = away.rotated(Vector3.UP, rng.randf_range(-0.75, 0.75))
	for turn: float in [0.0, 0.45, -0.45, 0.9, -0.9, 1.4, -1.4]:
		var way := away.rotated(Vector3.UP, turn)
		if _is_open(bird.spot, way):
			return way
	return Vector3.ZERO


## Os primeiros metros (baixos) deste rumo estão livres de gente, banco e fonte?
func _is_open(spot: Vector3, way: Vector3) -> bool:
	for away: float in [0.6, 1.2, 1.8]:
		if not _is_free.call(spot + way * away):
			return false
	for person: Person in _near:
		var closest := Geometry3D.get_closest_point_to_segment(_level(person.spot), _level(spot), _level(spot + way * 2.0))
		if _gap(closest, person.spot) < AIR_TOUCH + 0.2 and _gap(closest, person.spot) < _gap(spot, person.spot) - 0.01:
			return false
	return true


func _new_orbit(bird: Bird) -> void:
	bird.radius = rng.randf_range(ORBIT.x, ORBIT.y)
	bird.height = rng.randf_range(ORBIT_HEIGHT.x, ORBIT_HEIGHT.y)
	bird.cruise = rng.randf_range(CRUISE.x, CRUISE.y)
	bird.patience = rng.randf_range(ORBIT_SECONDS.x, ORBIT_SECONDS.y)
	bird.tries = 0  # quem desiste do pouso não passa por aqui: a conta dele continua


func _circle(bird: Bird) -> void:
	bird.leg = Leg.CIRCLE
	bird.time = 0.0


func _land(bird: Bird, spot: Vector3, way: Vector3, seconds: float) -> void:
	bird.leg = Leg.LAND
	bird.time = 0.0
	bird.think_in = 0.0
	bird.land_at = spot
	bird.land_way = way
	bird.land_in = seconds


## Vem de longe, por trás de quem olha.
func _arrive(bird: Bird) -> void:
	var camera := get_viewport().get_camera_3d()
	var behind := _flat(camera.global_basis.z).normalized() if camera != null else Vector3.BACK
	var way := behind.rotated(Vector3.UP, rng.randf_range(-1.0, 1.0))
	bird.act = Act.AIR
	bird.wait = INF
	bird.spot = _level(_viewer()) + way * (LEAVE_REACH - 8.0) + Vector3.UP * LEAVE_HEIGHT
	bird.velocity = _flat(_middle - bird.spot).normalized() * CRUISE.x
	bird.yaw = atan2(bird.velocity.x, bird.velocity.z)
	bird.open = 1.0
	bird.stride = -1.0
	bird.peck = 0.0
	_new_orbit(bird)
	_circle(bird)


func _fly(bird: Bird, delta: float) -> void:
	bird.time += delta
	var before := bird.velocity
	var power := 0.0
	match bird.leg:
		Leg.CLIMB:
			power = 1.0
			var push := lerpf(2.5, 6.8, minf(bird.time / 0.9, 1.0))
			_steer(bird, bird.heading * push + Vector3.UP * 4.4, 9.0, 24.0, delta)
			if bird.time > 0.6 and bird.spot.y > _middle.y + 3.0:
				_circle(bird)
		Leg.CIRCLE:
			power = _go_round(bird, delta)
		Leg.LEAVE:
			power = 0.55
			_steer(bird, bird.heading * 10.0 + Vector3.UP * 0.4, 2.0, 12.0, delta)
			var viewer := _viewer()
			if not viewer.is_finite() or bird.spot.distance_to(viewer) > LEAVE_REACH:
				bird.act = Act.GONE
				return
		Leg.LAND:
			power = _come_down(bird, delta)
	_keep_off(bird, delta)
	if bird.act == Act.AIR:
		_fly_pose(bird, (bird.velocity - before) / delta, power, delta)


## Muda a velocidade aos poucos, na direção da pedida.
func _steer(bird: Bird, wanted: Vector3, grip: float, most: float, delta: float) -> void:
	bird.velocity += ((wanted - bird.velocity) * grip).limit_length(most) * delta
	bird.spot += bird.velocity * delta


## A volta por cima do lugar, cada um no seu raio e na sua altura. Devolve a força da batida.
func _go_round(bird: Bird, delta: float) -> float:
	var out := _flat(bird.spot - _middle)
	var away := maxf(out.length(), 0.1)
	out /= away
	var is_leaving := bird.goal == Goal.AWAY
	# Por fora da volta há telhados: ali ele anda alto.
	var height := LEAVE_HEIGHT if is_leaving else bird.height + 8.0 * smoothstep(ORBIT.y + 2.0, ORBIT.y + 7.0, away) \
			+ 0.5 * sin(bird.time * 1.1 + bird.tone * TAU)
	var way := (out.cross(Vector3.UP) * _sense + out * clampf((bird.radius - away) / 2.0, -1.4, 1.0)).normalized()
	var rise := clampf((_middle.y + height - bird.spot.y) * 1.3, -2.6, 3.4)
	var wanted := way * bird.cruise + Vector3.UP * rise
	for other: Bird in _birds:
		if other != bird and other.act == Act.AIR:
			var off := bird.spot - other.spot
			var gap := off.length()
			if gap < 0.9 and gap > 0.001:
				wanted += off / gap * (0.9 - gap) * 5.0
	_steer(bird, wanted, 2.8, 17.0, delta)
	if bird.time > bird.patience:
		if is_leaving:
			_try_to_leave(bird, out)
		else:
			_try_to_land(bird)
	# Sobe batendo; no plano, bate um pouco e plana um pouco.
	if rise > 0.8:
		return 0.85
	return 0.5 if fmod(bird.time + bird.tone * 5.0, 1.9) < 0.8 else 0.0


func _try_to_leave(bird: Bird, out: Vector3) -> void:
	if bird.spot.y < _middle.y + LEAVE_HEIGHT - 2.0:
		return
	bird.patience = bird.time + 0.3
	var query := PhysicsRayQueryParameters3D.create(bird.spot, bird.spot + out * LEAVE_REACH)
	if get_world_3d().direct_space_state.intersect_ray(query).is_empty():  # há uma torre ali?
		bird.leg = Leg.LEAVE
		bird.heading = out


func _try_to_land(bird: Bird) -> void:
	var is_late := bird.time > bird.patience + 5.0
	if bird.goal == Goal.LEDGE:
		var ledge := _ledges[bird.ledge]
		# De frente para a parede, vindo de fora.
		if (bird.spot - ledge.origin).normalized().dot(ledge.basis.z) > 0.45 or is_late:
			_land(bird, ledge.origin, -ledge.basis.z, clampf(bird.spot.distance_to(ledge.origin) / 4.6, 1.4, 3.6))
		return
	# Cheio de gente ali? Abre mais o raio; depois, tenta outro ponto.
	var around := _here if bird.tries < 4 else _points[bird.tries % _points.size()]
	var way := _flat(around - bird.spot)
	var away := way.length()
	# Só desce para onde já está indo: senão a curva passaria do ponto e voltaria, parando no ar.
	if away < 4.5 or away > 16.0 or _flat(bird.velocity).normalized().dot(way / away) < (-0.15 if is_late else 0.3):
		return
	bird.patience = bird.time + 0.3
	bird.tries += 1
	var spot := _find_spot(bird, around, PATCH if bird.tries < 3 else PATCH * 1.5)
	if not spot.is_finite():
		return
	way = _flat(spot - bird.spot).normalized()
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.7, -1.7]:
		var final := way.rotated(Vector3.UP, turn)
		if _is_open(spot, -final):
			var length := bird.spot.distance_to(spot)
			_land(bird, spot, final, minf(clampf(length / 5.0, 1.4, 3.2), 2.4 * length / bird.velocity.length()))
			return


## A descida é uma curva só (Hermite), do ponto e da velocidade de agora até o pouso: chega exato em
## qualquer taxa de quadros. Devolve a força da batida: plana, e freia no fim.
func _come_down(bird: Bird, delta: float) -> float:
	bird.think_in -= delta
	if bird.goal == Goal.FLOOR and bird.think_in <= 0.0 and bird.land_in < 1.0:  # antes disso, quem passa já passou
		bird.think_in = THINK_EVERY
		if not _is_clear(bird, bird.land_at, bird.land_in + 0.3, APART):
			var spot := _find_spot(bird, bird.land_at, 1.8)
			if spot.is_finite() and bird.land_in > 0.5:
				bird.land_at = spot
			else:
				_go_around(bird)
				return 1.0
	var whole := maxf(bird.land_in, 0.001)
	var at := minf(delta / whole, 1.0)
	var end := bird.land_way * 0.6 + Vector3.DOWN * 0.5
	var from := bird.spot
	bird.spot = from * (1.0 + at * at * (2.0 * at - 3.0)) + bird.velocity * whole * at * (1.0 - at) * (1.0 - at) \
			+ bird.land_at * at * at * (3.0 - 2.0 * at) + end * whole * at * at * (at - 1.0)
	bird.velocity = (bird.land_at - from) * 6.0 * at * (1.0 - at) / whole \
			+ bird.velocity * (1.0 - at) * (1.0 - 3.0 * at) + end * at * (3.0 * at - 2.0)
	bird.land_in -= delta
	if bird.land_in <= 0.0:
		_touch_down(bird)
	return 1.0 if bird.land_in < 0.6 or bird.velocity.y > 0.3 else 0.0


## Alguém entrou no lugar do pouso, ou o ponto mudou: sobe de novo, na direção em que ia.
func _go_around(bird: Bird) -> void:
	bird.leg = Leg.CLIMB
	bird.time = 0.0
	bird.fear = Vector3.INF
	bird.heading = _flat(bird.velocity).normalized() if _flat(bird.velocity).length() > 0.5 else _ahead(bird)
	if bird.spot.y < _middle.y + HEAD_HIGH and not _is_open(bird.spot, bird.heading):
		bird.heading = Vector3.ZERO
	bird.velocity.y = maxf(bird.velocity.y, 1.0)  # rente ao chão, ele vinha descendo
	bird.patience = 0.8


func _touch_down(bird: Bird) -> void:
	bird.spot = bird.land_at
	bird.gaze = 0.0
	if bird.goal == Goal.LEDGE and bird.land_at == _ledges[bird.ledge].origin:
		_perch(bird)
		return
	bird.act = Act.GROUND
	bird.speed = 0.6
	bird.velocity = bird.land_way * 0.6
	# Dois passinhos para gastar o embalo.
	var on := bird.spot + _ahead(bird) * 0.22
	if _can_walk(bird, on):
		_walk_to(bird, on, PACE.y)
	else:
		_stand(bird, rng.randf_range(0.3, 1.0))
	if bird.goal != Goal.FLOOR:  # anoiteceu no meio de um pulo
		bird.wait = rng.randf_range(0.5, 2.0)


## No ar, baixo, ele passa por fora de quem está ali. (Sem isto, a curva do pouso o jogaria através
## da pessoa no fim.)
func _keep_off(bird: Bird, delta: float) -> void:
	if bird.act != Act.AIR or bird.spot.y > _middle.y + HEAD_HIGH:
		return
	for person: Person in _near:
		var off := _flat(bird.spot - person.spot)
		var gap := off.length()
		if gap >= AIR_TOUCH:
			continue
		off = off / gap if gap > 0.01 else _ahead(bird)
		bird.spot += off * minf(AIR_TOUCH - gap, 9.0 * delta)
		var against := -bird.velocity.dot(off)
		bird.velocity += off * maxf(against, 0.0)
		if against > 0.0 and bird.leg == Leg.LAND:  # há alguém no meio da descida: sobe de novo
			_go_around(bird)


# --- O que se vê ------------------------------------------------------------------------------

## O corpo no voo: vira-se para onde vai, deita na curva, levanta o peito ao subir e ao frear.
func _fly_pose(bird: Bird, push: Vector3, power: float, delta: float) -> void:
	var is_braking := bird.leg == Leg.LAND and bird.land_in < 0.6
	var way := _flat(bird.velocity)
	if is_braking:
		way = way.lerp(bird.land_way, 1.0 - bird.land_in / 0.6)
	if way.length() > 0.4:
		var off := wrapf(atan2(way.x, way.z) - bird.yaw, -PI, PI)
		bird.yaw = wrapf(bird.yaw + clampf(off * 9.0, -8.0, 8.0) * delta, -PI, PI)
	var side := _ahead(bird).cross(Vector3.DOWN)
	var roll := clampf(-atan(push.dot(side) / GRAVITY), -1.05, 1.05) if not is_braking else 0.0
	bird.roll = lerpf(bird.roll, roll, 1.0 - exp(-delta * 6.0))
	var pitch := clampf(atan2(bird.velocity.y, maxf(way.length(), 2.0)) * 0.75, -0.55, 0.8)
	if is_braking:
		pitch = 0.75 * smoothstep(0.0, 0.3, bird.land_in)
	bird.pitch = lerpf(bird.pitch, pitch, 1.0 - exp(-delta * (14.0 if is_braking else 8.0)))
	bird.open = move_toward(bird.open, 1.0, delta * 9.0)
	if bird.open >= 1.0:  # primeiro ela abre, e depois bate
		bird.power = move_toward(bird.power, power, delta * (14.0 if power == 1.0 else 5.0))
	bird.beat = fposmod(bird.beat + delta * lerpf(4.8, 9.0, bird.power), 1.0)
	bird.stride = move_toward(minf(bird.stride, 0.0), 0.0 if is_braking else -1.0, delta * 4.0)
	bird.push = lerpf(bird.push, 0.0, 1.0 - exp(-delta * 8.0))
	bird.peck = lerpf(bird.peck, 0.0, 1.0 - exp(-delta * 12.0))
	bird.look = lerpf(bird.look, 0.0, 1.0 - exp(-delta * 8.0))


## Já pousado: a batida acaba, e a asa se fecha.
func _rest_wings(bird: Bird, delta: float) -> void:
	bird.power = move_toward(bird.power, 0.0, delta * 9.0)
	if bird.power > 0.0:
		bird.beat = fposmod(bird.beat + delta * 9.0, 1.0)
	else:
		bird.open = move_toward(bird.open, 0.0, delta * 4.5)
	bird.pitch = lerpf(bird.pitch, 0.0, 1.0 - exp(-delta * 16.0))
	bird.roll = lerpf(bird.roll, 0.0, 1.0 - exp(-delta * 16.0))


func _write() -> void:
	var lot := _lot.multimesh
	var shown := 0
	for bird: Bird in _birds:
		if bird.act == Act.GONE:
			continue
		var place := Transform3D(Basis(Vector3.UP, bird.yaw), bird.spot)
		if bird.act == Act.AIR or absf(bird.pitch) > 0.001 or absf(bird.roll) > 0.001:
			place.basis = place.basis * Basis(Vector3.RIGHT, -bird.pitch) * Basis(Vector3.BACK, bird.roll)
			place.origin += BODY - place.basis * BODY
		lot.set_instance_transform(shown, place)
		lot.set_instance_color(shown, Color(bird.open + bird.power, bird.beat, bird.step, bird.stride))
		lot.set_instance_custom_data(shown, Color(bird.peck, bird.push, bird.look, bird.tone))
		shown += 1
	lot.visible_instance_count = shown


func _make_lot() -> void:
	var model := MODEL.instantiate()
	var mesh := (model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	model.free()
	var material := ShaderMaterial.new()
	material.shader = SHADER
	_lot = MultiMeshInstance3D.new()
	_lot.multimesh = MultiMesh.new()
	_lot.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_lot.multimesh.use_colors = true
	_lot.multimesh.use_custom_data = true
	_lot.multimesh.mesh = mesh
	_lot.multimesh.instance_count = COUNT
	_lot.multimesh.visible_instance_count = 0
	_lot.material_override = material
	_lot.cast_shadow = _shadows()
	_lot.top_level = true  # as contas são no mundo
	_lot.visible = false
	add_child(_lot)


func _make_sounds() -> void:
	_takeoff_sound = AudioStreamPlayer3D.new()
	_takeoff_sound.name = "TakeoffSound"
	_takeoff_sound.stream = TAKEOFF_SOUND
	_takeoff_sound.bus = &"Ambiente"
	_takeoff_sound.volume_db = TAKEOFF_VOLUME_DB
	_takeoff_sound.unit_size = TAKEOFF_UNIT_SIZE
	_takeoff_sound.max_distance = TAKEOFF_MAX_DISTANCE
	_takeoff_sound.top_level = true
	add_child(_takeoff_sound)

	_coo_sound = AudioStreamPlayer3D.new()
	_coo_sound.name = "CooSound"
	_coo_sound.stream = COO_SOUNDS[0]
	_coo_sound.bus = &"Ambiente"
	_coo_sound.volume_db = COO_VOLUME_DB
	_coo_sound.unit_size = COO_UNIT_SIZE
	_coo_sound.max_distance = COO_MAX_DISTANCE
	_coo_sound.top_level = true
	add_child(_coo_sound)


## Mantém uma sequência própria para o áudio (derivada de rng.seed), sem consumir números da simulação.
func _sync_sound_rng() -> void:
	if not _sound_seeded or _sound_seed_source != rng.seed:
		_sound_seed_source = rng.seed
		_sound_rng.seed = rng.seed ^ 0x50494745
		_sound_seeded = true


func _on_took_off(at: Vector3) -> void:
	if _takeoff_sound == null or HubWindow.is_sleeping or not is_inside_tree() or get_tree().paused:
		return
	_sync_sound_rng()
	_takeoff_sound.global_position = at
	_takeoff_sound.pitch_scale = _sound_rng.randf_range(TAKEOFF_PITCH.x, TAKEOFF_PITCH.y)
	_takeoff_sound.play()


func _on_cooed(at: Vector3) -> void:
	if _coo_sound == null or _is_night or _night > 0.01 or HubWindow.is_sleeping \
			or not is_inside_tree() or get_tree().paused:
		return
	_sync_sound_rng()
	var index := _sound_rng.randi_range(0, COO_SOUNDS.size() - 1)
	if index == _last_coo and COO_SOUNDS.size() > 1:
		index = (index + _sound_rng.randi_range(1, COO_SOUNDS.size() - 1)) % COO_SOUNDS.size()
	_last_coo = index
	_coo_sound.stream = COO_SOUNDS[index]
	_coo_sound.global_position = at
	_coo_sound.pitch_scale = _sound_rng.randf_range(COO_PITCH.x, COO_PITCH.y)
	_coo_sound.play()


func _stop_sounds() -> void:
	if _takeoff_sound != null and _takeoff_sound.playing:
		_takeoff_sound.stop()
	if _coo_sound != null and _coo_sound.playing:
		_coo_sound.stop()


func _shadows() -> GeometryInstance3D.ShadowCastingSetting:
	return GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if _is_low else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


static func _ahead(bird: Bird) -> Vector3:
	return Vector3(sin(bird.yaw), 0.0, cos(bird.yaw))


static func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)


func _level(spot: Vector3) -> Vector3:
	return Vector3(spot.x, _middle.y, spot.z)


## A distância no chão.
static func _gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
