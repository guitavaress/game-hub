extends Node
## InstallWatch: pede instalações à Steam e acompanha cada uma até o fim (autoload).
##
## Por fora:
##   request(app_id)      pede à Steam para instalar (abre a janela dela);
##   state_of(app_id)     como está a instalação (State);
##   progress_of(app_id)  0.0 a 1.0, ou UNKNOWN_PROGRESS ("não sei"; não é 0%);
##   state_changed e progress_changed avisam cada mudança.
##
## Como funciona:
##   1. A cada 2 s, numa thread, lê os appmanifest_<appid>.acf de todas as
##      bibliotecas da Steam. Por isso vê também o download começado direto na
##      Steam, sem o hub. Com o hub dormindo, para; ao acordar, confere tudo.
##   2. PRONTO só vem do bit 4 do StateFlags. Um jogo instalado que se atualiza
##      mantém o bit ligado, e por isso continua pronto.
##   3. A Steam quase não regrava o manifesto durante o download, então a
##      porcentagem é uma ESTIMATIVA:
##        baixado = último valor do manifesto + velocidade do log x tempo desde ele
##      Ela é corrigida a cada valor novo do manifesto, nunca anda para trás e
##      para em ALMOST_DONE (99%) até o bit 4 chegar.
##
## O manifesto e o log são dados de fora: arquivo pela metade, número absurdo ou
## texto estranho não mudam nada (vale a última leitura boa). O hub só os LÊ.
##
## Este sistema NÃO conhece mundos: não sabe o que é porta, casa ou robô.

## O estado desse jogo mudou. Sai uma vez por mudança, na thread principal, e
## state_of/progress_of já respondem o valor novo. No READY, o SteamLibrary já acha
## o jogo (is_installed e get_game_name). O que já estava em andamento
## ou pronto quando o hub abriu NÃO avisa: quem chega pergunta state_of e depois
## escuta.
signal state_changed(app_id: int, state: State)
## O progress_of desse jogo mudou (no máximo uma vez por conferida). Pode vir
## UNKNOWN_PROGRESS (ex.: o download foi cancelado).
signal progress_changed(app_id: int, progress: float)

enum State {
	NONE,         ## não está instalado, e ninguém pediu
	REQUESTED,    ## o hub pediu; falta a pessoa confirmar na janela da Steam
	QUEUED,       ## a Steam aceitou, mas ainda não começou a baixar
	DOWNLOADING,
	PAUSED,       ## começou, e a Steam está parada há 15 s ou mais
	READY,        ## instalado: dá para jogar
}

## "Não sei a porcentagem" (ainda sem velocidade no log, ou nada baixando).
const UNKNOWN_PROGRESS: float = -1.0
## A estimativa para aqui até o jogo ficar pronto ("Quase pronto").
const ALMOST_DONE: float = 0.99

## De quanto em quanto tempo olhamos os arquivos da Steam (segundos).
const CHECK_INTERVAL: float = 2.0
## A Steam faz sozinha pausas de 1 a 4 s; só uma parada deste tamanho é pausa.
const PAUSE_SECONDS: float = 15.0
## Quanto o pedido espera a confirmação na janela da Steam. O hub não fica
## sabendo se a pessoa fechou a janela, então o pedido precisa de um prazo. São
## 3 minutos, o mesmo que o GameLauncher espera com a Steam fechada: dá para ela
## abrir e para a pessoa escolher o disco. Errar para menos não estraga nada: se
## ela confirmar depois, o manifesto aparece e o jogo entra na fila do mesmo jeito.
const REQUEST_TIMEOUT: float = 180.0

## A Steam anota a velocidade a cada 60 s. Cada anotação vale no máximo isto: sem
## outra depois, a conta para, em vez de seguir contando com a rede caída.
const RATE_VALID_SECONDS: float = 65.0
## Acima disso (Mbps) a linha do log está estragada.
const MAX_RATE_MBPS: float = 100000.0
const BYTES_PER_MEGABIT: float = 125000.0
## Do log só lemos o fim: 1 MB são umas duas horas de download.
const LOG_TAIL_BYTES: int = 1024 * 1024
const MAX_RATES: int = 4096
## Um manifesto tem de 1 a 5 KB. Passou disto, não é um manifesto.
const MANIFEST_MAX_BYTES: int = 1024 * 1024
## Números maiores que isto (15 dígitos: mil terabytes) são lixo.
const MAX_DIGITS: int = 15
const MAX_FLAGS: int = 0x7FFFFFFF

