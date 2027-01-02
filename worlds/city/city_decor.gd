class_name CityDecor
extends RefCounted
## Decoração da cidade: calçadas, postes, praças de bolso,
## floreiras e o chafariz. Só visual (e um pouco de colisão); nada de lógica.
##
## Materiais realistas: ambientCG (CC0), em assets/ambientcg/. Plantas: nas
## floreiras de concreto, a árvore de rua (19.3: o modelo do Blender perto e a
## foto dele longe, veja TreeModel; todas as da cidade num TreeModel só) e
## arbustos baixos (Kenney Nature Kit, CC0, recoloridos num verde escuro;
## abaixo de 1 m o "low-poly" não aparece).
## Uso:  CityDecor.add_park(self, lote)  — cada função acrescenta nós ao "parent".

## O topo do piso da praça: é onde pisam os amigos.
const PLAZA_TOP: float = 0.045

const AMBIENTCG: String = "res://assets/ambientcg/"

## Emissão de TODO o néon da cidade (faixas, moldura da porta, letreiros):
## de dia é quase só tinta; à noite brilha e o glow faz o halo.
const NEON_DAY: float = 0.15
const NEON_NIGHT: float = 3.2

const BUSH: PackedScene = preload("res://assets/kenney/nature-kit/plant_bushLarge.glb")

## O arbusto da Nature Kit é pequeno (~0,3): esta escala deixa ele com ~0,7 m.
const BUSH_SCALE: float = 2.2
## Altura das árvores das floreiras (sorteada entre os dois valores, em metros).
const TREE_HEIGHT_RANGE: Vector2 = Vector2(5.0, 6.5)
## A árvore de rua (19.3), feita por tools/blender/gerar_arvore.py.
const STREET_TREE: String = "res://assets/models/trees/street_tree.glb"
## O nome do TreeModel que junta as árvores de rua de um "parent" (a cidade).
const STREET_TREES_NODE: String = "StreetTrees"
## O corpo das placas do chão, só para os pés (_add_feet_pad).
const FEET_PADS_NODE: String = "FeetPads"
## Onde ficam os arbustos dentro da floreira (a partir do centro, em metros).
const PLANTER_BUSH_SPOTS: Array[Vector2] = [Vector2(-0.4, -0.35), Vector2(0.42, -0.2), Vector2(-0.05, 0.42)]

## A Nature Kit vem com folhas verde-menta e materiais "metálicos". Trocamos por
## verdes escuros e naturais e tiramos o metálico. Nome do material -> cor nova.
const PLANT_COLORS: Dictionary[String, Color] = {
	"leafsGreen": Color(0.16, 0.3, 0.17),
	"grass": Color(0.18, 0.33, 0.18),
	"woodBark": Color(0.23, 0.17, 0.13),
}

const SIDEWALK_WIDTH: float = 1.5
const GRASS_COLOR: Color = Color(0.12, 0.2, 0.12)

## O asfalto da cidade (ambientCG, CC0), repetido a cada 6 m. Desde a 19.5 o
## CityDecor cuida do brilho dele: à noite fica mais liso (reflete os postes e o
## néon) e com chuva fica mais liso e mais escuro (set_ground_night e
## set_ground_wetness). Sem chuva, igual ao de antes.
const ASPHALT_FOLDER: String = "Road012A"
const ASPHALT_METERS: float = 6.0
const ASPHALT_TINT: Color = Color(0.75, 0.75, 0.75)
const ASPHALT_ROUGHNESS_DAY: float = 0.55
const ASPHALT_ROUGHNESS_NIGHT: float = 0.18
## Encharcado: quase um espelho (a rugosidade da textura ainda deixa manchas).
const ASPHALT_ROUGHNESS_WET: float = 0.14
## Quanto a cor do asfalto escurece encharcado (0 a 1).
const ASPHALT_WET_DARKEN: float = 0.45

## Materiais e texturas já carregados (para não repetir o trabalho).
static var _fixed_materials: Dictionary = {}
static var _pbr_materials: Dictionary = {}
static var _pbr_textures: Dictionary = {}
static var _bush_mesh: Mesh
static var _bench_legs_mesh: ArrayMesh
static var _bench_seat_mesh: BoxMesh
static var _bench_wood_material: StandardMaterial3D
static var _planter_soil_material: StandardMaterial3D
static var _unit_box: BoxMesh
## Quanto é noite e quanto o chão está molhado (0 a 1), para o asfalto.
static var _ground_night: float = 0.0
static var _ground_wet: float = 0.0
static var _pavings: Array[ShaderMaterial] = []


# --- Materiais realistas (PBR) -----------------------------------------------


## Emissão do néon para uma hora do dia (0 = dia, 1 = noite).
static func neon_energy(night: float) -> float:
	return lerpf(NEON_DAY, NEON_NIGHT, night)


