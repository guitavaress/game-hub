class_name AvatarGestures
extends RefCounted
## OS GESTOS (Fase 24.11): a tabela, que a roda, o corpo e a rede leem, e o gesto que UM
## corpo está fazendo (o AvatarBody tem um destes; ninguém mais o conhece).
##
## O NÚMERO de cada gesto é contrato de rede: não muda nunca, e número novo só no fim.
##
## Quem para um gesto é o próprio corpo, perguntando como ele está (andando, no ar, na
## cama), e não quem o levou até ali. O que é do jogador (o foco, a viagem, o jogo que
## abre) está no Player.

const NONE: int = 0
const WAVE: int = 1
const POINT: int = 2
const DANCE_1: int = 3
const DANCE_2: int = 4
const CHEER: int = 5
const SIT: int = 6

## Cada gesto:
##   name    como a roda o chama;
##   clip    o movimento (vazio = é feito por código, e dura "seconds");
##   loop    segue até alguém parar;
##   seated  vale com o corpo sentado ou deitado (AvatarBody.set_rest). Hoje nenhum: a pose
##           da cama escreve o corpo todo;
##   feet    os pés são do clipe, e não do chão (na dança eles saem dele de propósito);
##   head    a cabeça e o tronco são do clipe, e não do olhar;
##   blend   quanto (s) leva para entrar e para sair.
const TABLE: Dictionary[int, Dictionary] = {
	WAVE: {"name": "Acenar", "clip": AvatarClips.WAVE, "loop": false, "seated": false,
			"feet": false, "head": false, "blend": Vector2(0.25, 0.3)},
	POINT: {"name": "Apontar", "clip": &"", "seconds": 3.0, "loop": false, "seated": false,
			"feet": false, "head": false, "blend": Vector2(0.25, 0.3)},
	DANCE_1: {"name": "Dança 1", "clip": AvatarClips.DANCE_1, "loop": true, "seated": false,
			"feet": true, "head": true, "blend": Vector2(0.35, 0.3)},
	DANCE_2: {"name": "Dança 2", "clip": AvatarClips.DANCE_2, "loop": true, "seated": false,
			"feet": true, "head": true, "blend": Vector2(0.35, 0.3)},
	CHEER: {"name": "Comemorar", "clip": AvatarClips.CHEER, "loop": false, "seated": false,
			"feet": true, "head": false, "blend": Vector2(0.25, 0.3)},
	SIT: {"name": "Sentar no chão", "clip": AvatarClips.SIT_GROUND, "loop": true, "seated": false,
			"feet": true, "head": false, "blend": Vector2(0.7, 0.6)},
}
## Quem está dançando entra neste grupo, para o vizinho achar o compasso.
const DANCING: StringName = &"avatar_dancing"
## DANÇAR JUNTO: até esta distância (m), quem começa a mesma dança entra na fase do outro.
const TOGETHER: float = 4.0

## O gesto de agora (NONE = nenhum) e há quanto tempo (s).
var id: int = NONE
var time: float = 0.0
## Só o braço é do clipe, e não o corpo todo (AvatarBody.greets_anywhere).
var arm_only: bool = false
## O gesto que ainda se vê: ao sair, é o que acabou.
var shown: int = NONE
## Quanto (0 a 1) o clipe aparece no corpo, e quanto os pés e a cabeça são dele. Cada um vai
## no seu tempo: da dança para o aceno, os pés voltam ao chão aos poucos.
var weight: float = 0.0
var feet: float = 0.0
var head: float = 0.0


static func exists(gesture: int) -> bool:
	return TABLE.has(gesture)


static func name_of(gesture: int) -> String:
	return TABLE[gesture]["name"] if exists(gesture) else ""


static func clip_of(gesture: int) -> StringName:
	return TABLE[gesture]["clip"] if exists(gesture) else &""


static func is_dance(gesture: int) -> bool:
	return gesture == DANCE_1 or gesture == DANCE_2


## Dá para fazer este gesto sentado ou deitado?
static func fits_seated(gesture: int) -> bool:
	return exists(gesture) and TABLE[gesture]["seated"]


## Quanto (s) dura uma volta do gesto.
static func length_of(gesture: int) -> float:
	var clip := clip_of(gesture)
	return AvatarClips.library().get_animation(clip).length if clip != &"" else float(TABLE[gesture]["seconds"])


## Começa, já neste ponto (s) do gesto.
func start(gesture: int, at: float = 0.0) -> void:
	id = gesture
	shown = gesture
	time = at


func stop() -> void:
	id = NONE


## Acabou já, sem sair aos poucos: chegou a um lugar novo.
func forget() -> void:
	id = NONE
	shown = NONE
	weight = 0.0
	feet = 0.0
	head = 0.0


func advance(delta: float) -> void:
	if shown == NONE:
		return
	var row: Dictionary = TABLE[shown]
	var blend: Vector2 = row["blend"]
	time += delta
	if row["loop"]:
		time = fposmod(time, length_of(shown))
	elif is_ending():
		stop()  # sai aos poucos, enquanto o fim do clipe ainda corre
	var on := id != NONE
	var step := delta / (blend.x if on else blend.y)
	weight = move_toward(weight, 1.0 if on and row["clip"] != &"" else 0.0, step)
	feet = move_toward(feet, 1.0 if on and row["feet"] else 0.0, step)
	head = move_toward(head, 1.0 if on and row["head"] else 0.0, step)
	if not on and weight <= 0.0:
		shown = NONE


## Está na hora de sair (daqui a "ahead" s)? O que se repete nunca acaba sozinho.
func is_ending(ahead: float = 0.0) -> bool:
	return not TABLE[shown]["loop"] and time + ahead >= length_of(shown) - (TABLE[shown]["blend"] as Vector2).y


## Os mesmos três, com a curva suave: é o que vai para os ossos.
func clip_share() -> float:
	return smoothstep(0.0, 1.0, weight)


func feet_share() -> float:
	return smoothstep(0.0, 1.0, feet)


func head_share() -> float:
	return smoothstep(0.0, 1.0, head)


## Onde na volta (0 a 1) o gesto está.
func phase() -> float:
	return time / length_of(shown) if shown != NONE else 0.0
