class_name PlazaStops
extends RefCounted
## AS PARADAS DA PRAÇA (Fase 27.4): oito, em volta da fonte, viradas para ela. Só contas, nenhum
## nó: é o segundo FriendPlace do hub, e o de quem não tem outro lugar. A 28.8 as troca pelas do
## centro, com os bancos e a beira da fonte.
##
## Os amigos param na beira da fonte e andam em volta, por fora de quem está parado:
##
##   0 a 3,1 m    a fonte
##   3,8 m        quem está parado
##   4,8 a 7,2 m  a volta, com duas mãos (CenterPlan.LOOP_RADIUS)
##   8 m ou mais  os bancos, as árvores, os lampiões e a saída da estação Central

const COUNT: int = 8
const RADIUS: float = 3.8
## O meio da volta, e quanto há de livre para cada lado dele (m): com você parado bem no meio dela,
## ainda se passa pelos dois lados.
const WALK_RADIUS: float = CenterPlan.LOOP_RADIUS
const WALK_HALF: float = CenterPlan.LOOP_HALF
## A fonte é redonda, e o FriendPlace só conhece retângulos: tantos quadrados girados, com a metade
## do lado nesta fração do raio.
const ROUND_BLOCKS: int = 4
const ROUND_SHARE: float = 0.76


static func publish() -> FriendPlace:
	var place := FriendPlace.new()
	place.ground = CityDecor.PLAZA_TOP
	var half := CenterPlan.PLAZA_RADIUS
	place.areas = [Rect2(-half, -half, half * 2.0, half * 2.0)]
	place.half_width = WALK_HALF
	place.is_loop = true
	place.path = Curve3D.new()
	const SIDES: int = 48
	for i: int in SIDES + 1:
		place.path.add_point(_around(TAU * i / SIDES, WALK_RADIUS))
	place.reach = Vector2(0.0, place.path.get_baked_length())
	for i: int in ROUND_BLOCKS:
		place.blocks.append([Transform3D(Basis(Vector3.UP, i * PI / 2.0 / ROUND_BLOCKS), Vector3.ZERO),
				Vector2.ONE * CenterPlan.FOUNTAIN_RADIUS * ROUND_SHARE])
	for i: int in COUNT:
		# O primeiro fica de frente para quem nasce na praça, e os outros se alternam dos dois lados.
		var step := (i + 1) / 2 * (1 if i % 2 == 1 else -1)
		var angle := (step + 0.5) * TAU / COUNT
		var spot := Transform3D(Basis(Vector3.UP, -angle), _around(angle, RADIUS) + Vector3.UP * place.ground)
		place.stops.append(FriendPlace.Stop.create(FriendPlace.Kind.STAND, spot, [Transform3D.IDENTITY]))
	return place


## Um ponto da roda, a partir do norte.
static func _around(angle: float, radius: float) -> Vector3:
	return Vector3(sin(angle) * radius, 0.0, -cos(angle) * radius)
