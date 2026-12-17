extends Button
## Rework step 10: the Mall Standing chip. A small brass-edged tag: "MALL STANDING", the tier's name and
## four pips (one per tier, filled up to the current one). Tap for the Mall Standing card
## (standing_card.gd). On the hub map (bottom-left, under Second Chances) and on the office wall.

const MS := preload("res://autoload/mall_standing.gd")
const StandingCard := preload("res://scenes/hub/standing_card.gd")

const W := 236.0
const H := 76.0

func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, empty)
	custom_minimum_size = Vector2(W, H)
	size = custom_minimum_size
	pivot_offset = size * 0.5
	rotation = 0.02
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button_down.connect(func(): scale = Vector2(0.96, 0.96))
	button_up.connect(func(): scale = Vector2.ONE)
	pressed.connect(_on_pressed)

func _on_pressed() -> void:
	PSfx.play("blip", 1.1, -6.0)
	await StandingCard.present()
	queue_redraw()

func refresh() -> void:
	queue_redraw()

func _draw() -> void:
	var t := MS.tier()
	var r := Rect2(Vector2(3, 4), size - Vector2(6, 8))
	Palette.draw_paper(self, r, 47, Palette.PAPER_LIGHT, {"amp": 2.5, "shadow": 1.2})
	draw_rect(Rect2(size.x * 0.5 - 24, -2, 48, 14), Color(Palette.MANILA, 0.8))
	var col: Color = load("res://scenes/hub/standing_card.gd").TIER_COLS[t]
	draw_rect(Rect2(r.position + Vector2(8, 8), Vector2(6, r.size.y - 16)), col)
	draw_string(Palette.font_ui_black, Vector2(24, 28), "MALL STANDING", HORIZONTAL_ALIGNMENT_LEFT, size.x - 100, 14, Palette.INK_SOFT)
	# round 2: the pips sit on the kicker's row, so the tier's name has the full width ("Talked about")
	draw_string(Palette.font_title_bold, Vector2(24, 60), MS.tier_name(t), HORIZONTAL_ALIGNMENT_LEFT, size.x - 36, 24, Palette.INK)
	# four pips, one per tier
	for i in 4:
		var c := Vector2(size.x - 66 + i * 15, 23)
		draw_circle(c, 5.5, col if i <= t else Color(Palette.INK, 0.12))
		draw_arc(c, 5.5, 0, TAU, 16, Palette.INK, 1.5)
