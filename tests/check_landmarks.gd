extends SceneTree
## Teste dos marcos altos da cidade (Fase 11.5: a torre do relógio da praça):
##   - a torre existe, passa da altura de um prédio de 3 andares e tem colisão só na coluna;
##   - os ponteiros seguem a hora (15:30 = horas entre o 3 e o 4, minutos no 6);
##   - o mapa tem o marco "Torre do relógio";
##   - ninguém da praça (amigos, estação do metrô) encosta na coluna;
##   - as floreiras da praça ficam sem arbusto.
## E os marcos dos bairros (Fase 11.6), com 200 jogos; desde a 15.10, a torre
## do RPG (arcos, sem telhado) fica ancorada no mirante da montanha e, com
## 1000 jogos (sem montanha), no meio do primeiro quarteirão do bairro.

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var library_script: GDScript = load("res://tests/fake_library.gd")
	library_script.install(root, 30)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await process_frame

	# A coluna do relógio antiga saiu e o relógio agora mora na torre da casa (28.6).
	_check("a coluna do relógio antiga saiu da praça", city.get_node_or_null("ClockTower") == null)
	var home_tower: Node3D = city.get_home_tower()
	var clock: Node3D = home_tower.get_clock() if home_tower != null else null
	var variant_script: GDScript = load("res://worlds/city/building_variant.gd")
	_check("a torre do relógio existe no sul e passa do prédio mais alto (%.1f m)" % (home_tower.get_top_y() if home_tower != null else 0.0),
			home_tower != null and home_tower.get_top_y() > variant_script.max_total_height())
	_check("o relógio tem os quatro mostradores", clock != null and clock.get_dial_count() == 4)
	if clock != null:
		clock.set_hour(15.5)
		_check("os ponteiros seguem a hora (15:30 -> 105° e 180°)",
				absf(clock.get_hour_angle() - 105.0) < 0.5 and absf(clock.get_minute_angle() - 180.0) < 0.5)
		clock.set_hour(city._day_night.current_hour())
	var friends_ok := true
	for stop: FriendPlace.Stop in city.get_friend_places()[0].stops:
		for entry: Vector3 in stop.entries:
			friends_ok = friends_ok and Vector2(entry.x, entry.z).length() > CenterPlan.FOUNTAIN_RADIUS
		for spot: Transform3D in stop.spots:
			friends_ok = friends_ok and Vector2(spot.origin.x, spot.origin.z).length() >= CenterPlan.SEAT_RADIUS - 0.05
	for i: int in 56:
		var spare: Vector3 = city._plaza_spare_spot(i).origin
		friends_ok = friends_ok and Vector2(spare.x, spare.z).length() > CenterPlan.FOUNTAIN_RADIUS
	_check("nenhum amigo da praça entra na água da fonte", friends_ok)
	_check("a estação Central fica longe da fonte",
			city._center.metro.place.origin.length() > CenterPlan.FOUNTAIN_RADIUS + 4.0)

	city.queue_free()
	await process_frame
	await _check_district_landmarks()
	await _check_landmark_in_huge_city()
	await _check_anchored_bases()
	await _check_level_growth()
	await _check_city_levels()
	_finish()


