class_name MeetingProtocol
extends RefCounted
## O protocolo do encontro (Fase 21.3): o formato de cada pacote e a conferência
## de tudo o que chega pela rede.
##
## Cada pacote é um Array pequeno, [tipo, campo, campo...], gravado com
## var_to_bytes e lido com bytes_to_var. O bytes_to_var não monta objeto de
## verdade (nada de script, recurso ou nó vindo de fora), mas ainda monta um
## EncodedObjectAsID quando o pacote traz um objeto "por número". Quem barra
## isso é a conferência de tipo: o parse() confere cada campo (tipo exato,
## tamanho e faixa; a sala e o avatar só aceitam tipos simples) e devolve
## um dicionário NOVO, montado por nós. Qualquer coisa estranha vira {} e o
## pacote é descartado. Nada daqui é carregado como recurso ou arquivo.
##
## Os pacotes (o "->" diz quem manda para quem):
##   HELLO        visita -> casa    [1, versão, código, avatar, carimbo]
##   REFUSE       casa -> visita    [2, motivo]
##   WELCOME      casa -> visita    [3, seu_id, sala, [[id, avatar, carimbo], ...]]
##   PEER_JOINED  casa -> visitas   [4, id, avatar, carimbo]
##   PEER_LEFT    casa -> visitas   [5, id]
##   ROOM         casa -> visitas   [6, sala]
##   POSE         visita -> casa    [7, posição, giro, velocidade, no_chão, gesto]
##   PEER_POSE    casa -> visitas   [8, id, posição, giro, velocidade, no_chão, gesto]
##   BYE          os dois lados     [9]
##   VOICE        visita -> casa    [10, quadro, bytes]      (Fase 21.8)
##   PEER_VOICE   casa -> visitas   [11, id, quadro, bytes]  (Fase 21.8)
##   AVATAR       visita -> casa    [12, avatar]             (Fase 25.9.1)
##   PEER_AVATAR  casa -> visitas   [13, id, avatar]         (Fase 25.9.1)
## A voz: "quadro" é o número do pedaço de 20 ms (0 a 65535, dá a volta) e
## "bytes" é o pacote Opus, que quem convida repassa sem abrir. Quem toca é o
## autoload Voice; aqui só se confere o tamanho e a faixa.
## O gesto (Fase 24.12) é só um número, de 0 (nenhum) a MAX_GESTURE. Ele é um estado, e
## vai em toda pose: um pacote perdido se conserta no seguinte, e quem chega depois já vê
## a dança. Aqui só se confere a faixa; o que cada número quer dizer é do corpo.
## O carimbo (Fase 25.9) é uma dica de quem é a pessoa, para quem já a tem na lista de amigos:
## um pedaço do resumo do código do encontro com o SteamID dela (ver stamp()). Não é segredo
## nem prova. Vem com STAMP_BYTES bytes, ou vazio quando o hub não diz quem é.
## A troca de avatar (Fase 25.9.1) não leva carimbo: quem é a pessoa não muda.
## O HELLO e o REFUSE nunca mudam de forma (só ganham campos no fim): é por eles
## que duas versões diferentes do hub se entendem o bastante para recusar.

## Versão do protocolo. Mude quando um pacote mudar de forma.
## 2 (Fase 21.8): a voz (VOICE e PEER_VOICE) e o terceiro canal do ENet.
## 3 (Fase 24.12): o gesto, no fim da pose.
## 4 (Fase 25.9): o carimbo, no fim do HELLO, do PEER_JOINED e de cada pessoa do WELCOME; e
## a troca de avatar (AVATAR e PEER_AVATAR).
const VERSION: int = 4
## Quantas pessoas cabem num encontro (quem convida + 3 visitas).
const MAX_PEOPLE: int = 4
## O número de quem convida. As visitas recebem 2, 3, 4... (sem repetir).
const HOST_ID: int = 1
## O maior número que um id pode ter (só para recusar números absurdos).
const MAX_ID: int = 1 << 20
## O código de visita: 4 dígitos.
const CODE_LENGTH: int = 4

## O maior pacote aceito, em bytes. O maior de verdade é o WELCOME (sala + 3 avatares).
const MAX_PACKET_BYTES: int = 4096
## A maior sala aceita (o dicionário, gravado), em bytes.
const MAX_ROOM_BYTES: int = 1024
## O maior avatar aceito (o dicionário, gravado), em bytes.
const MAX_AVATAR_BYTES: int = 640
## O pacote com mais campos é o PEER_POSE (7).
const MAX_FIELDS: int = 7

