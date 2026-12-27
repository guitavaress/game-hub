class_name VillageCastle
extends Node3D
## O CASTELO DA VILA por fora (Fase 26.5): quatro torres em volta da passagem por onde
## o caminho segue até a montanha, e a muralha que fecha a vila de lado a lado. A
## torre do fundo é a alta: ela se vê da praça.
##
## Quem constrói é a Village: o castelo só diz os passos (steps) e usa as peças dela.
##
## PROVISÓRIO, até o salão da 26.10: quem ficou sem casa tem uma porta aqui. As
## primeiras ficam encostadas na muralha, na frente e atrás; se ainda faltar, em
## fileiras na frente dela.

## As pedras do castelo são maiores que as das casas.
const STONE_SCALE: float = 1.7
const MODULE: float = VillageKit.MODULE * STONE_SCALE
const FLOOR: float = VillageKit.FLOOR_HEIGHT * STONE_SCALE
## As torres, no espaço do castelo (o +Z é a frente): x, z e andares.
const TOWERS: Array[Vector3] = [Vector3(-8.6, 4.0, 8), Vector3(8.6, 4.0, 6), Vector3(-9.0, -4.8, 5), Vector3(9.2, -4.8, 11)]
## A passagem entre as torres: onde ficam os dois arcos (z), em que andar eles
## começam e quantos andares têm.
const ARCHES: Array[Vector3] = [Vector3(4.0, 2, 2), Vector3(-4.8, 2, 1)]
const ARCH_DEPTH: float = 1.7
## A muralha: de onde sai, até a torre da ponta, e a altura em andares.
const WALL_FROM: float = 12.0
const WALL_FLOORS: int = 2
const END_TOWER_SCALE: float = 1.2
const END_TOWER_FLOORS: int = 4
const WALL_DEPTH: float = 1.1

const BANNER_SCALE: float = 2.6
const FIRE_ENERGY: float = 6.0
const FIRE_RANGE: float = 20.0

## As portas provisórias: a distância entre duas, entre duas fileiras, e de cinco em
## cinco um vão para passar (m).
const DOOR_STEP: float = 2.6
const DOOR_ROW: float = 8.0
const DOOR_BLOCK: int = 5
const DOOR_FROM: float = 15.5
const DOOR_TO: float = 57.0

var _village: Village
var _plan: VillagePlan
var _games: Array[SteamGame] = []
var _doors: Array[Transform3D] = []


## "games" são os jogos do disco que ficaram sem casa, do mais jogado para o menos.
func setup(village: Village, plan: VillagePlan, games: Array[SteamGame]) -> void:
	name = "Castle"
	_village = village
	_plan = plan
	_games = games
	village.reserve(plan.castle.place, VillagePlan.CASTLE_SIZE)
	village.reserve(plan.castle.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, TOWERS[0].y)),
			Vector2(Village.LIMIT_X * 2.0, WALL_DEPTH * 2.0 + 2.0))
	_doors = _door_spots(games.size())
	for door: Transform3D in _doors:
		village.reserve(door * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 3.0)), Vector2(DOOR_STEP, 8.0))


func steps() -> Array[Callable]:
	var result: Array[Callable] = [_build_towers, _build_arches, _build_wall.bind(-1.0), _build_wall.bind(1.0)]
	for i: int in _doors.size():
		result.append(_build_door.bind(i))
	return result


func _at(x: float, y: float, z: float, turn: float = 0.0) -> Transform3D:
	return _plan.castle.place * Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))


func _build_towers() -> void:
	var banners: Array[Transform3D] = []
	for tower: Vector3 in TOWERS:
		_village.add_tower(_at(tower.x, 0.0, tower.y), int(tower.z), STONE_SCALE)
	for i: int in 2:
		banners.append(_at(TOWERS[i].x, FLOOR * 3.0, TOWERS[i].y + MODULE + 0.2) * Transform3D(Basis.from_scale(Vector3.ONE * BANNER_SCALE), Vector3.ZERO))
		# O fogo ao pé do portão: um lampião grande em cima de uma coluna.
		var foot := _at(signf(TOWERS[i].x) * 4.2, 0.0, TOWERS[i].y + MODULE + 1.0)
		_village.add_block(foot * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.7, 0.0)), Vector3(0.8, 1.4, 0.8))
		_village.add_solid(foot * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.7, 0.0)), Vector3(0.8, 1.4, 0.8))
		_village.add_lantern(foot * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.75, 0.0)), FIRE_ENERGY, FIRE_RANGE, 3.0)
	_village.add_banners(banners, "CastleBanners")


