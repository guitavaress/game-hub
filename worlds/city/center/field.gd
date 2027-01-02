class_name Field
extends Node3D
## O CAMPO (Fase 28.3): o chão entre a praça, os quarteirões e o fim do mundo. Um terreno
## só, de grama e terra, com as ruas, as árvores, a mata fechada da borda, a parede
## invisível dentro dela e as colinas. Onde cada coisa fica é conta do FieldPlan.
##
## Ele não sabe de quem é o chão que não é dele: recebe os retângulos dos lugares próprios,
## o bioma da neve em volta deles (null = sem neve) e a montanha.
##
## A quantidade de árvores vem da qualidade gráfica, menos na mata fechada de perto da
## parede: ali ela é a mesma em todas, para não haver buraco. Como os outros enfeites, ela
## só muda ao abrir a cidade.
##
## Uso:
##   var field := Field.new()
##   add_child(field)
##   field.setup(plano, bioma_da_neve, "alta")
##   while field.build_next(): await get_tree().process_frame

const CELL: float = 8.0
## Um pedaço da malha, com as árvores dele: tantos quadrados de lado.
const CHUNK_CELLS: int = 8
const CHUNK: float = CELL * CHUNK_CELLS
## Em cima da montanha, o chão que se pisa segue os quadrados dela, que são menores.
const FINE_CELL: float = 2.0
## A colisão da encosta vai até este tanto depois da parede (m).
const FLOOR_BEYOND: float = 14.0
## A grossura da parede invisível e o quanto ela passa do chão que se pisa (m).
const EDGE_WALL: Vector2 = Vector2(1.0, 12.0)
## A beira de terra das ruas (m).
const VERGE: float = 2.6
const FOOTSTEP: String = "grass"

const TREE_STEP: float = 5.0
## Longe da parede, a árvore é só a foto (m): de perto ninguém chega (Corte 4 da 28.14).
const PHOTO_BEYOND: float = 45.5
## Quantas árvores há, de 0 a 1, em cada lugar.
const HILL_TREES: float = 0.42
const SHELTER_TREES: float = 0.8
const CLUMP_TREES: float = 0.5
## A folga da árvore até o asfalto, até as peças do centro e até a frente de um lugar (m).
const STREET_GAP: float = 5.0
const PIECE_GAP: float = 2.5
const YARD_GAP: float = 9.0
const TRUNK_RADIUS: float = 0.3
const SEED: int = 2803

const PINE: String = "res://assets/models/trees/pine.glb"
const TALL: String = "res://assets/models/trees/forest_tree.glb"
const SMALL: String = "res://assets/models/trees/street_tree.glb"
## A altura de cada árvore, de quanto a quanto (m).
const HEIGHTS: Dictionary[String, Vector2] = {PINE: Vector2(6.5, 11.0), TALL: Vector2(9.0, 15.0), SMALL: Vector2(4.0, 6.5)}

const GRASS: String = "Grass001"
const DIRT: String = "Ground093C"
const SHADER: Shader = preload("res://worlds/city/center/field.gdshader")
const VERGE_SHADER: Shader = preload("res://worlds/city/center/field_verge.gdshader")

var _plan: FieldPlan
var _amount: float = 1.0
var _snow: BiomeSpec
var _material: ShaderMaterial
var _chunks: Array[Vector2i] = []
## O que falta construir, na ordem.
var _steps: Array[Callable] = []
## As árvores de que se chega perto, por modelo, e as fotos distantes agrupadas em lotes largos.
const FAR_CELL: float = 256.0
var _trees: Dictionary[String, TreeModel] = {}
var _far_trees: Dictionary[String, Array] = {}
var _far_cells_queue: Array[Array] = []
var _streets_asphalt: SurfaceTool
var _streets_verge: SurfaceTool
var _streets_body: StaticBody3D
var _patches: FastNoiseLite = FastNoiseLite.new()


