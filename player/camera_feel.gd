class_name CameraFeel
extends Node
## O "peso" da câmera em primeira pessoa (Fase 11.2): ela acompanha a cabeça do corpo,
## afunda ao pousar e abre o FOV correndo. Fica como filho do Player, que o alimenta
## (a cabeça, a velocidade, o chão, o pouso) e o chama a cada quadro com update().
##
## Tudo é um deslocamento PEQUENO da câmera sobre a posição de repouso (um
## vetor de poucos centímetros). Durante o foco numa tela 3D, quem manda na câmera
## é o Player (active = false): aqui nada é mexido, e o estado volta a zero. Na viagem, na
## abertura e na cama, não há cabeça a seguir (INF), e a câmera vai para o repouso.
##
## A CABEÇA (Fase 24.9, no lugar da onda feita por conta): a câmera segue só o quanto a
## cabeça balança em volta da própria média, com um teto por eixo. Ela vem da animação do
## passo: o que as pernas fazem com o quadril (a escada, a freada) não chega aqui. O olhar fica preso num ponto a
## GAZE_DISTANCE: a câmera balança, e o letreiro à frente não anda na tela.
##
## O REPOUSO vem de quem manda (Fase 20.4, set_rest): na primeira pessoa é o
## lugar da câmera dentro da cabeça; na terceira, a ponta do braço da câmera,
## que muda a cada quadro. Na terceira pessoa a câmera não segue a cabeça (o corpo
## do avatar já balança); o pouso, o FOV da corrida e o da porta continuam.
##
## A opção "Balanço da câmera" (AppConfig, seção [controls]) desliga tudo, e é aqui, num
## lugar só, que a VR vai desligar também.

## Quanto a câmera acompanha a cabeça, por eixo (o lado, a altura e a frente de quem
## olha), e o teto (m). Os números que o dono aprovou no protótipo (24.4).
const SWAY_SHARE: Vector3 = Vector3(0.6, 1.0, 0.35)
const SWAY_MAX: Vector3 = Vector3(0.018, 0.028, 0.015)
## Em quanto tempo (s) a média alcança a cabeça.
const SWAY_MEAN_TIME: float = 0.45
## Em quanto tempo (s) a câmera chega ao balanço: ao arrancar e ao frear a animação troca
## depressa, e a câmera não dá o tranco. Chegar a um lugar novo também passa por aqui.
const SWAY_SMOOTH: float = 0.04
## A distância (m) do ponto que não sai do lugar na tela. Os letreiros ficam de 10 a 40 m:
## com 5 m aqui, eles subiam e desciam 5 pixels correndo; assim, no máximo 2.
const GAZE_DISTANCE: float = 12.0
## Rapidez com que o balanço entra e sai. No ar ele sai: o pouso é só da mola abaixo.
const SWAY_FOLLOW: float = 8.0
## Quanto o FOV abre correndo (graus) e a rapidez com que acompanha.
const SPRINT_FOV_BONUS: float = 5.0
const FOV_FOLLOW: float = 8.0
## Afundada máxima ao pousar (m), quanto afunda por m/s de queda, e a "mola"
## que a devolve (quanto maior, mais rápido volta: ~0,25 s com 16).
const LAND_DIP_MAX: float = 0.05
const LAND_DIP_PER_SPEED: float = 0.01
const LAND_SPRING: float = 16.0
## A porta carregando: o FOV fecha e a câmera avança (com curva). Vale mesmo
## com o balanço desligado: é parado e pequeno.
const CHARGE_FOV: float = 6.0
const CHARGE_FORWARD: float = 0.12
## Quedas mais lentas que isso (m/s) não afundam a câmera.
const LAND_MIN_SPEED: float = 1.5

var _camera: Camera3D
var _rest: Transform3D = Transform3D.IDENTITY
## Quanto a câmera segue a cabeça nesta visão (1 = todo, na primeira pessoa; 0 = nada,
## na terceira; no meio, durante a passagem de uma para a outra).
var _view_share: float = 1.0
var _base_fov: float = 75.0
var _motion_on: bool = true
## A cabeça (veja follow_head) e a média dela; INF = não se sabe, e a média recomeça.
var _head: Vector3 = Vector3.INF
var _head_turn: float = 0.0
var _head_pitch: float = 0.0
var _mean: Vector3 = Vector3.INF
## Quanto do balanço está valendo (0 a 1), suavizado.
var _sway_weight: float = 0.0
## O balanço de agora (m), nos eixos de quem olha para a frente.
var _swing: Vector3 = Vector3.ZERO
## Mola do pouso: posição (negativa = câmera baixa) e velocidade.
var _land_offset: float = 0.0
var _land_velocity: float = 0.0
var _offset: Vector3 = Vector3.ZERO
var _sprint_fov: float = 0.0


## O Player entrega a câmera e a posição de repouso dela dentro da cabeça.
func setup(camera: Camera3D, rest: Transform3D) -> void:
	_camera = camera
	_rest = rest
	_base_fov = AppConfig.get_fov()
	camera.fov = _base_fov
	_motion_on = AppConfig.get_camera_motion()
	AppConfig.settings_changed.connect(_on_settings_changed)


## O repouso da câmera agora (no espaço do pai dela, a cabeça) e quanto ela segue a
## cabeça do corpo (0 a 1). O Player chama a cada quadro, antes do update.
func set_rest(rest: Transform3D, share: float = 1.0) -> void:
	_rest = rest
	_view_share = clampf(share, 0.0, 1.0)


