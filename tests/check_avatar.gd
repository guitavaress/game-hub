extends SceneTree
## Teste do avatar como dado e corpo (Fase 13.6):
##   - AvatarSpec: to_dict -> from_dict devolve o mesmo, e dado ruim não quebra;
##   - a seção [avatar] do config.cfg grava e lê o mesmo;
##   - AvatarBody: ~1,8 m, olhando para +Z, Idle em loop; o move() anda na cadência da
##     velocidade, pula e volta (24.6; o passo no chão é do check_passo);
##   - animate (20.1): Idle/Walk/Run/Jump pela velocidade, cadência, cabeça e sombra;
##   - as mãos (25.5): em toda a galeria, os dedos relaxados parado, andando e correndo, e
##     fechados só na barra;
##   - o balanço (25.19): o rabo fica para trás e volta, igual a 20 e a 300 quadros por segundo; só
##     na Alta e perto; recomeça num salto; e o Clássico não tem a peça;
##   - cada parte (faixa do UV) é a parte certa do corpo e recebe a cor certa;
##   - FriendNpc com e sem avatar.
## Guarda o config.cfg antes e devolve no fim (arquivo e memória do AppConfig).

const CONFIG := "user://config.cfg"

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_check_spec()
	_check_config()
	await _check_body()
	await _check_motion()
	await _check_hands()
	await _check_sway()
	await _check_layer_swap()
	_check_no_direct_layers()
	_check_zones()
	await _check_friend_npc()

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


func _sample_spec() -> AvatarSpec:
	var spec := AvatarSpec.new()
	spec.set_color("skin", Color("8d5524"))
	spec.set_color("eyes", Color("1a3c6e"))
	spec.set_color("hair", Color("d4a017"))
	spec.set_color("shirt", Color("c0392b"))
	spec.set_color("pants", Color("27ae60"))
	return spec


func _check_spec() -> void:
	print("== AvatarSpec ==")
	var spec := _sample_spec()
	var data := spec.to_dict()
	print("   ", data)
	_check("formato: version 2, body human, as 5 cores e as 3 do avatar montado", data["version"] == 2 and data["body"] == "human"
			and data["colors"].keys() == ["skin", "eyes", "hair", "shirt", "pants", "outfit", "shoes", "hat"])
	_check("cor como \"#rrggbb\"", data["colors"]["skin"] == "#8d5524")
	var back := AvatarSpec.from_dict(data)
	_check("to_dict -> from_dict devolve o mesmo", back.to_dict() == data)
	_check("passa também por JSON (como na rede)",
			AvatarSpec.from_dict(JSON.parse_string(JSON.stringify(data))).to_dict() == data)

	var messy := AvatarSpec.from_dict({"body": "dragao", "colors": {"skin": "azul", "hair": "#ABCDEF", "asa": "#ffffff"}})
	var defaults := AvatarSpec.new()
	_check("corpo desconhecido vira human", messy.body == "human")
	_check("cor inválida fica a padrão", messy.skin_color == defaults.skin_color)
	_check("cor em maiúsculas é aceita", messy.to_dict()["colors"]["hair"] == "#abcdef")
	_check("parte que falta fica a padrão", messy.pants_color == defaults.pants_color)
	_check("dicionário vazio = o avatar padrão", AvatarSpec.from_dict({}).to_dict() == defaults.to_dict())


func _check_config() -> void:
	print("== seção [avatar] do config.cfg ==")
	var app = root.get_node("AppConfig")
	var backup := FileAccess.get_file_as_string(CONFIG)
	var original: Dictionary = app.get_avatar()
	print("   antes: ", original)
	_check("a seção [avatar] está no arquivo", "[avatar]" in backup)

	var spec := _sample_spec()
	var signals: Array[String] = []
	var on_changed := func(section: String, key: String) -> void: signals.append(section + "/" + key)
	app.settings_changed.connect(on_changed)
	app.set_avatar(spec.to_dict())
	app.settings_changed.disconnect(on_changed)
	_check("avisa uma vez só (avatar/colors)", signals == ["avatar/colors"])
	var text := FileAccess.get_file_as_string(CONFIG)
	_check("uma cor por linha no arquivo", 'skin="#8d5524"' in text and 'pants="#27ae60"' in text and 'body="human"' in text)
	_check("ler da memória devolve o mesmo", AvatarSpec.from_dict(app.get_avatar()).to_dict() == spec.to_dict())

	# Um AppConfig novo, lendo só o arquivo (como ao abrir o hub de novo).
	var fresh = load("res://autoload/app_config.gd").new()
	fresh._config.load(CONFIG)
	_check("ler do arquivo devolve o mesmo", AvatarSpec.from_dict(fresh.get_avatar()).to_dict() == spec.to_dict())
	fresh.free()

	# Devolve a memória (pelos setters) e o arquivo.
	app.set_avatar(original)
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	_check("memória do AppConfig restaurada", app.get_avatar() == original)
	_check("config.cfg restaurado", FileAccess.get_file_as_string(CONFIG) == backup)


