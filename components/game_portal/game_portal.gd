class_name GamePortal
extends Node3D
## GamePortal: qualquer lugar do mundo que "é" um jogo.
##
## Hoje fica na porta de um prédio; no futuro pode ficar numa caverna, num portão
## ou no boxe de uma pista. Por isso ele NÃO sabe nada sobre prédios.
##
## Convenção de posição (vale para qualquer mundo):
##   - a origem do portal fica no CHÃO, no meio da passagem;
##   - o eixo +Z local aponta para FORA (de onde o jogador vem);
##   - a área de entrada fica logo atrás da origem (lado -Z, "dentro").
##
## Nós filhos (veja game_portal.tscn):
##   EntryArea   : a "porta". Ficar dentro dela por enter_time segundos abre o jogo.
##   LookArea    : alvo do raio da câmera; olhar para ela mostra o nome no HUD.
##   FriendSpot  : onde NPCs de amigos vão aparecer (fase 5).
##   ReturnPoint : onde o jogador reaparece quando o jogo fecha.
##
## A PORTA QUE INSTALA (Fase 26.6): com "installable" ligado, a porta também serve a
## um jogo da conta que não está no disco. Só a pronta carrega e abre o jogo; na
## apagada, segurar E pede a instalação à Steam. Quem sabe como está o jogo é o
## InstallWatch: o portal pergunta a ele toda vez (get_state) e não guarda resposta.
## Com "installable" desligado (o padrão), a porta está sempre pronta.

## A carga da porta mudou (0..1; 0 = parada). Quem desenha a casca (o prédio)
## escuta para acender o vão; o portal não sabe quem é.
signal charge_changed(ratio: float)
## O estado da porta mudou (só com "installable"). O de quando ela nasceu não avisa:
## quem chega pergunta get_state e depois escuta.
signal state_changed(state: State)

enum State {
	READY,          ## o jogo está no disco: entrar na porta abre
	NOT_INSTALLED,  ## não está, e nada está baixando (um pedido que a pessoa ainda
	                ## não confirmou na janela da Steam também é isto)
	INSTALLING,     ## na fila, baixando ou pausado
}

## App ID da Steam do jogo deste portal (0 = nenhum).
@export var app_id: int = 0
## Nome para mostrar. Se ficar vazio, usamos o nome que a Steam conhece.
@export var display_name: String = ""
## Segundos parado na porta até o jogo abrir (a tela escurece nesse tempo).
@export var enter_time: float = 1.5
## Tamanho da área de entrada (largura, altura, profundidade), em metros.
@export var entry_size: Vector3 = Vector3(2.0, 2.6, 1.2)
## Tamanho da área "olhável" (largura, altura, profundidade), em metros.
@export var look_size: Vector3 = Vector3(3.0, 3.5, 1.0)
## Esta porta aceita um jogo que não está no disco? Escolha antes de pôr na árvore.
@export var installable: bool = false

## Ao sair da porta antes da hora, a tela clareia X vezes mais rápido do que escureceu.
const CANCEL_SPEED: float = 3.0
## Segundos para a tela clarear quando o jogador volta do jogo.
const RETURN_FADE_TIME: float = 0.8
## Distância entre amigos lado a lado, e quantos cabem por fileira.
const FRIEND_SPACING: float = 1.5
const FRIENDS_PER_ROW: int = 6
## Segundos segurando E até pedir a instalação (o mesmo tempo da estante da casa).
const INSTALL_HOLD_SECONDS: float = 1.2
## Onde a mão alcança a porta que instala: a altura de uma maçaneta (m).
const HAND_SPOT: Vector3 = Vector3(0.0, 1.05, 0.0)

## Sons (Kenney, CC0): rumor grave (diferente do zumbido dos hologramas) enquanto a tela escurece e "whoosh" ao entrar.
const CHARGE_SOUND: AudioStream = preload("res://assets/kenney/sci-fi-sounds/spaceEngineLow_000.ogg")
const ENTER_SOUND: AudioStream = preload("res://assets/kenney/sci-fi-sounds/doorOpen_000.ogg")
## Tom e volume do zumbido: do começo ao fim da espera na porta.
const CHARGE_PITCH: Vector2 = Vector2(0.7, 1.7)
const CHARGE_VOLUME_DB: Vector2 = Vector2(-20.0, -6.0)

@onready var _entry_area: Area3D = $EntryArea
@onready var _entry_shape: CollisionShape3D = $EntryArea/CollisionShape3D
@onready var _look_shape: CollisionShape3D = $LookArea/CollisionShape3D
@onready var _return_point: Marker3D = $ReturnPoint
## Onde o primeiro amigo que joga este jogo aparece (os outros se espalham).
@onready var friend_spot: Marker3D = $FriendSpot

