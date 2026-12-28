extends SceneTree
## Teste do que os amigos jogaram há pouco (Fase 27.2): FriendRecents e as tags do StoreInfo
## que não são gravadas.
##
## Roda em duas partes:
##   1. Fora: tira um retrato da pasta user:// inteira, abre outra Godot com este mesmo script
##      e "-- --dentro", e lê TUDO o que ela escreveu, também os erros. Nada pode ter a chave, um
##      endereço, um SteamID, o nome de um amigo ou de um jogo dele. E a pasta tem de sair igual.
##   2. Dentro: as conferências. A Steam e a loja são um servidor pequeno neste PC (FakeSteam),
##      e os pedidos são de verdade: o tamanho, o tempo-limite e os erros são os da Godot.
##
## Os textos das conferências não citam nome nem número de ninguém: a parte 1 acharia.

const INSIDE_FLAG := "--dentro"
const KEY := "CHAVEFALSA00112233445566778899AA"
const NEW_KEY := "OUTRACHAVE99887766554433221100BB"
const FRIEND_NAME := "Zuleica"
const GAME_NAME := "Segredinho"
const MARK := "MARCA-DA-SAIDA-DE-ERRO"
## O que nunca pode aparecer na saída da Godot.
const SECRETS: Array[String] = [KEY, NEW_KEY, "7656119", FRIEND_NAME, GAME_NAME, "steamid=", "key=", "127.0.0.1", "GetRecentlyPlayed", "input_json"]
const STORE_FILE := "user://cache/store_info.json"

## Da Steam de teste: o Skyrim está no disco (RPG); o outro, só na conta (RPG pelas tags do PC).
const SKYRIM := 489830
const ACCOUNT_RPG := 9500001
## Jogos que só os amigos têm.
const FRIEND_RPG := 8800001
const FRIEND_ACTION := 8800002
const FRIEND_UNKNOWN := 8800003
const TAG_RPG := 122
const TAG_ACTION := 19

var failures := 0
var recents: Node
var service: Node
var store: Node
var window: Node
var config: ConfigFile
var steam: FakeSteam
var changes := 0


## Um servidor HTTP que responde o que o teste mandar. Continua com o hub dormindo, como a internet.
class FakeSteam extends Node:
	var server := TCPServer.new()
	var url := ""
	## SteamID -> {"code", "body", "headers"}; {} = desliga na cara. Quem não está aqui recebe o "usual".
	var answers: Dictionary = {}
	var usual: Dictionary = {}
	var store_answer: Dictionary = {}
	## Segura as respostas até o teste soltar.
	var hold := false
	var hold_store := false
	## O que foi pedido desde o último clear(): SteamIDs, chaves e listas de App IDs.
	var asked: Array[String] = []
	var keys: Array[String] = []
	var store_asked: Array = []
	var most_at_once := 0
	var _peers: Array[Dictionary] = []

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		server.listen(0, "127.0.0.1")
		url = "http://127.0.0.1:%d" % server.get_local_port()

	func clear() -> void:
		asked.clear()
		keys.clear()
		store_asked.clear()
		most_at_once = 0

	func _process(_delta: float) -> void:
		while server.is_connection_available():
			_peers.append({"tcp": server.take_connection(), "text": "", "path": ""})
		for peer in _peers:
			var tcp: StreamPeerTCP = peer["tcp"]
			tcp.poll()
			if tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
				peer["done"] = true
			elif peer["path"].is_empty():
				if tcp.get_available_bytes() > 0:
					peer["text"] += tcp.get_utf8_string(tcp.get_available_bytes())
				if peer["text"].contains("\r\n\r\n"):
					peer["path"] = peer["text"].get_slice(" ", 1)
					_note(peer["path"])
		most_at_once = maxi(most_at_once, _peers.filter(func(p: Dictionary) -> bool:
			return p["path"].begins_with("/recentes") and not p.has("done")).size())
		for peer in _peers:
			if peer.has("done") or peer["path"].is_empty():
				continue
			var to_store: bool = peer["path"].begins_with("/loja")
			if hold_store if to_store else hold:
				continue
			_reply(peer["tcp"], store_answer if to_store else answers.get(_field(peer["path"], "steamid"), usual))
			peer["done"] = true
		_peers = _peers.filter(func(p: Dictionary) -> bool: return not p.has("done"))

	func _note(path: String) -> void:
		if path.begins_with("/loja"):
			var input: Dictionary = JSON.parse_string(_field(path, "input_json").uri_decode())
			store_asked.append(input["ids"].map(func(id: Dictionary) -> int: return int(id["appid"])))
		else:
			asked.append(_field(path, "steamid"))
			keys.append(_field(path, "key"))

	func _field(path: String, field: String) -> String:
		for part in path.get_slice("?", 1).split("&"):
			if part.begins_with(field + "="):
				return part.trim_prefix(field + "=")
		return ""

	func _reply(tcp: StreamPeerTCP, answer: Dictionary) -> void:
		if not answer.is_empty():
			var body: PackedByteArray = answer.get("body", PackedByteArray())
			var headers: String = answer.get("headers", "Content-Length: %d\r\n" % body.size())
			tcp.put_data(("HTTP/1.1 %d X\r\nConnection: close\r\n%s\r\n" % [answer["code"], headers]).to_utf8_buffer())
			tcp.put_data(body)
		tcp.disconnect_from_host()


func _initialize() -> void:
	if INSIDE_FLAG in OS.get_cmdline_user_args():
		_run_inside()
	else:
		_run_outside()


# --- Parte 1: fora ---------------------------------------------------------------------------

