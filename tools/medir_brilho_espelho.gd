extends "res://tools/capturar_casa.gd"
## MEDE O BRILHO DO ESPELHO da casa (Fase 25.2): quanto do corpo estoura em branco no
## reflexo, quanto véu a barra de luz põe no vidro, se o rosto se enxerga e quanto o espelho
## custa. As fases dos personagens medem de novo com ela.
## Rode COM JANELA e no ambiente da bateria (a Steam de teste):
##
##   bash tools/godot_da_bateria.sh --path . -s tools/medir_brilho_espelho.gd -- <pasta> [rótulo] [temas] [horas] [qualidades] [corpos] [vistas]
##
##   pasta       onde salvar os PNG, sempre fora do repositório
##   rótulo      o começo do nome dos arquivos (padrão: agora)
##   temas       loft,cabana (padrão: loft)
##   horas       padrão: 16,22
##   qualidades  alta,media,leve (padrão: alta)
##   corpos      classico, branco (reflete 55% da luz, o teto da pintura da 25.3), medio
##               (reflete 20%), claro (reflete 90%, a pintura sem teto), ou o caminho res:// de um modelo com o esqueleto do hub
##               (padrão: classico,branco,medio)
##   vistas      frente (a 1,9 m do vidro), provador (o foco no espelho) e direto (o corpo
##               visto do lugar do vidro, sem o espelho) (padrão: frente)
##   Com a vista "custo" sozinha, mede só o tempo da placa de vídeo, sem fotos.
##
## Cada linha MEDIDA_BRILHO traz (de 0 a 255):
##   (Desde a 25.22 a tela escondida guarda a luz sem filme: compare só rodadas dali em diante.)
##   branco    % dos pontos do corpo em branco puro (as três cores) na tela escondida do espelho
##   cortado   % com pelo menos uma cor no máximo: ali o tom já mudou
##   reflexo   o brilho médio do corpo na tela escondida
##   corpo     o brilho médio do corpo na tela do jogo
##   rosto     a cor média do alto do corpo na tela do jogo
##   faixa     o brilho médio do alto do vidro (o teto escuro da sala, no reflexo)
##   sem_glow  a mesma faixa com o glow desligado: a diferença é o véu

const PHOTO_SIZE: Vector2i = Vector2i(1280, 720)
const STAND: float = 1.9
const PITCH_DEGREES: float = -5.0
## A partir de quanto uma cor conta como branco puro (de 0 a 1).
const WHITE: float = 250.0 / 255.0
## Quanto refletem os corpos de teste (linear).
const BODY_REFLECTS: Dictionary[String, float] = {"branco": 0.55, "medio": 0.2, "claro": 0.9}
## O pedaço do vidro que é a faixa escura (u e v de 0 a 1; v = 0 é o alto), e a parte do
## corpo, de cima para baixo, que conta como rosto.
const BAND: Rect2 = Rect2(0.2, 0.01, 0.6, 0.06)
const FACE_PART: float = 0.14
const JUMP_SECONDS: float = 1.0
const COST_SECONDS: float = 12.0

var _city: Node
var _home: Node3D
var _player: Node3D
var _mirror: Node3D
var _day: Node
## O olho automático parado (a vista "direto").
var _eye_frozen: bool = false


