class_name CenterMasonry
extends RefCounted
## AS PEDRAS EMPILHADAS do centro (Fase 28.5): o canteiro redondo das árvores e o muro baixo das
## ruas curtas, pedra por pedra, com a quina chanfrada e um tom para cada uma. O material é a
## pedra do CenterKit, que multiplica a cor do vértice: servem num lote (CenterKit.Batch).

## A quina de cada pedra e a junta entre duas (m).
const BEVEL: float = 0.022
const JOINT: float = 0.012
## Os tons das pedras de areia, os mesmos das peças do Blender.
const TONES: Array[Color] = [Color(1.12, 0.98, 0.78), Color(1.02, 0.90, 0.72), Color(1.20, 1.07, 0.87),
		Color(0.94, 0.85, 0.71), Color(1.08, 0.92, 0.71)]
const CAP: Color = Color(1.24, 1.12, 0.92)
const CORE: Color = Color(0.42, 0.37, 0.30)
## O canteiro: a altura, a grossura da beira e até onde vai a terra (m).
const PLANTER_HEIGHT: float = 0.44
const PLANTER_RIM: float = 0.26
const PLANTER_STONES: int = 14
const SEED: int = 285

static var _planter: Mesh
static var _wall: Mesh


## O canteiro de uma árvore da praça, com o monte de musgo dentro.
static func planter() -> Mesh:
	if _planter != null:
		return _planter
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var stones := _start("stone")
	var outer := CenterPlan.PLANTER_RADIUS
	var inner := outer - PLANTER_RIM
	# Duas fiadas desencontradas e, em cima, a beira clara, um dedo para fora.
	for course: Array in [[0.0, 0.17, 0.5, 0.03], [0.17, 0.33, 0.0, 0.03], [0.33, PLANTER_HEIGHT, 0.5, 0.0]]:
		var is_cap: bool = course[1] == PLANTER_HEIGHT
		for i: int in PLANTER_STONES:
			var from := TAU * (i + float(course[2])) / PLANTER_STONES
			var to := TAU * (i + 1 + float(course[2])) / PLANTER_STONES
			var corners := PackedVector2Array()
			var gap := JOINT / 2.0 / outer
			var out := outer - float(course[3])
			for step: int in 4:
				corners.append(Vector2.from_angle(lerpf(from + gap, to - gap, step / 3.0)) * out)
			for step: int in 4:
				corners.append(Vector2.from_angle(lerpf(to - gap, from + gap, step / 3.0)) * inner)
			_add_stone(stones, corners, course[0], float(course[1]) - (0.0 if is_cap else JOINT),
					(CAP if is_cap else TONES[rng.randi() % TONES.size()]) * rng.randf_range(0.92, 1.06))
	var ring := PackedVector2Array()
	for i: int in 28:
		ring.append(Vector2.from_angle(TAU * i / 28.0) * (outer - 0.06))
	_add_stone(stones, ring, 0.0, 0.32, CORE)
	stones.generate_tangents()
	_planter = stones.commit()

	var turf := _start("moss")
	const RINGS: int = 6
	const SLICES: int = 28
	for r: int in RINGS:
		for s: int in SLICES:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1)]:
				var away := float(r + corner.x) / RINGS
				var spot := Vector2.from_angle(TAU * (s + corner.y) / SLICES) * away * (inner + 0.03)
				turf.set_color(_vertex_color(Color(0.62, 0.66, 0.50) * lerpf(1.15, 0.7, away)))
				turf.set_uv(spot * CenterKit.UV_PER_METER)
				turf.set_normal(Vector3(spot.x * 0.4, 1.0, spot.y * 0.4).normalized())
				turf.add_vertex(Vector3(spot.x, 0.36 + 0.13 * (1.0 - away * away), spot.y))
	turf.generate_tangents()
	return turf.commit(_planter)


