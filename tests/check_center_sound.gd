extends SceneTree
## Fase 28.12: os sons do centro — arquivos WAV (1ª parte) e ligação no mundo (2ª parte):
##   - água da fonte em loop no canal "Ambiente", audível na praça e silenciosa dentro de casa
##     (loft e cabana) e com o hub dormindo (voltando limpa ao acordar fora de casa);
##   - revoada dos pombos saindo do ponto de levantamento e arrulho baixo só de dia (silencia à noite);
##   - badalada da hora cheia uma vez no Ciclo e no Relógio, e nenhuma no menu, F8, volta de jogo,
##     dormir/acordar (curto ou longo), abertura na hora cheia ou árvore pausada;
##   - todos os AudioStreamPlayer3D no canal "Ambiente", seguindo volume e mudo do menu.

const CONFIG: String = "user://config.cfg"
const DIR: String = "res://assets/generated/"
## O formato dos sons do hub: WAV mono de 16 bits a 22050 Hz.
const RATE: int = 22050
## Duração aceita de cada som, em segundos (mínima, máxima).
const DURATIONS: Dictionary = {
	"fountain_loop": Vector2(6.0, 12.0),
	"pigeon_takeoff": Vector2(1.8, 3.5),
	"pigeon_coo_1": Vector2(0.8, 2.0),
	"pigeon_coo_2": Vector2(0.8, 2.0),
	"pigeon_coo_3": Vector2(0.8, 2.0),
	"tower_bell": Vector2(4.0, 6.0),
}
const LOOP: String = "fountain_loop"
const BALATRO: int = 2379780

var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_check_files()
	await _check_world()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(mini(failures, 1))


# --- 1ª parte: os arquivos .wav -----------------------------------------------

func _check_files() -> void:
	var all: Dictionary = {}
	for sound: String in DURATIONS:
		print("\n== %s ==" % sound)
		var samples := _read(sound)
		if samples.is_empty():
			continue
		all[sound] = samples
		var seconds: float = float(samples.size()) / RATE
		var span: Vector2 = DURATIONS[sound]
		_check("dura %.2f s (de %.1f a %.1f)" % [seconds, span.x, span.y], seconds >= span.x and seconds <= span.y)
		var peak := 0.0
		var at_peak := 0
		for value in samples:
			peak = maxf(peak, absf(value))
		for value in samples:
			if absf(value) >= peak - 0.00002:
				at_peak += 1
		var peak_db := linear_to_db(peak)
		_check("pico %.2f dBFS (abaixo de -3, acima de -6)" % peak_db, peak_db < -3.0 and peak_db > -6.0)
		_check("sem corte (%d amostras no pico)" % at_peak, at_peak <= 3)
		var loudest := _loudest(samples)
		_check("volume parecido com os do hub: o trecho mais forte a %.1f dB" % linear_to_db(loudest),
				linear_to_db(loudest) > -20.0 and linear_to_db(loudest) < -6.0)
		var stream := load(DIR + sound + ".wav") as AudioStreamWAV
		_check("a Godot carrega, mono a 22050 Hz", stream != null and not stream.stereo and stream.mix_rate == RATE
				and absf(stream.get_length() - seconds) < 0.01)
		if sound != LOOP:
			_check("começa e termina no silêncio", absf(samples[0]) < 0.01 and absf(samples[samples.size() - 1]) < 0.01)

	if all.has(LOOP):
		_check_drops(all[LOOP])
		_check_seam(all[LOOP])
	if all.has("tower_bell"):
		var bell: PackedFloat32Array = all["tower_bell"]
		var start := _rms(bell, 0, RATE / 2)
		var late := _rms(bell, int(3.5 * RATE), RATE / 2)
		var drop := linear_to_db(late) - linear_to_db(start)
		print("\n== a cauda da badalada ==")
		_check("aos 3,5-4 s ainda se ouve, e bem mais baixa (%.1f dB)" % drop, drop < -15.0 and drop > -40.0)
	if all.size() == DURATIONS.size():
		_check("os três arrulhos são diferentes", all["pigeon_coo_1"] != all["pigeon_coo_2"]
				and all["pigeon_coo_2"] != all["pigeon_coo_3"] and all["pigeon_coo_1"] != all["pigeon_coo_3"])


