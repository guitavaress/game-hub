class_name HomeMirror
extends Node3D
## O ESPELHO da casa (Fase 13.10): você se vê nele, com o avatar escolhido.
##
## Como funciona (só de perto, decisão 4 do plano da fase):
##   - o reflexo mostra o corpo INTEIRO do jogador (Fase 20.3: o PlayerAvatar,
##     pedido ao jogador do grupo "player"). Na primeira pessoa ele fica numa
##     camada que só o espelho enxerga (AvatarBody.REFLECTION_LAYER): o jogador
##     não vê a própria cabeça por dentro, mas o reflexo vê;
##   - uma segunda câmera fica no ponto "refletido" da câmera do jogador (atrás
##     da parede), virada de frente para o espelho, e desenha num SubViewport
##     só dela. O recorte dela (projeção FRUSTUM com deslocamento) bate com a
##     moldura, e o plano de corte fica no vidro: nada atrás da parede aparece;
##   - o vidro mostra essa imagem espelhada na horizontal;
##   - o reflexo tem a luz ambiente da sala, as luzes dela com sombra (menos na
##     Leve) e uma luz só dele, fraca, a do rosto (Fase 25.2);
##   - ele entrega a luz como ela é, sem filme (HDR): o vidro passa pelo mesmo
##     filme da tela, e a sala no espelho sai igual à sala de verdade. Só o que
##     brilharia mais que a barra de luz da moldura é segurado (sem véu);
##   - Fase 23.5: o espelho não vê a cidade. Onde fica a janela, ele vê o
##     retrato que a casa põe atrás do vidro (na camada do reflexo), com o
##     vidro de verdade (as gotas, o véu) na frente;
##   - o SubViewport SÓ desenha com o jogador em casa, a até ACTIVE_DISTANCE do
##     vidro, na frente dele e com o vidro na tela. Fora disso fica desligado e
##     o vidro guarda a última imagem. Na Leve, desenha um quadro sim, um não.
##
## O PROVADOR (Fase 13.11; a 25.4 o virou para você): olhar o espelho e apertar E
## foca nele (player.focus_on). Quem tem o foco é o espelho, que cumpre o mesmo
## contrato da tela do computador (get_camera_pose e set_focused):
##   - a câmera vai a um lugar e não se mexe mais. Ela fica de lado, para o corpo não
##     tapar o reflexo: da esquerda para a direita, o avatar inteiro, o espelho com as
##     costas dele e o painel (AvatarPanel). O lugar sai do FOV e do formato da tela;
##   - o seu avatar fica em frente ao vidro (hold_pose; a câmera do jogador também o
##     vê), vira-se para você e gira com o mouse (arrastando) ou com o analógico direito,
##     com um pouco de inércia;
##   - a luz do provador só existe nesse tempo;
##   - Esc (ou B) volta, e o corpo volta ao jogador.
##
## Convenção: a origem fica no chão, no meio do espelho, e a FRENTE (+Z) aponta
## para dentro da sala.

## Avisa quando o foco começa (true) e termina (false).
signal focus_changed(focused: bool)

