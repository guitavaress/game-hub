extends SceneTree
## Teste dos POMBOS (Fase 28.9): o bando numa praça de mentira com as medidas do centro (uma fonte,
## cinco bancos, três pontos de pouso e quatro beirais), sem montar a cidade.
##   modelo      o tamanho, os triângulos e o que cada vértice leva para o shader;
##   devagar     quem anda, também no passo da rua, abre caminho e não espanta;
##   correr      quem corre a menos de 4 m levanta o bando inteiro, em onda e em leque; a mais de 4 m,
##               não; eles pousam em outro ponto, no chão livre;
##   4, 60, 144a, 144b  dez minutos a esta taxa de quadros, com amigos, robozinhos e um cachorro andando, e
##               você andando, correndo e parando: ninguém é atravessado, e ninguém fica preso no ar;
##   longe       longe de você, nenhuma conta;
##   dormir      o hub acorda no meio do voo, e você chega de metrô em cima deles;
##   leve        6 na Leve, e trocar no menu vale na hora;
##   noite       4 nos beirais; ninguém some na sua frente; de manhã voltam;
##   milho       eles vêm comer.
##
## O relógio é do teste. Uma parte só: ... -s res://tests/check_pigeons.gd -- correr

const MINUTES: float = 10.0
const FOUNTAIN: float = 3.1
const WALK: float = 3.5
const SPRINT: float = 6.5
## O meio de um pombo nunca chega mais perto do meio de uma pessoa (m): o corpo dela tem uns 30 cm de raio.
const CLOSEST: float = 0.5
## Um voo inteiro, da subida ao pouso, cabe nisto (s).
const LONGEST_FLIGHT: float = 30.0

var failures: int = 0
var flock: Node3D
var you: Node3D
var places: PackedVector3Array = PackedVector3Array()
var ledges: Array[Transform3D] = []
var benches: Array[Transform3D] = []
var questions: int = 0
var took_off: int = 0
## A parte chegou à última linha.
var _is_done: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	_build_place()
	var only := OS.get_cmdline_user_args()
	if only.is_empty():
		only = _parts()
	for part: String in only:
		print("\n######## %s" % part)
		var began := Time.get_ticks_msec()
		_is_done = false  # um erro de script no meio da parte a deixaria assim
		match part:
			"modelo":
				_check_model()
			"devagar":
				await _check_slow()
			"correr":
				await _check_run()
			"4", "60":
				await _live(float(part), MINUTES, int(part))
			"144a", "144b":
				await _live(144.0, MINUTES / 2.0, 144 if part == "144a" else 145)
			"longe":
				await _check_far()
			"dormir":
				await _check_sleep()
			"leve":
				await _check_low()
			"noite":
				await _check_night()
			"milho":
				await _check_corn()
			_:
				_check("a parte \"%s\" existe" % part, false)
		_check("a parte \"%s\" foi até o fim (%.1f s)" % [part, (Time.get_ticks_msec() - began) / 1000.0], _is_done)
	if flock != null:
		flock.free()
	print("\nRESULTADO: ", "TUDO OK" if failures == 0 else "%d FALHA(S)" % failures)
	quit()


## O que roda sem escolha. (O 60 e o 144 ficam nos check_pigeons_*, em outras pistas.)
func _parts() -> PackedStringArray:
	return ["modelo", "devagar", "correr", "4", "longe", "dormir", "leve", "noite", "milho"]


func _check(what: String, passed: bool) -> void:
	print("  [%s] %s" % ["ok" if passed else "FALHOU", what])
	if not passed:
		failures += 1


# --- A praça de mentira ----------------------------------------------------------------------

func _build_place() -> void:
	for i: int in 3:
		places.append(Vector3(0.0, 0.0, 8.0).rotated(Vector3.UP, TAU * i / 3.0))
	for i: int in 5:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 0.5) / 5.0)
		benches.append(Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.z)), out * 11.0))
	for i: int in 4:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 0.3) / 4.0)
		ledges.append(Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.z)), out * 15.5 + Vector3.UP * (4.5 + i * 0.6)))
	you = Node3D.new()
	you.add_to_group("player")
	root.add_child(you)


