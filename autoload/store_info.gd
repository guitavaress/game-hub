extends Node
## StoreInfo: busca na loja da Steam as TAGS e os endereços das CAPAS dos jogos (autoload).
##
## Usa uma API pública da loja (IStoreBrowseService/GetItems): não precisa de
## chave nem de login. Um único pedido traz até 50 jogos de uma vez.
##
## O resultado fica guardado em user://cache/store_info.json por 30 dias, então
## a internet só é usada na primeira vez (e quando o cache vence).
##
## Uso:
##   StoreInfo.fetch(lista_de_app_ids)   # pede o que estiver faltando
##   StoreInfo.is_fetching()             # ainda buscando?
##   StoreInfo.get_tags(app_id)          # tags, da mais votada para a menos votada
##   StoreInfo.get_capsule_url(app_id)   # endereço da capa "em pé" (600x900)
##   StoreInfo.get_progress()            # (respondidos, pedidos) da busca atual
##
## O jogo que só um AMIGO jogou não pode ir para o disco (Fase 27.2). As tags dele têm outro
## caminho, que não passa pelo cache:
##   await StoreInfo.fetch_unsaved(lista_de_app_ids)
##   StoreInfo.get_unsaved_tags(app_id)

## Terminou de buscar tudo o que foi pedido (success = false se algo falhou).
signal fetch_finished(success: bool)

const API_URL: String = "https://api.steampowered.com/IStoreBrowseService/GetItems/v1/?input_json="
const ASSET_BASE_URL: String = "https://shared.akamai.steamstatic.com/store_item_assets/"
const CACHE_PATH: String = "user://cache/store_info.json"
const MAX_AGE_DAYS: int = 30
const BATCH_SIZE: int = 50
const REQUEST_TIMEOUT: float = 10.0
const SECONDS_PER_DAY: int = 24 * 60 * 60
## Os limites da resposta das tags que não são gravadas.
const MAX_UNSAVED_BODY_BYTES: int = 1024 * 1024
const MAX_TAGS: int = 20
const MAX_TAG_ID: int = 0xFFFFFFFF

## Informações por jogo. A chave é o app_id em texto (o JSON só aceita texto
## como chave). Cada valor: {"fetched": data, "tags": [ids], "capsule": url, "header": url}
var _cache: Dictionary = {}
## App ID -> tags dos jogos que só os amigos têm. Só na memória: o _cache é gravado inteiro, e
## por isso eles nunca entram nele.
var _unsaved: Dictionary[int, Array] = {}
## Endereço da loja. Os testes trocam por um que não responde, para ver o hub
## sem internet (tests/check_first_run.gd).
var api_url: String = API_URL
var _queue: Array[int] = []
var _current_batch: Array[int] = []
var _fetching: bool = false
var _had_error: bool = false
var _http: HTTPRequest
## Progresso da busca atual (Fase 18.3, para a porta da casa dizer "N de M"):
## quantos jogos foram pedidos e de quantos a loja já respondeu (ou falhou).
## Volta a zero quando uma busca nova começa.
var _asked_count: int = 0
var _done_count: int = 0
## Com a Steam de teste (a bateria, Fase Ambiente E.9): as tags vêm de um
## arquivo fixo da pasta de teste (loja.json, no formato do cache), nada é
## salvo no cache de verdade e a loja de verdade nunca é chamada (um teste que
## troca o api_url, como o check_first_run, ainda faz o pedido dele).
var _offline: bool = false


func _ready() -> void:
	if SteamClient.uses_test_library():
		_offline = true
		_load_cache(SteamClient.test_library_root() + "/loja.json")
	else:
		_load_cache()
	_http = HTTPRequest.new()
	_http.timeout = REQUEST_TIMEOUT
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)


## Pede à loja as informações que faltam (ou estão velhas) desses jogos.
## Se não faltar nada, não faz nada (e is_fetching() continua false).
func fetch(app_ids: Array[int]) -> void:
	if _offline and api_url == API_URL:
		return  # bateria: sem a loja de verdade (o que falta fica sem tags)
	if not _fetching:
		_asked_count = 0
		_done_count = 0
	for app_id in app_ids:
		if needs_update(app_id) and not app_id in _queue and not app_id in _current_batch:
			_queue.append(app_id)
			_asked_count += 1
	if not _fetching and not _queue.is_empty():
		_had_error = false
		_send_next_batch()


func is_fetching() -> bool:
	return _fetching