func _run_outside() -> void:
	await process_frame
	var account := root.get_node("OwnedGames")
	if not account.is_loaded():
		await account.loaded  # o cache da conta já foi gravado: não é novidade da outra Godot
	var before := _photo("user://")
	var args := PackedStringArray(["--headless", "--verbose", "--path", ProjectSettings.globalize_path("res://"),
			"-s", "res://tests/check_friend_recents.gd", "--", INSIDE_FLAG])
	var output: Array = []
	OS.execute(OS.get_executable_path(), args, output, true)
	var text := "\n".join(PackedStringArray(output))
	for line in text.split("\n"):
		if line.begins_with("  [") or line.begins_with("==") or line.contains("SCRIPT ERROR"):
			print(_latin1_to_utf8(line.strip_edges(false)))
	_check("a parte de dentro passou inteira", text.contains("RESULTADO DE DENTRO: TUDO OK") and not text.contains("SCRIPT ERROR"))

	print("== o que ficou no disco e no log ==")
	var after := _photo("user://")
	var changed_files: Array = after.keys().filter(func(path: String) -> bool: return before.get(path) != after[path])
	changed_files.append_array(before.keys().filter(func(path: String) -> bool: return not after.has(path)))
	_check("o retrato da pasta viu os arquivos (%d)" % before.size(), before.has("user://config.cfg"))
	_check("nenhum arquivo novo, mudado ou apagado em user:// %s" % str(changed_files), changed_files.is_empty())
	_check("a saída lida tem também a de erro", text.contains(MARK + "-1") and text.contains(MARK + "-2"))
	var logs := text
	for path: String in _files("user://logs"):
		logs += FileAccess.get_file_as_string(path)
	for i in SECRETS.size():
		var lines: Array = Array(logs.split("\n")).filter(func(line: String) -> bool: return line.contains(SECRETS[i]))
		_check("nada de pessoal no log (busca %d de %d)" % [i + 1, SECRETS.size()], lines.is_empty())
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## Caminho -> conteúdo (resumido) de tudo o que há na pasta. O log da própria Godot fica de fora: o
## que ele diz é conferido à parte.
func _photo(folder: String) -> Dictionary:
	var photo := {}
	for path in _files(folder):
		if not path.begins_with("user://logs/"):
			photo[path] = FileAccess.get_md5(path)
	return photo


## A saída da outra Godot chega em Latin-1 no Windows: volta para UTF-8 (os acentos).
func _latin1_to_utf8(line: String) -> String:
	var bytes := PackedByteArray()
	for letter in line:
		if letter.unicode_at(0) > 0xFF:
			return line  # já veio certa
		bytes.append(letter.unicode_at(0))
	return bytes.get_string_from_utf8()


func _files(folder: String) -> Array[String]:
	var files: Array[String] = []
	for file_name in DirAccess.get_files_at(folder):
		files.append(folder.path_join(file_name))
	for child in DirAccess.get_directories_at(folder):
		files.append_array(_files(folder.path_join(child)))
	return files


# --- Parte 2: dentro -------------------------------------------------------------------------