## Água é feita de gotas, e não de um ruído liso (que soa como rádio fora do
## ar, mesmo com o volume certo). Duas contas que não mudam com o volume: a
## curtose das amostras (um chiado liso dá perto de 3; picos soltos, muito mais)
## e quanto o volume de quatro faixas muda de um trecho de 20 ms para outro (no
## chiado, pouco mais de 1 dB).
func _check_drops(samples: PackedFloat32Array) -> void:
	print("\n== a água é de gotas ==")
	var square := 0.0
	var fourth := 0.0
	for value in samples:
		square += value * value
		fourth += value * value * value * value
	var kurtosis := (fourth / samples.size()) / pow(square / samples.size(), 2.0)
	_check("curtose %.1f (o chiado liso fica perto de 3)" % kurtosis, kurtosis > 6.0)
	var total := 0.0
	for tone: float in [600.0, 1200.0, 2400.0, 3800.0]:
		total += _spread(samples, tone)
	var spread := total / 4.0
	_check("o espectro muda de 20 em 20 ms: %.1f dB (o chiado liso, 1,3)" % spread, spread > 3.5)


## O desvio, em dB, do volume de uma faixa (em volta de "tone") entre trechos de 20 ms.
func _spread(samples: PackedFloat32Array, tone: float) -> float:
	var omega := TAU * tone / RATE
	var alpha := sin(omega) / 6.0
	var b0 := alpha / (1.0 + alpha)
	var a1 := -2.0 * cos(omega) / (1.0 + alpha)
	var a2 := (1.0 - alpha) / (1.0 + alpha)
	var piece := RATE / 50
	var levels := PackedFloat32Array()
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var energy := 0.0
	for i in samples.size():
		var x := samples[i]
		var y := b0 * (x - x2) - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		energy += y * y
		if (i + 1) % piece == 0:
			levels.append(10.0 * log(energy / piece + 1e-12) / log(10.0))
			energy = 0.0
	var mean := 0.0
	for level in levels:
		mean += level / levels.size()
	var variance := 0.0
	for level in levels:
		variance += (level - mean) * (level - mean) / levels.size()
	return sqrt(variance)


## O laço: do fim para o começo não pode haver degrau (estalo) nem buraco.
func _check_seam(samples: PackedFloat32Array) -> void:
	print("\n== a emenda do laço da água ==")
	var count := samples.size()
	var steps := PackedFloat32Array()
	steps.resize(count - 1)
	for i in count - 1:
		steps[i] = absf(samples[i + 1] - samples[i])
	steps.sort()
	var usual: float = steps[int(steps.size() * 0.99)]
	var seam := absf(samples[0] - samples[count - 1])
	_check("o passo na emenda (%.3f) é um passo comum do som (99%% até %.3f)" % [seam, usual], seam <= usual)
	# Trechos de 10 ms: o das duas pontas da emenda soa como os do resto.
	var piece := RATE / 100
	var levels := PackedFloat32Array()
	for first in range(0, count - piece + 1, piece):
		levels.append(_rms(samples, first, piece))
	levels.sort()
	var quietest: float = levels[int(levels.size() * 0.01)]
	var loudest: float = levels[int(levels.size() * 0.99)]
	for side: Array in [["o fim", count - piece], ["o começo", 0]]:
		var level := _rms(samples, side[1], piece)
		_check("%s do laço tem um volume comum do som (%.4f, de %.4f a %.4f)" % [side[0], level, quietest, loudest],
				level >= quietest and level <= loudest)


# --- 2ª parte: os sons ligados na praça, nos pombos e na torre ----------------

func _check_world() -> void:
	var saved_cfg := FileAccess.get_file_as_bytes(CONFIG)
	load("res://tests/quiet_friends.gd").install(root)
	var app := root.get_node("AppConfig")
	var old_theme: String = app.get_home_theme()
	var old_time: String = app.get_time_of_day()
	var old_ambience: float = app.get_volume("Ambiente")
	app.set_home_theme("")

	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	for i in 6:
		await physics_frame

	var fountain: Node3D = city.get_node_or_null("Center/Fountain")
	var tower: Node3D = city.get_home_tower()
	var clock: Node3D = tower.get_clock() if tower != null else null
	var city_flocks: Array[Node] = city.find_children("*", "PigeonFlock", true, false)
	var flock_info := await _mount_test_flock(city)
	var flock: Node3D = flock_info["flock"]
	var owns_flock: bool = flock_info["owned"]

	_check("fonte, relógio da torre e bando de pombos prontos",
			fountain != null and clock != null and flock != null)
	if fountain != null and clock != null and flock != null:
		_check_bus_and_volume(app, fountain, tower, clock, flock, city_flocks)
		await _check_bell_chimes(app, city, clock)
		await _check_indoors_and_sleep(app, city, fountain, clock, flock, city_flocks)
		await _check_pigeon_sounds(city, flock)

	if owns_flock and is_instance_valid(flock):
		flock.free()
	city.free()
	await process_frame

	# Devolve as opções em memória e o config.cfg exato da bateria.
	var window := root.get_node("HubWindow")
	if window.is_sleeping:
		window.wake()
	paused = false
	app.set_volume("Ambiente", old_ambience, false)
	app.set_home_theme(old_theme)
	app.set_time_of_day(old_time)
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	if file != null:
		file.store_buffer(saved_cfg)
		file.close()
	app._config.load(CONFIG)
	app.apply_volumes()


