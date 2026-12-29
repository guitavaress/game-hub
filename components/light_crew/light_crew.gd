class_name LightCrew
extends Node3D
## A EQUIPE DA LUZ (Fase 26.12): os três robôs que trabalham na porta de um jogo
## enquanto ele baixa. Há um trio só no mundo, e ele fica no que está baixando.
##
##   na fila     só a escada e a caixa na porta;
##   baixando    um na escada, um com a lâmpada, um na caixa; a barriga enche com a
##               porcentagem;
##   pausado     sentam na neve e cochilam;
##   pronto      a luz acende, eles comemoram, guardam tudo e vão embora;
##   cancelado   guardam tudo e saem.
##
## Ela serve a qualquer GamePortal e não sabe o que é casa, vila ou castelo. Serve também a
## um lugar sem porta de jogo (um Node3D qualquer): aí quem monta diz o jogo em site.next_id.
## Quem monta o mundo diz, para cada porta, só o que ela não tem como saber (veja Site):
##
##   var crew := LightCrew.new()
##   add_child(crew)
##   var site := crew.add_site(house.portal, points)  # do começo do caminho até a porta
##   site.lamp = Vector3(1.0, 2.0, -0.28)             # o fundo do lampião
##   site.wall_z = -0.58                              # onde a escada encosta
##   site.box_x = -1.4                                # onde a caixa fica
##   site.house_leads = true                          # a festa espera o celebrate()
##   ...
##   crew.celebrate(house.portal)                     # a luz da casa acendeu: festa!
##   site.portal = house.portal                       # a porta foi refeita no mesmo lugar
##
## A CENA SAI DO ESTADO, e não da ordem dos avisos. Quatro vezes por segundo ela
## pergunta como está cada porta (GamePortal.get_state e InstallWatch) e corrige o que
## os robôs fazem. Nenhum sinal de instalação é ouvido: não há aviso que possa faltar,
## repetir ou chegar fora de ordem.
##
## Quem está olhando vê os robôs chegarem e saírem andando. Sem ninguém olhando (o
## jogador longe, o hub dormindo, a porta que acabou de aparecer) nada é encenado: a
## porta só fica do jeito que o estado manda. Por isso, longe do jogador, não há nó
## nenhum em movimento.

enum Mode {
	AWAY,           ## não há robô nenhum à vista
	ON_DUTY,        ## indo para a porta, ou nela, fazendo o que o estado pede
	WAITING_LIGHT,  ## o jogo ficou pronto: todos olham o lampião
	PARTY,
	PACKING,        ## guardando a escada e a caixa
	LEAVING,
}

const BUSY: Array[InstallWatch.State] = [InstallWatch.State.QUEUED, InstallWatch.State.DOWNLOADING,
		InstallWatch.State.PAUSED]
## De quanto em quanto tempo ela olha o estado das portas (s).
const LOOK_INTERVAL: float = 0.25
## Até onde a equipe existe (m). Um robô de 75 cm a 60 m é um pontinho.
const REACH: float = 60.0
const REACH_LOW: float = 35.0
## Quem já está à vista só some um pouco mais longe: na divisa, ela não pisca.
const REACH_SLACK: float = 1.15
## Depois de acordar, o InstallWatch ainda está lendo o disco. O que mudar nestes
## segundos aconteceu com o hub dormindo: a cena só se acerta, sem encenação.
const CATCH_UP_SECONDS: float = 2.0

## Quanto a festa espera a luz: sozinha, só o tempo de prender a respiração; com
## "house_leads", até a casa mandar, ou até isto (a casa pode não mandar).
const BREATH_SECONDS: float = 0.8
const LIGHT_PATIENCE: float = 6.0
const PARTY_SECONDS: float = 5.0
const HOPS_UNTIL: float = 3.2
const HOP_EVERY: float = 0.78

## A distância entre um e outro na fila do caminho (m): atrás do primeiro vai a ponta
## da escada.
const FILE: Array[float] = [0.0, 1.75, 3.05]
## Na volta, a ordem é a de quem está mais perto da saída. Estas são as folgas entre um
## e o próximo, com e sem a escada no meio (m).
const LADDER_ROOM: float = 1.55
const FILE_ROOM: float = 0.95
const LANES: Array[float] = [-0.12, 0.16, -0.1]
## A que distância eles saem da frente do jogador, de um amigo (na porta em que trabalham,
## por exemplo) e uns dos outros (m).
const PLAYER_ROOM: float = 0.85
const ROBOT_ROOM: float = 0.42
## Entre duas pessoas mais juntas que isto não passa um robô: ele dá a volta nas duas (m).
## (Os lugares dos amigos na porta ficam a 1,5 m um do outro: ali ele passa.)
const GAP_ROOM: float = 1.4
## Eles notam quem chega perto; só notam de novo depois que a pessoa se afasta (m).
const NOTICE_NEAR: float = 5.0
const NOTICE_FAR: float = 7.5
const NOTICE_SECONDS: float = 2.8
const EYE_HEIGHT: float = 1.6

## A trapalhada: de quanto em quanto tempo uma acontece, durante o trabalho (s).
const MISHAP_EVERY: Vector2 = Vector2(8.0, 14.0)

const LADDER_LENGTH: float = 2.1
## Quanto a escada se inclina para a parede (rad).
const LADDER_LEAN: float = 0.26
const ROBOT_HEIGHT: float = 0.78
## Como a escada vai no ombro do primeiro e a caixa nos braços do terceiro, no espaço
## do corpo. A escada vai deitada: o comprido para a frente e a largura em pé.
const LADDER_HOLD: Transform3D = Transform3D(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0.27, 0.17, -0.95))
const BOX_HOLD: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.06, 0.33))
const LID_OPEN: float = -1.75

const GLOW_COLOR: Color = Color(1.0, 0.62, 0.26)
const GLOW_ENERGY: float = 1.3
const GLOW_RANGE: float = 3.5

