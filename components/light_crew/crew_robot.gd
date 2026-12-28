class_name CrewRobot
extends Node3D
## UM ROBÔ DA EQUIPE DA LUZ (Fase 26.12): anda, sobe a escada, faz a pose pedida e
## olha para onde mandam. Quem decide o que ele faz é a LightCrew; ele não sabe de
## portal, de download nem de casa.
##
## Não há esqueleto nem animação gravada: cada peça do modelo tem a origem na junta
## (assets/models/light_crew/README.md), e aqui se escreve, a cada passo, o ângulo que
## ela deve ter. A pose de agora corre atrás da pose pedida: é isso que emenda um
## movimento no outro.
##
## Ele só anda quando alguém chama advance(delta): longe do jogador a equipe não chama,
## e ele não custa nada. Os testes adiantam o tempo do mesmo jeito.
##
## Onde ele está: no CAMINHO ("along" metros do começo) ou NA PORTA (solto, indo ao
## lugar que set_post pediu). Sem corpo de colisão: quem sai da frente é ele.

enum Role { CLIMBER, BULB, BOX }
enum Act { STAND, CARRY_LADDER, CARRY_BOX, HOLD_BULB, FIX, RUMMAGE, NAP, WAIT, SAD }
## Gestos curtos, por cima da pose.
enum Gesture { NONE, HOP, SPIN, WAVE, WOBBLE, DUCK, FLINCH, LOOK_BACK }

const MODEL: PackedScene = preload("res://assets/models/light_crew/robot.glb")
const SHOVEL: PackedScene = preload("res://assets/models/light_crew/shovel.glb")
const SCARF: PackedScene = preload("res://assets/models/light_crew/scarf.glb")
const BULB: PackedScene = preload("res://assets/models/light_crew/bulb.glb")
const HAT: PackedScene = preload("res://assets/models/light_crew/hat.glb")
const PARTS: Array[String] = ["body", "belly", "key", "head", "eyes", "arm_left", "arm_right", "forearm_left",
		"forearm_right", "hand_left", "hand_right", "leg_left", "leg_right", "foot_left", "foot_right"]

## Quem divide a rua com os robôs os acha por aqui (FriendCrowd).
const GROUP: StringName = &"crew_robot"

const WALK_SPEED: float = 1.0
const RUN_SPEED: float = 1.7
const ACCELERATION: float = 3.0
const CLIMB_SPEED: float = 0.5
const SLIDE_SPEED: float = 2.2
const TURN_SPEED: float = 6.0
## Quanto cada passo anda (a perna tem 15 cm) e quanto a perna abre (rad).
const STEP_LENGTH: float = 0.157
const LEG_SWING: float = 0.55
## A que distância da escada fica o corpo, e de quanto em quanto ela tem degrau (m).
const LADDER_GAP: float = 0.21
const RUNG_STEP: float = 0.16
## Ele brota da neve no começo do caminho e some nela no fim.
const BURIED_DEPTH: float = 0.95
const RISE_SECONDS: float = 0.45
## Até onde o pescoço gira (rad).
const NECK: Vector2 = Vector2(0.6, 1.2)
const BLOCKED_PATIENCE: float = 2.5
const TOSS_SECONDS: float = 0.95
const TOSS_HEIGHT: float = 0.7
const GESTURE_SECONDS: Dictionary[Gesture, float] = {Gesture.HOP: 0.62, Gesture.SPIN: 0.72, Gesture.WAVE: 1.6, Gesture.WOBBLE: 1.1,
		Gesture.DUCK: 0.9, Gesture.FLINCH: 0.5, Gesture.LOOK_BACK: 1.5}
const HOP_HEIGHT: float = 0.3

## As juntas de uma pose. Tudo em rad, menos o que diz (m).
enum { BODY_Y, PITCH, TWIST, ROLL, HEAD_X, HEAD_Y, HEAD_Z, ARM_LX, ARM_LZ, ELBOW_L, ARM_RX, ARM_RZ, ELBOW_R,
		LEG_L, LEG_R, LIFT_L, LIFT_R, EYES, JOINTS }

## Um pé tocou o chão, ou os dois, na queda de um pulo.
signal stepped(landed: bool)

