extends "res://tests/check_caretakers.gd"
## Os robozinhos soltos a 60 quadros por segundo, e a equipe da luz nas portas (a conferência é a do check_caretakers).


func _parts() -> PackedStringArray:
	return ["60", "portas"]
