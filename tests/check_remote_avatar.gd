extends SceneTree
## Teste do avatar remoto (Fase 21.4): cores pelo dicionário, dado inválido,
## suavização entre poses, o passo pela velocidade e pelo caminho, e fade sem pose.
## O gesto (Fase 24.12): cada número toca, uma vez só, com a rede boa e com a ruim; o
## desconhecido vale 0; quem some para de dançar; quem chega depois já vê a dança.
## A voz (Fase 25.6): a boca segue a força do alto-falante preso, e fecha quando ele sai.
## A troca de avatar (Fase 25.9.1): quem está deitado, sentado ou dançando continua na pose, sem
## sumir nenhum quadro; a plaquinha não salta, e a voz é a mesma.
## Usa o step() do RemoteAvatar (relógio próprio), então não depende do tempo real.

## Um alto-falante que só diz a força que o teste mandar.
class FakeSpeaker:
	extends Node3D
	var level: float = 0.0

	func get_level() -> float:
		return level


## Olha a cena no fim de cada quadro, depois de todos os outros nós (a pose já está pronta).
class LastLook:
	extends Node
	var each: Callable

	func _init() -> void:
		process_priority = 1000

	func _process(_delta: float) -> void:
		if each.is_valid():
			each.call()


var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	await _check_colors()
	await _check_invalid()
	await _check_motion()
	await _check_direction()
	await _check_landing()
	await _check_fade()
	await _check_gestures()
	await _check_bad_network()
	await _check_gesture_state()
	await _check_dance_together()
	await _check_voice_mouth()
	await _check_plate()
	await _check_swap()

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


func _make(avatar: Dictionary = {}) -> RemoteAvatar:
	var r := RemoteAvatar.new()
	r.setup(avatar)
	root.add_child(r)
	await process_frame
	return r


func _check_colors() -> void:
	print("== Cores ==")
	var spec := AvatarSpec.new()
	spec.set_color("shirt", Color("c0392b"))
	spec.set_color("hair", Color("d4a017"))
	var r := await _make(spec.to_dict())
	var pal := r.get_body().get_palette()
	_check("camiseta com a cor do dicionário", pal.get_shader_parameter("shirt_color") == Color("c0392b"))
	_check("cabelo com a cor do dicionário", pal.get_shader_parameter("hair_color") == Color("d4a017"))
	# setup depois de entrar na árvore também pinta.
	spec.set_color("pants", Color("27ae60"))
	r.setup(spec.to_dict())
	_check("setup depois do add_child repinta", pal.get_shader_parameter("pants_color") == Color("27ae60"))
	r.queue_free()


func _check_invalid() -> void:
	print("== Dado inválido ==")
	var defaults := AvatarSpec.new()
	var r := await _make({"body": "dragao", "colors": {"skin": "azul", "shirt": 42}})
	var pal := r.get_body().get_palette()
	_check("cor inválida vira a padrão", pal.get_shader_parameter("skin_color") == defaults.skin_color)
	_check("tipo errado vira a padrão", pal.get_shader_parameter("shirt_color") == defaults.shirt_color)
	r.setup({"colors": "texto"})
	r.setup({"colors": null, "body": 7})
	_check("tipos errados não derrubam", true)
	# Pose ruim é ignorada: sem amostra, nada aparece.
	r.push_pose({})
	r.push_pose({"p": "x", "y": 0.0, "v": 0.0, "f": true, "g": 0})
	r.push_pose({"p": Vector3.ONE, "y": 0.0, "v": 0.0, "g": 0})
	r.push_pose({"p": Vector3(INF, 0, 0), "y": 0.0, "v": 0.0, "f": true, "g": 0})
	r.push_pose({"p": Vector3.ONE, "y": 0.0, "v": 0.0, "f": 1, "g": 0})
	for bad: Variant in [3.0, "3", true, [3], null]:
		r.push_pose({"p": Vector3.ONE, "y": 0.0, "v": 0.0, "f": true, "g": bad})
	r.push_pose({"p": Vector3.ONE, "y": 0.0, "v": 0.0, "f": true})
	r.step(0.5)
	_check("pose inválida é ignorada (continua escondido)", not r.visible and r.get_alpha() == 0.0)
	r.queue_free()


