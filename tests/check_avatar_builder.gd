extends SceneTree
## Teste do avatar montado (Fase 25.14):
##   - os números do "parts": a ordem, o catálogo que não muda, os extremos de cada campo, o tamanho
##     errado, e a mesma conferência nas três portas (config.cfg, a fila e a rede);
##   - a montagem: os pés no chão e a altura pedida nas quatro formas, a mesma pessoa dos dois
##     lados da rede, poucos desenhos de longe, e nada da cabeça na 1ª pessoa;
##   - o que se divide: a mesma receita usa a mesma malha, a mesma roupa usa a mesma pintura, e a
##     memória volta quando ninguém usa;
##   - trocar dez vezes seguidas, sair da árvore ou ser apagado no meio, e fechar o hub no meio;
##   - o rosto, o acabamento, as cores e a sombra pela porta de todos;
##   - a peça que não abre, de cada tipo, a visita transparente e o holograma (Fase 25.14.1).
## Fecha a si mesmo, em outros processos, para a prova do fim no meio (CLOSE_FLAG).

const Protocol := preload("res://autoload/meeting/meeting_protocol.gd")
const CLOSE_FLAG := "--fecha-no-meio"
const FOLDER := "user://teste_montado"
## O catálogo de quando o contrato começou. Um número novo pode entrar; estes não mudam nunca.
const FROZEN: Dictionary[String, String] = {
	"shape": "average slim strong heavy",
	"face": "leo kenji tomas rui amir artur nina mei dandara helena iara rosa",
	"eyebrows": "natural arched straight thin full bushy light soft",
	"hair": "fringe messy side_sweep slick afro bob long ponytail braid none",
	"outfit": "jacket tshirt striped_shirt long_sleeve suit overalls skirt shorts",
	"shoes": "sneakers runners derby boots flats mary_janes",
	"hat": "none cap beanie fedora",
}
const MAN: Array[int] = [1, 26, 1, 11, 11, 11, 11, 11, 11, 1, 1, 1, 1, 1, 0, 0]
const WOMAN: Array[int] = [1, 14, 7, 11, 11, 11, 11, 11, 11, 1, 1, 1, 1, 1, 0, 0]

var failures := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if CLOSE_FLAG in args:
		_close_for_real(args[args.find(CLOSE_FLAG) + 1])
	else:
		_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	_check_numbers()
	_check_doors()
	_check_packet()
	await _check_shapes()
	await _check_heights()
	await _check_same_person()
	await _check_shared()
	await _check_ten_swaps()
	await _check_leaving()
	await _check_first_person()
	await _check_face_and_finish()
	await _check_broken_pieces()
	await _check_see_through()
	await _check_real_close()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


# --- Os números --------------------------------------------------------------------------------

func _check_numbers() -> void:
	print("== os números ==")
	_check("a ordem é esta", " ".join(AvatarSpec.PARTS) == "shape height face eyes nose mouth chin jaw cheeks eyebrows hair outfit shoes hat"
			and AvatarSpec.MAX_PARTS == 16)
	var moved: Array[String] = []
	for kind in FROZEN:
		var ids := FROZEN[kind].split(" ")
		for i in ids.size():
			var piece := AvatarParts.shared().find(kind, i + 1)
			if piece == null or piece.id != ids[i]:
				moved.append("%s %d" % [kind, i + 1])
	_check("nenhum número do catálogo mudou %s" % [moved], moved.is_empty())
	_check("sem peça nenhuma, o padrão de cada corpo", _clean("man", []) == MAN and _clean("woman", []) == WOMAN)

	# Cada campo, sozinho: o que não existe vira o padrão dele, e os outros ficam.
	var wrong: Array[String] = []
	for body: String in ["man", "woman"]:
		var standard := MAN if body == "man" else WOMAN
		var full: Array[int] = [4, 41, 6 if body == "man" else 12, 21, 1, 21, 1, 21, 1, 8, 9, 7, 6, 4, 0, 0]
		if _clean(body, full) != full:
			wrong.append("%s inteiro" % body)
		var last: Array[int] = [4, 41, 12, 21, 21, 21, 21, 21, 21, 8, 10, 8, 6, 4, 0, 0]
		for i in 16:
			for number: int in [0, 1, last[i], last[i] + 1, 127, 128, 255]:
				var raw := full.duplicate()
				raw[i] = number
				var expected := full.duplicate()
				var fits := number >= 1 and number <= last[i]
				if i == 2:
					fits = fits and (number <= 6) == (body == "man")
				expected[i] = number if fits else standard[i]
				if _clean(body, raw) != expected:
					wrong.append("%s campo %d = %d" % [body, i, number])
	_check("os extremos de cada campo %s" % [wrong], wrong.is_empty())
	var all: Array[int] = []
	all.resize(16)
	all.fill(255)
	_check("255 em tudo é o padrão em tudo", _clean("man", all) == MAN and _clean("woman", all) == WOMAN)
	var fifteen: Array[int] = [2, 1, 9, 1, 2, 3, 4, 5, 6, 7, 8, 7, 5, 3, 99]
	_check("um byte só: vale o que veio", _clean("man", [3]) == ([3] as Array[int]) + MAN.slice(1))
	_check("quinze bytes: valem todos, menos a sobra", _clean("woman", fifteen) == fifteen.slice(0, 14) + ([0, 0] as Array[int]))
	_check("dezessete bytes: não é uma pessoa, fica o padrão", _clean("man", fifteen + ([1, 1] as Array[int])) == MAN)
	_check("conferir de novo não muda nada", _clean("woman", _clean("woman", fifteen)) == _clean("woman", fifteen))
	_check("um personagem não tem peças", _clean("astronauta", MAN).is_empty() and _clean("human", MAN).is_empty())
	_check("a altura e a força dos controles", is_equal_approx(AvatarSpec.height_of(1), 1.55) and is_equal_approx(AvatarSpec.height_of(41), 1.95)
			and AvatarSpec.strength_of(1) == -1.0 and AvatarSpec.strength_of(11) == 0.0 and AvatarSpec.strength_of(21) == 1.0)
	var spec := _person("man", [])
	spec.set_part("hair", 5)
	spec.set_part("hat", 77)
	spec.set_part("nada", 3)
	_check("trocar uma peça pelo nome", spec.get_part("hair") == 5 and spec.get_part("hat") == 1 and spec.get_part("height") == 26)


