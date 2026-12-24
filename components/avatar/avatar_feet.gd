class_name AvatarFeet
extends RefCounted
## OS PÉS NO CHÃO (Fase 24.8): onde cada pé fica no mundo. O AvatarLegs pergunta a cada
## quadro (aim) e dobra as pernas para lá; ninguém mais conhece esta peça.
##
## Um pé só tem dois estados:
##   - NO CHÃO: o lugar (spot), o giro (heading) e o chão (level e normal) ficam
##     guardados no mundo e não mudam até ele sair. O clipe só levanta o calcanhar ou a
##     ponta, em volta do ponto que toca. Por isso ele não escorrega nem afunda, em
##     qualquer taxa de quadros, e não custa nenhum raio. Se a perna não chega, o
##     calcanhar sobe mais um pouco, como o de gente, e só o resto abaixa o quadril;
##   - NO PASSO: ele sai devagar de onde estava, acompanha o clipe no meio do caminho e
##     acaba no lugar do pouso, que é previsto e fica decidido ANTES do fim (DECIDE). O
##     último trecho é só para baixo: a quina de um degrau não o arrasta nem o afunda.
## Andando, quem diz a hora de sair e de pisar é a fase do passo (o pé sai um pouco antes
## se a perna já não chega); parado, é um passinho com tempo próprio.
##
## O CHÃO vem de raios em três pontos da sola, e vale o mais alto. Além do que segura o
## jogador, os pés enxergam uma camada só deles (SURFACE_LAYER): o que se vê e não tem
## colisão, como a calçada e os degraus da cabana. Quem põe essa superfície é o mundo
## (make_surface); o jogador, o raio do olhar e o braço da câmera não a enxergam. E o
## contrário: a rampa invisível daqueles degraus segura o jogador, e os pés passam por
## ela (hide_from_feet).
##
## O DETALHE: isto liga nos corpos perto da câmera (no máximo MAX_BODIES) e desliga aos
## poucos nos outros, no ar e na cama. Desligado, o pé é o do clipe.

## A camada de física (1 a 32) da superfície só dos pés. O ÚNICO lugar com este número.
const SURFACE_LAYER: int = 5
const WORLD_MASK: int = 1
## O raio vai disto (m) acima até isto abaixo do chão do corpo.
const RAY_REACH: float = 0.55
## Um tampo do mundo (um banco, um canteiro) mais alto que isto (m) não é chão: o jogador
## não sobe nele, e o pé não pode subir sozinho.
const LEDGE: float = 0.25
## Um tampo é plano: a trilha (até 8,5°) sobe mais que isso à frente de quem corre, e é chão.
const FLAT: float = 0.999
## Mais inclinado que isto (o Y da normal), é parede: o pé fica reto.
const STEEP: float = 0.7

