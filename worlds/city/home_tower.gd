class_name HomeTower
extends Node3D
## A TORRE DA CASA (Fase 23.4): o prédio da casa do loft, visto de fora, na
## praça. É cenário da cidade (regra 2): a sala continua sendo da Home, e a
## torre só é montada em volta dela. A cidade cria a torre quando a casa está no
## endereço "torre" e a tira quando a casa vai para outro endereço.
##
## As partes (de baixo para cima):
##   - o NÚCLEO: 6 x 6 m, alinhado com a praça, do chão até embaixo da sala, com a
##     fachada dos prédios da cidade (building_facade.gdshader, o mesmo critério
##     do CityBuilding: concreto escuro no térreo, janelas e néon);
##   - o SAGUÃO, no térreo do núcleo: aberto nas duas faces viradas para o centro
##     da praça, com a cabine de baixo do elevador e uma luz;
##   - o REVESTIMENTO da sala: a sala (a Home) fica em balanço em cima do núcleo,
##     girada com a janela. As paredes da casa ficam na camada do interior (o sol
##     da cidade não as acende); por fora, a torre veste a sala com a fachada, o
##     vidro de fora da janela (escuro de dia, aceso à noite) e o néon "CASA" no
##     telhado;
##   - o PATAMAR: uma caixa presa na parede da porta da casa, no nível do chão da
##     sala (sem degrau), com a cabine de cima do elevador. Quem sai de casa anda
##     até a cabine, desce ~4 s e sai pelo saguão.
##
## Por que o patamar fica preso à sala, e não em cima do núcleo: a sala (9,6 x
## 7,6 m por fora) é maior que o núcleo (6 x 6 m) e tem o mesmo centro, então
## cobre o núcleo inteiro; a cabine de cima, no nível da sala, só cabe do lado
## de fora dela. No chão, nada passa do núcleo.
##
## Convenção: a origem da torre fica no chão, no meio do núcleo, sem giro. O
## "x'" e o "z'" do núcleo contam a partir do meio, positivos para o centro da
## praça (o canto da torre muda com a cidade). O patamar e o revestimento ficam
## no espaço da casa (home_place): a origem no chão da sala, a janela no -Z e a
## porta da rua na parede +Z.
##
## Escala de gente real (Pronto para VR): as aberturas do saguão têm 3 m de
## altura, a porta da casa ~1,1 x 2,2 m, a cabine 1,0 x 2,1 m, o piso do saguão
## fica 6 cm acima da praça (uma soleira, sem degrau de verdade) e o corrimão do
## patamar a 0,9 m.

const FACADE_SHADER: Shader = preload("res://worlds/city/building_facade.gdshader")

