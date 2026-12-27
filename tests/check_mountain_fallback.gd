extends SceneTree
## Teste da montanha numa cidade enorme (Fase 15.9.3; virado na 26.5). Com 1000
## jogos falsos, a borda da cidade fica longe do centro. Até a 26.5, a montanha tinha
## o raio de fora fixo (370 m), não cabia, e a cidade abria sem ela. Agora o RPG mora
## numa vila atrás da mureta, e a montanha recua junto: ela existe SEMPRE que há RPG.
##   - o terreno e a trilha existem, com o espaço combinado (PlaceSpec.mountain_room);
##   - a mureta tem um vão só, o do portão da vila (5 trechos de barreira);
##   - as zonas do RPG fora da mureta e o marco da trilha estão no mapa;
##   - todo jogo do RPG (são uns 300) tem casa ou está na estante do castelo, e o clima dele continua valendo;
##   - e a conta antiga continua: SEM lugar próprio, a montanha não cabe e não nasce.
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

	print("\n== a montanha recua junto ==")
	var profile := Profiles.district("rpg")
	var spec: TerrainSpec = profile.biome.backdrop
	_check("uma trilha", get_nodes_in_group("mountain_trail").size() == 1)
	var terrain: Node3D = city.get_node_or_null("BackdropTerrain_rpg")
	_check("a montanha existe", terrain != null)
	if terrain != null:
		_check("com o espaço combinado atrás da vila", is_equal_approx(
				terrain.field.outer_radius, half + profile.place.depth + profile.place.mountain_room))
	var barriers := 0
	for child: Node in city.get_children():
		if String(child.name).begins_with("Barrier"):
			barriers += 1
	_check("a mureta tem um vão só, o do portão (%d trechos)" % barriers, barriers == 5)
	var outside := 0
	for zone: Rect2 in city._map.zone_rects("rpg"):
		if not bounds.encloses(zone):
			outside += 1
	_check("o RPG tem a vila e a montanha como zonas fora da mureta (%d)" % outside, outside >= 2)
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

	print("\n== sem lugar próprio, a conta de antes ==")
	var alone: Node3D = load("res://worlds/city/biome/backdrop_terrain.gd").new()
	# A borda que os 1000 jogos davam quando o RPG ainda morava na grade.
	_check("a montanha não cabe numa cidade com a borda a 328 m", not alone.setup(spec, city._sectors["rpg"], 328.0))
	alone.free()

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
