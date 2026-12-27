extends SceneTree
## O vigia das instalações (Fase 26.4): do pedido ao pronto, sem Steam de verdade.
##
## Cada caso monta uma Steam inventada numa pasta temporária (manifestos, lista de
## bibliotecas e log) e um InstallWatch novo, com um relógio que o teste adianta:
## nada aqui espera o tempo passar. O replay toca a linha do tempo de um download
## observado (tests/fixtures/download_da_steam.json, com nome, id e tamanho
## inventados).
##
## O endereço steam:// NUNCA é aberto: quem responde é o SteamClientTestLibrary,
## que só anota os pedidos.

const TIMELINE := "res://tests/fixtures/download_da_steam.json"
const WATCH_SCRIPT := "res://autoload/install_watch.gd"
const GAME := 990010          # o jogo que baixa (id inventado)
const OTHER := 990020
const START := 1790000000.0   # a hora em que todo caso começa (segundos desde 1970)
const TOTAL := 1000000000     # 1 GB: 80 Mbps dão 1% por segundo
## A meta do plano: até 10 pontos de erro quando o manifesto diz a verdade.
const MAX_ERROR := 0.10

const QUEUED_FLAGS := 2
const STARTED_FLAGS := 1026
const READY_FLAGS := 4

## Com o número do processo: dois testes ao mesmo tempo não se atropelam.
var test_reg_root := "HKCU\\Software\\GameHubTestInstall%d" % OS.get_process_id()

var failures := 0
var client: GDScript
var library: Node
var hub: Node
var _saved_backend
var _folders: Array[String] = []

# O caso atual (veja _begin).
var folder: String
var now: float
var backend: SteamClientTestLibrary
var watch: Node
var states: Array = []      # os state_changed do GAME, em ordem
var progresses: Array = []  # os progress_changed do GAME, em ordem
var others: Array = []      # os state_changed dos outros jogos: [id, estado]
var _mtimes: Dictionary[String, int] = {}
var _real_mtimes := false   # só na medida do custo: pergunta a hora ao disco
var S: Dictionary           # o enum State do vigia


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	client = load("res://autoload/platform/steam_client.gd")
	library = root.get_node("SteamLibrary")
	hub = root.get_node("HubWindow")
	S = load(WATCH_SCRIPT).State
	_saved_backend = client._backend
	var real_watch := root.get_node("InstallWatch")
	_check("o InstallWatch é um autoload", real_watch != null)
	if real_watch._timer != null:
		real_watch._timer.stop()  # ele não pode ler a Steam inventada dos casos

	_test_replay()
	_test_pauses()
	_test_same_bytes()
	await _test_waiting()
	_test_cancel()
	_test_failed_download()
	_test_started_outside()
	_test_update_of_installed()
	_test_requests()
	_test_half_manifest()
	_test_strange_manifest()
	_test_log()
	_test_linux_pause()
	_test_libraries()
	_test_ready_can_open()
	_test_no_steam()
	await _test_sleep()
	await _test_cost()
	_test_platform()

	_free_watch()
	client._backend = _saved_backend
	library.reload()
	for old in _folders:
		_remove_folder(old)
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


# --- Os casos ----------------------------------------------------------------

func _test_replay() -> void:
	print("== o download observado, do pedido ao pronto ==")
	_begin()
	_start_watch()
	_check("antes do pedido: nada, e a porcentagem é 'não sei'",
			watch.state_of(GAME) == S.NONE and watch.progress_of(GAME) == watch.UNKNOWN_PROGRESS)
	_check("o pedido saiu", watch.request(GAME) and backend.install_requests == [GAME])
	_check("estado: pedido", watch.state_of(GAME) == S.REQUESTED)

	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TIMELINE))
	var pending: Array = data["eventos"].duplicate()
	var worst := 0.0
	var truths := 0
	var before_speed_ok := true
	var early_full := false
	var time := 0.0
	while not pending.is_empty():
		time += 2.0
		while not pending.is_empty() and pending[0]["t"] <= time:
			var event: Dictionary = pending.pop_front()
			now = START + event["t"]
			if event.has("manifesto"):
				var m: Dictionary = event["manifesto"]
				# Depois do começo, cada gravação diz a verdade: a pausa, a volta e o fim.
				if event["t"] > 100.0:
					var truth: float = m["baixado"] / m["total"]
					var error := absf(watch.progress_of(GAME) - truth)
					worst = maxf(worst, error)
					truths += 1
					print("   %5.1f s: mostrava %4.1f%%, a verdade era %5.1f%% (erro de %.1f pontos)" % [
							event["t"], watch.progress_of(GAME) * 100.0, truth * 100.0, error * 100.0])
				_write_manifest(GAME, int(m["flags"]), int(m["baixado"]), int(m["total"]), int(m["resultado"]))
			elif event.has("atualizando"):
				backend.updating[GAME] = event["atualizando"]
			else:
				_write_log(String(event["log"]).format({"id": GAME}))
		now = START + time
		_look()
		if time < 20.0 and watch.progress_of(GAME) != watch.UNKNOWN_PROGRESS:
			before_speed_ok = false
		if watch.progress_of(GAME) > watch.ALMOST_DONE and watch.state_of(GAME) != S.READY:
			early_full = true
	print("   maior erro: %.1f pontos em %d gravações" % [worst * 100.0, truths])
	_check("conferiu as 6 gravações da pausa em diante", truths == 6)
	_check("o erro fica em até 10 pontos", worst <= MAX_ERROR)
	_check("sem velocidade ainda: 'não sei', e não 0%", before_speed_ok)
	_check("a porcentagem nunca anda para trás", _is_rising(progresses) and progresses.size() > 50)
	_check("100% só com o jogo pronto", not early_full and progresses.back() == 1.0)
	_check("os estados, na ordem e uma vez cada (as pausas curtas não contam)",
			states == [S.REQUESTED, S.QUEUED, S.DOWNLOADING, S.READY])