func _check_motion() -> void:
	print("== Movimento ==")
	var r := await _make()
	r.push_pose({"p": Vector3(0, 0, 0), "y": 0.0, "v": 0.0, "f": true, "g": 0})
	r.step(0.2)
	r.push_pose({"p": Vector3(4, 0, 0), "y": 1.0, "v": 5.0, "f": true, "g": 0})
	# Entre as poses: a mostrada fica INTERP_DELAY (0,1 s) atrás; 0,05 s depois da
	# 2ª, ela está 3/4 do caminho entre as duas.
	r.step(0.05)
	var x := r.position.x
	print("   x no meio: ", x)
	_check("no meio, a posição fica entre as duas poses", x > 0.1 and x < 3.9)
	_check("o giro também fica entre", r.rotation.y > 0.0 and r.rotation.y < 1.0)
	r.step(0.5)
	_check("depois chega à última pose", r.position.is_equal_approx(Vector3(4, 0, 0)))
	_check("e no giro dela", is_equal_approx(r.rotation.y, 1.0))
	r.get_body().set_process(false)
	r.get_body().advance(0.1)
	_check("com velocidade 5 anda", r.get_body().get_step_phase() >= 0.0)

	r.push_pose({"p": Vector3(4, 0, 0), "y": 1.0, "v": 0.0, "f": true, "g": 0})
	r.step(0.5)
	r.get_body().advance(0.1)
	_check("com velocidade 0 fica parado", r.get_body().get_step_phase() < 0.0)
	_check("visível com pose recente", r.visible and r.get_alpha() > 0.99)
	r.queue_free()


## Fase 24.6: a pose não diz para onde a pessoa anda; o caminho entre as posições diz.
func _check_direction() -> void:
	print("== De lado, de ré e o salto de lugar ==")
	for yaw: float in [0.0, 2.0]:
		var ahead := Vector3.BACK.rotated(Vector3.UP, yaw)
		var left := Vector3.RIGHT.rotated(Vector3.UP, yaw)
		var turns: Array[float] = []
		var backs: Array[float] = []
		for way: Vector3 in [ahead, left, -left, -ahead]:
			var r := await _make()
			await _walk(r, Vector3.ZERO, way, yaw, 40)
			turns.append(rad_to_deg(r.get_body().get_hips_turn()))
			backs.append(r.get_body()._motion._back)
			r.queue_free()
		print("   o quadril, olhando para %.0f°: " % rad_to_deg(yaw), turns)
		_check("para a frente e de ré, o quadril fica reto", absf(turns[0]) < 6.0 and absf(turns[3]) < 6.0)
		_check("só de ré ele toca o passo de ré", backs == [0.0, 0.0, 0.0, 1.0])
		_check("de lado, ele vira para o lado certo", turns[1] > 35.0 and turns[1] < 65.0 and turns[2] < -35.0 and turns[2] > -65.0)
	# A pessoa entra no elevador e aparece longe: nem passo gigante, nem inclinação.
	var far := await _make()
	await _walk(far, Vector3.ZERO, Vector3.BACK, 0.0, 20)
	for i in 30:
		far.push_pose({"p": Vector3(0.0, 0.0, 1.5), "y": 0.0, "v": 0.0, "f": true, "g": 0})
		_tick(far)
	var lean := 0.0
	far.get_body().take_step()
	var stepped := false
	for i in 30:
		far.push_pose({"p": Vector3(30.0, 4.0, -20.0), "y": 2.5, "v": 0.0, "f": true, "g": 0})
		_tick(far)
		if far.position.x > 29.9:
			lean = maxf(lean, far.get_body()._motion.lean.length())
			stepped = stepped or far.get_body().take_step()
	_check("a visita que muda de lugar chega reta (%.2f°) e sem andar" % rad_to_deg(lean),
			far.position.x > 29.9 and lean < 0.002 and not stepped and far.get_body().get_step_phase() < 0.0)
	far.queue_free()


## O pouso de um pulo parado afunda o mesmo com a rede boa e com a ruim (poses que
## chegam juntas ou repetidas), medido no osso do quadril.
## Sobram uns 2 cm, da hora em que cada pose chega; sem o limite da queda eram 5,4.
func _check_landing() -> void:
	print("== O pouso com a rede ruim ==")
	var good := await _landing(false)
	var bad := await _landing(true)
	_check("o quadril desce %.1f cm com a rede boa e %.1f com a ruim" % [good * 100.0, bad * 100.0],
			good > 0.03 and absf(bad - good) < 0.035)


