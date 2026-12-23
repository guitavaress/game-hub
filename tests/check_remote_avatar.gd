extends SceneTree
## Teste do avatar remoto (Fase 21.4): cores pelo dicionário, dado inválido,
## suavização entre poses, o passo pela velocidade e pelo caminho, e fade sem pose.
## Usa o step() do RemoteAvatar (relógio próprio), então não depende do tempo real.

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
	r.push_pose({"p": "x", "y": 0.0, "v": 0.0, "f": true})
	r.push_pose({"p": Vector3.ONE, "y": 0.0, "v": 0.0})
	r.push_pose({"p": Vector3(INF, 0, 0), "y": 0.0, "v": 0.0, "f": true})
	r.push_pose({"p": Vector3.ONE, "y": 0.0, "v": 0.0, "f": 1})
	r.step(0.5)
	_check("pose inválida é ignorada (continua escondido)", not r.visible and r.get_alpha() == 0.0)
	r.queue_free()


func _check_motion() -> void:
	print("== Movimento ==")
	var r := await _make()
	r.push_pose({"p": Vector3(0, 0, 0), "y": 0.0, "v": 0.0, "f": true})
	r.step(0.2)
	r.push_pose({"p": Vector3(4, 0, 0), "y": 1.0, "v": 5.0, "f": true})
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

	r.push_pose({"p": Vector3(4, 0, 0), "y": 1.0, "v": 0.0, "f": true})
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
		for way: Vector3 in [ahead, left, -left, -ahead]:
			var r := await _make()
			await _walk(r, Vector3.ZERO, way, yaw, 40)
			turns.append(rad_to_deg(r.get_body().get_hips_turn()))
			r.queue_free()
		print("   o quadril, olhando para %.0f°: " % rad_to_deg(yaw), turns)
		_check("para a frente e de ré, o quadril fica reto", absf(turns[0]) < 6.0 and absf(turns[3]) < 6.0)
		_check("de lado, ele vira para o lado certo", turns[1] > 35.0 and turns[1] < 65.0 and turns[2] < -35.0 and turns[2] > -65.0)
	# A pessoa entra no elevador e aparece longe: nem passo gigante, nem inclinação.
	var far := await _make()
	await _walk(far, Vector3.ZERO, Vector3.BACK, 0.0, 20)
	for i in 30:
		far.push_pose({"p": Vector3(0.0, 0.0, 1.5), "y": 0.0, "v": 0.0, "f": true})
		_tick(far)
	var lean := 0.0
	far.get_body().take_step()
	var stepped := false
	for i in 30:
		far.push_pose({"p": Vector3(30.0, 4.0, -20.0), "y": 2.5, "v": 0.0, "f": true})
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
		var pose := {"p": Vector3(0.0, height, 0.0), "y": 0.0, "v": 0.0, "f": height <= 0.0}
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
			r.push_pose({"p": from + way * 1.5 * i / 60.0, "y": yaw, "v": 1.5, "f": true})
		_tick(r)
	await process_frame


func _tick(r: RemoteAvatar) -> void:
	r.step(1.0 / 60.0)
	r.get_body().advance(1.0 / 60.0)


func _check_fade() -> void:
	print("== Fade ==")
	var r := await _make()
	r.push_pose({"p": Vector3.ZERO, "y": 0.0, "v": 0.0, "f": true})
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
	r.push_pose({"p": Vector3.ZERO, "y": 0.0, "v": 0.0, "f": true})
	r.step(RemoteAvatar.FADE_TIME + 0.1)
	_check("com pose de novo, volta", r.visible and r.get_alpha() > 0.99)
	_check("de volta, faz sombra de novo", _casts_shadow(r))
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
