class_name FriendSteps
extends RefCounted
## A CONTA DO PASSO (Fase 27.5): qual é o próximo passo de quem passeia, sem bater em ninguém.
## Só contas, nenhum nó: 10 minutos de passeio cabem em segundos de teste. Quem decide aonde cada
## um vai é outro (o FriendCrowd); aqui só se vai até lá: levantar do banco, andar, virar e sentar.
##
##   var steps := FriendSteps.new()
##   var walker := FriendSteps.Walker.new()
##   steps.put(walker, stop.spots[0], stop.seat, stop.entries[0])      # já está lá, sentado
##   steps.go(walker, route, other.spots[0], other.seat)               # levanta e vai
##   steps.around = [walker, ..., you, robot]                          # todos que ocupam lugar
##   steps.advance([walker, ...], delta)                               # muda spot, yaw e velocity
##
## NINGUÉM ATRAVESSA NINGUÉM. Um passo que chegaria perto demais de outro corpo não é dado
## (_may). Por isso a distância não depende das regras de baixo: elas só evitam a espera.
##
## QUEM CEDE:
##   - a equipe da luz (is_firm) não sabe desviar: todos saem da frente dela;
##   - quem vai atrás segue quem vai na frente;
##   - dois que se cruzam: passa o de número (rank) menor. O número é fixo. Se
##     os dois já estão colados e sem espaço, quem não tem a vez recua (_step_back);
##   - quem está parado no caminho (você, por exemplo) é contornado, por onde couber.
##
## NINGUÉM FICA PRESO. "stuck" conta há quanto tempo alguém quer andar e não sai de um círculo de
## 1 m. Ir e voltar no mesmo lugar também conta. É com ele que o FriendCrowd desiste do caminho.
##
## O COMPUTADOR LENTO: um quadro comprido é dividido em passos curtos (LONGEST), como na câmera.
## O COMPUTADOR RÁPIDO: olhar o caminho à frente é o que custa, e basta uma vez a cada LONGEST. O corpo
## anda em todo quadro, e em todo quadro vale a regra de cima (_may). Quem está longe da câmera (is_far)
## junta os quadros num passo só, até LONGEST: os outros o veem onde ele está de verdade.

## O que ele está fazendo. STILL = chegou (em pé ou sentado).
enum Act { STILL, RISING, WALKING, TURNING, SITTING }

## O maior passo de tempo (s), e o maior quadro que se conta (depois de um engasgo).
const LONGEST: float = 1.0 / 30.0
const LONGEST_FRAME: float = 1.0
## O passo de passeio (m/s), a arrancada, a freada (m/s²) e o passo de lado (m/s).
const PACE: float = 1.25
const PUSH: float = 1.6
const BRAKE: float = 2.2
const SIDE: float = 0.5
## Os meios de dois corpos nunca chegam mais perto que isto (m), e a folga pedida de longe.
const TOUCH: float = 0.64
const ROOM: float = 0.16
## A folga pedida de quem está parado: a rua pode não ter mais que isso. (A equipe da luz arranca
## de repente: dela, a folga é sempre a inteira.)
const STILL_ROOM: float = 0.05
## Quanto antes (m) ele para, se ainda precisa trocar de lado para passar.
const SWERVE: float = 0.5
## Quem está a até isto (m) conta, e a lista se refaz a cada tanto (s).
const NEAR: float = 6.0
const NEAR_EVERY: float = 0.2
## E a menos disto de altura (m).
const FLOOR: float = 2.0
## De quanto em quanto tempo (s) ele repensa por que lado passa.
const CHOOSE_EVERY: float = 0.1
## Até onde se olha à frente (m), de quanto em quanto.
const AHEAD: float = 3.2
const LOOK_STEP: float = 0.4
## A equipe da luz: por quantos segundos o caminho dela já é dela.
const FIRM_AHEAD: float = 2.0
## O giro do corpo: o mesmo de quem se vira para você (rad/s e rad/s²).
const TURN_SPEED: float = deg_to_rad(150.0)
const TURN_ACCEL: float = deg_to_rad(600.0)
## Mais torto que o segundo ângulo, ele se vira parado; até o primeiro, anda no passo inteiro.
const FACING: Vector2 = Vector2(deg_to_rad(35.0), deg_to_rad(95.0))
## O passo de costas até o banco e de volta dele (m/s), e a descida até o assento (m/s).
const BACK_PACE: float = 0.4
const SIT_PACE: Vector2 = Vector2(0.14, 0.5)
## O círculo de quem está preso (m).
const STUCK_ROOM: float = 1.0
## Preso há este tanto (s), ele recua até tantos metros, para abrir passagem ou trocar de lado. Quem tem
## a vez espera o dobro. O recuo cabe no círculo: a conta de quem está preso não recomeça.
const YIELD: float = 2.0
const RETREAT: float = 0.9


