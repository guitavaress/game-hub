# A LISTA DO AVATAR MONTADO (Fase 25.13): as receitas dos corpos e dos rostos, e de que arquivo
# do MakeHuman sai cada peça. O número, o nome na tela e a licença de cada peça moram no
# catálogo (tools/gerar_avatar_pecas.gd), ligados a esta lista pelo id.

# --- Os corpos -----------------------------------------------------------------------------

BODIES = ("man", "woman")
SHAPES = ("slim", "average", "strong", "heavy")
GENDER = {"man": 1.0, "woman": 0.0}
HEIGHT = {"man": 1.80, "woman": 1.68}
# (músculo, peso) no MakeHuman.
SHAPE_MACROS = {
    "man": {"slim": (0.35, 0.05), "average": (0.55, 0.5), "strong": (1.0, 0.55), "heavy": (0.4, 1.0)},
    "woman": {"slim": (0.35, 0.05), "average": (0.5, 0.45), "strong": (1.0, 0.5), "heavy": (0.4, 1.0)},
}
# Quanto passar do alvo do MakeHuman: no limite dele, o forte e o pesado mal se distinguem do médio.
SHAPE_POWER = {"slim": 1.15, "average": 1.0, "strong": 2.1, "heavy": 1.6}
# Quanto (m) os tornozelos ficam um do outro no descanso (avatar_montar_molde.rest_turns). Parado,
# o clipe os abre mais uns 20 cm: o corpo médio para na largura do Clássico, e o pesado um pouco mais.
ANKLE_GAP = {
    "man": {"slim": 0.105, "average": 0.105, "strong": 0.120, "heavy": 0.145},
    "woman": {"slim": 0.125, "average": 0.125, "strong": 0.135, "heavy": 0.155},
}

# --- Os rostos -----------------------------------------------------------------------------