## O carimbo: o tamanho dele e o texto fixo que abre a conta. Mudar um dos dois muda todos os
## carimbos: pede outra VERSION. O tamanho é pequeno de propósito: quem testasse todas as contas
## da Steam acharia umas 256 com o mesmo carimbo, e não uma só. E a chance de um estranho
## parecer um amigo de quem tem 300 é de 1 em 56 mil.
const STAMP_BYTES: int = 3
const STAMP_DOMAIN: String = "game-hub/encontro/carimbo"

## A voz: o maior pacote Opus aceito (o normal é de 40 a 75 bytes) e o maior
## número de quadro (2 bytes: dá a volta em 65535).
const MAX_VOICE_BYTES: int = 512
const MAX_VOICE_FRAME: int = 65535

## A pose é relativa à sala: nenhum eixo passa disso (metros).
const POSE_LIMIT: float = 64.0
## A maior velocidade horizontal aceita (metros por segundo).
const SPEED_LIMIT: float = 30.0
## O maior giro aceito antes de normalizar (radianos; só para recusar lixo).
const YAW_LIMIT: float = 1000.0
## O maior número de gesto aceito. Há folga: o número que o corpo não conhece vale 0.
const MAX_GESTURE: int = 15

## A sala é opaca, mas só com tipos simples: bool, int, float, texto, lista e
## dicionário (com chave de texto). Estes são os limites dela.
const MAX_STRING: int = 128
const MAX_ITEMS: int = 64
const MAX_DEPTH: int = 4

## O avatar (formato do AvatarSpec.to_dict()): limites do corpo e das cores.
const MAX_BODY_LENGTH: int = 32
const MAX_COLORS: int = 8
const MAX_COLOR_TEXT: int = 16

## Os tipos de pacote (o primeiro campo).
enum Kind { HELLO = 1, REFUSE = 2, WELCOME = 3, PEER_JOINED = 4, PEER_LEFT = 5, ROOM = 6, POSE = 7, PEER_POSE = 8, BYE = 9,
		VOICE = 10, PEER_VOICE = 11, AVATAR = 12, PEER_AVATAR = 13 }
## Por que a casa recusou a entrada.
enum Refusal { CODE = 1, VERSION = 2, FULL = 3, LOCKED = 4 }


# --- Montar os pacotes -------------------------------------------------------

static func hello(code: String, avatar: Dictionary, my_stamp: PackedByteArray = PackedByteArray()) -> PackedByteArray:
	return _encode([Kind.HELLO, VERSION, code, avatar, my_stamp])


static func refuse(reason: Refusal) -> PackedByteArray:
	return _encode([Kind.REFUSE, int(reason)])


## peers: [[id, avatar, carimbo], ...] de quem já está no encontro (com quem convida).
static func welcome(your_id: int, room: Dictionary, peers: Array) -> PackedByteArray:
	return _encode([Kind.WELCOME, your_id, room, peers])


static func peer_joined(id: int, avatar: Dictionary, peer_stamp: PackedByteArray = PackedByteArray()) -> PackedByteArray:
	return _encode([Kind.PEER_JOINED, id, avatar, peer_stamp])


static func peer_left(id: int) -> PackedByteArray:
	return _encode([Kind.PEER_LEFT, id])


static func room(data: Dictionary) -> PackedByteArray:
	return _encode([Kind.ROOM, data])


## pose: já limpa por clean_pose().
static func pose(data: Dictionary) -> PackedByteArray:
	return _encode([Kind.POSE, data["p"], data["y"], data["v"], data["f"], data["g"]])


static func peer_pose(id: int, data: Dictionary) -> PackedByteArray:
	return _encode([Kind.PEER_POSE, id, data["p"], data["y"], data["v"], data["f"], data["g"]])


static func bye() -> PackedByteArray:
	return _encode([Kind.BYE])


## frame e bytes: já conferidos por is_valid_voice().
static func voice(frame: int, bytes: PackedByteArray) -> PackedByteArray:
	return _encode([Kind.VOICE, frame, bytes])


