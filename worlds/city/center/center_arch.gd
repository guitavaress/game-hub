class_name CenterArch
extends RefCounted
## OS CINCO ARCOS do centro (Fase 28.5) e o que há atrás de cada um. O arco é sempre o mesmo e
## nunca sai do lugar. Com jogo na ponta, ele está aberto e atrás dele vem a rua curta, até o
## portão do bairro. Sem nenhum jogo, um portão de ferro o fecha, e atrás da grade há um jardim.
##
## Uso (cada parte num CenterPart, do Center):
##   CenterArch.build(praca, saida)            # o arco, a placa e o lampião
##   CenterArch.build_street(parte, saida)     # a rua curta
##   CenterArch.build_garden(parte, saida)     # o portão fechado e o jardim

## O lampião pendurado no alto do vão: a altura do gancho e o tamanho (m).
const LANTERN_HOOK: float = 5.1
const LANTERN_SCALE: float = 1.7
const LANTERN_LIGHT: Vector2 = Vector2(2.4, 9.0)
## Os lampiões presos nas paredes das casas da rua curta: altura, avanço, tamanho e luz.
const WALL_LANTERN_HEIGHT: float = 2.95
const WALL_LANTERN_OUT: float = 0.36
const WALL_LANTERN_SCALE: float = 1.45
const WALL_LANTERN_LIGHT: Vector2 = Vector2(2.6, 10.5)
const PLAQUE_FONT: int = 96
## A luz de um lampião da rua (a força e o alcance): os da praça são iguais (Center).
const LAMP_LIGHT: Vector2 = Vector2(3.0, 9.5)
## O jardim: as árvores (para o lado, para longe da fonte, a altura; m), e a sebe em meia-lua, do
## meio do arco para trás (o raio e quantos arbustos).
const GARDEN_TREES: Array[Vector3] = [Vector3(-4.6, 6.2, 6.4), Vector3(5.0, 7.6, 7.2), Vector3(0.6, 11.0, 6.8)]
const HEDGE_RADIUS: float = 8.4
const HEDGE_COUNT: int = 17
const HEDGE_ARC: float = 70.0
const BUSH_SCALE: float = 1.5

static var _bush_mesh: Mesh


static func build(part: CenterPart, exit: CenterPlan.Exit) -> void:
	var place := exit.arch.place
	var arch := exit.tip.arch
	part.add(arch, place)
	_add_plaque(part, place, exit.tip.display_name)
	var hook := place * Transform3D(Basis.IDENTITY, Vector3(0.0, LANTERN_HOOK, 0.0))
	part.batch.add_mesh(VillageKit.lantern(), hook * Transform3D(Basis.from_scale(Vector3.ONE * LANTERN_SCALE), Vector3.ZERO))
	part.add_lantern_glass(hook * Transform3D(Basis.from_scale(Vector3.ONE * LANTERN_SCALE), Vector3.ZERO))
	# A corrente, do gancho até a pedra.
	var chain := CenterKit.ARCH_SPAN.y - LANTERN_HOOK + 0.1
	part.batch.add_mesh(Village.cube(VillageKit.iron_material()),
			hook * Transform3D(Basis.from_scale(Vector3(0.03, chain, 0.03)), Vector3(0.0, chain / 2.0, 0.0)))
	part.add_light(hook * Vector3(0.0, -0.35 * LANTERN_SCALE, 0.0), LANTERN_LIGHT.x, LANTERN_LIGHT.y, 1)

	# Os dois pilares, do tamanho dos deste arco (presos dentro do chão reservado na planta),
	# e a verga por cima do vão.
	var bounds := CenterKit.mesh(arch).get_aabb()
	var inner := CenterKit.ARCH_SPAN.x / 2.0
	var z_half := CenterPlan.ARCH_PILLAR.y / 2.0
	var z0 := maxf(bounds.position.z, -z_half)
	var z1 := minf(bounds.end.z, z_half)
	var deep := z1 - z0
	var z_mid := (z0 + z1) / 2.0
	for side: float in [-1.0, 1.0]:
		var wide := (bounds.end.x if side > 0.0 else -bounds.position.x) - inner
		part.add_solid(place * Transform3D(Basis.IDENTITY, Vector3(side * (inner + wide / 2.0), 2.9, z_mid)), Vector3(wide, 5.8, deep))
		# O arredondado do vão, para a câmera não entrar na pedra.
		part.add_solid(place * Transform3D(Basis(Vector3.BACK, -side * PI / 4.0), Vector3(side * inner, 5.6, z_mid)), Vector3(1.3, 1.3, deep))
	part.add_solid(place * Transform3D(Basis.IDENTITY, Vector3(0.0, 6.4, z_mid)), Vector3(bounds.size.x, 1.3, deep))


static func _add_plaque(part: CenterPart, place: Transform3D, text: String) -> void:
	var label := Label3D.new()
	label.name = "Plaque_%s" % text.validate_node_name()
	label.text = text
	label.font = HubFonts.SIGN
	label.font_size = PLAQUE_FONT
	label.outline_size = 0
	label.double_sided = false
	label.shaded = true
	label.modulate = VillageHouse.NAME_COLOR
	var room := CenterKit.ARCH_PLAQUE_SIZE * Vector2(0.86, 0.78)
	var written := HubFonts.SIGN.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, PLAQUE_FONT)
	label.pixel_size = minf(room.x / written.x, room.y / written.y)
	label.transform = place * Transform3D(Basis.IDENTITY, CenterKit.ARCH_PLAQUE + Vector3(0.0, 0.0, 0.012))
	label.visibility_range_end = 60.0
	part.add_child(label)


