class_name AvatarBuilder
extends RefCounted
## O MONTADOR (Fase 25.14): a receita de uma pessoa (o corpo e os números do AvatarSpec.PARTS)
## entra, e sai uma cena no mesmo formato dos personagens da galeria. Só o AvatarModel conhece
## esta peça; quem usa o AvatarBody não sabe que o corpo é montado.
##
## Uma montagem é um objeto destes, em três tempos:
##   1. carrega as peças, pelo carregador da Godot, em segundo plano;
##   2. faz as contas (_work) numa thread do hub. Ela só lê as peças e escreve vetores: não cria
##      malha, textura nem nó, e por isso nunca espera o desenho (o defeito grave da 25.17);
##   3. cria as malhas e a cena no quadro principal, em fatias de SLICE_MS.
## Se ninguém mais espera por ela (a pessoa já trocou de peça outra vez), ela para no meio.
##
## A FORMA mora só no molde (AvatarMold), e cada peça é vestida nele. A COR não entra aqui: a
## malha leva um material-modelo por parte, e cada corpo pinta a cópia dele (own_paints, paint).
## Assim duas pessoas com a mesma receita usam a mesma malha, e trocar de cor não monta de novo.
##
## AS MALHAS de uma pessoa:
##   Face   o que se mexe com o rosto (com as formas de piscar e falar);
##   Skin   a pele do corpo que aparece;     Cloth  a roupa e o calçado;
##   Hair   o cabelo e o chapéu;             Far    tudo isso, leve, em dois desenhos.
## A Far toma o lugar das outras a partir de FAR_FROM. Sem a cabeça (a 1ª pessoa), a Skin vira a
## cortada, com o tampo do pescoço, e o que pesa no pescoço e na cabeça passa a seguir o peito.

## Quanto (m) a mão de quem senta sobe pela roupa, além do que a coxa for mais grossa.
const TROUSERS: float = 0.02
## A partir de quantos metros da câmera se vê a malha leve. O estúdio dos retratos fica a 6 m.
const FAR_FROM: float = 7.0
## O erro (m) de cada versão da malha de longe: a primeira é a mais inteira.
const FAR_ERRORS: Array[float] = [0.0065, 0.015, 0.03, 0.08]
## O espaço que o corpo ocupa em qualquer pose (deitado, dançando). As cinco malhas têm o mesmo: é
## do centro dele que a Godot mede a distância, e elas têm de trocar juntas.
const ROOM: AABB = AABB(Vector3(-1.3, -0.4, -1.3), Vector3(2.6, 2.8, 2.6))
## Quanto (ms) de cada quadro a montagem pode gastar criando malhas.
const SLICE_MS: float = 2.0

## As partes, no COLOR.g da malha (dividido por 8). São as do avatar_built.gdshaderinc.
enum Part { SKIN, EYES, OUTFIT, SHOES, HAT, HAIR, BROWS, OTHER }

const LIVE: Array[String] = ["blink_left", "blink_right", "a"]
const FACE_PARTS: Array[String] = ["eyes", "teeth", "tongue", "lashes"]
const WORN: Array[String] = ["eyebrows", "hair", "outfit", "shoes", "hat"]
const SKIN_PAINT: String = "res://assets/models/avatar/montar/pinturas/skin_body.webp"
const PORES: String = "res://assets/models/avatar/montar/pinturas/pores.webp"
const FACE_ZONES: String = "res://assets/models/avatar/montar/pinturas/skin_zones.webp"

const SKIN_SHADER: Shader = preload("res://assets/models/avatar/montar/skin.gdshader")
const EYE_SHADER: Shader = preload("res://assets/models/avatar/montar/eye.gdshader")
const CORNEA_SHADER: Shader = preload("res://assets/models/avatar/montar/cornea.gdshader")
const FUZZ_SHADER: Shader = preload("res://assets/models/avatar/montar/fuzz.gdshader")
const MOUTH_SHADER: Shader = preload("res://assets/models/avatar/montar/mouth.gdshader")
const CLOTH_SHADER: Shader = preload("res://assets/models/avatar/montar/cloth.gdshader")
const HAIR_SHADER: Shader = preload("res://assets/models/avatar/montar/hair.gdshader")
const FAR_SHADER: Shader = preload("res://components/avatar/avatar_far.gdshader")
const FAR_HAIR_SHADER: Shader = preload("res://components/avatar/avatar_far_hair.gdshader")
const FRONT_SHADER: Shader = preload("res://components/avatar/avatar_front.gdshader")

## O que a cena leva consigo: nela, a ficha (AvatarModel.CARD), a altura do colo (AvatarModel.LAP), o
## material da frente (FRONT) e as peças, para a próxima troca não ler o disco; em cada malha, o que ela mostra sem a cabeça: [malha, a pele do esqueleto].
const SOURCES: StringName = &"sources"
const FRONT: StringName = &"front"
const NO_HEAD: StringName = &"no_head"
## Em cada material: de que parte ele é, e os valores do avatar_built.gdshaderinc (para o acabamento).
const PIECE: StringName = &"piece"
const BUILT: StringName = &"built"


