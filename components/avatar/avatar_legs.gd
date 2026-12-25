class_name AvatarLegs
extends SkeletonModifier3D
## O QUADRIL E AS PERNAS (Fase 24.6): põe nos ossos o que o AvatarMotion
## decidiu, depois da animação. O AvatarBody cria e guarda a ordem dos modificadores.
##
## O pé manda e a perna obedece: o clipe, com o passo no tamanho e na direção certos, vai
## para o AvatarFeet, que diz onde cada pé fica no chão de verdade (24.8). O quadril se
## inclina, afunda e desce até os dois alcançarem, e a perna dobra (uma conta de dois ossos).
##
## A ordem dos modificadores mora no AvatarBody (MODIFIER_ORDER), e esta peça é a "Legs":
##   Rest → Legs → Look → Hand (24.10) → Sway (25.19) → HeadHider
##   - o tronco e a cabeça (24.9): no "Look" (AvatarLook), que parte do quadril daqui;
##   - a mão (24.10): no "Hand", depois da cabeça, para o ombro já estar no lugar.

## O quadril desce rápido para a perna alcançar, e sobe devagar.
const DROP_TIME: float = 0.035
const RISE_TIME: float = 0.09
const MAX_DROP: float = 0.40
## A perna (m) para a qual os clipes e o passo foram feitos, a do Clássico. A mais curta que ela
## nem sempre chega onde o pé devia estar.
const FULL_LEG: float = 0.80
## A menor perna (m) que ainda encurta o passo. A menor da galeria tem 28 cm. Sem este piso, um
## modelo trazido com a perna de 5 cm daria 13 passos por segundo correndo; com ele, dá 6.
const SHORTEST_LEG: float = 0.25
## A parte da perna esticada que ainda dobra (reta de todo, o joelho treme).
const REACH: float = 0.997


## O que se sabe de uma perna.
class Leg:
	var upper: int
	var lower: int
	var end: int
	## A coxa no quadril e o eixo do joelho na coxa (do descanso).
	var joint: Vector3
	var knee: Vector3


var body: AvatarBody
var motion: AvatarMotion
## Onde os pés ficam.
var feet: AvatarFeet = AvatarFeet.new()

var _legs: Array[Leg] = []
var _toes: Array[int] = []
var _hips: int
var _thigh: float
var _shin: float
var _drop: float = 0.0
var _restarts: int = -1
## Do esqueleto para o corpo (o modelo tem a escala e a frente dele).
var _to_body: Transform3D
var _scale: float = 1.0
## AvatarModel.stance: quem o põe é o AvatarBody.
var stance: float = 1.0


## Lê o esqueleto do corpo. De novo quando ele troca de modelo (25.1): os pés recomeçam.
func setup(owner_body: AvatarBody, its_motion: AvatarMotion, skeleton: Skeleton3D) -> void:
	forget()
	_legs.clear()
	body = owner_body
	motion = its_motion
	_to_body = body.global_transform.affine_inverse() * skeleton.global_transform
	_scale = _to_body.basis.get_scale().x
	_hips = skeleton.find_bone(AvatarClips.HIPS)
	var hips := _rest(skeleton, _hips)
	for names: Array in [[AvatarClips.LEFT_UPPER_LEG, AvatarClips.LEFT_LOWER_LEG, AvatarClips.LEFT_FOOT],
			[AvatarClips.RIGHT_UPPER_LEG, AvatarClips.RIGHT_LOWER_LEG, AvatarClips.RIGHT_FOOT]]:
		var leg := Leg.new()
		leg.upper = skeleton.find_bone(names[0])
		leg.lower = skeleton.find_bone(names[1])
		leg.end = skeleton.find_bone(names[2])
		var upper := _rest(skeleton, leg.upper)
		leg.joint = hips.affine_inverse() * upper.origin
		leg.knee = upper.basis.inverse() * Vector3.RIGHT
		_thigh = upper.origin.distance_to(_rest(skeleton, leg.lower).origin)
		_shin = _rest(skeleton, leg.lower).origin.distance_to(_rest(skeleton, leg.end).origin)
		_legs.append(leg)
	motion.step_scale = step_scale_of(_thigh + _shin)
	setup_feet(skeleton)


## O tamanho do passo de uma perna (m), em relação ao do Clássico: a raiz, como nos bichos de
## tamanhos diferentes. Direto na proporção, a perna curta correria para andar. A perna mais
## longa fica com o passo do clipe.
static func step_scale_of(leg: float) -> float:
	return sqrt(clampf(leg, SHORTEST_LEG, FULL_LEG) / FULL_LEG)


## Dá à peça dos pés os ossos e o descanso deste corpo.
func setup_feet(skeleton: Skeleton3D) -> void:
	var rests: Array[Array] = []
	_toes.clear()
	for i in 2:
		_toes.append(skeleton.find_bone([AvatarClips.LEFT_TOES, AvatarClips.RIGHT_TOES][i]))
		# A ponta do pé é o osso que sai dos dedos.
		var tip := skeleton.get_bone_children(_toes[i])[0]
		rests.append([_rest(skeleton, _legs[i].end), _rest(skeleton, _toes[i]), _rest(skeleton, tip)])
	feet.setup(body, motion, rests)


