class_name VillageResidents
extends RefCounted
## OS MORADORES da vila (Fase 26.7): que jogo mora em cada casa, e quem fica na estante do
## castelo. Só faz contas e guarda o user://village.json, que ninguém mais lê nem grava. Não
## conhece nó nenhum: as listas chegam de fora, e as casas são números (a 0 é a mais perto do
## portão).
##
## Uso, NESTA ORDEM:
##   var residents := VillageResidents.new(24, AppConfig.is_read_only())
##   # 1. com as horas já lidas: é o primeiro update que decide a primeira lista, para sempre
##   residents.update(rpgs_do_disco, rpgs_da_conta, OwnedGames.has_account(), minutos)
##   # 2. DEPOIS de cada update (um jogo que ele ainda não viu é ignorado aqui), o estado de
##   #    cada download em andamento; e, daí em diante, a cada InstallWatch.state_changed:
##   #   na fila, baixando ou pausado -> mark_installing(app_id)
##   #   pronto                       -> mark_ready(app_id)
##   #   nada ou pedido               -> mark_absent(app_id)
##   residents.resident_of(3)      # o jogo na tabuleta da casa 3 (0 = casa de cenário)
##   residents.house_of(app_id)    # a casa do jogo (-1 = está no castelo)
##   residents.castle_games()      # os jogos da estante
##
## As regras:
##   - quem tem casa não se muda. Horas, desinstalar e reabrir o hub não mexem em ninguém;
##   - jogo novo ocupa uma casa de cenário; sem nenhuma, vai para o castelo;
##   - jogo do castelo que se instala fica com uma casa de cenário ou com a do apagado menos
##     jogado. Durante o download a casa é só emprestada: nada vai para o arquivo. Com todas
##     as casas acesas, ele fica no castelo, mesmo que uma se apague depois;
##   - jogo que saiu da conta e do disco (ou deixou de ser RPG) deixa a casa vazia. Sem a conta
##     lida, ninguém sai.
##
## As três funções mark_* dizem o ESTADO do jogo, e não o que aconteceu: repetir ou pular uma
## delas não estraga nada, e o que terminou com o hub fechado se acerta no próximo update().

## Mudou quem está em alguma casa, ou quem está no castelo.
signal changed

const PATH: String = "user://village.json"
const FILE_VERSION: int = 1
const MAX_FILE_BYTES: int = 1024 * 1024
const MAX_APP_ID: int = 0x7FFFFFFF

var _path: String
## Não grava nada: é a segunda janela de teste, ou o arquivo é bom e não deu para ler.
var _read_only: bool
## O morador de cada casa, como vai para o arquivo (0 = casa de cenário).
var _homes: Array[int] = []
## Os jogos conhecidos que não têm casa. true = já estava no disco quando não havia casa para
## ele, e por isso não toma a de ninguém depois.
var _castle: Dictionary[int, bool] = {}
## Os jogos baixando agora e a casa onde aparecem (-1 = no castelo). Só na memória. Um morador
## que baixa está sempre na própria casa.
var _installing: Dictionary[int, int] = {}
var _disk: Dictionary[int, bool] = {}
var _minutes: Dictionary[int, int] = {}
## O texto que está no arquivo, para só gravar quando algo muda.
var _saved_text: String = ""


## read_only: a segunda janela de teste (AppConfig.is_read_only) não grava, porque o arquivo é
## o mesmo da primeira. Só o teste troca o caminho.
func _init(house_count: int, read_only: bool, path: String = PATH) -> void:
	_path = path
	_read_only = read_only
	_homes.resize(house_count)
	_load()


# --- Perguntas -----------------------------------------------------------------------------

func house_count() -> int:
	return _homes.size()


## O jogo que aparece na casa: quem está baixando com ela emprestada ou, senão, o morador.
func resident_of(house: int) -> int:
	if house < 0 or house >= _homes.size():
		return 0
	var guest: Variant = _installing.find_key(house)
	return guest if guest != null else _homes[house]


## A casa onde o jogo aparece, ou -1. O morador que emprestou a casa está no castelo.
func house_of(app_id: int) -> int:
	if _installing.has(app_id):
		return _installing[app_id]
	if app_id <= 0:
		return -1
	var home := _homes.find(app_id)
	return home if resident_of(home) == app_id else -1


## Quem está na estante do castelo: os do disco primeiro, dos mais jogados aos menos. Sem a
## conta lida, a lista traz também os que o arquivo lembra, e deles não se sabe o nome.
func castle_games() -> Array[int]:
	var games: Array[int] = []
	for app_id: int in _castle.keys() + _homes:
		if app_id > 0 and house_of(app_id) < 0:
			games.append(app_id)
	games.sort_custom(_comes_first)
	return games


# --- O que chega de fora -------------------------------------------------------------------

