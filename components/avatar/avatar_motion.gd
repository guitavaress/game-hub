class_name AvatarMotion
extends RefCounted
## O MOVIMENTO DO CORPO (Fase 24.6): as contas do peso. Recebe a velocidade e se está
## no chão, e decide a mistura dos clipes, a fase do passo, a inclinação, o giro do
## quadril, o pulo e o pouso. Quem usa o corpo não conhece esta peça: só o AvatarBody
## (move, take_step) fala com ela. Quem põe o resultado nos ossos é o AvatarLegs, que
## também diz onde entram os pés (24.8) e a mão (24.10). O tronco e a cabeça são do
## AvatarLook (24.9), que parte do quadril daqui.
##
## As contas correm sempre, mesmo com o corpo escondido; só a pose (a árvore e os
## ossos) fica parada, que é a parte cara. É por isso que os dois corpos do jogador,
## que recebem o mesmo movimento, estão sempre na mesma fase do passo.
##
## O JEITO DE ANDAR (Fase 25.20): "manner" é o "walk" da receita (AvatarClips.WALKS). Ele só
## muda a postura e o balanço dos braços, por cima do passo de sempre: a velocidade, a cadência,
## os apoios e as pernas são iguais nos quatro. Na corrida ele some.
##
## O que é direção mora no MUNDO (o quadril, o caminho, a velocidade de antes): a
## câmera vira na hora e o corpo espera. Um salto de lugar leva tudo junto (feed).

## O peso (o médio, escolhido pelo dono na 24.4).
const LEAN_MAX: float = deg_to_rad(5.0)
## A aceleração (m/s²) que já inclina 3/4 do máximo.
const LEAN_ACCELERATION: float = 7.0
const LEAN_TIME: float = 0.08
## Quanto (m) o quadril afunda ao arrancar e frear, e no pouso de um pulo parado.
const BRAKE_SINK: float = 0.025
const LAND_SINK: float = 0.06
## A queda (m/s) de um pulo parado; uma maior afunda mais, até LAND_MAX vezes.
const LAND_SPEED: float = 4.8
const LAND_MAX: float = 1.6
const SINK_TIME: float = 0.12
## Quanto (s) o quadril leva para virar andando, e no giro parado.
const HIPS_TIME: float = 0.10
const TURN_TIME: float = 0.13
## O giro parado: até TURN_LIMIT só a cabeça e o tronco vão; ou TURN_PATIENCE
## segundos com mais de TURN_UNEASY.
const TURN_LIMIT: float = deg_to_rad(60.0)
const TURN_UNEASY: float = deg_to_rad(35.0)
const TURN_PATIENCE: float = 1.2
const TURN_MAX_SPEED: float = 4.0
## De lado, o quadril gira esta parte do caminho; as pernas apontam o resto.
const HIPS_SHARE: float = 0.55
const LEGS_MAX: float = 0.85
## De ré acima do primeiro ângulo (entre o olhar e o caminho), e só até o segundo.
const BACK_ABOVE: float = deg_to_rad(115.0)
const BACK_BELOW: float = deg_to_rad(100.0)
const BACK_TIME: float = 0.15
## Começa a andar acima de um; para abaixo do outro (ou antes, se está freando).
const START_SPEED: float = 0.12
const STOP_SPEED: float = 0.06
const BRAKING_STOP_SPEED: float = 0.6
const WALK_TIME: float = 0.16
## As duas poses da conversa (Fase 27.9), e quanto (s) leva a passar de uma à outra.
const CHAT_POSES: Array[StringName] = [AvatarClips.TALK, AvatarClips.IDLE_LISTENING]
const CHAT_TIME: float = 0.4
## Parado, o pé esquerdo fica à frente e à esquerda do direito (m, no clipe Idle).
const IDLE_STANCE: Vector3 = Vector3(0.2, 0.0, 0.37)
## A fase em que se sai andando com o pé esquerdo no chão e o direito já no ar.
const START_PHASE: float = -0.05
## Tempo (s) no ar antes de virar pulo: descer uma guia segue no passo.
const AIR_GRACE: float = 0.15
## Subindo mais rápido que isto (m/s) é pulo na hora.
const JUMP_RISE: float = 1.0
const AIR_TIME: float = 0.10
const LAND_TIME: float = 0.22
## Um salto de lugar: mais longe que isto (m), mais o que a velocidade explica em
## JUMP_SECONDS. É o elevador, a casa que muda de endereço, a visita que reaparece e
## a troca de visão (o corpo avança os 0,3 m do recuo da primeira pessoa).
const PLACE_JUMP: float = 0.25
const JUMP_SECONDS: float = 0.2
## O maior atraso do quadril em relação ao olhar, logo acima do TURN_LIMIT. Com 70° ou
## mais, num giro rápido andando, o ombro aparecia na câmera da primeira pessoa.
const TWIST_MAX: float = deg_to_rad(62.0)