## Esquece onde os pés estavam: a pose parou de correr (o corpo sumiu, ou é da cama).
func forget() -> void:
	feet.forget()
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
		feet.forget()
		_drop = 0.0
	var place := body.global_transform.orthonormalized()
	var front := AvatarMotion.yaw_of(place.basis)
	var hips := _pose(skeleton, _hips)
	var legs: Array[Array] = []
	for leg in _legs:
		legs.append([_pose(skeleton, leg.upper), _pose(skeleton, leg.lower), _pose(skeleton, leg.end)])

	# O quadril: vira, inclina em volta do chão e afunda.
	var turned := Basis(Vector3.UP, wrapf(motion.hips_yaw - front, -PI, PI) * weight)
	var lean := Vector3(motion.lean.x, 0.0, motion.lean.y) * weight
	var tilt := Basis.IDENTITY
	if lean.length() > 0.0001:
		tilt = Basis((place.basis.inverse() * Vector3.UP.cross(lean)).normalized(), lean.length())
	hips = Transform3D(tilt * turned * hips.basis, tilt * turned * hips.origin)
	hips.origin.y += motion.sink * weight
	# Na dança, no sentar e no comemorar, os pés são do clipe. A trava só volta depois que o
	# gesto saiu de todo: antes, ela pegaria o pé no meio do caminho.
	var loose := body.get_gestures().feet_share()
	feet.lift_floor(place, loose, delta)
	hips.origin.y += feet.floor_lift * loose

	# Os pés, e o quanto o quadril desce para as duas pernas alcançarem.
	var along := Basis(Vector3.UP, wrapf(motion.step_yaw - front, -PI, PI) * weight)
	var homes: Array[Transform3D] = []
	var toes: Array[Transform3D] = []
	for i in 2:
		homes.append(_stride(legs[i][2], along, 1.0 - loose))
		toes.append(homes[i] * (legs[i][2] as Transform3D).affine_inverse() * _pose(skeleton, _toes[i]))
	var joints: Array[Vector3] = []
	for leg in _legs:
		joints.append(hips * leg.joint)
	var targets := feet.aim(homes, toes, joints, (_thigh + _shin) * REACH, place, weight >= 1.0 and loose <= 0.0, delta)
	for i in 2:
		targets[i] = homes[i].interpolate_with(targets[i].interpolate_with(feet.feet[i].plain, loose), weight)
	var need := 0.0
	for i in 2:
		var joint := hips * _legs[i].joint
		var away := targets[i].origin - joint
		var most := (_thigh + _shin) * REACH
		var flat := minf(Vector2(away.x, away.z).length(), most)
		need = minf(need, (targets[i].origin.y + sqrt(most * most - flat * flat) - joint.y) * feet.grip(i))
	need = maxf(need, -MAX_DROP) * (1.0 - motion.air)
	_drop = lerpf(_drop, need, AvatarMotion.follow(delta, DROP_TIME if need < _drop else RISE_TIME))
	hips.origin.y += _drop * weight
	_write(skeleton, _hips, hips)
	for i in 2:
		if _thigh + _shin < FULL_LEG and feet.weight > 0.0 and loose <= 0.0:
			targets[i] = _within_reach(i, hips * _legs[i].joint, targets[i], place, delta)
		_solve_leg(skeleton, _legs[i], legs[i], along, hips * _legs[i].joint, targets[i])
		if feet.weight > 0.0:
			# Os dedos saem do pé como ele ficou, mas virados como estão no chão.
			var toes_turn := feet.feet[i].toes_pose.basis.slerp(feet.feet[i].plain_toes.basis, loose)
			_write(skeleton, _toes[i], Transform3D(toes_turn, _pose(skeleton, _toes[i]).origin))


# --- As pernas ---------------------------------------------------------------------------

## A perna curta que não chega puxa o pé na direção da coxa: descendo um degrau, para trás, para
## dentro do de cima. Aí ele sobe até sair (AvatarFeet.keep_out). Chegando, nada muda.
func _within_reach(i: int, joint: Vector3, target: Transform3D, place: Transform3D, delta: float) -> Transform3D:
	var away := target.origin - joint
	var most := (_thigh + _shin) * REACH
	var pulled := Transform3D(target.basis, joint + away.limit_length(most))
	var lift := feet.keep_out(i, pulled, away.length() > most, place, delta)
	return target if lift <= 0.0 else pulled.translated(Vector3.UP * lift)


## O pé do clipe com o passo deste corpo: do tamanho certo e para onde se anda. Parado, os pés
## ficam mais juntos num montado ("free" = 0 num gesto em que eles são do clipe).
func _stride(clip: Transform3D, along: Basis, free: float) -> Transform3D:
	var spot := clip.origin
	spot.x *= lerpf(1.0, stance, free * (1.0 - motion.walk))
	spot.z *= lerpf(1.0, motion.stride, motion.walk * (1.0 - motion.air))
	return Transform3D(along * clip.basis, along * spot)


## A perna por IK: a coxa sai de "joint", e o pé fica em "target". O joelho dobra no
## eixo do clipe ("leg" = a coxa, a canela e o pé dele), que não se perde nem com a
## perna reta. Sem nada a mudar, a conta devolve a própria pose do clipe.
func _solve_leg(skeleton: Skeleton3D, bones: Leg, leg: Array, along: Basis, joint: Vector3, target: Transform3D) -> void:
	var upper: Transform3D = leg[0]
	var lower: Transform3D = leg[1]
	var end: Transform3D = leg[2]
	var clip_axis := upper.basis * bones.knee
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
	_write(skeleton, bones.upper, Transform3D(upper_turn * upper.basis, joint))
	_write(skeleton, bones.lower, Transform3D(lower_turn * lower.basis, knee))
	_write(skeleton, bones.end, Transform3D(target.basis, ankle))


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
