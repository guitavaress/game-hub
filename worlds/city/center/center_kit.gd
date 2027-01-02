class_name CenterKit
extends RefCounted
## AS PEÇAS DO CENTRO (Fase 28.2): a porta única para tudo o que a praça de pedra usa. As
## paredes, janelas, portas, telhados, a grade e a hera são as do kit da vila (VillageKit), sem
## neve; a arcada, os cinco arcos, a fonte e o resto da praça saem do Blender
## (tools/blender/gerar_centro.py). Quem monta só diz o nome, o lugar e o tom.
##
## Toda peça tem a origem no chão, no meio dela, e a frente no +Z. A arcada e o toldo seguem o
## módulo do kit: 2 m de largura, na linha da parede.
##
## Uso:
##   var batch := CenterKit.Batch.new()
##   batch.add(&"arch_vila", place)
##   batch.add(&"Wall_UnevenBrick_Straight", place, Color.WHITE, CenterKit.BRICK)
##   batch.add(&"Roof_RoundTiles_6x8", place, Color.WHITE, &"slate")
##   batch.build(self)
##
## O VIDRO das janelas e dos lampiões vem à parte (glass()), num lote só dele, sem sombra: a luz
## do lampião fica dentro do vidro.

const FOLDER: String = "res://assets/models/center/"
const PIECES: Array[StringName] = [
	&"arcade", &"arch_vila", &"arch_mata", &"arch_galpoes", &"arch_torres", &"arch_sobrados", &"arch_gate",
	&"fountain", &"bench", &"lamp_post", &"awning", &"cafe_table", &"cafe_chair", &"flower_box", &"metro_mouth",
]

## A pele que troca a pedra da parede por tijolo.
const BRICK: StringName = &"brick"
## As três cores de telha: também são peles. Sem dizer nada, sai a primeira.
const TILES: Dictionary[StringName, Color] = {
	&"terracotta": Color(0.72, 0.62, 0.52),
	&"umber": Color(0.42, 0.45, 0.42),
	&"slate": Color(0.24, 0.52, 0.68),
}

# --- As medidas das peças (m, no espaço de cada uma) ---------------------------------
# O check_center_kit confere todas na malha.

## O vão livre dos cinco arcos: a largura e a altura no meio.
const ARCH_SPAN: Vector2 = Vector2(5.5, 5.7)
## A face da placa no pilar, onde vai o nome do lugar: o meio e o tamanho.
const ARCH_PLAQUE: Vector3 = Vector3(3.35, 1.6, 0.66)
const ARCH_PLAQUE_SIZE: Vector2 = Vector2(0.92, 0.46)
const FOUNTAIN_RADIUS: float = 3.1
## O nível da água no tanque e na taça: x = o raio do espelho d'água, y = a altura.
const FOUNTAIN_WATER: Array[Vector2] = [Vector2(2.59, 0.34), Vector2(0.875, 0.985)]
## O chão da sacada em cima da arcada (a altura, e até onde ele avança), e o fundo da galeria.
const ARCADE_BALCONY: Vector2 = Vector2(3.16, 0.95)
const ARCADE_GALLERY: float = 1.7
## Onde vai a luz do lampião, e as dos dois botões de vidro da boca do metrô.
const LAMP_LIGHT: Vector3 = Vector3(0.0, 3.35, 0.0)
const METRO_LIGHTS: Array[Vector3] = [Vector3(-0.94, 2.91, 0.11), Vector3(0.94, 2.91, 0.11)]
## A placa da boca do metrô, para o nome da estação (a frente; atrás, é a mesma).
const METRO_SIGN: Vector3 = Vector3(0.0, 2.72, 0.07)
const METRO_SIGN_SIZE: Vector2 = Vector2(1.4, 0.18)

# --- Os materiais --------------------------------------------------------------------

## A luz quente que o chão de pedra devolve para as fachadas na sombra, ao meio-dia.
const BOUNCE: float = 0.75
const BOUNCE_COLOR: Color = Color(1.0, 0.88, 0.70)
## O UV das peças do Blender: as mesmas voltas por metro das paredes do kit.
const UV_PER_METER: float = 0.5
## A luz do lampião, igual à da vila (VillageHouse.LAMP_COLOR; o teste confere): repetida aqui
## porque aquela classe usa os autoloads, e este kit não precisa de nenhum.
const LAMP_COLOR: Color = Color(1.0, 0.62, 0.26)
## O brilho do vidro do lampião, de dia (x) e de noite (y).
const LAMP_GLOW: Vector2 = Vector2(0.7, 6.0)

