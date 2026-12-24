class_name VrmReader
extends RefCounted
## LER UM VRM (Fase 25.17): o avatar que a pessoa traz de fora, em VRM 0.x ou 1.0, vira um corpo
## no mesmo formato dos personagens da galeria. É a conversão do tools/blender/avatar_vrm.py,
## feita com o hub rodando.
##
##   VrmReader.inspect(path)            confere e diz o que há no arquivo, sem montar nada
##   await VrmReader.load_model(path)   confere de novo e monta, fora da thread principal
##
## O ARQUIVO É DADO DE FORA, e nada aqui confia nele:
##   - cada número do JSON passa por _number(): tipo e faixa. Um erro para a leitura (_fail);
##   - tudo o que aponta para dentro do arquivo é conferido contra o tamanho dele ANTES de ler;
##   - o GLTFDocument da Godot não é usado: a malha, os ossos e os materiais são montados aqui, só
##     com os campos conhecidos. Da Godot, só os leitores de PNG e de JPG veem bytes do arquivo,
##     e o tamanho da imagem é lido antes, do cabeçalho dela;
##   - nenhum texto do arquivo vira nome de nó, de osso ou caminho. O nome, o autor e a licença
##     saem limpos e cortados, só para mostrar.

const MAX_BYTES: int = 100 * 1024 * 1024
## O JSON do maior avatar da amostra tem 131 KB. A profundidade quem limita é a Godot (1024).
const MAX_JSON: int = 4 * 1024 * 1024
const MAX_TRIANGLES: int = 150000
const MAX_BONES: int = 512
const MAX_MATERIALS: int = 32
const MAX_IMAGES: int = 64
const MAX_IMAGE_SIDE: int = 4096
## O maior lado (px) de uma imagem depois de aberta, e quantos pontos todas juntas podem ter: o
## excesso encolhe todas pela metade. São 8 imagens inteiras, uns 170 MB na placa de vídeo.
const IMAGE_SIDE: int = 2048
const IMAGE_BUDGET: int = 8 * 2048 * 2048
## O que não tem limite combinado, só um teto contra o absurdo.
const MAX_POINTS: int = MAX_TRIANGLES * 3
const MAX_NODES: int = 8192
const MAX_LIST: int = 32768
const MAX_PRIMITIVES: int = 1024
const MAX_JPG_SEGMENTS: int = 1000
const MAX_FACE_BINDS: int = 32
const MAX_SPRINGS: int = 256
## Quanto (s) a montagem pode levar. Os maiores da amostra levam menos de um segundo.
const MAX_SECONDS: float = 30.0
const MAX_TEXT: int = 80
const FAR: float = 1000000.0
## No 0.x, o último osso do cabelo também balança: ele tem uma ponta invisível deste tamanho (m).
const V0_TIP: float = 0.07
## Depois de ajustado, nada do corpo fica mais longe (m) do quadril do que isto.
const MAX_REACH: float = 10.0
## Um osso do braço ou da perna mais curto (m) que isto não dobra.
const MIN_LIMB: float = 0.01
## O TETO DA PINTURA: quanto reflete, no máximo, a parte mais clara (98% da área fica abaixo).
const PAINT_CEILING: float = 0.55
## A força máxima da luz própria: abaixo de 1, o brilho do céu (glow) não a espalha.
const EMISSION_MAX: float = 0.5
## Uma forma do rosto que mexe menos (m) que isto é como não ter.
const STILL: float = 0.001

## Os motivos da recusa: o código, para o programa, e a frase, para a tela.
const REASONS: Dictionary[String, String] = {
	"abrir": "O arquivo não abriu.",
	"grande": "O arquivo passa de 100 MB.",
	"nao_vrm": "Este arquivo não é um avatar VRM.",
	"cortado": "O arquivo está incompleto. Baixe ou exporte de novo.",
	"estragado": "O arquivo está estragado: os números dele não batem.",
	"externo": "O avatar depende de outros arquivos ou de um endereço. O hub só abre um VRM completo, num arquivo só.",
	"recurso": "O avatar usa um recurso que o hub não conhece.",
	"triangulos": "O avatar tem triângulos demais (o limite é 150 mil).",
	"ossos": "O avatar tem ossos demais (o limite é 512).",
	"materiais": "O avatar tem materiais demais (o limite é 32).",
	"imagens": "O avatar tem imagens demais (o limite é 64).",
	"imagem_grande": "Uma imagem do avatar é grande demais (o limite é 4096 pontos de lado).",
	"imagem": "Uma imagem do avatar está estragada, ou não é PNG nem JPG.",
	"sem_ossos": "Faltam ossos do corpo (quadril, coluna, cabeça, braços e pernas), ou eles estão fora do lugar.",
	"medidas": "As medidas do corpo não fazem sentido.",
	"demorado": "O avatar é pesado demais para o hub abrir.",
}
const KNOWN_EXTENSIONS: Array[String] = ["VRM", "VRMC_vrm", "VRMC_materials_mtoon", "VRMC_springBone",
		"VRMC_node_constraint", "KHR_materials_unlit", "KHR_texture_transform", "KHR_materials_emissive_strength"]

## Os que todo corpo tem de ter. Os outros que o hub usa são criados quando faltam.
const REQUIRED_BONES: Array[StringName] = [
	AvatarClips.HIPS, AvatarClips.SPINE, AvatarClips.HEAD,
	AvatarClips.LEFT_UPPER_ARM, AvatarClips.LEFT_LOWER_ARM, AvatarClips.LEFT_HAND,
	AvatarClips.RIGHT_UPPER_ARM, AvatarClips.RIGHT_LOWER_ARM, AvatarClips.RIGHT_HAND,
	AvatarClips.LEFT_UPPER_LEG, AvatarClips.LEFT_LOWER_LEG, AvatarClips.LEFT_FOOT,
	AvatarClips.RIGHT_UPPER_LEG, AvatarClips.RIGHT_LOWER_LEG, AvatarClips.RIGHT_FOOT,
]
## Os que não podem ter comprimento zero: de onde a onde.
const LIMBS: Array[Array] = [
	[AvatarClips.HIPS, AvatarClips.HEAD],
	[AvatarClips.LEFT_UPPER_ARM, AvatarClips.RIGHT_UPPER_ARM], [AvatarClips.LEFT_UPPER_LEG, AvatarClips.RIGHT_UPPER_LEG],
	[AvatarClips.LEFT_UPPER_ARM, AvatarClips.LEFT_LOWER_ARM], [AvatarClips.LEFT_LOWER_ARM, AvatarClips.LEFT_HAND],
	[AvatarClips.RIGHT_UPPER_ARM, AvatarClips.RIGHT_LOWER_ARM], [AvatarClips.RIGHT_LOWER_ARM, AvatarClips.RIGHT_HAND],
	[AvatarClips.LEFT_UPPER_LEG, AvatarClips.LEFT_LOWER_LEG], [AvatarClips.LEFT_LOWER_LEG, AvatarClips.LEFT_FOOT],
	[AvatarClips.RIGHT_UPPER_LEG, AvatarClips.RIGHT_LOWER_LEG], [AvatarClips.RIGHT_LOWER_LEG, AvatarClips.RIGHT_FOOT],
]
## O nome do rosto no VRM → o do hub. O 0.x e o 1.0 usam nomes diferentes para as vogais.
const EXPRESSIONS: Dictionary[String, String] = {
	"blink": "blink", "a": "a", "e": "e", "i": "i", "o": "o", "u": "u",
	"aa": "a", "ee": "e", "ih": "i", "oh": "o", "ou": "u",
	# Um olho de cada vez: juntos, valem para quem não tem o piscar dos dois.
	"blink_l": "wink", "blink_r": "wink", "blinkleft": "wink", "blinkright": "wink",
}

const UBYTE: int = 5121
const USHORT: int = 5123
const UINT: int = 5125
const FLOAT: int = 5126
const COMPONENT_SIZE: Dictionary[int, int] = {5120: 1, UBYTE: 1, 5122: 2, USHORT: 2, UINT: 4, FLOAT: 4}
const PARTS: Dictionary[String, int] = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT2": 4, "MAT3": 9, "MAT4": 16}


## Onde uma lista de números mora no arquivo (um "accessor"), já conferido.
class Numbers:
	var count: int
	var component: int
	var parts: int
	## Quantos bytes tem cada item, onde começa o primeiro (-1 = tudo zero) e de quanto em quanto.
	var size: int
	var at: int = -1
	var stride: int
	## Os itens trocados por cima (sparse): quantos, os números deles e os valores.
	var patched: int = 0
	var patch_component: int
	var patch_index_at: int
	var patch_value_at: int


## Uma parte de uma malha, com um material. Os números são os dos accessors (-1 = não tem).
class Part:
	var material: int
	var triangles: int
	var indices: int
	var points: int
	var normals: int
	var uvs: int
	var joints: int
	var weights: int
	var targets: Array[Dictionary]


## Um osso do corpo novo. O node é o do arquivo (-1 = criado aqui).
class Bone:
	var name: StringName
	var parent: Bone
	var at: Vector3
	var node: int = -1
	var index: int


## Tudo o que se desenha com um material, em pé e na pose de descanso.
class Surface:
	var points: PackedVector3Array
	var normals: PackedVector3Array
	var uvs: PackedVector2Array
	## Quatro ossos e quatro pesos por ponto.
	var bones: PackedInt32Array
	var weights: PackedFloat32Array
	var indices: PackedInt32Array
	## A expressão → [quanto cada ponto anda, quanto a normal muda].
	var shapes: Dictionary[String, Array] = {}


## A hora (ms) em que a montagem desiste.
var _deadline: int
## O motivo da primeira recusa ("" = tudo certo até aqui).
var _code: String = ""
## O que o load_model devolve. Já nasce recusa: vale se a leitura parar no meio.
var _result: Dictionary = _refusal("estragado")

