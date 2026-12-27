class_name VillageHouse
extends PortalShell
## UMA CASA DA VILA (Fase 26.3), montada com as peças do VillageKit a partir da
## largura, do fundo, dos andares e de uma semente. A mesma entrada dá sempre a
## mesma casa.
##
## Com um jogo ("game"), ela tem a porta do jogo, a tabuleta com a capa, a placa
## com o nome e dois lampiões. Sem jogo, é uma casa de cenário. As duas
## aparências trocam na hora, sem refazer nada, com set_lit():
##   acesa    tabuleta colorida, janelas e lampiões com luz, fumaça na chaminé;
##   apagada  geada na tabuleta, janela em brasa, lampião frio, neve na porta.
##
## O que nunca muda (paredes, telhado, madeira da tabuleta) vai para um
## VillageKit.Batch. A vila dá o dela em "batch", ANTES de pôr a casa na cena, e
## chama o build() depois da última casa. Sem isso, a casa desenha as suas peças.
## Só o que muda é nó da casa.
##
## Como em toda PortalShell, a frente é o +Z e "size" é o espaço que ela ocupa:
## as paredes mais VillagePlan.EAVES de cada lado. Nada passa desse espaço, nem a
## tabuleta: é o que deixa o caminho e os postes livres.
##
## Uso:
##   var house := VillageHouse.create(lot.walls(), 2, 7, game)
##   house.transform = lot.place
##   house.batch = village_batch
##   add_child(house)
##   house.set_lit(false)

## A força da luz das janelas à noite, acesa e em brasa: com todas iguais, não dá
## para ver de longe qual casa abre o jogo.
const WINDOW_LIT: float = 2.4
const WINDOW_EMBER: float = 0.42
## De dia, a acesa ainda mostra um resto de luz lá dentro.
const WINDOW_DAY: float = 0.09
const WINDOW_LIT_COLOR: Color = Color(1.0, 0.58, 0.24)
const WINDOW_EMBER_COLOR: Color = Color(1.0, 0.50, 0.20)
const GLASS_COLOR: Color = Color(0.045, 0.05, 0.06)

const LAMP_COLOR: Color = Color(1.0, 0.62, 0.26)
const LAMP_COLD_COLOR: Color = Color(0.32, 0.38, 0.45)
const LAMP_GLOW_DAY: float = 0.7
const LAMP_GLOW_NIGHT: float = 6.0
const LIGHT_COLOR: Color = Color(1.0, 0.66, 0.34)
const LIGHT_ENERGY: float = 3.0
const LIGHT_RANGE: float = 8.0
## Longe, a luz do lampião não se nota e é desligada aos poucos (m).
const LIGHT_FADE_BEGIN: float = 70.0
const LIGHT_FADE_LENGTH: float = 20.0
const LAMP_SCALE: float = 1.35

## A luz própria da capa e da placa: de dia, de noite e na casa apagada.
const SIGN_GLOW_DAY: float = 0.75
const SIGN_GLOW_NIGHT: float = 0.95
const SIGN_GLOW_FROST: float = 0.16
const LOGO_GLOW_FROST: float = 0.3
## Quanto tudo o que brilha cresce no fim da carga da porta.
const CHARGE_BOOST: float = 0.8

## A capa na tabuleta (a proporção das capas da Steam, 2 por 3) e a moldura (m).
const COVER_SIZE: Vector2 = Vector2(0.78, 1.17)
const FRAME: float = 0.05
## Embaixo da tabuleta se passa a pé, com folga.
const SIGN_BOTTOM: float = 2.75
## A tabuleta fica de lado para a rua, desta distância da parede em diante.
const SIGN_FROM_WALL: float = 0.11
## A placa do nome, em cima da porta: a madeira e o que cabe nela.
const PLAQUE_SIZE: Vector2 = Vector2(1.80, 0.56)
const PLAQUE_TEXT_SIZE: Vector2 = Vector2(1.62, 0.42)
const PLAQUE_Y: float = 2.96
const NAME_FONT_SIZE: int = 96
const NAME_COLOR: Color = Color(1.0, 0.88, 0.68)
const NAME_COLOR_FROST: Color = Color(0.62, 0.68, 0.74)
const SIGN_WOOD_TINT: Color = Color(0.62, 0.42, 0.28)

## A fumaça da chaminé: ela não recebe luz, então a cor segue a hora.
const SMOKE_DAY: Color = Color(0.80, 0.82, 0.86)
const SMOKE_NIGHT: Color = Color(0.20, 0.22, 0.28)

