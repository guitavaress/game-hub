class_name AvatarHand
extends SkeletonModifier3D
## A MÃO QUE ALCANÇA (Fase 24.10): leva a mão mais perto até um ponto do mundo (o puxador
## da porta, o botão do elevador) e a devolve ao balanço do passo. É a peça "Hand" da ordem
## dos modificadores: vem depois do tronco e da cabeça, e parte da pose que eles deixaram.
## O AvatarBody cria (reach, is_touching, release_hand); quem usa o corpo não a conhece.
##
## Os DEDOS também são daqui (Fase 25.5): relaxados em todo corpo (relax), fechados em volta da
## barra, ou com só o indicador esticado, ao apontar e ao apertar.
##
## O PONTO é um Node3D: o -Z dele entra na superfície, e o +Y é para cima. Num puxador, a
## palma encosta na barra, com o polegar para cima; num botão (press_with_finger), é a ponta
## do indicador. O ponto pode andar (a folha da porta): a mão vai junto.
##
## Solta, a mão parte de onde estava EM RELAÇÃO AO CORPO, e não ao mundo: quem segue
## andando não fica com o braço para trás, e o salto de lugar (o elevador, a casa que muda
## de endereço) não a estica.

## Quanto (s) a mão leva para chegar e para voltar.
const REACH_SECONDS: float = 0.35
const RELEASE_SECONDS: float = 0.30
## A mão está no ponto a menos disto (m).
const TOUCH: float = 0.03
## Até onde (m, no plano) um ponto à altura da mão fica do eixo do corpo e ainda se alcança.
const FAR: float = 0.78
## O ombro que avança: o giro do peito e a inclinação para o ponto; o pescoço os desfaz.
const TWIST: float = deg_to_rad(22.0)
const LEAN: float = deg_to_rad(8.0)
## Ele só avança o que falta: tudo com o ponto a mais de y (m, no plano) do eixo do corpo, e
## nada a menos de x (quem anda até a porta chega perto, e o braço precisa caber ali).
const ADVANCE: Vector2 = Vector2(0.35, 0.65)
## O braço quase esticado ainda dobra (reto de todo, o cotovelo treme).
const STRETCH: float = 0.998
## O cotovelo: para fora, para baixo e um pouco para trás (o X é o lado do braço).
const ELBOW: Vector3 = Vector3(0.55, -1.0, -0.25)
## Do pulso ao meio da palma (m): na direção dos dedos e para dentro da mão.
const PALM: Vector2 = Vector2(0.085, 0.02)
## No puxador, os dedos entram um pouco para o lado de dentro do corpo.
const FINGERS_IN: float = 0.35
## A parte da torção do pulso que o antebraço leva (sem isto, o pulso quebra).
const FOREARM_SHARE: float = 0.6
## AS POSES DOS DEDOS: quanto (graus) dobra cada junta, da mão para a ponta. No corpo de mão em
## bloco (o Clássico), o bloco é o indicador.
const RELAXED: Dictionary[String, Vector3] = {"Thumb": Vector3(8.0, 12.0, 16.0), "Index": Vector3(14.0, 24.0, 12.0),
		"Middle": Vector3(20.0, 30.0, 15.0), "Ring": Vector3(25.0, 34.0, 17.0), "Little": Vector3(30.0, 36.0, 18.0)}
const ON_BAR: Dictionary[String, Vector3] = {"Thumb": Vector3(12.0, 22.0, 26.0), "Index": Vector3(40.0, 45.0, 28.0),
		"Middle": Vector3(43.0, 48.0, 30.0), "Ring": Vector3(46.0, 50.0, 30.0), "Little": Vector3(50.0, 50.0, 30.0)}
const POINTING: Dictionary[String, Vector3] = {"Thumb": Vector3(18.0, 28.0, 30.0), "Index": Vector3.ZERO,
		"Middle": Vector3(62.0, 78.0, 40.0), "Ring": Vector3(66.0, 80.0, 40.0), "Little": Vector3(70.0, 80.0, 40.0)}
## A palma no chão (quem senta).
const OPEN: Dictionary[String, Vector3] = {"Thumb": Vector3.ZERO, "Index": Vector3.ZERO, "Middle": Vector3.ZERO,
		"Ring": Vector3.ZERO, "Little": Vector3.ZERO}
