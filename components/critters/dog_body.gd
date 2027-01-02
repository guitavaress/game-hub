class_name DogBody
extends Node3D
## O CORPO DO CACHORRO (Fase 28.10): a malha, os movimentos e as quatro patas. Quem decide aonde ele
## vai e o que faz é o Dog; aqui ele só se mexe direito.
##
##   body.put(place)                          # de pé aqui, já
##   body.play(DogBody.LIE_DOWN)              # passa ao movimento novo, sem estalo
##   body.advance(place, velocity, delta)     # onde o corpo está agora, e a que velocidade anda
##
## OS CLIPES mandam no tronco, no pescoço e no rabo. Um movimento novo entra por cima do de antes aos
## poucos (Layer), e pode ser interrompido no meio: nada salta.
##
## AS PATAS NÃO ESCORREGAM. De pé, cada pata tem um lugar no mundo. No chão ela não sai dele, o corpo é
## que passa por cima; no passo, ela vai até onde vai ser útil quando pisar. Isso vale na curva, na
## arrancada e parando, a qualquer velocidade: o ritmo sai dos metros que o corpo andou, e não do
## relógio. Depois a perna se dobra até a pata. (É a ideia do AvatarFeet, num chão plano.) Sentado e
## deitado, o corpo não sai do lugar, e as patas são as do clipe.

const MODEL: PackedScene = preload("res://assets/quaternius/animated_animals/shiba.glb")

const STAND: StringName = &"idle"
const EAT: StringName = &"eat"
const HEAD_LOW: StringName = &"head_low"
const SIT_DOWN: StringName = &"sit_down"
const SITTING: StringName = &"sitting"
const SIT_UP: StringName = &"sit_up"
const LIE_DOWN: StringName = &"lie_down"
const LYING: StringName = &"lying"
const GET_UP: StringName = &"get_up"
const WALK: StringName = &"walk"
const RUN: StringName = &"run"
const LOOPS: Array[StringName] = [STAND, SITTING, LYING, WALK, RUN]
## Nestes, as patas são as do clipe.
const ON_FLOOR: Array[StringName] = [SIT_DOWN, SITTING, SIT_UP, LIE_DOWN, LYING, GET_UP]
const FADE: float = 0.3
## Cheirando, a cabeça desce e sobe com calma (s), e o focinho mexe um pouco (rad, vezes por segundo).
const NOSE_DOWN: Array[StringName] = [EAT, HEAD_LOW]
const FADE_NOSE: float = 0.6
const NOSE: Vector2 = Vector2(0.07, 2.6)

## O passo: em que ponto da volta cada pata pisa (frente esquerda e direita, trás esquerda e direita),
## e a parte da volta em que ela fica no chão. O andar pisa trás, frente, do mesmo lado; no correr, as
## duas da frente e depois as duas de trás.
const LAND_WALK: Array[float] = [0.0, 0.5, 0.86, 0.36]
const LAND_RUN: Array[float] = [0.0, 0.23, 0.5, 0.62]
const HOLD: Vector2 = Vector2(0.58, 0.38)
## O tamanho do passo (m): o menor, quanto cresce com a velocidade e o maior, andando e correndo.
const STRIDE_FROM: float = 0.17
const STRIDE_GROWS: float = 0.28
const STRIDE_MOST: Vector2 = Vector2(0.42, 0.80)
## Que parte do apoio fica à frente do lugar da pata: a perna alcança mais para trás.
const AHEAD: float = 0.42
const LIFT: Vector2 = Vector2(0.032, 0.05)
## Entre estas velocidades (m/s) o parado vira andar, e o andar vira correr.
const WALKS: Vector2 = Vector2(0.04, 0.3)
const RUNS: Vector2 = Vector2(1.25, 1.7)
## Parado, a pata que ficou mais longe que isto (m, rad) do lugar dela dá um passinho, que dura tanto (s).
const SETTLE: float = 0.022
const SETTLE_TURN: float = 0.12
const STEP_SECONDS: float = 0.2
## Andando, ela não espera a vez se o corpo a deixou tão longe (m) e a do lado apoia; e, a esta outra
## distância, nem se a do lado está no ar.
const STRAIN: Vector2 = Vector2(0.15, 0.19)
## Quanto o corpo desce (m) andando e correndo: de pé a perna está quase esticada, e não alcançaria longe.
const CROUCH: Vector2 = Vector2(0.012, 0.04)
## Quanto o calcanhar sobe quando a pata fica para trás, e quanto ela se dobra no ar (rad).
const HEEL: float = 0.75
const HEEL_FROM: Vector2 = Vector2(0.015, 0.12)
const CURL: float = 0.55
## A perna de trás não se dobra mais que isto (m, do quadril ao jarrete), andando e correndo: o joelho
## entraria na barriga. Para caber, o calcanhar desce, no ar até este tanto (rad).
const FOLD: Vector2 = Vector2(0.2, 0.17)
const HEEL_DOWN: float = 0.6
## Quão depressa o calcanhar muda (rad/s).
const HEEL_SPEED: float = 16.0

