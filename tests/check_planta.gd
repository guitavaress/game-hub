extends SceneTree
## Regressão da planta (15.2; desde a 15.4, em setores): compara a montagem com
## o retrato gravado antes dos setores (tests/fixtures/planta_atual.json, que
## NÃO se regrava). Os bairros só mudam de lugar: mesmos bairros, quarteirões,
## jogos, cascas, andares e paredes, e cada prédio num quarteirão do seu bairro.
## Desde a 26.5, o RPG saiu da grade: ele continua com os mesmos jogos e uma estação,
## mas não tem quarteirão, pórtico nem letreiro, e cada jogo dele fica na vila: numa casa
## ou, desde a 26.10, na estante do castelo (que não é uma casca). A cidade tem uma coluna
## reservada para o largo do portão, então a borda é a dos anéis que o SectorLayout pede.
var failures: int = 0

func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	_check_plan()
	var portrait: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/planta_atual.json"))
	for count: int in [6, 40, 200]:
		load("res://tests/fake_library.gd").install(root, count, false, true)
		var city: Node = load("res://worlds/city/city.tscn").instantiate()
		city.play_intro = false
		root.add_child(city)
		while not city.is_city_ready():
			await process_frame
		var captured: Dictionary = load("res://tests/planta_snapshot.gd").capture(city)
		# Normaliza os números para o formato do JSON histórico.
		var actual: Dictionary = JSON.parse_string(JSON.stringify(captured))
		var expected: Dictionary = portrait["cases"][str(count)]
		_check_edge(count, city, actual["half"])
		_compare_districts(count, actual, expected)
		_compare_games(count, city, actual, expected)
		_check_sectors(count, city)
		city.queue_free()
		await process_frame
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


## A borda é, exata, a do anel que o SectorLayout pede para estes quarteirões.
func _check_edge(count: int, city: Node, half: float) -> void:
	var counts: Array[int] = []
	for id: String in city._district_cells:
		counts.append((city._district_cells[id] as Array).size())
	var ring: int = SectorLayout.base_ring(counts, get_first_node_in_group(&"village") != null)
	var wanted: float = ring * CityLayout.BLOCK_PITCH + CityLayout.BLOCK_SIZE / 2.0 + CityLayout.STREET_WIDTH
	_check("%d jogos: a borda é a do anel %d (%.0f m, veio %.0f)" % [count, ring, wanted, half], is_equal_approx(half, wanted))


## Mesmos bairros, com o mesmo número de quarteirões e de jogos; cada um com
## pórtico, letreiro e pelo menos uma estação.
func _compare_districts(count: int, actual: Dictionary, expected: Dictionary) -> void:
	var same_ids: bool = actual["districts"].keys() == expected["districts"].keys()
	var same_counts: bool = same_ids
	var complete: bool = true
	for id: String in actual["districts"]:
		var mine: Dictionary = actual["districts"][id]
		var before: Dictionary = expected["districts"].get(id, {})
		var outside: bool = Profiles.district(id).place != null
		same_counts = same_counts and not before.is_empty() and mine["games"] == before["games"] \
				and mine["blocks"].size() == (0 if outside else before["blocks"].size())
		var pieces: int = 0 if outside else 12
		complete = complete and mine["gate"].size() == pieces and mine["sign"].size() == pieces and not mine["stations"].is_empty()
	_check("%d jogos: mesmos bairros" % count, same_ids)
	_check("%d jogos: mesmos quarteirões e jogos por bairro" % count, same_counts)
	_check("%d jogos: todo bairro da grade com pórtico e letreiro, e todos com estação" % count, complete)


## Cada jogo: mesmo bairro, casca, andares e parede; o lugar pode mudar, mas o
## prédio fica num quarteirão do próprio bairro.
func _compare_games(count: int, city: Node, actual: Dictionary, expected: Dictionary) -> void:
	var village := get_first_node_in_group(&"village")
	var on_shelf: int = village.get_castle().get_hall().get_games().filter(func(game: SteamGame) -> bool:
			return expected["games"].has(str(game.app_id))).size() if village != null else 0
	var same_look: bool = actual["games"].size() + on_shelf == count and expected["games"].size() == count
	var in_district: bool = true
	var shells: Dictionary = {}
	for portal: Node in get_nodes_in_group("game_portal"):
		if city.is_ancestor_of(portal):
			shells[str(portal.app_id)] = portal.get_parent()
	# 26.8: as casas da vila que sobram são de jogos da conta, com a porta apagada.
	var houses: int = village.get_plan().houses.size() if village != null else 0
	var at_home: int = mini(actual["districts"].get("rpg", {}).get("games", 0), houses)
	_check("%d jogos: %d casas da vila acesas e %d apagadas" % [count, at_home, actual["to_install"].size()],
			actual["to_install"].size() == houses - at_home
			and actual["to_install"].all(func(id: int) -> bool: return village.is_ancestor_of(shells[str(id)])))
	for app_id: String in actual["games"]:
		var mine: Dictionary = actual["games"][app_id]
		var before: Dictionary = expected["games"].get(app_id, {})
		if Profiles.district(mine["district"]).place != null:
			# 26.5: uma casa, dentro do chão da vila (e não na grade).
			var area: Rect2 = get_first_node_in_group(&"village").get_plan().area
			var at: Vector3 = shells[app_id].global_position
			same_look = same_look and mine["district"] == before.get("district", "")
			in_district = in_district and area.has_point(Vector2(at.x, at.z))
			continue
		# Desde a 15.6, o bairro com bioma troca a casca (ex.: a floresta, com arcos);
		# o retrato é de antes e não se regrava. Os outros continuam iguais.
		var keys: Array[String] = ["district", "shell", "floors", "wall"]
		var biome: BiomeSpec = Profiles.district(mine["district"]).biome
		if biome != null and not biome.shell.is_empty() and not before.is_empty():
			keys = ["district"]
			same_look = same_look and mine["shell"] == _shell_path(biome.shell)
		for key: String in keys:
			same_look = same_look and not before.is_empty() and mine[key] == before[key]
		var building: Node3D = shells[app_id]
		var cell := Vector2i(roundi(building.global_position.x / CityLayout.BLOCK_PITCH),
				roundi(building.global_position.z / CityLayout.BLOCK_PITCH))
		in_district = in_district and (city._district_cells[mine["district"]] as Array).has(cell)
	_check("%d jogos: mesmas cascas, andares e paredes" % count, same_look)
	_check("%d jogos: cada prédio no lugar do próprio bairro" % count, in_district)


