extends SceneTree
## Teste da conta inteira (Fase 26.2): VdfBinary e OwnedGames.
##
## Tudo vem da conta inventada de tools/gerar_steam_bateria.gd, nunca da Steam
## do PC. As partes que precisam de arquivos quebrados montam uma Steam pequena
## numa pasta temporária, apagada no fim. Cada Steam é lida por um OwnedGames novo
## ("owned"), porque uma releitura que falha guarda a conta de antes. O do hub
## ("account") é o que o GameCategories, o GameInfo e a cidade usam.

const FIXTURE := "res://tests/fixtures/steam_bateria"
const CACHE := "user://cache/owned_games.json"
const SKYRIM := 489830
const ASEPRITE := 431730
const DOWNLOADING := 620       # na conta, baixando: ainda não está no disco
const RPG := 9500001
const ACTION := 9500101        # as tags dele: ação e, com menos votos, RPG
const JAPANESE := 9500102
const HIDDEN := 9500201
const UNTAGGED := 9500202
## O que a Steam de teste conhece e que não pode aparecer como jogo.
const NEVER: Array[int] = [228980, 9500211, 9500212, 9500213, 9500214, 9500215, 9500216, 9500217, 9500218, 9500219, 9500301, 9500302]
## 33 do disco + o que está baixando + 26 RPGs + 4 outros inventados.
const TOTAL := 64
## Na Steam pequena dos arquivos quebrados: Skyrim + o que está baixando + os 30 inventados.
const SMALL_TOTAL := 32
const SECRETS: Array[String] = ["76561201960265728", "4000000000"]

var failures := 0
var generator: GDScript = load("res://tools/gerar_steam_bateria.gd")
var client: GDScript = load("res://autoload/platform/steam_client.gd")
var library: Node
var account: Node
var owned: Node
var config: ConfigFile
var counter := LogCounter.new()
var temp := OS.get_temp_dir().path_join("game_hub_conta_%d" % Time.get_ticks_usec())


## Guarda os erros e os avisos que a Godot escreve no log (também os da thread).
class LogCounter extends Logger:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	var _mutex := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		_mutex.lock()
		(warnings if error_type == ERROR_TYPE_WARNING else errors).append(rationale if not rationale.is_empty() else code)
		_mutex.unlock()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	library = root.get_node("SteamLibrary")
	account = root.get_node("OwnedGames")
	config = root.get_node("AppConfig")._config
	var saved_backend = client._backend
	var saved_cache := FileAccess.get_file_as_bytes(CACHE) if FileAccess.file_exists(CACHE) else PackedByteArray()
	if not account.is_loaded():
		await account.loaded
	OS.add_logger(counter)

	_check_reader()
	await _check_account(ProjectSettings.globalize_path(FIXTURE))
	await _check_bad_files()
	await _check_cache()
	await _check_reread()
	await _check_closing()
	await _check_city()

	_check("nenhum erro no log %s" % str(counter.errors.slice(0, 3)), counter.errors.is_empty())
	OS.remove_logger(counter)
	owned.free()
	_remove_folder(temp)
	client._backend = saved_backend
	library.reload()
	library.reload_playtimes()
	if saved_cache.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CACHE))
	else:
		_write(CACHE, saved_cache)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


# --- O leitor binário ----------------------------------------------------------------------