static func peer_voice(id: int, frame: int, bytes: PackedByteArray) -> PackedByteArray:
	return _encode([Kind.PEER_VOICE, id, frame, bytes])


## data: já limpo por clean_avatar().
static func new_avatar(data: Dictionary) -> PackedByteArray:
	return _encode([Kind.AVATAR, data])


static func peer_new_avatar(id: int, data: Dictionary) -> PackedByteArray:
	return _encode([Kind.PEER_AVATAR, id, data])


static func _encode(message: Array) -> PackedByteArray:
	return var_to_bytes(message)


# --- Ler o que chega ---------------------------------------------------------

## Lê um pacote sem confiar nele. Devolve {"kind": tipo, ...campos limpos}, ou {}
## se qualquer coisa estiver fora do formato (aí o pacote é descartado).
## Campos de cada tipo: HELLO {version, code, avatar, stamp} (com versão diferente, só
## {version}); REFUSE {reason}; WELCOME {your_id, room, peers: {id: avatar}, stamps: {id:
## carimbo}}; PEER_JOINED {id, avatar, stamp}; PEER_LEFT {id}; ROOM {room}; POSE {pose};
## PEER_POSE {id, pose}; BYE nenhum; VOICE {frame, bytes}; PEER_VOICE {id, frame, bytes};
## AVATAR {avatar}; PEER_AVATAR {id, avatar}.
static func parse(data: PackedByteArray) -> Dictionary:
	if data.size() < 8 or data.size() > MAX_PACKET_BYTES:
		return {}
	# O cabeçalho tem que ser o de um Array comum (sem tipo fixo). Isso recusa
	# barato quase todo lixo, antes mesmo de chamar o bytes_to_var.
	if data.decode_u32(0) != TYPE_ARRAY:
		return {}
	# Logo depois vem quantos campos o Array diz ter: nenhum pacote tem mais que MAX_FIELDS.
	if data.decode_u32(4) & 0x7FFFFFFF > MAX_FIELDS:
		return {}
	# Sem objetos de verdade; um EncodedObjectAsID pode vir, e a conferência de tipo abaixo o recusa.
	var value: Variant = bytes_to_var(data)
	if not value is Array:
		return {}
	var message: Array = value
	if message.is_empty() or message.is_typed() or typeof(message[0]) != TYPE_INT:
		return {}
	var kind: int = message[0]
	match kind:
		Kind.HELLO:
			return _parse_hello(message)
		Kind.REFUSE:
			if message.size() == 2 and typeof(message[1]) == TYPE_INT and Refusal.values().has(message[1]):
				return {"kind": kind, "reason": message[1]}
		Kind.WELCOME:
			return _parse_welcome(message)
		Kind.PEER_JOINED:
			if message.size() == 4 and is_valid_id(message[1]) and is_valid_stamp(message[3]):
				var avatar := clean_avatar(message[2])
				if not avatar.is_empty():
					return {"kind": kind, "id": message[1], "avatar": avatar, "stamp": message[3]}
		Kind.PEER_LEFT:
			if message.size() == 2 and is_valid_id(message[1]):
				return {"kind": kind, "id": message[1]}
		Kind.ROOM:
			if message.size() == 2 and is_valid_room(message[1]):
				return {"kind": kind, "room": (message[1] as Dictionary).duplicate(true)}
		Kind.POSE:
			if message.size() == 6:
				var read := _read_pose(message, 1)
				if not read.is_empty():
					return {"kind": kind, "pose": read}
		Kind.PEER_POSE:
			if message.size() == 7 and is_valid_id(message[1]):
				var read := _read_pose(message, 2)
				if not read.is_empty():
					return {"kind": kind, "id": message[1], "pose": read}
		Kind.BYE:
			if message.size() == 1:
				return {"kind": kind}
		Kind.VOICE:
			if message.size() == 3 and is_valid_voice(message[1], message[2]):
				return {"kind": kind, "frame": message[1], "bytes": message[2]}
		Kind.PEER_VOICE:
			if message.size() == 4 and is_valid_id(message[1]) and is_valid_voice(message[2], message[3]):
				return {"kind": kind, "id": message[1], "frame": message[2], "bytes": message[3]}
		Kind.AVATAR:
			if message.size() == 2:
				var avatar := clean_avatar(message[1])
				if not avatar.is_empty():
					return {"kind": kind, "avatar": avatar}
		Kind.PEER_AVATAR:
			if message.size() == 3 and is_valid_id(message[1]):
				var avatar := clean_avatar(message[2])
				if not avatar.is_empty():
					return {"kind": kind, "id": message[1], "avatar": avatar}
	return {}


