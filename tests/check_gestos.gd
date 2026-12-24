extends SceneTree
## Teste dos gestos (Fase 24.11), num chão liso, sem a cidade. A pose se lê no osso, depois
## dos modificadores, e se compara com a de um corpo GÊMEO, que nasceu junto e não gesticula:
##   - os números da tabela são os do contrato da rede;
##   - cada gesto toca e volta ao parado; o que se repete vai até alguém parar; a sola não
##     entra no chão (nem na calçada, que só os pés veem) e o quadril não dá tranco;
##   - o corpo que nunca anda (o holograma) também gesticula, e volta à pose dele;
##   - dançar junto: a menos de 4 m, a mesma dança entra na fase do vizinho;
##   - andar, pular, focar, viajar, deitar, a abertura, um jogo abrindo e o hub dormindo
##     acabam com o gesto (um caso por porta de entrada);
##   - a câmera da 1ª pessoa não sai do lugar nem vira nas danças, e a visão não muda;
##   - a roda: segurar abre, o toque curto e soltar no meio não fazem nada, o mouse e o
##     analógico escolhem sem virar a câmera; com um painel, sem HUD, na viagem, na
##     abertura, no foco, na cama ou com um jogo abrindo, ela não abre, e se já estava
##     aberta, fecha sem fazer nada.
##
## RODA EM TEMPO ACELERADO, com --fixed-fps 60 (o run_tests.sh já passa). Depois de "--",
## só as partes pedidas (ex.: "-- corpo roda").

const CONFIG := "user://config.cfg"
const Passo := preload("res://tests/check_passo.gd")
const Cabeca := preload("res://tests/check_cabeca.gd")
const DELTA := 1.0 / 60.0
## Os ossos que dizem a pose.
const BONES: Array[StringName] = [&"Hips", &"Head", &"LeftHand", &"RightHand", &"LeftFoot", &"RightFoot"]
const ARMS: Array[StringName] = [&"LeftUpperArm", &"LeftLowerArm", &"LeftIndexDistal", &"RightUpperArm", &"RightLowerArm", &"RightIndexDistal"]
## Nem o salto do "Comemorar" leva o quadril mais rápido que isto (m/s): o teto que não
## depende dos tempos da tabela.
const HIPS_MAX := 3.0
## Até quanto (graus) o cotovelo de quem aponta dobra.
const STRAIGHT := 25.0
## Quanto (m) a respiração do parado mexe a cabeça e as mãos.
const BREATH := 0.035
## A calçada que só os pés veem: onde fica e quanto (m) sobe.
const PLATE := Vector3(60.0, 0.044, 0.0)
const CLIPS: Array[int] = [AvatarGestures.WAVE, AvatarGestures.DANCE_1, AvatarGestures.DANCE_2, AvatarGestures.CHEER, AvatarGestures.SIT]


## Conta os erros e avisos da Godot.
class Errors:
	extends Logger
	var lines: PackedStringArray = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		lines.append(code + " " + rationale)


var failures := 0
## Os BONES de cada corpo, em relação a ele, lidos NO skeleton_updated: fora dele a Godot já
## devolveu a pose de antes dos modificadores.
var _poses: Dictionary[Passo.Walker, Dictionary] = {}
## Sem o tipo Player: este script compila antes dos autoloads que ele usa.
var player: CharacterBody3D
var camera: Camera3D
var wheel: Control
var app: Node
var hub_window: Node


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	app = root.get_node("AppConfig")
	hub_window = root.get_node("HubWindow")
	var backup := FileAccess.get_file_as_string(CONFIG)
	app.set_view("first")
	app.set_camera_motion(true)
	_build_floor()
	await process_frame
	_check("o quadro dura 1/60 s (rodou com --fixed-fps 60?)", is_equal_approx(root.get_process_delta_time(), DELTA))
	var parts := OS.get_cmdline_user_args()
	for part: Array in [["tabela", _check_table], ["corpo", _check_body], ["holograma", _check_still_body], ["junto", _check_together]]:
		if parts.is_empty() or part[0] in parts:
			await (part[1] as Callable).call()
	player = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	camera = player.get_node("Head/Camera3D")
	wheel = player.get_gesture_wheel()
	for part: Array in [["camera", _check_camera], ["portas", _check_doors], ["roda", _check_wheel]]:
		if parts.is_empty() or part[0] in parts:
			await (part[1] as Callable).call()
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


func _check_table() -> void:
	print("== A tabela (o número é contrato de rede) ==")
	var wanted := {0: "", 1: "Acenar", 2: "Apontar", 3: "Dança 1", 4: "Dança 2", 5: "Comemorar", 6: "Sentar no chão"}
	for id: int in wanted:
		_check("%d = %s" % [id, wanted[id] if id > 0 else "nenhum"], AvatarGestures.name_of(id) == wanted[id])
	_check("e mais nenhum", AvatarGestures.TABLE.size() == 6)
	_check("as danças e o sentar se repetem; o resto acaba sozinho", AvatarGestures.TABLE.keys().filter(
			func(id: int) -> bool: return AvatarGestures.TABLE[id]["loop"]) == [3, 4, 6])
	_check("dança 1 é o Body Roll, e dança 2, o Reach Hip", AvatarGestures.clip_of(3) == AvatarClips.DANCE_1
			and AvatarGestures.clip_of(4) == AvatarClips.DANCE_2)


