extends SceneTree
## Teste do passo do corpo (Fase 24.6), a costura principal da fase: "dado um
## movimento, onde o corpo fica". O teste escreve um movimento (a velocidade, para onde
## se olha e o chão), anda o tempo do corpo na taxa de quadros que quiser e lê a pose
## depois dos modificadores (o sinal skeleton_updated; fora dele, a Godot devolve a pose
## de antes do IK). Confere, a 30, 60 e 144 quadros por segundo:
##   - quanto a sola escorrega em cada contato e quanto ela afunda no chão, em cada
##     situação (SITUATIONS): andar, correr, frear, curva, de lado, de ré, giro parado;
##   - andando, sempre há um pé no chão; o joelho nunca dobra para trás;
##   - a mesma situação dá os mesmos passos em qualquer taxa;
##   - o giro parado: até 60° os pés não saem do lugar e a cabeça já olhou; depois, os
##     pés dão passinhos, um por vez;
##   - num giro rápido, o quadril não fica para trás a ponto de mudar de lado;
##   - o peso, medido nos ossos contra um corpo igual sem peso (Weightless): a inclinação
##     para onde se acelera, até 5°, o quadril que afunda ao arrancar e ao pousar, e os
##     pés encolhidos no pulo;
##   - um salto de lugar não inclina, não gira e não dá passo;
##   - o corpo escondido segue na mesma fase, e volta no lugar certo;
##   - a própria régua: com a cadência travada em 1, o escorregão passa do limite.

const RATES: Array[int] = [30, 60, 144]
## A sola conta como no chão a menos disto (m), a mesma régua do protótipo.
const CONTACT_HEIGHT := 0.01
const MAX_SINK := 0.02
## Cada situação: quanto dura (s) e o maior escorregão aceito por contato (cm), no passo
## firme e no arranque ou na freada. Sem a trava do pé, sobra o que a mistura dos clipes
## não acerta: são os números medidos nesta subetapa (o pior das três taxas), com uma
## folga. A 24.8 (a trava) troca todos por 3. O que cada um tem:
##   - no passo firme, 2 a 5 cm; na curva, o corpo gira em cima do pé (8);
##   - no arranque, a base larga do parado se fecha com os pés no chão (17 a 40);
##   - de ré, o pé patina mesmo: ele encosta ainda andando, e escorrega apoiado (41 a
##     44). Quem resolve é a trava. A cadência da ré, este limite não pega: quem a
##     confere é o check_avatar, pela tabela dos clipes.
const SITUATIONS: Dictionary[String, Array] = {
	"andar em casa (1,8)": [3.0, 3.5, 32.0],
	"andar na rua (3,5)": [3.0, 5.5, 35.0],
	"correr e frear (6,5)": [3.4, 5.5, 22.0],
	"curva de 2,5 m": [3.0, 10.0, 36.0],
	"de lado (1,8)": [3.0, 3.5, 45.0],
	"de ré (1,1)": [3.0, 46.0, 49.0],
	"giro parado (90°)": [2.0, 1.0, 5.0],
	"devagar (0,7)": [3.0, 6.0, 28.0],
}
## Depois de quanto tempo (s) na mesma velocidade o passo é firme.
const STEADY_SECONDS := 0.4


var failures := 0


## O passo que não acompanha a velocidade (só para provar que a régua o pega).
class LockedCadence:
	extends AvatarMotion

	func _gait(speed: float) -> Dictionary:
		var gait := super(speed)
		gait["stride"] = speed
		return gait


## O mesmo movimento sem inclinar nem afundar: a diferença para ele é o peso que
## chegou aos ossos (os clipes também inclinam o quadril, e não contam).
class Weightless:
	extends AvatarMotion

	func _update_weight(_delta: float, _flat: Vector2) -> void:
		pass