## O passinho: quanto dura (s), quanto sobe (m) e o desvio que o começa. O desvio é maior
## que o do pouso (SHIFTS): senão, parado num degrau, o pé daria passinhos sem fim.
## Este desvio e o RELEASE_DISTANCE são os da perna do Clássico: na curta, encolhem com o
## passo dela (AvatarMotion.step_scale), ou o pé ficaria preso onde ela já não alcança.
const STEP_SECONDS: float = 0.24
const STEP_HEIGHT: float = 0.07
const STEP_DISTANCE: float = 0.14
const STEP_TURN: float = deg_to_rad(28.0)
## Um pé mais longe que isto (m) do lugar dele, parado, não é um passo: volta já.
const LOST_DISTANCE: float = 0.9
## A trava solta com este desvio (m e rad): o pé dá o passo antes da hora.
const RELEASE_DISTANCE: float = 0.45
const RELEASE_TURN: float = 1.0
## O quanto (rad) o calcanhar sobe, a mais que no clipe, para a perna chegar.
const RAISE_MAX: float = deg_to_rad(50.0)
## E a que velocidade (rad/s) ele volta.
const RAISE_FALL: float = 5.0
## No fim do apoio, com o quadril tendo de descer mais que isto (m), o pé sai antes.
const SHORT_MAX: float = 0.03
## A folga mínima (m) do pé no ar.
const CLEARANCE: float = 0.025
## A parte do passo em que o lugar do pouso fica decidido.
const DECIDE: float = 0.8
## Num degrau, o pé procura lugar (m para a frente ou para trás).
const SHIFTS: Array[float] = [0.0, -0.04, 0.04, -0.08, 0.08, -0.12, 0.12]
## Duas alturas com menos que isto (m) de diferença são o mesmo chão.
const SAME_FLOOR: float = 0.04
## A folga (m) entre a ponta do pé e o degrau de cima.
const TOE_ROOM: float = 0.03
## O pé só larga e só alcança o lugar dele perto dele: o quanto (m) o corpo anda nessa
## ponta do passo. Mais que isto, correndo, a perna esticaria meio metro atrás do ponto.
const ENDS_DISTANCE: float = 0.25
const ENDS: Vector2 = Vector2(0.06, 0.45)
## A parte dessa ponta, no fim, em que o pé só desce.
const STRAIGHT_DOWN: float = 0.3
## Um passo com menos que isto pela frente não começa: o pé espera o próximo.
const LATE: float = 0.75
## O chão debaixo do pé que passa de uma quina desce no máximo a isto (m/s).
const FALL_SPEED: float = 2.5
## Do tornozelo ao fim do calcanhar (m).
const HEEL: float = 0.065
## Pontos da sola a menos disto (m) do mais baixo dividem o apoio.
const SHARE: float = 0.008

## Na dança (lift_floor): os lados (m) em que se mede o chão, e em quanto tempo (s) o corpo
## sobe até ele.
const LIFT_SIDE: float = 0.25
const LIFT_TIME: float = 0.1

## O detalhe: liga a menos de um (m da câmera) e desliga a mais do outro.
const NEAR: float = 13.0
const FAR: float = 15.0
const MAX_BODIES: int = 4
## Quem já está ligado conta como mais perto (para dois corpos não trocarem de vez), e quem
## está atrás da câmera, a mais disto (m), fica para depois de todos os outros.
const KEEP: float = 0.85
const BEHIND: float = 3.0
## Quanto (s) leva para ligar ou desligar; no ar, é mais rápido.
const FADE_SECONDS: float = 0.25
const AIR_FADE_SECONDS: float = 0.06


## O que se sabe de um pé.
class Foot:
	## A frente do pé no osso do pé.
	var front: Vector3
	## A sola no osso: o calcanhar (no pé), a base e a ponta dos dedos (no osso deles).
	var heel: Vector3
	var ball: Vector3
	var tip: Vector3
	## Os mesmos três pontos com o pé reto no chão, a partir do ponto debaixo do tornozelo.
	var flat: Array[Vector3] = []

	# --- No mundo ---
	var down: bool = true
	var spot: Vector3
	var heading: float
	var normal: Vector3 = Vector3.UP
	## A altura do chão debaixo do pé.
	var level: float
	# --- O passo ---
	## Quanto já foi (0 a 1), e se é a fase que manda (ou o tempo do passinho).
	var progress: float = 0.0
	var by_phase: bool = false
	## Quanto da volta faltava para pisar, no último quadro.
	var to_go: float = 0.0
	var from_spot: Vector3
	var from_heading: float
	var from_normal: Vector3
	var from_level: float
	var from_raise: float = 0.0
	var decided: bool = false
	var landing: Vector3
	var landing_heading: float
	var landing_normal: Vector3
	var landing_level: float

	# --- O pé do clipe neste quadro (_read_clip) ---
	var home: Vector3
	var home_heading: float
	## A pose do pé sem o giro, os pontos da sola a partir do tornozelo, e o tornozelo a
	## partir do lugar do pé (com o ponto mais baixo encostado no chão).
	var tilt: Basis
	var points: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var ankle: Vector3
	var height: float
	## A junta dos dedos a partir do tornozelo (como "points"), e os dedos no pé.
	var knuckle: Vector3
	var toes_in_foot: Transform3D

	## O quanto (rad) o calcanhar sobe a mais, e a coxa e o tamanho da perna no mundo.
	var raise: float = 0.0
	var hip: Vector3
	var reach: float
	## Os dedos, no espaço do corpo: eles ficam no chão quando o calcanhar sobe.
	var toes_pose: Transform3D
	## Quanto (m) este pé está mais alto, para não entrar no chão (keep_out).
	var lifted: float = 0.0
	## O pé e os dedos do clipe, sem a sola entrar no chão: é o que vale na dança.
	var plain: Transform3D
	var plain_toes: Transform3D


