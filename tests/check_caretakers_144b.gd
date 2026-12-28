extends "res://tests/check_caretakers.gd"
## Os robozinhos soltos a 144 quadros por segundo: a outra metade dos dez minutos (a conferência é a do check_caretakers).


func _parts() -> PackedStringArray:
	return ["144b"]
