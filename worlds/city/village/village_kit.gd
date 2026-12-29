class_name VillageKit
extends RefCounted
## AS PEÇAS DA VILA (Fase 26.3): paredes, telhados, portas e janelas do Medieval
## Village MegaKit (Quaternius, CC0), já com os materiais do hub e a neve por
## cima. O arquivo sai de tools/gerar_pecas_vila.py, que diz quais peças entram.
##
## Medidas do kit: a parede é um módulo de 2 m de largura por 3 m de altura, com
## a origem no pé e no meio, e o +Z para fora da casa.
##
## Quem monta não cria um nó por peça: junta tudo num Batch e chama build() no
## fim. As cópias da mesma peça viram um desenho só por área de 30 m (a placa de
## vídeo pula as áreas que estão fora da tela).
##
## Uso:
##   var batch := VillageKit.Batch.new()
##   batch.add(&"Wall_UnevenBrick_Straight", Transform3D.IDENTITY)
##   batch.build(self)

const FOLDER: String = "res://assets/quaternius/medieval_village/"
## O tamanho de um módulo de parede (m): largura e altura.
const MODULE: float = 2.0
const FLOOR_HEIGHT: float = 3.0
## O lado de cada área que vira um lote de desenho (m).
const CELL: float = 30.0
## O lote só de peças menores que DETAIL_SIZE (moldura, veneziana, caixote, placa) não
## se desenha além de DETAIL_RANGE (m): da cidade elas são um risco, e eram um terço
## dos desenhos da vila (26.5).
const DETAIL_SIZE: float = 2.7
const DETAIL_RANGE: float = 120.0

## A mesma neve do chão do bairro (profiles/biomes/montanha.tres).
const SNOW_FOLDER: String = "Snow010A"
const SNOW_METERS: float = 3.0
const SNOW_TINT: Color = Color(0.737, 0.773, 0.824)
const SNOW_RELIEF: float = 1.6
## A força, ao meio-dia, da luz que a neve do chão devolve para as fachadas.
const SNOW_BOUNCE: float = 0.55
const IRON_COLOR: Color = Color(0.07, 0.07, 0.08)

const SNOW_SHADER: Shader = preload("res://worlds/city/village/village_snow.gdshader")

## Os materiais do kit, pelo nome que vem no arquivo:
##   hub      a pasta da ambientCG que dá a cor (e o relevo, se não houver "own")
##   own      as texturas do próprio kit ("<own>_color.jpg" e "<own>_normal.jpg")
##   shade    quanto do claro e escuro do entalhe do kit fica por cima
##   uv       quantas vezes a textura repete em cada volta do UV
##   house    quanto o tom da casa pinta
const MATERIALS: Dictionary[String, Dictionary] = {
	"MI_RoundTiles": {"own": "round_tiles", "tint": Color(0.42, 0.36, 0.38), "snow": 0.62, "rough": 0.8},
	"MI_RockTrim": {"own": "rock_trim", "tint": Color(0.80, 0.77, 0.73), "snow": 0.6, "rough": 0.9},
	"MI_WoodTrim": {"hub": "Wood049", "own": "wood_trim", "shade": 0.75, "uv": 2.0,
			"tint": Color(0.62, 0.50, 0.42), "snow": 0.5, "rough": 0.8},
	"MI_WoodTrim_Wear": {"hub": "Wood049", "own": "wood_trim", "shade": 0.75, "uv": 2.0,
			"tint": Color(0.70, 0.58, 0.48), "snow": 0.45, "rough": 0.8},
	"MI_UnevenBrick": {"hub": "PavingStones070", "tint": Color(1.0, 0.95, 0.88), "snow": 0.5, "rough": 0.9},
	"MI_Brick": {"hub": "PavingStones070", "tint": Color(1.0, 0.95, 0.88), "snow": 0.6, "rough": 0.9},
	"MI_Plaster": {"hub": "Concrete034", "tint": Color(1.0, 0.93, 0.80), "snow": 0.0, "rough": 0.95, "house": 1.0},
}
const IRON_MATERIAL: String = "MI_MetalOrnaments"
## A hera (28.2): o recorte da folha é do kit; a nervura e o tom de cada folha, do nosso script.
const VINE_MATERIAL: String = "MI_Vine"
const VINE_TINT: Color = Color(0.36, 0.47, 0.18)

