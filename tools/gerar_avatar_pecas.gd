extends SceneTree
## Os RECURSOS das peças do avatar montado (Fase 25.13). Quem chama é o tools/blender/avatar_montar.py:
##   bash tools/godot_da_bateria.sh --headless --path . -s res://tools/gerar_avatar_pecas.gd -- recursos <pasta de trabalho>
##   (o mesmo) -- poses <pasta de trabalho>
##
## "recursos" lê os vetores crus da pasta de trabalho e grava os .res em FOLDER e o catálogo
## (profiles/avatar_parts.tres). "poses" anota as poses de verdade do hub (andar, correr, sentar e
## os gestos), para a prova de que a pele não fura a roupa.
##
## Peça nova: uma linha na avatar_montar_lista.py, uma linha em PIECES com um número NOVO no fim, e
## a ficha no LICENSE.txt da pasta.

const FOLDER: String = "res://assets/models/avatar/montar/"
const PAINTS: String = FOLDER + "pinturas/"
const MAKEHUMAN: String = "CC0 1.0, do MakeHuman"
const TOIGO: String = "CC0 1.0, de MRT (toigo), da comunidade do MakeHuman"
const OURS: String = "CC0 1.0, feito para o hub sobre a cabeça do MakeHuman"
const BOTH: Array[String] = ["man", "woman"]
## Um tipo por vez: [número, id, nome, licença, corpos (os dois, se faltar)]. O NÚMERO É CONTRATO DE REDE:
## não muda nunca, e o de uma peça que sair não é usado de novo.
const PIECES: Dictionary[String, Array] = {
	"shape": [[1, "average", "Médio", MAKEHUMAN], [2, "slim", "Magro", MAKEHUMAN], [3, "strong", "Forte", MAKEHUMAN], [4, "heavy", "Pesado", MAKEHUMAN]],
	"face": [
		[1, "leo", "Leo", MAKEHUMAN, ["man"]], [2, "kenji", "Kenji", MAKEHUMAN, ["man"]], [3, "tomas", "Tomás", MAKEHUMAN, ["man"]],
		[4, "rui", "Rui", MAKEHUMAN, ["man"]], [5, "amir", "Amir", MAKEHUMAN, ["man"]], [6, "artur", "Artur", MAKEHUMAN, ["man"]],
		[7, "nina", "Nina", MAKEHUMAN, ["woman"]], [8, "mei", "Mei", MAKEHUMAN, ["woman"]], [9, "dandara", "Dandara", MAKEHUMAN, ["woman"]],
		[10, "helena", "Helena", MAKEHUMAN, ["woman"]], [11, "iara", "Iara", MAKEHUMAN, ["woman"]], [12, "rosa", "Rosa", MAKEHUMAN, ["woman"]],
	],
	"hair": [
		[1, "fringe", "Franja", MAKEHUMAN], [2, "messy", "Bagunçado", MAKEHUMAN], [3, "side_sweep", "De lado", MAKEHUMAN], [4, "slick", "Curtinho", MAKEHUMAN],
		[5, "afro", "Afro", MAKEHUMAN], [6, "bob", "Chanel", MAKEHUMAN], [7, "long", "Longo", MAKEHUMAN], [8, "ponytail", "Rabo de cavalo", MAKEHUMAN],
		[9, "braid", "Trança", MAKEHUMAN], [10, "none", "Sem cabelo", ""],
	],
	"eyebrows": [
		[1, "natural", "Natural", MAKEHUMAN], [2, "arched", "Arqueada", MAKEHUMAN], [3, "straight", "Reta", MAKEHUMAN], [4, "thin", "Fina", MAKEHUMAN],
		[5, "full", "Cheia", MAKEHUMAN], [6, "bushy", "Grossa", MAKEHUMAN], [7, "light", "Leve", MAKEHUMAN], [8, "soft", "Suave", MAKEHUMAN],
	],
	"outfit": [
		[1, "jacket", "Jaqueta e jeans", MAKEHUMAN], [2, "tshirt", "Camiseta e jeans", MAKEHUMAN], [3, "striped_shirt", "Camisa listrada", MAKEHUMAN],
		[4, "long_sleeve", "Blusa e jeans", MAKEHUMAN], [5, "suit", "Terno", MAKEHUMAN], [6, "overalls", "Macacão", MAKEHUMAN],
		[7, "skirt", "Saia e camisa", MAKEHUMAN], [8, "shorts", "Camiseta e short", MAKEHUMAN],
	],
	"shoes": [
		[1, "sneakers", "Tênis", MAKEHUMAN], [2, "runners", "Tênis de corrida", MAKEHUMAN], [3, "derby", "Sapato social", MAKEHUMAN],
		[4, "boots", "Bota", TOIGO], [5, "flats", "Sapatilha", TOIGO], [6, "mary_janes", "Sapato de pano", TOIGO],
	],
	"hat": [[1, "none", "Sem chapéu", ""], [2, "cap", "Boné", OURS], [3, "beanie", "Gorro", OURS], [4, "fedora", "Chapéu", MAKEHUMAN]],
	"face_part": [[1, "eyes", "Olhos", MAKEHUMAN], [2, "teeth", "Dentes", MAKEHUMAN], [3, "tongue", "Língua", MAKEHUMAN], [4, "lashes", "Cílios", MAKEHUMAN]],
}
## Como se chama a pintura de cada tipo (sem a linha, é o id).
const PAINT_NAMES: Dictionary[String, String] = {"hair": "hair_%s", "eyebrows": "brow_%s", "face": "face_%s"}
const CONTROLS: Dictionary[String, String] = {"eyes": "Olhos", "nose": "Nariz", "mouth": "Boca", "chin": "Queixo", "jaw": "Maxilar", "cheeks": "Bochechas"}
const PALETTES: Dictionary[String, Array] = {
	"skin": ["dba98a", "c8916d", "b07850", "8a5a3e", "734a35", "56372a"],
	"hair": ["17120f", "3a241a", "5f3d25", "a5743c", "d0a863", "7e3318", "8f8c88", "e3e0da"],
	"eyes": ["4a2c17", "8a5a2c", "5d7a45", "4f7f9f", "7d8a90"],
	"outfit": ["3d6fa8", "8c2f39", "2f6f5e", "c9a227", "b5532f", "5b4a8a", "33363d", "d8d4ca"],
	"shoes": ["2b2b30", "5a3a26", "8c2f39", "2f4f7f", "d8d4ca"],
	"hat": ["2f3b52", "8c2f39", "2f6f5e", "c9a227", "33363d", "cfc6b4"],
}

