class_name AvatarLegs
extends SkeletonModifier3D
## O QUADRIL, AS PERNAS E O TRONCO (Fase 24.6): põe nos ossos o que o AvatarMotion
## decidiu, depois da animação. O AvatarBody cria e guarda a ordem dos modificadores.
##
## O pé manda e a perna obedece: cada pé tem um alvo (o do clipe, com o passo no
## tamanho e na direção certos), o quadril se inclina e afunda, e a perna dobra para o
## pé chegar ao alvo (uma conta de dois ossos). Parado, o pé fica plantado no mundo
## enquanto o quadril gira, e só sai dali num passinho.
##
## A ordem dos modificadores mora no AvatarBody (MODIFIER_ORDER), e esta peça é a "Legs":
##   Rest → Legs → Feet (24.8) → Look (24.9) → Hand (24.10) → HeadHider
##   - os pés (24.8): o chão aqui é o plano do corpo. O raio de cada pé entra no
##     _above_floor, e a trava do contato, entre o alvo (_aim_foot) e a perna
##     (_solve_leg); se virar uma peça à parte, o lugar dela é o "Feet";
##   - o tronco e a cabeça (24.9): hoje só o giro, no fim desta conta; o limite e a
##     altura do olhar entram no "Look", depois dos pés;
##   - a mão (24.10): no "Hand", depois da cabeça, para o ombro já estar no lugar.

## O passinho do giro parado: quanto dura (s), quanto sobe (m) e o desvio que o começa.
const STEP_SECONDS: float = 0.24
const STEP_HEIGHT: float = 0.07
const STEP_DISTANCE: float = 0.09
const STEP_TURN: float = deg_to_rad(28.0)
## Um pé plantado mais longe que isto (m) não é um passo: ele volta ao lugar já.
const LOST_DISTANCE: float = 0.9
## Quanto (s) o pé plantado leva para voltar ao clipe quando se começa a andar.
const RELEASE_SECONDS: float = 0.16
## Do tornozelo ao fim do calcanhar (m).
const HEEL: float = 0.065
## O quadril desce rápido para a perna alcançar, e sobe devagar.
const DROP_TIME: float = 0.035
const RISE_TIME: float = 0.09
const MAX_DROP: float = 0.35
## A parte da perna esticada que ainda dobra (reta de todo, o joelho treme).
const REACH: float = 0.997
const TRUNK: Array[StringName] = [AvatarClips.SPINE, AvatarClips.CHEST, AvatarClips.UPPER_CHEST]
const NECK_AND_HEAD: Array[StringName] = [AvatarClips.NECK, AvatarClips.HEAD]


## O que se sabe de um pé.
class Foot:
	var upper: int
	var lower: int
	var end: int
	## A coxa no quadril, o eixo do joelho na coxa e a frente do pé no pé (do descanso).
	var joint: Vector3
	var knee: Vector3
	var toes: Vector3
	## A sola, no espaço do pé: debaixo do calcanhar e da base dos dedos.
	var sole: Array[Vector3] = []
	## Plantado: onde e para onde aponta (no mundo), e o quanto isso ainda vale.
	var hold: float = 0.0
	var spot: Vector3
	var heading: float
	## O passinho (0 a 1; -1 = nenhum) e de onde ele saiu.
	var step: float = -1.0
	var from_spot: Vector3
	var from_heading: float


var body: AvatarBody
var motion: AvatarMotion

var _feet: Array[Foot] = []
var _hips: int
var _thigh: float
var _shin: float
var _drop: float = 0.0
var _was_walking: bool = false
var _restarts: int = -1
## Do esqueleto para o corpo (o modelo tem a escala e a frente dele).
var _to_body: Transform3D
var _scale: float = 1.0