# --- O corpo ------------------------------------------------------------------------------------

func _check_body() -> void:
	print("== Cada gesto no corpo ==")
	for id in CLIPS:
		for on_plate: bool in [false, true]:
			await _check_gesture(id, on_plate)
	await _check_owners()
	await _check_pointing()
	await _check_finger()
	var pair := _pair(Vector3.ZERO)
	await _step(pair, 0.5)
	var body: AvatarBody = pair[0].body
	print("== Do corpo: andar, cair e deitar ==")
	for id: int in AvatarGestures.TABLE:
		body.play_gesture(id)
		await _step(pair, 0.4)
		var on := body.get_gesture() == id
		pair[0].velocity = Vector3(0.0, 0.0, 1.4)
		await _step(pair, 0.3)
		pair[0].velocity = Vector3.ZERO
		_check("andar acaba com %s" % AvatarGestures.name_of(id), on and body.get_gesture() == 0)
		await _step(pair, 0.8)
	body.play_gesture(AvatarGestures.DANCE_1)
	await _step(pair, 0.4)
	pair[0].on_floor = false
	await _step(pair, 0.4)
	_check("sair do chão acaba com a dança", body.get_gesture() == 0)
	body.play_gesture(AvatarGestures.WAVE)
	_check("e no ar não se começa outro", body.get_gesture() == 0)
	pair[0].on_floor = true
	await _step(pair, 1.0)
	body.play_gesture(AvatarGestures.DANCE_1)
	await _step(pair, 0.4)
	body.set_rest(0.3)
	await _step(pair, 0.1)
	_check("deitar acaba com a dança", body.get_gesture() == 0)
	body.play_gesture(AvatarGestures.WAVE)
	_check("e na cama não se começa outro", body.get_gesture() == 0)
	body.set_rest(0.0)
	await _step(pair, 0.1)
	body.play_gesture(AvatarGestures.WAVE)
	await _step(pair, 1.5)
	var time: float = body.get_gestures().time
	body.play_gesture(AvatarGestures.WAVE)
	_check("acenar de novo no meio do aceno não recomeça", body.get_gestures().time == time and time > 1.0)
	for id: int in [7, -1, 99]:
		body.play_gesture(AvatarGestures.DANCE_1)
		body.play_gesture(id)
		_check("o número %d, que não existe, só para o que havia" % id, body.get_gesture() == 0)
	body.play_gesture(AvatarGestures.DANCE_1)
	await _step(pair, 0.5)
	body.settle()
	_check("num lugar novo, o corpo chega parado", body.get_gesture() == 0 and body.get_gestures().weight == 0.0
			and not body.is_in_group(AvatarGestures.DANCING))
	_free(pair)


## APONTAR: o dedo, lido no osso, aponta para onde o corpo olha, com o braço quase reto,
## segue a mira, não passa do limite do ombro, e a mão volta.
func _check_pointing() -> void:
	print("== Apontar ==")
	for goal: Vector2 in [Vector2(0.0, 0.0), Vector2(-50.0, 20.0), Vector2(50.0, -20.0), Vector2(15.0, 40.0)]:
		var pair := _pair(Vector3.ZERO)
		var body: AvatarBody = pair[0].body
		await _step(pair, 0.4)
		body.look_at_point(_far(body, goal))
		body.play_gesture(AvatarGestures.POINT)
		await _step(pair, 1.0)
		var side := "Left" if goal.x > 20.0 else "Right"
		var arm := _arm(pair[0], side)
		_check("mira a %s°: a mão %s aponta para %s, com o cotovelo a %.0f°" % [goal, side, arm[0], arm[1]],
				(arm[0] as Vector2).distance_to(goal) < 4.0 and arm[1] < STRAIGHT and body.get_gesture() == AvatarGestures.POINT)
		if goal != Vector2.ZERO:
			_free(pair)
			continue
		# A mira anda com o braço estendido.
		var worst := 0.0
		for i in 60:
			var now := Vector2(-40.0 * (i + 1) / 60.0, 0.0)
			body.look_at_point(_far(body, now))
			await _step(pair, DELTA)
			worst = maxf(worst, (_arm(pair[0], side)[0] as Vector2).distance_to(now))
		_check("  a mira anda 40° em 1 s, e o dedo vai junto (até %.1f° atrás)" % worst, worst < 8.0)
		_check("  quem pergunta pela mão da porta ouve que não", not body.is_reaching())
		body.release_hand()
		await _step(pair, 0.2)
		_check("  e soltar a mão da porta não larga este braço", _arm(pair[0], side)[1] < STRAIGHT)
		await _step(pair, 0.8)
		_check("  aos 3 s ele acabou", body.get_gesture() == 0)
		body.look_ahead()
		await _step(pair, 1.0)
		_check("  e a mão voltou (a %.2f cm do gêmeo)" % (_apart(pair) * 100.0), _apart(pair) < BREATH and not body.get_hand().is_working())
		# Direto para uma dança: o braço é da dança.
		body.play_gesture(AvatarGestures.POINT)
		await _step(pair, 1.0)
		body.play_gesture(AvatarGestures.DANCE_1)
		await _step(pair, 0.6)
		_check("  do apontar para a dança, o braço larga", not body.get_hand().is_working())
		_free(pair)


