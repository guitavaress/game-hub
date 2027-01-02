class_name CenterDressing
extends Node3D
## O ACABAMENTO DO CENTRO (Fase 28.13): toldos, mesas e cadeiras de café, floreiras nas sacadas e
## janelas, hera nas paredes, mato e folhas entre as pedras e mais luz perto da fonte à noite.
##
## Tudo sai em lotes (CenterKit.Batch / MultiMesh), dividido em duas camadas para trocar de
## qualidade na hora pelo menu, sem refazer nada:
##   Core   fica em toda qualidade (na Leve, sem sombra nos enfeites);
##   Extra  aparece na Média e na Alta, e some na Leve junto com as luzes extras perto da fonte.
##
## Monta em micro-passos dentro do Center.build_next(), e consulta o CenterPlan, o CenterStops e o
## CenterChores para nunca invadir caminho, parada, pouso ou céu livre dos pombos, ponto do
## cachorro, tarefa de robozinho nem a frente de porta, arco, torre ou metrô.

const NODE_NAME: String = "Dressing"
## As listras dos toldos: terracota, ocre, verde musgo, vinho e azul ardósia.
const AWNING_COLORS: Array[Color] = [
	Color(0.74, 0.24, 0.18, 1.0),
	Color(0.78, 0.56, 0.20, 1.0),
	Color(0.24, 0.44, 0.28, 1.0),
	Color(0.56, 0.20, 0.24, 1.0),
	Color(0.24, 0.38, 0.50, 1.0),
]
## As cores das flores nas floreiras e nos vasinhos das mesas (saturadas para não lavar no sol).
const FLOWER_COLORS: Array[Color] = [
	Color(0.84, 0.08, 0.12, 1.0),
	Color(0.92, 0.56, 0.04, 1.0),
	Color(0.82, 0.10, 0.40, 1.0),
	Color(0.92, 0.34, 0.06, 1.0),
	Color(0.44, 0.16, 0.74, 1.0),
	Color(0.88, 0.18, 0.22, 1.0),
]
const VINE_WALL_PIECES: Array[StringName] = [&"Prop_Vine1", &"Prop_Vine2"]
## A folga das mesas e cadeiras em relação a caminhos, paradas, bichos, robôs e portas (m).
const CAFE_PATH_GAP: float = 0.95
const CAFE_STOP_GAP: float = 1.50
const CAFE_PIGEON_GAP: float = 1.60
const CAFE_DOG_GAP: float = 1.35
const CAFE_CHORE_GAP: float = 1.35
const CAFE_FACADE_DOOR_GAP: float = 1.25
const CAFE_OPEN_ENTRY_GAP: float = 2.05
const CAFE_TABLE_APART: float = 1.80
## O raio livre em torno da fonte reservado ao voo dos pombos (5 a 7,5 m, altura 4,6 a 7,4 m).
const PIGEON_SKY_MIN_R: float = 4.5
const PIGEON_SKY_MAX_R: float = 8.2
const PIGEON_SKY_MIN_Y: float = 4.2
const PIGEON_SKY_MAX_Y: float = 7.8
## A folga entre uma floreira de sacada e um beiral noturno dos pombos (m).
const LEDGE_GAP: float = 0.90
## As quatro luzes quentes em volta da fonte à noite (sem sombra, desligadas na Leve).
const FOUNTAIN_LIGHT_HEADINGS: Array[float] = [36.0, 126.0, 216.0, 306.0]
const FOUNTAIN_LIGHT_RADIUS: float = 4.6
const FOUNTAIN_LIGHT_HEIGHT: float = 2.2
const FOUNTAIN_LIGHT_COLOR: Color = Color(1.0, 0.74, 0.42)
const FOUNTAIN_LIGHT_ENERGY: float = 1.55
const FOUNTAIN_LIGHT_RANGE: float = 10.5
## Até onde o mato e as folhas no piso aparecem (m).
const GROUND_DETAIL_RANGE: float = 52.0
const SEED: int = 2813

var lights: Array[OmniLight3D] = []
## Cada peça montada: [Transform3D no espaço do Center, AABB local, StringName tipo, bool is_core].
## Os dois primeiros campos seguem o mesmo formato do CenterPart.placed.
var placed: Array[Array] = []

static var _grass_mesh: Mesh
static var _leaf_mesh: Mesh

