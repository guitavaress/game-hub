class_name CenterHouse
extends RefCounted
## UMA CASA DE PEDRA, TIJOLO OU REBOCO do centro (Fase 28.5): as 11 fachadas da praça e as casas
## das ruas curtas, com as peças do kit (CenterKit). O tamanho, a parede, a arcada, a sacada e a
## ponta do telhado são da planta (CenterPlan.Facade); as miudezas saem do sorteio dela.
##
## Os quatro lados existem: da janela da torre se veem os fundos. Nenhuma porta abre.
##
## Uso:
##   CenterHouse.build(part, facade, &"slate")

const MODULE: float = 2.0
const FLOOR: float = CenterPlan.FLOOR_HEIGHT
## O reboco: creme, areia, cinza claro e rosa velho.
const PLASTERS: Array[Color] = [Color(1.0, 0.90, 0.74), Color(0.93, 0.80, 0.64), Color(0.86, 0.86, 0.82), Color(0.98, 0.76, 0.64)]
## Quantas janelas acendem de noite: na frente e nos outros lados.
const LIT_FRONT: float = 0.52
const LIT_SIDE: float = 0.3
## Quantos módulos dos lados e do fundo têm janela.
const SIDE_WINDOWS: float = 0.4
## O telhado deitado: a altura dele em relação à peça, e o quanto passa da casa de cada lado (m).
const EAVES_LOW: float = 0.7
const EAVES_PAST: float = 0.3
## A ponta larga desce para caber na altura da planta.
const GABLE_LOW: float = 0.8
const DOORS: Array[StringName] = [&"Door_4_Round", &"Door_8_Round", &"Door_1_Round"]
const CHIMNEY_SCALE: float = 0.78
## A grade da sacada: a escala da peça e onde ela fica no chão da arcada (m).
const RAIL_SCALE: Vector3 = Vector3(1.02, 0.34, 0.7)
const RAIL_OUT: float = 0.86
## A luz da galeria da arcada.
const GALLERY_LAMP: Vector3 = Vector3(0.0, 2.45, -0.85)
const GALLERY_LIGHT: Vector2 = Vector2(1.8, 6.0)

var _part: CenterPart
var _facade: CenterPlan.Facade
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## O meio da casa, no chão.
var _middle: Transform3D
var _plaster: Color
var _is_plaster: bool
var _tiles: StringName


static func build(part: CenterPart, facade: CenterPlan.Facade, tiles: StringName) -> void:
	var house := CenterHouse.new()
	house._part = part
	house._facade = facade
	house._tiles = tiles
	house._rng.seed = facade.look_seed
	house._middle = facade.place * _at(Vector3(0.0, 0.0, -facade.size.y / 2.0))
	house._is_plaster = facade.finish == CenterPlan.Finish.PLASTER
	house._plaster = PLASTERS[house._rng.randi_range(0, PLASTERS.size() - 1)]
	house._build_walls()
	house._build_roof()
	if facade.has_arcade:
		house._build_arcade()
	house._build_solids()


## Em qual módulo da frente (0..bays-1) fica a porta do térreo desta fachada.
static func door_bay(facade: CenterPlan.Facade) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = facade.look_seed
	rng.randi_range(0, PLASTERS.size() - 1)
	if facade.finish == CenterPlan.Finish.PLASTER:
		rng.randf()
	return rng.randi_range(0, roundi(facade.size.x / MODULE) - 1)


static func _at(spot: Vector3, turn: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), spot)


static func _sized(size: Vector3, spot: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_scale(size), spot)


# --- As paredes ----------------------------------------------------------------

