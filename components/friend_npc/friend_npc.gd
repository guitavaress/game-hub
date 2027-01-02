class_name FriendNpc
extends Node3D
## Um AMIGO da Steam em pessoa: o personagem dele, com o acabamento e a sombra de sempre (na
## Leve, sem sombra), que anda, senta e, parado, "respira". Em cima, a plaquinha (NamePlate) com a
## foto, o nome e o status, que some de longe. De perto, ele se vira para o jogador, olha e acena.
##
## O CONTRATO de quem cuida dos amigos (o FriendCrowd, dono de todos os corpos da cidade):
##   var npc := FriendNpc.new()
##   npc.friend = ficha              # antes do add_child
##   npc.character = "astronauta"    # o que o Avatars.cast_friends() deu; vazio = o sorteado dele
##   add_child(npc)
## - A ORIGEM do nó fica no chão, entre os pés, e o amigo olha para +Z. Quem só o põe num lugar
##   muda este nó: o corpo, a plaquinha e a colisão vão juntos.
## - QUEM O LEVA A PASSEAR chama pose(lugar, velocidade, sentado, assento), a cada quadro em que
##   algo muda: os passos seguem a velocidade, e ele senta. Andando ou sentado, ele olha e acena
##   sem parar e sem se virar. Antes de o fazer andar, take_turn() diz para onde ele está virado.
## - ELE NASCE INVISÍVEL e aparece aos poucos assim que o personagem carrega. fade_out() o faz
##   sumir, e fade_in(), voltar: também no meio um do outro, e com o personagem ainda carregando.
##   Cada pedido termina num sinal faded(shown). Só o que se vê tem colisão e rótulo.
## - A FICHA pode ser trocada a qualquer hora (npc.friend = nova), por outra da MESMA pessoa: a
##   plaquinha e o rótulo mudam na hora, e o corpo é o mesmo.
##
## O modelo carrega em segundo plano, um amigo por vez. O avatar que vem de um encontro
## (Avatars.friend_changed) entra sozinho.
## Olhar para ele (raio da câmera) mostra "Nome — status" no HUD, pelo mesmo
## "contrato" dos portais: o método get_look_label().

## O fade_in() ou o fade_out() terminou: ele está aqui de vez (true), ou sumiu (false).
signal faded(shown: bool)

const GROUP: StringName = &"friend_npc"
const COLLISION_RADIUS: float = 0.35
## Quanto a plaquinha fica acima do topo da cabeça (m).
const PLATE_GAP: float = 0.1
## A até que distância se lê a plaquinha (m): mais longe que a da visita, porque ele anda por aí.
const PLATE_DISTANCE: float = 8.0
## Onde ficam os olhos, em fração da altura do personagem.
const EYES_AT: float = 0.92
## Além desta distância da câmera (m), a figura para de se mexer: não se vê, e custa.
const STILL_BEYOND: float = 35.0
## Além desta (m), a pose dele muda mais devagar quanto mais longe (AvatarBody.pose_every): a cada metro,
## mais este tanto (s), até FAR_EVERY. Na tela, o corpo anda sempre um pixel, mais ou menos, entre duas poses.
const POSES_BEYOND: float = 10.0
const POSE_PER_METER: float = 1.0 / 900.0
## O corpo inteiro cabe a isto (m) do meio dele: fora da tela com esta folga, não se vê nada dele.
const BODY_REACH: float = 1.0
## Quadros entre um personagem e outro, quando precisam vir do disco.
const TURN_GAP: int = 3
## Longe e com a figura parada, a conta dele é só a cada tanto (s). Fora da tela, a pose também.
const FAR_EVERY: float = 1.0 / 30.0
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
## Andando ou sentado, ele não se vira: acena a quem a cabeça alcança.
const GREET_ANGLE: float = AvatarLook.YAW_MAX
## Quanto (rad) o ausente baixa a cabeça (Fase 27.9).
const BOW: float = AvatarLook.DOWN_MAX
## Na dupla, ele acena a quem chega até de lado: os dois olham um para o outro, e você vem da rua.
const CHAT_GREET_ANGLE: float = deg_to_rad(100.0)
## Quão depressa a cabeça vai ao jogador (1/s): ela chega antes do corpo, e volta devagar.
const GAZE_SPEED: float = 3.0
## A distância do ponto de olhar à frente da cabeça (m).
const GAZE_REACH: float = 2.0
## Mais perto que isto (rad) da frente do corpo, a cabeça já voltou.
const GAZE_HOME: float = deg_to_rad(1.5)
## Sem jogador na árvore, procura de novo a cada tanto (s). Com um, não procura mais.
const PLAYER_RETRY: float = 1.0
## Um lugar mais longe que isto (m) do de antes não foi um passo: a pose recomeça lá.
const PLACE_JUMP: float = 1.0
## A altura dos olhos (m) se o jogador não tiver o nó "Head".
const EYE_HEIGHT: float = 1.6

