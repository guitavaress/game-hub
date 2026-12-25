extends SceneTree
## Teste do passo do corpo (Fases 24.6 e 24.8), a costura principal da fase: "dado um
## movimento, onde o corpo fica". O teste escreve um movimento (a velocidade, para onde
## se olha e o chão), anda o tempo do corpo na taxa de quadros que quiser e lê a pose
## depois dos modificadores (o sinal skeleton_updated; fora dele, a Godot devolve a pose
## de antes do IK). Confere, a 30, 60 e 144 quadros por segundo:
##   - quanto a sola escorrega em cada contato e quanto ela afunda no chão, em cada
##     situação (SITUATIONS): andar, correr, frear, curva, de lado, de ré, giro parado, a
##     guia, a rampa e a escada da cabana (com os degraus só dos pés);
##   - o pé no chão perto do lugar dele no clipe (é o que pega uma cadência errada: com a
##     trava, ela não escorrega mais, ela estica a perna);
##   - andando, sempre há um pé no chão; o joelho nunca dobra para trás;
##   - o tranco: arrancar para os quatro lados, frear, virar andando e a meia-volta no
##     mouse, em várias fases do passo e no lugar da 1ª e da 3ª pessoa (TUGS): quanto o
##     quadril cai num quadro só, e quanto o corpo agacha;
##   - parado num degrau, na guia ou na placa, em 1 s o pé sossega (RESTS);
##   - a mesma situação dá os mesmos passos em qualquer taxa;
##   - o giro parado: até 60° os pés não saem do lugar e a cabeça já olhou; depois, os
##     pés dão passinhos, um por vez;
##   - num giro rápido, o quadril não fica para trás a ponto de mudar de lado;
##   - o peso, medido nos ossos contra um corpo igual sem peso (Weightless): a inclinação
##     para onde se acelera, até 5°, o quadril que afunda ao arrancar e ao pousar, e os
##     pés encolhidos no pulo;
##   - um salto de lugar não inclina, não gira, não dá passo e não estica a perna;
##   - o corpo escondido segue na mesma fase, e volta no lugar certo;
##   - o detalhe: longe da câmera os pés não fazem conta nenhuma, no máximo quatro corpos
##     fazem, e na fronteira nada pisca nem estala;
##   - o jeito de andar (25.20), em cada um dos três: as mesmas situações, com os mesmos limites,
##     no Clássico e em personagens de pernas e braços bem diferentes; os mesmos passos do normal,
##     com o pé no mesmo lugar; o tronco e os braços mudam andando e somem na corrida; trocar no
##     meio do passo não estala;
##   - o passo pelo tamanho da perna (25.20.1): os personagens de perna curta cumprem os mesmos
##     limites, e trocar de modelo no meio do passo não pula a fase nem repete um passo;
##   - a própria régua: sem a trava, o escorregão passa do limite; com a cadência travada
##     em 1, a perna estica demais.

const RATES: Array[int] = [30, 60, 144]
## A sola conta como no chão a menos disto (m), a mesma régua do protótipo.
const CONTACT_HEIGHT := 0.01
## Os limites da fase (cm): o escorregão por contato e o afundamento.
const MAX_SLIP := 3.0
const MAX_SINK := 2.0
## Cada situação: quanto dura (s); em passo firme, o maior desvio (cm) entre o pé no chão e
## o lugar dele no clipe; e, em TODOS os quadros (arrancar e frear também), o quanto (cm) o
## quadril pode descer para a perna alcançar e o quanto dele num quadro de 1/60 s. Com a
## trava, é aí que um defeito aparece: o pé não escorrega, mas o corpo anda agachado ou aos
## trancos. Na rampa e na escada ele desce de verdade. São os números medidos, com uma folga.
const SITUATIONS: Dictionary[String, Array] = {
	"andar em casa (1,8)": [3.0, 6.0, 2.0, 1.5],
	"andar na rua (3,5)": [3.0, 11.0, 5.0, 2.5],
	"correr e frear (6,5)": [3.4, 19.0, 3.0, 3.5],
	"curva de 2,5 m": [3.0, 16.0, 4.0, 2.0],
	"de lado (1,8)": [3.0, 6.0, 4.0, 2.5],
	"de ré (1,1)": [3.0, 15.0, 3.0, 1.0],
	"giro parado (90°)": [2.0, 1.0, 4.0, 1.0],
	"devagar (0,7)": [3.0, 12.0, 1.0, 1.0],
	"guia de 12 cm (1,8)": [4.0, 6.0, 11.0, 3.5],
	"guia de 12 cm (3,5)": [3.0, 18.0, 6.0, 2.5],
	"rampa de 20° (1,8)": [4.0, 10.0, 18.0, 4.5],
	"trilha de 8,5°, correndo (6,5)": [3.0, 19.0, 6.0, 6.5],
	"escada, descer (1,8)": [3.0, 14.0, 28.0, 6.0],
	"escada, descer (3,5)": [2.4, 11.0, 29.0, 6.5],
	"escada, subir (1,8)": [3.0, 16.0, 19.0, 3.0],
	"escada, subir (3,5)": [2.4, 10.0, 5.0, 2.5],
	"parar na escada (1,8)": [3.0, 14.0, 21.0, 5.5],
}
## O TRANCO (24.8, a revisão): cada manobra do jogador, com o corpo no lugar da primeira
## ou da terceira pessoa, e o que ela pode: a queda do quadril num quadro de 1/60 s (cm) e
## o agachamento (cm). A câmera vai presa nesta cabeça.
const TUGS: Dictionary[String, Array] = {
	"parar de correr (6,5), 3ª": [7.5, 11.0],
	"parar de andar (3,5), 3ª": [4.0, 8.0],
	"andar virando 180° por segundo (3,5), 3ª": [3.5, 8.0],
	"meia-volta no mouse (3,5), 3ª": [4.0, 8.0],
	"arrancar (3,5), 3ª": [4.0, 8.0],
	"arrancar (6,5), 3ª": [8.0, 18.0],
	"parar de correr (6,5), 1ª": [5.0, 7.0],
	"parar de andar (3,5), 1ª": [4.0, 8.0],
	"andar virando 180° por segundo (3,5), 1ª": [3.5, 8.0],
	"meia-volta no mouse (3,5), 1ª": [3.5, 8.0],
	"arrancar (3,5), 1ª": [4.0, 8.0],
	"arrancar (6,5), 1ª": [8.0, 18.0],
}
## O jeito de andar (25.20), em personagens de proporções bem diferentes, e onde eles andam.
## As pernas vão de 28 cm (o Dinossauro) a 72 (o Tigre).
const CHARACTERS: Array[String] = ["cutesaurus", "astronauta", "ghostpumpking", "chillpenguin", "avocado", "skelly", "cooltiger"]
const CHARACTER_PLACES: Array[String] = ["andar em casa (1,8)", "andar na rua (3,5)", "rampa de 20° (1,8)", "escada, descer (1,8)"]
## Quanto (cm) o sobe e desce do jeito soma à queda do quadril num quadro de 1/60 s.
const BOUNCE_FALL := 0.5
## Onde se para, em vários pontos (m, do começo da pista): a escada, a guia e a placa.
const RESTS: Dictionary[String, Vector2] = {
	"escada, descer": Vector2(1.5, 2.9),
	"escada, subir": Vector2(1.5, 2.9),
	"guia de 12 cm": Vector2(1.2, 4.0),
	"placa de 4 cm": Vector2(1.2, 4.0),
}
const RESTS_EACH := 12
const REST_SECONDS := 1.0
## Para onde se arranca: a frente, a ré e os dois lados.
const WAYS: Array[Vector2] = [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]
## A distância (m) entre as pistas, lado a lado.
const LANE := 8.0
## A guia: onde começa e acaba (m) e a altura.
const CURB := Vector3(1.6, 3.8, 0.12)
## A placa da calçada, que só os pés enxergam, no mesmo lugar da guia (a altura).
const PAD := 0.044
## A rampa sobe daqui (m), por este tanto, e desce igual.
const SLOPE := Vector2(1.2, 1.6)
const SLOPE_ANGLE := deg_to_rad(20.0)
## A trilha da montanha, na parte mais inclinada: sobe a partir dali, sem fim.
const TRAIL := Vector2(1.2, 20.0)
const TRAIL_ANGLE := deg_to_rad(8.5)
## A escada da cabana (HomeCabin): o bico, dois degraus de 17 × 28 cm e a rampa invisível,
## que acaba a 1 m do bico, 51 cm abaixo.
const STAIR_TOP := 1.7
const STAIR_RAMP := 1.0
const STAIR_FALL := 0.51
const STEP := Vector2(0.28, 0.17)
## Até isto (m) para dentro da face de um degrau ou da guia, a sola só encosta nela.
const EDGE := 0.005
## Depois de quanto tempo (s) na mesma velocidade o passo é firme.
const STEADY_SECONDS := 0.4