## Uma parte pronta para virar malha: o desenho e onde os pontos dele ficaram nesta pessoa.
class Layer:
	var drawing: AvatarDrawing
	var part: Part
	## O material (a chave em _materials).
	var paint: StringName
	var points: PackedVector3Array
	var normals: PackedVector3Array
	## As formas vivas: [pontos, normais] de cada LIVE.
	var live: Array[Array] = []
	var triangles: PackedInt32Array
	var lods: Dictionary[float, PackedInt32Array] = {}
	## Falta algum triângulo do desenho? (Se não, os vetores dele servem inteiros.)
	var is_cut: bool = false
	var tint: PackedByteArray
	## A altura (m) acima da barra do chapéu, por ponto desenhado.
	var above: PackedVector2Array


var key: String
## O resultado: a cena, ou null. "failed" = nem com as peças padrão deu; sem ele, alguém desistiu no meio.
var scene: PackedScene
var failed: bool = false

var _body: String
var _parts: PackedByteArray
var _is_wanted: Callable
var _stopped: bool = false
var _catalogue: AvatarParts
var _mold: AvatarMold
## O tipo → a ficha e a malha de cada peça desta pessoa.
var _pieces: Dictionary[String, AvatarPiece] = {}
var _meshes: Dictionary[String, AvatarPieceMesh] = {}
## O que veio do disco, pelo caminho.
var _loaded: Dictionary[String, Resource] = {}

# --- O que as contas deixam (escrito só na outra thread, e lido depois que ela acaba) ---
var _done: bool = false
## O nome da malha → as superfícies dela: [vetores, formas, versões leves, material].
var _surfaces: Dictionary[String, Array] = {}
var _rests: Array[Transform3D] = []
var _hips_height: float
## A altura dos olhos e a do topo da cabeça, em T, antes de a pessoa ganhar a altura dela.
var _eyes_height: float
var _top_height: float
## AvatarModel.lap.
var _lap: float = 0.0


# --- Para o AvatarModel ----------------------------------------------------------------------

static var _warm: Node3D


## PREPARA OS SHADERS, uma vez, debaixo da tela de abertura, como o AvatarFinish.warm_up: sem isto,
## a primeira pessoa montada parava a tela por 0,16 s.
static func warm_up() -> void:
	if _warm != null:
		return
	_warm = Node3D.new()
	_warm.name = "AvatarBuilderWarmUp"
	_warm.visible = false
	for shader: Shader in [SKIN_SHADER, EYE_SHADER, CORNEA_SHADER, FUZZ_SHADER, MOUTH_SHADER, CLOTH_SHADER, HAIR_SHADER, FAR_SHADER, FAR_HAIR_SHADER, FRONT_SHADER]:
		var mesh := MeshInstance3D.new()
		mesh.mesh = QuadMesh.new()
		mesh.material_override = ShaderMaterial.new()
		(mesh.material_override as ShaderMaterial).shader = shader
		_warm.add_child(mesh)
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_warm)


## Monta a pessoa desta receita. "is_wanted" diz se alguém ainda a espera.
static func build(its_key: String, body: String, parts: PackedByteArray, is_wanted: Callable) -> AvatarBuilder:
	var job := AvatarBuilder.new()
	job.key = its_key
	job._body = body
	job._parts = AvatarSpec.clean_parts(body, parts)
	job._is_wanted = is_wanted
	await job._run()
	return job


## As cópias dos materiais-modelo de um corpo: modelo → cópia, para pintar com as cores dele.
static func own_paints(root: Node3D) -> Dictionary[Material, ShaderMaterial]:
	var own: Dictionary[Material, ShaderMaterial] = {}
	for instance: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for mesh: Mesh in [instance.mesh, (instance.get_meta(NO_HEAD) as Array)[0]]:
			for surface in mesh.get_surface_count():
				var model := mesh.surface_get_material(surface) as ShaderMaterial
				if model != null and not own.has(model):
					own[model] = model.duplicate() as ShaderMaterial
	return own


## Põe as cores da receita nas cópias.
static func paint(own: Dictionary[Material, ShaderMaterial], spec: AvatarSpec) -> void:
	# A sobrancelha e os cílios são da cor do cabelo, puxada para o castanho.
	var brows := spec.hair_color.lerp(Color("2a1a12"), 0.35).darkened(0.25)
	var tones := {"skin_tone": spec.skin_color, "eye_tone": spec.eyes_color, "hair_tone": spec.hair_color, "brow_tone": brows,
			"outfit_tone": spec.outfit_color, "shoes_tone": spec.shoes_color, "hat_tone": spec.hat_color}
	var plain := {&"skin": spec.skin_color, &"head": spec.skin_color, &"eyes": spec.eyes_color, &"hair": spec.hair_color,
			&"eyebrows": brows, &"lashes": brows.darkened(0.6), &"outfit": spec.outfit_color, &"shoes": spec.shoes_color,
			&"hat": spec.hat_color}
	for model in own:
		var copy := own[model]
		var piece: StringName = model.get_meta(PIECE)
		if plain.has(piece):
			copy.set_shader_parameter("tone", plain[piece])
		elif piece == &"far" or piece == &"far_hair":
			for tone: String in tones:
				copy.set_shader_parameter(tone, tones[tone])
		if model.has_meta(BUILT):
			copy.set_meta(BUILT, (model.get_meta(BUILT) as Dictionary).merged(tones, true))


# --- 1. As peças -----------------------------------------------------------------------------