const LADDER_MODEL: PackedScene = preload("res://assets/models/light_crew/ladder.glb")
const BOX_MODEL: PackedScene = preload("res://assets/models/light_crew/toolbox.glb")

const LADDER_SOUND: AudioStream = preload("res://assets/kenney/impact-sounds/impactWood_light_002.ogg")
const BOX_SOUND: AudioStream = preload("res://assets/kenney/rpg-audio/metalLatch.ogg")
const LID_SOUND: AudioStream = preload("res://assets/kenney/rpg-audio/metalClick.ogg")
const BUMP_SOUND: AudioStream = preload("res://assets/kenney/impact-sounds/impactPlank_medium_001.ogg")
const PARTY_SOUND: AudioStream = preload("res://assets/kenney/music-jingles/jingles_PIZZI04.ogg")
const STEP_SOUNDS: Array[AudioStream] = [
	preload("res://assets/kenney/impact-sounds/footstep_snow_000.ogg"),
	preload("res://assets/kenney/impact-sounds/footstep_snow_002.ogg"),
	preload("res://assets/kenney/impact-sounds/footstep_snow_004.ogg"),
]
const STEP_REACH: float = 12.0


## UMA PORTA QUE A EQUIPE ATENDE. As medidas são no espaço do portal: a origem no chão,
## no meio da passagem, e o +Z para fora.
class Site extends RefCounted:
	## A porta. Se ela for refeita no mesmo lugar (outro jogo, por exemplo), basta pôr a nova
	## aqui: quem estava trabalhando segue dali, conforme o estado dela.
	var portal: Node3D
	## O jogo que o lugar deve atender, só quando "portal" não é um GamePortal (0 = nenhum). A
	## equipe passa para ele na próxima olhada ou, se o de antes acabou de ficar pronto, depois
	## da festa.
	var next_id: int = 0
	## O jogo que ela atende ali agora. Só ela escreve.
	var app_id: int = 0
	## Por onde eles vêm e vão (global): do ponto de chegada até a frente da porta.
	var path: Curve3D = Curve3D.new()
	## O fundo do lampião em que trabalham. A escada fica embaixo dele.
	var lamp: Vector3 = Vector3(1.0, 2.05, -0.28)
	## A face da parede em que a escada encosta.
	var wall_z: float = -0.58
	## Onde a caixa fica, para um lado ou para o outro da porta.
	var box_x: float = -1.4
	## A luz é da casa: a festa espera o celebrate().
	var house_leads: bool = false

	## O que a equipe sabe desta porta desde a última olhada.
	var state: InstallWatch.State = InstallWatch.State.NONE
	var near: bool = false
	## Alguém já estava olhando na olhada anterior? Se não, nada é encenado.
	var watched: bool = false
	var light_on: bool = false
	var kit: Kit = null

	func game() -> int:
		return (portal as GamePortal).app_id if portal is GamePortal else app_id

	func frame() -> Transform3D:
		return portal.global_transform.orthonormalized()

	func at(x: float, z: float) -> Vector3:
		return frame() * Vector3(x, 0.0, z)

	## O giro (rad, no mundo) de quem olha nesta direção do espaço do portal.
	func yaw(x: float, z: float) -> float:
		var way := frame().basis * Vector3(x, 0.0, z)
		return atan2(way.x, way.z)

	func lamp_side() -> float:
		return -1.0 if lamp.x < 0.0 else 1.0

	func foot_z() -> float:
		return wall_z + LADDER_LENGTH * sin(LADDER_LEAN) + 0.04

	func ladder_place() -> Transform3D:
		return frame() * Transform3D(Basis(Vector3.RIGHT, -LADDER_LEAN), Vector3(lamp.x, 0.0, foot_z()))

	## Em que degrau ele fica: o mais alto em que a cabeça não bate no lampião.
	func rung() -> float:
		var steps := floori((lamp.y - ROBOT_HEIGHT) / cos(LADDER_LEAN) / CrewRobot.RUNG_STEP)
		return clampi(steps, 1, 9) * CrewRobot.RUNG_STEP

	## A caixa abre para o lado da porta: quem mexe nela fica de perfil para a rua.
	func box_place() -> Transform3D:
		return frame() * Transform3D(Basis(Vector3.UP, -PI / 2.0 * _box_side()), Vector3(box_x, 0.0, 0.35))

	func box_post() -> Vector3:
		return at(box_x - _box_side() * 0.42, 0.35)

	func box_yaw() -> float:
		return yaw(_box_side(), 0.0)

	## O da lâmpada fica do lado da escada em que a caixa não está.
	func bulb_x(gap: float) -> float:
		return lamp.x + gap * (1.0 if box_x < lamp.x else -1.0)

	## Os lugares do cochilo, lado a lado: o da caixa perto dela, o da escada perto da
	## escada, para um não cruzar com o outro.
	func seat(index: int) -> Vector3:
		return at(box_x * 0.62 + (index - 1) * 0.5 * _box_side(), 1.0)

	## Para que lado o de cada ponta se encosta no do meio.
	func seat_lean(index: int) -> float:
		return (1 - index) * -_box_side()

	func _box_side() -> float:
		return -1.0 if box_x < 0.0 else 1.0