## Os quarteirões montados são os do SectorLayout; as vagas têm chão; o
## território de cada bairro vira zona no mapa.
func _check_sectors(count: int, city: Node) -> void:
	var map: Node = city.get_node("CityMap")
	var areas: Array = map.get_map_data()["areas"]
	var bounds: Rect2 = map.get_map_data()["bounds"]
	var counts: Array[int] = []
	var ids: Array[String] = []
	var outside: int = -1  # o bairro da vila (26.5)
	for area: Dictionary in areas:
		if Profiles.district(area["id"]).place != null:
			outside = ids.size()
		counts.append((city._district_cells.get(area["id"], []) as Array).size())
		ids.append(area["id"])
	# Desde a 15.6, o bairro com terreno de fundo fica com a fatia no norte.
	# (O BiomeBuilder usa autoloads: no teste vai por load(), sem o nome da classe.)
	var builder: GDScript = load("res://worlds/city/biome/biome_builder.gd")
	var plan: Array[DistrictSector] = SectorLayout.plan(counts, builder.focus_index(ids), [], outside)
	var rings: Array[DistrictSector] = CityLayout.ring_plan(counts)
	var same_blocks: bool = plan.size() == areas.size()
	var zones_ok: bool = same_blocks
	var vacant_ok: bool = same_blocks
	var vacant: int = 0
	var moved: bool = false
	for i: int in mini(plan.size(), areas.size()):
		var id: String = areas[i]["id"]
		var blocks: Array = city._district_cells.get(id, [])
		same_blocks = same_blocks and blocks == plan[i].blocks
		# A montanha (15.9) também é zona, mas fica fora da mureta: aqui só a cidade.
		var town: Array = map.zone_rects(id).filter(func(r: Rect2) -> bool: return bounds.encloses(r))
		zones_ok = zones_ok and town.size() == plan[i].territory.size()
		for cell: Vector2i in plan[i].territory:
			zones_ok = zones_ok and map.zone_rects(id).has(map.block_rect(cell))
			if blocks.has(cell) or i == outside:  # o largo do portão é só neve
				continue
			vacant += 1
			vacant_ok = vacant_ok and city.get_node_or_null("Vacant_%s_%d_%d" % [id, cell.x, cell.y]) != null
		moved = moved or plan[i].blocks != rings[i].blocks
	_check("%d jogos: quarteirões = os do SectorLayout" % count, same_blocks)
	_check("%d jogos: o território de cada bairro vira zona no mapa" % count, zones_ok)
	_check("%d jogos: as %d vagas têm chão" % [count, vacant], vacant_ok)
	if count == 200:
		_check("200 jogos: os bairros mudaram de lugar (setores ligados)", moved)


func _check_plan() -> void:
	_check("plano vazio", CityLayout.ring_plan([]).is_empty())
	var counts: Array[int] = [1, 0, 2, 15]
	var plan: Array[DistrictSector] = CityLayout.ring_plan(counts)
	var cells: Array[Vector2i] = []
	var sizes_ok: bool = plan.size() == counts.size()
	for i: int in plan.size():
		sizes_ok = sizes_ok and plan[i].blocks.size() == counts[i] and plan[i].territory == plan[i].blocks
		cells.append_array(plan[i].blocks)
	_check("contagens por bairro e territórios preservados", sizes_ok)
	_check("concatenação preserva os anéis e sua ordem", cells == CityLayout.block_cells(18))
	plan[0].territory.clear()
	_check("território não altera blocos nem outro bairro", plan[0].blocks.size() == 1 and plan[2].territory.size() == 2)
	var sector: DistrictSector = DistrictSector.new()
	sector.territory = [Vector2i(0, -1), Vector2i(2, 0), Vector2i(-2, 1)]
	_check("borda no anel externo", sector.border_cells() == [Vector2i(2, 0), Vector2i(-2, 1)])
	_check("território sem borda da cidade", sector.border_cells(3).is_empty())


## O script da casca pelo nome do perfil (o mesmo mapa do city.gd).
static func _shell_path(kind: String) -> String:
	return "res://components/portal_shell/arch_shell.gd" if kind == "arch" else "res://worlds/city/city_building.gd"


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
