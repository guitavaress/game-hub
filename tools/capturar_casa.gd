extends SceneTree
## Tira as CAPTURAS da casa por pontos (Fase 17.1b). Rode COM JANELA:
##
##   godot --path . -s tools/capturar_casa.gd -- <pasta> [jogos] [horas] [qualidade] [tema] [vista] [céu] [tempo]
##
##   pasta      onde salvar os PNG. SEMPRE fora do repositório (as capturas
##              mostram capas de jogos, e o repositório é público)
##   jogos      0 = biblioteca de verdade; N = N jogos falsos (padrão: 200)
##   horas      lista separada por vírgula, de 0 a 24 (padrão: 13,22); hora
##              quebrada vira minutos no nome (6.5 dá loft_janela_06h30.png)
##   qualidade  leve | media | alta (padrão: alta). A do usuário volta no fim.
##   tema       loft | cabana (padrão: loft). O do usuário volta no fim.
##   vista      tema | retrato (padrão: tema, a vista do perfil). Fase 17.9.1:
##              troca só nesta captura a vista da janela (retrato = o mundo de
##              verdade pelo WindowView). Nada é gravado no perfil. Com outra
##              vista que não a do tema, os arquivos levam o nome dela
##              (cabana-retrato_...). A vista "floresta" (o desenho da cabana)
##              saiu na 19.3: a cabana usa o retrato desde a 17.9.2.
##   céu        fotos | sky3d (padrão: o do usuário, que volta no fim; Fase 19.4)
##   tempo      limpo | nublado | chuva_fraca | chuva_forte (padrão: limpo;
##              Fase 19.6.1): o tempo lá fora, forçado pelo WeatherDirector.
##              Fora do limpo, o nome leva o tempo (loft-chuva_forte_janela_13h)
##
## Pontos (um PNG por ponto e hora, ex.: loft_nascer_22h.png):
##   nascer   posição e giro de nascer da disposição atual
##   janela   de frente, a cerca de 3 m, com o janelão inteiro
##   sofa     do meio da sala para o canto de estar do tema
##   estante  de frente para as capas, na âncora da disposição atual
##   perto    a 1,2 m do meio da janela (Fase 19.6.1: a vista de perto)
##   oeste    encostado na parede oeste, a 2,7 m da janela, olhando para ela
##   leste    o mesmo na parede leste (os dois cantos: a vista de lado)
##
## Para montar uma amostra sem mexer no jogo, estenda este script
## (extends "res://tools/capturar_casa.gd"), monte-a em _prepare(city, home)
## e sobrescreva _points(home) se quiser mais pontos.

const SIZE: Vector2i = Vector2i(1600, 900)
const EYE_HEIGHT: float = 1.7
## Capas e sombras assentam depois de cada troca de hora ou lugar; depois, o
## olho (a exposição automática) se acerta pelo passo rápido do jogo (veja
## _settle_eye).
const SETTLE_FRAMES: int = 90
const WINDOW_WAIT_SECONDS: float = 8.0
## As vistas da janela que dá para escolher na captura (Fase 17.9.1).
const VIEWS: Dictionary[String, String] = {
	"retrato": "res://worlds/home/home_window.gdshader",
}

