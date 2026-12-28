class_name Player
extends CharacterBody3D
## Jogador em primeira ou terceira pessoa.
##
## - Mouse gira a visão; W/A/S/D anda; Espaço pula; Shift corre.
## - Esc abre o menu de pausa (PauseMenu) e Tab abre a busca de jogos
##   (GameSearch); os dois vêm junto com o jogador, como o HUD.
## - E numa tela 3D (Screen3D) aproxima a câmera dela (focus_on); Esc devolve
##   (leave_focus).
## - Um raio invisível (RayCast3D) sai da câmera. Se ele acertar algo que tenha
##   o método get_look_label(), o texto aparece no HUD. É um "contrato" simples:
##   qualquer coisa olhável (portal hoje, NPC de amigo na fase 5) só precisa ter
##   esse método. Quem quiser um cartão mais completo (categoria, amigos, cor
##   da mira) tem get_look_info(), que devolve um dicionário.
## - O seu corpo (Fase 20.3) é um PlayerAvatar, filho deste nó: olhando para
##   baixo, você vê o tronco, os braços, as pernas e os pés, e ele faz sombra.
## - TERCEIRA PESSOA (Fase 20.4): V (ou R3) alterna a visão. A câmera é a mesma;
##   ela sai para a ponta de um braço (SpringArm3D, criado por código e preso à
##   cabeça), atrás do ombro direito. O braço bate no mundo (prédios, árvores,
##   paredes e teto da casa) e encolhe: a câmera se aproxima e não atravessa.
##   Encolhido demais (ARM_CLOSE), o corpo some da câmera até haver espaço.
##   A escolha fica no config.cfg ([controls] view).
## - DEITAR (Fase 23.12): quem conduz é a cama (HomeBed). Aqui ficam só as
##   três portas dela: start_rest (o jogador para), lie_on_pillow (a câmera da
##   primeira pessoa troca de lugar, com a tela escura) e end_rest (de pé, ao
##   lado da cama). Nenhuma leva a câmera voando.
## - A MÃO (Fase 24.10): a porta e o elevador pedem a mão com reach_for(ponto) e ouvem sim
##   ou não. Ela vai sozinha, nada se aperta, e nada disto mexe na câmera nem no passo.
## - OS GESTOS (Fase 24.11): segurar G (↓ no controle) abre a roda (GestureWheel), e soltar
##   faz o gesto escolhido (play_gesture). A visão não muda sozinha. Andar, pular, focar,
##   viajar, deitar, abrir um jogo e o hub dormir acabam com ele.
## - O PESO (Fase 24.7): a velocidade muda aos poucos (PlayerMotion), mas o jogador se
##   move já no primeiro passo da física, e a câmera obedece ao mouse na hora.
##
## A origem (posição) deste nó fica nos PÉS do jogador.

## Avisa que o texto do que estamos olhando mudou ("" = nada).
signal look_target_changed(text: String)
## Igual, mas com tudo que o alvo sabe dizer (veja GamePortal.get_look_info).
signal look_info_changed(info: Dictionary)

@export var jump_velocity: float = 4.8
## Radianos girados por pixel de movimento do mouse (vezes a opção do config).
@export var mouse_sensitivity: float = 0.0025
## Alcance do raio de "olhar", em metros.
@export var look_distance: float = 30.0

## Giro do analógico direito, no máximo (rad/s, com a sensibilidade em 1,0):
## uma volta inteira em ~2 s.
const STICK_TURN_SPEED: float = 3.2

## Limite para olhar para cima/baixo (evita dar cambalhota com a câmera).
const MAX_PITCH_DEGREES: float = 89.0
## Em casa o som do mundo (canal "Ambiente") fica abafado: só os graves
## passam (filtro passa-baixa) e o volume cai um pouco.
const INDOOR_AMBIENCE_CUTOFF_HZ: float = 900.0
const INDOOR_AMBIENCE_DB: float = -10.0
## Quanto tempo (s) a câmera leva para chegar à tela 3D e para voltar.
const FOCUS_SLIDE_SECONDS: float = 0.45

## TERCEIRA PESSOA (Fase 20.4). O braço da câmera:
## comprimento (m) fora e dentro de casa (a sala tem 9 x 7 m e teto de 3 m);
const ARM_LENGTH_OUTDOOR: float = 3.0
const ARM_LENGTH_INDOOR: float = 1.8
## de onde ele sai, a partir do meio da cabeça: à direita (o ombro) e acima.
## O ombro mais o raio da ponta (ARM_RADIUS) cabem na cápsula do jogador (0,4 m
## de raio): encostado de lado numa parede, a ponta não começa dentro dela;
const ARM_SHOULDER: float = 0.3
const ARM_HEIGHT: float = 0.25
## a ponta é uma bolinha deste raio (m), maior que o canto do plano "near" da
## câmera, e para a esta folga (m) do que acertar;
const ARM_RADIUS: float = 0.08
const ARM_MARGIN: float = 0.05
## com o braço mais curto que isto (m), o corpo some da câmera (a sombra
## fica) até haver espaço. Fase 20.5: era 0,5, e encostado de costas numa
## parede (o braço fica com ~0,37 m) o corpo sumia. Como o braço sai do ombro
## (0,3 m à direita e 0,25 m acima), mesmo com ele em 0 a câmera fica a ~0,39 m
## do meio da cabeça: com 0,2 a nuca aparece no canto da tela, sem entrar nela;
const ARM_CLOSE: float = 0.2
## quão rápido (m/s) o braço muda de comprimento ao entrar e sair de casa (de
## 3,0 para 1,8 m em ~0,4 s: sem pulo da câmera);
const ARM_REACH_SPEED: float = 3.0
## no foco (tela, luneta, provador), enquanto a câmera desliza, o corpo
## aparece só com ela a mais que isto (m) do eixo dele (dos pés à cabeça):
## ela passa perto da cabeça no caminho, e o corpo some ali.
const FOCUS_BODY_CLEARANCE: float = 0.6
## quanto tempo (s) leva a passagem de uma visão para a outra;
const VIEW_SWITCH_SECONDS: float = 0.35
## na terceira pessoa, o limite para olhar para cima e para baixo é menor
## (olhando quase reto para cima, a câmera iria parar debaixo do corpo).
const THIRD_MAX_PITCH_DEGREES: float = 70.0
## O JEITO da terceira pessoa (a decisão do dono, na amostra da 20.4). Para
## testar o outro, troque o valor de THIRD_PERSON_STYLE aqui:
##   STYLE_SHOULDER ("ombro", o padrão): o avatar fica de costas para a câmera
##     e olha para onde o mouse aponta, como na primeira pessoa. O quadril e os
##     pés seguem o caminho no tempo deles (AvatarBody.move);
##   STYLE_FREE ("livre"): o mouse gira só a câmera, em volta do avatar, e o
##     avatar vira para onde anda.
const STYLE_SHOULDER: String = "ombro"
const STYLE_FREE: String = "livre"
const THIRD_PERSON_STYLE: String = STYLE_SHOULDER
## No jeito "livre": a rapidez com que o avatar vira para onde anda, e a velocidade
## (m/s) a partir da qual ele vira.
const AVATAR_TURN_FOLLOW: float = 10.0
const FREE_TURN_SPEED: float = 0.6
## O ponto para onde a cabeça do corpo olha fica a esta distância (m), no meio da mira.
const GAZE_FAR: float = 100.0
## Deitado, na primeira pessoa, quanto o olhar começa para cima (graus): o teto
## em cima e a janela embaixo. Depois quem olha é o jogador.
const PILLOW_PITCH_DEGREES: float = 18.0