## O núcleo: lado (m) e espessura das paredes.
const CORE_SIZE: float = 6.0
const CORE_WALL: float = 0.3
## O saguão: o piso (acima da praça, para cobrir as placas de pedra dela), o
## pé-direito (o mesmo térreo da fachada) e as aberturas para a praça.
const LOBBY_FLOOR: float = 0.06
const LOBBY_HEIGHT: float = 3.6
const OPENING_HEIGHT: float = 3.0
## As aberturas, em x' (na face z' = 3) e em z' (na face x' = 3): de, até.
const FRONT_OPENING: Vector2 = Vector2(-2.1, 2.1)
const SIDE_OPENING: Vector2 = Vector2(-0.6, 2.1)
## A cabine de baixo: o meio dela em (x', z'), de costas para a parede do fundo
## e com a porta virada para a abertura da frente.
const LOBBY_CAB: Vector2 = Vector2(-1.5, -1.78)
## Embaixo da sala: o forro (m) e o revestimento das paredes dela (espessura e
## folga até a parede da casa). A mureta do telhado passa o teto por PARAPET.
const SOFFIT: float = 0.1
const CLADDING: float = 0.1
const CLADDING_GAP: float = 0.02
const PARAPET: float = 0.5
## O patamar (no espaço da casa): de x = ANNEX_WEST até a face leste do
## revestimento, e de z = a parede da casa até ANNEX_SOUTH; o pé-direito e a
## espessura das paredes dele.
const ANNEX_WEST: float = 1.0
const ANNEX_SOUTH: float = 6.26
const ANNEX_HEIGHT: float = 2.7
const ANNEX_WALL: float = 0.12
## A cabine de cima (no espaço da casa): o meio dela, virada para +X (a porta
## da cabine olha a porta da casa).
const ANNEX_CAB: Vector2 = Vector2(2.06, 5.04)
## O corrimão do patamar (altura do meio, m).
const HANDRAIL_HEIGHT: float = 0.9
## Os nomes dos andares no painel do elevador (a sala fica a ~30 m: o 10º).
const LOBBY_LABEL: String = "T"
const HOME_LABEL: String = "10"
## O néon "CASA": âmbar, a luz de casa (o marco "Casa" do mapa usa a mesma cor).
const NEON_COLOR: Color = Color("FFB347")
const SIGN_TEXT_HEIGHT: float = 1.4
const SIGN_FONT_SIZE: int = 128
const PLATE_COLOR: Color = Color("16181D")
## O estilo da parede (um dos CityBuilding.WALL_STYLES) e o tom do vidro.
const WALL_STYLE: int = 1
const GLASS_COLOR: int = 2
## A luz da sala vista de fora: o vidro de fora acende à noite (quente, como as
## janelas dos prédios).
const LIT_COLOR: Color = Color(1.0, 0.78, 0.5)
const WINDOW_NIGHT_ENERGY: float = 1.6
## As luzes do saguão e do patamar (sem sombra): de dia e de noite.
const LAMP_COLOR: Color = Color(1.0, 0.84, 0.62)
const LAMP_DAY: float = 0.5
const LAMP_NIGHT: float = 1.4
## No saguão, à noite, a luz é bem mais forte e cai menos com a distância
## (23.10): as paredes são escuras, e com a do patamar só a luminária aparecia.
## O patamar fica com a de sempre: mais claro que isso, o olho fecha e a sala,
## vista pela porta, escurece.
const LOBBY_NIGHT: float = 7.0
const LOBBY_ATTENUATION: float = 0.5

## Onde a casa está (o endereço "torre"), preenchido antes de entrar na cena.
var home_place: Transform3D = Transform3D.IDENTITY

## O canto da praça (-1 ou 1 em x e em z).
var _sx: float = 1.0
var _sz: float = 1.0
var _upper: Node3D
var _elevator: Elevator
var _core_material: ShaderMaterial
var _crown_material: ShaderMaterial
var _window_material: StandardMaterial3D
var _neon: Label3D
var _strip_material: StandardMaterial3D
var _lamps: Array[OmniLight3D] = []
var _lamp_panel_material: StandardMaterial3D


func _ready() -> void:
	add_to_group("city_night")
	_sx = signf(home_place.origin.x) if absf(home_place.origin.x) > 0.01 else -1.0
	_sz = signf(home_place.origin.z) if absf(home_place.origin.z) > 0.01 else 1.0
	position = Vector3(home_place.origin.x, 0.0, home_place.origin.z)
	_core_material = _make_facade(core_height(), Vector2(0.5, 0.56), LOBBY_HEIGHT)
	_crown_material = _make_facade(home_place.origin.y + Home.ROOM_SIZE.y + Home.WALL_THICKNESS + PARAPET, Vector2.ZERO, 0.0)
	_build_core()
	_build_lobby()
	_upper = Node3D.new()
	_upper.name = "Upper"
	_upper.transform = Transform3D(home_place.basis, home_place.origin - position)
	add_child(_upper)
	_build_crown()
	_build_window()
	_build_sign()
	_build_annex()
	_build_rain_roofs()
	_elevator = Elevator.new()
	_elevator.name = "Elevator"
	add_child(_elevator)
	var upper_cab := _upper.transform * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(ANNEX_CAB.x, 0.0, ANNEX_CAB.y))
	_elevator.setup(_lobby_cab_place(), upper_cab, LOBBY_LABEL, HOME_LABEL)
	set_night(0.0)


