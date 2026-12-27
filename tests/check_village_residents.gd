extends SceneTree
## Teste dos moradores da vila (Fase 26.7): quem mora em cada casa, a regra da troca e o
## user://village.json. Roda sem cidade: as listas são inventadas e entram direto.
##   - a primeira lista: o disco antes, os mais jogados perto do portão, sempre a mesma ordem;
##   - ninguém se muda com as horas, desinstalando, reabrindo ou sem a conta lida;
##   - o jogo do castelo que se instala: a troca só vale no fim, e o cancelamento a desfaz;
##   - as casas todas acesas, dois downloads juntos, o apagado que resolve se instalar;
##   - RPG novo, jogo que saiu da conta ou deixou de ser RPG, número de casas que muda;
##   - o arquivo: ida e volta, quebrado, com lixo, e a queda no meio da gravação;
##   - o arquivo bom não se perde: disco cheio, arquivo preso, arquivo de um hub mais novo.
## O arquivo é um só do teste: o village.json de quem roda não é tocado.

const Residents := preload("res://worlds/city/village/village_residents.gd")
const PATH := "user://teste_moradores.json"

var failures := 0
## Quantas vezes o sinal changed saiu.
var _changes := 0
var _warnings := WarningLog.new()


## Guarda os avisos que a Godot escreve no log.
class WarningLog extends Logger:
	var texts: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			texts.append(rationale if not rationale.is_empty() else code)


## Os moradores num disco cheio: só cabe a metade do arquivo, e ninguém conta que falhou.
class FullDisk extends Residents:
	var full := false

	func _write_new(text: String) -> void:
		super(text.left(text.length() >> 1) if full else text)


## Os moradores com o arquivo preso por outro programa: ele existe, mas não abre.
class StuckFile extends Residents:
	func _open_file(_file_path: String) -> FileAccess:
		return null


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	OS.add_logger(_warnings)
	_check_first_list()
	_check_nobody_moves()
	_check_castle_swap()
	_check_all_lit()
	_check_two_downloads()
	_check_owner_wants_house()
	_check_finished_while_closed()
	_check_new_and_gone()
	_check_house_count()
	_check_garbage()
	_check_write()
	_check_full_disk()
	_check_unreadable()
	_clean()
	OS.remove_logger(_warnings)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


# --- As regras -----------------------------------------------------------------------------

func _check_first_list() -> void:
	print("== a primeira lista ==")
	_clean()
	# 30 na conta (101 a 130, quanto maior o id, mais horas), 3 deles no disco.
	var minutes: Dictionary[int, int] = {}
	for app_id in _ids(101, 130):
		minutes[app_id] = app_id * 10
	minutes[103] = 0
	minutes[102] = 0
	var disk: Array[int] = [102, 110, 103]
	var residents := _open(24)
	residents.update(disk, _ids(101, 130), true, minutes)
	var expected: Array[int] = [110, 102, 103]
	for app_id in range(130, 108, -1):
		if app_id != 110:
			expected.append(app_id)
	_check("o disco antes, depois a conta, dos mais jogados aos menos", _homes(residents) == expected)
	_check("quem não coube está no castelo, na mesma ordem",
			residents.castle_games() == ([108, 107, 106, 105, 104, 101] as Array[int]))
	_check("cada jogo está num lugar só", _all_games(residents) == _ids(101, 130))
	_check("house_of e resident_of concordam", residents.house_of(110) == 0 and residents.house_of(109) == 23
			and residents.house_of(104) == -1 and residents.house_of(999) == -1 and residents.house_of(0) == -1)
	_check("casa que não existe não tem morador", residents.resident_of(-1) == 0 and residents.resident_of(24) == 0)

	_clean()
	disk.reverse()
	var account := _ids(101, 130)
	account.reverse()
	var again := _open(24)
	again.update(disk, account, true, minutes)
	_check("a mesma entrada em outra ordem dá a mesma vila", _homes(again) == expected)

	_clean()
	var dirty := _open(4)
	dirty.update([7, 7, 0, -3, 1 << 40], [7, 8, 8, -1], true, {7: -1, 8: 0})
	_check("app id repetido ou absurdo na lista não ganha casa", _homes(dirty) == ([7, 8, 0, 0] as Array[int]))


