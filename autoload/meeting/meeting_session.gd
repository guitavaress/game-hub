class_name MeetingSession
extends RefCounted
## A lógica do encontro (Fase 21.3): abrir a casa, entrar, sair e quem está
## presente. O autoload Meeting só embrulha uma destas; um teste cria várias no
## mesmo processo (quem convida e quem visita), ligadas por 127.0.0.1.
##
## Quem convida é o centro (uma estrela): cada visita fala só com ele, e ele
## repassa a entrada, a saída e as poses de um para os outros.
##
## O encontro não conhece casa nem mundo. Ele repassa três coisas opacas: o
## avatar de cada um (o dicionário do AvatarSpec), a "sala" de quem convida (um
## dicionário que a casa preenche) e a pose de cada um.
##
## QUEM É AMIGO (Fase 25.9): cada um manda um carimbo (MeetingProtocol.stamp), e não o
## SteamID. A sessão faz a mesma conta para a lista de amigos que recebe (set_friends) e
## diz quem é quem (get_peer_friend, peer_friend_changed). Só vale o carimbo de uma pessoa
## só: dois presentes com o mesmo, ou alguém com o meu, e ninguém ali é reconhecido. É uma
## dica de quem é a pessoa, e não uma prova: um carimbo se copia.
##
## A TROCA DE AVATAR (Fase 25.9.1): o set_avatar() vale a qualquer hora. Sai no máximo uma troca
## a cada AVATAR_INTERVAL_MS, sempre a última, e a casa a repassa às outras visitas.
##
## Defesas (o que chega é de outra pessoa):
##   - todo pacote passa pelo MeetingProtocol.parse; o que não passa é jogado
##     fora e vale uma "falta". Com MAX_STRIKES faltas, a conexão é fechada;
##   - cada pacote só vale no momento certo (ex.: a pose só depois da entrada);
##   - o código de visita confere a entrada; errou MAX_WRONG_CODES vezes, a casa
##     tranca: recusa conexões novas por LOCK_MS, e o tempo dobra a cada nova
##     tranca (1, 2, 4 minutos). Depois de MAX_LOCKS trancas, a próxima fecha a casa;
##   - quem conecta e não se apresenta em HELLO_TIMEOUT_MS é desligado;
##   - poses demais por segundo são jogadas fora (não são repassadas);
##   - a voz (Fase 21.8): cada pedaço é conferido (quadro de 0 a 65535, de 1 a
##     512 bytes); no máximo MAX_VOICE_PER_SECOND por pessoa (o resto é jogado
##     fora, como as poses); quem convida repassa só o que passou e nunca
##     devolve a voz a quem a mandou. Os bytes não são abertos aqui;
##   - trocas de avatar demais são jogadas fora (cada uma pode carregar um modelo).
## Mensagens de problema nunca levam endereço nem código.
##
## Quem ouve um sinal pode chamar leave() (ou abrir de novo) ali dentro: por
## isso a sessão fecha antes de avisar e, depois de cada sinal que pode fechar,
## confere se ainda é a mesma sessão (o _epoch) antes de seguir.
##
## Nada aqui roda sozinho: quem usa chama poll() a cada quadro.

signal state_changed
## Alguém passou a estar presente (do lado de quem visita: também quem convida
## e as outras visitas, logo depois de entrar).
signal peer_joined(id: int)
## Alguém deixou de estar presente (saiu, caiu, foi desligado, ou eu saí).
signal peer_left(id: int)
## A pose de alguém: {"p": Vector3, "y": float, "v": float, "f": bool, "g": int}.
signal peer_pose(id: int, pose: Dictionary)
## Um pedaço da voz de alguém (Fase 21.8): o número do quadro (0 a 65535) e o
## pacote Opus, já conferidos (o tamanho e a faixa, não o som).
signal peer_voice(id: int, frame: int, bytes: PackedByteArray)
## Mudou quem esta pessoa é na minha lista de amigos: pergunte ao get_peer_friend. Para quem
## está chegando, sai logo antes do peer_joined.
signal peer_friend_changed(id: int)
## Alguém presente trocou de avatar: pergunte ao get_peer_avatar.
signal peer_avatar_changed(id: int)
## A sala mudou (do lado de quem visita: chegou, mudou ou acabou a de quem convida).
signal room_changed
## Algo deu errado (1ª linha = título do aviso, o resto = o que fazer).
signal problem(message: String)

enum State { OFF, HOSTING, JOINING, VISITING }