func _clean(body: String, raw: Array[int]) -> Array[int]:
	var clean: Array[int] = []
	clean.assign(Array(AvatarSpec.clean_parts(body, PackedByteArray(raw))))
	return clean


func _person(body: String, raw: Array[int]) -> AvatarSpec:
	var spec := AvatarSpec.new()
	spec.body = body
	spec.parts = AvatarSpec.clean_parts(body, PackedByteArray(raw))
	return spec


func _copy(spec: AvatarSpec) -> AvatarSpec:
	return AvatarSpec.from_dict(spec.to_dict())


## O config.cfg e a fila guardam em texto, e a rede manda bytes: a pessoa que sai é a mesma.
func _check_doors() -> void:
	print("== as três portas ==")
	var avatars: Node = load("res://autoload/avatars.gd").new()
	avatars.folder = FOLDER
	root.add_child(avatars)
	var different: Array[String] = []
	for raw: Array[int] in [[] as Array[int], [255] as Array[int], [2, 0, 9, 255, 1, 21, 22, 11, 3, 9, 10, 8, 7, 4, 5] as Array[int],
			[4, 41, 12, 21, 1, 21, 1, 21, 1, 8, 9, 7, 6, 4, 255, 255] as Array[int]]:
		var expected := PackedByteArray(_clean("woman", raw))
		var sent := {"version": 2, "body": "woman", "colors": AvatarSpec.new().to_dict()["colors"], "finish": 0, "walk": 0, "parts": PackedByteArray(raw)}
		var text: Dictionary = sent.duplicate()
		text["parts"] = PackedByteArray(raw).hex_encode()
		if AvatarSpec.from_dict(text).parts != expected:
			different.append("texto")
		if Protocol.clean_avatar(sent).get("parts") != expected or AvatarSpec.from_dict(Protocol.clean_avatar(sent)).parts != expected:
			different.append("rede")
		avatars.save_to(3, AvatarSpec.from_dict(sent))
		var again: Node = load("res://autoload/avatars.gd").new()
		again.folder = FOLDER
		root.add_child(again)
		if again.get_saved(3) == null or again.get_saved(3).parts != expected:
			different.append("fila")
		again.free()
	_check("a mesma pessoa nas três %s" % [different], different.is_empty())
	avatars.free()
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)


func _check_packet() -> void:
	print("== o pacote ==")
	var spec := _person("woman", [4, 41, 12, 21, 1, 21, 1, 21, 1, 8, 9, 7, 6, 4])
	spec.finish = 4
	spec.walk = 3
	var recipe := spec.to_dict()
	_check("a maior receita cabe (%d de %d bytes)" % [var_to_bytes(recipe).size(), Protocol.MAX_AVATAR_BYTES],
			var_to_bytes(recipe).size() <= Protocol.MAX_AVATAR_BYTES)
	var arrived := Protocol.parse(Protocol.hello("1234", recipe))
	_check("e chega igual", AvatarSpec.from_dict(arrived.get("avatar", {})).to_dict() == recipe)
	var refused := 0
	for bad: Variant in [PackedByteArray(MAN + [1]), "0101", [1, 2], 3]:
		refused += int(Protocol.clean_avatar(recipe.merged({"parts": bad}, true)).is_empty())
	_check("bytes demais ou outro tipo, na rede, seguem recusados", refused == 4)


