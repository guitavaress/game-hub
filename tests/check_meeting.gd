extends SceneTree
## Teste do encontro (Fase 21.3): o Meeting, a MeetingSession, o protocolo e o
## transporte ENet.
##
## Liga várias sessões no mesmo processo, por 127.0.0.1, em portas livres
## (porta 0 = o sistema escolhe). Confere:
##   - o protocolo: pacote malformado, grande demais, com NaN, com tipo errado
##     ou com lista de tipo fixo vira {}; a sala e o avatar têm limites;
##   - duas sessões: entrar, avatar, sala, poses nos dois sentidos, sair;
##   - código errado e versão errada são recusados; 5 códigos errados trancam;
##   - quatro sessões: as poses são repassadas; o quinto não entra; quem sai
##     avisa os outros; fechar a casa encerra as visitas;
##   - quem manda lixo perde o pacote e, insistindo, é desligado;
##   - tempo esgotado: quem não se apresenta cai; quem não acha a casa desiste;
##   - uma casa mal-intencionada não quebra quem visita (conta falta);
##   - o gesto (Fase 24.12): o número de 0 a 15 vai e volta na pose e é repassado; fora da
##     faixa, de outro tipo, a mais ou a menos, a pose não vale, venha da casa ou da visita;
##     as versões 2 e 3 são recusadas nos dois sentidos, com o aviso de sempre;
##   - o carimbo (Fase 25.9): 3 bytes ou vazio, nos três pacotes que o levam; o amigo é
##     reconhecido dos dois lados, também com a lista chegando depois; repetido, o meu, de
##     estranho, inventado ou que serve a dois amigos, não; o SteamID não aparece em nenhum
##     pacote nem no que é impresso; só a receita do amigo é guardada, e continua lá com o hub
##     reaberto; com os amigos desligados, o carimbo vai vazio;
##   - quem grava (Fase 25.9.1): a impostora com o carimbo da amiga que saiu não muda o avatar
##     guardado, nem uma casa que repete o número; no máximo duas gravações por encontro;
##   - a troca de avatar (Fase 25.9.1): chega a todos e a quem entra depois; em rajada, só a
##     última sai; igual, demais, estragada, fora de hora ou de quem não está, não vale;
##   - leave() dentro de um sinal, durante a entrada e duas vezes; abrir de novo;
##   - o limite de poses, o maior número de visita e a tranca que dobra;
##   - o autoload Meeting tem a API do contrato e a porta vem do config.cfg.
## Nenhum endereço, código ou nome é impresso.

const Session := preload("res://autoload/meeting/meeting_session.gd")
const Protocol := preload("res://autoload/meeting/meeting_protocol.gd")
const TransportEnet := preload("res://autoload/meeting/meeting_transport_enet.gd")

const LOCAL := "127.0.0.1"
## Os avatares de teste (cores inventadas).
const AVATAR_A := {"version": 1, "body": "human", "colors": {"skin": "#c68e64", "eyes": "#2b1d14", "hair": "#3b2a20", "shirt": "#aa0000", "pants": "#2f3b52"}}
const AVATAR_B := {"version": 1, "body": "human", "colors": {"skin": "#c68e64", "eyes": "#2b1d14", "hair": "#3b2a20", "shirt": "#00aa00", "pants": "#2f3b52"}}
const NO_STAMP: PackedByteArray = []
## SteamIDs falsos: quem convida, três visitas e um amigo que não está no encontro.
const ID_HOST := "76561190000000001"
const ID_ANA := "76561190000000002"
const ID_BIA := "76561190000000003"
const ID_CAIO := "76561190000000004"
const ID_AWAY := "76561190000000005"
const FRIENDS_FOLDER := "user://teste_encontro"
## Os arquivos do encontro (para as varreduras).
const MEETING_FILES: Array[String] = [
	"res://autoload/meeting.gd",
	"res://autoload/meeting/meeting_session.gd",
	"res://autoload/meeting/meeting_protocol.gd",
	"res://autoload/meeting/meeting_transport.gd",
	"res://autoload/meeting/meeting_transport_enet.gd",
]

var failures := 0
## Tudo o que precisa de poll() a cada volta (sessões e transportes crus).
var _pollers: Array = []


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_check_protocol()
	_check_gesture_field()
	_check_stamp_field()
	await _check_two()
	await _check_refusals()
	await _check_old_version(2)
	await _check_old_version(3)
	await _check_four()
	await _check_garbage()
	await _check_timeouts()
	await _check_evil_host()
	await _check_evil_host_crowd()
	await _check_evil_gesture()
	await _check_leave_in_signals()
	await _check_reopen()
	await _check_pose_limit()
	await _check_max_id()
	await _check_lock_doubles()
	await _check_friends_meet()
	await _check_repeated_stamps()
	await _check_evil_stamps()
	await _check_leave_when_recognized()
	_check_avatar_field()
	await _check_avatar_change()
	await _check_evil_avatar()
	_check_autoload()
	await _check_remembers()
	await _check_writers()
	await _check_writers_visiting()
	_check_sources()

	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


# --- Protocolo (sem rede) ----------------------------------------------------

func _check_protocol() -> void:
	print("== protocolo ==")
	var pose := {"p": Vector3(1, 0, -2), "y": 0.5, "v": 3.0, "f": true, "g": 0}
	var parsed := Protocol.parse(Protocol.pose(Protocol.clean_pose(pose)))
	_check("a pose vai e volta igual", parsed.get("kind") == Protocol.Kind.POSE
			and parsed["pose"]["p"] == Vector3(1, 0, -2) and is_equal_approx(parsed["pose"]["y"], 0.5)
			and parsed["pose"]["f"] == true)
	_check("lixo vira {}", Protocol.parse(PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8, 9])).is_empty())
	_check("pacote vazio vira {}", Protocol.parse(PackedByteArray()).is_empty())
	var big := Protocol.pose(Protocol.clean_pose(pose))
	big.resize(Protocol.MAX_PACKET_BYTES + 1)
	_check("pacote grande demais vira {} (mesmo começando certo)", Protocol.parse(big).is_empty())
	_check("pose com NaN vira {}", Protocol.parse(var_to_bytes([Protocol.Kind.POSE, Vector3(NAN, 0, 0), 0.0, 0.0, true, 0])).is_empty())
	_check("pose fora da sala vira {}", Protocol.parse(var_to_bytes([Protocol.Kind.POSE, Vector3(500, 0, 0), 0.0, 0.0, true, 0])).is_empty())
	_check("pose com tipo errado vira {}", Protocol.parse(var_to_bytes([Protocol.Kind.POSE, Vector3.ZERO, "0", 0.0, true, 0])).is_empty())
	_check("pose com campo a mais vira {}", Protocol.parse(var_to_bytes([Protocol.Kind.POSE, Vector3.ZERO, 0.0, 0.0, true, 0, 1])).is_empty())
	_check("velocidade negativa vira {}", Protocol.clean_pose({"p": Vector3.ZERO, "y": 0.0, "v": -1.0, "f": true, "g": 0}).is_empty())
	var typed: Array[int] = [Protocol.Kind.BYE]
	_check("lista de tipo fixo vira {}", Protocol.parse(var_to_bytes(typed)).is_empty())
	_check("tipo desconhecido vira {}", Protocol.parse(var_to_bytes([99])).is_empty())
	_check("um texto solto vira {}", Protocol.parse(var_to_bytes("oi, tudo bem?")).is_empty())
	_check("objeto completo nem é decodificado", Protocol.parse(var_to_bytes_with_objects([Protocol.Kind.ROOM, RefCounted.new()])).is_empty())
	# Um objeto "por número" é decodificado (vira EncodedObjectAsID): quem barra é a conferência de tipo.
	var as_id := var_to_bytes([Protocol.Kind.ROOM, {"theme": RefCounted.new()}])
	var decoded: Variant = bytes_to_var(as_id)
	_check("o objeto por número chega decodificado (é o caso de verdade)", decoded is Array
			and (decoded as Array).size() == 2 and (decoded[1] as Dictionary).get("theme") is EncodedObjectAsID)
	_check("e a conferência de tipo recusa a sala com ele", Protocol.parse(as_id).is_empty())
	_check("avatar com objeto por número vira {}", Protocol.parse(var_to_bytes([Protocol.Kind.PEER_JOINED, 2,
			{"version": 1, "body": "human", "colors": {"skin": RefCounted.new()}}])).is_empty())
	_check("pose com objeto por número vira {}", Protocol.parse(var_to_bytes([Protocol.Kind.POSE, RefCounted.new(), 0.0, 0.0, true, 0])).is_empty())
	_check("o giro volta normalizado", is_equal_approx(Protocol.clean_pose({"p": Vector3.ZERO, "y": TAU + 0.25, "v": 0, "f": false, "g": 0}).get("y", 99.0), 0.25))
	_check("Array com campos demais vira {} (já no cabeçalho)", Protocol.parse(var_to_bytes([Protocol.Kind.BYE, 1, 2, 3, 4, 5, 6, 7])).is_empty())
	var huge_count := PackedByteArray([0x1c, 0, 0, 0, 0xff, 0xff, 0xff, 0x7f])
	_check("Array com tamanho absurdo vira {}", Protocol.parse(huge_count).is_empty())

	_check("avatar do AvatarSpec é aceito", Protocol.clean_avatar(AVATAR_A).get("colors", {}).size() == 5)
	_check("avatar sem cores vira {}", Protocol.clean_avatar({"version": 1, "body": "human"}).is_empty())
	_check("avatar com texto comprido vira {}", Protocol.clean_avatar({"version": 1, "body": "x".repeat(100), "colors": {}}).is_empty())
	_check("chaves a mais do avatar são ignoradas", not Protocol.clean_avatar({"version": 1, "body": "human", "colors": {}, "x": 1}).has("x"))

	_check("sala simples é aceita", Protocol.is_valid_room({"theme": "loft", "layout": "", "n": 2, "on": true, "list": [1, 2.5]}))
	_check("sala com Vector3 é recusada", not Protocol.is_valid_room({"p": Vector3.ONE}))
	_check("sala com NaN é recusada", not Protocol.is_valid_room({"x": NAN}))
	_check("sala com chave que não é texto é recusada", not Protocol.is_valid_room({1: "a"}))
	_check("sala funda demais é recusada", not Protocol.is_valid_room({"a": {"b": {"c": {"d": {"e": {"f": 1}}}}}}))
	var many := {}
	for i in 100:
		many["k%d" % i] = i
	_check("sala com itens demais é recusada", not Protocol.is_valid_room(many))

	_check("código: 4 dígitos", Protocol.is_valid_code("0123") and not Protocol.is_valid_code("123")
			and not Protocol.is_valid_code("+123") and not Protocol.is_valid_code("12a4") and not Protocol.is_valid_code("12345"))
	_check("endereço com porta", Protocol.parse_address("10.0.0.5:5000", 1).get("port") == 5000)
	_check("endereço sem porta usa a padrão", Protocol.parse_address(" 10.0.0.5 ", 47630).get("port") == 47630)
	_check("IPv6 entre colchetes", Protocol.parse_address("[::1]:5000", 1).get("host") == "::1")
	_check("nome de máquina é recusado (sem DNS)", Protocol.parse_address("casa.local:5000", 1).is_empty())
	_check("porta inválida é recusada", Protocol.parse_address("10.0.0.5:99999", 1).is_empty()
			and Protocol.parse_address("10.0.0.5:-1", 1).is_empty() and Protocol.parse_address("10.0.0.5:", 1).is_empty())
	_check("o endereço mostrado prefere a rede de casa",
			Protocol.pick_lan_address(PackedStringArray(["127.0.0.1", "::1", "172.20.0.1", "169.254.3.4", "192.168.0.7"])) == "192.168.0.7")
	_check("sem rede, mostra a própria máquina", Protocol.pick_lan_address(PackedStringArray(["127.0.0.1"])) == LOCAL)


## O gesto na pose (Fase 24.12). Cada caso ruim é uma pose certa com UM defeito, nos dois
## pacotes que levam pose; a mesma, sem o defeito, passa.
func _check_gesture_field() -> void:
	print("== o gesto na pose ==")
	_check("a versão do protocolo é a 4", Protocol.VERSION == 4)
	var good := {"p": Vector3(1, 0, -2), "y": 0.5, "v": 0.0, "f": true}
	var alone: Array = [Protocol.Kind.POSE, Vector3(1, 0, -2), 0.5, 0.0, true]
	var relayed: Array = [Protocol.Kind.PEER_POSE, 2, Vector3(1, 0, -2), 0.5, 0.0, true]
	var back: Array[int] = []
	for number in 16:
		var clean := Protocol.clean_pose(good.merged({"g": number}))
		if clean.get("g") == number and Protocol.parse(Protocol.pose(clean)).get("pose") == clean \
				and Protocol.parse(Protocol.peer_pose(2, clean)).get("pose") == clean:
			back.append(number)
	_check("de 0 a 15, o número vai e volta nos dois pacotes", back == range(16))
	_check("o formato é este: o gesto no fim", bytes_to_var(Protocol.pose(good.merged({"g": 3}))) == alone + [3]
			and bytes_to_var(Protocol.peer_pose(2, good.merged({"g": 3}))) == relayed + [3])
	var passed: Array[String] = []
	for bad: Variant in [-1, 16, 1 << 40, 3.0, NAN, "3", &"3", true, [3], {"g": 3}, null, Vector3.ZERO,
			PackedByteArray([3]), PackedInt32Array([3]), RefCounted.new()]:
		if not Protocol.parse(var_to_bytes(alone + [bad])).is_empty() or not Protocol.parse(var_to_bytes(relayed + [bad])).is_empty() \
				or not Protocol.clean_pose(good.merged({"g": bad})).is_empty():
			passed.append(type_string(typeof(bad)) + " " + str(bad))
	_check("negativo, acima de 15 e outro tipo: a pose não vale %s" % [passed], passed.is_empty())
	_check("sem o gesto (a pose da versão 2), não vale", Protocol.parse(var_to_bytes(alone)).is_empty()
			and Protocol.parse(var_to_bytes(relayed)).is_empty() and Protocol.clean_pose(good).is_empty())
	_check("com um campo a mais, não vale", Protocol.parse(var_to_bytes(alone + [3, 0])).is_empty()
			and Protocol.parse(var_to_bytes(relayed + [3, 0])).is_empty())
	_check("nada além do gesto entrou na pose", Protocol.clean_pose(good.merged({"g": 3, "nome": "x"})).keys() == ["p", "y", "v", "f", "g"])


