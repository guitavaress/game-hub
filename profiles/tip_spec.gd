class_name TipSpec
extends Resource
## Uma PONTA do centro (Fase 28): uma das cinco direções da estrela, como dado. Um .tres
## por ponta em profiles/tips/, gerado por tools/gerar_pontas.gd, e a lista delas no
## WorldProfile ("tips"), no sentido do relógio a partir do norte.
##
## Ninguém pergunta por uma ponta pelo nome: o código percorre a lista. Onde o arco, o
## portão e a rua dela ficam é conta do CenterPlan (worlds/city/center/center_plan.gd).

## Identificador: minúsculas, sem espaços nem acentos (ex.: "galpoes").
@export var id: String = ""
## O nome do lugar, na placa do arco e no mapa (ex.: "Galpões").
@export var display_name: String = ""
## Para onde a ponta vai: graus a partir do norte, no sentido do relógio (72 = quase leste).
@export_range(0.0, 360.0) var heading: float = 0.0
## As categorias de jogo (DistrictProfile.id) que moram nesta ponta, ou esperam nela pelo
## lugar que vai trocá-las. Cada categoria está em uma ponta só.
@export var categories: Array[String] = []
## A peça do arco no CenterKit (assets/models/center/<arch>.glb). O material e a coroa
## moram na peça.
@export var arch: StringName = &""
