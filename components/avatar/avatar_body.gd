class_name AvatarBody
extends Node3D
## O CORPO de um avatar (Fase 13.6): carrega o modelo, deixa com a altura certa,
## em pé na origem deste nó e olhando para +Z, pinta cada parte com a cor do
## AvatarSpec e toca os movimentos da tabela (AvatarClips). É o mesmo corpo para os
## amigos (FriendNpc), as visitas (RemoteAvatar) e você (PlayerAvatar, Fase 20.3: a
## primeira pessoa e o espelho).
##
## Fase 20.1: o corpo esconde a cabeça (set_head_hidden, para a primeira pessoa) e
## escolhe como faz sombra (set_shadow_mode).
##
## Fase 24.6: o corpo ANDA COM PESO. Quem o usa chama move() a cada quadro, com a
## velocidade, e o corpo escolhe os passos, se inclina, gira parado com os pés, pula e
## afunda ao pousar (AvatarMotion e AvatarLegs, que ninguém de fora conhece). A frente
## do nó é para onde se OLHA; o quadril acompanha no tempo dele. Quem nunca chama
## move() (o amigo parado) só toca o play_idle() e não paga nada disto.
##
## Fase 24.9: o corpo OLHA (AvatarLook). look_at_point() vira a cabeça e o tronco para um
## ponto do mundo, até o limite do pescoço; look_ahead() volta para a frente. Vale para
## qualquer corpo, também o que nunca anda.
##
## Fase 24.10: a MÃO ALCANÇA (AvatarHand). reach() leva a mão mais perto a um ponto do
## mundo, is_touching() diz se ela chegou, e release_hand() a solta.
##
## Fase 24.11: o corpo faz GESTOS (AvatarGestures). play_gesture() pede um pelo número, e
## get_gesture() diz qual é o de agora. Andar, pular e deitar acabam com ele.
##
## Fase 25.5: o corpo tem ROSTO (AvatarFace): pisca sozinho, e set_voice_level() mexe a boca.
## Os dedos ficam relaxados em qualquer modelo (AvatarHand.relax).
##
## Fase 25.10: o corpo tem ACABAMENTO (AvatarFinish): o "finish" da receita veste a malha.
##
## Fase 25.14: o corpo pode ser MONTADO (AvatarBuilder). Chega pela mesma porta: a diferença é ter
## várias malhas, e as cores serem de cada corpo.
##
## Fase 25.20: o corpo tem um JEITO DE ANDAR, o "walk" da receita (AvatarClips.WALKS). Quem
## nunca anda mostra o seu na pose parada (set_still_pose).
##
## Fase 25.19: o cabelo, o rabo e a capa BALANÇAM (AvatarSway), no modelo que tem esses ossos.
##
## Fase 23.12: o corpo senta e deita (set_rest), por poses feitas por código
## (AvatarRest), sem mudar as animações.
##
## Fase 25.1: o corpo TROCA DE MODELO com o hub rodando. Quem o usa só entrega outra receita
## (apply_spec), a qualquer hora. O modelo novo carrega em segundo plano (AvatarModel), o de
## antes fica até ele chegar, e só o último pedido vale. As peças deste arquivo mudam para o
## esqueleto novo com o que sabem: o gesto, a fase do passo, a cama e a cabeça escondida
## seguem de onde estavam.
##
## Uso (antes do add_child):
##   var body := AvatarBody.new()
##   body.spec = AvatarSpec.from_dict(dados)   # null = cores padrão
##   add_child(body)                            # ajusta e pinta aqui
##   body.play_idle()

## O esqueleto e as malhas são outros (o corpo trocou de modelo): quem os guardou pergunta
## de novo. O AnimationPlayer é sempre o mesmo.
signal model_changed

const PALETTE_SHADER: Shader = preload("res://components/avatar/avatar_palette.gdshader")
const IDLE_ANIMATION: String = AvatarClips.IDLE
## A altura (m) do Clássico, do topo da cabeça até a sola. O corpo sempre teve este tamanho
## na tela: até a 24.5 o número era 1,7, porque a conta media a pose agachada do modelo.
const DEFAULT_HEIGHT: float = 1.797
## E a altura dos olhos dele, em pé e parado.
const DEFAULT_EYES: float = 1.6
## Como o corpo faz sombra: normal, nenhuma, ou só a sombra (o corpo some e a
## sombra fica; é como a sombra com cabeça aparece mesmo na primeira pessoa).
enum ShadowMode { NORMAL, OFF, SHADOWS_ONLY }

