extends SceneTree
## Gera a Steam de TESTE da bateria (Fase Ambiente, E.9) em
## tests/fixtures/steam_bateria/. Rodado à mão, só quando a lista mudar:
##
##   godot --headless --path . -s tools/gerar_steam_bateria.gd
##
## O que sai (tudo inventado, a partir da tabela GAMES abaixo):
##   steamapps/libraryfolders.vdf e um appmanifest_<id>.acf por app;
##   config/loginusers.vdf: uma conta de MENTIRA (ACCOUNT_ID, um número alto
##     que a Steam ainda não deu a ninguém);
##   userdata/<conta>/config/localconfig.vdf: as horas jogadas de cada jogo;
##   appcache/librarycache/<id>/: capa (600x900), hero e logo, de cor lisa;
##   loja.json: as tags de cada jogo, no formato do cache do StoreInfo;
##   appcache/packageinfo.vdf e appinfo: a CONTA de mentira (Fase 26.2), com os
##     jogos de cima e os inventados de account_apps(). O appinfo sai nos dois
##     formatos da Steam: a pasta appinfo/ (a nova, que o hub prefere) e o
##     appinfo.vdf (a antiga). O check_owned_games usa as mesmas funções.
##
## Só nomes e App IDs públicos de jogos. Nada vem do PC de quem roda: nenhum
## arquivo da Steam de verdade é lido. O LEIA.md da pasta é escrito à mão.

const OUT_DIR: String = "res://tests/fixtures/steam_bateria"
## Conta de mentira: account id alto (a Steam ainda não chegou nele). O
## SteamID64 sai dele somado à base do SteamLibrary (lida de lá, não repetida).
const ACCOUNT_ID: int = 4000000000
## "Buscado" em 2100: o StoreInfo nunca acha as tags velhas.
const STORE_FETCHED: int = 4102444800
## Base da "última vez jogado" (2026-11-01); cada jogo soma alguns dias.
const LAST_PLAYED_BASE: int = 1793491200

## Os apps inventados da conta começam aqui. Longe dos 9000000 da FakeLibrary
## (tests/fake_library.gd), para os dois não se misturarem.
const INVENTED_ID: int = 9500001
## RPGs inventados. Com os 5 do disco, passam das 24 casas da vila (Fase 26).
const INVENTED_RPGS: int = 26
## Pedaços do appinfo novo. A Steam faz 256; aqui bastam 5, e o último fica vazio.
const CHUNKS: int = 5
## Apps com um papel especial no teste.
const HIDDEN_CANDIDATE_ID: int = 9500201
const UNTAGGED_ID: int = 9500202
const NOT_IN_ACCOUNT_ID: int = 9500301
const UNKNOWN_TO_STEAM_ID: int = 9500302