## A resposta do lugar: com a folga de um corpo.
func _is_free(spot: Vector3) -> bool:
	questions += 1
	return _is_open_floor(spot, 0.2)


func _is_open_floor(spot: Vector3, room: float) -> bool:
	var away := Vector2(spot.x, spot.z).length()
	if away < FOUNTAIN + room or away > 15.0 - room:
		return false
	for bench: Transform3D in benches:
		var local := bench.affine_inverse() * spot
		if absf(local.x) < 0.9 + room and absf(local.z) < 0.35 + room:
			return false
	return true


## Um bando novo, com você em "at".
func _fresh(seed_number: int, at: Vector3 = Vector3(0.0, 0.0, -13.0)) -> void:
	if flock != null:
		flock.free()
	you.global_position = at
	flock = load("res://components/critters/pigeon_flock.gd").new()
	flock.setup(places, ledges, _is_free)
	flock.rng.seed = seed_number
	_rng.seed = seed_number
	# A primeira olhada vem no próximo quadro: sem isto, às vezes um passo de tempo real viria junto.
	flock.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(flock)
	took_off = 0
	flock.took_off.connect(func(_from: Vector3) -> void: took_off += 1)
	await process_frame
	flock.set_process(false)
	flock.process_mode = Node.PROCESS_MODE_INHERIT


func _birds(act: int = -1) -> Array:
	return flock._birds.filter(func(bird: RefCounted) -> bool:
		return bird.act == act if act >= 0 else bird.act != flock.Act.GONE)


static func _gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _advance(seconds: float, fps: float = 60.0) -> void:
	for i: int in roundi(seconds * fps):
		flock.advance(1.0 / fps)
	flock.set_process(false)


# --- O modelo -----------------------------------------------------------------------------------

func _check_model() -> void:
	var model: Node = load("res://assets/models/critters/pigeon.glb").instantiate()
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	_check("uma malha só, com um material", meshes.size() == 1 and meshes[0].mesh.get_surface_count() == 1)
	var mesh: ArrayMesh = meshes[0].mesh
	var arrays := mesh.surface_get_arrays(0)
	var spots: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var parts: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var closed: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	var normals: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM1]
	var triangles: int = arrays[Mesh.ARRAY_INDEX].size() / 3
	var box := mesh.get_aabb()
	_check("até 600 triângulos (%d)" % triangles, triangles <= 600)
	# A asa aberta chega à ponta do bico e do rabo sem aumentar o comprimento.
	_check("uns 30 cm do bico ao rabo (%.3f), e 60 de asa a asa (%.2f)" % [box.size.z, box.size.x], box.size.z > 0.28 and box.size.z < 0.33 and absf(box.size.x - 0.6) < 0.05)
	_check("os pés no chão (%.4f)" % box.position.y, absf(box.position.y) < 0.003)
	_check("cada vértice leva a asa fechada e a normal dela", closed.size() == spots.size() * 4 and normals.size() == spots.size() * 4)
	if closed.size() != spots.size() * 4:
		model.free()
		return
	var seen := {}
	var wide := 0.0
	var inside := 0
	var moved := 0
	for i: int in spots.size():
		var part := roundi(parts[i].x)
		seen[part] = int(seen.get(part, 0)) + 1
		var folded := Vector3(closed[i * 4], closed[i * 4 + 1], closed[i * 4 + 2])
		if part == 4 or part == 5:
			wide = maxf(wide, absf(folded.x))
			# Fechada, ela não troca de lado nem afunda até o meio do corpo.
			inside += 1 if folded.x * (1.0 if part == 4 else -1.0) < 0.008 else 0
			moved += 1 if folded.distance_to(spots[i]) > 0.02 else 0
		elif folded.distance_to(spots[i]) > 0.001:
			inside += 1
	_check("as sete partes estão na malha %s" % seen, seen.size() == 7 and seen.keys().all(func(part: int) -> bool: return part >= 0 and part <= 6))
	_check("a asa fechada fica rente ao corpo (%.3f m do meio), cada uma do seu lado" % wide, wide > 0.05 and wide < 0.075 and inside == 0 and moved > 30)
	model.free()
	_is_done = true