func _test_pauses() -> void:
	print("== pausa curta e pausa longa ==")
	_begin_downloading()
	_write_log("Current download rate: 80.000 Mbps")
	_look(4.0)
	_pause(GAME, 100000000)
	for i in 7:
		_look(2.0)
	_check("14 s parada: ainda baixando", watch.state_of(GAME) == S.DOWNLOADING)
	_resume(GAME, 100000000)
	_look(2.0)
	_check("a pausa curta não avisou nada", states.is_empty())

	_pause(GAME, 300000000)
	_look(1.0)
	var at_pause: float = watch.progress_of(GAME)
	_check("na pausa, vale o número do manifesto (30%%; veio %.1f%%)" % (at_pause * 100.0), is_equal_approx(at_pause, 0.3))
	_look(13.0)
	_check("14 s: ainda não é pausa", watch.state_of(GAME) == S.DOWNLOADING)
	_look(2.0)
	_check("16 s: pausado", watch.state_of(GAME) == S.PAUSED and states == [S.PAUSED])
	# Outro jogo baixando enquanto este espera: a velocidade é do outro.
	_write_log("Current download rate: 80.000 Mbps")
	_look(60.0)
	_write_log("Current download rate: 80.000 Mbps")
	_look(60.0)
	_check("pausado, a porcentagem não anda", watch.progress_of(GAME) == at_pause)
	_resume(GAME, 300000000)
	_look(2.0)
	_check("voltou: baixando", watch.state_of(GAME) == S.DOWNLOADING and states == [S.PAUSED, S.DOWNLOADING])
	_check("o tempo parado não conta (%.1f%%)" % (watch.progress_of(GAME) * 100.0), watch.progress_of(GAME) < 0.33)

	print("   -- o hub abre com uma pausa antiga --")
	_begin()
	_write_manifest(GAME, STARTED_FLAGS, 300000000, TOTAL)
	backend.updating[GAME] = false
	now += 3600.0
	_start_watch()
	_check("já abre como pausado, sem aviso", watch.state_of(GAME) == S.PAUSED and states.is_empty())
	_check("e mostra os 30% do manifesto", is_equal_approx(watch.progress_of(GAME), 0.3))

	print("   -- o hub abre com uma pausa que acabou de começar --")
	_begin()
	_write_manifest(GAME, STARTED_FLAGS, 300000000, TOTAL)
	backend.updating[GAME] = false
	now += 5.0
	_start_watch()
	_check("5 s parada: ainda não é pausa", watch.state_of(GAME) == S.DOWNLOADING)
	_look(10.0)
	_check("15 s: pausado", watch.state_of(GAME) == S.PAUSED)


## Visto no download observado: a Steam regrava o manifesto sem mudar os bytes.
func _test_same_bytes() -> void:
	print("== manifesto regravado com os mesmos bytes ==")
	_begin_downloading()
	_write_log("Current download rate: 80.000 Mbps")
	_look(20.0)
	var before: float = watch.progress_of(GAME)
	_write_manifest(GAME, STARTED_FLAGS, 0, TOTAL)
	_look(10.0)
	_check("a conta segue (de %.0f%% a %.0f%%)" % [before * 100.0, watch.progress_of(GAME) * 100.0],
			watch.progress_of(GAME) > before + 0.09)


## A espera na fila e a pausa não são tempo de download: nelas, a velocidade do
## log é de outro jogo. Nos dois casos o jogo começa (ou volta) com os MESMOS bytes.
func _test_waiting() -> void:
	print("== a espera atrás de outro jogo não conta ==")
	_begin()
	_write_manifest(OTHER, 1030, 0, TOTAL)  # pronto e se atualizando: o log nem é lido
	backend.updating[OTHER] = true
	_start_watch()
	_write_manifest(GAME, QUEUED_FLAGS, 0, TOTAL)
	backend.updating[GAME] = false
	for i in 10:
		_look(60.0)
		_write_log("Current download rate: 80.000 Mbps")
	_check("10 min na fila", watch.state_of(GAME) == S.QUEUED)
	_write_manifest(GAME, STARTED_FLAGS, 0, TOTAL)
	backend.updating[GAME] = true
	_look(2.0)
	_check("chegou a vez: baixando, ainda sem porcentagem (veio %.0f%%)" % (watch.progress_of(GAME) * 100.0),
			watch.state_of(GAME) == S.DOWNLOADING and watch.progress_of(GAME) == watch.UNKNOWN_PROGRESS)
	now += 8.0
	_write_log("Current download rate: 80.000 Mbps")
	_look()
	_check("só o tempo dele conta (10%%; veio %.0f%%)" % (watch.progress_of(GAME) * 100.0),
			absf(watch.progress_of(GAME) - 0.10) < 0.01)

	print("   -- pausado a 10%, e o hub dorme enquanto outro baixa --")
	_begin_downloading()
	_write_log("Current download rate: 80.000 Mbps")
	_pause(GAME, 100000000)
	_look(20.0)
	_check("pausado a 10%", watch.state_of(GAME) == S.PAUSED and is_equal_approx(watch.progress_of(GAME), 0.10))
	hub.sleep(false)
	for i in 20:
		now += 60.0
		_write_log("Current download rate: 80.000 Mbps")
	_resume(GAME, 100000000)
	now += 2.0
	hub.wake()
	await _wait_task()
	_check("acorda baixando, perto de 10%% (veio %.0f%%)" % (watch.progress_of(GAME) * 100.0),
			watch.state_of(GAME) == S.DOWNLOADING and watch.progress_of(GAME) < 0.12)