func _run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_catalogue = AvatarParts.shared()
	for kind in WORN + (["shape", "face"] as Array[String]):
		_pieces[kind] = _catalogue.find(kind, _number(kind))
	for piece in _catalogue.options("face_part", _body):
		_pieces[piece.id] = piece
	for kind in WORN + (["shape", "face"] as Array[String]) + FACE_PARTS:
		if _pieces.get(kind) == null:
			_fail("falta a peça \"%s\"" % kind)
			return
	if not await _load(tree):
		return
	_mold = _loaded[_catalogue.mold] as AvatarMold
	for kind in WORN + FACE_PARTS:
		if not _pieces[kind].mesh.is_empty():
			_meshes[kind] = _loaded[_pieces[kind].mesh] as AvatarPieceMesh

	var task := WorkerThreadPool.add_task(_work, false, "Montar um avatar")
	var leave := _leave.bind(task)
	tree.root.tree_exiting.connect(leave)
	while not WorkerThreadPool.is_task_completed(task):
		await tree.process_frame
		_stopped = _stopped or not _is_wanted.call()
	WorkerThreadPool.wait_for_task_completion(task)
	tree.root.tree_exiting.disconnect(leave)
	if _stopped:
		return
	if not _done:
		_fail("a conta parou no meio")
		return
	await _make(tree)


## O HUB FECHOU NO MEIO DAS CONTAS: elas param logo, e a principal as espera. Como a thread nunca
## pede nada ao desenho, uma não fica à espera da outra.
func _leave(task: int) -> void:
	_stopped = true
	WorkerThreadPool.wait_for_task_completion(task)


func _fail(why: String) -> void:
	failed = true
	push_warning("O avatar montado: %s." % why)


func _number(part: String) -> int:
	return _parts[AvatarSpec.PARTS.find(part)]


## Traz do disco o que ainda não está na memória. A peça que não abre dá lugar à padrão daquele
## campo. Falso = nem assim deu, ou ninguém quer mais.
func _load(tree: SceneTree) -> bool:
	if not await _open(tree, [_catalogue.mold, SKIN_PAINT, PORES, FACE_ZONES]):
		return false
	for kind: String in _pieces.keys():
		while not await _open(tree, [_pieces[kind].mesh, _pieces[kind].paint, _pieces[kind].relief]):
			var part := AvatarSpec.PARTS.find(kind)
			var plain := _catalogue.find(kind, AvatarSpec.clean_parts(_body, PackedByteArray())[part]) if part >= 0 else null
			if not failed or plain == null or plain == _pieces[kind]:
				return false  # ninguém quer mais, ou não há outra
			failed = false
			_pieces[kind] = plain
	return _is_wanted.call()


## Abre estes arquivos (menos os vazios). Um por vez: as pinturas chegam à placa de vídeo espalhadas
## pelos quadros, e sem janela a Godot (4.7.2) se perde com duas threads criando texturas juntas.
func _open(tree: SceneTree, paths: Array[String]) -> bool:
	for path in paths:
		if path.is_empty() or _loaded.has(path):
			continue
		if ResourceLoader.has_cached(path):
			_loaded[path] = load(path)
			continue
		if ResourceLoader.load_threaded_request(path) == OK:
			while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await tree.process_frame
			# Também na falha: é o que faz a Godot soltar o pedido.
			_loaded[path] = ResourceLoader.load_threaded_get(path)
		if _loaded.get(path) == null:
			_loaded.erase(path)
			_fail("%s não abriu" % path.get_file())
			return false
		if not _is_wanted.call():
			return false
	return true


# --- 2. As contas (noutra thread: só leem as peças) ------------------------------------------

func _work() -> void:
	var state := "%s/%s" % [_body, _pieces["shape"].id]
	var at := _mold.states.find(state)
	var body := _shaped(state)
	var outfit := _meshes["outfit"]
	var shoes := _meshes["shoes"]
	# A sola fica no chão: o corpo sobe a altura dela.
	var shoe_points := _worn(shoes, body, shoes.scales[at])
	var sole := 0.0
	for point in shoe_points:
		sole = minf(sole, point.y)
	for i in body.size():
		body[i].y -= sole
	for i in shoe_points.size():
		shoe_points[i].y -= sole
	_set_bones(state, sole)
	_lap = TROUSERS + maxf(0.0, _thigh_front(state) - _thigh_front(_body + "/average"))
	if _stopped:
		return

	var skin := _skin_layers(body, outfit, shoes)
	var head: Layer = skin[0]
	var limbs: Layer = skin[1]
	if _stopped:
		return
	var face := _face_layers(body, head, at)
	if _stopped:
		return
	var cloth: Array[Layer] = [_cloth_layer("outfit", _worn(outfit, body, outfit.scales[at])),
			_shoe_layer(shoes, shoe_points, outfit.hem - sole if outfit.hem > 0.0 else 0.0)]
	var top: Array[Layer] = []
	if _meshes.has("hair"):
		top.append(_hair_layer(body, at))
	if _meshes.has("hat"):
		var hat := _meshes["hat"]
		top.append(_cloth_layer("hat", _worn(hat, body, hat.scales[at])))
	if _stopped:
		return

	_put("Face", face, true)
	_put("Skin", [limbs])
	_put("Cloth", cloth)
	_put("Hair", top)
	if _stopped:
		return
	_surfaces["Cut"] = [_joined(_without_head(head, limbs, body), &"skin", [0.0])]
	# De longe: o que é opaco num desenho, e o que tem fio, no outro. A boca e os cílios não se veem.
	var solid: Array[Layer] = [head, limbs, face[1]]
	solid.append_array(cloth)
	var strands: Array[Layer] = []
	for layer in face + top:
		if layer.part == Part.HAIR or layer.part == Part.BROWS:
			strands.append(layer)
		elif layer.part == Part.HAT:
			solid.append(layer)
	_surfaces["Far"] = [_joined(solid, &"far", FAR_ERRORS), _joined(strands, &"far_hair", FAR_ERRORS)]
	_done = not _stopped


