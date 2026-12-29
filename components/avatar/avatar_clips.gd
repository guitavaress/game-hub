class_name AvatarClips
extends RefCounted
## A TABELA DOS MOVIMENTOS DO AVATAR e os NOMES DOS OSSOS (Fase 24.5). Quem precisa
## de um clipe ou de um osso lê daqui; ninguém escreve o nome dele noutro lugar.
##
## Os clipes moram em assets/models/avatar/movimentos.glb, feito por
## tools/blender/juntar_animacoes.py, que também mede os números da tabela. O
## check_animacoes mede de novo, no corpo importado, e compara.
##
## Os ossos têm os nomes humanoides da Godot (SkeletonProfileHumanoid), dados na
## importação pelo BoneMap assets/models/avatar/ossos_do_corpo.tres: um corpo novo
## com o seu próprio BoneMap usa os mesmos clipes.

const LIBRARY: PackedScene = preload("res://assets/models/avatar/movimentos.glb")

const IDLE: StringName = &"Idle"
const IDLE_SUBTLE: StringName = &"IdleSubtle"
const IDLE_FOLD_ARMS: StringName = &"IdleFoldArms"
const IDLE_LISTENING: StringName = &"IdleListening"
const TALK: StringName = &"Talk"
const WALK: StringName = &"Walk"
const RUN: StringName = &"Run"
const SPRINT: StringName = &"Sprint"
const WALK_BACK: StringName = &"WalkBack"
const WALK_RELAXED: StringName = &"WalkRelaxed"
const WALK_FORMAL: StringName = &"WalkFormal"
const WALK_HAPPY: StringName = &"WalkHappy"
const IDLE_RELAXED: StringName = &"IdleRelaxed"
const IDLE_FORMAL: StringName = &"IdleFormal"
const IDLE_HAPPY: StringName = &"IdleHappy"
const JUMP_START: StringName = &"JumpStart"
const JUMP_AIR: StringName = &"JumpAir"
const JUMP_LAND: StringName = &"JumpLand"
const WAVE: StringName = &"Wave"
const CHEER: StringName = &"Cheer"
const SIT_GROUND: StringName = &"SitGround"
const DANCE_1: StringName = &"Dance1"
const DANCE_2: StringName = &"Dance2"

## Cada clipe: "use" (para que serve) e "loop" (se repete). Os de passo têm também:
##   speed   a velocidade natural (m/s): a que não faz a sola escorregar;
##   cycle   quanto dura a volta de dois passos (s);
##   left, right   quando cada pé pisa e por quanto tempo fica no chão, em frações
##           da volta. A volta começa com o pé esquerdo no chão, debaixo do quadril.
## speed x cycle é quanto o corpo anda por volta (stride).
const CLIPS: Dictionary[StringName, Dictionary] = {
	IDLE: {"use": "parado", "loop": true},
	IDLE_SUBTLE: {"use": "parado, quase imóvel (amigos)", "loop": true},
	IDLE_FOLD_ARMS: {"use": "parado, de braços cruzados (amigos)", "loop": true},
	IDLE_LISTENING: {"use": "parado, com a mão na cintura (amigos)", "loop": true},
	TALK: {"use": "conversa parado", "loop": true},
	WALK: {"use": "andar", "loop": true, "speed": 1.67, "cycle": 1.0333,
			"left": [0.806, 0.516], "right": [0.290, 0.548]},
	RUN: {"use": "correr", "loop": true, "speed": 5.33, "cycle": 0.6333,
			"left": [0.947, 0.263], "right": [0.421, 0.316]},
	SPRINT: {"use": "corrida rápida", "loop": true, "speed": 8.19, "cycle": 0.6667,
			"left": [0.900, 0.250], "right": [0.500, 0.150]},
	WALK_BACK: {"use": "andar de ré", "loop": true, "speed": 1.12, "cycle": 1.0,
			"left": [0.733, 0.467], "right": [0.233, 0.467]},
	WALK_RELAXED: {"use": "andar relaxado (só do tronco para cima)", "loop": true, "speed": 1.67, "cycle": 1.0333,
			"left": [0.806, 0.516], "right": [0.290, 0.548]},
	WALK_FORMAL: {"use": "andar formal (só do tronco para cima)", "loop": true, "speed": 1.67, "cycle": 1.0333,
			"left": [0.806, 0.516], "right": [0.290, 0.548]},
	WALK_HAPPY: {"use": "andar feliz (só do tronco para cima)", "loop": true, "speed": 1.67, "cycle": 1.0333,
			"left": [0.806, 0.516], "right": [0.290, 0.548]},
	IDLE_RELAXED: {"use": "parado, relaxado", "loop": true},
	IDLE_FORMAL: {"use": "parado, formal", "loop": true},
	IDLE_HAPPY: {"use": "parado, feliz", "loop": true},
	JUMP_START: {"use": "pulo: saída", "loop": false},
	JUMP_AIR: {"use": "pulo: no ar", "loop": true},
	JUMP_LAND: {"use": "pulo: pouso", "loop": false},
	WAVE: {"use": "acenar", "loop": false},
	CHEER: {"use": "comemorar", "loop": false},
	SIT_GROUND: {"use": "sentar no chão", "loop": true},
	DANCE_1: {"use": "dança 1", "loop": true},
	DANCE_2: {"use": "dança 2", "loop": true},
}

# --- O jeito de andar (Fase 25.20) -------------------------------------------------------