var _original_settings: Dictionary = {}
## A vista do perfil antes da troca (vazio = nada trocado) e de qual tema.
var _original_view: String = ""
var _view_theme: String = ""
## Um rótulo a mais no nome dos arquivos, que uma amostra pode pôr no _prepare
## (Fase 19.2: "novo" dá cabana-novo_janela_13h.png). Vazio = nada.
var _mode_label: String = ""


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Uso: -s tools/capturar_casa.gd -- <pasta> [jogos] [horas] [qualidade] [tema] [vista] [céu] [tempo]")
		quit(1)
		return
	var folder: String = _absolute_folder(String(args[0]))
	var count: int = int(args[1]) if args.size() > 1 else 200
	var hours: Array[float] = []
	for value: String in (String(args[2]) if args.size() > 2 else "13,22").split(","):
		if not value.is_valid_float() or float(value) < 0.0 or float(value) > 24.0:
			push_error("As horas devem ficar entre 0 e 24.")
			quit(1)
			return
		hours.append(float(value))
	var quality: String = String(args[3]) if args.size() > 3 else "alta"
	var theme: String = String(args[4]) if args.size() > 4 else "loft"
	var view: String = String(args[5]) if args.size() > 5 else "tema"
	var sky: String = String(args[6]) if args.size() > 6 else ""
	var weather: String = String(args[7]) if args.size() > 7 else "limpo"
	if not _folder_allowed(folder):
		push_error("A pasta das capturas não pode ficar dentro do repositório.")
		quit(1)
		return
	if count < 0 or quality not in ["leve", "media", "alta"] or theme not in ["loft", "cabana"] 			or (view != "tema" and not VIEWS.has(view)) or sky not in ["", "fotos", "sky3d"] 			or weather not in ["limpo", "nublado", "chuva_fraca", "chuva_forte"]:
		push_error("Use jogos >= 0, qualidade leve|media|alta, tema loft|cabana, vista tema|retrato, céu fotos|sky3d e tempo limpo|nublado|chuva_fraca|chuva_forte.")
		quit(1)
		return
	if DisplayServer.get_name() == "headless":
		push_error("As capturas precisam de janela (sem --headless).")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("Não consegui criar a pasta das capturas.")
		quit(1)
		return

	_choose_settings(quality, theme, sky)
	var prefix: String = theme if view == "tema" else "%s-%s" % [theme, view]
	if weather != "limpo":
		prefix += "-" + weather
	if view != "tema":
		_choose_view(theme, VIEWS[view])
	if count > 0:
		var library_script: GDScript = load("res://tests/fake_library.gd")
		library_script.install(root, count)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.set("play_intro", false)
	root.add_child(city)
	print("montando a cidade e a casa...")
	while not city.call("is_city_ready"):
		await process_frame
	var home: Node3D = city.call("get_home")
	var player: Node3D = city.get_node("Player")
	var player_camera: Camera3D = player.get_node("Head/Camera3D")
	# O corpo do jogador (Fase 20.3) fica fora: estas fotos são do cenário, de
	# uma câmera que não é a do jogador.
	if player.has_method("get_avatar"):
		(player.call("get_avatar") as Node3D).visible = false
	DisplayServer.window_set_size(SIZE)
	# Quadro próprio: mantém 1600x900 mesmo se o SO limitar a janela; sem HUD.
	var frame: SubViewport = SubViewport.new()
	frame.size = SIZE
	frame.world_3d = root.world_3d
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	load("res://autoload/graphics_quality.gd").apply_to_viewport(frame, quality)
	root.add_child(frame)
	var camera: Camera3D = Camera3D.new()
	camera.fov = player_camera.fov
	camera.far = player_camera.far
	# Como a do jogador: sem o corpo que só o espelho enxerga (17.4b; perto do
	# espelho, a captura saía de dentro da cabeça dele).
	# Fase 23.5: e sem as camadas que o mundo esconde de quem está em casa (as
	# placas dos bairros). O ambiente e a exposição são os do mundo (a câmera
	# fica sem os dela, como a do jogador em casa).
	camera.cull_mask = player_camera.cull_mask & ~int(home.get("outside_hidden_layers"))
	frame.add_child(camera)
	camera.make_current()
	# A gêmea na janela (a câmera "do jogador" para o espelho e o vidro).
	var twin: Camera3D = Camera3D.new()
	twin.fov = camera.fov
	twin.far = camera.far
	twin.cull_mask = camera.cull_mask
	city.add_child(twin)
	twin.make_current()
	var director: Node = city.get_node_or_null("WeatherDirector")
	if director != null:
		director.call("force", weather)
	_prepare(city, home)
	var day_night: Node = city.get("_day_night")
	var points: Array[Dictionary] = _points(home)
	var failed: bool = false
	for hour: float in hours:
		_set_hour(day_night, hour)
		await _wait_window_view(home)
		for point: Dictionary in points:
			var eye: Vector3 = point["eye"]
			var target: Vector3 = point["target"]
			var spawn: Transform3D = home.call("get_spawn_transform")
			var feet: Vector3 = eye - home.global_basis.y * (EYE_HEIGHT - home.to_local(spawn.origin).y)
			player.call("teleport_to", Transform3D(spawn.basis, feet))
			player.call("set_indoors", true, int(home.get("outside_hidden_layers")))
			camera.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(target, home.global_basis.y)
			twin.global_transform = camera.global_transform
			for i: int in SETTLE_FRAMES:
				await process_frame
			await _settle_eye(day_night)
			await RenderingServer.frame_post_draw
			var label: String = prefix if _mode_label.is_empty() else "%s-%s" % [prefix, _mode_label]
			var file: String = "%s/%s_%s_%s.png" % [folder, label, point["name"], _hour_label(hour)]
			if frame.get_texture().get_image().save_png(file) != OK:
				push_error("Não consegui salvar: " + file)
				failed = true
			else:
				print("Captura: ", file)
	# Desmonta antes de sair: fechar com a cidade montada derrubava a Godot
	# (código 139, depois de salvar as fotos), como no medir_sonda. As escolhas
	# voltam só depois: devolver o tema (a casa se refaz) com a cidade saindo de
	# cena também a derrubava (23.10).
	frame.queue_free()
	city.queue_free()
	for i: int in 3:
		await process_frame
	_restore_settings()
	quit(1 if failed else 0)