## A ESCADA E A CAIXA de uma porta: no chão dela, ou nos braços da equipe.
class Kit extends RefCounted:
	const MOVE_SECONDS: float = 0.5
	const GROW_SECONDS: float = 0.35

	var ladder: Node3D
	var box: Node3D
	var ladder_held: bool = false
	var box_held: bool = false
	var lid_open: bool = false
	## Sumindo (ninguém pode vir buscar).
	var is_going: bool = false

	var _lid: Node3D
	var _lid_speed: float = 6.0
	var _shake: float = 0.0
	var _size: float = 1.0
	## De onde cada peça sai quando muda de mãos, e quanto falta (1 = chegou).
	var _from: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
	var _moved: Array[float] = [1.0, 1.0]

	func _init(parent: Node3D, held: bool, grows: bool) -> void:
		ladder = LADDER_MODEL.instantiate() as Node3D
		box = BOX_MODEL.instantiate() as Node3D
		_lid = box.find_child("lid", true, false) as Node3D
		ladder_held = held
		box_held = held
		_size = 0.0 if grows else 1.0
		parent.add_child(ladder)
		parent.add_child(box)

	func hold_ladder(held: bool) -> void:
		ladder_held = held
		_from[0] = ladder.global_transform
		_moved[0] = 0.0

	func hold_box(held: bool) -> void:
		box_held = held
		_from[1] = box.global_transform
		_moved[1] = 0.0

	func is_ladder_ready() -> bool:
		return not ladder_held and _moved[0] >= 1.0

	func is_box_ready() -> bool:
		return not box_held and _moved[1] >= 1.0

	func is_packed() -> bool:
		return ladder_held and box_held and _moved[0] >= 1.0 and _moved[1] >= 1.0

	func shake() -> void:
		_shake = 1.0

	func slam() -> void:
		lid_open = false
		_lid_speed = 24.0

	func open_lid() -> void:
		lid_open = true
		_lid_speed = 6.0

	func close_lid() -> void:
		lid_open = false
		_lid_speed = 6.0

	func is_gone() -> bool:
		return is_going and _size <= 0.0

	func free_nodes() -> void:
		ladder.queue_free()
		box.queue_free()

	## Leva cada peça para onde deve estar: "ladder_at" e "box_at" são do chão ou dos
	## braços, conforme o caso.
	func advance(delta: float, ladder_at: Transform3D, box_at: Transform3D) -> void:
		_size = move_toward(_size, 0.0 if is_going else 1.0, delta / GROW_SECONDS)
		_shake = move_toward(_shake, 0.0, delta / 1.1)
		if _shake > 0.0:
			ladder_at.basis = ladder_at.basis * Basis(Vector3.BACK, 0.11 * _shake * sin((1.0 - _shake) * 26.0))
		_move(0, ladder, ladder_at, delta)
		_move(1, box, box_at, delta)
		_lid.rotation.x = move_toward(_lid.rotation.x, LID_OPEN if lid_open else 0.0, _lid_speed * delta)

	func _move(index: int, thing: Node3D, goal: Transform3D, delta: float) -> void:
		_moved[index] = move_toward(_moved[index], 1.0, delta / MOVE_SECONDS)
		if _moved[index] < 1.0:
			var t := smoothstep(0.0, 1.0, _moved[index])
			goal = _from[index].interpolate_with(goal, t)
			goal.origin.y += 0.12 * sin(PI * t)
		# Cresce passando um pouco do ponto, e volta.
		goal.basis = goal.basis.scaled(Vector3.ONE * maxf(_size + 0.3 * sin(PI * _size) * _size, 0.001))
		thing.global_transform = goal


enum Mishap { NONE, BUMP, LID }

var _sites: Array[Site] = []
var _mode: Mode = Mode.AWAY
var _mode_time: float = 0.0
## A ordem da volta: quem está mais perto da saída vai na frente.
var _file: Array[CrewRobot] = []
## A porta em que o trio está, ou de onde está saindo (null = AWAY).
var _site: Site = null
var _robots: Array[CrewRobot] = []
var _climber: CrewRobot
var _bulb: CrewRobot
var _boxer: CrewRobot

## Eles viram este download andar: se ficar pronto, há festa.
var _party_due: bool = false
var _party_over: bool = false
var _hops: Array[float] = [0.0, 0.0, 0.0]
var _tossed: bool = false

var _look_in: float = 0.0
var _catch_up: float = 0.0
var _clock: float = 0.0
var _night: float = 0.0
var _is_low: bool = false

var _mishap: Mishap = Mishap.NONE
var _mishap_time: float = 0.0
var _mishap_hit: bool = false
var _next_mishap: float = MISHAP_EVERY.x
var _last_mishap: Mishap = Mishap.LID
var _swung: bool = false
var _noticed: bool = false
var _notice_time: float = 0.0

var _glow: OmniLight3D
var _sparks: GPUParticles3D
var _puffs: Array[GPUParticles3D] = []
var _snores: Array[Label3D] = []
var _voices: Array[AudioStreamPlayer3D] = []
var _next_voice: int = 0
## A música da festa tem voz própria: os passos não a cortam.
var _party_voice: AudioStreamPlayer3D
var _was_buried: Array[bool] = [true, true, true]
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("city_night")  # o relógio do mundo avisa a hora por este grupo
	_rng.seed = 2612
	HubWindow.woke_up.connect(_on_woke_up)
	AppConfig.settings_changed.connect(_on_settings_changed)
	_is_low = AppConfig.get_quality() == "leve"


func _exit_tree() -> void:
	for voice: AudioStreamPlayer3D in _voices:
		voice.stop()


func _process(delta: float) -> void:
	advance(delta)


# --- Por fora ----------------------------------------------------------------

## A equipe passa a atender esta porta. "points" é o caminho no mundo, do ponto de
## chegada até a frente da porta: eles andam só por ali. Uma Curve3D serve com
## curve.get_baked_points(). Ajuste o resto no Site que volta.
func add_site(portal: Node3D, points: PackedVector3Array) -> Site:
	remove_site(portal)
	var site := Site.new()
	site.portal = portal
	for point: Vector3 in points:
		site.path.add_point(point)
	_sites.append(site)
	return site


func remove_site(portal: Node3D) -> void:
	for site: Site in _sites.duplicate():
		if site.portal == portal:
			_forget(site)


## A luz desta porta acendeu: se a equipe está nela, a festa começa. Pode chegar antes
## ou depois de ela notar que o jogo ficou pronto.
func celebrate(portal: Node3D) -> void:
	for site: Site in _sites:
		if site.portal == portal:
			site.light_on = true
			_look_in = 0.0


