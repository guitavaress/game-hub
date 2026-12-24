extends SceneTree
## Teste da tela "Encontro" (Fase 21.6; tela própria do menu desde a 21.6.1). Confere:
##   - a tela existe no menu de pausa, abre e tem o foco por teclado;
##   - com um encontro falso: "Abrir a casa" muda o estado e mostra um endereço e
##     um código; "Encerrar" volta ao desligado; os campos de "Visitar" são
##     conferidos antes de entrar; "Entrar" chama o join;
##   - peer_joined e peer_left viram os avisos "Um amigo chegou" e "Um amigo
##     saiu", com o nome de quem a sua lista da Steam reconhece (25.9); um problema aparece na aba e como aviso;
##   - quem começa uma visita é levado à casa (travel_to) e o menu pede para fechar;
##   - a linha do microfone (21.8): só com o encontro ligado; mostra fechado ou
##     aberto, e o botão abre e fecha (com uma voz falsa);
##   - com o encontro de verdade (autoload Meeting): abrir e encerrar (pulado se a
##     porta estiver ocupada);
##   - o AppConfig, com o argumento da segunda janela, lê o arquivo de teste e
##     nunca grava (nem nele, nem no config.cfg).
## Guarda o config.cfg no começo e devolve no fim. Endereço e código nunca são
## impressos; os de teste aqui são falsos.

## As telas do menu (PauseMenu.Screen). A classe não pode ser citada num teste (usa autoload).
const SCREEN := {"LIST": 0, "SETTINGS": 1, "HOME": 2, "MEETING": 3}

const CONFIG := "user://config.cfg"
const FAKE_ADDRESS := "10.9.8.7:47630"
const FAKE_CODE := "4321"
const FAKE_MEETING_SOURCE := """
extends Node
signal state_changed
signal peer_joined(id: int)
signal peer_left(id: int)
signal problem(message: String)
signal peer_friend_changed(id: int)
var state: int = 0
var known: Dictionary = {}
func get_peer_friend(id: int) -> String:
	return known.get(id, "")
var peers: Array[int] = []
var joined_with: Array = []
func host() -> Error:
	state = 1
	state_changed.emit()
	return OK
func join(address: String, code: String) -> Error:
	joined_with = [address, code]
	state = 2
	state_changed.emit()
	return OK
func leave() -> void:
	peers.clear()
	state = 0
	state_changed.emit()
func get_state() -> int:
	return state
func get_address() -> String:
	return "10.9.8.7:47630" if state == 1 else ""
func get_code() -> String:
	return "4321" if state == 1 else ""
func get_peers() -> Array[int]:
	return peers
"""
## Uma voz de mentira (a do autoload Voice tem o mesmo sinal e as mesmas perguntas).
const FAKE_VOICE_SOURCE := """
extends Node
signal mic_changed(open: bool)
var open: bool = false
func is_mic_open() -> bool:
	return open
func toggle_mic() -> bool:
	open = not open
	mic_changed.emit(open)
	return true
"""
## Uma "casa" e um "jogador" de mentira, nos grupos que a aba procura.
const FAKE_PLAYER_SOURCE := """
extends Node3D
var traveled: Array = []
func travel_to(target: Transform3D, message: String = "") -> void:
	traveled = [target, message]
"""
const FAKE_HOME_SOURCE := """
extends Node3D
func get_spawn_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(3.0, 0.0, 4.0))
"""

var failures := 0
var backup := ""
var _notices: Array = []


func _initialize() -> void:
	_run()