## Guarda as escolhas antes da amostra; a restauração serve também aos testes.
## Céu vazio = o do usuário (nada muda).
func _choose_settings(quality: String, theme: String, sky: String = "") -> void:
	var config: Node = root.get_node("AppConfig")
	_original_settings = {"quality": config.call("get_quality"), "theme": config.call("get_home_theme"),
		"sky": config.call("get_sky")}
	config.call("set_quality", quality)
	config.call("set_home_theme", theme)
	if not sky.is_empty():
		config.call("set_sky", sky)


## Troca a vista da janela do tema só nesta captura: o perfil carregado muda na
## memória (a casa lê dele ao montar), e o arquivo .tres fica como está.
func _choose_view(theme: String, shader_path: String) -> void:
	var profile: Resource = Profiles.home(theme)
	_view_theme = theme
	_original_view = String(profile.get("window_shader"))
	profile.set("window_shader", shader_path)


func _restore_settings() -> void:
	if not _original_view.is_empty():
		Profiles.home(_view_theme).set("window_shader", _original_view)
		_original_view = ""
	if _original_settings.is_empty():
		return
	var config: Node = root.get_node("AppConfig")
	config.call("set_quality", _original_settings["quality"])
	config.call("set_home_theme", _original_settings["theme"])
	config.call("set_sky", _original_settings["sky"])
	_original_settings.clear()


## Compara caminhos absolutos normalizados, incluindo a própria raiz e ../.
func _folder_allowed(folder: String) -> bool:
	var path: String = _absolute_folder(folder).trim_suffix("/")
	var repo: String = ProjectSettings.globalize_path("res://").replace("\\", "/").simplify_path().trim_suffix("/")
	if OS.get_name() == "Windows":
		path = path.to_lower()
		repo = repo.to_lower()
	return path != repo and not path.begins_with(repo + "/")


func _absolute_folder(folder: String) -> String:
	var path: String = ProjectSettings.globalize_path(folder).replace("\\", "/")
	if not path.is_absolute_path():
		path = ProjectSettings.globalize_path("res://").path_join(path)
	return path.simplify_path()


## Ponto de extensão para montar uma amostra antes das fotos.
func _prepare(_city: Node, _home: Node3D) -> void:
	pass


