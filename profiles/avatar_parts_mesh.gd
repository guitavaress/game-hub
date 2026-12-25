class_name AvatarPieceMesh
extends AvatarDrawing
## A MALHA de uma peça do avatar montado (Fase 25.13). Ela não tem formas: cada ponto diz em que
## três pontos do molde (AvatarMold) se apoia, e a peça é VESTIDA na hora de montar:
##   ponto = molde[a] * peso.x + molde[b] * peso.y + molde[c] * peso.z + folga * escala
## Por isso a mesma peça serve aos dois corpos, às quatro formas e a todos os rostos.

## Três pontos do molde por ponto da peça, o peso de cada um e a folga (m) até o pano.
@export var refs: PackedInt32Array = PackedInt32Array()
@export var ref_weights: PackedVector3Array = PackedVector3Array()
@export var offsets: PackedVector3Array = PackedVector3Array()
## A escala da folga, na ordem do AvatarMold.states.
@export var scales: PackedVector3Array = PackedVector3Array()
## Os pontos do molde que ela cobre: o triângulo da pele com os três cobertos não é desenhado.
@export var hides: PackedInt32Array = PackedInt32Array()
## Por ponto desenhado: 1 = recebe a cor da receita (a camiseta, e não o jeans). Nos olhos, 1 =
## a película transparente.
@export var tint: PackedByteArray = PackedByteArray()
## O APARO, para a pele não furar o pano: quanto (m) mover cada ponto. Na roupa, os pontos são da
## pele do molde; no calçado, dele mesmo, e só debaixo de uma calça comprida (hem > 0).
@export var trim_points: PackedInt32Array = PackedInt32Array()
@export var trim_moves: PackedVector3Array = PackedVector3Array()
## A altura (m) da barra da calça comprida. A parte do calçado acima dela não é desenhada.
@export var hem: float = 0.0
## No chapéu: o plano acima do qual o cabelo some, por três pontos do molde e a folga de cada um.
@export var hair_line_refs: PackedInt32Array = PackedInt32Array()
@export var hair_line_offsets: PackedVector3Array = PackedVector3Array()
## A luz é a de uma bola inteira, e não a de cada mecha (o cabelo afro).
@export var round_light: bool = false
