extends SceneTree
## Teste dos personagens da galeria (Fase 25.3). Em cada um dos 16:
##   - os ossos do hub existem, o quadril fica no centro, a altura é a do catálogo e a sola toca
##     o chão;
##   - os triângulos, as imagens e os materiais ficam no limite, e o material é comum;
##   - o TETO DA PINTURA: a parte mais clara reflete no máximo 55%;
##   - o rosto tem as formas que o catálogo diz, e só elas, e cada uma mexe em algo;
##   - a malha SEM CABEÇA existe, e nenhum triângulo dela segue o pescoço nem o que vem dele (é o
##     que evita o cone na primeira pessoa);
##   - o retrato, a ficha da licença e o tamanho da pasta importada.
## E no corpo (AvatarBody): esconder a cabeça troca a malha, por qualquer caminho.

const FOLDER := "res://assets/models/avatar/personagens/"
## Os ids são contrato de rede e de dado salvo: esta lista só cresce.
const IDS: Array[String] = ["astronauta", "astronacho", "cooltiger", "botbunny", "goodknight", "urbantv", "mushroomfairy",
		"yetidude", "meganthefox", "cyberpal", "sportmecha", "ghostpumpking", "cutesaurus", "chillpenguin", "avocado", "skelly"]
const NO_BLINK: Array[String] = ["astronauta", "urbantv", "mushroomfairy", "cyberpal", "chillpenguin", "skelly"]
## Quem tem o remendo da gola (COM_REMENDO, no tools/blender/avatar_vrm.py).
const PATCHED: Array[String] = ["astronauta", "chillpenguin", "cooltiger", "cutesaurus", "cyberpal", "meganthefox", "yetidude"]
const MAX_TRIANGLES := 30000
const MAX_IMAGE := 1024
const MAX_MATERIALS := 2
const MAX_FOLDER_MB := 42.0
const CONFIG := "user://config.cfg"
const PAINT_CEILING := 0.55
const PORTRAIT := Vector2i(256, 320)

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var ids: Array[String] = []
	for character in AvatarGallery.shared().characters:
		ids.append(character.id)
	_check("o Clássico primeiro, e os 16 personagens na ordem", ids == (["human"] as Array[String]) + IDS)
	var licenses := FileAccess.get_file_as_string(FOLDER + "LICENSE.txt")
	for character in AvatarGallery.shared().characters:
		print("== %s (%s) ==" % [character.display_name, character.id])
		_check_portrait(character)
		if character.id != AvatarSpec.CLASSIC:
			_check("a ficha da licença", licenses.contains(character.id + ".glb") and character.license.begins_with("CC0"))
			_check_model(character)
	_check_folder()
	await _check_head()

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


# --- O arquivo de cada um --------------------------------------------------------------------

func _check_portrait(character: AvatarCharacter) -> void:
	var portrait := load(character.portrait) as Texture2D if ResourceLoader.exists(character.portrait) else null
	if portrait == null:
		_check("o retrato existe", false)
		return
	var image := portrait.get_image()
	var drawn := image.get_used_rect()
	_check("o retrato: 256 x 320, com fundo transparente e o corpo no meio", Vector2i(portrait.get_size()) == PORTRAIT
			and image.get_pixel(2, 2).a < 0.05 and drawn.size.x > 80 and drawn.size.y > 180
			and image.get_pixel(PORTRAIT.x / 2, 200).a > 0.9)  # o peito: mais abaixo há pernas abertas


