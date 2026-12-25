class_name AvatarRandom
extends RefCounted
## O SORTEIO da aba Montar (Fase 25.15): inventa uma pessoa inteira que combina.
##
## Tudo parte do ROSTO: a tabela FACES diz que peles, cabelos e cores de cabelo e de olhos ficam
## bem em cada um. A roupa sai de LOOKS: um conjunto, os calçados e as cores que vão com ele.
## As regras foram escolhidas olhando as pessoas; os números são posições nas cores prontas do
## catálogo (AvatarParts.palettes), e os nomes, o "id" das peças.
##
## Para dez sorteios darem dez pessoas diferentes, o rosto, o cabelo e o look são tirados como
## cartas de um baralho: uma carta só volta depois que as outras que serviam já saíram.

## rosto → as peles, as cores de cabelo, as cores de olhos, os cabelos e as sobrancelhas dele.
const FACES: Dictionary[String, Dictionary] = {
	"leo": {"skin": [0, 1], "hair_color": [1, 2, 3, 4, 5], "eyes": [1, 2, 3, 4], "hair": ["fringe", "messy", "slick"],
			"eyebrows": ["natural", "straight", "full"]},
	"kenji": {"skin": [0, 1], "hair_color": [0, 1], "eyes": [0], "hair": ["fringe", "messy", "slick", "ponytail"],
			"eyebrows": ["natural", "straight", "full"]},
	"tomas": {"skin": [3, 4, 5], "hair_color": [0], "eyes": [0], "hair": ["afro", "none", "slick"],
			"eyebrows": ["natural", "full", "bushy"]},
	"rui": {"skin": [0, 1, 2], "hair_color": [0, 1, 2], "eyes": [0, 1, 2], "hair": ["messy", "slick", "ponytail", "fringe"],
			"eyebrows": ["natural", "full", "bushy"]},
	"amir": {"skin": [1, 2, 3], "hair_color": [0, 1], "eyes": [0, 1], "hair": ["slick", "messy", "none"],
			"eyebrows": ["full", "bushy", "natural"]},
	"artur": {"skin": [0, 1, 2], "hair_color": [6, 7], "eyes": [0, 3, 4], "hair": ["slick", "messy", "none"],
			"eyebrows": ["natural", "full", "bushy"]},
	"nina": {"skin": [0, 1], "hair_color": [5, 2, 3, 4], "eyes": [1, 2, 3, 4], "hair": ["long", "ponytail", "bob", "side_sweep"],
			"eyebrows": ["arched", "soft", "natural"]},
	"mei": {"skin": [0, 1], "hair_color": [0, 1], "eyes": [0], "hair": ["long", "bob", "ponytail", "side_sweep"],
			"eyebrows": ["soft", "natural", "straight"]},
	"dandara": {"skin": [3, 4, 5], "hair_color": [0, 1], "eyes": [0], "hair": ["afro", "ponytail", "braid"],
			"eyebrows": ["arched", "natural", "soft"]},
	"helena": {"skin": [0, 1, 2], "hair_color": [2, 1, 3], "eyes": [1, 0, 2], "hair": ["long", "side_sweep", "braid", "bob"],
			"eyebrows": ["arched", "natural", "soft"]},
	"iara": {"skin": [2, 3], "hair_color": [0, 1], "eyes": [0, 1], "hair": ["braid", "long", "bob", "ponytail"],
			"eyebrows": ["arched", "natural", "soft"]},
	"rosa": {"skin": [1, 2, 3], "hair_color": [6, 7], "eyes": [0, 1, 4], "hair": ["ponytail", "bob", "long"],
			"eyebrows": ["soft", "natural", "light"]},
}
## As combinações: o conjunto, os calçados, os chapéus que vão com ele e os trios de cores (roupa,
## calçado, chapéu). "bodies" só quando não é para os dois, e "woman_shoes" são os calçados que o
## sorteio só dá a elas. Escolher à mão continua livre.
const LOOKS: Array[Dictionary] = [
	{"outfit": "jacket", "shoes": ["boots", "sneakers"], "hats": ["beanie", "cap"], "colors": [[2, 1, 5], [4, 1, 4], [6, 1, 3], [1, 0, 4]]},
	{"outfit": "tshirt", "shoes": ["sneakers", "runners"], "hats": ["cap", "beanie"], "colors": [[7, 4, 1], [0, 4, 0], [2, 4, 3], [1, 0, 4], [3, 3, 0]]},
	{"outfit": "striped_shirt", "shoes": ["derby", "boots"], "woman_shoes": ["flats"], "hats": ["fedora"],
			"colors": [[0, 1, 0], [1, 0, 4], [5, 0, 4], [6, 1, 5]]},
	{"outfit": "long_sleeve", "shoes": ["sneakers", "boots"], "woman_shoes": ["mary_janes"], "hats": ["beanie", "cap"],
			"colors": [[1, 4, 0], [2, 1, 5], [5, 4, 5], [3, 1, 0]]},
	{"outfit": "suit", "shoes": ["derby"], "hats": ["fedora"], "colors": [[6, 0, 4], [6, 1, 1]]},
	{"outfit": "overalls", "shoes": ["boots", "sneakers"], "hats": ["cap", "beanie"], "colors": [[0, 1, 1], [2, 1, 3], [6, 4, 1]]},
	{"outfit": "skirt", "shoes": ["mary_janes", "flats"], "hats": ["fedora"], "colors": [[6, 0, 1], [5, 0, 4], [7, 1, 5]], "bodies": ["woman"]},
	{"outfit": "shorts", "shoes": ["sneakers", "runners"], "hats": ["cap"], "colors": [[0, 4, 1], [1, 4, 0], [3, 3, 0], [2, 4, 5]], "bodies": ["woman"]},
]
## As formas de cada corpo; a que aparece mais de uma vez sai mais.
const SHAPES: Dictionary[String, Array] = {
	"man": ["average", "average", "slim", "strong", "strong", "heavy"],
	"woman": ["average", "average", "average", "slim", "slim", "heavy"],
}
## De quantos em quantos sorteios sai um chapéu, e quanto a altura e o rosto se afastam do meio.
const HAT_EVERY: int = 3
const HEIGHT_SPREAD: int = 11
const FACE_SPREAD: int = 5

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## tipo → as cartas que já saíram.
var _dealt: Dictionary[String, Array] = {}
var _count: int = 0


