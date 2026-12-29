extends SceneTree
## A porta acesa e a porta apagada (Fase 26.6): o GamePortal com estado.
##
## O jogador de verdade anda, olha e segura o botão numa porta sozinha no vazio. A Steam
## é uma pasta inventada: o teste escreve o manifesto que a Steam escreveria, manda o
## InstallWatch olhar e vê o que a porta faz. Assim cada caminho até um estado (pedido
## daqui, começado na Steam, cancelado, desinstalado, terminado com o hub dormindo) passa
## pelo código de verdade.
##
## Nenhum endereço steam:// é aberto: o pedido de instalação é só anotado pelo
## SteamClientTestLibrary, e o de abrir o jogo, pelo url_opener falso.
##
## Um caso só: ... -s res://tests/check_portal_state.gd -- pronto

const CONFIG := "user://config.cfg"
const GAME := 990010          # ids e nomes inventados
const OTHER := 990020
const GAME_NAME := "Aventura Inventada"
const START := 1790000000.0
const TOTAL := 1000000000     # 1 GB: 80 Mbps dão 1% por segundo
const QUEUED_FLAGS := 2
const STARTED_FLAGS := 1026
const READY_FLAGS := 4
## O tempo do jogo corre mais rápido que o do relógio: os mesmos segundos, menos espera.
const TIME_SCALE := 3.0
const HOLD := "Segure E para instalar"
const SUMMARIES := """{"response":{"players":[
 {"steamid":"76561190000000001","personaname":"Ana","personastate":1,"gameid":"990010"}]}}"""


## Uma Steam que não aceita o pedido.
class BrokenSteam extends SteamClientTestLibrary:
	func request_install(_app_id: int) -> Error:
		return ERR_CANT_OPEN


const At := preload("res://tests/friends_at.gd")

var failures := 0
var folder: String
var now := START
var backend: SteamClientTestLibrary
var watch: Node
var hub: Node
var launcher: Node
var fade: Node
var device: Node
var player: Node3D
var hud: Node
var portal: Node3D
var P: Dictionary              # o enum State do portal
var opened: Array = []         # os endereços que o hub abriria
var states: Array = []         # os state_changed do portal, em ordem
var charges: Array = []        # os charge_changed do portal
var focused := true            # a janela do hub está na frente?
var _mtimes: Dictionary[String, int] = {}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var backup := FileAccess.get_file_as_string(CONFIG)
	load("res://tests/quiet_friends.gd").install(root)
	hub = root.get_node("HubWindow")
	launcher = root.get_node("GameLauncher")
	fade = root.get_node("ScreenFade")
	device = root.get_node("InputDevice")
	watch = root.get_node("InstallWatch")
	P = load("res://components/game_portal/game_portal.gd").State
	Engine.time_scale = TIME_SCALE
	_fake_steam()
	_build_world()
	await _frames(5)

	var only := OS.get_cmdline_user_args()
	for part: Array in [
			["antigo", _test_old_door],
			["casca", _test_shell],
			["apagada", _test_dark_door],
			["segurar", _test_hold],
			["de_novo", _test_ask_again],
			["recusa", _test_broken_steam],
			["cartao", _test_card],
			["travas", _test_locks],
			["caminhos", _test_paths],
			["dormindo", _test_sleep],
			["pronto", _test_ready_opens],
			["amigo", _test_friend],
			["circulo", _test_circle_goes_away],
	]:
		if only.is_empty() or part[0] in only:
			await (part[1] as Callable).call()
	_check("nenhum endereço além do jogo pronto", opened.all(
			func(url: String) -> bool: return url == "steam://rungameid/%d" % GAME) and opened.size() <= 1)

	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	_remove_folder(folder)
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


# --- Os casos ----------------------------------------------------------------

func _test_old_door() -> void:
	print("== quem já usa o portal não muda ==")
	_new_portal(false)
	await _stand_in_front()
	_check("nasce pronta, mesmo sem o jogo no disco", portal.get_state() == P.READY)
	_check("o cartão diz como entrar", hud.get_look_action() == "Entre pela porta para jogar")
	_check("não responde ao E nem tem o ponto da mão", player._find_interactable(portal.get_node("LookArea")) == null
			and portal.hand_point == null)
	_download(100000000)
	_uninstall()
	_check("e não ouve as instalações", states.is_empty() and portal.get_state() == P.READY)


