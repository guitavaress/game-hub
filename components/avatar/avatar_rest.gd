class_name AvatarRest
extends SkeletonModifier3D
## AS POSES DE SENTAR E DEITAR do avatar (Fase 23.12). O modelo da Quaternius não
## tem um clipe de deitar: estas poses são contas feitas no esqueleto, depois da
## animação (como o HeadHider do AvatarBody). O AvatarBody cria e liga (set_rest).
##
## "amount" é o quanto o corpo já deitou, e é o único número da pose:
##   0 = em pé (a animação de sempre), 1 = sentado na beirada, 2 = deitado.
## O mesmo número dá sempre a mesma pose: é por isso que a visita consegue
## mostrar o amigo deitado sem mandar nenhum osso pela rede.
##
## O referencial é o do corpo (AvatarBody): a origem no chão, embaixo do quadril,
## e a frente no +Z. Sentando, a origem anda SIT_BACK para trás (quem move o corpo
## é a cama) e os pés ficam onde estavam. Deitado, o corpo fica de barriga para
## cima, com a cabeça no -Z e os pés no +Z.
##
## Pronto para VR (o corpo vem de IK): na descida, as pernas seguem um alvo (o pé
## no chão) por uma conta de dois ossos. O resto são ângulos no plano do corpo.

## Quanto (m) a origem do corpo recua de "em pé" até "sentado".
const SIT_BACK: float = 0.39
## Do quadril ao meio da cabeça, deitado (m).
const HIPS_TO_HEAD: float = 0.7
## A altura do osso do quadril: em pé; e acima do colchão, sentado e deitado.
const HIPS_STANDING: float = 0.85
const HIPS_ON_SEAT: float = 0.15
const HIPS_ON_BED: float = 0.11
## A altura do tornozelo no chão, e quanto a coxa sai abaixo do osso do quadril.
const ANKLE_HEIGHT: float = 0.06
const HIP_JOINT_DROP: float = 0.06
## A mistura com a animação: abaixo do primeiro valor a pose não aparece (quem só
## passa ao lado da cama não dobra os joelhos); acima do segundo, é toda dela.
const BLEND_FROM: float = 0.12
const BLEND_TO: float = 0.45

