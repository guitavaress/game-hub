extends SceneTree
## Modelos da cabana (17.9.1b): contrato geométrico, materiais e orçamento.
## Mede os GLB importados de verdade, sem montar a casa nem mudar config.cfg.
## As medidas são de cabin_decor.gd, _add_armchair e _add_fireplace.
## 23.7: a cabana por fora (cabin_exterior.glb) casa com a sala da Home: nada
## dentro da sala, a janela e a porta abertas nos lugares dela, a chaminé em
## cima da lareira, o telhado com neve por cima e a varanda na escala de gente.
## 23.11: as duas camas de casal (bed_loft.glb e bed_cabin.glb), o contrato com
## a 23.12 (deitar o corpo): o colchão, o tampo dele, os travesseiros e a cabeceira.

const FOLDER: String = "res://assets/models/home/"
const TOLERANCE: float = 0.005
var failures: int = 0
var _faces: Dictionary = {}  # Mesh -> PackedVector3Array (lido uma vez)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	var chair: Dictionary = _model("armchair", ["wood", "fabric"], 300 * 1024,
			AABB(Vector3(-0.35, 0.0, -0.35), Vector3(0.7, 0.99, 0.7)))
	var fireplace: Dictionary = _model("fireplace", ["stone", "wood", "soot", "iron"], 800 * 1024,
			AABB(Vector3(0.0, 0.0, -1.0), Vector3(1.06, 1.57, 2.0)))
	if chair.has("fabric"):
		var cloth: Mesh = chair["fabric"]
		var seat: Variant = _hit(cloth, Vector3(0, 1.2, -0.08), Vector3(0, 0.1, -0.08))
		_check("assento livre pela frente (-Z), com topo a 49 cm",
				seat != null and absf(seat.y - 0.49) < 0.015)
		var back: Variant = _hit(cloth, Vector3(0, 0.80, -1), Vector3(0, 0.80, 1))
		_check("encosto atrás do assento (+Z), de frente para -Z",
				back != null and back.z > 0.14 and back.z < 0.24)
		var upper: Variant = _hit(cloth, Vector3(0, 1.2, 0.26), Vector3(0, 0.4, 0.26))
		_check("o topo de 99 cm pertence ao encosto, não à frente",
				upper != null and absf(upper.y - 0.99) < 0.015)
	if fireplace.has("stone") and fireplace.has("soot") and fireplace.has("iron"):
		var stone: Mesh = fireplace["stone"]
		var soot: Mesh = fireplace["soot"]
		var opening_clear: bool = true
		# A boca mantém 1 m de largura e 0,87 m de altura acima do degrau.
		# Raios no interior pegam só o fundo, nunca uma tampa de pedra.
		for y: float in [0.38, 0.8, 1.13]:
			for z: float in [-0.47, 0.0, 0.47]:
				var a := Vector3(1.2, y, z)
				var b := Vector3(-0.1, y, z)
				var back: Variant = _hit(soot, a, b)
				opening_clear = opening_clear and _hit(stone, a, b) == null
				opening_clear = opening_clear and back != null and absf(back.x - 0.1) < TOLERANCE
		_check("boca aberta para +X; fundo de fuligem junto da parede X=0", opening_clear)
		var pillar: Variant = _hit(stone, Vector3(1.2, 0.70, 0.70), Vector3(-0.1, 0.70, 0.70))
		_check("pilares avançam 70 cm, ao lado da abertura",
				pillar != null and pillar.x > 0.66 and pillar.x < 0.705)
		var floor_hit: Variant = _hit(soot, Vector3(0.32, 1.0, 0), Vector3(0.32, 0, 0))
		_check("fogo de código em (0,32; 0,32; 0) pousa no piso da boca",
				floor_hit != null and absf(floor_hit.y - 0.32) < TOLERANCE)
		var iron: Mesh = fireplace["iron"]
		_check("grade à frente do fogo (+X), abaixo do alto da boca",
				iron.get_aabb().position.x > 0.60 and iron.get_aabb().end.x < 0.76
				and iron.get_aabb().end.y < 0.68)
		var mantel: Mesh = fireplace["wood"]
		var top: Variant = _hit(mantel, Vector3(0.3, 2, -0.65), Vector3(0.3, 1, -0.65))
		_check("consolo a 1,57 m recebe o lampião e a chaminé de código",
				top != null and absf(top.y - 1.57) < TOLERANCE)
	_check_exterior()
	_check_beds()
	_check_no_instant_free()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