func _run() -> void:
	backup = FileAccess.get_file_as_string(CONFIG)
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)

	print("== A aba no menu de pausa ==")
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = false
	root.add_child(city)
	while not city.is_city_ready():
		await process_frame
	await create_timer(0.5).timeout
	var launcher = root.get_node("GameLauncher")
	launcher._poll_timer.paused = true
	var player = city.get_node("Player")
	var menu = player.get_pause_menu()
	var settings = menu.get_settings()
	_check("o menu tem a linha Encontro, que não é aba das Configurações",
			menu.get_row(SCREEN.MEETING) != null and not _has_tab(settings, "Encontro"))
	_check("o menu entrega a tela", menu.get_meeting_view() != null)
	_check("a tela usa o Meeting de verdade", menu.get_meeting_view().meeting == root.get_node("Meeting"))
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key)
	await process_frame
	_check("o Esc abre o menu", menu.is_open())
	_check("a lista abre primeiro, com a tela escondida", menu.get_screen() == SCREEN.LIST
			and not menu.get_meeting_view().is_visible_in_tree())
	menu.get_row(SCREEN.MEETING).pressed.emit()
	await process_frame
	_check("a linha Encontro abre a tela", menu.get_screen() == SCREEN.MEETING
			and menu.get_meeting_view().is_visible_in_tree())
	_check("o estado de partida é Desligado", menu.get_meeting_view().get_status_text() == "Desligado")
	menu.close()
	city.queue_free()
	await process_frame
	await process_frame

	print("== Com um encontro falso ==")
	var fake = _make_node(FAKE_MEETING_SOURCE)
	var holder := Node3D.new()
	root.add_child(holder)
	var player_node = _make_node(FAKE_PLAYER_SOURCE)
	player_node.add_to_group("player")
	holder.add_child(player_node)
	var home_node = _make_node(FAKE_HOME_SOURCE)
	home_node.add_to_group("home")
	holder.add_child(home_node)
	var view = load("res://ui/meeting_view.gd").new()
	view.meeting = fake
	var fake_voice = _make_node(FAKE_VOICE_SOURCE)
	root.add_child(fake_voice)
	view.voice = fake_voice
	view.notify = func(title: String, text: String, is_error: bool) -> void:
		_notices.append([title, text, is_error])
	var closes := [0]
	view.close_requested.connect(func() -> void: closes[0] += 1)
	root.add_child(fake)
	holder.add_child(view)
	await process_frame
	_check("desligado: o botão de abrir aparece", view.get_open_button().visible)
	_check("desligado: os campos de visitar aparecem", view.get_join_button().is_visible_in_tree())
	_check("desligado: sem Encerrar", not view.get_end_button().visible)
	_check("desligado: sem endereço na tela", view.get_address_text() == "")
	_check("desligado: sem a linha do microfone", view.get_mic_text() == "" and not view.get_mic_button().is_visible_in_tree())

	view.get_open_button().pressed.emit()
	_check("abrir a casa muda o estado", fake.get_state() == 1)
	_check("o estado aparece em palavras", view.get_status_text() == "Casa aberta")
	_check("o endereço aparece", view.get_address_text() == FAKE_ADDRESS)
	_check("o código aparece", view.get_code_text().contains(FAKE_CODE))
	_check("o botão de abrir some e o Encerrar aparece",
			not view.get_open_button().visible and view.get_end_button().visible)
	_check("sem os campos de visitar", not view.get_join_button().is_visible_in_tree())
	_check("conta quem está na casa (você)", view.get_people_text() == "1 pessoa na casa")
	_check("casa aberta: o microfone aparece fechado", view.get_mic_text() == "Microfone fechado"
			and view.get_mic_button().is_visible_in_tree() and view.get_mic_button().text == "Abrir o microfone")
	view.get_mic_button().pressed.emit()
	_check("o botão abre o microfone", fake_voice.open and view.get_mic_text() == "●  Microfone aberto"
			and view.get_mic_button().text == "Fechar o microfone")
	view.get_mic_button().pressed.emit()
	_check("e fecha de novo", not fake_voice.open and view.get_mic_text() == "Microfone fechado")
	fake_voice.toggle_mic()
	_check("a tecla do jogo (mic_changed) também muda a linha", view.get_mic_text() == "●  Microfone aberto")
	fake_voice.toggle_mic()

	fake.peers.append(2)
	fake.peer_joined.emit(2)
	_check("aviso: um amigo chegou", _notices.size() == 1 and _notices[0][0] == "Um amigo chegou" and not _notices[0][2])
	_check("a contagem sobe", view.get_people_text() == "2 pessoas na casa")
	fake.peers.clear()
	fake.peer_left.emit(2)
	_check("aviso: um amigo saiu", _notices.size() == 2 and _notices[1][0] == "Um amigo saiu")
	_check("a contagem desce", view.get_people_text() == "1 pessoa na casa")

	_check_names(fake)

	fake.problem.emit("Alguém errou o código\nConfira com o amigo.")
	_check("o problema vira aviso de erro", _notices.size() == 3 and _notices[2][0] == "Alguém errou o código" and _notices[2][2])
	_check("o problema aparece na aba", view.get_problem_text().contains("Alguém errou o código"))

	view.get_end_button().pressed.emit()
	_check("Encerrar volta ao desligado", fake.get_state() == 0 and view.get_status_text() == "Desligado")
	_check("sem endereço depois de encerrar", view.get_address_text() == "" and view.get_code_text() == "")
	_check("o botão de abrir volta", view.get_open_button().visible and not view.get_end_button().visible)
	_check("encerrado: a linha do microfone some", view.get_mic_text() == "")

	print("== Visitar ==")
	view.get_address_field().text = ""
	view.get_code_field().text = "12"
	view.get_join_button().pressed.emit()
	_check("sem endereço, não entra", fake.joined_with.is_empty() and view.get_problem_text() != "")
	view.get_address_field().text = FAKE_ADDRESS
	view.get_join_button().pressed.emit()
	_check("código curto, não entra", fake.joined_with.is_empty() and view.get_problem_text().contains("4 números"))
	view.get_code_field().text = "12ab"
	view.get_join_button().pressed.emit()
	_check("código com letra, não entra", fake.joined_with.is_empty())
	view.get_code_field().text = FAKE_CODE
	view.get_join_button().pressed.emit()
	_check("com os dois, chama o join", fake.joined_with == [FAKE_ADDRESS, FAKE_CODE])
	_check("entrando: o estado aparece", view.get_status_text() == "Entrando…" and view.get_end_button().visible)
	_check("ainda não foi para a casa", player_node.traveled.is_empty())
	fake.state = 3
	fake.state_changed.emit()
	_check("visitando: o estado aparece", view.get_status_text() == "Visitando")
	_check("quem visita é levado para dentro de casa", player_node.traveled.size() == 2
			and (player_node.traveled[0] as Transform3D).origin == Vector3(3.0, 0.0, 4.0))
	_check("o menu pede para fechar", closes[0] == 1)
	fake.peers.append(1)
	fake.peer_joined.emit(1)
	_check("visitando: a contagem inclui quem convidou", view.get_people_text() == "2 pessoas na casa")
	player_node.traveled = []
	fake.state_changed.emit()
	_check("a viagem é só na virada para visitando", player_node.traveled.is_empty())
	view.get_end_button().pressed.emit()
	_check("encerrar a visita volta ao desligado", fake.get_state() == 0)
	_check("e não leva a lugar nenhum", player_node.traveled.is_empty())
	holder.queue_free()
	fake.queue_free()
	fake_voice.queue_free()
	await process_frame

	print("== Com o Meeting de verdade ==")
	var real = root.get_node("Meeting")
	var real_view = load("res://ui/meeting_view.gd").new()
	var holder2 := Node3D.new()
	root.add_child(holder2)
	holder2.add_child(real_view)
	real_view.notify = func(_t: String, _x: String, _e: bool) -> void: pass
	await process_frame
	real_view.get_open_button().pressed.emit()
	if real.get_state() == 1:
		_check("abrir de verdade: casa aberta", real_view.get_status_text() == "Casa aberta")
		_check("tem endereço e código na tela", real_view.get_address_text().contains(":")
				and real_view.get_code_text().length() > "Código  ".length())
		real_view.get_end_button().pressed.emit()
		_check("encerrar de verdade: desligado", real.get_state() == 0 and real_view.get_status_text() == "Desligado")
	else:
		print("  (pulado: a porta do encontro está ocupada nesta máquina)")
		real.leave()
	holder2.queue_free()
	await process_frame

	print("== A segunda janela: o config só de leitura ==")
	_check_read_only_config()

	FileAccess.open(CONFIG, FileAccess.WRITE).store_string(backup)
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## O amigo reconhecido tem nome no aviso. Na saída, o encontro já esqueceu quem era.
func _check_names(fake: Node) -> void:
	var service := root.get_node("FriendsService")
	var ana := SteamFriend.new()
	ana.steam_id = "76561190000000002"
	ana.name = "Ana Falsa"
	service._friends = [ana] as Array[SteamFriend]
	var first := _notices.size()
	fake.known[2] = ana.steam_id
	fake.peer_friend_changed.emit(2)
	fake.peer_joined.emit(2)
	fake.peer_joined.emit(3)
	fake.known.clear()
	fake.peer_left.emit(2)
	fake.peer_left.emit(3)
	fake.peer_joined.emit(2)  # o mesmo número, sem ser reconhecido: não herda o nome
	# A lista de amigos chega com a visita já na casa.
	fake.known[2] = ana.steam_id
	fake.peer_friend_changed.emit(2)
	fake.peer_left.emit(2)
	_check("o amigo reconhecido tem nome no aviso, na chegada e na saída", _notices.slice(first).map(func(n: Array) -> String: return n[0]) == [
			"Ana Falsa chegou", "Um amigo chegou", "Ana Falsa saiu", "Um amigo saiu", "Um amigo chegou", "Ana Falsa saiu"])
	_check("sem o SteamID em nenhum aviso", not str(_notices).contains(ana.steam_id))
	_notices.resize(first)
	service._friends = [] as Array[SteamFriend]


