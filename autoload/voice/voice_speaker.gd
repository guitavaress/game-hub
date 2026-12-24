class_name VoiceSpeaker
extends Node3D
## O ALTO-FALANTE DE UMA PESSOA (Fase 21.8): toca a voz dela no lugar onde ele
## estiver (o RemoteAvatar o prende na cabeça). O volume cai com a distância
## até quem ouve (AudioStreamPlayer3D: -6 dB a cada vez que a distância dobra,
## a partir de UNIT_SIZE metros, e ainda um sumiço em linha reta até o silêncio
## em MAX_DISTANCE: a 4 m, uns -8 dB; a 8 m, uns -16 dB), no barramento "Voz".
##
## Quem cria é o autoload Voice; quem usa só o pendura num lugar. Fora da árvore
## ele não toca nada (e joga fora o que chega).
##
## A fila (o "jitter buffer"): os pacotes chegam fora do ritmo e às vezes fora
## de ordem. push(quadro, bytes) guarda cada um pelo número do quadro e entrega
## ao decodificador em ordem. O som só começa com TARGET_PACKETS pacotes na fila
## (60 ms); se a fila passa de TARGET_PACKETS + EXTRA_PACKETS (o outro lado
## travou e mandou vários juntos), o pacote novo é jogado fora, para o atraso
## não crescer. Quando faltam um ou dois pedaços e os seguintes já chegaram, o
## decodificador inventa o que falta (perda). Um salto grande no número do
## quadro é uma fala nova (a porta do outro lado fechou e abriu).
##
## O que chega da rede não é de confiança: os bytes só passam pelo Opus, que é
## feito para isso (pacote inválido vira um erro contado, não um travamento).
## Nada é gravado.
##
## A força da voz (Fase 25.6): get_level() diz, de 0 a 1, quão forte é o que está
## saindo AGORA (o que o mixer acabou de tocar, e não o que chegou e ainda espera
## na fila). É o que mexe a boca de quem fala.

const BUS_NAME: StringName = &"Voz"
const OPUS_RATE: int = 48000
const CHUNK: int = 960
## A voz cai 6 dB a cada vez que a distância dobra, a partir daqui (m).
const UNIT_SIZE: float = 2.0
## Mais longe que isto, não se ouve (m). A sala tem 9 x 7 m.
const MAX_DISTANCE: float = 20.0
## Quantos pacotes esperar antes de tocar (60 ms).
const TARGET_PACKETS: int = 3
## Acima da meta, quantos pacotes a fila aceita antes de jogar fora.
const EXTRA_PACKETS: int = 2
## Um salto maior que isto no número do quadro é uma fala nova (0,5 s; a porta
## de quem fala fica aberta esse tempo depois da última fala).
const NEW_TALK_GAP: int = 25
## Um pedaço que falta é dado como perdido quando tantos depois dele já chegaram.
const LOSS_WAIT: int = 2
## No máximo tantos pedaços inventados seguidos (o resto é pulado).
const MAX_CONCEAL: int = 2
const MAX_PACKET_BYTES: int = 512
const FRAME_COUNT: int = 65536
## Quantos números de quadro guardar para o teste (get_fed_frames).
const FED_LOG: int = 64
## O pico (em dB) que ainda não mexe a boca, e o que já a abre toda. A fala comum
## fica entre os dois: a voz baixa mexe, e o grito não passa de 1.
const LEVEL_FLOOR_DB: float = -40.0
const LEVEL_FULL_DB: float = -8.0
## Quanto (s) a força vale sem medida nova. O decodificador só mede quando o mixer
## pede som, em blocos (até uns 90 ms), e ler a medida a zera.
const LEVEL_HOLD: float = 0.12

var _player: AudioStreamPlayer3D
var _playback: AudioStreamPlaybackOpus
var _started: bool = false
var _has_next: bool = false
var _next: int = 0
var _pending: Dictionary[int, PackedByteArray] = {}
var _stats: Dictionary[String, int] = {"received": 0, "late": 0, "dropped": 0, "lost": 0, "fed": 0}
var _fed_frames: Array[int] = []
var _level: float = 0.0
var _level_left: float = 0.0


func _init() -> void:
	# Toca também com o jogo pausado (o menu, o mapa e a busca pausam): a
	# conversa não para enquanto alguém mexe na tela Encontro.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var stream := AudioStreamOpus.new()
	stream.opus_sample_rate = OPUS_RATE
	stream.opus_channels = 1
	stream.buffer_length = 1.0
	_player = AudioStreamPlayer3D.new()
	_player.name = "Player"
	_player.stream = stream
	_player.bus = BUS_NAME
	_player.unit_size = UNIT_SIZE
	_player.max_distance = MAX_DISTANCE
	add_child(_player)
	# A cada vez que entra na árvore (o tocador entra junto, depois deste nó).
	_player.tree_entered.connect(_start_playing)


## Ao sair da árvore, para de tocar: o mixer solta o tocador antes de o nó sumir
## (senão, ao fechar o hub, a Godot avisa de "vazamento").
func _exit_tree() -> void:
	stop()


func _process(delta: float) -> void:
	if _playback == null:
		return
	_measure(delta)
	if _started and _playback.queue_length_frames() == 0:
		# A fila secou (a fala acabou ou travou): o que sobrou entra em ordem, e
		# o som espera a fila encher de novo.
		_restart()
		_flush_pending()


