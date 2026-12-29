extends SceneTree
## Teste de esconder um amigo (Fase 27.3): a lista no config.cfg, o filtro no FriendsService e no
## FriendRecents, a porta, o mural, o rastro e a lista "Escondidos" das Configurações.
##
## Os amigos são inventados. Guarda o config.cfg antes e devolve no fim.

const CONFIG := "user://config.cfg"
const BALATRO := 2379780

const At := preload("res://tests/friends_at.gd")

var failures := 0
var app: Node
var service: Node
var recents: Node
var client: GDScript
var friends_notices := 0
var recents_notices := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var backup := FileAccess.get_file_as_string(CONFIG)
	await process_frame
	load("res://tests/quiet_friends.gd").install(root)
	app = root.get_node("AppConfig")
	service = root.get_node("FriendsService")
	recents = root.get_node("FriendRecents")
	client = load("res://autoload/platform/steam_client.gd")
	app._config.set_value("steam", "hidden_friends", "")

	await _check_origin()
	_check_config_values()
	_check_config_file()
	await _check_settings_list()

	_restore(backup)
	_check("config.cfg restaurado", FileAccess.get_file_as_string(CONFIG) == backup)
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


# --- Some na origem --------------------------------------------------------------------------

func _check_origin() -> void:
	print("== antes de esconder ==")
	var portal: Node = load("res://components/game_portal/game_portal.tscn").instantiate()
	portal.app_id = BALATRO
	root.add_child(portal)
	var crowd := At.lone_crowd(root)
	var wall: Node = load("res://worlds/home/friends_wall.gd").new()
	root.add_child(wall)
	await process_frame

	# Ana e Bia jogam o Balatro; Caio só está online. Os três jogaram o Balatro há pouco.
	_set_friends()
	for i in [1, 2, 3]:
		recents._recent[_id(i)] = recents.parse_games([{"appid": float(BALATRO), "name": "Balatro",
				"playtime_2weeks": 100.0 - i}])
	service._enabled = true  # ligado, para um pedido à Steam aparecer (o endereço de verdade não sai)
	recents._last_read_ms = Time.get_ticks_msec()
	recents._playing.assign({_id(1): BALATRO, _id(2): BALATRO})
	recents._queue.clear()
	_check("os três online, dois no jogo", _online() == ["Ana", "Bia", "Caio"] and _playing() == ["Ana", "Bia"])
	_check("a porta tem os dois", await _at_door(portal) == ["Ana", "Bia"])
	_check("o mural tem os três", wall.get_friend_names() == ["Ana", "Bia", "Caio"])
	_check("o rastro tem os três", recents.who_played(BALATRO) == [_id(1), _id(2), _id(3)]
			and recents.phrase(BALATRO) == "Ana e mais 2 jogaram aqui há pouco")

	print("== escondida ==")
	service.friends_changed.connect(func() -> void: friends_notices += 1)
	recents.changed.connect(func() -> void: recents_notices += 1)
	app.hide_friend(_id(1))
	_check("um aviso dos amigos e um do rastro, na hora (%d, %d)" % [friends_notices, recents_notices],
			friends_notices == 1 and recents_notices == 1)
	_check("sem consultar a Steam", service._pending_kind == "" and recents._queue.is_empty() and recents._active.is_empty())
	_check("some da lista e dos que jogam", _online() == ["Bia", "Caio"] and _playing() == ["Bia"])
	_check("some da porta", await _at_door(portal) == ["Bia"])
	_check("some do mural", wall.get_friend_names() == ["Bia", "Caio"])
	_check("some do rastro", recents.who_played(BALATRO) == [_id(2), _id(3)] and recents.get_recent(_id(1)).is_empty()
			and recents.phrase(BALATRO) == "Bia e Caio jogaram aqui há pouco")
	_check("uma visita dela ainda tem nome", service.get_friend(_id(1)) != null and service.get_friend(_id(1)).name == "Ana"
			and service.get_friend_ids().has(_id(1)))
	_set_friends()
	_check("a consulta seguinte não a traz de volta", _online() == ["Bia", "Caio"] and await _at_door(portal) == ["Bia"])
	_check("e ela não vira \"fechou o jogo\"", recents._queue.is_empty() and recents._playing.has(_id(1)))

	print("== mostrar de novo ==")
	friends_notices = 0
	recents_notices = 0
	app.show_friend(_id(1))
	_check("os dois avisos na hora", friends_notices >= 1 and recents_notices >= 1 and recents._queue.is_empty())
	_check("volta à lista, à porta e ao mural", _online() == ["Ana", "Bia", "Caio"] and await _at_door(portal) == ["Ana", "Bia"]
			and wall.get_friend_names() == ["Ana", "Bia", "Caio"])
	_check("e ao rastro, sem pedir nada", recents.phrase(BALATRO) == "Ana e mais 2 jogaram aqui há pouco")

	crowd.queue_free()
	portal.queue_free()
	wall.queue_free()
	recents._recent.clear()
	recents._playing.clear()
	service._enabled = false