## Até onde o pescoço vira para o lado, para cima e para baixo (rad), e quão depressa (1/s).
const NECK_YAW: float = deg_to_rad(80.0)
const NECK_UP: float = deg_to_rad(48.0)
const NECK_DOWN: float = deg_to_rad(35.0)
const NECK_SPEED: float = 5.0
const NECK: Dictionary[StringName, float] = {&"Neck1": 0.2, &"Neck2": 0.25, &"Neck3": 0.25, &"Head": 0.3}
## Na curva, o corpo se dobra para dentro dela: por rad/s de giro, e no máximo (rad).
const BEND: Vector2 = Vector2(0.13, 0.4)
## O rabo: o quanto vai para cada lado (rad), por osso, e quantas vezes por segundo.
const WAG: Dictionary[StringName, float] = {&"Tail1": 0.42, &"Tail2": 0.2, &"Tail3": 0.12}
const WAG_RATE: float = 3.4


## Um movimento, e quanto (0 a 1) ele já cobre os de baixo.
class Layer extends RefCounted:
	var clip: Animation
	var name: StringName
	var time: float = 0.0
	var weight: float = 0.0
	## Os ossos que ele gira e os que tira do lugar, e a trilha de cada um.
	var turns: Dictionary[int, int]
	var spots: Dictionary[int, int]


## Uma perna: os ossos dela, os mesmos pontos no descanso, e a pata no mundo.
class Leg extends RefCounted:
	var is_back: bool = false
	var hip: int
	var knee: int
	## O jarrete, só nas de trás (-1 na frente).
	var hock: int = -1
	var paw: int
	var toe: int
	var hip_at: Vector3
	var knee_at: Vector3
	## Onde a perna de dois ossos acaba: no jarrete, ou no punho.
	var end_at: Vector3
	var paw_at: Vector3
	var toe_at: Vector3
	## O lugar da pata com ele parado, no chão.
	var home: Vector3

	var is_down: bool = true
	var spot: Vector3
	var heading: float
	var from: Vector3
	var from_heading: float
	## Quanto do passo já foi, e em que ponto da volta das patas ela pisou.
	var done: float = 0.0
	var landed: float = -INF
	## Que parte da volta o passo dela dura: quem saiu tarde se apressa, e pisa na hora certa.
	var flight: float = 0.5
	## Onde ela vai pisar. Se o corpo muda de rumo no meio do passo, isto muda aos poucos.
	var landing: Vector3
	## Quanto o calcanhar está levantado (rad).
	var heel: float = 0.0


## Para onde ele olha: o giro e a altura (rad) em relação à frente do corpo.
var gaze: Vector2 = Vector2.ZERO
## Quanto (0 a 1) abana o rabo.
var wag: float = 0.0
## Quanto mais depressa senta, deita e levanta.
var haste: float = 1.0
var legs: Array[Leg] = []
## O que faltou (m) para a perna chegar à pata no último quadro (para o teste).
var shortfall: float = 0.0

var _skeleton: Skeleton3D
var _mesh: MeshInstance3D
var _library: Dictionary[StringName, Layer] = {}
var _layers: Array[Layer] = []
## A pose que se monta: o giro e o lugar de cada osso, e se alguém já os disse.
var _turns: Array[Quaternion] = []
var _spots: PackedVector3Array = PackedVector3Array()
var _has_turn: PackedByteArray = PackedByteArray()
## O descanso de cada osso.
var _rests: Array[Quaternion] = []
var _homes: PackedVector3Array = PackedVector3Array()
var _place: Transform3D = Transform3D.IDENTITY
var _yaw: float = 0.0
var _turning: float = 0.0
var _phase: float = 0.0
var _walks: float = 0.0
var _runs: float = 0.0
var _neck: Vector2 = Vector2.ZERO
var _bend: float = 0.0
var _wagging: float = 0.0
var _wag_time: float = 0.0