## As três texturas de um material da ambientCG: cor, relevo e rugosidade.
static func pbr_textures(folder: String) -> Dictionary:
	if not _pbr_textures.has(folder):
		var base := "%s%s/%s_1K-JPG_" % [AMBIENTCG, folder, folder]
		_pbr_textures[folder] = {
			"albedo": load(base + "Color.jpg"),
			"normal": load(base + "NormalGL.jpg"),
			"roughness": load(base + "Roughness.jpg"),
		}
	return _pbr_textures[folder]


## Material realista pronto, projetado pela posição no mundo (triplanar):
## "meters" = tamanho de uma repetição da textura.
static func pbr_material(folder: String, meters: float, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var key := "%s|%.2f|%s" % [folder, meters, tint.to_html()]
	if _pbr_materials.has(key):
		return _pbr_materials[key]
	var textures := pbr_textures(folder)
	var material := StandardMaterial3D.new()
	material.albedo_texture = textures["albedo"]
	material.albedo_color = tint
	material.normal_enabled = true
	material.normal_texture = textures["normal"]
	material.roughness_texture = textures["roughness"]
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE / meters
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_pbr_materials[key] = material
	return material


# --- O chão: noite e chuva (19.5) --------------------------------------------

## O material do asfalto da cidade (um só, para o chão inteiro).
static func asphalt_material() -> StandardMaterial3D:
	return pbr_material(ASPHALT_FOLDER, ASPHALT_METERS, ASPHALT_TINT)


## A hora chegou (0 = dia, 1 = noite): o asfalto fica mais liso à noite.
static func set_ground_night(night: float) -> void:
	_ground_night = clampf(night, 0.0, 1.0)
	_apply_ground()


## Quanto o chão está molhado (0 = seco, 1 = encharcado): o asfalto fica mais
## liso e mais escuro.
static func set_ground_wetness(wet: float) -> void:
	_ground_wet = clampf(wet, 0.0, 1.0)
	_apply_ground()


static func ground_wetness() -> float:
	return _ground_wet


static func _apply_ground() -> void:
	var asphalt := asphalt_material()
	var dry := lerpf(ASPHALT_ROUGHNESS_DAY, ASPHALT_ROUGHNESS_NIGHT, _ground_night)
	asphalt.roughness = lerpf(dry, ASPHALT_ROUGHNESS_WET, _ground_wet)
	asphalt.albedo_color = ASPHALT_TINT.darkened(ASPHALT_WET_DARKEN * _ground_wet)
	for paving: ShaderMaterial in _pavings:
		paving.set_shader_parameter("night", _ground_night)
		paving.set_shader_parameter("wet", _ground_wet)


## Um piso com shader próprio ("night" e "wet", de 0 a 1) passa a seguir a hora e a chuva, com o
## asfalto.
static func follow_ground(paving: ShaderMaterial) -> void:
	if not _pavings.has(paving):
		_pavings.append(paving)
	_apply_ground()


# --- Quarteirões -------------------------------------------------------------

## Chão do quarteirão: calçada de placas em volta e o miolo com piso de pedra,
## com um toque (bem leve) da cor do bairro.
static func add_block_ground(parent: Node3D, center: Vector3, district_color: Color) -> void:
	var size := CityLayout.BLOCK_SIZE
	add_pad(parent, center, Vector2(size, size), pbr_material("Tiles139", 2.0, Color(0.75, 0.74, 0.72)), 0.04)
	var inner := size - SIDEWALK_WIDTH * 2.0
	var tint := Color(0.62, 0.62, 0.62).lerp(district_color, 0.18)
	add_pad(parent, center, Vector2(inner, inner), pbr_material("Tiles141", 3.0, tint), 0.05)


## Um poste em cada canto do quarteirão, com o braço virado para o cruzamento.
## "strength" é a força dos postes (o bioma de neve usa menos que 1).
static func add_block_lights(parent: Node3D, center: Vector3, strength: float = 1.0) -> void:
	var corner := CityLayout.BLOCK_SIZE / 2.0 - 0.7
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var light := StreetLight.new()
			light.strength = strength
			light.position = center + Vector3(sx * corner, 0.0, sz * corner)
			# O braço aponta para -Z do poste: giramos para ele apontar para fora.
			light.rotation.y = atan2(-sx, -sz)
			parent.add_child(light)


## Terreno vazio: "praça de bolso" com piso, floreiras de concreto com
## arbustos baixos (em grade, bem urbano) e dois bancos.
static func add_park(parent: Node3D, lot: Transform3D) -> void:
	var size := CityLayout.LOT_SIZE - 2.0
	add_pad(parent, lot.origin, Vector2(size, size), pbr_material("Tiles141", 2.5, Color(0.55, 0.55, 0.55)), 0.07)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(lot.origin)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			add_planter(parent, lot.origin + Vector3(sx * 3.2, 0.0, sz * 3.2), rng)
	for side in [-1.0, 1.0]:
		add_bench(parent, lot * Transform3D(Basis(Vector3.UP, PI / 2.0 if side > 0 else -PI / 2.0),
				Vector3(side * 1.2, 0.0, 0.0)))


## Floreira de concreto (com colisão) com uma árvore de rua e, se with_bushes,
## três arbustos baixos em volta (a praça fica só com a árvore). A árvore entra
## no TreeModel do "parent" (street_trees): um desenho por material para todas.
static func add_planter(parent: Node3D, base: Vector3, rng: RandomNumberGenerator, with_bushes: bool = true) -> void:
	var planter := CSGBox3D.new()
	planter.size = Vector3(1.8, 0.55, 1.8)
	planter.position = base + Vector3(0.0, 0.275, 0.0)
	planter.material = pbr_material("Concrete034", 2.0, Color(0.7, 0.7, 0.7))
	planter.use_collision = true
	planter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	planter.visibility_range_end = VillageKit.DETAIL_RANGE
	parent.add_child(planter)
	if _planter_soil_material == null:
		_planter_soil_material = make_material(Color(0.1, 0.08, 0.06))
	add_pad(parent, base + Vector3(0.0, 0.5, 0.0), Vector2(1.6, 1.6), _planter_soil_material, 0.06, VillageKit.DETAIL_RANGE)
	if with_bushes:
		var bushes: Array[Transform3D] = []
		for spot in PLANTER_BUSH_SPOTS:
			var sc := BUSH_SCALE * rng.randf_range(0.8, 1.05)
			var pos := base + Vector3(spot.x, 0.55, spot.y)
			bushes.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), pos))
		_add_planter_bushes(parent, bushes)
	var height := rng.randf_range(TREE_HEIGHT_RANGE.x, TREE_HEIGHT_RANGE.y)
	var yaw := rng.randf() * TAU  # cada árvore mostra outro lado
	var trees := street_trees(parent)
	if trees != null and trees.model_height() > 0.0:
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * height / trees.model_height())
		var one: Array[Transform3D] = [Transform3D(basis, base + Vector3(0.0, 0.5, 0.0))]
		trees.add(one)


