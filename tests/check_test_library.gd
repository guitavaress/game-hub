extends SceneTree
## A Steam de TESTE da bateria (Fase Ambiente, E.9).
##
## Confere que:
##   A. com a pasta de teste, o SteamClient e o SteamLibrary enxergam SÓ ela:
##      os jogos dela, as horas da conta de mentira, nenhum jogo rodando;
##   B. sem a pasta (o hub normal), o backend é o do sistema, como antes;
##   C. com uma pasta vazia ou que não existe, a Steam não é achada: nada cai
##      de volta na Steam deste PC;
##   D. o que este processo recebeu do run_tests.sh: com a variável, a loja e as
##      capas ficam sem rede; com --biblioteca-real, tudo como antes.
## Os casos A, B e C trocam o backend só neste processo, sem variável de
## ambiente, então rodam iguais com e sem --biblioteca-real. Nada da Steam de
## verdade é impresso (nem pasta, nem conta, nem jogo).

const FIXTURE := "res://tests/fixtures/steam_bateria"
## Os apps da fixture que são jogos instalados (tools/gerar_steam_bateria.gd).
const GAMES: Array[int] = [2379780, 489830, 391540, 892970, 413150, 367520, 753640, 1135690, 252950, 590380, 431730,
		646570, 1102190, 632470, 292030, 1245620, 264710, 381210, 1966720, 105600, 255710, 294100, 427520,
		1145360, 268910, 504230, 1794680, 1172470, 400, 1868140, 945360, 244210, 289070]
const TOOL := 228980          # ferramenta da Steam: fica fora da lista
const DOWNLOADING := 620      # baixando: não conta como instalado
## O SteamID64 da conta de mentira (base + 4000000000).
const FAKE_STEAM_ID := "76561201960265728"
const EXPECTED_BACKEND: Dictionary = {"Windows": "windows", "Linux": "linux"}

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var client: GDScript = load("res://autoload/platform/steam_client.gd")
	var library: Node = root.get_node("SteamLibrary")
	var categories: Node = root.get_node("GameCategories")
	var saved_backend = client._backend
	var os_name: String = EXPECTED_BACKEND.get(OS.get_name(), "nenhum")
	var fixture := ProjectSettings.globalize_path(FIXTURE)

	print("== A. a pasta de teste ==")
	var test_backend = client._create_backend(fixture)
	_check("é o backend de teste", test_backend is SteamClientTestLibrary)
	_check("o platform_name continua o do sistema ('%s')" % os_name, test_backend.platform_name() == os_name)
	client._backend = test_backend
	library.reload()
	library.reload_playtimes()
	_check("steam_path é a fixture", library.get_steam_path() == fixture.trim_suffix("/"))
	_check("uma biblioteca só (a da fixture)", library.get_library_folders() == PackedStringArray([fixture.trim_suffix("/")]))
	var ids: Array[int] = []
	for game: SteamGame in library.get_installed_games():
		ids.append(game.app_id)
	ids.sort()
	var expected := GAMES.duplicate()
	expected.sort()
	print("   jogos: ", ids)
	_check("os %d jogos da fixture, e só eles" % GAMES.size(), ids == expected)
	_check("a ferramenta da Steam ficou de fora", library.get_game(TOOL) == null)
	_check("o app baixando não está instalado", not library.is_installed(DOWNLOADING) and library.is_installed(GAMES[0]))
	_check("a conta é a de mentira", library.get_current_steam_id() == FAKE_STEAM_ID)
	_check("as horas vêm da fixture (Skyrim: 300 h)", library.get_playtime_minutes(489830) == 18000)
	_check("Aseprite sem horas", library.get_playtime_minutes(431730) == 0)
	var state: Dictionary = client.read_state(2379780, true)
	_check("Steam aberta e nenhum jogo rodando", state.get("running_app_id") == 0 and state.get("steam_running") == true
			and state.get("app_running") == false and state.get("app_updating") == false)
	_check("nenhum processo de jogo", client.game_process_ids(2379780).is_empty())
	_check("a conta ativa é 0 (vem do loginusers.vdf)", client.active_account_id() == 0)
	_check("o loja.json tem as tags de todos os jogos", FileAccess.file_exists(fixture.path_join("loja.json"))
			and _store_ids(fixture).size() == GAMES.size())
	var art_ok := true
	for app_id in GAMES:
		var folder := fixture.path_join("appcache/librarycache/%d" % app_id)
		for file in ["library_600x900.jpg", "library_hero.jpg", "logo.png"]:
			if Image.load_from_file(folder.path_join(file)) == null:
				art_ok = false
	_check("capa, hero e logo de cada jogo abrem", art_ok)

	print("== B. sem a pasta de teste (o hub normal) ==")
	var os_backend = client._create_backend("")
	_check("o backend é o do sistema ('%s')" % os_name, not os_backend is SteamClientTestLibrary
			and os_backend.platform_name() == os_name)
	_check("e não é a fixture", os_backend.steam_path() != fixture.trim_suffix("/"))

	print("== C. pasta vazia ou que não existe ==")
	var empty_dir := OS.get_temp_dir().path_join("game_hub_steam_vazia_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(empty_dir)
	for folder in [empty_dir, empty_dir.path_join("nao_existe")]:
		client._backend = client._create_backend(folder)
		library.reload()
		library.reload_playtimes()
		_check("%s: Steam não achada e nenhum jogo" % folder.get_file(), library.get_steam_path().is_empty()
				and library.get_installed_games().is_empty() and library.get_current_steam_id().is_empty()
				and library.get_playtime_minutes(489830) == -1)
	DirAccess.remove_absolute(empty_dir)

	client._backend = saved_backend
	library.reload()
	library.reload_playtimes()

	print("== D. este processo ==")
	var env := OS.get_environment(client.TEST_LIBRARY_ENV)
	var art: Node = root.get_node("GameArt")
	var store: Node = root.get_node("StoreInfo")
	if env.is_empty():
		print("   sem a variável (--biblioteca-real)")
		_check("a Steam do sistema", not client.uses_test_library() and not saved_backend is SteamClientTestLibrary)
		_check("downloads ligados e loja online", art.allow_downloads and not store._offline)
	else:
		print("   com a variável (a bateria)")
		_check("a variável aponta para a fixture", _same_path(client.test_library_root(), fixture))
		_check("o backend é o de teste", client.uses_test_library() and saved_backend is SteamClientTestLibrary)
		_check("o GameArt não baixa nada", not art.allow_downloads)
		_check("o StoreInfo está sem rede e leu o loja.json", store._offline and store.has_info(892970))
		_check("o Valheim é da Sobrevivência", categories.get_category_id(892970) == "sobrevivencia")
		_check("o Balatro é das Cartas", categories.get_category_id(2379780) == "cartas")
		_check("o Aseprite é de Outros", categories.get_category_id(431730) == "outros")
		var before: Vector2i = store.get_progress()
		store.fetch([9999999] as Array[int])
		_check("fetch de jogo sem tags não chama a loja", not store.is_fetching() and store.get_progress() == before)

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## Mesma pasta? (No Windows, sem diferença de maiúsculas: "C:/" e "c:/".)
func _same_path(a: String, b: String) -> bool:
	a = a.simplify_path().trim_suffix("/")
	b = b.simplify_path().trim_suffix("/")
	return a.to_lower() == b.to_lower() if OS.get_name() == "Windows" else a == b


func _store_ids(fixture: String) -> Array:
	var json: Variant = JSON.parse_string(FileAccess.get_file_as_string(fixture.path_join("loja.json")))
	return (json as Dictionary).keys() if json is Dictionary else []


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