var _plan: CenterPlan
var _level: String = "alta"
var _evening: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _core_root: Node3D
var _extra_root: Node3D
var _core_batch: CenterKit.Batch = CenterKit.Batch.new()
var _extra_batch: CenterKit.Batch = CenterKit.Batch.new()
## Floreiras de sacada e heras rentes à parede não projetam sombra útil nos lampiões (Fase 28.14).
var _core_wall_detail: CenterKit.Batch = CenterKit.Batch.new()
var _extra_wall_detail: CenterKit.Batch = CenterKit.Batch.new()
var _core_ground: CenterKit.Batch = CenterKit.Batch.new()
var _extra_ground: CenterKit.Batch = CenterKit.Batch.new()
var _shadow_nodes: Array[MultiMeshInstance3D] = []
var _steps: Array[Callable] = []

var _stop_points: PackedVector3Array = PackedVector3Array()
var _pigeon_points: PackedVector3Array = PackedVector3Array()
var _pigeon_ledges: Array[Transform3D] = []
var _dog_points: PackedVector3Array = PackedVector3Array()
var _chore_points: PackedVector3Array = PackedVector3Array()
var _facade_doors: PackedVector3Array = PackedVector3Array()
var _open_entries: PackedVector3Array = PackedVector3Array()
var _awning_spots: Array[Dictionary] = []
var _cafe_centers: PackedVector3Array = PackedVector3Array()


func setup(plan: CenterPlan, life: CenterChores, level: String) -> void:
	name = NODE_NAME
	_plan = plan
	_level = level
	_rng.seed = SEED
	_core_root = Node3D.new()
	_core_root.name = "Core"
	add_child(_core_root)
	_extra_root = Node3D.new()
	_extra_root.name = "Extra"
	add_child(_extra_root)
	_collect_avoidance(life)
	_steps = [
		_place_awnings,
		_place_cafes,
		_place_flower_boxes,
		_place_vines,
		_place_ground_foliage,
		_place_fountain_lights,
		_build_core_shadow,
		_build_extra_shadow,
		_build_core_next,
		_build_extra_next,
		_build_wall_detail_next,
		_build_ground_next,
	] as Array[Callable]
	_apply_level()


## Constrói o próximo micro-passo do acabamento. Falso quando acabou.
func build_next() -> bool:
	if _steps.is_empty():
		return false
	if not _steps[0].call():
		_steps.pop_front()
	if _steps.is_empty():
		_apply_level()
		_apply_evening()
	return not _steps.is_empty()


func set_evening(evening: float) -> void:
	_evening = clampf(evening, 0.0, 1.0)
	_apply_evening()


func set_level(level: String) -> void:
	_level = level
	_apply_level()


func get_core_root() -> Node3D:
	return _core_root


func get_extra_root() -> Node3D:
	return _extra_root


## Quantas cópias de enfeites em lote estão visíveis na qualidade atual.
func get_visible_instance_count() -> int:
	var total := 0
	for root_node: Node3D in [_core_root, _extra_root]:
		if root_node == null or not root_node.visible:
			continue
		for child: Node in root_node.get_children():
			var mmi := child as MultiMeshInstance3D
			if mmi != null and mmi.visible and mmi.multimesh != null \
					and mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				total += mmi.multimesh.instance_count
	return total


## Quantos lotes ou luzes visíveis do acabamento fazem sombra na qualidade atual.
func get_shadow_casting_count() -> int:
	var total := 0
	for node: MultiMeshInstance3D in _shadow_nodes:
		if is_instance_valid(node) and node.is_visible_in_tree() \
				and node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			total += 1
	for light: OmniLight3D in lights:
		if is_instance_valid(light) and light.visible and light.shadow_enabled:
			total += 1
	return total


# --- O que precisa ficar sempre livre ----------------------------------------------