## A ORDEM DOS MODIFICADORES do esqueleto, depois do clipe: mora só aqui (cada um
## parte da pose que o anterior deixou). O "Look" é o tronco e a cabeça (24.9), e o "Hand",
## a mão que alcança (24.10). O "Sway" é o cabelo que balança (25.19): depois de tudo que o arrasta. Os pés no chão (24.8) são parte do "Legs": o quadril só sabe quanto descer depois de saber onde os pés ficam.
## Deitado ou sentado, os do meio desligam.
const MODIFIER_ORDER: Array[StringName] = [&"Rest", &"Legs", &"Look", &"Hand", &"Sway", &"HeadHider"]
## O DETALHE dos pés no chão (24.8): pela distância da câmera (o normal), sempre ou nunca.
enum Detail { AUTO, FULL, SIMPLE }
## Quanto o osso da cabeça encolhe ao esconder (não é zero, que quebra a matriz).
const HIDDEN_HEAD_SCALE: float = 0.001
## O osso encolhido ao esconder a cabeça (Fase 20.3): o pescoço, que leva a
## cabeça junto. Só com o Head, olhando para baixo, a câmera via o toco do
## pescoço e a cabeça num ponto em cima dele.
const HIDDEN_HEAD_BONE: StringName = AvatarClips.NECK
## Onde termina cada faixa do UV (v), na ordem do AvatarSpec.ZONES: abaixo de
## 0,2 é pele, até 0,36 olhos, até 0,5 cabelo, até 0,72 camiseta, e o resto calça.
const ZONE_LIMITS: Array[float] = [0.2, 0.36, 0.5, 0.72]
## Camada de desenho (1 a 20) do que só aparece no reflexo: o seu próprio corpo
## fica nela, a câmera do espelho a enxerga e a do jogador não.
const REFLECTION_LAYER: int = 19
## Camadas do seu corpo que só a câmera do jogador enxerga (Fase 20.3): a do
## espelho e as das janelas (WindowView) não. Uma para fora de casa (o sol do
## mundo acende) e outra para dentro (o sol do mundo NÃO acende, para não
## atravessar o telhado). A 18 já é das placas dos bairros (DistrictSign).
const VIEW_LAYER: int = 17
const INDOOR_VIEW_LAYER: int = 16
## Quanto (s) as mãos levam para abrir no chão e voltar: menos que a saída do gesto.
const OPEN_HANDS_SECONDS: float = 0.5

## Quanto (s) leva a troca da pose parada (set_still_pose).
const STILL_BLEND: float = 0.4
## Em quadros alternados, uma pose nunca dura mais que isto (s): abaixo de 90 FPS, todo quadro tem a sua.
const SLOWEST_TURN: float = 1.0 / 90.0

## A receita (null = o Clássico, com as cores padrão). Depois do add_child, só o apply_spec a muda.
var spec: AvatarSpec
## A altura do modelo de agora, do topo da cabeça até a sola, em metros.
var height: float = DEFAULT_HEIGHT
## E a dos olhos, em pé e parado: não muda com o passo nem com o gesto.
var eyes: float = DEFAULT_EYES
## Falso = nasce sem sombra. Para o resto, set_shadow_mode.
var cast_shadows: bool = true
## CUMPRIMENTA ANDANDO E SENTADO (Fase 27.5, o amigo): o aceno usa só o braço, por cima do passo
## ou da pose do banco, e a cabeça olha também de quem está sentado. Nos outros corpos, nada muda.
var greets_anywhere: bool = false
## A pose só muda num quadro sim, num não (Fase 27.12, os amigos mais longe): ela é quase todo o
## custo de um corpo. O lugar dele continua a mudar em todo quadro.
var poses_in_turns: bool = false
## O tempo (s) que a pose ainda não andou.
var _owed: float = 0.0
## Em qual dos dois quadros é a vez deste corpo, para não caírem todos no mesmo.
var _my_turn: int = 0
static var _last_turn: int = 0

var _shadow_mode: ShadowMode = ShadowMode.NORMAL
var _head_hidden: bool = false
var _head_modifier: HeadHider
## As poses de sentar e deitar (criado na primeira vez que o corpo deita).
var _rest_modifier: AvatarRest
## O modelo de agora e a chave do pedido (AvatarModel); são diferentes enquanto ele carrega.
var _shown: AvatarModel
var _wanted: String = ""
var _model: Node3D
var _skeleton: Skeleton3D
var _animation_player: AnimationPlayer
var _meshes: Array[MeshInstance3D] = []
## As cópias "só sombra" das malhas (set_shadow_twin_layers), criadas na
## primeira vez que alguém pede.
var _shadow_twins: Array[MeshInstance3D] = []
var _palette: ShaderMaterial
## O movimento (criado no primeiro move() ou settle()).
var _motion: AvatarMotion
var _legs: AvatarLegs
## O olhar (criado no primeiro move(), settle() ou look_at_point()).
var _look: AvatarLook
## A mão que alcança (criada no primeiro reach()).
var _hand: AvatarHand
## Quanto (0 a 1) as mãos estão abertas (25.5): só sentado no chão, com a palma no piso.
var _open_hands: float = 0.0
## O balanço (25.19): null no modelo que não tem o que balançar.
var _sway: AvatarSway
## O rosto (25.5): um filho interno, que não aparece entre os filhos do corpo.
var _face: AvatarFace
## O gesto de agora (24.11), e a pose a que volta o corpo que nunca anda.
var _gestures: AvatarGestures = AvatarGestures.new()
var _still_clip: StringName = IDLE_ANIMATION
var _detail: Detail = Detail.AUTO


## A máscara de "layers" que deixa o corpo só no reflexo.
static func reflection_layers() -> int:
	return 1 << (REFLECTION_LAYER - 1)