var body: AvatarBody
var motion: AvatarMotion
var feet: Array[Foot] = []
## Quanto (0 a 1) os pés obedecem ao chão, e não ao clipe.
var weight: float = 0.0
## Os raios do último quadro (para o teste e a medida).
var rays: int = 0
## Quantas vezes a trava soltou por a perna não chegar (idem).
var releases: int = 0

## Num gesto em que os pés são do clipe (a dança), o quanto (m) o chão que se vê está acima
## do chão do corpo: a calçada só existe para os pés (lift_floor).
var floor_lift: float = 0.0

var _fresh: bool = true
var _near: bool = false

static var _asking: Array[AvatarBody] = []
static var _ranked_at: int = -1


# --- Para o mundo ----------------------------------------------------------------------

## A marca de um corpo que os pés não enxergam.
const HIDDEN_META: StringName = &"hidden_from_feet"


static func surface_mask() -> int:
	return 1 << (SURFACE_LAYER - 1)


## Um corpo parado que só os pés enxergam. O mundo põe as formas nele.
static func make_surface(body_name: String = "FeetSurface") -> StaticBody3D:
	var surface := StaticBody3D.new()
	surface.name = body_name
	surface.collision_layer = surface_mask()
	surface.collision_mask = 0
	return surface


## Os pés passam por este corpo (uma rampa invisível por cima de degraus de verdade).
static func hide_from_feet(ramp: CollisionObject3D) -> void:
	ramp.set_meta(HIDDEN_META, true)


# --- Para o AvatarLegs -------------------------------------------------------------------

## "rests" é o descanso de cada pé no espaço do corpo: [o osso do pé, o dos dedos, a ponta].
func setup(owner_body: AvatarBody, its_motion: AvatarMotion, rests: Array[Array]) -> void:
	body = owner_body
	motion = its_motion
	feet.clear()
	for i in 2:
		var foot := Foot.new()
		var end: Transform3D = rests[i][0]
		var ball: Transform3D = rests[i][1]
		var tip: Transform3D = rests[i][2]
		foot.front = end.basis.inverse() * Vector3.BACK
		var spots: Array[Vector3] = [end.origin + Vector3.FORWARD * HEEL, ball.origin, tip.origin]
		for k in 3:
			spots[k].y = 0.0
			foot.flat.append(spots[k] - Vector3(end.origin.x, 0.0, end.origin.z))
		foot.heel = end.affine_inverse() * spots[0]
		foot.ball = ball.affine_inverse() * spots[1]
		foot.tip = ball.affine_inverse() * spots[2]
		feet.append(foot)


## Esquece onde os pés estavam: no próximo quadro, recomeçam no lugar do clipe.
func forget() -> void:
	_fresh = true


## O corpo saltou de lugar com tudo em volta (a sala mudou de endereço): os pés vão junto.
func carry(moved: Transform3D) -> void:
	var turn := AvatarMotion.yaw_of(moved.basis)
	for foot in feet:
		foot.level = (moved * Vector3(foot.spot.x, foot.level, foot.spot.z)).y
		foot.from_level = (moved * Vector3(foot.from_spot.x, foot.from_level, foot.from_spot.z)).y
		foot.landing_level = (moved * Vector3(foot.landing.x, foot.landing_level, foot.landing.z)).y
		foot.spot = moved * foot.spot
		foot.from_spot = moved * foot.from_spot
		foot.landing = moved * foot.landing
		foot.normal = moved.basis * foot.normal
		foot.from_normal = moved.basis * foot.from_normal
		foot.landing_normal = moved.basis * foot.landing_normal
		foot.heading += turn
		foot.from_heading += turn
		foot.landing_heading += turn