_U = "expression/units/caucasian/"
# O ROSTO DE DESCANSO, igual em todos: um sorriso muito leve e o olhar relaxado.
REST_FACE = [
    ("mouth/mouth-angles-up", 0.45), (_U + "mouth-corner-puller", 0.16),
    (_U + "eyebrows-left-inner-up", 0.30), (_U + "eyebrows-right-inner-up", 0.30),
    (_U + "eyebrows-left-extern-up", 0.12), (_U + "eyebrows-right-extern-up", 0.12),
    ("eyes/?-eye-scale-incr", 0.12),
    # a boca do MakeHuman para com uma fresta de 1 mm, e o dente aparecia nela como um fio branco
    (_U + "mouth-open", -0.075),
]
# Um rosto = (id, idade, origem, traços, a pintura). Vale do pescoço para cima.
FACES = {
    "man": [
        ("leo", 0.5, {"caucasian": 1.0}, [("chin/chin-bones-incr", 0.35), ("chin/chin-prominent-incr", 0.25), ("head/head-rectangular", 0.25), ("nose/nose-scale-vert-decr", 0.15)], "young_caucasian_male"),
        ("kenji", 0.5, {"asian": 1.0}, [("head/head-oval", 0.45), ("cheek/?-cheek-bones-incr", 0.3), ("nose/nose-scale-horiz-decr", 0.2), ("eyes/?-eye-height2-incr", 0.25)], "young_asian_male"),
        ("tomas", 0.5, {"african": 1.0}, [("head/head-square", 0.3), ("mouth/mouth-scale-horiz-incr", 0.15), ("chin/chin-width-incr", 0.3), ("nose/nose-scale-horiz-decr", 0.2)], "young_african_male"),
        ("rui", 0.72, {"caucasian": 0.7, "african": 0.3}, [("nose/nose-hump-incr", 0.55), ("nose/nose-scale-depth-incr", 0.35), ("chin/chin-cleft-incr", 0.5), ("head/head-diamond", 0.3)], "middleage_caucasian_male"),
        ("amir", 0.55, {"caucasian": 0.45, "african": 0.25, "asian": 0.3}, [("nose/nose-curve-convex", 0.35), ("nose/nose-scale-vert-incr", 0.25), ("head/head-triangular", 0.3), ("chin/chin-height-incr", 0.3), ("eyes/?-eye-scale-incr", 0.15)], "young_caucasian_male2"),
        ("artur", 0.97, {"caucasian": 0.8, "asian": 0.2}, [("head/head-round", 0.4), ("cheek/?-cheek-volume-incr", 0.3), ("nose/nose-volume-incr", 0.35)], "old_caucasian_male"),
    ],
    "woman": [
        ("nina", 0.5, {"caucasian": 1.0}, [("head/head-oval", 0.35), ("nose/nose-point-up", 0.3), ("mouth/mouth-lowerlip-volume-incr", 0.3), ("chin/chin-triangle", 0.25)], "young_caucasian_female"),
        ("mei", 0.5, {"asian": 1.0}, [("head/head-round", 0.35), ("nose/nose-scale-horiz-decr", 0.15), ("mouth/mouth-scale-horiz-decr", 0.15), ("eyes/?-eye-height2-incr", 0.3)], "young_asian_female"),
        ("dandara", 0.5, {"african": 1.0}, [("head/head-oval", 0.4), ("cheek/?-cheek-bones-incr", 0.45), ("nose/nose-scale-horiz-decr", 0.3), ("eyes/?-eye-scale-incr", 0.15)], "young_african_female"),
        ("helena", 0.72, {"caucasian": 0.75, "african": 0.25}, [("nose/nose-hump-incr", 0.3), ("head/head-rectangular", 0.3), ("chin/chin-prominent-incr", 0.3)], "middleage_caucasian_female"),
        ("iara", 0.52, {"asian": 0.45, "african": 0.3, "caucasian": 0.25}, [("head/head-diamond", 0.4), ("mouth/mouth-scale-horiz-incr", 0.2), ("mouth/mouth-upperlip-volume-incr", 0.3), ("cheek/?-cheek-volume-incr", 0.25)], "young_caucasian_female2"),
        ("rosa", 0.97, {"caucasian": 0.5, "african": 0.5}, [("head/head-round", 0.45), ("cheek/?-cheek-volume-incr", 0.35), ("nose/nose-volume-incr", 0.25)], "old_asian_female"),
    ],
}
# Os seis controles: (até o mínimo, até o máximo).
CONTROLS = {
    "eyes": ([("eyes/?-eye-scale-decr", 0.75), ("eyes/?-eye-height2-decr", 0.35)], [("eyes/?-eye-scale-incr", 0.75), ("eyes/?-eye-height2-incr", 0.35)]),
    "nose": ([("nose/nose-scale-horiz-decr", 0.6), ("nose/nose-volume-decr", 0.5), ("nose/nose-scale-depth-decr", 0.3)], [("nose/nose-scale-horiz-incr", 0.6), ("nose/nose-volume-incr", 0.6), ("nose/nose-scale-depth-incr", 0.4)]),
    "mouth": ([("mouth/mouth-scale-horiz-decr", 0.6), ("mouth/mouth-lowerlip-volume-decr", 0.4), ("mouth/mouth-upperlip-volume-decr", 0.4)], [("mouth/mouth-scale-horiz-incr", 0.55), ("mouth/mouth-lowerlip-volume-incr", 0.6), ("mouth/mouth-upperlip-volume-incr", 0.6)]),
    "chin": ([("chin/chin-height-decr", 0.6), ("chin/chin-prominent-decr", 0.6)], [("chin/chin-height-incr", 0.6), ("chin/chin-prominent-incr", 0.7)]),
    "jaw": ([("chin/chin-bones-decr", 0.8), ("chin/chin-width-decr", 0.6), ("head/head-invertedtriangular", 0.3)], [("chin/chin-bones-incr", 0.8), ("chin/chin-width-incr", 0.5), ("head/head-square", 0.35)]),
    "cheeks": ([("cheek/?-cheek-volume-decr", 0.8), ("cheek/?-cheek-inner-decr", 0.5)], [("cheek/?-cheek-volume-incr", 0.9), ("cheek/?-cheek-inner-incr", 0.5), ("head/head-fat-incr", 0.3)]),
}
# As formas VIVAS do rosto. O AvatarFace leva a boca até 60% (MOUTH_MAX): é ali que ela tem de
# estar aberta no ponto certo.
LIVE_SHAPES = {
    "blink_left": [(_U + "eye-left-closure", 1.0)],
    "blink_right": [(_U + "eye-right-closure", 1.0)],
    "a": [(_U + "mouth-open", 0.62)],
}
# O alvo da boca quase não leva os dentes de baixo nem a língua, e ela virava uma careta: quanto
# (m) cada um anda a mais com a boca toda aberta.
MOUTH_INSIDE = {"helper-lower-teeth": (0, -0.0020, -0.0013), "helper-tongue": (0, -0.0128, -0.0067), "helper-upper-teeth": (0, -0.0060, 0.0007)}

