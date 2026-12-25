class_name AvatarStudio
extends SubViewport
## O ESTÚDIO DOS RETRATOS (Fase 25.16): um mundo só dele, com a mesma câmera e a mesma luz
## para os retratos da galeria (tools/gerar_retratos.gd) e para os da fila Meus avatares.
## A foto é de meio corpo, com o fundo transparente. Fica parado entre uma foto e outra.
##
## Uso: add_child(AvatarStudio.new()) e await studio.photograph(spec). Uma foto por vez.

## O tamanho da foto pronta.
const PHOTO: Vector2i = Vector2i(256, 320)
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
## Quanto (ms) se espera o modelo antes de desistir da foto.
const WAIT_MS: int = 30000
## Os quadros que se deixa passar para as texturas e as sombras assentarem.
const SETTLE_FRAMES: int = 12


func _init() -> void:
	size = PHOTO * BIGGER
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_build()


## A foto de um avatar, ou null se o modelo não chegou (ou o estúdio saiu da árvore).
## Sem janela não há o que fotografar: sai uma imagem vazia, e o resto do caminho é o mesmo.
func photograph(spec: AvatarSpec) -> Image:
	if DisplayServer.get_name() == "headless":
		return Image.create_empty(PHOTO.x, PHOTO.y, false, Image.FORMAT_RGBA8)
	var body := AvatarBody.new()
	body.spec = spec
	body.rotation_degrees.y = TURNS.get(spec.body, TURN)
	add_child(body)
	body.play_idle(IDLE_AT)
	body.get_animation_player().speed_scale = 0.0
	var until := Time.get_ticks_msec() + WAIT_MS
	# O modelo carrega em segundo plano; até ele chegar, o corpo não aparece.
	while body.is_loading() or not body.get_meshes()[0].visible:
		await get_tree().process_frame
		if not is_inside_tree() or Time.get_ticks_msec() > until:
			body.queue_free()
			return null
	if AvatarModel.is_broken(AvatarModel.key_of(spec)):
		body.queue_free()
		return null  # no lugar dele está o Clássico: não serve de retrato
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in SETTLE_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var photo := get_texture().get_image()
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	body.free()
	if photo == null:
		return null
	photo.convert(Image.FORMAT_RGBA8)
	photo.fix_alpha_edges()
	photo.resize(PHOTO.x, PHOTO.y, Image.INTERPOLATE_LANCZOS)
	return photo


## A luz principal, a de enchimento e a de recorte, por trás.
func _build() -> void:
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
	add_child(world)
	_add_light(Vector3(-32.0, 38.0, 0.0), Color(1.0, 0.95, 0.88), 2.0, true)
	_add_light(Vector3(-10.0, -50.0, 0.0), Color(0.8, 0.88, 1.0), 0.6, false)
	_add_light(Vector3(-25.0, 205.0, 0.0), Color(0.85, 0.92, 1.0), 2.2, false)
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, (TOP + BOTTOM) / 2.0, DISTANCE)
	camera.fov = rad_to_deg(2.0 * atan((TOP - BOTTOM) / 2.0 / DISTANCE))
	add_child(camera)


func _add_light(degrees: Vector3, color: Color, energy: float, shadow: bool) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = degrees
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = shadow
	light.directional_shadow_max_distance = 12.0
	add_child(light)