func _test_cancel() -> void:
	print("== cancelar ==")
	_begin_downloading()
	_write_log("Current download rate: 80.000 Mbps")
	_look(30.0)
	_check("estava com porcentagem", watch.progress_of(GAME) > 0.25)
	_delete_manifest(GAME)
	_look(2.0)
	_check("volta a nada, sem porcentagem", states == [S.NONE] and watch.state_of(GAME) == S.NONE
			and watch.progress_of(GAME) == watch.UNKNOWN_PROGRESS and progresses.back() == watch.UNKNOWN_PROGRESS)
	_check("dá para pedir de novo", watch.request(GAME))
	_write_manifest(GAME, STARTED_FLAGS, 0, TOTAL)
	_look(2.0)
	_check("a segunda vez começa do zero, e não da porcentagem de antes",
			watch.state_of(GAME) == S.DOWNLOADING and watch.progress_of(GAME) < 0.05)
	_delete_manifest(GAME)
	_look(2.0)
	_check("cancelar um jogo pedido pelo hub volta a nada, e não a pedido", watch.state_of(GAME) == S.NONE)

	print("   -- dois cancelados juntos, e quem escuta pede o segundo de novo --")
	_begin_downloading()
	_write_manifest(OTHER, STARTED_FLAGS, 0, TOTAL)
	_look()
	_delete_manifest(GAME)
	_delete_manifest(OTHER)
	watch.state_changed.connect(func(app_id: int, state: int) -> void:
		if app_id == GAME and state == S.NONE:
			watch.request(OTHER))
	_look(2.0)
	_check("o último aviso do segundo é 'pedido', como o estado", others.back() == [OTHER, S.REQUESTED]
			and watch.state_of(OTHER) == S.REQUESTED)


func _test_failed_download() -> void:
	print("== o jogo que falha ==")
	_begin_downloading()
	_write_log("Current download rate: 80.000 Mbps")
	_look(150.0)
	_write_manifest(GAME, STARTED_FLAGS, 990000000, TOTAL, 8)
	backend.updating[GAME] = false
	for i in 100:
		_look(10.0)
	_check("nunca fica pronto: pausado, abaixo de 100%", watch.state_of(GAME) == S.PAUSED
			and not S.READY in states and watch.progress_of(GAME) <= watch.ALMOST_DONE)


func _test_started_outside() -> void:
	print("== download começado direto na Steam ==")
	_begin()
	_start_watch()
	_write_manifest(GAME, QUEUED_FLAGS, 0, 0)
	_look(2.0)
	_check("entrou na fila sem pedido do hub", states == [S.QUEUED] and backend.install_requests.is_empty())
	_write_manifest(GAME, STARTED_FLAGS, 0, TOTAL)
	backend.updating[GAME] = true
	_look(2.0)
	_write_manifest(GAME, READY_FLAGS, TOTAL, TOTAL)
	_look(2.0)
	_check("baixou e ficou pronto", states == [S.QUEUED, S.DOWNLOADING, S.READY] and watch.progress_of(GAME) == 1.0)
	_check("pedir um jogo pronto não faz nada", not watch.request(GAME) and backend.install_requests.is_empty())
	_delete_manifest(GAME)
	_look(2.0)
	_check("desinstalado: nada", watch.state_of(GAME) == S.NONE)
	_write_manifest(GAME, 1, 0, 0)
	_look(2.0)
	_check("um manifesto de jogo desinstalado (bit 1) é nada", watch.state_of(GAME) == S.NONE)

	print("   -- pronto e reinstalado, sem o hub ver o meio --")
	_begin_downloading()
	_write_manifest(GAME, READY_FLAGS, TOTAL, TOTAL)
	_look(2.0)
	for i in 10:
		now += 60.0
		_write_log("Current download rate: 80.000 Mbps")  # outro jogo
	_write_manifest(GAME, STARTED_FLAGS, 0, TOTAL)
	_look(2.0)
	_check("a porcentagem volta a 'não sei', e não fica nos 100%", watch.state_of(GAME) == S.DOWNLOADING
			and watch.progress_of(GAME) == watch.UNKNOWN_PROGRESS)
	now += 8.0
	_write_log("Current download rate: 80.000 Mbps")
	_look()
	_check("e a conta começa do zero (10%%; veio %.0f%%)" % (watch.progress_of(GAME) * 100.0),
			absf(watch.progress_of(GAME) - 0.10) < 0.01)

	print("   -- o hub abre no meio de um download --")
	_begin()
	_write_manifest(GAME, STARTED_FLAGS, 100000000, TOTAL)
	backend.updating[GAME] = true
	now += 60.0
	_write_log("Current download rate: 40.000 Mbps")
	now += 20.0
	_start_watch()
	# 60 s antes da anotação e 20 s depois dela, a 5 MB/s: 10% + 40%.
	_check("a conta usa a hora do manifesto e do log (50%%; veio %.1f%%)" % (watch.progress_of(GAME) * 100.0),
			absf(watch.progress_of(GAME) - 0.5) < 0.01)


func _test_update_of_installed() -> void:
	print("== atualização de um jogo já instalado ==")
	_begin()
	_write_manifest(GAME, READY_FLAGS, TOTAL, TOTAL)
	_start_watch()
	_check("pronto desde a abertura, sem aviso", watch.state_of(GAME) == S.READY
			and watch.progress_of(GAME) == 1.0 and states.is_empty())
	for flags in [6, 1030, 1030 | 256, 4 | 64]:
		_write_manifest(GAME, flags, 0, TOTAL)
		backend.updating[GAME] = flags != 1030
		_look(30.0)
	_check("continua pronto e a 100%, sem nenhum aviso", watch.state_of(GAME) == S.READY
			and watch.progress_of(GAME) == 1.0 and states.is_empty() and progresses.is_empty())


