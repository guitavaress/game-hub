extends SceneTree
## Teste do leitor de VRM (Fase 25.17). Todo arquivo é feito aqui, em memória: um boneco de caixas,
## em VRM 0.x e 1.0, e as versões estragadas dele.
##   - o bom vira um corpo do hub: ossos, altura, sola no chão, de frente, rosto, teto da pintura,
##     malha sem cabeça, balanço, e veste um AvatarBody de verdade;
##   - o mesmo corpo escrito de outro jeito (intercalado, sparse, pesos em bytes) dá a mesma malha;
##   - cada arquivo ruim é recusado com o seu motivo, pelo inspect() e pelo load_model();
##   - cada limite: no ponto passa, um a mais não;
##   - o que o arquivo escreve não vira nome de nó, nem texto sem corte;
##   - fechar o hub no meio da carga (numa segunda Godot) fecha mesmo, em vários momentos dela;
##   - duzentos estragos sorteados (sempre os mesmos): nenhum monta um corpo com número quebrado.

const FILE := "user://check_vrm.vrm"
## A segunda Godot: abre o FILE e fecha tantos ms depois ("x" = pelo X da janela).
const CLOSE_FLAG := "--fechar"
const PAINT_CEILING := 0.55
## Cada osso: o nome no VRM 1.0, o pai, e onde fica (m), de frente para +Z.
const BODY: Array[Array] = [
	["hips", "", Vector3(0.0, 0.95, 0.0)], ["spine", "hips", Vector3(0.0, 1.05, 0.0)], ["chest", "spine", Vector3(0.0, 1.2, 0.0)],
	["neck", "chest", Vector3(0.0, 1.45, 0.0)], ["head", "neck", Vector3(0.0, 1.55, 0.0)],
	["leftShoulder", "chest", Vector3(0.05, 1.4, 0.0)], ["leftUpperArm", "leftShoulder", Vector3(0.18, 1.4, 0.0)],
	["leftLowerArm", "leftUpperArm", Vector3(0.45, 1.4, 0.0)], ["leftHand", "leftLowerArm", Vector3(0.7, 1.4, 0.0)],
	["leftThumbMetacarpal", "leftHand", Vector3(0.73, 1.4, 0.03)], ["leftThumbProximal", "leftThumbMetacarpal", Vector3(0.76, 1.4, 0.05)],
	["rightShoulder", "chest", Vector3(-0.05, 1.4, 0.0)], ["rightUpperArm", "rightShoulder", Vector3(-0.18, 1.4, 0.0)],
	["rightLowerArm", "rightUpperArm", Vector3(-0.45, 1.4, 0.0)], ["rightHand", "rightLowerArm", Vector3(-0.7, 1.4, 0.0)],
	["leftUpperLeg", "hips", Vector3(0.1, 0.9, 0.0)], ["leftLowerLeg", "leftUpperLeg", Vector3(0.1, 0.5, 0.0)],
	["leftFoot", "leftLowerLeg", Vector3(0.1, 0.1, 0.0)],
	["rightUpperLeg", "hips", Vector3(-0.1, 0.9, 0.0)], ["rightLowerLeg", "rightUpperLeg", Vector3(-0.1, 0.5, 0.0)],
	["rightFoot", "rightLowerLeg", Vector3(-0.1, 0.1, 0.0)],
]
## A caixa da cabeça vai até aqui: é a altura do boneco.
const TOP := 1.75
const OLD_THUMBS: Dictionary[String, String] = {"leftThumbMetacarpal": "leftThumbProximal", "leftThumbProximal": "leftThumbIntermediate"}
const FLOAT := 5126
## Um JPG progressivo de 16 x 16, cinza, e quantas passadas ele tem (a Godot só grava dos comuns).
const SCANS := 6
const SCANS_JPG := "/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDABALDA4MChAODQ4SERATGCgaGBYWGDEjJR0oOjM9PDkzODdASFxOQERXRTc4UG1RV19iZ2hnPk1xeXBkeFxlZ2P/wgALCAAQABABAREA/8QAFAABAAAAAAAAAAAAAAAAAAAAAP/aAAgBAQAAAAEP/8QAFBABAAAAAAAAAAAAAAAAAAAAIP/aAAgBAQABBQIf/8QAFBABAAAAAAAAAAAAAAAAAAAAIP/aAAgBAQAGPwIf/8QAFBABAAAAAAAAAAAAAAAAAAAAIP/aAAgBAQABPyEf/9oACAEBAAAAEA//xAAUEAEAAAAAAAAAAAAAAAAAAAAg/9oACAEBAAE/EB//2Q=="

var failures := 0


## Um arquivo em construção: o JSON e a parte binária.
class Draft:
	var json: Dictionary
	var bin := PackedByteArray()

	func view(bytes: PackedByteArray, stride: int = 0) -> int:
		while bin.size() % 4 != 0:
			bin.append(0)
		var made := {"buffer": 0, "byteOffset": bin.size(), "byteLength": bytes.size()}
		if stride > 0:
			made["byteStride"] = stride
		json.bufferViews.append(made)
		bin.append_array(bytes)
		return json.bufferViews.size() - 1

	func numbers(bytes: PackedByteArray, component: int, kind: String, count: int) -> int:
		json.accessors.append({"bufferView": view(bytes), "componentType": component, "type": kind, "count": count})
		return json.accessors.size() - 1

	## Uma lista só de zeros, que não ocupa lugar no arquivo.
	func zeros(component: int, kind: String, count: int) -> int:
		json.accessors.append({"componentType": component, "type": kind, "count": count})
		return json.accessors.size() - 1

	func glb() -> PackedByteArray:
		json["buffers"] = json.get("buffers", [{"byteLength": bin.size()}])
		return VrmDraft.pack(JSON.stringify(json).to_utf8_buffer(), bin)


class VrmDraft:
	static func pack(text: PackedByteArray, bin: PackedByteArray) -> PackedByteArray:
		while text.size() % 4 != 0:
			text.append(32)
		var file := "glTF".to_ascii_buffer()
		file.append_array(PackedInt32Array([2, 28 + text.size() + bin.size(), text.size()]).to_byte_array())
		file.append_array("JSON".to_ascii_buffer())
		file.append_array(text)
		file.append_array(PackedInt32Array([bin.size(), 0x004E4942]).to_byte_array())
		file.append_array(bin)
		return file


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == CLOSE_FLAG:
		await _close_for_real(args[1])
		return
	for v1: bool in [false, true]:
		await _check_good(v1)
	await _check_same_body()
	await _check_details()
	await _check_header()
	await _check_bad()
	await _check_limits()
	await _check_real_close()
	await _check_damage()
	DirAccess.remove_absolute(FILE)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


# --- O boneco --------------------------------------------------------------------------------

## O boneco de caixas. O 0.x olha para -Z e tem os nomes de osso dele.
func _doll(v1: bool = false, grow: float = 1.0) -> Draft:
	var d := Draft.new()
	d.json = {"asset": {"version": "2.0"}, "nodes": [], "bufferViews": [], "accessors": [], "scene": 0}
	var side := 1.0 if v1 else -1.0
	var place := func(p: Vector3) -> Vector3: return Vector3(p.x * side, p.y, p.z * side) * grow
	var index: Dictionary[String, int] = {}
	var at: Dictionary[String, Vector3] = {"": Vector3.ZERO}
	for bone in BODY:
		var node: int = d.json.nodes.size()
		index[bone[0]] = node
		at[bone[0]] = place.call(bone[2])
		var step: Vector3 = at[bone[0]] - at[bone[1]]
		d.json.nodes.append({"name": "../../osso %d" % node, "translation": [step.x, step.y, step.z]})
		if bone[1] != "":
			d.json.nodes[index[bone[1]]].get_or_add("children", []).append(node)
	# O cabelo: dois ossos sem nome humanoide, que vêm da cabeça.
	for i in 2:
		var node: int = d.json.nodes.size()
		d.json.nodes.append({"name": "cabelo", "translation": [0.0, 0.1 * grow, -0.05 * side * grow]})
		d.json.nodes[index["head"] if i == 0 else node - 1].get_or_add("children", []).append(node)

	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var joints := PackedByteArray()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	var blink := PackedVector3Array()
	var talk := PackedVector3Array()
	for i in BODY.size():
		var name: String = BODY[i][0]
		var middle: Vector3 = BODY[i][2]
		var half := Vector3(0.04, 0.04, 0.04)
		if name == "head":
			half = Vector3(0.1, 0.1, 0.1)
			middle.y = TOP - 0.1
		elif name.ends_with("Foot"):
			half = Vector3(0.05, 0.05, 0.12)
			middle += Vector3(0.0, -0.05, 0.05)
		_box(place.call(middle), half * grow, points, normals, uvs, indices)
		for k in 24:
			joints.append_array([i, 0, 0, 0])
			weights.append_array([1.0, 0.0, 0.0, 0.0])
			blink.append(Vector3(0.0, -0.03, 0.0) * grow if name == "head" else Vector3.ZERO)
			talk.append(Vector3(0.0, 0.0, 0.04 * side) * grow if name == "head" else Vector3.ZERO)

	var count := points.size()
	var attributes := {"POSITION": d.numbers(points.to_byte_array(), FLOAT, "VEC3", count), "NORMAL": d.numbers(normals.to_byte_array(), FLOAT, "VEC3", count),
			"TEXCOORD_0": d.numbers(uvs.to_byte_array(), FLOAT, "VEC2", count), "JOINTS_0": d.numbers(joints, 5121, "VEC4", count),
			"WEIGHTS_0": d.numbers(weights.to_byte_array(), FLOAT, "VEC4", count)}
	var targets := [{"POSITION": d.numbers(blink.to_byte_array(), FLOAT, "VEC3", count)}, {"POSITION": d.numbers(talk.to_byte_array(), FLOAT, "VEC3", count)}]
	# Duas partes que dividem os mesmos pontos, como os programas de avatar escrevem.
	var split := 36 * 5
	d.json["meshes"] = [{"name": "/root/Malha", "primitives": [
		{"attributes": attributes, "targets": targets, "material": 0, "indices": d.numbers(indices.slice(0, split).to_byte_array(), 5125, "SCALAR", split)},
		{"attributes": attributes, "targets": targets, "material": 1, "indices": d.numbers(indices.slice(split).to_byte_array(), 5125, "SCALAR", indices.size() - split)},
	]}]
	var inverse := PackedFloat32Array()
	for bone in BODY:
		var p := -at[bone[0]]
		inverse.append_array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, p.x, p.y, p.z, 1])
	d.json["skins"] = [{"joints": range(BODY.size()), "inverseBindMatrices": d.numbers(inverse.to_byte_array(), FLOAT, "MAT4", BODY.size())}]
	d.json.nodes.append({"mesh": 0, "skin": 0, "name": "corpo"})
	d.json["scenes"] = [{"nodes": [0, d.json.nodes.size() - 1]}]
	var white := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	d.json["images"] = [{"bufferView": d.view(white.save_png_to_buffer()), "mimeType": "image/png"}]
	d.json["textures"] = [{"source": 0}]
	d.json["materials"] = [{"name": "res://a.tres", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}}},
			{"pbrMetallicRoughness": {"baseColorFactor": [0.9, 0.2, 0.2, 1.0]}, "doubleSided": true}]
	if v1:
		_say_v1(d, index)
	else:
		_say_v0(d, index)
	return d


