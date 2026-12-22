extends "res://tools/capturar_casa.gd"
## MEDE quanto a luz ambiente da sonda da sala muda a imagem (Fase 23.5.2), para
## achar a causa de uma sala que não responde e para recalibrar o perfil.
## Rode COM JANELA e no ambiente da bateria (a Steam de teste):
##
##   bash tools/godot_da_bateria.sh --path . -s tools/medir_sonda.gd -- [tema] [horas] [forças] [bordas] [olho] [pasta]
##
##   tema     loft | cabana (padrão: loft)
##   horas    lista separada por vírgula (padrão: 13,22)
##   forças   lista de forças da luz ambiente (padrão: 0,5)
##   bordas   lista de blend_distance da sonda, em metros (padrão: 1,0). 0 é o da
##            casa; 1 é o padrão da Godot, que deixava a luz do céu na sala
##   olho     nao | sim (padrão: nao): a exposição automática. Sem ela, vê-se só
##            a luz da sala; com ela, o que o jogador vê (para recalibrar)
##   pasta    opcional, fora do repositório: salva um PNG por medida
##
## Sempre na Alta, numa montagem só da cidade. Imprime o brilho médio da imagem, o do meio dela (de 0 a 255)
## e quanto da tela está estourado (acima de BURNT). Nada é gravado.

const BURNT: float = 0.9
const MEASURED_POINTS: Array[String] = ["janela", "sofa", "estante"]


func _run() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var theme: String = String(args[0]) if args.size() > 0 else "loft"
	var hours: PackedFloat64Array = (String(args[1]) if args.size() > 1 else "13,22").split_floats(",")
	var energies: PackedFloat64Array = (String(args[2]) if args.size() > 2 else "0,5").split_floats(",")
	var borders: PackedFloat64Array = (String(args[3]) if args.size() > 3 else "1,0").split_floats(",")
	var auto: bool = args.size() > 4 and String(args[4]) == "sim"
	var folder: String = _absolute_folder(String(args[5])) if args.size() > 5 else ""
	if DisplayServer.get_name() == "headless" or (not folder.is_empty() and not _folder_allowed(folder)):
		push_error("A medida precisa de janela, e a pasta fica fora do repositório.")
		quit(1)
		return
	if not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)
	_choose_settings("alta", theme)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	load("res://tests/fake_library.gd").install(root, 200)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.set("play_intro", false)
	root.add_child(city)
	while not city.call("is_city_ready"):
		await process_frame
	var home: Node3D = city.call("get_home")
	var player: Node3D = city.get_node("Player")
	(player.call("get_avatar") as Node3D).visible = false
	player.call("teleport_to", home.call("get_spawn_transform"))
	player.call("set_indoors", true, int(home.get("outside_hidden_layers")))
	city.get_node("WeatherDirector").call("force", "limpo")
	var frame := SubViewport.new()
	frame.size = SIZE
	frame.world_3d = root.world_3d
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	load("res://autoload/graphics_quality.gd").apply_to_viewport(frame, "alta")
	root.add_child(frame)
	var player_camera: Camera3D = player.get_node("Head/Camera3D")
	var camera := Camera3D.new()
	camera.fov = player_camera.fov
	camera.far = player_camera.far
	camera.cull_mask = player_camera.cull_mask & ~int(home.get("outside_hidden_layers"))
	frame.add_child(camera)
	camera.make_current()
	var day_night: Node = city.get("_day_night")
	# O relógio para: senão o set_night do próximo passo repõe a força do perfil.
	for timer: Node in day_night.find_children("*", "Timer", true, false):
		(timer as Timer).stop()
	var eye_attributes: CameraAttributesPractical = day_night.get("camera_attributes")
	var probe: ReflectionProbe = home.call("get_probe")
	var points: Array[Dictionary] = _points(home).filter(
			func(point: Dictionary) -> bool: return point["name"] in MEASURED_POINTS)
	# A espera é em segundos, não em quadros: o olho anda pelo tempo.
	var settle: float = float((day_night.get_script() as GDScript).SETTLE_SECONDS)
	print("olho automático: %s\nhora  ponto    borda força | brilho  meio  estourado" % ("sim" if auto else "não"))
	for hour: float in hours:
		_set_hour(day_night, hour)
		eye_attributes.auto_exposure_enabled = auto  # o relógio religa na Alta
		eye_attributes.auto_exposure_speed = float((day_night.get_script() as GDScript).SETTLE_SPEED)
		await _wait_window_view(home)
		await create_timer(settle * 2.0).timeout
		print("perfil às %s: força %.2f" % [_hour_label(hour), probe.ambient_color_energy])
		for point: Dictionary in points:
			camera.global_position = point["eye"]
			camera.look_at(point["target"], home.global_basis.y)
			for border: float in borders:
				probe.blend_distance = border
				for energy: float in energies:
					probe.ambient_color_energy = energy
					await create_timer(settle).timeout
					await RenderingServer.frame_post_draw
					var image: Image = frame.get_texture().get_image()
					if not folder.is_empty():
						image.save_png("%s/%s_%s_%s_b%.0f_e%.2f.png" % [folder, theme, point["name"],
								_hour_label(hour), border, energy])
					image.resize(320, 180, Image.INTERPOLATE_TRILINEAR)
					print("%-5s %-8s %.1f   %.2f  | %6.1f %6.1f %6.2f%%" % [_hour_label(hour), point["name"],
							border, energy, _mean(image, Rect2i(0, 0, 320, 180)),
							_mean(image, Rect2i(128, 72, 64, 36)), _burnt(image)])
	_restore_settings()
	# Desmonta antes de sair: fechar com a cidade montada derrubava a Godot.
	frame.queue_free()
	city.queue_free()
	for i: int in 3:
		await process_frame
	quit(0)


## O brilho médio (0 a 255) de um retângulo da imagem.
static func _mean(image: Image, rect: Rect2i) -> float:
	var total: float = 0.0
	var count: int = 0
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			total += image.get_pixel(x, y).get_luminance()
			count += 1
	return total / maxf(count, 1.0) * 255.0


## Quanto da imagem (%) passa de BURNT: o que está estourado ou em halo.
static func _burnt(image: Image) -> float:
	var over: int = 0
	var count: int = 0
	for y: int in range(0, image.get_height()):
		for x: int in range(0, image.get_width()):
			over += int(image.get_pixel(x, y).get_luminance() > BURNT)
			count += 1
	return over * 100.0 / count
