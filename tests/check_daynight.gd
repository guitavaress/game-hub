extends SceneTree
## Fase 6, etapa 4: relógio de dia e noite.

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var app := root.get_node("AppConfig")
	var original_sky: String = app.get_sky()
	app.set_sky("fotos")  # o teste mede o sol do céu de fotos (no Sky3D ele fica vazio)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	var day_night = city._day_night
	var script = load("res://worlds/city/day_night.gd")

	print("== quanto é noite em cada hora ==")
	var line := ""
	for h in [0, 3, 5, 5.5, 6, 6.5, 7, 12, 17, 17.5, 18, 18.5, 19, 21, 23]:
		line += "%s h=%.2f  " % [str(h), script.night_amount(h)]
	print("   ", line)
	_check("meio-dia é dia (0)", script.night_amount(12.0) == 0.0)
	_check("meia-noite é noite (1)", script.night_amount(0.0) == 1.0)
	_check("18h30 está escurecendo (entre 0 e 1)", script.night_amount(18.5) > 0.0 and script.night_amount(18.5) < 1.0)

	print("\n== F8 adianta 3 horas ==")
	var before: float = day_night.current_hour()
	var messages := []
	day_night.clock_advanced.connect(func(h): messages.append(h))
	var f8 := InputEventAction.new()
	f8.action = "advance_time"
	f8.pressed = true
	Input.parse_input_event(f8)
	await process_frame
	await process_frame
	# Desde a 19.4 as 3 horas passam em ADVANCE_SECONDS (a luz não pula).
	var halfway: float = day_night.current_hour()
	_check("o F8 passa as horas aos poucos (ainda andando)", day_night.is_advancing()
			and fposmod(halfway - before, 24.0) < 2.9)
	_check("o aviso já sai com a hora de chegada", messages.size() == 1
			and absf(fposmod(float(messages[0]) - before, 24.0) - 3.0) < 0.05)
	await create_timer(script.ADVANCE_SECONDS + 0.3).timeout
	var after: float = day_night.current_hour()
	print("   antes %.2f h -> depois %.2f h | HUD: '%s'" % [before, after, city.get_node("Player").get_hud().get_messages()])
	_check("relógio andou 3 h", absf(fposmod(after - before, 24.0) - 3.0) < 0.05 and not day_night.is_advancing())
	# Mudar a hora por fora (menu, captura) interrompe a passagem.
	day_night.advance_clock(3.0)
	day_night.hour_offset = 0.0
	_check("mudar a hora por fora para a passagem do F8", not day_night.is_advancing())

	print("\n== à noite, postes e janelas acendem ==")
	_set_hour(day_night, city, 23.0)
	# (postes queimados de propósito, como o do bairro Terror, não contam; nem
	# a luz do dia que entra pela janela da casa, que faz o contrário)
	var home: Node = city.get_home()
	var lights := root.find_children("*", "SpotLight3D", true, false).filter(func(l): return not l.get_parent().get("broken") and not home.is_ancestor_of(l))
	var lit := lights.filter(func(l): return l.visible and l.light_energy > 0.5).size()
	var building = city.get_node("Building_2379780")
	print("   23h: %d de %d postes acesos | janelas: brilho %.2f | sol %.2f" % [lit, lights.size(), building._walls_material.get_shader_parameter("night"), day_night.sun.light_energy])
	_check("todos os postes acesos às 23h", lit == lights.size() and lights.size() > 0)
	_check("janelas brilhando às 23h", building._walls_material.get_shader_parameter("night") > 0.9)
	_set_hour(day_night, city, 13.0)
	lit = lights.filter(func(l): return l.visible).size()
	print("   13h: %d postes acesos | janelas: brilho %.2f | sol %.2f" % [lit, building._walls_material.get_shader_parameter("night"), day_night.sun.light_energy])
	_check("tudo apagado às 13h", lit == 0 and building._walls_material.get_shader_parameter("night") == 0.0)

	print("\n== o fim de tarde: as janelas começam antes dos postes (24.16) ==")
	_set_hour(day_night, city, 17.5)
	var want: float = script.windows_amount(17.5)
	lit = lights.filter(func(l): return l.visible).size()
	_check("17h30: parte das janelas em todos os prédios e na torre (%.2f), nenhum poste" % want,
			_windows_are(city, want) and lit == 0)
	day_night.advance_clock(3.0)
	await create_timer(script.ADVANCE_SECONDS + 0.3).timeout
	_check("o F8 leva as janelas junto (20h30: todas)", _windows_are(city, 1.0))
	var original_time: String = app.get_time_of_day()
	app.set_time_of_day("dia")
	day_night._process(script.PASSAGE_MAX_SECONDS)
	_check("a opção Hora = dia apaga as janelas", _windows_are(city, 0.0))
	app.set_time_of_day("noite")
	day_night._process(script.PASSAGE_MAX_SECONDS)
	_check("a opção Hora = noite acende todas", _windows_are(city, 1.0))
	await _check_modes(app, day_night, script)
	await _check_tower_clock(app, city, day_night, script)
	await _check_light_queue(app, city, script)
	app.set_time_of_day(original_time)
	day_night.hour_offset = 0.0

	print("\n== o dia com contraste (17.6), sem mexer na noite (17.5) ==")
	# Desde a 19.4 os valores são dado (profiles/day_cycle.tres): o meio-dia e a
	# noite do ciclo são os da 17.6 e da 17.5 (o check_day_cycle confere).
	var env: Environment = day_night.environment
	var noon: DayMoment = Profiles.day_cycle().sample(13.0)
	var midnight: DayMoment = Profiles.day_cycle().sample(23.0)
	_check("o meio-dia do ciclo tem o contraste da 17.6 (menos luz do céu, curva em S, cor viva)",
			noon.ambient < 1.0 and noon.agx_contrast > Environment.new().tonemap_agx_contrast and noon.saturation > 1.0)
	for sky: String in ["fotos", "sky3d"]:
		city._apply_sky(sky)
		var night_ambient: float = midnight.ambient_sky3d if sky == "sky3d" else midnight.ambient
		var day_ambient: float = noon.ambient_sky3d if sky == "sky3d" else noon.ambient
		_set_hour(day_night, city, 13.0)
		print("   %s 13h: ambiente %.2f | contraste %.2f | saturação %.2f | momento %s" % [sky, env.ambient_light_energy,
				env.tonemap_agx_contrast, env.adjustment_saturation, day_night.current_moment()])
		_check("%s: de dia, menos luz do céu, curva em S e cor viva" % sky,
				is_equal_approx(env.ambient_light_energy, day_ambient)
				and is_equal_approx(env.tonemap_agx_contrast, noon.agx_contrast)
				and env.adjustment_enabled and is_equal_approx(env.adjustment_saturation, noon.saturation))
		_check("%s: às 13h o momento é o meio-dia" % sky, day_night.current_moment() == "meio-dia")
		if sky == "sky3d":
			_check("sky3d: o sol do dia mais forte", is_equal_approx(day_night.sky3d.sun_energy, noon.sky3d_sun_energy)
					and noon.sky3d_sun_energy > 1.0)
		_set_hour(day_night, city, 23.0)
		print("   %s 23h: ambiente %.2f | contraste %.2f | saturação %.2f" % [sky, env.ambient_light_energy,
				env.tonemap_agx_contrast, env.adjustment_saturation])
		_check("%s: à noite, os valores da 17.5 (contraste padrão, cor sem ajuste)" % sky,
				is_equal_approx(env.ambient_light_energy, night_ambient)
				and is_equal_approx(env.tonemap_agx_contrast, Environment.new().tonemap_agx_contrast)
				and is_equal_approx(env.adjustment_saturation, 1.0)
				and is_equal_approx(env.tonemap_exposure, pow(2.0, midnight.exposure_ev)))
		if sky == "sky3d":
			_check("sky3d: à noite, o sol volta ao padrão", is_equal_approx(day_night.sky3d.sun_energy, 1.0))
	city._apply_sky("fotos")

	print("\n== o dia em momentos (19.4): a tarde é dourada também no Sky3D ==")
	for sky: String in ["fotos", "sky3d"]:
		city._apply_sky(sky)
		_set_hour(day_night, city, 16.25)
		var gold: Color = day_night.sky3d.sky.sun_light_color if sky == "sky3d" else day_night.sun.light_color
		_check("%s: às 16h15 o momento é a tarde e o sol é dourado" % sky,
				day_night.current_moment() == "tarde" and gold.b < gold.r * 0.75)
		_set_hour(day_night, city, 9.0)
		_check("%s: às 9h, a manhã, com a névoa mais leve que a do meio-dia" % sky,
				day_night.current_moment() == "manha" and env.fog_density < noon.fog_density)
	city._apply_sky("fotos")

	print("\n== mistura da névoa do bioma ==")
	for hour: float in [6.0, 13.0, 18.25, 23.0]:
		_set_hour(day_night, city, hour)
		var original: Array = _fog_snapshot(env)
		day_night.set_fog_overlay(0.0, 3.0, Color.RED, 1.0, 12.0, 0.03)
		_check("peso zero preserva exatamente a névoa às %.2fh" % hour, _fog_snapshot(env) == original)
		day_night.set_fog_overlay(0.6, 2.0, Color(0.65, 0.72, 0.82), 0.3, 8.0, 0.01)
		_check_overlay(day_night, "aplicada imediatamente às %.2fh" % hour)
		day_night.set_fog_overlay(0.0, 1.0, Color.WHITE, 0.0)
		_check("sair do bioma restaura a névoa às %.2fh" % hour, _fog_snapshot(env) == original)
		# O relógio real pode virar o segundo: confira a nova base separadamente.
		day_night.set_fog_overlay(0.6, 2.0, Color(0.65, 0.72, 0.82), 0.3, 8.0, 0.01)
		day_night.update_now()
		_check_overlay(day_night, "relógio não acumula nem apaga a mistura")
		day_night.set_fog_overlay(0.0, 1.0, Color.WHITE, 0.0)
	day_night.set_fog_overlay(0.6, 2.0, Color(0.65, 0.72, 0.82), 0.3, 8.0, 0.01)
	day_night._unhandled_input(f8)
	_check_overlay(day_night, "F8 mantém a mistura na mesma chamada")
	for sky: String in ["sky3d", "fotos"]:
		city._apply_sky(sky)
		_check_overlay(day_night, "troca de céu para %s mantém a mistura" % sky)
	for quality: String in ["leve", "media", "alta"]:
		GraphicsQuality.apply_to_environment(env, quality)
		day_night.update_now()
		_check_overlay(day_night, "qualidade %s mantém a mistura" % quality)
		_check("névoa comum segue ligada em %s" % quality, env.fog_enabled)
		if quality == "leve":
			_check("bruma funciona sem névoa volumétrica", not env.volumetric_fog_enabled and env.fog_height_density > 0.0)
	# Um Environment novo também recebe a mistura imediatamente.
	var replacement: Environment = Environment.new()
	replacement.fog_height = 2.0
	replacement.fog_height_density = 0.002
	day_night.environment = replacement
	_check("ambiente substituído mantém densidade e cor", replacement.fog_density == env.fog_density
			and replacement.fog_light_color == env.fog_light_color)
	_check("altura mistura sobre a base do ambiente novo", is_equal_approx(replacement.fog_height, 5.6)
			and is_equal_approx(replacement.fog_height_density, 0.0068))
	day_night.set_fog_overlay(0.0, 1.0, Color.WHITE, 0.0)
	_check("peso zero restaura altura própria do ambiente novo", is_equal_approx(replacement.fog_height, 2.0)
			and is_equal_approx(replacement.fog_height_density, 0.002))
	city.queue_free()
	await process_frame
	app.set_sky(original_sky)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