## O TreeModel das árvores de rua do "parent" (criado na primeira floreira).
## null se o modelo não carregar.
static func street_trees(parent: Node3D) -> TreeModel:
	var trees := parent.get_node_or_null(STREET_TREES_NODE) as TreeModel
	if trees == null:
		trees = TreeModel.new()
		trees.name = STREET_TREES_NODE
		parent.add_child(trees)
		var none: Array[Transform3D] = []
		trees.setup(STREET_TREE, none)
	return trees if trees.model_height() > 0.0 else null


## Banco simples: base de concreto (duas pernas juntas numa malha compartilhada) e assento de madeira.
static func add_bench(parent: Node3D, where: Transform3D) -> void:
	var bench := Node3D.new()
	bench.transform = where
	parent.add_child(bench)
	if _bench_legs_mesh == null:
		var tool := SurfaceTool.new()
		for x: float in [-0.8, 0.8]:
			var leg_mesh := BoxMesh.new()
			leg_mesh.size = Vector3(0.25, 0.42, 0.5)
			tool.append_from(leg_mesh, 0, Transform3D(Basis.IDENTITY, Vector3(x, 0.21, 0.0)))
		_bench_legs_mesh = tool.commit()
	var legs := MeshInstance3D.new()
	legs.mesh = _bench_legs_mesh
	legs.material_override = pbr_material("Concrete034", 2.0, Color(0.6, 0.6, 0.6))
	legs.visibility_range_end = VillageKit.DETAIL_RANGE
	bench.add_child(legs)
	if _bench_seat_mesh == null:
		_bench_seat_mesh = BoxMesh.new()
		_bench_seat_mesh.size = Vector3(2.0, 0.08, 0.55)
	if _bench_wood_material == null:
		_bench_wood_material = make_material(Color(0.24, 0.16, 0.1))
		_bench_wood_material.roughness = 0.6
	var seat := MeshInstance3D.new()
	seat.mesh = _bench_seat_mesh
	seat.position = Vector3(0.0, 0.46, 0.0)
	seat.material_override = _bench_wood_material
	seat.visibility_range_end = VillageKit.DETAIL_RANGE
	bench.add_child(seat)


