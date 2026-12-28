extends Node
## FriendRecents: o que cada amigo da Steam jogou nas duas últimas semanas (autoload).
##
## Usa a Steam Web API (IPlayerService/GetRecentlyPlayedGames), com a mesma chave do
## FriendsService. É um pedido por amigo, também dos offline.
##
## Uso:
##   FriendRecents.get_recent(steam_id)                 # os jogos dele, do mais jogado para o menos
##   FriendRecents.who_played(app_id)                   # os amigos que jogaram aquilo
##   FriendRecents.friends_who_played(app_id)           # as fichas deles, para mostrar
##   FriendRecents.phrase(app_id)                       # "Ana e mais 2 jogaram aqui há pouco"
##   FriendRecents.played_category(steam_id, "rpg")     # jogou algo dessa categoria?
##
## Quando lê: quando a lista de amigos chega, a cada 3 horas e, de um amigo só, quando ele
## fecha um jogo. Não há relógio aqui: o FriendsService avisa a cada minuto com o hub
## acordado, e a cada aviso conferimos o que falta. Dormindo, nada é pedido.
##
## PRIVACIDADE: tudo fica na memória e some quando o hub fecha. Nada vai para o disco nem
## para o log. O endereço do pedido tem a CHAVE e o SteamID: nunca o mostre, nem num erro.
##
## Não conhece nenhum mundo: só responde perguntas e avisa.

## As respostas podem ter mudado. Sai uma vez por leva, e não uma por amigo.
signal changed

const API_URL: String = "https://api.steampowered.com/IPlayerService/GetRecentlyPlayedGames/v1/"
const READ_EVERY_MS: int = 3 * 60 * 60 * 1000
const MAX_AT_ONCE: int = 8
const REQUEST_TIMEOUT: float = 15.0
## A Steam não deixa ninguém ter mais amigos que isto.
const MAX_FRIENDS: int = 2000

## Os limites da resposta. O que passa deles é jogado fora.
const MAX_BODY_BYTES: int = 128 * 1024
const MAX_GAMES: int = 50
const MAX_NAME: int = 128
const MAX_MINUTES: int = 14 * 24 * 60
## De quantos jogos, no máximo, perguntamos a categoria à loja em cada leva.
const MAX_UNKNOWN_GAMES: int = 500

## O endereço da Steam. Os testes o trocam por um servidor deste PC, e é o único ponto por
## onde injetam respostas. Com a Steam de teste e o endereço de verdade, nada é pedido.
var api_url: String = API_URL

## SteamID -> os jogos dele. Quem não está aqui é "não sei".
var _recent: Dictionary[String, Array] = {}
## Quem falta perguntar, e os pedidos no ar.
var _queue: Array[String] = []
var _active: Dictionary[String, HTTPRequest] = {}
## Quem já ganhou a segunda chance desta leva.
var _retried: Dictionary[String, bool] = {}
## SteamID -> o jogo aberto no último aviso, para saber quem fechou.
var _playing: Dictionary[String, int] = {}
var _last_read_ms: int = -1            # quando a última leva começou (-1 = nunca)
## A chave que a Steam recusou (403): com ela, não pedimos mais.
var _refused_key: String = ""
## Algo mudou e ainda não foi avisado.
var _dirty: bool = false
## Pode faltar a categoria de algum jogo: falta perguntar à loja.
var _tags_due: bool = false
var _asking_tags: bool = false
## App ID -> quem jogou, já em ordem. Feito uma vez por "changed": são centenas de portas
## perguntando, e o cartão do HUD pergunta a cada quadro.
var _players: Dictionary[int, Array] = {}
var _players_known: bool = false


func _ready() -> void:
	changed.connect(func() -> void: _players_known = false)  # antes de qualquer outro ouvinte
	FriendsService.restarted.connect(_on_restarted)
	FriendsService.friends_changed.connect(_on_friends_changed)
	AppConfig.settings_changed.connect(_on_setting_changed)


## Os jogos do amigo nas duas semanas, do mais jogado para o menos. [] = nenhum, não sei, ou o
## dono o escondeu. Não mude a lista devolvida.
## As outras perguntas passam todas por aqui: quem não deve aparecer se tira só neste lugar.
## (O que se leu dele continua na memória: ao desfazer, o rastro volta sem pedir nada.)
func get_recent(steam_id: String) -> Array[RecentGame]:
	if AppConfig.get_hidden_friends().has(steam_id):
		return [] as Array[RecentGame]
	return _recent.get(steam_id, [] as Array[RecentGame])


## Os SteamIDs de quem jogou isto há pouco, quem jogou mais primeiro. No empate, pelo SteamID.
## Não mude a lista devolvida.
func who_played(app_id: int) -> Array[String]:
	if not _players_known:
		_sort_players()
	return _players.get(app_id, [] as Array[String])