## O quadro da vez do próximo personagem, para todos os amigos.
static var _next_turn: int = 0

var friend: SteamFriend:
	set(value):
		friend = value
		_update_plate()
## Mostrar o nome do jogo no rótulo? Na porta do próprio jogo é redundante
## (o letreiro do prédio já diz), então lá o rótulo fica só "Jogando agora".
var show_game_name: bool = true:
	set(value):
		show_game_name = value
		_update_plate()
## O personagem (o id na galeria) enquanto não há avatar de um encontro. Vale o de antes do add_child.
var character: String = ""

var _plate: NamePlate
var _figure: Node3D
var _body: AvatarBody
var _collision: CollisionShape3D
var _fade: AvatarFade
## Ele deve estar aqui (fade_in) ou ir embora (fade_out)? E o sinal deste pedido já saiu?
var _shown: bool = true
var _told: bool = false
## O personagem dele já chegou alguma vez (antes, o corpo só tem um esqueleto emprestado).
var _arrived: bool = false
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
## O passeio: ele já andou alguma vez (o corpo tem pernas de andar), está a caminho, a que
## velocidade (m/s, no mundo), e quanto (0 a 1) e a que altura (m) está sentado.
var _strolls: bool = false
var _is_going: bool = false
var _velocity: Vector3 = Vector3.ZERO
var _seated: float = 0.0
var _seat: float = 0.0
## A dupla (27.9): a pose de agora (vazio = não conversa), se é ele quem acena, e se a ficha dele
## está aberta (aí ele é todo seu).
var _chat: StringName = &""
## Na dupla, é ele quem acena? Quem cuida dela escolhe, antes de você chegar.
var greets_in_chat: bool = true
var _sheet_open: bool = false
## O jogador e a cabeça dele, guardados (o grupo "player" é consultado só sem eles).
var _player: Node3D
var _player_head: Node3D
var _retry: float = 0.0
## A figura descansa, longe? E o tempo (s) desde a última conta.
var _rests: bool = false
var _owed: float = 0.0
var _pose_check_in: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	_phase = float(posmod(hash(friend.steam_id), 1000)) / 1000.0 * TAU
	_build_collision()
	_build_figure()
	_build_plate()
	_fit_height()
	Avatars.friend_changed.connect(_on_friend_changed)
	AppConfig.settings_changed.connect(_on_settings_changed)
	FriendsService.avatar_ready.connect(_on_avatar_ready)


func _process(delta: float) -> void:
	_owed += delta
	if _rests and _told and _owed < FAR_EVERY and _is_beyond(STILL_BEYOND):
		return
	delta = _owed
	_owed = 0.0
	if _dress_at >= 0 and Engine.get_process_frames() >= _dress_at:
		_dress()
	_advance_fade(delta)
	if _fade.alpha == 0.0:
		return  # ninguém o vê: não olha nem acena
	_update_attention(delta)
	_pose_check_in -= delta
	if _pose_check_in <= 0.0:
		_pose_check_in = 0.05
		_rest_when_far()
	if _strolls and _body.is_processing():
		_body.move(_body.global_basis.inverse() * _velocity, true)


# --- O passeio -----------------------------------------------------------------

## A que velocidade ele anda (m/s, no mundo). Pergunte aqui, e não pela diferença entre dois quadros: de
## longe, ele junta uns quadros num passo só, e a diferença diria "parado, parado, parado, disparado".
func get_velocity() -> Vector3:
	return _velocity


## Onde ele está AGORA: o lugar, a velocidade (m/s, no mundo) e quanto está sentado (0 a 1), com
## o assento a "seat" m do chão. "going" = a caminho: ele não se vira para ninguém.
func pose(place: Transform3D, velocity: Vector3 = Vector3.ZERO, seated: float = 0.0, seat: float = 0.0, going: bool = false) -> void:
	var jumped := place.origin.distance_to(global_position) > PLACE_JUMP
	global_transform = place
	_velocity = velocity
	_is_going = going
	if going or seated > 0.0:
		_face_ahead()
	if seated != _seated or seat != _seat:
		_seated = seated
		_seat = seat
		_body.set_rest(seated, seat)
		_fit_height()
	if jumped or not _strolls:
		_strolls = true
		_body.settle()