## Onde cada pé fica, no espaço do corpo. "homes" e "toes" são o pé e os dedos do clipe,
## já com o passo no tamanho e na direção certos; "hips" são as juntas das coxas, "reach" o
## tamanho da perna; "wanted" = a pose de agora aceita o chão. Os dedos de cada pé ficam em
## feet[i].toes_pose.
func aim(homes: Array[Transform3D], toes: Array[Transform3D], hips: Array[Vector3], reach: float,
		place: Transform3D, wanted: bool, delta: float) -> Array[Transform3D]:
	rays = 0
	var plain: Array[Transform3D] = []
	for i in 2:
		_read_clip(feet[i], homes[i], toes[i], place)
		feet[i].hip = place * hips[i]
		feet[i].reach = reach
		# O pé do clipe, sem a sola entrar no plano do corpo.
		plain.append(homes[i].translated(Vector3.UP * (floor_lift + maxf(0.0, -_lowest(feet[i], homes[i].origin.y)))))
		feet[i].plain = plain[i]
		feet[i].plain_toes = plain[i] * feet[i].toes_in_foot
		feet[i].toes_pose = feet[i].plain_toes
	var on := wanted and not motion.is_airborne() and _has_detail()
	if _fresh:
		weight = 1.0 if on else 0.0
	else:
		weight = move_toward(weight, 1.0 if on else 0.0, delta / (AIR_FADE_SECONDS if motion.is_airborne() else FADE_SECONDS))
	if weight <= 0.0:
		_fresh = true
		return plain
	if _fresh:
		_fresh = false
		_start(place)
	for i in 2:
		_choose(i, delta)
	var targets: Array[Transform3D] = []
	var to_body := place.affine_inverse()
	for i in 2:
		var foot := feet[i]
		if foot.down:
			foot.raise = maxf(_raise_for(i), foot.raise - RAISE_FALL * delta)
		var flat := to_body * (_plant(foot) if foot.down else _step(i, place, delta))
		var obeys := smoothstep(0.0, 1.0, weight)
		targets.append(plain[i].interpolate_with(_raised(foot, flat, to_body), obeys))
		foot.toes_pose = foot.toes_pose.interpolate_with(flat * foot.toes_in_foot, obeys)
	return targets


## Os pés vão pelo clipe ("share", de 0 a 1), e não pelo chão: mede em cima do que o corpo
## está, no meio e dos dois lados, e vale o mais alto. Longe da câmera não custa nada.
func lift_floor(place: Transform3D, share: float, delta: float) -> void:
	var goal := 0.0
	if share > 0.0 and _has_detail():
		for side: float in [0.0, LIFT_SIDE, -LIFT_SIDE]:
			goal = maxf(goal, _ground(place * Vector3(side, 0.0, 0.0), place.origin.y).y - place.origin.y)
	floor_lift = lerpf(floor_lift, goal, AvatarMotion.follow(delta, LIFT_TIME))


## Quanto (0 a 1) o quadril desce por este pé: tudo no chão, e aos poucos para o pouso. O
## que acabou de sair não conta: no ar é o pé que segue a perna. Arrancando, o quadril caía
## 11 cm num quadro atrás dele.
func grip(i: int) -> float:
	return 1.0 if feet[i].down else smoothstep(0.5, 1.0, feet[i].progress)


## Quanto (m) subir o pé que ficou em "pose" (no espaço do corpo) para a sola não entrar no
## chão de lá. Só mede no pé que vem do ar e que a perna puxou ("pulled"): no lugar dele, ele já
## está livre. Sobe na hora, e desce no máximo a FALL_SPEED, como quem passa de uma quina.
func keep_out(i: int, pose: Transform3D, pulled: bool, place: Transform3D, delta: float) -> float:
	var foot := feet[i]
	var inside := 0.0
	if pulled and (not foot.down or foot.lifted > 0.0):
		var toes := Transform3D(foot.toes_pose.basis, (pose * foot.toes_in_foot).origin)
		for spot: Vector3 in [pose * foot.heel, toes * foot.ball]:
			var at := place * spot
			inside = maxf(inside, _ground(at, place.origin.y).y - at.y)
	# Com a folga do pé no ar: rente ao degrau, ele rasparia.
	foot.lifted = maxf(inside + minf(inside, CLEARANCE), foot.lifted - FALL_SPEED * delta)
	return foot.lifted