## Um pedaço da voz: o número do quadro (0 a 65535) e o pacote Opus.
func push(frame: int, bytes: PackedByteArray) -> void:
	if _playback == null or frame < 0 or frame >= FRAME_COUNT \
			or bytes.is_empty() or bytes.size() > MAX_PACKET_BYTES:
		return
	_stats["received"] += 1
	if not _has_next:
		_has_next = true
		_next = frame
	var ahead := _distance(frame, _next)
	if ahead < 0:
		if ahead < -NEW_TALK_GAP:
			_new_talk(frame)  # deu a volta, ou o outro lado recomeçou a contar
		else:
			_stats["late"] += 1  # chegou depois da vez dele
			return
	elif ahead > NEW_TALK_GAP:
		_new_talk(frame)
	_pending[frame] = bytes
	_drain()


## Para de tocar e esvazia tudo (o Voice chama antes de soltar; sair da árvore também).
func stop() -> void:
	if _player.playing:
		_player.stop()
	_playback = null
	_started = false
	_has_next = false
	_pending.clear()
	_level = 0.0
	_level_left = 0.0


## A força (0 a 1) do que se ouve agora; 0 no silêncio, com a fila vazia e parado.
func get_level() -> float:
	return _level


## Um pico do som (amplitude, 1 = o máximo) vira a força de 0 a 1, em decibéis:
## o ouvido (e a boca) sentem a voz assim. O microfone usa a mesma conta.
static func level_of(peak: float) -> float:
	if not is_finite(peak) or peak <= 0.0:
		return 0.0
	return clampf(inverse_lerp(LEVEL_FLOOR_DB, LEVEL_FULL_DB, linear_to_db(peak)), 0.0, 1.0)


func _measure(delta: float) -> void:
	var peak := _playback.get_chunk_max()
	if peak > 0.0:
		_level = level_of(peak)
		_level_left = LEVEL_HOLD
	elif _level_left > 0.0:
		_level_left -= delta
		if _level_left <= 0.0:
			_level = 0.0


## O tocador 3D (para o teste conferir o barramento e a distância).
func get_player() -> AudioStreamPlayer3D:
	return _player


## Quantos pacotes de 20 ms estão na fila do decodificador.
func get_queue_packets() -> float:
	return float(_playback.queue_length_frames()) / CHUNK if _playback != null else 0.0


## Já está tocando (a fila encheu)?
func is_playing_voice() -> bool:
	return _started


## Os números: received, late (atrasado), dropped (fila cheia), lost (inventado), fed.
func get_stats() -> Dictionary:
	return _stats.duplicate()


## Os últimos quadros entregues ao decodificador, em ordem (-1 = inventado).
func get_fed_frames() -> Array[int]:
	return _fed_frames.duplicate()


## O tocador do TwoVoIP começa pausado: toca já, mas só solta o som com a fila cheia.
func _start_playing() -> void:
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamPlaybackOpus
	_started = false
	_has_next = false
	_pending.clear()


## Entrega em ordem o que dá. Se o próximo não chegou, mas LOSS_WAIT depois dele
## já estão aqui, ele se perdeu: o decodificador inventa até MAX_CONCEAL pedaços
## e o resto da lacuna é pulado.
func _drain() -> void:
	var concealed := 0
	while not _pending.is_empty():
		if _pending.has(_next):
			_feed(_pending[_next], _next, false)
			_pending.erase(_next)
			_next = (_next + 1) % FRAME_COUNT
			concealed = 0
			continue
		if _pending.size() < LOSS_WAIT:
			return
		var first := _first_pending()
		if concealed < MAX_CONCEAL:
			# O próximo pacote ajuda o Opus a inventar o pedaço que falta.
			_feed(_pending[first], -1, true)
			_stats["lost"] += 1
			concealed += 1
			_next = (_next + 1) % FRAME_COUNT
		else:
			_next = first


## Sem esperar: tudo o que está guardado, em ordem, pulando as lacunas.
func _flush_pending() -> void:
	while not _pending.is_empty():
		var first := _first_pending()
		_feed(_pending[first], first, false)
		_pending.erase(first)
		_next = (first + 1) % FRAME_COUNT


## O guardado mais perto (à frente) do próximo esperado.
func _first_pending() -> int:
	var best := -1
	var best_ahead := FRAME_COUNT
	for frame: int in _pending:
		var ahead := _distance(frame, _next)
		if ahead >= 0 and ahead < best_ahead:
			best = frame
			best_ahead = ahead
	if best == -1:
		best = _pending.keys()[0]
	return best


## Uma fala nova: o que estava guardado entra antes, e a contagem recomeça aqui.
func _new_talk(frame: int) -> void:
	_flush_pending()
	_next = frame


## Põe um pedaço no decodificador (ou, com conceal, inventa o que falta usando
## o pacote seguinte). Com a fila cheia demais, joga fora.
func _feed(bytes: PackedByteArray, frame: int, conceal: bool) -> void:
	if _playback == null:
		return
	if _started and _playback.queue_length_frames() > (TARGET_PACKETS + EXTRA_PACKETS) * CHUNK:
		_stats["dropped"] += 1
		return
	if _playback.push_opus_packet(bytes, 0, 1 if conceal else 0) < 0:
		return  # o Opus recusou (pacote inválido): ele mesmo conta o erro
	_stats["fed"] += 1
	_fed_frames.append(frame)
	if _fed_frames.size() > FED_LOG:
		_fed_frames.pop_front()
	if not _started and _playback.queue_length_frames() >= TARGET_PACKETS * CHUNK:
		_playback.mark_end_opus_stream(true)  # solta o som
		_started = true


## Marca o fim do que está na fila e volta a esperar TARGET_PACKETS novos.
func _restart() -> void:
	_playback.mark_end_opus_stream(false)
	_started = false


## Quantos quadros "a" está à frente de "b" (negativo = atrás), dando a volta em 65536.
static func _distance(a: int, b: int) -> int:
	var d := (a - b) % FRAME_COUNT
	if d < 0:
		d += FRAME_COUNT
	if d >= FRAME_COUNT / 2:
		d -= FRAME_COUNT
	return d
