extends SceneTree
## Teste das peças do centro (Fase 28.2): o CenterKit e os modelos de
## tools/blender/gerar_centro.py.
##
## Cobre, medindo na MALHA (e não na constante que diz a medida):
##   - toda peça existe, com material do hub em toda superfície (nenhuma branca ou sem a textura
##     que o material pede), UV, normal para fora e dentro do orçamento de triângulos e de tamanho;
##   - os cinco arcos do contrato com a 28.1 existem, têm o mesmo vão livre, e uma pessoa de 2,2 m
##     passa com folga; a placa fica no mesmo lugar nos cinco; o portão enche o vão e cabe nele;
##   - o assento do banco e da cadeira e a beira da fonte estão na altura da pose de sentar;
##   - a arcada emenda de 2 em 2 m; toldo e placa do metrô passam por cima de quem anda; a boca do
##     metrô cabe no lugar da de hoje e deixa a escada livre;
##   - o tom pinta só o que tem cor de escolha; as peles trocam a parede e a telha; de noite a luz do
##     chão apaga e os vidros acendem; e nada disso muda os materiais da vila.

## Triângulos e KB de cada peça: [triângulos, KB].
const SMALL: Array[int] = [6000, 300]
const LARGE: Array[int] = [20000, 850]
const LARGE_PIECES: Array[StringName] = [&"arch_vila", &"arch_mata", &"arch_galpoes", &"arch_torres", &"arch_sobrados",
		&"arch_gate", &"fountain", &"metro_mouth"]
## Os destinos do contrato com a 28.1: o dado da ponta guarda "arch_<id>".
const TIPS: Array[String] = ["vila", "mata", "galpoes", "torres", "sobrados"]
const PERSON: float = 2.2
## A folga de cada lado de quem passa embaixo do arco, na altura da cabeça.
const SIDE_CLEARANCE: float = 1.5
## A pedra é torta: quanto a face dela pode passar da medida.
const ROUGH: float = 0.12
const FAR: float = 20.0
## Carregados na hora e sem tipo: eles usam os autoloads, que ainda não existem quando este
## script é compilado.
var _stops: GDScript
var _metro: GDScript
var _house: GDScript

var failures: int = 0
var _faces: Dictionary[Mesh, TriangleMesh] = {}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_stops = load("res://worlds/city/village/village_stops.gd")
	_metro = load("res://worlds/city/metro_entrance.gd")
	_house = load("res://worlds/city/village/village_house.gd")
	_check_pieces()
	_check_village_pieces()
	_check_arches()
	_check_gate()
	_check_seats()
	_check_square()
	_check_metro()
	_check_tone()
	_check_looks()
	_check_night()
	_check_batch()
	print("RESULTADO: ", "TUDO OK" if failures == 0 else "%d FALHA(S)" % failures)
	quit(failures)


# --- As peças ------------------------------------------------------------------------