## Quanto (m) o quadril desce no pouso, abaixo de onde fica parado.
func _landing(bad: bool) -> float:
	var r := await _make()
	r.get_body().settle()
	r.get_body().set_process(false)
	var skeleton := r.get_body().get_skeleton()
	var hips := [0.0]
	skeleton.skeleton_updated.connect(func() -> void:
		hips[0] = skeleton.get_bone_global_pose(skeleton.find_bone(AvatarClips.HIPS)).origin.y * skeleton.global_basis.get_scale().y)
	var late: Dictionary = {}
	var still := 0.0
	var low := INF
	for i in 180:
		var t := (i - 60) / 60.0  # pula em t = 0, a 4,8 m/s
		var height := maxf(4.8 * t - 4.9 * t * t, 0.0) if t > 0.0 else 0.0
		var pose := {"p": Vector3(0.0, height, 0.0), "y": 0.0, "v": 0.0, "f": height <= 0.0, "g": 0}
		if i % 3 == 0:
			if not bad:
				r.push_pose(pose)
			elif i % 6 == 0:
				late = pose  # atrasa, e chega um quadro antes da seguinte
			else:
				r.push_pose(pose)
		if bad and i % 6 == 2:
			r.push_pose(late)
		_tick(r)
		await process_frame
		if i == 59:
			still = hips[0]
		if t > 1.0:
			low = minf(low, hips[0])
	r.queue_free()
	return still - low


## Anda a 1,5 m/s, com uma pose a cada 0,05 s (como na rede), por "count" quadros a 60.
func _walk(r: RemoteAvatar, from: Vector3, way: Vector3, yaw: float, count: int) -> void:
	r.get_body().settle()
	r.get_body().set_process(false)
	for i in count:
		if i % 3 == 0:
			r.push_pose({"p": from + way * 1.5 * i / 60.0, "y": yaw, "v": 1.5, "f": true, "g": 0})
		_tick(r)
	await process_frame


func _tick(r: RemoteAvatar) -> void:
	r.step(1.0 / 60.0)
	r.get_body().advance(1.0 / 60.0)


func _check_fade() -> void:
	print("== Fade ==")
	var r := await _make()
	r.push_pose({"p": Vector3.ZERO, "y": 0.0, "v": 0.0, "f": true, "g": 0})
	r.step(1.0)
	_check("com pose, aparece", r.visible and r.get_alpha() > 0.99)
	_check("visível, faz sombra", _casts_shadow(r))
	_check("opaco, sem transparência", r.get_body().get_meshes()[0].transparency < 0.01)
	var t := 0.0
	while t < RemoteAvatar.IDLE_TIMEOUT - 1.5:
		r.step(0.25)
		t += 0.25
	_check("antes do tempo, continua visível", r.get_alpha() > 0.99)
	# 21.5: no meio do fade, o corpo fica transparente e a sombra já sumiu.
	var steps := 0
	while r.get_alpha() > 0.4 and steps < 400:
		r.step(0.02)
		steps += 1
	_check("no meio do fade, transparente", r.visible and r.get_body().get_meshes()[0].transparency > 0.5)
	_check("no meio do fade, a sombra já sumiu", not _casts_shadow(r))
	t = 0.0
	while t < RemoteAvatar.IDLE_TIMEOUT:
		r.step(0.25)
		t += 0.25
	r.step(RemoteAvatar.FADE_TIME)
	_check("sem pose por muito tempo, some", not r.visible and r.get_alpha() == 0.0)
	r.push_pose({"p": Vector3.ZERO, "y": 0.0, "v": 0.0, "f": true, "g": 0})
	r.step(RemoteAvatar.FADE_TIME + 0.1)
	_check("com pose de novo, volta", r.visible and r.get_alpha() > 0.99)
	_check("de volta, faz sombra de novo", _casts_shadow(r))
	r.queue_free()


# --- A plaquinha (Fase 25.9) --------------------------------------------------------------