## O DEDO DE QUEM APONTA (25.5): só o indicador fica reto, também em quem não tem a última
## junta dele (o Tigre e o Dinossauro davam erro), e apertando um botão.
func _check_finger() -> void:
	print("== O dedo de quem aponta ==")
	var errors := Errors.new()
	OS.add_logger(errors)
	for id: String in ["astronacho", "cooltiger", "cutesaurus", "astronauta", "human"]:
		var body := AvatarBody.new()
		body.spec = AvatarSpec.new()
		body.spec.body = id
		root.add_child(body)
		while body._shown.key != id:
			await process_frame
		var skeleton := body.get_skeleton()
		var seen: Dictionary[String, float] = {}
		skeleton.skeleton_updated.connect(func() -> void:
			for bone in skeleton.get_bone_count():
				if AvatarHand.is_finger(skeleton.get_bone_name(bone)):
					seen[skeleton.get_bone_name(bone)] = rad_to_deg(skeleton.get_bone_pose_rotation(bone).angle_to(
							skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())))
		body.move(Vector3.ZERO, true)
		body.play_gesture(AvatarGestures.POINT)
		await create_timer(1.0).timeout
		var index := _most(seen, "RightIndex")
		var middle := _most(seen, "RightMiddle")
		_check("%s: o indicador reto (%.1f°), os outros fechados (%.0f°), e a outra mão relaxada" % [id, index, middle],
				index < 0.5 and (middle > 50.0 or skeleton.find_bone("RightMiddleProximal") < 0) and _most(seen, "LeftIndex") > 10.0)
		body.stop_gesture()
		await create_timer(0.8).timeout
		_check("  e volta a relaxar", _most(seen, "RightIndex") > 10.0 and _most(seen, "RightMiddle") < 40.0)
		var button := Node3D.new()
		button.transform = Transform3D(Basis.looking_at(Vector3.BACK), Vector3(0.2, 1.0, 0.35))
		AvatarHand.press_with_finger(button)
		root.add_child(button)
		body.reach(button)
		await create_timer(0.6).timeout
		_check("  no botão, o indicador reto (%.1f°) e no lugar (%.1f cm)" % [_most(seen, "LeftIndex"), body.get_hand().get_gap() * 100.0],
				_most(seen, "LeftIndex") < 0.5 and body.is_touching())
		button.queue_free()
		body.release_hand()
		body.play_gesture(AvatarGestures.SIT)
		await create_timer(1.0).timeout
		var flat := maxf(_most(seen, "LeftIndex"), _most(seen, "RightMiddle"))
		body.play_gesture(AvatarGestures.DANCE_1)
		await create_timer(1.0).timeout
		_check("  sentado, a palma no chão (%.1f°); da dança em diante, relaxada" % flat, flat < 0.5 and _most(seen, "LeftIndex") > 10.0)
		body.queue_free()
		await process_frame
	OS.remove_logger(errors)
	_check("osso que falta não dá erro nem aviso %s" % str(errors.lines.slice(0, 2)), errors.lines.is_empty())


## A junta mais dobrada (graus) dos ossos que começam assim.
func _most(bends: Dictionary[String, float], start: String) -> float:
	var most := 0.0
	for bone in bends:
		if bone.begins_with(start):
			most = maxf(most, bends[bone])
	return most


## Um ponto a 20 m, a tantos graus para o lado (+ = a esquerda do corpo) e para cima.
func _far(body: AvatarBody, goal: Vector2) -> Vector3:
	return body.to_global(Vector3(0.0, 1.4, 0.0) + Vector3.BACK.rotated(Vector3.RIGHT, -deg_to_rad(goal.y)).rotated(
			Vector3.UP, deg_to_rad(goal.x)) * 20.0)


