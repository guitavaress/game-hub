class_name PlazaStops
extends RefCounted
## AS PARADAS DA PRAÇA (Fase 27.4): oito, em volta do chafariz e da torre do relógio, viradas para
## eles. Só contas, nenhum nó: é o segundo FriendPlace do hub, e o de quem não tem outro lugar.
##
## Os amigos param na beira do chafariz e andam em volta, por fora de quem está parado:
##
##   0 a 2 m      o chafariz e a torre
##   3,4 m        quem está parado, entre os quatro holofotes da torre
##   3,8 a 6,2 m  a volta, com duas mãos
##   6,6 m        a saída da estação Central e, mais para fora, a torre da casa e as floreiras
##
## Por isso nada aqui depende do canto da torre da casa, que muda com o tema: a volta cabe por
## dentro de tudo o que a praça reserva (City._plaza_reserved).

const COUNT: int = 8
const RADIUS: float = 3.4
## O meio da volta, e quanto há de livre para cada lado dele (m): com você parado bem no meio dela,
## ainda se passa pelos dois lados.
const WALK_RADIUS: float = 5.0
const WALK_HALF: float = 1.2


static func publish() -> FriendPlace:
	var place := FriendPlace.new()
	place.ground = CityDecor.PLAZA_TOP
	var half := CityLayout.BLOCK_SIZE / 2.0
	place.areas = [Rect2(-half, -half, half * 2.0, half * 2.0)]
	place.half_width = WALK_HALF
	place.is_loop = true
	place.path = Curve3D.new()
	const SIDES: int = 48
	for i: int in SIDES + 1:
		place.path.add_point(_around(TAU * i / SIDES, WALK_RADIUS))
	place.reach = Vector2(0.0, place.path.get_baked_length())
	# O chafariz, com a torre no meio dele.
	place.blocks = [[Transform3D.IDENTITY, Vector2.ONE * 2.0]]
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