## O maior desvio (m) entre um pé no chão e o lugar dele no clipe (para o teste).
func strain() -> float:
	var most := 0.0
	for foot in feet:
		if foot.down:
			most = maxf(most, _flat_distance(foot.spot, foot.home))
	return most


# --- O pé do clipe -----------------------------------------------------------------------

## Separa o pé do clipe em lugar, giro e o resto (o quanto ele se dobra).
func _read_clip(foot: Foot, home: Transform3D, toes: Transform3D, place: Transform3D) -> void:
	var front := home.basis * foot.front
	var heading := atan2(front.x, front.z)
	var straight := Basis(Vector3.UP, -heading)
	foot.tilt = straight * home.basis
	foot.points[0] = straight * (home * foot.heel - home.origin)
	foot.points[1] = straight * (toes * foot.ball - home.origin)
	foot.points[2] = straight * (toes * foot.tip - home.origin)
	foot.knuckle = straight * (toes.origin - home.origin)
	foot.toes_in_foot = home.affine_inverse() * toes
	var low := _lowest(foot, 0.0)
	# O tornozelo se acerta pelo ponto que toca: ele fica onde estaria com o pé reto.
	var shift := Vector3.ZERO
	var total := 0.0
	for k in 3:
		var share := maxf(0.0, 1.0 - (foot.points[k].y - low) / SHARE)
		shift += (foot.flat[k] - foot.points[k]) * share
		total += share
	foot.ankle = shift / total
	foot.ankle.y = -low
	foot.height = maxf(0.0, home.origin.y + low)
	foot.home = place * (home.origin - Basis(Vector3.UP, heading) * foot.ankle)
	foot.home_heading = heading + AvatarMotion.yaw_of(place.basis)


func _lowest(foot: Foot, above: float) -> float:
	return above + minf(foot.points[0].y, minf(foot.points[1].y, foot.points[2].y))


# --- Quando sair ---------------------------------------------------------------------------

## Recomeça: cada pé no lugar do clipe, com o chão de lá.
func _start(place: Transform3D) -> void:
	for i in 2:
		var foot := feet[i]
		foot.spot = foot.home
		foot.heading = foot.home_heading
		_stand(foot, foot.home, foot.home_heading, place.origin.y)
		foot.raise = 0.0
		foot.lifted = 0.0
		foot.down = motion.swing(i) < 0.0
		if not foot.down:
			_leave(i, true)
			foot.progress = motion.swing(i)


## O pé sai do chão agora?
func _choose(i: int, delta: float) -> void:
	var foot := feet[i]
	var swing := motion.swing(i)
	if not foot.down:
		_advance(i, delta)
		return
	var off := _flat_distance(foot.spot, foot.home)
	var crooked := absf(wrapf(foot.heading - foot.home_heading, -PI, PI))
	if motion.walking:
		# Correndo, os dois pés podem estar no ar; andando, um espera o outro.
		var alone := not feet[1 - i].down and motion.holds[i] > 0.5
		if (swing >= 0.0 and swing < LATE) or (swing > -0.5 and swing < 0.0 and not alone and _short(i) > SHORT_MAX):
			_leave(i, true)
		elif swing < 0.0 and (off > RELEASE_DISTANCE * motion.step_scale or crooked > RELEASE_TURN):
			releases += 1
			_leave(i, true)
		return
	if off > LOST_DISTANCE:
		_fresh = true
		return
	# Parado: um pé por vez, e primeiro o que está mais torto.
	var other := feet[1 - i]
	var most := STEP_DISTANCE * motion.step_scale
	if not other.down or (off < most and crooked < STEP_TURN):
		return
	var others := _flat_distance(other.spot, other.home) / most \
			+ absf(wrapf(other.heading - other.home_heading, -PI, PI)) / STEP_TURN
	if i == 1 or off / most + crooked / STEP_TURN >= others:
		_leave(i, false)