func _check_pieces() -> void:
	for piece: StringName in CenterKit.PIECES:
		var mesh := CenterKit.mesh(piece)
		_check("%s existe" % piece, mesh != null)
		if mesh == null:
			continue
		var bad: Array[String] = []
		var parts: Array[Mesh] = [mesh]
		if CenterKit.glass(piece) != null:
			parts.append(CenterKit.glass(piece))
		var triangles := 0
		for part: Mesh in parts:
			for i: int in part.get_surface_count():
				var problem := _surface_problem(part, i)
				if not problem.is_empty():
					bad.append("superfície %d: %s" % [i, problem])
				triangles += (part.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		_check("%s: toda superfície tem material do hub, UV e normal %s" % [piece, bad], bad.is_empty())
		var budget := LARGE if piece in LARGE_PIECES else SMALL
		var kilobytes := FileAccess.get_file_as_bytes("%s%s.glb" % [CenterKit.FOLDER, piece]).size() / 1024
		_check("%s cabe no orçamento (%d triângulos, %d KB; até %s)" % [piece, triangles, kilobytes, budget],
				triangles <= budget[0] and kilobytes <= budget[1] and triangles > 0 and kilobytes > 0)
		var inside := _inside_out(mesh)
		_check("%s: as faces olham para fora (%.1f%% ao contrário)" % [piece, inside * 100.0], inside < 0.01)
		_check("%s pousa no chão (%.2f m)" % [piece, mesh.get_aabb().position.y],
				piece in [&"awning", &"flower_box"] or absf(mesh.get_aabb().position.y) < 0.13)


## O que está errado na superfície, ou "".
func _surface_problem(mesh: Mesh, surface: int) -> String:
	var arrays := mesh.surface_get_arrays(surface)
	if arrays[Mesh.ARRAY_TEX_UV] == null or arrays[Mesh.ARRAY_NORMAL] == null or arrays[Mesh.ARRAY_COLOR] == null:
		return "sem UV, normal ou cor"
	var material := mesh.surface_get_material(surface)
	if material is ShaderMaterial:
		var shader := material as ShaderMaterial
		if shader.shader != VillageKit.SNOW_SHADER:
			return "outro shader"
		for spec_name: String in CenterKit.MATERIALS:
			var spec := CenterKit.MATERIALS[spec_name]
			if material == CenterKit.material(spec_name) and spec.has("meters") \
					and not (shader.get_shader_parameter("albedo_map") is Texture2D and shader.get_shader_parameter("normal_map") is Texture2D):
				return "%s sem a textura" % spec_name
		return ""
	var plain := material as StandardMaterial3D
	if plain == null:
		return "sem material"
	if plain.albedo_texture == null and plain.albedo_color == Color.WHITE:
		return "branca"
	return ""


## A fração dos triângulos em que a normal guardada discorda do lado da face, e a dos raios de
## fora que batem no avesso de uma face.
func _inside_out(mesh: Mesh) -> float:
	var wrong := 0
	var total := 0
	for i: int in mesh.get_surface_count():
		if mesh.surface_get_material(i) == CenterKit.material("leaves"):
			continue  # o cartão da folha tem dois lados
		var arrays := mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for t: int in range(0, index.size(), 3):
			var a := vertices[index[t]]
			var face := (vertices[index[t + 2]] - a).cross(vertices[index[t + 1]] - a)
			if face.length() < 1e-6:
				continue
			total += 1
			if face.dot(normals[index[t]] + normals[index[t + 1]] + normals[index[t + 2]]) < 0.0:
				wrong += 1
	var box := mesh.get_aabb()
	for column: int in 24:
		for row: int in 24:
			var at := box.position + box.size * Vector3((column + 0.5) / 24.0, (row + 0.5) / 24.0, 0.0)
			for side: float in [-1.0, 1.0]:
				var hit := _solid(mesh).intersect_ray(Vector3(at.x, at.y, side * FAR), Vector3(0.0, 0.0, -side))
				if not hit.is_empty():
					total += 1
					if (hit["normal"] as Vector3).z * side < -0.01:
						wrong += 1
	return float(wrong) / maxi(total, 1)


## As peças do kit da vila que a 28.5 pede: existem, e a pele do centro as deixa sem neve.
func _check_village_pieces() -> void:
	for piece: StringName in [&"Prop_Vine1", &"Prop_Vine5", &"Prop_MetalFence_Ornament", &"Prop_MetalFence_Simple", &"Prop_Chimney2",
			&"Wall_UnevenBrick_Straight", &"Wall_Plaster_Window_Wide_Round", &"Wall_UnevenBrick_Door_Flat", &"Roof_RoundTiles_8x8", &"Roof_Dormer_RoundTile"]:
		var mesh := CenterKit.mesh(piece)
		var ok := mesh != null
		if ok:
			for i: int in mesh.get_surface_count():
				var material := mesh.surface_get_material(i)
				ok = ok and material != null and not material.resource_name.begins_with("MI_")
				if material is ShaderMaterial:
					ok = ok and (material as ShaderMaterial).get_shader_parameter("snow") == 0.0
		_check("%s vem do kit da vila, com material do hub e sem neve" % piece, ok)
	var vine := CenterKit.mesh(&"Prop_Vine1").surface_get_material(0) as StandardMaterial3D
	_check("a hera é recortada pela folha", vine != null and vine.albedo_texture != null
			and vine.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and not vine.vertex_color_use_as_albedo)
	_check("os nomes das peças juntam as do centro e as da vila", &"fountain" in CenterKit.piece_names()
			and &"Roof_RoundTiles_6x8" in CenterKit.piece_names())


# --- Os arcos ------------------------------------------------------------------------

func _check_arches() -> void:
	var spring := CenterKit.ARCH_SPAN.y - CenterKit.ARCH_SPAN.x / 2.0
	for tip: String in TIPS:
		var piece := StringName("arch_%s" % tip)
		_check("o arco de %s existe no CenterKit" % tip, piece in CenterKit.PIECES)
		if piece not in CenterKit.PIECES:
			continue
		var mesh := CenterKit.mesh(piece)
		# Nada atravessa o vão: uma malha de raios, da frente até atrás.
		var blocked := 0
		for x: float in range_float(-CenterKit.ARCH_SPAN.x / 2.0 + 0.03, CenterKit.ARCH_SPAN.x / 2.0 - 0.03, 40):
			for y: float in range_float(0.1, CenterKit.ARCH_SPAN.y - 0.03, 40):
				if y > spring and Vector2(x, y - spring).length() > CenterKit.ARCH_SPAN.x / 2.0 - 0.03:
					continue
				if _hits(mesh, Vector3(x, y, FAR), Vector3(x, y, -FAR)):
					blocked += 1
		_check("%s: o vão está livre (%d raios barrados)" % [piece, blocked], blocked == 0)
		# A largura e a altura, na fatia mais apertada.
		var width := INF
		var head := INF
		var height := INF
		for z: float in range_float(-0.5, 0.5, 11):
			height = minf(height, _reach(mesh, Vector3(0.0, 1.0, z), Vector3.UP) + 1.0)
			for y: float in range_float(0.2, spring, 14):
				width = minf(width, _reach(mesh, Vector3(0.0, y, z), Vector3.RIGHT) + _reach(mesh, Vector3(0.0, y, z), Vector3.LEFT))
			for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT]:
				head = minf(head, _reach(mesh, Vector3(0.0, PERSON, z), side))
		_check("%s: o vão mede %.2f x %.2f m" % [piece, width, height],
				absf(width - CenterKit.ARCH_SPAN.x) < ROUGH and absf(height - CenterKit.ARCH_SPAN.y) < ROUGH)
		_check("%s: quem tem 2,2 m passa com %.2f m de cada lado" % [piece, head - 0.3], head - 0.3 > SIDE_CLEARANCE)
		var plaque := CenterKit.ARCH_PLAQUE
		var worst := 0.0
		for corner: Vector2 in [Vector2.ZERO, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var at := Vector2(plaque.x, plaque.y) + corner * CenterKit.ARCH_PLAQUE_SIZE * 0.45
			worst = maxf(worst, absf(FAR - _reach(mesh, Vector3(at.x, at.y, FAR), Vector3.FORWARD) - plaque.z))
		_check("%s: a face da placa é lisa e está no lugar (erro de %.3f m)" % [piece, worst], worst < 0.012)


func _check_gate() -> void:
	var mesh := CenterKit.mesh(&"arch_gate")
	var box := mesh.get_aabb()
	var spring := CenterKit.ARCH_SPAN.y - CenterKit.ARCH_SPAN.x / 2.0
	var outside := 0
	for vertex: Vector3 in mesh.get_faces():
		var reach := absf(vertex.x) if vertex.y < spring else Vector2(vertex.x, vertex.y - spring).length()
		if reach > CenterKit.ARCH_SPAN.x / 2.0 + 0.001:
			outside += 1
	_check("o portão cabe no vão dos cinco arcos", outside == 0)
	_check("o portão enche o vão (%.2f x %.2f m)" % [box.size.x, box.end.y],
			CenterKit.ARCH_SPAN.x - box.size.x < 0.1 and CenterKit.ARCH_SPAN.y - box.end.y < 0.1)
	# Fechado: nem a cabeça de uma pessoa (22 cm) passa entre as barras.
	var widest := 0.0
	var last := -CenterKit.ARCH_SPAN.x / 2.0
	for x: float in range_float(last, -last, 1100):
		if _hits(mesh, Vector3(x, 1.6, 1.0), Vector3(x, 1.6, -1.0)):
			widest = maxf(widest, x - last)
			last = x
	_check("o portão está fechado (o maior buraco tem %.2f m)" % widest, widest > 0.0 and widest < 0.22)


# --- Sentar --------------------------------------------------------------------------

func _check_seats() -> void:
	var seat: float = _stops.BENCH_SEAT
	for piece: StringName in [&"bench", &"cafe_chair"]:
		var low := INF
		var high := -INF
		for x: float in ([-0.45, 0.0, 0.45] if piece == &"bench" else [-0.1, 0.0, 0.1]):
			for z: float in [0.0, 0.08, 0.16]:
				var top := _top(CenterKit.mesh(piece), Vector2(x, z), 0.6)
				low = minf(low, top)
				high = maxf(high, top)
		_check("%s: o assento está na altura da pose (%.3f a %.3f m; a pose pede %.2f)" % [piece, low, high, seat],
				high < seat + 0.01 and high > seat - 0.01 and low > seat - 0.04)
		_check("%s: o encosto fica atrás de quem senta" % piece, _hits(CenterKit.mesh(piece), Vector3(0.03, 0.74, 1.0), Vector3(0.03, 0.74, -1.0))
				and CenterKit.mesh(piece).get_aabb().get_center().z < 0.0)
	var wrong := 0
	for i: int in 48:
		var top := _top(CenterKit.mesh(&"fountain"), Vector2.from_angle(TAU * (i + 0.3) / 48.0) * 2.85, 3.0)
		if absf(top - seat) > 0.01:
			wrong += 1
	_check("a beira da fonte está na altura da pose em volta toda (%d de 48 fora)" % wrong, wrong == 0)


# --- A praça -------------------------------------------------------------------------

func _check_square() -> void:
	var fountain := CenterKit.mesh(&"fountain")
	var box := fountain.get_aabb()
	_check("a fonte tem %.2f m de raio e %.2f m de altura" % [box.end.x, box.end.y],
			absf(box.end.x - CenterKit.FOUNTAIN_RADIUS) < 0.02 and absf(box.end.y - 1.1) < 0.02)
	for water: Vector2 in CenterKit.FOUNTAIN_WATER:
		# O espelho d'água encosta na pedra: logo abaixo dele há pedra por fora, e em cima do meio, ar.
		var wall := _reach(fountain, Vector3(water.x - 0.3, water.y, 0.0), Vector3.RIGHT)
		_check("a água de raio %.2f encosta na borda (a %.3f m)" % [water.x, wall - 0.3], absf(wall - 0.3) < 0.04)
		var bed := _top(fountain, Vector2(water.x * 0.75, 0.0), water.y)
		_check("a água a %.2f m tem fundo embaixo (%.2f m)" % [water.y, bed], bed > 0.0 and bed < water.y - 0.02)

	var arcade := CenterKit.mesh(&"arcade")
	box = arcade.get_aabb()
	_check("a arcada emenda de 2 em 2 m (de %.3f a %.3f)" % [box.position.x, box.end.x],
			absf(box.position.x + 1.0) < 0.001 and absf(box.end.x - 1.0) < 0.001)
	_check("quem tem 2,2 m passa pela arcada", not _hits(arcade, Vector3(0.0, PERSON, 3.0), Vector3(0.0, PERSON, -3.0))
			and _reach(arcade, Vector3(0.0, 1.6, 0.0), Vector3.RIGHT) > 0.6)
	_check("a sacada tem o chão a %.2f m e avança %.2f m" % [CenterKit.ARCADE_BALCONY.x, CenterKit.ARCADE_BALCONY.y],
			absf(_top(arcade, Vector2(0.3, 0.6), 5.0) - CenterKit.ARCADE_BALCONY.x) < 0.01 and absf(box.end.z - CenterKit.ARCADE_BALCONY.y) < 0.02)
	_check("a galeria tem forro até o fundo", _hits(arcade, Vector3(0.3, 1.0, -CenterKit.ARCADE_GALLERY + 0.05), Vector3(0.3, 5.0, -CenterKit.ARCADE_GALLERY + 0.05)))

	var awning := CenterKit.mesh(&"awning").get_aabb()
	_check("o toldo passa por cima de quem anda (%.2f m) e cabe no módulo" % awning.position.y,
			awning.position.y > PERSON and awning.size.x <= 2.0 and awning.position.z > -0.01)
	var lamp := CenterKit.glass(&"lamp_post").get_aabb()
	_check("a luz do lampião fica dentro do vidro", lamp.has_point(CenterKit.LAMP_LIGHT) and lamp.position.y > 2.5)


func _check_metro() -> void:
	var mouth := CenterKit.mesh(&"metro_mouth")
	var box := mouth.get_aabb()
	var place: Rect2 = _metro.footprint()
	_check("a boca do metrô cabe no lugar da de hoje (%s em %s)" % [Rect2(box.position.x, box.position.z, box.size.x, box.size.z), place],
			place.encloses(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)))
	var opening: Vector2 = _metro.OPENING
	var rail: float = _metro.RAIL_HEIGHT - 0.02
	var blocked := 0
	for x: float in range_float(-opening.x / 2.0 + 0.03, opening.x / 2.0 - 0.03, 12):
		for z: float in range_float(-opening.y + 0.17, 0.5, 20):
			if _hits(mouth, Vector3(x, 0.02, z), Vector3(x, 2.25, z)):
				blocked += 1
				print("      barrado em ", Vector2(x, z))
	_check("a escada está livre até 2,25 m de altura (%d raios barrados)" % blocked, blocked == 0)
	_check("a guarda dos lados segura quem anda", _hits(mouth, Vector3(0.0, rail, -1.0), Vector3(2.0, rail, -1.0)))
	var sign_face := CenterKit.METRO_SIGN
	_check("a face da placa do metrô está no lugar",
			absf(FAR - _reach(mouth, Vector3(sign_face.x, sign_face.y, FAR), Vector3.FORWARD) - sign_face.z) < 0.01)
	var glass := CenterKit.glass(&"metro_mouth")
	for light: Vector3 in CenterKit.METRO_LIGHTS:
		_check("a luz do metrô %s fica dentro do vidro" % light, _hits(glass, light, light + Vector3.DOWN) and _hits(glass, light, light + Vector3.RIGHT)
				and _hits(glass, light, light + Vector3.LEFT))


