extends Control
## PLACEHOLDER scene for "venue_auction" — replace with the real implementation (see DESIGN.md §6).

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Palette.PAPER
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var l := Label.new()
	l.text = "venue_auction (placeholder)"
	l.add_theme_font_override("font", Palette.font_title)
	l.add_theme_font_size_override("font_size", 48)
	l.add_theme_color_override("font_color", Palette.INK)
	l.position = Vector2(80, 80)
	add_child(l)
	var b := Button.new()
	b.text = "Back"
	b.position = Vector2(80, 200)
	b.custom_minimum_size = Vector2(240, 72)
	b.pressed.connect(func(): Router.goto("hub"))
	add_child(b)