## A plaquinha é um nó qualquer aqui: o avatar só a leva junto. Corre em quadros de verdade:
## o esqueleto só acaba a pose (a da cama, a dos gestos) no fim do quadro.
func _check_plate() -> void:
	print("== A plaquinha ==")
	var r := await _make()
	var plate := Node3D.new()
	r.attach_plate(plate)
	var speaker := Node3D.new()
	r.attach_voice(speaker)
	_check("a voz continua sendo a voz, com a plaquinha presa antes", r.get_voice() == speaker)
	for body: String in ["human", "astronauta", "cutesaurus"]:
		r.setup({"version": 2, "body": body, "colors": {}})
		while r.get_body().is_loading():
			await process_frame
		plate.position.y = 5.0  # de propósito fora do lugar: ela tem de voltar sozinha
		await _live(r, 2.5)
		var over := plate.position.y - r.get_body().height
		_check("%s (%.2f m): a plaquinha fica logo acima dele, no meio (%.2f m)" % [body, r.get_body().height, over],
				absf(over - RemoteAvatar.PLATE_GAP) < 0.08 and Vector2(plate.position.x, plate.position.z).length() < 0.2)
	r.setup({})
	var height := r.get_body().height

	# Andando, ela não sacode: o passo balança a cabeça, e ela só acompanha.
	await _live(r, 1.5, 3.0)
	var plate_span: Array[float] = [INF, -INF]
	var head_span: Array[float] = [INF, -INF]
	await _live(r, 1.5, 3.0, func() -> void:
		var head := r.to_local(r._head.global_position).y
		plate_span.assign([minf(plate_span[0], plate.position.y), maxf(plate_span[1], plate.position.y)])
		head_span.assign([minf(head_span[0], head), maxf(head_span[1], head)]))
	print("   andando, a cabeça varia %.1f cm e a plaquinha %.1f cm" % [(head_span[1] - head_span[0]) * 100.0,
			(plate_span[1] - plate_span[0]) * 100.0])
	_check("andando, a cabeça balança e a plaquinha quase não", head_span[1] - head_span[0] > 0.02
			and plate_span[1] - plate_span[0] < 0.5 * (head_span[1] - head_span[0]))

	# Deitado (a pose da cama): ela desce e vai para cima da cabeça, no -Z do corpo.
	r.get_body().set_rest(2.0, 0.45)
	await _live(r, 2.5)
	_check("deitado, ela desce até a cabeça %s" % plate.position, plate.position.y < height * 0.65
			and plate.position.y > 0.45 and plate.position.z < -0.3)
	r.get_body().set_rest(0.0)
	await _live(r, 2.5)
	_check("em pé de novo, ela volta", absf(plate.position.y - height - RemoteAvatar.PLATE_GAP) < 0.08)
	r.queue_free()