## O quanto (rad) o polegar cai para o lado da palma.
const THUMB_IN: float = deg_to_rad(15.0)
## Ao apontar (24.11): a altura (m) de onde se mede a direção, e a partir de que ângulo para a
## esquerda se usa a mão esquerda (a direita é a de quem aponta para a frente); o quanto do
## braço se estica, e até onde ele vai por cima do peito, para fora e para cima ou para baixo.
const POINT_FROM: float = 1.4
const LEFT_FROM: float = deg_to_rad(20.0)
const POINT_STRETCH: float = 0.99
const POINT_ACROSS: float = deg_to_rad(50.0)
const POINT_OUT: float = deg_to_rad(100.0)
const POINT_UP: float = deg_to_rad(60.0)
const JOINTS: Array[String] = ["Proximal", "Intermediate", "Distal"]
const THUMB_JOINTS: Array[String] = ["Metacarpal", "Proximal", "Distal"]
const PRESS_META: StringName = &"press_with_finger"

var body: AvatarBody
## Quanto (rad) o peito ainda se inclina se, mesmo assim, o braço não chega (AvatarModel.lean).
var more_lean: float = 0.0

var _target: Node3D
## Para onde aponta (ZERO = não aponta).
var _way: Vector3 = Vector3.ZERO
## 1 = a mão esquerda (o +X do corpo); -1 = a direita.
var _side: float = 1.0
var _press: bool = false
## Quanto (0 a 1) a mão já foi.
var _weight: float = 0.0
## O ponto, no espaço do corpo (o último, depois de soltar), e a distância (m) da mão a ele.
var _place: Transform3D = Transform3D.IDENTITY
var _gap: float = INF
var _to_body: Transform3D


## Marca um ponto que se aperta com o dedo, e não com a palma.
static func press_with_finger(point: Node3D) -> void:
	point.set_meta(PRESS_META, true)


func setup(owner_body: AvatarBody, skeleton: Skeleton3D) -> void:
	body = owner_body
	_to_body = body.global_transform.affine_inverse() * skeleton.global_transform


## Leva a mão mais perto até "target", até o release().
func reach(target: Node3D) -> void:
	_target = target
	_press = target.has_meta(PRESS_META)
	_gap = INF
	_read_place()
	if _weight <= 0.0:
		_side = 1.0 if _place.origin.x > 0.0 else -1.0


func release() -> void:
	_target = null
	_gap = INF


## Larga já, sem voltar aos poucos: chegou a um lugar novo, ou é da cama.
func forget() -> void:
	release()
	_way = Vector3.ZERO
	_weight = 0.0


func is_reaching() -> bool:
	return _target != null


## Ainda há o que fazer: indo, no ponto ou voltando.
func is_working() -> bool:
	return _target != null or _way != Vector3.ZERO or _weight > 0.0


## APONTA para "way" (no espaço do corpo; Fase 24.11), até ouvir ZERO. O lado fica o do
## começo, mesmo que a mira passe para o outro.
func point_to(way: Vector3) -> void:
	if way != Vector3.ZERO and _weight <= 0.0:
		_side = 1.0 if atan2(way.x, way.z) > LEFT_FROM else -1.0
	_way = way


## O ponto (no espaço do corpo) em que este braço, a partir do ombro, fica quase reto na
## direção do _way. Atrás, em cima e embaixo ele para no limite.
func _point_from(shoulder: Vector3) -> Transform3D:
	var side := clampf(atan2(_way.x, _way.z) * _side, -POINT_ACROSS, POINT_OUT) * _side
	var up := clampf(asin(_way.normalized().y), -POINT_UP, POINT_UP)
	var way := Vector3(sin(side) * cos(up), sin(up), cos(side) * cos(up))
	var skeleton := get_skeleton()
	var length := _rest(skeleton, _shoulder_bone()).origin.distance_to(_finger_tip(skeleton))
	return Transform3D(Basis.looking_at(way), shoulder + way * length * POINT_STRETCH)


func _shoulder_bone() -> StringName:
	return AvatarClips.LEFT_UPPER_ARM if _side > 0.0 else AvatarClips.RIGHT_UPPER_ARM


## A mão está no ponto (na última pose)?
func is_touching() -> bool:
	return _target != null and _gap <= TOUCH


## A distância (m) da mão ao ponto na última pose (INF = solta), para os testes.
func get_gap() -> float:
	return _gap


## A mão que alcança agora (o nome do osso), para os testes.
func get_hand_bone() -> StringName:
	return AvatarClips.LEFT_HAND if _side > 0.0 else AvatarClips.RIGHT_HAND


## O ponto que encosta (a palma ou a ponta do dedo), a partir do osso da mão.
func get_contact() -> Vector3:
	var skeleton := get_skeleton()
	var hand := _rest(skeleton, get_hand_bone())
	if _press:
		return hand.affine_inverse() * _finger_tip(skeleton)
	return hand.basis.inverse() * (Vector3(_side * PALM.x, -PALM.y, 0.0))


func advance(delta: float) -> void:
	if _target != null and not is_instance_valid(_target):
		release()
	var goal := 1.0 if _target != null or _way != Vector3.ZERO else 0.0
	_weight = move_toward(_weight, goal, delta / (REACH_SECONDS if goal > 0.0 else RELEASE_SECONDS))
	if _target != null:
		_read_place()