## Para onde o braço aponta (graus; do ombro à ponta do indicador) e o quanto o cotovelo dobra (graus).
func _arm(walker: Passo.Walker, side: String) -> Array:
	var pose: Dictionary = _poses[walker]
	var shoulder: Vector3 = pose[StringName(side + "UpperArm")].origin
	var elbow: Vector3 = pose[StringName(side + "LowerArm")].origin
	var hand: Vector3 = pose[StringName(side + "Hand")].origin
	var tip: Vector3 = pose[StringName(side + "IndexDistal")].origin
	var way := (tip - shoulder).normalized()
	return [Vector2(rad_to_deg(atan2(way.x, way.z)), rad_to_deg(asin(way.y))).snappedf(0.1),
			rad_to_deg((elbow - shoulder).angle_to(hand - elbow))]


## De quem são a cabeça e os pés: na dança, do clipe, como num corpo sem olhar nem trava (o
## que nunca anda); nos outros gestos a cabeça ainda olha para o ponto.
func _check_owners() -> void:
	print("== De quem são a cabeça e os pés ==")
	for id: int in [AvatarGestures.DANCE_1, AvatarGestures.DANCE_2, AvatarGestures.WAVE, AvatarGestures.SIT]:
		var pair := _pair(Vector3.ZERO)
		var plain := AvatarBody.new()
		root.add_child(plain)
		plain.global_position = Vector3(-20.0, 0.0, 0.0)
		plain.play_idle()
		await _step(pair, 0.5)
		pair[0].body.look_at_point(pair[0].body.global_position + Vector3(6.0, 1.5, 3.0))
		for body: AvatarBody in [pair[0].body, pair[1].body, plain]:
			body.play_gesture(id)
		await _step(pair, 1.0)
		var head := 0.0
		var feet := 0.0
		for i in 120:
			await _step(pair, DELTA)
			head = maxf(head, rad_to_deg(_poses[pair[0]][&"Head"].basis.get_rotation_quaternion().angle_to(
					_poses[pair[1]][&"Head"].basis.get_rotation_quaternion())))
			for bone: StringName in [&"LeftFoot", &"RightFoot"]:
				# (o corpo sem modificadores: aqui a pose é a do clipe)
				var skeleton := plain.get_skeleton()
				var wanted := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin - plain.global_position
				feet = maxf(feet, (_poses[pair[1]][bone].origin as Vector3).distance_to(wanted))
		var name := AvatarGestures.name_of(id)
		if AvatarGestures.is_dance(id):
			_check("%s: com um ponto ao lado, a cabeça segue o clipe (%.1f°)" % [name, head], head < 1.0)
		else:
			_check("%s: a cabeça ainda vira para o ponto (%.0f°)" % [name, head], head > 30.0)
		if AvatarGestures.TABLE[id]["feet"]:
			_check("  os pés vão onde o clipe manda (até %.1f cm)" % (feet * 100.0), feet < 0.03)
		plain.queue_free()
		_free(pair)


## Toca um gesto, confere que ele se vê, que dura o que deve, a sola e o quadril, e que a
## pose volta a ser a do gêmeo.
func _check_gesture(id: int, on_plate: bool) -> void:
	var pair := _pair(PLATE * Vector3(1.0, 0.0, 1.0) if on_plate else Vector3.ZERO)
	var walker: Passo.Walker = pair[0]
	var body := walker.body
	var floor_y := PLATE.y if on_plate else 0.0
	await _step(pair, 1.0)
	var still := _apart(pair)
	var length := AvatarGestures.length_of(id)
	body.play_gesture(id)
	# Uma volta inteira do clipe: o mais longe do gêmeo, a sola e o quadril.
	var seen := 0.0
	var sole := INF
	var fastest := 0.0
	var fastest_at := 0.0
	var asked := _asked_speed(id)
	var before := walker.hips.origin
	var loop: bool = AvatarGestures.TABLE[id]["loop"]
	var ended := -1.0
	for i in ceili((length * (2.2 if loop else 1.0) + 1.0) / DELTA):
		await _step(pair, DELTA)
		seen = maxf(seen, _apart(pair))
		if on_plate and i < 30 and AvatarGestures.TABLE[id]["feet"]:
			before = walker.hips.origin
			continue  # ele ainda sobe os 4,4 cm
		for point in walker.points:
			sole = minf(sole, point.y - floor_y)
		if walker.hips.origin.distance_to(before) / DELTA > fastest:
			fastest = walker.hips.origin.distance_to(before) / DELTA
			fastest_at = i * DELTA
		before = walker.hips.origin
		if ended < 0.0 and body.get_gesture() == 0:
			ended = i * DELTA
	var where := " (na calçada)" if on_plate else ""
	_check("%s%s: a pose sai do parado (%.0f cm; antes, %.1f)" % [AvatarGestures.name_of(id), where, seen * 100.0, still * 100.0],
			still < 0.01 and seen > 0.2)
	if loop:
		_check("  segue depois de duas voltas de %.1f s" % length, body.get_gesture() == id)
		body.play_gesture(id)
		_check("  pedir de novo não recomeça", body.get_gestures().weight == 1.0)
		body.stop_gesture()
	else:
		_check("  acaba sozinho, aos %.1f s de %.1f" % [ended, length], ended > 0.0 and ended <= length)
	for i in 60:
		await _step(pair, DELTA)
		for point in walker.points:
			sole = minf(sole, point.y - floor_y)
		if walker.hips.origin.distance_to(before) / DELTA > fastest:
			fastest = walker.hips.origin.distance_to(before) / DELTA
			fastest_at = -i * DELTA  # ao sair
		before = walker.hips.origin
	# O clipe parado espera o gesto acabar: na volta, os dois respiram em pontos diferentes,
	# e a cabeça e as mãos do parado andam 3 cm sozinhas. Os pés e o quadril, não.
	var planted := _apart(pair, [&"Hips", &"LeftFoot", &"RightFoot"])
	_check("  volta ao parado (os pés e o quadril a %.2f cm do gêmeo, o resto a %.2f)" % [planted * 100.0, _apart(pair) * 100.0],
			planted < 0.01 and _apart(pair) < BREATH)
	_check("  a sola não entra no chão (%.1f cm)" % (sole * 100.0), sole > -0.015)
	_check("  o quadril anda até %.2f m/s, aos %.2f s (o clipe pede %.2f)" % [fastest, fastest_at, asked], fastest < asked + 0.4)
	_free(pair)


