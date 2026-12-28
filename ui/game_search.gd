class_name GameSearch
extends CanvasLayer
## Busca de jogos (Tab): um campo de 500 px no alto da tela e, embaixo, os
## jogos que combinam com o que foi digitado ("Balatro · Cartas · 140 m").
## Setas escolhem, Enter (ou clique) confirma, Esc ou Tab fecham. A lista tem
## todos os jogos que combinam; a tela mostra uma janela de MAX_RESULTS que
## rola junto com a escolha (o direcional do controle também desce até o fim).
## Controle: Y abre e fecha, ↑↓ do direcional escolhem, A acende o caminho
## (em casa, vai até a porta), X vai até a porta e B fecha.
## Shift+Enter (ou Shift+clique) viaja direto até a porta, sem abrir o jogo.
##
## Ao escolher, o mundo desenha uma faixa de luz no chão até a porta: a busca
## chama show_route() em quem estiver no grupo "route_guide" (na cidade, o
## CityRouteGuide). Os jogos vêm dos portais (grupo "game_portal"), então a
## busca funciona em qualquer mundo.
##
## A CONTA (26.13): no bairro que mora fora da grade (o que tem "place" no
## perfil), entram também os jogos da conta que não têm porta, mesmo os que
## falta instalar. Onde eles ficam, quem responde é o mundo: o grupo
## "game_place" e o find_game() dele (veja Village.find_game). Os outros
## bairros continuam só com as portas.
## Os prontos vêm primeiro; os outros levam a marca "para instalar" ou
## "instalando". A busca só leva até o jogo: nunca abre nem pede a instalação.
##
## Com a busca aberta o mundo fica pausado (o que se digita não anda).
##
## OS AMIGOS (27.10) entram na mesma lista, com a foto e onde estão. Quem diz é o mundo (o
## get_map_friends() de quem está no grupo "world_map"). Escolher um acende a faixa até ele e pede
## que ele espere (hold() do grupo "friend_crowd") por até WAIT_SECONDS, ou até você chegar; o
## atalho leva até perto dele. Quem sai some da lista e apaga a faixa.

signal opened
signal closed
## Um jogo foi escolhido (e a faixa foi acesa, se o mundo tiver guia).
signal game_chosen(app_id: int)

const WIDTH: float = 500.0
const TOP: float = 72.0
## Quantos jogos aparecem de uma vez (a janela da lista).
const MAX_RESULTS: int = 8
## Quanto o amigo escolhido espera (s) e, depois que você chega, quanto ainda fica.
const WAIT_SECONDS: float = 120.0
## A cor da faixa até ele: a do estado, com este tanto a mais de saturação e este brilho. O cinza do
## ausente continua cinza.
const ROUTE_TONE: Vector2 = Vector2(1.6, 0.7)
const ARRIVED_GRACE: float = 10.0
## De quanto em quanto tempo se confere a espera (s).
const WAIT_TICK: float = 0.25
## "Chegou": a faixa apaga a 3 m, e aqui há folga (m). Se ele se afastou mais que STRAYED, foi
## para outro lugar.
const ARRIVED: float = 3.5
const STRAYED: float = 3.0
## O atalho põe você a esta distância dele (m), num dos lados, o da frente primeiro.
const NEAR: float = 2.0
const NEAR_TURNS: Array[float] = [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]
const FACE: float = 24.0
const CHOOSE_SOUND: AudioStream = preload("res://assets/kenney/interface-sounds/click_003.ogg")
## Letras com acento -> sem acento (para "pokemon" achar "Pokémon").
const ACCENTS: Dictionary[String, String] = {
	"á": "a", "à": "a", "â": "a", "ã": "a", "ä": "a", "é": "e", "è": "e", "ê": "e", "ë": "e",
	"í": "i", "ì": "i", "î": "i", "ï": "i", "ó": "o", "ò": "o", "ô": "o", "õ": "o", "ö": "o",
	"ú": "u", "ù": "u", "û": "u", "ü": "u", "ç": "c", "ñ": "n",
}

## Um jogo que a busca conhece, anotado ao abrir: digitar só filtra esta lista.
class Entry:
	var app_id: int = 0
	var name: String = ""
	## O nome sem acentos e em minúsculas, para filtrar.
	var folded: String = ""
	## A porta dele. null = não tem porta (mora numa estante).
	var portal: GamePortal = null
	var state: GamePortal.State = GamePortal.State.READY
	## Metros até lá (INF = o mundo ainda não sabe onde ele fica).
	var distance: float = INF
	## Um amigo, como o mundo o conta ({} = é um jogo).
	var friend: Dictionary = {}

	## Quem é, para a escolha continuar nele quando a lista se refaz.
	func key() -> String:
		return str(friend["id"]) if not friend.is_empty() else str(app_id)