## Os cinco modos da "Hora" (24.17). O tempo aqui é o do código: a passagem anda
## por _process(segundos), e o Ciclo, puxando para trás o começo dele.
func _check_modes(app: Node, day_night: Node, script: GDScript) -> void:
	print("\n== os cinco modos da Hora (24.17) ==")
	var limit: float = script.PASSAGE_MAX_SECONDS
	var fixed: Dictionary[String, float] = {"dia": 14.0, "tarde": 17.5, "noite": 22.0}
	_check("os modos são os cinco", app.TIME_OF_DAY_MODES == ["relogio", "ciclo", "dia", "tarde", "noite"])
	for from: String in ["noite", "dia", "tarde"]:
		for to: String in fixed:
			app.set_time_of_day(from)
			day_night._process(limit)
			app.set_time_of_day(to)
			var ahead: float = fposmod(fixed[to] - fixed[from], 24.0)
			var trip: Dictionary = _ride(day_night)
			_check("%s → %s: %.1f h para a frente, sem voltar, em %.1f s" % [from, to, ahead, trip["seconds"]],
					absf(float(trip["hours"]) - ahead) < 0.01 and not trip["back"] and trip["seconds"] <= limit + 0.06
					and is_equal_approx(day_night.current_hour(), fixed[to]))
			_check("   e passa pelas horas do meio (%d passos)" % trip["steps"], from == to or trip["steps"] > 20)

	app.set_time_of_day("dia")
	day_night._process(limit)
	app.set_time_of_day("noite")
	day_night._process(1.5)
	var middle: float = day_night.current_hour()
	app.set_time_of_day("dia")
	_check("trocar no meio (%.1f h): parte de onde está" % middle, middle > 14.1 and middle < 21.9
			and is_equal_approx(day_night.current_hour(), middle))
	var turned: Dictionary = _ride(day_night)
	_check("   e segue para a frente até o destino novo", not turned["back"]
			and absf(float(turned["hours"]) - fposmod(14.0 - middle, 24.0)) < 0.01 and turned["seconds"] <= limit + 0.06)
	app.set_time_of_day("noite")
	day_night._process(1.0)
	day_night.advance_clock(3.0)
	_ride(day_night)
	_check("F8 no meio da troca: chega ao destino mais 3 h", is_equal_approx(day_night.current_hour(), 1.0))
	app.set_time_of_day("noite")
	day_night._process(limit)
	app.set_time_of_day("noite")
	_check("escolher de novo o mesmo modo não dá uma volta", not day_night.is_advancing())

	print("\n== o Ciclo ==")
	app.set_time_of_day("tarde")
	day_night._process(limit)
	app.set_time_of_day("ciclo")
	_check("começa na hora que está na tela", not day_night.is_advancing() and absf(day_night.current_hour() - 17.5) < 0.05)
	_check("a passagem leva no máximo 4 segundos", script.PASSAGE_MAX_SECONDS <= 4.0)
	_check("um dia dura 60 minutos", is_equal_approx(script.CYCLE_MINUTES, 60.0))
	for minutes: float in [5.0, 15.0, 60.0]:
		var start: float = day_night.current_hour()
		_pass_minutes(day_night, minutes)
		_check("%.0f min depois: %.0f h a mais" % [minutes, minutes * 0.4],
				_apart(day_night.current_hour(), start + minutes * 0.4) < 0.02)
	day_night._set_mode("ciclo", 18.0)
	day_night.update_now()
	var nights: Array[float] = []
	var listen := func(night: float) -> void: nights.append(night)
	day_night.night_changed.connect(listen)
	_pass_minutes(day_night, 0.5)
	var before: Vector3 = day_night.sun.rotation
	day_night._process(0.016)
	_check("a cada quadro anda só o sol; os avisos esperam o passo da luz",
			day_night.sun.rotation != before and nights.is_empty())
	day_night._tick()
	_check("   e o passo da luz avisa a cidade", nights.size() == 1)
	day_night.night_changed.disconnect(listen)
	var plain: float = day_night.current_hour()
	day_night.advance_clock(3.0)
	_ride(day_night)
	_check("o F8 soma 3 horas no Ciclo", _apart(day_night.current_hour(), plain + 3.0) < 0.05)
	var leaving: float = day_night.current_hour()
	app.set_time_of_day("dia")
	var out: Dictionary = _ride(day_night)
	_check("sair do Ciclo passa o tempo para a frente", not out["back"] and out["steps"] > 20
			and absf(float(out["hours"]) - fposmod(14.0 - leaving, 24.0)) < 0.05)

	var fresh: Node = script.new()
	fresh.environment = Environment.new()
	app.set_time_of_day("ciclo")
	root.add_child(fresh)
	_check("abrir o hub no Ciclo começa na hora do PC", _apart(fresh.current_hour(), fresh._pc_hour()) < 0.05)
	fresh.free()

	print("\n== o hub dormindo ==")
	var window: Node = root.get_node("HubWindow")
	_check("(o hub está acordado)", not window.is_sleeping)
	day_night.update_now()
	window.is_sleeping = true
	var asleep: Vector3 = day_night.sun.rotation
	_pass_minutes(day_night, 20.0)
	day_night._process(1.0)
	day_night._tick()
	_check("no Ciclo, a luz não anda", day_night.sun.rotation == asleep)
	window.is_sleeping = false
	var awake: float = day_night.current_hour()
	window.woke_up.emit()
	_check("ao acordar, a cidade já está na hora certa do Ciclo", not day_night.is_advancing()
			and _apart(awake, day_night.current_hour()) < 0.05
			and day_night.get_moment().sun_energy == day_night.get_cycle().sample(day_night.current_hour()).sun_energy)
	app.set_time_of_day("dia")
	day_night._process(limit)
	app.set_time_of_day("noite")
	day_night._process(1.0)
	var stopped: float = day_night.current_hour()
	window.is_sleeping = true
	for i in 5:
		await process_frame
	day_night._process(1.0)
	_check("a passagem que estava no meio também para", day_night.current_hour() == stopped and day_night.is_advancing())
	window.is_sleeping = false
	window.woke_up.emit()
	_check("   e ao acordar já está no destino", not day_night.is_advancing()
			and is_equal_approx(day_night.current_hour(), 22.0) and day_night.get_night() > 0.99)

	print("\n== com o menu aberto (a árvore pausada) ==")
	paused = true
	app.set_time_of_day("dia")
	var key := InputEventAction.new()
	key.action = "advance_time"
	key.pressed = true
	Input.parse_input_event(key)
	# Aqui é a espera de verdade: o que se prova é que o nó anda na pausa.
	await create_timer(limit + 0.5).timeout
	_check("a troca chega ao fim, e o F8 não responde", not day_night.is_advancing()
			and is_equal_approx(day_night.current_hour(), 14.0) and day_night.get_night() < 0.01)
	paused = false

	print("\n== valor desconhecido no config.cfg ==")
	app._config.set_value("video", "time_of_day", "meia-noite")
	_check("vira relogio", app.get_time_of_day() == "relogio")
	app._config.set_value("video", "time_of_day", "dia")
	app.set_time_of_day("qualquer")
	_check("e o menu não grava um modo que não existe", app.get_time_of_day() == "dia")