var failures := 0
## O recuo do corpo na primeira pessoa, e o que a corrida soma (do PlayerAvatar, lido só
## depois dos autoloads que ele usa).
var _back: Vector2


## Os pés sem a trava: no chão, eles seguem o clipe (só para provar que a régua o pega).
class Unlocked:
	extends AvatarFeet

	func _choose(i: int, delta: float) -> void:
		super(i, delta)
		if feet[i].down:
			feet[i].spot = feet[i].home


## O passo que não acompanha a velocidade (idem).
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
	## O maior escorregão (m) e quando; o ponto mais fundo da sola (m) e quando.
	var slip: float = 0.0
	var slip_at: float = 0.0
	var lowest: float = 1.0
	var lowest_at: float = 0.0
	## Há quanto tempo (s) na mesma velocidade, e o maior desvio (m) do pé então.
	var steady: float = 0.0
	var strain: float = 0.0
	var releases: int = 0
	## Em todos os quadros: o quanto (m) o quadril desceu para as pernas alcançarem, e o
	## maior TRANCO, a queda dele em relação ao corpo num quadro de 1/60 s.
	var drop: float = 0.0
	var fall: float = 0.0
	## O quanto (m) a altura do chão debaixo de um pé mudou num quadro de 1/60 s.
	var hop: float = 0.0
	var _levels: Array[float] = [INF, INF]
	## O recuo (m) do corpo atrás da câmera: 0 na terceira pessoa (PlayerAvatar).
	var back: float = 0.0
	## Onde a pista começa, e o chão dela: a altura para a sola e para o corpo.
	var start: Vector3
	var track: String = ""
	## O pé mais baixo, no pior quadro: acima do chão = os dois no ar.
	var flight: float = 0.0
	var knee: float = 180.0
	var points: Array[Vector3] = []
	var _speed: float = 0.0
	var _height: float = INF
	var _frame: float = 1.0
	var _offset: Vector3 = Vector3.ZERO
	var poses: int = 0
	var hips: Transform3D
	var head: Transform3D

	func _init(root: Node, name: String, from: Vector3 = Vector3.ZERO, manner: int = 0, who: String = AvatarSpec.CLASSIC) -> void:
		label = name
		start = from
		for kind: String in ["guia", "rampa", "trilha", "escada", "placa"]:
			if kind in name:
				track = kind
		body = AvatarBody.new()
		body.spec = AvatarSpec.new()
		body.spec.body = who
		body.spec.walk = manner
		body.position = from + Vector3.UP * _body_height(0.0)
		root.add_child(body)
		body.set_detail(AvatarBody.Detail.FULL)
		body.settle()
		body.set_process(false)  # depois do settle, que o liga: quem anda o tempo é o teste
		skeleton = body.get_skeleton()
		if who == AvatarSpec.CLASSIC:
			_find_soles()
		else:
			# A malha de um personagem não tem a sola reta: vale a sola que os pés usam.
			for i in 2:
				var foot := body.get_feet().feet[i]
				soles.append([[[AvatarClips.LEFT_FOOT, AvatarClips.RIGHT_FOOT][i], foot.heel],
						[[AvatarClips.LEFT_TOES, AvatarClips.RIGHT_TOES][i], foot.ball]])
		skeleton.skeleton_updated.connect(_measure)

	## Troca as contas do corpo (LockedCadence, Weightless).
	func use_motion(kind: GDScript) -> void:
		body._motion = kind.new(body._model, body.get_animation_player())
		body._legs.motion = body._motion
		body.get_feet().motion = body._motion

	## Troca a peça dos pés (Unlocked).
	func use_feet(kind: GDScript) -> void:
		body._legs.feet = kind.new()
		body._legs.setup_feet(skeleton)

	func step(delta: float) -> void:
		time += delta
		body.global_position += Vector3(velocity.x, 0.0, velocity.z) * delta
		if track != "":
			body.global_position.y = _body_height(body.global_position.z - start.z)
		body.rotation.y = look
		steady = steady + delta if is_equal_approx(velocity.length(), _speed) and _speed > 0.0 else 0.0
		_speed = velocity.length()
		body.move(body.global_basis.inverse() * velocity, on_floor)
		# O recuo é atrás do quadril, como no PlayerAvatar._place_bodies.
		var offset := Basis(Vector3.UP, look + body.get_hips_turn()) * Vector3.FORWARD * back
		body.global_position += offset - _offset
		_offset = offset
		_frame = delta * 60.0
		body.advance(delta)
		if body.take_step():
			steps += 1
			strides += 1 if body.get_step_phase() >= 0.0 else 0

	## O chão debaixo de um ponto da sola, "ahead" m depois do começo da pista.
	func _sole_height(ahead: float) -> float:
		match track:
			"guia":
				return CURB.z if ahead > CURB.x and ahead < CURB.y else 0.0
			"placa":
				return PAD if ahead > CURB.x and ahead < CURB.y else 0.0
			"escada":
				var past := _down_stairs(ahead)
				if past < 0.0:
					return STAIR_FALL
				return maxf(STAIR_FALL - STEP.y * (floorf(past / STEP.x) + 1.0), 0.0)
		return _body_height(ahead)

	## A altura do corpo: a cápsula do jogador rola por cima da quina da guia, e na escada
	## ele anda na rampa invisível.
	func _body_height(ahead: float) -> float:
		match track:
			"guia":
				var off := maxf(maxf(CURB.x - ahead, ahead - CURB.y), 0.0)
				return maxf(CURB.z - 0.4 + sqrt(maxf(0.16 - off * off, 0.0)), 0.0)
			"rampa":
				var half := absf(ahead - SLOPE.x - SLOPE.y)
				return maxf(SLOPE.y - half, 0.0) * tan(SLOPE_ANGLE)
			"trilha":
				return clampf(ahead - TRAIL.x, 0.0, TRAIL.y) * tan(TRAIL_ANGLE)
			"escada":
				return STAIR_FALL * (1.0 - clampf(_down_stairs(ahead) / STAIR_RAMP, 0.0, 1.0))
		return 0.0

	## Quanto (m) um ponto dentro da guia ou da escada está para dentro da face dela.
	func _into_step(ahead: float) -> float:
		if track == "guia":
			return minf(ahead - CURB.x, CURB.y - ahead)
		var past := _down_stairs(ahead)
		return -past if past < 0.0 else STEP.x - fposmod(past, STEP.x)

	## Quanto (m) depois do bico da varanda, no sentido de quem desce.
	func _down_stairs(ahead: float) -> float:
		return STAIR_TOP + STAIR_RAMP - ahead if "subir" in label else ahead - STAIR_TOP

	func bone(bone_name: StringName) -> Transform3D:
		return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name))

	func foot_height(foot: int) -> float:
		return minf(_above(points[foot * 2]), _above(points[foot * 2 + 1]))

	func _above(point: Vector3) -> float:
		return point.y - _sole_height(point.z - start.z)

	func _measure() -> void:
		poses += 1
		points.clear()
		for sole in soles:
			for part: Array in sole:
				# A sola está em metros, e o esqueleto de um personagem pode ter escala.
				points.append(bone(part[0]).orthonormalized() * (part[1] as Vector3))
		hips = bone(AvatarClips.HIPS)
		head = bone(AvatarClips.HEAD)
		for i in 4:
			var above := _above(points[i])
			if above < 0.0 and track in ["guia", "escada"]:
				# Encostar na quina não é afundar. Mais para dentro que isso, vale a altura toda.
				above = 0.0 if _into_step(points[i].z - start.z) < EDGE else above
			if above < lowest:
				lowest = above
				lowest_at = time
			if above > CONTACT_HEIGHT:
				touched[i] = Vector3.INF
			elif touched[i] == Vector3.INF:
				touched[i] = points[i]
			else:
				var gone := points[i] - touched[i]
				var far := Vector2(gone.x, gone.z).length()
				if far > slip:
					slip = far
					slip_at = time
		if steady >= STEADY_SECONDS:
			strain = maxf(strain, body.get_feet().strain())
		else:
			releases = body.get_feet().releases
		drop = maxf(drop, -body._legs._drop)
		var height := hips.origin.y - body.global_position.y
		fall = maxf(fall, (_height - height) / _frame if _height != INF else 0.0)
		_height = height
		for i in 2:
			var level := body.get_feet().feet[i].level
			hop = maxf(hop, absf(level - _levels[i]) / _frame if _levels[i] != INF else 0.0)
			_levels[i] = level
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
	_build_tracks()
	var avatar: GDScript = load("res://player/player_avatar.gd")
	_back = Vector2(avatar.FIRST_PERSON_BACK, avatar.SPRINT_BACK)
	for i in 3:
		await physics_frame
	var steps: Dictionary[String, Array] = {}
	for rate in RATES:
		await _check_situations(rate, steps)
	print("== A mesma coisa em qualquer taxa de quadros ==")
	for label in SITUATIONS:
		var counts := steps[label]
		_check("%s: %s passos a %s quadros" % [label, counts, RATES], counts.max() - counts.min() <= 1)
	await _check_manners(steps)
	await _check_ruler()
	for rate in RATES:
		await _check_tugs(rate)
		await _check_turn(rate)
		await _check_weight(rate)
	await _check_rest()
	await _check_jump_of_place()
	await _check_hidden()
	await _check_detail()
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
		walkers.append(Walker.new(root, label, _lane(label)))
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
		_check("%s: escorrega até %.1f cm, aos %.2f s" % [walker.label, walker.slip * 100.0, walker.slip_at],
				walker.poses > 30 and walker.slip * 100.0 <= MAX_SLIP)
		_check("%s: afunda até %.1f cm, aos %.2f s" % [walker.label, maxf(-walker.lowest, 0.0) * 100.0, walker.lowest_at],
				walker.lowest * 100.0 > -MAX_SINK)
		var loose := walker.body.get_feet().releases - walker.releases
		_check("%s: em passo firme, o pé fica a até %.1f cm do clipe, e a trava não solta (%d; %d no arranque)" % [
				walker.label, walker.strain * 100.0, loose, walker.releases],
				walker.strain * 100.0 <= float(SITUATIONS[walker.label][1]) and loose == 0)
		_check("%s: do começo ao fim, o quadril desce até %.1f cm, e até %.1f num quadro" % [
				walker.label, walker.drop * 100.0, walker.fall * 100.0],
				walker.drop * 100.0 <= float(SITUATIONS[walker.label][2])
				and walker.fall * 100.0 <= float(SITUATIONS[walker.label][3]))
		if walker.track == "trilha":
			_check("%s: o pé acha o chão à frente (a altura dele muda até %.1f cm num quadro)" % [walker.label, walker.hop * 100.0],
					walker.hop < 0.08)
		_check("%s: joelho nunca para trás (%.0f°)" % [walker.label, walker.knee], walker.knee > -15.0)
		if walker.label.begins_with("andar em casa") or walker.label.begins_with("devagar"):
			_check("%s: sempre um pé no chão (o mais baixo, %.1f cm)" % [walker.label, walker.flight * 100.0], walker.flight < 0.03)
		if not steps.has(walker.label):
			steps[walker.label] = []
		steps[walker.label].append(walker.strides)
		walker.body.queue_free()


