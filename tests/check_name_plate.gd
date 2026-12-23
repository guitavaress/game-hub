extends SceneTree
## Teste da plaquinha (Fase 25.7): a foto ao lado do nome, a opção que esconde
## tudo, a foto que chega depois, o nome comprido e uma cobrindo a outra.
## Guarda o config.cfg antes e devolve no fim.

const CONFIG := "user://config.cfg"

var failures := 0
## Os scripts, carregados só depois dos autoloads.
var _plate_script: GDScript
var _app: Node
var _camera: Camera3D


func _initialize() -> void:
	_run()


func _run() -> void:
	var backup := FileAccess.get_file_as_string(CONFIG)
	await process_frame
	_app = root.get_node("AppConfig")
	load("res://tests/quiet_friends.gd").install(root)  # sem os amigos de verdade
	_plate_script = load("res://components/name_plate/name_plate.gd")
	_app.set_friend_plates(true)
	_camera = Camera3D.new()
	root.add_child(_camera)
	_camera.position = Vector3(0.0, 2.0, 3.0)
	_camera.current = true

	await _check_content()
	await _check_friend()
	await _check_overlap()

	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit(0 if failures == 0 else 1)


func _check_content() -> void:
	print("\n== o que ela mostra ==")
	var plate = _make("Ana", "Jogando agora")
	await process_frame
	var labels: Array[Node] = plate.find_children("*", "Label3D", true, false)
	_check("nome e estado, sem contorno", labels.size() == 2
			and labels.all(func(l: Label3D) -> bool: return l.outline_size == 0))
	_check("sem foto: só o texto, sem buraco no lugar dela", not plate._photo.visible
			and plate._name_label.offset.x == 0.0 and plate._state_label.offset.x == 0.0)
	_check("tudo some pela distância (5 m, esmaece em 1 m)", plate.get_children().all(_has_fade))
	_check("tudo nasce no mesmo ponto (gira junto)", plate.get_children().all(
			func(g: Node3D) -> bool: return g.position == Vector3.ZERO))
	print("   placa sem foto: %.3f x %.3f m" % [plate.size.x, plate.size.y])
	_check("na metade do tamanho (a de antes tinha uns 0,70 m de altura)", plate.size.y < 0.4)

	print("\n== a foto que chega depois ==")
	var before: Vector2 = plate.size
	plate.set_photo(_fake_photo())
	var side: float = plate.size.y * _plate_script.PHOTO_SIDE
	_check("a placa cresce um quadrado, e só na largura", is_equal_approx(plate.size.x, before.x + side)
			and is_equal_approx(plate.size.y, before.y))
	var photo_width: float = plate._photo.pixel_size * plate._photo.texture.get_width()
	var photo_middle: float = plate._photo.offset.x * plate._photo.pixel_size
	var name_width: float = _name_width(plate)
	var name_left: float = plate._name_label.offset.x * _plate_script.NAME_PIXEL - name_width / 2.0
	_check("a foto fica dentro da placa", photo_middle - photo_width / 2.0 >= -plate.size.x / 2.0)
	_check("à esquerda do nome, sem encostar", photo_middle + photo_width / 2.0 < name_left)
	plate.set_photo(null)
	_check("sem a foto de novo: volta ao tamanho de antes", plate.size.is_equal_approx(before) and not plate._photo.visible)

	print("\n== nome muito comprido ==")
	var long_name := "Um Nome De Amigo Que Nao Acaba Nunca ".repeat(4)
	plate.set_text(long_name, "Jogando The Elder Scrolls V: Skyrim Special Edition Anniversary", Color.GREEN)
	plate.set_photo(_fake_photo())
	var shown: String = plate._name_label.text
	_check("o nome é cortado com reticências", shown.ends_with("…") and shown.length() < long_name.length()
			and long_name.begins_with(shown.trim_suffix("…")))
	_check("e cabe na largura máxima", _name_width(plate) <= _plate_script.MAX_WIDTH + 0.001)
	_check("a placa não passa do máximo", plate.size.x <= _plate_script.MAX_WIDTH
			+ _plate_script.PLATE_PADDING.x * 2.0 + plate.size.y * _plate_script.PHOTO_SIDE + 0.001)
	plate.set_text("w".repeat(80), "x".repeat(80), Color.GREEN)
	_check("nem com uma palavra sem espaço", plate.size.x <= _plate_script.MAX_WIDTH
			+ _plate_script.PLATE_PADDING.x * 2.0 + plate.size.y * _plate_script.PHOTO_SIDE + 0.001)
	plate.free()