func _check_model(character: AvatarCharacter) -> void:
	var scene := (load(character.model) as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	var skeleton := scene.find_children("*", "Skeleton3D")[0] as Skeleton3D
	var missing: Array[StringName] = []
	for bone in AvatarClips.BONES + ([AvatarClips.HEAD_TOP, AvatarClips.LEFT_TOE_TIP, &"RightToe_End"] as Array[StringName]):
		if skeleton.find_bone(bone) < 0:
			missing.append(bone)
	_check("os ossos do hub %s" % str(missing), missing.is_empty())
	if not missing.is_empty():
		scene.free()
		return
	var parts := scene.find_children("*", "MeshInstance3D")
	_check("duas malhas, a inteira e a sem cabeça", parts.size() == 2 and scene.find_child(AvatarModel.HEADLESS_NODE) != null)
	if parts.size() != 2 or scene.find_child(AvatarModel.HEADLESS_NODE) == null:
		scene.free()
		return
	var cut := scene.find_child(AvatarModel.HEADLESS_NODE) as MeshInstance3D
	var whole := (parts[0] if parts[1] == cut else parts[1]) as MeshInstance3D
	_check_springs(character, skeleton)
	_check_place(character, skeleton, whole)
	_check_budget(whole)
	var brightest := _brightest(whole.mesh)
	_check("o teto da pintura (%.2f)" % brightest, brightest <= PAINT_CEILING + 0.015)
	_check_face(character, whole.mesh)
	var all := _triangles(whole.mesh)
	var left := _triangles(cut.mesh)
	var least := 0.25 if character.id == "avocado" else 0.4  # do abacate ficam só os braços e as pernas
	_check("a malha sem cabeça tem corpo (%d de %d triângulos)" % [left, all], left > all * least and left < all)
	_check("nenhum triângulo dela segue o pescoço ou a cabeça, e na inteira sim",
			_neck_triangles(cut, skeleton) == 0 and _neck_triangles(whole, skeleton) > 0)
	var one_sided := true
	for i in cut.mesh.get_surface_count():
		one_sided = one_sided and (cut.mesh.surface_get_material(i) as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_BACK
	if character.id in PATCHED:
		_check_patch(cut, skeleton)
	_check("ela só desenha o lado de fora, e não tem rosto", one_sided and cut.mesh.get_blend_shape_count() == 0)
	scene.free()


## O balanço (25.19): só estes têm, e as correntes todas servem ao esqueleto deles.
func _check_springs(character: AvatarCharacter, skeleton: Skeleton3D) -> void:
	var swaying := {"cooltiger": 1, "meganthefox": 1, "cutesaurus": 1, "yetidude": 1, "goodknight": 1, "botbunny": 2}
	var chains: Array = character.springs.get("chains", [])
	var usable := AvatarSway.new()
	_check("o que balança: %d corrente(s)" % chains.size(), chains.size() == swaying.get(character.id, 0) and usable._pick(skeleton, chains).size() == chains.size())
	usable.free()


## O remendo que fecha a gola: existe, olha para cima e segue só os ossos do peito.
func _check_patch(cut: MeshInstance3D, skeleton: Skeleton3D) -> void:
	var others: Array[String] = []
	var points := 0
	var up := 0
	for surface in cut.mesh.get_surface_count():
		if cut.mesh.surface_get_material(surface).resource_name != "Remendo":
			continue
		var arrays := cut.mesh.surface_get_arrays(surface)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			points += 1
			up += int(normal.y > 0.0)
		for i in bones.size():
			var bone := cut.skin.get_bind_name(bones[i])
			if weights[i] > 0.0 and not bone in [&"Chest", &"UpperChest"] and not String(bone) in others:
				others.append(String(bone))
	_check("o remendo da gola só segue o peito %s" % str(others), points > 0 and up > points * 0.9 and others.is_empty())


## O meio do que a piscada mexe, na altura do modelo (0 = ele não pisca).
func _blink_height(character: AvatarCharacter, whole: MeshInstance3D) -> float:
	var mesh := whole.mesh as ArrayMesh
	var low := INF
	var high := -INF
	for shape: String in character.face_shapes.get("blink", []):
		var index := whole.find_blend_shape_by_name(shape)
		for surface in mesh.get_surface_count():
			var from: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			var to: PackedVector3Array = mesh.surface_get_blend_shape_arrays(surface)[index][Mesh.ARRAY_VERTEX]
			for i in from.size():
				var moved := to[i] if mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE else to[i] - from[i]
				if moved.length() > 0.002:
					low = minf(low, from[i].y)
					high = maxf(high, from[i].y)
	return (low + high) / 2.0 if low < high else 0.0


## No tamanho do hub: o corpo de verdade, na pose de descanso.
func _check_place(character: AvatarCharacter, skeleton: Skeleton3D, whole: MeshInstance3D) -> void:
	_check("a altura do catálogo (%.2f m)" % character.height,
			character.height >= AvatarGallery.MIN_HEIGHT and character.height <= AvatarGallery.MAX_HEIGHT)
	var top := skeleton.get_bone_global_rest(skeleton.find_bone(AvatarClips.HEAD_TOP)).origin
	var lids := _blink_height(character, whole) * character.height / top.y * AvatarModel.STANDING
	_check("os olhos (%.2f m), onde ele pisca (%.2f)" % [character.eyes, lids], character.eyes > character.height * 0.5
			and character.eyes < character.height and (lids == 0.0 or absf(character.eyes - lids) < 0.06))
	var hips := skeleton.get_bone_global_rest(skeleton.find_bone(AvatarClips.HIPS)).origin
	var grow := character.height / top.y
	var box := whole.mesh.get_aabb()
	_check("a sola toca o chão (%.1f cm), e o alto é o da malha" % (box.position.y * grow * 100.0),
			absf(box.position.y * grow) < 0.01 and absf(box.end.y - top.y) * grow < 0.01)
	for side: StringName in [AvatarClips.LEFT_TOE_TIP, &"RightToe_End"]:
		var tip := skeleton.get_bone_global_rest(skeleton.find_bone(side)).origin
		_check("  %s no chão e à frente" % side, absf(tip.y * grow) < 0.03 and tip.z > hips.z)
	_check("o quadril no centro (%.1f cm)" % (Vector2(hips.x, hips.z).length() * grow * 100.0), Vector2(hips.x, hips.z).length() * grow < 0.01)


func _check_budget(whole: MeshInstance3D) -> void:
	var triangles := _triangles(whole.mesh)
	_check("%d triângulos e %d materiais" % [triangles, whole.mesh.get_surface_count()], triangles <= MAX_TRIANGLES
			and whole.mesh.get_surface_count() <= MAX_MATERIALS)
	var plain := true
	var images := true
	for i in whole.mesh.get_surface_count():
		var material := whole.mesh.surface_get_material(i) as StandardMaterial3D
		plain = plain and material != null and not material.emission_enabled and material.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL \
				and (material.metallic < 0.01 or material.metallic_texture != null)
		for texture: Texture2D in [material.albedo_texture, material.normal_texture, material.metallic_texture, material.roughness_texture]:
			if texture != null:
				var image := texture.get_image()
				images = images and maxi(image.get_width(), image.get_height()) <= MAX_IMAGE and image.has_mipmaps() and image.is_compressed()
	_check("material comum, sem brilho próprio, com metal só onde a imagem diz", plain)
	_check("as imagens: até 1024 px, comprimidas e com mipmaps", images)


func _check_face(character: AvatarCharacter, mesh: Mesh) -> void:
	var in_mesh: Array[String] = []
	for i in mesh.get_blend_shape_count():
		in_mesh.append(String((mesh as ArrayMesh).get_blend_shape_name(i)))
	var in_catalog: Array[String] = []
	for expression in character.face_shapes:
		in_catalog.append_array(Array(character.face_shapes[expression]))
	in_mesh.sort()
	in_catalog.sort()
	_check("o rosto é o do catálogo %s" % str(in_mesh), in_mesh == in_catalog)
	_check("  pisca: %s" % ("não" if character.id in NO_BLINK else "sim"), character.face_shapes.has("blink") != (character.id in NO_BLINK))
	var still: Array[String] = []
	for shape in mesh.get_blend_shape_count():
		var moves := false
		for surface in mesh.get_surface_count():
			var base: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			var moved: PackedVector3Array = mesh.surface_get_blend_shape_arrays(surface)[shape][Mesh.ARRAY_VERTEX]
			# A Godot guarda a diferença (relativo) ou a posição final (normalizado).
			var relative := (mesh as ArrayMesh).blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
			for i in base.size():
				if (moved[i] if relative else moved[i] - base[i]).length() > 0.002:
					moves = true
					break
		if not moves:
			still.append(String((mesh as ArrayMesh).get_blend_shape_name(shape)))
	_check("  toda forma mexe em algo %s" % str(still), still.is_empty())


func _check_folder() -> void:
	print("== a pasta ==")
	var bytes := 0
	var files := 0
	for folder: String in [FOLDER, FOLDER + "retratos/"]:
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with(".import"):
				continue
			var config := ConfigFile.new()
			config.load(folder + file)
			files += 1
			for made: String in config.get_value("deps", "dest_files", []):
				bytes += FileAccess.get_file_as_bytes(made).size()
	_check("a pasta importada cabe em 42 MB (%.1f MB, %d arquivos)" % [bytes / 1048576.0, files],
			files >= IDS.size() * 3 and bytes > 0 and bytes / 1048576.0 <= MAX_FOLDER_MB)


# --- A cabeça no corpo -----------------------------------------------------------------------

func _check_head() -> void:
	print("== a cabeça escondida ==")
	var keepers: Array[PackedScene] = []  # na memória, a troca é na hora
	for id: String in ["avocado", "astronauta"]:
		keepers.append(load(AvatarGallery.shared().find(id).model))
	var body := AvatarBody.new()
	body.spec = _spec("avocado")
	root.add_child(body)
	await _arrive(body, "avocado")
	var whole := body.get_meshes()[0].mesh
	_check("nasce inteiro, com uma malha só na árvore", _neck_triangles(body.get_meshes()[0], body.get_skeleton()) > 0
			and body.find_children("*", "MeshInstance3D", true, false).size() == 1)
	body.set_head_hidden(true)
	_check("esconder tira a cabeça da malha", _is_cut(body))
	body.apply_spec(_spec("astronauta"))
	await _arrive(body, "astronauta")
	_check("trocar de personagem com a cabeça escondida", _is_cut(body))
	body.set_shadow_twin_layers(1)
	_check("a sombra à parte é a do mesmo corpo", body.get_shadow_twins()[0].mesh == body.get_meshes()[0].mesh)
	body.apply_spec(_spec("avocado"))
	await _arrive(body, "avocado")
	_check("a troca com a sombra à parte", _is_cut(body) and body.get_shadow_twins().size() == 1
			and body.get_shadow_twins()[0].mesh == body.get_meshes()[0].mesh)
	body.set_head_hidden(false)
	_check("mostrar devolve a malha inteira, na sombra também", body.get_meshes()[0].mesh == whole and body.get_shadow_twins()[0].mesh == whole)
	body.apply_spec(_spec(AvatarSpec.CLASSIC))
	var classic := body.get_meshes()[0].mesh
	body.set_head_hidden(true)
	_check("o Clássico fica com a malha dele", body.get_meshes()[0].mesh == classic)
	body.free()

	# O jogador: só o corpo de primeira pessoa perde a cabeça.
	var avatars := root.get_node("Avatars")
	var original: AvatarSpec = avatars.get_mine()
	var backup := FileAccess.get_file_as_string(CONFIG)
	avatars.set_mine(_spec("avocado"))
	var player: Node3D = load("res://player/player_avatar.gd").new()
	root.add_child(player)
	await _arrive(player.get_first_person_body(), "avocado")
	await _arrive(player.get_full_body(), "avocado")
	var full: AvatarBody = player.get_full_body()
	_check("o jogador: a primeira pessoa sem cabeça", _is_cut(player.get_first_person_body()))
	_check("o espelho e a sombra com cabeça", _neck_triangles(full.get_meshes()[0], full.get_skeleton()) > 0
			and full.get_shadow_twins()[0].mesh == full.get_meshes()[0].mesh)
	player.free()
	avatars.set_mine(original)
	FileAccess.open(CONFIG, FileAccess.WRITE).store_string(backup)
	_check("o config.cfg voltou", FileAccess.get_file_as_string(CONFIG) == backup)


func _spec(id: String) -> AvatarSpec:
	var spec := AvatarSpec.new()
	spec.body = id
	return spec


func _arrive(body: AvatarBody, id: String) -> void:
	for i in 600:
		if body._shown.key == id:
			return
		await process_frame
	_check("\"%s\" chegou" % id, false)


func _is_cut(body: AvatarBody) -> bool:
	return body.is_head_hidden() and _triangles(body.get_meshes()[0].mesh) > 0 \
			and _neck_triangles(body.get_meshes()[0], body.get_skeleton()) == 0


# --- As contas -------------------------------------------------------------------------------

func _triangles(mesh: Mesh) -> int:
	var count := 0
	for i in mesh.get_surface_count():
		count += (mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return count


## Quantos triângulos têm um ponto que segue o pescoço, ou qualquer osso que venha dele.
func _neck_triangles(instance: MeshInstance3D, skeleton: Skeleton3D) -> int:
	var above: Array[int] = [skeleton.find_bone(AvatarClips.NECK)]
	for bone in above:  # a lista cresce enquanto é lida: os filhos entram no fim
		above.append_array(skeleton.get_bone_children(bone))
	var binds: Dictionary[int, bool] = {}
	for i in instance.skin.get_bind_count():
		var named := instance.skin.get_bind_name(i)
		var bone := skeleton.find_bone(named) if not named.is_empty() else instance.skin.get_bind_bone(i)
		if bone in above:
			binds[i] = true
	var count := 0
	for surface in instance.mesh.get_surface_count():
		var arrays := instance.mesh.surface_get_arrays(surface)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var per_point := bones.size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var follows := PackedByteArray()
		follows.resize(bones.size() / per_point)
		for i in bones.size():
			if weights[i] > 0.0 and binds.has(bones[i]):
				follows[i / per_point] = 1
		for i in range(0, indices.size(), 3):
			count += int(follows[indices[i]] + follows[indices[i + 1]] + follows[indices[i + 2]] > 0)
	return count


## Quanto reflete a parte mais clara: o valor que 98% da área não passa (a conta do conversor).
func _brightest(mesh: Mesh) -> float:
	var lights: Array[Vector2] = []  # a luz e a área de cada triângulo
	var total := 0.0
	for surface in mesh.get_surface_count():
		var material := mesh.surface_get_material(surface) as BaseMaterial3D
		if material.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]:
			continue
		var image: Image = null
		if material.albedo_texture != null:
			image = material.albedo_texture.get_image()
			image.decompress()
		var factor := material.albedo_color.srgb_to_linear()
		var arrays := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, indices.size(), 3):
			var a := indices[i]
			var b := indices[i + 1]
			var c := indices[i + 2]
			var area := (points[b] - points[a]).cross(points[c] - points[a]).length()
			var color := factor
			if image != null:
				var uv := (uvs[a] + uvs[b] + uvs[c]) / 3.0
				color *= image.get_pixel(int(fposmod(uv.x, 1.0) * (image.get_width() - 1)),
						int(fposmod(uv.y, 1.0) * (image.get_height() - 1))).srgb_to_linear()
			lights.append(Vector2(color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722, area))
			total += area
	lights.sort()
	var seen := 0.0
	for light in lights:
		seen += light.y
		if seen >= total * 0.98:
			return light.x
	return 0.0


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