## As paredes por cima da passagem, na frente e no fundo, com as ameias.
func _build_arches() -> void:
	for arch: Vector3 in ARCHES:
		var bottom := arch.y * FLOOR
		var top := bottom + arch.z * FLOOR
		for turn: float in [0.0, PI]:
			for i: int in 3:
				for level: int in int(arch.z):
					var module := _at(0.0, bottom + level * FLOOR, arch.x, turn) \
							* Transform3D(Basis.from_scale(Vector3.ONE * STONE_SCALE), Vector3((i - 1) * MODULE, 0.0, ARCH_DEPTH))
					if level == 1:
						_village.add_window(module)
					else:
						_village.batch().add(&"Wall_UnevenBrick_Straight", module)
		var span := Vector3(MODULE * 3.0, 0.4, ARCH_DEPTH * 2.0 + 0.6)
		_village.add_block(_at(0.0, bottom, arch.x), span, _village.wood())
		_village.add_block(_at(0.0, top, arch.x), span)
		_battlements(_at(0.0, top + 0.2, arch.x), MODULE * 3.0, ARCH_DEPTH + 0.05)


## A muralha de um lado, com a torre da ponta.
func _build_wall(side: float) -> void:
	var z: float = TOWERS[0].y
	var reach := Village.LIMIT_X - VillageKit.MODULE * END_TOWER_SCALE - WALL_FROM
	var modules := roundi(reach / MODULE)
	var step := reach / modules
	for turn: float in [0.0, PI]:
		for i: int in modules:
			for level: int in WALL_FLOORS:
				_village.batch().add(&"Wall_UnevenBrick_Straight", _at(side * (WALL_FROM + (i + 0.5) * step), level * FLOOR, z, turn)
						* Transform3D(Basis.from_scale(Vector3(step / VillageKit.MODULE, STONE_SCALE, STONE_SCALE)), Vector3(0.0, 0.0, WALL_DEPTH)))
	var middle := side * (WALL_FROM + reach / 2.0)
	var top := WALL_FLOORS * FLOOR
	for i: int in 2:
		_village.add_block(_at(middle + (i - 0.5) * reach / 2.0, top, z), Vector3(reach / 2.0, 0.3, WALL_DEPTH * 2.0 + 0.5))
	_battlements(_at(middle, top + 0.15, z), reach, WALL_DEPTH + 0.05)
	_village.add_solid(_at(middle, top / 2.0, z), Vector3(reach + 0.4, top, WALL_DEPTH * 2.0 + 0.2))
	_village.add_tower(_at(side * Village.LIMIT_X, 0.0, z), END_TOWER_FLOORS, END_TOWER_SCALE)


## Os dentes de pedra em cima de um muro de "length" m, nas duas faces dele.
func _battlements(middle: Transform3D, length: float, depth: float) -> void:
	var count := roundi(length / 2.1)
	for front: float in [-1.0, 1.0]:
		for i: int in count:
			_village.add_block(middle * Transform3D(Basis.IDENTITY,
					Vector3(((i + 0.5) / count - 0.5) * length, 0.6, front * depth)), Vector3(1.1, 1.2, 0.45))


# --- As portas provisórias ---------------------------------------------------