## O ponto da porta que a mão alcança (só com "installable"; a casca pode mudá-lo de
## lugar). O -Z entra na porta, como o AvatarHand espera. Hoje quem pede é a mira; a
## VR vai pedir por aqui.
var hand_point: Marker3D = null
## A janela do hub está na frente? Só os testes trocam.
var focus_checker: Callable = func() -> bool: return DisplayServer.window_is_focused()

## Bonequinhos dos amigos jogando este jogo agora.
var _friend_npcs: Array[FriendNpc] = []

## Quem está parado na porta agora (null = ninguém).
var _player: Player = null
## Há quantos segundos o jogador está na porta.
var _charge: float = 0.0
## true entre chamar GameLauncher.launch() e receber session_ended.
var _waiting_for_game: bool = false

## Último valor mandado em charge_changed.
var _last_ratio: float = 0.0
## Último estado avisado em state_changed. Serve só para não repetir o aviso.
var _last_state: State = State.READY
## A SEGURADA do E: o círculo está na tela por causa desta porta; ele encheu; ou a
## segurada não vale (só soltar e segurar de novo resolve).
var _hold_shown: bool = false
var _hold_filled: bool = false
var _hold_refused: bool = false
var _charge_sound: AudioStreamPlayer3D
var _enter_sound: AudioStreamPlayer


func _ready() -> void:
	# O grupo "game_portal" é como a busca (Tab) acha todos os jogos do mundo.
	add_to_group("game_portal")
	_apply_sizes()
	_build_sounds()
	_entry_area.body_entered.connect(_on_entry_body_entered)
	_entry_area.body_exited.connect(_on_entry_body_exited)
	GameLauncher.session_ended.connect(_on_session_ended)
	FriendsService.friends_changed.connect(_update_friends)
	_update_friends()
	if installable:
		_build_install_target()
		_last_state = get_state()
		InstallWatch.state_changed.connect(_on_install_state_changed)


func _exit_tree() -> void:
	_on_install_hold(0.0)  # a porta que some no meio não deixa o círculo na tela


func _process(delta: float) -> void:
	if _waiting_for_game:
		return

	if _player != null and app_id > 0 and get_state() == State.READY:
		_charge += delta                         # na porta: escurece
	elif _charge > 0.0:
		_charge = maxf(0.0, _charge - delta * CANCEL_SPEED)  # saiu: clareia
	else:
		return  # ninguém aqui e nada acontecendo: não mexe na tela

	var ratio := _charge / enter_time
	# Vinheta que fecha das bordas + anel em volta da mira, na cor do bairro.
	ScreenFade.set_door_charge(ratio, get_game_name(),
			GameCategories.get_neon_color(GameCategories.get_category_id(app_id)))
	_update_charge_sound(ratio)
	_emit_charge(ratio)
	if _charge >= enter_time:
		_start_game()


func _emit_charge(ratio: float) -> void:
	ratio = clampf(ratio, 0.0, 1.0)
	if not is_equal_approx(ratio, _last_ratio):
		_last_ratio = ratio
		charge_changed.emit(ratio)


## O zumbido sobe de tom e de volume enquanto a tela escurece.
func _update_charge_sound(ratio: float) -> void:
	if ratio <= 0.0:
		_charge_sound.stop()
		return
	if not _charge_sound.playing:
		_charge_sound.play()
	_charge_sound.pitch_scale = lerpf(CHARGE_PITCH.x, CHARGE_PITCH.y, ratio)
	_charge_sound.volume_db = lerpf(CHARGE_VOLUME_DB.x, CHARGE_VOLUME_DB.y, ratio)


func _build_sounds() -> void:
	_charge_sound = AudioStreamPlayer3D.new()
	_charge_sound.stream = AmbientEmitter.looping(CHARGE_SOUND)
	_charge_sound.bus = &"Efeitos"
	_charge_sound.position = Vector3(0.0, 1.5, -0.6)  # dentro do vão da porta
	add_child(_charge_sound)

	_enter_sound = AudioStreamPlayer.new()
	_enter_sound.stream = ENTER_SOUND
	_enter_sound.bus = &"Efeitos"
	_enter_sound.volume_db = -4.0
	# ALWAYS: o hub pausa logo depois de entrar, mas o "whoosh" termina de tocar.
	_enter_sound.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_enter_sound)


