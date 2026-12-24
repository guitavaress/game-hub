class_name AvatarSway
extends SpringBoneSimulator3D
## O BALANÇO DO CORPO (Fase 25.19): o cabelo, a orelha, o rabo e a capa, com o simulador de
## molas da Godot. É a peça "Sway" da ordem dos modificadores: vem depois da cabeça e da mão, que
## arrastam o que está preso nelas. O AvatarBody a cria a cada modelo que tem correntes, e o
## que não tem (o Clássico) não ganha peça nenhuma.
##
## AS CORRENTES vêm do catálogo (AvatarCharacter.springs) ou do arquivo trazido (VrmReader), no
## mesmo formato (o do VrmReader._read_springs). As faixas moram só aqui, no clean(), e valem para
## os dois: o que passa da faixa fica na ponta dela. O leitor já entrega o arquivo assim.
##
## SÓ NA ALTA E PERTO: longe, ou noutra qualidade, o cabelo volta ao descanso aos poucos
## (influence) e a conta para. Num salto de lugar, a simulação recomeça da pose de agora.
##
## O TEMPO: a conta do VRM é feita para 60 quadros por segundo, e com 300 o mesmo cabelo ficaria
## duro. O _pace() refaz a mola e o atrito para o quadro de agora.

## Onde a cena de um avatar trazido guarda as correntes dela.
const META: StringName = &"springs"
## Liga mais perto que NEAR e desliga mais longe que FAR (m): na divisa, não pisca.
const NEAR: float = 8.0
const FAR: float = 10.0
## Quanto (s) leva para o balanço entrar e sair.
const FADE: float = 0.4
## O teto. Um cabelo muito detalhado tem umas 60 correntes de 4 ossos.
const MAX_CHAINS: int = 96
const MAX_JOINTS: int = 320
const MAX_COLLIDERS: int = 64
## As faixas. Sem atrito nenhum, o cabelo não pararia nunca.
const STIFFNESS_MAX: float = 10.0
const GRAVITY_MAX: float = 5.0
const DRAG_MIN: float = 0.05
const RADIUS_MAX: float = 0.3
## De um colisor: o raio, e até onde do osso dele (m).
const COLLIDER_MAX: float = 1.0
const COLLIDER_FAR: float = 2.0
## O quadro para o qual os números do VRM foram feitos, e o mais longo que a conta aceita.
const VRM_RATE: float = 60.0
const LONGEST: float = 1.0 / 20.0
## O VENTO DE ANDAR (m/s): o cabelo nunca sente mais do que isto. Com a velocidade inteira, quem
## corre a 6,5 m/s ficaria com o rabo reto para trás.
const WIND_MAX: float = 3.0
## Mais que isto num quadro só é um salto de lugar, e não movimento.
const JUMP: float = 0.25
const JUMP_SPEED: float = 15.0
const JUMP_TURN: float = deg_to_rad(60.0)

var body: AvatarBody
## A qualidade de agora deixa? (O AvatarBody conta.)
var allowed: bool = true

var _near: bool = false
var _fresh: bool = true
var _place: Transform3D
var _last_delta: float = 1.0 / VRM_RATE
## O ar em volta do corpo: anda com ele, menos o vento que o cabelo sente.
var _air: Node3D
## Uma linha por junta: a corrente, a junta, a mola, o atrito e o peso do arquivo.
var _joints: Array[Array] = []