## A camada do seu corpo que só a câmera do jogador vê, em casa ou fora.
static func view_layers(indoors: bool) -> int:
	return 1 << ((INDOOR_VIEW_LAYER if indoors else VIEW_LAYER) - 1)


## As camadas do seu corpo que ficam "dentro de casa": o sol e a lua do mundo
## não as acendem (o mundo tira estas da luz do céu; a casa as acende).
static func indoor_layers() -> int:
	return view_layers(true) | reflection_layers()


## Todas as camadas do seu corpo: quem tira um retrato do mundo (a janela da
## casa) esconde estas.
static func player_layers() -> int:
	return view_layers(false) | indoor_layers()


## Em qual parte (índice no AvatarSpec.ZONES) cai a coordenada v do UV.
static func zone_index(v: float) -> int:
	for i in ZONE_LIMITS.size():
		if v < ZONE_LIMITS[i]:
			return i
	return ZONE_LIMITS.size()


func _ready() -> void:
	# O corpo vem sem animação: os clipes são os mesmos para todos os corpos.
	_animation_player = AnimationPlayer.new()
	_animation_player.add_animation_library(&"", AvatarClips.library())
	_palette = ShaderMaterial.new()
	_palette.shader = PALETTE_SHADER
	_palette.set_shader_parameter("zone_limits", Vector4(ZONE_LIMITS[0], ZONE_LIMITS[1],
			ZONE_LIMITS[2], ZONE_LIMITS[3]))
	_head_modifier = HeadHider.new()
	_head_modifier.active = _head_hidden
	if not cast_shadows and _shadow_mode == ShadowMode.NORMAL:
		_shadow_mode = ShadowMode.OFF
	_face = AvatarFace.new()
	_face.body = self
	add_child(_face, false, Node.INTERNAL_MODE_BACK)
	var model := AvatarModel.at_hand(AvatarModel.key_of(spec))
	_wear(model if model != null else AvatarModel.at_hand(AvatarSpec.CLASSIC))
	# O primeiro modelo ainda carrega: o Clássico só empresta o esqueleto, sem aparecer.
	_model.visible = model != null
	apply_spec(spec)
	set_process(_motion != null or _look != null or _sway != null)
	_last_turn = 1 - _last_turn
	_my_turn = _last_turn
	AvatarFinish.warm_up()
	AvatarBuilder.warm_up()
	_config().connect(&"settings_changed", _on_settings_changed)


## Voltou para a árvore com um pedido que chegou enquanto estava fora.
func _enter_tree() -> void:
	if _shown != null and _shown.key != _wanted:
		apply_spec.call_deferred(spec)


func _process(delta: float) -> void:
	# Metade dos corpos num quadro, metade no outro. Devagar demais para dobrar, a pose é a de sempre.
	if poses_in_turns and delta + _owed < SLOWEST_TURN and Engine.get_process_frames() % 2 == _my_turn:
		_owed += delta
		return
	advance(delta + _owed)
	_owed = 0.0


## Troca a RECEITA, a qualquer hora. No mesmo modelo, as cores mudam já; noutro, tudo muda
## quando ele chega (o Clássico e o que outro corpo já usa chegam na hora).
func apply_spec(new_spec: AvatarSpec) -> void:
	spec = new_spec
	if _shown == null:
		return  # antes do add_child: o _ready a usa
	if _motion != null:
		_motion.manner = _manner()  # não depende do modelo: vale já, mesmo com ele a caminho
	_wanted = AvatarModel.key_of(spec)
	AvatarModel.drop(_on_model_ready)  # o montado do pedido de antes não interessa mais
	if _shown.key == _wanted:
		_model.visible = true
		_paint()
		return
	var model := AvatarModel.at_hand(_wanted) if is_inside_tree() else null
	if model != null:
		_wear(model)
	elif is_inside_tree():
		AvatarModel.ask(_wanted, _on_model_ready)


## O modelo do último pedido ainda está carregando? (O de antes continua no lugar.)
func is_loading() -> bool:
	return _shown != null and _shown.key != _wanted


## Um modelo pedido chegou. Se já não é o último pedido, ele não interessa.
func _on_model_ready(key: String) -> void:
	if key == _wanted and key != _shown.key and is_inside_tree():
		_wear(AvatarModel.at_hand(key))


