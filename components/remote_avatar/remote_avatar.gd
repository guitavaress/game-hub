class_name RemoteAvatar
extends Node3D
## O AVATAR DE OUTRA PESSOA (Fase 21.4): mostra o corpo de quem está num encontro.
## Não conhece a casa, a cidade nem o Meeting: só recebe dicionários.
##
## Uso:
##   var remoto := RemoteAvatar.new()
##   remoto.setup(avatar_dict)        # o formato do AvatarSpec.to_dict(); de novo = trocou de avatar
##   casa.add_child(remoto)
##   remoto.push_pose({"p": Vector3, "y": float, "v": float, "f": bool, "g": int})
##   remoto.attach_voice(alto_falante)  # opcional (Fase 21.8): a voz sai da cabeça
##                                     # e mexe a boca (25.6: get_level() dele, se tiver)
##   remoto.attach_plate(plaquinha)     # opcional (Fase 25.9): fica acima da cabeça
##
## A pose é a do contrato: "p" = posição local (relativa ao pai, nos pés), "y" =
## giro em volta do eixo vertical, "v" = velocidade horizontal (m/s), "f" = no chão,
## "g" = o número do gesto (AvatarGestures; o que o corpo não conhece vale 0).
## Os dados vêm da rede e não são de confiança: dado inválido vira o padrão (no
## setup) ou é ignorado (na pose), e nada daqui carrega arquivo por causa dele.
##
## O avatar mostra o passado: fica INTERP_DELAY atrás da última pose, para sempre
## haver duas amostras entre as quais misturar (o movimento sai liso mesmo com
## poucos pacotes por segundo). Sem pose por IDLE_TIMEOUT, some com um fade; ao
## chegar pose de novo, volta.
##
## O GESTO (Fase 24.12) chega como estado, repetido em cada pose. A dança e o sentar seguem
## enquanto o número disser. O que acaba sozinho (acenar, apontar, comemorar) toca uma vez
## por mudança do número: a pose ainda o repete por um instante depois que ele acabou aqui.
## Para onde olhar não vem pela rede: apontar é para a frente do corpo.

## Atraso (s) entre a pose recebida e a mostrada.
const INTERP_DELAY: float = 0.1
## Sem pose por este tempo (s), o avatar começa a sumir.
const IDLE_TIMEOUT: float = 3.0
## Quanto dura o fade (s), para sumir ou voltar.
const FADE_TIME: float = 0.6
## Quantas amostras guardar (mais velhas que o necessário são descartadas).
const MAX_SAMPLES: int = 32
## Abaixo desta opacidade o corpo não faz sombra (a sombra não tem meio-termo).
const SHADOW_MIN_ALPHA: float = 0.5
## Andou menos que isto (m) entre duas amostras: não dá para dizer para onde.
const MIN_PATH: float = 0.02
## A queda (m/s) mais rápida que se tira de duas posições: a de um pulo parado. Com a
## rede ruim, duas poses chegam juntas e a conta daria uma queda enorme, e o corpo
## afundaria demais ao pousar.
const MAX_FALL: float = 4.8
## A altura da boca, acima dos pés (m): onde a voz sai (o corpo tem 1,7 m).
const VOICE_HEIGHT: float = 1.55
## O vão entre o alto da cabeça e a plaquinha (m), o mesmo dos hologramas.
const PLATE_GAP: float = 0.1
## Quão depressa a plaquinha acompanha a cabeça (por segundo). Devagar: ela desce com quem
## senta ou deita, mas não balança com o passo nem com a dança.
const PLATE_FOLLOW: float = 3.0

var _body: AvatarBody
var _plate: Node3D
## Onde está a cabeça, já com a pose da cama e dos gestos (muda com o modelo do corpo).
var _head: BoneAttachment3D
## Do osso da cabeça até a plaquinha (m), com o corpo em pé.
var _plate_rise: float = 0.0
## Relógio próprio (s), somado a cada quadro: o teste o avança por step().
var _clock: float = 0.0
## Amostras {"t": s, "p": Vector3, "y": float, "v": float, "f": bool, "g": int}, em ordem de tempo.
var _samples: Array[Dictionary] = []
var _last_pose_at: float = -1.0
## 1 = visível, 0 = sumiu.
var _alpha: float = 0.0
## A velocidade mostrada, no espaço do corpo.
var _shown_velocity: Vector3 = Vector3.ZERO
## Para onde ele anda, no espaço do pai (a última direção que se viu).
var _direction: Vector3 = Vector3.BACK
var _shown_floor: bool = true
var _shown_gesture: int = AvatarGestures.NONE
## O último número pedido ao corpo, e se ele já começou a fazê-lo.
var _asked: int = AvatarGestures.NONE
var _began: bool = false
## O corpo faz sombra agora (muda na metade do fade).
var _shadow_on: bool = true


