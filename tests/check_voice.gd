extends SceneTree
## Teste da voz no encontro (Fase 21.8), SEM microfone: o som é gerado aqui e
## os pacotes são de teste. Nada é gravado e nada é impresso além dos [ok].
##
## Confere:
##   - o protocolo: VOICE e PEER_VOICE vão e voltam; pacote grande, quadro fora
##     da faixa, bytes de outro tipo e id estranho viram {}; a versão é a 2;
##   - a captura: som gerado vira pacotes numerados; o silêncio não manda nada
##     (depois do "segura" de 0,5 s); fechada, não sai nada;
##   - o alto-falante: decodifica, reordena, conta o atrasado, inventa o perdido,
##     corta o excesso da fila e para ao sair da árvore; o volume cai com a
##     distância (no mixer, quando ele toca; senão, pelos números do tocador);
##   - o Voice com sessões em 127.0.0.1: o microfone começa fechado, só abre com
##     encontro, o mudo corta o envio, quem convida repassa a voz de uma visita à
##     outra e não a devolve a quem mandou, e o microfone fecha quando o encontro
##     acaba; o HUD mostra o aviso enquanto ele está aberto;
##   - as defesas: pacote grande, quadro fora da faixa, bytes de outro tipo e a
##     própria voz de volta valem falta; mais de 60 por segundo são jogados fora;
##   - um hub da versão 1 (com dois canais) é recusado pela versão;
##   - só autoload/voice/ cita as classes do TwoVoIP, e a voz não grava nada;
##   - o volume salvo fora da faixa volta ao padrão;
##   - a força da voz (Fase 25.6): a do alto-falante segue o que se ouve (e não o que
##     chegou), dá 0 no silêncio, com a fila vazia e no stop(); a do microfone dá 0
##     fechado, zera ao fechar e mexe só a boca do seu corpo inteiro.

const Session := preload("res://autoload/meeting/meeting_session.gd")
const Protocol := preload("res://autoload/meeting/meeting_protocol.gd")
const TransportEnet := preload("res://autoload/meeting/meeting_transport_enet.gd")
const Capture := preload("res://autoload/voice/voice_capture.gd")
const Speaker := preload("res://autoload/voice/voice_speaker.gd")
const RemoteAvatarScript := preload("res://components/remote_avatar/remote_avatar.gd")

const LOCAL := "127.0.0.1"
const RATE: int = 48000
const CHUNK: int = 960
const TONE_HZ: float = 220.0
const AVATAR_A := {"version": 1, "body": "human", "colors": {"shirt": "#aa0000"}}
const AVATAR_B := {"version": 1, "body": "human", "colors": {"shirt": "#00aa00"}}
const AVATAR_C := {"version": 1, "body": "human", "colors": {"shirt": "#0000aa"}}
## As classes do TwoVoIP: só autoload/voice/ pode citar.
const ADDON_CLASSES: Array[String] = ["TwovoipOpusEncoder", "AudioStreamOpus", "AudioStreamPlaybackOpus"]
## Onde fica o código do hub (o que vai no pacote).
const CODE_DIRS: Array[String] = ["res://autoload", "res://components", "res://player", "res://ui",
		"res://worlds", "res://profiles", "res://tools"]
const VOICE_FILES: Array[String] = ["res://autoload/voice.gd", "res://autoload/voice/voice_capture.gd",
		"res://autoload/voice/voice_speaker.gd"]

var failures := 0
var HubThemeScript: GDScript
## O aviso do microfone cita o autoload Voice: só carrega em tempo de execução, não com preload.
var MicBadgeScript: GDScript
var _pollers: Array = []
var _phase: float = 0.0
## Pacotes de tom prontos (sem limpeza), para os testes do alto-falante.
var _tone_packets: Array[PackedByteArray] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	MicBadgeScript = load("res://ui/mic_badge.gd")
	HubThemeScript = load("res://ui/hub_theme.gd")
	var voice := root.get_node("Voice")
	_check("o microfone começa fechado ao abrir o hub", not voice.is_mic_open())
	_check("sem encontro, o microfone não abre", not voice.set_mic_open(true) and not voice.is_mic_open())
	_check_protocol()
	_check_sources()
	_check_volume_config()
	await _check_capture()
	await _check_speaker()
	await _check_level()
	await _check_distance()
	_check_remote_avatar()
	await _check_meeting_voice()
	await _check_defenses()
	await _check_evil_host_voice()
	await _check_version_one()
	await _check_two_channel_guest()
	await _check_mic_in_player()
	# Solta o que é do addon antes de sair (o mixer segura o tocador até a próxima mistura).
	_tone_packets.clear()
	var stop_ms := Time.get_ticks_msec()
	while Time.get_ticks_msec() - stop_ms < 250:
		await process_frame
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


# --- Protocolo (sem rede) ----------------------------------------------------