var role: Role = Role.CLIMBER
## A altura da luz na barriga (0 a 1); ela sobe devagar até aqui.
var fill: float = 0.0
## Para onde ele olha (global). Vector3.INF = para a frente.
var gaze: Vector3 = Vector3.INF
## Está no caminho (e não na porta)?
var on_path: bool = true
## Onde ele está no caminho (m do começo).
var along: float = 0.0
## 1 = dentro da neve (não se vê), 0 = de pé nela.
var buried: float = 1.0
## Altura dos pés na escada (m ao longo dela).
var climbed: float = 0.0
## Na volta, ele não passa deste ponto do caminho (m): é a fila atrás de quem vai na
## frente. INF = espere ainda na porta; -INF = caminho livre.
var wait_along: float = -INF
## Para que lado ele se encosta no vizinho quando cochila (-1, 0 ou 1).
var lean_side: float = 0.0
## Na porta, ele não passa para trás deste plano (a parede).
var limit: Plane = Plane()

var body: Node3D
var _model: Node3D
var _belly: MeshInstance3D
var _bulb: Node3D
var _scarf_tail: Node3D
var _parts: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Vector3] = {}

var _path: Curve3D
var _lane: float = 0.0
## 1 = indo para a porta (ou nela), -1 = indo embora, 0 = parado no caminho.
var _course: int = 0
var _pace: float = WALK_SPEED

var _post: Vector3 = Vector3.ZERO
var _post_yaw: float = 0.0
var _act: Act = Act.STAND
var _rung: float = 0.0
## O pé da escada, a direção dela para cima e para fora da parede.
var _ladder: Transform3D = Transform3D.IDENTITY

var _yaw: float = 0.0
var _speed: float = 0.0
var _push: float = 0.0
var _stride: float = 0.0
var _clock: float = 0.0
var _pose: PackedFloat32Array = PackedFloat32Array()
var _gesture: Gesture = Gesture.NONE
var _gesture_time: float = 0.0
var _hop: float = 0.0
var _gaze_yaw: float = 0.0
var _gaze_pitch: float = 0.0
var _blink: float = 2.0
var _shown_fill: float = 0.0
var _wind: float = 0.0
## Há quanto tempo alguém parado no lugar dele o impede de chegar (s).
var _blocked: float = 0.0
## O gorro no ar: de 0 a 1, ou -1 na cabeça.
var _toss: float = -1.0
var _hat: Node3D
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func create(new_role: Role) -> CrewRobot:
	var robot := CrewRobot.new()
	robot.role = new_role
	return robot


func _ready() -> void:
	add_to_group(GROUP)
	_rng.seed = 26 + role
	# Cada um com o seu ritmo: três robôs respirando juntos parecem um só.
	_clock = role * 1.7
	_model = MODEL.instantiate() as Node3D
	add_child(_model)
	for part: String in PARTS:
		_parts[part] = _model.find_child(part, true, false) as Node3D
		_rest[part] = _parts[part].position
	body = _parts["body"]
	_belly = _parts["belly"] as MeshInstance3D
	match role:
		Role.CLIMBER:
			_wear(SHOVEL, body)
		Role.BULB:
			_scarf_tail = _wear(SCARF, body).find_child("scarf_tail", true, false) as Node3D
			_bulb = _wear(BULB, _parts["hand_right"])
		Role.BOX:
			_hat = _wear(HAT, _parts["head"])
	_pose.resize(JOINTS)
	_pose[EYES] = 1.0
	_apply_pose()


func _wear(scene: PackedScene, where: Node3D) -> Node3D:
	var thing := scene.instantiate() as Node3D
	where.add_child(thing)
	return thing


# --- As ordens ---------------------------------------------------------------

## O caminho desta ida (global), e quanto ele anda para o lado do meio (m).
func set_path(path: Curve3D, lane: float) -> void:
	_path = path
	_lane = lane


## Põe o robô na neve, no começo do caminho, "behind" metros atrás do primeiro.
func bury(behind: float) -> void:
	on_path = true
	along = -behind
	buried = 1.0
	climbed = 0.0
	_speed = 0.0
	_blocked = 0.0
	_toss = -1.0
	_gesture = Gesture.NONE
	global_position = _path_point(0.0)
	_yaw = _path_yaw(0.0)
	_place_model()