## VESTE UM MODELO: ele entra no lugar do de antes, com a mesma aparência (camadas, sombra,
## transparência), e as peças do corpo mudam para o esqueleto dele.
func _wear(model: AvatarModel) -> void:
	var old_model := _model
	var old_mesh: MeshInstance3D = _meshes[0] if not _meshes.is_empty() else null
	var old_twin: MeshInstance3D = _shadow_twins[0] if not _shadow_twins.is_empty() else null
	var old_modifiers: Array[SkeletonModifier3D] = [_head_modifier]
	if old_model != null:
		old_modifiers.assign(_skeleton.get_children().filter(func(n: Node) -> bool: return n is SkeletonModifier3D and n != _sway))
	_shown = model
	_model = model.root
	height = model.height
	eyes = model.eyes
	add_child(_model)
	_meshes = []
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(node as MeshInstance3D)
	_shadow_twins = []
	_cut_head()
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for mesh in _meshes:
		if old_mesh != null:
			mesh.transparency = old_mesh.transparency
			_swap(mesh, old_mesh.layers)
	_mark_front()
	_paint()
	_setup_face()
	AvatarHand.relax(_skeleton, _open_hands)
	_apply_shadow_mode()
	if old_twin != null:
		set_shadow_twin_layers(old_twin.layers)
		for twin in _shadow_twins:
			twin.visible = old_twin.visible
			twin.cast_shadow = old_twin.cast_shadow
	_fit()
	if old_model != null:
		_animation_player.get_parent().remove_child(_animation_player)
	_model.add_child(_animation_player)
	for modifier in old_modifiers:
		if modifier.get_parent() != null:
			modifier.get_parent().remove_child(modifier)
		_add_modifier(StringName(modifier.name) if old_model != null else &"HeadHider", modifier)
	_head_modifier.bone = _skeleton.find_bone(HIDDEN_HEAD_BONE)
	_setup_sway()
	if old_model == null:
		return
	if _motion != null:
		_motion.move_to(_model, _animation_player)
		_skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
		_legs.setup(self, _motion, _skeleton)
		_legs.stance = model.stance
	if _look != null:
		_look.setup(self, _skeleton)
	if _hand != null:
		_hand.setup(self, _skeleton)
		_hand.more_lean = model.lean
	if _rest_modifier != null:
		_rest_modifier.forget_skeleton()
		_rest_modifier.lap = model.lap
	remove_child(old_model)
	old_model.queue_free()
	# A pose já neste quadro: sem isto, o modelo apareceria um quadro com os braços em T.
	if _motion != null:
		_motion.pose_clips(0.0)
		_skeleton.advance(0.0)
	else:
		_animation_player.advance(0.0)
	model_changed.emit()


## O balanço deste modelo. O de antes some com o esqueleto dele.
func _setup_sway() -> void:
	var character := AvatarGallery.shared().find(_shown.key)
	var springs: Dictionary = _model.get_meta(AvatarSway.META, character.springs if character != null else {})
	_sway = null
	if springs.is_empty():
		return
	var sway := AvatarSway.new()
	_add_modifier(&"Sway", sway)
	if not sway.setup(self, _skeleton, springs):
		sway.free()
		return
	_sway = sway
	_sway.allowed = String(_config().call(&"get_quality")) == "alta"
	if _motion == null:
		set_process(true)  # o corpo que anda já conta o tempo dele


## O balanço deste corpo (null sem correntes), para os testes e a medida.
func get_sway() -> AvatarSway:
	return _sway


## Põe as cores da receita na paleta (só o Clássico a usa) e nos materiais do montado.
func _paint() -> void:
	var colors := spec if spec != null else AvatarSpec.new()
	_shown.paint(colors)
	for zone in AvatarSpec.ZONES:
		_palette.set_shader_parameter(zone + "_color", colors.get_color(zone))
	_apply_finish()


## O ACABAMENTO da receita (Fase 25.10, AvatarFinish), em cada superfície da malha de agora.
## Quem muda a receita, o modelo ou a malha (a sem cabeça tem outras superfícies) chama isto.
func _apply_finish() -> void:
	var finish := spec.finish if spec != null else AvatarFinish.NONE
	var simple := finish != AvatarFinish.NONE and not GraphicsQuality.cinema_light(_config().call(&"get_quality"))
	var worn: Array[Material] = []
	for mesh in _meshes:
		AvatarFinish.wear(mesh, finish, _palette if _shown.uses_palette else null, simple, _shown.painted)
		for surface in mesh.get_surface_override_material_count():
			worn.append(mesh.get_surface_override_material(surface))
	# O modelo também os guarda, para durarem mais que as malhas dele: ao apagar uma malha que é
	# a única dona do material, a Godot acusa "material is null".
	_model.set_meta(&"finish", worn)


## Pelo caminho, e não pelo nome: um teste que usa o corpo compila antes dos autoloads. E pela
## raiz: a receita também muda com o corpo fora da árvore.
func _config() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node(^"AppConfig")


## Na Leve, o acabamento é o mais simples; o balanço é só da Alta.
func _on_settings_changed(section: String, key: String) -> void:
	if section == "video" and key == "quality":
		_apply_finish()
		if _sway != null:
			_sway.allowed = String(_config().call(&"get_quality")) == "alta"


## O jeito de andar da receita.
func _manner() -> int:
	return spec.walk if spec != null else 0


## O material das cores (para o teste conferir cada parte).
func get_palette() -> ShaderMaterial:
	return _palette


func get_skeleton() -> Skeleton3D:
	return _skeleton


func get_animation_player() -> AnimationPlayer:
	return _animation_player


