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

## Longe disto as luzes se apagam aos poucos, como na vila (m).
const FADE_BEGIN: float = VillageHouse.LIGHT_FADE_BEGIN
const FADE_LENGTH: float = VillageHouse.LIGHT_FADE_LENGTH
## A sombra de um lampião some antes da luz dele (m).
const SHADOW_FADE: float = 26.0
## A altura do piso que se vê (m): os pés dos corpos assentam nele, e o corpo, no 0.
const FLOOR_TOP: float = CityDecor.PLAZA_TOP
const TREE: String = "res://assets/models/trees/street_tree.glb"
## A grossura da coluna do lampião para quem esbarra nela (m).
const LAMP_POST: float = 0.17

var batch: CenterKit.Batch = CenterKit.Batch.new()
var lights: Array[OmniLight3D] = []
## As peças já montadas: [Transform3D no espaço desta parte, AABB da malha]. Sem janela, o
## MultiMesh não devolve a posição de cada cópia, então guardamos aqui para os testes.
var placed: Array[Array] = []

## Os vidros das janelas acesas e das escuras: os mesmos no centro inteiro.
static var _panes: Array[ShaderMaterial] = []
static var _lantern_pane: Mesh
var _glass: Array[CenterKit.Batch] = [CenterKit.Batch.new(), CenterKit.Batch.new()]
var _lamp_glass: CenterKit.Batch = CenterKit.Batch.new()
var _solids: StaticBody3D
var _floor: StaticBody3D
var _feet: StaticBody3D
var _evening: float = 0.0
var _level: String = "alta"


## Uma peça com o vidro dela. "is_lit": a janela acende de noite?
func add(piece: StringName, place: Transform3D, tone: Color = Color.WHITE, look: StringName = &"", is_lit: bool = false) -> void:
	batch.add(piece, place, tone, look)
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


## O próximo nó dos lotes, uma malha por chamada. Falso quando acabou.
func build_next() -> bool:
	if not batch._copies.is_empty():
		var mesh: Mesh = batch._copies.keys()[0]
		var bounds := mesh.get_aabb()
		for copy: Array in batch._copies[mesh]:
			placed.append([copy[0], bounds])
		batch.build_mesh(self)
		return true
	for i: int in _glass.size():
		var made := _glass[i].build_mesh(self)
		for node: MultiMeshInstance3D in made:
			node.material_override = panes()[i]
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not made.is_empty():
			return true
	for node: MultiMeshInstance3D in _lamp_glass.build(self):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return false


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