## O relógio da torre (28.6): marca a hora nos quatro lados, acende à noite e
## dispara hour_struck só quando o tempo passa sozinho.
func _check_tower_clock(app: Node, city: Node, day_night: Node, script: GDScript) -> void:
	print("\n== o relógio da torre (28.6) ==")
	var tower: Node3D = city.get_home_tower()
	var clock: Node3D = tower.get_clock() if tower != null else null
	_check("a torre tem o relógio de quatro lados", clock != null and clock.get_dial_count() == 4)
	if clock == null:
		return
	var strikes: Array[int] = []
	var on_strike := func(h: int) -> void: strikes.append(h)
	clock.hour_struck.connect(on_strike)

	# Hora exata nos 4 mostradores: 15:30 -> horas em 105° (entre 3 e 4), minutos em 180° (6).
	_set_hour(day_night, city, 15.5)
	var all_four_match := true
	for i: int in 4:
		var dial: Node3D = clock.get_node("Dial%d" % i)
		var h_rot: float = dial.get_node("HourHand").rotation.z
		var m_rot: float = dial.get_node("MinuteHand").rotation.z
		all_four_match = all_four_match and absf(rad_to_deg(-h_rot) - 105.0) < 0.5 \
				and absf(rad_to_deg(-m_rot) - 180.0) < 0.5
	_check("às 15:30 os quatro mostradores marcam 105° e 180°",
			absf(clock.get_hour_angle() - 105.0) < 0.5 and absf(clock.get_minute_angle() - 180.0) < 0.5 and all_four_match)
	_check("mudar a hora direto não dispara hora cheia", strikes.is_empty())

	# Brilho do mostrador: aceso à noite, discreto de dia.
	_set_hour(day_night, city, 13.0)
	var day_glow: float = clock.get_dial_glow()
	_set_hour(day_night, city, 23.0)
	var night_glow: float = clock.get_dial_glow()
	_check("à noite os quatro mostradores acendem (%.2f → %.2f)" % [day_glow, night_glow],
			night_glow > day_glow * 4.0 and night_glow > 1.0)

	# Passagem natural do tempo (Ciclo): cruzar 14h e cruzar 0h dispara uma vez cada.
	app.set_time_of_day("ciclo")
	day_night._set_mode("ciclo", 13.95)
	day_night.hour_offset = 0.0
	day_night.update_now()
	strikes.clear()
	_pass_minutes(day_night, 0.25)  # +0,10 h -> 14:03
	day_night._tick()
	_check("passar de 13:57 para 14:03 sozinho dispara hour_struck(14)", strikes == [14])
	_pass_minutes(day_night, 0.25)  # +0,10 h -> 14:09 (mesma hora)
	day_night._tick()
	_check("continuar dentro da mesma hora não repete o sinal", strikes == [14])

	day_night._set_mode("ciclo", 23.95)
	day_night.update_now()
	strikes.clear()
	_pass_minutes(day_night, 0.25)  # +0,10 h -> 00:03
	day_night._tick()
	_check("virar a meia-noite sozinho dispara hour_struck(0)", strikes == [0])

	# WeatherDirector fechando/abrindo o céu entre a virada da hora e o próximo _tick() não engole a badalada.
	day_night._set_mode("ciclo", 13.98)
	day_night.hour_offset = 0.0
	day_night.update_now()
	strikes.clear()
	_pass_minutes(day_night, 0.125)  # +0,05 h -> 14:03
	day_night.set_weather_overlay(0.25)
	var before_tick_empty := strikes.is_empty()
	day_night._tick()
	day_night.set_weather_overlay(0.0)
	_check("set_weather_overlay antes do _tick não engole hour_struck(14) (%s)" % [strikes],
			before_tick_empty and strikes == [14])

	# Com a árvore pausada (menu de pausa ou mapa grande aberto), não badala nem atrasa ao fechar.
	day_night._set_mode("ciclo", 14.98)
	day_night.hour_offset = 0.0
	day_night.update_now()
	strikes.clear()
	paused = true
	_pass_minutes(day_night, 0.125)  # +0,05 h -> 15:03 com menu aberto
	day_night._tick()
	paused = false
	_pass_minutes(day_night, 0.05)  # +0,02 h -> 15:04 logo após fechar o menu
	day_night._tick()
	_check("com a árvore pausada (menu/mapa aberto), não dispara hora cheia nem atrasado (%s)" % [strikes],
			strikes.is_empty())

	# O que NÃO pode disparar: menu (inclusive último quadro da passagem), F8, acordar e set_hour.
	strikes.clear()
	for mode: String in ["dia", "tarde", "noite", "dia"]:
		app.set_time_of_day(mode)
		_ride(day_night)
	_check("trocar a hora no menu (dia/tarde/noite) nunca dispara hora cheia (%s)" % [strikes], strikes.is_empty())

	day_night.advance_clock(3.0)
	_ride(day_night)
	_check("apertar F8 nunca dispara hora cheia (%s)" % [strikes], strikes.is_empty())

	app.set_time_of_day("ciclo")
	day_night._set_mode("ciclo", 15.9)
	day_night.hour_offset = 0.0
	day_night.update_now()
	var window: Node = root.get_node("HubWindow")
	window.is_sleeping = true
	_pass_minutes(day_night, 5.0)  # +2 h dormindo -> 17:54
	day_night._tick()
	window.is_sleeping = false
	window.woke_up.emit()
	day_night._tick()  # passo logo depois de acordar, ainda nas 17h
	_check("dormir e acordar horas depois não dispara hora cheia (%s)" % [strikes], strikes.is_empty())

	# Dormir e acordar num pulo curto (<= MAX_NATURAL_STEP) cruzando hora cheia também não dispara.
	day_night._set_mode("ciclo", 15.95)
	day_night.update_now()
	strikes.clear()
	window.is_sleeping = true
	_pass_minutes(day_night, 0.25)  # +0,10 h dormindo -> 16:03
	day_night._tick()
	window.is_sleeping = false
	window.woke_up.emit()
	day_night._tick()
	_check("dormir e acordar num pulo curto cruzando hora cheia não dispara (%s)" % [strikes], strikes.is_empty())

	clock.set_hour(19.0)
	_check("set_hour direto não dispara hora cheia", strikes.is_empty())

	# Abrir a cidade com um relógio novo na hora cheia exata (12:00) não dispara.
	var fresh_strikes: Array[int] = []
	day_night._set_mode("dia", 12.0)
	day_night.hour_offset = 12.0 - day_night._mode_hour()
	day_night.update_now()
	var fresh: Node3D = load("res://worlds/city/tower_clock.gd").new()
	fresh.setup(3.0, day_night)
	fresh.hour_struck.connect(func(h: int) -> void: fresh_strikes.append(h))
	city.add_child(fresh)
	_check("abrir a cidade com o relógio já na hora cheia não dispara", fresh_strikes.is_empty())
	fresh.queue_free()
	clock.hour_struck.disconnect(on_strike)
	day_night.hour_offset = 0.0
	app.set_time_of_day("noite")
	day_night._process(script.PASSAGE_MAX_SECONDS)


