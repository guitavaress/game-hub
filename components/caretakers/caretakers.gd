class_name Caretakers
extends Node3D
## OS ROBOZINHOS QUE CUIDAM DE UM LUGAR (Fase 27.11): um para cada tipo de tarefa que o lugar tem.
## Vão de tarefa em tarefa, trabalham um pouco, param, olham o serviço e seguem. Existem sem
## download, sem amigos e sem chave.
##
##   var keepers := Caretakers.new()
##   keepers.setup(place, chores, pile)       # por onde se anda (FriendPlace), e o que há para fazer
##   add_child(keepers)
##   keepers.cheer(house.global_position)     # uma luz acendeu ali
##
## O LUGAR PUBLICA AS TAREFAS, e a peça decide. Ela não conhece vila, porta nem download. Lugar novo
## com tarefa nova: um tipo em Kind, a pose no CrewRobot e uma linha em ACTS.
##
## QUEM DÁ PASSAGEM SÃO ELES. O passo é a conta do FriendSteps, a mesma dos amigos: ninguém
## atravessa ninguém. Você e a equipe da luz não desviam deles, então eles saem da frente. Os amigos
## os veem como veem a equipe: pelo grupo do CrewRobot.
##
## LONGE DE VOCÊ NÃO HÁ NINGUÉM. Cada um só existe a até REACH metros: mais longe, some, e brota da
## neve numa tarefa mais perto. Sem nenhum à vista, nada roda por quadro: um relógio pergunta duas
## vezes por segundo se você voltou. Com o hub dormindo a árvore está em pausa, e o relógio também.

## Um punhado de milho acabou de cair neste ponto do chão (quem ouve são os pombos).
signal fed(at: Vector3)

## O que há para fazer num ponto: varrer neve ou folhas, limpar um lampião ou jogar milho.
enum Kind { SNOW, LAMP, LEAVES, CORN }

const ACTS: Dictionary[Kind, CrewRobot.Act] = {
	Kind.SNOW: CrewRobot.Act.SWEEP,
	Kind.LAMP: CrewRobot.Act.DUST,
	Kind.LEAVES: CrewRobot.Act.SWEEP,
	Kind.CORN: CrewRobot.Act.FEED,
}
const ROLES: Dictionary[Kind, CrewRobot.Role] = {
	Kind.SNOW: CrewRobot.Role.SWEEPER,
	Kind.LAMP: CrewRobot.Role.DUSTER,
	Kind.LEAVES: CrewRobot.Role.SWEEPER,
	Kind.CORN: CrewRobot.Role.FEEDER,
}

## Até onde eles existem (m), como a equipe da luz, e a folga para não piscar na divisa.
const REACH: float = 60.0
const REACH_LOW: float = 35.0
const REACH_SLACK: float = 1.15
## Ninguém brota da neve mais perto de você que isto (m), se houver outra tarefa.
const APPEAR_FROM: float = 18.0
const LOOK_INTERVAL: float = 0.25
const POLL_INTERVAL: float = 0.5

const PACE: float = 0.85
## Com você vindo para cima dele, ele se apressa.
const HURRY: float = 1.9
## Quanto trabalha em cada tarefa (s), e de quanto em quanto tempo para e olha o serviço.
const WORK: Vector2 = Vector2(15.0, 26.0)
const ADMIRE_EVERY: float = 9.0
const ADMIRE: float = 2.4
## Entre quantas tarefas ele escolhe, e a menor viagem que vale a pena (m).
const CHOICES: int = 4
const TRIP: float = 6.0
## O caminho fechou: tenta outra tarefa. Continuou preso: some na neve e brota em outra (s).
const GIVE_UP: float = 5.0
const TRY_AGAIN: float = 3.0
const LAST_RESORT: float = 14.0
## Quem trabalha sai da frente se você vai passar a menos disto dele (m), nos próximos segundos.
const YOUR_ROOM: float = 0.85
const YOUR_NEXT: float = 1.0
## Não deu tempo de sair: você passa a menos disto (m) dele em tão pouco tempo (s). Ele mergulha na neve.
const DIVE_ROOM: float = 0.45
const DIVE_NEXT: float = 0.35
## Quanto você é mais largo que um deles (m), como para os amigos.
const PLAYER_GIRTH: float = 0.16
## Mais rápido que isto (m/s), alguém foi levado a outro lugar, e não andou.
const TELEPORT: float = 15.0