## O mais rápido (m/s) que o quadril pode andar: o que o clipe anda sozinho, ou o que se
## leva para ir da pose parada até ele no tempo da mistura (a curva suave pede 1,5 vez).
func _asked_speed(id: int) -> float:
	var clip := AvatarClips.library().get_animation(AvatarGestures.clip_of(id))
	var idle := AvatarClips.library().get_animation(AvatarClips.IDLE)
	var fastest := 0.0
	for i in clip.get_track_count():
		if clip.track_get_type(i) != Animation.TYPE_POSITION_3D or not String(clip.track_get_path(i)).ends_with("Hips"):
			continue
		var before := clip.position_track_interpolate(i, 0.0)
		for step in floori(clip.length / DELTA):
			var now := clip.position_track_interpolate(i, step * DELTA)
			fastest = maxf(fastest, now.distance_to(before) / DELTA)
			before = now
		for j in idle.get_track_count():
			if idle.track_get_path(j) == clip.track_get_path(i) and idle.track_get_type(j) == Animation.TYPE_POSITION_3D:
				var gap := idle.position_track_interpolate(j, 0.0).distance_to(clip.position_track_interpolate(i, 0.0))
				var blend: Vector2 = AvatarGestures.TABLE[id]["blend"]
				fastest = maxf(fastest, 1.5 * gap / minf(blend.x, blend.y))
	return minf(fastest, HIPS_MAX)


func _check_still_body() -> void:
	print("== O corpo que nunca anda ==")
	var body := AvatarBody.new()
	root.add_child(body)
	body.play_idle()
	await _seconds(0.5)
	_check("parado, não paga nada", not body.is_processing())
	var skeleton := body.get_skeleton()
	var hand := [Vector3.ZERO]
	skeleton.skeleton_updated.connect(func() -> void: hand[0] = _hand(skeleton))
	for id: int in AvatarGestures.TABLE:
		await _seconds(0.1)
		var before: Vector3 = hand[0]
		body.play_gesture(id)
		var far := 0.0
		for i in ceili((AvatarGestures.length_of(id) + 1.0) / DELTA):
			await process_frame
			far = maxf(far, before.distance_to(hand[0]))
		var kept := body.get_gesture() == id
		body.stop_gesture()
		await _seconds(1.0)
		_check("%s: a mão anda %.0f cm, e ele volta à pose dele" % [AvatarGestures.name_of(id), far * 100.0],
				far > 0.15 and kept == AvatarGestures.TABLE[id]["loop"] and body.get_gesture() == 0
				and body.get_animation_player().current_animation == AvatarBody.IDLE_ANIMATION and not body.is_processing())
	body.queue_free()
	await process_frame


func _check_together() -> void:
	print("== Dançar junto ==")
	for case: Array in [[3.5, 3, 3, true], [4.5, 3, 3, false], [2.0, 3, 4, false], [2.0, 4, 4, true]]:
		var first := _pair(Vector3.ZERO)
		var second := _pair(Vector3(float(case[0]), 0.0, 0.0))
		first[0].body.play_gesture(case[1])
		await _step(first + second, 1.3)
		second[0].body.play_gesture(case[2])
		await _step(first + second, 1.0)
		var phases := Vector2(first[0].body.get_gesture_phase(), second[0].body.get_gesture_phase())
		# A mesma fase no osso: a mão de um está onde está a do outro.
		var hands := (_poses[first[0]][&"LeftHand"].origin as Vector3).distance_to(_poses[second[0]][&"LeftHand"].origin)
		var same := absf(phases.x - phases.y) < 0.001 and hands < 0.02
		_check("a %.1f m, %s e %s: fases %.2f e %.2f, as mãos a %.0f cm" % [case[0], AvatarGestures.name_of(case[1]),
				AvatarGestures.name_of(case[2]), phases.x, phases.y, hands * 100.0], same == case[3])
		if not case[3]:
			var time: float = second[0].body.get_gestures().time
			_check("  e a segunda começou do início (está em %.2f s)" % time, absf(time - 1.0) < 0.05)
		_free(first + second)
		await process_frame