static var _meshes: Dictionary[StringName, Mesh] = {}
static var _materials: Dictionary[String, Material] = {}
static var _shared: Dictionary[StringName, Mesh] = {}


## A malha de uma peça (o nome é o do kit), já com os materiais. Uma superfície
## por material. Nula, com aviso, se a peça não existe.
static func mesh(piece: StringName) -> Mesh:
	_load_pieces()
	if not _meshes.has(piece):
		push_error("VillageKit: a peça \"%s\" não está em pieces.glb" % piece)
		return null
	return _meshes[piece]


## O vidro de uma janela ou porta, à parte (nulo se a peça não tem vidro). Sem
## material: quem usa põe o seu, aceso ou apagado.
static func glass(piece: StringName) -> Mesh:
	_load_pieces()
	return _meshes.get(StringName("%s_glass" % piece))


static func piece_names() -> Array[StringName]:
	_load_pieces()
	return _meshes.keys()


## Um material do kit, pelo nome ("MI_WoodTrim"...).
static func material(name: String) -> Material:
	if not _materials.has(name):
		match name:
			IRON_MATERIAL: _materials[name] = iron_material()
			VINE_MATERIAL: _materials[name] = leaf_material(VINE_TINT)
			_: _materials[name] = _snow_material(MATERIALS[name])
	return _materials[name]


## A folhagem de cartões com a folha da hera: recortada, dos dois lados, e clara contra a luz.
## "vertex_tone": a cor do vértice é o verde de cada folha (as peças do Blender). No kit ela é a
## máscara da neve, e não entra.
static func leaf_material(tint: Color, vertex_tone: bool = false) -> StandardMaterial3D:
	var leaf := StandardMaterial3D.new()
	leaf.albedo_texture = load(FOLDER + "vine_leaf.webp")
	leaf.albedo_color = tint
	leaf.vertex_color_use_as_albedo = vertex_tone
	leaf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	leaf.alpha_scissor_threshold = 0.4
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf.roughness = 0.75
	leaf.backlight_enabled = true
	leaf.backlight = Color(0.16, 0.20, 0.07)
	leaf.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return leaf


## O ferro das ferragens, do braço da tabuleta e do lampião.
static func iron_material() -> Material:
	return TrailModels.metal(IRON_COLOR, 0.55, 0.7)


## A neve amontoada: a mesma do chão, projetada pelo mundo, para emendar com ele.
static func snow_material() -> Material:
	if not _materials.has(SNOW_FOLDER):
		var snow := CityDecor.pbr_material(SNOW_FOLDER, SNOW_METERS, SNOW_TINT).duplicate() as StandardMaterial3D
		snow.normal_scale = SNOW_RELIEF
		_materials[SNOW_FOLDER] = snow
	return _materials[SNOW_FOLDER]


## 1 = dia, 0 = noite: quanto a neve do chão clareia as fachadas. Os materiais são os mesmos
## para a vila toda, então basta um aviso.
static func set_day(day: float) -> void:
	for name: String in MATERIALS:
		(material(name) as ShaderMaterial).set_shader_parameter("bounce", SNOW_BOUNCE * day)


static func _load_pieces() -> void:
	if not _meshes.is_empty():
		return
	var scene := (load(FOLDER + "pieces.glb") as PackedScene).instantiate()
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var piece := node.mesh
		for i: int in piece.get_surface_count():
			var kit_name := piece.surface_get_material(i).resource_name
			if MATERIALS.has(kit_name) or kit_name in [IRON_MATERIAL, VINE_MATERIAL]:
				piece.surface_set_material(i, material(kit_name))
		_meshes[StringName(node.name)] = piece
	scene.free()