func _check_reader() -> void:
	print("== o leitor: arquivos inteiros ==")
	var apps: Array[Dictionary] = generator.account_apps()
	var packages: PackedByteArray = generator.packageinfo_bytes(apps)
	var single: PackedByteArray = generator.appinfo_file_bytes(apps)
	var chunk: PackedByteArray = generator.appinfo_chunk_bytes(apps, 1)
	var wanted := _wanted(packages)
	_check("os apps da conta, sem o de outra conta", wanted.size() == apps.size() - 1 and not wanted.has(9500301) and wanted.has(9500302))
	var from_file: Dictionary[int, Dictionary] = {}
	var from_chunks: Dictionary[int, Dictionary] = {}
	var chunks_ok := true
	for i: int in generator.CHUNKS:
		chunks_ok = VdfBinary.read_appinfo_chunk(generator.appinfo_chunk_bytes(apps, i), i, generator.CHUNKS, wanted, from_chunks) and chunks_ok
	_check("o arquivo único é lido", VdfBinary.read_appinfo_file(single, wanted, from_file))
	_check("os pedaços são lidos (o último é vazio)", chunks_ok)
	_check("os dois formatos dizem o mesmo (%d apps)" % from_file.size(), from_file.size() == wanted.size() - 1 and _same(from_file, from_chunks))
	_check("tipo, nome e tags na ordem dos votos", from_file[ACTION] == {"type": "game", "name": "Ação de Mentira", "tags": [19, 122] as Array[int]})
	_check("nome em japonês", from_file[JAPANESE]["name"] == "日本のゲーム")
	_check("UTF-8 quebrado vira '?', sem erro", VdfBinary._decode(PackedByteArray([65, 0xC3, 66, 0xFF, 0xED, 0xA0, 0x80, 0xF0, 0x9F])) == "A?B???")

	print("== o leitor: arquivos quebrados ==")
	var started := Time.get_ticks_msec()
	var readers: Dictionary[String, Callable] = {
		"packageinfo": func(bytes: PackedByteArray) -> bool: return VdfBinary.read_package_app_ids(bytes, {} as Dictionary[int, bool]),
		"arquivo único": func(bytes: PackedByteArray) -> bool: return VdfBinary.read_appinfo_file(bytes, wanted, {} as Dictionary[int, Dictionary]),
		"pedaço": func(bytes: PackedByteArray) -> bool: return VdfBinary.read_appinfo_chunk(bytes, 1, generator.CHUNKS, wanted, {} as Dictionary[int, Dictionary]),
	}
	var files: Dictionary[String, PackedByteArray] = {"packageinfo": packages, "arquivo único": single, "pedaço": chunk}
	var rng := RandomNumberGenerator.new()
	rng.seed = 26
	for name in readers:
		var read := readers[name]
		var bytes := files[name]
		_check("%s: inteiro, dá certo" % name, read.call(bytes))
		_check("%s: vazio, não dá" % name, not read.call(PackedByteArray()))
		var accepted := 0
		for size in range(1, bytes.size(), maxi(1, bytes.size() / 150)):
			accepted += int(read.call(bytes.slice(0, size)))
		accepted += int(read.call(bytes.slice(0, bytes.size() - 1)))
		_check("%s: cortado em qualquer lugar, não dá" % name, accepted == 0)
		var newer := bytes.duplicate()
		newer.encode_u32(0, bytes.decode_u32(0) + 1)
		_check("%s: versão desconhecida, não dá" % name, not read.call(newer))
		# Números gigantes e bytes trocados: pode dar ou não (às vezes cai num
		# lugar que ninguém lê), mas nunca trava nem escreve erro no log.
		for i in 150:
			var broken := bytes.duplicate()
			if i % 2 == 0:
				broken.encode_u32(rng.randi_range(4, bytes.size() - 4), [0xFFFFFFFF, 0x7FFFFFFF, 0x80000000][i % 3])
			else:
				for j in 5:
					broken[rng.randi_range(4, bytes.size() - 1)] = rng.randi_range(0, 255)
			read.call(broken)
	for at: int in [16, 20, 24, 28, 32, 44 + 4, 44 + 8, 44 + 12]:
		var giant := chunk.duplicate()
		giant.encode_u32(at, 0xFFFFFFFF)
		_check("pedaço: número gigante no byte %d, não dá" % at, not readers["pedaço"].call(giant))
	# A primeira linha do índice: app, começo, tamanho e o resto (64 bytes).
	var size: int = chunk.decode_u32(44 + 8)
	var short := chunk.duplicate()
	short.encode_u32(44 + 8, VdfBinary.CHUNK_APP_HEADER_SIZE + 12)
	_check("pedaço: um app não lê além do fim dele", not readers["pedaço"].call(short))
	var overlapped := chunk.duplicate()
	overlapped.encode_u32(44 + 8, size + 1)
	_check("pedaço: um app em cima do outro, não dá", not readers["pedaço"].call(overlapped))
	for value: int in [-1, 0, 0x7FFFFFFFFFFFFFFF]:
		var lost := single.duplicate()
		lost.encode_s64(8, value)
		_check("arquivo único: tabela em %d, não dá" % value, not readers["arquivo único"].call(lost))
	var deep := packages.slice(0, 8 + 4 + VdfBinary.PACKAGE_HEADER_SIZE)
	for i in 5000:
		deep.append_array([VdfBinary.TYPE_BLOCK, 65, 0])
	_check("5000 blocos um dentro do outro, não dá", not readers["packageinfo"].call(deep))
	_check("pedaço fora do lugar ou faltando, não dá",
			not VdfBinary.read_appinfo_chunk(chunk, 2, generator.CHUNKS, wanted, {} as Dictionary[int, Dictionary])
			and not VdfBinary.read_appinfo_chunk(chunk, 1, generator.CHUNKS - 1, wanted, {} as Dictionary[int, Dictionary]))
	_check("tudo isso sem travar (%d ms)" % (Time.get_ticks_msec() - started), Time.get_ticks_msec() - started < 30000)