func _run() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var folder: String = _absolute_folder(args[0]) if args.size() > 0 else ""
	if folder.is_empty() or not _folder_allowed(folder) or DisplayServer.get_name() == "headless":
		push_error("Uso, com janela: -s tools/medir_brilho_espelho.gd -- <pasta fora do repositório> [rótulo] [temas] [horas] [qualidades] [corpos] [vistas]")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	var label: String = args[1] if args.size() > 1 else "agora"
	var themes: PackedStringArray = _list(args, 2, "loft")
	var hours: PackedStringArray = _list(args, 3, "16,22")
	var levels: PackedStringArray = _list(args, 4, "alta")
	var bodies: PackedStringArray = _list(args, 5, "classico,branco,medio")
	var views: PackedStringArray = _list(args, 6, "frente")

	_choose_settings(levels[0], themes[0])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	load("res://tests/quiet_friends.gd").install(root)
	load("res://tests/fake_library.gd").install(root, 120)
	_city = load("res://worlds/city/city.tscn").instantiate()
	_city.set("play_intro", false)
	root.add_child(_city)
	while not _city.call("is_city_ready"):
		await process_frame
	DisplayServer.window_set_size(PHOTO_SIZE)
	_city.get_node("WeatherDirector").call("force", "limpo")
	_home = _city.call("get_home")
	_player = _city.get_node("Player")
	_day = _city.get("_day_night")
	_player.call("teleport_to", _home.call("get_spawn_transform"))
	_player.call("set_indoors", true, int(_home.get("outside_hidden_layers")))
	# Um toque no mouse durante a medida não vira o jogador (o foco não passa por aqui).
	_player.set_process_input(false)
	_player.set_process_unhandled_input(false)

	var config: Node = root.get_node("AppConfig")
	for theme: String in themes:
		config.call("set_home_theme", theme)
		_mirror = _home.call("get_furniture", "espelho")
		for level: String in levels:
			config.call("set_quality", level)
			for hour: String in hours:
				_set_hour(_day, float(hour))
				# A casa muda de endereço com o tema, e o salto de hora assenta em uns quadros. Só
				# então o retrato da janela, que o espelho vê, é tirado de novo: o do salto sai
				# com a luz da hora de antes.
				await create_timer(JUMP_SECONDS).timeout
				_stand()
				await _wait_window_view(_home)
				_home.call("get_window_view").call("on_world_changed")
				await _wait_window_view(_home)
				for view: String in views:
					var tag: String = "%s_%s_%s_%s_%s" % [label, theme, level, _hour_label(float(hour)), view]
					if view == "custo":
						await _measure_cost(tag)
						continue
					await _enter(view)
					for body: String in bodies:
						await _measure(folder, tag, body, view)
					await _leave(view)
	# Desmonta antes de sair, como no capturar_casa.
	_city.queue_free()
	for i: int in 3:
		await process_frame
	_restore_settings()
	quit()


func _list(args: PackedStringArray, index: int, default: String) -> PackedStringArray:
	return (args[index] if args.size() > index else default).split(",")


## O jogador em frente ao vidro, olhando para ele.
func _stand() -> void:
	var normal: Vector3 = _mirror.call("get_normal")
	var feet: Vector3 = _mirror.global_position + normal * STAND
	feet.y = (_home.call("get_spawn_transform") as Transform3D).origin.y
	_player.call("teleport_to", Transform3D(Basis.looking_at(-normal), feet))
	_player.get_node("Head").rotation.x = deg_to_rad(PITCH_DEGREES)


func _settle_eye(day_night: Node) -> void:
	if not _eye_frozen:
		await super(day_night)


func _enter(view: String) -> void:
	if view == "provador":
		_player.call("focus_on", _mirror)
		await create_timer(1.2).timeout
	elif view == "direto":
		# O olho se acerta de frente para o espelho e para ali: assim o "corpo" daqui e o da
		# vista "frente" se comparam.
		await _settle_eye(_day)
		_eye_frozen = true
		(_day.get("camera_attributes") as CameraAttributesPractical).auto_exposure_speed = 0.0
		# Uma câmera no vidro, virada para o corpo, que vê o que o espelho vê do jogador.
		var own: Camera3D = _player.get_node("Head/Camera3D")
		var camera := Camera3D.new()
		camera.name = "Direto"
		camera.fov = own.fov
		camera.far = own.far
		camera.cull_mask = own.cull_mask & ~AvatarBody.view_layers(true) | AvatarBody.reflection_layers()
		_city.add_child(camera)
		var normal: Vector3 = _mirror.call("get_normal")
		var eye: Vector3 = _mirror.call("get_glass_center") + normal * 0.05
		camera.look_at_from_position(eye, eye + normal)
		camera.make_current()


func _leave(view: String) -> void:
	if view == "provador":
		_player.call("leave_focus", true)
		await create_timer(0.3).timeout
	elif view == "direto":
		_eye_frozen = false
		_city.get_node("Direto").free()
		(_player.get_node("Head/Camera3D") as Camera3D).make_current()