## Ele já andou, ou sentou, alguma vez: quem o leva continua a chamar pose().
func is_strolling() -> bool:
	return _strolls


## Para onde (rad, no mundo) a figura está virada. O nó passa a olhar para lá, e quem o leva
## continua daí: sair andando depois de olhar para alguém não dá um tranco.
func take_turn() -> float:
	rotation.y += _turn
	_gaze_yaw -= _turn
	_face_ahead()
	return AvatarMotion.yaw_of(global_basis)


## A figura olha para onde o nó olha.
func _face_ahead() -> void:
	_turn = 0.0
	_turn_speed = 0.0
	_turning = false
	_figure.rotation.y = 0.0


## CONVERSA EM DUPLA (Fase 27.9): ele faz esta pose (AvatarMotion.CHAT_POSES), de frente para o
## par; vazio = acabou. Quem passa perto é olhado só com a cabeça, e só um dos dois acena
## (greets_in_chat).
func chat(pose_clip: StringName) -> void:
	_chat = pose_clip
	_body.set_chat_pose(pose_clip)


## Um pé dele tocou o chão desde a última pergunta? (O som do passo, que é de quem cuida dele.)
func take_step() -> bool:
	return _body.take_step()


func _is_away() -> bool:
	return not friend.is_playing() and friend.status in [SteamFriend.Status.AWAY, SteamFriend.Status.SNOOZE]


# --- Aparecer e sumir ----------------------------------------------------------

func fade_in() -> void:
	_shown = true
	_told = false


func fade_out() -> void:
	_velocity = Vector3.ZERO  # ele some parado: as pernas também
	_shown = false
	_told = false
	_plate.set_process(true)  # ela também se apaga, mesmo longe: senão, surgiria acesa noutro lugar


## Some já, sem esmaecer: ninguém está olhando (o hub acabou de acordar).
func vanish() -> void:
	fade_out()
	_advance_fade(INF)


## O último pedido foi para ele estar aqui?
func is_shown() -> bool:
	return _shown


## Quanto dele se vê agora (0 a 1).
func get_alpha() -> float:
	return _fade.alpha if _fade != null else 0.0


## Pergunta a cada quadro como ele deve estar. Enquanto o personagem não chega, não há o que ver.
func _advance_fade(delta: float) -> void:
	_arrived = _arrived or (_dress_at < 0 and not _body.is_loading())
	var here := _shown and _arrived
	if _fade.alpha != (1.0 if here else 0.0):
		_plate.shown = here
		_fade.advance(here, delta)
		_figure.visible = _fade.alpha > 0.0
		_collision.disabled = _fade.alpha == 0.0
	elif here == _shown and not _told:
		_told = true
		faded.emit(_shown)


## Na Leve, sem sombra (o critério é o da equipe da luz).
func _on_settings_changed(section: String, key: String) -> void:
	if section == "video" and key == "quality":
		_fade.shadows = AppConfig.get_quality() != "leve"


# --- O corpo -------------------------------------------------------------------

## O CORPO LONGE GASTA POUCO: sem a animação, o esqueleto não muda e a Godot não recalcula a
## malha. Quem está olhando, girando ou acenando termina antes de parar. Quem anda continua
## mudando de lugar: só a pose descansa.
func _rest_when_far() -> void:
	_body.pose_every = _pose_every()
	# O ausente de cabeça já baixa também descansa: ela não se mexe mais.
	var still := (not _gazing or _is_away() and absf(_gaze_pitch + BOW) < 0.02) and _turn == 0.0 \
			and _body.get_gestures().shown == AvatarGestures.NONE \
			and _is_beyond(STILL_BEYOND)
	_rests = still
	_plate.set_process(not (still and _told))  # de longe ela nem se vê
	if not _strolls:
		_body.get_animation_player().active = not still
	elif still == _body.is_processing():
		_body.set_process(not still)
		if not still:
			_body.settle()


