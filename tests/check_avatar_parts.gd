extends SceneTree
## Teste das peças do Montar (Fase 25.13), sem janela e sem a cidade. Lê o catálogo
## (profiles/avatar_parts.tres), o molde e a malha de cada peça, e confere que:
##   - o número de cada peça é o combinado (é contrato de rede), sem repetição;
##   - há tudo o que a fase pede: 2 corpos, 4 formas, 6 rostos por corpo, 6 controles, 6 peles...;
##   - toda peça tem a licença anotada, na ficha e no LICENSE.txt da pasta;
##   - todas usam o mesmo esqueleto e se apoiam em pontos que existem no molde;
##   - as versões leves são mais leves e usam os mesmos pontos;
##   - o molde está em T, com os pés no zero, a altura certa e as pernas juntas;
##   - o piscar mexe só no olho do lado dele, e a boca, só na boca;
##   - nenhuma pintura passa do teto da galeria, e a pasta importada cabe em 25 MB.
## No fim, a SABOTAGEM: cada defeito plantado numa cópia tem de ser acusado.

const FOLDER := "res://assets/models/avatar/montar/"
const CEILING_BYTES := 25_000_000
const PAINT_CEILING := 0.55
## O CONTRATO: tipo → os ids, na ordem dos números, a partir do 1. Peça nova entra no fim.
const NUMBERS: Dictionary[String, Array] = {
	"shape": ["average", "slim", "strong", "heavy"],
	"face": ["leo", "kenji", "tomas", "rui", "amir", "artur", "nina", "mei", "dandara", "helena", "iara", "rosa"],
	"hair": ["fringe", "messy", "side_sweep", "slick", "afro", "bob", "long", "ponytail", "braid", "none"],
	"eyebrows": ["natural", "arched", "straight", "thin", "full", "bushy", "light", "soft"],
	"outfit": ["jacket", "tshirt", "striped_shirt", "long_sleeve", "suit", "overalls", "skirt", "shorts"],
	"shoes": ["sneakers", "runners", "derby", "boots", "flats", "mary_janes"],
	"hat": ["none", "cap", "beanie", "fedora"],
	"face_part": ["eyes", "teeth", "tongue", "lashes"],
}
## Quantas opções cada corpo tem de ter, no mínimo.
const ENOUGH: Dictionary[String, int] = {"shape": 4, "face": 6, "hair": 10, "eyebrows": 6, "outfit": 8, "shoes": 6, "hat": 4}
const HEIGHTS: Dictionary[String, float] = {"man": 1.80, "woman": 1.68}
const LIVE: Array[String] = ["blink_left", "blink_right", "a"]

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var catalogue := AvatarParts.shared()
	var mold := load(catalogue.mold) as AvatarMold if ResourceLoader.exists(catalogue.mold) else null
	if mold == null:
		_check("o molde abre", false)
		quit(1)
		return
	var notes := FileAccess.get_file_as_string(FOLDER + "LICENSE.txt")

	print("== O catálogo ==")
	_report("os números, os nomes e as licenças de %d opções" % catalogue.pieces.size(), _catalogue_problems(catalogue, notes))
	for kind in ENOUGH:
		for body in AvatarSpec.BUILT_BODIES:
			_check("%s: o corpo %s tem %d opções ou mais" % [kind, body, ENOUGH[kind]], catalogue.options(kind, body).size() >= ENOUGH[kind])
	_check("os seis controles existem no molde", catalogue.controls.size() == 6 and catalogue.controls.keys().all(
			func(c: String) -> bool: return mold.morph_moves.has("control/%s-" % c) and mold.morph_moves.has("control/%s+" % c)))
	_check("há seis peles ou mais, e cores prontas para o resto", catalogue.palettes.get("skin", PackedColorArray()).size() >= 6
			and ["hair", "eyes", "outfit", "shoes", "hat"].all(func(part: String) -> bool: return catalogue.palettes.get(part, PackedColorArray()).size() >= 4))

	print("== O molde ==")
	_report("o molde é inteiro", _mold_problems(mold, catalogue))
	_check_stance(mold)
	_check_live_shapes(mold)

	print("== As peças ==")
	var used: Array[String] = [catalogue.mold]
	for piece in catalogue.pieces:
		if not piece.mesh.is_empty():
			used.append(piece.mesh)
			_report("%s/%s" % [piece.kind, piece.id], _mesh_problems(load(piece.mesh) as AvatarPieceMesh, mold, piece.kind))
	var orphans := Array(DirAccess.get_files_at(FOLDER)).filter(
			func(file: String) -> bool: return file.ends_with(".res") and not FOLDER + file in used)
	_check("nenhuma malha sobra na pasta %s" % str(orphans), orphans.is_empty())

	print("== As pinturas e o peso ==")
	_check_paints(catalogue)
	var bytes := _imported_bytes()
	_check("a pasta importada tem %.1f MB, e cabe em %.0f" % [bytes / 1e6, CEILING_BYTES / 1e6], _fits(bytes))

	_sabotage(catalogue, mold, notes)
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