func setup(plan: FieldPlan, snow: BiomeSpec, level: String) -> void:
	name = "Field"
	_plan = plan
	_snow = snow
	_amount = GraphicsQuality.scatter_amount(level)
	_patches.seed = SEED
	_patches.frequency = 0.013
	_material = _ground_material()
	_steps = [_build_streets_blocks, _build_streets_roads, _build_streets_commit, _build_slab, _build_edge]
	for path: String in HEIGHTS:
		_steps.append(_plant_kind.bind(path))
	var last := ceili(_plan.reach() / CHUNK)
	for z: int in range(-last - 1, last + 1):
		for x: int in range(-last, last):
			var spot := _corner(Vector2i(x, z))
			if _plan.holds(spot + (-spot).clamp(Vector2.ZERO, Vector2.ONE * CHUNK)):
				_chunks.append(Vector2i(x, z))
				_steps.append(_build_chunk.bind(Vector2i(x, z)))
				_steps.append(_build_trees.bind(Vector2i(x, z)))
	_steps.append(_prepare_far_trees)
	_steps.append(_commit_far_trees_next)


## Constrói o próximo pedaço. Falso quando acabou.
func build_next() -> bool:
	if _steps.is_empty():
		return false
	if not _steps[0].call():
		_steps.pop_front()
	return not _steps.is_empty()


func get_plan() -> FieldPlan:
	return _plan


## As árvores de que se chega perto, por modelo.
func get_trees() -> Array[TreeModel]:
	return _trees.values()


## O canto de um pedaço: as linhas da grade passam pela frente dos lugares próprios.
static func _corner(chunk: Vector2i) -> Vector2:
	return Vector2(chunk) * CHUNK - Vector2(0.0, CenterPlan.GATE_RADIUS)


# --- O chão ------------------------------------------------------------------

func _ground_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	_set_texture(material, "grass", GRASS)
	_set_texture(material, "dirt", DIRT)
	if _snow != null:
		_set_texture(material, "snow", _snow.ground_folder)
		material.set_shader_parameter("snow_tint", BiomeBuilder.snow_tint(_snow.ground_tint))
		material.set_shader_parameter("snow_meters", _snow.ground_meters)
	return material


static func _set_texture(material: ShaderMaterial, part: String, folder: String) -> void:
	var textures := CityDecor.pbr_textures(folder)
	material.set_shader_parameter(part + "_albedo", textures["albedo"])
	material.set_shader_parameter(part + "_normal", textures["normal"])


func _build_chunk(chunk: Vector2i) -> void:
	var corner := _corner(chunk)
	var side := CHUNK_CELLS + 1
	# As alturas, com uma volta a mais: a normal da beirada usa o vizinho do pedaço ao lado.
	var heights := PackedFloat32Array()
	for z: int in range(-1, side + 1):
		for x: int in range(-1, side + 1):
			heights.append(_plan.height_at(corner + Vector2(x, z) * CELL))
	var row := side + 2
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var covered: Array[bool] = []
	for z: int in side:
		for x: int in side:
			var p := corner + Vector2(x, z) * CELL
			var at := (z + 1) * row + x + 1
			vertices.append(Vector3(p.x, heights[at] - FieldPlan.SINK, p.y))
			normals.append(Vector3(heights[at - 1] - heights[at + 1], CELL * 2.0, heights[at - row] - heights[at + row]).normalized())
			covered.append(_plan.is_covered(p))
			colors.append(Color(_plan.snow_at(p) if _snow != null else 0.0, 0.0, 0.0))
	var indices := PackedInt32Array()
	var floor_faces := PackedVector3Array()
	for z: int in CHUNK_CELLS:
		for x: int in CHUNK_CELLS:
			var a := z * side + x
			var corners := PackedInt32Array([a, a + 1, a + side + 1, a, a + side + 1, a + side])
			if _needs_floor(corner + (Vector2(x, z) + Vector2.ONE * 0.5) * CELL):
				_add_floor(floor_faces, corner + Vector2(x, z) * CELL)
			if not (covered[a] and covered[a + 1] and covered[a + side] and covered[a + side + 1]):
				indices.append_array(corners)
	if not indices.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_add_mesh("Ground_%d_%d" % [chunk.x, chunk.y], mesh, _material)
	if not floor_faces.is_empty():
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(floor_faces)
		var body := _add_body("Slope", FOOTSTEP)
		_add_shape(body, shape, Transform3D.IDENTITY)