func _say_v0(d: Draft, index: Dictionary[String, int]) -> void:
	var bones := []
	for bone in BODY:
		bones.append({"bone": OLD_THUMBS.get(bone[0], bone[0]), "node": index[bone[0]]})
	d.json["extensions"] = {"VRM": {"meta": {"title": "Boneco", "author": "Ninguém", "licenseName": "CC0"}, "humanoid": {"humanBones": bones},
		"blendShapeMaster": {"blendShapeGroups": [
			{"name": "Blink", "presetName": "blink", "binds": [{"mesh": 0, "index": 0, "weight": 100}]},
			{"name": "A", "presetName": "a", "binds": [{"mesh": 0, "index": 1, "weight": 50}]},
			{"name": "O", "presetName": "o", "binds": []}]},
		"secondaryAnimation": {"boneGroups": [{"stiffiness": 2.0, "gravityPower": 0.5, "gravityDir": {"x": 0, "y": -1, "z": 0}, "dragForce": 0.4,
				"hitRadius": 0.02, "bones": [BODY.size()], "colliderGroups": [0]}],
			"colliderGroups": [{"node": index["head"], "colliders": [{"offset": {"x": 0, "y": 0.1, "z": 0}, "radius": 0.1}]}]}}}


func _say_v1(d: Draft, index: Dictionary[String, int]) -> void:
	var bones := {}
	for bone in BODY:
		bones[bone[0]] = {"node": index[bone[0]]}
	var mesh_node: int = d.json.nodes.size() - 1
	d.json["extensions"] = {"VRMC_vrm": {"specVersion": "1.0", "meta": {"name": "Boneco", "authors": ["Ninguém"], "licenseUrl": "https://vrm.dev/licenses/1.0/"},
		"humanoid": {"humanBones": bones},
		"expressions": {"preset": {"blink": {"morphTargetBinds": [{"node": mesh_node, "index": 0, "weight": 1.0}]},
			"aa": {"morphTargetBinds": [{"node": mesh_node, "index": 1, "weight": 0.5}]}}}},
		"VRMC_springBone": {"specVersion": "1.0", "colliders": [{"node": index["head"], "shape": {"sphere": {"offset": [0, 0.1, 0], "radius": 0.1}}}],
			"colliderGroups": [{"colliders": [0]}], "springs": [{"colliderGroups": [0], "joints": [
				{"node": BODY.size(), "stiffness": 2.0, "gravityPower": 0.5, "dragForce": 0.4, "hitRadius": 0.02},
				{"node": BODY.size() + 1, "stiffness": 2.0, "gravityPower": 0.5, "dragForce": 0.4, "hitRadius": 0.02}]}]}}


## Uma caixa com os cantos girando como o glTF manda (contra o relógio, vista de fora).
func _box(middle: Vector3, half: Vector3, points: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array) -> void:
	for axis in 3:
		for way: float in [1.0, -1.0]:
			var out := Vector3.ZERO
			out[axis] = way
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := out.cross(u)
			var start := points.size()
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				points.append(middle + (out + u * corner.x + v * corner.y) * half)
				normals.append(out)
				uvs.append((corner + Vector2.ONE) / 2.0)
			indices.append_array([start, start + 1, start + 2, start, start + 2, start + 3])


# --- Ler -------------------------------------------------------------------------------------

func _write(bytes: PackedByteArray) -> void:
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _load(d: Draft) -> Dictionary:
	_write(d.glb())
	var seen := VrmReader.inspect(FILE)
	var made: Dictionary = await VrmReader.load_model(FILE)
	if seen.ok and made.ok:
		return made
	return {"ok": false, "code": "%s / %s" % [seen.code, made.code]}


## O inspect() e o load_model() recusam, os dois com este motivo, e a frase vem junto.
func _refuses(label: String, code: String, bytes: PackedByteArray) -> void:
	_write(bytes)
	var seen := VrmReader.inspect(FILE)
	var made: Dictionary = await VrmReader.load_model(FILE)
	_check("%s → %s" % [label, code] + ("" if seen.code == code and made.code == code else " (deu %s / %s)" % [seen.code, made.code]),
			not seen.ok and not made.ok and seen.code == code and made.code == code
			and seen.reason == VrmReader.REASONS[code] and not made.has("scene"))


## Estraga o boneco (o "change" recebe o rascunho) e espera a recusa.
func _bad(label: String, code: String, change: Callable, v1: bool = false) -> void:
	var d := _doll(v1)
	change.call(d)
	await _refuses(label, code, d.glb())


## O que só aparece ao ler os números: o inspect() deixa passar, e a montagem recusa.
func _bad_inside(label: String, code: String, change: Callable) -> void:
	var d := _doll()
	change.call(d)
	_write(d.glb())
	var made: Dictionary = await VrmReader.load_model(FILE)
	_check("%s → %s%s" % [label, code, "" if made.code == code else " (deu %s)" % made.code], not made.ok and made.code == code and not made.has("scene"))


func _model(made: Dictionary) -> AvatarModel:
	return AvatarModel.from_scene("trazido", made.scene, (made.character as AvatarCharacter).height)


func _skeleton(model: AvatarModel) -> Skeleton3D:
	return model.root.find_children("*", "Skeleton3D")[0] as Skeleton3D


func _rest(skeleton: Skeleton3D, bone: String) -> Transform3D:
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone))


# --- O arquivo bom ---------------------------------------------------------------------------

func _check_good(v1: bool) -> void:
	print("== um VRM %s bom ==" % ("1.0" if v1 else "0.x"))
	_write(_doll(v1).glb())
	var seen := VrmReader.inspect(FILE)
	_check("o inspect lê o nome, o autor e a licença", seen.ok and seen.name == "Boneco" and seen.author == "Ninguém"
			and seen.license == ("https://vrm.dev/licenses/1.0/" if v1 else "CC0") and seen.version == ("1.0" if v1 else "0.x"))
	_check("  e os números", seen.triangles == BODY.size() * 12 and seen.bones == BODY.size() + 2 and seen.materials == 2 and seen.images == 1)
	var made: Dictionary = await VrmReader.load_model(FILE)
	if not made.ok:
		_check("abre (deu %s)" % made.code, false)
		return
	var character: AvatarCharacter = made.character
	var model := _model(made)
	var skeleton := _skeleton(model)
	var missing: Array[StringName] = []
	for bone in AvatarClips.BONES + ([AvatarClips.HEAD_TOP, AvatarClips.LEFT_TOE_TIP, &"RightToe_End"] as Array[StringName]):
		if skeleton.find_bone(bone) < 0:
			missing.append(bone)
	_check("os ossos do hub, com os que faltavam %s" % str(missing), missing.is_empty())
	_check("o polegar com os nomes da Godot", skeleton.find_bone("LeftThumbMetacarpal") >= 0 and skeleton.find_bone("LeftThumbProximal") >= 0
			and _rest(skeleton, "LeftThumbMetacarpal").origin.x < _rest(skeleton, "LeftThumbProximal").origin.x)
	_check("a altura continua a dele (%.3f)" % character.height, is_equal_approx(character.height, TOP) and is_equal_approx(model.height, TOP))
	var box := model.whole.get_aabb()
	_check("a sola no chão e o alto na altura", absf(box.position.y) < 0.001 and absf(box.end.y - TOP) < 0.001)
	var hips := _rest(skeleton, "Hips").origin
	_check("o quadril no centro", absf(hips.x) < 0.001 and absf(hips.z) < 0.001 and absf(hips.y - 0.95) < 0.001)
	_check("de frente: a esquerda em +X e a ponta do pé em +Z", _rest(skeleton, "LeftUpperArm").origin.x > 0.1
			and _rest(skeleton, "LeftToe_End").origin.z > 0.1 and _rest(skeleton, "RightToe_End").origin.z > 0.1)
	_check_axes(skeleton)
	_check_skin(model, skeleton)
	_check_surface(model)
	_check_face(made, model)
	_check_names(model.root)
	_check_springs(made, skeleton)
	model.root.free()
	await _check_body(made)