# --- A conta da Steam de teste -------------------------------------------------------------

func _check_account(fixture: String) -> void:
	print("== a conta inventada ==")
	var apps: Array[Dictionary] = generator.account_apps()
	var fresh: bool = _bytes(fixture + "/appcache/packageinfo.vdf") == generator.packageinfo_bytes(apps) \
			and _bytes(fixture + "/appcache/appinfo.vdf") == generator.appinfo_file_bytes(apps)
	for i: int in generator.CHUNKS:
		fresh = fresh and _bytes(fixture + "/appcache/appinfo/appinfo_%02x.vdf" % i) == generator.appinfo_chunk_bytes(apps, i)
	_check("os arquivos da pasta são os que o gerador faz", fresh)

	await _use_steam(fixture)
	account.reload()
	await account.loaded
	var ids := _ids()
	var installed: Array = library.get_installed_games()
	_check("a conta foi lida", owned.is_loaded() and owned.has_account())
	_check("são %d jogos, sem repetir (%d)" % [TOTAL, ids.size()], ids.size() == TOTAL and _wanted_set(ids).size() == TOTAL)
	_check("todos os do disco estão lá, com a mesma ficha", installed.size() == 33
			and installed.all(func(game: SteamGame) -> bool: return owned.get_game(game.app_id) == game and owned.get_games().has(game)))
	_check("os 26 RPGs inventados e o que está baixando também", range(RPG, RPG + 26).all(func(id: int) -> bool: return ids.has(id)) and ids.has(DOWNLOADING))
	_check("o Aseprite não é 'game', mas está no disco: continua", ids.has(ASEPRITE))
	_check("DLC, ferramentas, trilhas, servidores e os sem nome ficam fora",
			NEVER.all(func(id: int) -> bool: return not ids.has(id) and owned.get_game(id) == null))
	var sorted := true
	for i in range(1, owned.get_games().size()):
		sorted = sorted and owned.get_games()[i - 1].name.naturalnocasecmp_to(owned.get_games()[i].name) <= 0
	_check("em ordem alfabética", sorted)
	_check("o SteamLibrary continua só o disco", library.get_game(RPG) == null and not library.is_installed(RPG))
	_check("quem não está no disco não tem pasta", owned.get_game(RPG).library_path.is_empty())

	print("== o nome e o bairro de quem não está no disco ==")
	var info: GDScript = load("res://components/game_portal/game_info.gd")
	var categories: Node = root.get_node("GameCategories")
	var store: Node = root.get_node("StoreInfo")
	var asked: Vector2i = store.get_progress()
	_check("o GameInfo acha o nome", info.game_name(RPG) == "Crônica Inventada 01" and info.game_name(SKYRIM).contains("Skyrim"))
	_check("e avisa quando a Steam não conhece", info.game_name(9500999).contains("não encontrado"))
	_check("RPG pelas tags do PC", categories.get_category_id(RPG) == "rpg")
	_check("vale a tag mais votada (ação, e não RPG)", categories.get_category_id(ACTION) == "acao")
	_check("sem tag: outros", owned.get_tags(UNTAGGED).is_empty() and categories.get_category_id(UNTAGGED) == "outros")
	var overrides: Variant = config.get_value("categories", "overrides", {})
	config.set_value("categories", "overrides", {RPG: "casual"})
	_check("o bairro forçado no config.cfg vale também", categories.get_category_id(RPG) == "casual")
	config.set_value("categories", "overrides", overrides)
	var saved_store: Dictionary = store._cache
	store._cache = {str(RPG): {"tags": [9]}}
	_check("se a loja já respondeu, vale a resposta dela", categories.get_category_id(RPG) == "estrategia")
	_check("um jogo do disco sem resposta da loja: as tags do PC", categories.get_category_id(SKYRIM) == "rpg")
	store._cache = saved_store
	_check("nada foi pedido à internet", not store.is_fetching() and store.get_progress() == asked)

	print("== os jogos escondidos ==")
	_check("à vista antes", ids.has(HIDDEN))
	var hidden: Variant = config.get_value("library", "excluded_app_ids", [])
	config.set_value("library", "excluded_app_ids", [HIDDEN, SKYRIM])
	library.reload()
	await _reload()
	_check("escondidos, somem (na conta e no disco), mesmo com o cache", not _ids().has(HIDDEN) and not _ids().has(SKYRIM)
			and _ids().size() == TOTAL - 2 and owned.get_game(HIDDEN) == null)
	config.set_value("library", "excluded_app_ids", hidden)
	library.reload()