## As peças do kit saem da linha da parede até aqui (m).
const WALL_FACE: float = 0.12
## Do meio da parede até o chão da porta do jogo: dá para parar embaixo do beiral,
## e quem só passa pelo caminho não abre nada.
const PORTAL_FROM_WALL: float = 0.7
## O batente do kit começa 0,55 m à esquerda do meio da porta.
const DOOR_HINGE: float = -0.55
## As duas têm uma argola de ferro à altura da mão (a 1 m do chão).
const DOORS: Array[StringName] = [&"Door_4_Round", &"Door_8_Round"]
## Meia largura, altura e meio fundo do monte de neve na porta (m).
const DOOR_SNOW: Vector3 = Vector3(1.45, 0.62, 0.68)
const CHIMNEY_SCALE: float = 0.8
const BALCONY_DEPTH: float = 0.85
## Os tons do reboco: cada casa tem o seu.
const PLASTER_TINTS: Array[Color] = [Color(1.0, 1.0, 1.0), Color(1.0, 0.90, 0.74), Color(0.86, 0.90, 0.95),
		Color(0.98, 0.84, 0.76), Color(0.88, 0.92, 0.82)]

const SIGN_SHADER: Shader = preload("res://worlds/city/village/village_sign.gdshader")

## As paredes, em metros e em módulos de 2 m: x = a frente, y = o fundo. Precisa
## haver um telhado desse tamanho no kit (VillagePlan.HOUSE_SIZES).
var walls: Vector2 = Vector2(6.0, 8.0)
var floors: int = 2
var house_seed: int = 0
## Para onde vão as peças que nunca mudam. As posições são as do nó pai da casa.
var batch: VillageKit.Batch = null

var _lit: bool = true
var _night: float = 0.0
var _windows: float = 0.0
var _charge: float = 0.0

## O meio da porta e da tabuleta, ao longo da frente (x).
var _door_x: float = 0.0
var _sign_x: float = 0.0
var _tint: Color = Color.WHITE
var _place: Transform3D = Transform3D.IDENTITY
## Os vidros das janelas e os dos lampiões: cada grupo troca de cor junto.
var _glass_batch: VillageKit.Batch = VillageKit.Batch.new()
var _lamp_batch: VillageKit.Batch = VillageKit.Batch.new()
var _snow_batch: VillageKit.Batch = VillageKit.Batch.new()

var _glass_material: StandardMaterial3D
var _lamp_material: StandardMaterial3D
var _cover_material: ShaderMaterial
var _logo_material: StandardMaterial3D
var _name_labels: Array[Label3D] = []
var _cover: MeshInstance3D
var _lights: Array[OmniLight3D] = []
## O que só existe na casa apagada: a neve na porta e em cima da tabuleta.
var _door_snow: Array[MultiMeshInstance3D] = []
var _smoke: GPUParticles3D

static var _shared_meshes: Dictionary[StringName, Mesh] = {}


static func create(house_walls: Vector2, house_floors: int, seed_value: int, house_game: SteamGame = null) -> VillageHouse:
	var house := VillageHouse.new()
	house.walls = house_walls
	house.floors = house_floors
	house.house_seed = seed_value
	house.game = house_game
	return house


func _ready() -> void:
	# O relógio da cidade (DayNight) avisa a hora por estes grupos.
	add_to_group("city_night")
	add_to_group("city_windows")
	var rng := RandomNumberGenerator.new()
	rng.seed = house_seed
	var own_batch: bool = batch == null
	if own_batch:
		batch = VillageKit.Batch.new()
	else:
		_place = transform
	_tint = PLASTER_TINTS[rng.randi_range(0, PLASTER_TINTS.size() - 1)]
	_door_x = VillageKit.MODULE * (floorf(walls.x / 4.0) + 0.5) - walls.x / 2.0
	# A tabuleta fica no meio da parede, do lado da porta em que há mais parede.
	var sign_side: float = -1.0 if _door_x > 0.0 or rng.randf() < 0.5 else 1.0
	_sign_x = _door_x + sign_side
	_make_materials()

	var balcony_x: float = INF
	if floors > 1 and walls.x >= 6.0 and rng.randf() < 0.5:
		balcony_x = -sign_side * (walls.x / 2.0 - 1.0)
		_build_balcony(balcony_x)
	_build_walls(rng, balcony_x)
	var top := _build_roof(rng)
	size = Vector3(walls.x + VillagePlan.EAVES * 2.0, top, walls.y + VillagePlan.EAVES * 2.0)
	_build_drifts(rng)
	_build_collision()
	if game != null:
		_build_sign()
		_build_plaque()
		_build_lamps(-sign_side)
		_build_door_snow()
		build_portal()

	for pane: MultiMeshInstance3D in _glass_batch.build(self, 0.0):
		pane.material_override = _glass_material
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for pane: MultiMeshInstance3D in _lamp_batch.build(self, 0.0):
		pane.material_override = _lamp_material
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_door_snow = _snow_batch.build(self, 0.0)
	if own_batch:
		batch.build(self, 0.0)
	_apply_look()