## Sons (pacotes CC0 da Kenney).
## Passos por SUPERFÍCIE. Quem monta um chão diz do que ele é com
## set_meta("footstep", "wood") no corpo de colisão; sem a marca, é concreto.
const FOOTSTEP_SURFACES: Dictionary[String, Array] = {
	"concrete": [
		preload("res://assets/kenney/impact-sounds/footstep_concrete_000.ogg"),
		preload("res://assets/kenney/impact-sounds/footstep_concrete_001.ogg"),
		preload("res://assets/kenney/impact-sounds/footstep_concrete_002.ogg"),
		preload("res://assets/kenney/impact-sounds/footstep_concrete_003.ogg"),
		preload("res://assets/kenney/impact-sounds/footstep_concrete_004.ogg"),
	],
	"wood": [
		preload("res://assets/kenney/impact-sounds/footstep_wood_000.ogg"),
		preload("res://assets/kenney/impact-sounds/footstep_wood_001.ogg"),
		preload("res://assets/kenney/impact-sounds/footstep_wood_002.ogg"),
		preload("res://assets/kenney/impact-sounds/footstep_wood_003.ogg"),
		preload("res://assets/kenney/impact-sounds/footstep_wood_004.ogg"),
	],
	"snow": [
		preload("res://assets/kenney/impact-sounds/footstep_snow_000.ogg"),
		preload("res://assets/kenney/impact-sounds/footstep_snow_001.ogg"),
		preload("res://assets/kenney/impact-sounds/footstep_snow_002.ogg"),
		preload("res://assets/kenney/impact-sounds/footstep_snow_003.ogg"),
		preload("res://assets/kenney/impact-sounds/footstep_snow_004.ogg"),
	],
	# A grama do bioma da floresta (19.7).
	"grass": [
		preload("res://assets/kenney/impact-sounds/footstep_grass_000.ogg"),
		preload("res://assets/kenney/impact-sounds/footstep_grass_001.ogg"),
		preload("res://assets/kenney/impact-sounds/footstep_grass_002.ogg"),
		preload("res://assets/kenney/impact-sounds/footstep_grass_003.ogg"),
		preload("res://assets/kenney/impact-sounds/footstep_grass_004.ogg"),
	],
}
const DEFAULT_SURFACE: String = "concrete"
## Eco dos passos em casa (canal "Passos"): sala pequena, pouco eco.
const INDOOR_ECHO_ROOM: float = 0.35
const INDOOR_ECHO_WET: float = 0.12
const JUMP_SOUNDS: Array[AudioStream] = [
	preload("res://assets/kenney/rpg-audio/cloth1.ogg"),
	preload("res://assets/kenney/rpg-audio/cloth2.ogg"),
	preload("res://assets/kenney/rpg-audio/cloth3.ogg"),
	preload("res://assets/kenney/rpg-audio/cloth4.ogg"),
]
const LAND_SOUNDS: Array[AudioStream] = [
	preload("res://assets/kenney/impact-sounds/impactSoft_heavy_000.ogg"),
	preload("res://assets/kenney/impact-sounds/impactSoft_heavy_001.ogg"),
]
## Só toca o som de aterrissar se estiver caindo mais rápido que isso (m/s).
const LAND_SOUND_MIN_SPEED: float = 4.0
## Quanto tempo (s) a velocidade leva para passar da de casa para a da rua (e de volta).
const DOOR_SECONDS: float = 0.8
## O caminho pedido é de ré acima deste ângulo com o olhar, e deixa de ser abaixo do
## outro (os do corpo, AvatarMotion).
const BACK_ABOVE: float = deg_to_rad(115.0)
const BACK_BELOW: float = deg_to_rad(100.0)
## A MÃO (24.10): só vai a um ponto a menos deste ângulo da frente do corpo, e só se, neste
## passo, o jogador chega ao alcance dele neste tempo (s).
const HAND_ANGLE: float = deg_to_rad(75.0)
const HAND_AHEAD: float = 0.55
## A menor altura (m) da câmera: a grade do mirante (1,02 m) não pode tapar a vista. Só o Abacate,
## que tem o rosto na barriga, fica abaixo disto.
const EYES_MIN: float = 1.2

@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _look_ray: RayCast3D = $Head/Camera3D/LookRay
@onready var _hud: Hud = $HUD

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _current_look_text: String = ""
var _current_look_info: Dictionary = {}
var _pause_menu: PauseMenu
var _game_search: GameSearch
var _world_map: WorldMap
var _transit_panel: TransitPanel
## A roda de gestos (Fase 24.11), dentro do HUD.
var _gesture_wheel: GestureWheel
## O acabamento de câmera (Fase 22.4): vinheta, grão e franja abaixo do HUD.
var _camera_finish: CameraFinish
## true durante a abertura (a tela "GAME HUB" por cima da casa): o jogador
## fica parado, sem controles e sem HUD.
var in_intro: bool = false
## true enquanto o mundo ainda está montando (o jogador já anda pela casa):
## a busca e o mapa não abrem (o mundo lá fora ainda não existe inteiro).
var world_loading: bool = false
## true durante uma viagem rápida (travel_to): sem andar, sem busca, sem menu.
var _traveling: bool = false
## Para onde a viagem rápida leva (a casa pode mudar de lugar no meio dela:
## retarget_travel).
var _travel_target: Transform3D = Transform3D.IDENTITY
## Dentro de casa (veja set_indoors).
var _indoors: bool = false
## As camadas que a câmera deixou de ver ao entrar em casa (o mundo pede; ao
## sair, elas voltam).
var _indoor_hidden_layers: int = 0

## FOCO numa tela 3D (veja focus_on): a tela focada (null = sem foco), se a
## câmera está voltando, a animação da câmera e a posição normal da câmera
## dentro da cabeça.
var _focus_screen: Node3D = null
var _focus_leaving: bool = false
## No foco, na terceira pessoa: o corpo ainda aparece (a câmera longe dele)?
## Indo, ele some de vez quando a câmera chega perto ou na pose; voltando,
## aparece quando ela se afasta (veja _update_focus_body).
var _focus_body_shown: bool = false
## O deslizar da câmera no foco (_slide_camera): de onde, para onde, o tempo
## andado, o andamento (0 a 1; 1 = parada) e quem chamar no fim.
var _slide_from: Transform3D
var _slide_to: Transform3D
var _slide_elapsed: float = 0.0
var _slide_t: float = 1.0
var _slide_done: Callable = Callable()
var _camera_rest: Transform3D = Transform3D.IDENTITY

## NA CAMA (Fase 23.12): a cama que conduz o deitar (null = de pé) e se a câmera
## já está no travesseiro (só na primeira pessoa). Contrato da cama:
## get_pillow_eye() (o ponto do olho, no mundo) e cancel_now().
var _bed: Node3D = null
var _on_pillow: bool = false

## A FICHA DE UM AMIGO aberta (Fase 27.8; null = nenhuma). Contrato: close().
var _sheet: Node3D = null
## A janela do hub está na frente? A ficha e o fim dela perguntam aqui. Só os testes trocam.
var focus_checker: Callable = func() -> bool: return DisplayServer.window_is_focused()

## TERCEIRA PESSOA (veja as constantes ARM_*): o braço, a visão escolhida, o
## andamento da passagem (0 = primeira pessoa, 1 = terceira), o comprimento do
## braço para este lugar (fora ou dentro de casa), o comprimento de verdade
## agora (já encolhido pelo que o braço acertou) e o jeito (ombro ou livre;
## começa no THIRD_PERSON_STYLE, e as ferramentas de captura podem trocar).
var _arm: SpringArm3D
var _view: String = AppConfig.VIEW_FIRST
var _view_progress: float = 0.0
var _arm_reach: float = ARM_LENGTH_OUTDOOR
var _arm_now: float = 0.0
## O comprimento do lugar AGORA: anda até _arm_reach aos poucos (ARM_REACH_SPEED).
var _arm_reach_now: float = ARM_LENGTH_OUTDOOR
## Depois de um teleporte, o braço (que mede na física) ainda tem a medida do
## lugar velho: por estes quadros de física, o Player mede o braço ele mesmo
## (_cast_arm), e a câmera chega no lugar certo já no primeiro quadro.
var _arm_fresh_frames: int = 0
var third_person_style: String = THIRD_PERSON_STYLE
## Para onde o avatar olha no mundo (giro no Y).
var _facing: float = 0.0

## INTERAGIR (E): quem está sendo olhado e responde ao E, há quanto tempo o E
## está segurado nele, e se o E já disparou nesta segurada.
var _interact_target: Node = null
var _interact_hold: float = 0.0
var _interact_fired: bool = false
var _interact_was_pressed: bool = false