## O molde com a forma, o rosto e os controles desta pessoa.
func _shaped(state: String) -> PackedVector3Array:
	var points := _mold.points.duplicate()
	_move(points, "shape/" + state, 1.0)
	_move(points, "face/" + _pieces["face"].id, 1.0)
	for control in AvatarSpec.CONTROLS:
		var strength := AvatarSpec.strength_of(_number(control))
		if strength != 0.0:
			_move(points, "control/" + control + ("+" if strength > 0.0 else "-"), absf(strength))
	return points


func _move(points: PackedVector3Array, shape: String, strength: float) -> void:
	var ids := _mold.morph_points[shape]
	var moves := _mold.morph_moves[shape]
	for i in ids.size():
		points[ids[i]] += moves[i] * strength


## Os pontos de uma peça vestida neste corpo.
static func _worn(mesh: AvatarPieceMesh, body: PackedVector3Array, scale: Vector3) -> PackedVector3Array:
	var refs := mesh.refs
	var weights := mesh.ref_weights
	var offsets := mesh.offsets
	var points := PackedVector3Array()
	points.resize(offsets.size())
	for i in points.size():
		var weight := weights[i]
		points[i] = body[refs[i * 3]] * weight.x + body[refs[i * 3 + 1]] * weight.y + body[refs[i * 3 + 2]] * weight.z + offsets[i] * scale
	return points


## A pose de descanso, com os eixos do corpo humanoide da Godot.
func _set_bones(state: String, sole: float) -> void:
	var joints := _mold.joints[state]
	var profile := SkeletonProfileHumanoid.new()
	var globals: Array[Transform3D] = []
	for i in _mold.bone_names.size():
		var bone_name := _mold.bone_names[i]
		var axes := Basis.IDENTITY
		var bone := profile.find_bone(bone_name)
		while bone >= 0:
			axes = profile.get_reference_pose(bone).basis * axes
			bone = profile.find_bone(profile.get_bone_parent(bone))
		var joint := joints[i]
		# A ponta do pé marca o chão, e não a sola do pé: ela não sobe.
		if not bone_name.ends_with("Toe_End"):
			joint.y -= sole
		globals.append(Transform3D(axes, joint))
		var parent := _mold.bone_parents[i]
		_rests.append(globals[parent].affine_inverse() * globals[i] if parent >= 0 else globals[i])
	_hips_height = globals[_mold.bone_names.find(AvatarClips.HIPS)].origin.y
	_top_height = globals[_mold.bone_names.find(AvatarClips.HEAD_TOP)].origin.y


## Quanto (m) a coxa sai à frente do osso, no meio dela: sentado, é a altura do colo.
func _thigh_front(state: String) -> float:
	var joints := _mold.joints[state]
	var hip := joints[_mold.bone_names.find(AvatarClips.LEFT_UPPER_LEG)]
	var middle := hip.lerp(joints[_mold.bone_names.find(AvatarClips.LEFT_LOWER_LEG)], 0.55)
	var points := _mold.points.duplicate()
	_move(points, "shape/" + state, 1.0)
	var front := 0.0
	for i in _mold.body_points:
		var away := points[i] - middle
		if absf(away.y) < 0.03 and absf(away.x) < 0.06:
			front = maxf(front, away.z)
	return front


# --- As partes ---

func _layer(drawing: AvatarDrawing, part: Part, its_paint: StringName, points: PackedVector3Array, normals: PackedVector3Array) -> Layer:
	var layer := Layer.new()
	layer.drawing = drawing
	layer.part = part
	layer.paint = its_paint
	layer.points = points
	layer.normals = normals
	layer.triangles = drawing.triangles
	layer.lods = drawing.lods
	return layer


## Fica só com os triângulos em que "stays" responde sim, em todas as versões.
static func _cut(layer: Layer, stays: Callable) -> Layer:
	layer.triangles = _kept(layer.triangles, stays)
	var lods: Dictionary[float, PackedInt32Array] = {}
	for error in layer.lods:
		lods[error] = _kept(layer.lods[error], stays)
	layer.lods = lods
	layer.is_cut = true
	return layer


static func _kept(triangles: PackedInt32Array, stays: Callable) -> PackedInt32Array:
	var kept := PackedInt32Array()
	for i in range(0, triangles.size(), 3):
		if stays.call(triangles[i], triangles[i + 1], triangles[i + 2]):
			kept.append(triangles[i])
			kept.append(triangles[i + 1])
			kept.append(triangles[i + 2])
	return kept


## A soma das faces em volta de cada ponto. Quem usa a encolhe para o tamanho 1.
static func _faces_around(points: PackedVector3Array, layers: Array[Layer]) -> PackedVector3Array:
	var sums := PackedVector3Array()
	sums.resize(points.size())
	for layer in layers:
		var source := layer.drawing.source
		var triangles := layer.triangles
		for i in range(0, triangles.size(), 3):
			var a := source[triangles[i]]
			var b := source[triangles[i + 1]]
			var c := source[triangles[i + 2]]
			var face := (points[c] - points[a]).cross(points[b] - points[a])
			sums[a] += face
			sums[b] += face
			sums[c] += face
	return sums


static func _normalized(sums: PackedVector3Array) -> PackedVector3Array:
	for i in sums.size():
		sums[i] = sums[i].normalized()
	return sums