# --- O jeito de andar ------------------------------------------------------------------------

func _check_manners(steps: Dictionary[String, Array]) -> void:
	print("== O jeito de andar, no Clássico ==")
	var manners := range(1, AvatarClips.WALKS.size())
	for k in RATES.size():
		var expected: Dictionary[String, int] = {}
		for label in SITUATIONS:
			expected[label] = steps[label][k]
		await _check_manner_places([AvatarSpec.CLASSIC], manners, RATES[k], SITUATIONS.keys(), expected)
	print("== O jeito de andar, nos personagens ==")
	var keepers: Array[AvatarBody] = []  # seguram os modelos: os corpos já nascem com eles
	for who in CHARACTERS:
		var keeper := AvatarBody.new()
		keeper.spec = AvatarSpec.new()
		keeper.spec.body = who
		keeper.visible = false
		root.add_child(keeper)
		while keeper.is_loading():
			await process_frame
		keepers.append(keeper)
	for rate in RATES:
		await _check_manner_places(CHARACTERS, range(AvatarClips.WALKS.size()), rate, CHARACTER_PLACES, {})
	for keeper in keepers:
		keeper.queue_free()
	await _check_manner_pose()
	await _check_manner_change()
	await _check_leg_change()


## Um corpo por avatar, jeito e lugar, todos juntos (é mais rápido, e um não enxerga o outro). Os
## limites são os do normal.
func _check_manner_places(avatars: Array[String], manners: Array, rate: int, places: Array, expected: Dictionary[String, int]) -> void:
	var delta := 1.0 / rate
	var groups: Dictionary[String, Array] = {}
	var moving: Array[Walker] = []
	for who in avatars:
		for manner: int in manners:
			var group: Array[Walker] = []
			for label: String in places:
				group.append(Walker.new(root, label, _lane(label), manner, who))
			groups["%s, %s" % [who, AvatarClips.WALKS[manner]["name"]]] = group
			moving.append_array(group)
	while not moving.is_empty():
		for walker in moving:
			_drive(walker, delta)
		await _tick(moving, delta)
		moving = moving.filter(func(w: Walker) -> bool: return w.time < float(SITUATIONS[w.label][0]))
	await process_frame
	for title in groups:
		_judge_manner(title, groups[title], rate, expected)
	for walker: Walker in groups.values().reduce(func(all: Array, group: Array) -> Array: return all + group, []):
		walker.body.queue_free()