# --- A montagem ----------------------------------------------------------------------------------

func _built(spec: AvatarSpec) -> AvatarBuilder:
	return await AvatarBuilder.build(AvatarModel.key_of(spec), spec.body, spec.parts, func() -> bool: return true)


func _new_body(spec: AvatarSpec) -> AvatarBody:
	var body := AvatarBody.new()
	body.spec = spec
	root.add_child(body)
	await _arrive(body)
	return body


func _arrive(body: AvatarBody) -> void:
	var limit := Time.get_ticks_msec() + 15000
	while body._shown.key != body._wanted and Time.get_ticks_msec() < limit:
		await process_frame
	await process_frame


func _all_quiet() -> void:
	var limit := Time.get_ticks_msec() + 15000
	while (AvatarModel._building or not AvatarModel._waiting.is_empty()) and Time.get_ticks_msec() < limit:
		await process_frame
	for i in 3:
		await process_frame


func _mesh(root_node: Node, its_name: String) -> MeshInstance3D:
	return root_node.find_child(its_name, true, false) as MeshInstance3D


## Os pontos que os triângulos desta malha usam.
func _points(mesh: Mesh) -> PackedVector3Array:
	var points := PackedVector3Array()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		for corner: int in arrays[Mesh.ARRAY_INDEX]:
			points.append(arrays[Mesh.ARRAY_VERTEX][corner])
	return points


func _check_shapes() -> void:
	print("== as quatro formas ==")
	for body: String in ["man", "woman"]:
		for shape in 4:
			var wrong: Array[String] = []
			var said := ""
			for height: int in [1, 41]:
				# Cada forma com um calçado e uma roupa diferentes, sem cabelo, para medir até o alto.
				var spec := _person(body, [shape + 1, height, 0, 0, 0, 0, 0, 0, 0, 0, 10, shape * 2 + 1, shape + 2, 1])
				var person := await _new_body(spec)
				var skeleton := person.get_skeleton()
				var low := INF
				var high := -INF
				for part: String in ["Face", "Skin", "Cloth"]:
					for point in _points(_mesh(person, part).mesh):
						low = minf(low, point.y)
						high = maxf(high, point.y)
				var scale := skeleton.global_basis.get_scale().y
				var ground := person.to_local(skeleton.global_transform * Vector3(0.0, low, 0.0)).y
				var top := (high - low) * scale
				said += " %.3f m, sola em %.4f;" % [top, ground]
				if absf(ground) > 0.004:
					wrong.append("o pé está a %.4f do chão" % ground)
				if absf(top - AvatarSpec.height_of(height)) > 0.02 or not is_equal_approx(person.height, AvatarSpec.height_of(height)):
					wrong.append("%.3f m em vez de %.2f" % [top, AvatarSpec.height_of(height)])
				person.free()
			_check("%s, forma %d:%s %s" % [body, shape + 1, said, wrong], wrong.is_empty())
	await _all_quiet()

	var full := await _built(_person("woman", [3, 41, 9, 21, 1, 21, 1, 21, 1, 8, 9, 5, 5, 4]))
	var node := full.scene.instantiate()
	_check("cinco malhas, a de longe com dois desenhos", node.find_children("*", "MeshInstance3D", true, false).size() == 5
			and _mesh(node, "Far").mesh.get_surface_count() == 2)
	var bad: Array[String] = []
	var far_corners := 0
	for instance: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var is_far := instance.name == &"Far"
		if instance.visibility_range_begin != (AvatarBuilder.FAR_FROM if is_far else 0.0) \
				or instance.visibility_range_end != (0.0 if is_far else AvatarBuilder.FAR_FROM) or instance.custom_aabb != AvatarBuilder.ROOM:
			bad.append("%s troca noutro lugar" % instance.name)
		for surface in instance.mesh.get_surface_count():
			var arrays := instance.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if is_far:
				far_corners += points.size()
			for i in points.size():
				var sum := weights[i * 4] + weights[i * 4 + 1] + weights[i * 4 + 2] + weights[i * 4 + 3]
				if not points[i].is_finite() or not AvatarBuilder.ROOM.has_point(points[i]) or absf(sum - 1.0) > 0.01:
					bad.append("%s ponto %d" % [instance.name, i])
					break
	_check("todo ponto no lugar e preso aos ossos, e as cinco trocam juntas %s" % [bad], bad.is_empty())
	_check("a de longe é leve (%d pontos)" % far_corners, far_corners < 16000)
	node.free()