var _steps_player: AudioStreamPlayer
var _body_player: AudioStreamPlayer
## O PESO (PlayerMotion): a passagem entre casa (0) e rua (1), se o pedido é de ré, e a
## maior velocidade da manobra de agora.
var _street: float = 1.0
var _back: bool = false
var _peak: float = 0.0
## Onde o último passo da física começou e acabou (veja _smooth_motion).
var _step_from: Vector3 = Vector3.ZERO
var _step_to: Vector3 = Vector3.ZERO
## O lugar da cabeça no jogador, sem o alisado.
var _head_rest: Vector3 = Vector3.ZERO
## Quantos passos tocaram desde que o jogador nasceu (os testes contam).
var steps_played: int = 0
var _was_on_floor: bool = true
## O balanço da cabeça, a afundada e o FOV da câmera (veja CameraFeel).
var _camera_feel: CameraFeel
## O seu corpo (veja PlayerAvatar).
var _avatar: PlayerAvatar
## Correndo agora (andando com Shift apertado)?
var _sprinting: bool = false
## Multiplicador da sensibilidade (Esc › Controles).
var _sensitivity_scale: float = 1.0
## Idem, para o analógico direito do controle.
var _stick_scale: float = 1.0
## Do que é o chão em que se pisa (a marca "footstep" do corpo de colisão).
var _surface: String = DEFAULT_SURFACE


func _ready() -> void:
	# O grupo "player" é como os portais reconhecem o jogador.
	add_to_group("player")
	_look_ray.target_position = Vector3(0.0, 0.0, -look_distance)
	# A oclusão (Fase 23.5) só vale dentro de casa (set_indoors): na rua ela
	# custa um pouco e não ajuda. O project.godot a liga; aqui ela começa fora.
	get_viewport().use_occlusion_culling = false
	# O corpo inteiro só aparece no espelho (Fase 13.10): a câmera não vê essa
	# camada. Ela vê o corpo de primeira pessoa (Fase 20.3).
	_camera.cull_mask &= ~AvatarBody.reflection_layers()
	_camera_rest = _camera.transform
	_head_rest = _head.position
	# O quadro do jogador vem antes do dos outros: quem lê a câmera (o espelho, as placas,
	# os monitores) já a acha no lugar em que ela vai aparecer (_smooth_motion).
	process_priority = -1
	_avatar = PlayerAvatar.new()
	_avatar.name = "Avatar"
	add_child(_avatar)
	_avatar.get_full_body().model_changed.connect(_fit_eyes)
	_fit_eyes()
	_build_arm()
	# A visão volta do config.cfg já pronta, sem a passagem.
	_view = AppConfig.get_view()
	_view_progress = 1.0 if _view == AppConfig.VIEW_THIRD else 0.0
	_facing = rotation.y
	look_info_changed.connect(_hud.set_look_info)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# O menu de pausa (Esc) e a busca de jogos (Tab) vêm junto com o jogador,
	# como o HUD.
	_pause_menu = PauseMenu.new()
	add_child(_pause_menu)
	_game_search = GameSearch.new()
	add_child(_game_search)
	_world_map = WorldMap.new()
	add_child(_world_map)
	_transit_panel = TransitPanel.new()
	add_child(_transit_panel)
	_gesture_wheel = GestureWheel.new()
	_hud.add_child(_gesture_wheel)
	# O aviso do microfone aberto: camada própria, que o HUD não esconde.
	add_child(MicBadge.new())
	# O acabamento de câmera (Fase 22.4): uma camada abaixo do HUD, que segue
	# sozinha a qualidade e a opção "Efeito de câmera". Vem com o jogador, então
	# vale na cidade e na casa, nas duas visões.
	_camera_finish = CameraFinish.new()
	add_child(_camera_finish)
	# Com um painel aberto, o HUD sai de baixo dele (Fase 16.2).
	for panel: Node in [_pause_menu, _game_search, _world_map, _transit_panel]:
		panel.opened.connect(_update_hud_visibility)
		panel.closed.connect(_update_hud_visibility)

	_camera_feel = CameraFeel.new()
	add_child(_camera_feel)
	_camera_feel.setup(_camera, _camera_rest)
	_sensitivity_scale = AppConfig.get_mouse_sensitivity()
	_stick_scale = AppConfig.get_stick_sensitivity()
	AppConfig.settings_changed.connect(func(section: String, key: String) -> void:
		if section == "controls" and key == "mouse_sensitivity":
			_sensitivity_scale = AppConfig.get_mouse_sensitivity()
		elif section == "controls" and key == "stick_sensitivity":
			_stick_scale = AppConfig.get_stick_sensitivity()
		elif section == "controls" and key == "view":
			# A opção em Esc › Controles (ou o V): a passagem começa já (com o
			# menu aberto o mundo está pausado, e ela anda quando ele fecha).
			_view = AppConfig.get_view())

	_steps_player = _make_sound_player(-8.0)
	_body_player = _make_sound_player(-6.0)

	# Um jogo que abre (por exemplo, por fora do hub) tira o foco na hora,
	# como fecha o menu de pausa.
	GameLauncher.game_started.connect(func(_app_id: int, _source: Node) -> void:
		leave_focus(true)
		_leave_bed_now())
	AppLauncher.app_launch_started.connect(func(_app_id: String, _source: Node) -> void:
		leave_focus(true)
		_leave_bed_now())
	# Dormiu e acordou por qualquer outro caminho: ninguém volta de um jogo
	# deitado, com o hub prestes a fechar.
	HubWindow.woke_up.connect(_leave_bed_now)
	# E ninguém volta de um jogo no meio de uma conversa. (Ao acordar, e não ao dormir: aí o
	# mouse é do jogo.)
	HubWindow.woke_up.connect(_close_sheet)
	# Dormindo, nada aqui corre (o mundo está pausado): ao acordar, o gesto já acabou.
	HubWindow.woke_up.connect(_drop_gesture)


func _unhandled_input(event: InputEvent) -> void:
	if in_intro or _focus_screen != null or _sheet != null:
		return
	if event.is_action_pressed("toggle_view") and not event.is_echo():
		if toggle_view():
			get_viewport().set_input_as_handled()
		return
	# O microfone do encontro: só com o aviso à vista (a mesma trava do V) e com a
	# janela em foco (o controle chega mesmo com o hub atrás de outro programa).
	if event.is_action_pressed(&"voice_mic") and not event.is_echo():
		if DisplayServer.window_is_focused() and Voice.toggle_mic():
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"gesture"):
		_gesture_wheel.hold(not is_third_person())  # se não pode, o _update_gesture já a fecha
		return
	if event is InputEventMouseMotion and _gesture_wheel.is_open():
		_gesture_wheel.push((event as InputEventMouseMotion).screen_relative)  # escolhe, e a câmera não vira
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# screen_relative: o movimento em pixels da TELA. O "relative" vem na
		# escala da UI (que cresce com a janela), e o mouse ficaria mais lento
		# em telas grandes.
		look_by((event as InputEventMouseMotion).screen_relative)
	elif event is InputEventMouseButton and event.is_pressed() \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		# O Esc agora abre o menu de pausa (que solta o mouse); um clique na
		# janela prende o mouse de novo.
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Gira a visão por um movimento do mouse em pixels da tela, vezes a
## sensibilidade (a da cena vezes a opção de Esc › Controles).
func look_by(screen_motion: Vector2) -> void:
	var sensitivity := mouse_sensitivity * _sensitivity_scale
	# Girar o corpo inteiro para os lados (eixo Y)...
	rotate_y(-screen_motion.x * sensitivity)
	# ...e só a "cabeça" para cima/baixo (eixo X).
	_head.rotate_x(-screen_motion.y * sensitivity)
	_clamp_pitch()


## O limite para olhar para cima e para baixo: o da primeira pessoa, ou o
## menor da terceira (mistura os dois durante a passagem).
func _clamp_pitch() -> void:
	var limit := deg_to_rad(lerpf(MAX_PITCH_DEGREES, THIRD_MAX_PITCH_DEGREES, _view_blend()))
	_head.rotation.x = clampf(_head.rotation.x, -limit, limit)


