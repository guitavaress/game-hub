class_name HomeCabin
extends Node3D
## A CABANA POR FORA (Fase 23.8): o prédio da casa da cabana, visto de fora, no
## pé da trilha do RPG. É cenário da cidade (regra 2), como a HomeTower: a
## sala continua sendo da Home, e a cabana só é montada em volta dela. A
## cidade cria a cabana quando a casa está no endereço "trilha" e a tira quando
## a casa vai para outro endereço (ou quando a montanha é refeita).
##
## O lugar é a CLAREIRA que a montanha reserva para ela (BackdropTerrain.
## reserve_trailhead, com o quintal de yard()): o chão ali é plano, na altura
## do começo da trilha, e a origem da casa fica FLOOR_LIFT acima dele (o chão de
## neve do modelo fica em y = -0,51: três degraus de 17 cm abaixo do piso da sala).
##
## As partes:
##   - o MODELO (assets/models/home/cabin_exterior.glb, 23.7.1), com os
##     materiais da casa (HomeModels: a madeira, a pedra e a massa) e a neve da
##     trilha (TrailModels), no mesmo critério da poltrona e da lareira;
##   - as COLISÕES, em caixas (o modelo não tem nenhuma): as paredes de toras,
##     a soleira da porta, a varanda, uma rampa invisível nos degraus (o jogador
##     não sobe degrau sozinho), os guarda-corpos, a chaminé, a lenha e o cepo;
##   - o TELHADO DA CHUVA: caixas de colisão das partículas nas duas águas do
##     telhado e na varanda (a neve e a chuva param no telhado e não entram na
##     varanda); a caixa da própria sala desce até embaixo do telhado
##     (Home.set_rain_roof_top), para não aparecer por cima dele;
##   - a LUZ DE NOITE: o vidro de fora da janela acende (quente, como a torre),
##     uma luz sai da janela para a neve da frente (e acende a chaminé) e um
##     lampião na varanda acende a porta, a escada, a lenha e o machado;
##   - o QUINTAL: o caminho pisado na neve, da escada até o portão do lado da
##     trilha (que a cabana abre), e a cerca de estacas e corda nos dois lados
##     da clareira que não são a mureta nem a parede da trilha.
##
## O vidro de fora fica de costas para quem está dentro (só tem a face de fora):
## a câmera do retrato, que fica no próprio vidro da casa, vê através dele, e o
## vão da janela no modelo não tem nada na frente do vidro.
##
## Convenção: a origem é a da casa (o chão da sala, no meio dela); o -Z é a
## parede da janela (virada para a praça) e a porta da rua fica na parede +Z.
## O +X olha a trilha. Escala de gente real (Pronto para VR): os degraus de 17
## cm, o corrimão a 0,9 m, a porta de 1,1 x 2,25 m e o vão da varanda de 2,17 m.