func _check_body() -> void:
	print("== AvatarBody ==")
	# Um pai girado e fora da origem, para provar que o ajuste é relativo a ele.
	var holder := Node3D.new()
	holder.position = Vector3(3.0, 0.5, -2.0)
	holder.rotation.y = 0.7
	root.add_child(holder)
	var body := AvatarBody.new()
	body.spec = _sample_spec()
	holder.add_child(body)
	await process_frame

	var skeleton := body.get_skeleton()
	var top := _bone(skeleton, AvatarClips.HEAD_TOP)
	var height := top.y - body.global_position.y
	print("   altura %.3f m" % height)
	_check("~1,8 m de altura, sem o _fit esticar o modelo", absf(height - AvatarBody.DEFAULT_HEIGHT) < 0.005
			and absf(skeleton.global_basis.get_scale().y - 1.0) < 0.002)
	var forward := (_bone(skeleton, AvatarClips.LEFT_UPPER_ARM) - _bone(skeleton, AvatarClips.RIGHT_UPPER_ARM)).cross(Vector3.UP).normalized()
	_check("olhando para +Z do pai", forward.dot(holder.global_basis.z.normalized()) > 0.95)

	var player := body.get_animation_player()
	body.play_idle(0.5)
	_check("Idle em loop", player.current_animation == AvatarBody.IDLE_ANIMATION
			and player.get_animation(player.current_animation).loop_mode == Animation.LOOP_LINEAR)

	var meshes := body.find_children("*", "MeshInstance3D", true, false)
	var palette := body.get_palette()
	_check("a malha usa a paleta", meshes.all(func(m: MeshInstance3D) -> bool: return m.material_override == palette))
	for zone in AvatarSpec.ZONES:
		var shown: Color = palette.get_shader_parameter(zone + "_color")
		_check("%s recebe a cor do spec" % zone, shown.is_equal_approx(body.spec.get_color(zone)))
	var limits: Vector4 = palette.get_shader_parameter("zone_limits")
	_check("o shader usa os limites do AvatarBody", is_equal_approx(limits.x, AvatarBody.ZONE_LIMITS[0])
			and is_equal_approx(limits.w, AvatarBody.ZONE_LIMITS[3]))

	var other := AvatarSpec.new()
	other.shirt_color = Color("ffcc00")
	body.apply_spec(other)
	_check("trocar as cores na hora", Color(palette.get_shader_parameter("shirt_color")).is_equal_approx(Color("ffcc00")))

	_check("REFLECTION_LAYER = 19", AvatarBody.REFLECTION_LAYER == 19 and AvatarBody.reflection_layers() == 1 << 18)
	body.set_render_layers(AvatarBody.reflection_layers())
	_check("corpo só na camada do reflexo", meshes.all(func(m: MeshInstance3D) -> bool: return m.layers == 1 << 18))
	holder.queue_free()


