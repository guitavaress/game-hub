class_name AvatarSpec
extends Resource
## A RECEITA de um avatar (Fase 13.6; o formato 2 é da 25.1): qual corpo, as cores, o
## acabamento, o jeito de andar e, no avatar montado, as peças. Vale para você e para os
## amigos, e o dicionário do to_dict() é o que vai para a rede:
##   {"version": 2, "body": "human", "colors": {"skin": "#c68e64", ...},
##    "finish": 0, "walk": 0, "parts": PackedByteArray()}
##
## Um número daqui (acabamento, andar, peça) é contrato de rede e de dado salvo: não muda
## nunca de significado, e número novo só no fim.
##
## Quem desenha é o AvatarBody (components/avatar/). Quem sabe qual receita é de quem é o
## autoload Avatars.

## Versão do formato do dicionário. A 1 (até a Fase 24) só tinha o Clássico e as 5 cores.
const FORMAT_VERSION: int = 2
## O corpo de sempre, e o de quem escreveu um corpo que não existe.
const CLASSIC: String = "human"
## Os corpos do avatar montado: só eles têm "parts".
const BUILT_BODIES: Array[String] = ["man", "woman"]
## As 5 partes com cor do Clássico, na ordem das faixas do UV do modelo (confirmadas por
## captura na 13.6): pele (rosto, braços, mãos e pés), olhos (com as
## sobrancelhas), cabelo, camiseta e calça. O modelo não tem sapatos: os pés
## são da pele.
const ZONES: Array[String] = ["skin", "eyes", "hair", "shirt", "pants"]
## Todas as cores da receita: as do Clássico e as do avatar montado.
const COLORS: Array[String] = ["skin", "eyes", "hair", "shirt", "pants", "outfit", "shoes", "hat"]
## Nome de cada parte para mostrar.
const ZONE_NAMES: Dictionary[String, String] = {
	"skin": "Pele", "eyes": "Olhos", "hair": "Cabelo", "shirt": "Camiseta", "pants": "Calça",
}
## Cor de quem não escolheu (ou escreveu uma cor inválida).
const DEFAULT_COLORS: Dictionary[String, Color] = {
	"skin": Color("c68e64"), "eyes": Color("2b1d14"), "hair": Color("3b2a20"),
	"shirt": Color("4a7bd0"), "pants": Color("2f3b52"),
	"outfit": Color("4a7bd0"), "shoes": Color("2b2b30"), "hat": Color("2f3b52"),
}
## O maior acabamento (0 = nenhum), o maior jeito de andar (0 = o normal) e quantas peças cabem.
const MAX_FINISH: int = 4
const MAX_WALK: int = 3
const MAX_PARTS: int = 16

@export var body: String = CLASSIC
@export var skin_color: Color = DEFAULT_COLORS["skin"]
@export var eyes_color: Color = DEFAULT_COLORS["eyes"]
@export var hair_color: Color = DEFAULT_COLORS["hair"]
@export var shirt_color: Color = DEFAULT_COLORS["shirt"]
@export var pants_color: Color = DEFAULT_COLORS["pants"]
@export var outfit_color: Color = DEFAULT_COLORS["outfit"]
@export var shoes_color: Color = DEFAULT_COLORS["shoes"]
@export var hat_color: Color = DEFAULT_COLORS["hat"]
@export var finish: int = 0
@export var walk: int = 0
@export var parts: PackedByteArray = PackedByteArray()


func get_color(zone: String) -> Color:
	if not zone in COLORS:
		return Color.WHITE
	return get(zone + "_color")


func set_color(zone: String, color: Color) -> void:
	if zone in COLORS:
		set(zone + "_color", color)


## O dicionário que vai para a rede (cores em "#rrggbb").
func to_dict() -> Dictionary:
	var colors := {}
	for zone in COLORS:
		colors[zone] = "#" + get_color(zone).to_html(false)
	return {"version": FORMAT_VERSION, "body": body, "colors": colors, "finish": finish, "walk": walk, "parts": parts}


## Lê o dicionário sem confiar nele (pode vir da rede, de um JSON ou de um config.cfg
## editado à mão). Cada campo estranho, sozinho, vira o padrão; chaves a mais são ignoradas.
## Da versão 1 (ou sem versão) só valem as cores: ela é sempre o Clássico.
## As "parts" vêm em bytes ou, de um arquivo de texto, em hexadecimal.
static func from_dict(data: Dictionary) -> AvatarSpec:
	var spec := AvatarSpec.new()
	var colors: Variant = data.get("colors", {})
	if colors is Dictionary:
		for zone in COLORS:
			var html := str(colors.get(zone, "")).strip_edges()
			if Color.html_is_valid(html):
				spec.set_color(zone, Color.html(html))
	if _number(data.get("version"), 1000) < 2:
		return spec
	var wanted_body := str(data.get("body", "")).strip_edges().to_lower()
	if is_known_body(wanted_body):
		spec.body = wanted_body
	spec.finish = _number(data.get("finish"), MAX_FINISH)
	spec.walk = _number(data.get("walk"), MAX_WALK)
	if spec.body in BUILT_BODIES:
		spec.parts = _bytes(data.get("parts"))
	return spec


## O Clássico, um personagem da galeria ou um corpo do avatar montado.
static func is_known_body(id: String) -> bool:
	return id == CLASSIC or id in BUILT_BODIES or AvatarGallery.shared().find(id) != null


## Um número inteiro de 0 a "most", ou 0 (o JSON traz os inteiros como 2.0).
static func _number(value: Variant, most: int) -> int:
	if not (value is int or value is float) or value != floorf(value) or value < 0 or value > most:
		return 0
	return int(value)


static func _bytes(value: Variant) -> PackedByteArray:
	if value is String:
		var text: String = value
		for character in text:
			if not character in "0123456789abcdefABCDEF":
				return PackedByteArray()
		value = text.hex_decode() if text.length() % 2 == 0 else PackedByteArray()
	return value if value is PackedByteArray and value.size() <= MAX_PARTS else PackedByteArray()
