class_name PlayerAvatar
extends Node3D
## O SEU CORPO (Fase 20.3): o "rig" do jogador, filho do Player (criado por
## código). São dois corpos (AvatarBody), no mesmo lugar e andando juntos:
##   - o DE PRIMEIRA PESSOA: sem cabeça (set_head_hidden), sem sombra, numa
##     camada que só a câmera do jogador vê. É o que você vê olhando para baixo;
##   - o INTEIRO: com cabeça. É o que o espelho reflete (camada do reflexo, que a
##     câmera do jogador não vê) e o que faz a sombra. A sombra vem de uma cópia
##     "só sombra" dele (AvatarBody.set_shadow_twin_layers), numa camada que a
##     câmera do jogador vê: a Godot só faz a sombra de quem a câmera enxerga
##     (conferido na 20.3), e a cópia nunca é desenhada, só a sombra dela.
##
## Camadas (AvatarBody): fora de casa, a VIEW_LAYER (o sol do mundo acende);
## em casa, a INDOOR_VIEW_LAYER (o sol do mundo não acende, as luzes da casa
## sim). O Player avisa a troca (set_indoors).
##
## Quem usa:
##   - o Player: move() a cada quadro, set_indoors() ao entrar e sair, settle() ao
##     chegar a um lugar novo, e
##     set_hidden() no foco numa tela, na viagem e na abertura (o corpo de
##     primeira pessoa some; a sombra fica);
##   - o espelho: get_full_body() (para ler e conferir) e, no provador,
##     hold_pose() e release_pose() (o inteiro fica parado na frente do vidro,
##     visto também pela câmera do jogador);
##   - a terceira pessoa (20.4): set_view() troca quais corpos a câmera vê. Este nó
##     aponta para onde se olha, e o corpo se vira sozinho (AvatarBody.move); só no
##     jeito "livre" o Player gira este nó (rotation.y);
##   - a cama (Fase 23.12): hold_rest() e release_rest(). Os dois corpos ficam
##     soltos do jogador e andam, sentam e deitam juntos: na primeira pessoa
##     você vê o seu corpo deitado (o sem cabeça), e o espelho vê o inteiro.
## O avatar é o do autoload Avatars. Ao mudar, os dois corpos trocam no mesmo quadro (o
## AvatarModel avisa os dois juntos), e o Player põe a câmera na altura dos olhos dele.
##
## No provador, walk_in_place() mostra o jeito de andar (Fase 25.20): os corpos andam no lugar
## por uns segundos, sem som.
##
## A VOZ (Fase 25.6): com o microfone aberto, o corpo inteiro (espelho e terceira
## pessoa) mexe a boca com a sua fala. O de primeira pessoa não tem cabeça.

## Quanto (m) os corpos ficam para trás da câmera na primeira pessoa: olhando
## para baixo, a câmera fica na frente do pescoço, e não dentro dele, e vê o
## peito, os braços, as pernas e os pés.
## Fase 20.3.1: era 0,2, e andando com a cabeça um pouco inclinada (30°) a mão
## esquerda cruzava o meio da tela a cada passo. Com 0,3, olhando reto para a
## frente nada do corpo aparece, a 30° para baixo a mão fica no terço de baixo
## (medido: topo da mão em 66% da altura andando, 61% correndo) e olhando para
## baixo o corpo continua lá.
const FIRST_PERSON_BACK: float = 0.3
## E quanto a mais (m) na corrida rápida: o clipe dela joga o tronco para a frente, e
## olhando para baixo se via o pescoço aberto do corpo sem cabeça (24.6).
const SPRINT_BACK: float = 0.17
## Com a mão indo a um ponto (24.10), o corpo sai de trás da câmera: senão o braço não
## chega, nem aparece. Quanto (s) ele leva para ir e para voltar.
const COME_SECONDS: float = 0.35
const GO_BACK_SECONDS: float = 1.0
## E sentado no chão (24.11): a câmera fica de pé, e veria o pescoço aberto lá embaixo.
const SIT_BACK: float = 0.36
## O andar no lugar (walk_in_place): quantos segundos, a que velocidade (m/s, a de casa) e com que
## aceleração (m/s²).
const SHOW_SECONDS: float = 4.0
const SHOW_SPEED: float = 1.8
const SHOW_ACCELERATION: float = 7.0
var _first: AvatarBody
var _full: AvatarBody
var _view: String = AppConfig.VIEW_FIRST
## A velocidade no plano (m/s) do último move().
var _speed: float = 0.0
var _indoors: bool = false
var _hidden: bool = false
var _posed: bool = false
## Na cama (hold_rest) e a velocidade com que o corpo anda até ela.
var _resting: bool = false
var _rest_speed: float = 0.0
## O andar no lugar: quanto (s) falta e a velocidade de agora. Desde que ele começa até o fim do
## provador, os passos não têm som (o pé que se ajeita no fim também não).
var _show_left: float = 0.0
var _show_speed: float = 0.0
var _silent: bool = false
## Quanto (0 a 1) o corpo saiu de trás da câmera.
var _come: float = 0.0