## A ALTURA DOS OLHOS: a marca do autor (0.x e 1.0); sem ela, a piscada (a cabeça toda do boneco, com
## o meio em TOP - 0,1); sem as duas, um pouco acima do osso. Uma marca torta não recusa o avatar.
func _check_eyes() -> void:
	var bone := 1.55
	var blink := TOP - 0.1
	var no_blink := func(d: Draft) -> void: d.json.extensions.VRM.blendShapeMaster.blendShapeGroups.pop_front()
	for row: Array in [
			["a marca do 0.x", false, {"x": 0.0, "y": 0.07, "z": 0.1}, bone + 0.07],
			["a marca do 1.0", true, [0.0, 0.06, 0.1], bone + 0.06],
			["a marca em zero: a piscada", false, {"x": 0.0, "y": 0.0, "z": 0.0}, blink],
			["a marca fora da cabeça: a piscada", false, {"x": 0.0, "y": 9.0, "z": 0.0}, blink],
			["a marca com texto: a piscada", false, {"x": 0.0, "y": "alto", "z": 0.0}, blink],
			["a marca que não é uma lista: a piscada", true, "alto", blink],
			["a marca curta: a piscada", true, [0.1], blink],
			["sem marca nem piscada: acima do osso", false, null, lerpf(bone, TOP, 0.4)]]:
		var d := _doll(row[1])
		if row[1]:
			d.json.extensions.VRMC_vrm["lookAt"] = {"offsetFromHeadBone": row[2]}
		elif row[2] != null:
			d.json.extensions.VRM["firstPerson"] = {"firstPersonBoneOffset": row[2]}
		else:
			no_blink.call(d)
		var made := await _load(d)
		var eyes: float = made.character.eyes if made.ok else 0.0
		_check("os olhos, %s (%.3f)" % [row[0], eyes], absf(eyes - row[3] * AvatarModel.STANDING) < 0.002)


## Os eixos dos ossos são os de um personagem da galeria: é o que faz os clipes servirem.
func _check_axes(skeleton: Skeleton3D) -> void:
	var tiger := (load(AvatarGallery.shared().find("cooltiger").model) as PackedScene).instantiate()
	var its := tiger.find_children("*", "Skeleton3D")[0] as Skeleton3D
	var worst := 0.0
	for bone in AvatarClips.BONES:
		worst = maxf(worst, _rest(skeleton, bone).basis.get_rotation_quaternion().angle_to(_rest(its, bone).basis.get_rotation_quaternion()))
	_check("os eixos dos ossos são os dos personagens (%.4f rad)" % worst, worst < 0.01)
	tiger.free()


## Na pose de descanso, a pele deixa cada ponto onde ele está; e a malha sem cabeça não segue o pescoço.
func _check_skin(model: AvatarModel, skeleton: Skeleton3D) -> void:
	var skin := (model.root.find_child("Corpo") as MeshInstance3D).skin
	var still := skin.get_bind_count() == skeleton.get_bone_count()
	for i in skin.get_bind_count():
		still = still and (_rest(skeleton, skin.get_bind_name(i)) * skin.get_bind_pose(i)).is_equal_approx(Transform3D.IDENTITY)
	_check("a pele em repouso não mexe em nada", still)
	var head: Array[int] = [skeleton.find_bone("Neck")]
	for bone in head:
		head.append_array(skeleton.get_bone_children(bone))
	var whole := _count_following(model.whole, skin, skeleton, head)
	var cut := _count_following(model.headless, skin, skeleton, head)
	_check("a malha sem cabeça: %s triângulos na inteira, %s nela" % [whole, cut], whole == [BODY.size() * 12, 24] and cut == [(BODY.size() - 2) * 12, 0])


## [todos os triângulos, os que seguem algum destes ossos].
func _count_following(mesh: Mesh, skin: Skin, skeleton: Skeleton3D, bones: Array[int]) -> Array:
	var found := [0, 0]
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, indices.size(), 3):
			var follows := false
			for corner in 3:
				for k in 4:
					var slot := indices[i + corner] * 4 + k
					follows = follows or arrays[Mesh.ARRAY_WEIGHTS][slot] > 0.0 and skeleton.find_bone(skin.get_bind_name(arrays[Mesh.ARRAY_BONES][slot])) in bones
			found[0] += 1
			found[1] += int(follows)
	return found


## Os triângulos olham para fora, o material é comum e a parte mais clara fica no teto.
func _check_surface(model: AvatarModel) -> void:
	var outside := true
	var plain := true
	var brightest := 0.0
	for mesh: Mesh in [model.whole, model.headless]:
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i in range(0, indices.size(), 3):
				var a := points[indices[i]]
				var face := (points[indices[i + 2]] - a).cross(points[indices[i + 1]] - a)
				outside = outside and face.normalized().dot(arrays[Mesh.ARRAY_NORMAL][indices[i]]) > 0.99
			var material := mesh.surface_get_material(surface) as StandardMaterial3D
			plain = plain and material != null and material.metallic == 0.0 and not material.emission_enabled
			plain = plain and (mesh == model.whole or material.cull_mode == BaseMaterial3D.CULL_BACK)
			brightest = maxf(brightest, material.albedo_color.srgb_to_linear().get_luminance())
	_check("os triângulos olham para fora", outside)
	_check("material comum, e sem cabeça só o lado de fora", plain and model.whole.get_surface_count() == 2)
	_check("o teto da pintura (%.3f)" % brightest, absf(brightest - PAINT_CEILING) < 0.01)


func _check_face(made: Dictionary, model: AvatarModel) -> void:
	var shapes: Dictionary = (made.character as AvatarCharacter).face_shapes
	_check("o rosto pisca e fala, e o \"o\" vazio fica de fora %s" % str(shapes.keys()), shapes.size() == 2 and shapes.has("blink") and shapes.has("a"))
	var moved: Dictionary[String, Vector3] = {}
	for surface in model.whole.get_surface_count():
		var base: PackedVector3Array = model.whole.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		var all := model.whole.surface_get_blend_shape_arrays(surface)
		for shape in all.size():
			for i in base.size():
				var step: Vector3 = all[shape][Mesh.ARRAY_VERTEX][i] - base[i]
				if step.length() > moved.get_or_add(String((model.whole as ArrayMesh).get_blend_shape_name(shape)), Vector3.ZERO).length():
					moved[String((model.whole as ArrayMesh).get_blend_shape_name(shape))] = step
	_check("  para o lado certo, e a boca com metade da força %s" % str(moved), moved.size() == 2
			and moved["blink"].distance_to(Vector3(0.0, -0.03, 0.0)) < 0.001 and moved["a"].distance_to(Vector3(0.0, 0.0, 0.02)) < 0.001)


## Nenhum nome do arquivo ("../../osso", "/root/Malha", "res://a.tres") entrou no hub.
func _check_names(top: Node) -> void:
	var names: Array[String] = [top.name]
	for node in top.find_children("*", "", true, false):
		names.append(node.name)
	for i in _skeleton_in(top).get_bone_count():
		names.append(_skeleton_in(top).get_bone_name(i))
	var strange := names.filter(func(text: String) -> bool: return not text.is_valid_ascii_identifier())
	var known := names.filter(func(text: String) -> bool: return "osso" in text or "cabelo" in text or "Malha" in text)
	_check("nenhum nome do arquivo vira nome de nó ou de osso %s" % str(strange + known), strange.is_empty() and known.is_empty())


func _skeleton_in(top: Node) -> Skeleton3D:
	return top.find_children("*", "Skeleton3D")[0] as Skeleton3D


func _check_springs(made: Dictionary, skeleton: Skeleton3D) -> void:
	var springs: Dictionary = made.springs
	var ok: bool = springs.chains.size() == 1 and springs.colliders.size() == 1
	if ok:
		var chain: Dictionary = springs.chains[0]
		var ball: Dictionary = springs.colliders[0]
		var at := _rest(skeleton, ball.bone) * (ball.from as Vector3)
		ok = chain.bones.size() == 2 and skeleton.get_bone_parent(skeleton.find_bone(chain.bones[0])) == skeleton.find_bone("Head") \
				and skeleton.get_bone_parent(skeleton.find_bone(chain.bones[1])) == skeleton.find_bone(chain.bones[0]) \
				and chain.stiffness == PackedFloat32Array([2.0, 2.0]) and chain.gravity[0].is_equal_approx(Vector3(0.0, -0.5, 0.0)) \
				and is_equal_approx(chain.tip, VrmReader.V0_TIP if made.version == "0.x" else 0.0) \
				and chain.colliders == PackedInt32Array([0]) and ball.bone == &"Head" and at.distance_to(Vector3(0.0, 1.65, 0.0)) < 0.001 and is_equal_approx(ball.radius, 0.1)
	_check("o balanço: a corrente do cabelo e a bola da cabeça", ok)


## O teto de correntes e de juntas, num esqueleto cheio delas.
func _check_ceiling() -> void:
	for bones_each: int in [2, 5]:
		var skeleton := Skeleton3D.new()
		root.add_child(skeleton)
		var body := AvatarBody.new()
		root.add_child(body)
		var chains: Array[Dictionary] = []
		for i in 200:
			var chain := {"bones": [] as Array[StringName], "stiffness": PackedFloat32Array(), "drag": PackedFloat32Array(),
					"gravity": PackedVector3Array(), "radius": PackedFloat32Array(), "colliders": PackedInt32Array(), "tip": 0.0}
			for k in bones_each:
				var bone := skeleton.add_bone("c%d_%d" % [i, k])
				if k > 0:
					skeleton.set_bone_parent(bone, bone - 1)
				skeleton.set_bone_rest(bone, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)))
				chain.bones.append(StringName("c%d_%d" % [i, k]))
				chain.stiffness.append(1.0)
				chain.drag.append(0.4)
				chain.gravity.append(Vector3.ZERO)
				chain.radius.append(0.0)
			chains.append(chain)
		var sway := AvatarSway.new()
		skeleton.add_child(sway)
		sway.setup(body, skeleton, {"chains": chains, "colliders": []})
		var most := mini(AvatarSway.MAX_CHAINS, AvatarSway.MAX_JOINTS / bones_each)
		_check("200 correntes de %d ossos: valem as %d primeiras" % [bones_each, most], sway.get_setting_count() == most)
		body.free()
		skeleton.free()