# --- Duas sessões ------------------------------------------------------------

func _check_two() -> void:
	print("== duas sessões ==")
	var host := _new_session()
	var guest := _new_session()
	var host_log := _listen(host)
	var guest_log := _listen(guest)

	host.set_room({"theme": "loft"})
	_check("abrir a casa dá OK", host.host(0, AVATAR_A) == OK)
	_check("a casa está aberta", host.get_state() == Session.State.HOSTING and host.get_port() > 0)
	_check("o código tem 4 dígitos", Protocol.is_valid_code(host.get_code()))
	_check("o endereço termina na porta", host.get_address().ends_with(":%d" % host.get_port()))
	_check("abrir de novo é recusado", host.host(0, AVATAR_A) == ERR_ALREADY_IN_USE)

	_check("entrar dá OK", guest.join("%s:%d" % [LOCAL, host.get_port()], host.get_code(), 1, AVATAR_B) == OK)
	_check("quem visita começa entrando", guest.get_state() == Session.State.JOINING)
	_check("quem visita não mostra código nem endereço", guest.get_code() == "" and guest.get_address() == "")
	await _pump(func() -> bool: return guest.get_state() == Session.State.VISITING and host.get_peers().size() == 1)
	_check("a visita entrou", guest.get_state() == Session.State.VISITING)
	_check("quem convida vê a visita", host.get_peers().size() == 1)
	var guest_id: int = host.get_peers()[0] if not host.get_peers().is_empty() else -1
	_check("a visita ganhou um número >= 2", guest_id >= 2)
	_check("quem visita vê quem convida", guest.get_peers() == [Protocol.HOST_ID])
	_check("quem convida tem o avatar da visita", host.get_peer_avatar(guest_id).get("colors", {}).get("shirt") == "#00aa00")
	_check("quem visita tem o avatar de quem convida", guest.get_peer_avatar(Protocol.HOST_ID).get("colors", {}).get("shirt") == "#aa0000")
	_check("quem visita recebeu a sala", guest.get_room().get("theme") == "loft")
	_check("quem visita ouviu peer_joined de quem convida", guest_log["joined"].has(Protocol.HOST_ID))
	_check("quem convida ouviu peer_joined da visita", host_log["joined"].has(guest_id))

	host.set_room({"theme": "cabana"})
	await _pump(func() -> bool: return guest.get_room().get("theme") == "cabana")
	_check("a sala nova chega a quem visita", guest.get_room().get("theme") == "cabana")
	_check("sala inválida é ignorada", _set_room_ignored(host))

	guest.send_pose({"p": Vector3(1, 0, 2), "y": 1.0, "v": 2.0, "f": true, "g": 3})
	host.send_pose({"p": Vector3(-1, 0, 0), "y": 0.0, "v": 0.0, "f": false, "g": 15})
	await _pump(func() -> bool: return not host_log["poses"].is_empty() and not guest_log["poses"].is_empty())
	_check("a pose da visita chega em quem convida", not host_log["poses"].is_empty()
			and host_log["poses"][0][0] == guest_id and host_log["poses"][0][1]["p"] == Vector3(1, 0, 2))
	_check("a pose de quem convida chega na visita", not guest_log["poses"].is_empty()
			and guest_log["poses"][0][0] == Protocol.HOST_ID and guest_log["poses"][0][1]["f"] == false)
	_check("o gesto vai junto, nos dois sentidos", not host_log["poses"].is_empty() and not guest_log["poses"].is_empty()
			and host_log["poses"][0][1]["g"] == 3 and guest_log["poses"][0][1]["g"] == 15)

	guest.leave()
	_check("quem sai fica desligado na hora", guest.get_state() == Session.State.OFF and guest.get_peers().is_empty())
	_check("quem sai volta à própria sala ({})", guest.get_room().is_empty())
	await _pump(func() -> bool: return host_log["left"].has(guest_id))
	_check("sair avisa quem convida", host_log["left"].has(guest_id) and host.get_peers().is_empty())
	_check("a casa continua aberta", host.get_state() == Session.State.HOSTING)
	_check("sair não é um problema", guest_log["problems"].is_empty())
	host.leave()
	_check("fechar a casa desliga", host.get_state() == Session.State.OFF and host.get_code() == "")
	_check("a sala de quem convida fica com ele", host.get_room().get("theme") == "cabana")
	_drop(host)
	_drop(guest)


# --- Recusas -----------------------------------------------------------------

func _check_refusals() -> void:
	print("== recusas ==")
	var host := _new_session()
	host.host(0, AVATAR_A)
	var address := "%s:%d" % [LOCAL, host.get_port()]
	var right: String = host.get_code()
	var wrong := "%04d" % ((right.to_int() + 1) % 10000)

	var guest := _new_session()
	var guest_log := _listen(guest)
	guest.join(address, wrong, 1, AVATAR_B)
	await _pump(func() -> bool: return guest.get_state() == Session.State.OFF)
	_check("código errado é recusado", guest.get_state() == Session.State.OFF and host.get_peers().is_empty())
	_check("o aviso fala do código", _said(guest_log, "código"))
	_check("código mal escrito nem tenta", guest.join(address, "12", 1, AVATAR_B) == ERR_INVALID_PARAMETER)
	_check("endereço com nome nem tenta", guest.join("casa.local", right, 1, AVATAR_B) == ERR_INVALID_PARAMETER)
	_drop(guest)

	# Versão errada: um cliente cru, que manda o HELLO de outra versão.
	var raw := await _raw_client(host.get_port())
	raw["transport"].send(1, var_to_bytes([Protocol.Kind.HELLO, Protocol.VERSION + 1, right, AVATAR_B]), true)
	await _pump(func() -> bool: return not raw["messages"].is_empty())
	var reply: Dictionary = raw["messages"][0] if not raw["messages"].is_empty() else {}
	_check("versão errada é recusada", reply.get("kind") == Protocol.Kind.REFUSE and reply.get("reason") == Protocol.Refusal.VERSION)
	_check("versão errada não entra", host.get_peers().is_empty())
	_close_raw(raw)

	# Cinco códigos errados trancam a casa (até o código certo é recusado).
	var host_log := _listen(host)
	var waiting := await _raw_client(host.get_port())  # conecta antes da tranca
	for i in Session.MAX_WRONG_CODES - 1:  # já houve um erro lá em cima
		var tryer := _new_session()
		tryer.join(address, wrong, 1, AVATAR_B)
		await _pump(func() -> bool: return tryer.get_state() == Session.State.OFF)
		_drop(tryer)
	_check("errar 5 vezes avisa quem convida", _said(host_log, "errou o código"))
	_check("errar 5 vezes avisa 1 minuto", _said(host_log, "por 1 minuto"))
	# Quem já estava conectado (sem se apresentar) ouve que a casa está trancada.
	waiting["transport"].send(1, Protocol.hello(right, AVATAR_B), true)
	await _pump(func() -> bool: return not waiting["messages"].is_empty())
	var locked_reply: Dictionary = waiting["messages"][0] if not waiting["messages"].is_empty() else {}
	_check("com a casa trancada, nem o código certo entra", locked_reply.get("reason") == Protocol.Refusal.LOCKED and host.get_peers().is_empty())
	_close_raw(waiting)
	# E quem chega depois nem chega a se apresentar: a conexão cai na hora.
	var late := _new_session()
	var late_log := _listen(late)
	var hellos_before: int = host.get("_wrong_codes")
	late.join(address, right, 1, AVATAR_B)
	await _pump(func() -> bool: return late.get_state() == Session.State.OFF)
	_check("com a casa trancada, ninguém novo conecta", late.get_state() == Session.State.OFF
			and host.get_peers().is_empty() and _said(late_log, "não aceitou a entrada")
			and not _said(late_log, "não aceita entradas agora") and host.get("_wrong_codes") == hellos_before)
	_drop(late)
	host.clock_offset_ms += Session.LOCK_MS + 1000
	var again := _new_session()
	again.join(address, right, 1, AVATAR_B)
	await _pump(func() -> bool: return again.get_state() == Session.State.VISITING)
	_check("passado o minuto, o código certo entra", again.get_state() == Session.State.VISITING)
	again.leave()
	host.leave()
	_drop(again)
	_drop(host)


## Casa nova com visita de uma versão velha, e o contrário. Os pacotes do outro lado estão
## escritos à mão, como as versões 2 e 3 os mandam: [1, versão, código, avatar] e [2, 2].
func _check_old_version(old: int) -> void:
	print("== a versão %d ==" % old)
	var host := _new_session()
	host.host(0, AVATAR_A)
	var old_guest := await _raw_client(host.get_port())
	old_guest["transport"].send(1, var_to_bytes([1, old, host.get_code(), AVATAR_B]), true)
	await _pump(func() -> bool: return not old_guest["packets"].is_empty())
	_check("a visita velha recebe a recusa que ela conhece", old_guest["packets"] == [var_to_bytes([2, 2])])
	_check("não entra, nem conta como código errado", host.get_peers().is_empty() and host.get("_wrong_codes") == 0)
	_close_raw(old_guest)
	host.leave()
	_drop(host)

	var old_host := _raw_host()
	var guest := _new_session()
	var glog := _listen(guest)
	guest.join("%s:%d" % [LOCAL, old_host["port"]], "1234", 1, AVATAR_B)
	await _pump(func() -> bool: return not old_host["packets"].is_empty())
	# As versões velhas só leem os dois primeiros campos de quem tem outra versão.
	var hello: Array = bytes_to_var(old_host["packets"][0]) if not old_host["packets"].is_empty() else []
	_check("a casa velha recebe uma apresentação que ela entende", hello.size() == 5 and hello.slice(0, 2) == [1, 4])
	if not old_host["ids"].is_empty():
		old_host["transport"].send(old_host["ids"][0], var_to_bytes([2, 2]), true)
	await _pump(func() -> bool: return guest.get_state() == Session.State.OFF)
	_check("a visita nova desiste, com o aviso de sempre", guest.get_state() == Session.State.OFF and glog["joined"].is_empty()
			and glog["problems"] == ["Encontro: as versões do hub são diferentes\nOs dois precisam da mesma versão do Game Hub."])
	_close_raw(old_host)
	_drop(guest)


# --- Quatro sessões ----------------------------------------------------------

func _check_four() -> void:
	print("== quatro sessões ==")
	var host := _new_session()
	var host_log := _listen(host)
	host.host(0, AVATAR_A)
	var address := "%s:%d" % [LOCAL, host.get_port()]
	var guests: Array = []
	var logs: Array = []
	for i in Protocol.MAX_PEOPLE - 1:
		var guest := _new_session()
		logs.append(_listen(guest))
		guest.join(address, host.get_code(), 1, AVATAR_B)
		guests.append(guest)
		await _pump(func() -> bool: return guest.get_state() == Session.State.VISITING)
	await _pump(func() -> bool:
		for guest: RefCounted in guests:
			if guest.get_peers().size() != Protocol.MAX_PEOPLE - 1:
				return false
		return true)
	_check("quem convida vê 3 visitas", host.get_peers().size() == 3)
	var all_see_three := true
	for guest: RefCounted in guests:
		all_see_three = all_see_three and guest.get_peers().size() == 3 and guest.get_peers().has(Protocol.HOST_ID)
	_check("cada visita vê as outras 3 pessoas", all_see_three)

	var first: RefCounted = guests[0]
	var first_id: int = host.get_peers()[0]
	first.send_pose({"p": Vector3(2, 0, 3), "y": 0.1, "v": 4.0, "f": true, "g": 4})
	await _pump(func() -> bool: return not logs[1]["poses"].is_empty() and not logs[2]["poses"].is_empty() and not host_log["poses"].is_empty())
	_check("a pose de uma visita é repassada às outras", not logs[1]["poses"].is_empty() and not logs[2]["poses"].is_empty()
			and logs[1]["poses"][0][0] == first_id and logs[2]["poses"][0][1]["p"] == Vector3(2, 0, 3))
	_check("com o gesto dela", not logs[1]["poses"].is_empty() and not logs[2]["poses"].is_empty()
			and logs[1]["poses"][0][1]["g"] == 4 and logs[2]["poses"][0][1]["g"] == 4)
	_check("quem mandou não recebe a própria pose", logs[0]["poses"].is_empty())
	_check("visitas não sabem o código", first.get_code() == "")

	var fifth := _new_session()
	var fifth_log := _listen(fifth)
	fifth.join(address, host.get_code(), 1, AVATAR_B)
	await _pump(func() -> bool: return fifth.get_state() == Session.State.OFF)
	_check("o quinto não entra", fifth.get_state() == Session.State.OFF and host.get_peers().size() == 3)
	_check("o quinto ouve que a casa está cheia", _said(fifth_log, "cheia"))
	_drop(fifth)

	first.leave()
	await _pump(func() -> bool: return logs[1]["left"].has(first_id) and logs[2]["left"].has(first_id))
	_check("sair avisa as outras visitas", logs[1]["left"].has(first_id) and logs[2]["left"].has(first_id))
	_check("e quem convida", host_log["left"].has(first_id) and host.get_peers().size() == 2)

	host.leave()
	await _pump(func() -> bool: return guests[1].get_state() == Session.State.OFF and guests[2].get_state() == Session.State.OFF)
	_check("fechar a casa encerra as visitas", guests[1].get_state() == Session.State.OFF and guests[2].get_state() == Session.State.OFF)
	_check("as visitas ouvem que a visita acabou", _said(logs[1], "acabou") and _said(logs[2], "acabou"))
	_check("e perdem a lista e a sala", guests[1].get_peers().is_empty() and logs[1]["left"].has(Protocol.HOST_ID)
			and guests[1].get_room().is_empty())
	for guest: RefCounted in guests:
		_drop(guest)
	_drop(host)