func _judge_manner(title: String, walkers: Array, rate: int, expected: Dictionary[String, int]) -> void:
	var slip: Walker = walkers[0]
	var deep: Walker = walkers[0]
	var bad: Array[String] = []
	for walker: Walker in walkers:
		slip = walker if walker.slip > slip.slip else slip
		deep = walker if walker.lowest < deep.lowest else deep
		if walker.poses < 30 or walker.knee < -15.0:
			bad.append("%s: %d poses, joelho %.0f°" % [walker.label, walker.poses, walker.knee])
		if expected.is_empty():
			continue  # os limites do corpo e da perna são medidas do Clássico
		var limits := SITUATIONS[walker.label]
		if walker.strain * 100.0 > limits[1] or walker.drop * 100.0 > limits[2] or walker.fall * 100.0 > limits[3] + BOUNCE_FALL:
			bad.append("%s: pé a %.1f cm, quadril %.1f e %.1f num quadro" % [walker.label, walker.strain * 100.0, walker.drop * 100.0, walker.fall * 100.0])
		if walker.strides != expected[walker.label]:
			bad.append("%s: %d passos, e o normal %d" % [walker.label, walker.strides, expected[walker.label]])
	_check("%s, a %d quadros: escorrega até %.1f cm (%s) e afunda até %.1f (%s)" % [title, rate, slip.slip * 100.0, slip.label,
			maxf(-deep.lowest, 0.0) * 100.0, deep.label], slip.slip * 100.0 <= MAX_SLIP and deep.lowest * 100.0 > -MAX_SINK)
	_check("  o corpo e as pernas dentro dos limites %s" % str(bad), bad.is_empty())