# --- As regras (devolvem o que está errado, para a sabotagem usar as mesmas) -----------------

func _catalogue_problems(catalogue: AvatarParts, notes: String) -> PackedStringArray:
	var wrong: PackedStringArray = []
	var seen: Dictionary = {}
	for piece in catalogue.pieces:
		var name := "%s/%s" % [piece.kind, piece.id]
		if not NUMBERS.has(piece.kind) or not piece.kind in AvatarParts.KINDS:
			wrong.append("%s: tipo desconhecido" % name)
			continue
		var place := "%s %d" % [piece.kind, piece.number]
		if seen.has(place):
			wrong.append("%s: o número %d já é de %s" % [name, piece.number, seen[place]])
		seen[place] = name
		if piece.number < 1 or piece.number > NUMBERS[piece.kind].size() or NUMBERS[piece.kind][piece.number - 1] != piece.id:
			wrong.append("%s: o número %d não é o combinado" % [name, piece.number])
		if piece.display_name.is_empty():
			wrong.append("%s: sem nome na tela" % name)
		if piece.bodies.is_empty() or not Array(piece.bodies).all(func(body: String) -> bool: return body in AvatarSpec.BUILT_BODIES):
			wrong.append("%s: não serve a corpo nenhum" % name)
		for file: String in [piece.mesh, piece.paint, piece.relief]:
			if not file.is_empty() and not ResourceLoader.exists(file):
				wrong.append("%s: falta %s" % [name, file])
		if piece.id != "none":
			if not piece.license.begins_with("CC0 1.0"):
				wrong.append("%s: sem licença" % name)
			if piece.kind != "shape" and not ("\n- %s: " % piece.id) in notes and not ("\n- %s (" % piece.id) in notes and not (" %s (" % piece.id) in notes:
				wrong.append("%s: sem ficha no LICENSE.txt" % name)
			if piece.mesh.is_empty() and not piece.kind in ["shape", "face"]:
				wrong.append("%s: sem malha" % name)
			if piece.paint.is_empty() and piece.kind != "shape":
				wrong.append("%s: sem pintura" % name)
	for kind in NUMBERS:
		for number in range(1, NUMBERS[kind].size() + 1):
			if not seen.has("%s %d" % [kind, number]):
				wrong.append("%s: falta o número %d (%s)" % [kind, number, NUMBERS[kind][number - 1]])
	return wrong


func _mold_problems(mold: AvatarMold, catalogue: AvatarParts) -> PackedStringArray:
	var wrong: PackedStringArray = []
	var profile := SkeletonProfileHumanoid.new()
	for bone in mold.bone_names:
		if profile.find_bone(bone) < 0 and not bone.ends_with("_End"):
			wrong.append("o osso %s não é do hub" % bone)
	for bone: StringName in [AvatarClips.HEAD_TOP, AvatarClips.LEFT_TOE_TIP, AvatarClips.NECK, AvatarClips.LEFT_UPPER_ARM]:
		if not String(bone) in mold.bone_names:
			wrong.append("falta o osso %s" % bone)
	if mold.bone_parents.size() != mold.bone_names.size():
		wrong.append("os pais dos ossos não batem")
	for i in mold.bone_parents.size():
		if mold.bone_parents[i] >= i:
			wrong.append("o osso %d vem antes do pai" % i)
	for body in AvatarSpec.BUILT_BODIES:
		for piece in catalogue.options("shape", body):
			var state := "%s/%s" % [body, piece.id]
			if not state in mold.states or mold.joints.get(state, PackedVector3Array()).size() != mold.bone_names.size():
				wrong.append("faltam as juntas de %s" % state)
			if not mold.morph_moves.has("shape/" + state):
				wrong.append("falta a forma %s" % state)
	for piece in catalogue.pieces:
		if piece.kind == "face" and not mold.morph_moves.has("face/" + piece.id):
			wrong.append("falta o rosto %s" % piece.id)
	for shape in LIVE:
		if not mold.morph_moves.has("live/" + shape):
			wrong.append("falta a forma viva %s" % shape)
	for shape in mold.morph_moves:
		var ids := mold.morph_points.get(shape, PackedInt32Array()) as PackedInt32Array
		if ids.size() != mold.morph_moves[shape].size() or _beyond(ids, mold.points.size()):
			wrong.append("a forma %s aponta para fora do molde" % shape)
	if _beyond(mold.neck_cap, mold.points.size()) or mold.neck_cap.size() < 30:
		wrong.append("o tampo do pescoço")
	wrong.append_array(_drawing_problems(mold.head, mold, mold.body_points))
	wrong.append_array(_drawing_problems(mold.body, mold, mold.body_points))
	if not 1 in mold.head.above_neck or not 0 in mold.body.above_neck:
		wrong.append("a cabeça não sai na 1ª pessoa")
	return wrong