## Veste o corpo, fotografa, e acha onde ele está pintando-o de verde puro por um instante.
func _measure(folder: String, tag: String, body_id: String, view: String) -> void:
	var body: AvatarBody = _mirror.call("get_body")
	var guest: Node3D = _dress(body, body_id)
	var painted: Array[MeshInstance3D] = _meshes_of(body, guest)
	await _settle_eye(_day)
	var hidden: Image = await _shot(_mirror.call("get_viewport_node"))
	var screen: Image = root.get_texture().get_image()
	screen.save_png("%s/%s_%s.png" % [folder, tag, body_id.get_file().get_basename()])

	var environment: Environment = _day.get("environment")
	environment.glow_enabled = false
	var no_glow: float = await _band()
	environment.glow_enabled = true

	var green := StandardMaterial3D.new()
	green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	green.albedo_color = Color.GREEN
	var before: Array[Material] = []
	for mesh: MeshInstance3D in painted:
		before.append(mesh.material_override)
		mesh.material_override = green
	# Sem o filme de cinema, o verde chega puro também na tela do jogo (a vista "direto").
	var film: Environment.ToneMapper = environment.tonemap_mode
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.glow_enabled = false
	var mask: Image = await _shot(_mirror.call("get_viewport_node"))
	var screen_mask: Image = root.get_texture().get_image()
	environment.tonemap_mode = film
	environment.glow_enabled = true
	for i: int in painted.size():
		painted[i].material_override = before[i]
	if view == "direto":
		_report_direct(tag, body_id, screen, screen_mask)
	else:
		_report(tag, body_id, hidden, mask, screen, no_glow)
	if guest != null:
		guest.free()
		for mesh: MeshInstance3D in body.get_meshes():
			mesh.visible = true
	body.apply_spec(body.spec)
	for mesh: MeshInstance3D in body.get_meshes():
		mesh.material_override = body.get_palette()


## O corpo de teste. Um modelo de fora entra no lugar do Clássico, parado (só ele aparece).
func _dress(body: AvatarBody, body_id: String) -> Node3D:
	if BODY_REFLECTS.has(body_id):
		var reflects: float = BODY_REFLECTS[body_id]
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(reflects, reflects, reflects).linear_to_srgb()
		material.roughness = 0.8
		for mesh: MeshInstance3D in body.get_meshes():
			mesh.material_override = material
	elif body_id.begins_with("res://"):
		var guest: Node3D = (load(body_id) as PackedScene).instantiate()
		for node: Node in guest.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).layers = AvatarBody.reflection_layers()
		body.add_child(guest)
		for mesh: MeshInstance3D in body.get_meshes():
			mesh.visible = false
		return guest
	return null


func _meshes_of(body: AvatarBody, guest: Node3D) -> Array[MeshInstance3D]:
	if guest == null:
		return body.get_meshes()
	var meshes: Array[MeshInstance3D] = []
	for node: Node in guest.find_children("*", "MeshInstance3D", true, false):
		meshes.append(node as MeshInstance3D)
	return meshes


## Alguns quadros (na Leve, o espelho desenha um sim, um não) e a imagem da tela escondida.
func _shot(viewport: SubViewport) -> Image:
	for i: int in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()


## O brilho médio da faixa do alto do vidro na tela do jogo, agora.
func _band() -> float:
	for i: int in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	return _band_of(root.get_texture().get_image())


func _band_of(screen: Image) -> float:
	var sum: float = 0.0
	var count: int = 0
	for x: int in 40:
		for y: int in 8:
			var spot: Vector2 = BAND.position + BAND.size * Vector2(x / 39.0, y / 7.0)
			var pixel: Vector2i = _on_screen(spot)
			if Rect2i(Vector2i.ZERO, screen.get_size()).has_point(pixel):
				sum += _brightness(screen.get_pixelv(pixel))
				count += 1
	return sum / maxf(count, 1.0)


## Onde um ponto do vidro (0 a 1, o alto à esquerda de quem olha) cai na tela do jogo.
func _on_screen(spot: Vector2) -> Vector2i:
	var size: Vector2 = _mirror.get("GLASS_SIZE")
	var center: Vector3 = _mirror.call("get_glass_center")
	var point: Vector3 = center + _mirror.global_basis.x.normalized() * (spot.x - 0.5) * size.x \
			+ _mirror.global_basis.y.normalized() * (0.5 - spot.y) * size.y
	return Vector2i(root.get_camera_3d().unproject_position(point))


static func _brightness(color: Color) -> float:
	return (color.r + color.g + color.b) / 3.0 * 255.0


static func _is_green(color: Color) -> bool:
	return color.g > 0.35 and color.r < color.g * 0.6 and color.b < color.g * 0.6