func _physics_process(delta: float) -> void:
	# Gravidade: enquanto estiver no ar, cai.
	if not is_on_floor():
		velocity.y -= _gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor() and not _is_movement_locked():
		velocity.y = jump_velocity
		_play_random(_body_player, JUMP_SOUNDS)

	# O caminho pedido, de 0 a 1: o teclado pede tudo (também na diagonal); o analógico,
	# o quanto foi inclinado, com a zona morta das ações.
	var input_dir := Vector2.ZERO if _is_movement_locked() else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input_dir != Vector2.ZERO:
		_hud.on_player_moved()  # o aviso de volta do jogo pode sair
	var path := transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
	if input_dir != Vector2.ZERO:
		var off := absf(wrapf(atan2(-path.x, -path.z) - _facing, -PI, PI))
		_back = off > (BACK_BELOW if _back else BACK_ABOVE)
	_sprinting = Input.is_action_pressed("sprint") and input_dir != Vector2.ZERO
	_street = move_toward(_street, 0.0 if _indoors else 1.0, delta / DOOR_SECONDS)
	var wanted := Vector2(path.x, path.z) * PlayerMotion.full_speed(_street, _sprinting, _back)
	var flat := Vector2(velocity.x, velocity.z)
	_peak = PlayerMotion.peak(_peak, flat, wanted)
	flat = PlayerMotion.advance(flat, wanted, _peak, is_on_floor(), delta)
	velocity.x = flat.x
	velocity.z = flat.y

	var falling_speed := -velocity.y
	_step_from = global_position
	move_and_slide()
	_step_to = global_position
	_head.position = _head_rest  # o raio do olhar e o braço medem do lugar de verdade
	_update_surface()
	_update_footsteps(falling_speed)
	_update_look_target()
	_update_interact(delta)
	if _arm_fresh_frames > 0:
		_arm_fresh_frames -= 1


## OLHAR COM O ANALÓGICO DIREITO: a cada quadro, vira a visão pela inclinação
## do analógico (zona morta de 0,2 vinda das ações look_*). A curva é
## quadrática: perto do centro vira devagar (precisão) e na ponta, rápido.
## Trava nos mesmos casos que o mouse: abertura, foco numa tela 3D e painel
## aberto.
func _look_with_stick(delta: float) -> void:
	if in_intro or _focus_screen != null or (is_overlay_open() and _bed == null):
		return
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if _gesture_wheel.is_open():
		_gesture_wheel.tilt(stick)
		return
	if stick == Vector2.ZERO:
		return
	stick *= stick.length()  # curva quadrática
	var speed := STICK_TURN_SPEED * _stick_scale * delta
	rotate_y(-stick.x * speed)
	_head.rotate_x(-stick.y * speed)
	_clamp_pitch()


## A câmera segue a cabeça do corpo a cada quadro de tela (e não de física), para não
## engasgar em monitores de taxa alta. No foco, quem manda nela é a tela.
func _process(delta: float) -> void:
	_smooth_motion()
	# O deslizar do foco primeiro: o resto (o corpo aparece?) já vê a câmera
	# no lugar deste quadro.
	_advance_slide(delta)
	_look_with_stick(delta)
	_update_gesture()
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var free := _focus_screen == null and not _traveling and not in_intro and _bed == null
	_update_arm(delta)
	var rest := _view_rest()
	_camera_feel.set_rest(rest, 1.0 - _view_blend())
	# A pose do corpo sai no fim do quadro: esta é a do quadro anterior, e a câmera fica
	# no lugar certo já para quem a lê neste (o espelho, as placas). Na viagem, na abertura
	# e na cama não há cabeça a seguir: o balanço se desfaz aos poucos.
	var body := _avatar.get_full_body()
	_camera_feel.follow_head(body.get_walk_head() if free else Vector3.INF, body.get_hips_turn(), _head.rotation.x)
	_camera_feel.update(delta, horizontal_speed, is_on_floor(), _sprinting and free, _focus_screen == null)
	if _on_pillow:
		_put_camera_on_pillow()
	# O raio do olhar sai do ombro, e não da câmera: o que está entre a câmera
	# e o avatar não conta (na primeira pessoa, o braço é 0 e nada muda).
	_look_ray.position = Vector3(0.0, 0.0, -_arm_now)
	# O corpo anda junto. No foco, na viagem e na abertura ele some da câmera
	# (ela sai do lugar); na terceira pessoa, também com o braço curto demais.
	_update_facing(delta)
	# A visão antes do movimento: ela muda o lugar do corpo, e os pés vão junto.
	_avatar.set_view(AppConfig.VIEW_THIRD if _view_progress > 0.0 else AppConfig.VIEW_FIRST)
	_avatar.move(velocity, is_on_floor())
	var hidden := not free or _is_camera_close()
	if _focus_screen != null:
		hidden = not _update_focus_body()
	elif _bed != null:
		hidden = _is_camera_close()  # deitando, você vê o seu corpo
	_avatar.set_hidden(hidden)
	if _avatar.is_reaching() and not _is_hand_free():
		_avatar.release_hand()


## A FÍSICA ANDA A 60 POR SEGUNDO, e a tela, à taxa do monitor: num de 144, o jogador
## andaria aos trancos. A cabeça (com a câmera) e o corpo aparecem no meio do caminho
## entre os dois últimos passos da física; a cápsula, que é quem conta para o mundo, não
## muda. Só o lugar é alisado: o giro do mouse vale na hora. Mudou de lugar por outro
## caminho (teleporte, elevador)? Não há de onde vir, e ele já aparece lá.
func _smooth_motion() -> void:
	var behind := Vector3.ZERO
	if is_physics_processing() and global_position == _step_to:
		behind = (_step_from - _step_to) * (1.0 - Engine.get_physics_interpolation_fraction())
	behind = global_basis.inverse() * behind
	_head.position = _head_rest + behind
	_avatar.position = behind


## A CÂMERA NA ALTURA DOS OLHOS do avatar: no espelho, os olhos do reflexo ficam em frente aos
## seus. Muda só quando o avatar muda. Com uma tela em foco (o provador), quem está no lugar
## dela é a câmera, e ela não anda.
func _fit_eyes() -> void:
	var camera_was := _camera.global_transform
	_head_rest.y = maxf(_avatar.get_full_body().eyes, EYES_MIN)
	_head.position.y = _head_rest.y
	if _focus_screen != null:
		_camera.global_transform = camera_was


# --- Terceira pessoa ----------------------------------------------------------

## O braço da câmera (SpringArm3D: a peça da Godot que encolhe quando bate em
## algo). Ele não carrega a câmera (ela continua em Head/Camera3D, onde todo
## mundo a procura): o Player lê o comprimento dele e põe a câmera na ponta.
## Bate no mundo (camada 1) e nos volumes só da câmera (CameraBlock, Fase
## 20.5: a copa das árvores e as luminárias penduradas), e ignora a própria
## cápsula.
func _build_arm() -> void:
	_arm = SpringArm3D.new()
	_arm.name = "CameraArm"
	var tip := SphereShape3D.new()
	tip.radius = ARM_RADIUS
	_arm.shape = tip
	_arm.margin = ARM_MARGIN
	_arm.collision_mask = 1 | CameraBlock.mask()
	_arm.spring_length = _arm_reach
	_arm.add_excluded_object(get_rid())
	# Na primeira pessoa o braço fica parado (não gasta nada).
	_arm.process_mode = Node.PROCESS_MODE_DISABLED
	_head.add_child(_arm)


## A visão atual (AppConfig.VIEW_FIRST ou VIEW_THIRD).
func get_view() -> String:
	return _view


func is_third_person() -> bool:
	return _view == AppConfig.VIEW_THIRD


## ALTERNA A VISÃO (V / R3): grava a outra no config.cfg, e a passagem anima.
## Não alterna na abertura, na viagem, com painel aberto nem no foco numa tela.
## Devolve se alternou.
func toggle_view() -> bool:
	if in_intro or _traveling or is_overlay_open():
		return false
	var other := AppConfig.VIEW_FIRST if is_third_person() else AppConfig.VIEW_THIRD
	AppConfig.set_view(other)
	_view = other
	return true