## O trabalho dele na porta: onde pisa, para onde vira e o que faz lá. "rung" é a
## altura na escada (m ao longo dela; 0 = no chão). Quem está no caminho vem por ele.
func set_post(at: Vector3, yaw: float, act: Act, rung: float = 0.0, pace: float = WALK_SPEED) -> void:
	_course = 1
	wait_along = -INF
	if not at.is_equal_approx(_post):
		_blocked = 0.0  # lugar novo, paciência nova
	_post = at
	_post_yaw = yaw
	_act = act
	_rung = rung
	_pace = pace


## Volta pelo caminho e some na neve do começo.
func go_home(pace: float, act: Act) -> void:
	_course = -1
	wait_along = -INF
	_pace = pace
	_act = act
	_rung = 0.0


## Para onde está, no caminho (na porta, use set_post).
func hold(act: Act) -> void:
	_course = 0
	_act = act


## A escada em que ele sobe: a origem no pé, o Y ao longo dela, o Z para fora da parede.
func set_ladder(ladder: Transform3D) -> void:
	_ladder = ladder


## Já está no lugar, virado, e na altura certa?
func is_settled() -> bool:
	if on_path:
		return false
	return absf(climbed - _rung) < 0.01 and (climbed > 0.0 or (_is_there(0.3) and _speed < 0.25
			and absf(wrapf(_post_yaw - _yaw, -PI, PI)) < 0.25))


## Chegou ao lugar? Se alguém está parado bem ali, vale o mais perto que deu: a equipe
## não pode ficar esperando para sempre o jogador sair.
func _is_there(slack: float) -> bool:
	return _flat_distance(_post) < slack or _blocked > BLOCKED_PATIENCE


## Já sumiu na neve, no começo do caminho?
func is_gone() -> bool:
	return on_path and buried >= 1.0 and along <= 0.0


## Pula direto para o lugar, já na pose (quem chega não vê ninguém correndo para lá).
func snap() -> void:
	on_path = false
	buried = 0.0
	climbed = _rung
	_speed = 0.0
	_push = 0.0
	_gesture = Gesture.NONE
	global_position = _post
	_yaw = _post_yaw
	_toss = -1.0
	_blocked = 0.0
	_shown_fill = fill
	_pose = _wanted_pose()
	_place_model()
	_apply_pose()


func play(gesture: Gesture) -> void:
	_gesture = gesture
	_gesture_time = 0.0


## Joga o gorro para cima e o apanha com a cabeça (só quem tem gorro).
func toss_hat() -> void:
	_toss = 0.0


func is_playing() -> bool:
	return _gesture != Gesture.NONE


func set_bulb_visible(on: bool) -> void:
	if _bulb != null:
		_bulb.visible = on


func set_shadows(on: bool) -> void:
	for node: Node in find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## O que a barriga mostra agora (0 a 1).
func shown_fill() -> float:
	return _shown_fill


# --- Um passo ----------------------------------------------------------------

## "avoid": de quem ele desvia, cada um com x, z e, no y, a distância que quer (m).
func advance(delta: float, avoid: PackedVector3Array) -> void:
	_clock += delta
	if on_path:
		_advance_on_path(delta, avoid)
	else:
		_advance_at_door(delta, avoid)
	_advance_gesture(delta)
	_advance_gaze(delta)
	_shown_fill = move_toward(_shown_fill, fill, delta * maxf(0.12, absf(fill - _shown_fill)))
	var wanted := _wanted_pose()
	var blend := 1.0 - exp(-13.0 * delta)
	for joint: int in JOINTS:
		_pose[joint] = lerpf(_pose[joint], wanted[joint], blend)
	_advance_blink(delta)
	# A corda das costas gira com o trabalho; no cochilo, quase para.
	_wind = fposmod(_wind + delta * (0.25 if _act == Act.NAP else (14.0 if _hop > 0.0 else 2.0)), TAU)
	_place_model()
	_apply_pose()