func _test_requests() -> void:
	print("== o pedido ==")
	_begin()
	_start_watch()
	for bad: int in [0, -5, 0x100000000, 9223372036854775807]:
		_check("o número %d não vira endereço" % bad, not watch.request(bad)
				and client.request_install(bad) == ERR_INVALID_PARAMETER)
	_check("e nada chegou à Steam", backend.install_requests.is_empty())

	watch.request(GAME)
	_look(watch.REQUEST_TIMEOUT - 1.0)
	_check("sem confirmação, ainda é pedido antes do prazo", watch.state_of(GAME) == S.REQUESTED)
	_check("pedir de novo reabre a janela", watch.request(GAME) and backend.install_requests == [GAME, GAME])
	_look(watch.REQUEST_TIMEOUT - 1.0)
	_check("e recomeça o prazo, sem repetir o aviso", watch.state_of(GAME) == S.REQUESTED and states == [S.REQUESTED])
	_look(1.0)
	_check("passou do prazo: nada", watch.state_of(GAME) == S.NONE and states == [S.REQUESTED, S.NONE])
	_write_manifest(GAME, QUEUED_FLAGS, 0, 0)
	_look(2.0)
	_check("confirmou depois do prazo: entra na fila do mesmo jeito", watch.state_of(GAME) == S.QUEUED)
	_check("pedir um jogo em andamento não abre outra janela", not watch.request(GAME)
			and backend.install_requests.size() == 2)


func _test_half_manifest() -> void:
	print("== o manifesto lido pela metade ==")
	_begin_downloading()
	_write_log("Current download rate: 80.000 Mbps")
	_look(20.0)
	var before: float = watch.progress_of(GAME)
	states.clear()
	progresses.clear()
	var text := _manifest_text(GAME, STARTED_FLAGS, 500000000, TOTAL)
	var path := _manifest_path(GAME)
	var bytes := text.to_utf8_buffer()
	var wrong: Array[int] = []
	# Um corte em cada byte, menos os que só tiram a quebra de linha do fim.
	for cut in bytes.size() - 1:
		_write_bytes(path, bytes.slice(0, cut))
		_look()
		if watch.state_of(GAME) != S.DOWNLOADING or watch.progress_of(GAME) != before:
			wrong.append(cut)
	_check("nenhum dos %d cortes muda o estado nem a porcentagem (errados: %s)" % [bytes.size() - 1, wrong],
			wrong.is_empty() and states.is_empty() and progresses.is_empty())
	_write_bytes(path, bytes)
	_look()
	_check("inteiro, volta a valer (50%)", is_equal_approx(watch.progress_of(GAME), 0.5))

	print("   -- a primeira leitura já vem cortada --")
	_begin()
	_write_bytes(_manifest_path(GAME), text.left(text.find("1026") + 3).to_utf8_buffer())
	_start_watch()
	_check("o 1026 cortado em 102 (tem o bit 4) não é pronto", watch.state_of(GAME) == S.NONE)


func _test_strange_manifest() -> void:
	print("== números e textos estranhos no manifesto ==")
	_begin_downloading()
	_write_log("Current download rate: 80.000 Mbps")
	_look(20.0)
	states.clear()
	for flags: String in ["-4", "4.0", "0x4", "quatro", "", "99999999999999999999", "4294967300", "4 4"]:
		_write_text(_manifest_path(GAME), _manifest_text(GAME, 0, 0, TOTAL).replace("\"StateFlags\"\t\t\"0\"",
				"\"StateFlags\"\t\t\"%s\"" % flags))
		_look()
		_check("StateFlags '%s' não muda o estado" % flags, watch.state_of(GAME) == S.DOWNLOADING and states.is_empty())
	_write_text(_manifest_path(GAME), "\"AppState\"\n{\n\t\"appid\"\t\t\"%d\"\n\t\"StateFlags\"\n\t{\n\t}\n}\n" % GAME)
	_look()
	_check("StateFlags como bloco também não", watch.state_of(GAME) == S.DOWNLOADING)
	_write_text(_manifest_path(GAME), _manifest_text(OTHER, READY_FLAGS, TOTAL, TOTAL))
	_look()
	_check("manifesto com o id de outro jogo não vale para nenhum dos dois",
			watch.state_of(GAME) == S.DOWNLOADING and watch.state_of(OTHER) == S.NONE)
	for name: String in ["appmanifest_abc.acf", "appmanifest_-7.acf", "appmanifest_.acf",
			"appmanifest_99999999999999999999.acf"]:
		_write_text(folder + "/steamapps/" + name, _manifest_text(OTHER, READY_FLAGS, TOTAL, TOTAL))
	_look()
	_check("nome de arquivo estranho é ignorado", others.is_empty())
	_write_text(folder + "/steamapps/appmanifest_-1.acf",
			_manifest_text(OTHER, READY_FLAGS, TOTAL, TOTAL).replace("appid", "sem_id"))
	_write_text(folder + "/steamapps/appmanifest_%d - Copia.acf" % GAME, _manifest_text(GAME, READY_FLAGS, TOTAL, TOTAL))
	_look()
	_check("nem o arquivo -1 nem uma cópia do manifesto valem", others.is_empty() and watch.state_of(GAME) == S.DOWNLOADING)
	_write_text(_manifest_path(GAME), _manifest_text(GAME, READY_FLAGS, TOTAL, TOTAL)
			.replace("brazilian", "b".repeat(watch.MANIFEST_MAX_BYTES)))
	_look()
	_check("um arquivo de mais de 1 MB não é um manifesto", watch.state_of(GAME) == S.DOWNLOADING)

	var before: float = watch.progress_of(GAME)
	for pair: Array in [["500", "0"], ["500", "-1000"], ["abc", "def"]]:
		_write_text(_manifest_path(GAME), _manifest_text(GAME, STARTED_FLAGS, 111, 222)
				.replace("\"111\"", "\"%s\"" % pair[0]).replace("\"222\"", "\"%s\"" % pair[1]))
		_look(2.0)
		_check("baixado %s de %s: sem tamanho, a porcentagem fica onde estava" % pair,
				watch.state_of(GAME) == S.DOWNLOADING and watch.progress_of(GAME) == before)
	for pair: Array in [["-1", "1000"], ["99999999999999999999", "1000"]]:
		_write_text(_manifest_path(GAME), _manifest_text(GAME, STARTED_FLAGS, 111, 222)
				.replace("\"111\"", "\"%s\"" % pair[0]).replace("\"222\"", "\"%s\"" % pair[1]))
		_look()
		var shown: float = watch.progress_of(GAME)
		_check("baixado %s de %s: continua baixando, entre %.0f%% e 99%%" % [pair[0], pair[1], before * 100.0],
				watch.state_of(GAME) == S.DOWNLOADING and shown >= before and shown <= watch.ALMOST_DONE)


