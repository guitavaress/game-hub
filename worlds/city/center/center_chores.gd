class_name CenterChores
extends RefCounted
## A VIDA DA PRAÇA (Fase 28.11): onde os robozinhos varrem folhas e jogam milho, onde os pombos
## pousam de dia e dormem de noite, e onde o cachorro cheira e descansa. Só contas, nenhum nó:
## tudo é perguntado ao CenterPlan e ao CenterStops.
##
## Regras de espaço na praça:
##   - A volta principal dos amigos ocupa o anel de CenterStops.WALK_RADIUS ± WALK_HALF (4,6 a 7,4 m).
##     Todas as tarefas, cheiradas e descansos ficam fora desse anel e longe das paradas.
##   - Os pontos de pouso dos pombos ficam nos cinco vãos abertos em volta da fonte (r ~ 8,6 m), com
##     2,4 m livres em volta e centro médio a menos de 1,0 m de (0, 0): assim a órbita no ar (raio
##     até 7,5 m, altura 4,6 a 7,4 m) passa sempre dentro do cilindro livre de 9,0 m, sem tocar nas
##     copas das cinco árvores (borda interna >= 9,02 m) nem nos toldos e sacadas.
##   - O milho cai a CORN_THROW (>= 2,0 m) à frente do robozinho: os pombos não pousam a menos de
##     1 m dele, então a roda de grãos fica livre para o bando inteiro comer.

## Distância do robozinho até onde o punhado de milho cai no chão (m; precisa ser >= 2,0 m).
const CORN_THROW: float = 2.3
## Folga até a linha das fachadas para considerar chão aberto na praça (m).
const WALL_MARGIN: float = 0.55
## Folga do corpo para a consulta "este chão está livre?" dos pombos e do cachorro (m).
const PIGEON_ROOM: float = 0.22
const DOG_ROOM: float = 0.36
## Folga mínima entre tarefas/pontos fixos e as paradas dos amigos (m).
const STOP_APART: float = 1.55
const CHORE_APART: float = 1.7
## Quantas tarefas de varrer folhas se espalham pela praça.
const LEAF_CHORES: int = 7
## Raio onde o cachorro senta e deita perto da fonte (fora da beira de 3,1 m e dentro da volta de 4,6 m).
const DOG_REST_RADIUS: float = 3.95
## Distância do nariz/corpo do cachorro ao objeto que ele cheira (m).
const DOG_SNIFF_GAP: float = 0.45

static var _leaf_pile: Mesh

var place: FriendPlace
var chores: Array[Caretakers.Chore] = []
var pigeon_points: PackedVector3Array = PackedVector3Array()
var pigeon_ledges: Array[Transform3D] = []
var dog_sniffs: Array[Transform3D] = []
var dog_rests: Array[Transform3D] = []
var _people: PackedVector3Array = PackedVector3Array()
var _plaza_pieces: Array[CenterPlan.Piece] = []
var _plaza_invs: Array[Transform3D] = []
var _corn_index: int = 0
var _leaf_candidates: Array[Transform3D] = []
var _leaf_chosen: PackedVector3Array = PackedVector3Array()
var _leaf_deg: int = 0


static func create(plan: CenterPlan, stops: FriendPlace = null) -> CenterChores:
	var made := begin(plan, stops)
	made.plan_pigeons(plan)
	while made.plan_corn_next(plan):
		pass
	while made.plan_leaves_next(plan):
		pass
	made.plan_dog(plan)
	return made


## Começa o planejamento em pedaços (um por quadro no Center.build_next).
static func begin(plan: CenterPlan, stops: FriendPlace = null) -> CenterChores:
	var made := CenterChores.new()
	made.place = stops if stops != null else CenterStops.publish(plan)
	made._people = _stop_points(made.place)
	for piece: CenterPlan.Piece in plan.pieces():
		if Vector2(piece.place.origin.x, piece.place.origin.z).length() <= CenterPlan.PLAZA_RADIUS + 8.0:
			made._plaza_pieces.append(piece)
			made._plaza_invs.append(piece.place.affine_inverse())
	return made


