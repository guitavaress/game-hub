extends SceneTree
## Tira as MINIATURAS da aba Montar (Fase 25.15): uma foto pequena por peça do catálogo
## (AvatarParts), no estúdio dos retratos (AvatarStudio), com a câmera dele apontada para o que a
## peça mostra. Fundo transparente, em WebP. Rode COM JANELA:
##
##   bash tools/godot_da_bateria.sh --path . -s tools/gerar_miniaturas_montar.gd [-- tipo,tipo... [pasta]]
##
## Sem a lista, tira de todos os tipos, no caminho que a aba lê (AvatarTabBuild.thumb_path).
## Depois, importe o projeto de novo (--headless --import). Com uma pasta, as fotos saem lá (para
## olhar), e o projeto não é tocado. Peça nova ou mudada no catálogo pede uma rodada destas.

## Como a Godot importa a miniatura (só se ainda não houver .import): em WebP, sem mipmaps.
const IMPORT: String = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=1
compress/lossy_quality=0.85
detect_3d/compress_to=0
"""
## tipo → o ponto (m) para onde a câmera olha, quanto (m) de altura cabe na foto, o tamanho dela
## pronta (px), quanto a câmera dá a volta (graus) e quanto (m) sobe acima do ponto. A foto do
## estúdio tem 4 x 5: se o tamanho pronto é mais largo que isso, vale o meio dela. A cabeça do
## parado olha um pouco para baixo, e a câmera do rosto desce para o ver de frente.
const FRAMES: Dictionary[String, Dictionary] = {
	"shape": {"at": Vector3(0.0, 0.94, 0.0), "tall": 2.0, "size": Vector2i(108, 240), "turn": 0.0, "rise": 0.0},
	"face": {"at": Vector3(0.02, 1.66, 0.14), "tall": 0.4, "size": Vector2i(208, 224), "turn": 2.0, "rise": -0.5},
	"hair": {"at": Vector3(0.0, 1.61, 0.1), "tall": 0.5, "size": Vector2i(144, 160), "turn": -24.0, "rise": 0.0},
	"eyebrows": {"at": Vector3(0.005, 1.598, 0.2), "tall": 0.2, "size": Vector2i(120, 72), "turn": 12.0, "rise": -1.0},
	"outfit": {"at": Vector3(0.0, 0.93, 0.0), "tall": 1.3, "size": Vector2i(144, 164), "turn": 0.0, "rise": 0.0},
	"shoes": {"at": Vector3(0.235, 0.06, 0.19), "tall": 0.44, "size": Vector2i(136, 88), "turn": 62.0, "rise": 2.0},
	"hat": {"at": Vector3(0.0, 1.73, 0.14), "tall": 0.46, "size": Vector2i(144, 100), "turn": -10.0, "rise": 0.0},
}
## A mesma altura (1,80 m) em todas as fotos: a câmera é uma só por tipo.
const HEIGHT_PART: int = 26
## A cor dos chapéus que não têm uma de fábrica (a posição nas cores prontas).
const HAT_TONES: Dictionary[String, int] = {"cap": 1, "beanie": 3}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	if DisplayServer.get_name() == "headless":
		push_error("As miniaturas precisam de janela (sem --headless).")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var only: PackedStringArray = args[0].split(",") if args.size() > 0 else PackedStringArray(FRAMES.keys())
	var folder := args[1] if args.size() > 1 else ""
	var studio := AvatarStudio.new()
	root.add_child(studio)
	var camera := studio.find_children("*", "Camera3D", true, false)[0] as Camera3D
	# Aberto só agora: a aba usa autoloads, que ainda não existem quando este script é lido.
	var tab: GDScript = load("res://ui/avatar_tab_build.gd")
	var failed := false
	var bytes := 0
	for piece in AvatarParts.shared().pieces:
		if not piece.kind in only:
			continue
		var frame := FRAMES[piece.kind]
		_aim(camera, frame)
		var made := {}
		for body in piece.bodies:
			var path: String = tab.thumb_path(piece, body)
			if made.has(path):
				continue
			made[path] = true
			var photo := await studio.photograph(_model_of(piece, body))
			if photo == null:
				push_error("Sem miniatura: " + path)
				failed = true
				continue
			var file := ProjectSettings.globalize_path(path)
			if not folder.is_empty():
				file = folder.path_join(path.get_file())
			DirAccess.make_dir_recursive_absolute(file.get_base_dir())
			failed = _cropped(photo, frame["size"]).save_webp(file, true, 0.88) != OK or failed
			bytes += FileAccess.get_file_as_bytes(file).size()
			if folder.is_empty() and not FileAccess.file_exists(file + ".import"):
				FileAccess.open(file + ".import", FileAccess.WRITE).store_string(IMPORT)
			print("Miniatura: ", path.get_file())
	print("Total: %.0f KB" % (bytes / 1024.0))
	quit(1 if failed else 0)


## Aponta a câmera do estúdio para o que esta foto mostra.
func _aim(camera: Camera3D, frame: Dictionary) -> void:
	var away := Vector3(0.0, frame["rise"], AvatarStudio.DISTANCE).rotated(Vector3.UP, deg_to_rad(frame["turn"]))
	camera.position = frame["at"] + away
	camera.look_at(frame["at"])
	camera.fov = rad_to_deg(2.0 * atan(frame["tall"] / 2.0 / away.length()))


## Uma pessoa simples que mostra a peça, com a cor de fábrica dela.
func _model_of(piece: AvatarPiece, body: String) -> AvatarSpec:
	var catalogue := AvatarParts.shared()
	var man := body == "man"
	var spec := AvatarSpec.new()
	spec.body = body
	spec.set_part("height", HEIGHT_PART)
	spec.set_part("hair", AvatarRandom.number_of("hair", "slick" if man else "ponytail"))
	spec.set_part("outfit", AvatarRandom.number_of("outfit", "tshirt"))
	spec.set_part("shoes", AvatarRandom.number_of("shoes", "sneakers"))
	spec.skin_color = catalogue.palettes["skin"][1]
	spec.hair_color = catalogue.palettes["hair"][1]
	spec.eyes_color = catalogue.palettes["eyes"][0]
	spec.outfit_color = catalogue.palettes["outfit"][7]
	spec.shoes_color = catalogue.palettes["shoes"][4]
	if piece.kind == "face":
		# Cada rosto com a pele, o cabelo e as cores que combinam com ele.
		var style := AvatarRandom.FACES[piece.id]
		spec.set_part("hair", AvatarRandom.number_of("hair", style["hair"][0]))
		spec.set_part("eyebrows", AvatarRandom.number_of("eyebrows", style["eyebrows"][0]))
		var tones := {"skin": style["skin"][style["skin"].size() / 2], "hair": style["hair_color"][0], "eyes": style["eyes"][0]}
		for zone: String in tones:
			spec.set_color(zone, catalogue.palettes[zone][tones[zone]])
	elif piece.kind == "shape":
		# Roupa justa, para a forma aparecer.
		spec.set_part("outfit", AvatarRandom.number_of("outfit", "shorts"))
		spec.set_part("hair", AvatarRandom.number_of("hair", "messy" if man else "long"))
	elif piece.kind == "hair":
		spec.hair_color = catalogue.palettes["hair"][2]
	elif piece.kind == "hat":
		spec.set_part("hair", AvatarRandom.number_of("hair", "slick"))
		spec.hat_color = catalogue.palettes["hat"][HAT_TONES[piece.id]] if HAT_TONES.has(piece.id) else piece.paint_color
	elif piece.kind == "outfit" or piece.kind == "shoes":
		spec.set_color(piece.kind, piece.paint_color)
	spec.set_part(piece.kind, piece.number)
	return spec


## O maior pedaço do meio da foto com o formato pedido, já no tamanho.
static func _cropped(photo: Image, wanted: Vector2i) -> Image:
	var full := photo.get_size()
	var share := minf(float(full.x) / wanted.x, float(full.y) / wanted.y)
	var part := Vector2i(Vector2(wanted) * share)
	var made := photo.get_region(Rect2i((full - part) / 2, part))
	made.resize(wanted.x, wanted.y, Image.INTERPOLATE_LANCZOS)
	return made
