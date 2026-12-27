extends SceneTree
## Teste do bioma no chão (Fase 15.6): com 200 jogos falsos, só os bairros com
## bioma mudam. O RPG (a montanha) fica com a fatia no norte, arcos no
## lugar dos prédios, neve nos quarteirões e nas ruas (setor coberto com a
## marca "snow"), e as faixas e poças da cidade pulam as zonas dele.
## 19.8: a Sobrevivência é o deserto (areia, passos de neve, poeira no lugar da
## chuva, vento, névoa quente, sem árvores), pelas mesmas conferências.
## 19.7: a Aventura é a floresta (grama, passos "grass", folhas na chuva,
## pássaros de fundo); os enfeites dos dois biomas passam pelas mesmas
## conferências, e a copa das árvores fica longe dos prédios, das portas, do
## metrô e dos marcos.
var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	load("res://tests/fake_library.gd").install(root, 200, false, true)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(0.5).timeout

	var biome_ids: Array[String] = []
	for district in Profiles.districts():
		if district.biome != null:
			biome_ids.append(district.id)
	print("bairros com bioma: ", biome_ids)
	biome_ids.sort()
	_check("só o RPG, a Aventura e a Sobrevivência têm bioma", biome_ids == (["aventura", "rpg", "sobrevivencia"] as Array[String]))

	print("\n== cascas ==")
	# Desde a 26.5, as portas do RPG são casas numa vila fora da grade: nenhum arco e
	# nenhuma casca dele direto na cidade. Os outros biomas continuam como estavam.
	var rpg_doors := 0
	for portal: Node in get_nodes_in_group("game_portal"):
		var shell := portal.get_parent()
		if shell.get("category_id") == "rpg" and not shell.get_script().resource_path.ends_with("arch_shell.gd"):
			rpg_doors += 1
	var wrong_shell := 0
	for child: Node in city.get_children():
		if not String(child.name).begins_with("Building_"):
			continue
		var is_arch: bool = child.get_script().resource_path.ends_with("arch_shell.gd")
		if child.category_id == "rpg":
			wrong_shell += 1
		# A casca é a do perfil: a do bioma (a floresta, a escolhida no gerador) ou a
		# do bairro (prédios).
		if is_arch != (Profiles.district(child.category_id).effective_shell() == "arch"):
			wrong_shell += 1
	# Desde a 26.10, quem não tem casa está na estante do castelo.
	var on_shelf: int = get_first_node_in_group(&"village").get_castle().get_hall().get_games().filter(
			func(game: SteamGame) -> bool: return root.get_node("SteamLibrary").get_game(game.app_id) != null).size()
	print("   portas do RPG: ", rpg_doors, "; na estante: ", on_shelf)
	_check("o RPG mora fora da grade, sem arcos, e cada bairro tem a casca do perfil",
			rpg_doors + on_shelf == int(city.get_node("CityMap").area_games("rpg")) and rpg_doors > 0 and wrong_shell == 0)

	print("\n== a fatia no norte ==")
	var cells: Array = city._sectors["rpg"].territory  # 26.5: o largo do portão
	var middle := Vector2.ZERO
	for cell: Vector2i in cells:
		middle += Vector2(cell)
	middle /= float(cells.size())
	print("   meio do largo do RPG: ", middle)
	_check("o RPG fica ao norte da praça (z < 0)", middle.y < 0.0 and absf(middle.x) <= absf(middle.y))

	print("\n== setor coberto ==")
	var cover: StaticBody3D = city.get_node_or_null("BiomeCover_rpg")
	_check("o RPG tem o setor coberto", cover != null)
	_check("o setor coberto tem a marca \"snow\"", cover != null and cover.get_meta("footstep", "") == "snow")
	var others := 0
	for child: Node in city.get_children():
		if String(child.name).begins_with("BiomeCover_") and child != cover \
				and String(child.name) not in ["BiomeCover_aventura", "BiomeCover_sobrevivencia"]:
			others += 1
	_check("nenhum bairro sem bioma tem setor coberto", others == 0)
	var half: float = (city.get_node("CityMap").get_map_data()["bounds"] as Rect2).size.x / 2.0
	# (BiomeBuilder e BiomeAtmosphere usam autoloads: no teste vão por load(), sem o nome da classe.)
	var builder: GDScript = load("res://worlds/city/biome/biome_builder.gd")
	# Só as zonas dentro da mureta: a da montanha (15.9) não ganha chão de neve.
	var bounds := Rect2(-half, -half, half * 2.0, half * 2.0)
	var town: Array[Rect2] = []
	town.assign(city.get_node("CityMap").zone_rects("rpg").filter(func(r: Rect2) -> bool: return bounds.encloses(r)))
	var rects: Array[Rect2] = builder.covered_rects(town, half, true)
	var shapes := 0
	if cover != null:
		for child: Node in cover.get_children():
			if child is CollisionShape3D:
				shapes += 1
	_check("uma colisão por zona do RPG (%d)" % rects.size(), shapes == rects.size() and not rects.is_empty())
	var reaches_wall := false
	for rect in rects:
		reaches_wall = reaches_wall or is_equal_approx(rect.position.y, -half)
	_check("a neve da borda vai até a mureta do norte", reaches_wall)

	print("\n== neve debaixo do jogador ==")
	var player = city.get_node("Player")
	# No canto da área coberta (onde a zona recua, é o do quarteirão; o resto, a rua).
	var spot := rects[0].position + Vector2(1.5, 1.5)
	player.global_position = Vector3(spot.x, 0.5, spot.y)
	player.velocity = Vector3.ZERO
	for i in 30:
		await physics_frame
	print("   superfície em ", spot, ": ", player.get_surface())
	_check("na rua do RPG a superfície é \"snow\"", player.get_surface() == "snow")

	print("\n== névoa e vento (15.12, ligados ao juntar) ==")
	var atmosphere: Node = city.get_node_or_null("BiomeAtmosphere_rpg")
	_check("o RPG tem a atmosfera do bioma", atmosphere != null)
	var bed: AudioStreamPlayer = city.get_ambience_bed()
	_check("o fundo da cidade está no grupo city_ambience_bed", bed != null and bed.is_in_group(&"city_ambience_bed"))
	if atmosphere != null:
		atmosphere.update_now()
		_check("dentro do RPG o peso da névoa é 1 (%.2f)" % atmosphere.get_weight(), is_equal_approx(atmosphere.get_weight(), 1.0))
	var albedo_max: float = load("res://worlds/city/biome/biome_atmosphere.gd").SNOW_ALBEDO_MAX
	var snow_color: Color = builder.ground_material(builder.biome_of("rpg")).albedo_color
	_check("a neve não passa do albedo %.2f" % albedo_max,
			maxf(snow_color.r, maxf(snow_color.g, snow_color.b)) <= albedo_max)

	player.global_position = Vector3(0.0, 0.5, 40.0)
	player.velocity = Vector3.ZERO
	for i in 30:
		await physics_frame
	_check("ao sul da praça (fora do RPG) continua \"concrete\"", player.get_surface() == "concrete")
	if atmosphere != null:
		atmosphere.update_now()
		_check("longe do RPG o peso da névoa é 0", atmosphere.get_weight() == 0.0)

	print("\n== faixas e poças ==")
	var dashes_in := 0
	var markings: MultiMeshInstance3D = city.get_node("LaneMarkings")
	var dashes: Array = markings.get_meta("dashes", [])
	var dashes_real := dashes.size() == markings.multimesh.instance_count
	for dash: Transform3D in dashes:
		if _inside(Vector2(dash.origin.x, dash.origin.z), rects):
			dashes_in += 1
	var puddles_in := 0
	var puddles := 0
	for child: Node in city.get_children():
		if child is Decal:
			puddles += 1
			if _inside(Vector2(child.position.x, child.position.z), rects):
				puddles_in += 1
	print("   faixas: %d (na neve: %d); poças: %d (na neve: %d)" % [markings.multimesh.instance_count, dashes_in, puddles, puddles_in])
	_check("nenhuma faixa na zona do bioma (conferidas %d)" % dashes.size(),
			dashes_real and dashes_in == 0 and markings.multimesh.instance_count > 0)
	_check_divisa(town, rects, half, dashes)

	# 15.13.5: a neve reflete mais luz, então os postes do RPG acendem mais fracos.
	var scale: float = builder.biome_of("rpg").street_light_scale
	_check("o bioma da montanha tem postes mais fracos (%.2f)" % scale, scale > 0.0 and scale < 1.0)
	var weak := 0
	var wrong_lights := 0
	for node: Node in city.find_children("*", "StreetLight", true, false):
		var light := node as StreetLight
		var inside := _inside(Vector2(light.global_position.x, light.global_position.z), town)
		if inside and is_equal_approx(light.strength, scale):
			weak += 1
		elif inside != is_equal_approx(light.strength, scale):
			wrong_lights += 1
	# 26.5: o largo do portão não tem poste da cidade (são os lampiões da vila), e
	# nenhum outro bairro ficou com a força do RPG.
	_check("nenhum poste da cidade no largo do RPG (%d) nem com a força dele fora de lá (%d)" % [weak, wrong_lights],
			weak == 0 and wrong_lights == 0)
	_check("nenhuma poça na zona do bioma", puddles_in == 0 and puddles > 0)

	print("\n== clima ==")
	_check("o clima do RPG é neve", city.get_node_or_null("DistrictWeather_rpg") != null
			and city.get_node("DistrictWeather_rpg").spec.kind == "neve")

	# (O espalhamento nos quarteirões do RPG saiu na 26.5: o largo é livre para o caminho,
	# e a mata da vila é conferida no check_village. As contas daqui seguem na floresta e
	# no deserto.)
	await _check_forest(city, builder, half)
	_check_scatter(city, builder, "aventura")
	await _check_desert(city, builder, half)
	_check_scatter(city, builder, "sobrevivencia")

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