## Monta um bando controlado com as medidas da praça para testar revoada e arrulho sem depender
## de a 28.11 já estar integrada (e confere também qualquer bando já presente na cidade).
func _mount_test_flock(city: Node) -> Dictionary:
	var places := PackedVector3Array()
	for i: int in 3:
		places.append(Vector3(0.0, 0.045, 8.0).rotated(Vector3.UP, TAU * i / 3.0))
	var ledges: Array[Transform3D] = []
	for i: int in 4:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 0.3) / 4.0)
		ledges.append(Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.z)), out * 15.5 + Vector3.UP * (4.8 + i * 0.5)))
	var benches: Array[Transform3D] = []
	var center: Node = city.get_node_or_null("Center")
	if center != null and center.has_method("get_plan"):
		for piece in center.get_plan().benches:
			benches.append(piece.place)
	var is_free := func(spot: Vector3) -> bool:
		var away := Vector2(spot.x, spot.z).length()
		if away < 3.3 or away > 14.8:
			return false
		for bench: Transform3D in benches:
			var local := bench.affine_inverse() * spot
			if absf(local.x) < 1.1 and absf(local.z) < 0.55:
				return false
		return true
	var flock: Node3D = load("res://components/critters/pigeon_flock.gd").new()
	flock.name = "TestPigeonFlock"
	flock.setup(places, ledges, is_free)
	flock.rng.seed = 2812
	flock.process_mode = Node.PROCESS_MODE_DISABLED
	city.add_child(flock)
	await process_frame
	flock.set_process(false)
	flock.process_mode = Node.PROCESS_MODE_INHERIT
	return {"flock": flock, "owned": true}


func _check_bus_and_volume(app: Node, fountain: Node3D, tower: Node3D, clock: Node3D,
		flock: Node3D, city_flocks: Array[Node]) -> void:
	print("\n== canal Ambiente, distâncias 3D e volume do menu ==")
	var water: AudioStreamPlayer3D = fountain.get_water_sound()
	var bell: AudioStreamPlayer3D = clock.get_bell_sound()
	var takeoff: AudioStreamPlayer3D = flock.get_takeoff_sound()
	var coo: AudioStreamPlayer3D = flock.get_coo_sound()
	var players: Array[AudioStreamPlayer3D] = [water, bell, takeoff, coo]
	for extra: Node in city_flocks:
		if extra.has_method("get_takeoff_sound"):
			players.append(extra.get_takeoff_sound())
			players.append(extra.get_coo_sound())

	var amb_bus := AudioServer.get_bus_index(&"Ambiente")
	var all_on_amb := players.all(func(p: AudioStreamPlayer3D) -> bool: return p != null and p.is_inside_tree() and p.bus == &"Ambiente" and AudioServer.get_bus_index(p.bus) == amb_bus)
	_check("todos os AudioStreamPlayer3D existem e usam o canal Ambiente",
			amb_bus > 0 and all_on_amb)

	_check("fonte: fountain_loop em repetição a -6 dB, alcance curto na praça (18 m) e na boca da fonte",
			water != null and _is_looping_wav(water.stream) and water.playing
			and is_equal_approx(water.volume_db, -6.0) and is_equal_approx(water.unit_size, 3.0)
			and water.max_distance > 10.0 and water.max_distance <= 22.0
			and absf(water.global_position.y - fountain.NOZZLE) < 0.05
			and Vector2(water.global_position.x, water.global_position.z).length() < 0.1)

	_check("pombos: revoada (-8 dB, 30 m) e arrulho baixo (-16 dB, 14 m) com queda 3D",
			takeoff != null and takeoff.stream != null
			and takeoff.stream.resource_path == DIR + "pigeon_takeoff.wav"
			and is_equal_approx(takeoff.volume_db, -8.0) and is_equal_approx(takeoff.unit_size, 6.0)
			and takeoff.max_distance > 0.0 and is_equal_approx(takeoff.max_distance, 30.0)
			and coo != null and coo.stream != null
			and coo.stream.resource_path.begins_with(DIR + "pigeon_coo_")
			and is_equal_approx(coo.volume_db, -16.0) and is_equal_approx(coo.unit_size, 3.0)
			and coo.max_distance > 0.0 and is_equal_approx(coo.max_distance, 14.0))

	var expected_bell_y: float = tower.global_position.y + tower.CLOCK_HEIGHT
	_check("sino: tower_bell (-10 dB, 90 m) na altura do relógio da torre (%.1f m)" % expected_bell_y,
			bell != null and bell.stream != null
			and bell.stream.resource_path == DIR + "tower_bell.wav"
			and is_equal_approx(bell.volume_db, -10.0) and is_equal_approx(bell.unit_size, 20.0)
			and bell.max_distance >= 60.0 and is_equal_approx(bell.max_distance, 90.0)
			and absf(bell.global_position.y - expected_bell_y) < 0.05
			and Vector2(bell.global_position.x - tower.global_position.x,
					bell.global_position.z - tower.global_position.z).length() < 0.2)

	var old_vol: float = app.get_volume("Ambiente")
	app.set_volume("Ambiente", 0.25, false)
	var quarter_ok := not AudioServer.is_bus_mute(amb_bus) \
			and absf(AudioServer.get_bus_volume_db(amb_bus) - linear_to_db(0.25)) < 0.1
	app.set_volume("Ambiente", 0.0, false)
	var mute_ok := AudioServer.is_bus_mute(amb_bus)
	app.set_volume("Ambiente", old_vol, false)
	var restored_ok := AudioServer.is_bus_mute(amb_bus) == (old_vol <= 0.0) \
			and absf(AudioServer.get_bus_volume_db(amb_bus) - linear_to_db(maxf(old_vol, 0.0001))) < 0.1
	_check("volume e mudo do canal Ambiente no menu aplicam na hora a todos os quatro sons",
			quarter_ok and mute_ok and restored_ok)


