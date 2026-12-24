extends SceneTree
## Teste do esqueleto e dos movimentos do avatar (Fase 24.5). Confere:
##   - o BoneMap PEGOU no corpo e nos movimentos (com o caminho errado no .import, a
##     Godot não avisa e nada é convertido), e o descanso dos dois é a mesma T;
##   - todo clipe da tabela (AvatarClips) existe, mexe os ossos humanoides e repete
##     só se a tabela diz; e o arquivo não tem clipe fora da tabela;
##   - o que repete começa e acaba na mesma pose;
##   - a velocidade natural, a volta e os apoios da tabela batem com a sola do corpo;
##   - o som do passo (PlayerAvatar.take_step) sai com a sola no chão;
##   - nenhum osso torcido contra a T, nenhum joelho para trás, nenhum pé no chão adentro.
## Tudo é medido no AvatarBody de verdade, com a sola tirada da malha.

const BODY_FILE := "res://assets/quaternius/animated_human.glb"
const CLIPS_FILE := "res://assets/models/avatar/movimentos.glb"
const FPS := 30.0
## Quanto (graus) um osso pode girar em volta dele mesmo, em relação ao pai e à T.
## Cada limite fica um pouco acima do maior giro que já vem nos clipes originais. A
## conversão errada (pelo descanso antigo do modelo) somava até 67° na canela. A mão
## fica de fora: no esqueleto das fontes, é ela que gira a palma, e chega a 160°.
const MAX_TWIST: Dictionary[StringName, float] = {
	&"LowerLeg": 50.0, &"Foot": 38.0, &"LowerArm": 72.0, &"Head": 32.0,
}
## No ar, as pernas descem abaixo da origem: quem sobe o corpo é o pulo do jogador.
const IN_THE_AIR: Array[StringName] = [AvatarClips.JUMP_START, AvatarClips.JUMP_AIR]

var failures := 0
var body: AvatarBody
var skeleton: Skeleton3D
var player: AnimationPlayer
## Os pontos da sola: lado → [[osso, ponto no osso] do calcanhar, o da ponta].
var soles: Dictionary[String, Array] = {}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_check_bone_map()
	if failures > 0:
		_finish()  # sem os nomes humanoides, o resto só repetiria o erro
		return
	body = AvatarBody.new()
	root.add_child(body)
	await process_frame
	skeleton = body.get_skeleton()
	player = body.get_animation_player()
	_find_soles()
	_check_table()
	_check_steps()
	_check_poses()
	await _check_step_sound()
	_finish()


# --- O BoneMap ------------------------------------------------------------------------

func _check_bone_map() -> void:
	print("== Os nomes humanoides (o BoneMap pegou) ==")
	var rests: Array[Skeleton3D] = []
	for path: String in [BODY_FILE, CLIPS_FILE]:
		var scene := (load(path) as PackedScene).instantiate()
		var bones := scene.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var missing: Array[StringName] = []
		for bone in AvatarClips.BONES + [AvatarClips.HEAD_TOP, AvatarClips.LEFT_TOE_TIP]:
			if bones.find_bone(bone) < 0:
				missing.append(bone)
		_check("%s: todos os ossos têm o nome humanoide (faltam %s)" % [path.get_file(), missing], missing.is_empty())
		_check("%s: nenhum nome antigo sobrou" % path.get_file(), bones.find_bone("LeftUpLeg") < 0 and bones.find_bone("Spine1") < 0)
		if missing.is_empty():
			var arm := _aim(bones, AvatarClips.LEFT_UPPER_ARM, AvatarClips.LEFT_LOWER_ARM)
			var leg := _aim(bones, AvatarClips.LEFT_UPPER_LEG, AvatarClips.LEFT_LOWER_LEG)
			var foot := _aim(bones, AvatarClips.LEFT_FOOT, AvatarClips.LEFT_TOES)
			_check("%s: o descanso é uma T de frente para o +Z" % path.get_file(), arm.x > 0.99 and leg.y < -0.99 and foot.z > 0.8)
		rests.append(bones)
	if failures == 0:
		var worst := 0.0
		for bone in AvatarClips.BONES:
			var a := rests[0].get_bone_global_rest(rests[0].find_bone(bone))
			var b := rests[1].get_bone_global_rest(rests[1].find_bone(bone))
			worst = maxf(worst, maxf(rad_to_deg(a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion())),
					a.origin.distance_to(b.origin) * 100.0))
		_check("os dois arquivos têm o mesmo descanso (%.2f° ou cm)" % worst, worst < 0.2)
	for bones in rests:
		bones.owner.free()


