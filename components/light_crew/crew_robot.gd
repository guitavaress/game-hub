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
##
## Ou LEVADO por outro (27.11): quem cuida de um lugar faz a própria conta do passo, e chama
## act_as() e lead(delta) no lugar de tudo isso. Ele só acompanha, com a vassoura ou o espanador.

## Os três primeiros são os da equipe da luz; os outros, os que cuidam de um lugar (Caretakers).
enum Role { CLIMBER, BULB, BOX, SWEEPER, DUSTER, FEEDER }
enum Act { STAND, CARRY_LADDER, CARRY_BOX, HOLD_BULB, FIX, RUMMAGE, NAP, WAIT, SAD, SWEEP, DUST, FEED, ADMIRE }
## Gestos curtos, por cima da pose.
enum Gesture { NONE, HOP, SPIN, WAVE, WOBBLE, DUCK, FLINCH, LOOK_BACK }

const MODEL: PackedScene = preload("res://assets/models/light_crew/robot.glb")
const SHOVEL: PackedScene = preload("res://assets/models/light_crew/shovel.glb")
const SCARF: PackedScene = preload("res://assets/models/light_crew/scarf.glb")
const BULB: PackedScene = preload("res://assets/models/light_crew/bulb.glb")
const HAT: PackedScene = preload("res://assets/models/light_crew/hat.glb")
const WOOD: Material = preload("res://assets/models/light_crew/wood_material.tres")
const WOOL: Material = preload("res://assets/models/light_crew/wool_material.tres")
const BRASS: Material = preload("res://assets/models/light_crew/brass_material.tres")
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
## Até que parte da distância que ele quer dos outros um passo o leva: dali só o empurrão mexe nele.
const CLOSEST: float = 0.8
const TOSS_SECONDS: float = 0.95
const TOSS_HEIGHT: float = 0.7
const GESTURE_SECONDS: Dictionary[Gesture, float] = {Gesture.HOP: 0.62, Gesture.SPIN: 0.72, Gesture.WAVE: 1.6, Gesture.WOBBLE: 1.1,
		Gesture.DUCK: 0.9, Gesture.FLINCH: 0.5, Gesture.LOOK_BACK: 1.5}
const HOP_HEIGHT: float = 0.3
## A vassoura e o espanador, no espaço do modelo (m): por onde o cabo passa na frente da barriga, a
## que altura cada mão o segura (direita e esquerda), e o comprimento do cabo.
const BROOM_GRIP: Vector3 = Vector3(-0.04, 0.46, 0.27)
const BROOM_HANDS: Vector2 = Vector2(0.48, 0.35)
const BROOM_LENGTH: float = 0.62
const DUSTER_GRIP: Vector3 = Vector3(-0.05, 0.55, 0.24)
const DUSTER_HANDS: Vector2 = Vector2(0.47, 0.60)
const DUSTER_LENGTH: float = 2.1
## Andando, só a direita o segura, a esta altura (m).
const CARRY_HAND: float = 0.40
## Onde a vassoura começa e acaba cada passada (x, z), e quantas passadas e voltas por segundo.
const BROOM_FROM: Vector2 = Vector2(-0.26, 0.36)
const BROOM_TO: Vector2 = Vector2(0.14, 0.66)
const BROOM_RATE: float = 0.75
const DUSTER_RATE: float = 0.55
const FEED_RATE: float = 0.42
const DUSTER_CIRCLE: Vector2 = Vector2(0.13, 0.17)
## O braço e o antebraço, e quanto o ombro cede para a mão chegar ao cabo (m).
const ARM: Vector2 = Vector2(0.130, 0.135)
const SHRUG: float = 0.07

## As juntas de uma pose. Tudo em rad, menos o que diz (m).
enum { BODY_Y, PITCH, TWIST, ROLL, HEAD_X, HEAD_Y, HEAD_Z, ARM_LX, ARM_LZ, ELBOW_L, ARM_RX, ARM_RZ, ELBOW_R,
		LEG_L, LEG_R, LIFT_L, LIFT_R, EYES, JOINTS }

