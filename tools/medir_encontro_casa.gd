extends SceneTree
## MEDIDA DO ENCONTRO NA CASA (Fase 21.10): a casa com 3 visitantes custa
## quanto, em relação à casa vazia? A meta da fase: no máximo 3% no quadro.
##
## Monta a cidade (biblioteca de verdade), entra em casa e mede dois trechos
## iguais, parado olhando a sala:
##   1. a casa vazia (sem encontro);
##   2. a casa aberta com 3 visitas de verdade: três MeetingSession que entram
##      por 127.0.0.1 com o código, andam em círculo pela sala (a pose segue o
##      ritmo normal do encontro) e falam sem parar (50 pacotes de voz por
##      segundo cada, um som gerado). A casa desenha os 3 avatares (e o reflexo
##      no espelho, se ele estiver à vista), toca as 3 vozes saindo da cabeça de
##      cada um, repassa a voz de cada visita às outras duas e manda a própria
##      pose e a própria voz (uma captura com som gerado no lugar do microfone).
## As três visitas rodam no mesmo processo (num encontro de verdade, cada uma é
## outra máquina): a conta delas entra no quadro, e a medida fica um pouco
## pior que a real.
##
## Imprime linhas MEDIDA_ENCONTRO (sem nada pessoal: nem endereço nem código).
## O vsync fica desligado durante a medida (volta no fim).
##
## Uso (na raiz do projeto, COM janela, pela fila da Godot):
##   bash tools/com_trava.sh "$GODOT" --path . -s tools/medir_encontro_casa.gd -- [qualidade] [segundos] [partes] [quem]
## qualidade: leve, media ou alta (padrão alta); segundos por trecho (padrão 10);
## partes: tudo (padrão), avatares (só as poses, sem voz), voz (só a voz) ou danca (só as
## poses, com os quatro parados nos seus lugares fazendo a Dança 1; Fase 24.12);
## quem: classico (padrão) ou montado (as visitas são pessoas da aba Montar, sempre as mesmas; Fase 25.21).
## Nenhum microfone é aberto e nada é gravado. A qualidade do config.cfg volta no fim.

const Session := preload("res://autoload/meeting/meeting_session.gd")
const Capture := preload("res://autoload/voice/voice_capture.gd")

const RATE: int = 48000
const CHUNK: int = 960
const GUESTS: int = 3
## Pacotes prontos (5 s de som, repetidos).
const PACKETS: int = 250
const LOCAL := "127.0.0.1"
## As cores de cada visita (camisetas diferentes, para ver quem é quem).
const SHIRTS: Array[String] = ["#aa0000", "#00aa00", "#2255cc"]
## O círculo que as visitas fazem na sala (metros) e a velocidade (m/s).
const CIRCLE: float = 1.6
const SPEED: float = 1.4

