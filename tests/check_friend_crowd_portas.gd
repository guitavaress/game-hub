extends "res://tests/check_friend_crowd.gd"
## O dono dos corpos dos amigos: as fileiras nas portas, você no lugar dele, o sono e a casa que troca (a conferência é a do check_friend_crowd).


func _parts() -> PackedStringArray:
	return ["portas", "voce", "sono", "casa"]
