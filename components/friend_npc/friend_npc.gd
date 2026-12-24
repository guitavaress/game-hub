class_name FriendNpc
extends Node3D
## Um amigo da Steam "em pessoa", como HOLOGRAMA: o personagem dele (25.8), com as
## cores à mostra e o brilho do holograma na cor do status por cima, parado e
## "respirando" (animação Idle), flutuando 4 cm sobre um pequeno projetor. Em
## cima, a plaquinha (NamePlate) com a foto, o nome e o status (some de longe).
## O projetor faz um zumbido baixinho, que só se ouve de perto.
##
## Uso:  var npc := FriendNpc.new();  npc.friend = ficha;  add_child(npc)
## Qual personagem é o dele, quem sabe é o Avatars. O modelo carrega em segundo
## plano: até chegar, só o projetor e a plaquinha aparecem.
## A origem deste nó fica no chão, no centro do projetor; o amigo olha para +Z.
##
## Olhar para ele (raio da câmera) mostra "Nome — status" no HUD, pelo mesmo
## "contrato" dos portais: o método get_look_label().

const HOLOGRAM_SHADER: Shader = preload("res://components/friend_npc/hologram.gdshader")
const HUM_SOUND: AudioStream = preload("res://assets/kenney/sci-fi-sounds/forceField_000.ogg")
## Quanto o corpo flutua acima do projetor (m).
const FIGURE_BASE: float = 0.105  # topo do projetor (0,065) + 4 cm
const COLLISION_RADIUS: float = 0.35
## Quanto a plaquinha fica acima do topo da cabeça (m).
const PLATE_GAP: float = 0.1
## Onde ficam os olhos, em fração da altura do personagem.
const EYES_AT: float = 0.92
## Além desta distância da câmera (m), a figura para de se mexer: não se vê, e custa.
const STILL_BEYOND: float = 35.0
## Quadros entre um personagem e outro, quando precisam vir do disco.
const TURN_GAP: int = 3
const STATUS_COLOR_PLAYING: Color = Color("5fe3a1")
const STATUS_COLOR_ONLINE: Color = Color("6fb7ff")
const STATUS_COLOR_AWAY: Color = Color("8a96a8")

## As poses paradas (todas em loop); cada amigo fica com uma, sorteada pelo id dele. Quem
## escolheu um jeito de andar (25.20) fica com a pose desse jeito.
const IDLES: Array[StringName] = [AvatarClips.IDLE, AvatarClips.IDLE_SUBTLE,
		AvatarClips.IDLE_FOLD_ARMS, AvatarClips.IDLE_LISTENING]
## O amigo se vira e olha para o jogador a até esta distância (m, no chão). Com folga: só
## desiste além de LOOK_OFF, para não piscar na fronteira.
const LOOK_ON: float = 4.0
const LOOK_OFF: float = 4.6
## A figura só gira quando o jogador passa deste ângulo da frente dela (a cabeça alcança o
## resto); gira até ficar a menos de TURN_DONE. Quem conversa parado na frente não o faz girar.
const TURN_START: float = deg_to_rad(50.0)
const TURN_DONE: float = deg_to_rad(8.0)
## O giro: velocidade máxima e aceleração (rad/s e rad/s²); a partida e a chegada são suaves.
const TURN_SPEED: float = deg_to_rad(150.0)
const TURN_ACCEL: float = deg_to_rad(600.0)
## Só acena quando já está de frente para o jogador, a menos deste ângulo.
const WAVE_ANGLE: float = deg_to_rad(60.0)
## Quão depressa a cabeça vai ao jogador (1/s): ela chega antes do corpo, e volta devagar.
const GAZE_SPEED: float = 3.0
## A distância do ponto de olhar à frente da cabeça (m).
const GAZE_REACH: float = 2.0
## Mais perto que isto (rad) da frente do corpo, a cabeça já voltou.
const GAZE_HOME: float = deg_to_rad(1.5)
## Sem jogador na árvore, procura de novo a cada tanto (s). Com um, não procura mais.
const PLAYER_RETRY: float = 1.0
## A altura dos olhos (m) se o jogador não tiver o nó "Head".
const EYE_HEIGHT: float = 1.6

## O quadro da vez do próximo personagem, para todos os amigos.
static var _next_turn: int = 0

var friend: SteamFriend
## Mostrar o nome do jogo no rótulo? Na porta do próprio jogo é redundante
## (o letreiro do prédio já diz), então lá o rótulo fica só "Jogando agora".
var show_game_name: bool = true

