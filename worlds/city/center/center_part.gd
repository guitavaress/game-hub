class_name CenterPart
extends Node3D
## UM PEDAÇO DO CENTRO (Fase 28.5): a praça, a rua curta de uma ponta ou o jardim atrás de um arco
## fechado. Junta as peças em lotes, os vidros à parte, e guarda as luzes e o que é sólido dele.
## Tirar o nó tira tudo: é assim que um arco abre e fecha sem mexer no resto do centro.
##
## Uso (quem monta é o Center):
##   var part := CenterPart.new()
##   part.batch.add(&"bench", place)
##   part.add_solid(place, Vector3(1.8, 0.9, 0.7))
##   part.add_light(place, 2.6, 9.0)
##   while part.build_next(): await get_tree().process_frame

## Longe disto as luzes se apagam aos poucos (Corte 3 da 28.14: somem a mais de 45 m).
const FADE_BEGIN: float = 35.0
const FADE_LENGTH: float = 10.0
## A sombra de um lampião some antes da luz dele (m).
const SHADOW_FADE: float = 22.0
## A altura do piso que se vê (m): os pés dos corpos assentam nele, e o corpo, no 0.
const FLOOR_TOP: float = CityDecor.PLAZA_TOP
const TREE: String = "res://assets/models/trees/street_tree.glb"
## A grossura da coluna do lampião para quem esbarra nela (m).
const LAMP_POST: float = 0.17

## Lado da célula espacial para as sombras mescladas (m): cada quadrante vira 1 malha só de sombra.
const MERGE_CELL: float = 24.0
## Lado da célula para as malhas visíveis (0 = 1 malha por material na parte inteira; sem sombra própria).
const MERGE_VIS_CELL: float = 0.0
## Vértices processados por passo de build_next() dentro de uma mesma malha (mantém cada quadro < 50 ms
## sem quebrar a malha final em dezenas de nós extras).
const MERGE_VERTS_PER_STEP: int = 8000

var batch: CenterKit.Batch = CenterKit.Batch.new()
## Peças que não projetam sombra (paredes de trás e laterais das fachadas, Fase 28.14).
var batch_no_shadow: CenterKit.Batch = CenterKit.Batch.new()
var lights: Array[OmniLight3D] = []
## As peças já montadas: [Transform3D no espaço desta parte, AABB da malha]. Sem janela, o
## MultiMesh não devolve a posição de cada cópia, então guardamos aqui para os testes.
var placed: Array[Array] = []

## Os vidros das janelas acesas e das escuras: os mesmos no centro inteiro.
static var _panes: Array[ShaderMaterial] = []
static var _lantern_pane: Mesh
static var _surface_cache: Dictionary = {}
var _glass: Array[CenterKit.Batch] = [CenterKit.Batch.new(), CenterKit.Batch.new()]
var _lamp_glass: CenterKit.Batch = CenterKit.Batch.new()
## Lotes mesclados por material (visíveis, sem sombra) e malhas só de sombra por célula (Fase 28.14).
var _merged_groups: Array[Array] = []
var _shadow_groups: Array[Array] = []
var _merged_ready: bool = false
var _vis_job: Dictionary = {}
var _sha_job: Dictionary = {}
var _solids: StaticBody3D
var _floor: StaticBody3D
var _feet: StaticBody3D
var _evening: float = 0.0
var _level: String = "alta"


## Uma peça com o vidro dela. "is_lit": a janela acende de noite? "casts_shadow": entra nos mapas de sombra?
func add(piece: StringName, place: Transform3D, tone: Color = Color.WHITE, look: StringName = &"", is_lit: bool = false, casts_shadow: bool = true) -> void:
	(batch if casts_shadow else batch_no_shadow).add(piece, place, tone, look)
	var glass := CenterKit.glass(piece)
	if glass == null:
		return
	if piece in CenterKit.PIECES:
		_lamp_glass.add_mesh(glass, place)
	else:
		_glass[0 if is_lit else 1].add_mesh(glass, place)