func plan_pigeons(plan: CenterPlan) -> void:
	_choose_pigeon_points(plan, _people)
	_choose_pigeon_ledges(plan)


## Um ponto de milho por passo. Verdadeiro enquanto ainda falta algum.
func plan_corn_next(plan: CenterPlan) -> bool:
	if _corn_index >= pigeon_points.size():
		return false
	_choose_corn_for_patch(plan, _people, pigeon_points[_corn_index])
	_corn_index += 1
	return _corn_index < pigeon_points.size()


## Primeiro junta os candidatos de folhas (90° por passo); depois escolhe um por passo.
func plan_leaves_next(plan: CenterPlan) -> bool:
	if _leaf_deg < 360:
		_gather_leaf_candidates(plan, _people, _leaf_deg, mini(_leaf_deg + 90, 360))
		_leaf_deg += 90
		return _leaf_deg < 360 or not _leaf_candidates.is_empty()
	if _leaf_chosen.size() >= LEAF_CHORES or _leaf_candidates.is_empty():
		return false
	return _pick_next_leaf_chore(plan, _people) and _leaf_chosen.size() < LEAF_CHORES and not _leaf_candidates.is_empty()


func plan_dog(plan: CenterPlan) -> void:
	_choose_dog_spots(plan, _people)


## Resposta para "este ponto do chão da praça está livre de construção?" (com "spot" primeiro para
## ligar direto com Callable.bind(plan, room)). Pessoas não entram: cada bicho já as vê.
static func is_floor_free(spot: Vector3, plan: CenterPlan, room: float) -> bool:
	if Vector2(spot.x, spot.z).length() > CenterPlan.PLAZA_RADIUS - WALL_MARGIN - room:
		return false
	return plan.piece_at(spot, room) == null


## Versão rápida para o planejamento: olha só as peças da praça (inverso pré-calculado) e para na primeira que encosta.
func _is_plaza_free(spot: Vector3, room: float) -> bool:
	if Vector2(spot.x, spot.z).length() > CenterPlan.PLAZA_RADIUS - WALL_MARGIN - room:
		return false
	for i: int in _plaza_pieces.size():
		if _piece_dist(i, spot) <= room:
			return false
	return true


func _piece_dist(index: int, point: Vector3) -> float:
	var piece := _plaza_pieces[index]
	var local := _plaza_invs[index] * point
	var flat := Vector2(local.x, local.z)
	if piece.radius > 0.0:
		return maxf(flat.length() - piece.radius, 0.0)
	var nearest := INF
	for rect: Rect2 in piece.rects:
		nearest = minf(nearest, flat.distance_to(flat.clamp(rect.position, rect.end)))
	return nearest