func _mesh_problems(mesh: AvatarPieceMesh, mold: AvatarMold, kind: String) -> PackedStringArray:
	if mesh == null:
		return ["não abre"]
	var wrong: PackedStringArray = []
	var count := mesh.offsets.size()
	if count == 0 or mesh.refs.size() != count * 3 or mesh.ref_weights.size() != count:
		wrong.append("os apoios não batem com os pontos")
	if _beyond(mesh.refs, mold.points.size()):
		wrong.append("se apoia num ponto que não existe no molde")
	for weight in mesh.ref_weights:
		if absf(weight.x + weight.y + weight.z - 1.0) > 0.01:
			wrong.append("um apoio não soma 1")
			break
	if mesh.scales.size() != mold.states.size():
		wrong.append("falta a escala de alguma forma")
	if _beyond(mesh.hides, mold.body_points):
		wrong.append("esconde um ponto que não é da pele")
	if mesh.tint.size() != mesh.source.size():
		wrong.append("a cor não bate com os pontos")
	if mesh.trim_points.size() != mesh.trim_moves.size() or _beyond(mesh.trim_points, mold.body_points if kind == "outfit" else count):
		wrong.append("o aparo aponta para fora")
	if kind in ["outfit", "hat"] and not 1 in mesh.tint:
		wrong.append("não recebe cor nenhuma")
	if kind in ["hair", "hat", "eyebrows", "face_part"] and 0 in mesh.above_neck:
		wrong.append("um pedaço da cabeça ficaria na 1ª pessoa")
	if kind in ["outfit", "shoes"] and 1 in mesh.above_neck:
		wrong.append("a roupa ficaria furada na 1ª pessoa")
	if kind == "hat" and (mesh.hair_line_refs.size() != 3 or mesh.hair_line_offsets.size() != 3 or _beyond(mesh.hair_line_refs, mold.body_points)):
		wrong.append("não diz onde o cabelo some")
	wrong.append_array(_drawing_problems(mesh, mold, count))
	return wrong


## O que vale para tudo o que se desenha: o mesmo esqueleto e as versões leves.
func _drawing_problems(drawing: AvatarDrawing, mold: AvatarMold, points: int) -> PackedStringArray:
	var wrong: PackedStringArray = []
	var drawn := drawing.source.size()
	if drawn == 0 or drawing.uv.size() != drawn or drawing.tangents.size() != drawn * 4 or drawing.above_neck.size() != drawn:
		wrong.append("os vetores não têm o mesmo tamanho")
	if _beyond(drawing.source, points):
		wrong.append("desenha um ponto que não existe")
	if drawing.bones.size() != drawn * 4 or drawing.weights.size() != drawn * 4 or _beyond(drawing.bones, mold.bone_names.size()):
		wrong.append("usa um osso que o esqueleto não tem")
	for i in range(0, drawing.weights.size(), 4):
		if absf(drawing.weights[i] + drawing.weights[i + 1] + drawing.weights[i + 2] + drawing.weights[i + 3] - 1.0) > 0.02:
			wrong.append("os pesos de um ponto não somam 1")
			break
	if drawing.triangles.is_empty() or drawing.triangles.size() % 3 != 0 or _beyond(drawing.triangles, drawn):
		wrong.append("um triângulo aponta para fora")
	if drawing.lods.is_empty():
		wrong.append("sem versão leve")
	for size in drawing.lods:
		var light := drawing.lods[size]
		if size <= 0.0 or light.is_empty() or light.size() >= drawing.triangles.size() or _beyond(light, drawn):
			wrong.append("a versão leve %.4f não serve" % size)
	return wrong