func _advance_on_path(delta: float, avoid: PackedVector3Array) -> void:
	var length := _path.get_baked_length()
	var goal := length if _course > 0 else maxf(minf(wait_along, along), 0.0)
	# Quem ainda não brotou espera a vez embaixo da neve.
	if along < 0.0 and _course > 0:
		along = minf(along + _pace * delta, 0.0)
		return
	if _course < 0 and along <= 0.05:
		along = 0.0
		_speed = 0.0
		buried = minf(buried + delta / RISE_SECONDS, 1.0)
		return
	if buried > 0.0 and _course > 0:
		buried = maxf(buried - delta / RISE_SECONDS, 0.0)
		return
	if buried >= 1.0:
		return  # mandaram parar antes de ele brotar
	buried = maxf(buried - delta / RISE_SECONDS, 0.0)
	var wanted := _pace if _course != 0 and not is_equal_approx(along, goal) else 0.0
	_speed = move_toward(_speed, wanted, ACCELERATION * delta)
	along = move_toward(along, goal, _speed * delta)
	_move_to(_path_point(along), _speed * 1.6, delta, avoid)
	if _speed > 0.05:
		_turn_to(_path_yaw(along) + (0.0 if _course >= 0 else PI), delta)
	if _course > 0 and along >= length - 0.01:
		on_path = false


func _advance_at_door(delta: float, avoid: PackedVector3Array) -> void:
	buried = maxf(buried - delta / RISE_SECONDS, 0.0)
	# Só o lugar para onde ele vai agora conta: na saída, ele sempre pode andar.
	_blocked = _blocked + delta if _course > 0 and _flat_distance(_post) < 1.5 and _is_taken(_post, avoid) else 0.0
	# Quem está na escada desce antes de qualquer outra coisa.
	if climbed > 0.0 or (_rung > 0.0 and _is_there(0.06)):
		var speed := SLIDE_SPEED if _rung < climbed and _pace > WALK_SPEED else CLIMB_SPEED
		var before := climbed
		climbed = move_toward(climbed, _rung, speed * delta)
		_speed = 0.0
		_turn_to(_yaw_of(-_ladder.basis.z), delta)
		if before > 0.0 and climbed == 0.0 and speed > CLIMB_SPEED:
			stepped.emit(true)
		return
	var target := _post
	if _course < 0:
		target = _path_point(_path.get_baked_length())
		if wait_along > _path.get_baked_length():
			target = global_position  # ainda não é a vez dele
		elif _flat_distance(target) < (1.2 if _is_taken(target, avoid) else 0.35):
			# (Com alguém parado bem na entrada do caminho, entra nele por onde der.)
			on_path = true
			along = _path.get_baked_length()
			return
	var left := _flat_distance(target)
	# Freia a tempo: a velocidade cai com o que falta.
	var wanted := minf(_pace, sqrt(2.0 * ACCELERATION * 0.6 * left)) if left > 0.03 and _blocked < BLOCKED_PATIENCE else 0.0
	_speed = move_toward(_speed, wanted, ACCELERATION * 1.6 * delta)
	if left > 0.12 and _blocked < BLOCKED_PATIENCE:
		var way := target - global_position
		_turn_to(atan2(way.x, way.z), delta)
	else:
		_turn_to(_post_yaw, delta)
	_move_to(target, _speed, delta, avoid)


## Vai em direção a "target", abrindo passagem para quem está perto.
func _move_to(target: Vector3, speed: float, delta: float, avoid: PackedVector3Array) -> void:
	var push := Vector3.ZERO
	for other: Vector3 in avoid:
		var away := Vector3(global_position.x - other.x, 0.0, global_position.z - other.z)
		var gap := away.length()
		if gap < other.y:
			# Bem em cima dele: qualquer lado serve, menos ficar.
			var side := away / gap if gap > 0.02 else Basis(Vector3.UP, _yaw).x
			# Também um pouco de lado, para ele dar a volta em quem está no meio.
			push += side.rotated(Vector3.UP, 0.8) * (other.y - gap)
	_push = push.length()
	var before := global_position
	var step := global_position.move_toward(target, speed * delta) + push * minf(delta * 9.0, 1.0)
	if not on_path:
		var behind := limit.distance_to(step)
		if behind < 0.0:
			step -= limit.normal * behind
	global_position = step
	_walk(Vector2(step.x - before.x, step.z - before.z).length())


## Os pés andam o quanto o corpo andou: o pé apoiado não escorrega.
func _walk(distance: float) -> void:
	var before := floori(_stride)
	_stride += distance / STEP_LENGTH
	if floori(_stride) != before:
		stepped.emit(false)


