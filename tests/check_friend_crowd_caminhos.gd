extends "res://tests/check_friend_crowd.gd"
## O dono dos corpos dos amigos: cada caminho que muda alguém de lugar (a conferência é a do check_friend_crowd).


func _parts() -> PackedStringArray:
	return ["caminhos", "dupla"]