## O monte de folhas secas que a vassoura junta na praça (raio e altura ~1, escalado pelos Caretakers).
static func leaf_pile() -> Mesh:
	if _leaf_pile != null:
		return _leaf_pile
	var base := (VillageKit.mound().duplicate() as ArrayMesh)
	var maps := CityDecor.pbr_textures("Grass001")
	var earth := StandardMaterial3D.new()
	earth.albedo_texture = maps["albedo"]
	earth.normal_enabled = true
	earth.normal_texture = maps["normal"]
	earth.albedo_color = Color(0.64, 0.42, 0.18)
	earth.roughness = 0.92
	earth.uv1_scale = Vector3(2.2, 2.2, 2.2)
	base.surface_set_material(0, earth)

	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	leaves.set_material(VillageKit.leaf_material(Color(0.80, 0.50, 0.18)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2811
	var card := QuadMesh.new()
	card.size = Vector2(0.42, 0.42)
	for i: int in 18:
		var away := sqrt((i + 0.4) / 18.0) * 0.82
		var angle := i * 2.39996 + rng.randf_range(-0.18, 0.18)
		var at := Vector2(cos(angle), sin(angle)) * away
		var dome := pow(maxf(1.0 - at.length_squared(), 0.0), 2.0) * 0.92 + 0.05
		var turn := Basis(Vector3.UP, rng.randf() * TAU) \
				* Basis(Vector3.RIGHT, -PI / 2.0 + rng.randf_range(-0.32, 0.32)) \
				* Basis(Vector3.FORWARD, rng.randf_range(-0.28, 0.28))
		leaves.append_from(card, 0, Transform3D(turn, Vector3(at.x, dome, at.y)))
	_leaf_pile = leaves.commit(base)
	return _leaf_pile


# --- Os pombos ---------------------------------------------------------------------

## Um ponto de pouso em cada um dos cinco setores de 72 graus, fora da volta e com 2,4 m livres.
## Como os cinco formam um pentágono em volta da fonte, o meio deles fica perto de (0, 0).
func _choose_pigeon_points(plan: CenterPlan, people: PackedVector3Array) -> void:
	var ground := place.ground
	var loop_outer := CenterStops.WALK_RADIUS + CenterStops.WALK_HALF
	for sector: int in 5:
		var center_deg := sector * 72.0 + 18.0
		var best := Vector3.INF
		var best_score := -INF
		for offset_deg: int in range(-24, 27, 3):
			var heading := deg_to_rad(center_deg + offset_deg)
			var dir := Vector3(sin(heading), 0.0, -cos(heading))
			for radius: float in [8.2, 8.5, 7.9]:
				var spot := dir * radius + Vector3.UP * ground
				if radius < loop_outer + 0.45:
					continue
				if _nearest(spot, pigeon_points) < 4.5:
					continue
				var clear_stop := _nearest(spot, people)
				if clear_stop < 1.8:
					continue
				if not _is_plaza_free(spot, PigeonFlock.PATCH + 0.22):
					continue
				var clear_piece := _piece_clearance(spot)
				var score := minf(clear_piece, 4.5) + minf(clear_stop, 3.5) * 0.6 - absf(radius - 8.2) * 0.4
				if score > best_score:
					best_score = score
					best = spot
		if best.is_finite():
			pigeon_points.append(best)


## Quatro lugares nos beirais das arcadas da praça (sem árvore nem boca de metrô na frente), com +Z
## apontando para fora (para a fonte).
func _choose_pigeon_ledges(plan: CenterPlan) -> void:
	var rail_mesh := CenterKit.mesh(&"Prop_MetalFence_Simple")
	var rail_top := (rail_mesh.get_aabb().end.y * CenterHouse.RAIL_SCALE.y) if rail_mesh != null else 0.34
	# Primeiro as arcadas sem grade (cornija aberta de pedra); se precisar, o alto do corrimão da sacada.
	for with_balcony: bool in [false, true]:
		for facade: CenterPlan.Facade in plan.facades:
			if not facade.has_arcade or facade.has_balcony != with_balcony:
				continue
			# A fachada recuada atrás do metrô fica fora do anel principal da praça.
			if facade.place.origin.length() > CenterPlan.PLAZA_RADIUS + 0.5:
				continue
			var height := CenterKit.ARCADE_BALCONY.x + (rail_top if with_balcony else 0.0)
			var out_z := CenterHouse.RAIL_OUT if with_balcony else (CenterKit.ARCADE_BALCONY.y - 0.14)
			var half := facade.size.x / 2.0 - 0.7
			var x := -half
			while x <= half + 0.01 and pigeon_ledges.size() < PigeonFlock.COUNT_NIGHT:
				var ledge := facade.place * Transform3D(Basis.IDENTITY, Vector3(x, height, out_z))
				if _is_sky_open_to_ledge(plan, ledge.origin) and _nearest_transform(ledge.origin, pigeon_ledges) >= 0.72:
					pigeon_ledges.append(ledge)
				x += 0.78
			if pigeon_ledges.size() >= PigeonFlock.COUNT_NIGHT:
				return


## A descida da órbita até o beiral não atravessa nenhuma copa de árvore da praça.
static func _is_sky_open_to_ledge(plan: CenterPlan, ledge: Vector3) -> bool:
	var from := Vector2.ZERO
	var to := Vector2(ledge.x, ledge.z)
	for tree: CenterPlan.Piece in plan.trees:
		var trunk := Vector2(tree.place.origin.x, tree.place.origin.z)
		var closest := Geometry2D.get_closest_point_to_segment(trunk, from, to)
		if trunk.distance_to(closest) < tree.crown + 0.9:
			return false
	return true


# --- Os robozinhos (milho e folhas) ------------------------------------------------

## Perto de um ponto de pouso dos pombos, um lugar onde o robozinho fica fora da volta e joga o
## milho a CORN_THROW (>= 2 m) em chão aberto.
func _choose_corn_for_patch(_plan: CenterPlan, people: PackedVector3Array, patch: Vector3) -> void:
	var ground := place.ground
	var loop_outer := CenterStops.WALK_RADIUS + CenterStops.WALK_HALF + 0.8
	var best_spot := Transform3D.IDENTITY
	var best_target := Vector3.INF
	var best_score := -INF
	for target_turn: int in range(0, 360, 60):
		for target_off: float in [0.0, 0.5]:
			if target_off == 0.0 and target_turn > 0:
				continue
			var target := patch + Vector3(sin(deg_to_rad(target_turn)), 0.0, cos(deg_to_rad(target_turn))) * target_off
			target.y = ground
			var target_r := Vector2(target.x, target.z).length()
			if target_r < loop_outer - 0.35 or target_r > 8.55 or _nearest(target, people) < 1.35:
				continue
			if not _is_plaza_free(target, 1.25):
				continue
			for stand_deg: int in range(0, 360, 30):
				var dir := Vector3(sin(deg_to_rad(stand_deg)), 0.0, cos(deg_to_rad(stand_deg)))
				var stand := target + dir * CORN_THROW
				stand.y = ground
				var radius := Vector2(stand.x, stand.z).length()
				if radius < loop_outer or radius > CenterPlan.PLAZA_RADIUS - 1.6:
					continue
				var near_stop := _nearest(stand, people)
				if near_stop < STOP_APART or _nearest_chore(stand) < 4.2:
					continue
				if 3.0 + minf(near_stop, 3.5) <= best_score:
					continue
				var clear_piece := _piece_clearance(stand)
				if clear_piece <= 0.75:
					continue
				var score := minf(clear_piece, 3.0) + minf(near_stop, 3.5)
				if score <= best_score:
					continue
				if not place.is_open(stand) or not _is_plaza_free(stand.lerp(target, 0.5), 0.5):
					continue
				if not _has_clean_approach(stand, people):
					continue
				best_score = score
				var to_corn := target - stand
				best_spot = Transform3D(Basis(Vector3.UP, atan2(to_corn.x, to_corn.z)), stand)
				best_target = target
	if best_target.is_finite():
		chores.append(Caretakers.Chore.create(Caretakers.Kind.CORN, best_spot, best_target))


## Pontos de varrer folhas perto dos canteiros das árvores e da borda de pedra, sempre fora da volta
## e com espaço à frente para o monte de folhas crescer sem entrar em nada.
func _gather_leaf_candidates(_plan: CenterPlan, people: PackedVector3Array, from_deg: int, to_deg: int) -> void:
	var ground := place.ground
	var loop_outer := CenterStops.WALK_RADIUS + CenterStops.WALK_HALF + 0.9
	for deg: int in range(from_deg, to_deg, 15):
		var angle := deg_to_rad(deg)
		var out := Vector3(sin(angle), 0.0, -cos(angle))
		for radius: float in [10.0, 11.4, 12.8, 13.9]:
			var origin := out * radius + Vector3.UP * ground
			if radius < loop_outer or _nearest(origin, people) < STOP_APART or _nearest_chore(origin) < CHORE_APART:
				continue
			if not _is_plaza_free(origin, 0.75) or not place.is_open(origin):
				continue
			for yaw_off: float in [0.55, -0.55, PI * 0.5, -PI * 0.5]:
				var basis := Basis(Vector3.UP, atan2(out.x, out.z) + yaw_off)
				var spot := Transform3D(basis, origin)
				var pile := spot * Vector3(0.0, 0.0, Caretakers.PILE_FROM)
				if Vector2(pile.x, pile.z).length() < loop_outer - 0.2:
					continue
				if _nearest(pile, people) >= 1.25 and _nearest_chore(pile) >= 1.35 and _is_plaza_free(pile, 0.55):
					_leaf_candidates.append(spot)
					break


func _pick_next_leaf_chore(plan: CenterPlan, people: PackedVector3Array) -> bool:
	while not _leaf_candidates.is_empty():
		var best_index := -1
		var best_gap := -INF
		for i: int in _leaf_candidates.size():
			var origin := _leaf_candidates[i].origin
			# Prefere perto das árvores da praça e bem espalhado em volta da roda.
			var tree_bonus := 0.0
			for tree: CenterPlan.Piece in plan.trees:
				tree_bonus = maxf(tree_bonus, 3.0 - clampf(_flat(origin, tree.place.origin) - 2.4, 0.0, 3.0))
			var spread := 18.0 if _leaf_chosen.is_empty() else _nearest(origin, _leaf_chosen)
			if spread < 5.2:
				continue
			var score := spread + tree_bonus * 0.35
			if score > best_gap:
				best_gap = score
				best_index = i
		if best_index < 0:
			return false
		var picked := _leaf_candidates[best_index]
		_leaf_candidates.remove_at(best_index)
		if not _has_clean_approach(picked.origin, people):
			continue
		chores.append(Caretakers.Chore.create(Caretakers.Kind.LEAVES, picked))
		_leaf_chosen.append(picked.origin)
		return true
	return false


# --- O cachorro --------------------------------------------------------------------

## Perto da fonte para sentar e deitar (fora dos 4 lugares dos amigos e dentro do anel da volta),
## e nos canteiros, postes e costas dos bancos para cheirar.
func _choose_dog_spots(plan: CenterPlan, people: PackedVector3Array) -> void:
	var ground := place.ground
	var loop_outer := CenterStops.WALK_RADIUS + CenterStops.WALK_HALF + 0.8
	var rest_origins := PackedVector3Array()
	for deg: int in range(0, 360, 12):
		var angle := deg_to_rad(deg)
		var out := Vector3(sin(angle), 0.0, -cos(angle))
		var origin := out * DOG_REST_RADIUS + Vector3.UP * ground
		if _nearest(origin, people) < STOP_APART or _nearest(origin, rest_origins) < 2.1:
			continue
		if not _is_plaza_free(origin, 0.55):
			continue
		dog_rests.append(Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), origin))
		rest_origins.append(origin)

	var sniff_candidates: Array[Transform3D] = []
	for tree: CenterPlan.Piece in plan.trees:
		var toward := -Vector3(tree.place.origin.x, 0.0, tree.place.origin.z).normalized()
		for deg: int in [-40, 0, 40]:
			var out := toward.rotated(Vector3.UP, deg_to_rad(deg))
			var origin := tree.place.origin + out * (CenterPlan.PLANTER_RADIUS + DOG_SNIFF_GAP)
			origin.y = ground
			var to_tree := tree.place.origin - origin
			sniff_candidates.append(Transform3D(Basis(Vector3.UP, atan2(to_tree.x, to_tree.z)), origin))
	for bench: CenterPlan.Piece in plan.benches:
		for side: float in [-1.0, 1.0]:
			var arm := bench.place * Transform3D(Basis(Vector3.UP, -side * PI / 2.0),
					Vector3(side * (CenterPlan.BENCH_RECT.size.x / 2.0 + DOG_SNIFF_GAP), 0.0, 0.0))
			arm.origin.y = ground
			sniff_candidates.append(arm)
	for lamp: CenterPlan.Piece in plan.lamps:
		var toward := -Vector3(lamp.place.origin.x, 0.0, lamp.place.origin.z).normalized()
		for deg: int in [-45, 0, 45]:
			var out := toward.rotated(Vector3.UP, deg_to_rad(deg))
			var origin := lamp.place.origin + out * (CenterPlan.LAMP_RADIUS + DOG_SNIFF_GAP)
			origin.y = ground
			var to_lamp := lamp.place.origin - origin
			sniff_candidates.append(Transform3D(Basis(Vector3.UP, atan2(to_lamp.x, to_lamp.z)), origin))

	var sniff_origins := PackedVector3Array()
	for candidate: Transform3D in sniff_candidates:
		var origin := candidate.origin
		var radius := Vector2(origin.x, origin.z).length()
		if radius < loop_outer or radius > CenterPlan.PLAZA_RADIUS - 1.3:
			continue
		if _nearest(origin, people) < STOP_APART or _nearest_chore(origin) < 1.35 or _nearest(origin, sniff_origins) < 2.0:
			continue
		if not _is_plaza_free(origin, DOG_ROOM + 0.06):
			continue
		if not _has_dog_exit_both_sides(candidate):
			continue
		dog_sniffs.append(candidate)
		sniff_origins.append(origin)