# --- Lixo pela rede ----------------------------------------------------------

func _check_garbage() -> void:
	print("== pacotes inválidos ==")
	var host := _new_session()
	var host_log := _listen(host)
	host.host(0, AVATAR_A)
	var witness := _new_session()  # uma visita honesta, que vê o bagunceiro sair
	var witness_log := _listen(witness)
	witness.join("%s:%d" % [LOCAL, host.get_port()], host.get_code(), 1, AVATAR_B)
	await _pump(func() -> bool: return witness.get_state() == Session.State.VISITING)

	# Antes de se apresentar: lixo conta falta e, com 5, a conexão cai.
	var early := await _raw_client(host.get_port())
	for i in Session.MAX_STRIKES:
		early["transport"].send(1, PackedByteArray([7, 7, 7, 7, 7, 7, 7, 7]), true)
	await _pump(func() -> bool: return early["closed"][0])
	_check("lixo antes da entrada: a conexão cai", early["closed"][0])
	_close_raw(early)

	var raw := await _raw_client(host.get_port())
	raw["transport"].send(1, Protocol.hello(host.get_code(), AVATAR_B), true)
	await _pump(func() -> bool: return host.get_peers().size() == 2)
	_check("o cliente cru entrou", host.get_peers().size() == 2)
	var raw_id: int = host.get_peers()[1] if host.get_peers().size() == 2 else -1
	var transport: RefCounted = raw["transport"]
	var oversized := Protocol.pose(Protocol.clean_pose({"p": Vector3.ZERO, "y": 0.0, "v": 0.0, "f": true, "g": 0}))
	oversized.resize(Protocol.MAX_PACKET_BYTES + 500)
	transport.send(1, PackedByteArray([0x1c, 0, 0, 0, 0xff, 0xff, 0xff, 0x7f]), true)          # Array com tamanho absurdo
	transport.send(1, oversized, true)                                                         # grande demais
	transport.send(1, var_to_bytes([Protocol.Kind.POSE, Vector3(NAN, 0, 0), 0.0, 0.0, true, 0]), false)  # NaN
	transport.send(1, var_to_bytes([Protocol.Kind.POSE, Vector3.ZERO, 0, 0, true, 0]), false)        # int onde vai float
	await _pump(func() -> bool: return false, 400)
	_check("4 pacotes inválidos não viram pose", host_log["poses"].is_empty() and witness_log["poses"].is_empty())
	_check("e o cliente ainda está lá", host.get_peers().has(raw_id))
	transport.send(1, Protocol.pose(Protocol.clean_pose({"p": Vector3(0, 1, 0), "y": 0.0, "v": 1.0, "f": true, "g": 0})), false)
	await _pump(func() -> bool: return not host_log["poses"].is_empty())
	_check("uma pose certa depois do lixo vale", not host_log["poses"].is_empty() and host_log["poses"][0][0] == raw_id)
	transport.send(1, Protocol.hello(host.get_code(), AVATAR_B), true)  # apresentar-se de novo não vale
	await _pump(func() -> bool: return host_log["left"].has(raw_id))
	_check("a quinta falta desliga quem insiste", host_log["left"].has(raw_id) and not host.get_peers().has(raw_id))
	await _pump(func() -> bool: return witness_log["left"].has(raw_id))
	_check("as outras visitas ficam sabendo", witness_log["left"].has(raw_id))
	_check("a visita honesta continua", witness.get_state() == Session.State.VISITING and host.get_peers().size() == 1)
	_close_raw(raw)
	witness.leave()
	host.leave()
	_drop(witness)
	_drop(host)


# --- Tempo esgotado ----------------------------------------------------------

func _check_timeouts() -> void:
	print("== tempo esgotado ==")
	var host := _new_session()
	host.host(0, AVATAR_A)
	var raw := await _raw_client(host.get_port())
	await _pump(func() -> bool: return false, 100)
	host.clock_offset_ms += Session.HELLO_TIMEOUT_MS + 100
	await _pump(func() -> bool: return raw["closed"][0])
	_check("quem conecta e não se apresenta é desligado", raw["closed"][0])
	_close_raw(raw)

	# Uma porta onde ninguém espera: quem visita desiste sozinho.
	var free_port: int = host.get_port()
	host.leave()
	_drop(host)
	var lost := _new_session()
	var lost_log := _listen(lost)
	lost.join("%s:%d" % [LOCAL, free_port], "1234", 1, AVATAR_B)
	await _pump(func() -> bool: return false, 100)
	_check("ainda procurando a casa", lost.get_state() == Session.State.JOINING and lost_log["problems"].is_empty())
	lost.clock_offset_ms += Session.JOIN_TIMEOUT_MS + 100
	await _pump(func() -> bool: return lost.get_state() == Session.State.OFF)
	_check("sem casa, quem visita desiste", lost.get_state() == Session.State.OFF and _said(lost_log, "não achei"))
	_drop(lost)


# --- Casa mal-intencionada ---------------------------------------------------

## Uma "casa" crua (só o transporte) manda a quem visita o que uma casa honesta
## não manda. Quem visita não quebra: cada coisa fora de hora conta uma falta, e
## a quinta encerra a visita.
func _check_evil_host() -> void:
	print("== casa mal-intencionada ==")
	var evil := _raw_host()
	var guest := _new_session()
	var glog := _listen(guest)
	guest.join("%s:%d" % [LOCAL, evil["port"]], "1234", 1, AVATAR_B)
	await _pump(func() -> bool: return not evil["messages"].is_empty())
	_check("a casa falsa recebeu a apresentação", not evil["messages"].is_empty()
			and evil["messages"][0].get("kind") == Protocol.Kind.HELLO)
	if evil["ids"].is_empty():
		_close_raw(evil)
		_drop(guest)
		return
	var id: int = evil["ids"][0]
	var transport: RefCounted = evil["transport"]

	transport.send(id, Protocol.welcome(2, {}, [[3, AVATAR_A, NO_STAMP]]), true)
	await _pump(func() -> bool: return _strikes(guest) == 1)
	_check("WELCOME sem quem convida: falta, e segue entrando", _strikes(guest) == 1 and guest.get_state() == Session.State.JOINING)
	transport.send(id, Protocol.welcome(Protocol.HOST_ID, {}, [[Protocol.HOST_ID, AVATAR_A, NO_STAMP]]), true)
	await _pump(func() -> bool: return _strikes(guest) == 2)
	_check("WELCOME com o número de quem convida: falta", _strikes(guest) == 2 and guest.get_state() == Session.State.JOINING)
	transport.send(id, Protocol.welcome(2, {}, [[Protocol.HOST_ID, AVATAR_A, NO_STAMP], [2, AVATAR_A, NO_STAMP]]), true)
	await _pump(func() -> bool: return _strikes(guest) == 3)
	_check("WELCOME com o número da própria visita: falta", _strikes(guest) == 3 and guest.get_state() == Session.State.JOINING)
	_check("nada disso virou presença", glog["joined"].is_empty() and guest.get_peers().is_empty())

	transport.send(id, Protocol.welcome(2, {"theme": "loft"}, [[Protocol.HOST_ID, AVATAR_A, NO_STAMP]]), true)
	await _pump(func() -> bool: return guest.get_state() == Session.State.VISITING)
	_check("um WELCOME certo ainda entra", guest.get_state() == Session.State.VISITING and guest.get_peers() == [Protocol.HOST_ID])
	transport.send(id, Protocol.peer_joined(3, AVATAR_A), true)
	transport.send(id, Protocol.peer_joined(3, AVATAR_A), true)
	await _pump(func() -> bool: return _strikes(guest) == 4)
	_check("PEER_JOINED repetido: falta, e só um peer_joined", _strikes(guest) == 4 and glog["joined"] == [Protocol.HOST_ID, 3])

	transport.send(id, Protocol.peer_left(Protocol.HOST_ID), true)
	await _pump(func() -> bool: return guest.get_state() == Session.State.OFF)
	_check("PEER_LEFT de quem convida: a quinta falta encerra a visita", guest.get_state() == Session.State.OFF
			and _said(glog, "dados estranhos"))
	_check("e todos saem da lista uma vez só", glog["left"].size() == 2 and glog["left"].has(Protocol.HOST_ID) and glog["left"].has(3))
	# O "tchau" pode se perder junto com a desconexão; o motivo vai junto dela.
	await _pump(func() -> bool: return evil["closed"][0])
	_check("quem visita fecha avisando que saiu", evil["closed"][0] and evil["reason"][0] == TransportEnet.CLOSED_BY_THEM)
	_close_raw(evil)
	_drop(guest)


## A casa falsa com a lista cheia: mais gente que cabe e REFUSE fora de hora.
func _check_evil_host_crowd() -> void:
	print("== casa mal-intencionada (cheia) ==")
	var evil := _raw_host()
	var guest := _new_session()
	var glog := _listen(guest)
	guest.join("%s:%d" % [LOCAL, evil["port"]], "1234", 1, AVATAR_B)
	await _pump(func() -> bool: return not evil["ids"].is_empty() and not evil["messages"].is_empty())
	if evil["ids"].is_empty():
		_check("a casa falsa recebeu a visita", false)
		_close_raw(evil)
		_drop(guest)
		return
	var id: int = evil["ids"][0]
	var transport: RefCounted = evil["transport"]
	transport.send(id, Protocol.welcome(2, {}, [[Protocol.HOST_ID, AVATAR_A, NO_STAMP], [3, AVATAR_A, NO_STAMP], [4, AVATAR_A, NO_STAMP]]), true)
	await _pump(func() -> bool: return guest.get_state() == Session.State.VISITING)
	_check("entrou numa casa cheia (3 pessoas)", guest.get_peers().size() == 3)
	transport.send(id, Protocol.peer_joined(5, AVATAR_A), true)
	await _pump(func() -> bool: return _strikes(guest) == 1)
	_check("PEER_JOINED além do limite: falta, e ninguém entra", _strikes(guest) == 1 and guest.get_peers().size() == 3
			and not glog["joined"].has(5))
	transport.send(id, Protocol.refuse(Protocol.Refusal.FULL), true)
	await _pump(func() -> bool: return _strikes(guest) == 2)
	_check("REFUSE fora de hora: falta, e a visita segue", _strikes(guest) == 2 and guest.get_state() == Session.State.VISITING
			and glog["problems"].is_empty())
	guest.leave()
	_close_raw(evil)
	_drop(guest)


## O gesto torto, da casa para a visita e da visita para a casa: nada vira pose, cada um
## conta uma falta, a pose certa ainda vale, e a quinta falta encerra.
func _check_evil_gesture() -> void:
	print("== gesto mal-intencionado ==")
	var bad: Array = [[-1], [16], ["dança"], [3, "extra"]]
	var evil := _raw_host()
	var guest := _new_session()
	var glog := _listen(guest)
	guest.join("%s:%d" % [LOCAL, evil["port"]], "1234", 1, AVATAR_B)
	await _pump(func() -> bool: return not evil["messages"].is_empty())
	var id: int = evil["ids"][0] if not evil["ids"].is_empty() else -1
	var transport: RefCounted = evil["transport"]
	transport.send(id, Protocol.welcome(2, {}, [[Protocol.HOST_ID, AVATAR_A, NO_STAMP]]), true)
	for tail: Array in bad:
		transport.send(id, var_to_bytes([Protocol.Kind.PEER_POSE, Protocol.HOST_ID, Vector3.ZERO, 0.0, 0.0, true] + tail), true)
	transport.send(id, var_to_bytes([Protocol.Kind.PEER_POSE, Protocol.HOST_ID, Vector3.ZERO, 0.0, 0.0, true, 15]), true)
	await _pump(func() -> bool: return not glog["poses"].is_empty())
	_check("da casa: 4 tortos viram 4 faltas, e só a pose certa chega", _strikes(guest) == bad.size() and glog["poses"].size() == 1
			and glog["poses"][0][1]["g"] == 15 and guest.get_state() == Session.State.VISITING)
	transport.send(id, var_to_bytes([Protocol.Kind.PEER_POSE, Protocol.HOST_ID, Vector3.ZERO, 0.0, 0.0, true]), true)  # sem o gesto
	await _pump(func() -> bool: return guest.get_state() == Session.State.OFF)
	_check("a quinta falta encerra a visita", guest.get_state() == Session.State.OFF and _said(glog, "dados estranhos") and glog["poses"].size() == 1)
	_close_raw(evil)
	_drop(guest)

	var host := _new_session()
	var host_log := _listen(host)
	host.host(0, AVATAR_A)
	var witness := _new_session()
	var witness_log := _listen(witness)
	witness.join("%s:%d" % [LOCAL, host.get_port()], host.get_code(), 1, AVATAR_B)
	await _pump(func() -> bool: return witness.get_state() == Session.State.VISITING)
	var raw := await _raw_client(host.get_port())
	raw["transport"].send(1, Protocol.hello(host.get_code(), AVATAR_B), true)
	for tail: Array in bad:
		raw["transport"].send(1, var_to_bytes([Protocol.Kind.POSE, Vector3.ZERO, 0.0, 0.0, true] + tail), true)
	raw["transport"].send(1, var_to_bytes([Protocol.Kind.POSE, Vector3.ZERO, 0.0, 0.0, true, 6]), true)
	await _pump(func() -> bool: return not host_log["poses"].is_empty() and not witness_log["poses"].is_empty())
	_check("da visita: nenhum torto é repassado, e a pose certa é", host_log["poses"].size() == 1 and witness_log["poses"].size() == 1
			and witness_log["poses"][0][1]["g"] == 6)
	_close_raw(raw)
	witness.leave()
	host.leave()
	_drop(witness)
	_drop(host)


