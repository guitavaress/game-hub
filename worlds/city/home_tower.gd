class_name HomeTower
extends Node3D
## A TORRE DO RELÓGIO / TORRE DA CASA (Fase 23.4; pedra, relógios e separação da casa na 28.6):
## o marco do sul do centro, sempre no lugar que o CenterPlan diz ((0, 0, 22)), com a porta de
## madeira em arco e a janela da sala viradas para o norte (a praça, a vila e o castelo).
##
## A torre existe com qualquer tema (loft ou cabana). É cenário da cidade (regra 2): a sala
## continua sendo da Home, e a torre veste o prédio por fora:
##   - NÚCLEO DE PEDRA (6 x 6 m), com cintas, cantoneiras, janelinhas em arco que acendem ao
##     anoitecer, os quatro relógios (TowerClock) e mísulas em degraus segurando o alto;
##   - TÉRREO: porta dupla de madeira em arco com maçanetas à altura da mão (Pronto para VR),
##     saguão iluminado e a cabine de baixo do elevador;
##   - COROA E TELHADO: revestimento de pedra em volta da sala (a 30 m), vidro de fora da janela
##     (sempre aceso à noite), ameias de pedra, telhado de telha em quatro águas e pináculo;
##   - PATAMAR: anexo de pedra na parede da porta da sala, apoiado em mísulas, com a cabine de
##     cima do elevador e corrimão.
##
## Quando o endereço da casa NÃO é a torre (ex.: a cabana na montanha):
##   - a torre continua de pé com o relógio funcionando e a janela da sala acesa à noite;
##   - a porta do térreo fica fechada e trancada, com a plaquinha "A casa está na montanha";
##   - o elevador fica travado (não viaja).
##
## Convenção: a origem fica no chão, no meio do núcleo; o -Z é a frente (norte, para a fonte),
## alinhado ao giro de home_place. O patamar e a coroa ficam no espaço de _upper (a sala).

## O núcleo: lado (m) e espessura das paredes.
const CORE_SIZE: float = CenterPlan.TOWER_SIZE
const CORE_WALL: float = 0.3
## O saguão: soleira acima do piso de pedra da praça, pé-direito e vão da porta em arco.
const LOBBY_FLOOR: float = 0.06
const LOBBY_HEIGHT: float = 3.6
const ARCH_SPRING_Y: float = 2.2
const OPENING_HEIGHT: float = 3.3
## O vão da porta da frente, em x (face norte, z = -3): 2,2 m livres.
const FRONT_OPENING: Vector2 = Vector2(-1.1, 1.1)
## A porta dupla de madeira em arco: altura da maçaneta (Pronto para VR), abertura e alcance.
const DOOR_HANDLE_HEIGHT: float = 1.05
const DOOR_OPEN_ANGLE: float = deg_to_rad(95.0)
const DOOR_OPEN_SECONDS: float = 0.45
const DOOR_THICKNESS: float = 0.08
const DOOR_HINGE_Z: float = -CORE_SIZE / 2.0 + 0.16
## Texto exibido na plaquinha e no elevador quando a casa mora na montanha.
const AWAY_TEXT: String = "A casa está na montanha"
## A cabine de baixo: no fundo do saguão, virada para a porta norte (-Z).
const LOBBY_CAB: Vector2 = Vector2(-1.5, 1.78)
## Altura do centro dos quatro relógios (m).
const CLOCK_HEIGHT: float = 21.6
## Embaixo da sala: forro, revestimento e mureta das ameias.
const SOFFIT: float = 0.1
const CLADDING: float = 0.1
const CLADDING_GAP: float = 0.02
const PARAPET: float = 0.5
## O patamar (no espaço da casa): preso à parede sul (+Z) da sala.
const ANNEX_WEST: float = 1.0
const ANNEX_SOUTH: float = 6.26
const ANNEX_HEIGHT: float = 2.7
const ANNEX_WALL: float = 0.12
const ANNEX_CAB: Vector2 = Vector2(2.06, 5.04)
const HANDRAIL_HEIGHT: float = 0.9
## Nomes dos andares no painel do elevador (a sala fica a 30 m: 10º andar).
const LOBBY_LABEL: String = "T"
const HOME_LABEL: String = "10"
## Cor âmbar quente usada pelo marco "Casa" no mapa (mantida para consistência visual).
const NEON_COLOR: Color = Color("FFB347")
## Caixilho externo da janela da sala: 5 mm à frente do vidro de fora.
const WINDOW_FRAME_GAP: float = CLADDING / 2.0 + 0.005
## Luz da sala vista da praça à noite (vidro de fora da janela).
const LIT_COLOR: Color = Color(1.0, 0.78, 0.5)
const WINDOW_NIGHT_ENERGY: float = 1.65
## Brilho das janelinhas do fuste (dia, noite), igual ao do Center.
const SHAFT_WINDOW_LIT: Vector2 = Vector2(0.14, 1.45)
const SHAFT_WINDOW_DIM: Vector2 = Vector2(0.02, 0.10)
## Luzes do saguão, do patamar e da entrada (quentes, sem sombra).
const LAMP_COLOR: Color = Color(1.0, 0.80, 0.54)
const LAMP_DAY: float = 0.45
const LAMP_NIGHT: float = 1.4
const LOBBY_NIGHT: float = 5.5
const LOBBY_ATTENUATION: float = 0.6
const ENTRY_LIGHT_NIGHT: float = 2.2
const LAMP_FADE_BEGIN: float = VillageHouse.LIGHT_FADE_BEGIN
const LAMP_FADE_LENGTH: float = VillageHouse.LIGHT_FADE_LENGTH

## Onde a casa fica quando está na torre (preenchido antes de entrar na cena).
var home_place: Transform3D = Transform3D.IDENTITY
## O relógio da cidade (preenchido antes de entrar na cena, para os quatro mostradores).
var day_night: DayNight

var _home_here: bool = true
var _upper: Node3D
var _elevator: Elevator
var _clock: TowerClock
var _stone_material: StandardMaterial3D
var _crown_material: StandardMaterial3D
var _trim_material: StandardMaterial3D
var _wood_material: StandardMaterial3D
var _window_material: StandardMaterial3D
var _shaft_glass_lit: ShaderMaterial
var _shaft_glass_dim: ShaderMaterial
var _lantern_glass_material: StandardMaterial3D
var _lamps: Array[OmniLight3D] = []
var _entry_lamp: OmniLight3D
var _lamp_panel_material: StandardMaterial3D
var _left_leaf: AnimatableBody3D
var _right_leaf: AnimatableBody3D
var _door_handles: Array[Node3D] = []
var _away_plaque: Node3D
var _away_label: Label3D
var _door_target_area: GroundDoorTarget
var _door_sound: AudioStreamPlayer3D
var _door_open: float = 0.0
var _door_target: float = 0.0
var _passing_player: Node3D
var _night: float = 0.0
var _windows: float = 0.0
var _top_y: float = CenterPlan.TOWER_HEIGHT


## Alvo do raio do olhar na porta fechada: mostra o aviso "A casa está na montanha".
class GroundDoorTarget extends Area3D:
	var tower: HomeTower

	func get_look_info() -> Dictionary:
		if tower == null or tower.is_home_here():
			return {}
		return {"title": "Torre do relógio", "detail": HomeTower.AWAY_TEXT}

	func interact(_player: Node) -> void:
		pass