## Para onde um osso aponta no descanso.
func _aim(bones: Skeleton3D, from: StringName, to: StringName) -> Vector3:
	return bones.get_bone_global_rest(bones.find_bone(from)).origin.direction_to(bones.get_bone_global_rest(bones.find_bone(to)).origin)


# --- A tabela --------------------------------------------------------------------------

func _check_table() -> void:
	print("== A tabela dos clipes ==")
	var extra: Array[String] = []
	for clip in player.get_animation_list():
		if not AvatarClips.CLIPS.has(StringName(clip)):
			extra.append(clip)
	_check("nenhum clipe fora da tabela %s" % str(extra), extra.is_empty())
	for clip in AvatarClips.CLIPS:
		if not player.has_animation(clip):
			_check("%s existe" % clip, false)
			continue
		var animation := player.get_animation(clip)
		var loops: bool = AvatarClips.CLIPS[clip]["loop"]
		var tracks: Dictionary[StringName, int] = {}
		for t in animation.get_track_count():
			if animation.track_get_type(t) == Animation.TYPE_ROTATION_3D and player.get_node(player.root_node).get_node_or_null(NodePath(animation.track_get_path(t).get_concatenated_names())) == skeleton:
				tracks[animation.track_get_path(t).get_concatenated_subnames()] = t
		var still: Array[StringName] = []
		for bone in AvatarClips.BONES:
			if not tracks.has(bone):
				still.append(bone)
		# "Mexe" de verdade: a pose muda durante o clipe e não é a T.
		var first := _pose(clip, 0.0)
		var moved := 0.0
		for q in range(1, 8):
			moved = maxf(moved, _difference(first, _pose(clip, animation.length * q / 8.0)))
		var from_t := 0.0
		for bone in AvatarClips.BONES:
			from_t = maxf(from_t, rad_to_deg(first[bone].angle_to(skeleton.get_bone_rest(skeleton.find_bone(bone)).basis.get_rotation_quaternion())))
		_check("%s: mexe os ossos do corpo (%.0f° no clipe, sem trilha: %s) e %s" % [clip, moved, still, "repete" if loops else "toca uma vez"],
				still.is_empty() and moved > 0.8 and from_t > 30.0
				and animation.loop_mode == (Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE))
		if loops:
			var hips := skeleton.find_bone(AvatarClips.HIPS)
			var last := _pose(clip, animation.length)
			var at_end := skeleton.get_bone_pose_position(hips)
			_pose(clip, 0.0)
			var gap := at_end.distance_to(skeleton.get_bone_pose_position(hips)) * 100.0
			var turn := _difference(first, last)
			_check("%s: começa e acaba na mesma pose (%.2f°, %.2f cm)" % [clip, turn, gap], turn < 0.5 and gap < 0.2)


# --- O passo ----------------------------------------------------------------------------

