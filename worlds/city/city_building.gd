class_name CityBuilding
extends PortalShell
## Prédio de um jogo na cidade:
##   - bloco com o vão da porta recortado (CSG), com fachada realista (concreto
##     ou tijolo), janelas de vidro e faixas de néon na cor do bairro
##     (building_facade.gdshader);
##   - LOGO do jogo como letreiro acima da porta (ou o nome, se não houver logo);
##   - a CAPA do jogo num painel grande na fachada (vem do GameArt);
##   - um GamePortal no vão da porta (criado pela base, PortalShell).
##
## É a casca padrão de um GamePortal (veja components/portal_shell/): a porta
## fica na face +Z (a "frente"). Para virar o prédio, gire este nó.
## Preencha "game", "size", "accent_color" e "category_id" (da PortalShell) e,
## se quiser, "variant" ANTES de adicionar o prédio à cena.
##
## Isto é DECORAÇÃO da cidade: toda a lógica de abrir o jogo está no GamePortal.

## O painel da fachada mudou de tamanho ou de lugar (chegou o hero ou a capa).
signal poster_changed

const FACADE_SHADER: Shader = preload("res://worlds/city/building_facade.gdshader")

## Vão da porta (largura, altura, profundidade), em metros.
const DOOR_WIDTH: float = 2.4
const DOOR_HEIGHT: float = 3.0
const DOOR_DEPTH: float = 1.6
const DOOR_POST: float = 0.22
## Do meio da porta até o caixilho da primeira vitrine: 3,2 m por célula, com 78% de vidro e 3%
## de caixilho de cada lado (as contas SHOP_* do building_facade.gdshader).
const SHOP_START: float = 3.2 * (1.0 - 0.78 / 2.0 - 0.03)
## Letreiro (logo) acima da porta: tamanho máximo.
const LOGO_MAX_SIZE: Vector2 = Vector2(6.5, 1.8)
const LOGO_BOTTOM: float = 3.9
## Onde a capa começa (acima do letreiro) e as margens até as bordas.
const POSTER_BOTTOM: float = 6.2
const POSTER_TOP_MARGIN: float = 1.2
const POSTER_SIDE_MARGIN: float = 1.2
## Proporção da capa "em pé" da Steam (600x900), usada no placeholder.
const PORTRAIT_ASPECT: float = 600.0 / 900.0
## Hero (banner 1920x620 da Steam, sem logo): faixa larga no alto da fachada,
## como um outdoor. Com ele, o logo aparece uma vez só: sobre a porta.
const HERO_SIZE: Vector2 = Vector2(9.0, 9.0 * 620.0 / 1920.0)
const HERO_TOP_MARGIN: float = 0.9
## Grupo das áreas que os enfeites do bioma evitam (BiomeBuilder.keep_out_areas):
## o prédio entra com a planta dele (footprint), para nenhuma árvore ou rocha
## nascer dentro (19.1). Mesmo nome de DistrictLandmark.KEEP_OUT_GROUP.
const KEEP_OUT_GROUP: StringName = &"scatter_keep_out"
## Metal escuro das molduras e do painel da capa.
const DARK_METAL: Color = Color("1A1D22")
## Térreo: concreto escuro (#3A3D43 depois da tinta).
const BASE_FOLDER: String = "Concrete048"
const BASE_TINT: Color = Color(0.37, 0.41, 0.51)
## Tons de vidro sorteados por prédio: neutro, azulado e bronze.
const GLASS_COLORS: Array[Color] = [Color("0D1217"), Color("0E1822"), Color("17130E")]
## Variação de brilho da parede entre prédios (+-6%).
const WALL_BRIGHTNESS_VARIATION: float = 0.06
## Parte das janelas que acende à noite nos prédios antigos (Fase 28.7: quase o
## dobro dos 30% de antes, para os bairros terem mais luz vista do centro) e a
## força delas.
const LIT_WINDOWS: float = 0.58
const WINDOW_ENERGY: float = 1.05
## Painel de luz da porta: cor do bairro embaixo, quase branco no alto.
const DOOR_GLOW_ENERGY: float = 1.8
## Quantas vezes o vão acende a mais no fim da carga.
const DOOR_CHARGE_BOOST: float = 3.0
const DOOR_GLOW_TOP_WHITE: float = 0.45
const DOOR_GLOW_BOTTOM_DIM: float = 0.5