func _test_shell() -> void:
	print("== a casca repassa ==")
	var script := GDScript.new()
	script.source_code = "extends PortalShell\nvar seen: Array = []\nfunc _on_portal_state(state) -> void:\n\tseen.append(state)\n"
	script.reload()
	for on: bool in [false, true]:
		var shell: Node3D = script.new()
		shell.game = load("res://autoload/steam_game.gd").new()
		shell.game.app_id = GAME
		shell.game.name = GAME_NAME
		if on:
			shell.installable = true
		shell.position = Vector3(200.0, 0.0, 200.0)
		root.add_child(shell)
		shell.build_portal()
		_check("installable = %s chega à porta" % on, shell.portal.installable == on)
		_download(0)
		_uninstall()
		_check("e a casca ouve %s" % ("cada mudança" if on else "nada"),
				shell.seen == ([P.INSTALLING, P.NOT_INSTALLED] if on else []))
		shell.free()
	await process_frame


func _test_dark_door() -> void:
	print("== a porta apagada nunca abre o jogo ==")
	_new_portal()
	_check("nasce apagada, sem aviso", portal.get_state() == P.NOT_INSTALLED and states.is_empty())
	await _step_in()
	await _wait(portal.enter_time + 1.0)
	_check("parado na porta por %.1f s: nada carrega" % (portal.enter_time + 1.0), portal._player == player
			and charges.is_empty() and portal._charge == 0.0 and not fade.door_charge.visible)
	_download(500000000)
	await _wait(portal.enter_time + 0.5)
	_check("nem baixando", portal.get_state() == P.INSTALLING and charges.is_empty())
	_check("nada foi aberto nem pedido", opened.is_empty() and backend.install_requests.is_empty())
	_uninstall()


func _test_hold() -> void:
	print("== segurar E ==")
	var shelf: GDScript = load("res://components/library_shelf/library_shelf.gd")
	_new_portal()
	_check("o mesmo tempo da estante", portal.INSTALL_HOLD_SECONDS == shelf.HOLD_SECONDS)
	_check("o ponto da mão fica na porta, à altura da mão", portal.hand_point.global_position.y > 0.9
			and portal.hand_point.global_position.y < 1.2
			and absf(portal.hand_point.position.x) <= portal.entry_size.x / 2.0)
	var app := root.get_node("AppConfig")
	for view: String in ["first", "third"]:
		app.set_view(view)
		await _wait(0.8)
		for pad: bool in [false, true]:
			var how := "%s pessoa, %s" % ["1ª" if view == "first" else "3ª", "controle" if pad else "teclado"]
			_new_portal()
			device.set_gamepad(pad)
			await _stand_in_front()
			_check("%s: o cartão diz o botão certo" % how,
					hud.get_look_action() == ("Segure X para instalar" if pad else HOLD))
			await _press(pad, true)
			await _wait(0.6)
			_check("%s: no meio, o círculo enche e nada foi pedido" % how, fade.door_charge.get_progress() > 0.25
					and fade.door_charge.get_progress() < 0.95 and backend.install_requests.is_empty())
			_check("%s: o círculo diz INSTALAR, e a tela não vai para o preto" % how,
					fade.door_charge.get_title() == "INSTALAR %s" % GAME_NAME.to_upper() and _vignette() > 0.0
					and _vignette() < 0.7 * fade.door_charge.vignette_amount(fade.door_charge.get_progress()))
			_check("%s: diz como desistir" % how,
					fade.door_charge._hint.text == ("solte X para cancelar" if pad else "solte E para cancelar"))
			await _press(pad, false)
			_check("%s: soltar antes não pede nada" % how, not fade.door_charge.visible
					and backend.install_requests.is_empty())
			await _press(pad, true)
			await _wait(3.0)
			_check("%s: segurar até o fim, e continuar segurando, faz um pedido só" % how,
					backend.install_requests == [GAME])
			_check("%s: e o círculo some" % how, not fade.door_charge.visible and fade.get_amount() == 0.0)
			await _press(pad, false)
			_forget_request()
	app.set_view("first")
	device.set_gamepad(false)
	await _wait(0.8)