## Tamanho do vidro (largura, altura) e altura do centro dele. A proporção é a
## mesma das resoluções do GraphicsQuality.mirror_resolution (8:15).
const GLASS_SIZE: Vector2 = Vector2(1.0, 1.875)
const GLASS_CENTER_Y: float = 1.12
const FRAME_WIDTH: float = 0.08
const FRAME_DEPTH: float = 0.06
const FRAME_WOOD: Color = Color(0.22, 0.14, 0.08)
## A arandela em cima da moldura (Fase 17.2): a sala ficou com poças de luz e
## cantos escuros, e o espelho precisa de luz para quem se olha nele.
const SCONCE_COLOR: Color = Color(1.0, 0.78, 0.55)
const SCONCE_ENERGY: float = 1.1
## O brilho da barra (Fase 25.2), de dia; à noite a casa o baixa sozinha
## (Home.GLOW_NIGHT_SCALE). Parece acesa e fica abaixo do que o glow espalha (só
## por volta das 18h30 passa um pouco): acima disso, o halo vira um véu por cima
## do vidro (a medida: tools/medir_brilho_espelho.gd).
const SCONCE_GLOW: float = 0.9
## Na Leve não há olho automático que abra à noite nem glow largo: com o brilho de
## cima, a barra pareceria apagada.
const SCONCE_GLOW_LIGHT: float = 2.6
## A luz do rosto (Fase 25.2): só o espelho a vê. Fica ATRÁS do vidro e um pouco
## de lado, para chegar quase igual a quem está perto (o provador) e longe.
const FACE_LIGHT_SPOT: Vector3 = Vector3(0.6, 1.8, -1.0)
const FACE_LIGHT_ENERGY: float = 3.0
const FACE_LIGHT_RANGE: float = 5.0
## Até onde (m, do jogador ao vidro, medido no chão) o espelho desenha.
const ACTIVE_DISTANCE: float = 4.5
## Até onde (m) a câmera do espelho enxerga além do vidro.
const MIRROR_FAR: float = 12.0
## Onde o avatar fica no provador: em frente ao vidro e um pouco para o lado.
const FITTING_SPOT: Vector3 = Vector3(-0.4, 0.0, 1.2)
## De que lado do corpo a câmera fica (graus, a partir da frente do vidro), a altura
## dela e quanto (m) da altura cabe no quadro na distância do corpo: o avatar mais alto,
## com o chapéu, e uma folga.
const VIEW_ANGLE: float = 45.0
const VIEW_HEIGHT: float = 1.02
const VIEW_TALL: float = 2.65
## O giro do avatar: a virada da chegada (rad/s), o arrasto (rad por pixel), o analógico
## no fim do curso (rad/s), quanto (s) a inércia leva para sumir quase toda e a maior
## velocidade dela (rad/s): um puxão no mouse não faz o avatar rodopiar.
const ENTER_TURN_SPEED: float = 3.6
const DRAG_TURN: float = 0.01
const STICK_TURN: float = 3.5
const SPIN_TIME: float = 0.18
const SPIN_MAX: float = 5.0
## A luz do provador, a partir dos pés do corpo e virada com a câmera: do alto e um
## pouco de lado, para o rosto ter volume. A força é menor de dia, quando a sala já é clara.
const FITTING_LIGHT_SPOT: Vector3 = Vector3(-0.7, 2.3, 1.7)
const FITTING_LIGHT_DAY: float = 0.6
const FITTING_LIGHT_NIGHT: float = 2.6
## Um personagem de cada tipo de material (o comum, o transparente e o com relevo e metal).
## Na primeira vez num computador, a placa leva uns 100 ms para preparar cada tipo, e a tela
## trava. O espelho os prepara ao nascer, no primeiro segundo da abertura do hub.
const WARM_UP: Array[String] = ["skelly", "astronacho", "astronauta"]
## Dica do E no cartão.
const ACTION_TEXT: String = "{interact} para trocar de roupa"
const GLASS_SHADER: Shader = preload("res://worlds/home/home_mirror.gdshader")

var _viewport: SubViewport
var _camera: Camera3D
var _environment: Environment
var _glass: MeshInstance3D
var _sconce_material: StandardMaterial3D
var _active: bool = false
var _every_other_frame: bool = false
var _frame: int = 0
var _focused: bool = false
var _player: Node = null
var _panel: AvatarPanel
var _fitting_light: SpotLight3D
## O giro do avatar no provador: quanto (rad) falta da virada da chegada, e a
## velocidade (rad/s) de agora.
var _enter_turn: float = 0.0
var _spin: float = 0.0
## Os materiais dos personagens já foram preparados? Vale para o hub inteiro: outra casa
## tem outro espelho, mas a placa já os conhece.
static var _warm: bool = false


func _ready() -> void:
	add_to_group("home_mirror")
	_build_frame()
	_build_viewport()
	_build_glass()
	_build_look_area()
	_panel = AvatarPanel.new()
	_panel.name = "AvatarPanel"
	_panel.walk_chosen.connect(_on_walk_chosen)
	add_child(_panel)
	_apply_quality()
	AppConfig.settings_changed.connect(_on_settings_changed)
	_warm_up()


## Esc no provador volta para a sala (a tela do computador faz o mesmo).
func _input(event: InputEvent) -> void:
	if not _focused:
		return
	if event.is_action_pressed("release_mouse") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _player != null and _player.has_method("leave_focus"):
			_player.leave_focus()


func _process(delta: float) -> void:
	if _focused:
		_turn_avatar(delta)
	var player := _find_player()
	var camera := player.get_viewport().get_camera_3d() if player != null else null
	var on := camera != null and _should_draw(player, camera)
	_set_active(on)
	if not on:
		return
	_place_camera(camera.global_position)
	_apply_room_light()
	(_glass.material_override as ShaderMaterial).set_shader_parameter("limit", _sconce_material.emission_energy_multiplier)
	_frame += 1
	if _every_other_frame and _frame % 2 == 1:
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	else:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