# --- Para quem usa (a cidade) e para quem testa -----------------------------------

## A altura do núcleo: até o forro embaixo da sala.
func core_height() -> float:
	return home_place.origin.y - Home.WALL_THICKNESS - SOFFIT


func get_elevator() -> Elevator:
	return _elevator


## O retângulo (x, z do mundo) que o núcleo ocupa no chão.
func core_rect() -> Rect2:
	var half := CORE_SIZE / 2.0
	return Rect2(position.x - half, position.z - half, CORE_SIZE, CORE_SIZE)


## O ponto está no patamar (ou na cabine de cima, que fica nele)?
func holds_upper(point: Vector3) -> bool:
	var local := _upper.global_transform.affine_inverse() * point
	return local.x >= ANNEX_WEST and local.x <= _crown_half().x and local.z >= _room_half().y \
			and local.z <= ANNEX_SOUTH and local.y >= -0.5 and local.y <= ANNEX_HEIGHT + 0.5


## A entrada do saguão: no chão, no meio da abertura da frente, com o -Z
## olhando para fora (para a praça). É o "endereço" da torre no mapa.
func get_entrance() -> Transform3D:
	var spot := to_global(_core(0.0, 0.0, CORE_SIZE / 2.0))
	var out := Vector3(0.0, 0.0, -_sz)
	return Transform3D(Basis.looking_at(out), spot)


## Os trechos da praça que a roda de amigos evita ([de, até], no mundo): as
## quatro faces do núcleo e o meio dele.
func reserved_segments() -> Array[Array]:
	var half := CORE_SIZE / 2.0
	var corners: Array[Vector3] = []
	for c: Vector2 in [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]:
		corners.append(position + Vector3(c.x, 0.0, c.y))
	var segments: Array[Array] = []
	for i in 4:
		segments.append([corners[i], corners[(i + 1) % 4]])
	segments.append([position, position])
	return segments


## O néon "CASA" (para os testes e o mapa).
func get_neon() -> Label3D:
	return _neon


## O vidro de fora da janela da casa (aceso à noite).
func get_window_glow() -> float:
	return _window_material.emission_energy_multiplier


func get_lobby_light() -> OmniLight3D:
	return _lamps[0]


## 0 = dia, 1 = noite: as janelas e o néon da fachada (o mesmo critério do
## CityBuilding), o vidro da casa, o néon "CASA" e as luzes do saguão e do patamar.
func set_night(night: float) -> void:
	var amount := clampf(night, 0.0, 1.0)
	var smooth_night := smoothstep(0.15, 0.85, amount)
	var all_on := DayNight.night_amount(CityBuilding.WINDOWS_ALL_ON_HOUR)
	for material: ShaderMaterial in [_core_material, _crown_material]:
		material.set_shader_parameter("night", smooth_night)
		material.set_shader_parameter("windows_on", clampf(amount / all_on, 0.0, 1.0))
	var on := smoothstep(0.3, 0.8, amount)  # acende junto com os postes
	_window_material.emission_energy_multiplier = WINDOW_NIGHT_ENERGY * on
	_strip_material.emission_energy_multiplier = CityDecor.neon_energy(amount)
	# O texto não recebe luz (Label3D): de dia o tubo apagado; à noite o glow.
	var glow := lerpf(0.55, 1.8, amount)
	_neon.modulate = Color(NEON_COLOR.r * glow, NEON_COLOR.g * glow, NEON_COLOR.b * glow)
	for lamp in _lamps:
		lamp.light_energy = lerpf(LAMP_DAY, LAMP_NIGHT, on)
	get_lobby_light().light_energy = lerpf(LAMP_DAY, LOBBY_NIGHT, on)
	_lamp_panel_material.emission_energy_multiplier = lerpf(1.0, 1.6, on)


# --- O núcleo e o saguão ---------------------------------------------------------