## A festa: até onde a luz que acendeu os alcança (m), e o que fazem, um gesto por batida.
const CHEER_REACH: float = 26.0
const CHEER_SECONDS: float = 5.0
const CHEER_BEAT: float = 0.8
const CHEER: Array[CrewRobot.Gesture] = [CrewRobot.Gesture.HOP, CrewRobot.Gesture.HOP, CrewRobot.Gesture.SPIN,
		CrewRobot.Gesture.HOP, CrewRobot.Gesture.WAVE]

## O monte que a vassoura junta: o tamanho (m) e quanto leva para crescer e para sumir (s).
const PILE_SIZE: Vector3 = Vector3(0.34, 0.17, 0.26)
const PILE_FROM: float = 0.86
const PILE_GROWS: float = 14.0
const PILE_FADES: float = 7.0

const STEP_SOUNDS: Array[AudioStream] = [
	preload("res://assets/kenney/impact-sounds/footstep_snow_000.ogg"),
	preload("res://assets/kenney/impact-sounds/footstep_snow_002.ogg"),
	preload("res://assets/kenney/impact-sounds/footstep_snow_004.ogg"),
]
const STONE_STEP_SOUNDS: Array[AudioStream] = [
	preload("res://assets/kenney/impact-sounds/footstep_concrete_000.ogg"),
	preload("res://assets/kenney/impact-sounds/footstep_concrete_002.ogg"),
	preload("res://assets/kenney/impact-sounds/footstep_concrete_004.ogg"),
]
const SOUND_REACH: float = 12.0
## Os grãos de milho no chão: quantos, até que raio se espalham (m) e quanto duram (s).
const CORN_GRAINS: int = 24
const CORN_SPREAD: float = 0.52
const CORN_FADES: float = 11.0


## UMA TAREFA. "spot" é onde ele fica: a origem no chão, e o +Z para o serviço. "target" é o ponto
## que ele limpa (só o lampião usa).
class Chore extends RefCounted:
	var kind: Kind = Kind.SNOW
	var spot: Transform3D = Transform3D.IDENTITY
	var target: Vector3 = Vector3.INF

	static func create(chore_kind: Kind, chore_spot: Transform3D, chore_target: Vector3 = Vector3.INF) -> Chore:
		var chore := Chore.new()
		chore.kind = chore_kind
		chore.spot = chore_spot
		chore.target = chore_target
		return chore


class Keeper extends RefCounted:
	var kind: Kind = Kind.SNOW
	var robot: CrewRobot
	var walker: FriendSteps.Walker = FriendSteps.Walker.new()
	var voice: AudioStreamPlayer3D
	var chore: Chore
	var is_here: bool = false
	## Não teve jeito: está sumindo na neve.
	var is_leaving: bool = false
	var work_left: float = 0.0
	## Há quanto tempo comemora (negativo = ainda vai começar; INF = não comemora), e para onde.
	var cheering: float = INF
	var light: Vector3 = Vector3.ZERO
	var noticed: bool = false
	var notice_left: float = 0.0

	func is_working() -> bool:
		return walker.act == FriendSteps.Act.STILL