var _phase: float = 0.0
## O sorteio das visitas montadas; null = as visitas usam o Clássico.
var _people: RefCounted = null


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var quality := String(args[0]) if args.size() > 0 else "alta"
	var seconds := float(args[1]) if args.size() > 1 else 10.0
	var parts := String(args[2]) if args.size() > 2 else "tudo"
	var with_poses := parts != "voz"
	var dancing := parts == "danca"
	var with_voice := parts != "avatares" and not dancing
	if args.size() > 3 and String(args[3]) == "montado":
		_people = load("res://ui/avatar_random.gd").new(2125)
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
	player.set_indoors(true, home.outside_hidden_layers)
	await _wait(3.0)

	var packets := await _make_packets()
	var chunks: Array[PackedVector2Array] = []
	for i in 50:
		chunks.append(_tone(CHUNK))
	var vsync := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _wait(1.0)
	print("MEDIDA_ENCONTRO_AMBIENTE qualidade=%s janela=%s driver=%s partes=%s" % [quality, str(root.size),
			AudioServer.get_driver_name(), parts])

	var empty := await _measure(seconds, Callable())

	# A casa abre num encontro só desta medida (o autoload Meeting fica quieto).
	var visit: Node = home.get_visit()
	var voice: Node = root.get_node("Voice")
	var meeting: Node = root.get_node("Meeting")
	var host: RefCounted = Session.new()
	visit.call("use_meeting", host)
	voice.call("use_meeting", host)
	if host.call("host", 0, _avatar("#444444")) != OK:
		print("MEDIDA_ENCONTRO erro: a casa não abriu")
		quit(1)
		return
	var guests: Array[RefCounted] = []
	for i in GUESTS:
		var guest: RefCounted = Session.new()
		guest.call("join", "%s:%d" % [LOCAL, int(host.call("get_port"))], String(host.call("get_code")), 1,
				_avatar(SHIRTS[i]))
		guests.append(guest)
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 5000:
		_poll(host, guests)
		if int(visit.call("get_visitor_count")) == GUESTS and _all_visiting(guests):
			break
		await process_frame
	print("MEDIDA_ENCONTRO visitas_na_sala=%d" % int(visit.call("get_visitor_count")))

	var capture: RefCounted = Capture.new()
	capture.use_microphone = false
	capture.clean = true
	capture.start()
	var state := {"due": 0.0, "frame": 0, "time": 0.0, "main_us": []}
	var tick := func(delta: float) -> void:
		var begin := Time.get_ticks_usec()
		_poll(host, guests)
		state["time"] += delta
		var time: float = state["time"]
		if with_poses:
			for i in GUESTS:
				guests[i].call("send_pose", _dance(i) if dancing else _walk(time, i))
		state["due"] += delta
		while with_voice and state["due"] >= 0.02:
			state["due"] -= 0.02
			var frame: int = state["frame"]
			for i in GUESTS:
				guests[i].call("send_voice", frame & 0xFFFF, packets[(frame + i * 37) % packets.size()])
			capture.feed(chunks[frame % chunks.size()])
			state["frame"] = frame + 1
		for item: Array in capture.take_packets():
			host.call("send_voice", int(item[0]) & 0xFFFF, item[1])
		(state["main_us"] as Array).append(Time.get_ticks_usec() - begin)
	if dancing:
		player.get_avatar().play_gesture(3)
	# Um pouco de aquecimento: as vozes enchem a fila e os avatares chegam.
	await _measure(2.0, tick)
	(state["main_us"] as Array).clear()
	if dancing:
		var visitors: Array = (visit.get("_visitors") as Dictionary).values()
		print("MEDIDA_ENCONTRO dançando=%d (com o jogador)" % (int(player.get_gesture() == 3)
				+ visitors.filter(func(visitor: Node) -> bool: return visitor.get_body().get_gesture() == 3).size()))
	var busy := await _measure(seconds, tick)
	var speakers := int(voice.call("get_speaker_count"))
	capture.stop()

	_report("casa_vazia", empty)
	_report("casa_3_visitas", busy)
	print("MEDIDA_ENCONTRO vozes_tocando=%d" % speakers)
	# A rede das 4 pontas (a casa e as 3 visitas, todas aqui) e o envio: a parte
	# das visitas não existiria numa máquina só de quem convida.
	print("MEDIDA_ENCONTRO rede_e_envio: média=%.3f ms/quadro (casa + 3 visitas no mesmo processo)" % (
			_mean(state["main_us"]) / 1000.0))
	var change := (_mean(busy) / _mean(empty) - 1.0) * 100.0
	print("MEDIDA_ENCONTRO diferença: quadro médio %+.3f ms (%+.1f%%), fps %.1f -> %.1f; meta: no máximo +3%% -> %s" % [
			(_mean(busy) - _mean(empty)) * 1000.0, change, 1.0 / _mean(empty), 1.0 / _mean(busy),
			"ok" if change <= 3.0 else "ACIMA"])

	for guest in guests:
		guest.call("leave")
	host.call("leave")
	_poll(host, guests)
	await _wait(0.3)
	visit.call("use_meeting", meeting)
	voice.call("use_meeting", meeting)
	DisplayServer.window_set_vsync_mode(vsync)
	config.set_quality(original_quality)
	city.queue_free()
	await _wait(0.3)
	quit()


func _avatar(shirt: String) -> Dictionary:
	if _people != null:
		return _people.call("person").call("to_dict")
	return {"version": 1, "body": "human", "colors": {"skin": "#c68e64", "eyes": "#2b1d14",
			"hair": "#3b2a20", "shirt": shirt, "pants": "#2f3b52"}}


## A pose da visita "i" no tempo "time": um círculo pela sala, cada uma num
## ponto dele, olhando para onde anda.
func _walk(time: float, i: int) -> Dictionary:
	var angle := time * SPEED / CIRCLE + TAU * i / GUESTS
	var spot := Vector3(cos(angle), 0.0, sin(angle)) * CIRCLE
	var ahead := Vector3(-sin(angle), 0.0, cos(angle))
	return {"p": spot, "y": atan2(ahead.x, ahead.z), "v": SPEED, "f": true, "g": 0}


## A pose de quem dança (a Dança 1 é o número 3): parada no lugar dela do círculo.
func _dance(i: int) -> Dictionary:
	return _walk(0.0, i).merged({"v": 0.0, "g": 3}, true)


func _poll(host: RefCounted, guests: Array[RefCounted]) -> void:
	host.call("poll")
	for guest in guests:
		guest.call("poll")


func _all_visiting(guests: Array[RefCounted]) -> bool:
	for guest in guests:
		if int(guest.call("get_state")) != 3:  # MeetingSession.State.VISITING
			return false
	return true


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


func _report(label: String, deltas: Array) -> void:
	print("MEDIDA_ENCONTRO %s: quadros=%d quadro_médio=%.2f ms p99=%.2f ms pior=%.2f ms fps=%.1f" % [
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