func _sort_players() -> void:
	_players_known = true
	_players.clear()
	var minutes: Dictionary[int, Dictionary] = {}
	for steam_id in _recent:
		for game in get_recent(steam_id):
			minutes.get_or_add(game.app_id, {})[steam_id] = game.minutes
	for app_id in minutes:
		var played := minutes[app_id]
		var ids: Array[String] = []
		ids.assign(played.keys())
		ids.sort_custom(func(a: String, b: String) -> bool:
			return played[a] > played[b] if played[a] != played[b] else a < b)
		_players[app_id] = ids


## As fichas de quem jogou isto há pouco, na mesma ordem: só quem ainda está na lista de amigos.
func friends_who_played(app_id: int) -> Array[SteamFriend]:
	var friends: Array[SteamFriend] = []
	for steam_id in who_played(app_id):
		var friend := FriendsService.get_friend(steam_id)
		if friend != null:
			friends.append(friend)
	return friends


## "Ana jogou aqui há pouco", "Ana e Bruno jogaram...", "Ana e mais 2 jogaram..." ou "".
func phrase(app_id: int) -> String:
	var friends := friends_who_played(app_id)
	if friends.is_empty():
		return ""
	var names := SteamFriend.join_names(friends, 2 if friends.size() == 2 else 1)
	return "%s %s aqui há pouco" % [names, "jogou" if friends.size() == 1 else "jogaram"]


## O amigo jogou nas duas semanas algum jogo desta categoria do hub?
func played_category(steam_id: String, category_id: String) -> bool:
	for game in get_recent(steam_id):
		var category := GameCategories.get_category_id(game.app_id)
		if category == GameCategories.OTHER_ID:
			# O hub não conhece o jogo: valem as tags lidas da loja só para a memória.
			category = GameCategories.category_of_tags(StoreInfo.get_unsaved_tags(game.app_id))
		if category == category_id:
			return true
	return false


# --- Quando ler --------------------------------------------------------------

func _on_setting_changed(section: String, key: String) -> void:
	if section == "steam" and key == AppConfig.HIDDEN_FRIENDS_KEY:
		changed.emit()


## A chave, a conta ou a opção dos amigos mudou: nada do que se sabia vale mais. Um pedido
## antigo que ainda chegue não está mais no _active, e é ignorado.
func _on_restarted() -> void:
	for steam_id: String in _active.keys():
		_drop(steam_id)
	_queue.clear()
	_playing.clear()
	_last_read_ms = -1
	_dirty = false
	_tags_due = false
	if AppConfig.get_web_api_key() != _refused_key:
		_refused_key = ""
	if not _recent.is_empty():
		_recent.clear()
		changed.emit()


func _on_friends_changed() -> void:
	var ids := FriendsService.get_friend_ids()
	if ids.is_empty():
		return
	# Quem saiu da lista de amigos sai daqui também.
	for steam_id: String in _recent.keys():
		if not ids.has(steam_id):
			_recent.erase(steam_id)
			_dirty = true

	var closed := _who_closed_a_game()
	if _last_read_ms == -1 or Time.get_ticks_msec() - _last_read_ms >= READ_EVERY_MS:
		_last_read_ms = Time.get_ticks_msec()
		_queue.clear()
		_retried.clear()
		for steam_id in ids.slice(0, MAX_FRIENDS):
			_enqueue(steam_id)
	else:
		for steam_id in closed:
			if ids.has(steam_id):
				_retried.erase(steam_id)
				_enqueue(steam_id)
	_tags_due = true  # se a loja falhou da outra vez, este aviso pergunta de novo
	_advance()


## Quem estava num jogo no último aviso e agora não está mais nele.
func _who_closed_a_game() -> Array[String]:
	var now: Dictionary[String, int] = {}
	for friend in FriendsService.get_online_friends(true):
		if friend.game_id > 0:
			now[friend.steam_id] = friend.game_id
	var closed: Array[String] = []
	for steam_id in _playing:
		if now.get(steam_id, 0) != _playing[steam_id]:
			closed.append(steam_id)
	_playing = now
	return closed


func _enqueue(steam_id: String) -> void:
	if steam_id.length() == 17 and steam_id.is_valid_int() and not _queue.has(steam_id):
		_queue.append(steam_id)


## Pergunta pelo estado, e não pelo caminho que levou até aqui.
func _may_ask() -> bool:
	return FriendsService.is_enabled() and not HubWindow.is_sleeping \
			and AppConfig.get_web_api_key() != _refused_key \
			and not (SteamClient.uses_test_library() and api_url == API_URL)


## Pede o que falta, até o limite. O que não puder sair agora espera na fila o próximo aviso
## do FriendsService.
func _advance() -> void:
	while _may_ask() and _active.size() < MAX_AT_ONCE and not _queue.is_empty():
		_ask(_queue.pop_front())
	_announce()


## Com todas as respostas da leva na mão, busca as categorias que faltam e só então avisa. Com a
## loja fora do ar, sai um pedido por aviso do FriendsService, e nenhum changed à toa.
func _announce() -> void:
	if _asking_tags or not _active.is_empty() or HubWindow.is_sleeping:
		return
	if _tags_due:
		_tags_due = false
		_asking_tags = true
		var games := _unknown_games()
		await StoreInfo.fetch_unsaved(games)
		_asking_tags = false
		# Com o _recent vazio, a chave mudou no meio: estas categorias não são de ninguém.
		if not _recent.is_empty() and games.any(func(app_id: int) -> bool:
				return not StoreInfo.get_unsaved_tags(app_id).is_empty()):
			_dirty = true
		_announce()  # enquanto a loja respondia, pode ter chegado outro jogo
	elif _dirty:
		_dirty = false
		changed.emit()