## Os apps da Steam de teste. "district" é só para escolher a cor das imagens
## (o bairro de verdade sai das tags, pelo GameCategories). "state" 4 =
## instalado; outro valor = baixando (o SteamLibrary ignora). "art" = false:
## sem capa nem tags (ferramenta da Steam ou app não instalado).
const GAMES: Array[Dictionary] = [
	{"id": 2379780, "name": "Balatro", "tags": [1091588, 1666, 32322, 492], "minutes": 4200, "district": "cartas"},
	{"id": 489830, "name": "The Elder Scrolls V: Skyrim Special Edition", "tags": [122, 1695, 4231, 4182], "minutes": 18000, "district": "rpg"},
	{"id": 391540, "name": "Undertale", "tags": [122, 492, 1742], "minutes": 600, "district": "rpg"},
	{"id": 892970, "name": "Valheim", "tags": [1100689, 1662, 1695, 3859], "minutes": 6000, "district": "sobrevivencia"},
	{"id": 413150, "name": "Stardew Valley", "tags": [87918, 10235, 597, 3964], "minutes": 9000, "district": "simulacao"},
	{"id": 367520, "name": "Hollow Knight", "tags": [1628, 19, 492], "minutes": 2400, "district": "acao"},
	{"id": 753640, "name": "Outer Wilds", "tags": [3834, 21, 5716], "minutes": 1200, "district": "aventura"},
	{"id": 1135690, "name": "Unpacking", "tags": [1654, 597, 1664], "minutes": 240, "district": "casual"},
	{"id": 252950, "name": "Rocket League", "tags": [699, 701, 3859], "minutes": 3000, "district": "esportes"},
	{"id": 590380, "name": "Into the Breach", "tags": [1676, 9, 492], "minutes": 900, "district": "estrategia"},
	{"id": 431730, "name": "Aseprite", "tags": [87, 84], "minutes": 0, "district": "outros"},
	# Mais jogos, para a cidade ter ruas, postes e prédios variados (o
	# check_variants e o check_night_life precisam de uma cidade cheia).
	# Cuidado ao escolher: o check_phase5 usa o CS2 (730) como jogo NÃO
	# instalado, e o check_search espera o Balatro primeiro no "bal".
	{"id": 646570, "name": "Slay the Spire", "tags": [1091588, 1666, 492], "minutes": 1500, "district": "cartas"},
	{"id": 1102190, "name": "Monster Train", "tags": [1091588, 32322], "minutes": 0, "district": "cartas"},
	{"id": 632470, "name": "Disco Elysium", "tags": [4474, 122, 1742], "minutes": 7200, "district": "rpg"},
	{"id": 292030, "name": "The Witcher 3: Wild Hunt", "tags": [122, 4231, 1695], "minutes": 5400, "district": "rpg"},
	{"id": 1245620, "name": "ELDEN RING", "tags": [29482, 122, 1695], "minutes": 3600, "district": "rpg"},
	{"id": 264710, "name": "Subnautica", "tags": [1100689, 1662, 1695], "minutes": 2000, "district": "sobrevivencia"},
	{"id": 381210, "name": "Dead by Daylight", "tags": [1667, 1662, 3859], "minutes": 300, "district": "sobrevivencia"},
	{"id": 1966720, "name": "Lethal Company", "tags": [1667, 3859], "minutes": 0, "district": "sobrevivencia"},
	{"id": 105600, "name": "Terraria", "tags": [1662, 3810, 3859], "minutes": 4800, "district": "sobrevivencia"},
	{"id": 255710, "name": "Cities: Skylines", "tags": [4328, 599], "minutes": 2600, "district": "simulacao"},
	{"id": 294100, "name": "RimWorld", "tags": [220585, 599, 9], "minutes": 3300, "district": "simulacao"},
	{"id": 427520, "name": "Factorio", "tags": [255534, 599], "minutes": 0, "district": "simulacao"},
	{"id": 1145360, "name": "Hades", "tags": [42804, 19, 492], "minutes": 2100, "district": "acao"},
	{"id": 268910, "name": "Cuphead", "tags": [1625, 19], "minutes": 420, "district": "acao"},
	{"id": 504230, "name": "Celeste", "tags": [1625, 492], "minutes": 780, "district": "acao"},
	{"id": 1794680, "name": "Vampire Survivors", "tags": [42804, 19], "minutes": 1300, "district": "acao"},
	{"id": 1172470, "name": "Apex Legends", "tags": [1663, 19, 3859], "minutes": 0, "district": "acao"},
	{"id": 400, "name": "Portal", "tags": [1664, 21], "minutes": 360, "district": "aventura"},
	{"id": 1868140, "name": "DAVE THE DIVER", "tags": [21, 3834], "minutes": 0, "district": "aventura"},
	{"id": 945360, "name": "Among Us", "tags": [597, 3859], "minutes": 120, "district": "casual"},
	{"id": 244210, "name": "Assetto Corsa", "tags": [699, 701], "minutes": 0, "district": "esportes"},
	{"id": 289070, "name": "Sid Meier's Civilization VI", "tags": [1741, 9], "minutes": 6600, "district": "estrategia"},
	# Ferramenta da Steam: o SteamLibrary a tira da lista.
	{"id": 228980, "name": "Steamworks Common Redistributables", "art": false},
	# Baixando (StateFlags sem o bit 4): não conta como instalado.
	{"id": 620, "name": "Portal 2", "state": 1026, "art": false},
]