# --- Andar e correr --------------------------------------------------------------------------------

## Você atravessa o bando em linha reta, a esta velocidade, de um lado a outro. O corpo anda nos passos
## da física (60 por segundo), e não a cada quadro, como no hub. Devolve [o mais perto que chegou de um
## pombo baixo, quantos pombos saíram do chão].
func _cross(center: Vector3, way: Vector3, speed: float, fps: float, length: float = 14.0) -> Array:
	var closest := INF
	var flew := {}
	var time := 0.0
	var walked := 0.0
	while walked < length:
		time += 1.0 / fps
		walked = floorf(time * 60.0) / 60.0 * speed
		you.global_position = center + way * (walked - length / 2.0)
		flock.advance(1.0 / fps)
		for bird: RefCounted in _birds():
			if bird.spot.y < 1.9:
				closest = minf(closest, _gap(bird.spot, you.global_position))
			if bird.act == flock.Act.AIR:
				flew[bird] = true
	return [closest, flew.size()]


func _check_slow() -> void:
	for fps: float in [4.0, 60.0, 144.0]:
		for speed: float in [1.3, WALK]:
			var closest := INF
			var hops := 0
			var seen := 0
			var scares := 0
			for seed_number: int in 12:
				await _fresh(seed_number)
				var way := Vector3.BACK.rotated(Vector3.UP, TAU * seed_number / 12.0)
				# Primeiro você está longe, e depois vem andando.
				you.global_position = flock._here - way * 7.0
				_advance(0.5)
				var result := _cross(flock._here, way, speed, fps)
				closest = minf(closest, result[0])
				hops += result[1]
				seen += _birds().size()
				scares += took_off
			print("   %d FPS a %.1f m/s: o mais perto %.2f m, %d pulos em %d pombos" % [fps, speed, closest, hops, seen])
			_check("a %d FPS, andar a %.1f m/s não levanta o bando (%d sustos)" % [fps, speed, scares], scares == 0 and seen == 144)
			_check("  eles saem do caminho a pé (%d pulos), e ninguém é atravessado (%.2f m)" % [hops, closest], hops <= seen * 0.12 and closest >= CLOSEST and closest < 1.2)
	_is_done = true