## Este quadrado precisa de colisão própria? Só onde se chega e o chão não é o plano de
## _build_slab.
func _needs_floor(middle: Vector2) -> bool:
	if middle.length() > _plan.wall_at(middle) + FLOOR_BEYOND + CELL \
			or _plan.places.any(func(place: Rect2) -> bool: return place.grow(-4.0).has_point(middle)):
		return false
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			var p := middle + Vector2(x, z) * CELL
			if _plan.on_mountain(p) or _plan.height_at(p) > 0.0:
				return true
	return false


func _add_floor(faces: PackedVector3Array, corner: Vector2) -> void:
	var is_rock: bool = [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE].any(
			func(offset: Vector2) -> bool: return _plan.on_mountain(corner + offset * CELL))
	var step := FINE_CELL if is_rock else CELL
	var count := roundi(CELL / step)
	var points := PackedVector3Array()
	for z: int in count + 1:
		for x: int in count + 1:
			var p := corner + Vector2(x, z) * step
			points.append(Vector3(p.x, _plan.ground_at(p), p.y))
	for z: int in count:
		for x: int in count:
			var a := z * (count + 1) + x
			for index: int in [a, a + 1, a + count + 2, a, a + count + 2, a + count + 1]:
				faces.append(points[index])


## O chão plano, até a mata. Ele fica um dedo abaixo do asfalto, da neve dos lugares próprios
## e da trilha: onde há outro chão, é nele que se pisa.
func _build_slab() -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(_plan.reach() * 2.0, 1.0, _plan.reach() * 2.0)
	_add_shape(_add_body("Ground", FOOTSTEP), box, Transform3D(Basis.IDENTITY, Vector3.DOWN * (FieldPlan.SINK + 0.5)))


## A parede invisível do fim do mundo, dentro da mata: nasce abaixo do chão plano, também
## onde há encosta por cima dele.
func _build_edge() -> void:
	var body := _add_body("Edge")
	for line: PackedVector2Array in _plan.wall_lines():
		for i: int in line.size() - 1:
			var middle := (line[i] + line[i + 1]) / 2.0
			var along := line[i + 1] - line[i]
			var box := BoxShape3D.new()
			var top := maxf(_plan.ground_at(line[i]), _plan.ground_at(line[i + 1])) + EDGE_WALL.y
			box.size = Vector3(EDGE_WALL.x, top + 1.0, along.length() + EDGE_WALL.x)
			_add_shape(body, box, Transform3D(Basis(Vector3.UP, atan2(along.x, along.y)),
					Vector3(middle.x, (top - 1.0) / 2.0, middle.y)))


# --- As ruas -----------------------------------------------------------------

## O asfalto em volta de cada quarteirão e o das ruas entre eles, em 3 passos leves para não
## estourar 50 ms num único quadro da montagem.
func _build_streets_blocks() -> void:
	_streets_asphalt = SurfaceTool.new()
	_streets_verge = SurfaceTool.new()
	for tool: SurfaceTool in [_streets_asphalt, _streets_verge]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_normal(Vector3.UP)
		tool.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
	_streets_body = _add_body("Streets")
	for cell: Vector2i in _plan.blocks:
		_add_flat_box(_streets_body, Vector2(cell) * CityLayout.BLOCK_PITCH, Vector2.ONE * CityLayout.BLOCK_SIZE)
	for part: Vector2i in _plan.streets:
		for shape: PackedVector2Array in _plan.streets[part]:
			_add_street(_streets_asphalt, _streets_verge, _streets_body, part, shape)


