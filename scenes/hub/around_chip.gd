extends Button
## Rework step 13: "who's around", a paper slip on the hub map's bottom edge for the current time block.
## Kicker "AROUND THIS MORNING" / "THIS AFTERNOON" (from 1 PM), then a cameo for each friend you've met
## with where they are under it ("Sorting", "Phone", "Office"; a long word goes to two lines, never
## shrinks). A friend somewhere you can drop in sits on a brass dot; one you could sit with for an hour
## right now (FR.around's visit: not already today, an hour left, not mid-shift) has a little mug; one
## who's somewhere you can't go (doing the books, a day off) is faded with the place in pencil. A
## pencilled foot says who's expecting you this evening and when to set off ("Tonight: Dot (Diner) · go
## 4-6 PM"), or why not (Visits.evening_block: too late, the rent first, a story evening).
## Tap it for the week card (week_card.gd): everyone's week, morning / afternoon / evening.

const FR := preload("res://autoload/friendship.gd")
const PA := preload("res://scenes/notebook/people_art.gd")
const Visits := preload("res://scenes/hub/visits.gd")
const WeekCard := preload("res://scenes/hub/week_card.gd")

const H := 132.0
const CELL := 78.0
const PAD := 14.0
const LBL_FS := 16
const FOOT_FS := 18

var rows: Array = []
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
	tonight = FR.evening_options()
	rows = FR.around()
	visible = GameState.minutes_left_today() > 0 and not rows.is_empty()
	var fw := Palette.font_hand.get_string_size(foot(), HORIZONTAL_ALIGNMENT_LEFT, -1, FOOT_FS).x + PAD * 2 + 12.0
	var w := clampf(maxf(PAD * 2 + maxi(rows.size(), 1) * CELL + 8.0, fw), 320.0, 640.0)
	custom_minimum_size = Vector2(w, H)
	size = custom_minimum_size
	pivot_offset = size * 0.5
	queue_redraw()

func kicker() -> String:
	return "AROUND THIS " + FR.block_name(FR.block()).to_upper()

## The pencilled foot: tonight's evening visit, when to set off, or why not (the ledger's reasons).
func foot() -> String:
	var bl := Visits.evening_block()
	match bl:
		"story":
			return "Tonight: you've somewhere to be."
		"done":
			return "Tonight's visit's made."
		"rent":
			return "Tonight: the rent first. Tap for the week."
		"none", "over":
			return "Nobody tonight · tap for everyone's week"
	var bits: Array = []
	for o in tonight:
		bits.append("%s (%s)" % [str(o.name), str(o.short)])
	if bl == "late":
		return "Too late to set off tonight (go by six)"
	return "Tonight: %s · go 4-6 PM" % ", ".join(bits)

func _draw() -> void:
	var r := Rect2(Vector2(3, 4), size - Vector2(6, 8))
	Palette.draw_paper(self, r, 61, Palette.PAPER_LIGHT, {"amp": 2.2, "shadow": 1.2})
	draw_rect(Rect2(size.x * 0.5 - 26, -2, 52, 14), Color(Palette.MANILA, 0.8))
	draw_string(Palette.font_ui_black, Vector2(PAD + 4, 24), kicker(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 30, ScreenFit.text_size(Palette.font_ui_black, kicker(), 186.0, 14), Palette.INK_SOFT)
	for i in rows.size():
		var it: Dictionary = rows[i]
		var npc := str(it.npc)
		var cx := PAD + 4 + CELL * 0.5 + i * CELL
		var c := Vector2(cx, 56)
		var away := str(it.venue) == ""
		if not away:
			draw_circle(c + Vector2(0, 3), 27, Color(Palette.BRASS, 0.35))
		PA.draw_cameo(self, c, 20, 23, npc, "smile", away, Color("#efe3cc"), 1.15)
		if bool(it.get("visit", false)) and not away:
			_mug(c + Vector2(22, -13))
		var col := Color(PA.PENCIL, 0.85) if away else Palette.INK
		# the place: one line, or two (split at a space) rather than a smaller size
		var lines := _two_lines(str(it.short), CELL - 4.0)
		var ly := 99.0 if lines.size() == 1 else 92.0
		for ln in lines:
			var lw := Palette.font_ui_black.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, LBL_FS).x
			draw_string(Palette.font_ui_black, Vector2(cx - lw * 0.5, ly), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, LBL_FS, col)
			ly += 14.0
	var ft := foot()
	if ft != "":
		draw_string(Palette.font_hand, Vector2(PAD + 4, H - 11), ft, HORIZONTAL_ALIGNMENT_LEFT, size.x - 30, FOOT_FS, Color("#34527a"))

## Splits a label at its middle space when it's wider than w (one line otherwise).
func _two_lines(t: String, w: float) -> Array:
	if Palette.font_ui_black.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, LBL_FS).x <= w or not t.contains(" "):
		return [t]
	var words := t.split(" ")
	var best := 1
	var best_d := 1 << 30
	for i in range(1, words.size()):
		var a := " ".join(words.slice(0, i))
		var b := " ".join(words.slice(i))
		var dd: int = absi(a.length() - b.length())
		if dd < best_d:
			best_d = dd
			best = i
	return [" ".join(words.slice(0, best)), " ".join(words.slice(best))]

## A little mug: you could sit with them an hour here.
func _mug(c: Vector2) -> void:
	draw_circle(c, 13, Palette.PAPER_LIGHT)
	draw_arc(c, 13, 0, TAU, 20, Palette.PLUM, 1.8, true)
	draw_rect(Rect2(c + Vector2(-6, -5), Vector2(10, 11)), Palette.PLUM)
	draw_arc(c + Vector2(5, 0), 3.8, -PI * 0.5, PI * 0.5, 8, Palette.PLUM, 1.8, true)
	draw_line(c + Vector2(-4, -9), c + Vector2(-3, -6), Color(Palette.PLUM, 0.6), 1.4)
	draw_line(c + Vector2(0, -10), c + Vector2(1, -6), Color(Palette.PLUM, 0.6), 1.4)