func _ready() -> void:
	var spec := Avatars.get_mine()
	_first = _make_body("FirstPersonBody", spec)
	_first.set_head_hidden(true)
	_full = _make_body("FullBody", spec)
	Avatars.mine_changed.connect(_on_mine_changed)
	_apply()


func _process(_delta: float) -> void:
	_full.set_voice_level(Voice.get_mic_level())


## O movimento do jogador (a velocidade no mundo e se está no chão), a cada quadro. Os
## dois corpos recebem sempre o mesmo, até o que ninguém vê: é o que os deixa na mesma
## fase do passo. No provador os dois ficam parados; na cama, quem manda é ela.
func move(velocity: Vector3, on_floor: bool) -> void:
	_speed = Vector2(velocity.x, velocity.z).length()
	if _silent:
		_advance_show(get_process_delta_time())
	for body: AvatarBody in [_first, _full]:
		if _resting:
			body.move(Vector3(0.0, 0.0, _rest_speed), true)
		elif _posed:
			body.move(Vector3(0.0, 0.0, _show_speed), true)
		else:
			body.move(body.global_basis.inverse() * velocity, on_floor)
	var reaching := is_reaching() or get_gesture() == AvatarGestures.POINT
	_come = move_toward(_come, 1.0 if reaching else 0.0, get_process_delta_time() / (COME_SECONDS if reaching else GO_BACK_SECONDS))
	_place_bodies()


## Para onde o jogador olha (um ponto no mundo), a cada quadro, antes do move. No
## provador e na cama os corpos olham para a frente deles.
func look_at_point(point: Vector3) -> void:
	for body: AvatarBody in [_first, _full]:
		if _posed or _resting:
			body.look_ahead()
		else:
			body.look_at_point(point)


## Os dois corpos olham para a frente (o jeito "livre" da terceira pessoa).
func look_ahead() -> void:
	_first.look_ahead()
	_full.look_ahead()


## A MÃO (Fase 24.10): os dois corpos a levam juntos até o ponto. No provador e na cama,
## não. Quem decide se dá para alcançar é o Player.
func reach(target: Node3D) -> void:
	if not is_posed():
		_first.reach(target)
		_full.reach(target)


func release_hand() -> void:
	_first.release_hand()
	_full.release_hand()


func is_reaching() -> bool:
	return _full.is_reaching()


func is_touching() -> bool:
	return _full.is_touching()


## Um gesto (Fase 24.11), nos dois corpos: o segundo entra na fase do primeiro.
func play_gesture(id: int) -> void:
	if is_posed():
		return
	_full.play_gesture(id)
	_first.play_gesture(id)


func stop_gesture() -> void:
	_full.stop_gesture()
	_first.stop_gesture()


func get_gesture() -> int:
	return _full.get_gesture()


## O jogador chegou a um lugar novo: os corpos recomeçam de frente, sem transição.
func settle() -> void:
	_come = 0.0
	_first.settle()
	_full.settle()


## O PÉ TOCOU O CHÃO desde a última chamada? O Player pergunta a cada quadro de
## física e toca o som do passo: o som cai junto com o pé.
func take_step() -> bool:
	return _full.take_step() and not _silent