## Com 200 jogos falsos: todo bairro, menos a Simulação (a grua), tem um marco, o topo
## passa do prédio mais alto possível.
func _check_district_landmarks() -> void:
	print("== marcos dos bairros (200 jogos) ==")
	var library_script: GDScript = load("res://tests/fake_library.gd")
	library_script.install(root, 200)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await process_frame
	var profiles: GDScript = load("res://profiles/profiles.gd")
	var variant_class: GDScript = load("res://worlds/city/building_variant.gd")
	var expected := 0
	var found := 0
	# 26.5: pelo mapa, e não pelos quarteirões: o RPG mora na vila, fora da grade.
	var ids: Array = city.get_node("CityMap").get_map_data()["areas"].map(func(a: Dictionary) -> String: return a["id"])
	for id: String in ids:
		var profile = profiles.district(id)
		var landmark: Node = city.get_node_or_null("DistrictLandmark_%s" % id)
		if id == "simulacao":
			_check("simulacao não tem marco (a grua é o marco)", landmark == null and profile.landmark_script.is_empty())
			continue
		if profile.place != null or profile.effective_shell() != "building":
			# Sem prédio onde ficar (os arcos dos biomas; a vila do RPG, desde a 26.5),
			# o marco vai para o chão ou, com montanha (15.10), para o mirante.
			expected += 1
			if landmark == null:
				_check("%s (sem prédios) tem marco ancorado" % id, false)
				continue
			found += 1
			if profile.biome != null and profile.biome.backdrop != null:
				_check_mountain_tower(city, id, landmark)
			else:
				_check_ground_landmark(city, id, landmark, variant_class)
			continue
		_check("%s tem landmark_script no perfil" % id, profile != null and not profile.landmark_script.is_empty())
		expected += 1
		if landmark == null:
			_check("%s tem marco" % id, false)
			continue
		found += 1
		var top: float = landmark.get_top_y()
		_check("%s: o topo (%.1f m) passa do prédio mais alto possível (%.1f m)" % [id, top, variant_class.max_total_height()],
				top > variant_class.max_total_height())
	_check("todos os bairros, menos a Simulação, têm marco (%d)" % expected, expected == ids.size() - 1 and found == expected)
	_check_old_districts_warm_light(city)
	city.queue_free()
	await process_frame


## 19.7: com arcos e sem montanha (a floresta da Aventura), o marco fica no
## chão, no meio do primeiro quarteirão, com base e colisão.
func _check_ground_landmark(city: Node, id: String, landmark: Node, variant_class: GDScript) -> void:
	var first: Vector2i = city._district_cells[id][0]
	var center := CityLayout.block_center(first)
	_check("%s (arcos, sem montanha): o marco fica no chão, no meio do 1º quarteirão" % id,
			landmark.is_anchored() and landmark.global_position.distance_to(center) < 0.01)
	_check("%s: o marco no chão tem base e colisão" % id,
			landmark.footprint().has_area() and landmark.get_node_or_null("Solid") != null)
	var top: float = landmark.get_top_y()
	_check("%s: o topo (%.1f m) passa do prédio mais alto possível" % [id, top], top > variant_class.max_total_height())


## A torre ancorada no mirante (15.10): na base que a montanha dá, mais larga,
## com colisão e néon que acende à noite.
func _check_mountain_tower(city: Node, id: String, landmark: Node) -> void:
	var terrain: Node = city.get_node_or_null("BackdropTerrain_%s" % id)
	_check("%s: a montanha existe (200 jogos)" % id, terrain != null)
	if terrain == null:
		return
	var spot: Vector3 = terrain.tower_spot()
	var lookout: Vector3 = terrain.lookout_world()
	print("   torre do %s em %s, topo a %.1f m" % [id, landmark.global_position, landmark.get_top_y()])
	_check("%s: o marco está ancorado" % id, landmark.is_anchored())
	_check("%s: a torre fica no ponto da montanha (no mirante)" % id,
			landmark.global_position.distance_to(spot) < 0.01
			and Vector2(spot.x - lookout.x, spot.z - lookout.z).length() < terrain.field.lookout_radius)
	_check("%s: o bloco cinza da 15.9 saiu" % id, terrain.get_node_or_null("TowerMarker") == null)
	_check_tower_body(id, landmark)


