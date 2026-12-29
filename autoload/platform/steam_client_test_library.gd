class_name SteamClientTestLibrary
extends SteamClientBackend
## A Steam de TESTE (Fase Ambiente, E.9): uma pasta fixa no lugar da Steam do PC.
##
## Só entra quando a variável de ambiente GAME_HUB_STEAM_ROOT existe (o
## tests/run_tests.sh a liga, apontando para tests/fixtures/steam_bateria). No
## hub normal a variável não existe, e quem responde é o backend do sistema.
##
## O que cada pergunta responde aqui:
##   steam_path:        a pasta da variável (se tiver steamapps/), e NUNCA a
##                      Steam do PC: pasta errada ou vazia = "Steam não achada";
##   active_account_id: 0, como a Steam fechada. A conta vem do
##                      config/loginusers.vdf da própria pasta (uma conta de
##                      mentira), então as horas vêm do userdata/ dela;
##   read_state:        a Steam está aberta e nenhum jogo roda. Os testes que
##                      abrem jogos trocam o leitor de estado do GameLauncher;
##   game_process_ids:  nenhum processo;
##   request_install:   só ANOTA o pedido. O steam:// nunca é aberto daqui, então
##                      nenhum teste pede um download de verdade;
##   open_chat:         só ANOTA o pedido, como o de instalar;
##   read_updating:     o que o teste puser em "updating" (vazio = "não sei").
## O registro do Windows e o /proc nunca são lidos.

## Só os testes usam: os pedidos de instalação e de conversa recebidos, e quem está baixando.
var install_requests: Array[int] = []
var chat_requests: Array[String] = []
var updating: Dictionary[int, bool] = {}

var _root: String
var _os_name: String


## root: a pasta de mentira; os_name: o nome do backend do sistema (o
## platform_name continua dizendo em que sistema o hub roda).
func _init(root: String, os_name: String) -> void:
	_root = root.replace("\\", "/").trim_suffix("/")
	_os_name = os_name


func platform_name() -> String:
	return _os_name


func steam_path() -> String:
	if not _root.is_empty() and DirAccess.dir_exists_absolute(_root + "/steamapps"):
		return _root
	return ""


func active_account_id() -> int:
	return 0


func game_process_ids(_app_id: int) -> Array[int]:
	return [] as Array[int]


func read_state(_app_id: int, _check_steam: bool) -> Dictionary:
	return {
		"running_app_id": 0,
		"steam_running": true,
		"app_running": false,
		"app_updating": false,
	}


func request_install(app_id: int) -> Error:
	install_requests.append(app_id)
	return OK


func open_chat(steam_id: String) -> Error:
	chat_requests.append(steam_id)
	return OK


func read_updating() -> Dictionary[int, bool]:
	return updating
