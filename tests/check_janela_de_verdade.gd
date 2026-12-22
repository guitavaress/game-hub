extends SceneTree
## Teste da JANELA DE VERDADE (Fase 23.5): "onde a casa está e o que o jogador
## recebe", pela costura da casa na cidade (a biblioteca de teste, a qualidade
## pelo AppConfig, o jogador entrando e saindo pela área da casa):
##   - A ABERTURA: até a cidade ficar pronta, o vidro mostra a vista de reserva
##     (nenhum ponto de retrato, nenhum retrato, o vidro de verdade fechado);
##     pronta, o ponto do retrato entra no próprio vidro e a vista abre em ~1,5 s;
##   - na ALTA e na MÉDIA: o vidro é transparente (o material do vidro de
##     verdade, aberto), a tampa do vão fica aberta, e o espelho vê o retrato
##     num quadro atrás do vidro, na camada que só ele vê;
##   - na LEVE: o vidro mostra o retrato, tirado do próprio vidro (a câmera da
##     foto no meio do vidro, virada para fora, sem a casa e sem as placas), e a
##     tampa do vão fica fechada;
##   - UM AMBIENTE SÓ: em casa, a câmera fica com o ambiente e os atributos da
##     cidade (com o automático ligado na Alta e na Média) e com o mesmo
##     alcance; nenhuma chave liga-desliga do Environment nem dos atributos muda
##     ao entrar ou ao sair;
##   - em casa, a câmera não vê a camada das placas e o viewport usa a oclusão;
##     na rua, as duas coisas voltam;
##   - O SOL FALSO só acende com o sol do lado da janela e acima do horizonte, e
##     a cidade passa à casa a direção do sol de verdade;
##   - a SONDA de interior cobre a sala e o vão da janela, com a luz ambiente do
##     tema;
##   - UMA JANELA SÓ (24.2): o vidro e o caixilho ficam na face de fora da
##     parede, o peitoril cobre o vão, a tampa de oclusão fica atrás do vidro, e
##     nada do prédio (a torre ou a cabana) no vão tem face virada para a sala,
##     nos dois temas e nos dois endereços;
##   - O ESPELHO fica na camada certa (vê o interior e a camada do reflexo, não
##     a cidade) e vê o retrato no lugar do vidro.
## Roda no GRUPO_MATRIZ: a qualidade de partida vem da combinação, e o teste
## passa pelas três. Guarda o config.cfg no começo e devolve no fim.

const CONFIG := "user://config.cfg"
const QUALITIES: Array[String] = ["alta", "media", "leve"]

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var had_config := FileAccess.file_exists(CONFIG)
	var backup := FileAccess.get_file_as_bytes(CONFIG) if had_config else PackedByteArray()
	var app := root.get_node("AppConfig")
	var start_quality: String = app.get_quality()
	for setter in ["set_home_theme", "set_home_layout", "set_home_wall_color", "set_home_neon_color"]:
		app.call(setter, "")
	load("res://tests/quiet_friends.gd").install(root)
	await _check_one_window()
	print("== partindo da qualidade %s, vista %s ==" % [start_quality, app.get_view()])

	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = true  # a abertura de verdade: a cidade monta quadro a quadro
	root.add_child(city)
	await _check_opening(city, start_quality)
	var player: Node = city.get_node("Player")
	while player.in_intro:
		await process_frame
	await create_timer(1.0).timeout  # a tela GAME HUB termina de sumir
	root.get_node("GameLauncher")._poll_timer.paused = true

	# A qualidade de partida primeiro, depois as outras.
	var order: Array[String] = [start_quality]
	for level in QUALITIES:
		if level != start_quality:
			order.append(level)
	for level in order:
		app.set_quality(level)
		await _frames(3)
		await _check_glass(city, level)
		await _check_inside(city, level)
	await _check_sun(city)
	_check_probe(city)
	app.set_quality(start_quality)
	await _frames(2)

	city.queue_free()
	await _frames(2)
	if had_config:
		var restore := FileAccess.open(CONFIG, FileAccess.WRITE)
		restore.store_buffer(backup)
		restore.close()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


