extends SceneTree
## Gera profiles/avatar_gallery.tres (Fase 25.1) pela própria Godot.
##   bash tools/com_trava.sh <godot> --headless --path . -s res://tools/gerar_avatar_galeria.gd
## Personagem novo: o .glb na pasta dos personagens (tools/blender/avatar_vrm.py), uma linha em
## CHARACTERS (os campos são os do AvatarCharacter; "eyes" é a altura dos olhos com ele parado em
## pé), a ficha no LICENSE.txt da pasta, este script
## e, por fim, o retrato (tools/gerar_retratos.gd).

const FOLDER: String = "res://assets/models/avatar/personagens/"
const AVATARS_100: String = "CC0 1.0, da coleção 100Avatars"
## As formas do rosto têm o nome da expressão em todos os personagens (tools/blender/avatar_vrm.py).
const MOUTH: Dictionary = {"a": ["a"], "e": ["e"], "i": ["i"], "o": ["o"], "u": ["u"]}
const BLINK_AND_MOUTH: Dictionary = {"blink": ["blink"], "a": ["a"], "e": ["e"], "i": ["i"], "o": ["o"], "u": ["u"]}
## O QUE BALANÇA (25.19): as correntes de ossos que já estão no .glb. A mola, o atrito e o peso
## partiram do VRM de cada um e foram acertados olhando o corpo andar. (O Tigre vinha com peso, e o
## rabo caía entre as pernas: sem ele, fica a curva desenhada.)
const TIGER_TAIL: Array[Dictionary] = [{"bones": ["Tail_Root", "Tail01", "Tail02", "Tail03", "Tail04", "Tail05"], "stiffness": 1.0, "drag": 0.4, "gravity": 0.0, "tip": 0.2}]
const FOX_TAIL: Array[Dictionary] = [{"bones": ["Tail1", "Tail2", "Tail3", "Tail4", "Tail5", "Tail6"], "stiffness": 1.0, "drag": 0.4, "gravity": 0.0, "tip": 0.2}]
const DINO_TAIL: Array[Dictionary] = [{"bones": ["tail01", "tail02", "tail03", "tail04"], "stiffness": 1.0, "drag": 0.4, "gravity": 0.0}]
const YETI_TAIL: Array[Dictionary] = [{"bones": ["Tail01", "Tail02", "Tail03", "Tail04"], "stiffness": 1.0, "drag": 0.4, "gravity": 0.0, "tip": 0.1}]
const BUNNY_EARS: Array[Dictionary] = [
	{"bones": ["bn_L_ear_01", "bn_L_ear_02", "bn_L_ear_end"], "stiffness": 3.2, "drag": 0.709, "gravity": 0.0},
	{"bones": ["bn_R_ear_01", "bn_R_ear_02", "bn_R_ear_end"], "stiffness": 3.2, "drag": 0.709, "gravity": 0.0},
]
const KNIGHT_CAPE: Array[Dictionary] = [{"bones": ["joint1", "joint2"], "stiffness": 2.0, "drag": 0.4, "gravity": 0.0, "tip": 0.3}]
## O Clássico vem sempre primeiro. "model" e "portrait" sem "res://" são da pasta acima.
const CHARACTERS: Array[Dictionary] = [
	{"id": "human", "name": "Clássico", "model": "res://assets/quaternius/animated_human.glb", "height": 1.797, "eyes": 1.6,
			"portrait": "retratos/human.webp", "license": "CC0 1.0, de Quaternius"},
	{"id": "astronauta", "name": "Astronauta", "model": "astronauta.glb", "height": 1.7, "eyes": 1.31,
			"portrait": "retratos/astronauta.webp", "light": "astronauta_luz.png", "license": "CC0 1.0, da Stuffin3D"},
	{"id": "astronacho", "name": "Astro Nacho", "model": "astronacho.glb", "height": 1.75, "eyes": 1.55, "portrait": "retratos/astronacho.webp",
			"face": BLINK_AND_MOUTH, "license": AVATARS_100},
	{"id": "cooltiger", "name": "Tigre", "model": "cooltiger.glb", "height": 1.88, "eyes": 1.6, "portrait": "retratos/cooltiger.webp",
			"face": BLINK_AND_MOUTH, "sway": TIGER_TAIL, "license": AVATARS_100},
	{"id": "botbunny", "name": "Coelho Robô", "model": "botbunny.glb", "height": 1.72, "eyes": 1.4, "portrait": "retratos/botbunny.webp",
			"face": BLINK_AND_MOUTH, "sway": BUNNY_EARS, "license": AVATARS_100},
	{"id": "goodknight", "name": "Cavaleiro", "model": "goodknight.glb", "height": 1.90, "eyes": 1.74, "portrait": "retratos/goodknight.webp",
			"face": BLINK_AND_MOUTH, "sway": KNIGHT_CAPE, "license": AVATARS_100},
	{"id": "urbantv", "name": "Cabeça de TV", "model": "urbantv.glb", "height": 1.85, "eyes": 1.41, "portrait": "retratos/urbantv.webp",
			"face": MOUTH, "license": AVATARS_100},
	{"id": "mushroomfairy", "name": "Fada Cogumelo", "model": "mushroomfairy.glb", "height": 1.95, "eyes": 1.58, "portrait": "retratos/mushroomfairy.webp",
			"face": MOUTH, "license": AVATARS_100},
	{"id": "yetidude", "name": "Yeti", "model": "yetidude.glb", "height": 1.88, "eyes": 1.45, "portrait": "retratos/yetidude.webp",
			"face": BLINK_AND_MOUTH, "sway": YETI_TAIL, "license": AVATARS_100},
	{"id": "meganthefox", "name": "Raposa", "model": "meganthefox.glb", "height": 1.62, "eyes": 1.28, "portrait": "retratos/meganthefox.webp",
			"face": BLINK_AND_MOUTH, "sway": FOX_TAIL, "license": AVATARS_100},
	{"id": "cyberpal", "name": "Cyberpunk", "model": "cyberpal.glb", "height": 1.74, "eyes": 1.24, "portrait": "retratos/cyberpal.webp",
			"face": MOUTH, "license": AVATARS_100},
	{"id": "sportmecha", "name": "Robô Atleta", "model": "sportmecha.glb", "height": 1.92, "eyes": 1.67, "portrait": "retratos/sportmecha.webp",
			"face": BLINK_AND_MOUTH, "license": AVATARS_100},
	{"id": "ghostpumpking", "name": "Fantasma Abóbora", "model": "ghostpumpking.glb", "height": 1.78, "eyes": 1.5, "portrait": "retratos/ghostpumpking.webp",
			"face": BLINK_AND_MOUTH, "license": AVATARS_100},
	{"id": "cutesaurus", "name": "Dinossauro", "model": "cutesaurus.glb", "height": 1.55, "eyes": 1.33, "portrait": "retratos/cutesaurus.webp",
			"face": BLINK_AND_MOUTH, "sway": DINO_TAIL, "license": AVATARS_100},
	{"id": "chillpenguin", "name": "Pinguim", "model": "chillpenguin.glb", "height": 1.60, "eyes": 1.38, "portrait": "retratos/chillpenguin.webp",
			"face": MOUTH, "license": AVATARS_100},
	{"id": "avocado", "name": "Abacate", "model": "avocado.glb", "height": 1.80, "eyes": 1.02, "portrait": "retratos/avocado.webp",
			"face": BLINK_AND_MOUTH, "license": AVATARS_100},
	{"id": "skelly", "name": "Esqueleto", "model": "skelly.glb", "height": 1.72, "eyes": 1.53, "portrait": "retratos/skelly.webp",
			"face": MOUTH, "license": AVATARS_100},
]


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var gallery := AvatarGallery.new()
	for row in CHARACTERS:
		var character := AvatarCharacter.new()
		character.id = row["id"]
		character.display_name = row["name"]
		character.model = _path(row["model"])
		character.height = row["height"]
		character.eyes = row["eyes"]
		character.portrait = _path(row.get("portrait", ""))
		for expression: String in row.get("face", {}):
			character.face_shapes[expression] = PackedStringArray(row["face"][expression])
		character.voice_light = _path(row.get("light", ""))
		if row.has("sway"):
			character.springs = _springs(row["sway"])
		character.license = row["license"]
		gallery.characters.append(character)
	var error := ResourceSaver.save(gallery, AvatarGallery.PATH)
	print("Galeria gravada: %d personagens (erro %d)." % [gallery.characters.size(), error])
	quit(0 if error == OK else 1)


## As correntes no formato do hub (VrmReader._read_springs): um número por osso.
func _springs(rows: Array[Dictionary]) -> Dictionary:
	var chains: Array[Dictionary] = []
	for row in rows:
		var chain := {"bones": [] as Array[StringName], "stiffness": PackedFloat32Array(), "drag": PackedFloat32Array(),
				"gravity": PackedVector3Array(), "radius": PackedFloat32Array(), "colliders": PackedInt32Array(), "tip": row.get("tip", 0.0)}
		for bone: String in row["bones"]:
			chain.bones.append(StringName(bone))
			chain.stiffness.append(row["stiffness"])
			chain.drag.append(row["drag"])
			chain.gravity.append(Vector3.DOWN * float(row["gravity"]))
			chain.radius.append(0.0)
		chains.append(chain)
	return {"chains": chains, "colliders": [] as Array[Dictionary]}


func _path(file: String) -> String:
	return file if file.is_empty() or file.begins_with("res://") else FOLDER + file
