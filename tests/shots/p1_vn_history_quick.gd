extends "res://tools/shot_script_base.gd"
## P1: history panel with portrait avatars and a recorded choice (quick check).

func run() -> void:
	VN.history = [
		{"who": "dot", "name": "Dot", "color": Palette.cast_color("dot"), "text": "So you're Robin."},
		{"who": "benny", "name": "Benny", "color": Palette.cast_color("benny"), "text": "I'd have dusted."},
		{"who": "", "name": "", "color": Palette.INK, "text": "The bell gives a sour little ring."},
		{"choice": true, "text": "Not for sale."},
		{"who": "vivian", "name": "Vivian", "color": Palette.cast_color("vivian"), "text": "How sentimental."},
		{"who": "you", "name": "Robin", "color": Palette.INK_SOFT, "text": "Thanks, Dot."},
	]
	VN.set_bg("mall_interior")
	VN.open_history()
	await wait(1.0)
	await shot("history_avatars")