# --- Provador (o contrato do player.focus_on) ------------------------------------

func get_look_info() -> Dictionary:
	return {"title": "Espelho", "detail": "Escolher o seu visual", "action": ACTION_TEXT}


## E apertado olhando para o espelho (o jogador já confere se pode interagir).
func interact(player: Node) -> void:
	if player.has_method("focus_on"):
		player.focus_on(self)


## Onde a câmera fica no provador. A distância sai do FOV (o corpo inteiro cabe na
## altura), e o giro dela põe o corpo no meio do que o painel deixa livre.
func get_camera_pose(fov_degrees: float, aspect: float) -> Transform3D:
	var tall := tan(deg_to_rad(fov_degrees) / 2.0)
	var aside := atan((_panel.free_share() - 1.0) * tall * aspect)
	var away := VIEW_TALL / 2.0 / tall / cos(aside)
	var spot := FITTING_SPOT + _to_viewer() * away + Vector3.UP * VIEW_HEIGHT
	var look := Basis(Vector3.UP, deg_to_rad(VIEW_ANGLE) + aside)
	return global_transform.orthonormalized() * Transform3D(look, spot)


## Do corpo no provador para a câmera, no chão (no espaço do espelho).
static func _to_viewer() -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP, deg_to_rad(VIEW_ANGLE))


func set_focused(on: bool, player: Node = null) -> void:
	if on == _focused:
		return
	_focused = on
	var avatar := _avatar_of(player if on else _player)
	if avatar != null:
		if on:
			# Chega de frente para o vidro (+Z do corpo = para o vidro) e vira-se para a
			# câmera pelo lado mais curto (_turn_avatar).
			avatar.hold_pose(Transform3D(Basis.looking_at(get_normal()), to_global(FITTING_SPOT)))
			_enter_turn = deg_to_rad(VIEW_ANGLE - 180.0)
			_spin = 0.0
		else:
			avatar.release_pose()
	_player = player if on else null
	if on:
		_build_fitting_light()
	else:
		_fitting_light.queue_free()
	_panel.show_panel(on)
	focus_changed.emit(on)


## Um quadro do provador: a virada da chegada, com os pés, até você mexer; depois, o
## mouse leva o corpo junto, o analógico pede uma velocidade, e a inércia faz o resto.
func _turn_avatar(delta: float) -> void:
	var avatar := _avatar_of(_player)
	if avatar == null or delta <= 0.0:
		return
	_panel.set_loading(avatar.get_full_body().is_loading())
	_set_fitting_energy()
	var stick := Input.get_axis("look_left", "look_right")
	var dragging := _panel.is_dragging()
	var drag := _panel.take_drag() * DRAG_TURN
	if dragging or drag != 0.0 or stick != 0.0:
		_enter_turn = 0.0
	if _enter_turn != 0.0:
		var step := clampf(_enter_turn, -ENTER_TURN_SPEED * delta, ENTER_TURN_SPEED * delta)
		_enter_turn -= step
		avatar.turn_pose(step, true)
		return
	var goal := clampf(drag / delta, -SPIN_MAX, SPIN_MAX) if dragging else stick * STICK_TURN
	_spin = lerpf(_spin, goal, 1.0 - exp(-delta / (0.05 if dragging or stick != 0.0 else SPIN_TIME)))
	var turn := drag if dragging or drag != 0.0 else _spin * delta
	if absf(turn) > 0.0001:
		avatar.turn_pose(turn)


## Um jeito de andar escolhido no painel: o avatar anda no lugar, para mostrá-lo.
func _on_walk_chosen() -> void:
	var avatar := _avatar_of(_player)
	if avatar != null:
		avatar.walk_in_place()


func is_focused() -> bool:
	return _focused


func get_panel() -> AvatarPanel:
	return _panel


## O espelho está desenhando agora?
func is_active() -> bool:
	return _active


func get_viewport_node() -> SubViewport:
	return _viewport


func get_mirror_camera() -> Camera3D:
	return _camera


## O corpo que o espelho reflete: o inteiro do jogador (null sem jogador).
func get_body() -> AvatarBody:
	var avatar := _avatar_of(_find_player())
	return avatar.get_full_body() if avatar != null else null