const MODEL: String = "cabin_exterior"
## O chão da sala fica isto acima da neve (o contrato do modelo: y = -0,51).
const FLOOR_LIFT: float = 0.51
## O QUINTAL que a cabana pede à montanha, no espaço dela (x, z): o modelo vai
## de x -5,79 a 5,79 e de z -5,60 (os montes de neve do norte) a 6,62 (o pé da
## escada). Na frente da janela ficam WINDOW_YARD m livres até a mureta (a vista
## passa por cima da mureta, e a grade fica longe); do lado da trilha, uma faixa
## para o caminho; atrás da escada, espaço para ele virar.
const WINDOW_YARD: float = 7.0
const YARD_FAR_SIDE: float = 2.4
const YARD_TRAIL_SIDE: float = 3.2
const YARD_BACK: float = 2.6
## As medidas do modelo (do README da pasta, eixos da Godot).
const MODEL_HALF_X: float = 5.79
const MODEL_NORTH: float = -5.6
const MODEL_SOUTH: float = 6.62
const LOG_FACE_X: float = 5.1
const LOG_FACE_Z: float = 4.1
const WALL_TOP: float = 3.43
const DOOR_OPENING: Vector2 = Vector2(3.05, 4.35)
const DOOR_OPENING_TOP: float = 2.3
const PORCH_X: Vector2 = Vector2(2.0, 4.72)
const PORCH_Z: Vector2 = Vector2(4.1, 5.9)
const STAIR_X: Vector2 = Vector2(3.0, 4.58)
const POST_Z: float = 5.8
const RAIL_HEIGHT: float = 0.9
## A rampa invisível da escada: do bico da varanda até este z, na neve (~27°).
const STAIR_RAMP_END: float = 6.9
const CHIMNEY_X: Vector2 = Vector2(-3.55, -1.85)
const CHIMNEY_Z: Vector2 = Vector2(-4.95, -3.93)
const CHIMNEY_TOP: float = 2.4
const WOODPILE_X: Vector2 = Vector2(0.15, 1.75)
const WOODPILE_Z: Vector2 = Vector2(4.12, 4.6)
const WOODPILE_TOP: float = 0.8
const STUMP: Vector2 = Vector2(-0.55, 4.62)
const STUMP_RADIUS: float = 0.25
## O telhado (a neve por cima): a cumeeira em y = 6,8 e as águas a 36°, até o
## beiral (z ±4,75; x ±5,75).
const RIDGE_TOP: float = 6.8
const ROOF_PITCH: float = deg_to_rad(36.0)
const EAVE_Z: float = 4.75
const EAVE_X: float = 5.75
## A espessura das caixas da chuva no telhado (para baixo da neve).
const ROOF_RAIN_DEPTH: float = 2.0
## A varanda coberta: o telhadinho tem a face de cima a ~2,76 m na parede e desce
## PORCH_FALL por metro até a beira (z = 6,12).
const PORCH_ROOF: float = 2.76
const PORCH_FALL: float = 0.15
const PORCH_ROOF_EDGE: float = 6.12
## A caixa da chuva da sala sobe até aqui (acima do teto da sala e abaixo do
## telhado, que no beiral da sala fica a ~4 m).
const ROOM_RAIN_TOP: float = 3.7
## Os tons (cor linear: o HomeModels multiplica pela cor dos vértices). A pedra
## é a da amostra, um pouco mais quente para os seixos de rio na luz da cidade.
const WOOD_TINT: Color = Color(0.56, 0.43, 0.3)
const ROOF_TINT: Color = Color(0.2, 0.18, 0.16)
const STONE_TINT: Color = Color(0.8, 0.77, 0.72)
const STONE_METERS: float = 1.2
const CHINKING_TINT: Color = Color(0.5, 0.47, 0.42)
const SNOW_TINT: Color = Color("C0CCD6")
## A luz de noite: o vidro de fora (quente, como as janelas dos prédios), a luz
## que sai da janela e o lampião da varanda.
const LIT_COLOR: Color = Color(1.0, 0.66, 0.36)
const WINDOW_NIGHT_ENERGY: float = 1.2
## Os caixilhos vistos de fora: a largura das ripas e a cor (madeira escura).
const WINDOW_BAR: float = 0.07
const WINDOW_BAR_COLOR: Color = Color(0.13, 0.085, 0.055)
const LAMP_COLOR: Color = Color(1.0, 0.74, 0.46)
const WINDOW_SPILL_ENERGY: float = 1.2
const WINDOW_SPILL_RANGE: float = 7.5
const PORCH_LAMP_ENERGY: float = 1.3
const PORCH_LAMP_RANGE: float = 7.0
const PORCH_LAMP_SPOT: Vector3 = Vector3(2.82, 1.8, 4.24)
## A luz sai um pouco à frente e abaixo do lampião: perto demais da parede e do
## forro, ela estouraria nas tábuas.
const PORCH_LIGHT_OFFSET: Vector3 = Vector3(0.25, -0.25, 0.5)
## Longe do jogador, as luzes apagam (economia, como os lampiões da trilha).
const LAMP_FADE_BEGIN: float = 70.0
const LAMP_FADE_LENGTH: float = 20.0
## O caminho pisado: largura, quanto fica acima da neve e o quanto escurece.
const PATH_WIDTH: float = 1.2
const PATH_LIFT: float = 0.04
const PATH_STEP: float = 0.5
const PATH_COLOR: Color = Color(0.4, 0.41, 0.46)
const PATH_ALPHA: float = 0.8
## A faixa do caminho do lado da trilha: a distância do meio da trilha.
const PATH_TRAIL_GAP: float = 3.7

## Onde a casa está (o endereço "trilha") e a montanha da clareira, postos pela
## cidade antes de entrar na cena.
var home_place: Transform3D = Transform3D.IDENTITY
var terrain: BackdropTerrain

var _window_material: StandardMaterial3D
var _lamps: Array[OmniLight3D] = []
var _lantern_material: StandardMaterial3D
var _path_points: PackedVector3Array = PackedVector3Array()
var _fence: PackedVector3Array = PackedVector3Array()