var _field: LineEdit
var _list: VBoxContainer
var _empty: Label
## Todos os jogos que dá para achar (medidos ao abrir).
var _entries: Array[Entry] = []
## Jogos na lista agora (na ordem mostrada) e qual está escolhido.
var _results: Array[Entry] = []
var _rows: Array[PanelContainer] = []
var _selected: int = 0
## O primeiro resultado que aparece na janela.
var _scroll: int = 0
## "9 a 16 de 30" (só com mais de MAX_RESULTS resultados).
var _more: Label
var _sound: AudioStreamPlayer
## Texto do Enter na dica (em casa vira "ir até a porta").
var _enter_hint: Label
## O amigo que está esperando por você ("" = ninguém), quanto falta, onde ele parou e até onde
## vai a faixa.
var _waiting_id: String = ""
var _waiting_left: float = 0.0
var _waiting_spot: Vector3 = Vector3.ZERO
var _waiting_target: Vector3 = Vector3.ZERO
var _tick: float = 0.0


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var panel := PanelContainer.new()
	panel.theme = HubTheme.get_theme()
	panel.theme_type_variation = &"HubPanelStrong"
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -WIDTH / 2.0
	panel.offset_right = WIDTH / 2.0
	panel.offset_top = TOP
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)

	_field = LineEdit.new()
	_field.placeholder_text = "Buscar um jogo ou um amigo…"
	_field.text_changed.connect(func(_text: String) -> void: _update_results())
	_field.text_submitted.connect(func(_text: String) -> void: _confirm())
	_field.gui_input.connect(_on_field_input)
	column.add_child(_field)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	column.add_child(_list)
	_empty = _label("Nada com esse nome.", &"HubCaption")
	column.add_child(_empty)
	_more = _label("", &"HubCaption")
	column.add_child(_more)
	column.add_child(_hint_row())

	_sound = AudioStreamPlayer.new()
	_sound.stream = CHOOSE_SOUND
	_sound.bus = &"Efeitos"
	_sound.volume_db = -12.0
	add_child(_sound)

	# A conta pode chegar com a busca aberta. "Deferred": a vila escuta o mesmo sinal
	# e arruma os moradores dela primeiro.
	OwnedGames.loaded.connect(_regather, CONNECT_DEFERRED)
	# Amigos que entram, saem ou são escondidos: o dono dos corpos ouve primeiro.
	FriendsService.friends_changed.connect(_regather, CONNECT_DEFERRED)
	FriendsService.avatar_ready.connect(_on_avatar_ready, CONNECT_DEFERRED)


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("release_mouse") or event.is_action_pressed("ui_cancel") \
			or event.is_action_pressed("search_game")):
		close()
		get_viewport().set_input_as_handled()
	elif not visible and event.is_action_pressed("search_game") and can_open():
		open()
		get_viewport().set_input_as_handled()
	elif visible and event is InputEventJoypadButton and event.pressed:
		# Controle: A escolhe (como o Enter) e X vai até a porta (como o Shift+Enter).
		if event.button_index == JOY_BUTTON_A:
			_confirm()
		elif event.button_index == JOY_BUTTON_X:
			travel_to_selected()
		else:
			return
		get_viewport().set_input_as_handled()


## Dá para abrir agora? Não com um jogo abrindo/rodando, na porta, na
## abertura ou com o menu de pausa aberto.
func can_open() -> bool:
	var player := get_parent() as Player
	return not GameLauncher.is_busy() and not HubWindow.is_sleeping \
			and not ScreenFade.door_charge.visible and ScreenFade.get_amount() < 0.5 \
			and not (player != null and (player.in_intro or player.world_loading or player.is_traveling() or player.is_overlay_open()))


func open() -> void:
	_gather()
	_update_hint()
	_field.text = ""
	_update_results()
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_field.grab_focus()
	opened.emit()


func close() -> void:
	if not visible:
		return
	visible = false
	_field.release_focus()
	if not HubWindow.is_sleeping:
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func is_open() -> bool:
	return visible


## O resultado escolhido (para os testes e para quem quiser saber).
func get_selected_index() -> int:
	return _selected


## Quantos resultados aparecem na janela agora.
func get_visible_count() -> int:
	return _rows.size()