## O AppConfig lê o arquivo do argumento, as mudanças ficam só na memória e
## nenhum arquivo é gravado.
func _check_read_only_config() -> void:
	var path := "user://check_meeting_view_test.cfg"
	var text := "[avatar]\nbody=\"human\"\nshirt=\"#2fa84f\"\n\n[meeting]\nport=47631\n"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	var config_before := FileAccess.get_file_as_bytes(CONFIG)
	var app = load("res://autoload/app_config.gd").new()
	app._read_only_path_from_args(PackedStringArray(["--outra-coisa", "--config-so-leitura=" + path]))
	_check("o argumento liga o modo só de leitura", app.is_read_only())
	_check("e aponta para o arquivo de teste", app._path == path)
	app._config.load(app._path)
	_check("lê a cor do avatar do arquivo de teste", app.get_avatar()["colors"].get("shirt") == "#2fa84f")
	_check("lê a porta do arquivo de teste", app.get_meeting_port() == 47631)
	app.set_home_theme("cabana")
	_check("a mudança vale na memória", app.get_home_theme() == "cabana")
	_check("o arquivo de teste não foi gravado", FileAccess.get_file_as_string(path) == text)
	_check("o config.cfg não mudou", FileAccess.get_file_as_bytes(CONFIG) == config_before)
	var plain = load("res://autoload/app_config.gd").new()
	plain._read_only_path_from_args(PackedStringArray(["--config-so-leitura="]))
	_check("argumento sem caminho é ignorado", not plain.is_read_only() and plain._path == plain.CONFIG_PATH)
	app.free()
	plain.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _make_node(source: String) -> Node:
	var script := GDScript.new()
	script.source_code = source
	script.reload()
	return script.new()


func _has_tab(settings: Node, tab_name: String) -> bool:
	for tab: Button in settings._tab_buttons:
		if tab.text == tab_name:
			return true
	return false


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