## Junta os arbustos das floreiras do mesmo pai num único MultiMeshInstance3D (Fase 28.14).
static func _add_planter_bushes(parent: Node3D, transforms: Array[Transform3D]) -> void:
	if _bush_mesh == null:
		var holder := Node3D.new()
		var model := add_model(holder, BUSH, Vector3.ZERO, 1.0, 0.0)
		var node := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_bush_mesh = node.mesh.duplicate() as Mesh
		for i: int in _bush_mesh.get_surface_count():
			_bush_mesh.surface_set_material(i, node.get_active_material(i))
		holder.free()
	var mmi := parent.get_node_or_null("PlanterBushes") as MultiMeshInstance3D
	var all: Array[Transform3D] = []
	if mmi == null:
		mmi = MultiMeshInstance3D.new()
		mmi.name = "PlanterBushes"
		mmi.multimesh = MultiMesh.new()
		mmi.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		mmi.multimesh.mesh = _bush_mesh
		mmi.visibility_range_end = VillageKit.DETAIL_RANGE
		parent.add_child(mmi)
	else:
		all = mmi.get_meta(&"transforms", [] as Array[Transform3D])
	all.append_array(transforms)
	mmi.set_meta(&"transforms", all)
	mmi.multimesh.instance_count = all.size()
	for i: int in all.size():
		mmi.multimesh.set_instance_transform(i, all[i])


# --- Utilidades --------------------------------------------------------------

## Coloca um modelo (.glb) na cena, com escala e giro.
static func add_model(parent: Node3D, scene: PackedScene, position: Vector3, model_scale: float, yaw: float) -> Node3D:
	var model := scene.instantiate() as Node3D
	model.position = position
	model.scale = Vector3.ONE * model_scale
	model.rotation.y = yaw
	_fix_materials(model)
	parent.add_child(model)
	return model


## Tira o "metálico" dos materiais do modelo e aplica as cores de PLANT_COLORS.
static func _fix_materials(model: Node) -> void:
	for mesh_instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh_instance.mesh.get_surface_count():
			var original := mesh_instance.mesh.surface_get_material(surface) as StandardMaterial3D
			if original == null:
				continue
			if not _fixed_materials.has(original):
				var fixed := original.duplicate() as StandardMaterial3D
				fixed.metallic = 0.0
				fixed.roughness = 0.9
				if PLANT_COLORS.has(original.resource_name):
					fixed.albedo_color = PLANT_COLORS[original.resource_name]
				_fixed_materials[original] = fixed
			mesh_instance.set_surface_override_material(surface, _fixed_materials[original])


## Placa fina de chão, só visual (a colisão é do chão de baixo; sem sombra).
## Junta placas do mesmo material e alcance num MultiMeshInstance3D do pai (Fase 28.14).
static func add_pad(parent: Node3D, center: Vector3, pad_size: Vector2, material: Material,
		height: float, range_end: float = 0.0) -> void:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	var pos := center + Vector3(0.0, height / 2.0, 0.0)
	var xform := Transform3D(Basis.from_scale(Vector3(pad_size.x, height, pad_size.y)), pos)
	var batches: Dictionary = parent.get_meta(&"_pad_batches", {})
	var key := [material, range_end]
	var mmi: MultiMeshInstance3D = batches.get(key)
	var all: Array[Transform3D] = []
	if mmi == null or not is_instance_valid(mmi):
		mmi = MultiMeshInstance3D.new()
		mmi.name = "Pads"
		mmi.multimesh = MultiMesh.new()
		mmi.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		mmi.multimesh.mesh = _unit_box
		mmi.material_override = material
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if range_end > 0.0:
			mmi.visibility_range_end = range_end
		parent.add_child(mmi, true)
		batches[key] = mmi
		parent.set_meta(&"_pad_batches", batches)
	else:
		all = mmi.get_meta(&"transforms", [] as Array[Transform3D])
	all.append(xform)
	mmi.set_meta(&"transforms", all)
	mmi.multimesh.instance_count = all.size()
	for i: int in all.size():
		mmi.multimesh.set_instance_transform(i, all[i])
	# A placa não tem colisão (4 a 7 cm não seguram ninguém): a sola do corpo pisa nela
	# por uma superfície só dos pés. Num chão que já tem colisão, não precisa.
	if center.y <= 0.0 and not parent is CollisionObject3D:
		_add_feet_pad(parent, pos, Vector3(pad_size.x, height, pad_size.y))


## Uma caixa na superfície dos pés do "parent": um corpo só para todas as placas dele, e
## as formas direto no corpo, sem um nó para cada uma.
static func _add_feet_pad(parent: Node3D, middle: Vector3, size: Vector3) -> void:
	var surface := parent.get_node_or_null(FEET_PADS_NODE) as StaticBody3D
	if surface == null:
		surface = AvatarFeet.make_surface(FEET_PADS_NODE)
		parent.add_child(surface)
	var box := BoxShape3D.new()
	box.size = size
	var owner_id := surface.create_shape_owner(surface)
	surface.shape_owner_set_transform(owner_id, Transform3D(Basis.IDENTITY, middle))
	surface.shape_owner_add_shape(owner_id, box)


static func make_material(material_color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = material_color
	material.roughness = 0.9
	return material