func _fits(bytes: int) -> bool:
	return bytes > 1_000_000 and bytes <= CEILING_BYTES


static func _beyond(ids: PackedInt32Array, count: int) -> bool:
	for id in ids:
		if id < 0 or id >= count:
			return true
	return false


# --- O corpo ---------------------------------------------------------------------------------

func _shaped(mold: AvatarMold, shape: String) -> PackedVector3Array:
	var points := mold.points.duplicate()
	var ids := mold.morph_points[shape]
	for i in ids.size():
		points[ids[i]] += mold.morph_moves[shape][i]
	return points


## Em T, no chão, na altura e com as pernas juntas (senão o clipe de parado as abre demais).
func _check_stance(mold: AvatarMold) -> void:
	for state in mold.states:
		var points := _shaped(mold, "shape/" + state)
		var low := INF
		var high := -INF
		for i in mold.body_points:
			low = minf(low, points[i].y)
			high = maxf(high, points[i].y)
		var at := func(bone: String) -> Vector3: return mold.joints[state][mold.bone_names.find(bone)]
		var arm: Vector3 = at.call("LeftHand") - at.call("LeftUpperArm")
		var hips: float = at.call("LeftUpperLeg").x - at.call("RightUpperLeg").x
		var ankles: float = at.call("LeftFoot").x - at.call("RightFoot").x
		_check("%s: pés no zero (%.4f), %.3f m de altura, braços em T, tornozelos a %.3f m" % [state, low, high, ankles],
				absf(low) < 0.001 and absf(high - HEIGHTS[state.get_slice("/", 0)]) < 0.003
				and absf(arm.y) < 0.01 and absf(arm.z) < 0.01 and arm.x > 0.4
				and ankles > 0.08 and ankles < 0.17 and ankles < hips)


func _check_live_shapes(mold: AvatarMold) -> void:
	var eye: Vector3 = mold.joints["man/average"][mold.bone_names.find("Head")]
	for shape in LIVE:
		var ids := mold.morph_points["live/" + shape]
		var moves := mold.morph_moves["live/" + shape]
		var most := 0.0
		var left := 0.0
		var right := 0.0
		var lowest := INF
		for i in ids.size():
			if ids[i] >= mold.body_points:
				continue
			most = maxf(most, moves[i].length())
			lowest = minf(lowest, mold.points[ids[i]].y)
			if mold.points[ids[i]].x > 0.0:
				left += moves[i].length()
			else:
				right += moves[i].length()
		var fine := most > 0.004 and most < 0.04 and lowest > eye.y - 0.12
		if shape == "blink_left":
			fine = fine and left > right * 20.0
		elif shape == "blink_right":
			fine = fine and right > left * 20.0
		else:
			fine = fine and absf(left - right) < 0.1 * (left + right)
		_check("%s: mexe até %.1f mm, só no lugar dela" % [shape, most * 1000.0], fine)


# --- As pinturas e o peso --------------------------------------------------------------------

func _check_paints(catalogue: AvatarParts) -> void:
	var over: PackedStringArray = []
	for piece in catalogue.pieces:
		if not piece.kind in ["outfit", "shoes", "hat"] or piece.paint.is_empty():
			continue
		var image := (load(piece.paint) as Texture2D).get_image()
		image.decompress()
		image.clear_mipmaps()
		var bright := 0
		var seen := 0
		for y in range(0, image.get_height(), 5):
			for x in range(0, image.get_width(), 5):
				seen += 1
				if image.get_pixel(x, y).srgb_to_linear().get_luminance() > PAINT_CEILING + 0.03:
					bright += 1
		if bright > seen * 0.02 or piece.paint_light <= 0.0 or piece.paint_light > PAINT_CEILING:
			over.append("%s: %.1f%% acima, luz média %.2f" % [piece.id, 100.0 * bright / seen, piece.paint_light])
	_check("nenhuma pintura de pano passa do teto %s" % str(over), over.is_empty())
	# Tingido, o teto olha o canal mais forte: pela luz média, a listra vermelha brilhava (25.21.1).
	for path in ["res://assets/models/avatar/montar/cloth.gdshader", "res://components/avatar/avatar_built.gdshaderinc"]:
		_check("o teto do pano tingido é pelo canal mais forte (%s)" % path.get_file(),
				FileAccess.get_file_as_string(path).contains("max(dyed.r, max(dyed.g, dyed.b))"))
	var cut: PackedStringArray = []
	for piece in catalogue.pieces:
		if piece.kind != "eyebrows" or piece.paint.is_empty():
			continue
		var image := (load(piece.paint) as Texture2D).get_image()
		image.decompress()
		if _touches_edge(image):
			cut.append(piece.id)
	_check("nenhuma sobrancelha tem os fios cortados pela borda %s" % str(cut), cut.is_empty())
	var white := Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
	white.fill_rect(Rect2i(0, 6, 8, 2), Color.WHITE)
	_check("acusa: uma sobrancelha cortada", _touches_edge(white))