# --- Arquivos quebrados, vistos de fora ----------------------------------------------------

func _check_bad_files() -> void:
	print("== quando não dá, fica só o disco ==")
	var apps: Array[Dictionary] = generator.account_apps()
	var good := _steam_files(apps, false)
	var single := _steam_files(apps, true)
	await _use_files(good)
	_check("a Steam pequena, com pedaços: a conta inteira", owned.has_account() and _ids().size() == SMALL_TOTAL)
	await _use_files(single)
	_check("a mesma, com o arquivo único", owned.has_account() and _ids().size() == SMALL_TOTAL)
	_check_just_installed()

	var cases: Dictionary[String, Dictionary] = {"sem a pasta appcache": {}}
	for file_name: String in ["packageinfo.vdf", "appinfo/appinfo_02.vdf"]:
		for problem: String in ["cortado", "vazio", "número gigante", "versão nova"]:
			cases["%s %s" % [file_name, problem]] = _with(good, file_name, _broken(good[file_name], problem))
	for problem: String in ["cortado", "vazio", "número gigante", "versão nova"]:
		cases["appinfo.vdf " + problem] = _with(single, "appinfo.vdf", _broken(single["appinfo.vdf"], problem))
	var missing := good.duplicate()
	missing.erase("appinfo/appinfo_02.vdf")
	cases["falta um pedaço"] = missing
	# O que vem depois da marca do fim não é lido: sem o limite, este daria certo.
	var huge: PackedByteArray = good["packageinfo.vdf"].duplicate()
	huge.resize(64 * 1024 * 1024 + 1)
	cases["packageinfo.vdf grande demais"] = _with(good, "packageinfo.vdf", huge)
	cases["nenhum jogo na conta"] = _steam_files([{"id": 9500212, "name": "Editor de Mentira", "type": "tool"}] as Array[Dictionary], false)
	for name in cases:
		counter.warnings.clear()
		await _use_files(cases[name])
		_check("%s: só o disco, com um aviso" % name, owned.is_loaded() and not owned.has_account()
				and _ids() == [SKYRIM] and owned.get_game(RPG) == null and owned.get_tags(RPG).is_empty()
				and counter.warnings.size() == 1 and _is_clean(counter.warnings[0]) and not FileAccess.file_exists(CACHE))

	counter.warnings.clear()
	await _use_steam(temp + "/nao_existe")
	_check("sem Steam: lista vazia e nenhum aviso", _ids().is_empty() and not owned.has_account() and counter.warnings.is_empty())


## Um RPG da conta termina de instalar com o hub aberto, e a loja ainda não
## respondeu sobre ele: o bairro e o nome não podem mudar.
func _check_just_installed() -> void:
	var categories: Node = root.get_node("GameCategories")
	var store: Node = root.get_node("StoreInfo")
	var before: String = categories.get_category_id(RPG)
	var manifest := _bytes("%s/steamapps/appmanifest_%d.acf" % [temp, SKYRIM]).get_string_from_utf8()
	_write("%s/steamapps/appmanifest_%d.acf" % [temp, RPG], manifest.replace(str(SKYRIM), str(RPG)).to_utf8_buffer())
	library.reload()
	_check("um jogo da conta que acabou de ser instalado continua no mesmo bairro", library.get_game(RPG) != null
			and not store.has_info(RPG) and before == "rpg" and categories.get_category_id(RPG) == before)
	_check("e não aparece duas vezes", _ids().count(RPG) == 1 and _ids().size() == SMALL_TOTAL
			and owned.get_game(RPG) == library.get_game(RPG))