## 0 = dia, 1 = noite.
func set_night(night: float) -> void:
	_night = clampf(night, 0.0, 1.0)


func get_mode() -> Mode:
	return _mode


## A porta em que o trio está (null = nenhuma).
func get_portal() -> Node3D:
	return _site.portal if _site != null else null


## Adianta a equipe. O _process chama; os testes também.
func advance(delta: float) -> void:
	_catch_up = maxf(_catch_up - delta, 0.0)
	_forget_lost_doors()
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = LOOK_INTERVAL
		_look()
	if _mode != Mode.AWAY:
		_play(delta)
	for site: Site in _sites:
		if site.kit != null:
			_advance_kit(site, delta)


# --- A olhada ----------------------------------------------------------------

func _look() -> void:
	var viewer := _viewer()
	for site: Site in _sites:
		if site != _site or not _party_due or InstallWatch.state_of(site.app_id) != InstallWatch.State.READY:
			site.app_id = site.next_id
		var state := _state_of(site)
		if _catch_up > 0.0 and state != site.state:
			_unwatch(site)  # mudou enquanto o hub dormia
		site.state = state
		if state != InstallWatch.State.READY:
			site.light_on = false
		site.near = _is_in_reach(viewer, site.frame().origin, site.watched)
	if _mode != Mode.AWAY and not _is_trio_seen(viewer):
		_vanish()
	for site: Site in _sites:
		_check_kit(site)
	if _mode == Mode.AWAY:
		var next := _next_site()
		if next != null and next.near:
			if next.watched:
				_set_out(next)
			else:
				_settle(next)
	else:
		_decide()
	for site: Site in _sites:
		site.watched = site.near


## Como está o jogo desta porta. O portal responde se dá para jogar; o InstallWatch, o
## resto (na fila, baixando e pausado são um estado só para o portal).
static func _state_of(site: Site) -> InstallWatch.State:
	if site.portal is GamePortal and (site.portal as GamePortal).get_state() == GamePortal.State.READY:
		return InstallWatch.State.READY
	return InstallWatch.state_of(site.game())


## Que porta precisa do trio: a que está baixando; senão a pausada; senão a da fila,
## para deixar a escada e a caixa; senão a que ficou com a escada sem precisar mais.
## No empate, eles ficam onde estão.
func _next_site() -> Site:
	var best: Site = null
	var best_rank := 0
	for site: Site in _sites:
		var rank := _rank(site) * 2 + (1 if site == _site else 0)
		if rank > maxi(best_rank, 1):
			best = site
			best_rank = rank
	return best


func _rank(site: Site) -> int:
	match site.state:
		InstallWatch.State.DOWNLOADING:
			return 4
		InstallWatch.State.PAUSED:
			return 3
		InstallWatch.State.QUEUED:
			return 2 if site.near and (site.kit == null or site.kit.ladder_held or site.kit.box_held) else 0
	return 1 if site.near and site.kit != null and not site.kit.is_going else 0


## A escada e a caixa de uma porta em que o trio NÃO está. Com alguém olhando, quem as
## traz e leva é o trio, se estiver livre.
func _check_kit(site: Site) -> void:
	if site == _site:
		return
	var wanted: bool = site.near and site.state in BUSY
	if site.kit != null and site.kit.is_going and (wanted or site.kit.is_gone() or not site.watched):
		_drop_kit(site)
	if wanted and site.kit == null:
		if not site.watched or _next_site() != site:
			site.kit = _new_kit(false, site.watched)
	elif not wanted and site.kit != null and not site.kit.is_going:
		if not site.near or not site.watched:
			_drop_kit(site)
		elif _next_site() != site:
			site.kit.is_going = true


## Com alguém olhando: o que o trio faz agora, a partir do estado da porta.
func _decide() -> void:
	var busy: bool = _site.state in BUSY
	var is_ready := _site.state == InstallWatch.State.READY
	if busy:
		_party_due = true
	elif not is_ready:
		_party_due = false
	if _mode == Mode.WAITING_LIGHT or _mode == Mode.PARTY:
		if not is_ready:
			_enter(Mode.PACKING)
		elif _mode == Mode.WAITING_LIGHT and (_site.light_on
				or _mode_time >= (LIGHT_PATIENCE if _site.house_leads else BREATH_SECONDS)):
			_start_party()
		elif _mode == Mode.PARTY and _mode_time >= PARTY_SECONDS:
			_party_over = true
			_party_due = false
			_enter(Mode.PACKING)
		return
	var stays := busy and _next_site() == _site
	match _mode:
		Mode.ON_DUTY:
			if is_ready and _party_due:
				_hold_breath()
			elif not busy:
				_enter(Mode.PACKING)
				_pack()
			elif not stays:
				_leave()
			else:
				_work()
		Mode.PACKING:
			if stays:
				_enter(Mode.ON_DUTY)
				_work()
			else:
				_pack()
		Mode.LEAVING:
			if stays:
				_enter(Mode.ON_DUTY)
				_work()
			elif _robots.all(func(robot: CrewRobot) -> bool: return robot.is_gone()):
				_vanish()


# --- As cenas ----------------------------------------------------------------

func _enter(mode: Mode) -> void:
	_mode = mode
	_mode_time = 0.0
	_mishap = Mishap.NONE


## Saem do começo do caminho, em fila. Levam a escada e a caixa se a porta não as tem.
func _set_out(site: Site) -> void:
	_bring_robots(site)
	if site.kit == null:
		site.kit = _new_kit(true, false)
	for i: int in _robots.size():
		_robots[i].fill = 0.0
		_robots[i].bury(FILE[i])
		_was_buried[i] = true
	_swung = false
	_enter(Mode.ON_DUTY)
	_decide()


## Já estavam aqui quando alguém passou a olhar: cada um no seu lugar, fazendo o seu.
func _settle(site: Site) -> void:
	_bring_robots(site)
	_party_due = true
	_swung = true
	_enter(Mode.ON_DUTY)
	_work()
	for i: int in _robots.size():
		_robots[i].fill = _progress()
		_robots[i].snap()
		_was_buried[i] = false
	site.kit.lid_open = site.state == InstallWatch.State.DOWNLOADING


