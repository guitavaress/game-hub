class_name VillageHall
extends Node3D
## O SALÃO DO CASTELO (Fase 26.10): a passagem entre as quatro torres, agora com teto,
## paredes, lareira e tochas. O caminho atravessa por dentro, da vila à trilha, e os dois
## portais ficam sempre abertos. De um lado fica a ESTANTE DO CASTELO (LibraryShelf), com os
## jogos da conta que não têm casa; do outro, a lareira.
##
## Este nó fica no lugar do castelo: +Z é a frente (a vila), +X é a parede da estante.
## Quem constrói é o VillageCastle. Quem diz os jogos é a Village, com set_games(): o salão
## não sabe por que um jogo está aqui.
##
## O que se vê de fora (as paredes dos portais, o telhado) vai para o lote da vila. O que só
## se vê de dentro tem um lote próprio, que de longe não se desenha.

## As paredes do salão: a face de dentro da parede da estante e da lareira (x), e a de fora
## das paredes dos portais (z). O teto fica embaixo dos arcos do castelo (m).
const WALL_X: float = 4.6
const FRONT_Z: float = 5.7
const BACK_Z: float = -6.5
const CEILING: float = 10.0
## Da face de fora à de dentro da parede de um portal (m).
const GATE_DEPTH: float = 0.7
## O portal: metade da largura e a altura. O miolo de VillageRoute.FREE_HALF de cada lado do
## caminho tem de caber aqui com o corpo do jogador.
const GATE_HALF: float = 3.4
const GATE_TOP: float = 4.85
## O meio do salão (z) e o comprimento por dentro.
const MIDDLE_Z: float = (FRONT_Z + BACK_Z) / 2.0
const LENGTH: float = FRONT_Z - BACK_Z - 2.0 * GATE_DEPTH
## A face das peças do kit sai isto da linha da parede (m), já na escala do castelo.
const FACE: float = VillageHouse.WALL_FACE * VillageCastle.STONE_SCALE
## O chão de pedra fica acima do caminho de fora, sem degrau que se note.
const FLOOR_TOP: float = 0.05

## Os pilares de madeira: a distância até o meio do salão (z).
const POSTS: Array[float] = [-4.95, -2.9, 2.9, 4.95]
const TORCH_HEIGHT: float = 2.55
const TORCH_ENERGY: float = 3.0
const TORCH_RANGE: float = 9.0
const HEARTH_ENERGY: float = 4.5
const HEARTH_RANGE: float = 12.0
const FIRE_COLOR: Color = Color(1.0, 0.68, 0.40)
## De longe, a luz do salão se apaga e o miolo não se desenha (m).
const FADE_BEGIN: float = 60.0
const FADE_LENGTH: float = 20.0
const INSIDE_RANGE: float = 110.0
## Quanto a luz do fogo balança.
const FLICKER: float = 0.16
## A luz que sobra num canto sem tocha. Ela troca a do céu, que acenderia o salão como se não
## houvesse teto. É fria (26.14): a sombra azulada separa a pedra, a madeira e o tapete, que
## na luz do fogo eram um laranja só.
const AMBIENT_COLOR: Color = Color(0.50, 0.62, 0.86)
const AMBIENT_ENERGY: float = 0.34

const WOOD_TINT: Color = Color(0.42, 0.28, 0.18)
const PANEL_TINT: Color = Color(0.24, 0.16, 0.11)
const FLOOR_TINT: Color = Color(0.62, 0.57, 0.52)
const HEARTH_TINT: Color = Color(0.60, 0.55, 0.50)
const SOOT_COLOR: Color = Color(0.035, 0.03, 0.028)
## A cor do tapete é a do bairro, escurecida como a dos estandartes.
const RUG_DARKNESS: float = 0.32
## O tom das cópias de dentro: o alfa zero diz à peça do kit que aqui não cai neve.
const NO_SNOW: Color = Color(1.0, 1.0, 1.0, 0.0)