## Progresso da busca atual: x = jogos já respondidos (ou que falharam), y =
## jogos pedidos. (0, 0) = nada foi pedido.
func get_progress() -> Vector2i:
	return Vector2i(_done_count, _asked_count)


## true se já temos informação desse jogo (mesmo que velha).
func has_info(app_id: int) -> bool:
	return _cache.has(str(app_id))


## true se não temos informação, se ela tem mais de MAX_AGE_DAYS dias, ou se
## foi guardada por uma versão antiga do hub (sem os campos "capsule_2x" ou "hero").
func needs_update(app_id: int) -> bool:
	if not has_info(app_id):
		return true
	var entry: Dictionary = _cache[str(app_id)]
	if not entry.has("capsule_2x") or not entry.has("hero"):
		return true
	var age := int(Time.get_unix_time_from_system()) - int(entry.get("fetched", 0))
	return age > MAX_AGE_DAYS * SECONDS_PER_DAY


## IDs das tags do jogo, da mais votada para a menos votada ([] se não souber).
func get_tags(app_id: int) -> Array[int]:
	var result: Array[int] = []
	if has_info(app_id):
		for tag: Variant in _cache[str(app_id)].get("tags", []):
			result.append(int(tag))
	return result


## Endereço da capa "em pé" (600x900) na loja, ou "" se não souber.
func get_capsule_url(app_id: int) -> String:
	return _cache.get(str(app_id), {}).get("capsule", "")


## Endereço da capa "em pé" em alta resolução (600x900), ou "" se não souber.
func get_capsule_hd_url(app_id: int) -> String:
	return _cache.get(str(app_id), {}).get("capsule_2x", "")


## Endereço do hero (banner 1920x620, sem logo) na loja, ou "" se não souber.
func get_hero_url(app_id: int) -> String:
	return _cache.get(str(app_id), {}).get("hero", "")


## Endereço da capa "deitada" (460x215) na loja, ou "" se não souber.
func get_header_url(app_id: int) -> String:
	return _cache.get(str(app_id), {}).get("header", "")


func _send_next_batch() -> void:
	_done_count += _current_batch.size()  # o lote anterior acabou (deu certo ou não)
	_current_batch = []
	if _queue.is_empty():
		_fetching = false
		_save_cache()
		fetch_finished.emit(not _had_error)
		return

	_fetching = true
	_current_batch = _queue.slice(0, BATCH_SIZE)
	_queue = _queue.slice(BATCH_SIZE)

	var error := _http.request(_items_url(_current_batch, {"include_tag_count": MAX_TAGS, "include_assets": true}))
	if error != OK:
		push_warning("StoreInfo: não consegui fazer o pedido (erro %d)." % error)
		_had_error = true
		_send_next_batch.call_deferred()


## O endereço do pedido destes jogos. "wanted" = o que a loja deve contar de cada um.
func _items_url(app_ids: Array[int], wanted: Dictionary) -> String:
	var ids: Array = []
	for app_id in app_ids:
		ids.append({"appid": app_id})
	return api_url + JSON.stringify({
		"ids": ids,
		"context": {"language": "brazilian", "country_code": "BR"},
		"data_request": wanted,
	}).uri_encode()


func _on_request_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		push_warning("StoreInfo: a loja não respondeu (resultado %d, HTTP %d)." % [result, code])
		_had_error = true
	else:
		_read_response(body)
	_send_next_batch()


func _read_response(body: PackedByteArray) -> void:
	var json: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not json is Dictionary:
		_had_error = true
		return
	var items: Array = json.get("response", {}).get("store_items", [])
	var now := int(Time.get_unix_time_from_system())
	var answered: Array[int] = []

	for item: Dictionary in items:
		var app_id := int(item.get("appid", item.get("id", 0)))
		if app_id <= 0:
			continue
		answered.append(app_id)
		_cache[str(app_id)] = {
			"fetched": now,
			"tags": _read_tags(item),
			"capsule": _asset_url(item, "library_capsule"),
			"capsule_2x": _asset_url(item, "library_capsule_2x"),
			"hero": _asset_url(item, "library_hero"),
			"header": _asset_url(item, "header"),
		}

	# Jogos que a loja não conhece (removidos da loja, por exemplo): guardamos
	# "sem informação" para não perguntar de novo toda vez.
	for app_id in _current_batch:
		if not app_id in answered:
			_cache[str(app_id)] = {"fetched": now, "tags": [], "capsule": "", "capsule_2x": "", "hero": "", "header": ""}