## A forma da torre ancorada: ~6 m de fuste, colisão na base e néon no topo.
func _check_tower_body(id: String, landmark: Node) -> void:
	var base: Rect2 = landmark.footprint()
	_check("%s: a base tem ~6 m (%.1f m)" % [id, base.size.x], absf(base.size.x - 6.0) < 0.01 and absf(base.size.y - 6.0) < 0.01)
	_check("%s: a base tem colisão" % id, landmark.get_node_or_null("Solid") is StaticBody3D)
	_check("%s: entra no grupo que os pinheiros evitam" % id, landmark.is_in_group(&"scatter_keep_out"))
	# 17.10: o fuste é de pedra (a textura PBR do projeto, projetada pelo
	# mundo) e não mais o bloco liso azul-escuro de concreto.
	var shaft: float = landmark.shaft_size()
	var shaft_mesh: MeshInstance3D = null
	var tallest := 0.0
	for child: Node in landmark.find_children("*", "MeshInstance3D", true, false):
		var piece := child as MeshInstance3D
		if piece.mesh is BoxMesh and (piece.mesh as BoxMesh).size.y > tallest:
			tallest = (piece.mesh as BoxMesh).size.y
			shaft_mesh = piece
	var stone: StandardMaterial3D = shaft_mesh.material_override as StandardMaterial3D if shaft_mesh != null else null
	_check("%s: o fuste é de pedra, com relevo (textura projetada pelo mundo e cor clara)" % id,
			stone != null and stone.albedo_texture != null and stone.uv1_triplanar
			and not stone.vertex_color_use_as_albedo and stone.albedo_color.v > 0.5)
	# A cornija em degraus embaixo da plataforma: três anéis mais largos que o
	# fuste, cada vez mais largos de baixo para cima (a silhueta de castelo).
	var steps: Array[Vector2] = []  # (altura do meio, largura)
	for child: Node in landmark.find_children("*", "MeshInstance3D", true, false):
		var piece := child as MeshInstance3D
		if piece.material_override != stone or not (piece.mesh is BoxMesh):
			continue
		var size := (piece.mesh as BoxMesh).size
		if size.y < 1.0 and size.x > shaft + 0.01 and size.x < shaft + 3.0:
			steps.append(Vector2(piece.position.y, size.x))
	steps.sort()
	_check("%s: a cornija tem três degraus, cada vez mais largos (%d)" % [id, steps.size()],
			steps.size() == 3 and steps[0].x < steps[1].x and steps[1].x < steps[2].x
			and steps[0].y < steps[1].y and steps[1].y < steps[2].y)
	# O portal: o vão escuro nas duas faces maiores (a torre fica ao alcance do
	# jogador e era uma parede cega).
	var doors := 0
	for child: Node in landmark.find_children("*", "MeshInstance3D", true, false):
		var piece := child as MeshInstance3D
		var material := piece.material_override as StandardMaterial3D
		if material == null or not (piece.mesh is BoxMesh) or material.albedo_color.v >= 0.1:
			continue
		var size := (piece.mesh as BoxMesh).size
		if size.y > 2.5 and size.y < 3.5 and size.x > 1.2 and size.x < 2.4:
			doors += 1
	print("   portais: %d (vão escuro nas faces da praça e de trás)" % doors)
	_check("%s: as duas faces maiores têm portal (vão escuro)" % id, doors == 2)
	var neon_top := 0.0
	var neon: StandardMaterial3D = landmark.get("_neon_material")
	for child: Node in landmark.find_children("*", "MeshInstance3D", true, false):
		if (child as MeshInstance3D).material_override == neon:
			neon_top = maxf(neon_top, (child as Node3D).global_position.y)
	_check("%s: tem néon no topo (até %.1f m, topo a %.1f m)" % [id, neon_top, landmark.get_top_y()],
			neon_top > landmark.get_top_y() - 8.0)
	landmark.set_night(1.0)
	var night_energy := neon.emission_energy_multiplier
	landmark.set_night(0.0)
	_check("%s: o néon acende à noite (grupo city_night)" % id,
			landmark.is_in_group("city_night") and night_energy > neon.emission_energy_multiplier)