func _check_nobody_moves() -> void:
	print("== ninguém se muda sozinho ==")
	var residents := _small_village()
	var homes := _homes(residents)
	_check("a vila do teste: 1 e 2 acesas, 3 e 4 apagadas, 5 e 6 no castelo",
			homes == ([1, 2, 3, 4] as Array[int]) and residents.castle_games() == ([5, 6] as Array[int]))
	var text := _text()

	_changes = 0
	residents.update([1, 2], _ids(1, 6), true, {1: 0, 2: 5, 3: 10, 4: 9000, 5: 80000, 6: 70000})
	_check("mudar as horas não mexe em ninguém", _homes(residents) == homes)
	residents.update([2], _ids(1, 6), true, _hours())
	residents.mark_absent(2)
	_check("desinstalar não tira a casa", _homes(residents) == homes)
	_check("e nada disso avisa nem regrava", _changes == 0 and _text() == text)

	var reopened := _open(4)
	reopened.update([], _ids(1, 6), true, {6: 99999})
	_check("reabrir o hub sem nada no disco não mexe em ninguém", _homes(reopened) == homes)

	# A conta não carregou neste dia: só o disco. No dia seguinte, ela volta.
	var bad_day := _open(4)
	bad_day.update([1], [1], false, {})
	_check("sem a conta lida, ninguém sai de casa nem do castelo",
			_homes(bad_day) == homes and bad_day.castle_games() == ([5, 6] as Array[int]))
	var empty_day := _open(4)
	empty_day.update([], [], true, {})
	_check("uma conta lida sem nenhum RPG também não esvazia a vila", _homes(empty_day) == homes)
	var next_day := _open(4)
	next_day.update([1, 2], _ids(1, 6), true, _hours())
	_check("e no dia seguinte está tudo igual, inclusive o arquivo", _homes(next_day) == homes and _text() == text)


func _check_castle_swap() -> void:
	print("== um jogo do castelo se instala ==")
	var residents := _small_village()
	var text := _text()
	_changes = 0
	residents.mark_absent(6)
	_check("o pedido, sozinho, não muda nada", _homes(residents) == ([1, 2, 3, 4] as Array[int]) and _changes == 0)
	residents.mark_installing(6)
	_check("baixando, ele aparece na casa do apagado menos jogado",
			_homes(residents) == ([1, 2, 3, 6] as Array[int]) and residents.house_of(6) == 3)
	_check("e o apagado está na estante enquanto isso", residents.house_of(4) == -1
			and residents.castle_games() == ([4, 5] as Array[int]))
	_check("saiu um aviso", _changes == 1)
	residents.mark_installing(6)
	_check("dizer de novo que baixa não muda nada", _changes == 1 and residents.house_of(6) == 3)
	_check("o arquivo ainda é o de antes", _text() == text)
	var crashed := _open(4)
	_check("se o hub cair no meio, a tabuleta antiga está lá", _homes(crashed) == ([1, 2, 3, 4] as Array[int]))

	residents.mark_absent(6)
	_check("cancelado, a tabuleta antiga volta", _homes(residents) == ([1, 2, 3, 4] as Array[int])
			and residents.castle_games() == ([5, 6] as Array[int]) and _text() == text)
	residents.mark_installing(6)
	_check("pedido de novo, ganha a mesma casa", residents.house_of(6) == 3)
	residents.update([1, 2], _ids(1, 6), true, _hours())
	_check("uma lista nova no meio do download não o tira de lá", residents.house_of(6) == 3 and _text() == text)
	residents.mark_ready(6)
	_check("pronto, a casa é dele", _homes(residents) == ([1, 2, 3, 6] as Array[int])
			and residents.castle_games() == ([4, 5] as Array[int]))
	residents.mark_ready(6)
	_check("dizer de novo que está pronto não muda nada", _homes(residents) == ([1, 2, 3, 6] as Array[int]))
	var reopened := _open(4)
	reopened.update([1, 2, 6], _ids(1, 6), true, _hours())
	_check("e continua dele ao reabrir o hub", _homes(reopened) == ([1, 2, 3, 6] as Array[int]))

	# O apagado escolhido é o de menos horas, e não o da última casa.
	residents = _small_village()
	residents.update([1, 2], _ids(1, 6), true, {3: 5, 4: 50})
	residents.mark_installing(5)
	_check("o menos jogado de hoje é que cede a casa", _homes(residents) == ([1, 2, 5, 4] as Array[int]))

	_changes = 0
	residents.mark_installing(777)
	residents.mark_ready(777)
	residents.mark_absent(777)
	_check("um jogo que não é RPG da conta é ignorado", _changes == 0 and residents.house_of(777) == -1)