## Um corpo que segue um movimento escrito, com as medidas dele.
class Walker:
	var body: AvatarBody
	var skeleton: Skeleton3D
	var label: String
	var velocity: Vector3 = Vector3.ZERO
	var look: float = 0.0
	var on_floor: bool = true
	var time: float = 0.0
	var steps: int = 0
	## Os passos dados andando (sem os passinhos de se ajeitar depois).
	var strides: int = 0
	## A sola: por pé, [osso, ponto no osso] do calcanhar e da ponta.
	var soles: Array[Array] = []
	## Por ponto da sola (4): onde ele encostou (INF = no ar).
	var touched: Array[Vector3] = [Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF]
	## O maior escorregão (m) e quando: [no passo firme, no arranque ou na freada].
	var slip: Array[float] = [0.0, 0.0]
	var slip_at: Array[float] = [0.0, 0.0]
	var steady: float = 0.0
	var rough: Array[bool] = [true, true, true, true]
	var lowest: float = 1.0
	## O pé mais baixo, no pior quadro: acima do chão = os dois no ar.
	var flight: float = 0.0
	var knee: float = 180.0
	var points: Array[Vector3] = []
	var _speed: float = 0.0
	var poses: int = 0
	var hips: Transform3D
	var head: Transform3D

	func _init(root: Node, name: String) -> void:
		label = name
		body = AvatarBody.new()
		root.add_child(body)
		body.settle()
		body.set_process(false)  # depois do settle, que o liga: quem anda o tempo é o teste
		skeleton = body.get_skeleton()
		_find_soles()
		skeleton.skeleton_updated.connect(_measure)

	## Troca as contas do corpo (LockedCadence, Weightless).
	func use_motion(kind: GDScript) -> void:
		body._motion = kind.new(body._model, body.get_animation_player())
		body._legs.motion = body._motion

	func step(delta: float) -> void:
		time += delta
		body.global_position += Vector3(velocity.x, 0.0, velocity.z) * delta
		body.rotation.y = look
		steady = steady + delta if is_equal_approx(velocity.length(), _speed) and _speed > 0.0 else 0.0
		_speed = velocity.length()
		body.move(body.global_basis.inverse() * velocity, on_floor)
		body.advance(delta)
		if body.take_step():
			steps += 1
			strides += 1 if body.get_step_phase() >= 0.0 else 0

	func bone(bone_name: StringName) -> Transform3D:
		return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name))

	func foot_height(foot: int) -> float:
		return minf(points[foot * 2].y, points[foot * 2 + 1].y)

	func _measure() -> void:
		poses += 1
		points.clear()
		for sole in soles:
			for part: Array in sole:
				points.append(bone(part[0]) * (part[1] as Vector3))
		hips = bone(AvatarClips.HIPS)
		head = bone(AvatarClips.HEAD)
		for i in 4:
			lowest = minf(lowest, points[i].y)
			if points[i].y > 0.01:
				touched[i] = Vector3.INF
			elif touched[i] == Vector3.INF:
				touched[i] = points[i]
				rough[i] = false
			else:
				var gone := points[i] - touched[i]
				var far := Vector2(gone.x, gone.z).length()
				# Um contato que pegou um pedaço do arranque ou da freada é de lá.
				rough[i] = rough[i] or steady < STEADY_SECONDS
				var kind := 1 if rough[i] else 0
				if far > slip[kind]:
					slip[kind] = far
					slip_at[kind] = time
		flight = maxf(flight, minf(foot_height(0), foot_height(1)))
		for side: String in ["Left", "Right"]:
			knee = minf(knee, _knee(side))

	## Quanto (graus) o joelho dobra: positivo = para trás do corpo, como o de gente.
	func _knee(side: String) -> float:
		var thigh := _from_rest(side + "UpperLeg")
		var shin := thigh.inverse() * _from_rest(side + "LowerLeg") * Vector3.DOWN
		return rad_to_deg(atan2(-shin.z, -shin.y))

	func _from_rest(bone_name: String) -> Quaternion:
		var index := skeleton.find_bone(bone_name)
		return (skeleton.get_bone_global_pose(index).basis.get_rotation_quaternion()
				* skeleton.get_bone_global_rest(index).basis.get_rotation_quaternion().inverse())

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
		for bones: Array in [[AvatarClips.LEFT_FOOT, AvatarClips.LEFT_TOES], [AvatarClips.RIGHT_FOOT, AvatarClips.RIGHT_TOES]]:
			var ankle := binds[bones[0]].affine_inverse().origin
			var ball := binds[bones[1]].affine_inverse().origin
			var floor_y := 1.0
			var back := 1.0
			for v in vertices:
				if v.y < 0.02 and signf(v.x) == signf(ankle.x):
					floor_y = minf(floor_y, v.y)
					back = minf(back, v.z)
			soles.append([[bones[0], binds[bones[0]] * Vector3(ankle.x, floor_y, back + 0.02)],
					[bones[1], binds[bones[1]] * Vector3(ball.x, floor_y, ball.z)]])


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var steps: Dictionary[String, Array] = {}
	for rate in RATES:
		await _check_situations(rate, steps)
	print("== A mesma coisa em qualquer taxa de quadros ==")
	for label in SITUATIONS:
		var counts := steps[label]
		_check("%s: %s passos a %s quadros" % [label, counts, RATES], counts.max() - counts.min() <= 1)
	await _check_ruler()
	for rate in RATES:
		await _check_turn(rate)
		await _check_weight(rate)
	await _check_jump_of_place()
	await _check_hidden()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