func _collect_avoidance(life: CenterChores) -> void:
	if life != null:
		if life.place != null:
			for stop: FriendPlace.Stop in life.place.stops:
				for spot: Transform3D in stop.spots:
					_stop_points.append(spot.origin)
				for entry: Vector3 in stop.entries:
					_stop_points.append(entry)
		_pigeon_points = life.pigeon_points.duplicate()
		_pigeon_ledges = life.pigeon_ledges.duplicate()
		for sniff: Transform3D in life.dog_sniffs:
			_dog_points.append(sniff.origin)
		for rest: Transform3D in life.dog_rests:
			_dog_points.append(rest.origin)
		for chore: Caretakers.Chore in life.chores:
			_chore_points.append(chore.spot.origin)
			if chore.target.is_finite():
				_chore_points.append(chore.target)
			if chore.kind == Caretakers.Kind.LEAVES:
				_chore_points.append(chore.spot * Vector3(0.0, 0.0, Caretakers.PILE_FROM))
	# Frente de cada porta de fachada, da torre, do metrô e dos cinco arcos.
	for facade: CenterPlan.Facade in _plan.facades:
		var door_x := _bay_x(facade, CenterHouse.door_bay(facade))
		if facade.has_arcade:
			_facade_doors.append(facade.place * Vector3(door_x, 0.0, -CenterKit.ARCADE_GALLERY + 0.65))
		_facade_doors.append(facade.place * Vector3(door_x, 0.0, 0.85))
	_open_entries.append(_plan.tower.place * Vector3(0.0, 0.0, CenterPlan.TOWER_SIZE / 2.0 + 1.0))
	_open_entries.append(_plan.metro.place.origin)
	_open_entries.append(_plan.metro.place * Vector3(0.0, 0.0, 0.9))
	for exit: CenterPlan.Exit in _plan.exits:
		_open_entries.append(exit.arch.place.origin)
		_open_entries.append(exit.arch.place * Vector3(0.0, 0.0, 1.4))


# --- 1. Toldos ---------------------------------------------------------------------

func _place_awnings() -> void:
	var count := 0
	for i: int in _plan.facades.size():
		var facade := _plan.facades[i]
		# Arcadas já têm a laje da sacada e mísulas a 2,5–3,16 m; toldos ficam nas fachadas planas.
		if facade.has_arcade:
			continue
		var bays := roundi(facade.size.x / CenterHouse.MODULE)
		var door_idx := CenterHouse.door_bay(facade)
		var color: Color = AWNING_COLORS[(i + facade.look_seed) % AWNING_COLORS.size()]
		var placed_here := 0
		for bay: int in bays:
			if bay == door_idx:
				continue
			# Em fachadas de 3 módulos, alterna ou põe no máximo 2 para deixar respiro visual.
			if placed_here >= 2:
				break
			var x := _bay_x(facade, bay)
			var place := facade.place * Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.06))
			var tip := place * Vector3(0.0, 2.6, 1.15)
			if not _is_awning_clear(tip):
				continue
			var is_core := count % 2 == 0
			_add_prop(&"awning", place, color, &"awning", is_core)
			_awning_spots.append({"facade": facade, "x": x, "is_core": is_core})
			count += 1
			placed_here += 1


func _is_awning_clear(tip: Vector3) -> bool:
	if _plan.is_on_path(tip, 0.25):
		return false
	if _in_pigeon_sky(tip):
		return false
	if _plan.tower.distance_to(tip) < 1.2 or _plan.metro.distance_to(tip) < 1.6:
		return false
	for lamp: CenterPlan.Piece in _plan.lamps:
		if _flat(tip, lamp.place.origin) < 1.15:
			return false
	for tree: CenterPlan.Piece in _plan.trees:
		if _flat(tip, tree.place.origin) < tree.crown + 0.35:
			return false
	for exit: CenterPlan.Exit in _plan.exits:
		if _flat(tip, exit.arch.place.origin) < 3.4:
			return false
	return true


# --- 2. Mesas e cadeiras de café ---------------------------------------------------

func _place_cafes() -> void:
	var table_index := 0
	# Primeiro: debaixo dos toldos das fachadas planas (encostadas junto à janela).
	for entry: Dictionary in _awning_spots:
		var facade: CenterPlan.Facade = entry["facade"]
		var x: float = entry["x"]
		var place := facade.place * Transform3D(Basis.IDENTITY, Vector3(x, CityDecor.PLAZA_TOP, 0.88))
		if _try_place_cafe_set(place, 1.0, table_index % 2 == 0, table_index):
			table_index += 1
	# Segundo: dentro das galerias das arcadas, longe da porta e do metrô.
	for facade: CenterPlan.Facade in _plan.facades:
		if not facade.has_arcade:
			continue
		if facade.place.origin.length() > CenterPlan.PLAZA_RADIUS + 0.5:
			continue  # fachada recuada atrás da boca do metrô
		var bays := roundi(facade.size.x / CenterHouse.MODULE)
		var door_idx := CenterHouse.door_bay(facade)
		var placed_here := 0
		for bay: int in bays:
			if bay == door_idx or absf(float(bay - door_idx)) < 1.5 and bays >= 4:
				continue
			if placed_here >= 2:
				break
			var x := _bay_x(facade, bay)
			var place := facade.place * Transform3D(Basis.IDENTITY, Vector3(x, CityDecor.PLAZA_TOP, -0.95))
			if _try_place_cafe_set(place, 0.35, table_index % 2 == 0, table_index):
				table_index += 1
				placed_here += 1


