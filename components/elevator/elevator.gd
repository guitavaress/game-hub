class_name Elevator
extends Node3D
## O ELEVADOR (Fase 23.3): uma peça genérica, com duas cabines iguais. Ele não
## conhece a casa, a cidade nem o tema: quem usa diz onde ficam as cabines e o
## nome de cada andar.
##
## Como funciona (o jogador não aperta nada):
##   1. o jogador entra numa cabine;
##   2. ~1 s depois (DOOR_DELAY), as portas fecham sozinhas. Se ele sair antes,
##      ou voltar para a porta enquanto ela fecha, ela abre de novo;
##   3. com as portas fechadas, o jogador passa para a OUTRA cabine, com a mesma
##      pose em relação a ela (lugar, giro do corpo, olhar para cima e para
##      baixo) e a mesma velocidade. Por dentro as duas são iguais: a troca não
##      se vê. A câmera continua só do jogador (Pronto para VR): nada a gira, a
##      corta nem a leva;
##   4. a viagem dura ~4 s (TRAVEL_SECONDS), com o zumbido e o número do andar
##      subindo ou descendo no painel; na chegada, o "plim" e as portas abrem.
## O botão do painel (o E) fecha as portas na hora, sem esperar o segundo.
##
## A MÃO (Fase 24.10): quem entra andando aperta o botão do painel sem ninguém pedir, e ele
## acende. É só o gesto: os tempos são os mesmos com e sem a mão (correndo, trancado...).
##
## Uso (a torre da casa, por exemplo):
##   var elevator := Elevator.new()
##   add_child(elevator)
##   elevator.setup(Transform3D(Basis.IDENTITY, Vector3.ZERO),
##           Transform3D(Basis.IDENTITY, Vector3(0, 30, 0)), "T", "10")
##   elevator.locked_reason = "Montando a cidade… 40%"   # "" destranca
## As cabines ficam no espaço deste nó, com a convenção da ElevatorCab: a
## origem no chão, no meio, e a porta virada para +Z.

## O jogador saiu de uma cabine (as portas fecharam e ele já está na outra).
signal departed(from_index: int, to_index: int)
## A viagem acabou: o "plim" tocou e as portas da cabine "to_index" abrem.
signal arrived(to_index: int)

## Quanto tempo (s) as portas esperam o jogador entrar antes de fechar.
const DOOR_DELAY: float = 1.0
## Quanto tempo (s) dura a viagem, com as portas fechadas.
const TRAVEL_SECONDS: float = 4.0
## A mão desiste do botão neste tempo (s), e fica nele este tanto depois de tocar.
const PRESS_SECONDS: float = 0.7
const PRESS_HOLD: float = 0.1

enum State { IDLE, CLOSING, TRAVELING, OPENING }

## Texto = trancado (ex.: "Montando a cidade… 40%"); vazio = livre. Trancado,
## as portas não fecham para viajar, e o painel mostra o motivo. Destrancado
## com o jogador dentro, ele viaja (o segundo de espera conta de novo).
var locked_reason: String = "":
	set(value):
		if value == locked_reason:
			return
		locked_reason = value
		_wait = 0.0
		_refresh_displays()

var _cabs: Array[ElevatorCab] = []
var _labels: Array[String] = []
var _state: State = State.IDLE
## A cabine onde o jogador está agora (-1 = nenhuma), a que ele ENTROU (só
## ela fecha sozinha: quem chega de viagem já está dentro e não conta), e há
## quanto tempo ele está lá.
var _inside: int = -1
var _armed: int = -1
var _wait: float = 0.0
## A viagem: de onde, para onde e quanto já andou (s).
var _from: int = -1
var _to: int = -1
var _travel_time: float = 0.0
## Quem está com a mão indo ao botão, de que cabine, há quanto tempo (s), e há quanto ela o toca.
var _presser: Node3D
var _press_cab: ElevatorCab
var _press_time: float = 0.0
var _press_held: float = 0.0