## A normal de cada ponto de uma peça inteira.
static func _normals(drawing: AvatarDrawing, points: PackedVector3Array) -> PackedVector3Array:
	var alone := Layer.new()
	alone.drawing = drawing
	alone.triangles = drawing.triangles
	return _normalized(_faces_around(points, [alone]))


## A cabeça e a pele do corpo. A luz das duas é calculada junto: não há emenda no pescoço. O que
## a roupa cobre não é desenhado, e o que ela quase cobre encolhe um pouco.
func _skin_layers(body: PackedVector3Array, outfit: AvatarPieceMesh, shoes: AvatarPieceMesh) -> Array[Layer]:
	var covered := PackedByteArray()
	covered.resize(body.size())
	for hides: PackedInt32Array in [outfit.hides, shoes.hides]:
		for i in hides:
			covered[i] = 1
	var skin := body.duplicate()
	for i in outfit.trim_points.size():
		skin[outfit.trim_points[i]] += outfit.trim_moves[i]
	var source := _mold.body.source
	var head := _layer(_mold.head, Part.SKIN, &"head", skin, PackedVector3Array())
	var limbs := _cut(_layer(_mold.body, Part.SKIN, &"skin", skin, PackedVector3Array()),
			func(a: int, b: int, c: int) -> bool: return covered[source[a]] + covered[source[b]] + covered[source[c]] < 3)
	var both: Array[Layer] = [head, limbs]
	head.normals = _normalized(_faces_around(skin, both))
	limbs.normals = head.normals
	for shape in LIVE:
		var moved := skin.duplicate()
		_move(moved, "live/" + shape, 1.0)
		head.live.append([moved, _normalized(_faces_around(moved, both))])
	return both


## O que se mexe com o rosto: a cabeça, os olhos, a película deles, a sobrancelha, os cílios, os
## dentes e a língua. O olho não acompanha a pálpebra: as formas dele são ele mesmo.
func _face_layers(body: PackedVector3Array, head: Layer, at: int) -> Array[Layer]:
	var eyes := _meshes["eyes"]
	var points := _worn(eyes, body, eyes.scales[at])
	var sum := 0.0
	for point in points:
		sum += point.y
	_eyes_height = sum / points.size()
	var normals := _normals(eyes, points)
	var is_film := eyes.tint
	var balls := _cut(_layer(eyes, Part.EYES, &"eyes", points, normals), func(a: int, _b: int, _c: int) -> bool: return is_film[a] == 0)
	var film := _cut(_layer(eyes, Part.OTHER, &"cornea", points, normals), func(a: int, _b: int, _c: int) -> bool: return is_film[a] == 1)
	for i in LIVE.size():
		balls.live.append([points, normals])
		film.live.append([points, normals])
	var layers: Array[Layer] = [head, balls, film]
	for kind: String in ["eyebrows", "lashes", "teeth", "tongue"]:
		var mesh := _meshes[kind]
		var still := _worn(mesh, body, mesh.scales[at])
		var layer := _layer(mesh, Part.BROWS if kind == "eyebrows" else Part.OTHER, StringName(kind), still, _normals(mesh, still))
		for shape in head.live:
			var moved := _worn(mesh, shape[0], mesh.scales[at])
			layer.live.append([moved, _normals(mesh, moved)])
		layers.append(layer)
	return layers


func _cloth_layer(kind: String, points: PackedVector3Array) -> Layer:
	var mesh := _meshes[kind]
	var layer := _layer(mesh, {"outfit": Part.OUTFIT, "shoes": Part.SHOES, "hat": Part.HAT}[kind], StringName(kind), points, _normals(mesh, points))
	layer.tint = mesh.tint
	return layer


## O calçado. Debaixo de uma calça comprida ("hem" = a altura da barra), a meia encolhe, e o que
## passa muito da barra não é desenhado.
func _shoe_layer(mesh: AvatarPieceMesh, points: PackedVector3Array, hem: float) -> Layer:
	if hem <= 0.0:
		return _cloth_layer("shoes", points)
	for i in mesh.trim_points.size():
		points[mesh.trim_points[i]] += mesh.trim_moves[i]
	var source := mesh.source
	var top := hem + 0.018
	return _cut(_cloth_layer("shoes", points), func(a: int, b: int, c: int) -> bool:
			return minf(points[source[a]].y, minf(points[source[b]].y, points[source[c]].y)) < top)


