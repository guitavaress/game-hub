extends SceneTree
## Teste da 26.3: as peças da vila (VillageKit) e a casa (VillageHouse). Sem a
## cidade: cada casa é montada sozinha, e o teste mede o que ela desenha.
##
## Sem janela, a Godot não devolve a posição das cópias de um MultiMesh. Por isso
## a casa recebe um lote do teste, e o que ela pôs nele é lido antes do build.
## A VillageHouse é carregada na hora e fica sem tipo: ela usa os autoloads, que
## ainda não existem quando este script é compilado.

const FOLDER: String = "res://assets/quaternius/medieval_village/"
const MAX_FOLDER_MB: float = 12.0
const FLOORS: Array[int] = [1, 2, 3]
## Folga das medidas (m).
const SLACK: float = 0.005
## Um adulto alto passa embaixo da tabuleta e do lampião.
const HEAD_HEIGHT: float = 1.95
const APP_ID: int = 9900001

var failures: int = 0
var _house_script: GDScript


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	root.get_node("GameArt").allow_downloads = false
	_house_script = load("res://worlds/city/village/village_house.gd")
	print("-- as peças")
	_check_folder()
	_check_kit()
	_check_batch()
	print("\n-- as 24 combinações")
	for i: int in VillagePlan.HOUSE_SIZES.size():
		for floors: int in FLOORS:
			await _check_house(VillagePlan.HOUSE_SIZES[i], floors, 100 + i * 3 + floors)
	print("\n-- a semente")
	_check_seed()
	print("\n-- acesa e apagada")
	await _check_look()
	await _check_scenery()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


func _check_folder() -> void:
	var bytes: int = 0
	for file: String in DirAccess.get_files_at(FOLDER):
		bytes += FileAccess.get_file_as_bytes(FOLDER + file).size()
	var megabytes := bytes / 1048576.0
	_check("a pasta tem %.1f MB (até %.0f)" % [megabytes, MAX_FOLDER_MB], megabytes > 0.5 and megabytes <= MAX_FOLDER_MB)
	_check("a licença CC0 está na pasta", FileAccess.get_file_as_string(FOLDER + "LICENSE").contains("CC0"))


func _check_kit() -> void:
	var names := VillageKit.piece_names()
	var foreign: Array[String] = []
	for piece: StringName in names:
		var mesh := VillageKit.mesh(piece)
		for i: int in mesh.get_surface_count():
			var material := mesh.surface_get_material(i)
			var is_ours: bool = material is ShaderMaterial or material in [VillageKit.iron_material(), VillageKit.material(VillageKit.VINE_MATERIAL)]
			if not is_ours and not String(piece).ends_with("_glass"):
				foreign.append(piece)
	_check("as %d peças usam os materiais do hub (fora: %s)" % [names.size(), foreign], names.size() > 30 and foreign.is_empty())
	var missing: Array[String] = []
	for wall_size: Vector2 in VillagePlan.HOUSE_SIZES:
		var roof := "Roof_RoundTiles_%dx%d" % [int(wall_size.x), int(wall_size.y)]
		if not names.has(StringName(roof)):
			missing.append(roof)
	_check("há um telhado para cada tamanho de casa da planta (faltam: %s)" % [missing], missing.is_empty())


## O lote junta as cópias iguais e separa por área.
func _check_batch() -> void:
	var batch := VillageKit.Batch.new()
	var parent := Node3D.new()
	root.add_child(parent)
	for x: float in [1.0, 5.0, 29.0, 31.0, -1.0]:
		batch.add(&"Prop_Crate", Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 2.0)))
	batch.add(&"Prop_Wagon", Transform3D(Basis.IDENTITY, Vector3(3.0, 0.0, 2.0)))
	var counts: Array[int] = []
	for node: MultiMeshInstance3D in batch.build(parent):
		counts.append(node.multimesh.instance_count)
	counts.sort()
	_check("5 caixotes em 3 áreas e 1 carroça viram 4 nós (%s)" % [counts], counts == ([1, 1, 1, 3] as Array[int]))
	_check("o lote esvazia depois do build", batch.build(parent).is_empty())
	for x: float in [-3.0, 0.0, 3.0]:
		batch.add(&"Prop_Crate", Transform3D(Basis.IDENTITY, Vector3(x, 0.0, x)))
	var whole := batch.build(parent, 0.0)
	_check("sem áreas, tudo fica num nó só, na origem", whole.size() == 1
			and whole[0].multimesh.instance_count == 3 and whole[0].position == Vector3.ZERO)
	parent.free()