## Num AvatarBody de verdade: veste, anda, esconde a cabeça e pisca, sem número quebrado.
func _check_body(made: Dictionary) -> void:
	var body := AvatarBody.new()
	root.add_child(body)
	body._wear(_model(made))
	_check("veste o corpo do hub, no tamanho dele", is_equal_approx(body.height, TOP) and body.get_skeleton().get_parent().get_parent().scale.is_equal_approx(Vector3.ONE))
	body.get_face().setup(body.get_meshes(), made.character)
	body.set_detail(AvatarBody.Detail.FULL)
	body.set_voice_level(1.0)
	for i in 30:
		body.move(Vector3(0.0, 0.0, 1.5), true)
		body.set_process(false)  # o tempo é só o daqui
		body.advance(1.0 / 60.0)
		await process_frame
	var sway := body.get_sway()
	_check("o cabelo do arquivo chega ao corpo, com a mola, o peso e a bola dele", sway != null and sway.active and sway.influence == 1.0
			and sway.get_setting_count() == 1 and sway.get_joint_count(0) == 2 and sway.get_collision_count(0) == 1
			and sway.is_end_bone_extended(0) == (made.version == "0.x") and is_equal_approx(sway.get_joint_stiffness(0, 0), 2.0)
			and is_equal_approx(sway.get_joint_drag(0, 0), 0.4) and is_equal_approx(sway.get_joint_gravity(0, 0), 0.5))
	var mesh := body.get_meshes()[0]
	_check("a boca abre com a voz", mesh.get_blend_shape_value(mesh.find_blend_shape_by_name("a")) > 0.3)
	var skeleton := body.get_skeleton()
	var fine := true
	for i in skeleton.get_bone_count():
		fine = fine and skeleton.get_bone_global_pose(i).is_finite()
	_check("anda com a pose inteira, e os braços descem", fine
			and skeleton.get_bone_global_pose(skeleton.find_bone("LeftHand")).origin.y < _rest(skeleton, "LeftHand").origin.y - 0.2)
	body.set_head_hidden(true)
	_check("esconder a cabeça troca a malha", mesh.mesh == body._shown.headless and mesh.mesh != null)
	body.free()


## O mesmo corpo, escrito de outro jeito, dá a mesma malha.
func _check_same_body() -> void:
	print("== o mesmo corpo escrito de outro jeito ==")
	var plain := _fingerprint(await _load(_doll()))
	var d := _doll()
	var attributes: Dictionary = d.json.meshes[0].primitives[0].attributes
	# Os pontos e as normais intercalados.
	var count: int = d.json.accessors[attributes.POSITION].count
	var points := _bytes_of(d, attributes.POSITION)
	var normals := _bytes_of(d, attributes.NORMAL)
	var mixed := PackedByteArray()
	for i in count:
		mixed.append_array(points.slice(i * 12, i * 12 + 12))
		mixed.append_array(normals.slice(i * 12, i * 12 + 12))
	var view := d.view(mixed, 24)
	d.json.accessors[attributes.POSITION].merge({"bufferView": view, "byteOffset": 0}, true)
	d.json.accessors[attributes.NORMAL].merge({"bufferView": view, "byteOffset": 12}, true)
	_check("intercalado (byteStride)", _fingerprint(await _load(d)) == plain)

	d = _doll()
	attributes = d.json.meshes[0].primitives[0].attributes
	var bytes := PackedByteArray()
	var shorts := PackedByteArray()
	for i in count:
		bytes.append_array([255, 0, 0, 0])
		shorts.append_array([d.bin[d.json.bufferViews[d.json.accessors[attributes.JOINTS_0].bufferView].byteOffset + i * 4], 0, 0, 0, 0, 0, 0, 0])
	attributes["WEIGHTS_0"] = d.numbers(bytes, 5121, "VEC4", count)
	attributes["JOINTS_0"] = d.numbers(shorts, 5123, "VEC4", count)
	d.json.accessors[attributes.WEIGHTS_0]["normalized"] = true
	_check("pesos em bytes e ossos de 16 bits", _fingerprint(await _load(d)) == plain)

	d = _doll()
	# O piscar só com os pontos que mexem (os 24 da cabeça).
	var head := PackedInt32Array(range(4 * 24, 5 * 24))
	var moves := PackedVector3Array()
	moves.resize(24)
	moves.fill(Vector3(0.0, -0.03, 0.0))
	var sparse := {"count": 24, "indices": {"bufferView": d.view(head.to_byte_array()), "componentType": 5125}, "values": {"bufferView": d.view(moves.to_byte_array())}}
	d.json.accessors[d.json.meshes[0].primitives[0].targets[0].POSITION] = {"componentType": FLOAT, "type": "VEC3", "count": count, "sparse": sparse}
	_check("o piscar em \"sparse\"", _fingerprint(await _load(d)) == plain)

	d = _doll()
	# A malha num nó ampliado e virado: quem manda é o esqueleto.
	d.json.nodes[-1].merge({"scale": [3, 3, 3], "rotation": [0, 1, 0, 0], "translation": [5, 5, 5]})
	_check("o lugar do nó da malha não conta", _fingerprint(await _load(d)) == plain)

	await _check_eyes()

	d = _doll(false, 0.01)
	var small := await _load(d)
	_check("um boneco de 1,75 cm cresce até o mínimo", small.ok and is_equal_approx(small.character.height, AvatarGallery.MIN_HEIGHT))
	var big := await _load(_doll(true, 10.0))
	_check("um de 17,5 m encolhe até o máximo", big.ok and is_equal_approx(big.character.height, AvatarGallery.MAX_HEIGHT))
	big = await _load(_doll(true, 100.0))
	_check("um feito em centímetros volta à altura dele", big.ok and is_equal_approx(big.character.height, TOP))


func _bytes_of(d: Draft, accessor: int) -> PackedByteArray:
	var view: Dictionary = d.json.bufferViews[d.json.accessors[accessor].bufferView]
	return d.bin.slice(view.byteOffset, view.byteOffset + view.byteLength)


## O que se compara: os pontos, os pesos e as formas, arredondados.
func _fingerprint(made: Dictionary) -> int:
	if not made.ok:
		return 0
	var model := _model(made)
	var seen := []
	for surface in model.whole.get_surface_count():
		var arrays := model.whole.surface_get_arrays(surface)
		seen.append([_rounded(arrays[Mesh.ARRAY_VERTEX]), _rounded(arrays[Mesh.ARRAY_NORMAL]), arrays[Mesh.ARRAY_BONES], arrays[Mesh.ARRAY_INDEX]])
		for shape: Array in model.whole.surface_get_blend_shape_arrays(surface):
			seen.append(_rounded(shape[Mesh.ARRAY_VERTEX]))
	model.root.free()
	return seen.hash()


func _rounded(points: PackedVector3Array) -> Array:
	return Array(points).map(func(p: Vector3) -> Vector3i: return Vector3i((p * 1000.0).round()))


## Quanto este material (de imagem branca, ou sem imagem) reflete e acende.
func _shine(material: StandardMaterial3D) -> float:
	var light := material.emission.srgb_to_linear().get_luminance() * material.emission_energy_multiplier if material.emission_enabled else 0.0
	return material.albedo_color.srgb_to_linear().get_luminance() + light


func _shines(made: Dictionary) -> Array[float]:
	var all: Array[float] = []
	if made.ok:
		var model := _model(made)
		for surface in model.whole.get_surface_count():
			all.append(_shine(model.whole.surface_get_material(surface) as StandardMaterial3D))
		model.root.free()
	return all