## Dentro ou fora de casa: troca as camadas (quem acende o corpo muda).
func set_indoors(on: bool) -> void:
	if on != _indoors:
		_indoors = on
		_apply()


func is_indoors() -> bool:
	return _indoors


## Esconde o corpo de primeira pessoa (foco numa tela, viagem, abertura: a
## câmera sai da cabeça, e veria o corpo sem cabeça por fora).
func set_hidden(on: bool) -> void:
	if on != _hidden:
		_hidden = on
		_apply()


func is_hidden() -> bool:
	return _hidden


## A visão (AppConfig.VIEW_FIRST ou VIEW_THIRD). Na terceira pessoa, a câmera
## vê o inteiro (que faz a própria sombra) e o de primeira pessoa some. Quem
## move a câmera é o Player (20.4).
func set_view(view: String) -> void:
	if view != AppConfig.VIEW_FIRST and view != AppConfig.VIEW_THIRD:
		return
	if view != _view:
		_view = view
		_stop_show()
		_apply()


func get_view() -> String:
	return _view


## PROVADOR: o inteiro fica parado em "spot" (no mundo; o corpo olha para +Z),
## visto pela câmera do jogador e pelo espelho, até o release_pose().
func hold_pose(spot: Transform3D) -> void:
	_posed = true
	_stop_show()
	_full.top_level = true
	_full.global_transform = spot
	# Parado desde o primeiro quadro, sem misturar com o passo de antes.
	settle()
	_apply()


## GIRA o corpo parado no provador (Fase 25.4), em radianos (positivo = para a direita de quem
## o vê de frente). "stepping" = ele se vira com os pés, como gente (é a chegada); sem isso,
## gira inteiro, como num prato (o mouse e o analógico).
func turn_pose(angle: float, stepping: bool = false) -> void:
	if not _posed:
		return
	_full.global_basis = Basis(Vector3.UP, angle) * _full.global_basis
	if not stepping:
		_full.settle()


## ANDA NO LUGAR por uns segundos, no provador, para mostrar o jeito de andar (Fase 25.20). Para
## sozinho; pedir de novo recomeça a contagem. Os pés vão pelo clipe: presos no chão que não anda,
## eles esticariam a perna.
func walk_in_place() -> void:
	if not _posed:
		return
	_silent = true
	_show_left = SHOW_SECONDS
	_full.set_detail(AvatarBody.Detail.SIMPLE)


func is_walking_in_place() -> bool:
	return _show_left > 0.0


func _advance_show(delta: float) -> void:
	_show_left = maxf(_show_left - delta, 0.0)
	_show_speed = move_toward(_show_speed, SHOW_SPEED if _show_left > 0.0 else 0.0, SHOW_ACCELERATION * delta)
	if _show_speed == 0.0:
		_full.set_detail(AvatarBody.Detail.AUTO)


## Para já: o provador fechou, ou a vista mudou.
func _stop_show() -> void:
	if not _silent:
		return
	_show_left = 0.0
	_show_speed = 0.0
	_silent = false
	_full.set_detail(AvatarBody.Detail.AUTO)


## Fim do provador: o inteiro volta a seguir o jogador.
func release_pose() -> void:
	if not _posed:
		return
	_posed = false
	_stop_show()
	_full.top_level = false
	settle()
	_apply()


## A SALA ANDOU (Fase 23.2.1, Home.move_to via Player.shift_by): no provador o
## corpo inteiro está solto do jogador (top_level), então não anda sozinho com
## ele. Aplica o mesmo deslocamento "motion" (no mundo), e a pose dele em
## relação à sala não muda. Sem a pose, o corpo já segue o jogador: nada a fazer.
func shift_by(motion: Transform3D) -> void:
	if not _posed and not _resting:
		return
	var loose: Array[AvatarBody] = [_full]
	if _resting:
		loose.append(_first)
	for body in loose:
		var moved := motion * body.global_transform
		body.global_transform = Transform3D(moved.basis.orthonormalized(), moved.origin)


## O corpo está solto do jogador (no provador ou na cama)?
func is_posed() -> bool:
	return _posed or _resting


