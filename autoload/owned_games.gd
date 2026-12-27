extends Node
## OwnedGames: os jogos da CONTA da Steam, instalados ou não (autoload).
##
## O SteamLibrary diz o que está no disco. Este diz o que a conta tem: os jogos
## do disco mais os que ainda dá para instalar. Tudo sai dos arquivos que a
## Steam já guarda no PC, sem internet e sem chave.
##
## Uso:
##   if not OwnedGames.is_loaded():
##       await OwnedGames.loaded
##   for game in OwnedGames.get_games(): ...
##
## Como funciona:
##   1. appcache/packageinfo.vdf lista os pacotes da conta, com os apps de cada um.
##   2. appcache/appinfo/ (ou o appinfo.vdf, na Steam antiga) diz o tipo, o nome
##      e as tags de cada app. Quem lê os dois é o VdfBinary.
##   3. Ficam só os jogos. As ferramentas e os escondidos saem pela mesma regra
##      do SteamLibrary.
## Isso roda numa thread, e o resultado fica em user://cache/ até a Steam mudar
## os arquivos dela.
##
## Se a leitura falhar (a Steam mudou o formato, por exemplo), a lista é só a do
## disco e o has_account() devolve false. O hub abre igual.
##
## Quando o hub acorda, a conta é lida de novo (um jogo pode ter sido comprado).
## Até a resposta chegar, e também se ela falhar, vale o que já foi lido.
##
## Só LÊ arquivos da Steam. Não conhece nenhum mundo: só responde perguntas.

## Uma leitura terminou, tenha dado certo ou não. Quem chega depois da primeira
## pergunta ao is_loaded(). Sai de novo a cada releitura.
signal loaded

const CACHE_PATH: String = "user://cache/owned_games.json"
## Aumente quando mudar o que o cache guarda ou o que o VdfBinary lê.
const CACHE_VERSION: int = 1
## Um arquivo da Steam maior que isto não é aberto.
const MAX_FILE_BYTES: int = 64 * 1024 * 1024

var _loaded: bool = false
## Os jogos da conta, em ordem alfabética (sem ferramentas nem escondidos).
var _account: Array[SteamGame] = []
var _account_by_id: Dictionary[int, SteamGame] = {}
var _tags: Dictionary[int, Array] = {}
## O disco e a conta juntos, e a lista do disco usada para juntar.
var _merged: Array[SteamGame] = []
var _merged_from: Array[SteamGame] = []

var _task: int = -1
## O número da leitura: a resposta de uma leitura antiga é ignorada.
var _run: int = 0
## Pede para a thread parar no próximo arquivo (o hub está fechando).
var _stop: bool = false


func _ready() -> void:
	HubWindow.woke_up.connect(_on_woke_up)
	reload()


func _exit_tree() -> void:
	_stop_reading()


## Todos os jogos da conta e do disco, em ordem alfabética. Enquanto a conta não
## foi lida, só os do disco. Não mude a lista devolvida.
## Um jogo instalado é a mesma ficha do SteamLibrary; o que não está no disco tem
## só app_id e name (e library_path vazio).
func get_games() -> Array[SteamGame]:
	var installed := SteamLibrary.get_installed_games()
	if not is_same(installed, _merged_from):
		_merged_from = installed
		_merged = _merge(installed)
	return _merged


## Ficha de um jogo da conta ou do disco, ou null.
func get_game(app_id: int) -> SteamGame:
	var installed := SteamLibrary.get_game(app_id)
	return installed if installed != null else _account_by_id.get(app_id)


## As tags que a Steam guarda no PC, da mais votada para a menos votada ([] se
## não souber). São as da loja, mas sem usar a internet (compare com o StoreInfo).
## Uma resposta dada não muda com o hub aberto: o bairro do prédio depende dela.
func get_tags(app_id: int) -> Array[int]:
	return _tags.get(app_id, [] as Array[int])


## A primeira leitura já terminou? (Numa releitura, continua true.)
func is_loaded() -> bool:
	return _loaded