func _check_bell_chimes(app: Node, city: Node, clock: Node3D) -> void:
	print("\n== badalada da hora cheia ==")
	var day_night: Node = city._day_night
	var dn_script: GDScript = load("res://worlds/city/day_night.gd")
	var bell: AudioStreamPlayer3D = clock.get_bell_sound()
	# Pausa o Timer de parede do DayNight enquanto este bloco dirige _tick() na mão:
	# evita que a carga de 6 pistas cruze uma hora cheia no relógio real entre dois awaits.
	var old_dn_timer_paused: bool = day_night._timer.paused
	day_night._timer.paused = true

	# 1. Ciclo de 1 hora: 13:57 -> 14:03 toca exatamente 1 vez, e 14:09 não repete.
	app.set_time_of_day("ciclo")
	day_night._set_mode("ciclo", 13.95)
	day_night.hour_offset = 0.0
	day_night.update_now()
	bell.stop()
	var before: int = clock.get_bell_ring_count()
	_pass_minutes(day_night, 0.25)  # +0,10 h -> 14:03
	day_night._tick()
	_check("Ciclo: cruzar 14h sozinho toca tower_bell exatamente 1 vez",
			clock.get_bell_ring_count() - before == 1 and bell.playing
			and bell.stream.resource_path == DIR + "tower_bell.wav"
			and is_equal_approx(bell.pitch_scale, 1.0))
	_pass_minutes(day_night, 0.25)  # +0,10 h -> 14:09
	day_night._tick()
	_check("Ciclo: seguir dentro da mesma hora não repete a badalada",
			clock.get_bell_ring_count() - before == 1)

	# Virada da meia-noite no Ciclo.
	bell.stop()
	day_night._set_mode("ciclo", 23.95)
	day_night.hour_offset = 0.0
	day_night.update_now()
	before = clock.get_bell_ring_count()
	_pass_minutes(day_night, 0.25)  # -> 00:03
	day_night._tick()
	_check("Ciclo: cruzar a meia-noite toca exatamente 1 vez",
			clock.get_bell_ring_count() - before == 1 and bell.playing)

	# 2. Relógio de verdade ("relogio" no DayNight): avanço natural sobre a hora cheia toca 1 vez.
	bell.stop()
	app.set_time_of_day("relogio")
	_ride(day_night)
	day_night.hour_offset = fposmod(10.97 - day_night._pc_hour(), 24.0)
	day_night.update_now()
	before = clock.get_bell_ring_count()
	day_night.hour_offset = fposmod(day_night.hour_offset + 0.05, 24.0)  # -> 11:01.2 sem _advancing
	day_night._tick()
	var pc_rang_once: bool = clock.get_bell_ring_count() - before == 1 and bell.playing
	day_night.hour_offset = fposmod(day_night.hour_offset + 0.05, 24.0)  # -> 11:04.2 (mesma hora)
	day_night._tick()
	_check("Relógio de verdade: cruzar 11h toca exatamente 1 vez e não repete",
			pc_rang_once and clock.get_bell_ring_count() - before == 1)

	# 3. Mudar a hora no menu (dia / tarde / noite): 0 badaladas.
	bell.stop()
	before = clock.get_bell_ring_count()
	for mode: String in ["dia", "tarde", "noite", "dia"]:
		app.set_time_of_day(mode)
		_ride(day_night)
	_check("mudar a hora no menu (dia/tarde/noite) não toca nenhuma badalada",
			clock.get_bell_ring_count() == before and not bell.playing)

	# 4. Apertar F8: 0 badaladas.
	bell.stop()
	before = clock.get_bell_ring_count()
	var f8 := InputEventAction.new()
	f8.action = "advance_time"
	f8.pressed = true
	Input.parse_input_event(f8)
	await process_frame
	_ride(day_night)
	day_night.advance_clock(3.0)
	_ride(day_night)
	_check("apertar F8 não toca nenhuma badalada",
			clock.get_bell_ring_count() == before and not bell.playing)

	# 5. Árvore pausada (menu/mapa aberto): 0 badaladas, nem atrasada ao despausar.
	bell.stop()
	app.set_time_of_day("ciclo")
	day_night._set_mode("ciclo", 14.98)
	day_night.hour_offset = 0.0
	day_night.update_now()
	before = clock.get_bell_ring_count()
	paused = true
	_pass_minutes(day_night, 0.125)  # -> 15:03 pausado
	day_night._tick()
	paused = false
	_pass_minutes(day_night, 0.05)  # -> 15:04 após fechar menu
	day_night._tick()
	_check("com a árvore pausada (menu/mapa), não toca nem atrasa",
			clock.get_bell_ring_count() == before and not bell.playing)

	# 6. Dormir/acordar o hub (pulo curto <= 0,5 h e pulo longo > 0,5 h): 0 badaladas.
	var window := root.get_node("HubWindow")
	for minutes: float in [0.25, 5.0]:
		bell.stop()
		day_night._set_mode("ciclo", 15.95)
		day_night.hour_offset = 0.0
		day_night.update_now()
		before = clock.get_bell_ring_count()
		window.sleep(false)
		_pass_minutes(day_night, minutes)
		day_night._tick()
		window.wake()
		day_night._tick()
		_check("dormir e acordar (%s) cruzando hora cheia não toca badalada" % ("curto" if minutes < 1.0 else "longo"),
				clock.get_bell_ring_count() == before and not bell.playing)

	# 7. Voltar de um jogo pelo GameLauncher cruzando hora cheia: 0 badaladas.
	var launcher := root.get_node("GameLauncher")
	var old_reader: Callable = launcher.state_reader
	var old_opener: Callable = launcher.url_opener
	var old_timer_paused: bool = launcher._poll_timer.paused
	var fake_steam := {"running": 0}
	var poll_launcher := func() -> void:
		while launcher._poll_task != -1:
			await process_frame
		launcher._poll()
		while launcher._poll_task != -1:
			await process_frame
	launcher._poll_timer.paused = true
	launcher.state_reader = func(_app_id: int, _check: bool) -> Dictionary:
		var current: int = int(fake_steam["running"])
		return {"steam_running": true, "running_app_id": current, "app_running": current == BALATRO, "app_updating": false}
	launcher.url_opener = func(_url: String) -> int: return OK
	launcher._last_seen_running = 0
	var building: Node = city.find_child("Building_%d" % BALATRO, true, false)
	var portal: Node = building.get_node("GamePortal") if building != null else null
	day_night._set_mode("ciclo", 16.95)
	day_night.hour_offset = 0.0
	day_night.update_now()
	bell.stop()
	before = clock.get_bell_ring_count()
	launcher.launch(BALATRO, portal)
	fake_steam["running"] = BALATRO
	await poll_launcher.call()
	launcher._running_since_ms -= 60000
	day_night._cycle_start_ms = Time.get_ticks_msec()
	_pass_minutes(day_night, 0.25)  # cruza 17:00 com o jogo aberto
	day_night._tick()
	fake_steam["running"] = 0
	await poll_launcher.call()
	day_night._tick()
	await process_frame
	_check("voltar de um jogo cruzando hora cheia não toca badalada",
			portal != null and launcher.state == 0 and not window.is_sleeping
			and clock.get_bell_ring_count() == before and not bell.playing)
	launcher.state_reader = old_reader
	launcher.url_opener = old_opener
	launcher._poll_timer.paused = old_timer_paused

	# 8. Abrir a cidade já na hora cheia exata (12:00): 0 badaladas.
	day_night._set_mode("dia", 12.0)
	day_night.hour_offset = 12.0 - day_night._mode_hour()
	day_night.update_now()
	var fresh: Node3D = load("res://worlds/city/tower_clock.gd").new()
	fresh.setup(3.0, day_night)
	city.add_child(fresh)
	await process_frame
	_check("abrir a cidade com o relógio na hora cheia (12:00) não toca badalada",
			fresh.get_bell_ring_count() == 0 and not fresh.get_bell_sound().playing)
	fresh.free()

	# Deixa de dia limpo para os próximos testes e devolve o Timer do DayNight.
	day_night.hour_offset = 0.0
	app.set_time_of_day("dia")
	day_night._process(dn_script.PASSAGE_MAX_SECONDS)
	day_night._timer.paused = old_dn_timer_paused


