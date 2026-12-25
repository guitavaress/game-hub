class_name AvatarDrawing
extends Resource
## O DESENHO de uma parte do avatar montado (Fase 25.13): os triângulos e o que cada ponto
## desenhado tem de fixo. A posição não está aqui: ela sai da forma do corpo, na hora de montar.
## É só dado, feito por tools/gerar_avatar_pecas.gd.
##
## Um ponto da malha pode ser desenhado mais de uma vez (na emenda da pintura): "source" diz de
## que ponto cada um dos desenhados vem. Todos os outros vetores seguem os pontos desenhados.

@export var source: PackedInt32Array = PackedInt32Array()
@export var uv: PackedVector2Array = PackedVector2Array()
## Quatro números por ponto, como a Godot os quer.
@export var tangents: PackedFloat32Array = PackedFloat32Array()
## Quatro ossos (na ordem do AvatarMold.bone_names) e quatro pesos por ponto.
@export var bones: PackedInt32Array = PackedInt32Array()
@export var weights: PackedFloat32Array = PackedFloat32Array()
## Os triângulos, três pontos desenhados cada um.
@export var triangles: PackedInt32Array = PackedInt32Array()
## A versão LEVE, para longe: tamanho (m) do erro → os triângulos, com os mesmos pontos. Vai
## direto no "lods" do ArrayMesh.add_surface_from_arrays, e vale para todas as formas.
@export var lods: Dictionary[float, PackedInt32Array] = {}
## 1 = o ponto é do pescoço para cima: some na 1ª pessoa (a regra da galeria, 25.3).
@export var above_neck: PackedByteArray = PackedByteArray()