## Com 1000 jogos, a montanha não cabia e a torre do RPG voltava ao meio do primeiro
## quarteirão. Desde a 26.5 a montanha recua com a cidade e existe sempre: a torre
## fica no mirante dela, e nenhum pinheiro, rocha ou coisa sólida na base dela.
## (O marco no chão, sem montanha, continua conferido na floresta e no deserto.)
func _check_landmark_in_huge_city() -> void:
	print("== a torre do RPG na cidade enorme (1000 jogos) ==")
	load("res://tests/quiet_friends.gd").install(root)
	load("res://tests/fake_library.gd").install(root, 1000, false, true)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await physics_frame
	await physics_frame
	_check("a montanha existe", get_nodes_in_group("mountain_trail").size() == 1)
	var landmark: Node3D = city.get_node_or_null("DistrictLandmark_rpg")
	_check("o RPG tem marco", landmark != null)
	if landmark == null:
		city.queue_free()
		await process_frame
		return
	var center: Vector3 = city.get_node("BackdropTerrain_rpg").tower_spot()
	print("   torre em %s; o ponto dela no mirante em %s" % [landmark.global_position, center])
	_check("ancorado no mirante",
			landmark.is_anchored() and landmark.global_position.distance_to(center) < 0.01)
	_check_tower_body("rpg", landmark)
	# 15.13.4: quatro braseiros; a chama brilha mais de noite que de dia.
	_check("a torre tem quatro braseiros (%d)" % landmark._flames.size(), landmark._flames.size() == 4)
	landmark.set_night(0.0)
	var day_glow: float = landmark._flame_material.emission_energy_multiplier
	landmark.set_night(1.0)
	var night_glow: float = landmark._flame_material.emission_energy_multiplier
	_check("a chama é mais forte de noite (%.1f contra %.1f de dia)" % [night_glow, day_glow], night_glow > day_glow * 3.0)
	var light_count := 0
	for light in landmark.find_children("*", "Light3D", true, false):
		light_count += 1
	_check("os braseiros não criam luz nova (só emissão)", light_count == 0)
	var variant_class: GDScript = load("res://worlds/city/building_variant.gd")
	_check("o topo passa do prédio mais alto possível (%.1f m)" % landmark.get_top_y(),
			landmark.get_top_y() > variant_class.max_total_height())

	# Nenhum pinheiro nem rocha na base (com a folga do espalhamento).
	var base: Rect2 = landmark.footprint()
	var world_base := Rect2(Vector2(center.x, center.z) + base.position, base.size)
	var inside := 0
	for child: Node in city.get_children() + [get_first_node_in_group("mountain_trail").get_scatter()]:
		# Só os enfeites do bioma (o BiomeScatter; 19.3: as árvores de rua são um TreeModel, sem família) e a encosta.
		if child.has_method("get_transforms") and (String(child.name).begins_with("BiomeScatter_") or child.name == "SlopeScatter"):
			for index in 8:
				for item: Transform3D in child.get_transforms(index):
					if world_base.grow(0.5).has_point(Vector2(item.origin.x, item.origin.z)):
						inside += 1
	_check("nenhum pinheiro ou rocha na base da torre (%d)" % inside, inside == 0)
	# Nada sólido dentro da base, acima do chão.
	var box := BoxShape3D.new()
	box.size = Vector3(base.size.x, 3.0, base.size.y)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY, center + Vector3(0.0, 2.0, 0.0))
	query.exclude = [(landmark.get_node("Solid") as CollisionObject3D).get_rid()]
	var hits: Array = city.get_world_3d().direct_space_state.intersect_shape(query, 4)
	_check("nada sólido dentro da base da torre (%d)" % hits.size(), hits.is_empty())
	city.queue_free()
	await process_frame