func _check_details() -> void:
	print("== os detalhes ==")
	var d := _doll(true)
	d.json.extensions.VRMC_vrm.meta.name = "Um\nnome\u202e\u061c\U0e0041 [b]" + "x".repeat(500)
	d.json.extensions.VRMC_vrm.meta.authors = [7]
	d.json.extensions.VRMC_vrm.meta.licenseUrl = {"a": 1}
	_write(d.glb())
	var seen := VrmReader.inspect(FILE)
	_check("o texto sai numa linha, cortado e limpo", seen.ok and seen.name.length() == 80 and seen.name.begins_with("Um nome")
			and not "\n" in seen.name and not "\u202e" in seen.name and not "\u061c" in seen.name and not "\U0e0041" in seen.name and seen.author == "" and seen.license == "")

	d = _doll(true)
	for bone: String in ["chest", "neck", "leftShoulder", "rightShoulder"]:
		d.json.extensions.VRMC_vrm.humanoid.humanBones.erase(bone)
	var made := await _load(d)
	var chain: Array[String] = []
	if made.ok:
		var model := _model(made)
		var skeleton := _skeleton(model)
		for start: String in ["Head", "LeftUpperArm"]:
			var bone := skeleton.find_bone(start)
			while bone >= 0:
				if SkeletonProfileHumanoid.new().find_bone(skeleton.get_bone_name(bone)) >= 0:
					chain.append(String(skeleton.get_bone_name(bone)))
				bone = skeleton.get_bone_parent(bone)
		model.root.free()
	_check("no 1.0, o peito, o pescoço e os ombros podem faltar: são criados %s" % str(chain), chain == (["Head", "Neck", "UpperChest", "Chest", "Spine", "Hips",
			"LeftUpperArm", "LeftShoulder", "UpperChest", "Chest", "Spine", "Hips"] as Array[String]))

	d = _doll(true)
	var preset: Dictionary = d.json.extensions.VRMC_vrm.expressions.preset
	preset["blinkLeft"] = preset.blink
	preset.erase("blink")
	preset.erase("aa")
	made = await _load(d)
	_check("sem o piscar dos dois olhos, valem os de um; sem boca, entra sem", made.ok and made.character.face_shapes.keys() == ["blink"])
	d = _doll()
	d.json.extensions.VRM.erase("blendShapeMaster")
	made = await _load(d)
	_check("sem rosto nenhum, entra e fica sem", made.ok and made.character.face_shapes.is_empty())

	d = _doll(true)
	d.json.materials[0].pbrMetallicRoughness.baseColorTexture["extensions"] = {"KHR_texture_transform": {"offset": [0.25, 0.5], "scale": [0.5, 0.25], "rotation": PI / 2.0}}
	d.json.materials[1].merge({"emissiveFactor": [0, 1, 0.5], "extensions": {"KHR_materials_emissive_strength": {"emissiveStrength": 9.0}}})
	made = await _load(d)
	var moved := false
	var glows := false
	if made.ok:
		var model := _model(made)
		# O canto (1, 0): encolhe para (0.5, 0), gira para (0, -0.5) e anda para (0.25, 0).
		for uv: Vector2 in model.whole.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]:
			moved = moved or uv.distance_to(Vector2(0.25, 0.0)) < 0.001
		var light := model.whole.surface_get_material(1) as StandardMaterial3D
		glows = light.emission_enabled and light.emission_energy_multiplier > 0.4 and light.emission.g > 0.99 and light.emission.r == 0.0
		glows = glows and _shine(light) < PAINT_CEILING + 0.01
		model.root.free()
	_check("a pintura deslocada (KHR_texture_transform)", moved)
	_check("a luz própria acende, dentro do teto da pintura", glows)

	d = _doll(true)
	d.json.materials[0]["alphaMode"] = "BLEND"
	made = await _load(d)
	_check("o transparente não se esconde atrás do opaco (%s)" % str(_shines(made)), made.ok and _shines(made).max() < PAINT_CEILING + 0.01)
	d = _doll(true)
	for material: Dictionary in d.json.materials:
		material.merge({"emissiveFactor": [1, 1, 1], "extensions": {"KHR_materials_emissive_strength": {"emissiveStrength": 9.0}}})
	made = await _load(d)
	_check("a luz soma com a pintura no mesmo teto (%s)" % str(_shines(made)), made.ok and _shines(made).max() < PAINT_CEILING + 0.01)

	d = _doll(true)
	# Um osso extra na mão, esticado para o lado, que copia o giro do braço.
	d.json.nodes[BODY.size()]["extensions"] = {"VRMC_node_constraint": {"constraint": {"rotation": {"source": 6, "weight": 1.0}}}}
	made = await _load(d)
	var turned := 0.0
	if made.ok:
		var model := _model(made)
		var skeleton := _skeleton(model)
		var bone := skeleton.find_bone("Extra_%d" % BODY.size())
		turned = skeleton.get_bone_pose_rotation(bone).angle_to(skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())
		model.root.free()
	_check("o osso que copia outro sai da pose esticada (%.2f rad)" % turned, turned > 0.5)

	d = _doll(true)
	d.json.extensions.VRMC_springBone.springs[0].joints[1].node = 999
	made = await _load(d)
	_check("um balanço estragado não impede o corpo", made.ok and made.springs.chains.is_empty() and made.springs.colliders.is_empty())

	d = _doll(true)
	# 256 correntes, cada uma com 256 grupos de 256 bolas.
	var balance: Dictionary = d.json.extensions.VRMC_springBone
	balance.colliders = range(256).map(func(_i: int) -> Dictionary: return balance.colliders[0])
	balance.colliderGroups = range(256).map(func(_i: int) -> Dictionary: return {"colliders": range(256)})
	balance.springs[0].colliderGroups = range(256)
	balance.springs = range(256).map(func(_i: int) -> Dictionary: return balance.springs[0])
	var start := Time.get_ticks_msec()
	made = await _load(d)
	_check("um balanço feito para dar trabalho acaba logo (%d ms)" % (Time.get_ticks_msec() - start),
			made.ok and made.springs.chains.size() == 256 and Time.get_ticks_msec() - start < 15000)

	var body := AvatarBody.new()
	root.add_child(body)
	body._wear(_model(made))
	_check("a mesma corrente 256 vezes: o corpo usa uma", body.get_sway() != null and body.get_sway().get_setting_count() == 1
			and body.get_sway().get_collision_count(0) <= AvatarSway.MAX_COLLIDERS)

	# Os números absurdos, que ainda são números: valem a ponta da faixa.
	for v1: bool in [false, true]:
		d = _doll(v1)
		var huge := {"stiffness": 900000.0, "stiffiness": 900000.0, "gravityPower": 900000.0, "dragForce": 0.0, "hitRadius": 900000.0}
		if v1:
			for joint: Dictionary in d.json.extensions.VRMC_springBone.springs[0].joints:
				joint.merge(huge, true)
			d.json.extensions.VRMC_springBone.colliders[0].shape = {"capsule": {"offset": [0, 900000, 0], "tail": [900000, 0, 0], "radius": 900000}}
		else:
			d.json.extensions.VRM.secondaryAnimation.boneGroups[0].merge(huge, true)
			d.json.extensions.VRM.secondaryAnimation.colliderGroups[0].colliders[0] = {"offset": {"x": 900000, "y": 0, "z": 0}, "radius": 900000}
		made = await _load(d)
		var hair: Dictionary = made.springs.chains[0]
		_check("o leitor já entrega na faixa", hair.stiffness[0] == AvatarSway.STIFFNESS_MAX and is_equal_approx(hair.gravity[0].length(), AvatarSway.GRAVITY_MAX)
				and is_equal_approx(hair.radius[0], AvatarSway.RADIUS_MAX) and is_equal_approx(hair.drag[0], AvatarSway.DRAG_MIN)
				and made.springs.colliders[0].radius == AvatarSway.COLLIDER_MAX)
		body._wear(_model(made))
		body.set_detail(AvatarBody.Detail.FULL)
		var fine := true
		body.set_process(false)
		for i in 60:
			body.position.x += 0.05
			body.advance(1.0 / 60.0)
			await process_frame
			for bone in body.get_skeleton().get_bone_count():
				fine = fine and body.get_skeleton().get_bone_global_pose(bone).is_finite()
		var sway := body.get_sway()
		var ball: SpringBoneCollision3D = sway.find_children("*", "SpringBoneCollision3D", false, false)[0]
		_check("%s: os números absurdos são cortados, e a pose segue inteira" % ("1.0" if v1 else "0.x"), fine
				and is_equal_approx(sway.get_joint_stiffness(0, 0), AvatarSway.STIFFNESS_MAX) and is_equal_approx(sway.get_joint_gravity(0, 0), AvatarSway.GRAVITY_MAX)
				and is_equal_approx(sway.get_joint_drag(0, 0), AvatarSway.DRAG_MIN) and is_equal_approx(sway.get_joint_radius(0, 0), AvatarSway.RADIUS_MAX)
				and ball.position_offset.length() <= AvatarSway.COLLIDER_FAR and float(ball.get(&"radius")) <= AvatarSway.COLLIDER_MAX)

	# No 0.x, o teto das bolas vale para todos os grupos juntos.
	for groups: int in [1, 2]:
		d = _doll()
		var animation: Dictionary = d.json.extensions.VRM.secondaryAnimation
		var balls := {"node": 4, "colliders": range(200).map(func(_i: int) -> Dictionary: return {"offset": {"x": 0, "y": 0, "z": 0}, "radius": 0.1})}
		animation.colliderGroups = range(groups).map(func(_i: int) -> Dictionary: return balls)
		made = await _load(d)
		_check("%d bolas em %d grupo(s): %s" % [groups * 200, groups, "ficam as primeiras" if groups == 1 else "o corpo entra sem balanço"],
				made.ok and made.springs.colliders.size() == (AvatarSway.MAX_COLLIDERS if groups == 1 else 0) and made.springs.chains.size() == (1 if groups == 1 else 0))

	# Uma bola num nó fora do corpo, com o lugar quebrado: ela sai, e a outra continua valendo.
	for v1: bool in [false, true]:
		d = _doll(v1)
		var far: int = d.json.nodes.size()
		for i in 12:
			d.json.nodes.append({"name": "longe", "scale": [900000, 900000, 900000], "translation": [900000, 0, 0]})
			if i > 0:
				d.json.nodes[-2]["children"] = [far + i]
		if v1:
			var springs: Dictionary = d.json.extensions.VRMC_springBone
			springs.colliders.push_front({"node": far + 11, "shape": {"sphere": {"offset": [0, 1, 0], "radius": 0.1}}})
			springs.colliderGroups = [{"colliders": [0, 1]}]
		else:
			var animation: Dictionary = d.json.extensions.VRM.secondaryAnimation
			animation.colliderGroups.push_front({"node": far + 11, "colliders": [{"offset": {"x": 0, "y": 1, "z": 0}, "radius": 0.1}]})
			animation.boneGroups[0].colliderGroups = [0, 1]
		made = await _load(d)
		_check("%s: a bola com o lugar quebrado sai, e a da cabeça fica" % ("1.0" if v1 else "0.x"), made.ok and made.springs.colliders.size() == 1
				and made.springs.colliders[0].bone == &"Head" and made.springs.chains[0].colliders == PackedInt32Array([0]))

	# Uma corrente que pega o corpo (do ombro à mão) não vira mola.
	d = _doll(true)
	d.json.extensions.VRMC_springBone.springs[0].joints = [{"node": 5}, {"node": 6}, {"node": 7}, {"node": 8}]
	made = await _load(d)
	body._wear(_model(made))
	_check("o braço numa corrente: o leitor a entrega, e o corpo não a usa", made.springs.chains.size() == 1 and body.get_sway() == null)
	body.free()
	_check_ceiling()

	# Fora da thread principal: a tela continua andando.
	d = _heavy(VrmReader.MAX_TRIANGLES)
	_write(d.glb())
	var frames := [0]
	var count := func() -> void: frames[0] += 1
	process_frame.connect(count)
	made = await VrmReader.load_model(FILE)
	process_frame.disconnect(count)
	_check("a leitura não para a tela (%d quadros durante)" % frames[0], made.ok and frames[0] > 5)


