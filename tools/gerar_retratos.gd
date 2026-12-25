extends SceneTree
## Tira os RETRATOS da galeria (Fase 25.3): uma foto de meio corpo por personagem, no estúdio
## (AvatarStudio), fundo transparente, 256 x 320, em WebP. Rode COM JANELA:
##
##   bash tools/godot_da_bateria.sh --path . -s tools/gerar_retratos.gd [-- id,id... [pasta]]
##
## Sem a lista, tira de todos os do catálogo, no caminho que ele diz (portrait). Depois, importe
## o projeto de novo (--headless --import). Com uma pasta, as fotos saem lá (para comparar),
## e o projeto não é tocado.

## Como a Godot importa o retrato (só se ainda não houver .import): em WebP, sem mipmaps.
const IMPORT: String = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=1
compress/lossy_quality=0.9
detect_3d/compress_to=0
"""


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	if DisplayServer.get_name() == "headless":
		push_error("Os retratos precisam de janela (sem --headless).")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var only: PackedStringArray = args[0].split(",") if args.size() > 0 else PackedStringArray()
	var folder := args[1] if args.size() > 1 else ""
	var studio := AvatarStudio.new()
	root.add_child(studio)
	var failed := false
	for character in AvatarGallery.shared().characters:
		if character.portrait.is_empty() or not (only.is_empty() or character.id in only):
			continue
		var spec := AvatarSpec.new()
		spec.body = character.id
		var photo := await studio.photograph(spec)
		if photo == null:
			push_error("Sem retrato: " + character.id)
			failed = true
			continue
		var file := ProjectSettings.globalize_path(character.portrait)
		if not folder.is_empty():
			file = folder.path_join(character.portrait.get_file())
		DirAccess.make_dir_recursive_absolute(file.get_base_dir())
		failed = photo.save_webp(file, true, 0.92) != OK or failed
		if folder.is_empty() and not FileAccess.file_exists(file + ".import"):
			FileAccess.open(file + ".import", FileAccess.WRITE).store_string(IMPORT)
		print("Retrato: ", character.portrait)
	quit(1 if failed else 0)
