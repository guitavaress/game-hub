extends SceneTree
## Teste do CAMPO (Fase 28.3): o chão, as ruas, a mata e o fim do mundo, com 0, 10, 200 e
## 400 jogos na cidade de verdade:
##   - em 64 rumos, quem anda reto a partir do centro, com o corpo do jogador e a física,
##     para na parede da mata (ou num lugar próprio), nunca cai nem passa dela;
##   - do lado de fora da vila, na encosta dela, também;
##   - o chão não tem degrau na emenda com a vila e com a montanha, e o desenho dele é o
##     que se pisa;
##   - quem sai de um portão chega a todo quarteirão daquela ponta por cima do asfalto;
##   - da parede para fora, a mata não tem buraco, também na Leve, e as colinas passam dos
##     olhos de quem está na rua, na janela da torre e no mirante;
##   - a parede fica a 45 m ou mais do último quarteirão;
##   - nenhum pedaço da construção trava um quadro.
## Um tamanho só, à mão: ... -s res://tests/check_field.gd -- 200

const COUNTS: Array[int] = [0, 10, 200, 400]
const HEADINGS: int = 64
## Um passo do corpo (m) e quantos, no máximo, até desistir.
const STEP: float = 0.25
const MAX_STEPS: int = 2600
## O degrau que o jogador não sente (m).
const SMOOTH: float = 0.12
## O maior tempo de um pedaço da construção (ms): o plano pede 50.
const PIECE_MS: float = 50.0
## A janela da torre e o alto de onde se olha (m).
const EYE_STREET: float = 1.7
const EYE_WINDOW: float = 33.0

var failures := 0
var _city: Node
var _field: Node
var _plan: Object
var _terrain: Node
var _walker: CharacterBody3D


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	var asked := OS.get_cmdline_user_args()
	for count: int in COUNTS:
		if not asked.is_empty() and not str(count) in asked:
			continue
		print("== %d jogos ==" % count)
		load("res://tests/fake_library.gd").install(root, count, true, true)
		_city = load("res://worlds/city/city.tscn").instantiate()
		_city.play_intro = false
		root.add_child(_city)
		while not _city.is_city_ready():
			await process_frame
		_field = _city.get_node("Field")
		_plan = _field.get_plan()
		_terrain = _city._backdrop_terrain()
		for i: int in 3:
			await physics_frame
		_check_streets(count)
		_check_edge_gap()
		_check_ground()
		_check_walks()
		_check_horizon()
		_check_wood("alta")
		_check_wood("leve")
		_city.queue_free()
		await process_frame
		await process_frame
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


# --- As ruas -----------------------------------------------------------------

func _check_streets(count: int) -> void:
	var space := root.world_3d.direct_space_state
	var center: Object = _plan.center
	var tips_with_blocks := 0
	var lost: Array[String] = []
	var bare: Array[String] = []
	for i: int in center.exits.size():
		var cells: Array[Vector2i] = []
		for id: String in center.exits[i].tip.categories:
			cells.append_array(_city._district_cells.get(id, []))
		if cells.is_empty():
			continue
		tips_with_blocks += 1
		var gate := _flat(center.exits[i].gate.origin)
		if _plan.places.any(func(place: Rect2) -> bool: return place.grow(1.0).has_point(gate)):
			continue
		# A água que sai do portão só corre pelo asfalto, de meio em meio metro.
		var seen: Dictionary[Vector2i, bool] = {Vector2i((gate * 2.0).round()): true}
		var queue: Array[Vector2i] = [Vector2i((gate * 2.0).round())]
		while not queue.is_empty():
			var at: Vector2i = queue.pop_back()
			for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next := at + side
				if not seen.has(next) and _plan.street_gap(Vector2(next) / 2.0) == 0.0:
					seen[next] = true
					queue.append(next)
		for cell: Vector2i in cells:
			var door := Vector2(cell) * CityLayout.BLOCK_PITCH + Vector2(0.0, CityLayout.BLOCK_PITCH / 2.0)
			if not seen.has(Vector2i((door * 2.0).round())):
				lost.append("%s->%s" % [gate.round(), cell])
		# E o chão que se pisa, do portão ao primeiro quarteirão, não tem faixa de grama: a conta
		# do plano arredonda a ponta das ruas, e o chão não.
		var first := Rect2()
		for cell: Vector2i in cells:
			var here: Rect2 = _plan.square(cell)
			if not first.has_area() or _plan._gap(here, Rect2(gate, Vector2.ZERO)) < _plan._gap(first, Rect2(gate, Vector2.ZERO)):
				first = here
		var goal: Vector2 = _plan._facing_point(first, Rect2(gate, Vector2.ZERO))
		var steps := ceili(gate.distance_to(goal) / 0.25) + 2
		for step: int in steps:
			var p := gate.move_toward(goal, step * 0.25)
			var under := _names_under(space, p)
			if not ("Streets" in under or "CenterFloor" in under):
				bare.append("%s perto de %s" % [p.snappedf(0.1), cells[0]])
	_check("de cada portão se chega aos quarteirões da ponta pelo asfalto %s" % [lost], lost.is_empty())
	_check("e nenhuma faixa de grama corta a rua até lá %s" % [bare.slice(0, 5)], bare.is_empty())
	_check("há pontas com bairro e o campo fecha as outras (%d de %d)" % [tips_with_blocks, center.exits.size()],
			tips_with_blocks > 0 or count == 0)
	# O asfalto desenhado é o que se pisa, e o passo nele não é o da grama.
	var wrong := 0
	for road: Object in _plan.roads:
		for i: int in 11:
			var p: Vector2 = (road.from as Vector2).lerp(road.to, 0.02 + i * 0.096)
			var found := _names_under(space, p)
			if not "Streets" in found:
				wrong += 1
	_check("há chão de rua embaixo de cada rua (%d ruas, %d falhas)" % [_plan.roads.size(), wrong], wrong == 0)