# --- Os arquivos ruins -----------------------------------------------------------------------

func _check_header() -> void:
	print("== o começo do arquivo ==")
	DirAccess.remove_absolute(FILE)
	_check("que não existe → abrir", VrmReader.inspect(FILE).code == "abrir" and (await VrmReader.load_model(FILE)).code == "abrir")
	var good := _doll().glb()
	await _refuses("vazio", "nao_vrm", PackedByteArray())
	await _refuses("um texto qualquer", "nao_vrm", "isto não é um avatar, é só um texto".to_utf8_buffer())
	await _refuses("só o cabeçalho", "cortado", good.slice(0, 12))
	await _refuses("cortado no meio", "cortado", good.slice(0, good.size() / 2))
	await _refuses("cortado no último byte", "cortado", good.slice(0, good.size() - 1))
	var version := good.duplicate()
	version.encode_u32(4, 1)
	await _refuses("glTF 1", "nao_vrm", version)
	var lying := good.duplicate()
	lying.encode_u32(12, 0x7FFFFFFF)
	await _refuses("um JSON que diz ter 2 GB", "cortado", lying)
	lying.encode_u32(12, good.size())
	await _refuses("um JSON maior que o arquivo", "cortado", lying)
	lying = good.duplicate()
	lying.encode_u32(20 + good.decode_u32(12), 0xFFFFFFF0)
	await _refuses("uma parte binária de 4 GB", "cortado", lying)
	await _refuses("um JSON que não fecha", "estragado", VrmDraft.pack('{"nodes": ['.to_utf8_buffer(), PackedByteArray()))
	await _refuses("um JSON que é uma lista", "estragado", VrmDraft.pack("[1, 2]".to_utf8_buffer(), PackedByteArray()))
	await _refuses("um JSON com cem mil níveis", "estragado", VrmDraft.pack(("[".repeat(100000) + "]".repeat(100000)).to_utf8_buffer(), PackedByteArray()))


func _check_bad() -> void:
	print("== os números e os endereços ==")
	await _bad("um glTF que não é VRM", "nao_vrm", func(d: Draft) -> void: d.json.erase("extensions"))
	await _bad("uma imagem noutro arquivo", "externo", func(d: Draft) -> void: d.json.images[0] = {"uri": "../../segredo.png"})
	await _bad("uma imagem na rede", "externo", func(d: Draft) -> void: d.json.images[0]["uri"] = "https://exemplo.invalid/a.png")
	await _bad("uma imagem em data:", "externo", func(d: Draft) -> void: d.json.images[0] = {"uri": "data:image/png;base64,AAAA"})
	await _bad("os números noutro arquivo", "externo", func(d: Draft) -> void: d.json["buffers"] = [{"byteLength": d.bin.size(), "uri": "a.bin"}])
	await _bad("dois buffers", "estragado", func(d: Draft) -> void: d.json["buffers"] = [{"byteLength": 4}, {"byteLength": 4}])
	await _bad("um buffer maior que o arquivo", "estragado", func(d: Draft) -> void: d.json["buffers"] = [{"byteLength": d.bin.size() + 1}])
	await _bad("uma compressão desconhecida", "recurso", func(d: Draft) -> void: d.json["extensionsRequired"] = ["KHR_draco_mesh_compression"])
	await _bad("uma vista fora do arquivo", "estragado", func(d: Draft) -> void: d.json.bufferViews[0].byteOffset = d.bin.size())
	await _bad("uma vista de tamanho negativo", "estragado", func(d: Draft) -> void: d.json.bufferViews[0].byteLength = -4)
	for count: Variant in [-1, 0, 1.5, 1e300, "24", 505, 4294967297.0]:
		await _bad("uma contagem de %s" % str(count), "estragado", func(d: Draft) -> void: d.json.accessors[0].count = count)
	await _bad("cem milhões de matrizes que não estão no arquivo", "estragado", func(d: Draft) -> void:
			d.json.skins[0].inverseBindMatrices = d.zeros(FLOAT, "MAT4", 100000000))
	await _bad("um accessor que passa do fim", "estragado", func(d: Draft) -> void: d.json.accessors[0]["byteOffset"] = 4)
	await _bad("um accessor em outra vista", "estragado", func(d: Draft) -> void: d.json.accessors[0].bufferView = 999)
	await _bad("um tipo que não existe", "estragado", func(d: Draft) -> void: d.json.accessors[0].componentType = 1)
	await _bad("um passo que não cabe", "estragado", func(d: Draft) -> void: d.json.bufferViews[0]["byteStride"] = 100000)
	await _bad("um passo menor que o ponto", "estragado", func(d: Draft) -> void: d.json.bufferViews[0]["byteStride"] = 4)
	await _bad("uma troca (sparse) fora do arquivo", "estragado", func(d: Draft) -> void:
			d.json.accessors[0]["sparse"] = {"count": 500, "indices": {"bufferView": 0, "byteOffset": 6000, "componentType": 5125}, "values": {"bufferView": 0}})
	await _bad("pontos e pesos em quantidades diferentes", "estragado", func(d: Draft) -> void: d.json.accessors[4].count = 100)
	await _bad("pontos que não são decimais", "estragado", func(d: Draft) -> void: d.json.meshes[0].primitives[0].attributes.POSITION = 3)
	await _bad("uma malha sem pontos", "estragado", func(d: Draft) -> void: d.json.meshes[0].primitives[0].attributes = {})
	await _bad("um material que não existe", "estragado", func(d: Draft) -> void: d.json.meshes[0].primitives[0].material = 2)
	for list: String in ["nodes", "meshes", "skins", "accessors", "bufferViews", "images", "textures", "materials"]:
		await _bad("um número no lugar de um item de %s" % list, "estragado", func(d: Draft) -> void: d.json[list][0] = 7)
		await _bad("um texto no lugar de %s" % list, "estragado", func(d: Draft) -> void: d.json[list] = "x")
	await _bad("um arquivo sem malha", "estragado", func(d: Draft) -> void: d.json.nodes[-1].erase("mesh"))
	await _bad("uma forma do rosto que não existe", "estragado", func(d: Draft) -> void:
			d.json.extensions.VRM.blendShapeMaster.blendShapeGroups[0].binds[0].index = 2)
	await _bad_inside("um triângulo com um ponto que não existe", "estragado", func(d: Draft) -> void:
			d.bin.encode_u32(d.json.bufferViews[d.json.accessors[d.json.meshes[0].primitives[0].indices].bufferView].byteOffset, 504))
	await _bad_inside("um triângulo com o ponto -1", "estragado", func(d: Draft) -> void:
			d.bin.encode_u32(d.json.bufferViews[d.json.accessors[d.json.meshes[0].primitives[0].indices].bufferView].byteOffset, 0xFFFFFFFF))
	await _bad_inside("um ponto preso a um osso que não existe", "estragado", func(d: Draft) -> void:
			d.bin[d.json.bufferViews[d.json.accessors[3].bufferView].byteOffset] = 200)
	await _bad_inside("um ponto que não é número", "medidas", func(d: Draft) -> void: d.bin.encode_float(0, NAN))
	await _bad_inside("um ponto no infinito", "medidas", func(d: Draft) -> void: d.bin.encode_float(0, INF))
	await _bad_inside("uma troca (sparse) num ponto que não existe", "estragado", func(d: Draft) -> void:
			d.json.accessors[0]["sparse"] = {"count": 1, "indices": {"bufferView": d.view(PackedInt32Array([504]).to_byte_array()), "componentType": 5125},
				"values": {"bufferView": 0}})

	print("== as imagens ==")
	await _bad("uma imagem que diz ter 60000 px", "imagem_grande", func(d: Draft) -> void:
			var at: int = d.json.bufferViews[-1].byteOffset
			d.bin[at + 18] = 0xEA
			d.bin[at + 19] = 0x60)
	await _bad("uma que não é PNG nem JPG", "imagem", func(d: Draft) -> void: d.bin[d.json.bufferViews[-1].byteOffset] = 0)
	await _bad("uma de zero pontos", "imagem", func(d: Draft) -> void: d.bin.encode_u32(d.json.bufferViews[-1].byteOffset + 16, 0))
	await _bad("uma cortada no cabeçalho", "imagem", func(d: Draft) -> void: d.json.bufferViews[-1].byteLength = 20)
	await _bad_inside("uma cortada no meio", "imagem", func(d: Draft) -> void: d.json.bufferViews[-1].byteLength = 45)

	await _bad("um PNG com o primeiro pedaço de outro tamanho", "imagem", func(d: Draft) -> void: d.bin[d.json.bufferViews[-1].byteOffset + 11] = 14)
	var jpg := Image.create(16, 16, false, Image.FORMAT_RGB8).save_jpg_to_buffer()
	var start := PackedByteArray([0xFF, 0xD8])
	# O marcador 01 não tem tamanho: quem lê um pula para um quadro de mentira, de 8 x 8.
	var trick := start + PackedByteArray([0xFF, 0x01, 0xFF, 0xFE, 0xEA, 0x60])
	trick.resize(60006)
	trick.append_array([0xFF, 0xFE, 0x4E, 0x20])
	trick.resize(80008)
	for i in 9:
		trick[65538 + i] = [0xFF, 0xC0, 0x00, 0x11, 0x08, 0x00, 0x08, 0x00, 0x08][i]
	await _bad("um JPG que diz um tamanho e tem outro", "imagem", _with_picture.bind(trick + jpg.slice(2)))
	for kind: int in [0x01, 0xD0, 0xD8, 0xC8, 0xC9, 0xDC]:
		await _bad("um JPG com o marcador %x" % kind, "imagem", _with_picture.bind(start + PackedByteArray([0xFF, kind, 0x00, 0x02]) + jpg.slice(2)))
	var frame := jpg.find(0xC0)
	while jpg[frame - 1] != 0xFF:
		frame = jpg.find(0xC0, frame + 1)
	var second := jpg.slice(frame - 1, frame + 1 + jpg[frame + 2])
	await _bad("um JPG com dois quadros", "imagem", _with_picture.bind(jpg.slice(0, frame - 1) + second + jpg.slice(frame - 1)))
	var broken := func(d: Draft) -> void:  # um PNG com dois tamanhos: o segundo, de 20000
		var png := Image.create(8, 8, false, Image.FORMAT_RGB8).save_png_to_buffer()
		var other := png.slice(8, 33)
		other[10] = 0x4E
		_with_picture(d, png.slice(0, 33) + other + png.slice(33))
	await _bad("um PNG com dois tamanhos", "imagem", broken)
	for texts: int in [4, 5]:
		var plain := Image.create(8, 8, false, Image.FORMAT_RGB8).save_png_to_buffer()
		var note := PackedByteArray([0, 0, 0, 3]) + "zTXt".to_ascii_buffer() + PackedByteArray([97, 0, 0, 0, 0, 0, 0])  # um texto vazio
		var full := plain.slice(0, 33)
		for i in texts:
			full.append_array(note)
		full.append_array(plain.slice(33))
		var d := _doll()
		_with_picture(d, full)
		if texts == 4:
			_write(d.glb())
			_check("um PNG com 4 textos comprimidos: passa", VrmReader.inspect(FILE).ok)
		else:
			await _refuses("um com 5", "imagem", d.glb())

	print("== os ossos ==")
	await _bad("um laço na árvore de nós", "estragado", func(d: Draft) -> void:
			d.json.nodes.append_array([{"children": [d.json.nodes.size() + 1]}, {"children": [d.json.nodes.size()]}]))
	await _bad("um nó filho dele mesmo", "estragado", func(d: Draft) -> void: d.json.nodes.append({"children": [d.json.nodes.size()]}))
	await _bad("um nó com dois pais", "estragado", func(d: Draft) -> void: d.json.nodes.append({"children": [3]}))
	await _bad("um nó com dois pais, e outro num laço", "estragado", func(d: Draft) -> void:  # a soma dos nós visitados dá certo
			d.json.nodes.append_array([{"children": [BODY.size() + 1]}, {"children": [d.json.nodes.size() + 1]}]))
	await _bad("um filho que não existe", "estragado", func(d: Draft) -> void: d.json.nodes[4]["children"] = [999])
	await _bad("um esqueleto sem quadril (0.x)", "sem_ossos", func(d: Draft) -> void: d.json.extensions.VRM.humanoid.humanBones.pop_front())
	for bone: String in ["hips", "head", "leftHand", "rightFoot"]:
		await _bad("sem %s (1.0)" % bone, "sem_ossos", func(d: Draft) -> void: d.json.extensions.VRMC_vrm.humanoid.humanBones.erase(bone), true)
	await _bad("o mesmo nó em dois ossos", "sem_ossos", func(d: Draft) -> void: d.json.extensions.VRMC_vrm.humanoid.humanBones.leftFoot.node = 16, true)
	for pair: Array in [["leftUpperLeg", "rightUpperLeg", "leftLowerLeg", "rightLowerLeg", "leftFoot", "rightFoot"],
			["leftUpperArm", "rightUpperArm", "leftLowerArm", "rightLowerArm", "leftHand", "rightHand"], ["leftFoot", "rightFoot"],
			["chest", "neck"], ["spine", "chest"]]:
		await _bad("no mesmo nó: %s" % " ".join(pair), "sem_ossos", func(d: Draft) -> void:
				var bones: Dictionary = d.json.extensions.VRMC_vrm.humanoid.humanBones
				for i in range(0, pair.size(), 2):
					bones[pair[i + 1]] = bones[pair[i]], true)
	await _bad("a mão esquerda no braço direito", "sem_ossos", func(d: Draft) -> void: d.json.extensions.VRMC_vrm.humanoid.humanBones.leftHand.node = 14, true)
	await _bad("um osso num nó que não existe", "estragado", func(d: Draft) -> void: d.json.extensions.VRM.humanoid.humanBones[0].node = 999)
	await _bad_inside("um braço de comprimento zero", "medidas", func(d: Draft) -> void: d.json.nodes[7].translation = [0, 0, 0])
	await _bad_inside("um osso a um quilômetro", "medidas", func(d: Draft) -> void: d.json.nodes[BODY.size()].translation = [1000, 0, 0])