## Cria as duas cabines (no espaço deste nó) e dá o nome dos andares. O número
## que passa no painel durante a viagem sai dos nomes: um nome que é número
## conta como ele ("10"), e os outros contam como 0 ("T" de térreo).
func setup(first_cab: Transform3D, second_cab: Transform3D, first_label: String = "T", second_label: String = "1") -> void:
	for cab in _cabs:
		cab.queue_free()
	_cabs.clear()
	_labels = [first_label, second_label]
	var places: Array[Transform3D] = [first_cab, second_cab]
	for i in 2:
		var cab := ElevatorCab.new()
		cab.name = "Cab%d" % i
		cab.transform = places[i]
		cab.build(_labels[i])
		add_child(cab)
		_cabs.append(cab)
	_state = State.IDLE
	_inside = -1
	_armed = -1
	_presser = null
	_refresh_displays()


func get_cab(index: int) -> ElevatorCab:
	return _cabs[index]


func is_locked() -> bool:
	return not locked_reason.is_empty()


## Viajando (as portas fechando, a viagem ou as portas abrindo na chegada)?
func is_busy() -> bool:
	return _state != State.IDLE


func is_traveling() -> bool:
	return _state == State.TRAVELING


## A cabine onde o jogador está (-1 = nenhuma).
func get_player_cab() -> int:
	return _inside


## Cancela qualquer viagem ou espera em andamento (ex.: a casa mudou de endereço
## no meio do passeio) e deixa as duas cabines paradas e abertas, sem recriar nós.
func cancel() -> void:
	if is_instance_valid(_presser):
		_presser.release_hand()
	_presser = null
	_press_cab = null
	_press_time = 0.0
	_press_held = 0.0
	_state = State.IDLE
	_inside = -1
	_armed = -1
	_wait = 0.0
	_from = -1
	_to = -1
	_travel_time = 0.0
	for cab in _cabs:
		cab.stop_hum()
		cab.open_doors_now()
	_refresh_displays()


# --- O botão do painel -----------------------------------------------------------

## O cartão do botão: trancado, o motivo; com o jogador dentro e parado, o
## que o E faz.
func get_button_info(cab: ElevatorCab) -> Dictionary:
	if is_locked():
		return {"title": "Elevador", "detail": locked_reason}
	var index := _cabs.find(cab)
	var other := _labels[1 - index] if index >= 0 else ""
	var info := {"title": "Elevador", "detail": "Para o andar %s" % other}
	if _state == State.IDLE and _inside == index:
		info["action"] = "{interact} para fechar as portas"
	return info


## E no botão: com o jogador dentro e o elevador livre, fecha as portas já.
func press_button(cab: ElevatorCab, _player: Node) -> void:
	var index := _cabs.find(cab)
	if index < 0 or is_locked() or _state != State.IDLE or _inside != index:
		return
	_start_closing(index)


# --- A viagem ----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _cabs.size() != 2:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var inside := -1
	if player != null:
		for i in 2:
			if _cabs[i].contains(player.global_position):
				inside = i
	if inside != _inside:
		# Entrou numa cabine: ela passa a contar. Saiu: nada conta.
		_armed = inside
		_wait = 0.0
		_inside = inside
	_update_press(player, delta)
	match _state:
		State.IDLE:
			if _armed >= 0 and not is_locked():
				_wait += delta
				if _wait >= DOOR_DELAY:
					_start_closing(_armed)
		State.CLOSING:
			if _inside != _from or is_locked():
				# Voltou para a porta (ou saiu), ou trancou: ela abre de novo, como
				# a de verdade.
				_cabs[_from].set_doors_open(true)
				_state = State.OPENING
			elif _cabs[_from].are_doors_closed():
				_depart(player)
		State.TRAVELING:
			_travel_time += delta
			_refresh_displays()
			if _travel_time >= TRAVEL_SECONDS:
				_arrive()
		State.OPENING:
			if _cabs.all(func(cab: ElevatorCab) -> bool: return cab.are_doors_open()):
				_state = State.IDLE
				_refresh_displays()