## De quanto em quanto tempo (s) a pose muda, visto daqui. Fora da tela, só a sombra dele pode aparecer.
func _pose_every() -> float:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return 0.0
	var middle := to_global(Vector3(0.0, _gaze_height / 2.0, 0.0))
	var away := camera.global_position.distance_to(middle)
	# Sentado ou parado (só respirando): taxa reduzida e escalonada por amigo (Fase 28.14).
	# Quem está andando preserva POSE_PER_METER (1/900) para manter os passos suaves e o contrato dos testes.
	var idle_still := not _is_going and _velocity.length_squared() < 0.01 and not _turning \
			and _body.get_gestures().shown == AvatarGestures.NONE
	var idle_every := 0.0
	if idle_still and _seated >= 1.0 and away > 4.0:
		idle_every = 1.0 / 15.0
	elif idle_still and away > 6.0:
		idle_every = 1.0 / 20.0
	var ahead := camera.global_position - camera.global_basis.z * away
	if away > AvatarFace.BESIDE and not camera.is_position_in_frustum(middle.move_toward(ahead, BODY_REACH)):
		return maxf(FAR_EVERY, idle_every)
	if idle_every > 0.0:
		return idle_every
	return minf(away * POSE_PER_METER, FAR_EVERY) if away > POSES_BEYOND else 0.0


## A câmera está a mais que isto (m) dele?
func _is_beyond(meters: float) -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and camera.global_position.distance_squared_to(global_position) > meters * meters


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
	# O ausente fica de cabeça baixa (sentado ou parado): não olha, não se vira e não acena. Com a
	# ficha aberta, ele levanta os olhos para você.
	var bows := _is_away() and not _is_going and not _sheet_open
	var sees := _watching and not _is_away() or _watching and _sheet_open
	if not sees and not bows and not _gazing and _turn == 0.0:
		return
	# Para onde o jogador está, a partir da frente de origem (giro) e do chão (altura).
	var bearing := atan2(way.x, way.z)
	var off := wrapf(bearing - _turn, -PI, PI)  # quanto falta para a figura olhar para ele
	# Andando ou sentado, o corpo segue para onde ia: só a cabeça e o braço são do jogador.
	var stays := _is_going or _seated > 0.0 or _chat != &"" and not _sheet_open
	if stays and sees:
		# Quem conversa volta a ficar de frente para o par; a caminho, ou sentado, não se vira.
		_turning = _chat != &"" and _turn != 0.0
		if not _waved and (_chat == &"" or greets_in_chat) and absf(off) < (GREET_ANGLE if _chat == &"" else CHAT_GREET_ANGLE):
			_waved = true
			_body.play_gesture(AvatarGestures.WAVE)
	elif sees:
		if absf(off) > TURN_START:
			_turning = true
		elif absf(off) < TURN_DONE:
			_turning = false
		if not _waved and absf(off) < WAVE_ANGLE:
			_waved = true
			_body.play_gesture(AvatarGestures.WAVE)
	else:
		_turning = true  # voltar à frente de origem
	_turn_around(bearing if sees and not (stays and _chat != &"") else 0.0, delta)
	# A cabeça: vai ao jogador, ou volta para a frente do corpo.
	var step := 1.0 - exp(-GAZE_SPEED * delta)
	var pitch := atan2(way.y - _gaze_height, maxf(away, 0.1)) if sees else (-BOW if bows else 0.0)
	_gaze_yaw += wrapf((bearing if sees else _turn) - _gaze_yaw, -PI, PI) * step
	_gaze_pitch = lerpf(_gaze_pitch, pitch, step)
	if sees or bows or absf(wrapf(_gaze_yaw - _turn, -PI, PI)) > GAZE_HOME or absf(_gaze_pitch) > GAZE_HOME or _turn != 0.0:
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
	if (not _watching or goal == 0.0) and absf(left) <= 0.0005:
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


# --- A ficha (Fase 27.8) ---------------------------------------------------------

## O cartão do HUD. A ação só aparece quando dá para falar com ele.
func get_look_info() -> Dictionary:
	var info := {"title": friend.name, "detail": friend.status_text()}
	if _can_talk():
		info["action"] = "{interact} para falar"
	return info


## Abre a ficha dele (o Player chama, pelo contrato do E).
func interact(player: Node) -> void:
	if _can_talk():
		FriendSheet3D.open(player as Player, self)


## Perto (ele já olha para você), e aqui de vez, sem estar aparecendo nem sumindo.
func _can_talk() -> bool:
	return _watching and _shown and get_alpha() == 1.0


## Com a ficha aberta, a plaquinha dá lugar a ela: diz a mesma coisa, e ficaria meio tapada.
func hide_plate(on: bool) -> void:
	_sheet_open = on
	_plate.shown = _shown and not on


## A cor do estado, a mesma da plaquinha.
func get_status_color() -> Color:
	return _status_color()


func _build_collision() -> void:
	# Colisão: o jogador não atravessa o amigo (camada 1 = mundo; o raio da
	# câmera também enxerga essa camada, então dá para "olhar" para ele).
	# AnimatableBody3D herda de StaticBody3D e evita reconstruir a árvore estática da Jolt ao andar.
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 1
	body.collision_mask = 0
	_collision = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = COLLISION_RADIUS
	_collision.shape = capsule  # a altura vem do personagem (_fit_height)
	_collision.disabled = true  # até ele aparecer
	body.add_child(_collision)
	add_child(body)