## O quintal que a cabana pede à montanha (x, z no espaço dela).
static func yard() -> Rect2:
	var room_north := -Home.ROOM_SIZE.z / 2.0 - Home.WALL_THICKNESS
	var from := Vector2(-MODEL_HALF_X - YARD_FAR_SIDE, room_north - WINDOW_YARD)
	var to := Vector2(MODEL_HALF_X + YARD_TRAIL_SIDE, MODEL_SOUTH + YARD_BACK)
	return Rect2(from, to - from)


func _ready() -> void:
	add_to_group("city_night")
	transform = home_place
	_build_model()
	_build_bodies()
	_build_rain_roofs()
	_build_window()
	_build_lamps()
	if terrain != null:
		_build_path()
		_build_fence()
	set_night(0.0)


# --- Para quem usa (a cidade) e para quem testa -----------------------------------

## 0 = dia, 1 = noite: o vidro de fora, a luz da janela e o lampião da varanda
## acendem junto com os postes.
func set_night(night: float) -> void:
	var on := smoothstep(0.3, 0.8, clampf(night, 0.0, 1.0))
	_window_material.emission_energy_multiplier = WINDOW_NIGHT_ENERGY * on
	_lantern_material.emission_energy_multiplier = lerpf(0.2, 3.0, on)
	for lamp in _lamps:
		lamp.visible = on > 0.01
		lamp.light_energy = float(lamp.get_meta(&"night_energy")) * on


## O vidro de fora da janela (aceso à noite).
func get_window_glow() -> float:
	return _window_material.emission_energy_multiplier


## As luzes de fora (a da janela e a da varanda).
func get_lamps() -> Array[OmniLight3D]:
	return _lamps


## O pé da escada, na neve (no mundo).
func get_stairs_foot() -> Vector3:
	return to_global(Vector3((STAIR_X.x + STAIR_X.y) / 2.0, -FLOOR_LIFT, STAIR_RAMP_END))


## O caminho pisado (no mundo, no chão), da escada ao portão da trilha.
func get_path_points() -> PackedVector3Array:
	return _path_points


## A cerca do quintal (no mundo, no chão), da mureta até a parede da trilha.
func get_fence_points() -> PackedVector3Array:
	return _fence


## O ponto (no mundo) está no quintal cercado: entre a mureta, a cerca e a
## parede da trilha (na trilha, não)? Sem a cabana, dali não se sai.
func holds_yard(point: Vector3) -> bool:
	if terrain == null or point.y < home_place.origin.y - 2.0 or point.y > home_place.origin.y + 6.0:
		return false
	var spot := Vector2(point.x, point.z)
	var area := terrain.trailhead_area()
	var flat := terrain.trail_frame(spot)
	return flat.y > 0.0 and flat.y < area.end.y and flat.x > _trail_wall_at(area) and flat.x < area.end.x \
			and terrain.trail.closest(spot).x > TrailDressing.WALL_OFFSET


## A pegada da cabana no chão (x, z no espaço dela): o modelo inteiro.
static func footprint() -> Rect2:
	return Rect2(Vector2(-MODEL_HALF_X, MODEL_NORTH), Vector2(MODEL_HALF_X * 2.0, MODEL_SOUTH - MODEL_NORTH))


# --- O modelo -----------------------------------------------------------------

## As cinco malhas do modelo, cada uma com o material da casa (um desenho por
## material). A neve é a da trilha (a Snow010A, como a dos pinheiros).
func _build_model() -> void:
	var materials := {
		"wood": HomeModels.wood(WOOD_TINT, 0.8),
		"roof": HomeModels.wood(ROOF_TINT, 0.9),
		"stone": HomeModels.stone(STONE_TINT, STONE_METERS),
		"snow": TrailModels.vertex_tinted("Snow010A", 0.6, SNOW_TINT),
		"chinking": HomeModels.matte(CHINKING_TINT),
	}
	for part: String in materials:
		HomeModels.place(self, MODEL, part, materials[part])


# --- As colisões ----------------------------------------------------------------

