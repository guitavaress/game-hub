class_name VoiceCapture
extends RefCounted
## A CAPTURA DA VOZ (Fase 21.8): abre e fecha o microfone, comprime a fala e
## entrega os pacotes prontos. Quem manda pela rede é o autoload Voice.
##
## O caminho: microfone (AudioServer) -> pedaços de 20 ms -> uma linha à parte
## (Thread) limpa o ruído (RNNoise), acerta o volume (ganho automático) e
## comprime (Opus a 16 kbit/s) -> pacotes [quadro, bytes] -> take_packets().
##
## Só sai pacote quando há fala: o RNNoise diz a chance de ser voz em cada
## pedaço; acima de SPEECH_THRESHOLD, a "porta" abre e fica aberta por
## HOLD_FRAMES (0,5 s) depois da última fala. Os PRE_ROLL pedaços de antes da
## porta abrir vão junto, para o começo da palavra não sumir. Os números dos
## quadros seguem contando no silêncio: quem toca vê o salto e sabe que é uma
## fala nova.
##
## Privacidade: nada é gravado. Cada pedaço vive só até virar pacote (ou ser
## jogado fora), nada vai para arquivo nem para o log. Do nível do som só sai o
## do último pedaço (get_level, 0 a 1), na memória, para mexer a boca do seu
## corpo (Fase 25.6): não vai para a rede, para o log, para arquivo nem para a
## tela, e não abre microfone nenhum. Fechar (stop) para a linha à parte e joga
## fora o que ainda não saiu.
##
## Sem microfone (use_microphone = false), o som entra por feed(): os testes e a
## medida usam um som gerado. Com clean = false, sem limpeza nem ganho, a porta
## abre pelo pico do som (o RNNoise abafa um tom puro: para ele, é ruído).
##
## Só a pasta autoload/voice/ fala com o TwoVoIP (o check_voice confere).

const OPUS_RATE: int = 48000
## Um pedaço de 20 ms a 48 kHz.
const CHUNK: int = 960
const BITRATE: int = 16000
## De 0 (rápido) a 10 (melhor); o spike mediu a 5.
const COMPLEXITY: int = 5
## A chance de ser voz (RNNoise) a partir da qual a porta abre.
const SPEECH_THRESHOLD: float = 0.5
## Sem limpeza (teste): o pico a partir do qual a porta abre.
const PEAK_THRESHOLD: float = 0.02
## A porta fica aberta por tantos pedaços depois da última fala (0,5 s).
const HOLD_FRAMES: int = 25
## Pedaços de antes da porta abrir que vão junto (40 ms).
const PRE_ROLL: int = 2
## No máximo tantos pedaços esperando a linha à parte (100 ms). O excesso (o
## hub travou) é jogado fora: melhor perder um pedaço do que atrasar a conversa.
const MAX_BACKLOG: int = 5
## O número do quadro dá a volta aqui (2 bytes).
const FRAME_MASK: int = 0xFFFF
## O maior pacote que sai (o encontro aceita até 512; o normal é de 40 a 75).
const MAX_PACKET_BYTES: int = 512

## false = o som entra por feed() (testes e medida); o microfone nem é tocado.
var use_microphone: bool = true
## true = RNNoise e ganho automático (a fala); false = só o Opus.
var clean: bool = true

var _encoder: TwovoipOpusEncoder
var _thread: Thread
var _mutex := Mutex.new()
var _semaphore := Semaphore.new()
## Protegidos pelo _mutex (as duas linhas mexem):
var _running: bool = false
var _input: Array[PackedVector2Array] = []
var _output: Array[Array] = []
var _work_usec: int = 0
var _chunks_done: int = 0
## A força (0 a 1) do último pedaço; 0 com a porta fechada.
var _level: float = 0.0
## Só a linha à parte mexe:
var _frame: int = 0
var _hold: int = 0
var _pre: Array[Array] = []
## Quantas amostras do microfone fazem um pedaço (depende da taxa dele).
var _need: int = CHUNK


## Abre o microfone (ou a fonte de teste) e a linha à parte. false = não abriu.
func start() -> bool:
	if is_running():
		return true
	var input_rate: int = OPUS_RATE
	if use_microphone:
		input_rate = int(AudioServer.get_input_mix_rate())
		if AudioServer.set_input_device_active(true) != OK:
			return false
		# O que estava parado no buffer é de antes de abrir: fora.
		AudioServer.get_input_frames(AudioServer.get_input_frames_available())
	_encoder = _make_encoder(input_rate)
	if _encoder == null:
		if use_microphone:
			AudioServer.set_input_device_active(false)
		return false
	_need = _encoder.get_required_input_chunk_size()
	_frame = 0
	_hold = 0
	_pre.clear()
	_mutex.lock()
	_running = true
	_input.clear()
	_output.clear()
	_mutex.unlock()
	_thread = Thread.new()
	_thread.start(_work)
	return true