## Lista de IDs de tags, ordenada pelo número de votos (maior primeiro).
func _read_tags(item: Dictionary) -> Array:
	var tags: Array = item.get("tags", [])
	tags.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("weight", 0)) > int(b.get("weight", 0)))
	var ids: Array = []
	for tag: Dictionary in tags:
		ids.append(int(tag.get("tagid", 0)))
	return ids


## Monta o endereço completo de uma imagem. A loja manda um "molde" assim:
##   asset_url_format = "steam/apps/3527290/${FILENAME}?t=123"
##   library_capsule  = "480bd8.../library_600x900.jpg"
func _asset_url(item: Dictionary, asset_name: String) -> String:
	var assets: Dictionary = item.get("assets", {})
	var url_format: String = assets.get("asset_url_format", "")
	var file_name: String = assets.get(asset_name, "")
	if url_format.is_empty() or file_name.is_empty():
		return ""
	return ASSET_BASE_URL + url_format.replace("${FILENAME}", file_name)


# --- As tags que não são gravadas ----------------------------------------------------------

## Já temos as tags deste jogo, por um caminho ou pelo outro?
func knows_tags(app_id: int) -> bool:
	return has_info(app_id) or _unsaved.has(app_id)


## As tags que vieram do fetch_unsaved(), da mais votada para a menos votada ([] se não
## souber). O get_tags() não as usa: ele decide o bairro dos jogos do dono.
func get_unsaved_tags(app_id: int) -> Array[int]:
	return _unsaved.get(app_id, [] as Array[int])


## Busca as tags destes jogos sem gravar nada, e volta quando acabar. Não conta no
## is_fetching(), que a cidade espera. Se a loja falhar ou o hub dormir, para em silêncio: o
## que faltou se pede de novo depois.
func fetch_unsaved(app_ids: Array[int]) -> void:
	if app_ids.is_empty() or (_offline and api_url == API_URL):
		return
	var http := HTTPRequest.new()
	http.timeout = REQUEST_TIMEOUT
	http.body_size_limit = MAX_UNSAVED_BODY_BYTES
	add_child(http)
	for first in range(0, app_ids.size(), BATCH_SIZE):
		var batch := app_ids.slice(first, first + BATCH_SIZE)
		if HubWindow.is_sleeping or http.request(_items_url(batch, {"include_tag_count": MAX_TAGS})) != OK:
			break
		var answer: Array = await http.request_completed
		if answer[0] != HTTPRequest.RESULT_SUCCESS or answer[1] != 200 or not _keep_unsaved(answer[3], batch):
			break
	http.queue_free()


## Confere a resposta campo a campo. O jogo que a loja não conhece fica sem tags, para não
## perguntar de novo. Devolve false se não dá para entender a resposta.
func _keep_unsaved(body: PackedByteArray, batch: Array[int]) -> bool:
	# JSON.new().parse não imprime erro com um texto quebrado (o parse_string sim).
	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK or not json.data is Dictionary \
			or not json.data.get("response") is Dictionary or not json.data["response"].get("store_items") is Array:
		return false
	for app_id in batch:
		_unsaved[app_id] = [] as Array[int]
	for item: Variant in json.data["response"]["store_items"]:
		if not item is Dictionary or not item.get("appid") is float or not item.get("tags") is Array:
			continue
		var app_id := int(item["appid"])
		if app_id in batch:
			_unsaved[app_id] = _clean_tags(item["tags"])
	return true


static func _clean_tags(list: Array) -> Array[int]:
	var valid := list.slice(0, MAX_TAGS).filter(func(tag: Variant) -> bool:
		return tag is Dictionary and tag.get("weight") is float and tag.get("tagid") is float \
				and tag["tagid"] >= 1.0 and tag["tagid"] <= MAX_TAG_ID)
	valid.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["weight"] > b["weight"])
	var ids: Array[int] = []
	for tag: Dictionary in valid:
		ids.append(int(tag["tagid"]))
	return ids


func _load_cache(path: String = CACHE_PATH) -> void:
	if not FileAccess.file_exists(path):
		return
	var json: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if json is Dictionary:
		_cache = json


func _save_cache() -> void:
	if _offline:
		return  # bateria: o cache de verdade (user://) não é tocado
	DirAccess.make_dir_recursive_absolute(CACHE_PATH.get_base_dir())
	var file := FileAccess.open(CACHE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("StoreInfo: não consegui salvar %s." % CACHE_PATH)
		return
	file.store_string(JSON.stringify(_cache, "\t"))
	file.close()