## Os passos para a frente, do mais lento ao mais rápido.
const FORWARD: Array[StringName] = [AvatarClips.WALK, AvatarClips.RUN, AvatarClips.SPRINT]
## O jeito vale inteiro até a primeira velocidade (m/s) e some até a segunda, a da corrida.
const MANNER_SPEEDS: Vector2 = Vector2(3.0, 5.33)
## Quanto (s) um jeito leva para sair, e o outro para entrar.
const MANNER_TIME: float = 0.2
## Depois de o pé pisar, em que parte da volta o corpo está mais baixo (o "bounce" do jeito).
const BOUNCE_LAG: float = 0.03
## De um gesto para o outro (24.11), quanto (s) dura a troca dos clipes.
const GESTURE_SWITCH: float = 0.4
const JUMP_PARTS: Array[StringName] = [AvatarClips.JUMP_START, AvatarClips.JUMP_AIR, AvatarClips.JUMP_LAND]

# --- O que o AvatarLegs lê (os ângulos são no mundo) ---
var walking: bool = false
## Quanto do passo aparece (0 parado, 1 andando) e quanto do pulo (0 a 1).
var walk: float = 0.0
var air: float = 0.0
var hips_yaw: float = 0.0
var step_yaw: float = 0.0
## O tamanho do passo, em relação ao do clipe.
var stride: float = 1.0
## Quanto do chão do clipe uma volta anda neste corpo: 1 na perna do Clássico, menos na mais
## curta, que dá mais passos na mesma velocidade. O AvatarLegs mede (step_scale_of).
var step_scale: float = 1.0
## Para onde (X e Z do mundo) e quanto (rad) o corpo se inclina.
var lean: Vector2 = Vector2.ZERO
var sink: float = 0.0
## Onde na volta cada pé pisa, por quanto dela ele fica no chão, e as voltas por segundo.
var contacts: Array[float] = [0.0, 0.0]
var holds: Array[float] = [1.0, 1.0]
var cadence: float = 0.0
## O jeito de andar pedido (0 = o normal).
var manner: int = 0
## A pose de quem conversa parado (Fase 27.9: AvatarClips.TALK ou IDLE_LISTENING); vazio = nenhuma.
var chat: StringName = &""
## Muda a cada recomeço (settle): os pés esquecem onde estavam.
var restarts: int = 0

var _tree: AnimationTree
## O gesto do corpo (24.11), a peça que troca um clipe pelo outro e o clipe de agora.
var _gestures: AvatarGestures
var _switch: AnimationNodeTransition
## A mistura do gesto: no aceno só do braço, ela mexe só nos ossos dele (AvatarClips.WAVE_BONES).
var _gesturing: AnimationNodeBlend2
## O jeito que o corpo mostra, quanto dele (0 a 1), e as peças que tocam os clipes dele.
var _manner: int = 0
var _manner_share: float = 0.0
var _manner_step: AnimationNodeAnimation
var _manner_stand: AnimationNodeAnimation
## A conversa: quanto dela aparece (0 a 1), qual pose toca, e a peça que troca uma pela outra.
var _chat_share: float = 0.0
var _chat_clip: StringName = &""
var _chat_switch: AnimationNodeTransition
## O afundar do peso, sem o sobe e desce do jeito.
var _weight_sink: float = 0.0
var _gesture_clip: StringName = &""
var _place: Transform3D = Transform3D.IDENTITY
var _velocity: Vector3 = Vector3.ZERO
var _on_floor: bool = true
var _fresh: bool = true
var _before: Vector2 = Vector2.ZERO
var _acceleration: Vector2 = Vector2.ZERO
var _lean_speed: Vector2 = Vector2.ZERO
var _sink_speed: float = 0.0
var _hips_speed: float = 0.0
var _crooked: float = 0.0
var _turning: bool = false
var _back: float = 0.0
var _phase: float = 0.0
var _last_foot: int = 1
var _stepped: bool = false
var _air_seconds: float = 0.0
var _airborne: bool = false
var _fall: float = 0.0
var _jump_part: StringName = &""