## TROCAR DE AVATAR no meio da pose, quadro a quadro. O corpo novo é maior ou menor, e chega
## do disco alguns quadros depois do pedido.
func _check_swap() -> void:
	print("== A troca de avatar ==")
	for case: Array in [["em pé", 0.0, 0], ["deitado", 2.0, 0], ["sentado no chão", 0.0, 6], ["dançando", 0.0, 3]]:
		var r := await _make({"version": 2, "body": "human", "colors": {}})
		var body := r.get_body()
		body.set_render_layers(5)
		var plate := Node3D.new()
		r.attach_plate(plate)
		var speaker := FakeSpeaker.new()
		r.attach_voice(speaker)
		body.set_rest(case[1], 0.45)
		await _live(r, 2.5, 0.0, Callable(), case[2])
		var seen := {"hidden": 0, "jump": 0.0, "plate": plate.position, "gesture": 0}
		var heads := {}  # personagem -> a altura da cabeça (m) em cada quadro
		var watch := func() -> void:
			var meshes := body.get_meshes()
			if not r.visible or not body._model.visible or meshes.is_empty() or meshes[0].transparency > 0.01 or meshes[0].layers != 5:
				seen["hidden"] += 1
			seen["jump"] = maxf(seen["jump"], plate.position.distance_to(seen["plate"]))
			seen["plate"] = plate.position
			seen["gesture"] += 0 if body.get_gesture() == case[2] and body.get_rest() == case[1] else 1
			var key: String = body._shown.key
			heads.get_or_add(key, []).append(r.to_local(r._head.global_position).y)
		var eye := LastLook.new()
		eye.each = watch
		root.add_child(eye)
		var phase := body.get_gesture_phase()
		for look: String in ["cutesaurus", "astronauta", "human"]:
			r.setup({"version": 2, "body": look, "colors": {}, "finish": 2, "walk": 1, "parts": PackedByteArray()})
			await _live(r, 1.2, 0.0, Callable(), case[2])
		eye.free()
		# Cada personagem se compara com ele mesmo no fim: nenhum quadro em pé no meio da cama.
		var off := 0.0
		for key: String in heads:
			for height: float in heads[key]:
				off = maxf(off, absf(height - float(heads[key].back())))
		print("   %s: a cabeça sai no máximo %.1f cm do lugar dela; a plaquinha anda no máximo %.1f cm num quadro" % [case[0],
				off * 100.0, seen["jump"] * 100.0])
		_check("%s: não some nenhum quadro, nas mesmas camadas" % case[0], seen["hidden"] == 0 and not body.is_loading())
		_check("%s: continua na pose, em todos os quadros" % case[0], seen["gesture"] == 0
				and heads.size() == 3 and off < 0.15)
		_check("%s: a plaquinha não salta" % case[0], seen["jump"] < 0.05)
		_check("%s: a voz e a plaquinha são as mesmas" % case[0], r.get_voice() == speaker and plate.get_parent() == r)
		if case[2] == 3:
			_check("a dança não recomeça (a fase segue: de %.2f para %.2f)" % [phase, body.get_gesture_phase()], body.get_gesture() == 3)
		r.queue_free()

	# Dançando junto: quem troca de corpo não sai do compasso.
	var first := await _visitor()
	var second := await _visitor(Vector3(2.0, 0.0, 0.0))
	var dance := func(_t: float) -> Dictionary: return _still(3)
	_run_net([first], 1.3, dance)
	_run_net([second], 1.0, func(_t: float) -> Dictionary: return _still(3, Vector3(2.0, 0.0, 0.0)))
	_run_net([first], 1.0, dance)
	var apart := absf(wrapf(first.get_body().get_gesture_phase() - second.get_body().get_gesture_phase(), -0.5, 0.5))
	second.setup({"version": 2, "body": "cutesaurus", "colors": {}})
	while second.get_body().is_loading():
		await process_frame
	_run_net([first], 0.5, dance)
	_run_net([second], 0.5, func(_t: float) -> Dictionary: return _still(3, Vector3(2.0, 0.0, 0.0)))
	var after := absf(wrapf(first.get_body().get_gesture_phase() - second.get_body().get_gesture_phase(), -0.5, 0.5))
	_check("dançando junto, a troca não muda o compasso (%.4f antes, %.4f depois)" % [apart, after], absf(after - apart) < 0.001
			and second.get_body().get_gesture() == 3)
	first.free()
	second.free()


## Deixa a visita viver "seconds" segundos, parada no lugar, com uma pose a cada 0,05 s.
func _live(r: RemoteAvatar, seconds: float, speed: float = 0.0, each: Callable = Callable(), gesture: int = 0) -> void:
	var start := Time.get_ticks_msec()
	var last := -100
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		if Time.get_ticks_msec() - last >= 50:
			last = Time.get_ticks_msec()
			r.push_pose({"p": Vector3.ZERO, "y": 0.0, "v": speed, "f": true, "g": gesture})
		await process_frame
		if each.is_valid():
			each.call()


# --- O gesto (Fase 24.12) -----------------------------------------------------------------

## Uma visita que só anda quando o teste manda, já em pé e à vista.
func _visitor(place: Vector3 = Vector3.ZERO) -> RemoteAvatar:
	var r := await _make()
	r.set_process(false)
	r.get_body().set_process(false)
	_run_net([r], 0.6, func(_t: float) -> Dictionary: return _still(0, place))
	return r


func _still(gesture: int, place: Vector3 = Vector3.ZERO) -> Dictionary:
	return {"p": place, "y": 0.0, "v": 0.0, "f": true, "g": gesture}