func _check_house(wall_size: Vector2, floors: int, seed_value: int) -> void:
	var label := "%dx%d, %d andar(es)" % [int(wall_size.x), int(wall_size.y), floors]
	var batch := VillageKit.Batch.new()
	var house: Node3D = _house_script.create(wall_size, floors, seed_value, _game())
	house.batch = batch
	root.add_child(house)
	var pieces := _pieces(batch)
	var problems: Array[String] = []

	# Um módulo de parede em cada lugar, e um só.
	var modules: int = 0
	var spots: Dictionary[Vector3i, bool] = {}
	for piece: Dictionary in pieces:
		if String(piece["name"]).begins_with("Wall_"):
			modules += 1
			spots[Vector3i(((piece["place"] as Transform3D).origin * 10.0).round())] = true
	var expected := int(wall_size.x + wall_size.y) * floors
	if modules != expected or spots.size() != expected:
		problems.append("%d módulos de parede em %d lugares (o certo é %d)" % [modules, spots.size(), expected])

	# Nada do que se vê passa do lugar da casa (as paredes mais o beiral).
	var lot: AABB = AABB(Vector3(-house.size.x / 2.0, -0.05, -house.size.z / 2.0), house.size + Vector3.UP * 0.05).grow(SLACK)
	if not Vector2(house.size.x, house.size.z).is_equal_approx(wall_size + Vector2.ONE * VillagePlan.EAVES * 2.0):
		problems.append("o tamanho não é o do lugar da planta")
	for piece: Dictionary in pieces + _own_meshes(house):
		var bounds: AABB = piece["place"] * (piece["mesh"] as Mesh).get_aabb()
		if not lot.encloses(bounds):
			problems.append("%s passa do lugar: %s" % [piece["name"], bounds])

	problems.append_array(_door_problems(house, pieces))
	await physics_frame
	await physics_frame
	problems.append_array(_wall_problems(house, floors))
	_check("%s %s" % [label, "" if problems.is_empty() else problems], problems.is_empty())
	house.free()


## A porta: medida de gente, a argola à altura da mão, e o portal na frente dela.
func _door_problems(house: Node3D, pieces: Array[Dictionary]) -> Array[String]:
	var problems: Array[String] = []
	var doors := pieces.filter(func(piece: Dictionary) -> bool: return String(piece["name"]).match("Door_*_Round"))
	if doors.size() != 1:
		return ["%d portas na frente" % doors.size()]
	var door: Dictionary = doors[0]
	var bounds: AABB = door["place"] * (door["mesh"] as Mesh).get_aabb()
	if bounds.size.x < 0.8 or bounds.size.x > 1.3 or bounds.end.y < 2.0 or bounds.end.y > 2.5 or bounds.position.y > 0.1:
		problems.append("a porta mede %s" % bounds)
	var handle := _handle_height(door["mesh"])
	if handle < 0.85 or handle > 1.15:
		problems.append("a argola fica a %.2f m do chão" % handle)
	if absf(bounds.get_center().x - house.portal.position.x) > 0.1:
		problems.append("o portal não está na frente da porta")
	# Um pouco à frente da parede já se está dentro da área que abre o jogo.
	var entry_back: float = house.portal.position.z - house.portal.entry_size.z
	var wall: float = house.walls.y / 2.0
	if entry_back > wall + 0.3 or house.portal.position.z < wall + 0.5 or house.portal.position.z > house.size.z / 2.0:
		problems.append("não dá para parar na porta")
	if house.portal.position.z + (house.portal.get_node("ReturnPoint") as Node3D).position.z < house.size.z / 2.0:
		problems.append("a volta do jogo cai dentro do lugar da casa")
	# O que pende na frente fica acima da cabeça.
	for piece: Dictionary in pieces + _own_meshes(house):
		var hanging: AABB = piece["place"] * (piece["mesh"] as Mesh).get_aabb()
		var is_sign: bool = piece["mesh"] in [_house_script._sign_mesh(), VillageKit.lantern(), _house_script._plaque_mesh()]
		if is_sign and hanging.position.y < HEAD_HEIGHT:
			problems.append("algo pende a %.2f m do chão" % hanging.position.y)
	return problems


## A altura do meio da argola: o ferro que mais sai da folha da porta, sem contar
## a chapa do pé (abaixo de meio metro).
func _handle_height(door: Mesh) -> float:
	for i: int in door.get_surface_count():
		if door.surface_get_material(i) != VillageKit.iron_material():
			continue
		var points: PackedVector3Array = door.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		var low: float = INF
		var high: float = -INF
		for point: Vector3 in points:
			if point.z > 0.06 and point.y > 0.5:
				low = minf(low, point.y)
				high = maxf(high, point.y)
		return (low + high) / 2.0
	return 0.0