## Os jeitos, na ordem do "walk" da receita (AvatarSpec). O número é contrato de rede e de dado
## salvo: a ordem não muda nunca, e jeito novo só no fim.
##   step   o clipe do passo: dele só valem o tronco, a cabeça e os braços (UPPER_BONES). As
##          pernas são sempre as do WALK, e por isso o pé pisa igual em todos;
##   stand  a pose parada;
##   bounce quanto (m) o corpo desce a mais em cada passo.
const WALKS: Array[Dictionary] = [
	{"name": "Normal", "step": WALK, "stand": IDLE, "bounce": 0.0},
	{"name": "Relaxado", "step": WALK_RELAXED, "stand": IDLE_RELAXED, "bounce": 0.0},
	{"name": "Formal", "step": WALK_FORMAL, "stand": IDLE_FORMAL, "bounce": 0.0},
	{"name": "Feliz", "step": WALK_HAPPY, "stand": IDLE_HAPPY, "bounce": 0.035},
]

# --- Os ossos ------------------------------------------------------------------------

const HIPS: StringName = &"Hips"
const SPINE: StringName = &"Spine"
const CHEST: StringName = &"Chest"
const UPPER_CHEST: StringName = &"UpperChest"
const NECK: StringName = &"Neck"
const HEAD: StringName = &"Head"
const LEFT_SHOULDER: StringName = &"LeftShoulder"
const LEFT_UPPER_ARM: StringName = &"LeftUpperArm"
const LEFT_LOWER_ARM: StringName = &"LeftLowerArm"
const LEFT_HAND: StringName = &"LeftHand"
const RIGHT_SHOULDER: StringName = &"RightShoulder"
const RIGHT_UPPER_ARM: StringName = &"RightUpperArm"
const RIGHT_LOWER_ARM: StringName = &"RightLowerArm"
const RIGHT_HAND: StringName = &"RightHand"
const LEFT_UPPER_LEG: StringName = &"LeftUpperLeg"
const LEFT_LOWER_LEG: StringName = &"LeftLowerLeg"
const LEFT_FOOT: StringName = &"LeftFoot"
const LEFT_TOES: StringName = &"LeftToes"
const RIGHT_UPPER_LEG: StringName = &"RightUpperLeg"
const RIGHT_LOWER_LEG: StringName = &"RightLowerLeg"
const RIGHT_FOOT: StringName = &"RightFoot"
const RIGHT_TOES: StringName = &"RightToes"
## As pontas não existem no padrão humanoide: ficam com o nome do modelo.
const HEAD_TOP: StringName = &"HeadTop_End"
const LEFT_TOE_TIP: StringName = &"LeftToe_End"

## Os ossos que todo clipe mexe. Os dedos das mãos não: a pose deles é do AvatarHand (25.5).
const BONES: Array[StringName] = [
	HIPS, SPINE, CHEST, UPPER_CHEST, NECK, HEAD,
	LEFT_SHOULDER, LEFT_UPPER_ARM, LEFT_LOWER_ARM, LEFT_HAND,
	RIGHT_SHOULDER, RIGHT_UPPER_ARM, RIGHT_LOWER_ARM, RIGHT_HAND,
	LEFT_UPPER_LEG, LEFT_LOWER_LEG, LEFT_FOOT, LEFT_TOES,
	RIGHT_UPPER_LEG, RIGHT_LOWER_LEG, RIGHT_FOOT, RIGHT_TOES,
]
## Os que o jeito de andar muda: do tronco para cima.
const UPPER_BONES: Array[StringName] = [
	SPINE, CHEST, UPPER_CHEST, NECK, HEAD,
	LEFT_SHOULDER, LEFT_UPPER_ARM, LEFT_LOWER_ARM, LEFT_HAND,
	RIGHT_SHOULDER, RIGHT_UPPER_ARM, RIGHT_LOWER_ARM, RIGHT_HAND,
]
## O braço que acena no clipe WAVE: quem cumprimenta andando ou sentado só mexe nele.
const WAVE_BONES: Array[StringName] = [RIGHT_SHOULDER, RIGHT_UPPER_ARM, RIGHT_LOWER_ARM, RIGHT_HAND]


## Quanto (m) o corpo anda numa volta do clipe (0 = não é um passo).
static func stride(clip: StringName) -> float:
	var row: Dictionary = CLIPS.get(clip, {})
	return float(row.get("speed", 0.0)) * float(row.get("cycle", 0.0))


## Em que ponto da volta cada pé pisa: [esquerdo, direito] (vazio = não é um passo).
static func contacts(clip: StringName) -> Array[float]:
	var row: Dictionary = CLIPS.get(clip, {})
	var found: Array[float] = []
	for side: String in ["left", "right"]:
		if row.has(side):
			found.append(float((row[side] as Array)[0]))
	return found


## Os clipes, prontos para um AnimationPlayer. A mesma biblioteca serve a todos os
## corpos (é um recurso só, lido e nunca mudado depois daqui).
##
## Fase 25.5: as faixas dos dedos saem na carga. Os clipes só mexiam o polegar e o indicador (a
## mão do Clássico é um bloco), e num corpo de cinco dedos o indicador fechava sozinho.
static func library() -> AnimationLibrary:
	if _library == null:
		var scene := LIBRARY.instantiate()
		var player := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		_library = player.get_animation_library(&"")
		for clip in _library.get_animation_list():
			var animation := _library.get_animation(clip)
			for i in range(animation.get_track_count() - 1, -1, -1):
				if AvatarHand.is_finger(animation.track_get_path(i).get_concatenated_subnames()):
					animation.remove_track(i)
		scene.free()
	return _library


static var _library: AnimationLibrary