var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _place: FriendPlace
var _chores: Array[Chore] = []
var _keepers: Array[Keeper] = []
var _steps: FriendSteps = FriendSteps.new()
## Quem divide a rua com eles, para saber a velocidade de cada um.
var _others: Dictionary[Node3D, FriendSteps.Someone] = {}
var _you: FriendSteps.Someone = null
var _look_in: float = 0.0
var _poll: Timer
var _is_low: bool = false
var _has_snow: bool = true
var _pile: MeshInstance3D
var _pile_mesh: Mesh
var _pile_size: float = 0.0
var _puff: GPUParticles3D
var _corn: MeshInstance3D
var _corn_size: float = 0.0
var _corn_puff: GPUParticles3D
var _owed: float = 0.0


## Chame antes do add_child. "pile" é o monte de neve do lugar, de raio e altura 1.
func setup(place: FriendPlace, chores: Array[Chore], pile: Mesh) -> void:
	_place = place
	_chores = chores
	_pile_mesh = pile


func _ready() -> void:
	rng.randomize()
	_poll = Timer.new()
	_poll.wait_time = POLL_INTERVAL
	_poll.timeout.connect(_wake)
	add_child(_poll)
	AppConfig.settings_changed.connect(_on_settings_changed)
	_is_low = AppConfig.get_quality() == "leve"
	_bring_robots()
	_rest_or_run()


func _exit_tree() -> void:
	for keeper: Keeper in _keepers:
		keeper.voice.stop()


func _process(delta: float) -> void:
	# Em taxas muito altas (>120 FPS), 60 Hz de perto e 30 Hz além de 18 m mantêm o movimento suave
	# sem gastar CPU em todo quadro. Os testes continuam chamando advance(delta) direto.
	_owed += delta
	var step := 1.0 / 60.0
	var viewer := _viewer()
	if viewer.is_finite():
		var near := false
		for keeper: Keeper in _keepers:
			if keeper.is_here and keeper.robot.global_position.distance_squared_to(viewer) < 18.0 * 18.0:
				near = true
				break
		if not near:
			step = 1.0 / 30.0
	if _owed + delta * 0.5 < step:
		return
	advance(_owed)
	_owed = 0.0


## Uma luz acendeu aqui: quem está perto para o que faz e comemora.
func cheer(at: Vector3) -> void:
	for i: int in _keepers.size():
		var keeper := _keepers[i]
		if keeper.is_here and not keeper.is_leaving and keeper.robot.global_position.distance_to(at) < CHEER_REACH:
			keeper.cheering = -0.15 * i  # um pouco depois do outro
			keeper.light = at


## Anda o tempo deles (o _process chama; os testes também).
func advance(delta: float) -> void:
	_look_around(delta)  # antes de tudo: ninguém brota em cima de ninguém
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = LOOK_INTERVAL
		_look()
	var walkers: Array[FriendSteps.Walker] = []
	for keeper: Keeper in _keepers:
		if keeper.is_here and not keeper.is_leaving:
			_decide(keeper, delta)
			walkers.append(keeper.walker)
	_steps.advance(walkers, delta)
	for keeper: Keeper in _keepers:
		if keeper.is_here:
			_show(keeper, delta)
	_advance_pile(delta)


# --- Quem existe agora -----------------------------------------------------------------

## O relógio, com todos longe.
func _wake() -> void:
	_look_around(0.0)
	_look()


func _look() -> void:
	var viewer := _viewer()
	var reach := REACH_LOW if _is_low else REACH
	for keeper: Keeper in _keepers:
		if keeper.is_here and (viewer == Vector3.INF or keeper.robot.global_position.distance_to(viewer) > reach * REACH_SLACK):
			_leave(keeper)  # e só na próxima olhada aparece em outro lugar
		elif not keeper.is_here and viewer != Vector3.INF:
			_appear(keeper, viewer, reach)
	_rest_or_run()


## Sem ninguém à vista, só o relógio.
func _rest_or_run() -> void:
	var is_seen := _keepers.any(func(keeper: Keeper) -> bool: return keeper.is_here)
	set_process(is_seen)
	if is_seen:
		_poll.stop()
	elif _poll.is_stopped() and not _keepers.is_empty():
		_poll.start()