func _try_place_cafe_set(center: Transform3D, sky_alpha: float, is_core: bool, idx: int) -> bool:
	var chair_left := center * Transform3D(Basis(Vector3.UP, PI / 2.0 + _rng.randf_range(-0.18, 0.18)),
			Vector3(-0.56, 0.0, _rng.randf_range(-0.05, 0.06)))
	var chair_right := center * Transform3D(Basis(Vector3.UP, -PI / 2.0 + _rng.randf_range(-0.18, 0.18)),
			Vector3(0.56, 0.0, _rng.randf_range(-0.05, 0.06)))
	for test_spot: Vector3 in [center.origin, chair_left.origin, chair_right.origin]:
		if not _is_cafe_spot_clear(test_spot):
			return false
	var vase := FLOWER_COLORS[idx % FLOWER_COLORS.size()]
	var table_tone := Color(vase.r, vase.g, vase.b, sky_alpha)
	var chair_tone := Color(1.0, 1.0, 1.0, sky_alpha)
	var table_turn := center * Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)), Vector3.ZERO)
	_add_prop(&"cafe_table", table_turn, table_tone, &"cafe_table", is_core)
	_add_prop(&"cafe_chair", chair_left, chair_tone, &"cafe_chair", is_core)
	_add_prop(&"cafe_chair", chair_right, chair_tone, &"cafe_chair", is_core)
	_cafe_centers.append(center.origin)
	return true


func _is_cafe_spot_clear(spot: Vector3) -> bool:
	var r := Vector2(spot.x, spot.z).length()
	# Nunca na volta dos amigos (com folga extra além de CenterStops.WALK_HALF).
	if absf(r - CenterStops.WALK_RADIUS) < CenterStops.WALK_HALF + CAFE_PATH_GAP:
		return false
	if _plan.is_on_path(spot, CAFE_PATH_GAP):
		return false
	if _nearest(spot, _stop_points) < CAFE_STOP_GAP:
		return false
	if _nearest(spot, _pigeon_points) < CAFE_PIGEON_GAP:
		return false
	if _nearest(spot, _dog_points) < CAFE_DOG_GAP:
		return false
	if _nearest(spot, _chore_points) < CAFE_CHORE_GAP:
		return false
	if _nearest(spot, _facade_doors) < CAFE_FACADE_DOOR_GAP:
		return false
	if _nearest(spot, _open_entries) < CAFE_OPEN_ENTRY_GAP:
		return false
	if _nearest(spot, _cafe_centers) < CAFE_TABLE_APART:
		return false
	if _plan.fountain.distance_to(spot) < 1.5 or _plan.tower.distance_to(spot) < 1.6 or _plan.metro.distance_to(spot) < 2.0:
		return false
	for bench: CenterPlan.Piece in _plan.benches:
		if bench.distance_to(spot) < 1.35:
			return false
	for lamp: CenterPlan.Piece in _plan.lamps:
		if lamp.distance_to(spot) < 1.1:
			return false
	for tree: CenterPlan.Piece in _plan.trees:
		if tree.distance_to(spot) < 1.3:
			return false
	for exit: CenterPlan.Exit in _plan.exits:
		if exit.arch.distance_to(spot) < 1.4:
			return false
	return true


# --- 3. Floreiras nas sacadas e janelas --------------------------------------------

func _place_flower_boxes() -> void:
	var count := 0
	for i: int in _plan.facades.size():
		var facade := _plan.facades[i]
		var bays := roundi(facade.size.x / CenterHouse.MODULE)
		if facade.has_balcony:
			for bay: int in bays:
				var x := _bay_x(facade, bay)
				var place := facade.place * Transform3D(Basis.IDENTITY,
						Vector3(x, CenterKit.ARCADE_BALCONY.x + 0.78, CenterHouse.RAIL_OUT + 0.12))
				if _near_pigeon_ledge(place.origin) or _in_pigeon_sky(place.origin):
					continue
				var flower := FLOWER_COLORS[(count + i) % FLOWER_COLORS.size()]
				_add_prop(&"flower_box", place, flower, &"flower_box", count % 2 == 0)
				count += 1
		elif facade.floors >= 2:
			# Pequenas floreiras logo abaixo do peitoril das janelas do 2º andar em fachadas sem sacada.
			for bay: int in bays:
				if (bay + i) % 2 != 0:
					continue
				var x := _bay_x(facade, bay)
				var place := facade.place * Transform3D(Basis.from_scale(Vector3(0.76, 0.82, 0.82)),
						Vector3(x, CenterHouse.FLOOR + 0.68, 0.28))
				if _near_pigeon_ledge(place.origin) or _in_pigeon_sky(place.origin):
					continue
				var flower := FLOWER_COLORS[(count + i + 2) % FLOWER_COLORS.size()]
				_add_prop(&"flower_box", place, flower, &"flower_box", count % 2 == 0)
				count += 1