## Atrás do vidro, a no máximo 5 cm?
func _is_just_behind_glass(home: Node3D, node: Node3D) -> bool:
	var gap: float = home.to_local(home.get_node("WindowView").global_position).z - home.to_local(node.global_position).z
	return gap > 0.0 and gap <= 0.05


## O meio do vidro, no mundo: na face de fora da parede da janela (a conta é
## feita aqui, e não lida da WINDOW_Z, para o teste não concordar com um erro dela).
func _glass_center(home: Node3D) -> Vector3:
	return home.to_global(Vector3(home.WINDOW_CENTER_X, home.WINDOW_CENTER_Y, -home.ROOM_SIZE.z / 2.0 - home.WALL_THICKNESS))


## UMA JANELA SÓ (24.2): a casa e o prédio por fora, sem a cidade, nos dois temas
## e nos dois prédios (a cabana sem montanha mora na torre).
func _check_one_window() -> void:
	var home_script: GDScript = load("res://worlds/home/home.gd")
	var buildings := {"torre": "res://worlds/city/home_tower.gd", "cabana": "res://worlds/city/home_cabin.gd"}
	for theme: String in ["loft", "cabana"]:
		print("== uma janela só (o tema %s) ==" % theme)
		var home: Node3D = home_script.new()
		home.set_choices({"theme": theme})
		root.add_child(home)
		await process_frame
		_check("%s: a casa montou com o tema" % theme, home.get_profile().id == theme)
		_check_window_place(home, theme)
		for kind: String in buildings:
			var building: Node3D = (load(buildings[kind]) as GDScript).new()
			building.home_place = home.global_transform
			root.add_child(building)
			await process_frame
			_check_seen_from_inside(home, building, "%s no prédio %s" % [theme, kind])
			building.queue_free()
			await process_frame
		home.queue_free()
		await process_frame