## Acende ou apaga a casa, na hora.
func set_lit(on: bool) -> void:
	if on == _lit:
		return
	_lit = on
	if is_node_ready():
		_apply_look()


func is_lit() -> bool:
	return _lit


## 0 = dia, 1 = noite.
func set_night(night: float) -> void:
	_night = clampf(night, 0.0, 1.0)
	_apply_look()


## Quanto das janelas da cidade está aceso (DayNight.windows_amount): começa antes da noite.
func set_windows(amount: float) -> void:
	_windows = clampf(amount, 0.0, 1.0)
	_apply_look()


func portal_position() -> Vector3:
	return Vector3(_door_x, 0.0, walls.y / 2.0 + PORTAL_FROM_WALL)


## A parte da frente que fica por igual dos dois lados da porta: assim o alvo não
## entra na casa vizinha.
func portal_look_size() -> Vector3:
	return Vector3(walls.x - absf(_door_x) * 2.0, floors * VillageKit.FLOOR_HEIGHT, 1.0)


func _on_portal_charge(ratio: float) -> void:
	_charge = ratio
	_apply_look()


# --- As duas aparências ------------------------------------------------------

## Tudo o que muda na casa muda aqui: acesa ou apagada, a hora e a carga da porta.
func _apply_look() -> void:
	var evening := maxf(_night, _windows * 0.8)
	var boost := 1.0 + CHARGE_BOOST * _charge
	_glass_material.emission = WINDOW_LIT_COLOR if _lit else WINDOW_EMBER_COLOR
	_glass_material.emission_energy_multiplier = boost * (lerpf(WINDOW_DAY, WINDOW_LIT, evening) if _lit
			else WINDOW_EMBER * evening)
	_smoke.visible = _lit
	_smoke.emitting = _lit
	(_smoke.material_override as StandardMaterial3D).albedo_color = SMOKE_DAY.lerp(SMOKE_NIGHT, _night)
	if game == null:
		return
	_lamp_material.albedo_color = LAMP_COLOR.darkened(0.6) if _lit else LAMP_COLD_COLOR
	_lamp_material.emission_enabled = _lit
	_lamp_material.emission_energy_multiplier = boost * lerpf(LAMP_GLOW_DAY, LAMP_GLOW_NIGHT, evening)
	for light: OmniLight3D in _lights:
		light.light_energy = boost * LIGHT_ENERGY * evening
		light.visible = _lit and evening > 0.01
	var glow := lerpf(SIGN_GLOW_DAY, SIGN_GLOW_NIGHT, _night) if _lit else SIGN_GLOW_FROST
	_cover_material.set_shader_parameter("frost", 0.0 if _lit else 1.0)
	_cover_material.set_shader_parameter("glow", glow)
	_logo_material.emission_energy_multiplier = glow if _lit else LOGO_GLOW_FROST
	for label: Label3D in _name_labels:
		label.modulate = NAME_COLOR if _lit else NAME_COLOR_FROST
	for snow: MultiMeshInstance3D in _door_snow:
		snow.visible = not _lit


func _make_materials() -> void:
	_glass_material = StandardMaterial3D.new()
	_glass_material.albedo_color = GLASS_COLOR
	_glass_material.roughness = 0.08
	_glass_material.emission_enabled = true
	_lamp_material = StandardMaterial3D.new()
	_lamp_material.emission = LAMP_COLOR
	_lamp_material.roughness = 0.2


# --- As paredes e o telhado --------------------------------------------------

## Põe uma peça que nunca muda; o vidro dela, se houver, fica com a casa.
func _put(piece: StringName, place: Transform3D) -> void:
	batch.add(piece, _place * place, _tint)
	var glass := VillageKit.glass(piece)
	if glass != null:
		_glass_batch.add_mesh(glass, place)