## Os ossos que a pose escreve, do pai para o filho: [osso, o osso para onde ele
## aponta, a parte do corpo que o gira]. O descanso do modelo é uma T reta (Fase
## 24.5): nenhum osso precisa de um giro só dele.
const BONES: Array[Array] = [
	[AvatarClips.HIPS, &"", "torso"],
	[AvatarClips.SPINE, AvatarClips.CHEST, "torso"],
	[AvatarClips.CHEST, AvatarClips.UPPER_CHEST, "torso"],
	[AvatarClips.UPPER_CHEST, AvatarClips.NECK, "chest"],
	[AvatarClips.NECK, AvatarClips.HEAD, "neck"],
	[AvatarClips.HEAD, AvatarClips.HEAD_TOP, "head"],
	[AvatarClips.LEFT_SHOULDER, &"", "chest"],
	[AvatarClips.LEFT_UPPER_ARM, AvatarClips.LEFT_LOWER_ARM, "chest"],
	[AvatarClips.LEFT_LOWER_ARM, AvatarClips.LEFT_HAND, "chest"],
	[AvatarClips.RIGHT_SHOULDER, &"", "chest"],
	[AvatarClips.RIGHT_UPPER_ARM, AvatarClips.RIGHT_LOWER_ARM, "chest"],
	[AvatarClips.RIGHT_LOWER_ARM, AvatarClips.RIGHT_HAND, "chest"],
	[AvatarClips.LEFT_UPPER_LEG, AvatarClips.LEFT_LOWER_LEG, "thigh"],
	[AvatarClips.LEFT_LOWER_LEG, AvatarClips.LEFT_FOOT, "shin"],
	[AvatarClips.LEFT_FOOT, AvatarClips.LEFT_TOES, "foot"],
	[AvatarClips.RIGHT_UPPER_LEG, AvatarClips.RIGHT_LOWER_LEG, "thigh"],
	[AvatarClips.RIGHT_LOWER_LEG, AvatarClips.RIGHT_FOOT, "shin"],
	[AvatarClips.RIGHT_FOOT, AvatarClips.RIGHT_TOES, "foot"],
]
## Para onde cada osso aponta, como se o corpo estivesse em pé e reto (+X = a
## esquerda dele): [sentado, deitado]. A parte do corpo gira isto depois.
const AIMS: Dictionary[StringName, Array] = {
	AvatarClips.SPINE: [Vector3(0.0, 1.0, 0.0), Vector3(0.0, 1.0, 0.0)],
	AvatarClips.CHEST: [Vector3(0.0, 1.0, 0.05), Vector3(0.0, 1.0, 0.0)],
	AvatarClips.UPPER_CHEST: [Vector3(0.0, 1.0, 0.12), Vector3(0.0, 1.0, 0.0)],
	AvatarClips.NECK: [Vector3(0.0, 1.0, 0.2), Vector3(0.0, 1.0, 0.0)],
	AvatarClips.HEAD: [Vector3(0.0, 1.0, 0.15), Vector3(0.0, 1.0, 0.1)],
	# Sentado, as mãos nas coxas. Deitado, a mão esquerda na barriga e o braço
	# direito ao longo do corpo.
	AvatarClips.LEFT_UPPER_ARM: [Vector3(0.3, -0.95, 0.12), Vector3(0.42, -0.9, -0.02)],
	AvatarClips.LEFT_LOWER_ARM: [Vector3(-0.12, -0.5, 0.85), Vector3(-0.78, -0.4, 0.42)],
	AvatarClips.RIGHT_UPPER_ARM: [Vector3(-0.3, -0.95, 0.12), Vector3(-0.32, -0.94, -0.02)],
	AvatarClips.RIGHT_LOWER_ARM: [Vector3(0.12, -0.5, 0.85), Vector3(-0.1, -0.99, 0.02)],
	AvatarClips.LEFT_UPPER_LEG: [Vector3(0.12, -1.0, 0.0), Vector3(0.08, -1.0, 0.0)],
	AvatarClips.LEFT_LOWER_LEG: [Vector3(0.02, -1.0, 0.0), Vector3(0.06, -1.0, 0.0)],
	AvatarClips.LEFT_FOOT: [Vector3(0.2, -0.45, 1.0), Vector3(0.35, -0.3, 1.0)],
	AvatarClips.RIGHT_UPPER_LEG: [Vector3(-0.12, -1.0, 0.0), Vector3(-0.08, -1.0, 0.0)],
	AvatarClips.RIGHT_LOWER_LEG: [Vector3(-0.02, -1.0, 0.0), Vector3(-0.06, -1.0, 0.0)],
	AvatarClips.RIGHT_FOOT: [Vector3(-0.2, -0.45, 1.0), Vector3(-0.35, -0.3, 1.0)],
}

## O corpo dono do esqueleto (o AvatarBody).
var body: AvatarBody
## O quanto já deitou (0 em pé, 1 sentado, 2 deitado).
var amount: float = 0.0
## A altura do tampo do colchão, acima do chão (m).
var mattress_top: float = 0.45

## Quanto (m) o colo é mais alto que o de um corpo médio (AvatarModel.lap): a mão sobe isto.
var lap: float = 0.0

## O esqueleto na pose de descanso, no referencial do corpo (lido uma vez):
## osso → o giro dele, a direção para onde aponta e o pai.
var _rest: Dictionary[StringName, Dictionary] = {}
var _thigh: float = 0.4
var _shin: float = 0.4


## O corpo trocou de modelo (25.1): o descanso é lido de novo na próxima pose.
func forget_skeleton() -> void:
	_rest.clear()


## Os ângulos (graus) de cada parte do corpo para um "amount", no plano do
## corpo: 0 = em pé; 90 = deitado (o tronco cai para trás, a perna sobe para a
## frente). Mais "hips", a altura do quadril (m).
func angles(at: float) -> Dictionary:
	var sit := clampf(at, 0.0, 1.0)
	var lie := clampf(at - 1.0, 0.0, 1.0)
	var hips := lerpf(HIPS_STANDING, mattress_top + HIPS_ON_SEAT, sit)
	var legs := _leg_angles(hips - HIP_JOINT_DROP, SIT_BACK * sit)
	# Quem senta se inclina para a frente na descida e endireita no fim.
	var torso := -30.0 * sin(PI * sit)
	var foot := 0.0
	if lie > 0.0:
		hips = lerpf(hips, mattress_top + HIPS_ON_BED, lie)
		torso = 90.0 * smoothstep(0.0, 1.0, lie)
		# As pernas sobem antes de o corpo girar (a cama gira depois): os pés passam
		# por cima da beirada, e não por dentro dela.
		legs.x = lerpf(legs.x, 90.0, lie) + 22.0 * sin(PI * lie)
		legs.y = lerpf(legs.y, 90.0, smoothstep(0.0, 0.55, lie))
		foot = 62.0 * lie
	return {"hips": hips, "torso": torso, "chest": torso - 9.0 * lie, "neck": torso - 34.0 * lie,
		"head": torso - 16.0 * lie, "thigh": legs.x, "shin": legs.y, "foot": foot}