## A conta foi lida? Se for false, get_games() é só o disco: um jogo que não
## aparece pode continuar na conta.
func has_account() -> bool:
	return not _account.is_empty()


## Lê tudo de novo (o cache vale se os arquivos da Steam não mudaram). As
## respostas de antes valem até o sinal loaded.
func reload() -> void:
	_stop_reading()
	_run += 1
	_task = WorkerThreadPool.add_task(_read_in_thread.bind(
			_run, SteamLibrary.get_steam_path(), AppConfig.get_excluded_app_ids()), false, "Ler a conta da Steam")


## O sinal vem do HubWindow, então vale para tudo o que faz o hub dormir. Se uma
## leitura ainda está no meio, ela serve.
func _on_woke_up() -> void:
	if _task == -1:
		reload()


func _stop_reading() -> void:
	if _task == -1:
		return
	_stop = true
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_stop = false


func _on_read(run: int, games: Array[SteamGame], tags: Dictionary[int, Array], problem: String) -> void:
	if run != _run or _task == -1:
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if not _loaded:
		# Quem está no disco agora vira prédio: se não tem tags, continua sem.
		for game in SteamLibrary.get_installed_games():
			if not tags.has(game.app_id):
				tags[game.app_id] = [] as Array[int]
	_tags.merge(tags)  # sem trocar as que já tinha
	if not games.is_empty():  # uma leitura que falhou não apaga a conta
		_account = games
		_account_by_id = {}
		for game in games:
			_account_by_id[game.app_id] = game
		_merged_from = []  # junta de novo na próxima pergunta
	_loaded = true
	if not problem.is_empty():
		push_warning("OwnedGames: não consegui ler o %s da Steam. Fica o que o hub já sabia." % problem)
	loaded.emit()


func _merge(installed: Array[SteamGame]) -> Array[SteamGame]:
	var on_disk: Dictionary[int, bool] = {}
	for game in installed:
		on_disk[game.app_id] = true
	var result: Array[SteamGame] = []
	for game in _account:
		if not on_disk.has(game.app_id):
			result.append(game)
	# As duas listas já estão em ordem: cada jogo do disco entra no lugar dele.
	for game in installed:
		result.insert(result.bsearch_custom(game, _by_name), game)
	return result


static func _by_name(a: SteamGame, b: SteamGame) -> bool:
	return a.name.naturalnocasecmp_to(b.name) < 0


# --- Daqui para baixo, tudo roda na thread ---

func _read_in_thread(run: int, steam: String, hidden: Array[int]) -> void:
	var entries: Array[Dictionary] = []
	var problem := ""
	if not steam.is_empty():
		var appcache := steam + "/appcache"
		var info_files := _appinfo_files(appcache)
		var stamp := _stamp(appcache, info_files)
		entries = _load_cache(stamp)
		if entries.is_empty():
			problem = _read_steam(appcache, info_files, entries)
			if problem.is_empty():
				_save_cache(stamp, entries)
			else:
				entries.clear()

	var games: Array[SteamGame] = []
	var tags: Dictionary[int, Array] = {}
	for entry in entries:
		var game := SteamGame.new()
		game.app_id = entry["id"]
		game.name = entry["name"]
		if game.app_id in hidden or SteamLibrary._is_tool(game):
			continue
		games.append(game)
		tags[game.app_id] = entry["tags"]
	games.sort_custom(_by_name)
	_on_read.call_deferred(run, games, tags, problem)


## Os arquivos do appinfo: os pedaços, se houver a pasta, ou o arquivo único.
func _appinfo_files(appcache: String) -> PackedStringArray:
	var files := PackedStringArray()
	if DirAccess.dir_exists_absolute(appcache + "/appinfo"):
		for file_name in DirAccess.get_files_at(appcache + "/appinfo"):
			if file_name.begins_with("appinfo_") and file_name.ends_with(".vdf"):
				files.append("appinfo/" + file_name)
	files.sort()
	if files.is_empty():
		files.append("appinfo.vdf")
	return files