func _check_protocol() -> void:
	print("== protocolo ==")
	_check("a versão do protocolo é a 4", Protocol.VERSION == 4)
	_check("BYE continua 9; VOICE e PEER_VOICE são 10 e 11", Protocol.Kind.BYE == 9
			and Protocol.Kind.VOICE == 10 and Protocol.Kind.PEER_VOICE == 11)
	var bytes := PackedByteArray([1, 2, 3, 4, 5])
	var parsed := Protocol.parse(Protocol.voice(65535, bytes))
	_check("VOICE vai e volta igual", parsed.get("kind") == Protocol.Kind.VOICE and parsed.get("frame") == 65535
			and parsed.get("bytes") == bytes)
	parsed = Protocol.parse(Protocol.peer_voice(3, 0, bytes))
	_check("PEER_VOICE vai e volta igual", parsed.get("kind") == Protocol.Kind.PEER_VOICE and parsed.get("id") == 3
			and parsed.get("frame") == 0 and parsed.get("bytes") == bytes)
	var big := PackedByteArray()
	big.resize(Protocol.MAX_VOICE_BYTES + 1)
	var full := PackedByteArray()
	full.resize(Protocol.MAX_VOICE_BYTES)
	_check("512 bytes passam", not Protocol.parse(Protocol.voice(1, full)).is_empty())
	_check("513 bytes não passam", Protocol.parse(var_to_bytes([Protocol.Kind.VOICE, 1, big])).is_empty())
	_check("bytes vazios não passam", Protocol.parse(var_to_bytes([Protocol.Kind.VOICE, 1, PackedByteArray()])).is_empty())
	_check("quadro 65536 não passa", Protocol.parse(var_to_bytes([Protocol.Kind.VOICE, 65536, bytes])).is_empty())
	_check("quadro negativo não passa", Protocol.parse(var_to_bytes([Protocol.Kind.VOICE, -1, bytes])).is_empty())
	_check("quadro decimal não passa", Protocol.parse(var_to_bytes([Protocol.Kind.VOICE, 1.0, bytes])).is_empty())
	_check("bytes como lista comum não passam", Protocol.parse(var_to_bytes([Protocol.Kind.VOICE, 1, [1, 2, 3]])).is_empty())
	_check("bytes como texto não passam", Protocol.parse(var_to_bytes([Protocol.Kind.VOICE, 1, "abc"])).is_empty())
	_check("campo a mais não passa", Protocol.parse(var_to_bytes([Protocol.Kind.VOICE, 1, bytes, 1])).is_empty())
	_check("PEER_VOICE com id 0 não passa", Protocol.parse(var_to_bytes([Protocol.Kind.PEER_VOICE, 0, 1, bytes])).is_empty())
	_check("PEER_VOICE com id enorme não passa",
			Protocol.parse(var_to_bytes([Protocol.Kind.PEER_VOICE, Protocol.MAX_ID + 1, 1, bytes])).is_empty())
	_check("o maior pacote de voz cabe no encontro",
			Protocol.peer_voice(Protocol.MAX_ID, 65535, full).size() <= Protocol.MAX_PACKET_BYTES)
	_check("o ENet tem três canais, a voz no terceiro", TransportEnet.CHANNELS == 3 and TransportEnet.VOICE_CHANNEL == 2)


# --- O código ----------------------------------------------------------------

func _check_sources() -> void:
	print("== o código da voz ==")
	var offenders: Array[String] = []
	for dir in CODE_DIRS:
		for path in _gd_files(dir):
			if path.begins_with("res://autoload/voice/"):
				continue
			var text := FileAccess.get_file_as_string(path)
			for name in ADDON_CLASSES:
				if text.contains(name):
					offenders.append("%s cita %s" % [path, name])
	for line in offenders:
		print("   ", line)
	_check("só autoload/voice/ cita as classes do TwoVoIP", offenders.is_empty())
	var voice_text := ""
	for path in VOICE_FILES:
		voice_text += FileAccess.get_file_as_string(path)
	var bad: Array[String] = []
	for token in ["print(", "FileAccess", "user://", "ResourceSaver", "load(", "_with_objects", "res://worlds",
			"res://components", "push_warning(", "push_error("]:
		if voice_text.contains(token):
			bad.append(token)
	for token in bad:
		print("   a voz cita ", token)
	_check("a voz não grava, não imprime, não carrega e não conhece mundo", bad.is_empty())
	var config_text := FileAccess.get_file_as_string("res://autoload/app_config.gd")
	_check("o estado do microfone nunca vai para o config.cfg", not config_text.contains("microfone")
			and not config_text.contains("microphone") and not config_text.contains("mic_"))
	_check("a tecla do microfone existe (T e ↑)", InputMap.has_action("voice_mic") and _action_has_key("voice_mic", KEY_T))


func _gd_files(dir: String) -> Array[String]:
	var found: Array[String] = []
	var access := DirAccess.open(dir)
	if access == null:
		return found
	for file in access.get_files():
		if file.ends_with(".gd"):
			found.append(dir.path_join(file))
	for sub in access.get_directories():
		found.append_array(_gd_files(dir.path_join(sub)))
	return found


func _action_has_key(action: String, key: Key) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == key:
			return true
	return false


# --- O volume salvo ----------------------------------------------------------

func _check_volume_config() -> void:
	print("== o volume da voz no config.cfg ==")
	var app := root.get_node("AppConfig")
	_check("a chave é [audio] voice_volume", app.VOLUME_KEYS.get("Voz") == "voice_volume")
	_check("fora da faixa volta ao padrão", app.clean_volume(2.0, 1.0) == 1.0 and app.clean_volume(-0.5, 1.0) == 1.0)
	_check("valor estranho volta ao padrão", app.clean_volume("abc", 1.0) == 1.0 and app.clean_volume([1], 1.0) == 1.0
			and app.clean_volume(NAN, 1.0) == 1.0 and app.clean_volume(null, 1.0) == 1.0)
	_check("valor certo vale", is_equal_approx(app.clean_volume(0.3, 1.0), 0.3) and app.clean_volume(0, 1.0) == 0.0)
	# Só na memória (nada é gravado no arquivo, e o arquivo não é lido aqui).
	var config: ConfigFile = app.get("_config")
	var had: bool = config.has_section_key("audio", "voice_volume")
	var old: Variant = config.get_value("audio", "voice_volume", 1.0) if had else 1.0
	config.set_value("audio", "voice_volume", 7.5)
	_check("voice_volume=7.5 vira 1.0 (o padrão)", app.get_volume("Voz") == 1.0)
	config.set_value("audio", "voice_volume", "alto")
	_check("voice_volume=\"alto\" vira 1.0", app.get_volume("Voz") == 1.0)
	if had:
		config.set_value("audio", "voice_volume", old)
	else:
		config.erase_section_key("audio", "voice_volume")
	app.apply_volumes()
	var bus := AudioServer.get_bus_index("Voz")
	_check("o barramento Voz existe e vai para o Master", bus >= 0 and AudioServer.get_bus_send(bus) == &"Master")


# --- A captura ---------------------------------------------------------------