## O vidro, o caixilho, o peitoril, o quadro do espelho, a colisão e a tampa.
func _check_window_place(home: Node3D, tag: String) -> void:
	var inner: float = -home.ROOM_SIZE.z / 2.0
	var outer: float = inner - home.WALL_THICKNESS
	var left: float = home.WINDOW_LEFT
	var right: float = home.WINDOW_RIGHT
	var sill_y: float = home.WINDOW_SILL_Y
	var glass: MeshInstance3D = home.get_node("WindowView")
	_check("%s: o vidro fica na face de fora da parede (z %.2f)" % [tag, glass.position.z],
			glass.position.distance_to(home.to_local(_glass_center(home))) < 0.02)
	var bars: Array[AABB] = []
	for child in home.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).material_override == home._material_of(home.get_profile().window_frame):
			var box := _box_of(child)
			if box.end.z < inner + 0.1 and box.get_center().x > left - 0.1 and box.get_center().x < right + 0.1 and box.position.y > sill_y - 0.1:
				bars.append(box)
	# 3 deitadas (o pé, a travessa e o alto) e uma em pé a cada quadro do vidro.
	var expected: int = 3 + roundi(home.WINDOW_SIZE.x / home.WINDOW_PANE) + 1
	_check("%s: um caixilho só (%d barras de %d), encostado no vidro, na face de fora" % [tag, bars.size(), expected],
			bars.size() == expected and bars.all(func(b: AABB) -> bool:
				return b.position.z >= outer - 0.001 and b.end.z <= outer + 0.1))
	var edge := _box_of(home.get_node("WindowSill"))
	var sill := _box_of(home.get_node("WindowSillReveal"))
	_check("%s: o peitoril cobre o vão, do vidro até a beirada na sala, na altura de sempre" % tag,
			sill.position.z <= outer + 0.001 and sill.end.z >= edge.position.z - 0.001 and edge.end.z >= inner + 0.2
			and sill.position.x <= left + 0.001 and sill.end.x >= right - 0.001
			and is_equal_approx(sill.end.y, sill_y) and is_equal_approx(edge.end.y, sill_y))
	# Nada da parede chega à altura do peitoril no vão (brigaria com ele).
	var under := _box_of(home.get_node("WallNorth"))
	_check("%s: a parede de baixo encosta no pé do peitoril" % tag, is_equal_approx(under.end.y, sill.position.y))
	var mirror_view: MeshInstance3D = home.get_mirror_view()
	var behind := glass.position.z - mirror_view.position.z
	_check("%s: o quadro do espelho fica logo atrás do vidro (%.2f m)" % [tag, behind], behind > 0.0 and behind <= 0.05)
	# A colisão enche o vão inteiro: ninguém entra nele.
	var block: StaticBody3D = home.get_node("WindowBlock")
	var solid: Vector3 = ((block.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
	var stop := AABB(block.position - solid / 2.0, solid).grow(0.001)
	_check("%s: a colisão enche o vão, da parede de baixo à de cima" % tag, stop.encloses(
			AABB(Vector3(left, under.end.y, outer), Vector3(right - left, home.WINDOW_SIZE.y + sill_y - under.end.y, inner - outer))))
	# A tampa da Leve: atrás do vidro (na frente, ela o apagaria).
	var cover: OccluderInstance3D = home.get_window_occluder()
	var cover_front: float = cover.position.z + (cover.occluder as BoxOccluder3D).size.z / 2.0
	_check("%s: a tampa de oclusão fica atrás do vidro (%.2f)" % [tag, cover_front],
			cover_front < glass.position.z and cover_front > glass.position.z - 0.1)


## O PRÉDIO NÃO APARECE NO VÃO: nenhum triângulo dele, dentro do vão da janela,
## mostra a face para alguém na sala. Olha os triângulos, e não o tipo da malha:
## uma caixa tem lados, e os lados aparecem.
func _check_seen_from_inside(home: Node3D, building: Node3D, tag: String) -> void:
	var outer: float = -home.ROOM_SIZE.z / 2.0 - home.WALL_THICKNESS
	# Só o vão (as beiradas do prédio em volta dele podem aparecer), até 30 cm.
	var hole := AABB(Vector3(home.WINDOW_LEFT, home.WINDOW_SILL_Y, outer - 0.3),
			Vector3(home.WINDOW_SIZE.x, home.WINDOW_SIZE.y, 0.3)).grow(-0.04)
	var eyes: Array[Vector3] = []
	for x: float in [-4.0, home.WINDOW_CENTER_X, 4.0]:
		for y: float in [0.3, 1.7, 2.8]:
			for z: float in [-home.ROOM_SIZE.z / 2.0 + 0.4, 2.0]:
				eyes.append(Vector3(x, y, z))
	var in_hole := 0
	var seen := {}
	for node: Node in building.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		var to_home: Transform3D = home.global_transform.affine_inverse() * piece.global_transform
		if piece.mesh == null or not (to_home * piece.mesh.get_aabb()).grow(0.001).intersects(hole):
			continue
		var material := piece.material_override as BaseMaterial3D
		var both_sides := material != null and material.cull_mode != BaseMaterial3D.CULL_BACK
		var faces := piece.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var a := to_home * faces[i]
			var b := to_home * faces[i + 1]
			var c := to_home * faces[i + 2]
			if not AABB(a, Vector3.ZERO).expand(b).expand(c).grow(0.001).intersects(hole):
				continue
			in_hole += 1
			# Na Godot, a frente do triângulo é a do sentido horário.
			var front := (c - a).cross(b - a)
			if both_sides or eyes.any(func(eye: Vector3) -> bool: return front.dot(eye - a) > 0.0):
				seen[str(building.get_path_to(node))] = true
	# O vidro (2 triângulos) e as barras (2 cada uma; as das beiradas ficam na borda).
	var bars: MeshInstance3D = building.find_child("WindowBars", true, false)
	_check("%s: o caixilho de fora é uma malha só, com as barras do da casa" % tag, bars != null
			and bars.mesh.get_faces().size() == home.window_bars(home.WINDOW_BAR).size() * 6)
	_check("%s: o vidro e o caixilho de fora estão no vão (%d triângulos)" % [tag, in_hole], in_hole >= 10)
	_check("%s: e nada deles tem face virada para a sala %s" % [tag, str(seen.keys())], seen.is_empty())


func _box_of(mesh: MeshInstance3D) -> AABB:
	return mesh.transform * mesh.get_aabb()


## A ABERTURA: quadro a quadro até a cidade ficar pronta, o vidro fica na
## reserva; depois, a vista abre em ~1,5 s.
func _check_opening(city: Node, level: String) -> void:
	print("== a abertura (%s) ==" % level)
	var home: Node3D = city.get_home()
	var view: Node = home.get_window_view()
	var frames := 0
	var shown_early := false
	var point_early := false
	var portrait_early := false
	var glass_open_early := 0.0
	while not city.is_city_ready():
		frames += 1
		shown_early = shown_early or home.is_outside_shown()
		point_early = point_early or not get_nodes_in_group(&"window_view_point").is_empty()
		portrait_early = portrait_early or view.has_portrait()
		glass_open_early = maxf(glass_open_early, home.get_glass_mix())
		await process_frame
	_check("a cidade montou em %d quadros (a abertura foi olhada quadro a quadro)" % frames, frames > 5)
	_check("até a cidade ficar pronta: nenhum ponto de retrato e nenhum retrato",
			not shown_early and not point_early and not portrait_early)
	_check("até a cidade ficar pronta: o vidro de verdade fechado (a reserva, %.2f)" % glass_open_early,
			glass_open_early == 0.0)
	_check("a cidade pronta avisou a casa", home.is_outside_shown())
	var points := get_nodes_in_group(&"window_view_point")
	var point: Node3D = home.get_view_point()
	_check("um ponto de retrato só, o da casa", points.size() == 1 and point != null and points[0] == point)
	if point != null:
		var glass_center: Vector3 = _glass_center(home)
		_check("o ponto fica no meio do vidro", point.global_position.distance_to(glass_center) < 0.05)
		_check("o ponto olha para fora, para onde a janela olha",
				(-point.global_basis.z).dot(-home.global_basis.z) > 0.999)
		_check("o ponto esconde as placas dos bairros (o mundo pediu)",
				point.hidden_layers == DistrictSign.RENDER_LAYER_MASK and home.outside_hidden_layers == DistrictSign.RENDER_LAYER_MASK)
	# A entrada: no meio dela o vidro ainda não abriu de todo; no fim, sim.
	await create_timer(home.GLASS_FADE_SECONDS * 0.4).timeout
	var halfway: float = home.get_glass_mix()
	await create_timer(home.GLASS_FADE_SECONDS * 0.6 + 0.3).timeout
	_check("o vidro abre aos poucos, em ~%.1f s (no meio %.2f, no fim %.2f)" % [home.GLASS_FADE_SECONDS, halfway, home.get_glass_mix()],
			halfway > 0.05 and halfway < 0.95 and is_equal_approx(home.get_glass_mix(), 1.0))
	_check("o retrato também entra em ~1,5 s (%.1f s)" % view.FADE_IN_SECONDS, is_equal_approx(view.FADE_IN_SECONDS, 1.5))
	_check("o retrato entrou", view.has_portrait())


## O vidro numa qualidade: transparente na Alta e na Média, o retrato na Leve.
func _check_glass(city: Node, level: String) -> void:
	print("== o vidro (%s) ==" % level)
	var home: Node3D = city.get_home()
	var view: Node = home.get_window_view()
	var glass: ShaderMaterial = home.get_glass_material()
	var mirror_view: MeshInstance3D = home.get_mirror_view()
	var portrait_material: ShaderMaterial = mirror_view.material_override as ShaderMaterial
	var live := level != "leve"
	_check("%s: o vidro %s" % [level, "é de verdade (transparente)" if live else "mostra o retrato"],
			glass != null and (glass.get_shader_parameter("live") == true) == live)
	if live:
		_check("%s: o vidro está aberto (a vista de reserva saiu)" % level, is_equal_approx(float(glass.get_shader_parameter("view_mix")), 1.0))
		_check("%s: o vidro não é o material do retrato" % level, glass != portrait_material)
	else:
		_check("%s: o vidro é o material do retrato, com a foto" % level, glass == portrait_material
				and glass.get_shader_parameter("view_texture") != null)
	_check("%s: a tampa do vão da janela %s" % [level, "aberta" if live else "fechada"],
			home.get_window_occluder() != null and home.get_window_occluder().visible == not live)

	# O retrato é tirado do próprio vidro: pede-se um novo, e a câmera dele é
	# conferida enquanto ele é tirado.
	view.on_world_changed()
	var camera: Camera3D = view.get_capture_camera()
	var glass_center: Vector3 = _glass_center(home)
	_check("%s: a foto é tirada do meio do vidro, virada para fora" % level, camera != null
			and camera.global_position.distance_to(glass_center) < 0.05
			and (-camera.global_basis.z).dot(-home.global_basis.z) > 0.999)
	_check("%s: a foto não vê a casa, o corpo do jogador nem as placas" % level, camera != null
			and camera.cull_mask & (home.INTERIOR_LAYER_MASK | AvatarBody.player_layers() | DistrictSign.RENDER_LAYER_MASK) == 0
			and camera.cull_mask & 1 != 0)
	for i in 20:
		if view.is_settled():
			break
		await process_frame

	# O espelho: vê a casa e a camada do reflexo, não a cidade; o retrato fica
	# no lugar do vidro.
	var mirror: Node = home.get_furniture("espelho")
	var mirror_camera: Camera3D = mirror.get_mirror_camera()
	var player_camera: Camera3D = city.get_node("Player").get_node("Head/Camera3D")
	var reflection := AvatarBody.reflection_layers()
	_check("%s: o espelho vê o interior e a camada do reflexo, e não a cidade" % level,
			mirror_camera.cull_mask & home.INTERIOR_LAYER_MASK != 0 and mirror_camera.cull_mask & reflection != 0
			and mirror_camera.cull_mask & 1 == 0)
	_check("%s: o quadro do retrato fica só na camada do reflexo (o jogador não o vê)" % level,
			mirror_view.layers == reflection and player_camera.cull_mask & reflection == 0)
	_check("%s: o quadro tem o retrato (o mesmo material que a foto preenche)" % level,
			portrait_material.get_shader_parameter("live") != true
			and portrait_material.get_shader_parameter("view_texture") != null
			and is_equal_approx(float(portrait_material.get_shader_parameter("view_mix")), 1.0))
	if live:
		_check("%s: o quadro fica aceso, logo atrás do vidro (o espelho vê o retrato)" % level,
				mirror_view.visible and _is_just_behind_glass(home, mirror_view))
	else:
		_check("%s: sem o quadro (o vidro já é o retrato, e o espelho vê o vidro)" % level, not mirror_view.visible
				and home.get_node("WindowView").layers == home.INTERIOR_LAYER_MASK)


## Em casa e na rua: a câmera fica com o ambiente da cidade; as placas e a
## oclusão mudam; nenhuma chave do Environment muda na porta.
func _check_inside(city: Node, level: String) -> void:
	print("== em casa e na rua (%s) ==" % level)
	var home: Node3D = city.get_home()
	var player: Node3D = city.get_node("Player")
	var camera: Camera3D = player.get_node("Head/Camera3D")
	var day_night: Node = city._day_night
	var environment: Environment = day_night.environment
	var attributes: CameraAttributesPractical = day_night.camera_attributes
	var outside: Transform3D = Transform3D(Basis.IDENTITY, city.PLAYER_SPAWN)
	player.teleport_to(outside)
	await _until(func() -> bool: return not player.is_indoors())
	var far_outside: float = camera.far
	var switches_before := _switches(environment)
	var attribute_switches := _switches(attributes)

	player.teleport_to(home.get_spawn_transform())
	await _until(func() -> bool: return player.is_indoors())
	_check("%s: entrou em casa pela área da casa" % level, player.is_indoors())
	_check("%s: em casa, a câmera fica com o ambiente da cidade (sem o dela)" % level,
			camera.environment == null and _world_environment(camera) == environment)
	_check("%s: em casa, a câmera fica com os atributos da cidade (sem os dela)" % level,
			camera.attributes == null and camera.get_world_3d().camera_attributes == attributes)
	_check("%s: o automático %s (como na rua)" % [level, "ligado" if level != "leve" else "desligado"],
			attributes.auto_exposure_enabled == (level != "leve"))
	_check("%s: em casa, o mesmo alcance da rua (%.0f m)" % [level, camera.far], camera.far == far_outside)
	_check("%s: em casa, a câmera não vê as placas dos bairros" % level, camera.cull_mask & DistrictSign.RENDER_LAYER_MASK == 0)
	_check("%s: em casa, o viewport usa a oclusão" % level, camera.get_viewport().use_occlusion_culling)
	_check("%s: entrar não mudou nenhuma chave do Environment %s" % [level, _changed(switches_before, environment)],
			_changed(switches_before, environment).is_empty())
	_check("%s: nem dos atributos %s" % [level, _changed(attribute_switches, attributes)],
			_changed(attribute_switches, attributes).is_empty())

	player.teleport_to(outside)
	await _until(func() -> bool: return not player.is_indoors())
	_check("%s: saiu de casa" % level, not player.is_indoors())
	_check("%s: na rua, a câmera volta a ver as placas" % level, camera.cull_mask & DistrictSign.RENDER_LAYER_MASK != 0)
	_check("%s: na rua, o viewport deixa a oclusão" % level, not camera.get_viewport().use_occlusion_culling)
	_check("%s: sair não mudou nenhuma chave do Environment %s" % [level, _changed(switches_before, environment)],
			_changed(switches_before, environment).is_empty() and _changed(attribute_switches, attributes).is_empty())
	_check("%s: na rua, a câmera continua sem ambiente nem atributos próprios" % level,
			camera.environment == null and camera.attributes == null and camera.far == far_outside)


## O sol falso: aceso só com o sol do lado da janela e acima do horizonte; e a
## cidade passa a direção do sol de verdade.
func _check_sun(city: Node) -> void:
	print("== o sol falso ==")
	var home: Node3D = city.get_home()
	var sun: SpotLight3D = home.get_sunlight()
	var day_night: Node = city._day_night
	day_night.update_now()
	var real_sun: DirectionalLight3D = city._sky_lights()[0]
	var expected: Vector3 = (home.global_basis.inverse() * -real_sun.global_basis.z).normalized()
	_check("a cidade passa à casa a direção do sol de verdade",
			home.sun_travel_local().is_equal_approx(expected) or home.sun_travel_local().distance_to(expected) < 0.001)
	home.set_night(0.0)
	var cases := [
		["de cima, entrando pela janela", Vector3(0.1, -0.6, 0.8), true],
		["baixo, mas ainda do lado da janela", Vector3(-0.5, -0.25, 0.8), true],
		["por trás da casa (do lado da porta)", Vector3(0.0, -0.6, -0.8), false],
		["rente à parede da janela", Vector3(1.0, -0.4, 0.0), false],
		["abaixo do horizonte (subindo)", Vector3(0.0, 0.3, 0.95), false],
	]
	for case: Array in cases:
		home.set_sun_direction(home.global_basis * (case[1] as Vector3).normalized())
		var on: bool = case[2]
		_check("sol %s: %s" % [case[0], "aceso" if on else "apagado"],
				sun.visible == on and (sun.light_energy > 0.0 if on else true))
		if on:
			var aim := -sun.transform.basis.z
			_check("   e mirando o meio do vidro", (-sun.transform.basis.z).dot((home.to_local(_glass_center(home)) - sun.position).normalized()) > 0.99999)
			_check("   e apontado pela direção do sol (%.3f)" % aim.dot((case[1] as Vector3).normalized()),
					aim.dot((case[1] as Vector3).normalized()) > 0.999)
	home.set_sun_direction(home.global_basis * Vector3(0.1, -0.6, 0.8).normalized())
	home.set_night(1.0)
	_check("à noite, apagado mesmo do lado da janela", not sun.visible)
	_check("a luz do dia falsa saiu (a sonda faz o papel dela)", home.find_child("Daylight", false, false) == null)

	# Revisão da 23.5: a casa mudou de lugar (move_to) e ficou de costas para o
	# mesmo sol: ele passa a vir do lado da porta e apaga; de volta, acende.
	var lit_world: Vector3 = home.global_basis * Vector3(0.1, -0.6, 0.8).normalized()
	var place: Transform3D = home.global_transform
	home.set_night(0.0)
	home.set_sun_direction(lit_world)
	_check("antes do move_to: o sol do lado da janela, aceso", sun.visible)
	home.move_to(Transform3D(place.basis.rotated(Vector3.UP, PI), place.origin))
	var turned_local: Vector3 = (home.global_basis.orthonormalized().inverse() * lit_world).normalized()
	_check("depois do move_to (a casa virada), o sol é lido pelo giro novo (%s)" % str(home.sun_travel_local()),
			home.sun_travel_local().distance_to(turned_local) < 0.001 and home.sun_travel_local().z < 0.0)
	_check("   e o mesmo sol, agora do lado da porta, apaga", not sun.visible)
	home.move_to(place)
	_check("de volta ao lugar: o sol acende de novo e aponta pela direção dele",
			sun.visible and (-sun.transform.basis.z).dot(Vector3(0.1, -0.6, 0.8).normalized()) > 0.999)
	await _frames(2)

	# Revisão da 23.5: com o céu do Sky3D, a cidade passa o sol dele à casa.
	var app := root.get_node("AppConfig")
	var original_sky: String = app.get_sky()
	app.set_sky("sky3d")
	await _frames(2)
	day_night.update_now()
	var sky3d_sun: DirectionalLight3D = city._sky_lights()[0]
	var sky3d_expected: Vector3 = (home.global_basis.orthonormalized().inverse() * -sky3d_sun.global_basis.z).normalized()
	_check("com o Sky3D, o sol de verdade é o dele", city._sky3d != null and sky3d_sun == city._sky3d.sun)
	_check("com o Sky3D, a casa recebe a direção do sol dele",
			home.sun_travel_local().distance_to(sky3d_expected) < 0.001)
	home.set_night(0.0)
	_check("com o Sky3D, o sol falso acende só do lado da janela (de frente: %.2f)" % home.sun_facing(),
			sun.visible == (home.sun_facing() > 0.0))
	home.set_sun_direction(home.global_basis * Vector3(0.1, -0.6, 0.8).normalized())
	_check("com o Sky3D, o sol do lado da janela acende o sol falso", sun.visible)
	app.set_sky(original_sky)
	await _frames(2)
	day_night.update_now()


## A sonda de interior: do tamanho da sala, de interior, com a luz do tema.
func _check_probe(city: Node) -> void:
	print("== a sonda da sala ==")
	var home: Node3D = city.get_home()
	var probe: ReflectionProbe = home.get_probe()
	var profile: HomeProfile = home.get_profile()
	_check("a sonda existe, de interior, com a projeção na caixa", probe != null and probe.interior and probe.box_projection)
	if probe == null:
		return
	# 24.2: ela só cresce para o lado da janela, até o vidro; nos outros lados, a
	# caixa aprovada na 23.5.2. O ponto de onde ela olha não sai do meio da sala.
	var box := AABB(probe.position - probe.size / 2.0, probe.size)
	# (A folga é escrita aqui, e não lida da casa: mudar a PROBE_MARGIN tem de falhar.)
	var approved_size: Vector3 = home.ROOM_SIZE + Vector3.ONE * 0.4
	var approved := AABB(Vector3(0.0, home.ROOM_SIZE.y / 2.0, 0.0) - approved_size / 2.0, approved_size)
	_check("do tamanho da sala com folga (%s), igual à de antes fora do lado da janela" % str(probe.size),
			box.end.is_equal_approx(approved.end) and is_equal_approx(box.position.x, approved.position.x)
			and is_equal_approx(box.position.y, approved.position.y))
	var glass_z: float = home.to_local(_glass_center(home)).z
	_check("do lado da janela, ela vai até o vidro, sem passar dele mais que 2 cm (%.2f)" % box.position.z,
			box.position.z < glass_z and box.position.z >= glass_z - 0.02)
	_check("e continua olhando do meio da sala",
			(probe.position + probe.origin_offset).is_equal_approx(Vector3(0.0, home.ROOM_SIZE.y / 2.0, 0.0)))
	# 23.5.2: a menos de blend_distance da borda, a sonda some e volta a luz do
	# céu. Com 1 m (o padrão da Godot), as paredes, o chão e o teto caíam nessa
	# faixa, e a luz ambiente do tema não chegava à sala.
	var full_box := box.grow(-probe.blend_distance)
	var room_box := AABB(Vector3(-home.ROOM_SIZE.x / 2.0, 0.0, -home.ROOM_SIZE.z / 2.0), home.ROOM_SIZE)
	_check("a sonda ilumina a sala por inteiro, até as paredes, o chão e o teto (borda de %.2f m)" % probe.blend_distance,
			full_box.encloses(room_box) and probe.reflection_mask & home.INTERIOR_LAYER_MASK != 0)
	_check("desenhada uma vez, só com a camada da casa", probe.update_mode == ReflectionProbe.UPDATE_ONCE
			and probe.cull_mask == home.INTERIOR_LAYER_MASK)
	_check("a luz ambiente é a cor do tema", probe.ambient_mode == ReflectionProbe.AMBIENT_COLOR)
	# A primeira sonda cria o atlas inteiro de reflexos; com o padrão (64 lugares) ele
	# ocupa ~500 MB de vídeo. A casa tem a única sonda do projeto: 8 lugares bastam.
	var atlas_count: int = ProjectSettings.get_setting("rendering/reflections/reflection_atlas/reflection_count", 64)
	_check("o atlas de reflexos tem 8 lugares (%d), e não os 64 do padrão (~500 MB)" % atlas_count, atlas_count == 8)
	var night: float = home.get_night()
	home.set_night(0.0)
	var day_ok: bool = probe.ambient_color.is_equal_approx(profile.ambient_day_color) \
			and is_equal_approx(probe.ambient_color_energy, profile.ambient_day_energy)
	home.set_night(1.0)
	var night_ok: bool = probe.ambient_color.is_equal_approx(profile.ambient_night_color) \
			and is_equal_approx(probe.ambient_color_energy, profile.ambient_night_energy)
	_check("de dia a do dia, à noite a da noite (cor e força do perfil)", day_ok and night_ok)
	home.set_night(night)


# --- Ajudantes -------------------------------------------------------------------

## O Environment que a câmera usa de verdade (o dela ou o do mundo).
func _world_environment(camera: Camera3D) -> Environment:
	if camera.environment != null:
		return camera.environment
	var world := camera.get_world_3d()
	return world.environment if world.environment != null else world.fallback_environment


## Todas as chaves liga-desliga (bool) gravadas de um recurso, pelo nome.
func _switches(resource: Resource) -> Dictionary:
	var found := {}
	for info: Dictionary in resource.get_property_list():
		if int(info["type"]) == TYPE_BOOL and int(info["usage"]) & PROPERTY_USAGE_STORAGE:
			found[info["name"]] = resource.get(info["name"])
	return found


## As chaves que mudaram desde "before".
func _changed(before: Dictionary, resource: Resource) -> Array[String]:
	var changed: Array[String] = []
	var now := _switches(resource)
	for key: String in before:
		if now.get(key) != before[key]:
			changed.append(key)
	return changed


## Espera (quadros de física) até a condição valer, no máximo 60.
func _until(condition: Callable) -> void:
	for i in 60:
		if condition.call():
			break
		await physics_frame
	await process_frame


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