func _test_log() -> void:
	print("== o log da Steam ==")
	_begin_downloading()
	_look(100.0)
	_check("log ausente: baixando, sem porcentagem", watch.state_of(GAME) == S.DOWNLOADING
			and watch.progress_of(GAME) == watch.UNKNOWN_PROGRESS)
	_write_log("Velocidade atual: 80 Mbps")
	_write_log("Current download rate: muitos Mbps")
	_write_log("Current download rate: -80.000 Mbps")
	_write_log("Current download rate: 999999999.0 Mbps")
	_write_log("Current download rate: 99999999999999999999 Mbps")
	_append_log("Current download rate: 80.000 Mbps\n")
	_look(2.0)
	_check("outro texto, número absurdo ou linha sem hora: sem porcentagem",
			watch.progress_of(GAME) == watch.UNKNOWN_PROGRESS)
	_write_manifest(GAME, READY_FLAGS, TOTAL, TOTAL)
	_look(2.0)
	_check("e o fim continua certo", watch.state_of(GAME) == S.READY and watch.progress_of(GAME) == 1.0)

	print("   -- linha pela metade --")
	_begin_downloading()
	for i in 5:
		_write_log("Uma linha qualquer da Steam")
	now += 9.0
	var line := _log_line("Current download rate: 80.000 Mbps")
	var cut := line.find("80.000") + 1  # "...rate: 8"
	_append_log(line.left(cut))
	_look()
	_check("a metade não conta", watch.progress_of(GAME) == watch.UNKNOWN_PROGRESS)
	_append_log(line.substr(cut))
	_look()
	_check("inteira, vale 80 Mbps (10%%; veio %.1f%%)" % (watch.progress_of(GAME) * 100.0),
			absf(watch.progress_of(GAME) - 0.10) < 0.01)
	_look()
	_look()
	_check("a mesma linha não conta duas vezes", watch._files._rates.size() == 1)

	print("   -- a Steam troca o arquivo --")
	_write_text(_log_path(), "")
	now += 10.0
	_write_log("Current download rate: 160.000 Mbps")
	_look()
	_check("o arquivo novo é lido do começo (30%%; veio %.1f%%)" % (watch.progress_of(GAME) * 100.0),
			absf(watch.progress_of(GAME) - 0.30) < 0.01)
	DirAccess.remove_absolute(_log_path())
	_look(4.0)
	_check("o arquivo some: a conta segue com a última velocidade, sem erro", watch.progress_of(GAME) > 0.35)

	print("   -- a rede cai --")
	_begin_downloading()
	_write_log("Current download rate: 8.000 Mbps")
	_look(3600.0)
	var stopped: float = watch.progress_of(GAME)
	_look(3600.0)
	_check("sem anotação nova, a conta para", watch.progress_of(GAME) == stopped and stopped < watch.ALMOST_DONE)
	_write_log("Current download rate: 8.000 Mbps")
	_look()
	_check("a rede volta: as 2 horas sem rede não contam (veio %.0f%%)" % (watch.progress_of(GAME) * 100.0),
			watch.progress_of(GAME) < 0.08)

	print("   -- uma anotação do futuro (o relógio voltou 1 h) --")
	_begin_downloading()
	now += 3600.0
	_write_log("Current download rate: 80.000 Mbps")
	now -= 3600.0
	now += 9.0
	_write_log("Current download rate: 80.000 Mbps")
	_look()
	_check("ela não conta nem atrapalha a de agora (10%%; veio %.0f%%)" % (watch.progress_of(GAME) * 100.0),
			absf(watch.progress_of(GAME) - 0.10) < 0.01)

	print("   -- um log enorme --")
	_begin_downloading()
	_write_log("AppID %d state changed : Update Running," % OTHER)  # longe do fim: não pode ser lida
	var old_line := _log_line("Current download rate: 8.000 Mbps")
	_append_log(old_line.repeat(40000))
	now += 10.0
	_write_log("Current download rate: 80.000 Mbps")
	var size := FileAccess.open(_log_path(), FileAccess.READ).get_length()
	_look()
	_check("de %.1f MB, só o último 1 MB é lido" % (size / 1048576.0), size > 2 * watch.LOG_TAIL_BYTES
			and not watch._files._log_updating.has(OTHER) and watch._files._rates.size() <= watch.MAX_RATES
			and watch._files._log_position == size)
	_check("e a velocidade certa é a do fim (10%%; veio %.1f%%)" % (watch.progress_of(GAME) * 100.0),
			absf(watch.progress_of(GAME) - 0.10) < 0.02)
	var log_before := FileAccess.get_md5(_log_path())
	_look(2.0)
	_check("o hub não toca no arquivo", FileAccess.get_md5(_log_path()) == log_before)