## QUEM OCUPA LUGAR: você, um robô, um amigo.
class Someone extends RefCounted:
	var spot: Vector3 = Vector3.ZERO
	var velocity: Vector3 = Vector3.ZERO
	## Quanto ele é mais largo que um amigo (m).
	var girth: float = 0.0
	## Não desvia de ninguém: os outros saem da frente.
	var is_firm: bool = false


## QUEM PASSEIA. Leia à vontade; escreva só "pace", "rank", "is_paused" e "is_far".
class Walker extends Someone:
	var yaw: float = 0.0
	## 0 = em pé, 1 = sentado; e a altura do assento (m).
	var seated: float = 0.0
	var seat: float = 0.0
	var act: Act = Act.STILL
	## Há quanto tempo (s) quer andar e não sai do lugar.
	var stuck: float = 0.0
	var pace: float = PACE
	var rank: int = 0
	## Esperando em pé, onde estiver. Ainda sai da frente da equipe da luz.
	var is_paused: bool = false
	## Longe da câmera: o passo dele pode juntar uns quadros. "owed" é o tempo (s) que ele ainda deve.
	var is_far: bool = false
	var owed: float = 0.0

	var _route: FriendPlace.Route
	var _walked: float = 0.0
	## Quanto ele anda à direita do meio, agora e aonde quer chegar (m).
	var _right: float = 0.0
	var _lane: float = FriendPlace.LANE
	var _choose_in: float = 0.0
	## A última olhada à frente: quando é a próxima (s), quantos metros estão livres e quem da equipe
	## da luz vem para cima dele.
	var _look_in: float = 0.0
	var _free: float = INF
	var _threat: Someone
	## Quanto ainda pode recuar desta vez (m).
	var _retreat: float = RETREAT
	var _speed: float = 0.0
	var _turn_speed: float = 0.0
	## A parada: o lugar, onde se chega a pé nela, a altura do assento e quanto já recuou (m).
	var _goal: Transform3D = Transform3D.IDENTITY
	var _entry: Vector3 = Vector3.ZERO
	var _back: float = 0.0
	## A parada de depois, enquanto ele ainda se levanta desta.
	var _next_goal: Transform3D = Transform3D.IDENTITY
	var _next_seat: float = 0.0
	var _anchor: Vector3 = Vector3.ZERO
	var _near: Array[Someone] = []

	## Quanto falta andar (m).
	func left() -> float:
		return _route.length - _walked if act == Act.WALKING else 0.0

	## A parada em que está, ou de onde ainda se levanta.
	func goal() -> Transform3D:
		return _goal

	func place() -> Transform3D:
		return Transform3D(Basis(Vector3.UP, yaw), spot)


## Todos que ocupam lugar agora, também os que passeiam.
var around: Array[Someone] = []
var _near_in: float = 0.0


# --- O que se pede ---------------------------------------------------------------

## Já está lá, de vez. "entry" é onde se fica em pé na frente do banco.
func put(walker: Walker, goal: Transform3D, seat: float = 0.0, entry: Vector3 = goal.origin) -> void:
	walker._goal = goal
	walker._entry = entry
	walker.seat = seat
	walker._back = entry.distance_to(goal.origin)
	walker.spot = goal.origin
	walker.yaw = AvatarMotion.yaw_of(goal.basis)
	walker.seated = 1.0 if seat > 0.0 else 0.0
	walker.velocity = Vector3.ZERO
	walker._speed = 0.0
	walker._turn_speed = 0.0
	_begin(walker, Act.STILL)


