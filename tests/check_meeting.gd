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
##     a versão 2 é recusada nos dois sentidos, com o aviso de sempre;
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
	await _check_two()
	await _check_refusals()
	await _check_version_two()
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
	_check_autoload()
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
	_check("a versão do protocolo é a 3", Protocol.VERSION == 3)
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


## Casa nova com visita da versão 2, e o contrário. Os pacotes do outro lado estão escritos
## à mão, como a versão 2 os manda: [1, 2, código, avatar] e [2, 2].
func _check_version_two() -> void:
	print("== a versão 2 ==")
	var host := _new_session()
	host.host(0, AVATAR_A)
	var old_guest := await _raw_client(host.get_port())
	old_guest["transport"].send(1, var_to_bytes([1, 2, host.get_code(), AVATAR_B]), true)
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
	# A versão 2 só lê os dois primeiros campos de quem tem outra versão.
	var hello: Array = bytes_to_var(old_host["packets"][0]) if not old_host["packets"].is_empty() else []
	_check("a casa velha recebe uma apresentação que ela entende", hello.size() == 4 and hello.slice(0, 2) == [1, 3])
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

	transport.send(id, Protocol.welcome(2, {}, [[3, AVATAR_A]]), true)
	await _pump(func() -> bool: return _strikes(guest) == 1)
	_check("WELCOME sem quem convida: falta, e segue entrando", _strikes(guest) == 1 and guest.get_state() == Session.State.JOINING)
	transport.send(id, Protocol.welcome(Protocol.HOST_ID, {}, [[Protocol.HOST_ID, AVATAR_A]]), true)
	await _pump(func() -> bool: return _strikes(guest) == 2)
	_check("WELCOME com o número de quem convida: falta", _strikes(guest) == 2 and guest.get_state() == Session.State.JOINING)
	transport.send(id, Protocol.welcome(2, {}, [[Protocol.HOST_ID, AVATAR_A], [2, AVATAR_A]]), true)
	await _pump(func() -> bool: return _strikes(guest) == 3)
	_check("WELCOME com o número da própria visita: falta", _strikes(guest) == 3 and guest.get_state() == Session.State.JOINING)
	_check("nada disso virou presença", glog["joined"].is_empty() and guest.get_peers().is_empty())

	transport.send(id, Protocol.welcome(2, {"theme": "loft"}, [[Protocol.HOST_ID, AVATAR_A]]), true)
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
	transport.send(id, Protocol.welcome(2, {}, [[Protocol.HOST_ID, AVATAR_A], [3, AVATAR_A], [4, AVATAR_A]]), true)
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
	transport.send(id, Protocol.welcome(2, {}, [[Protocol.HOST_ID, AVATAR_A]]), true)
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


# --- O autoload e o código ---------------------------------------------------

func _check_autoload() -> void:
	print("== autoload Meeting ==")
	var meeting := root.get_node_or_null("Meeting")
	_check("o autoload Meeting existe", meeting != null)
	if meeting == null:
		return
	for method in ["host", "join", "leave", "get_state", "get_address", "get_code", "get_peers",
			"get_peer_avatar", "set_room", "get_room", "send_pose", "send_voice"]:
		_check("Meeting.%s() existe" % method, meeting.has_method(method))
	for signal_name in ["state_changed", "peer_joined", "peer_left", "peer_pose", "peer_voice", "room_changed", "problem"]:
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
	var record := {"joined": [], "left": [], "poses": [], "problems": [], "events": [], "states": []}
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