## O mais baixo e o mais alto: a mão chega à maçaneta e ao botão do elevador, os pés ficam no chão,
## e quem senta fica com o quadril no colchão e a mão acima da coxa. Os pontos são os que o
## Clássico alcança parado. A pose se lê no skeleton_updated: depois dele, a Godot a desfaz.
func _check_heights() -> void:
	print("== do mais baixo ao mais alto ==")
	for row: Array in [["woman", 1, 2], ["woman", 1, 4], ["man", 41, 1], ["man", 41, 4]]:
		var body := await _new_body(_person(row[0], [row[2], row[1]]))
		body.set_process(false)
		body.set_detail(AvatarBody.Detail.SIMPLE)
		body.settle()
		var gaps: Array[String] = []
		var worst := 0.0
		for spot: Vector3 in [Vector3(-0.2, 1.05, 0.3), Vector3(-0.15, 1.25, 0.35)]:
			var point := Node3D.new()
			point.position = spot
			root.add_child(point)
			body.reach(point)
			for i in 60:
				body.move(Vector3.ZERO, true)
				body.advance(1.0 / 60.0)
			await process_frame
			worst = maxf(worst, body._hand.get_gap())
			gaps.append("%.1f cm" % (body._hand.get_gap() * 100.0))
			body._hand.release()
			for i in 60:
				body.advance(1.0 / 60.0)
			point.free()
		var seen: Dictionary[StringName, float] = {}
		body.get_skeleton().skeleton_updated.connect(func() -> void:
			for bone: StringName in [AvatarClips.LEFT_TOE_TIP, AvatarClips.HIPS, AvatarClips.LEFT_HAND, AvatarClips.LEFT_UPPER_LEG, AvatarClips.LEFT_LOWER_LEG]:
				seen[bone] = _place(body, bone).y)
		body.advance(1.0 / 60.0)
		await process_frame
		var toes := seen[AvatarClips.LEFT_TOE_TIP]
		body.set_rest(1.0, 0.45)
		for i in 3:
			body.advance(1.0 / 60.0)
			await process_frame
		var hips := seen[AvatarClips.HIPS]
		var hand := seen[AvatarClips.LEFT_HAND]
		var thigh := (seen[AvatarClips.LEFT_UPPER_LEG] + seen[AvatarClips.LEFT_LOWER_LEG]) / 2.0
		_check("%s de %.2f m, forma %d: a mão a %s do ponto, a ponta do pé em %.3f, o quadril sentado em %.2f, a mão %.2f acima da coxa" % [
				row[0], body.height, row[2], " e ".join(gaps), toes, hips, hand - thigh],
				worst < 0.04 and absf(toes) < 0.05 and absf(hips - 0.6) < 0.02 and hand > thigh + 0.06)
		body.free()


func _place(body: AvatarBody, bone: StringName) -> Vector3:
	var skeleton := body.get_skeleton()
	return body.to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)


## Quem monta do outro lado da rede chega aos mesmos números, ponto a ponto.
func _check_same_person() -> void:
	print("== os dois lados da rede ==")
	var spec := _person("man", [4, 33, 6, 21, 1, 5, 16, 2, 19, 6, 2, 6, 4, 2])
	var here := await _built(spec)
	var there := await _built(AvatarSpec.from_dict(Protocol.parse(Protocol.hello("1234", spec.to_dict()))["avatar"]))
	var a := here.scene.instantiate()
	var b := there.scene.instantiate()
	var same := true
	for part: String in ["Face", "Skin", "Cloth", "Hair", "Far"]:
		var one := _mesh(a, part).mesh
		var two := _mesh(b, part).mesh
		same = same and one != two and one.get_surface_count() == two.get_surface_count()
		for surface in one.get_surface_count():
			same = same and one.surface_get_arrays(surface) == two.surface_get_arrays(surface)
	_check("a mesma receita dá o mesmo corpo", same and here.key == there.key)
	var other := await _built(_person("man", [4, 33, 6, 20, 1, 5, 16, 2, 19, 6, 2, 6, 4, 2]))
	var c := other.scene.instantiate()
	_check("e um controle diferente, outro", _mesh(c, "Face").mesh.surface_get_arrays(0) != _mesh(a, "Face").mesh.surface_get_arrays(0))
	for node: Node in [a, b, c]:
		node.free()