func _turn_to(yaw: float, delta: float) -> void:
	var left := wrapf(yaw - _yaw, -PI, PI)
	var turn := clampf(left * 9.0, -TURN_SPEED, TURN_SPEED) * delta
	turn = clampf(turn, -absf(left), absf(left))
	_yaw = wrapf(_yaw + turn, -PI, PI)
	if climbed <= 0.0:
		_walk(absf(turn) * 0.1)


func _advance_gesture(delta: float) -> void:
	_hop = 0.0
	if _toss >= 0.0:
		_toss += delta / TOSS_SECONDS
		if _toss >= 1.0:
			_toss = -1.0
	if _gesture == Gesture.NONE:
		return
	var length := GESTURE_SECONDS[_gesture]
	var before := _gesture_time / length
	_gesture_time += delta
	var now := _gesture_time / length
	if _gesture == Gesture.HOP or _gesture == Gesture.SPIN:
		# Agacha (antecipação), voa e amassa ao cair.
		var air := inverse_lerp(0.25, 0.8, now)
		if air > 0.0 and air < 1.0:
			_hop = HOP_HEIGHT * 4.0 * air * (1.0 - air)
		if before < 0.8 and now >= 0.8:
			stepped.emit(true)
	if now >= 1.0:
		_gesture = Gesture.NONE


func _advance_gaze(delta: float) -> void:
	var yaw := 0.0
	var pitch := 0.0
	if gaze != Vector3.INF:
		var eyes := global_position + Vector3.UP * (0.55 + climbed)
		var way := Basis(Vector3.UP, -_yaw) * (gaze - eyes)
		yaw = clampf(atan2(way.x, way.z), -NECK.y, NECK.y)
		# Atrás dele: não torce o pescoço até o fim, olha só de lado.
		if way.z < 0.0 and absf(way.x) < absf(way.z) * 0.5:
			yaw *= 0.5
		pitch = clampf(-atan2(way.y, Vector2(way.x, way.z).length()), -NECK.x, NECK.x)
	var blend := 1.0 - exp(-7.0 * delta)
	_gaze_yaw = lerpf(_gaze_yaw, yaw, blend)
	_gaze_pitch = lerpf(_gaze_pitch, pitch, blend)


func _advance_blink(delta: float) -> void:
	_blink -= delta
	if _blink < 0.0:
		_pose[EYES] = 0.08
		if _blink < -0.09:
			_blink = _rng.randf_range(1.6, 4.5)


# --- As poses ----------------------------------------------------------------

## A pose que ele deveria ter agora: a do que faz, o andar por cima e o gesto por último.
func _wanted_pose() -> PackedFloat32Array:
	var p := PackedFloat32Array()
	p.resize(JOINTS)
	p[EYES] = 1.0
	var breath := sin(_clock * 2.1)
	p[BODY_Y] = 0.004 * breath
	p[ARM_LZ] = 0.16 + 0.03 * breath
	p[ARM_RZ] = -p[ARM_LZ]
	p[ELBOW_L] = -0.25
	p[ELBOW_R] = -0.25
	p[HEAD_X] = _gaze_pitch
	p[HEAD_Y] = _gaze_yaw
	var moving := clampf(_speed / WALK_SPEED + _push * 4.0, 0.0, 1.3) if climbed <= 0.0 else 0.0
	_add_act(p, moving)
	if climbed > 0.0:
		_add_climb(p)
	elif moving > 0.02:
		_add_walk(p, moving)
	_add_gesture(p)
	return p