## Anda um passo de tempo de cada corpo e espera a pose (ela sai no fim do quadro).
func _tick(walkers: Array[Walker], delta: float) -> void:
	for walker in walkers:
		walker.step(delta)
	await process_frame


# --- O escorregão, situação por situação --------------------------------------------------

func _check_situations(rate: int, steps: Dictionary[String, Array]) -> void:
	print("== O pé no chão, a %d quadros por segundo ==" % rate)
	var delta := 1.0 / rate
	var walkers: Array[Walker] = []
	for label in SITUATIONS:
		walkers.append(Walker.new(root, label))
	var longest := 0.0
	for label in SITUATIONS:
		longest = maxf(longest, SITUATIONS[label][0])
	for i in int(longest * rate):
		var moving: Array[Walker] = []
		for walker in walkers:
			if walker.time < float(SITUATIONS[walker.label][0]):
				_drive(walker, delta)
				moving.append(walker)
		await _tick(moving, delta)
	await process_frame
	for walker in walkers:
		for kind in 2:
			var limit: float = SITUATIONS[walker.label][1 + kind]
			_check("%s, %s: escorrega até %.1f cm (limite %.1f), aos %.2f s" % [walker.label, ["passo firme", "arranque e freada"][kind],
					walker.slip[kind] * 100.0, limit, walker.slip_at[kind]], walker.poses > 30 and walker.slip[kind] * 100.0 <= limit)
		_check("%s: afunda até %.1f cm" % [walker.label, maxf(-walker.lowest, 0.0) * 100.0], walker.lowest > -MAX_SINK)
		_check("%s: joelho nunca para trás (%.0f°)" % [walker.label, walker.knee], walker.knee > -15.0)
		if walker.label.begins_with("andar em casa") or walker.label.begins_with("devagar"):
			_check("%s: sempre um pé no chão (o mais baixo, %.1f cm)" % [walker.label, walker.flight * 100.0], walker.flight < 0.03)
		if not steps.has(walker.label):
			steps[walker.label] = []
		steps[walker.label].append(walker.strides)
		walker.body.queue_free()


## A régua pega um passo errado? Com a cadência travada em 1, o pé tem de patinar.
func _check_ruler() -> void:
	print("== A régua, com a cadência travada em 1 ==")
	var walkers: Array[Walker] = []
	for label: String in ["andar na rua (3,5)", "correr e frear (6,5)"]:
		var walker := Walker.new(root, label)
		walker.use_motion(LockedCadence)
		walkers.append(walker)
	for i in 120:
		for walker in walkers:
			_drive(walker, 1.0 / 60.0)
		await _tick(walkers, 1.0 / 60.0)
	for walker in walkers:
		var limit: float = SITUATIONS[walker.label][1]
		_check("%s: passa do limite (%.1f cm, limite %.1f)" % [walker.label, walker.slip[0] * 100.0, limit], walker.slip[0] * 100.0 > limit)
		walker.body.queue_free()