## Estilos de parede (materiais PBR da ambientCG): pasta, tamanho da repetição
## em metros e um tom. Cada jogo sorteia um (sempre o mesmo para o mesmo jogo).
const WALL_STYLES: Array[Dictionary] = [
	{"folder": "Concrete034", "meters": 3.0, "tint": Color(0.82, 0.83, 0.85)},
	{"folder": "Concrete048", "meters": 3.0, "tint": Color(0.95, 0.93, 0.9)},
	{"folder": "Bricks097", "meters": 2.2, "tint": Color(0.9, 0.88, 0.86)},
]

## Andares, recuo, platibanda, marquise, janelas e telhado (sorteados pelo
## App ID). Se ficar vazio, é sorteado no _ready.
var variant: BuildingVariant

var _poster: MeshInstance3D
var _poster_frame: MeshInstance3D
var _poster_material: StandardMaterial3D
var _poster_label: Label3D
var _walls_material: ShaderMaterial
## Filete de néon da moldura da porta (acompanha o dia e a noite).
var _door_neon_material: StandardMaterial3D
var _door_glow_material: StandardMaterial3D
## 0..1: a carga da porta (o jogador esperando no vão) e a noite suavizada.
var _charge_ratio: float = 0.0
var _smooth_night: float = 0.0
var _logo: Sprite3D
## true quando a fachada mostra o hero (e não a capa).
var _hero_mode: bool = false


func _ready() -> void:
	# O relógio da cidade (DayNight) acende o néon e as janelas por estes grupos.
	add_to_group("city_night")
	add_to_group("city_windows")
	add_to_group(KEEP_OUT_GROUP)
	if variant == null:
		variant = BuildingVariant.from_app_id(game.app_id, _profile_weights(false))
	_build_body()
	# Recuo, platibanda, marquise e telhado (o que o sorteio deste jogo pedir).
	variant.build(self, size, _walls_material, _make_metal_material(), neon_color())
	_build_door_decoration()
	_build_sign()
	_build_poster()
	build_portal()

	# Preferimos o hero; sem ele, a capa. Continuamos ouvindo o GameArt porque
	# as imagens podem chegar depois (download), ou chegar uma capa melhor (HD).
	GameArt.hero_ready.connect(_on_hero_ready)
	GameArt.art_ready.connect(_on_art_ready)
	var hero := GameArt.get_hero(game.app_id)
	if hero != null:
		_show_hero(hero)
	else:
		var texture := GameArt.get_art(game.app_id)
		if texture != null:
			_show_art(texture)


func _build_body() -> void:
	# CSG = "somar e subtrair formas": caixa grande MENOS uma caixa no lugar da porta.
	var body := CSGCombiner3D.new()
	body.name = "Body"
	body.use_collision = true
	add_child(body)

	var walls := CSGBox3D.new()
	walls.size = size
	walls.position = Vector3(0.0, size.y / 2.0, 0.0)
	walls.material = _make_walls_material()
	body.add_child(walls)

	var doorway := CSGBox3D.new()
	doorway.operation = CSGShape3D.OPERATION_SUBTRACTION
	# 10 cm maior para baixo e para fora, para o recorte ficar limpo.
	doorway.size = Vector3(DOOR_WIDTH, DOOR_HEIGHT + 0.1, DOOR_DEPTH + 0.1)
	doorway.position = Vector3(0.0, (DOOR_HEIGHT - 0.1) / 2.0, _front_z() - DOOR_DEPTH / 2.0 + 0.05)
	doorway.material = CityDecor.pbr_material("Concrete034", 2.0, Color(0.35, 0.36, 0.38))
	body.add_child(doorway)