static func _snow_material(spec: Dictionary) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = SNOW_SHADER
	var hub: Dictionary = CityDecor.pbr_textures(spec["hub"]) if spec.has("hub") else {}
	var own: String = FOLDER + spec.get("own", "")
	result.set_shader_parameter("albedo_map", hub["albedo"] if spec.has("hub") else load(own + "_color.jpg"))
	result.set_shader_parameter("normal_map", load(own + "_normal.jpg") if spec.has("own") else hub["normal"])
	result.set_shader_parameter("carved_normal", spec.has("own"))
	if spec.has("shade"):
		result.set_shader_parameter("shade_map", load(own + "_shade.jpg"))
		result.set_shader_parameter("shade_amount", spec["shade"])
	result.set_shader_parameter("tint", spec["tint"])
	result.set_shader_parameter("uv_scale", spec.get("uv", 1.0))
	result.set_shader_parameter("roughness", spec["rough"])
	result.set_shader_parameter("house_tint", spec.get("house", 0.0))
	result.set_shader_parameter("snow", spec["snow"])
	result.set_shader_parameter("snow_albedo", CityDecor.pbr_textures(SNOW_FOLDER)["albedo"])
	result.set_shader_parameter("snow_tint", SNOW_TINT)
	result.set_shader_parameter("snow_meters", SNOW_METERS)
	return result


# --- As malhas feitas em código, uma vez para a vila toda ---------------------

## O ferro do lampião (o mesmo modelo do mirante).
static func lantern() -> Mesh:
	if not _shared.has(&"lantern"):
		var iron := TrailModels.mesh("lookout/lantern", "iron").duplicate() as Mesh
		iron.surface_set_material(0, iron_material())
		_shared[&"lantern"] = iron
	return _shared[&"lantern"]


## Um monte de neve de raio 1 e altura perto de 1, com ondas largas para não
## parecer uma bola. A borda encosta no chão sem quina.
static func mound() -> Mesh:
	if not _shared.has(&"mound"):
		const RINGS: int = 8
		const SLICES: int = 24
		const STEP: float = 0.01
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(snow_material())
		for ring: int in RINGS + 1:
			for slice: int in SLICES + 1:
				var at := Vector2.from_angle(TAU * slice / SLICES) * (float(ring) / RINGS)
				var height := _mound_height(at)
				# A normal sai da inclinação medida um passinho para cada lado.
				var slope := Vector2(_mound_height(at + Vector2(STEP, 0.0)) - height,
						_mound_height(at + Vector2(0.0, STEP)) - height) / STEP
				tool.set_normal(Vector3(-slope.x, 1.0, -slope.y).normalized())
				tool.set_uv(at)
				tool.add_vertex(Vector3(at.x, height, at.y))
		for ring: int in RINGS:
			for slice: int in SLICES:
				var a := ring * (SLICES + 1) + slice
				var b := a + SLICES + 1
				for index: int in [a, b, a + 1, a + 1, b, b + 1]:
					tool.add_index(index)
		tool.generate_tangents()
		_shared[&"mound"] = tool.commit()
	return _shared[&"mound"]


static func _mound_height(at: Vector2) -> float:
	var dome := pow(maxf(1.0 - at.length_squared(), 0.0), 2.0)
	return dome * (0.86 + 0.24 * sin(at.x * 6.0 + 0.6) * cos(at.y * 3.0) + 0.10 * sin(at.x * 11.0 + at.y * 5.0))


static func box(center: Vector3, box_size: Vector3) -> AABB:
	return AABB(center - box_size / 2.0, box_size)