## Cor de cada bairro nas imagens (só para os prédios não ficarem iguais).
const COLORS: Dictionary = {
	"cartas": Color("#c0392b"), "rpg": Color("#8e44ad"), "sobrevivencia": Color("#556b2f"),
	"simulacao": Color("#27ae60"), "acao": Color("#d35400"), "aventura": Color("#2980b9"),
	"casual": Color("#f1c40f"), "esportes": Color("#16a085"), "estrategia": Color("#7f8c8d"),
	"outros": Color("#34495e"),
}


func _initialize() -> void:
	var out := ProjectSettings.globalize_path(OUT_DIR)
	for sub in ["steamapps", "config", "userdata/%d/config" % ACCOUNT_ID, "appcache/librarycache"]:
		DirAccess.make_dir_recursive_absolute(out.path_join(sub))
	_write(out.path_join(".gdignore"), "")
	_write(out.path_join("steamapps/libraryfolders.vdf"), _library_folders())
	_write(out.path_join("config/loginusers.vdf"), _login_users())
	_write(out.path_join("userdata/%d/config/localconfig.vdf" % ACCOUNT_ID), _local_config())
	var store := {}
	for i in GAMES.size():
		var game: Dictionary = GAMES[i]
		_write(out.path_join("steamapps/appmanifest_%d.acf" % game["id"]), _manifest(game, i))
		if game.get("art", true):
			_write_art(out.path_join("appcache/librarycache/%d" % game["id"]), COLORS[game["district"]])
			store[str(game["id"])] = {"fetched": STORE_FETCHED, "tags": game["tags"],
					"capsule": "", "capsule_2x": "", "hero": "", "header": ""}
	_write(out.path_join("loja.json"), JSON.stringify(store, "\t", false) + "\n")
	var apps := account_apps()
	_write_bytes(out.path_join("appcache/packageinfo.vdf"), packageinfo_bytes(apps))
	_write_bytes(out.path_join("appcache/appinfo.vdf"), appinfo_file_bytes(apps))
	DirAccess.make_dir_recursive_absolute(out.path_join("appcache/appinfo"))
	for i in CHUNKS:
		_write_bytes(out.path_join("appcache/appinfo/appinfo_%02x.vdf" % i), appinfo_chunk_bytes(apps, i))
	print("Steam de teste gerada em ", out)
	quit()


