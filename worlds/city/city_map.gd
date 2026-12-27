class_name CityMap
extends Node
## A PLANTA da cidade como dado (Fase 8): quem ocupa cada quarteirão, onde
## ficam o pórtico de cada bairro e a praça. Quem desenha mapas (minimapa,
## mapa grande, bússola) não conhece a cidade: pergunta a quem estiver no
## grupo "world_map" (regras 1 e 2 do AGENTS.md). Cada mundo publica a sua
## planta; um bioma futuro faz o mesmo.
##
## Tudo é em metros no plano do chão: Vector2(x, z), norte = -Z.
##
## get_map_data() devolve:
##   {"bounds": Rect2,                      a cidade: um quadrado que vai até a mureta
##    "extent": Rect2,                      tudo o que o mapa grande mostra: a cidade e, se
##                                          houver, o bairro que mora fora dela (26.9)
##    "plaza":  Rect2,                      a praça
##    "areas":  [{"id", "name", "color", "neon", "games": int,
##                "rects": Array[Rect2],    quarteirões (com meia rua em volta)
##                "zones": Array[Rect2],    o território todo: quarteirões e vagas (Fase 15.4)
##                                          e a montanha atrás da mureta (15.9, fora de "bounds")
##                "gate": Vector2,          pórtico (Vector2.INF = sem)
##                "place": Dictionary}],    só do bairro que mora fora da grade (veja set_place);
##                                          vazio nos outros
##    "gap": float,                         largura das ruas (quem desenha encolhe os retângulos)
##    "landmarks": [{"kind", "name", "pos": Vector2, "color"}]}   marcos: "metro" (estações), "home" (porta de casa), "marco" (torre do relógio),
##                                                                 "trilha" (a entrada da trilha da montanha, 15.9.3)

const PLAZA_NAME: String = "Praça"
## O caminho da vila vai para o mapa em pontos de tantos em tantos metros.
const PATH_STEP: float = 3.0

var _bounds: Rect2 = Rect2()
var _plaza: Rect2 = Rect2()
## Bairros na ordem em que apareceram (a ordem do mundo).
var _areas: Array[Dictionary] = []
var _area_index: Dictionary[String, int] = {}
var _landmarks: Array[Dictionary] = []
## A planta de cada bairro que mora fora da grade, por id.
var _plans: Dictionary[String, VillagePlan] = {}


func _ready() -> void:
	add_to_group("world_map")


## Limites do mapa: um quadrado de "half" metros do centro até a borda.
func set_bounds(half: float) -> void:
	_bounds = Rect2(-half, -half, half * 2.0, half * 2.0)
	_plaza = block_rect(Vector2i.ZERO)


## A área de um quarteirão: ele e metade da rua em volta. Os quarteirões
## vizinhos se encostam sem se sobrepor, então todo ponto da cidade pertence
## a no máximo um deles.
static func block_rect(cell: Vector2i) -> Rect2:
	var center := CityLayout.block_center(cell)
	var half := CityLayout.BLOCK_PITCH / 2.0
	return Rect2(center.x - half, center.z - half, CityLayout.BLOCK_PITCH, CityLayout.BLOCK_PITCH)


## Um quarteirão do bairro "id" (com "games" jogos nele).
func add_block(id: String, cell: Vector2i, games: int) -> void:
	var area := _area(id)
	area["games"] = int(area["games"]) + games
	(area["rects"] as Array[Rect2]).append(block_rect(cell))


## Troca a contagem do bairro "id": na vila, ela muda com a cidade aberta (26.8.1).
func set_games(id: String, games: int) -> void:
	_area(id)["games"] = games


## Uma ZONA do bairro "id": um pedaço do território dele (quarteirão ou vaga;
## na Fase 15.9, também a montanha). O clima e a névoa do bairro valem nas
## zonas. O título do bairro não: ele continua só nos quarteirões (area_id_at).
func add_zone(id: String, cell: Vector2i) -> void:
	add_zone_rect(id, block_rect(cell))


## Uma zona com forma livre (a montanha da 15.9, atrás da mureta).
func add_zone_rect(id: String, rect: Rect2) -> void:
	(_area(id)["zones"] as Array[Rect2]).append(rect)


## As zonas do bairro (vazio = o bairro não existe).
func zone_rects(id: String) -> Array[Rect2]:
	if not _area_index.has(id):
		return [] as Array[Rect2]
	return _areas[_area_index[id]]["zones"]


