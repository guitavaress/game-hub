class_name MeetingView
extends VBoxContainer
## A aba "Encontro" do menu de pausa (Fase 21.6): convidar e visitar amigos.
##
##   - "Abrir a casa para visita": liga o encontro (Meeting.host) e mostra o
##     endereço e o código, grandes, para você ditar ao amigo;
##   - "Visitar": o endereço e o código que o amigo ditou, e "Entrar";
##   - o estado em palavras, quem está na casa e "Encerrar";
##   - com o encontro ligado, o microfone (Fase 21.8): "Microfone fechado" ou
##     "●  Microfone aberto" e o botão que abre e fecha (a mesma tecla do jogo).
##
## Também cuida do que o encontro pede de fora do menu (a aba existe mesmo com o
## menu fechado): os avisos "Um amigo chegou" e "Um amigo saiu" (com o nome, quando
## a pessoa é reconhecida na sua lista da Steam, Fase 25.9), os problemas do
## encontro e levar quem começa uma visita para dentro da casa (travel_to).
##
## Privacidade: o endereço e o código só aparecem nesta tela; nunca vão para o
## log, para um aviso ou para um arquivo. Quem digita um código o vê (são 4
## dígitos que o amigo acabou de ditar).
##
## Montada por código, com o tema do hub (HubTheme). O encontro é o autoload
## Meeting; o teste troca por um falso (campo "meeting").

## Pediu para fechar o menu (a visita começou: o jogador vai para a casa).
signal close_requested
## Os botões visíveis mudaram: o menu refaz a ordem do foco.
signal layout_changed

const CODE_LENGTH: int = 4
const STATE_NAMES: Dictionary[int, String] = {
	0: "Desligado",
	1: "Casa aberta",
	2: "Entrando…",
	3: "Visitando",
}

## O encontro (o autoload Meeting, achado no _ready). Use o do teste antes de
## entrar na árvore para trocá-lo.
var meeting: Object
## A voz (o autoload Voice, achado no _ready). O teste pode trocar antes.
var voice: Object
## Como mostrar um aviso: (título, texto, erro). Vazio = o HUD do jogador.
var notify: Callable = Callable()

var _status: Label
var _people: Label
var _problem: Label
var _host_section: VBoxContainer
var _open_button: Button
var _address_label: Label
var _code_label: Label
var _hint_label: Label
var _visit_section: VBoxContainer
var _address_field: LineEdit
var _code_field: LineEdit
var _join_button: Button
var _end_button: Button
var _mic_row: HBoxContainer
var _mic_label: Label
var _mic_button: Button
## O estado do último refresh (para levar à casa só na virada para VISITING).
var _last_state: int = 0
## O nome de quem foi reconhecido: na saída, o encontro já não sabe mais quem era.
var _names: Dictionary[int, String] = {}


func _ready() -> void:
	theme = HubTheme.get_theme()
	add_theme_constant_override("separation", 10)
	_build()
	if meeting == null:
		meeting = get_node_or_null("/root/Meeting")
	if meeting != null:
		meeting.connect("state_changed", _on_state_changed)
		meeting.connect("peer_joined", _on_peer_joined)
		meeting.connect("peer_left", _on_peer_left)
		meeting.connect("peer_friend_changed", _on_peer_friend_changed)
		meeting.connect("problem", _on_problem)
		_last_state = _state()
	if voice == null:
		voice = get_node_or_null("/root/Voice")
	if voice != null:
		voice.connect("mic_changed", func(_open: bool) -> void: refresh())
	refresh()