## Tudo o que a Steam de teste conhece. "type" é o da Steam; "owned" = false: a
## Steam conhece o app, mas ele não é da conta; "info" = false: o contrário.
static func account_apps() -> Array[Dictionary]:
	var apps: Array[Dictionary] = []
	for game in GAMES:
		var type := "game"
		if game["id"] == 228980:
			type = "config"
		elif game["id"] == 431730:
			type = "application"  # o Aseprite é um programa: só aparece por estar no disco
		apps.append({"id": game["id"], "name": game["name"], "type": type, "tags": game.get("tags", [])})
	for i in INVENTED_RPGS:
		apps.append({"id": INVENTED_ID + i, "name": "Crônica Inventada %02d" % (i + 1), "type": "game", "tags": [122, 492]})
	apps.append_array([
		{"id": 9500101, "name": "Ação de Mentira", "type": "Game", "tags": [19, 122]},
		{"id": 9500102, "name": "日本のゲーム", "type": "game", "tags": [9]},
		{"id": HIDDEN_CANDIDATE_ID, "name": "Jogo para Esconder", "type": "game", "tags": [122]},
		{"id": UNTAGGED_ID, "name": "Jogo sem Tag", "type": "game"},
		# Daqui para baixo, nada pode aparecer na lista de jogos.
		{"id": 9500211, "name": "Crônica Inventada 01: Expansão", "type": "dlc", "tags": [122]},
		{"id": 9500212, "name": "Editor de Mentira", "type": "tool"},
		{"id": 9500213, "name": "Demonstração de Mentira", "type": "demo", "tags": [122]},
		{"id": 9500214, "name": "Trilha de Mentira", "type": "music"},
		{"id": 9500215, "name": "Crônica Inventada Dedicated Server", "type": "game"},
		{"id": 9500216, "name": "Crônica Inventada Soundtrack", "type": "game"},
		{"id": 9500217, "name": "Proton Inventado", "type": "game"},
		{"id": 9500218, "name": "", "type": "game", "tags": [122]},
		{"id": 9500219},
		{"id": NOT_IN_ACCOUNT_ID, "name": "Jogo de Outra Conta", "type": "game", "tags": [122], "owned": false},
		{"id": UNKNOWN_TO_STEAM_ID, "info": false},
	] as Array[Dictionary])
	return apps


## O packageinfo.vdf: um pacote a cada 7 apps, com o primeiro app repetido no
## pacote seguinte (na Steam, um jogo pode vir em vários pacotes).
static func packageinfo_bytes(apps: Array[Dictionary]) -> PackedByteArray:
	var file := StreamPeerBuffer.new()
	file.put_u32(VdfBinary.PACKAGEINFO_MAGIC)
	file.put_u32(1)
	var owned: Array = apps.filter(func(app: Dictionary) -> bool: return app.get("owned", true))
	for from in range(0, owned.size(), 7):
		var id := from / 7
		var app_ids := {}
		for app: Dictionary in owned.slice(maxi(from - 1, 0), from + 7):
			app_ids[str(app_ids.size())] = int(app["id"])
		file.put_u32(id)
		_put_zeros(file, VdfBinary.PACKAGE_HEADER_SIZE)
		_put_block(file, {str(id): {"packageid": id, "billingtype": 10, "appids": app_ids, "extended": {"note": "teste"}}}, null)
	file.put_u32(VdfBinary.PACKAGES_END)
	return file.data_array


## O appinfo.vdf antigo: os apps e, no fim, a tabela de textos.
static func appinfo_file_bytes(apps: Array[Dictionary]) -> PackedByteArray:
	var file := StreamPeerBuffer.new()
	var keys: Array[String] = []
	file.put_u32(VdfBinary.APPINFO_FILE_MAGIC)
	file.put_u32(1)
	file.put_64(0)  # onde a tabela começa: só se sabe no fim
	for app in apps:
		if not app.get("info", true):
			continue
		var data := _app_data(app, keys)
		file.put_u32(app["id"])
		file.put_u32(VdfBinary.FILE_APP_HEADER_SIZE + data.size())
		_put_zeros(file, VdfBinary.FILE_APP_HEADER_SIZE)
		file.put_data(data)
	file.put_u32(0)
	var table := file.get_position()
	file.put_u32(keys.size())
	file.put_data(_table(keys))
	file.seek(8)
	file.put_64(table)
	return file.data_array