func _check_shared() -> void:
	print("== o que se divide ==")
	var red := _person("man", [1, 26, 1, 0, 0, 0, 0, 0, 0, 1, 1, 2])
	red.outfit_color = Color.RED
	var blue := _copy(red)
	blue.outfit_color = Color.BLUE
	var first := await _new_body(red)
	var second := AvatarBody.new()
	second.spec = blue
	root.add_child(second)
	_check("a segunda pessoa igual nasce pronta, com a mesma malha", second._shown.key == first._shown.key
			and _mesh(second, "Cloth").mesh == _mesh(first, "Cloth").mesh and _mesh(second, "Far").mesh == _mesh(first, "Far").mesh)
	var tone := func(body: AvatarBody) -> Color:
		return (_mesh(body, "Cloth").get_surface_override_material(0) as ShaderMaterial).get_shader_parameter("tone")
	_check("cada uma com a sua cor", tone.call(first) == Color.RED and tone.call(second) == Color.BLUE)
	var mesh_before := _mesh(second, "Cloth").mesh
	blue.outfit_color = Color.GREEN
	second.apply_spec(blue)
	_check("trocar de cor é na hora, sem montar", not second.is_loading() and tone.call(second) == Color.GREEN
			and _mesh(second, "Cloth").mesh == mesh_before and tone.call(first) == Color.RED)
	var tall := _copy(red)
	tall.set_part("height", 41)
	var third := await _new_body(tall)
	var paint := func(body: AvatarBody) -> Texture2D:
		return (_mesh(body, "Cloth").get_surface_override_material(0) as ShaderMaterial).get_shader_parameter("paint")
	_check("outra pessoa com a mesma roupa usa a mesma pintura", _mesh(third, "Cloth").mesh != mesh_before
			and paint.call(third) != null and paint.call(third) == paint.call(first))
	var watched: Array[WeakRef] = [weakref(mesh_before), weakref(_mesh(third, "Far").mesh), weakref(paint.call(first)),
			weakref(_mesh(first, "Cloth").get_surface_override_material(0))]
	var mold := AvatarParts.shared().mold
	_check("em uso, o molde está na memória", ResourceLoader.has_cached(mold))
	mesh_before = null
	for body: AvatarBody in [first, second, third]:
		body.free()
	await _all_quiet()
	_check("sem ninguém, a memória volta", watched.all(func(each: WeakRef) -> bool: return each.get_ref() == null) and not ResourceLoader.has_cached(mold))


# --- Trocar e sair no meio -----------------------------------------------------------------------

func _check_ten_swaps() -> void:
	print("== dez trocas seguidas ==")
	var body := await _new_body(_person("woman", []))
	body.set_shadow_twin_layers(1)
	var nodes := body.find_children("*", "", true, false).size()
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var shown: Array[String] = []
	body.model_changed.connect(func() -> void: shown.append(body._shown.key))
	var before := body._shown.key
	var longest := 0
	var stayed := true
	for i in 10:
		var spec := _person("woman", [1 + i % 4, 1 + i, 7 + i % 6, 0, 0, 0, 0, 0, 0, 1, 1 + i % 9, 1 + i % 8])
		body.apply_spec(spec)
		longest = maxi(longest, AvatarModel._waiting.size())
		stayed = stayed and body._shown.key == before and body.get_meshes()[0].is_visible_in_tree()
		for frame in i % 3:
			await process_frame
	_check("o corpo de antes fica até o novo chegar", stayed)
	await _arrive(body)
	await _all_quiet()
	_check("só a última aparece (%d troca), e a fila não cresce (%d)" % [shown.size(), longest], shown == [body._wanted] and longest <= 2)
	_check("nenhum nó sobra", body.find_children("*", "", true, false).size() == nodes and body.get_child_count() == 1
			and Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) <= orphans)
	body.free()


func _check_leaving() -> void:
	print("== sair no meio ==")
	var body := await _new_body(_person("man", []))
	for frames: int in [0, 1, 3, 8]:
		body.apply_spec(_person("man", [2, 1 + frames]))
		for i in frames:
			await process_frame
		root.remove_child(body)
		await _all_quiet()
		root.add_child(body)
		await _arrive(body)
		_check("fora da árvore %d quadros depois: troca ao voltar" % frames, body._shown.key == body._wanted)
	body.free()
	for frames: int in [0, 1, 3, 8]:
		var gone := AvatarBody.new()
		gone.spec = _person("man", [3, 1 + frames])
		root.add_child(gone)
		for i in frames:
			await process_frame
		gone.free()
	await _all_quiet()
	_check("apagado no meio, ninguém fica esperando", AvatarModel._waiting.is_empty() and not AvatarModel._building and AvatarModel._broken.is_empty())
	# Voltar à mesma pessoa que se acabou de largar.
	var back := await _new_body(_person("man", []))
	var wanted := _person("man", [4, 2])
	back.apply_spec(wanted)
	await process_frame
	back.apply_spec(_person("man", []))
	await process_frame
	await process_frame
	back.apply_spec(wanted)
	await _arrive(back)
	_check("largar e voltar a querer a mesma: ela chega", back._shown.key == AvatarModel.key_of(wanted))
	back.free()


