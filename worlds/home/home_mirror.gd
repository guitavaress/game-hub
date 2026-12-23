class_name HomeMirror
extends Node3D
## O ESPELHO da casa (Fase 13.10): você se vê nele, com o avatar escolhido.
##
## Como funciona (resolução baixa e só de perto, decisão 4 do plano da fase):
##   - o reflexo mostra o corpo INTEIRO do jogador (Fase 20.3: o PlayerAvatar,
##     pedido ao jogador do grupo "player"). Na primeira pessoa ele fica numa
##     camada que só o espelho enxerga (AvatarBody.REFLECTION_LAYER): o jogador
##     não vê a própria cabeça por dentro, mas o reflexo vê;
##   - uma segunda câmera fica no ponto "refletido" da câmera do jogador (atrás
##     da parede), virada de frente para o espelho, e desenha num SubViewport
##     pequeno. O recorte dela (projeção FRUSTUM com deslocamento) bate com a
##     moldura, e o plano de corte fica no vidro: nada atrás da parede aparece;
##   - o vidro mostra essa imagem espelhada na horizontal;
##   - Fase 25.2: o reflexo tem a luz ambiente da sala e uma luz só dele (a do
##     rosto); as luminárias ele não vê, e assim fica barato;
##   - Fase 23.5: o espelho não vê a cidade. Onde fica a janela, ele vê o
##     retrato que a casa põe atrás do vidro (na camada do reflexo), com o
##     vidro de verdade (as gotas, o véu) na frente;
##   - o SubViewport SÓ desenha com o jogador em casa, a até ACTIVE_DISTANCE do
##     vidro, na frente dele e com o vidro na tela. Fora disso fica desligado e
##     o vidro guarda a última imagem. Na Leve, desenha um quadro sim, um não.
##
## O PROVADOR (Fase 13.11): olhar o espelho e apertar E foca nele
## (player.focus_on): a câmera recua e se afasta para o lado, o seu avatar fica
## parado em frente ao vidro (o corpo pede a pose: hold_pose; a câmera do
## jogador também o vê) e o painel (AvatarPanel) aparece à direita, com os
## visuais e as cores prontas. Esc volta. Quem tem o foco é o espelho, que cumpre
## o mesmo contrato da tela do computador (get_camera_pose e set_focused).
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
const FACE_LIGHT_ENERGY: float = 6.0
const FACE_LIGHT_RANGE: float = 5.0
## O filme do reflexo (Fase 25.2): uma curva suave, em vez de cortar no branco. Até
## FILM_WHITE vezes o branco ainda há detalhe; a exposição devolve aos tons médios o
## que a curva tira (o corpo no vidro tem o brilho dele visto sem o espelho).
const FILM_WHITE: float = 3.0
const FILM_EXPOSURE: float = 1.35
## Até onde (m, do jogador ao vidro, medido no chão) o espelho desenha.
const ACTIVE_DISTANCE: float = 4.5
## Até onde (m) a câmera do espelho enxerga além do vidro.
const MIRROR_FAR: float = 12.0
## Provador: de quanto (m) a câmera recua do vidro, quanto ela se afasta para o
## lado (o espelho fica à esquerda, e o painel à direita) e a altura dela.
const FOCUS_DISTANCE: float = 2.4
const FOCUS_SIDE: float = 1.0
const FOCUS_HEIGHT: float = 1.25
## Onde o avatar fica parado no provador, na frente do vidro.
const FITTING_SPOT: float = 1.1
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


func _ready() -> void:
	add_to_group("home_mirror")
	_build_frame()
	_build_viewport()
	_build_glass()
	_build_look_area()
	_panel = AvatarPanel.new()
	_panel.name = "AvatarPanel"
	add_child(_panel)
	_apply_quality()
	AppConfig.settings_changed.connect(_on_settings_changed)


## Esc no provador volta para a sala (a tela do computador faz o mesmo).
func _input(event: InputEvent) -> void:
	if not _focused:
		return
	if event.is_action_pressed("release_mouse") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _player != null and _player.has_method("leave_focus"):
			_player.leave_focus()


func _process(_delta: float) -> void:
	var player := _find_player()
	var camera := player.get_viewport().get_camera_3d() if player != null else null
	var on := camera != null and _should_draw(player, camera)
	_set_active(on)
	if not on:
		return
	_place_camera(camera.global_position)
	_apply_room_light()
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


## Onde a câmera fica no provador: de frente para o vidro, recuada e deslocada
## para o lado, para o painel não cobrir o espelho.
func get_camera_pose(_fov_degrees: float, _aspect: float) -> Transform3D:
	var spot := to_global(Vector3(FOCUS_SIDE, FOCUS_HEIGHT, FOCUS_DISTANCE))
	return Transform3D(global_basis.orthonormalized(), spot)


func set_focused(on: bool, player: Node = null) -> void:
	if on == _focused:
		return
	_focused = on
	var avatar := _avatar_of(player if on else _player)
	if avatar != null:
		if on:
			# O avatar fica parado na frente do vidro, de frente para ele (a
			# câmera do jogador está noutro lugar). +Z do corpo = para o vidro.
			avatar.hold_pose(Transform3D(Basis.looking_at(get_normal()), to_global(Vector3(0.0, 0.0, FITTING_SPOT))))
		else:
			avatar.release_pose()
	_player = player if on else null
	_panel.show_panel(on)
	focus_changed.emit(on)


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
	if (body - center).dot(get_normal()) < 0.1 or body.distance_to(center) > ACTIVE_DISTANCE:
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


## A resolução do reflexo, o "um quadro sim, um não" e o brilho da barra vêm da qualidade.
func _apply_quality() -> void:
	var level := AppConfig.get_quality()
	_viewport.size = GraphicsQuality.mirror_resolution(level)
	_every_other_frame = GraphicsQuality.mirror_every_other_frame(level)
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


## A "tela escondida" do reflexo e a câmera dela. Sem sombras, sem MSAA e com
## um ambiente próprio, sem SSAO, brilho nem névoa (o mais barato possível).
func _build_viewport() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "Reflection"
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_viewport.positional_shadow_atlas_size = 0
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	# Só uma curva para os claros: a imagem do vidro passa de novo pelo "filme de
	# cor" da tela (AgX). Com o AgX aqui também, o reflexo sairia escuro demais. Com
	# o filme neutro (até a 25.2), todo claro virava um branco chapado.
	_environment.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
	_environment.tonemap_white = FILM_WHITE
	_environment.tonemap_exposure = FILM_EXPOSURE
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