## Fase 24.6: o corpo anda pela velocidade (move). Fase 20.1: esconde a cabeça e
## escolhe a sombra.
func _check_motion() -> void:
	print("== AvatarBody: andar, cabeça e sombra ==")
	var body := AvatarBody.new()
	root.add_child(body)
	await process_frame
	_check("sem move, o corpo não gasta nada (o amigo parado)", not body.is_processing() and body.get_step_phase() < 0.0)
	body.set_process(false)

	body.move(Vector3.ZERO, true)
	body.set_process(false)
	_check("parado: sem passo", _cadence(body, Vector3.ZERO) == 0.0 and body.get_step_phase() < 0.0)
	_check("abaixo do limiar de andar: sem passo", _cadence(body, Vector3(0.0, 0.0, 0.05)) == 0.0)
	# Na velocidade natural de cada clipe, a volta dura o que a tabela diz.
	for clip: StringName in [AvatarClips.WALK, AvatarClips.RUN, AvatarClips.SPRINT]:
		var row: Dictionary = AvatarClips.CLIPS[clip]
		var cadence := _cadence(body, Vector3(0.0, 0.0, row["speed"]))
		_check("%s a %.2f m/s: uma volta em %.3f s" % [clip, row["speed"], 1.0 / cadence], absf(1.0 / cadence - float(row["cycle"])) < 0.01)
	var row_back: Dictionary = AvatarClips.CLIPS[AvatarClips.WALK_BACK]
	_check("de ré, a volta é a do clipe de ré", absf(1.0 / _cadence(body, Vector3(0.0, 0.0, -row_back["speed"])) - float(row_back["cycle"])) < 0.01)
	var slow := _cadence(body, Vector3(0.0, 0.0, 0.8))
	var medium := _cadence(body, Vector3(0.0, 0.0, 3.0))
	var fast := _cadence(body, Vector3(0.0, 0.0, 9.0))
	_check("a cadência cresce com a velocidade (%.2f < %.2f < %.2f voltas por segundo)" % [slow, medium, fast],
			slow > 0.3 and slow < medium and medium < fast and fast < 2.0)
	_check("de lado, as pernas dão o passo de quem anda para a frente", is_equal_approx(_cadence(body, Vector3(3.0, 0.0, 0.0)), medium))

	# 25.20: o jeito de andar vem da receita, e não muda a cadência nem remonta o corpo.
	var model := body.get_skeleton()
	for walk in range(1, AvatarClips.WALKS.size()):
		var spec := AvatarSpec.new()
		spec.walk = walk
		body.apply_spec(spec)
		_check("%s: a mesma cadência em casa, na rua e correndo, no mesmo esqueleto" % AvatarClips.WALKS[walk]["name"],
				is_equal_approx(_cadence(body, Vector3(0.0, 0.0, 0.8)), slow) and is_equal_approx(_cadence(body, Vector3(0.0, 0.0, 3.0)), medium)
				and is_equal_approx(_cadence(body, Vector3(0.0, 0.0, 9.0)), fast) and body.get_skeleton() == model and body._motion._manner == walk)
	body.apply_spec(AvatarSpec.new())

	# 20.3.1: uma queda curta (descer uma guia) segue no passo; o pulo só entra depois
	# de AIR_GRACE segundos, ou já, se o corpo sobe.
	var ahead := Vector3(0.0, -0.5, 5.0)
	_cadence(body, ahead)
	_air(body, ahead, AvatarMotion.AIR_GRACE - 0.04)
	_check("acabou de sair do chão: segue no passo", not body.is_airborne() and body.get_step_phase() >= 0.0)
	_air(body, ahead, 0.08)
	_check("no ar por mais de %.2f s: caindo" % AvatarMotion.AIR_GRACE, body.is_airborne())
	_cadence(body, ahead)
	_air(body, ahead, AvatarMotion.AIR_GRACE - 0.04)
	_check("de volta ao chão, a tolerância recomeça", not body.is_airborne())
	_cadence(body, Vector3.ZERO)
	_air(body, Vector3(0.0, 4.7, 0.0), 0.02)
	_check("pulando, já no primeiro quadro", body.is_airborne())
	body.move(Vector3.ZERO, true)
	body.advance(0.02)
	_check("de volta ao chão, parado", not body.is_airborne() and body.get_step_phase() < 0.0)

	# A ordem dos modificadores é a do corpo, seja qual for a ordem em que nascem.
	body.set_rest(1.0)
	var order: Array[StringName] = []
	for child in body.get_skeleton().get_children():
		if child is SkeletonModifier3D:
			order.append(child.name)
	_check("os modificadores na ordem do corpo %s" % str(order), order == [&"Rest", &"Legs", &"Look", &"HeadHider"])
	body.set_rest(0.0)
	body.set_process(true)

	# Cabeça: encolhe mesmo com a animação rodando, e volta.
	var skeleton := body.get_skeleton()
	var head := skeleton.find_bone(AvatarClips.HEAD)
	# O modificador age só no desenho do quadro: lê-se a pose no skeleton_updated.
	var seen: Array[float] = []
	skeleton.skeleton_updated.connect(func() -> void:
		seen.append(skeleton.get_bone_global_pose(head).basis.get_scale().x))
	body.move(Vector3(0.0, 0.0, 5.0), true)
	for i in 3:
		await process_frame
	var normal: float = seen[-1]
	body.set_head_hidden(true)
	seen.clear()
	for i in 5:
		await process_frame
	var hidden: float = seen[-1]
	_check("cabeça encolhida andando (%.3f -> %.4f)" % [normal, hidden],
			not seen.is_empty() and hidden < normal * 0.05)
	_check("is_head_hidden", body.is_head_hidden())
	body.set_head_hidden(false)
	seen.clear()
	for i in 5:
		await process_frame
	var back: float = seen[-1]
	_check("cabeça volta ao tamanho (%.3f)" % back, absf(back - normal) < normal * 0.1)

	# Sombra: três modos.
	var meshes := body.find_children("*", "MeshInstance3D", true, false)
	_check("sombra padrão: normal", meshes.all(func(m: MeshInstance3D) -> bool:
			return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON))
	body.set_shadow_mode(AvatarBody.ShadowMode.OFF)
	_check("sem sombra", meshes.all(func(m: MeshInstance3D) -> bool:
			return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF) and not body.cast_shadows)
	body.set_shadow_mode(AvatarBody.ShadowMode.SHADOWS_ONLY)
	_check("só sombra", meshes.all(func(m: MeshInstance3D) -> bool:
			return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY))
	body.set_shadow_mode(AvatarBody.ShadowMode.NORMAL)
	_check("de volta ao normal", meshes.all(func(m: MeshInstance3D) -> bool:
			return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON))

	# 20.3: a sombra à parte, uma cópia "só sombra" no mesmo esqueleto.
	var view := AvatarBody.view_layers(false)
	body.set_shadow_twin_layers(view)
	var twins := body.get_shadow_twins()
	_check("sombra à parte: uma cópia por malha", twins.size() == body.get_meshes().size() and not twins.is_empty())
	_check("a cópia é só sombra, na camada pedida e no mesmo esqueleto", twins.all(func(t: MeshInstance3D) -> bool:
			return (t.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and t.layers == view
					and t.visible and t.get_node(t.skeleton) == body.get_skeleton())))
	_check("a malha desenhada não muda", body.get_meshes().all(func(m: MeshInstance3D) -> bool:
			return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON))
	_check("a cópia usa a paleta (as cores mudam juntas)", twins[0].material_override == body.get_palette())
	body.set_shadow_twin_layers(0)
	_check("sem sombra à parte: a cópia some", body.get_shadow_twin_layers() == 0
			and twins.all(func(t: MeshInstance3D) -> bool: return not t.visible))
	_check("camadas do jogador: 16 em casa, 17 fora, e as de casa são 16 e 19",
			AvatarBody.view_layers(true) == 1 << 15 and AvatarBody.view_layers(false) == 1 << 16
			and AvatarBody.indoor_layers() == (1 << 15) | (1 << 18))
	body.queue_free()

	# cast_shadows = false segue valendo.
	var quiet := AvatarBody.new()
	quiet.cast_shadows = false
	root.add_child(quiet)
	await process_frame
	_check("cast_shadows = false segue sem sombra", quiet.find_children("*", "MeshInstance3D", true, false)
			.all(func(m: MeshInstance3D) -> bool: return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	quiet.queue_free()
	await process_frame


## 25.5: os dedos de cada personagem, lidos depois dos modificadores: o quanto (graus) cada
## junta dobra a partir do descanso.
func _check_hands() -> void:
	print("== As mãos (25.5) ==")
	var library := AvatarClips.library()
	var left_over := 0
	for clip in library.get_animation_list():
		var animation := library.get_animation(clip)
		for i in animation.get_track_count():
			left_over += 1 if AvatarHand.is_finger(animation.track_get_path(i).get_concatenated_subnames()) else 0
	_check("nenhum clipe mexe um dedo", library.get_animation_list().size() == AvatarClips.CLIPS.size() and left_over == 0)
	for character in AvatarGallery.shared().characters:
		var body := AvatarBody.new()
		body.spec = AvatarSpec.new()
		body.spec.body = character.id
		root.add_child(body)
		while body._shown.key != character.id:
			await process_frame
		body.set_process(false)
		var seen := {}
		var skeleton := body.get_skeleton()
		skeleton.skeleton_updated.connect(func() -> void: seen.assign(_bends(skeleton)))
		var worst := 0.0
		for speed: float in [0.0, 1.6, 5.3]:
			for i in 6:
				body.move(Vector3(0.0, 0.0, speed), true)
				body.set_process(false)
				body.advance(0.05)
				await process_frame  # a pose sai no fim do quadro
				worst = maxf(worst, _off(seen, AvatarHand.RELAXED))
		var handle := Node3D.new()
		handle.transform = Transform3D(Basis.looking_at(Vector3.BACK), Vector3(0.22, 1.05, 0.5))
		root.add_child(handle)
		body.reach(handle)
		for i in 20:
			body.move(Vector3.ZERO, true)
			body.advance(0.05)
			await process_frame
		var held := _off(seen.duplicate(), AvatarHand.ON_BAR, "Left")
		var other := _off(seen, AvatarHand.RELAXED, "Right")
		body.release_hand()
		for i in 20:
			body.move(Vector3.ZERO, true)
			body.advance(0.05)
			await process_frame
		_check("%s (%d juntas): relaxada parado, andando e correndo; fecha na barra, a outra não, e volta" % [character.id, seen.size()],
				seen.size() >= 6 and worst < 0.5 and held < 0.5 and other < 0.5 and _off(seen, AvatarHand.RELAXED) < 0.5)
		handle.queue_free()
		body.queue_free()
	var fingers := AvatarHand.RELAXED.values()
	_check("os cinco dedos relaxados são diferentes, e nenhum fica reto", fingers.size() == 5 and fingers.all(func(bend: Vector3) -> bool:
			return bend.x > 0.0 and bend.y > 0.0 and bend.z > 0.0 and fingers.count(bend) == 1))
	await process_frame


## 25.19: o rabo do Tigre, com o corpo no lugar em que o teste o põe.
func _check_sway() -> void:
	print("== o balanço ==")
	var classic := AvatarBody.new()
	root.add_child(classic)
	_check("o Clássico não ganha a peça", classic.get_sway() == null and classic.get_skeleton().get_node_or_null(^"Sway") == null and not classic.is_processing())
	classic.free()
	var body := AvatarBody.new()
	body.spec = AvatarSpec.new()
	body.spec.body = "cooltiger"
	root.add_child(body)
	while body.is_loading():
		await process_frame
	body.set_process(false)
	body.set_detail(AvatarBody.Detail.FULL)
	var sway := body.get_sway()
	_check("o Tigre tem uma corrente, a do rabo", sway != null and sway.get_setting_count() == 1 and sway.get_joint_count(0) == 6)
	if sway == null:
		body.free()
		return
	body.settle()
	var order: Array[int] = []
	body.reach(body)
	body.release_hand()
	for child in body.get_skeleton().get_children():
		if child is SkeletonModifier3D:
			order.append(AvatarBody.MODIFIER_ORDER.find(child.name))
	var sorted := order.duplicate()
	sorted.sort()
	_check("entra depois da cabeça e da mão, e antes do esconder a cabeça %s" % str(order), order == sorted and -1 not in order
			and order.has(AvatarBody.MODIFIER_ORDER.find(&"Sway")))

	var tip := _watch_tail(body)
	await _check_sway_rates()

	# O salto, o giro e a sala que anda: no quadro seguinte, o rabo está onde a pose o põe.
	for i in 60:
		await _sway_step(body, Vector3.ZERO, 1.0 / 60.0)
	var home: Vector3 = tip[0]
	for jump: Transform3D in [Transform3D(Basis.IDENTITY, Vector3(40.0, 3.0, -9.0)), Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO),
			Transform3D(Basis(Vector3.UP, 1.3), Vector3(9.0, 0.0, -4.0))]:
		body.global_transform = jump * body.global_transform
		body.settle()
		var worst := 0.0
		for i in 20:
			await _sway_step(body, Vector3.ZERO, 1.0 / 60.0)
			worst = maxf(worst, tip[0].distance_to(home))
		_check("salto de %.0f m e %.0f graus: o rabo sai do lugar %.1f cm" % [jump.origin.length(), rad_to_deg(jump.basis.get_euler().y), worst * 100.0], worst < 0.05)

	# A qualidade e a distância, aos poucos.
	var app := root.get_node("AppConfig")
	var quality: String = app.get_quality()
	for level: String in ["media", "leve"]:
		app.set_quality(level)
		var most := 0.0
		for i in 40:
			var before := sway.influence
			await _sway_step(body, Vector3.ZERO, 1.0 / 60.0)
			most = maxf(most, absf(sway.influence - before))
		_check("na %s, ele para aos poucos" % level, not sway.active and sway.influence == 0.0 and most < 0.06)
		app.set_quality("alta")
		await _sway_step(body, Vector3.ZERO, 1.0 / 60.0)
		_check("e volta aos poucos", sway.active and sway.influence > 0.0 and sway.influence < 0.06)
		for i in 40:
			await _sway_step(body, Vector3.ZERO, 1.0 / 60.0)
	app.set_quality(quality)
	body.set_detail(AvatarBody.Detail.AUTO)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var shown: Array[bool] = []
	for away: float in [AvatarSway.NEAR - 1.0, AvatarSway.NEAR + 1.0, AvatarSway.FAR + 1.0, AvatarSway.NEAR + 1.0, AvatarSway.NEAR - 1.0]:
		camera.global_position = body.global_position + Vector3(0.0, 0.0, away)
		for i in 40:
			await _sway_step(body, Vector3.ZERO, 1.0 / 60.0)
		shown.append(sway.active)
	_check("a distância tem folga: entre NEAR e FAR fica como estava %s" % str(shown), shown == ([true, true, false, false, true] as Array[bool]))
	body.visible = false
	await _sway_step(body, Vector3.ZERO, 1.0 / 60.0)
	_check("escondido, não gasta nada", not sway.active)
	body.visible = true
	body.set_head_hidden(true)
	_check("esconder a cabeça ainda é a última peça", body.get_skeleton().get_children().filter(func(n: Node) -> bool: return n is SkeletonModifier3D)[-1].name == &"HeadHider")
	camera.free()

	# Outro modelo: a peça de antes some.
	body.apply_spec(AvatarSpec.new())
	await process_frame
	_check("ao trocar para o Clássico, ela some", body.get_sway() == null and body.get_skeleton().get_node_or_null(^"Sway") == null)
	body.free()


## A ponta do rabo no espaço do corpo, lida depois do último modificador, a cada quadro.
func _watch_tail(body: AvatarBody) -> Array:
	var tip := [Vector3.ZERO]
	var skeleton := body.get_skeleton()
	skeleton.skeleton_updated.connect(func() -> void:
		if skeleton.is_inside_tree():
			tip[0] = body.global_transform.affine_inverse() * (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"Tail05"))).origin)
	return tip