func setup(owner_body: AvatarBody, its_motion: AvatarMotion, skeleton: Skeleton3D) -> void:
	body = owner_body
	motion = its_motion
	_to_body = body.global_transform.affine_inverse() * skeleton.global_transform
	_scale = _to_body.basis.get_scale().x
	_hips = skeleton.find_bone(AvatarClips.HIPS)
	var hips := _rest(skeleton, _hips)
	for names: Array in [[AvatarClips.LEFT_UPPER_LEG, AvatarClips.LEFT_LOWER_LEG, AvatarClips.LEFT_FOOT, AvatarClips.LEFT_TOES],
			[AvatarClips.RIGHT_UPPER_LEG, AvatarClips.RIGHT_LOWER_LEG, AvatarClips.RIGHT_FOOT, AvatarClips.RIGHT_TOES]]:
		var foot := Foot.new()
		foot.upper = skeleton.find_bone(names[0])
		foot.lower = skeleton.find_bone(names[1])
		foot.end = skeleton.find_bone(names[2])
		var upper := _rest(skeleton, foot.upper)
		var end := _rest(skeleton, foot.end)
		foot.joint = hips.affine_inverse() * upper.origin
		foot.knee = upper.basis.inverse() * Vector3.RIGHT
		foot.toes = end.basis.inverse() * Vector3.BACK
		var ball := _rest(skeleton, skeleton.find_bone(names[3])).origin
		for spot: Vector3 in [end.origin + Vector3.FORWARD * HEEL, ball]:
			foot.sole.append(end.affine_inverse() * Vector3(spot.x, 0.0, spot.z))
		_thigh = upper.origin.distance_to(_rest(skeleton, foot.lower).origin)
		_shin = _rest(skeleton, foot.lower).origin.distance_to(end.origin)
		_feet.append(foot)


## O corpo saltou de lugar: os pés plantados vão junto.
func carry(moved: Transform3D) -> void:
	for foot in _feet:
		foot.spot = moved * foot.spot
		foot.from_spot = moved * foot.from_spot
		var turn := AvatarMotion.yaw_of(moved.basis)
		foot.heading += turn
		foot.from_heading += turn


## Esquece onde os pés estavam: a pose parou de correr (o corpo sumiu, ou é da cama).
func forget() -> void:
	_restarts = -1


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	# Sentando e deitando, a pose da cama vence (AvatarRest).
	var weight := 1.0 - smoothstep(AvatarRest.BLEND_FROM, AvatarRest.BLEND_TO, body.get_rest())
	if skeleton == null or weight <= 0.0:
		forget()
		return
	if _restarts != motion.restarts:
		_restarts = motion.restarts
		for foot in _feet:
			foot.hold = 0.0
			foot.step = -1.0
		_drop = 0.0
		_was_walking = true
	var place := body.global_transform.orthonormalized()
	var front := AvatarMotion.yaw_of(place.basis)
	var hips := _pose(skeleton, _hips)
	var clip: Array[Transform3D] = []
	var legs: Array[Array] = []
	for foot in _feet:
		clip.append(_pose(skeleton, foot.end))
		legs.append([_pose(skeleton, foot.upper), _pose(skeleton, foot.lower), clip[-1]])

	# O quadril: vira, inclina em volta do chão e afunda.
	var turned := Basis(Vector3.UP, wrapf(motion.hips_yaw - front, -PI, PI) * weight)
	var lean := Vector3(motion.lean.x, 0.0, motion.lean.y) * weight
	var tilt := Basis.IDENTITY
	if lean.length() > 0.0001:
		tilt = Basis((place.basis.inverse() * Vector3.UP.cross(lean)).normalized(), lean.length())
	hips = Transform3D(tilt * turned * hips.basis, tilt * turned * hips.origin)
	hips.origin.y += motion.sink * weight

	# Os pés, e o quanto o quadril desce para as duas pernas alcançarem.
	var along := Basis(Vector3.UP, wrapf(motion.step_yaw - front, -PI, PI) * weight)
	var targets: Array[Transform3D] = []
	for i in 2:
		targets.append(_aim_foot(i, _stride(clip[i], along), place, weight, delta))
		targets[i].origin.y += _above_floor(_feet[i], targets[i]) * weight
	_was_walking = motion.walking
	var need := 0.0
	for i in 2:
		var joint := hips * _feet[i].joint
		var away := targets[i].origin - joint
		var most := (_thigh + _shin) * REACH
		var flat := minf(Vector2(away.x, away.z).length(), most)
		need = minf(need, targets[i].origin.y + sqrt(most * most - flat * flat) - joint.y)
	need = maxf(need, -MAX_DROP) * (1.0 - motion.air)
	_drop = lerpf(_drop, need, AvatarMotion.follow(delta, DROP_TIME if need < _drop else RISE_TIME))
	hips.origin.y += _drop * weight
	_write(skeleton, _hips, hips)
	for i in 2:
		_solve_leg(skeleton, _feet[i], legs[i], along, hips * _feet[i].joint, targets[i])

	# O tronco e a cabeça voltam para onde se olha.
	var trunk := wrapf(motion.trunk_yaw - motion.hips_yaw, -PI, PI) * weight
	var head := wrapf(motion.head_yaw - motion.hips_yaw, -PI, PI) * weight - trunk
	for bone in TRUNK:
		_twist(skeleton, bone, trunk / TRUNK.size())
	for bone in NECK_AND_HEAD:
		_twist(skeleton, bone, head / NECK_AND_HEAD.size())