func _check_run() -> void:
	for fps: float in [4.0, 60.0, 144.0]:
		var closest := INF
		var problems: Array[String] = []
		var longest := 0.0
		var spread := INF
		var wave := 0.0
		for seed_number: int in 10:
			await _fresh(100 + seed_number)
			_advance(1.0)
			var from: Vector3 = flock._here
			var way := Vector3.BACK.rotated(Vector3.UP, TAU * seed_number / 10.0)
			var left := {}
			var time := 0.0
			var nearest_when := INF
			while time < 2.6:
				time += 1.0 / fps
				var before := took_off
				you.global_position = from + way * (floorf(time * 60.0) / 60.0 * SPRINT - 9.0)
				if before == 0:
					nearest_when = INF
					for bird: RefCounted in _birds():
						nearest_when = minf(nearest_when, _gap(bird.spot, you.global_position))
				flock.advance(1.0 / fps)
				for bird: RefCounted in _birds():
					if bird.act == flock.Act.AIR and not left.has(bird):
						left[bird] = time
					if bird.spot.y < 1.9:
						closest = minf(closest, _gap(bird.spot, you.global_position))
			if took_off != 1 or left.size() != 12:
				problems.append("semente %d: %d sustos, %d no ar" % [seed_number, took_off, left.size()])
			if nearest_when > 4.0:
				problems.append("semente %d: levantou com você a %.1f m" % [seed_number, nearest_when])
			if left.is_empty():
				continue
			wave += (left.values().max() - left.values().min()) / 10.0
			# Em leque: cada um no seu rumo.
			var ways: Array = _birds(flock.Act.AIR).map(func(bird: RefCounted) -> float: return atan2(bird.heading.x, bird.heading.z))
			var widest := 0.0
			for a: float in ways:
				for b: float in ways:
					widest = maxf(widest, absf(wrapf(a - b, -PI, PI)))
			spread = minf(spread, widest)
			you.global_position = from + way * 40.0 if seed_number % 2 == 0 else Vector3(0.0, 0.0, -13.9)
			while _birds(flock.Act.AIR).size() > 0 and time < 60.0:
				time += 1.0 / fps
				flock.advance(1.0 / fps)
			longest = maxf(longest, time)
			for bird: RefCounted in _birds():
				if _gap(bird.spot, from) < 3.0 or not _is_open_floor(bird.spot, 0.15) or bird.spot.y != 0.0:
					problems.append("semente %d: pousou em %s, de %s" % [seed_number, bird.spot, from])
			if _birds(flock.Act.GROUND).size() != 12:
				problems.append("semente %d: %d no chão" % [seed_number, _birds(flock.Act.GROUND).size()])
		_check("a %d FPS, correr a menos de 4 m levanta os doze, e eles pousam em outro ponto, no chão livre %s" % [fps, problems.slice(0, 4)], problems.is_empty())
		_check("  em onda (em média %.2f s do primeiro ao último) e em leque (ao menos %.0f graus)" % [wave, rad_to_deg(spread)], wave > 0.2 and spread > 0.7)
		_check("  sem encostar em você (%.2f m), e todos pousados em %.1f s" % [closest, longest], closest >= CLOSEST and longest < 20.0)
	# Correndo por fora, a mais de 4 m.
	await _fresh(7)
	_advance(1.0)
	var time := 0.0
	var nearest := INF
	while time < 2.0:
		time += 1.0 / 60.0
		var out: Vector3 = flock._here.normalized()
		you.global_position = flock._here + out * 7.2 + out.cross(Vector3.UP) * (time - 1.0) * SPRINT
		flock.advance(1.0 / 60.0)
		for bird: RefCounted in _birds():
			nearest = minf(nearest, _gap(bird.spot, you.global_position))
	_check("correr a %.1f m do pombo mais perto não os levanta" % nearest, took_off == 0 and nearest > 4.0 and nearest < 7.0)
	# Alguém entra no lugar do pouso no último instante: ele sobe na frente dela, sem afundar no chão.
	for fps: float in [4.0, 60.0, 144.0]:
		await _fresh(8)
		_advance(1.0)
		var bird: RefCounted = flock._birds[0]
		flock._land(bird, bird.spot, Vector3.BACK, 0.3)
		bird.act = flock.Act.AIR
		bird.spot += Vector3(0.0, 0.04, -0.3)
		bird.velocity = Vector3(0.0, -2.0, 1.0)
		var friend := Node3D.new()  # e não "você": quem chega de repente rearruma o bando
		friend.add_to_group(&"friend_npc")
		root.add_child(friend)
		friend.global_position = bird.land_at + Vector3(0.0, 0.0, 0.5)
		var lowest := INF
		var highest := 0.0
		for i: int in ceili(1.0 * fps):
			flock.advance(1.0 / fps)
			lowest = minf(lowest, bird.spot.y)
			highest = maxf(highest, bird.spot.y)
		friend.free()
		_check("a %d FPS, quem desiste do pouso rente ao chão sobe (de %.2f a %.2f m)" % [fps, lowest, highest], lowest >= 0.0 and highest > 1.5)
	_is_done = true


# --- Dez minutos ---------------------------------------------------------------------------------------

## Um corpo que anda de ponto em ponto pela praça, sem entrar na fonte nem nos bancos.
class Walker extends RefCounted:
	var body: Node3D
	var speed: float = 1.25
	var to: Vector3 = Vector3.ZERO
	var rest: float = 0.0
	var trips: int = 0