## Os materiais das peças do Blender, pelo nome que vem no arquivo. Todos multiplicam a cor do
## vértice, e o tom da cópia pinta só onde o alfa dela deixa.
##   hub     a pasta da ambientCG (sem ela, a peça é só a cor)
##   meters  o tamanho de uma volta da textura
const MATERIALS: Dictionary[String, Dictionary] = {
	"stone": {"hub": "Concrete034", "meters": 1.7, "tint": Color(0.80, 0.77, 0.73), "rough": 0.9},
	"concrete": {"hub": "Concrete034", "meters": 3.0, "tint": Color(0.78, 0.79, 0.80), "rough": 0.7},
	"plaster": {"hub": "Concrete034", "meters": 2.6, "tint": Color(0.84, 0.80, 0.75), "rough": 0.95},
	"rock": {"hub": "Rock058", "meters": 3.4, "tint": Color(1.5, 1.42, 1.15), "rough": 0.95},
	"brick": {"hub": "Bricks097", "meters": 2.0, "tint": Color(0.80, 0.68, 0.62), "rough": 0.9},
	"moss": {"hub": "Grass001", "meters": 1.4, "tint": Color(1.0, 0.92, 0.62), "rough": 1.0},
	"wood": {"hub": "Wood049", "meters": 1.0, "tint": Color(0.80, 0.68, 0.58), "rough": 0.75},
	"tiles": {"hub": "Concrete034", "meters": 0.8, "tint": Color(0.60, 0.25, 0.14), "rough": 0.85},
	"cloth": {"hub": "Concrete048", "meters": 0.5, "tint": Color(1.1, 1.08, 1.05), "rough": 1.0},
	"petals": {"tint": Color(0.80, 0.80, 0.80), "rough": 0.8},
	"glaze": {"tint": Color(0.62, 0.62, 0.62), "rough": 0.18},
	"paint": {"tint": Color(0.70, 0.70, 0.70), "rough": 0.35},
	"bark": {"files": "res://assets/models/trees/forest_tree_bark_", "meters": 1.1, "tint": Color(1.15, 0.95, 0.76), "rough": 0.95},
}
const METAL_COLOR: Color = Color(0.60, 0.63, 0.66)
const PANEL_COLOR: Color = Color(0.045, 0.13, 0.16)
## O brilho do vidro das Torres (o prédio aceso por dentro) e do rasgo do arco: de dia e de noite.
const PANEL_GLOW: Vector2 = Vector2(0.0, 0.16)
const STRIP_GLOW: Vector2 = Vector2(0.4, 3.0)

static var _meshes: Dictionary[StringName, Mesh] = {}  # a peça do Blender, ou "peça|pele"
static var _materials: Dictionary[String, Material] = {}
static var _day: float = 1.0


## A malha de uma peça, do Blender ou do kit da vila, já com os materiais do centro. "look" é a
## pele: BRICK ou uma das TILES.
static func mesh(piece: StringName, look: StringName = &"") -> Mesh:
	if piece in PIECES:
		_load_piece(piece)
		return _meshes[piece]
	var key := StringName("%s|%s" % [piece, look])
	if not _meshes.has(key):
		var plain := VillageKit.mesh(piece)
		if plain == null:
			return null
		var dressed := plain.duplicate() as Mesh
		for i: int in dressed.get_surface_count():
			dressed.surface_set_material(i, _dress(dressed.surface_get_material(i), look))
		_meshes[key] = dressed
	return _meshes[key]


## O vidro da peça, à parte (nulo se ela não tem). O do lampião e o do metrô já vêm com a luz; o
## das janelas e portas vem sem material: quem usa põe o VillageHouse.window_glass().
static func glass(piece: StringName) -> Mesh:
	if piece not in PIECES:
		return VillageKit.glass(piece)
	_load_piece(piece)
	return _meshes.get(StringName("%s_glass" % piece))


static func piece_names() -> Array[StringName]:
	return PIECES + VillageKit.piece_names()


## 1 = dia, 0 = noite: a luz devolvida pelo chão apaga, e os vidros acendem. Os materiais são os
## mesmos para o centro todo, então basta um aviso.
static func set_day(day: float) -> void:
	_day = clampf(day, 0.0, 1.0)
	for made: Material in _materials.values():
		_light(made)


## Um material das peças, pelo nome: o do Blender ("stone"...) ou o do kit ("MI_WoodTrim"...).
static func material(name: String) -> Material:
	if not _materials.has(name):
		_materials[name] = _make(name)
		_light(_materials[name])
	return _materials[name]


# --- Por dentro ----------------------------------------------------------------------

static func _load_piece(piece: StringName) -> void:
	if _meshes.has(piece):
		return
	var scene := (load("%s%s.glb" % [FOLDER, piece]) as PackedScene).instantiate()
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i: int in node.mesh.get_surface_count():
			node.mesh.surface_set_material(i, material(node.mesh.surface_get_material(i).resource_name))
		_meshes[StringName(node.name)] = node.mesh
	scene.free()


