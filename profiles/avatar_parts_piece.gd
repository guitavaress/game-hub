class_name AvatarPiece
extends Resource
## Uma OPÇÃO do avatar montado (Fase 25.13): a ficha de uma forma, um rosto, um cabelo, uma roupa...
## É só dado; quem as junta é o AvatarParts.
##
## A malha e as pinturas são CAMINHOS, e não recursos: abrir a lista não carrega nada.

## O tipo (AvatarParts.KINDS) e o número dentro dele. É contrato de rede e de dado salvo: o
## número não muda nunca, e uma peça que sai deixa o número dela vago para sempre.
@export var kind: String = ""
@export var number: int = 0
## O nome no código e nos arquivos, e o nome para mostrar.
@export var id: String = ""
@export var display_name: String = ""
## Os corpos em que ela aparece para escolher ("man", "woman").
@export var bodies: PackedStringArray = PackedStringArray()
## O AvatarPieceMesh. "" = não desenha nada (sem cabelo, sem chapéu, uma forma, um rosto).
@export_file("*.res") var mesh: String = ""
## A pintura e o relevo dela ("" = não tem).
@export_file("*.webp") var paint: String = ""
@export_file("*.webp") var relief: String = ""
## A cor de fábrica da parte que recebe cor, e a luz média (linear) dessa parte na pintura: o
## shader divide por ela para trocar a cor e guardar as dobras.
@export var paint_color: Color = Color.WHITE
@export var paint_light: float = 1.0
## A licença e quem fez, numa linha. A ficha inteira está no LICENSE.txt da pasta das peças.
@export var license: String = ""