func _ready() -> void:
	add_to_group("city_night")
	add_to_group("city_windows")
	position = Vector3(home_place.origin.x, 0.0, home_place.origin.z)
	var forward := -home_place.basis.z
	var yaw := atan2(-forward.x, -forward.z) if Vector2(forward.x, forward.z).length_squared() > 0.0001 else 0.0
	basis = Basis(Vector3.UP, yaw)
	_init_materials()

	var has_shaft := core_height() > 1.0
	if has_shaft:
		_build_core()
		_build_lobby()
		_build_ground_door()
		_build_shaft_details()
		_build_clock()

	_upper = Node3D.new()
	_upper.name = "Upper"
	_upper.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, home_place.origin.y, 0.0))
	add_child(_upper)
	_build_crown()
	_build_window()
	if has_shaft:
		_build_annex()
		_build_crenellations_and_roof()
		_build_rain_roofs()
		_elevator = Elevator.new()
		_elevator.name = "Elevator"
		add_child(_elevator)
		var upper_cab := _upper.transform * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(ANNEX_CAB.x, 0.0, ANNEX_CAB.y))
		_elevator.setup(_lobby_cab_place(), upper_cab, LOBBY_LABEL, HOME_LABEL)
	set_home_here(_home_here)
	set_night(_night)
	set_windows(_windows)


# --- Para quem usa (a cidade) e para quem testa -----------------------------------

## A altura do núcleo de pedra: do chão até embaixo da sala.
func core_height() -> float:
	return home_place.origin.y - Home.WALL_THICKNESS - SOFFIT


## Altura do topo (ponta do pináculo do telhado), no mundo.
func get_top_y() -> float:
	return global_position.y + _top_y


func get_elevator() -> Elevator:
	return _elevator


func get_clock() -> TowerClock:
	return _clock


func is_home_here() -> bool:
	return _home_here


## Liga ou desliga o papel de entrada da casa: quando false (casa na montanha), a porta
## fecha com a plaquinha, o elevador para e trava, mas a torre, o relógio e a janela
## acesa à noite continuam funcionando.
func set_home_here(here: bool) -> void:
	_home_here = here
	if _away_plaque != null:
		_away_plaque.visible = not _home_here
	if _door_target_area != null:
		_door_target_area.collision_layer = 0 if _home_here else 4
		_door_target_area.monitorable = not _home_here
	if not _home_here:
		_door_target = 0.0
		_door_open = 0.0
		if _left_leaf != null and _right_leaf != null:
			_apply_ground_door()
		_clear_pass_through()
		if _elevator != null:
			_elevator.cancel()
			_elevator.locked_reason = AWAY_TEXT
	else:
		if _elevator != null and _elevator.locked_reason == AWAY_TEXT:
			_elevator.locked_reason = ""


## O retângulo (x, z do mundo) que o núcleo ocupa no chão.
func core_rect() -> Rect2:
	var half := CORE_SIZE / 2.0
	return Rect2(position.x - half, position.z - half, CORE_SIZE, CORE_SIZE)


## O ponto está no saguão do térreo (incluindo a cabine de baixo e, com a casa aqui, a soleira)?
func holds_lobby(point: Vector3) -> bool:
	var local := to_local(point)
	var half := CORE_SIZE / 2.0
	if local.y < -0.5 or local.y > LOBBY_HEIGHT + 0.5:
		return false
	if absf(local.x) <= half and absf(local.z) <= half:
		return true
	return _home_here and local.x >= FRONT_OPENING.x and local.x <= FRONT_OPENING.y \
			and local.z >= -half - 0.30 and local.z <= -half


## O ponto está no patamar (ou na cabine de cima, que fica nele, incluindo o batente da porta)?
func holds_upper(point: Vector3) -> bool:
	if _upper == null:
		return false
	var local := _upper.global_transform.affine_inverse() * point
	return local.x >= ANNEX_WEST and local.x <= _crown_half().x and local.z >= Home.ROOM_SIZE.z / 2.0 \
			and local.z <= ANNEX_SOUTH and local.y >= -0.5 and local.y <= ANNEX_HEIGHT + 0.5


## O ponto está dentro de qualquer parte privada da torre (saguão, elevador ou patamar)?
func holds_interior(point: Vector3) -> bool:
	return holds_lobby(point) or holds_upper(point)


## A entrada do térreo: no chão, no meio da porta de madeira, com o -Z olhando para a praça.
func get_entrance() -> Transform3D:
	var spot := to_global(Vector3(0.0, 0.0, -CORE_SIZE / 2.0))
	return Transform3D(global_basis, spot)


## Os trechos da praça que a roda de amigos evita ([de, até], no mundo): as quatro faces
## do núcleo e o meio dele.
func reserved_segments() -> Array[Array]:
	var half := CORE_SIZE / 2.0
	var corners: Array[Vector3] = []
	for c: Vector2 in [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]:
		corners.append(to_global(Vector3(c.x, 0.0, c.y)))
	var segments: Array[Array] = []
	for i in 4:
		segments.append([corners[i], corners[(i + 1) % 4]])
	segments.append([position, position])
	return segments


## O vidro de fora da janela da casa (aceso à noite, em qualquer tema).
func get_window_glow() -> float:
	return _window_material.emission_energy_multiplier if _window_material != null else 0.0


## Brilho atual das janelinhas acesas do fuste (para testes do anoitecer).
func get_shaft_window_glow() -> float:
	return float(_shaft_glass_lit.get_shader_parameter("glow")) if _shaft_glass_lit != null else 0.0


func get_lobby_light() -> OmniLight3D:
	return _lamps[0] if not _lamps.is_empty() else null


func get_away_plaque() -> Label3D:
	return _away_label


func get_ground_door_amount() -> float:
	return _door_open


func get_ground_door_handles() -> Array[Node3D]:
	return _door_handles


## 0 = dia, 1 = noite: acende o vidro da sala, o relógio, as janelinhas e as luzes.
func set_night(night: float) -> void:
	_night = clampf(night, 0.0, 1.0)
	var on := smoothstep(0.3, 0.8, _night)
	if _window_material != null:
		_window_material.emission_energy_multiplier = WINDOW_NIGHT_ENERGY * on
	if _clock != null:
		_clock.set_night(_night)
	for lamp in _lamps:
		lamp.light_energy = lerpf(LAMP_DAY, LAMP_NIGHT, on)
	var lobby := get_lobby_light()
	if lobby != null:
		lobby.light_energy = lerpf(LAMP_DAY, LOBBY_NIGHT, on)
	if _entry_lamp != null:
		_entry_lamp.light_energy = ENTRY_LIGHT_NIGHT * on
		_entry_lamp.visible = on > 0.01
	if _lamp_panel_material != null:
		_lamp_panel_material.emission_energy_multiplier = lerpf(1.0, 1.6, on)
	if _lantern_glass_material != null:
		_lantern_glass_material.emission_energy_multiplier = lerpf(0.4, 5.0, on)
	_apply_shaft_windows()


## As janelinhas do fuste acendem no fim da tarde, junto com as do centro e dos prédios.
func set_windows(amount: float) -> void:
	_windows = clampf(amount, 0.0, 1.0)
	_apply_shaft_windows()


func _apply_shaft_windows() -> void:
	if _shaft_glass_lit == null or _shaft_glass_dim == null:
		return
	var evening := maxf(_night, _windows * 0.8)
	_shaft_glass_lit.set_shader_parameter("glow", lerpf(SHAFT_WINDOW_LIT.x, SHAFT_WINDOW_LIT.y, evening))
	_shaft_glass_dim.set_shader_parameter("glow", lerpf(SHAFT_WINDOW_DIM.x, SHAFT_WINDOW_DIM.y, evening))