## Um ponto do núcleo (x', y, z') no espaço da torre.
func _core(x: float, y: float, z: float) -> Vector3:
	return Vector3(-_sx * x, y, -_sz * z)


## Uma caixa do núcleo entre dois cantos (x', y, z'), com ou sem colisão.
func _core_box(parent: Node3D, from: Vector3, to: Vector3, material: Material, body: StaticBody3D = null) -> void:
	var center := _core((from.x + to.x) / 2.0, (from.y + to.y) / 2.0, (from.z + to.z) / 2.0)
	var box_size := (to - from).abs()
	_mesh(parent, box_size, center, material)
	if body != null:
		_shape(body, box_size, center)


## As quatro paredes, do chão até embaixo da sala, com as aberturas do saguão
## nas duas faces viradas para o centro da praça (x' = 3 e z' = 3), e a tampa.
func _build_core() -> void:
	var body := StaticBody3D.new()
	body.name = "CoreBody"
	add_child(body)
	var h := core_height()
	var half := CORE_SIZE / 2.0
	var inner := half - CORE_WALL
	var m := _core_material
	# O fundo (z' = -3) e o lado de fora (x' = -3), inteiros.
	_core_box(self, Vector3(-half, 0.0, -half), Vector3(half, h, -inner), m, body)
	_core_box(self, Vector3(-half, 0.0, -inner), Vector3(-inner, h, inner), m, body)
	# A frente (z' = 3): os pilares e, em cima da abertura, a parede.
	_core_box(self, Vector3(-half, 0.0, inner), Vector3(FRONT_OPENING.x, OPENING_HEIGHT, half), m, body)
	_core_box(self, Vector3(FRONT_OPENING.y, 0.0, inner), Vector3(half, OPENING_HEIGHT, half), m, body)
	_core_box(self, Vector3(-half, OPENING_HEIGHT, inner), Vector3(half, h, half), m, body)
	# O lado (x' = 3): idem.
	_core_box(self, Vector3(inner, 0.0, -inner), Vector3(half, OPENING_HEIGHT, SIDE_OPENING.x), m, body)
	_core_box(self, Vector3(inner, 0.0, SIDE_OPENING.y), Vector3(half, OPENING_HEIGHT, inner), m, body)
	_core_box(self, Vector3(inner, OPENING_HEIGHT, -inner), Vector3(half, h, inner), m, body)
	# A tampa (só aparece se a sala, girada, deixar um canto do núcleo de fora).
	_core_box(self, Vector3(-half, h - 0.1, -half), Vector3(half, h, half), m)


## O saguão: o piso, o forro, a luz e o lugar da cabine de baixo.
func _build_lobby() -> void:
	var body := StaticBody3D.new()
	body.name = "LobbyBody"
	add_child(body)
	var half := CORE_SIZE / 2.0
	var inner := half - CORE_WALL
	var floor_material := CityDecor.pbr_material("Tiles139", 2.0, Color(0.42, 0.4, 0.38))
	_core_box(self, Vector3(-half, 0.0, -half), Vector3(half, LOBBY_FLOOR, half), floor_material, body)
	var ceiling := CityDecor.pbr_material("Concrete034", 2.0, Color(0.55, 0.55, 0.56))
	_core_box(self, Vector3(-inner, LOBBY_HEIGHT, -inner), Vector3(inner, LOBBY_HEIGHT + 0.2, inner), ceiling)
	_add_lamp(self, _core(0.5, LOBBY_HEIGHT - 0.3, 0.5), 7.0)
	get_lobby_light().omni_attenuation = LOBBY_ATTENUATION
	_mesh(self, Vector3(1.4, 0.03, 1.4), _core(0.5, LOBBY_HEIGHT - 0.015, 0.5), _lamp_panel())


## A cabine de baixo, no espaço da torre: a porta (o +Z dela) olha a abertura
## da frente (z' para o centro da praça).
func _lobby_cab_place() -> Transform3D:
	var basis := Basis(Vector3.UP, 0.0 if _sz < 0.0 else PI)
	return Transform3D(basis, _core(LOBBY_CAB.x, LOBBY_FLOOR + 0.01, LOBBY_CAB.y))