var _file: FileAccess
## O arquivo inteiro (só no load_model). A conferência e a montagem leem os mesmos bytes.
var _bytes: PackedByteArray
var _json: Dictionary
## Onde começa a parte binária, e o tamanho dela.
var _bin_at: int
var _bin_size: int

var _view_at: PackedInt64Array
var _view_size: PackedInt64Array
var _view_stride: PackedInt64Array
var _numbers: Array[Numbers] = []
## Por imagem: [onde, quantos bytes, largura e altura].
var _images: Array[Array] = []
var _textures: PackedInt32Array
var _materials: Array[Dictionary] = []

var _parents: PackedInt32Array
var _children: Array[PackedInt32Array] = []
## O lugar de cada nó na pose de descanso, e a ordem em que os pais vêm antes dos filhos.
var _world: Array[Transform3D] = []
var _order: Array[int] = []
var _mesh_of: PackedInt32Array
var _skin_of: PackedInt32Array
var _skins: Array[Dictionary] = []
var _meshes: Array[Array] = []
var _triangles: int = 0

var _is_v1: bool
var _vrm: Dictionary
## O nome humanoide → o nó, e os nós que viram ossos (o quadril e tudo abaixo dele).
var _humanoid: Dictionary[StringName, int] = {}
var _body_nodes: Dictionary[int, bool] = {}
## A expressão → {(malha, forma): força}.
var _faces: Dictionary[String, Dictionary] = {}

var _bones: Array[Bone] = []
var _bone_named: Dictionary[StringName, Bone] = {}
var _bone_of_node: Dictionary[int, Bone] = {}
var _surfaces: Dictionary[int, Surface] = {}
var _pictures: Dictionary[int, Image] = {}
var _picture_textures: Dictionary[int, ImageTexture] = {}


# --- Para quem usa ---------------------------------------------------------------------------

## CONFERE o arquivo, lendo só o cabeçalho e o JSON (e o começo de cada imagem). Devolve "ok" e
## o que está escrito nele: "name", "author", "license", "version" ("0.x" ou "1.0") e os números
## "bytes", "triangles", "bones", "materials" e "images". Se recusou: "ok" falso, "code" e "reason".
## Leva de 3 a 15 ms num avatar comum, e até meio segundo num arquivo feito para dar trabalho.
## Não toca em nó nenhum: quem não pode esperar chama de outra thread.
static func inspect(path: String) -> Dictionary:
	var reader := VrmReader.new()
	reader._open(path, false)
	reader._check()
	return reader._report() if reader._code.is_empty() else _refusal(reader._code)


## CONFERE TUDO DE NOVO E MONTA, com o trabalho numa thread do hub. Devolve o mesmo que o
## inspect(), e mais:
##   "scene"      PackedScene, igual à de um personagem (AvatarModel.from_scene);
##   "character"  AvatarCharacter com a altura, o rosto, o nome e a licença (sem id nem arquivo);
##   "springs"    o balanço do cabelo e da roupa, já nas medidas do hub (_read_springs). A cena já o
##                leva junto (AvatarSway.META): quem veste o corpo não precisa entregá-lo.
static func load_model(path: String) -> Dictionary:
	AvatarClips.library()  # a primeira carga dela é aqui, e não na outra thread
	var reader := VrmReader.new()
	var task := WorkerThreadPool.add_task(reader._work.bind(path), false, "Ler um VRM")
	var tree := Engine.get_main_loop() as SceneTree
	while not WorkerThreadPool.is_task_completed(task):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	return reader._result


static func _refusal(code: String) -> Dictionary:
	return {"ok": false, "code": code, "reason": REASONS[code]}


func _work(path: String) -> void:
	_open(path, true)
	_check()
	var made := _build() if _code.is_empty() else {}
	if _code.is_empty():
		made.merge(_report())
		_result = made
	else:
		_result = _refusal(_code)


func _report() -> Dictionary:
	var report := {"ok": true, "code": "", "reason": "", "version": "1.0" if _is_v1 else "0.x",
			"bytes": _bin_at + _bin_size, "triangles": _triangles, "bones": _body_nodes.size(),
			"materials": _materials.size(), "images": _images.size()}
	var meta := _loose(_vrm, "meta")
	if _is_v1:
		var authors: Variant = meta.get("authors")
		report["name"] = _text(meta.get("name"))
		report["author"] = _text(authors[0]) if authors is Array and not (authors as Array).is_empty() else ""
		report["license"] = _text(meta.get("licenseUrl"))
	else:
		report["name"] = _text(meta.get("title"))
		report["author"] = _text(meta.get("author"))
		report["license"] = _text(meta.get("licenseName"))
		if report["license"] in ["", "Other"]:
			report["license"] = _text(meta.get("otherLicenseUrl"))
	return report


## Um texto do arquivo, só para mostrar: numa linha, cortado e sem os sinais invisíveis (os que
## viram a escrita ao contrário, por exemplo).
static func _text(value: Variant) -> String:
	if not value is String:
		return ""
	var clean := ""
	for letter in (value as String).left(MAX_TEXT * 4):
		var code := letter.unicode_at(0)
		if code < 32 or (code >= 0x7F and code < 0xA0) or (code >= 0x200B and code <= 0x200F) \
				or (code >= 0x2028 and code <= 0x202E) or (code >= 0x2060 and code <= 0x206F) or code == 0xFEFF:
			clean += " "
		else:
			clean += letter
	return clean.strip_edges().left(MAX_TEXT)


# --- Conferir campo a campo ------------------------------------------------------------------

func _fail(code: String) -> void:
	if _code.is_empty():
		_code = code


## Um campo que falta, ou null, é o mesmo que não ter. (Um NaN não passa: nada é maior que ele.)
func _number(from: Dictionary, key: String, fallback: float, low: float, high: float) -> float:
	var value: Variant = from.get(key)
	if value == null:
		return fallback
	if not (value is float or value is int) or not (value >= low and value <= high):
		_fail("estragado")
		return fallback
	return float(value)


## Um número de 0 a 1. O que passa um pouco (1,0000001) vale como a ponta, e não recusa o avatar.
func _share(from: Dictionary, key: String, fallback: float) -> float:
	return clampf(_number(from, key, fallback, -FAR, FAR), 0.0, 1.0)


func _whole(from: Dictionary, key: String, fallback: int, low: int, high: int) -> int:
	var value := _number(from, key, fallback, low, high)
	if value != floorf(value):
		_fail("estragado")
	return int(value)


## Uma quantidade de bytes ou de itens: nunca negativa, nem maior que o maior arquivo.
func _size(from: Dictionary, key: String, fallback: int = 0) -> int:
	return _whole(from, key, fallback, 0, MAX_BYTES)


## O número de uma coisa numa lista com "count" delas (-1 = o campo não existe).
func _index(from: Dictionary, key: String, count: int) -> int:
	return _whole(from, key, -1, 0, count - 1)


func _object(from: Dictionary, key: String) -> Dictionary:
	var value: Variant = from.get(key)
	if value == null:
		return {}
	if not value is Dictionary:
		_fail("estragado")
		return {}
	return value


## O mesmo, para o que é só enfeite: o tipo errado vale como não ter.
static func _loose(from: Dictionary, key: String) -> Dictionary:
	var value: Variant = from.get(key)
	return value if value is Dictionary else {}


func _list(from: Dictionary, key: String) -> Array:
	var value: Variant = from.get(key)
	if value == null:
		return []
	if not value is Array or (value as Array).size() > MAX_LIST:
		_fail("estragado")
		return []
	return value