## AS CORRENTES COM CADA NÚMERO NA FAIXA. O colisor com número quebrado, sem tamanho ou além do
## teto sai, e as correntes deixam de contar com ele. Limpar duas vezes dá na mesma.
static func clean(springs: Dictionary) -> Dictionary:
	var colliders: Array[Dictionary] = []
	var place: Dictionary[int, int] = {}  # o número de antes → o de agora
	var all: Array = springs.get("colliders", [])
	for i in all.size():
		var from: Vector3 = all[i].from
		var to: Vector3 = all[i].to
		var radius: float = all[i].radius
		if colliders.size() == MAX_COLLIDERS:
			break
		if from.is_finite() and to.is_finite() and is_finite(radius) and radius > 0.0:
			place[i] = colliders.size()
			colliders.append({"bone": all[i].bone, "from": from.limit_length(COLLIDER_FAR), "to": to.limit_length(COLLIDER_FAR),
					"radius": minf(radius, COLLIDER_MAX)})
	var chains: Array[Dictionary] = []
	for chain: Dictionary in springs.get("chains", []):
		var kept := chain.duplicate(true)
		for i in kept.bones.size():
			kept.stiffness[i] = clampf(kept.stiffness[i], 0.0, STIFFNESS_MAX)
			kept.drag[i] = clampf(kept.drag[i], DRAG_MIN, 1.0)
			kept.gravity[i] = (kept.gravity[i] as Vector3).limit_length(GRAVITY_MAX)
			kept.radius[i] = clampf(kept.radius[i], 0.0, RADIUS_MAX)
		kept["tip"] = clampf(kept.tip, 0.0, RADIUS_MAX)
		kept.colliders = PackedInt32Array()
		for i: int in chain.colliders:
			if place.has(i):
				kept.colliders.append(place[i])
		chains.append(kept)
	return {"chains": chains, "colliders": colliders}


## Põe no simulador as correntes que servem a este esqueleto (já dentro dele). Falso = nenhuma.
func setup(owner_body: AvatarBody, skeleton: Skeleton3D, springs: Dictionary) -> bool:
	body = owner_body
	active = false
	influence = 0.0
	springs = clean(springs)
	var chains := _pick(skeleton, springs.chains)
	if chains.is_empty():
		return false
	_air = Node3D.new()
	_air.name = "Air"
	_air.top_level = true
	add_child(_air)
	var colliders := _make_colliders(springs.colliders)
	setting_count = chains.size()
	for i in chains.size():
		_make_chain(i, chains[i], colliders)
	return true


## As correntes que podem balançar, até o teto. Um osso balança numa só, e nenhum osso do corpo
## balança, nem o que leva um deles: um arquivo não pode pôr a perna ou o pescoço numa mola.
func _pick(skeleton: Skeleton3D, chains: Array) -> Array[Dictionary]:
	var taken: Dictionary[int, bool] = {}
	for name in AvatarClips.BONES:
		var bone := skeleton.find_bone(name)
		while bone >= 0 and not taken.has(bone):
			taken[bone] = true
			bone = skeleton.get_bone_parent(bone)
	var picked: Array[Dictionary] = []
	var joints := 0
	for chain: Dictionary in chains:
		var first := skeleton.find_bone(chain.bones[0])
		var bone := skeleton.find_bone(chain.bones[-1])
		var path: Array[int] = []
		while bone >= 0 and bone != first and not taken.has(bone):
			path.append(bone)
			bone = skeleton.get_bone_parent(bone)
		if first < 0 or bone != first or taken.has(first):
			continue
		path.append(first)
		if picked.size() == MAX_CHAINS or joints + path.size() > MAX_JOINTS:
			break
		joints += path.size()
		for each in path:
			taken[each] = true
		picked.append(chain)
	return picked


## Os colisores, filhos desta peça.
func _make_colliders(colliders: Array[Dictionary]) -> Array[NodePath]:
	var paths: Array[NodePath] = []
	for each in colliders:
		var from: Vector3 = each.from
		var to: Vector3 = each.to
		var radius: float = each.radius
		var made: SpringBoneCollision3D
		if from.distance_to(to) < 0.001:
			made = SpringBoneCollisionSphere3D.new()
			(made as SpringBoneCollisionSphere3D).radius = radius
		else:
			made = SpringBoneCollisionCapsule3D.new()
			(made as SpringBoneCollisionCapsule3D).height = from.distance_to(to) + radius * 2.0
			(made as SpringBoneCollisionCapsule3D).radius = radius
		add_child(made)
		made.bone_name = each.bone
		made.position_offset = (from + to) / 2.0
		if made is SpringBoneCollisionCapsule3D:
			made.rotation_offset = Quaternion(Vector3.UP, (to - from).normalized())
		paths.append(get_path_to(made))
	return paths