# --- Os tons, as peles e a noite -----------------------------------------------------

## O alfa do vértice diz onde o tom da cópia pinta.
func _check_tone() -> void:
	for case: Array in [[&"awning", "cloth", true, true], [&"flower_box", "petals", true, true], [&"metro_mouth", "paint", true, true],
			[&"arch_sobrados", "plaster", false, true], [&"arcade", "stone", false, true]]:
		var painted := false
		var fixed := false
		var mesh := CenterKit.mesh(case[0])
		for i: int in mesh.get_surface_count():
			if mesh.surface_get_material(i) == CenterKit.material(case[1]):
				for color: Color in mesh.surface_get_arrays(i)[Mesh.ARRAY_COLOR] as PackedColorArray:
					painted = painted or color.a > 0.9
					fixed = fixed or color.a < 0.1
		_check("%s: o tom %s %s" % [case[0], "pinta só uma parte de" if case[2] else "não pinta", case[1]], painted == case[2] and fixed == case[3])
	for name: String in CenterKit.MATERIALS:
		var made := CenterKit.material(name) as ShaderMaterial
		_check("%s lê o tom de cada pedra e o da cópia" % name, made.get_shader_parameter("vertex_tone") == 1.0
				and made.get_shader_parameter("house_tint") == 1.0 and made.get_shader_parameter("snow") == 0.0)


