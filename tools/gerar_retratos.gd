extends SceneTree
## Tira os RETRATOS da galeria (Fase 25.3): uma foto de meio corpo por personagem, com a mesma
## câmera e a mesma luz de estúdio, fundo transparente, 256 x 320, em WebP. Rode COM JANELA:
##
##   bash tools/godot_da_bateria.sh --path . -s tools/gerar_retratos.gd [-- id,id...]
##
## Sem a lista, tira de todos os do catálogo, no caminho que ele diz (portrait). Depois, importe
## o projeto de novo (--headless --import).

const SIZE: Vector2i = Vector2i(256, 320)
## A foto é tirada maior e encolhida: a borda fica lisa.
const BIGGER: int = 4
## O que cabe na foto (m), do peito ao alto do personagem mais alto.
const BOTTOM: float = 0.72
const TOP: float = 2.02
const DISTANCE: float = 6.0
## O corpo um pouco de lado (graus), e onde a respiração do parado fica (0 a 1).
const TURN: float = 14.0
## Quem precisa de outro giro: os olhos do dinossauro ficam dos lados da cabeça.
const TURNS: Dictionary[String, float] = {"cutesaurus": 30.0}
const IDLE_AT: float = 0.3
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
	var studio := _make_studio()
	var failed := false
	for character in AvatarGallery.shared().characters:
		if character.portrait.is_empty() or not (only.is_empty() or character.id in only):
			continue
		var body := AvatarBody.new()
		body.spec = AvatarSpec.new()
		body.spec.body = character.id
		body.rotation_degrees.y = TURNS.get(character.id, TURN)
		studio.add_child(body)
		body.play_idle(IDLE_AT)
		body.get_animation_player().speed_scale = 0.0
		# O personagem carrega em segundo plano; até ele chegar, o corpo não aparece.
		while not body.get_meshes()[0].is_visible_in_tree():
			await process_frame
		for i in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		var photo := studio.get_texture().get_image()
		photo.convert(Image.FORMAT_RGBA8)
		photo.fix_alpha_edges()
		photo.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
		var file := ProjectSettings.globalize_path(character.portrait)
		DirAccess.make_dir_recursive_absolute(file.get_base_dir())
		failed = photo.save_webp(file, true, 0.92) != OK or failed
		if not FileAccess.file_exists(file + ".import"):
			FileAccess.open(file + ".import", FileAccess.WRITE).store_string(IMPORT)
		print("Retrato: ", character.portrait)
		body.free()
	quit(1 if failed else 0)


## O estúdio: um mundo só dele, com a luz principal, a de enchimento e a de recorte, por trás.
func _make_studio() -> SubViewport:
	var studio := SubViewport.new()
	studio.size = SIZE * BIGGER
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.msaa_3d = Viewport.MSAA_4X
	studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(studio)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.78, 0.84, 1.0)
	world.environment.ambient_light_energy = 0.55
	# Um céu que não aparece: só o reflexo dele, para o visor do astronauta não ser um buraco preto.
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.75, 0.85, 1.0)
	sky.sky_horizon_color = Color(0.35, 0.42, 0.55)
	sky.ground_horizon_color = Color(0.12, 0.13, 0.17)
	sky.ground_bottom_color = Color(0.05, 0.05, 0.07)
	world.environment.sky = Sky.new()
	world.environment.sky.sky_material = sky
	world.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment.tonemap_white = 3.0
	studio.add_child(world)
	_add_light(studio, Vector3(-32.0, 38.0, 0.0), Color(1.0, 0.95, 0.88), 2.0, true)
	_add_light(studio, Vector3(-10.0, -50.0, 0.0), Color(0.8, 0.88, 1.0), 0.6, false)
	_add_light(studio, Vector3(-25.0, 205.0, 0.0), Color(0.85, 0.92, 1.0), 2.2, false)
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, (TOP + BOTTOM) / 2.0, DISTANCE)
	camera.fov = rad_to_deg(2.0 * atan((TOP - BOTTOM) / 2.0 / DISTANCE))
	studio.add_child(camera)
	return studio


func _add_light(studio: SubViewport, degrees: Vector3, color: Color, energy: float, shadow: bool) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = degrees
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = shadow
	light.directional_shadow_max_distance = 12.0
	studio.add_child(light)