func _near_pigeon_ledge(spot: Vector3) -> bool:
	for ledge: Transform3D in _pigeon_ledges:
		if spot.distance_to(ledge.origin) < LEDGE_GAP:
			return true
	return false


# --- 4. Hera nas paredes e arcos ---------------------------------------------------

func _place_vines() -> void:
	var count := 0
	for i: int in _plan.facades.size():
		var facade := _plan.facades[i]
		if (i + facade.look_seed) % 4 == 2:
			continue  # deixa cerca de 1/4 das fachadas limpas, para variedade
		var side := -1.0 if i % 2 == 0 else 1.0
		# Fica na quina da fachada, ao lado da janela (sem cobrir o vidro).
		var edge_x := side * (facade.size.x / 2.0 - 0.22)
		# Para fora da face da pedra/tijolo (~0,14 m), para a folhagem não sumir dentro da parede.
		var wall_z := 0.17
		var vine_piece: StringName = VINE_WALL_PIECES[count % VINE_WALL_PIECES.size()]
		# Prop_Vine1/2 caem de +0,48 m até -2,12 m a partir da origem: acima do térreo ou no canto.
		var upper_y := CenterHouse.FLOOR + 2.45 if facade.floors >= 2 else 2.45
		var place := facade.place * Transform3D(Basis.IDENTITY, Vector3(edge_x, upper_y, wall_z))
		if not _in_pigeon_sky(place.origin) and not _near_pigeon_ledge(place.origin):
			_add_prop(vine_piece, place, Color.WHITE, &"vine", count % 2 == 0)
			count += 1
		# Em arcadas, um ramo sobe pelo pilar lateral (longe da passagem e das portas).
		if facade.has_arcade:
			var pillar_x := -side * (facade.size.x / 2.0 - 0.18)
			var pillar_place := facade.place * Transform3D(Basis.IDENTITY, Vector3(pillar_x, 2.35, 0.30))
			if not _in_pigeon_sky(pillar_place.origin):
				_add_prop(&"Prop_Vine4", pillar_place, Color.WHITE, &"vine", count % 2 == 0)
				count += 1
	# Um ramo no pilar esquerdo (lado oposto à placa, que fica em +3,35 m) de três arcos.
	for i: int in _plan.exits.size():
		if i % 2 != 0:
			continue
		var exit := _plan.exits[i]
		var place := exit.arch.place * Transform3D(Basis.IDENTITY, Vector3(-3.35, 3.85, 0.64))
		if not _in_pigeon_sky(place.origin):
			_add_prop(&"Prop_Vine4", place, Color.WHITE, &"vine", i == 0)
			count += 1


# --- 5. Mato e folhas entre as pedras ----------------------------------------------

