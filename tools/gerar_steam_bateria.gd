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
##   loja.json: as tags de cada jogo, no formato do cache do StoreInfo.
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
	print("Steam de teste gerada em ", out)
	quit()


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
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("não consegui escrever %s" % path)
		return
	file.store_string(text)
	file.close()