func _leave(i: int, by_phase: bool) -> void:
	var foot := feet[i]
	foot.to_go = motion.turns_to_land(i)
	foot.down = false
	foot.decided = false
	foot.by_phase = by_phase
	foot.progress = 0.0
	foot.from_spot = foot.spot
	foot.from_heading = foot.heading
	foot.from_normal = foot.normal
	foot.from_level = foot.level
	foot.from_raise = foot.raise


## Anda o passo. Pela fase, o que falta encolhe na mesma proporção do voo: o pé chega
## junto com o contato, mesmo tendo saído atrasado.
func _advance(i: int, delta: float) -> void:
	var foot := feet[i]
	if foot.by_phase and motion.walking:
		var to_go := motion.turns_to_land(i)
		if foot.progress >= 1.0 or to_go > foot.to_go + 0.2:
			foot.progress = 1.0  # a volta recomeçou: já pisou
		else:
			foot.progress = clampf(1.0 - (1.0 - foot.progress) * to_go / maxf(foot.to_go, 0.001), foot.progress, 1.0)
		foot.to_go = to_go
		return
	# Parou no meio do passo (ou é um passinho): acaba no tempo próprio.
	foot.by_phase = false
	foot.progress = minf(foot.progress + delta / STEP_SECONDS, 1.0)


# --- O pé no chão e o pé no passo -----------------------------------------------------------

## O pé no mundo, apoiado no lugar dele e "lift" m acima do chão.
func _plant(foot: Foot, lift: float = 0.0) -> Transform3D:
	var turn := _slope(foot.normal) * Basis(Vector3.UP, foot.heading)
	return Transform3D(turn * foot.tilt,
			Vector3(foot.spot.x, foot.level + lift, foot.spot.z) + turn * foot.ankle)


## Que parte do passo é a saída, e que parte é a chegada.
func _ends(foot: Foot, i: int) -> float:
	if not foot.by_phase or motion.cadence <= 0.0:
		return ENDS.y
	var travel := motion.travel().length() * (1.0 - motion.holds[i]) / motion.cadence
	return clampf(ENDS_DISTANCE / maxf(travel, 0.01), ENDS.x, ENDS.y)


## Quanto (m) o quadril teria de descer para a perna chegar a este tornozelo.
func _drop_for(foot: Foot, ankle: Vector3) -> float:
	var away := minf(_flat_distance(ankle, foot.hip), foot.reach)
	return foot.hip.y - ankle.y - sqrt(foot.reach * foot.reach - away * away)


## O mesmo para o pé no chão, já com o calcanhar no alto.
func _short(i: int) -> float:
	var foot := feet[i]
	foot.raise = maxf(foot.raise, _raise_for(i))
	return _drop_for(foot, _raised(foot, _plant(foot), Transform3D.IDENTITY).origin)


## O calcanhar sobe só o bastante para a perna chegar, e só no fim do apoio, andando. O pé
## que acabou de pisar e o de quem está parado (num degrau) ficam inteiros no chão.
func _raise_for(i: int) -> float:
	var foot := feet[i]
	var pose := _plant(foot)
	var low := 0.0
	var high := RAISE_MAX * smoothstep(-0.7, -0.35, motion.swing(i))
	if high <= 0.0 or _drop_for(foot, pose.origin) <= 0.0:
		return 0.0
	var was := foot.raise
	for k in 6:
		foot.raise = (low + high) * 0.5
		if _drop_for(foot, _raised(foot, pose, Transform3D.IDENTITY).origin) > 0.0:
			low = foot.raise
		else:
			high = foot.raise
	foot.raise = was
	return high


## O pé com o calcanhar erguido, em volta da junta dos dedos ("to_body" leva do mundo para
## o espaço de "pose").
func _raised(foot: Foot, pose: Transform3D, to_body: Transform3D) -> Transform3D:
	if foot.raise <= 0.0:
		return pose
	var turn := to_body.basis * _slope(foot.normal) * Basis(Vector3.UP, foot.heading)
	var hinge := pose.origin + turn * foot.knuckle
	var lift := Basis((turn * Vector3.RIGHT).normalized(), foot.raise)
	return Transform3D(lift * pose.basis, hinge + lift * (pose.origin - hinge))