## As caixas sólidas, em dois corpos: a madeira (a varanda, a soleira, os
## guarda-corpos, a lenha; passos de madeira) e o resto (as paredes de toras e a
## base de pedra, a escada, a chaminé e o cepo). As paredes da sala já seguram
## por dentro; as de toras seguram quem anda por fora.
func _build_bodies() -> void:
	var snow := -FLOOR_LIFT
	var wood := _body("CabinWoodBody", "wood")
	var stone := _body("CabinBody", "")
	var room := Vector2(Home.ROOM_SIZE.x / 2.0 + Home.WALL_THICKNESS, Home.ROOM_SIZE.z / 2.0 + Home.WALL_THICKNESS)
	var corner := Vector2(LOG_FACE_X + 0.33, LOG_FACE_Z + 0.33)  # as pontas dos troncos nos cantos
	# As paredes de toras, da neve ao alto delas: norte inteira (o vão da janela
	# fica fechado pela parede da casa), sul com o vão da porta, leste e oeste.
	_box(stone, Vector3(-corner.x, snow, -LOG_FACE_Z), Vector3(corner.x, WALL_TOP, -room.y))
	_box(stone, Vector3(-corner.x, snow, room.y), Vector3(DOOR_OPENING.x, WALL_TOP, LOG_FACE_Z))
	_box(stone, Vector3(DOOR_OPENING.y, snow, room.y), Vector3(corner.x, WALL_TOP, LOG_FACE_Z))
	_box(stone, Vector3(DOOR_OPENING.x, DOOR_OPENING_TOP, room.y), Vector3(DOOR_OPENING.y, WALL_TOP, LOG_FACE_Z))
	for side: float in [-1.0, 1.0]:
		_box(stone, Vector3(side * room.x, snow, -corner.y), Vector3(side * LOG_FACE_X, WALL_TOP, corner.y))
	# A soleira (o chão do vão da porta, no nível da sala) e a varanda.
	_box(wood, Vector3(DOOR_OPENING.x, -Home.WALL_THICKNESS, room.y - 0.05), Vector3(DOOR_OPENING.y, 0.0, PORCH_Z.x + 0.02))
	_box(wood, Vector3(PORCH_X.x, snow, PORCH_Z.x), Vector3(PORCH_X.y, 0.0, PORCH_Z.y))
	# Os guarda-corpos (oeste, a frente até a escada e leste), até 1 m: não se
	# pula da varanda nem se sobe neles.
	var rail_top := RAIL_HEIGHT + 0.1
	_box(wood, Vector3(PORCH_X.x, 0.0, PORCH_Z.x), Vector3(PORCH_X.x + 0.16, rail_top, POST_Z + 0.06))
	_box(wood, Vector3(PORCH_X.x, 0.0, POST_Z - 0.06), Vector3(STAIR_X.x - 0.02, rail_top, POST_Z + 0.06))
	_box(wood, Vector3(PORCH_X.y - 0.16, 0.0, PORCH_Z.x), Vector3(PORCH_X.y, rail_top, POST_Z + 0.06))
	# A escada: uma rampa invisível do bico da varanda até a neve (o jogador
	# não sobe degrau sozinho) e os corrimãos dos dois lados dela.
	_ramp(stone, STAIR_X, PORCH_Z.y, STAIR_RAMP_END, 0.0, snow)
	for x: float in [STAIR_X.x - 0.04, PORCH_X.y - 0.1]:
		_box(stone, Vector3(x - 0.07, snow, POST_Z), Vector3(x + 0.07, rail_top, 6.6))
	# A chaminé (a base e o degrau), a lenha e o cepo.
	_box(stone, Vector3(CHIMNEY_X.x, snow, CHIMNEY_Z.x), Vector3(CHIMNEY_X.y, CHIMNEY_TOP, -room.y))
	_box(wood, Vector3(WOODPILE_X.x, snow, room.y), Vector3(WOODPILE_X.y, WOODPILE_TOP, WOODPILE_Z.y))
	_box(stone, Vector3(STUMP.x - STUMP_RADIUS, snow, STUMP.y - STUMP_RADIUS),
			Vector3(STUMP.x + STUMP_RADIUS, -0.09, STUMP.y + STUMP_RADIUS))