func _read_place() -> void:
	_place = body.global_transform.orthonormalized().affine_inverse() * _target.global_transform.orthonormalized()


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or _weight <= 0.0:
		return
	var weight := smoothstep(0.0, 1.0, _weight)
	if _way != Vector3.ZERO:
		_press = true
		_place = _point_from(_rest(skeleton, _shoulder_bone()).origin)
	_advance_shoulder(skeleton, weight)
	if _way != Vector3.ZERO:
		_place = _point_from(_pose(skeleton, _shoulder_bone()).origin)
	_solve_arm(skeleton, weight)


## O peito gira até o ombro apontar para o ponto (no máximo TWIST) e se inclina para ele,
## conforme o ADVANCE. No montado, ele se inclina mais o quanto faltar ao braço (more_lean).
func _advance_shoulder(skeleton: Skeleton3D, weight: float) -> void:
	var way := Vector3(_place.origin.x, 0.0, _place.origin.z)
	var ready := weight * smoothstep(ADVANCE.x, ADVANCE.y, way.length())
	way = way.normalized()
	var ahead := atan2(way.x, way.z) - _side * PI / 2.0
	var turn := Basis(Vector3.UP.cross(way), LEAN * ready) * Basis(Vector3.UP, clampf(wrapf(ahead, -PI, PI), -TWIST, TWIST) * ready)
	_turn(skeleton, AvatarClips.CHEST, turn)
	_turn(skeleton, AvatarClips.NECK, turn.inverse())
	if more_lean <= 0.0 or _target == null:
		return
	var shoulder := _pose(skeleton, _shoulder_bone()).origin
	var arm := _rest(skeleton, _shoulder_bone()).origin.distance_to(_rest(skeleton, get_hand_bone()).origin) * STRETCH
	var wrist := _place.origin - _hand_basis() * _rest(skeleton, get_hand_bone()).basis * get_contact()
	var missing := maxf(0.0, wrist.distance_to(shoulder) - arm)
	var bend := minf(more_lean, missing / (shoulder.y - _pose(skeleton, AvatarClips.CHEST).origin.y)) * weight
	var more := Basis(Vector3.UP.cross(way), bend)
	_turn(skeleton, AvatarClips.CHEST, more)
	_turn(skeleton, AvatarClips.NECK, more.inverse())


## O braço por IK de dois ossos, da pose de agora até o ponto.
func _solve_arm(skeleton: Skeleton3D, weight: float) -> void:
	var names: Array[StringName] = [AvatarClips.LEFT_UPPER_ARM, AvatarClips.LEFT_LOWER_ARM, AvatarClips.LEFT_HAND]
	if _side < 0.0:
		names = [AvatarClips.RIGHT_UPPER_ARM, AvatarClips.RIGHT_LOWER_ARM, AvatarClips.RIGHT_HAND]
	var upper := _pose(skeleton, names[0])
	var lower := _pose(skeleton, names[1])
	var hand := _pose(skeleton, names[2])
	var goal := _hand_basis() * _rest(skeleton, names[2]).basis
	var wrist := hand.origin.lerp(_place.origin - goal * get_contact(), weight)
	var above := upper.origin.distance_to(lower.origin)
	var below := lower.origin.distance_to(hand.origin)
	var line := (wrist - upper.origin).normalized()
	var length := clampf(wrist.distance_to(upper.origin), 0.12, (above + below) * STRETCH)
	wrist = upper.origin + line * length
	# O cotovelo sai de onde estava e vai para baixo e para fora.
	var now := lower.origin - upper.origin
	var bent := (now - line * now.dot(line)).normalized()
	var out := ELBOW * Vector3(_side, 1.0, 1.0)
	out = bent.lerp((out - line * out.dot(line)).normalized(), weight).normalized()
	out = (out - line * out.dot(line)).normalized()
	var angle := acos(clampf((above * above + length * length - below * below) / (2.0 * above * length), -1.0, 1.0))
	var elbow := upper.origin + (line * cos(angle) + out * sin(angle)) * above
	_turn(skeleton, names[0], Basis(Quaternion(now.normalized(), (elbow - upper.origin).normalized())))
	lower = _pose(skeleton, names[1])
	var axis := (wrist - elbow).normalized()
	lower.basis = Basis(Quaternion((_pose(skeleton, names[2]).origin - lower.origin).normalized(), axis)) * lower.basis
	# O antebraço leva parte da torção da mão.
	var straight := lower.basis * _rest(skeleton, names[1]).basis.inverse() * _rest(skeleton, names[2]).basis
	var off := (goal * straight.inverse()).get_rotation_quaternion()
	var twist := wrapf(2.0 * atan2(Vector3(off.x, off.y, off.z).dot(axis), off.w), -PI, PI)
	lower.basis = Basis(axis, twist * FOREARM_SHARE * weight) * lower.basis
	_write(skeleton, names[1], lower)
	var end := Transform3D(hand.basis.slerp(goal, weight), _pose(skeleton, names[2]).origin)
	_write(skeleton, names[2], end)
	_gap = (end * get_contact()).distance_to(_place.origin) if _target != null else INF
	_pose_fingers(skeleton, _side, POINTING if _press else ON_BAR, weight)