## A luz da estante: quase branca, para a capa pronta ter a cor dela no meio do fogo, e o
## brilho próprio das capas prontas.
const SHELF_LIGHT: Color = Color(1.0, 0.93, 0.84)
const SHELF_ENERGY: float = 1.5
const SHELF_COVER_GLOW: float = 0.32

const SHELF_TITLE: String = "ESTANTE DO CASTELO"
const SHELF_EMPTY: String = "Por enquanto, todos os seus RPGs têm casa na vila"
## A caixa da neve sobe isto acima do teto: com pouca folga, um floco passa entre dois
## quadros (o mesmo da casa, Home.RAIN_ROOF_RISE).
const SNOW_ROOF_RISE: float = 3.0

## Os amigos ficam dos dois lados da estante: a que distância do meio dela e da parede, e o
## passo entre dois (m).
const FRIEND_SIDE: float = 3.0
const FRIEND_FROM_WALL: float = 0.95
const FRIEND_STEP: float = 1.15
const FRIENDS_PER_ROW: int = 4

const CRACKLE_SOUND: AudioStream = preload("res://assets/generated/fire_crackle.wav")

var _village: Village
var _level: String = "alta"
var _batch: VillageKit.Batch = VillageKit.Batch.new()
var _shelf: LibraryShelf
var _games: Array[SteamGame] = []
var _ids: Dictionary[int, bool] = {}
var _friends: Array[FriendNpc] = []
var _fires: Array[OmniLight3D] = []
var _energies: PackedFloat32Array = PackedFloat32Array()
var _flames: Array[Transform3D] = []


func setup(village: Village, place: Transform3D, level: String) -> void:
	name = "Hall"
	transform = place
	_village = village
	_level = level


func steps() -> Array[Callable]:
	return [_build_gate_walls, _build_side_walls, _build_roof, _build_floor, _build_hearth, _build_torches,
			_build_inside, _build_air, _build_shelf]


func _ready() -> void:
	GameLauncher.session_ended.connect(_on_session_ended)
	FriendsService.friends_changed.connect(_update_friends)


## A luz do fogo balança. São poucas luzes, e de longe elas já estão apagadas.
func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for i: int in _fires.size():
		var wave := sin(now * 7.1 + i * 2.3) * 0.5 + sin(now * 12.7 + i * 4.1) * 0.3 + sin(now * 3.3 + i) * 0.2
		_fires[i].light_energy = _energies[i] * (1.0 + FLICKER * wave)


# --- Os jogos ------------------------------------------------------------------

## Os jogos sem casa, de agora. A estante e os amigos se refazem.
func set_games(games: Array[SteamGame]) -> void:
	_games = games
	_ids.clear()
	for game: SteamGame in games:
		_ids[game.app_id] = true
	if _shelf != null:
		_shelf.refresh()
	_update_friends()


func has_game(app_id: int) -> bool:
	return _ids.has(app_id)


func get_games() -> Array[SteamGame]:
	return _games


func get_shelf() -> LibraryShelf:
	return _shelf


func _build_shelf() -> void:
	_shelf = LibraryShelf.new()
	_shelf.name = "CastleShelf"
	_shelf.game_source = get_games
	_shelf.installable = true
	_shelf.has_filter = false  # aqui só há um bairro
	_shelf.title = SHELF_TITLE
	_shelf.empty_text = SHELF_EMPTY
	_shelf.showcase_color = SHELF_LIGHT
	_shelf.showcase_energy = SHELF_ENERGY
	_shelf.cover_glow = SHELF_COVER_GLOW
	_shelf.frame_material = CityDecor.pbr_material("Wood049", 0.9, WOOD_TINT)
	_shelf.panel_material = CityDecor.pbr_material("Wood049", 0.9, PANEL_TINT)
	_shelf.transform = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(WALL_X, FLOOR_TOP, MIDDLE_Z))
	add_child(_shelf)
	# As duas luzes de vitrine também se apagam de longe, como as outras da vila.
	for light: OmniLight3D in _shelf.find_children("*", "OmniLight3D", true, false):
		_fade(light)
	_update_friends()