func _step(i: int, place: Transform3D, delta: float) -> Transform3D:
	var foot := feet[i]
	var u := foot.progress
	foot.raise = foot.from_raise * (1.0 - smoothstep(0.0, 0.4, u))
	if not foot.decided:
		_predict(i, place)
		foot.decided = u >= DECIDE
	# Sai de onde estava, segue o clipe e acaba no pouso.
	var ends := _ends(foot, i)
	var leaving := smoothstep(0.0, ends, u)
	var arriving := smoothstep(1.0 - ends, 1.0 - ends * STRAIGHT_DOWN, u)
	foot.spot = foot.from_spot.lerp(foot.home, leaving).lerp(foot.landing, arriving)
	foot.heading = lerp_angle(lerp_angle(foot.from_heading, foot.home_heading, leaving), foot.landing_heading, arriving)
	foot.normal = foot.from_normal.lerp(foot.landing_normal, smoothstep(0.2, 0.85, u)).normalized()
	# A altura: a do clipe, com uma folga, por cima do chão que vai de um lugar ao outro
	# (subindo, cedo; descendo, só depois da quina).
	# O pé ganha altura antes de se afastar: senão ele raspa ao sair.
	var ending := smoothstep(0.0, ends * 0.5, u) * (1.0 - smoothstep(1.0 - ends * 0.7, 1.0, u))
	var gap := CLEARANCE * ending if foot.by_phase else STEP_HEIGHT * sin(PI * u)
	var lift := foot.height * ending + gap
	var climbing := foot.landing_level > foot.from_level
	var level := lerpf(foot.from_level, foot.landing_level, smoothstep(0.0, 0.5, u) if climbing else smoothstep(0.4, 1.0, u))
	# Nenhum ponto da sola passa por dentro do chão que está debaixo dele agora.
	var turn := _slope(foot.normal) * Basis(Vector3.UP, foot.heading)
	if u < 1.0:
		for k in 3:
			var point := turn * (foot.points[k] + foot.ankle)
			var under := _ground(foot.spot + point, place.origin.y)
			level = maxf(level, under.y + minf(gap, CLEARANCE) - lift - point.y)
	foot.level = maxf(level, foot.level - FALL_SPEED * delta)
	if u >= 1.0 and foot.level <= foot.landing_level + 0.001:
		foot.level = foot.landing_level
		foot.down = true
		if not motion.walking:
			motion.foot_landed()
	return _plant(foot, lift)


## Onde este pé vai pisar: no voo do passo, à frente de onde o corpo vai estar na hora;
## num passinho, no lugar dele no clipe. Num degrau, um pouco antes ou depois, onde o pé
## couber.
func _predict(i: int, place: Transform3D) -> void:
	var foot := feet[i]
	var spot := foot.home
	if foot.by_phase:
		var way := motion.travel().normalized()
		var side := foot.home - place.origin
		side -= way * side.dot(way)
		spot = place.origin + side + way * motion.way_to_step(i)
	foot.landing_heading = foot.home_heading
	var ahead := Basis(Vector3.UP, foot.landing_heading) * Vector3.BACK
	var chosen := 0.0
	for shift in SHIFTS:
		if _fits(foot, spot + ahead * shift, foot.landing_heading, place.origin.y):
			chosen = shift
			break
	foot.landing = spot + ahead * chosen
	var ground := _under(foot, foot.landing, foot.landing_heading, place.origin.y)
	foot.landing_normal = Vector3(ground.x, ground.y, ground.z)
	foot.landing_level = ground.w


## O pé cabe aqui? A base dos dedos é o apoio: nem a ponta entra no degrau de cima, nem o
## calcanhar fica em cima de um mais alto. Para baixo, os dois podem sobrar.
func _fits(foot: Foot, spot: Vector3, heading: float, floor_y: float) -> bool:
	var turn := Basis(Vector3.UP, heading)
	var ball := _ground(spot + turn * foot.flat[1], floor_y)
	var normal := _ground_normal
	for flat: Vector3 in [foot.flat[2] + Vector3.BACK * TOE_ROOM, foot.flat[0]]:
		var other := _ground(spot + turn * flat, floor_y)
		var away := other - ball
		if away.y + (normal.x * away.x + normal.z * away.z) / normal.y > SAME_FLOOR:
			return false
	return true