## A ÚNICA porta para mudar a camada de uma malha (Fase 24.1). A Godot 4.7.2
## (Forward+) tem um defeito: uma malha pareada com uma luz de máscara
## restrita que muda "layers" ainda perto dela, para uma camada que a luz não
## vê, deixa uma ligação velha. Quando a luz sai (trocar a casa refaz as luzes),
## a Godot acusa "indexing did not unpair geometries from light" e cai.
## Por isso a instância se esconde no servidor de desenho antes (isso desfaz o
## par), a camada troca, e ela volta a aparecer só se já estava visível.
## Ninguém escreve "layers" direto: o check_avatar confere.
func _swap(mesh: MeshInstance3D, layers: int) -> void:
	if mesh.layers == layers:
		return
	RenderingServer.instance_set_visible(mesh.get_instance(), false)
	mesh.layers = layers
	RenderingServer.instance_set_visible(mesh.get_instance(), mesh.is_visible_in_tree())


## Em quais camadas o corpo é desenhado (ex.: reflection_layers()).
func set_render_layers(layers: int) -> void:
	for mesh in _meshes:
		_swap(mesh, layers)


## Parado, respirando, para o corpo que nunca anda (quem anda usa o
## settle). start = de onde começar (0 a 1), para dois corpos lado a lado não
## respirarem juntos.
func play_idle(start: float = 0.0) -> void:
	_animation_player.play(IDLE_ANIMATION)
	_animation_player.seek(start * _animation_player.current_animation_length, true)


## Troca a pose parada do corpo que nunca anda, aos poucos. Num gesto, ela vale quando ele acabar.
func set_still_pose(clip: StringName) -> void:
	if _motion != null:
		return
	_still_clip = clip
	if _gestures.shown == AvatarGestures.NONE and _animation_player.current_animation != clip:
		_animation_player.play(clip, STILL_BLEND)


## A pose de quem conversa parado (Fase 27.9, uma das AvatarMotion.CHAT_POSES; vazio = nenhuma).
## Só no corpo que anda: o passo, quando há, passa por cima.
func set_chat_pose(clip: StringName) -> void:
	_make_motion()
	_motion.chat = clip


## O MOVIMENTO DE AGORA (Fase 24.6), a cada quadro: a velocidade (m/s) no espaço do
## corpo (+Z para a frente, +X para a esquerda dele, Y para cima) e se está no chão.
## Se o corpo saltou de lugar desde a última vez, a pose vai junto com ele.
func move(velocity: Vector3, on_floor: bool) -> void:
	_make_motion()
	var jumped := _motion.feed(global_transform.orthonormalized(), velocity, on_floor)
	if jumped != Transform3D.IDENTITY:
		_legs.feet.carry(jumped)
		_look.carry(AvatarMotion.yaw_of(jumped.basis))


## Recomeça a pose já, de frente e sem transição: chegou a um lugar novo.
func settle() -> void:
	_make_motion()
	_motion.settle()
	_look.forget()
	if _hand != null:
		_hand.forget()
	if _sway != null:
		_sway.restart()
	stop_gesture()
	_gestures.forget()


## OLHA PARA UM PONTO do mundo (Fase 24.9), até look_ahead() ou outro ponto. A cabeça vai
## aos poucos e para no limite do pescoço (AvatarLook.YAW_MAX). Só depois do add_child.
func look_at_point(point: Vector3) -> void:
	_make_look()
	_look.point = point
	if not _look.active:
		_look.wake()
		set_process(true)


## Volta a olhar para a frente do corpo (é como ele nasce).
func look_ahead() -> void:
	if _look != null:
		_look.point = Vector3.INF


## LEVA A MÃO MAIS PERTO até um ponto do mundo (Fase 24.10), até o release_hand(). O ponto
## pode andar, e a mão vai junto. O AvatarHand diz como ele se orienta.
func reach(target: Node3D) -> void:
	_make_hand()
	_hand.reach(target)


## A mão volta aos poucos ao balanço do passo. (Não larga a de quem aponta: ela é do gesto.)
func release_hand() -> void:
	if _hand != null:
		_hand.release()


func is_reaching() -> bool:
	return _hand != null and _hand.is_reaching()


## A mão já está no ponto?
func is_touching() -> bool:
	return _hand != null and _hand.is_touching()


## A mão deste corpo (null em quem nunca alcançou nada), para os testes.
func get_hand() -> AvatarHand:
	return _hand


## FAZ UM GESTO (Fase 24.11), pelo número da tabela. O zero, um número que não existe ou um
## gesto que não cabe agora (andando, no ar, na cama) só param o que havia. Pedir de novo o
## que já está tocando não muda nada: recomeçar daria um pulo no braço.
func play_gesture(id: int) -> void:
	if id == _gestures.id:
		return
	stop_gesture()
	if not AvatarGestures.exists(id) or not _fits(id):
		return
	var fresh := _gestures.shown == AvatarGestures.NONE
	_gestures.arm_only = greets_anywhere and id == AvatarGestures.WAVE
	_gestures.start(id, _dance_time(id))
	if AvatarGestures.is_dance(id):
		add_to_group(AvatarGestures.DANCING)
	if _motion != null:
		return
	# O corpo que nunca anda: o clipe toca no AnimationPlayer dele.
	set_process(true)
	if AvatarGestures.clip_of(id) == &"":
		return
	if fresh and _animation_player.current_animation != "":
		_still_clip = _animation_player.current_animation
	_animation_player.play(AvatarGestures.clip_of(id), (AvatarGestures.TABLE[id]["blend"] as Vector2).x)
	_animation_player.seek(_gestures.time)