func _init(model: Node3D, player: AnimationPlayer, gestures: AvatarGestures = AvatarGestures.new()) -> void:
	_gestures = gestures
	_tree = AnimationTree.new()
	_tree.name = "MotionTree"
	_tree.tree_root = _make_tree(player)
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	move_to(model, player)
	_tree.active = true


## Leva a árvore dos clipes a outro modelo (25.1), com tudo o que está tocando.
func move_to(model: Node3D, player: AnimationPlayer) -> void:
	if _tree.get_parent() != null:
		_tree.get_parent().remove_child(_tree)
	model.add_child(_tree)
	_tree.anim_player = _tree.get_path_to(player)


## O movimento de agora: "place" é o corpo no mundo, "velocity" é no espaço dele.
## Se o corpo saltou de lugar, tudo que está no mundo salta junto: em relação à sala
## (ou à cabine do elevador), nada mudou. Devolve o deslocamento desse salto.
func feed(place: Transform3D, velocity: Vector3, on_floor: bool) -> Transform3D:
	var motion := Transform3D.IDENTITY
	if not _fresh and place.origin.distance_to(_place.origin) > PLACE_JUMP + velocity.length() * JUMP_SECONDS:
		motion = place * _place.affine_inverse()
		var turn := yaw_of(motion.basis)
		hips_yaw += turn
		step_yaw += turn
		_before = _before.rotated(-turn)
		_acceleration = _acceleration.rotated(-turn)
		lean = lean.rotated(-turn)
		_lean_speed = _lean_speed.rotated(-turn)
	_place = place
	_velocity = place.basis * velocity
	_on_floor = on_floor
	return motion


## Recomeça do estado de agora, sem transição: de frente, sem inclinação nem passo
## no meio. É a chegada a um lugar novo (o teleporte, o provador).
func settle() -> void:
	_fresh = true
	restarts += 1


## Quanto (rad) o quadril está virado em relação à frente do corpo. Com o limite do
## advance(): quem pergunta antes dele já tem o olhar novo e ainda o quadril velho.
func hips_turn() -> float:
	return 0.0 if _fresh else clampf(wrapf(hips_yaw - yaw_of(_place.basis), -PI, PI), -TWIST_MAX, TWIST_MAX)


## A fase do passo (0 a 1; 0 = o pé esquerdo no chão, debaixo do quadril), ou -1 parado.
func phase() -> float:
	return _phase if walking else -1.0


## Onde este pé está no passo (0 = esquerdo): de -1 (acabou de pisar) a 0 (vai sair) no
## chão, e de 0 a 1 (vai pisar) no voo. Parado, -1.
func swing(foot: int) -> float:
	if not walking:
		return -1.0
	var since := fposmod(_phase - contacts[foot], 1.0) - holds[foot]
	return since / holds[foot] if since < 0.0 else since / (1.0 - holds[foot])


## Quanto da volta (0 a 1) falta para este pé pisar de novo.
func turns_to_land(foot: int) -> float:
	return fposmod(contacts[foot] - _phase, 1.0)