## Os nomes na lista agora, TODOS os que combinam (para os testes).
func get_result_names() -> PackedStringArray:
	var names := PackedStringArray()
	for entry in _results:
		names.append(entry.name)
	return names


## Digita (usado nos testes, e igual a digitar no campo).
func set_query(text: String) -> void:
	_field.text = text
	_update_results()


## Confirma o jogo escolhido na lista (igual a apertar Enter).
func choose_selected() -> void:
	_choose(_selected)


## Viaja até a porta do jogo escolhido (igual a apertar Shift+Enter).
func travel_to_selected() -> void:
	_travel(_selected)


## O jogador está em casa? Lá não há ruas, então a faixa de luz não serve:
## o Enter vira "ir até a porta" (igual ao Shift+Enter).
func _is_indoors() -> bool:
	var player := get_parent() as Player
	return player != null and player.is_indoors()


func _update_hint() -> void:
	var at_friend := _selected < _results.size() and not _results[_selected].friend.is_empty()
	_enter_hint.text = ("ir até perto" if at_friend else "ir até a porta") if _is_indoors() else "acender o caminho"


# --- Resultados ------------------------------------------------------------------

## Anota os jogos: os das portas do mundo e, depois, os sem porta do bairro que
## mora fora da grade.
func _gather() -> void:
	_entries.clear()
	var player := get_parent() as Node3D
	if player == null:
		return
	for friend: Dictionary in _friends_now():
		var found := _add_entry(0, friend["name"], GamePortal.State.READY)
		found.friend = friend
		found.distance = player.global_position.distance_to(friend["spot"])
	var with_door: Dictionary[int, bool] = {}
	for node in get_tree().get_nodes_in_group("game_portal"):
		var portal := node as GamePortal
		if portal != null and portal.app_id > 0:
			with_door[portal.app_id] = true
			var entry := _add_entry(portal.app_id, portal.get_game_name(), portal.get_state())
			entry.portal = portal
			entry.distance = player.global_position.distance_to(portal.get_return_transform().origin)
	if get_tree().get_first_node_in_group("game_place") == null:
		return  # neste mundo ninguém guarda jogo sem porta
	for game: SteamGame in OwnedGames.get_games():
		if with_door.has(game.app_id):
			continue
		var district := Profiles.district(GameCategories.get_category_id(game.app_id))
		if district == null or district.place == null:
			continue
		var entry := _add_entry(game.app_id, game.name, GamePortal.state_of(game.app_id))
		var spot := _find_spot(game.app_id)
		if not spot.is_empty():
			entry.distance = player.global_position.distance_to((spot["arrival"] as Transform3D).origin)


func _add_entry(app_id: int, game_name: String, state: GamePortal.State) -> Entry:
	var entry := Entry.new()
	entry.app_id = app_id
	entry.name = game_name
	entry.folded = _fold(game_name)
	entry.state = state
	_entries.append(entry)
	return entry


## Onde o mundo diz que está um jogo sem porta ({} = ninguém sabe). Veja
## Village.find_game.
func _find_spot(app_id: int) -> Dictionary:
	for place in get_tree().get_nodes_in_group("game_place"):
		var spot: Dictionary = place.call("find_game", app_id)
		if not spot.is_empty():
			return spot
	return {}


## A conta ou os amigos mudaram com a busca aberta. A escolha segue no mesmo; se ele saiu, fica
## no mesmo lugar da lista.
func _regather() -> void:
	if not visible:
		return
	var chosen := _results[_selected].key() if _selected < _results.size() else ""
	var at := _selected
	_gather()
	_update_results()
	for i in _results.size():
		if _results[i].key() == chosen:
			at = i
	if not _results.is_empty():
		_select(mini(at, _results.size() - 1))


func _on_avatar_ready(_steam_id: String, _texture: Texture2D) -> void:
	_regather()


## Filtra pelo nome (sem ligar para maiúsculas e acentos). Os prontos vêm
## primeiro; depois os que COMEÇAM com o texto; depois, os mais perto.
func _update_results() -> void:
	var query := _fold(_field.text.strip_edges())
	var matches: Array[Entry] = []
	for entry in _entries:
		if query.is_empty() or entry.folded.contains(query):
			matches.append(entry)
	matches.sort_custom(func(a: Entry, b: Entry) -> bool:
		var a_ready := a.state == GamePortal.State.READY
		if a_ready != (b.state == GamePortal.State.READY):
			return a_ready
		var a_starts := a.folded.begins_with(query)
		if a_starts != b.folded.begins_with(query):
			return a_starts
		# A estante inteira fica à mesma distância: aí vale o nome.
		if a.distance != b.distance:
			return a.distance < b.distance
		return a.folded < b.folded)
	_results = matches
	_selected = 0
	_scroll = 0
	_rebuild_rows()