# --- Os limites ------------------------------------------------------------------------------

## O boneco com uma grade a mais, até ter estes tantos triângulos.
func _heavy(triangles: int) -> Draft:
	const SIDE := 280
	var d := _doll()
	var points := PackedVector3Array()
	for i in (SIDE + 1) * (SIDE + 1):
		points.append(Vector3(0.3 * (i % (SIDE + 1)) / SIDE, 1.0 + 0.3 * (i / (SIDE + 1)) / SIDE, 0.0))
	var indices := PackedInt32Array()
	for i in triangles - BODY.size() * 12:
		var corner := i / 2 % SIDE + i / 2 / SIDE * (SIDE + 1)
		indices.append_array([corner, corner + SIDE + 2, corner + SIDE + 1] if i % 2 == 0 else [corner, corner + 1, corner + SIDE + 2])
	var zeros := d.zeros(FLOAT, "VEC3", points.size())
	d.json.meshes[0].primitives.append({"material": 0, "attributes": {"POSITION": d.numbers(points.to_byte_array(), FLOAT, "VEC3", points.size())},
		"indices": d.numbers(indices.to_byte_array(), 5125, "SCALAR", indices.size()), "targets": [{"POSITION": zeros}, {"POSITION": zeros}]})
	return d


## Com este tanto passa; com um a mais, é recusado com este código.
func _limit(label: String, code: String, most: int, make: Callable) -> void:
	var made := await _load(make.call(most))
	_check("%d %s: passa%s" % [most, label, "" if made.ok else " (deu %s)" % made.code], made.ok)
	await _refuses("%d" % (most + 1), code, (make.call(most + 1) as Draft).glb())