## Quanto (m) o corpo ainda anda até passar por cima deste pé, que vai pisar: é lá que ele
## pisa. Freando, o corpo para antes, e o passo encurta.
func way_to_step(foot: int) -> float:
	if cadence <= 0.0:
		return 0.0
	var seconds := (turns_to_land(foot) + fposmod(0.5 * foot - contacts[foot], 1.0)) / cadence
	var speed := travel().length()
	var brake := maxf(-_acceleration.dot(Vector2(_velocity.x, _velocity.z).normalized()), 0.0)
	if brake > 0.0:
		seconds = minf(seconds, speed / brake)
	return (speed - brake * seconds * 0.5) * seconds


## A velocidade no plano, no mundo.
func travel() -> Vector3:
	return Vector3(_velocity.x, 0.0, _velocity.z)


func is_airborne() -> bool:
	return _airborne


## Um pé tocou o chão desde a última pergunta?
func take_step() -> bool:
	var stepped := _stepped
	_stepped = false
	return stepped


## Um pé acabou o passinho do giro parado (o AvatarLegs avisa).
func foot_landed() -> void:
	_stepped = true


## Avança as contas. A pose é à parte (pose_clips).
func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	var front := yaw_of(_place.basis)
	var flat := Vector2(_velocity.x, _velocity.z)
	var speed := flat.length()
	if _fresh:
		_restart(front, flat, speed)
	_acceleration = _acceleration.lerp((flat - _before) / delta, follow(delta, 0.05))
	_before = flat
	_update_step(delta, flat, speed)
	_update_heading(delta, front, flat)
	_update_air(delta)
	_update_manner(delta)
	_chat_share = move_toward(_chat_share, 1.0 if chat != &"" else 0.0, delta / CHAT_TIME)
	_update_weight(delta, flat)
	sink = _weight_sink + _bounce()


## Toca os clipes na mistura de agora (só para o corpo que alguém vê).
func pose_clips(delta: float) -> void:
	_tree.set(&"parameters/forward/blend_position", _before.length())
	_tree.set(&"parameters/manner/blend_amount", _manner_now())
	_tree.set(&"parameters/stand/blend_amount", smoothstep(0.0, 1.0, _manner_share))
	if chat != &"" and chat != _chat_clip:
		_chat_clip = chat
		_tree.set(&"parameters/chat_pose/transition_request", String(chat))
	_tree.set(&"parameters/chatting/blend_amount", smoothstep(0.0, 1.0, _chat_share))
	_tree.set(&"parameters/way/blend_amount", _back)
	_tree.set(&"parameters/step/seek_request", _phase)
	_tree.set(&"parameters/walk/blend_amount", smoothstep(0.0, 1.0, walk))
	_pose_gesture()
	_tree.set(&"parameters/air/blend_amount", smoothstep(0.0, 1.0, air))
	_tree.advance(delta)


## O gesto entra por cima do parado e do passo, e por baixo do pulo. A hora do clipe vem
## sempre do AvatarGestures: os dois corpos do jogador, e o vizinho, ficam na mesma.
func _pose_gesture() -> void:
	var clip := AvatarGestures.clip_of(_gestures.shown)
	_tree.set(&"parameters/gesturing/blend_amount", _gestures.clip_share())
	if clip == &"" or _gestures.weight <= 0.0:
		_gesture_clip = &""
		return
	if clip != _gesture_clip:
		# Vindo do parado, nada a trocar: o clipe já entra inteiro na mistura.
		_switch.xfade_time = GESTURE_SWITCH if _gesture_clip != &"" else 0.0
		_gesturing.filter_enabled = _gestures.arm_only
		_gesture_clip = clip
		_tree.set(&"parameters/gesture/transition_request", String(clip))
	_tree.set(StringName("parameters/%s_at/seek_request" % clip), _gestures.time)


func _restart(front: float, flat: Vector2, speed: float) -> void:
	_fresh = false
	_before = flat
	_acceleration = Vector2.ZERO
	lean = Vector2.ZERO
	_lean_speed = Vector2.ZERO
	_weight_sink = 0.0
	_sink_speed = 0.0
	_show_manner()
	_manner_share = 1.0 if _manner > 0 else 0.0
	_hips_speed = 0.0
	_turning = false
	_crooked = 0.0
	walking = speed > START_SPEED
	walk = 1.0 if walking else 0.0
	air = 0.0
	_airborne = false
	_air_seconds = 0.0
	_fall = 0.0
	hips_yaw = front
	step_yaw = front