func _run_inside() -> void:
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	recents = root.get_node("FriendRecents")
	service = root.get_node("FriendsService")
	store = root.get_node("StoreInfo")
	window = root.get_node("HubWindow")
	config = root.get_node("AppConfig")._config
	if not root.get_node("OwnedGames").is_loaded():
		await root.get_node("OwnedGames").loaded
	config.set_value("steam", "web_api_key", KEY)  # só na memória
	steam = FakeSteam.new()
	root.add_child(steam)
	recents.changed.connect(func() -> void: changes += 1)
	printerr(MARK + "-1")
	push_warning(MARK + "-2")

	_check_fields()
	await _check_no_network()
	recents.api_url = steam.url + "/recentes"
	store.api_url = steam.url + "/loja?input_json="
	await _check_wave()
	await _check_rereads()
	await _check_bad_answers()
	await _check_errors()
	await _check_sleep()
	await _check_new_key()
	await _check_categories()
	await _check_store_retry()
	await _check_key_with_store()
	await _check_store_file()

	print("RESULTADO DE DENTRO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## Os campos, um a um, sem rede.
func _check_fields() -> void:
	print("== cada campo da resposta ==")
	var good := {"appid": 10.0, "name": "Bom", "playtime_2weeks": 30.0}
	var read := func(change: Dictionary) -> Array: return recents.parse_games([good.merged(change, true)])
	_check("um jogo certo entra", read.call({}).size() == 1 and read.call({})[0].app_id == 10
			and read.call({})[0].name == "Bom" and read.call({})[0].minutes == 30)
	for value: Variant in [null, "10", true, -1.0, 0.0, 1.5, NAN, INF, -INF, 1e18, 4294967296.0, [], {}]:
		_check("número do jogo %s (%s): fora" % [value, type_string(typeof(value))], read.call({"appid": value}).is_empty())
	for value: Variant in [null, "30", true, -30.0, 0.0, 30.5, NAN, INF, 20161.0, 1e18, [], {}]:
		_check("minutos %s (%s): fora" % [value, type_string(typeof(value))], read.call({"playtime_2weeks": value}).is_empty())
	_check("as pontas da faixa entram", read.call({"appid": 4294967295.0, "playtime_2weeks": 20160.0}).size() == 1
			and read.call({"appid": 1.0, "playtime_2weeks": 1.0}).size() == 1)
	for value: Variant in [null, 5.0, true, [], {}, "", "  ", "\n\t"]:
		_check("nome %s: fora" % type_string(typeof(value)), read.call({"name": value}).is_empty())
	var dirty := "A\nB\tC" + String.chr(0x1B) + String.chr(0x7F) + String.chr(0x85) + String.chr(0x202E) + String.chr(0x2066) + "é日"
	_check("os caracteres invisíveis saem do nome", read.call({"name": dirty})[0].name == "ABCé日")
	_check("o nome comprido é cortado", read.call({"name": "x".repeat(5000)})[0].name.length() == recents.MAX_NAME)
	for value: Variant in [null, 5.0, "lista", {}, [], [null, 3.0, "x", [], {}]]:
		_check("a lista estranha (%s) não dá nenhum jogo" % type_string(typeof(value)), recents.parse_games(value).is_empty())
	var many := range(1, 5001).map(func(i: int) -> Dictionary: return {"appid": float(i), "name": "J", "playtime_2weeks": float(i)})
	_check("a lista comprida é cortada", recents.parse_games(many).size() == recents.MAX_GAMES)
	_check("o jogo repetido conta uma vez", recents.parse_games([good, good]).size() == 1)
	var mixed: Array = recents.parse_games([good, {"appid": "x"}, {"appid": 5.0, "name": "B", "playtime_2weeks": 90.0},
			{"appid": 4.0, "name": "C", "playtime_2weeks": 30.0}])
	_check("do mais jogado para o menos, com desempate fixo", mixed.map(func(g: RecentGame) -> int: return g.app_id) == [5, 4, 10])


## Na bateria, com o endereço de verdade, nada sai.
func _check_no_network() -> void:
	print("== a Steam de teste não usa a rede ==")
	_restart(KEY)
	_set_friends(3)
	_check("com o endereço da Steam, nenhum pedido", recents.api_url.begins_with("https://api.steampowered.com/")
			and recents._active.is_empty() and recents.get_child_count() == 0)
	await store.fetch_unsaved([FRIEND_RPG] as Array[int])
	_check("nem para a loja", not store.knows_tags(FRIEND_RPG))


func _check_wave() -> void:
	print("== a leva da abertura ==")
	var skyrim := {SKYRIM: 60}
	steam.answers = {_id(1): _games(skyrim), _id(2): _games({SKYRIM: 300, ACCOUNT_RPG: 400}), _id(3): _games(skyrim),
			_id(4): _games({ACCOUNT_RPG: 5})}
	steam.usual = _games({})
	steam.hold = true
	_restart(KEY)
	_set_friends(20, {}, 12)  # 12 deles offline
	await _until(func() -> bool: return steam.asked.size() >= 8)
	await _wait(0.3)
	_check("oito pedidos ao mesmo tempo, e não mais (%d)" % steam.asked.size(), steam.asked.size() == 8)
	_check("nada mudou ainda, e ninguém foi avisado", changes == 0 and recents.get_recent(_id(1)).is_empty())
	steam.hold = false
	await _quiet()
	var everyone := range(1, 21).map(_id)
	var asked := steam.asked.duplicate()
	asked.sort()
	_check("um pedido por amigo, também dos offline (%d)" % asked.size(), asked == everyone)
	_check("nunca mais de oito de uma vez (%d)" % steam.most_at_once, steam.most_at_once <= 8)
	_check("com a chave do hub", steam.keys.all(func(key: String) -> bool: return key == KEY))
	_check("um aviso só, no fim da leva (%d)" % changes, changes == 1)
	var games: Array = recents.get_recent(_id(2))
	_check("os jogos do mais jogado para o menos", games.size() == 2 and games[0].app_id == ACCOUNT_RPG and games[0].minutes == 400
			and games[1].app_id == SKYRIM and games[1].name.begins_with(GAME_NAME))
	_check("quem não jogou nada, e quem não é amigo: lista vazia", recents.get_recent(_id(9)).is_empty() and recents.get_recent("").is_empty())
	_check("quem jogou: o mais jogado primeiro, e o empate pelo SteamID", recents.who_played(SKYRIM) == [_id(2), _id(1), _id(3)])
	_check("ninguém jogou: lista vazia e frase vazia", recents.who_played(1).is_empty() and recents.phrase(1).is_empty())
	var names := [_name(2), _name(4)]
	_check("a frase com três", recents.phrase(SKYRIM) == "%s e mais 2 jogaram aqui há pouco" % _name(2))
	_check("a frase com dois", recents.phrase(ACCOUNT_RPG) == "%s e %s jogaram aqui há pouco" % names)
	recents._recent.erase(_id(2))
	recents.changed.emit()  # quem jogou o quê só é refeito no aviso (27.6)
	_check("a frase com um", recents.phrase(ACCOUNT_RPG) == "%s jogou aqui há pouco" % _name(4))
	await _reset_wave()

	print("== de quanto em quanto tempo ==")
	steam.clear()
	changes = 0
	for i in 5:
		_set_friends(20)
	await _wait(0.3)
	_check("os avisos de cada minuto não pedem nada", steam.asked.is_empty() and changes == 0)
	recents._last_read_ms -= recents.READ_EVERY_MS - 60_000
	_set_friends(20)
	await _wait(0.2)
	_check("faltando um minuto para as 3 horas, também não", steam.asked.is_empty())
	recents._last_read_ms -= 60_000
	_set_friends(20)
	await _quiet()
	_check("passadas 3 horas, todos de novo, com um aviso (%d, %d)" % [steam.asked.size(), changes], steam.asked.size() == 20 and changes == 1)

	print("== quem sai da lista de amigos ==")
	changes = 0
	_set_friends(2)
	await _quiet()
	_check("some daqui também, com um aviso", recents.who_played(SKYRIM) == [_id(2), _id(1)] and changes == 1)

	print("== uma lista de amigos estranha ==")
	steam.clear()
	_restart(KEY)
	service._enabled = true
	service._friend_ids = PackedStringArray(["", "abc", "7656119000000000", _id(1), _id(1), "76561190000000001&x=1", _id(2)])
	service._set_friends([] as Array[SteamFriend])
	await _quiet()
	steam.asked.sort()  # os dois saem juntos: a ordem de chegada varia
	_check("só os SteamIDs de 17 números, uma vez cada", steam.asked == [_id(1), _id(2)])


func _check_rereads() -> void:
	print("== quem fecha um jogo é relido sozinho ==")
	steam.answers = {}
	steam.usual = _games({SKYRIM: 10})
	await _new_wave(12, {1: SKYRIM, 2: SKYRIM, 3: SKYRIM, 4: SKYRIM})
	changes = 0
	_set_friends(12, {1: SKYRIM, 2: SKYRIM, 3: SKYRIM, 4: SKYRIM, 5: SKYRIM})
	await _wait(0.2)
	_check("abrir um jogo não pede nada", steam.asked.is_empty())
	steam.answers = {_id(1): _games({SKYRIM: 99})}
	_set_friends(12, {2: SKYRIM, 3: SKYRIM, 4: SKYRIM, 5: SKYRIM})
	await _quiet()
	_check("quem fechou é relido, e só ele", steam.asked == [_id(1)] and recents.get_recent(_id(1))[0].minutes == 99 and changes == 1)
	steam.clear()
	_set_friends(12, {2: ACCOUNT_RPG, 3: SKYRIM, 4: SKYRIM, 5: SKYRIM})
	await _quiet()
	_check("quem trocou de jogo também", steam.asked == [_id(2)])
	steam.clear()
	_set_friends(12, {2: ACCOUNT_RPG, 4: SKYRIM, 5: SKYRIM}, 1, [3])
	await _quiet()
	_check("e quem saiu da Steam jogando", steam.asked == [_id(3)])
	steam.clear()
	changes = 0
	_set_friends(12)
	await _quiet()
	_check("três que fecham juntos: três pedidos e um aviso", steam.asked.size() == 3 and changes == 1)

	# Ele fecha o jogo com um pedido dele ainda no ar: a resposta velha não vale.
	steam.hold = true
	await _new_wave(1, {1: SKYRIM}, false)
	await _until(func() -> bool: return steam.asked.size() == 1)
	var old: Node = recents._active[_id(1)]
	_set_friends(1)
	_check("o pedido de antes é trocado por outro", recents._active.size() == 1 and recents._active[_id(1)] != old)
	steam.hold = false
	await _quiet()


## Respostas com o código 200 que não prestam. Quem já se sabia fica.
func _check_bad_answers() -> void:
	print("== respostas estranhas ==")
	var name := '"%s"' % GAME_NAME
	var one := '{"response":{"total_count":1,"games":[{"appid":%d,"name":%s,"playtime_2weeks":7}]}}' % [SKYRIM, name]
	var giant := one.replace(name, '"%s"' % (GAME_NAME + "x".repeat(recents.MAX_BODY_BYTES)))
	var chunked := "%x\r\n%s\r\n0\r\n\r\n" % [giant.to_utf8_buffer().size(), giant]
	var deep := '{"response":' + "[".repeat(5000)
	var broken: Dictionary[String, Dictionary] = {
		"vazia": _raw(""), "cortada": _raw(one.left(one.length() - 12)), "uma página": _raw("<html>%s</html>" % GAME_NAME),
		"uma lista": _raw("[1]"), "um número": _raw("7"), "nada": _raw("null"), "sem o campo": _raw("{}"),
		"com o campo em texto": _raw('{"response":"x"}'), "com o campo vazio": _raw('{"response":null}'),
		"funda demais": _raw(deep), "com NaN": _raw(one.replace(":7", ":NaN")),
		"gigante": _raw(giant),
		"gigante, sem dizer o tamanho": {"code": 200, "body": chunked.to_utf8_buffer(), "headers": "Transfer-Encoding: chunked\r\n"},
		"dizendo um tamanho gigante": {"code": 200, "body": one.to_utf8_buffer(), "headers": "Content-Length: 999999999\r\n"},
		"com bytes que não são texto": {"code": 200, "body": PackedByteArray([0xFF, 0xFE, 0x00, 0xC3, 0x28])},
	}
	var zipped := giant.to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)
	broken["gigante, compactada em pouco"] = {"code": 200, "body": zipped,
			"headers": "Content-Encoding: gzip\r\nContent-Length: %d\r\n" % zipped.size()}
	for label in broken:
		await _known()
		steam.usual = broken[label]
		await _again()
		_check("resposta %s: fica o que se sabia, um pedido só" % label, _still_known() and steam.asked.size() == 1)
	for label: String in ["sem jogos", "com a lista em texto", "do perfil fechado"]:
		await _known()
		steam.usual = _raw({"sem jogos": '{"response":{"total_count":0}}', "com a lista em texto": '{"response":{"games":"x"}}',
				"do perfil fechado": '{"response":{}}'}[label])
		await _again()
		_check("resposta %s: nenhum jogo" % label, recents.get_recent(_id(1)).is_empty() and recents.who_played(SKYRIM).is_empty())
	await _known()
	steam.usual = _raw('{"response":{"games":[7,{"appid":"x"},{"appid":%d,"name":%s,"playtime_2weeks":8}]}}' % [SKYRIM, name])
	await _again()
	_check("no meio do lixo, o jogo certo entra", recents.get_recent(_id(1)).size() == 1 and recents.get_recent(_id(1))[0].minutes == 8)