## Bits do StateFlags (o 4, "instalado", é o mesmo do SteamLibrary).
const FLAG_UPDATE_REQUIRED: int = 2
const FLAG_UPDATE_STARTED: int = 1024

## O leitor das pastas de biblioteca. O autoload SteamLibrary guarda a lista da
## primeira leitura; aqui precisamos dela nova, porque a pessoa pode criar uma
## biblioteca em outro disco na própria janela de instalação.
const LibraryReader := preload("res://autoload/steam_library.gd")

## O relógio (segundos desde 1970) e a hora em que um arquivo foi gravado. Só os
## testes trocam, antes de pôr o nó na árvore, para adiantar o tempo.
var clock: Callable = Time.get_unix_time_from_system
var mtime_reader: Callable = func(path: String) -> int: return FileAccess.get_modified_time(path)

var _installs: Dictionary[int, Install] = {}
## Os arquivos da Steam. Enquanto _task != -1, só a thread mexe nele.
var _files: SteamFiles = null
var _timer: Timer
var _task: int = -1


func _ready() -> void:
	# ALWAYS: o menu de pausa para a árvore, mas o download continua. Quem manda
	# parar é o HubWindow.is_sleeping (veja _check).
	process_mode = Node.PROCESS_MODE_ALWAYS
	var steam_path: String = SteamLibrary.get_steam_path()
	if steam_path.is_empty():
		return  # sem Steam não há o que vigiar

	# A primeira conferida é na hora, para state_of nunca responder errado.
	_files = SteamFiles.new(steam_path, mtime_reader)
	_files.read()
	_update_installs(false)

	HubWindow.woke_up.connect(_check)
	_timer = Timer.new()
	_timer.wait_time = CHECK_INTERVAL
	_timer.timeout.connect(_check)
	add_child(_timer)
	_timer.start()


func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Pede à Steam para instalar o jogo. Devolve true se o pedido saiu; false se o
## número não serve, se não há Steam ou se o jogo já está pronto ou em andamento.
## Pedir de novo com o estado em REQUESTED abre a janela outra vez e recomeça o
## prazo (a pessoa pode ter fechado a janela sem querer).
func request(app_id: int) -> bool:
	if _files == null or not state_of(app_id) in [State.NONE, State.REQUESTED]:
		return false
	if SteamClient.request_install(app_id) != OK:
		return false
	var install: Install = _installs.get_or_add(app_id, Install.new())
	install.requested_at = clock.call()
	if install.state != State.REQUESTED:
		install.state = State.REQUESTED
		state_changed.emit(app_id, State.REQUESTED)
	return true


func state_of(app_id: int) -> State:
	return _installs[app_id].state if _installs.has(app_id) else State.NONE


## De 0.0 a ALMOST_DONE enquanto baixa, 1.0 só com o jogo pronto, e
## UNKNOWN_PROGRESS quando não dá para saber.
func progress_of(app_id: int) -> float:
	return _installs[app_id].progress if _installs.has(app_id) else UNKNOWN_PROGRESS


# --- A conferida -------------------------------------------------------------

## Lê os arquivos da Steam numa thread. Pergunta pelo ESTADO de dormir, e não por
## quem fez o hub dormir (um jogo, um app, a mesa...).
func _check() -> void:
	if HubWindow.is_sleeping or _task != -1:
		return
	var files := _files
	_task = WorkerThreadPool.add_task(func() -> void:
		files.read()
		_on_files_read.call_deferred())


## De volta à thread principal, com os arquivos lidos.
func _on_files_read() -> void:
	if _task == -1:
		return  # o nó saiu da árvore no meio
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if not HubWindow.is_sleeping:
		_update_installs(true)