func _check_looks() -> void:
	const WALL: StringName = &"Wall_UnevenBrick_Straight"
	const ROOF: StringName = &"Roof_RoundTiles_6x8"
	var brick := CenterKit.material("brick")
	_check("a pele de tijolo troca a pedra da parede", _has_material(CenterKit.mesh(WALL, CenterKit.BRICK), brick)
			and not _has_material(CenterKit.mesh(WALL), brick))
	var tints: Dictionary[Color, bool] = {}
	for look: StringName in CenterKit.TILES:
		var tiles := CenterKit.material("tiles_%s" % look) as ShaderMaterial
		_check("a telha %s chega ao telhado" % look, _has_material(CenterKit.mesh(ROOF, look), tiles))
		tints[tiles.get_shader_parameter("tint")] = true
	_check("são três cores de telha", tints.size() == 3)
	_check("sem pele, o telhado sai na primeira cor", _has_material(CenterKit.mesh(ROOF), CenterKit.material("tiles_%s" % CenterKit.TILES.keys()[0])))
	_check("a mesma peça com a mesma pele é uma malha só", CenterKit.mesh(ROOF, &"slate") == CenterKit.mesh(ROOF, &"slate"))
	var village := VillageKit.mesh(ROOF)
	_check("a vila continua com a telha e a neve dela", _has_material(village, VillageKit.material("MI_RoundTiles"))
			and (VillageKit.material("MI_RoundTiles") as ShaderMaterial).get_shader_parameter("snow") == VillageKit.MATERIALS["MI_RoundTiles"]["snow"])