## Um pedaço do appinfo novo: cabeçalho, índice, tabela de textos e apps. O
## último dos CHUNKS fica vazio, como acontece na Steam.
static func appinfo_chunk_bytes(apps: Array[Dictionary], index: int) -> PackedByteArray:
	var keys: Array[String] = []
	var table_of_apps := StreamPeerBuffer.new()
	var all_data := StreamPeerBuffer.new()
	var count := 0
	for app in apps:
		if not app.get("info", true) or int(app["id"]) % (CHUNKS - 1) != index:
			continue
		var data := _app_data(app, keys)
		# O resto da linha varia de tamanho (64, 66 ou 68 bytes na Steam).
		var extra := 64 + 2 * (count % 3)
		table_of_apps.put_u32(app["id"])
		table_of_apps.put_u32(all_data.get_position())
		table_of_apps.put_u32(VdfBinary.CHUNK_APP_HEADER_SIZE + data.size())
		table_of_apps.put_u32(extra)
		_put_zeros(table_of_apps, extra)
		_put_zeros(all_data, VdfBinary.CHUNK_APP_HEADER_SIZE)
		all_data.put_data(data)
		count += 1
	var file := StreamPeerBuffer.new()
	var table := _table(keys)
	for number: int in [VdfBinary.APPINFO_CHUNK_MAGIC, 1, index, CHUNKS, count, table_of_apps.get_size(),
			keys.size(), table.size(), all_data.get_size(), 0, 0]:
		file.put_u32(number)
	file.put_data(table_of_apps.data_array)
	file.put_data(table)
	file.put_data(all_data.data_array)
	return file.data_array


static func _app_data(app: Dictionary, keys: Array[String]) -> PackedByteArray:
	var info := {"appid": int(app["id"])}
	if app.has("type"):
		# De trás para a frente: quem manda é o número do voto, e não a posição.
		var tags := {}
		var votes: Array = app.get("tags", [])
		for i in range(votes.size() - 1, -1, -1):
			tags[str(i)] = int(votes[i])
		var common := {"name": app["name"], "type": app["type"], "store_tags": tags, "review_score": 0.5}
		info["common"] = common
		info["extended"] = {"developer": "Estúdio de Mentira"}
	var data := StreamPeerBuffer.new()
	_put_block(data, {"appinfo": info}, keys)
	return data.data_array


## Escreve um bloco no formato binário da Valve. "keys" é a tabela de textos (o
## nome vira um número dela); null = o nome vai escrito.
static func _put_block(file: StreamPeerBuffer, block: Dictionary, keys: Variant) -> void:
	for key: String in block:
		var value: Variant = block[key]
		file.put_u8({TYPE_DICTIONARY: VdfBinary.TYPE_BLOCK, TYPE_STRING: VdfBinary.TYPE_TEXT,
				TYPE_INT: VdfBinary.TYPE_INT32, TYPE_FLOAT: VdfBinary.TYPE_FLOAT}[typeof(value)])
		if keys == null:
			_put_text(file, key)
		else:
			if not keys.has(key):
				keys.append(key)
			file.put_u32(keys.find(key))
		match typeof(value):
			TYPE_DICTIONARY: _put_block(file, value, keys)
			TYPE_STRING: _put_text(file, value)
			TYPE_INT: file.put_32(value)
			TYPE_FLOAT: file.put_float(value)
	file.put_u8(VdfBinary.TYPE_END)


static func _table(keys: Array[String]) -> PackedByteArray:
	var table := StreamPeerBuffer.new()
	for key in keys:
		_put_text(table, key)
	return table.data_array


static func _put_text(file: StreamPeerBuffer, text: String) -> void:
	file.put_data(text.to_utf8_buffer())
	file.put_u8(0)


static func _put_zeros(file: StreamPeerBuffer, count: int) -> void:
	for i in count:
		file.put_u8(0)


func _library_folders() -> String:
	# Sem "path": a pasta da própria Steam já entra como biblioteca (o
	# SteamLibrary a põe primeiro), e um caminho absoluto aqui seria do PC.
	var apps := ""
	for game in GAMES:
		apps += "\t\t\t\"%d\"\t\t\"%d\"\n" % [game["id"], 1000000]
	return "\"libraryfolders\"\n{\n\t\"0\"\n\t{\n\t\t\"label\"\t\t\"\"\n\t\t\"apps\"\n\t\t{\n%s\t\t}\n\t}\n}\n" % apps


