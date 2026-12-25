class_name AvatarMold
extends Resource
## O MOLDE do avatar montado (Fase 25.13): o corpo de que tudo sai. Só ele tem forma; as peças se
## apoiam nele (AvatarPieceMesh). É só dado, feito por tools/gerar_avatar_pecas.gd.
##
## A forma de alguém é: points + "shape/<corpo>/<forma>" + "face/<rosto>" + os controles
## ("control/<controle>-" ou "+", vezes a força de 0 a 1). As formas vivas ("live/blink_left",
## "live/blink_right" e "live/a") viram formas de mistura do rosto.

## O homem médio, em T, com os pés no zero. Os primeiros "body_points" são a pele; os outros são
## apoios das peças, que ninguém desenha.
@export var points: PackedVector3Array = PackedVector3Array()
@export var body_points: int = 0
## Cada forma: que pontos ela move e quanto (m).
@export var morph_points: Dictionary[String, PackedInt32Array] = {}
@export var morph_moves: Dictionary[String, PackedVector3Array] = {}

## O esqueleto (SkeletonProfileHumanoid): os nomes, os pais (-1 = nenhum) e, por "<corpo>/<forma>",
## onde fica cada junta no descanso.
@export var bone_names: PackedStringArray = PackedStringArray()
@export var bone_parents: PackedInt32Array = PackedInt32Array()
@export var joints: Dictionary[String, PackedVector3Array] = {}
## A ordem dos "<corpo>/<forma>" nas escalas das peças.
@export var states: PackedStringArray = PackedStringArray()

## A pele, em duas partes: a cabeça (com a pintura do rosto) e o resto.
@export var head: AvatarDrawing
@export var body: AvatarDrawing
## O tampo do pescoço para a 1ª pessoa: triângulos em pontos do molde, num leque até um ponto fundo.
## A borda segue os ossos da pele (os do desenho dela) e o ponto fundo, o UpperChest. Sem a cabeça, o
## que é do Neck e do Head passa para o UpperChest em tudo: na pele, no tampo e na roupa.
@export var neck_cap: PackedInt32Array = PackedInt32Array()