## Um jogo da estante aberto POR FORA do hub fechou: o jogador volta para a frente dela. É o
## mesmo critério da porta (GamePortal): quem está em casa não é puxado para a rua. O que foi
## aberto pela estante, ela mesma resolve.
func _on_session_ended(app_id: int, source: Node, _success: bool, _message: String) -> void:
	if source != null or _shelf == null or not has_game(app_id):
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player != null and not player.is_indoors():
		_shelf.show_game(app_id)
		player.teleport_to(_shelf.get_return_transform())


## Quem está jogando um jogo da estante aparece ao lado dela, com o nome do jogo.
func _update_friends() -> void:
	for npc: FriendNpc in _friends:
		npc.queue_free()
	_friends.clear()
	if _shelf == null:
		return
	for friend: SteamFriend in FriendsService.get_online_friends():
		if friend.game_id <= 0 or not has_game(friend.game_id):
			continue
		var npc := FriendNpc.new()
		npc.friend = friend
		npc.transform = _shelf.transform * Transform3D(Basis.IDENTITY, _friend_slot(_friends.size()))
		add_child(npc)
		_friends.append(npc)


## Um de cada lado, e depois para fora; a estante fica livre. Cheio, abre outra fileira.
func _friend_slot(index: int) -> Vector3:
	var in_row := index % FRIENDS_PER_ROW
	var side := 1.0 if in_row % 2 == 0 else -1.0
	return Vector3(side * (FRIEND_SIDE + floorf(in_row / 2.0) * FRIEND_STEP), 0.0,
			FRIEND_FROM_WALL + floorf(index / float(FRIENDS_PER_ROW)) * FRIEND_STEP)


# --- A construção --------------------------------------------------------------

func _at(x: float, y: float, z: float, turn: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))


## O mesmo lugar, para quem é da vila (os lotes e os corpos dela).
func _out(x: float, y: float, z: float, turn: float = 0.0) -> Transform3D:
	return transform * _at(x, y, z, turn)


## Uma caixa de dentro: sem neve em cima.
func _box(center: Vector3, size: Vector3, material: Material) -> void:
	_batch.add_mesh(Village.cube(material), Transform3D(Basis.from_scale(size), center))


func _wood() -> Material:
	return CityDecor.pbr_material("Wood049", 0.9, WOOD_TINT)


func _solid(center: Vector3, size: Vector3) -> void:
	_village.add_solid(_out(center.x, center.y, center.z), size)


## As paredes dos dois portais: de fora, a fachada continua até o chão; de dentro, a pedra do
## salão. As janelas de cima acendem com as da vila.
func _build_gate_walls() -> void:
	var module := VillageCastle.MODULE
	var stone := VillageCastle.STONE_SCALE
	var side_width := module * 1.5 - GATE_HALF
	for end: float in [1.0, -1.0]:
		var outer := FRONT_Z if end > 0.0 else BACK_Z
		var inner := outer - end * GATE_DEPTH
		var turn := 0.0 if end > 0.0 else PI
		var middle := (outer + inner) / 2.0
		for i: int in 3:
			_village.add_window(_out((i - 1) * module, VillageCastle.FLOOR, outer, turn).scaled_local(Vector3.ONE * stone))
			_batch.add(&"Wall_UnevenBrick_Straight", _at((i - 1) * module, VillageCastle.FLOOR, inner, turn + PI)
					.scaled_local(Vector3.ONE * stone), NO_SNOW)
		for side: float in [-1.0, 1.0]:
			var x := side * (GATE_HALF + side_width / 2.0)
			var narrow := Vector3(side_width / VillageKit.MODULE, stone, stone)
			_village.batch().add(&"Wall_UnevenBrick_Straight", _out(x, 0.0, outer, turn).scaled_local(narrow))
			_batch.add(&"Wall_UnevenBrick_Straight", _at(x, 0.0, inner, turn + PI).scaled_local(narrow), NO_SNOW)
			_solid(Vector3(x, GATE_TOP / 2.0, middle), Vector3(side_width, GATE_TOP, GATE_DEPTH + FACE * 2.0))
			# O batente, e a mão-francesa que sobe dele até a verga.
			_village.add_block(_out(side * (GATE_HALF + 0.24), GATE_TOP / 2.0, middle), Vector3(0.48, GATE_TOP, GATE_DEPTH + 0.5), _wood())
		_village.add_block(_out(0.0, GATE_TOP + 0.3, middle), Vector3(GATE_HALF * 2.0 + 1.6, 0.6, GATE_DEPTH + 0.6), _wood())
		_solid(Vector3(0.0, (GATE_TOP + CEILING) / 2.0, middle), Vector3(module * 3.0, CEILING - GATE_TOP, GATE_DEPTH + FACE * 2.0))