func _check_capture() -> void:
	print("== a captura (som gerado) ==")
	var capture: RefCounted = Capture.new()
	capture.use_microphone = false
	capture.clean = false
	capture.feed(_tone(CHUNK))
	_check("fechada, não aceita som", capture.take_packets().is_empty())
	_check("abre sem microfone", capture.start() and capture.is_running())
	_check("pede 960 amostras por pedaço", capture.input_chunk_size() == CHUNK)
	var packets: Array = []
	for i in 50:
		capture.feed(_tone(CHUNK))
		packets.append_array(await _take(capture, 1))
	_check("50 pedaços de tom viram 50 pacotes (%d)" % packets.size(), packets.size() == 50)
	var in_order := true
	var sizes_ok := true
	for i in packets.size():
		if packets[i][0] != i:
			in_order = false
		var size: int = (packets[i][1] as PackedByteArray).size()
		if size < 1 or size > 512:
			sizes_ok = false
		_tone_packets.append(packets[i][1])
	_check("os quadros são numerados em ordem (0 a 49)", in_order)
	_check("cada pacote tem de 1 a 512 bytes", sizes_ok)

	# O silêncio: a porta segura 25 pedaços (0,5 s) e depois fecha.
	var quiet: Array = []
	for i in 40:
		capture.feed(_silence(CHUNK))
		await _wait_work(capture, 51 + i)
		quiet.append_array(capture.take_packets())
	_check("depois da fala, o silêncio manda só os 0,5 s de 'segura' (%d)" % quiet.size(),
			quiet.size() == Capture.HOLD_FRAMES)
	# A fala volta: os 2 pedaços de antes vão junto (o começo da palavra).
	capture.feed(_tone(CHUNK))
	var back: Array = await _take(capture, 3)
	_check("a fala nova leva os 2 pedaços de antes", back.size() == Capture.PRE_ROLL + 1
			and back[back.size() - 1][0] == 90 and back[0][0] == 88)
	capture.stop()
	_check("fechar para a linha à parte", not capture.is_running())
	capture.feed(_tone(CHUNK))
	_check("fechada de novo, não sai nada", capture.take_packets().is_empty())

	# Com a limpeza (RNNoise): o silêncio não manda nada.
	var clean: RefCounted = Capture.new()
	clean.use_microphone = false
	clean.clean = true
	_check("abre com a limpeza de ruído", clean.start())
	var sent := 0
	for i in 30:
		clean.feed(_silence(CHUNK))
		await _wait_work(clean, i + 1)
		sent += clean.take_packets().size()
	_check("com a limpeza, silêncio não manda nada", sent == 0)
	clean.stop()


## Espera a linha à parte devolver "count" pacotes novos (ou 2 s).
func _take(capture: RefCounted, count: int) -> Array:
	var got: Array = []
	var start := Time.get_ticks_msec()
	while got.size() < count and Time.get_ticks_msec() - start < 2000:
		got.append_array(capture.take_packets())
		if got.size() < count:
			await process_frame
	return got


## Espera a linha à parte ter feito "chunks" pedaços (ou 2 s).
func _wait_work(capture: RefCounted, chunks: int) -> void:
	var start := Time.get_ticks_msec()
	while _work_count(capture) < chunks and Time.get_ticks_msec() - start < 2000:
		await process_frame


func _work_count(capture: RefCounted) -> int:
	var work: Vector2i = capture.get_work()
	return work.y