# --- O passo ---------------------------------------------------------------------------

func _update_step(delta: float, flat: Vector2, speed: float) -> void:
	var braking := _acceleration.dot(flat) < -speed
	if not walking and speed > START_SPEED and not braking:
		# Sai o pé que está atrás, no sentido do caminho; o outro fica no chão.
		walking = true
		var way := Vector3(flat.x, 0.0, flat.y).rotated(Vector3.UP, -hips_yaw)
		_last_foot = 0 if way.dot(IDLE_STANCE) > 0.0 else 1
		_phase = fposmod(START_PHASE + 0.5 * _last_foot, 1.0)
	elif walking and (speed < STOP_SPEED or (braking and speed < BRAKING_STOP_SPEED)):
		walking = false
	walk = move_toward(walk, 1.0 if walking else 0.0, delta / WALK_TIME)
	if not walking:
		return
	# A tabela é do AvatarClips: a volta misturada, e onde cada pé pisa nela.
	var gait := _gait(speed)
	var natural := lerpf(_number(FORWARD[0], "speed"), _number(AvatarClips.WALK_BACK, "speed"), _back)
	var length: float = gait["stride"]
	contacts = gait["contacts"]
	holds = gait["holds"]
	cadence = speed / length
	stride = 1.0
	if speed < natural:
		# Mais devagar que o clipe: menos passos, e mais curtos.
		cadence = natural / length * (0.55 + 0.45 * speed / natural)
		stride = speed / (cadence * length)
	elif _back > 0.5:
		# Não há clipe de ré rápido: metade em mais passos, metade em passos maiores.
		cadence = natural / length * sqrt(speed / natural)
		stride = speed / (cadence * length)
	var from := _phase
	_phase = fposmod(_phase + cadence * delta, 1.0)
	for foot in 2:
		# Passou pelo ponto em que o pé pisa? Um pé só pisa depois do outro.
		var was := fposmod(from - contacts[foot], 1.0)
		var now := fposmod(_phase - contacts[foot], 1.0)
		if foot != _last_foot and now < was:
			_last_foot = foot
			_stepped = _stepped or not _airborne


## O passo a esta velocidade: quanto anda por volta e onde cada pé pisa, misturados
## com os mesmos pesos que a árvore dá aos clipes.
func _gait(speed: float) -> Dictionary:
	var k := 1
	while k < FORWARD.size() - 1 and speed > _number(FORWARD[k], "speed"):
		k += 1
	var slow := FORWARD[k - 1]
	var fast := FORWARD[k]
	var weight := clampf(inverse_lerp(_number(slow, "speed"), _number(fast, "speed"), speed), 0.0, 1.0)
	var lands: Array[float] = []
	var stays: Array[float] = []
	for foot in 2:
		var ahead := _between(AvatarClips.contacts(slow)[foot], AvatarClips.contacts(fast)[foot], weight)
		lands.append(_between(ahead, AvatarClips.contacts(AvatarClips.WALK_BACK)[foot], _back))
		stays.append(lerpf(lerpf(_hold(slow, foot), _hold(fast, foot), weight), _hold(AvatarClips.WALK_BACK, foot), _back))
	return {
		"stride": lerpf(lerpf(AvatarClips.stride(slow), AvatarClips.stride(fast), weight),
				AvatarClips.stride(AvatarClips.WALK_BACK), _back) * step_scale,
		"contacts": lands,
		"holds": stays,
	}


## Mistura duas frações da volta pelo caminho mais curto (0,95 e 0,05 são vizinhas).
static func _between(a: float, b: float, weight: float) -> float:
	return fposmod(a + wrapf(b - a, -0.5, 0.5) * weight, 1.0)


## Por quanto da volta este pé fica no chão, no clipe.
static func _hold(clip: StringName, foot: int) -> float:
	return float((AvatarClips.CLIPS[clip][["left", "right"][foot]] as Array)[1])


static func _number(clip: StringName, key: String) -> float:
	return float(AvatarClips.CLIPS[clip][key])


