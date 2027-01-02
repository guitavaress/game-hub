class_name FriendPlace
extends RefCounted
## UM LUGAR POR ONDE OS AMIGOS PASSEIAM (Fase 27.4): onde se para e por onde se anda. São só
## contas, nenhum nó: depois de publicado, o passeio inteiro cabe num teste sem cidade.
##
## O LUGAR PUBLICA, E QUEM CUIDA DOS AMIGOS DECIDE. Aqui não se sabe quem está em cada parada,
## nem se ela está ocupada. A vila (VillageStops) e o centro (CenterStops) são os dois primeiros;
## um lugar novo só preenche os dados da primeira parte.
##
## O que se pergunta a ele:
##   categories, capacity()     quem vem para cá, e quantos cabem;
##   stops                      as paradas (Stop), cada uma com os lugares dela;
##   route(de, até)             o caminho a pé entre dois pontos QUAISQUER do lugar: uma
##                              parada, uma porta, ou onde alguém ficou parado no meio da rua.
##                              O comprimento dele é a distância a pé. null = não dá para ir
##                              andando (outro lugar, ou atrás de uma casa);
##   spot_before(porta, 15.0)   onde alguém surge, a 15 m de uma porta pelo caminho;
##   holds(ponto)               o ponto é deste lugar?
##
## A MÃO DIREITA. A rota é o MEIO do caminho, com a largura livre em cada ponto. Quem anda usa
## route.at(metros), que já devolve o ponto na mão direita: a ida e a volta passam pelo mesmo
## meio, uma de cada lado, e duas pessoas nunca se encontram de frente.
##
## Uso:
##   var way := place.route(friend.position, stop.entries[0])
##   friend.transform = way.at(walked)            # walked vai de 0 a way.length
##   friend.transform = stop.spots[0]             # chegou: senta, ou só se vira

## BENCH = um banco; VIEW = de frente para o que há de bonito; PAIR = dois, um de frente para o
## outro; STAND = um só, em pé.
enum Kind { BENCH, VIEW, PAIR, STAND }

## Meia largura de um corpo (m).
const BODY: float = 0.35
## A que distância do meio do caminho se anda, onde há espaço (m). A equipe da luz passa a 2,3.
const LANE: float = 1.0
## Fora do caminho (indo até uma parada ou uma porta), o que há de livre para cada lado (m):
## cabem dois, um indo e outro voltando.
const LEG_ROOM: float = 0.75
## Quem entra no caminho vai na diagonal, este tanto para a frente (m).
const MERGE: float = 2.0
## Até onde se procura, ao longo do caminho, um jeito livre de sair dele (m).
const SIDESTEP: float = 8.0
## Duas paradas vizinhas: até esta distância se vai reto, sem passar pelo caminho (m).
const HOP: float = 4.0
## Um canto da rota a cada tanto, e um ponto dela, no máximo, a cada tanto (m).
const STEP: float = 1.0
const FINE: float = 0.4
## A folga pedida entre o corpo e uma parede, ou alguém parado (m).
const TOUCH: float = 0.02
const LEG_GAP: float = 0.12


## UMA PARADA. Os lugares têm a origem no chão e o +Z para onde a pessoa olha.
class Stop extends RefCounted:
	var kind: Kind = Kind.STAND
	## O meio da parada, no chão, e para onde ela dá.
	var place: Transform3D = Transform3D.IDENTITY
	## Onde cada pessoa fica. No banco, é a origem do corpo já sentado.
	var spots: Array[Transform3D] = []
	## Onde a rota até cada lugar acaba. No banco, é em pé na frente dele: dali a pessoa se vira
	## e recua até o lugar. Nas outras paradas, é o próprio lugar.
	var entries: PackedVector3Array = PackedVector3Array()
	## A altura do assento acima do chão (m). 0 = fica-se em pé.
	var seat: float = 0.0

	static func create(stop_kind: Kind, stop_place: Transform3D, offsets: Array[Transform3D]) -> Stop:
		var stop := Stop.new()
		stop.kind = stop_kind
		stop.place = stop_place
		for offset: Transform3D in offsets:
			stop.spots.append(stop_place * offset)
			stop.entries.append(stop.spots[-1].origin)
		return stop


