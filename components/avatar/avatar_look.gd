class_name AvatarLook
extends SkeletonModifier3D
## O OLHAR DO CORPO (Fase 24.9): o tronco e a cabeça viram para um ponto do mundo, ou
## para a frente, com limite de ângulo e de velocidade. É a peça "Look" da ordem dos
## modificadores: vem depois do quadril e das pernas, que ela não mexe. O AvatarBody cria
## (look_at_point, look_ahead); serve também ao corpo que nunca anda (o amigo parado).
##
## As contas (advance) correm mesmo com o corpo escondido; os ossos, só à vista. No corpo
## que nunca anda, elas param sozinhas quando a cabeça já voltou para a frente (active).
## A direção do olhar mora no MUNDO: enquanto o quadril gira, a cabeça fica no ponto.
##
## Também é aqui que se lê a cabeça para a câmera da primeira pessoa (walk_head): logo
## depois da animação, antes de qualquer modificador. Assim só o passo balança a câmera, e
## nunca o olhar, a mão na porta, o giro ou o quadril que desce na escada.

## Até onde a cabeça vira, a partir do quadril: para o lado, para cima e para baixo.
const YAW_MAX: float = deg_to_rad(75.0)
const UP_MAX: float = deg_to_rad(45.0)
const DOWN_MAX: float = deg_to_rad(50.0)
## A cabeça e o tronco não viram mais rápido que isto (rad/s).
const SPEED_MAX: float = 10.0
## Em quanto tempo (s) cada um chega, e a parte do giro e da altura que é do tronco.
const HEAD_TIME: float = 0.05
const TRUNK_TIME: float = 0.12
const TRUNK_TURN: float = 0.55
const TRUNK_BEND: float = 0.2
## A parte do giro do tronco que sobra a quem está sentado (AvatarBody.greets_anywhere).
const SEATED_TRUNK: float = 0.3
## Quanto da cabeça é o olhar, e não a animação (que parada olha 13° para baixo).
## No corpo que nunca anda, isso entra e sai aos poucos (s): sem estalo ao começar a olhar.
const HEAD_STEADY: float = 0.75
const STEADY_TIME: float = 0.25
## Mais perto da frente que isto (rad), a cabeça já voltou.
const HOME: float = 0.002
## O ponto quase nas costas não troca a cabeça de lado (rad, de cada lado das costas).
const BEHIND: float = deg_to_rad(30.0)
## Os ossos que viram, de baixo para cima; os três primeiros são o tronco.
const BONES: Array[StringName] = [AvatarClips.SPINE, AvatarClips.CHEST, AvatarClips.UPPER_CHEST, AvatarClips.NECK, AvatarClips.HEAD]
const TRUNK_BONES: int = 3
## Na primeira pessoa (sem cabeça), o braço balança só esta parte: inteiro, a mão chegava
## ao meio da tela de quem olha para baixo correndo ou de lado. E como ele pende (o lado
## de fora, a altura e a frente), o braço e o antebraço.
const FIRST_PERSON_SWING: float = 0.45
const ARM_HANGS: Vector3 = Vector3(0.18, -1.0, 0.0)
const FOREARM_HANGS: Vector3 = Vector3(0.08, -1.0, 0.25)

var body: AvatarBody
## Para onde se olha, no mundo (INF = para a frente do corpo).
var point: Vector3 = Vector3.INF
## Onde a animação do passo deixou a cabeça (m), no espaço do quadril (+Z = a frente dele),
## na última pose. INF = não há passo: acabou de chegar, está escondido, na cama ou num gesto.
var walk_head: Vector3 = Vector3.INF

## O giro (rad, no mundo) e a altura (rad) da cabeça e do tronco agora.
var _head: Vector2 = Vector2.ZERO
var _trunk: Vector2 = Vector2.ZERO
var _front: float = 0.0
var _hips_turn: float = 0.0
var _steady: float = 0.0
var _fresh: bool = false
var _to_body: Transform3D
## A altura da cabeça e o giro dela no descanso, no espaço do corpo.
var _rest_height: float
var _rest_basis: Basis
## Índices em cache dos ossos de BONES (evita 10 find_bone por quadro em cada amigo, Fase 28.14).
var _bone_ids: PackedInt32Array = PackedInt32Array()
var _head_bone: int = -1