# --- O jogador ------------------------------------------------------------------------------------

func _check_camera() -> void:
	print("== A câmera da 1ª pessoa durante o gesto ==")
	for id in CLIPS:  # (apontando, ela só respira, como sempre)
		await _place()
		await _seconds(1.0)
		player.play_gesture(id)
		await _seconds(1.0)  # o balanço do parado se desfaz
		var from := camera.global_transform
		var moved := 0.0
		var turned := 0.0
		for i in ceili(AvatarGestures.length_of(id) / DELTA):
			await process_frame
			if player.get_gesture() == 0:
				break
			moved = maxf(moved, camera.global_position.distance_to(from.origin))
			turned = maxf(turned, camera.global_basis.get_rotation_quaternion().angle_to(from.basis.get_rotation_quaternion()))
		_check("%s: a câmera anda %.2f cm e vira %.2f°" % [AvatarGestures.name_of(id), moved * 100.0, rad_to_deg(turned)],
				moved < 0.01 and turned < 0.001)
		_check("  a visão continua a primeira, e os dois corpos fazem o mesmo", app.get_view() == "first"
				and _both(player.get_gesture()))
	# Sentado, olhando reto para baixo: o pescoço aberto do corpo sem cabeça fica fora da tela.
	await _place()
	player.get_node("Head").rotation.x = deg_to_rad(-89.0)
	player.play_gesture(AvatarGestures.SIT)
	await _seconds(1.5)
	var skeleton: Skeleton3D = player.get_avatar().get_first_person_body().get_skeleton()
	var neck := camera.global_transform.affine_inverse() * (skeleton.global_transform
			* skeleton.get_bone_global_pose(skeleton.find_bone(AvatarClips.NECK)).origin)
	var spot := -neck.y / -neck.z / tan(deg_to_rad(camera.fov / 2.0))
	_check("sentado, olhando para baixo, o pescoço fica fora da tela (a %.2f; a borda é 1)" % spot, spot > 1.1)
	player.get_node("Head").rotation.x = 0.0
	# O começo e o fim: o balanço vai e volta sem salto.
	await _place()
	await _seconds(1.0)
	var before := camera.global_position
	var fastest := 0.0
	for i in 240:
		if i == 5:
			player.play_gesture(AvatarGestures.DANCE_1)
		if i == 120:
			player.get_avatar().stop_gesture()
		await process_frame
		fastest = maxf(fastest, camera.global_position.distance_to(before) / DELTA)
		before = camera.global_position
	_check("ao começar e ao parar, sem salto (%.2f m/s)" % fastest, fastest < 0.2)


## Uma porta de entrada: o nome, o que faz o jogador passar por ela, e o que desfaz.
func _doors() -> Array[Array]:
	var screen := Cabeca.FakeScreen.new()
	root.add_child(screen)
	screen.global_position = Vector3(0.0, 1.5, -1.0)
	var bed := Cabeca.FakeBed.new()
	root.add_child(bed)
	bed.global_position = Vector3(2.0, 0.7, 2.0)
	var launcher := root.get_node("GameLauncher")
	var apps := root.get_node("AppLauncher")
	return [
		["o foco numa tela", func() -> void: player.focus_on(screen), func() -> void: player.leave_focus(true)],
		["a viagem", func() -> void: player.travel_to(Transform3D(Basis.IDENTITY, Vector3(5.0, 0.02, 5.0)), "", 0.6, 0.6),
				func() -> void:
					while player.is_traveling():
						await process_frame],
		["a cama", func() -> void: player.start_rest(bed), func() -> void: player.end_rest(Vector3(1.0, 0.02, 2.0))],
		["a abertura", func() -> void: player.start_intro(), func() -> void: player.finish_intro()],
		["um jogo abrindo", func() -> void: launcher.state = 1, func() -> void: launcher.state = 0],
		["um app abrindo", func() -> void: apps.state = 1, func() -> void: apps.state = 0],
		["o hub dormindo", func() -> void: hub_window.sleep(false), func() -> void: hub_window.wake()],
	]