## Para o gesto, que sai aos poucos.
func stop_gesture() -> void:
	if _hand != null:
		_hand.point_to(Vector3.ZERO)
	_gestures.stop()
	if is_in_group(AvatarGestures.DANCING):
		remove_from_group(AvatarGestures.DANCING)


## APONTAR: o dedo vai para onde o corpo olha (look_at_point; sem ponto, em frente), com o
## braço da mão que alcança.
func _aim_finger() -> void:
	var goal := _look.point if _look != null else Vector3.INF
	_make_hand()
	_hand.point_to(to_local(goal) - Vector3(0.0, AvatarHand.POINT_FROM, 0.0) if goal.is_finite() else Vector3.BACK)


## O número do gesto de agora (0 = nenhum).
func get_gesture() -> int:
	return _gestures.id


## Onde na volta (0 a 1) o gesto está.
func get_gesture_phase() -> float:
	return _gestures.phase()


## O estado do gesto, para as peças do corpo e os testes.
func get_gestures() -> AvatarGestures:
	return _gestures


## O corpo, como está agora, pode fazer este gesto?
func _fits(id: int) -> bool:
	if greets_anywhere and id == AvatarGestures.WAVE:
		return get_rest() <= 1.0 and not is_airborne()
	return (get_rest() <= 0.0 or AvatarGestures.fits_seated(id)) \
			and (_motion == null or not (_motion.walking or _motion.is_airborne()))


## DANÇAR JUNTO: a hora (s) da dança do corpo mais perto que já faz a mesma, ou o começo.
func _dance_time(id: int) -> float:
	var at := 0.0
	var nearest := AvatarGestures.TOGETHER
	for node in get_tree().get_nodes_in_group(AvatarGestures.DANCING):
		var other := node as AvatarBody
		if other == self or other.get_gesture() != id or other.get_world_3d() != get_world_3d() or not other.is_visible_in_tree():
			continue
		var away := global_position.distance_to(other.global_position)
		if away <= nearest:
			nearest = away
			at = other._gestures.time
	return at


## Onde a animação do passo deixou a cabeça na última pose (m, no espaço do quadril), sem
## contar o olhar nem o que as pernas fazem com o quadril (a escada, a freada): é o que a
## câmera da primeira pessoa segue. INF = não há pose, ou ela é de um gesto: na dança a
## cabeça balança muito, e a visão não pode ir junto.
func get_walk_head() -> Vector3:
	return _look.walk_head if _look != null else Vector3.INF


## Um pé tocou o chão desde a última pergunta? (O som do passo.)
func take_step() -> bool:
	return _motion != null and _motion.take_step()


## A fase do passo (0 a 1; 0 = o pé esquerdo no chão, debaixo do quadril), ou -1 parado.
func get_step_phase() -> float:
	return _motion.phase() if _motion != null else -1.0


## No ar de verdade (pulando ou caindo; descer uma guia não conta).
func is_airborne() -> bool:
	return _motion != null and _motion.is_airborne()


## Quanto (rad) o quadril está virado em relação à frente do corpo: parado, ele espera
## a câmera; de lado, ele só acompanha em parte.
func get_hips_turn() -> float:
	return _motion.hips_turn() if _motion != null else 0.0


## Os pés acham o chão e ficam onde pisaram (AvatarFeet)? No normal, só nos corpos perto
## da câmera; o teste e a captura escolhem.
func set_detail(level: Detail) -> void:
	_detail = level


func get_detail() -> Detail:
	return _detail


## Os pés deste corpo (null em quem nunca andou), para os testes e a medida.
func get_feet() -> AvatarFeet:
	return _legs.feet if _legs != null else null


## Anda o tempo do corpo (o _process chama; o teste também, para escolher a taxa de
## quadros). As contas correm sempre; a pose, que custa, só no corpo que aparece: ao
## voltar, ele já está na fase certa do passo.
func advance(delta: float) -> void:
	if _motion != null:
		_motion.advance(delta)
	if _gestures.shown != AvatarGestures.NONE:
		_advance_gesture(delta)
	var open := move_toward(_open_hands, 1.0 if _gestures.id == AvatarGestures.SIT else 0.0, delta / OPEN_HANDS_SECONDS)
	if open != _open_hands:
		_open_hands = open
		AvatarHand.relax(_skeleton, open)
	if _look != null:
		_look.advance(delta, _motion != null)
	if _hand != null:
		_hand.advance(delta)
	if _sway != null:
		_sway.advance(delta, is_visible_in_tree())
	if _motion == null:
		# O corpo que nunca anda: a pose é a do AnimationPlayer, e sem olhar, mão, gesto nem balanço não há conta.
		if _sway == null and (_look == null or not _look.active) and (_hand == null or not _hand.is_working()) \
				and _gestures.shown == AvatarGestures.NONE:
			set_process(false)
		return
	if is_visible_in_tree():
		_motion.pose_clips(delta)
		_look.read_walk()
		_skeleton.advance(delta)
	else:
		_legs.forget()
		_look.walk_head = Vector3.INF