func _body(body_name: String, footstep: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	if not footstep.is_empty():
		body.set_meta("footstep", footstep)
	add_child(body)
	return body


## Uma caixa sólida entre dois cantos (no espaço da cabana).
func _box(body: StaticBody3D, from: Vector3, to: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = (to - from).abs()
	shape.shape = box
	shape.position = (from + to) / 2.0
	body.add_child(shape)


## Uma rampa (no x de "span"), de (z0, y0) a (z1, y1), com o fundo na neve.
func _ramp(body: StaticBody3D, span: Vector2, z0: float, z1: float, y0: float, y1: float) -> void:
	var points := PackedVector3Array()
	for x: float in [span.x, span.y]:
		points.append_array([Vector3(x, y0, z0), Vector3(x, y1, z1), Vector3(x, y1 - 0.2, z0), Vector3(x, y1 - 0.2, z1)])
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	shape.shape = hull
	body.add_child(shape)


# --- A chuva e a neve -----------------------------------------------------------

## A chuva para no telhado (como as caixas da torre): uma caixa de colisão das
## partículas em cada água do telhado, deitada na inclinação dele (a face de
## cima na neve do telhado, ROOF_RAIN_DEPTH m de espessura para baixo), e uma
## na varanda coberta (do chão até o telhadinho). Cada gota morre ao tocar numa
## delas. A caixa da sala (Home) desce até embaixo do telhado (a cidade avisa).
func _build_rain_roofs() -> void:
	# Cada água: da cumeeira (um pouco para o outro lado, para as duas se
	# cobrirem) até um pouco depois do beiral.
	var slope := EAVE_Z / cos(ROOF_PITCH) + 0.5
	for side: float in [-1.0, 1.0]:
		var down := Vector3(0.0, -sin(ROOF_PITCH), side * cos(ROOF_PITCH))
		var up := Vector3(0.0, cos(ROOF_PITCH), side * sin(ROOF_PITCH))
		var top_middle := Vector3(0.0, RIDGE_TOP, 0.0) + down * (slope / 2.0 - 0.3)
		_rain_box("RoofRain%s" % ("South" if side > 0.0 else "North"), Vector3(EAVE_X * 2.0 + 0.1, ROOF_RAIN_DEPTH, slope),
				up, top_middle)
	# A varanda: a face de cima no telhadinho (que desce PORCH_FALL por metro), e
	# a caixa desce até a neve.
	var tilt := atan(PORCH_FALL)
	var porch_up := Vector3(0.0, cos(tilt), sin(tilt))
	var length := (PORCH_ROOF_EDGE - PORCH_Z.x) / cos(tilt) + 0.2
	var middle_z := (PORCH_Z.x + PORCH_ROOF_EDGE) / 2.0
	var top := Vector3((PORCH_X.x + PORCH_X.y) / 2.0, PORCH_ROOF - (middle_z - PORCH_Z.x) * PORCH_FALL, middle_z)
	var depth := top.y + FLOOR_LIFT + 0.2
	_rain_box("PorchRain", Vector3(PORCH_X.y - PORCH_X.x + 0.3, depth, length), porch_up, top)


## Uma caixa de colisão das partículas com a face de cima em "top_middle",
## deitada com o "up" dado (o x dela fica no x da cabana).
func _rain_box(box_name: String, box_size: Vector3, up: Vector3, top_middle: Vector3) -> void:
	var box := GPUParticlesCollisionBox3D.new()
	box.name = box_name
	box.size = box_size
	var basis := Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up)).orthonormalized()
	box.transform = Transform3D(basis, top_middle - up * (box_size.y / 2.0))
	add_child(box)


# --- A luz ------------------------------------------------------------------------

## O vidro de fora da janela: um quadro virado para fora (de dentro ele não
## aparece: só tem a face de fora), escuro e liso de dia e aceso à noite (a luz
## da sala vista da neve). Fica dentro do vão do modelo, entre a parede da casa
## e a face dos troncos.
func _build_window() -> void:
	_window_material = StandardMaterial3D.new()
	_window_material.albedo_color = Color(0.14, 0.17, 0.2)
	_window_material.metallic = 0.6
	_window_material.roughness = 0.08
	_window_material.emission_enabled = true
	_window_material.emission = LIT_COLOR
	# Mais clara perto da lareira e mais escura nos cantos: uma sala acesa lá
	# dentro, e não um painel de luz.
	_window_material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_window_material.emission_texture = _room_glow()
	var glass := MeshInstance3D.new()
	glass.name = "WindowGlow"
	var quad := QuadMesh.new()
	quad.size = Home.WINDOW_SIZE
	glass.mesh = quad
	glass.material_override = _window_material
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var z := -Home.ROOM_SIZE.z / 2.0 - Home.WALL_THICKNESS - 0.12
	glass.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(Home.WINDOW_CENTER_X, Home.WINDOW_CENTER_Y, z))
	add_child(glass)
	_build_window_bars(z)