static func _parse_hello(message: Array) -> Dictionary:
	if message.size() < 2 or typeof(message[1]) != TYPE_INT:
		return {}
	var version: int = message[1]
	if version != VERSION:
		# Outra versão: o resto pode ter outra forma. Basta saber a versão para recusar.
		return {"kind": Kind.HELLO, "version": version}
	if message.size() != 5 or not message[2] is String or not is_valid_code(message[2]) or not is_valid_stamp(message[4]):
		return {}
	var avatar := clean_avatar(message[3])
	if avatar.is_empty():
		return {}
	return {"kind": Kind.HELLO, "version": version, "code": message[2], "avatar": avatar, "stamp": message[4]}


static func _parse_welcome(message: Array) -> Dictionary:
	if message.size() != 4 or not is_valid_id(message[1]) or not is_valid_room(message[2]):
		return {}
	if not message[3] is Array:
		return {}
	var list: Array = message[3]
	if list.is_typed() or list.size() > MAX_PEOPLE - 1:
		return {}
	var peers := {}
	var stamps := {}
	for entry: Variant in list:
		if not entry is Array or (entry as Array).is_typed() or (entry as Array).size() != 3:
			return {}
		var id: Variant = entry[0]
		if not is_valid_id(id) or peers.has(id) or not is_valid_stamp(entry[2]):
			return {}
		var avatar := clean_avatar(entry[1])
		if avatar.is_empty():
			return {}
		peers[id] = avatar
		stamps[id] = entry[2]
	return {"kind": Kind.WELCOME, "your_id": message[1], "room": (message[2] as Dictionary).duplicate(true),
			"peers": peers, "stamps": stamps}


## Lê os 5 campos da pose a partir de start. Tipos exatos e faixas, ou {}.
static func _read_pose(message: Array, start: int) -> Dictionary:
	var position: Variant = message[start]
	var yaw: Variant = message[start + 1]
	var speed: Variant = message[start + 2]
	var on_floor: Variant = message[start + 3]
	if typeof(position) != TYPE_VECTOR3 or typeof(yaw) != TYPE_FLOAT \
			or typeof(speed) != TYPE_FLOAT or typeof(on_floor) != TYPE_BOOL:
		return {}
	return clean_pose({"p": position, "y": yaw, "v": speed, "f": on_floor, "g": message[start + 4]})


# --- Conferências (valem para o que chega e para o que sai) ------------------

## A pose no formato do contrato, conferida: {"p": Vector3, "y": float,
## "v": float, "f": bool, "g": int}. Aceita int onde vai float (do nosso lado, quem
## chama pode escrever 0). Fora da faixa, NaN, tipo errado ou campo faltando: {}.
static func clean_pose(value: Variant) -> Dictionary:
	if not value is Dictionary:
		return {}
	var data: Dictionary = value
	var position: Variant = data.get("p")
	var yaw: Variant = data.get("y")
	var speed: Variant = data.get("v")
	var on_floor: Variant = data.get("f")
	var gesture: Variant = data.get("g")
	if typeof(position) != TYPE_VECTOR3 or not _is_number(yaw) or not _is_number(speed) \
			or typeof(on_floor) != TYPE_BOOL or typeof(gesture) != TYPE_INT:
		return {}
	if gesture < 0 or gesture > MAX_GESTURE:
		return {}
	var p: Vector3 = position
	var y := float(yaw)
	var v := float(speed)
	if not p.is_finite() or absf(p.x) > POSE_LIMIT or absf(p.y) > POSE_LIMIT or absf(p.z) > POSE_LIMIT:
		return {}
	if not is_finite(y) or absf(y) > YAW_LIMIT:
		return {}
	if not is_finite(v) or v < 0.0 or v > SPEED_LIMIT:
		return {}
	return {"p": p, "y": wrapf(y, -PI, PI), "v": v, "f": bool(on_floor), "g": int(gesture)}