## Um pé tocou o chão, ou os dois, na queda de um pulo.
signal stepped(landed: bool)
## Acabou uma passada da vassoura, ou uma volta do espanador, neste ponto (global).
signal brushed(at: Vector3)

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
var _bag: Node3D
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## A vassoura ou o espanador: a origem é a ponta que limpa, e o +Y vai para a outra ponta do cabo.
var _tool: Node3D
var _tool_at: Transform3D = Transform3D.IDENTITY
## Quanto a mão esquerda também segura o cabo (0 a 1), e o que ele limpa (global).
var _both_hands: float = 0.0
var _work_at: Vector3 = Vector3.INF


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
		Role.SWEEPER, Role.DUSTER:
			_tool = _make_tool()
			_model.add_child(_tool)
			_tool_at = _wanted_tool()
		Role.FEEDER:
			_bag = _make_bag()
			body.add_child(_bag)
	_pose.resize(JOINTS)
	_pose[EYES] = 1.0
	_apply_pose()


## O cabo é a madeira da escada; a palha e a pluma, a lã do cachecol, com outra cor.
func _make_tool() -> Node3D:
	var made := Node3D.new()
	made.name = "Tool"
	var is_broom := role == Role.SWEEPER
	var length := BROOM_LENGTH if is_broom else DUSTER_LENGTH
	var pole := CylinderMesh.new()
	pole.height = length
	pole.top_radius = 0.013
	pole.bottom_radius = 0.013
	pole.radial_segments = 8
	pole.rings = 1
	_add_piece(made, pole, WOOD, length / 2.0)
	var straw := WOOL.duplicate() as StandardMaterial3D
	if is_broom:
		straw.albedo_color = Color(0.86, 0.62, 0.26)
		var brush := CylinderMesh.new()
		brush.height = 0.17
		brush.top_radius = 0.035
		brush.bottom_radius = 0.1
		brush.radial_segments = 14
		brush.rings = 1
		_add_piece(made, brush, straw, 0.085).scale.z = 0.55
		var band := CylinderMesh.new()
		band.height = 0.03
		band.top_radius = 0.032
		band.bottom_radius = 0.042
		band.radial_segments = 14
		_add_piece(made, band, BRASS, 0.175).scale.z = 0.62
	else:
		straw.albedo_color = Color(0.93, 0.36, 0.22)
		# A pluma: gomos que se encostam, da ponta para o cabo.
		for i: int in 4:
			var tuft := SphereMesh.new()
			tuft.radius = [0.06, 0.085, 0.07, 0.042][i]
			tuft.height = tuft.radius * 2.0
			tuft.radial_segments = 12
			tuft.rings = 6
			_add_piece(made, tuft, straw, [0.0, 0.055, 0.125, 0.185][i])
	return made


## O saquinho de milho preso à cintura esquerda, com a boca aberta e grãos dourados aparecendo.
func _make_bag() -> Node3D:
	var made := Node3D.new()
	made.name = "Bag"
	made.position = Vector3(0.16, 0.11, 0.16)
	made.rotation = Vector3(0.10, 0.0, -0.12)
	var sack_cloth := WOOL.duplicate() as StandardMaterial3D
	sack_cloth.albedo_color = Color(0.74, 0.56, 0.34)
	var pouch := SphereMesh.new()
	pouch.radius = 0.068
	pouch.height = 0.135
	pouch.radial_segments = 12
	pouch.rings = 6
	_add_piece(made, pouch, sack_cloth, -0.02)
	var collar := CylinderMesh.new()
	collar.top_radius = 0.056
	collar.bottom_radius = 0.048
	collar.height = 0.028
	collar.radial_segments = 12
	collar.rings = 1
	_add_piece(made, collar, sack_cloth, 0.045)
	var ring := CylinderMesh.new()
	ring.top_radius = 0.053
	ring.bottom_radius = 0.053
	ring.height = 0.012
	ring.radial_segments = 12
	ring.rings = 1
	_add_piece(made, ring, BRASS, 0.033)
	var corn_fill := WOOL.duplicate() as StandardMaterial3D
	corn_fill.albedo_color = Color(0.96, 0.78, 0.16)
	var grains := SphereMesh.new()
	grains.radius = 0.044
	grains.height = 0.032
	grains.radial_segments = 10
	grains.rings = 4
	_add_piece(made, grains, corn_fill, 0.050)
	return made