func _names_under(space: PhysicsDirectSpaceState3D, p: Vector2) -> Array[String]:
	var names: Array[String] = []
	for hit: Dictionary in _hits_under(space, p):
		names.append(String((hit["collider"] as Node).name))
	return names


## Tudo o que há numa coluna, de cima para baixo.
func _hits_under(space: PhysicsDirectSpaceState3D, p: Vector2) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var query := PhysicsRayQueryParameters3D.create(Vector3(p.x, 60.0, p.y), Vector3(p.x, -0.9, p.y), 1)
	var skip: Array[RID] = []
	for i: int in 12:
		query.exclude = skip
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			break
		found.append(hit)
		skip.append(hit["rid"])
	return found


# --- A borda -----------------------------------------------------------------

func _check_edge_gap() -> void:
	var nearest := INF
	for cell: Vector2i in _plan.blocks:
		var corner := Vector2(cell) * CityLayout.BLOCK_PITCH
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				nearest = minf(nearest, _plan.wall_gap(corner + Vector2(x, z) * CityLayout.BLOCK_SIZE / 2.0))
	_check("a parede fica a 45 m ou mais do último quarteirão (%.1f)" % nearest, nearest >= 45.0)
	# De dentro para fora, na altura de quem anda e na de quem pula: sempre há parede.
	var space := root.world_3d.direct_space_state
	var open: Array[int] = []
	for i: int in 720:
		var ahead := Heightfield.direction_of(TAU * i / 720.0)
		var wall: float = _plan.wall_at(ahead)
		if _plan.places.any(func(place: Rect2) -> bool: return place.has_point(ahead * wall)):
			continue
		var ground: float = _plan.ground_at(ahead * wall)
		# E embaixo da encosta, rente ao chão plano.
		for level: float in [ground + 0.4, ground + 4.0, 0.4]:
			var from := ahead * (wall - 4.0)
			var to := ahead * (wall + 4.0)
			var query := PhysicsRayQueryParameters3D.create(Vector3(from.x, level, from.y), Vector3(to.x, level, to.y), 1)
			var closed := false
			for j: int in 8:
				var hit := space.intersect_ray(query)
				if hit.is_empty():
					break
				closed = closed or (hit["collider"] as Node).name == &"Edge"
				query.exclude = query.exclude + [hit["rid"]]
			if not closed:
				open.append(i)
	_check("a parede dá a volta sem vão %s" % [open.slice(0, 8)], open.is_empty())


