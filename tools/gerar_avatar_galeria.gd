extends SceneTree
## Gera profiles/avatar_gallery.tres (Fase 25.1) pela própria Godot.
##   bash tools/com_trava.sh <godot> --headless --path . -s res://tools/gerar_avatar_galeria.gd
## Personagem novo: uma linha em CHARACTERS (os campos são os do AvatarCharacter), o .glb na
## pasta dos personagens e a ficha no LICENSE.txt dela.

const FOLDER: String = "res://assets/models/avatar/personagens/"
## O Clássico vem sempre primeiro. "model" e "portrait" sem "res://" são da pasta acima.
const CHARACTERS: Array[Dictionary] = [
	{"id": "human", "name": "Clássico", "model": "res://assets/quaternius/animated_human.glb", "height": 1.797,
			"license": "CC0 1.0, de Quaternius"},
	{"id": "astronauta", "name": "Astronauta", "model": "astronauta.glb", "height": 1.7,
			"license": "CC0 1.0, da Stuffin3D"},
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
		character.license = row["license"]
		gallery.characters.append(character)
	var error := ResourceSaver.save(gallery, AvatarGallery.PATH)
	print("Galeria gravada: %d personagens (erro %d)." % [gallery.characters.size(), error])
	quit(0 if error == OK else 1)


func _path(file: String) -> String:
	return file if file.is_empty() or file.begins_with("res://") else FOLDER + file