## O bairro "id" mora fora da grade (26.9): o mapa mostra o lugar dele a partir da
## planta. A área ganha em "place":
##   {"area": Rect2, "path": PackedVector2Array, "castle": Vector2,
##    "houses": [{"pos": Vector2, "lit": bool}]}   uma por casa COM jogo (veja _house_marks)
func set_place(id: String, plan: VillagePlan) -> void:
	_plans[id] = plan
	add_zone_rect(id, plan.area)
	set_gate(id, _flat(plan.gate.place.origin))
	var path := PackedVector2Array()
	var steps := ceili(plan.path.get_baked_length() / PATH_STEP)
	for i: int in steps + 1:
		path.append(_flat(plan.path.sample_baked(plan.path.get_baked_length() * i / steps)))
	_area(id)["place"] = {"area": plan.area, "path": path, "castle": _flat(plan.castle.place.origin),
			"houses": [] as Array[Dictionary]}


## As casas com jogo, lidas AGORA das portas que existem: quem mora em cada casa e se
## ela está acesa pode mudar com a cidade aberta. Casa de cenário não tem porta, e os jogos
## da estante do castelo ficam todos no símbolo dele.
func _house_marks(plan: VillagePlan) -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	for node: Node in get_tree().get_nodes_in_group("game_portal"):
		var portal := node as GamePortal
		if portal == null or portal.app_id <= 0 or not plan.area.has_point(_flat(portal.global_position)):
			continue
		for lot: VillagePlan.Lot in plan.houses:
			var local := lot.place.affine_inverse() * portal.global_position
			if absf(local.x) <= lot.size.x / 2.0 and absf(local.z) <= lot.size.y / 2.0:
				marks.append({"pos": _flat(lot.place.origin), "lit": portal.get_state() == GamePortal.State.READY})
				break
	return marks


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


## O id do bairro cuja zona contém o ponto (x, z) ("" = praça, rua de fora ou nada).
func zone_id_at(position: Vector3) -> String:
	var point := Vector2(position.x, position.z)
	for area in _areas:
		for rect: Rect2 in area["zones"]:
			if rect.has_point(point):
				return area["id"]
	return ""


## A área do bairro "id", criada na primeira vez (na ordem do mundo).
func _area(id: String) -> Dictionary:
	if not _area_index.has(id):
		_area_index[id] = _areas.size()
		_areas.append({
			"id": id,
			"name": GameCategories.get_category_name(id),
			"color": GameCategories.get_category_color(id),
			"neon": GameCategories.get_neon_color(id),
			"games": 0,
			"rects": [] as Array[Rect2],
			"zones": [] as Array[Rect2],
			"gate": Vector2.INF,
			"place": {},
		})
	return _areas[_area_index[id]]


## Onde fica o pórtico do bairro.
func set_gate(id: String, position: Vector2) -> void:
	if _area_index.has(id):
		_areas[_area_index[id]]["gate"] = position


## Um ponto de interesse ("metro" para estação, "home" para a porta de casa,
## "marco" para um ponto alto como a torre do relógio, "trilha" para a
## entrada da trilha da montanha).
func add_landmark(kind: String, landmark_name: String, position: Vector2, color: Color) -> void:
	_landmarks.append({"kind": kind, "name": landmark_name, "pos": position, "color": color})


## Um marco que anda (Fase 23.2: a casa muda de endereço): troca o primeiro
## marco deste tipo, no mesmo lugar da lista (a ordem de desenho não muda), ou
## acrescenta, se ainda não houver.
func set_landmark(kind: String, landmark_name: String, position: Vector2, color: Color) -> void:
	for landmark: Dictionary in _landmarks:
		if landmark["kind"] == kind:
			landmark["name"] = landmark_name
			landmark["pos"] = position
			landmark["color"] = color
			return
	add_landmark(kind, landmark_name, position, color)


func get_map_data() -> Dictionary:
	var extent := _bounds
	for id: String in _plans:
		extent = extent.merge(_plans[id].area)
		_area(id)["place"]["houses"] = _house_marks(_plans[id])
	return {"bounds": _bounds, "extent": extent, "plaza": _plaza, "areas": _areas, "landmarks": _landmarks,
			"gap": CityLayout.STREET_WIDTH}


## Quantos jogos o bairro tem (0 = não existe, ou só tem jogos para instalar).
func area_games(id: String) -> int:
	return int(_areas[_area_index[id]]["games"]) if _area_index.has(id) else 0


## O id do bairro no ponto (x, z) do mundo ("" = praça, rua de fora ou nada).
func area_id_at(position: Vector3) -> String:
	var point := Vector2(position.x, position.z)
	for area in _areas:
		for rect: Rect2 in area["rects"]:
			if rect.has_point(point):
				return area["id"]
	for id: String in _plans:
		if _plans[id].area.has_point(point):
			return id
	return ""


## O nome para mostrar no ponto: o bairro, "Praça" ou "" (fora do mapa).
func area_name_at(position: Vector3) -> String:
	var id := area_id_at(position)
	if not id.is_empty():
		return _areas[_area_index[id]]["name"]
	if _plaza.has_point(Vector2(position.x, position.z)):
		return PLAZA_NAME
	return ""