## Vai até "goal" por esta rota, que começa onde ele está (sentado: na frente do banco). Serve
## também no meio de outro caminho.
func go(walker: Walker, route: FriendPlace.Route, goal: Transform3D, seat: float = 0.0) -> void:
	walker._route = route
	walker._walked = 0.0
	walker._right = 0.0
	walker._lane = FriendPlace.LANE
	walker._choose_in = 0.0
	walker._retreat = 0.0
	walker._look_in = 0.0
	walker._next_goal = goal
	walker._next_seat = seat
	if walker._back > 0.0:
		_begin(walker, Act.RISING)
	elif walker.act != Act.WALKING:
		_begin(walker, Act.WALKING)


## Desistiu de se levantar: volta a sentar onde estava.
func sit_back(walker: Walker) -> void:
	_begin(walker, Act.SITTING)


## De onde sai a rota de quem está nesta parada.
func start_of(walker: Walker) -> Vector3:
	return walker._entry if walker._back > 0.0 else walker.spot


## Os primeiros passos desta rota estão livres? Quem já está colado nele não a fecha, se ela se
## afasta dele.
func is_open(walker: Walker, route: FriendPlace.Route) -> bool:
	var from := start_of(walker)
	for i: int in 5:
		var walked := i * LOOK_STEP
		var point := route.at(walked, minf(walked * 0.5, FriendPlace.LANE)).origin  # como o _walk abre
		for other: Someone in around:
			var away := _flat(point, other.spot)
			if other != walker and away < TOUCH + other.girth and away < _flat(from, other.spot) - 0.0001 \
					and _same_floor(point, other):
				return false
	return true


## Cabe um corpo aqui, sem encostar em ninguém ("but" não conta)? De quem vem andando, pede mais
## "passing" metros.
func is_clear(point: Vector3, but: Someone = null, passing: float = 0.0) -> bool:
	for other: Someone in around:
		var room := TOUCH + other.girth + (passing if other.velocity.length() > 0.1 else 0.0)
		if other != but and _flat(point, other.spot) < room and _same_floor(point, other):
			return false
	return true


## Alguém acabou de surgir: a lista de quem está perto de cada um se refaz já.
func look_again() -> void:
	_near_in = 0.0


# --- O tempo -----------------------------------------------------------------------

func advance(walkers: Array[Walker], delta: float) -> void:
	delta = minf(delta, LONGEST_FRAME)
	_near_in -= delta
	if _near_in <= 0.0:
		_near_in = NEAR_EVERY
		for walker: Walker in walkers:
			walker._near = around.filter(func(other: Someone) -> bool:
					return other != walker and walker.spot.distance_squared_to(other.spot) < NEAR * NEAR \
							and _same_floor(walker.spot, other))
	var parts := maxi(ceili(delta / LONGEST), 1)
	var part := delta / parts
	for i: int in parts:
		for walker: Walker in walkers:
			walker.owed += part
			if not walker.is_far or walker.owed + part > LONGEST:
				_step(walker, walker.owed)
				walker.owed = 0.0


func _begin(walker: Walker, act: Act) -> void:
	walker.act = act
	walker.stuck = 0.0
	walker._anchor = walker.spot


func _step(walker: Walker, delta: float) -> void:
	walker.velocity = Vector3.ZERO
	match walker.act:
		Act.STILL:
			return
		Act.RISING:
			_slide_back(walker, -delta)
			if walker._back <= 0.0:
				_begin(walker, Act.WALKING)
		Act.SITTING:
			_slide_back(walker, delta)
			if walker._back >= walker._entry.distance_to(walker._goal.origin):
				_begin(walker, Act.STILL)
		Act.TURNING:
			if _face(walker, AvatarMotion.yaw_of(walker._goal.basis), delta):
				_begin(walker, Act.SITTING if walker.seat > 0.0 else Act.STILL)
		Act.WALKING:
			_walk(walker, delta)
	if walker.is_paused or _flat(walker.spot, walker._anchor) > STUCK_ROOM:
		walker._anchor = walker.spot
		walker.stuck = 0.0
	else:
		walker.stuck += delta


