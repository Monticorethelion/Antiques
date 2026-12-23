extends Button
## Rework step 4: the hub's hot/cold chip, a small Gazette clipping taped to the map's left edge:
## "GAZETTE · WEEK 3", then the hot category with its arrow and +%, and the cold one with its -%.
## From Thursday a pencilled line under it: next week's word ("Next week: Toys & Games?").
## Tap the clipping to read the column again (trend_card.gd), the pencilled line for the rumour
## (rumour_card.gd). Hidden while there's neither (week 1 before Thursday).
## Category names are Palette.category_name(), as everywhere else; all text is 18 px or more.

const MT := preload("res://scenes/hub/market_trends.gd")
const TrendCard := preload("res://scenes/hub/trend_card.gd")
const RumourCard := preload("res://scenes/hub/rumour_card.gd")

const W := 268.0
const H_TREND := 104.0
const H_RUMOUR := 40.0

var tr: Dictionary = {}
var rumour: Dictionary = {}
var _tap_y := 0.0

func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, empty)
	custom_minimum_size = Vector2(W, H_TREND)
	size = custom_minimum_size
	pivot_offset = size * 0.5
	rotation = -0.03
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button_down.connect(func(): scale = Vector2(0.96, 0.96))
	button_up.connect(func(): scale = Vector2.ONE)
	pressed.connect(_on_pressed)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		_tap_y = e.position.y

func _on_pressed() -> void:
	PSfx.play("blip", 1.1, -6.0)
	if tr.is_empty() or (not rumour.is_empty() and _tap_y > _trend_h()):
		await RumourCard.present()
	else:
		await TrendCard.present()
		var hub := get_parent()
		if hub and hub.has_method("_refresh_all"):
			hub._refresh_all()

func _trend_h() -> float:
	return 0.0 if tr.is_empty() else H_TREND

func refresh() -> void:
	tr = MT.current()
	rumour = MT.rumour()
	visible = not tr.is_empty() or not rumour.is_empty()
	var h := _trend_h() + (H_RUMOUR + (6.0 if tr.is_empty() else 0.0) if not rumour.is_empty() else 0.0)
	# at least a touch target, even when it's only the rumour
	custom_minimum_size = Vector2(W, maxf(64.0, h))
	size = custom_minimum_size
	pivot_offset = size * 0.5
	queue_redraw()

func _draw() -> void:
	if tr.is_empty() and rumour.is_empty():
		return
	var r := Rect2(Vector2(2, 4), size - Vector2(6, 8))
	Palette.draw_paper(self, r, 31, TrendCard.NEWSPRINT, {"amp": 3.0, "shadow": 1.2})
	# a strip of tape holding it to the map
	draw_rect(Rect2(size.x * 0.5 - 26, -4, 52, 16), Color(Palette.MANILA, 0.8))
	var f: Font = Palette.font_ui_black
	var y := 0.0
	if not tr.is_empty():
		draw_string(f, Vector2(14, 30), "GAZETTE · %s" % str(load("res://scenes/hub/season_end.gd").week_name()).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.INK_SOFT)
		draw_line(Vector2(12, 38), Vector2(size.x - 14, 38), Color(Palette.INK, 0.5), 1.0)
		y = 64.0
		for side in ["up", "down"]:
			var up: bool = side == "up"
			var col: Color = TrendCard.UP_COL if up else TrendCard.DOWN_COL
			TrendCard.draw_arrow(self, Vector2(22, y - 7), 9.0, up, col)
			var nm := MT.cat_name(str(tr[side]))
			var pc := ("+%d%%" if up else "−%d%%") % int(tr[side + "_pct"])
			var pw := f.get_string_size(pc, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			var room := size.x - 38.0 - pw - 22.0
			draw_string(Palette.font_ui_bold, Vector2(38, y), nm, HORIZONTAL_ALIGNMENT_LEFT, room, 18, Palette.INK)
			draw_string(f, Vector2(size.x - 18 - pw, y), pc, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)
			y += 28.0
		y = H_TREND - 8.0
	if not rumour.is_empty():
		if not tr.is_empty():
			# a dashed pencil rule, then next week's word in pencil
			var x := 12.0
			while x < size.x - 16.0:
				draw_line(Vector2(x, y), Vector2(minf(x + 7.0, size.x - 16.0), y), Color(Palette.INK, 0.35), 1.0)
				x += 12.0
		var ty := y + 30.0 if not tr.is_empty() else 40.0
		draw_string(Palette.font_hand, Vector2(14, ty), "Next week: %s?" % MT.cat_name(str(rumour.up)), HORIZONTAL_ALIGNMENT_LEFT, size.x - 28.0, 22, Color("#2b4a7a"))
