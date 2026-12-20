extends SceneTree
## MEDIDA DA VOZ NA CASA (Fase 21.8): quanto a voz custa no quadro do jogo.
##
## Monta a cidade (biblioteca de verdade), entra em casa e mede dois trechos
## iguais, parado olhando a sala:
##   1. a casa vazia;
##   2. a casa com 3 vozes tocando ao mesmo tempo (3 alto-falantes alimentados
##      por pacotes prontos, 50 por segundo cada, como 3 visitantes falando sem
##      parar) e a captura comprimindo com a limpeza de ruído (RNNoise e ganho),
##      com um som gerado no lugar do microfone.
## Imprime linhas MEDIDA_VOZ (sem nada pessoal): o quadro médio e o p99 de
## cada trecho, o custo da voz na linha principal (empurrar os pacotes, que
## decodifica, e entregar o som à captura) e o da linha da captura.
##
## O vsync fica desligado durante a medida (volta no fim).
##
## Uso (na raiz do projeto, COM janela, pela fila da Godot):
##   bash tools/com_trava.sh "$GODOT" --path . -s tools/medir_voz_casa.gd -- [qualidade] [segundos]
## qualidade: leve, media ou alta (padrão alta); segundos por trecho (padrão 10).
## Nenhum microfone é aberto e nada é gravado. A qualidade do config.cfg volta no fim.

const Capture := preload("res://autoload/voice/voice_capture.gd")
const Speaker := preload("res://autoload/voice/voice_speaker.gd")

const RATE: int = 48000
const CHUNK: int = 960
const VOICES: int = 3
## Pacotes prontos por voz (5 s de som, repetidos).
const PACKETS: int = 250

var _phase: float = 0.0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var quality := String(args[0]) if args.size() > 0 else "alta"
	var seconds := float(args[1]) if args.size() > 1 else 10.0
	var config := root.get_node("AppConfig")
	var original_quality: String = config.get_quality()
	config.set_quality(quality)
	load("res://tests/quiet_friends.gd").install(root)

	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	var player: Node3D = city.get_node("Player")
	var home: Node3D = city.get_home()
	player.teleport_to(home.get_spawn_transform())
	player.set_indoors(home.get_environment(), home.get_camera_attributes())
	await _wait(3.0)

	var packets := await _make_packets()
	# O som que a captura recebe já sai pronto (gerar em GDScript custaria mais
	# que a voz e entraria na conta da linha principal).
	var chunks: Array[PackedVector2Array] = []
	for i in 50:
		chunks.append(_tone(CHUNK))
	# Sem vsync durante a medida: o quadro mostra o custo de verdade, e não a espera da tela.
	var vsync := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _wait(1.0)
	print("MEDIDA_VOZ_AMBIENTE qualidade=%s janela=%s driver=%s mix=%d" % [quality, str(root.size),
			AudioServer.get_driver_name(), int(AudioServer.get_mix_rate())])

	var empty := await _measure(seconds, Callable())

	# As 3 vozes: na sala, a 2, 3 e 4 m de quem está ouvindo.
	var speakers: Array[Node3D] = []
	var eye: Vector3 = player.global_position
	var ahead: Vector3 = -player.global_basis.z
	for i in VOICES:
		var speaker: Node3D = Speaker.new()
		home.add_child(speaker)
		speaker.global_position = eye + ahead * (2.0 + i) + Vector3.UP * 1.5 + player.global_basis.x * (i - 1)
		speakers.append(speaker)
	var capture: RefCounted = Capture.new()
	capture.use_microphone = false
	capture.clean = true
	capture.start()
	var state := {"due": 0.0, "frame": 0, "sent": 0, "main_us": []}
	var work_before: Vector2i = capture.get_work()
	var tick := func(delta: float) -> void:
		var start := Time.get_ticks_usec()
		state["due"] += delta
		while state["due"] >= 0.02:
			state["due"] -= 0.02
			var frame: int = state["frame"]
			for i in VOICES:
				speakers[i].push(frame & 0xFFFF, packets[(frame + i * 37) % packets.size()])
			capture.feed(chunks[frame % chunks.size()])
			state["frame"] = frame + 1
		state["sent"] += capture.take_packets().size()
		(state["main_us"] as Array).append(Time.get_ticks_usec() - start)
	var busy := await _measure(seconds, tick)
	var work: Vector2i = capture.get_work() - work_before
	capture.stop()

	var queued := 0.0
	var dropped := 0
	var lost := 0
	for speaker in speakers:
		queued += speaker.get_queue_packets()
		dropped += int(speaker.get_stats()["dropped"])
		lost += int(speaker.get_stats()["lost"])
		speaker.stop()
		speaker.queue_free()

	_report("casa_vazia", empty, [])
	_report("casa_3_vozes", busy, state["main_us"])
	var main_us: Array = state["main_us"]
	print("MEDIDA_VOZ linha_principal: média=%.3f ms/quadro p99=%.3f ms/quadro (empurrar %d pacotes de %d vozes e entregar o som à captura)" % [
			_mean(main_us) / 1000.0, _p99(main_us) / 1000.0, int(state["frame"]) * VOICES, VOICES])
	print("MEDIDA_VOZ linha_da_captura: %.3f ms por pedaço de 20 ms (RNNoise + ganho + Opus 16 kbit/s), %d pedaços" % [
			float(work.x) / maxf(1.0, float(work.y)) / 1000.0, work.y])
	print("MEDIDA_VOZ fila: %.1f pacotes por voz no fim; jogados fora=%d; inventados=%d" % [queued / VOICES, dropped, lost])
	print("MEDIDA_VOZ diferença: quadro médio %+.3f ms (%+.1f%%), fps %.1f -> %.1f" % [
			_mean(busy) * 1000.0 - _mean(empty) * 1000.0, (_mean(busy) / _mean(empty) - 1.0) * 100.0,
			1.0 / _mean(empty), 1.0 / _mean(busy)])

	DisplayServer.window_set_vsync_mode(vsync)
	config.set_quality(original_quality)
	city.queue_free()
	await _wait(0.3)
	quit()