func _check_indoors_and_sleep(app: Node, city: Node, fountain: Node3D, clock: Node3D,
		flock: Node3D, city_flocks: Array[Node]) -> void:
	print("\n== dentro de casa (loft e cabana) e hub dormindo ==")
	var player: Node3D = city.get_node("Player")
	var home: Node3D = city.get_home()
	var window := root.get_node("HubWindow")
	var water: AudioStreamPlayer3D = fountain.get_water_sound()
	var bell: AudioStreamPlayer3D = clock.get_bell_sound()
	var takeoff: AudioStreamPlayer3D = flock.get_takeoff_sound()
	var coo: AudioStreamPlayer3D = flock.get_coo_sound()

	# Na praça, fora de casa: a fonte toca limpa e sem abafado.
	app.set_home_theme("")
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 8.0)))
	player.set_indoors(false)
	for i in 4:
		await physics_frame
	await _wait_process()
	_check("na praça, fora de casa: a fonte toca sem abafado",
			not player.is_indoors() and water.playing and not water.stream_paused and not _ambience_muffled())

	# Dentro do loft (sala a 30 m na torre): a fonte para, o alcance (18 m) não chega à sala e o Ambiente abafa.
	player.teleport_to(home.get_spawn_transform())
	player.set_indoors(true)
	for i in 4:
		await physics_frame
	await _wait_process()
	var loft_dist: float = player.global_position.distance_to(water.global_position)
	_check("dentro do loft (%.1f m): a fonte não toca, fica além do alcance (%.0f m) e o Ambiente abafa" % [loft_dist, water.max_distance],
			city.is_home_in_tower() and player.is_indoors() and not water.playing
			and water.max_distance > 0.0 and loft_dist > water.max_distance and _ambience_muffled())

	# Dormir e acordar ainda dentro do loft: a fonte continua muda lá dentro.
	window.sleep(false)
	window.wake()
	await _wait_process()
	_check("acordar o hub dentro do loft mantém a fonte silenciosa",
			player.is_indoors() and not water.playing)

	# Dentro da cabana (na montanha): a fonte também não se ouve.
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 8.0)))
	player.set_indoors(false)
	await _wait_process()
	app.set_home_theme("cabana")
	for i in 4:
		await physics_frame
	player.teleport_to(home.get_spawn_transform())
	player.set_indoors(true)
	for i in 4:
		await physics_frame
	await _wait_process()
	var cabin_dist: float = player.global_position.distance_to(water.global_position)
	_check("dentro da cabana (%.1f m): a fonte não toca, fica além do alcance e o Ambiente abafa" % cabin_dist,
			not city.is_home_in_tower() and player.is_indoors() and not water.playing
			and water.max_distance > 0.0 and cabin_dist > water.max_distance and _ambience_muffled())

	# Volta para a praça (fora de casa): a fonte volta a tocar.
	app.set_home_theme("")
	for i in 4:
		await physics_frame
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 8.0)))
	player.set_indoors(false)
	for i in 4:
		await physics_frame
	await _wait_process()
	_check("ao sair de casa para a praça, a fonte volta a tocar",
			not player.is_indoors() and water.playing and not water.stream_paused)

	# Com o hub dormindo (HubWindow.sleep): todos os sons param e nenhum dispara.
	flock.set_night(0.0)
	bell.play()
	takeoff.play()
	coo.play()
	_check("(os 4 sons estavam tocando antes de dormir)",
			water.playing and bell.playing and takeoff.playing and coo.playing)
	window.sleep(false)
	var extra_silent := city_flocks.all(func(f: Node) -> bool: return not f.get_takeoff_sound().playing and not f.get_coo_sound().playing)
	_check("HubWindow.sleep: fonte, sino, revoada e arrulho param na hora",
			window.is_sleeping and not water.playing and not water.has_stream_playback()
			and not bell.playing and not bell.has_stream_playback()
			and not takeoff.playing and not takeoff.has_stream_playback()
			and not coo.playing and not coo.has_stream_playback() and extra_silent)
	clock.hour_struck.emit(12)
	flock.took_off.emit(Vector3(2.0, 0.05, 6.0))
	flock.cooed.emit(Vector3(2.0, 0.05, 6.0))
	_check("com o hub dormindo, nenhum evento dispara som",
			not water.playing and not bell.playing and not takeoff.playing and not coo.playing)

	# Acordar fora de casa: a fonte volta limpa, e os sons avulsos continuam quietos.
	window.wake()
	await _wait_process()
	_check("ao acordar fora de casa, a fonte volta limpa e sem disparar sons avulsos",
			not window.is_sleeping and water.playing and not water.stream_paused
			and not bell.playing and not takeoff.playing and not coo.playing)

	# Flag direta HubWindow.is_sleeping = true (como em testes unitários sem pause): também silencia tudo.
	window.is_sleeping = true
	await _wait_process()
	clock.hour_struck.emit(15)
	flock.took_off.emit(Vector3.ZERO)
	flock.cooed.emit(Vector3.ZERO)
	var direct_silent := not water.playing and not bell.playing and not takeoff.playing and not coo.playing
	window.is_sleeping = false
	window.woke_up.emit()
	await _wait_process()
	_check("HubWindow.is_sleeping = true direto também silencia tudo e a fonte volta no woke_up",
			direct_silent and water.playing and not water.stream_paused)