## O trabalho na porta, conforme o estado. Pode ser chamada quantas vezes for.
func _work() -> void:
	var kit := _site.kit
	var state := _site.state
	_bulb.set_bulb_visible(true)
	if state == InstallWatch.State.PAUSED:
		kit.close_lid()
		_mishap = Mishap.NONE
		if kit.is_ladder_ready() and kit.is_box_ready():
			for i: int in _robots.size():
				_robots[i].lean_side = _site.seat_lean(i)
				_robots[i].set_post(_site.seat(i), _site.yaw(0.0, 1.0), CrewRobot.Act.NAP)
			return
	_put_down()
	var gap := 0.27 if _mishap == Mishap.BUMP and not _mishap_hit else 0.6
	_bulb.set_post(_site.at(_site.bulb_x(gap), _site.foot_z() + 0.22),
			_site.yaw(_site.lamp.x - _site.bulb_x(gap), -0.15), CrewRobot.Act.HOLD_BULB)
	if state != InstallWatch.State.DOWNLOADING:
		return
	if kit.is_ladder_ready():
		_climber.set_post(_ladder_post(), _site.yaw(0.0, -1.0), CrewRobot.Act.FIX, _site.rung())
	if kit.is_box_ready():
		_boxer.set_post(_site.box_post(), _site.box_yaw(), CrewRobot.Act.RUMMAGE)
		if _mishap != Mishap.LID:
			kit.open_lid()


## O da escada e o da caixa vão ao lugar delas e, chegando, as põem no chão.
func _put_down() -> void:
	var kit := _site.kit
	_climber.set_post(_ladder_post(), _site.yaw(0.0, -1.0),
			CrewRobot.Act.CARRY_LADDER if kit.ladder_held else CrewRobot.Act.STAND)
	_boxer.set_post(_site.box_post(), _site.box_yaw(),
			CrewRobot.Act.CARRY_BOX if kit.box_held else CrewRobot.Act.STAND)
	if kit.ladder_held and _climber.is_settled():
		kit.hold_ladder(false)
		_sound(LADDER_SOUND, _climber.global_position, -4.0, 0.9)
	if kit.box_held and _boxer.is_settled():
		kit.hold_box(false)
		_sound(BOX_SOUND, _boxer.global_position, -8.0, 0.9)


## Pronto! Todos param e olham o lampião; o da escada dá a última volta na lâmpada.
func _hold_breath() -> void:
	_enter(Mode.WAITING_LIGHT)
	var lamp := _site.frame() * _site.lamp
	for robot: CrewRobot in _robots:
		robot.fill = 1.0
		if robot.on_path:
			robot.hold(CrewRobot.Act.CARRY_LADDER if robot == _climber else CrewRobot.Act.WAIT)
		elif robot.climbed <= 0.0:
			var way := lamp - robot.global_position
			robot.set_post(robot.global_position, atan2(way.x, way.z), CrewRobot.Act.WAIT)


## A luz acendeu. Quem está no chão pula na hora; o da escada escorrega e vem.
func _start_party() -> void:
	_enter(Mode.PARTY)
	_tossed = false
	_bulb.set_bulb_visible(false)  # ela ficou no lampião
	var lamp := _site.frame() * _site.lamp
	_play_voice(_party_voice, PARTY_SOUND, lamp, 0.0, 1.0)
	if not _is_low:
		_sparks.global_position = lamp
		_sparks.restart()
	for i: int in _robots.size():
		_hops[i] = 0.14 * i
		if not _robots[i].on_path:
			# De frente para a rua, um de cada lado e um no meio, sem tapar a porta.
			var x: float = [_site.lamp_side() * 0.85, 0.0, -_site.lamp_side() * 0.85][i]
			_robots[i].set_post(_site.at(x, 1.35), _site.yaw(0.0, 1.0), CrewRobot.Act.STAND, 0.0, CrewRobot.RUN_SPEED)


## Cada um pega o que trouxe. Com tudo nos braços, vão embora.
func _pack() -> void:
	var kit := _site.kit
	if kit == null or kit.is_packed():
		_leave()
		return
	kit.close_lid()
	var calm := CrewRobot.Act.STAND if _party_over else CrewRobot.Act.SAD
	_climber.set_post(_ladder_post(), _site.yaw(0.0, -1.0), CrewRobot.Act.CARRY_LADDER if kit.ladder_held else calm)
	_boxer.set_post(_site.box_post(), _site.box_yaw(), CrewRobot.Act.CARRY_BOX if kit.box_held else calm)
	_bulb.set_post(_site.at(_site.bulb_x(0.75), 1.1), _site.yaw(0.0, -1.0), calm)  # fora do caminho dos outros
	if not kit.ladder_held and _climber.is_settled():
		kit.hold_ladder(true)
		_sound(LADDER_SOUND, _climber.global_position, -8.0, 1.15)
	if not kit.box_held and _boxer.is_settled():
		kit.hold_box(true)
		_sound(BOX_SOUND, _boxer.global_position, -10.0, 1.1)


## Voltam pelo caminho. Depois da festa, com o passo leve; no cancelamento, devagar; com
## outra porta esperando, correndo.
func _leave() -> void:
	_enter(Mode.LEAVING)
	var next := _next_site()
	var pace := CrewRobot.RUN_SPEED if next != null and next != _site else (1.15 if _party_over else 0.85)
	var act := CrewRobot.Act.STAND if _party_over or _site.state in BUSY else CrewRobot.Act.SAD
	var kit := _site.kit
	for robot: CrewRobot in _robots:
		robot.go_home(pace, act)
	if kit != null:
		kit.close_lid()
	if kit != null and kit.ladder_held:
		_climber.go_home(pace, CrewRobot.Act.CARRY_LADDER)
	if kit != null and kit.box_held:
		_boxer.go_home(pace, CrewRobot.Act.CARRY_BOX)
	_file = _robots.duplicate()
	_file.sort_custom(func(a: CrewRobot, b: CrewRobot) -> bool: return _way_out(a) < _way_out(b))