## Poses mandadas por segundo, no máximo (uma a cada 50 ms).
const POSE_INTERVAL_MS: int = 50
## Poses aceitas por segundo de cada pessoa (o dobro do normal: folga para atraso).
const MAX_POSES_PER_SECOND: int = 40
## Pedaços de voz aceitos por segundo de cada pessoa (50 normais, um de 20 ms
## cada, e uma folga). O que passa disso é jogado fora.
const MAX_VOICE_PER_SECOND: int = 60
## Entre uma troca de avatar mandada e a seguinte.
const AVATAR_INTERVAL_MS: int = 2000
## Trocas aceitas de cada pessoa em AVATAR_WINDOW_MS: as 5 normais e mais o que uma rede
## parada por uns segundos entrega de uma vez. (Quem fica nunca perde a última; quem troca duas
## vezes e sai em menos de 2 s, sim.)
const MAX_AVATARS_PER_WINDOW: int = 10
const AVATAR_WINDOW_MS: int = 10000
## Quem conecta tem esse tempo para se apresentar (com o código).
const HELLO_TIMEOUT_MS: int = 5000
## Quem visita desiste de procurar a casa depois disso.
const JOIN_TIMEOUT_MS: int = 8000
## Uma conexão sendo fechada (ex.: depois da recusa) espera isso antes de cair à força.
const CLOSING_GRACE_MS: int = 2000
## Faltas (pacotes inválidos) até a conexão ser fechada.
const MAX_STRIKES: int = 5
## Códigos errados até a casa recusar entradas por um tempo.
const MAX_WRONG_CODES: int = 5
## A primeira tranca; cada nova tranca dura o dobro da anterior.
const LOCK_MS: int = 60000
## Trancas até a casa fechar (na próxima vez que errarem o código demais).
const MAX_LOCKS: int = 3
## Vagas a mais no ENet, além das visitas: para quem chega com a casa cheia
## ouvir "a casa está cheia" (em vez de ficar sem resposta).
const SPARE_SLOTS: int = 2

const HOST_ID: int = MeetingProtocol.HOST_ID

## Conta quantas coisas de uma pessoa chegaram nesta janela de tempo (a voz e as trocas de avatar).
class RateWindow:
	var window_ms: int = 0
	var count: int = 0

	## Mais uma agora (now em ms). true = ainda cabe no limite.
	func allow(now: int, limit: int, length_ms: int = 1000) -> bool:
		if now - window_ms >= length_ms:
			window_ms = now
			count = 0
		count += 1
		return count <= limit

## Uma conexão do transporte. Quem convida tem várias; quem visita, só a de quem convida.
class Link:
	var welcomed: bool = false          # já se apresentou e entrou
	var opened_ms: int = 0
	var strikes: int = 0
	var closing_until_ms: int = -1      # >= 0: está sendo fechada (ignora o que chega)
	var window_ms: int = 0              # a janela de um segundo das poses
	var window_count: int = 0
	var voice := RateWindow.new()       # a janela de um segundo da voz (quem convida conta por conexão)
	var avatars := RateWindow.new()     # a janela das trocas de avatar (idem)


## Somado ao relógio (só para os testes fingirem que o tempo passou).
var clock_offset_ms: int = 0

var _make_transport: Callable
var _transport: MeetingTransport
var _state: State = State.OFF
var _code: String = ""            # o código do encontro (o meu ou o de quem me convidou): confere a entrada e entra nos carimbos
var _lan_address: String = ""     # quem convida: o endereço desta máquina na rede
var _my_id: int = 0
var _my_avatar: Dictionary = {}
var _sent_avatar: Dictionary = {}  # o que os outros já têm de mim (diferente do _my_avatar = há uma troca a mandar)
var _last_avatar_ms: int = -1000000
var _my_stamp: PackedByteArray = []  # o SteamID não fica guardado, só o carimbo
var _own_room: Dictionary = {}    # a minha sala (set_room)
var _visit_room: Dictionary = {}  # a sala de quem me convidou
var _links: Dictionary[int, Link] = {}
var _present: Dictionary[int, Dictionary] = {}  # id -> avatar de quem está aqui (menos eu)
var _stamps: Dictionary[int, PackedByteArray] = {}  # id -> o carimbo que a pessoa mandou
var _friend_ids: PackedStringArray = []         # os meus amigos da Steam (set_friends)
var _known: Dictionary[int, String] = {}        # id -> o SteamID do amigo que é esta pessoa
var _pending_pose: Dictionary = {}
var _last_pose_ms: int = -1000000
var _join_deadline_ms: int = 0
var _wrong_codes: int = 0
var _locked_until_ms: int = -1    # >= 0: a casa está trancada até esse momento
var _locks: int = 0               # quantas vezes a casa já trancou desde que abriu
var _epoch: int = 0               # muda a cada _close(): "ainda é a mesma sessão?"
## Quem visita: a janela da voz de cada pessoa (tudo chega pela mesma conexão).
var _voice_rates: Dictionary[int, RateWindow] = {}
## Idem, a janela das trocas de avatar.
var _avatar_rates: Dictionary[int, RateWindow] = {}