var _index: Dictionary = {}
var _work: String = ""


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	_work = args[1].path_join("")
	if args[0] == "poses":
		_write_poses()
		quit()
		return
	_index = JSON.parse_string(FileAccess.get_file_as_string(_work + "index.json"))
	var paint: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_work + "paint.json"))
	var mold := _make_mold()
	_save(mold, "molde")
	var catalogue := AvatarParts.new()
	catalogue.mold = FOLDER + "molde.res"
	catalogue.controls = CONTROLS.duplicate()
	for part in PALETTES:
		var colors := PackedColorArray()
		for html: String in PALETTES[part]:
			colors.append(Color(html))
		catalogue.palettes[part] = colors
	for kind in PIECES:
		for row: Array in PIECES[kind]:
			catalogue.pieces.append(_make_piece(kind, row, mold, paint))
	var error := ResourceSaver.save(catalogue, AvatarParts.PATH)
	print("PEÇAS: catálogo com %d opções (erro %d)." % [catalogue.pieces.size(), error])
	quit(0 if error == OK else 1)


func _make_piece(kind: String, row: Array, mold: AvatarMold, paint: Dictionary) -> AvatarPiece:
	var piece := AvatarPiece.new()
	piece.kind = kind
	piece.number = row[0]
	piece.id = row[1]
	piece.display_name = row[2]
	piece.license = row[3]
	piece.bodies = PackedStringArray(row[4] if row.size() > 4 else BOTH)
	var painted: String = PAINTS + String(PAINT_NAMES.get(kind, "%s")) % piece.id
	if FileAccess.file_exists(painted + ".webp"):
		piece.paint = painted + ".webp"
	if FileAccess.file_exists(painted + "_n.webp"):
		piece.relief = painted + "_n.webp"
	if paint.has(piece.id):
		var note: Dictionary = paint[piece.id]
		piece.paint_light = note["light"]
		piece.paint_color = Color(note["color"][0], note["color"][1], note["color"][2])
	if kind == "face_part" and piece.id == "eyes":
		piece.paint = PAINTS + "eye.webp"
	if _index["pieces"].has(piece.id):
		_save(_make_mesh(piece.id, mold), piece.id)
		piece.mesh = FOLDER + piece.id + ".res"
	return piece