func _build_door_decoration() -> void:
	# "Porta" de luz no fundo do vão: degradê da cor do bairro (embaixo) até
	# quase branco (no alto). Antes era uma cor só, e estourava em branco.
	var door_glow := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(DOOR_WIDTH, DOOR_HEIGHT)
	door_glow.mesh = quad
	door_glow.position = Vector3(0.0, DOOR_HEIGHT / 2.0, _front_z() - DOOR_DEPTH + 0.01)
	_door_glow_material = _make_door_glow_material()
	door_glow.material_override = _door_glow_material
	door_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	door_glow.visibility_range_end = VillageKit.DETAIL_RANGE
	add_child(door_glow)

	# Moldura de metal escuro e filete de néon juntos numa malha por material (Fase 28.14).
	var metal := _make_metal_material()
	var neon := _make_glow_material(neon_color(), CityDecor.NEON_DAY)
	_door_neon_material = neon
	var post_size := Vector3(DOOR_POST, DOOR_HEIGHT + 0.22, 0.25)
	var post_x := (DOOR_WIDTH + DOOR_POST) / 2.0
	var z := _front_z() + 0.08
	var metal_tool := SurfaceTool.new()
	for spec: Array in [
		[Vector3(-post_x, post_size.y / 2.0, z), post_size],
		[Vector3(post_x, post_size.y / 2.0, z), post_size],
		[Vector3(0.0, DOOR_HEIGHT + 0.11, z), Vector3(DOOR_WIDTH + 0.66, 0.22, 0.25)],
	]:
		var b := BoxMesh.new()
		b.size = spec[1]
		metal_tool.append_from(b, 0, Transform3D(Basis.IDENTITY, spec[0]))
	var frame_node := MeshInstance3D.new()
	frame_node.name = "DoorFrame"
	frame_node.mesh = metal_tool.commit()
	frame_node.material_override = metal
	frame_node.visibility_range_end = VillageKit.DETAIL_RANGE
	add_child(frame_node)

	var neon_tool := SurfaceTool.new()
	for spec: Array in [
		[Vector3(-DOOR_WIDTH / 2.0 + 0.02, DOOR_HEIGHT / 2.0, z + 0.02), Vector3(0.04, DOOR_HEIGHT, 0.04)],
		[Vector3(DOOR_WIDTH / 2.0 - 0.02, DOOR_HEIGHT / 2.0, z + 0.02), Vector3(0.04, DOOR_HEIGHT, 0.04)],
		[Vector3(0.0, DOOR_HEIGHT - 0.02, z + 0.02), Vector3(DOOR_WIDTH, 0.04, 0.04)],
	]:
		var b := BoxMesh.new()
		b.size = spec[1]
		neon_tool.append_from(b, 0, Transform3D(Basis.IDENTITY, spec[0]))
	var neon_node := MeshInstance3D.new()
	neon_node.name = "DoorNeon"
	neon_node.mesh = neon_tool.commit()
	neon_node.material_override = neon
	neon_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	neon_node.visibility_range_end = VillageKit.DETAIL_RANGE
	add_child(neon_node)


## Letreiro acima da porta: o LOGO do jogo (PNG transparente); se o jogo não
## tiver logo, o nome escrito com a fonte de letreiro.
func _build_sign() -> void:
	var logo_texture := GameArt.get_logo(game.app_id)
	if logo_texture != null:
		_logo = Sprite3D.new()
		_logo.name = "Sign"
		_logo.texture = logo_texture
		# Cabe dentro de LOGO_MAX_SIZE sem distorcer.
		var width := float(logo_texture.get_width())
		var height := float(logo_texture.get_height())
		_logo.pixel_size = minf(LOGO_MAX_SIZE.x / width, LOGO_MAX_SIZE.y / height)
		_logo.position = Vector3(0.0, LOGO_BOTTOM + height * _logo.pixel_size / 2.0, _front_z() + 0.06)
		_logo.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		_logo.visibility_range_end = VillageKit.DETAIL_RANGE
		add_child(_logo)
		return

	var name_sign := Label3D.new()
	name_sign.name = "Sign"
	name_sign.text = game.name.to_upper()
	name_sign.font = HubFonts.SIGN
	name_sign.font_size = 128
	name_sign.pixel_size = 0.006
	name_sign.outline_size = 0
	name_sign.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_sign.width = LOGO_MAX_SIZE.x / name_sign.pixel_size
	name_sign.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	name_sign.position = Vector3(0.0, LOGO_BOTTOM, _front_z() + 0.06)
	name_sign.visibility_range_end = VillageKit.DETAIL_RANGE
	add_child(name_sign)