# --- A rua curta -----------------------------------------------------------------

## Os passos da rua, um por vez: o piso e as luzes, e uma casa em cada chamada.
static func street_steps(part: CenterPart, exit: CenterPlan.Exit) -> Array[Callable]:
	var steps: Array[Callable] = [_build_street_floor.bind(part, exit), _build_walls.bind(part, exit)]
	var tiles := CenterKit.TILES.keys()
	for i: int in exit.houses.size():
		steps.append(CenterHouse.build.bind(part, exit.houses[i], tiles[(i + exit.houses[0].look_seed) % tiles.size()]))
	steps.append(part.add_trees.bind(exit.trees, 0.0))
	return steps


static func _build_street_floor(part: CenterPart, exit: CenterPlan.Exit) -> void:
	var heading := exit.tip.heading
	# Começa por cima do piso da praça e acaba um passo dentro do asfalto da ponta.
	var from := CenterPlan.FLOOR_RADIUS - 1.6
	var to := CenterPlan.GATE_RADIUS + 0.9
	var middle := CenterPlan.facing(heading, (from + to) / 2.0)
	part.add_child(CenterFloor.street(heading, from, to))
	var box := BoxShape3D.new()
	box.size = Vector3(CenterFloor.STREET_HALF * 2.0 - 0.5, 0.5, to - from)
	part.add_floor(box, middle, box.size.y)


static func _build_walls(part: CenterPart, exit: CenterPlan.Exit) -> void:
	for wall: CenterPlan.Piece in exit.walls:
		part.batch.add_mesh(CenterMasonry.low_wall(), wall.place)
		var floor_rect := wall.rects[0]
		part.add_solid(wall.place * Transform3D(Basis.IDENTITY, Vector3.UP * wall.height / 2.0),
				Vector3(floor_rect.size.x, wall.height, floor_rect.size.y))
	for i: int in exit.lamps.size():
		# De cada par, um dá luz em toda qualidade: em ziguezague pela rua.
		part.add_lamp(exit.lamps[i].place, LAMP_LIGHT, i % 2)
	# Lampiões presos nas casas, para o trecho entre o arco e o muro também ficar claro à noite.
	for pair: Array in [[1, 0], [2, 1]]:
		if int(pair[0]) < exit.houses.size():
			_add_wall_lantern(part, exit.houses[int(pair[0])].place, int(pair[1]))


static func _add_wall_lantern(part: CenterPart, front: Transform3D, rank: int) -> void:
	var hook := front * Transform3D(Basis.IDENTITY, Vector3(0.0, WALL_LANTERN_HEIGHT, WALL_LANTERN_OUT))
	var sized := hook * Transform3D(Basis.from_scale(Vector3.ONE * WALL_LANTERN_SCALE), Vector3.ZERO)
	part.batch.add_mesh(VillageKit.lantern(), sized)
	part.add_lantern_glass(sized)
	# A haste de ferro da parede até o gancho.
	part.batch.add_mesh(Village.cube(VillageKit.iron_material()),
			front * Transform3D(Basis.from_scale(Vector3(0.05, 0.05, WALL_LANTERN_OUT + 0.06)),
					Vector3(0.0, WALL_LANTERN_HEIGHT, WALL_LANTERN_OUT / 2.0)))
	part.add_light(hook * Vector3(0.0, -0.35 * WALL_LANTERN_SCALE, 0.0), WALL_LANTERN_LIGHT.x, WALL_LANTERN_LIGHT.y, rank)


# --- O jardim atrás do portão fechado ----------------------------------------------

static func build_garden(part: CenterPart, exit: CenterPlan.Exit) -> void:
	var place := exit.arch.place
	part.batch.add(&"arch_gate", place)
	part.add_solid(place * Transform3D(Basis.IDENTITY, Vector3(0.0, CenterKit.ARCH_SPAN.y / 2.0, 0.0)),
			Vector3(CenterKit.ARCH_SPAN.x, CenterKit.ARCH_SPAN.y, 0.3))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([CenterPlan.LOOK_SEED, exit.tip.id])
	var trees: Array[CenterPlan.Piece] = []
	for spot: Vector3 in GARDEN_TREES:
		var tree := CenterPlan.Piece.new()
		tree.place = place * Transform3D(Basis.IDENTITY, Vector3(spot.x, 0.0, -spot.y))
		tree.radius = CenterPlan.TRUNK_RADIUS
		tree.height = spot.z + rng.randf_range(-0.4, 0.4)
		trees.append(tree)
	part.add_trees(trees, 0.0)
	for i: int in HEDGE_COUNT:
		var angle := deg_to_rad(lerpf(-HEDGE_ARC, HEDGE_ARC, float(i) / (HEDGE_COUNT - 1)))
		var away := HEDGE_RADIUS + rng.randf_range(-0.25, 0.25)
		var spot := place * Vector3(sin(angle) * away, -FieldPlan.SINK, -cos(angle) * away)
		part.batch.add_mesh(_bush(), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * BUSH_SCALE * rng.randf_range(0.85, 1.25)), spot))


## O arbusto das floreiras da cidade, numa malha só, para ir em lote.
static func _bush() -> Mesh:
	if _bush_mesh == null:
		var holder := Node3D.new()
		var model := CityDecor.add_model(holder, CityDecor.BUSH, Vector3.ZERO, 1.0, 0.0)
		var node := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_bush_mesh = node.mesh.duplicate() as Mesh
		for i: int in _bush_mesh.get_surface_count():
			_bush_mesh.surface_set_material(i, node.get_active_material(i))
		holder.free()
	return _bush_mesh