# --- O jeito de andar ---------------------------------------------------------------------

## Um jeito sai de todo antes de o outro entrar, e o corpo passa pelo normal: nada estala.
func _update_manner(delta: float) -> void:
	if _manner == manner:
		_manner_share = move_toward(_manner_share, 1.0 if _manner > 0 else 0.0, delta / MANNER_TIME)
		return
	_manner_share = move_toward(_manner_share, 0.0, delta / MANNER_TIME)
	if _manner_share == 0.0:
		_show_manner()


func _show_manner() -> void:
	if _manner == manner:
		return
	_manner = manner
	_manner_step.animation = AvatarClips.WALKS[_manner]["step"]
	_manner_stand.animation = AvatarClips.WALKS[_manner]["stand"]


## Quanto (0 a 1) do jeito aparece no passo, a esta velocidade.
func _manner_now() -> float:
	return smoothstep(0.0, 1.0, _manner_share) * (1.0 - smoothstep(MANNER_SPEEDS.x, MANNER_SPEEDS.y, _before.length()))


## O sobe e desce do jeito (m, sempre para baixo): o fundo é logo depois de cada pé pisar.
func _bounce() -> float:
	var most: float = AvatarClips.WALKS[_manner]["bounce"]
	if most == 0.0:
		return 0.0
	var since := _phase - contacts[1] - BOUNCE_LAG
	return -most * (0.5 + 0.5 * cos(since * 2.0 * TAU)) * _manner_now() * walk * (1.0 - air) * (1.0 - _back)


# --- Para onde o quadril e as pernas apontam ------------------------------------------------

func _update_heading(delta: float, front: float, flat: Vector2) -> void:
	var target := hips_yaw
	var time := HIPS_TIME
	if walking:
		_turning = false
		_crooked = 0.0
		var path := wrapf(atan2(flat.x, flat.y) - front, -PI, PI)
		var backwards := absf(path) > (BACK_BELOW if _back > 0.5 else BACK_ABOVE)
		_back = move_toward(_back, 1.0 if backwards else 0.0, delta / BACK_TIME)
		if backwards:
			path = wrapf(path + PI, -PI, PI)
		target = front + path * HIPS_SHARE
		step_yaw = lerp_angle(step_yaw, front + path, follow(delta, 0.05))
	else:
		if walk <= 0.0:
			_back = 0.0
		var off := wrapf(front - hips_yaw, -PI, PI)
		_crooked = _crooked + delta if absf(off) > TURN_UNEASY else 0.0
		if absf(off) > TURN_LIMIT or _crooked > TURN_PATIENCE:
			_turning = true
		if _turning:
			target = front
			time = TURN_TIME
			if absf(off) < deg_to_rad(3.0) and absf(_hips_speed) < 0.3:
				_turning = false
	var spring := _spring(wrapf(hips_yaw - target, -PI, PI), _hips_speed, time, delta)
	var turned := wrapf(target + spring.x - hips_yaw, -PI, PI)
	_hips_speed = spring.y
	if not walking:
		turned = clampf(turned, -TURN_MAX_SPEED * delta, TURN_MAX_SPEED * delta)
		_hips_speed = clampf(_hips_speed, -TURN_MAX_SPEED, TURN_MAX_SPEED)
	# O tronco só torce até TWIST_MAX: num giro rápido, o quadril é arrastado. Sem isto
	# ele ficava de costas para o olhar, na frente da câmera da primeira pessoa.
	hips_yaw = front + clampf(wrapf(hips_yaw + turned - front, -PI, PI), -TWIST_MAX, TWIST_MAX)
	if not walking:
		step_yaw = lerp_angle(step_yaw, hips_yaw, follow(delta, 0.05))
	step_yaw = hips_yaw + clampf(wrapf(step_yaw - hips_yaw, -PI, PI), -LEGS_MAX, LEGS_MAX)


# --- O pulo --------------------------------------------------------------------------------