## Como a mão gira do descanso em T (os dedos para o lado, o polegar para a frente, a palma
## para baixo) até o ponto: os dedos para a superfície e o polegar para cima; apertando, a
## palma fica para baixo.
func _hand_basis() -> Basis:
	var into := -_place.basis.z
	var from := Basis(Vector3(_side, 0.0, 0.0), Vector3.BACK, Vector3(0.0, -_side, 0.0))
	if _press:
		return Basis(into, _place.basis.y.cross(into) * -_side, _place.basis.y * -_side) * from.transposed()
	var fingers := (into + Vector3(-_side * FINGERS_IN, 0.0, 0.0)).normalized()
	var thumb := (_place.basis.y - fingers * _place.basis.y.dot(fingers)).normalized()
	return Basis(fingers, thumb, fingers.cross(thumb)) * from.transposed()


## A MÃO RELAXADA nas duas mãos, ou aberta ("open" = 1). Os clipes não mexem os dedos: basta
## uma vez por esqueleto, e a cada mudança do "open".
static func relax(skeleton: Skeleton3D, open: float = 0.0) -> void:
	for side: float in [1.0, -1.0]:
		_pose_fingers(skeleton, side, OPEN, open)


## Este osso é de um dedo da mão?
static func is_finger(bone: String) -> bool:
	return RELAXED.keys().any(func(finger: String) -> bool: return finger in bone)


## Os dedos de uma mão, da relaxada (0) até a pose "to" (1). Todo esqueleto importado tem os
## mesmos eixos: girar no X do osso fecha o dedo. O osso que falta fica de fora.
static func _pose_fingers(skeleton: Skeleton3D, side: float, to: Dictionary[String, Vector3], weight: float) -> void:
	for finger in RELAXED:
		var bend := RELAXED[finger].lerp(to[finger], weight)
		for i in 3:
			var bone := skeleton.find_bone(_finger_bone(side, finger, i))
			if bone < 0:
				continue
			var turn := Quaternion(Vector3.RIGHT, deg_to_rad(bend[i]))
			if finger == "Thumb" and i == 0:
				turn = Quaternion(Vector3.BACK, side * THUMB_IN) * turn
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_rest(bone).basis.get_rotation_quaternion() * turn)


static func _finger_bone(side: float, finger: String, joint: int) -> String:
	return ("Left" if side > 0.0 else "Right") + finger + (THUMB_JOINTS if finger == "Thumb" else JOINTS)[joint]


## A ponta do indicador no descanso, no espaço do corpo: o fim da última junta que ele tem.
func _finger_tip(skeleton: Skeleton3D) -> Vector3:
	var bone := skeleton.find_bone(get_hand_bone())
	for i in 3:
		bone = maxi(bone, skeleton.find_bone(_finger_bone(_side, "Index", i)))
	var ends := skeleton.get_bone_children(bone)
	return (_to_body * skeleton.get_bone_global_rest(ends[0] if not ends.is_empty() else bone)).origin


# --- Os ossos, no espaço do corpo e em metros ---------------------------------------------

func _rest(skeleton: Skeleton3D, bone: StringName) -> Transform3D:
	var rest := _to_body * skeleton.get_bone_global_rest(skeleton.find_bone(bone))
	return Transform3D(rest.basis.orthonormalized(), rest.origin)


func _pose(skeleton: Skeleton3D, bone: StringName) -> Transform3D:
	var pose := _to_body * skeleton.get_bone_global_pose(skeleton.find_bone(bone))
	return Transform3D(pose.basis.orthonormalized(), pose.origin)


func _write(skeleton: Skeleton3D, bone: StringName, pose: Transform3D) -> void:
	var local := _to_body.affine_inverse() * pose
	skeleton.set_bone_global_pose(skeleton.find_bone(bone), Transform3D(local.basis.orthonormalized(), local.origin))


## Gira o osso sem tirá-lo do lugar (o que sai dele vai junto).
func _turn(skeleton: Skeleton3D, bone: StringName, turn: Basis) -> void:
	var pose := _pose(skeleton, bone)
	_write(skeleton, bone, Transform3D(turn * pose.basis, pose.origin))