## No Ciclo, os avisos da noite e das janelas saem aos poucos (24.17), por uma
## fila só; em qualquer outra mudança de hora, todos recebem no mesmo quadro.
func _check_light_queue(app: Node, city: Node, script: GDScript) -> void:
	print("\n== o aviso da noite aos poucos, no Ciclo ==")
	var day_night: Node = city._day_night
	app.set_time_of_day("ciclo")
	day_night._set_mode("ciclo", 18.1)
	day_night.update_now()
	_check("a hora posta de uma vez avisa todos já", city._lights_queue.is_empty() and _all_told(city))
	var listeners: int = get_nodes_in_group("city_night").size() + 1
	_pass_minutes(day_night, 0.1)
	day_night._tick()
	_check("um passo do Ciclo põe os %d na fila (e o chão)" % listeners, city._lights_queue.size() == listeners
			and city.is_processing() and not _all_told(city))
	for i in 5:
		city._process(0.016)
	_check("24 por quadro", city._lights_queue.size() == listeners - 5 * city.LIGHTS_PER_FRAME)
	var next: int = city._lights_queue[0]
	var first_night: float = day_night.get_night()
	_pass_minutes(day_night, 0.1)
	day_night._tick()
	_check("um valor novo no meio não recomeça a fila: quem esperava segue na frente",
			day_night.get_night() > first_night and city._lights_queue[0] == next and city._lights_queue.size() == listeners)
	# Alguém sai da cidade antes da vez dele.
	var gone := Node3D.new()
	city.add_child(gone)
	city._lights_queue.push_front(gone.get_instance_id())
	gone.free()
	var turns: int = 0
	while not city._lights_queue.is_empty() and turns < 200:
		city._process(0.016)
		turns += 1
	_check("no fim todos têm o valor mais novo, o chão também (%d quadros)" % turns, _all_told(city)
			and is_equal_approx(CityDecor._ground_night, day_night.get_night()))
	_check("e o _process da cidade desliga", not city.is_processing())

	var ways: Dictionary[String, Callable] = {
		"o F8": func() -> void:
			day_night.advance_clock(3.0)
			day_night._process(0.016),
		"a troca da Hora": func() -> void:
			app.set_time_of_day("noite")
			day_night._process(0.016),
		"acordar do hub": func() -> void: root.get_node("HubWindow").woke_up.emit(),
		"abrir o menu": func() -> void:
			paused = true
			day_night._tick()
			paused = false,
	}
	for way: String in ways:
		app.set_time_of_day("ciclo")
		day_night._set_mode("ciclo", 18.1)
		day_night.hour_offset = 0.0
		day_night.update_now()
		_pass_minutes(day_night, 0.1)
		day_night._tick()
		city._process(0.016)
		var waiting: int = city._lights_queue.size()
		ways[way].call()
		_check("%s no meio da fila: todos recebem no mesmo quadro" % way, waiting > 0
				and city._lights_queue.is_empty() and _all_told(city) and not city.is_processing())
	app.set_time_of_day("dia")
	day_night._process(script.PASSAGE_MAX_SECONDS)


