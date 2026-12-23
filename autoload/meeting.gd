extends Node
## Meeting: o encontro com os amigos (Fase 21, autoload).
##
## Uma pessoa abre a casa para visita (host) e mostra o endereço e um código de
## 4 dígitos; até 3 amigos entram com eles (join). Quem convida é o centro: ele
## repassa a entrada, a saída e as poses de um para os outros.
##
## Este autoload só embrulha uma MeetingSession (a lógica, em autoload/meeting/)
## e liga o que é do hub: a porta vem do config.cfg ([meeting] port) e o avatar
## é o seu (seção [avatar]). Não conhece casa nem mundo: só avisa por sinais e
## responde perguntas. Quem desenha os visitantes e veste a sala é a casa.
##
## A pose: {"p": Vector3 (relativa à sala), "y": float (giro), "v": float
## (velocidade horizontal), "f": bool (no chão), "g": int (o número do gesto, 0 = nenhum)}.
##
## Roda mesmo com o hub pausado (jogo aberto), para a visita não cair sozinha:
## sem poses novas, os visitantes só param.
## Endereço e código nunca vão para o log.

## As mesmas da MeetingSession.State, na mesma ordem.
enum State { OFF, HOSTING, JOINING, VISITING }

signal state_changed
signal peer_joined(id: int)
signal peer_left(id: int)
signal peer_pose(id: int, pose: Dictionary)
## Um pedaço da voz de alguém (Fase 21.8): o número do quadro de 20 ms e o
## pacote Opus, conferidos no tamanho e na faixa. Quem toca é o autoload Voice.
signal peer_voice(id: int, frame: int, bytes: PackedByteArray)
signal room_changed
## Algo deu errado (1ª linha = título do aviso, o resto = o que fazer).
signal problem(message: String)

var _session := MeetingSession.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_session.state_changed.connect(state_changed.emit)
	_session.peer_joined.connect(peer_joined.emit)
	_session.peer_left.connect(peer_left.emit)
	_session.peer_pose.connect(peer_pose.emit)
	_session.peer_voice.connect(peer_voice.emit)
	_session.room_changed.connect(room_changed.emit)
	_session.problem.connect(_on_problem)


func _process(_delta: float) -> void:
	_session.poll()


## Fechar o hub tira você da casa do outro (e fecha a sua).
func _exit_tree() -> void:
	_session.leave()


## Abre a sua casa para visita, na porta do config.cfg.
func host() -> Error:
	return _session.host(AppConfig.get_meeting_port(), _my_avatar())


## Entra na casa de alguém: "ip" ou "ip:porta" e os 4 dígitos do código.
func join(address: String, code: String) -> Error:
	return _session.join(address, code, AppConfig.get_meeting_port(), _my_avatar())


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


## O seu avatar como vai para a rede: passa pelo AvatarSpec, para sair sempre
## no formato certo (mesmo com o config.cfg editado à mão).
func _my_avatar() -> Dictionary:
	return AvatarSpec.from_dict(AppConfig.get_avatar()).to_dict()


func _on_problem(message: String) -> void:
	push_warning(message)
	problem.emit(message)