var _plate: NamePlate
var _figure: Node3D
var _body: AvatarBody
var _collision: CollisionShape3D
## O quadro em que chega a vez deste personagem (-1 = não espera).
var _dress_at: int = -1
## A altura dos olhos deste personagem (m, no espaço do amigo).
var _gaze_height: float = 0.0
var _phase: float = 0.0
## O jogador está perto (o amigo se vira, olha e já acenou)?
var _watching: bool = false
## Já acenou nesta aproximação? Só volta a acenar depois de o jogador se afastar.
var _waved: bool = false
## O quanto a figura girou (rad) em relação à frente de origem do amigo; 0 = de origem.
var _turn: float = 0.0
var _turn_speed: float = 0.0
## A figura está girando até o jogador?
var _turning: bool = false
## Para onde a cabeça aponta (giro e altura, rad, no espaço do amigo); anda aos poucos.
var _gaze_yaw: float = 0.0
var _gaze_pitch: float = 0.0
## O olhar do corpo está ligado? (Desliga de verdade quando tudo voltou à frente.)
var _gazing: bool = false
## O jogador e a cabeça dele, guardados (o grupo "player" é consultado só sem eles).
var _player: Node3D
var _player_head: Node3D
var _retry: float = 0.0


func _ready() -> void:
	_phase = float(posmod(hash(friend.steam_id), 1000)) / 1000.0 * TAU
	_build_collision()
	_build_projector()
	_build_figure()
	_build_plate()
	_build_hum()
	_fit_height()
	Avatars.friend_changed.connect(_on_friend_changed)


func _process(delta: float) -> void:
	if _dress_at >= 0 and Engine.get_process_frames() >= _dress_at:
		_dress()
	_update_attention(delta)
	if _rest_when_far():
		return
	# Flutua bem pouquinho (cada amigo num ritmo diferente); a respiração vem
	# da animação.
	_figure.position.y = FIGURE_BASE + 0.015 * sin(Time.get_ticks_msec() / 1000.0 * 1.2 + _phase)


## O CORPO LONGE GASTA POUCO: sem a animação, o esqueleto não muda e a Godot não recalcula a
## malha. Quem está olhando, girando ou acenando termina antes de parar.
func _rest_when_far() -> bool:
	var camera := get_viewport().get_camera_3d()
	var still := camera != null and not _gazing and _turn == 0.0 \
			and _body.get_gestures().shown == AvatarGestures.NONE \
			and camera.global_position.distance_squared_to(global_position) > STILL_BEYOND * STILL_BEYOND
	_body.get_animation_player().active = not still
	return still


## Qual das poses paradas é a deste amigo (a mesma a cada abertura: só depende do id e do jeito
## de andar, o "walk" da receita dele).
static func idle_for(steam_id: String, walk: int = 0) -> StringName:
	if walk > 0:
		return AvatarClips.WALKS[walk]["stand"]
	return IDLES[posmod(hash(steam_id) >> 5, IDLES.size())]


## O jogador chegou perto? A figura se vira para ele, a cabeça olha antes do corpo chegar, e o
## amigo acena uma vez. Longe e de origem, só a conta da distância roda.
func _update_attention(delta: float) -> void:
	if not is_instance_valid(_player):
		_retry -= delta
		if _retry > 0.0:
			return
		_retry = PLAYER_RETRY
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
		_player_head = _player.get_node_or_null("Head") as Node3D
	var eyes := _player_head.global_position if is_instance_valid(_player_head) \
			else _player.global_position + Vector3.UP * EYE_HEIGHT
	var way := to_local(eyes)
	var away := Vector2(way.x, way.z).length()
	_watching = away <= (LOOK_OFF if _watching else LOOK_ON)
	if away > LOOK_OFF:
		_waved = false  # afastou-se: a próxima aproximação acena de novo
	if not _watching and not _gazing and _turn == 0.0:
		return
	# Para onde o jogador está, a partir da frente de origem (giro) e do chão (altura).
	var bearing := atan2(way.x, way.z)
	var off := wrapf(bearing - _turn, -PI, PI)  # quanto falta para a figura olhar para ele
	if _watching:
		if absf(off) > TURN_START:
			_turning = true
		elif absf(off) < TURN_DONE:
			_turning = false
		if not _waved and absf(off) < WAVE_ANGLE:
			_waved = true
			_body.play_gesture(AvatarGestures.WAVE)
	else:
		_turning = true  # voltar à frente de origem
	_turn_around(bearing if _watching else 0.0, delta)
	# A cabeça: vai ao jogador, ou volta para a frente do corpo.
	var step := 1.0 - exp(-GAZE_SPEED * delta)
	var pitch := atan2(way.y - _gaze_height, maxf(away, 0.1)) if _watching else 0.0
	_gaze_yaw += wrapf((bearing if _watching else _turn) - _gaze_yaw, -PI, PI) * step
	_gaze_pitch = lerpf(_gaze_pitch, pitch, step)
	if _watching or absf(wrapf(_gaze_yaw - _turn, -PI, PI)) > GAZE_HOME or _turn != 0.0:
		_gazing = true
		_body.look_at_point(to_global(Vector3(0.0, _gaze_height, 0.0) + GAZE_REACH * Vector3(
				sin(_gaze_yaw) * cos(_gaze_pitch), sin(_gaze_pitch), cos(_gaze_yaw) * cos(_gaze_pitch))))
	else:
		_gazing = false  # tudo voltou à frente: o olhar desliga de verdade
		_gaze_yaw = 0.0
		_gaze_pitch = 0.0
		_body.look_ahead()


