extends Node
## Meeting: o encontro com os amigos (Fase 21, autoload).
##
## Uma pessoa abre a casa para visita (host) e mostra o endereço e um código de
## 4 dígitos; até 3 amigos entram com eles (join). Quem convida é o centro: ele
## repassa a entrada, a saída e as poses de um para os outros.
##
## Este autoload só embrulha uma MeetingSession (a lógica, em autoload/meeting/)
## e liga o que é do hub: a porta vem do config.cfg ([meeting] port) e o avatar
## é o seu (autoload Avatars). Não conhece casa nem mundo: só avisa por sinais e
## responde perguntas. Quem desenha os visitantes e veste a sala é a casa.
##
## O AMIGO RECONHECIDO (Fase 25.9): a sessão recebe a sua lista de amigos (FriendsService) e
## acha quem está na casa pelo carimbo. O avatar dele fica guardado (Avatars.remember_friend),
## e o holograma da praça passa a usá-lo.
##
## O carimbo é uma dica, e não uma prova: ele se copia. Por isso, em cada encontro, só o
## primeiro número de visita reconhecido como aquele amigo grava o avatar dele, e no máximo duas
## vezes: ao ser reconhecido e, se trocou de avatar, ao sair (Fase 25.9.1). Quem volta com outro
## número, seja o amigo ou alguém no lugar dele, só grava no encontro seguinte.
##
## A pose: {"p": Vector3 (relativa à sala), "y": float (giro), "v": float
## (velocidade horizontal), "f": bool (no chão), "g": int (o número do gesto, 0 = nenhum)}.
##
## Roda mesmo com o hub pausado (jogo aberto), para a visita não cair sozinha:
## sem poses novas, os visitantes só param.
## Endereço, código e SteamID nunca vão para o log.

## As mesmas da MeetingSession.State, na mesma ordem.
enum State { OFF, HOSTING, JOINING, VISITING }

## No _writers: nenhum número de visita é este.
const GONE: int = 0

signal state_changed
signal peer_joined(id: int)
signal peer_left(id: int)
signal peer_pose(id: int, pose: Dictionary)
## Um pedaço da voz de alguém (Fase 21.8): o número do quadro de 20 ms e o
## pacote Opus, conferidos no tamanho e na faixa. Quem toca é o autoload Voice.
signal peer_voice(id: int, frame: int, bytes: PackedByteArray)
## Mudou quem esta pessoa é na sua lista de amigos (get_peer_friend). Para quem está
## chegando, sai logo antes do peer_joined.
signal peer_friend_changed(id: int)
## Alguém presente trocou de avatar (get_peer_avatar).
signal peer_avatar_changed(id: int)
signal room_changed
## Algo deu errado (1ª linha = título do aviso, o resto = o que fazer).
signal problem(message: String)

var _session := MeetingSession.new()
## O SteamID do amigo -> o número de visita que grava o avatar dele neste encontro (GONE = já saiu).
var _writers: Dictionary[String, int] = {}
## O número de visita -> a última receita de quem trocou de avatar neste encontro.
var _new_looks: Dictionary[int, Dictionary] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_session.state_changed.connect(_on_state_changed)
	_session.peer_joined.connect(peer_joined.emit)
	_session.peer_left.connect(_on_peer_left)
	_session.peer_pose.connect(peer_pose.emit)
	_session.peer_voice.connect(peer_voice.emit)
	_session.room_changed.connect(room_changed.emit)
	_session.problem.connect(_on_problem)
	_session.peer_friend_changed.connect(_on_peer_friend_changed)
	_session.peer_avatar_changed.connect(_on_peer_avatar_changed)
	Avatars.mine_changed.connect(func() -> void: _session.set_avatar(Avatars.network_recipe()))
	# A lista de amigos pode chegar depois da visita.
	FriendsService.friends_changed.connect(_update_friends)
	_update_friends()


func _process(_delta: float) -> void:
	_session.poll()


## Fechar o hub tira você da casa do outro (e fecha a sua).
func _exit_tree() -> void:
	_session.leave()


## Abre a sua casa para visita, na porta do config.cfg.
func host() -> Error:
	return _session.host(AppConfig.get_meeting_port(), Avatars.network_recipe(), _my_steam_id())


## Entra na casa de alguém: "ip" ou "ip:porta" e os 4 dígitos do código.
func join(address: String, code: String) -> Error:
	return _session.join(address, code, AppConfig.get_meeting_port(), Avatars.network_recipe(), _my_steam_id())


func leave() -> void:
	_session.leave()


func get_state() -> State:
	var state: int = _session.get_state()
	return state as State


## O endereço desta máquina na rede e a porta, para mostrar ("" sem a casa aberta).
func get_address() -> String:
	return _session.get_address()


## O código de visita ("" sem a casa aberta).
func get_code() -> String:
	return _session.get_code()


## Quem está presente, sem contar você.
func get_peers() -> Array[int]:
	return _session.get_peers()


## O avatar de quem está presente, no formato do AvatarSpec.to_dict().
func get_peer_avatar(id: int) -> Dictionary:
	return _session.get_peer_avatar(id)


## O SteamID do amigo da sua lista que é esta pessoa, ou "" (não reconhecida). Só para
## perguntar ao FriendsService o nome e a foto.
func get_peer_friend(id: int) -> String:
	return _session.get_peer_friend(id)


## Quem convida publica a sala (opaca para o encontro; quem preenche é a casa).
func set_room(room: Dictionary) -> void:
	_session.set_room(room)


func get_room() -> Dictionary:
	return _session.get_room()


func send_pose(pose: Dictionary) -> void:
	_session.send_pose(pose)


## Um pedaço da minha voz (Fase 21.8; quem chama é o Voice): o número do quadro
## (0 a 65535) e o pacote Opus (1 a 512 bytes). Sem encontro, não sai nada.
func send_voice(frame: int, bytes: PackedByteArray) -> void:
	_session.send_voice(frame, bytes)


## O meu SteamID, só para a conta do carimbo ("" se o hub não sabe, ou com os amigos
## desligados). O mesmo critério do FriendsService, que só o descobre com a chave da Steam; aqui
## ele vale também sem ela.
func _my_steam_id() -> String:
	if not AppConfig.are_friends_enabled():
		return ""
	var steam_id := AppConfig.get_steam_id_override()
	return steam_id if not steam_id.is_empty() else SteamLibrary.get_current_steam_id()


func _update_friends() -> void:
	_session.set_friends(FriendsService.get_friend_ids())


func _on_peer_friend_changed(id: int) -> void:
	var steam_id := _session.get_peer_friend(id)
	if not steam_id.is_empty() and not _writers.has(steam_id):
		_writers[steam_id] = id
		Avatars.remember_friend(steam_id, _session.get_peer_avatar(id))
	peer_friend_changed.emit(id)


func _on_peer_avatar_changed(id: int) -> void:
	_new_looks[id] = _session.get_peer_avatar(id)
	peer_avatar_changed.emit(id)


## Saiu (ou o encontro acabou): é a segunda e última vez que o avatar deste amigo é gravado.
func _on_peer_left(id: int) -> void:
	for steam_id in _writers:
		if _writers[steam_id] == id:
			_writers[steam_id] = GONE
			Avatars.remember_friend(steam_id, _new_looks.get(id, {}))
	_new_looks.erase(id)
	peer_left.emit(id)


func _on_state_changed() -> void:
	if get_state() in [State.HOSTING, State.JOINING]:  # começou outro encontro
		_writers.clear()
		_new_looks.clear()
	state_changed.emit()


func _on_problem(message: String) -> void:
	push_warning(message)
	problem.emit(message)
