extends SceneTree
## Fase 22.1: a luz de cinema, o glow que se alarga com a noite.
##
## A costura é "o que a câmera recebe": o teste mexe só na qualidade (pelo
## AppConfig) e na hora (DayNight.apply_hour), e confere o Environment que a
## câmera do jogador realmente usa, nos dois céus (fotos e Sky3D).
##   - na Leve, às 13h e às 22h, força, níveis e bloom do glow ficam nos
##     padrões da Godot (como antes da fase);
##   - na Alta e na Média, às 22h o glow é largo; às 13h, o de sempre; às
##     17h30, um meio-termo;
##   - na Alta, o nível 6 nunca chega a 0 exato e nenhuma chave liga-desliga
##     do Environment muda ao longo das 24 horas;
##   - Alta → Leve → Alta pelo AppConfig (o mesmo caminho do menu) volta aos
##     valores exatos, sem precisar de outra hora.
## Fase 22.2: a exposição automática. A mesma costura, olhando os atributos
## de câmera efetivos de cada câmera (os dela ou, se vazios, os do mundo):
##   - na Alta e na Média, o automático ligado na cidade, nos dois céus, com o
##     brilho do momento (muda com a hora); na Leve, desligado e neutro;
##   - Alta → Leve → Alta pelo AppConfig, e trocar o céu mantém os atributos
##     (o Sky3D não cria os dele);
##   - nenhuma chave dos atributos muda ao longo das 24 horas;
##   - dentro de casa (pela área da casa, como o jogador entra), a câmera usa
##     os atributos neutros da casa; fora, volta aos da cidade;
##   - o retrato da janela e o espelho com atributos neutros;
##   - na abertura e na volta de um jogo (HubWindow.sleep/wake), o olho se
##     acerta depressa e volta à velocidade normal.
## Guarda a qualidade e o céu de antes e devolve no fim.

## Os índices do set_glow_level que o glow largo mexe (níveis 4 e 6).
const LEVEL_4: int = 3
const LEVEL_6: int = 5
## O brilho que a exposição automática mira de dia (o do mock).
const DAY_SCALE: float = 0.25
## O script do DayNight, carregado (o nome da classe puxaria os autoloads
## antes da hora, ao compilar este teste).
var _clock: GDScript