func _build_walls(rng: RandomNumberGenerator, balcony_x: float) -> void:
	for level: int in floors:
		for side: int in 4:
			var length: float = walls.x if side % 2 == 0 else walls.y
			var out: float = (walls.y if side % 2 == 0 else walls.x) / 2.0
			var wall := Transform3D(Basis(Vector3.UP, side * PI / 2.0), Vector3(0.0, level * VillageKit.FLOOR_HEIGHT, 0.0))
			var had_shutters := false
			for i: int in roundi(length / VillageKit.MODULE):
				var x := (i + 0.5) * VillageKit.MODULE - length / 2.0
				var place := wall * Transform3D(Basis.IDENTITY, Vector3(x, 0.0, out))
				# A veneziana aberta invade o módulo vizinho: ela não cabe na quina, do
				# lado de outra, nem encostada na porta ou na tabuleta.
				var is_corner: bool = absf(x) > length / 2.0 - VillageKit.MODULE
				var is_free: bool = side != 0 or (absf(x - _door_x) > VillageKit.MODULE and absf(x - _sign_x) > VillageKit.MODULE)
				var shutters: bool = not is_corner and not had_shutters and is_free and rng.randf() < 0.75
				if side == 0 and level == 0 and is_equal_approx(x, _door_x):
					_build_door(rng, place)
				elif side == 0 and level == 1 and is_equal_approx(x, balcony_x):
					_put(&"Wall_Plaster_Door_Flat", place)
					_put(&"DoorFrame_Flat_WoodDark", place)
					_put(&"Door_1_Flat", place * Transform3D(Basis.IDENTITY, Vector3(DOOR_HINGE, 0.0, 0.0)))
				elif rng.randf() < (0.85 if side == 0 else 0.55):
					_build_window(level, place, shutters)
					had_shutters = shutters
					continue
				elif level == 0:
					_put(&"Wall_UnevenBrick_Straight", place)
				else:
					_put([&"Wall_Plaster_Straight", &"Wall_Plaster_Straight_L", &"Wall_Plaster_Straight_R"][rng.randi_range(0, 2)], place)
				had_shutters = false
		for corner: int in 4:
			var spot := Vector2(1.0, 1.0).rotated(-corner * PI / 2.0) * walls / 2.0
			_put(&"Corner_Exterior_Brick" if level == 0 else &"Corner_Exterior_Wood",
					Transform3D(Basis(Vector3.UP, (corner - 1) * PI / 2.0), Vector3(spot.x, level * VillageKit.FLOOR_HEIGHT, spot.y)))


func _build_door(rng: RandomNumberGenerator, place: Transform3D) -> void:
	_put(&"Wall_UnevenBrick_Door_Round", place)
	_put(&"DoorFrame_Round_Brick", place)
	_put(DOORS[rng.randi_range(0, DOORS.size() - 1)], place * Transform3D(Basis.IDENTITY, Vector3(DOOR_HINGE, 0.0, 0.0)))


func _build_window(level: int, place: Transform3D, shutters: bool) -> void:
	_put(&"Wall_UnevenBrick_Window_Wide_Round" if level == 0 else &"Wall_Plaster_Window_Wide_Flat", place)
	_put(&"Window_Wide_Round1" if level == 0 else &"Window_Wide_Flat1", place)
	if shutters:
		_put(&"WindowShutters_Wide_Round_Open" if level == 0 else &"WindowShutters_Wide_Flat_Open", place)


## Uma sacada rasa, só do tamanho do beiral: ela não pode avançar sobre o caminho.
func _build_balcony(x: float) -> void:
	var middle := Transform3D(Basis.IDENTITY, Vector3(x, VillageKit.FLOOR_HEIGHT, walls.y / 2.0 + BALCONY_DEPTH / 2.0))
	var squeeze := BALCONY_DEPTH / VillageKit.MODULE
	_put(&"Floor_WoodDark", middle * Transform3D(Basis.from_scale(Vector3(1.0, 1.0, squeeze)), Vector3.ZERO))
	# A grade do kit fica a 1 m do meio da peça: a da frente recua, as dos lados encurtam.
	_put(&"Balcony_Cross_Straight", middle * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, BALCONY_DEPTH / 2.0 - 1.0)))
	for turn: float in [-PI / 2.0, PI / 2.0]:
		_put(&"Balcony_Cross_Straight", middle * Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(squeeze, 1.0, 1.0)), Vector3.ZERO))
	for side: float in [-0.55, 0.55]:
		_put(&"Prop_Support", Transform3D(Basis.from_scale(Vector3(1.0, 1.0, squeeze)), Vector3(x + side, 0.0, walls.y / 2.0)))