## O material do centro no lugar do da vila, com a pele pedida.
static func _dress(old: Material, look: StringName) -> Material:
	for name: String in VillageKit.MATERIALS:
		if old == VillageKit.material(name):
			if name == "MI_RoundTiles":
				return material("tiles_%s" % (look if TILES.has(look) else TILES.keys()[0]))
			if look == BRICK and name in ["MI_UnevenBrick", "MI_Brick"]:
				return material("brick")
			return material(name)
	return old  # o ferro e a hera são os mesmos


static func _make(name: String) -> Material:
	match name:
		"iron":
			return VillageKit.iron_material()
		"snow":
			return VillageKit.snow_material()
		"leaves":
			return VillageKit.leaf_material(_gain(Color.WHITE), true)
		"metal":
			return TrailModels.metal(METAL_COLOR, 0.34, 0.75)
		"panel":
			var panel := _glowing(_gain(PANEL_COLOR), Color(0.32, 0.52, 0.60), PANEL_GLOW)
			panel.vertex_color_use_as_albedo = true
			panel.metallic = 0.5
			return panel
		"glow":
			return _glowing(Color(0.9, 0.86, 0.78), Color(1.0, 0.86, 0.66), STRIP_GLOW)
		"glass":
			return _glowing(LAMP_COLOR.darkened(0.6), LAMP_COLOR, LAMP_GLOW)
	if name.begins_with("tiles_"):
		var tiles := _bare("MI_RoundTiles")
		tiles.set_shader_parameter("tint", TILES[StringName(name.trim_prefix("tiles_"))])
		return tiles
	return _bare(name) if VillageKit.MATERIALS.has(name) else _stone(MATERIALS[name])


## Um material da vila sem a neve, e com a luz do chão daqui.
static func _bare(name: String) -> ShaderMaterial:
	var result := (VillageKit.material(name) as ShaderMaterial).duplicate() as ShaderMaterial
	result.set_shader_parameter("snow", 0.0)
	result.set_shader_parameter("bounce_color", BOUNCE_COLOR)
	return result


static func _stone(spec: Dictionary) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = VillageKit.SNOW_SHADER
	var color: Texture2D = null
	if spec.has("hub"):
		var maps := CityDecor.pbr_textures(spec["hub"])
		color = maps["albedo"]
		result.set_shader_parameter("normal_map", maps["normal"])
	elif spec.has("files"):
		color = load(spec["files"] + "cor.webp")
		result.set_shader_parameter("normal_map", load(spec["files"] + "relevo.webp"))
	if color != null:
		result.set_shader_parameter("albedo_map", color)
		result.set_shader_parameter("uv_scale", 1.0 / (UV_PER_METER * float(spec["meters"])))
		result.set_shader_parameter("uv_shape", Vector2(1.0, float(color.get_width()) / color.get_height()))
	result.set_shader_parameter("tint", spec["tint"])
	result.set_shader_parameter("roughness", spec["rough"])
	result.set_shader_parameter("vertex_tone", 1.0)
	result.set_shader_parameter("house_tint", 1.0)
	result.set_shader_parameter("snow", 0.0)
	result.set_shader_parameter("bounce_color", BOUNCE_COLOR)
	return result


## A cor de um material que multiplica a cor do vértice (o Blender a grava dividida por isto).
static func _gain(color: Color) -> Color:
	return Color(color.r * TrailModels.VERTEX_GAIN, color.g * TrailModels.VERTEX_GAIN, color.b * TrailModels.VERTEX_GAIN)


## Um vidro que acende: "glow" é a força de dia (x) e de noite (y).
static func _glowing(albedo: Color, light: Color, glow: Vector2) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = albedo
	result.roughness = 0.1
	result.emission_enabled = true
	result.emission = light
	result.set_meta(&"glow", glow)
	return result


static func _light(made: Material) -> void:
	if made is ShaderMaterial:
		(made as ShaderMaterial).set_shader_parameter("bounce", BOUNCE * _day)
	elif made.has_meta(&"glow"):
		var glow: Vector2 = made.get_meta(&"glow")
		(made as StandardMaterial3D).emission_energy_multiplier = lerpf(glow.y, glow.x, _day)


## O lote da vila (VillageKit.Batch), com as peças daqui: um MultiMesh por malha e por área.
class Batch extends VillageKit.Batch:
	## Põe uma peça em "place". "tone" pinta o que tem cor de escolha: o reboco, a listra do toldo, a
	## flor, a faixa da placa do metrô. O alfa dele é a luz do chão: 0 = embaixo de um teto (a
	## galeria da arcada).
	func add(piece: StringName, place: Transform3D, tone: Color = Color.WHITE, look: StringName = &"") -> void:
		add_mesh(CenterKit.mesh(piece, look), place, tone)