## Raios de fora para dentro, em volta da casa e em várias alturas: todos batem na
## face da parede. E, na frente da porta, nada segura o jogador antes dela.
## (Só o mundo, camada 1: a tabuleta tem um bloco que só a câmera vê.)
func _wall_problems(house: Node3D, floors: int) -> Array[String]:
	var space: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	var missed: int = 0
	var rays: int = 0
	for side: int in 4:
		var turn := Basis(Vector3.UP, side * PI / 2.0)
		var length: float = house.walls.x if side % 2 == 0 else house.walls.y
		var out: float = (house.walls.y if side % 2 == 0 else house.walls.x) / 2.0
		for step: int in int(length / 0.25) + 1:
			var x := step * 0.25 - length / 2.0
			for y: float in [0.05, 1.0, 1.8, floors * 3.0 - 0.1]:
				var query := PhysicsRayQueryParameters3D.create(turn * Vector3(x, y, out + 3.0), turn * Vector3(x, y, 0.0), 1)
				var hit := space.intersect_ray(query)
				rays += 1
				var gap: float = INF if hit.is_empty() else (turn.inverse() * (hit["position"] as Vector3)).z - out
				if gap < 0.0 or gap > 0.2:
					missed += 1
	return [] if missed == 0 and rays > 100 else ["%d de %d raios não bateram na parede" % [missed, rays]]


## A mesma entrada dá a mesma casa; outra semente dá outra. E a casa que entra no
## lote da vila é a mesma, só que no lugar dela.
func _check_seed() -> void:
	var described: Array[String] = []
	for seed_value: int in [7, 7, 8]:
		described.append(_describe(seed_value, Transform3D.IDENTITY))
	_check("a mesma semente dá a mesma casa", described[0] == described[1])
	_check("outra semente dá outra casa", described[0] != described[2])
	var place := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(40.0, 0.0, -90.0))
	_check("as peças vão para o lugar da casa", _describe(7, place) == described[0])


func _describe(seed_value: int, place: Transform3D) -> String:
	var batch := VillageKit.Batch.new()
	var house: Node3D = _house_script.create(Vector2(8, 10), 2, seed_value)
	house.batch = batch
	house.transform = place
	root.add_child(house)
	var lines: PackedStringArray = []
	for piece: Dictionary in _pieces(batch):
		var local: Transform3D = place.affine_inverse() * (piece["place"] as Transform3D)
		lines.append("%s %s %s" % [piece["name"], local.origin.snappedf(0.01) + Vector3.ZERO, (local.basis.x + Vector3.ZERO).snappedf(0.01) + Vector3.ZERO])
	house.free()
	return "\n".join(lines)


func _check_look() -> void:
	var house: Node3D = _house_script.create(Vector2(6, 8), 2, 3, _game())
	root.add_child(house)
	call_group("city_night", "set_night", 1.0)
	call_group("city_windows", "set_windows", 1.0)
	_check("acesa, à noite: janela com força 2,4, dois lampiões, fumaça, capa sem geada e porta limpa",
			_look(house) == [2.4, true, 2, true, 0.0, false])
	_check("acesa, a janela é uma sala; apagada, a brasa fica no pé dela", _room(house, true) == 1.0 and _room(house, false) == 0.0)
	_check("os lampiões não têm sombra", house._lights.all(func(light: OmniLight3D) -> bool: return not light.shadow_enabled))
	var nodes := _all_nodes(house)
	house.set_lit(false)
	_check("apagada: janela em brasa (0,42), lampião frio, sem fumaça, geada e neve na porta",
			_look(house) == [0.42, false, 0, false, 1.0, true])
	for i: int in 10:
		house.set_lit(i % 2 == 0)
	_check("dez trocas não criam nem refazem nenhum nó", _all_nodes(house) == nodes and not house.is_lit())
	house.set_lit(true)
	_check("e a casa volta a acender inteira", _look(house) == [2.4, true, 2, true, 0.0, false])

	call_group("city_night", "set_night", 0.0)
	call_group("city_windows", "set_windows", 0.0)
	_check("de dia, os lampiões não gastam luz", _look(house)[2] == 0)
	# 26.14: de dia também se vê quem mora ali; e o fogo só se ouve na casa acesa, de perto.
	var hearth: AmbientEmitter = house.get_node("Hearth")
	_check("de dia, a janela acesa tem luz lá dentro (%.2f), e a lareira se ouve só de perto" % _look(house)[0],
			_look(house)[0] >= 0.5 and hearth.playing and hearth.bus == &"Ambiente" and hearth.max_distance <= 12.0)
	house.set_lit(false)
	_check("apagada, de dia, a janela é só vidro, e a lareira se cala", _look(house)[0] == 0.0 and not hearth.playing)
	house.set_lit(true)

	# A capa pode chegar depois; até lá, a tabuleta mostra o nome.
	var names: Array[Node] = house.find_children("*", "Label3D", true, false)
	_check("sem capa e sem logo, o nome está nos dois lados da tabuleta e na placa",
			names.size() == 3 and names.all(func(label: Label3D) -> bool: return label.visible and label.text == house.game.name))
	var art := ImageTexture.create_from_image(Image.create(4, 6, false, Image.FORMAT_RGB8))
	root.get_node("GameArt").art_ready.emit(APP_ID + 1, art)
	_check("a capa de outro jogo não muda nada", not house._cover.visible)
	root.get_node("GameArt").art_ready.emit(APP_ID, art)
	_check("a capa chega: ela aparece, e fica só o nome da placa", house._cover.visible
			and names.filter(func(label: Label3D) -> bool: return label.visible).size() == 1)
	house.free()

	# Quem é apagada antes de entrar na cena já nasce apagada.
	var dark: Node3D = _house_script.create(Vector2(4, 6), 1, 4, _game())
	dark.set_lit(false)
	root.add_child(dark)
	dark.set_night(1.0)
	_check("a casa pode nascer apagada", _look(dark) == [0.42, false, 0, false, 1.0, true])
	dark.free()
	await process_frame