# --- O cache -------------------------------------------------------------------------------

func _check_cache() -> void:
	print("== o cache ==")
	var apps: Array[Dictionary] = generator.account_apps()
	var files := _steam_files(apps, false)
	await _use_files(files)
	var saved := FileAccess.get_file_as_string(CACHE)
	_check("foi gravado, sem conta nem caminho", saved.contains("Crônica Inventada 01") and _is_clean(saved) and _is_clean(CACHE))
	_write(CACHE, saved.replace("Crônica Inventada 01", "Nome do Cache").to_utf8_buffer())
	await _reload()
	_check("com a Steam igual, vale o cache", owned.get_game(RPG).name == "Nome do Cache" and owned.get_tags(RPG) == [122, 492])

	# Mesmo tamanho, outra data (a data do arquivo conta em segundos).
	await create_timer(1.2).timeout
	for app in apps:
		if app["id"] == RPG:
			app["name"] = "Crônica Trocada 0001"
	files = _steam_files(apps, false)
	_write_steam(files)
	await _reload()
	_check("a Steam regravou o arquivo: lê de novo", owned.get_game(RPG).name == "Crônica Trocada 0001")
	apps.append({"id": 9500401, "name": "Comprado Agora", "type": "game", "tags": [122]})
	_write_steam(_steam_files(apps, false))
	await _reload()
	_check("um jogo novo na Steam aparece", owned.get_game(9500401) != null)
	# A compra de um app que a Steam já conhecia só muda o packageinfo.
	apps.append({"id": 9500402, "name": "Comprado Depois", "type": "game", "tags": [122], "owned": false})
	_write_steam(_steam_files(apps, false))
	await _reload()
	var before: bool = owned.get_game(9500402) == null
	apps[-1]["owned"] = true
	_write(temp + "/appcache/packageinfo.vdf", generator.packageinfo_bytes(apps))
	await _reload()
	_check("uma compra que só muda o packageinfo aparece", before and owned.get_game(9500402) != null)

	var right := FileAccess.get_file_as_string(CACHE)
	var data: Dictionary = JSON.parse_string(right)
	var broken: Dictionary[String, String] = {
		"vazio": "", "cortado": right.left(right.length() / 2), "lixo": "não é um JSON", "uma lista": "[]", "um número": "7",
		"de outra versão": JSON.stringify(data.merged({"version": 999}, true)),
		"com a versão em texto": JSON.stringify(data.merged({"version": "1"}, true)),
		"de outra Steam": JSON.stringify(data.merged({"source": "abc"}, true)),
		"sem jogos": JSON.stringify(data.merged({"games": "nenhum"}, true)),
	}
	var items: Array = [7, {}, {"id": RPG, "name": "Falso"}, {"id": -1, "name": "Falso", "tags": []}, {"id": "9500001", "name": "Falso", "tags": []},
			{"id": 1e300, "name": "Falso", "tags": []}, {"id": RPG, "name": "", "tags": []}, {"id": RPG, "name": 5, "tags": []},
			{"id": RPG, "name": "Falso", "tags": "122"}, {"id": RPG, "name": "Falso", "tags": ["rpg"]}, {"name": "Falso", "tags": []}]
	for i in items.size():
		broken["com o jogo estranho %d" % i] = JSON.stringify(data.merged({"games": [items[i]]}, true))
	counter.warnings.clear()
	for name in broken:
		_write(CACHE, broken[name].to_utf8_buffer())
		await _reload()
		_check("cache %s: refeito" % name, owned.get_game(RPG).name == "Crônica Trocada 0001" and FileAccess.get_file_as_string(CACHE) == right)
	_check("sem nenhum aviso", counter.warnings.is_empty())


# --- Ler de novo ---------------------------------------------------------------------------