# --- A porta dupla de madeira abrindo e fechando ----------------------------------

func _physics_process(delta: float) -> void:
	if _left_leaf == null or _right_leaf == null:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var want_open := _home_here and _player_near_ground_door(player)
	var target := 1.0 if want_open else 0.0
	if target != _door_target:
		_door_target = target
		if target > 0.0 and _door_open == 0.0:
			_play_door_sound(Home.DOOR_OPEN_SOUND)
	if _door_open != _door_target:
		var before := _door_open
		_door_open = move_toward(_door_open, _door_target, delta / DOOR_OPEN_SECONDS)
		_apply_ground_door()
		var slam_at := Home.DOOR_SLAM_LEAD / DOOR_OPEN_SECONDS
		if _door_target == 0.0 and before > slam_at and _door_open <= slam_at:
			_play_door_sound(Home.DOOR_CLOSE_SOUND)
	_update_door_passage(player, want_open)


func _player_near_ground_door(player: Node3D) -> bool:
	if player == null:
		return false
	var local := to_local(player.global_position)
	# Da praça (2,8 m à frente da porta) até a frente da cabine no saguão (z <= +1,2 m).
	return absf(local.x) <= 1.85 and local.z >= -CORE_SIZE / 2.0 - 2.8 and local.z <= 1.2 \
			and local.y >= -0.5 and local.y <= LOBBY_HEIGHT


func _apply_ground_door() -> void:
	var eased := smoothstep(0.0, 1.0, _door_open)
	var angle := DOOR_OPEN_ANGLE * eased
	# Folha esquerda (+X a partir da dobradiça) gira -angle para entrar em +Z; direita gira +angle.
	_left_leaf.rotation.y = -angle
	_right_leaf.rotation.y = angle


## Enquanto a porta está abrindo para o jogador entrar ou sair, ele não esbarra na folha.
## Fechada ou com a casa na montanha, a colisão segura firme.
func _update_door_passage(player: Node3D, opening: bool) -> void:
	if not opening or not _home_here:
		_clear_pass_through()
		return
	if _passing_player == null and player != null and player.has_method("pass_through"):
		player.pass_through(_left_leaf, true)
		player.pass_through(_right_leaf, true)
		_passing_player = player


func _clear_pass_through() -> void:
	if _passing_player != null:
		if is_instance_valid(_passing_player) and _passing_player.has_method("pass_through"):
			_passing_player.pass_through(_left_leaf, false)
			_passing_player.pass_through(_right_leaf, false)
		_passing_player = null


func _play_door_sound(stream: AudioStream) -> void:
	if _door_sound != null:
		_door_sound.stream = stream
		_door_sound.play()


# --- O núcleo de pedra e o saguão -------------------------------------------------

func _init_materials() -> void:
	_stone_material = _triplanar("PavingStones070", 2.4, Color(0.92, 0.85, 0.76), 0.88)
	_crown_material = _triplanar("PavingStones070", 2.4, Color(0.98, 0.92, 0.83), 0.88)
	_trim_material = _triplanar("Concrete048", 1.8, Color(0.86, 0.78, 0.66), 0.82)
	_wood_material = _triplanar("Wood049", 1.2, Color(0.46, 0.31, 0.19), 0.72)
	_shaft_glass_lit = VillageHouse.window_glass()
	_shaft_glass_dim = VillageHouse.window_glass()
	_lantern_glass_material = StandardMaterial3D.new()
	_lantern_glass_material.albedo_color = Color(0.5, 0.32, 0.14)
	_lantern_glass_material.emission_enabled = true
	_lantern_glass_material.emission = CenterKit.LAMP_COLOR
	_lantern_glass_material.emission_energy_multiplier = 0.4


func _triplanar(folder: String, meters: float, tint: Color, rough: float) -> StandardMaterial3D:
	var mat := CityDecor.pbr_material(folder, meters, tint).duplicate() as StandardMaterial3D
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE / meters
	mat.roughness = rough
	return mat


func _core_box(parent: Node3D, from: Vector3, to: Vector3, material: Material, body: StaticBody3D = null) -> MeshInstance3D:
	var center := (from + to) / 2.0
	var box_size := (to - from).abs()
	var mesh := _mesh(parent, box_size, center, material)
	if body != null:
		_shape(body, box_size, center)
	return mesh


## As quatro paredes de pedra do núcleo juntas numa malha só (Fase 28.14), do chão até embaixo
## da sala, com o vão em arco na face norte (z = -3) para a porta de madeira.
func _build_core() -> void:
	var body := StaticBody3D.new()
	body.name = "CoreBody"
	add_child(body)
	var h := core_height()
	var half := CORE_SIZE / 2.0
	var inner := half - CORE_WALL
	var tool := SurfaceTool.new()
	# Fundo (+Z), oeste (-X) e leste (+X) inteiros (leste e oeste encostam nas fachadas vizinhas).
	_append_box_range(tool, Vector3(-half, 0.0, inner), Vector3(half, h, half), body)
	_append_box_range(tool, Vector3(-half, 0.0, -inner), Vector3(-inner, h, inner), body)
	_append_box_range(tool, Vector3(inner, 0.0, -inner), Vector3(half, h, inner), body)
	# Frente norte (-Z): pilares dos lados do vão e parede acima do topo do arco.
	_append_box_range(tool, Vector3(-half, 0.0, -half), Vector3(FRONT_OPENING.x, OPENING_HEIGHT, -inner), body)
	_append_box_range(tool, Vector3(FRONT_OPENING.y, 0.0, -half), Vector3(half, OPENING_HEIGHT, -inner), body)
	_append_box_range(tool, Vector3(-half, OPENING_HEIGHT, -half), Vector3(half, h, -inner), body)
	# Tampa no alto do núcleo (fecha o poço do elevador embaixo da sala).
	_append_box_range(tool, Vector3(-half, h - 0.1, -half), Vector3(half, h, half))
	var core_mesh := MeshInstance3D.new()
	core_mesh.name = "CoreWalls"
	core_mesh.mesh = tool.commit()
	core_mesh.material_override = _stone_material
	add_child(core_mesh)
	# Oclusor interno no fuste acima do saguão (esconde prédios e mata atrás da torre).
	var occ_h := h - LOBBY_HEIGHT - 0.6
	if occ_h > 1.0:
		var occ := OccluderInstance3D.new()
		var occ_box := BoxOccluder3D.new()
		occ_box.size = Vector3(CORE_SIZE - 0.5, occ_h, CORE_SIZE - 0.5)
		occ.occluder = occ_box
		occ.position = Vector3(0.0, LOBBY_HEIGHT + 0.3 + occ_h / 2.0, 0.0)
		add_child(occ)
	# Enchimento curvo (tímpanos) e arco de pedra talhada em volta do vão da porta.
	_build_arch_surround()