## Coordenadas no mundo, calculadas da casa e dos móveis já posicionados.
func _points(home: Node3D) -> Array[Dictionary]:
	var room: Vector3 = home.get("ROOM_SIZE")
	var spawn: Transform3D = home.call("get_spawn_transform")
	var eye: Vector3 = spawn.origin + home.global_basis.y * (EYE_HEIGHT - home.to_local(spawn.origin).y)
	var points: Array[Dictionary] = [{"name": "nascer", "eye": eye, "target": eye - spawn.basis.z}]
	var window: Vector3 = Vector3(float(home.get("WINDOW_CENTER_X")), float(home.get("WINDOW_CENTER_Y")), -room.z / 2.0)
	# Um terço da profundidade atual dá 3 m e enquadra toda a janela.
	points.append({"name": "janela", "eye": home.to_global(window + Vector3.BACK * (room.z / 3.0)),
		"target": home.to_global(window + Vector3.BACK * float(home.get("WALL_THICKNESS")))})
	# A geometria do tema fornece o destino: sofá no loft; poltronas na cabana.
	var seating: Vector3 = Vector3.ZERO
	for child: Node in home.get_children():
		if child is Node3D and (child.name == &"SofaSeat" or child.get_meta("cabin_piece", "") == "poltrona"):
			seating = (child as Node3D).position
			break
	points.append({"name": "sofa", "eye": home.to_global(Vector3(room.x / 6.0, EYE_HEIGHT, 0.0)),
		"target": home.to_global(seating)})
	var shelf: Node3D = home.call("get_furniture", "estante")
	# +Z é a frente da estante; a âncora já inclui o giro da disposição.
	var shelf_eye: Vector3 = shelf.to_global(Vector3(0.0, EYE_HEIGHT, room.z / 3.0))
	# Nas âncoras de canto, limita o olho ao interior sem mudar a frente.
	var local_eye: Vector3 = home.to_local(shelf_eye)
	local_eye.x = clampf(local_eye.x, -room.x / 2.0 + float(home.get("WALL_THICKNESS")), room.x / 2.0 - float(home.get("WALL_THICKNESS")))
	points.append({"name": "estante", "eye": home.to_global(local_eye),
		"target": shelf.to_global(Vector3(0.0, EYE_HEIGHT, float(home.get("WALL_THICKNESS"))))})
	# Fase 19.6.1: a vista de perto e de lado (onde a lente do retrato aperta).
	var glass: Vector3 = window + Vector3.BACK * 0.01
	points.append({"name": "perto", "eye": home.to_global(Vector3(window.x, EYE_HEIGHT, window.z + 1.2)),
		"target": home.to_global(glass)})
	for side: Array in [["oeste", -1.0], ["leste", 1.0]]:
		var corner := Vector3(float(side[1]) * (room.x / 2.0 - 0.9), EYE_HEIGHT, window.z + 2.7)
		points.append({"name": side[0], "eye": home.to_global(corner), "target": home.to_global(glass)})
	return points


## O OLHO ASSENTADO (Fase 23.5.2): o mesmo critério do jogo debaixo de uma
## cortina (DayNight.settle_exposure: SETTLE_SECONDS na velocidade SETTLE_SPEED,
## e então o passo normal de novo). Sem isso, com a velocidade 0,7, os
## SETTLE_FRAMES deixavam o olho a meio caminho, e as folhas comparavam olhos
## ainda se ajustando. Na Leve (sem o olho automático), não muda nada.
func _settle_eye(day_night: Node) -> void:
	day_night.call("settle_exposure")
	await create_timer(float((day_night.get_script() as GDScript).SETTLE_SECONDS)).timeout
	await process_frame


## Mesmo caminho do capturar_pontos: o relógio avisa a casa via city_night.
## A vista da janela (Fase 17.3) tira o retrato quando a cidade fica pronta e
## na troca de fase do dia, e o retrato entra com fade: espera ele assentar
## (no máximo WINDOW_WAIT_SECONDS), para a captura não sair no meio do fade.
func _wait_window_view(home: Node) -> void:
	var view: Node = home.call("get_window_view") if home.has_method("get_window_view") else null
	if view == null:
		return
	var started: int = Time.get_ticks_msec()
	await process_frame
	while not bool(view.call("is_settled")) and Time.get_ticks_msec() - started < WINDOW_WAIT_SECONDS * 1000.0:
		await process_frame


## A hora no nome do arquivo: "13h" (hora cheia) ou "06h30" (Fase 19.4).
static func _hour_label(hour: float) -> String:
	var minutes: int = roundi(hour * 60.0)
	if minutes % 60 == 0:
		return "%02dh" % floori(minutes / 60.0)
	return "%02dh%02d" % [floori(minutes / 60.0), minutes % 60]


func _set_hour(day_night: Node, hour: float) -> void:
	day_night.set("hour_offset", 0.0)
	day_night.set("hour_offset", hour - float(day_night.call("current_hour")))
	day_night.call("update_now")