## O brilho da sala no vidro: um degradê redondo.
func _room_glow() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(0.22, 0.17, 0.14))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.62, 0.62)
	texture.fill_to = Vector2(0.0, 0.0)
	return texture


## Os caixilhos por fora, na mesma divisão dos da casa (home.gd, _build_window):
## ripas que só têm a face de fora, para não dobrarem as de dentro na vista de
## quem está na sala.
func _build_window_bars(glass_z: float) -> void:
	var out := Basis(Vector3.UP, PI)
	var half := Home.WINDOW_SIZE / 2.0
	var bars: Array[Transform3D] = []
	for y: float in [-half.y, half.y - Home.WINDOW_TRANSOM, half.y]:
		bars.append(Transform3D(out * Basis.from_scale(Vector3(Home.WINDOW_SIZE.x + WINDOW_BAR, WINDOW_BAR, 1.0)),
				Vector3(Home.WINDOW_CENTER_X, Home.WINDOW_CENTER_Y + y, glass_z - 0.02)))
	var panes := maxi(roundi(Home.WINDOW_SIZE.x / Home.WINDOW_PANE), 1)
	for i in panes + 1:
		bars.append(Transform3D(out * Basis.from_scale(Vector3(WINDOW_BAR, Home.WINDOW_SIZE.y, 1.0)),
				Vector3(Home.WINDOW_CENTER_X - half.x + i * Home.WINDOW_SIZE.x / panes, Home.WINDOW_CENTER_Y, glass_z - 0.02)))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_add_multimesh("WindowBars", quad, CityDecor.make_material(WINDOW_BAR_COLOR), bars)


## As luzes de fora, sem sombra (baratas) e fora da camada da casa (elas não
## atravessam a parede para dentro da sala): a que sai da janela para a neve da
## frente (e pega a chaminé, ao lado) e o lampião da varanda (a porta, a
## escada, a lenha e o machado no cepo).
func _build_lamps() -> void:
	var window_spot := Vector3(Home.WINDOW_CENTER_X, Home.WINDOW_CENTER_Y, -LOG_FACE_Z - 1.0)
	_add_lamp("WindowSpill", window_spot, WINDOW_SPILL_RANGE, WINDOW_SPILL_ENERGY)
	_add_lamp("PorchLamp", PORCH_LAMP_SPOT + PORCH_LIGHT_OFFSET, PORCH_LAMP_RANGE, PORCH_LAMP_ENERGY)
	# O lampião em si: uma caixinha acesa presa na parede, ao lado da porta.
	_lantern_material = StandardMaterial3D.new()
	_lantern_material.albedo_color = LAMP_COLOR
	_lantern_material.emission_enabled = true
	_lantern_material.emission = LAMP_COLOR
	var lantern := MeshInstance3D.new()
	lantern.name = "Lantern"
	var box := BoxMesh.new()
	box.size = Vector3(0.14, 0.22, 0.14)
	lantern.mesh = box
	lantern.material_override = _lantern_material
	lantern.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lantern.position = PORCH_LAMP_SPOT
	add_child(lantern)
	var bracket := MeshInstance3D.new()
	bracket.name = "LanternBracket"
	var arm := BoxMesh.new()
	arm.size = Vector3(0.03, 0.03, PORCH_LAMP_SPOT.z - LOG_FACE_Z + 0.02)
	bracket.mesh = arm
	bracket.material_override = CityDecor.make_material(TrailDressing.IRON_COLOR)
	bracket.position = Vector3(PORCH_LAMP_SPOT.x, PORCH_LAMP_SPOT.y + 0.12, (PORCH_LAMP_SPOT.z + LOG_FACE_Z) / 2.0)
	add_child(bracket)