func _leave(keeper: Keeper) -> void:
	keeper.is_here = false
	keeper.is_leaving = false
	keeper.cheering = INF
	keeper.robot.buried = 1.0  # para quem divide a rua, ele não está mais nela
	keeper.robot.visible = false
	if _is_sweeper(keeper):
		_pile_size = 0.0
		_advance_pile(0.0)
	elif keeper.kind == Kind.CORN:
		_corn_size = 0.0
		_advance_corn(0.0)


## Brota da neve numa tarefa dele, já trabalhando: ao alcance de você, mas não em cima.
func _appear(keeper: Keeper, viewer: Vector3, reach: float) -> void:
	var near: Array[Chore] = _chores.filter(func(chore: Chore) -> bool:
			return chore.kind == keeper.kind and chore.spot.origin.distance_to(viewer) < reach * 0.95 \
					and _steps.is_clear(chore.spot.origin, keeper.walker))
	if near.is_empty():
		return
	var away := near.filter(func(chore: Chore) -> bool: return chore.spot.origin.distance_to(viewer) > APPEAR_FROM)
	keeper.chore = near[rng.randi_range(0, near.size() - 1)] if away.is_empty() else away[rng.randi_range(0, away.size() - 1)]
	keeper.is_here = true
	keeper.noticed = false
	keeper.work_left = rng.randf_range(WORK.x, WORK.y)
	keeper.walker.is_paused = false
	_steps.put(keeper.walker, keeper.chore.spot)
	keeper.robot.visible = true
	keeper.robot.rise_at(keeper.walker.spot, keeper.walker.yaw)
	_blow(keeper.walker.spot)


# --- O que cada um faz -------------------------------------------------------------------

func _decide(keeper: Keeper, delta: float) -> void:
	var walker := keeper.walker
	if keeper.cheering < CHEER_SECONDS:
		var beat := floori(keeper.cheering / CHEER_BEAT)
		keeper.cheering += delta
		var now := floori(keeper.cheering / CHEER_BEAT)
		if now != beat and now >= 0 and now < CHEER.size():
			keeper.robot.play(CHEER[now])
		if keeper.cheering >= CHEER_SECONDS:
			keeper.cheering = INF
			walker.yaw = keeper.robot.rotation.y  # ele se virou para a luz: sai daí
	if _is_in_your_way(walker.spot, DIVE_ROOM, DIVE_NEXT):
		keeper.is_leaving = true
		return
	walker.is_paused = keeper.cheering < INF
	walker.pace = HURRY if _is_in_your_way(walker.spot, YOUR_ROOM * 1.5) else PACE
	if walker.is_paused:
		return
	if keeper.is_working():
		keeper.work_left -= delta
		if (keeper.work_left <= 0.0 or _is_in_your_way(walker.spot, YOUR_ROOM)) and not _set_out(keeper):
			keeper.work_left = maxf(keeper.work_left, TRY_AGAIN)
	elif walker.stuck > LAST_RESORT:
		keeper.is_leaving = true
	elif walker.act == FriendSteps.Act.WALKING and walker.stuck > GIVE_UP \
			and fmod(walker.stuck, TRY_AGAIN) < delta:
		_set_out(keeper)


## Vai para outra tarefa dele, das mais perto. false = nenhuma tem caminho agora.
func _set_out(keeper: Keeper) -> bool:
	var from := keeper.walker.spot
	var others: Array[Chore] = _chores.filter(func(chore: Chore) -> bool:
			return chore.kind == keeper.kind and chore != keeper.chore and chore.spot.origin.distance_to(from) > TRIP \
					and _steps.is_clear(chore.spot.origin, keeper.walker))
	others.sort_custom(func(a: Chore, b: Chore) -> bool:
			return a.spot.origin.distance_squared_to(from) < b.spot.origin.distance_squared_to(from))
	others = others.slice(0, CHOICES)
	while not others.is_empty():
		var chore: Chore = others.pop_at(rng.randi_range(0, others.size() - 1))
		var route := _place.route(from, chore.spot.origin)
		if route != null and _steps.is_open(keeper.walker, route):
			keeper.chore = chore
			keeper.work_left = rng.randf_range(WORK.x, WORK.y)
			_steps.go(keeper.walker, route, chore.spot)
			return true
	return false


