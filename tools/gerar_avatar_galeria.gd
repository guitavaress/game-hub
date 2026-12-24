extends SceneTree
## Gera profiles/avatar_gallery.tres (Fase 25.1) pela própria Godot.
##   bash tools/com_trava.sh <godot> --headless --path . -s res://tools/gerar_avatar_galeria.gd
## Personagem novo: o .glb na pasta dos personagens (tools/blender/avatar_vrm.py), uma linha em
## CHARACTERS (os campos são os do AvatarCharacter), a ficha no LICENSE.txt da pasta, este script
## e, por fim, o retrato (tools/gerar_retratos.gd).

const FOLDER: String = "res://assets/models/avatar/personagens/"
const AVATARS_100: String = "CC0 1.0, da coleção 100Avatars"
## As formas do rosto têm o nome da expressão em todos os personagens (tools/blender/avatar_vrm.py).
const MOUTH: Dictionary = {"a": ["a"], "e": ["e"], "i": ["i"], "o": ["o"], "u": ["u"]}
const BLINK_AND_MOUTH: Dictionary = {"blink": ["blink"], "a": ["a"], "e": ["e"], "i": ["i"], "o": ["o"], "u": ["u"]}
## O Clássico vem sempre primeiro. "model" e "portrait" sem "res://" são da pasta acima.
const CHARACTERS: Array[Dictionary] = [
	{"id": "human", "name": "Clássico", "model": "res://assets/quaternius/animated_human.glb", "height": 1.797,
			"portrait": "retratos/human.webp", "license": "CC0 1.0, de Quaternius"},
	{"id": "astronauta", "name": "Astronauta", "model": "astronauta.glb", "height": 1.7,
			"portrait": "retratos/astronauta.webp", "light": "astronauta_luz.png", "license": "CC0 1.0, da Stuffin3D"},
	{"id": "astronacho", "name": "Astro Nacho", "model": "astronacho.glb", "height": 1.75, "portrait": "retratos/astronacho.webp",
			"face": BLINK_AND_MOUTH, "license": AVATARS_100},
	{"id": "cooltiger", "name": "Tigre", "model": "cooltiger.glb", "height": 1.88, "portrait": "retratos/cooltiger.webp",
			"face": BLINK_AND_MOUTH, "license": AVATARS_100},
	{"id": "botbunny", "name": "Coelho Robô", "model": "botbunny.glb", "height": 1.72, "portrait": "retratos/botbunny.webp",
			"face": BLINK_AND_MOUTH, "license": AVATARS_100},
	{"id": "goodknight", "name": "Cavaleiro", "model": "goodknight.glb", "height": 1.90, "portrait": "retratos/goodknight.webp",
			"face": BLINK_AND_MOUTH, "license": AVATARS_100},
	{"id": "urbantv", "name": "Cabeça de TV", "model": "urbantv.glb", "height": 1.85, "portrait": "retratos/urbantv.webp",
			"face": MOUTH, "license": AVATARS_100},
	{"id": "mushroomfairy", "name": "Fada Cogumelo", "model": "mushroomfairy.glb", "height": 1.95, "portrait": "retratos/mushroomfairy.webp",
			"face": MOUTH, "license": AVATARS_100},
	{"id": "yetidude", "name": "Yeti", "model": "yetidude.glb", "height": 1.88, "portrait": "retratos/yetidude.webp",
			"face": BLINK_AND_MOUTH, "license": AVATARS_100},
	{"id": "meganthefox", "name": "Raposa", "model": "meganthefox.glb", "height": 1.62, "portrait": "retratos/meganthefox.webp",
			"face": BLINK_AND_MOUTH, "license": AVATARS_100},
	{"id": "cyberpal", "name": "Cyberpunk", "model": "cyberpal.glb", "height": 1.74, "portrait": "retratos/cyberpal.webp",
			"face": MOUTH, "license": AVATARS_100},
	{"id": "sportmecha", "name": "Robô Atleta", "model": "sportmecha.glb", "height": 1.92, "portrait": "retratos/sportmecha.webp",
			"face": BLINK_AND_MOUTH, "license": AVATARS_100},
	{"id": "ghostpumpking", "name": "Fantasma Abóbora", "model": "ghostpumpking.glb", "height": 1.78, "portrait": "retratos/ghostpumpking.webp",
			"face": BLINK_AND_MOUTH, "license": AVATARS_100},
	{"id": "cutesaurus", "name": "Dinossauro", "model": "cutesaurus.glb", "height": 1.55, "portrait": "retratos/cutesaurus.webp",
			"face": BLINK_AND_MOUTH, "license": AVATARS_100},
	{"id": "chillpenguin", "name": "Pinguim", "model": "chillpenguin.glb", "height": 1.60, "portrait": "retratos/chillpenguin.webp",
			"face": MOUTH, "license": AVATARS_100},
	{"id": "avocado", "name": "Abacate", "model": "avocado.glb", "height": 1.80, "portrait": "retratos/avocado.webp",
			"face": BLINK_AND_MOUTH, "license": AVATARS_100},
	{"id": "skelly", "name": "Esqueleto", "model": "skelly.glb", "height": 1.72, "portrait": "retratos/skelly.webp",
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
		character.portrait = _path(row.get("portrait", ""))
		for expression: String in row.get("face", {}):
			character.face_shapes[expression] = PackedStringArray(row["face"][expression])
		character.voice_light = _path(row.get("light", ""))
		character.license = row["license"]
		gallery.characters.append(character)
	var error := ResourceSaver.save(gallery, AvatarGallery.PATH)
	print("Galeria gravada: %d personagens (erro %d)." % [gallery.characters.size(), error])
	quit(0 if error == OK else 1)


func _path(file: String) -> String:
	return file if file.is_empty() or file.begins_with("res://") else FOLDER + file