func _model(file: String, names: Array[String], budget: int, expected: AABB) -> Dictionary:
	print("\n== %s ==" % file)
	var path: String = FOLDER + file + ".glb"
	var packed: PackedScene = load(path) as PackedScene
	_check("%s.glb carrega" % file, packed != null)
	if packed == null:
		return {}
	var instance: Node3D = packed.instantiate() as Node3D
	var meshes: Dictionary = {}
	var bounds := AABB()
	var first: bool = true
	var valid: bool = true
	for node: Node in instance.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		var mesh: Mesh = mesh_node.mesh
		var key: String = String(node.name)
		var transform: Transform3D = mesh_node.transform
		var parent: Node = mesh_node.get_parent()
		while parent != instance:
			if parent is Node3D:
				transform = (parent as Node3D).transform * transform
			parent = parent.get_parent()
		# O leitor pode extrair a malha sem aplicar transformação oculta.
		_check("%s: vértices no referencial da raiz" % key, transform.is_equal_approx(Transform3D.IDENTITY))
		valid = valid and key in names and not meshes.has(key) and mesh != null
		if mesh == null:
			continue
		meshes[key] = mesh
		valid = valid and mesh.get_surface_count() == 1
		if mesh.get_surface_count() != 1:
			continue
		var material: Material = mesh.surface_get_material(0)
		valid = valid and material != null and material.resource_name == key
		var arrays: Array = mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var attributes_ok: bool = vertices.size() > 0 and normals.size() == vertices.size() and colors.size() == vertices.size()
		for v: Vector3 in vertices:
			attributes_ok = attributes_ok and v.is_finite()
		for n: Vector3 in normals:
			attributes_ok = attributes_ok and n.is_finite() and absf(n.length() - 1.0) < 0.02
		_check("%s: geometria finita, normais unitárias e cor/AO por vértice" % key, attributes_ok)
		if key in ["wood", "roof"]:
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			_check("Wood049: UV do veio disponível", uv.size() == vertices.size() and uv.size() > 0)
		var box: AABB = transform * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	_check("uma malha e um material por nome combinado", valid and meshes.size() == names.size())
	_check("raiz sem deslocamento, rotação ou escala", instance.transform.is_equal_approx(Transform3D.IDENTITY))
	_check("AABB preserva pegada, chão e altura (tolerância 5 mm)",
			bounds.position.distance_to(expected.position) < TOLERANCE
			and bounds.size.distance_to(expected.size) < TOLERANCE)
	print("   AABB: origem=%s tamanho=%s" % [bounds.position, bounds.size])
	var handle: FileAccess = FileAccess.open(path, FileAccess.READ)
	var bytes: int = handle.get_length()
	_check("arquivo dentro do orçamento (%d / %d bytes)" % [bytes, budget], bytes <= budget)
	# O GLB é só malha: nenhuma imagem duplicada, câmera, luz ou animação.
	handle.seek(12)
	var json_length: int = handle.get_32()
	var chunk_type: int = handle.get_32()
	var gltf: Dictionary = JSON.parse_string(handle.get_buffer(json_length).get_string_from_utf8())
	_check("texturas compartilhadas, sem imagens/luzes/câmeras/animações embutidas",
			chunk_type == 0x4e4f534a and not gltf.has("images") and not gltf.has("cameras")
			and not gltf.has("animations") and not gltf.get("extensions", {}).has("KHR_lights_punctual"))
	instance.free()
	return meshes