func _check_doors() -> void:
	print("== O que acaba com o gesto do jogador ==")
	for action: String in ["move_forward", "jump"]:
		await _dance()
		var on := _both(AvatarGestures.DANCE_1)
		Input.action_press(action)
		await _seconds(0.3)
		Input.action_release(action)
		_check("a tecla %s" % action, on and _both(0))
		await _seconds(0.8)
	for door in _doors():
		await _dance()
		var on := _both(AvatarGestures.DANCE_1)
		(door[1] as Callable).call()
		await _frames(3)
		_check("%s: quem pergunta ouve que não há gesto" % door[0], on and player.get_gesture() == 0)
		player.play_gesture(AvatarGestures.WAVE)
		_check("  e ali não se começa outro", player.get_gesture() == 0)
		await (door[2] as Callable).call()
		await _frames(3)
		_check("  de volta, os dois corpos estão parados", _both(0))
		await _seconds(0.8)
	# A mão da porta e do elevador (24.10) não vai no meio de um gesto.
	await _place()
	await _seconds(0.3)
	var knob := Node3D.new()
	root.add_child(knob)
	knob.position = Vector3(0.0, 1.1, -0.5)
	var free: bool = player.could_reach_for(knob)
	for id: int in [AvatarGestures.DANCE_1, AvatarGestures.POINT]:
		player.play_gesture(id)
		await _seconds(0.5)
		_check("%s: a mão não está livre para a porta" % AvatarGestures.name_of(id), free and not player.reach_for(knob) and _both(id))
	knob.queue_free()
	await _dance()
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(3.0, 0.02, 3.0)))
	_check("chegar a outro lugar", _both(0))


# --- A roda ------------------------------------------------------------------------------------------

func _check_wheel() -> void:
	print("== A roda ==")
	_check("a ação tem a tecla G e a seta para baixo do controle", InputMap.action_get_events("gesture").any(
			func(e: InputEvent) -> bool: return e is InputEventKey and e.physical_keycode == KEY_G)
			and InputMap.action_get_events("gesture").any(
			func(e: InputEvent) -> bool: return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_DPAD_DOWN))
	await _place()
	await _seconds(0.5)
	await _key(true)
	await _frames(3)
	var early: bool = wheel.is_open()
	await _key(false)
	await _seconds(0.4)
	_check("um toque curto não abre nem faz nada", not early and not wheel.is_open() and player.get_gesture() == 0)
	await _open_wheel()
	_check("segurar abre, com o aviso da tecla da visão", wheel.is_open() and wheel.is_visible_in_tree() and wheel._view_tip.visible)
	# Cada nome cabe no anel, com o meio na fatia dele, e o miolo não sai do círculo.
	var middle: Vector2 = wheel.get_global_transform().origin
	var off := 0.0
	var far := 0.0
	var near := INF
	for i in wheel._names.size():
		var rect: Rect2 = wheel._names[i].get_global_rect()
		off = maxf(off, absf(rect.get_center().x - middle.x - wheel._middle(i).x * wheel.LABEL_RADIUS))
		for corner: Vector2 in [rect.position, rect.end, Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y)]:
			far = maxf(far, corner.distance_to(middle))
		near = minf(near, middle.distance_to(middle.clamp(rect.position, rect.end)))
	_check("os nomes estão no meio das fatias (até %.1f px) e dentro do anel (de %.0f a %.0f px)" % [off, near, far],
			off < 1.0 and far < wheel.OUTER_RADIUS and near > wheel.CENTER_RADIUS)
	_check("o texto do miolo está no centro", absf(wheel._title.get_global_rect().get_center().x - middle.x) < 1.0)
	await _key(false)
	await _frames(3)
	_check("soltar no meio não faz nada", not wheel.is_open() and player.get_gesture() == 0)
	# Cada fatia, pelo mouse: a primeira em cima, e as outras no sentido do relógio.
	for i in 6:
		var id := i + 1
		await _open_wheel()
		var from := camera.global_basis
		for step in 5:
			_mouse(Vector2.UP.rotated(TAU / 6.0 * i) * 16.0)
			await process_frame
		var chosen: int = wheel.get_chosen()
		var turned := camera.global_basis.get_rotation_quaternion().angle_to(from.get_rotation_quaternion())
		await _key(false)
		await _frames(3)
		_check("o mouse escolhe %s, e soltar faz" % AvatarGestures.name_of(id), chosen == id and turned < 0.001 and _both(id))
		player.get_avatar().stop_gesture()
		await _seconds(0.6)
	await _open_wheel()
	_mouse(Vector2(0.0, -20.0))
	await process_frame
	_check("um tremor do mouse não escolhe", wheel.get_chosen() == 0)
	await _key(false)
	# O analógico direito: escolhe com a roda aberta, e vira a câmera com ela fechada.
	await _seconds(0.3)
	var from := player.rotation.y
	Input.action_press("look_right")
	await _seconds(0.3)
	_check("sem a roda, o analógico vira a câmera", absf(player.rotation.y - from) > 0.05)
	Input.action_release("look_right")
	await _open_wheel()
	from = player.rotation.y
	var pitch: float = player.get_node("Head").rotation.x
	Input.action_press("look_down")
	await _seconds(0.3)
	_check("com ela, ele escolhe (%s) e a câmera não vira" % AvatarGestures.name_of(wheel.get_chosen()),
			wheel.get_chosen() == AvatarGestures.DANCE_2 and player.rotation.y == from and player.get_node("Head").rotation.x == pitch)
	Input.action_release("look_down")
	await _frames(3)
	_check("de volta ao meio, nada fica escolhido", wheel.get_chosen() == 0)
	await _key(false)
	app.set_view("third")
	await _seconds(0.6)
	await _open_wheel()
	_check("na 3ª pessoa, sem o aviso da visão", wheel.is_open() and not wheel._view_tip.visible)
	await _key(false)
	app.set_view("first")
	await _seconds(0.6)
	await _check_wheel_doors()