var failures: int = 0
var _defaults: Environment = Environment.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_clock = load("res://worlds/city/day_night.gd")
	var app: Node = root.get_node("AppConfig")
	var original_quality: String = app.get_quality()
	var original_sky: String = app.get_sky()
	app.set_sky("fotos")
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	var day_night: Node = city._day_night
	var attributes: CameraAttributesPractical = day_night.camera_attributes

	print("== a abertura (22.2): o olho se acerta depressa e volta ao normal ==")
	_check("a cidade tem atributos de câmera", attributes != null)
	if attributes == null:
		_finish(city, app, original_quality, original_sky)
		return
	_check("a cidade pronta: velocidade alta (%.1f)" % attributes.auto_exposure_speed,
			is_equal_approx(attributes.auto_exposure_speed, _clock.SETTLE_SPEED))
	await create_timer(_clock.SETTLE_SECONDS + 0.2).timeout
	_check("depois do instante: velocidade normal (%.1f)" % attributes.auto_exposure_speed,
			is_equal_approx(attributes.auto_exposure_speed, _clock.AUTO_EXPOSURE_SPEED))
	_check("sensibilidade de %.0f a %.0f" % [attributes.auto_exposure_min_sensitivity, attributes.auto_exposure_max_sensitivity],
			is_equal_approx(attributes.auto_exposure_min_sensitivity, 50.0)
			and is_equal_approx(attributes.auto_exposure_max_sensitivity, 400.0))

	print("== a trava: GraphicsQuality.cinema_light ==")
	_check("ligada na Alta e na Média, desligada na Leve",
			GraphicsQuality.cinema_light("alta") and GraphicsQuality.cinema_light("media")
			and not GraphicsQuality.cinema_light("leve"))

	for sky: String in ["fotos", "sky3d"]:
		app.set_sky(sky)
		for i: int in 3:
			await process_frame
		var env: Environment = _camera_environment()
		print("\n== céu %s ==" % sky)
		_check("%s: a câmera recebe o Environment da cidade" % sky, env != null and env == day_night.environment)
		if env == null:
			continue
		_check("%s: a câmera recebe os atributos da cidade" % sky, _camera_attributes() == attributes)
		if sky == "sky3d":
			_check("sky3d: o Sky3D usa os atributos da cidade (não criou os dele)",
					city._sky3d != null and city._sky3d.camera_attributes == attributes)

		app.set_quality("leve")
		for hour: float in [13.0, 22.0]:
			day_night.apply_hour(hour)
			_print_glow("leve %.1fh" % hour, env)
			_check("%s leve %.1fh: força, níveis e bloom nos padrões da Godot" % [sky, hour], _is_default_glow(env))
			_check("%s leve %.1fh: a força do brilho é a do momento, como antes" % [sky, hour],
					is_equal_approx(env.glow_intensity, day_night.get_moment().glow))
			_check("%s leve %.1fh: sem exposição automática, exposição neutra" % [sky, hour],
					_is_neutral(_camera_attributes()))

		for quality: String in ["media", "alta"]:
			app.set_quality(quality)
			day_night.apply_hour(13.0)
			var noon: Array[float] = _glow(env)
			_print_glow("%s 13h" % quality, env)
			var noon_scale: float = _camera_attributes().auto_exposure_scale
			_check("%s %s 13h: exposição automática ligada, brilho do dia %.2f" % [sky, quality, noon_scale],
					_camera_attributes().auto_exposure_enabled and is_equal_approx(noon_scale, DAY_SCALE))
			day_night.apply_hour(17.5)
			var dusk: Array[float] = _glow(env)
			_print_glow("%s 17h30" % quality, env)
			day_night.apply_hour(22.0)
			var night: Array[float] = _glow(env)
			_print_glow("%s 22h" % quality, env)
			var night_scale: float = _camera_attributes().auto_exposure_scale
			_check("%s %s 22h: ligada, com o brilho da noite %.2f (o do momento, outro que o do dia)" % [sky, quality, night_scale],
					_camera_attributes().auto_exposure_enabled
					and is_equal_approx(night_scale, day_night.get_moment().auto_exposure_scale)
					and not is_equal_approx(night_scale, noon_scale))
			var base: Array[float] = _glow(_defaults)
			_check("%s %s 13h: o glow de sempre (força, nível 4 e bloom nos padrões)" % [sky, quality],
					is_equal_approx(noon[0], base[0]) and is_equal_approx(noon[1], base[1])
					and is_equal_approx(noon[3], base[3]))
			_check("%s %s 13h: o nível 6 fica num piso pequeno, sem ser 0 (%.3f)" % [sky, quality, noon[2]],
					noon[2] > 0.0 and noon[2] < 0.05)
			_check("%s %s 22h: o glow largo (força ≥ 1,2, nível 4 ≥ 0,9, nível 6 ≥ 0,7, bloom > 0)" % [sky, quality],
					night[0] >= 1.2 and night[1] >= 0.9 and night[2] >= 0.7 and night[3] > 0.0)
			var between: bool = true
			for k: int in 4:
				between = between and dusk[k] > noon[k] and dusk[k] < night[k]
			_check("%s %s 17h30: entre o glow do dia e o da noite" % [sky, quality], between)
			_check("%s %s: o limiar e a mistura do glow não mudam (Screen, limiar 1,0)" % [sky, quality],
					env.glow_blend_mode == Environment.GLOW_BLEND_MODE_SCREEN
					and is_equal_approx(env.glow_hdr_threshold, 1.0) and env.glow_enabled)

		print("\n== %s: Alta → Leve → Alta, sem mudar a hora ==" % sky)
		app.set_quality("alta")
		day_night.apply_hour(22.0)
		var wide: Array[float] = _glow(env)
		var wide_scale: float = _camera_attributes().auto_exposure_scale
		app.set_quality("leve")
		_print_glow("leve (pelo menu)", env)
		_check("%s: trocar para a Leve volta o glow aos padrões na hora" % sky, _is_default_glow(env))
		_check("%s: e desliga a exposição automática na hora" % sky, _is_neutral(_camera_attributes()))
		app.set_quality("alta")
		_print_glow("alta (pelo menu)", env)
		_check("%s: voltar para a Alta devolve exatamente o glow largo das 22h" % sky, _glow(env) == wide)
		_check("%s: e a exposição automática, com o brilho das 22h" % sky,
				_camera_attributes() == attributes and attributes.auto_exposure_enabled
				and attributes.auto_exposure_scale == wide_scale)

	print("\n== as 24 horas na Alta, minuto a minuto ==")
	app.set_sky("fotos")
	for i: int in 3:
		await process_frame
	var env24: Environment = _camera_environment()
	app.set_quality("alta")
	day_night.apply_hour(0.0)
	var switches: Dictionary = _switches(env24)
	var attribute_switches: Dictionary = _switches(attributes)
	var lowest_level_6: float = INF
	var switch_changed: String = ""
	var strength_range: Vector2 = Vector2(INF, -INF)
	var strengths: PackedFloat32Array = PackedFloat32Array()
	for minute: int in 24 * 60 + 1:
		day_night.apply_hour(minute / 60.0)
		lowest_level_6 = minf(lowest_level_6, env24.get_glow_level(LEVEL_6))
		strengths.append(env24.glow_strength)
		strength_range = Vector2(minf(strength_range.x, env24.glow_strength), maxf(strength_range.y, env24.glow_strength))
		if switch_changed.is_empty():
			var now: Dictionary = _switches(env24)
			for name: String in switches:
				if now[name] != switches[name]:
					switch_changed = "%s às %02d:%02d" % [name, minute / 60, minute % 60]
			var now_attributes: Dictionary = _switches(attributes)
			for name: String in attribute_switches:
				if now_attributes[name] != attribute_switches[name]:
					switch_changed = "atributos: %s às %02d:%02d" % [name, minute / 60, minute % 60]
	_check("o nível 6 nunca chega a 0 exato (menor: %.4f)" % lowest_level_6, lowest_level_6 > 0.0)
	_check("nenhuma chave liga-desliga do Environment nem dos atributos muda com a hora %s" % switch_changed,
			switch_changed.is_empty() and not attribute_switches.is_empty())
	var worst: float = 0.0
	for i: int in range(1, strengths.size()):
		worst = maxf(worst, absf(strengths[i] - strengths[i - 1]))
	var share: float = worst / maxf(strength_range.y - strength_range.x, 0.0001)
	_check("a força do glow passa sem pulo (maior passo %.1f%% da faixa por minuto)" % (share * 100.0), share <= 0.05)

	await _check_home(city, day_night, attributes)
	await _check_wake(day_night, attributes)
	_finish(city, app, original_quality, original_sky)