func _check_reread() -> void:
	print("== ler de novo, com o hub aberto ==")
	var apps: Array[Dictionary] = generator.account_apps()
	var good := _steam_files(apps, false)
	await _use_files(good)
	_write_steam(_with(good, "packageinfo.vdf", PackedByteArray()))
	counter.warnings.clear()
	owned.reload()
	_check("durante a releitura, valem as respostas de antes", owned._task != -1 and owned.is_loaded()
			and owned.has_account() and _ids().size() == SMALL_TOTAL and owned.get_game(RPG) != null)
	await owned.loaded
	_check("uma releitura que falha não apaga a conta, e avisa", counter.warnings.size() == 1 and owned.is_loaded()
			and owned.has_account() and _ids().size() == SMALL_TOTAL and owned.get_tags(RPG) == [122, 492])

	for app in apps:
		if app["id"] == RPG:
			app["tags"] = [19]
	apps.append({"id": 9500401, "name": "Comprado Agora", "type": "game", "tags": [122]})
	_write_steam(_steam_files(apps, false))
	await _reload()
	_check("o jogo comprado entra, com as tags dele", owned.get_game(9500401) != null and owned.get_tags(9500401) == [122])
	_check("as tags que já tinham sido dadas não mudam", owned.get_tags(RPG) == [122, 492])

	print("== o hub dorme e acorda ==")
	var window: Node = root.get_node("HubWindow")
	account.reload()
	await account.loaded
	apps.append({"id": 9500403, "name": "Comprado Dormindo", "type": "game", "tags": [122]})
	_write_steam(_steam_files(apps, false))
	window.sleep(false)
	for i in 5:
		await process_frame
	var slept: bool = account._task == -1 and account.get_game(9500403) == null
	window.wake()
	_check("dormindo não lê; ao acordar, lê de novo", slept and account._task != -1)
	await _finish_reading(account)
	_check("o que foi comprado enquanto ele dormia aparece", account.get_game(9500403) != null)
	await _finish_reading(owned)


# --- Fechar no meio ------------------------------------------------------------------------

func _check_closing() -> void:
	print("== fechar o hub no meio da leitura ==")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CACHE))
	var other: Node = load("res://autoload/owned_games.gd").new()
	root.add_child(other)
	var reading: bool = other._task != -1 and not other.is_loaded()
	root.remove_child(other)
	_check("ao sair, o nó espera a thread dele acabar", reading and other._task == -1)
	other.free()
	await process_frame
	await process_frame
	_check("e a leitura largada no meio não deixa cache", not FileAccess.file_exists(CACHE))
	var count: Array[int] = [0]
	var count_one := func() -> void: count[0] += 1
	owned.loaded.connect(count_one)
	owned.reload()
	owned.reload()
	await owned.loaded
	for i in 5:
		await process_frame
	owned.loaded.disconnect(count_one)
	_check("pedir duas vezes avisa uma vez só", count[0] == 1 and owned.has_account())


# --- A cidade espera a conta ---------------------------------------------------------------

func _check_city() -> void:
	load("res://tests/quiet_friends.gd").install(root)
	var categories: Node = root.get_node("GameCategories")
	var store: Node = root.get_node("StoreInfo")
	var window: Node = root.get_node("HubWindow")
	var saved_store: Dictionary = store._cache

	print("== a cidade espera a conta ==")
	await _use_steam(ProjectSettings.globalize_path(FIXTURE))
	# A loja respondeu "sem tags" para os RPGs do disco (jogos retirados da loja).
	var untagged: Array[int] = []
	store._cache = saved_store.duplicate(true)
	for game: SteamGame in library.get_installed_games():
		if categories.get_category_id(game.app_id) == "rpg":
			untagged.append(game.app_id)
			store._cache[str(game.app_id)]["tags"] = []
	var city := await _open_city()
	var home: Node = city.get_home()
	_check("os %d RPGs sem tags na loja têm o prédio no RPG" % untagged.size(), untagged.size() == 5
			and untagged.all(func(id: int) -> bool: return _shells(city).any(
				func(shell: Node) -> bool: return shell.game.app_id == id and shell.category_id == "rpg")))
	# 26.8: a vila tem 24 casas. As 5 dos RPGs do disco e, nas outras, 19 RPGs da conta para instalar.
	_check("o prédio e o GameCategories dizem o mesmo bairro, nos 33 do disco e nas 19 portas apagadas %s"
			% [_wrong_buildings(city, 33, 19)], _wrong_buildings(city, 33, 19).is_empty())
	var wall: Array = _in_home(home, "stats_wall").get_stats()["districts"]
	_check("o quadro da casa também", wall.any(func(entry: Dictionary) -> bool: return entry["id"] == "rpg" and entry["games"] == 5))
	var shelf := _in_home(home, "library_shelf")
	var box: Node = shelf.get_box(untagged.filter(func(id: int) -> bool: return shelf.get_box(id) != null)[0])
	_check("e a caixa da estante", box._front.material_override.albedo_color.is_equal_approx(categories.get_neon_color("rpg").darkened(0.6)))
	window.sleep(false)
	window.wake()
	await _finish_reading(account)
	_check("depois de dormir e acordar, igual", _wrong_buildings(city, 33, 19).is_empty())
	await _close_city(city)

	print("== a cidade abre quando a leitura falha ==")
	store._cache = {str(SKYRIM): {"tags": []}}
	var good := _steam_files(generator.account_apps(), false)
	await _use_files(_with(good, "packageinfo.vdf", PackedByteArray()))
	city = await _open_city()
	_check("com a leitura falhando, sem tela preta", _is_open(city) and not account.has_account())
	_check("o Skyrim fica em outros", categories.get_category_id(SKYRIM) == "outros" and _wrong_buildings(city, 1).is_empty())
	_write_steam(good)
	window.sleep(false)
	window.wake()
	await _finish_reading(account)
	_check("a leitura dá certo ao acordar, e o prédio não troca de bairro",
			account.has_account() and _wrong_buildings(city, 1).is_empty())
	await _close_city(city)
	await _use_steam(temp + "/nao_existe")
	city = await _open_city()
	_check("sem Steam, sem tela preta", _is_open(city) and _wrong_buildings(city, 0).is_empty())
	await _close_city(city)
	store._cache = saved_store


