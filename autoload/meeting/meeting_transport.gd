class_name MeetingTransport
extends RefCounted
## O transporte do encontro (Fase 21.3): o "cano" por onde os pacotes passam.
##
## Esta é a base, que não faz nada. A versão de verdade, na mesma rede, é a
## MeetingTransportEnet. O caminho da internet (Steam, Epic, noray) entra depois
## como outra filha desta, sem mexer na MeetingSession.
##
## O transporte não sabe o que os pacotes dizem: só entrega bytes e avisa quem
## entrou e quem saiu. Quem confere o conteúdo é o MeetingProtocol.
##
## Os números das conexões: quem visita fala só com quem convida, que é sempre a
## conexão HOST_LINK (1). Quem convida numera as visitas a partir de 2, sem
## repetir enquanto a casa estiver aberta. A MeetingSession usa esses mesmos
## números como o id de cada pessoa.

## Uma conexão abriu (do lado de quem visita: chegou na casa).
signal peer_connected(id: int)
## Uma conexão fechou. reason diz por quê, do jeito que o outro lado contou:
## CLOSED_BY_THEM (fechou de propósito: saiu ou fechou a casa), DROPPED_BY_THEM
## (fechou só esta conexão: recusa ou desligamento) ou LOST (caiu ou não
## respondeu a tempo). Não sai para as conexões fechadas com disconnect_peer(id, true).
signal peer_disconnected(id: int, reason: int)
## Chegou um pacote (ainda não conferido).
signal packet_received(id: int, data: PackedByteArray)

## O número da conexão com quem convida (do lado de quem visita).
const HOST_LINK: int = 1

## Os motivos do peer_disconnected. Vão junto do próprio pedido de desconexão:
## assim o motivo chega mesmo quando o último pacote (o "tchau") se perde.
const LOST: int = 0
const CLOSED_BY_THEM: int = 1
const DROPPED_BY_THEM: int = 2


## Abre a casa: espera conexões nessa porta (0 = uma porta livre qualquer).
func listen(_port: int, _max_connections: int) -> Error:
	return ERR_UNAVAILABLE


## Tenta chegar numa casa (o endereço já conferido: um número de IP).
func connect_to(_address: String, _port: int) -> Error:
	return ERR_UNAVAILABLE


## Lê a rede e dispara os sinais. Chamado a cada quadro.
func poll() -> void:
	pass


## reliable = true: chega, e na ordem (entrada, sala, saída).
## reliable = false: pode se perder, e o velho que chega depois do novo é
## jogado fora (as poses, que logo são substituídas).
func send(_id: int, _data: PackedByteArray, _reliable: bool) -> void:
	pass


## A voz (Fase 21.8): sem garantia, num caminho separado das poses, e sem
## jogar fora o que chega fora de ordem (quem toca reordena pelo número do quadro).
func send_voice(_id: int, _data: PackedByteArray) -> void:
	pass


## Fecha uma conexão (o outro lado ouve DROPPED_BY_THEM). now = false espera o
## que está na fila sair antes (ex.: o pacote de recusa) e depois avisa com
## peer_disconnected; now = true fecha na hora, sem aviso.
func disconnect_peer(_id: int, _now: bool) -> void:
	pass


## Fecha tudo (os outros ouvem CLOSED_BY_THEM). O que já foi mandado (ex.: o
## "tchau") sai antes.
func close() -> void:
	pass


## Liga ou desliga a recusa de conexões novas (as que já existem seguem). Com
## a casa trancada, quem chega nem consegue conectar.
func refuse_new_connections(_refuse: bool) -> void:
	pass


## A porta onde a casa está aberta (0 se não estiver).
func get_local_port() -> int:
	return 0