## O cabelo. Com um chapéu, cada ponto leva a altura dele acima da barra (o shader corta ali), e
## perto dela o cabelo encosta na cabeça, para um cabelo volumoso não sair por fora.
func _hair_layer(body: PackedVector3Array, at: int) -> Layer:
	var mesh := _meshes["hair"]
	var points := _worn(mesh, body, mesh.scales[at])
	var heights := PackedFloat32Array()
	if _meshes.has("hat"):
		var hat := _meshes["hat"]
		var line: Array[Vector3] = []
		for i in 3:
			line.append(body[hat.hair_line_refs[i]] + hat.hair_line_offsets[i])
		var brim := Plane(line[0], line[1], line[2])
		if brim.normal.y < 0.0:
			brim = -brim
		heights.resize(points.size())
		var bare := _worn(mesh, body, Vector3.ZERO)
		for i in points.size():
			heights[i] = brim.distance_to(points[i])
			var away := points[i] - bare[i]
			var tight := bare[i] + away * minf(1.0, 0.0035 / maxf(away.length(), 0.0001))
			points[i] = points[i].lerp(tight, smoothstep(-0.05, -0.008, heights[i]))
	var normals := _normals(mesh, points)
	if mesh.round_light:
		var middle := Vector3.ZERO
		for point in points:
			middle += point / points.size()
		for i in points.size():
			normals[i] = (points[i] - middle + Vector3(0.0, 0.02, 0.0)).normalized()
	var layer := _layer(mesh, Part.HAIR, &"hair", points, normals)
	layer.above.resize(mesh.source.size())
	for i in mesh.source.size() if not heights.is_empty() else 0:
		layer.above[i] = Vector2(heights[mesh.source[i]], 0.0)
	if heights.is_empty():
		return layer
	# O triângulo que o shader cortaria inteiro (hair.gdshader) sai da malha: o holograma, que não
	# conhece o corte, mostrava uma faixa por cima do chapéu. Sobram duas pontas na aba do "fedora".
	return _cut(layer, func(a: int, b: int, c: int) -> bool: return minf(layer.above[a].x, minf(layer.above[b].x, layer.above[c].x)) < 0.004)


## O CORPO SEM A CABEÇA: a pele abaixo do corte e o tampo do pescoço. A borda do tampo segue os
## ossos da pele; só o ponto fundo, que não é dela, segue o peito.
func _without_head(head: Layer, limbs: Layer, body: PackedVector3Array) -> Array[Layer]:
	var parts: Array[Layer] = []
	for whole: Layer in [head, limbs]:
		var above := whole.drawing.above_neck
		var part := _layer(whole.drawing, Part.SKIN, &"skin", whole.points, whole.normals)
		part.triangles = whole.triangles
		part.lods = {}
		parts.append(_cut(part, func(a: int, b: int, c: int) -> bool: return above[a] + above[b] + above[c] == 0))
	var cap := AvatarDrawing.new()
	var place: Dictionary[int, int] = {}
	for point in _mold.neck_cap:
		if not place.has(point):
			place[point] = cap.source.size()
			cap.source.append(point)
			cap.uv.append(Vector2(0.3, 0.4))
			cap.tangents.append_array([1.0, 0.0, 0.0, 1.0])
			var bones := PackedInt32Array([_mold.bone_names.find(AvatarClips.UPPER_CHEST), 0, 0, 0])
			var weights := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
			for skin: AvatarDrawing in [_mold.body, _mold.head]:
				var at := skin.source.find(point)
				if at >= 0:
					bones = skin.bones.slice(at * 4, at * 4 + 4)
					weights = skin.weights.slice(at * 4, at * 4 + 4)
					break
			cap.bones.append_array(bones)
			cap.weights.append_array(weights)
		cap.triangles.append(place[point])
	var up := PackedVector3Array()
	up.resize(body.size())
	up.fill(Vector3.UP)
	var lid := _layer(cap, Part.SKIN, &"skin", limbs.points, up)
	lid.is_cut = true
	parts.append(lid)
	return parts


# --- As malhas ---

func _put(mesh: String, layers: Array[Layer], lively: bool = false) -> void:
	var rows: Array = []
	for layer in layers:
		rows.append(_whole(layer, lively) if not layer.is_cut else _joined([layer], layer.paint, [], lively))
	_surfaces[mesh] = rows


## A superfície de uma parte inteira: quase tudo sai do desenho como está.
func _whole(layer: Layer, lively: bool) -> Array:
	var drawing := layer.drawing
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _spread(layer.points, drawing.source)
	arrays[Mesh.ARRAY_NORMAL] = _spread(layer.normals, drawing.source)
	arrays[Mesh.ARRAY_TANGENT] = drawing.tangents
	arrays[Mesh.ARRAY_TEX_UV] = drawing.uv
	if not layer.above.is_empty():
		arrays[Mesh.ARRAY_TEX_UV2] = layer.above
	arrays[Mesh.ARRAY_BONES] = drawing.bones
	arrays[Mesh.ARRAY_WEIGHTS] = drawing.weights
	arrays[Mesh.ARRAY_INDEX] = layer.triangles
	var colors := PackedColorArray()
	colors.resize(drawing.source.size())
	colors.fill(Color(0.0, layer.part / 8.0, 0.0))
	for i in layer.tint.size():
		colors[i].r = layer.tint[i]
	arrays[Mesh.ARRAY_COLOR] = colors
	var shapes: Array[Array] = []
	if lively:
		for shape in layer.live:
			shapes.append([_spread(shape[0], drawing.source), _spread(shape[1], drawing.source), drawing.tangents])
	return [arrays, shapes, layer.lods, layer.paint]


static func _spread(values: PackedVector3Array, source: PackedInt32Array) -> PackedVector3Array:
	var spread := PackedVector3Array()
	spread.resize(source.size())
	for i in source.size():
		spread[i] = values[source[i]]
	return spread