func _check_all_lit() -> void:
	print("== as 24 acesas ==")
	_clean()
	var residents := _open(24)
	residents.update(_ids(1, 24), _ids(1, 26), true, {})
	residents.mark_installing(25)
	_check("sem apagada, o download fica no castelo", residents.house_of(25) == -1
			and _homes(residents) == _ids(1, 24))
	residents.mark_ready(25)
	_check("e o jogo pronto também", _homes(residents) == _ids(1, 24)
			and residents.castle_games() == ([25, 26] as Array[int]))
	# Uma casa se apaga depois. Desinstalar não pode custar a casa a ninguém.
	residents.mark_absent(10)
	residents.mark_ready(25)
	residents.update(_without(_ids(1, 25), 10), _ids(1, 26), true, {})
	var reopened := _open(24)
	reopened.update(_without(_ids(1, 25), 10), _ids(1, 26), true, {})
	_check("uma casa que se apaga depois continua do dono dela",
			_homes(residents) == _ids(1, 24) and _homes(reopened) == _ids(1, 24))
	reopened.mark_absent(25)
	reopened.mark_installing(25)
	reopened.mark_ready(25)
	_check("instalado outra vez, com uma apagada, ele ganha a casa", reopened.house_of(25) == 9
			and reopened.house_of(10) == -1)

	# As 4 acesas e o 5 pronto no castelo. O 2 é desinstalado, e chega uma lista do disco ainda
	# velha (com o 2, sem o 5): em qualquer ordem, o 5 não toma a casa do 2.
	var stale: Array[int] = [1, 2, 3, 4]
	residents = _lit_village()
	residents.update(stale, _ids(1, 6), true, _hours())
	residents.mark_absent(2)
	residents.mark_ready(5)
	_check("lista velha antes dos avisos: a casa apagada continua do dono", _homes(residents) == stale)
	residents = _lit_village()
	residents.mark_absent(2)
	residents.mark_ready(5)
	residents.update(stale, _ids(1, 6), true, _hours())
	residents.update([1, 3, 4, 5], _ids(1, 6), true, _hours())
	_check("lista velha depois dos avisos: também", _homes(residents) == stale)
	_lit_village()
	_open(4).update([1, 3, 4], _ids(1, 6), true, _hours())
	residents = _open(4)
	residents.update([1, 3, 4, 5], _ids(1, 6), true, _hours())
	_check("o disco externo do 5 desligado por um dia: também", _homes(residents) == stale)


func _check_two_downloads() -> void:
	print("== dois downloads ao mesmo tempo ==")
	var residents := _small_village()
	residents.mark_installing(5)
	residents.mark_installing(6)
	_check("cada um numa casa", _homes(residents) == ([1, 2, 6, 5] as Array[int]))
	residents.mark_absent(5)
	_check("cancelar um não mexe no outro", _homes(residents) == ([1, 2, 6, 4] as Array[int]))
	residents.mark_installing(5)
	residents.mark_ready(6)
	residents.mark_ready(5)
	_check("os dois prontos, cada um com a sua", _homes(residents) == ([1, 2, 6, 5] as Array[int])
			and residents.castle_games() == ([3, 4] as Array[int]))

	# Com duas casas vazias, cada download também vai para a sua.
	residents = _small_village()
	residents.update([1, 2], [1, 2, 5, 6], true, _hours())
	residents.mark_installing(5)
	residents.mark_installing(6)
	_check("com casas vazias, cada um numa", _homes(residents) == ([1, 2, 5, 6] as Array[int]))

	# Só uma apagada para dois: o segundo fica no castelo, e no fim ganha a que sobrar.
	residents = _small_village()
	residents.mark_ready(3)
	residents.mark_installing(5)
	residents.mark_installing(6)
	_check("sem casa para o segundo, ele fica no castelo", residents.house_of(5) == 3 and residents.house_of(6) == -1
			and residents.castle_games() == ([4, 6] as Array[int]))
	residents.mark_absent(5)
	residents.mark_ready(6)
	_check("se o primeiro desiste, o segundo fica com a casa", _homes(residents) == ([1, 2, 3, 6] as Array[int]))