# --- leave() dentro de um sinal ----------------------------------------------

func _check_leave_in_signals() -> void:
	print("== leave() dentro de um sinal ==")
	var host := _new_session()
	var host_log := _listen(host)
	host.host(0, AVATAR_A)
	var address := "%s:%d" % [LOCAL, host.get_port()]

	# Quem visita sai no primeiro peer_joined (são dois: quem convida e a outra visita).
	var first := _new_session()
	first.join(address, host.get_code(), 1, AVATAR_B)
	await _pump(func() -> bool: return first.get_state() == Session.State.VISITING)
	var second := _new_session()
	var second_log := _listen(second)
	second.peer_joined.connect(func(_id: int) -> void: second.leave(), CONNECT_ONE_SHOT)
	second.join(address, host.get_code(), 1, AVATAR_B)
	await _pump(func() -> bool: return second.get_state() == Session.State.OFF)
	_check("sair no peer_joined: desliga", second.get_state() == Session.State.OFF and second.get_peers().is_empty())
	_check("e só um peer_joined saiu (nenhum depois do peer_left)", second_log["joined"].size() == 1
			and _no_join_after_leave(second_log))
	_check("e o estado mudou 3 vezes (entrando, visitando, desligado)", second_log["states"] == [
			Session.State.JOINING, Session.State.VISITING, Session.State.OFF])
	await _pump(func() -> bool: return host.get_peers().size() == 1)
	_check("quem convida vê a saída", host.get_peers().size() == 1)
	_drop(second)

	# Quem visita sai no state_changed da chegada: nenhum peer_joined sai.
	var third := _new_session()
	var third_log := _listen(third)
	third.state_changed.connect(func() -> void:
		if third.get_state() == Session.State.VISITING:
			third.leave())
	third.join(address, host.get_code(), 1, AVATAR_B)
	await _pump(func() -> bool: return third.get_state() == Session.State.OFF)
	_check("sair no state_changed da chegada: nenhum peer_joined", third.get_state() == Session.State.OFF
			and third_log["joined"].is_empty() and _no_join_after_leave(third_log))
	await _pump(func() -> bool: return host.get_peers().size() == 1)
	_drop(third)

	# Quem visita sai no aviso de recusa: nada de sinal em dobro.
	var refused := _new_session()
	var refused_log := _listen(refused)
	refused.problem.connect(func(_message: String) -> void: refused.leave())
	refused.join(address, "%04d" % ((host.get_code().to_int() + 1) % 10000), 1, AVATAR_B)
	await _pump(func() -> bool: return refused.get_state() == Session.State.OFF)
	_check("sair no aviso: um aviso e um desligado só", refused_log["problems"].size() == 1
			and refused_log["states"] == [Session.State.JOINING, Session.State.OFF])
	_drop(refused)

	# Quem convida fecha a casa no peer_left (a visita disse tchau).
	var first_id: int = host.get_peers()[0] if not host.get_peers().is_empty() else -1
	host.peer_left.connect(func(_id: int) -> void: host.leave(), CONNECT_ONE_SHOT)
	first.leave()
	await _pump(func() -> bool: return host.get_state() == Session.State.OFF)
	_check("fechar a casa no peer_left: desliga", host.get_state() == Session.State.OFF)
	_check("e o peer_left da visita saiu uma vez só", host_log["left"].count(first_id) == 1)

	# leave() duas vezes: a segunda não faz nada.
	var states_before: int = host_log["states"].size()
	host.leave()
	_check("leave() de novo não avisa nada", host_log["states"].size() == states_before)
	_drop(first)
	_drop(host)


# --- Abrir de novo e sair durante a entrada ----------------------------------

func _check_reopen() -> void:
	print("== abrir, fechar e abrir de novo ==")
	var host := _new_session()
	_check("abrir", host.host(0, AVATAR_A) == OK)
	host.leave()
	_check("fechar e abrir de novo", host.host(0, AVATAR_A) == OK and host.get_state() == Session.State.HOSTING
			and Protocol.is_valid_code(host.get_code()))
	var address := "%s:%d" % [LOCAL, host.get_port()]

	var guest := _new_session()
	var guest_log := _listen(guest)
	guest.join(address, host.get_code(), 1, AVATAR_B)
	guest.leave()  # ainda entrando
	_check("sair durante a entrada desliga na hora", guest.get_state() == Session.State.OFF and guest_log["problems"].is_empty())
	await _pump(func() -> bool: return false, 300)
	_check("e quem convida não fica com a visita", host.get_peers().is_empty() and guest_log["joined"].is_empty())
	guest.join(address, host.get_code(), 1, AVATAR_B)
	await _pump(func() -> bool: return guest.get_state() == Session.State.VISITING)
	_check("depois, entrar de novo funciona", guest.get_state() == Session.State.VISITING and host.get_peers().size() == 1)
	guest.leave()
	await _pump(func() -> bool: return host.get_peers().is_empty())
	guest.join(address, host.get_code(), 1, AVATAR_B)
	await _pump(func() -> bool: return guest.get_state() == Session.State.VISITING)
	_check("sair e entrar de novo funciona", guest.get_state() == Session.State.VISITING and host.get_peers().size() == 1)
	guest.leave()
	host.leave()
	_drop(guest)
	_drop(host)


# --- O limite de poses -------------------------------------------------------

func _check_pose_limit() -> void:
	print("== limite de poses ==")
	var host := _new_session()
	var host_log := _listen(host)
	host.host(0, AVATAR_A)
	var raw := await _raw_client(host.get_port())
	raw["transport"].send(1, Protocol.hello(host.get_code(), AVATAR_B), true)
	await _pump(func() -> bool: return host.get_peers().size() == 1)
	var pose := Protocol.pose(Protocol.clean_pose({"p": Vector3.ZERO, "y": 0.0, "v": 1.0, "f": true, "g": 0}))
	for i in Session.MAX_POSES_PER_SECOND * 3:
		raw["transport"].send(1, pose, true)  # com garantia: chegam todas, de uma vez
	await _pump(func() -> bool: return false, 400)
	_check("num segundo, só %d poses valem" % Session.MAX_POSES_PER_SECOND, host_log["poses"].size() == Session.MAX_POSES_PER_SECOND)
	_check("e quem manda demais não é desligado (só perde as poses)", host.get_peers().size() == 1)
	host.clock_offset_ms += 1100
	raw["transport"].send(1, pose, true)
	await _pump(func() -> bool: return host_log["poses"].size() > Session.MAX_POSES_PER_SECOND)
	_check("no segundo seguinte, a pose volta a valer", host_log["poses"].size() == Session.MAX_POSES_PER_SECOND + 1)
	_close_raw(raw)
	host.leave()
	_drop(host)


# --- O maior número de visita ------------------------------------------------

func _check_max_id() -> void:
	print("== o maior número de visita ==")
	var made: Array = []
	var host: RefCounted = Session.new(func() -> RefCounted:
		var transport: RefCounted = TransportEnet.new()
		made.append(transport)
		return transport)
	_pollers.append(host)
	host.host(0, AVATAR_A)
	made[0].set("_next_id", Protocol.MAX_ID)  # finge que a casa já recebeu muita gente
	var address := "%s:%d" % [LOCAL, host.get_port()]
	var last := _new_session()
	last.join(address, host.get_code(), 1, AVATAR_B)
	await _pump(func() -> bool: return last.get_state() == Session.State.VISITING)
	_check("o MAX_ID ainda entra", last.get_state() == Session.State.VISITING and host.get_peers() == [Protocol.MAX_ID])
	var over := _new_session()
	var over_log := _listen(over)
	over.join(address, host.get_code(), 1, AVATAR_B)
	await _pump(func() -> bool: return over.get_state() == Session.State.OFF)
	_check("depois do MAX_ID, a conexão é desligada", over.get_state() == Session.State.OFF and over_log["joined"].is_empty())
	_check("e quem já estava segue lá", host.get_peers() == [Protocol.MAX_ID] and last.get_state() == Session.State.VISITING)
	last.leave()
	host.leave()
	_drop(last)
	_drop(over)
	_drop(host)


# --- A tranca que dobra ------------------------------------------------------

func _check_lock_doubles() -> void:
	print("== a tranca que dobra ==")
	var host := _new_session()
	var host_log := _listen(host)
	host.host(0, AVATAR_A)
	var port: int = host.get_port()
	var code: String = host.get_code()
	var address := "%s:%d" % [LOCAL, port]
	var wrong := "%04d" % ((code.to_int() + 1) % 10000)
	for lap in Session.MAX_LOCKS + 1:
		for i in Session.MAX_WRONG_CODES:
			var tryer := _new_session()
			tryer.join(address, wrong, 1, AVATAR_B)
			await _pump(func() -> bool: return tryer.get_state() == Session.State.OFF)
			_drop(tryer)
		if lap == Session.MAX_LOCKS:
			break
		var minutes := 1 << lap
		var left_ms: int = host.get("_locked_until_ms") - (Time.get_ticks_msec() + host.clock_offset_ms)
		_check("a tranca %d dura %d min" % [lap + 1, minutes], left_ms > Session.LOCK_MS * minutes - 10000
				and left_ms <= Session.LOCK_MS * minutes and _said(host_log, "por %d minuto" % minutes))
		host.clock_offset_ms += Session.LOCK_MS * minutes + 1000
		await _pump(func() -> bool: return host.get("_locked_until_ms") == -1)
	_check("depois de %d trancas, a casa fecha" % Session.MAX_LOCKS, host.get_state() == Session.State.OFF
			and _said(host_log, "fechou por segurança"))
	var private_ok := true
	for message: String in host_log["problems"]:
		private_ok = private_ok and not message.contains(code) and not message.contains(str(port)) and not message.contains(LOCAL)
	_check("nenhum aviso leva o código ou o endereço", private_ok)
	_check("abrir de novo funciona (com tranca zerada)", host.host(0, AVATAR_A) == OK and host.get("_locks") == 0)
	host.leave()
	_drop(host)


# --- O carimbo e o amigo reconhecido (Fase 25.9) ------------------------------

func _bytes(size: int) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(size)
	bytes.fill(7)
	return bytes