## Como está a porta AGORA. A resposta vem sempre do InstallWatch, então vale para
## qualquer caminho: pedido daqui, começado na Steam, cancelado, desinstalado por fora
## ou terminado com o hub dormindo.
func get_state() -> State:
	if not installable:
		return State.READY
	match InstallWatch.state_of(app_id):
		InstallWatch.State.READY:
			return State.READY
		InstallWatch.State.NONE, InstallWatch.State.REQUESTED:
			return State.NOT_INSTALLED
	return State.INSTALLING


## O aviso vem de qualquer jogo e em mais passos que os nossos: só repassamos o que
## muda o estado desta porta.
func _on_install_state_changed(_app_id: int, _state: InstallWatch.State) -> void:
	if get_state() == _last_state:
		return
	_last_state = get_state()
	# Quem já estava na porta apagada quando o jogo ficou pronto não entrou para jogar:
	# precisa sair e entrar de novo.
	_player = null
	state_changed.emit(_last_state)


# --- Pedir a instalação ------------------------------------------------------

func _build_install_target() -> void:
	var look_area: Area3D = $LookArea
	look_area.set_script(InstallTarget)
	(look_area as InstallTarget).portal = self
	hand_point = Marker3D.new()
	hand_point.name = "HandPoint"
	hand_point.position = HAND_SPOT
	add_child(hand_point)


## Dá para pedir agora? Com a janela da Steam na frente, não: o controle continua
## chegando ao hub, e o botão apertado lá pediria de novo aqui.
func _can_ask_install() -> bool:
	return app_id > 0 and get_state() == State.NOT_INSTALLED and focus_checker.call()


## O E está sendo segurado (0 = acabou: soltou, desviou o olhar ou encheu). Se num
## momento dela não dava para pedir, a segurada inteira não vale: quem volta da janela
## da Steam com o botão ainda apertado não pede nada sem querer.
func _on_install_hold(ratio: float) -> void:
	if ratio <= 0.0:
		_hold_refused = false
	else:
		_hold_refused = _hold_refused or not _can_ask_install()
		if _hold_refused:
			ratio = 0.0
		_hold_filled = ratio >= 1.0
	if ratio <= 0.0 and not _hold_shown:
		return
	_hold_shown = ratio > 0.0
	ScreenFade.set_door_charge(ratio, get_game_name(),
			GameCategories.get_neon_color(GameCategories.get_category_id(app_id)),
			InputDevice.fill("solte {interact} para cancelar"), true)


## A segurada encheu. Se a pessoa fechou a janela da Steam sem confirmar, segurar de
## novo a abre outra vez.
func _on_install_asked(player: Player) -> void:
	if not _hold_filled:
		return  # a segurada não valia
	_hold_filled = false
	if InstallWatch.request(app_id):
		return
	player.get_hud().show_report("Não consegui pedir a instalação de %s\n" % get_game_name()
			+ "Abra a Steam e tente de novo.", Toast.Kind.ERROR)


## O alvo do olhar da porta que instala: o LookArea, respondendo ao "segurar E" (o
## contrato está no Player._update_interact). Fica no LookArea, e não no portal, porque
## os amigos na porta são filhos do portal: olhar para um deles e segurar E pediria a
## instalação.
class InstallTarget extends Area3D:
	var portal: GamePortal

	func get_hold_seconds() -> float:
		return INSTALL_HOLD_SECONDS

	func set_hold(ratio: float) -> void:
		portal._on_install_hold(ratio)

	func interact(player: Node) -> void:
		portal._on_install_asked(player as Player)


# --- O cartão ----------------------------------------------------------------

## Nome do jogo deste portal ("" se não houver jogo).
func get_game_name() -> String:
	if not display_name.is_empty():
		return display_name
	return GameInfo.game_name(app_id)


## "Contrato" com o jogador: o texto que aparece no HUD ao olhar para cá.
## Ex.: "Balatro — 24 h jogadas · jogado ontem"
func get_look_label() -> String:
	if app_id <= 0:
		return "Portal sem jogo configurado"
	var info := GameInfo.play_info(app_id)
	return get_game_name() if info.is_empty() else "%s — %s" % [get_game_name(), info]