## O arco de pedra talhada na frente do térreo: tímpanos curvos fechando os cantos acima da
## curva do arco, aduelas em volta e base dos pilares.
func _build_arch_surround() -> void:
	var radius := (FRONT_OPENING.y - FRONT_OPENING.x) / 2.0
	var half := CORE_SIZE / 2.0
	var inner := half - CORE_WALL
	# Tímpanos (os cantos entre o semicírculo do arco e o retângulo do vão).
	var spandrel := SurfaceTool.new()
	spandrel.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGS: int = 16
	for side: float in [-1.0, 1.0]:
		var corner_x := side * radius
		var top_y := OPENING_HEIGHT
		for i: int in SEGS:
			var a0 := (PI / 2.0) * (float(i) / SEGS)
			var a1 := (PI / 2.0) * (float(i + 1) / SEGS)
			var p0 := Vector2(side * cos(a0) * radius, ARCH_SPRING_Y + sin(a0) * radius)
			var p1 := Vector2(side * cos(a1) * radius, ARCH_SPRING_Y + sin(a1) * radius)
			var c := Vector2(corner_x, top_y)
			# Face externa (-Z) e interna (+Z)
			_add_tri(spandrel, Vector3(p0.x, p0.y, -half), Vector3(p1.x, p1.y, -half), Vector3(c.x, c.y, -half), Vector3.FORWARD)
			_add_tri(spandrel, Vector3(p0.x, p0.y, -inner), Vector3(p1.x, p1.y, -inner), Vector3(c.x, c.y, -inner), Vector3.BACK)
			# Intradorso (a curva por baixo do arco)
			var n0 := Vector3(-side * cos(a0), -sin(a0), 0.0)
			var n1 := Vector3(-side * cos(a1), -sin(a1), 0.0)
			_add_quad(spandrel, Vector3(p0.x, p0.y, -half), Vector3(p0.x, p0.y, -inner),
					Vector3(p1.x, p1.y, -inner), Vector3(p1.x, p1.y, -half), (n0 + n1).normalized())
	spandrel.generate_tangents()
	var spandrel_node := MeshInstance3D.new()
	spandrel_node.name = "DoorArchSpandrels"
	spandrel_node.mesh = spandrel.commit()
	spandrel_node.material_override = _stone_material
	add_child(spandrel_node)

	# Moldura de pedra talhada: pilares laterais, capitéis, 11 aduelas em leque e chave central.
	var trim_tool := SurfaceTool.new()
	for side: float in [-1.0, 1.0]:
		var jamb := BoxMesh.new()
		jamb.size = Vector3(0.24, ARCH_SPRING_Y, 0.42)
		trim_tool.append_from(jamb, 0, Transform3D(Basis.IDENTITY, Vector3(side * (radius + 0.12), ARCH_SPRING_Y / 2.0, -half + 0.12)))
		var cap := BoxMesh.new()
		cap.size = Vector3(0.32, 0.16, 0.48)
		trim_tool.append_from(cap, 0, Transform3D(Basis.IDENTITY, Vector3(side * (radius + 0.12), ARCH_SPRING_Y, -half + 0.1)))
	const VOUSSOIRS: int = 11
	for i: int in VOUSSOIRS:
		var angle := PI * (float(i) + 0.5) / VOUSSOIRS
		var is_key := i == VOUSSOIRS / 2
		var stone := BoxMesh.new()
		stone.size = Vector3(0.32 if is_key else 0.25, 0.42 if is_key else 0.34, 0.48 if is_key else 0.42)
		var r := radius + (0.14 if is_key else 0.12)
		var spot := Vector3(cos(angle) * r, ARCH_SPRING_Y + sin(angle) * r, -half + 0.10)
		trim_tool.append_from(stone, 0, Transform3D(Basis(Vector3.BACK, angle - PI / 2.0), spot))
	var trim_node := MeshInstance3D.new()
	trim_node.name = "DoorArchTrim"
	trim_node.mesh = trim_tool.commit()
	trim_node.material_override = _trim_material
	trim_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trim_node)

	# Dois lampiões de ferro nos lados da entrada e uma luz quente compartilhada.
	var lantern_mesh := VillageKit.lantern()
	var bounds := lantern_mesh.get_aabb()
	for side: float in [-1.0, 1.0]:
		var hook := Vector3(side * 1.62, 2.52, -half - 0.18)
		var holder := MeshInstance3D.new()
		holder.mesh = lantern_mesh
		holder.transform = Transform3D(Basis.from_scale(Vector3.ONE * 1.25), hook)
		holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(holder)
		var glass := _mesh(self, bounds.size * Vector3(0.55, 0.48, 0.55) * 1.25,
				hook + bounds.get_center() * 1.25, _lantern_glass_material)
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_entry_lamp = OmniLight3D.new()
	_entry_lamp.name = "EntryLamp"
	_entry_lamp.light_color = CenterKit.LAMP_COLOR
	_entry_lamp.omni_range = 7.5
	_entry_lamp.omni_attenuation = 1.2
	_entry_lamp.shadow_enabled = false
	_entry_lamp.distance_fade_enabled = true
	_entry_lamp.distance_fade_begin = LAMP_FADE_BEGIN
	_entry_lamp.distance_fade_length = LAMP_FADE_LENGTH
	_entry_lamp.light_cull_mask &= ~(Home.INTERIOR_LAYER_MASK | AvatarBody.indoor_layers())
	_entry_lamp.position = Vector3(0.0, 2.85, -half - 0.65)
	add_child(_entry_lamp)


## A porta dupla de madeira em arco no térreo, com dobradiças, ferragens, maçanetas à altura
## da mão (1,05 m) e a plaquinha "A casa está na montanha" quando a casa não está aqui.
func _build_ground_door() -> void:
	var radius := (FRONT_OPENING.y - FRONT_OPENING.x) / 2.0
	var leaf_w := radius - 0.01
	var straight_h := ARCH_SPRING_Y - LOBBY_FLOOR
	var iron := VillageKit.iron_material()

	_left_leaf = _make_door_leaf("LeftDoorLeaf", 1.0, leaf_w, straight_h, radius, iron)
	_left_leaf.position = Vector3(FRONT_OPENING.x, LOBBY_FLOOR, DOOR_HINGE_Z)
	add_child(_left_leaf)

	_right_leaf = _make_door_leaf("RightDoorLeaf", -1.0, leaf_w, straight_h, radius, iron)
	_right_leaf.position = Vector3(FRONT_OPENING.y, LOBBY_FLOOR, DOOR_HINGE_Z)
	add_child(_right_leaf)

	# Plaquinha encostada na face externa (norte) da porta fechada, à altura dos olhos.
	_away_plaque = Node3D.new()
	_away_plaque.name = "AwayPlaque"
	_away_plaque.position = Vector3(0.0, 1.62, DOOR_HINGE_Z - DOOR_THICKNESS / 2.0 - 0.025)
	_away_plaque.rotation.y = PI  # +Z da placa olha para o norte (-Z da torre)
	add_child(_away_plaque)
	var board := _mesh(_away_plaque, Vector3(1.32, 0.36, 0.04), Vector3.ZERO, _wood_material)
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var frame := _mesh(_away_plaque, Vector3(1.38, 0.42, 0.025), Vector3(0.0, 0.0, -0.01), iron)
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_away_label = Label3D.new()
	_away_label.name = "AwayLabel"
	_away_label.text = AWAY_TEXT
	_away_label.font = HubFonts.TEXT
	_away_label.font_size = 44
	_away_label.pixel_size = 0.0022
	_away_label.outline_size = 6
	_away_label.outline_modulate = Color(0.08, 0.05, 0.03)
	_away_label.modulate = Color(1.0, 0.92, 0.76)
	_away_label.double_sided = false
	_away_label.position = Vector3(0.0, 0.0, 0.026)
	_away_plaque.add_child(_away_label)

	# Alvo do raio do olhar quando a porta está fechada (camada 3).
	_door_target_area = GroundDoorTarget.new()
	_door_target_area.name = "GroundDoorTarget"
	_door_target_area.tower = self
	_door_target_area.collision_layer = 0
	_door_target_area.collision_mask = 0
	_door_target_area.monitoring = false
	var area_shape := CollisionShape3D.new()
	var area_box := BoxShape3D.new()
	area_box.size = Vector3(radius * 2.0, OPENING_HEIGHT, 0.45)
	area_shape.shape = area_box
	area_shape.position = Vector3(0.0, OPENING_HEIGHT / 2.0, DOOR_HINGE_Z)
	_door_target_area.add_child(area_shape)
	add_child(_door_target_area)

	_door_sound = AudioStreamPlayer3D.new()
	_door_sound.name = "GroundDoorSound"
	_door_sound.stream = Home.DOOR_OPEN_SOUND
	_door_sound.bus = &"Efeitos"
	_door_sound.volume_db = -10.0
	_door_sound.unit_size = 4.0
	_door_sound.position = Vector3(0.0, 1.8, -CORE_SIZE / 2.0)
	add_child(_door_sound)