## As duas paredes compridas, na frente das torres, e o vão entre elas, fechado por fora.
func _build_side_walls() -> void:
	var step := LENGTH / 3.0
	var stone := VillageCastle.STONE_SCALE
	for side: float in [-1.0, 1.0]:
		for i: int in 3:
			for level: int in 2:
				_batch.add(&"Wall_UnevenBrick_Straight", _at(side * (WALL_X + FACE), level * VillageCastle.FLOOR,
						MIDDLE_Z + (i - 1) * step, -side * PI / 2.0).scaled_local(Vector3(step / VillageKit.MODULE, stone, stone)), NO_SNOW)
		_solid(Vector3(side * (WALL_X + 0.5), CEILING / 2.0, MIDDLE_Z), Vector3(1.0, CEILING, FRONT_Z - BACK_Z))
		for level: int in 2:
			_village.batch().add(&"Wall_UnevenBrick_Straight", _out(side * (WALL_X + 1.4), level * VillageCastle.FLOOR,
					MIDDLE_Z, side * PI / 2.0).scaled_local(Vector3.ONE * stone))


## O teto de tábuas com as vigas e, em cima dele, a laje entre os dois arcos, com a neve.
func _build_roof() -> void:
	var tile := VillageCastle.MODULE
	var rows := 4
	var row := (FRONT_Z - BACK_Z) / rows
	for i: int in 3:
		for j: int in rows:
			_batch.add(&"Floor_WoodDark", _at((i - 1) * tile, CEILING, BACK_Z + (j + 0.5) * row)
					.scaled_local(Vector3(tile / VillageKit.MODULE, 1.0, row / VillageKit.MODULE)), NO_SNOW)
	for post: float in POSTS:
		var z := MIDDLE_Z + post
		_box(Vector3(0.0, CEILING - 0.3, z), Vector3(WALL_X * 2.0, 0.5, 0.4), _wood())
		for side: float in [-1.0, 1.0]:
			_box(Vector3(side * (WALL_X - 0.16), CEILING / 2.0, z), Vector3(0.36, CEILING, 0.4), _wood())
			_solid(Vector3(side * (WALL_X - 0.16), CEILING / 2.0, z), Vector3(0.36, CEILING, 0.4))
			_batch.add(&"Prop_Support", _at(side * (WALL_X - 0.2), CEILING - 0.5 - 2.92 * 1.5, z, -side * PI / 2.0)
					.scaled_local(Vector3.ONE * 1.5), NO_SNOW)
	var from := VillageCastle.ARCHES[1].x + VillageCastle.ARCH_DEPTH
	var to := VillageCastle.ARCHES[0].x - VillageCastle.ARCH_DEPTH
	_village.add_block(_out(0.0, CEILING + 0.25, (from + to) / 2.0), Vector3(WALL_X * 2.0 + 1.6, 0.4, to - from + 0.6))
	_solid(Vector3(0.0, CEILING + 0.25, MIDDLE_Z), Vector3(WALL_X * 2.0 + 2.0, 0.5, FRONT_Z - BACK_Z))