func _check_errors() -> void:
	print("== os erros da Steam ==")
	await _known()
	steam.usual = {"code": 401}
	await _again()
	_check("401: vira \"não sei\", com um aviso", recents.get_recent(_id(1)).is_empty() and changes == 1)
	for code: int in [302, 400, 404, 500, 503]:
		await _known()
		steam.usual = {"code": code, "headers": "Location: %s/recentes?key=desvio\r\nContent-Length: 0\r\n" % steam.url}
		await _again()
		_check("%d: fica o que se sabia, um pedido só, sem aviso" % code, _still_known() and steam.asked.size() == 1 and changes == 0)

	steam.answers = {_id(3): {"code": 401}}
	steam.usual = _games({SKYRIM: 10})
	await _new_wave(20)
	_check("o perfil que recusa não para os outros", recents.who_played(SKYRIM).size() == 19 and changes == 1)

	steam.answers = {}
	await _known(30)
	steam.usual = {"code": 429}
	await _again(30)
	_check("429: a leva para, e o que se sabia fica (%d pedidos)" % steam.asked.size(), steam.asked.size() == 8 and _still_known())
	_set_friends(30)
	await _wait(0.2)
	_check("e não insiste no próximo aviso", steam.asked.size() == 8)
	steam.usual = _games({SKYRIM: 10})
	await _again(30)
	_check("na próxima leitura, volta a pedir", steam.asked.size() == 30)

	await _known(30)
	steam.usual = {"code": 403}
	await _again(30)
	_check("403: para tudo (%d pedidos)" % steam.asked.size(), steam.asked.size() == 8 and _still_known())
	steam.usual = _games({SKYRIM: 10})
	await _again(30)
	_check("nem 3 horas depois", steam.asked.is_empty())
	_set_friends(30, {1: SKYRIM})
	_set_friends(30)
	await _wait(0.2)
	_check("nem quando alguém fecha um jogo", steam.asked.is_empty())
	_restart(KEY)
	_set_friends(30)
	await _wait(0.2)
	_check("nem recomeçando com a mesma chave", steam.asked.is_empty())
	_restart(NEW_KEY)
	_set_friends(30)
	await _quiet()
	_check("com outra chave, volta", steam.asked.size() == 30 and steam.keys.all(func(key: String) -> bool: return key == NEW_KEY))
	_restart(KEY)
	_set_friends(30)
	await _quiet()
	_check("e a de antes também, porque a chave mudou", steam.asked.size() == 30)

	print("== sem internet ==")
	await _known(12)
	steam.usual = {}  # desliga na cara
	await _again(12)
	_check("a leva para no primeiro erro, e o que se sabia fica (%d)" % steam.asked.size(), steam.asked.size() == 8 and _still_known())
	steam.usual = _games({SKYRIM: 77})
	steam.clear()
	_set_friends(12)
	await _quiet()
	_check("quando volta, a leva termina com todos (%d)" % steam.asked.size(), steam.asked.size() == 12
			and recents.who_played(SKYRIM).size() == 12 and recents.get_recent(_id(1))[0].minutes == 77)
	steam.usual = {}
	await _again(12)
	for i in 6:
		_set_friends(12)
		await _wait(0.15)
	_check("sem voltar, no máximo dois pedidos por amigo na leva (%d)" % steam.asked.size(), steam.asked.size() == 24)

	print("== os amigos desligados, ou sem chave ==")
	steam.usual = _games({SKYRIM: 10})
	_restart(KEY)
	service._enabled = false
	_set_friends(5, {}, 0, [], false)
	await _wait(0.2)
	_check("desligados: nada é pedido", steam.asked.is_empty())
	_restart("")
	_set_friends(5)
	await _wait(0.2)
	_check("sem chave: nada é pedido", steam.asked.is_empty())