func _add_lamp(lamp_name: String, at: Vector3, light_range: float, energy: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.name = lamp_name
	lamp.light_color = LAMP_COLOR
	lamp.omni_range = light_range
	lamp.omni_attenuation = 1.3
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = LAMP_FADE_BEGIN
	lamp.distance_fade_length = LAMP_FADE_LENGTH
	lamp.light_cull_mask &= ~Home.INTERIOR_LAYER_MASK
	lamp.light_cull_mask &= ~AvatarBody.indoor_layers()
	lamp.position = at
	lamp.set_meta(&"night_energy", energy)
	add_child(lamp)
	_lamps.append(lamp)


# --- O quintal ----------------------------------------------------------------

## O CAMINHO PISADO: da escada, ele vira para o lado da trilha, corre pela
## faixa entre a cabana e a parede da trilha e entra no portão do lado. Uma
## fita fina em cima da neve, mais escura e lisa, com as bordas e as pontas
## sumindo (transparente nas beiradas). Sem colisão: o chão é o da clareira.
func _build_path() -> void:
	var foot := get_stairs_foot()
	var turn := to_global(Vector3(PORCH_X.y + 0.4, -FLOOR_LIFT, MODEL_SOUTH + 1.1))
	var turn_flat := terrain.trail_frame(Vector2(turn.x, turn.z))
	var gate := terrain.trailhead_gate()
	var gate_flat := terrain.trail_frame(Vector2(gate.x, gate.z))
	var strip := PATH_TRAIL_GAP
	var keys: Array[Vector2] = [
		Vector2(foot.x, foot.z),
		Vector2(turn.x, turn.z),
		_world_flat(Vector2(strip, turn_flat.y - 0.6)),
		_world_flat(Vector2(strip, gate_flat.y + 2.2)),
		_world_flat(Vector2(TrailDressing.WALL_OFFSET + 0.4, gate_flat.y + 0.4)),
		_world_flat(Vector2(0.6, gate_flat.y)),
	]
	var line := _smooth(keys)
	for p in line:
		_path_points.append(Vector3(p.x, terrain.height_at(p), p.y))
	_add_ribbon(line)


func _world_flat(flat: Vector2) -> Vector2:
	var world := terrain.trail_frame_point(flat)
	return Vector2(world.x, world.z)


## A linha suave (Catmull-Rom) pelos pontos-chave, de PATH_STEP em PATH_STEP m.
func _smooth(keys: Array[Vector2]) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in keys.size() - 1:
		var p0 := keys[maxi(i - 1, 0)]
		var p1 := keys[i]
		var p2 := keys[i + 1]
		var p3 := keys[mini(i + 2, keys.size() - 1)]
		var steps := maxi(ceili(p1.distance_to(p2) / PATH_STEP), 1)
		for k in steps:
			var t := float(k) / steps
			line.append(0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
					+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t))
	line.append(keys[keys.size() - 1])
	return line


## A fita do caminho: quatro vértices de lado a lado (as bordas apagadas), um
## pouco acima da neve, e as pontas sumindo no primeiro e no último metro.
func _add_ribbon(line: PackedVector2Array) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across: Array[float] = [-0.5, -0.22, 0.22, 0.5]
	var walked := PackedFloat32Array([0.0])
	for i in range(1, line.size()):
		walked.append(walked[i - 1] + line[i - 1].distance_to(line[i]))
	var total := walked[walked.size() - 1]
	var inverse := global_transform.affine_inverse()
	for i in line.size():
		var tangent := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var side := Vector2(-tangent.y, tangent.x)
		var ends := minf(smoothstep(0.0, 1.0, walked[i]), smoothstep(0.0, 1.0, total - walked[i]))
		for k in across.size():
			var p := line[i] + side * across[k] * PATH_WIDTH
			var world := Vector3(p.x, _drawn_height(p) + PATH_LIFT, p.y)
			var alpha := PATH_ALPHA * ends if absf(across[k]) < 0.4 else 0.0
			surface.set_color(Color(1.0, 1.0, 1.0, alpha))
			surface.set_normal(Vector3.UP)
			surface.add_vertex(inverse * world)
	for i in line.size() - 1:
		for k in across.size() - 1:
			var a := i * across.size() + k
			var b := (i + 1) * across.size() + k
			surface.add_index(a)
			surface.add_index(b)
			surface.add_index(a + 1)
			surface.add_index(a + 1)
			surface.add_index(b)
			surface.add_index(b + 1)
	var ribbon := MeshInstance3D.new()
	ribbon.name = "TrodPath"
	ribbon.mesh = surface.commit()
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := CityDecor.pbr_material("Snow010A", 2.0, PATH_COLOR).duplicate() as StandardMaterial3D
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.55
	ribbon.material_override = material
	add_child(ribbon)