func _check_pigeon_sounds(city: Node, flock: Node3D) -> void:
	print("\n== pombos: revoada e arrulho só de dia ==")
	var player: Node3D = city.get_node("Player")
	var takeoff: AudioStreamPlayer3D = flock.get_takeoff_sound()
	var coo: AudioStreamPlayer3D = flock.get_coo_sound()

	# Posiciona o jogador perto e assenta o bando de dia.
	player.set_indoors(false)
	player.global_position = Vector3(0.0, 0.1, -13.0)
	flock.set_night(0.0)
	flock._look()
	flock._settle()
	flock.set_process(false)
	takeoff.stop()
	coo.stop()

	# 1. Revoada: correr a menos de 4 m levanta o bando e toca pigeon_takeoff.wav no ponto exato.
	var took_spots: Array[Vector3] = []
	var on_took := func(at: Vector3) -> void: took_spots.append(at)
	flock.took_off.connect(on_took)
	var target: Vector3 = flock._here
	var start_pos := target + Vector3(-6.0, 0.0, 0.0)
	player.global_position = start_pos
	flock.advance(1.0 / 60.0)
	for step: int in 120:
		player.global_position = start_pos + Vector3((step + 1) * 6.5 / 60.0, 0.0, 0.0)
		flock.advance(1.0 / 60.0)
		if not took_spots.is_empty():
			break
	flock.set_process(false)
	flock.took_off.disconnect(on_took)
	_check("revoada toca pigeon_takeoff.wav no ponto 3D de levantamento",
			took_spots.size() == 1 and takeoff.playing
			and takeoff.stream.resource_path == DIR + "pigeon_takeoff.wav"
			and takeoff.global_position.is_equal_approx(took_spots[0])
			and takeoff.pitch_scale >= 0.95 and takeoff.pitch_scale <= 1.05)
	takeoff.stop()

	# 2. Arrulho de dia: raro, baixo, alternando entre pigeon_coo_1..3.wav no ponto do pombo.
	player.global_position = Vector3(0.0, 0.1, -13.0)
	flock.set_night(0.0)
	flock._settle()
	flock.set_process(false)
	coo.stop()
	var coo_events: Array[Dictionary] = []
	var seen_files: Dictionary = {}
	var repeated_back_to_back := false
	var last_path := ""
	var on_coo := func(at: Vector3) -> void:
		var path := coo.stream.resource_path if coo.stream != null else ""
		if not last_path.is_empty() and path == last_path:
			repeated_back_to_back = true
		last_path = path
		seen_files[path] = true
		coo_events.append({
			"playing": coo.playing,
			"at_ok": coo.global_position.is_equal_approx(at),
			"pitch_ok": coo.pitch_scale >= 0.93 and coo.pitch_scale <= 1.07,
			"path_ok": path in [DIR + "pigeon_coo_1.wav", DIR + "pigeon_coo_2.wav", DIR + "pigeon_coo_3.wav"],
		})
	flock.cooed.connect(on_coo)
	for i: int in 120 * 30:
		flock.advance(1.0 / 30.0)
	flock.set_process(false)
	flock.cooed.disconnect(on_coo)
	var all_coos_ok := coo_events.all(func(e: Dictionary) -> bool: return bool(e["playing"]) and bool(e["at_ok"]) and bool(e["pitch_ok"]) and bool(e["path_ok"]))
	_check("de dia, o arrulho toca raro (%d em 2 min), no ponto do pombo e alternando os 3 arquivos" % coo_events.size(),
			coo_events.size() >= 4 and coo_events.size() <= 16
			and seen_files.size() >= 2 and not repeated_back_to_back and all_coos_ok)

	# 3. Anoitecer silencia arrulho em andamento e nunca toca à noite.
	flock.set_night(0.0)
	flock.cooed.emit(Vector3(1.0, 0.045, 7.0))
	var was_cooing := coo.playing
	flock.set_night(1.0)
	var silenced_on_night := was_cooing and not coo.playing
	var night_played := false
	for i: int in 90 * 30:
		flock.advance(1.0 / 30.0)
		if coo.playing:
			night_played = true
	flock.set_process(false)
	flock.cooed.emit(Vector3(1.0, 0.045, 7.0))
	if coo.playing:
		night_played = true
	flock.set_night(0.5)  # entardecer (noite > 0) também não arrulha
	flock.cooed.emit(Vector3(1.0, 0.045, 7.0))
	if coo.playing:
		night_played = true
	_check("ao anoitecer, o arrulho silencia na hora e nunca toca à noite",
			silenced_on_night and not night_played)