## Quanto falta para ele sair (m). Na porta, vale a ordem da vinda: a escada na frente.
func _way_out(robot: CrewRobot) -> float:
	return robot.along if robot.on_path else 10000.0 + robot.role


## Cada um espera o da frente abrir espaço.
func _keep_file() -> void:
	for i: int in range(1, _file.size()):
		var ahead := _file[i - 1]
		var has_ladder: bool = _site.kit != null and _site.kit.ladder_held and _climber in [ahead, _file[i]]
		_file[i].wait_along = -INF if ahead.is_gone() else (INF if not ahead.on_path
				else ahead.along + (LADDER_ROOM if has_ladder else FILE_ROOM))


## Tira o trio da cena, na hora. O que está nos braços vai junto.
func _vanish() -> void:
	if _site != null and _site.kit != null:
		_site.kit.close_lid()
		if _site.kit.ladder_held or _site.kit.box_held:
			_drop_kit(_site)
	for robot: CrewRobot in _robots:
		robot.visible = false
	for label: Label3D in _snores:
		label.visible = false
	if _glow != null:
		_glow.visible = false
	_site = null
	_party_due = false
	_enter(Mode.AWAY)


# --- O movimento -------------------------------------------------------------

func _play(delta: float) -> void:
	_mode_time += delta
	_clock += delta
	var viewer := _viewer()
	if _mode == Mode.ON_DUTY:
		_play_mishap(delta)
		_play_swing()
	elif _mode == Mode.PARTY:
		_play_party()
	elif _mode == Mode.LEAVING:
		_keep_file()
	_play_gaze(viewer, delta)
	var progress := _progress()
	var people := PackedVector3Array()
	for node: Node in get_tree().get_nodes_in_group(FriendNpc.GROUP):
		var friend := node as FriendNpc
		# Quem passeia sai da frente antes; mas, encurralado, não tem para onde: também é contornado.
		if friend.get_alpha() > 0.0:
			people.append(Vector3(friend.global_position.x, PLAYER_ROOM, friend.global_position.z))
	if viewer != Vector3.INF and absf(viewer.y - _site.frame().origin.y) < 2.0:
		people.append(Vector3(viewer.x, PLAYER_ROOM, viewer.z))
	for i: int in _robots.size():
		var robot := _robots[i]
		if _mode == Mode.ON_DUTY and progress >= 0.0:
			robot.fill = progress
		robot.limit = Plane(_site.frame().basis.z, _site.at(0.0, _site.wall_z + 0.3))
		var avoid := people.duplicate()
		var here := Vector3(robot.global_position.x, PLAYER_ROOM, robot.global_position.z)
		for a: int in people.size():
			for b: int in a:
				if people[a].distance_to(people[b]) < GAP_ROOM:
					avoid.append(Geometry3D.get_closest_point_to_segment(here, people[a], people[b]))
		for other: CrewRobot in _robots:
			if other != robot and other.climbed <= 0.0 and other.buried < 1.0:
				avoid.append(Vector3(other.global_position.x, ROBOT_ROOM, other.global_position.z))
		robot.advance(delta, avoid)
		var is_buried := robot.buried > 0.5
		if is_buried != _was_buried[i]:
			_was_buried[i] = is_buried
			_puff(i)
	_play_snores()
	_glow.global_position = _bulb.global_position + Vector3(0.0, 0.45, 0.0) + _site.frame().basis.z * 0.3
	_glow.light_energy = GLOW_ENERGY * _night * _bulb.shown_fill() * (1.0 - _bulb.buried)
	_glow.visible = not _is_low and _glow.light_energy > 0.01


## A porcentagem na barriga. Sem saber quanto falta, uma luzinha no fundo, respirando.
func _progress() -> float:
	if _site.state == InstallWatch.State.READY:
		return 1.0
	if _site.state == InstallWatch.State.QUEUED:
		return 0.0
	var progress := InstallWatch.progress_of(_site.game())
	return progress if progress >= 0.0 else 0.07 + 0.03 * sin(_clock * 2.0)


## As trapalhadas do trabalho: o da lâmpada esbarra na escada, ou a tampa da caixa cai.
func _play_mishap(delta: float) -> void:
	if _site.state != InstallWatch.State.DOWNLOADING:
		return
	if _mishap == Mishap.NONE:
		if not _robots.all(func(robot: CrewRobot) -> bool: return robot.is_settled()):
			return
		_next_mishap -= delta
		if _next_mishap <= 0.0:
			_next_mishap = _rng.randf_range(MISHAP_EVERY.x, MISHAP_EVERY.y)
			_mishap = Mishap.BUMP if _last_mishap == Mishap.LID else Mishap.LID
			_last_mishap = _mishap
			_mishap_time = 0.0
			_mishap_hit = false
			_work()
		return
	_mishap_time += delta
	if not _mishap_hit and (_mishap == Mishap.LID or _mishap_time > 0.9):
		_mishap_hit = true
		_mishap_time = 0.0
		if _mishap == Mishap.BUMP:
			_site.kit.shake()
			_climber.play(CrewRobot.Gesture.WOBBLE)
			_bulb.play(CrewRobot.Gesture.FLINCH)
			_sound(BUMP_SOUND, _climber.global_position, -5.0, 1.2)
		else:
			_site.kit.slam()
			_boxer.play(CrewRobot.Gesture.FLINCH)
			_sound(LID_SOUND, _boxer.global_position, -2.0, 0.8)
	elif _mishap_hit and _mishap_time > 1.8:
		_mishap = Mishap.NONE
		_work()


