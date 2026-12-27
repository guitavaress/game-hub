extends SceneTree
## Os modelos da equipe da luz (Fase 26.11): o contrato com quem os anima (26.12).
## Mede os .glb importados de verdade, sem montar a cidade: os nomes e quem é mãe
## de quem, o pivô de cada junta, os pés no chão, a barriga que enche de baixo
## para cima, o que distingue cada robô, a escada, a caixa e o tamanho dos
## arquivos. O contrato em texto está em assets/models/light_crew/README.md.

const FOLDER: String = "res://assets/models/light_crew/"
const BUDGET: int = 300 * 1024
const EPS: float = 0.002

## arquivo -> { peça: [mãe ("" = a raiz), material, pivô no espaço do arquivo] }
const PARTS: Dictionary = {
	"robot": {
		"body": ["", "iron", Vector3(0, 0.150, 0)],
		"body_brass": ["body", "brass", Vector3(0, 0.150, 0)],
		"belly": ["body", "glass", Vector3(0, 0.200, 0)],
		"key": ["body", "brass", Vector3(0, 0.312, -0.190)],
		"head": ["body", "enamel", Vector3(0, 0.472, 0)],
		"visor": ["head", "visor", Vector3(0, 0.472, 0)],
		"hood": ["head", "brass", Vector3(0, 0.472, 0)],
		"eyes": ["head", "eyes", Vector3(0, 0.558, 0)],
		"arm_left": ["body", "iron", Vector3(0.214, 0.447, 0)],
		"forearm_left": ["arm_left", "iron", Vector3(0.214, 0.317, 0)],
		"hand_left": ["forearm_left", "brass", Vector3(0.214, 0.182, 0)],
		"leg_left": ["", "brass", Vector3(0.082, 0.150, 0)],
		"foot_left": ["leg_left", "iron", Vector3(0.082, 0.062, 0)],
		"arm_right": ["body", "iron", Vector3(-0.214, 0.447, 0)],
		"forearm_right": ["arm_right", "iron", Vector3(-0.214, 0.317, 0)],
		"hand_right": ["forearm_right", "brass", Vector3(-0.214, 0.182, 0)],
		"leg_right": ["", "brass", Vector3(-0.082, 0.150, 0)],
		"foot_right": ["leg_right", "iron", Vector3(-0.082, 0.062, 0)],
	},
	"hat": {"hat": ["", "wool", Vector3.ZERO]},
	"scarf": {
		"scarf": ["", "wool", Vector3.ZERO],
		"scarf_tail": ["scarf", "wool", Vector3(0.1338, 0.328, 0.1292)],
	},
	"shovel": {"shovel": ["", "paint", Vector3(-0.128, 0.250, -0.208)]},
	"ladder": {
		"wood": ["", "wood", Vector3.ZERO],
		"iron": ["", "iron", Vector3.ZERO],
	},
	"toolbox": {
		"box": ["", "paint", Vector3.ZERO],
		"box_brass": ["box", "brass", Vector3.ZERO],
		"tools": ["box", "iron", Vector3.ZERO],
		"wrench": ["box", "iron", Vector3(0.055, 0.112, 0.030)],
		"lid": ["box", "paint", Vector3(0, 0.150, -0.095)],
		"lid_brass": ["lid", "brass", Vector3(0, 0.150, -0.095)],
		"handle": ["lid", "iron", Vector3(0, 0.186, 0)],
	},
	"bulb": {
		"brass": ["", "brass", Vector3.ZERO],
		"bulb": ["", "bulb", Vector3.ZERO],
	},
}
## Os que levam o material de dentro do .glb; os outros usam o .tres da pasta.
const OWN_MATERIAL: Array[String] = ["visor", "eyes", "bulb"]
const RUNGS: int = 12
const RUNG_STEP: float = 0.16

var failures: int = 0
var _scenes: Dictionary = {}  # arquivo -> Node3D (a cena montada)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	for file: String in PARTS:
		_check_file(file)
	if _scenes.size() == PARTS.size():
		_check_stance()
		_check_joints()
		_check_belly()
		_check_differences()
		_check_ladder()
		_check_toolbox()
	for scene: Node3D in _scenes.values():
		scene.free()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


