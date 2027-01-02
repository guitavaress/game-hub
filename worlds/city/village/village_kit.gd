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
const DETAIL_RANGE: float = 60.0
## Célula das malhas mescladas da vila e vértices por passo de montagem (Fase 28.14).
const MERGE_CELL: float = 128.0
const MERGE_VERTS_PER_STEP: int = 8000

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
	var _merged_groups: Array[Array] = []
	var _shadow_groups: Array[Array] = []
	var _merged_ready: bool = false
	var _vis_job: Dictionary = {}
	var _sha_job: Dictionary = {}
	static var _surface_cache: Dictionary = {}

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

	## Versão mesclada por (material, célula larga) usada pela vila (Fase 28.14): peças miúdas
	## (< DETAIL_SIZE) continuam em MultiMesh com visibility_range_end = DETAIL_RANGE; peças
	## grandes juntam-se numa malha visível sem sombra por (material, MERGE_CELL) + uma malha
	## SHADOWS_ONLY por célula, montadas incrementalmente sem travar quadros.
	func build_merged_next(parent: Node3D, cell: float = CELL, override_mat: Material = null,
			casts_shadow: bool = true, split_details: bool = true) -> bool:
		if not _merged_ready:
			_prepare_merged(parent, cell, override_mat, casts_shadow, split_details)
			return not _merged_groups.is_empty() or not _shadow_groups.is_empty()
		if not _vis_job.is_empty() or not _merged_groups.is_empty():
			if _vis_job.is_empty():
				var group: Array = _merged_groups.pop_front()
				_vis_job = _begin_vis_job(group[0] as Material, group[1] as Array, bool(group[2]))
			if _step_vis_job(_vis_job):
				var node := _finish_vis_job(_vis_job)
				_vis_job = {}
				if node != null:
					parent.add_child(node)
			return not _vis_job.is_empty() or not _merged_groups.is_empty() or not _shadow_groups.is_empty()
		if not _sha_job.is_empty() or not _shadow_groups.is_empty():
			if _sha_job.is_empty():
				_sha_job = _begin_shadow_job(_shadow_groups.pop_front())
			if _step_shadow_job(_sha_job):
				var snode := _finish_shadow_job(_sha_job)
				_sha_job = {}
				if snode != null:
					parent.add_child(snode)
			return not _sha_job.is_empty() or not _shadow_groups.is_empty()
		return false

	func _prepare_merged(parent: Node3D, cell: float, override_mat: Material,
			casts_shadow: bool, split_details: bool) -> void:
		_merged_ready = true
		var merge_cell := maxf(cell, MERGE_CELL) if cell > 0.0 else 0.0
		var vine_mat: Material = VillageKit.material(VINE_MATERIAL)
		var by_key: Dictionary = {}
		var order: Array = []
		var sha_by_cell: Dictionary = {}
		var sha_order: Array = []
		var detail_meshes: Array[Mesh] = []
		for mesh: Mesh in _copies.keys():
			var copies: Array = _copies[mesh]
			if split_details and override_mat == null and _is_detail_mesh(mesh, copies):
				detail_meshes.append(mesh)
				continue
			for s: int in mesh.get_surface_count():
				var mat: Material = override_mat if override_mat != null else mesh.surface_get_material(s)
				var use_proxy := casts_shadow and mat != vine_mat
				for copy: Array in copies:
					var key_cell := Vector2i.ZERO
					if merge_cell > 0.0:
						var at: Vector3 = (copy[0] as Transform3D).origin / merge_cell
						key_cell = Vector2i(floori(at.x), floori(at.z))
					var key := [mat, key_cell, not use_proxy and casts_shadow]
					if not by_key.has(key):
						by_key[key] = []
						order.append(key)
					(by_key[key] as Array).append([mesh, s, copy[0], copy[1]])
					if use_proxy:
						if not sha_by_cell.has(key_cell):
							sha_by_cell[key_cell] = []
							sha_order.append(key_cell)
						(sha_by_cell[key_cell] as Array).append([mesh, s, copy[0]])
			_copies.erase(mesh)
		# Peças miúdas permanecem em MultiMesh com alcance curto (DETAIL_RANGE) e sem sombra.
		for mesh: Mesh in detail_meshes:
			var by_cell: Dictionary[Vector2i, Array] = {}
			for copy: Array in _copies[mesh]:
				var key_cell := Vector2i.ZERO
				if cell > 0.0:
					var at: Vector3 = (copy[0] as Transform3D).origin / cell
					key_cell = Vector2i(floori(at.x), floori(at.z))
				by_cell.get_or_add(key_cell, []).append(copy)
			for key_cell: Vector2i in by_cell:
				var node := _build_cell(mesh, by_cell[key_cell], Vector3(key_cell.x + 0.5, 0.0, key_cell.y + 0.5) * cell)
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				parent.add_child(node)
			_copies.erase(mesh)
		for key: Array in order:
			_merged_groups.append([key[0] as Material, by_key[key] as Array, bool(key[2])])
		for key_cell: Vector2i in sha_order:
			_shadow_groups.append(sha_by_cell[key_cell] as Array)

	static func _cached_surface(mesh: Mesh, surface: int) -> Array:
		var key := [mesh, surface]
		if not _surface_cache.has(key):
			_surface_cache[key] = mesh.surface_get_arrays(surface)
		return _surface_cache[key] as Array

	static func _is_detail_mesh(mesh: Mesh, copies: Array) -> bool:
		var size := mesh.get_aabb().size
		var longest := 0.0
		for copy: Array in copies:
			var reach: Vector3 = size * (copy[0] as Transform3D).basis.get_scale()
			longest = maxf(longest, reach[reach.max_axis_index()])
		return longest < DETAIL_SIZE

	static func _begin_shadow_job(entries: Array) -> Dictionary:
		var total_v := 0
		var total_i := 0
		for entry: Array in entries:
			var arr := _cached_surface(entry[0] as Mesh, int(entry[1]))
			var vc := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			total_v += vc
			var idx_arr = arr[Mesh.ARRAY_INDEX]
			total_i += (idx_arr as PackedInt32Array).size() if idx_arr != null and (idx_arr as PackedInt32Array).size() > 0 else vc
		var out_verts := PackedVector3Array()
		var out_indices := PackedInt32Array()
		out_verts.resize(total_v)
		out_indices.resize(total_i)
		return {
			"entries": entries, "cursor": 0, "base_v": 0, "base_i": 0,
			"total_v": total_v, "verts": out_verts, "indices": out_indices,
		}

	static func _step_shadow_job(job: Dictionary) -> bool:
		var entries: Array = job["entries"]
		var cursor: int = job["cursor"]
		var base_v: int = job["base_v"]
		var base_i: int = job["base_i"]
		var out_verts: PackedVector3Array = job["verts"]
		var out_indices: PackedInt32Array = job["indices"]
		var budget := 0
		while cursor < entries.size():
			var entry: Array = entries[cursor]
			var arr := _cached_surface(entry[0] as Mesh, int(entry[1]))
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var vcount := verts.size()
			cursor += 1
			if vcount == 0:
				continue
			var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var place: Transform3D = entry[2]
			var flipped := place.basis.determinant() < 0.0
			for vi: int in vcount:
				out_verts[base_v + vi] = place * verts[vi]
			if not indices.is_empty():
				var ic := indices.size()
				if flipped:
					for i: int in range(0, ic, 3):
						out_indices[base_i + i] = base_v + indices[i]
						out_indices[base_i + i + 1] = base_v + indices[i + 2]
						out_indices[base_i + i + 2] = base_v + indices[i + 1]
				else:
					for i: int in ic:
						out_indices[base_i + i] = base_v + indices[i]
				base_i += ic
			else:
				if flipped:
					for i: int in range(0, vcount, 3):
						out_indices[base_i + i] = base_v + i
						out_indices[base_i + i + 1] = base_v + i + 2
						out_indices[base_i + i + 2] = base_v + i + 1
				else:
					for vi: int in vcount:
						out_indices[base_i + vi] = base_v + vi
				base_i += vcount
			base_v += vcount
			budget += vcount
			if budget >= MERGE_VERTS_PER_STEP * 2:
				break
		job["cursor"] = cursor
		job["base_v"] = base_v
		job["base_i"] = base_i
		return cursor >= entries.size()

	static func _finish_shadow_job(job: Dictionary) -> MeshInstance3D:
		if int(job["total_v"]) == 0:
			return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = job["verts"]
		arrays[Mesh.ARRAY_INDEX] = job["indices"]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var node := MeshInstance3D.new()
		node.name = "ShadowProxy"
		node.mesh = mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		return node

	static func _begin_vis_job(mat: Material, entries: Array, casts_shadow: bool) -> Dictionary:
		var total_v := 0
		var total_i := 0
		var has_uv := false
		var has_tangent := false
		for entry: Array in entries:
			var arr := _cached_surface(entry[0] as Mesh, int(entry[1]))
			if not has_uv and arr[Mesh.ARRAY_TEX_UV] != null and (arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() > 0:
				has_uv = true
			if not has_tangent and arr[Mesh.ARRAY_TANGENT] != null and (arr[Mesh.ARRAY_TANGENT] as PackedFloat32Array).size() > 0:
				has_tangent = true
			var vc := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			total_v += vc
			var idx_arr = arr[Mesh.ARRAY_INDEX]
			total_i += (idx_arr as PackedInt32Array).size() if idx_arr != null and (idx_arr as PackedInt32Array).size() > 0 else vc
		var out_verts := PackedVector3Array()
		var out_norms := PackedVector3Array()
		var out_colors := PackedColorArray()
		var out_custom := PackedFloat32Array()
		var out_indices := PackedInt32Array()
		var out_uvs := PackedVector2Array()
		var out_tans := PackedFloat32Array()
		out_verts.resize(total_v)
		out_norms.resize(total_v)
		out_colors.resize(total_v)
		out_custom.resize(total_v * 4)
		out_indices.resize(total_i)
		if has_uv:
			out_uvs.resize(total_v)
		if has_tangent:
			out_tans.resize(total_v * 4)
		return {
			"mat": mat, "entries": entries, "casts_shadow": casts_shadow,
			"cursor": 0, "base_v": 0, "base_i": 0, "total_v": total_v,
			"has_uv": has_uv, "has_tangent": has_tangent,
			"verts": out_verts, "norms": out_norms, "colors": out_colors,
			"custom": out_custom, "indices": out_indices, "uvs": out_uvs, "tans": out_tans,
		}

	static func _step_vis_job(job: Dictionary) -> bool:
		var entries: Array = job["entries"]
		var cursor: int = job["cursor"]
		var base_v: int = job["base_v"]
		var base_i: int = job["base_i"]
		var has_uv: bool = job["has_uv"]
		var has_tangent: bool = job["has_tangent"]
		var out_verts: PackedVector3Array = job["verts"]
		var out_norms: PackedVector3Array = job["norms"]
		var out_colors: PackedColorArray = job["colors"]
		var out_custom: PackedFloat32Array = job["custom"]
		var out_indices: PackedInt32Array = job["indices"]
		var out_uvs: PackedVector2Array = job["uvs"]
		var out_tans: PackedFloat32Array = job["tans"]
		var budget := 0
		while cursor < entries.size():
			var entry: Array = entries[cursor]
			var arr := _cached_surface(entry[0] as Mesh, int(entry[1]))
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var vcount := verts.size()
			cursor += 1
			if vcount == 0:
				continue
			var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var tangents: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT] if arr[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
			var colors: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var place: Transform3D = entry[2]
			var tone: Color = entry[3]
			var basis := place.basis
			var normal_basis := basis.inverse().transposed()
			var flipped := basis.determinant() < 0.0
			var has_n := normals.size() == vcount
			var has_u := uvs.size() == vcount
			var has_t := tangents.size() == vcount * 4
			var has_c := colors.size() == vcount
			for vi: int in vcount:
				var ov := base_v + vi
				out_verts[ov] = place * verts[vi]
				out_norms[ov] = (normal_basis * normals[vi]).normalized() if has_n else Vector3.UP
				out_colors[ov] = colors[vi] if has_c else Color.WHITE
				var ck := ov * 4
				out_custom[ck] = tone.r
				out_custom[ck + 1] = tone.g
				out_custom[ck + 2] = tone.b
				out_custom[ck + 3] = tone.a
				if has_uv:
					out_uvs[ov] = uvs[vi] if has_u else Vector2.ZERO
				if has_tangent:
					if has_t:
						var tk := vi * 4
						var tv := (basis * Vector3(tangents[tk], tangents[tk + 1], tangents[tk + 2])).normalized()
						out_tans[ck] = tv.x
						out_tans[ck + 1] = tv.y
						out_tans[ck + 2] = tv.z
						out_tans[ck + 3] = -tangents[tk + 3] if flipped else tangents[tk + 3]
					else:
						out_tans[ck] = 1.0
						out_tans[ck + 1] = 0.0
						out_tans[ck + 2] = 0.0
						out_tans[ck + 3] = 1.0
			if not indices.is_empty():
				var ic := indices.size()
				if flipped:
					for i: int in range(0, ic, 3):
						out_indices[base_i + i] = base_v + indices[i]
						out_indices[base_i + i + 1] = base_v + indices[i + 2]
						out_indices[base_i + i + 2] = base_v + indices[i + 1]
				else:
					for i: int in ic:
						out_indices[base_i + i] = base_v + indices[i]
				base_i += ic
			else:
				if flipped:
					for i: int in range(0, vcount, 3):
						out_indices[base_i + i] = base_v + i
						out_indices[base_i + i + 1] = base_v + i + 2
						out_indices[base_i + i + 2] = base_v + i + 1
				else:
					for vi: int in vcount:
						out_indices[base_i + vi] = base_v + vi
				base_i += vcount
			base_v += vcount
			budget += vcount
			if budget >= MERGE_VERTS_PER_STEP:
				break
		job["cursor"] = cursor
		job["base_v"] = base_v
		job["base_i"] = base_i
		return cursor >= entries.size()

	static func _finish_vis_job(job: Dictionary) -> MeshInstance3D:
		if int(job["total_v"]) == 0:
			return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = job["verts"]
		arrays[Mesh.ARRAY_NORMAL] = job["norms"]
		arrays[Mesh.ARRAY_COLOR] = job["colors"]
		arrays[Mesh.ARRAY_CUSTOM0] = job["custom"]
		arrays[Mesh.ARRAY_INDEX] = job["indices"]
		if bool(job["has_uv"]):
			arrays[Mesh.ARRAY_TEX_UV] = job["uvs"]
		if bool(job["has_tangent"]):
			arrays[Mesh.ARRAY_TANGENT] = job["tans"]
		var mesh := ArrayMesh.new()
		var flags := Mesh.ARRAY_FORMAT_CUSTOM0 | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = job["mat"] as Material
		if not bool(job["casts_shadow"]):
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return node