## O avatar no formato do AvatarSpec.to_dict(), conferido e copiado:
## {"version": int, "body": texto, "colors": {parte: texto}} e, desde a receita 2 (Fase
## 25.1), "finish": int, "walk": int e "parts": PackedByteArray. A receita 1 não tem os
## três: o que falta segue faltando. As peças passam pelo mesmo AvatarSpec.clean_parts do config.cfg
## (25.14). Chaves a mais são ignoradas. Quem confere se a cor é uma cor de verdade é o AvatarSpec.from_dict
## (do lado de quem desenha). Fora do formato: {}.
static func clean_avatar(value: Variant) -> Dictionary:
	if not value is Dictionary:
		return {}
	var data: Dictionary = value
	if data.is_typed() or data.size() > 8:
		return {}
	var version: Variant = data.get("version")
	var body: Variant = data.get("body")
	var colors: Variant = data.get("colors")
	if typeof(version) != TYPE_INT or version < 1 or version > 1000:
		return {}
	if not body is String or (body as String).is_empty() or (body as String).length() > MAX_BODY_LENGTH:
		return {}
	if not colors is Dictionary or (colors as Dictionary).is_typed() or (colors as Dictionary).size() > MAX_COLORS:
		return {}
	var clean_colors := {}
	for key: Variant in colors:
		var color: Variant = colors[key]
		if not key is String or (key as String).length() > MAX_COLOR_TEXT:
			return {}
		if not color is String or (color as String).length() > MAX_COLOR_TEXT:
			return {}
		clean_colors[key] = color
	var avatar := {"version": version, "body": body, "colors": clean_colors}
	var numbers := {"finish": AvatarSpec.MAX_FINISH, "walk": AvatarSpec.MAX_WALK}
	for key: String in numbers:
		if data.has(key):
			var number: Variant = data[key]
			if typeof(number) != TYPE_INT or number < 0 or number > numbers[key]:
				return {}
			avatar[key] = number
	if data.has("parts"):
		var parts: Variant = data["parts"]
		if typeof(parts) != TYPE_PACKED_BYTE_ARRAY or (parts as PackedByteArray).size() > AvatarSpec.MAX_PARTS:
			return {}
		# O número de peça que não existe não recusa a pessoa: vira o padrão, sozinho.
		avatar["parts"] = AvatarSpec.clean_parts(body, parts)
	if var_to_bytes(avatar).size() > MAX_AVATAR_BYTES:
		return {}
	return avatar