func _check_sleep() -> void:
	print("== o hub dorme no meio ==")
	await _known(20)
	steam.usual = _games({SKYRIM: 55})
	steam.hold = true
	recents._last_read_ms -= recents.READ_EVERY_MS
	steam.clear()
	changes = 0
	_set_friends(20)
	await _until(func() -> bool: return steam.asked.size() == 8)
	window.sleep(false)
	steam.hold = false
	await _wait(0.5)
	_set_friends(20, {1: SKYRIM})
	_set_friends(20)
	await _wait(0.3)
	_check("dormindo, nenhum pedido sai (%d)" % (steam.asked.size() - 8), steam.asked.size() == 8)
	_check("e o que se sabia continua, sem aviso", _still_known() and recents.who_played(SKYRIM).size() == 20 and changes == 0)
	# Uma resposta que chega com o hub já dormindo não puxa o próximo pedido.
	var http: Node = recents._active[_id(8)]
	recents._on_answered(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), _games({SKYRIM: 55})["body"], http, _id(8))
	await _wait(0.2)
	_check("nem quando uma resposta atrasada chega", steam.asked.size() == 8 and recents._active.size() == 7)
	_wake()
	_set_friends(20)
	await _quiet()
	_check("ao acordar, a leva termina com todos", range(1, 21).all(func(i: int) -> bool: return recents.get_recent(_id(i))[0].minutes == 55))
	_check("sem pedir demais (%d)" % steam.asked.size(), steam.asked.size() <= 20 + 8 + 1)

	window.sleep(false)
	_restart(KEY)
	steam.clear()
	_set_friends(5)
	await _wait(0.3)
	_check("a leva que começaria dormindo espera", steam.asked.is_empty() and recents._active.is_empty())
	var children := store.get_child_count()
	store.fetch_unsaved([FRIEND_RPG] as Array[int])
	await _wait(0.1)
	_check("a loja também", steam.store_asked.is_empty() and store.get_child_count() == children)
	_wake()
	_set_friends(5)
	await _quiet()
	_check("e sai quando ele acorda", steam.asked.size() == 5)

	await _new_wave(3, {1: SKYRIM, 2: SKYRIM})
	window.sleep(false)
	await _wait(0.1)
	_wake()
	_set_friends(3, {2: SKYRIM})
	await _quiet()
	_check("quem fechou o jogo enquanto o hub dormia é relido", steam.asked == [_id(1)])