## make_transport: uma função que cria um MeetingTransport novo a cada
## abertura ou entrada. Vazio = o ENet (a mesma rede).
func _init(make_transport: Callable = Callable()) -> void:
	_make_transport = make_transport
	if not _make_transport.is_valid():
		_make_transport = func() -> MeetingTransport: return MeetingTransportEnet.new()


# --- O que se pode pedir -----------------------------------------------------

## Abre a casa nessa porta (0 = uma porta livre qualquer; os testes usam).
## steam_id: o meu, só para fazer o carimbo ("" = não sei; vou sem carimbo).
func host(port: int, avatar: Dictionary, steam_id: String = "") -> Error:
	if _state != State.OFF:
		return ERR_ALREADY_IN_USE
	if port < 0 or port > 65535:
		return ERR_INVALID_PARAMETER
	var transport: MeetingTransport = _make_transport.call()
	if transport.listen(port, MeetingProtocol.MAX_PEOPLE - 1 + SPARE_SLOTS) != OK:
		_report("Encontro: não consegui abrir a casa\n"
				+ "Outro programa (ou outro hub) já usa a porta %d. Troque em [meeting] port no config.cfg." % port)
		return ERR_CANT_CREATE
	_attach(transport)
	_my_id = HOST_ID
	_my_avatar = MeetingProtocol.clean_avatar(avatar)
	_sent_avatar = _my_avatar
	_code = _new_code()
	_my_stamp = MeetingProtocol.stamp(_code, steam_id)
	# Lido uma vez, ao abrir (a lista das placas de rede não é barata).
	_lan_address = MeetingProtocol.pick_lan_address(IP.get_local_addresses())
	_wrong_codes = 0
	_locked_until_ms = -1
	_locks = 0
	_set_state(State.HOSTING)
	return OK


## Tenta entrar na casa de alguém. address: "ip" ou "ip:porta" (sem porta, vale
## default_port). code: os 4 dígitos que quem convida mostra. steam_id: como no host().
func join(address: String, code: String, default_port: int, avatar: Dictionary, steam_id: String = "") -> Error:
	if _state != State.OFF:
		return ERR_ALREADY_IN_USE
	var target := MeetingProtocol.parse_address(address, default_port)
	if target.is_empty():
		_report("Encontro: esse endereço não serve\nUse o endereço que aparece na tela de quem convida (ex.: 192.168.0.10:%d)." % default_port)
		return ERR_INVALID_PARAMETER
	var clean_code := code.strip_edges()
	if not MeetingProtocol.is_valid_code(clean_code):
		_report("Encontro: o código tem 4 dígitos\nUse o código que aparece na tela de quem convida.")
		return ERR_INVALID_PARAMETER
	var transport: MeetingTransport = _make_transport.call()
	if transport.connect_to(target["host"], target["port"]) != OK:
		_report("Encontro: não consegui procurar a casa\nConfira a rede deste computador.")
		return ERR_CANT_CONNECT
	_attach(transport)
	_code = clean_code
	_my_stamp = MeetingProtocol.stamp(_code, steam_id)
	_my_avatar = MeetingProtocol.clean_avatar(avatar)
	_join_deadline_ms = _now() + JOIN_TIMEOUT_MS
	_set_state(State.JOINING)
	return OK


## Sai (ou fecha a casa), avisando os outros. Quem estava presente sai da
## lista (com peer_left) e, de quem visitava, a sala de quem convidou acaba.
func leave() -> void:
	if _state != State.OFF:
		_close(true)


## Lê a rede, confere os tempos e manda a última pose e a última troca de avatar. Chame a cada quadro.
func poll() -> void:
	var transport := _transport  # uma referência local: um sinal pode fechar tudo
	if transport != null:
		transport.poll()
	_check_timeouts()
	_flush_pose()
	_flush_avatar()


func get_state() -> State:
	return _state


## A porta da casa aberta (0 se não estiver).
func get_port() -> int:
	if _state != State.HOSTING or _transport == null:
		return 0
	return _transport.get_local_port()