## O mesmo caminho em cada taxa de quadros. O corpo é o que nunca anda, com a pose parada e o tempo
## dado aqui: num que anda, arrastá-lo mexe também o quadril (os pés ficam no chão).
func _check_sway_rates() -> void:
	var body := AvatarBody.new()
	body.spec = AvatarSpec.new()
	body.spec.body = "cooltiger"
	root.add_child(body)
	while body.is_loading():
		await process_frame
	body.set_detail(AvatarBody.Detail.FULL)
	body.set_process(false)
	var skeleton := body.get_skeleton()
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	var tip := _watch_tail(body)
	var home := Vector3.ZERO
	var paths: Array[PackedVector3Array] = []
	for rate: int in [60, 20, 300]:
		var path := PackedVector3Array()
		for i in rate * 3:
			# Um segundo parado, um indo para o lado, e um parado.
			var time := (i + 1.0) / rate - 1.0
			body.position.x = 1.8 * clampf(time, 0.0, 1.0)
			if i == 0:
				body.get_sway().restart()
			body.advance(1.0 / rate)
			skeleton.advance(1.0 / rate)
			await process_frame
			if i + 1 == rate:
				home = tip[0]
			elif i >= rate and (i + 1) % (rate / 10) == 0:
				path.append(tip[0])
		paths.append(path)
	var behind: float = home.x - paths[0][9].x
	_check("indo para o lado, a ponta do rabo fica %.0f cm para trás, e volta" % (behind * 100.0), behind > 0.08 and paths[0][19].distance_to(home) < 0.03)
	for k in [1, 2]:
		var worst := 0.0
		for i in paths[0].size():
			worst = maxf(worst, paths[0][i].distance_to(paths[k][i]))
		_check("a %d quadros por segundo, o mesmo caminho que a 60 (até %.1f cm; no fim da ida, %.1f)" % [[60, 20, 300][k], worst * 100.0,
				paths[k][9].distance_to(paths[0][9]) * 100.0], worst < behind * 0.3 and paths[k][9].distance_to(paths[0][9]) < 0.02)
	body.free()