## O movimento de cada situação: arranca e freia no tempo do peso médio (0,30 e 0,25 s).
func _drive(walker: Walker, delta: float) -> void:
	var t := walker.time
	var ahead := Vector3.BACK
	var speed := 0.0
	match walker.label:
		"andar em casa (1,8)": speed = 1.8 if t < 2.2 else 0.0
		"andar na rua (3,5)": speed = 3.5 if t < 2.2 else 0.0
		"correr e frear (6,5)": speed = 6.5 if t < 2.4 else 0.0
		"devagar (0,7)": speed = 0.7 if t < 2.4 else 0.0
		"de ré (1,1)":
			speed = 1.1 if t < 2.2 else 0.0
			ahead = Vector3.FORWARD
		"de lado (1,8)":
			speed = 1.8 if t < 2.2 else 0.0
			ahead = Vector3.RIGHT
		"curva de 2,5 m":
			speed = 2.5
			walker.look += walker.velocity.length() / 2.5 * delta
			ahead = Vector3.BACK.rotated(Vector3.UP, walker.look)
		"giro parado (90°)":
			walker.look = minf(maxf(t - 0.3, 0.0) / 0.2, 1.0) * PI / 2.0
	var change := speed / 0.30 if speed > 0.0 else 26.0 if "6,5" in walker.label else 14.0
	var now := move_toward(walker.velocity.length(), speed, change * delta)
	walker.velocity = ahead * now if speed > 0.0 else walker.velocity.normalized() * now


# --- O giro parado --------------------------------------------------------------------------

func _check_turn(rate: int) -> void:
	print("== O giro parado, a %d quadros por segundo ==" % rate)
	var walker := Walker.new(root, "giro")
	var all: Array[Walker] = [walker]
	var delta := 1.0 / rate
	for i in rate / 2:
		await _tick(all, delta)
	var feet := walker.points.duplicate()
	walker.look = deg_to_rad(30.0)
	for i in rate * 2:
		await _tick(all, delta)
	var moved := 0.0
	for i in 4:
		moved = maxf(moved, walker.points[i].distance_to(feet[i]))
	_check("a 30°, os pés ficam (%.1f cm) e o quadril também (%.0f°)" % [moved * 100.0, rad_to_deg(walker.body.get_hips_turn())],
			moved < 0.01 and absf(rad_to_deg(walker.body.get_hips_turn()) + 30.0) < 1.0)
	_check("mas a cabeça já olha para lá (%.0f°)" % _facing(walker.head), absf(_facing(walker.head) - 30.0) < 12.0)
	var highest := 0.0
	var both := 0
	walker.look = deg_to_rad(100.0)
	walker.steps = 0
	var took := 0.0
	for i in rate * 2:
		await _tick(all, delta)
		highest = maxf(highest, maxf(walker.foot_height(0), walker.foot_height(1)))
		if minf(walker.foot_height(0), walker.foot_height(1)) > 0.02:
			both += 1
		if absf(walker.body.get_hips_turn()) > deg_to_rad(5.0):
			took = (i + 1) * delta
	_check("passando de 60°, o corpo vira de vez em %.2f s" % took, took > 0.1 and took < 1.0)
	_check("com %d passinhos, até %.1f cm do chão, um pé por vez" % [walker.steps, highest * 100.0],
			walker.steps >= 2 and walker.steps <= 6 and highest > 0.04 and highest < 0.12 and both == 0)
	walker.look = deg_to_rad(145.0)
	await _tick(all, delta)
	var waited := 0.0
	while absf(walker.body.get_hips_turn()) > deg_to_rad(40.0) and waited < 3.0:
		await _tick(all, delta)
		waited += delta
	_check("torto 45°, ele se ajeita depois de %.1f s" % waited, waited > 1.0 and waited < 1.6)
	# Três voltas em 2 s: o quadril é arrastado, e não troca de lado.
	walker.look = 0.0
	walker.body.settle()
	for i in rate / 2:
		await _tick(all, delta)
	var pose := deg_to_rad(_facing(walker.hips))  # a pose de parado já tem o quadril de lado
	var flips := 0
	var most := 0.0
	var side := 0.0
	for i in rate * 2:
		walker.look += TAU * 1.5 * delta
		await _tick(all, delta)
		var turn := wrapf(deg_to_rad(_facing(walker.hips)) - pose - walker.look, -PI, PI)  # no osso
		most = maxf(most, absf(turn))
		if absf(turn) > deg_to_rad(20.0):
			flips += 1 if side != 0.0 and signf(turn) != side else 0
			side = signf(turn)
	_check("três voltas em 2 s: o quadril (de parado a %.0f°) fica até %.0f° para trás e muda de lado %d vezes" % [
			rad_to_deg(pose), rad_to_deg(most), flips],
			flips == 0 and most > deg_to_rad(30.0) and most < deg_to_rad(68.0))
	walker.body.queue_free()