func _check_new_key() -> void:
	print("== a chave trocada no meio ==")
	await _known(12)
	steam.usual = _games({SKYRIM: 44})
	steam.hold = true
	recents._last_read_ms -= recents.READ_EVERY_MS
	steam.clear()
	changes = 0
	_set_friends(12)
	await _until(func() -> bool: return steam.asked.size() == 8)
	var old: Node = recents._active[_id(1)]
	_restart(NEW_KEY)
	_check("o que se sabia sai na hora, com um aviso", recents.who_played(SKYRIM).is_empty() and changes == 1 and recents._active.is_empty())
	var late: PackedByteArray = _games({SKYRIM: 44})["body"]
	recents._on_answered(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), late, old, _id(1))
	_check("a resposta atrasada da chave antiga não entra", recents.get_recent(_id(1)).is_empty())
	steam.clear()
	_set_friends(3)
	await _until(func() -> bool: return steam.asked.size() >= 3)
	old = HTTPRequest.new()  # o de verdade já foi apagado: este faz o papel dele
	recents._on_answered(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), late, old, _id(1))
	recents._on_answered(HTTPRequest.RESULT_SUCCESS, 403, PackedStringArray(), PackedByteArray(), old, _id(1))
	old.free()
	_check("nem com um pedido novo no ar, e um 403 antigo não para a chave nova", recents.get_recent(_id(1)).is_empty()
			and recents._active.size() == 3 and recents._refused_key != NEW_KEY)
	steam.usual = _games({SKYRIM: 45})
	steam.hold = false
	await _quiet()
	_check("e a chave nova lê tudo de novo", recents.get_recent(_id(1))[0].minutes == 45
			and steam.asked.size() == 3 and steam.keys.all(func(key: String) -> bool: return key == NEW_KEY))
	_restart(NEW_KEY)
	_check("os amigos desligados: nada fica na memória", recents._recent.is_empty() and recents._queue.is_empty() and recents._playing.is_empty())
	config.set_value("steam", "web_api_key", KEY)


func _check_categories() -> void:
	print("== a categoria do que eles jogaram ==")
	var categories := root.get_node("GameCategories")
	steam.answers = {_id(1): _games({FRIEND_RPG: 5, FRIEND_ACTION: 90}), _id(2): _games({SKYRIM: 5}), _id(3): _games({ACCOUNT_RPG: 5}),
			_id(4): _games({FRIEND_ACTION: 5, FRIEND_UNKNOWN: 5})}
	steam.usual = _games({})
	steam.store_answer = {}
	await _new_wave(5)
	_check("a loja falhou: a leva avisa assim mesmo, e ninguém entra no RPG sem saber", changes == 1
			and not recents.played_category(_id(1), "rpg") and recents.played_category(_id(2), "rpg"))
	for bad: String in ["", "[]", '{"response":7}', '{"response":{"store_items":{}}}', "x".repeat(2 * 1024 * 1024)]:
		steam.store_answer = _raw(bad)
		await _again(5)
		_check("a loja respondeu lixo (%d letras): segue sem saber" % bad.length(), changes == 1 and not store.knows_tags(FRIEND_RPG))

	var progress: Vector2i = store.get_progress()
	var cache: String = JSON.stringify(store._cache)
	steam.store_answer = _tags({FRIEND_RPG: [[9, 1], [TAG_RPG, 500], [TAG_ACTION, 80]], FRIEND_ACTION: [[TAG_ACTION, 9]], 5: [[TAG_RPG, 1]]})
	steam.hold_store = true
	recents._last_read_ms -= recents.READ_EVERY_MS
	steam.clear()
	changes = 0
	_set_friends(5)
	await _until(func() -> bool: return steam.store_asked.size() == 1)
	_check("a cidade não espera por esta busca, e o aviso espera", not store.is_fetching() and store.get_progress() == progress and changes == 0)
	steam.hold_store = false
	await _quiet()
	steam.store_asked[0].sort()
	_check("só os jogos que o dono não tem vão para a loja, uma vez cada", steam.store_asked == [[FRIEND_RPG, FRIEND_ACTION, FRIEND_UNKNOWN]])
	_check("um aviso só, com as categorias já certas (%d)" % changes, changes == 1)
	_check("qualquer RPG serve, e não só o mais jogado", recents.played_category(_id(1), "rpg") and recents.played_category(_id(1), "acao"))
	_check("a tag mais votada decide", store.get_unsaved_tags(FRIEND_RPG) == [TAG_RPG, TAG_ACTION, 9] and not recents.played_category(_id(1), "estrategia"))
	_check("o jogo que o dono tem, no disco ou só na conta", recents.played_category(_id(2), "rpg") and recents.played_category(_id(3), "rpg"))
	_check("quem não jogou RPG, quem não jogou nada e quem não é amigo", not recents.played_category(_id(4), "rpg")
			and not recents.played_category(_id(5), "rpg") and not recents.played_category(_id(99), "rpg"))
	_check("o que os amigos jogam não muda o cache nem os bairros do dono", JSON.stringify(store._cache) == cache
			and store.get_tags(FRIEND_RPG).is_empty() and not store.has_info(FRIEND_RPG) and categories.get_category_id(FRIEND_RPG) == "outros")
	await _again(5)
	_check("o que a loja já respondeu não se pergunta de novo", steam.store_asked.is_empty())

	print("== as tags malformadas ==")
	var strange: Array = [null, 7, "x", {}, {"tagid": "122", "weight": 9}, {"tagid": -1, "weight": 9}, {"tagid": 1e300, "weight": 9},
			{"tagid": 122}, {"tagid": 122, "weight": null}, {"tagid": TAG_ACTION, "weight": 3}]
	steam.store_answer = _raw(JSON.stringify({"response": {"store_items": [null, 7, {}, {"appid": "8"}, {"appid": 1e300, "tags": []},
			{"appid": 8800010, "tags": strange}, {"appid": 8800011, "tags": "x"}, {"appid": 8800012, "tags": range(500)}]}}))
	await store.fetch_unsaved([8800010, 8800011, 8800012] as Array[int])
	_check("só a tag inteira entra", store.get_unsaved_tags(8800010) == [TAG_ACTION]
			and store.get_unsaved_tags(8800011).is_empty() and store.get_unsaved_tags(8800012).is_empty() and store.knows_tags(8800012))
	steam.store_answer = _raw('{"response":{"store_items":[]}}')
	steam.clear()
	await store.fetch_unsaved(Array(range(8900000, 8900120), TYPE_INT, "", null))
	_check("de 50 em 50", steam.store_asked.map(func(ids: Array) -> int: return ids.size()) == [50, 50, 20])