func _test_ask_again() -> void:
	print("== pedir de novo ==")
	_new_portal()
	await _stand_in_front()
	await _hold_through()
	_check("pediu, e a porta continua apagada até o download começar",
			portal.get_state() == P.NOT_INSTALLED and states.is_empty())
	_check("o cartão manda confirmar", hud.get_look_action() == "Confirme na janela da Steam")
	focused = false  # a janela da Steam está na frente, e o controle continua chegando ao hub
	await _hold_through()
	_check("com a janela da Steam na frente, a segunda segurada não pede", backend.install_requests == [GAME]
			and not fade.door_charge.visible)
	for held: float in [0.5, 2.0]:  # aperta lá e volta com o botão ainda apertado
		focused = false
		await _press(true, true)
		await _wait(held)
		focused = true
		await _wait(2.0)
		_check("voltar com o botão apertado há %.1f s não pede nada" % held,
				backend.install_requests == [GAME] and not fade.door_charge.visible)
		await _press(true, false)
	device.set_gamepad(false)
	# A pessoa fechou a janela sem confirmar e voltou.
	await _hold_through()
	_check("de volta ao hub, segurar E de novo reabre a janela", backend.install_requests == [GAME, GAME])
	_download(0)
	await _hold_through()
	_check("com o download andando, segurar E não pede nada", backend.install_requests == [GAME, GAME]
			and not fade.door_charge.visible)
	_uninstall()


func _test_broken_steam() -> void:
	print("== a Steam não aceita o pedido ==")
	_new_portal()
	_check("até aqui, nenhum aviso de erro na tela", hud.get_messages().is_empty())
	var client: GDScript = load("res://autoload/platform/steam_client.gd")
	client._backend = BrokenSteam.new(folder, "teste")
	await _stand_in_front()
	await _hold_through()
	client._backend = backend
	_check("um aviso diz o que fazer", hud.get_messages() == PackedStringArray([
			"Não consegui pedir a instalação de %s — Abra a Steam e tente de novo." % GAME_NAME]))
	_check("e a porta continua apagada", portal.get_state() == P.NOT_INSTALLED and hud.get_look_action() == HOLD)
	hud.clear_messages()


func _test_card() -> void:
	print("== os textos do cartão ==")
	_new_portal()
	await _stand_in_front()
	await _card_says("sem pedido", HOLD)
	watch.request(GAME)
	await _card_says("pedido", "Confirme na janela da Steam")
	_write_manifest(GAME, QUEUED_FLAGS, 0, 0)
	_look(2.0)
	await _card_says("na fila", "Na fila da Steam")
	_download(0)
	await _card_says("sem velocidade ainda", "Baixando")
	_check("a mira continua no mesmo jogo", hud.get_look_text().begins_with(GAME_NAME))
	_download(410000000)
	now += 1.0
	_write_log("Current download rate: 80.000 Mbps")
	_look(0.0)
	await _card_says("42%", "Baixando, cerca de 42%")
	_download(990000000)
	await _card_says("parado em 99%", "Quase pronto")
	backend.updating[GAME] = false
	_look(20.0)
	await _card_says("pausado", "Download pausado")
	_install()
	await _card_says("pronto", "Entre pela porta para jogar")
	_uninstall()
	await _card_says("desinstalado", HOLD)


func _test_locks() -> void:
	print("== o HUD escondido, um painel aberto, a viagem ==")
	_new_portal()
	await _stand_in_front()
	player.get_pause_menu().open()
	await _frames(2)
	_check("com o menu aberto, o HUD some", not hud.visible)
	await _hold_through()
	_check("e segurar E não pede", backend.install_requests.is_empty() and not fade.door_charge.visible)
	player.get_pause_menu().close()
	await _frames(2)
	player.start_intro()
	await _hold_through()
	_check("na abertura (HUD escondido), também não", not hud.visible and backend.install_requests.is_empty())
	player.finish_intro()
	player._traveling = true
	await _hold_through()
	_check("na viagem, também não", backend.install_requests.is_empty())
	player._traveling = false
	await _hold_through()
	_check("livre de novo, pede", backend.install_requests == [GAME])
	_forget_request()