## O CAMINHO ENTRE DOIS PONTOS. "points" é o meio dele, no chão, e "rooms" quanto há de livre
## para cada lado em cada ponto (m), já contando o corpo de quem anda.
class Route extends RefCounted:
	var points: PackedVector3Array = PackedVector3Array()
	var rooms: PackedFloat32Array = PackedFloat32Array()
	var length: float = 0.0
	## A quantos metros do começo fica cada ponto, e para onde o caminho vai nele.
	var _marks: PackedFloat32Array = PackedFloat32Array()
	var _headings: PackedVector3Array = PackedVector3Array()
	## 1 = reto; na curva fechada a mão direita se aproxima do meio, para o corpo não disparar por
	## fora dela.
	var _bends: PackedFloat32Array = PackedFloat32Array()

	func _init(middle: PackedVector3Array, free: PackedFloat32Array) -> void:
		points = middle
		rooms = free
		for i: int in points.size():
			if i > 0:
				length += points[i].distance_to(points[i - 1])
			_marks.append(length)
		# A direção é a de um metro para cada lado: quem anda faz a curva, em vez de virar de vez.
		for i: int in points.size():
			var before := maxi(i - 3, 0)
			var after := mini(i + 3, points.size() - 1)
			var way := points[after] - points[before]
			_headings.append(Vector3(way.x, 0.0, way.z).normalized())
			_bends.append(pow(way.length() / maxf(_marks[after] - _marks[before], 0.01), 2.0))

	## Onde está quem já andou "walked" metros, virado para a frente (+Z). "right" é quanto ele
	## anda à direita do meio (negativo = à esquerda, para desviar de alguém); o que não couber
	## na largura livre é cortado. Nas pontas ele converge para o ponto pedido.
	func at(walked: float, right: float = LANE) -> Transform3D:
		var i := _index_of(walked)
		var share := _share(i, walked)
		var heading := _headings[i].lerp(_headings[i + 1], share).normalized()
		var most := maxf(lerpf(rooms[i], rooms[i + 1], share) - BODY, 0.0)
		var spot := points[i].lerp(points[i + 1], share) + heading.cross(Vector3.UP) \
				* clampf(right * lerpf(_bends[i], _bends[i + 1], share), -most, most)
		return Transform3D(Basis(Vector3.UP, atan2(heading.x, heading.z)), spot)

	## Quanto há de livre para cada lado do meio, a "walked" metros do começo.
	func room_at(walked: float) -> float:
		var i := _index_of(walked)
		return lerpf(rooms[i], rooms[i + 1], _share(i, walked))

	## O maior "right" que ainda leva alguém mais para o lado aqui: a beira da largura livre.
	func side_at(walked: float) -> float:
		var i := _index_of(walked)
		return maxf(room_at(walked) - BODY, 0.0) / maxf(lerpf(_bends[i], _bends[i + 1], _share(i, walked)), 0.1)

	func _index_of(walked: float) -> int:
		return clampi(_marks.bsearch(walked) - 1, 0, points.size() - 2)

	func _share(i: int, walked: float) -> float:
		return clampf(inverse_lerp(_marks[i], _marks[i + 1], walked), 0.0, 1.0) if _marks[i + 1] > _marks[i] else 0.0


# --- O que o lugar preenche ----------------------------------------------------

## As categorias do hub (DistrictProfile.id) que trazem alguém para cá. Vazio = qualquer uma.
var categories: Array[String] = []
var stops: Array[Stop] = []
## Quantos amigos no máximo ficam neste lugar (0 = todos os lugares das paradas).
var limit: int = 0
## Onde se sai a pé deste lugar para um jogo de fora: exit_of(app_id: int) -> Vector3 (INF = não há).
var exit_of: Callable
## O meio do caminho, no chão, e de que metro a que metro dele se passeia.
var path: Curve3D
var reach: Vector2 = Vector2.ZERO
## O caminho dá a volta e termina onde começa? A rota vai pelo lado mais curto.
var is_loop: bool = false
## Quanto há de livre para cada lado do meio, no caminho todo (m).
var half_width: float = 3.0
## Os pedaços de chão (x, z) que são deste lugar.
var areas: Array[Rect2] = []
## O que ninguém atravessa: [o inverso do lugar, metade do tamanho (x, z)] de cada coisa.
var blocks: Array[Array] = []
## A altura do piso (m) e os pedaços em que ela é outra: [o inverso, a metade do tamanho, a altura].
var ground: float = 0.0
var floors: Array[Array] = []