## A transparência do corpo inteiro (0 = opaco; a GeometryInstance3D.transparency vira o ALPHA da
## pintura). O modelo que entra no lugar deste a herda.
func set_transparency(amount: float) -> void:
	for mesh in _meshes:
		mesh.transparency = amount
	_mark_front()


## Um montado transparente (quem chega ou sai) marca primeiro o que está na frente. Opaco,
## ou noutro modelo, nada muda.
func _mark_front() -> void:
	if _shown.front == null:
		return
	var front := _shown.front if _meshes[0].transparency > 0.0 else null
	if _meshes[0].material_overlay != front:
		for mesh in _meshes:
			mesh.material_overlay = front


## O corpo pergunta como ELE está, e não o que aconteceu: qualquer caminho que o faça
## andar, cair ou deitar acaba com o gesto.
func _advance_gesture(delta: float) -> void:
	var was := _gestures.id
	if was != AvatarGestures.NONE and not _fits(was):
		stop_gesture()
	if _gestures.id == AvatarGestures.POINT:
		_aim_finger()
		if _gestures.is_ending(delta):
			stop_gesture()
	was = _gestures.shown
	_gestures.advance(delta)
	if _motion == null and _gestures.id == AvatarGestures.NONE and _animation_player.current_animation != _still_clip:
		_animation_player.play(_still_clip, (AvatarGestures.TABLE[was]["blend"] as Vector2).y)


func _make_hand() -> void:
	if _hand == null:
		_hand = AvatarHand.new()
		_hand.setup(self, _skeleton)
		_hand.more_lean = _shown.lean
		_add_modifier(&"Hand", _hand)
	if _motion == null:
		set_process(true)  # o corpo que nunca anda dorme quando a mão volta


func _make_look() -> void:
	if _look != null:
		return
	_look = AvatarLook.new()
	_look.active = false
	_look.setup(self, _skeleton)
	_add_modifier(&"Look", _look)


func _make_motion() -> void:
	if _motion != null:
		return
	_animation_player.stop()
	_motion = AvatarMotion.new(_model, _animation_player, _gestures)
	_motion.manner = _manner()
	_legs = AvatarLegs.new()
	_legs.setup(self, _motion, _skeleton)
	_legs.stance = _shown.stance
	_add_modifier(&"Legs", _legs)
	_make_look()
	_look.wake()
	# Os modificadores rodam quando o corpo anda o tempo dele, e não a cada quadro.
	_skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	set_process(true)


## Põe um modificador no esqueleto, no lugar dele (MODIFIER_ORDER).
func _add_modifier(modifier_name: StringName, modifier: SkeletonModifier3D) -> void:
	modifier.name = modifier_name
	_skeleton.add_child(modifier)
	var place := MODIFIER_ORDER.find(modifier_name)
	for other in _skeleton.get_children():
		if other is SkeletonModifier3D and MODIFIER_ORDER.find(other.name) > place:
			_skeleton.move_child(modifier, mini(modifier.get_index(), other.get_index()))


## Esconde a cabeça (a primeira pessoa não pode ver o próprio pescoço por dentro):
## encolhe o osso do pescoço (HIDDEN_HEAD_BONE), que leva a cabeça. A animação
## escreve a pose do osso a cada quadro e desfaria a escala, por isso quem
## encolhe é um SkeletonModifier3D, que roda depois da animação (HeadHider, no
## fim do arquivo). O efeito vale só para o desenho do quadro (a pose guardada
## do osso não muda); desligar volta ao normal no quadro seguinte.
## Fase 25.3: num personagem de cabeça grande, o osso encolhido estica a malha da gola até o
## pescoço, e o cone tapa as pernas. Por isso o personagem também troca de malha (_cut_head).
func set_head_hidden(on: bool) -> void:
	if on == _head_hidden:
		return
	_head_hidden = on
	if _head_modifier != null:
		_head_modifier.active = on
	if _shown != null:
		_face.rest()  # enquanto a malha ainda tem as formas
		_cut_head()
		_setup_face()


## Põe em cada malha a inteira ou a sem cabeça. A cópia da sombra vai junto: ela é deste corpo, e
## a sombra e o reflexo com cabeça são do corpo inteiro do jogador (PlayerAvatar).
func _cut_head() -> void:
	if _shown.cuts.is_empty():
		return
	for list: Array[MeshInstance3D] in [_meshes, _shadow_twins]:
		for i in list.size():
			list[i].mesh = _shown.cuts[i][2 if _head_hidden else 0]
			list[i].skin = _shown.cuts[i][3 if _head_hidden else 1]
	_apply_finish()


## O rosto acha as formas da malha de agora (a sem cabeça não tem nenhuma). A cópia da sombra
## fica de fora: a sombra de um olho fechado é a mesma.
func _setup_face() -> void:
	_face.setup(_meshes, _shown.character if _shown.character != null else AvatarGallery.shared().find(_shown.key))


## A FORÇA DA VOZ (0 a 1) de quem fala, a cada quadro: a boca acompanha. Zero a fecha.
func set_voice_level(level: float) -> void:
	if _face != null:
		_face.set_voice_level(level)


## O rosto deste corpo, para os testes e a medida.
func get_face() -> AvatarFace:
	return _face