## Uma folha da porta dupla em arco: "dir" = +1 (folha esquerda, cresce em +X) ou -1 (direita).
func _make_door_leaf(leaf_name: String, dir: float, width: float, straight_h: float, radius: float, iron: Material) -> AnimatableBody3D:
	var leaf := AnimatableBody3D.new()
	leaf.name = leaf_name
	leaf.collision_mask = 0
	leaf.sync_to_physics = false
	# Colisão sólida que fecha o vão inteiro quando a porta está fechada.
	var col := CollisionShape3D.new()
	var col_box := BoxShape3D.new()
	col_box.size = Vector3(width, straight_h + radius, DOOR_THICKNESS)
	col.shape = col_box
	col.position = Vector3(dir * width / 2.0, (straight_h + radius) / 2.0, 0.0)
	leaf.add_child(col)

	# Malha de madeira com o topo acompanhando a curva do arco.
	var panel := MeshInstance3D.new()
	panel.name = "WoodPanel"
	panel.mesh = _build_arched_leaf_mesh(dir, width, straight_h, radius, DOOR_THICKNESS)
	panel.material_override = _wood_material
	leaf.add_child(panel)

	# Ferragens: duas faixas de dobradiça de ferro e o puxador/maçaneta à altura da mão.
	var hardware := SurfaceTool.new()
	for hy: float in [0.45, 1.85]:
		for side_z: float in [-1.0, 1.0]:
			var strap := BoxMesh.new()
			strap.size = Vector3(width * 0.72, 0.075, 0.018)
			hardware.append_from(strap, 0, Transform3D(Basis.IDENTITY,
					Vector3(dir * (width * 0.36 + 0.02), hy, side_z * (DOOR_THICKNESS / 2.0 + 0.008))))
	# Moldura central fina de ferro no encontro das duas folhas.
	var stile := BoxMesh.new()
	stile.size = Vector3(0.03, straight_h + radius * 0.94, DOOR_THICKNESS + 0.012)
	hardware.append_from(stile, 0, Transform3D(Basis.IDENTITY, Vector3(dir * (width - 0.015), (straight_h + radius * 0.94) / 2.0, 0.0)))
	var hw_node := MeshInstance3D.new()
	hw_node.name = "IronHardware"
	hw_node.mesh = hardware.commit()
	hw_node.material_override = iron
	hw_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaf.add_child(hw_node)

	# Maçaneta à altura da mão (DOOR_HANDLE_HEIGHT = 1,05 m do chão), dos dois lados, numa malha só por lado.
	var handle_local_y := DOOR_HANDLE_HEIGHT - LOBBY_FLOOR
	var handle_x := dir * (width - 0.14)
	for side_z: float in [-1.0, 1.0]:
		var handle := Node3D.new()
		handle.name = "DoorHandle%s" % ("Out" if side_z < 0.0 else "In")
		handle.position = Vector3(handle_x, handle_local_y, side_z * (DOOR_THICKNESS / 2.0 + 0.045))
		leaf.add_child(handle)
		var htool := SurfaceTool.new()
		for spec: Array in [
			[Vector3(0.0, 0.0, -side_z * 0.04), Vector3(0.055, 0.18, 0.012)],
			[Vector3(0.0, 0.0, -side_z * 0.02), Vector3(0.028, 0.028, 0.05)],
			[Vector3(-dir * 0.045, 0.0, 0.0), Vector3(0.13, 0.026, 0.026)],
		]:
			var b := BoxMesh.new()
			b.size = spec[1]
			htool.append_from(b, 0, Transform3D(Basis.IDENTITY, spec[0]))
		var hmesh := MeshInstance3D.new()
		hmesh.mesh = htool.commit()
		hmesh.material_override = iron
		hmesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		handle.add_child(hmesh)
		var grip := Node3D.new()
		grip.name = "Grip"
		grip.rotation.y = PI if side_z < 0.0 else 0.0
		handle.add_child(grip)
		if side_z < 0.0:
			_door_handles.append(handle)
	return leaf


## Malha extrudada da folha em arco (com frisos de tábuas verticais).
static func _build_arched_leaf_mesh(dir: float, width: float, straight_h: float, radius: float, thick: float) -> ArrayMesh:
	const STEPS: int = 12
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_t := thick / 2.0
	for i: int in STEPS:
		var t0 := float(i) / STEPS
		var t1 := float(i + 1) / STEPS
		var x0 := dir * width * t0
		var x1 := dir * width * t1
		# Distância até o eixo central do arco (em x = dir * radius).
		var dx0 := clampf(absf(x0 - dir * radius) / radius, 0.0, 1.0)
		var dx1 := clampf(absf(x1 - dir * radius) / radius, 0.0, 1.0)
		var y0 := straight_h + radius * sqrt(maxf(0.0, 1.0 - dx0 * dx0))
		var y1 := straight_h + radius * sqrt(maxf(0.0, 1.0 - dx1 * dx1))
		# Frente (-Z) e trás (+Z)
		_add_quad(tool, Vector3(x0, 0.0, -half_t), Vector3(x1, 0.0, -half_t),
				Vector3(x1, y1, -half_t), Vector3(x0, y0, -half_t), Vector3.FORWARD)
		_add_quad(tool, Vector3(x0, 0.0, half_t), Vector3(x1, 0.0, half_t),
				Vector3(x1, y1, half_t), Vector3(x0, y0, half_t), Vector3.BACK)
		# Borda curva de cima
		var top_n := Vector3(x0 - dir * radius, y0 - straight_h, 0.0).normalized()
		_add_quad(tool, Vector3(x0, y0, -half_t), Vector3(x1, y1, -half_t),
				Vector3(x1, y1, half_t), Vector3(x0, y0, half_t), top_n)
	# Bordas retas das pontas (dobradiça e encontro).
	var end_h := straight_h + radius
	_add_quad(tool, Vector3(0.0, 0.0, -half_t), Vector3(0.0, 0.0, half_t),
			Vector3(0.0, straight_h, half_t), Vector3(0.0, straight_h, -half_t), Vector3(-dir, 0.0, 0.0))
	_add_quad(tool, Vector3(dir * width, 0.0, -half_t), Vector3(dir * width, 0.0, half_t),
			Vector3(dir * width, end_h, half_t), Vector3(dir * width, end_h, -half_t), Vector3(dir, 0.0, 0.0))
	tool.generate_tangents()
	return tool.commit()


