class_name VillageCastle
extends Node3D
## O CASTELO DA VILA por fora (Fase 26.5): quatro torres em volta da passagem por onde
## o caminho segue até a montanha, e a muralha que fecha a vila de lado a lado. A
## torre do fundo é a alta: ela se vê da praça. A passagem é o salão (VillageHall, 26.10),
## onde fica a estante com os jogos sem casa.
##
## Quem constrói é a Village: o castelo só diz os passos (steps) e usa as peças dela.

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

var _village: Village
var _plan: VillagePlan
var _hall: VillageHall


func setup(village: Village, plan: VillagePlan, level: String) -> void:
	name = "Castle"
	_village = village
	_plan = plan
	_hall = VillageHall.new()
	_hall.setup(village, plan.castle.place, level)
	add_child(_hall)
	village.reserve(plan.castle.place, VillagePlan.CASTLE_SIZE)
	village.reserve(plan.castle.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, TOWERS[0].y)),
			Vector2(Village.LIMIT_X * 2.0, WALL_DEPTH * 2.0 + 2.0))


func steps() -> Array[Callable]:
	var result: Array[Callable] = [_build_towers, _build_arches, _build_wall.bind(-1.0), _build_wall.bind(1.0)]
	return result + _hall.steps()


func get_hall() -> VillageHall:
	return _hall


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