func get_camera_arm() -> SpringArm3D:
	return _arm


## O comprimento do braço agora (m): 0 na primeira pessoa; na terceira, o do
## lugar (fora ou dentro de casa), encolhido pelo que o braço acertou.
func get_arm_length() -> float:
	return _arm_now


## A passagem já terminou (a câmera chegou à visão escolhida)?
func is_view_settled() -> bool:
	return _view_progress == (1.0 if is_third_person() else 0.0)


## A passagem, com curva suave: 0 na primeira pessoa, 1 na terceira.
func _view_blend() -> float:
	return smoothstep(0.0, 1.0, _view_progress)


## Na terceira pessoa (ou passando para ela), com o braço curto demais?
func _is_camera_close() -> bool:
	return _view_progress > 0.0 and _arm_now < ARM_CLOSE


## A cada quadro: anda a passagem e mede o braço. O ombro e o comprimento
## crescem juntos com a curva da passagem; o que o braço acertou corta o
## comprimento. O braço sempre mede o comprimento inteiro do lugar (assim a
## passagem não espera a física).
func _update_arm(delta: float) -> void:
	var target := 1.0 if is_third_person() else 0.0
	_view_progress = move_toward(_view_progress, target, delta / VIEW_SWITCH_SECONDS)
	_arm_reach_now = move_toward(_arm_reach_now, _arm_reach, ARM_REACH_SPEED * delta)
	var blend := _view_blend()
	var active := _view_progress > 0.0
	_arm.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	_arm.position = Vector3(ARM_SHOULDER, ARM_HEIGHT, 0.0) * blend
	_arm.spring_length = _arm_reach_now
	_arm_now = blend * _arm_reach_now
	if active:
		var hit := _cast_arm() if _arm_fresh_frames > 0 else _arm.get_hit_length()
		_arm_now = minf(_arm_now, hit)
	_clamp_pitch()


## Mede o braço agora, como o SpringArm3D mede (a bolinha da ponta andando ao
## longo dele), sem esperar a física. Só logo depois de um teleporte.
func _cast_arm() -> float:
	if not is_inside_tree():
		return _arm.spring_length
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _arm.shape
	query.collision_mask = _arm.collision_mask
	query.exclude = [get_rid()]
	var from := _arm.global_transform
	query.transform = Transform3D(Basis.IDENTITY, from.origin)
	query.motion = from.basis.z.normalized() * _arm.spring_length
	var result := get_world_3d().direct_space_state.cast_motion(query)
	return _arm.spring_length * result[0]


## Onde a câmera fica em repouso agora (no espaço da cabeça): dentro dela na
## primeira pessoa; na ponta do braço na terceira.
func _view_rest() -> Transform3D:
	return Transform3D(_camera_rest.basis, _camera_rest.origin + _arm.position + Vector3(0.0, 0.0, _arm_now))


## Para onde o avatar olha: para a frente do jogador, nas duas visões. O quadril e os
## pés se viram sozinhos para o caminho (de lado, de ré, no giro parado: é do corpo).
## Só no jeito "livre" da terceira pessoa ele vira para onde anda e fica assim parado
## (a câmera gira em volta).
func _update_facing(delta: float) -> void:
	var free_turn := third_person_style == STYLE_FREE and _view_progress > 0.0 and not _avatar.is_posed()
	if not free_turn:
		_facing = rotation.y
		_avatar.rotation.y = 0.0
		_avatar.look_at_point(_head.global_position - _head.global_basis.z * GAZE_FAR)
		return
	_avatar.look_ahead()
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length() > FREE_TURN_SPEED:
		_facing = lerp_angle(_facing, atan2(-flat.x, -flat.z), 1.0 - exp(-AVATAR_TURN_FOLLOW * delta))
	_avatar.rotation.y = wrapf(_facing - rotation.y, -PI, PI)


## Lê a marca do chão em que o jogador pisa (a colisão de baixo do
## move_and_slide). Sem marca, é concreto; no ar (ou sem tocar o chão neste quadro), vale a última.
func _update_surface() -> void:
	if not is_on_floor():
		return
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_normal().y > 0.7:
			var floor_surface := DEFAULT_SURFACE
			var collider := hit.get_collider() as Node
			if collider != null and collider.has_meta("footstep"):
				floor_surface = str(collider.get_meta("footstep"))
			_surface = floor_surface if FOOTSTEP_SURFACES.has(floor_surface) else DEFAULT_SURFACE
			return


## A superfície em que o jogador pisa agora ("concrete", "wood"...).
func get_surface() -> String:
	return _surface


## O som do passo sai quando o pé do corpo toca o chão, nas duas visões (e na ida até a
## cama, que ele faz sozinho); e um "tum" ao cair.
func _update_footsteps(falling_speed: float) -> void:
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor:
		_camera_feel.land(falling_speed)
		if falling_speed > LAND_SOUND_MIN_SPEED:
			_play_random(_body_player, LAND_SOUNDS)
	_was_on_floor = on_floor
	if _avatar.take_step():
		_play_step()


## O som de um passo, na superfície em que se pisa (os testes contam).
func _play_step() -> void:
	steps_played += 1
	_play_random(_steps_player, FOOTSTEP_SURFACES[_surface])


func _make_sound_player(volume_db: float) -> AudioStreamPlayer:
	var sound := AudioStreamPlayer.new()
	sound.bus = &"Passos"
	sound.volume_db = volume_db
	add_child(sound)
	return sound


## Toca um dos sons da lista, com o tom levemente diferente a cada vez.
func _play_random(sound: AudioStreamPlayer, streams: Array) -> void:
	sound.stream = streams.pick_random()
	sound.pitch_scale = randf_range(0.9, 1.1)
	sound.play()


## O seu corpo (o espelho reflete o inteiro e pede a pose do provador).
func get_avatar() -> PlayerAvatar:
	return _avatar


# --- A mão (Fase 24.10) ---------------------------------------------------------

## PEDE A MÃO para um ponto do mundo (o puxador, o botão; o AvatarHand diz como o ponto se
## orienta). Devolve se ela vai: longe, de costas, correndo, no ar, com a mão ocupada, num
## painel, no foco, na cama ou em viagem, não. Quem pediu nunca espera por ela além do
## próprio prazo: pergunta is_hand_touching(), e solta com release_hand().
func reach_for(point: Node3D) -> bool:
	if not could_reach_for(point) or not _gets_near(point.global_position):
		return false
	_avatar.reach(point)
	return true


## A mão iria até este ponto, se ele estivesse perto? (A porta pergunta de longe, para
## saber se espera a mão ou se já abre.)
func could_reach_for(point: Node3D) -> bool:
	if _avatar.is_reaching() or not _is_hand_free():
		return false
	var way := point.global_position - global_position
	return absf(wrapf(atan2(-way.x, -way.z) - _facing, -PI, PI)) < HAND_ANGLE


func is_hand_reaching() -> bool:
	return _avatar.is_reaching()


func is_hand_touching() -> bool:
	return _avatar.is_touching()


func release_hand() -> void:
	_avatar.release_hand()


## Uma folha que se abre na frente dele o deixa passar ("on"): nem o corpo bate nela, nem
## ela encolhe o braço da câmera de trás. Quem abre a porta decide quando.
func pass_through(leaf: PhysicsBody3D, on: bool) -> void:
	if on:
		add_collision_exception_with(leaf)
		_arm.add_excluded_object(leaf.get_rid())
	else:
		remove_collision_exception_with(leaf)
		_arm.remove_excluded_object(leaf.get_rid())


## O ÚNICO lugar que diz se a mão pode ir, e continuar indo (pergunta ao estado, e não ao
## caminho que levou a ele). Num gesto (24.11), as mãos são dele.
func _is_hand_free() -> bool:
	return _can_interact() and not _sprinting and not HubWindow.is_sleeping \
			and _avatar.get_gesture() == AvatarGestures.NONE and not _avatar.is_posed() and not _avatar.get_full_body().is_airborne()