## NA CAMA (Fase 23.12): os dois corpos ficam em "spot" (no mundo; o corpo olha
## para +Z), com a pose "amount" (AvatarRest: 0 em pé, 1 sentado, 2 deitado) e
## andando a "speed" m/s. A cama chama a cada quadro, até o release_rest().
func hold_rest(spot: Transform3D, amount: float, speed: float, mattress_top: float) -> void:
	_resting = true
	_rest_speed = speed
	for body: AvatarBody in [_first, _full]:
		body.top_level = true
		body.global_transform = spot
		body.set_rest(amount, mattress_top)


## Levantou da cama: os dois corpos voltam a seguir o jogador, em pé.
func release_rest() -> void:
	if not _resting:
		return
	_resting = false
	for body: AvatarBody in [_first, _full]:
		body.top_level = false
		body.set_rest(0.0)
	settle()
	_apply()


## Quão rápido (m/s) o corpo solto anda (0 = parado, no provador e deitado).
func get_pose_speed() -> float:
	return _rest_speed if _resting else 0.0


## O inteiro (com cabeça): o do espelho, da sombra e da terceira pessoa.
func get_full_body() -> AvatarBody:
	return _full


func get_first_person_body() -> AvatarBody:
	return _first


func _make_body(body_name: String, spec: AvatarSpec) -> AvatarBody:
	var body := AvatarBody.new()
	body.name = body_name
	body.spec = spec
	body.rotation.y = PI  # o corpo olha para +Z; o jogador, para -Z
	add_child(body)
	body.settle()
	return body


## O ÚNICO lugar que decide camadas, sombra, quem aparece e onde.
func _apply() -> void:
	var view_mask := AvatarBody.view_layers(_indoors)
	# O inteiro é visto pela câmera do jogador na terceira pessoa e no provador.
	# Escondido (foco, viagem, abertura), a terceira pessoa também o tira da
	# câmera, que atravessaria o próprio corpo; a sombra fica na cópia.
	var full_seen := (_view == AppConfig.VIEW_THIRD and not _hidden) or _posed
	_first.visible = _view == AppConfig.VIEW_FIRST and not _hidden and not _posed
	_first.set_render_layers(view_mask)
	_first.set_shadow_mode(AvatarBody.ShadowMode.OFF)
	if full_seen:
		# Em casa, o espelho também vê (a camada do reflexo vai junto).
		var reflection := AvatarBody.reflection_layers() if _indoors else 0
		_full.set_render_layers(view_mask | reflection)
		_full.set_shadow_mode(AvatarBody.ShadowMode.NORMAL)
		_full.set_shadow_twin_layers(0)
	else:
		_full.set_render_layers(AvatarBody.reflection_layers())
		_full.set_shadow_mode(AvatarBody.ShadowMode.OFF)
		_full.set_shadow_twin_layers(view_mask)
	_place_bodies()


## Onde os corpos presos ao jogador ficam. Na primeira pessoa eles recuam para trás do
## QUADRIL, e não da câmera: parado, olhar em volta não arrasta os pés pelo chão.
func _place_bodies() -> void:
	if _resting:
		return
	var sprint := clampf(inverse_lerp(float(AvatarClips.CLIPS[AvatarClips.RUN]["speed"]),
			float(AvatarClips.CLIPS[AvatarClips.SPRINT]["speed"]), _speed), 0.0, 1.0)
	var gestures := _first.get_gestures()
	var sat := gestures.clip_share() if gestures.shown == AvatarGestures.SIT else 0.0
	var back := Vector3(0.0, 0.0, (FIRST_PERSON_BACK + SPRINT_BACK * sprint) * (1.0 - smoothstep(0.0, 1.0, _come)) + SIT_BACK * sat)
	_first.transform = Transform3D(Basis(Vector3.UP, PI), back.rotated(Vector3.UP, _first.get_hips_turn()))
	if _posed:
		return
	if _view != AppConfig.VIEW_FIRST:
		back = Vector3.ZERO
	_full.transform = Transform3D(Basis(Vector3.UP, PI), back.rotated(Vector3.UP, _full.get_hips_turn()))


func _on_mine_changed() -> void:
	var spec := Avatars.get_mine()
	_first.apply_spec(spec)
	_full.apply_spec(spec)