## Para onde um osso olha, no plano (graus).
func _facing(bone: Transform3D) -> float:
	return rad_to_deg(atan2(bone.basis.z.x, bone.basis.z.z))


# --- O peso ----------------------------------------------------------------------------------

func _check_weight(rate: int) -> void:
	print("== O peso, a %d quadros por segundo ==" % rate)
	var walker := Walker.new(root, "peso")
	var plain := Walker.new(root, "sem peso")
	plain.use_motion(Weightless)
	var all: Array[Walker] = [walker, plain]
	var delta := 1.0 / rate
	for i in rate / 2:
		await _tick(all, delta)
	var still := walker.hips
	var most := 0.0
	var low := 0.0
	for i in int(rate * 0.3):
		await _push(all, 6.5, 6.5 / 0.3, delta)
		most = maxf(most, _lean(walker, plain))
		low = minf(low, _sink(walker, plain))
	_check("arrancando, o quadril inclina para a frente (%.1f°) e afunda (%.1f cm)" % [most, -low * 100.0],
			most > 2.5 and most < 5.5 and low < -0.01 and low > -0.04)
	for i in rate:
		await _tick(all, delta)
	most = 0.0
	for i in int(rate * 0.25):
		await _push(all, 0.0, 6.5 / 0.25, delta)
		most = minf(most, _lean(walker, plain))
	_check("freando, inclina para trás (%.1f°)" % most, most < -2.5 and most > -5.5)
	for i in rate:
		await _tick(all, delta)
	var height := walker.hips.origin.y - still.origin.y
	_check("parado de novo, reto (%.1f°) e na mesma altura (%.1f cm)" % [_lean(walker, plain), height * 100.0],
			absf(_lean(walker, plain)) < 0.3 and absf(height) < 0.02)
	# Um pulo parado: a mola do pouso não depende da taxa de quadros.
	for each in all:
		each.on_floor = false
		each.velocity.y = 4.8
	while walker.velocity.y > -4.8:
		for each in all:
			each.velocity.y -= 9.8 * delta
		await _tick(all, delta)
	var tucked := maxf(walker.foot_height(0), walker.foot_height(1))
	_check("no ar, o pé sobe da pose de parado (%.0f cm)" % (tucked * 100.0), walker.body.is_airborne() and tucked > 0.12)
	for each in all:
		each.on_floor = true
		each.velocity.y = 0.0
	low = 0.0
	for i in rate:
		await _tick(all, delta)
		low = minf(low, _sink(walker, plain))
	_check("no pouso, o quadril afunda %.1f cm e volta (%.1f)" % [-low * 100.0, -_sink(walker, plain) * 100.0],
			absf(low + AvatarMotion.LAND_SINK) < 0.01 and absf(_sink(walker, plain)) < 0.005 and not walker.body.is_airborne())
	for each in all:
		each.body.queue_free()


func _push(walkers: Array[Walker], speed: float, change: float, delta: float) -> void:
	for walker in walkers:
		walker.velocity.z = move_toward(walker.velocity.z, speed, change * delta)
	await _tick(walkers, delta)


## Quanto (graus) o osso do quadril se inclina para a frente, a mais que o do corpo sem peso.
func _lean(walker: Walker, plain: Walker) -> float:
	var up := (walker.hips.basis.orthonormalized() * plain.hips.basis.orthonormalized().inverse()) * Vector3.UP
	return rad_to_deg(atan2(up.dot(Vector3.BACK.rotated(Vector3.UP, walker.look)), up.y))


## Quanto (m) o osso do quadril está acima do do corpo sem peso (negativo = afundou).
func _sink(walker: Walker, plain: Walker) -> float:
	return walker.hips.origin.y - plain.hips.origin.y