# --- O chão ------------------------------------------------------------------------------------

## O chão debaixo do pé inteiro: a normal (x, y, z) e a altura no lugar do pé (w). Vale o
## ponto mais alto: na quina de um degrau, o pé fica em cima do de cima.
func _under(foot: Foot, spot: Vector3, heading: float, floor_y: float) -> Vector4:
	var turn := Basis(Vector3.UP, heading)
	var middle := (foot.flat[0] + foot.flat[1]) * 0.5
	var normal := Vector3.UP
	var level := -INF
	for flat: Vector3 in [middle, foot.flat[0], foot.flat[1]]:
		var away := turn * flat
		var hit := _ground(spot + away, floor_y)
		if flat == middle:
			normal = _ground_normal
		level = maxf(level, hit.y + (normal.x * away.x + normal.z * away.z) / normal.y)
	return Vector4(normal.x, normal.y, normal.z, level)


func _stand(foot: Foot, spot: Vector3, heading: float, floor_y: float) -> void:
	var ground := _under(foot, spot, heading, floor_y)
	foot.normal = Vector3(ground.x, ground.y, ground.z)
	foot.level = ground.w


var _ground_normal: Vector3 = Vector3.UP
## Um objeto de consulta só, para todos os raios.
var _query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3.ZERO, Vector3.ZERO, surface_mask() | WORLD_MASK)


## O chão num ponto (e a normal dele em _ground_normal). Sem chão perto, o do corpo.
func _ground(at: Vector3, floor_y: float) -> Vector3:
	var space := body.get_world_3d().direct_space_state
	_query.from = Vector3(at.x, floor_y + RAY_REACH, at.z)
	_query.to = Vector3(at.x, floor_y - RAY_REACH, at.z)
	_ground_normal = Vector3.UP
	rays += 1
	var hit := space.intersect_ray(_query)
	if not hit.is_empty() and (hit["collider"] as Object).has_meta(HIDDEN_META):
		_query.exclude = [hit["rid"]]
		rays += 1
		hit = space.intersect_ray(_query)
		_query.exclude = []
	if hit.is_empty():
		return Vector3(at.x, floor_y, at.z)
	var spot: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	var other := hit["collider"] as CollisionObject3D
	if normal.y > FLAT and spot.y > floor_y + LEDGE and (other == null or other.collision_layer & WORLD_MASK):
		return Vector3(at.x, floor_y, at.z)
	if normal.y > STEEP:
		_ground_normal = normal
	return spot


static func _slope(normal: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, normal)) if normal.y < 0.99999 else Basis.IDENTITY


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- O detalhe por distância ---------------------------------------------------------------------

## Este corpo está entre os que pisam no chão?
func _has_detail() -> bool:
	match body.get_detail():
		AvatarBody.Detail.FULL:
			return true
		AvatarBody.Detail.SIMPLE:
			return false
	var frame := Engine.get_process_frames()
	if frame != _ranked_at:
		_ranked_at = frame
		_rank()
	_asking.append(body)
	return _near


## Uma vez por quadro: dos corpos que perguntaram no quadro passado, os mais perto.
static func _rank() -> void:
	var rows: Array[Array] = []
	for other in _asking:
		if not is_instance_valid(other) or not other.is_inside_tree():
			continue
		var its := other.get_feet()
		var camera := other.get_viewport().get_camera_3d()
		var away := camera.global_position.distance_to(other.global_position) if camera != null else 0.0
		if away < (FAR if its._near else NEAR):
			var last := FAR if away > BEHIND and camera.is_position_behind(other.global_position) else 0.0
			rows.append([away * (KEEP if its._near else 1.0) + last, its])
		else:
			its._near = false
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# Os dois corpos do jogador, na primeira pessoa, estão no mesmo lugar: uma vaga só.
	var places: Array[Vector3] = []
	for row in rows:
		var its: AvatarFeet = row[1]
		var spot := its.body.global_position
		if not places.any(func(taken: Vector3) -> bool: return taken.distance_to(spot) < 0.01):
			places.append(spot)
		its._near = places.size() <= MAX_BODIES
	_asking.clear()