func _init() -> void:
	_body = AvatarBody.new()
	_body.cast_shadows = true
	add_child(_body)
	visible = false


func _process(delta: float) -> void:
	step(delta)


## O avatar desta pessoa, pelo dicionário (o formato do AvatarSpec.to_dict()), antes ou depois
## do add_child. O AvatarSpec.from_dict já trata tudo que é inválido (corpo, cor, tipo errado).
func setup(avatar: Dictionary) -> void:
	_body.apply_spec(AvatarSpec.from_dict(avatar))


## Recebe uma pose. Campo faltando, de tipo errado ou número inválido: ignora.
func push_pose(pose: Dictionary) -> void:
	var p: Variant = pose.get("p")
	var y: Variant = pose.get("y")
	var v: Variant = pose.get("v")
	var f: Variant = pose.get("f")
	var g: Variant = pose.get("g")
	if not (p is Vector3 and (y is float or y is int) and (v is float or v is int) and f is bool and g is int):
		return
	var pos: Vector3 = p
	if not (pos.is_finite() and is_finite(float(y)) and is_finite(float(v))):
		return
	_samples.append({"t": _clock, "p": pos, "y": float(y), "v": maxf(float(v), 0.0), "f": f, "g": g})
	if _samples.size() > MAX_SAMPLES:
		_samples.remove_at(0)
	_last_pose_at = _clock


## Prende o alto-falante da voz desta pessoa (Fase 21.8) na altura da boca. O
## alto-falante vem pronto (do autoload Voice): o avatar não sabe como ele toca,
## só o leva junto. Ele para de tocar sozinho quando o avatar sai da árvore.
func attach_voice(speaker: Node3D) -> void:
	if speaker == null or speaker.get_parent() == self:
		return
	if speaker.get_parent() != null:
		speaker.get_parent().remove_child(speaker)
	speaker.position = Vector3(0.0, VOICE_HEIGHT, 0.0)
	add_child(speaker)


## O alto-falante preso agora (null sem voz), para o teste.
func get_voice() -> Node3D:
	for child in get_children():
		if child != _body and child != _plate and child is Node3D:
			return child
	return null


## Prende a plaquinha acima da cabeça. Ela vem pronta: o avatar não sabe o que ela mostra,
## só a leva junto, na altura do personagem que ele usa agora. Chame depois do add_child.
func attach_plate(plate: Node3D) -> void:
	_plate = plate
	add_child(plate)
	_body.model_changed.connect(_find_head)
	_find_head()
	plate.position = Vector3(0.0, _body.height + PLATE_GAP, 0.0)


## O corpo trocou de modelo (o esqueleto é outro): acha a cabeça. A plaquinha vai até ela aos
## poucos: quem troca de avatar na cama ou sentado não a faz saltar.
func _find_head() -> void:
	var skeleton := _body.get_skeleton()
	_head = BoneAttachment3D.new()
	_head.bone_name = AvatarClips.HEAD
	skeleton.add_child(_head)
	var bone := skeleton.find_bone(AvatarClips.HEAD)
	var standing := to_local(skeleton.global_transform * skeleton.get_bone_global_rest(bone).origin).y
	_plate_rise = _body.height - standing + PLATE_GAP


## A plaquinha segue a cabeça: na cama ou no chão, ela desce junto.
func _follow_head(delta: float) -> void:
	if _plate == null or _head == null or not _head.is_inside_tree():
		return
	var wanted := to_local(_head.global_position) + Vector3.UP * _plate_rise
	_plate.position = _plate.position.lerp(wanted, 1.0 - exp(-PLATE_FOLLOW * delta))


## As camadas de desenho do corpo (a casa usa).
func set_render_layers(layers: int) -> void:
	if _body.is_node_ready():
		_body.set_render_layers(layers)
	else:
		_body.ready.connect(_body.set_render_layers.bind(layers), CONNECT_ONE_SHOT)