## O telhado, os dois triângulos da frente e do fundo, a chaminé e a fumaça.
## Devolve a altura da casa.
func _build_roof(rng: RandomNumberGenerator) -> float:
	var base := floors * VillageKit.FLOOR_HEIGHT
	var roof := StringName("Roof_RoundTiles_%dx%d" % [roundi(walls.x), roundi(walls.y)])
	var bounds := VillageKit.mesh(roof).get_aabb()
	# Alguns telhados do kit passam uns 10 cm do beiral de 1 m: encolhem até caber.
	var reach := Vector2(maxf(-bounds.position.x, bounds.end.x), maxf(-bounds.position.z, bounds.end.z))
	var fit := ((walls / 2.0 + Vector2.ONE * VillagePlan.EAVES) / reach).min(Vector2.ONE)
	_put(roof, Transform3D(Basis.from_scale(Vector3(fit.x, 1.0, fit.y)), Vector3(0.0, base, 0.0)))
	for turn: float in [0.0, PI]:
		_put(StringName("Roof_Front_Brick%d" % roundi(walls.x)), Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(fit.x, 1.0, 1.0)),
				Vector3(0.0, base, walls.y / 2.0 * cos(turn))))

	var side: float = -1.0 if rng.randf() < 0.5 else 1.0
	var chimney := Vector3(side * walls.x * 0.25, base + walls.x * 0.22, -walls.y * 0.22)
	_put(&"Prop_Chimney", Transform3D(Basis.from_scale(Vector3.ONE * CHIMNEY_SCALE), chimney))
	var chimney_top := chimney + Vector3.UP * VillageKit.mesh(&"Prop_Chimney").get_aabb().end.y * CHIMNEY_SCALE
	_build_smoke(chimney_top)
	return maxf(base + bounds.end.y, chimney_top.y)


## A neve que o vento amontoou no pé das paredes, longe da porta.
func _build_drifts(rng: RandomNumberGenerator) -> void:
	for side: int in 4:
		var length: float = walls.x if side % 2 == 0 else walls.y
		var out: float = (walls.y if side % 2 == 0 else walls.x) / 2.0
		for i: int in 2:
			var half := Vector3(rng.randf_range(0.9, 1.5), rng.randf_range(0.18, 0.4), rng.randf_range(0.6, 0.85))
			var x := rng.randf_range(-1.0, 1.0) * (length / 2.0 - half.x)
			if side == 0 and absf(x - _door_x) < half.x + 1.1:
				continue
			batch.add_mesh(_mound_mesh(), _place * Transform3D(Basis(Vector3.UP, side * PI / 2.0), Vector3.ZERO)
					* Transform3D(Basis.from_scale(half), Vector3(x, 0.0, out + 0.1)))


## Uma caixa só, na face das paredes. Casa sem interior não precisa de mais.
func _build_collision() -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(walls.x + WALL_FACE * 2.0, floors * VillageKit.FLOOR_HEIGHT, walls.y + WALL_FACE * 2.0)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = box.size.y / 2.0
	var body := StaticBody3D.new()
	body.name = "Walls"
	body.add_child(shape)
	add_child(body)


# --- O que diz qual é o jogo -------------------------------------------------

func _build_sign() -> void:
	var wall := Transform3D(Basis.IDENTITY, Vector3(_sign_x, 0.0, walls.y / 2.0))
	batch.add_mesh(_sign_mesh(), _place * wall)
	var middle := wall * Transform3D(Basis.IDENTITY, _sign_center())
	_cover = MeshInstance3D.new()
	_cover.name = "Cover"
	_cover.mesh = _cover_mesh()
	_cover.transform = middle
	_cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cover.visible = false
	_cover_material = ShaderMaterial.new()
	_cover_material.shader = SIGN_SHADER
	_cover.material_override = _cover_material
	add_child(_cover)
	# Sem a capa ainda (ou jogo sem capa): o nome, dos dois lados da madeira.
	for turn: float in [-PI / 2.0, PI / 2.0]:
		_add_name(middle * Transform3D(Basis(Vector3.UP, turn), Vector3(signf(turn) * 0.05, 0.0, 0.0)), COVER_SIZE * 0.9)

	GameArt.art_ready.connect(_on_art_ready)
	var art := GameArt.get_art(game.app_id)
	if art != null:
		_on_art_ready(game.app_id, art)