# --- O que se pergunta a ele ---------------------------------------------------

func capacity() -> int:
	var count := 0
	for stop: Stop in stops:
		count += stop.spots.size()
	return mini(count, limit) if limit > 0 else count


## O ponto de saída a pé deste lugar para quem abriu um jogo de fora (Vector3.INF = não há).
func exit_for(app_id: int) -> Vector3:
	return exit_of.call(app_id) if exit_of.is_valid() else Vector3.INF


func holds(point: Vector3) -> bool:
	return areas.any(func(area: Rect2) -> bool: return area.has_point(Vector2(point.x, point.z)))


## Dá para chegar a pé neste ponto, vindo do caminho?
func is_open(point: Vector3) -> bool:
	return holds(point) and not _way_out(point).is_empty()


## O caminho a pé entre dois pontos do lugar (null = não há). A volta é a mesma linha da ida.
func route(from: Vector3, to: Vector3) -> Route:
	if not (holds(from) and holds(to)):
		return null
	var is_back: bool = to < from  # uma ordem qualquer, sempre a mesma
	var points := _middle(to, from) if is_back else _middle(from, to)
	if points.is_empty():
		return null
	if is_back:
		points.reverse()
	return _finish(points)


## Onde alguém surge para chegar andando a uma porta: a "meters" dela pelo caminho, já virado
## para lá e na mão direita. Vem do começo do caminho; se a porta fica perto demais dele, vem do
## outro lado.
func spot_before(door: Vector3, meters: float) -> Transform3D:
	var longest: Route = null
	for end: float in [reach.x, reach.y]:
		var way := route(_on_floor(path.sample_baked(end)), door)
		if way != null and (longest == null or (longest.length < meters and way.length > longest.length)):
			longest = way
	return longest.at(maxf(longest.length - meters, 0.0)) if longest != null else Transform3D(Basis.IDENTITY, door)


# --- A conta -------------------------------------------------------------------

## Os cantos da rota, de um ponto ao outro: sai da parada até a rua, entra nela na diagonal,
## segue pelo meio e sai do mesmo jeito. O "y" de cada canto é a largura livre nele (veja
## _finish). Vazio = um dos dois não chega à rua.
func _middle(from: Vector3, to: Vector3) -> PackedVector3Array:
	if _is_hop(from, to):
		return PackedVector3Array([_corner(from, LEG_ROOM), _corner(to, LEG_ROOM)])
	var start := _way_out(from)
	var finish := _way_out(to)
	if start.is_empty() or finish.is_empty():
		return PackedVector3Array()
	var at: float = start["along"]
	var ahead: float = float(finish["along"]) - at
	if is_loop:
		var around := reach.y - reach.x
		ahead = wrapf(ahead, -around / 2.0, around / 2.0)
	var points: PackedVector3Array = start["points"]
	var merge := minf(MERGE, absf(ahead) / 2.0) * signf(ahead)
	var length := ahead - merge * 2.0
	var steps := ceili(absf(length) / STEP)
	for i: int in steps + 1:
		points.append(_corner(_sample(at + merge + length * i / maxi(steps, 1)), half_width))
	var way_in: PackedVector3Array = finish["points"]
	way_in.reverse()
	points.append_array(way_in)
	return points


## Como se vai de um ponto até o caminho: os cantos, o próprio ponto primeiro, e em que metro do
## caminho se entra. Reto, se der; senão, um pouco para a frente ou para trás. {} = não dá.
func _way_out(point: Vector3) -> Dictionary:
	var nearest := clampf(path.get_closest_offset(Vector3(point.x, 0.0, point.z)), reach.x, reach.y)
	# Daqui para dentro, o caminho tem LEG_ROOM livre de cada lado.
	var inside := maxf(half_width - LEG_ROOM, 0.0)
	var start := _flat(point, _sample(nearest))
	if start <= inside:
		return {"points": PackedVector3Array([_corner(point, half_width - start)]), "along": nearest}
	var near := _in_the_way(point, SIDESTEP + start)
	for i: int in int(SIDESTEP / 0.5) * 2 + 1:
		var along := nearest + ceili(i / 2.0) * (0.5 if i % 2 == 1 else -0.5)
		if not is_loop and (along < reach.x or along > reach.y):
			continue
		var middle := _sample(along)
		var edge := middle + (point - middle) * inside / _flat(point, middle)
		if _is_clear(point, edge, near):
			return {"points": PackedVector3Array([_corner(point, LEG_ROOM), _corner(edge, LEG_ROOM)]), "along": along}
	return {}