## O carimbo nos três pacotes que o levam. Cada caso ruim é um pacote certo com UM defeito.
func _check_stamp_field() -> void:
	print("== o carimbo no pacote ==")
	var mine := Protocol.stamp("1234", ID_ANA)
	# A conta, feita aqui de outro jeito: se o formato mudar, os hubs deixam de se reconhecer.
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(("game-hub/encontro/carimbo/1234/" + ID_ANA).to_utf8_buffer())
	_check("são os 3 primeiros bytes do SHA-256", mine == context.finish().slice(0, 3))
	_check("muda com o código e com a pessoa", mine != Protocol.stamp("1235", ID_ANA) and mine != Protocol.stamp("1234", ID_BIA))
	_check("sem um SteamID de verdade, vazio", ["", "123", "abcdefghijklmnopq", ID_ANA + "0"].all(
			func(id: String) -> bool: return Protocol.stamp("1234", id).is_empty()))

	var hello: Array = [Protocol.Kind.HELLO, 4, "1234", AVATAR_A]
	var joined: Array = [Protocol.Kind.PEER_JOINED, 2, AVATAR_A]
	var passed: Array[String] = []
	for good: PackedByteArray in [NO_STAMP, mine]:
		var there: Array = [Protocol.parse(var_to_bytes(hello + [good])).get("stamp"), Protocol.parse(var_to_bytes(joined + [good])).get("stamp"),
				Protocol.parse(var_to_bytes([Protocol.Kind.WELCOME, 2, {}, [[1, AVATAR_A, good]]])).get("stamps", {}).get(1)]
		if there != [good, good, good]:
			passed.append(str(good.size()))
	_check("o vazio e o de 3 chegam iguais, nos três %s" % [passed], passed.is_empty())
	_check("o formato é este: o carimbo no fim", bytes_to_var(Protocol.hello("1234", AVATAR_A, mine)) == hello + [mine]
			and bytes_to_var(Protocol.peer_joined(2, AVATAR_A, mine)) == joined + [mine])
	for bad: Variant in [_bytes(1), _bytes(2), _bytes(4), _bytes(16), _bytes(4096), mine.hex_encode(), "abc", "", ID_ANA,
			ID_ANA.to_int(), 0, null, true, Array(mine), [], {}, PackedInt32Array([1, 2, 3, 4]), RefCounted.new()]:
		if not Protocol.parse(var_to_bytes(hello + [bad])).is_empty() or not Protocol.parse(var_to_bytes(joined + [bad])).is_empty() \
				or not Protocol.parse(var_to_bytes([Protocol.Kind.WELCOME, 2, {}, [[1, AVATAR_A, bad]]])).is_empty() or Protocol.is_valid_stamp(bad):
			passed.append(type_string(typeof(bad)) + " " + str(bad).left(20))
	_check("outro tamanho e outro tipo: o pacote não vale %s" % [passed], passed.is_empty())
	_check("sem o carimbo (a forma da versão 3), não vale", Protocol.parse(var_to_bytes(hello)).is_empty()
			and Protocol.parse(var_to_bytes(joined)).is_empty() and Protocol.parse(var_to_bytes([Protocol.Kind.WELCOME, 2, {}, [[1, AVATAR_A]]])).is_empty())
	_check("com um campo a mais, não vale", Protocol.parse(var_to_bytes(hello + [mine, 0])).is_empty()
			and Protocol.parse(var_to_bytes(joined + [mine, 0])).is_empty()
			and Protocol.parse(var_to_bytes([Protocol.Kind.WELCOME, 2, {}, [[1, AVATAR_A, mine, 0]]])).is_empty())

	# O maior WELCOME: a maior sala e três pessoas com o maior avatar que passa.
	var big := {"version": 2, "body": "x".repeat(32), "colors": {}, "finish": 4, "walk": 3, "parts": _bytes(16)}
	for i in 8:
		big["colors"][("cor%d" % i).rpad(16, "x")] = "#".rpad(16, "a")
	while var_to_bytes(big).size() > Protocol.MAX_AVATAR_BYTES:
		big["colors"].erase(big["colors"].keys()[0])
	var room := {}
	while Protocol.is_valid_room(room.merged({"k%d" % room.size(): "s".repeat(100)})):
		room["k%d" % room.size()] = "s".repeat(100)
	var full := Protocol.welcome(5, room, [[1, big, mine], [2, big, mine], [3, big, mine]])
	print("   o maior WELCOME: %d de %d bytes (avatar de %d, sala de %d)" % [full.size(), Protocol.MAX_PACKET_BYTES,
			var_to_bytes(big).size(), var_to_bytes(room).size()])
	_check("a prova é com o tamanho máximo", var_to_bytes(big).size() > 560 and var_to_bytes(room).size() > 900)
	_check("a maior sala e três pessoas cabem no WELCOME", full.size() <= Protocol.MAX_PACKET_BYTES
			and Protocol.parse(full).get("peers", {}).size() == 3 and Protocol.parse(full)["stamps"].size() == 3)
	_check("mesmo no limite exato dos tetos", Protocol.MAX_ROOM_BYTES + 3 * (Protocol.MAX_AVATAR_BYTES + 64) + 64 <= Protocol.MAX_PACKET_BYTES)
	_check("WELCOME com quatro pessoas não vale", Protocol.parse(Protocol.welcome(9, {}, [[1, AVATAR_A, mine], [2, AVATAR_A, NO_STAMP],
			[3, AVATAR_A, NO_STAMP], [4, AVATAR_A, NO_STAMP]])).is_empty())


## Uma sessão que anota em "sent" tudo o que manda.
func _new_recorded(sent: Array) -> RefCounted:
	var session: RefCounted = Session.new(func() -> RefCounted:
		var transport := RecordingTransport.new()
		transport.sent = sent
		return transport)
	_pollers.append(session)
	return session


class RecordingTransport:
	extends "res://autoload/meeting/meeting_transport_enet.gd"
	var sent: Array = []

	func send(id: int, data: PackedByteArray, reliable: bool) -> void:
		sent.append(data)
		super(id, data, reliable)

	func send_voice(id: int, data: PackedByteArray) -> void:
		sent.append(data)
		super(id, data)


## Tudo o que a Godot imprime (print, aviso e erro), para procurar o que não podia sair.
class Listener:
	extends Logger
	var lines: PackedStringArray = []
	var _lock := Mutex.new()

	func _log_message(message: String, _error: bool) -> void:
		_add(message)

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor: bool,
			_type: int, _traces: Array[ScriptBacktrace]) -> void:
		_add(code + " " + rationale)

	func _add(text: String) -> void:
		_lock.lock()
		lines.append(text)
		_lock.unlock()


## O SteamID em qualquer das formas em que poderia escapar: texto, o número de 64 bits, o
## número da conta (a metade de baixo) e os bytes do texto em hexadecimal.
func _leaks(data: PackedByteArray, steam_id: String) -> bool:
	var whole := PackedByteArray()
	whole.resize(8)
	whole.encode_s64(0, steam_id.to_int())
	var hex := data.hex_encode()
	for shape: PackedByteArray in [steam_id.to_utf8_buffer(), whole, whole.slice(0, 4), steam_id.to_utf8_buffer().hex_encode().to_utf8_buffer()]:
		var at := hex.find(shape.hex_encode())
		if at >= 0:
			return true
	return false


## Um encontro de quatro: cada um reconhece só quem está na própria lista.
func _check_friends_meet() -> void:
	print("== o amigo reconhecido ==")
	_check("a procura acha o SteamID nas quatro formas", _leaks(var_to_bytes([ID_ANA]), ID_ANA) and _leaks(var_to_bytes([ID_ANA.to_int()]), ID_ANA)
			and _leaks(var_to_bytes([ID_ANA.to_int() & 0xFFFFFFFF]), ID_ANA) and _leaks(ID_ANA.to_utf8_buffer().hex_encode().to_utf8_buffer(), ID_ANA)
			and not _leaks(var_to_bytes([ID_BIA]), ID_ANA))
	var ear := Listener.new()
	OS.add_logger(ear)
	var sent: Array = []
	var host := _new_recorded(sent)
	var hlog := _listen(host)
	host.set_friends(PackedStringArray([ID_AWAY, ID_ANA]))
	host.host(0, AVATAR_A, ID_HOST)
	var address := "%s:%d" % [LOCAL, host.get_port()]
	var ana := _new_recorded(sent)
	var alog := _listen(ana)
	ana.set_friends(PackedStringArray([ID_HOST, ID_CAIO]))
	ana.join(address, host.get_code(), 1, AVATAR_B, ID_ANA)
	await _pump(func() -> bool: return ana.get_state() == Session.State.VISITING)
	var ana_id: int = host.get_peers()[0]
	_check("quem convida reconhece a amiga, uma vez, antes do peer_joined", hlog["friends"] == [[ana_id, ID_ANA]]
			and host.get_peer_friend(ana_id) == ID_ANA)
	_check("ela reconhece quem convidou", alog["friends"] == [[1, ID_HOST]] and ana.get_peer_friend(1) == ID_HOST)

	var bia := _new_recorded(sent)  # sem SteamID, e a lista dela só chega depois
	var blog := _listen(bia)
	bia.join(address, host.get_code(), 1, AVATAR_B)
	await _pump(func() -> bool: return bia.get_state() == Session.State.VISITING)
	var caio := _new_recorded(sent)
	caio.join(address, host.get_code(), 1, AVATAR_B, ID_CAIO)
	await _pump(func() -> bool: return ana.get_peers().size() == 3 and bia.get_peers().size() == 3 and caio.get_peers().size() == 3)
	var bia_id: int = host.get_peers()[1]
	var caio_id: int = host.get_peers()[2]
	_check("quem não sabe o próprio SteamID não é reconhecido", host.get_peer_friend(bia_id) == "" and caio.get_peer_friend(bia_id) == "")
	_check("quem não está na lista também não", host.get_peer_friend(caio_id) == "" and hlog["friends"].size() == 1)
	_check("entre visitas: pelo PEER_JOINED", ana.get_peer_friend(caio_id) == ID_CAIO)
	caio.set_friends(PackedStringArray([ID_ANA]))
	_check("e pelo WELCOME", caio.get_peer_friend(ana_id) == ID_ANA)
	_check("sem lista, ninguém", blog["friends"].is_empty() and bia.get_peer_friend(1) == "")
	bia.set_friends(PackedStringArray([ID_CAIO, ID_HOST, "lixo", ""]))
	_check("a lista que chega depois refaz a conta", bia.get_peer_friend(1) == ID_HOST and bia.get_peer_friend(caio_id) == ID_CAIO
			and bia.get_peer_friend(ana_id) == "" and blog["friends"].size() == 2)
	bia.set_friends(PackedStringArray([ID_CAIO, ID_HOST]))
	_check("a mesma lista de novo não avisa nada", blog["friends"].size() == 2)
	bia.set_friends(PackedStringArray([ID_CAIO]))
	_check("quem saiu da lista deixa de ser reconhecido, com aviso", bia.get_peer_friend(1) == "" and blog["friends"].back() == [1, ""])

	for session: RefCounted in [host, ana, bia, caio]:
		session.send_pose({"p": Vector3.ZERO, "y": 0.0, "v": 0.0, "f": true, "g": 0})
		session.send_voice(1, _bytes(40))
	caio.leave()
	await _pump(func() -> bool: return ana.get_peers().size() == 2)
	_check("quem saiu não é mais ninguém", ana.get_peer_friend(caio_id) == "" and not alog["left"].is_empty())
	# Uma recusa também passa pela rede.
	var tryer := _new_recorded(sent)
	tryer.join(address, "%04d" % ((host.get_code().to_int() + 1) % 10000), 1, AVATAR_B, ID_CAIO)
	await _pump(func() -> bool: return tryer.get_state() == Session.State.OFF)
	host.leave()
	await _pump(func() -> bool: return ana.get_state() == Session.State.OFF and bia.get_state() == Session.State.OFF)
	_check("no fim, ninguém fica reconhecido", ana.get_peer_friend(1) == "" and host.get_peer_friend(ana_id) == "")
	OS.remove_logger(ear)
	_check_no_leak("no encontro de quatro", sent, ear.lines)
	for session: RefCounted in [host, ana, bia, caio, tryer]:
		_drop(session)


func _check_no_leak(where: String, sent: Array, lines: PackedStringArray) -> void:
	var kinds := {}
	var leaked := 0
	for data: PackedByteArray in sent:
		kinds[bytes_to_var(data)[0]] = true
		for steam_id: String in [ID_HOST, ID_ANA, ID_BIA, ID_CAIO, ID_AWAY]:
			leaked += 1 if _leaks(data, steam_id) else 0
	_check("%s: o SteamID não está em nenhum dos %d pacotes (%d tipos)" % [where, sent.size(), kinds.size()],
			leaked == 0 and kinds.has(Protocol.Kind.HELLO) and kinds.has(Protocol.Kind.WELCOME))
	var printed := "\n".join(lines)
	_check("%s: nem em nada do que foi impresso (%d linhas)" % [where, lines.size()], not lines.is_empty() and not printed.contains("7656119"))


## Dois com o mesmo carimbo, e alguém com o carimbo do dono da casa.
func _check_repeated_stamps() -> void:
	print("== carimbo repetido ==")
	var host := _new_session()
	var hlog := _listen(host)
	host.set_friends(PackedStringArray([ID_HOST, ID_ANA]))  # nem com o próprio SteamID na lista
	host.host(0, AVATAR_A, ID_HOST)
	var address := "%s:%d" % [LOCAL, host.get_port()]
	var ana := _new_session()
	ana.join(address, host.get_code(), 1, AVATAR_B, ID_ANA)
	var witness := _new_session()
	witness.set_friends(PackedStringArray([ID_HOST, ID_ANA]))
	await _pump(func() -> bool: return host.get_peers().size() == 1)
	witness.join(address, host.get_code(), 1, AVATAR_B, ID_BIA)
	await _pump(func() -> bool: return witness.get_peers().size() == 2)
	var ana_id: int = host.get_peers()[0]
	_check("sozinha, a amiga é reconhecida pelos dois", host.get_peer_friend(ana_id) == ID_ANA and witness.get_peer_friend(ana_id) == ID_ANA)

	var raw := await _raw_client(host.get_port())
	raw["transport"].send(1, Protocol.hello(host.get_code(), AVATAR_A, Protocol.stamp(host.get_code(), ID_ANA)), true)
	await _pump(func() -> bool: return witness.get_peers().size() == 3)
	var copy_id: int = host.get_peers()[2]
	_check("com o carimbo repetido, nenhum dos dois é a amiga (em casa)", host.get_peer_friend(ana_id) == "" and host.get_peer_friend(copy_id) == "")
	_check("nem para a outra visita", witness.get_peer_friend(ana_id) == "" and witness.get_peer_friend(copy_id) == "")
	_check("o falso nunca foi anunciado", hlog["friends"] == [[ana_id, ID_ANA], [ana_id, ""]])
	_close_raw(raw)
	await _pump(func() -> bool: return host.get_peers().size() == 2 and witness.get_peers().size() == 2)
	_check("o falso sai, e a amiga volta a ser ela", host.get_peer_friend(ana_id) == ID_ANA and witness.get_peer_friend(ana_id) == ID_ANA)

	raw = await _raw_client(host.get_port())
	raw["transport"].send(1, Protocol.hello(host.get_code(), AVATAR_A, Protocol.stamp(host.get_code(), ID_HOST)), true)
	await _pump(func() -> bool: return witness.get_peers().size() == 3)
	copy_id = host.get_peers()[2]
	_check("o carimbo do dono da casa: ele não reconhece ninguém", host.get_peer_friend(copy_id) == "" and host.get_peer_friend(ana_id) == ID_ANA)
	_check("e a outra visita não reconhece nem o dono", witness.get_peer_friend(copy_id) == "" and witness.get_peer_friend(1) == "")
	_close_raw(raw)
	# Dois amigos da lista com o mesmo carimbo (acontece: são só 3 bytes): não dá para saber qual é.
	var seen := {}
	var twins: PackedStringArray = []
	for i in 100000:
		var steam_id := str(76561190000100000 + i)
		var key := Protocol.stamp(host.get_code(), steam_id).hex_encode()
		if seen.has(key):
			twins = [seen[key], steam_id]
			break
		seen[key] = steam_id
	raw = await _raw_client(host.get_port())
	raw["transport"].send(1, Protocol.hello(host.get_code(), AVATAR_A, Protocol.stamp(host.get_code(), twins[0])), true)
	await _pump(func() -> bool: return host.get_peers().size() == 3)
	copy_id = host.get_peers()[2]
	host.set_friends(PackedStringArray([twins[0], ID_ANA]))
	_check("com um só deles na lista, é ele", host.get_peer_friend(copy_id) == twins[0])
	host.set_friends(PackedStringArray([twins[0], twins[1], ID_ANA]))
	_check("com os dois, não é ninguém", host.get_peer_friend(copy_id) == "" and host.get_peer_friend(ana_id) == ID_ANA)
	_close_raw(raw)
	host.leave()
	for session: RefCounted in [host, ana, witness]:
		session.leave()
		_drop(session)