# --- Os pés ------------------------------------------------------------------------------

## O pé do clipe com o passo deste corpo: do tamanho certo e para onde se anda.
func _stride(clip: Transform3D, along: Basis) -> Transform3D:
	var spot := clip.origin
	spot.z *= lerpf(1.0, motion.stride, motion.walk * (1.0 - motion.air))
	return Transform3D(along * clip.basis, along * spot)


## Onde o pé fica: "home" é o lugar dele no clipe (no corpo). Andando, é lá. Parado,
## ele fica plantado onde estava, e vai para lá num passinho quando o desvio é grande.
func _aim_foot(i: int, home: Transform3D, place: Transform3D, weight: float, delta: float) -> Transform3D:
	var foot := _feet[i]
	var ground := place * home
	var toes := ground.basis * foot.toes
	var heading := atan2(toes.x, toes.z)
	if motion.walking or motion.air > 0.0 or weight < 1.0:
		foot.step = -1.0
		foot.hold = move_toward(foot.hold, 0.0, delta / RELEASE_SECONDS)
	else:
		if foot.hold <= 0.0:
			foot.spot = ground.origin
			foot.heading = heading
		elif _was_walking:
			# Parou de novo antes de soltar: planta onde o pé está.
			var held := smoothstep(0.0, 1.0, foot.hold)
			foot.spot = ground.origin.lerp(foot.spot, held)
			foot.heading = lerp_angle(heading, foot.heading, held)
		foot.hold = 1.0
	var lift := 0.0
	if foot.hold >= 1.0:
		lift = _shuffle(foot, _feet[1 - i], ground.origin, heading, delta)
	if foot.hold <= 0.0:
		return home
	var hold := smoothstep(0.0, 1.0, foot.hold)
	var shown := ground.origin.lerp(foot.spot, hold)
	shown.y = ground.origin.y + lift
	var turn := wrapf(foot.heading - heading, -PI, PI) * hold
	return place.affine_inverse() * Transform3D(Basis(Vector3.UP, turn) * ground.basis, shown)


## Quanto (m) o pé tem de subir para a sola não entrar no chão: a mistura do parado com
## o andar o afundava. O chão é o plano do corpo; a 24.8 põe o raio de cada pé aqui.
func _above_floor(foot: Foot, target: Transform3D) -> float:
	return maxf(0.0, -minf((target * foot.sole[0]).y, (target * foot.sole[1]).y))


