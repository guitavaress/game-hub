extends SceneTree
## Teste dos acabamentos do avatar (Fase 25.10), sem janela e sem a cidade:
##   - os cinco números (contrato de rede) e o material de cada um;
##   - os shaders ficam prontos desde o primeiro corpo, para a primeira troca não travar;
##   - em qualquer personagem, toda superfície ganha o acabamento, com a pintura, a cor e o
##     recorte do original; o vidro do visor continua vidro e não ganha a linha em volta;
##   - tirar devolve exatamente o original, que nunca é tocado;
##   - a cabeça escondida (1ª pessoa) troca a malha, e o acabamento vai junto;
##   - trocar de avatar, de cor e de qualidade com o acabamento posto;
##   - a cópia da sombra fica sem acabamento, e o holograma continua por cima;
##   - o piscar e a boca continuam, e a luz da voz não briga com o acabamento; os dois corpos do jogador recebem o mesmo.
## A imagem (o brilho, o espelho, a linha) se confere por captura.

const CONFIG := "user://config.cfg"
const VISOR := "astronacho"
const PATCHED := "astronauta"


class Errors:
	extends Logger
	var lines: PackedStringArray = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		lines.append(code + " " + rationale)


var failures := 0
var errors := Errors.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	OS.add_logger(errors)
	_check_numbers()
	_check_cutout()
	await _check_warm_up()
	await _check_everyone()
	await _check_head()
	await _check_swap()
	await _check_quality()
	await _check_shadow_and_hologram()
	await _check_face()
	await _check_goodbye()
	await _check_player()
	OS.remove_logger(errors)
	_check("nenhum erro nem aviso da Godot %s" % str(errors.lines), errors.lines.is_empty())
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


func _check_numbers() -> void:
	print("== os números ==")
	_check("0 nenhum, 1 neon, 2 ouro, 3 argila, 4 desenho", [AvatarFinish.NONE, AvatarFinish.NEON, AvatarFinish.GOLD,
			AvatarFinish.CLAY, AvatarFinish.TOON] == [0, 1, 2, 3, 4])
	_check("cada um tem nome, e são os da receita", AvatarFinish.NAMES.size() == AvatarSpec.MAX_FINISH + 1)
	var original := StandardMaterial3D.new()
	var strange := [0, -1, 5, 99].all(func(id: int) -> bool: return AvatarFinish.make(original, id) == null)
	_check("0 e número estranho não vestem nada", strange)
	_check("um material que ele não sabe ler fica como é", AvatarFinish.make(ShaderMaterial.new(), 2) == null
			and AvatarFinish.make(null, 2) == null)
	for id in [1, 2, 3]:
		var made := AvatarFinish.make(original, id)
		_check("%s: o shader da matéria, com o número %d" % [AvatarFinish.NAMES[id], id],
				made.shader == AvatarFinish.MATTER_SHADER and made.get_shader_parameter("finish") == id and made.next_pass == null)
	var toon := AvatarFinish.make(original, 4)
	_check("Desenho: a pintura em tons e a linha em volta", toon.shader == AvatarFinish.TOON_SHADER
			and toon.next_pass is ShaderMaterial and (toon.next_pass as ShaderMaterial).shader == AvatarFinish.OUTLINE_SHADER)


## Os quatro shaders ficam prontos desde o primeiro corpo: sem isto, a primeira troca trava.
func _check_warm_up() -> void:
	print("== o preparo ==")
	for body in [await _body("human"), await _body(PATCHED)]:
		body.free()
	await process_frame
	var warm := root.find_children("AvatarFinishWarmUp*", "", false, false)
	_check("o preparo acontece uma vez só, escondido", warm.size() == 1 and not (warm[0] as Node3D).visible)
	var ready := {}
	for mesh: MeshInstance3D in warm[0].get_children():
		var material := mesh.material_override as ShaderMaterial
		while material != null:
			ready[material.shader] = true
			material = material.next_pass as ShaderMaterial
	_check("com os quatro shaders", ready.size() == 4 and ready.has(AvatarFinish.MATTER_SHADER) and ready.has(AvatarFinish.TOON_SHADER)
			and ready.has(AvatarFinish.GLASS_SHADER) and ready.has(AvatarFinish.OUTLINE_SHADER))