## Numa volta de 360 rumos, da parede para fora: há sempre um tronco na frente, nos
## primeiros metros, também na qualidade mais baixa.
func _check_wood(level: String) -> void:
	var twin: Node = load("res://worlds/city/center/field.gd").new()
	root.add_child(twin)
	twin.setup(_plan, _field._snow, level)
	var slowest := 0.0
	while true:
		var from := Time.get_ticks_usec()
		var more: bool = twin.build_next()
		slowest = maxf(slowest, (Time.get_ticks_usec() - from) / 1000.0)
		if not more:
			break
	_check("%s: nenhum pedaço da construção trava o quadro (%.0f ms)" % [level, slowest], slowest < PIECE_MS)
	var spots: Dictionary[Vector2i, Array] = {}
	var total := 0
	for trees: Node in twin.get_trees():
		for tree: Transform3D in trees.get_transforms():
			spots.get_or_add(Vector2i((_flat(tree.origin) / 8.0).floor()), []).append(_flat(tree.origin))
			total += 1
	twin.queue_free()
	var holes: Array[int] = []
	for i: int in 360:
		var ahead := Heightfield.direction_of(TAU * i / 360.0)
		var wall: float = _plan.wall_at(ahead)
		if _is_other_ground(ahead * wall):
			continue
		if not _wood_closes(spots, ahead, wall):
			holes.append(i)
	_check("%s: a mata da borda não tem buraco (%d árvores; rumos com vão: %s)" % [level, total, holes], holes.is_empty())


## A vila e a montanha fecham o lado delas com o que é delas.
func _is_other_ground(p: Vector2) -> bool:
	return _plan.places.any(func(place: Rect2) -> bool: return place.grow(4.0).has_point(p)) or _plan.on_mountain(p)


## Um olhar reto para fora, da parede até 40 m depois, esbarra em alguma copa (1,8 m dos
## dois lados do tronco)?
func _wood_closes(spots: Dictionary[Vector2i, Array], ahead: Vector2, wall: float) -> bool:
	var reached := -16.0
	while reached < 40.0:
		var home := Vector2i((ahead * (wall + reached) / 8.0).floor())
		for x: int in range(-1, 2):
			for z: int in range(-1, 2):
				for tree: Vector2 in spots.get(home + Vector2i(x, z), []):
					if absf(ahead.cross(tree)) < 1.8 and tree.dot(ahead) > wall - 16.0:
						return true
		reached += 6.0
	return false


## O horizonte: em cada rumo, algum ponto do chão desenhado passa da altura dos olhos.
func _check_horizon() -> void:
	var eyes: Array[Vector3] = [Vector3(0.0, EYE_STREET, 0.0), Vector3(0.0, EYE_WINDOW, 17.5)]
	if _terrain != null:
		eyes.append(_terrain.view_world())
	var low: Array[String] = []
	for eye: Vector3 in eyes:
		for i: int in 180:
			var ahead := Heightfield.direction_of(TAU * i / 180.0)
			var highest := -INF
			var away := 20.0
			while away < 1100.0:
				var p := _flat(eye) + ahead * away
				if _plan.holds(p):
					highest = maxf(highest, (_ground_drawn(p) - eye.y) / away)
				away += 6.0
			if highest <= 0.0:
				low.append("%s, %d graus" % [eye.round(), i * 2])
	_check("de %d alturas, as colinas ou a montanha passam da linha dos olhos %s" % [eyes.size(), low.slice(0, 5)], low.is_empty())


func _ground_drawn(p: Vector2) -> float:
	var height: float = _plan.height_at(p)
	return maxf(height, _terrain.height_at(p)) if _plan.on_mountain(p) else height


# --- O chão ------------------------------------------------------------------