## Os nomes, a árvore, os pivôs, os materiais e o tamanho de um arquivo.
func _check_file(file: String) -> void:
	print("\n== %s ==" % file)
	var path: String = FOLDER + file + ".glb"
	var packed: PackedScene = load(path) as PackedScene
	_check("%s.glb carrega" % file, packed != null)
	if packed == null:
		return
	var scene: Node3D = packed.instantiate() as Node3D
	var expected: Dictionary = PARTS[file]
	var found: Array[String] = []
	var wrong: Array[String] = []
	for node: Node in scene.find_children("*", "Node3D", true, false):
		var key: String = String(node.name)
		found.append(key)
		if not expected.has(key) or not node is MeshInstance3D:
			continue
		var part := node as MeshInstance3D
		var parent: String = "" if part.get_parent() == scene else String(part.get_parent().name)
		if parent != expected[key][0]:
			wrong.append("%s é filha de '%s'" % [key, parent])
		if part.mesh == null or part.mesh.get_surface_count() != 1:
			wrong.append("%s não tem uma superfície só" % key)
			continue
		var material: Material = part.mesh.surface_get_material(0)
		var wanted: String = expected[key][1]
		if wanted in OWN_MATERIAL:
			if material == null or material.resource_name != wanted:
				wrong.append("%s sem o material %s" % [key, wanted])
		elif material == null or material.resource_path != FOLDER + wanted + "_material.tres":
			wrong.append("%s sem o %s_material.tres" % [key, wanted])
		elif material is BaseMaterial3D and not (material as BaseMaterial3D).vertex_color_use_as_albedo:
			wrong.append("%s não usa a cor dos vértices" % key)
		# Nó parado = sem giro nem escala: a animação parte do zero.
		if not part.basis.is_equal_approx(Basis.IDENTITY):
			wrong.append("%s vem girada ou com escala" % key)
		var pivot: Vector3 = _to_root(part, scene).origin
		if pivot.distance_to(expected[key][2]) > EPS:
			wrong.append("%s com o pivô em %s" % [key, pivot])
	found.sort()
	var names: Array = expected.keys()
	names.sort()
	_check("%s: as peças têm os nomes combinados %s" % [file, "" if found == Array(names, TYPE_STRING, "", null) else str(found)],
			found == Array(names, TYPE_STRING, "", null))
	_check("%s: mãe, material e pivô de cada peça %s" % [file, "" if wrong.is_empty() else str(wrong)], wrong.is_empty())
	var bytes: int = FileAccess.get_file_as_bytes(path).size()
	_check("%s: cabe no orçamento (%d de %d bytes)" % [file, bytes, BUDGET], bytes > 0 and bytes <= BUDGET)
	if found == Array(names, TYPE_STRING, "", null):
		_scenes[file] = scene
	else:
		scene.free()


## Em pé: os pés no chão, a altura de 75 cm, a frente no +Z e a esquerda no +X.
func _check_stance() -> void:
	print("\n== em pé ==")
	var scene: Node3D = _scenes["robot"]
	for side: String in ["left", "right"]:
		var foot: AABB = _box("robot", "foot_" + side)
		_check("o pé %s toca o chão (%.4f)" % [side, foot.position.y], absf(foot.position.y) < 0.001)
		var sole: int = 0
		for v: Vector3 in _vertices("robot", "foot_" + side):
			sole += 1 if v.y < 0.001 else 0
		_check("a sola %s é plana: apoia em volta, e não num ponto só" % side, sole >= 12)
	var bounds := AABB()
	var first: bool = true
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = _box("robot", String(node.name))
		bounds = box if first else bounds.merge(box)
		first = false
	_check("nada passa do chão para baixo", bounds.position.y > -0.001)
	_check("cerca de 75 cm de altura (%.3f)" % bounds.size.y, absf(bounds.size.y - 0.75) < 0.02)
	_check("cabe numa porta de casa: até 55 cm de largura", bounds.size.x < 0.55)
	_check("a cara no +Z e a corda nas costas",
			_box("robot", "eyes").position.z > 0.1 and _box("robot", "key").end.z < -0.1)