## Os jogos que o dono não tem: só deles a categoria precisa vir da loja.
func _unknown_games() -> Array[int]:
	var result: Dictionary[int, bool] = {}
	for steam_id in _recent:
		for game: RecentGame in _recent[steam_id]:
			if OwnedGames.get_game(game.app_id) == null and not StoreInfo.knows_tags(game.app_id):
				result[game.app_id] = true
	return result.keys().slice(0, MAX_UNKNOWN_GAMES)


# --- Pedidos à Web API -------------------------------------------------------

func _ask(steam_id: String) -> void:
	_drop(steam_id)  # um pedido de antes de ele fechar o jogo já está velho
	var http := HTTPRequest.new()
	http.timeout = REQUEST_TIMEOUT
	http.body_size_limit = MAX_BODY_BYTES
	http.max_redirects = 0  # a chave só vai para a Steam
	http.request_completed.connect(_on_answered.bind(http, steam_id))
	add_child(http)
	_active[steam_id] = http
	var error := http.request("%s?key=%s&steamid=%s" % [api_url, AppConfig.get_web_api_key().uri_encode(), steam_id])
	if error != OK:
		_on_answered(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray(), http, steam_id)


func _drop(steam_id: String) -> void:
	if _active.has(steam_id):
		_active[steam_id].cancel_request()
		_active[steam_id].queue_free()
		_active.erase(steam_id)


## Nenhum erro daqui avisa nada: o amigo só fica como estava, ou vira "não sei".
func _on_answered(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray,
		http: HTTPRequest, steam_id: String) -> void:
	if _active.get(steam_id) != http:
		return  # de uma chave antiga, ou de um pedido trocado por outro
	_drop(steam_id)
	match code:
		0:
			# Sem conexão: ele volta à fila uma vez, e a leva espera o próximo aviso.
			if not _retried.has(steam_id):
				_retried[steam_id] = true
				_enqueue(steam_id)
			_announce()
			return
		200:
			if result == HTTPRequest.RESULT_SUCCESS:
				_keep(steam_id, body)
		401:
			_dirty = _recent.erase(steam_id) or _dirty
		403:
			_refused_key = AppConfig.get_web_api_key()
			_queue.clear()
		429:
			_queue.clear()  # muitos pedidos: o resto fica para a próxima leitura
	_advance()


## Guarda a resposta de um amigo. Uma que não dá para entender não apaga o que já se sabia.
func _keep(steam_id: String, body: PackedByteArray) -> void:
	# JSON.new().parse não imprime erro com um texto quebrado (o parse_string sim).
	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK or not json.data is Dictionary \
			or not json.data.get("response") is Dictionary:
		return
	_recent[steam_id] = parse_games(json.data["response"].get("games"))
	_dirty = true
	_tags_due = true


## Da lista "games" da resposta, os jogos conferidos campo a campo, do mais jogado para o
## menos. O perfil fechado vem sem a lista: [].
static func parse_games(list: Variant) -> Array[RecentGame]:
	var games: Array[RecentGame] = []
	if not list is Array:
		return games
	var seen: Dictionary[int, bool] = {}
	for entry: Variant in list.slice(0, MAX_GAMES):
		if not entry is Dictionary:
			continue
		var game := RecentGame.new()
		game.app_id = _whole(entry.get("appid"), SteamClient.MAX_APP_ID)
		game.name = _clean_name(entry.get("name"))
		game.minutes = _whole(entry.get("playtime_2weeks"), MAX_MINUTES)
		if game.app_id == 0 or game.name.is_empty() or game.minutes == 0 or seen.has(game.app_id):
			continue
		seen[game.app_id] = true
		games.append(game)
	games.sort_custom(func(a: RecentGame, b: RecentGame) -> bool:
		return a.minutes > b.minutes if a.minutes != b.minutes else a.app_id < b.app_id)
	return games


## Um número inteiro de 1 até "maximum", ou 0. (O JSON da Godot só tem float.)
static func _whole(value: Variant, maximum: int) -> int:
	if not (value is float or value is int) or not (value >= 1 and value <= maximum) or value != floorf(value):
		return 0
	return int(value)


## O nome sem os caracteres que não se veem (de controle, e os que mudam a direção do texto),
## no tamanho máximo. "" se não for um texto.
static func _clean_name(value: Variant) -> String:
	if not value is String:
		return ""
	var text := ""
	for letter: String in value.left(MAX_NAME):
		var code := letter.unicode_at(0)
		if code < 0x20 or (code >= 0x7F and code < 0xA0) or (code >= 0x200E and code <= 0x200F) \
				or (code >= 0x2028 and code <= 0x202E) or (code >= 0x2066 and code <= 0x2069):
			continue
		text += letter
	return text.strip_edges()