func _live(fps: float, minutes: float, seed_number: int) -> void:
	await _fresh(seed_number)
	var walkers: Array[Walker] = []
	# Seis amigos, dois robozinhos e o cachorro. Aqui basta o lugar de cada um: nós simples, nos grupos.
	for group: String in ["friend_npc", "friend_npc", "friend_npc", "friend_npc", "friend_npc", "friend_npc", "crew_robot", "crew_robot", "dog"]:
		var walker := Walker.new()
		walker.body = Node3D.new()
		walker.speed = 0.85 if group == "crew_robot" else 1.25
		root.add_child(walker.body)
		walker.body.add_to_group(group)
		walker.body.position = _random_floor()
		walker.to = walker.body.position
		walkers.append(walker)
	var me := Walker.new()
	me.body = you
	me.to = you.position
	walkers.append(me)
	_check("os amigos de mentira contam como gente", get_nodes_in_group("friend_npc").size() == 6 and get_nodes_in_group("crew_robot").size() == 2)
	flock._settle()  # com todos já nos seus lugares

	var delta := 1.0 / fps
	var time := 0.0
	var steps := 0
	var closest := INF
	var closest_when := ""
	var wrong := {}
	var before := {}
	var anchors := {}
	var flights := {}
	var longest := 0.0
	var landings := 0
	var lengths: Array[float] = []
	var walked := 0.0
	var pecked := 0
	var here_was: Vector3 = flock._here
	var ran := 0.0
	var cost := 0
	var frames := 0
	while time < minutes * 60.0:
		time += delta
		frames += 1
		while steps < floori(time * 60.0):
			steps += 1
			for walker: Walker in walkers:
				_stroll(walker, 1.0 / 60.0, walker == me)
			ran += 1.0 / 60.0 if me.rest <= 0.0 and me.speed == SPRINT else 0.0
		var from := Time.get_ticks_usec()
		flock.advance(delta)
		cost += Time.get_ticks_usec() - from
		if flock._here != here_was:  # um susto novo, com eles ainda no ar: a conta do voo recomeça
			here_was = flock._here
			for bird: RefCounted in flights:
				flights[bird] = time
		var here := _birds()
		if here.size() != 12:
			wrong["%d pombos" % here.size()] = time
		for bird: RefCounted in here:
			var spot: Vector3 = bird.spot
			if not spot.is_finite() or spot.y < -0.001 or spot.y > 20.0:
				wrong["fora do lugar: %s" % spot] = time
				continue
			if spot.y < 1.9:
				for walker: Walker in walkers:
					var gap := _gap(spot, walker.body.position)
					if gap < closest:
						closest = gap
						closest_when = "aos %.1f s, %s, %s" % [time, "você" if walker == me else str(walker.body.get_groups()), _describe(bird)]
			if before.has(bird):
				var last: Array = before[bird]
				if spot.distance_to(last[0]) > 11.0 * delta + 0.16:
					wrong["pulou %.2f m" % spot.distance_to(last[0])] = time
				# O giro mais depressa é o da subida.
				if absf(wrapf(bird.yaw - last[1], -PI, PI)) > 8.2 * delta + 0.01 and delta < 0.1:
					wrong["girou de estalo"] = time
			before[bird] = [spot, bird.yaw]
			if bird.act == flock.Act.AIR:
				if not flights.has(bird):
					flights[bird] = time
				longest = maxf(longest, time - flights[bird])
				# Ninguém para no ar.
				if not anchors.has(bird) or spot.distance_to(anchors[bird][0]) > 0.5:
					anchors[bird] = [spot, time]
				elif time - anchors[bird][1] > 1.5:
					wrong["parado no ar, %s" % _describe(bird)] = time
			else:
				if flights.has(bird):
					landings += 1
					lengths.append(time - flights[bird])
					flights.erase(bird)
					anchors.erase(bird)
				if spot.y != 0.0:
					wrong["no chão a %.2f m" % spot.y] = time
				if not _is_open_floor(spot, 0.1):
					wrong["em cima de um banco ou da fonte: %s" % spot] = time
				walked += bird.speed * delta
				pecked += 1 if bird.doing == flock.Doing.PECK else 0
	for walker: Walker in walkers:
		if walker != me:
			walker.body.free()
	lengths.sort()
	print("   %d revoadas, %d pousos, o voo do meio %.1f s, 9 em 10 até %.1f s, o mais longo %.1f s | andaram %.0f m | você correu %.0f s | %.3f ms por quadro" % [
			took_off, landings, lengths[lengths.size() / 2], lengths[lengths.size() * 9 / 10], longest, walked, ran, cost / 1000.0 / frames])
	_check("nada de errado em %.0f minutos a %d FPS %s" % [minutes, fps, wrong.keys().slice(0, 4)], wrong.is_empty())
	_check("ninguém é atravessado: o mais perto foi %.2f m (%s)" % [closest, closest_when], closest >= CLOSEST and closest < 1.0)
	_check("ninguém fica no ar (%.1f s)" % longest, longest < LONGEST_FLIGHT)
	_check("houve vida: revoadas, pousos, passos e bicadas", took_off >= minutes and landings >= 12 * minutes * 0.7 and walked > 12.0 * minutes and pecked > frames)
	_is_done = true