func _check_owner_wants_house() -> void:
	print("== o apagado que emprestou a casa também se instala ==")
	var residents := _small_village()
	residents.mark_installing(6)
	residents.mark_installing(4)
	_check("ele volta para a própria casa, e o outro vai para a próxima",
			_homes(residents) == ([1, 2, 6, 4] as Array[int]))
	residents.mark_ready(4)
	residents.mark_absent(6)
	_check("e o outro cancelado devolve a que pegou", _homes(residents) == ([1, 2, 3, 4] as Array[int]))
	_check("um morador baixando não perde a casa para ninguém", _resident_downloading_is_safe())

	# Os dois ficam prontos na mesma lista, sem aviso no meio (o hub dormia).
	residents = _small_village()
	residents.mark_installing(6)
	residents.update([1, 2, 4, 6], _ids(1, 6), true, {4: 40, 6: 90000})
	_check("prontos na mesma lista, o dono fica com a dele", _homes(residents) == ([1, 2, 6, 4] as Array[int])
			and residents.castle_games() == ([3, 5] as Array[int]))

	# O dono fica pronto sem ninguém ter dito que ele baixava.
	residents = _small_village()
	residents.mark_installing(6)
	residents.mark_ready(4)
	_check("o dono pronto de repente também volta para a dele", _homes(residents) == ([1, 2, 6, 4] as Array[int]))

	# O que perdeu a casa se instala com o hub fechado: vale a mesma regra para ele.
	residents = _small_village()
	residents.mark_ready(6)
	residents = _open(4)
	residents.update([1, 2, 4, 6], _ids(1, 6), true, _hours())
	_check("quem cedeu a casa ganha outra ao se instalar", _homes(residents) == ([1, 2, 4, 6] as Array[int]))


func _resident_downloading_is_safe() -> bool:
	var residents := _small_village()
	residents.mark_installing(4)
	residents.mark_installing(6)
	return _homes(residents) == ([1, 2, 6, 4] as Array[int])


func _check_finished_while_closed() -> void:
	print("== o download terminou com o hub fechado ==")
	_small_village()
	var reopened := _open(4)
	reopened.update([1, 2, 5], _ids(1, 6), true, _hours())
	_check("ao abrir, o jogo do castelo tem a casa do apagado menos jogado",
			_homes(reopened) == ([1, 2, 3, 5] as Array[int]) and reopened.house_of(4) == -1)
	_check("e isso foi para o arquivo", _homes(_open(4)) == ([1, 2, 3, 5] as Array[int]))