## O endereço desta máquina na rede de casa e a porta ("192.168.0.10:47630"),
## para mostrar a quem vai visitar. Só com a casa aberta; senão, "".
func get_address() -> String:
	var port := get_port()
	if port == 0:
		return ""
	return "%s:%d" % [_lan_address, port]


## O código de visita (só com a casa aberta; senão, "").
func get_code() -> String:
	return _code if _state == State.HOSTING else ""


## Quem está presente, sem contar eu (em ordem).
func get_peers() -> Array[int]:
	var ids: Array[int] = []
	ids.assign(_present.keys())
	ids.sort()
	return ids


## O avatar de quem está presente (formato do AvatarSpec.to_dict()), ou {}.
func get_peer_avatar(id: int) -> Dictionary:
	var avatar: Dictionary = _present.get(id, {})
	return avatar.duplicate(true)


## Os SteamIDs dos meus amigos. A lista pode chegar ou mudar no meio do encontro: quem está
## presente é conferido de novo.
func set_friends(steam_ids: PackedStringArray) -> void:
	_friend_ids = steam_ids
	_recognize()


## O SteamID do amigo que é esta pessoa, ou "" (não reconhecida). Só para perguntar à minha
## lista de amigos: não vai para log, aviso nem nome de nó.
func get_peer_friend(id: int) -> String:
	return _known.get(id, "")


## Troquei de avatar. Quem está aqui recebe a troca no próximo poll(), ou quando o intervalo
## passar; quem entrar depois já recebe a nova na entrada.
func set_avatar(avatar: Dictionary) -> void:
	var clean := MeetingProtocol.clean_avatar(avatar)
	if not clean.is_empty():
		_my_avatar = clean


## A minha sala (quem convida). Opaca para o encontro, mas pequena e só de
## tipos simples (MeetingProtocol.is_valid_room); fora disso, é ignorada.
func set_room(room: Dictionary) -> void:
	if not MeetingProtocol.is_valid_room(room):
		push_warning("Encontro: a sala é grande demais ou tem tipos não aceitos; ficou a anterior.")
		return
	_own_room = room.duplicate(true)
	if _state == State.HOSTING:
		_broadcast(MeetingProtocol.room(_own_room), true, 0)
	if _state != State.JOINING and _state != State.VISITING:
		room_changed.emit()


## A sala que vale agora: de quem visita, a de quem convidou (ou {} enquanto
## entra); dos outros, a própria.
func get_room() -> Dictionary:
	if _state == State.JOINING or _state == State.VISITING:
		return _visit_room.duplicate(true)
	return _own_room.duplicate(true)


## A minha pose (relativa à sala). Pode chamar a cada quadro: sai no máximo uma
## a cada POSE_INTERVAL_MS (a última vence). Pose inválida é ignorada.
func send_pose(pose: Dictionary) -> void:
	if _state != State.HOSTING and _state != State.VISITING:
		return
	var clean := MeetingProtocol.clean_pose(pose)
	if clean.is_empty():
		return
	_pending_pose = clean
	_flush_pose()


## Um pedaço da minha voz (Fase 21.8): frame = o número do quadro de 20 ms
## (0 a 65535) e bytes = o pacote Opus (1 a 512 bytes). Só sai com o encontro
## ligado; fora da faixa, é ignorado. Quem convida manda a todas as visitas;
## quem visita manda a quem convida, que repassa.
func send_voice(frame: int, bytes: PackedByteArray) -> void:
	if _transport == null or not MeetingProtocol.is_valid_voice(frame, bytes):
		return
	if _state == State.HOSTING:
		_broadcast_voice(MeetingProtocol.peer_voice(HOST_ID, frame, bytes), 0)
	elif _state == State.VISITING:
		_transport.send_voice(MeetingTransport.HOST_LINK, MeetingProtocol.voice(frame, bytes))


# --- O transporte ------------------------------------------------------------

func _attach(transport: MeetingTransport) -> void:
	_transport = transport
	transport.peer_connected.connect(_on_connected)
	transport.peer_disconnected.connect(_on_disconnected)
	transport.packet_received.connect(_on_packet)


func _on_connected(id: int) -> void:
	var link := Link.new()
	link.opened_ms = _now()
	_links[id] = link
	if _state == State.JOINING and id == MeetingTransport.HOST_LINK:
		_sent_avatar = _my_avatar
		_transport.send(id, MeetingProtocol.hello(_code, _my_avatar, _my_stamp), true)