func _save(resource: Resource, name: String) -> void:
	var error := ResourceSaver.save(resource, FOLDER + name + ".res", ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Não gravou %s: %d" % [name, error])


# --- Os vetores crus -------------------------------------------------------------------

## Os vetores de um arquivo da pasta de trabalho, já no tipo certo.
func _read(file: String, where: Dictionary) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(_work + file + ".bin")
	var data: Dictionary = {}
	for key: String in where:
		var spot: Array = where[key]
		var part := bytes.slice(int(spot[1]), int(spot[1]) + int(spot[2]))
		var name := key.get_slice(":", 1) if ":" in key else key.get_file()
		if spot[0] == "u1":
			data[key] = part
		elif spot[0] == "i4":
			data[key] = part.to_int32_array()
		elif name == "uv":
			data[key] = part.to_vector2_array()
		elif name in ["tangents", "bone_weights"]:
			data[key] = part.to_float32_array()
		else:
			data[key] = part.to_vector3_array()
	return data


func _fill_drawing(drawing: AvatarDrawing, data: Dictionary, prefix: String) -> void:
	drawing.source = data[prefix + "source"]
	drawing.uv = data[prefix + "uv"]
	drawing.tangents = data[prefix + "tangents"]
	drawing.bones = data[prefix + "bones"]
	drawing.weights = data[prefix + "bone_weights"]
	drawing.triangles = data[prefix + "triangles"]
	drawing.above_neck = data[prefix + "above_neck"]


func _make_mold() -> AvatarMold:
	var data := _read("mold", _index["mold"])
	var mold := AvatarMold.new()
	mold.points = data["points"]
	mold.body_points = int(_index["body_points"])
	mold.bone_names = PackedStringArray(_index["bones"])
	mold.bone_parents = PackedInt32Array(_index["parents"])
	mold.neck_cap = data["neck_cap"]
	for key: String in data:
		if key.ends_with(":ids"):
			var name := key.trim_suffix(":ids")
			mold.morph_points[name] = data[key]
			mold.morph_moves[name] = data[name + ":moves"]
		elif key.begins_with("joints/"):
			mold.joints[key.trim_prefix("joints/")] = data[key]
			mold.states.append(key.trim_prefix("joints/"))
	mold.head = AvatarDrawing.new()
	mold.body = AvatarDrawing.new()
	_fill_drawing(mold.head, data, "head/")
	_fill_drawing(mold.body, data, "body/")
	_make_lods(mold.head, mold.points)
	_make_lods(mold.body, mold.points)
	return mold


func _make_mesh(id: String, mold: AvatarMold) -> AvatarPieceMesh:
	var note: Dictionary = _index["pieces"][id]
	var data := _read(id, note["data"])
	var mesh := AvatarPieceMesh.new()
	_fill_drawing(mesh, data, "")
	mesh.refs = data["refs"]
	mesh.ref_weights = data["ref_weights"]
	mesh.offsets = data["offsets"]
	mesh.scales = data["scales"]
	mesh.hides = data["hides"]
	mesh.tint = data["tint"]
	mesh.hem = note["hem"]
	mesh.round_light = id == "afro"
	mesh.hair_line_refs = data.get("hair_line_refs", PackedInt32Array())
	mesh.hair_line_offsets = data.get("hair_line_offsets", PackedVector3Array())
	if _index.get("trims", {}).has(id):
		var trim := _read("trims", _index["trims"][id])
		mesh.trim_points = trim["ids"]
		mesh.trim_moves = trim["moves"]
	var worn := PackedVector3Array()
	for i in mesh.offsets.size():
		var k := mesh.ref_weights[i]
		worn.append(mold.points[mesh.refs[i * 3]] * k.x + mold.points[mesh.refs[i * 3 + 1]] * k.y + mold.points[mesh.refs[i * 3 + 2]] * k.z + mesh.offsets[i])
	_make_lods(mesh, worn)
	return mesh


## As versões leves, pela conta da Godot, no corpo médio: a ordem dos pontos é a mesma em todos.
func _make_lods(drawing: AvatarDrawing, points: PackedVector3Array) -> void:
	var place := PackedVector3Array()
	for i in drawing.source:
		place.append(points[i])
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in range(0, drawing.triangles.size(), 3):
		var a := drawing.triangles[i]
		var b := drawing.triangles[i + 1]
		var c := drawing.triangles[i + 2]
		var turn := (place[c] - place[a]).cross(place[b] - place[a])
		for corner in [a, b, c]:
			normals[drawing.source[corner]] += turn
	var drawn := PackedVector3Array()
	for i in drawing.source:
		drawn.append(normals[i].normalized())
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = place
	arrays[Mesh.ARRAY_NORMAL] = drawn
	arrays[Mesh.ARRAY_TEX_UV] = drawing.uv
	arrays[Mesh.ARRAY_BONES] = drawing.bones
	arrays[Mesh.ARRAY_WEIGHTS] = drawing.weights
	arrays[Mesh.ARRAY_INDEX] = drawing.triangles
	var maker := ImporterMesh.new()
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	maker.generate_lods(60.0, 25.0, [])
	for lod in maker.get_surface_lod_count(0):
		drawing.lods[maker.get_surface_lod_size(0, lod)] = maker.get_surface_lod_indices(0, lod)


# --- As poses --------------------------------------------------------------------------

## As poses do corpo do hub: giros locais, que servem a qualquer esqueleto humanoide.
func _write_poses() -> void:
	var body := AvatarBody.new()
	var spec := AvatarSpec.new()
	body.spec = spec
	root.add_child(body)
	body.set_detail(AvatarBody.Detail.SIMPLE)
	var skeleton := body.get_skeleton()
	var poses: Dictionary = {}
	body.settle()
	_step(body, 0.0, 40)
	poses["still"] = _pose(skeleton)
	for gait: Array in [["walk", 1.6, 60], ["run", 5.0, 90]]:
		body.settle()
		_step(body, gait[1], gait[2])
		for part in 4:
			_step(body, gait[1], 16)
			poses["%s_%d" % [gait[0], part]] = _pose(skeleton)
	body.settle()
	for id in range(1, 12):
		if AvatarGestures.exists(id):
			body.play_gesture(id)
			for part in 2:
				_step(body, 0.0, 48)
				poses["gesture%d_%d" % [id, part]] = _pose(skeleton)
			body.stop_gesture()
			_step(body, 0.0, 30)
	body.set_rest(1.0, 0.45)
	_step(body, 0.0, 30)
	poses["sitting"] = _pose(skeleton)
	var names := PackedStringArray()
	var bases: Array = []
	var profile := SkeletonProfileHumanoid.new()
	var worst := 0.0
	for bone in skeleton.get_bone_count():
		names.append(skeleton.get_bone_name(bone))
		var rest := skeleton.get_bone_global_rest(bone).basis.orthonormalized().get_rotation_quaternion()
		var at := profile.find_bone(skeleton.get_bone_name(bone))
		var turn := Basis.IDENTITY
		while at >= 0:
			turn = profile.get_reference_pose(at).basis * turn
			at = profile.find_bone(profile.get_bone_parent(at))
		if profile.find_bone(names[bone]) >= 0:
			worst = maxf(worst, rest.angle_to(turn.get_rotation_quaternion()))
		bases.append(_numbers(turn.get_rotation_quaternion()))
	var file := FileAccess.open(_work + "poses.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"bones": names, "bases": bases, "poses": poses}))
	print("PEÇAS: %d poses; o descanso difere do perfil humanoide em até %.2f graus." % [poses.size(), rad_to_deg(worst)])


func _step(body: AvatarBody, speed: float, frames: int) -> void:
	for i in frames:
		body.move(Vector3(0.0, 0.0, speed), true)
		body.advance(1.0 / 60.0)


func _pose(skeleton: Skeleton3D) -> Array:
	var turns: Array = []
	for bone in skeleton.get_bone_count():
		turns.append(_numbers(skeleton.get_bone_pose_rotation(bone)))
	return turns


func _numbers(turn: Quaternion) -> Array:
	return [turn.x, turn.y, turn.z, turn.w]