func _build() -> void:
	var intro := HubTheme.label("Abra a sua casa e passe o endereço e o código a um amigo, "
			+ "ou entre na casa dele. Vocês precisam estar na mesma rede.", &"HubBodyLight")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(intro)

	# O estado, quem está presente e o botão de encerrar, juntos no alto.
	var state_box := VBoxContainer.new()
	state_box.add_theme_constant_override("separation", 4)
	_status = HubTheme.label("", &"HubLead")
	state_box.add_child(_status)
	_people = HubTheme.label("", &"HubCaption")
	state_box.add_child(_people)
	add_child(state_box)

	_end_button = HubTheme.button("Encerrar")
	_end_button.pressed.connect(_on_end_pressed)
	add_child(_end_button)

	# O microfone (só com o encontro ligado): o estado e o botão, na mesma linha.
	_mic_row = HBoxContainer.new()
	_mic_row.add_theme_constant_override("separation", 10)
	_mic_label = HubTheme.label("", &"HubBodyLight")
	_mic_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mic_row.add_child(_mic_label)
	_mic_row.add_child(HubTheme.expander())
	var mic_key := KeyHint.create("mic")
	mic_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mic_row.add_child(mic_key)
	_mic_button = HubTheme.button("")
	_mic_button.pressed.connect(_on_mic_pressed)
	_mic_row.add_child(_mic_button)
	add_child(_mic_row)

	# Convidar.
	_host_section = VBoxContainer.new()
	_host_section.add_theme_constant_override("separation", 8)
	_host_section.add_child(HubTheme.label("CONVIDAR", &"HubSection"))
	_open_button = HubTheme.button("Abrir a casa para visita", true)
	_open_button.pressed.connect(_on_open_pressed)
	_host_section.add_child(_open_button)
	_address_label = HubTheme.label("", &"HubHeading")
	_address_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_address_label.visible = false
	_host_section.add_child(_address_label)
	_code_label = HubTheme.label("", &"HubHeading")
	_code_label.visible = false
	_host_section.add_child(_code_label)
	_hint_label = HubTheme.label("Diga o endereço e o código ao amigo. Só entra quem souber os dois.", &"HubCaption")
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.visible = false
	_host_section.add_child(_hint_label)
	add_child(_host_section)

	# Visitar.
	_visit_section = VBoxContainer.new()
	_visit_section.add_theme_constant_override("separation", 8)
	_visit_section.add_child(HubTheme.label("VISITAR", &"HubSection"))
	_visit_section.add_child(HubTheme.label("Endereço do amigo"))
	_address_field = LineEdit.new()
	_address_field.placeholder_text = "ex.: 192.168.0.12:47630"
	_address_field.text_submitted.connect(func(_text: String) -> void: _code_field.grab_focus())
	_visit_section.add_child(_address_field)
	_visit_section.add_child(HubTheme.label("Código (4 números)"))
	_code_field = LineEdit.new()
	_code_field.placeholder_text = "0000"
	_code_field.max_length = CODE_LENGTH
	_code_field.text_submitted.connect(func(_text: String) -> void: _on_join_pressed())
	_visit_section.add_child(_code_field)
	_join_button = HubTheme.button("Entrar")
	_join_button.pressed.connect(_on_join_pressed)
	_visit_section.add_child(_join_button)
	add_child(_visit_section)

	_problem = HubTheme.label("", &"HubStatusError")
	_problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_problem.visible = false
	add_child(_problem)


## Preenche a aba com o estado de agora (o SettingsView chama ao abrir o menu).
func refresh() -> void:
	if _status == null:
		return
	var state := _state()
	_status.text = STATE_NAMES.get(state, "Desligado")
	var off := state == 0
	var hosting := state == 1
	_open_button.visible = off
	_visit_section.visible = off
	_end_button.visible = not off
	_address_label.visible = hosting
	_code_label.visible = hosting
	_hint_label.visible = hosting
	if hosting:
		_address_label.text = str(meeting.call("get_address"))
		_code_label.text = "Código  %s" % str(meeting.call("get_code"))
	else:
		_address_label.text = ""
		_code_label.text = ""
	if state == 1 or state == 3:
		var count := _present_count()
		_people.text = "%d %s na casa" % [count, "pessoa" if count == 1 else "pessoas"]
	else:
		_people.text = ""
	_people.visible = not _people.text.is_empty()
	if state != 0:
		_set_problem("")
	_refresh_mic(state == 1 or state == 3)


## A linha do microfone: só com o encontro ligado.
func _refresh_mic(live: bool) -> void:
	_mic_row.visible = live and voice != null
	var open := voice != null and bool(voice.call("is_mic_open"))
	_mic_label.text = "●  Microfone aberto" if open else "Microfone fechado"
	_mic_label.theme_type_variation = &"HubAlert" if open else &"HubBodyLight"
	_mic_button.text = "Fechar o microfone" if open else "Abrir o microfone"


## Quantos estão na casa, contando você.
func _present_count() -> int:
	if meeting == null:
		return 1
	var peers: Array = meeting.call("get_peers")
	return 1 + peers.size()


func _state() -> int:
	return int(meeting.call("get_state")) if meeting != null else 0