# --- Em volta da sala (no espaço da casa) ------------------------------------------

## Metade da sala por fora (x, z): as paredes da casa.
func _room_half() -> Vector2:
	return Vector2(Home.ROOM_SIZE.x / 2.0 + Home.WALL_THICKNESS, Home.ROOM_SIZE.z / 2.0 + Home.WALL_THICKNESS)


## Metade do revestimento por fora (x, z).
func _crown_half() -> Vector2:
	return _room_half() + Vector2.ONE * (CLADDING_GAP + CLADDING)


## Uma caixa no espaço da casa entre dois cantos, com ou sem colisão.
func _upper_box(from: Vector3, to: Vector3, material: Material, body: StaticBody3D = null) -> MeshInstance3D:
	var center := (from + to) / 2.0
	var box_size := (to - from).abs()
	var mesh := _mesh(_upper, box_size, center, material)
	if body != null:
		_shape(body, box_size, center)
	return mesh


## Uma parede do revestimento (no plano z = "z", de x0 a x1, do forro ao topo
## da mureta), com um vão (x de, até; y de, até) ou sem (hole = Rect2()).
func _clad_x_wall(z: float, x0: float, x1: float, hole: Rect2) -> void:
	var bottom := -Home.WALL_THICKNESS - SOFFIT
	var top := Home.ROOM_SIZE.y + Home.WALL_THICKNESS + PARAPET
	var t := CLADDING / 2.0
	var m := _crown_material
	if hole.size == Vector2.ZERO:
		_upper_box(Vector3(x0, bottom, z - t), Vector3(x1, top, z + t), m)
		return
	var hx0 := hole.position.x
	var hx1 := hole.end.x
	var hy0 := hole.position.y
	var hy1 := hole.end.y
	_upper_box(Vector3(x0, bottom, z - t), Vector3(hx0, top, z + t), m)
	_upper_box(Vector3(hx1, bottom, z - t), Vector3(x1, top, z + t), m)
	if hy0 > bottom:
		_upper_box(Vector3(hx0, bottom, z - t), Vector3(hx1, hy0, z + t), m)
	_upper_box(Vector3(hx0, hy1, z - t), Vector3(hx1, top, z + t), m)


## O revestimento da sala: o forro embaixo, as quatro paredes (com o vão da
## janela e o da porta), a mureta e o telhado. Sem colisão: quem segura é a casa.
func _build_crown() -> void:
	var room := _room_half()
	var crown := _crown_half()
	var mid := room + Vector2.ONE * (CLADDING_GAP + CLADDING / 2.0)
	var m := _crown_material
	# O forro embaixo da sala (cobre o chão da casa, que fica na camada do interior).
	_upper_box(Vector3(-crown.x, -Home.WALL_THICKNESS - SOFFIT, -crown.y),
			Vector3(crown.x, -Home.WALL_THICKNESS, crown.y), m)
	var top := Home.ROOM_SIZE.y + Home.WALL_THICKNESS + PARAPET
	# Oeste e leste, de ponta a ponta no z.
	for side: float in [-1.0, 1.0]:
		_upper_box(Vector3(side * mid.x - CLADDING / 2.0, -Home.WALL_THICKNESS - SOFFIT, -crown.y),
				Vector3(side * mid.x + CLADDING / 2.0, top, crown.y), m)
	# Norte, com o vão da janela; sul, com o vão da porta.
	var window := Rect2(Home.WINDOW_LEFT, Home.WINDOW_SILL_Y, Home.WINDOW_SIZE.x, Home.WINDOW_SIZE.y)
	_clad_x_wall(-mid.y, -room.x - CLADDING_GAP, room.x + CLADDING_GAP, window)
	var door := Rect2(Home.DOOR_X - Home.DOOR_CLEAR_WIDTH / 2.0, 0.0, Home.DOOR_CLEAR_WIDTH, Home.DOOR_CLEAR_HEIGHT)
	_clad_x_wall(mid.y, -room.x - CLADDING_GAP, room.x + CLADDING_GAP, door)
	# O telhado, por cima do teto da casa e dentro da mureta.
	var roof_y := Home.ROOM_SIZE.y + Home.WALL_THICKNESS
	_upper_box(Vector3(-room.x - CLADDING_GAP, roof_y, -room.y - CLADDING_GAP),
			Vector3(room.x + CLADDING_GAP, roof_y + 0.1, room.y + CLADDING_GAP), m)