## Meio do vidro e a frente dele (o lado da sala), no mundo.
func get_glass_center() -> Vector3:
	return to_global(Vector3(0.0, GLASS_CENTER_Y, FRAME_DEPTH + 0.004))


func get_normal() -> Vector3:
	return global_basis.z.normalized()


## Onde fica, do outro lado do vidro, o reflexo de um ponto da sala.
func reflect_point(point: Vector3) -> Vector3:
	var normal := get_normal()
	return point - 2.0 * (point - get_glass_center()).dot(normal) * normal


## Desenhar ou não: em casa, perto, na frente do vidro e com ele na tela.
## "Perto" é medido pelo JOGADOR (Fase 20.4): na terceira pessoa a câmera fica
## atrás dele, e, medido por ela, o espelho quase não ligaria. A câmera só
## precisa estar na frente do vidro (o reflexo sai dela) e ver o vidro.
func _should_draw(player: Node3D, camera: Camera3D) -> bool:
	if not player.has_method("is_indoors") or not player.is_indoors():
		return false
	var center := get_glass_center()
	if (camera.global_position - center).dot(get_normal()) < 0.1:
		return false
	var body := player.global_position
	body.y = center.y  # a distância no chão (a altura do olho não importa)
	# No provador, quem está na frente do vidro é o avatar, esteja o jogador onde estiver.
	if not _focused and ((body - center).dot(get_normal()) < 0.1 or body.distance_to(center) > ACTIVE_DISTANCE):
		return false
	for corner in _glass_corners():
		if camera.is_position_in_frustum(corner):
			return true
	return false


## O meio e os quatro cantos do vidro, no mundo.
func _glass_corners() -> Array[Vector3]:
	var half := GLASS_SIZE / 2.0
	var z := FRAME_DEPTH + 0.004
	var corners: Array[Vector3] = [to_global(Vector3(0.0, GLASS_CENTER_Y, z))]
	for x in [-half.x, half.x]:
		for y in [-half.y, half.y]:
			corners.append(to_global(Vector3(x, GLASS_CENTER_Y + y, z)))
	return corners