## 19.7: num bairro de arcos (a floresta da Aventura; o deserto da 19.8), o
## marco de telhado fica no chão. Todo marco, ancorado, tem base (para as
## árvores não nascerem dentro dele) e colisão (o jogador não o atravessa).
func _check_anchored_bases() -> void:
	print("== todo marco ancorado tem base e colisão (19.7) ==")
	var holder := Node3D.new()
	root.add_child(holder)
	for district in Profiles.districts():
		if district.landmark_script.is_empty():
			continue
		var landmark: Node3D = load(district.landmark_script).new()
		landmark.category_id = district.id
		landmark.anchor = Vector3(40.0, 0.0, 40.0)
		holder.add_child(landmark)
		var base: Rect2 = landmark.footprint()
		var solid: StaticBody3D = landmark.get_node_or_null("Solid")
		_check("%s: base %s e colisão" % [district.id, base.size],
				landmark.is_anchored() and base.has_area() and base.get_area() >= 0.25 and solid != null)
		_check("%s: emissão toda em luz quente e zero Light3D (28.7)" % district.id,
				_landmark_is_warm_and_lightless(landmark))
	holder.queue_free()
	await process_frame
	_check_no_category_match()


## Fase 28.7: nos bairros antigos, os marcos brilham todos em luz quente (sem criar luz),
## os prédios têm mais janelas acesas mantendo a cor do bairro na fachada/placa, os pórticos
## e a porta usam luz quente sem sombra, e na Leve nenhuma luz nova fica acesa.
func _check_old_districts_warm_light(city: Node) -> void:
	print("== luz quente nos bairros antigos e sem luz extra na Leve (28.7) ==")
	var categories := root.get_node("GameCategories")
	var buildings: Array[Node] = []
	var district_colors: Dictionary[Color, bool] = {}
	var windows_ok := true
	var facade_color_ok := true
	for child: Node in city.get_children():
		if child.name.begins_with("Building_") and "_walls_material" in child:
			buildings.append(child)
			var walls: ShaderMaterial = child._walls_material
			var lit_frac := float(walls.get_shader_parameter("lit_fraction"))
			var win_energy := float(walls.get_shader_parameter("window_energy"))
			windows_ok = windows_ok and lit_frac >= 0.55 and win_energy >= 1.0
			if child.variant.top_walls_material != null:
				windows_ok = windows_ok and is_equal_approx(float(child.variant.top_walls_material.get_shader_parameter("lit_fraction")), lit_frac)
			var expected_neon: Color = categories.get_neon_color(child.category_id)
			var wall_neon: Color = walls.get_shader_parameter("neon_color")
			facade_color_ok = facade_color_ok and wall_neon.is_equal_approx(expected_neon)
			district_colors[wall_neon] = true
	_check("prédios antigos com mais janelas acesas (>= 55%%, %d prédios)" % buildings.size(),
			buildings.size() >= 20 and windows_ok)
	_check("a cor do bairro continua na fachada dos prédios (%d cores distintas)" % district_colors.size(),
			facade_color_ok and district_colors.size() >= 5)

	var sign_colors: Dictionary[Color, bool] = {}
	for child: Node in city.get_children():
		if child.get_script() != null and child.get_script().get_global_name() == "StreetSign":
			for mesh_node: Node in child.find_children("*", "MeshInstance3D", true, false):
				var mat := (mesh_node as MeshInstance3D).material_override as StandardMaterial3D
				if mat != null and mat.emission_enabled:
					sign_colors[mat.emission] = true
	_check("placas de rua mantêm as cores dos bairros (%d cores)" % sign_colors.size(), sign_colors.size() >= 5)

	var landmarks_ok := true
	var landmark_count := 0
	for child: Node in city.get_children():
		if child.name.begins_with("DistrictLandmark_"):
			landmark_count += 1
			landmarks_ok = landmarks_ok and _landmark_is_warm_and_lightless(child)
	_check("todos os %d marcos montados na cidade usam luz quente e zero Light3D" % landmark_count,
			landmark_count >= 5 and landmarks_ok)

	var gates: Array[Node] = city.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("DistrictGate_"))
	var central: Node = city.get_node_or_null("Metro_0")
	var door_lights: Array = city.find_children("*", "DoorLight", true, false)
	var app := root.get_node("AppConfig")
	var backup := FileAccess.get_file_as_string("user://config.cfg")
	var old_quality: String = app.get_quality()
	var old_night: float = city._day_night.get_night()
	app.set_quality("alta")
	city._on_night_changed(1.0)
	var new_lights: Array[OmniLight3D] = []
	for gate: Node in gates:
		var gl: OmniLight3D = gate.get_node_or_null("GateLight")
		if gl != null:
			new_lights.append(gl)
	if central != null:
		for ml: Node in central.find_children("*", "OmniLight3D", false, false):
			new_lights.append(ml as OmniLight3D)
	_check("à noite na Alta, luzes novas (Central + %d pórticos) acendem quentes e sem sombra" % gates.size(),
			new_lights.size() == gates.size() + 2
			and new_lights.all(func(l: OmniLight3D) -> bool: return l.visible and not l.shadow_enabled and _is_warm(l.light_color))
			and door_lights.size() == 1 and not (door_lights[0] as Light3D).shadow_enabled)
	app.set_quality("leve")
	_check("na Leve, nenhuma luz nova da Central ou dos pórticos fica acesa",
			new_lights.all(func(l: OmniLight3D) -> bool: return not l.visible))
	app.set_quality("alta")
	_check("voltando à Alta, reacendem na hora sem sombra",
			new_lights.all(func(l: OmniLight3D) -> bool: return l.visible and not l.shadow_enabled))
	city._on_night_changed(old_night)
	app.set_quality(old_quality)
	var restore := FileAccess.open("user://config.cfg", FileAccess.WRITE)
	restore.store_string(backup)
	restore.close()


