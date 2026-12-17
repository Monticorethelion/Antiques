extends Button
## Rework step 4: the hub's hot/cold chip, a small Gazette clipping taped to the map's corner:
## "GAZETTE · WEEK 3", then the hot category with its arrow and +%, and the cold one with its -%.
## Tap it to read the column again (trend_card.gd). Hidden in week 1 (no trend yet).

const MT := preload("res://scenes/hub/market_trends.gd")
const TrendCard := preload("res://scenes/hub/trend_card.gd")

var tr: Dictionary = {}
## Shorter names where the full one won't fit the chip.
const SHORT := {"glass_ceramics": "Glass & China", "clothing": "Clothing", "toys": "Toys", "books_paper": "Books & Paper",
	"clocks_tech": "Clocks & Tech", "tools_signs": "Tools & Signs"}

func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, empty)
	custom_minimum_size = Vector2(214, 84)
	size = custom_minimum_size
	pivot_offset = size * 0.5
	rotation = -0.035
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button_down.connect(func(): scale = Vector2(0.96, 0.96))
	button_up.connect(func(): scale = Vector2.ONE)
	pressed.connect(func():
		PSfx.play("blip", 1.1, -6.0)
		await TrendCard.present())

func refresh() -> void:
	tr = MT.current()
	visible = not tr.is_empty()
	queue_redraw()

func _draw() -> void:
	if tr.is_empty():
		return
	var r := Rect2(Vector2(2, 4), size - Vector2(6, 8))
	Palette.draw_paper(self, r, 31, TrendCard.NEWSPRINT, {"amp": 3.0, "shadow": 1.2})
	# a strip of tape holding it to the map
	draw_rect(Rect2(size.x * 0.5 - 26, -4, 52, 16), Color(Palette.MANILA, 0.8))
	var f: Font = Palette.font_ui_black
	draw_string(f, Vector2(12, 24), "GAZETTE · WEEK %d" % GameState.week(), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.INK_SOFT)
	draw_line(Vector2(10, 29), Vector2(size.x - 14, 29), Color(Palette.INK, 0.5), 1.0)
	var y := 50.0
	for side in ["up", "down"]:
		var up: bool = side == "up"
		var col: Color = TrendCard.UP_COL if up else TrendCard.DOWN_COL
		TrendCard.draw_arrow(self, Vector2(21, y - 6), 8.0, up, col)
		var nm := str(SHORT.get(str(tr[side]), MT.cat_name(str(tr[side]))))
		var pc := ("+%d%%" if up else "−%d%%") % int(tr[side + "_pct"])
		var pw := f.get_string_size(pc, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var room := size.x - 34.0 - pw - 22.0
		var fs := 17
		while fs > 14 and Palette.font_ui_bold.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
			fs -= 1
		draw_string(Palette.font_ui_bold, Vector2(34, y), nm, HORIZONTAL_ALIGNMENT_LEFT, room, fs, Palette.INK)
		draw_string(f, Vector2(size.x - 16 - pw, y), pc, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
		y += 24