func _sway_step(body: AvatarBody, velocity: Vector3, delta: float) -> void:
	body.set_process(false)  # o tempo é só o do teste
	body.move(velocity, true)
	body.advance(delta)
	await process_frame


## Quanto (graus) dobra cada junta que este esqueleto tem.
func _bends(skeleton: Skeleton3D) -> Dictionary:
	var found := {}
	for side: String in ["Left", "Right"]:
		for finger: String in ["Thumb", "Index", "Middle", "Ring", "Little"]:
			var joints: Array = ["Metacarpal", "Proximal", "Distal"] if finger == "Thumb" else ["Proximal", "Intermediate", "Distal"]
			for i in 3:
				var bone := skeleton.find_bone(side + finger + joints[i])
				if bone >= 0:
					var turn := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion().inverse() * skeleton.get_bone_pose_rotation(bone)
					found[[side, finger, i]] = rad_to_deg(2.0 * atan2(turn.x, turn.w))
	return found


## O mais longe (graus) que alguma junta está desta pose.
func _off(bends: Dictionary, pose: Dictionary[String, Vector3], only: String = "") -> float:
	var worst := 0.0
	for key: Array in bends:
		if only == "" or key[0] == only:
			worst = maxf(worst, absf(bends[key] - pose[key[1]][key[2]]))
	return worst