## O cachorro chega e sai de lado (SNIFF_TURNS): os dois lados e a linha até os dois sentidos da volta
## precisam estar livres de construção para ele nunca entrar num beco sem saída.
func _has_dog_exit_both_sides(candidate: Transform3D) -> bool:
	var along := place.path.get_closest_offset(Vector3(candidate.origin.x, 0.0, candidate.origin.z))
	for side: float in [-1.0, 1.0]:
		var flank := candidate * Vector3(side * 0.65, 0.0, -0.3)
		if not _is_plaza_free(flank, DOG_ROOM + 0.08):
			return false
		for dir_sign: float in [-1.0, 1.0]:
			var gate := place._on_floor(place._sample(along + 2.4 * dir_sign))
			for step: int in range(1, 9):
				if not _is_plaza_free(flank.lerp(gate, step / 8.0), DOG_ROOM + 0.10):
					return false
	return true


# --- Contas de distância -----------------------------------------------------------

static func _stop_points(stops: FriendPlace) -> PackedVector3Array:
	var points := PackedVector3Array()
	for stop: FriendPlace.Stop in stops.stops:
		for spot: Transform3D in stop.spots:
			points.append(spot.origin)
		for entry: Vector3 in stop.entries:
			points.append(entry)
	return points


func _nearest_chore(point: Vector3) -> float:
	var best := INF
	for chore: Caretakers.Chore in chores:
		best = minf(best, _flat(point, chore.spot.origin))
		if chore.target.is_finite():
			best = minf(best, _flat(point, chore.target))
	return best