func _test_paths() -> void:
	print("== os caminhos até cada estado ==")
	_new_portal()
	_write_manifest(GAME, QUEUED_FLAGS, 0, 0)
	_look(2.0)
	_download(100000000)
	backend.updating[GAME] = false
	_look(20.0)
	_check("começado na Steam: um aviso só, da fila à pausa", states == [P.INSTALLING]
			and portal.get_state() == P.INSTALLING)
	_uninstall()
	_check("cancelado: apagada de novo", states == [P.INSTALLING, P.NOT_INSTALLED])
	_install()
	_check("instalado sem o hub ver o meio: pronta", states == [P.INSTALLING, P.NOT_INSTALLED, P.READY])
	_write_manifest(GAME, STARTED_FLAGS | READY_FLAGS, 0, TOTAL)
	_look(2.0)
	_check("atualizando, continua pronta", portal.get_state() == P.READY and states.size() == 3)
	_uninstall()
	_check("desinstalado por fora: apagada", portal.get_state() == P.NOT_INSTALLED and states.size() == 4)
	_write_manifest(OTHER, STARTED_FLAGS, 0, TOTAL)
	_look(2.0)
	_check("o download de outro jogo não mexe nesta porta", states.size() == 4)
	DirAccess.remove_absolute(_manifest_path(OTHER))
	_look(2.0)

	_download(100000000)
	_new_portal()
	_check("a porta que nasce no meio de um download já sabe, sem aviso",
			portal.get_state() == P.INSTALLING and states.is_empty())
	_install()
	_check("e avisa o fim", states == [P.READY])
	_new_portal()
	_check("a que nasce com o jogo no disco nasce pronta", portal.get_state() == P.READY and states.is_empty())
	_uninstall()
	await process_frame


func _test_sleep() -> void:
	print("== o hub dormindo ==")
	_new_portal()
	await _stand_in_front()
	_download(100000000)
	hub.sleep(false)
	_press_now(false, true)
	_write_manifest(GAME, READY_FLAGS, TOTAL, TOTAL)
	await _wait(1.5)
	_check("dormindo, nada muda nem é pedido", states == [P.INSTALLING] and backend.install_requests.is_empty())
	_press_now(false, false)
	hub.wake()
	await _wait_watch()
	_check("acorda, e a porta está pronta", states == [P.INSTALLING, P.READY] and portal.get_state() == P.READY)
	hub.sleep(false)
	DirAccess.remove_absolute(_manifest_path(GAME))
	hub.wake()
	await _wait_watch()
	_check("desinstalado enquanto dormia: apagada", states == [P.INSTALLING, P.READY, P.NOT_INSTALLED])
	await _wait(1.0)  # a cortina do acordar


func _test_ready_opens() -> void:
	print("== o pronto abre, sem reabrir o hub ==")
	_new_portal()
	await _step_in()
	var inside: bool = portal._player == player
	_download(990000000)
	_install()
	await _wait(portal.enter_time + 1.0)
	_check("quem estava parado na porta quando ficou pronto não é levado ao jogo",
			inside and portal.get_state() == P.READY and opened.is_empty() and charges.is_empty())
	await _stand_in_front()
	await _hold_through()
	_check("na porta pronta, segurar E não faz nada", backend.install_requests.is_empty()
			and not fade.door_charge.visible)
	await _step_in()
	await _wait(0.6)
	_check("saiu e entrou de novo: a porta carrega", not charges.is_empty() and fade.door_charge.visible)
	_check("com o título e a vinheta de quem entra",
			fade.door_charge.get_title() == "ENTRANDO EM %s" % GAME_NAME.to_upper()
			and is_equal_approx(_vignette(), fade.door_charge.vignette_amount(fade.door_charge.get_progress())))
	await _wait(portal.enter_time)
	_check("e o jogo abre", opened == ["steam://rungameid/%d" % GAME])
	launcher.cancel_launch()
	await _wait(1.2)
	await _step_in()
	await _wait(0.5)
	var before: float = portal._charge
	_uninstall()
	await _wait(0.6)
	_check("desinstalado no meio da carga: ela se desfaz", before > 0.2 and portal._charge == 0.0
			and not fade.door_charge.visible and opened.size() == 1)