func _check_new_and_gone() -> void:
	print("== RPG novo, e jogo que sai ==")
	_clean()
	var residents := _open(4)
	residents.update([1], [1, 2], true, {})
	residents.update([1], [1, 2, 9], true, {9: 99999})
	_check("RPG novo ocupa uma casa de cenário, sem passar na frente de ninguém",
			_homes(residents) == ([1, 2, 9, 0] as Array[int]))

	residents = _small_village()
	_changes = 0
	residents.update([1, 2], _ids(1, 7), true, {7: 99999})
	_check("sem casa de cenário, ele vai para o castelo", _homes(residents) == ([1, 2, 3, 4] as Array[int])
			and residents.castle_games() == ([7, 5, 6] as Array[int]))
	_check("e a estante é avisada", _changes == 1)

	residents.update([1, 2], _without(_ids(1, 7), 3), true, _hours())
	_check("um jogo que saiu da conta deixa a casa vazia", _homes(residents) == ([1, 2, 0, 4] as Array[int]))
	residents.update([1, 2], _without(_ids(1, 7), 3), true, _hours())
	var reopened := _open(4)
	reopened.update([1, 2], _without(_ids(1, 7), 3), true, _hours())
	_check("e ela segue vazia: ninguém do castelo se muda sozinho",
			_homes(residents) == ([1, 2, 0, 4] as Array[int]) and _homes(reopened) == ([1, 2, 0, 4] as Array[int]))
	reopened.mark_installing(5)
	_check("quem se instala prefere a casa vazia a tirar alguém", _homes(reopened) == ([1, 2, 5, 4] as Array[int]))
	reopened.update([1, 2], _without(_without(_ids(1, 8), 3), 5), true, _hours())
	_check("quem saiu da conta no meio do download larga a casa",
			_homes(reopened) == ([1, 2, 8, 4] as Array[int]) and reopened.castle_games() == ([6, 7] as Array[int]))

	# O 4 emprestou a casa ao 6 e sai da conta: a casa parece igual, mas a estante mudou.
	residents = _small_village()
	residents.mark_installing(6)
	_changes = 0
	residents.update([1, 2], _without(_ids(1, 6), 4), true, _hours())
	_check("quem emprestou a casa e saiu da conta some da estante, com aviso",
			residents.castle_games() == ([5] as Array[int]) and residents.house_of(6) == 3 and _changes == 1)

	# Fora da conta, mas no disco (emprestado pela família): continua em casa.
	residents = _small_village()
	residents.update([1, 2], _without(_ids(1, 6), 2), true, _hours())
	_check("um jogo só do disco não sai", residents.house_of(2) == 1)

	# Deixar de ser RPG é sumir das duas listas de RPG, mesmo instalado.
	residents.update([2], _without(_ids(1, 6), 1), true, _hours())
	_check("quem deixa de ser RPG deixa a casa vazia", _homes(residents) == ([0, 2, 3, 4] as Array[int]))
	residents.update([1, 2], _ids(1, 6), true, _hours())
	_check("e, se voltar a ser, volta para ela", _homes(residents) == ([1, 2, 3, 4] as Array[int]))


func _check_house_count() -> void:
	print("== o número de casas muda ==")
	_small_village()
	var bigger := _open(5)
	bigger.update([1, 2], _ids(1, 6), true, _hours())
	_check("com uma casa a mais, ninguém se muda e ela ganha o mais jogado do castelo",
			_homes(bigger) == _ids(1, 5) and bigger.castle_games() == ([6] as Array[int]))
	_small_village()
	var smaller := _open(3)
	smaller.update([1, 2], _ids(1, 6), true, _hours())
	_check("com uma a menos, só o da casa cortada vai para o castelo",
			_homes(smaller) == _ids(1, 3) and smaller.castle_games() == ([4, 5, 6] as Array[int]))
	_small_village()
	smaller = _open(3)
	smaller.update([1, 4], _ids(1, 6), true, _hours())
	_check("mas um aceso cortado fica com a casa do apagado menos jogado",
			_homes(smaller) == ([1, 2, 4] as Array[int]))


# --- O arquivo -----------------------------------------------------------------------------