## Garante que a ligação de ida e volta entre a volta principal e este ponto não passa rente a nenhuma parada.
func _has_clean_approach(origin: Vector3, people: PackedVector3Array) -> bool:
	var out := Vector3(origin.x, 0.0, origin.z).normalized()
	var opposite := -out * CenterStops.WALK_RADIUS + Vector3.UP * place.ground
	var go := place.route(opposite, origin)
	var back := place.route(origin, opposite)
	if go == null or back == null:
		return false
	var check_people := PackedVector3Array()
	for person: Vector3 in people:
		if person.distance_squared_to(opposite) > 1.69 and person.distance_squared_to(origin) > 1.69:
			check_people.append(person)
	var walked := 0.0
	while walked <= go.length:
		var a := go.at(walked).origin
		var b := back.at(go.length - walked).origin
		for person: Vector3 in check_people:
			if a.distance_squared_to(person) < 0.4096 or b.distance_squared_to(person) < 0.4096:
				return false
		walked += 0.8
	return true


func _piece_clearance(point: Vector3) -> float:
	var best := CenterPlan.PLAZA_RADIUS - WALL_MARGIN - Vector2(point.x, point.z).length()
	for i: int in _plaza_pieces.size():
		best = minf(best, _piece_dist(i, point))
	return best


static func _nearest(point: Vector3, others: PackedVector3Array) -> float:
	var best := INF
	for other: Vector3 in others:
		best = minf(best, _flat(point, other))
	return best


static func _nearest_transform(point: Vector3, others: Array[Transform3D]) -> float:
	var best := INF
	for other: Transform3D in others:
		best = minf(best, _flat(point, other.origin))
	return best


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