## O BANCO. "_back" é quanto ele já recuou da frente do banco: primeiro um passo curto para trás,
## em pé, e depois a descida. Levantar é o mesmo caminho, ao contrário (delta negativo).
func _slide_back(walker: Walker, delta: float) -> void:
	var whole := walker._entry.distance_to(walker._goal.origin)
	var standing := maxf(whole - AvatarRest.SIT_BACK, 0.0)
	var pace := BACK_PACE
	if walker._back > standing or (delta > 0.0 and walker._back == standing):
		pace = lerpf(SIT_PACE.x, SIT_PACE.y, sin(PI * walker.seated))
	var back := walker._back + pace * delta
	if (back - standing) * (walker._back - standing) < 0.0:
		back = standing  # não passa de uma parte para a outra no meio do passo
	back = clampf(back, 0.0, whole)
	var to := walker._entry.lerp(walker._goal.origin, back / whole)
	if not _may(walker, to):
		return
	if back <= standing:
		walker.velocity = (to - walker.spot) / absf(delta)
	walker.spot = to
	walker._back = back
	walker.seated = clampf((back - standing) / (whole - standing), 0.0, 1.0)


# --- Andar ---------------------------------------------------------------------------

func _walk(walker: Walker, delta: float) -> void:
	var way := walker._route.at(walker._walked, walker._right).basis.z
	walker._choose_in -= delta
	walker._look_in -= delta
	if walker._look_in <= delta / 2.0:  # o quadro mais perto da hora
		walker._look_in = LONGEST
		walker._free = _choose_lane(walker)
		walker._threat = _threat(walker)
	var free := walker._free
	var threat := walker._threat
	if threat != null and (walker.is_paused or free < LOOK_STEP * 2.0
			or _flat(walker.spot, threat.spot) < TOUCH + threat.girth + ROOM * 2.0):
		walker._speed = 0.0
		_make_way(walker, threat, delta)
		if walker.velocity.dot(way) < -0.3:
			way = walker.velocity  # recuando, ele se vira para onde vai
		_face(walker, atan2(way.x, way.z), delta)
		return

	if _step_back(walker, delta):
		return

	# Quão depressa: para no fim da rota, antes de quem está na frente e enquanto se vira.
	var off := absf(wrapf(atan2(way.x, way.z) - walker.yaw, -PI, PI))
	var wanted := 0.0 if walker.is_paused else walker.pace * (1.0 - smoothstep(FACING.x, FACING.y, off))
	wanted = minf(wanted, sqrt(2.0 * BRAKE * maxf(walker.left(), 0.0)) + 0.05)
	# Quem ainda vai trocar de lado para antes: encostado em alguém, não haveria como passar por trás.
	var early := 0.05 + SWERVE * minf(_swerve_left(walker), 1.0)
	wanted = minf(wanted, sqrt(2.0 * BRAKE * maxf(free - early, 0.0)))
	walker._speed = move_toward(walker._speed, wanted, (PUSH if wanted > walker._speed else BRAKE * 1.5) * delta)
	var aside := walker._speed * 0.5
	if free < LOOK_STEP * 3.0 and not walker.is_paused:
		aside = maxf(aside, SIDE)
	var right := move_toward(walker._right, walker._lane, aside * delta)
	var walked := walker._walked + walker._speed * delta

	var before := walker.spot
	# Para a frente e para o lado; só para a frente; só para o lado.
	if not _try(walker, walked, right, delta) and (not _try(walker, walked, walker._right, delta) or walker.spot == before):
		_try(walker, walker._walked, right, delta)
	if walker.spot == before and not walker.is_paused:
		_get_loose(walker, delta)
	walker._free -= _flat(walker.spot, before)
	walker.velocity = (walker.spot - before) / delta
	# De frente para onde ele vai de verdade.
	var going := walker.velocity if walker.velocity.length() > 0.3 else way
	_face(walker, atan2(going.x, going.z), delta)
	if walker._walked >= walker._route.length - 0.01:
		walker._speed = 0.0
		walker._goal = walker._next_goal
		walker._entry = walker.spot
		walker.seat = walker._next_seat
		_begin(walker, Act.TURNING)


## Quanto (m) ainda falta para a mão que ele quer, até onde a rua deixa aqui.
static func _swerve_left(walker: Walker) -> float:
	var most := walker._route.side_at(walker._walked)
	return absf(clampf(walker._lane, -most, most) - clampf(walker._right, -most, most))