func _build_streets_roads() -> void:
	for road: FieldPlan.Road in _plan.roads:
		var ahead := (road.to - road.from) / 2.0
		var middle := (road.from + road.to) / 2.0
		var aside := ahead.normalized().orthogonal() * FieldPlan.ROAD_HALF
		_add_quad(_streets_asphalt, middle, aside, ahead, 0.0)
		for side: float in [-1.0, 1.0]:
			_add_verge(_streets_verge, middle + aside * side, ahead, aside.normalized() * side)
		var box := BoxShape3D.new()
		box.size = Vector3(FieldPlan.ROAD_HALF * 2.0, 1.0, ahead.length() * 2.0)
		_add_shape(_streets_body, box, Transform3D(Basis(Vector3.UP, atan2(ahead.x, ahead.y)), Vector3(middle.x, -0.5, middle.y)))


func _build_streets_commit() -> void:
	_add_mesh("Asphalt", _streets_asphalt.commit(), CityDecor.asphalt_material())
	var dirt := ShaderMaterial.new()
	dirt.shader = VERGE_SHADER
	_set_texture(dirt, "dirt", DIRT)
	_add_mesh("Verge", _streets_verge.commit(), dirt)
	_streets_asphalt = null
	_streets_verge = null
	_streets_body = null


## Um pedaço de rua de quarteirão: o asfalto, a colisão e, onde o asfalto acaba, a beira.
func _add_street(asphalt: SurfaceTool, verge: SurfaceTool, body: StaticBody3D, part: Vector2i, shape: PackedVector2Array) -> void:
	var faces := PackedVector3Array()
	for index: int in Geometry2D.triangulate_polygon(shape):
		faces.append(Vector3(shape[index].x, 0.0, shape[index].y))
	for i: int in range(0, faces.size(), 3):
		# A frente do triângulo olha sempre para cima, como no _add_quad.
		if (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).y > 0.0:
			var held := faces[i + 1]
			faces[i + 1] = faces[i + 2]
			faces[i + 2] = held
	for spot: Vector3 in faces:
		asphalt.set_uv(Vector2.ZERO)
		asphalt.add_vertex(spot)
	if shape.size() == 4 and is_equal_approx(shape[0].y, shape[1].y) and is_equal_approx(shape[1].x, shape[2].x) \
			and is_equal_approx(shape[2].y, shape[3].y):
		_add_flat_box(body, (shape[0] + shape[2]) / 2.0, shape[2] - shape[0])
	else:
		var floor_shape := ConcavePolygonShape3D.new()
		floor_shape.set_faces(faces)
		_add_shape(body, floor_shape, Transform3D.IDENTITY)

	var ends: Array[Vector2] = []  # para onde a beira de cada lado vai (zero = há chão do outro lado)
	for i: int in shape.size():
		var out := (shape[(i + 1) % shape.size()] - shape[i]).orthogonal().normalized()
		var next := part + Vector2i(out.round())
		if out.is_equal_approx(out.round()) and (_plan.streets.has(next) or (next % 2 == Vector2i.ZERO and _plan.blocks.has(next / 2))):
			out = Vector2.ZERO
		ends.append(out)
	for i: int in shape.size():
		if ends[i] == Vector2.ZERO:
			continue
		var corner := shape[(i + 1) % shape.size()]
		_add_verge(verge, (shape[i] + corner) / 2.0, (corner - shape[i]) / 2.0, ends[i])
		# A quina de fora: a beira dá a volta.
		var after := ends[(i + 1) % shape.size()]
		if after != Vector2.ZERO and absf(ends[i].dot(after)) < 0.01:
			_add_quad(verge, corner + (ends[i] + after) * VERGE / 2.0, after * VERGE / 2.0, ends[i] * VERGE / 2.0, -0.01,
					Rect2(0.0, 0.0, 1.0, 1.0))


## Chão plano com o alto em 0.
func _add_flat_box(body: StaticBody3D, middle: Vector2, size: Vector2) -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, 1.0, size.y)
	_add_shape(body, box, Transform3D(Basis.IDENTITY, Vector3(middle.x, -0.5, middle.y)))


## A faixa de terra de um lado do asfalto: some para fora.
func _add_verge(tool: SurfaceTool, edge: Vector2, along: Vector2, out: Vector2) -> void:
	_add_quad(tool, edge + out * VERGE / 2.0, along, out * VERGE / 2.0, -0.01, Rect2(0.0, 0.0, 0.0, 1.0))


