class_name CityLayout
extends RefCounted
## Matemática da grade de ruas da cidade: só contas, nenhum nó.
##
## A cidade é uma grade de QUARTEIRÕES separados por RUAS. Cada quarteirão tem
## 2x2 TERRENOS. O quarteirão do meio, (0, 0), é a praça.
##
##   Vista de cima (norte = -Z, para cima; leste = +X, para a direita):
##
##          rua          rua
##     +---------+  +---------+
##     | [0] [1] |  |         |     [0] e [1]: porta virada para o NORTE
##     | [2] [3] |  |  praça  |     [2] e [3]: porta virada para o SUL
##     +---------+  +---------+
##          rua          rua
##
## Quem mora em cada quarteirão é conta do SectorLayout.

const LOT_SIZE: float = 14.0
const STREET_WIDTH: float = 10.0
const BLOCK_SIZE: float = LOT_SIZE * 2.0
## Distância entre os centros de dois quarteirões vizinhos.
const BLOCK_PITCH: float = BLOCK_SIZE + STREET_WIDTH
const LOTS_PER_BLOCK: int = 4


## Em que anel fica um quarteirão (a praça é o anel 0).
static func ring_of(cell: Vector2i) -> int:
	return maxi(absi(cell.x), absi(cell.y))


## Centro de um quarteirão, no chão.
static func block_center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * BLOCK_PITCH, 0.0, cell.y * BLOCK_PITCH)


## Posição e direção de um terreno (0 a 3). A "frente" (+Z local) do transform
## aponta para a rua onde fica a porta.
static func lot_transform(cell: Vector2i, lot_index: int) -> Transform3D:
	var offset_x := -LOT_SIZE / 2.0 if lot_index % 2 == 0 else LOT_SIZE / 2.0
	var north_row := lot_index < 2
	var offset_z := -LOT_SIZE / 2.0 if north_row else LOT_SIZE / 2.0
	# Fileira norte: gira 180° para a porta (+Z local) apontar para o norte (-Z).
	var basis := Basis(Vector3.UP, PI) if north_row else Basis.IDENTITY
	return Transform3D(basis, block_center(cell) + Vector3(offset_x, 0.0, offset_z))


## Terrenos de um quarteirão, começando pelos que olham para o centro da
## cidade (assim os primeiros jogos ficam de frente para a praça).
static func lots_facing_center_first(cell: Vector2i) -> Array[int]:
	var lots: Array[int] = [0, 1, 2, 3]
	lots.sort_custom(func(a: int, b: int) -> bool:
		return _door_distance(cell, a) < _door_distance(cell, b) - 0.01)
	return lots


## Metade do tamanho do mapa (do centro até a borda), para caber os quarteirões.
static func half_extent(cells: Array[Vector2i]) -> float:
	var ring := 0
	for cell in cells:
		ring = maxi(ring, ring_of(cell))
	return ring * BLOCK_PITCH + BLOCK_SIZE / 2.0 + STREET_WIDTH


## Ângulo a partir do norte, no sentido horário (de 0 a 2π), de um ponto da
## grade (aceita meio-termos, como o ponto entre duas células).
static func clockwise_angle(p: Vector2) -> float:
	return fposmod(atan2(p.x, -p.y), TAU)


static func _door_distance(cell: Vector2i, lot_index: int) -> float:
	var lot := lot_transform(cell, lot_index)
	var door := lot.origin + lot.basis.z * (LOT_SIZE / 2.0)
	return Vector2(door.x, door.z).length()