## Contra o normal, lado a lado: o pé no mesmo lugar, e o tronco e os braços diferentes, andando em
## casa, na rua e parado. Na corrida, nada sobra do jeito.
func _check_manner_pose() -> void:
	print("== O que o jeito muda ==")
	var delta := 1.0 / 60.0
	for speed: float in [0.0, 1.8, 3.5, 6.5]:
		var walkers: Array[Walker] = []
		for manner in AvatarClips.WALKS.size():
			walkers.append(Walker.new(root, "jeito", Vector3(manner * 2.0 - 60.0, 0.0, -60.0), manner))
		var feet: Array[float] = [0.0, 0.0, 0.0, 0.0]
		var upper: Array[float] = [0.0, 0.0, 0.0, 0.0]
		var apart := INF
		for i in 150:
			for walker in walkers:
				walker.velocity.z = move_toward(walker.velocity.z, speed, speed / 0.3 * delta)
			await _tick(walkers, delta)
			if i < 40:
				continue
			for manner in range(1, walkers.size()):
				for k in 2:
					var foot := walkers[manner].body.get_feet().feet[k]
					var normal := walkers[0].body.get_feet().feet[k]
					if foot.down and normal.down:
						feet[manner] = maxf(feet[manner], (foot.spot - walkers[manner].start).distance_to(normal.spot - walkers[0].start))
				upper[manner] = maxf(upper[manner], _upper_gap(walkers[manner], walkers[0]))
		for manner in range(1, walkers.size()):
			for other in range(1, manner):
				apart = minf(apart, _upper_gap(walkers[manner], walkers[other]))
		var gaps := upper.slice(1)
		if speed > AvatarMotion.MANNER_SPEEDS.y:
			_check("a %.1f m/s, a corrida é a mesma (%.1f° de diferença)" % [speed, gaps.max()], gaps.max() < 1.0)
		else:
			_check("a %.1f m/s, cada jeito muda o tronco e os braços (%.0f°, %.0f° e %.0f°), e um não é o outro (%.0f°)" % [speed,
					gaps[0], gaps[1], gaps[2], apart], gaps.min() > 12.0 and apart > 8.0)
		_check("  e o pé fica onde o normal pisa (%.2f cm)" % (feet.max() * 100.0), feet.max() < 0.005)
		for walker in walkers:
			walker.body.queue_free()


## O maior giro (graus) entre os ossos de cima de dois corpos.
func _upper_gap(a: Walker, b: Walker) -> float:
	var most := 0.0
	for bone in AvatarClips.UPPER_BONES:
		var index := a.skeleton.find_bone(bone)
		most = maxf(most, rad_to_deg(a.skeleton.get_bone_pose_rotation(index).angle_to(b.skeleton.get_bone_pose_rotation(index))))
	return most


## Trocar de jeito parado e andando: por quadro, nenhum osso gira mais que um tanto a mais do que
## já giraria. O modelo e o esqueleto continuam os mesmos, e a fase do passo também.
func _check_manner_change() -> void:
	print("== Trocar de jeito ==")
	var delta := 1.0 / 60.0
	for speed: float in [0.0, 1.8]:
		var walker := Walker.new(root, "troca", Vector3(-80.0, 0.0, -60.0))
		var plain := Walker.new(root, "sem troca", Vector3(-84.0, 0.0, -60.0))
		var both: Array[Walker] = [walker, plain]
		var skeleton := walker.skeleton
		var before: Dictionary[StringName, Quaternion] = {}
		var most := 0.0
		for i in 240:
			for each in both:
				each.velocity.z = move_toward(each.velocity.z, speed, 6.0 * delta)
			if i in [60, 65, 120, 180]:  # a segunda, no meio da primeira
				var spec := AvatarSpec.new()
				spec.walk = {60: 1, 65: 3, 120: 2, 180: 0}[i]
				walker.body.apply_spec(spec)
			await _tick(both, delta)
			for bone in AvatarClips.UPPER_BONES:
				var now := skeleton.get_bone_pose_rotation(skeleton.find_bone(bone))
				if i > 40:
					most = maxf(most, rad_to_deg(now.angle_to(before[bone])))
				before[bone] = now
		_check("a %.1f m/s, nada estala (%.1f° num quadro, no osso que mais gira)" % [speed, most], most < 9.0)
		# Parado, a respiração do Idle pode voltar noutro ponto da volta: só uns graus.
		var gap := _upper_gap(walker, plain)
		_check("  o corpo é o mesmo, na mesma fase, e de volta ao normal (%.1f°)" % gap, walker.body.get_skeleton() == skeleton
				and walker.body.get_step_phase() == plain.body.get_step_phase() and gap < (0.1 if speed > 0.0 else 6.0))
		for each in both:
			each.body.queue_free()


