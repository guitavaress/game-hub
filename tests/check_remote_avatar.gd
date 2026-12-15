extends SceneTree
## Teste do avatar remoto (Fase 21.4): cores pelo dicionário, dado inválido,
## suavização entre poses, animação pela velocidade e fade sem pose.
## Usa o step() do RemoteAvatar (relógio próprio), então não depende do tempo real.

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	await _check_colors()
	await _check_invalid()
	await _check_motion()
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
	_check("com velocidade 5 anda (Run)", r.get_body().get_animation_player().current_animation == AvatarBody.RUN_ANIMATION)

	r.push_pose({"p": Vector3(4, 0, 0), "y": 1.0, "v": 0.0, "f": true})
	r.step(0.5)
	_check("com velocidade 0 fica parado (Idle)", r.get_body().get_animation_player().current_animation == AvatarBody.IDLE_ANIMATION)
	_check("visível com pose recente", r.visible and r.get_alpha() > 0.99)
	r.queue_free()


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
