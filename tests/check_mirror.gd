extends SceneTree
## Teste do espelho da casa (Fase 13.10). Guarda o config.cfg e devolve no fim.
##   - longe do espelho, ou de costas para ele, o reflexo fica desligado; de
##     perto e olhando, liga (e o corpo aparece);
##   - a resolução segue a qualidade; na Leve, desenha um quadro sim, um não;
##   - a câmera do jogador não vê a camada do reflexo, e a do espelho vê;
##   - a câmera do espelho fica no reflexo do olho (simétrico ao plano do vidro),
##     com o corte no vidro;
##   - fora de casa, desligado;
##   - trocar as cores do avatar no config.cfg pinta o corpo do reflexo;
##   - Fase 20.3: o espelho não tem corpo próprio, reflete o inteiro do jogador
##     (PlayerAvatar), e não vê o corpo de primeira pessoa.
##   - Fase 23.5: o espelho vê o retrato da janela num quadro só dele, no lugar
##     do vidro de verdade (a cidade não entra no espelho).
##   - Fase 25.2: o filme do reflexo é uma curva (não corta no branco); a barra não
##     passa do limiar do glow, em nenhum tema, hora nem depois de trocar de tema;
##     e a luz do rosto é vista pela câmera do espelho, e só por ela.
##   - Fase 25.4: com o provador aberto, desenha de qualquer distância; a luz do
##     provador não existe fora dele.