func _landmark_is_warm_and_lightless(landmark: Node) -> bool:
	if not landmark.find_children("*", "Light3D", true, false).is_empty():
		return false
	var emissive_count := 0
	for child: Node in landmark.find_children("*", "MeshInstance3D", true, false):
		var mat := (child as MeshInstance3D).material_override as StandardMaterial3D
		if mat != null and mat.emission_enabled:
			emissive_count += 1
			if not _is_warm(mat.emission) or not _is_warm(mat.albedo_color):
				return false
	return emissive_count > 0


func _is_warm(c: Color) -> bool:
	return c.r > 0.9 and c.g >= 0.45 and c.r > c.g and c.g > c.b and c.r - c.b >= 0.35


## Regra 4: nenhum match por categoria nos arquivos de luz/marcos dos bairros.
func _check_no_category_match() -> void:
	var files: Array[String] = [
		"res://worlds/city/city_building.gd",
		"res://worlds/city/door_light.gd",
		"res://worlds/city/district_gate.gd",
	]
	for f: String in DirAccess.get_files_at("res://worlds/city/district_landmarks"):
		if f.ends_with(".gd"):
			files.append("res://worlds/city/district_landmarks/" + f)
	var offenders: Array[String] = []
	for path: String in files:
		var lines := FileAccess.get_file_as_string(path).split("\n")
		for i: int in lines.size():
			var code := lines[i].split("#")[0].strip_edges()
			if code.begins_with("match ") and code.contains("category"):
				offenders.append("%s:%d" % [path, i + 1])
	_check("nenhum match por categoria nos prédios, portas, pórticos ou marcos (%s)" % str(offenders),
			offenders.is_empty())