func _build_walls() -> void:
	var size := _facade.size
	var ground_brick := _facade.finish == CenterPlan.Finish.BRICK or (_is_plaster and _rng.randf() < 0.4)
	var bays := roundi(size.x / MODULE)
	var door := _rng.randi_range(0, bays - 1)
	for level: int in _facade.floors:
		var look: StringName = CenterKit.BRICK if (ground_brick if level == 0 else _facade.finish == CenterPlan.Finish.BRICK) else &""
		# As janelas de um andar de pedra são todas largas ou todas estreitas.
		var is_thin := level > 0 and _facade.finish == CenterPlan.Finish.STONE and _rng.randf() < 0.35
		for side: int in 4:
			var length := size.x if side % 2 == 0 else size.y
			var out := (size.y if side % 2 == 0 else size.x) / 2.0
			var is_gallery := side == 0 and level == 0 and _facade.has_arcade
			if is_gallery:
				out -= CenterKit.ARCADE_GALLERY
			var wall := _middle * _at(Vector3.UP * level * FLOOR, side * PI / 2.0)
			# Corte 2 (Fase 28.14): paredes de trás e laterais (side != 0) não projetam sombra na praça.
			var wall_shadow := side == 0
			for i: int in roundi(length / MODULE):
				var module := wall * _at(Vector3((i + 0.5) * MODULE - length / 2.0, 0.0, out))
				# Embaixo do teto da galeria não chega a luz do chão da praça.
				var tone := Color(_plaster, 0.35 if is_gallery else 1.0)
				if side == 0 and level == 0 and i == door:
					_add_door(module, tone, look)
				elif side == 0 and level == 1 and _facade.has_balcony and i == floori(bays / 2.0):
					_add_door(module, tone, look, &"Door_8_Round")
				elif side == 0 or _rng.randf() < SIDE_WINDOWS:
					_add_window(module, tone, look, level, is_thin, side == 0, wall_shadow)
				elif level > 0 and _is_plaster:
					_part.add(&"Wall_Plaster_Straight", module, tone, &"", false, wall_shadow)
				else:
					_part.add(&"Wall_UnevenBrick_Straight", module, tone, look, false, wall_shadow)
		_add_corners(level)


func _add_door(module: Transform3D, tone: Color, look: StringName, door: StringName = &"") -> void:
	_part.add(&"Wall_UnevenBrick_Door_Round", module, tone, look)
	_part.add(&"DoorFrame_Round_Brick", module, tone)
	_part.add(door if door != &"" else DOORS[_rng.randi_range(0, DOORS.size() - 1)],
			module * _at(Vector3(VillageHouse.DOOR_HINGE, 0.0, 0.0)), tone, &"", _rng.randf() < 0.6)


func _add_window(module: Transform3D, tone: Color, look: StringName, level: int, is_thin: bool, is_front: bool, casts_shadow: bool = true) -> void:
	var is_lit := _rng.randf() < (LIT_FRONT if is_front else LIT_SIDE)
	if level > 0 and _is_plaster:
		_part.add(&"Wall_Plaster_Window_Wide_Flat", module, tone, &"", false, casts_shadow)
		_part.add(&"Window_Wide_Flat1", module, tone, &"", is_lit, casts_shadow)
	elif is_thin:
		_part.add(&"Wall_UnevenBrick_Window_Thin_Round", module, tone, look, false, casts_shadow)
		_part.add(&"Window_Thin_Round1", module, tone, &"", is_lit, casts_shadow)
	else:
		_part.add(&"Wall_UnevenBrick_Window_Wide_Round", module, tone, look, false, casts_shadow)
		_part.add(&"Window_Wide_Round1", module, tone, &"", is_lit, casts_shadow)
		# A veneziana aberta ocupa o módulo inteiro: só onde não encosta em outra.
		if is_front and level > 0 and _facade.size.x <= 4.0 and _facade.finish == CenterPlan.Finish.BRICK:
			_part.add(&"WindowShutters_Wide_Round_Open", module, tone, &"", false, casts_shadow)