func _update_air(delta: float) -> void:
	if _on_floor:
		if _airborne:
			_airborne = false
			_play_jump(AvatarClips.JUMP_LAND)
			var force := clampf(_fall / LAND_SPEED, 0.0, LAND_MAX)
			# O empurrão que leva a mola até LAND_SINK e a traz de volta.
			_sink_speed -= LAND_SINK * force * exp(1.0) * _stiffness(SINK_TIME)
		_air_seconds = 0.0
		_fall = 0.0
		air = move_toward(air, 0.0, delta / (AIR_TIME if walking else LAND_TIME))
		return
	_air_seconds += delta
	_fall = maxf(_fall, -_velocity.y)
	if not _airborne and (_velocity.y > JUMP_RISE or _air_seconds >= AIR_GRACE):
		_airborne = true
		_play_jump(AvatarClips.JUMP_START if _velocity.y > JUMP_RISE else AvatarClips.JUMP_AIR)
	if _airborne:
		air = move_toward(air, 1.0, delta / AIR_TIME)
		if _jump_part == AvatarClips.JUMP_START and _velocity.y < JUMP_RISE:
			_play_jump(AvatarClips.JUMP_AIR)


func _play_jump(part: StringName) -> void:
	_jump_part = part
	_tree.set(&"parameters/jump/transition_request", String(part))


# --- A inclinação e o molejo ------------------------------------------------------------------

func _update_weight(delta: float, flat: Vector2) -> void:
	var push := _acceleration.length()
	var wanted := Vector2.ZERO
	if push > 0.01:
		wanted = _acceleration / push * LEAN_MAX * tanh(push / LEAN_ACCELERATION) * (1.0 - air)
	var x := _spring(lean.x - wanted.x, _lean_speed.x, LEAN_TIME, delta)
	var y := _spring(lean.y - wanted.y, _lean_speed.y, LEAN_TIME, delta)
	lean = wanted + Vector2(x.x, y.x)
	_lean_speed = Vector2(x.y, y.y)
	# Só arrancar e frear afundam (na curva, a força é de lado).
	var along := absf(_acceleration.dot(flat.normalized())) if flat.length() > 0.01 else push
	var low := -BRAKE_SINK * tanh(along / LEAN_ACCELERATION) * (1.0 - air)
	var spring := _spring(_weight_sink - low, _sink_speed, SINK_TIME, delta)
	_weight_sink = low + spring.x
	_sink_speed = spring.y


# --- Ajudantes ----------------------------------------------------------------------------------

## Uma mola que chega sem passar do ponto, pela conta exata: dá o mesmo resultado em
## qualquer taxa de quadros. "off" é o quanto falta; devolve (o que ainda falta, a
## velocidade). "time" é o tempo em que ela faz metade do caminho.
static func _spring(off: float, speed: float, time: float, delta: float) -> Vector2:
	var w := _stiffness(time)
	var push := speed + w * off
	var fade := exp(-w * delta)
	return Vector2((off + push * delta) * fade, (speed - w * push * delta) * fade)


static func _stiffness(time: float) -> float:
	return 1.68 / time


## O quanto seguir um alvo neste quadro, igual em qualquer taxa de quadros.
static func follow(delta: float, time: float) -> float:
	return 1.0 - exp(-delta / time)


static func yaw_of(basis: Basis) -> float:
	return atan2(basis.z.x, basis.z.z)


# --- A árvore dos clipes ---------------------------------------------------------------------------