## Versão completa do contrato, para o cartão do HUD:
##   label/label_color: a categoria do jogo ("CARTAS E TABULEIRO", na cor néon);
##   title/detail: o nome e "24 h jogadas · jogado ontem";
##   friends: "Ana e Bruno jogando agora" ("" = ninguém);
##   accent: cor da mira enquanto olha para cá;
##   action: como entrar ("Entre pela porta para jogar"). O texto é genérico
##   (vale para prédio, arco ou o que for a casca). Fica aqui, e não no
##   GameInfo, porque a estante usa o mesmo cartão com outra ação. Na porta que
##   não está pronta, é como instalar ou como vai o download (GameInfo).
func get_look_info() -> Dictionary:
	if app_id <= 0:
		return {"title": "Portal sem jogo configurado"}
	var info := GameInfo.look_info(app_id, get_game_name())
	info["action"] = "Entre pela porta para jogar" if get_state() == State.READY \
			else GameInfo.install_text(app_id)
	return info


## Posição e direção onde o jogador reaparece ao voltar do jogo.
func get_return_transform() -> Transform3D:
	return _return_point.global_transform


## Na frente da porta, virado PARA ela (o ReturnPoint olha para a rua). É o
## destino da busca (Shift+Enter) e do mural de amigos da casa.
func get_arrival_transform() -> Transform3D:
	return Transform3D(global_basis, _return_point.global_position)


func _start_game() -> void:
	_waiting_for_game = true
	ScreenFade.set_door_charge(0.0)  # a vinheta já está toda preta: troca pela cortina
	ScreenFade.set_amount(1.0)
	_charge_sound.stop()
	_emit_charge(0.0)
	_enter_sound.play()
	GameLauncher.launch(app_id, self)


func _on_session_ended(ended_app_id: int, source: Node, _success: bool, _message: String) -> void:
	if source == self:
		# A sessão que ESTE portal pediu acabou.
		_waiting_for_game = false
		_charge = 0.0
		# Coloca o jogador na frente da porta (fora da área, para não reabrir o jogo).
		_teleport_player_to_door(_player)
		# Se o hub nem chegou a dormir (ex.: o jogo não está mais instalado),
		# quem escureceu a tela foi este portal, então ele mesmo clareia.
		if not HubWindow.is_sleeping:
			ScreenFade.fade_in(RETURN_FADE_TIME)
	elif source == null and ended_app_id == app_id and app_id > 0:
		# Este jogo foi aberto POR FORA do hub e fechou: o jogador volta na
		# porta deste portal, como se tivesse entrado por aqui. Em casa, não:
		# quem está na estante ou no computador não é puxado para a rua.
		var player := get_tree().get_first_node_in_group("player") as Player
		if player == null or not player.is_indoors():
			_teleport_player_to_door(player)


## Leva o jogador para o ReturnPoint. Se não soubermos quem é (null), procuramos
## pelo grupo "player".
func _teleport_player_to_door(player: Player) -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Player
	if player != null:
		player.teleport_to(get_return_transform())


func _on_entry_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player = body as Player


func _on_entry_body_exited(body: Node3D) -> void:
	if body == _player:
		_player = null


## Mostra, ao lado da porta, os amigos que estão jogando este jogo agora.
func _update_friends() -> void:
	for npc in _friend_npcs:
		npc.queue_free()
	_friend_npcs.clear()
	if app_id <= 0:
		return

	var friends := FriendsService.get_friends_playing(app_id)
	for i in friends.size():
		var npc := FriendNpc.new()
		npc.friend = friends[i]
		npc.show_game_name = false  # a placa do prédio já diz qual é o jogo
		npc.position = _friend_slot(i)
		add_child(npc)
		_friend_npcs.append(npc)


## Posição do amigo número "index": o primeiro no FriendSpot, os outros se
## alternando dos dois lados da porta (sem bloquear a entrada), em fileiras.
func _friend_slot(index: int) -> Vector3:
	var row := floori(index / float(FRIENDS_PER_ROW))
	var in_row := index % FRIENDS_PER_ROW
	var side := 1.0 if in_row % 2 == 0 else -1.0
	var step := floori(in_row / 2.0)
	var base := friend_spot.position
	return Vector3(side * (absf(base.x) + step * FRIEND_SPACING), base.y, base.z + row * FRIEND_SPACING)


## Cada portal ganha formas de colisão próprias com os tamanhos exportados.
## (Criamos novas para não compartilhar a mesma forma entre portais diferentes.)
func _apply_sizes() -> void:
	var entry_box := BoxShape3D.new()
	entry_box.size = entry_size
	_entry_shape.shape = entry_box
	_entry_shape.position = Vector3(0.0, entry_size.y / 2.0, -entry_size.z / 2.0)

	var look_box := BoxShape3D.new()
	look_box.size = look_size
	_look_shape.shape = look_box
	_look_shape.position = Vector3(0.0, look_size.y / 2.0, 0.0)