func _on_disconnected(id: int, reason: int) -> void:
	_links.erase(id)
	match _state:
		State.HOSTING:
			if _present.has(id):
				_remove_guest(id)
		State.JOINING:
			if id == MeetingTransport.HOST_LINK:
				_close(false)
				if reason == MeetingTransport.DROPPED_BY_THEM:
					# A casa existe, mas desligou a conexão antes de responder (trancada).
					_report("Encontro: a casa não aceitou a entrada agora\nTente de novo daqui a alguns minutos.")
				else:
					_report_not_found()
		State.VISITING:
			if id == MeetingTransport.HOST_LINK:
				# Fecha antes de avisar: quem ouve o aviso pode chamar leave().
				_close(false)
				match reason:
					MeetingTransport.CLOSED_BY_THEM:
						_report_host_closed()
					MeetingTransport.DROPPED_BY_THEM:
						_report("Encontro: quem convidou encerrou a sua visita\nPara voltar, peça para entrar de novo.")
					_:
						_report("Encontro: a conexão com a casa caiu\nConfira a rede e entre de novo.")


func _on_packet(id: int, data: PackedByteArray) -> void:
	var link: Link = _links.get(id)
	if link == null or link.closing_until_ms >= 0:
		return
	var message := MeetingProtocol.parse(data)
	if message.is_empty():
		_strike(id, link)
		return
	if _state == State.HOSTING:
		_host_receive(id, link, message)
	elif id == MeetingTransport.HOST_LINK:
		_visitor_receive(link, message)


# --- Quem convida ------------------------------------------------------------

func _host_receive(id: int, link: Link, message: Dictionary) -> void:
	var kind: int = message["kind"]
	if not link.welcomed:
		if kind == MeetingProtocol.Kind.HELLO:
			_on_hello(id, link, message)
		else:
			_strike(id, link)
		return
	match kind:
		MeetingProtocol.Kind.POSE:
			if _pose_allowed(link, 1):
				var pose: Dictionary = message["pose"]
				peer_pose.emit(id, pose)
				_broadcast(MeetingProtocol.peer_pose(id, pose), false, id)
		MeetingProtocol.Kind.VOICE:
			# Voz demais por segundo é jogada fora (sem falta: uma travada do
			# outro lado manda vários juntos). Repassa a todos, menos a quem mandou.
			if link.voice.allow(_now(), MAX_VOICE_PER_SECOND):
				var frame: int = message["frame"]
				var bytes: PackedByteArray = message["bytes"]
				_broadcast_voice(MeetingProtocol.peer_voice(id, frame, bytes), id)
				peer_voice.emit(id, frame, bytes)
		MeetingProtocol.Kind.AVATAR:
			if _take_avatar(id, message["avatar"], link.avatars):
				_broadcast(MeetingProtocol.peer_new_avatar(id, _present[id]), true, id)
				peer_avatar_changed.emit(id)
		MeetingProtocol.Kind.BYE:
			# Fecha antes de avisar (o peer_left pode chamar leave()).
			_begin_closing(id, link)
			_remove_guest(id)
		_:
			_strike(id, link)


func _on_hello(id: int, link: Link, message: Dictionary) -> void:
	if message["version"] != MeetingProtocol.VERSION:
		_refuse(id, link, MeetingProtocol.Refusal.VERSION)
		return
	if _now() < _locked_until_ms:
		_refuse(id, link, MeetingProtocol.Refusal.LOCKED)
		return
	if message["code"] != _code:
		_refuse(id, link, MeetingProtocol.Refusal.CODE)
		_wrong_codes += 1
		if _wrong_codes >= MAX_WRONG_CODES:
			_wrong_codes = 0
			_lock()
		return
	if _present.size() >= MeetingProtocol.MAX_PEOPLE - 1:
		_refuse(id, link, MeetingProtocol.Refusal.FULL)
		return
	var avatar: Dictionary = message["avatar"]
	var stamp: PackedByteArray = message["stamp"]
	var others: Array = [[HOST_ID, _my_avatar, _my_stamp]]
	for other in get_peers():
		others.append([other, _present[other], _stamps[other]])
	_transport.send(id, MeetingProtocol.welcome(id, _own_room, others), true)
	_broadcast(MeetingProtocol.peer_joined(id, avatar, stamp), true, id)
	link.welcomed = true
	_arrive(id, avatar, stamp)


func _refuse(id: int, link: Link, reason: MeetingProtocol.Refusal) -> void:
	if _transport == null:
		return
	_transport.send(id, MeetingProtocol.refuse(reason), true)
	_begin_closing(id, link)