## Os dois estão lado a lado, sem nada nem ninguém entre eles?
func _is_hop(from: Vector3, to: Vector3) -> bool:
	if _flat(from, to) > HOP:
		return false
	return _is_clear(from, to, _in_the_way(from, HOP, to)) and _is_clear(to, from, _in_the_way(to, HOP, from))


## Dá para ir reto de "from" a "to" com LEG_ROOM de cada lado? Junto de "from" basta caber o
## corpo: uma parada pode ficar encostada numa parede.
func _is_clear(from: Vector3, to: Vector3, near: Array[Array]) -> bool:
	var distance := _flat(from, to)
	var steps := maxi(ceili(distance / 0.25), 1)
	for i: int in steps + 1:
		var walked := distance * i / steps
		var spot := from.lerp(to, float(i) / steps)
		for block: Array in near:
			if _gap(block, spot) < minf(LEG_ROOM + LEG_GAP, BODY + TOUCH + walked):
				return false
	return true


## O que há de sólido, e de gente parada, a menos de "distance" de quem sai de "from".
func _in_the_way(from: Vector3, distance: float, to: Vector3 = from) -> Array[Array]:
	var near := blocks.filter(func(block: Array) -> bool: return _gap(block, from) < distance)
	for stop: Stop in stops:
		for spot: Vector3 in stop.entries:
			var away := _flat(spot, from)
			if away < distance and away > 0.1 and _flat(spot, to) > 0.1:
				near.append([Transform3D(Basis.IDENTITY, -spot), Vector2.ZERO])
	return near


## Arredonda as quinas, põe os pontos no piso e confere as pontas: nelas só cabe o corpo, e a mão
## direita começa e acaba no ponto pedido.
func _finish(corners: PackedVector3Array) -> Route:
	for pass_index: int in 2:
		var rounder := PackedVector3Array([corners[0]])
		for i: int in corners.size() - 1:
			if i > 0:
				rounder.append(corners[i].lerp(corners[i + 1], 0.25))
			if i < corners.size() - 2:
				rounder.append(corners[i].lerp(corners[i + 1], 0.75))
		rounder.append(corners[-1])
		corners = rounder
	var points := PackedVector3Array([_on_floor(corners[0])])
	var rooms := PackedFloat32Array([corners[0].y])
	var walked := PackedFloat32Array([0.0])
	for i: int in corners.size() - 1:
		var piece := _flat(corners[i], corners[i + 1])
		var parts := maxi(ceili(piece / FINE), 1)
		for part: int in parts:
			var corner := corners[i].lerp(corners[i + 1], (part + 1.0) / parts)
			points.append(_on_floor(corner))
			rooms.append(corner.y)
			walked.append(walked[-1] + piece / parts)
	for i: int in rooms.size():
		rooms[i] = minf(rooms[i], BODY + minf(walked[i], walked[-1] - walked[i]))
	return Route.new(points, rooms)


static func _corner(point: Vector3, room: float) -> Vector3:
	return Vector3(point.x, room, point.z)


func _sample(along: float) -> Vector3:
	if is_loop:
		along = reach.x + fposmod(along - reach.x, reach.y - reach.x)
	return path.sample_baked(clampf(along, reach.x, reach.y))


func _on_floor(point: Vector3) -> Vector3:
	for level: Array in floors:
		if _gap(level, point) <= 0.0:
			return Vector3(point.x, level[2], point.z)
	return Vector3(point.x, ground, point.z)


## Do ponto até a beira de um pedaço de chão (m). 0 = dentro dele.
static func _gap(block: Array, point: Vector3) -> float:
	var local: Vector3 = block[0] * point
	var half_size: Vector2 = block[1]
	return Vector2(maxf(absf(local.x) - half_size.x, 0.0), maxf(absf(local.z) - half_size.y, 0.0)).length()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