## O passo pela perna (25.20.1): a curta dá mais passos na mesma velocidade, a longa fica com os do
## Clássico, e trocar de modelo no meio do passo não pula a fase nem dá um passo a mais.
func _check_leg_change() -> void:
	print("== O passo pelo tamanho da perna ==")
	var scales: Dictionary[String, float] = {}
	for who: String in ["human", "astronacho", "cooltiger", "astronauta", "cutesaurus"]:
		var body := AvatarBody.new()
		body.spec = AvatarSpec.new()
		body.spec.body = who
		root.add_child(body)
		while body.is_loading():
			await process_frame
		body.settle()
		scales[who] = body._motion.step_scale
		body.queue_free()
	_check("o Clássico e quem tem a perna maior (Astro Nacho) têm o passo do clipe", scales["human"] == 1.0 and scales["astronacho"] == 1.0)
	_check("a perna mais curta encurta mais o passo (Tigre %.2f, Astronauta %.2f, Dinossauro %.2f)" % [scales["cooltiger"], scales["astronauta"], scales["cutesaurus"]],
			scales["cooltiger"] < 1.0 and scales["astronauta"] < scales["cooltiger"] and scales["cutesaurus"] < scales["astronauta"])
	_check("uma perna de 5 cm não vira hélice (%.2f, o de 25 cm)" % AvatarLegs.step_scale_of(0.05),
			AvatarLegs.step_scale_of(0.05) == AvatarLegs.step_scale_of(0.25) and AvatarLegs.step_scale_of(0.05) > 0.5)
	var keeper := AvatarBody.new()  # segura o modelo: a troca é na hora
	keeper.spec = AvatarSpec.new()
	keeper.spec.body = "astronauta"
	root.add_child(keeper)
	while keeper.is_loading():
		await process_frame
	var delta := 1.0 / 60.0
	for at: int in [90, 97, 104, 111, 118]:  # em vários pontos da volta
		var walker := Walker.new(root, "troca de perna", Vector3(-90.0, 0.0, -60.0))
		walker.skeleton.skeleton_updated.disconnect(walker._measure)  # a troca joga fora este esqueleto
		var most := 0.0
		var closest := 999
		var last := -1
		for i in 240:
			walker.velocity.z = move_toward(walker.velocity.z, 1.8, 6.0 * delta)
			if i in [at, at + 40]:
				var spec := AvatarSpec.new()
				spec.body = "astronauta" if i == at else AvatarSpec.CLASSIC
				walker.body.apply_spec(spec)
			var before := walker.body.get_step_phase()
			var steps := walker.steps
			walker.step(delta)
			if before >= 0.0:
				most = maxf(most, fposmod(walker.body.get_step_phase() - before, 1.0) / (walker.body._motion.cadence * delta))
			if walker.steps > steps:
				closest = mini(closest, i - last) if last >= 0 else closest
				last = i
			await process_frame
		_check("trocar no quadro %d: a fase anda no ritmo (%.2f do esperado) e nenhum passo se repete (o menor intervalo, %d quadros)" % [at, most, closest],
				most < 1.01 and closest >= 17)
		walker.body.queue_free()
	keeper.queue_free()


## A régua pega um passo errado? Sem a trava, o pé patina; com a cadência travada em 1, a
## trava segura o pé, e a perna fica para trás.
func _check_ruler() -> void:
	print("== A régua ==")
	var labels: Array[String] = ["andar em casa (1,8)", "de ré (1,1)", "escada, descer (1,8)"]
	var walkers: Array[Walker] = []
	for label in labels:
		var walker := Walker.new(root, label, _lane(label))
		walker.use_feet(Unlocked)
		walkers.append(walker)
	var locked := Walker.new(root, "andar na rua (3,5)")
	locked.use_motion(LockedCadence)
	walkers.append(locked)
	for i in 180:
		for walker in walkers:
			_drive(walker, 1.0 / 60.0)
		await _tick(walkers, 1.0 / 60.0)
	for walker in walkers:
		if walker != locked:
			_check("%s, sem a trava: passa do limite (%.1f cm)" % [walker.label, walker.slip * 100.0], walker.slip * 100.0 > MAX_SLIP * 2.0)
		walker.body.queue_free()
	_check("com a cadência travada em 1, a perna estica (%.1f cm, solta %d vezes)" % [locked.strain * 100.0,
			locked.body.get_feet().releases], locked.strain * 100.0 > float(SITUATIONS[locked.label][1]))


# --- O tranco do quadril --------------------------------------------------------------------

## Cada manobra a 60 e, com menos pontos de partida, a 30 e a 144 quadros por segundo. O
## jogador vem andando e para em FASES diferentes do passo, que é de onde o tranco depende.
func _check_tugs(rate: int) -> void:
	print("== O tranco do quadril, a %d quadros por segundo ==" % rate)
	var worst := await _measure_tugs(rate, 12 if rate == 60 else 4)
	for label in TUGS:
		var falls: Array = worst[label][0]
		_check("%s: num quadro, o quadril cai %.1f cm (no meio) e %.1f (no pior); o corpo agacha até %.1f" % [label,
				falls[falls.size() / 2], falls[-1], worst[label][1]],
				falls[-1] <= float(TUGS[label][0]) and worst[label][1] <= float(TUGS[label][1]))


## Por manobra: [as quedas (cm) de cada ponto de partida, em ordem; o maior agachamento].
func _measure_tugs(rate: int, phases: int, detail: AvatarBody.Detail = AvatarBody.Detail.FULL) -> Dictionary[String, Array]:
	var delta := 1.0 / rate
	var walkers: Array[Walker] = []
	for label in TUGS:
		for way in (WAYS if "arrancar" in label else [Vector2.DOWN]):
			for phase in phases:
				var walker := Walker.new(root, label, Vector3(walkers.size() * 2.0 - 150.0, 0.0, -100.0))
				walker.body.set_detail(detail)
				# Uma volta do passo dura perto de 0,7 s.
				walker.set_meta(&"until", 0.8 + 0.7 * phase / phases)
				walker.set_meta(&"way", way)
				walkers.append(walker)
	for i in int(3.6 * rate):
		for walker in walkers:
			_drive_tug(walker, delta)
		await _tick(walkers, delta)
	await process_frame
	var worst: Dictionary[String, Array] = {}
	for walker in walkers:
		if not worst.has(walker.label):
			worst[walker.label] = [[], 0.0]
		worst[walker.label][0].append(walker.fall * 100.0)
		worst[walker.label][1] = maxf(worst[walker.label][1], walker.drop * 100.0)
		walker.body.queue_free()
	for label in worst:
		worst[label][0].sort()
	return worst


