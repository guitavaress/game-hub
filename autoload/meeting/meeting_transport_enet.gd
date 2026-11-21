class_name MeetingTransportEnet
extends MeetingTransport
## O transporte do encontro na mesma rede (Fase 21.3), pelo ENet que vem com a
## Godot. Usa o ENetConnection direto: sem o MultiplayerAPI, sem RPC e sem nada
## preso à árvore de cenas.
##
## Três canais: o 0 com garantia de entrega (entrada, sala, saída), o 1 sem
## garantia (as poses) e o 2 sem garantia e sem ordem (a voz, Fase 21.8: assim
## ela não disputa a ordem com as poses, e quem toca reordena). Sem compressão
## e sem limite de banda (os pacotes são pequenos).
##
## Um hub da versão 1 (dois canais) ainda conecta: o ENet fica com o menor
## número de canais, e o HELLO (canal 0) leva a recusa de versão.
##
## Sem criptografia: na mesma rede, o código de visita passa às claras. O
## caminho da internet (21.9) vai pedir um transporte com criptografia.

const CHANNELS: int = 3
const RELIABLE_CHANNEL: int = 0
const UNRELIABLE_CHANNEL: int = 1
const VOICE_CHANNEL: int = 2
## Quanto tempo uma conexão muda leva para cair (o ENet confere sozinho, com
## "pings"). Os números são os do enet_peer_timeout: o fator, o mínimo e o
## máximo, em milissegundos.
const TIMEOUT_LIMIT: int = 32
const TIMEOUT_MIN_MS: int = 3000
const TIMEOUT_MAX_MS: int = 8000

var _connection: ENetConnection
var _peers: Dictionary[int, ENetPacketPeer] = {}
var _ids: Dictionary[ENetPacketPeer, int] = {}
var _next_id: int = HOST_LINK + 1
var _refusing: bool = false  # a casa está trancada: quem conecta é desligado na hora


func listen(port: int, max_connections: int) -> Error:
	close()
	var connection := ENetConnection.new()
	# "0.0.0.0" = todas as placas de rede desta máquina, só pelo IPv4 (a rede de
	# casa e a própria máquina, 127.0.0.1). O IPv6 fica de fora de propósito: ele
	# costuma ter endereço público, e a casa ficaria alcançável pela internet.
	var error := connection.create_host_bound("0.0.0.0", port, max_connections, CHANNELS, 0, 0)
	if error != OK:
		return error
	_connection = connection
	_next_id = HOST_LINK + 1
	_refusing = false
	return OK


func connect_to(address: String, port: int) -> Error:
	close()
	var connection := ENetConnection.new()
	var error := connection.create_host(1, CHANNELS, 0, 0)
	if error != OK:
		return error
	var peer := connection.connect_to_host(address, port, CHANNELS, 0)
	if peer == null:
		connection.destroy()
		return ERR_CANT_CONNECT
	_connection = connection
	_register(peer, HOST_LINK)
	return OK


func poll() -> void:
	# _connection é conferido a cada volta: quem ouve um sinal pode fechar tudo.
	while _connection != null:
		var event: Array = _connection.service(0)
		var kind: int = event[0]
		if kind == ENetConnection.EVENT_NONE or kind == ENetConnection.EVENT_ERROR:
			return
		var peer: ENetPacketPeer = event[1]
		if peer == null:
			continue
		match kind:
			ENetConnection.EVENT_CONNECT:
				var id: int = _ids.get(peer, 0)
				if id == 0:
					# Do lado de quem convida: uma visita nova. Com a casa trancada,
					# ou se os números acabaram (passaria do maior id que o protocolo
					# aceita), desliga na hora, sem avisar a sessão.
					if _refusing or _next_id > MeetingProtocol.MAX_ID:
						peer.peer_disconnect_now(DROPPED_BY_THEM)
						continue
					id = _next_id
					_next_id += 1
					_register(peer, id)
				peer.set_timeout(TIMEOUT_LIMIT, TIMEOUT_MIN_MS, TIMEOUT_MAX_MS)
				peer_connected.emit(id)
			ENetConnection.EVENT_DISCONNECT:
				# O número que o outro lado mandou junto da desconexão (0 = caiu).
				var reason: int = event[2]
				if reason != CLOSED_BY_THEM and reason != DROPPED_BY_THEM:
					reason = LOST
				var id: int = _ids.get(peer, 0)
				if id != 0:
					_forget(id)
					peer_disconnected.emit(id, reason)
			ENetConnection.EVENT_RECEIVE:
				# O pacote fica na fila do próprio peer.
				var data := peer.get_packet()
				var id: int = _ids.get(peer, 0)
				if id != 0:
					packet_received.emit(id, data)


func send(id: int, data: PackedByteArray, reliable: bool) -> void:
	var peer: ENetPacketPeer = _peers.get(id)
	if peer == null or not peer.is_active():
		return
	if reliable:
		peer.send(RELIABLE_CHANNEL, data, ENetPacketPeer.FLAG_RELIABLE)
	else:
		# Sem bandeira = sem garantia, mas em ordem (o ENet joga fora o atrasado).
		peer.send(UNRELIABLE_CHANNEL, data, 0)


func send_voice(id: int, data: PackedByteArray) -> void:
	var peer: ENetPacketPeer = _peers.get(id)
	# Quem conectou com menos de 3 canais não tem o da voz: o ENet recusaria cada pacote.
	if peer == null or not peer.is_active() or peer.get_channels() <= VOICE_CHANNEL:
		return
	peer.send(VOICE_CHANNEL, data, ENetPacketPeer.FLAG_UNSEQUENCED)


func disconnect_peer(id: int, now: bool) -> void:
	var peer: ENetPacketPeer = _peers.get(id)
	if peer == null:
		return
	if now:
		_forget(id)
		if peer.is_active():
			peer.peer_disconnect_now(DROPPED_BY_THEM)
	elif peer.is_active():
		peer.peer_disconnect_later(DROPPED_BY_THEM)


func close() -> void:
	if _connection == null:
		return
	var connection := _connection
	_connection = null
	# Primeiro manda o que está na fila (o "tchau"); depois avisa que saiu. O
	# enet_peer_disconnect limpa a fila, então a ordem importa.
	connection.flush()
	for peer: ENetPacketPeer in _peers.values():
		if peer.is_active():
			peer.peer_disconnect(CLOSED_BY_THEM)
	connection.flush()
	connection.destroy()
	_peers.clear()
	_ids.clear()


## O refuse_new_connections do próprio ENetConnection só vale com DTLS; aqui a
## recusa é feita à mão, no poll(): quem conecta é desligado na hora
## (DROPPED_BY_THEM), sem chegar à sessão.
func refuse_new_connections(refuse: bool) -> void:
	_refusing = refuse


func get_local_port() -> int:
	if _connection == null:
		return 0
	return _connection.get_local_port()


func _register(peer: ENetPacketPeer, id: int) -> void:
	_peers[id] = peer
	_ids[peer] = id


func _forget(id: int) -> void:
	var peer: ENetPacketPeer = _peers.get(id)
	_peers.erase(id)
	if peer != null:
		_ids.erase(peer)