## Neste passo, o ponto fica ao alcance do braço em até HAND_AHEAD segundos?
func _gets_near(point: Vector3) -> bool:
	var way := Vector2(point.x - global_position.x, point.z - global_position.z)
	var pace := Vector2(velocity.x, velocity.z)
	var seconds := clampf(way.dot(pace) / maxf(pace.length_squared(), 0.0001), 0.0, HAND_AHEAD)
	return (way - pace * seconds).length() < AvatarHand.FAR


# --- Os gestos (Fase 24.11) ------------------------------------------------------

## Faz um gesto (o número da tabela, AvatarGestures), se der agora.
func play_gesture(id: int) -> void:
	if _can_gesture():
		_avatar.play_gesture(id)


## O gesto de agora (0 = nenhum). Com o hub dormindo é sempre 0: o corpo está parado no
## meio dele, mas ninguém está ali.
func get_gesture() -> int:
	return _avatar.get_gesture() if not HubWindow.is_sleeping else AvatarGestures.NONE


func get_gesture_wheel() -> GestureWheel:
	return _gesture_wheel


## O ÚNICO lugar que diz se dá para gesticular, e continuar (pergunta ao estado, e não ao
## caminho que levou a ele). O que é do corpo (andar, pular, deitar) ele mesmo responde. O
## controle chega mesmo com o hub atrás de outro programa: sem a janela em foco, não.
func _can_gesture() -> bool:
	return _can_interact() and _hud.visible and not HubWindow.is_sleeping \
			and DisplayServer.window_is_focused()


## A cada quadro: soltou a tecla? E o gesto de agora ainda pode seguir?
func _update_gesture() -> void:
	if _avatar.get_gesture() != AvatarGestures.NONE and (not _can_interact() or HubWindow.is_sleeping):
		_avatar.stop_gesture()
	if not _gesture_wheel.is_held():
		return
	if not _can_gesture():
		_gesture_wheel.cancel()
	elif not Input.is_action_pressed(&"gesture"):
		var picked := _gesture_wheel.release()
		if picked != AvatarGestures.NONE:
			play_gesture(picked)


func _drop_gesture() -> void:
	_gesture_wheel.cancel()
	_avatar.stop_gesture()


## O HUD do jogador (para o mundo mostrar avisos, por exemplo).
## O FOV da câmera parada (correndo, ele abre um pouco).
func get_rest_fov() -> float:
	return _camera_feel.get_base_fov()


func get_hud() -> Hud:
	return _hud


func get_pause_menu() -> PauseMenu:
	return _pause_menu


func get_transit_panel() -> TransitPanel:
	return _transit_panel


## O acabamento de câmera (Fase 22.4; para o teste e as capturas).
func get_camera_finish() -> CameraFinish:
	return _camera_finish


## Algum painel por cima do jogo (menu, busca, mapa, metrô) está aberto, ou o
## jogador está usando uma tela 3D, na cama ou com a ficha de um amigo? Cada painel
## confere isto antes de abrir: só um de cada vez.
func is_overlay_open() -> bool:
	return _pause_menu.is_open() or _game_search.is_open() or _world_map.is_open() \
			or _transit_panel.is_open() or _focus_screen != null or _bed != null or _sheet != null


## O ÚNICO lugar que decide se o HUD aparece: fora da abertura, sem foco numa
## tela 3D e sem painel aberto (menu, busca, mapa, metrô). Quem muda um desses
## estados chama esta função. Os avisos que chegam com o HUD escondido esperam
## na fila dele e aparecem quando ele volta.
func _update_hud_visibility() -> void:
	_hud.visible = not in_intro and not is_overlay_open()
	if not _hud.visible:
		_gesture_wheel.cancel()


func get_world_map() -> WorldMap:
	return _world_map


func get_game_search() -> GameSearch:
	return _game_search


## Abertura: a tela "GAME HUB" por cima (o mundo pode estar montando). O
## jogador fica parado, sem controles e sem HUD.
func start_intro() -> void:
	in_intro = true
	set_physics_process(false)
	_update_hud_visibility()


## Fim da abertura: o jogador ganha os controles e o HUD. Na primeira vez,
## o cartão de controles aparece antes do HUD (os avisos esperam ele sair).
func finish_intro() -> void:
	in_intro = false
	set_physics_process(true)
	if not AppConfig.get_seen_controls_hint():
		_hud.show_controls_hint()
	_update_hud_visibility()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Coloca o jogador num ponto e o vira para a "frente" (-Z) do transform dado.
## Usado pelos portais para reaparecer na porta quando o jogo fecha.
func teleport_to(target: Transform3D) -> void:
	global_position = target.origin
	var forward := -target.basis.z
	forward.y = 0.0
	if forward.length() > 0.001:
		rotation.y = atan2(-forward.x, -forward.z)
	_head.rotation.x = 0.0
	velocity = Vector3.ZERO
	# O avatar chega virado para a frente (na terceira pessoa "livre", também).
	_facing = rotation.y
	_avatar.rotation.y = 0.0
	_avatar.settle()
	# O braço chega medido no lugar novo, e a câmera vai junto já (sem um
	# quadro dentro de um prédio, nem preso curto na medida do lugar velho).
	_arm_fresh_frames = 2
	if _arm != null and _focus_screen == null:
		_update_arm(0.0)
		_camera.transform = _view_rest()


## A CASA LEVOU O JOGADOR (Fase 23.2, Home.move_to): o corpo recebe o mesmo
## deslocamento rígido "motion" (no mundo) que a sala, no mesmo quadro de
## física. Em relação à sala, nada muda: o olhar para cima e para baixo (a
## cabeça), a câmera dentro da cabeça (o balanço do CameraFeel é local) e a
## ponta do braço da terceira pessoa. A velocidade e o corpo da terceira pessoa
## giram junto, o braço mede de novo no lugar novo (as paredes vieram junto) e
## o deslizar da câmera no foco (a mesa do computador) vai junto.
## Pronto para VR: é a sala que se move com quem está nela; a vista não é girada.
func shift_by(motion: Transform3D) -> void:
	var moved := motion * global_transform
	global_transform = Transform3D(moved.basis.orthonormalized(), moved.origin)
	_step_from = motion * _step_from  # o meio do caminho em que ele aparece vai junto
	_step_to = global_position
	velocity = motion.basis * velocity
	var turn := motion.basis.get_euler().y
	_facing = wrapf(_facing + turn, -PI, PI)
	_arm_fresh_frames = 2
	# No provador o corpo inteiro fica solto do jogador: ele cuida de si.
	_avatar.shift_by(motion)
	_avatar.release_hand()
	if _slide_t < 1.0:
		_slide_from = motion * _slide_from
		_slide_to = motion * _slide_to


## EM CASA: quem cobre um interior (a Home) chama isto quando o jogador entra
## (on = true) e quando sai (false). Fase 23.5: a câmera continua com o
## ambiente, os atributos (a exposição automática, o "olho") e o alcance do
## mundo, dentro e fora: é isso que faz a imagem levar uns 2 s para se acertar
## ao sair. Nenhuma chave do ambiente muda na porta. Dentro:
##   - a câmera deixa de ver "hidden_layers" (o mundo diz quais: na cidade, as
##     placas dos bairros, que ficariam no meio da vista da janela); ao sair,
##     elas voltam;
##   - o viewport usa a oclusão (as tampas das paredes da casa escondem a
##     cidade atrás delas; na rua ela não ajuda e fica desligada);
##   - o HUD esconde a bússola e o minimapa;
##   - o som do mundo fica abafado, e os passos ganham eco;
##   - o corpo troca de camada (em casa, quem o acende são as luzes da casa);
##   - o braço da terceira pessoa fica mais curto (ARM_LENGTH_INDOOR), aos
##     poucos (ARM_REACH_SPEED).
func set_indoors(on: bool, hidden_layers: int = 0) -> void:
	_indoors = on
	_avatar.set_indoors(_indoors)
	# O braço vai até o novo comprimento aos poucos (_update_arm).
	_arm_reach = ARM_LENGTH_INDOOR if _indoors else ARM_LENGTH_OUTDOOR
	# Devolve o que estava escondido e esconde o pedido agora (entrar duas
	# vezes, com outra máscara, não deixa camada sumida para sempre).
	# (A camada do reflexo nunca volta: ela é só do espelho.)
	_camera.cull_mask |= _indoor_hidden_layers & ~AvatarBody.reflection_layers()
	_indoor_hidden_layers = hidden_layers if _indoors else 0
	_camera.cull_mask &= ~_indoor_hidden_layers
	get_viewport().use_occlusion_culling = _indoors
	_hud.set_indoors(_indoors)
	_muffle_ambience(_indoors)
	_echo_footsteps(_indoors)