func _describe(bird: RefCounted) -> String:
	return "%s %s, trecho %s há %.1f s, em %s a %s m/s, pouso em %s daqui a %.1f s" % [flock.Act.keys()[bird.act], flock.Doing.keys()[bird.doing],
			flock.Leg.keys()[bird.leg], bird.time, bird.spot.snappedf(0.01), bird.velocity.snappedf(0.01), bird.land_at, bird.land_in]


func _random_floor() -> Vector3:
	while true:
		var spot := Vector3.BACK.rotated(Vector3.UP, _rng.randf_range(-PI, PI)) * _rng.randf_range(4.0, 13.5)
		if _is_open_floor(spot, 0.4):
			return spot
	return Vector3.ZERO


func _is_way_open(from: Vector3, to: Vector3) -> bool:
	return range(1, 21).all(func(i: int) -> bool: return _is_open_floor(from.lerp(to, i / 20.0), 0.15))


func _stroll(walker: Walker, delta: float, is_you: bool) -> void:
	if walker.rest > 0.0:
		walker.rest -= delta
		return
	var way := walker.to - walker.body.position
	var step := way.limit_length(walker.speed * delta)
	var next := walker.body.position + step
	if way.length() < 0.05:
		walker.to = _random_floor()
		walker.rest = _rng.randf_range(0.0, 6.0) if _rng.randf() < 0.4 else 0.0
		if is_you:
			walker.trips += 1
			walker.speed = SPRINT if walker.trips % 4 == 0 else WALK
			if walker.trips % 2 == 0:  # direto para cima deles
				walker.to = flock._here
		for i: int in 40:
			if _is_way_open(walker.body.position, walker.to):
				return
			walker.to = _random_floor()
		walker.to = walker.body.position
		return
	walker.body.position = next


# --- Longe, dormindo, na Leve e de noite ------------------------------------------------------------------

func _check_far() -> void:
	await _fresh(3)
	_check("perto, os doze estão no chão, cada um no seu lugar", _birds(flock.Act.GROUND).size() == 12 and flock._lot.visible and flock._lot.multimesh.visible_instance_count == 12)
	_check("espalhados, sem fila (o tempo de cada um é outro)", _different(func(bird: RefCounted) -> float: return snappedf(bird.left, 0.01)) >= 10
			and _different(func(bird: RefCounted) -> float: return snappedf(bird.yaw, 0.01)) >= 10)
	# Eles somem no meio de um voo, e você volta.
	flock._scare(flock._here)
	_advance(1.5)
	_check("levantados", _birds(flock.Act.AIR).size() >= 10)
	you.global_position = Vector3(0.0, 0.0, 90.0)
	_advance(0.6)
	_check("longe de você, o lote some e o _process para", not flock._lot.visible and not flock.is_processing() and not flock._poll.is_stopped())
	var spots: Array = flock._birds.map(func(bird: RefCounted) -> Vector3: return bird.spot)
	questions = 0
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 1300:
		await process_frame
	_check("nenhuma conta em 1,3 s de verdade, só o relógio", questions == 0 and not flock.is_processing()
			and spots == flock._birds.map(func(bird: RefCounted) -> Vector3: return bird.spot))
	you.global_position = Vector3(0.0, 0.0, -13.0)
	from = Time.get_ticks_msec()
	while not flock._lot.visible and Time.get_ticks_msec() - from < 3000:
		await process_frame
	_check("você volta, e eles já estão pousados", flock.is_processing() and _birds(flock.Act.GROUND).size() == 12)
	# Em casa, no alto da torre, você os vê pela janela, mas não os espanta.
	_advance(1.0)
	took_off = 0
	for i: int in 60:
		you.global_position = flock._here + Vector3(i / 60.0 * SPRINT - 3.0, 30.0, 0.0)
		flock.advance(1.0 / 60.0)
	_check("correr na sala, 30 m acima, não espanta ninguém", took_off == 0 and flock._lot.visible)
	_is_done = true


