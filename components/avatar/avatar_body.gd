class_name AvatarBody
extends Node3D
## O CORPO de um avatar (Fase 13.6): carrega o modelo, deixa com a altura certa,
## em pé na origem deste nó e olhando para +Z, pinta cada parte com a cor do
## AvatarSpec e toca os movimentos da tabela (AvatarClips). Os hologramas dos amigos
## (FriendNpc) usam este corpo com o material de holograma por cima, e o seu
## corpo (PlayerAvatar, Fase 20.3: a primeira pessoa e o espelho) usa com as cores.
##
## Fase 20.1: o corpo esconde a cabeça (set_head_hidden, para a primeira pessoa) e
## escolhe como faz sombra (set_shadow_mode).
##
## Fase 24.6: o corpo ANDA COM PESO. Quem o usa chama move() a cada quadro, com a
## velocidade, e o corpo escolhe os passos, se inclina, gira parado com os pés, pula e
## afunda ao pousar (AvatarMotion e AvatarLegs, que ninguém de fora conhece). A frente
## do nó é para onde se OLHA; o quadril acompanha no tempo dele. Quem nunca chama
## move() (o holograma) só toca o play_idle() e não paga nada disto.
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
## Fase 23.12: o corpo senta e deita (set_rest), por poses feitas por código
## (AvatarRest), sem mudar as animações.
##
## Uso (antes do add_child):
##   var body := AvatarBody.new()
##   body.spec = AvatarSpec.from_dict(dados)   # null = cores padrão
##   add_child(body)                            # ajusta e pinta aqui
##   body.play_idle()

## Um modelo por corpo do AvatarSpec.BODIES.
const BODY_SCENES: Dictionary[String, PackedScene] = {
	"human": preload("res://assets/quaternius/animated_human.glb"),
}
const PALETTE_SHADER: Shader = preload("res://components/avatar/avatar_palette.gdshader")
const IDLE_ANIMATION: String = AvatarClips.IDLE
## A altura (m) do topo da cabeça até a sola. O corpo sempre teve este tamanho na
## tela: até a 24.5 o número era 1,7, porque a conta media a pose agachada do modelo.
const DEFAULT_HEIGHT: float = 1.797
## Como o corpo faz sombra: normal, nenhuma, ou só a sombra (o corpo some e a
## sombra fica; é como a sombra com cabeça aparece mesmo na primeira pessoa).
enum ShadowMode { NORMAL, OFF, SHADOWS_ONLY }

## A ORDEM DOS MODIFICADORES do esqueleto, depois do clipe: mora só aqui (cada um
## parte da pose que o anterior deixou). O "Look" é o tronco e a cabeça (24.9), e o "Hand",
## a mão que alcança (24.10). Os pés no chão (24.8) são parte do "Legs": o quadril só sabe quanto descer depois de saber onde os pés ficam.
## Deitado ou sentado, os do meio desligam.
const MODIFIER_ORDER: Array[StringName] = [&"Rest", &"Legs", &"Look", &"Hand", &"HeadHider"]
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

## As cores (null = as padrão do AvatarSpec).
var spec: AvatarSpec
## Altura do topo da cabeça até a sola, em metros.
var height: float = DEFAULT_HEIGHT
## Se tiver, troca a paleta (o holograma de um amigo sem avatar).
var override_material: Material
## Se tiver, é desenhado por cima da paleta (o holograma de um amigo com avatar).
var overlay_material: Material
## Falso = sem sombra (o FriendNpc). Para o resto, set_shadow_mode.
var cast_shadows: bool = true

var _shadow_mode: ShadowMode = ShadowMode.NORMAL
var _head_hidden: bool = false
var _head_modifier: HeadHider
## As poses de sentar e deitar (criado na primeira vez que o corpo deita).
var _rest_modifier: AvatarRest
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
	var body_id := spec.body if spec != null else "human"
	var scene: PackedScene = BODY_SCENES.get(body_id, BODY_SCENES["human"])
	_model = scene.instantiate() as Node3D
	add_child(_model)
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(node as MeshInstance3D)
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	# O corpo vem sem animação: os clipes são os mesmos para todos os corpos.
	_animation_player = AnimationPlayer.new()
	_model.add_child(_animation_player)
	_animation_player.add_animation_library(&"", AvatarClips.library())

	_palette = ShaderMaterial.new()
	_palette.shader = PALETTE_SHADER
	_palette.set_shader_parameter("zone_limits", Vector4(ZONE_LIMITS[0], ZONE_LIMITS[1],
			ZONE_LIMITS[2], ZONE_LIMITS[3]))
	apply_spec(spec)
	for mesh in _meshes:
		mesh.material_override = override_material if override_material != null else _palette
		mesh.material_overlay = overlay_material
	if not cast_shadows and _shadow_mode == ShadowMode.NORMAL:
		_shadow_mode = ShadowMode.OFF
	_apply_shadow_mode()
	_head_modifier = HeadHider.new()
	_head_modifier.bone = _skeleton.find_bone(HIDDEN_HEAD_BONE)
	_head_modifier.active = _head_hidden
	_add_modifier(&"HeadHider", _head_modifier)
	_fit()
	set_process(_motion != null or _look != null)


func _process(delta: float) -> void:
	advance(delta)


## Troca as cores na hora (o espelho chama a cada amostra clicada).
func apply_spec(new_spec: AvatarSpec) -> void:
	spec = new_spec
	var colors := spec if spec != null else AvatarSpec.new()
	for zone in AvatarSpec.ZONES:
		_palette.set_shader_parameter(zone + "_color", colors.get_color(zone))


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


## Parado, respirando, para o corpo que nunca anda (o holograma; quem anda usa o
## settle). start = de onde começar (0 a 1), para dois corpos lado a lado não
## respirarem juntos.
func play_idle(start: float = 0.0) -> void:
	_animation_player.play(IDLE_ANIMATION)
	_animation_player.seek(start * _animation_player.current_animation_length, true)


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
	_gestures.start(id, _dance_time(id))
	if AvatarGestures.is_dance(id):
		add_to_group(AvatarGestures.DANCING)
	if _motion != null:
		return
	# O corpo que nunca anda (o holograma): o clipe toca no AnimationPlayer dele.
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
	if _look != null:
		_look.advance(delta, _motion != null)
	if _hand != null:
		_hand.advance(delta)
	if _motion == null:
		# O corpo que nunca anda: a pose é a do AnimationPlayer, e sem olhar, mão nem gesto não há conta.
		if (_look == null or not _look.active) and (_hand == null or not _hand.is_working()) \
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
		_add_modifier(&"Hand", _hand)
	if _motion == null:
		set_process(true)  # o corpo que nunca anda dorme quando a mão volta


func _make_look() -> void:
	if _look != null:
		return
	_look = AvatarLook.new()
	_look.setup(self, _skeleton)
	_add_modifier(&"Look", _look)


func _make_motion() -> void:
	if _motion != null:
		return
	_animation_player.stop()
	_motion = AvatarMotion.new(_model, _animation_player, _gestures)
	_legs = AvatarLegs.new()
	_legs.setup(self, _motion, _skeleton)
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
func set_head_hidden(on: bool) -> void:
	_head_hidden = on
	if _head_modifier != null:
		_head_modifier.active = on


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