## Você está em cima dele, ou vai estar já, já?
func _is_in_your_way(spot: Vector3, room: float, next: float = YOUR_NEXT) -> bool:
	if _you == null or not FriendSteps._same_floor(spot, _you):
		return false
	return FriendSteps._flat(spot, Geometry3D.get_closest_point_to_segment(spot, _you.spot, _you.spot + _you.velocity * next)) < room


## Quem ocupa lugar: você, a equipe da luz, os amigos e eles mesmos.
func _look_around(delta: float) -> void:
	var before := _others
	_others = {}
	_steps.around.clear()
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	_you = _meet(player, before, delta, true) if player != null else null
	if _you != null:
		_you.girth = PLAYER_GIRTH
	for node: Node in get_tree().get_nodes_in_group(CrewRobot.GROUP):
		var robot := node as CrewRobot
		if robot.buried < 1.0 and not is_ancestor_of(robot):
			_meet(robot, before, delta, true)
	for node: Node in get_tree().get_nodes_in_group(FriendNpc.GROUP):
		if (node as FriendNpc).get_alpha() > 0.0:
			_meet(node as Node3D, before, delta, false).velocity = (node as FriendNpc).get_velocity()
	for node: Node in get_tree().get_nodes_in_group(Dog.GROUP):
		var dog := node as Dog
		if dog.visible:
			_meet(dog, before, delta, false).velocity = dog.get_velocity()
	for keeper: Keeper in _keepers:
		if keeper.is_here:
			_steps.around.append(keeper.walker)


## "firm" = não desvia deles: são eles que saem da frente.
func _meet(node: Node3D, before: Dictionary[Node3D, FriendSteps.Someone], delta: float, firm: bool) -> FriendSteps.Someone:
	var someone: FriendSteps.Someone = before.get(node)
	if someone == null:
		someone = FriendSteps.Someone.new()
		someone.is_firm = firm
		someone.spot = node.global_position
	someone.velocity = (node.global_position - someone.spot) / delta if delta > 0.0 else Vector3.ZERO
	if someone.velocity.length() > TELEPORT:
		someone.velocity = Vector3.ZERO
	someone.spot = node.global_position
	_others[node] = someone
	_steps.around.append(someone)
	return someone


## Os pés de quem olha: o jogador ou, sem ele, a câmera. Vector3.INF = ninguém.
func _viewer() -> Vector3:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player != null:
		return player.global_position
	var camera := get_viewport().get_camera_3d()
	return camera.global_position + Vector3.DOWN * LightCrew.EYE_HEIGHT if camera != null else Vector3.INF


# --- O que se vê ----------------------------------------------------------------------------

func _show(keeper: Keeper, delta: float) -> void:
	var robot := keeper.robot
	var is_cheering := keeper.cheering < INF
	var is_working := keeper.is_working() and not is_cheering
	var is_admiring := keeper.work_left < ADMIRE or fmod(keeper.work_left, ADMIRE_EVERY) < ADMIRE
	robot.act_as(CrewRobot.Act.STAND if not is_working else (CrewRobot.Act.ADMIRE if is_admiring else ACTS[keeper.kind]),
			keeper.chore.target)
	_notice(keeper, delta)
	if is_cheering:
		robot.gaze = keeper.light + Vector3.UP * 2.0
	elif keeper.notice_left > 0.0:
		robot.gaze = _you.spot + Vector3.UP * LightCrew.EYE_HEIGHT
	else:
		robot.gaze = keeper.chore.target if is_working and keeper.chore.target.is_finite() else Vector3.INF
	var yaw := keeper.walker.yaw
	if is_cheering:
		yaw = atan2(keeper.light.x - robot.global_position.x, keeper.light.z - robot.global_position.z)
	robot.lead(keeper.walker.spot, yaw, keeper.is_leaving, delta)
	if keeper.is_leaving and robot.buried >= 1.0:
		_blow(keeper.walker.spot)
		_leave(keeper)
	elif _is_sweeper(keeper) and is_working and not is_admiring:
		_pile.position = keeper.chore.spot * Vector3(0.0, 0.0, PILE_FROM)
		_pile_size = minf(_pile_size + delta / PILE_GROWS, 1.0)