## O FriendNpc: a foto que chega pelo sinal e a opção desligada.
func _check_friend() -> void:
	print("\n== no holograma ==")
	var friend := SteamFriend.new()
	friend.steam_id = "76561190000000077"
	friend.name = "Caio"
	friend.status = SteamFriend.Status.ONLINE
	# Um endereço que não responde: a foto só chega pelo sinal, abaixo.
	friend.avatar_url = "https://127.0.0.1:9/0123456789abcdef_medium.jpg"
	var npc = load("res://components/friend_npc/friend_npc.gd").new()
	npc.friend = friend
	root.add_child(npc)
	await process_frame
	var plate = npc._plate
	_check("antes da foto chegar: só o texto", not plate._photo.visible and plate._name_label.text == "Caio")
	root.get_node("FriendsService").avatar_ready.emit(friend.steam_id, _fake_photo())
	_check("a foto que chega depois entra na plaquinha", plate._photo.visible)

	print("\n== a opção desligada ==")
	_app.set_friend_plates(false)
	_check("some tudo acima da cabeça, na hora (a foto também)", plate.get_children().all(
			func(g: Node3D) -> bool: return not g.is_visible_in_tree()))
	plate.set_photo(_fake_photo())
	_check("a foto que chega com a opção desligada não aparece", not plate._photo.is_visible_in_tree())
	var later = _make("Bia", "Disponível")
	_check("a plaquinha criada depois já nasce escondida", not later.visible)
	_check("olhar para o amigo ainda mostra o cartão", npc.get_look_label() == "Caio — %s" % friend.status_text())
	_check("gravou no config.cfg", "friend_plates=false" in FileAccess.get_file_as_string(CONFIG))
	_app.set_friend_plates(true)
	_check("ligada de novo, volta na hora", plate.visible and plate._photo.is_visible_in_tree() and later.visible)
	npc.free()
	later.free()


func _check_overlap() -> void:
	print("\n== uma cobrindo a outra ==")
	var near = _make("Perto", "Disponível")
	var far = _make("Longe", "Disponível")
	near.position = Vector3(0.0, 2.0, 0.5)
	far.position = Vector3(0.0, 2.0, -0.8)
	await _wait(0.5)
	_check("a mais longe esmaece", far.covered and is_equal_approx(far._name_label.modulate.a, _plate_script.COVERED_ALPHA))
	_check("a mais perto fica inteira", not near.covered and is_equal_approx(near._name_label.modulate.a, 1.0))

	far.position.x = 2.0
	await _wait(0.5)
	_check("lado a lado, as duas inteiras", not far.covered and not near.covered
			and is_equal_approx(far._name_label.modulate.a, 1.0))

	# Na mesma distância, uma em cima da outra: só uma esmaece.
	far.position = Vector3(0.1, 2.0, 0.5)
	await _wait(0.5)
	_check("à mesma distância, só uma das duas esmaece", far.covered != near.covered)

	# Na beirada do encontro das duas, o jogador mexendo de leve: não pisca.
	far.position = Vector3(0.0, 2.0, -0.8)
	await _wait(0.2)
	var edge := 0.0
	for i in 300:
		_camera.position.x = i * 0.01
		await process_frame
		if not far.covered:
			edge = _camera.position.x
			break
	_check("andando de lado, ela acaba livre (%.2f m)" % edge, edge > 0.0)
	var flips := 0
	var was: bool = far.covered
	for i in 60:
		_camera.position.x = edge + (0.02 if i % 2 == 0 else -0.02)
		await process_frame
		if far.covered != was:
			flips += 1
			was = far.covered
	_check("tremendo na beirada, não pisca (%d trocas)" % flips, flips <= 1)

	# Fora do alcance (some por distância), não esconde ninguém.
	_camera.position = Vector3(0.0, 2.0, 6.0)
	await _wait(0.3)
	_check("longe demais, ninguém conta", not near.covered and not far.covered)
	near.free()
	far.free()


func _make(title: String, state: String) -> Node3D:
	var plate = _plate_script.new()
	plate.set_text(title, state, Color.GREEN)
	root.add_child(plate)
	return plate


func _has_fade(piece: GeometryInstance3D) -> bool:
	return is_equal_approx(piece.visibility_range_end, 5.0) and is_equal_approx(piece.visibility_range_end_margin, 1.0) \
			and piece.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


## A largura do nome que está escrito (m).
func _name_width(plate: Node3D) -> float:
	var label: Label3D = plate._name_label
	return label.font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x * label.pixel_size


func _fake_photo() -> Texture2D:
	return ImageTexture.create_from_image(Image.create(64, 64, false, Image.FORMAT_RGBA8))


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
