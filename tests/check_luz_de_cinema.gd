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
##   - Fase 23.5 (um ambiente só): dentro de casa (pela área da casa, como o
##     jogador entra), a câmera continua com o ambiente e os atributos da
##     cidade, com o automático ligado; fora, também;
##   - o retrato da janela e o espelho com atributos neutros;
##   - na abertura e na volta de um jogo (HubWindow.sleep/wake), o olho se
##     acerta depressa e volta à velocidade normal.
## Fase 22.3: o LUT de cor. A mesma costura, olhando o LUT do Environment que
## cada câmera usa:
##   - o LUT do perfil do mundo é o PNG gerado por tools/gerar_lut.gd (igual,
##     byte a byte, ao que o gerador faz), importado como Texture3D 33³;
##   - na abertura, o LUT segue a qualidade; na Alta e na Média, nos dois céus,
##     a câmera recebe o LUT do perfil; na Leve, nenhum;
##   - Alta → Leve → Alta pelo AppConfig (o caminho do menu), e trocar o céu
##     mantém o LUT; nenhuma hora das 24 troca o LUT;
##   - Fase 23.5: a casa recebe o LUT da cidade (o mesmo ambiente); o retrato
##     da janela herda o da cidade; ao sair de casa, a câmera continua com ele.
## Guarda a qualidade e o céu de antes e devolve no fim.

## O LUT da cidade (22.3): o PNG gerado e o tamanho da tabela.
const LUT_PATH: String = "res://assets/generated/lut_cidade.png"
const LUT_SIZE: int = 33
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
	var lut: Texture3D = _check_lut_file()
	print("== a abertura (22.3): o LUT segue a qualidade de quem abre (%s) ==" % original_quality)
	_check("a cidade abre com o LUT do perfil na Alta e na Média, e sem LUT na Leve",
			day_night.environment.adjustment_color_correction
			== (lut if GraphicsQuality.cinema_light(original_quality) else null))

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
	# Fase 23.5: a faixa larga e o passo mais lento do "olho se acostumando".
	_check("sensibilidade de %.0f a %.0f" % [attributes.auto_exposure_min_sensitivity, attributes.auto_exposure_max_sensitivity],
			is_equal_approx(attributes.auto_exposure_min_sensitivity, 25.0)
			and is_equal_approx(attributes.auto_exposure_max_sensitivity, 1600.0))
	_check("o passo normal do olho é 0,7 (%.2f)" % _clock.AUTO_EXPOSURE_SPEED, is_equal_approx(_clock.AUTO_EXPOSURE_SPEED, 0.7))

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
		_check("%s: trocar o céu mantém o LUT da qualidade atual (%s)" % [sky, app.get_quality()],
				env.adjustment_color_correction == (lut if GraphicsQuality.cinema_light(app.get_quality()) else null))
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
			_check("%s leve %.1fh: sem LUT (como antes da fase)" % [sky, hour],
					env.adjustment_color_correction == null)

		for quality: String in ["media", "alta"]:
			app.set_quality(quality)
			day_night.apply_hour(13.0)
			var noon: Array[float] = _glow(env)
			_print_glow("%s 13h" % quality, env)
			var noon_scale: float = _camera_attributes().auto_exposure_scale
			_check("%s %s 13h: exposição automática ligada, brilho do dia %.2f" % [sky, quality, noon_scale],
					_camera_attributes().auto_exposure_enabled and is_equal_approx(noon_scale, DAY_SCALE))
			_check("%s %s: a câmera recebe o LUT do perfil, uma Texture3D %s" % [sky, quality, _size_of(env.adjustment_color_correction)],
					lut != null and env.adjustment_color_correction == lut and _is_lut_size(env.adjustment_color_correction))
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
		_check("%s: e tira o LUT na hora" % sky, env.adjustment_color_correction == null)
		app.set_quality("alta")
		_print_glow("alta (pelo menu)", env)
		_check("%s: voltar para a Alta devolve exatamente o glow largo das 22h" % sky, _glow(env) == wide)
		_check("%s: e o LUT do perfil" % sky, lut != null and env.adjustment_color_correction == lut)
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
	var lut_changed: String = ""
	var strength_range: Vector2 = Vector2(INF, -INF)
	var strengths: PackedFloat32Array = PackedFloat32Array()
	for minute: int in 24 * 60 + 1:
		day_night.apply_hour(minute / 60.0)
		lowest_level_6 = minf(lowest_level_6, env24.get_glow_level(LEVEL_6))
		if lut_changed.is_empty() and env24.adjustment_color_correction != lut:
			lut_changed = "às %02d:%02d" % [minute / 60, minute % 60]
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
	_check("o LUT fica o mesmo nas 24 horas %s" % lut_changed, lut != null and lut_changed.is_empty())
	_check("nenhuma chave liga-desliga do Environment nem dos atributos muda com a hora %s" % switch_changed,
			switch_changed.is_empty() and not attribute_switches.is_empty())
	var worst: float = 0.0
	for i: int in range(1, strengths.size()):
		worst = maxf(worst, absf(strengths[i] - strengths[i - 1]))
	var share: float = worst / maxf(strength_range.y - strength_range.x, 0.0001)
	_check("a força do glow passa sem pulo (maior passo %.1f%% da faixa por minuto)" % (share * 100.0), share <= 0.05)

	await _check_home(city, day_night, attributes, lut)
	await _check_wake(day_night, attributes)
	_finish(city, app, original_quality, original_sky)