## O pivô está mesmo na junta: perto da própria peça e da peça de cima.
func _check_joints() -> void:
	print("\n== juntas ==")
	for joint: Array in [["head", "body_brass", 0.13], ["arm_left", "body", 0.03], ["arm_right", "body", 0.03],
			["forearm_left", "arm_left", 0.02], ["forearm_right", "arm_right", 0.02],
			["hand_left", "forearm_left", 0.06], ["hand_right", "forearm_right", 0.06],
			["foot_left", "leg_left", 0.03], ["foot_right", "leg_right", 0.03], ["key", "body_brass", 0.03]]:
		var pivot: Vector3 = PARTS["robot"][joint[0]][2]
		var own: float = _distance(_vertices("robot", joint[0]), pivot)
		var other: float = _distance(_vertices("robot", joint[1]), pivot)
		_check("%s gira encostada em %s (%.3f e %.3f m)" % [joint[0], joint[1], own, other],
				own < joint[2] and other < joint[2])
	# Piscar é achatar os olhos em Y: o pivô fica no meio deles.
	var eyes: AABB = _box("robot", "eyes")
	_check("os olhos piscam no próprio meio", absf(eyes.get_center().y - 0.558) < EPS)
	# O olhar desliza pelo visor quando os olhos giram em Y: sempre por fora dele.
	var outside: bool = true
	for v: Vector3 in _vertices("robot", "eyes"):
		if v.z > 0.0 and absf(v.y - 0.558) < 0.02:
			outside = outside and Vector2(v.x, v.z).length() > 0.16
	_check("os olhos ficam na frente do visor em toda a volta", outside)
	# O que a mão segura passa pelo pivô, ao longo do X.
	for side: String in ["left", "right"]:
		var part: String = "hand_" + side
		var finger := Vector3(0.0105, 0, 0)  # os dois dedos de trás ficam lado a lado
		var grip: Vector3 = PARTS["robot"][part][2]
		_check("a mão %s fecha em volta de um cabo, sem furá-lo" % side,
				_hit("robot", part, grip - Vector3(0.1, 0, 0), grip + Vector3(0.1, 0, 0)) == null
				and _hit("robot", part, grip, grip + Vector3(0, 0.1, 0)) != null
				and _hit("robot", part, grip, grip + Vector3(0, 0, 0.1)) != null
				and _hit("robot", part, grip + finger, grip + finger - Vector3(0, 0, 0.1)) != null)
	# A perna é um pistão: 4 cm de folga por dentro do corpo.
	_check("a perna sobra por dentro do corpo", _box("robot", "leg_left").end.y > 0.19)


## A barriga: malha própria, com a altura no UV e o número "fill" por robô.
func _check_belly() -> void:
	print("\n== barriga ==")
	var belly: MeshInstance3D = (_scenes["robot"] as Node3D).find_child("belly", true, false) as MeshInstance3D
	var arrays: Array = belly.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	_check("a barriga tem UV", uvs.size() == vertices.size() and uvs.size() > 0)
	if uvs.size() != vertices.size() or uvs.is_empty():
		return
	var height: float = belly.mesh.get_aabb().size.y
	_check("o vidro começa no pivô e tem 22,8 cm (%.3f)" % height,
			absf(height - 0.228) < EPS and absf(belly.mesh.get_aabb().position.y) < EPS)
	var worst: float = 0.0
	for i: int in vertices.size():
		worst = maxf(worst, absf(uvs[i].y - vertices[i].y / height))
	_check("UV.y é a altura: 0 embaixo, 1 em cima (erro %.4f)" % worst, worst < 0.01)
	var material: ShaderMaterial = belly.mesh.surface_get_material(0) as ShaderMaterial
	_check("um material serve aos três: \"fill\" é de cada robô", material != null and material.shader != null
			and material.shader.code.contains("instance uniform float fill"))


## Os três se reconhecem: cada um com uma peça, no lugar dela, de cor bem diferente.
func _check_differences() -> void:
	print("\n== o que distingue cada um ==")
	# O gorro mora na cabeça; o cachecol e a pá, no corpo.
	var on_head := Vector3(0, 0.472, 0)
	var on_body := Vector3(0, 0.150, 0)
	var hat: AABB = _box("hat", "hat")
	hat.position += on_head
	_check("o gorro cobre o capuz e deixa os olhos livres",
			hat.position.y > _box("robot", "eyes").end.y and hat.end.y > _box("robot", "hood").end.y)
	var low: float = INF
	var front_top: float = -INF  # na frente ele cai; nas costas sobe mais
	for v: Vector3 in _vertices("scarf", "scarf"):
		low = minf(low, v.y + on_body.y)
		if v.z > 0.1:
			front_top = maxf(front_top, v.y + on_body.y)
	_check("o cachecol fica no pescoço, abaixo dos olhos e fora da barriga (%.3f a %.3f)" % [low, front_top],
			front_top < _box("robot", "eyes").position.y and low > 0.428)
	var tail: AABB = _box("scarf", "scarf_tail")
	_check("a ponta do cachecol não tapa o meio da barriga", tail.position.x > 0.05)
	var shovel: AABB = _box("shovel", "shovel")
	shovel.position += on_body
	_check("a pá aparece acima da cabeça, atrás do ombro direito",
			shovel.end.y > 0.76 and shovel.end.z < -0.12 and shovel.get_center().x < -0.05)
	var hues: Array[float] = []
	for piece: String in ["hat", "scarf", "shovel"]:
		var color: Color = _main_color(piece, piece)
		_check("%s: cor forte (saturação %.2f)" % [piece, color.s], color.s > 0.7)
		hues.append(color.h)
	var closest: float = 1.0
	for i: int in 3:
		var gap: float = absf(hues[i] - hues[(i + 1) % 3])
		closest = minf(closest, minf(gap, 1.0 - gap))
	_check("as três cores são bem diferentes (%.3f)" % closest, closest > 0.05)