## A cabana por fora (23.7): o contrato com a sala da Home. As medidas vêm da
## própria Home (ROOM_SIZE, a janela, a porta) e da lareira da cabana: se a
## sala mudar, o teste avisa que a casca não casa mais.
func _check_exterior() -> void:
	# A AABB é a do gerar_cabana_fora.py: x ±5,79 (o beiral), da base de pedra
	# (10 cm dentro da neve, que fica em -0,51) à neve da cumeeira, e do monte
	# de neve do norte (na linha do beiral) ao pé da escada (sul). 23.7.1: o
	# orçamento cedeu para 1 MiB (a cabana mais rústica: troncos tortos, a
	# chaminé de seixos, mais neve e pingentes, o cepo com o machado).
	var shell: Dictionary = _model("cabin_exterior", ["wood", "stone", "roof", "snow", "chinking"], 1024 * 1024,
			AABB(Vector3(-5.7855, -0.61, -5.6), Vector3(11.571, 7.5708, 12.223)))
	if shell.size() != 5:
		return
	# As constantes lidas do script (sem compilar a Home, que pede os autoloads).
	var home: Dictionary = (load("res://worlds/home/home.gd") as GDScript).get_script_constant_map()
	var room: Vector3 = home["ROOM_SIZE"]
	var left: float = home["WINDOW_LEFT"]
	var right: float = home["WINDOW_RIGHT"]
	var sill: float = home["WINDOW_SILL_Y"]
	var center: Vector2 = Vector2(home["WINDOW_CENTER_X"], home["WINDOW_CENTER_Y"])
	var head: float = sill + (home["WINDOW_SIZE"] as Vector2).y
	var door_x: float = home["DOOR_X"]
	var door_width: float = home["DOOR_WIDTH"]
	var inside := AABB(Vector3(-room.x / 2.0, 0.0, -room.z / 2.0), room).grow(-0.01)
	var free: bool = true
	for part: String in shell:
		for v: Vector3 in (shell[part] as Mesh).get_faces():
			free = free and not inside.has_point(v)
	_check("nada da casca entra na sala de dentro (a sala é a da Home)", free)

	# A janela (parede norte): raios de fora até o vidro passam livres.
	var window_clear: bool = true
	for x: float in [left + 0.03, center.x, right - 0.03]:
		for y: float in [sill + 0.03, center.y, head - 0.03]:
			window_clear = window_clear and _first(shell, Vector3(x, y, -4.5), Vector3(x, y, -room.z / 2.0)).is_empty()
	_check("vão da janela aberto no lugar da janela da Home", window_clear)
	# E a parede fecha logo ao lado do vão (a casca não é só um buraco). Do
	# lado leste: no oeste, a 20 cm da moldura, já começa a chaminé.
	var beside: Dictionary = _first(shell, Vector3(right + 0.4, center.y, -4.5),
			Vector3(right + 0.4, center.y, -room.z / 2.0))
	_check("parede de troncos ao lado da janela", beside.get("part", "") == "wood")

	# A porta da rua (parede sul): livre de 5 cm a 2,25 m, na largura dela.
	var door_clear: bool = true
	for x: float in [door_x - door_width / 2.0 + 0.03, door_x, door_x + door_width / 2.0 - 0.03]:
		for y: float in [0.05, 1.2, 2.25]:
			door_clear = door_clear and _first(shell, Vector3(x, y, 4.6), Vector3(x, y, room.z / 2.0)).is_empty()
	_check("vão da porta aberto no lugar da porta da Home (1,3 x 2,25 m)", door_clear)

	# A varanda: o piso na altura do piso da sala, e dois degraus de 17 cm.
	var deck: Dictionary = _first(shell, Vector3(door_x, 1.0, 4.6), Vector3(door_x, -1.0, 4.6))
	_check("piso da varanda em y = 0, na frente da porta",
			deck.get("part", "") == "wood" and absf((deck["point"] as Vector3).y) < 0.01)
	var steps_ok: bool = true
	for step: int in [1, 2]:
		var z: float = 5.9 + (step - 0.5) * 0.28
		for x: float in [3.2, 4.4]:
			var tread: Dictionary = _first(shell, Vector3(x, 1.0, z), Vector3(x, -1.0, z))
			steps_ok = steps_ok and tread.get("part", "") == "stone" \
					and absf((tread["point"] as Vector3).y + 0.17 * step) < 0.03
	_check("dois degraus de pedra de 17 cm (piso de 28 cm) até a neve", steps_ok)
	var rail: Dictionary = _first(shell, Vector3(2.5, 2.0, 5.8), Vector3(2.5, 0.0, 5.8))
	_check("corrimão da varanda a 0,9 m do piso",
			rail.get("part", "") == "wood" and absf((rail["point"] as Vector3).y - 0.9) < 0.05)
	var beam: Dictionary = _first(shell, Vector3(3.7, 0.1, 5.8), Vector3(3.7, 3.0, 5.8))
	_check("vão livre da varanda acima de 2,1 m",
			not beam.is_empty() and (beam["point"] as Vector3).y > 2.1)

	# A chaminé de pedra fica por fora, em cima da lareira da cabana, e passa do beiral.
	var decor: Dictionary = (load("res://worlds/home/themes/cabin_decor.gd") as GDScript).get_script_constant_map()
	var fire_x: float = float(decor["FIREPLACE_X"])
	var top: Dictionary = _first(shell, Vector3(fire_x, 12.0, -4.4), Vector3(fire_x, 0.0, -4.4))
	_check("chaminé de pedra em cima da lareira, acima do beiral (> 6 m)",
			top.get("part", "") == "stone" and (top["point"] as Vector3).y > 6.0)
	var base_ok: bool = true
	for side: float in [-0.65, 0.65]:
		var x: float = fire_x + side
		base_ok = base_ok and _first(shell, Vector3(x, 1.0, -6.0), Vector3(x, 1.0, -room.z / 2.0)).get("part", "") == "stone"
	_check("base da chaminé cobre a largura da chaminé de dentro", base_ok)

	# O telhado fecha a sala, com neve por cima.
	var roof_ok: bool = true
	for x: float in [-4.0, 0.0, 4.0]:
		for z: float in [-3.0, 0.0, 3.0]:
			var hit: Dictionary = _first(shell, Vector3(x, 12.0, z), Vector3(x, 0.5, z))
			roof_ok = roof_ok and hit.get("part", "") == "snow" and (hit["point"] as Vector3).y > room.y + 0.3
	_check("telhado por cima de toda a sala, com neve", roof_ok)