func _check_garbage() -> void:
	print("== arquivo quebrado ou com lixo ==")
	var fresh: Array[int] = [1, 2, 3, 4]
	# Cada arquivo destes não vale nada: a vila sai como na primeira vez.
	var useless: Dictionary[String, String] = {
		"vazio": "",
		"cortado no meio": '{"version":1,"houses":[4,3,2',
		"que não é um dicionário": "[4,3,2,1]",
		"sem versão": '{"houses":[4,3,2,1],"castle":[]}',
		"de uma versão que não existe": '{"version":0,"houses":[4,3,2,1],"castle":[]}',
		"com a versão em texto": '{"version":"1","houses":[4,3,2,1],"castle":[]}',
		"com as casas em texto": '{"version":1,"houses":"4321","castle":7,"waiting":null}',
		"grande demais": '{"version":1,"houses":[4,3,2,1],"castle":[]}' + " ".repeat(1024 * 1024),
	}
	for label in useless:
		_write(useless[label])
		var residents := _open(4)
		residents.update([1, 2], _ids(1, 6), true, _hours())
		_check("arquivo %s vira lista nova" % label, _homes(residents) == fresh
				and residents.castle_games() == ([5, 6] as Array[int]))
		_check("  e o seguinte já é bom", _homes(_open(4)) == fresh)

	# Aqui a casa 3 (a do 2) é boa, e o resto é lixo.
	for bad: String in ['"4"', "-4", "4.5", "1e300", "99999999999", "true", "null", "{}", "[4]"]:
		_write('{"version":1,"houses":[%s,0,0,2],"castle":[%s],"waiting":[%s]}' % [bad, bad, bad])
		var residents := _open(4)
		_check("casa com %s fica vazia, e a boa se mantém" % bad, _homes(residents) == ([0, 0, 0, 2] as Array[int])
				and residents.castle_games().is_empty())
	_write('{"version":1,"houses":[3,3,2,1,5,6],"castle":[3,5,5],"waiting":[6,2]}')
	var repeated := _open(4)
	_check("repetido vale só na primeira casa, e casa que não existe não conta",
			_homes(repeated) == ([3, 0, 2, 1] as Array[int]) and repeated.castle_games() == ([5] as Array[int]))
	repeated.update([1, 2], _ids(1, 6), true, _hours())
	_check("depois da lista, cada jogo está num lugar só", _all_games(repeated) == _ids(1, 6))


func _check_write() -> void:
	print("== a gravação ==")
	_small_village()
	var text := _text()
	_check("não sobra arquivo ao lado", not FileAccess.file_exists(PATH + ".novo"))
	var data: Variant = JSON.parse_string(text)
	var only_numbers: bool = data is Dictionary and data.size() == 4 and data.has("version")
	if only_numbers:
		for key: String in ["houses", "castle", "waiting"]:
			only_numbers = only_numbers and data[key] is Array and data[key].all(
					func(value: Variant) -> bool: return (value is float or value is int) and value < 1000)
	_check("o arquivo só tem a versão e números de jogo", only_numbers)

	# A queda no meio da escrita: o arquivo ao lado ficou pela metade, e vale o antigo.
	_write('{"version":1,"houses":[6,5', PATH + ".novo")
	_check("com a gravação cortada, vale o arquivo antigo", _homes(_open(4)) == ([1, 2, 3, 4] as Array[int]))
	# A queda no meio da troca: só sobrou o de lado, inteiro.
	DirAccess.remove_absolute(PATH)
	_write(text, PATH + ".novo")
	_check("se só sobrou o arquivo ao lado, vale ele", _homes(_open(4)) == ([1, 2, 3, 4] as Array[int]))
	_check("e ele já virou o principal", _text() == text and not FileAccess.file_exists(PATH + ".novo"))

	var reader := _open(4, true)
	reader.update([1, 2], _ids(1, 6), true, _hours())
	reader.mark_installing(5)
	reader.mark_ready(5)
	_check("a segunda janela de teste muda a vila dela, mas não o arquivo",
			reader.house_of(5) == 3 and _text() == text)
	DirAccess.remove_absolute(PATH)
	_write(text, PATH + ".novo")
	reader = _open(4, true)
	_check("e nem troca o nome do arquivo ao lado", _homes(reader) == ([1, 2, 3, 4] as Array[int])
			and not FileAccess.file_exists(PATH) and FileAccess.file_exists(PATH + ".novo"))