func _add_corners(level: int) -> void:
	for corner: int in 4:
		var spot := Vector2.ONE.rotated(-corner * PI / 2.0) * _facade.size / 2.0
		var is_front_corner := spot.y > 0.0
		_part.add(&"Corner_Exterior_Wood" if level > 0 and _is_plaster else &"Corner_Exterior_Brick",
				_middle * _at(Vector3(spot.x, level * FLOOR, spot.y), (corner - 1) * PI / 2.0),
				Color.WHITE, &"", false, is_front_corner)


# --- O telhado -----------------------------------------------------------------

func _build_roof() -> void:
	var wide := roundi(_facade.size.x)
	var deep := roundi(_facade.size.y)
	var top := _middle * _at(Vector3.UP * _facade.floors * FLOOR)
	# Na casa de pedra ou tijolo, o triângulo embaixo do telhado é de reboco claro.
	var plaster := _plaster if _is_plaster else PLASTERS[2]
	if _facade.is_gable:
		var low := _sized(Vector3(1.0, GABLE_LOW if wide >= 6 else 1.0, 1.0))
		_part.add(StringName("Roof_RoundTiles_%dx%d" % [wide, deep]), top * low, Color.WHITE, _tiles)
		for turn: float in [0.0, PI]:
			_part.add(StringName("Roof_Front_Brick%d" % wide), top * low * _at(Vector3.ZERO, turn) * _at(Vector3(0.0, 0.0, deep / 2.0)),
					plaster, &"", false, turn == 0.0)
		_add_chimney(top, Vector3(wide * 0.25, wide * 0.2, -deep * 0.2))
		return
	# O telhado deitado: a peça tem a cumeeira no Z dela, e aqui ela corre ao longo da praça. Cada
	# tamanho passa da parede um tanto diferente: a escala deixa todos iguais.
	var piece := StringName("Roof_RoundTiles_%dx%d" % [deep, wide])
	var bounds := CenterKit.mesh(piece, _tiles).get_aabb()
	var stretch := (wide + EAVES_PAST * 2.0) / bounds.size.z
	var low := _sized(Vector3(1.0, EAVES_LOW, 1.0))
	_part.add(piece, top * low * _at(Vector3.ZERO, PI / 2.0) * _sized(Vector3(1.0, 1.0, stretch), Vector3(0.0, 0.0, -bounds.get_center().z * stretch)),
			Color.WHITE, _tiles)
	for side: float in [-1.0, 1.0]:
		_part.add(StringName("Roof_Front_Brick%d" % deep),
				top * low * _at(Vector3(side * wide / 2.0, 0.0, 0.0), side * PI / 2.0) * _sized(Vector3(1.0, 1.0, 0.25)),
				plaster, &"", false, false)
	if wide >= 8:
		for x: float in [-wide / 4.0, wide / 4.0]:
			_part.add(&"Roof_Dormer_RoundTile", top * _at(Vector3(x, 0.75, 0.95), -PI / 2.0) * _sized(Vector3.ONE * 0.8),
					plaster, _tiles, _rng.randf() < 0.5)
	_add_chimney(top, Vector3(wide * (0.34 if _rng.randf() < 0.5 else -0.34), 1.3, -0.7))


func _add_chimney(top: Transform3D, spot: Vector3) -> void:
	_part.add(&"Prop_Chimney", top * _sized(Vector3.ONE * CHIMNEY_SCALE, spot), Color.WHITE,
			CenterKit.BRICK if _facade.finish != CenterPlan.Finish.STONE else &"", false, false)


# --- A arcada e o que é sólido ---------------------------------------------------