func _build_poster() -> void:
	# Moldura de metal escuro atrás da capa (rente à parede: sem sombra).
	_poster_frame = MeshInstance3D.new()
	_poster_frame.mesh = QuadMesh.new()
	_poster_frame.material_override = _make_metal_material()
	_poster_frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_poster_frame)

	# A capa em si. "Unshaded" = não é afetada por luz e sombra, como um painel
	# iluminado por dentro.
	_poster_material = StandardMaterial3D.new()
	_poster_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_poster_material.albedo_color = Color(0.1, 0.1, 0.12)
	_poster = MeshInstance3D.new()
	_poster.name = "Poster"
	_poster.mesh = QuadMesh.new()
	_poster.material_override = _poster_material
	_poster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_poster)

	# Placeholder: o nome do jogo escrito no painel, até a capa chegar.
	_poster_label = Label3D.new()
	_poster_label.text = game.name
	_poster_label.font = HubFonts.SIGN
	_poster_label.font_size = 128
	_poster_label.pixel_size = 0.006
	_poster_label.outline_size = 0
	_poster_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_poster_label.modulate = Color(0.85, 0.87, 0.9)
	_poster.add_child(_poster_label)

	_resize_poster(PORTRAIT_ASPECT)


## Ajusta o painel da capa para a proporção da imagem (largura / altura),
## ocupando o máximo do espaço livre da fachada.
func _resize_poster(aspect: float) -> void:
	var free_width := size.x - POSTER_SIDE_MARGIN * 2.0
	var free_height := size.y - POSTER_TOP_MARGIN - POSTER_BOTTOM
	var poster_size := Vector2(free_width, free_width / aspect)
	if poster_size.y > free_height:
		poster_size = Vector2(free_height * aspect, free_height)

	var center := Vector3(0.0, POSTER_BOTTOM + free_height / 2.0, _front_z() + 0.05)
	(_poster.mesh as QuadMesh).size = poster_size
	_poster.position = center
	(_poster_frame.mesh as QuadMesh).size = poster_size + Vector2(0.3, 0.3)
	_poster_frame.position = center - Vector3(0.0, 0.0, 0.01)

	_poster_label.width = (poster_size.x - 0.6) / _poster_label.pixel_size
	_poster_label.position = Vector3(0.0, 0.0, 0.01)
	poster_changed.emit()


## Capa em pé (quando não há hero). A capa já traz o logo do jogo, então o
## letreiro de logo sobre a porta some, para não repetir.
func _show_art(texture: Texture2D) -> void:
	if _hero_mode:
		return
	_poster_material.albedo_texture = texture
	_poster_material.albedo_color = Color.WHITE
	_poster_label.visible = false
	if _logo != null:
		_logo.visible = false
	_resize_poster(float(texture.get_width()) / float(texture.get_height()))


## Hero: faixa larga no alto da fachada, e o logo (uma vez só) sobre a porta.
func _show_hero(texture: Texture2D) -> void:
	_hero_mode = true
	_poster_material.albedo_texture = texture
	_poster_material.albedo_color = Color.WHITE
	_poster_label.visible = false
	if _logo != null:
		_logo.visible = true
	var center := Vector3(0.0, size.y - HERO_TOP_MARGIN - HERO_SIZE.y / 2.0, _front_z() + 0.05)
	(_poster.mesh as QuadMesh).size = HERO_SIZE
	_poster.position = center
	(_poster_frame.mesh as QuadMesh).size = HERO_SIZE + Vector2(0.3, 0.3)
	_poster_frame.position = center - Vector3(0.0, 0.0, 0.01)
	poster_changed.emit()


## Onde está o painel da fachada (hero ou capa), no espaço do prédio:
## {"center": Vector3, "size": Vector2}. Enfeites de bairro usam isto.
func get_poster_rect() -> Dictionary:
	return {"center": _poster.position, "size": (_poster.mesh as QuadMesh).size}


## Néon que falha (bairro Terror): faixas da fachada (corpo e recuo).
func set_neon_flicker(on: bool) -> void:
	for walls in [_walls_material, variant.top_walls_material]:
		if walls != null:
			walls.set_shader_parameter("neon_flicker", 1.0 if on else 0.0)