## As camas (23.11), na escala de gente de verdade (Pronto para VR): o colchão
## de casal (1,40 x 1,90 m) com o tampo a 0,45 m no loft e a 0,55 m na cabana,
## a cabeceira a ~1 m no -z e a origem no chão, no meio do pé (a AABB termina
## em z = 0; na cabana, a casca dos postes passa 3 mm). Os números são os do
## gerar_cama.py e do README da pasta.
func _check_beds() -> void:
	var beds: Array = [
		# arquivo, malhas, AABB, tampo do colchão, meio do colchão (z), topo do travesseiro
		["bed_loft", ["wood", "fabric", "mattress", "sheet", "blanket", "pillow"],
				AABB(Vector3(-0.86, 0.0, -2.15), Vector3(1.72, 1.045, 2.15)), 0.45, -1.05, 0.586],
		["bed_cabin", ["wood", "mattress", "sheet", "quilt", "blanket", "pillow"],
				AABB(Vector3(-0.8268, 0.0, -2.2155), Vector3(1.6552, 1.08, 2.2183)), 0.55, -1.115, 0.686],
	]
	for bed: Array in beds:
		var file: String = bed[0]
		var names: Array[String] = []
		names.assign(bed[1])
		var parts: Dictionary = _model(file, names, 300 * 1024, bed[2])
		if parts.size() != names.size():
			continue
		var top: float = bed[3]
		var middle: float = bed[4]
		var pillow_top: float = bed[5]
		var mattress: Mesh = parts["mattress"]
		var box: AABB = mattress.get_aabb()
		_check("%s: colchão de casal 1,40 x 1,90 m, centrado no x" % file,
				absf(box.size.x - 1.4) < 0.01 and absf(box.size.z - 1.9) < 0.01
				and absf(box.get_center().x) < 0.005 and absf(box.get_center().z - middle) < 0.005)
		var hit: Variant = _hit(mattress, Vector3(0, 2, middle), Vector3(0, 0, middle))
		_check("%s: tampo do colchão a %.2f m (1 cm)" % [file, top], hit != null and absf(hit.y - top) < 0.01)
		# A roupa de cama cobre o colchão: de cima, no meio, o primeiro encontro
		# é o lençol ou a colcha, a menos de 3 cm do tampo.
		var cover: Dictionary = _first(parts, Vector3(0, 2, middle), Vector3(0, 0, middle))
		_check("%s: lençol/colcha por cima do colchão, encostado nele" % file,
				cover.get("part", "") in ["sheet", "quilt"] and (cover["point"] as Vector3).y > top
				and (cover["point"] as Vector3).y - top < 0.03)
		# Os dois travesseiros, na cabeceira: o lugar da cabeça para a 23.12.
		var head_end: float = middle - 0.95
		for x: float in [-0.335, 0.335]:
			var z: float = head_end + 0.24
			var pillow: Dictionary = _first(parts, Vector3(x, 2, z), Vector3(x, 0, z))
			_check("%s: travesseiro em (%.3f, %.3f), com o topo a %.3f m (1 cm)" % [file, x, z, pillow_top],
					pillow.get("part", "") == "pillow" and absf((pillow["point"] as Vector3).y - pillow_top) < 0.01)
		# A cabeceira no -z, atrás da cabeça do colchão, com o alto a ~1 m.
		var board: Dictionary = _first(parts, Vector3(0, 0.9, 0.5), Vector3(0, 0.9, -3.0))
		_check("%s: cabeceira no -z, logo atrás do colchão" % file,
				board.get("part", "") in ["wood", "fabric"] and (board["point"] as Vector3).z < head_end
				and (board["point"] as Vector3).z > head_end - 0.1)
		var crown: Dictionary = _first(parts, Vector3(0, 2, head_end - 0.1), Vector3(0, 0, head_end - 0.1))
		_check("%s: o alto da cabeceira entre 0,95 e 1,1 m" % file,
				not crown.is_empty() and (crown["point"] as Vector3).y > 0.95 and (crown["point"] as Vector3).y < 1.1)


