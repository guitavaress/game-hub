extends RefCounted
## A conferência de um FriendPlace contra o MUNDO MONTADO, pela colisão e não pelo plano (27.4).
## Dividida por check_friend_places (a vila sozinha) e check_friend_places_city (a cidade). As
## funções devolvem o que está errado; lista vazia = tudo certo.

const KINDS: Array[String] = ["banco", "vista", "dupla", "em pé"]
## De quanto em quanto se confere a caminhada (m), e a folga entre dois que se cruzam (m).
const STEP: float = 0.4
const CROSSING: float = 2.0 * FriendPlace.BODY - 0.01
## O corpo de quem anda passa a isto, ou mais, do meio do corpo de quem está parado (m).
const PASSING: float = 0.6


## O que há de sólido no lugar de um corpo em pé neste ponto ("" = nada).
static func solid_at(world: World3D, point: Vector3, radius: float = FriendPlace.BODY) -> String:
	var body := CylinderShape3D.new()
	body.radius = radius
	body.height = 1.4
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = 1
	query.transform.origin = Vector3(point.x, point.y + 0.3 + 0.7, point.z)
	var hits := world.direct_space_state.intersect_shape(query, 1)
	return "" if hits.is_empty() else "%s/%s" % [hits[0]["collider"].get_parent().name, hits[0]["collider"].name]


static func label(place: FriendPlace, index: int) -> String:
	return "%s %d" % [KINDS[place.stops[index].kind], index]


## Todo lugar de toda parada: é deste lugar, está livre, com espaço até as outras pessoas.
static func bad_stops(world: World3D, place: FriendPlace) -> Array[String]:
	var wrong: Array[String] = []
	var people: Array[Array] = []
	for i: int in place.stops.size():
		var stop := place.stops[i]
		for spot: Transform3D in stop.spots:
			people.append([spot.origin, i])
		for entry: Vector3 in stop.entries:
			var hit := solid_at(world, entry)
			if hit != "":
				wrong.append("%s dentro de %s" % [label(place, i), hit])
			if not place.holds(entry) or not place.is_open(entry):
				wrong.append("%s sem caminho" % label(place, i))
	for a: Array in people:
		for b: Array in people:
			if a[1] < b[1] and a[0].distance_to(b[0]) < 1.4:
				wrong.append("%s a %.2f m de %s" % [label(place, a[1]), a[0].distance_to(b[0]), label(place, b[1])])
	return wrong


## A pé de um ponto ao outro, ida e volta, cada um na sua mão: chega, não atravessa nada, não
## pula, e os dois passam um pelo outro sem se tocar, sempre à direita.
static func bad_walk(world: World3D, place: FriendPlace, from: Vector3, to: Vector3, what: String) -> Array[String]:
	var go := place.route(from, to)
	var back := place.route(to, from)
	if go == null or back == null:
		return [what + ": sem rota"]
	if absf(go.length - back.length) > 0.01:
		return [what + ": a volta tem outro comprimento"]
	if go.at(0.0).origin.distance_to(from) > 0.06 or go.at(go.length).origin.distance_to(to) > 0.06:
		return [what + ": não começa ou não acaba no ponto pedido"]
	var people: Array[Vector3] = []
	for stop: FriendPlace.Stop in place.stops:
		for spot: Transform3D in stop.spots:
			if minf(spot.origin.distance_to(from), spot.origin.distance_to(to)) > 1.3:
				people.append(spot.origin)
	var last := go.at(0.0).origin
	var walked := 0.0
	while walked <= go.length:
		var mine := go.at(walked)
		var spot := mine.origin
		var other := back.at(go.length - walked).origin
		for body: Vector3 in ([spot, other] as Array[Vector3]):
			var hit := solid_at(world, body)
			if hit != "":
				return ["%s: aos %.1f m, dentro de %s" % [what, walked, hit]]
			for person: Vector3 in people:
				if body.distance_to(person) < PASSING:
					return ["%s: aos %.1f de %.1f m, a %.2f m de quem está parado" % [what, walked, go.length, body.distance_to(person)]]
		if spot.distance_to(last) > STEP * 2.2:
			return ["%s: pula %.2f m aos %.1f m" % [what, spot.distance_to(last), walked]]
		if walked > 1.0 and walked < go.length - 1.0:
			if spot.distance_to(other) < CROSSING:
				return ["%s: aos %.1f m os dois se tocam (%.2f m)" % [what, walked, spot.distance_to(other)]]
			if mine.basis.z.cross(Vector3.UP).dot(spot - other) < CROSSING * 0.9:
				return ["%s: aos %.1f m, fora da mão direita" % [what, walked]]
		last = spot
		walked += STEP
	return []


## De cada parada a algumas outras, perto e longe.
static func bad_walks(world: World3D, place: FriendPlace, hops: Array[int]) -> Array[String]:
	var wrong: Array[String] = []
	var spots: Array[Array] = []
	for i: int in place.stops.size():
		for entry: Vector3 in place.stops[i].entries:
			spots.append([entry, i])
	for i: int in spots.size():
		for hop: int in hops:
			var j := (i + hop) % spots.size()
			if spots[j][1] != spots[i][1]:
				wrong.append_array(bad_walk(world, place, spots[i][0], spots[j][0],
						"%s → %s" % [label(place, spots[i][1]), label(place, spots[j][1])]))
	return wrong


## As paradas em texto: dois lugares iguais dão o mesmo.
static func print_of(place: FriendPlace) -> String:
	return "\n".join(place.stops.map(func(stop: FriendPlace.Stop) -> String: return "%d %s %s" % [stop.kind, stop.spots, stop.entries]))