## Junta as partes numa superfície só, com os pontos que os triângulos usam e mais nenhum. Com
## "errors", ela é a leve: cada erro é uma versão. Sem eles, valem as versões da própria parte.
func _joined(layers: Array[Layer], its_paint: StringName, errors: Array[float], lively: bool = false) -> Array:
	var versions: Array[float] = errors.duplicate()
	if versions.is_empty():
		versions.append(0.0)
		versions.append_array(layers[0].lods.keys())
		versions.sort()
	var lists: Array[PackedInt32Array] = []
	for error in versions:
		lists.append(PackedInt32Array())
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var above := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var colors := PackedColorArray()
	var moved: Array[Array] = []
	for shape in LIVE if lively else ([] as Array[String]):
		moved.append([PackedVector3Array(), PackedVector3Array()])
	for layer in layers:
		var drawing := layer.drawing
		var place := PackedInt32Array()
		place.resize(drawing.source.size())
		place.fill(-1)
		var used := PackedInt32Array()
		var first := points.size()
		for i in versions.size():
			var list := lists[i]
			for corner in _version(layer, versions[i]):
				if place[corner] < 0:
					place[corner] = first + used.size()
					used.append(corner)
				list.append(place[corner])
			lists[i] = list
		var color := Color(0.0, layer.part / 8.0, 0.0)
		for corner in used:
			var point := drawing.source[corner]
			points.append(layer.points[point])
			normals.append(layer.normals[point])
			uvs.append(drawing.uv[corner])
			above.append(layer.above[corner] if not layer.above.is_empty() else Vector2.ZERO)
			for k in range(corner * 4, corner * 4 + 4):
				tangents.append(drawing.tangents[k])
				bones.append(drawing.bones[k])
				weights.append(drawing.weights[k])
			if not layer.tint.is_empty():
				color.r = layer.tint[corner]
			colors.append(color)
		for i in moved.size():
			for k in 2:
				var values: PackedVector3Array = moved[i][k]
				var from: PackedVector3Array = layer.live[i][k]
				for corner in used:
					values.append(from[drawing.source[corner]])
				moved[i][k] = values
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = above
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = lists[0]
	var lods: Dictionary[float, PackedInt32Array] = {}
	var smallest := lists[0].size()
	for i in range(1, versions.size()):
		# A versão que não é mais leve que a anterior não serve, e a Godot reclama dela.
		if not lists[i].is_empty() and lists[i].size() < smallest:
			lods[versions[i]] = lists[i]
			smallest = lists[i].size()
	var shapes: Array[Array] = []
	for shape in moved:
		shapes.append([shape[0], shape[1], tangents])
	return [arrays, shapes, lods, its_paint]


## Os triângulos da versão mais leve que ainda não passa deste erro (0 = a inteira).
static func _version(layer: Layer, error: float) -> PackedInt32Array:
	var best := 0.0
	for each in layer.lods:
		if each <= error and each > best:
			best = each
	return layer.lods[best] if best > 0.0 else layer.triangles


# --- 3. A cena (no quadro principal) ---------------------------------------------------------