func _place_ground_foliage() -> void:
	var grass := _grass_tuft_mesh()
	var leaf := _fallen_leaf_mesh()
	var ground_y := CityDecor.PLAZA_TOP

	# Tufinhos de mato rentes ao pé da fonte (longe dos pés de quem senta na beira e do cachorro).
	var grass_count := 0
	for k: int in 28:
		var deg := k * (360.0 / 28.0) + _rng.randf_range(-3.0, 3.0)
		var rad := deg_to_rad(deg)
		var dir := Vector3(sin(rad), 0.0, -cos(rad))
		var r := CenterPlan.FOUNTAIN_RADIUS + _rng.randf_range(0.06, 0.24)
		var pos := dir * r + Vector3.UP * (ground_y - 0.004)
		if _near_fountain_seat(pos, 0.72):
			continue
		var scale := Vector3(_rng.randf_range(0.85, 1.3), _rng.randf_range(0.8, 1.35), _rng.randf_range(0.85, 1.3))
		var xform := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(scale), pos)
		_add_ground(grass, xform, &"grass", grass_count % 2 == 0)
		grass_count += 1

	# Mato rente aos cinco canteiros das árvores e em cima do musgo ao redor do tronco.
	for tree: CenterPlan.Piece in _plan.trees:
		for k: int in 11:
			var a := TAU * float(k) / 11.0 + _rng.randf_range(-0.2, 0.2)
			var r := CenterPlan.PLANTER_RADIUS + _rng.randf_range(0.05, 0.24)
			var pos := tree.place.origin + Vector3(cos(a) * r, ground_y - 0.004, sin(a) * r)
			var scale := Vector3(_rng.randf_range(0.8, 1.25), _rng.randf_range(0.75, 1.25), _rng.randf_range(0.8, 1.25))
			var xform := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(scale), pos)
			_add_ground(grass, xform, &"grass", grass_count % 2 == 0)
			grass_count += 1
		for k: int in 9:
			var a := TAU * float(k) / 9.0 + _rng.randf_range(-0.25, 0.25)
			var r := _rng.randf_range(0.36, 0.78)
			var dome := 0.36 + 0.13 * (1.0 - pow(r / 0.92, 2.0))
			var pos := tree.place.origin + Vector3(cos(a) * r, dome - 0.01, sin(a) * r)
			var scale := Vector3(_rng.randf_range(0.9, 1.4), _rng.randf_range(0.95, 1.45), _rng.randf_range(0.9, 1.4))
			var xform := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(scale), pos)
			_add_ground(grass, xform, &"grass", grass_count % 2 == 0)
			grass_count += 1

	# Fiapos baixos nas frestas dos anéis de pedra e junto às fachadas (fora das portas).
	for k: int in 24:
		var a := TAU * float(k) / 24.0 + _rng.randf_range(-0.08, 0.08)
		var ring_r := 4.78 if k % 2 == 0 else 7.26
		var pos := Vector3(sin(a) * ring_r, ground_y - 0.005, -cos(a) * ring_r)
		if _nearest(pos, _stop_points) < 0.7:
			continue
		var scale := Vector3(_rng.randf_range(0.55, 0.85), _rng.randf_range(0.55, 0.8), _rng.randf_range(0.55, 0.85))
		var xform := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(scale), pos)
		_add_ground(grass, xform, &"grass", grass_count % 3 == 0)
		grass_count += 1

	# Folhas caídas entre as pedras, mais densas perto das árvores e leves na volta.
	var leaf_count := 0
	for tree: CenterPlan.Piece in _plan.trees:
		for k: int in 14:
			var a := _rng.randf() * TAU
			var r := CenterPlan.PLANTER_RADIUS + _rng.randf_range(0.25, 3.2)
			var pos := tree.place.origin + Vector3(cos(a) * r, ground_y + 0.007, sin(a) * r)
			if Vector2(pos.x, pos.z).length() > CenterPlan.PLAZA_RADIUS - 0.8:
				continue
			if _plan.piece_at(pos, 0.15) != null:
				continue
			var s := _rng.randf_range(0.85, 1.35)
			var xform := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, 1.0, s)), pos)
			_add_ground(leaf, xform, &"leaves", leaf_count % 2 == 0)
			leaf_count += 1

	for k: int in 36:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(3.45, 13.8)
		var pos := Vector3(sin(a) * r, ground_y + 0.007, -cos(a) * r)
		if _plan.piece_at(pos, 0.25) != null:
			continue
		var s := _rng.randf_range(0.8, 1.25)
		var xform := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, 1.0, s)), pos)
		_add_ground(leaf, xform, &"leaves", leaf_count % 2 == 0)
		leaf_count += 1


func _near_fountain_seat(pos: Vector3, gap: float) -> bool:
	for seat: Transform3D in _plan.fountain_seats:
		if _flat(pos, seat.origin) < gap:
			return true
	return false


# --- 6. Mais luz perto da fonte à noite --------------------------------------------

func _place_fountain_lights() -> void:
	var home_mask: int = Home.INTERIOR_LAYER_MASK
	for i: int in FOUNTAIN_LIGHT_HEADINGS.size():
		var spot := CenterPlan.facing(FOUNTAIN_LIGHT_HEADINGS[i], FOUNTAIN_LIGHT_RADIUS).origin
		spot.y = FOUNTAIN_LIGHT_HEIGHT
		var light := OmniLight3D.new()
		light.name = "FountainFillLight_%d" % i
		light.light_color = FOUNTAIN_LIGHT_COLOR
		light.omni_range = FOUNTAIN_LIGHT_RANGE
		light.omni_attenuation = 1.35
		light.distance_fade_enabled = true
		light.distance_fade_begin = CenterPart.FADE_BEGIN
		light.distance_fade_length = CenterPart.FADE_LENGTH
		light.shadow_enabled = false
		light.position = spot
		light.light_cull_mask &= ~home_mask
		light.set_meta(&"energy", FOUNTAIN_LIGHT_ENERGY)
		light.set_meta(&"rank", 1)
		light.set_meta(&"shadow", false)
		add_child(light)
		lights.append(light)
		_apply_light(light)