# --- Botões --------------------------------------------------------------------

func _on_open_pressed() -> void:
	_set_problem("")
	var error: int = meeting.call("host")
	if error != OK:
		_set_problem("Não consegui abrir a casa. Confira se outro programa usa a porta do encontro.")
	refresh()
	layout_changed.emit()


func _on_join_pressed() -> void:
	_set_problem("")
	var address := _address_field.text.strip_edges()
	var code := _code_field.text.strip_edges()
	if address.is_empty():
		_set_problem("Escreva o endereço que o amigo ditou.")
		return
	if code.length() != CODE_LENGTH or not code.is_valid_int():
		_set_problem("O código tem 4 números.")
		return
	var error: int = meeting.call("join", address, code)
	if error != OK:
		_set_problem("Não consegui procurar essa casa. Confira o endereço.")
	refresh()
	layout_changed.emit()


func _on_mic_pressed() -> void:
	if voice != null:
		voice.call("toggle_mic")
	refresh()


func _on_end_pressed() -> void:
	meeting.call("leave")
	refresh()
	layout_changed.emit()


# --- O que o encontro avisa -----------------------------------------------------

func _on_state_changed() -> void:
	var state := _state()
	var arrived := state == 3 and _last_state != 3
	_last_state = state
	refresh()
	layout_changed.emit()
	if arrived:
		_go_home()


## Sai antes do peer_joined, e também se a lista de amigos chegar com a visita já na casa.
func _on_peer_friend_changed(id: int) -> void:
	var friend := FriendsService.get_friend(meeting.call("get_peer_friend", id))
	if friend != null:
		_names[id] = friend.name
	else:
		_names.erase(id)


func _on_peer_joined(id: int) -> void:
	_say("%s chegou" % _names.get(id, "Um amigo"))
	refresh()


func _on_peer_left(id: int) -> void:
	_say("%s saiu" % _names.get(id, "Um amigo"))
	_names.erase(id)
	refresh()


## O encontro avisou de um problema: a 1ª linha é o título, o resto o que fazer.
func _on_problem(message: String) -> void:
	var lines := message.split("\n", false)
	if lines.is_empty():
		return
	var title := lines[0]
	var detail := " ".join(lines.slice(1))
	_set_problem(title if detail.is_empty() else "%s. %s" % [title, detail])
	_say(title, detail, true)


func _set_problem(text: String) -> void:
	_problem.text = text
	_problem.visible = not text.is_empty()


## Um aviso curto no HUD (ou no "notify" do teste).
func _say(title: String, text: String = "", is_error: bool = false) -> void:
	if notify.is_valid():
		notify.call(title, text, is_error)
		return
	var player := _find_player()
	var hud: Object = player.call("get_hud") if player != null and player.has_method("get_hud") else null
	if hud != null:
		var kind: int = Toast.Kind.ERROR if is_error else Toast.Kind.INFO
		hud.call("show_message", title, text, kind)


# --- A visita começa: ir para dentro de casa -------------------------------------

## Leva quem acabou de entrar numa visita para dentro da casa (o ponto de entrada
## dela), com o menu fechado. Ao encerrar, a pessoa fica onde estiver.
func _go_home() -> void:
	var player := _find_player()
	var home := get_tree().get_first_node_in_group("home") if is_inside_tree() else null
	close_requested.emit()
	if player == null or home == null or not player.has_method("travel_to") \
			or not home.has_method("get_spawn_transform"):
		return
	var target: Transform3D = home.call("get_spawn_transform")
	player.call("travel_to", target, "Entrando na casa…")


func _find_player() -> Node:
	return get_tree().get_first_node_in_group("player") if is_inside_tree() else null


# --- Para o teste ----------------------------------------------------------------

func get_status_text() -> String:
	return _status.text


func get_people_text() -> String:
	return _people.text


func get_address_text() -> String:
	return _address_label.text


func get_code_text() -> String:
	return _code_label.text


func get_problem_text() -> String:
	return _problem.text


func get_open_button() -> Button:
	return _open_button


func get_join_button() -> Button:
	return _join_button


func get_end_button() -> Button:
	return _end_button


func get_mic_button() -> Button:
	return _mic_button


func get_mic_text() -> String:
	return _mic_label.text if _mic_row.visible else ""


func get_address_field() -> LineEdit:
	return _address_field


func get_code_field() -> LineEdit:
	return _code_field