## O recorte do cabelo e da roupa, que os personagens de hoje não têm e os de fora terão.
func _check_cutout() -> void:
	print("== o recorte ==")
	var hair := StandardMaterial3D.new()
	hair.albedo_texture = PlaceholderTexture2D.new()
	hair.albedo_color = Color(0.5, 0.4, 0.3)
	hair.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	hair.alpha_scissor_threshold = 0.35
	for id in range(1, 5):
		var made := AvatarFinish.make(hair, id)
		var ok := is_equal_approx(made.get_shader_parameter("cut"), 0.35) and _same_paint(made, hair)
		if id == 4:
			var line := made.next_pass as ShaderMaterial
			ok = ok and is_equal_approx(line.get_shader_parameter("cut"), 0.35) and _same_paint(line, hair)
		_check("%s: o furo do cabelo continua furo" % AvatarFinish.NAMES[id], ok)
	hair.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
	_check("o recorte pontilhado vira recorte", AvatarFinish.make(hair, 2).get_shader_parameter("cut") == 0.5)
	hair.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	_check("sem recorte, nada é furado", AvatarFinish.make(hair, 2).get_shader_parameter("cut") == null)


func _check_everyone() -> void:
	print("== os 17, um acabamento de cada vez, e de volta ==")
	for character in AvatarGallery.shared().characters:
		var body := await _body(character.id)
		var mesh := body.get_meshes()[0]
		var before := _look_of(mesh)
		var kept: Array[Dictionary] = []
		for surface in mesh.mesh.get_surface_count():
			kept.append(_values_of(mesh.mesh.surface_get_material(surface)))
		var wrong: PackedStringArray = []
		for id in [1, 2, 3, 4]:
			body.apply_spec(_spec(character.id, id))
			if not _wears(body, id):
				wrong.append(AvatarFinish.NAMES[id])
		body.apply_spec(_spec(character.id, 0))
		var after: Array[Dictionary] = []
		for surface in mesh.mesh.get_surface_count():
			after.append(_values_of(mesh.mesh.surface_get_material(surface)))
		_check("%s: veste os quatro %s" % [character.id, " ".join(wrong)], wrong.is_empty())
		_check("%s: tirar devolve o original, intocado" % character.id, _look_of(mesh) == before and after == kept)
		body.free()


func _check_head() -> void:
	print("== a cabeça escondida ==")
	for case: Array in [[VISOR, 2, 1], [PATCHED, 1, 2]]:
		for id in [2, 4]:
			var body := await _body(case[0], id)
			var mesh := body.get_meshes()[0]
			_check("%s, %s: a malha inteira tem %d superfície(s)" % [case[0], AvatarFinish.NAMES[id], case[1]],
					mesh.mesh.get_surface_count() == case[1] and _wears(body, id))
			body.set_head_hidden(true)
			_check("  sem cabeça são %d, todas com o acabamento e a cor delas" % case[2],
					mesh.mesh.get_surface_count() == case[2] and _wears(body, id))
			body.apply_spec(_spec(case[0], 0))
			_check("  tirar o acabamento sem cabeça", _wears(body, 0))
			body.apply_spec(_spec(case[0], id))
			body.set_head_hidden(false)
			_check("  e com a cabeça de volta", mesh.mesh.get_surface_count() == case[1] and _wears(body, id))
			body.free()


func _check_swap() -> void:
	print("== trocar de avatar e de cor ==")
	var keep := await _body(VISOR)
	var body := await _body(PATCHED, 2)
	body.apply_spec(_spec(VISOR, 3))
	await _arrive(body)
	_check("outro personagem já chega com o acabamento novo", body._shown.key == VISOR and _wears(body, 3))
	var classic := _spec("human", 4)
	classic.shirt_color = Color("c0392b")
	body.apply_spec(classic)
	var made := body.get_meshes()[0].get_surface_override_material(0) as ShaderMaterial
	_check("o Clássico usa as cores da receita", _wears(body, 4) and made.get_shader_parameter("shirt_color") == Color("c0392b"))
	body.apply_spec(_spec("human", 1))
	_check("de neon, a borda dele acende (ele não tem traços)", _wears(body, 1))
	classic = _spec("human", 4)
	classic.shirt_color = Color("27ae60")
	body.apply_spec(classic)
	made = body.get_meshes()[0].get_surface_override_material(0) as ShaderMaterial
	_check("e muda de cor com o acabamento posto", made.get_shader_parameter("shirt_color") == Color("27ae60"))
	body.apply_spec(_spec(VISOR, 0))
	_check("e volta a um personagem sem acabamento", _wears(body, 0) and body.get_meshes()[0].material_override == null)
	root.remove_child(body)
	body.apply_spec(_spec(VISOR, 1))
	_check("fora da árvore também", _wears(body, 1))
	root.add_child(body)
	body.apply_spec(null)
	_check("sem receita, o Clássico sem acabamento", _wears(body, 0) and body.get_meshes()[0].material_override == body.get_palette())
	body.free()
	keep.free()