## A altura da neve DESENHADA num ponto: a malha liga os vértices da grade em
## linha reta (de 2 a 4 m, conforme a qualidade), e a conta exata passaria por
## baixo dela no acostamento da trilha. O quadrado da malha se parte em dois
## triângulos; vale a mais alta das duas diagonais.
func _drawn_height(p: Vector2) -> float:
	var cell := terrain.cell_meters
	var origin := terrain.field.grid_origin
	var at := (p - origin) / cell
	var corner := at.floor()
	var t := at - corner
	var base := origin + corner * cell
	var h00 := terrain.height_at(base)
	var h10 := terrain.height_at(base + Vector2(cell, 0.0))
	var h01 := terrain.height_at(base + Vector2(0.0, cell))
	var h11 := terrain.height_at(base + Vector2(cell, cell))
	var falling := h00 + (h10 - h00) * t.x + (h01 - h00) * t.y if t.x + t.y <= 1.0 \
			else h11 + (h01 - h11) * (1.0 - t.x) + (h10 - h11) * (1.0 - t.y)
	var rising := h00 + (h10 - h00) * t.x + (h11 - h10) * t.y if t.x >= t.y \
			else h00 + (h01 - h00) * t.y + (h11 - h01) * t.x
	return maxf(falling, rising)


## A CERCA DO QUINTAL: estacas e corda, como as da trilha, nos dois lados da
## clareira que não são a mureta nem a parede da trilha (o fundo e o lado de
## lá), com uma parede invisível de 3 m (ninguém sai para fora do mapa). A
## trilha pode já ter feito a curva no fundo do quintal: a cerca vai até a
## parede dela, esteja onde estiver.
func _build_fence() -> void:
	var area := terrain.trailhead_area()
	var corners: Array[Vector2] = [
		Vector2(area.end.x, area.position.y),
		Vector2(area.end.x, area.end.y),
		Vector2(_trail_wall_at(area), area.end.y),
	]
	var stakes: Array[Transform3D] = []
	var ropes: Array[Transform3D] = []
	var faces := PackedVector3Array()
	var inverse := global_transform.affine_inverse()
	var previous := Vector3.INF
	for i in corners.size() - 1:
		var from := corners[i]
		var to := corners[i + 1]
		var count := maxi(ceili(from.distance_to(to) / TrailDressing.STAKE_SPACING), 1)
		for k in count + (1 if i == corners.size() - 2 else 0):
			var ground := terrain.trail_frame_point(from.lerp(to, float(k) / count))
			_fence.append(ground)
			stakes.append(Transform3D(Basis.IDENTITY, inverse * (ground + Vector3.UP * (TrailDressing.STAKE_SIZE.y / 2.0 - TrailDressing.STAKE_SINK))))
			var top := ground + Vector3.UP * TrailDressing.ROPE_HEIGHT
			if previous != Vector3.INF:
				var basis := Basis.looking_at(top - previous).scaled_local(Vector3(1.0, 1.0, previous.distance_to(top)))
				ropes.append(inverse * Transform3D(basis, (previous + top) / 2.0))
				var low_a := previous - Vector3.UP * (TrailDressing.ROPE_HEIGHT + TrailDressing.WALL_SINK)
				var low_b := top - Vector3.UP * (TrailDressing.ROPE_HEIGHT + TrailDressing.WALL_SINK)
				var high := Vector3.UP * (TrailDressing.WALL_HEIGHT + TrailDressing.WALL_SINK)
				for p: Vector3 in [low_a, low_b, low_b + high, low_a, low_b + high, low_a + high]:
					faces.append(inverse * p)
			previous = top
	_add_multimesh("FenceStakes", _box_mesh(TrailDressing.STAKE_SIZE), CityDecor.make_material(TrailDressing.WOOD_COLOR), stakes)
	_add_multimesh("FenceRopes", _box_mesh(Vector3(TrailDressing.ROPE_THICKNESS, TrailDressing.ROPE_THICKNESS, 1.0)),
			CityDecor.make_material(TrailDressing.ROPE_COLOR), ropes)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	var body := StaticBody3D.new()
	body.name = "FenceWall"
	body.add_child(collision)
	add_child(body)


## Onde a parede da trilha passa no fundo do quintal (para o lado, no espaço
## da trilha): da quina da clareira, anda em direção à trilha até ela.
func _trail_wall_at(area: Rect2) -> float:
	var lateral := area.position.x
	while lateral > -area.size.x:
		var p := terrain.trail_frame_point(Vector2(lateral, area.end.y))
		if terrain.trail.closest(Vector2(p.x, p.z)).x <= TrailDressing.WALL_OFFSET:
			break
		lateral -= 0.1
	return lateral


func _box_mesh(box_size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	return mesh


func _add_multimesh(node_name: String, mesh: Mesh, material: Material, items: Array[Transform3D]) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = items.size()
	for i in items.size():
		multimesh.set_instance_transform(i, items[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.material_override = material
	add_child(instance)