## Onde a cabeça do corpo está agora (AvatarBody.get_walk_head: no espaço do quadril, em
## metros; INF = não se sabe). "turn" é quanto (rad) o quadril está virado em relação ao
## olhar, e "pitch", quanto se olha para cima. O Player chama a cada quadro.
func follow_head(head: Vector3, turn: float, pitch: float) -> void:
	_head = head
	_head_turn = turn
	_head_pitch = pitch


func get_rest() -> Transform3D:
	return _rest


## O FOV "de descanso" (parado); vem da opção do config.
func set_base_fov(fov: float) -> void:
	_base_fov = fov


func get_base_fov() -> float:
	return _base_fov


## O deslocamento atual da câmera (em relação à posição de repouso), em m.
func get_offset() -> Vector3:
	return _offset


## Avisa que o jogador pousou, caindo a "falling_speed" m/s.
func land(falling_speed: float) -> void:
	if not _motion_on or falling_speed < LAND_MIN_SPEED:
		return
	_land_offset = -clampf(falling_speed * LAND_DIP_PER_SPEED, 0.0, LAND_DIP_MAX)
	_land_velocity = 0.0


## Chamado a cada quadro pelo Player.
##   horizontal_speed : velocidade no chão (m/s);
##   on_floor, sprinting : estado do jogador;
##   active           : false durante o foco (nada é mexido).
func update(delta: float, horizontal_speed: float, on_floor: bool, sprinting: bool, active: bool) -> void:
	if _camera == null:
		return
	if not active:
		_reset_state()
		return

	var target_offset := Vector3.ZERO
	var gaze := _rest.basis
	var fov_bonus := 0.0
	if _motion_on:
		target_offset = _sway(delta, on_floor)
		if target_offset != Vector3.ZERO:
			# Só a posição se move: o giro é o mínimo para o ponto olhado não sair do lugar.
			var point := _rest.basis * Vector3(0.0, 0.0, -GAZE_DISTANCE)
			gaze = Basis.looking_at(point - target_offset, _rest.basis.y)
		# Mola crítica: a câmera afundada volta ao lugar em ~0,25 s. É a conta exata dela: a
		# de passo em passo explodia abaixo de 19 FPS, e a tela virava só céu.
		var pull := (_land_velocity + LAND_SPRING * _land_offset) * delta
		var fade := exp(-LAND_SPRING * delta)
		_land_velocity = (_land_velocity - LAND_SPRING * pull) * fade
		_land_offset = (_land_offset + pull) * fade
		target_offset.y += _land_offset
		if sprinting and on_floor and horizontal_speed > 1.0:
			fov_bonus = SPRINT_FOV_BONUS
	else:
		_land_offset = 0.0
		_land_velocity = 0.0

	_sprint_fov = lerpf(_sprint_fov, fov_bonus, 1.0 - exp(-FOV_FOLLOW * delta))

	# Porta carregando: o ScreenFade guarda o estado "uma porta carregando".
	var charge := ease(ScreenFade.door_charge.get_progress(), 1.8)
	target_offset += _rest.basis * Vector3(0.0, 0.0, -CHARGE_FORWARD * charge)
	# Sempre: o repouso pode ter mudado (o braço da terceira pessoa encolhe e
	# estica a cada quadro).
	_camera.transform = Transform3D(gaze, _rest.origin + target_offset)
	_offset = target_offset
	_camera.fov = _base_fov + _sprint_fov - CHARGE_FOV * charge


## O quanto a cabeça saiu da própria média, no espaço do pai da câmera e com o teto. A
## média mora no espaço do quadril: virar o mouse não arrasta a câmera.
func _sway(delta: float, on_floor: bool) -> Vector3:
	var off := Vector3.ZERO
	if _head.is_finite():
		if not _mean.is_finite():
			_mean = _head
		_mean = _mean.lerp(_head, 1.0 - exp(-delta / SWAY_MEAN_TIME))
		_sway_weight = lerpf(_sway_weight, 1.0 if on_floor else 0.0, 1.0 - exp(-SWAY_FOLLOW * delta))
		# A frente do corpo é o +Z, e a da câmera, o -Z.
		off = (_head - _mean).rotated(Vector3.UP, _head_turn + PI) * SWAY_SHARE
		for axis in 3:
			off[axis] = SWAY_MAX[axis] * tanh(off[axis] / SWAY_MAX[axis]) * _sway_weight
	else:
		_mean = Vector3.INF
		_sway_weight = 0.0
	_swing = _swing.lerp(off, 1.0 - exp(-delta / SWAY_SMOOTH))
	return _swing.rotated(Vector3.RIGHT, -_head_pitch) * _view_share


## Fora de ação (o foco): zera tudo sem tocar na câmera. O Player já
## devolve a câmera ao repouso quando o foco acaba.
func _reset_state() -> void:
	_reset_sway()
	_land_offset = 0.0
	_land_velocity = 0.0
	_offset = Vector3.ZERO
	_sprint_fov = 0.0


func _reset_sway() -> void:
	_mean = Vector3.INF
	_sway_weight = 0.0
	_swing = Vector3.ZERO


func _on_settings_changed(section: String, key: String) -> void:
	if section == "controls" and key == "fov":
		_base_fov = AppConfig.get_fov()
	if section == "controls" and key == "camera_motion":
		_motion_on = AppConfig.get_camera_motion()
		_reset_sway()
		if not _motion_on and _camera != null:
			# Desligou com a câmera fora do lugar: volta já, sem esperar o quadro.
			_camera.transform = _rest
			_offset = Vector3.ZERO