## Lê o esqueleto do corpo. De novo quando ele troca de modelo (25.1): o olhar segue o mesmo.
func setup(owner_body: AvatarBody, skeleton: Skeleton3D) -> void:
	body = owner_body
	_to_body = body.global_transform.affine_inverse() * skeleton.global_transform
	_head_bone = skeleton.find_bone(AvatarClips.HEAD)
	_bone_ids.resize(BONES.size())
	for i: int in BONES.size():
		_bone_ids[i] = skeleton.find_bone(BONES[i])
	var rest := _to_body * skeleton.get_bone_global_rest(_head_bone)
	_rest_height = rest.origin.y
	_rest_basis = rest.basis.orthonormalized()
	walk_head = Vector3.INF


## Começa a contar, a partir da frente do corpo.
func wake() -> void:
	if active:
		return
	active = true
	_front = AvatarMotion.yaw_of(body.global_basis.orthonormalized())
	_head = Vector2(_front, 0.0)
	_trunk = _head


## Chegou a um lugar novo: a próxima conta já começa no alvo.
func forget() -> void:
	_fresh = true
	walk_head = Vector3.INF


## O corpo saltou de lugar, girando "turn" (rad): o olhar vai junto.
func carry(turn: float) -> void:
	_head.x += turn
	_trunk.x += turn


## "walks" = o corpo anda: o quadril vira, e a conta não para.
func advance(delta: float, walks: bool) -> void:
	if not active:
		return
	var place := body.global_transform.orthonormalized()
	_front = AvatarMotion.yaw_of(place.basis)
	_hips_turn = body.get_hips_turn()
	var hips := _front + _hips_turn
	var way := point - place * Vector3(0.0, _rest_height, 0.0)
	var turn := wrapf(_front - hips, -PI, PI)
	var height := 0.0
	if point.is_finite() and Vector2(way.x, way.z).length() > 0.01:
		turn = wrapf(atan2(way.x, way.z) - hips, -PI, PI)
		height = clampf(asin(way.normalized().y), -DOWN_MAX, UP_MAX)
	var side := wrapf(_head.x - hips, -PI, PI)
	if not _fresh and absf(turn) > PI - BEHIND and signf(turn) != signf(side):
		turn = -turn
	turn = clampf(turn, -YAW_MAX, YAW_MAX)
	_head = _chase(_head, hips, Vector2(turn, height), YAW_MAX, HEAD_TIME, delta)
	_trunk = _chase(_trunk, hips, Vector2(turn * TRUNK_TURN, height * TRUNK_BEND), YAW_MAX * TRUNK_TURN, TRUNK_TIME, delta)
	if body.is_head_hidden():
		# Sem atraso: numa meia-volta, o ombro atrasado passaria na frente da câmera.
		_trunk.x = hips + turn * TRUNK_TURN
	var steady := 1.0 if walks or point.is_finite() else 0.0
	_steady = steady if _fresh else move_toward(_steady, steady, delta / STEADY_TIME)
	_fresh = false
	if steady == 0.0 and _steady == 0.0 and maxf(_off(_head), _off(_trunk)) < HOME:
		active = false


## Quanto (rad) falta para a frente do corpo que não anda.
func _off(now: Vector2) -> float:
	return Vector2(_relative(now.x), now.y).length()


## Leva "now" até "goal" (o giro a partir do quadril), sem passar da velocidade nem de "most".
func _chase(now: Vector2, hips: float, goal: Vector2, most: float, time: float, delta: float) -> Vector2:
	if _fresh:
		return Vector2(hips + goal.x, goal.y)
	var step := Vector2(wrapf(hips + goal.x - now.x, -PI, PI), goal.y - now.y) * AvatarMotion.follow(delta, time)
	now += step.limit_length(SPEED_MAX * delta)
	return Vector2(hips + clampf(wrapf(now.x - hips, -PI, PI), -most, most), now.y)


