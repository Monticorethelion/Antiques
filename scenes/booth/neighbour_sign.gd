extends Button
## Rework step 10, round 2: the booth next door, a small card pinned top-right of the booth (beside the
## top bar). Sleepy: booth 16's FOR LEASE sign; from Talked about, the first new dealer (the Tomczaks'
## railroad lanterns) and how many more have come to the river-side aisle. Tap: a toast with who's come
## and the Mall Standing's next step (no hover-only info). Reads MS.next_door().

const MS := preload("res://autoload/mall_standing.gd")

const W := 206.0
const H := 76.0

func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, empty)
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -W - 6
	offset_right = -6
	offset_top = 4
	offset_bottom = 4 + H
	custom_minimum_size = Vector2(W, H)
	pivot_offset = Vector2(W, H) * 0.5
	rotation = -0.015
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button_down.connect(func(): scale = Vector2(0.96, 0.96))
	button_up.connect(func(): scale = Vector2.ONE)
	pressed.connect(func():
		PSfx.play("blip", 1.1, -6.0)
		Toast.show_toast(str(MS.next_door().tip), "info", "sparkle", 6.0, "next_door"))

func _draw() -> void:
	var nd := MS.next_door()
	var r := Rect2(Vector2(2, 2), Vector2(W, H) - Vector2(4, 6))
	Palette.draw_paper(self, r, 61, Palette.PAPER_LIGHT, {"amp": 2.0, "shadow": 1.2})
	var leased := int(MS.dealer_count()) > 0
	var col := Color(str(nd.col))
	# a strip of the dealer's awning along the top (grey and bare while it's for lease)
	var stripes := 8
	for i in stripes:
		var sx := r.position.x + 6 + i * (r.size.x - 12) / stripes
		draw_rect(Rect2(sx, r.position.y + 5, (r.size.x - 12) / stripes, 6), col if i % 2 == 0 else Color(Palette.PAPER, 0.9))
	draw_string(Palette.font_ui_black, Vector2(12, 28), "NEXT DOOR · BOOTH 16", HORIZONTAL_ALIGNMENT_LEFT, W - 24, 13, Palette.INK_SOFT)
	draw_string(Palette.font_ui_black if not leased else Palette.font_ui_bold, Vector2(12, 50), str(nd.name).to_upper() if not leased else str(nd.name),
		HORIZONTAL_ALIGNMENT_LEFT, W - 24, 18, Palette.DANGER if not leased else Palette.INK)
	draw_string(Palette.font_hand, Vector2(12, 69), str(nd.line), HORIZONTAL_ALIGNMENT_LEFT, W - 24, 18, Color("#2b4a7a"))