func _objects(from: Dictionary, key: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for value: Variant in _list(from, key):
		if not value is Dictionary:
			_fail("estragado")
			return []
		found.append(value)
	return found


## Uma lista de números de coisas, cada um de 0 a count - 1.
func _indices_in(from: Dictionary, key: String, count: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	for value: Variant in _list(from, key):
		var each := _index({"i": value}, "i", count)
		if each < 0:
			_fail("estragado")
			return PackedInt32Array()
		found.append(each)
	return found


## Uma lista com exatamente estes tantos números.
func _reals(from: Dictionary, key: String, fallback: Array[float]) -> Array[float]:
	var values := _list(from, key)
	if values.is_empty():
		return fallback
	if values.size() != fallback.size():
		_fail("estragado")
		return fallback
	var found: Array[float] = []
	for value: Variant in values:
		found.append(_number({"n": value}, "n", 0.0, -FAR, FAR))
	return found


# --- O cabeçalho -----------------------------------------------------------------------------

func _open(path: String, whole: bool) -> void:
	_file = FileAccess.open(path, FileAccess.READ)
	if _file == null:
		return _fail("abrir")
	var length := _file.get_length()
	if length > MAX_BYTES:
		return _fail("grande")
	if whole:
		_bytes = _file.get_buffer(length)
		_file = null
		if _bytes.size() != length:
			return _fail("abrir")
	var head := _slice(0, mini(length, 20))
	if head.size() < 8 or head.slice(0, 4).get_string_from_ascii() != "glTF" or head.decode_u32(4) != 2:
		return _fail("nao_vrm")
	if head.size() < 20 or head.decode_u32(8) > length:
		return _fail("cortado")
	length = head.decode_u32(8)
	var json_size := head.decode_u32(12)
	if head.slice(16, 20).get_string_from_ascii() != "JSON" or json_size > MAX_JSON:
		return _fail("estragado")
	if 20 + json_size > length:
		return _fail("cortado")
	var parser := JSON.new()
	if parser.parse(_slice(20, json_size).get_string_from_utf8()) != OK or not parser.data is Dictionary:
		return _fail("estragado")
	_json = parser.data
	if 28 + json_size > length:
		return
	var chunk := _slice(20 + json_size, 8)
	_bin_at = 28 + json_size
	_bin_size = chunk.decode_u32(0)
	if chunk.decode_u32(4) != 0x004E4942:
		return _fail("estragado")
	if _bin_at + _bin_size > length:
		_fail("cortado")


## Um pedaço do arquivo. Quem chama já conferiu que ele cabe.
func _slice(at: int, count: int) -> PackedByteArray:
	if _file == null:
		return _bytes.slice(at, at + count)
	_file.seek(at)
	return _file.get_buffer(count)


# --- A conferência ---------------------------------------------------------------------------

## Cada parte parte do que a anterior conferiu; a primeira recusa para tudo.
func _check() -> void:
	for step: Callable in [_check_kind, _check_buffers, _check_numbers, _check_images, _check_nodes,
			_check_skins, _check_meshes, _check_humanoid, _check_faces]:
		if not _code.is_empty():
			return
		step.call()


func _check_kind() -> void:
	for name: Variant in _list(_json, "extensionsRequired"):
		if not name is String or not name in KNOWN_EXTENSIONS:
			return _fail("recurso")
	var extensions := _object(_json, "extensions")
	_is_v1 = extensions.has("VRMC_vrm")
	_vrm = _object(extensions, "VRMC_vrm" if _is_v1 else "VRM")
	if _vrm.is_empty():
		_fail("nao_vrm")


func _check_buffers() -> void:
	var buffers := _objects(_json, "buffers")
	for each: Dictionary in buffers + _objects(_json, "images"):
		if each.has("uri"):
			return _fail("externo")
	if buffers.size() != 1 or _whole(buffers[0], "byteLength", 0, 1, MAX_BYTES) > _bin_size:
		return _fail("estragado")
	var end := _size(buffers[0], "byteLength")
	for view in _objects(_json, "bufferViews"):
		var at := _size(view, "byteOffset")
		var size := _size(view, "byteLength")
		if _index(view, "buffer", 1) != 0 or size < 1 or at + size > end:
			return _fail("estragado")
		_view_at.append(_bin_at + at)
		_view_size.append(size)
		_view_stride.append(_size(view, "byteStride"))


## Onde começa um pedaço de uma bufferView, ou -1 se os itens não cabem nela.
func _place(from: Dictionary, count: int, size: int, stride: int) -> int:
	var view := _index(from, "bufferView", _view_at.size())
	var at := _size(from, "byteOffset")
	if view < 0 or at + stride * (count - 1) + size > _view_size[view]:
		_fail("estragado")
		return -1
	return _view_at[view] + at


func _check_numbers() -> void:
	for each in _objects(_json, "accessors"):
		var n := Numbers.new()
		n.count = _whole(each, "count", 0, 1, MAX_BYTES)
		n.component = _whole(each, "componentType", 0, 0, 65535)
		var kind: Variant = each.get("type")
		if n.count < 1 or not COMPONENT_SIZE.has(n.component) or not kind is String or not PARTS.has(kind):
			return _fail("estragado")
		n.parts = PARTS[kind]
		n.size = COMPONENT_SIZE[n.component] * n.parts
		n.stride = n.size
		if each.has("bufferView"):
			var view := _index(each, "bufferView", _view_at.size())
			if view >= 0 and _view_stride[view] > 0:
				n.stride = _view_stride[view]
			if n.stride < n.size:
				return _fail("estragado")
			n.at = _place(each, n.count, n.size, n.stride)
		elif n.count > MAX_POINTS:  # só zeros: não ocupa lugar no arquivo, mas ocupa na memória
			return _fail("estragado")
		var sparse := _object(each, "sparse")
		if not sparse.is_empty():
			n.patched = _whole(sparse, "count", 0, 1, n.count)
			var where := _object(sparse, "indices")
			n.patch_component = _whole(where, "componentType", 0, 0, 65535)
			if n.patched < 1 or not n.patch_component in [UBYTE, USHORT, UINT]:
				return _fail("estragado")
			var size := COMPONENT_SIZE[n.patch_component]
			n.patch_index_at = _place(where, n.patched, size, size)
			n.patch_value_at = _place(_object(sparse, "values"), n.patched, n.size, n.size)
		if not _code.is_empty():
			return
		_numbers.append(n)


func _check_images() -> void:
	var images := _objects(_json, "images")
	if images.size() > MAX_IMAGES:
		return _fail("imagens")
	for image in images:
		var view := _index(image, "bufferView", _view_at.size())
		if view < 0:
			return _fail("estragado")
		var size := _image_size(_view_at[view], _view_size[view])
		if size.x < 1 or size.y < 1:
			return _fail("imagem")
		if maxi(size.x, size.y) > MAX_IMAGE_SIDE:
			return _fail("imagem_grande")
		_images.append([_view_at[view], _view_size[view], size])
	for texture in _objects(_json, "textures"):
		_textures.append(_index(texture, "source", _images.size()))
	_materials = _objects(_json, "materials")
	if _materials.size() > MAX_MATERIALS:
		_fail("materiais")


## A largura e a altura escritas no começo da imagem (zero = não é PNG nem JPG).
func _image_size(at: int, length: int) -> Vector2i:
	var head := _slice(at, mini(length, 24))
	if head.size() < 24:
		return Vector2i.ZERO
	if head.slice(0, 8).hex_encode() == "89504e470d0a1a0a" and head.slice(12, 16).get_string_from_ascii() == "IHDR":
		return Vector2i(_big(head, 16, 4), _big(head, 20, 4))
	if head[0] != 0xFF or head[1] != 0xD8:
		return Vector2i.ZERO
	# O JPG é uma fila de pedaços; o tamanho está no que descreve o quadro (SOF).
	var here := 2
	for i in MAX_JPG_SEGMENTS:
		if here + 9 > length:
			break
		var piece := _slice(at + here, 9)
		if piece[0] != 0xFF:
			break
		if piece[1] >= 0xC0 and piece[1] <= 0xCF and not piece[1] in [0xC4, 0xC8, 0xCC]:
			return Vector2i(_big(piece, 7, 2), _big(piece, 5, 2))
		here += 2 + maxi(_big(piece, 2, 2), 2) if piece[1] != 0xFF else 1
	return Vector2i.ZERO


static func _big(bytes: PackedByteArray, at: int, count: int) -> int:
	var value := 0
	for i in count:
		value = value * 256 + bytes[at + i]
	return value


func _check_nodes() -> void:
	var nodes := _objects(_json, "nodes")
	if nodes.size() > MAX_NODES:
		return _fail("ossos")
	_parents.resize(nodes.size())
	_parents.fill(-1)
	var mesh_count := _list(_json, "meshes").size()
	var skin_count := _list(_json, "skins").size()
	for i in nodes.size():
		var children := _indices_in(nodes[i], "children", nodes.size())
		for child in children:
			if _parents[child] >= 0:
				return _fail("estragado")
			_parents[child] = i
		_children.append(children)
		_world.append(_local_transform(nodes[i]))
		_mesh_of.append(_index(nodes[i], "mesh", mesh_count))
		_skin_of.append(_index(nodes[i], "skin", skin_count))
	for i in nodes.size():
		if _parents[i] < 0:
			_order.append(i)
	for node in _order:  # a lista cresce enquanto é lida: os filhos entram no fim
		for child in _children[node]:
			_order.append(child)
		if _parents[node] >= 0:
			_world[node] = _world[_parents[node]] * _world[node]
	# Quem ficou de fora está num laço, que não tem começo.
	if _order.size() != nodes.size():
		_fail("estragado")


func _local_transform(node: Dictionary) -> Transform3D:
	if node.has("matrix"):
		return _to_transform(PackedFloat32Array(_reals(node, "matrix",
				[1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0])), 0)
	var at := _reals(node, "translation", [0.0, 0.0, 0.0])
	var turn := _reals(node, "rotation", [0.0, 0.0, 0.0, 1.0])
	var grow := _reals(node, "scale", [1.0, 1.0, 1.0])
	var rotation := Quaternion(turn[0], turn[1], turn[2], turn[3])
	rotation = rotation.normalized() if rotation.length_squared() > 0.000001 else Quaternion.IDENTITY
	return Transform3D(Basis(rotation) * Basis.from_scale(Vector3(grow[0], grow[1], grow[2])), Vector3(at[0], at[1], at[2]))


static func _to_transform(m: PackedFloat32Array, i: int) -> Transform3D:
	return Transform3D(Vector3(m[i], m[i + 1], m[i + 2]), Vector3(m[i + 4], m[i + 5], m[i + 6]),
			Vector3(m[i + 8], m[i + 9], m[i + 10]), Vector3(m[i + 12], m[i + 13], m[i + 14]))


func _check_skins() -> void:
	for skin in _objects(_json, "skins"):
		var joints := _indices_in(skin, "joints", _parents.size())
		if joints.size() > MAX_BONES:
			return _fail("ossos")
		var inverse := _index(skin, "inverseBindMatrices", _numbers.size())
		if joints.is_empty() or (inverse >= 0 and not _is_kind(inverse, [FLOAT], 16, joints.size())):
			return _fail("estragado")
		_skins.append({"joints": joints, "inverse": inverse})


## Este accessor tem este tipo de número e estes tantos itens (pelo menos)?
func _is_kind(index: int, components: Array[int], parts: int, count: int) -> bool:
	var n := _numbers[index]
	return n.component in components and n.parts == parts and n.count >= count


## O accessor de um dos dados de cada ponto (-1 = não tem), já com o tipo e a quantidade certos.
func _point_data(from: Dictionary, name: String, components: Array[int], parts: int, count: int) -> int:
	var index := _index(from, name, _numbers.size())
	if index >= 0 and not (_is_kind(index, components, parts, count) and _numbers[index].count == count):
		_fail("estragado")
		return -1
	return index


func _check_meshes() -> void:
	var parts := 0
	var in_mesh := PackedInt64Array()
	for mesh in _objects(_json, "meshes"):
		var found: Array[Part] = []
		var triangles := 0
		for each in _objects(mesh, "primitives"):
			parts += 1
			var part := _check_part(each)
			if parts > MAX_PRIMITIVES:
				_fail("estragado")
			if not _code.is_empty():
				return
			found.append(part)
			triangles += part.triangles
		_meshes.append(found)
		in_mesh.append(triangles)
	if not _code.is_empty():
		return
	for mesh in _mesh_of:
		if mesh >= 0:
			_triangles += in_mesh[mesh]
	if _triangles > MAX_TRIANGLES:
		_fail("triangulos")
	elif _triangles == 0:
		_fail("estragado")


func _check_part(each: Dictionary) -> Part:
	var part := Part.new()
	var data := _object(each, "attributes")
	part.points = _index(data, "POSITION", _numbers.size())
	if part.points < 0 or not _is_kind(part.points, [FLOAT], 3, 3) or _whole(each, "mode", 4, 0, 6) != 4:
		_fail("estragado")
		return part
	var count := _numbers[part.points].count
	part.normals = _point_data(data, "NORMAL", [FLOAT], 3, count)
	part.joints = _point_data(data, "JOINTS_0", [UBYTE, USHORT], 4, count)
	part.weights = _point_data(data, "WEIGHTS_0", [FLOAT, UBYTE, USHORT], 4, count)
	part.material = _index(each, "material", _materials.size())
	part.uvs = _point_data(data, "TEXCOORD_%d" % _paint_place(part.material).channel, [FLOAT, UBYTE, USHORT], 2, count)
	part.targets = _objects(each, "targets")
	part.indices = _index(each, "indices", _numbers.size())
	var corners := count
	if part.indices >= 0:
		corners = _numbers[part.indices].count
		if not _is_kind(part.indices, [UBYTE, USHORT, UINT], 1, 3):
			_fail("estragado")
	if corners % 3 != 0:
		_fail("estragado")
	part.triangles = corners / 3
	if part.triangles > MAX_TRIANGLES:
		_fail("triangulos")
	elif count > MAX_POINTS:
		_fail("estragado")
	return part


# --- O corpo e o rosto -----------------------------------------------------------------------

func _check_humanoid() -> void:
	var profile := SkeletonProfileHumanoid.new()
	var named: Dictionary[StringName, int] = {}
	var given: Array[Dictionary] = []
	if _is_v1:
		var bones := _object(_object(_vrm, "humanoid"), "humanBones")
		for name: Variant in bones:
			given.append({"bone": name, "node": _object(bones, name).get("node")})
	else:
		given = _objects(_object(_vrm, "humanoid"), "humanBones")
	for each in given:
		var bone: Variant = each.get("bone")
		var node := _whole(each, "node", -1, -1, _parents.size() - 1)
		if not bone is String or (bone as String).is_empty() or node < 0:
			continue
		var name := (bone as String).left(1).to_upper() + (bone as String).substr(1)
		if not _is_v1:  # o VRM 0.x conta os ossos do polegar um adiante
			name = name.replace("ThumbProximal", "ThumbMetacarpal").replace("ThumbIntermediate", "ThumbProximal")
		if profile.find_bone(name) >= 0:
			named[StringName(name)] = node
	if not _code.is_empty():
		return
	# Cada osso tem de vir, na árvore, do osso que vem antes dele no corpo. O que não é
	# obrigatório e está fora do lugar deixa de ter nome, e fica como um osso qualquer.
	for i in profile.bone_size:
		var name := profile.get_bone_name(i)
		if not named.has(name):
			continue
		var above := profile.get_bone_parent(i)
		while not above.is_empty() and not _humanoid.has(above):
			above = profile.get_bone_parent(profile.find_bone(above))
		if above.is_empty() and name == AvatarClips.HIPS or not above.is_empty() and _comes_from(named[name], _humanoid[above]):
			_humanoid[name] = named[name]
	for name in REQUIRED_BONES:
		if not _humanoid.has(name):
			return _fail("sem_ossos")
	var hips := _humanoid[AvatarClips.HIPS]
	for node in _order:  # os pais vêm primeiro
		if node == hips or _body_nodes.has(_parents[node]):
			_body_nodes[node] = true
	if _body_nodes.size() > MAX_BONES:
		_fail("ossos")


func _comes_from(node: int, above: int) -> bool:
	node = _parents[node]
	while node >= 0 and node != above:
		node = _parents[node]
	return node >= 0


## Acha o piscar e a boca, e confere as formas que eles usam em cada malha.
func _check_faces() -> void:
	if _is_v1:
		var preset := _object(_object(_vrm, "expressions"), "preset")
		for name: Variant in preset:
			for bind in _objects(_object(preset, name), "morphTargetBinds"):
				var node := _index(bind, "node", _parents.size())
				_add_face(name, _mesh_of[node] if node >= 0 else -1, bind, 1.0)
	else:
		for group in _objects(_object(_vrm, "blendShapeMaster"), "blendShapeGroups"):
			var name: Variant = group.get("presetName")
			if not name is String or name in ["", "unknown"]:
				name = group.get("name")
			for bind in _objects(group, "binds"):
				_add_face(name, _index(bind, "mesh", _meshes.size()), bind, 100.0)
	if _faces.has("wink") and not _faces.has("blink"):
		_faces["blink"] = _faces["wink"]
	_faces.erase("wink")


func _add_face(name: Variant, mesh: int, bind: Dictionary, full: float) -> void:
	var expression: String = EXPRESSIONS.get((name as String).to_lower(), "") if name is String else ""
	if expression.is_empty() or mesh < 0:
		return
	var target := _whole(bind, "index", -1, 0, MAX_BYTES)
	var strength := clampf(_number(bind, "weight", full, -FAR, FAR) / full, 0.0, 1.0)
	var binds: Dictionary = _faces.get_or_add(expression, {})
	if binds.has(Vector2i(mesh, target)):
		return
	if binds.size() >= MAX_FACE_BINDS:
		return _fail("estragado")
	binds[Vector2i(mesh, target)] = strength
	for part: Part in _meshes[mesh]:
		if target < 0 or target >= part.targets.size():
			return _fail("estragado")
		var count := _numbers[part.points].count
		for data: String in ["POSITION", "NORMAL"]:
			_point_data(part.targets[target], data, [FLOAT], 3, count)


# --- Ler os números --------------------------------------------------------------------------

## Os bytes de um accessor, um item encostado no outro e com as trocas (sparse) feitas.
func _raw(index: int) -> PackedByteArray:
	var n := _numbers[index]
	var bytes := PackedByteArray()
	if n.at < 0:
		bytes.resize(n.count * n.size)
		bytes.fill(0)
	elif n.stride == n.size:
		bytes = _slice(n.at, n.count * n.size)
	else:
		for i in n.count:
			bytes.append_array(_slice(n.at + i * n.stride, n.size))
	if n.patched == 0:
		return bytes
	var where := _slice(n.patch_index_at, n.patched * COMPONENT_SIZE[n.patch_component])
	var values := _slice(n.patch_value_at, n.patched * n.size)
	for i in n.patched:
		var item := _decode(where, n.patch_component, i)
		if item >= n.count:
			_fail("estragado")
			break
		for k in n.size:
			bytes[item * n.size + k] = values[i * n.size + k]
	return bytes


static func _decode(bytes: PackedByteArray, component: int, i: int) -> int:
	match component:
		UBYTE:
			return bytes[i]
		USHORT:
			return bytes.decode_u16(i * 2)
	return bytes.decode_u32(i * 4)


## Um número de 0 a 1: decimal, ou inteiro que conta a fração do maior.
static func _fraction(bytes: PackedByteArray, component: int, i: int) -> float:
	match component:
		UBYTE:
			return bytes[i] / 255.0
		USHORT:
			return bytes.decode_u16(i * 2) / 65535.0
	return bytes.decode_float(i * 4)


## Os pontos (ou as direções) de um accessor, só os escolhidos.
func _pick_vectors(index: int, chosen: PackedInt32Array) -> PackedVector3Array:
	var all := _raw(index).to_vector3_array()
	var found := PackedVector3Array()
	found.resize(chosen.size())
	for i in chosen.size():
		found[i] = all[chosen[i]]
	return found


# --- Montar ----------------------------------------------------------------------------------

func _build() -> Dictionary:
	_deadline = Time.get_ticks_msec() + int(MAX_SECONDS * 1000.0)
	_make_bones()
	for node in _order:
		if _mesh_of[node] >= 0:
			for part: Part in _meshes[_mesh_of[node]]:
				_gather(node, part)
				if not _code.is_empty():
					return {}
	var place := _stand_up()
	if not _code.is_empty():
		return {}
	_drop_still_shapes()
	var materials := _paint()
	if not _code.is_empty():
		return {}
	var springs := _read_springs(place)
	var scene := _make_scene(materials, place, springs)
	var character := AvatarCharacter.new()
	var report := _report()
	character.display_name = report["name"]
	character.license = " · ".join([report["license"], report["author"]].filter(func(text: String) -> bool: return not text.is_empty()))
	character.height = _bone_named[AvatarClips.HEAD_TOP].at.y
	for expression in _shape_names():
		character.face_shapes[expression] = PackedStringArray([expression])
	return {"scene": scene, "character": character, "springs": springs}


## Um arquivo feito para dar trabalho (as mesmas listas lidas milhares de vezes) não segura a thread.
func _is_late() -> bool:
	if Time.get_ticks_msec() > _deadline:
		_fail("demorado")
	return not _code.is_empty()


## Os ossos do hub: o quadril e tudo abaixo dele, os pais primeiro, com os nomes humanoides, e os
## que faltam no tronco. Só a posição conta: os eixos são refeitos no _make_scene.
func _make_bones() -> void:
	var name_of: Dictionary[int, StringName] = {}
	for name in _humanoid:
		name_of[_humanoid[name]] = name
	for node in _order:
		if _body_nodes.has(node):
			var bone := _add_bone(name_of.get(node, StringName("Extra_%d" % node)), _bone_of_node.get(_parents[node]), _world[node].origin)
			bone.node = node
			_bone_of_node[node] = bone
	var arms: Array[StringName] = [AvatarClips.LEFT_SHOULDER, AvatarClips.RIGHT_SHOULDER,
			AvatarClips.LEFT_UPPER_ARM, AvatarClips.RIGHT_UPPER_ARM]
	_insert(AvatarClips.NECK, _bone_named[AvatarClips.HEAD].parent, AvatarClips.HEAD, 0.6, [AvatarClips.HEAD])
	_insert(AvatarClips.CHEST, _bone_named[AvatarClips.SPINE], AvatarClips.NECK, 0.4,
			[AvatarClips.UPPER_CHEST, AvatarClips.NECK] as Array[StringName] + arms)
	_insert(AvatarClips.UPPER_CHEST, _bone_named[AvatarClips.CHEST], AvatarClips.NECK, 0.5, [AvatarClips.NECK] as Array[StringName] + arms)
	# O ombro fica logo acima do braço: entre os dois e o peito pode haver um osso sem nome.
	_insert(AvatarClips.LEFT_SHOULDER, _bone_named[AvatarClips.LEFT_UPPER_ARM].parent, AvatarClips.LEFT_UPPER_ARM, 0.35, [AvatarClips.LEFT_UPPER_ARM])
	_insert(AvatarClips.RIGHT_SHOULDER, _bone_named[AvatarClips.RIGHT_UPPER_ARM].parent, AvatarClips.RIGHT_UPPER_ARM, 0.35, [AvatarClips.RIGHT_UPPER_ARM])
	var sorted: Array[Bone] = [_bone_named[AvatarClips.HIPS]]
	for bone in sorted:  # a lista cresce enquanto é lida
		for other in _bones:
			if other.parent == bone:
				sorted.append(other)
	_bones = sorted
	for i in _bones.size():
		_bones[i].index = i


func _add_bone(name: StringName, parent: Bone, at: Vector3) -> Bone:
	var bone := Bone.new()
	bone.name = name
	bone.parent = parent
	bone.at = at
	bone.index = _bones.size()
	_bones.append(bone)
	_bone_named[name] = bone
	return bone


## Cria um osso que falta, no caminho entre dois. Os de "below" passam a vir dele.
func _insert(name: StringName, above: Bone, toward: StringName, way: float, below: Array[StringName]) -> void:
	if _bone_named.has(name):
		return
	var made := _add_bone(name, above, above.at.lerp(_bone_named[toward].at, way))
	for child in below:
		var bone: Bone = _bone_named.get(child)
		while bone != null and bone.parent != above:
			bone = bone.parent
		if bone != null and bone != made:
			bone.parent = made


## Junta uma parte de uma malha à superfície do material dela, só com os pontos que os triângulos
## usam. A malha pode vir deslocada do esqueleto: cada ponto vai para onde os ossos o levam.
func _gather(node: int, part: Part) -> void:
	if _is_late():
		return
	var matrices: Array[Transform3D] = [_world[node]]
	var followed: PackedInt32Array = [_nearest_bone(node)]
	var skinned := _skin_of[node] >= 0 and part.joints >= 0 and part.weights >= 0
	if skinned:
		var joints: PackedInt32Array = _skins[_skin_of[node]].joints
		var inverse: int = _skins[_skin_of[node]].inverse
		var numbers := _raw(inverse).to_float32_array() if inverse >= 0 else PackedFloat32Array()
		matrices.clear()
		followed.clear()
		for k in joints.size():
			matrices.append(_world[joints[k]] * _to_transform(numbers, k * 16) if inverse >= 0 else _world[joints[k]])
			followed.append(_nearest_bone(joints[k]))

	var surface: Surface = _surfaces.get_or_add(part.material, Surface.new())
	var base := surface.points.size()
	var count := _numbers[part.points].count
	var corners := part.triangles * 3
	var raw := _raw(part.indices) if part.indices >= 0 else PackedByteArray()
	var component := _numbers[part.indices].component if part.indices >= 0 else 0
	var new_index := PackedInt32Array()
	new_index.resize(count)
	new_index.fill(-1)
	var chosen := PackedInt32Array()
	# O glTF desenha o lado em que os cantos giram ao contrário do relógio, e a Godot, o outro.
	var swap := matrices[0].basis.determinant() >= 0.0
	for i in corners:
		var corner := i if not swap or i % 3 == 0 else (i + 1 if i % 3 == 1 else i - 1)
		var point := _decode(raw, component, corner) if part.indices >= 0 else corner
		if point >= count:
			return _fail("estragado")
		if new_index[point] < 0:
			new_index[point] = chosen.size()
			chosen.append(point)
		surface.indices.append(base + new_index[point])

	var slots := PackedInt32Array()
	var weights := PackedFloat32Array()
	slots.resize(chosen.size() * 4)
	slots.fill(0)
	weights.resize(chosen.size() * 4)
	weights.fill(0.0)
	if skinned and not _read_weights(part, chosen, matrices.size(), slots, weights):
		return _fail("estragado")
	if not skinned:
		for i in chosen.size():
			weights[i * 4] = 1.0
	for slot in slots:
		surface.bones.append(followed[slot])
	surface.weights.append_array(weights)

	surface.points.append_array(_to_rest(_pick_vectors(part.points, chosen), true, matrices, slots, weights))
	if part.normals >= 0:
		surface.normals.append_array(_to_rest(_pick_vectors(part.normals, chosen), false, matrices, slots, weights))
	else:
		surface.normals.append_array(_flat_normals(surface, base))
	surface.uvs.append_array(_pick_uvs(part, chosen))
	for expression in _faces:
		_gather_shape(surface, expression, _mesh_of[node], part, chosen, matrices, slots, weights)


## O osso do corpo que leva este nó. Fora do quadril, é o próprio quadril.
func _nearest_bone(node: int) -> int:
	while node >= 0 and not _bone_of_node.has(node):
		node = _parents[node]
	return _bone_of_node[node].index if node >= 0 else 0


## Os quatro ossos de cada ponto, com os pesos somando 1. Falso se um osso não existe.
func _read_weights(part: Part, chosen: PackedInt32Array, count: int, slots: PackedInt32Array, weights: PackedFloat32Array) -> bool:
	var joints := _raw(part.joints)
	var joint_component := _numbers[part.joints].component
	var raw := _raw(part.weights)
	var component := _numbers[part.weights].component
	for i in chosen.size():
		var total := 0.0
		for k in 4:
			var weight := _fraction(raw, component, chosen[i] * 4 + k)
			if weight > 0.0 and weight < FAR:  # um NaN não entra
				var joint := _decode(joints, joint_component, chosen[i] * 4 + k)
				if joint >= count:
					return false
				slots[i * 4 + k] = joint
				weights[i * 4 + k] = weight
				total += weight
		if total <= 0.0:
			weights[i * 4] = 1.0
			total = 1.0
		for k in 4:
			weights[i * 4 + k] /= total
	return true


## Leva pontos (ou direções) para a pose de descanso, cada um pelos seus ossos.
static func _to_rest(vectors: PackedVector3Array, are_points: bool, matrices: Array[Transform3D],
		slots: PackedInt32Array, weights: PackedFloat32Array) -> PackedVector3Array:
	var moves: Array[Transform3D] = []
	var same := true
	for matrix in matrices:
		moves.append(matrix if are_points else Transform3D(matrix.basis, Vector3.ZERO))
		same = same and moves[-1].is_equal_approx(moves[0])
	if same:  # o normal: a malha já está no lugar, e a conta é uma só
		return moves[0] * vectors
	for i in vectors.size():
		var moved := Vector3.ZERO
		for k in range(i * 4, i * 4 + 4):
			if weights[k] > 0.0:
				moved += (moves[slots[k]] * vectors[i]) * weights[k]
		vectors[i] = moved
	return vectors


## As normais de uma malha que veio sem elas: a média dos triângulos de cada ponto.
static func _flat_normals(surface: Surface, base: int) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(surface.points.size() - base)
	normals.fill(Vector3.ZERO)
	for i in range(0, surface.indices.size(), 3):
		if surface.indices[i] < base:
			continue
		var a := surface.points[surface.indices[i]]
		var face := (surface.points[surface.indices[i + 2]] - a).cross(surface.points[surface.indices[i + 1]] - a)
		for k in 3:
			normals[surface.indices[i + k] - base] += face
	return normals


## O lugar de cada ponto na pintura, já com o deslocamento que o material pede.
func _pick_uvs(part: Part, chosen: PackedInt32Array) -> PackedVector2Array:
	var found := PackedVector2Array()
	found.resize(chosen.size())
	found.fill(Vector2.ZERO)
	if part.uvs < 0:
		return found
	var raw := _raw(part.uvs)
	var component := _numbers[part.uvs].component
	var move: Transform2D = _paint_place(part.material).move
	for i in chosen.size():
		var uv := move * Vector2(_fraction(raw, component, chosen[i] * 2), _fraction(raw, component, chosen[i] * 2 + 1))
		if absf(uv.x) < FAR and absf(uv.y) < FAR:
			found[i] = uv
	return found


## O que uma expressão faz com estes pontos. Quem não a tem ganha zeros: na Godot, todas as
## superfícies de uma malha têm as mesmas formas.
func _gather_shape(surface: Surface, expression: String, mesh: int, part: Part, chosen: PackedInt32Array,
		matrices: Array[Transform3D], slots: PackedInt32Array, weights: PackedFloat32Array) -> void:
	if _is_late():
		return
	var moved: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for channel in 2:
		moved[channel].resize(chosen.size())
		moved[channel].fill(Vector3.ZERO)
		for bind: Vector2i in _faces[expression]:
			var data := _index(part.targets[bind.y], ["POSITION", "NORMAL"][channel], _numbers.size()) if bind.x == mesh else -1
			if data < 0:
				continue
			var delta := _to_rest(_pick_vectors(data, chosen), false, matrices, slots, weights)
			var strength: float = _faces[expression][bind]
			for i in chosen.size():
				moved[channel][i] += delta[i] * strength
	var shape: Array = surface.shapes.get_or_add(expression, [PackedVector3Array(), PackedVector3Array()])
	for channel in 2:
		var all: PackedVector3Array = shape[channel]
		all.append_array(moved[channel])
		shape[channel] = all


# --- O corpo no lugar ------------------------------------------------------------------------

## Vira o corpo para +Z, põe a sola no chão e o quadril no centro, e deixa a altura na faixa do
## hub. Devolve a conta que leva do arquivo para o corpo novo.
func _stand_up() -> Transform3D:
	# O VRM 0.x olha para -Z. Quem diz é o corpo: a esquerda dele tem de estar em +X.
	var turned := _bone_named[AvatarClips.LEFT_UPPER_LEG].at.x < _bone_named[AvatarClips.RIGHT_UPPER_LEG].at.x
	var turn := Basis(Vector3.UP, PI) if turned else Basis.IDENTITY
	var top := -INF
	for surface: Surface in _surfaces.values():
		for point in surface.points:
			top = maxf(top, point.y)
	var sole := minf(_foot_points(AvatarClips.LEFT_FOOT, AvatarClips.LEFT_LOWER_LEG).position.y,
			_foot_points(AvatarClips.RIGHT_FOOT, AvatarClips.RIGHT_LOWER_LEG).position.y)
	var tall := top - sole
	if not (tall > 0.001 and tall < FAR):
		_fail("medidas")
		return Transform3D.IDENTITY
	var grow := clampf(tall, AvatarGallery.MIN_HEIGHT, AvatarGallery.MAX_HEIGHT) / tall
	var hips := _bone_named[AvatarClips.HIPS].at
	var place := Transform3D(turn.scaled(Vector3.ONE * grow), Vector3.ZERO)
	place.origin = -(place.basis * Vector3(hips.x, sole, hips.z))
	_move_all(place)
	_check_measures()
	if _code.is_empty():
		_add_tips(tall * grow)
	return place


func _move_all(place: Transform3D) -> void:
	var direction := Transform3D(place.basis, Vector3.ZERO)
	for bone in _bones:
		bone.at = place * bone.at
	for surface: Surface in _surfaces.values():
		surface.points = place * surface.points
		surface.normals = direction * surface.normals
		for i in surface.normals.size():
			var normal := surface.normals[i].normalized()
			surface.normals[i] = normal if normal.is_normalized() else Vector3.UP
		for shape: Array in surface.shapes.values():
			for channel in 2:
				shape[channel] = direction * (shape[channel] as PackedVector3Array)


## O último portão dos números lidos: o que não é um tamanho de gente não passa. (Um NaN não é
## menor que nada, e por isso a conta é "não é menor".)
func _check_measures() -> void:
	for bone in _bones:
		if not bone.at.length() < MAX_REACH:
			return _fail("medidas")
	for surface: Surface in _surfaces.values():
		for point in surface.points:
			if not point.length() < MAX_REACH:
				return _fail("medidas")
		for shape: Array in surface.shapes.values():
			for channel in 2:
				for delta: Vector3 in shape[channel]:
					if not delta.length() < MAX_REACH:
						return _fail("medidas")
	for limb in LIMBS:
		if _bone_named[limb[0]].at.distance_to(_bone_named[limb[1]].at) < MIN_LIMB:
			return _fail("medidas")


## A caixa dos pontos que seguem mais um pé (ou o que vem dele) do que o resto. A perna que acaba
## em ponta não tem nada preso ao pé: vale a canela.
func _foot_points(foot: StringName, shin: StringName) -> AABB:
	for start: StringName in [foot, shin]:
		var family := _family(_bone_named[start])
		var box := AABB()
		var found := false
		for surface: Surface in _surfaces.values():
			for i in surface.points.size():
				var strongest := i * 4
				for k in range(i * 4 + 1, i * 4 + 4):
					if surface.weights[k] > surface.weights[strongest]:
						strongest = k
				if family.has(surface.bones[strongest]):
					box = box.expand(surface.points[i]) if found else AABB(surface.points[i], Vector3.ZERO)
					found = true
		if found:
			return box
	return AABB(_bone_named[foot].at, Vector3.ZERO)


## O número de um osso e de todos os que vêm dele.
func _family(start: Bone) -> Dictionary[int, bool]:
	var family: Dictionary[int, bool] = {start.index: true}
	for bone in _bones:  # os pais vêm primeiro
		if bone.parent != null and family.has(bone.parent.index):
			family[bone.index] = true
	return family


## Os dedos do pé, se faltam, e as pontas que o hub usa para medir o corpo.
func _add_tips(tall: float) -> void:
	var head := _bone_named[AvatarClips.HEAD]
	_add_bone(AvatarClips.HEAD_TOP, head, Vector3(head.at.x, tall, head.at.z))
	for side: String in ["Left", "Right"]:
		var foot := _bone_named[StringName(side + "Foot")]
		var box := _foot_points(foot.name, StringName(side + "LowerLeg"))
		var front := box.end.z
		var toes_name := StringName(side + "Toes")
		if not _bone_named.has(toes_name):
			_add_bone(toes_name, foot, Vector3(foot.at.x, lerpf(box.position.y, foot.at.y, 0.25), lerpf(foot.at.z, front, 0.6)))
		var toes := _bone_named[toes_name]
		_add_bone(StringName(side + "Toe_End"), toes, Vector3(toes.at.x, box.position.y, maxf(front, toes.at.z + 0.02)))


## As expressões do corpo (todas as superfícies têm as mesmas).
func _shape_names() -> Array[String]:
	var names: Array[String] = []
	for surface: Surface in _surfaces.values():
		names.assign(surface.shapes.keys())
	return names


## Um piscar vazio, que não mexe em nada, é como não ter.
func _drop_still_shapes() -> void:
	for expression in _shape_names():
		var moves := false
		for surface: Surface in _surfaces.values():
			for delta: Vector3 in surface.shapes[expression][0]:
				moves = moves or delta.length_squared() > STILL * STILL
		if not moves:
			for surface: Surface in _surfaces.values():
				surface.shapes.erase(expression)


# --- A pintura -------------------------------------------------------------------------------

## Uma textura de um material: a imagem (-1 = não tem), a lista de UV e o deslocamento.
func _texture(from: Dictionary, key: String) -> Dictionary:
	var info := _object(from, key)
	var texture := _index(info, "index", _textures.size())
	var channel := _whole(info, "texCoord", 0, 0, 7)
	var shift := _object(_object(info, "extensions"), "KHR_texture_transform")
	channel = _whole(shift, "texCoord", channel, 0, 7)
	var at := _reals(shift, "offset", [0.0, 0.0])
	var grow := _reals(shift, "scale", [1.0, 1.0])
	var turn := _number(shift, "rotation", 0.0, -FAR, FAR)
	return {"image": _textures[texture] if texture >= 0 else -1, "channel": channel,
			"move": Transform2D(-turn, Vector2(at[0], at[1])) * Transform2D(0.0, Vector2(grow[0], grow[1]), 0.0, Vector2.ZERO)}


## O material comum da Godot tem um deslocamento só: vale o da pintura, posto direto nos pontos.
func _paint_place(material: int) -> Dictionary:
	return _texture(_object(_materials[material], "pbrMetallicRoughness") if material >= 0 else {}, "baseColorTexture")


## Um material comum da Godot por superfície, com as imagens já no tamanho e o teto da pintura.
func _paint() -> Dictionary[int, StandardMaterial3D]:
	var made: Dictionary[int, StandardMaterial3D] = {}
	var plans: Dictionary[int, Dictionary] = {}
	var used: Dictionary[int, bool] = {}
	for index in _surfaces:
		var from: Dictionary = _materials[index] if index >= 0 else {}
		var pbr := _object(from, "pbrMetallicRoughness")
		var plan := {"from": from, "pbr": pbr, "color": _texture(pbr, "baseColorTexture").image,
				"relief": _texture(from, "normalTexture").image, "metal": _texture(pbr, "metallicRoughnessTexture").image,
				"light": _texture(from, "emissiveTexture").image}
		plans[index] = plan
		for role: String in ["color", "relief", "metal", "light"]:
			if plan[role] >= 0:
				used[plan[role]] = true
	_open_pictures(used)
	if not _code.is_empty():
		return {}
	for index in plans:
		made[index] = _make_material(plans[index])
	var brightest := _brightest(made)
	if brightest > PAINT_CEILING:
		for material: StandardMaterial3D in made.values():
			var color := material.albedo_color.srgb_to_linear() * (PAINT_CEILING / brightest)
			color.a = material.albedo_color.a
			material.albedo_color = color.linear_to_srgb()
	return made


func _make_material(plan: Dictionary) -> StandardMaterial3D:
	var from: Dictionary = plan.from
	var material := StandardMaterial3D.new()
	var tint := _reals(plan.pbr, "baseColorFactor", [1.0, 1.0, 1.0, 1.0])
	material.albedo_color = Color(clampf(tint[0], 0.0, 1.0), clampf(tint[1], 0.0, 1.0), clampf(tint[2], 0.0, 1.0),
			clampf(tint[3], 0.0, 1.0)).linear_to_srgb()
	material.albedo_texture = _picture_textures.get(plan.color)
	material.roughness = _share(plan.pbr, "roughnessFactor", 1.0)
	if plan.relief >= 0:
		material.normal_enabled = true
		material.normal_texture = _picture_textures[plan.relief]
	# Metal só com uma imagem que diga onde: muitos dizem "metal" no corpo inteiro, por engano.
	if plan.metal >= 0:
		material.metallic = _share(plan.pbr, "metallicFactor", 1.0)
		material.metallic_texture = _picture_textures[plan.metal]
		material.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		material.roughness_texture = _picture_textures[plan.metal]
		material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	match from.get("alphaMode"):
		"MASK":
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			material.alpha_scissor_threshold = _share(from, "alphaCutoff", 0.5)
		"BLEND":
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	if from.get("doubleSided") is bool and from["doubleSided"]:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var light := _reals(from, "emissiveFactor", [0.0, 0.0, 0.0])
	var strength := maxf(maxf(light[0], light[1]), light[2])
	if strength > 0.0:
		var more := _object(_object(from, "extensions"), "KHR_materials_emissive_strength")
		material.emission_enabled = true
		material.emission = Color(maxf(light[0], 0.0) / strength, maxf(light[1], 0.0) / strength, maxf(light[2], 0.0) / strength).linear_to_srgb()
		material.emission_energy_multiplier = minf(strength * _number(more, "emissiveStrength", 1.0, 0.0, FAR), EMISSION_MAX)
		if plan.light >= 0:
			material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			material.emission_texture = _picture_textures[plan.light]
	return material


## Abre só as imagens que se usam, uma de cada vez, e as encolhe até caberem no combinado.
func _open_pictures(used: Dictionary[int, bool]) -> void:
	var side := IMAGE_SIDE
	while true:
		var total := 0
		for index in used:
			var small := _shrunk(_images[index][2], side)
			total += small.x * small.y
		if total <= IMAGE_BUDGET:
			break
		side /= 2
	for index in used:
		if _is_late():
			return
		var bytes := _slice(_images[index][0], _images[index][1])
		var picture := Image.new()
		var error := picture.load_png_from_buffer(bytes) if bytes[0] == 0x89 else picture.load_jpg_from_buffer(bytes)
		if error != OK or picture.get_size() != _images[index][2]:
			return _fail("imagem")
		var small := _shrunk(picture.get_size(), side)
		if small != picture.get_size():
			picture.resize(small.x, small.y, Image.INTERPOLATE_LANCZOS)
		picture.generate_mipmaps()
		_pictures[index] = picture
		_picture_textures[index] = ImageTexture.create_from_image(picture)


static func _shrunk(size: Vector2i, side: int) -> Vector2i:
	var ratio := minf(1.0, float(side) / maxi(size.x, size.y))
	return Vector2i(maxi(1, roundi(size.x * ratio)), maxi(1, roundi(size.y * ratio)))


## Quanto reflete (0 a 1, em luz linear) a parte mais clara do corpo: o valor que 98% da área não
## passa. O que é transparente não conta, a não ser que tudo seja.
func _brightest(materials: Dictionary[int, StandardMaterial3D]) -> float:
	const STEPS := 2000
	for glass: bool in [false, true]:
		var areas := PackedFloat64Array()
		areas.resize(STEPS + 1)
		areas.fill(0.0)
		var total := 0.0
		for index in _surfaces:
			var material := materials[index]
			if (material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS) != glass:
				continue
			var tint := material.albedo_color.srgb_to_linear()
			var picture: Image = _pictures.get(_texture(_object(_materials[index], "pbrMetallicRoughness"), "baseColorTexture").image) \
					if index >= 0 else null
			var surface := _surfaces[index]
			for i in range(0, surface.indices.size(), 3):
				var a := surface.indices[i]
				var b := surface.indices[i + 1]
				var c := surface.indices[i + 2]
				var area := (surface.points[b] - surface.points[a]).cross(surface.points[c] - surface.points[a]).length()
				var color := tint
				if picture != null:
					var uv := (surface.uvs[a] + surface.uvs[b] + surface.uvs[c]) / 3.0
					color *= picture.get_pixel(int(fposmod(uv.x, 1.0) * (picture.get_width() - 1)),
							int(fposmod(uv.y, 1.0) * (picture.get_height() - 1))).srgb_to_linear()
				areas[ceili(clampf(color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722, 0.0, 1.0) * STEPS)] += area
				total += area
		var seen := 0.0
		for step in STEPS + 1:
			seen += areas[step]
			if total > 0.0 and seen >= total * 0.98:
				return float(step) / STEPS
	return 0.0


# --- A cena, igual à de um personagem --------------------------------------------------------

func _make_scene(materials: Dictionary[int, StandardMaterial3D], place: Transform3D, springs: Dictionary) -> PackedScene:
	var top := Node3D.new()
	top.name = "Avatar"
	top.set_meta(AvatarSway.META, springs)
	var armature := Node3D.new()
	armature.name = "Armature"
	top.add_child(armature)
	var skeleton := Skeleton3D.new()
	skeleton.name = "GeneralSkeleton"  # os clipes acham o esqueleto por este nome
	armature.add_child(skeleton)

	var skin := Skin.new()
	for bone in _bones:
		skeleton.add_bone(bone.name)
		if bone.parent != null:
			skeleton.set_bone_parent(bone.index, bone.parent.index)
		var above := skeleton.get_bone_global_rest(bone.parent.index) if bone.parent != null else Transform3D.IDENTITY
		skeleton.set_bone_rest(bone.index, above.affine_inverse() * Transform3D(_axes_of(bone.name), bone.at))
		skin.add_named_bind(bone.name, skeleton.get_bone_global_rest(bone.index).affine_inverse())
	skeleton.reset_bone_poses()
	skeleton.motion_scale = _bone_named[AvatarClips.HIPS].at.y
	_pose_followers(skeleton, place)

	var headless: Dictionary[int, Surface] = {}
	for index in _surfaces:
		var cut := _without_head(_surfaces[index])
		if not cut.indices.is_empty():
			headless[index] = cut
	var inside_out: Dictionary[int, StandardMaterial3D] = {}
	for index in headless:
		# Sem a cabeça, o corpo está aberto no pescoço: o lado de dentro não se desenha.
		inside_out[index] = materials[index]
		if materials[index].cull_mode != BaseMaterial3D.CULL_BACK:
			inside_out[index] = materials[index].duplicate()
			inside_out[index].cull_mode = BaseMaterial3D.CULL_BACK
	_add_mesh(skeleton, "Corpo", _make_mesh(_surfaces, materials, true), skin)
	if not headless.is_empty():
		_add_mesh(skeleton, AvatarModel.HEADLESS_NODE, _make_mesh(headless, inside_out, false), skin)

	for node: Node in top.find_children("*", "", true, false):
		node.owner = top
	skeleton.unique_name_in_owner = true
	var scene := PackedScene.new()
	scene.pack(top)
	top.free()
	return scene


func _add_mesh(skeleton: Skeleton3D, name: String, mesh: ArrayMesh, skin: Skin) -> void:
	var instance := MeshInstance3D.new()
	instance.name = name
	instance.mesh = mesh
	instance.skin = skin
	skeleton.add_child(instance)
	instance.skeleton = ^".."


## Os eixos de um osso na pose de descanso: os do corpo humanoide da Godot, que é o que a
## importação faz com os personagens. O osso que ele não tem fica com os do mundo.
static func _axes_of(name: StringName) -> Basis:
	var profile := SkeletonProfileHumanoid.new()
	var axes := Basis.IDENTITY
	var bone := profile.find_bone(name)
	while bone >= 0:
		axes = profile.get_reference_pose(bone).basis * axes
		bone = profile.find_bone(profile.get_bone_parent(bone))
	return axes


## Uma superfície sem nenhum triângulo que siga a cabeça, o pescoço ou o que vem deles. O peito
## que só acompanha um pouco o pescoço fica, e deixa de seguir.
func _without_head(surface: Surface) -> Surface:
	var head := _family(_bone_named[AvatarClips.NECK])
	var cut := Surface.new()
	cut.points = surface.points
	cut.normals = surface.normals
	cut.uvs = surface.uvs
	cut.bones = surface.bones.duplicate()
	cut.weights = surface.weights.duplicate()
	var stays := PackedByteArray()
	stays.resize(surface.points.size())
	for i in surface.points.size():
		var body := 0.0
		for k in range(i * 4, i * 4 + 4):
			if head.has(cut.bones[k]):
				cut.bones[k] = 0
				cut.weights[k] = 0.0
			body += cut.weights[k]
		stays[i] = int(body > 0.5)
		if body > 0.0:
			for k in range(i * 4, i * 4 + 4):
				cut.weights[k] /= body
		else:
			cut.weights[i * 4] = 1.0
	for i in range(0, surface.indices.size(), 3):
		if stays[surface.indices[i]] + stays[surface.indices[i + 1]] + stays[surface.indices[i + 2]] == 3:
			cut.indices.append_array(surface.indices.slice(i, i + 3))
	return cut


func _make_mesh(surfaces: Dictionary[int, Surface], materials: Dictionary[int, StandardMaterial3D], whole: bool) -> ArrayMesh:
	var mesh := ImporterMesh.new()
	mesh.set_blend_shape_mode(Mesh.BLEND_SHAPE_MODE_NORMALIZED)
	var names := _shape_names() if whole else ([] as Array[String])
	for expression in names:
		mesh.add_blend_shape(expression)
	for index in surfaces:
		var surface := surfaces[index]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = surface.points
		arrays[Mesh.ARRAY_NORMAL] = surface.normals
		arrays[Mesh.ARRAY_TEX_UV] = surface.uvs
		arrays[Mesh.ARRAY_BONES] = surface.bones
		arrays[Mesh.ARRAY_WEIGHTS] = surface.weights
		arrays[Mesh.ARRAY_INDEX] = surface.indices
		if materials[index].normal_enabled:
			var tool := SurfaceTool.new()
			tool.create_from_arrays(arrays)
			tool.generate_tangents()
			arrays[Mesh.ARRAY_TANGENT] = tool.commit_to_arrays()[Mesh.ARRAY_TANGENT]
		var shapes: Array[Array] = []
		for expression in names:
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			var points := surface.points.duplicate()
			var normals := surface.normals.duplicate()
			for i in points.size():
				points[i] += surface.shapes[expression][0][i]
				normals[i] = (normals[i] + surface.shapes[expression][1][i]).normalized()
			shape[Mesh.ARRAY_VERTEX] = points
			shape[Mesh.ARRAY_NORMAL] = normals
			shape[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
			shapes.append(shape)
		mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes, {}, materials[index])
	if whole:
		mesh.generate_lods(20.0, 0.0, [])  # as versões simples, para longe
	return mesh.get_mesh()


# --- O que segue outro osso, e o balanço -----------------------------------------------------

## Um osso que copia o giro de outro (VRMC_node_constraint): o braço-robô que imita o braço, por
## exemplo. O corpo do hub não faz essa conta a cada quadro; o osso fica como ficaria com o corpo
## parado. Sem isto, ele ficaria esticado na pose de descanso.
func _pose_followers(skeleton: Skeleton3D, place: Transform3D) -> void:
	if not _is_v1:
		return
	var idle := AvatarClips.library().get_animation(AvatarClips.IDLE)
	var turns: Dictionary[int, Quaternion] = {}
	for track in idle.get_track_count():
		var bone := skeleton.find_bone(idle.track_get_path(track).get_concatenated_subnames())
		if bone >= 0 and idle.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			turns[bone] = idle.rotation_track_interpolate(track, 0.0)
	AvatarHand.relax(skeleton)
	for bone in skeleton.get_bone_count():
		var turn: Quaternion = turns.get(bone, skeleton.get_bone_pose_rotation(bone))
		turns[bone] = (skeleton.get_bone_rest(bone).basis.get_rotation_quaternion().inverse() * turn).normalized()
	skeleton.reset_bone_poses()
	var nodes := _objects(_json, "nodes")
	for bone in _bones:
		if bone.node < 0 or _humanoid.values().has(bone.node):
			continue
		var constraint := _loose(_loose(_loose(nodes[bone.node], "extensions"), "VRMC_node_constraint"), "constraint")
		var rotation := _loose(constraint, "rotation")
		var source: Variant = rotation.get("source")
		var weight: Variant = rotation.get("weight", 1.0)
		if not source is float or not _bone_of_node.has(int(source)) or not weight is float or not is_finite(weight):
			continue
		# O giro é o mesmo nos eixos que cada osso tem no arquivo, e não nos do hub.
		var from := _bone_of_node[int(source)]
		var change := _file_axes(bone, place, skeleton).inverse() * _file_axes(from, place, skeleton)
		var turn := Quaternion.IDENTITY.slerp((change * turns[from.index] * change.inverse()).normalized(), clampf(weight, 0.0, 1.0))
		if not turn.is_finite():
			continue
		skeleton.set_bone_pose_rotation(bone.index, skeleton.get_bone_rest(bone.index).basis.get_rotation_quaternion() * turn)


## Dos eixos do hub para os do arquivo, num osso.
func _file_axes(bone: Bone, place: Transform3D, skeleton: Skeleton3D) -> Quaternion:
	return ((place.basis * _world[bone.node].basis).get_rotation_quaternion().inverse()
			* skeleton.get_bone_global_rest(bone.index).basis.get_rotation_quaternion()).normalized()


## O BALANÇO do cabelo e da roupa (AvatarSway). Os nomes são os dos ossos do corpo novo, e as
## medidas, em metros, nos eixos deles:
##   "chains"     [{"bones": da raiz à ponta, e um número por osso em "stiffness", "drag", "gravity"
##                (um Vector3) e "radius"; "colliders": quais dos de baixo a seguram; "tip":
##                quanto (m) a corrente segue além do último osso, 0 = acaba nele}];
##   "colliders"  [{"bone", "from", "to" (iguais = uma bola), "radius"}].
## O balanço é só um enfeite: se um número dele não bate, ou se é demais, o corpo entra sem ele.
## O que é número, mas absurdo, sai na ponta da faixa (AvatarSway.clean).
func _read_springs(place: Transform3D) -> Dictionary:
	var springs := {"chains": [] as Array[Dictionary], "colliders": [] as Array[Dictionary]}
	if _is_v1:
		_read_springs_v1(springs, place)
	else:
		_read_springs_v0(springs, place)
	if not _code.is_empty():
		_code = ""
		return {"chains": [] as Array[Dictionary], "colliders": [] as Array[Dictionary]}
	return AvatarSway.clean(springs)


## Uma lista do balanço: nenhuma passa de MAX_SPRINGS. (Nem as bolas todas juntas: no 0.x, cada
## grupo tem a sua lista.)
func _few(from: Dictionary, key: String) -> Array[Dictionary]:
	var found := _objects(from, key)
	if found.size() > MAX_SPRINGS:
		_fail("estragado")
		found.clear()
	return found


func _few_indices(from: Dictionary, key: String, count: int) -> PackedInt32Array:
	var found := _indices_in(from, key, count)
	if found.size() > MAX_SPRINGS:
		_fail("estragado")
		found.clear()
	return found


func _read_springs_v1(springs: Dictionary, place: Transform3D) -> void:
	var from := _object(_object(_json, "extensions"), "VRMC_springBone")
	var colliders := _few(from, "colliders")
	for each in colliders:
		var shape := _object(each, "shape")
		var form := _object(shape, "capsule" if shape.has("capsule") else "sphere")
		var at := _reals(form, "offset", [0.0, 0.0, 0.0])
		var tail := _reals(form, "tail", at)
		_add_collider(springs, _index(each, "node", _parents.size()), Vector3(at[0], at[1], at[2]), Vector3(tail[0], tail[1], tail[2]),
				_number(form, "radius", 0.0, 0.0, FAR), place)
	var groups: Array[PackedInt32Array] = []
	for group in _few(from, "colliderGroups"):
		groups.append(_few_indices(group, "colliders", colliders.size()))
	for spring in _few(from, "springs"):
		var nodes := PackedInt32Array()
		var joints := _few(spring, "joints")
		for joint in joints:
			nodes.append(_index(joint, "node", _parents.size()))
		var held: Array[PackedInt32Array] = []
		for group in _few_indices(spring, "colliderGroups", groups.size()):
			held.append(groups[group])
		_add_chain(springs, nodes, joints, "stiffness", "hitRadius", held, place)


func _read_springs_v0(springs: Dictionary, place: Transform3D) -> void:
	var from := _object(_vrm, "secondaryAnimation")
	var taken: Dictionary[int, bool] = {}  # cada osso fica numa corrente só
	var groups: Array[PackedInt32Array] = []
	for group in _few(from, "colliderGroups"):
		var held := PackedInt32Array()
		for each in _few(group, "colliders"):
			held.append(springs.colliders.size())
			var at := _xyz(_object(each, "offset"))
			at.z = -at.z  # o 0.x escreve este ponto nos eixos da Unity
			_add_collider(springs, _index(group, "node", _parents.size()), at, at, _number(each, "radius", 0.0, 0.0, FAR), place)
		groups.append(held)
	for group in _few(from, "boneGroups"):
		var held: Array[PackedInt32Array] = []
		for index in _few_indices(group, "colliderGroups", groups.size()):
			held.append(groups[index])
		# Cada osso da lista leva os que vêm dele. Onde o cabelo se divide, nasce outra corrente.
		var starts: Array[int] = []
		starts.assign(Array(_few_indices(group, "bones", _parents.size())))
		var direction := _xyz(_object(group, "gravityDir"))
		var joint := group.merged({"gravityDir": [direction.x, direction.y, -direction.z]}, true)
		for start in starts:
			if taken.has(start):
				continue
			var nodes := PackedInt32Array([start])
			while not _children[nodes[-1]].is_empty():
				for other in _children[nodes[-1]].slice(1):
					starts.append(other)
				nodes.append(_children[nodes[-1]][0])
			for node in nodes:
				taken[node] = true
			var joints: Array[Dictionary] = []
			joints.resize(nodes.size())
			joints.fill(joint)
			_add_chain(springs, nodes, joints, "stiffiness", "hitRadius", held, place, V0_TIP)  # escrito assim mesmo no 0.x


func _xyz(from: Dictionary) -> Vector3:
	return Vector3(_number(from, "x", 0.0, -FAR, FAR), _number(from, "y", 0.0, -FAR, FAR), _number(from, "z", 0.0, -FAR, FAR))


func _add_chain(springs: Dictionary, nodes: PackedInt32Array, joints: Array[Dictionary], stiffness: String, radius: String,
		held: Array[PackedInt32Array], place: Transform3D, tip: float = 0.0) -> void:
	var chain := {"bones": [] as Array[StringName], "stiffness": PackedFloat32Array(), "drag": PackedFloat32Array(),
			"gravity": PackedVector3Array(), "radius": PackedFloat32Array(), "colliders": PackedInt32Array()}
	for i in nodes.size():
		# Uma corrente só desce, um osso depois do outro.
		if not _bone_of_node.has(nodes[i]) or i > 0 and not _comes_from(nodes[i], nodes[i - 1]):
			return
		var down := _reals(joints[i], "gravityDir", [0.0, -1.0, 0.0])
		chain.bones.append(_bone_of_node[nodes[i]].name)
		chain.stiffness.append(_number(joints[i], stiffness, 1.0, 0.0, FAR))
		chain.drag.append(_share(joints[i], "dragForce", 0.5))
		chain.gravity.append(place.basis.orthonormalized() * Vector3(down[0], down[1], down[2]).normalized()
				* _number(joints[i], "gravityPower", 0.0, 0.0, FAR))
		chain.radius.append(_number(joints[i], radius, 0.0, 0.0, FAR) * place.basis.get_scale().x)
	if nodes.size() < 2 and tip == 0.0:
		return
	if _is_late():
		return
	var once: Dictionary[int, bool] = {}
	for group in held:
		for collider in group:
			once[collider] = true
	chain.colliders = PackedInt32Array(once.keys())
	chain["tip"] = tip * place.basis.get_scale().x
	springs.chains.append(chain)


func _add_collider(springs: Dictionary, node: int, from: Vector3, to: Vector3, radius: float, place: Transform3D) -> void:
	if springs.colliders.size() >= MAX_SPRINGS:
		_fail("estragado")
	if not _code.is_empty():
		return
	var bone := _bones[_nearest_bone(node)]
	var to_bone := Transform3D(_axes_of(bone.name), bone.at).affine_inverse() * place * (_world[node] if node >= 0 else Transform3D.IDENTITY)
	springs.colliders.append({"bone": bone.name, "from": to_bone * from, "to": to_bone * to, "radius": radius * place.basis.get_scale().x})
