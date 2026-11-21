extends Node
## Voice: a voz no encontro (Fase 21.8, autoload).
##
## O microfone: começa FECHADO, sempre (em toda abertura do hub e em todo
## encontro novo: o estado dele nunca vai para o config.cfg). Só abre com um
## encontro ativo (a casa aberta ou de visita) e fecha sozinho quando o encontro
## acaba, quando um jogo abre e quando o hub fecha. A tecla da ação "voice_mic"
## (T, ou ↑ no controle) liga e desliga; fora do encontro ela não faz nada.
## Enquanto ele está aberto, sai um pacote a cada 20 ms de fala (o silêncio não
## manda nada) pelo Meeting.send_voice.
##
## A voz dos outros: um VoiceSpeaker por pessoa (speaker_for), que quem desenha
## a pessoa (o RemoteAvatar) pendura na cabeça dela. O Meeting entrega cada
## pedaço (peer_voice) e o Voice passa ao alto-falante dela. Quem sai do
## encontro perde o alto-falante.
##
## O barramento "Voz" (o volume da voz, em Esc › Configurações › Som e vídeo) é
## criado aqui, em código, depois dos do default_bus_layout.tres; o volume vem
## do config.cfg ([audio] voice_volume) pelo AppConfig.
##
## Não conhece casa nem mundo (regra 1): fala com o Meeting por sinais e
## chamadas. Só a pasta autoload/voice/ fala com o TwoVoIP.
##
## Privacidade: nada da voz é gravado (nem em arquivo, nem na pasta de dados
## do usuário, nem no log), e nenhum aviso leva nível do som, endereço ou nome.

## O microfone abriu ou fechou.
signal mic_changed(open: bool)
## Algo deu errado (1ª linha = título do aviso, o resto = o que fazer).
signal problem(message: String)

const BUS_NAME: StringName = &"Voz"
const MIC_ACTION: StringName = &"voice_mic"
## Os estados do encontro em que o microfone pode abrir (Meeting.State: HOSTING e VISITING).
const LIVE_STATES: Array[int] = [1, 3]

## O encontro (o autoload Meeting, achado no _ready; o teste troca por use_meeting).
var _meeting: Object
var _capture := VoiceCapture.new()
var _mic_open: bool = false
## id -> VoiceSpeaker. Sem tipo fixo: quem pendura pode soltar (e apagar) o nó.
var _speakers: Dictionary = {}
var _sent: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_bus()
	AppConfig.apply_volumes()
	use_meeting(get_node_or_null("/root/Meeting"))
	# Um jogo abrindo esconde o hub (e o aviso do microfone): fecha antes.
	GameLauncher.launch_started.connect(func(_app_id: int, _source: Node) -> void: set_mic_open(false))


## Fechar o hub fecha o microfone (e espera a linha da captura acabar).
func _exit_tree() -> void:
	set_mic_open(false)
	_clear_speakers()


## O barramento "Voz", depois dos outros, mandando para o Master. Devolve o índice.
static func ensure_bus() -> int:
	var index := AudioServer.get_bus_index(BUS_NAME)
	if index == -1:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, BUS_NAME)
		AudioServer.set_bus_send(index, &"Master")
	return index


## Liga a voz a outro encontro (o teste usa uma MeetingSession). O microfone
## fecha e os alto-falantes do encontro antigo saem.
func use_meeting(meeting: Object) -> void:
	set_mic_open(false)
	_clear_speakers()
	if _meeting != null:
		for pair: Array in [["state_changed", _on_state_changed], ["peer_left", _on_peer_left],
				["peer_voice", _on_peer_voice]]:
			if _meeting.is_connected(pair[0], pair[1]):
				_meeting.disconnect(pair[0], pair[1])
	_meeting = meeting
	if _meeting == null:
		return
	_meeting.connect("state_changed", _on_state_changed)
	_meeting.connect("peer_left", _on_peer_left)
	_meeting.connect("peer_voice", _on_peer_voice)