# --- A lista no config.cfg --------------------------------------------------------------------

func _check_config_values() -> void:
	print("== o que entra na lista ==")
	var sections: Array[String] = []
	var record := func(section: String, key: String) -> void: sections.append(section + "/" + key)
	app.settings_changed.connect(record)
	app.hide_friend(_id(1))
	app.hide_friend(_id(2))
	app.hide_friend(_id(1))
	_check("esconder guarda uma vez cada, com um aviso por mudança", app.get_hidden_friends() == PackedStringArray([_id(1), _id(2)])
			and sections == ["steam/hidden_friends", "steam/hidden_friends"])
	var text := FileAccess.get_file_as_string(CONFIG)
	_check("gravado na seção [steam]", text.get_slice("[steam]", 1).get_slice("\n[", 0).contains(
			'hidden_friends="%s,%s"' % [_id(1), _id(2)]))
	_check("sem apagar os comentários", text.contains("; Seu SteamID64") and text.contains("friends_enabled=true"))
	for bad in _bad_ids():
		app.hide_friend(bad)
	app.show_friend(_id(7))
	_check("ID ruim não entra, e mostrar quem não está não muda nada", app.get_hidden_friends().size() == 2 and sections.size() == 2
			and FileAccess.get_file_as_string(CONFIG) == text)
	app.show_friend(_id(1))
	app.show_friend(_id(2))
	_check("mostrar esvazia", app.get_hidden_friends().is_empty() and FileAccess.get_file_as_string(CONFIG).contains('hidden_friends=""'))
	app.settings_changed.disconnect(record)

	print("== valores estranhos no arquivo ==")
	for value: Variant in [5, 2.5, true, [], [_id(1)], {}, PackedStringArray([_id(1)]), "", "lixo", ",,,",
			_id(1).to_int()]:  # o ID escrito sem aspas vira número
		app._config.set_value("steam", "hidden_friends", value)
		_check("valor %s: lista vazia" % type_string(typeof(value)), app.get_hidden_friends().is_empty())
	app._config.set_value("steam", "hidden_friends", ",".join(PackedStringArray(_bad_ids()) + PackedStringArray([" %s " % _id(3), _id(3)])))
	_check("no meio do lixo, o ID certo entra uma vez", app.get_hidden_friends() == PackedStringArray([_id(3)]))

	print("== o teto ==")
	var many := PackedStringArray()
	for i in app.MAX_HIDDEN_FRIENDS + 100:
		many.append(_id(i + 1))
	app._config.set_value("steam", "hidden_friends", ",".join(many))
	_check("a lista comprida é cortada (%d)" % app.get_hidden_friends().size(), app.get_hidden_friends().size() == 300)
	app.hide_friend(_id(900))
	var ids: PackedStringArray = app.get_hidden_friends()
	_check("com a lista cheia, o novo entra e o mais antigo sai", ids.size() == 300 and ids.has(_id(900)) and not ids.has(_id(1))
			and ids.has(_id(2)))
	app.hide_friend(_id(901))
	app.show_friend(_id(901))
	app._config.set_value("steam", "hidden_friends", "")


## Cada caso é um AppConfig novo lendo o arquivo do disco, como o hub ao abrir.
func _check_config_file() -> void:
	print("== o arquivo no disco ==")
	app.hide_friend(_id(1))
	var again := _open_config()
	_check("a lista vale na próxima abertura", again.get_hidden_friends() == PackedStringArray([_id(1)]))
	again.free()

	var second := _open_config(true)
	var text := FileAccess.get_file_as_string(CONFIG)
	second.hide_friend(_id(2))
	second.show_friend(_id(1))
	_check("a segunda janela muda só na memória", second.get_hidden_friends() == PackedStringArray([_id(2)])
			and FileAccess.get_file_as_string(CONFIG) == text)
	second.free()

	for broken: String in ["[steam]\nhidden_friends=[\"abc\n", "[steam\nhidden_friends=\"x\"\n\u0001{{{", "[steam]\nhidden_friends=5\n",
			"[steam]\nhidden_friends=[1, 2]\n", "[steam]\nhidden_friends=\"%s\n" % _id(1)]:
		_restore(broken)
		var config := _open_config()
		var empty: bool = config.get_hidden_friends().is_empty()
		config.hide_friend(_id(2))
		_check("arquivo quebrado ou com tipo errado não trava", empty and config.get_hidden_friends() == PackedStringArray([_id(2)]))
		config.free()
	app._config.set_value("steam", "hidden_friends", "")


func _open_config(read_only: bool = false) -> Node:
	var config: Node = load("res://autoload/app_config.gd").new()
	config._read_only = read_only
	root.add_child(config)
	return config