# --- Ajudantes ----------------------------------------------------------------

## Garante ao menos um ciclo completo de _process() na árvore (o sinal process_frame dispara
## antes do _process dos nós; sob 6 pistas vários physics_frame podem rodar num único quadro).
func _wait_process() -> void:
	await process_frame
	await process_frame


func _ambience_muffled() -> bool:
	var bus := AudioServer.get_bus_index(&"Ambiente")
	if bus < 0:
		return false
	var has_lp := false
	var has_amp := false
	for i in AudioServer.get_bus_effect_count(bus):
		var effect := AudioServer.get_bus_effect(bus, i)
		if effect is AudioEffectLowPassFilter and AudioServer.is_bus_effect_enabled(bus, i):
			has_lp = true
		elif effect is AudioEffectAmplify and AudioServer.is_bus_effect_enabled(bus, i):
			has_amp = true
	return has_lp and has_amp


func _is_looping_wav(stream: AudioStream) -> bool:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		return wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav.loop_end > 0
	return false


func _pass_minutes(day_night: Node, minutes: float) -> void:
	day_night._cycle_start_ms -= int(minutes * 60000.0)


func _ride(day_night: Node) -> void:
	var steps := 0
	while day_night.is_advancing() and steps < 1000:
		day_night._process(0.05)
		steps += 1