## No Linux o sistema não diz se está atualizando; quem diz é o log.
func _test_linux_pause() -> void:
	print("== a pausa sem a resposta do sistema (Linux) ==")
	_begin_downloading()
	backend.updating.clear()
	_look(60.0)
	_check("sem resposta e sem log: baixando, e nunca uma pausa inventada", watch.state_of(GAME) == S.DOWNLOADING)
	_write_log("AppID %d state changed : Update Required,Update Queued,Update Running,Update Started," % GAME)
	_look(60.0)
	_check("o log diz que roda: baixando", watch.state_of(GAME) == S.DOWNLOADING)
	_write_log("AppID %d state changed : Update Required,Update Queued,Update Started, (Suspended)" % OTHER)
	_look(60.0)
	_check("a pausa de outro jogo não é a deste", watch.state_of(GAME) == S.DOWNLOADING)
	_write_log("AppID %d state changed : Update Required,Update Queued,Update Started, (Suspended)" % GAME)
	_look(2.0)
	_look(16.0)
	_check("o log diz que parou: pausado", watch.state_of(GAME) == S.PAUSED)
	backend.updating[GAME] = true
	_look(2.0)
	_check("mas, se o sistema responde, vale a resposta dele", watch.state_of(GAME) == S.DOWNLOADING)

	print("   -- na pasta da Steam do Linux --")
	_begin()
	var home := folder
	folder = home + "/.local/share/Steam"
	DirAccess.make_dir_recursive_absolute(folder + "/steamapps")
	DirAccess.make_dir_recursive_absolute(folder + "/logs")
	client._backend = load("res://autoload/platform/steam_client_linux.gd").new(home, "")
	library.reload()
	_write_manifest(GAME, STARTED_FLAGS, 300000000, TOTAL)
	_write_log("AppID %d state changed : Update Required,Update Queued,Update Started, (Suspended)" % GAME)
	now += 60.0
	_start_watch()
	_check("o log é achado lá: pausado a 30%", library.get_steam_path() == folder
			and watch.state_of(GAME) == S.PAUSED and is_equal_approx(watch.progress_of(GAME), 0.3))


func _test_libraries() -> void:
	print("== mais de uma biblioteca ==")
	_begin()
	_start_watch()
	var second := folder + "/disco2"
	DirAccess.make_dir_recursive_absolute(second + "/steamapps")
	watch.request(GAME)
	now += 5.0
	_write_folders([second])
	_write_manifest(GAME, STARTED_FLAGS, 0, TOTAL, 0, second)
	backend.updating[GAME] = true
	_look()
	_check("a biblioteca criada na janela de instalação é vista", watch.state_of(GAME) == S.DOWNLOADING)
	now += 5.0
	_write_text(folder + "/steamapps/libraryfolders.vdf", "\"libraryfolders\"\n{\n\t\"0\"")
	_look()
	_check("lista de bibliotecas pela metade: nenhum jogo some", watch.state_of(GAME) == S.DOWNLOADING)
	DirAccess.rename_absolute(second, folder + "/desligado")
	_look(2.0)
	_check("disco desligado não é jogo cancelado", watch.state_of(GAME) == S.DOWNLOADING)
	DirAccess.rename_absolute(folder + "/desligado", second)
	_write_manifest(GAME, READY_FLAGS, TOTAL, TOTAL, 0, second)
	_write_manifest(GAME, STARTED_FLAGS, 0, TOTAL)
	_look(2.0)
	_check("o mesmo jogo em duas bibliotecas: vale o pronto", watch.state_of(GAME) == S.READY)
	_write_manifest(GAME, 1, 0, 0)
	_write_manifest(GAME, STARTED_FLAGS, 0, TOTAL, 0, second)
	_look(2.0)
	_check("a sobra de um jogo desinstalado não esconde o download na outra", watch.state_of(GAME) == S.DOWNLOADING)


## Pronto numa biblioteca que não existia quando o hub abriu: a porta tem de abrir.
func _test_ready_can_open() -> void:
	print("== quem escuta o pronto já pode abrir o jogo ==")
	const REMOVED := 990030
	_begin()
	_write_manifest(OTHER, READY_FLAGS, TOTAL, TOTAL)
	_write_manifest(REMOVED, READY_FLAGS, TOTAL, TOTAL)
	var at_open: Array = library.get_installed_games().duplicate()
	var second := folder + "/disco2"
	DirAccess.make_dir_recursive_absolute(second + "/steamapps")
	_write_folders([second])
	_start_watch()
	_look(2.0)
	_check("o que já estava pronto na abertura não relê as pastas", library.get_library_folders().size() == 1)

	_delete_manifest(REMOVED)  # desinstalado com o hub aberto: a porta dele continua lá
	_write_manifest(GAME, STARTED_FLAGS, 0, TOTAL, 0, second)
	backend.updating[GAME] = true
	_look(2.0)
	_check("baixando também não relê", library.get_library_folders().size() == 1 and not library.is_installed(GAME))
	var inside: Array = []
	watch.state_changed.connect(func(app_id: int, state: int) -> void:
		if app_id == GAME and state == S.READY:
			inside.append_array([library.is_installed(GAME), library.get_game_name(GAME)]))
	_write_manifest(GAME, READY_FLAGS, TOTAL, TOTAL, 0, second)
	_look(2.0)
	_check("dentro do sinal, está instalado e tem o nome certo", inside == [true, "Avent\u00fara Inventada"])
	_check("a lista de jogos é a da abertura", at_open.size() == 2 and library.get_installed_games() == at_open
			and library.get_game(GAME) == null)
	_check("o desinstalado não perde o nome", library.get_game_name(REMOVED) == "Avent\u00fara Inventada")

	_write_folders([second, folder + "/disco3"])
	_look(2.0)
	_look(2.0)
	_check("continuar pronto não relê a cada conferida", library.get_library_folders().size() == 2)
	_write_text(folder + "/steamapps/libraryfolders.vdf", "\"libraryfolders\"\n{\n\t\"0\"")
	_write_manifest(990040, READY_FLAGS, TOTAL, TOTAL)
	_look(2.0)
	_check("outro pronto com a lista pela metade: o disco 2 não some", library.is_installed(GAME)
			and library.is_installed(990040))