## Roda "seconds" a 60 quadros, com uma pose a cada 0,05 s (sender diz qual, pelo tempo).
## Na rede ruim, cada pose se perde com a chance "loss" e atrasa até "late" s; a ordem se
## mantém, porque o ENet joga fora a pose velha que chega depois da nova. Devolve quantas
## vezes o gesto começou na primeira visita, e quando o corpo dela mudou de gesto.
func _run_net(visitors: Array, seconds: float, sender: Callable, loss: float = 0.0, late: float = 0.0,
		dice: RandomNumberGenerator = null) -> Dictionary:
	var body: AvatarBody = visitors[0].get_body()
	var on_the_way: Array[Array] = []
	var last_arrival := 0.0
	var log := {"starts": 0, "changes": []}
	var before := body.get_gesture()
	for i in roundi(seconds * 60.0):
		var t := i / 60.0
		if i % 3 == 0:
			var pose: Dictionary = sender.call(t)
			if not pose.is_empty() and (dice == null or dice.randf() >= loss):
				last_arrival = maxf(last_arrival, t + (dice.randf() * late if dice != null else 0.0))
				on_the_way.append([last_arrival, pose])
		while not on_the_way.is_empty() and on_the_way[0][0] <= t:
			var arrived: Array = on_the_way.pop_front()
			visitors[0].push_pose(arrived[1])
		for r: RemoteAvatar in visitors:
			_tick(r)
		var now := body.get_gesture()
		if now != before:
			log["changes"].append([t, now])
			if now != 0:
				log["starts"] += 1
		before = now
	return log


## Quanto tempo (s) o corpo de quem gesticula diz o número.
func _said_for(id: int) -> float:
	return 4.0 if AvatarGestures.TABLE[id]["loop"] else AvatarGestures.length_of(id) - (AvatarGestures.TABLE[id]["blend"] as Vector2).y


func _check_gestures() -> void:
	print("== O gesto pela pose ==")
	for id: int in AvatarGestures.TABLE:
		var r := await _visitor()
		var skeleton := r.get_body().get_skeleton()
		var rest := await _hands(r)
		var seen := 0.0
		var log := {"starts": 0}
		for i in 8:
			var part := _run_net([r], 0.25, func(_t: float) -> Dictionary: return _still(id))
			log["starts"] += part["starts"]
			var now := await _hands(r)
			seen = maxf(seen, maxf(now[0].distance_to(rest[0]), now[1].distance_to(rest[1])))
		_check("%s: toca uma vez, e a mão sai do lugar (%.0f cm)" % [AvatarGestures.name_of(id), seen * 100.0],
				skeleton != null and log["starts"] == 1 and seen > 0.15)
		# A pose repete o número muito depois do fim: o que acaba sozinho não recomeça.
		var after := _run_net([r], AvatarGestures.length_of(id) * 2.0 + 1.0, func(_t: float) -> Dictionary: return _still(id))
		var loop: bool = AvatarGestures.TABLE[id]["loop"]
		_check("  com o número repetido, %s" % ("ele segue" if loop else "acaba e não recomeça"),
				after["starts"] == 0 and r.get_body().get_gesture() == (id if loop else 0))
		_run_net([r], 0.5, func(_t: float) -> Dictionary: return _still(0))
		_check("  o zero para", r.get_body().get_gesture() == 0)
		var again := _run_net([r], 0.5, func(_t: float) -> Dictionary: return _still(id))
		_check("  e o mesmo número, depois do zero, toca de novo", again["starts"] == 1)
		r.free()
	# Apontar: sem ponto de olhar na rede, o dedo vai para a frente do corpo.
	var pointer := await _visitor()
	_run_net([pointer], 1.5, func(_t: float) -> Dictionary: return _still(AvatarGestures.POINT).merged({"y": 1.2}, true))
	var hands := await _hands(pointer, [&"RightUpperArm", &"RightIndexDistal"])
	var way := hands[1] - hands[0]
	_check("apontar vai para a frente do corpo (a %.1f°)" % rad_to_deg(way.angle_to(Vector3.BACK)), way.angle_to(Vector3.BACK) < deg_to_rad(4.0))
	_check("  e o corpo está virado para onde a pose diz", is_equal_approx(pointer.rotation.y, 1.2))
	pointer.free()


## Dois ossos no espaço da visita, lidos depois dos modificadores.
func _hands(r: RemoteAvatar, bones: Array[StringName] = [&"LeftHand", &"RightHand"]) -> Array[Vector3]:
	var skeleton := r.get_body().get_skeleton()
	var spots: Array[Vector3] = [Vector3.INF, Vector3.INF]
	var read := func() -> void:
		for i in 2:
			spots[i] = r.global_transform.affine_inverse() * skeleton.global_transform \
					* skeleton.get_bone_global_pose(skeleton.find_bone(bones[i])).origin
	skeleton.skeleton_updated.connect(read)
	r.get_body().advance(0.0001)
	await process_frame
	await process_frame
	skeleton.skeleton_updated.disconnect(read)
	return spots