## Os postes, os prédios, as placas e as janelas estão na noite de agora?
func _all_told(city: Node) -> bool:
	var night: float = city._day_night.get_night()
	var seen: int = 0
	for node: Node in get_nodes_in_group("city_night"):
		if "_last_night" in node:
			seen += 1
			if not is_equal_approx(node._last_night, night):
				return false
		elif "_smooth_night" in node:
			seen += 1
			if not is_equal_approx(node._smooth_night, smoothstep(0.15, 0.85, night)):
				return false
	# (a cidade de teste é pequena: basta haver bastante gente conferida)
	return seen > 30 and _windows_are(city, city._day_night.get_windows())


## Anda a passagem até o fim, em passos de 0,05 s: quantas horas passaram, se
## alguma vez voltou atrás, e quanto tempo levou.
func _ride(day_night: Node) -> Dictionary:
	var trip := {"hours": 0.0, "back": false, "seconds": 0.0, "steps": 0}
	var last: float = day_night.current_hour()
	while day_night.is_advancing() and trip["steps"] < 1000:
		day_night._process(0.05)
		var step: float = fposmod(day_night.current_hour() - last, 24.0)
		trip["back"] = trip["back"] or step > 12.0
		trip["hours"] += step
		trip["seconds"] += 0.05
		trip["steps"] += 1
		last = day_night.current_hour()
	return trip


