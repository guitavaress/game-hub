class_name SteamClientBackend
extends RefCounted
## O "contrato" que cada sistema operacional cumpre para falar com a Steam.
##
## Cada sistema tem o seu arquivo, que estende este:
##   SteamClientWindows: registro do Windows (reg query) e tasklist.
##   SteamClientLinux:   pasta da Steam e processos em /proc.
##
## Esta versão base é a de um sistema ainda sem suporte: ela nunca acha a Steam.
## Ninguém usa os backends direto; todo mundo passa pelo SteamClient.


## Nome curto do backend (para testes e mensagens de depuração).
func platform_name() -> String:
	return "nenhum"


## Pasta da Steam com barras "/" e sem "/" no fim, ou "" se não achar.
func steam_path() -> String:
	return ""


## "Account id" (número curto da conta) de quem está logado agora, ou 0.
func active_account_id() -> int:
	return 0


## Os processos que a Steam abriu para esse jogo, se o sistema souber dizer
## (no Linux, os "reaper"; a janela do jogo é de um processo "filho" deles).
## Aqui: [] (no Windows não precisamos disso).
func game_process_ids(_app_id: int) -> Array[int]:
	return [] as Array[int]


## Estado da Steam agora. Roda numa thread separada (não mexa em nós aqui!).
##   running_app_id: o jogo que a Steam diz estar rodando (0 = nenhum);
##   steam_running:  a Steam está aberta? (só é conferido com check_steam = true);
##   app_running / app_updating: o jogo "app_id" está rodando / atualizando?
func read_state(_app_id: int, _check_steam: bool) -> Dictionary:
	return {
		"running_app_id": 0,
		"steam_running": false,
		"app_running": false,
		"app_updating": false,
	}


## Abre a janela "Instalar" da Steam. O endereço steam:// é o mesmo em todos os
## sistemas. O SteamClient já conferiu o número.
func request_install(app_id: int) -> Error:
	return OS.shell_open("steam://install/%d" % app_id)


## Abre a conversa com um amigo. Como o de instalar, o endereço é o mesmo em
## todos os sistemas. O SteamClient já conferiu o SteamID.
func open_chat(steam_id: String) -> Error:
	return OS.shell_open("steam://friends/message/%s" % steam_id)


## Quais jogos a Steam está baixando ou atualizando agora: {app id: true/false}.
## Um jogo fora da lista é "não sei". Roda numa thread separada.
func read_updating() -> Dictionary[int, bool]:
	return {} as Dictionary[int, bool]