## Um retângulo no chão, dado pelo meio e pelas duas metades dele. "uv" vai de -right a
## +right e de -down a +down.
func _add_quad(tool: SurfaceTool, middle: Vector2, right: Vector2, down: Vector2, height: float,
		uv: Rect2 = Rect2()) -> void:
	var order: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]
	if right.cross(down) < 0.0:
		order.reverse()  # a frente do triângulo olha sempre para cima
	for corner: Vector2 in order:
		var spot := middle + right * corner.x + down * corner.y
		tool.set_uv(uv.position + uv.size * (corner + Vector2.ONE) / 2.0)
		tool.add_vertex(Vector3(spot.x, height, spot.y))


# --- As árvores --------------------------------------------------------------

func _plant_kind(path: String) -> void:
	var trees := TreeModel.new()
	trees.name = path.get_file().get_basename().to_pascal_case()
	trees.dense = true
	add_child(trees)
	trees.setup(path, [] as Array[Transform3D], _tint_of(path))
	_trees[path] = trees


## A tinta de cada árvore é a do bioma que já a usa.
func _tint_of(path: String) -> Color:
	for spec: ScatterSpec in (_snow.scatter if _snow != null else [] as Array[ScatterSpec]):
		if spec.source == path:
			return spec.tint
	return Color.WHITE


func _build_trees(chunk: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, chunk])
	var corner := _corner(chunk)
	var near: Dictionary[String, Array] = {}
	var far: Dictionary[String, Array] = {}
	var trunks: Array[Vector3] = []
	var count := roundi(CHUNK / TREE_STEP)
	for i: int in count * count:
		var at := Vector2(i % count, floori(float(i) / count))
		var spot := corner + (at + Vector2(rng.randf(), rng.randf())) * CHUNK / count
		# O sorteio inteiro antes de decidir: a mesma árvore em todas as qualidades.
		var chance := rng.randf()
		var pick := rng.randf()
		var size := rng.randf()
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		if chance >= tree_chance(spot):
			continue
		var path := _kind_at(spot, pick)
		var model := _trees[path]
		var scale_up := lerpf(HEIGHTS[path].x, HEIGHTS[path].y, size) / maxf(model.model_height(), 0.01)
		var tree := Transform3D(turn.scaled(Vector3.ONE * scale_up), Vector3(spot.x, _plan.ground_at(spot) - 0.1, spot.y))
		var past := spot.length() - _plan.wall_at(spot)
		var is_far := past > PHOTO_BEYOND and _plan.wall_gap(spot) > PHOTO_BEYOND
		(far if is_far else near).get_or_add(path, [] as Array[Transform3D]).append(tree)
		if past < 2.0:
			trunks.append(tree.origin)
	for path: String in near:
		_trees[path].add(near[path])
	for path: String in far:
		var bucket: Array = _far_trees.get_or_add(path, [])
		bucket.append_array(far[path])
	if trunks.is_empty():
		return
	var body := _add_body("Trunks")
	var trunk := CylinderShape3D.new()
	trunk.radius = TRUNK_RADIUS
	trunk.height = BiomeScatter.COLLISION_HEIGHT_MAX
	for spot: Vector3 in trunks:
		_add_shape(body, trunk, Transform3D(Basis.IDENTITY, spot + Vector3.UP * trunk.height / 2.0))