## A imagem do jogo (hero, ou a capa se não houver hero; null se nenhuma).
func get_art_texture() -> Texture2D:
	return _poster_material.albedo_texture


func _on_art_ready(app_id: int, texture: Texture2D) -> void:
	if app_id == game.app_id:
		_show_art(texture)


func _on_hero_ready(app_id: int, texture: Texture2D) -> void:
	if app_id == game.app_id:
		_show_hero(texture)


## O rastro vai no pano de parede entre a moldura da porta e a vitrine, do lado esquerdo.
func portal_trace() -> AABB:
	var edge := DOOR_WIDTH / 2.0 + DOOR_POST
	return AABB(Vector3(-SHOP_START, 0.9, 0.0), Vector3(SHOP_START - edge, 1.45, 0.05))


## 0 = dia, 1 = noite: à noite, o néon fica mais forte e o logo brilha um
## pouco. As janelas têm a vez delas (set_windows).
func set_night(night: float) -> void:
	var smooth_night := smoothstep(0.15, 0.85, night)
	# Vale para o corpo e para o recuo (se houver).
	for walls in [_walls_material, variant.top_walls_material]:
		if walls != null:
			walls.set_shader_parameter("night", smooth_night)
	variant.set_night(night)
	# Néon: mesma regra das fachadas e dos letreiros (0,15 de dia, 3,2 à noite).
	_smooth_night = smooth_night
	_apply_door_energy()
	if _logo != null:
		var glow := 1.0 + 0.6 * night
		_logo.modulate = Color(glow, glow, glow)


## Janelas e vitrines (0 = todas apagadas, 1 = todas as sorteadas acesas): elas
## acendem uma a uma (veja DayNight.windows_amount), no corpo e no recuo.
func set_windows(amount: float) -> void:
	for walls in [_walls_material, variant.top_walls_material]:
		if walls != null:
			walls.set_shader_parameter("windows_on", amount)


## Carregando a porta: o brilho do vão e o néon da moldura ganham força.
func _on_portal_charge(ratio: float) -> void:
	_charge_ratio = ratio
	_apply_door_energy()


## O brilho do vão e o néon da porta: o normal (dia/noite) vezes até
## DOOR_CHARGE_BOOST no fim da carga.
func _apply_door_energy() -> void:
	var boost := 1.0 + (DOOR_CHARGE_BOOST - 1.0) * _charge_ratio
	if _door_neon_material != null:
		_door_neon_material.emission_energy_multiplier = CityDecor.neon_energy(_smooth_night) * boost
	if _door_glow_material != null:
		_door_glow_material.emission_energy_multiplier = DOOR_GLOW_ENERGY * boost


## Pesos de andares (walls = false) ou de paredes (walls = true) do perfil do
## bairro; vazio = o padrão da cidade.
func _profile_weights(walls: bool) -> PackedFloat32Array:
	var profile := Profiles.district(category_id)
	if profile == null:
		return PackedFloat32Array()
	return profile.wall_weights if walls else profile.floor_weights


## Qual estilo de parede sai do sorteio. Sem pesos (ou com o tamanho errado):
## todos com a mesma chance, no mesmo sorteio de sempre (randi_range).
static func wall_index(rng: RandomNumberGenerator, weights: PackedFloat32Array) -> int:
	if weights.size() != WALL_STYLES.size():
		return rng.randi_range(0, WALL_STYLES.size() - 1)
	return rng.rand_weighted(weights)