func _rebuild_rows() -> void:
	for row in _list.get_children():
		_list.remove_child(row)
		row.queue_free()
	_rows.clear()
	for i in range(_scroll, mini(_scroll + MAX_RESULTS, _results.size())):
		var row := _make_row(_results[i], i)
		_list.add_child(row)
		_rows.append(row)
	_empty.visible = _results.is_empty()
	_more.visible = _results.size() > MAX_RESULTS
	_more.text = "%d a %d de %d" % [_scroll + 1, _scroll + _rows.size(), _results.size()]
	_paint_selection()


func _make_row(entry: Entry, index: int) -> PanelContainer:
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	row.add_child(content)
	row.gui_input.connect(_on_row_input.bind(index))
	if not entry.friend.is_empty():
		_fill_friend_row(content, entry)
		return row
	# Quem não está pronto fica com o nome mais apagado e diz o porquê ao lado.
	var is_ready := entry.state == GamePortal.State.READY
	var game_name := _label(entry.name, &"HubBody" if is_ready else &"HubBodyLight")
	game_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	game_name.clip_text = true
	game_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	content.add_child(game_name)
	if entry.state == GamePortal.State.NOT_INSTALLED:
		content.add_child(_label("para instalar", &"HubCaption"))
	elif entry.state == GamePortal.State.INSTALLING:
		content.add_child(_label("instalando", &"HubStatusOk"))
	var category_id := GameCategories.get_category_id(entry.app_id)
	var district := GameCategories.get_category_name(category_id).split(" e ")[0]
	var district_label := _label(district, &"HubCaption")
	HubTheme.tint(district_label, GameCategories.get_neon_color(category_id))  # o neon do bairro é dado
	content.add_child(district_label)
	_add_distance(content, entry)
	return row


## A linha de um amigo: a foto redonda (é o que a separa de um jogo de mesmo nome), o nome e
## onde ele está.
func _fill_friend_row(content: HBoxContainer, entry: Entry) -> void:
	var face := Control.new()
	face.custom_minimum_size = Vector2(FACE, FACE)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.draw.connect(MapView.draw_face.bind(face, Vector2(FACE, FACE) / 2.0, FACE / 2.0 - 1.0, entry.friend))
	content.add_child(face)
	var friend_name := _label(entry.name, &"HubBody")
	friend_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	friend_name.clip_text = true
	friend_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	content.add_child(friend_name)
	var where := _label(entry.friend["where"], &"HubCaption")
	HubTheme.tint(where, entry.friend["color"])  # a cor do status é dado
	where.clip_text = true
	where.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	where.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	content.add_child(where)
	_add_distance(content, entry)


func _add_distance(content: HBoxContainer, entry: Entry) -> void:
	if entry.distance < INF:
		content.add_child(_label("· %d m" % (roundi(entry.distance / 10.0) * 10), &"HubCaption"))


func _on_row_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.shift_pressed:
			_travel(index)
		else:
			_choose(index)
	elif event is InputEventMouseMotion and _selected != index:
		_selected = index
		_paint_selection()


func _paint_selection() -> void:
	for i in _rows.size():
		_rows[i].theme_type_variation = &"HubRowSelected" if _scroll + i == _selected else &"HubRow"
	_update_hint()


## Enter (ou o A do controle): acende o caminho; com Shift, ou em casa, viaja.
func _confirm() -> void:
	if Input.is_key_pressed(KEY_SHIFT) or _is_indoors():
		travel_to_selected()
	else:
		_choose(_selected)


func _on_field_input(event: InputEvent) -> void:
	if _results.is_empty():
		return
	if event.is_action_pressed("ui_down"):
		_select((_selected + 1) % _results.size())
		_field.accept_event()
	elif event.is_action_pressed("ui_up"):
		_select((_selected - 1 + _results.size()) % _results.size())
		_field.accept_event()


## Escolhe o resultado "index" e rola a janela até ele.
func _select(index: int) -> void:
	_selected = index
	var first := clampi(_scroll, maxi(index - MAX_RESULTS + 1, 0), index)
	if first != _scroll:
		_scroll = first
		_rebuild_rows()
	else:
		_paint_selection()


