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
##   - o Player: animate() a cada quadro, set_indoors() ao entrar e sair, e
##     set_hidden() no foco numa tela, na viagem e na abertura (o corpo de
##     primeira pessoa some; a sombra fica);
##   - o espelho: get_full_body() (para ler e conferir) e, no provador,
##     hold_pose() e release_pose() (o inteiro fica parado na frente do vidro,
##     visto também pela câmera do jogador);
##   - a terceira pessoa (20.4): set_view() troca quais corpos a câmera vê, e o
##     Player gira este nó (rotation.y) para o corpo virar para onde anda; de
##     costas, o passo toca ao contrário (animate com backwards);
##   - a cama (Fase 23.12): hold_rest() e release_rest(). Os dois corpos ficam
##     soltos do jogador e andam, sentam e deitam juntos: na primeira pessoa
##     você vê o seu corpo deitado (o sem cabeça), e o espelho vê o inteiro.
## As cores vêm do config.cfg ([avatar]) e mudam na hora.

## Quanto (m) os corpos ficam para trás da câmera na primeira pessoa: olhando
## para baixo, a câmera fica na frente do pescoço, e não dentro dele, e vê o
## peito, os braços, as pernas e os pés.
## Fase 20.3.1: era 0,2, e andando com a cabeça um pouco inclinada (30°) a mão
## esquerda cruzava o meio da tela a cada passo. Com 0,3, olhando reto para a
## frente nada do corpo aparece, a 30° para baixo a mão fica no terço de baixo
## (medido: topo da mão em 66% da altura andando, 61% correndo) e olhando para
## baixo o corpo continua lá.
const FIRST_PERSON_BACK: float = 0.3
## Onde cada pé toca o chão no ciclo de cada animação (fração de 0 a 1), medido na
## sola e guardado na tabela dos movimentos (AvatarClips, Fase 24.5). O som dos
## passos da terceira pessoa sai nesses pontos (take_step).
static var STEP_CONTACTS: Dictionary[String, Array] = {
	AvatarBody.WALK_ANIMATION: AvatarClips.contacts(AvatarClips.WALK),
	AvatarBody.RUN_ANIMATION: AvatarClips.contacts(AvatarClips.RUN),
}

var _first: AvatarBody
var _full: AvatarBody
var _view: String = AppConfig.VIEW_FIRST
var _indoors: bool = false
var _hidden: bool = false
var _posed: bool = false
## Na cama (hold_rest) e a velocidade com que o corpo anda até ela.
var _resting: bool = false
var _rest_speed: float = 0.0
## O passo (take_step): a animação e a fração do ciclo na última conferência.
var _step_animation: String = ""
var _step_phase: float = 0.0


func _ready() -> void:
	var spec := AvatarSpec.from_dict(AppConfig.get_avatar())
	_first = _make_body("FirstPersonBody", spec)
	_first.set_head_hidden(true)
	_full = _make_body("FullBody", spec)
	AppConfig.settings_changed.connect(_on_settings_changed)
	_apply()


## Anda, corre ou pula pela velocidade do jogador (AvatarBody.animate). No
## provador, o inteiro fica parado. "backwards" (terceira pessoa, andando para
## trás com o corpo virado para a frente): o passo toca de trás para a frente,
## para o pé não deslizar (o modelo não tem animação de andar de ré).
func animate(horizontal_speed: float, on_floor: bool, backwards: bool = false) -> void:
	if _resting:
		_first.animate(_rest_speed, true)
		_full.animate(_rest_speed, true)
		return
	_first.animate(horizontal_speed, on_floor)
	_reverse_step(_first, backwards)
	if _posed:
		_full.animate(0.0, true)
	else:
		_full.animate(horizontal_speed, on_floor)
		_reverse_step(_full, backwards)


## Andando ou correndo para trás: a mesma animação, com a cadência negativa.
func _reverse_step(body: AvatarBody, backwards: bool) -> void:
	var animation := body.get_animation_player()
	if not backwards or animation == null:
		return
	if animation.current_animation in [AvatarBody.WALK_ANIMATION, AvatarBody.RUN_ANIMATION]:
		animation.speed_scale = -absf(animation.speed_scale)


## O PÉ TOCOU O CHÃO desde a última chamada? Lê a animação do corpo (Walk ou
## Run) e vê se ela passou por um dos STEP_CONTACTS, para a frente ou de ré.
## O Player chama a cada quadro de física na terceira pessoa e toca o som do
## passo quando dá true: o som cai junto com o pé.
func take_step() -> bool:
	var body := _first if _posed else _full
	var animation := body.get_animation_player()
	if animation == null or not STEP_CONTACTS.has(String(animation.current_animation)):
		_step_animation = ""
		return false
	var current := String(animation.current_animation)
	var length := animation.current_animation_length
	if length <= 0.0:
		return false
	var phase := fposmod(animation.current_animation_position / length, 1.0)
	if current != _step_animation:
		# Começou a andar (ou trocou de animação): só marca onde está.
		_step_animation = current
		_step_phase = phase
		return false
	var from := _step_phase
	var to := phase
	_step_phase = phase
	if from == to:
		return false
	if animation.speed_scale < 0.0:
		var swap := from
		from = to
		to = swap
	for contact: float in STEP_CONTACTS[current]:
		# Passou pelo ponto entre "from" (exclusivo) e "to" (inclusivo), com a volta do ciclo.
		if (from < to and contact > from and contact <= to) or (from > to and (contact > from or contact <= to)):
			return true
	return false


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
		_apply()


func get_view() -> String:
	return _view


## PROVADOR: o inteiro fica parado em "spot" (no mundo; o corpo olha para +Z),
## visto pela câmera do jogador e pelo espelho, até o release_pose().
func hold_pose(spot: Transform3D) -> void:
	_posed = true
	_full.top_level = true
	_full.global_transform = spot
	# Parado desde o primeiro quadro, sem misturar com o passo de antes.
	_full.play_idle()
	_apply()


## Fim do provador: o inteiro volta a seguir o jogador.
func release_pose() -> void:
	if not _posed:
		return
	_posed = false
	_full.top_level = false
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
		body.play_idle()
	_first.rotation = Vector3(0.0, PI, 0.0)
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
	body.play_idle()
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
	if not _resting:
		_first.position = Vector3(0.0, 0.0, FIRST_PERSON_BACK)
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
	if not _posed and not _resting:
		var back := FIRST_PERSON_BACK if _view == AppConfig.VIEW_FIRST else 0.0
		_full.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, back))


func _on_settings_changed(section: String, _key: String) -> void:
	if section == "avatar":
		var spec := AvatarSpec.from_dict(AppConfig.get_avatar())
		_first.apply_spec(spec)
		_full.apply_spec(spec)