## A divisa com outro bairro (15.13.1): a neve para no meio-fio, e a rua fica de
## asfalto inteira (com as faixas), sem a linha reta no meio dela.
func _check_divisa(town: Array[Rect2], rects: Array[Rect2], half: float, dashes: Array) -> void:
	print("
== divisa com outro bairro (15.13.1) ==")
	var curb := CityLayout.STREET_WIDTH / 2.0
	var receded := 0
	var wrong := 0
	for i in town.size():
		var zone := town[i]
		var rect := rects[i]
		# Só os lados que não são mureta: aí a rua é do outro bairro, ou de ninguém.
		if zone.position.x > -(half - CityLayout.STREET_WIDTH) and rect.position.x > zone.position.x + 0.01:
			receded += 1
			if not is_equal_approx(rect.position.x, zone.position.x + curb):
				wrong += 1
	_check("alguma zona recua ao meio-fio na divisa (%d lados)" % receded, receded > 0)
	_check("o recuo é a meia rua, sem sobra (%d fora)" % wrong, wrong == 0)
	# Nenhuma zona perde o próprio quarteirão (o recuo só tira a rua).
	var block_kept := true
	for i in town.size():
		block_kept = block_kept and rects[i].encloses(town[i].grow(-curb))
	_check("o quarteirão de cada zona continua coberto", block_kept)
	# Entre dois quarteirões do bairro a rua continua coberta inteira.
	# Conta só a neve DENTRO das zonas (revisão da 19.9): a neve até a mureta e
	# os cantos côncavos da 19.11 ficam fora delas e não entram na comparação.
	# Os retângulos não se sobrepõem, e as zonas também não.
	var covered_area := 0.0
	for rect in rects:
		for zone in town:
			var inside := rect.intersection(zone)
			if inside.has_area():
				covered_area += inside.get_area()
	var total := 0.0
	for zone in town:
		total += zone.get_area()
	_check("a neve cobre menos que as zonas inteiras (as ruas da divisa saíram)", covered_area < total)
	# A rua da divisa volta a ter faixas: alguma faixa fora da neve, dentro de uma zona do bairro.
	var dashes_on_border := 0
	for dash: Transform3D in dashes:
		var point := Vector2(dash.origin.x, dash.origin.z)
		if _inside(point, town) and not _inside(point, rects):
			dashes_on_border += 1
	_check("a rua da divisa tem faixas (%d)" % dashes_on_border, dashes_on_border > 0)


## Pinheiros e rochas (15.7): uma MultiMesh por família do bairro, nada nas
## calçadas, nas portas, nas passagens dos arcos nem nas estações; pinheiros a
## 6 m de onde se anda; colisão por cópia; sorteio sempre igual; arcos com a
## pedra de neve por cima. 15.7.1: as distâncias contam "folga + raio" (o tronco
## no pinheiro, o vértice mais longe na rocha), a cópia inteira fica fora da
## faixa da porta, a estação é a boca inteira e cada cilindro é conferido.
## A floresta da Aventura (19.7): o chão, os passos, o clima e o som de fundo.
func _check_forest(city: Node, builder: GDScript, half: float) -> void:
	print("\n== a floresta (19.7) ==")
	var biome = builder.biome_of("aventura")
	_check("a Aventura usa o bioma da floresta", biome != null and biome.id == "floresta")
	if biome == null:
		return
	_check("chão de grama e calçada de pedra",
			biome.ground_folder == "Grass001" and biome.path_folder == "PavingStones070")
	var cover: StaticBody3D = city.get_node_or_null("BiomeCover_aventura")
	_check("o setor coberto da Aventura tem a marca \"grass\"",
			cover != null and cover.get_meta("footstep", "") == "grass")
	var surfaces: Dictionary = load("res://player/player.gd").FOOTSTEP_SURFACES
	_check("o jogador conhece os passos de grama", surfaces.has("grass") and surfaces["grass"].size() == 5)
	var bounds := Rect2(-half, -half, half * 2.0, half * 2.0)
	var town: Array[Rect2] = []
	town.assign(city.get_node("CityMap").zone_rects("aventura").filter(func(r: Rect2) -> bool: return bounds.encloses(r)))
	var rects: Array[Rect2] = builder.covered_rects(town, half, biome.cover_streets)
	var player = city.get_node("Player")
	var spot := rects[0].position + Vector2(1.5, 1.5)
	player.global_position = Vector3(spot.x, 0.5, spot.y)
	player.velocity = Vector3.ZERO
	for i in 30:
		await physics_frame
	print("   superfície em ", spot, ": ", player.get_surface())
	_check("na rua da Aventura a superfície é \"grass\"", player.get_surface() == "grass")
	var weather: Node = city.get_node_or_null("DistrictWeather_aventura")
	_check("na chuva, a Aventura mostra folhas caindo", weather != null and weather.spec.kind == "folhas")
	var atmosphere: Node = city.get_node_or_null("BiomeAtmosphere_aventura")
	_check("a Aventura tem a atmosfera do bioma", atmosphere != null)
	_check("o fundo da floresta são pássaros avulsos (bird_chirp)", biome.ambience_bed != null
			and biome.ambience_bed.kind == "avulsos" and biome.ambience_bed.files.size() == 4
			and Array(biome.ambience_bed.files).all(func(f: String) -> bool: return f.contains("bird_chirp")))
	_check("névoa verde leve", biome.fog_tint.g > biome.fog_tint.r and biome.fog_tint.g > biome.fog_tint.b
			and biome.fog_tint_amount > 0.0 and biome.fog_tint_amount < 0.5)
	# O gerador fica com a casca recomendada (19.7); o teste aceita as duas.
	_check("a casca da floresta é arcos ou prédios (%s)" % biome.shell, biome.shell in ["arch", "building"])


## O deserto da Sobrevivência (19.8): o chão, os passos, o clima, o som de
## fundo, a névoa e as rochas sem árvores.
func _check_desert(city: Node, builder: GDScript, half: float) -> void:
	print("\n== o deserto (19.8) ==")
	var biome = builder.biome_of("sobrevivencia")
	_check("a Sobrevivência usa o bioma do deserto", biome != null and biome.id == "deserto")
	if biome == null:
		return
	_check("chão de areia e calçada de pedra",
			biome.ground_folder == "Ground093C" and biome.path_folder == "PavingStones070")
	var cover: StaticBody3D = city.get_node_or_null("BiomeCover_sobrevivencia")
	_check("o setor coberto da Sobrevivência tem a marca \"snow\" (passos da neve, sem som de areia)",
			cover != null and cover.get_meta("footstep", "") == "snow")
	var bounds := Rect2(-half, -half, half * 2.0, half * 2.0)
	var town: Array[Rect2] = []
	town.assign(city.get_node("CityMap").zone_rects("sobrevivencia").filter(func(r: Rect2) -> bool: return bounds.encloses(r)))
	var rects: Array[Rect2] = builder.covered_rects(town, half, biome.cover_streets)
	_check("o deserto cobre ao menos uma zona", not rects.is_empty())
	if not rects.is_empty():
		var player = city.get_node("Player")
		var spot := rects[0].position + Vector2(1.5, 1.5)
		player.global_position = Vector3(spot.x, 0.5, spot.y)
		player.velocity = Vector3.ZERO
		for i in 30:
			await physics_frame
		_check("na rua da Sobrevivência a superfície é \"snow\" (%s)" % player.get_surface(), player.get_surface() == "snow")
	var weather: Node = city.get_node_or_null("DistrictWeather_sobrevivencia")
	_check("na chuva, a Sobrevivência mostra poeira", weather != null and weather.spec.kind == "poeira")
	_check("a Sobrevivência tem a atmosfera do bioma", city.get_node_or_null("BiomeAtmosphere_sobrevivencia") != null)
	_check("o fundo do deserto é o vento em loop", biome.ambience_bed != null and biome.ambience_bed.kind == "loop"
			and biome.ambience_bed.files.size() == 1 and biome.ambience_bed.files[0].contains("wind_loop"))
	_check("névoa quente e leve", biome.fog_tint.r > biome.fog_tint.b and biome.fog_tint_amount > 0.0
			and biome.fog_tint_amount < 0.5 and biome.fog_density_scale <= 1.0)
	var trees := 0
	var rocks := 0
	for spec in biome.scatter:
		if spec.kind == "tree" or spec.kind == "impostor":
			trees += 1
		else:
			rocks += 1
			_check("as rochas do deserto são maiores que as da floresta e levam areia por cima",
					spec.height_range.y > 1.4 and spec.material_folder == "Rock058" and biome.snow_cover > 0.0)
	_check("o deserto não tem árvores, só rochas", trees == 0 and rocks > 0)
	_check("a casca do deserto é arcos ou prédios (%s)" % biome.shell, biome.shell in ["arch", "building"])
	var scatter = city.get_node_or_null("BiomeScatter_sobrevivencia")
	_check("nenhuma árvore desenhada no deserto",
			scatter != null and scatter.find_children("*", "TreeModel", true, false).is_empty())


func _check_scatter(city: Node, builder: GDScript, id: String) -> void:
	print("\n== árvores e rochas: %s (15.7; 19.7) ==" % id)
	var biome = builder.biome_of(id)
	var scatter = city.get_node_or_null("BiomeScatter_%s" % id)  # sem tipo: BiomeScatter usa autoloads
	_check("%s tem o BiomeScatter" % id, scatter != null)
	var others := 0
	for child: Node in city.get_children():
		var child_name := String(child.name)
		if child_name.begins_with("BiomeScatter_") and builder.biome_of(child_name.trim_prefix("BiomeScatter_")) == null:
			others += 1
	_check("nenhum bairro sem bioma tem árvores e rochas", others == 0)
	if scatter == null:
		return

	# Só as zonas dentro da mureta (a da montanha, 15.9, não ganha os enfeites da cidade).
	var bounds: Rect2 = city.get_node("CityMap").get_map_data()["bounds"]
	var town: Array[Rect2] = []
	town.assign(city.get_node("CityMap").zone_rects(id).filter(func(r: Rect2) -> bool: return bounds.encloses(r)))
	var regions: Array[Rect2] = builder.scatter_regions(town)
	var keep_out: Array[Vector3] = builder.keep_out_points(city)
	var stations: Array[Rect2] = builder.keep_out_areas(city)
	var scatter_script: GDScript = load("res://worlds/city/biome/biome_scatter.gd")
	# As portas do bairro, com a frente (para a rua), para conferir a faixa da porta.
	var doors: Array[Transform3D] = []
	for node in city.get_tree().get_nodes_in_group("game_portal"):
		if node.get_parent() != null and node.get_parent().get("category_id") == id:
			doors.append(node.global_transform)
	print("   regiões: %d | portas: %d | áreas livres: %d | portas do bairro: %d"
			% [regions.size(), keep_out.size(), stations.size(), doors.size()])
	# Desde a 15.10, a base dos marcos ancorados (a torre do RPG) também vira
	# área livre; desde a 19.1, a planta de cada prédio (o mesmo grupo).
	var anchored := city.get_tree().get_nodes_in_group(&"scatter_keep_out").size()
	_check("cada estação do metrô (a boca inteira), cada marco ancorado e cada prédio (%d) vira uma área livre" % anchored,
			stations.size() == city.get_tree().get_nodes_in_group("transit_stop").size() + anchored
			and stations.all(func(r: Rect2) -> bool: return r.get_area() > 4.0))

	var town_specs := 0
	for i in biome.scatter.size():
		var spec = biome.scatter[i]
		# A família: uma MultiMesh (rochas) ou um TreeModel (árvores, 19.3).
		var family: Node = scatter.get_node_or_null("Scatter_%d" % i)
		if not spec.in_town:
			_check("família %d (só da montanha) fica fora do bairro" % i, family == null)
			continue
		town_specs += 1
		var label := ("árvores %d" % i) if spec.kind != "mesh" else "rochas"
		var drawn := 0
		if family is MultiMeshInstance3D:
			drawn = (family as MultiMeshInstance3D).multimesh.instance_count
		elif family is TreeModel:
			drawn = (family as TreeModel).get_transforms().size()
		_check("%s: desenhados com cópias (%s)" % [label, family.get_class() if family != null else "nada"],
				family != null and drawn > 0 and (family is TreeModel) == (spec.kind == "tree"))
		if family == null:
			continue
		var transforms: Array[Transform3D] = scatter.get_transforms(i)
		var count := transforms.size()
		_check("%s: o desenho tem todas as cópias (%d)" % [label, count], drawn == count)
		var outside_snow := 0
		var near_walk := 0
		var in_door := 0
		var near_keep := 0
		var bad_body := 0
		var crown_hits := 0
		var crown_base := 0.0
		if spec.kind == "tree":
			crown_base = float(TreeModel.species(spec.source, spec.tint)["radius"])
		var body: StaticBody3D = scatter.get_node_or_null("ScatterCollision_%d" % i)
		# A rocha medida aqui mesmo, pelos vértices (e não pela caixa da malha).
		var rock: Dictionary = scatter_script.mesh_of(spec.source) if spec.kind == "mesh" else {}
		for k in count:
			var origin := transforms[k].origin
			var spot := Vector2(origin.x, origin.z)
			var item_scale := transforms[k].basis.get_scale()
			var cylinder: CollisionShape3D = body.get_child(k) if body != null and k < body.get_child_count() else null
			# O raio da cópia: no pinheiro, o tronco (o cilindro; os 6 m contam
			# dele, decisão do dono); na rocha, o vértice mais longe, na escala dela.
			var radius := 0.0
			if spec.kind == "mesh":
				radius = float(rock["reach"]) * item_scale.x
			elif cylinder != null:
				radius = (cylinder.shape as CylinderShape3D).radius
			if cylinder != null:
				var shape := cylinder.shape as CylinderShape3D
				var same_spot := Vector2(cylinder.position.x, cylinder.position.z).distance_to(spot) < 0.01
				var top := cylinder.position.y + shape.height / 2.0
				var body_ok := same_spot and absf(cylinder.position.y - shape.height / 2.0) < 0.01
				if spec.kind == "mesh":
					# Cobre a pedra e para no topo desenhado (ela é enterrada um pouco).
					var drawn_top: float = origin.y + ((rock["aabb"] as AABB).end.y) * item_scale.y
					body_ok = body_ok and shape.radius >= radius - 0.001 and absf(top - drawn_top) < 0.01
				if not body_ok:
					bad_body += 1
			var region_ok := false
			for region in regions:
				if region.has_point(spot):
					region_ok = true
					# A beira da região é a calçada: a cópia fica a "folga + raio" dela.
					var gap := minf(minf(spot.x - region.position.x, region.end.x - spot.x),
							minf(spot.y - region.position.y, region.end.y - spot.y))
					if gap < spec.walkable_clearance + radius - 0.01:
						near_walk += 1
			if not region_ok:
				outside_snow += 1
			for point in keep_out:
				if spot.distance_to(Vector2(point.x, point.y)) < maxf(point.z, spec.walkable_clearance) + radius - 0.01:
					near_keep += 1
			for area in stations:
				if scatter_script.area_distance(area, spot) < maxf(scatter_script.AREA_GAP, spec.walkable_clearance) + radius - 0.01:
					near_keep += 1
			# 19.7: a copa (o raio das folhas do modelo, na escala da cópia) não
			# chega a nenhum prédio, boca do metrô, marco nem porta.
			if crown_base > 0.0:
				var crown: float = crown_base * item_scale.x + scatter_script.CROWN_GAP
				for area in stations:
					if scatter_script.area_distance(area, spot) < crown - 0.01:
						crown_hits += 1
				for point in keep_out:
					if spot.distance_to(Vector2(point.x, point.y)) < crown - 0.01:
						crown_hits += 1
			# A faixa da porta: da rua (6 m à frente) até 3 m atrás da passagem do
			# arco, e nenhum pedaço da cópia dentro dela.
			for door in doors:
				var local := door.affine_inverse() * origin
				if absf(local.x) < 2.5 + radius and local.z > -3.0 - radius and local.z < 6.0 + radius:
					in_door += 1
		print("   %s: %d cópias; fora da neve %d, perto da calçada %d, na faixa da porta %d, perto de porta/estação %d"
				% [label, count, outside_snow, near_walk, in_door, near_keep])
		_check("%s: todos no miolo de neve (nada na calçada nem na rua)" % label, outside_snow == 0)
		_check("%s: a %.0f m ou mais da calçada (e a cópia inteira na neve)" % [label, spec.walkable_clearance], near_walk == 0)
		_check("%s: nada na faixa da porta nem na passagem do arco" % label, in_door == 0)
		_check("%s: longe das portas e das estações" % label, near_keep == 0)
		if spec.kind == "tree":
			_check("%s: nenhuma copa (%.1f m no modelo) chega a prédio, porta, metrô ou marco (%d)"
					% [label, crown_base, crown_hits], crown_base > 0.0 and crown_hits == 0)
		if spec.collision_radius > 0.0:
			_check("%s: um cilindro de colisão por cópia" % label, body != null and body.get_child_count() == count)
			_check("%s: cada cilindro no lugar da cópia, do chão para cima%s (%d errados)"
					% [label, ", cobrindo a pedra até o topo desenhado" if spec.kind == "mesh" else "", bad_body], bad_body == 0)
		if spec.kind == "tree":
			# 19.3: o pinheiro do Blender (o modelo perto e a foto dele longe).
			var trees := family as TreeModel
			var species := TreeModel.species(spec.source, spec.tint)
			var leaves: ShaderMaterial = species["leaves_material"]
			var tint: Color = leaves.get_shader_parameter("tint")
			_check("%s: o modelo do perfil, a tinta dele e o vento ligado" % label,
					trees.get_transforms() == transforms and tint.is_equal_approx(spec.tint)
					and float(leaves.get_shader_parameter("sway_amount")) > 0.0)
			var heights_ok := true
			for k in count:
				var height: float = transforms[k].basis.get_scale().y * trees.model_height()
				heights_ok = heights_ok and height >= spec.height_range.x - 0.01 and height <= spec.height_range.y + 0.01
			_check("%s: altura entre %.1f e %.1f m" % [label, spec.height_range.x, spec.height_range.y], heights_ok)
		else:
			var material: ShaderMaterial = (family as MultiMeshInstance3D).material_override
			_check("rochas: pedra com o chão do bioma por cima",
					material != null and material.shader.resource_path.ends_with("snow_cover.gdshader")
					and is_equal_approx(float(material.get_shader_parameter("snow_cover")), biome.snow_cover))
	_check("um desenho (MultiMesh ou TreeModel) por família do bairro (%d)" % town_specs,
			scatter.find_children("Scatter_*", "Node3D", false, false).size() == town_specs)

	# O sorteio é sempre igual (mesma entrada, mesmo resultado).
	var first: Array = scatter_script.plan(biome.scatter[0], regions, keep_out, [] as Array[Vector3], 7, 8.8, 0.44, stations)
	var second: Array = scatter_script.plan(biome.scatter[0], regions, keep_out, [] as Array[Vector3], 7, 8.8, 0.44, stations)
	_check("o sorteio é determinístico (%d cópias)" % first.size(), not first.is_empty() and first == second)
	# 15.14: a metade da densidade dá a metade das cópias (mais ou menos), nunca mais.
	var half_amount: Array = scatter_script.plan(biome.scatter[0], regions, keep_out, [] as Array[Vector3], 7, 8.8, 0.44, stations, 0.5)
	_check("com metade da densidade, bem menos cópias (%d de %d)" % [half_amount.size(), first.size()],
			half_amount.size() < first.size() and half_amount.size() >= first.size() / 4)

	# Os arcos do bioma usam a pedra com o chão do bioma por cima.
	if Profiles.district(id).effective_shell() != "arch":
		return
	var dressed := 0
	var arches := 0
	for child: Node in city.get_children():
		if String(child.name).begins_with("Building_") and child.get("category_id") == id:
			arches += 1
			var stone: Node = child.get_node_or_null("Stone")
			var mesh: MeshInstance3D = stone.get_child(0) if stone != null else null
			if mesh != null and mesh.material_override is ShaderMaterial \
					and mesh.material_override.shader.resource_path.ends_with("snow_cover.gdshader"):
				dressed += 1
	_check("os arcos de %s têm o chão do bioma por cima (%d de %d)" % [id, dressed, arches], arches > 0 and dressed == arches)


static func _inside(point: Vector2, rects: Array[Rect2]) -> bool:
	for rect in rects:
		if rect.has_point(point):
			return true
	return false


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