func _check_ladder() -> void:
	print("\n== escada ==")
	var wood: AABB = _box("ladder", "wood")
	var feet: AABB = _box("ladder", "iron")
	_check("apoia no chão e tem 2,10 m", absf(feet.position.y) < EPS and absf(wood.end.y - 2.10) < 0.01)
	var right: bool = true
	for k: int in RUNGS:
		var y: float = RUNG_STEP * (k + 1)
		right = right and _hit("ladder", "wood", Vector3(0, y, 1), Vector3(0, y, -1)) != null
		right = right and _hit("ladder", "wood", Vector3(0, y + 0.08, 1), Vector3(0, y + 0.08, -1)) == null
	_check("12 degraus, de 16 em 16 cm", right)


func _check_toolbox() -> void:
	print("\n== caixa de ferramentas ==")
	_check("a caixa apoia no chão", absf(_box("toolbox", "box_brass").position.y) < EPS)
	var above := Vector3(-0.10, 0.4, 0.004)
	var inside := Vector3(-0.10, 0.0, 0.004)
	_check("fechada, a tampa cobre as ferramentas", _hit("toolbox", "lid", above, inside) != null)
	_check("aberta, dá para ver e pegar o que tem dentro", _hit("toolbox", "box", above, Vector3(-0.10, 0.10, 0.004)) == null
			and _hit("toolbox", "tools", above, inside) != null)
	_check("a tampa gira pela borda de trás", absf(_box("toolbox", "lid").position.z + 0.095) < EPS
			and absf(_box("toolbox", "lid").position.y - 0.150) < EPS)
	_check("a chave inglesa cabe na caixa fechada", _box("toolbox", "wrench").end.y < 0.150)


# --- Medir ---------------------------------------------------------------------

func _to_root(node: Node3D, root_node: Node3D) -> Transform3D:
	var result: Transform3D = node.transform
	var parent: Node = node.get_parent()
	while parent != root_node:
		result = (parent as Node3D).transform * result
		parent = parent.get_parent()
	return result


## Os vértices de uma peça, no espaço do arquivo (com o robô parado).
func _vertices(file: String, part: String) -> PackedVector3Array:
	var scene: Node3D = _scenes[file]
	var node: MeshInstance3D = scene.find_child(part, true, false) as MeshInstance3D
	return _to_root(node, scene) * (node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)


func _box(file: String, part: String) -> AABB:
	var vertices: PackedVector3Array = _vertices(file, part)
	var box := AABB(vertices[0], Vector3.ZERO)
	for v: Vector3 in vertices:
		box = box.expand(v)
	return box


func _distance(vertices: PackedVector3Array, point: Vector3) -> float:
	var best: float = INF
	for v: Vector3 in vertices:
		best = minf(best, v.distance_to(point))
	return best


## O primeiro ponto da peça no caminho de "from" a "to", ou null. A conta é em
## centímetros: em metros, a Godot ignora os triângulos de poucos milímetros.
func _hit(file: String, part: String, from: Vector3, to: Vector3) -> Variant:
	var scene: Node3D = _scenes[file]
	var node: MeshInstance3D = scene.find_child(part, true, false) as MeshInstance3D
	var to_file: Transform3D = _to_root(node, scene)
	var faces: PackedVector3Array = to_file.scaled(Vector3.ONE * 100.0) * node.mesh.get_faces()
	var start: Vector3 = from * 100.0
	var best: Variant = null
	for i: int in range(0, faces.size(), 3):
		var point: Variant = Geometry3D.segment_intersects_triangle(start, to * 100.0, faces[i], faces[i + 1], faces[i + 2])
		if point != null and (best == null or start.distance_to(point) < start.distance_to(best)):
			best = point
	return best / 100.0 if best != null else null


## A cor que mais aparece: a média dos vértices de cor forte.
func _main_color(file: String, part: String) -> Color:
	var node: MeshInstance3D = (_scenes[file] as Node3D).find_child(part, true, false) as MeshInstance3D
	var colors: PackedColorArray = node.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var sum := Vector3.ZERO
	for c: Color in colors:
		if c.s > 0.7:
			sum += Vector3(c.r, c.g, c.b)
	sum /= maxf(1.0, sum.length())
	return Color(sum.x, sum.y, sum.z)


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