## Avança o relógio e atualiza o corpo (o _process chama; o teste também).
func step(delta: float) -> void:
	_clock += delta
	_move_mouth()
	if _samples.is_empty():
		return
	_apply_sample(_clock - INTERP_DELAY)
	var silent := _clock - _last_pose_at > IDLE_TIMEOUT
	var target := 0.0 if silent else 1.0
	_alpha = move_toward(_alpha, target, delta / FADE_TIME)
	_apply_alpha()
	if _alpha > 0.0:
		_body.move(_shown_velocity, _shown_floor)
	_update_gesture(AvatarGestures.NONE if silent else _shown_gesture)
	_follow_head(delta)


## A boca (ou a luz do capacete) segue a força do alto-falante preso. Sem ele
## (a pessoa saiu), 0.
func _move_mouth() -> void:
	var speaker := get_voice()
	var loud: bool = speaker != null and speaker.has_method(&"get_level")
	_body.set_voice_level(float(speaker.call(&"get_level")) if loud else 0.0)


## A opacidade atual (0 a 1), para o teste.
func get_alpha() -> float:
	return _alpha


## O corpo (para o teste conferir cores e animação).
func get_body() -> AvatarBody:
	return _body


## Mistura as duas amostras ao redor de "time" (antes da primeira ou depois da
## última, fica na mais próxima: nunca extrapola).
func _apply_sample(time: float) -> void:
	var after := 0
	while after < _samples.size() and _samples[after]["t"] <= time:
		after += 1
	var a: Dictionary
	var b: Dictionary
	var weight := 0.0
	if after == 0:
		a = _samples[0]
		b = a
	elif after >= _samples.size():
		a = _samples[_samples.size() - 1]
		b = a
	else:
		a = _samples[after - 1]
		b = _samples[after]
		var span: float = b["t"] - a["t"]
		weight = (time - float(a["t"])) / span if span > 0.0001 else 1.0
	position = (a["p"] as Vector3).lerp(b["p"], weight)
	rotation.y = lerp_angle(float(a["y"]), float(b["y"]), weight)
	_shown_velocity = _velocity_between(a, b, lerpf(float(a["v"]), float(b["v"]), weight))
	var near := a if weight < 0.5 else b
	_shown_floor = near["f"]
	_shown_gesture = near["g"]


## Leva o corpo ao gesto que a pose diz. O corpo pode recusar (ele ainda está freando
## quando o número chega): aí o pedido se repete no quadro seguinte, até ele começar.
## Um número que o corpo não conhece só para o que havia (AvatarBody.play_gesture).
func _update_gesture(wanted: int) -> void:
	if wanted != _asked:
		_asked = wanted
		_began = false
	if wanted == AvatarGestures.NONE:
		if _body.get_gesture() != AvatarGestures.NONE:
			_body.stop_gesture()
		return
	if _began and not AvatarGestures.TABLE[wanted]["loop"]:
		return
	_body.play_gesture(wanted)
	_began = _began or _body.get_gesture() == wanted


## A velocidade no espaço do corpo (Fase 24.6): o "v" da rede diz quanto, e as posições
## das duas amostras dizem para onde (de lado, de ré, caindo). Não há campo novo. Sem
## caminho para medir, vale a última direção.
func _velocity_between(a: Dictionary, b: Dictionary, speed: float) -> Vector3:
	var path := (b["p"] as Vector3) - (a["p"] as Vector3)
	var span: float = b["t"] - a["t"]
	var flat := Vector3(path.x, 0.0, path.z)
	if flat.length() > MIN_PATH:
		_direction = flat.normalized()
	var falling := clampf(path.y / span, -MAX_FALL, MAX_FALL) if span > 0.0001 else 0.0
	return basis.inverse() * (_direction * speed + Vector3.UP * falling)


## A transparência do corpo (a GeometryInstance3D.transparency vira o ALPHA da
## paleta). A sombra não fica transparente na Godot: ela some na metade do fade
## (e volta na metade da volta), junto com a das cópias "só sombra", se houver.
func _apply_alpha() -> void:
	visible = _alpha > 0.0
	if not _body.is_node_ready():
		return
	for mesh in _body.get_meshes():
		mesh.transparency = 1.0 - _alpha
	var shadow := _alpha >= SHADOW_MIN_ALPHA
	if shadow != _shadow_on:
		_shadow_on = shadow
		_body.set_shadow_mode(AvatarBody.ShadowMode.NORMAL if shadow else AvatarBody.ShadowMode.OFF)
		for twin in _body.get_shadow_twins():
			twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow \
					else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
