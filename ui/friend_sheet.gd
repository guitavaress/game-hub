class_name FriendSheet
extends CenterContainer
## A FICHA DE UM AMIGO (Fase 27.8): a foto, o nome, o estado, o que ele jogou há pouco e três
## ações. É só a folha: quem a põe no mundo, a atualiza e faz o que os botões pedem é o
## FriendSheet3D. Ela também não conhece a Steam.
##
##   show_friend(amigo, cor do estado, jogos recentes, o jogo dele tem lugar no hub?)
##   set_photo(textura)       null = a inicial do nome
##   ask_to_hide(true)        a pergunta curta de antes de esconder
##   show_problem("...")      um aviso curto embaixo das ações ("" tira)
##
## O painel tem a altura do que mostra, no meio do espaço que recebe.

signal chat_pressed
signal door_pressed
signal hide_confirmed

const WIDTH: float = 400.0
const PHOTO: float = 76.0
const MAX_GAMES: int = 3
## Vale para quem não jogou, para o perfil fechado e para a resposta que ainda não chegou: a
## Steam não diz qual é o caso, e o hub não inventa.
const NO_GAMES: String = "Nada das duas últimas semanas para mostrar."

var _photo: TextureRect
var _plain: ColorRect
var _initial: Label
var _name: Label
var _state: Label
var _games: VBoxContainer
var _no_games: Label
var _actions: VBoxContainer
var _question: VBoxContainer
var _question_text: Label
var _problem: Label
var _chat: Button
var _door: Button
var _hide: Button
var _cancel: Button
var _back: Label


func _init() -> void:
	theme = HubTheme.get_theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"HubPanelStrong"
	panel.custom_minimum_size.x = WIDTH
	add_child(panel)
	var room := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		room.add_theme_constant_override("margin_" + side, 6)
	panel.add_child(room)
	var column := _column(10)
	room.add_child(column)
	column.add_child(_build_header())
	column.add_child(HubTheme.line())
	_build_games(column)
	column.add_child(HubTheme.spacer(4))
	_build_actions(column)
	_build_question(column)
	_problem = _text(&"HubStatusError")
	_problem.visible = false
	column.add_child(_problem)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_child(KeyHint.create("back"))
	_back = HubTheme.label("fechar", &"HubCaption")
	foot.add_child(_back)
	column.add_child(foot)


## O que se sabe dele agora. Pode ser chamado de novo a qualquer hora: o foco fica onde estava.
func show_friend(friend: SteamFriend, state_color: Color, recent: Array[RecentGame], has_door: bool) -> void:
	_name.text = friend.name.replace("\n", " ")
	_state.text = "●  " + friend.status_text()
	HubTheme.tint(_state, state_color)
	_plain.color = FriendTrace.plain_color(friend.steam_id)
	_initial.text = FriendTrace.initial(friend.name)
	_question_text.text = "Esconder %s do hub? Para desfazer: Configurações › Amigos." % _name.text
	for row: Node in _games.get_children():
		_games.remove_child(row)
		row.queue_free()
	for game: RecentGame in recent.slice(0, MAX_GAMES):
		_games.add_child(_game_row(game))
	_games.visible = not recent.is_empty()
	_no_games.visible = recent.is_empty()
	_door.visible = has_door
	_keep_focus()


func set_photo(texture: Texture2D) -> void:
	_photo.texture = texture
	_plain.visible = texture == null


func show_problem(text: String) -> void:
	_problem.text = text
	_problem.visible = not text.is_empty()


## Troca as ações pela pergunta, e de volta. O foco começa em "Cancelar".
func ask_to_hide(on: bool) -> void:
	show_problem("")
	_question.visible = on
	_actions.visible = not on
	_back.text = "voltar" if on else "fechar"
	if on:
		_cancel.grab_focus()
	else:
		_hide.grab_focus()


func is_asking() -> bool:
	return _question.visible


## Sempre há um botão com o foco, senão o controle e o teclado não fazem nada. (O "Ir até a
## porta" some com o foco nele, se o jogo fechou.)
func _keep_focus() -> void:
	if is_inside_tree() and get_viewport().gui_get_focus_owner() == null:
		_chat.grab_focus()


func _ready() -> void:
	_keep_focus()


# --- As peças -----------------------------------------------------------------------

func _build_header() -> Control:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	_photo = TextureRect.new()
	_photo.custom_minimum_size = Vector2(PHOTO, PHOTO)
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	header.add_child(_photo)
	_plain = ColorRect.new()
	_plain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_photo.add_child(_plain)
	_initial = HubTheme.label("", &"HubTitle")
	_initial.set_anchors_preset(Control.PRESET_FULL_RECT)
	_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_plain.add_child(_initial)
	var who := _column(2)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(who)
	_name = _cut(HubTheme.label("", &"HubTitle"))
	who.add_child(_name)
	_state = _cut(HubTheme.label(""))
	who.add_child(_state)
	return header


func _build_games(column: VBoxContainer) -> void:
	var title := HBoxContainer.new()
	var section := HubTheme.label("JOGOU HÁ POUCO", &"HubSection")
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(section)
	title.add_child(HubTheme.label("em 2 semanas", &"HubCaption"))
	column.add_child(title)
	_games = _column(8)
	column.add_child(_games)
	_no_games = _text(&"HubBodyLight")
	_no_games.text = NO_GAMES
	column.add_child(_no_games)


func _game_row(game: RecentGame) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var title := _cut(HubTheme.label(game.name, &"HubLead"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	row.add_child(HubTheme.label(Hud.format_duration(game.minutes, true), &"HubLeadLight"))
	return row


func _build_actions(column: VBoxContainer) -> void:
	_actions = _column(8)
	column.add_child(_actions)
	# Sem o fundo branco do botão principal: à noite, no mundo, ele brilha e apaga o próprio texto.
	_chat = HubTheme.button("Conversar na Steam")
	_chat.pressed.connect(chat_pressed.emit)
	_door = HubTheme.button("Ir até a porta do jogo")
	_door.pressed.connect(door_pressed.emit)
	_hide = HubTheme.button("Esconder este amigo")
	_hide.pressed.connect(ask_to_hide.bind(true))
	for button: Button in [_chat, _door, _hide]:
		_actions.add_child(button)


func _build_question(column: VBoxContainer) -> void:
	_question = _column(8)
	_question.visible = false
	column.add_child(_question)
	_question_text = _text(&"HubBody")
	_question.add_child(_question_text)
	_cancel = HubTheme.button("Cancelar")
	_cancel.pressed.connect(ask_to_hide.bind(false))
	_question.add_child(_cancel)
	var sure := HubTheme.button("Esconder")
	sure.pressed.connect(hide_confirmed.emit)
	_question.add_child(sure)


static func _column(separation: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", separation)
	return column


## Uma linha só: o que não cabe termina em "…".
static func _cut(label: Label) -> Label:
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	return label


## Um texto que quebra a linha.
static func _text(variation: StringName) -> Label:
	var label := HubTheme.label("", variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