# --- O salto de lugar --------------------------------------------------------------------------

func _check_jump_of_place() -> void:
	print("== Um salto de lugar ==")
	var delta := 1.0 / 60.0
	var walker := Walker.new(root, "salto")
	var all: Array[Walker] = [walker]
	walker.look = deg_to_rad(40.0)
	for i in 60:
		await _tick(all, delta)
	walker.look = deg_to_rad(65.0)  # torto 25°: não chega a girar
	for i in 30:
		await _tick(all, delta)
	var before := walker.points.map(func(p: Vector3) -> Vector3: return walker.body.to_local(p))
	var turn := walker.body.get_hips_turn()
	walker.steps = 0
	# A sala muda de endereço: longe, e virada de costas.
	walker.body.global_position += Vector3(40.0, 0.0, -25.0)
	walker.look += PI
	var worst := 0.0
	var lean := 0.0
	for i in 60:
		await _tick(all, delta)
		lean = maxf(lean, walker.body._motion.lean.length())
		for k in 4:
			worst = maxf(worst, walker.body.to_local(walker.points[k]).distance_to(before[k]))
	_check("em relação à sala, nada muda: os pés (%.1f cm), o quadril (%.0f° e %.0f°), a inclinação (%.2f°)" % [worst * 100.0,
			rad_to_deg(turn), rad_to_deg(walker.body.get_hips_turn()), rad_to_deg(lean)],
			worst < 0.01 and absf(turn - walker.body.get_hips_turn()) < 0.01 and lean < 0.001 and walker.steps == 0)
	# O teleporte (settle): chega de frente, sem passo nem inclinação, mesmo andando.
	walker.velocity = Vector3.BACK.rotated(Vector3.UP, walker.look) * 5.0
	for i in 60:
		await _tick(all, delta)
	var phase := walker.body.get_step_phase()
	walker.body.global_position += Vector3(3.0, 0.0, 3.0)
	walker.look += 2.0
	walker.velocity = walker.velocity.rotated(Vector3.UP, 2.0)
	walker.body.settle()
	await _tick(all, delta)
	_check("chegando andando, segue o passo (%.2f → %.2f), reto e de frente" % [phase, walker.body.get_step_phase()],
			phase >= 0.0 and fposmod(walker.body.get_step_phase() - phase, 1.0) < 0.1
			and walker.body._motion.lean == Vector2.ZERO and absf(walker.body.get_hips_turn()) < 0.01)
	walker.velocity = Vector3.ZERO
	walker.look += 2.5
	walker.body.settle()
	walker.steps = 0
	for i in 40:
		await _tick(all, delta)
	_check("chegando parado e virado, nenhum passo", walker.steps == 0 and walker.body.get_step_phase() < 0.0
			and absf(walker.body.get_hips_turn()) < 0.01)
	walker.body.queue_free()


# --- O corpo escondido ---------------------------------------------------------------------------

func _check_hidden() -> void:
	print("== O corpo que ninguém vê ==")
	var delta := 1.0 / 60.0
	var seen := Walker.new(root, "à vista")
	var hidden := Walker.new(root, "escondido")
	var both: Array[Walker] = [seen, hidden]
	hidden.body.visible = false
	for walker in both:
		walker.velocity = Vector3(0.0, 0.0, 3.0)
	for i in 3:  # a pose de nascer
		await process_frame
	hidden.poses = 0
	for i in 50:
		await _tick(both, delta)
	_check("escondido, a pose não é calculada (%d)" % hidden.poses, hidden.poses == 0 and seen.poses >= 49)
	_check("mas a fase é a mesma", seen.body.get_step_phase() > 0.0 and seen.body.get_step_phase() == hidden.body.get_step_phase()
			and seen.steps == hidden.steps and seen.steps > 0)
	hidden.body.visible = true
	await _tick(both, delta)
	await process_frame
	var worst := 0.0
	for i in 4:
		worst = maxf(worst, seen.points[i].distance_to(hidden.points[i]))
	_check("ao voltar, a mesma pose já no primeiro quadro (%.2f cm)" % (worst * 100.0), worst < 0.005)
	for walker in both:
		walker.body.queue_free()


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