# --- Configurações › Amigos -------------------------------------------------------------------

func _check_settings_list() -> void:
	print("== a lista nas Configurações ==")
	_set_friends()
	var holder := Control.new()
	holder.size = Vector2(520.0, 700.0)
	root.add_child(holder)
	var view: Node = load("res://ui/settings_view.gd").new()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(view)
	view.refresh()
	view.show_tab("Amigos")
	await process_frame
	var page: Control = view._contents[2]
	_check("vazia, ela não aparece", view._hidden_buttons.is_empty() and not _texts(page).has("ESCONDIDOS"))

	app.hide_friend(_id(1))
	app.hide_friend(_id(2))
	app.hide_friend(_id(8))  # já não é amigo
	await process_frame
	var texts := _texts(page)
	_check("aparece na hora, com os nomes", texts.has("ESCONDIDOS") and texts.has("Ana") and texts.has("Bia")
			and texts.has("Amigo da Steam") and view._hidden_buttons.size() == 3)
	_check("nenhum ID na tela", texts.filter(func(t: String) -> bool: return t.contains("7656119")).is_empty())
	var buttons: Array = view._hidden_buttons
	_check("o foco desce de um botão ao outro", _below(buttons[0]) == buttons[1] and _below(buttons[1]) == buttons[2]
			and _below(buttons[2]) == view._tab_buttons[2])
	var forget: Control = view._forget_key_button
	_check("e chega neles vindo de cima", _below(forget if forget.visible else _save_button(page)) == buttons[0])

	var middle: Button = buttons[1]
	middle.grab_focus()
	_set_friends()
	await process_frame
	_check("a consulta de cada minuto não tira o foco", is_instance_valid(middle) and root.gui_get_focus_owner() == middle)
	middle.pressed.emit()
	await process_frame
	_check("\"Mostrar de novo\" mostra só aquele", app.get_hidden_friends() == PackedStringArray([_id(1), _id(8)])
			and _online() == ["Bia", "Caio"])
	_check("e o foco vai para o botão do mesmo lugar", view._hidden_buttons.size() == 2
			and root.gui_get_focus_owner() == view._hidden_buttons[1])
	view._hidden_buttons[1].pressed.emit()
	await process_frame
	_check("no último, sobe um", root.gui_get_focus_owner() == view._hidden_buttons[0])
	view._hidden_buttons[0].pressed.emit()
	await process_frame
	_check("sem ninguém, a lista some e o foco vai para a aba", app.get_hidden_friends().is_empty()
			and not _texts(page).has("ESCONDIDOS") and root.gui_get_focus_owner() == view._tab_buttons[2])

	for i in 40:
		app.hide_friend(_id(100 + i))
	await process_frame
	await process_frame
	var scroll: ScrollContainer = view._pages[2]
	view._hidden_buttons[39].grab_focus()
	await process_frame
	await process_frame
	_check("com muitos, a página rola até o foco (%d)" % scroll.scroll_vertical, view._hidden_buttons.size() == 40
			and scroll.scroll_vertical > 0 and scroll.get_global_rect().grow(1.0).encloses(view._hidden_buttons[39].get_global_rect()))
	holder.queue_free()


# --- Ajuda ------------------------------------------------------------------------------------

## Ana e Bia jogando o Balatro, Caio online.
func _set_friends() -> void:
	var friends: Array[SteamFriend] = []
	for info: Array in [[1, "Ana", BALATRO], [2, "Bia", BALATRO], [3, "Caio", 0]]:
		var friend := SteamFriend.new()
		friend.steam_id = _id(info[0])
		friend.name = info[1]
		friend.status = 1
		friend.game_id = info[2]
		friends.append(friend)
	service._friend_ids = PackedStringArray([_id(1), _id(2), _id(3)])
	service._set_friends(friends)


func _id(number: int) -> String:
	return "76561190000%06d" % number


func _bad_ids() -> Array[String]:
	return ["", "7656119000000000", "765611900000000012", "7656119000000000a", "-7656119000000001", "+7656119000000001",
			"7656119 000000001", "76561190000.00001"]


func _online() -> Array:
	return service.get_online_friends().map(func(f: SteamFriend) -> String: return f.name)


func _playing() -> Array:
	return service.get_friends_playing(BALATRO).map(func(f: SteamFriend) -> String: return f.name)


func _at_door(portal: Node) -> Array:
	await process_frame
	return At.door(self, portal).map(func(npc: Node) -> String: return npc.friend.name)


func _texts(page: Control) -> Array:
	return page.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)


func _below(control: Control) -> Node:
	return control.get_node(control.focus_neighbor_bottom)


func _save_button(page: Control) -> Button:
	for button: Button in page.find_children("*", "Button", true, false):
		if button.text == "Salvar e conectar":
			return button
	return null


func _restore(text: String) -> void:
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