## O jogador faz a manobra: as teclas ("way") viram velocidade com o peso dele.
func _drive_tug(walker: Walker, delta: float) -> void:
	var until: float = walker.get_meta(&"until")
	var after := walker.time - until
	var way := Vector2.DOWN  # Y para a frente do corpo, X para a esquerda dele
	var sprint := "6,5" in walker.label
	if walker.time < until:
		pass
	elif "parar" in walker.label:
		way = Vector2.ZERO
	elif "arrancar" in walker.label:
		way = walker.get_meta(&"way") if after > 1.0 else Vector2.ZERO
	elif "virando" in walker.label:
		walker.look += PI * delta if after < 1.5 else 0.0
	else:
		walker.look = minf(after / 0.25, 1.0) * PI
	if after >= (1.0 if "arrancar" in walker.label else 0.0) and not walker.has_meta(&"began"):
		walker.set_meta(&"began", true)
		walker.fall = 0.0
		walker.drop = 0.0
	var wanted := (way * PlayerMotion.full_speed(1.0, sprint, way.y < 0.0)).rotated(-walker.look)
	var velocity := Vector2(walker.velocity.x, walker.velocity.z)
	var peak := PlayerMotion.peak(walker.get_meta(&"peak", 0.0), velocity, wanted)
	walker.set_meta(&"peak", peak)
	velocity = PlayerMotion.advance(velocity, wanted, peak, true, delta)
	walker.velocity = Vector3(velocity.x, 0.0, velocity.y)
	if "1ª" in walker.label:
		var run := float(AvatarClips.CLIPS[AvatarClips.RUN]["speed"])
		var fast := float(AvatarClips.CLIPS[AvatarClips.SPRINT]["speed"])
		walker.back = _back.x + _back.y * clampf(inverse_lerp(run, fast, velocity.length()), 0.0, 1.0)


# --- Parado, o pé sossega --------------------------------------------------------------------

## Quem para num degrau, na beira da guia ou da placa, em qualquer ponto dela, se ajeita e
## fica: um segundo depois não há passinho nem som.
func _check_rest() -> void:
	print("== Parado, o pé sossega ==")
	var delta := 1.0 / 60.0
	var walkers: Array[Walker] = []
	for place in RESTS:
		for speed: float in [1.8, 3.5]:
			for i in RESTS_EACH:
				var walker := Walker.new(root, place, _lane(place + " (1,8)"))
				walker.set_meta(&"speed", speed)
				# Do começo da quina até meio metro depois do fim dela.
				walker.set_meta(&"until", (RESTS[place].x + (RESTS[place].y - RESTS[place].x) * i / RESTS_EACH) / speed)
				walkers.append(walker)
	var longest := 0.0
	for walker in walkers:
		longest = maxf(longest, walker.get_meta(&"until"))
	var late: Dictionary[String, int] = {}
	var restless: Dictionary[String, int] = {}
	for i in int((longest + REST_SECONDS + 2.0) / delta):
		var before: Array[int] = []
		for walker in walkers:
			before.append(walker.steps)
			var speed: float = walker.get_meta(&"speed") if walker.time < float(walker.get_meta(&"until")) else 0.0
			walker.velocity.z = move_toward(walker.velocity.z, speed, 14.0 * delta)
		await _tick(walkers, delta)
		for k in walkers.size():
			var walker := walkers[k]
			var still := walker.time - float(walker.get_meta(&"until")) - 0.25
			if still < REST_SECONDS:
				continue
			var moving := walker.body.get_feet().feet.any(func(foot: AvatarFeet.Foot) -> bool: return not foot.down)
			if walker.steps != before[k] or moving:
				late[walker.label] = late.get(walker.label, 0) + walker.steps - before[k]
				if not walker.has_meta(&"restless"):
					walker.set_meta(&"restless", true)
					restless[walker.label] = restless.get(walker.label, 0) + 1
	for place in RESTS:
		_check("%s: de %d paradas, %d com o pé se mexendo depois de %.0f s (%d sons)" % [place, RESTS_EACH * 2,
				restless.get(place, 0), REST_SECONDS, late.get(place, 0)], restless.get(place, 0) == 0)
	for walker in walkers:
		walker.body.queue_free()


# --- As pistas ------------------------------------------------------------------------------

## A placa não é uma situação: fica na pista de antes da primeira.
func _lane(label: String) -> Vector3:
	return Vector3(LANE * SITUATIONS.keys().find(label), 0.0, 0.0)


## O chão de verdade, com colisão: um piso liso e, nas pistas que pedem, a guia, a rampa e
## a escada (a rampa no mundo e os degraus na camada dos pés, como na cabana).
func _build_tracks() -> void:
	var world := StaticBody3D.new()
	var feet := AvatarFeet.make_surface()
	var ramps := StaticBody3D.new()
	AvatarFeet.hide_from_feet(ramps)
	root.add_child(ramps)
	root.add_child(world)
	root.add_child(feet)
	_solid(world, Vector3(-200.0, -1.0, -200.0), Vector3(400.0, 0.0, 200.0))
	_solid(feet, Vector3(-LANE - 2.0, -0.5, CURB.x), Vector3(-LANE + 2.0, PAD, CURB.y))
	for label in SITUATIONS:
		var x := _lane(label).x
		if "guia" in label:
			_solid(world, Vector3(x - 2.0, -0.5, CURB.x), Vector3(x + 2.0, CURB.z, CURB.y))
		elif "trilha" in label:
			_wedge(world, x, [Vector2(TRAIL.x, 0.0), Vector2(TRAIL.x + TRAIL.y, TRAIL.y * tan(TRAIL_ANGLE)), Vector2(TRAIL.x + TRAIL.y, 0.0)])
		elif "rampa" in label:
			var top := SLOPE.y * tan(SLOPE_ANGLE)
			_wedge(world, x, [Vector2(SLOPE.x, 0.0), Vector2(SLOPE.x + SLOPE.y, top), Vector2(SLOPE.x + SLOPE.y * 2.0, 0.0)])
		elif "escada" in label:
			# Descendo, a varanda vem primeiro; subindo, o espelho disto.
			var way := -1.0 if "subir" in label else 1.0
			var nose := STAIR_TOP + (STAIR_RAMP if way < 0.0 else 0.0)
			_solid(world, Vector3(x - 2.0, -0.5, nose - way * 8.0), Vector3(x + 2.0, STAIR_FALL, nose))
			_wedge(ramps, x, [Vector2(nose, 0.0), Vector2(nose, STAIR_FALL), Vector2(nose + way * STAIR_RAMP, 0.0)])
			for i: int in [1, 2]:
				_solid(feet, Vector3(x - 2.0, -0.5, nose + way * STEP.x * (i - 1)),
						Vector3(x + 2.0, STAIR_FALL - STEP.y * i, nose + way * STEP.x * i))