func _report(tag: String, body_id: String, hidden: Image, mask: Image, screen: Image, no_glow: float) -> void:
	var size: Vector2i = mask.get_size()
	var spots: Array[Vector2i] = []
	for y: int in size.y:
		for x: int in size.x:
			if _is_green(mask.get_pixel(x, y)):
				spots.append(Vector2i(x, y))
	if spots.is_empty():
		print("MEDIDA_BRILHO %s %s | o corpo não apareceu no espelho" % [tag, body_id])
		return
	var white: int = 0
	var cut: int = 0
	var hidden_sum: float = 0.0
	var body_sum: float = 0.0
	var body_count: int = 0
	var face := Vector3.ZERO
	var face_count: int = 0
	var top: int = spots[0].y
	var face_end: float = top + (spots[-1].y - top) * FACE_PART
	for spot: Vector2i in spots:
		var color: Color = hidden.get_pixelv(spot)
		white += int(minf(color.r, minf(color.g, color.b)) >= WHITE)
		cut += int(maxf(color.r, maxf(color.g, color.b)) >= WHITE)
		hidden_sum += _brightness(color)
		# O vidro mostra a imagem espelhada: o x se inverte.
		var pixel: Vector2i = _on_screen(Vector2(1.0 - (spot.x + 0.5) / size.x, (spot.y + 0.5) / size.y))
		if not Rect2i(Vector2i.ZERO, screen.get_size()).has_point(pixel):
			continue
		var seen: Color = screen.get_pixelv(pixel)
		body_sum += _brightness(seen)
		body_count += 1
		if spot.y <= face_end:
			face += Vector3(seen.r, seen.g, seen.b) * 255.0
			face_count += 1
	face /= maxf(face_count, 1.0)
	print("MEDIDA_BRILHO %s %s | branco %.1f%% | cortado %.1f%% | reflexo %.0f | corpo %.0f | rosto %.0f,%.0f,%.0f | faixa %.0f | sem_glow %.0f" % [
			tag, body_id.get_file().get_basename(), 100.0 * white / spots.size(), 100.0 * cut / spots.size(), hidden_sum / spots.size(),
			body_sum / maxf(body_count, 1.0), face.x, face.y, face.z, _band_of(screen), no_glow])


## O corpo visto sem o espelho: o brilho dele inteiro na tela do jogo.
func _report_direct(tag: String, body_id: String, screen: Image, mask: Image) -> void:
	var sum: float = 0.0
	var count: int = 0
	for y: int in range(0, mask.get_height(), 2):
		for x: int in range(0, mask.get_width(), 2):
			if _is_green(mask.get_pixel(x, y)):
				sum += _brightness(screen.get_pixel(x, y))
				count += 1
	print("MEDIDA_BRILHO %s %s | corpo %.0f (%d pontos)" % [tag, body_id.get_file().get_basename(), sum / maxf(count, 1.0), count])


## O tempo da placa de vídeo (ms por quadro) de frente para o espelho: a tela do jogo e a
## tela escondida, cada uma com a sua média e a mediana da soma. Para comparar duas versões,
## rode-as alternadas (A, B, A, B...).
func _measure_cost(tag: String) -> void:
	var screen_id: RID = root.get_viewport_rid()
	var hidden_id: RID = (_mirror.call("get_viewport_node") as SubViewport).get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(screen_id, true)
	RenderingServer.viewport_set_measure_render_time(hidden_id, true)
	await create_timer(3.0).timeout
	var totals: Array[float] = []
	var hidden: Array[float] = []
	var started: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < COST_SECONDS * 1000.0:
		await process_frame
		var reflection: float = RenderingServer.viewport_get_measured_render_time_gpu(hidden_id)
		hidden.append(reflection)
		totals.append(reflection + RenderingServer.viewport_get_measured_render_time_gpu(screen_id))
	totals.sort()
	hidden.sort()
	print("MEDIDA_CUSTO %s | espelho %.3f ms | quadro inteiro %.3f ms | %.0f quadros por segundo" % [
			tag, hidden[hidden.size() / 2], totals[totals.size() / 2], totals.size() / COST_SECONDS])
	RenderingServer.viewport_set_measure_render_time(screen_id, false)
	RenderingServer.viewport_set_measure_render_time(hidden_id, false)