func _different(value: Callable) -> int:
	var seen := {}
	for bird: RefCounted in _birds():
		seen[value.call(bird)] = true
	return seen.size()


func _check_sleep() -> void:
	for seconds: float in [0.3, 1.0, 3.0, 5.5]:
		await _fresh(int(seconds * 10.0))
		flock._scare(flock._here)
		_advance(seconds)
		var flying := _birds(flock.Act.AIR).size()
		root.get_node("HubWindow").woke_up.emit()
		var ground := _birds(flock.Act.GROUND)
		_check("acordar %.1f s depois do susto (%d no ar): os doze pousados, de asa fechada" % [seconds, flying], flying > 0 and ground.size() == 12
				and ground.all(func(bird: RefCounted) -> bool: return bird.open == 0.0 and bird.spot.y == 0.0 and _is_open_floor(bird.spot, 0.15)))
	# Anoiteceu enquanto o hub dormia.
	flock._is_seen = false
	flock.set_night(1.0)
	flock._is_seen = true
	root.get_node("HubWindow").woke_up.emit()
	_check("dormiu de dia e acordou de noite: quatro nos beirais", _birds(flock.Act.LEDGE).size() == 4 and _birds().size() == 4)
	# O metrô deixa você bem no meio deles.
	await _fresh(21)
	_advance(1.0)
	you.global_position = flock._birds[0].spot
	flock.advance(1.0 / 60.0)
	var nearest := INF
	for bird: RefCounted in _birds():
		nearest = minf(nearest, _gap(bird.spot, you.global_position))
	_check("você chega de repente em cima deles: já estão em volta, sem susto (o mais perto a %.2f m)" % nearest, nearest >= CLOSEST and took_off == 0 and _birds().size() == 12)
	_is_done = true