## O chão de pedra, com o tapete no caminho. O corpo dele não tem marca de passo: pisa-se em
## pedra, e não na neve de baixo.
func _build_floor() -> void:
	var length := FRONT_Z - BACK_Z + 0.6
	_box(Vector3(0.0, FLOOR_TOP - 0.1, MIDDLE_Z), Vector3(WALL_X * 2.0 + 0.8, 0.2, length),
			CityDecor.pbr_material("PavingStones070", 2.2, FLOOR_TINT))
	_solid(Vector3(0.0, FLOOR_TOP - 0.5, MIDDLE_Z), Vector3(WALL_X * 2.0 + 0.8, 1.0, length))
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = GameCategories.get_category_color(_village.category_id) * RUG_DARKNESS
	cloth.albedo_color.a = 1.0
	cloth.roughness = 1.0
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.50, 0.37, 0.16)
	trim.roughness = 0.9
	_box(Vector3(0.0, FLOOR_TOP + 0.006, MIDDLE_Z), Vector3(2.5, 0.012, LENGTH - 0.6), trim)
	_box(Vector3(0.0, FLOOR_TOP + 0.010, MIDDLE_Z), Vector3(2.26, 0.012, LENGTH - 0.84), cloth)


## A lareira, de frente para a estante, com a fogueira da trilha dentro, sempre acesa.
func _build_hearth() -> void:
	const DEPTH: float = 1.15
	const HALF: float = 1.75
	const OPENING: float = 1.15
	const TOP: float = 2.0
	var stone := CityDecor.pbr_material("PavingStones070", 1.6, HEARTH_TINT)
	var soot := StandardMaterial3D.new()
	soot.albedo_color = SOOT_COLOR
	soot.roughness = 1.0
	var x := -WALL_X + DEPTH / 2.0
	for side: float in [-1.0, 1.0]:
		_box(Vector3(x, TOP / 2.0, MIDDLE_Z + side * (HALF + OPENING) / 2.0), Vector3(DEPTH, TOP, HALF - OPENING), stone)
	_box(Vector3(x, TOP + 0.35, MIDDLE_Z), Vector3(DEPTH, 0.7, HALF * 2.0), stone)
	_box(Vector3(x + 0.06, TOP + 0.78, MIDDLE_Z), Vector3(DEPTH + 0.16, 0.16, HALF * 2.0 + 0.3), _wood())
	_box(Vector3(-WALL_X + 0.04, TOP / 2.0, MIDDLE_Z), Vector3(0.08, TOP, OPENING * 2.0), soot)
	_box(Vector3(x, 0.08, MIDDLE_Z), Vector3(DEPTH, 0.16, OPENING * 2.0), soot)
	# A chaminé afina em dois degraus até o teto.
	_box(Vector3(-WALL_X + 0.42, 4.1, MIDDLE_Z), Vector3(0.84, 2.5, 2.6), stone)
	_box(Vector3(-WALL_X + 0.32, (5.3 + CEILING) / 2.0, MIDDLE_Z), Vector3(0.64, CEILING - 5.3, 1.9), stone)
	_solid(Vector3(x, CEILING / 2.0, MIDDLE_Z), Vector3(DEPTH, CEILING, HALF * 2.0))

	var fire := Campfire.new()
	fire.transform = _at(x, 0.16, MIDDLE_Z).scaled_local(Vector3.ONE * 1.05)
	add_child(fire)
	fire.build(TrailModels.vertex_tinted("Rock058", 1.1, Color("6E6862")), FADE_BEGIN, FADE_LENGTH)
	fire.remove_from_group("city_night")  # esta não espera a noite
	fire.set_night(1.0)
	fire.light.shadow_enabled = false
	fire.light.omni_range = HEARTH_RANGE
	# Na frente da boca, e não dentro dela: a pedra em volta não faz sombra. Mais perto, ela
	# estoura num ponto da quina.
	fire.light.global_position = to_global(Vector3(x + 1.9, 1.4, MIDDLE_Z))
	_add_fire(fire.light, HEARTH_ENERGY)
	var crackle := AmbientEmitter.new()
	crackle.name = "Crackle"
	crackle.loop_stream = CRACKLE_SOUND
	crackle.unit_size = 2.5
	crackle.max_distance = 16.0
	crackle.position = Vector3(x, 0.6, MIDDLE_Z)
	add_child(crackle)