func _set_active(on: bool) -> void:
	if on == _active:
		return
	_active = on
	if not on:
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Câmera do espelho no reflexo do olho, de frente para o vidro (olhando para
## dentro da sala), com o recorte na moldura e o corte no plano do vidro.
func _place_camera(eye: Vector3) -> void:
	var normal := get_normal()
	var distance := maxf((eye - get_glass_center()).dot(normal), 0.05)
	var mirrored := reflect_point(eye)
	# -Z da câmera = a normal (olha para a sala); o "para cima" é o do espelho.
	var up := global_basis.y.normalized()
	var z_axis := -normal
	var x_axis := up.cross(z_axis).normalized()
	_camera.global_transform = Transform3D(Basis(x_axis, up, z_axis), mirrored)
	var local := _camera.global_transform.affine_inverse() * get_glass_center()
	_camera.set_frustum(GLASS_SIZE.y, Vector2(local.x, local.y), distance, distance + MIRROR_FAR)


## A luz do reflexo é a da sala (Fase 23.5: a casa não tem mais um ambiente
## próprio): o fundo do tema e a luz ambiente que a sonda da sala dá agora.
## Sem casa (um espelho solto, num teste), fundo preto e uma luz fraca.
func _apply_room_light() -> void:
	var home := get_parent() as Home
	if home == null or home.get_profile() == null:
		_environment.background_color = Color.BLACK
		_environment.ambient_light_color = Color.WHITE
		_environment.ambient_light_energy = 0.3
		return
	_environment.background_color = home.get_profile().background_color
	_environment.ambient_light_color = home.room_ambient_color()
	_environment.ambient_light_energy = home.room_ambient_energy()


func _find_player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


## O corpo (PlayerAvatar) de um jogador, ou null.
func _avatar_of(player: Node) -> Node3D:
	if player != null and player.has_method("get_avatar"):
		return player.get_avatar() as Node3D
	return null


func _on_settings_changed(section: String, key: String) -> void:
	if section == "video" and key == "quality":
		_apply_quality()


## A resolução do reflexo, as bordas, as luzes da sala, o "um quadro sim, um não" e o brilho da barra vêm da qualidade.
func _apply_quality() -> void:
	var level := AppConfig.get_quality()
	_viewport.size = GraphicsQuality.mirror_resolution(level)
	_viewport.msaa_3d = GraphicsQuality.mirror_msaa(level)
	_viewport.positional_shadow_atlas_size = GraphicsQuality.mirror_shadows(level)
	_camera.set_cull_mask_value(15, _viewport.positional_shadow_atlas_size > 0)
	_every_other_frame = GraphicsQuality.mirror_every_other_frame(level)
	# Uma tela escondida nova nasce com lixo de memória (a Godot não a limpa), e em HDR ele pode
	# brilhar sem limite. Um desenho já, mesmo com o espelho desligado, põe a sala no lugar.
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_frame = 1
	# A casa guarda o brilho de dia da barra na marca dela e o acerta com a hora.
	var glow := SCONCE_GLOW if GraphicsQuality.cinema_light(level) else SCONCE_GLOW_LIGHT
	_sconce_material.set_meta(Home.GLOW_ENERGY_META, glow)
	_sconce_material.emission_energy_multiplier = glow
	var home := get_parent() as Home
	if home != null and home.is_node_ready():
		home.set_night(home.get_night())


# --- Montagem -------------------------------------------------------------------

## A moldura de madeira escura em volta do vidro, com colisão (o jogador não
## entra no espelho).
func _build_frame() -> void:
	var wood := HomeMaterials.wood(FRAME_WOOD, false, 0.4)
	var outer := GLASS_SIZE + Vector2(FRAME_WIDTH * 2.0, FRAME_WIDTH * 2.0)
	var back := HomeDecor.make_box(self, "MirrorBack", Vector3(outer.x, outer.y, 0.02),
			Vector3(0.0, GLASS_CENTER_Y, 0.01), wood, true)
	back.set_meta("mirror_part", true)
	var half := GLASS_SIZE / 2.0
	for y in [-half.y - FRAME_WIDTH / 2.0, half.y + FRAME_WIDTH / 2.0]:
		HomeDecor.make_box(self, "MirrorFrame", Vector3(outer.x, FRAME_WIDTH, FRAME_DEPTH),
				Vector3(0.0, GLASS_CENTER_Y + y, FRAME_DEPTH / 2.0), wood, false)
	for x in [-half.x - FRAME_WIDTH / 2.0, half.x + FRAME_WIDTH / 2.0]:
		HomeDecor.make_box(self, "MirrorFrame", Vector3(FRAME_WIDTH, GLASS_SIZE.y, FRAME_DEPTH),
				Vector3(x, GLASS_CENTER_Y, FRAME_DEPTH / 2.0), wood, false)
	_build_sconce(GLASS_CENTER_Y + half.y + FRAME_WIDTH)


## A arandela: uma barra acesa logo acima da moldura e a luz quente que ela faz,
## na frente do vidro (sem sombra).
## Fase 25.2: a cor de base da barra é PRETA. A luz fica a um palmo dela, e uma
## base clara, acesa por essa luz, passava do limiar do glow com qualquer brilho.
## A LUZ DO ROSTO (25.2): uma câmera só enxerga as luzes das camadas ("layers") do
## cull_mask dela, e a do espelho não vê a camada 1, a de fábrica. Nenhuma luz da
## sala chegava ao reflexo: o corpo só tinha a luz ambiente, chapado e azulado.
## Esta fica só na camada do reflexo: acende o que se vê no vidro, e a sala não
## clareia. A light_cull_mask fica a de fábrica (longe do defeito da 24.1).
func _build_sconce(top: float) -> void:
	_sconce_material = StandardMaterial3D.new()
	_sconce_material.albedo_color = Color.BLACK
	_sconce_material.metallic_specular = 0.0
	_sconce_material.emission_enabled = true
	_sconce_material.emission = SCONCE_COLOR  # a força: _apply_quality
	HomeDecor.make_box(self, "MirrorSconce", Vector3(GLASS_SIZE.x * 0.7, 0.04, 0.08),
			Vector3(0.0, top + 0.08, 0.06), _sconce_material, false)
	var light := OmniLight3D.new()
	light.name = "MirrorLight"
	light.light_color = SCONCE_COLOR
	light.light_energy = SCONCE_ENERGY
	light.omni_range = 3.2
	light.position = Vector3(0.0, top, 0.45)
	add_child(light)
	var face := OmniLight3D.new()
	face.name = "FaceLight"
	face.light_color = SCONCE_COLOR
	face.light_energy = FACE_LIGHT_ENERGY
	face.light_specular = 0.0  # sem um ponto de brilho de uma luz que ninguém vê
	face.omni_range = FACE_LIGHT_RANGE
	face.position = FACE_LIGHT_SPOT
	face.layers = AvatarBody.reflection_layers()
	add_child(face)


## Prepara os materiais dos personagens (WARM_UP) num corpo que ninguém vê e que some em
## seguida.
func _warm_up() -> void:
	if _warm:
		return
	_warm = true
	var body := AvatarBody.new()
	body.name = "WarmUp"
	body.visible = false
	add_child(body)
	for id in WARM_UP:
		var spec := AvatarSpec.new()
		spec.body = id
		body.apply_spec(spec)
		while body.is_loading():
			if not is_inside_tree():
				return
			await get_tree().process_frame
	body.queue_free()


## A LUZ DO PROVADOR (25.4): virado para você, o avatar fica de costas para a arandela, e a
## luz do rosto só existe no reflexo. Esta vem do lado da câmera e só existe com o provador
## aberto (a casa, que escala as luminárias dela com a hora, não a conhece). Sem sombra e
## com a máscara de fábrica: ela acende a sala também, e não cria o par de luz e camada da
## 24.1. O espelho não a vê.
func _build_fitting_light() -> void:
	_fitting_light = SpotLight3D.new()
	_fitting_light.name = "FittingLight"
	_fitting_light.light_color = SCONCE_COLOR.lerp(Color.WHITE, 0.6)
	_fitting_light.light_specular = 0.2
	_fitting_light.spot_range = 5.0
	_fitting_light.spot_angle = 32.0
	_set_fitting_energy()
	add_child(_fitting_light)
	var from := FITTING_SPOT + FITTING_LIGHT_SPOT.rotated(Vector3.UP, deg_to_rad(VIEW_ANGLE))
	_fitting_light.transform = Transform3D(Basis.looking_at(FITTING_SPOT + Vector3.UP - from), from)


func _set_fitting_energy() -> void:
	var home := get_parent() as Home
	_fitting_light.light_energy = lerpf(FITTING_LIGHT_DAY, FITTING_LIGHT_NIGHT, home.get_night() if home != null else 1.0)


## A "tela escondida" do reflexo e a câmera dela, com um ambiente próprio: sem
## SSAO, brilho nem névoa. O que muda com a qualidade está no _apply_quality.
func _build_viewport() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "Reflection"
	_viewport.use_hdr_2d = true
	_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_camera = Camera3D.new()
	_camera.name = "MirrorCamera"
	_camera.projection = Camera3D.PROJECTION_FRUSTUM
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.environment = _environment
	# Atributos neutros, sem exposição automática (Fase 22.2): o reflexo fica
	# como antes da fase, e o "olho" automático da cidade (que é do mundo
	# inteiro) não entra no espelho.
	_camera.attributes = CameraAttributesPractical.new()
	# Vê o interior da casa e a camada do reflexo (o corpo inteiro e, Fase
	# 23.5, o retrato que a casa põe atrás do vidro da janela); nada da cidade
	# (ver a cidade custaria ~70 FPS) nem o corpo de primeira pessoa.
	_camera.cull_mask = Home.INTERIOR_LAYER_MASK | AvatarBody.reflection_layers()
	_viewport.add_child(_camera)


## O vidro: a imagem do reflexo, espelhada na horizontal, sem luz própria.
func _build_glass() -> void:
	_glass = MeshInstance3D.new()
	_glass.name = "MirrorGlass"
	var quad := QuadMesh.new()
	quad.size = GLASS_SIZE
	_glass.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = GLASS_SHADER
	material.set_shader_parameter("reflection", _viewport.get_texture())
	_glass.material_override = material
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glass.position = Vector3(0.0, GLASS_CENTER_Y, FRAME_DEPTH + 0.004)
	add_child(_glass)


## Alvo "olhável" (camada 3): o raio da câmera acha o espelho por aqui.
func _build_look_area() -> void:
	var look := Area3D.new()
	look.name = "LookArea"
	look.collision_layer = 4
	look.collision_mask = 0
	look.monitoring = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(GLASS_SIZE.x + 0.2, GLASS_SIZE.y + 0.2, 0.2)
	shape.shape = box
	shape.position = Vector3(0.0, GLASS_CENTER_Y, 0.1)
	look.add_child(shape)
	add_child(look)
