class_name ElevatorCab
extends Node3D
## UMA CABINE DO ELEVADOR (Fase 23.3): a caixa onde o jogador entra, com as
## paredes, as portas de correr, a luz, o painel e os sons. Ela não decide
## nada: quem manda abrir, fechar e mostrar o andar é o Elevator (o pai).
##
## Convenção (igual à do GamePortal e da TravelDoor): a origem fica no CHÃO, no
## meio da cabine, e a FRENTE (+Z) é o lado da porta, virado para quem chega.
##
## As medidas são de gente real (Pronto para VR, 1 unidade = 1 m):
##   - por dentro, 1,6 x 1,6 m e 2,4 m de pé-direito;
##   - a porta tem 1,0 m de vão e 2,1 m de altura, com duas folhas que se
##     abrem do meio para os lados e somem dentro da parede da frente;
##   - a parede da frente é mais larga que a cabine (2,2 m): o bolso onde as
##     folhas se escondem fica nela, como num elevador de verdade;
##   - o painel fica na parede da direita de quem olha a porta por dentro,
##     perto dela, com o meio a 1,15 m do chão (o alcance da mão).

## O vão de dentro (largura, altura, fundo) e a espessura das paredes (m).
const INTERIOR: Vector3 = Vector3(1.6, 2.4, 1.6)
const WALL: float = 0.1
## O vão da porta (m).
const DOOR_WIDTH: float = 1.0
const DOOR_HEIGHT: float = 2.1
## A parede da frente: largura total, e onde ficam (no Z) a pele de dentro,
## as folhas e a pele de fora. As folhas correm entre as duas peles.
const FRONT_WIDTH: float = 2.2
const FRONT_HEIGHT: float = 2.5
const SKIN: float = 0.04
const LEAF_THICKNESS: float = 0.04
## Quanto tempo (s) as portas levam para abrir ou fechar de todo.
const DOOR_SECONDS: float = 0.9
## Onde o jogador conta como "dentro" (m, no espaço da cabine): os pés no vão
## de dentro e longe da porta o bastante para a cápsula dele (0,4 m de raio)
## não ficar no caminho das folhas.
const INSIDE_DOOR_CLEARANCE: float = 0.45
## O painel: o meio dele (altura do chão, m), o tamanho (alto, largo) e a
## distância da porta.
const PANEL_CENTER_HEIGHT: float = 1.15
const PANEL_SIZE: Vector2 = Vector2(0.5, 0.3)
const PANEL_FROM_DOOR: float = 0.32
## Quem entra leva a mão ao botão (24.10): a partir de quanto (m) da porta, a que passo
## (m/s) para dentro, e quanto (s) o botão fica aceso e afundado (m).
const ENTER_REACH: float = 2.5
const ENTER_SPEED: float = 0.5
const PUSH_SECONDS: float = 0.6
const PUSH_DEPTH: float = 0.006
## O texto 3D: tamanho de cada pixel da fonte (m).
const TEXT_PIXEL: float = 0.001

## Os sons (canal "Efeitos", como o metrô e as portas dos jogos): as portas
## (CC0, Kenney), o zumbido da viagem e o "plim" da chegada (gerados por
## assets/generated/make_sounds.py, CC0).
const DOOR_SOUND: AudioStream = preload("res://assets/kenney/sci-fi-sounds/doorOpen_000.ogg")
const HUM_SOUND: AudioStream = preload("res://assets/generated/elevator_hum.wav")
const CHIME_SOUND: AudioStream = preload("res://assets/generated/elevator_chime.wav")

## O que o painel mostra no lugar da seta (0 = parado; 1 sobe; -1 desce).
const ARROW_NONE: int = 0

## Os materiais de todas as cabines (veja _materials).
static var _shared: Dictionary = {}

## O andar desta cabine ("T", "10"...).
var floor_label: String = ""

## Quanto as portas estão abertas: 0 = fechadas, 1 = abertas (e para onde vão).
var _door_open: float = 1.0
var _door_target: float = 1.0
var _left_leaf: AnimatableBody3D
var _right_leaf: AnimatableBody3D
var _panel: Node3D
var _panel_floor: Label3D
var _panel_reason: Label3D
var _panel_arrow: MeshInstance3D
var _button: PanelButton
var _button_disc: MeshInstance3D
var _button_rest: float = 0.0
var _press_point: Node3D
## Quanto (s) o botão ainda fica apertado.
var _pushed: float = 0.0
## O mostrador em cima da porta, por dentro e por fora.
var _inner_floor: Label3D
var _inner_arrow: MeshInstance3D
var _outer_floor: Label3D
var _outer_reason: Label3D
var _outer_arrow: MeshInstance3D
var _door_player: AudioStreamPlayer3D
var _hum_player: AudioStreamPlayer3D
var _chime_player: AudioStreamPlayer3D