func _check_full_disk() -> void:
	print("== o disco cheio ==")
	_small_village()
	var text := _text()
	var residents := FullDisk.new(4, false, PATH)
	residents.update([1, 2], _ids(1, 6), true, _hours())
	residents.full = true
	_warnings.texts.clear()
	residents.mark_installing(6)
	residents.mark_ready(6)
	_check("a gravação que falhou deixa o arquivo bom no lugar", _text() == text)
	_check("e sai um aviso no log, sem o caminho", _one_warning())
	_check("reabrir dá a vila de antes", _homes(_open(4)) == ([1, 2, 3, 4] as Array[int]))
	residents.full = false
	residents.mark_ready(6)
	_check("com espaço de novo, a próxima gravação vale", _homes(_open(4)) == ([1, 2, 3, 6] as Array[int]))


func _check_unreadable() -> void:
	print("== o arquivo bom que não deu para ler ==")
	# A ordem do arquivo é outra de propósito: uma lista nova daria 1, 2, 3, 4.
	var text := '{"castle":[5,6],"houses":[4,3,2,1],"version":1,"waiting":[]}'
	_clean()
	_write(text)
	_warnings.texts.clear()
	var residents: Residents = StuckFile.new(4, false, PATH)
	residents.update([1, 2], _ids(1, 6), true, _hours())
	residents.mark_ready(6)
	_check("preso por outro programa ao abrir, ele fica como estava", _text() == text)
	_check("e sai um aviso no log, sem o caminho", _one_warning())
	_check("na próxima vez, a vila é a de sempre", _homes(_open(4)) == ([4, 3, 2, 1] as Array[int]))

	text = '{"version":2,"houses":[4,3,2,1],"castle":[],"novidade":true}'
	_write(text)
	_warnings.texts.clear()
	residents = _open(4)
	residents.update([1, 2], _ids(1, 6), true, _hours())
	_check("o arquivo de um hub mais novo não é regravado", _text() == text and _one_warning())

	_clean()
	_warnings.texts.clear()
	residents = StuckFile.new(4, false, PATH)
	residents.update([1, 2], _ids(1, 6), true, _hours())
	_check("sem arquivo nenhum (a primeira vez), grava sem aviso", not _text().is_empty() and _warnings.texts.is_empty())


func _one_warning() -> bool:
	return _warnings.texts.size() == 1 and not _warnings.texts[0].contains("moradores.json") \
			and not _warnings.texts[0].contains("://")


# --- Ajudas --------------------------------------------------------------------------------

## Uma vila de 4 casas, já gravada: 1 e 2 no disco, 3 e 4 apagadas, 5 e 6 no castelo.
func _small_village() -> Residents:
	_clean()
	var residents := _open(4)
	residents.update([1, 2], _ids(1, 6), true, _hours())
	return residents


## A mesma, com as 4 acesas e o 5 pronto no castelo.
func _lit_village() -> Residents:
	_clean()
	var residents := _open(4)
	residents.update([1, 2, 3, 4], _ids(1, 6), true, _hours())
	residents.mark_ready(5)
	return residents


## Quanto menor o número do jogo, mais horas.
func _hours() -> Dictionary[int, int]:
	return {1: 600, 2: 500, 3: 400, 4: 300, 5: 200, 6: 100}


func _open(houses: int, read_only: bool = false) -> Residents:
	var residents := Residents.new(houses, read_only, PATH)
	residents.changed.connect(func() -> void: _changes += 1)
	return residents


func _homes(residents: Residents) -> Array[int]:
	var homes: Array[int] = []
	for house in residents.house_count():
		homes.append(residents.resident_of(house))
	return homes


## Todos os jogos das casas e do castelo, em ordem. Um repetido apareceria duas vezes.
func _all_games(residents: Residents) -> Array[int]:
	var games := residents.castle_games()
	for app_id in _homes(residents):
		if app_id != 0:
			games.append(app_id)
	games.sort()
	return games


func _ids(first: int, last: int) -> Array[int]:
	var ids: Array[int] = []
	for app_id in range(first, last + 1):
		ids.append(app_id)
	return ids


func _without(ids: Array[int], app_id: int) -> Array[int]:
	var rest := ids.duplicate()
	rest.erase(app_id)
	return rest


func _text() -> String:
	return FileAccess.get_file_as_string(PATH)


func _write(text: String, path: String = PATH) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _clean() -> void:
	for path: String in [PATH, PATH + ".novo"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
