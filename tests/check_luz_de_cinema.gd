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
## Guarda a qualidade e o céu de antes e devolve no fim.

## Os índices do set_glow_level que o glow largo mexe (níveis 4 e 6).
const LEVEL_4: int = 3
const LEVEL_6: int = 5

var failures: int = 0
var _defaults: Environment = Environment.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var app: Node = root.get_node("AppConfig")
	var original_quality: String = app.get_quality()
	var original_sky: String = app.get_sky()
	app.set_sky("fotos")
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	var day_night: Node = city._day_night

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

		app.set_quality("leve")
		for hour: float in [13.0, 22.0]:
			day_night.apply_hour(hour)
			_print_glow("leve %.1fh" % hour, env)
			_check("%s leve %.1fh: força, níveis e bloom nos padrões da Godot" % [sky, hour], _is_default_glow(env))
			_check("%s leve %.1fh: a força do brilho é a do momento, como antes" % [sky, hour],
					is_equal_approx(env.glow_intensity, day_night.get_moment().glow))

		for quality: String in ["media", "alta"]:
			app.set_quality(quality)
			day_night.apply_hour(13.0)
			var noon: Array[float] = _glow(env)
			_print_glow("%s 13h" % quality, env)
			day_night.apply_hour(17.5)
			var dusk: Array[float] = _glow(env)
			_print_glow("%s 17h30" % quality, env)
			day_night.apply_hour(22.0)
			var night: Array[float] = _glow(env)
			_print_glow("%s 22h" % quality, env)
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
		app.set_quality("leve")
		_print_glow("leve (pelo menu)", env)
		_check("%s: trocar para a Leve volta o glow aos padrões na hora" % sky, _is_default_glow(env))
		app.set_quality("alta")
		_print_glow("alta (pelo menu)", env)
		_check("%s: voltar para a Alta devolve exatamente o glow largo das 22h" % sky, _glow(env) == wide)

	print("\n== as 24 horas na Alta, minuto a minuto ==")
	app.set_sky("fotos")
	for i: int in 3:
		await process_frame
	var env24: Environment = _camera_environment()
	app.set_quality("alta")
	day_night.apply_hour(0.0)
	var switches: Dictionary = _switches(env24)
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
	_check("o nível 6 nunca chega a 0 exato (menor: %.4f)" % lowest_level_6, lowest_level_6 > 0.0)
	_check("nenhuma chave liga-desliga do Environment muda com a hora %s" % switch_changed, switch_changed.is_empty())
	var worst: float = 0.0
	for i: int in range(1, strengths.size()):
		worst = maxf(worst, absf(strengths[i] - strengths[i - 1]))
	var share: float = worst / maxf(strength_range.y - strength_range.x, 0.0001)
	_check("a força do glow passa sem pulo (maior passo %.1f%% da faixa por minuto)" % (share * 100.0), share <= 0.05)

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


## A forma do glow: força, nível 4, nível 6 e bloom.
func _glow(env: Environment) -> Array[float]:
	return [env.glow_strength, env.get_glow_level(LEVEL_4), env.get_glow_level(LEVEL_6), env.glow_bloom]


## Força, os 7 níveis e o bloom iguais aos de um Environment novo da Godot.
func _is_default_glow(env: Environment) -> bool:
	var same: bool = env.glow_strength == _defaults.glow_strength and env.glow_bloom == _defaults.glow_bloom
	for i: int in 7:
		same = same and env.get_glow_level(i) == _defaults.get_glow_level(i)
	return same


## Todas as chaves liga-desliga (bool) do Environment, pelo nome.
func _switches(env: Environment) -> Dictionary:
	var found: Dictionary = {}
	for info: Dictionary in env.get_property_list():
		if int(info["type"]) == TYPE_BOOL and int(info["usage"]) & PROPERTY_USAGE_STORAGE:
			found[info["name"]] = env.get(info["name"])
	return found


func _print_glow(label: String, env: Environment) -> void:
	var g: Array[float] = _glow(env)
	print("   %s: força %.3f | nível 4 %.3f | nível 6 %.3f | bloom %.3f" % [label, g[0], g[1], g[2], g[3]])


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