func _check_steps() -> void:
	print("== A velocidade natural e os apoios, medidos na sola ==")
	var steps := 0
	for clip in AvatarClips.CLIPS:
		var row: Dictionary = AvatarClips.CLIPS[clip]
		if not row.has("speed"):
			continue
		steps += 1
		var length := player.get_animation(clip).length
		var measured := _measure_step(clip, length, -1.0 if clip == AvatarClips.WALK_BACK else 1.0)
		var speed: float = measured["speed"]
		_check("%s: %.2f m/s na sola, %.2f na tabela, volta de %.4f s" % [clip, speed, row["speed"], length],
				absf(speed / float(row["speed"]) - 1.0) < 0.05 and absf(length / float(row["cycle"]) - 1.0) < 0.01)
		for side: String in ["left", "right"]:
			var seen: Vector2 = measured[side]
			var told: Array = row[side]
			var off := absf(wrapf(seen.x - float(told[0]), -0.5, 0.5))
			_check("%s, pé %s: pisa em %.3f e fica %.3f (tabela %.3f e %.3f)" % [clip, "esquerdo" if side == "left" else "direito",
					seen.x, seen.y, told[0], told[1]], off < 0.05 and absf(seen.y - float(told[1])) < 0.06)
		_check("%s: a volta começa com o pé esquerdo no chão, debaixo do quadril (%.1f cm)" % [clip, measured["under"] * 100.0],
				absf(measured["under"]) < 0.12)
	_check("a tabela tem os quatro passos e os três jeitos de andar", steps == 7)
	_check_walks()
	_check("stride e contacts leem a tabela", is_equal_approx(AvatarClips.stride(AvatarClips.WALK), 1.67 * 1.0333)
			and AvatarClips.contacts(AvatarClips.RUN) == [0.947, 0.421] and AvatarClips.contacts(AvatarClips.IDLE).is_empty())


## O JEITO DE ANDAR (25.20): os números não mudam nunca, e cada clipe é o normal da cintura para
## baixo. É por isso que o pé pisa igual em todos.
func _check_walks() -> void:
	print("== Os jeitos de andar ==")
	_check("0 normal, 1 relaxado, 2 formal, 3 feliz", AvatarClips.WALKS.map(func(row: Dictionary) -> String: return row["name"])
			== ["Normal", "Relaxado", "Formal", "Feliz"] and AvatarSpec.MAX_WALK == AvatarClips.WALKS.size() - 1)
	_check("o normal é o Walk e o Idle, sem nada a mais", AvatarClips.WALKS[0]["step"] == AvatarClips.WALK
			and AvatarClips.WALKS[0]["stand"] == AvatarClips.IDLE and AvatarClips.WALKS[0]["bounce"] == 0.0)
	for row in AvatarClips.WALKS.slice(1):
		for pair: Array in [[row["step"], AvatarClips.WALK], [row["stand"], AvatarClips.IDLE]]:
			var length := player.get_animation(pair[1]).length
			var legs := 0.0
			var upper := 0.0
			for q in 16:
				var normal := _pose(pair[1], length * q / 16.0)
				var pose := _pose(pair[0], length * q / 16.0)
				for bone in AvatarClips.BONES:
					var gap := rad_to_deg(pose[bone].angle_to(normal[bone]))
					if bone in AvatarClips.UPPER_BONES:
						upper = maxf(upper, gap)
					else:
						legs = maxf(legs, gap)
			_check("%s: as pernas são as do %s (%.2f°), o tronco e os braços não (%.0f°)" % [pair[0], pair[1], legs, upper],
					legs < 0.1 and upper > 12.0 and is_equal_approx(player.get_animation(pair[0]).length, length))


## A mesma régua do juntar_animacoes.py: o pé está no chão enquanto a sola fica a
## menos de 2,5 cm do ponto mais baixo e anda para trás.
func _measure_step(clip: StringName, length: float, way: float) -> Dictionary:
	var count := roundi(length * FPS)
	var dt := length / count
	var found := {}
	var speeds: Array[float] = []
	for side: String in ["left", "right"]:
		var height: Array[float] = []
		var middle: Array[float] = []
		var ankle: Array[float] = []
		var under := 0.0
		for q in count:
			_pose(clip, dt * q)
			var points := _sole(side)
			height.append(minf(points[0].y, points[1].y))
			middle.append((points[0].z + points[1].z) / 2.0 * way)
			ankle.append(_at(soles[side][0][0]).origin.z * way)
			if q == 0:
				under = ankle[0] - _at(AvatarClips.HIPS).origin.z * way
		var lowest: float = height.min()
		var down: Array[bool] = []
		for q in count:
			down.append(height[q] - lowest < 0.025 and ankle[q - 1] - ankle[(q + 1) % count] > 0.2 * dt)
		var start := 0
		var lasts := 0
		for q in count:
			if down[q] and not down[q - 1]:
				var k := 0
				while k < count and down[(q + k) % count]:
					k += 1
				if k > lasts:
					start = q
					lasts = k
		for k in lasts - 1:
			speeds.append((middle[(start + k) % count] - middle[(start + k + 1) % count]) / dt)
		found[side] = Vector2(float(start) / count, float(lasts) / count)
		if side == "left":
			found["under"] = under
	speeds.sort()
	found["speed"] = speeds[speeds.size() / 2] if not speeds.is_empty() else 0.0
	return found