func _make(tree: SceneTree) -> void:
	var paints := _materials()
	var made: Dictionary[String, ArrayMesh] = {}
	var started := Time.get_ticks_usec()
	for mesh_name in _surfaces:
		var mesh := ArrayMesh.new()
		mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		if mesh_name == "Face":
			for shape in LIVE:
				mesh.add_blend_shape(shape)
		made[mesh_name] = mesh
		for row: Array in _surfaces[mesh_name]:
			if (row[0][Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
				continue
			if Time.get_ticks_usec() - started > SLICE_MS * 1000.0:
				await tree.process_frame
				if not _is_wanted.call():
					return
				started = Time.get_ticks_usec()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, row[0], row[1], row[2])
			mesh.surface_set_material(mesh.get_surface_count() - 1, paints[row[3]])
	await tree.process_frame
	if _is_wanted.call():
		_pack(made, paints[FRONT])


## Os materiais-modelo: as pinturas desta pessoa, ainda sem as cores dela.
func _materials() -> Dictionary[StringName, ShaderMaterial]:
	var paint_of := func(kind: String) -> Texture2D: return _loaded.get(_pieces[kind].paint) as Texture2D
	var relief_of := func(kind: String) -> Texture2D: return _loaded.get(_pieces[kind].relief) as Texture2D
	var under_hat := _meshes.has("hat")
	var is_round := _meshes.has("hair") and _meshes["hair"].round_light
	var brow_strength := 1.5 if _body == "man" else 1.2
	var lights := Vector3(_pieces["outfit"].paint_light, _pieces["shoes"].paint_light, _pieces["hat"].paint_light)
	var built := {"skin_paint": _loaded[SKIN_PAINT], "face_paint": paint_of.call("face"), "face_zones": _loaded[FACE_ZONES],
			"eye_paint": paint_of.call("eyes"), "outfit_paint": paint_of.call("outfit"), "shoes_paint": paint_of.call("shoes"),
			"hat_paint": paint_of.call("hat"), "hair_strands": paint_of.call("hair"), "brow_strands": paint_of.call("eyebrows"),
			"paint_lights": lights, "brow_strength": brow_strength, "under_hat": under_hat}
	var skin := {"body_paint": _loaded[SKIN_PAINT], "pores": _loaded[PORES]}
	var paints: Dictionary[StringName, ShaderMaterial] = {
		&"skin": _material(&"skin", SKIN_SHADER, skin),
		&"head": _material(&"head", SKIN_SHADER, skin.merged({"has_face": true, "face_paint": paint_of.call("face"),
				"face_relief": relief_of.call("face"), "zones": _loaded[FACE_ZONES]})),
		&"eyes": _material(&"eyes", EYE_SHADER, {"paint": paint_of.call("eyes")}),
		&"cornea": _material(&"cornea", CORNEA_SHADER, {}),
		&"eyebrows": _material(&"eyebrows", FUZZ_SHADER, {"strands": paint_of.call("eyebrows"), "strength": brow_strength}),
		&"lashes": _material(&"lashes", FUZZ_SHADER, {"strands": paint_of.call("lashes"), "strength": 0.75 if _body == "man" else 1.0}),
		&"teeth": _material(&"teeth", MOUTH_SHADER, {"paint": paint_of.call("teeth"), "tone": Color(1.0, 0.95, 0.88)}),
		&"tongue": _material(&"tongue", MOUTH_SHADER, {"paint": paint_of.call("tongue"), "tone": Color(0.62, 0.45, 0.43)}),
		&"hair": _material(&"hair", HAIR_SHADER, {"strands": paint_of.call("hair"), "under_hat": under_hat,
				"round_light": is_round, "rough": 0.95 if is_round else 0.6}),
		&"far": _material(&"far", FAR_SHADER, built),
		&"far_hair": _material(&"far_hair", FAR_HAIR_SHADER, built.merged({"round_light": is_round})),
	}
	for kind: String in ["outfit", "shoes", "hat"]:
		paints[StringName(kind)] = _material(StringName(kind), CLOTH_SHADER, {"paint": paint_of.call(kind), "relief": relief_of.call(kind),
				"has_relief": relief_of.call(kind) != null, "tinted": true, "paint_light": _pieces[kind].paint_light,
				"rough": 0.55 if kind == "shoes" else 0.88})
	# O que o acabamento sabe vestir. A boca, os cílios e a película do olho ficam como são.
	for piece: StringName in [&"skin", &"head", &"eyes", &"eyebrows", &"hair", &"outfit", &"shoes", &"hat", &"far", &"far_hair"]:
		paints[piece].set_meta(BUILT, built)
	# A ordem de quem está transparente: a frente, o que é opaco e, por cima, os fios e a película.
	paints[FRONT] = _material(FRONT, FRONT_SHADER, built)
	paints[FRONT].render_priority = -2
	for piece: StringName in [&"skin", &"head", &"eyes", &"teeth", &"tongue", &"outfit", &"shoes", &"hat", &"far"]:
		paints[piece].render_priority = -1
	return paints


static func _material(piece: StringName, shader: Shader, values: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	for value: String in values:
		if values[value] != null:
			material.set_shader_parameter(value, values[value])
	material.set_meta(PIECE, piece)
	return material


func _pack(made: Dictionary[String, ArrayMesh], front: ShaderMaterial) -> void:
	var top := Node3D.new()
	top.name = "Avatar"
	var card := AvatarCharacter.new()
	card.id = key
	card.height = AvatarSpec.height_of(_number("height"))
	card.eyes = card.height * _eyes_height / _top_height * AvatarModel.STANDING
	# Aqui, e não numa constante: numa constante a Godot (4.7.2) guarda uma Array comum no lugar da
	# PackedStringArray, e o AvatarFace, que confia no tipo, a derruba.
	card.face_shapes = {"blink": PackedStringArray(["blink_left", "blink_right"]), "a": PackedStringArray(["a"])}
	var skeleton := Skeleton3D.new()
	skeleton.name = "GeneralSkeleton"  # os clipes acham o esqueleto por este nome
	top.add_child(skeleton)
	skeleton.owner = top
	skeleton.unique_name_in_owner = true
	for i in _rests.size():
		skeleton.add_bone(_mold.bone_names[i])
		skeleton.set_bone_parent(i, _mold.bone_parents[i])
		skeleton.set_bone_rest(i, _rests[i])
	skeleton.reset_bone_poses()
	skeleton.motion_scale = _hips_height
	var skin := _skin(skeleton, [])
	# Sem a cabeça, o que pesa no pescoço e nela segue o peito: a gola não vira com o olhar.
	var chest_skin := _skin(skeleton, [AvatarClips.NECK, AvatarClips.HEAD])
	# O que não aparece é uma malha vazia: quem percorre as malhas do corpo não precisa testar null.
	var nothing := ArrayMesh.new()
	var no_head: Dictionary[String, Array] = {"Face": [nothing, skin], "Skin": [made["Cut"], chest_skin],
			"Cloth": [made["Cloth"], chest_skin], "Hair": [nothing, skin], "Far": [nothing, skin]}
	for mesh_name in no_head:
		var instance := MeshInstance3D.new()
		instance.name = mesh_name
		instance.mesh = made[mesh_name]
		instance.skin = skin
		instance.custom_aabb = ROOM
		# Sem margem: com ela, quem nasce a essa distância não veria nenhuma das duas.
		if mesh_name == "Far":
			instance.visibility_range_begin = FAR_FROM
		else:
			instance.visibility_range_end = FAR_FROM
		instance.set_meta(NO_HEAD, no_head[mesh_name])
		skeleton.add_child(instance)
		instance.owner = top
		instance.skeleton = ^".."
	scene = PackedScene.new()
	scene.pack(top)
	scene.set_meta(AvatarModel.CARD, card)
	scene.set_meta(AvatarModel.LAP, _lap)
	scene.set_meta(FRONT, front)
	scene.set_meta(SOURCES, _loaded.values())
	top.free()


## Como a malha se prende aos ossos. Os "to_chest" se prendem ao peito.
func _skin(skeleton: Skeleton3D, to_chest: Array[StringName]) -> Skin:
	var skin := Skin.new()
	for i in skeleton.get_bone_count():
		var bone := skeleton.find_bone(AvatarClips.UPPER_CHEST) if skeleton.get_bone_name(i) in to_chest else i
		skin.add_bind(bone, skeleton.get_bone_global_rest(bone).affine_inverse())
	return skin