func _test_no_steam() -> void:
	print("== sem Steam ==")
	_begin()
	backend = SteamClientTestLibrary.new(folder + "/nao_existe", "teste")
	client._backend = backend
	library.reload()
	_start_watch()
	_check("nada para vigiar, e o pedido diz que não", watch._timer == null and not watch.request(GAME)
			and backend.install_requests.is_empty() and watch.state_of(GAME) == S.NONE)


func _test_sleep() -> void:
	print("== o hub dorme no meio ==")
	_begin_downloading()
	paused = true
	_check("com a árvore em pausa (o menu), o vigia continua", watch._timer.can_process())
	paused = false

	hub.sleep(false)
	_write_manifest(GAME, READY_FLAGS, TOTAL, TOTAL)
	now += 1000.0
	watch._timer.timeout.emit()
	_check("dormindo, não olha a Steam", watch._task == -1 and watch.state_of(GAME) == S.DOWNLOADING)
	hub.wake()
	_check("ao acordar, confere na hora", watch._task != -1)
	await _wait_task()
	_check("acorda com o jogo pronto, com um aviso só", watch.state_of(GAME) == S.READY and states == [S.READY])

	print("   -- dorme com uma conferida no ar --")
	_begin_downloading()
	_write_manifest(GAME, READY_FLAGS, TOTAL, TOTAL)
	watch._timer.timeout.emit()
	hub.sleep(false)
	await _wait_task()
	_check("a resposta que chega dormindo não avisa ninguém", states.is_empty())
	hub.wake()
	await _wait_task()
	_check("e o aviso sai ao acordar", states == [S.READY])

	print("   -- o nó sai da árvore com uma conferida no ar --")
	_begin_downloading()
	_write_manifest(OTHER, READY_FLAGS, TOTAL, TOTAL)
	var files: RefCounted = watch._files
	files._mtime_reader = func(_path: String) -> int:
		OS.delay_msec(100)  # um disco lento: a thread ainda está lendo quando o nó sai
		return 0
	watch._timer.timeout.emit()
	_free_watch()
	_check("o nó só sai depois que a thread termina", files.manifests.has(OTHER))
	await process_frame


func _test_cost() -> void:
	print("== o custo de uma conferida, com 200 manifestos ==")
	_begin()
	_real_mtimes = true
	# Mais uns blocos dentro, para cada arquivo ter o tamanho de um de verdade (2 KB).
	var depots := "\t\"InstalledDepots\"\n\t{\n"
	var more := depots + "\t\t\"990012\"\n\t\t{\n\t\t\t\"manifest\"\t\t\"1234567890123456789\"\n\t\t}\n".repeat(25)
	for i in 200:
		var text := _manifest_text(800000 + i, READY_FLAGS if i > 2 else STARTED_FLAGS, 0, TOTAL)
		_write_text(_manifest_path(800000 + i), text.replace(depots, more))
	_append_log(_log_line("Current download rate: 80.000 Mbps").repeat(20000))
	var boot := Time.get_ticks_usec()
	_start_watch()
	boot = Time.get_ticks_usec() - boot
	_check("leu os 200", watch._files.manifests.size() == 200)

	var reads: Array[int] = []
	var frames: Array[int] = []
	for i in 15:
		now += 2.0
		var from := Time.get_ticks_usec()
		watch._files.read()
		reads.append(Time.get_ticks_usec() - from)
		# O que sobra para a thread principal: disparar a thread e atualizar.
		from = Time.get_ticks_usec()
		watch._update_installs(true)
		var update := Time.get_ticks_usec() - from
		from = Time.get_ticks_usec()
		watch._check()
		frames.append(update + Time.get_ticks_usec() - from)
		await _wait_task()
	reads.sort()
	frames.sort()
	_real_mtimes = false
	print("   ao abrir o hub (na hora, com 1 MB de log): %.1f ms" % (boot / 1000.0))
	print("   a leitura, na thread: mediana %.1f ms, pior %.1f ms" % [reads[7] / 1000.0, reads[14] / 1000.0])
	print("   na thread principal: mediana %.2f ms, pior %.2f ms" % [frames[7] / 1000.0, frames[14] / 1000.0])
	_check("a thread principal gasta menos de 4 ms (um quadro a 120 FPS tem 8)", frames[7] < 4000)


func _test_platform() -> void:
	print("== os backends do sistema ==")
	var home := ProjectSettings.globalize_path("res://tests/fixtures/linux/home")
	var linux = load("res://autoload/platform/steam_client_linux.gd").new(home, "")
	_check("Linux: quem está atualizando é 'não sei'", linux.read_updating().is_empty())
	if OS.get_name() != "Windows":
		print("   pulado: o registro é só do Windows")
		return
	# Uma chave de mentira, criada e apagada aqui (como no check_steam_windows).
	var windows = load("res://autoload/platform/steam_client_windows.gd").new()
	windows.reg_key = test_reg_root + "\\Steam"
	_reg(["delete", test_reg_root, "/f"])
	_check("Windows, sem a chave: 'não sei'", windows.read_updating().is_empty())
	_reg(["add", windows.reg_key + "\\Apps\\%d" % GAME, "/v", "Updating", "/t", "REG_DWORD", "/d", "1", "/f"])
	_reg(["add", windows.reg_key + "\\Apps\\%d" % OTHER, "/v", "Updating", "/t", "REG_DWORD", "/d", "0", "/f"])
	_reg(["add", windows.reg_key + "\\Apps\\990030", "/v", "Installed", "/t", "REG_DWORD", "/d", "1", "/f"])
	var updating: Dictionary = windows.read_updating()
	_check("Windows: um baixando, um parado, e o sem o valor é 'não sei' (%s)" % updating,
			updating == {GAME: true, OTHER: false})
	_reg(["delete", test_reg_root, "/f"])


# --- A Steam inventada -------------------------------------------------------

