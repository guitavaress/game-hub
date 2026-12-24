class_name HomeVisit
extends Node3D
## A CASA RECEBE VISITA (Fase 21.5): liga a casa ao encontro (o autoload Meeting).
## Fica dentro da casa, na origem dela, para o home.gd não crescer.
##
## O que faz:
##   - enquanto o jogador está dentro da sala e há encontro, manda a pose dele
##     (relativa à sala: a mesma posição vale nas duas casas, que têm o mesmo
##     Home.ROOM_SIZE), com o número do gesto dele (Fase 24.12). Pode mandar
##     a cada quadro: o Meeting espaça;
##   - cria um RemoteAvatar por pessoa presente (peer_joined), pintado com o
##     avatar dela, passa as poses (peer_pose) e tira em peer_left. O corpo fica
##     na camada do interior e na do reflexo: a câmera do jogador e a do espelho
##     veem a visita;
##   - quem convida publica a "sala" (Meeting.set_room): o tema, a disposição e
##     as cores da casa, só textos;
##   - quem visita VESTE a sala recebida (Home.set_choices), sem gravar nada no
##     config.cfg, e ao sair do encontro volta à sua. Da sala recebida só valem
##     nomes que existem no catálogo (HomeCatalog) e cores "#rrggbb": o que vem
##     da rede nunca vira caminho de arquivo. Os room_changed são juntados: a
##     casa se veste no máximo uma vez por quadro;
##   - entrega a cada visitante o alto-falante da voz dele (Voice.speaker_for,
##     Fase 21.8): a voz sai da cabeça do avatar;
##   - põe a plaquinha (NamePlate, Fase 25.9) em cada visitante: o amigo reconhecido
##     (Meeting.get_peer_friend) mostra o nome e a foto da SUA lista da Steam; os
##     outros, só "Visita";
##   - quem troca de avatar no meio do encontro (Fase 25.9.1) troca de corpo no lugar: o
##     RemoteAvatar é o mesmo, com a pose, a voz e a plaquinha;
##   - escreve o estado na placa da porta (Home.set_visit_status), sem endereço,
##     código nem nome de ninguém.
##
## Não conhece a cidade: o jogador é o do grupo "player", e o resto é a casa e o
## Meeting. O teste troca o encontro (use_meeting, com uma MeetingSession) e de
## onde vem a pose (pose_source).

## As camadas do corpo da visita: o interior (a câmera do jogador vê e as luzes
## da casa acendem) e o reflexo (o espelho vê).
const VISITOR_LAYERS: int = Home.INTERIOR_LAYER_MASK | (1 << (AvatarBody.REFLECTION_LAYER - 1))
## As chaves da sala que quem convida publica (os valores são textos).
const ROOM_KEYS: Array[String] = ["theme", "layout", "wall", "neon"]

## A casa dona desta visita (quem cria preenche antes do add_child).
var home: Home
## Se tiver, dá a pose a mandar ({} = nada a mandar). Vazio = a do jogador.
var pose_source: Callable = Callable()

## Quem dá o encontro: o autoload Meeting ou, no teste, uma MeetingSession
## (as duas têm os mesmos sinais e as mesmas perguntas).
var _meeting: Object
var _visitors: Dictionary[int, RemoteAvatar] = {}
var _plates: Dictionary[int, NamePlate] = {}
## A sala vestida agora ({} = a própria, a do config.cfg).
var _dressed: Dictionary = {}
## Chegou room_changed (ou state_changed) desde o último quadro.
var _room_dirty: bool = false
## Em visita: o jogador já esteve dentro da casa (depois disso, sair encerra).
var _was_inside: bool = false


func _ready() -> void:
	if _meeting == null:
		use_meeting(get_node_or_null("/root/Meeting"))
	if home != null:
		home.choices_changed.connect(_on_choices_changed)
	FriendsService.avatar_ready.connect(_on_photo_ready)


## Liga a casa a outro encontro (o teste usa uma MeetingSession). As visitas do
## encontro antigo saem, e a sala volta à própria.
func use_meeting(meeting: Object) -> void:
	_disconnect_meeting()
	for id: int in _visitors.keys():
		_remove_visitor(id)
	_meeting = meeting
	if _meeting == null:
		return
	_meeting.connect("state_changed", _on_state_changed)
	_meeting.connect("peer_joined", _on_peer_joined)
	_meeting.connect("peer_left", _on_peer_left)
	_meeting.connect("peer_pose", _on_peer_pose)
	_meeting.connect("peer_friend_changed", _update_plate)
	_meeting.connect("peer_avatar_changed", _on_peer_avatar_changed)
	_meeting.connect("room_changed", _on_room_changed)
	for id: int in _meeting.call("get_peers"):
		_on_peer_joined(id)
	_room_dirty = true
	_publish_room()
	_update_door()


func _process(_delta: float) -> void:
	if _meeting == null:
		return
	if _room_dirty:
		_room_dirty = false
		_sync_room()
	if _is_meeting_live():
		var pose: Dictionary = pose_source.call() if pose_source.is_valid() else _player_pose()
		if not pose.is_empty():
			_meeting.call("send_pose", pose)
	_check_left_house()
	_rest_visitors()