## A casa (Fase 23.5: um ambiente só): dentro, a câmera continua com o ambiente,
## os atributos e o LUT da cidade, com o automático ligado. O retrato da janela
## e o espelho (22.2) seguem neutros. O jogador entra e sai pela área da casa,
## como no jogo.
func _check_home(city: Node, day_night: Node, attributes: CameraAttributesPractical, lut: Texture3D) -> void:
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
	# 23.5: estas checagens eram "a casa usa os atributos neutros dela" (22.2).
	# Mudaram de sentido de propósito: agora a casa usa os da cidade.
	var inside: CameraAttributes = _camera_attributes()
	_check("dentro: a câmera sem atributos próprios, usa os da cidade", camera.attributes == null
			and inside == attributes)
	_check("dentro: com o automático ligado (o olho que se acostuma)", inside != null
			and inside.auto_exposure_enabled and not _is_neutral(inside))
	_check("dentro: o ambiente é o da cidade (a câmera sem ambiente próprio)", camera.environment == null
			and _camera_environment() == day_night.environment)
	_check("dentro: a casa recebe o LUT da cidade", lut != null and _camera_environment() != null
			and _camera_environment().adjustment_color_correction == lut)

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
	_check("o retrato: herda o LUT da cidade (o vidro dentro da casa, sem LUT, não aplica de novo)",
			portrait_camera != null and lut != null
			and _world_environment(portrait_camera.get_world_3d()) == day_night.environment
			and day_night.environment.adjustment_color_correction == lut)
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
	_check("fora: a câmera volta a receber o LUT da cidade",
			lut != null and _camera_environment() != null and _camera_environment().adjustment_color_correction == lut)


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


## O LUT (22.3): o perfil do mundo aponta para o PNG gerado, importado como
## Texture3D 33³, e o PNG no repositório é o que tools/gerar_lut.gd faz.
## Devolve o LUT do perfil (ou null, com as falhas já contadas).
func _check_lut_file() -> Texture3D:
	print("== o LUT (22.3): o arquivo e o perfil ==")
	var lut: Texture3D = Profiles.world().color_lut
	_check("o perfil do mundo tem o LUT %s" % LUT_PATH, lut != null and lut.resource_path == LUT_PATH)
	_check("o LUT é uma Texture3D %s, sem mipmaps" % _size_of(lut), _is_lut_size(lut) and not lut.has_mipmaps())
	var generator: GDScript = load("res://tools/gerar_lut.gd")
	var expected: Image = generator.imagem()
	var saved := Image.new()
	var loaded: Error = saved.load_png_from_buffer(FileAccess.get_file_as_bytes(LUT_PATH))
	_check("o PNG é a faixa de %d fatias (%dx%d) do gerador" % [LUT_SIZE, saved.get_width(), saved.get_height()],
			loaded == OK and saved.get_size() == Vector2i(LUT_SIZE * LUT_SIZE, LUT_SIZE)
			and expected.get_size() == saved.get_size())
	if saved.get_format() != expected.get_format():
		saved.convert(expected.get_format())
	_check("o PNG é igual, byte a byte, ao que tools/gerar_lut.gd faz (não é o LUT identidade)",
			loaded == OK and saved.get_data() == expected.get_data()
			and saved.get_data() != generator.imagem(true).get_data())
	# A fórmula não é refeita aqui: só o sentido da gradação, nos cantos.
	var dark: Color = generator.gradacao(Color(0.1, 0.1, 0.1))
	var bright: Color = generator.gradacao(Color(0.9, 0.9, 0.9))
	_check("a gradação: sombra fria (azul > vermelho) e luz quente (vermelho > azul)",
			dark.b > dark.r and bright.r > bright.b)
	return lut


## "33x33x33" (ou "nenhuma"), para as mensagens.
func _size_of(texture: Texture3D) -> String:
	if texture == null:
		return "nenhuma"
	return "%dx%dx%d" % [texture.get_width(), texture.get_height(), texture.get_depth()]


func _is_lut_size(texture: Texture3D) -> bool:
	return texture != null and texture.get_width() == LUT_SIZE and texture.get_height() == LUT_SIZE \
			and texture.get_depth() == LUT_SIZE


## O Environment de um mundo: o do WorldEnvironment ou, sem ele, o reserva.
func _world_environment(world: World3D) -> Environment:
	if world == null:
		return null
	return world.environment if world.environment != null else world.fallback_environment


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