## A sala é opaca para o encontro, mas tem que ser pequena e só de tipos simples.
static func is_valid_room(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var items := _count_plain(value, 0)
	return items >= 0 and items <= MAX_ITEMS and var_to_bytes(value).size() <= MAX_ROOM_BYTES


## Quantos itens um valor simples tem (ele e os de dentro), ou -1 se tiver
## algum tipo não aceito, texto comprido, NaN ou fundura demais.
static func _count_plain(value: Variant, depth: int) -> int:
	if depth > MAX_DEPTH:
		return -1
	match typeof(value):
		TYPE_BOOL, TYPE_INT:
			return 1
		TYPE_FLOAT:
			return 1 if is_finite(value) else -1
		TYPE_STRING:
			return 1 if (value as String).length() <= MAX_STRING else -1
		TYPE_ARRAY:
			var list: Array = value
			if list.is_typed() or list.size() > MAX_ITEMS:
				return -1
			var total := 1
			for item: Variant in list:
				var inner := _count_plain(item, depth + 1)
				if inner < 0:
					return -1
				total += inner
			return total
		TYPE_DICTIONARY:
			var dict: Dictionary = value
			if dict.is_typed() or dict.size() > MAX_ITEMS:
				return -1
			var total := 1
			for key: Variant in dict:
				if not key is String or (key as String).length() > MAX_STRING:
					return -1
				var inner := _count_plain(dict[key], depth + 1)
				if inner < 0:
					return -1
				total += inner
			return total
	return -1


## Um pedaço de voz: o quadro é um inteiro de 0 a MAX_VOICE_FRAME e os bytes
## são um PackedByteArray de 1 a MAX_VOICE_BYTES (tipo exato: lista comum não vale).
static func is_valid_voice(frame: Variant, bytes: Variant) -> bool:
	if typeof(frame) != TYPE_INT or frame < 0 or frame > MAX_VOICE_FRAME:
		return false
	if typeof(bytes) != TYPE_PACKED_BYTE_ARRAY:
		return false
	var size: int = (bytes as PackedByteArray).size()
	return size >= 1 and size <= MAX_VOICE_BYTES


## O CARIMBO de uma pessoa neste encontro: os primeiros STAMP_BYTES do SHA-256 do texto fixo,
## do código e do SteamID. Quem tem o amigo na lista faz a mesma conta e o reconhece. É uma
## dica, e não um segredo nem uma prova: quem está no encontro pode copiar o carimbo de outro,
## e quem já desconfia de uma pessoa pode conferir se é ela. Com encontros de códigos
## diferentes, dá para cruzar os carimbos e descobrir a conta. Sem um SteamID de verdade (17
## dígitos), vazio.
static func stamp(code: String, steam_id: String) -> PackedByteArray:
	if steam_id.length() != 17 or not steam_id.is_valid_int():
		return PackedByteArray()
	return ("%s/%s/%s" % [STAMP_DOMAIN, code, steam_id]).sha256_buffer().slice(0, STAMP_BYTES)


## Um carimbo que pode chegar: vazio ou com o tamanho exato, e sempre em bytes.
static func is_valid_stamp(value: Variant) -> bool:
	return typeof(value) == TYPE_PACKED_BYTE_ARRAY and (value as PackedByteArray).size() in [0, STAMP_BYTES]


## 4 dígitos, de 0 a 9 (sem sinal, espaço nem letra).
static func is_valid_code(code: String) -> bool:
	if code.length() != CODE_LENGTH:
		return false
	for character in code:
		if not character in "0123456789":
			return false
	return true


## Um id de pessoa: inteiro de 1 a MAX_ID.
static func is_valid_id(value: Variant) -> bool:
	return typeof(value) == TYPE_INT and value >= HOST_ID and value <= MAX_ID


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT


# --- Endereços ---------------------------------------------------------------

## Lê o endereço que a pessoa escreveu: "192.168.0.10", "192.168.0.10:47630" ou
## "[fe80::1]:47630". Só número de IP (nome de máquina pediria uma consulta de
## DNS, que trava). Devolve {"host": texto, "port": int}, ou {} se não der.
static func parse_address(address: String, default_port: int) -> Dictionary:
	var text := address.strip_edges()
	var host := text
	var port_text := ""
	var has_port := false
	if text.begins_with("["):
		var close := text.find("]")
		if close == -1:
			return {}
		host = text.substr(1, close - 1)
		var rest := text.substr(close + 1)
		if not rest.is_empty():
			if not rest.begins_with(":"):
				return {}
			has_port = true
			port_text = rest.substr(1)
	elif text.count(":") == 1:
		host = text.get_slice(":", 0)
		port_text = text.get_slice(":", 1)
		has_port = true
	var port := default_port
	if has_port:
		if port_text.is_empty():
			return {}
		for character in port_text:
			if not character in "0123456789":
				return {}
		if port_text.length() > 5:
			return {}
		port = port_text.to_int()
	if host.is_empty() or not host.is_valid_ip_address() or port < 1 or port > 65535:
		return {}
	return {"host": host, "port": port}


## Entre os endereços desta máquina, o que um amigo da mesma rede usaria.
## Prefere a rede de casa (192.168...), depois 10..., depois 172.16-31... (que
## muitas vezes é de máquina virtual) e, por fim, qualquer IPv4 que não seja o
## da própria máquina. Sem nenhum: "127.0.0.1".
static func pick_lan_address(addresses: PackedStringArray) -> String:
	var best := ""
	var best_rank := 99
	for address in addresses:
		var rank := _lan_rank(address)
		if rank < best_rank:
			best = address
			best_rank = rank
	return best if not best.is_empty() else "127.0.0.1"


static func _lan_rank(address: String) -> int:
	var parts := address.split(".")
	if parts.size() != 4 or not address.is_valid_ip_address():
		return 99  # IPv6 ou lixo: fica de fora
	var a := parts[0].to_int()
	var b := parts[1].to_int()
	if a == 127 or a == 0 or (a == 169 and b == 254) or a >= 224:
		return 99  # a própria máquina, sem rede, ou multicast
	if a == 192 and b == 168:
		return 0
	if a == 10:
		return 1
	if a == 172 and b >= 16 and b <= 31:
		return 2
	return 3