## O BOTÃO DO PAINEL: o alvo do raio do olhar (camada 3) que responde ao E.
## Ele só conversa com a cabine; a cabine pergunta ao Elevator.
class PanelButton extends Area3D:
	var cab: ElevatorCab

	func get_look_info() -> Dictionary:
		return cab.get_button_info()

	func interact(player: Node) -> void:
		cab.press_button(player)


## Monta a cabine (chamado pelo Elevator antes de pôr no mundo).
func build(label: String) -> void:
	floor_label = label
	_build_shell()
	_build_doors()
	_build_light()
	_build_panel()
	_build_door_displays()
	_build_sounds()
	_apply_doors()
	# As duas cabines moram dentro do fuste/patamar fechado da torre e não projetam sombra na praça.
	for geom: Node in find_children("*", "GeometryInstance3D", true, false):
		(geom as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- O que o Elevator pede ------------------------------------------------------

## Abre (true) ou fecha (false) as portas, aos poucos, com o som.
func set_doors_open(open: bool) -> void:
	var target := 1.0 if open else 0.0
	if target == _door_target:
		return
	_door_target = target
	_door_player.pitch_scale = 1.0 if open else 0.9
	_door_player.play()


## Fecha as portas na hora, sem som (a cabine do outro lado, antes de o
## jogador chegar nela: ninguém vê).
func close_doors_now() -> void:
	_door_target = 0.0
	_door_open = 0.0
	_apply_doors()


## Abre as portas na hora, sem som (quando uma viagem é cancelada porque a casa mudou).
func open_doors_now() -> void:
	_door_target = 1.0
	_door_open = 1.0
	_apply_doors()


func are_doors_closed() -> bool:
	return _door_open <= 0.0


func are_doors_open() -> bool:
	return _door_open >= 1.0


## Quanto as portas estão abertas (0 a 1).
func get_door_amount() -> float:
	return _door_open


## O jogador está dentro (os pés no vão, longe das folhas)?
func contains(point: Vector3) -> bool:
	var local := to_local(point)
	var half := INTERIOR.x / 2.0
	return absf(local.x) <= half and local.z >= -INTERIOR.z / 2.0 \
			and local.z <= INTERIOR.z / 2.0 - INSIDE_DOOR_CLEARANCE \
			and local.y >= -0.3 and local.y <= 1.0


## Está do lado de fora, na frente da porta, andando para dentro?
func is_entering(body: CharacterBody3D) -> bool:
	if body == null or contains(body.global_position):
		return false
	var local := to_local(body.global_position)
	return absf(local.x) < DOOR_WIDTH / 2.0 and absf(local.y) < 1.0 and local.z > 0.0 \
			and local.z < INTERIOR.z / 2.0 + ENTER_REACH and (global_basis.inverse() * body.velocity).z < -ENTER_SPEED


## O ponto do botão que o dedo aperta (AvatarHand).
func get_press_point() -> Node3D:
	return _press_point


## O dedo está no botão: ele afunda e acende, e volta sozinho.
func push_button() -> void:
	_pushed = PUSH_SECONDS
	_show_button()


func is_button_pushed() -> bool:
	return _pushed > 0.0


func _show_button() -> void:
	_button_disc.position.z = _button_rest - (PUSH_DEPTH if _pushed > 0.0 else 0.0)
	_button_disc.material_override = _materials().glow if _pushed > 0.0 else _materials().steel_bright


## O que o painel e os mostradores mostram: o andar, a seta e o motivo do
## tranco ("" = livre).
func show_floor(text: String, arrow: int, reason: String) -> void:
	for label: Label3D in [_panel_floor, _inner_floor, _outer_floor]:
		label.text = text
	_panel_reason.text = reason
	_outer_reason.text = reason
	for mesh: MeshInstance3D in [_panel_arrow, _inner_arrow, _outer_arrow]:
		mesh.visible = arrow != ARROW_NONE
		mesh.rotation.z = 0.0 if arrow > 0 else PI


## O zumbido da viagem e o "plim" da chegada.
func play_hum() -> void:
	_hum_player.play()


func stop_hum() -> void:
	_hum_player.stop()


func play_chime() -> void:
	_chime_player.play()


func is_humming() -> bool:
	return _hum_player.playing


# --- Para quem testa e para quem usa ---------------------------------------------

## O painel (o nó no meio dele, no espaço da cabine).
func get_panel() -> Node3D:
	return _panel


## O texto que o painel mostra agora (o andar e, embaixo, o motivo).
func get_panel_text() -> String:
	return (_panel_floor.text + "\n" + _panel_reason.text).strip_edges()


## O botão do painel (o alvo do E).
func get_button() -> Area3D:
	return _button


## O cartão do botão: o motivo do tranco, ou o que o E faz.
func get_button_info() -> Dictionary:
	var elevator := get_parent()
	if elevator == null or not elevator.has_method("get_button_info"):
		return {}
	return elevator.get_button_info(self)


func press_button(player: Node) -> void:
	var elevator := get_parent()
	if elevator != null and elevator.has_method("press_button"):
		elevator.press_button(self, player)


# --- As portas andando ---------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _pushed > 0.0:
		_pushed -= delta
		_show_button()
	if _door_open == _door_target:
		return
	_door_open = move_toward(_door_open, _door_target, delta / DOOR_SECONDS)
	_apply_doors()


## Põe as folhas no lugar: fechadas, cada uma cobre meio vão (e um dedo a mais
## no meio); abertas, somem no bolso da parede. O andar é suave (smoothstep):
## sai devagar, corre no meio e encosta devagar.
func _apply_doors() -> void:
	var eased := smoothstep(0.0, 1.0, _door_open)
	var leaf_width := DOOR_WIDTH / 2.0 + 0.02
	var closed_x := leaf_width / 2.0 - 0.01
	var open_x := DOOR_WIDTH / 2.0 + leaf_width / 2.0 - 0.02
	var x := lerpf(closed_x, open_x, eased)
	var z := _leaf_z()
	_left_leaf.position = Vector3(-x, DOOR_HEIGHT / 2.0, z)
	_right_leaf.position = Vector3(x, DOOR_HEIGHT / 2.0, z)


# --- A construção --------------------------------------------------------------

## O meio das folhas no Z: entre a pele de dentro e a de fora.
func _leaf_z() -> float:
	return INTERIOR.z / 2.0 + SKIN + LEAF_THICKNESS / 2.0 + 0.01


## Onde fica a face de fora da parede da frente (Z).
func _front_outer_z() -> float:
	return INTERIOR.z / 2.0 + SKIN * 2.0 + LEAF_THICKNESS + 0.02


## O chão, o teto, as paredes e a parede da frente (com o vão da porta), tudo
## num corpo parado na camada do mundo (o braço da 3ª pessoa bate nele).
func _build_shell() -> void:
	var body := StaticBody3D.new()
	body.name = "Shell"
	body.collision_mask = 0
	add_child(body)
	var w := INTERIOR.x
	var h := INTERIOR.y
	var d := INTERIOR.z
	var outer_w := w + WALL * 2.0
	var front_in := d / 2.0
	var steel: Material = _materials().steel
	var floor_mat: Material = _materials().floor
	# O chão: o topo em y = 0, indo até a soleira (embaixo das folhas).
	var floor_back := -d / 2.0 - WALL
	var floor_front := _front_outer_z()
	_box(body, Vector3(outer_w, WALL, floor_front - floor_back),
			Vector3(0.0, -WALL / 2.0, (floor_front + floor_back) / 2.0), floor_mat)
	# O teto e o fundo.
	_box(body, Vector3(outer_w, WALL, d + WALL), Vector3(0.0, h + WALL / 2.0, -WALL / 2.0), _materials().ceiling)
	_box(body, Vector3(outer_w, h, WALL), Vector3(0.0, h / 2.0, -d / 2.0 - WALL / 2.0), steel)
	# As paredes do lado.
	for side: float in [-1.0, 1.0]:
		_box(body, Vector3(WALL, h, d), Vector3(side * (w / 2.0 + WALL / 2.0), h / 2.0, 0.0), steel)
	# A parede da frente: duas peles (dentro e fora) com o vão da porta, e as
	# tampas do bolso nas pontas e em cima.
	var pocket_w := (FRONT_WIDTH - DOOR_WIDTH) / 2.0
	var header_h := FRONT_HEIGHT - DOOR_HEIGHT
	var skins: Array[float] = [front_in + SKIN / 2.0, _front_outer_z() - SKIN / 2.0]
	for z: float in skins:
		for side: float in [-1.0, 1.0]:
			_box(body, Vector3(pocket_w, FRONT_HEIGHT, SKIN),
					Vector3(side * (DOOR_WIDTH / 2.0 + pocket_w / 2.0), FRONT_HEIGHT / 2.0, z), steel)
		_box(body, Vector3(DOOR_WIDTH, header_h, SKIN), Vector3(0.0, DOOR_HEIGHT + header_h / 2.0, z), steel)
	var depth := _front_outer_z() - front_in
	for side: float in [-1.0, 1.0]:
		_box(body, Vector3(0.04, FRONT_HEIGHT, depth), Vector3(side * (FRONT_WIDTH / 2.0 - 0.02), FRONT_HEIGHT / 2.0, front_in + depth / 2.0), steel)
	_box(body, Vector3(FRONT_WIDTH, 0.04, depth), Vector3(0.0, FRONT_HEIGHT - 0.02, front_in + depth / 2.0), steel)
	# O batente do vão (um friso escuro, por dentro e por fora): só aparência.
	var trim: Material = _materials().trim
	for z: float in skins:
		var face := z + (-SKIN / 2.0 - 0.003 if z < _leaf_z() else SKIN / 2.0 + 0.003)
		for side: float in [-1.0, 1.0]:
			_mesh(self, Vector3(0.05, DOOR_HEIGHT, 0.006), Vector3(side * (DOOR_WIDTH / 2.0 + 0.025), DOOR_HEIGHT / 2.0, face), trim)
		_mesh(self, Vector3(DOOR_WIDTH + 0.1, 0.05, 0.006), Vector3(0.0, DOOR_HEIGHT + 0.025, face), trim)
	# Um corrimão no fundo, à altura da mão (só aparência).
	_mesh(self, Vector3(w - 0.3, 0.035, 0.035), Vector3(0.0, 0.95, -d / 2.0 + 0.06), trim)


## As duas folhas da porta: corpos que se movem (AnimatableBody3D) na camada do
## mundo. Fechadas, o jogador não passa; o braço da 3ª pessoa bate nelas.
func _build_doors() -> void:
	_left_leaf = _leaf("LeftLeaf")
	_right_leaf = _leaf("RightLeaf")


func _leaf(leaf_name: String) -> AnimatableBody3D:
	var leaf := AnimatableBody3D.new()
	leaf.name = leaf_name
	leaf.collision_mask = 0
	# Quem anda com ela é o _physics_process da cabine (sem esperar a física).
	leaf.sync_to_physics = false
	add_child(leaf)
	var size := Vector3(DOOR_WIDTH / 2.0 + 0.02, DOOR_HEIGHT, LEAF_THICKNESS)
	_box(leaf, size, Vector3.ZERO, _materials().door)
	return leaf


## A luz de dentro: um painel aceso no teto e uma luz pequena, sem sombra (as
## duas cabines são iguais: a troca não muda a luz).
func _build_light() -> void:
	_mesh(self, Vector3(1.0, 0.02, 1.0), Vector3(0.0, INTERIOR.y - 0.01, -0.05), _materials().lamp)
	var light := OmniLight3D.new()
	light.name = "CabLight"
	light.position = Vector3(0.0, INTERIOR.y - 0.08, -0.05)
	light.omni_range = 3.2
	light.light_energy = 0.55
	# A queda suave: a cabine toda clara por igual, sem o anel claro nas
	# paredes perto da lâmpada.
	light.omni_attenuation = 0.25
	light.light_color = Color(1.0, 0.93, 0.84)
	# Pouco brilho no metal: sem a bola branca da lâmpada refletida nas portas
	# e nas paredes, que andaria junto com o olhar.
	light.light_specular = 0.12
	light.shadow_enabled = false
	add_child(light)


## O painel à altura da mão, na parede da direita de quem olha a porta por
## dentro (-X), perto da porta, virado para dentro (+X). Mostra o andar com a
## seta, o motivo do tranco e tem o botão (o E).
func _build_panel() -> void:
	_panel = Node3D.new()
	_panel.name = "Panel"
	var wall_x := -INTERIOR.x / 2.0
	_panel.position = Vector3(wall_x + 0.012, PANEL_CENTER_HEIGHT, INTERIOR.z / 2.0 - PANEL_FROM_DOOR)
	# O +Z do painel (para onde o texto olha) passa a apontar para +X.
	_panel.rotation.y = PI / 2.0
	add_child(_panel)
	_mesh(_panel, Vector3(PANEL_SIZE.y, PANEL_SIZE.x, 0.02), Vector3.ZERO, _materials().panel)
	# O visor (um retângulo escuro em cima) com o número e a seta.
	_mesh(_panel, Vector3(PANEL_SIZE.y - 0.06, 0.13, 0.004), Vector3(0.0, 0.15, 0.011), _materials().screen)
	_panel_floor = _text(_panel, 64, HubFonts.SIGN, HubTheme.TEXT_COLOR, Vector3(0.025, 0.15, 0.014))
	_panel_arrow = _arrow(_panel, Vector3(-0.075, 0.15, 0.014), 0.035)
	# O motivo do tranco, em letra pequena, quebrando a linha.
	_panel_reason = _text(_panel, 20, HubFonts.TEXT, HubTheme.TOAST_COLORS[0], Vector3(0.0, 0.035, 0.012))
	_panel_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_reason.width = (PANEL_SIZE.y - 0.04) / TEXT_PIXEL
	_panel_reason.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	# O botão: um disco de metal com um anel aceso, e o alvo do E em volta.
	var button_y := -0.12
	var disc := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.028
	cylinder.bottom_radius = 0.03
	cylinder.height = 0.012
	disc.mesh = cylinder
	disc.material_override = _materials().steel_bright
	disc.position = Vector3(0.0, button_y, 0.016)
	disc.rotation.x = PI / 2.0
	_panel.add_child(disc)
	_button_disc = disc
	_button_rest = disc.position.z
	_press_point = Node3D.new()
	_press_point.name = "PressPoint"
	_press_point.position = disc.position + Vector3(0.0, 0.0, 0.006)
	AvatarHand.press_with_finger(_press_point)
	_panel.add_child(_press_point)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.031
	torus.outer_radius = 0.038
	ring.mesh = torus
	ring.material_override = _materials().glow
	ring.position = Vector3(0.0, button_y, 0.012)
	ring.rotation.x = PI / 2.0
	_panel.add_child(ring)
	_button = PanelButton.new()
	_button.name = "Button"
	_button.cab = self
	_button.collision_layer = 4  # a camada 3, a do raio do olhar
	_button.collision_mask = 0
	_button.monitoring = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(PANEL_SIZE.y, PANEL_SIZE.x, 0.06)
	shape.shape = box
	shape.position = Vector3(0.0, 0.0, 0.03)
	_button.add_child(shape)
	_panel.add_child(_button)


## O mostrador em cima da porta: por dentro (para quem espera olhando a porta)
## e por fora (para quem chega pelo saguão, com o motivo do tranco).
func _build_door_displays() -> void:
	var y := DOOR_HEIGHT + (FRONT_HEIGHT - DOOR_HEIGHT) / 2.0
	# Por dentro: na pele de dentro, virado para dentro (-Z).
	var inner := Node3D.new()
	inner.name = "InnerDisplay"
	inner.position = Vector3(0.0, y, INTERIOR.z / 2.0 - 0.004)
	inner.rotation.y = PI
	add_child(inner)
	_mesh(inner, Vector3(0.36, 0.2, 0.004), Vector3.ZERO, _materials().screen)
	_inner_floor = _text(inner, 96, HubFonts.SIGN, HubTheme.TEXT_COLOR, Vector3(0.04, 0.0, 0.004))
	_inner_arrow = _arrow(inner, Vector3(-0.1, 0.0, 0.004), 0.05)
	# Por fora: na pele de fora, virado para fora (+Z).
	var outer := Node3D.new()
	outer.name = "OuterDisplay"
	outer.position = Vector3(0.0, y, _front_outer_z() + 0.004)
	add_child(outer)
	_mesh(outer, Vector3(0.6, 0.3, 0.004), Vector3.ZERO, _materials().screen)
	_outer_floor = _text(outer, 96, HubFonts.SIGN, HubTheme.TEXT_COLOR, Vector3(0.04, 0.05, 0.004))
	_outer_arrow = _arrow(outer, Vector3(-0.1, 0.05, 0.004), 0.05)
	_outer_reason = _text(outer, 36, HubFonts.TEXT, HubTheme.TOAST_COLORS[0], Vector3(0.0, -0.08, 0.004))
	_outer_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outer_reason.width = 0.56 / TEXT_PIXEL


## Os sons saem da própria cabine (3D, canal "Efeitos"): quem está no saguão
## ouve a porta e o "plim" vindo dela.
func _build_sounds() -> void:
	_door_player = _sound(DOOR_SOUND, -10.0, Vector3(0.0, DOOR_HEIGHT, INTERIOR.z / 2.0))
	_hum_player = _sound(HUM_SOUND, -8.0, Vector3(0.0, INTERIOR.y, 0.0))
	_chime_player = _sound(CHIME_SOUND, -6.0, Vector3(0.0, DOOR_HEIGHT + 0.2, INTERIOR.z / 2.0))


func _sound(stream: AudioStream, volume_db: float, at: Vector3) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = &"Efeitos"
	player.volume_db = volume_db
	player.unit_size = 3.0
	player.position = at
	add_child(player)
	return player


# --- Peças ---------------------------------------------------------------------

## Uma caixa com colisão (no corpo dado) e com malha.
func _box(body: CollisionObject3D, size: Vector3, center: Vector3, material: Material) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = center
	body.add_child(shape)
	_mesh(body, size, center, material)


## Uma caixa só de aparência.
func _mesh(parent: Node3D, size: Vector3, center: Vector3, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = center
	parent.add_child(mesh)
	return mesh


## Um texto 3D aceso (sem luz), com a fonte e a cor do tema do hub.
func _text(parent: Node3D, font_size: int, font: Font, color: Color, at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.font = font
	label.font_size = font_size
	label.pixel_size = TEXT_PIXEL
	label.outline_size = 0
	label.modulate = color
	label.double_sided = false
	label.position = at
	parent.add_child(label)
	return label


## A seta do andar: um triângulo aceso, apontando para cima (girado meia volta
## no Z, aponta para baixo).
func _arrow(parent: Node3D, at: Vector3, size: float) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(size, size * 0.8, 0.004)
	mesh.mesh = prism
	mesh.material_override = _materials().glow
	mesh.position = at
	mesh.visible = false
	parent.add_child(mesh)
	return mesh


## Os materiais, criados uma vez e usados por todas as cabines.
static func _materials() -> Dictionary:
	if not _shared.is_empty():
		return _shared
	var steel := StandardMaterial3D.new()
	# As paredes: metal pintado (pouco espelho), num cinza quente.
	steel.albedo_color = Color(0.66, 0.65, 0.63)
	steel.metallic = 0.2
	steel.roughness = 0.55
	var steel_bright := steel.duplicate() as StandardMaterial3D
	steel_bright.albedo_color = Color(0.8, 0.82, 0.85)
	steel_bright.roughness = 0.25
	var door := steel.duplicate() as StandardMaterial3D
	# As portas: aço escovado, um pouco mais de metal que as paredes.
	door.albedo_color = Color(0.7, 0.72, 0.75)
	door.metallic = 0.5
	door.roughness = 0.4
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.16, 0.17, 0.19)
	floor_mat.roughness = 0.7
	var ceiling := StandardMaterial3D.new()
	ceiling.albedo_color = Color(0.85, 0.85, 0.83)
	ceiling.roughness = 0.6
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.1, 0.11, 0.12)
	trim.metallic = 0.6
	trim.roughness = 0.35
	var panel := StandardMaterial3D.new()
	panel.albedo_color = Color(0.2, 0.21, 0.23)
	panel.metallic = 0.7
	panel.roughness = 0.3
	var screen := StandardMaterial3D.new()
	# O visor é uma tela: acende sozinho e não reflete a lâmpada.
	screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen.albedo_color = HubTheme.PANEL_STRONG_COLOR
	screen.albedo_color.a = 1.0
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(1.0, 0.95, 0.88)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.93, 0.84)
	lamp.emission_energy_multiplier = 2.0
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = HubTheme.TOAST_COLORS[0]
	_shared = {
		"steel": steel, "steel_bright": steel_bright, "door": door, "floor": floor_mat,
		"ceiling": ceiling, "trim": trim, "panel": panel, "screen": screen, "lamp": lamp, "glow": glow,
	}
	return _shared