## Dá o passo, se couber.
func _try(walker: Walker, walked: float, right: float, delta: float) -> bool:
	var move := _reach(walker, walked, right, maxf(walker._speed, SIDE) * delta * 1.1)
	var to := walker._route.at(move.x, move.y).origin
	if not _may(walker, to):
		return false
	walker.spot = to
	walker._walked = move.x
	walker._right = move.y
	return true


## Até onde deste passo (quanto andou, quanto à direita) o corpo vai sem passar de "most" metros. Por
## fora de uma curva fechada ele anda muito mais do que a rota: aí avança menos nela.
static func _reach(walker: Walker, walked: float, right: float, most: float) -> Vector2:
	var move := Vector2(walked, right)
	for i: int in 6:
		var length := _flat(walker._route.at(move.x, move.y).origin, walker.spot)
		if length <= most:
			break
		move = Vector2(walker._walked, walker._right).lerp(move, most / length)
	return move


## DOIS CARA A CARA, ou um espremido contra quem está parado: sem espaço, nenhum passo para a frente
## resolve. Quem não tem a vez se vira e volta por onde veio. true = é o que ele está fazendo.
## Em 60 rodadas de 5 minutos na praça, os que precisaram sumir caíram de 36 para 4.
func _step_back(walker: Walker, delta: float) -> bool:
	if walker.is_paused or walker.stuck < YIELD:
		walker._retreat = RETREAT
	if walker._retreat <= 0.0 or walker.stuck < YIELD:
		return false
	if walker._retreat == RETREAT:  # ainda não saiu do lugar: só se houver alguém encostado
		var other := _nearest(walker)
		if other == null or _flat(walker.spot, other.spot) > TOUCH + other.girth + ROOM:
			return false
		if other is Walker and other.act == Act.WALKING and other.rank > walker.rank and walker.stuck < YIELD * 2.0:
			return false
	if walker._walked <= 0.1 or not _may(walker, walker._route.at(walker._walked - 0.1, walker._right).origin):
		walker._retreat = 0.0  # não há mais para onde voltar
		return false
	var back := -walker._route.at(walker._walked, walker._right).basis.z
	var off := absf(wrapf(atan2(back.x, back.z) - walker.yaw, -PI, PI))
	var step := SIDE * (1.0 - smoothstep(FACING.x, FACING.y, off)) * delta
	var before := walker.spot
	walker._speed = 0.0
	if _try(walker, walker._walked - step, walker._right, delta):
		walker._retreat -= step
	walker.velocity = (walker.spot - before) / delta
	_face(walker, atan2(back.x, back.z), delta)
	return true


func _nearest(walker: Walker) -> Someone:
	var nearest: Someone = null
	for other: Someone in walker._near:
		if nearest == null or _flat(walker.spot, other.spot) - other.girth < _flat(walker.spot, nearest.spot) - nearest.girth:
			nearest = other
	return nearest


## Nenhum passo coube, por causa de quem está mais perto. Se ele vai passar pelo lado em que já está,
## escorrega para longe do outro; se vai pelo lado oposto, precisa de espaço: um passo curto para trás.
func _get_loose(walker: Walker, delta: float) -> void:
	var tried := walker._speed > 0.0
	walker._speed = 0.0
	var nearest := _nearest(walker)
	if nearest == null:
		return
	var here := walker._route.at(walker._walked, 0.0)
	var to_right := here.basis.z.cross(Vector3.UP)
	var ahead := maxf((nearest.spot - walker.spot).dot(here.basis.z), 0.0)
	var there := walker._route.at(minf(walker._walked + ahead, walker._route.length), walker._lane).origin
	var side := (walker.spot - nearest.spot).dot(to_right)
	if side * (there - nearest.spot).dot(to_right) < 0.0 and walker._walked > 0.1:
		_try(walker, walker._walked - BACK_PACE * 0.6 * delta, walker._right, delta)
	elif tried:
		var most := walker._route.side_at(walker._walked)
		_try(walker, walker._walked, clampf(walker._right, -most, most) + (SIDE if side >= 0.0 else -SIDE) * delta, delta)