## Garante que o triângulo aponta para fora (na Godot a frente é (c - a) × (b - a)).
static func _add_tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	var flip := (c - a).cross(b - a).dot(normal) < 0.0
	var p1 := c if flip else b
	var p2 := b if flip else c
	for p: Vector3 in [a, p1, p2]:
		tool.set_normal(normal)
		tool.set_uv(Vector2(p.x + p.z, p.y))
		tool.add_vertex(p)


static func _add_quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	_add_tri(tool, a, b, c, normal)
	_add_tri(tool, a, c, d, normal)


## O saguão: piso de pedra, teto, luz quente e o lugar da cabine de baixo.
func _build_lobby() -> void:
	var body := StaticBody3D.new()
	body.name = "LobbyBody"
	add_child(body)
	var half := CORE_SIZE / 2.0
	var inner := half - CORE_WALL
	var floor_material := CityDecor.pbr_material("Tiles139", 2.0, Color(0.54, 0.50, 0.45))
	_core_box(self, Vector3(-half, 0.0, -half), Vector3(half, LOBBY_FLOOR, half), floor_material, body).cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ceiling := _triplanar("Concrete034", 2.0, Color(0.68, 0.64, 0.58), 0.85)
	_core_box(self, Vector3(-inner, LOBBY_HEIGHT, -inner), Vector3(inner, LOBBY_HEIGHT + 0.2, inner), ceiling).cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_lamp(self, Vector3(0.4, LOBBY_HEIGHT - 0.35, -0.4), 7.5)
	get_lobby_light().omni_attenuation = LOBBY_ATTENUATION
	_mesh(self, Vector3(1.2, 0.03, 1.2), Vector3(0.4, LOBBY_HEIGHT - 0.015, -0.4), _lamp_panel()).cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A cabine de baixo, no fundo do saguão, com a porta (+Z da cabine) virada para o norte (-Z).
func _lobby_cab_place() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), Vector3(LOBBY_CAB.x, LOBBY_FLOOR + 0.01, LOBBY_CAB.y))


# --- Os detalhes de pedra do fuste e o relógio ------------------------------------

## Cintas de pedra, cantoneiras nos quatro cantos, janelinhas em arco e mísulas em degraus
## apoiando a sala no alto. Tudo agrupado em poucas malhas.
func _build_shaft_details() -> void:
	var half := CORE_SIZE / 2.0
	var trim_tool := SurfaceTool.new()

	# Base discreta (rodapé de pedra) nos três lados fechados e nas laterais da porta.
	for side: float in [-1.0, 1.0]:
		var side_plinth := BoxMesh.new()
		side_plinth.size = Vector3(0.14, 0.55, CORE_SIZE + 0.14)
		trim_tool.append_from(side_plinth, 0, Transform3D(Basis.IDENTITY, Vector3(side * (half + 0.04), 0.275, 0.0)))
	var back_plinth := BoxMesh.new()
	back_plinth.size = Vector3(CORE_SIZE + 0.14, 0.55, 0.14)
	trim_tool.append_from(back_plinth, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.275, half + 0.04)))

	# Cintas horizontais dividindo a torre em pavimentos.
	for y: float in [3.7, 10.2, 16.8, 26.2]:
		var band := BoxMesh.new()
		band.size = Vector3(CORE_SIZE + 0.36, 0.34, CORE_SIZE + 0.36)
		trim_tool.append_from(band, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)))

	# Cantoneiras (pedras alternadas nos quatro cantos do fuste).
	var row := 0
	var qy := 0.85
	while qy < 25.8:
		var long_x := (row % 2 == 0)
		var sx := 0.56 if long_x else 0.34
		var sz := 0.34 if long_x else 0.56
		var quoin := BoxMesh.new()
		quoin.size = Vector3(sx, 0.42, sz)
		for cx: float in [-1.0, 1.0]:
			for cz: float in [-1.0, 1.0]:
				trim_tool.append_from(quoin, 0, Transform3D(Basis.IDENTITY,
						Vector3(cx * (half - sx / 2.0 + 0.05), qy, cz * (half - sz / 2.0 + 0.05))))
		qy += 0.54
		row += 1

	# Mísulas em degraus nas quatro faces, sustentando a coroa mais larga (a sala a 30 m).
	var room := _room_half()
	var overhang_x := room.x + CLADDING_GAP + CLADDING - half
	var overhang_z := room.y + CLADDING_GAP + CLADDING - half
	for side: int in 4:
		var rot := Basis(Vector3.UP, side * PI / 2.0)
		var reach := overhang_z if side % 2 == 0 else overhang_x
		for k: int in 5:
			var along := (k - 2) * 1.25
			for step: int in 4:
				var depth := 0.35 + (step + 1) * (reach - 0.15) / 4.0
				var corbel := BoxMesh.new()
				corbel.size = Vector3(0.42, 0.62, depth)
				var local_pos := Vector3(along, core_height() - (3 - step) * 0.62 - 0.31, half + depth / 2.0 - 0.08)
				trim_tool.append_from(corbel, 0, Transform3D(rot, rot * local_pos))

	# Peitoris de pedra sob cada janelinha do fuste.
	for side: int in 4:
		var rot := Basis(Vector3.UP, side * PI / 2.0)
		for wy: float in [5.4, 11.8]:
			var sill := BoxMesh.new()
			sill.size = Vector3(1.1, 0.16, 0.28)
			trim_tool.append_from(sill, 0, Transform3D(rot, rot * Vector3(0.0, wy - 0.06, half + 0.06)))

	var trim_node := MeshInstance3D.new()
	trim_node.name = "ShaftMasonryTrim"
	trim_node.mesh = trim_tool.commit()
	trim_node.material_override = _trim_material
	trim_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trim_node)

	# As 8 janelinhas em arco do fuste (2 andares × 4 lados), com as peças do CenterKit.
	var frames := CenterKit.Batch.new()
	var glass_lit := CenterKit.Batch.new()
	var glass_dim := CenterKit.Batch.new()
	var win_glass := VillageKit.glass(&"Window_Thin_Round1")
	for side: int in 4:
		var face := Transform3D(Basis(Vector3.UP, side * PI / 2.0), Vector3.ZERO) \
				* Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, half))
		for wy: float in [5.4, 11.8]:
			var place := face * Transform3D(Basis.IDENTITY, Vector3(0.0, wy, -0.09))
			frames.add(&"Window_Thin_Round1", place)
			if win_glass != null:
				var is_lit := (side + int(wy)) % 3 != 0
				(glass_lit if is_lit else glass_dim).add_mesh(win_glass, place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.12)))
	for fnode: MultiMeshInstance3D in frames.build(self, 0.0):
		fnode.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for node: MultiMeshInstance3D in glass_lit.build(self, 0.0):
		node.name = "ShaftGlassLit"
		node.material_override = _shaft_glass_lit
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for node: MultiMeshInstance3D in glass_dim.build(self, 0.0):
		node.name = "ShaftGlassDim"
		node.material_override = _shaft_glass_dim
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_clock() -> void:
	_clock = TowerClock.new()
	_clock.name = "TowerClock"
	_clock.position = Vector3(0.0, CLOCK_HEIGHT, 0.0)
	_clock.setup(CORE_SIZE / 2.0, day_night, _trim_material)
	add_child(_clock)


# --- Em volta da sala (no espaço de _upper) ---------------------------------------

## Metade da sala por fora (x, z): as paredes da casa.
func _room_half() -> Vector2:
	return Vector2(Home.ROOM_SIZE.x / 2.0 + Home.WALL_THICKNESS, Home.ROOM_SIZE.z / 2.0 + Home.WALL_THICKNESS)