## Erraram o código demais: tranca a casa (o dobro da vez anterior) ou, depois de
## MAX_LOCKS trancas, fecha a casa. O aviso é fixo (sem endereço nem código).
func _lock() -> void:
	if _locks >= MAX_LOCKS:
		_close(true)
		_report("Encontro: a casa fechou por segurança\n"
				+ "Erraram o código muitas vezes. Para receber visitas, abra a casa de novo (o código muda).")
		return
	var minutes := 1 << _locks  # 1, 2, 4...
	_locks += 1
	_locked_until_ms = _now() + LOCK_MS * minutes
	_transport.refuse_new_connections(true)
	_report("Encontro: alguém errou o código %d vezes\nA casa não aceita entradas por %d %s."
			% [MAX_WRONG_CODES, minutes, "minuto" if minutes == 1 else "minutos"])


## Tira uma visita da lista e avisa as outras.
func _remove_guest(id: int) -> void:
	if not _present.has(id):
		return
	var link: Link = _links.get(id)
	if link != null:
		link.welcomed = false
	_broadcast(MeetingProtocol.peer_left(id), true, id)
	_depart(id)


## Fecha com calma (o que está na fila sai antes); cai à força depois de CLOSING_GRACE_MS.
func _begin_closing(id: int, link: Link) -> void:
	if _transport == null:
		return
	link.closing_until_ms = _now() + CLOSING_GRACE_MS
	_transport.disconnect_peer(id, false)


## Fecha na hora (quem insistiu em pacote inválido ou não se apresentou).
func _kick(id: int) -> void:
	_links.erase(id)
	if _transport != null:
		_transport.disconnect_peer(id, true)
	_remove_guest(id)


## A voz para todas as visitas que já entraram, menos except_id (quem a mandou).
func _broadcast_voice(data: PackedByteArray, except_id: int) -> void:
	if _transport == null:
		return
	for id in _links:
		var link := _links[id]
		if link.welcomed and link.closing_until_ms < 0 and id != except_id:
			_transport.send_voice(id, data)


## Manda para todas as visitas que já entraram, menos except_id.
func _broadcast(data: PackedByteArray, reliable: bool, except_id: int) -> void:
	if _transport == null:
		return
	for id in _links:
		var link := _links[id]
		if link.welcomed and link.closing_until_ms < 0 and id != except_id:
			_transport.send(id, data, reliable)


# --- Quem visita -------------------------------------------------------------

func _visitor_receive(link: Link, message: Dictionary) -> void:
	var kind: int = message["kind"]
	var host_link := MeetingTransport.HOST_LINK
	match kind:
		MeetingProtocol.Kind.REFUSE when _state == State.JOINING:
			_close(false)
			_report_refusal(message["reason"])
		MeetingProtocol.Kind.WELCOME when _state == State.JOINING:
			_on_welcome(link, message)
		MeetingProtocol.Kind.PEER_JOINED when _state == State.VISITING:
			var id: int = message["id"]
			if id == _my_id or _present.has(id) or _present.size() >= MeetingProtocol.MAX_PEOPLE - 1:
				_strike(host_link, link)
				return
			_arrive(id, message["avatar"], message["stamp"])
		MeetingProtocol.Kind.PEER_LEFT when _state == State.VISITING:
			var id: int = message["id"]
			if id == HOST_ID or not _present.has(id):
				_strike(host_link, link)
				return
			_voice_rates.erase(id)
			_avatar_rates.erase(id)
			_depart(id)
		MeetingProtocol.Kind.PEER_AVATAR when _state == State.VISITING:
			# O meu número nunca está no _present: a minha própria troca de volta também vale falta.
			var id: int = message["id"]
			if not _present.has(id):
				_strike(host_link, link)
				return
			if not _avatar_rates.has(id):
				_avatar_rates[id] = RateWindow.new()
			if _take_avatar(id, message["avatar"], _avatar_rates[id]):
				peer_avatar_changed.emit(id)
		MeetingProtocol.Kind.ROOM when _state == State.VISITING:
			_visit_room = message["room"]
			room_changed.emit()
		MeetingProtocol.Kind.PEER_POSE:
			# Pose é sem garantia e pode chegar antes da entrada ou depois da saída
			# de alguém: aí só é ignorada, sem falta.
			var id: int = message["id"]
			if _state == State.VISITING and _present.has(id) and _pose_allowed(link, MeetingProtocol.MAX_PEOPLE - 1):
				peer_pose.emit(id, message["pose"])
		MeetingProtocol.Kind.PEER_VOICE:
			# Como a pose: a voz é sem garantia, num canal sem ordem, e pode chegar
			# antes da minha entrada (antes do WELCOME) ou antes da entrada ou
			# depois da saída de alguém: aí só é ignorada. A minha própria voz de
			# volta é coisa que uma casa honesta não faz: vale falta.
			if _state != State.VISITING:
				return
			var id: int = message["id"]
			if id == _my_id:
				_strike(host_link, link)
				return
			if not _present.has(id):
				return
			if not _voice_rates.has(id):
				_voice_rates[id] = RateWindow.new()
			if _voice_rates[id].allow(_now(), MAX_VOICE_PER_SECOND):
				peer_voice.emit(id, message["frame"], message["bytes"])
		MeetingProtocol.Kind.BYE:
			_close(false)
			_report_host_closed()
		_:
			_strike(host_link, link)