## Quem chega perto ganha um olhar e um aceno, uma vez. Ele não para o que faz.
func _notice(keeper: Keeper, delta: float) -> void:
	keeper.notice_left -= delta
	var distance := keeper.robot.global_position.distance_to(_you.spot) if _you != null else INF
	if distance > LightCrew.NOTICE_FAR:
		keeper.noticed = false
	elif distance < LightCrew.NOTICE_NEAR and not keeper.noticed:
		keeper.noticed = true
		keeper.notice_left = LightCrew.NOTICE_SECONDS
		if not keeper.robot.is_playing() and keeper.cheering == INF:
			keeper.robot.play(CrewRobot.Gesture.WAVE)
	if distance == INF:
		keeper.notice_left = 0.0


## O monte cresce enquanto ele varre, e a rua o desmancha depois que ele vai embora.
func _advance_pile(delta: float) -> void:
	var sweeper: Keeper = _keepers.filter(_is_sweeper).front()
	if sweeper == null or not sweeper.is_working():
		_pile_size = maxf(_pile_size - delta / PILE_FADES, 0.0)
	_pile.visible = _pile_size > 0.02
	if _pile.visible:
		_pile.scale = PILE_SIZE * Vector3(sqrt(_pile_size), _pile_size, sqrt(_pile_size))
	_advance_corn(delta)


## Os grãos de milho ficam no chão enquanto os pombos comem, e vão sumindo aos poucos.
func _advance_corn(delta: float) -> void:
	if _corn == null:
		return
	var feeder: Keeper = _keepers.filter(func(keeper: Keeper) -> bool: return keeper.kind == Kind.CORN).front()
	var rate := CORN_FADES * (2.5 if feeder != null and feeder.is_here and feeder.is_working() else 1.0)
	_corn_size = maxf(_corn_size - delta / rate, 0.0)
	_corn.visible = _corn_size > 0.02
	if _corn.visible:
		var spread := 0.55 + 0.45 * sqrt(_corn_size)
		_corn.scale = Vector3(spread, 0.5 + 0.5 * _corn_size, spread)


static func _is_sweeper(keeper: Keeper) -> bool:
	return keeper.kind in [Kind.SNOW, Kind.LEAVES]


# --- As peças ----------------------------------------------------------------------------------

## Nascem com o lugar, escondidos: nada se cria com você andando.
func _bring_robots() -> void:
	_has_snow = not _chores.any(func(chore: Chore) -> bool: return chore.kind in [Kind.LEAVES, Kind.CORN])
	for kind: Kind in ACTS:
		if not _chores.any(func(chore: Chore) -> bool: return chore.kind == kind):
			continue
		var keeper := Keeper.new()
		keeper.kind = kind
		keeper.walker.rank = _keepers.size()
		keeper.robot = CrewRobot.create(ROLES[kind])
		add_child(keeper.robot)
		keeper.robot.visible = false
		keeper.robot.set_shadows(not _is_low)
		keeper.robot.stepped.connect(_on_stepped.bind(keeper))
		keeper.robot.brushed.connect(_on_brushed.bind(keeper))
		keeper.voice = AudioStreamPlayer3D.new()
		keeper.voice.bus = &"Efeitos"
		keeper.voice.unit_size = 5.0
		keeper.voice.max_distance = 35.0
		add_child(keeper.voice)
		_keepers.append(keeper)
	var puff_color := Color(0.93, 0.96, 1.0, 0.8) if _has_snow else Color(0.76, 0.54, 0.24, 0.75)
	_puff = LightCrew.particles(14, 0.7, puff_color, 0.11, Vector2(0.5, 1.3), 50.0, -3.0, false)
	add_child(_puff)
	_pile = MeshInstance3D.new()
	_pile.mesh = _pile_mesh
	_pile.visible = false
	_pile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pile)
	if _chores.any(func(chore: Chore) -> bool: return chore.kind == Kind.CORN):
		_corn = MeshInstance3D.new()
		_corn.name = "Corn"
		_corn.mesh = _corn_mesh()
		_corn.visible = false
		_corn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_corn)
		_corn_puff = LightCrew.particles(12, 0.55, Color(0.98, 0.80, 0.18, 0.95), 0.032, Vector2(2.6, 3.8), 22.0, -9.8, false)
		add_child(_corn_puff)