## Gira a figura (só ela) para "goal" (rad, a partir da frente de origem), com partida e
## chegada suaves. Sem _turning, fica onde está.
func _turn_around(goal: float, delta: float) -> void:
	var left := wrapf(goal - _turn, -PI, PI)
	if not _watching and absf(left) <= 0.0005:
		_turn = 0.0  # de volta à origem
		_turn_speed = 0.0
		_figure.rotation.y = 0.0
		return
	var wanted := 0.0
	if _turning and absf(left) > 0.0005:
		wanted = signf(left) * minf(TURN_SPEED, sqrt(2.0 * TURN_ACCEL * absf(left)))
	_turn_speed = move_toward(_turn_speed, wanted, TURN_ACCEL * delta)
	if _turn_speed == 0.0 and wanted == 0.0:
		return
	var move := _turn_speed * delta
	if absf(move) >= absf(left) and signf(move) == signf(left):
		move = left  # chegou: não passa do ponto
		_turn_speed = 0.0
	_turn = wrapf(_turn + move, -PI, PI)
	_figure.rotation.y = _turn


## Texto do HUD ao olhar para o amigo.
func get_look_label() -> String:
	return "%s — %s" % [friend.name, friend.status_text()]


func _build_collision() -> void:
	# Colisão: o jogador não atravessa o amigo (camada 1 = mundo; o raio da
	# câmera também enxerga essa camada, então dá para "olhar" para ele).
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	_collision = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = COLLISION_RADIUS
	_collision.shape = capsule  # a altura vem do personagem (_fit_height)
	body.add_child(_collision)
	add_child(body)


## Projetor no chão: um disco de metal escuro com um anel de luz.
func _build_projector() -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("1A1D22")
	metal.metallic = 0.8
	metal.roughness = 0.35
	var disc := MeshInstance3D.new()
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 0.42
	disc_mesh.bottom_radius = 0.46
	disc_mesh.height = 0.06
	disc.mesh = disc_mesh
	disc.position = Vector3(0.0, 0.03, 0.0)
	disc.material_override = metal
	add_child(disc)

	var ring_material := StandardMaterial3D.new()
	ring_material.albedo_color = _status_color()
	ring_material.emission_enabled = true
	ring_material.emission = _status_color()
	ring_material.emission_energy_multiplier = 3.0
	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.33
	ring_mesh.outer_radius = 0.37
	ring.mesh = ring_mesh
	ring.position = Vector3(0.0, 0.065, 0.0)
	ring.material_override = ring_material
	add_child(ring)