## Troca a captura (o teste e a medida usam uma com som gerado). O microfone fecha antes.
func use_capture(capture: VoiceCapture) -> void:
	set_mic_open(false)
	_capture = capture


# --- O microfone ---------------------------------------------------------------

func is_mic_open() -> bool:
	return _mic_open


## Há encontro (a casa aberta ou de visita): o microfone pode abrir.
func can_open_mic() -> bool:
	return _meeting != null and int(_meeting.call("get_state")) in LIVE_STATES


## Abre ou fecha o microfone. Devolve false se não deu para abrir (sem encontro,
## ou o sistema não deixou).
func set_mic_open(open: bool) -> bool:
	if open == _mic_open:
		return true
	if open:
		if not can_open_mic():
			return false
		if not _capture.start():
			problem.emit("O microfone não abriu\nConfira se há um microfone ligado e se o sistema deixa o Game Hub usá-lo.")
			return false
		_mic_open = true
	else:
		_capture.stop()
		_mic_open = false
	mic_changed.emit(_mic_open)
	return true


func toggle_mic() -> bool:
	return set_mic_open(not _mic_open)


## Quantos pedaços de voz saíram desde que o hub abriu (para o teste e a medida).
func get_sent_count() -> int:
	return _sent


## Quanto a linha da captura trabalhou: Vector2i(µs no total, pedaços).
func get_capture_work() -> Vector2i:
	return _capture.get_work()


func _process(_delta: float) -> void:
	if not _mic_open:
		return
	if not can_open_mic():
		set_mic_open(false)
		return
	_capture.poll()
	for packet: Array in _capture.take_packets():
		_meeting.call("send_voice", packet[0], packet[1])
		_sent += 1


## A tecla do microfone: só com encontro e com o jogo andando (no menu, o botão
## da tela Encontro faz o mesmo). Com uma tela de botões ou um campo de texto
## em foco, ela não vale: o ↑ do controle também anda nas listas, e uma lista
## no topo não pode abrir o microfone sem querer.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not InputMap.has_action(MIC_ACTION) or not event.is_action_pressed(MIC_ACTION):
		return
	if get_tree().paused or not can_open_mic() or get_viewport().gui_get_focus_owner() != null:
		return
	toggle_mic()
	get_viewport().set_input_as_handled()


# --- A voz dos outros ----------------------------------------------------------

## O alto-falante da pessoa "id" (cria um, se ela ainda não tiver). Quem desenha
## a pessoa o pendura onde a voz deve sair (a cabeça); fora da árvore, ele não toca.
func speaker_for(id: int) -> Node3D:
	var speaker: Variant = _speakers.get(id)
	if speaker == null or not is_instance_valid(speaker):
		var created := VoiceSpeaker.new()
		created.name = "Voice%d" % id
		_speakers[id] = created
		return created
	return speaker


## Quantas pessoas têm alto-falante agora (para o teste).
func get_speaker_count() -> int:
	var count := 0
	for speaker: Variant in _speakers.values():
		if speaker != null and is_instance_valid(speaker):
			count += 1
	return count


func _on_peer_voice(id: int, frame: int, bytes: PackedByteArray) -> void:
	var speaker: Variant = _speakers.get(id)
	if speaker != null and is_instance_valid(speaker):
		(speaker as VoiceSpeaker).push(frame, bytes)


func _on_peer_left(id: int) -> void:
	_free_speaker(id)


func _on_state_changed() -> void:
	if not can_open_mic():
		set_mic_open(false)
	if _meeting == null or int(_meeting.call("get_state")) == 0:
		_clear_speakers()


func _free_speaker(id: int) -> void:
	var speaker: Variant = _speakers.get(id)
	_speakers.erase(id)
	if speaker == null or not is_instance_valid(speaker):
		return
	var node := speaker as VoiceSpeaker
	node.stop()
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.queue_free()


func _clear_speakers() -> void:
	for id: int in _speakers.keys():
		_free_speaker(id)