func _check_wheel_doors() -> void:
	print("== Quando a roda não abre, e quando ela fecha ==")
	var doors := _doors()
	for panel: Array in [["o menu", "_pause_menu"], ["a busca", "_game_search"], ["o mapa", "_world_map"]]:
		doors.append([panel[0], func() -> void: player.get(panel[1]).open(), func() -> void: player.get(panel[1]).close()])
	for door in doors:
		await _place()
		await _seconds(0.4)
		(door[1] as Callable).call()
		await _frames(2)
		await _key(true)
		await _frames(20)
		var opened: bool = wheel.is_open()
		await _key(false)
		await (door[2] as Callable).call()
		await _frames(5)
		_check("com %s, não abre" % door[0], not opened and player.get_gesture() == 0)
		await _place()
		await _seconds(0.4)
		await _open_wheel()
		_mouse(Vector2(0.0, -80.0))
		await process_frame
		opened = wheel.is_open() and wheel.get_chosen() == AvatarGestures.WAVE
		(door[1] as Callable).call()
		await _frames(3)
		var closed: bool = not wheel.is_open() or door[0] == "o hub dormindo"  # a cortina cobre tudo
		await (door[2] as Callable).call()
		await _frames(5)
		closed = closed and not wheel.is_open()
		await _key(false)
		await _frames(3)
		_check("  e aberta, fecha sem fazer nada", opened and closed and player.get_gesture() == 0)


# --- Ajudas --------------------------------------------------------------------------------------------

## O corpo que gesticula e o gêmeo dele, 10 m para trás.
func _pair(from: Vector3) -> Array[Passo.Walker]:
	var pair: Array[Passo.Walker] = [Passo.Walker.new(root, "gesto", from), Passo.Walker.new(root, "gêmeo", from + Vector3(0.0, 0.0, -10.0))]
	for walker in pair:
		var pose: Dictionary[StringName, Transform3D] = {}
		_poses[walker] = pose
		walker.skeleton.skeleton_updated.connect(func() -> void:
			for bone: StringName in BONES + ARMS:
				pose[bone] = walker.bone(bone).translated(-walker.body.global_position))
	return pair


func _free(walkers: Array[Passo.Walker]) -> void:
	for walker in walkers:
		_poses.erase(walker)
		walker.body.queue_free()


func _step(walkers: Array[Passo.Walker], seconds: float) -> void:
	for i in maxi(roundi(seconds / DELTA), 1):
		for walker in walkers:
			walker.step(DELTA)
		await process_frame


## O osso mais longe (m) do lugar dele no gêmeo.
func _apart(pair: Array[Passo.Walker], bones: Array[StringName] = BONES) -> float:
	var far := 0.0
	for bone in bones:
		far = maxf(far, _poses[pair[0]][bone].origin.distance_to(_poses[pair[1]][bone].origin))
	return far


func _hand(skeleton: Skeleton3D) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"RightHand")).origin


## Os dois corpos do jogador estão neste gesto?
func _both(id: int) -> bool:
	return player.get_avatar().get_full_body().get_gesture() == id and player.get_avatar().get_first_person_body().get_gesture() == id


func _dance() -> void:
	await _place()
	await _seconds(0.3)
	player.play_gesture(AvatarGestures.DANCE_1)
	await _seconds(0.5)


func _open_wheel() -> void:
	await _key(true)
	await _seconds(0.3)


func _key(down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_G
	event.pressed = down
	Input.parse_input_event(event)
	await process_frame
	await process_frame


func _mouse(motion: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = motion
	event.screen_relative = motion
	Input.parse_input_event(event)


func _place() -> void:
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, 0.0)))
	for i in 5:
		await physics_frame


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _seconds(seconds: float) -> void:
	await _frames(ceili(seconds / DELTA))


func _build_floor() -> void:
	var ground := StaticBody3D.new()
	root.add_child(ground)
	_box(ground, Vector3(0.0, -0.5, 0.0), Vector3(400.0, 1.0, 400.0))
	var plate := AvatarFeet.make_surface()
	root.add_child(plate)
	_box(plate, Vector3(PLATE.x, PLATE.y / 2.0, 0.0), Vector3(6.0, PLATE.y, 30.0))


func _box(body: StaticBody3D, middle: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	shape.position = middle
	body.add_child(shape)


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