## Carimbos tortos dos dois lados: nenhum entra, cada um conta uma falta, e o certo ainda vale.
func _check_evil_stamps() -> void:
	print("== carimbo mal-intencionado ==")
	var host := _new_session()
	var hlog := _listen(host)
	host.set_friends(PackedStringArray([ID_ANA]))
	host.host(0, AVATAR_A, ID_HOST)
	var raw := await _raw_client(host.get_port())
	var right := Protocol.stamp(host.get_code(), ID_ANA)
	for bad: Variant in [_bytes(2), _bytes(16), _bytes(4096), right.hex_encode()]:
		raw["transport"].send(1, var_to_bytes([Protocol.Kind.HELLO, 4, host.get_code(), AVATAR_B, bad]), true)
	await _pump(func() -> bool: return false, 300)
	_check("a casa não deixa entrar com carimbo de 2, 16, 4096 ou em texto", host.get_peers().is_empty() and hlog["joined"].is_empty()
			and raw["messages"].is_empty() and not raw["closed"][0])
	raw["transport"].send(1, Protocol.hello(host.get_code(), AVATAR_B, right), true)
	await _pump(func() -> bool: return host.get_peers().size() == 1)
	_check("e o carimbo certo, depois deles, entra e é reconhecido", hlog["friends"].size() == 1 and hlog["friends"][0][1] == ID_ANA)
	_close_raw(raw)
	host.leave()
	_drop(host)

	var evil := _raw_host()
	var guest := _new_session()
	var glog := _listen(guest)
	guest.set_friends(PackedStringArray([ID_HOST, ID_BIA, ID_CAIO]))
	guest.join("%s:%d" % [LOCAL, evil["port"]], "1234", 1, AVATAR_B, ID_ANA)
	await _pump(func() -> bool: return not evil["messages"].is_empty())
	var id: int = evil["ids"][0] if not evil["ids"].is_empty() else -1
	var transport: RefCounted = evil["transport"]
	transport.send(id, var_to_bytes([Protocol.Kind.WELCOME, 2, {}, [[1, AVATAR_A, _bytes(2)]]]), true)
	transport.send(id, Protocol.welcome(9, {}, [[1, AVATAR_A, NO_STAMP], [3, AVATAR_A, NO_STAMP], [4, AVATAR_A, NO_STAMP], [5, AVATAR_A, NO_STAMP]]), true)
	await _pump(func() -> bool: return _strikes(guest) == 2)
	_check("da casa: carimbo torto e quatro pessoas são faltas, e a visita segue entrando", _strikes(guest) == 2
			and guest.get_state() == Session.State.JOINING and glog["joined"].is_empty())
	# A casa devolve à visita o carimbo dela mesma, o do dono e um repetido.
	var own: PackedByteArray = evil["messages"][0].get("stamp", NO_STAMP)
	transport.send(id, Protocol.welcome(2, {}, [[1, AVATAR_A, Protocol.stamp("1234", ID_HOST)], [3, AVATAR_A, own]]), true)
	transport.send(id, var_to_bytes([Protocol.Kind.PEER_JOINED, 4, AVATAR_A, _bytes(16)]), true)
	transport.send(id, Protocol.peer_joined(4, AVATAR_A, Protocol.stamp("1234", ID_HOST)), true)
	await _pump(func() -> bool: return guest.get_peers().size() == 3)
	_check("o meu carimbo de volta, e o do dono repetido: ninguém é reconhecido", own.size() == 3 and _strikes(guest) == 3
			and [1, 3, 4].all(func(peer: int) -> bool: return guest.get_peer_friend(peer) == ""))
	guest.set_friends(PackedStringArray([ID_ANA, ID_HOST]))
	_check("nem com o meu SteamID na lista", [1, 3, 4].all(func(peer: int) -> bool: return guest.get_peer_friend(peer) == ""))
	guest.leave()
	_close_raw(evil)
	_drop(guest)


## Quem ouve o peer_friend_changed também pode sair ali dentro.
func _check_leave_when_recognized() -> void:
	print("== leave() ao reconhecer ==")
	var host := _new_session()
	host.host(0, AVATAR_A, ID_HOST)
	var address := "%s:%d" % [LOCAL, host.get_port()]
	var ana := _new_session()
	ana.join(address, host.get_code(), 1, AVATAR_B, ID_ANA)
	await _pump(func() -> bool: return host.get_peers().size() == 1)
	var guest := _new_session()
	var glog := _listen(guest)
	guest.set_friends(PackedStringArray([ID_HOST, ID_ANA]))
	guest.peer_friend_changed.connect(func(_id: int) -> void: guest.leave())
	guest.join(address, host.get_code(), 1, AVATAR_B, ID_BIA)
	await _pump(func() -> bool: return guest.get_state() == Session.State.OFF)
	_check("de visita: um aviso só, e nenhum peer_joined depois", guest.get_state() == Session.State.OFF
			and glog["friends"].size() == 1 and glog["joined"].is_empty())
	await _pump(func() -> bool: return host.get_peers().size() == 1)
	_drop(guest)
	ana.leave()
	await _pump(func() -> bool: return host.get_peers().is_empty())
	host.set_friends(PackedStringArray([ID_ANA]))
	var hlog := _listen(host)
	host.peer_friend_changed.connect(func(_id: int) -> void: host.leave())
	ana.join(address, host.get_code(), 1, AVATAR_B, ID_ANA)
	await _pump(func() -> bool: return host.get_state() == Session.State.OFF)
	_check("em casa: fecha, sem peer_joined de quem não está mais", host.get_state() == Session.State.OFF
			and hlog["joined"].is_empty() and host.get_peers().is_empty())
	ana.leave()
	_drop(ana)
	_drop(host)


## Fecha a casa do Meeting e a abre de novo (outro encontro, outro código).
func _next_meeting(guests: Array) -> String:
	var meeting := root.get_node("Meeting")
	meeting.leave()
	await _pump(func() -> bool: return guests.all(func(guest: RefCounted) -> bool: return guest.get_state() == Session.State.OFF))
	meeting.host()
	return meeting.get_code()


## O Meeting de verdade com arquivos e SteamID de teste. Devolve o que o _restore_meeting desfaz.
func _borrow_meeting(friends: PackedStringArray) -> Dictionary:
	var avatars := root.get_node("Avatars")
	var config := root.get_node("AppConfig")
	var service := root.get_node("FriendsService")
	_clean_friends_folder()
	var kept := {"folder": avatars.folder, "changed": [], "friends": avatars._friends.duplicate()}
	avatars.folder = FRIENDS_FOLDER
	config._config.set_value("steam", "steam_id", ID_HOST)
	config._config.set_value("meeting", "port", _free_port())
	service._friend_ids = friends
	service.friends_changed.emit()
	kept["listen"] = func(steam_id: String) -> void: kept["changed"].append(steam_id)
	avatars.friend_changed.connect(kept["listen"])
	return kept


func _restore_meeting(kept: Dictionary) -> void:
	var avatars := root.get_node("Avatars")
	var config := root.get_node("AppConfig")
	var service := root.get_node("FriendsService")
	root.get_node("Meeting").leave()
	avatars.friend_changed.disconnect(kept["listen"])
	service._friend_ids = PackedStringArray()
	service.friends_changed.emit()
	config._config.erase_section_key("steam", "steam_id")
	config._config.erase_section_key("meeting", "port")
	avatars._friends = kept["friends"]
	avatars.folder = kept["folder"]
	_clean_friends_folder()


func _shirt(color: String) -> Dictionary:
	return {"version": 1, "body": "human", "colors": {"shirt": color}}


# --- A troca de avatar (Fase 25.9.1) ------------------------------------------

func _check_avatar_field() -> void:
	print("== a troca de avatar no pacote ==")
	_check("o formato é este", bytes_to_var(Protocol.new_avatar(AVATAR_A)) == [12, AVATAR_A]
			and bytes_to_var(Protocol.peer_new_avatar(2, AVATAR_A)) == [13, 2, AVATAR_A])
	_check("vai e volta igual", Protocol.parse(Protocol.new_avatar(AVATAR_A)) == {"kind": 12, "avatar": AVATAR_A}
			and Protocol.parse(Protocol.peer_new_avatar(2, AVATAR_A)) == {"kind": 13, "id": 2, "avatar": AVATAR_A})
	var passed: Array[String] = []
	for bad: Variant in [[], [AVATAR_A, 0], [AVATAR_A, NO_STAMP], [{}], ["human"], [null], [{"version": 1, "body": "human"}],
			[AVATAR_A.merged({"finish": 5})], [AVATAR_A.merged({"parts": _bytes(17)})], [RefCounted.new()]]:
		if not Protocol.parse(var_to_bytes([12] + bad)).is_empty() or not Protocol.parse(var_to_bytes([13, 2] + bad)).is_empty():
			passed.append(str(bad).left(40))
	_check("campo a mais ou a menos e avatar torto: não vale %s" % [passed], passed.is_empty())
	_check("número de visita torto: não vale", [0, -1, 1 << 21, "2", 2.0, null].all(func(id: Variant) -> bool:
		return Protocol.parse(var_to_bytes([13, id, AVATAR_A])).is_empty()))


## Quantas trocas de avatar há no que foi mandado.
func _changes(sent: Array) -> int:
	return sent.filter(func(data: PackedByteArray) -> bool: return bytes_to_var(data)[0] in [12, 13]).size()


func _check_avatar_change() -> void:
	print("== a troca de avatar ==")
	var host_sent: Array = []
	var ana_sent: Array = []
	var host := _new_recorded(host_sent)
	var hlog := _listen(host)
	host.host(0, _shirt("#000001"), ID_HOST)
	var address := "%s:%d" % [LOCAL, host.get_port()]
	var ana := _new_recorded(ana_sent)
	var alog := _listen(ana)
	ana.join(address, host.get_code(), 1, _shirt("#000002"), ID_ANA)
	await _pump(func() -> bool: return host.get_peers().size() == 1)
	var bia := _new_session()
	var blog := _listen(bia)
	bia.join(address, host.get_code(), 1, _shirt("#000003"), ID_BIA)
	await _pump(func() -> bool: return bia.get_peers().size() == 2 and ana.get_peers().size() == 2)
	var ana_id: int = host.get_peers()[0]
	host.set_friends(PackedStringArray([ID_ANA]))

	ana.set_avatar(_shirt("#0000a1"))
	await _pump(func() -> bool: return bia.get_peer_avatar(ana_id) == _shirt("#0000a1"))
	_check("a visita troca: a casa e a outra visita veem, uma vez", host.get_peer_avatar(ana_id) == _shirt("#0000a1")
			and bia.get_peer_avatar(ana_id) == _shirt("#0000a1") and hlog["avatars"] == [ana_id] and blog["avatars"] == [ana_id])
	_check("a troca não volta a quem a mandou, e quem ela é não muda", alog["avatars"].is_empty() and _strikes(ana) == 0
			and host.get_peer_friend(ana_id) == ID_ANA)
	host.set_avatar(_shirt("#0000b1"))
	await _pump(func() -> bool: return ana.get_peer_avatar(1) == _shirt("#0000b1") and bia.get_peer_avatar(1) == _shirt("#0000b1"))
	_check("quem convida troca: as duas visitas veem", alog["avatars"] == [1] and blog["avatars"] == [ana_id, 1])

	# Uma rajada: nada sai antes do intervalo, e depois só a última.
	var before := _changes(ana_sent)
	for i in 20:
		ana.set_avatar(_shirt("#0001%02d" % i))
		host.set_avatar(_shirt("#0002%02d" % i))
		await _pump(func() -> bool: return false, 10)
	_check("em rajada, nada sai antes de 2 s", _changes(ana_sent) == before and host.get_peer_avatar(ana_id) == _shirt("#0000a1"))
	# Quem entra agora já vê o avatar novo de quem convida, que as outras ainda nem receberam.
	var late := _new_session()
	var llog := _listen(late)
	late.join(address, host.get_code(), 1, AVATAR_A, ID_CAIO)
	await _pump(func() -> bool: return late.get_peers().size() == 3)
	_check("quem chega depois já vê os novos", late.get_peer_avatar(1) == _shirt("#000219") and late.get_peer_avatar(ana_id) == _shirt("#0000a1"))
	ana.clock_offset_ms += Session.AVATAR_INTERVAL_MS
	host.clock_offset_ms += Session.AVATAR_INTERVAL_MS
	await _pump(func() -> bool: return bia.get_peer_avatar(ana_id) == _shirt("#000119") and bia.get_peer_avatar(1) == _shirt("#000219"))
	await _pump(func() -> bool: return false, 100)
	_check("depois, sai só a última de cada um", _changes(ana_sent) == before + 1 and blog["avatars"].size() == 4
			and bia.get_peer_avatar(ana_id) == _shirt("#000119") and bia.get_peer_avatar(1) == _shirt("#000219"))
	_check("a troca que já veio na entrada não avisa nada", llog["avatars"] == [ana_id])

	# Ir e voltar antes do intervalo não é troca; um avatar que não passa na conferência também não.
	ana.set_avatar(_shirt("#123456"))
	ana.set_avatar(_shirt("#000119"))
	ana.set_avatar({"version": 1, "body": ""})
	ana.clock_offset_ms += Session.AVATAR_INTERVAL_MS
	await _pump(func() -> bool: return false, 100)
	_check("voltar ao mesmo avatar não manda nada", _changes(ana_sent) == before + 1)

	# Quem ouve a troca pode sair ali dentro.
	bia.peer_avatar_changed.connect(func(_id: int) -> void: bia.leave())
	host.peer_avatar_changed.connect(func(_id: int) -> void: host.leave())
	ana.set_avatar(_shirt("#777777"))
	ana.clock_offset_ms += Session.AVATAR_INTERVAL_MS
	await _pump(func() -> bool: return [host, ana, bia, late].all(func(s: RefCounted) -> bool: return s.get_state() == Session.State.OFF))
	_check("leave() dentro do aviso fecha tudo", host.get_state() == Session.State.OFF and ana.get_state() == Session.State.OFF
			and bia.get_state() == Session.State.OFF and host.get_peers().is_empty())
	for session: RefCounted in [host, ana, bia, late]:
		session.leave()
		_drop(session)