func _check_low() -> void:
	var config := root.get_node("AppConfig")
	var saved := FileAccess.get_file_as_bytes("user://config.cfg")
	config.set_quality("alta")
	await _fresh(5)
	_advance(1.0)
	var alta := _birds().size()
	var spots: Array = flock._birds.slice(0, 6).map(func(bird: RefCounted) -> Vector3: return bird.spot)
	config.set_quality("leve")
	_check("na Alta são 12; o menu troca para a Leve, e na hora são 6 (%d, %d)" % [alta, _birds().size()], alta == 12 and _birds().size() == 6 and flock._lot.multimesh.visible_instance_count == 6)
	_check("  os seis que ficam não saem do lugar, e não fazem sombra", spots == flock._birds.slice(0, 6).map(func(bird: RefCounted) -> Vector3: return bird.spot)
			and flock._lot.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_advance(5.0)
	_check("  e continuam 6", _birds().size() == 6)
	config.set_quality("media")
	_check("na Média voltam os 12, no chão e com sombra", _birds(flock.Act.GROUND).size() == 12 and flock._lot.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	config.set_quality("leve")
	await _fresh(6)
	_check("aberto já na Leve, são 6", _birds().size() == 6)
	you.global_position = Vector3(0.0, 0.0, 45.0)
	_advance(0.6)
	_check("  e a 45 m não há nenhum", not flock._lot.visible)
	config.set_quality("alta")
	await _fresh(6, Vector3(0.0, 0.0, 45.0))
	_check("  na Alta, a 45 m, há", flock._lot.visible)
	var file := FileAccess.open("user://config.cfg", FileAccess.WRITE)
	file.store_buffer(saved)
	file.close()
	config.set_quality("alta")
	file = FileAccess.open("user://config.cfg", FileAccess.WRITE)
	file.store_buffer(saved)
	file.close()
	_is_done = true


func _check_night() -> void:
	for fps: float in [4.0, 60.0]:
		await _fresh(int(fps) + 1)
		_advance(1.0)
		flock.set_night(0.5)
		_check("a %d FPS, no começo do anoitecer ainda é dia para eles" % fps, not flock._is_night)
		var gone_near := _pass_shift(fps, 60.0, 0.8)
		var asleep := _birds(flock.Act.LEDGE)
		_check("de noite são 4, cada um no seu beiral", _birds().size() == 4 and asleep.size() == 4 and _different(func(bird: RefCounted) -> Vector3: return bird.spot) == 4)
		_check("  virados para fora, com a cabeça encolhida e a asa fechada", asleep.all(func(bird: RefCounted) -> bool:
				return bird.spot == ledges[bird.ledge].origin and absf(wrapf(bird.yaw - atan2(ledges[bird.ledge].basis.z.x, ledges[bird.ledge].basis.z.z), -PI, PI)) < 0.1 \
						and bird.peck < -0.3 and bird.open == 0.0))
		_check("  e quem foi embora só sumiu longe (o mais perto a %.0f m)" % gone_near, gone_near > 45.0 and gone_near < 100.0)
		took_off = 0
		_cross(places[0], Vector3.RIGHT, SPRINT, fps)
		_check("  correr embaixo deles não os acorda", took_off == 0 and _birds(flock.Act.LEDGE).size() == 4)
		flock.set_night(0.5)
		_check("  o fim da noite não é o mesmo ponto do começo", flock._is_night)
		var near := _pass_shift(fps, 60.0, 0.1)
		_check("de manhã, os doze voltam para o chão (chegaram de %.0f m)" % near, _birds(flock.Act.GROUND).size() == 12 and near > 45.0 and near < 100.0)
	# De noite, ninguém liga para o milho.
	_pass_shift(60.0, 40.0, 1.0)
	flock.feed_at(places[1])
	_advance(3.0)
	_check("de noite, o milho não os tira do beiral", _birds(flock.Act.LEDGE).size() == 4 and _birds().size() == 4)
	_is_done = true


## A hora muda para "night", passam "seconds", e devolve a que distância de você estava o pombo que apareceu ou sumiu mais perto.
func _pass_shift(fps: float, seconds: float, night: float) -> float:
	var nearest := INF
	for i: int in roundi(seconds * fps):
		var before := _birds()
		flock.set_night(night)
		flock.advance(1.0 / fps)
		var now := _birds()
		for bird: RefCounted in before:
			if bird not in now:
				nearest = minf(nearest, bird.spot.distance_to(you.global_position))
		for bird: RefCounted in now:
			if bird not in before:
				nearest = minf(nearest, bird.spot.distance_to(you.global_position))
	return nearest


func _check_corn() -> void:
	for far: bool in [false, true]:
		await _fresh(31 if far else 30)
		_advance(1.0)
		var from: Vector3 = flock._here
		var corn := from + from.normalized() * -1.8
		if far:
			corn = places[0] if _gap(places[0], from) > 3.0 else places[1]
		flock.feed_at(corn)
		_advance(14.0 if far else 9.0)  # o outro ponto fica atrás da fonte
		var eating := _birds(flock.Act.GROUND).filter(func(bird: RefCounted) -> bool: return _gap(bird.spot, corn) < 1.6)
		var pecks := 0
		for i: int in 300:
			flock.advance(1.0 / 60.0)
			pecks += _birds().filter(func(bird: RefCounted) -> bool: return bird.act == flock.Act.GROUND and bird.doing == flock.Doing.PECK).size()
		_check("o milho cai %s: logo há %d em volta dele, e a maioria bica" % ["em outro ponto" if far else "ali perto", eating.size()], eating.size() >= 9 and pecks > 300 * 12 * 0.5)
		_check("  sem revoada (%d)" % took_off, took_off == 0)
	var coos: Array[Vector3] = []
	flock.cooed.connect(func(at: Vector3) -> void: coos.append(at))
	_advance(60.0)
	_check("em um minuto calmo, alguém arrulha de vez em quando (%d)" % coos.size(), coos.size() >= 1 and coos.size() <= 8)
	_is_done = true