## O vidro de fora da janela da casa: um quadro virado para fora (de dentro ele
## não aparece: só tem a face de fora), escuro e liso de dia e aceso à noite (a
## luz da sala vista da praça), com os montantes nos mesmos lugares dos de dentro.
func _build_window() -> void:
	_window_material = StandardMaterial3D.new()
	_window_material.albedo_color = CityBuilding.GLASS_COLORS[GLASS_COLOR]
	_window_material.metallic = 0.6
	_window_material.roughness = 0.06
	_window_material.emission_enabled = true
	_window_material.emission = LIT_COLOR
	var glass := MeshInstance3D.new()
	glass.name = "WindowGlow"
	var quad := QuadMesh.new()
	quad.size = Home.WINDOW_SIZE
	glass.mesh = quad
	glass.material_override = _window_material
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var z := -_room_half().y - CLADDING_GAP - CLADDING / 2.0
	glass.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(Home.WINDOW_CENTER_X, Home.WINDOW_CENTER_Y, z))
	_upper.add_child(glass)
	var metal := _metal()
	var half := Home.WINDOW_SIZE / 2.0
	var panes := maxi(roundi(Home.WINDOW_SIZE.x / Home.WINDOW_PANE), 1)
	var face := z - 0.03
	for i in panes + 1:
		var x := Home.WINDOW_CENTER_X - half.x + i * Home.WINDOW_SIZE.x / panes
		_mesh(_upper, Vector3(0.06, Home.WINDOW_SIZE.y, 0.05), Vector3(x, Home.WINDOW_CENTER_Y, face), metal)
	for y: float in [-half.y, half.y, half.y - Home.WINDOW_TRANSOM]:
		_mesh(_upper, Vector3(Home.WINDOW_SIZE.x + 0.06, 0.06, 0.05), Vector3(Home.WINDOW_CENTER_X, Home.WINDOW_CENTER_Y + y, face), metal)


## O néon "CASA" no telhado, na beira da janela (de frente para a praça e para a
## montanha): uma placa grafite com as letras e um filete embaixo, como a do
## quiosque de antes e as placas dos bairros.
func _build_sign() -> void:
	var pixel_size := SIGN_TEXT_HEIGHT / SIGN_FONT_SIZE
	var text_width := HubFonts.SIGN.get_string_size("CASA", HORIZONTAL_ALIGNMENT_LEFT, -1, SIGN_FONT_SIZE).x * pixel_size
	var plate_size := Vector3(text_width + 1.0, SIGN_TEXT_HEIGHT + 0.5, 0.12)
	var roof_y := Home.ROOM_SIZE.y + Home.WALL_THICKNESS + 0.1
	var front_z := -_room_half().y + 0.3
	var plate_center := Vector3(Home.WINDOW_CENTER_X, roof_y + 0.6 + plate_size.y / 2.0, front_z + plate_size.z / 2.0)
	var plate_material := StandardMaterial3D.new()
	plate_material.albedo_color = PLATE_COLOR
	plate_material.metallic = 0.6
	plate_material.roughness = 0.4
	var plate := _mesh(_upper, plate_size, plate_center, plate_material)
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Os dois pés da placa, no telhado.
	for side: float in [-1.0, 1.0]:
		_mesh(_upper, Vector3(0.12, 0.6, 0.12), Vector3(plate_center.x + side * plate_size.x * 0.35, roof_y + 0.3, plate_center.z), _metal())
	_strip_material = StandardMaterial3D.new()
	_strip_material.albedo_color = NEON_COLOR
	_strip_material.emission_enabled = true
	_strip_material.emission = NEON_COLOR
	var strip := _mesh(_upper, Vector3(plate_size.x, 0.08, 0.05),
			Vector3(plate_center.x, plate_center.y - plate_size.y / 2.0 + 0.08, front_z - 0.03), _strip_material)
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_neon = Label3D.new()
	_neon.name = "Neon"
	_neon.text = "CASA"
	_neon.font = HubFonts.SIGN
	_neon.font_size = SIGN_FONT_SIZE
	_neon.pixel_size = pixel_size
	_neon.outline_size = 0
	_neon.double_sided = false
	# O Label3D olha para +Z: girado, ele lê de quem está no -Z (a praça).
	_neon.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(plate_center.x, plate_center.y + 0.06, front_z - 0.02))
	_upper.add_child(_neon)