## As listas de agora, só com RPGs. account_read = false quer dizer que a conta não foi lida, e
## aí a ausência de um jogo não prova nada. minutes: jogo -> minutos jogados (quem falta = 0).
func update(disk: Array[int], account: Array[int], account_read: bool, minutes: Dictionary[int, int]) -> void:
	var before := _picture()
	_minutes = minutes.duplicate()
	_disk.clear()
	for app_id in disk:
		if _is_app_id(app_id):
			_disk[app_id] = true
	var current: Dictionary[int, bool] = _disk.duplicate()
	for app_id in account:
		if _is_app_id(app_id):
			current[app_id] = true

	# Uma conta sem nenhum RPG é mais provável ser leitura ruim: não esvazia a vila por isso.
	if account_read and not account.is_empty():
		_forget_missing(current)

	# A primeira lista também sai daqui: com a vila vazia, todos são novos.
	var in_order: Array[int] = []
	in_order.assign(current.keys())
	in_order.sort_custom(_comes_first)
	for app_id in in_order:
		if _disk.has(app_id):
			_settle(app_id)
		elif not _knows(app_id):
			var house := _empty_house()
			if house >= 0:
				_homes[house] = app_id
			else:
				_castle[app_id] = false
	_finish(before)


## O jogo está na fila, baixando ou pausado. Se ele é do castelo, uma casa aparece como dele até
## o fim. Um jogo que não é RPG da conta é ignorado.
func mark_installing(app_id: int) -> void:
	if not _knows(app_id) or _installing.has(app_id):
		return
	var before := _picture()
	_leave_disk(app_id)
	var home := _homes.find(app_id)
	if home >= 0:
		_installing[app_id] = home
		_send_guest_away(home, app_id)
	else:
		_installing[app_id] = _house_to_take()
	_finish(before)


## O jogo está pronto no disco. Aqui a troca vale, e vai para o arquivo.
func mark_ready(app_id: int) -> void:
	if not _knows(app_id):
		return
	var before := _picture()
	_disk[app_id] = true
	_settle(app_id)
	_finish(before)


## O jogo não está no disco nem baixando (cancelado ou desinstalado). A casa emprestada volta.
func mark_absent(app_id: int) -> void:
	if not _knows(app_id):
		return
	var before := _picture()
	_leave_disk(app_id)
	_installing.erase(app_id)
	_finish(before)


# --- A regra -------------------------------------------------------------------------------

## Dá lugar a um jogo que está no disco. Quem já tem casa fica nela.
func _settle(app_id: int) -> void:
	var house: int = _installing.get(app_id, -1)
	_installing.erase(app_id)
	var home := _homes.find(app_id)
	if home >= 0:
		_send_guest_away(home, app_id)
		return
	if _castle.get(app_id, false):
		return
	# O dono da casa emprestada também pode ter ficado pronto, na mesma lista: aí ela é dele.
	if house < 0 or _disk.has(_homes[house]):
		house = _house_to_take()
	if house < 0:
		_castle[app_id] = true
		return
	if _homes[house] > 0:
		_castle[_homes[house]] = false
	_homes[house] = app_id
	_castle.erase(app_id)


## O morador precisa da própria casa: quem estava baixando nela procura outra.
func _send_guest_away(house: int, resident: int) -> void:
	for guest: int in _installing.keys():
		if guest != resident and _installing[guest] == house:
			_installing[guest] = _house_to_take()


## A casa para um jogo do castelo: uma de cenário ou a do apagado menos jogado (-1 = nenhuma).
## Uma casa em que alguém está baixando nunca entra na conta.
func _house_to_take() -> int:
	var best := _empty_house()
	if best >= 0:
		return best
	for house in _homes.size():
		if _disk.has(_homes[house]) or _installing.values().has(house):
			continue
		if best < 0 or _comes_first(_homes[best], _homes[house]):
			best = house
	return best


func _empty_house() -> int:
	for house in _homes.size():
		if _homes[house] == 0 and not _installing.values().has(house):
			return house
	return -1


func _forget_missing(current: Dictionary[int, bool]) -> void:
	for house in _homes.size():
		if not current.has(_homes[house]):
			_homes[house] = 0
	for app_id: int in _castle.keys():
		if not current.has(app_id):
			_castle.erase(app_id)
	for app_id: int in _installing.keys():
		if not current.has(app_id):
			_installing.erase(app_id)


func _leave_disk(app_id: int) -> void:
	_disk.erase(app_id)
	if _castle.has(app_id):
		_castle[app_id] = false


func _knows(app_id: int) -> bool:
	return app_id > 0 and (_castle.has(app_id) or _homes.has(app_id))