func _check_real_close() -> void:
	print("== fechar o hub no meio da montagem ==")
	var pids: Dictionary[String, int] = {}
	for moment: String in ["carga", "contas", "malhas", "x"]:
		pids[moment] = OS.create_process(OS.get_executable_path(), ["--headless", "--log-file", _close_log(moment),
				"--path", ProjectSettings.globalize_path("res://"), "-s", "res://tests/check_avatar_builder.gd", "--", CLOSE_FLAG, moment])
	var start := Time.get_ticks_msec()
	for moment in pids:
		while OS.is_process_running(pids[moment]) and Time.get_ticks_msec() - start < 40000:
			await create_timer(0.1).timeout
		var stuck := OS.is_process_running(pids[moment])
		if stuck:
			OS.kill(pids[moment])
			await create_timer(0.5).timeout
		var text := FileAccess.get_file_as_string(_close_log(moment))
		_check("fechar %s: sai sozinho, com código 0" % ("pelo X da janela, nas contas" if moment == "x" else "na fase \"%s\"" % moment), not stuck
				and OS.get_process_exit_code(pids[moment]) == 0 and text.contains("NO MEIO") and not text.contains("SCRIPT ERROR"))
		DirAccess.remove_absolute(_close_log(moment))


func _close_log(moment: String) -> String:
	return ProjectSettings.globalize_path("user://montado_%s.log" % moment)


func _close_for_real(moment: String) -> void:
	await process_frame
	var body := AvatarBody.new()
	body.spec = _person("woman", [4, 41, 12, 21, 1, 21, 1, 21, 1, 8, 9, 5, 5, 4])
	root.add_child(body)
	# Pela fase, e não pelo relógio: enquanto as contas correm, e só aí, a montagem ouve o fim da árvore.
	var counting := func() -> bool: return root.tree_exiting.get_connections().any(
			func(link: Dictionary) -> bool: return (link["callable"] as Callable).get_method() == &"_leave")
	if moment != "carga":
		while not counting.call():
			await process_frame
	if moment == "malhas":
		while counting.call():
			await process_frame
	print("JÁ ACABOU" if body._shown.key == body._wanted else "NO MEIO")
	if moment == "x":
		root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	else:
		quit()


# --- A 1ª pessoa, o rosto e o acabamento ---------------------------------------------------------

func _check_first_person() -> void:
	print("== sem a cabeça ==")
	var body := await _new_body(_person("woman", [4, 14, 12, 0, 0, 0, 0, 0, 0, 1, 7, 1, 1, 2]))
	body.set_shadow_twin_layers(1)
	var whole: Array[Mesh] = []
	for mesh in body.get_meshes():
		whole.append(mesh.mesh)
	body.set_head_hidden(true)
	var skeleton := body.get_skeleton()
	var neck := skeleton.get_bone_global_rest(skeleton.find_bone(AvatarClips.NECK)).origin.y
	var head := [skeleton.find_bone(AvatarClips.NECK), skeleton.find_bone(AvatarClips.HEAD)]
	var follows := false
	var high := -INF
	var drawn: Array[String] = []
	for mesh in body.get_meshes():
		if mesh.mesh.get_surface_count() == 0:
			continue
		drawn.append(mesh.name)
		for bind in mesh.skin.get_bind_count():
			follows = follows or mesh.skin.get_bind_bone(bind) in head
		if mesh.name == &"Skin":
			for point in _points(mesh.mesh):
				high = maxf(high, point.y)
	_check("só o corpo e a roupa %s, e nada segue o pescoço" % [drawn], drawn == ["Skin", "Cloth"] and not follows)
	_check("a pele acaba no pescoço (%.3f, e ele em %.3f)" % [high, neck], high < neck + 0.06 and high > neck - 0.12)
	var edge := _open_edges(_mesh(body, "Skin").mesh)
	_check("o pescoço tem tampo, encostado na pele em toda a volta (%d soltas)" % edge, edge == 0)
	var twins := true
	for i in body._meshes.size():
		twins = twins and body._shadow_twins[i].mesh == body._meshes[i].mesh and body._shadow_twins[i].skin == body._meshes[i].skin
	_check("a cópia da sombra vai junto", twins and body._shadow_twins.size() == 5)
	body.set_head_hidden(false)
	var back := true
	for i in whole.size():
		back = back and body.get_meshes()[i].mesh == whole[i]
	_check("a cabeça volta", back)
	body.free()