## O som do passo sai quando um pé encosta: a altura da sola nesse quadro, no corpo
## inteiro do PlayerAvatar, andando pelo move() de verdade. A pose de verdade só existe
## no sinal do esqueleto, depois dos modificadores.
func _check_step_sound() -> void:
	print("== O som do passo sai com o pé no chão ==")
	var avatar: Node3D = load("res://player/player_avatar.gd").new()
	root.add_child(avatar)
	await process_frame
	body = avatar.get_full_body()
	skeleton = body.get_skeleton()
	var low: Array[float] = [1.0]
	skeleton.skeleton_updated.connect(func() -> void:
		low[0] = 1.0
		for side: String in ["left", "right"]:
			for point in _sole(side):
				low[0] = minf(low[0], point.y))
	body.set_process(false)
	for speed: float in [2.0, 5.0]:
		var heights: Array[float] = []
		for i in 180:
			# Ele anda de verdade: com o pé preso ao chão (24.8), uma esteira não vale.
			avatar.position.z -= speed / 60.0
			avatar.move(Vector3(0.0, 0.0, -speed), true)
			body.advance(1.0 / 60.0)
			await process_frame
			if avatar.take_step() and i > 30:
				heights.append(low[0] * 100.0)
		_check("a %.0f m/s: %d passos em 2,5 s, a sola entre %.1f e %.1f cm do chão" % [speed, heights.size(),
				heights.min() if not heights.is_empty() else 99.0, heights.max() if not heights.is_empty() else 99.0],
				heights.size() >= 5 and heights.max() < 3.0 and heights.min() > -1.0)
	avatar.queue_free()


# --- As poses -----------------------------------------------------------------------------

func _check_poses() -> void:
	print("== Nenhum osso torcido, nenhum joelho para trás, nenhum pé no chão adentro ==")
	for clip in AvatarClips.CLIPS:
		var length := player.get_animation(clip).length
		var count := maxi(roundi(length * FPS / 2.0), 8)
		var twist: Dictionary[StringName, float] = {}
		var knee := 0.0
		var lowest := 1.0
		for q in count + 1:
			_pose(clip, length * q / count)
			for part in MAX_TWIST:
				for side: String in ["Left", "Right"]:
					var bone: StringName = part if part == AvatarClips.HEAD else StringName(side + part)
					twist[part] = maxf(twist.get(part, 0.0), _twist(bone))
			for side: String in ["Left", "Right"]:
				knee = minf(knee, _knee(side))
			for side: String in ["left", "right"]:
				for point in _sole(side):
					lowest = minf(lowest, point.y)
		var bad: Array[String] = []
		var told: Array[String] = []
		for part in twist:
			told.append("%s %.0f°" % [part, twist[part]])
			if twist[part] > MAX_TWIST[part]:
				bad.append(part)
		_check("%s: torção %s" % [clip, ", ".join(told)], bad.is_empty())
		_check("%s: joelho nunca para trás (%.0f°) e sola a %.1f cm do chão" % [clip, knee, lowest * 100.0],
				knee > -15.0 and (lowest > -0.01 or clip in IN_THE_AIR))