func _check_ground() -> void:
	var space := root.world_3d.direct_space_state
	# Pontos de metro em metro, em linhas que atravessam as emendas.
	var lines: Array[PackedVector2Array] = []
	for place: Rect2 in _plan.places:
		for share: float in [0.08, 0.3, 0.5, 0.7, 0.93]:
			var z := lerpf(place.end.y, place.position.y, share)
			for side: float in [-1.0, 1.0]:
				var from := Vector2(side * (place.end.x - 6.0), z)
				var to := from
				while to.length() < _plan.wall_at(to) and absf(to.x) < place.end.x + 70.0:
					to.x += side
				lines.append(PackedVector2Array([from, to]))
	for i: int in 24:
		var ahead := Heightfield.direction_of(TAU * i / 24.0)
		lines.append(PackedVector2Array([ahead * 100.0, ahead * _plan.wall_at(ahead)]))
	var steps: Array[String] = []
	var holes := 0
	var count := 0
	var worst := 0.0
	for line: PackedVector2Array in lines:
		var length := line[0].distance_to(line[1])
		var last := NAN
		for i: int in int(length / 0.5) + 1:
			var p := line[0].move_toward(line[1], i * 0.5)
			var height := _floor_at(space, p)
			count += 1
			if is_nan(height):
				holes += 1
			elif not is_nan(last):
				# Subiu muito em meio metro? Só é degrau se sobe tudo no mesmo lugar.
				var jump := 0.0
				if absf(height - last) > SMOOTH:
					for j: int in 10:
						var back := p.move_toward(line[0], j * 0.05)
						jump = maxf(jump, absf(_floor_at(space, back) - _floor_at(space, back.move_toward(line[0], 0.05))))
				worst = maxf(worst, jump)
				if jump > SMOOTH:
					steps.append("%s: %.2f" % [p.round(), jump])
			last = height
	_check("o campo tem chão em todo ponto (%d pontos, %d sem)" % [count, holes], holes == 0)
	_check("e nenhum degrau, nem na vila nem na montanha (o maior: %.2f m) %s" % [worst, steps.slice(0, 4)], steps.is_empty())
	# O desenho é o que se pisa: a malha contra a colisão.
	var apart: Array[String] = []
	var compared := 0
	for piece: Node in _field.get_children():
		if not String(piece.name).begins_with("Ground_"):
			continue
		var arrays: Array = (piece as MeshInstance3D).mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v: int in range(0, vertices.size(), 7):
			var p := _flat(vertices[v])
			if p.length() > _plan.wall_at(p) or _plan.is_covered(p) or _plan.on_mountain(p):
				continue
			compared += 1
			var height := _floor_at(space, p)
			if is_nan(height) or absf(height - vertices[v].y) > 0.06:
				apart.append("%s: %.2f no desenho, %.2f na colisão" % [p.round(), vertices[v].y, height])
	_check("o desenho do campo é o que se pisa (%d pontos) %s" % [compared, apart.slice(0, 4)], apart.is_empty() and compared > 100)


## A altura do chão num ponto, sem contar casas, troncos e muros. NAN = buraco.
func _floor_at(space: PhysicsDirectSpaceState3D, p: Vector2) -> float:
	for hit: Dictionary in _hits_under(space, p):
		var body := hit["collider"] as Node
		if body.has_meta("footstep") or String(body.name) in ["Streets", "CenterFloor"]:
			return (hit["position"] as Vector3).y
	return NAN


# --- Andar -------------------------------------------------------------------

func _check_walks() -> void:
	_walker = CharacterBody3D.new()
	_walker.collision_layer = 0
	_walker.collision_mask = 1
	var player: Node = _city.find_child("Player", true, false)
	var shape: CollisionShape3D = player.get_node("CollisionShape3D").duplicate()
	_walker.add_child(shape)
	root.add_child(_walker)
	var ends: Dictionary[String, int] = {}
	var bad: Array[String] = []
	for i: int in HEADINGS:
		_walk(Vector2.ZERO, Heightfield.direction_of(TAU * i / HEADINGS), ends, bad)
	_check("64 rumos a partir do centro: ninguém cai nem passa da mata %s %s" % [ends, bad.slice(0, 5)], bad.is_empty())
	_check("quase todos param na parede da mata (%d)" % ends.get("Edge", 0), ends.get("Edge", 0) >= HEADINGS / 2)
	ends = {}
	for place: Rect2 in _plan.places:
		for side: float in [-1.0, 1.0]:
			for share: float in [0.15, 0.5, 0.85]:
				for i: int in 8:
					var from := Vector2(side * (place.end.x + 12.0), lerpf(place.end.y, place.position.y, share))
					if from.length() < _plan.wall_at(from) - 4.0:
						_walk(from, Heightfield.direction_of(TAU * (i + 0.5) / 8.0), ends, bad)
	_check("do lado de fora da vila, na encosta, também não %s %s" % [ends, bad.slice(0, 5)], bad.is_empty())
	_walker.free()