func _test_friend() -> void:
	print("== o amigo na porta apagada ==")
	_new_portal()
	var crowd := At.lone_crowd(root)
	var service := root.get_node("FriendsService")
	var friends: Array[SteamFriend] = []
	friends.assign(service.parse_players(JSON.parse_string(SUMMARIES)))
	service._set_friends(friends)
	await _stand_in_front()
	_check("ele aparece, e o cartão diz", At.door(self, portal).size() == 1
			and hud.get_look_extras()[1] == "●  Ana jogando agora" and hud.get_look_action() == HOLD)
	var npc: Node3D = At.door(self, portal)[0]
	var limit := Time.get_ticks_msec() + 10000  # o personagem carrega, e ele aparece aos poucos
	while npc.get_alpha() < 1.0 and Time.get_ticks_msec() < limit:
		await process_frame
	player.teleport_to(Transform3D(Basis.IDENTITY, npc.global_position + Vector3(0.0, 0.05, 1.8)))
	await _frames(6)
	_check("a mira está no amigo", hud.get_look_text().begins_with("Ana"))
	await _hold_through()
	_check("segurar E olhando para ele não pede a instalação", backend.install_requests.is_empty())
	friends.clear()
	service._set_friends(friends)
	crowd.free()


func _test_circle_goes_away() -> void:
	print("== o círculo não fica preso na tela ==")
	_new_portal()
	await _stand_in_front()
	await _press(false, true)
	await _wait(0.5)
	var seen: bool = fade.door_charge.visible
	_download(0)
	await _frames(3)
	_check("o download começou na Steam no meio da segurada", seen and not fade.door_charge.visible)
	await _wait(1.2)
	await _press(false, false)
	_check("e nada foi pedido", backend.install_requests.is_empty())
	_uninstall()
	await _press(false, true)
	await _wait(0.5)
	seen = fade.door_charge.visible
	portal.free()
	await _frames(3)
	_check("a porta sumiu no meio da segurada", seen and not fade.door_charge.visible)
	await _press(false, false)


# --- O jogador ----------------------------------------------------------------

## Uma porta nova em (0, 0, 0), virada para +Z, com as anotações zeradas.
func _new_portal(installable: bool = true) -> void:
	if is_instance_valid(portal):
		portal.free()
	portal = load("res://components/game_portal/game_portal.tscn").instantiate()
	portal.app_id = GAME
	portal.display_name = GAME_NAME
	if installable:
		portal.installable = true
		portal.focus_checker = func() -> bool: return focused
	states = []
	charges = []
	backend.install_requests.clear()
	portal.state_changed.connect(func(state: int) -> void: states.append(state))
	portal.charge_changed.connect(func(ratio: float) -> void: charges.append(ratio))
	root.add_child(portal)


func _stand_in_front() -> void:
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 3.0)))
	await _frames(6)


## Entra na porta e espera o portal notar (a física avisa alguns passos depois).
func _step_in() -> void:
	player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, -0.7)))
	var limit := Time.get_ticks_msec() + 10000
	while portal._player != player and Time.get_ticks_msec() < limit:
		await physics_frame


func _press(pad: bool, pressed: bool) -> void:
	_press_now(pad, pressed)
	await _frames(3)


## O E do teclado ou o X do controle, como o aparelho de verdade manda.
func _press_now(pad: bool, pressed: bool) -> void:
	if pad:
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_X
		button.pressed = pressed
		Input.parse_input_event(button)
	else:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_E
		key.keycode = KEY_E
		key.pressed = pressed
		Input.parse_input_event(key)


func _hold_through() -> void:
	await _press(false, true)
	await _wait(portal.INSTALL_HOLD_SECONDS + 0.4)
	await _press(false, false)