func _solid(body: StaticBody3D, from: Vector3, to: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = (to - from).abs()
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = (from + to) / 2.0
	body.add_child(shape)


## Um prisma de 4 m de largura, com este perfil (z, y).
func _wedge(body: StaticBody3D, x: float, profile: Array[Vector2]) -> void:
	var points := PackedVector3Array()
	for p in profile:
		points.append(Vector3(x - 2.0, p.y, p.x))
		points.append(Vector3(x + 2.0, p.y, p.x))
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var shape := CollisionShape3D.new()
	shape.shape = hull
	body.add_child(shape)


## O movimento de cada situação: arranca e freia no tempo do peso médio (0,30 e 0,25 s).
func _drive(walker: Walker, delta: float) -> void:
	var t := walker.time
	var ahead := Vector3.BACK
	var speed := 0.0
	match walker.label:
		"andar em casa (1,8)": speed = 1.8 if t < 2.2 else 0.0
		"andar na rua (3,5)": speed = 3.5 if t < 2.2 else 0.0
		"correr e frear (6,5)": speed = 6.5 if t < 2.4 else 0.0
		"trilha de 8,5°, correndo (6,5)": speed = 6.5 if t < 2.2 else 0.0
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
		"guia de 12 cm (1,8)", "rampa de 20° (1,8)": speed = 1.8 if t < 3.4 else 0.0
		"guia de 12 cm (3,5)": speed = 3.5 if t < 2.2 else 0.0
		"escada, descer (1,8)", "escada, subir (1,8)": speed = 1.8 if t < 2.3 else 0.0
		"escada, descer (3,5)", "escada, subir (3,5)": speed = 3.5 if t < 1.6 else 0.0
		"parar na escada (1,8)": speed = 1.8 if t < 1.2 else 0.0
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
	_check("ao voltar, já no primeiro quadro, quase a mesma pose (%.1f cm: o lugar da trava)" % (worst * 100.0), worst < 0.08)
	for i in 80:  # uma volta do passo
		await _tick(both, delta)
	worst = 0.0
	for i in 4:
		worst = maxf(worst, seen.points[i].distance_to(hidden.points[i]))
	_check("e uma volta depois os dois pisam no mesmo lugar (%.2f cm)" % (worst * 100.0), worst < 0.005)
	for walker in both:
		walker.body.queue_free()


# --- O detalhe por distância ------------------------------------------------------------------

func _check_detail() -> void:
	print("== O detalhe por distância ==")
	var delta := 1.0 / 60.0
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var walker := Walker.new(root, "longe")
	walker.body.set_detail(AvatarBody.Detail.AUTO)
	var all: Array[Walker] = [walker]
	var feet := walker.body.get_feet()
	camera.position = Vector3(0.0, 0.0, 20.0)
	for i in 60:
		await _tick(all, delta)
	_check("a 20 m, os pés não fazem conta (%d raios, peso %.1f)" % [feet.rays, feet.weight], feet.rays == 0 and feet.weight == 0.0)
	# Chega a 12 m, e depois fica indo e vindo em volta da fronteira.
	var before := walker.points.duplicate()
	var jump := 0.0
	var changes := 0
	var was := false
	for i in 600:
		camera.position.z = 14.0 + 0.9 * sin(i * 0.2) if i >= 60 else lerpf(20.0, 12.0, i / 60.0)
		walker.look = deg_to_rad(30.0)  # torto, para a trava e o clipe discordarem
		await _tick(all, delta)
		var on := feet.weight > 0.5
		changes += 1 if on != was else 0
		was = on
		for k in 4:
			jump = maxf(jump, walker.points[k].distance_to(before[k]))
		before = walker.points.duplicate()
	_check("a 12 m eles ligam, e em volta da fronteira (13 a 15 m) não piscam (%d trocas)" % changes, was and changes == 1)
	_check("e ligar não estala (o maior passo num quadro: %.1f cm)" % (jump * 100.0), jump < 0.01)
	camera.position.z = 16.0
	for i in 30:
		await _tick(all, delta)
	_check("a 16 m, desligam (%d raios)" % feet.rays, feet.rays == 0 and feet.weight == 0.0)
	# Seis corpos perto: só os quatro mais perto pisam no chão.
	camera.position = Vector3(0.0, 1.0, -3.0)
	for i in 5:
		var other := Walker.new(root, "vizinho %d" % i, Vector3(0.0, 0.0, 1.0 + i))
		other.body.set_detail(AvatarBody.Detail.AUTO)
		all.append(other)
	for i in 40:
		await _tick(all, delta)
	var full := all.map(func(w: Walker) -> bool: return w.body.get_feet().weight == 1.0)
	_check("de seis corpos perto, só os quatro mais perto (%s)" % [full], full == [true, true, true, true, false, false])
	# Quem está atrás da câmera perde a vaga para quem aparece, mesmo estando mais perto.
	camera.rotation.y = PI
	walker.body.global_position.z = -8.0
	for i in 40:
		await _tick(all, delta)
	full = all.map(func(w: Walker) -> bool: return w.body.get_feet().weight == 1.0)
	_check("o que está atrás da câmera dá a vaga ao quinto (%s)" % [full], full == [false, true, true, true, true, false])
	# Dois no mesmo lugar são os dois corpos do jogador na primeira pessoa: uma vaga.
	all[1].body.global_position.z = 2.0
	for i in 40:
		await _tick(all, delta)
	full = all.map(func(w: Walker) -> bool: return w.body.get_feet().weight == 1.0)
	_check("os dois corpos do jogador ocupam uma vaga só (%s)" % [full], full == [false, true, true, true, true, true])
	for each in all:
		each.body.queue_free()
	camera.queue_free()


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
