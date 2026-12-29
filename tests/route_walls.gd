extends RefCounted
## Confere uma rota no chão contra o mundo de verdade (Fase 26.9): o corpo do jogador
## anda por ela inteira, ponto a ponto, e não só a chegada é olhada. Serve ao
## check_search (cidade pequena, com a cabana) e ao check_city_map (200 jogos).

## O corpo que anda (o raio do jogador, menos um dedo) e a altura do meio dele (m).
const BODY_RADIUS: float = 0.35
const BODY_HEIGHT: float = 1.4
const BODY_MIDDLE: float = 0.95
## O começo e o fim ficam encostados em alguma coisa (a porta, a parede atrás de quem
## está parado): não contam (m).
const ENDS: float = 1.0
## O caminho certo passa pelo fio do VillagePlan; esta é a folga (m).
const PATH_TOLERANCE: float = 1.0
## O vão do portão da vila, entre as duas torres (m).
const GATE_OPENING: float = 8.4


## Em que a rota bate, um texto por coisa (vazio = passa livre).
static func hits(world: World3D, points: PackedVector3Array) -> Array[String]:
	var body := CylinderShape3D.new()
	body.radius = BODY_RADIUS
	body.height = BODY_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = 1
	var found: Array[String] = []
	var total := length(points)
	var along := 0.0
	for i: int in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var segment := a.distance_to(b)
		var from := clampf((ENDS - along) / maxf(segment, 0.001), 0.0, 1.0)
		var to := clampf((total - ENDS - along) / maxf(segment, 0.001), 0.0, 1.0)
		along += segment
		if segment < 0.001 or from >= to:
			continue
		query.transform.origin = a.lerp(b, from) + Vector3.UP * BODY_MIDDLE
		query.motion = a.lerp(b, to) - a.lerp(b, from)
		var free: float = world.direct_space_state.cast_motion(query)[1]
		if free < 1.0:
			query.transform.origin += query.motion * free
			query.motion = Vector3.ZERO
			for hit: Dictionary in world.direct_space_state.intersect_shape(query, 1):
				var node := hit["collider"] as Node
				found.append("%s/%s em %v" % [node.get_parent().name, node.name, query.transform.origin.snapped(Vector3.ONE * 0.1)])
	return found


static func length(points: PackedVector3Array) -> float:
	var total := 0.0
	for i: int in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	return total


## A rota cruza a frente da vila só pelo portão, e só uma vez? (Ao lado dela é campo, 28.3.)
static func crosses_gate_once(points: PackedVector3Array, plan: VillagePlan) -> bool:
	var wall := plan.gate.place.origin.z
	var crossings := 0
	for i: int in points.size() - 1:
		if (points[i].z < wall) != (points[i + 1].z < wall):
			var share := inverse_lerp(points[i].z, points[i + 1].z, wall)
			var aside := absf(lerpf(points[i].x, points[i + 1].x, share))
			if aside > plan.area.end.x:
				continue
			crossings += 1
			if aside > GATE_OPENING / 2.0:
				return false
	return crossings == 1


## Dentro da vila, até sair para a porta, a rota anda no meio do caminho? Devolve a
## parte da rota da vila (0 a 1) que fica nele.
static func share_on_path(points: PackedVector3Array, plan: VillagePlan) -> float:
	var on_path := 0.0
	var total := 0.0
	for i: int in points.size() - 1:
		var middle := (points[i] + points[i + 1]) / 2.0
		if not plan.area.has_point(Vector2(middle.x, middle.z)):
			continue
		var segment := points[i].distance_to(points[i + 1])
		total += segment
		if plan.distance_to_path(Vector2(middle.x, middle.z)) < PATH_TOLERANCE:
			on_path += segment
	return on_path / maxf(total, 0.001)