## A loja falha ou é interrompida. Só os avisos normais do FriendsService resolvem: ninguém adianta
## as 3 horas nem mexe no estado por dentro.
func _check_store_retry() -> void:
	print("== a loja falha uma vez e volta ==")
	steam.answers = {_id(1): _games({8800020: 5, 8800021: 5})}
	steam.usual = _games({})
	steam.store_answer = {}
	await _new_wave(2)
	_check("a loja falhou: os jogos são avisados, sem a categoria", changes == 1 and recents.get_recent(_id(1)).size() == 2
			and not recents.played_category(_id(1), "rpg"))
	for i in 3:
		_set_friends(2)
		await _quiet()
	_check("fora do ar, um pedido à loja por aviso (%d), nenhum à Steam e nenhum changed" % steam.store_asked.size(),
			steam.store_asked.size() == 3 and steam.asked.is_empty() and changes == 1)
	steam.store_answer = _tags({8800020: [[TAG_RPG, 5]]})  # o outro jogo, a loja não conhece
	_set_friends(2)
	await _quiet()
	_check("quando ela volta, a categoria chega no aviso seguinte, com um changed", recents.played_category(_id(1), "rpg")
			and steam.store_asked.size() == 4 and changes == 2)
	for i in 3:
		_set_friends(2)
		await _quiet()
	_check("e não se pergunta mais", steam.store_asked.size() == 4 and changes == 2)
	steam.answers = {_id(1): _games({8800022: 5})}
	steam.store_answer = {}
	await _new_wave(1)
	changes = 0
	steam.store_answer = _tags({})
	_set_friends(1)
	await _quiet()
	_check("a loja volta e não conhece o jogo: nada mudou, nenhum changed", store.knows_tags(8800022) and changes == 0)

	print("== mais jogos do que cabem numa leva ==")
	var many: Array = range(8810000, 8810000 + 12 * recents.MAX_GAMES)
	steam.answers = {}
	for i in 12:
		var minutes := {}
		for id: int in many.slice(i * recents.MAX_GAMES, (i + 1) * recents.MAX_GAMES):
			minutes[id] = 5
		steam.answers[_id(i + 1)] = _games(minutes)
	var tags := {}
	for id: int in many:
		tags[id] = [[TAG_RPG, 5]]
	steam.store_answer = _tags(tags)
	await _new_wave(12)
	var known := func() -> int: return many.filter(func(id: int) -> bool: return store.knows_tags(id)).size()
	_check("a primeira leva para no limite (%d)" % known.call(), known.call() == recents.MAX_UNKNOWN_GAMES)
	_set_friends(12)
	await _quiet()
	_check("o aviso seguinte completa o resto", known.call() == many.size()
			and range(1, 13).all(func(i: int) -> bool: return recents.played_category(_id(i), "rpg")))

	print("== o hub dorme com a loja no meio, e a conexão cai ==")
	steam.answers = {_id(1): _games({8800024: 5})}
	steam.store_answer = {}
	steam.hold_store = true
	_restart(KEY)
	changes = 0
	_set_friends(2)
	await _until(func() -> bool: return steam.store_asked.size() == 1)
	window.sleep(false)
	steam.hold_store = false
	await _wait(0.3)
	_set_friends(2)
	await _wait(0.1)
	_check("dormindo, nenhum pedido novo e nenhum aviso", steam.store_asked.size() == 1 and changes == 0)
	steam.store_answer = _tags({8800024: [[TAG_RPG, 5]]})
	_wake()
	await _quiet()
	_set_friends(2)
	await _quiet()
	_check("ao acordar, o aviso seguinte traz a categoria", recents.played_category(_id(1), "rpg") and steam.store_asked.size() == 2)
	window.sleep(false)
	changes = 0
	_set_friends(1)  # um amigo saiu da lista
	await _wait(0.1)
	_check("o que muda com ele dormindo espera", changes == 0)
	_wake()
	_set_friends(1)
	await _quiet()
	_check("e é avisado uma vez quando ele acorda", changes == 1)


func _check_key_with_store() -> void:
	print("== a chave trocada com a loja no meio ==")
	var seen: Array[bool] = []
	var look := func() -> void: seen.append(recents.played_category(_id(1), "rpg"))
	steam.answers = {_id(1): _games({8800025: 5})}
	steam.store_answer = _tags({8800025: [[TAG_RPG, 5]], 8800026: [[TAG_RPG, 5]]})
	steam.hold_store = true
	_restart(KEY)
	_set_friends(1)
	await _until(func() -> bool: return steam.store_asked.size() == 1)
	_restart(NEW_KEY)
	recents.changed.connect(look)
	steam.answers = {_id(1): _games({8800026: 5})}
	_set_friends(1)
	await _until(func() -> bool: return not recents.get_recent(_id(1)).is_empty())
	await _wait(0.1)
	_check("a leva da chave nova chega com a loja ainda na antiga: ninguém é avisado", seen.is_empty() and steam.store_asked.is_empty())
	steam.hold_store = false
	await _quiet()
	_check("um aviso só, já com a categoria certa %s" % [seen], seen == [true] and steam.store_asked == [[8800026]])

	steam.answers = {_id(1): _games({8800027: 5})}
	steam.store_answer = _tags({8800027: [[TAG_RPG, 5]]})
	steam.hold_store = true
	_restart(KEY)
	_set_friends(1)
	await _until(func() -> bool: return steam.store_asked.size() == 1)
	_restart("")
	seen.clear()
	steam.hold_store = false
	await _quiet()
	_check("a chave esquecida com a loja no meio: a resposta dela não avisa ninguém", seen.is_empty() and recents._recent.is_empty())
	recents.changed.disconnect(look)
	config.set_value("steam", "web_api_key", KEY)