## A perna por IK: com a coxa saindo a "joint" m do chão e o tornozelo a
## "forward" m na frente dela, no chão, os ângulos (graus) da coxa e da canela.
func _leg_angles(joint: float, forward: float) -> Vector2:
	var drop := joint - ANKLE_HEIGHT
	var reach := clampf(Vector2(forward, drop).length(), 0.05, _thigh + _shin - 0.002)
	var line := atan2(forward, drop)
	var at_hip := acos(clampf((_thigh * _thigh + reach * reach - _shin * _shin) / (2.0 * _thigh * reach), -1.0, 1.0))
	var at_ankle := acos(clampf((_shin * _shin + reach * reach - _thigh * _thigh) / (2.0 * _shin * reach), -1.0, 1.0))
	return Vector2(rad_to_deg(line + at_hip), rad_to_deg(line - at_ankle))


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or body == null or amount <= 0.0:
		return
	var weight := smoothstep(BLEND_FROM, BLEND_TO, amount)
	if weight <= 0.0:
		return
	# Do corpo para o esqueleto (o modelo vem noutra escala e virado de lado).
	var to_skeleton := skeleton.global_transform.affine_inverse() * body.global_transform
	if _rest.is_empty():
		_read_rest(skeleton, to_skeleton)
	var turn := to_skeleton.basis.orthonormalized()
	var pose := angles(amount)
	var lie := clampf(amount - 1.0, 0.0, 1.0)
	var done: Dictionary[int, Basis] = {}
	var waving := body.get_gestures().clip_share() if body.get_gestures().arm_only else 0.0
	for entry in BONES:
		var bone_name: StringName = entry[0]
		var rest: Dictionary = _rest[bone_name]
		var tilt := Basis(Vector3.RIGHT, -deg_to_rad(float(pose[entry[2]])))
		var straight := tilt
		if AIMS.has(bone_name):
			var aims: Array = AIMS[bone_name]
			var sat: Vector3 = aims[0]
			if lap > 0.0 and bone_name in [AvatarClips.LEFT_LOWER_ARM, AvatarClips.RIGHT_LOWER_ARM]:
				sat += Vector3.UP * lap / float(rest["length"])
			var wanted := (tilt * sat.lerp(aims[1], lie)).normalized()
			var now := (straight * (rest["aim"] as Vector3)).normalized()
			straight = Basis(Quaternion(now, wanted)) * straight
		var target := turn * straight * (rest["basis"] as Basis)
		var bone: int = rest["bone"]
		var parent: int = skeleton.get_bone_parent(bone)
		done[bone] = target
		var share := weight
		if waving > 0.0 and bone_name in AvatarClips.WAVE_BONES:
			share *= 1.0 - waving  # o braço que acena é do clipe
		var local := (done[parent].inverse() * target if done.has(parent) else target).get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(local, share))
	var hips: int = _rest[AvatarClips.HIPS]["bone"]
	var spot := to_skeleton * Vector3(0.0, float(pose["hips"]), 0.0)
	skeleton.set_bone_pose_position(hips, skeleton.get_bone_pose_position(hips).lerp(spot, weight))


## Lê a pose de descanso uma vez: o giro e a direção de cada osso no corpo, e o
## comprimento da coxa e da canela (m).
func _read_rest(skeleton: Skeleton3D, to_skeleton: Transform3D) -> void:
	var to_body := to_skeleton.affine_inverse()
	for entry in BONES:
		var bone := skeleton.find_bone(entry[0])
		var place := to_body * skeleton.get_bone_global_rest(bone)
		var aim := Vector3.UP
		if not (entry[1] as StringName).is_empty():
			var tip := to_body * skeleton.get_bone_global_rest(skeleton.find_bone(entry[1]))
			aim = tip.origin - place.origin
		if entry[0] == AvatarClips.LEFT_UPPER_LEG:
			_thigh = aim.length()
		elif entry[0] == AvatarClips.LEFT_LOWER_LEG:
			_shin = aim.length()
		_rest[entry[0]] = {"bone": bone, "basis": place.basis.orthonormalized(), "aim": aim.normalized(), "length": aim.length()}
