extends SceneTree
## Teste da montanha numa cidade enorme (Fase 15.9.3). Com 1000 jogos falsos, os bairros
## crescem para longe nas pontas deles, e a vila e a montanha não se mexem (28.3): a mureta
## que as empurrava saiu, e o portão está sempre a 62 m da fonte.
##   - o terreno e a trilha existem, com o espaço combinado (PlaceSpec.mountain_room);
##   - nenhum quarteirão entra no chão da vila ou da montanha;
##   - a montanha é zona do RPG, e o marco da trilha está no mapa;
##   - todo jogo do RPG (são uns 300) tem casa ou está na estante do castelo, e o clima dele continua valendo.
var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	load("res://tests/fake_library.gd").install(root, 1000, false, true)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	var started := Time.get_ticks_msec()
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	var bounds: Rect2 = city._map.get_map_data()["bounds"]
	var half := bounds.size.x / 2.0
	print("cidade montada em %d ms; borda a %.0f m" % [Time.get_ticks_msec() - started, half])

	print("\n== a montanha no lugar dela ==")
	var profile := Profiles.district("rpg")
	_check("uma trilha", get_nodes_in_group("mountain_trail").size() == 1)
	var terrain: Node3D = city.get_node_or_null("BackdropTerrain_rpg")
	_check("a montanha existe", terrain != null)
	if terrain != null:
		_check("com o espaço combinado atrás da vila", is_equal_approx(
				terrain.field.outer_radius, CenterPlan.GATE_RADIUS + profile.place.depth + profile.place.mountain_room))
	_check("a cidade cresceu além do portão (%.0f m)" % half, half > CenterPlan.GATE_RADIUS + 60.0)
	var crossed := 0
	for cells: Array in city._district_cells.values():
		for cell: Vector2i in cells:
			var ground: Rect2 = city._map.block_rect(cell).grow(-CityLayout.STREET_WIDTH / 2.0)
			for rect: Rect2 in SectorLayout.reserved_by(profile.place):
				crossed += int(rect.intersects(ground))
	_check("nenhum quarteirão no chão da vila ou da montanha (%d)" % crossed, crossed == 0)
	if terrain != null:
		_check("a montanha é zona do RPG", terrain.get_zone_rects().all(
				func(zone: Rect2) -> bool: return city._map.zone_rects("rpg").has(zone)))
	var trails: Array = city._map.get_map_data()["landmarks"].filter(
			func(l: Dictionary) -> bool: return l["kind"] == "trilha")
	_check("o mapa tem o marco da trilha", trails.size() == 1)
	_check("o clima do RPG continua na cidade", city.get_node_or_null("DistrictWeather_rpg") != null)
	var doors := get_nodes_in_group("game_portal").filter(
			func(p: Node) -> bool: return p.get_parent().get("category_id") == "rpg").size()
	var on_shelf: int = get_first_node_in_group(&"village").get_castle().get_hall().get_games().filter(
			func(game: SteamGame) -> bool: return root.get_node("SteamLibrary").get_game(game.app_id) != null).size()
	_check("todo jogo do RPG tem casa ou está na estante (%d + %d de %d)" % [doors, on_shelf, city._map.area_games("rpg")],
			doors == 24 and doors + on_shelf == city._map.area_games("rpg") and on_shelf > 200)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