func _build_arcade() -> void:
	var front := _facade.place
	for i: int in roundi(_facade.size.x / MODULE):
		var x := (i + 0.5) * MODULE - _facade.size.x / 2.0
		_part.batch.add(&"arcade", front * _at(Vector3(x, 0.0, 0.0)))
		if _facade.has_balcony:
			_part.batch.add(&"Prop_MetalFence_Simple", front * _sized(RAIL_SCALE, Vector3(x, CenterKit.ARCADE_BALCONY.x, RAIL_OUT)))
	if _facade.has_balcony:
		# A grade dos dois lados fecha a sacada até a parede.
		for side: float in [-1.0, 1.0]:
			_part.batch.add(&"Prop_MetalFence_Simple", front * _at(Vector3(side * (_facade.size.x / 2.0 - 0.06), CenterKit.ARCADE_BALCONY.x, RAIL_OUT / 2.0), PI / 2.0)
					* _sized(Vector3(0.44, RAIL_SCALE.y, RAIL_SCALE.z)))
	_part.add_light(front * GALLERY_LAMP, GALLERY_LIGHT.x, GALLERY_LIGHT.y, 1)
	# A chuva para na laje da arcada e não cai dentro da galeria coberta.
	var roof := GPUParticlesCollisionBox3D.new()
	roof.name = "ArcadeRainRoof"
	var cover_depth := CenterKit.ARCADE_GALLERY + CenterKit.ARCADE_BALCONY.y
	roof.size = Vector3(_facade.size.x, 2.8, cover_depth)
	roof.transform = front * _at(Vector3(0.0, FLOOR + 1.4, (CenterKit.ARCADE_BALCONY.y - CenterKit.ARCADE_GALLERY) / 2.0))
	_part.add_child(roof)


## Da rua ninguém entra. Na arcada, sim: a galeria é funda como um passeio, com os pilares.
## Cada casa também ganha um oclusor recuado por dentro das paredes opacas (Fase 28.14), para a
## Godot não desenhar a vila nem os prédios que ficam atrás das fachadas da praça.
func _build_solids() -> void:
	var size := _facade.size + Vector2.ONE * VillageHouse.WALL_FACE * 2.0
	var height := _facade.floors * FLOOR
	if not _facade.has_arcade:
		_part.add_solid(_middle * _at(Vector3.UP * height / 2.0), Vector3(size.x, height, size.y))
		_part.add_occluder(_middle * _at(Vector3.UP * height / 2.0),
				Vector3(_facade.size.x - 0.5, height - 0.3, _facade.size.y - 0.5))
		return
	var gallery := CenterKit.ARCADE_GALLERY
	_part.add_solid(_middle * _at(Vector3(0.0, FLOOR / 2.0, -gallery / 2.0)), Vector3(size.x, FLOOR, size.y - gallery))
	_part.add_solid(_middle * _at(Vector3(0.0, (height + FLOOR) / 2.0, 0.0)), Vector3(size.x, height - FLOOR, size.y))
	_part.add_occluder(_middle * _at(Vector3(0.0, FLOOR / 2.0, -gallery / 2.0)),
			Vector3(_facade.size.x - 0.5, FLOOR - 0.25, _facade.size.y - gallery - 0.5))
	_part.add_occluder(_middle * _at(Vector3(0.0, (height + FLOOR) / 2.0, 0.0)),
			Vector3(_facade.size.x - 0.5, height - FLOOR - 0.25, _facade.size.y - 0.5))
	_part.add_solid(_facade.place * _at(Vector3(0.0, FLOOR + 0.03, CenterKit.ARCADE_BALCONY.y / 2.0)), Vector3(_facade.size.x, 0.2, CenterKit.ARCADE_BALCONY.y))
	var bays := roundi(_facade.size.x / MODULE)
	for i: int in bays + 1:
		var edge := 0.5 if i == 0 or i == bays else 1.0  # nas pontas, meio pilar
		var x := i * MODULE - _facade.size.x / 2.0 + (0.15 if i == 0 else (-0.15 if i == bays else 0.0))
		_part.add_solid(_facade.place * _at(Vector3(x, FLOOR / 2.0, 0.0)), Vector3(0.66 * edge, FLOOR, 0.52))
	for side: float in [-1.0, 1.0]:
		_part.add_solid(_facade.place * _at(Vector3(side * _facade.size.x / 2.0, FLOOR / 2.0, -gallery / 2.0)), Vector3(0.3, FLOOR, gallery))