func is_indoors() -> bool:
	return _indoors


## Liga ou desliga o "abafado" no canal "Ambiente". Os dois efeitos são
## criados uma vez só e depois só ligados e desligados.
func _muffle_ambience(on: bool) -> void:
	var bus := AudioServer.get_bus_index(&"Ambiente")
	if bus < 0:
		return
	var low_pass := -1
	var quieter := -1
	for i in AudioServer.get_bus_effect_count(bus):
		var effect := AudioServer.get_bus_effect(bus, i)
		if effect is AudioEffectLowPassFilter:
			low_pass = i
		elif effect is AudioEffectAmplify:
			quieter = i
	if low_pass < 0:
		var filter := AudioEffectLowPassFilter.new()
		filter.cutoff_hz = INDOOR_AMBIENCE_CUTOFF_HZ
		AudioServer.add_bus_effect(bus, filter)
		low_pass = AudioServer.get_bus_effect_count(bus) - 1
	if quieter < 0:
		var amplify := AudioEffectAmplify.new()
		amplify.volume_db = INDOOR_AMBIENCE_DB
		AudioServer.add_bus_effect(bus, amplify)
		quieter = AudioServer.get_bus_effect_count(bus) - 1
	AudioServer.set_bus_effect_enabled(bus, low_pass, on)
	AudioServer.set_bus_effect_enabled(bus, quieter, on)


## Liga ou desliga o eco no canal "Passos" (criado uma vez só, como o abafado).
func _echo_footsteps(on: bool) -> void:
	var bus := AudioServer.get_bus_index(&"Passos")
	if bus < 0:
		return
	var reverb := -1
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectReverb:
			reverb = i
	if reverb < 0:
		var effect := AudioEffectReverb.new()
		effect.room_size = INDOOR_ECHO_ROOM
		effect.wet = INDOOR_ECHO_WET
		effect.dry = 1.0
		AudioServer.add_bus_effect(bus, effect)
		reverb = AudioServer.get_bus_effect_count(bus) - 1
	AudioServer.set_bus_effect_enabled(bus, reverb, on)


func is_traveling() -> bool:
	return _traveling


## Para onde a viagem rápida de agora leva (sem viagem, a última).
func get_travel_target() -> Transform3D:
	return _travel_target


## A casa mudou de lugar com o jogador a caminho dela (Home.move_to): a
## chegada vai junto. Fora de uma viagem, não faz nada.
func retarget_travel(target: Transform3D) -> void:
	if _traveling:
		_travel_target = target


## Viajando, usando uma tela 3D, na cama ou com uma ficha aberta: o jogador não anda nem pula.
func _is_movement_locked() -> bool:
	return _traveling or _focus_screen != null or _bed != null or _sheet != null


# --- Na cama (Fase 23.12) -------------------------------------------------------

## A cama pede o jogador: ele para, e o HUD, o menu, a busca e o mapa saem do
## caminho (is_overlay_open). A câmera não muda. Devolve se deu.
func start_rest(bed: Node3D) -> bool:
	if _bed != null or not _can_interact():
		return false
	_bed = bed
	_reset_interact_hold()
	velocity = Vector3(0.0, velocity.y, 0.0)
	_update_hud_visibility()
	return true


func is_resting() -> bool:
	return _bed != null


## PRIMEIRA PESSOA: os olhos passam para o travesseiro. A cama só chama com a
## tela toda escura (é uma troca de lugar, e não um passeio da câmera). O
## jogador (a cápsula) fica de pé em "stand", ao lado da cama, e olha para onde
## "stand" aponta, um pouco para cima; dali em diante, quem vira o olhar é ele.
func lie_on_pillow(stand: Transform3D) -> void:
	if _bed == null:
		return
	teleport_to(stand)
	_head.rotation.x = deg_to_rad(PILLOW_PITCH_DEGREES)
	_on_pillow = true
	_put_camera_on_pillow()


## A câmera no travesseiro, com o giro da cabeça do jogador (o corpo deitado não
## a gira). O ponto é lido da cama a cada quadro: se a casa muda de lugar, a
## câmera vai junto.
func _put_camera_on_pillow() -> void:
	_camera.global_transform = Transform3D(_head.global_basis, _bed.call("get_pillow_eye"))


## De pé outra vez, em "stand" (ao lado da cama), com os controles e o HUD. A
## cama chama com a tela escura. O giro é o de agora; na terceira pessoa, o olhar
## para cima e para baixo também.
func end_rest(stand: Vector3) -> void:
	if _bed == null:
		return
	var pitch := _head.rotation.x if not _on_pillow else 0.0
	_on_pillow = false
	_bed = null
	_avatar.release_rest()
	teleport_to(Transform3D(global_basis, stand))
	_head.rotation.x = pitch
	_update_hud_visibility()


## Tira o jogador da cama já, sem piscada (um jogo abriu, uma viagem começou).
func _leave_bed_now() -> void:
	if _bed != null:
		_bed.call("cancel_now")


# --- A ficha de um amigo (Fase 27.8) ---------------------------------------------

## A ficha pede o jogador: ele para, o mouse aparece, e o HUD e os painéis saem do caminho
## (is_overlay_open). A câmera não se mexe. Devolve se deu.
func start_sheet(sheet: Node3D) -> bool:
	if not _can_interact() or not is_view_settled() or not is_on_floor():
		return false
	_sheet = sheet
	_reset_interact_hold()
	velocity = Vector3(0.0, velocity.y, 0.0)
	_update_hud_visibility()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return true


## A ficha fechou: o jogador ganha tudo de volta. Ela pode fechar sozinha com você na conversa
## da Steam: aí o mouse é de lá, e um clique na janela do hub o prende de novo (_unhandled_input).
func end_sheet(sheet: Node3D) -> void:
	if _sheet != sheet:
		return
	_sheet = null
	_update_hud_visibility()
	if not HubWindow.is_sleeping and focus_checker.call():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _close_sheet() -> void:
	if _sheet != null:
		_sheet.call("close")


## O som do lençol (o pano do pulo), ao sentar e ao deitar.
func play_cloth() -> void:
	_play_random(_body_player, JUMP_SOUNDS)