## Um caso novo: pasta vazia, relógio no começo e nenhum vigia ainda.
func _begin() -> void:
	_free_watch()  # o do caso anterior também acordaria com o hub e avisaria aqui
	folder = OS.get_temp_dir().replace("\\", "/").path_join("game_hub_vigia_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	_folders.append(folder)
	DirAccess.make_dir_recursive_absolute(folder + "/steamapps")
	DirAccess.make_dir_recursive_absolute(folder + "/logs")
	now = START
	_mtimes = {}
	states = []
	progresses = []
	others = []
	backend = SteamClientTestLibrary.new(folder, "teste")
	client._backend = backend
	library.reload()
	_write_folders([])


## Um caso que já começa com o GAME baixando (e o vigia já sabendo disso).
func _begin_downloading() -> void:
	_begin()
	_write_manifest(GAME, STARTED_FLAGS, 0, TOTAL)
	backend.updating[GAME] = true
	_start_watch()
	now += 1.0  # o que o caso escrever no log vem depois do manifesto


func _free_watch() -> void:
	if watch != null:
		watch.free()
		watch = null


func _start_watch() -> void:
	watch = load(WATCH_SCRIPT).new()
	# O relógio e as datas são os do teste, e não os do computador.
	watch.clock = func() -> float: return now
	watch.mtime_reader = func(path: String) -> int:
		return FileAccess.get_modified_time(path) if _real_mtimes else _mtimes.get(path, 0)
	watch.state_changed.connect(func(app_id: int, state: int) -> void:
		if app_id == GAME:
			states.append(state)
		else:
			others.append([app_id, state]))
	watch.progress_changed.connect(func(app_id: int, progress: float) -> void:
		if app_id == GAME:
			progresses.append(progress))
	root.add_child(watch)
	if watch._timer != null:
		watch._timer.stop()  # quem manda olhar é o teste


## Adianta o relógio e faz uma conferida inteira, sem thread.
func _look(seconds: float = 0.0) -> void:
	now += seconds
	watch._files.read()
	watch._update_installs(true)


## Espera a conferida que está na thread.
func _wait_task() -> void:
	var limit := Time.get_ticks_msec() + 10000
	while watch._task != -1 and Time.get_ticks_msec() < limit:
		await process_frame


func _pause(app_id: int, downloaded: int) -> void:
	_write_manifest(app_id, STARTED_FLAGS, downloaded, TOTAL)
	backend.updating[app_id] = false


func _resume(app_id: int, downloaded: int) -> void:
	_write_manifest(app_id, STARTED_FLAGS, downloaded, TOTAL)
	backend.updating[app_id] = true


func _manifest_path(app_id: int, where: String = "") -> String:
	return "%s/steamapps/appmanifest_%d.acf" % [folder if where.is_empty() else where, app_id]


func _manifest_text(app_id: int, flags: int, downloaded: int, total: int, result: int = 0) -> String:
	var fields := {"appid": app_id, "universe": 1, "name": "Avent\u00fara Inventada", "StateFlags": flags,
			"installdir": "Aventura Inventada", "SizeOnDisk": total, "UpdateResult": result,
			"BytesToDownload": total, "BytesDownloaded": downloaded}
	var text := "\"AppState\"\n{\n"
	for key: String in fields:
		text += "\t\"%s\"\t\t\"%s\"\n" % [key, fields[key]]
	text += "\t\"InstalledDepots\"\n\t{\n\t\t\"990011\"\n\t\t{\n\t\t\t\"size\"\t\t\"4\"\n\t\t}\n\t}\n"
	return text + "\t\"UserConfig\"\n\t{\n\t\t\"language\"\t\t\"brazilian\"\n\t}\n}\n"


func _write_manifest(app_id: int, flags: int, downloaded: int, total: int, result: int = 0, where: String = "") -> void:
	_write_text(_manifest_path(app_id, where), _manifest_text(app_id, flags, downloaded, total, result))


func _delete_manifest(app_id: int) -> void:
	DirAccess.remove_absolute(_manifest_path(app_id))


func _write_folders(extra: Array) -> void:
	var text := "\"libraryfolders\"\n{\n"
	var all: Array = [folder] + extra
	for i in all.size():
		text += "\t\"%d\"\n\t{\n\t\t\"path\"\t\t\"%s\"\n\t}\n" % [i, all[i]]
	_write_text(folder + "/steamapps/libraryfolders.vdf", text + "}\n")


func _log_path() -> String:
	return folder + "/logs/content_log.txt"


## Uma linha como a Steam escreve: a hora é a da parede, e não a UTC.
func _log_line(text: String) -> String:
	var local := int(now) + int(Time.get_time_zone_from_system()["bias"]) * 60
	return "[%s] %s\n" % [Time.get_datetime_string_from_unix_time(local, true), text]


func _write_log(text: String) -> void:
	_append_log(_log_line(text))


func _append_log(text: String) -> void:
	var exists := FileAccess.file_exists(_log_path())
	var file := FileAccess.open(_log_path(), FileAccess.READ_WRITE if exists else FileAccess.WRITE)
	file.seek_end()
	file.store_string(text)


func _write_text(path: String, text: String) -> void:
	_write_bytes(path, text.to_utf8_buffer())


func _write_bytes(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	_mtimes[path] = int(now)


func _remove_folder(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.include_hidden = true  # no Linux, a .local do caso da Steam de lá
	for sub in dir.get_directories():
		_remove_folder(path.path_join(sub))
	for file_name in dir.get_files():
		DirAccess.remove_absolute(path.path_join(file_name))
	DirAccess.remove_absolute(path)


func _reg(args: PackedStringArray) -> void:
	OS.execute("reg", args, [], true)


func _is_rising(values: Array) -> bool:
	for i in range(1, values.size()):
		if values[i] < values[i - 1]:
			return false
	return true


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