## Metade do revestimento por fora (x, z).
func _crown_half() -> Vector2:
	return _room_half() + Vector2.ONE * (CLADDING_GAP + CLADDING)


func _upper_box(from: Vector3, to: Vector3, material: Material, body: StaticBody3D = null) -> MeshInstance3D:
	var center := (from + to) / 2.0
	var box_size := (to - from).abs()
	var mesh := _mesh(_upper, box_size, center, material)
	if body != null:
		_shape(body, box_size, center)
	return mesh


func _clad_x_wall(tool: SurfaceTool, z: float, x0: float, x1: float, hole: Rect2) -> void:
	var bottom := -Home.WALL_THICKNESS - SOFFIT
	var top := Home.ROOM_SIZE.y + Home.WALL_THICKNESS + PARAPET
	var t := CLADDING / 2.0
	if hole.size == Vector2.ZERO:
		_append_box_range(tool, Vector3(x0, bottom, z - t), Vector3(x1, top, z + t))
		return
	var hx0 := hole.position.x
	var hx1 := hole.end.x
	var hy0 := hole.position.y
	var hy1 := hole.end.y
	_append_box_range(tool, Vector3(x0, bottom, z - t), Vector3(hx0, top, z + t))
	_append_box_range(tool, Vector3(hx1, bottom, z - t), Vector3(x1, top, z + t))
	if hy0 > bottom:
		_append_box_range(tool, Vector3(hx0, bottom, z - t), Vector3(hx1, hy0, z + t))
	_append_box_range(tool, Vector3(hx0, hy1, z - t), Vector3(hx1, top, z + t))


## O revestimento de pedra em volta da sala numa malha só (Fase 28.14): forro, quatro paredes
## (com o vão da janela e o da porta), mureta e laje do teto. Sem colisão: quem segura é a sala.
func _build_crown() -> void:
	var room := _room_half()
	var crown := _crown_half()
	var mid := room + Vector2.ONE * (CLADDING_GAP + CLADDING / 2.0)
	var tool := SurfaceTool.new()
	_append_box_range(tool, Vector3(-crown.x, -Home.WALL_THICKNESS - SOFFIT, -crown.y),
			Vector3(crown.x, -Home.WALL_THICKNESS, crown.y))
	var top := Home.ROOM_SIZE.y + Home.WALL_THICKNESS + PARAPET
	for side: float in [-1.0, 1.0]:
		_append_box_range(tool, Vector3(side * mid.x - CLADDING / 2.0, -Home.WALL_THICKNESS - SOFFIT, -crown.y),
				Vector3(side * mid.x + CLADDING / 2.0, top, crown.y))
	var window := Rect2(Home.WINDOW_LEFT, Home.WINDOW_SILL_Y, Home.WINDOW_SIZE.x, Home.WINDOW_SIZE.y)
	_clad_x_wall(tool, -mid.y, -room.x - CLADDING_GAP, room.x + CLADDING_GAP, window)
	var door := Rect2(Home.DOOR_X - Home.DOOR_CLEAR_WIDTH / 2.0, 0.0, Home.DOOR_CLEAR_WIDTH, Home.DOOR_CLEAR_HEIGHT)
	_clad_x_wall(tool, mid.y, -room.x - CLADDING_GAP, room.x + CLADDING_GAP, door)
	var roof_y := Home.ROOM_SIZE.y + Home.WALL_THICKNESS
	_append_box_range(tool, Vector3(-room.x - CLADDING_GAP, roof_y, -room.y - CLADDING_GAP),
			Vector3(room.x + CLADDING_GAP, roof_y + 0.1, room.y + CLADDING_GAP))
	var crown_node := MeshInstance3D.new()
	crown_node.name = "CrownWalls"
	crown_node.mesh = tool.commit()
	crown_node.material_override = _crown_material
	_upper.add_child(crown_node)


## O vidro de fora da janela da sala: só face externa (de dentro é invisível, uma janela só),
## aceso em tom quente à noite (em qualquer tema), com o caixilho nos mesmos lugares da sala
## e moldura de pedra por fora do vão (sem invadir o vão).
func _build_window() -> void:
	_window_material = StandardMaterial3D.new()
	_window_material.albedo_color = CityBuilding.GLASS_COLORS[2]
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
	var z := Home.WINDOW_Z - CLADDING_GAP - CLADDING / 2.0
	glass.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(Home.WINDOW_CENTER_X, Home.WINDOW_CENTER_Y, z))
	_upper.add_child(glass)
	var outer_frame := Home.outer_window_frame(Home.WINDOW_BAR, z - WINDOW_FRAME_GAP, _metal())
	for fchild: Node in outer_frame.find_children("*", "GeometryInstance3D", true, false):
		(fchild as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_upper.add_child(outer_frame)
	# Verga e peitoril de pedra estritamente FORA do vão (nunca aparecem de dentro da sala).
	var outer_z := -_crown_half().y - 0.06
	var head_y := Home.WINDOW_SILL_Y + Home.WINDOW_SIZE.y
	_mesh(_upper, Vector3(Home.WINDOW_SIZE.x + 0.44, 0.18, 0.16),
			Vector3(Home.WINDOW_CENTER_X, head_y + 0.12, outer_z), _trim_material).cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh(_upper, Vector3(Home.WINDOW_SIZE.x + 0.44, 0.16, 0.22),
			Vector3(Home.WINDOW_CENTER_X, Home.WINDOW_SILL_Y - 0.11, outer_z - 0.02), _trim_material).cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Ameias de pedra em volta de toda a coroa, moldura de cornija e telhado piramidal de telha
## do CenterKit com pináculo de ferro no topo.
func _build_crenellations_and_roof() -> void:
	var crown := _crown_half()
	var parapet_top := Home.ROOM_SIZE.y + Home.WALL_THICKNESS + PARAPET
	var tool := SurfaceTool.new()

	# Cornija em volta do alto da coroa (justo abaixo das ameias).
	var cornice := BoxMesh.new()
	cornice.size = Vector3(crown.x * 2.0 + 0.36, 0.24, crown.y * 2.0 + 0.36)
	tool.append_from(cornice, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, parapet_top - 0.08, 0.0)))

	# Ameias (merlões) nas quatro beiradas da coroa.
	var merlon_y := parapet_top + 0.38
	for side_z: float in [-1.0, 1.0]:
		for k: int in 7:
			var mx := (k - 3) * (crown.x * 2.0 - 0.85) / 6.0
			var merlon := BoxMesh.new()
			merlon.size = Vector3(0.84, 0.76, 0.34)
			tool.append_from(merlon, 0, Transform3D(Basis.IDENTITY, Vector3(mx, merlon_y, side_z * (crown.y - 0.08))))
	for side_x: float in [-1.0, 1.0]:
		for k: int in 5:
			var mz := (k - 2) * (crown.y * 2.0 - 1.4) / 4.0
			var merlon := BoxMesh.new()
			merlon.size = Vector3(0.34, 0.76, 0.84)
			tool.append_from(merlon, 0, Transform3D(Basis.IDENTITY, Vector3(side_x * (crown.x - 0.08), merlon_y, mz)))

	# Pedras de acabamento nos cantos da coroa.
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			var corner := BoxMesh.new()
			corner.size = Vector3(0.36, Home.ROOM_SIZE.y + Home.WALL_THICKNESS + SOFFIT + PARAPET, 0.36)
			var mid_y := (parapet_top - Home.WALL_THICKNESS - SOFFIT) / 2.0
			tool.append_from(corner, 0, Transform3D(Basis.IDENTITY,
					Vector3(cx * (crown.x - 0.12), mid_y, cz * (crown.y - 0.12))))

	var crenellations := MeshInstance3D.new()
	crenellations.name = "Crenellations"
	crenellations.mesh = tool.commit()
	crenellations.material_override = _trim_material
	_upper.add_child(crenellations)

	# Telhado piramidal de telhas (peça do CenterKit) assentado dentro das ameias.
	var roof_mesh := CenterKit.mesh(&"Roof_Tower_RoundTiles", &"terracotta")
	var roof_base_y := parapet_top + 0.08
	var roof_scale := Vector3(1.55, 1.12, 1.24)
	var roof := MeshInstance3D.new()
	roof.name = "TowerRoof"
	roof.mesh = roof_mesh
	roof.transform = Transform3D(Basis.from_scale(roof_scale), Vector3(0.0, roof_base_y, 0.0))
	_upper.add_child(roof)

	# Pináculo fino de ferro no bico do telhado.
	var roof_top_local := roof_base_y + roof_mesh.get_aabb().end.y * roof_scale.y
	var iron := VillageKit.iron_material()
	var spire_h := 2.1
	var spire := MeshInstance3D.new()
	spire.name = "Spire"
	var rod := CylinderMesh.new()
	rod.top_radius = 0.025
	rod.bottom_radius = 0.07
	rod.height = spire_h
	rod.radial_segments = 10
	spire.mesh = rod
	spire.material_override = iron
	spire.position = Vector3(0.0, roof_top_local + spire_h / 2.0 - 0.25, 0.0)
	_upper.add_child(spire)
	var orb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.14
	sphere.height = 0.28
	orb.mesh = sphere
	orb.material_override = iron
	orb.position = Vector3(0.0, roof_top_local + 0.55, 0.0)
	_upper.add_child(orb)
	_top_y = home_place.origin.y + roof_top_local + spire_h - 0.25