## Anda reto até a parede. Um tronco se contorna com um passo para o lado; uma casa ou um
## poste, reaparecendo logo adiante, desde que a parede não esteja no meio. O muro de um lugar próprio e a montanha param quem anda.
func _walk(from: Vector2, ahead: Vector2, ends: Dictionary[String, int], bad: Array[String]) -> void:
	var space := root.world_3d.direct_space_state
	var body := _walker
	var start_height := _floor_at(space, from)
	body.global_position = Vector3(from.x, (0.0 if is_nan(start_height) else start_height) + 0.3, from.y)
	_free_spot(body, ahead)
	var stuck := 0
	var dodges := 0
	var walked := 0.0  # sem esbarrar em nada
	for step: int in MAX_STEPS:
		var before := _flat(body.global_position)
		body.velocity = Vector3(ahead.x, 0.0, ahead.y) * STEP / body.get_physics_process_delta_time() \
				+ Vector3.DOWN * 0.08 / body.get_physics_process_delta_time()
		body.move_and_slide()
		var at := body.global_position
		var flat := _flat(at)
		if at.y < -0.15:
			bad.append("caiu em %s" % at.round())
			return
		if flat.length() > _plan.wall_at(flat) + 1.0 and not _is_other_ground(flat):
			bad.append("passou da parede em %s" % at.round())
			return
		if (flat - before).dot(ahead) > STEP * 0.3:
			stuck = 0
			walked += STEP
			if walked > 6.0:
				dodges = 0
			continue
		stuck += 1
		if stuck < 3:
			continue
		stuck = 0
		walked = 0.0
		var wall := ""
		var is_trunk := false
		for i: int in body.get_slide_collision_count():
			var other := body.get_slide_collision(i).get_collider() as Node
			if other.name == &"Edge":
				wall = "Edge"
			elif _is_limit(other):
				wall = "lugar"
			elif String(other.name).begins_with("Trunks"):
				is_trunk = true
		if not wall.is_empty():
			ends[wall] = ends.get(wall, 0) + 1
			return
		var last := body.global_position
		if is_trunk:
			# Entre os troncos da mata fechada, parar já é o fim do caminho.
			dodges += 1
			if dodges > 8 and _plan.wall_gap(flat) < FieldPlan.WOOD_INSIDE + 2.0:
				ends["mata"] = ends.get("mata", 0) + 1
				return
			var aside := ahead.orthogonal()
			# Cada tentativa vai mais longe que a anterior: ninguém fica indo e vindo.
			for i: int in 12:
				var way := 0.8 * (1.0 + floorf((dodges + i) / 2.0)) * (1.0 if (dodges + i) % 2 == 0 else -1.0)
				var side := Vector3(aside.x, 0.0, aside.y) * way
				var here := body.global_transform.translated(Vector3.UP * 0.3)
				# Só vale o lado de onde se consegue seguir em frente.
				if not body.test_move(here, side) \
						and not body.test_move(here.translated(side), Vector3(ahead.x, 0.4, ahead.y) * 1.2):
					body.global_position += side + Vector3.UP * 0.3
					break
			continue
		body.global_position += Vector3(ahead.x, 0.0, ahead.y) * 0.5
		_free_spot(body, ahead)
		var between := PhysicsRayQueryParameters3D.create(last + Vector3.UP, body.global_position + Vector3.UP, 1)
		for i: int in 12:
			var hit := space.intersect_ray(between)
			if hit.is_empty():
				break
			if (hit["collider"] as Node).name == &"Edge":
				ends["Edge"] = ends.get("Edge", 0) + 1
				return
			between.exclude = between.exclude + [hit["rid"]]
	bad.append("não chegou a lugar nenhum (%s, rumo %s)" % [body.global_position.round(), ahead])


## O que é da vila ou da montanha não se pula.
func _is_limit(node: Node) -> bool:
	var at := node
	while at != null:
		if at.is_in_group(&"village") or at == _terrain:
			return true
		at = at.get_parent()
	return false


## Leva o corpo adiante até caber, sempre em cima do chão: numa subida, o ponto adiante
## na mesma altura ficaria dentro da terra.
func _free_spot(body: CharacterBody3D, ahead: Vector2) -> void:
	for i: int in 200:
		var ground := _floor_at(root.world_3d.direct_space_state, _flat(body.global_position))
		if not is_nan(ground):
			body.global_position.y = maxf(body.global_position.y, ground)
		if not body.test_move(body.global_transform.translated(Vector3.UP * 0.35), Vector3.ZERO):
			body.global_position.y += 0.35
			return
		body.global_position += Vector3(ahead.x, 0.0, ahead.y) * 0.5


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _check(label: String, ok: bool) -> void:
	print("%s %s" % ["OK  " if ok else "FALHA", label])
	if not ok:
		failures += 1