## O StoreInfo grava o cache inteiro no fim de cada busca. Aqui ele grava de verdade.
func _check_store_file() -> void:
	print("== o arquivo da loja ==")
	var had := FileAccess.file_exists(STORE_FILE)
	var saved := FileAccess.get_file_as_bytes(STORE_FILE) if had else PackedByteArray()
	var memory: Dictionary = store._cache.duplicate(true)
	store._offline = false
	steam.store_answer = _tags({8800030: [[TAG_RPG, 5]]})
	_check("há tags de jogos dos amigos na memória", store.knows_tags(FRIEND_RPG) and not store.has_info(FRIEND_RPG))
	store.fetch([8800030] as Array[int])
	while store.is_fetching():
		await process_frame
	var text := FileAccess.get_file_as_string(STORE_FILE)
	_check("uma busca do dono grava o jogo dele", text.contains("8800030"))
	_check("e nenhum dos amigos vai junto", store._unsaved.size() > 3
			and store._unsaved.keys().all(func(id: int) -> bool: return not text.contains(str(id))))
	# O dono comprou o jogo: o caminho normal o busca e grava.
	steam.store_answer = _tags({FRIEND_RPG: [[TAG_RPG, 5]]})
	steam.clear()
	store.fetch([FRIEND_RPG] as Array[int])
	while store.is_fetching():
		await process_frame
	_check("se o dono comprar o jogo, ele é buscado e gravado como sempre", steam.store_asked == [[FRIEND_RPG]]
			and FileAccess.get_file_as_string(STORE_FILE).contains(str(FRIEND_RPG)) and store.get_tags(FRIEND_RPG) == [TAG_RPG])
	store._offline = true
	store._cache = memory
	if had:
		var file := FileAccess.open(STORE_FILE, FileAccess.WRITE)
		file.store_buffer(saved)
		file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(STORE_FILE))


# --- Ajudas ----------------------------------------------------------------------------------

func _id(i: int) -> String:
	return "765611900000%05d" % i


func _name(i: int) -> String:
	return "%s %d" % [FRIEND_NAME, i]


func _raw(text: String) -> Dictionary:
	return {"code": 200, "body": text.to_utf8_buffer()}


## A resposta da Steam com estes jogos: {App ID: minutos}.
func _games(minutes: Dictionary) -> Dictionary:
	var games := minutes.keys().map(func(id: int) -> Dictionary:
		return {"appid": id, "name": "%s %d" % [GAME_NAME, id], "playtime_2weeks": minutes[id], "playtime_forever": 9999})
	return _raw(JSON.stringify({"response": {"total_count": games.size(), "games": games}}))


## A resposta da loja: {App ID: [[tag, votos], ...]}.
func _tags(by_game: Dictionary) -> Dictionary:
	var items := by_game.keys().map(func(id: int) -> Dictionary:
		return {"appid": id, "tags": by_game[id].map(func(tag: Array) -> Dictionary: return {"tagid": tag[0], "weight": tag[1]})})
	return _raw(JSON.stringify({"response": {"store_items": items}}))


## O FriendsService diz que há "count" amigos. playing = {número: jogo}; os últimos "offline" e os de
## "gone" estão offline.
func _set_friends(count: int, playing: Dictionary = {}, offline: int = 0, gone: Array = [], enabled: bool = true) -> void:
	service._enabled = enabled
	var ids := PackedStringArray()
	var friends: Array[SteamFriend] = []
	for i in range(1, count + 1):
		var friend := SteamFriend.new()
		friend.steam_id = _id(i)
		friend.name = _name(i)
		friend.status = SteamFriend.Status.OFFLINE if i > count - offline or i in gone else SteamFriend.Status.ONLINE
		friend.game_id = playing.get(i, 0)
		ids.append(friend.steam_id)
		friends.append(friend)
	service._friend_ids = ids
	service._set_friends(friends)


## O menu salvou outra chave. O FriendsService recomeça com os amigos desligados, para ele não
## chamar a Steam de verdade; quem o liga é o _set_friends.
func _restart(key: String) -> void:
	config.set_value("steam", "web_api_key", key)
	config.set_value("steam", "friends_enabled", false)
	service.restart()
	config.set_value("steam", "friends_enabled", true)
	steam.clear()


## O hub acorda, sem o FriendsService chamar a Steam de verdade.
func _wake() -> void:
	service._last_refresh_ms = Time.get_ticks_msec()
	window.wake()


## Do zero: "count" amigos lidos. O "changes" fica com os avisos desta leva.
func _new_wave(count: int, playing: Dictionary = {}, wait: bool = true) -> void:
	_restart(KEY)
	changes = 0
	_set_friends(count, playing)
	if wait:
		await _quiet()
		steam.clear()


func _reset_wave() -> void:
	recents._last_read_ms = -1
	_set_friends(20)
	await _quiet()


## Todos jogaram o Skyrim por 10 minutos, e o hub já sabe.
func _known(count: int = 1) -> void:
	steam.answers = {}
	steam.usual = _games({SKYRIM: 10})
	_restart(KEY)
	_set_friends(count)
	await _quiet()
	steam.clear()
	changes = 0


func _still_known() -> bool:
	return recents.get_recent(_id(1)).size() == 1 and recents.get_recent(_id(1))[0].minutes == 10


## Passaram 3 horas: outra leva.
func _again(count: int = 1) -> void:
	steam.clear()
	changes = 0
	recents._last_read_ms -= recents.READ_EVERY_MS
	_set_friends(count)
	await _quiet()


## Espera não haver nada no ar, nem na loja.
func _quiet() -> void:
	await process_frame
	await _until(func() -> bool: return recents._active.is_empty() and not recents._asking_tags)
	await _wait(0.05)


func _until(done: Callable) -> void:
	var deadline := Time.get_ticks_msec() + 10_000
	while not done.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	if not done.call():
		_check("a espera acabou a tempo", false)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