func _add_act(p: PackedFloat32Array, moving: float) -> void:
	match _act:
		Act.CARRY_LADDER:
			# O braço esquerdo passa entre os degraus e segura o pau de baixo.
			p[ARM_LX] = -0.5
			p[ARM_LZ] = 0.42
			p[ELBOW_L] = -0.7
			p[ROLL] = -0.05
		Act.CARRY_BOX:
			p[ARM_LX] = -0.75
			p[ARM_RX] = -0.75
			p[ARM_LZ] = -0.12
			p[ARM_RZ] = 0.12
			p[ELBOW_L] = -0.55
			p[ELBOW_R] = -0.55
			p[PITCH] = -0.09  # o peso da caixa puxa para a frente; ele compensa
		Act.HOLD_BULB:
			var lift := 1.0 - minf(moving, 1.0) * 0.55
			p[ARM_RX] = -2.15 * lift - 0.4 + 0.06 * sin(_clock * 1.3)
			p[ARM_RZ] = -0.22
			p[ELBOW_R] = -0.35
			p[ARM_LX] = -0.35 * lift
		Act.FIX:
			if climbed > 0.0:
				return  # quem está na escada tem a pose em _add_climb
		Act.RUMMAGE:
			if moving > 0.3:
				return
			# Curvado na caixa, um braço de cada vez; de vez em quando se levanta e olha.
			var look_up := smoothstep(0.75, 0.9, sin(_clock * 0.7))
			var dig := 1.0 - look_up
			p[PITCH] = 0.42 * dig
			p[BODY_Y] = -0.025 * dig
			p[HEAD_X] += 0.3 * dig
			p[ARM_LX] = -0.95 * dig + 0.35 * dig * sin(_clock * 7.0)
			p[ARM_RX] = -0.95 * dig - 0.35 * dig * sin(_clock * 7.0) - 1.3 * look_up
			p[ELBOW_L] = -0.35
			p[ELBOW_R] = -0.4 - 0.7 * look_up
			p[TWIST] = 0.07 * dig * sin(_clock * 7.0)
		Act.NAP:
			if moving > 0.3:
				return
			# Sentado: o corpo desce, as pernas vão para a frente, a cabeça cai aos poucos
			# e volta num susto.
			var doze := fposmod(_clock * 0.23, 1.0)
			var nod := smoothstep(0.0, 0.8, doze) * (1.0 - smoothstep(0.9, 0.96, doze))
			var snore := sin(_clock * 1.5)
			p[BODY_Y] = -0.105 + 0.006 * snore
			p[LEG_L] = -1.42
			p[LEG_R] = -1.42
			p[LIFT_L] = -0.095
			p[LIFT_R] = -0.095
			p[PITCH] = -0.06 + 0.10 * nod + 0.02 * snore
			p[ROLL] = 0.10 * lean_side
			p[HEAD_X] = 0.10 + 0.34 * nod
			p[HEAD_Y] = 0.0
			p[HEAD_Z] = 0.16 * lean_side
			p[ARM_LX] = -0.55
			p[ARM_RX] = -0.55
			p[ELBOW_L] = -0.45
			p[ELBOW_R] = -0.45
			p[EYES] = 0.07
		Act.WAIT:
			# Prendendo a respiração: na ponta dos pés, as mãos juntas.
			p[BODY_Y] = 0.02 + 0.004 * sin(_clock * 18.0)
			p[PITCH] = 0.07
			p[ARM_LX] = -1.0
			p[ARM_RX] = -1.0
			p[ARM_LZ] = -0.3
			p[ARM_RZ] = 0.3
			p[ELBOW_L] = -1.1
			p[ELBOW_R] = -1.1
		Act.SAD:
			p[HEAD_X] = 0.38
			p[PITCH] = 0.08
			p[EYES] = 0.55


func _add_climb(p: PackedFloat32Array) -> void:
	var at_top := absf(climbed - _rung) < 0.01
	if at_top and _act == Act.FIX:
		# As duas mãos no lampião: torce, para, confere de lado, torce de novo.
		var turn := sin(_clock * 5.0) * smoothstep(-0.2, 0.3, sin(_clock * 0.9))
		p[ARM_LX] = -2.85 + 0.16 * turn
		p[ARM_RX] = -2.85 - 0.16 * turn
		p[ARM_LZ] = -0.12
		p[ARM_RZ] = 0.12
		p[ELBOW_L] = -0.25 - 0.2 * turn
		p[ELBOW_R] = -0.25 + 0.2 * turn
		p[TWIST] = 0.10 * turn
		p[ROLL] = 0.05 * sin(_clock * 0.9)
		p[HEAD_Z] = 0.18 * sin(_clock * 0.9)
		return
	# Subindo ou descendo: mão e pé trocados, um degrau por passo.
	var phase := climbed / RUNG_STEP * PI
	p[ARM_LX] = -2.1 - 0.45 * sin(phase)
	p[ARM_RX] = -2.1 + 0.45 * sin(phase)
	p[ELBOW_L] = -0.5
	p[ELBOW_R] = -0.5
	p[LIFT_L] = 0.035 * maxf(-sin(phase), 0.0)
	p[LIFT_R] = 0.035 * maxf(sin(phase), 0.0)
	p[ROLL] = 0.09 * sin(phase)


