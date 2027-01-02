extends "res://tests/check_center_life.gd"
## A vida do centro por dez minutos a 144 quadros por segundo (duas sementes de cinco minutos;
## a conferência é a do check_center_life).


func _parts() -> PackedStringArray:
	return ["144a", "144b"]