## Fecha o microfone, espera a linha à parte acabar e joga fora o que não saiu.
func stop() -> void:
	if use_microphone and _thread != null:
		AudioServer.set_input_device_active(false)
	_mutex.lock()
	var was_running := _running
	_running = false
	_input.clear()
	_level = 0.0
	_mutex.unlock()
	if _thread != null:
		_semaphore.post()
		_thread.wait_to_finish()
		_thread = null
	_mutex.lock()
	_output.clear()
	_mutex.unlock()
	if was_running:
		_encoder = null


func is_running() -> bool:
	_mutex.lock()
	var running := _running
	_mutex.unlock()
	return running


## A cada quadro do jogo: lê o microfone em pedaços e entrega à linha à parte.
func poll() -> void:
	if not use_microphone or not is_running():
		return
	var available: int = AudioServer.get_input_frames_available()
	if available > _need * MAX_BACKLOG:
		# O hub travou e o microfone acumulou: fica só com o mais novo.
		AudioServer.get_input_frames(available - _need * MAX_BACKLOG)
	while AudioServer.get_input_frames_available() >= _need:
		_enqueue(AudioServer.get_input_frames(_need))


## Sem microfone: entrega um pedaço de som (input_chunk_size() amostras).
func feed(frames: PackedVector2Array) -> void:
	if not use_microphone and is_running() and frames.size() == _need:
		_enqueue(frames)


## Quantas amostras fazem um pedaço (960 a 48 kHz).
func input_chunk_size() -> int:
	return _need


## Os pacotes prontos desde a última vez: [[quadro, bytes], ...].
func take_packets() -> Array[Array]:
	_mutex.lock()
	var packets := _output
	_output = []
	_mutex.unlock()
	return packets


## Quanto a linha à parte trabalhou (µs no total) e quantos pedaços fez (para a medida).
func get_work() -> Vector2i:
	_mutex.lock()
	var work := Vector2i(_work_usec, _chunks_done)
	_mutex.unlock()
	return work


## A força (0 a 1) da sua fala no último pedaço; 0 fechada ou em silêncio.
func get_level() -> float:
	_mutex.lock()
	var level := _level
	_mutex.unlock()
	return level


func _enqueue(frames: PackedVector2Array) -> void:
	_mutex.lock()
	_input.append(frames)
	while _input.size() > MAX_BACKLOG:
		_input.pop_front()
	_mutex.unlock()
	_semaphore.post()


func _make_encoder(input_rate: int) -> TwovoipOpusEncoder:
	var encoder := TwovoipOpusEncoder.new()
	var denoiser: int = TwovoipOpusEncoder.DENOISER_RNNOISE if clean else TwovoipOpusEncoder.DENOISER_DISABLED
	var agc: int = TwovoipOpusEncoder.AGC_APPLIED if clean else TwovoipOpusEncoder.AGC_DISABLED
	if encoder.initialize(input_rate, OPUS_RATE, 1, denoiser, agc, CHUNK) != OK:
		return null
	if not encoder.create_opus_encoder(BITRATE, COMPLEXITY, true):
		return null
	return encoder


# --- A linha à parte -------------------------------------------------------------

func _work() -> void:
	while true:
		_semaphore.wait()
		_mutex.lock()
		if not _running:
			_mutex.unlock()
			return
		var chunk := PackedVector2Array()
		var has_chunk := not _input.is_empty()
		if has_chunk:
			chunk = _input.pop_front()
		_mutex.unlock()
		if has_chunk:
			_encode(chunk)


## Um pedaço: limpa, decide se é fala, comprime e (se a porta estiver aberta) entrega.
func _encode(chunk: PackedVector2Array) -> void:
	var start := Time.get_ticks_usec()
	_encoder.process_chunk(chunk)
	var speaking: bool
	if clean:
		speaking = _encoder.get_speech_probability() >= SPEECH_THRESHOLD
	else:
		speaking = _encoder.get_peak() >= PEAK_THRESHOLD
	# Sempre comprime (mesmo no silêncio): o Opus segue o som sem saltos.
	var bytes: PackedByteArray = _encoder.encode_chunk(PackedByteArray(), 0)
	var packet: Array = [_frame, bytes]
	_frame = (_frame + 1) & FRAME_MASK
	var ready: Array[Array] = []
	if speaking:
		if _hold == 0:
			ready.append_array(_pre)  # o começo da palavra
		_pre.clear()
		_hold = HOLD_FRAMES
		ready.append(packet)
	elif _hold > 0:
		_hold -= 1
		ready.append(packet)
	else:
		_pre.append(packet)
		while _pre.size() > PRE_ROLL:
			_pre.pop_front()
	var level := VoiceSpeaker.level_of(_encoder.get_peak()) if speaking or _hold > 0 else 0.0
	var spent := Time.get_ticks_usec() - start
	_mutex.lock()
	_work_usec += spent
	_chunks_done += 1
	if _running:
		_level = level
		for item in ready:
			var data: PackedByteArray = item[1]
			if data.size() >= 1 and data.size() <= MAX_PACKET_BYTES:
				_output.append(item)
		while _output.size() > MAX_BACKLOG * 2:
			_output.pop_front()
	_mutex.unlock()