static func _add_piece(to: Node3D, mesh: Mesh, material: Material, along: float) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	piece.position.y = along
	to.add_child(piece)
	return piece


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


## Brota da neve aqui, levado por outro.
func rise_at(at: Vector3, yaw: float) -> void:
	buried = 1.0
	_speed = 0.0
	_gesture = Gesture.NONE
	global_position = at
	_yaw = yaw
	_place_model()


## O que faz enquanto é levado, e o ponto em que trabalha (global; INF = nenhum).
func act_as(act: Act, work_at: Vector3 = Vector3.INF) -> void:
	_act = act
	_work_at = work_at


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
	# Só as peças maiores da silhueta projetam sombra (corpo, cabeça, braços e pernas), evitando
	# dezenas de desenhos de sombra por robô nos lampiões da praça (Fase 28.14).
	const SHADOW_PARTS: Array[String] = ["body", "head", "arm_left", "arm_right", "leg_left", "leg_right"]
	for node: Node in find_children("*", "GeometryInstance3D", true, false):
		var cast := on and String(node.name) in SHADOW_PARTS
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast \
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
	_advance_body(delta)


## O outro jeito de adiantar: "at" e "yaw" vêm de quem o leva. "sinks" = some na neve ali mesmo.
func lead(at: Vector3, yaw: float, sinks: bool, delta: float) -> void:
	var strokes := _clock * _rate()
	_clock += delta
	buried = move_toward(buried, 1.0 if sinks else 0.0, delta / RISE_SECONDS)
	var walked := _flat_distance(at)
	_speed = move_toward(_speed, walked / delta, ACCELERATION * 2.0 * delta)
	global_position = at
	_walk(walked)
	_turn_to(yaw, delta)
	_advance_body(delta)
	if _act in [Act.SWEEP, Act.DUST] and floori(strokes) != floori(_clock * _rate()):
		brushed.emit(_tool.global_position)
	elif _act == Act.FEED and floori(strokes + 0.35) != floori(_clock * _rate() + 0.35):
		brushed.emit(_parts["hand_right"].global_position)