func _add_walk(p: PackedFloat32Array, moving: float) -> void:
	var phase := _stride * PI
	var swing := LEG_SWING * minf(moving, 1.0)
	p[LEG_L] = swing * sin(phase)
	p[LEG_R] = -swing * sin(phase)
	# Sobe o pé que vai para a frente.
	p[LIFT_L] = 0.032 * maxf(-cos(phase), 0.0) * moving
	p[LIFT_R] = 0.032 * maxf(cos(phase), 0.0) * moving
	p[BODY_Y] += 0.016 * absf(cos(phase)) * moving
	p[ROLL] += 0.075 * cos(phase) * moving
	p[TWIST] += 0.08 * sin(phase) * moving
	p[PITCH] += 0.05 * moving
	if _act == Act.STAND or _act == Act.SAD or _act == Act.RUMMAGE or _act == Act.NAP or _act == Act.FIX:
		p[ARM_LX] = -0.6 * sin(phase) * moving
		p[ARM_RX] = 0.6 * sin(phase) * moving
		p[ELBOW_L] = -0.5
		p[ELBOW_R] = -0.5


func _add_gesture(p: PackedFloat32Array) -> void:
	if _gesture == Gesture.NONE:
		return
	var t := _gesture_time / GESTURE_SECONDS[_gesture]
	var there := sin(PI * clampf(t, 0.0, 1.0))
	match _gesture:
		Gesture.HOP, Gesture.SPIN:
			if t < 0.25 or t > 0.8:
				p[BODY_Y] = -0.05
				p[ARM_LX] = 0.7
				p[ARM_RX] = 0.7
			else:
				p[ARM_LX] = -2.9
				p[ARM_RX] = -2.9
				p[ARM_LZ] = 0.35
				p[ARM_RZ] = -0.35
				p[LIFT_L] = 0.03
				p[LIFT_R] = 0.03
				p[HEAD_X] = -0.3
			p[EYES] = 0.4
		Gesture.WAVE:
			p[ARM_LX] = lerpf(p[ARM_LX], -2.6, there)
			p[ARM_LZ] = lerpf(p[ARM_LZ], 0.5 + 0.4 * sin(_gesture_time * 15.0), there)
			p[HEAD_Z] = 0.15 * there
		Gesture.WOBBLE:
			# Quase caiu: o corpo balança, e um braço procura o ar.
			var shake := sin(_gesture_time * 17.0) * (1.0 - t)
			p[ROLL] = 0.32 * shake
			p[ARM_LX] = -1.6
			p[ARM_LZ] = 1.2 + 0.7 * shake
			p[ARM_RX] = -1.9
			p[ARM_RZ] = -0.1
			p[EYES] = 1.25
		Gesture.DUCK:
			p[BODY_Y] = -0.05 * there
			p[PITCH] = 0.55 * there
			p[HEAD_X] = 0.5 * there
			p[ARM_LX] = -2.3 * there
			p[EYES] = 0.2
		Gesture.LOOK_BACK:
			# O corpo inteiro vira, e o que ele leva no ombro vira junto.
			p[TWIST] = 0.8 * there
			p[HEAD_Y] = 0.9 * there
		Gesture.FLINCH:
			p[BODY_Y] = 0.03 * there
			p[PITCH] = -0.22 * there
			p[ARM_LZ] = 0.9 * there
			p[ARM_RZ] = -0.9 * there
			p[EYES] = 1.25


# --- Do número ao nó ---------------------------------------------------------

