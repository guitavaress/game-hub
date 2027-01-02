class_name WorldProfile
extends Resource
## Um MUNDO: a lista dos bairros, em ordem (Fase 7). Hoje existe um só, a
## cidade (profiles/world_profile.tres); no futuro, um bioma pode ser outro.
##
## A ordem da lista é a ordem dos bairros na cidade: o primeiro fica mais
## perto da praça. Para acrescentar um bairro, arraste o .tres dele para a
## lista "Districts" no inspetor.

## Nome para mostrar (ex.: "Cidade").
@export var display_name: String = ""
## Os bairros, em ordem.
@export var districts: Array[DistrictProfile] = []
## As pontas do centro (Fase 28), no sentido do relógio a partir do norte.
@export var tips: Array[TipSpec] = []
## O fundo do mundo: um som de loop, sem posição, que toca em qualquer lugar
## (canal "Ambiente"). Em casa ele fica abafado, como o resto do canal.
## Só o "loop" faz sentido aqui; a distância e o tamanho são ignorados.
@export var ambience_bed: AmbienceSpec
## O tom de cor do mundo (Fase 22.3): um LUT, a tabela que troca cada cor da
## imagem por outra (aqui, sombra um pouco fria, luz um pouco quente e uma
## curva em S leve). É o assets/generated/lut_cidade.png, feito por
## tools/gerar_lut.gd e importado como Texture3D (33 x 33 x 33). A cidade o
## liga só na Alta e na Média (GraphicsQuality.cinema_light); vazio = sem tom.
@export var color_lut: Texture3D


## A ponta onde os jogos desta categoria moram (null = nenhuma).
func tip_of(category: String) -> TipSpec:
	for tip: TipSpec in tips:
		if category in tip.categories:
			return tip
	return null


## O lugar próprio desta ponta: o "place" de um dos bairros dela (null = os bairros dela
## ainda moram em quarteirões).
func place_of(tip: TipSpec) -> PlaceSpec:
	for district: DistrictProfile in districts:
		if district != null and district.place != null and district.id in tip.categories:
			return district.place
	return null