## Atualiza todos os jogos e só depois avisa, para quem escuta já achar tudo certo.
func _update_installs(announce: bool) -> void:
	var now: float = clock.call()
	var app_ids: Dictionary[int, bool] = {}
	for app_id in _installs:
		app_ids[app_id] = true
	for app_id in _files.manifests:
		app_ids[app_id] = true

	var new_states: Dictionary[int, State] = {}
	var new_progress: Dictionary[int, float] = {}
	for app_id in app_ids:
		var old_state := state_of(app_id)
		var old_progress := progress_of(app_id)
		var install: Install = _installs.get_or_add(app_id, Install.new())
		_update_install(install, app_id, now)
		if install.state != old_state:
			new_states[app_id] = install.state
		if install.progress != old_progress:
			new_progress[app_id] = install.progress
		if install.state == State.NONE:
			_installs.erase(app_id)

	if not announce:
		return
	# Quem escuta o "pronto" já pode abrir o jogo, mesmo numa biblioteca nova.
	if State.READY in new_states.values():
		SteamLibrary.reload_folders()
	# Quem escuta pode chamar request() no meio: um valor que já mudou de novo não
	# é avisado aqui (o próprio request avisou).
	for app_id in new_states:
		if state_of(app_id) == new_states[app_id]:
			state_changed.emit(app_id, new_states[app_id])
	for app_id in new_progress:
		if progress_of(app_id) == new_progress[app_id]:
			progress_changed.emit(app_id, new_progress[app_id])


func _update_install(install: Install, app_id: int, now: float) -> void:
	var manifest: Manifest = _files.manifests.get(app_id)
	if manifest == null:
		# Nada no disco (ou cancelado): só um pedido recente continua valendo.
		var waiting := install.state == State.REQUESTED and now - install.requested_at < REQUEST_TIMEOUT
		install.state = State.REQUESTED if waiting else State.NONE
		install.progress = UNKNOWN_PROGRESS
		return
	if manifest.is_ready():
		install.state = State.READY
		install.progress = 1.0
		return
	if install.state == State.READY:
		# Deixou de estar pronto (ex.: foi reinstalado): a conta começa do zero.
		install.progress = UNKNOWN_PROGRESS

	# Sem resposta ("não sei"), conta como atualizando: melhor "baixando" sem
	# porcentagem do que uma pausa inventada.
	var updating: bool = _files.updating.get(app_id, true)
	if updating:
		install.last_updating = now
	if manifest.downloaded != install.downloaded:
		install.downloaded = manifest.downloaded
		install.counting_since = manifest.written_at
	elif not updating:
		install.counting_since = now  # parado: este tempo não conta
	elif install.state != State.DOWNLOADING:
		# Começou (ou voltou) agora, com os mesmos bytes de antes: a espera na fila
		# também não conta. Nela a velocidade do log era de outro jogo.
		install.counting_since = maxf(install.counting_since, manifest.written_at)
	# (Se o manifesto foi regravado com o MESMO valor, a contagem segue: a Steam
	# faz isso, e recomeçar dali atrasaria a porcentagem.)

	if not manifest.is_started():
		install.state = State.QUEUED
		return
	# A Steam grava o manifesto na hora da pausa. Assim, quem acorda no meio de
	# uma pausa antiga já sabe que ela é longa.
	var stopped_for := now - maxf(install.last_updating, manifest.written_at)
	install.state = State.PAUSED if stopped_for >= PAUSE_SECONDS else State.DOWNLOADING
	_update_progress(install, manifest, updating, now)


func _update_progress(install: Install, manifest: Manifest, updating: bool, now: float) -> void:
	var since := _files.bytes_between(install.counting_since, now) if updating else -1.0
	if manifest.total <= 0 or (updating and since < 0.0 and install.progress < 0.0):
		return  # sem tamanho, ou a velocidade ainda não apareceu nenhuma vez
	var ratio := (manifest.downloaded + maxf(since, 0.0)) / float(manifest.total)
	install.progress = maxf(install.progress, minf(ratio, ALMOST_DONE))


# --- As peças ----------------------------------------------------------------

## O que sabemos da instalação de um jogo.
class Install:
	extends RefCounted
	var state: State = State.NONE
	var progress: float = UNKNOWN_PROGRESS
	## Quando o hub pediu (só vale em REQUESTED).
	var requested_at: float = 0.0
	## Última vez que a Steam estava atualizando este jogo.
	var last_updating: float = 0.0
	## O último valor do manifesto (bytes) e desde quando somamos velocidade x tempo.
	var downloaded: int = -1
	var counting_since: float = 0.0


## Os campos de um appmanifest que interessam aqui, já conferidos.
class Manifest:
	extends RefCounted
	var folder: String
	var flags: int
	var downloaded: int
	var total: int
	var written_at: float

	func is_ready() -> bool:
		return flags & LibraryReader.STATE_FLAG_INSTALLED != 0

	func is_started() -> bool:
		return flags & FLAG_UPDATE_STARTED != 0

	## Pronto ou em andamento? (Um manifesto de jogo desinstalado não é nenhum.)
	func is_active() -> bool:
		return is_ready() or is_started() or flags & FLAG_UPDATE_REQUIRED != 0