## Quatro tochas nos pilares do meio. Na Leve, duas delas só brilham.
func _build_torches() -> void:
	var iron := VillageKit.iron_material()
	for side: float in [-1.0, 1.0]:
		for i: int in 2:
			var z := MIDDLE_Z + POSTS[1 + i]
			var x := side * (WALL_X - 0.62)
			_box(Vector3(side * (WALL_X - 0.46), TORCH_HEIGHT - 0.28, z), Vector3(0.34, 0.05, 0.05), iron)
			_box(Vector3(x, TORCH_HEIGHT - 0.27, z), Vector3(0.09, 0.62, 0.09), _wood())
			_box(Vector3(x, TORCH_HEIGHT + 0.05, z), Vector3(0.17, 0.10, 0.17), iron)
			_flames.append(_at(x, TORCH_HEIGHT + 0.02, z, i * 1.3).scaled_local(Vector3(0.42, 0.62, 0.42)))
			if _level == "leve" and (side > 0.0) == (i == 0):
				continue
			var light := OmniLight3D.new()
			light.light_color = FIRE_COLOR
			light.omni_range = TORCH_RANGE
			light.omni_attenuation = 1.2
			light.position = Vector3(x - side * 0.25, TORCH_HEIGHT + 0.45, z)
			add_child(light)
			_add_fire(light, TORCH_ENERGY)


func _add_fire(light: OmniLight3D, energy: float) -> void:
	_fade(light)
	light.light_energy = energy
	_fires.append(light)
	_energies.append(energy)


func _fade(light: OmniLight3D) -> void:
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = FADE_BEGIN
	light.distance_fade_length = FADE_LENGTH


## Vira nós o que só se vê de dentro: um por malha, sem sombra (o telhado já a faz).
func _build_inside() -> void:
	var nodes := _batch.build(self, 0.0)
	var flame := ShaderMaterial.new()
	flame.shader = Campfire.FLAME_SHADER
	var torches := VillageKit.Batch.new()
	for spot: Transform3D in _flames:
		torches.add_mesh(flame_mesh(), spot)
	for node: MultiMeshInstance3D in torches.build(self, 0.0):
		node.material_override = flame
		nodes.append(node)
	for node: MultiMeshInstance3D in nodes:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = INSIDE_RANGE


## A chama de uma tocha (e a do farol): dois planos em cruz de 1 m, cada um com o seu desenho
## (UV2.x).
static func flame_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for plane: int in 2:
		var across := Vector3.RIGHT.rotated(Vector3.UP, plane * PI / 2.0) * 0.5
		for corner: Vector2 in [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(0, 0)]:
			tool.set_uv(corner)
			tool.set_uv2(Vector2(plane * 0.37, 0.0))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(across * (corner.x * 2.0 - 1.0) + Vector3.UP * (1.0 - corner.y))
	return tool.commit()


## O que faz disto um lugar de dentro: a luz ambiente é a do fogo, e não a do céu, e a neve
## que cai morre no telhado.
func _build_air() -> void:
	var probe := ReflectionProbe.new()
	probe.name = "HallProbe"
	probe.size = Vector3(WALL_X * 2.0 + 0.6, CEILING + 0.4, FRONT_Z - BACK_Z)
	probe.position = Vector3(0.0, CEILING / 2.0, MIDDLE_Z)
	probe.interior = true
	probe.blend_distance = 0.0
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = AMBIENT_COLOR
	probe.ambient_color_energy = AMBIENT_ENERGY
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.cull_mask = 0  # só a luz ambiente: desenhar a vila seis vezes não serviria para nada
	add_child(probe)

	var roof := GPUParticlesCollisionBox3D.new()
	roof.name = "SnowRoof"
	roof.size = Vector3(WALL_X * 2.0 + 1.0, CEILING + SNOW_ROOF_RISE + 0.5, FRONT_Z - BACK_Z)
	roof.position = Vector3(0.0, (CEILING + SNOW_ROOF_RISE - 0.5) / 2.0, MIDDLE_Z)
	add_child(roof)