## Quanto a vinheta fecha agora (0 a 1).
func _vignette() -> float:
	return fade.door_charge._vignette_material.get_shader_parameter("amount")


func _card_says(when: String, text: String) -> void:
	await _frames(3)
	_check("%s: \"%s\" (veio \"%s\")" % [when, text, hud.get_look_action()], hud.get_look_action() == text)


func _build_world() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	root.add_child(floor_body)
	player = load("res://player/player.tscn").instantiate()
	player.position = Vector3(0.0, 0.05, 3.0)
	root.add_child(player)
	hud = player.get_hud()


# --- A Steam inventada (como no check_install_watch) ---------------------------

func _fake_steam() -> void:
	folder = OS.get_temp_dir().replace("\\", "/").path_join("game_hub_porta_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(folder + "/steamapps")
	DirAccess.make_dir_recursive_absolute(folder + "/logs")
	backend = SteamClientTestLibrary.new(folder, "teste")
	load("res://autoload/platform/steam_client.gd")._backend = backend
	root.get_node("SteamLibrary").reload()
	# O vigia de verdade, olhando a pasta inventada, com o relógio do teste.
	if watch._timer != null:
		watch._timer.stop()
	watch._installs.clear()
	watch.clock = func() -> float: return now
	watch._files = watch.SteamFiles.new(folder, func(path: String) -> int: return _mtimes.get(path, 0))
	if not hub.woke_up.is_connected(watch._check):
		hub.woke_up.connect(watch._check)
	launcher._poll_timer.paused = true
	launcher.state_reader = func(_id: int, _check_steam: bool) -> Dictionary:
		return {"running_app_id": 0, "steam_running": true, "app_running": false, "app_updating": false}
	launcher.url_opener = func(url: String) -> int:
		opened.append(url)
		return OK


## Adianta o relógio e faz uma conferida do vigia, sem thread.
func _look(seconds: float) -> void:
	now += seconds
	watch._files.read()
	watch._update_installs(true)


func _wait_watch() -> void:
	var limit := Time.get_ticks_msec() + 10000
	while watch._task != -1 and Time.get_ticks_msec() < limit:
		await process_frame


func _download(bytes: int) -> void:
	backend.updating[GAME] = true
	_write_manifest(GAME, STARTED_FLAGS, bytes, TOTAL)
	_look(0.0)


func _install() -> void:
	_write_manifest(GAME, READY_FLAGS, TOTAL, TOTAL)
	_look(2.0)


## Desinstalado ou cancelado: o manifesto some.
func _uninstall() -> void:
	DirAccess.remove_absolute(_manifest_path(GAME))
	_look(2.0)


## O pedido vence sem a pessoa confirmar.
func _forget_request() -> void:
	_look(watch.REQUEST_TIMEOUT + 1.0)


func _manifest_path(app_id: int) -> String:
	return "%s/steamapps/appmanifest_%d.acf" % [folder, app_id]


func _write_manifest(app_id: int, flags: int, downloaded: int, total: int) -> void:
	var path := _manifest_path(app_id)
	var text := "\"AppState\"\n{\n"
	var fields := {"appid": app_id, "name": GAME_NAME, "StateFlags": flags, "installdir": GAME_NAME,
			"BytesToDownload": total, "BytesDownloaded": downloaded}
	for key: String in fields:
		text += "\t\"%s\"\t\t\"%s\"\n" % [key, fields[key]]
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text + "}\n")
	file.close()
	_mtimes[path] = int(now)


func _write_log(text: String) -> void:
	var local := int(now) + int(Time.get_time_zone_from_system()["bias"]) * 60
	var file := FileAccess.open(folder + "/logs/content_log.txt", FileAccess.WRITE)
	file.store_string("[%s] %s\n" % [Time.get_datetime_string_from_unix_time(local, true), text])
	file.close()


func _remove_folder(path: String) -> void:
	for sub in DirAccess.get_directories_at(path):
		_remove_folder(path + "/" + sub)
	for file_name in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + "/" + file_name)
	DirAccess.remove_absolute(path)


# --- Utilidades ----------------------------------------------------------------

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