func _on_welcome(link: Link, message: Dictionary) -> void:
	var my_id: int = message["your_id"]
	var peers: Dictionary = message["peers"]
	if my_id == HOST_ID or peers.has(my_id) or not peers.has(HOST_ID):
		_strike(MeetingTransport.HOST_LINK, link)
		return
	link.welcomed = true
	_my_id = my_id
	_visit_room = message["room"]
	for id: int in peers:
		_present[id] = peers[id]
		_stamps[id] = message["stamps"][id]
	# Cada sinal pode chamar leave(): se a sessão mudou, para aqui (nada de
	# peer_joined depois do peer_left).
	var epoch := _epoch
	_set_state(State.VISITING)
	if epoch != _epoch:
		return
	room_changed.emit()
	if epoch == _epoch:
		_recognize()
	for id in get_peers():
		if epoch != _epoch:
			return
		peer_joined.emit(id)


func _report_refusal(reason: int) -> void:
	match reason:
		MeetingProtocol.Refusal.CODE:
			_report("Encontro: o código não confere\nConfira os 4 dígitos com quem convidou.")
		MeetingProtocol.Refusal.VERSION:
			_report("Encontro: as versões do hub são diferentes\nOs dois precisam da mesma versão do Game Hub.")
		MeetingProtocol.Refusal.FULL:
			_report("Encontro: a casa está cheia\nCabem %d pessoas por vez." % MeetingProtocol.MAX_PEOPLE)
		MeetingProtocol.Refusal.LOCKED:
			_report("Encontro: a casa não aceita entradas agora\nTente de novo daqui a alguns minutos.")


func _report_host_closed() -> void:
	_report("Encontro: a visita acabou\nQuem convidou fechou a casa.")


func _report_not_found() -> void:
	_report("Encontro: não achei a casa\n"
			+ "Confira o endereço, se a casa está aberta e se o firewall deixa o Game Hub usar a rede.")


# --- Comum aos dois lados ----------------------------------------------------

## Alguém chegou, com a casa já aberta para mim. O amigo é reconhecido antes do aviso: quem
## ouve o peer_joined já sabe quem é.
func _arrive(id: int, avatar: Dictionary, stamp: PackedByteArray) -> void:
	_present[id] = avatar
	_stamps[id] = stamp
	var epoch := _epoch
	_recognize()
	if epoch == _epoch:
		peer_joined.emit(id)


func _depart(id: int) -> void:
	_present.erase(id)
	_stamps.erase(id)
	_known.erase(id)
	var epoch := _epoch
	peer_left.emit(id)
	# Quem tinha o mesmo carimbo pode voltar a ser reconhecido (o amigo que caiu e entrou de novo).
	if epoch == _epoch:
		_recognize()


## A troca de avatar de alguém presente: fica com ela? As que passam do limite são jogadas
## fora sem falta, e a receita igual à de agora não é troca.
func _take_avatar(id: int, avatar: Dictionary, rate: RateWindow) -> bool:
	if not rate.allow(_now(), MAX_AVATARS_PER_WINDOW, AVATAR_WINDOW_MS) or avatar == _present[id]:
		return false
	_present[id] = avatar
	return true


## Acha de quem é cada carimbo, na minha lista de amigos, e avisa só o que mudou. O carimbo
## vazio, o igual ao meu, o que está em duas pessoas e o que serve a dois amigos não são de
## ninguém.
func _recognize() -> void:
	var owners: Dictionary[String, int] = {}  # o carimbo em texto -> quem o mandou (0 = mais de um)
	for id in _stamps:
		var stamp := _stamps[id]
		if not stamp.is_empty() and stamp != _my_stamp:
			var key := stamp.hex_encode()
			owners[key] = 0 if owners.has(key) else id
	var known: Dictionary[int, String] = {}
	if not owners.is_empty():
		for steam_id in _friend_ids:
			var id: int = owners.get(MeetingProtocol.stamp(_code, steam_id).hex_encode(), 0)
			if id != 0:
				known[id] = "" if known.has(id) else steam_id
	var before := _known
	_known = known
	var epoch := _epoch
	for id in get_peers():
		if known.get(id, "") != before.get(id, ""):
			peer_friend_changed.emit(id)
			if epoch != _epoch:
				return