func _pass_minutes(day_night: Node, minutes: float) -> void:
	day_night._cycle_start_ms -= int(minutes * 60000.0)


## A distância entre duas horas, dando a volta nas 24.
func _apart(a: float, b: float) -> float:
	return absf(fposmod(a - b + 12.0, 24.0) - 12.0)


func _fog_snapshot(env: Environment) -> Array:
	return [env.fog_density, env.fog_light_color, env.fog_height, env.fog_height_density]


func _check_overlay(day_night: Node, label: String) -> void:
	var env: Environment = day_night.environment
	var observed: Array = _fog_snapshot(env)
	day_night.set_fog_overlay(0.0, 1.0, Color.WHITE, 0.0)
	_check(label, is_equal_approx(observed[0], env.fog_density * 1.6)
			and (observed[1] as Color).is_equal_approx(env.fog_light_color.lerp(
					day_night.tint_keeping_brightness(env.fog_light_color, Color(0.65, 0.72, 0.82)), 0.18))
			and is_equal_approx(observed[2], 4.8) and is_equal_approx(observed[3], 0.006))
	day_night.set_fog_overlay(0.6, 2.0, Color(0.65, 0.72, 0.82), 0.3, 8.0, 0.01)


## As janelas de todos os prédios (e da torre da casa) estão neste valor? A folga
## é a do aviso, que só sai quando o valor anda mais que 0,005.
func _windows_are(city: Node, want: float) -> bool:
	var count := 0
	for node: Node in get_nodes_in_group("city_windows"):
		if not city.is_ancestor_of(node):
			continue
		# O centro (28.5): os dois lotes de vidro e o CenterKit.set_day.
		if node.name == "Center":
			var center_script: GDScript = load("res://worlds/city/center/center.gd")
			var part_script: GDScript = load("res://worlds/city/center/center_part.gd")
			var evening := maxf(float(node.get("_night")), want * 0.8)
			var panes: Array = part_script.panes()
			if absf(float(panes[0].get_shader_parameter("glow")) - lerpf(center_script.LIT.x, center_script.LIT.y, evening)) > 0.03 \
					or absf(float(panes[1].get_shader_parameter("glow")) - lerpf(center_script.DIM.x, center_script.DIM.y, evening)) > 0.03 \
					or absf(CenterKit._day - (1.0 - evening)) > 0.02:
				return false
			count += 1
			continue
		# A torre do relógio (28.6): janelinhas do fuste com o mesmo brilho do centro.
		if node.name == "HomeTower":
			var tower_script: GDScript = load("res://worlds/city/home_tower.gd")
			var evening := maxf(float(node.get("_night")), want * 0.8)
			var expected: float = lerpf(tower_script.SHAFT_WINDOW_LIT.x, tower_script.SHAFT_WINDOW_LIT.y, evening)
			if absf(float(node.get_shaft_window_glow()) - expected) > 0.03:
				return false
			count += 1
			continue
		# A vila e as casas dela (26.5) não têm a parede do prédio: aqui vale o brilho de
		# verdade do vidro (das casas, das torres) e dos lampiões da rua.
		if "_windows" in node:
			if not _village_glows(node, want):
				return false
			count += 1
			continue
		var material: ShaderMaterial = node.get("_walls_material")
		if absf(float(material.get_shader_parameter("windows_on")) - want) > 0.006:
			return false
		count += 1
	return count > 1