## Meio segundo neste movimento, a 60 quadros, até assentar; devolve as voltas por
## segundo que o passo dá depois disso.
func _cadence(body: AvatarBody, velocity: Vector3) -> float:
	for i in 60:
		body.move(velocity, true)
		body.advance(1.0 / 60.0)
	var turns := 0.0
	for i in 60:
		var before := body.get_step_phase()
		body.move(velocity, true)
		body.advance(1.0 / 60.0)
		if before >= 0.0:
			turns += fposmod(body.get_step_phase() - before, 1.0)
	return turns


func _air(body: AvatarBody, velocity: Vector3, seconds: float) -> void:
	for i in roundi(seconds * 100.0):
		body.move(velocity, false)
		body.advance(0.01)


## 24.1: a troca de camada segura (o _swap do AvatarBody). A Godot 4.7.2 deixa
## uma ligação velha com a luz se a malha muda de camada visível; o corpo esconde
## a instância no servidor antes. Aqui: a camada muda, e a visibilidade não.
func _check_layer_swap() -> void:
	print("== AvatarBody: troca de camada segura (24.1) ==")
	var body := AvatarBody.new()
	root.add_child(body)
	await process_frame
	var meshes := body.get_meshes()
	var view := AvatarBody.view_layers(false)
	var other := AvatarBody.view_layers(true)
	body.set_render_layers(view)
	body.set_shadow_twin_layers(view)
	body.set_render_layers(other)
	_check("a troca muda a camada das malhas", not meshes.is_empty() and meshes.all(
			func(m: MeshInstance3D) -> bool: return m.layers == other))
	body.set_shadow_twin_layers(other)
	_check("a troca muda a camada das cópias", body.get_shadow_twin_layers() == other)
	_check("malha visível continua visível", meshes.all(
			func(m: MeshInstance3D) -> bool: return m.visible and m.is_visible_in_tree()))
	for m in meshes:
		m.visible = false
	body.set_render_layers(view)
	_check("malha escondida continua escondida", meshes.all(
			func(m: MeshInstance3D) -> bool: return m.layers == view and not m.visible))
	for m in meshes:
		m.visible = true
	# A cópia "só sombra" escondida (layers == 0) não muda de camada.
	var twin_layers: Array[int] = []
	for t in body.get_shadow_twins():
		twin_layers.append(t.layers)
	body.set_shadow_twin_layers(0)
	var kept := true
	for i in body.get_shadow_twins().size():
		var t: MeshInstance3D = body.get_shadow_twins()[i]
		kept = kept and t.layers == twin_layers[i] and not t.visible
	_check("cópia escondida (0) não muda de camada", kept)
	body.queue_free()
	await process_frame