func _choose(index: int) -> void:
	if index < 0 or index >= _results.size():
		return
	if _is_indoors():
		_travel(index)
		return
	var entry := _results[index]
	close()
	_sound.play()
	if not entry.friend.is_empty():
		_call_friend(str(entry.friend["id"]))
		return
	if entry.portal != null:
		get_tree().call_group("route_guide", "show_route", get_parent(), entry.portal)
	else:
		var spot := await _open_spot(entry.app_id)
		if spot.is_empty():
			return
		get_tree().call_group("route_guide", "show_route_to", get_parent(), spot["door"],
				GameCategories.get_neon_color(GameCategories.get_category_id(entry.app_id)))
	game_chosen.emit(entry.app_id)


## Viagem rápida: leva o jogador à frente da porta (ou da estante), virado para
## ela. Não abre o jogo.
func _travel(index: int) -> void:
	if index < 0 or index >= _results.size():
		return
	var entry := _results[index]
	var player := get_parent() as Player
	close()
	if player == null or GameLauncher.is_busy():
		return
	_sound.play()
	if not entry.friend.is_empty():
		_join_friend(player, str(entry.friend["id"]))
		return
	if entry.portal != null:
		player.travel_to(entry.portal.get_arrival_transform(), entry.name)
		return
	var spot := await _open_spot(entry.app_id)
	if not spot.is_empty():
		player.travel_to(spot["arrival"], entry.name)


## O lugar de um jogo sem porta, já com a estante aberta na página dele. Chame
## depois de fechar a busca: com o mundo em pausa, a vila não mexe na estante, e o
## que chegou nesse meio tempo (a conta) só entra nela uns quadros depois.
func _open_spot(app_id: int) -> Dictionary:
	var spot := _find_spot(app_id)
	for i in 2:
		if not spot.is_empty():
			break
		await get_tree().process_frame
		spot = _find_spot(app_id)
	if not spot.is_empty() and spot["shelf"] != null:
		(spot["shelf"] as LibraryShelf).show_game(app_id)
	return spot


# --- Os amigos ----------------------------------------------------------------

func _friends_now() -> Array[Dictionary]:
	var map := get_tree().get_first_node_in_group("world_map")
	if map == null or not map.has_method("get_map_friends"):
		return []
	return map.get_map_friends()


## Como ele está agora ({} = saiu ou foi escondido).
func _friend_now(steam_id: String) -> Dictionary:
	for friend: Dictionary in _friends_now():
		if friend["id"] == steam_id:
			return friend
	return {}


## Pede que ele espere (s); 0 o solta.
func _hold(steam_id: String, seconds: float) -> void:
	get_tree().call_group("friend_crowd", "hold", steam_id, seconds)


## A faixa de luz até onde ele está agora, e ele espera.
func _call_friend(steam_id: String) -> void:
	_stop_waiting(true)
	var friend := _friend_now(steam_id)
	var player := get_parent() as Node3D
	if friend.is_empty() or player == null:
		return
	_hold(steam_id, WAIT_SECONDS)
	var door: Dictionary = friend["door"]
	var target: Transform3D
	if door.is_empty():
		target = _facing(friend["spot"], player.global_position)
	else:
		target = door["door"]
		if door["shelf"] != null:
			(door["shelf"] as LibraryShelf).show_game(FriendsService.get_friend(steam_id).game_id)
	# A cor do estado é clara, para a letra pequena; no chão, o brilho da faixa a deixava branca.
	var color: Color = friend["color"]
	color = Color.from_hsv(color.h, minf(color.s * ROUTE_TONE.x, 1.0), ROUTE_TONE.y)
	get_tree().call_group("route_guide", "show_route_to", player, target, color, WAIT_SECONDS)
	_waiting_id = steam_id
	_waiting_left = WAIT_SECONDS
	_waiting_spot = friend["spot"]
	_waiting_target = target.origin


## O atalho: até perto dele. Na porta, a chegada de sempre.
func _join_friend(player: Player, steam_id: String) -> void:
	_stop_waiting(false)
	var friend := _friend_now(steam_id)
	if friend.is_empty():
		return
	var door: Dictionary = friend["door"]
	var arrival: Transform3D = door["arrival"] if not door.is_empty() else _near(player, friend["spot"])
	if not door.is_empty() and door["shelf"] != null:
		(door["shelf"] as LibraryShelf).show_game(FriendsService.get_friend(steam_id).game_id)
	_hold(steam_id, ARRIVED_GRACE)
	player.travel_to(arrival, friend["name"])