## Uma caixa que ninguém atravessa, com o meio em "place".
func add_solid(place: Transform3D, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_add_shape(box, place)


## Uma caixa opaca para o occlusion culling (Fase 28.14): esconde o que está atrás das fachadas.
func add_occluder(place: Transform3D, size: Vector3) -> void:
	if size.x <= 0.2 or size.y <= 0.2 or size.z <= 0.2:
		return
	var occ := OccluderInstance3D.new()
	var box := BoxOccluder3D.new()
	box.size = size
	occ.occluder = box
	occ.transform = place
	add_child(occ)


## Um cilindro em pé, com o pé em "foot".
func add_round_solid(foot: Vector3, radius: float, height: float) -> void:
	var round_shape := CylinderShape3D.new()
	round_shape.radius = radius
	round_shape.height = height
	_add_shape(round_shape, Transform3D(Basis.IDENTITY, foot + Vector3.UP * height / 2.0))


## O piso: o corpo pisa no 0, e os pés, na pedra que se vê (AvatarFeet).
func add_floor(shape: Shape3D, place: Transform3D, height: float) -> void:
	if _floor == null:
		_floor = StaticBody3D.new()
		_floor.name = "CenterFloor"
		add_child(_floor)
	var node := CollisionShape3D.new()
	node.shape = shape
	node.transform = place.translated(Vector3.DOWN * height / 2.0)
	_floor.add_child(node)
	if _feet == null:
		_feet = AvatarFeet.make_surface()
		add_child(_feet)
	var owner_id := _feet.create_shape_owner(_feet)
	_feet.shape_owner_set_transform(owner_id, place.translated(Vector3.UP * (FLOOR_TOP - height / 2.0)))
	_feet.shape_owner_add_shape(owner_id, shape)


func _add_shape(shape: Shape3D, place: Transform3D) -> void:
	if _solids == null:
		_solids = StaticBody3D.new()
		_solids.name = "Solids"
		add_child(_solids)
	var node := CollisionShape3D.new()
	node.shape = shape
	node.transform = place
	_solids.add_child(node)


## Uma luz quente que acende à noite. "rank": 0 = existe em toda qualidade; 1 = menos na Leve.
## "has_shadow": faz sombra na Alta.
func add_light(at: Vector3, energy: float, reach: float, rank: int = 0, has_shadow: bool = false) -> void:
	var light := OmniLight3D.new()
	light.light_color = VillageHouse.LIGHT_COLOR
	light.omni_range = reach
	light.omni_attenuation = 1.2
	light.distance_fade_enabled = true
	light.distance_fade_begin = FADE_BEGIN
	light.distance_fade_length = FADE_LENGTH
	light.distance_fade_shadow = SHADOW_FADE
	light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	light.shadow_bias = 0.06
	light.position = at
	# A casa, lá em cima da torre, tem as luzes dela.
	light.light_cull_mask &= ~Home.INTERIOR_LAYER_MASK
	light.set_meta(&"energy", energy)
	light.set_meta(&"rank", rank)
	light.set_meta(&"shadow", has_shadow)
	add_child(light)
	lights.append(light)
	_apply_light(light)


## Um lampião em pé: o poste, o vidro e a luz ("light" = a força e o alcance).
func add_lamp(place: Transform3D, light: Vector2, rank: int = 0, has_shadow: bool = false) -> void:
	add(&"lamp_post", place)
	add_round_solid(place.origin, LAMP_POST, CenterKit.LAMP_LIGHT.y)
	add_light(place * CenterKit.LAMP_LIGHT, light.x, light.y, rank, has_shadow)


## O vidro de um lampião pendurado (o ferro dele é o VillageKit.lantern()).
func add_lantern_glass(place: Transform3D) -> void:
	if _lantern_pane == null:
		_lantern_pane = TrailModels.mesh("lookout/lantern", "glass").duplicate() as Mesh
		_lantern_pane.surface_set_material(0, CenterKit.material("glass"))
	_lamp_glass.add_mesh(_lantern_pane, place)


## As árvores da planta, com o pé a "lift" m do chão. O tronco segura quem anda; a copa tem o
## volume da câmera (TreeModel).
func add_trees(pieces: Array[CenterPlan.Piece], lift: float) -> void:
	var model_height: float = TreeModel.species(TREE).get("height", 1.0)
	var spots: Array[Transform3D] = []
	for piece: CenterPlan.Piece in pieces:
		var spot := piece.place.origin
		var turn := Basis(Vector3.UP, fposmod(spot.x * 7.3 + spot.z * 3.1, TAU))
		spots.append(Transform3D(turn.scaled(Vector3.ONE * (piece.height - lift) / model_height), spot + Vector3.UP * lift))
		add_round_solid(spot, CenterPlan.TRUNK_RADIUS, 3.0)
	var trees := TreeModel.new()
	trees.name = "Trees"
	add_child(trees)
	trees.setup(TREE, spots)


## O próximo passo dos lotes: prepara as listas no primeiro quadro e depois monta cada malha
## inteira aos pedaços de MERGE_VERTS_PER_STEP vértices, gerando 1 malha por (material, célula)
## e 1 ShadowProxy por quadrante de 24 m. Falso quando acabou.
func build_next() -> bool:
	if not _merged_ready:
		_prepare_merged_groups()
		return not _merged_groups.is_empty() or not _shadow_groups.is_empty()
	if not _vis_job.is_empty() or not _merged_groups.is_empty():
		if _vis_job.is_empty():
			var group: Array = _merged_groups.pop_front()
			_vis_job = _begin_vis_job(group[0] as Material, group[1] as Array)
		if _step_vis_job(_vis_job):
			var node := _finish_vis_job(_vis_job)
			_vis_job = {}
			if node != null:
				add_child(node)
		return not _vis_job.is_empty() or not _merged_groups.is_empty() or not _shadow_groups.is_empty()
	if not _sha_job.is_empty() or not _shadow_groups.is_empty():
		if _sha_job.is_empty():
			_sha_job = _begin_shadow_job(_shadow_groups.pop_front())
		if _step_shadow_job(_sha_job):
			var snode := _finish_shadow_job(_sha_job)
			_sha_job = {}
			if snode != null:
				add_child(snode)
		return not _sha_job.is_empty() or not _shadow_groups.is_empty()
	return false


## Agrupa todas as cópias visíveis por (material, célula larga) e todas as cópias que fazem
## sombra por célula de MERGE_CELL m (um único desenho de sombra por quadrante, em vez de um
## por material).
func _prepare_merged_groups() -> void:
	_merged_ready = true
	var vis_by_key: Dictionary = {}
	var vis_order: Array = []
	var sha_by_cell: Dictionary = {}
	var sha_order: Array = []
	for pair: Array in [[batch, true], [batch_no_shadow, false]]:
		var src: CenterKit.Batch = pair[0]
		var casts_shadow: bool = pair[1]
		for mesh: Mesh in src._copies:
			var bounds := mesh.get_aabb()
			var copies: Array = src._copies[mesh]
			for copy: Array in copies:
				placed.append([copy[0], bounds])
			for s: int in mesh.get_surface_count():
				var mat := mesh.surface_get_material(s)
				for copy: Array in copies:
					var p: Vector3 = (copy[0] as Transform3D).origin
					var vcell := Vector2i(floori(p.x / MERGE_VIS_CELL), floori(p.z / MERGE_VIS_CELL)) if MERGE_VIS_CELL > 0.0 else Vector2i.ZERO
					var vkey := [mat, vcell]
					if not vis_by_key.has(vkey):
						vis_by_key[vkey] = []
						vis_order.append(vkey)
					(vis_by_key[vkey] as Array).append([mesh, s, copy[0], copy[1]])
					if casts_shadow:
						var scell := Vector2i(floori(p.x / MERGE_CELL), floori(p.z / MERGE_CELL))
						if not sha_by_cell.has(scell):
							sha_by_cell[scell] = []
							sha_order.append(scell)
						(sha_by_cell[scell] as Array).append([mesh, s, copy[0]])
		src._copies.clear()
	for vkey: Array in vis_order:
		_merged_groups.append([vkey[0] as Material, vis_by_key[vkey] as Array])
	for scell: Vector2i in sha_order:
		_shadow_groups.append(sha_by_cell[scell] as Array)

	for i: int in _glass.size():
		var list := _collect_batch_entries(_glass[i])
		if not list.is_empty():
			_merged_groups.append([panes()[i], list])
	var lamp_list := _collect_batch_entries(_lamp_glass)
	if not lamp_list.is_empty():
		var lamp_mat: Material = (lamp_list[0][0] as Mesh).surface_get_material(int(lamp_list[0][1]))
		_merged_groups.append([lamp_mat, lamp_list])


static func _cached_surface(mesh: Mesh, surface: int) -> Array:
	var key := [mesh, surface]
	if not _surface_cache.has(key):
		_surface_cache[key] = mesh.surface_get_arrays(surface)
	return _surface_cache[key] as Array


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


static func _collect_batch_entries(src: CenterKit.Batch) -> Array:
	var list: Array = []
	for mesh: Mesh in src._copies:
		var copies: Array = src._copies[mesh]
		for s: int in mesh.get_surface_count():
			for copy: Array in copies:
				list.append([mesh, s, copy[0], copy[1]])
	src._copies.clear()
	return list


static func _begin_vis_job(mat: Material, entries: Array) -> Dictionary:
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
		"mat": mat, "entries": entries, "cursor": 0, "base_v": 0, "base_i": 0,
		"total_v": total_v, "has_uv": has_uv, "has_tangent": has_tangent,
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
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func set_evening(evening: float) -> void:
	_evening = evening
	lights.map(_apply_light)


func set_level(level: String) -> void:
	_level = level
	lights.map(_apply_light)


func _apply_light(light: OmniLight3D) -> void:
	light.light_energy = float(light.get_meta(&"energy")) * _evening
	light.visible = _evening > 0.01 and (_level != "leve" or int(light.get_meta(&"rank")) == 0)
	light.shadow_enabled = _level == "alta" and bool(light.get_meta(&"shadow"))


static func panes() -> Array[ShaderMaterial]:
	if _panes.is_empty():
		for i: int in 2:
			_panes.append(VillageHouse.window_glass())
	return _panes