## "its_seed" repete os mesmos sorteios (nos testes); 0 = cada vez uns.
func _init(its_seed: int = 0) -> void:
	if its_seed == 0:
		_rng.randomize()
	else:
		_rng.seed = its_seed


## Uma pessoa nova. O acabamento e o jeito de andar ficam no zero: são de quem chama.
func person() -> AvatarSpec:
	_count += 1
	var catalogue := AvatarParts.shared()
	var spec := AvatarSpec.new()
	var face: String = _deal("face", FACES.keys())
	spec.body = body_of(face)
	var style := FACES[face]
	var looks := range(LOOKS.size()).filter(func(i: int) -> bool: return spec.body in LOOKS[i].get("bodies", AvatarSpec.BUILT_BODIES))
	var look := LOOKS[_deal("look", looks)]
	var colors: Array = _any(look["colors"])
	var shoes: Array = look["shoes"] + (look.get("woman_shoes", []) if spec.body == "woman" else [])
	var chosen := {"face": face, "shape": _any(SHAPES[spec.body]), "hair": _deal("hair", style["hair"]), "eyebrows": _any(style["eyebrows"]),
			"outfit": look["outfit"], "shoes": _any(shoes),
			"hat": _any(look["hats"]) if _count % HAT_EVERY == 0 else "none"}
	for kind: String in chosen:
		spec.set_part(kind, number_of(kind, chosen[kind]))
	spec.set_part("height", clampi(AvatarSpec.DEFAULT_HEIGHTS[spec.body] + _rng.randi_range(-HEIGHT_SPREAD, HEIGHT_SPREAD), 1, AvatarSpec.MAX_HEIGHT_PART))
	for control in AvatarSpec.CONTROLS:
		spec.set_part(control, AvatarSpec.MIDDLE_CONTROL_PART + _rng.randi_range(-FACE_SPREAD, FACE_SPREAD))
	var tones := {"skin": _any(style["skin"]), "eyes": _any(style["eyes"]), "hair": _any(style["hair_color"]),
			"outfit": colors[0], "shoes": colors[1], "hat": colors[2]}
	for zone: String in tones:
		spec.set_color(zone, catalogue.palettes[zone][tones[zone]])
	return spec


## Os trios de cores [roupa, calçado, chapéu] que vão com este conjunto (o número da peça).
static func colors_for(outfit: int) -> Array:
	var piece := AvatarParts.shared().find("outfit", outfit)
	for look in LOOKS:
		if piece != null and look["outfit"] == piece.id:
			return look["colors"]
	return []


## O maior número de trios de um conjunto.
static func most_colors() -> int:
	return LOOKS.map(func(look: Dictionary) -> int: return look["colors"].size()).max()


## De que corpo é este rosto.
static func body_of(face: String) -> String:
	for piece in AvatarParts.shared().pieces:
		if piece.kind == "face" and piece.id == face:
			return piece.bodies[0]
	return AvatarSpec.BUILT_BODIES[0]


## O número da peça com este nome (0 = não existe: a receita usa o padrão).
static func number_of(kind: String, id: String) -> int:
	for piece in AvatarParts.shared().pieces:
		if piece.kind == kind and piece.id == id:
			return piece.number
	return 0


func _any(options: Array) -> Variant:
	return options[_rng.randi_range(0, options.size() - 1)]


## Uma carta que ainda não saiu, entre as que servem. Se todas já saíram, elas voltam.
func _deal(deck: String, options: Array) -> Variant:
	var dealt: Array = _dealt.get_or_add(deck, [])
	var left := options.filter(func(card: Variant) -> bool: return not card in dealt)
	if left.is_empty():
		for card: Variant in options:
			dealt.erase(card)
		left = options
	var card: Variant = _any(left)
	dealt.append(card)
	return card