# --- Construção dos lotes (um por passo de build_next) -----------------------------

func _add_prop(piece: StringName, place: Transform3D, tone: Color, kind: StringName, is_core: bool) -> void:
	var mesh := CenterKit.mesh(piece)
	if mesh == null:
		return
	var no_shadow := kind == &"flower_box" or kind == &"vine"
	if no_shadow:
		if is_core:
			_core_wall_detail.add_mesh(mesh, place, tone)
		else:
			_extra_wall_detail.add_mesh(mesh, place, tone)
	elif is_core:
		_core_batch.add_mesh(mesh, place, tone)
	else:
		_extra_batch.add_mesh(mesh, place, tone)
	placed.append([place, mesh.get_aabb(), kind, is_core])


func _add_ground(mesh: Mesh, place: Transform3D, kind: StringName, is_core: bool) -> void:
	if is_core:
		_core_ground.add_mesh(mesh, place)
	else:
		_extra_ground.add_mesh(mesh, place)
	placed.append([place, mesh.get_aabb(), kind, is_core])


## Junta todas as cópias que projetam sombra de um lote num único proxy de 1 superfície (Fase 28.14),
## cortando centenas de desenhos de sombra nas luzes da praça sem mudar a sombra na tela.
func _build_shadow_proxy(src: CenterKit.Batch, parent: Node3D) -> void:
	var entries: Array = []
	for mesh: Mesh in src._copies:
		var copies: Array = src._copies[mesh]
		for s: int in mesh.get_surface_count():
			for copy: Array in copies:
				entries.append([mesh, s, copy[0]])
	if entries.is_empty():
		return
	var job := CenterPart._begin_shadow_job(entries)
	while not CenterPart._step_shadow_job(job):
		pass
	if int(job["total_v"]) == 0:
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = job["verts"]
	arrays[Mesh.ARRAY_INDEX] = job["indices"]
	var merged := ArrayMesh.new()
	merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = merged
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	var node := MultiMeshInstance3D.new()
	node.name = "ShadowProxy"
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	parent.add_child(node)
	_shadow_nodes.append(node)


func _build_core_shadow() -> void:
	_build_shadow_proxy(_core_batch, _core_root)


func _build_extra_shadow() -> void:
	_build_shadow_proxy(_extra_batch, _extra_root)


func _build_core_next() -> bool:
	var made := _core_batch.build_mesh(_core_root, 0.0)
	for node: MultiMeshInstance3D in made:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return not made.is_empty()


func _build_extra_next() -> bool:
	var made := _extra_batch.build_mesh(_extra_root, 0.0)
	for node: MultiMeshInstance3D in made:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return not made.is_empty()


func _build_wall_detail_next() -> bool:
	var made := _core_wall_detail.build_mesh(_core_root, 0.0)
	if made.is_empty():
		made = _extra_wall_detail.build_mesh(_extra_root, 0.0)
	for node: MultiMeshInstance3D in made:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return not made.is_empty()


func _build_ground_next() -> bool:
	var made := _core_ground.build_mesh(_core_root, 0.0)
	if made.is_empty():
		made = _extra_ground.build_mesh(_extra_root, 0.0)
	for node: MultiMeshInstance3D in made:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = GROUND_DETAIL_RANGE
	return not made.is_empty()


# --- Qualidade e noite ao vivo -----------------------------------------------------

func _apply_level() -> void:
	var is_low := _level == "leve"
	if _extra_root != null:
		_extra_root.visible = not is_low
	var shadow_mode := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if is_low else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for node: MultiMeshInstance3D in _shadow_nodes:
		if is_instance_valid(node):
			node.cast_shadow = shadow_mode
	for light: OmniLight3D in lights:
		_apply_light(light)


func _apply_evening() -> void:
	for light: OmniLight3D in lights:
		_apply_light(light)


func _apply_light(light: OmniLight3D) -> void:
	if not is_instance_valid(light):
		return
	light.light_energy = float(light.get_meta(&"energy")) * _evening
	light.visible = _evening > 0.01 and _level != "leve"
	light.shadow_enabled = false


# --- Malhas leves do piso (mato e folhas) ------------------------------------------