## O corpo do holograma: o personagem do amigo, com o holograma por cima.
func _build_figure() -> void:
	_figure = Node3D.new()
	_figure.position.y = FIGURE_BASE
	add_child(_figure)

	var hologram := ShaderMaterial.new()
	hologram.shader = HOLOGRAM_SHADER
	hologram.set_shader_parameter("color", _status_color())
	_body = AvatarBody.new()
	_body.cast_shadows = false
	var recipe := Avatars.recipe_for_friend(friend.steam_id)
	var character := AvatarGallery.shared().find(recipe.body)
	var in_memory := recipe.body == AvatarSpec.CLASSIC or character == null or ResourceLoader.has_cached(character.model)
	if in_memory:
		_body.spec = recipe
	_body.overlay_material = hologram
	_body.model_changed.connect(_on_model_changed)
	_figure.add_child(_body)

	# Parado, respirando: cada amigo tem a sua pose (pelo id), começando num ponto.
	# O corpo volta a ela sozinho depois do aceno.
	var player := _body.get_animation_player()
	player.play(idle_for(friend.steam_id, recipe.walk))
	player.seek(_phase / TAU * player.current_animation_length, true)
	if not in_memory:
		_dress_in_turn()


## UM POR VEZ: dez personagens novos no mesmo quadro travavam a tela (~60 ms) quando a lista de
## amigos chegava. Cada um espera a sua vez (no _process), com a figura escondida.
func _dress_in_turn() -> void:
	_figure.visible = false
	_dress_at = maxi(Engine.get_process_frames() + 1, _next_turn)
	_next_turn = _dress_at + TURN_GAP


## Chegou a vez. A escolha do amigo pode ter mudado na espera: pergunta agora.
func _dress() -> void:
	_dress_at = -1
	_wear_recipe()
	if AvatarModel.key_of(_body.spec) == AvatarSpec.CLASSIC:
		_figure.visible = true  # o Clássico já estava aqui: não há modelo para esperar


## A colisão, a plaquinha e o olhar acompanham a altura do personagem.
func _fit_height() -> void:
	var top := FIGURE_BASE + _body.height
	(_collision.shape as CapsuleShape3D).height = top
	_collision.position.y = top / 2.0
	_plate.position.y = top + PLATE_GAP
	_gaze_height = FIGURE_BASE + _body.height * EYES_AT


## O personagem chegou (ou trocou). O corpo leva a pose, o olhar e o holograma para o esqueleto
## novo; aqui sobra a altura. A figura parada de longe precisa ser posta na pose uma vez, senão
## fica de braços abertos.
func _on_model_changed() -> void:
	var player := _body.get_animation_player()
	player.active = true
	player.advance(0.0)
	_figure.visible = true
	_fit_height()


## O hub ficou sabendo (num encontro) qual avatar o amigo escolheu.
func _on_friend_changed(steam_id: String) -> void:
	if steam_id == friend.steam_id:
		_wear_recipe()


## Veste a receita de agora do amigo, com a pose parada dela.
func _wear_recipe() -> void:
	var recipe := Avatars.recipe_for_friend(friend.steam_id)
	_body.apply_spec(recipe)
	_body.set_still_pose(idle_for(friend.steam_id, recipe.walk))


## A foto, o nome e o estado acima da cabeça (NamePlate). Quem não tem avatar
## próprio na Steam fica sem foto (nada de "?").
func _build_plate() -> void:
	var status := friend.status_text()
	if friend.is_playing() and not show_game_name:
		status = "Jogando agora"
	_plate = NamePlate.new()
	_plate.set_text(friend.name, status, _status_color())
	add_child(_plate)
	if not friend.has_custom_avatar():
		return
	var texture := FriendsService.get_avatar(friend)
	if texture != null:
		_plate.set_photo(texture)
	else:
		FriendsService.avatar_ready.connect(_on_avatar_ready)


## Zumbido do projetor: bem baixo (-24 dB) e só de perto (até 4 m).
func _build_hum() -> void:
	var hum := AudioStreamPlayer3D.new()
	hum.stream = AmbientEmitter.looping(HUM_SOUND)
	hum.bus = &"Ambiente"
	hum.volume_db = -24.0
	hum.pitch_scale = 0.55
	hum.max_distance = 4.0
	hum.unit_size = 1.0
	hum.autoplay = true
	hum.position = Vector3(0.0, 0.1, 0.0)
	add_child(hum)


func _on_avatar_ready(steam_id: String, texture: Texture2D) -> void:
	if steam_id == friend.steam_id:
		_plate.set_photo(texture)
		FriendsService.avatar_ready.disconnect(_on_avatar_ready)


func _status_color() -> Color:
	if friend.is_playing():
		return STATUS_COLOR_PLAYING
	if friend.status in [SteamFriend.Status.AWAY, SteamFriend.Status.SNOOZE]:
		return STATUS_COLOR_AWAY
	return STATUS_COLOR_ONLINE