func _on_settings_changed(section: String, key: String) -> void:
	if section == "video" and key == "quality":
		_is_low = AppConfig.get_quality() == "leve"
		for keeper: Keeper in _keepers:
			keeper.robot.set_shadows(not _is_low)


## A vassoura chegou ao fim de uma passada, o espanador deu uma volta, ou um punhado de milho saiu da mão.
func _on_brushed(at: Vector3, keeper: Keeper) -> void:
	if _is_sweeper(keeper):
		_blow(at)
		_play(keeper, -17.0, rng.randf_range(0.7, 0.85))
	elif keeper.kind == Kind.CORN and keeper.chore != null and keeper.chore.target.is_finite():
		_toss_corn(at, keeper)


func _toss_corn(from_hand: Vector3, keeper: Keeper) -> void:
	var target := keeper.chore.target
	if _corn != null:
		_corn.position = target
		_corn_size = minf(_corn_size + 0.42, 1.0)
		_advance_corn(0.0)
	if not _is_low and _corn_puff != null:
		var way := (target - from_hand + Vector3.UP * 0.9).normalized()
		(_corn_puff.process_material as ParticleProcessMaterial).direction = way
		_corn_puff.global_position = from_hand
		_corn_puff.restart()
	_play(keeper, -20.0, rng.randf_range(1.5, 1.8))
	fed.emit(target)


func _on_stepped(landed: bool, keeper: Keeper) -> void:
	if landed and _has_snow:
		_blow(keeper.walker.spot)
	_play(keeper, -14.0 if landed else -24.0, rng.randf_range(1.35, 1.6))


func _play(keeper: Keeper, volume_db: float, pitch: float) -> void:
	if _you == null or _you.spot.distance_to(keeper.walker.spot) > SOUND_REACH:
		return
	var sounds := STEP_SOUNDS if _has_snow else STONE_STEP_SOUNDS
	LightCrew._play_voice(keeper.voice, sounds[rng.randi_range(0, sounds.size() - 1)], keeper.walker.spot, volume_db, pitch)


## Os grãos dourados espalhados numa roda no chão, numa malha só.
static func _corn_mesh() -> Mesh:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.96, 0.76, 0.14)
	material.roughness = 0.65
	var grain := BoxMesh.new()
	grain.size = Vector3(0.022, 0.014, 0.016)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(material)
	var maker := RandomNumberGenerator.new()
	maker.seed = 2811
	for i: int in CORN_GRAINS:
		var away := sqrt((i + 0.5) / CORN_GRAINS) * CORN_SPREAD
		var angle := i * 2.39996 + maker.randf_range(-0.2, 0.2)
		var place := Transform3D(Basis(Vector3.UP, maker.randf() * TAU),
				Vector3(cos(angle) * away, 0.008, sin(angle) * away))
		tool.append_from(grain, 0, place)
	return tool.commit()


## A neve que levanta. Na Leve, não.
func _blow(at: Vector3) -> void:
	if not _is_low:
		_puff.global_position = at + Vector3.UP * 0.05
		_puff.restart()