## O patamar: o chão no nível da sala, as paredes, o teto, o corrimão e a luz.
## A cabine de cima fica nele (o Elevator a põe); a porta da casa dá para ele.
func _build_annex() -> void:
	var body := StaticBody3D.new()
	body.name = "LandingBody"
	_upper.add_child(body)
	var room := _room_half()
	var east := _crown_half().x
	var h := ANNEX_HEIGHT
	var w := ANNEX_WALL
	var m := _crown_material
	var floor_material := CityDecor.pbr_material("Tiles139", 2.0, Color(0.5, 0.47, 0.44))
	# O chão: encosta na parede da casa (sem vão) e fica no nível do chão da sala.
	_upper_box(Vector3(ANNEX_WEST, -Home.WALL_THICKNESS - SOFFIT, room.y), Vector3(east, 0.0, ANNEX_SOUTH), floor_material, body)
	var inner_north := _crown_half().y
	_upper_box(Vector3(ANNEX_WEST, 0.0, ANNEX_SOUTH - w), Vector3(east, h + 0.2, ANNEX_SOUTH), m, body)
	_upper_box(Vector3(east - w, 0.0, inner_north), Vector3(east, h + 0.2, ANNEX_SOUTH - w), m, body)
	_upper_box(Vector3(ANNEX_WEST, 0.0, inner_north), Vector3(ANNEX_WEST + w, h + 0.2, ANNEX_SOUTH - w), m, body)
	# O teto (o revestimento da sala não tem colisão; o teto do patamar tem).
	_upper_box(Vector3(ANNEX_WEST, h, room.y), Vector3(east, h + 0.2, ANNEX_SOUTH), m, body)
	# O corrimão (só aparência), nas paredes do sul e do leste.
	var rail := _metal()
	var landing_x := ANNEX_CAB.x + ElevatorCab.INTERIOR.z / 2.0 + 0.24
	_mesh(_upper, Vector3(east - w - landing_x, 0.04, 0.04), Vector3((landing_x + east - w) / 2.0, HANDRAIL_HEIGHT, ANNEX_SOUTH - w - 0.06), rail)
	_mesh(_upper, Vector3(0.04, 0.04, ANNEX_SOUTH - w - inner_north - 0.1), Vector3(east - w - 0.06, HANDRAIL_HEIGHT, (inner_north + ANNEX_SOUTH - w) / 2.0), rail)
	var lamp_spot := Vector3((landing_x + east) / 2.0, h - 0.02, (inner_north + ANNEX_SOUTH) / 2.0)
	_mesh(_upper, Vector3(0.8, 0.03, 0.8), lamp_spot, _lamp_panel())
	_add_lamp(_upper, lamp_spot - Vector3(0.0, 0.3, 0.0), 4.5)