## No meio da vinda, o primeiro olha para trás, a escada no ombro varre o caminho, e o
## de trás se abaixa a tempo.
func _play_swing() -> void:
	if _swung or not _climber.on_path or not _bulb.on_path or not _site.kit.ladder_held:
		return
	if _climber.along > _site.path.get_baked_length() * 0.5 and _bulb.buried <= 0.0:
		_swung = true
		_climber.play(CrewRobot.Gesture.LOOK_BACK)
		_bulb.play(CrewRobot.Gesture.DUCK)


func _play_party() -> void:
	for i: int in _robots.size():
		var robot := _robots[i]
		if _mode_time < _hops[i] or robot.is_playing() or robot.climbed > 0.0 or robot.buried > 0.0:
			continue
		if _mode_time < HOPS_UNTIL:
			_hops[i] = _mode_time + HOP_EVERY
			# Um pulo de cada, no meio da festa, é uma pirueta.
			robot.play(CrewRobot.Gesture.SPIN if _mode_time > 1.5 and _mode_time < 1.5 + HOP_EVERY
					else CrewRobot.Gesture.HOP)
		elif _hops[i] < PARTY_SECONDS:
			_hops[i] = PARTY_SECONDS
			robot.play(CrewRobot.Gesture.WAVE)
	if not _tossed and _mode_time > 1.5:
		_tossed = true
		_boxer.toss_hat()


## Para onde cada um olha: para o trabalho, e para quem chega perto.
func _play_gaze(viewer: Vector3, delta: float) -> void:
	var eyes := viewer + Vector3.UP * EYE_HEIGHT if viewer != Vector3.INF else Vector3.INF
	var distance := viewer.distance_to(_bulb.global_position) if viewer != Vector3.INF else INF
	if distance > NOTICE_FAR:
		_noticed = false
	elif distance < NOTICE_NEAR and not _noticed:
		_noticed = true
		_notice_time = NOTICE_SECONDS
		if _mode == Mode.ON_DUTY and _site.state != InstallWatch.State.PAUSED and not _bulb.is_playing():
			_bulb.play(CrewRobot.Gesture.WAVE)
	_notice_time -= delta
	var lamp := _site.frame() * _site.lamp
	var is_working: bool = _mode == Mode.ON_DUTY and _site.state == InstallWatch.State.DOWNLOADING
	for i: int in _robots.size():
		var robot := _robots[i]
		var target := Vector3.INF
		if _mode == Mode.WAITING_LIGHT:
			target = lamp
		elif _mode == Mode.PARTY:
			# Ora para a luz, ora um para o outro, e no fim para quem está olhando.
			target = eyes if _mode_time > HOPS_UNTIL and distance < NOTICE_FAR else Vector3.INF
		elif _mishap_hit and _mishap == Mishap.BUMP:
			target = (_climber if robot == _bulb else _bulb).global_position + Vector3.UP * (0.6 + (_climber.climbed if robot == _bulb else 0.0))
		elif _mishap_hit and _mishap == Mishap.LID and robot == _bulb:
			target = _boxer.global_position + Vector3.UP * 0.5
		elif _notice_time > 0.0 and _notice_time < NOTICE_SECONDS - i * 0.25:
			target = eyes  # um de cada vez
		elif robot.on_path and distance < NOTICE_NEAR:
			target = eyes
		elif is_working and robot == _climber:
			target = lamp
		elif is_working and robot == _bulb and not robot.on_path:
			target = _climber.global_position + Vector3.UP * (_climber.climbed + 0.5)
		robot.gaze = target


## Os "z" que sobem de quem cochila.
func _play_snores() -> void:
	for i: int in _snores.size():
		var label := _snores[i]
		var robot := _robots[i]
		label.visible = _mode == Mode.ON_DUTY and _site.state == InstallWatch.State.PAUSED and robot.is_settled() \
				and _site.kit.is_ladder_ready() and _site.kit.is_box_ready()
		if not label.visible:
			continue
		var t := fposmod(_clock * 0.42 + i * 0.37, 1.0)
		label.global_position = robot.global_position + Vector3(0.0, 0.72 + 0.5 * t, 0.0) \
				+ _site.frame().basis.x * (0.12 + 0.09 * sin(t * 7.0))
		label.pixel_size = lerpf(0.0018, 0.0044, t)
		label.modulate.a = sin(PI * t) * 0.9


func _advance_kit(site: Site, delta: float) -> void:
	var kit := site.kit
	kit.advance(delta,
			_climber.body.global_transform.orthonormalized() * LADDER_HOLD if kit.ladder_held else site.ladder_place(),
			_boxer.body.global_transform.orthonormalized() * BOX_HOLD if kit.box_held else site.box_place())
	# Embaixo da neve não se vê nem o que ele leva.
	kit.ladder.visible = not kit.ladder_held or _climber.buried < 1.0
	kit.box.visible = not kit.box_held or _boxer.buried < 1.0


# --- As peças ----------------------------------------------------------------

## Os robôs só nascem na primeira vez em que são precisos.
func _bring_robots(site: Site) -> void:
	_site = site
	_party_over = false
	_noticed = false
	if _robots.is_empty():
		for i: int in 3:
			_robots.append(CrewRobot.create(i as CrewRobot.Role))
			add_child(_robots[i])
			_robots[i].stepped.connect(_on_stepped.bind(i))
		_climber = _robots[CrewRobot.Role.CLIMBER]
		_bulb = _robots[CrewRobot.Role.BULB]
		_boxer = _robots[CrewRobot.Role.BOX]
		_build_effects()
		_apply_quality()
	for i: int in _robots.size():
		_robots[i].visible = true
		_robots[i].set_path(site.path, LANES[i])
	_climber.set_ladder(site.ladder_place())


func _ladder_post() -> Vector3:
	return _site.at(_site.lamp.x, _site.foot_z() + CrewRobot.LADDER_GAP + 0.05)


func _new_kit(held: bool, grows: bool) -> Kit:
	var kit := Kit.new(self, held, grows)
	_set_shadows(kit.ladder)
	_set_shadows(kit.box)
	return kit