## A casa, o retrato da janela e o espelho (22.2): atributos neutros, sem o
## automático da cidade. O jogador entra e sai pela área da casa, como no jogo.
func _check_home(city: Node, day_night: Node, attributes: CameraAttributesPractical) -> void:
	print("\n== a casa (Alta, 22h) ==")
	root.get_node("AppConfig").set_quality("alta")
	day_night.apply_hour(22.0)
	var player: Node = city.get_node("Player")
	var camera: Camera3D = root.get_viewport().get_camera_3d()
	var home: Node = city.get_home()
	var outside: Transform3D = player.global_transform
	player.teleport_to(home.get_spawn_transform())
	for i: int in 30:
		if player.is_indoors():
			break
		await physics_frame
	_check("entrou em casa pela área da casa", player.is_indoors())
	var inside: CameraAttributes = _camera_attributes()
	_check("dentro: a câmera usa os atributos da casa", inside != null and inside == home.get_camera_attributes()
			and camera.attributes == inside)
	_check("dentro: neutros (sem automático, exposição de antes da fase)", _is_neutral(inside))
	_check("dentro: o ambiente é o da casa", camera.environment == home.get_environment())

	var mirror: Node = home.get_furniture("espelho")
	var mirror_camera: Camera3D = mirror.get_mirror_camera() if mirror != null else null
	_check("o espelho: atributos neutros na câmera dele", mirror_camera != null
			and mirror_camera.attributes != null and mirror_camera.attributes != attributes
			and _is_neutral(mirror_camera.attributes))

	var view: Node = home.get_window_view()
	view.on_world_changed()
	var portrait_camera: Camera3D = view.get_capture_camera()
	_check("o retrato da janela: atributos neutros na câmera dele", portrait_camera != null
			and portrait_camera.attributes != null and portrait_camera.attributes != attributes
			and _is_neutral(portrait_camera.attributes))
	_check("o retrato: o ambiente é o da cidade (ele herda o do mundo)", portrait_camera != null
			and portrait_camera.environment == null)
	for i: int in 10:
		if view.is_settled():
			break
		await process_frame

	player.teleport_to(outside)
	for i: int in 30:
		if not player.is_indoors():
			break
		await physics_frame
	_check("saiu de casa", not player.is_indoors())
	_check("fora: a câmera sem atributos próprios, herda os da cidade",
			camera.attributes == null and _camera_attributes() == attributes and attributes.auto_exposure_enabled)