## A chuva para no telhado também aqui (Fase 23.6): o núcleo (o saguão e o poço
## do elevador) e o patamar têm teto, e a chuva que cai lá fora não pode
## atravessá-lo. Uma caixa de colisão das partículas em cada um, do tamanho de
## cada um por fora (a da sala é da própria casa).
func _build_rain_roofs() -> void:
	var core := GPUParticlesCollisionBox3D.new()
	core.name = "CoreRainRoof"
	core.size = Vector3(CORE_SIZE, core_height(), CORE_SIZE)
	core.position = Vector3(0.0, core_height() / 2.0, 0.0)
	add_child(core)
	var room := _room_half()
	var east := _crown_half().x
	var low := -Home.WALL_THICKNESS - SOFFIT
	var high := ANNEX_HEIGHT + 0.2
	var landing := GPUParticlesCollisionBox3D.new()
	landing.name = "LandingRainRoof"
	landing.size = Vector3(east - ANNEX_WEST, high - low, ANNEX_SOUTH - room.y)
	landing.position = Vector3((east + ANNEX_WEST) / 2.0, (high + low) / 2.0, (ANNEX_SOUTH + room.y) / 2.0)
	_upper.add_child(landing)


# --- Peças --------------------------------------------------------------------

## A fachada (o critério do CityBuilding._make_walls_material): a textura do
## estilo, um toque da cor do néon, o térreo escuro, o vidro e o néon. "windows"
## = a parte vidro da célula (zero = sem janelas: o revestimento da sala).
func _make_facade(height: float, windows: Vector2, ground_floor: float) -> ShaderMaterial:
	var style: Dictionary = CityBuilding.WALL_STYLES[WALL_STYLE]
	var textures := CityDecor.pbr_textures(style["folder"])
	var material := ShaderMaterial.new()
	material.shader = FACADE_SHADER
	material.set_shader_parameter("wall_albedo", textures["albedo"])
	material.set_shader_parameter("wall_normal", textures["normal"])
	material.set_shader_parameter("wall_roughness", textures["roughness"])
	material.set_shader_parameter("texture_size", style["meters"])
	material.set_shader_parameter("wall_tint", (style["tint"] as Color).lerp(NEON_COLOR, 0.1))
	var base := CityDecor.pbr_textures(CityBuilding.BASE_FOLDER)
	material.set_shader_parameter("base_albedo", base["albedo"])
	material.set_shader_parameter("base_normal", base["normal"])
	material.set_shader_parameter("base_roughness", base["roughness"])
	material.set_shader_parameter("base_tint", CityBuilding.BASE_TINT)
	material.set_shader_parameter("glass_color", CityBuilding.GLASS_COLORS[GLASS_COLOR])
	material.set_shader_parameter("neon_color", NEON_COLOR)
	material.set_shader_parameter("building_height", height)
	material.set_shader_parameter("ground_floor_height", ground_floor)
	material.set_shader_parameter("seed", 23.0)
	material.set_shader_parameter("window_fraction", windows)
	return material


func _metal() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = CityBuilding.DARK_METAL
	material.metallic = 0.8
	material.roughness = 0.35
	return material


## O painel aceso do teto (o mesmo material no saguão e no patamar).
func _lamp_panel() -> StandardMaterial3D:
	if _lamp_panel_material == null:
		_lamp_panel_material = StandardMaterial3D.new()
		_lamp_panel_material.albedo_color = LAMP_COLOR
		_lamp_panel_material.emission_enabled = true
		_lamp_panel_material.emission = LAMP_COLOR
	return _lamp_panel_material


## Uma luz pequena, sem sombra (barata), na camada da cidade.
func _add_lamp(parent: Node3D, at: Vector3, light_range: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.name = "Lamp%d" % _lamps.size()
	lamp.light_color = LAMP_COLOR
	lamp.omni_range = light_range
	lamp.omni_attenuation = 1.2
	lamp.position = at
	parent.add_child(lamp)
	_lamps.append(lamp)


func _mesh(parent: Node3D, box_size: Vector3, center: Vector3, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = center
	parent.add_child(mesh)
	return mesh


func _shape(body: StaticBody3D, box_size: Vector3, center: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = box_size
	shape.shape = box
	shape.position = center
	body.add_child(shape)