## Metade das poses se perde e as outras atrasam até 0,15 s, com 12 sorteios fixos.
func _check_bad_network() -> void:
	print("== O gesto com a rede ruim ==")
	for id: int in [AvatarGestures.WAVE, AvatarGestures.CHEER, AvatarGestures.DANCE_1]:
		var said := _said_for(id)
		var starts: Array[int] = []
		var slowest := Vector2.ZERO
		for lap in 12:
			var dice := RandomNumberGenerator.new()
			dice.seed = 100 * id + lap
			var r := await _visitor()
			var log := _run_net([r], said + 2.0, func(t: float) -> Dictionary: return _still(id if t < said else 0), 0.5, 0.15, dice)
			starts.append(log["starts"])
			var changes: Array = log["changes"]
			if changes.size() == 2:
				slowest = slowest.max(Vector2(changes[0][0], changes[1][0] - said))
			else:
				slowest = Vector2(INF, INF)
			r.free()
		_check("%s: começa uma vez só em cada sorteio %s" % [AvatarGestures.name_of(id), starts], starts.count(1) == starts.size())
		_check("  e não fica preso: começa até %.2f s depois, e acaba até %.2f" % [slowest.x, slowest.y], slowest.x < 1.0 and slowest.y < 1.0)


func _check_gesture_state() -> void:
	print("== O número desconhecido, a freada, o sumiço e quem chega depois ==")
	var r := await _visitor()
	var body := r.get_body()
	for number: int in [7, 15, -3, 99]:
		_run_net([r], 0.4, func(_t: float) -> Dictionary: return _still(AvatarGestures.DANCE_1))
		var danced := body.get_gesture() == AvatarGestures.DANCE_1
		_run_net([r], 0.4, func(_t: float) -> Dictionary: return _still(number))
		_check("o número %d, que o corpo não conhece, vale 0" % number, danced and body.get_gesture() == 0 and r.visible)
	r.free()

	# Freou e já pediu o gesto: aqui o corpo ainda está no passo, e recusa os primeiros.
	for id: int in [AvatarGestures.WAVE, AvatarGestures.DANCE_1]:
		var walker := await _visitor()
		var log := _run_net([walker], 2.5, func(t: float) -> Dictionary:
			return {"p": Vector3(0.0, 0.0, minf(t, 1.0) * 1.5), "y": 0.0, "v": 1.5 if t < 1.0 else 0.0, "f": true, "g": id if t >= 0.95 else 0})
		_check("%s logo ao parar: o corpo espera o passo acabar, e faz %s" % [AvatarGestures.name_of(id), log["changes"]],
				log["starts"] == 1 and walker.get_body().get_gesture() == id)
		var away := _run_net([walker], 0.6, func(t: float) -> Dictionary:
			return {"p": Vector3(0.0, 0.0, 1.5 + t * 1.5), "y": 0.0, "v": 1.5, "f": true, "g": 0})
		_check("  e andar acaba com ele", walker.get_body().get_gesture() == 0 and away["starts"] == 0
				and walker.get_body().get_step_phase() >= 0.0)
		walker.free()

	# Algo cortou o gesto só aqui (uma queda que a rede inventou), e o número continua o mesmo.
	for id: int in [AvatarGestures.DANCE_1, AvatarGestures.WAVE]:
		var cut := await _visitor()
		_run_net([cut], 0.5, func(_t: float) -> Dictionary: return _still(id))
		_run_net([cut], 0.5, func(_t: float) -> Dictionary: return _still(id).merged({"f": false}, true))
		var stopped := cut.get_body().get_gesture() == 0
		_run_net([cut], 0.8, func(_t: float) -> Dictionary: return _still(id))
		var loop: bool = AvatarGestures.TABLE[id]["loop"]
		_check("cortado no meio, %s %s" % [AvatarGestures.name_of(id), "volta, porque é um estado" if loop else "não recomeça"],
				stopped and cut.get_body().get_gesture() == (id if loop else 0))
		cut.free()

	var gone := await _visitor()
	_run_net([gone], 1.0, func(_t: float) -> Dictionary: return _still(AvatarGestures.DANCE_1))
	var nothing := func(_t: float) -> Dictionary: return {}
	_run_net([gone], RemoteAvatar.IDLE_TIMEOUT - 0.5, nothing)
	_check("um buraco curto nas poses não para a dança", gone.get_body().get_gesture() == AvatarGestures.DANCE_1)
	_run_net([gone], 0.7, nothing)
	_check("sem pose, ele para de dançar assim que começa a sumir (opacidade %.2f)" % gone.get_alpha(),
			gone.get_body().get_gesture() == 0 and gone.get_alpha() > 0.0 and gone.get_alpha() < 1.0)
	_run_net([gone], 1.0, nothing)
	_check("  sumiu, e não dita mais o compasso", not gone.visible and not gone.get_body().is_in_group(AvatarGestures.DANCING))
	_run_net([gone], 0.5, func(_t: float) -> Dictionary: return _still(AvatarGestures.DANCE_1))
	_check("  as poses voltam dizendo dança: ele volta dançando", gone.visible and gone.get_body().get_gesture() == AvatarGestures.DANCE_1)
	gone.free()

	var late := await _make()
	late.set_process(false)
	late.get_body().set_process(false)
	_run_net([late], 0.2, func(_t: float) -> Dictionary: return _still(AvatarGestures.DANCE_2))
	_check("quem chega depois já vê a dança", late.get_body().get_gesture() == AvatarGestures.DANCE_2)
	late.free()