## O primeiro encontro do segmento com qualquer parte: {"part", "point"}, ou vazio.
func _first(parts: Dictionary, from: Vector3, to: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var nearest: float = INF
	for part: String in parts:
		var point: Variant = _hit(parts[part], from, to)
		if point != null and from.distance_squared_to(point) < nearest:
			nearest = from.distance_squared_to(point)
			best = {"part": part, "point": point}
	return best


## Primeiro encontro do segmento com os triângulos da malha (sem física).
func _hit(mesh: Mesh, from: Vector3, to: Vector3) -> Variant:
	if not _faces.has(mesh):
		_faces[mesh] = mesh.get_faces()
	var faces: PackedVector3Array = _faces[mesh]
	var result: Variant = null
	var nearest: float = INF
	for i: int in range(0, faces.size(), 3):
		var point: Variant = Geometry3D.segment_intersects_triangle(from, to, faces[i], faces[i + 1], faces[i + 2])
		if point != null:
			var distance: float = from.distance_squared_to(point)
			if distance < nearest:
				nearest = distance
				result = point
	return result


## Nada da casa libera um nó na hora (24.2): um free() no meio da montagem deixa
## as peças novas ligadas às luzes da praça ("did not unpair"), e a Godot pode
## cair. Sem janela ela não acusa, então aqui se confere o código; quem vê o
## defeito de verdade é tools/provar_troca_de_casa.sh.
func _check_no_instant_free() -> void:
	print("== a casa só libera com queue_free ==")
	var re := RegEx.new()
	re.compile("\\bfree\\b")  # não pega queue_free: o "_" faz parte da palavra
	var read: Array[String] = []
	var offenders: Array[String] = []
	for folder: String in ["res://worlds/home", "res://worlds/home/themes"]:
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with(".gd"):
				continue
			read.append(file)
			var lines := FileAccess.get_file_as_string(folder + "/" + file).split("\n")
			for i in lines.size():
				if re.search(lines[i].split("#")[0]) != null:
					offenders.append("%s:%d" % [file, i + 1])
	_check("leu os scripts da casa (%d)" % read.size(), "home_models.gd" in read and "cabin_decor.gd" in read)
	_check("nenhum free() na hora (%s)" % ", ".join(offenders), offenders.is_empty())


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