func _tone(frames: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(frames)
	for i in frames:
		var value := 0.4 * sin(_phase)
		_phase = fmod(_phase + TAU * TONE_HZ / RATE, TAU)
		out[i] = Vector2(value, value)
	return out


func _silence(frames: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(frames)
	return out


# --- O alto-falante ----------------------------------------------------------

func _check_speaker() -> void:
	print("== o alto-falante ==")
	if _tone_packets.size() < 30:
		_check("há pacotes de tom para o teste", false)
		return
	var speaker: Node3D = Speaker.new()
	speaker.push(0, _tone_packets[0])
	_check("fora da árvore, não toca nem guarda", speaker.get_stats()["received"] == 0)
	root.add_child(speaker)
	_check("no barramento Voz, unit_size 2 m", speaker.get_player().bus == &"Voz"
			and is_equal_approx(speaker.get_player().unit_size, 2.0))
	_check("está tocando (pausado, à espera da fila)", speaker.get_player().playing)
	_check("toca com o jogo pausado (menu aberto)", speaker.process_mode == Node.PROCESS_MODE_ALWAYS)

	# Reordenação: 0, 2, 1, 3 entram como 0, 1, 2, 3.
	for frame in [0, 2, 1, 3]:
		speaker.push(frame, _tone_packets[frame])
	_check("fora de ordem, entra em ordem", speaker.get_fed_frames() == [0, 1, 2, 3])
	_check("com 3 pacotes na fila, o som solta", speaker.is_playing_voice())
	speaker.push(1, _tone_packets[1])
	_check("o atrasado (depois da vez) é jogado fora", speaker.get_stats()["late"] == 1 and speaker.get_fed_frames().size() == 4)

	# O excesso: com a fila acima de 3 + 2 pacotes, o que chega é jogado fora.
	for frame in range(7, 20):
		speaker.push(frame, _tone_packets[frame])
	_check("a fila não passa de 6 pacotes (%.1f)" % speaker.get_queue_packets(), speaker.get_queue_packets() <= 6.0)
	_check("o excesso foi jogado fora (%d)" % speaker.get_stats()["dropped"], speaker.get_stats()["dropped"] > 0)

	# Perda (com a fila vazia de novo): o 1 não vem; quando o 2 e o 3 chegam, o 1 é inventado.
	speaker.stop()
	root.remove_child(speaker)
	root.add_child(speaker)
	var lost_before: int = speaker.get_stats()["lost"]
	speaker.push(0, _tone_packets[0])
	speaker.push(2, _tone_packets[2])
	_check("com um só depois da lacuna, espera", speaker.get_fed_frames().slice(-1) == [0])
	speaker.push(3, _tone_packets[3])
	var fed: Array = speaker.get_fed_frames()
	_check("com dois depois da lacuna, inventa o que falta (%s)" % str(fed.slice(-4)),
			fed.slice(-4) == [0, -1, 2, 3] and speaker.get_stats()["lost"] == lost_before + 1)

	# Uma fala nova (salto grande no número): entra sem contar como atraso.
	var late_before: int = speaker.get_stats()["late"]
	speaker.stop()
	root.remove_child(speaker)
	root.add_child(speaker)
	speaker.push(40000, _tone_packets[20])
	speaker.push(40001, _tone_packets[21])
	speaker.push(100, _tone_packets[22])  # salto para trás grande: outra fala
	_check("salto grande é fala nova, não atraso", speaker.get_stats()["late"] == late_before
			and speaker.get_fed_frames().slice(-3) == [40000, 40001, 100])
	_check("pacote grande demais é ignorado", _push_ignored(speaker, PackedByteArray()) and _push_big_ignored(speaker))

	root.remove_child(speaker)
	_check("ao sair da árvore, para de tocar", not speaker.get_player().playing)
	speaker.free()


func _push_ignored(speaker: Node3D, bytes: PackedByteArray) -> bool:
	var before: int = speaker.get_stats()["received"]
	speaker.push(5000, bytes)
	return speaker.get_stats()["received"] == before


func _push_big_ignored(speaker: Node3D) -> bool:
	var big := PackedByteArray()
	big.resize(513)
	return _push_ignored(speaker, big)


# --- A força da voz -----------------------------------------------------------

func _check_level() -> void:
	print("== a força da voz ==")
	_check("a conta: nada dá 0, o máximo dá 1, além dele ainda 1", Speaker.level_of(0.0) == 0.0
			and Speaker.level_of(1.0) == 1.0 and Speaker.level_of(9.0) == 1.0 and Speaker.level_of(NAN) == 0.0
			and Speaker.level_of(INF) == 0.0 and Speaker.level_of(-1.0) == 0.0)
	var loud := await _encode(1.0, 30)
	var low := await _encode(0.05, 30)
	var silent := await _encode(0.0, 30, true)
	var speaker: Node3D = Speaker.new()
	root.add_child(speaker)
	_check("sem nada, 0", speaker.get_level() == 0.0)
	# Dois pacotes: chegaram, mas a fila ainda não solta o som. Ninguém ouve: 0.
	speaker.push(0, loud[0])
	speaker.push(1, loud[1])
	var most := await _most_level(speaker, [], 0.3)
	_check("o que chegou e ainda não toca não mexe (%.2f, fila %.0f)" % [most, speaker.get_queue_packets()],
			most == 0.0 and speaker.get_queue_packets() >= 2.0)
	speaker.stop()
	root.remove_child(speaker)
	speaker.free()

	for row: Array in [["grito", loud, 0.9, 1.0], ["voz baixa", low, 0.15, 0.7], ["silêncio", silent, 0.0, 0.0]]:
		var one: Node3D = Speaker.new()
		root.add_child(one)
		var heard := await _most_level(one, row[1], 0.9)
		_check("%s: %.2f (de %.2f a %.2f)" % [row[0], heard, row[2], row[3]], heard >= row[2] and heard <= row[3])
		await _most_level(one, [], 0.8)
		_check("  a fila secou: volta a 0", one.get_queue_packets() == 0.0 and one.get_level() == 0.0)
		root.remove_child(one)
		one.free()

	var cut: Node3D = Speaker.new()
	root.add_child(cut)
	var before := await _most_level(cut, loud, 0.4, true)
	cut.stop()
	_check("o stop() zera na hora (antes %.2f)" % before, before > 0.0 and cut.get_level() == 0.0)
	root.remove_child(cut)
	cut.free()


## Pacotes de um tom desta amplitude (sem limpeza). O silêncio só sai na "segura" da porta,
## depois de uma fala.
func _encode(amplitude: float, count: int, after_talk: bool = false) -> Array:
	var capture: RefCounted = Capture.new()
	capture.use_microphone = false
	capture.clean = false
	capture.start()
	if after_talk:
		capture.feed(_tone(CHUNK))
		await _take(capture, 1)
	var packets: Array = []
	for i in count:
		var frames := _tone(CHUNK)
		for k in CHUNK:
			frames[k] *= amplitude / 0.4
		capture.feed(frames)
		var got: Array = await _take(capture, 1)
		if not got.is_empty():
			packets.append(got[0][1])
		if after_talk and packets.size() >= Capture.HOLD_FRAMES - 1:
			break
	capture.stop()
	# Os 2 primeiros do silêncio ainda levam a cauda do tom (o atraso do Opus).
	return packets.slice(2) if after_talk else packets


## Manda um pacote a cada 20 ms, como na rede, por "seconds"; devolve a maior força vista.
## Com "stop_loud", volta assim que ela passa de 0.
func _most_level(speaker: Node3D, packets: Array, seconds: float, stop_loud: bool = false) -> float:
	var most := 0.0
	var sent := 0
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		while sent < packets.size() and Time.get_ticks_msec() - start >= sent * 20:
			speaker.push(sent, packets[sent])
			sent += 1
		await process_frame
		most = maxf(most, speaker.get_level())
		if stop_loud and speaker.get_level() > 0.0:
			break
	return most


# --- O volume cai com a distância --------------------------------------------

func _check_distance() -> void:
	print("== o volume segue a distância ==")
	var speaker: Node3D = Speaker.new()
	var player: AudioStreamPlayer3D = speaker.get_player()
	_check("a queda é a do som 3D (inversa à distância)", player.attenuation_model == AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE)
	# A conta do AudioStreamPlayer3D: -6 dB a cada vez que a distância dobra, a
	# partir de 2 m, e ainda um sumiço em linha reta até zero em 20 m.
	_check("a 4 m, a voz cai uns 8 dB (%.1f)" % _drop_db(4.0), absf(_drop_db(4.0) + 7.96) < 0.2)
	_check("a 8 m, a voz cai uns 16 dB (%.1f)" % _drop_db(8.0), absf(_drop_db(8.0) + 16.4) < 0.2)
	_check("mais longe que 20 m, não se ouve", is_equal_approx(player.max_distance, 20.0))
	speaker.free()

	# No mixer de verdade: o tom a 2 m e a 8 m, capturado no barramento Voz.
	var app := root.get_node("AppConfig")
	var bus := AudioServer.get_bus_index("Voz")
	var old_volume: float = app.get_volume("Voz")
	app.set_volume("Voz", 1.0, false)
	AudioServer.set_bus_mute(0, true)  # o teste não faz barulho
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 2.0
	AudioServer.add_bus_effect(bus, capture)
	var holder := Node3D.new()
	root.add_child(holder)
	var camera := Camera3D.new()
	holder.add_child(camera)
	camera.current = true
	var near := await _heard_peak(capture, Vector3(0.0, 0.0, -2.0))
	var far := await _heard_peak(capture, Vector3(0.0, 0.0, -8.0))
	if near <= 0.0 and AudioServer.get_driver_name() == "Dummy":
		print("  (o mixer de mentira desta máquina não tocou nada; parte pulada)")
	else:
		var ratio := far / maxf(near, 0.0001)
		var expected := db_to_linear(_drop_db(8.0) - _drop_db(2.0))
		_check("no mixer, a 8 m o som cai como a conta (%.2f; conta %.2f)" % [ratio, expected],
				absf(ratio - expected) < 0.04)
	AudioServer.remove_bus_effect(bus, AudioServer.get_bus_effect_count(bus) - 1)
	AudioServer.set_bus_mute(0, false)
	app.set_volume("Voz", old_volume, false)
	root.get_node("AppConfig").apply_volumes()
	holder.queue_free()


## A queda (dB) do AudioStreamPlayer3D a "distance" metros: a inversa da
## distância (unit_size 2 m) vezes o sumiço até o max_distance (20 m).
func _drop_db(distance: float) -> float:
	return linear_to_db(1.0 / (distance / 2.0) * maxf(0.0, 1.0 - distance / 20.0))


## Toca 20 pacotes de tom num alto-falante em "spot" e devolve o pico ouvido.
func _heard_peak(capture: AudioEffectCapture, spot: Vector3) -> float:
	var speaker: Node3D = Speaker.new()
	speaker.position = spot
	root.add_child(speaker)
	capture.clear_buffer()
	for i in 20:
		speaker.push(i, _tone_packets[i])
	var heard := PackedVector2Array()
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 1500 and heard.size() < RATE / 4:
		await process_frame
		heard.append_array(capture.get_buffer(capture.get_frames_available()))
	var peak := 0.0
	for i in range(mini(2400, heard.size() / 3), heard.size()):
		peak = maxf(peak, maxf(absf(heard[i].x), absf(heard[i].y)))
	root.remove_child(speaker)
	speaker.free()
	return peak


# --- O avatar leva a voz ------------------------------------------------------

func _check_remote_avatar() -> void:
	print("== o avatar leva a voz ==")
	var avatar: Node3D = RemoteAvatarScript.new()
	avatar.setup(AVATAR_B)
	root.add_child(avatar)
	var speaker: Node3D = Speaker.new()
	avatar.attach_voice(speaker)
	avatar.push_pose({"p": Vector3(3.0, 0.0, 1.0), "y": 0.0, "v": 0.0, "f": true, "g": 0})
	avatar.step(0.5)
	_check("o alto-falante fica no avatar", avatar.get_voice() == speaker and speaker.get_parent() == avatar)
	_check("na altura da boca (1,55 m), e anda junto", speaker.global_position.is_equal_approx(Vector3(3.0, 1.55, 1.0)))
	root.remove_child(avatar)
	_check("o avatar saiu: a voz para", not speaker.get_player().playing)
	avatar.free()


# --- O Voice no encontro -----------------------------------------------------

func _check_meeting_voice() -> void:
	print("== a voz no encontro (três sessões) ==")
	var voice := root.get_node("Voice")
	var hud: CanvasLayer = MicBadgeScript.new()
	root.add_child(hud)
	await process_frame
	var host := _new_session()
	var guest := _new_session()
	var other := _new_session()
	var host_log := _listen(host)
	var guest_log := _listen(guest)
	var other_log := _listen(other)
	host.host(0, AVATAR_A)
	var address := "%s:%d" % [LOCAL, host.get_port()]
	guest.join(address, host.get_code(), 1, AVATAR_B)
	await _pump(func() -> bool: return guest.get_state() == Session.State.VISITING)
	other.join(address, host.get_code(), 1, AVATAR_C)
	await _pump(func() -> bool: return other.get_state() == Session.State.VISITING and guest.get_peers().size() == 2)
	_check("as três sessões estão juntas", host.get_peers().size() == 2 and guest.get_peers().size() == 2)

	var fake: RefCounted = Capture.new()
	fake.use_microphone = false
	fake.clean = false
	voice.use_meeting(guest)
	voice.use_capture(fake)
	_check("o encontro novo começa com o microfone fechado", not voice.is_mic_open() and not hud.is_shown())
	_check("microfone fechado: a sua força é 0, e perguntar não o abre", voice.get_mic_level() == 0.0
			and not voice.is_mic_open())
	_check("com o encontro, o microfone abre", voice.set_mic_open(true) and voice.is_mic_open())
	_check("o HUD mostra o microfone aberto", hud.is_shown())
	var guest_id: int = guest.get("_my_id")
	var sent_before: int = voice.get_sent_count()
	for i in 10:
		fake.feed(_tone(CHUNK))
		await _pump_frames(1)
	await _pump(func() -> bool: return _voices_from(other_log, guest_id) >= 10)
	_check("a voz da visita sai (%d pacotes)" % (voice.get_sent_count() - sent_before), voice.get_sent_count() - sent_before == 10)
	var mine: float = voice.get_mic_level()
	_check("falando, a sua força passa de 0 e não de 1 (%.2f)" % mine, mine > 0.0 and mine <= 1.0)
	_check("quem convida ouve a visita", _voices_from(host_log, guest_id) == 10)
	_check("a outra visita ouve, repassada por quem convida", _voices_from(other_log, guest_id) == 10)
	_check("a voz não volta a quem mandou", guest_log["voices"].is_empty())

	voice.set_mic_open(false)
	_check("fechar zera a força na hora", voice.get_mic_level() == 0.0 and fake.get_level() == 0.0)
	_check("mudo: o microfone fecha e o HUD apaga", not voice.is_mic_open() and not hud.is_shown())
	var sent_muted: int = voice.get_sent_count()
	for i in 5:
		fake.feed(_tone(CHUNK))
		await _pump_frames(1)
	await _pump(func() -> bool: return false, 300)
	_check("mudo, nenhum pacote sai", voice.get_sent_count() == sent_muted and _voices_from(host_log, guest_id) == 10)

	await _check_my_mouth(voice, fake)

	# O hub dormindo (um jogo ou app abriu, pelo hub ou por fora): o microfone fecha sozinho.
	var hub_window := root.get_node("HubWindow")
	voice.set_mic_open(true)
	hub_window.is_sleeping = true
	await process_frame
	_check("hub dormindo: o microfone fechou e o aviso sumiu", not voice.is_mic_open() and not hud.is_shown())
	_check("e não abre enquanto ele dorme", not voice.set_mic_open(true))
	hub_window.is_sleeping = false

	# A voz de quem convida chega às duas visitas, com o id dele.
	host.send_voice(7, _tone_packets[0])
	await _pump(func() -> bool: return _voices_from(guest_log, 1) >= 1 and _voices_from(other_log, 1) >= 1)
	_check("a voz de quem convida chega às duas visitas", _voices_from(guest_log, 1) == 1 and _voices_from(other_log, 1) == 1)
	_check("quem convida não ouve a própria voz", _voices_from(host_log, 1) == 0)

	# O alto-falante de quem fala recebe a voz (pendurado na árvore).
	var speaker: Node3D = voice.speaker_for(1)
	root.add_child(speaker)
	host.send_voice(8, _tone_packets[1])
	await _pump(func() -> bool: return speaker.get_stats()["received"] >= 1)
	_check("o Voice entrega a voz ao alto-falante da pessoa", speaker.get_stats()["received"] == 1)
	_check("a mesma pessoa tem um alto-falante só", voice.speaker_for(1) == speaker and voice.get_speaker_count() == 1)

	# O encontro acaba: o microfone fecha sozinho e os alto-falantes saem.
	voice.set_mic_open(true)
	host.leave()
	await _pump(func() -> bool: return guest.get_state() == Session.State.OFF)
	_check("o encontro acabou: o microfone fechou sozinho", not voice.is_mic_open() and not hud.is_shown())
	_check("e os alto-falantes saíram", voice.get_speaker_count() == 0)
	_check("depois do encontro, a tecla não abre", not voice.set_mic_open(true))
	await process_frame
	voice.use_capture(Capture.new())
	voice.use_meeting(root.get_node("Meeting"))
	guest.leave()
	other.leave()
	_drop(host)
	_drop(guest)
	_drop(other)
	hud.queue_free()


## A sua boca: o corpo inteiro (o do espelho e da terceira pessoa) segue o microfone aberto.
func _check_my_mouth(voice: Node, fake: RefCounted) -> void:
	var rig: Node3D = load("res://player/player_avatar.gd").new()
	root.add_child(rig)
	var spec := AvatarSpec.new()
	spec.body = "astronacho"
	var full: AvatarBody = rig.get_full_body()
	var first: AvatarBody = rig.get_first_person_body()
	for body: AvatarBody in [first, full]:
		body.set_detail(AvatarBody.Detail.FULL)
		body.apply_spec(spec)
	while full._shown.key != "astronacho" or first._shown.key != "astronacho":
		await process_frame
	await create_timer(0.3).timeout
	_check("microfone fechado: a sua boca fica fechada", _mouth_of(full) == 0.0)
	voice.set_mic_open(true)
	var open := 0.0
	for i in 25:
		fake.feed(_tone(CHUNK))
		await create_timer(0.02).timeout
		open = maxf(open, _mouth_of(full))
	_check("falando, a boca do corpo inteiro mexe (%.2f); a do sem cabeça, não" % open, open > 0.2 and _mouth_of(first) == 0.0)
	voice.set_mic_open(false)
	await create_timer(0.8).timeout
	_check("microfone fechado de novo: a boca fecha", _mouth_of(full) == 0.0)
	rig.queue_free()
	# Volta no começo de um quadro, como quem segue o teste espera (o Voice ainda vai rodar).
	await process_frame


func _mouth_of(body: AvatarBody) -> float:
	var mesh := body.get_meshes()[0]
	var index := mesh.find_blend_shape_by_name("a")
	return mesh.get_blend_shape_value(index) if index >= 0 else 0.0


func _voices_from(record: Dictionary, id: int) -> int:
	var count := 0
	for entry: Array in record["voices"]:
		if entry[0] == id:
			count += 1
	return count


# --- As defesas --------------------------------------------------------------

func _check_defenses() -> void:
	print("== as defesas de quem convida ==")
	var host := _new_session()
	var host_log := _listen(host)
	var listener := _new_session()
	var listener_log := _listen(listener)
	host.host(0, AVATAR_A)
	listener.join("%s:%d" % [LOCAL, host.get_port()], host.get_code(), 1, AVATAR_C)
	await _pump(func() -> bool: return listener.get_state() == Session.State.VISITING)
	var raw := await _raw_client(host.get_port())
	raw["transport"].send(1, Protocol.hello(host.get_code(), AVATAR_B), true)
	await _pump(func() -> bool: return host.get_peers().size() == 2)
	var raw_id: int = -1
	for id: int in host.get_peers():
		if host.get_peer_avatar(id).get("colors", {}).get("shirt") == "#00aa00":
			raw_id = id
	_check("a visita crua entrou", raw_id >= 2)
	var t: RefCounted = raw["transport"]
	var big := PackedByteArray()
	big.resize(513)
	t.send_voice(1, var_to_bytes([Protocol.Kind.VOICE, 1, big]))
	await _pump(func() -> bool: return _host_strikes(host, raw_id) >= 1)
	_check("pacote de 513 bytes: falta, e não é ouvido nem repassado", _host_strikes(host, raw_id) == 1
			and _voices_from(host_log, raw_id) == 0)
	t.send_voice(1, var_to_bytes([Protocol.Kind.VOICE, 70000, PackedByteArray([1, 2])]))
	await _pump(func() -> bool: return _host_strikes(host, raw_id) >= 2)
	_check("quadro fora da faixa: falta", _host_strikes(host, raw_id) == 2)
	t.send_voice(1, var_to_bytes([Protocol.Kind.VOICE, 1, [1, 2, 3]]))
	await _pump(func() -> bool: return _host_strikes(host, raw_id) >= 3)
	_check("bytes como lista: falta", _host_strikes(host, raw_id) == 3)
	_check("nada disso chegou à outra visita", _voices_from(listener_log, raw_id) == 0)

	# Ritmo: 100 pedaços de uma vez; só 60 por segundo passam (e sem falta).
	for i in 100:
		t.send_voice(1, Protocol.voice(i, PackedByteArray([0xF8, 0xFF, 0xFE])))
	await _pump(func() -> bool: return _voices_from(listener_log, raw_id) >= Session.MAX_VOICE_PER_SECOND, 1500)
	await _pump(func() -> bool: return false, 200)
	_check("de 100 de uma vez, quem convida ouve 60 (%d)" % _voices_from(host_log, raw_id),
			_voices_from(host_log, raw_id) == Session.MAX_VOICE_PER_SECOND)
	_check("e repassa só esses 60 (%d)" % _voices_from(listener_log, raw_id),
			_voices_from(listener_log, raw_id) == Session.MAX_VOICE_PER_SECOND)
	_check("o excesso de ritmo não é falta", _host_strikes(host, raw_id) == 3)
	_check("a voz não volta para a visita crua", _raw_voices(raw).is_empty())
	_check("a visita insistente ainda está (3 faltas de 5)", host.get_peers().has(raw_id))

	# A própria voz não passa pela visita crua: a casa nunca a devolve.
	_close_raw(raw)
	listener.leave()
	host.leave()
	_drop(host)
	_drop(listener)


func _host_strikes(host: RefCounted, id: int) -> int:
	var links: Dictionary = host.get("_links")
	var link: RefCounted = links.get(id)
	return link.get("strikes") if link != null else -1


func _raw_voices(raw: Dictionary) -> Array:
	var found: Array = []
	for message: Dictionary in raw["messages"]:
		if message.get("kind") == Protocol.Kind.PEER_VOICE:
			found.append(message)
	return found


func _check_evil_host_voice() -> void:
	print("== as defesas de quem visita ==")
	var evil := _raw_host()
	var guest := _new_session()
	var glog := _listen(guest)
	guest.join("%s:%d" % [LOCAL, evil["port"]], "1234", 1, AVATAR_B)
	await _pump(func() -> bool: return not evil["ids"].is_empty() and not evil["messages"].is_empty())
	if evil["ids"].is_empty():
		_check("a casa falsa recebeu a visita", false)
		_close_raw(evil)
		_drop(guest)
		return
	var link: int = evil["ids"][0]
	var t: RefCounted = evil["transport"]
	# A voz pode chegar antes da entrada (canal sem ordem): ignorada, sem falta.
	t.send_voice(link, Protocol.peer_voice(Protocol.HOST_ID, 0, PackedByteArray([1, 2, 3])))
	await _pump(func() -> bool: return false, 200)
	_check("voz antes do WELCOME: ignorada, sem falta", _strikes(guest) == 0 and glog["voices"].is_empty()
			and guest.get_state() == Session.State.JOINING)
	t.send(link, Protocol.welcome(2, {}, [[Protocol.HOST_ID, AVATAR_A, PackedByteArray()]]), true)
	await _pump(func() -> bool: return guest.get_state() == Session.State.VISITING)
	t.send_voice(link, Protocol.peer_voice(Protocol.HOST_ID, 1, PackedByteArray([1, 2, 3])))
	await _pump(func() -> bool: return not glog["voices"].is_empty())
	_check("a voz de quem convida chega", glog["voices"].size() == 1 and glog["voices"][0][0] == Protocol.HOST_ID)
	t.send_voice(link, Protocol.peer_voice(2, 2, PackedByteArray([1, 2, 3])))
	await _pump(func() -> bool: return _strikes(guest) >= 1)
	_check("a própria voz de volta: falta, e não toca", _strikes(guest) == 1 and glog["voices"].size() == 1)
	t.send_voice(link, Protocol.peer_voice(9, 3, PackedByteArray([1, 2, 3])))
	await _pump(func() -> bool: return false, 200)
	_check("voz de alguém que não está: ignorada (sem falta)", _strikes(guest) == 1 and glog["voices"].size() == 1)
	for i in 100:
		t.send_voice(link, Protocol.peer_voice(Protocol.HOST_ID, i, PackedByteArray([1, 2, 3])))
	await _pump(func() -> bool: return glog["voices"].size() >= 61, 1500)
	await _pump(func() -> bool: return false, 200)
	_check("de 100 de uma vez, quem visita toca no máximo 60 por segundo (%d)" % (glog["voices"].size() - 1),
			glog["voices"].size() - 1 <= Session.MAX_VOICE_PER_SECOND)
	guest.leave()
	_close_raw(evil)
	_drop(guest)


## Um hub da versão 1 (dois canais, o HELLO de antes) é recusado pela versão.
func _check_version_one() -> void:
	print("== um hub da versão 1 ==")
	var host := _new_session()
	host.host(0, AVATAR_A)
	var connection := ENetConnection.new()
	connection.create_host(1, 2, 0, 0)
	var peer := connection.connect_to_host(LOCAL, host.get_port(), 2, 0)
	var reply := {}
	var connected := false
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 3000 and reply.is_empty():
		host.poll()
		var event: Array = connection.service(0)
		if event[0] == ENetConnection.EVENT_CONNECT:
			connected = true
			peer.send(0, var_to_bytes([Protocol.Kind.HELLO, 1, host.get_code(), AVATAR_B]), ENetPacketPeer.FLAG_RELIABLE)
		elif event[0] == ENetConnection.EVENT_RECEIVE:
			reply = Protocol.parse(peer.get_packet())
		await process_frame
	_check("o hub da versão 1 conecta (dois canais)", connected)
	_check("e ouve 'versão diferente'", reply.get("kind") == Protocol.Kind.REFUSE
			and reply.get("reason") == Protocol.Refusal.VERSION)
	_check("e não entra", host.get_peers().is_empty())
	connection.destroy()
	host.leave()
	_drop(host)


## Uma visita crua de 2 canais (HELLO da versão de agora, código certo): entra, mas a casa
## não manda voz para ela (o canal 2 não existe) e segue de pé.
func _check_two_channel_guest() -> void:
	print("== visita de dois canais ==")
	var host := _new_session()
	host.host(0, AVATAR_A)
	var connection := ENetConnection.new()
	connection.create_host(1, 2, 0, 0)
	var peer := connection.connect_to_host(LOCAL, host.get_port(), 2, 0)
	var received := 0
	var welcomed := false
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 3000 and not welcomed:
		host.poll()
		var event: Array = connection.service(0)
		if event[0] == ENetConnection.EVENT_CONNECT:
			peer.send(0, Protocol.hello(host.get_code(), AVATAR_B), ENetPacketPeer.FLAG_RELIABLE)
		elif event[0] == ENetConnection.EVENT_RECEIVE:
			if Protocol.parse(peer.get_packet()).get("kind") == Protocol.Kind.WELCOME:
				welcomed = true
		await process_frame
	_check("a visita de dois canais entra", welcomed and host.get_peers().size() == 1)
	for i in 50:
		host.send_voice(7, _tone_packets[0])
		host.poll()
		var event: Array = connection.service(0)
		if event[0] == ENetConnection.EVENT_RECEIVE:
			received += 1
		await process_frame
	_check("a casa não manda voz a quem tem dois canais", received == 0)
	_check("e segue de pé, com a visita", host.get_state() == Session.State.HOSTING and host.get_peers().size() == 1)
	connection.destroy()
	host.leave()
	_drop(host)


## A tecla do microfone e o aviso, com o jogador de verdade (Fase 21.8.1).
func _check_mic_in_player() -> void:
	print("== a tecla e o aviso no jogador ==")
	var voice := root.get_node("Voice")
	var config_path := "user://config.cfg"
	var config_backup := FileAccess.get_file_as_string(config_path)
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	for i in 30:
		await process_frame
	var player: Node = city.get_node("Player")
	var badge: Node = null
	for child: Node in player.get_children():
		if child is CanvasLayer and child.get_script() == MicBadgeScript:
			badge = child
	_check("o jogador cria o aviso do microfone", badge != null)
	var host := _new_session()
	host.host(0, AVATAR_A)
	var fake: RefCounted = Capture.new()
	fake.use_microphone = false
	voice.use_meeting(host)
	voice.use_capture(fake)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_T
	key.pressed = true
	_check("a janela está em foco (o teste conta com isso)", DisplayServer.window_is_focused())
	player.set("_focus_screen", Node3D.new())
	player._unhandled_input(key)
	_check("com foco numa tela, a tecla T não abre o microfone", not voice.is_mic_open())
	player.set("_focus_screen", null)
	player._unhandled_input(key)
	_check("sem foco, a tecla T abre o microfone", voice.is_mic_open() and badge.is_shown())
	var badge_label := badge.find_children("*", "Label", true, false)[0] as Label
	_check("o texto do aviso tem o vermelho do tema", badge_label.get_theme_color("font_color") == HubThemeScript.ERROR_COLOR)
	# O aviso não depende do HUD: menu aberto e foco de tela, e ele continua.
	player.get_pause_menu().open()
	player.set("_focus_screen", Node3D.new())
	await process_frame
	_check("com o HUD escondido, o aviso continua", not player.get_hud().visible and badge.is_shown())
	_check("e fica acima do menu e abaixo da cortina", badge.layer > player.get_pause_menu().layer
			and badge.layer < root.get_node("ScreenFade").layer)
	player.set("_focus_screen", null)
	player.get_pause_menu().close()
	voice.set_mic_open(false)
	_check("fechou: o aviso some", not badge.is_shown())
	voice.use_capture(Capture.new())
	voice.use_meeting(root.get_node("Meeting"))
	host.leave()
	_drop(host)
	city.queue_free()
	await process_frame
	var file := FileAccess.open(config_path, FileAccess.WRITE)
	file.store_string(config_backup)
	file.close()


# --- Ajudantes ---------------------------------------------------------------

func _new_session() -> RefCounted:
	var session: RefCounted = Session.new()
	_pollers.append(session)
	return session


func _drop(poller: RefCounted) -> void:
	_pollers.erase(poller)


func _listen(session: RefCounted) -> Dictionary:
	var record := {"voices": [], "problems": []}
	session.peer_voice.connect(func(id: int, frame: int, bytes: PackedByteArray) -> void:
		record["voices"].append([id, frame, bytes.size()]))
	session.problem.connect(func(message: String) -> void: record["problems"].append(message))
	return record


func _strikes(session: RefCounted) -> int:
	var links: Dictionary = session.get("_links")
	var link: RefCounted = links.get(1)
	return link.get("strikes") if link != null else -1


func _raw_client(port: int) -> Dictionary:
	var transport: RefCounted = TransportEnet.new()
	var raw := {"transport": transport, "messages": [], "connected": [false]}
	transport.peer_connected.connect(func(_id: int) -> void: raw["connected"][0] = true)
	transport.packet_received.connect(func(_id: int, data: PackedByteArray) -> void: raw["messages"].append(Protocol.parse(data)))
	transport.connect_to(LOCAL, port)
	_pollers.append(transport)
	await _pump(func() -> bool: return raw["connected"][0])
	return raw


func _raw_host() -> Dictionary:
	var transport: RefCounted = TransportEnet.new()
	var raw := {"transport": transport, "messages": [], "ids": [], "port": 0}
	transport.peer_connected.connect(func(id: int) -> void: raw["ids"].append(id))
	transport.packet_received.connect(func(_id: int, data: PackedByteArray) -> void: raw["messages"].append(Protocol.parse(data)))
	transport.listen(0, 4)
	raw["port"] = transport.get_local_port()
	_pollers.append(transport)
	return raw


func _close_raw(raw: Dictionary) -> void:
	raw["transport"].close()
	_drop(raw["transport"])
	raw.clear()  # solta o laço transporte <-> funções que guardam o "raw"


func _pump(done: Callable, max_ms: int = 3000) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < max_ms:
		for poller: RefCounted in _pollers.duplicate():
			poller.poll()
		if done.call():
			return
		await process_frame


## Roda "frames" voltas (com poll) e dá tempo à linha da captura.
func _pump_frames(frames: int) -> void:
	for i in frames:
		var start := Time.get_ticks_msec()
		while Time.get_ticks_msec() - start < 5:
			for poller: RefCounted in _pollers.duplicate():
				poller.poll()
			await process_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
