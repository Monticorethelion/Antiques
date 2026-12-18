extends Button
## Rework step 13: "who's around", a paper slip on the hub map's bottom edge for the current time block.
## Kicker "AROUND THIS MORNING" / "THIS AFTERNOON" (from 1 PM) / "THIS EVENING" (from six: the evening
## spots), then a small cameo for each friend you've met with where they are under it ("Sorting",
## "Phone", "Office"). A friend somewhere you can drop in sits on a brass dot; one you could sit with for
## an hour has a little mug; one who's somewhere you can't go (doing the books, a day off) is faded with
## the place in pencil. A pencilled foot says who's expecting you tonight ("Tonight: Dot at the diner").
## Tap it for the week card (week_card.gd): everyone's week, morning / afternoon / evening.

const FR := preload("res://autoload/friendship.gd")
const PA := preload("res://scenes/notebook/people_art.gd")
const Visits := preload("res://scenes/hub/visits.gd")
const WeekCard := preload("res://scenes/hub/week_card.gd")

const H := 124.0
const CELL := 60.0
const PAD := 14.0

var rows: Array = []
var eve := false
var tonight: Array = []

func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, empty)
	custom_minimum_size = Vector2(300, H)
	size = custom_minimum_size
	rotation = -0.012
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button_down.connect(func(): scale = Vector2(0.97, 0.97))
	button_up.connect(func(): scale = Vector2.ONE)
	pressed.connect(_on_pressed)

func _on_pressed() -> void:
	PSfx.play("blip", 1.1, -6.0)
	await WeekCard.present()

func refresh() -> void:
	eve = GameState.minute >= FR.EVE_FROM
	tonight = Visits.evening_options() if GameState.minute <= FR.EVE_LAST else []
	rows = []
	if eve:
		for o in tonight:
			rows.append({"npc": str(o.npc), "short": str(o.short), "venue": "eve", "visit": true, "chat": false})
	else:
		rows = FR.around()
	visible = GameState.minutes_left_today() > 0 and (not rows.is_empty() or eve)
	var w := maxf(300.0, PAD * 2 + maxi(rows.size(), 1) * CELL + 8.0)
	custom_minimum_size = Vector2(w, H)
	size = custom_minimum_size
	pivot_offset = size * 0.5
	queue_redraw()

func kicker() -> String:
	if eve:
		return "TONIGHT · ONE EVENING VISIT"
	return "AROUND THIS " + FR.block_name(FR.block()).to_upper()

func foot() -> String:
	if eve:
		if GameState.minute > FR.EVE_LAST:
			return "Too late for visiting: folks turn in by eight."
		return "End day to go · before eight" if not rows.is_empty() else "Nobody's expecting you tonight."
	if tonight.is_empty():
		return "tap for everyone's week"
	var bits: Array = []
	for o in tonight:
		bits.append("%s (%s)" % [str(o.name), str(o.short)])
	return "Tonight: " + ", ".join(bits)

func _draw() -> void:
	var r := Rect2(Vector2(3, 4), size - Vector2(6, 8))
	Palette.draw_paper(self, r, 61, Palette.PAPER_LIGHT, {"amp": 2.2, "shadow": 1.2})
	draw_rect(Rect2(size.x * 0.5 - 26, -2, 52, 14), Color(Palette.MANILA, 0.8))
	draw_string(Palette.font_ui_black, Vector2(PAD + 4, 26), kicker(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 30, 13, Palette.INK_SOFT)
	if eve and rows.is_empty():
		draw_string(Palette.font_hand, Vector2(PAD + 4, 70), foot(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 30, 22, Palette.INK)
		return
	for i in rows.size():
		var it: Dictionary = rows[i]
		var npc := str(it.npc)
		var cx := PAD + 4 + CELL * 0.5 + i * CELL
		var c := Vector2(cx, 58)
		var away := str(it.venue) == ""
		if not away:
			draw_circle(c + Vector2(0, 3), 25, Color(Palette.BRASS, 0.35))
		PA.draw_cameo(self, c, 18, 21, npc, "smile", away, Color("#efe3cc"), 1.15)
		if eve:
			draw_circle(c + Vector2(18, -15), 10, Palette.NIGHT)
			HubGlyphs.draw(self, "moon", c + Vector2(18, -15), 13, Palette.BRASS_LIGHT)
		elif bool(it.get("visit", false)) and not away:
			_mug(c + Vector2(18, -15))
		var lbl := str(it.short)
		var col := Color(PA.PENCIL, 0.85) if away else Palette.INK
		var fs := 12
		var lw := Palette.font_ui_black.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		while lw > CELL - 2 and fs > 9:
			fs -= 1
			lw = Palette.font_ui_black.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(Palette.font_ui_black, Vector2(cx - lw * 0.5, 98), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	var ft := foot()
	if ft != "":
		draw_string(Palette.font_hand, Vector2(PAD + 4, H - 8), ft, HORIZONTAL_ALIGNMENT_LEFT, size.x - 30, 17, Color("#34527a"))

## A little mug: you could sit with them an hour here.
func _mug(c: Vector2) -> void:
	draw_circle(c, 10, Palette.PAPER_LIGHT)
	draw_arc(c, 10, 0, TAU, 18, Palette.PLUM, 1.6, true)
	draw_rect(Rect2(c + Vector2(-5, -4), Vector2(8, 9)), Palette.PLUM)
	draw_arc(c + Vector2(4, 0), 3.2, -PI * 0.5, PI * 0.5, 8, Palette.PLUM, 1.6, true)
	draw_line(c + Vector2(-3, -7), c + Vector2(-2, -5), Color(Palette.PLUM, 0.6), 1.2)
	draw_line(c + Vector2(0, -8), c + Vector2(1, -5), Color(Palette.PLUM, 0.6), 1.2)