## parado ↔ (frente ↔ ré, na fase do passo) ↔ gesto ↔ pulo. O jeito de andar entra por cima do
## parado ("stand") e da frente ("manner", só nos ossos dele).
func _make_tree(player: AnimationPlayer) -> AnimationNodeBlendTree:
	var tree := AnimationNodeBlendTree.new()
	var forward := AnimationNodeBlendSpace1D.new()
	forward.min_space = 0.0
	forward.max_space = 20.0
	for clip in FORWARD:
		forward.add_blend_point(_step_node(clip), _number(clip, "speed"), -1, clip)
	var jump := AnimationNodeTransition.new()
	jump.xfade_time = 0.08
	for part in JUMP_PARTS:
		jump.add_input(part)
	tree.add_node(&"idle", _clip_node(AvatarClips.IDLE))
	tree.add_node(&"forward", forward)
	_manner_step = _step_node(AvatarClips.WALK)
	_manner_stand = _clip_node(AvatarClips.IDLE)
	var upper := AnimationNodeBlend2.new()
	upper.filter_enabled = true
	_gesturing = AnimationNodeBlend2.new()
	var walk_clip := player.get_animation(AvatarClips.WALK)
	for i in walk_clip.get_track_count():
		var path := walk_clip.track_get_path(i)
		if StringName(path.get_concatenated_subnames()) in AvatarClips.UPPER_BONES:
			upper.set_filter_path(path, true)
		if StringName(path.get_concatenated_subnames()) in AvatarClips.WAVE_BONES:
			_gesturing.set_filter_path(path, true)
	tree.add_node(&"manner_step", _manner_step)
	tree.add_node(&"manner", upper)
	tree.add_node(&"manner_stand", _manner_stand)
	tree.add_node(&"stand", AnimationNodeBlend2.new())
	tree.connect_node(&"manner", 0, &"forward")
	tree.connect_node(&"manner", 1, &"manner_step")
	tree.connect_node(&"stand", 0, &"idle")
	tree.connect_node(&"stand", 1, &"manner_stand")
	tree.add_node(&"back", _step_node(AvatarClips.WALK_BACK))
	tree.add_node(&"way", AnimationNodeBlend2.new())
	tree.add_node(&"step", AnimationNodeTimeSeek.new())
	tree.add_node(&"walk", AnimationNodeBlend2.new())
	tree.add_node(&"jump", jump)
	tree.add_node(&"air", AnimationNodeBlend2.new())
	tree.connect_node(&"way", 0, &"manner")
	tree.connect_node(&"way", 1, &"back")
	tree.connect_node(&"step", 0, &"way")
	_chat_switch = AnimationNodeTransition.new()
	_chat_switch.xfade_time = CHAT_TIME
	tree.add_node(&"chat_pose", _chat_switch)
	for clip: StringName in CHAT_POSES:
		tree.add_node(clip + &"_chat", _clip_node(clip))
		_chat_switch.add_input(clip)
		tree.connect_node(&"chat_pose", _chat_switch.get_input_count() - 1, clip + &"_chat")
	tree.add_node(&"chatting", AnimationNodeBlend2.new())
	tree.connect_node(&"chatting", 0, &"stand")
	tree.connect_node(&"chatting", 1, &"chat_pose")
	tree.connect_node(&"walk", 0, &"chatting")
	tree.connect_node(&"walk", 1, &"step")
	for i in JUMP_PARTS.size():
		tree.add_node(JUMP_PARTS[i], _clip_node(JUMP_PARTS[i]))
		tree.connect_node(&"jump", i, JUMP_PARTS[i])
	_switch = AnimationNodeTransition.new()
	tree.add_node(&"gesture", _switch)
	tree.add_node(&"gesturing", _gesturing)
	for id: int in AvatarGestures.TABLE:
		var clip := AvatarGestures.clip_of(id)
		if clip == &"":
			continue
		var at := StringName("%s_at" % clip)
		tree.add_node(clip, _clip_node(clip))
		tree.add_node(at, AnimationNodeTimeSeek.new())
		tree.connect_node(at, 0, clip)
		_switch.add_input(clip)
		tree.connect_node(&"gesture", _switch.get_input_count() - 1, at)
	tree.connect_node(&"gesturing", 0, &"walk")
	tree.connect_node(&"gesturing", 1, &"gesture")
	tree.connect_node(&"air", 0, &"gesturing")
	tree.connect_node(&"air", 1, &"jump")
	tree.connect_node(&"output", 0, &"air")
	return tree


static func _clip_node(clip: StringName) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	return node


## Um clipe de passo com a volta esticada para 1 s: a mesma fase serve a todos, e os
## pés de dois clipes misturados pisam juntos.
static func _step_node(clip: StringName) -> AnimationNodeAnimation:
	var node := _clip_node(clip)
	node.use_custom_timeline = true
	node.timeline_length = 1.0
	node.stretch_time_scale = true
	node.loop_mode = Animation.LOOP_LINEAR
	return node