# --- As peças ------------------------------------------------------------------------------

# id → (pasta do pacote, nome lá, corpo em que foi desenhada, pontos das partes que NÃO recebem a cor)
OUTFITS = {
    "jacket": ("clothes", "male_casualsuit05", "man", (886,)),
    "tshirt": ("clothes", "male_casualsuit06", "man", (886,)),
    "striped_shirt": ("clothes", "male_casualsuit03", "man", (886,)),
    "long_sleeve": ("clothes", "male_casualsuit02", "man", (886,)),
    "suit": ("clothes", "male_elegantsuit01", "man", ()),
    "overalls": ("clothes", "male_worksuit01", "man", (1115,)),
    "skirt": ("clothes", "female_elegantsuit01", "woman", ()),
    "shorts": ("clothes", "female_casualsuit02", "woman", (1320, 245)),
}
# Os que cobrem o tornozelo: a meia do calçado que ficaria dentro da calça nem é desenhada.
LONG_LEGS = ("jacket", "tshirt", "striped_shirt", "long_sleeve", "suit", "overalls")
SHOES = {
    "sneakers": ("clothes", "shoes05", "man", ()),
    "runners": ("clothes", "shoes06", "man", ()),
    "derby": ("clothes", "shoes03", "man", ()),
    "boots": ("clothes", "toigo_ankle_boots_male", "man", ()),
    "flats": ("clothes", "toigo_ballet_flats", "man", ()),
    "mary_janes": ("clothes", "toigo_mj_cloth_shoes", "man", ()),
}
HAIR = {
    "messy": ("hair", "short01", "man", ()),
    "fringe": ("hair", "short02", "man", ()),
    "side_sweep": ("hair", "short03", "man", ()),
    "slick": ("hair", "short04", "man", ()),
    "afro": ("hair", "afro01", "man", ()),
    "bob": ("hair", "bob02", "man", ()),
    "long": ("hair", "long01", "man", ()),
    "ponytail": ("hair", "ponytail01", "man", ()),
    "braid": ("hair", "braid01", "man", ()),
}
HATS = {"fedora": ("clothes", "fedora01", "man", ())}      # o boné e o gorro são nossos (avatar_montar_chapeus.py)
EYEBROWS = {
    "natural": ("eyebrows", "eyebrow001", "man", ()),
    "arched": ("eyebrows", "eyebrow002", "man", ()),
    "straight": ("eyebrows", "eyebrow005", "man", ()),
    "thin": ("eyebrows", "eyebrow006", "man", ()),
    "full": ("eyebrows", "eyebrow008", "man", ()),
    "bushy": ("eyebrows", "eyebrow009", "man", ()),
    "light": ("eyebrows", "eyebrow010", "man", ()),
    "soft": ("eyebrows", "eyebrow012", "man", ()),
}
# As de todo rosto, que ninguém escolhe.
FACE_PARTS = {
    "eyes": ("eyes", "high-poly", "man", ()),
    "teeth": ("teeth", "teeth_base", "man", ()),
    "tongue": ("tongue", "tongue01", "man", ()),
    "lashes": ("eyelashes", "eyelashes01", "man", ()),
}
# Onde os fios moram na imagem das sobrancelhas (x0, y0, x1, y1): a pintura e a malha usam o mesmo.
BROW_CROP = (0.0, 0.25, 1.0, 1.0)
KINDS = {"outfit": OUTFITS, "shoes": SHOES, "hair": HAIR, "hat": HATS, "eyebrows": EYEBROWS, "face_part": FACE_PARTS}