func _check_night() -> void:
	VillageKit.set_day(1.0)
	var village_bounce: float = (VillageKit.material("MI_Plaster") as ShaderMaterial).get_shader_parameter("bounce")
	var stone := CenterKit.material("stone") as ShaderMaterial
	var plaster := CenterKit.material("MI_Plaster") as ShaderMaterial
	var glass := CenterKit.glass(&"lamp_post").surface_get_material(0) as StandardMaterial3D
	_check("o lampião tem a luz do da vila", CenterKit.LAMP_COLOR == _house.LAMP_COLOR
			and CenterKit.LAMP_GLOW == Vector2(_house.LAMP_GLOW_DAY, _house.LAMP_GLOW_NIGHT))
	CenterKit.set_day(1.0)
	var day := glass.emission_energy_multiplier
	_check("de dia o chão clareia as fachadas", float(stone.get_shader_parameter("bounce")) > 0.0 and float(plaster.get_shader_parameter("bounce")) > 0.0)
	_check("a luz do chão é quente", CenterKit.BOUNCE_COLOR.r > CenterKit.BOUNCE_COLOR.b * 1.2 and stone.get_shader_parameter("bounce_color") == CenterKit.BOUNCE_COLOR
			and plaster.get_shader_parameter("bounce_color") == CenterKit.BOUNCE_COLOR)
	CenterKit.set_day(0.0)
	_check("de noite a luz do chão apaga e o vidro acende", float(stone.get_shader_parameter("bounce")) == 0.0
			and float(plaster.get_shader_parameter("bounce")) == 0.0 and glass.emission_energy_multiplier > day * 2.0)
	_check("a noite do centro não mexe na vila", (VillageKit.material("MI_Plaster") as ShaderMaterial).get_shader_parameter("bounce") == village_bounce)
	CenterKit.set_day(1.0)