## Quem está no lugar de sentar ou de deitar da cama aparece sentado ou deitado
## (Fase 23.12). O lugar já vem na pose de sempre: nenhum campo novo vai pela rede.
func _rest_visitors() -> void:
	if home == null:
		return
	var bed := home.get_bed()
	for visitor: RemoteAvatar in _visitors.values():
		visitor.get_body().set_rest(bed.amount_at(visitor.global_position), bed.get_mattress_top())


## O RemoteAvatar de quem está presente (null se não estiver), para o teste.
func get_visitor(id: int) -> RemoteAvatar:
	return _visitors.get(id)


func get_visitor_count() -> int:
	return _visitors.size()


## A sala vestida agora ({} = a própria).
func get_dressed_room() -> Dictionary:
	return _dressed.duplicate()


## Da sala que chegou pela rede, só o que vale: tema e disposição do catálogo e
## cores "#rrggbb". O resto é ignorado (fica a escolha própria). Nada daqui
## carrega arquivo: os nomes são comparados com o catálogo já carregado.
static func clean_room(room: Dictionary) -> Dictionary:
	var clean := {}
	var catalog := Profiles.home_catalog()
	var theme: Variant = room.get("theme")
	if theme is String:
		for profile in catalog.homes:
			if profile != null and profile.id == theme:
				clean["theme"] = theme
	var layout: Variant = room.get("layout")
	if layout is String:
		for option in catalog.layouts:
			if option != null and option.id == layout:
				clean["layout"] = layout
	for key: String in ["wall", "neon"]:
		var color: Variant = room.get(key)
		if color is String and (color == "" or _is_hex_color(color)):
			clean[key] = color
	return clean


## "#rrggbb", exatamente (sem nome de cor, sem alfa, sem espaço).
static func _is_hex_color(text: String) -> bool:
	if text.length() != 7 or text[0] != "#":
		return false
	for i in range(1, 7):
		if not "0123456789abcdefABCDEF".contains(text[i]):
			return false
	return true


## Sair pela porta de casa durante uma visita encerra a visita (Fase 21.6). Só
## vale depois de o jogador ter estado dentro: a viagem até a casa começa de fora.
func _check_left_house() -> void:
	if _state() != MeetingSession.State.VISITING:
		_was_inside = false
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not player.has_method("is_indoors"):
		return
	if bool(player.call("is_indoors")):
		_was_inside = true
	elif _was_inside:
		_was_inside = false
		_meeting.call("leave")


# --- A sala ---------------------------------------------------------------------

## O estado do encontro (MeetingSession.State; o Meeting.State tem a mesma ordem).
func _state() -> int:
	return int(_meeting.call("get_state")) if _meeting != null else MeetingSession.State.OFF


## Há com quem falar: a casa aberta ou de visita.
func _is_meeting_live() -> bool:
	var state := _state()
	return state == MeetingSession.State.HOSTING or state == MeetingSession.State.VISITING


func _is_visiting() -> bool:
	var state := _state()
	return state == MeetingSession.State.VISITING or state == MeetingSession.State.JOINING


## Veste a sala de quem convidou (de visita) ou volta à própria. Só refaz a
## casca quando a sala muda de fato.
func _sync_room() -> void:
	if home == null:
		return
	var wanted := {}
	if _is_visiting():
		var room: Dictionary = _meeting.call("get_room")
		wanted = clean_room(room)
	if wanted == _dressed:
		return
	_dressed = wanted
	# {} = as escolhas do config.cfg (a casa volta à sua).
	home.set_choices(_merged_choices(wanted))
	if _dressed.is_empty():
		_publish_room()


## A sala recebida por cima das escolhas próprias (o que não veio, ou veio
## inválido, fica como está no config.cfg).
func _merged_choices(room: Dictionary) -> Dictionary:
	if room.is_empty():
		return {}
	var choices := {
		"theme": AppConfig.get_home_theme(),
		"layout": AppConfig.get_home_layout(),
		"wall": AppConfig.get_home_wall_color(),
		"neon": AppConfig.get_home_neon_color(),
	}
	choices.merge(room, true)
	return choices


## Quem convida (ou ainda vai convidar) publica a sala de agora. De visita, não:
## a sala vestida é a de outra pessoa.
func _publish_room() -> void:
	if home == null or _meeting == null or _is_visiting() or not _dressed.is_empty():
		return
	var choices := home.get_choices()
	var room := {}
	for key in ROOM_KEYS:
		room[key] = str(choices.get(key, ""))
	if room != _meeting.call("get_room"):
		_meeting.call("set_room", room)


func _on_choices_changed() -> void:
	_publish_room()


func _on_room_changed() -> void:
	_room_dirty = true


func _on_state_changed() -> void:
	_room_dirty = true
	if _state() == MeetingSession.State.HOSTING:
		# Abriu a casa: se ainda estava vestida (saiu e abriu no mesmo quadro),
		# volta à sua antes de publicar.
		_room_dirty = false
		_sync_room()
		_publish_room()
	_update_door()