## 19.10: o marco cresce com o nível de horas do bairro (0 a 3). Todo marco,
## no chão: nível 0 = a altura de sempre; o nível 3 é mais alto que o 0 e a
## altura sobe a cada nível; a mesma entrada dá o mesmo resultado; a base e a
## colisão ficam iguais em todo nível (só a altura cresce; a planta não muda).
func _check_level_growth() -> void:
	print("== o marco cresce com o nível (19.10) ==")
	var landmark_class: GDScript = load("res://worlds/city/district_landmarks/district_landmark.gd")
	_check("o fator: 1,00 no nível 0 e 1,45 no 3; fora da faixa, limitado",
			is_equal_approx(landmark_class.level_factor(0), 1.0)
			and is_equal_approx(landmark_class.level_factor(3), 1.45)
			and is_equal_approx(landmark_class.level_factor(-2), 1.0)
			and is_equal_approx(landmark_class.level_factor(9), 1.45))
	var holder := Node3D.new()
	root.add_child(holder)
	for district in Profiles.districts():
		if district.landmark_script.is_empty():
			continue
		var tops: Array[float] = []
		var bases: Array[Rect2] = []
		var solids_ok := true
		for level in 4:
			var landmark: Node3D = load(district.landmark_script).new()
			landmark.category_id = district.id
			landmark.anchor = Vector3(40.0, 0.0, 40.0)
			landmark.level = level
			holder.add_child(landmark)
			tops.append(landmark.get_top_y())
			bases.append(landmark.footprint())
			solids_ok = solids_ok and landmark.get_node_or_null("Solid") != null
			if level == 0:
				# O nível 0 é idêntico ao de antes: a altura mínima de sempre.
				_check("%s: nível 0 = a altura de sempre (%.1f m)" % [district.id, tops[0]],
						is_equal_approx(landmark.get_top_y(), landmark.min_height()))
			if level == 3:
				var again: Node3D = load(district.landmark_script).new()
				again.category_id = district.id
				again.anchor = Vector3(40.0, 0.0, 40.0)
				again.level = 3
				holder.add_child(again)
				_check("%s: a mesma entrada dá a mesma altura" % district.id,
						is_equal_approx(again.get_top_y(), landmark.get_top_y()))
		_check("%s: a altura sobe a cada nível (%.1f, %.1f, %.1f, %.1f m)" % [district.id, tops[0], tops[1], tops[2], tops[3]],
				tops[0] < tops[1] and tops[1] < tops[2] and tops[2] < tops[3])
		_check("%s: o nível 3 tem ~1,45 vez a altura do 0" % district.id,
				absf(tops[3] / tops[0] - 1.45) < 0.01)
		_check("%s: base e colisão iguais em todo nível (até 5 cm: as pernas inclinadas)" % district.id,
				solids_ok and bases[0].has_area() and bases.all(func(b: Rect2) -> bool:
					return b.position.distance_to(bases[0].position) < 0.05 and b.size.distance_to(bases[0].size) < 0.05))
	holder.queue_free()
	await process_frame


## 19.10: na cidade com as horas falsas (RPG 3, Ação 2, Aventura 1, o resto 0),
## cada marco tem o nível do bairro e a altura certa, e o marco de telhado continua assentado no prédio.
func _check_city_levels() -> void:
	print("== marcos na cidade com horas falsas (19.10) ==")
	load("res://tests/fake_library.gd").install(root, 200, true)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await process_frame
	var grown := 0
	for id: String in city._district_ids:
		var landmark: Node = city.get_node_or_null("DistrictLandmark_%s" % id)
		if landmark == null:
			continue
		var level: int = city.district_level(id)
		_check("%s: o marco tem o nível do bairro (%d)" % [id, level], landmark.level == level)
		var expected: float = landmark.min_height() * (1.0 + 0.15 * level)
		_check("%s: a altura é a do nível (%.1f m)" % [id, expected], is_equal_approx(landmark.get_top_y() - landmark.global_position.y, expected))
		if level > 0:
			grown += 1
		if not landmark.is_anchored():
			# De telhado: continua com o pé no telhado do prédio mais alto.
			var target: Node3D = landmark._tallest_building()
			var roof: Vector3 = target.to_global(landmark.roof_of_tallest())
			_check("%s: o marco de telhado continua assentado no prédio" % id, landmark.global_position.distance_to(roof) < 0.01)
	_check("pelo menos um marco cresceu (%d)" % grown, grown >= 1)
	city.queue_free()
	await process_frame


func _finish() -> void:
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