func _check_limits() -> void:
	print("== os limites ==")
	await _limit("triângulos", "triangulos", 150000, _heavy)
	await _limit("ossos", "ossos", 512, func(count: int) -> Draft:
			var d := _doll()
			var node: int = d.json.nodes.size()
			d.json.nodes[1].children.append_array(range(node, node + count - BODY.size() - 2))
			for i in count - BODY.size() - 2:
				d.json.nodes.append({})
			return d)
	await _limit("materiais", "materiais", 32, func(count: int) -> Draft:
			var d := _doll()
			while d.json.materials.size() < count:
				d.json.materials.append({})
			return d)
	await _limit("imagens", "imagens", 64, func(count: int) -> Draft:
			var d := _doll()
			while d.json.images.size() < count:
				d.json.images.append(d.json.images[0])
			return d)
	for kind: String in ["png", "jpg"]:
		await _limit("pontos de lado num %s" % kind.to_upper(), "imagem_grande", 4096, func(side: int) -> Draft:
				var d := _doll()
				var image := Image.create(side, 8, false, Image.FORMAT_RGB8)
				image.fill(Color.WHITE)
				d.json.images[0] = {"bufferView": d.view(image.save_png_to_buffer() if kind == "png" else image.save_jpg_to_buffer())}
				return d)
	var wide := await VrmReader.load_model(FILE)
	_check("  (e o de 4097 não deixou nada)", not wide.has("scene"))
	var d := _doll()
	var image := Image.create(4096, 4096, false, Image.FORMAT_RGB8)
	image.fill(Color.GRAY)
	d.json.images[0] = {"bufferView": d.view(image.save_png_to_buffer())}
	var made := await _load(d)
	var size := Vector2.ZERO
	if made.ok:
		var model := _model(made)
		var texture := (model.whole.surface_get_material(0) as StandardMaterial3D).albedo_texture
		size = texture.get_size() if texture.get_image().has_mipmaps() else Vector2.ZERO
		model.root.free()
	_check("uma imagem de 4096 abre com 2048, e com mipmaps %s" % size, size == Vector2(2048, 2048))

	var good := _doll()
	good.glb()
	var text := JSON.stringify(good.json).to_utf8_buffer()
	for extra: int in [0, 4]:
		var padded := text + " ".repeat(VrmReader.MAX_JSON + extra - text.size()).to_utf8_buffer()
		if extra == 0:
			_write(VrmDraft.pack(padded, good.bin))
			_check("um JSON no tamanho máximo: passa", VrmReader.inspect(FILE).ok)
		else:
			await _refuses("um maior", "descricao", VrmDraft.pack(padded, good.bin))

	print("== o que daria trabalho demais ==")
	d = _doll()
	while d.json.nodes.size() <= VrmReader.MAX_NODES:
		d.json.nodes.append({})
	await _refuses("%d nós" % d.json.nodes.size(), "pecas", d.glb())
	await _bad_inside("252 mil pontos soltos", "demorado", func(it: Draft) -> void:
			var points := PackedVector3Array()
			for i in 252000:
				points.append(Vector3(0.001 * (i % 500), 1.0 + 0.001 * (i / 500), 0.0))
			it.json.meshes.append({"primitives": [{"attributes": {"POSITION": it.numbers(points.to_byte_array(), FLOAT, "VEC3", points.size())}}]})
			it.json.nodes.append({"mesh": 1}))
	await _bad("a mesma malha em 200 nós", "demorado", func(it: Draft) -> void:
			for i in 200:
				it.json.nodes.append({"mesh": 0, "skin": 0}))
	await _bad("129 peles", "estragado", func(it: Draft) -> void:
			while it.json.skins.size() < 129:
				it.json.skins.append(it.json.skins[0]))
	await _bad("mil nomes de osso", "estragado", func(it: Draft) -> void:
			for i in 1000:
				it.json.extensions.VRMC_vrm.humanoid.humanBones["x%d" % i] = {"node": 0}, true)
	for count: int in [8, 9]:
		d = _doll()
		var big_one := image.save_png_to_buffer()
		_with_picture(d, big_one)
		while d.json.images.size() < count:
			d.json.images.append({"bufferView": d.view(big_one)})
		if count == 8:
			_write(d.glb())
			_check("8 imagens de 4096: passa", VrmReader.inspect(FILE).ok)
		else:
			await _refuses("9", "imagens_pesadas", d.glb())
	await _bad("64 imagens no mesmo trecho, que somadas passam do arquivo", "imagens_pesadas", func(it: Draft) -> void:
			var noise := FastNoiseLite.new().get_image(64, 64)
			_with_picture(it, noise.save_png_to_buffer())
			while it.json.images.size() < 64:
				it.json.images.append(it.json.images[0]))
	await _bad("mais matrizes do que ossos cabem numa pele", "ossos", func(it: Draft) -> void:
			it.json.skins[0].inverseBindMatrices = it.zeros(FLOAT, "MAT4", VrmReader.MAX_BONES + 1))
	# Triângulos sem área: metade repete um ponto, metade usa outro ponto no mesmo lugar.
	d = _doll()
	var part: Dictionary = d.json.meshes[0].primitives[0].duplicate(true)
	var spots := _bytes_of(d, part.attributes.POSITION)
	spots.append_array(spots)
	var total := spots.size() / 12
	part.attributes = {"POSITION": d.numbers(spots, FLOAT, "VEC3", total)}
	for target: Dictionary in part.targets:
		target.POSITION = d.zeros(FLOAT, "VEC3", total)
	var flat := PackedInt32Array()
	for i in 100:
		flat.append_array([i, i, i + 1, i, i + 1, i + total / 2])
	part.indices = d.numbers(flat.to_byte_array(), 5125, "SCALAR", flat.size())
	d.json.meshes[0].primitives.append(part)
	made = await _load(d)
	var left := 0
	if made.ok:
		var model := _model(made)
		for surface in model.whole.get_surface_count():
			left += model.whole.surface_get_array_index_len(surface) / 3
		model.root.free()
	_check("os triângulos sem área ficam de fora (sobram %d)" % left, left == BODY.size() * 12)
	await _bad_inside("um corpo inteiro num ponto só", "medidas", func(it: Draft) -> void:
			it.json.meshes[0].primitives.map(func(each: Dictionary) -> void: each.indices = it.zeros(5125, "SCALAR", 36)))
	for scans: int in [16, 17]:
		var photo := Marshalls.base64_to_raw(SCANS_JPG)
		var last := photo.size() - 2
		while photo[last] != 0xFF or photo[last + 1] != 0xDA:
			last -= 1
		var one := photo.slice(last, photo.size() - 2)
		var bytes := photo.slice(0, photo.size() - 2)
		for i in scans - SCANS:
			bytes.append_array(one)
		bytes.append_array([0xFF, 0xD9])
		d = _doll()
		_with_picture(d, bytes)
		if scans == 16:
			_check("um JPG de %d passadas: passa" % scans, (await _load(d)).ok)
		else:
			await _refuses("um de %d" % scans, "imagem", d.glb())
	for count: int in [4000, 10000]:
		_write(_fan(count).glb())
		made = await VrmReader.load_model(FILE)
		_check("um leque de %d triângulos num ponto só%s" % [count, ": passa" if count == 4000 else " → demorado"],
				made.ok if count == 4000 else made.code == "demorado")

	for extra: int in [0, 1]:
		_write(good.glb())
		var file := FileAccess.open(FILE, FileAccess.READ_WRITE)
		file.seek(VrmReader.MAX_BYTES + extra - 1)
		file.store_8(0)
		file.close()
		var seen := VrmReader.inspect(FILE)
		made = await VrmReader.load_model(FILE)
		_check("um arquivo de 100 MB%s" % (": passa" if extra == 0 else " e um byte → grande"),
				seen.ok and made.ok if extra == 0 else seen.code == "grande" and made.code == "grande")


## Troca a imagem do boneco por esta.
func _with_picture(d: Draft, bytes: PackedByteArray) -> void:
	d.json.images[0] = {"bufferView": d.view(bytes)}


## O boneco com um leque de triângulos que dividem um ponto, num material com relevo.
func _fan(count: int) -> Draft:
	var d := _doll()
	var points := PackedVector3Array([Vector3(0.0, 1.0, 0.2)])
	var indices := PackedInt32Array()
	for i in count:
		points.append(Vector3(0.3 * cos(TAU * i / count), 1.0 + 0.3 * sin(TAU * i / count), 0.2))
		indices.append_array([0, 1 + i, 1 + (i + 1) % count])
	var uvs := PackedVector2Array(Array(points).map(func(p: Vector3) -> Vector2: return Vector2(p.x, p.y)))
	var total := points.size()
	d.json.materials.append({"normalTexture": {"index": 0}})
	d.json.meshes[0].primitives.append({"material": 2, "indices": d.numbers(indices.to_byte_array(), 5125, "SCALAR", indices.size()),
		"attributes": {"POSITION": d.numbers(points.to_byte_array(), FLOAT, "VEC3", total), "TEXCOORD_0": d.numbers(uvs.to_byte_array(), FLOAT, "VEC2", total),
			"JOINTS_0": d.zeros(5121, "VEC4", total), "WEIGHTS_0": d.zeros(FLOAT, "VEC4", total)},
		"targets": [{"POSITION": d.zeros(FLOAT, "VEC3", total)}, {"POSITION": d.zeros(FLOAT, "VEC3", total)}]})
	return d


# --- Fechar no meio --------------------------------------------------------------------------

## Quatro de uma vez, cada uma fechando num momento da carga.
func _check_real_close() -> void:
	print("== fechar o hub no meio da carga ==")
	_write(_heavy(VrmReader.MAX_TRIANGLES).glb())
	var pids: Dictionary[String, int] = {}
	for moment: String in ["0", "150", "500", "x"]:
		pids[moment] = OS.create_process(OS.get_executable_path(), ["--headless", "--log-file", _close_log(moment),
				"--path", ProjectSettings.globalize_path("res://"), "-s", "res://tests/check_vrm.gd", "--", CLOSE_FLAG, moment])
	var start := Time.get_ticks_msec()
	for moment in pids:
		while OS.is_process_running(pids[moment]) and Time.get_ticks_msec() - start < 40000:
			await create_timer(0.1).timeout
		var stuck := OS.is_process_running(pids[moment])
		if stuck:
			OS.kill(pids[moment])
			await create_timer(0.5).timeout
		var text := FileAccess.get_file_as_string(_close_log(moment))
		_check("fechar %s: sai sozinho, com código 0" % ("pelo X da janela" if moment == "x" else "%s ms depois" % moment), not stuck
				and OS.get_process_exit_code(pids[moment]) == 0 and text.contains("NO MEIO") and not text.contains("SCRIPT ERROR"))
		DirAccess.remove_absolute(_close_log(moment))


func _close_log(moment: String) -> String:
	return ProjectSettings.globalize_path("user://vrm_%s.log" % moment)


func _close_for_real(moment: String) -> void:
	var done := [false]
	var load_it := func() -> void:
		await VrmReader.load_model(FILE)
		done[0] = true
	load_it.call()
	await create_timer(0.15 if moment == "x" else int(moment) / 1000.0).timeout
	print("JÁ ACABOU" if done[0] else "NO MEIO")
	if moment == "x":
		root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	else:
		quit()


# --- Os estragos sorteados -------------------------------------------------------------------

## Troca um valor qualquer do JSON, ou bytes da parte binária. O leitor pode aceitar ou recusar;
## o que ele aceita tem de ser um corpo inteiro.
func _check_damage() -> void:
	print("== duzentos estragos ==")
	var random := RandomNumberGenerator.new()
	random.seed = 2517
	var refused := 0
	var broken := 0
	for round in 200:
		var d := _doll(round % 2 == 0)
		d.glb()
		if round % 4 < 3:
			_damage(d.json, random)
		else:
			for i in 6:
				d.bin.encode_u32(random.randi_range(0, d.bin.size() / 4 - 1) * 4, random.randi())
		_write(d.glb())
		var seen := VrmReader.inspect(FILE)
		var made: Dictionary = await VrmReader.load_model(FILE)
		if not made.ok:
			refused += 1
			broken += int(not VrmReader.REASONS.has(made.code))
			continue
		var model := _model(made)
		var skeleton := _skeleton(model)
		var fine: bool = seen.ok and model.whole.get_aabb().is_finite() and model.whole.get_aabb().size.length() < 40.0
		for i in skeleton.get_bone_count():
			fine = fine and skeleton.get_bone_global_pose(i).is_finite()
		for surface in model.whole.get_surface_count():
			for point: Vector3 in model.whole.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				fine = fine and point.is_finite()
		broken += int(not fine)
		model.root.free()
	_check("nenhum corpo quebrado (%d recusados, %d abertos, %d quebrados)" % [refused, 200 - refused, broken], broken == 0 and refused > 50 and refused < 200)


func _damage(json: Dictionary, random: RandomNumberGenerator) -> void:
	var where: Variant = json
	while true:
		var keys: Array = (where as Dictionary).keys() if where is Dictionary else range((where as Array).size())
		if keys.is_empty():
			return
		var key: Variant = keys[random.randi_range(0, keys.size() - 1)]
		var inside: Variant = where[key]
		if (inside is Dictionary or inside is Array) and not inside.is_empty() and random.randf() < 0.9:
			where = inside
			continue
		where[key] = [null, -1, 0, 1, 7, 65536, 1e300, 0.5, "x", "", [], {}, true, [1, 2, 3], {"node": 3}][random.randi_range(0, 14)]
		return


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