## Lê a cabeça da animação, antes de os modificadores virarem, inclinarem e descerem o
## quadril: aqui só está o balanço do passo.
func read_walk() -> void:
	walk_head = Vector3.INF
	if body.get_rest() < AvatarRest.BLEND_TO and body.get_gestures().weight <= 0.0:
		var skeleton := get_skeleton()
		walk_head = _to_body * skeleton.get_bone_global_pose(_head_bone).origin


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	# Sentando e deitando, a pose da cama vence (AvatarRest).
	# E na dança a cabeça e o tronco são do clipe (AvatarGestures).
	var rested := smoothstep(AvatarRest.BLEND_FROM, AvatarRest.BLEND_TO, body.get_rest())
	var weight := (1.0 - (0.0 if body.greets_anywhere else rested)) * (1.0 - body.get_gestures().head_share())
	if skeleton == null or weight <= 0.0 or _fresh:
		return
	# Quem cumprimenta sentado vira a cabeça, e quase nada do tronco: as mãos estão nas coxas.
	var trunk := Vector2(_relative(_trunk.x), _trunk.y) * weight * lerpf(1.0, SEATED_TRUNK, rested)
	var gaze := Vector2(_relative(_head.x), _head.y) * weight
	var hide_head := body.is_head_hidden()
	if hide_head:
		trunk.y = 0.0  # olhando para baixo, o peito iria para a frente da câmera
	# Se não há giro nenhum de olhar/tronco nem cabeça escondida, evita reescrever os 5 ossos.
	if not hide_head and trunk.length_squared() < 0.000001 and gaze.length_squared() < 0.000001 \
			and _steady <= 0.0001 and absf(_hips_turn) < 0.0001:
		return
	# O giro de cada osso parte da pose de agora, e não da que o osso de baixo já virou.
	var before: Array[Basis] = []
	for idx: int in _bone_ids:
		before.append(_basis_of(skeleton, idx))
	for i: int in _bone_ids.size():
		var angle := trunk * (i + 1.0) / TRUNK_BONES if i < TRUNK_BONES else trunk.lerp(gaze, 0.5 * (i - TRUNK_BONES + 1.0))
		var turned := _aim(_hips_turn + angle.x, angle.y) * Basis(Vector3.UP, -_hips_turn) * before[i]
		if _bone_ids[i] == _head_bone:
			turned = turned.slerp(_aim(_hips_turn + angle.x, angle.y) * _rest_basis, HEAD_STEADY * _steady * weight)
		_turn_to(skeleton, _bone_ids[i], turned)
	if hide_head:
		for side: float in [1.0, -1.0]:
			_calm_arm(skeleton, side, _hips_turn + trunk.x, weight * (1.0 - body.get_gestures().clip_share()))


func _relative(yaw: float) -> float:
	return wrapf(yaw - _front - _hips_turn, -PI, PI)


## Olhar para "yaw" (rad, a partir da frente do corpo) e "height" para cima.
static func _aim(yaw: float, height: float) -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -height)


## O braço (1 = o esquerdo, que fica no +X) mais perto de pendurado.
func _calm_arm(skeleton: Skeleton3D, side: float, chest: float, weight: float) -> void:
	var names: Array[StringName] = [AvatarClips.LEFT_UPPER_ARM, AvatarClips.LEFT_LOWER_ARM, AvatarClips.LEFT_HAND]
	if side < 0.0:
		names = [AvatarClips.RIGHT_UPPER_ARM, AvatarClips.RIGHT_LOWER_ARM, AvatarClips.RIGHT_HAND]
	for i in 2:
		var bone := skeleton.find_bone(names[i])
		var from := skeleton.get_bone_global_pose(bone).origin
		var to := skeleton.get_bone_global_pose(skeleton.find_bone(names[i + 1])).origin
		var now := (_to_body.basis * (to - from)).normalized()
		var hangs := ARM_HANGS if i == 0 else FOREARM_HANGS
		hangs = (hangs * Vector3(side, 1.0, 1.0)).normalized().rotated(Vector3.UP, chest)
		var wanted := now.slerp(hangs, (1.0 - FIRST_PERSON_SWING) * weight)
		_turn_to(skeleton, bone, Basis(Quaternion(now, wanted)) * _basis_of(skeleton, bone))


# --- Os ossos, no espaço do corpo ---------------------------------------------------------

func _basis_of(skeleton: Skeleton3D, bone: int) -> Basis:
	return (_to_body.basis * skeleton.get_bone_global_pose(bone).basis).orthonormalized()


## Vira o osso sem tirá-lo do lugar (o que sai dele vai junto).
func _turn_to(skeleton: Skeleton3D, bone: int, turned: Basis) -> void:
	var local := (_to_body.basis.inverse() * turned).orthonormalized()
	skeleton.set_bone_global_pose(bone, Transform3D(local, skeleton.get_bone_global_pose(bone).origin))