func _check_evil_avatar() -> void:
	print("== a troca de avatar mal-intencionada ==")
	var host := _new_session()
	var hlog := _listen(host)
	host.host(0, AVATAR_A)
	var witness := _new_session()
	var wlog := _listen(witness)
	witness.join("%s:%d" % [LOCAL, host.get_port()], host.get_code(), 1, AVATAR_B)
	await _pump(func() -> bool: return host.get_peers().size() == 1)
	var raw := await _raw_client(host.get_port())
	var links: Dictionary = host._links
	await _pump(func() -> bool: return links.size() == 2)
	var link: RefCounted = links[links.keys().filter(func(id: int) -> bool: return not host.get_peers().has(id))[0]]
	raw["transport"].send(1, Protocol.new_avatar(AVATAR_B), true)
	await _pump(func() -> bool: return link.strikes == 1)
	_check("antes da entrada: falta, e ninguém muda", link.strikes == 1 and hlog["avatars"].is_empty() and host.get_peers().size() == 1)
	raw["transport"].send(1, Protocol.hello(host.get_code(), AVATAR_B), true)
	await _pump(func() -> bool: return witness.get_peers().size() == 2)
	var raw_id: int = host.get_peers()[1]
	raw["transport"].send(1, var_to_bytes([12, AVATAR_A, 0]), true)
	raw["transport"].send(1, Protocol.peer_new_avatar(host.get_peers()[0], AVATAR_A), true)  # a voz da casa, na boca de uma visita
	await _pump(func() -> bool: return link.strikes == 3)
	_check("estragada, ou fingindo ser a casa: falta, e ninguém muda", link.strikes == 3 and hlog["avatars"].is_empty() and wlog["avatars"].is_empty())
	raw["transport"].send(1, Protocol.new_avatar(AVATAR_B), true)
	for i in 40:
		raw["transport"].send(1, Protocol.new_avatar(_shirt("#0003%02d" % i)), true)
	await _pump(func() -> bool: return false, 400)
	_check("igual não é troca, e em rajada a casa aceita só 10 (com a igual), sem falta", hlog["avatars"].size() == 9
			and wlog["avatars"].size() == 9 and link.strikes == 3 and host.get_peer_avatar(raw_id) == _shirt("#000308"))
	host.clock_offset_ms += Session.AVATAR_WINDOW_MS
	raw["transport"].send(1, Protocol.new_avatar(_shirt("#0000ff")), true)
	await _pump(func() -> bool: return wlog["avatars"].size() == 10)
	_check("passada a janela, ela troca de novo", witness.get_peer_avatar(raw_id) == _shirt("#0000ff"))
	_close_raw(raw)
	host.leave()
	for session: RefCounted in [host, witness]:
		session.leave()
		_drop(session)

	var evil := _raw_host()
	var guest := _new_session()
	var glog := _listen(guest)
	guest.join("%s:%d" % [LOCAL, evil["port"]], "1234", 1, AVATAR_B)
	await _pump(func() -> bool: return not evil["messages"].is_empty())
	var id: int = evil["ids"][0]
	var transport: RefCounted = evil["transport"]
	transport.send(id, Protocol.peer_new_avatar(1, AVATAR_B), true)
	await _pump(func() -> bool: return _strikes(guest) == 1)
	_check("da casa, antes da entrada: falta", _strikes(guest) == 1 and guest.get_state() == Session.State.JOINING)
	transport.send(id, Protocol.welcome(2, {}, [[1, AVATAR_A, NO_STAMP], [3, AVATAR_A, NO_STAMP]]), true)
	transport.send(id, Protocol.peer_new_avatar(2, AVATAR_A), true)   # o meu próprio
	transport.send(id, Protocol.peer_new_avatar(4, AVATAR_B), true)   # ninguém
	transport.send(id, Protocol.new_avatar(AVATAR_B), true)           # a forma da visita
	await _pump(func() -> bool: return _strikes(guest) == 4)
	_check("o meu número, um ausente e a forma errada: faltas, e ninguém muda", _strikes(guest) == 4 and glog["avatars"].is_empty()
			and guest.get_peers() == ([1, 3] as Array[int]))
	for i in 40:
		transport.send(id, Protocol.peer_new_avatar(1, _shirt("#0004%02d" % i)), true)
	transport.send(id, Protocol.peer_new_avatar(3, AVATAR_B), true)
	await _pump(func() -> bool: return guest.get_peer_avatar(3) == AVATAR_B)
	_check("em rajada: só 10 de cada pessoa, sem falta", glog["avatars"].count(1) == 10 and glog["avatars"].count(3) == 1
			and _strikes(guest) == 4 and guest.get_state() == Session.State.VISITING)
	guest.leave()
	_close_raw(evil)
	_drop(guest)


## Quem grava o avatar da amiga: só o primeiro número de visita que é ela, ao chegar e ao sair.
func _check_writers() -> void:
	print("== quem grava o avatar da amiga (em casa) ==")
	var meeting := root.get_node("Meeting")
	var avatars := root.get_node("Avatars")
	var config := root.get_node("AppConfig")
	var kept := _borrow_meeting(PackedStringArray([ID_ANA]))
	var changed: Array = kept["changed"]
	var stored := func() -> Color: return avatars.recipe_for_friend(ID_ANA).shirt_color
	meeting.host()
	var address := "%s:%d" % [LOCAL, config.get_meeting_port()]
	var ana := _new_session()
	ana.join(address, meeting.get_code(), 1, _shirt("#00aa00"), ID_ANA)
	await _pump(func() -> bool: return meeting.get_peers().size() == 1)
	_check("ao chegar, grava", changed.size() == 1 and stored.call() == Color("00aa00"))
	for color: String in ["#00bb00", "#00cc00"]:
		ana.set_avatar(_shirt(color))
		ana.clock_offset_ms += Session.AVATAR_INTERVAL_MS
		await _pump(func() -> bool: return meeting.get_peer_avatar(meeting.get_peers()[0]) == _shirt(color))
	_check("trocando no meio, ainda não", changed.size() == 1)
	ana.leave()
	await _pump(func() -> bool: return meeting.get_peers().is_empty())
	_check("ao sair, grava a última, uma vez", changed.size() == 2 and stored.call() == Color("00cc00"))

	# A impostora: copia o carimbo da amiga que saiu, entra, troca e sai, várias vezes.
	for i in 3:
		var raw := await _raw_client(config.get_meeting_port())
		raw["transport"].send(1, Protocol.hello(meeting.get_code(), _shirt("#ff000%d" % i), Protocol.stamp(meeting.get_code(), ID_ANA)), true)
		await _pump(func() -> bool: return meeting.get_peers().size() == 1)
		if i == 0:
			_check("a impostora é tomada pela amiga (a plaquinha é uma dica)", meeting.get_peer_friend(meeting.get_peers()[0]) == ID_ANA)
		raw["transport"].send(1, Protocol.new_avatar(_shirt("#ee000%d" % i)), true)
		await _pump(func() -> bool: return meeting.get_peer_avatar(meeting.get_peers()[0]) == _shirt("#ee000%d" % i))
		_close_raw(raw)
		await _pump(func() -> bool: return meeting.get_peers().is_empty(), 9000)
	_check("e não muda o avatar guardado, nem ao chegar, nem ao trocar, nem ao sair", changed.size() == 2 and stored.call() == Color("00cc00"))

	# Nada fica para o outro encontro; e fechar a casa também grava a última.
	await _next_meeting([ana])
	ana.join(address, meeting.get_code(), 1, _shirt("#00dd00"), ID_ANA)
	await _pump(func() -> bool: return meeting.get_peers().size() == 1)
	_check("no encontro seguinte, ela grava de novo", changed.size() == 3 and stored.call() == Color("00dd00"))
	ana.set_avatar(_shirt("#00ee00"))
	await _pump(func() -> bool: return meeting.get_peer_avatar(meeting.get_peers()[0]) == _shirt("#00ee00"), 4000)
	# Com a cópia presente, ninguém é reconhecido; quem grava continua sendo ela.
	var copy := await _raw_client(config.get_meeting_port())
	copy["transport"].send(1, Protocol.hello(meeting.get_code(), _shirt("#ff0000"), Protocol.stamp(meeting.get_code(), ID_ANA)), true)
	await _pump(func() -> bool: return meeting.get_peers().size() == 2)
	meeting.leave()
	_check("a casa fecha: grava a última da amiga, e não a da cópia", changed.size() == 4 and stored.call() == Color("00ee00"))
	_close_raw(copy)
	await _pump(func() -> bool: return ana.get_state() == Session.State.OFF)

	# O meu avatar: trocar no Provador chega à visita.
	meeting.host()
	ana.join(address, meeting.get_code(), 1, _shirt("#00ee00"), ID_ANA)
	ana.set_friends(PackedStringArray([ID_HOST]))
	await _pump(func() -> bool: return ana.get_state() == Session.State.VISITING)
	_check("com os amigos ligados, a visita reconhece a casa", ana.get_peer_friend(1) == ID_HOST)
	var mine: AvatarSpec = avatars.get_mine()
	mine.finish = (mine.finish + 1) % 5
	# Só na memória: o config.cfg não pode mudar.
	var had: Variant = config._config.get_value("avatar", "finish", "")
	config._config.set_value("avatar", "finish", mine.finish)
	config.settings_changed.emit("avatar", "finish")
	await _pump(func() -> bool: return ana.get_peer_avatar(1).get("finish") == mine.finish, 4000)
	_check("o avatar novo de quem convida chega à visita (o Meeting ouve o mine_changed)", ana.get_peer_avatar(1).get("finish") == mine.finish)
	if had is String:
		config._config.erase_section_key("avatar", "finish")
	else:
		config._config.set_value("avatar", "finish", had)
	config.settings_changed.emit("avatar", "finish")

	# Com os amigos desligados no hub, o carimbo vai vazio.
	config._config.set_value("steam", "friends_enabled", false)
	await _next_meeting([ana])
	ana.join(address, meeting.get_code(), 1, AVATAR_B, ID_ANA)
	await _pump(func() -> bool: return ana.get_state() == Session.State.VISITING)
	_check("amigos desligados: a casa vai sem carimbo, e a visita não a reconhece", ana.get_state() == Session.State.VISITING
			and ana._stamps[1] == NO_STAMP and ana.get_peer_friend(1) == "")
	config._config.erase_section_key("steam", "friends_enabled")
	ana.leave()
	_drop(ana)
	_restore_meeting(kept)


## De visita, a casa é que diz quem entra e quem sai: ela pode repetir o número e o carimbo.
func _check_writers_visiting() -> void:
	print("== quem grava o avatar da amiga (de visita) ==")
	var meeting := root.get_node("Meeting")
	var avatars := root.get_node("Avatars")
	var kept := _borrow_meeting(PackedStringArray([ID_ANA]))
	var changed: Array = kept["changed"]
	var evil := _raw_host()
	meeting.join("%s:%d" % [LOCAL, evil["port"]], "1234")
	await _pump(func() -> bool: return not evil["messages"].is_empty())
	var id: int = evil["ids"][0]
	var transport: RefCounted = evil["transport"]
	var stamp := Protocol.stamp("1234", ID_ANA)
	_check("de visita, o carimbo é o meu", evil["messages"][0]["stamp"] == Protocol.stamp("1234", ID_HOST))
	transport.send(id, Protocol.welcome(2, {}, [[1, AVATAR_A, NO_STAMP]]), true)
	for i in 30:
		transport.send(id, Protocol.peer_joined(3, _shirt("#0005%02d" % i), stamp), true)
		transport.send(id, Protocol.peer_new_avatar(3, _shirt("#0006%02d" % i)), true)
		transport.send(id, Protocol.peer_left(3), true)
	transport.send(id, Protocol.room({"theme": "fim"}), true)
	await _pump(func() -> bool: return meeting.get_room().get("theme") == "fim")
	_check("o mesmo número entrando e saindo 30 vezes: duas gravações, as da primeira", changed.size() == 2
			and avatars.recipe_for_friend(ID_ANA).shirt_color == Color("000600"))
	meeting.leave()
	_check("no fim, nenhuma a mais", changed.size() == 2)
	_close_raw(evil)
	_restore_meeting(kept)