func is_head_hidden() -> bool:
	return _head_hidden


## SENTAR E DEITAR (Fase 23.12): 0 = em pé (só a animação), 1 = sentado, 2 =
## deitado, com o tampo do colchão nesta altura (m acima da origem do corpo). Só a pose: quem põe o corpo no lugar é quem chama.
func set_rest(amount: float, mattress_top: float = 0.45) -> void:
	if _rest_modifier == null:
		if amount <= 0.0 or _skeleton == null:
			return
		_rest_modifier = AvatarRest.new()
		_rest_modifier.body = self
		_rest_modifier.lap = _shown.lap
		_add_modifier(&"Rest", _rest_modifier)
	_rest_modifier.amount = clampf(amount, 0.0, 2.0)
	_rest_modifier.mattress_top = mattress_top
	_rest_modifier.active = amount > 0.0
	if _hand != null and amount > 0.0:
		_hand.forget()


func get_rest() -> float:
	return _rest_modifier.amount if _rest_modifier != null else 0.0


## Como o corpo faz sombra (ShadowMode). Vale para todas as malhas.
func set_shadow_mode(mode: ShadowMode) -> void:
	_shadow_mode = mode
	cast_shadows = mode != ShadowMode.OFF
	_apply_shadow_mode()


func get_shadow_mode() -> ShadowMode:
	return _shadow_mode


## A SOMBRA À PARTE (Fase 20.3): uma cópia "só sombra" de cada malha, no mesmo
## esqueleto, desenhada nas camadas "layers" (0 = sem cópia). Serve para o corpo
## ficar numa camada que a câmera não vê (o espelho) e mesmo assim fazer sombra
## para ela: a Godot só faz a sombra de quem está numa camada que a câmera vê.
## A cópia anda junto (é o mesmo esqueleto) e nunca é desenhada, só a sombra.
## Só vale DEPOIS do _ready (do add_child): antes, as malhas ainda não existem e
## a chamada não faz nada, sem aviso.
func set_shadow_twin_layers(layers: int) -> void:
	if layers != 0 and _shadow_twins.is_empty():
		for mesh in _meshes:
			var twin := mesh.duplicate() as MeshInstance3D
			twin.name = mesh.name + "Shadow"
			twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			# A sombra é a do corpo sem acabamento: a cópia pode ter outra malha depois.
			AvatarFinish.wear(twin, AvatarFinish.NONE, _palette if _shown.uses_palette else null)
			mesh.add_sibling(twin)
			_shadow_twins.append(twin)
	for twin in _shadow_twins:
		twin.visible = layers != 0
		# Com 0 a cópia fica escondida e na camada que tinha: não troca.
		if layers != 0:
			_swap(twin, layers)


## As camadas da sombra à parte (0 = sem ela).
func get_shadow_twin_layers() -> int:
	if _shadow_twins.is_empty() or not _shadow_twins[0].visible:
		return 0
	return _shadow_twins[0].layers


## As malhas desenhadas (sem as cópias da sombra), para os testes.
func get_meshes() -> Array[MeshInstance3D]:
	return _meshes


func get_shadow_twins() -> Array[MeshInstance3D]:
	return _shadow_twins


func _apply_shadow_mode() -> void:
	var setting := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if _shadow_mode == ShadowMode.OFF:
		setting = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif _shadow_mode == ShadowMode.SHADOWS_ONLY:
		setting = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for mesh in _meshes:
		mesh.cast_shadow = setting


## Deixa o corpo com "height" de altura, em pé na origem deste nó e olhando
## para +Z, pela pose de descanso (em T), seja qual for a escala e a frente do modelo.
func _fit() -> void:
	var top := _bone_position(_skeleton.find_bone(AvatarClips.HEAD_TOP))
	var foot := _bone_position(_skeleton.find_bone(AvatarClips.LEFT_TOE_TIP))
	var measured := top.y - minf(foot.y, global_position.y)
	if measured > 0.01:
		_model.scale *= height / measured
	# Frente = do braço direito para o esquerdo, girado 90° (esquerda x cima).
	var left := _bone_position(_skeleton.find_bone(AvatarClips.LEFT_UPPER_ARM))
	var right := _bone_position(_skeleton.find_bone(AvatarClips.RIGHT_UPPER_ARM))
	var forward := (left - right).cross(Vector3.UP)
	forward.y = 0.0
	if forward.length() > 0.001:
		var local_forward := global_basis.inverse() * forward.normalized()
		_model.rotation.y -= atan2(local_forward.x, local_forward.z)


func _bone_position(bone: int) -> Vector3:
	return (_skeleton.global_transform * _skeleton.get_bone_global_rest(bone)).origin


## Encolhe um osso depois da animação (o AnimationPlayer reescreve a pose do osso
## a cada quadro; um SkeletonModifier3D roda depois dele e vence).
class HeadHider extends SkeletonModifier3D:
	var bone: int = -1

	func _process_modification_with_delta(_delta: float) -> void:
		if bone < 0:
			return
		var skeleton := get_skeleton()
		if skeleton != null:
			skeleton.set_bone_pose_scale(bone, Vector3.ONE * AvatarBody.HIDDEN_HEAD_SCALE)