## A volta de um jogo (22.2): o hub dorme e acorda pelo HubWindow, o mesmo
## caminho de todo jogo e app. O olho se acerta depressa e volta ao normal.
func _check_wake(day_night: Node, attributes: CameraAttributesPractical) -> void:
	print("\n== a volta de um jogo ==")
	var hub_window: Node = root.get_node("HubWindow")
	hub_window.sleep(false)
	await process_frame
	# Durante o sono a cidade fica numa hora velha: a oposta à de agora.
	var stale_hour: float = fmod(day_night.current_hour() + 12.0, 24.0)
	day_night.apply_hour(stale_hour)
	var stale = day_night.get_moment()
	var expected = day_night.get_cycle().sample(day_night.current_hour())
	_check("dormindo: a hora velha difere da de agora (senão o teste não prova nada)",
			not is_equal_approx(stale.sky_night, expected.sky_night)
			or not is_equal_approx(stale.auto_exposure_scale, expected.auto_exposure_scale))
	hub_window.wake()
	# O update_now do acordar aplica a hora NA HORA, sem esperar o próximo tique.
	var applied = day_night.get_moment()
	_check("acordou: a hora de agora já está aplicada, sem esperar o tique",
			is_equal_approx(applied.sky_night, expected.sky_night)
			and is_equal_approx(applied.auto_exposure_scale, expected.auto_exposure_scale))
	_check("acordou: velocidade alta (%.1f)" % attributes.auto_exposure_speed,
			is_equal_approx(attributes.auto_exposure_speed, _clock.SETTLE_SPEED))
	await create_timer(_clock.SETTLE_SECONDS + 0.2).timeout
	_check("depois do instante: velocidade normal (%.1f)" % attributes.auto_exposure_speed,
			is_equal_approx(attributes.auto_exposure_speed, _clock.AUTO_EXPOSURE_SPEED))


func _finish(city: Node, app: Node, original_quality: String, original_sky: String) -> void:
	city.queue_free()
	await process_frame
	app.set_quality(original_quality)
	app.set_sky(original_sky)
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


## O Environment que a câmera do jogador usa de verdade: o dela, se tiver; se
## não, o do mundo (posto pelo WorldEnvironment do céu de fotos ou pelo Sky3D).
func _camera_environment() -> Environment:
	var camera: Camera3D = root.get_viewport().get_camera_3d()
	if camera == null:
		return null
	if camera.environment != null:
		return camera.environment
	var world: World3D = camera.get_world_3d()
	return world.environment if world.environment != null else world.fallback_environment


## Os atributos de câmera que a câmera do jogador usa de verdade: os dela, se
## tiver (dentro de casa); se não, os do mundo (do WorldEnvironment do céu).
func _camera_attributes() -> CameraAttributes:
	var camera: Camera3D = root.get_viewport().get_camera_3d()
	if camera == null:
		return null
	if camera.attributes != null:
		return camera.attributes
	return camera.get_world_3d().camera_attributes


## Atributos que deixam a imagem como antes da fase: sem exposição automática
## e com o multiplicador 1 (sem unidades físicas de luz no projeto, a
## sensibilidade não muda nada; o mesmo que não ter atributo nenhum).
func _is_neutral(value: CameraAttributes) -> bool:
	return value != null and not value.auto_exposure_enabled and value.exposure_multiplier == 1.0 \
			and not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units", false))


## A forma do glow: força, nível 4, nível 6 e bloom.
func _glow(env: Environment) -> Array[float]:
	return [env.glow_strength, env.get_glow_level(LEVEL_4), env.get_glow_level(LEVEL_6), env.glow_bloom]


## Força, os 7 níveis e o bloom iguais aos de um Environment novo da Godot.
func _is_default_glow(env: Environment) -> bool:
	var same: bool = env.glow_strength == _defaults.glow_strength and env.glow_bloom == _defaults.glow_bloom
	for i: int in 7:
		same = same and env.get_glow_level(i) == _defaults.get_glow_level(i)
	return same


## Todas as chaves liga-desliga (bool) de um recurso (o Environment ou os
## atributos de câmera), pelo nome.
func _switches(resource: Resource) -> Dictionary:
	var found: Dictionary = {}
	for info: Dictionary in resource.get_property_list():
		if int(info["type"]) == TYPE_BOOL and int(info["usage"]) & PROPERTY_USAGE_STORAGE:
			found[info["name"]] = resource.get(info["name"])
	return found


func _print_glow(label: String, env: Environment) -> void:
	var g: Array[float] = _glow(env)
	print("   %s: força %.3f | nível 4 %.3f | nível 6 %.3f | bloom %.3f" % [label, g[0], g[1], g[2], g[3]])


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