## Uma malha feita de caixas: "surfaces" é uma lista de [material, caixas].
static func boxes(surfaces: Array) -> Mesh:
	var mesh := ArrayMesh.new()
	for surface: Array in surfaces:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(surface[0])
		for box: AABB in surface[1]:
			var cube := BoxMesh.new()
			cube.size = box.size
			tool.append_from(cube, 0, Transform3D(Basis.IDENTITY, box.get_center()))
		mesh = tool.commit(mesh)
	return mesh


## Junta peças de muitas casas e desenha tudo com poucos nós: um MultiMesh por
## malha e por área.
class Batch extends RefCounted:
	## Uma lista por malha: [Transform3D, Color] de cada cópia.
	var _copies: Dictionary[Mesh, Array] = {}

	## Põe uma peça do kit em "place" (no espaço do nó que vai para o build).
	## "tint" é o tom da casa (só o reboco usa). O alfa é a neve: 0 = a peça fica num lugar
	## coberto e não tem nenhuma.
	func add(piece: StringName, place: Transform3D, tint: Color = Color.WHITE) -> void:
		add_mesh(VillageKit.mesh(piece), place, tint)

	## Põe uma malha qualquer, com os materiais que ela já tem.
	func add_mesh(mesh: Mesh, place: Transform3D, tint: Color = Color.WHITE) -> void:
		if not _copies.has(mesh):
			_copies[mesh] = []
		_copies[mesh].append([place, tint])

	## Cria os nós em "parent" e esvazia o lote. Cada nó fica no meio da área
	## dele, e não na origem: é dali que a Godot mede a distância até a câmera.
	## Com "cell" = 0 não há áreas: um nó por malha, na origem (uma casa sozinha).
	func build(parent: Node3D, cell: float = CELL) -> Array[MultiMeshInstance3D]:
		var nodes: Array[MultiMeshInstance3D] = []
		while not _copies.is_empty():
			nodes.append_array(build_mesh(parent, cell))
		return nodes

	## O mesmo, uma malha por chamada, para não travar o quadro (a vila inteira tem
	## milhares de peças). Vazio = acabou.
	func build_mesh(parent: Node3D, cell: float = CELL) -> Array[MultiMeshInstance3D]:
		var nodes: Array[MultiMeshInstance3D] = []
		if _copies.is_empty():
			return nodes
		var mesh: Mesh = _copies.keys()[0]
		var by_cell: Dictionary[Vector2i, Array] = {}
		for copy: Array in _copies[mesh]:
			var key := Vector2i.ZERO
			if cell > 0.0:
				var at: Vector3 = (copy[0] as Transform3D).origin / cell
				key = Vector2i(floori(at.x), floori(at.z))
			if not by_cell.has(key):
				by_cell[key] = []
			by_cell[key].append(copy)
		for key: Vector2i in by_cell:
			var node := _build_cell(mesh, by_cell[key], Vector3(key.x + 0.5, 0.0, key.y + 0.5) * cell)
			parent.add_child(node)
			nodes.append(node)
		_copies.erase(mesh)
		return nodes

	func _build_cell(mesh: Mesh, copies: Array, center: Vector3) -> MultiMeshInstance3D:
		var lot := MultiMesh.new()
		lot.transform_format = MultiMesh.TRANSFORM_3D
		lot.use_custom_data = true
		lot.mesh = mesh
		lot.instance_count = copies.size()
		var size := mesh.get_aabb().size
		var longest := 0.0
		for i: int in copies.size():
			var reach: Vector3 = size * (copies[i][0] as Transform3D).basis.get_scale()
			longest = maxf(longest, reach[reach.max_axis_index()])
			lot.set_instance_transform(i, (copies[i][0] as Transform3D).translated(-center))
			lot.set_instance_custom_data(i, copies[i][1])
		var node := MultiMeshInstance3D.new()
		node.multimesh = lot
		node.position = center
		if longest < DETAIL_SIZE:
			node.visibility_range_end = DETAIL_RANGE
		return node