## O patamar de pedra na parede sul da sala: piso nivelado com a sala, paredes, mísulas embaixo,
## teto com beiral de pedra, corrimão e luz quente.
func _build_annex() -> void:
	var body := StaticBody3D.new()
	body.name = "LandingBody"
	_upper.add_child(body)
	var room := _room_half()
	var east := _crown_half().x
	var h := ANNEX_HEIGHT
	var w := ANNEX_WALL
	var m := _crown_material
	var floor_material := CityDecor.pbr_material("Tiles139", 2.0, Color(0.56, 0.52, 0.47))
	_upper_box(Vector3(ANNEX_WEST, -Home.WALL_THICKNESS - SOFFIT, room.y), Vector3(east, 0.0, ANNEX_SOUTH), floor_material, body)
	var inner_north := _crown_half().y
	var wall_tool := SurfaceTool.new()
	_append_box_range(wall_tool, Vector3(ANNEX_WEST, 0.0, ANNEX_SOUTH - w), Vector3(east, h + 0.2, ANNEX_SOUTH), body)
	_append_box_range(wall_tool, Vector3(east - w, 0.0, inner_north), Vector3(east, h + 0.2, ANNEX_SOUTH - w), body)
	_append_box_range(wall_tool, Vector3(ANNEX_WEST, 0.0, inner_north), Vector3(ANNEX_WEST + w, h + 0.2, ANNEX_SOUTH - w), body)
	_append_box_range(wall_tool, Vector3(ANNEX_WEST, h, room.y), Vector3(east, h + 0.2, ANNEX_SOUTH), body)
	var annex_walls := MeshInstance3D.new()
	annex_walls.name = "AnnexWalls"
	annex_walls.mesh = wall_tool.commit()
	annex_walls.material_override = m
	_upper.add_child(annex_walls)
	# Moldura de pedra no topo e mísulas embaixo do patamar (para não parecer caixa solta).
	_upper_box(Vector3(ANNEX_WEST - 0.08, h + 0.16, inner_north), Vector3(east + 0.08, h + 0.34, ANNEX_SOUTH + 0.08), _trim_material)
	var support_tool := SurfaceTool.new()
	for i: int in 3:
		var bx := lerpf(ANNEX_WEST + 0.4, east - 0.4, float(i) / 2.0)
		for step: int in 3:
			var depth := (ANNEX_SOUTH - inner_north) * (0.4 + 0.25 * step)
			var bracket := BoxMesh.new()
			bracket.size = Vector3(0.42, 0.55, depth)
			support_tool.append_from(bracket, 0, Transform3D(Basis.IDENTITY,
					Vector3(bx, -Home.WALL_THICKNESS - SOFFIT - (2 - step) * 0.52 - 0.275, inner_north + depth / 2.0 - 0.1)))
	var support := MeshInstance3D.new()
	support.name = "AnnexCorbels"
	support.mesh = support_tool.commit()
	support.material_override = _trim_material
	_upper.add_child(support)

	var rail := _metal()
	var landing_x := ANNEX_CAB.x + ElevatorCab.INTERIOR.z / 2.0 + 0.24
	_mesh(_upper, Vector3(east - w - landing_x, 0.04, 0.04), Vector3((landing_x + east - w) / 2.0, HANDRAIL_HEIGHT, ANNEX_SOUTH - w - 0.06), rail).cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh(_upper, Vector3(0.04, 0.04, ANNEX_SOUTH - w - inner_north - 0.1), Vector3(east - w - 0.06, HANDRAIL_HEIGHT, (inner_north + ANNEX_SOUTH - w) / 2.0), rail).cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lamp_spot := Vector3((landing_x + east) / 2.0, h - 0.02, (inner_north + ANNEX_SOUTH) / 2.0)
	_mesh(_upper, Vector3(0.8, 0.03, 0.8), lamp_spot, _lamp_panel()).cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_lamp(_upper, lamp_spot - Vector3(0.0, 0.3, 0.0), 4.5)


## A chuva para no telhado da torre: núcleo (saguão e poço) e patamar.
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


# --- Peças auxiliares -------------------------------------------------------------

func _metal() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = CityBuilding.DARK_METAL
	material.metallic = 0.8
	material.roughness = 0.35
	return material


func _lamp_panel() -> StandardMaterial3D:
	if _lamp_panel_material == null:
		_lamp_panel_material = StandardMaterial3D.new()
		_lamp_panel_material.albedo_color = LAMP_COLOR
		_lamp_panel_material.emission_enabled = true
		_lamp_panel_material.emission = LAMP_COLOR
	return _lamp_panel_material


func _add_lamp(parent: Node3D, at: Vector3, light_range: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.name = "Lamp%d" % _lamps.size()
	lamp.light_color = LAMP_COLOR
	lamp.omni_range = light_range
	lamp.omni_attenuation = 1.2
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = LAMP_FADE_BEGIN
	lamp.distance_fade_length = LAMP_FADE_LENGTH
	lamp.light_cull_mask &= ~(Home.INTERIOR_LAYER_MASK | AvatarBody.indoor_layers())
	lamp.position = at
	parent.add_child(lamp)
	_lamps.append(lamp)


func _append_box_range(tool: SurfaceTool, from: Vector3, to: Vector3, body: StaticBody3D = null) -> void:
	var center := (from + to) / 2.0
	var box_size := (to - from).abs()
	var b := BoxMesh.new()
	b.size = box_size
	tool.append_from(b, 0, Transform3D(Basis.IDENTITY, center))
	if body != null:
		_shape(body, box_size, center)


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