## Tudo o que lemos do disco da Steam. O read() roda na thread; o resultado só é
## olhado pela thread principal depois que ele termina.
class SteamFiles:
	extends RefCounted

	## Uma linha do log que interessa: a velocidade, ou o estado de um jogo.
	const LOG_LINE: String = "(?m)^\\[(\\d{4}-\\d\\d-\\d\\d \\d\\d:\\d\\d:\\d\\d)\\] " \
			+ "(?:Current download rate: (\\d{1,9}(?:\\.\\d{1,9})?) Mbps" \
			+ "|AppID (\\d{1,10}) state changed : ([^\\r\\n]*))"

	var manifests: Dictionary[int, Manifest] = {}
	## {app id: a Steam está atualizando?}. Fora da lista = "não sei".
	var updating: Dictionary[int, bool] = {}

	var _mtime_reader: Callable
	var _folders_file: String
	var _folders_mtime: int = -1
	var _folders := PackedStringArray()
	var _log_path: String
	var _log_position: int = 0
	var _log_regex := RegEx.create_from_string(LOG_LINE)
	var _log_updating: Dictionary[int, bool] = {}
	## As velocidades anotadas: quando (segundos desde 1970) e quanto (Mbps).
	var _rate_times := PackedFloat64Array()
	var _rates := PackedFloat64Array()

	func _init(steam_path: String, mtime_reader: Callable) -> void:
		_folders_file = steam_path + "/steamapps/libraryfolders.vdf"
		_log_path = steam_path + "/logs/content_log.txt"  # o mesmo no Windows e no Linux
		_mtime_reader = mtime_reader

	func read() -> void:
		_read_folders()
		var found: Dictionary[int, Manifest] = {}
		for folder in _folders:
			_read_folder(folder, found)
		manifests = found

		# O log e o registro só interessam com algum download em andamento.
		updating = {}
		for app_id in manifests:
			if manifests[app_id].is_started() and not manifests[app_id].is_ready():
				_read_log()
				updating = _log_updating.duplicate()
				updating.merge(SteamClient.read_updating(), true)
				break

	## Quantos bytes a velocidade do log dá entre dois momentos, ou -1.0 se não há
	## nenhuma anotação no intervalo. Cada anotação vale para o tempo ANTES dela
	## (desde a anterior), e a última vale também dali até agora.
	func bytes_between(from: float, to: float) -> float:
		var megabits := 0.0
		var last_time := from
		var last_rate := -1.0
		for i in _rates.size():
			if _rate_times[i] <= last_time or _rate_times[i] > to:
				continue
			megabits += minf(_rate_times[i] - last_time, RATE_VALID_SECONDS) * _rates[i]
			last_time = _rate_times[i]
			last_rate = _rates[i]
		if last_rate < 0.0:
			return -1.0
		return (megabits + minf(to - last_time, RATE_VALID_SECONDS) * last_rate) * BYTES_PER_MEGABIT

	## As pastas de biblioteca, relidas quando a Steam muda a lista. A lista só
	## cresce: uma leitura pela metade não faz sumir os jogos de um disco.
	func _read_folders() -> void:
		var mtime: int = _mtime_reader.call(_folders_file)
		if mtime == _folders_mtime:
			return
		_folders_mtime = mtime
		var reader: Node = LibraryReader.new()
		for folder: String in reader.get_library_folders():
			if not folder in _folders:
				_folders.append(folder)
		reader.free()

	func _read_folder(folder: String, found: Dictionary[int, Manifest]) -> void:
		var dir := DirAccess.open(folder + "/steamapps")
		if dir == null:
			# Não deu para olhar (ex.: disco desligado): não é o mesmo que "sumiu".
			for app_id in manifests:
				if manifests[app_id].folder == folder:
					_keep(found, app_id, manifests[app_id])
			return
		for file_name in dir.get_files():
			if not (file_name.begins_with("appmanifest_") and file_name.ends_with(".acf")):
				continue
			var id_text := file_name.trim_prefix("appmanifest_").trim_suffix(".acf")
			# (O tamanho vem antes do to_int, que escreve um ERROR para número gigante.)
			if not id_text.is_valid_int() or id_text.length() > MAX_DIGITS or id_text.to_int() <= 0:
				continue
			var app_id := id_text.to_int()
			var manifest := _read_manifest(folder, file_name, app_id)
			if manifest == null:
				manifest = manifests.get(app_id)  # ilegível agora: vale a leitura de antes
			# A sobra de um jogo desinstalado não pode esconder o download dele em
			# outra biblioteca.
			if manifest != null and manifest.is_active():
				_keep(found, app_id, manifest)

	## O mesmo jogo em duas bibliotecas (sobra de uma mudança): vale o pronto.
	static func _keep(found: Dictionary[int, Manifest], app_id: int, manifest: Manifest) -> void:
		if not found.has(app_id) or (manifest.is_ready() and not found[app_id].is_ready()):
			found[app_id] = manifest

	## Lê e confere um manifesto. null = não deu para confiar nele.
	func _read_manifest(folder: String, file_name: String, app_id: int) -> Manifest:
		var path := folder + "/steamapps/" + file_name
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null or file.get_length() > MANIFEST_MAX_BYTES:
			return null
		# "ascii" lê byte a byte: um nome acentuado cortado no meio não dá erro.
		var text := file.get_buffer(file.get_length()).get_string_from_ascii()
		file.close()
		# O arquivo inteiro termina com a chave que fecha o bloco de fora, sozinha
		# na linha. Sem ela, foi lido pela metade: um 1026 cortado em 102 teria até
		# o bit de "pronto".
		if not text.strip_edges(false, true).ends_with("\n}"):
			return null
		var fields: Variant = Vdf.get_ignoring_case(Vdf.parse(text), "AppState")
		if not fields is Dictionary or _read_number(fields, "appid") != app_id:
			return null

		var manifest := Manifest.new()
		manifest.folder = folder
		manifest.flags = _read_number(fields, "StateFlags")
		if manifest.flags < 0 or manifest.flags > MAX_FLAGS:
			return null
		# Sem estes dois (ou com lixo neles), só a porcentagem se perde.
		manifest.downloaded = maxi(_read_number(fields, "BytesDownloaded"), 0)
		manifest.total = maxi(_read_number(fields, "BytesToDownload"), 0)
		# A hora vem DEPOIS do texto. Ao contrário, uma gravação bem no meio daria o
		# valor novo com a hora velha, e a conta somaria o mesmo tempo duas vezes.
		manifest.written_at = float(_mtime_reader.call(path))
		return manifest

	## Um campo numérico, ou -1 se faltar, for negativo, gigante ou não for número.
	static func _read_number(fields: Dictionary, key: String) -> int:
		var value: Variant = Vdf.get_ignoring_case(fields, key)
		if not value is String:
			return -1
		var text: String = value
		if text.length() > MAX_DIGITS or not text.is_valid_int():
			return -1
		return maxi(text.to_int(), -1)

	## Lê só o que o log ganhou desde a última vez (e no máximo o fim dele).
	func _read_log() -> void:
		if not FileAccess.file_exists(_log_path):
			return
		var file := FileAccess.open(_log_path, FileAccess.READ)
		if file == null:
			return
		var size := file.get_length()
		if size < _log_position:
			_log_position = 0  # a Steam trocou o arquivo por um novo
		_log_position = maxi(_log_position, size - LOG_TAIL_BYTES)
		file.seek(_log_position)
		var bytes := file.get_buffer(size - _log_position)
		file.close()
		# Só linhas inteiras: a que está pela metade fica para a próxima vez.
		var end := bytes.rfind(Vdf.CHAR_NEWLINE)
		if end == -1:
			return
		_log_position += end + 1

		# O log usa a hora do relógio da parede; o resto da conta usa UTC.
		var offset: float = Time.get_time_zone_from_system()["bias"] * 60.0
		for found in _log_regex.search_all(bytes.slice(0, end + 1).get_string_from_ascii()):
			if not found.get_string(3).is_empty():
				_log_updating[found.get_string(3).to_int()] = found.get_string(4).contains("Update Running")
				continue
			var rate := found.get_string(2).to_float()
			if rate <= MAX_RATE_MBPS:
				_rate_times.append(Time.get_unix_time_from_datetime_string(found.get_string(1)) - offset)
				_rates.append(rate)
		if _rates.size() > MAX_RATES:
			_rate_times = _rate_times.slice(-MAX_RATES)
			_rates = _rates.slice(-MAX_RATES)