## Um lugar no chão, com "origin" e o +Z virado para "toward".
static func _facing(origin: Vector3, toward: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(toward.x - origin.x, toward.z - origin.z)), origin)


## A NEAR metros dele, onde haja chão e nada no meio; você chega olhando para ele.
func _near(player: Player, spot: Vector3) -> Transform3D:
	var space := player.get_world_3d().direct_space_state
	var body := CylinderShape3D.new()
	body.radius = 0.4
	body.height = 1.4
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = 1
	# O corpo dele e o seu não contam como parede.
	var skip: Array[RID] = [player.get_rid()]
	for node: Node in get_tree().get_nodes_in_group(FriendNpc.GROUP):
		var npc := node as Node3D
		if npc.global_position.distance_to(spot) < 0.1:
			for solid: Node in npc.find_children("*", "CollisionObject3D", true, false):
				skip.append((solid as CollisionObject3D).get_rid())
	query.exclude = skip
	var toward := player.global_position - spot
	var front := atan2(toward.x, toward.z)
	for turn: float in NEAR_TURNS:
		var there := spot + Vector3(0.0, 0.0, NEAR).rotated(Vector3.UP, front + deg_to_rad(turn))
		query.transform.origin = spot + Vector3.UP * 0.95
		query.motion = there - spot
		if space.cast_motion(query)[0] < 1.0:
			continue
		var floor_ray := PhysicsRayQueryParameters3D.create(there + Vector3.UP, there + Vector3.DOWN * 2.0, 1, skip)
		var floor_hit := space.intersect_ray(floor_ray)
		if floor_hit.is_empty():
			continue
		there.y = (floor_hit["position"] as Vector3).y + 0.05
		return _facing(there, there * 2.0 - spot)  # o +Z para longe dele: você olha para ele
	var ahead := spot + Vector3(0.0, 0.05, NEAR).rotated(Vector3.UP, front)
	return _facing(ahead, ahead * 2.0 - spot)


## Esquece a espera. "release" o solta já; sem ele, o último pedido de espera continua.
func _stop_waiting(release: bool) -> void:
	if _waiting_id.is_empty():
		return
	if release:
		_hold(_waiting_id, 0.0)
	_waiting_id = ""


func _process(delta: float) -> void:
	if _waiting_id.is_empty() or get_tree().paused:
		return
	_waiting_left -= delta
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = WAIT_TICK
	var guide: Node = null
	for node: Node in get_tree().get_nodes_in_group("route_guide"):
		if node.call("has_route") and (node.call("get_target_position") as Vector3).is_equal_approx(_waiting_target):
			guide = node
	var player := get_parent() as Node3D
	var arrived := player.global_position.distance_to(_waiting_spot) < ARRIVED \
			or player.global_position.distance_to(_waiting_target) < ARRIVED
	var friend := _friend_now(_waiting_id)
	# Saiu, foi para outro lugar ou cansou: a faixa apontaria para ninguém.
	if friend.is_empty() or _waiting_spot.distance_to(friend["spot"]) > STRAYED or _waiting_left <= 0.0:
		if guide != null:
			guide.call("clear_route")
		_stop_waiting(true)
	elif guide == null:
		if arrived:
			_hold(_waiting_id, ARRIVED_GRACE)
		_stop_waiting(not arrived)
	else:
		# A ficha, ao fechar, solta o amigo: com a faixa acesa, pede-se de novo.
		_hold(_waiting_id, _waiting_left)


# --- Peças --------------------------------------------------------------------

func _hint_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(KeyHint.create("nav"))
	row.add_child(_label("escolher", &"HubCaption"))
	row.add_child(_spacer(10))
	row.add_child(KeyHint.create("confirm"))
	_enter_hint = _label("acender o caminho", &"HubCaption")
	row.add_child(_enter_hint)
	row.add_child(_spacer(10))
	row.add_child(KeyHint.create("travel"))
	row.add_child(_label("ir até lá", &"HubCaption"))
	row.add_child(_spacer(10))
	row.add_child(KeyHint.create("back"))
	row.add_child(_label("fechar", &"HubCaption"))
	return row


func _spacer(width: float) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(width, 0.0)
	return spacer


func _label(text: String, variation: StringName) -> Label:
	var label := HubTheme.label(text, variation)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Minúsculas e sem acentos.
static func _fold(text: String) -> String:
	var folded := text.to_lower()
	for accented in ACCENTS:
		folded = folded.replace(accented, ACCENTS[accented])
	return folded