## Um resumo do tamanho e da data dos arquivos: muda quando a Steam os regrava.
func _stamp(appcache: String, info_files: PackedStringArray) -> String:
	var lines := PackedStringArray()
	for file_name: String in PackedStringArray(["packageinfo.vdf"]) + info_files:
		var path := appcache + "/" + file_name
		if FileAccess.file_exists(path):
			lines.append("%s %d %d" % [file_name, FileAccess.get_size(path), FileAccess.get_modified_time(path)])
	return "\n".join(lines).sha256_text()


## Lê os arquivos da Steam e põe os jogos em "entries". Devolve "" se deu certo,
## ou o nome do arquivo que não deu.
func _read_steam(appcache: String, info_files: PackedStringArray, entries: Array[Dictionary]) -> String:
	var wanted: Dictionary[int, bool] = {}
	if not VdfBinary.read_package_app_ids(_read_file(appcache + "/packageinfo.vdf"), wanted):
		return "packageinfo"
	var apps: Dictionary[int, Dictionary] = {}
	for i in info_files.size():
		if _stop:
			return "appinfo"  # o hub está fechando: ninguém vai usar a resposta
		var bytes := _read_file(appcache + "/" + info_files[i])
		var ok := VdfBinary.read_appinfo_chunk(bytes, i, info_files.size(), wanted, apps) \
				if info_files[i].begins_with("appinfo/") else VdfBinary.read_appinfo_file(bytes, wanted, apps)
		if not ok:
			return "appinfo"
	for app_id in apps:
		var app := apps[app_id]
		if app["type"] == "game" and not app["name"].is_empty():
			entries.append({"id": app_id, "name": app["name"], "tags": app["tags"]})
	# Toda conta tem algum jogo (a Steam dá uns de teste). Nenhum quer dizer que
	# o formato mudou por dentro.
	return "appinfo" if entries.is_empty() else ""


## Os bytes de um arquivo, ou nada. Não usa o get_file_as_bytes porque ele
## imprime o caminho no log quando falha.
func _read_file(path: String) -> PackedByteArray:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_FILE_BYTES:
		return PackedByteArray()
	return file.get_buffer(file.get_length())


## Os jogos do cache, ou [] se ele não existir, for de outra versão, for de
## arquivos antigos da Steam ou estiver quebrado.
func _load_cache(stamp: String) -> Array[Dictionary]:
	var nothing: Array[Dictionary] = []
	if not FileAccess.file_exists(CACHE_PATH):
		return nothing
	# JSON.new().parse não imprime erro com um texto quebrado (o parse_string sim).
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(CACHE_PATH)) != OK or not json.data is Dictionary:
		return nothing
	var data: Dictionary = json.data
	var source: Variant = data.get("source")
	var saved: Variant = data.get("games")
	if _whole(data.get("version")) != CACHE_VERSION or not source is String or source != stamp or not saved is Array:
		return nothing
	var entries: Array[Dictionary] = []
	for item: Variant in saved:
		if not item is Dictionary or not item.get("name") is String or not item.get("tags") is Array:
			return nothing
		var app_id := _whole(item["id"] if item.has("id") else null)
		var tags: Array[int] = []
		for tag: Variant in item["tags"]:
			tags.append(_whole(tag))
		if app_id <= 0 or item["name"].is_empty() or tags.has(0):
			return nothing
		entries.append({"id": app_id, "name": item["name"], "tags": tags})
	return entries


## Um número inteiro positivo do JSON (que só tem float), ou 0.
func _whole(value: Variant) -> int:
	return int(value) if value is float and value >= 1.0 and value <= 0xFFFFFFFF else 0


func _save_cache(stamp: String, entries: Array[Dictionary]) -> void:
	DirAccess.make_dir_recursive_absolute(CACHE_PATH.get_base_dir())
	var file := FileAccess.open(CACHE_PATH, FileAccess.WRITE)
	if file == null:
		return  # sem cache, só demora um pouco mais na próxima vez
	file.store_string(JSON.stringify({"version": CACHE_VERSION, "source": stamp, "games": entries}))
	file.close()