func _drop_kit(site: Site) -> void:
	site.kit.free_nodes()
	site.kit = null


func _forget(site: Site) -> void:
	if site == _site:
		_vanish()
	if site.kit != null:
		_drop_kit(site)
	_sites.erase(site)


## A porta pode sumir do mundo a qualquer momento, sem avisar.
func _forget_lost_doors() -> void:
	for site: Site in _sites.duplicate():
		if not is_instance_valid(site.portal) or not site.portal.is_inside_tree():
			_forget(site)


## Ninguém viu o que aconteceu nesta porta: na próxima olhada, ela só fica como deve.
func _unwatch(site: Site) -> void:
	if site == _site:
		_vanish()
	site.watched = false


func _on_woke_up() -> void:
	_catch_up = CATCH_UP_SECONDS
	_look_in = 0.0
	for site: Site in _sites:
		_unwatch(site)


func _on_settings_changed(section: String, key: String) -> void:
	if section == "video" and key == "quality":
		_is_low = AppConfig.get_quality() == "leve"
		_apply_quality()


## Na Leve: sem sombra, sem neve voando, sem fagulha e sem a luz no chão. A história é
## a mesma.
func _apply_quality() -> void:
	for robot: CrewRobot in _robots:
		robot.set_shadows(not _is_low)
	for site: Site in _sites:
		if site.kit != null:
			_set_shadows(site.kit.ladder)
			_set_shadows(site.kit.box)


func _set_shadows(thing: Node3D) -> void:
	for node: Node in thing.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if _is_low \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _is_in_reach(viewer: Vector3, place: Vector3, was_near: bool) -> bool:
	var reach := (REACH_LOW if _is_low else REACH) * (REACH_SLACK if was_near else 1.0)
	return viewer != Vector3.INF and viewer.distance_squared_to(place) < reach * reach


func _is_trio_seen(viewer: Vector3) -> bool:
	return _site.near or _robots.any(func(robot: CrewRobot) -> bool:
			return _is_in_reach(viewer, robot.global_position, true))


## Os pés de quem olha: o jogador ou, sem ele, a câmera. Vector3.INF = ninguém.
func _viewer() -> Vector3:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		return player.global_position
	var camera := get_viewport().get_camera_3d()
	return camera.global_position + Vector3.DOWN * EYE_HEIGHT if camera != null else Vector3.INF


# --- Som, neve e luz ---------------------------------------------------------

func _on_stepped(landed: bool, index: int) -> void:
	var robot := _robots[index]
	if landed:
		_puff(index)
	var viewer := _viewer()
	if viewer == Vector3.INF or viewer.distance_to(robot.global_position) > STEP_REACH:
		return
	_sound(STEP_SOUNDS[_rng.randi_range(0, STEP_SOUNDS.size() - 1)], robot.global_position,
			-14.0 if landed else -24.0, _rng.randf_range(1.35, 1.6))


func _sound(stream: AudioStream, at: Vector3, volume_db: float, pitch: float) -> void:
	_play_voice(_voices[_next_voice], stream, at, volume_db, pitch)
	_next_voice = (_next_voice + 1) % (_voices.size() - 1)  # a última é a da festa


static func _play_voice(voice: AudioStreamPlayer3D, stream: AudioStream, at: Vector3, volume_db: float, pitch: float) -> void:
	voice.stream = stream
	voice.global_position = at
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	voice.play()


func _puff(index: int) -> void:
	if _is_low:
		return
	_puffs[index].global_position = _robots[index].global_position + Vector3.UP * 0.05
	_puffs[index].restart()


func _build_effects() -> void:
	for i: int in 7:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = &"Efeitos"
		voice.unit_size = 5.0
		voice.max_distance = 35.0
		add_child(voice)
		_voices.append(voice)
	_party_voice = _voices.back()
	_glow = OmniLight3D.new()
	_glow.light_color = GLOW_COLOR
	_glow.omni_range = GLOW_RANGE
	_glow.shadow_enabled = false
	_glow.visible = false
	add_child(_glow)
	for i: int in 3:
		_puffs.append(particles(18, 0.7, Color(0.93, 0.96, 1.0, 0.8), 0.11, Vector2(0.7, 1.6), 55.0, -3.5, false))
		add_child(_puffs[i])
		var label := Label3D.new()
		label.text = "z"
		label.font = HubFonts.SIGN
		label.font_size = 96
		label.outline_size = 18
		label.outline_modulate = Color(0.1, 0.14, 0.22, 0.85)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = Color(0.86, 0.93, 1.0)
		label.visible = false
		add_child(label)
		_snores.append(label)
	_sparks = particles(60, 1.5, Color(1.0, 0.72, 0.3), 0.035, Vector2(1.2, 2.8), 100.0, -2.6, true)
	add_child(_sparks)


## Um sopro de partículas que sai uma vez a cada restart().
static func particles(amount: int, seconds: float, color: Color, width: float, speed: Vector2, spread: float,
		gravity: float, glows: bool) -> GPUParticles3D:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	motion.emission_sphere_radius = 0.16
	motion.direction = Vector3.UP
	motion.spread = spread
	motion.initial_velocity_min = speed.x
	motion.initial_velocity_max = speed.y
	motion.gravity = Vector3(0.0, gravity, 0.0)
	motion.scale_min = 0.5
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	fade.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.0)])
	motion.color_ramp = fade
	var dot := GradientTexture2D.new()
	dot.width = 32
	dot.height = 32
	dot.gradient = Gradient.new()
	dot.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.0)])
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = dot
	material.albedo_color = color
	if glows:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = color * 3.0
		material.albedo_color.a = 1.0
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * width
	quad.material = material
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = seconds
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.emitting = false
	particles.process_material = motion
	particles.draw_pass_1 = quad
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(Vector3(-3.0, -2.5, -3.0), Vector3(6.0, 6.0, 6.0))
	return particles
