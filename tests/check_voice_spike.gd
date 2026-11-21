extends SceneTree
## Teste do spike da voz (Fase 21.7): o addon TwoVoIP carrega e a ida e volta
## com um som gerado (sem microfone) devolve áudio decodificado do tamanho certo.
##
## O caminho testado é o da 21.8: amostras -> TwovoipOpusEncoder -> pacotes ->
## AudioStreamPlaybackOpus (decodifica na hora do push) -> AudioStreamPlayer3D.
## Nenhum microfone é aberto e nada é gravado.

const EXTENSION_PATH: String = "res://addons/twovoip/twovoip.gdextension"
const RATE: int = 48000
const CHUNK: int = 960  # 20 ms a 48 kHz
const PACKETS: int = 50  # 1 s de som
const TONE_HZ: float = 220.0
## O maior pacote que o encontro aceita (MeetingProtocol.MAX_PACKET_BYTES).
const MAX_MEETING_PACKET: int = 4096
const BUS_NAME: String = "CheckVoiceSpike"

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame

	print("\n== O addon carrega ==")
	_check("a extensão do TwoVoIP está carregada", GDExtensionManager.is_extension_loaded(EXTENSION_PATH))
	for name: String in ["TwovoipOpusEncoder", "AudioStreamOpus", "AudioStreamPlaybackOpus"]:
		_check("a classe %s existe" % name, ClassDB.class_exists(name))
	if failures > 0:
		_finish()
		return

	print("\n== Codificar (sem microfone) ==")
	# A limpeza de ruído (RNNoise) e o ganho automático, que a 21.8 vai usar na fala.
	var speech := TwovoipOpusEncoder.new()
	_check("o codificador de fala inicia (48 kHz, mono, RNNoise, ganho automático)",
			speech.initialize(RATE, RATE, 1, TwovoipOpusEncoder.DENOISER_RNNOISE, TwovoipOpusEncoder.AGC_APPLIED, CHUNK) == OK
			and speech.create_opus_encoder(16000, 5, true))
	# A ida e volta usa o caminho sem limpeza: o RNNoise abafa um tom puro (para
	# ele, tom constante é ruído), e o teste quer comparar o som que entrou com o que saiu.
	var encoder := TwovoipOpusEncoder.new()
	var error: int = encoder.initialize(RATE, RATE, 1, TwovoipOpusEncoder.DENOISER_DISABLED,
			TwovoipOpusEncoder.AGC_DISABLED, CHUNK)
	_check("o codificador simples inicia (48 kHz, mono)", error == OK)
	_check("o codificador pede 960 amostras por quadro de 20 ms", encoder.get_required_input_chunk_size() == CHUNK)
	_check("o Opus abre a 16 kbit/s", encoder.create_opus_encoder(16000, 5, true))
	_check("configuração inválida é recusada sem derrubar", TwovoipOpusEncoder.new().initialize(RATE, 44100, 1, 0, 0, CHUNK) != OK)

	var packets: Array[PackedByteArray] = []
	var total_bytes: int = 0
	var biggest: int = 0
	var phase: float = 0.0
	for c in PACKETS:
		var frames := PackedVector2Array()
		frames.resize(CHUNK)
		for i in CHUNK:
			var value: float = 0.4 * sin(phase)
			phase = fmod(phase + TAU * TONE_HZ / RATE, TAU)
			frames[i] = Vector2(value, value)
		encoder.process_chunk(frames)
		# o prefixo de 2 bytes é o número do quadro (o mesmo formato do TwoVoIP)
		var packet: PackedByteArray = encoder.encode_chunk(PackedByteArray([c % 256, 0]), 0)
		packets.append(packet)
		total_bytes += packet.size()
		biggest = maxi(biggest, packet.size())
	_check("saem %d pacotes, nenhum vazio" % PACKETS, packets.size() == PACKETS and packets.all(func(p: PackedByteArray) -> bool: return p.size() > 2))
	_check("cada pacote cabe no encontro (%d bytes no maior; limite %d)" % [biggest, MAX_MEETING_PACKET], biggest < MAX_MEETING_PACKET)
	_check("1 s de voz custa menos de 4 KB (%d bytes)" % total_bytes, total_bytes < 4000)

	print("\n== Decodificar e tocar ==")
	var bus: int = AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, BUS_NAME)
	AudioServer.set_bus_mute(bus, true)  # o teste não faz barulho
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 2.0
	AudioServer.add_bus_effect(bus, capture)

	var holder := Node3D.new()
	root.add_child(holder)
	var camera := Camera3D.new()
	holder.add_child(camera)
	camera.current = true
	var stream := AudioStreamOpus.new()
	stream.opus_sample_rate = RATE
	stream.opus_channels = 1
	stream.buffer_length = 2.0
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = BUS_NAME
	holder.add_child(player)  # na posição da câmera: sem queda de volume
	player.play()
	var playback := player.get_stream_playback() as AudioStreamPlaybackOpus
	_check("o AudioStreamPlayer3D cria um AudioStreamPlaybackOpus", playback != null)
	if playback == null:
		_finish()
		return

	var all_right_size: bool = true
	for packet in packets:
		if playback.push_opus_packet(packet, 2, 0) != CHUNK:
			all_right_size = false
	_check("cada pacote decodifica em 960 amostras", all_right_size)
	_check("a fila tem 1 s de som (%d amostras)" % playback.queue_length_frames(), playback.queue_length_frames() == PACKETS * CHUNK)
	_check("sem erro de decodificação", playback.get_decode_errors() == 0)

	print("\n== Pacote estranho não derruba ==")
	var queued: int = playback.queue_length_frames()
	var bad: Array[PackedByteArray] = [
		PackedByteArray([0, 0]),  # só o prefixo
		PackedByteArray([0, 0, 0x03, 0x00]),  # Opus "código 3" com zero quadros: inválido
		PackedByteArray([1]),  # menor que o prefixo
	]
	var all_refused: bool = true
	for packet in bad:
		if playback.push_opus_packet(packet, 2, 0) >= 0:
			all_refused = false
	_check("os pacotes inválidos são recusados", all_refused)
	_check("a recusa conta como erro e não mexe na fila", playback.get_decode_errors() == bad.size() and playback.queue_length_frames() == queued)

	print("\n== O som decodificado sai do mixer ==")
	# O tocador começa pausado; mark_end_opus_stream(true) solta o som.
	capture.clear_buffer()
	playback.mark_end_opus_stream(true)
	var heard := PackedVector2Array()
	var start_ms: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start_ms < 3000 and heard.size() < RATE / 2:
		await process_frame
		heard.append_array(capture.get_buffer(capture.get_frames_available()))
	if AudioServer.get_driver_name() == "Dummy" and heard.is_empty():
		print("  (o mixer de mentira desta máquina não tocou nada; parte pulada)")
	else:
		var peak: float = 0.0
		var crossings: int = 0
		var start: int = mini(4800, heard.size() / 4)  # pula o começo (o Opus aquece)
		for i in range(start, heard.size()):
			peak = maxf(peak, absf(heard[i].x))
			if i > start and (heard[i - 1].x < 0.0) != (heard[i].x < 0.0):
				crossings += 1
		var seconds: float = float(heard.size() - start) / AudioServer.get_mix_rate()
		var frequency: float = crossings / 2.0 / maxf(seconds, 0.001)
		_check("o som sai com a força que entrou (pico %.2f; entrou 0.40)" % peak, peak > 0.3 and peak < 0.5)
		_check("e é o mesmo tom: %.0f Hz (gerado: %.0f Hz)" % [frequency, TONE_HZ], absf(frequency - TONE_HZ) < 15.0)

	# solta tudo o que é do addon antes de sair (senão a Godot avisa de "vazamento":
	# a extensão descarrega antes de o mixer soltar o tocador)
	playback = null
	stream = null
	encoder = null
	speech = null
	player.stop()
	holder.queue_free()
	# o mixer solta o tocador na próxima mistura, numa linha à parte: espera um pouco
	var stop_ms: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - stop_ms < 200:
		await process_frame
	AudioServer.remove_bus(AudioServer.get_bus_index(BUS_NAME))
	_finish()


func _finish() -> void:
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