## Mede "seconds" de quadros (o tempo entre um quadro e o seguinte). Se "tick"
## tiver, ele roda a cada quadro com o delta.
func _measure(seconds: float, tick: Callable) -> Array:
	var deltas: Array = []
	var last := Time.get_ticks_usec()
	var start := last
	while Time.get_ticks_usec() - start < int(seconds * 1000000.0):
		await process_frame
		var now := Time.get_ticks_usec()
		var delta := (now - last) / 1000000.0
		last = now
		if tick.is_valid():
			tick.call(delta)
		deltas.append(delta)
	return deltas


## Comprime 5 s de um som de voz de mentira (um tom que varia), sem limpeza.
func _make_packets() -> Array[PackedByteArray]:
	var encoder: RefCounted = Capture.new()
	encoder.use_microphone = false
	encoder.clean = false
	encoder.start()
	var packets: Array[PackedByteArray] = []
	for i in PACKETS:
		encoder.feed(_tone(CHUNK))
		var start := Time.get_ticks_msec()
		var got: Array = []
		while got.is_empty() and Time.get_ticks_msec() - start < 1000:
			got = encoder.take_packets()
			if got.is_empty():
				await process_frame
		for item: Array in got:
			packets.append(item[1])
	encoder.stop()
	return packets


func _tone(frames: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(frames)
	for i in frames:
		var value := 0.3 * sin(_phase) * (0.6 + 0.4 * sin(_phase * 0.013))
		_phase = fmod(_phase + TAU * 180.0 / RATE, TAU * 1000.0)
		out[i] = Vector2(value, value)
	return out


func _report(label: String, deltas: Array, _extra: Array) -> void:
	print("MEDIDA_VOZ %s: quadros=%d quadro_médio=%.2f ms p99=%.2f ms pior=%.2f ms fps=%.1f" % [
			label, deltas.size(), _mean(deltas) * 1000.0, _p99(deltas) * 1000.0, _max(deltas) * 1000.0,
			1.0 / maxf(_mean(deltas), 0.000001)])


func _mean(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for value: float in values:
		total += value
	return total / values.size()


func _p99(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return float(sorted[mini(sorted.size() - 1, int(sorted.size() * 0.99))])


func _max(values: Array) -> float:
	var best := 0.0
	for value: float in values:
		best = maxf(best, value)
	return best


func _wait(seconds: float) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int(seconds * 1000.0):
		await process_frame
