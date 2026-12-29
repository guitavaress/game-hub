class_name PlaceSpec
extends Resource
## O LUGAR PRÓPRIO de um bairro que mora fora da grade de ruas (Fase 26), como
## dado: a faixa entre a mureta e a montanha, com um caminho em curva, as casas
## e um castelo no fim. Fica no campo "place" do DistrictProfile; vazio quer
## dizer que o bairro mora na grade, como os outros.
##
## Quem transforma isto em posições é o VillagePlan (worlds/city/village/).

## Quanto o lugar avança para fora da mureta, até o pé da montanha (m).
@export var depth: float = 182.0
## As curvas do caminho, do portão ao castelo. Em cada uma, x é a parte do
## caminho em linha reta (0 = no portão, 1 = na frente do castelo; em ordem
## crescente) e y é o desvio para o lado (m; positivo = leste). Vazio = reto.
@export var path_bends: PackedVector2Array = PackedVector2Array([
		Vector2(0.24, 10.0), Vector2(0.5, -11.0), Vector2(0.76, 8.0)])
## Quantas casas ficam na beira do caminho, metade de cada lado.
@export var house_count: int = 24
## A luz que fica na porta das casas. Por enquanto só existe "lampiao".
@export var lantern: String = "lampiao"

@export_group("Quem passeia aqui")
## Os bancos de dois lugares na beira do caminho, um por trecho dele, perto de um lampião.
@export var bench_count: int = 6
## Os lugares de onde se olha o castelo.
@export var view_count: int = 4
## Os cantos em que dois amigos conversam.
@export var pair_count: int = 4
## Os lugares para uma pessoa ficar em pé, além dos dois da lareira do castelo.
@export var stand_count: int = 26

@export_group("A montanha atrás do lugar")
## Do fim do lugar até onde a montanha acaba (m). Ela recua junto quando a cidade
## cresce, em vez de sumir: o raio do TerrainSpec vale para quem mora na grade.
@export var mountain_room: float = 215.0
## Quanto a montanha se abre para cada lado do norte (graus).
@export_range(20.0, 80.0) var mountain_spread_degrees: float = 54.5