## Onde ficam as portas, da mais perto do caminho para a mais longe, um lado por vez.
func _door_spots(count: int) -> Array[Transform3D]:
	var spots: Array[Transform3D] = []
	var houses: Array[PackedVector2Array] = []
	for lot: VillagePlan.Lot in _plan.houses + _plan.back_houses:
		houses.append(lot.corners(1.0))
	var face := WALL_DEPTH + 0.2
	var rows: Array[Vector2] = [Vector2(TOWERS[0].y + face, 0.0), Vector2(TOWERS[0].y - face, PI)]
	var z: float = TOWERS[0].y + face + DOOR_ROW
	while z < _plan.area.size.y - VillagePlan.CASTLE_SIZE.y:
		rows.append(Vector2(z, 0.0))
		z += DOOR_ROW
	for row: Vector2 in rows:
		var index := 0
		var x := DOOR_FROM
		while x < DOOR_TO and spots.size() < count:
			for side: float in [1.0, -1.0]:
				var door := _at(side * x, 0.0, row.x, row.y)
				if spots.size() < count and _is_open(door, houses):
					spots.append(door)
			index += 1
			x += DOOR_STEP * (1.6 if index % DOOR_BLOCK == 0 else 1.0)
	if spots.size() < count:
		push_warning("VillageCastle: só couberam %d de %d portas" % [spots.size(), count])
	return spots


## A porta e a frente dela ficam livres das casas.
func _is_open(door: Transform3D, houses: Array[PackedVector2Array]) -> bool:
	var ground := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1.3, -0.5), Vector2(1.3, -0.5), Vector2(1.3, 5.0), Vector2(-1.3, 5.0)]:
		var world := door * Vector3(corner.x, 0.0, corner.y)
		ground.append(Vector2(world.x, world.z))
	return houses.all(func(house: PackedVector2Array) -> bool: return Geometry2D.intersect_polygons(ground, house).is_empty())


func _build_door(index: int) -> void:
	var door := WallDoor.new()
	door.name = "Building_%d" % _games[index].app_id
	door.game = _games[index]
	door.category_id = _village.category_id
	door.installable = true  # desinstalado, ele não abre: a porta pede a instalação
	door.batch = _village.batch()
	door.transform = _doors[index]
	add_child(door)


## Tira as portas dos jogos que "has_house" diz que ganharam casa: um jogo tem uma porta só. O
## vão na pedra fica, sem nome.
func remove_doors(has_house: Callable) -> void:
	for door: Node in get_children():
		if door is WallDoor and has_house.call((door as WallDoor).game.app_id):
			remove_child(door)
			door.queue_free()


## Uma porta de jogo num pedaço de muro, com o nome em cima.
class WallDoor extends PortalShell:
	const PLATE: Vector3 = Vector3(1.8, 0.5, 0.08)
	var batch: VillageKit.Batch

	func _ready() -> void:
		size = Vector3(VillageKit.MODULE, VillageKit.FLOOR_HEIGHT, 1.0)
		for piece: StringName in [&"Wall_UnevenBrick_Door_Round", &"DoorFrame_Round_Brick"]:
			batch.add(piece, transform)
		batch.add(&"Door_4_Round", transform * Transform3D(Basis.IDENTITY, Vector3(VillageHouse.DOOR_HINGE, 0.0, 0.0)))
		var plate := Transform3D(Basis.IDENTITY, Vector3(0.0, 2.85, 0.2))
		batch.add_mesh(Village.cube(CityDecor.pbr_material("Wood049", 0.9, VillageHouse.SIGN_WOOD_TINT)),
				transform * plate * Transform3D(Basis.from_scale(PLATE), Vector3.ZERO))
		var label := Label3D.new()
		label.text = game.name
		label.font = HubFonts.SIGN
		label.font_size = 48
		label.outline_size = 0
		label.double_sided = false
		label.modulate = VillageHouse.NAME_COLOR
		label.pixel_size = minf(0.005, (PLATE.x - 0.1) / maxf(HubFonts.SIGN.get_string_size(game.name,
				HORIZONTAL_ALIGNMENT_CENTER, -1, 48).x, 1.0))
		label.transform = plate * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, PLATE.z / 2.0 + 0.01))
		add_child(label)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(VillageKit.MODULE, VillageKit.FLOOR_HEIGHT, 0.4)
		shape.shape = box
		shape.position.y = VillageKit.FLOOR_HEIGHT / 2.0
		var body := StaticBody3D.new()
		body.add_child(shape)
		add_child(body)
		build_portal()

	func portal_position() -> Vector3:
		return Vector3(0.0, 0.0, VillageHouse.PORTAL_FROM_WALL)