func _on_art_ready(app_id: int, texture: Texture2D) -> void:
	if app_id != game.app_id:
		return
	_cover_material.set_shader_parameter("art", texture)
	_cover.visible = true
	for label: Label3D in _name_labels:
		label.visible = label.name == &"PlaqueName"


## A placa em cima da porta: o logo do jogo ou, sem logo, o nome escrito.
func _build_plaque() -> void:
	var spot := Transform3D(Basis.IDENTITY, Vector3(_door_x, PLAQUE_Y, walls.y / 2.0))
	batch.add_mesh(_plaque_mesh(), _place * spot)
	var front := spot * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.205))
	_logo_material = StandardMaterial3D.new()
	var logo := GameArt.get_logo(game.app_id)
	if logo == null:
		_add_name(front, PLAQUE_TEXT_SIZE).name = "PlaqueName"
		return
	_logo_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_logo_material.albedo_texture = logo
	_logo_material.albedo_color = Color(0.5, 0.5, 0.5)
	_logo_material.emission_enabled = true
	_logo_material.emission = Color.WHITE
	_logo_material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_logo_material.emission_texture = logo
	var quad := QuadMesh.new()
	var logo_size := Vector2(logo.get_size())
	quad.size = logo_size * minf(PLAQUE_TEXT_SIZE.x / logo_size.x, PLAQUE_TEXT_SIZE.y / logo_size.y)
	var plate := MeshInstance3D.new()
	plate.name = "Logo"
	plate.mesh = quad
	plate.material_override = _logo_material
	plate.transform = front
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plate)


## O nome do jogo escrito, no maior tamanho que cabe em "space" (m).
func _add_name(place: Transform3D, space: Vector2) -> Label3D:
	var label := Label3D.new()
	label.text = game.name
	label.font = HubFonts.SIGN
	label.font_size = NAME_FONT_SIZE
	label.outline_size = 0
	label.double_sided = false
	label.shaded = true
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.line_spacing = -12.0
	label.transform = place
	# Letra menor = mais letras por linha: diminui até o texto quebrado caber na altura.
	var pixel := space.y / NAME_FONT_SIZE
	while pixel > 0.0008:
		var text_size := HubFonts.SIGN.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER,
				space.x / pixel, NAME_FONT_SIZE) * pixel
		if text_size.x <= space.x and text_size.y <= space.y:
			break
		pixel *= 0.94
	label.pixel_size = pixel
	label.width = space.x / pixel
	add_child(label)
	_name_labels.append(label)
	return label


## Os dois lampiões: um ao lado da porta ("side" = de que lado) e um em cima da
## tabuleta. Sem sombra: são muitos na rua, e a luz deles é curta.
func _build_lamps(side: float) -> void:
	var wall := walls.y / 2.0
	var door_lamp := Vector3(_door_x + side, 2.62, wall + 0.42)
	# Na casa estreita, este lugar é a quina de pedra, que sai mais da parede.
	if absf(door_lamp.x) > walls.x / 2.0 - 0.5:
		door_lamp.z += 0.24
	var sign_lamp := Vector3(_sign_x, _sign_center().y + COVER_SIZE.y / 2.0 + 0.85, wall + 0.55)
	for hook: Vector3 in [door_lamp, sign_lamp]:
		var place := Transform3D(Basis.from_scale(Vector3.ONE * LAMP_SCALE), hook)
		batch.add_mesh(_lantern_mesh(), _place * place)
		var arm := hook.z - wall + 0.04
		batch.add_mesh(_arm_mesh(), _place * Transform3D(Basis.from_scale(Vector3(1.0, 1.0, arm)), Vector3(hook.x, hook.y, wall)))
		_lamp_batch.add_mesh(TrailModels.mesh("lookout/lantern", "glass"), place)
		var light := OmniLight3D.new()
		light.light_color = LIGHT_COLOR
		light.omni_range = LIGHT_RANGE
		light.omni_attenuation = 1.3
		light.shadow_enabled = false
		light.distance_fade_enabled = true
		light.distance_fade_begin = LIGHT_FADE_BEGIN
		light.distance_fade_length = LIGHT_FADE_LENGTH
		# Um pouco para fora: colada na parede, ela queimaria a pedra num ponto só.
		light.position = hook + Vector3(0.0, -0.38, 0.35)
		add_child(light)
		_lights.append(light)


