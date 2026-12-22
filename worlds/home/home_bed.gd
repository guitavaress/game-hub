class_name HomeBed
extends Node3D
## A CAMA (Fase 23.12): dormir fecha o hub. Olhar e apertar E deita o jogador, os
## olhos fecham em CLOSE_SECONDS e o hub fecha pelo caminho do menu
## (HubWindow.quit_hub). Mexer-se no caminho cancela: ele volta de pé, ao lado.
##
## A origem é a do modelo: no chão, no meio do PÉ da cama, com a cabeceira no -Z.
## Quem dá o modelo e os tons é o enfeite do tema (dress), que troca com o tema;
## as medidas (colchão, travesseiro) são lidas das malhas.
##
## Como se deita:
##   - 3ª pessoa: o corpo anda até a beirada, senta e deita. A câmera é do
##     jogador: nada aqui a gira nem a leva;
##   - 1ª pessoa: uma piscada (ScreenFade). A câmera troca de lugar uma vez só,
##     com a tela toda escura, e o jogador abre os olhos já deitado.
##
## A pose do corpo é função do lugar dele na cama (_spot_at e amount_at são a ida e
## a volta da mesma conta). Por isso a visita vê o amigo deitar só com a pose de
## sempre (lugar e giro): nada novo vai pela rede.

enum State { FREE, BLINKING, WALKING, SETTLING, AWAKE, CLOSING, ASLEEP, RISING }

const PILLOW_PART: String = "pillow"
const MATTRESS_PART: String = "mattress"
## Os tempos (s): a piscada; sentar e deitar; de olhos abertos, já deitado (na 1ª
## pessoa, dá para olhar em volta); os olhos fechando; e a volta à luz.
const BLINK_SECONDS: float = 0.25
const DARK_SECONDS: float = 0.12
const SIT_SECONDS: float = 1.1
const LIE_SECONDS: float = 1.6
const AWAKE_SECONDS: Vector2 = Vector2(1.6, 0.5)  # 1ª e 3ª pessoa
const CLOSE_SECONDS: float = 3.0
const REOPEN_SECONDS: float = 0.45
## O corpo andando até a beirada (m/s) e a rapidez com que ele se vira.
const WALK_SPEED: float = 1.6
const TURN_FOLLOW: float = 9.0
## A fração do deitar em que as pernas sobem, antes de o corpo começar a girar.
const LEGS_UP: float = 0.3
## Os pés, sentado, ficam a isto (m) da lateral; quem levanta fica a isto dela
## (a cápsula do jogador tem 0,4 m de raio); a folga ao contornar um canto.
const FEET_GAP: float = 0.1
const STAND_GAP: float = 0.45
const CORNER_GAP: float = 0.3
## O olho de quem deita, acima do travesseiro (m) e para o lado dos pés.
const EYE_ABOVE_PILLOW: float = 0.2
const EYE_FORWARD: float = 0.06
## "Mexeu a visão": pixels de mouse somados (com esquecimento, por segundo) e
## quanto do analógico. Um esbarrão na mesa não acorda ninguém.
const LOOK_PIXELS: float = 40.0
const LOOK_FORGET: float = 60.0
const STICK_MOVED: float = 0.3
## Com apps abertos, o primeiro E só avisa; o aviso vale por este tempo (s).
const WARNING_SECONDS: float = 6.0
## A folga (m) para reconhecer um corpo deitado pelo lugar dele.
const SPOT_SLACK: float = 0.12
const HEADBOARD_DEPTH: float = 0.12

## Para onde os olhos se abrem na 1ª pessoa (no espaço do pai: o meio da janela).
var gaze: Vector3 = Vector3.ZERO

var _state: State = State.FREE
var _player: Node3D
var _time: float = 0.0
var _third: bool = false
## O lado da cama (+1 ou -1 no X dela), o corpo (no espaço da cama) e o caminho.
var _side: float = 1.0
var _body_spot: Vector3 = Vector3.ZERO
var _body_yaw: float = 0.0
var _path: Array[Vector3] = []
var _amount: float = 0.0
var _lids: Eyelids
var _look_travel: float = 0.0
## A tecla de andar precisa ser solta uma vez antes de valer como "mexeu".
var _still: bool = false
var _warned_until: int = 0
## As peças do modelo de agora e o tamanho dele, o colchão e os travesseiros.
var _pieces: Array[Node] = []
var _bounds: AABB
var _mattress: AABB
var _pillows: AABB


