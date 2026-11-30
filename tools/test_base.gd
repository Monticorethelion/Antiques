extends "res://tools/shot_script_base.gd"
## Base for headless logic tests. Use check()/eq(); return nothing.

func eq(a, b, msg: String = "") -> void:
	if a != b:
		failures += 1
		printerr("EQ FAILED: ", a, " != ", b, " ", msg)