## Há fio na primeira ou na última linha da imagem? Então o recorte pegou a sobrancelha no meio.
func _touches_edge(image: Image) -> bool:
	for x in image.get_width():
		if maxf(image.get_pixel(x, 0).r, image.get_pixel(x, image.get_height() - 1).r) > 0.2:
			return true
	return false


## O que vai para o pacote: as malhas, os shaders e as pinturas já importadas.
func _imported_bytes() -> int:
	var total := 0
	for file in DirAccess.get_files_at(FOLDER):
		if file.ends_with(".res") or file.ends_with(".gdshader"):
			total += FileAccess.get_file_as_bytes(FOLDER + file).size()
	for file in DirAccess.get_files_at(FOLDER + "pinturas"):
		if file.ends_with(".import"):
			var note := ConfigFile.new()
			note.load(FOLDER + "pinturas/" + file)
			for made: String in note.get_value("deps", "dest_files", []):
				total += FileAccess.get_file_as_bytes(made).size()
	return total


# --- A sabotagem -----------------------------------------------------------------------------

func _sabotage(catalogue: AvatarParts, mold: AvatarMold, notes: String) -> void:
	print("== A sabotagem ==")
	var broken := func(change: Callable) -> AvatarParts:
		var copy := catalogue.duplicate(true) as AvatarParts
		for i in copy.pieces.size():
			copy.pieces[i] = catalogue.pieces[i].duplicate()
		change.call(copy)
		return copy
	var last := catalogue.pieces.size() - 1
	_caught("um número repetido", _catalogue_problems(broken.call(func(c: AvatarParts) -> void: c.pieces[last].number = 1), notes), "já é de")
	_caught("dois números trocados", _catalogue_problems(broken.call(func(c: AvatarParts) -> void:
		c.pieces[0].number = 2
		c.pieces[1].number = 1), notes), "não é o combinado")
	_caught("uma peça que saiu", _catalogue_problems(broken.call(func(c: AvatarParts) -> void: c.pieces.remove_at(last)), notes), "falta o número")
	_caught("uma peça sem licença", _catalogue_problems(broken.call(func(c: AvatarParts) -> void: c.pieces[last].license = ""), notes), "sem licença")
	_caught("uma peça sem ficha", _catalogue_problems(catalogue, notes.replace("- boots:", "- bota:")), "sem ficha")

	var piece := load(catalogue.find("outfit", 1).mesh) as AvatarPieceMesh
	var bent := func(change: Callable) -> AvatarPieceMesh:
		var copy := piece.duplicate(true) as AvatarPieceMesh
		change.call(copy)
		return copy
	_caught("um apoio num ponto que não existe", _mesh_problems(bent.call(func(m: AvatarPieceMesh) -> void: m.refs[7] = mold.points.size()), mold, "outfit"), "não existe no molde")
	_caught("um osso que o esqueleto não tem", _mesh_problems(bent.call(func(m: AvatarPieceMesh) -> void: m.bones[3] = mold.bone_names.size()), mold, "outfit"), "osso")
	_caught("uma peça sem versão leve", _mesh_problems(bent.call(func(m: AvatarPieceMesh) -> void: m.lods = {}), mold, "outfit"), "sem versão leve")
	_caught("uma roupa que perderia a gola na 1ª pessoa", _mesh_problems(bent.call(func(m: AvatarPieceMesh) -> void: m.above_neck[5] = 1), mold, "outfit"), "furada")
	_check("acusa: uma pasta de %d bytes" % (CEILING_BYTES + 1), not _fits(CEILING_BYTES + 1))
	_check("acusa: uma pasta vazia (a conta não achou os arquivos)", not _fits(0))


func _caught(what: String, problems: PackedStringArray, expected: String) -> void:
	_check("acusa: %s" % what, Array(problems).any(func(line: String) -> bool: return expected in line))


func _report(what: String, problems: PackedStringArray) -> void:
	_check(what if problems.is_empty() else "%s: %s" % [what, "; ".join(problems)], problems.is_empty())


func _check(what: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", what])
	if not ok:
		failures += 1