## Quanto da janela a luz enche, com a casa acesa ou apagada (volta como estava).
func _room(house: Node3D, on: bool) -> float:
	var before: bool = house.is_lit()
	house.set_lit(on)
	var result: float = house._glass_material.get_shader_parameter("room")
	house.set_lit(before)
	return result


## [a força da janela, o lampião emite, luzes ligadas, fumaça, geada, neve na porta]
func _look(house: Node3D) -> Array:
	return [snappedf(house._glass_material.get_shader_parameter("glow"), 0.001), house._lamp_material.emission_enabled,
			house._lights.filter(func(light: OmniLight3D) -> bool: return light.visible and light.light_energy > 0.0).size(),
			house._smoke.visible and house._smoke.emitting, house._cover_material.get_shader_parameter("frost"),
			house._door_snow.any(func(snow: Node3D) -> bool: return snow.visible)]


## Sem jogo: nem porta de jogo nem tabuleta, e as duas aparências funcionam.
func _check_scenery() -> void:
	var house: Node3D = _house_script.create(Vector2(6, 6), 2, 5)
	root.add_child(house)
	house.set_night(1.0)
	# A lareira é só da casa de jogo; a que nasce acesa e apaga no mesmo quadro também se cala.
	var hut: Node3D = _house_script.create(Vector2(6, 8), 2, 3, _game())
	root.add_child(hut)
	hut.set_lit(false)
	await process_frame
	await physics_frame
	_check("a casa de cenário e a apagada logo que nasce não tocam a lareira",
			house.is_lit() and not house.get_node("Hearth").playing and not hut.get_node("Hearth").playing)
	hut.free()
	house.set_lit(false)
	_check("a casa de cenário não tem portal, tabuleta nem lampião, e também apaga", house.portal == null
			and house._cover == null and house._lights.is_empty() and not house._smoke.visible)
	# 26.14: de noite, a luz mais forte da vila é a de um jogo pronto, e não a do cenário.
	house.set_lit(true)
	var glow: float = house._glass_material.get_shader_parameter("glow")
	_check("e a luz dela é mais fraca que a de um jogo (%.2f)" % glow, glow > house.WINDOW_EMBER and glow < house.WINDOW_LIT * 0.6)
	house.free()


func _all_nodes(house: Node) -> Array[int]:
	var ids: Array[int] = []
	for node: Node in house.find_children("*", "", true, false):
		ids.append(node.get_instance_id())
	return ids


## O que está num lote que ainda não foi desenhado: nome, malha e lugar de cada peça.
func _pieces(batch: VillageKit.Batch) -> Array[Dictionary]:
	var names: Dictionary[Mesh, StringName] = {}
	for piece: StringName in VillageKit.piece_names():
		names[VillageKit.mesh(piece)] = piece
	var result: Array[Dictionary] = []
	for mesh: Mesh in batch._copies:
		for copy: Array in batch._copies[mesh]:
			result.append({"name": names.get(mesh, &"feita em código"), "mesh": mesh, "place": copy[0]})
	return result


## O que é nó da casa, o do morador: a tabuleta, a placa, os lampiões, a neve da porta.
func _own_meshes(house: Node3D) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for node: Node in house.get_children():
		if node is MeshInstance3D:
			result.append({"name": node.name, "mesh": (node as MeshInstance3D).mesh, "place": (node as Node3D).transform})
	return result


func _game() -> SteamGame:
	var game := SteamGame.new()
	game.app_id = APP_ID
	game.name = "Jogo Inventado"
	return game


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