## A REGRA QUE NÃO SE QUEBRA: ninguém chega perto demais de ninguém. Quem já está perto (o outro
## é que veio) pode se afastar.
func _may(walker: Walker, to: Vector3) -> bool:
	for other: Someone in walker._near:
		var away := _flat(to, other.spot)
		if away < TOUCH + other.girth and away < _flat(walker.spot, other.spot):
			return false
	return true


## Gira aos poucos, com partida e chegada suaves. true = já está de frente.
func _face(walker: Walker, yaw: float, delta: float) -> bool:
	var left := wrapf(yaw - walker.yaw, -PI, PI)
	var wanted := signf(left) * minf(TURN_SPEED, sqrt(2.0 * TURN_ACCEL * absf(left)))
	walker._turn_speed = move_toward(walker._turn_speed, wanted, TURN_ACCEL * delta)
	var turn := walker._turn_speed * delta
	if absf(turn) >= absf(left) and turn * left >= 0.0:
		walker.yaw = wrapf(yaw, -PI, PI)
		walker._turn_speed = 0.0
		return true
	walker.yaw = wrapf(walker.yaw + turn, -PI, PI)
	return false


# --- Quem está na frente ---------------------------------------------------------------

## Escolhe por onde passar e devolve quantos metros estão livres por onde ele anda agora.
func _choose_lane(walker: Walker) -> float:
	if walker._near.is_empty():
		walker._lane = FriendPlace.LANE
		return INF
	var now := _free(walker, walker._right)
	if walker.is_paused or walker._choose_in > 0.0:
		return now
	walker._choose_in = CHOOSE_EVERY
	if _free(walker, FriendPlace.LANE) >= AHEAD and not _is_shut(walker, FriendPlace.LANE):
		walker._lane = FriendPlace.LANE
		return now
	var best := walker._lane
	var best_score := _score(walker, best) + 0.3  # só troca se valer a pena
	for lane: float in _ways_round(walker):
		var score := _score(walker, lane)
		if score > best_score:
			best = lane
			best_score = score
	walker._lane = best
	return now


## Bom: caminho livre, perto da mão direita, sem mudar de ideia nem ir para a contramão. O lado
## fechado por quem está parado não abre: melhor esperar a vez no outro.
func _score(walker: Walker, lane: float) -> float:
	return minf(_free(walker, lane), AHEAD) - 0.35 * absf(lane - FriendPlace.LANE) - 0.25 * absf(lane - walker._lane) \
			- (0.5 if lane < -0.3 else 0.0) - (3.0 if _is_shut(walker, lane) else 0.0)


## Há alguém parado logo à frente, e por esta mão não se passa por ele?
func _is_shut(walker: Walker, lane: float) -> bool:
	var way := walker._route.at(walker._walked, 0.0).basis.z
	for other: Someone in walker._near:
		var ahead := (other.spot - walker.spot).dot(way)
		if other.velocity.length() < 0.1 and ahead > 0.0 and ahead < AHEAD:
			var beside := walker._route.at(minf(walker._walked + ahead, walker._route.length), lane).origin
			if _flat(beside, other.spot) < TOUCH + other.girth + STILL_ROOM:
				return true
	return false


## Rente a cada um que está na frente, por um lado e pelo outro.
func _ways_round(walker: Walker) -> PackedFloat32Array:
	var lanes := PackedFloat32Array([FriendPlace.LANE])
	var way := walker._route.at(walker._walked, 0.0).basis.z
	for other: Someone in walker._near:
		var ahead := (other.spot - walker.spot).dot(way)
		if ahead < -0.5 or ahead > AHEAD + 0.5:
			continue
		var walked := clampf(walker._walked + ahead, 0.0, walker._route.length)
		var middle := walker._route.at(walked, 0.0)
		var side := (other.spot - middle.origin).dot(middle.basis.z.cross(Vector3.UP))
		var most := walker._route.side_at(walked)
		for by: float in [-1.0, 1.0]:
			lanes.append(clampf(side + by * (TOUCH + other.girth + ROOM + 0.06), -most, most))
	return lanes