## A neve que ninguém varreu: um monte na porta e um friso em cima da tabuleta.
func _build_door_snow() -> void:
	var wall := walls.y / 2.0
	_snow_batch.add_mesh(_mound_mesh(), Transform3D(Basis.from_scale(DOOR_SNOW), Vector3(_door_x, 0.0, wall + 0.3)))
	var board := _sign_center()
	_snow_batch.add_mesh(_mound_mesh(), Transform3D(Basis.from_scale(Vector3(0.09, 0.09, COVER_SIZE.x / 2.0 + FRAME)),
			Vector3(_sign_x, board.y + COVER_SIZE.y / 2.0 + FRAME - 0.01, wall + board.z)))


# --- A fumaça ----------------------------------------------------------------

func _build_smoke(top: Vector3) -> void:
	var puff := GradientTexture2D.new()
	puff.gradient = Gradient.new()
	puff.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	puff.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0.0)])
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = puff

	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3(0.15, 1.0, 0.0)
	motion.spread = 6.0
	motion.initial_velocity_min = 0.7
	motion.initial_velocity_max = 1.0
	motion.gravity = Vector3(0.12, 0.04, 0.0)
	motion.angle_max = 360.0
	var grow := CurveTexture.new()
	grow.curve = Curve.new()
	grow.curve.max_value = 4.0
	grow.curve.add_point(Vector2(0.0, 0.4))
	grow.curve.add_point(Vector2(1.0, 3.0))
	motion.scale_curve = grow
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	fade.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	motion.color_ramp = fade

	_smoke = GPUParticles3D.new()
	_smoke.name = "Smoke"
	_smoke.amount = 36
	_smoke.lifetime = 7.0
	# Ao acender a casa, a fumaça já aparece subindo.
	_smoke.preprocess = 7.0
	_smoke.process_material = motion
	var quad := QuadMesh.new()
	_smoke.draw_pass_1 = quad
	_smoke.material_override = material
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_smoke.visibility_aabb = AABB(Vector3(-3.0, -1.0, -3.0), Vector3(10.0, 13.0, 6.0))
	_smoke.position = top
	add_child(_smoke)


# --- As malhas feitas em código, uma vez para todas as casas -----------------

## O meio da capa, a partir do pé da parede.
static func _sign_center() -> Vector3:
	return Vector3(0.0, SIGN_BOTTOM + FRAME + COVER_SIZE.y / 2.0, SIGN_FROM_WALL + FRAME + COVER_SIZE.x / 2.0)


## A madeira da tabuleta com a moldura e, em ferro, o braço que a segura.
static func _sign_mesh() -> Mesh:
	if not _shared_meshes.has(&"sign"):
		var center := _sign_center()
		var board := Vector3(0.07, COVER_SIZE.y + FRAME * 2.0, COVER_SIZE.x + FRAME * 2.0)
		var wood: Array[AABB] = [_box(center, board)]
		for side: float in [-1.0, 1.0]:
			wood.append(_box(center + Vector3(0.0, side * (COVER_SIZE.y + FRAME) / 2.0, 0.0), Vector3(0.12, FRAME, board.z)))
			wood.append(_box(center + Vector3(0.0, 0.0, side * (COVER_SIZE.x + FRAME) / 2.0), Vector3(0.12, COVER_SIZE.y, FRAME)))
		var top := center.y + board.y / 2.0
		var iron: Array[AABB] = [_box(Vector3(0.0, top + 0.10, center.z / 2.0 + 0.2), Vector3(0.045, 0.045, center.z + 0.4))]
		for side: float in [-1.0, 1.0]:
			iron.append(_box(Vector3(0.0, top + 0.05, center.z + side * 0.28), Vector3(0.02, 0.1, 0.02)))
		_shared_meshes[&"sign"] = _boxes_mesh([[_sign_wood(), wood], [VillageKit.iron_material(), iron]])
	return _shared_meshes[&"sign"]