const CONFIG := "user://config.cfg"
const REFLECTION_MASK := 1 << 18
## A light_cull_mask de fábrica: acende todas as camadas.
const ALL_LAYERS := 0xFFFFFFFF
## O brilho da barra que ainda não vira véu (medido em tools/medir_brilho_espelho.gd): de
## dia e à noite, quando o olho automático abre.
const BAR_DAY_MAX := 1.0
const BAR_NIGHT_MAX := 0.4
## Na Leve (sem o olho automático), abaixo disto a barra parece apagada à noite.
const BAR_LIGHT_NIGHT_MIN := 0.8
## As camadas do corpo de primeira pessoa (16 em casa, 17 fora).
const FIRST_PERSON_MASK := (1 << 15) | (1 << 16)

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var app = root.get_node("AppConfig")
	var backup := FileAccess.get_file_as_string(CONFIG)
	for setter in ["set_home_theme", "set_home_layout", "set_home_wall_color", "set_home_neon_color"]:
		app.call(setter, "")
	app.set_view("first")  # a conta do reflexo abaixo usa o olho na cabeça
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(1.0).timeout
	root.get_node("GameLauncher")._poll_timer.paused = true
	var player = city.get_node("Player")
	var camera: Camera3D = player.get_node("Head/Camera3D")
	var home = city.get_home()
	var mirror = home.get_furniture("espelho")
	var viewport: SubViewport = mirror.get_viewport_node()
	var mirror_camera: Camera3D = mirror.get_mirror_camera()

	print("== montagem ==")
	_check("a casa tem o espelho, na âncora da disposição", mirror != null
			and mirror.position.is_equal_approx(home.get_anchor_transform(home.get_layout().placements["espelho"]).origin))
	_check("a câmera do jogador não vê o reflexo", camera.cull_mask & REFLECTION_MASK == 0)
	_check("a câmera do espelho vê o reflexo e o interior", mirror_camera.cull_mask & REFLECTION_MASK != 0
			and mirror_camera.cull_mask & (1 << 19) != 0 and mirror_camera.cull_mask & 1 == 0)
	_check("e não vê o corpo de primeira pessoa", mirror_camera.cull_mask & FIRST_PERSON_MASK == 0)
	# 23.5: na Alta e na Média o vidro é de verdade (a cidade atrás), e o espelho
	# não vê a cidade: ele vê o retrato num quadro atrás do vidro, na camada dele.
	var portrait: MeshInstance3D = home.get_mirror_view()
	_check("o espelho vê o retrato da janela no lugar do vidro (23.5)", portrait != null
			and portrait.layers == REFLECTION_MASK
			and (portrait.material_override as ShaderMaterial).get_shader_parameter("live") != true)
	_check("o espelho não tem corpo próprio", mirror.get_node_or_null("ReflectionBody") == null
			and mirror.find_children("*", "Skeleton3D", true, false).is_empty())
	_check("o corpo do espelho é o inteiro do jogador", mirror.get_body() == player.get_avatar().get_full_body())
	_check("o corpo do reflexo está só na camada do reflexo", _body_layers(mirror) == REFLECTION_MASK)

	print("== a luz do espelho (25.2) ==")
	var film: Environment = mirror_camera.environment
	_check("o reflexo entrega a luz como ela é: o filme é o da tela", film.tonemap_mode == Environment.TONE_MAPPER_LINEAR
			and is_equal_approx(film.tonemap_exposure, 1.0) and viewport.use_hdr_2d)
	_check("sem glow nem exposição automática no reflexo", not film.glow_enabled
			and not (mirror_camera.attributes as CameraAttributesPractical).auto_exposure_enabled)
	var quality_now: String = app.get_quality()
	app.set_quality("alta")
	_check_lights(home, mirror, camera, "loft")
	app.set_home_theme("cabana")
	await _frames(4)
	_check_lights(home, mirror, camera, "cabana")
	# A troca de qualidade com a casa montada: a força nova vale já, com a noite de agora.
	var bar: StandardMaterial3D = (mirror.get_node("MirrorSconce") as MeshInstance3D).material_override
	var night_now: float = home.get_night()
	home.set_night(1.0)
	app.set_quality("leve")
	_check("Leve: à noite a barra continua parecendo acesa (%.2f)" % bar.emission_energy_multiplier,
			bar.emission_energy_multiplier >= BAR_LIGHT_NIGHT_MIN)
	app.set_quality("media")
	_check("Média: de volta abaixo do glow (%.2f)" % bar.emission_energy_multiplier,
			bar.emission_energy_multiplier <= BAR_NIGHT_MAX)
	home.set_night(night_now)
	app.set_quality(quality_now)
	app.set_home_theme("")
	await _frames(4)

	print("== ligado só quando importa ==")
	player.teleport_to(home.get_spawn_transform())
	player.set_indoors(true)
	await _frames(4)
	# Uma tela nova nasce com lixo de memória, e o vidro a mostra mesmo com o espelho desligado.
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	app.set_quality("media" if quality_now != "media" else "alta")
	_check("longe: trocar a qualidade desenha o reflexo uma vez", viewport.render_target_update_mode == SubViewport.UPDATE_ONCE)
	app.set_quality(quality_now)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await _frames(4)
	_check("no ponto de nascer (longe), desligado", not mirror.is_active()
			and viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	_stand_in_front(player, home, mirror, 1.8, false)
	await _frames(4)
	_check("a 1,8 m e olhando, ligado (e a câmera do espelho vê o corpo)", mirror.is_active()
			and _body_layers(mirror) & mirror.get_mirror_camera().cull_mask != 0)
	var body_spot: Vector3 = player.to_global(Vector3(0.0, 0.0, player.get_avatar().FIRST_PERSON_BACK))
	_check("o corpo está onde o jogador está (um pouco atrás da câmera)",
			mirror.get_body().global_position.distance_to(body_spot) < 0.01)
	_stand_in_front(player, home, mirror, 1.8, true)
	await _frames(4)
	_check("de costas para o espelho, desligado", not mirror.is_active())
	_stand_in_front(player, home, mirror, 1.8, false)
	await _frames(4)
	player.set_indoors(false)
	await _frames(3)
	_check("fora de casa, desligado", not mirror.is_active())
	player.set_indoors(true)
	await _frames(3)
	_check("de volta em casa, liga de novo", mirror.is_active())

	print("== na terceira pessoa (20.4: a distância é medida pelo jogador) ==")
	player.toggle_view()
	_stand_in_front(player, home, mirror, 3.4, false)
	await create_timer(0.6).timeout
	await _frames(2)
	var eye_distance: float = camera.global_position.distance_to(mirror.get_glass_center())
	_check("com o jogador a 3,4 m e a câmera a %.1f m (mais que %.1f), ligado" % [eye_distance, mirror.ACTIVE_DISTANCE],
			eye_distance > mirror.ACTIVE_DISTANCE and mirror.is_active())
	_check("e o reflexo sai da câmera", mirror_camera.global_position.distance_to(mirror.reflect_point(camera.global_position)) < 0.01)
	_stand_in_front(player, home, mirror, 4.8, false)
	await _frames(4)
	_check("com o jogador a 4,8 m, desligado", not mirror.is_active())
	player.focus_on(mirror)
	await create_timer(1.0).timeout
	_check("mas o provador aberto dali liga o espelho (25.4)", mirror.is_focused() and mirror.is_active())
	player.leave_focus(true)
	# Quadros de desenho: depois de um quadro lento, vários passos da física cabem num só.
	for i in 3:
		await process_frame
	_check("e, fechado, ele desliga", not mirror.is_active())
	player.toggle_view()
	_stand_in_front(player, home, mirror, 1.8, false)
	await create_timer(0.6).timeout
	await _frames(2)

	print("== a conta do reflexo ==")
	var eye := camera.global_position
	var mirrored: Vector3 = mirror.reflect_point(eye)
	var middle := (eye + mirrored) / 2.0
	var normal: Vector3 = mirror.get_normal()
	_check("o meio entre o olho e o reflexo fica no plano do vidro", absf((middle - mirror.get_glass_center()).dot(normal)) < 0.001)
	_check("o olho e o reflexo estão na mesma reta da normal", (mirrored - eye).normalized().cross(normal).length() < 0.001)
	_check("a câmera do espelho fica no reflexo do olho", mirror_camera.global_position.distance_to(mirrored) < 0.01)
	_check("ela olha para dentro da sala", (-mirror_camera.global_basis.z).dot(normal) > 0.999)
	_check("projeção recortada na moldura (FRUSTUM)", mirror_camera.projection == Camera3D.PROJECTION_FRUSTUM
			and is_equal_approx(mirror_camera.size, mirror.GLASS_SIZE.y))
	var distance: float = (eye - mirror.get_glass_center()).dot(normal)
	_check("o corte fica no vidro (perto = %.2f m)" % mirror_camera.near, absf(mirror_camera.near - distance) < 0.01)
	var corner: Vector3 = mirror.to_global(Vector3(mirror.GLASS_SIZE.x / 2.0, mirror.GLASS_CENTER_Y + mirror.GLASS_SIZE.y / 2.0, mirror.FRAME_DEPTH + 0.004))
	var on_screen: Vector2 = mirror_camera.unproject_position(corner) / Vector2(viewport.size)
	_check("o canto do vidro cai no canto da imagem (%.2f, %.2f)" % [on_screen.x, on_screen.y],
			on_screen.distance_to(Vector2(0.0, 0.0)) < 0.03 or on_screen.distance_to(Vector2(1.0, 0.0)) < 0.03)

	print("== qualidade ==")
	var quality_before: String = app.get_quality()
	app.set_quality("alta")
	await _frames(2)
	_check("Alta: 960 × 1800, bordas lisas e sombra", viewport.size == Vector2i(960, 1800)
			and viewport.msaa_3d == Viewport.MSAA_4X and viewport.positional_shadow_atlas_size > 0)
	var modes_high := await _modes(6)
	_check("Alta: desenha todo quadro", not modes_high.has(SubViewport.UPDATE_DISABLED))
	app.set_quality("leve")
	await _frames(2)
	_check("Leve: 240 × 450, sem alisar nem sombra", viewport.size == Vector2i(240, 450)
			and viewport.msaa_3d == Viewport.MSAA_DISABLED and viewport.positional_shadow_atlas_size == 0)
	_check("Leve: das luzes, só a do rosto", _seen_lights(home, mirror) == [mirror.get_node("FaceLight")])
	var modes_low := await _modes(6)
	_check("Leve: um quadro sim, um não %s" % str(modes_low), modes_low.count(SubViewport.UPDATE_DISABLED) == 3
			and modes_low.count(SubViewport.UPDATE_ONCE) == 3)
	app.set_quality(quality_before)

	print("== cores do avatar ==")
	var avatar_before: Dictionary = app.get_avatar()
	var data: Dictionary = avatar_before.duplicate(true)
	data["colors"] = (data.get("colors", {}) as Dictionary).duplicate()
	data["colors"]["shirt"] = "#2fbf4a"
	app.set_avatar(data)
	await _frames(2)
	var shirt: Color = mirror.get_body().get_palette().get_shader_parameter("shirt_color")
	_check("a camiseta do reflexo ficou verde", shirt.to_html(false) == "2fbf4a")
	app.set_avatar(avatar_before)

	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


## A barra e as luzes do espelho, de dia e à noite, com o tema de agora.
func _check_lights(home: Node3D, mirror: Node3D, camera: Camera3D, theme: String) -> void:
	var mask: int = mirror.get_mirror_camera().cull_mask
	var sconce: OmniLight3D = mirror.get_node("MirrorLight")
	var face: OmniLight3D = mirror.get_node("FaceLight")
	_check("%s: a luz da arandela continua na sala" % theme, sconce.layers & camera.cull_mask != 0)
	# Uma câmera só vê as luzes das camadas do cull_mask dela, e a do espelho não vê a camada 1.
	var room := home.find_children("*", "Light3D", true, false)
	var seen := _seen_lights(home, mirror)
	_check("%s: o espelho vê as luzes da sala (%d de %d)" % [theme, seen.size(), room.size()], room.size() > 5 and seen.size() == room.size())
	_check("%s: a luz do rosto é só do espelho" % theme, face.layers & mask != 0 and face.layers & camera.cull_mask == 0)
	_check("%s: a luz do provador não existe fora dele (25.4)" % theme, not mirror.has_node("FittingLight"))
	_check("%s: ela acende o corpo do reflexo, sem máscara restrita (24.1)" % theme, face.light_cull_mask == ALL_LAYERS)
	var bar: StandardMaterial3D = (mirror.get_node("MirrorSconce") as MeshInstance3D).material_override
	_check("%s: a base da barra é preta (acesa pela luz ao lado, ela viraria véu)" % theme, bar.albedo_color == Color.BLACK)
	var night_before: float = home.get_night()
	home.set_night(0.0)
	var day_glow: float = bar.emission_energy_multiplier
	home.set_night(1.0)
	var night_glow: float = bar.emission_energy_multiplier
	var night_light: float = face.light_energy
	home.set_night(night_before)
	_check("%s: a barra acesa, abaixo do glow (dia %.2f, noite %.2f)" % [theme, day_glow, night_glow],
			day_glow > 0.0 and day_glow <= BAR_DAY_MAX and night_glow > 0.0 and night_glow <= BAR_NIGHT_MAX)
	_check("%s: à noite a luz do rosto fica acesa (%.2f)" % [theme, night_light], face.visible and night_light > 0.0)


## As luzes da casa que chegam ao reflexo.
func _seen_lights(home: Node3D, mirror: Node3D) -> Array[Node]:
	var mask: int = mirror.get_mirror_camera().cull_mask
	return home.find_children("*", "Light3D", true, false).filter(func(light: Light3D) -> bool: return light.layers & mask != 0)


## O jogador a "meters" do vidro, olhando para ele (ou de costas).
func _stand_in_front(player: Node3D, home: Node3D, mirror: Node3D, meters: float, backwards: bool) -> void:
	var normal: Vector3 = mirror.get_normal()
	var feet: Vector3 = mirror.global_position + normal * meters
	feet.y = home.global_position.y + 0.1
	var look := normal if backwards else -normal
	player.teleport_to(Transform3D(Basis.looking_at(look), feet))
	player.get_node("Head").rotation.x = 0.0


## O modo de desenho do reflexo, quadro a quadro.
func _modes(count: int) -> Array:
	var modes := []
	var viewport: SubViewport = null
	for node in root.find_children("Reflection", "SubViewport", true, false):
		viewport = node
	for i in count:
		await process_frame
		modes.append(viewport.render_target_update_mode)
	return modes


func _body_layers(mirror: Node) -> int:
	var layers := -1
	for mesh in mirror.get_body().get_meshes():
		layers = (mesh as MeshInstance3D).layers if layers == -1 or layers == (mesh as MeshInstance3D).layers else -2
	return layers


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