## A parte que não depende de quem decide aonde ele vai.
func _advance_body(delta: float) -> void:
	_advance_gesture(delta)
	_advance_gaze(delta)
	_shown_fill = move_toward(_shown_fill, fill, delta * maxf(0.12, absf(fill - _shown_fill)))
	var wanted := _wanted_pose()
	var blend := 1.0 - exp(-13.0 * delta)
	for joint: int in JOINTS:
		_pose[joint] = lerpf(_pose[joint], wanted[joint], blend)
	if _tool != null:
		_tool_at = _tool_at.interpolate_with(_wanted_tool(), blend)
		_both_hands = lerpf(_both_hands, 1.0 if _act in [Act.SWEEP, Act.DUST] and _gesture == Gesture.NONE else 0.0, blend)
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
	var walk := global_position.move_toward(target, speed * delta) - global_position
	for other: Vector3 in avoid:
		var away := Vector3(global_position.x - other.x, 0.0, global_position.z - other.z)
		var gap := away.length()
		if gap < other.y:
			# Bem em cima dele: qualquer lado serve, menos ficar.
			var side := away / gap if gap > 0.02 else Basis(Vector3.UP, _yaw).x
			# Também um pouco de lado, o do lugar aonde ele vai, para dar a volta em quem está no meio.
			push += side.rotated(Vector3.UP, 0.8 if side.cross(target - global_position).y >= 0.0 else -0.8) * (other.y - gap)
			# O passo para antes de encostar: correndo, ele venceria o empurrão.
			walk -= side * minf(walk.dot(side) + maxf(gap - other.y * CLOSEST, 0.0), 0.0)
	_push = push.length()
	var before := global_position
	var step := global_position + walk + push * minf(delta * 12.0, 1.0)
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
		Act.SWEEP:
			# O corpo vai com a vassoura, e a cabeça olha para o chão que ela limpa.
			var stroke := sin(_clock * BROOM_RATE * TAU)
			p[PITCH] = 0.10 + 0.06 * stroke
			p[TWIST] = -0.10 + 0.20 * stroke
			p[ROLL] = 0.04 * stroke
			p[HEAD_X] += 0.30
			p[HEAD_Y] += 0.12 * stroke
		Act.DUST:
			# Na ponta dos pés, acompanhando a volta do espanador lá em cima.
			var turn := _clock * DUSTER_RATE * TAU
			p[BODY_Y] = 0.018 + 0.008 * sin(turn * 2.0)
			p[PITCH] = -0.08
			p[ROLL] = 0.05 * sin(turn)
			p[TWIST] = 0.06 * cos(turn)
		Act.FEED:
			# Pega um punhado no saquinho da cintura, prepara e espalha o milho à frente.
			var cycle := fposmod(_clock * FEED_RATE, 1.0)
			var scoop := smoothstep(0.0, 0.18, cycle) * (1.0 - smoothstep(0.28, 0.44, cycle))
			var wind := smoothstep(0.32, 0.50, cycle) * (1.0 - smoothstep(0.52, 0.64, cycle))
			var toss := smoothstep(0.50, 0.66, cycle) * (1.0 - smoothstep(0.76, 0.96, cycle))
			p[ARM_LX] = -0.58 - 0.14 * scoop
			p[ARM_LZ] = -0.18
			p[ELBOW_L] = -0.68
			p[ARM_RX] = -0.25 - 0.45 * scoop + 0.42 * wind - 1.15 * toss
			p[ARM_RZ] = -0.16 + 0.64 * scoop - 0.24 * wind + 0.06 * toss
			p[ELBOW_R] = -0.35 - 0.55 * scoop - 0.20 * wind + 0.18 * toss
			p[BODY_Y] = -0.014 * (scoop + wind) + 0.020 * toss
			p[PITCH] = 0.12 * scoop - 0.07 * wind + 0.14 * toss
			p[TWIST] = 0.20 * scoop - 0.24 * wind + 0.18 * toss
			p[HEAD_X] += 0.24 * scoop - 0.06 * toss
			p[HEAD_Y] += 0.18 * scoop
		Act.ADMIRE:
			# Mão na cintura, a cabeça de um lado para o outro: ficou bom?
			var look := sin(_clock * 2.4)
			p[ARM_LX] = 0.25
			p[ARM_LZ] = 0.75
			p[ELBOW_L] = -1.7
			p[HEAD_Z] = 0.2 * look
			p[HEAD_X] += 0.10
			p[PITCH] = -0.05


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
	if _act == Act.STAND or _act == Act.ADMIRE or _act == Act.SWEEP or _act == Act.DUST or _act == Act.FEED or _act == Act.SAD or _act == Act.RUMMAGE or _act == Act.NAP or _act == Act.FIX:
		p[ARM_LX] = -0.52 if role == Role.FEEDER else -0.6 * sin(phase) * moving
		if role == Role.FEEDER:
			p[ARM_LZ] = -0.16
		p[ARM_RX] = 0.6 * sin(phase) * moving
		p[ELBOW_L] = -0.62 if role == Role.FEEDER else -0.5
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