## O Meeting de verdade, com a lista do FriendsService e o arquivo do Avatars.
func _check_remembers() -> void:
	print("== a receita do amigo fica guardada ==")
	var ear := Listener.new()
	OS.add_logger(ear)
	var meeting := root.get_node("Meeting")
	var service := root.get_node("FriendsService")
	var avatars := root.get_node("Avatars")
	var config := root.get_node("AppConfig")
	_clean_friends_folder()
	var old_folder: String = avatars.folder
	avatars.folder = FRIENDS_FOLDER
	# Só na memória: nada é gravado no config.cfg.
	config._config.set_value("steam", "steam_id", ID_HOST)
	config._config.set_value("meeting", "port", _free_port())
	var sent: Array = []
	meeting._session._make_transport = func() -> RefCounted:
		var transport := RecordingTransport.new()
		transport.sent = sent
		return transport
	var changed: Array[String] = []
	avatars.friend_changed.connect(func(steam_id: String) -> void: changed.append(steam_id))

	_check("a casa abre", meeting.host() == OK)
	var code: String = meeting.get_code()
	# Peça fora da faixa e corpo desconhecido não derrubam nada; a chave a mais não é guardada.
	var recipe := {"version": 2, "body": "astronauta", "colors": {"shirt": "#112233"}, "finish": 3, "walk": 1, "parts": PackedByteArray(), "senha": "x"}
	var ana := _new_recorded(sent)
	ana.set_friends(PackedStringArray([ID_HOST]))
	var address := "%s:%d" % [LOCAL, config.get_meeting_port()]
	ana.join(address, code, 1, recipe, ID_ANA)
	var stranger := _new_recorded(sent)
	await _pump(func() -> bool: return ana.get_state() == Session.State.VISITING)
	stranger.join(address, code, 1, recipe, ID_BIA)
	await _pump(func() -> bool: return stranger.get_state() == Session.State.VISITING and meeting.get_peers().size() == 2)
	_check("a visita reconhece a casa (o Meeting manda o carimbo)", ana.get_peer_friend(1) == ID_HOST)
	_check("sem a lista de amigos, nada é guardado", changed.is_empty() and not FileAccess.file_exists(FRIENDS_FOLDER.path_join("amigos.json")))
	service._friend_ids = PackedStringArray([ID_ANA, ID_AWAY])
	service.friends_changed.emit()
	_check("a lista chega: só a amiga é guardada, uma vez", changed == [ID_ANA] and avatars._friends.keys() == [ID_ANA])
	var kept: AvatarSpec = avatars.recipe_for_friend(ID_ANA)
	_check("com o avatar que ela escolheu", kept.body == "astronauta" and kept.finish == 3 and kept.walk == 1 and kept.shirt_color == Color("112233"))
	service.friends_changed.emit()
	_check("a lista de minuto em minuto não grava de novo", changed == [ID_ANA])
	var text := FileAccess.get_file_as_string(FRIENDS_FOLDER.path_join("amigos.json"))
	_check("no arquivo, só a receita: sem a chave a mais e sem a desconhecida", text.contains("astronauta") and not text.contains("senha") and not text.contains(ID_BIA))

	# Outro encontro, com outro avatar: a receita nova toma o lugar da antiga.
	code = await _next_meeting([ana, stranger])
	stranger.join(address, code, 1, recipe, ID_BIA)
	await _pump(func() -> bool: return meeting.get_peers().size() == 1)
	recipe["body"] = "woman"
	recipe["parts"] = _bytes(17)  # peças demais: a casa não aceita
	ana.join(address, code, 1, recipe, ID_ANA)
	_check("peças fora da faixa nem saem daqui", ana._my_avatar.is_empty())
	await _pump(func() -> bool: return false, 200)
	_check("e a receita guardada continua a de antes", avatars.recipe_for_friend(ID_ANA).body == "astronauta" and meeting.get_peers().size() == 1)
	ana.leave()
	await _pump(func() -> bool: return false, 100)
	recipe["body"] = "dragao"
	recipe["parts"] = PackedByteArray()
	ana.join(address, code, 1, recipe, ID_ANA)
	await _pump(func() -> bool: return meeting.get_peers().size() == 2)
	_check("corpo desconhecido vira o Clássico, com as cores", avatars.recipe_for_friend(ID_ANA).body == AvatarSpec.CLASSIC
			and avatars.recipe_for_friend(ID_ANA).shirt_color == Color("112233"))
	code = await _next_meeting([ana, stranger])
	recipe["body"] = "meganthefox"
	ana.join(address, code, 1, recipe, ID_ANA)
	await _pump(func() -> bool: return meeting.get_peers().size() == 1)
	_check("a receita nova troca a antiga", avatars.recipe_for_friend(ID_ANA).body == "meganthefox" and changed.size() == 3)
	var reopened: Node = load("res://autoload/avatars.gd").new()
	reopened.folder = FRIENDS_FOLDER
	root.add_child(reopened)
	_check("com o hub reaberto, continua a dela", reopened.recipe_for_friend(ID_ANA).body == "meganthefox" and reopened._friends.size() == 1)
	reopened.free()

	meeting.leave()
	for session: RefCounted in [ana, stranger]:
		session.leave()
		_drop(session)
	OS.remove_logger(ear)
	_check_no_leak("com o Meeting", sent, ear.lines)
	meeting._session._make_transport = func() -> RefCounted: return TransportEnet.new()
	service._friend_ids = PackedStringArray()
	service.friends_changed.emit()
	config._config.erase_section_key("steam", "steam_id")
	config._config.erase_section_key("meeting", "port")
	avatars._friends.erase(ID_ANA)
	avatars.folder = old_folder
	_clean_friends_folder()


func _free_port() -> int:
	var transport: RefCounted = TransportEnet.new()
	transport.listen(0, 1)
	var port: int = transport.get_local_port()
	transport.close()
	return port


func _clean_friends_folder() -> void:
	for file in DirAccess.get_files_at(FRIENDS_FOLDER) if DirAccess.dir_exists_absolute(FRIENDS_FOLDER) else PackedStringArray():
		DirAccess.remove_absolute(FRIENDS_FOLDER.path_join(file))
	DirAccess.remove_absolute(FRIENDS_FOLDER)


# --- O autoload e o código ---------------------------------------------------

func _check_autoload() -> void:
	print("== autoload Meeting ==")
	var meeting := root.get_node_or_null("Meeting")
	_check("o autoload Meeting existe", meeting != null)
	if meeting == null:
		return
	for method in ["host", "join", "leave", "get_state", "get_address", "get_code", "get_peers",
			"get_peer_avatar", "get_peer_friend", "set_room", "get_room", "send_pose", "send_voice"]:
		_check("Meeting.%s() existe" % method, meeting.has_method(method))
	for signal_name in ["state_changed", "peer_joined", "peer_left", "peer_pose", "peer_voice", "room_changed", "problem", "peer_friend_changed"]:
		_check("sinal Meeting.%s existe" % signal_name, meeting.has_signal(signal_name))
	_check("começa desligado", meeting.get_state() == 0 and meeting.get_address() == "" and meeting.get_code() == "")
	_check("o estado tem os 4 nomes do contrato", meeting.State.keys() == ["OFF", "HOSTING", "JOINING", "VISITING"])
	_check("o Meeting roda com o hub pausado", meeting.process_mode == Node.PROCESS_MODE_ALWAYS)
	var config := root.get_node("AppConfig")
	_check("a porta do config.cfg está na faixa", config.get_meeting_port() >= 1024 and config.get_meeting_port() <= 65535)
	_check("a seção [meeting] é acrescentada", config.ADDED_SECTIONS.has("meeting"))
	_check("porta inválida vira a padrão", config.clean_meeting_port("abc") == config.DEFAULT_MEETING_PORT
			and config.clean_meeting_port(80) == config.DEFAULT_MEETING_PORT
			and config.clean_meeting_port(70000) == config.DEFAULT_MEETING_PORT
			and config.clean_meeting_port(5.5) == config.DEFAULT_MEETING_PORT)
	_check("porta válida é aceita", config.clean_meeting_port(50000) == 50000 and config.clean_meeting_port(" 50001 ") == 50001)


func _check_sources() -> void:
	print("== o código do encontro ==")
	var offenders: Array[String] = []
	for path in MEETING_FILES:
		var text := FileAccess.get_file_as_string(path)
		for token in ["load(", "_with_objects", "str_to_var", "res://worlds", "res://components", "worlds/", "components/", "print("]:
			if text.contains(token):
				offenders.append("%s cita %s" % [path.get_file(), token])
	for line in offenders:
		print("   ", line)
	_check("nada de load, objetos, mundo, componente ou print no encontro", offenders.is_empty())


# --- Ajudantes ---------------------------------------------------------------

func _new_session() -> RefCounted:
	var session: RefCounted = Session.new()
	_pollers.append(session)
	return session


func _drop(poller: RefCounted) -> void:
	_pollers.erase(poller)


## Grava o que a sessão avisa (para o teste olhar depois).
func _listen(session: RefCounted) -> Dictionary:
	# events: "j<id>" e "l<id>" na ordem em que saíram; states: o estado a cada state_changed.
	# friends: [id, quem a sessão diz que é], a cada peer_friend_changed.
	var record := {"joined": [], "left": [], "poses": [], "problems": [], "events": [], "states": [], "friends": [], "avatars": []}
	session.peer_friend_changed.connect(func(id: int) -> void: record["friends"].append([id, session.get_peer_friend(id)]))
	session.peer_avatar_changed.connect(func(id: int) -> void: record["avatars"].append(id))
	session.peer_joined.connect(func(id: int) -> void:
		record["joined"].append(id)
		record["events"].append("j%d" % id))
	session.peer_left.connect(func(id: int) -> void:
		record["left"].append(id)
		record["events"].append("l%d" % id))
	session.state_changed.connect(func() -> void: record["states"].append(session.get_state()))
	session.peer_pose.connect(func(id: int, pose: Dictionary) -> void: record["poses"].append([id, pose]))
	session.problem.connect(func(message: String) -> void: record["problems"].append(message))
	return record


func _said(record: Dictionary, words: String) -> bool:
	for message: String in record["problems"]:
		if message.contains(words):
			return true
	return false


func _set_room_ignored(host: RefCounted) -> bool:
	host.set_room({"p": Vector3.ONE})
	return host.get_room().get("theme") == "cabana"


## Um cliente cru (só o transporte), para mandar o que uma sessão honesta não manda.
func _raw_client(port: int) -> Dictionary:
	var transport: RefCounted = TransportEnet.new()
	var raw := {"transport": transport, "messages": [], "packets": [], "connected": [false], "closed": [false]}
	transport.peer_connected.connect(func(_id: int) -> void: raw["connected"][0] = true)
	transport.peer_disconnected.connect(func(_id: int, _reason: int) -> void: raw["closed"][0] = true)
	transport.packet_received.connect(func(_id: int, data: PackedByteArray) -> void:
		raw["packets"].append(data)
		raw["messages"].append(Protocol.parse(data)))
	transport.connect_to(LOCAL, port)
	_pollers.append(transport)
	await _pump(func() -> bool: return raw["connected"][0])
	return raw


## Uma casa crua (só o transporte), para mandar a quem visita o que uma casa
## honesta não manda. ids: as conexões que chegaram; messages: o que elas mandaram.
func _raw_host() -> Dictionary:
	var transport: RefCounted = TransportEnet.new()
	var raw := {"transport": transport, "messages": [], "packets": [], "ids": [], "closed": [false], "reason": [-1], "port": 0}
	transport.peer_connected.connect(func(id: int) -> void: raw["ids"].append(id))
	transport.peer_disconnected.connect(func(_id: int, reason: int) -> void:
		raw["closed"][0] = true
		raw["reason"][0] = reason)
	transport.packet_received.connect(func(_id: int, data: PackedByteArray) -> void:
		raw["packets"].append(data)
		raw["messages"].append(Protocol.parse(data)))
	transport.listen(0, 4)
	raw["port"] = transport.get_local_port()
	_pollers.append(transport)
	return raw


## As faltas da conexão com quem convida (do lado de quem visita), ou -1.
func _strikes(session: RefCounted) -> int:
	var links: Dictionary = session.get("_links")
	var link: RefCounted = links.get(1)
	return link.get("strikes") if link != null else -1


## Depois do primeiro peer_left, nenhum peer_joined.
func _no_join_after_leave(record: Dictionary) -> bool:
	var left := false
	for event: String in record["events"]:
		if event.begins_with("l"):
			left = true
		elif left:
			return false
	return true


func _close_raw(raw: Dictionary) -> void:
	raw["transport"].close()
	_drop(raw["transport"])


## Faz todos rodarem até a condição valer (ou o tempo acabar). Sem janela, um
## quadro passa muito rápido: o limite é de tempo, não de quadros.
func _pump(done: Callable, max_ms: int = 3000) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < max_ms:
		for poller: RefCounted in _pollers.duplicate():
			poller.poll()
		if done.call():
			return
		await process_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