static func _plaque_mesh() -> Mesh:
	if not _shared_meshes.has(&"plaque"):
		var wood: Array[AABB] = [_box(Vector3(0.0, 0.0, 0.16), Vector3(PLAQUE_SIZE.x, PLAQUE_SIZE.y, 0.08))]
		for side: float in [-1.0, 1.0]:
			wood.append(_box(Vector3(0.0, side * (PLAQUE_SIZE.y - 0.05) / 2.0, 0.17), Vector3(PLAQUE_SIZE.x, 0.05, 0.10)))
			wood.append(_box(Vector3(side * (PLAQUE_SIZE.x - 0.05) / 2.0, 0.0, 0.17), Vector3(0.05, PLAQUE_SIZE.y - 0.1, 0.10)))
		_shared_meshes[&"plaque"] = _boxes_mesh([[_sign_wood(), wood]])
	return _shared_meshes[&"plaque"]


## Um braço de ferro de 1 m para a frente (quem usa encurta).
static func _arm_mesh() -> Mesh:
	if not _shared_meshes.has(&"arm"):
		_shared_meshes[&"arm"] = _boxes_mesh([[VillageKit.iron_material(), [_box(Vector3(0.0, 0.0, 0.5), Vector3(0.045, 0.045, 1.0))]]])
	return _shared_meshes[&"arm"]


## O ferro do lampião (o mesmo modelo do mirante).
static func _lantern_mesh() -> Mesh:
	if not _shared_meshes.has(&"lantern"):
		var iron := TrailModels.mesh("lookout/lantern", "iron").duplicate() as Mesh
		iron.surface_set_material(0, VillageKit.iron_material())
		_shared_meshes[&"lantern"] = iron
	return _shared_meshes[&"lantern"]


## A capa nos dois lados da tabuleta, numa malha só.
static func _cover_mesh() -> Mesh:
	if not _shared_meshes.has(&"cover"):
		var quad := QuadMesh.new()
		quad.size = COVER_SIZE
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side: float in [-1.0, 1.0]:
			tool.append_from(quad, 0, Transform3D(Basis(Vector3.UP, side * PI / 2.0), Vector3(side * 0.045, 0.0, 0.0)))
		_shared_meshes[&"cover"] = tool.commit()
	return _shared_meshes[&"cover"]


## Um monte de neve de raio 1 e altura perto de 1, com ondas largas para não
## parecer uma bola. A borda encosta no chão sem quina.
static func _mound_mesh() -> Mesh:
	if not _shared_meshes.has(&"mound"):
		const RINGS: int = 8
		const SLICES: int = 24
		const STEP: float = 0.01
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(VillageKit.snow_material())
		for ring: int in RINGS + 1:
			for slice: int in SLICES + 1:
				var at := Vector2.from_angle(TAU * slice / SLICES) * (float(ring) / RINGS)
				var height := _mound_height(at)
				# A normal sai da inclinação medida um passinho para cada lado.
				var slope := Vector2(_mound_height(at + Vector2(STEP, 0.0)) - height,
						_mound_height(at + Vector2(0.0, STEP)) - height) / STEP
				tool.set_normal(Vector3(-slope.x, 1.0, -slope.y).normalized())
				tool.set_uv(at)
				tool.add_vertex(Vector3(at.x, height, at.y))
		for ring: int in RINGS:
			for slice: int in SLICES:
				var a := ring * (SLICES + 1) + slice
				var b := a + SLICES + 1
				for index: int in [a, b, a + 1, a + 1, b, b + 1]:
					tool.add_index(index)
		tool.generate_tangents()
		_shared_meshes[&"mound"] = tool.commit()
	return _shared_meshes[&"mound"]


static func _mound_height(at: Vector2) -> float:
	var dome := pow(maxf(1.0 - at.length_squared(), 0.0), 2.0)
	return dome * (0.86 + 0.24 * sin(at.x * 6.0 + 0.6) * cos(at.y * 3.0) + 0.10 * sin(at.x * 11.0 + at.y * 5.0))


static func _sign_wood() -> Material:
	return CityDecor.pbr_material("Wood049", 0.9, SIGN_WOOD_TINT)


static func _box(center: Vector3, box_size: Vector3) -> AABB:
	return AABB(center - box_size / 2.0, box_size)


## Uma malha feita de caixas: "surfaces" é uma lista de [material, caixas].
static func _boxes_mesh(surfaces: Array) -> Mesh:
	var mesh := ArrayMesh.new()
	for surface: Array in surfaces:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(surface[0])
		for box: AABB in surface[1]:
			var cube := BoxMesh.new()
			cube.size = box.size
			tool.append_from(cube, 0, Transform3D(Basis.IDENTITY, box.get_center()))
		mesh = tool.commit(mesh)
	return mesh