func _manifest(game: Dictionary, index: int) -> String:
	var folder: String = String(game["name"]).replace(":", "")
	return ("\"AppState\"\n{\n\t\"appid\"\t\t\"%d\"\n\t\"universe\"\t\t\"1\"\n\t\"name\"\t\t\"%s\"\n"
			+ "\t\"StateFlags\"\t\t\"%d\"\n\t\"installdir\"\t\t\"%s\"\n\t\"LastUpdated\"\t\t\"%d\"\n"
			+ "\t\"LastPlayed\"\t\t\"%d\"\n\t\"SizeOnDisk\"\t\t\"%d\"\n}\n") % [
			game["id"], game["name"], game.get("state", 4), folder, LAST_PLAYED_BASE,
			_last_played(game, index), 1000000 * (index + 1)]


func _login_users() -> String:
	return ("\"users\"\n{\n\t\"%d\"\n\t{\n\t\t\"AccountName\"\t\t\"conta_de_teste\"\n"
			+ "\t\t\"PersonaName\"\t\t\"Conta de Teste\"\n\t\t\"MostRecent\"\t\t\"1\"\n"
			+ "\t\t\"Timestamp\"\t\t\"%d\"\n\t}\n}\n") % [_steam_id64_base() + ACCOUNT_ID, LAST_PLAYED_BASE]


func _steam_id64_base() -> int:
	return load("res://autoload/steam_library.gd").STEAM_ID64_BASE


func _local_config() -> String:
	var apps := ""
	for i in GAMES.size():
		var game: Dictionary = GAMES[i]
		if not game.has("minutes"):
			continue
		apps += "\t\t\t\t\t\"%d\"\n\t\t\t\t\t{\n\t\t\t\t\t\t\"LastPlayed\"\t\t\"%d\"\n\t\t\t\t\t\t\"Playtime\"\t\t\"%d\"\n\t\t\t\t\t}\n" % [
				game["id"], _last_played(game, i), game["minutes"]]
	return ("\"UserLocalConfigStore\"\n{\n\t\"Software\"\n\t{\n\t\t\"Valve\"\n\t\t{\n\t\t\t\"Steam\"\n\t\t\t{\n"
			+ "\t\t\t\t\"apps\"\n\t\t\t\t{\n%s\t\t\t\t}\n\t\t\t}\n\t\t}\n\t}\n}\n") % apps


## Quem tem horas foi jogado há alguns dias (um por jogo); quem não tem, nunca.
func _last_played(game: Dictionary, index: int) -> int:
	return LAST_PLAYED_BASE + index * 86400 if int(game.get("minutes", 0)) > 0 else 0


## Capa em pé (600x900, sem pedir a versão HD), hero (960x310) e logo (PNG
## transparente), cada um de uma cor lisa com uma faixa mais clara.
func _write_art(folder: String, color: Color) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	_flat(600, 900, color, false).save_jpg(folder.path_join("library_600x900.jpg"), 0.6)
	_flat(960, 310, color.darkened(0.35), false).save_jpg(folder.path_join("library_hero.jpg"), 0.6)
	_flat(400, 150, color.lightened(0.4), true).save_png(folder.path_join("logo.png"))


func _flat(width: int, height: int, color: Color, transparent: bool) -> Image:
	var image := Image.create_empty(width, height, false, Image.FORMAT_RGBA8 if transparent else Image.FORMAT_RGB8)
	image.fill(Color(0, 0, 0, 0) if transparent else color)
	var band := Rect2i(width / 8, height * 2 / 5, width * 3 / 4, height / 5)
	image.fill_rect(band, color.lightened(0.3) if not transparent else color)
	return image


func _write(path: String, text: String) -> void:
	_write_bytes(path, text.to_utf8_buffer())


func _write_bytes(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("não consegui escrever %s" % path)
		return
	file.store_buffer(bytes)
	file.close()