## O brilho do vidro da vila (as torres e os lampiões da rua) ou de uma casa dela é o deste
## valor das janelas? A noite também conta: ela sozinha já acende o vidro. A folga é a do
## aviso (0,005), no lampião, que é o que mais muda.
func _village_glows(node: Node, want: float) -> bool:
	var house: GDScript = load("res://worlds/city/village/village_house.gd")
	var evening := maxf(float(node.get("_night")), want * 0.8)
	var window := lerpf(house.WINDOW_DAY, house.WINDOW_LIT, evening)
	var lamp := lerpf(house.LAMP_GLOW_DAY, house.LAMP_GLOW_NIGHT, evening)
	if not "_window_glass" in node:  # uma casa
		if node.game == null:
			window *= house.WINDOW_SCENERY
		if not node.is_lit():
			window = house.WINDOW_EMBER * evening  # apagada: só a brasa
		return absf(float(node._glass_material.get_shader_parameter("glow")) - window) < 0.03
	return absf(float(node._window_glass.get_shader_parameter("glow")) - window) < 0.03 \
			and absf(node._lamp_glass.emission_energy_multiplier - lamp) < 0.05


func _set_hour(day_night, city, hour: float) -> void:
	day_night.hour_offset += hour - day_night.current_hour()
	day_night.update_now()


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