func _ready() -> void:
	_lids = Eyelids.new()
	_lids.name = "Eyelids"
	add_child(_lids)


## Veste a cama: o modelo "file" (assets/models/home/), com um material por malha.
## Trocar de tema chama de novo. As caixas de colisão saem das medidas.
func dress(file: String, materials: Dictionary[String, Material]) -> void:
	for piece in _pieces:
		remove_child(piece)
		piece.queue_free()
	_pieces.clear()
	_bounds = AABB()
	for part in materials:
		var mesh := HomeModels.place(self, file, part, materials[part])
		if mesh == null:
			continue
		_pieces.append(mesh)
		_bounds = mesh.get_aabb() if _bounds.size == Vector3.ZERO else _bounds.merge(mesh.get_aabb())
	_mattress = HomeModels.mesh(file, MATTRESS_PART).get_aabb()
	_pillows = HomeModels.mesh(file, PILLOW_PART).get_aabb()
	# O colchão (dá para andar em volta e subir) e a cabeceira.
	_add_solid(Vector3(_bounds.size.x, _mattress.end.y, _bounds.size.z), _bounds.position.z)
	_add_solid(Vector3(_bounds.size.x, _bounds.size.y, HEADBOARD_DEPTH), _bounds.position.z)


func _add_solid(size: Vector3, from_z: float) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(_bounds.get_center().x, size.y / 2.0, from_z + size.z / 2.0)
	body.add_child(shape)
	add_child(body)
	_pieces.append(body)


## O tamanho da cama, no espaço dela.
func get_bounds() -> AABB:
	return _bounds


func get_state() -> State:
	return _state


func get_lids() -> Eyelids:
	return _lids


# --- O cartão e o E ---------------------------------------------------------------

func get_look_info() -> Dictionary:
	if _is_warned():
		var count := AppSessions.window_count()
		return {"title": "Cama", "detail": "%d apps abertos vão fechar" % count if count > 1 else "1 app aberto vai fechar",
			"action": "{interact} de novo para dormir"}
	return {"title": "Cama", "detail": "Dormir fecha o hub", "action": "{interact} para dormir"}


## E olhando para a cama (o jogador já confere se pode interagir). Com apps
## abertos, o primeiro só avisa, como o "Sair do hub" do menu.
func interact(player: Node) -> void:
	if _state != State.FREE or not player.has_method("start_rest"):
		return
	if AppSessions.window_count() > 0 and not _is_warned():
		_warned_until = Time.get_ticks_msec() + int(WARNING_SECONDS * 1000.0)
		return
	_warned_until = 0
	if not player.start_rest(self):
		return
	_player = player as Node3D
	_third = player.is_third_person()
	_still = false
	_look_travel = 0.0
	_amount = 0.0
	var body: Node3D = player.get_avatar().get_full_body()
	_body_spot = to_local(body.global_position)
	var forward := global_basis.inverse() * body.global_basis.z
	_body_yaw = atan2(forward.x, forward.z)
	_side = 1.0 if _body_spot.x >= 0.0 else -1.0
	if _third:
		_path = _path_to_edge(_body_spot)
		_enter(State.WALKING)
	else:
		ScreenFade.fade_out(BLINK_SECONDS)
		_enter(State.BLINKING)


func _is_warned() -> bool:
	return Time.get_ticks_msec() < _warned_until and AppSessions.window_count() > 0


# --- O lugar do corpo na cama -------------------------------------------------------

func _half_width() -> float:
	return _bounds.size.x / 2.0


## A distância do meio da cama: em pé na beirada, sentado e deitado.
func _edge_x() -> float:
	return _half_width() + FEET_GAP


func _pillow_x() -> float:
	return _pillows.end.x / 2.0


func _hips_z() -> float:
	return _pillows.get_center().z + AvatarRest.HIPS_TO_HEAD


