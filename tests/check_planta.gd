extends SceneTree
## Regressão da planta (15.2): compara a montagem com o retrato gravado antes dos setores
## (tests/fixtures/planta_atual.json, que NÃO se regrava). Os bairros só mudam de lugar:
## mesmos bairros, quarteirões, jogos, cascas, andares e paredes, e cada prédio num
## quarteirão do seu bairro. Desde a 26.5, o RPG saiu da grade: ele continua com os mesmos
## jogos e uma estação, mas não tem quarteirão nem pórtico, e cada jogo dele fica na vila:
## numa casa ou, desde a 26.10, na estante do castelo (que não é uma casca).
## Desde a 28.3, os quarteirões são os da estrela (SectorLayout), nas pontas do centro.
var failures: int = 0

func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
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
		_compare_districts(count, actual, expected)
		_compare_games(count, city, actual, expected)
		_check_star(count, city)
		city.queue_free()
		await process_frame
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


## Mesmos bairros, com o mesmo número de quarteirões e de jogos; cada um com
## pórtico e pelo menos uma estação.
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
		complete = complete and mine["gate"].size() == pieces and not mine["stations"].is_empty()
	_check("%d jogos: mesmos bairros" % count, same_ids)
	_check("%d jogos: mesmos quarteirões e jogos por bairro" % count, same_counts)
	_check("%d jogos: todo bairro da grade com pórtico, e todos com estação" % count, complete)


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


## Pergunta à cidade montada, sem refazer a conta dela: as portas de cada bairro estão nos
## quarteirões dele, eles ficam na fatia da ponta dele, fora do chão guardado para a vila e a
## montanha, e são eles as zonas do bairro no mapa.
func _check_star(count: int, city: Node) -> void:
	var map: Node = city.get_node("CityMap")
	var categories := root.get_node("GameCategories")
	var door_cells: Dictionary[String, Dictionary] = {}
	for portal: Node3D in get_nodes_in_group("game_portal"):
		if city.is_ancestor_of(portal) and portal.app_id > 0:
			var id: String = categories.get_category_id(portal.app_id)
			if Profiles.district(id).place == null:
				door_cells.get_or_add(id, {})[city._cell_of(portal.get_parent().global_position)] = true
	var reserved: Array[Rect2] = []
	for profile: DistrictProfile in Profiles.districts():
		if profile.place != null:
			reserved.append_array(SectorLayout.reserved_by(profile.place))
	var doors_ok: bool = door_cells.size() == city._district_cells.size() and not door_cells.is_empty()
	var tips_ok: bool = true
	var zones_ok: bool = true
	var free_ok: bool = true
	for id: String in door_cells:
		var cells: Array = city._district_cells.get(id, [])
		doors_ok = doors_ok and cells.size() == door_cells[id].size() and cells.all(func(cell: Vector2i) -> bool: return door_cells[id].has(cell))
		zones_ok = zones_ok and map.zone_rects(id).size() == cells.size()
		for cell: Vector2i in door_cells[id]:
			var ground: Rect2 = map.block_rect(cell).grow(-CityLayout.STREET_WIDTH / 2.0)
			var aside := CityLayout.clockwise_angle(Vector2(cell)) - deg_to_rad(Profiles.world().tip_of(id).heading)
			tips_ok = tips_ok and absf(rad_to_deg(wrapf(aside, -PI, PI))) < SectorLayout.STAR_HALF_SLICE
			free_ok = free_ok and not reserved.any(func(rect: Rect2) -> bool: return rect.intersects(ground))
			zones_ok = zones_ok and map.zone_rects(id).has(map.block_rect(cell))
	_check("%d jogos: as portas de cada bairro nos quarteirões dele" % count, doors_ok)
	_check("%d jogos: e todos na ponta dele" % count, tips_ok)
	_check("%d jogos: nenhum no chão da vila ou da montanha" % count, free_ok and not reserved.is_empty())
	_check("%d jogos: os quarteirões de cada bairro são as zonas dele no mapa" % count, zones_ok)


## O script da casca pelo nome do perfil (o mesmo mapa do city.gd).
static func _shell_path(kind: String) -> String:
	return "res://components/portal_shell/arch_shell.gd" if kind == "arch" else "res://worlds/city/city_building.gd"


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