## O passinho: um pé por vez. Devolve quanto (m) ele está no alto.
func _shuffle(foot: Foot, other: Foot, home: Vector3, heading: float, delta: float) -> float:
	var off := Vector2(foot.spot.x - home.x, foot.spot.z - home.z).length()
	var crooked := absf(wrapf(foot.heading - heading, -PI, PI))
	if off > LOST_DISTANCE:
		foot.spot = home
		foot.heading = heading
		foot.step = -1.0
		return 0.0
	if foot.step < 0.0:
		if other.step >= 0.0 or (off < STEP_DISTANCE and crooked < STEP_TURN):
			return 0.0
		foot.step = 0.0
		foot.from_spot = foot.spot
		foot.from_heading = foot.heading
	foot.step = minf(foot.step + delta / STEP_SECONDS, 1.0)
	var done := smoothstep(0.0, 1.0, foot.step)
	foot.spot = foot.from_spot.lerp(home, done)
	foot.heading = lerp_angle(foot.from_heading, heading, done)
	var lift := STEP_HEIGHT * sin(PI * foot.step)
	if foot.step >= 1.0:
		foot.step = -1.0
		motion.foot_landed()
	return lift


## A perna por IK: a coxa sai de "joint", e o pé fica em "target". O joelho dobra no
## eixo do clipe ("leg" = a coxa, a canela e o pé dele), que não se perde nem com a
## perna reta. Sem nada a mudar, a conta devolve a própria pose do clipe.
func _solve_leg(skeleton: Skeleton3D, foot: Foot, leg: Array, along: Basis, joint: Vector3, target: Transform3D) -> void:
	var upper: Transform3D = leg[0]
	var lower: Transform3D = leg[1]
	var end: Transform3D = leg[2]
	var clip_axis := upper.basis * foot.knee
	var away := target.origin - joint
	var reach := clampf(away.length(), 0.15, (_thigh + _shin) * REACH)
	var line := away.normalized()
	var axis := along * clip_axis
	axis = (axis - line * axis.dot(line)).normalized()
	var bend := acos(clampf((_thigh * _thigh + reach * reach - _shin * _shin) / (2.0 * _thigh * reach), -1.0, 1.0))
	var knee := joint + line.rotated(axis, -bend) * _thigh
	var ankle := joint + line * reach
	var upper_turn := _frame(knee - joint, axis) * _frame(lower.origin - upper.origin, clip_axis).transposed()
	var lower_turn := _frame(ankle - knee, axis) * _frame(end.origin - lower.origin, clip_axis).transposed()
	_write(skeleton, foot.upper, Transform3D(upper_turn * upper.basis, joint))
	_write(skeleton, foot.lower, Transform3D(lower_turn * lower.basis, knee))
	_write(skeleton, foot.end, Transform3D(target.basis, ankle))


## Uma parte da perna como base: ela aponta para "down", e o joelho dobra em "axis".
static func _frame(down: Vector3, axis: Vector3) -> Basis:
	var y := -down.normalized()
	var x := (axis - y * axis.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


# --- Os ossos, no espaço do corpo e em metros --------------------------------------------------

func _rest(skeleton: Skeleton3D, bone: int) -> Transform3D:
	var rest := _to_body * skeleton.get_bone_global_rest(bone)
	return Transform3D(rest.basis.orthonormalized(), rest.origin)


func _pose(skeleton: Skeleton3D, bone: int) -> Transform3D:
	var pose := _to_body * skeleton.get_bone_global_pose(bone)
	return Transform3D(pose.basis.orthonormalized(), pose.origin)


func _write(skeleton: Skeleton3D, bone: int, pose: Transform3D) -> void:
	var local := _to_body.affine_inverse() * pose
	skeleton.set_bone_global_pose(bone, Transform3D(local.basis.orthonormalized(), local.origin))


## Gira um osso (e o que sai dele) em volta da vertical.
func _twist(skeleton: Skeleton3D, bone_name: StringName, angle: float) -> void:
	if absf(angle) < 0.0005:
		return
	var bone := skeleton.find_bone(bone_name)
	var pose := _pose(skeleton, bone)
	_write(skeleton, bone, Transform3D(Basis(Vector3.UP, angle) * pose.basis, pose.origin))