## As amostras de -1 a 1, lidas do arquivo. Vazio se o formato não é o do hub.
func _read(sound: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var bytes := FileAccess.get_file_as_bytes(DIR + sound + ".wav")
	var ok := bytes.size() > 44 and bytes.slice(0, 4).get_string_from_ascii() == "RIFF" \
			and bytes.slice(36, 40).get_string_from_ascii() == "data" \
			and bytes.decode_u16(20) == 1 and bytes.decode_u16(22) == 1 \
			and bytes.decode_u32(24) == RATE and bytes.decode_u16(34) == 16
	_check("o arquivo existe, no formato dos sons do hub (PCM mono, 16 bits, 22050 Hz)", ok)
	if not ok:
		return out
	out.resize((bytes.size() - 44) / 2)
	for i in out.size():
		out[i] = bytes.decode_s16(44 + i * 2) / 32768.0
	return out


func _rms(samples: PackedFloat32Array, first: int, length: int) -> float:
	var total := 0.0
	for i in range(first, first + length):
		total += samples[i] * samples[i]
	return sqrt(total / length)


## O volume do trecho de 50 ms mais forte.
func _loudest(samples: PackedFloat32Array) -> float:
	var piece := RATE / 20
	var best := 0.0
	for first in range(0, samples.size() - piece + 1, piece):
		best = maxf(best, _rms(samples, first, piece))
	return best


func _check(what: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", what])
	if not ok:
		failures += 1