## A visita entra no compasso de quem já dança por perto: outra visita ou o meu corpo.
func _check_dance_together() -> void:
	print("== Dançar junto ==")
	for case: Array in [[2.0, true], [4.5, false]]:
		var first := await _visitor()
		var second := await _visitor(Vector3(float(case[0]), 0.0, 0.0))
		_run_net([first, second], 1.3, func(_t: float) -> Dictionary: return _still(AvatarGestures.DANCE_1))
		var place := second.position
		_run_net([second, first], 1.0, func(_t: float) -> Dictionary: return _still(AvatarGestures.DANCE_1, place))
		var phases := Vector2(first.get_body().get_gesture_phase(), second.get_body().get_gesture_phase())
		_check("a %.1f m: fases %.3f e %.3f" % [case[0], phases.x, phases.y], (absf(phases.x - phases.y) < 0.001) == case[1]
				and first.get_body().get_gesture() == second.get_body().get_gesture())
		first.free()
		second.free()


func _check_voice_mouth() -> void:
	print("== A boca com a voz ==")
	var spec := AvatarSpec.new()
	spec.body = "astronacho"
	var r := await _make(spec.to_dict())
	while r.get_body()._shown.key != "astronacho":
		await process_frame
	r.get_body().set_detail(AvatarBody.Detail.FULL)
	var speaker := FakeSpeaker.new()
	r.attach_voice(speaker)
	var mouth := func() -> float:
		var mesh := r.get_body().get_meshes()[0]
		return mesh.get_blend_shape_value(mesh.find_blend_shape_by_name("a"))
	var talk := func(level: float, seconds: float) -> void:
		speaker.level = level
		var start := Time.get_ticks_msec()
		while Time.get_ticks_msec() - start < seconds * 1000.0:
			r.push_pose(_still(0))
			await process_frame
	await talk.call(0.0, 0.3)
	_check("em silêncio, a boca fica fechada", mouth.call() == 0.0)
	await talk.call(1.0, 0.4)
	var loud: float = mouth.call()
	await talk.call(0.3, 0.5)
	var low: float = mouth.call()
	_check("fala alta abre mais (%.2f) que a baixa (%.2f), e a baixa ainda abre" % [loud, low], loud > 0.5 and low > 0.1 and low < 0.3)
	await talk.call(0.0, 0.8)
	_check("calou: fecha", mouth.call() == 0.0)
	await talk.call(1.0, 0.4)
	r.remove_child(speaker)
	speaker.free()
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 800:
		r.push_pose(_still(0))
		await process_frame
	_check("quem saiu (sem alto-falante): a boca fecha", mouth.call() == 0.0)
	r.queue_free()


func _casts_shadow(r: RemoteAvatar) -> bool:
	for mesh in r.get_body().get_meshes():
		if mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			return false
	return true


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