## A ordem dos jogos: o disco antes, depois os mais jogados, e o app id no empate.
func _comes_first(a: int, b: int) -> bool:
	if _disk.has(a) != _disk.has(b):
		return _disk.has(a)
	# A Steam responde -1 quando não sabe as horas: vale como nunca jogado.
	var minutes_a := maxi(_minutes.get(a, 0), 0)
	var minutes_b := maxi(_minutes.get(b, 0), 0)
	return minutes_a > minutes_b if minutes_a != minutes_b else a < b


## Quem aparece em cada casa e todos os que podem estar no castelo (um morador também pode, com
## a casa emprestada), para saber se algo mudou.
func _picture() -> Array:
	return [range(_homes.size()).map(resident_of), _castle.keys(), _homes.duplicate()]


func _finish(before: Array) -> void:
	_save()
	if _picture() != before:
		changed.emit()


# --- O arquivo -----------------------------------------------------------------------------
# {"version": 1, "houses": [app id ou 0, na ordem das casas], "castle": [...], "waiting": [...]}
# "waiting" são os do castelo que valem true no _castle. Só números: nem nome de jogo, nem
# SteamID. É dado de fora: o que não serve é ignorado, e o jogo volta a contar como novo.

func _load() -> void:
	var data := _read()
	var houses: Array = _list(data, "houses")
	for house in mini(houses.size(), _homes.size()):
		var app_id := _to_app_id(houses[house])
		if app_id > 0 and not _homes.has(app_id):
			_homes[house] = app_id
	# A vila cresceu desde a gravação: sem lembrar do castelo, os jogos dele contam como novos e
	# enchem as casas a mais. (Se ela diminuiu, os das casas cortadas é que contam como novos.)
	if houses.size() < _homes.size():
		return
	for value: Variant in _list(data, "castle"):
		var app_id := _to_app_id(value)
		if app_id > 0 and not _homes.has(app_id):
			_castle[app_id] = false
	for value: Variant in _list(data, "waiting"):
		var app_id := _to_app_id(value)
		if _castle.has(app_id):
			_castle[app_id] = true


## O arquivo, ou {}. Se o hub caiu bem no meio da troca, o bom é o ".novo": ele toma o lugar já,
## para a próxima gravação não escrever por cima da única cópia.
## Um arquivo preso por outro programa, ou de um hub mais novo, é bom e não dá para ler: nesta
## sessão nada é gravado, para não perdê-lo. O quebrado não tem o que salvar: vira lista nova.
func _read() -> Dictionary:
	for path: String in [_path, _new_path()]:
		var file := _open_file(path)
		if file == null and FileAccess.file_exists(path):
			_stop_saving()
		if file == null or file.get_length() > MAX_FILE_BYTES:
			continue
		var text := file.get_as_text()
		file.close()
		var json := JSON.new()
		if json.parse(text) != OK or not json.data is Dictionary:
			continue
		var version := _to_app_id(json.data.get("version"))
		if version > FILE_VERSION:
			_stop_saving()
		if version != FILE_VERSION:
			continue
		if path == _path:
			_saved_text = text
		elif not _read_only and DirAccess.rename_absolute(path, _path) == OK:
			_saved_text = text
		return json.data
	return {}


func _stop_saving() -> void:
	_read_only = true
	push_warning("Não consegui ler os moradores da vila. Nada será gravado até reabrir o hub.")


## Grava ao lado, confere e só depois troca: o arquivo nunca fica pela metade.
func _save() -> void:
	var waiting: Array[int] = []
	for app_id: int in _castle:
		if _castle[app_id]:
			waiting.append(app_id)
	var text := JSON.stringify({"version": FILE_VERSION, "houses": _homes, "castle": _castle.keys(),
			"waiting": waiting})
	if _read_only or text == _saved_text:
		return
	_write_new(text)
	# Com o disco cheio, a escrita falha no close(), e a Godot não conta: só relendo se sabe.
	if FileAccess.get_file_as_string(_new_path()) == text \
			and DirAccess.rename_absolute(_new_path(), _path) == OK:
		_saved_text = text
	else:
		push_warning("Não consegui gravar os moradores da vila.")


# As duas são separadas para o teste poder fazer a leitura e a escrita falharem.

func _open_file(path: String) -> FileAccess:
	return FileAccess.open(path, FileAccess.READ)


func _write_new(text: String) -> void:
	var file := FileAccess.open(_new_path(), FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()


func _new_path() -> String:
	return _path + ".novo"


func _list(data: Dictionary, key: String) -> Array:
	var value: Variant = data.get(key)
	return value if value is Array else []


## Um número inteiro do JSON (que só tem decimais) dentro da faixa, ou 0.
func _to_app_id(value: Variant) -> int:
	if not (value is float or value is int):
		return 0
	if value < 1 or value > MAX_APP_ID or value != floorf(value):
		return 0
	return int(value)


func _is_app_id(app_id: int) -> bool:
	return app_id >= 1 and app_id <= MAX_APP_ID