## Quantas beiras do tampo não encostam na pele. Os triângulos dele são os últimos da malha; a
## beira é o lado que só um deles tem.
func _open_edges(mesh: Mesh) -> int:
	var points := _points(mesh)
	var first := points.size() - (load(AvatarParts.shared().mold) as AvatarMold).neck_cap.size()
	var lid: Dictionary[String, int] = {}
	var skin: Dictionary[String, bool] = {}
	for i in range(0, points.size(), 3):
		for k in 3:
			var ends := [str(points[i + k].snappedf(0.0001)), str(points[i + (k + 1) % 3].snappedf(0.0001))]
			ends.sort()
			if i >= first:
				lid[" ".join(ends)] = lid.get(" ".join(ends), 0) + 1
			else:
				skin[" ".join(ends)] = true
	var rim := lid.keys().filter(func(edge: String) -> bool: return lid[edge] == 1)
	return rim.filter(func(edge: String) -> bool: return not skin.has(edge)).size() if rim.size() > 8 else -1


func _check_face_and_finish() -> void:
	print("== o rosto e o acabamento ==")
	var body := await _new_body(_person("man", [1, 26, 1, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2]))
	var face := _mesh(body, "Face")
	var moves: Array[bool] = []
	for shape in AvatarBuilder.LIVE:
		var index := face.find_blend_shape_by_name(shape)
		var still: PackedVector3Array = face.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var moved: PackedVector3Array = (face.mesh as ArrayMesh).surface_get_blend_shape_arrays(0)[index][Mesh.ARRAY_VERTEX] if index >= 0 else still
		var most := 0.0
		for i in still.size():
			most = maxf(most, minf(moved[i].distance_to(still[i]), moved[i].length()))
		moves.append(most > 0.002 and most < 0.05)
	_check("piscar e falar mexem a malha %s" % [moves], moves == [true, true, true])
	var warm := root.find_children("AvatarBuilderWarmUp*", "", false, false)
	_check("os shaders são preparados uma vez só, escondidos", warm.size() == 1 and not (warm[0] as Node3D).visible and warm[0].get_child_count() == 10)
	_check("o rosto é o AvatarFace de todos", body._face != null and body._face._shapes.get("blink", []).size() == 2 and body._face._shapes.get("a", []).size() == 1)
	var bare: Array[String] = []
	for finish in range(1, 5):
		var spec := _copy(body.spec)
		spec.finish = finish
		body.apply_spec(spec)
		for mesh in body.get_meshes():
			for surface in mesh.mesh.get_surface_count():
				var piece: StringName = mesh.mesh.surface_get_material(surface).get_meta(AvatarBuilder.PIECE)
				var worn := mesh.get_surface_override_material(surface) as ShaderMaterial
				var plain: bool = piece in [&"teeth", &"tongue", &"lashes", &"cornea"]
				if worn == null or (worn.shader == (mesh.mesh.surface_get_material(surface) as ShaderMaterial).shader) != plain:
					bare.append("%d em %s" % [finish, piece])
	_check("os quatro acabamentos vestem todas as partes %s" % [bare], bare.is_empty())
	var none := _copy(body.spec)
	none.finish = 0
	none.skin_color = Color("8d5524")
	body.apply_spec(none)
	var skin := _mesh(body, "Skin").get_surface_override_material(0) as ShaderMaterial
	var far := _mesh(body, "Far").get_surface_override_material(0) as ShaderMaterial
	_check("e sem acabamento voltam as cores, de perto e de longe", skin.get_shader_parameter("tone") == Color("8d5524")
			and far.get_shader_parameter("skin_tone") == Color("8d5524"))
	body.free()