# --- A vassoura e o espanador -------------------------------------------------

func _rate() -> float:
	if role == Role.SWEEPER:
		return BROOM_RATE
	return FEED_RATE if role == Role.FEEDER else DUSTER_RATE


## Onde a ferramenta deveria estar agora, no espaço do modelo. Trabalhando, a ponta vai aonde é
## preciso e o cabo passa pelas mãos; senão, ela vai em pé, na mão direita.
func _wanted_tool() -> Transform3D:
	var turn := _clock * _rate() * TAU
	if _act == Act.SWEEP:
		var share := 0.5 + 0.5 * sin(turn)
		var spot := BROOM_FROM.lerp(BROOM_TO, share)
		# Na volta, a palha sai do chão.
		var tip := Vector3(spot.x, 0.06 * maxf(-cos(turn), 0.0), spot.y)
		return _tool_from(tip, BROOM_GRIP - tip)
	if _act == Act.DUST and _work_at.is_finite():
		var around := Vector3(DUSTER_CIRCLE.x * cos(turn), DUSTER_CIRCLE.y * sin(turn), 0.0)
		var tip := global_transform.affine_inverse() * _work_at + around
		return _tool_from(tip, DUSTER_GRIP - tip)
	if role == Role.SWEEPER:
		return _tool_from(Vector3(-0.29, 0.05, 0.13), Vector3(0.03, 1.0, -0.10))
	return _tool_from(Vector3(-0.29, 2.18, 0.0), Vector3(0.0, -1.0, 0.07))


static func _tool_from(tip: Vector3, to_handle: Vector3) -> Transform3D:
	var up := to_handle.normalized()
	var side := up.cross(Vector3.BACK).normalized()
	return Transform3D(Basis(side, up, side.cross(up)), tip)


## As mãos vão ao cabo, onde quer que ele esteja.
func _hold_tool() -> void:
	_tool.transform = _tool_at
	var hands := BROOM_HANDS if role == Role.SWEEPER else DUSTER_HANDS
	_reach("right", _point_on_tool(lerpf(CARRY_HAND, hands.x, _both_hands)), 1.0)
	_reach("left", _point_on_tool(hands.y), _both_hands)


## O ponto do cabo a esta altura.
func _point_on_tool(height: float) -> Vector3:
	var along := _tool_at.basis.y
	return _tool_at.origin + along * ((height - _tool_at.origin.y) / along.y)


## Dobra o ombro e o cotovelo até a mão chegar a este ponto (no espaço do modelo). "amount" é
## quanto isso vale contra a pose. Se o braço não alcança, o ombro cede um pouco.
func _reach(side: String, point: Vector3, amount: float) -> void:
	var arm: Node3D = _parts["arm_" + side]
	arm.position = _rest["arm_" + side]
	if amount < 0.01:
		return
	var to := body.transform.affine_inverse() * point - arm.position
	var far := to.length()
	arm.position += to / far * clampf(far - (ARM.x + ARM.y - 0.002), 0.0, SHRUG) * amount
	far = minf(far, ARM.x + ARM.y - 0.002)
	to = to.normalized() * far
	var elbow := -(PI - acos(clampf((ARM.x * ARM.x + ARM.y * ARM.y - far * far) / (2.0 * ARM.x * ARM.y), -1.0, 1.0)))
	var down := ARM.x + ARM.y * cos(elbow)
	var ahead := -ARM.y * sin(elbow)
	var out := asin(clampf(to.x / maxf(down, 0.001), -1.0, 1.0))
	var lift := atan2(to.z, to.y) - atan2(ahead, -down * cos(out))
	arm.rotation = arm.rotation.lerp(Vector3(wrapf(lift, -PI, PI), 0.0, out), amount)
	var forearm: Node3D = _parts["forearm_" + side]
	forearm.rotation.x = lerpf(forearm.rotation.x, elbow, amount)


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
	if _tool != null:
		_hold_tool()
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