## Abre a cidade como o hub abre: no mesmo quadro em que a conta começa a ser lida.
func _open_city() -> Node:
	account._loaded = false
	account._account = [] as Array[SteamGame]
	account._account_by_id = {} as Dictionary[int, SteamGame]
	account._tags = {} as Dictionary[int, Array]
	account._merged_from = [] as Array[SteamGame]
	account.reload()
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	var deadline := Time.get_ticks_msec() + 60_000
	while not city.is_city_ready() and Time.get_ticks_msec() < deadline:
		await process_frame
	await create_timer(1.0).timeout  # a cortina clareia em 0,8 s
	return city


func _close_city(city: Node) -> void:
	root.remove_child(city)
	city.free()
	await process_frame


func _is_open(city: Node) -> bool:
	return city.is_city_ready() and is_zero_approx(root.get_node("ScreenFade").get_amount())


## Os prédios num bairro diferente do que o GameCategories diz. Se não houver "count"
## portas de jogo pronto e "dark" portas para instalar (só na vila), devolve isso como erro.
func _wrong_buildings(city: Node, count: int, dark: int = 0) -> Array[String]:
	var wrong: Array[String] = []
	var total := 0
	var to_install := 0
	for child in _shells(city):
		if child.portal.get_state() == child.portal.State.READY:
			total += 1
		else:
			to_install += 1
		if child.category_id != root.get_node("GameCategories").get_category_id(child.game.app_id):
			wrong.append(String(child.name))
	if total != count or to_install != dark:
		wrong.append("são %d prédios e %d portas apagadas" % [total, to_install])
	return wrong


## A casca de cada jogo, na grade ou na vila do RPG (26.5): pelo grupo das portas.
func _shells(city: Node) -> Array:
	return get_nodes_in_group("game_portal").filter(func(p: Node) -> bool: return city.is_ancestor_of(p)) \
			.map(func(p: Node) -> Node: return p.get_parent())


func _in_home(home: Node, group: String) -> Node:
	return get_nodes_in_group(group).filter(func(node: Node) -> bool: return home.is_ancestor_of(node))[0]


# --- Ajudas --------------------------------------------------------------------------------

func _reload() -> void:
	owned.reload()
	await owned.loaded


## Espera a leitura que está no meio (sem ela, segue: quem confere é o teste).
func _finish_reading(node: Node) -> void:
	if node._task != -1:
		await node.loaded


## Troca a Steam por esta pasta e lê a conta dela do zero, com um OwnedGames novo.
func _use_steam(folder: String) -> void:
	client._backend = SteamClientTestLibrary.new(folder, "teste")
	library.reload()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CACHE))
	if owned != null:
		await process_frame  # não dá para apagar um nó de dentro do sinal dele
		owned.free()
	owned = load("res://autoload/owned_games.gd").new()
	root.add_child(owned)
	await owned.loaded


