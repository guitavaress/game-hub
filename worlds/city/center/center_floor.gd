class_name CenterFloor
extends RefCounted
## O PISO DE PEDRA do centro (Fase 28.5): o círculo da praça e a faixa de cada rua curta. O
## desenho das pedras, das faixas claras e da borda que falha é do center_paving.gdshader; aqui
## ficam só as malhas, que descem até a grama na borda.

## O material do piso: quem molha e escurece é o CityDecor, com o asfalto.
const SHADER: Shader = preload("res://worlds/city/center/center_paving.gdshader")
const GRAIN: String = "Concrete034"
## Metade da faixa da rua: passa um palmo por baixo das casas e dos muros (m).
const STREET_HALF: float = CenterPlan.STREET_HALF + 1.0
## A rua fica este tanto acima da praça, que ela cobre no começo (m).
const STREET_LIFT: float = 0.004
## Onde a borda desce até a grama: a largura da descida e até onde (m).
const SLOPE: float = 1.2
const STREET_SLOPE: float = 0.4
const BOTTOM: float = -FieldPlan.SINK
const SLICES: int = 96

static var _material: ShaderMaterial


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter("grain", CityDecor.pbr_textures(GRAIN)["albedo"])
		_material.set_shader_parameter("reach", CenterPlan.FLOOR_RADIUS)
		_material.set_shader_parameter("loop", Vector2(CenterPlan.LOOP_RADIUS - CenterPlan.LOOP_HALF, CenterPlan.LOOP_RADIUS + CenterPlan.LOOP_HALF))
		_material.set_shader_parameter("lane_half", CenterPlan.PLAZA_LANE_HALF)
		_material.set_shader_parameter("street_half", STREET_HALF)
		CityDecor.follow_ground(_material)
	return _material


## O círculo da praça.
static func plaza() -> MeshInstance3D:
	var tool := _start()
	var rings: Array[Vector2] = [Vector2(0.0, CityDecor.PLAZA_TOP), Vector2(CenterPlan.FLOOR_RADIUS - SLOPE, CityDecor.PLAZA_TOP),
			Vector2(CenterPlan.FLOOR_RADIUS, BOTTOM)]
	for ring: Vector2 in rings:
		for slice: int in SLICES + 1:
			var ahead := Heightfield.direction_of(TAU * slice / SLICES)
			tool.set_uv2(Vector2.ZERO)
			tool.add_vertex(Vector3(ahead.x * ring.x, ring.y, ahead.y * ring.x))
	for ring: int in rings.size() - 1:
		_add_strip(tool, ring * (SLICES + 1), (ring + 1) * (SLICES + 1), SLICES)
	return _finish(tool, "Paving")


## A faixa de uma rua, de "from" a "to" metros da fonte, no rumo dela.
static func street(heading: float, from: float, to: float) -> MeshInstance3D:
	var tool := _start()
	var top := CityDecor.PLAZA_TOP + STREET_LIFT
	var sides: Array[Vector2] = [Vector2(-STREET_HALF, BOTTOM), Vector2(-STREET_HALF + STREET_SLOPE, top),
			Vector2(STREET_HALF - STREET_SLOPE, top), Vector2(STREET_HALF, BOTTOM)]
	# O fim desce até o asfalto da ponta, que está no 0.
	var rows: Array[Vector2] = [Vector2(from, 0.0), Vector2(to - 1.0, 0.0), Vector2(to, 0.002 - top)]
	for row: Vector2 in rows:
		for side: Vector2 in sides:
			tool.set_uv(Vector2(side.x, row.x))
			tool.set_uv2(Vector2(1.0, 0.0))
			tool.add_vertex(Vector3(side.x, side.y + (row.y if side.y > 0.0 else 0.0), -row.x))
	for row: int in rows.size() - 1:
		_add_strip(tool, row * sides.size(), (row + 1) * sides.size(), sides.size() - 1)
	var node := _finish(tool, "StreetPaving")
	node.transform = CenterPlan.facing(heading, 0.0)
	return node


static func _start() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	return tool


## Os triângulos entre duas fileiras de pontos: a de dentro e a de fora, da esquerda para a
## direita de quem olha para fora.
static func _add_strip(tool: SurfaceTool, near: int, far: int, count: int) -> void:
	for i: int in count:
		for index: int in [near + i, far + i, far + i + 1, near + i, far + i + 1, near + i + 1]:
			tool.add_index(index)


static func _finish(tool: SurfaceTool, node_name: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = tool.commit()
	node.material_override = material()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