## UMA PEÇA QUE NÃO ABRE, de cada tipo: a pessoa aparece com a padrão daquele campo. Se nem a padrão
## abre, ou a peça é de todo rosto, aparece o Clássico. Nunca cai.
func _check_broken_pieces() -> void:
	print("== a peça que não abre ==")
	var catalogue := AvatarParts.shared()
	# O arquivo estragado: o começo de uma peça de verdade.
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var torn := FOLDER + "/estragada.res"
	var whole := FileAccess.get_file_as_bytes(catalogue.find("hair", 7).mesh)
	FileAccess.open(torn, FileAccess.WRITE).store_buffer(whole.slice(0, 900))
	# Tipo, número, o campo que quebra, e a malha em que se vê.
	var rows: Array[Array] = [["face", 8, "paint", "Face"], ["hair", 7, "mesh", "Hair"], ["eyebrows", 5, "mesh", "Face"],
			["outfit", 5, "mesh", "Cloth"], ["outfit", 5, "relief", "Cloth"], ["shoes", 4, "mesh", "Cloth"], ["hat", 4, "mesh", "Hair"]]
	for row in rows:
		for path: String in ["res://nao_existe.res", torn]:
			var piece := catalogue.find(row[0], row[1])
			var good: String = piece.get(row[2])
			var spec := _person("woman", [])
			var plain := await _new_body(_person("woman", []))
			spec.set_part(row[0], row[1])
			piece.set(row[2], path)
			var body := await _new_body(spec)
			piece.set(row[2], good)
			var part: String = row[3]
			_check("%s sem %s (%s): aparece com a padrão" % [row[0], row[2], path.get_file()], body._shown.key == AvatarModel.key_of(spec)
					and not body._shown.uses_palette and _points(_mesh(body, part).mesh) == _points(_mesh(plain, part).mesh))
			body.free()
			plain.free()
			await _all_quiet()
	var eyes := catalogue.options("face_part", "woman")[0]
	var jacket := catalogue.find("outfit", 1)
	for row: Array in [["o molde (as formas)", catalogue, "mold"], ["os olhos", eyes, "mesh"], ["a roupa padrão", jacket, "mesh"]]:
		var good: String = row[1].get(row[2])
		row[1].set(row[2], "res://nao_existe.res")
		var body := await _new_body(_person("woman", [2, 20, 9]))
		row[1].set(row[2], good)
		_check("sem %s: o Clássico, com as cores dele" % row[0], body._shown.uses_palette and body._model.visible
				and body.get_meshes()[0].material_override == body.get_palette() and not body.is_loading())
		body.apply_spec(_person("woman", [2, 21, 9]))
		await _arrive(body)
		_check("e a próxima receita boa monta", not body._shown.uses_palette)
		body.free()
		AvatarModel._broken.clear()
		await _all_quiet()
	DirAccess.remove_absolute(torn)


## A VISITA QUE CHEGA E SAI, e o holograma. Sem janela não há foto: aqui se confere quem se desenha
## primeiro. Quem marca a frente vem antes de tudo, e o que é opaco, antes dos fios.
func _check_see_through() -> void:
	print("== transparente e em holograma ==")
	var spec := _person("woman", [1, 14, 8, 0, 0, 0, 0, 0, 0, 1, 7, 2, 1, 4])
	var body := await _new_body(spec)
	body.set_process(false)
	body.set_detail(AvatarBody.Detail.SIMPLE)
	body.settle()
	var overlays := func() -> Array: return body.get_meshes().map(func(m: MeshInstance3D) -> Material: return m.material_overlay)
	body.advance(0.02)
	_check("opaca, ela não tem nada a mais", overlays.call().all(func(m: Material) -> bool: return m == null))
	for mesh in body.get_meshes():
		mesh.transparency = 0.5
	body.advance(0.02)
	var front: Material = overlays.call()[0]
	_check("transparente, as cinco malhas marcam a frente", front != null and overlays.call().all(func(m: Material) -> bool: return m == front))
	var wrong: Array[String] = []
	for mesh in body.get_meshes():
		for surface in mesh.mesh.get_surface_count():
			var worn := mesh.get_surface_override_material(surface)
			var piece: StringName = mesh.mesh.surface_get_material(surface).get_meta(AvatarBuilder.PIECE)
			var is_strand: bool = piece in [&"hair", &"far_hair", &"eyebrows", &"lashes", &"cornea"]
			if front == null or front.render_priority >= worn.render_priority or worn.render_priority != (0 if is_strand else -1):
				wrong.append(piece)
	_check("antes de tudo a frente, depois o opaco, depois os fios %s" % [wrong], wrong.is_empty())
	for mesh in body.get_meshes():
		mesh.transparency = 0.0
	body.advance(0.02)
	_check("e, ao chegar de vez, ela some", overlays.call().all(func(m: Material) -> bool: return m == null))
	# O corte do hair.gdshader: um triângulo inteiro acima dele não se vê nunca.
	var hidden := 0
	for part: String in ["Hair", "Far"]:
		var mesh := _mesh(body, part).mesh
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var list: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if arrays[Mesh.ARRAY_TEX_UV2] == null:
				continue
			for i in range(0, list.size(), 3):
				hidden += int(range(3).all(func(k: int) -> bool: return arrays[Mesh.ARRAY_TEX_UV2][list[i + k]].x > 0.0045))
	_check("o cabelo que o chapéu esconde não está na malha (%d triângulos)" % hidden, hidden == 0)
	body.free()
	var ghost := AvatarBody.new()
	ghost.spec = spec
	ghost.overlay_material = ShaderMaterial.new()
	root.add_child(ghost)
	await _arrive(ghost)
	_check("o holograma se desenha por cima do cabelo", ghost.get_meshes().all(func(m: MeshInstance3D) -> bool:
			return m.material_overlay == ghost.overlay_material) and ghost.overlay_material.render_priority > 0)
	ghost.free()


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
