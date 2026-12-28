class_name AvatarFade
extends RefCounted
## APARECER E SUMIR AOS POUCOS: a opacidade de um corpo inteiro. A visita (RemoteAvatar) e o
## amigo (FriendNpc) usam a mesma. Só guarda onde o esmaecer está: quem decide se o corpo deve
## aparecer é o dono, que a chama a cada quadro e esconde o nó quando ela chega a 0.
##
##   var fade := AvatarFade.new(corpo)
##   fade.advance(true, delta)    # false = sumir; trocar no meio segue de onde está
##
## A sombra não fica transparente na Godot: ela some na metade (e volta na metade da volta),
## junto com a das cópias "só sombra", se houver.

## Quanto dura (s), para sumir ou voltar.
const SECONDS: float = 0.6
## Abaixo desta opacidade o corpo não faz sombra.
const SHADOW_MIN_ALPHA: float = 0.5

## 1 = visível, 0 = sumiu.
var alpha: float = 0.0
## Este corpo pode fazer sombra? (O amigo, na Leve, não.) Vale na hora.
var shadows: bool = true:
	set(value):
		shadows = value
		_apply()

var _body: AvatarBody
var _shadow_on: bool = true


## O corpo nasce sumido: antes ou depois do add_child dele.
func _init(body: AvatarBody) -> void:
	_body = body
	_apply()


func advance(shown: bool, delta: float) -> void:
	alpha = move_toward(alpha, 1.0 if shown else 0.0, delta / SECONDS)
	_apply()


func _apply() -> void:
	if not _body.is_node_ready():
		return
	_body.set_transparency(1.0 - alpha)
	var shadow := shadows and alpha >= SHADOW_MIN_ALPHA
	if shadow == _shadow_on:
		return
	_shadow_on = shadow
	_body.set_shadow_mode(AvatarBody.ShadowMode.NORMAL if shadow else AvatarBody.ShadowMode.OFF)
	for twin in _body.get_shadow_twins():
		twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