## Fachada: material realista sorteado (sempre o mesmo para o mesmo jogo),
## janelas e néon (tudo no building_facade.gdshader).
func _make_walls_material() -> ShaderMaterial:
	var rng := RandomNumberGenerator.new()
	rng.seed = game.app_id
	var style: Dictionary = WALL_STYLES[wall_index(rng, _profile_weights(true))]
	var textures := CityDecor.pbr_textures(style["folder"])

	_walls_material = ShaderMaterial.new()
	_walls_material.shader = FACADE_SHADER
	_walls_material.set_shader_parameter("wall_albedo", textures["albedo"])
	_walls_material.set_shader_parameter("wall_normal", textures["normal"])
	_walls_material.set_shader_parameter("wall_roughness", textures["roughness"])
	_walls_material.set_shader_parameter("texture_size", style["meters"])
	# Um toque da cor do bairro na parede (bem de leve) e um brilho um pouco
	# diferente em cada prédio, para a rua não parecer "copiada e colada".
	var tint: Color = (style["tint"] as Color).lerp(neon_color(), 0.1)
	var brightness := 1.0 + rng.randf_range(-WALL_BRIGHTNESS_VARIATION, WALL_BRIGHTNESS_VARIATION)
	_walls_material.set_shader_parameter("wall_tint", Color(tint.r * brightness, tint.g * brightness, tint.b * brightness))
	# Térreo em concreto escuro e o tom do vidro deste prédio.
	var base := CityDecor.pbr_textures(BASE_FOLDER)
	_walls_material.set_shader_parameter("base_albedo", base["albedo"])
	_walls_material.set_shader_parameter("base_normal", base["normal"])
	_walls_material.set_shader_parameter("base_roughness", base["roughness"])
	_walls_material.set_shader_parameter("base_tint", BASE_TINT)
	_walls_material.set_shader_parameter("glass_color", GLASS_COLORS[rng.randi_range(0, GLASS_COLORS.size() - 1)])
	_walls_material.set_shader_parameter("neon_color", neon_color())
	_walls_material.set_shader_parameter("building_height", size.y)
	_walls_material.set_shader_parameter("seed", float(game.app_id % 997))
	_walls_material.set_shader_parameter("window_fraction", variant.window_fraction())
	_walls_material.set_shader_parameter("lit_fraction", LIT_WINDOWS)
	_walls_material.set_shader_parameter("window_energy", WINDOW_ENERGY)
	# Vitrines do térreo: o shader precisa saber onde fica o prédio e a porta.
	_walls_material.set_shader_parameter("building_center", global_position)
	_walls_material.set_shader_parameter("building_half", size.x / 2.0)
	_walls_material.set_shader_parameter("door_normal", global_basis.z.normalized())
	return _walls_material


## A fachada (face da frente) fica em z = metade da profundidade.
func _front_z() -> float:
	return size.z / 2.0


## A base do prédio no chão, no espaço dele (x e z; a origem é o meio). A
## marquise fica no alto e não conta: embaixo dela se anda.
func footprint() -> Rect2:
	return Rect2(-size.x / 2.0, -size.z / 2.0, size.x, size.z)


## Caixa só visual (sem colisão).
func _add_box(center: Vector3, box_size: Vector3, material: Material) -> void:
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	box.mesh = mesh
	box.position = center
	box.material_override = material
	add_child(box)


func _make_metal_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = DARK_METAL
	material.metallic = 0.8
	material.roughness = 0.35
	return material


## Painel de luz da porta: textura de degradê vertical (a cor e a luz vêm dela),
## desenhada pixel a pixel (1 x 64): quase branco no alto, cor do bairro embaixo.
func _make_door_glow_material() -> StandardMaterial3D:
	var top := neon_color().lerp(Color.WHITE, DOOR_GLOW_TOP_WHITE)
	var bottom := neon_color().darkened(1.0 - DOOR_GLOW_BOTTOM_DIM)
	var image := Image.create(1, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		image.set_pixel(0, y, top.lerp(bottom, y / 63.0))  # y = 0 é o alto do painel
	# Superfície preta: toda a cor vem da emissão. (Se a superfície também
	# recebesse o sol, somaria com a luz própria e o painel estouraria.)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.BLACK
	material.emission_enabled = true
	material.emission = Color.WHITE
	material.emission_texture = ImageTexture.create_from_image(image)
	# MULTIPLY: cor x textura. (O padrão, ADD, SOMA o branco à textura e o
	# painel fica branco de qualquer jeito.)
	material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	material.emission_energy_multiplier = DOOR_GLOW_ENERGY
	return material


## Material que "brilha" (emite luz própria).
func _make_glow_material(glow_color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = glow_color
	material.emission_enabled = true
	material.emission = glow_color
	material.emission_energy_multiplier = energy
	return material