## Onde fica a origem do corpo (no espaço da cama) e o giro dele, para um
## "amount" (AvatarRest: 0 em pé, 1 sentado de costas para a cama, 2 deitado).
func _spot_at(amount: float) -> Transform3D:
	var sit := clampf(amount, 0.0, 1.0)
	var lie := clampf(amount - 1.0, 0.0, 1.0)
	var x := lerpf(_edge_x() - AvatarRest.SIT_BACK * sit, _pillow_x(), lie)
	var yaw := _side * PI / 2.0 * (1.0 - smoothstep(LEGS_UP, 1.0, lie))
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(_side * x, 0.0, _hips_z()))


## A volta da conta: o quanto deitou um corpo que está em "point" (no mundo).
## Fora do caminho da beirada ao travesseiro, 0 (em pé). É o que veste a pose de
## deitar nas visitas (HomeVisit).
func amount_at(point: Vector3) -> float:
	var spot := to_local(point)
	if absf(spot.z - _hips_z()) > SPOT_SLACK or absf(spot.y) > SPOT_SLACK:
		return 0.0
	var x := absf(spot.x)
	var seat := _edge_x() - AvatarRest.SIT_BACK
	if x < _pillow_x() - SPOT_SLACK or x >= _edge_x():
		return 0.0
	if x > seat:
		return (_edge_x() - x) / AvatarRest.SIT_BACK
	return minf(1.0 + (seat - x) / (seat - _pillow_x()), 2.0)


## O tampo do colchão, acima do chão (m).
func get_mattress_top() -> float:
	return _mattress.end.y


## O caminho a pé até a beirada, sem atravessar a cama: quem está no pé ou atrás
## da cabeceira contorna o canto.
func _path_to_edge(from: Vector3) -> Array[Vector3]:
	var path: Array[Vector3] = []
	if absf(from.x) < _edge_x() and (from.z > _bounds.end.z or from.z < _bounds.position.z):
		var corner_z := _bounds.end.z + CORNER_GAP if from.z > _bounds.end.z else _bounds.position.z - CORNER_GAP
		path.append(Vector3(_side * (_edge_x() + CORNER_GAP), 0.0, corner_z))
	path.append(_spot_at(0.0).origin)
	return path


## O ponto do olho no travesseiro (no mundo): a câmera da 1ª pessoa.
func get_pillow_eye() -> Vector3:
	return to_global(Vector3(_side * _pillow_x(), _pillows.end.y + EYE_ABOVE_PILLOW,
			_pillows.get_center().z + EYE_FORWARD))


## De pé, ao lado da cama (no mundo).
func get_stand_point() -> Vector3:
	return to_global(Vector3(_side * (_half_width() + STAND_GAP), 0.05, _hips_z()))


# --- O tempo --------------------------------------------------------------------------

func _enter(state: State) -> void:
	_state = state
	_time = 0.0


func _process(delta: float) -> void:
	if _state == State.FREE:
		return
	_time += delta
	if _state != State.RISING and _state != State.ASLEEP and _has_moved(delta):
		cancel()
	match _state:
		State.BLINKING:
			if _is_dark():
				_amount = 2.0
				var stand := get_stand_point()
				var toward := (get_parent() as Node3D).to_global(gaze) - get_pillow_eye()
				toward.y = 0.0
				_player.lie_on_pillow(Transform3D(Basis.looking_at(toward), stand))
				_player.play_cloth()
				_enter(State.SETTLING)
		State.WALKING:
			_walk(delta)
		State.SETTLING:
			_settle(delta)
		State.AWAKE:
			if _time >= (AWAKE_SECONDS.y if _third else AWAKE_SECONDS.x):
				_look_travel = 0.0
				_enter(State.CLOSING)
		State.CLOSING:
			_lids.set_closed(Eyelids.droop(_time / CLOSE_SECONDS))
			if _time >= CLOSE_SECONDS:
				_enter(State.ASLEEP)
				HubWindow.quit_hub()
		State.RISING:
			_lids.set_closed(_lids.get_closed() - delta / BLINK_SECONDS)
			if _is_dark():
				_stand_up()
				ScreenFade.fade_in(REOPEN_SECONDS)
	_place_body()


## A cortina já fechou de todo? (Se outra coisa a parou no meio, fecha já: a
## câmera nunca troca de lugar à vista.)
func _is_dark() -> bool:
	if _time > BLINK_SECONDS * 3.0:
		ScreenFade.set_amount(1.0)
	return ScreenFade.get_amount() >= 1.0