## Quantos metros dá para andar nesta mão até alguém atrapalhar, contando para onde cada um vai.
func _free(walker: Walker, right: float) -> float:
	var before := INF
	for i: int in roundi(AHEAD / LOOK_STEP):
		var along := (i + 1) * LOOK_STEP
		if walker._walked + along - LOOK_STEP > walker._route.length:
			return INF
		var place := walker._route.at(minf(walker._walked + along, walker._route.length), right)
		var gap := INF
		for other: Someone in walker._near:
			if not _gives_way_to(other, walker, place.basis.z):
				gap = minf(gap, _gap_at(walker, place.origin, other, along / walker.pace))
		if gap < 0.0:
			# Entre a olhada de antes e esta: o ponto em que a folga acaba.
			var from := minf(before, 1.0)
			return along - LOOK_STEP + LOOK_STEP * clampf(from / (from - gap), 0.0, 1.0) if before > 0.0 else 0.0
		before = gap
	return INF


## A folga (m) entre este ponto e onde o outro vai estar daqui a "seconds". Quem já está colado e
## só se afasta não atrapalha.
func _gap_at(walker: Walker, point: Vector3, other: Someone, seconds: float) -> float:
	var room := TOUCH + other.girth + (ROOM if other.is_firm or other.velocity.length() > 0.1 else STILL_ROOM)
	var there := other.spot + other.velocity * seconds
	if other.is_firm:
		there = Geometry3D.get_closest_point_to_segment(point, other.spot + other.velocity * maxf(seconds - 0.7, 0.0),
				other.spot + other.velocity * (seconds + 1.5))
	var gap := _flat(point, there) - room
	if gap < 0.0 and _flat(point, there) >= _flat(walker.spot, there) - 0.02:
		return INF
	return gap


## Este outro é quem espera? Só entre dois que se cruzam andando: vale o número menor.
static func _gives_way_to(other: Someone, walker: Walker, way: Vector3) -> bool:
	if not other is Walker or (other as Walker).rank < walker.rank or other.velocity.length() < 0.2:
		return false
	return other.velocity.normalized().dot(way) < 0.5  # no mesmo sentido, quem vai atrás segue


## Quem da equipe da luz vem para cima dele (null = ninguém).
func _threat(walker: Walker) -> Someone:
	for other: Someone in walker._near:
		if other.is_firm and other.velocity.length() > 0.1 \
				and _off_line(walker.spot, other) < TOUCH + other.girth + ROOM \
				and (walker.spot - other.spot).dot(other.velocity) > 0.0:
			return other
	return null


## Quanto (m) este ponto fica fora do caminho dela.
static func _off_line(point: Vector3, other: Someone) -> float:
	return _flat(point, Geometry3D.get_closest_point_to_segment(point, other.spot, other.spot + other.velocity * FIRM_AHEAD))


## Quanto este ponto livra dela: sair do caminho vale mais; na beira da rua, sem mais lado, ir
## adiante dela também serve.
static func _safety(point: Vector3, threat: Someone) -> float:
	return _off_line(point, threat) + 0.3 * _flat(point, threat.spot)


## Sai da frente: para o lado, para a frente ou para trás, o que mais o livrar.
func _make_way(walker: Walker, threat: Someone, delta: float) -> void:
	var before := walker.spot
	var step := walker.pace * delta
	var best := Vector2.INF
	var most := _safety(walker.spot, threat) + 0.0001
	for move: Vector2 in [Vector2(0.0, step), Vector2(0.0, -step), Vector2(step, 0.0), Vector2(-step, 0.0)]:
		var reached := _reach(walker, clampf(walker._walked + move.x, 0.0, walker._route.length), walker._right + move.y, step)
		var to := walker._route.at(reached.x, reached.y).origin
		if _safety(to, threat) > most and _may(walker, to):
			most = _safety(to, threat)
			best = reached
	if best.is_finite():
		walker.spot = walker._route.at(best.x, best.y).origin
		walker._walked = best.x
		var most_right := walker._route.side_at(best.x)
		walker._right = clampf(best.y, -most_right, most_right)
	walker.velocity = (walker.spot - before) / delta


## Você em casa, no alto da torre, não atrapalha quem passa lá embaixo.
static func _same_floor(point: Vector3, other: Someone) -> bool:
	return absf(point.y - other.spot.y) < FLOOR


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