## O muro baixo de um lado da rua, ao longo do Z, com a origem no meio dele: o tamanho é o do
## CenterPlan (WALL_*).
static func low_wall() -> Mesh:
	if _wall != null:
		return _wall
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 1
	var stones := _start("stone")
	var half := (CenterPlan.WALL_SPAN.y - CenterPlan.WALL_SPAN.x) / 2.0
	var thick := CenterPlan.WALL_THICKNESS / 2.0
	var courses: Array[float] = [0.0, 0.24, 0.46, CenterPlan.WALL_HEIGHT - 0.12, CenterPlan.WALL_HEIGHT]
	for row: int in courses.size() - 1:
		var is_cap := row == courses.size() - 2
		var z := -half
		while z < half - 0.01:
			var length := 1.1 if is_cap else rng.randf_range(0.42, 0.8)
			if half - z - length < 0.3:
				length = half - z
			var wide := thick - (0.0 if is_cap else rng.randf_range(0.035, 0.055))
			_add_stone(stones, _rect(Vector2(-wide, z + JOINT / 2.0), Vector2(wide, z + length - JOINT / 2.0)),
					courses[row], courses[row + 1] - (0.0 if is_cap else JOINT),
					(CAP if is_cap else TONES[rng.randi() % TONES.size()]) * rng.randf_range(0.88, 1.06))
			z += length
	_add_stone(stones, _rect(Vector2(-thick + 0.08, -half + 0.03), Vector2(thick - 0.08, half - 0.03)), 0.0, courses[-2], CORE)
	stones.generate_tangents()
	_wall = stones.commit()
	return _wall


static func _start(material: String) -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(CenterKit.material(material))
	return tool


static func _rect(from: Vector2, to: Vector2) -> PackedVector2Array:
	return PackedVector2Array([from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)])


## O material multiplica a cor do vértice por VERTEX_GAIN, como nas peças do Blender.
static func _vertex_color(tone: Color) -> Color:
	return Color(tone.r / TrailModels.VERTEX_GAIN, tone.g / TrailModels.VERTEX_GAIN, tone.b / TrailModels.VERTEX_GAIN)


## Uma pedra: o contorno dela no chão (x, z; convexo ou quase), de "low" a "high", com a quina de
## cima chanfrada.
static func _add_stone(tool: SurfaceTool, outline: PackedVector2Array, low: float, high: float, tone: Color) -> void:
	tool.set_color(_vertex_color(tone))
	var middle := Vector2.ZERO
	for p: Vector2 in outline:
		middle += p / outline.size()
	var top := _inset(outline, BEVEL)
	var along := 0.0
	for i: int in outline.size():
		var j := (i + 1) % outline.size()
		var length := outline[i].distance_to(outline[j])
		for face: Array in [[outline[i], outline[j], low, outline[i], outline[j], high - BEVEL],
				[outline[i], outline[j], high - BEVEL, top[i], top[j], high]]:
			var a := Vector3(face[0].x, face[2], face[0].y)
			var b := Vector3(face[1].x, face[2], face[1].y)
			var c := Vector3(face[4].x, face[5], face[4].y)
			var d := Vector3(face[3].x, face[5], face[3].y)
			_add_face(tool, [a, b, c, d], [Vector2(along, a.y), Vector2(along + length, b.y), Vector2(along + length, c.y), Vector2(along, d.y)],
					Vector3((outline[i] + outline[j]).x / 2.0 - middle.x, 0.0, (outline[i] + outline[j]).y / 2.0 - middle.y))
		along += length
	var order := Geometry2D.triangulate_polygon(top)
	for k: int in range(0, order.size(), 3):
		var points: Array = []
		var uvs: Array = []
		for index: int in [order[k], order[k + 1], order[k + 2]]:
			points.append(Vector3(top[index].x, high, top[index].y))
			uvs.append(top[index])
		_add_face(tool, points, uvs, Vector3.UP)


## O contorno encolhido "by" metros para dentro, ponto a ponto.
static func _inset(outline: PackedVector2Array, by: float) -> PackedVector2Array:
	var count := outline.size()
	for side: float in [by, -by]:
		var result := PackedVector2Array()
		for i: int in count:
			var before := (outline[i] - outline[i - 1]).normalized().orthogonal()
			var after := (outline[(i + 1) % count] - outline[i]).normalized().orthogonal()
			result.append(outline[i] + (before + after) / maxf(1.0 + before.dot(after), 0.4) * side)
		if _area(result) < _area(outline):
			return result
	return outline


static func _area(outline: PackedVector2Array) -> float:
	var twice := 0.0
	for i: int in outline.size():
		twice += outline[i - 1].cross(outline[i])
	return absf(twice) / 2.0


## Uma face plana de 3 ou 4 pontos, com a frente para o lado de "out".
static func _add_face(tool: SurfaceTool, points: Array, uvs: Array, out: Vector3) -> void:
	var normal: Vector3 = (points[2] - points[0]).cross(points[1] - points[0]).normalized()
	var order: Array = [0, 1, 2] if points.size() == 3 else [0, 1, 2, 0, 2, 3]
	if normal.dot(out) < 0.0:
		normal = -normal
		order.reverse()
	tool.set_normal(normal)
	for index: int in order:
		tool.set_uv(uvs[index] * CenterKit.UV_PER_METER)
		tool.add_vertex(points[index])