## A mão de quem entra vai ao botão da cabine, toca e solta.
func _update_press(player: Node3D, delta: float) -> void:
	if _presser != null:
		_press_time += delta
		if is_instance_valid(_presser) and _presser.is_hand_touching():
			_press_held += delta
			_press_cab.push_button()
		if not is_instance_valid(_presser) or not _presser.is_hand_reaching() or is_locked() \
				or _press_held >= PRESS_HOLD or _press_time >= PRESS_SECONDS:
			if is_instance_valid(_presser):
				_presser.release_hand()
			_presser = null
		return
	if player == null or _state != State.IDLE or _inside >= 0 or is_locked() or not player.has_method("reach_for"):
		return
	for cab in _cabs:
		if cab.is_entering(player as CharacterBody3D) and player.reach_for(cab.get_press_point()):
			_presser = player
			_press_cab = cab
			_press_time = 0.0
			_press_held = 0.0


func _start_closing(index: int) -> void:
	_from = index
	_to = 1 - index
	_armed = -1
	_wait = 0.0
	_state = State.CLOSING
	_cabs[index].set_doors_open(false)


## As portas fecharam: a outra cabine fecha as dela na hora (ninguém vê) e o
## jogador passa para lá, com a mesma pose. A viagem começa.
func _depart(player: Node3D) -> void:
	_cabs[_to].close_doors_now()
	if player != null:
		carry(player, _cabs[_from], _cabs[_to])
	# Quem chega de viagem já está dentro: a cabine não fecha de novo sozinha.
	_inside = _to
	_armed = -1
	_travel_time = 0.0
	_state = State.TRAVELING
	_cabs[_to].play_hum()
	_refresh_displays()
	departed.emit(_from, _to)


func _arrive() -> void:
	_state = State.OPENING
	_cabs[_to].play_chime()
	# As duas abrem: a de destino para o jogador sair, e a de partida fica
	# pronta para a volta.
	for cab in _cabs:
		cab.set_doors_open(true)
	_refresh_displays()
	arrived.emit(_to)


## LEVA UM CORPO de um lugar para outro mantendo a pose em relação a eles: o
## ponto, o giro do corpo, o olhar para cima e para baixo (a "cabeça") e a
## velocidade. Para o jogador, usa o teleport_to dele (que leva junto o braço
## da 3ª pessoa e a câmera, sem tranco, como na viagem rápida) e devolve o
## olhar e a velocidade, que o teleport_to zera.
static func carry(body: Node3D, from: Node3D, to: Node3D) -> void:
	var from_place := from.global_transform.orthonormalized()
	var to_place := to.global_transform.orthonormalized()
	var target := to_place * from_place.affine_inverse() * body.global_transform
	var turn := to_place.basis * from_place.basis.inverse()
	var head := body.get_node_or_null("Head") as Node3D
	var pitch := head.rotation.x if head != null else 0.0
	var character := body as CharacterBody3D
	var velocity := character.velocity if character != null else Vector3.ZERO
	if body.has_method("teleport_to"):
		body.teleport_to(target)
	else:
		body.global_transform = target
	if head != null:
		head.rotation.x = pitch
	if character != null:
		character.velocity = turn * velocity


# --- O painel ----------------------------------------------------------------

## O número do andar de um nome ("10" = 10; "T" = 0).
static func _floor_number(label: String) -> int:
	return label.to_int() if label.is_valid_int() else 0


## Atualiza o painel e os mostradores das duas cabines. Parado, cada uma mostra
## o próprio andar; na viagem, as duas mostram o número passando (sai devagar,
## corre no meio e chega devagar) e a seta.
func _refresh_displays() -> void:
	if _cabs.size() != 2:
		return
	if _state == State.TRAVELING:
		var a := _floor_number(_labels[_from])
		var b := _floor_number(_labels[_to])
		var progress := smoothstep(0.0, 1.0, clampf(_travel_time / TRAVEL_SECONDS, 0.0, 1.0))
		var number := roundi(lerpf(a, b, progress))
		var text := str(number)
		if number == a and (a != b or progress < 0.5):
			text = _labels[_from]
		elif number == b:
			text = _labels[_to]
		var arrow := 0
		if b != a:
			arrow = 1 if b > a else -1
		for cab in _cabs:
			cab.show_floor(text, arrow, locked_reason)
		return
	for i in 2:
		_cabs[i].show_floor(_labels[i], ElevatorCab.ARROW_NONE, locked_reason)