func _check_quality() -> void:
	print("== a qualidade ==")
	var app := root.get_node("AppConfig")
	var original: String = app.get_quality()
	var body := await _body(PATCHED, 2)
	var details: Array[bool] = []
	for level: String in ["leve", "media", "alta", "leve"]:
		app.set_quality(level)
		var made := body.get_meshes()[0].get_surface_override_material(0) as ShaderMaterial
		details.append(made.get_shader_parameter("detail"))
	_check("a Leve é a versão simples, e a troca vale na hora", details == [false, true, true, false])
	app.set_quality(original)
	body.free()


func _check_shadow_and_hologram() -> void:
	print("== a sombra e o holograma ==")
	for id: String in [PATCHED, "human"]:
		var body := await _body(id, 4)
		body.set_shadow_twin_layers(1)
		var twin := body.get_shadow_twins()[0]
		var bare := range(twin.get_surface_override_material_count()).all(func(i: int) -> bool:
				return twin.get_surface_override_material(i) == null)
		_check("%s: a cópia da sombra não tem acabamento" % id, bare)
		body.free()
	var hologram := StandardMaterial3D.new()
	for id: String in [PATCHED, "human"]:
		var friend := AvatarBody.new()
		friend.spec = _spec(id, 2)
		friend.overlay_material = hologram
		root.add_child(friend)
		await _arrive(friend)
		_check("%s: o holograma fica por cima do acabamento" % id, friend.get_meshes()[0].material_overlay == hologram and _wears(friend, 2))
		friend.free()
	await _check_friend()


## Um amigo de verdade na praça (FriendNpc), com a receita que o hub guardou do encontro.
func _check_friend() -> void:
	var avatars := root.get_node("Avatars")
	const WHO := "amigo de teste"
	avatars._friends[WHO] = _spec(PATCHED, 2).to_dict()
	var npc: Node3D = load("res://components/friend_npc/friend_npc.gd").new()
	npc.friend = SteamFriend.new()
	npc.friend.steam_id = WHO
	root.add_child(npc)
	await _frames_until(func() -> bool: return npc._body._shown.key == PATCHED)
	for finish: int in [2, 4, 1, 0]:
		avatars._friends[WHO] = _spec(PATCHED, finish).to_dict()
		avatars.friend_changed.emit(WHO)
		var over: Array = npc._body.get_meshes().map(func(mesh: MeshInstance3D) -> bool:
			return mesh.material_overlay is ShaderMaterial and (mesh.material_overlay as ShaderMaterial).shader == npc.HOLOGRAM_SHADER)
		_check("amigo com %s: ainda é holograma, com o acabamento por baixo" % AvatarFinish.NAMES[finish],
				not over.has(false) and (_wears(npc._body, finish) if finish != 0 else _bare(npc._body)))
	avatars._friends.erase(WHO)
	npc.free()


func _frames_until(done: Callable) -> void:
	var until := Time.get_ticks_msec() + 10000
	while not done.call() and Time.get_ticks_msec() < until:
		await process_frame


func _bare(body: AvatarBody) -> bool:
	var mesh := body.get_meshes()[0]
	return range(mesh.get_surface_override_material_count()).all(func(i: int) -> bool:
		return mesh.get_surface_override_material(i) == null)


func _check_face() -> void:
	print("== o rosto ==")
	var body := await _body(VISOR, 4)
	body.set_detail(AvatarBody.Detail.FULL)
	body.set_voice_level(1.0)
	for i in 30:
		await process_frame
	var mesh := body.get_meshes()[0]
	var mouth := mesh.find_blend_shape_by_name("a")
	_check("a boca abre com o acabamento posto", mouth >= 0 and mesh.get_blend_shape_value(mouth) > 0.2)
	var open := mesh.get_blend_shape_value(mouth)
	body.apply_spec(_spec(VISOR, 1))
	_check("e trocar o acabamento não a fecha", mesh.get_blend_shape_value(mouth) == open)
	body.free()
	# A voz do astronauta é luz: uma cópia do material original, no mesmo lugar do acabamento.
	var talker := await _body("astronauta")
	talker.set_detail(AvatarBody.Detail.FULL)
	talker.set_voice_level(1.0)
	await _frames_until(func() -> bool: return not _bare(talker))
	_check("sem acabamento, o visor acende quando ele fala", talker.get_meshes()[0].get_surface_override_material(0) is BaseMaterial3D)
	talker.apply_spec(_spec("astronauta", 2))
	_check("vestir ouro no meio da fala: fica de ouro", _wears(talker, 2))
	talker.set_voice_level(0.0)
	await _frames_until(func() -> bool: return not talker.get_face().is_processing())
	_check("e calar não tira o ouro", _wears(talker, 2))
	talker.apply_spec(_spec("astronauta", 0))
	_check("tirar o ouro devolve o original, apagado", _bare(talker))
	talker.free()