## Um tufo pequeno de 6 folhas finas de grama em leque (altura ~11 cm, cor nos vértices).
static func _grass_tuft_mesh() -> Mesh:
	if _grass_mesh != null:
		return _grass_mesh
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.84
	mat.backlight_enabled = true
	mat.backlight = Color(0.18, 0.24, 0.06)
	tool.set_material(mat)
	var base_color := Color(0.14, 0.24, 0.06)
	var tip_color := Color(0.32, 0.46, 0.13)
	var rng := RandomNumberGenerator.new()
	rng.seed = 28131
	for i: int in 6:
		var yaw := TAU * float(i) / 6.0 + rng.randf_range(-0.25, 0.25)
		var lean := rng.randf_range(0.04, 0.085)
		var height := rng.randf_range(0.09, 0.145)
		var half_w := rng.randf_range(0.012, 0.018)
		var right := Vector3(cos(yaw), 0.0, -sin(yaw))
		var out := Vector3(sin(yaw), 0.0, cos(yaw))
		var root_pos := out * rng.randf_range(0.008, 0.032)
		var bl := root_pos - right * half_w
		var br := root_pos + right * half_w
		var ml := root_pos - right * (half_w * 0.6) + out * (lean * 0.45) + Vector3.UP * (height * 0.55)
		var mr := root_pos + right * (half_w * 0.6) + out * (lean * 0.45) + Vector3.UP * (height * 0.55)
		var tip := root_pos + out * lean + Vector3.UP * height
		var mid_color := base_color.lerp(tip_color, 0.55) * rng.randf_range(0.88, 1.12)
		var top_color := tip_color * rng.randf_range(0.88, 1.15)
		var normal := Vector3.UP.lerp(out, 0.25).normalized()
		for tri: Array in [[bl, base_color, br, base_color, mr, mid_color], [bl, base_color, mr, mid_color, ml, mid_color], [ml, mid_color, mr, mid_color, tip, top_color]]:
			for k: int in 3:
				tool.set_normal(normal)
				tool.set_color(tri[k * 2 + 1])
				tool.add_vertex(tri[k * 2])
	_grass_mesh = tool.commit()
	return _grass_mesh


## Um par discreto de folhas caídas rente às pedras (recorte da vine_leaf.webp, tons naturais de verde e outono).
static func _fallen_leaf_mesh() -> Mesh:
	if _leaf_mesh != null:
		return _leaf_mesh
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := VillageKit.leaf_material(Color(0.76, 0.76, 0.76), true)
	mat.roughness = 0.86
	tool.set_material(mat)
	var tones: Array[Color] = [
		Color(0.24, 0.34, 0.10),
		Color(0.42, 0.27, 0.09),
		Color(0.33, 0.19, 0.08),
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 28132
	for i: int in 2:
		var a := TAU * float(i) / 2.0 + rng.randf_range(-0.6, 0.6)
		var dist := rng.randf_range(0.06, 0.16)
		var center := Vector3(cos(a) * dist, float(i) * 0.002, sin(a) * dist)
		var s := rng.randf_range(0.048, 0.070)
		var turn := Basis(Vector3.UP, rng.randf() * TAU) \
				* Basis(Vector3.RIGHT, rng.randf_range(-0.05, 0.05)) \
				* Basis(Vector3.FORWARD, rng.randf_range(-0.05, 0.05))
		var p0 := center + turn * Vector3(-s, 0.0, -s)
		var p1 := center + turn * Vector3(s, 0.0, -s)
		var p2 := center + turn * Vector3(s, 0.004, s)
		var p3 := center + turn * Vector3(-s, 0.004, s)
		var c := tones[i % tones.size()] * rng.randf_range(0.85, 1.12)
		var verts: Array[Vector3] = [p0, p1, p2, p0, p2, p3]
		var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
		for k: int in 6:
			tool.set_normal(Vector3.UP)
			tool.set_color(c)
			tool.set_uv(uvs[k])
			tool.add_vertex(verts[k])
	_leaf_mesh = tool.commit()
	return _leaf_mesh


# --- Contas auxiliares -------------------------------------------------------------

static func _bay_x(facade: CenterPlan.Facade, bay: int) -> float:
	return (bay + 0.5) * CenterHouse.MODULE - facade.size.x / 2.0


static func _in_pigeon_sky(point: Vector3) -> bool:
	var r := Vector2(point.x, point.z).length()
	return r >= PIGEON_SKY_MIN_R and r <= PIGEON_SKY_MAX_R \
			and point.y >= PIGEON_SKY_MIN_Y and point.y <= PIGEON_SKY_MAX_Y


static func _nearest(point: Vector3, others: PackedVector3Array) -> float:
	var best := INF
	for other: Vector3 in others:
		best = minf(best, _flat(point, other))
	return best


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