func _walk(delta: float) -> void:
	var to := _path[0] - _body_spot
	var step := WALK_SPEED * delta
	if to.length() > step:
		_body_spot += to.normalized() * step
		_body_yaw = lerp_angle(_body_yaw, atan2(to.x, to.z), 1.0 - exp(-TURN_FOLLOW * delta))
		return
	_body_spot = _path.pop_front()
	if _path.is_empty():
		_enter(State.SETTLING)


## 1ª pessoa: já deitado, a tela clareia. 3ª: senta (virando de costas para a
## cama) e deita.
func _settle(delta: float) -> void:
	if not _third:
		if _time >= DARK_SECONDS:
			ScreenFade.fade_in(REOPEN_SECONDS)
			_enter(State.AWAKE)
		return
	var before := _amount
	if _time < SIT_SECONDS:
		_amount = smoothstep(0.0, SIT_SECONDS, _time)
	else:
		_amount = 1.0 + smoothstep(0.0, LIE_SECONDS, _time - SIT_SECONDS)
	if (before < 0.7 and _amount >= 0.7) or (before < 1.4 and _amount >= 1.4):
		_player.play_cloth()
	var spot := _spot_at(_amount)
	_body_spot = spot.origin
	var yaw := spot.basis.get_euler().y
	_body_yaw = lerp_angle(_body_yaw, yaw, 1.0 - exp(-TURN_FOLLOW * delta)) if _amount < 1.0 else yaw
	if _amount >= 2.0:
		_enter(State.AWAKE)


## Põe o corpo no lugar dele, no mundo, a cada quadro: se a casa muda de
## endereço, ele vai junto.
func _place_body() -> void:
	if _state == State.FREE or _state == State.BLINKING:
		return
	var spot := _spot_at(2.0) if _amount >= 2.0 else Transform3D(Basis(Vector3.UP, _body_yaw), _body_spot)
	_player.get_avatar().hold_rest(global_transform.orthonormalized() * spot, _amount,
			WALK_SPEED if _state == State.WALKING else 0.0, get_mattress_top())


# --- Cancelar -------------------------------------------------------------------------

## Andar ou pular cancela sempre; olhar em volta, só com os olhos fechando.
func _has_moved(delta: float) -> bool:
	var walking := Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > STICK_MOVED \
			or Input.is_action_pressed("jump")
	if not walking:
		_still = true
	elif _still:
		return true
	_look_travel = maxf(_look_travel - LOOK_FORGET * delta, 0.0)
	return _state == State.CLOSING and (_look_travel > LOOK_PIXELS
			or Input.get_vector("look_left", "look_right", "look_up", "look_down").length() > STICK_MOVED)


func _input(event: InputEvent) -> void:
	if _state == State.FREE:
		return
	if event is InputEventMouseMotion:
		_look_travel += (event as InputEventMouseMotion).screen_relative.length()
	elif event.is_action_pressed("release_mouse") or event.is_action_pressed("ui_cancel"):
		# O Esc é da cama enquanto ela tem o jogador: o menu não abre junto.
		get_viewport().set_input_as_handled()
		cancel()


## Quem trocou de janela não está dormindo: o hub não fecha pelas costas dele.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel()


## Acorda: os olhos abrem, a tela pisca, e no escuro o jogador volta a ficar de pé
## ao lado da cama.
func cancel() -> void:
	if _state == State.FREE or _state == State.RISING or _state == State.ASLEEP:
		return
	ScreenFade.fade_out(BLINK_SECONDS)
	_enter(State.RISING)


## Tira o jogador da cama já (um jogo abriu, uma viagem começou). Se a câmera
## está no travesseiro, a tela fica escura antes de ela trocar de lugar.
func cancel_now() -> void:
	if _state == State.FREE:
		return
	var in_light := not _third and ScreenFade.get_amount() < 1.0
	if in_light:
		ScreenFade.set_amount(1.0)
	_stand_up()
	if in_light:
		ScreenFade.fade_in(REOPEN_SECONDS)


func _stand_up() -> void:
	_lids.set_closed(0.0)
	_enter(State.FREE)
	_amount = 0.0
	_player.end_rest(get_stand_point())
	_player = null