# --- As visitas -----------------------------------------------------------------

func _on_peer_joined(id: int) -> void:
	if _visitors.has(id):
		return
	var visitor := RemoteAvatar.new()
	visitor.name = "Visitor%d" % id
	visitor.setup(_meeting.call("get_peer_avatar", id))
	add_child(visitor)
	visitor.set_render_layers(VISITOR_LAYERS)
	var voice := get_node_or_null("/root/Voice")
	if voice != null:
		visitor.attach_voice(voice.call("speaker_for", id))
	_visitors[id] = visitor
	_plates[id] = NamePlate.new()
	visitor.attach_plate(_plates[id])
	_update_plate(id)
	_update_door()


## O nome e a foto vêm sempre da sua lista de amigos, e nunca da rede.
func _update_plate(id: int) -> void:
	if not _plates.has(id):
		return  # ainda está chegando: o peer_joined vem logo depois
	var friend := FriendsService.get_friend(_meeting.call("get_peer_friend", id))
	var photo: Texture2D = null
	if friend != null and friend.has_custom_avatar():
		photo = FriendsService.get_avatar(friend)
	_plates[id].set_text(friend.name if friend != null else "Visita", "", NamePlate.NAME_COLOR)
	_plates[id].set_photo(photo)


## A foto de um amigo acabou de baixar.
func _on_photo_ready(steam_id: String, _texture: Texture2D) -> void:
	for id in _plates:
		if _meeting.call("get_peer_friend", id) == steam_id:
			_update_plate(id)


func _on_peer_avatar_changed(id: int) -> void:
	var visitor: RemoteAvatar = _visitors.get(id)
	if visitor != null:
		visitor.setup(_meeting.call("get_peer_avatar", id))


func _on_peer_left(id: int) -> void:
	_remove_visitor(id)
	_update_door()


func _on_peer_pose(id: int, pose: Dictionary) -> void:
	var visitor: RemoteAvatar = _visitors.get(id)
	if visitor != null:
		visitor.push_pose(pose)


func _remove_visitor(id: int) -> void:
	var visitor: RemoteAvatar = _visitors.get(id)
	_visitors.erase(id)
	_plates.erase(id)
	if visitor != null:
		remove_child(visitor)
		visitor.queue_free()


# --- A pose do jogador -----------------------------------------------------------

## A pose do jogador, relativa à sala, enquanto ele está dentro dela ({} fora).
## O lugar é o do jogador, e não o do corpo: na primeira pessoa, o corpo recua para trás da
## câmera (sentado no chão, 0,66 m), e de costas para a parede ele sairia da sala. Só na cama
## e no provador, em que o corpo está solto do jogador, vale o lugar dele. Do corpo inteiro
## vêm para onde ele olha (+Z) e o gesto de agora (só o número).
func _player_pose() -> Dictionary:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if home == null or player == null or not player.has_method("get_avatar"):
		return {}
	if player.has_method("is_indoors") and not player.is_indoors():
		return {}
	var avatar: Node = player.get_avatar()
	var body := avatar.call("get_full_body") as Node3D if avatar != null else null
	if body == null:
		return {}
	var posed := bool(avatar.call("is_posed"))
	var spot := home.to_local(body.global_position if posed else player.global_position)
	var room := Home.ROOM_SIZE
	if absf(spot.x) > room.x / 2.0 or absf(spot.z) > room.z / 2.0 or spot.y < -0.5 or spot.y > room.y:
		return {}
	var forward := home.global_basis.inverse() * body.global_basis.z
	var velocity: Vector3 = player.get("velocity")
	var on_floor := bool(player.call("is_on_floor")) if player.has_method("is_on_floor") else true
	return {
		"p": spot,
		"y": atan2(forward.x, forward.z),
		"v": float(avatar.call("get_pose_speed")) if posed else Vector2(velocity.x, velocity.z).length(),
		"f": true if posed else on_floor,
		"g": int(player.call("get_gesture")),
	}


# --- A placa da porta ------------------------------------------------------------

func _update_door() -> void:
	if home == null:
		return
	var text := ""
	match _state():
		MeetingSession.State.HOSTING:
			var count := _visitors.size()
			if count == 0:
				text = "Casa aberta · sem visitas"
			else:
				text = "Casa aberta · %d %s" % [count, "visita" if count == 1 else "visitas"]
		MeetingSession.State.JOINING:
			text = "Procurando a casa…"
		MeetingSession.State.VISITING:
			text = "De visita"
	home.set_visit_status(text)


func _disconnect_meeting() -> void:
	if _meeting == null:
		return
	for pair: Array in [["state_changed", _on_state_changed], ["peer_joined", _on_peer_joined],
			["peer_left", _on_peer_left], ["peer_pose", _on_peer_pose], ["room_changed", _on_room_changed],
			["peer_friend_changed", _update_plate], ["peer_avatar_changed", _on_peer_avatar_changed]]:
		if _meeting.is_connected(pair[0], pair[1]):
			_meeting.disconnect(pair[0], pair[1])