func _place_model() -> void:
	rotation = Vector3(0.0, _yaw, 0.0)
	var squash := 0.0
	var spin := 0.0
	if _gesture == Gesture.HOP or _gesture == Gesture.SPIN:
		var t := _gesture_time / GESTURE_SECONDS[_gesture]
		squash = -0.10 * sin(PI * clampf(t / 0.25, 0.0, 1.0)) + 0.08 * sin(PI * clampf(inverse_lerp(0.25, 0.8, t), 0.0, 1.0)) \
				- 0.14 * sin(PI * clampf(inverse_lerp(0.8, 1.0, t), 0.0, 1.0))
		if _gesture == Gesture.SPIN:
			spin = TAU * smoothstep(0.25, 0.8, t)
	# Sai da neve passando um pouco do ponto, e volta.
	var rise := 1.0 - buried
	var pop := rise + 0.22 * sin(PI * rise) * rise
	_model.scale = Vector3(1.0 - squash * 0.5, 1.0 + squash, 1.0 - squash * 0.5)
	_model.position = Vector3(0.0, _hop - BURIED_DEPTH * (1.0 - pop), 0.0)
	_model.rotation = Vector3(0.0, spin, 0.0)
	if climbed > 0.0:
		# Em pé no degrau, encostado: o corpo acompanha a inclinação da escada.
		var foot := _ladder * Vector3(0.0, climbed, LADDER_GAP)
		var lean := minf(climbed / 0.3, 1.0)
		_model.global_position = global_position.lerp(foot, lean)
		_model.rotation.x = _ladder.basis.y.angle_to(Vector3.UP) * lean
	_model.visible = buried < 1.0


func _apply_pose() -> void:
	_parts["body"].position = _rest["body"] + Vector3(0.0, _pose[BODY_Y], 0.0)
	_parts["body"].rotation = Vector3(_pose[PITCH], _pose[TWIST], _pose[ROLL])
	_parts["head"].rotation = Vector3(_pose[HEAD_X], _pose[HEAD_Y], _pose[HEAD_Z])
	_parts["eyes"].scale.y = _pose[EYES]
	_parts["arm_left"].rotation = Vector3(_pose[ARM_LX], 0.0, _pose[ARM_LZ])
	_parts["arm_right"].rotation = Vector3(_pose[ARM_RX], 0.0, _pose[ARM_RZ])
	_parts["forearm_left"].rotation.x = _pose[ELBOW_L]
	_parts["forearm_right"].rotation.x = _pose[ELBOW_R]
	for side: int in 2:
		var suffix := "left" if side == 0 else "right"
		var leg: Node3D = _parts["leg_" + suffix]
		leg.position = _rest["leg_" + suffix] + Vector3(0.0, _pose[LIFT_L + side], 0.0)
		leg.rotation.x = _pose[LEG_L + side]
		# A sola fica paralela ao chão, menos sentado.
		_parts["foot_" + suffix].rotation.x = -_pose[LEG_L + side] * (0.7 if absf(_pose[LEG_L + side]) < 0.8 else 0.1)
	_parts["key"].rotation.z = _wind
	if _hat != null:
		var air := maxf(_toss, 0.0)
		_hat.position.y = TOSS_HEIGHT * 4.0 * air * (1.0 - air)
		_hat.rotation = Vector3(0.0, air * TAU * 2.0, 0.0)
	if _scarf_tail != null:
		_scarf_tail.rotation = Vector3(-0.35 * minf(_speed, 1.5) - 0.05 * sin(_clock * 2.6), 0.0, 0.08 * sin(_clock * 1.9))
	_belly.set_instance_shader_parameter("fill", _shown_fill)


# --- Contas ------------------------------------------------------------------

func _path_point(at: float) -> Vector3:
	var point := _path.sample_baked(at)
	var side := Basis(Vector3.UP, _path_yaw(at)).x
	return point + side * _lane


func _path_yaw(at: float) -> float:
	var length := _path.get_baked_length()
	var from := clampf(at - 0.3, 0.0, length)
	return _yaw_of(_path.sample_baked(minf(from + 0.6, length)) - _path.sample_baked(maxf(minf(from, length - 0.6), 0.0)))


static func _yaw_of(way: Vector3) -> float:
	return atan2(way.x, way.z)


## Alguém está em cima deste lugar?
static func _is_taken(place: Vector3, avoid: PackedVector3Array) -> bool:
	for other: Vector3 in avoid:
		if Vector2(place.x - other.x, place.z - other.z).length() < other.y:
			return true
	return false


func _flat_distance(to: Vector3) -> float:
	return Vector2(to.x - global_position.x, to.z - global_position.z).length()