## A chance de haver uma árvore num quadrado de TREE_STEP m (0 = nunca, 1 = sempre).
func tree_chance(p: Vector2) -> float:
	for place: Rect2 in _plan.places:
		if place.grow(3.0).has_point(p):
			return 0.0
	for yard: Rect2 in _plan.yards:
		if yard.grow(YARD_GAP).has_point(p):
			return 0.0
	var past := p.length() - _plan.wall_at(p)
	if past < 0.0 and _plan.street_gap(p) < STREET_GAP:
		return 0.0
	# A mata fechada, igual em todas as qualidades.
	if past < 0.0 and _plan.wall_gap(p) < FieldPlan.WOOD_INSIDE:
		return 1.0
	if _plan.on_mountain(p) or not _plan.holds(p):
		return 0.0  # a montanha tem a mata dela
	if past > 0.0 and _plan.wall_gap(p) < FieldPlan.WOOD_OUTSIDE:
		return 1.0
	if past > 0.0:
		return HILL_TREES * _amount
	for place: Rect2 in _plan.places:
		if place.grow(FieldPlan.SHELTER_WOOD).has_point(p) and p.y < place.end.y - 6.0:
			return SHELTER_TREES * _amount
	# No campo, em manchas. Perto da fonte, longe do que o centro tem ou vai ter de pé.
	if p.length() < CenterPlan.GATE_RADIUS + PIECE_GAP:
		var spot := Vector3(p.x, 0.0, p.y)
		if _plan.center.piece_at(spot, PIECE_GAP) != null or _plan.center.is_on_path(spot, STREET_GAP):
			return 0.0
	return CLUMP_TREES * _amount * smoothstep(0.10, 0.30, _patches.get_noise_2dv(p))


## Pinheiro na neve; no resto, manchas de árvore alta, com pinheiros e árvores baixas no meio.
func _kind_at(p: Vector2, pick: float) -> String:
	if _snow != null and _plan.snow_at(p) > 0.35 + pick * 0.3:
		return PINE
	if pick < 0.16:
		return SMALL
	return PINE if _patches.get_noise_2d(p.y + 400.0, p.x) > 0.12 + pick * 0.25 else TALL


## Agrupa todas as árvores distantes por espécie e célula larga (FAR_CELL m), criando um lote
## por passo de build_next() para manter os quadros da montagem leves (Fase 28.14).
func _prepare_far_trees() -> void:
	for path: String in HEIGHTS:
		var all: Array = _far_trees.get(path, [])
		_far_trees.erase(path)
		if all.is_empty():
			continue
		var by_cell: Dictionary[Vector2i, Array] = {}
		for t: Transform3D in all:
			var key := Vector2i(floori(t.origin.x / FAR_CELL), floori(t.origin.z / FAR_CELL))
			by_cell.get_or_add(key, []).append(t)
		for key: Vector2i in by_cell:
			_far_cells_queue.append([path, by_cell[key]])


func _commit_far_trees_next() -> bool:
	if _far_cells_queue.is_empty():
		return false
	var item: Array = _far_cells_queue.pop_front()
	_add_photos(item[0] as String, item[1] as Array)
	return not _far_cells_queue.is_empty()


## As árvores de que ninguém chega perto: só a foto, um desenho por célula larga.
func _add_photos(path: String, trees: Array) -> void:
	var species := TreeModel.species(path, _tint_of(path), true)
	if species.is_empty():
		return
	var photos := MultiMesh.new()
	photos.transform_format = MultiMesh.TRANSFORM_3D
	photos.mesh = species["impostor_mesh"]
	photos.instance_count = trees.size()
	var middle: Vector3 = (trees[0] as Transform3D).origin
	for i: int in trees.size():
		photos.set_instance_transform(i, (trees[i] as Transform3D).translated(-middle))
	var instance := MultiMeshInstance3D.new()
	instance.name = "FarTrees"
	instance.multimesh = photos
	instance.position = middle
	instance.material_override = species["impostor_material"]
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.extra_cull_margin = HEIGHTS[path].y  # a foto gira para a câmera
	add_child(instance, true)


# --- Peças -------------------------------------------------------------------

func _add_mesh(node_name: String, mesh: Mesh, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


## Um corpo parado, com a marca dos passos ("" = concreto).
func _add_body(node_name: String, footstep: String = "") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	if not footstep.is_empty():
		body.set_meta("footstep", footstep)
	add_child(body, true)
	return body


## Uma forma direto no corpo, sem um nó para cada uma.
static func _add_shape(body: StaticBody3D, shape: Shape3D, place: Transform3D) -> void:
	var owner_id := body.create_shape_owner(body)
	body.shape_owner_add_shape(owner_id, shape)
	body.shape_owner_set_transform(owner_id, place)