## Quanto (graus) o osso gira em volta dele mesmo em relação ao pai, desde a T.
func _twist(bone: StringName) -> float:
	var index := skeleton.find_bone(bone)
	var parent := skeleton.get_bone_parent(index)
	var turn := _from_t(parent).inverse() * _from_t(index)
	var axis := Vector3.RIGHT if "Arm" in bone else (Vector3.BACK if "Foot" in bone else Vector3.UP)
	return absf(rad_to_deg(wrapf(2.0 * atan2(Vector3(turn.x, turn.y, turn.z).dot(axis), turn.w), -PI, PI)))


## O giro de um osso desde a T, no espaço do esqueleto.
func _from_t(index: int) -> Quaternion:
	return (skeleton.get_bone_global_pose(index).basis.get_rotation_quaternion()
			* skeleton.get_bone_global_rest(index).basis.get_rotation_quaternion().inverse())


## Quanto (graus) o joelho dobra: positivo = para trás do corpo, como o de gente.
func _knee(side: String) -> float:
	var thigh := _from_t(skeleton.find_bone(side + "UpperLeg"))
	var shin := thigh.inverse() * _from_t(skeleton.find_bone(side + "LowerLeg")) * Vector3.DOWN
	return rad_to_deg(atan2(-shin.z, -shin.y))


# --- Ajudantes ------------------------------------------------------------------------------

## Põe o corpo na pose do clipe em "time" e devolve o giro de cada osso.
func _pose(clip: StringName, time: float) -> Dictionary[StringName, Quaternion]:
	if player.current_animation != clip:
		player.play(clip)
		player.speed_scale = 0.0
	player.seek(time, true)
	var pose: Dictionary[StringName, Quaternion] = {}
	for bone in AvatarClips.BONES:
		pose[bone] = skeleton.get_bone_pose_rotation(skeleton.find_bone(bone))
	return pose


func _difference(a: Dictionary[StringName, Quaternion], b: Dictionary[StringName, Quaternion]) -> float:
	var worst := 0.0
	for bone in a:
		worst = maxf(worst, rad_to_deg(a[bone].angle_to(b[bone])))
	return worst


## Um osso no espaço do corpo.
func _at(bone: StringName) -> Transform3D:
	return body.global_transform.affine_inverse() * skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))


func _sole(side: String) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for part: Array in soles[side]:
		points.append(_at(part[0]) * (part[1] as Vector3))
	return points


## O calcanhar e a ponta de cada sola, tirados dos pontos mais baixos da malha.
func _find_soles() -> void:
	var mesh := body.get_meshes()[0]
	var binds: Dictionary[StringName, Transform3D] = {}
	for i in mesh.skin.get_bind_count():
		var bind_name := mesh.skin.get_bind_name(i)
		if bind_name.is_empty():
			bind_name = skeleton.get_bone_name(mesh.skin.get_bind_bone(i))
		binds[bind_name] = mesh.skin.get_bind_pose(i)
	var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for side: String in ["left", "right"]:
		var foot: StringName = AvatarClips.LEFT_FOOT if side == "left" else AvatarClips.RIGHT_FOOT
		var toes: StringName = AvatarClips.LEFT_TOES if side == "left" else AvatarClips.RIGHT_TOES
		var ankle := binds[foot].affine_inverse().origin
		var ball := binds[toes].affine_inverse().origin
		var floor_y := 1.0
		var back := 1.0
		for v in vertices:
			if v.y < 0.02 and signf(v.x) == signf(ankle.x):
				floor_y = minf(floor_y, v.y)
				back = minf(back, v.z)
		soles[side] = [[foot, binds[foot] * Vector3(ankle.x, floor_y, back + 0.02)], [toes, binds[toes] * Vector3(ball.x, floor_y, ball.z)]]
		_check("a sola %s foi achada na malha (%.0f cm do calcanhar à ponta)" % ["esquerda" if side == "left" else "direita",
				(ball.z - back) * 100.0], floor_y < 0.0 and ball.z - back > 0.12)


func _finish() -> void:
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