## Um pacote inválido. Com MAX_STRIKES, a conexão fecha.
func _strike(id: int, link: Link) -> void:
	link.strikes += 1
	if link.strikes < MAX_STRIKES:
		return
	if _state == State.HOSTING:
		_kick(id)
	else:
		_close(true)
		_report("Encontro: a casa mandou dados estranhos\nA visita foi encerrada por segurança.")


## Conta as poses de uma conexão numa janela de um segundo. people: quantas
## pessoas falam por ela (quem visita recebe as poses de todos pela mesma).
func _pose_allowed(link: Link, people: int) -> bool:
	var now := _now()
	if now - link.window_ms >= 1000:
		link.window_ms = now
		link.window_count = 0
	link.window_count += 1
	return link.window_count <= MAX_POSES_PER_SECOND * people


func _check_timeouts() -> void:
	var now := _now()
	match _state:
		State.JOINING:
			if now >= _join_deadline_ms:
				_close(false)
				_report_not_found()
		State.HOSTING:
			if _locked_until_ms >= 0 and now >= _locked_until_ms:
				_locked_until_ms = -1
				_transport.refuse_new_connections(false)
			var epoch := _epoch
			for id: int in _links.keys():
				# O _kick avisa (peer_left), e quem ouve pode ter fechado a casa.
				if epoch != _epoch:
					return
				var link := _links[id]
				if link.closing_until_ms >= 0:
					if now >= link.closing_until_ms:
						_links.erase(id)
						_transport.disconnect_peer(id, true)
				elif not link.welcomed and now - link.opened_ms >= HELLO_TIMEOUT_MS:
					_kick(id)


func _flush_pose() -> void:
	if _pending_pose.is_empty() or _transport == null:
		return
	var now := _now()
	if now - _last_pose_ms < POSE_INTERVAL_MS:
		return
	_last_pose_ms = now
	if _state == State.HOSTING:
		_broadcast(MeetingProtocol.peer_pose(HOST_ID, _pending_pose), false, 0)
	elif _state == State.VISITING:
		_transport.send(MeetingTransport.HOST_LINK, MeetingProtocol.pose(_pending_pose), false)
	_pending_pose = {}


func _flush_avatar() -> void:
	if _state != State.HOSTING and _state != State.VISITING:
		return
	if _my_avatar == _sent_avatar or _now() - _last_avatar_ms < AVATAR_INTERVAL_MS:
		return
	_last_avatar_ms = _now()
	_sent_avatar = _my_avatar
	if _state == State.HOSTING:
		_broadcast(MeetingProtocol.peer_new_avatar(HOST_ID, _my_avatar), true, 0)
	else:
		_transport.send(MeetingTransport.HOST_LINK, MeetingProtocol.new_avatar(_my_avatar), true)


## Fecha tudo e volta ao desligado. say_bye = true avisa os outros antes.
func _close(say_bye: bool) -> void:
	_epoch += 1
	var transport := _transport
	_transport = null
	if transport != null:
		if say_bye:
			var bye := MeetingProtocol.bye()
			for id in _links:
				var link := _links[id]
				if link.closing_until_ms < 0 and (link.welcomed or id == MeetingTransport.HOST_LINK):
					transport.send(id, bye, true)
		transport.close()
	_links.clear()
	var gone := get_peers()
	_present.clear()
	_stamps.clear()
	_known = {}
	var had_visit_room := not _visit_room.is_empty()
	_visit_room = {}
	_code = ""
	_my_stamp = PackedByteArray()
	_my_id = 0
	_pending_pose = {}
	_voice_rates.clear()
	_avatar_rates.clear()
	_locked_until_ms = -1
	_state = State.OFF
	for id in gone:
		peer_left.emit(id)
	if had_visit_room:
		room_changed.emit()
	state_changed.emit()


func _set_state(state: State) -> void:
	_state = state
	state_changed.emit()


func _report(message: String) -> void:
	problem.emit(message)


func _now() -> int:
	return Time.get_ticks_msec() + clock_offset_ms


## Um código novo de 4 dígitos, sorteado pelo gerador de criptografia.
func _new_code() -> String:
	var bytes := Crypto.new().generate_random_bytes(4)
	return "%04d" % (bytes.decode_u32(0) % 10000)