## Uma Steam pequena (só o Skyrim no disco) com estes arquivos no appcache.
func _use_files(files: Dictionary) -> void:
	_write_steam(files)
	await _use_steam(temp)


func _write_steam(files: Dictionary) -> void:
	_remove_folder(temp)
	DirAccess.make_dir_recursive_absolute(temp + "/steamapps")
	var manifest := "/steamapps/appmanifest_%d.acf" % SKYRIM
	_write(temp + manifest, _bytes(ProjectSettings.globalize_path(FIXTURE) + manifest))
	for file_name: String in files:
		DirAccess.make_dir_recursive_absolute((temp + "/appcache/" + file_name).get_base_dir())
		_write(temp + "/appcache/" + file_name, files[file_name])


func _steam_files(apps: Array[Dictionary], single: bool) -> Dictionary:
	# Do disco de verdade da fixture só o Skyrim está aqui; os outros 32 saem.
	var some: Array[Dictionary] = apps.filter(func(app: Dictionary) -> bool: return app["id"] >= 9000000 or app["id"] in [SKYRIM, 228980, DOWNLOADING])
	var files := {"packageinfo.vdf": generator.packageinfo_bytes(some)}
	if single:
		files["appinfo.vdf"] = generator.appinfo_file_bytes(some)
	else:
		for i: int in generator.CHUNKS:
			files["appinfo/appinfo_%02x.vdf" % i] = generator.appinfo_chunk_bytes(some, i)
	return files


func _broken(bytes: PackedByteArray, problem: String) -> PackedByteArray:
	var result := bytes.duplicate()
	match problem:
		"cortado":
			result = bytes.slice(0, bytes.size() * 2 / 3)
		"vazio":
			result = PackedByteArray()
		"número gigante":
			# O tamanho da tabela (pedaço), o lugar dela (arquivo único) ou o fim
			# da lista (packageinfo, que passa a pedir mais um pacote).
			if bytes.decode_u32(0) == VdfBinary.PACKAGEINFO_MAGIC:
				result.encode_u32(bytes.size() - 4, 0x7FFFFFFF)
			elif bytes.decode_u32(0) == VdfBinary.APPINFO_FILE_MAGIC:
				result.encode_s64(8, 0x7FFFFFFFFFFFFFFF)
			else:
				result.encode_u32(28, 0xFFFFFFFF)
		"versão nova":
			result.encode_u32(0, bytes.decode_u32(0) + 1)
	return result


func _with(files: Dictionary, file_name: String, bytes: PackedByteArray) -> Dictionary:
	var result := files.duplicate()
	result[file_name] = bytes
	return result


## Sem SteamID, sem caminho e sem nome de jogo da conta (num aviso) ou só sem os
## dois primeiros (no cache, que guarda os nomes).
func _is_clean(text: String) -> bool:
	for secret in SECRETS:
		if text.contains(secret):
			return false
	return not text.contains(temp.get_file()) and not text.contains(":/Users") and not text.contains("/home/") \
			and (text.begins_with("{") or not text.contains("Crônica"))


func _wanted(packages: PackedByteArray) -> Dictionary[int, bool]:
	var wanted: Dictionary[int, bool] = {}
	_check("o packageinfo é lido", VdfBinary.read_package_app_ids(packages, wanted))
	return wanted


func _wanted_set(ids: Array[int]) -> Dictionary:
	var result := {}
	for id in ids:
		result[id] = true
	return result


func _same(a: Dictionary, b: Dictionary) -> bool:
	return a.size() == b.size() and a.keys().all(func(key: int) -> bool: return a[key] == b.get(key))


func _ids() -> Array[int]:
	var ids: Array[int] = []
	for game: SteamGame in owned.get_games():
		ids.append(game.app_id)
	return ids


func _bytes(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path)


func _write(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


## Apaga a pasta temporária do teste (e só ela).
func _remove_folder(folder: String) -> void:
	if not folder.begins_with(temp) or not DirAccess.dir_exists_absolute(folder):
		return
	for child in DirAccess.get_directories_at(folder):
		_remove_folder(folder + "/" + child)
	for file_name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder + "/" + file_name)
	DirAccess.remove_absolute(folder)


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