func _make_chain(index: int, chain: Dictionary, colliders: Array[NodePath]) -> void:
	set_root_bone_name(index, chain.bones[0])
	set_end_bone_name(index, chain.bones[-1])
	if chain.tip > 0.0:
		set_extend_end_bone(index, true)
		set_end_bone_direction(index, SkeletonModifier3D.BONE_DIRECTION_FROM_PARENT)
		set_end_bone_length(index, chain.tip)
	set_center_from(index, CENTER_FROM_NODE)
	set_center_node(index, get_path_to(_air))
	set_enable_all_child_collisions(index, false)
	set_collision_count(index, chain.colliders.size())
	for i: int in chain.colliders.size():
		set_collision_path(index, i, colliders[chain.colliders[i]])
	set_individual_config(index, true)
	var row := 0
	for joint in get_joint_count(index):
		# Entre dois ossos da corrente pode haver outro: ele fica com os números do de cima.
		row = maxi(row, (chain.bones as Array).find(StringName(get_joint_bone_name(index, joint))))
		var pull: Vector3 = chain.gravity[row]
		set_joint_radius(index, joint, chain.radius[row])
		set_joint_gravity_direction(index, joint, pull.normalized() if pull.length() > 0.0 else Vector3.DOWN)
		_joints.append([index, joint, chain.stiffness[row], chain.drag[row], pull.length()])


## Recomeça da pose de agora: o corpo saltou de lugar ou acabou de aparecer.
func restart() -> void:
	_fresh = true


## A cada quadro, antes de o esqueleto andar. "seen" = o corpo aparece.
func advance(delta: float, seen: bool) -> void:
	_near = allowed and seen and _is_near()
	influence = move_toward(influence, 1.0 if _near else 0.0, delta / FADE) if seen else 0.0
	if influence == 0.0:
		active = false
		_fresh = true
		return
	active = true
	var place := body.global_transform.orthonormalized()
	var step := place.origin - _place.origin
	if step.length() > maxf(JUMP, JUMP_SPEED * delta) or (_place.basis.inverse() * place.basis).get_rotation_quaternion().get_angle() > JUMP_TURN:
		_fresh = true
	_place = place
	if _fresh:
		_fresh = false
		_air.global_position = place.origin
		reset()
	elif delta > 0.0:
		_air.global_position += step * (1.0 - 1.0 / (1.0 + step.length() / delta / WIND_MAX))
	_pace(delta)


func _is_near() -> bool:
	match body.get_detail():
		AvatarBody.Detail.FULL:
			return true
		AvatarBody.Detail.SIMPLE:
			return false
	var camera := body.get_viewport().get_camera_3d()
	return camera == null or camera.global_position.distance_to(body.global_position) < (FAR if _near else NEAR)


## A MESMA MOLA EM QUALQUER TAXA DE QUADROS. O simulador guarda (1 - atrito) da velocidade a cada
## quadro, e soma mola x tempo. Num quadro que vale "k" dos do VRM, o atrito vale o de k quadros, e
## a mola cresce o mesmo tanto que ele: a velocidade a que o cabelo chega não muda.
func _pace(delta: float) -> void:
	delta = clampf(delta, 0.0, LONGEST)
	var k := delta * VRM_RATE
	# A velocidade é medida em metros por quadro: se este dura mais que o de antes, ela cresce junto.
	var longer := delta / _last_delta
	_last_delta = maxf(delta, 0.001)
	var drag := -1.0
	var kept := 0.0
	var gain := 0.0
	for row in _joints:
		if row[3] != drag:  # quase sempre é o mesmo na corrente toda
			drag = row[3]
			kept = pow(1.0 - drag, k)
			gain = (1.0 - kept) / drag
		set_joint_drag(row[0], row[1], 1.0 - kept * longer)
		set_joint_stiffness(row[0], row[1], row[2] * gain)
		if row[4] > 0.0:
			set_joint_gravity(row[0], row[1], row[4] * gain)