## O corpo: o personagem do amigo, que nasce transparente.
func _build_figure() -> void:
	_figure = Node3D.new()
	_figure.visible = false
	add_child(_figure)
	_body = AvatarBody.new()
	_body.greets_anywhere = true
	var recipe := _recipe()
	var known := AvatarGallery.shared().find(recipe.body)
	var in_memory := recipe.body == AvatarSpec.CLASSIC or known == null or ResourceLoader.has_cached(known.model)
	if in_memory:
		_body.spec = recipe
	_body.model_changed.connect(_on_model_changed)
	_figure.add_child(_body)
	_body.stagger_pose(_phase / TAU)
	_fade = AvatarFade.new(_body)
	_fade.shadows = AppConfig.get_quality() != "leve"

	# Parado, respirando: cada amigo tem a sua pose (pelo id), começando num ponto.
	# O corpo volta a ela sozinho depois do aceno.
	var player := _body.get_animation_player()
	player.play(idle_for(friend.steam_id, recipe.walk))
	player.seek(_phase / TAU * player.current_animation_length, true)
	if not in_memory:
		_dress_in_turn()


## UM POR VEZ: dez personagens novos no mesmo quadro travavam a tela (~60 ms) quando a lista de
## amigos chegava. Cada um espera a sua vez (no _process), sem aparecer.
func _dress_in_turn() -> void:
	_dress_at = maxi(Engine.get_process_frames() + 1, _next_turn)
	_next_turn = _dress_at + TURN_GAP


## Chegou a vez. A escolha do amigo pode ter mudado na espera: pergunta agora.
func _dress() -> void:
	_dress_at = -1
	_wear_recipe()


## A colisão, a plaquinha e o olhar acompanham a altura do personagem, e descem com quem senta.
func _fit_height() -> void:
	var top := _body.height - _seated * maxf(AvatarRest.HIPS_STANDING - AvatarRest.HIPS_ON_SEAT - _seat, 0.0)
	(_collision.shape as CapsuleShape3D).height = top
	_collision.position.y = top / 2.0
	_plate.position.y = top + PLATE_GAP
	_gaze_height = top - _body.height * (1.0 - EYES_AT)


## O personagem chegou (ou trocou). O corpo leva a pose, o olhar e a transparência para o esqueleto
## novo; aqui sobra a altura. A figura parada de longe precisa ser posta na pose uma vez, senão
## fica de braços abertos.
func _on_model_changed() -> void:
	var player := _body.get_animation_player()
	player.active = true
	player.advance(0.0)
	_fit_height()


## O hub ficou sabendo (num encontro) qual avatar o amigo escolheu.
func _on_friend_changed(steam_id: String) -> void:
	if steam_id == friend.steam_id:
		_wear_recipe()


func _recipe() -> AvatarSpec:
	return Avatars.recipe_for_friend(friend.steam_id, character)


## Veste a receita de agora do amigo, com a pose parada dela.
func _wear_recipe() -> void:
	var recipe := _recipe()
	_body.apply_spec(recipe)
	_body.set_still_pose(idle_for(friend.steam_id, recipe.walk))


func _build_plate() -> void:
	_plate = NamePlate.new()
	_plate.max_distance = PLATE_DISTANCE
	_plate.shown = false
	add_child(_plate)
	_update_plate()


## A foto, o nome e o estado acima da cabeça (NamePlate). Quem não tem avatar
## próprio na Steam fica sem foto (nada de "?"). A que falta chega pelo _on_avatar_ready.
func _update_plate() -> void:
	if _plate == null:
		return
	var status := friend.status_text()
	if friend.is_playing() and not show_game_name:
		status = "Jogando agora"
	_plate.set_text(friend.name, status, _status_color())
	_plate.set_photo(FriendsService.get_avatar(friend) if friend.has_custom_avatar() else null)


func _on_avatar_ready(steam_id: String, texture: Texture2D) -> void:
	if steam_id == friend.steam_id and friend.has_custom_avatar():
		_plate.set_photo(texture)


func _status_color() -> Color:
	if friend.is_playing():
		return STATUS_COLOR_PLAYING
	if friend.status in [SteamFriend.Status.AWAY, SteamFriend.Status.SNOOZE]:
		return STATUS_COLOR_AWAY
	return STATUS_COLOR_ONLINE
