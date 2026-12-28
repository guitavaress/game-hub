class_name SteamClient
extends RefCounted
## SteamClient: a ÚNICA porta para perguntar coisas à Steam deste computador.
##
## NÃO é um autoload: as funções são "static", então qualquer script chama
## SteamClient.steam_path() sem instanciar nada.
##
## Os sistemas (SteamLibrary, GameLauncher, InstallWatch) perguntam "onde está a
## Steam?", "qual jogo está rodando?" e "o que está baixando?", sem saber de onde
## vem a resposta. Quem sabe é o backend do sistema operacional, escolhido uma
## vez só, quando o script carrega:
##   Windows: SteamClientWindows (registro do Windows);
##   Linux:   SteamClientLinux (pasta da Steam e processos em /proc);
##   outros:  SteamClientBackend (ainda sem suporte: a Steam não é encontrada).
##
## A Steam de TESTE (Fase Ambiente, E.9): se a variável de ambiente
## GAME_HUB_STEAM_ROOT existir, quem responde é o SteamClientTestLibrary, com
## aquela pasta no lugar da Steam do PC, em qualquer sistema. A bateria
## (tests/run_tests.sh) liga isso por padrão; no hub normal a variável não
## existe e nada muda. Este é o ÚNICO lugar que lê a variável: o GameArt e o
## StoreInfo perguntam uses_test_library() para não usar a rede.
##
## Código de sistema operacional (registro, tasklist, /proc...) fica só em
## autoload/platform/. Fora dessa pasta, ninguém o usa.

## A variável de ambiente da Steam de teste.
const TEST_LIBRARY_ENV: String = "GAME_HUB_STEAM_ROOT"

## O maior App ID possível: a Steam o guarda em 32 bits.
const MAX_APP_ID: int = 0xFFFFFFFF

## A pasta da Steam de teste ("" = a Steam de verdade). Lida uma vez só.
static var _test_root: String = OS.get_environment(TEST_LIBRARY_ENV).replace("\\", "/").trim_suffix("/")
static var _backend: SteamClientBackend = _create_backend(_test_root)


## true quando a Steam é a pasta de teste (GAME_HUB_STEAM_ROOT): os sistemas
## que baixariam algo da loja (GameArt, StoreInfo) ficam sem rede.
static func uses_test_library() -> bool:
	return not _test_root.is_empty()


## A pasta da Steam de teste, ou "" no hub normal.
static func test_library_root() -> String:
	return _test_root


## Nome do backend em uso ("windows", "nenhum"...).
static func platform_name() -> String:
	return _backend.platform_name()


## Pasta da Steam com barras "/" e sem "/" no fim, ou "" se não achar.
static func steam_path() -> String:
	return _backend.steam_path()


## "Account id" de quem está logado na Steam agora, ou 0 (ex.: Steam fechada).
static func active_account_id() -> int:
	return _backend.active_account_id()


## Os processos do jogo (no Linux, os reapers; no Windows, []).
static func game_process_ids(app_id: int) -> Array[int]:
	return _backend.game_process_ids(app_id)


## Estado da Steam agora (veja SteamClientBackend.read_state para as chaves).
## Pode rodar numa thread separada.
static func read_state(app_id: int, check_steam: bool) -> Dictionary:
	return _backend.read_state(app_id, check_steam)


## Pede à Steam para instalar um jogo. Quem mostra a janela, escolhe o disco e
## baixa é a Steam; o hub só sabe se o pedido saiu (OK) ou não.
## O número é conferido ANTES de ir para o endereço steam://.
static func request_install(app_id: int) -> Error:
	if app_id <= 0 or app_id > MAX_APP_ID:
		return ERR_INVALID_PARAMETER
	return _backend.request_install(app_id)


## Quais jogos a Steam está baixando ou atualizando agora: {app id: true/false}.
## O jogo que não aparece aqui é "não sei". Pode rodar numa thread separada.
static func read_updating() -> Dictionary[int, bool]:
	return _backend.read_updating()


## Um SteamID64 é um texto de 17 números, e mais nada.
static func is_steam_id(text: String) -> bool:
	if text.length() != 17:
		return false
	for letter in text:
		if letter < "0" or letter > "9":
			return false
	return true


## Abre a janela de conversa da Steam com este amigo. Nada é enviado.
## O número é conferido ANTES de ir para o endereço steam://, e nunca vai para o log.
static func open_chat(steam_id: String) -> bool:
	if not is_steam_id(steam_id):
		return false
	return _backend.open_chat(steam_id) == OK


## O backend para esta pasta de teste ("" = o do sistema operacional).
static func _create_backend(test_root: String) -> SteamClientBackend:
	var os_backend := _create_os_backend()
	if test_root.is_empty():
		return os_backend
	return SteamClientTestLibrary.new(test_root, os_backend.platform_name())


static func _create_os_backend() -> SteamClientBackend:
	match OS.get_name():
		"Windows":
			return SteamClientWindows.new()
		"Linux":
			return SteamClientLinux.new()
	return SteamClientBackend.new()