func _init() -> void:
	var model := MODEL.instantiate()
	add_child(model)
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	_mesh = model.find_children("*", "MeshInstance3D", true, false)[0]
	# O shiba.glb grava a pelagem na cor dos vértices (preparar_cachorro.py), sem textura.
	var dog_mat := _mesh.get_active_material(0)
	if dog_mat is StandardMaterial3D:
		var colored := (dog_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		colored.vertex_color_use_as_albedo = true
		_mesh.material_override = colored
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	for name: StringName in player.get_animation_list():
		_library[name] = _read(name, player.get_animation(name))
	player.free()
	for bone: int in _skeleton.get_bone_count():
		_turns.append(Quaternion.IDENTITY)
		_rests.append(_skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())
		_homes.append(_skeleton.get_bone_rest(bone).origin)
	_has_turn.resize(_turns.size())
	for back: bool in [false, true]:
		for side: String in ["_L", "_R"]:
			legs.append(_make_leg(back, side))


func set_shadows(on: bool) -> void:
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- O que se pede -------------------------------------------------------------------------

## Já está aqui, neste movimento, sem passagem.
func put(place: Transform3D, name: StringName = STAND) -> void:
	_layers.clear()
	_push(name).weight = 1.0
	_skeleton.position.y = 0.0
	_walks = 0.0
	_runs = 0.0
	_neck = Vector2.ZERO
	_bend = 0.0
	_turning = 0.0
	_set_place(place)
	_plant()


## Passa a este movimento. "from" (0 a 1) = de que ponto dele: quem desiste no meio do deitar se
## levanta dali.
func play(name: StringName, from: float = 0.0) -> void:
	if now() in ON_FLOOR and name not in ON_FLOOR:
		_plant()  # o levantar acaba com as patas no lugar de quem está de pé
	var layer := _push(name)
	layer.time = layer.clip.length * from


func now() -> StringName:
	return _layers[-1].name


## Quanto (0 a 1) do movimento de agora já foi.
func progress() -> float:
	return _layers[-1].time / _layers[-1].clip.length


## O movimento de agora chegou ao fim? (Os que se repetem nunca chegam.)
func is_done() -> bool:
	return now() not in LOOPS and _layers[-1].time >= _layers[-1].clip.length


## As quatro patas no chão, no lugar delas: dá para sentar ou deitar.
func is_settled() -> bool:
	return _walks == 0.0 and legs.all(func(leg: Leg) -> bool: return leg.is_down and not _is_off(leg))


## Onde a cabeça está, no mundo.
func get_head() -> Vector3:
	return _place * _skeleton.position + _place.basis * _skeleton.get_bone_global_pose(_skeleton.find_bone(&"Head")).origin


func advance(place: Transform3D, velocity: Vector3, delta: float) -> void:
	var before := _yaw
	_set_place(place)
	_turning = lerpf(_turning, wrapf(_yaw - before, -PI, PI) / delta, _follow(delta, 12.0))
	var is_standing := now() not in ON_FLOOR
	if is_standing:
		_step(velocity, delta)
	_skeleton.position.y = -lerpf(CROUCH.x * _walks, CROUCH.y, _runs) if is_standing else 0.0
	_advance_layers(delta)
	_compose()
	_dress(delta, is_standing)
	if is_standing:
		shortfall = 0.0
		for leg: Leg in legs:
			_bend_leg(leg, delta)


# --- Os movimentos -----------------------------------------------------------------------------

func _read(name: StringName, clip: Animation) -> Layer:
	var layer := Layer.new()
	layer.name = name
	layer.clip = clip
	for track: int in clip.get_track_count():
		var bone := _skeleton.find_bone(clip.track_get_path(track).get_concatenated_subnames())
		match clip.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				layer.turns[bone] = track
			Animation.TYPE_POSITION_3D:
				layer.spots[bone] = track
	return layer


func _push(name: StringName) -> Layer:
	var layer := Layer.new()
	var known := _library[name]
	layer.name = name
	layer.clip = known.clip
	layer.turns = known.turns
	layer.spots = known.spots
	_layers.append(layer)
	return layer


func _advance_layers(delta: float) -> void:
	for layer: Layer in _layers:
		layer.time += delta * (haste if layer.name in ON_FLOOR else 1.0)
		layer.time = fmod(layer.time, layer.clip.length) if layer.name in LOOPS else minf(layer.time, layer.clip.length)
	for i: int in range(1, _layers.size()):
		var is_nose := _layers[i].name in NOSE_DOWN or _layers[i - 1].name in NOSE_DOWN
		_layers[i].weight = minf(_layers[i].weight + delta / (FADE_NOSE if is_nose else FADE), 1.0)
	while _layers.size() > 1 and _layers[1].weight >= 1.0:
		_layers.pop_front()  # já não se vê


## A pose do clipe de agora por cima da dos de antes.
func _compose() -> void:
	_has_turn.fill(0)
	_spots = _homes.duplicate()
	for layer: Layer in _layers:
		_blend(layer, layer.time, smoothstep(0.0, 1.0, layer.weight))
		if layer.name == STAND:
			# De pé e andando é um movimento só: o tronco segue a volta das patas.
			for gait: Array in [[WALK, _walks], [RUN, _runs]]:
				if gait[1] > 0.0:
					var clip := _library[gait[0]]
					_blend(clip, fposmod(_phase, 1.0) * clip.clip.length, gait[1] * smoothstep(0.0, 1.0, layer.weight))
	for bone: int in _turns.size():
		_skeleton.set_bone_pose_rotation(bone, _turns[bone] if _has_turn[bone] else _rests[bone])
		_skeleton.set_bone_pose_position(bone, _spots[bone])


## O osso que um dos dois não mexe fica como o outro diz (o andar não fala das pernas).
func _blend(layer: Layer, time: float, weight: float) -> void:
	for bone: int in layer.turns:
		var turn := layer.clip.rotation_track_interpolate(layer.turns[bone], time)
		_turns[bone] = _turns[bone].slerp(turn, weight) if _has_turn[bone] else turn
		_has_turn[bone] = 1
	for bone: int in layer.spots:
		_spots[bone] = _spots[bone].lerp(layer.clip.position_track_interpolate(layer.spots[bone], time), weight)


## O que não está nos clipes: a curva do corpo, o olhar e o rabo.
func _dress(delta: float, is_standing: bool) -> void:
	_bend = lerpf(_bend, clampf(_turning * BEND.x, -BEND.y, BEND.y) if is_standing else 0.0, _follow(delta, 6.0))
	_turn_bone(&"Torso2", Vector3.UP, _bend * 0.5)
	var wanted := Vector2(clampf(gaze.x, -NECK_YAW, NECK_YAW), clampf(gaze.y, -NECK_DOWN, NECK_UP))
	_neck = _neck.lerp(wanted, _follow(delta, NECK_SPEED))
	for bone: StringName in NECK:
		_turn_bone(bone, Vector3.UP, (_neck.x + _bend * 0.5) * NECK[bone])
		_turn_bone(bone, Vector3.LEFT.rotated(Vector3.UP, _neck.x), _neck.y * NECK[bone])
	if now() in NOSE_DOWN:
		_turn_bone(&"Head", Vector3.LEFT, sin(TAU * _layers[-1].time * NOSE.y) * NOSE.x * _layers[-1].weight)
	_wagging = move_toward(_wagging, wag, delta * 2.0)
	_wag_time += delta * WAG_RATE * lerpf(0.7, 1.0, _wagging)
	if _wagging > 0.0:
		for bone: StringName in WAG:
			# A ponta vem um pouco depois da raiz.
			_turn_bone(bone, Vector3.UP, sin(TAU * _wag_time - _skeleton.find_bone(bone) % 3 * 0.5) * WAG[bone] * _wagging)


## Gira um osso em volta de um eixo do corpo (e não do osso).
func _turn_bone(name: StringName, axis: Vector3, angle: float) -> void:
	var bone := _skeleton.find_bone(name)
	var parent := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(bone, parent.inverse() * Quaternion(axis, angle) * parent * _skeleton.get_bone_pose_rotation(bone))


# --- As patas ---------------------------------------------------------------------------------------

func _set_place(place: Transform3D) -> void:
	_place = place
	_yaw = AvatarMotion.yaw_of(place.basis)


## As quatro no lugar delas, agora.
func _plant() -> void:
	for leg: Leg in legs:
		leg.is_down = true
		leg.landed = -INF
		leg.heel = 0.0
		leg.spot = _place * leg.home
		leg.heading = _yaw


func _is_off(leg: Leg) -> bool:
	return _flat(leg.spot - _place * leg.home).length() > SETTLE or absf(wrapf(leg.heading - _yaw, -PI, PI)) > SETTLE_TURN


## A volta das patas. O ritmo é o dos metros andados; quem saiu do chão sabe onde vai pisar.
func _step(velocity: Vector3, delta: float) -> void:
	velocity = _flat(velocity)
	var speed := velocity.length()
	_walks = move_toward(_walks, smoothstep(WALKS.x, WALKS.y, speed), delta * 5.0)
	_runs = move_toward(_runs, smoothstep(RUNS.x, RUNS.y, speed), delta * 4.0)
	var hold := lerpf(HOLD.x, HOLD.y, _runs)
	var stride := minf(STRIDE_FROM + STRIDE_GROWS * speed, lerpf(STRIDE_MOST.x, STRIDE_MOST.y, _runs))
	var rate := speed / stride
	_phase += rate * delta
	var is_going := speed > WALKS.x
	var in_air := legs.filter(func(leg: Leg) -> bool: return not leg.is_down).size()
	for i: int in legs.size():
		var leg := legs[i]
		var turn := _phase - lerpf(LAND_WALK[i], LAND_RUN[i], _runs)
		var part := fposmod(turn, 1.0)
		if leg.is_down:
			var off := _flat(leg.spot - _place * leg.home).length()
			var is_turn := is_going and part >= hold and part < lerpf(hold, 1.0, 0.7) and _phase - leg.landed > 0.15
			# Fora da vez: a que o corpo deixou para trás, se a do lado apoia; ou, parado, a que ficou torta,
			# uma de cada vez.
			if is_turn or (off > (STRAIN.x if legs[i ^ 1].is_down else STRAIN.y) if is_going else in_air == 0 and _is_off(leg)):
				leg.is_down = false
				leg.done = 0.0
				leg.flight = clampf(1.0 - part, 0.25, 0.75)
				leg.from = leg.spot
				leg.from_heading = leg.heading
				in_air += 1
		if not leg.is_down:
			var pace := maxf(rate / leg.flight, 1.0 / STEP_SECONDS)
			leg.done = minf(leg.done + pace * delta, 1.0)
			var left := (1.0 - leg.done) / pace
			# Onde o corpo vai estar quando ela pisar, e mais a metade da frente do apoio.
			var yaw := _yaw + clampf(_turning * left, -0.6, 0.6)
			var landing := _place.origin + velocity * left + leg.home.rotated(Vector3.UP, yaw)
			if is_going:
				landing += velocity / speed * hold * stride * AHEAD
			# Correndo, ela arranca já depressa: o corpo não espera.
			leg.landing = leg.landing.lerp(landing, _follow(delta, 14.0)) if leg.done > pace * delta else landing
			var share := lerpf(smoothstep(0.0, 1.0, leg.done), sin(leg.done * PI / 2.0), _runs * 0.6)
			leg.spot = leg.from.lerp(leg.landing, share)
			leg.heading = lerp_angle(leg.from_heading, yaw, share)
			if leg.done >= 1.0:
				leg.is_down = true
				leg.landed = _phase
				in_air -= 1
		leg.spot.y = _place.origin.y


## Dobra a perna até a pata.
func _bend_leg(leg: Leg, delta: float) -> void:
	var spot := _place.affine_inverse() * leg.spot - _skeleton.position
	var air := 0.0 if leg.is_down else sin(PI * leg.done)
	var turn := Basis(Vector3.UP, wrapf(leg.heading - _yaw, -PI, PI))
	# O calcanhar sobe quando a pata fica para trás, e a pata se dobra no ar. O dedo não sai do lugar.
	var heel := smoothstep(HEEL_FROM.x, HEEL_FROM.y, leg.home.z - spot.z) * HEEL + air * CURL
	var toe := spot + Vector3.UP * (leg.toe_at.y + air * lerpf(LIFT.x, LIFT.y, _runs))
	var hip := _skeleton.get_bone_global_pose(leg.hip).origin
	if leg.is_back:
		heel = _unfold(hip - toe, turn, leg.end_at - leg.toe_at, heel, -HEEL_DOWN * air)
	leg.heel = move_toward(leg.heel, heel, HEEL_SPEED * delta)
	var tilt := turn * Basis(Vector3.RIGHT, leg.heel)
	var paw := toe + tilt * (leg.paw_at - leg.toe_at)
	var goal := toe + tilt * (leg.end_at - leg.toe_at)
	_set_bone(leg.paw, paw, tilt)
	_set_bone(leg.toe, toe, turn * Basis(Vector3.RIGHT, air * CURL))

	var parent := _skeleton.get_bone_parent(leg.hip)
	var side := _skeleton.get_bone_global_pose(parent).basis * _skeleton.get_bone_global_rest(parent).basis.inverse() * Vector3.RIGHT
	var upper := leg.hip_at.distance_to(leg.knee_at)
	var lower := leg.knee_at.distance_to(leg.end_at)
	var way := goal - hip
	var reach := clampf(way.length(), absf(upper - lower) * 1.001, (upper + lower) * 0.9995)
	shortfall = maxf(shortfall, absf(way.length() - reach))
	way = way.normalized()
	var along := (upper * upper - lower * lower + reach * reach) / (2.0 * reach)
	# O joelho de trás dobra para a frente, e o cotovelo, para trás.
	var out := Vector3.BACK if leg.is_back else Vector3.FORWARD
	out = (out - way * out.dot(way)).normalized()
	var knee := hip + way * along + out * sqrt(maxf(upper * upper - along * along, 0.0))
	var end := hip + way * reach
	_set_bone(leg.hip, hip, _frame(knee - hip, side) * _frame(leg.knee_at - leg.hip_at, Vector3.RIGHT).inverse())
	_set_bone(leg.knee, knee, _frame(end - knee, side) * _frame(leg.end_at - leg.knee_at, Vector3.RIGHT).inverse())
	if leg.is_back:
		_set_bone(leg.hock, end, _frame(paw - end, side) * _frame(leg.paw_at - leg.end_at, Vector3.RIGHT).inverse())


## O calcanhar mais alto, até "heel", que não dobra a perna demais. "hip" e "bone" se contam do dedo.
func _unfold(hip: Vector3, turn: Basis, bone: Vector3, heel: float, lowest: float) -> float:
	var least := lerpf(FOLD.x, FOLD.y, _runs)
	if hip.distance_to(turn * Basis(Vector3.RIGHT, heel) * bone) >= least:
		return heel
	var low := lowest
	for i: int in 7:
		var middle := (low + heel) / 2.0
		if hip.distance_to(turn * Basis(Vector3.RIGHT, middle) * bone) < least:
			heel = middle
		else:
			low = middle
	return low


## O osso neste ponto do corpo, girado assim em relação ao descanso dele.
func _set_bone(bone: int, spot: Vector3, turn: Basis) -> void:
	_skeleton.set_bone_global_pose(bone, Transform3D(turn * _skeleton.get_bone_global_rest(bone).basis, spot))


## A base de um trecho da perna: ao longo dele, e o lado para onde a junta não dobra.
static func _frame(along: Vector3, side: Vector3) -> Basis:
	var y := along.normalized()
	var x := (side - y * side.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


func _make_leg(back: bool, side: String) -> Leg:
	var leg := Leg.new()
	leg.is_back = back
	leg.hip = _skeleton.find_bone(("BackLeg" if back else "FrontUpperLeg") + side)
	leg.knee = _skeleton.find_bone(("BackUpperLeg" if back else "FrontLowerLeg") + side)
	leg.paw = _skeleton.find_bone(("IKBackLeg" if back else "IKFrontLeg") + side)
	leg.toe = _skeleton.find_bone(("FFB" if back else "FF") + side)
	leg.hip_at = _skeleton.get_bone_global_rest(leg.hip).origin
	leg.knee_at = _skeleton.get_bone_global_rest(leg.knee).origin
	leg.paw_at = _skeleton.get_bone_global_rest(leg.paw).origin
	leg.toe_at = _skeleton.get_bone_global_rest(leg.toe).origin
	leg.end_at = leg.paw_at
	if back:
		leg.hock = _skeleton.find_bone("BackLowerLeg" + side)
		leg.end_at = _skeleton.get_bone_global_rest(leg.hock).origin
	leg.home = Vector3(leg.toe_at.x, 0.0, leg.toe_at.z)
	return leg


static func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)


## Quanto do caminho se anda neste quadro, igual em qualquer taxa.
static func _follow(delta: float, speed: float) -> float:
	return 1.0 - exp(-delta * speed)