## 24.1: ninguém escreve "layers" direto nas malhas do corpo: tudo passa pelo
## _swap do AvatarBody (dentro dele, a única escrita permitida).
func _check_no_direct_layers() -> void:
	print("== ninguém escreve layers direto (24.1) ==")
	var files: Array[String] = []
	for dir in ["res://components/avatar", "res://player", "res://components/remote_avatar"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				files.append(dir + "/" + f)
	_check("a lista de arquivos lidos não está vazia", files.size() >= 3)
	var re := RegEx.new()
	re.compile("\\.layers\\s*=[^=]")
	var offenders: Array[String] = []
	for path in files:
		var n := 0
		for line in FileAccess.get_file_as_string(path).split("\n"):
			n += 1
			if re.search(line.split("#")[0]) != null:
				# A única escrita permitida: a do próprio _swap.
				if path.ends_with("avatar_body.gd") and line.strip_edges() == "mesh.layers = layers":
					continue
				offenders.append("%s:%d" % [path, n])
	_check("nenhuma escrita direta de layers (%s)" % ", ".join(offenders), offenders.is_empty())


## Cada faixa do UV é a parte do corpo do nome: confere pelos ossos dos vértices.
func _check_zones() -> void:
	print("== as 5 partes do modelo ==")
	var model: Node = AvatarModel.CLASSIC_SCENE.instantiate()
	var mesh: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var arrays := mesh.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var bone_step := bones.size() / uv.size()  # 4 ou 8 ossos por vértice
	var counts: Array[Dictionary] = []
	var height_sum: Array[float] = []
	var total: Array[int] = []
	for i in AvatarSpec.ZONES.size():
		counts.append({})
		height_sum.append(0.0)
		total.append(0)
	for i in uv.size():
		var zone := AvatarBody.zone_index(uv[i].y)
		var bone_name := skeleton.get_bone_name(bones[i * bone_step])
		counts[zone][bone_name] = int(counts[zone].get(bone_name, 0)) + 1
		height_sum[zone] += vertices[i].y
		total[zone] += 1
	model.free()

	_check("as 5 partes têm vértices %s" % str(total), total.all(func(n: int) -> bool: return n > 0))
	var skin: Dictionary = counts[0]
	_check("pele: cabeça, mãos e pés", skin.has(AvatarClips.HEAD)
			and skin.has(AvatarClips.LEFT_HAND) and skin.has(AvatarClips.RIGHT_TOES))
	_check("olhos: só na cabeça", counts[1].keys() == [String(AvatarClips.HEAD)])
	_check("cabelo: só na cabeça", counts[2].keys() == [String(AvatarClips.HEAD)])
	_check("cabelo fica acima dos olhos", height_sum[2] / total[2] > height_sum[1] / total[1])
	_check("camiseta: tronco e ombros", _share(counts[3], ["Spine", "Chest", "Hips", "Shoulder", "Arm"]) > 0.9)
	_check("calça: pernas", _share(counts[4], ["Leg", "Hips", "Foot"]) > 0.9)
	_check("a camiseta não tem perna nem cabeça", _share(counts[3], ["Head", "Leg"]) < 0.1)


## Quanto dos vértices tem um osso cujo nome contém alguma das palavras.
func _share(count: Dictionary, words: Array) -> float:
	var hit := 0
	var all := 0
	for bone_name: String in count:
		all += count[bone_name]
		if words.any(func(w: String) -> bool: return w in bone_name):
			hit += count[bone_name]
	return float(hit) / maxf(all, 1)


func _check_friend_npc() -> void:
	print("== FriendNpc ==")
	var npc_script = load("res://components/friend_npc/friend_npc.gd")
	# Um amigo que escolheu o Clássico, com as cores dele (o que um encontro guardaria).
	var chosen := _sample_spec()
	chosen.body = AvatarSpec.CLASSIC
	root.get_node("FriendsService")._friend_ids = PackedStringArray(["76561190000000004"])
	root.get_node("Avatars").remember_friend("76561190000000004", chosen.to_dict())
	var colored = npc_script.new()
	colored.friend = _fake_friend("76561190000000004", "Davi")
	root.add_child(colored)
	var limit := Time.get_ticks_msec() + 5000
	while colored.get_alpha() < 1.0 and Time.get_ticks_msec() < limit:
		await process_frame

	var colored_mesh: MeshInstance3D = colored._body.find_children("*", "MeshInstance3D", true, false)[0]
	_check("com o Clássico: as cores dele, sem nada por cima, com sombra",
			colored_mesh.material_override == colored._body.get_palette() and colored_mesh.material_overlay == null
			and colored_mesh.transparency == 0.0 and colored_mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_check("com o Clássico: a cor do amigo", Color(colored._body.get_palette().get_shader_parameter("hair_color"))
			.is_equal_approx(Color("d4a017")))
	var top: Vector3 = _bone(colored._body.get_skeleton(), AvatarClips.HEAD_TOP)
	_check("o amigo tem ~1,8 m, a partir do chão", absf(top.y - colored.global_position.y - AvatarBody.DEFAULT_HEIGHT) < 0.005)
	colored.queue_free()
	root.get_node("FriendsService")._friend_ids = PackedStringArray()
	# A escolha guardada no user:// da bateria passaria para os outros testes.
	var avatars := root.get_node("Avatars")
	avatars._friends.clear()
	DirAccess.remove_absolute(avatars.folder.path_join(avatars.FRIENDS_FILE))
	await process_frame


func _fake_friend(steam_id: String, friend_name: String) -> SteamFriend:
	var friend := SteamFriend.new()
	friend.steam_id = steam_id
	friend.name = friend_name
	friend.status = SteamFriend.Status.ONLINE
	return friend


func _bone(skeleton: Skeleton3D, bone_name: StringName) -> Vector3:
	return (skeleton.global_transform * skeleton.get_bone_global_rest(skeleton.find_bone(bone_name))).origin


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
