class_name AvatarParts
extends Resource
## O CATÁLOGO DO MONTAR (Fase 25.13): tudo o que dá para escolher no avatar montado, na ordem em
## que aparece. Arquivo: profiles/avatar_parts.tres, feito por tools/gerar_avatar_pecas.gd.
## O número 0 não é de ninguém: numa receita, ele quer dizer "a primeira que serve a este corpo".
##
## PEÇA NOVA PEDE VERSÃO NOVA DO PROTOCOLO (MeetingProtocol.VERSION): o hub que não a conhece troca o
## número dela pelo padrão, também ao repassar a receita aos outros da casa.

const PATH: String = "res://profiles/avatar_parts.tres"
## Os tipos de peça. "face_part" são as de todo rosto (olhos, dentes...), que ninguém escolhe.
const KINDS: Array[String] = ["shape", "face", "hair", "eyebrows", "outfit", "shoes", "hat", "face_part"]

## O molde (AvatarMold) e as peças.
@export_file("*.res") var mold: String = ""
@export var pieces: Array[AvatarPiece] = []
## Os controles do rosto, de -1 a 1: o nome no molde → o nome para mostrar. A ordem é contrato.
@export var controls: Dictionary[String, String] = {}
## As cores prontas de cada parte da receita (AvatarSpec.COLORS). São sugestões, e não contrato.
@export var palettes: Dictionary[String, PackedColorArray] = {}

static var _shared: AvatarParts


## O catálogo do hub (lido uma vez).
static func shared() -> AvatarParts:
	if _shared == null:
		_shared = load(PATH) as AvatarParts
	if _shared == null:
		_shared = AvatarParts.new()
	return _shared


## A peça deste tipo e número, ou null.
func find(kind: String, number: int) -> AvatarPiece:
	for piece in pieces:
		if piece.kind == kind and piece.number == number:
			return piece
	return null


## As peças de um tipo que servem a este corpo, na ordem da tela.
func options(kind: String, body: String) -> Array[AvatarPiece]:
	var found: Array[AvatarPiece] = []
	for piece in pieces:
		if piece.kind == kind and body in piece.bodies:
			found.append(piece)
	return found