## FOCO NUMA TELA 3D: a câmera desliza até a frente da tela
## (screen.get_camera_pose), o mouse aparece, o jogador para e o HUD some. A
## tela recebe set_focused(true, jogador) e passa a cuidar do mouse e do
## teclado; o Esc dela chama leave_focus. Enquanto isso, is_overlay_open() é
## true: o menu de pausa, a busca e o mapa não abrem.
func focus_on(screen: Node3D) -> void:
	if _focus_screen != null or not _can_interact() or not screen.has_method("get_camera_pose"):
		return
	_focus_screen = screen
	_focus_leaving = false
	_update_hud_visibility()
	_reset_interact_hold()
	velocity = Vector3(0.0, velocity.y, 0.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var window := get_viewport().get_visible_rect().size
	var pose: Transform3D = screen.get_camera_pose(_camera.fov, window.x / maxf(window.y, 1.0))
	# Na terceira pessoa o corpo ainda aparece no começo do caminho.
	_focus_body_shown = is_third_person() and not _is_camera_close()
	_slide_camera(pose)
	screen.set_focused(true, self)


## Com o foco numa tela, desliza a câmera para outra pose (ex.: o zoom num
## monitor da mesa). Não faz nada fora do foco ou saindo dele.
func move_focus_camera(pose: Transform3D) -> void:
	if _focus_screen != null and not _focus_leaving:
		_slide_camera(pose)


## Sai do foco: a câmera volta para o repouso da visão atual (a cabeça, ou a
## ponta do braço) e o jogador ganha os controles
## de novo. "instant" pula a animação (ex.: um jogo abriu).
func leave_focus(instant: bool = false) -> void:
	if _focus_screen == null or (_focus_leaving and not instant):
		return
	_focus_leaving = true
	if is_instance_valid(_focus_screen):
		_focus_screen.set_focused(false)
	if instant:
		_end_focus()
	else:
		_slide_camera(_head.global_transform * _view_rest(), _end_focus)


func is_focused() -> bool:
	return _focus_screen != null


func get_focused_screen() -> Node3D:
	return _focus_screen


## Anima a câmera da posição atual até "target" (no mundo), suavizando a
## partida e a chegada (curva seno). "on_done" é chamado no fim. Quem anda é
## o _advance_slide, no _process do jogador (Fase 20.5: antes era um Tween,
## que mexia na câmera DEPOIS de o jogador decidir se o corpo aparece, e o
## corpo ficava um quadro a mais à vista com a câmera já perto dele).
func _slide_camera(target: Transform3D, on_done: Callable = Callable()) -> void:
	_slide_from = _camera.global_transform
	_slide_to = target
	_slide_done = on_done
	_slide_t = 0.0
	_slide_elapsed = 0.0


## Um quadro do deslizar da câmera (no foco).
func _advance_slide(delta: float) -> void:
	if _slide_t >= 1.0:
		return
	_slide_elapsed += delta
	var x := clampf(_slide_elapsed / FOCUS_SLIDE_SECONDS, 0.0, 1.0)
	_slide_t = x
	_camera.global_transform = _slide_from.interpolate_with(_slide_to, (1.0 - cos(PI * x)) / 2.0)
	if x >= 1.0 and _slide_done.is_valid():
		var done := _slide_done
		_slide_done = Callable()
		done.call()


## No foco, o corpo aparece? (true = sim). Primeira pessoa: nunca (a câmera
## veria o corpo sem cabeça por fora). Terceira: indo, até a câmera chegar
## perto dele ou na pose (e aí some de vez); voltando, quando ela se afasta.
func _update_focus_body() -> bool:
	if not is_third_person():
		_focus_body_shown = false
		return false
	var far := _camera_body_distance() > FOCUS_BODY_CLEARANCE
	if _focus_leaving:
		_focus_body_shown = far
	elif not far or _slide_t >= 1.0:
		_focus_body_shown = false
	return _focus_body_shown


## A distância (m) da câmera ao eixo do corpo (dos pés ao alto da cabeça).
func _camera_body_distance() -> float:
	var feet := global_position + Vector3.UP * 0.2
	var top := _head.global_position + Vector3.UP * 0.2
	var point := _camera.global_position
	var axis := top - feet
	var t := clampf((point - feet).dot(axis) / maxf(axis.length_squared(), 0.0001), 0.0, 1.0)
	return point.distance_to(feet + axis * t)


## Fim do foco: câmera no lugar, HUD de volta e mouse preso (se o hub não foi
## dormir por causa de um jogo; aí quem cuida do mouse é o HubWindow).
func _end_focus() -> void:
	_slide_t = 1.0
	_slide_done = Callable()
	_camera.transform = _view_rest()
	_focus_screen = null
	_focus_leaving = false
	_update_hud_visibility()
	if not HubWindow.is_sleeping:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## VIAGEM RÁPIDA: escurece a tela, leva o jogador até "target" (ele fica
## virado para a frente do transform, como no teleport_to), apaga a faixa de
## luz e clareia. Espere com "await". Durante a viagem o jogador não anda e a
## busca e o menu não abrem. Não abre jogo nenhum.
func travel_to(target: Transform3D, message: String = "", fade_seconds: float = 0.35, hold_seconds: float = 0.15) -> void:
	if _traveling:
		return
	_leave_bed_now()
	_close_sheet()
	_traveling = true
	_travel_target = target
	velocity = Vector3.ZERO
	ScreenFade.set_message(message)
	ScreenFade.fade_out(fade_seconds)
	await get_tree().create_timer(fade_seconds).timeout
	teleport_to(_travel_target)
	get_tree().call_group("route_guide", "clear_route")
	await get_tree().create_timer(hold_seconds).timeout
	ScreenFade.set_message("")
	ScreenFade.fade_in(fade_seconds)
	await get_tree().create_timer(fade_seconds).timeout
	_traveling = false


func _update_look_target() -> void:
	var info := {}
	# Com o foco numa tela, o cartão some (o raio continua preso à câmera).
	var hit := _look_target()
	if _focus_screen == null and _bed == null and _sheet == null and hit != null:
		info = _find_look_info(hit)
	if info != _current_look_info:
		_current_look_info = info
		look_info_changed.emit(info)
		var text: String = info.get("title", "")
		if not str(info.get("detail", "")).is_empty():
			text += " — " + str(info["detail"])
		if text != _current_look_text:
			_current_look_text = text
			look_target_changed.emit(text)


## INTERAGIR com E. Contrato de quem quer responder (o jogador sobe pela
## árvore a partir do que o raio acertou, como no cartão):
##   interact(player)      : chamado num toque de E (ou quando a segurada enche);
##   get_hold_seconds()    : opcional; > 0 = precisa SEGURAR o E por esse tempo;
##   set_hold(ratio)       : opcional; avisa o progresso (0 a 1) da segurada,
##                           e 0 quando solta ou o jogador olha para outro lado.
## O cartão mostra a dica pela chave "action" do get_look_info().
func _update_interact(delta: float) -> void:
	var pressed := Input.is_action_pressed("interact")
	var target: Node = null
	var hit := _look_target()
	if _can_interact() and hit != null:
		target = _find_interactable(hit)
	if target != _interact_target:
		_reset_interact_hold()
		_interact_target = target
	if target != null:
		var hold_seconds: float = target.get_hold_seconds() if target.has_method("get_hold_seconds") else 0.0
		if hold_seconds <= 0.0:
			if pressed and not _interact_was_pressed:
				target.interact(self)
		elif pressed:
			if not _interact_fired:
				_interact_hold += delta
				_set_interact_hold(_interact_hold / hold_seconds)
				if _interact_hold >= hold_seconds:
					_interact_fired = true
					_set_interact_hold(0.0)
					target.interact(self)
		else:
			_reset_interact_hold()
	_interact_was_pressed = pressed


## Dá para interagir agora? Não na abertura, em viagem, com painel aberto ou
## com um jogo abrindo/rodando.
func _can_interact() -> bool:
	return not in_intro and not _traveling and not is_overlay_open() \
			and not GameLauncher.is_busy() and not AppLauncher.is_busy()


## O que o raio do olhar acertou, se estiver ao alcance (look_distance)
## medido a partir da cabeça do jogador, e não da câmera: na terceira pessoa,
## não dá para interagir de mais longe que na primeira. null = nada.
func _look_target() -> Object:
	if not _look_ray.is_colliding():
		return null
	if _look_ray.get_collision_point().distance_to(_head.global_position) > look_distance:
		return null
	return _look_ray.get_collider()


func _find_interactable(hit: Object) -> Node:
	var node := hit as Node
	while node != null:
		if node.has_method("interact"):
			return node
		node = node.get_parent()
	return null


func _reset_interact_hold() -> void:
	if _interact_hold > 0.0:
		_set_interact_hold(0.0)
	_interact_hold = 0.0
	_interact_fired = false


func _set_interact_hold(ratio: float) -> void:
	if is_instance_valid(_interact_target) and _interact_target.has_method("set_hold"):
		_interact_target.set_hold(clampf(ratio, 0.0, 1.0))


## Sobe pela árvore de nós a partir do que o raio acertou, procurando alguém
## que saiba se descrever: get_look_info() (completo) ou get_look_label()
## (só o texto "Nome — detalhes", que vira title e detail).
func _find_look_info(hit: Object) -> Dictionary:
	var node := hit as Node
	while node != null:
		if node.has_method("get_look_info"):
			return node.get_look_info()
		if node.has_method("get_look_label"):
			var parts: PackedStringArray = str(node.get_look_label()).split(" — ", true, 1)
			return {"title": parts[0], "detail": parts[1] if parts.size() > 1 else ""}
		node = node.get_parent()
	return {}