## Quem vai embora vestido não deixa aviso nenhum (a lista de erros, no fim, confere).
func _check_goodbye() -> void:
	print("== ir embora com o acabamento ==")
	for id: String in [PATCHED, VISOR, "human"]:
		var before := errors.lines.size()
		for finish in [1, 4]:
			var body := await _body(id, finish)
			body.set_shadow_twin_layers(1)
			await process_frame
			body.queue_free()
			await process_frame
			await process_frame
			body = await _body(id, finish)
			body.free()
			await process_frame
			# Trocar de modelo com a malha de antes ainda por atualizar (o holograma e o sumir mexem nela).
			body = await _body(id, finish)
			body.get_meshes()[0].transparency = 0.5
			body.apply_spec(_spec("human" if id != "human" else VISOR, finish))
			await process_frame
			body.apply_spec(_spec(id, finish))
			await process_frame
			body.free()
			await process_frame
		_check("%s sai sem aviso da Godot" % id, errors.lines.size() == before)


func _check_player() -> void:
	print("== os dois corpos do jogador ==")
	var app := root.get_node("AppConfig")
	var avatars := root.get_node("Avatars")
	var backup := FileAccess.get_file_as_string(CONFIG)
	var original: Dictionary = app.get_avatar()
	var rig: Node3D = load("res://player/player_avatar.gd").new()
	root.add_child(rig)
	for id in [2, 4, 0]:
		avatars.set_mine(_spec(PATCHED, id))
		await _arrive(rig.get_first_person_body())
		await _arrive(rig.get_full_body())
		_check("%s nos dois, e o de 1ª pessoa sem cabeça" % AvatarFinish.NAMES[id], _wears(rig.get_first_person_body(), id)
				and _wears(rig.get_full_body(), id) and rig.get_first_person_body().is_head_hidden())
	rig.free()
	app.set_avatar(original)
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()


# --- Ajudantes ---------------------------------------------------------------------------------

func _spec(id: String, finish: int = 0) -> AvatarSpec:
	var spec := AvatarSpec.new()
	spec.body = id
	spec.finish = finish
	return spec


func _body(id: String, finish: int = 0) -> AvatarBody:
	var body := AvatarBody.new()
	body.spec = _spec(id, finish)
	root.add_child(body)
	await _arrive(body)
	return body


func _arrive(body: AvatarBody) -> void:
	var until := Time.get_ticks_msec() + 10000
	while body._shown.key != body._wanted and Time.get_ticks_msec() < until:
		await process_frame


## O corpo mostra este acabamento em TODA superfície da malha de agora, cada uma com a
## pintura do original dela?
func _wears(body: AvatarBody, finish: int) -> bool:
	var classic := body._shown.uses_palette
	for mesh in body.get_meshes():
		if mesh.material_override != (body.get_palette() if classic and finish == 0 else null):
			return false
		for surface in mesh.mesh.get_surface_count():
			var made := mesh.get_surface_override_material(surface) as ShaderMaterial
			if finish == 0:
				if made != null:
					return false
				continue
			if made == null:
				return false
			var glass := false
			if classic:
				if made.get_shader_parameter("zones") != true:
					return false
			else:
				var original := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
				glass = original.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
				if not _same_paint(made, original):
					return false
			var shader := AvatarFinish.GLASS_SHADER if glass else AvatarFinish.TOON_SHADER if finish == 4 else AvatarFinish.MATTER_SHADER
			if made.shader != shader or (made.next_pass != null) != ((finish == 4 or (finish == 1 and classic)) and not glass):
				return false
			if shader != AvatarFinish.TOON_SHADER and made.get_shader_parameter("finish") != finish:
				return false
	return true


func _same_paint(made: ShaderMaterial, original: BaseMaterial3D) -> bool:
	return made.get_shader_parameter("paint") == original.albedo_texture and made.get_shader_parameter("tint") == original.albedo_color


## Tudo o que decide a aparência da malha.
func _look_of(mesh: MeshInstance3D) -> Array:
	var look: Array = [mesh.mesh, mesh.material_override, mesh.material_overlay, mesh.transparency]
	for surface in mesh.mesh.get_surface_count():
		look.append(mesh.get_surface_override_material(surface))
		look.append(mesh.mesh.surface_get_material(surface))
	return look


func _values_of(material: Material) -> Dictionary:
	var values := {}
	for property in material.get_property_list():
		if property["usage"] & PROPERTY_USAGE_STORAGE:
			values[property["name"]] = material.get(property["name"])
	return values


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