func _check_batch() -> void:
	var parent := Node3D.new()
	root.add_child(parent)
	var batch := CenterKit.Batch.new()
	for i: int in 5:
		batch.add(&"bench", Transform3D(Basis.IDENTITY, Vector3(i * 3.0, 0.0, 1.0)))
	batch.add(&"awning", Transform3D.IDENTITY, Color(0.2, 0.5, 0.3, 0.0))
	batch.add(&"Roof_RoundTiles_6x8", Transform3D.IDENTITY, Color.WHITE, &"slate")
	# Sem janela, a Godot não devolve o dado da cópia: o tom é lido no lote, antes de montar.
	var awning: Array = batch._copies[CenterKit.mesh(&"awning")]
	_check("o tom chega à cópia", awning[0][1] == Color(0.2, 0.5, 0.3, 0.0))
	var nodes := batch.build(parent)
	var counts: Array[int] = []
	for node: MultiMeshInstance3D in nodes:
		counts.append(node.multimesh.instance_count)
	_check("o lote faz um nó por malha: %s" % [counts], counts == ([5, 1, 1] as Array[int]))
	parent.free()


# --- As medidas na malha -------------------------------------------------------------

## A malha em centímetros: em metros, a Godot ignora os triângulos de poucos milímetros.
const CM: float = 100.0


func _solid(mesh: Mesh) -> TriangleMesh:
	if not _faces.has(mesh):
		var faces := mesh.get_faces()
		for i: int in faces.size():
			faces[i] *= CM
		var solid := TriangleMesh.new()
		solid.create_from_faces(faces)
		_faces[mesh] = solid
	return _faces[mesh]


func _hits(mesh: Mesh, from: Vector3, to: Vector3) -> bool:
	return not _solid(mesh).intersect_segment(from * CM, to * CM).is_empty()


## A distância de "from" até a malha na direção dada (FAR = nada no caminho).
func _reach(mesh: Mesh, from: Vector3, direction: Vector3) -> float:
	var hit := _solid(mesh).intersect_segment(from * CM, (from + direction * FAR) * CM)
	return FAR if hit.is_empty() else (hit["position"] as Vector3).distance_to(from * CM) / CM


## A altura da primeira superfície abaixo de "from_height", no ponto (x, z).
func _top(mesh: Mesh, at: Vector2, from_height: float) -> float:
	return from_height - _reach(mesh, Vector3(at.x, from_height, at.y), Vector3.DOWN)


func _has_material(mesh: Mesh, material: Material) -> bool:
	for i: int in mesh.get_surface_count():
		if mesh.surface_get_material(i) == material:
			return true
	return false


static func range_float(from: float, to: float, count: int) -> Array[float]:
	var values: Array[float] = []
	for i: int in count:
		values.append(lerpf(from, to, float(i) / (count - 1)))
	return values


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
