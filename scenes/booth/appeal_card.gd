extends Control
## Booth appeal card (left of the booth): a brass rosette gauge with the 0-100 score and a word.
## Tapping it opens the breakdown.

signal tapped()

const BL := preload("res://scenes/booth/booth_logic.gd")

var data: Dictionary = {}
var shown := 0.0
var _bump := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	refresh(true)

func refresh(instant := false) -> void:
	var old := int(data.get("score", -1))
	data = BL.appeal()
	if instant:
		shown = float(data.score)
	elif old != int(data.score):
		_bump = 1.0
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_bump = 0.6
		PSfx.play("click")
		tapped.emit()
		accept_event()

func _process(delta: float) -> void:
	var target := float(data.get("score", 0))
	if absf(shown - target) > 0.05 or _bump > 0.0:
		shown = lerpf(shown, target, minf(1.0, delta * 5.0))
		_bump = maxf(0.0, _bump - delta * 2.0)
		queue_redraw()

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	Palette.draw_paper(self, r, 77, Palette.PAPER, {"amp": 2.5})
	var tight := size.y < 160.0
	# brass pin
	draw_circle(Vector2(size.x * 0.5, 8), 7, Palette.BRASS_DARK)
	draw_circle(Vector2(size.x * 0.5 - 1, 7), 4, Palette.BRASS_LIGHT)
	draw_string(Palette.font_ui_black, Vector2(0, 28 if tight else 34), "BOOTH APPEAL", HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Palette.INK_SOFT)
	# rosette gauge
	var c := Vector2(size.x * 0.5, 74 if tight else 96)
	var gr := 29.0 if tight else 46.0
	var gk := gr / 46.0
	var rad := gr * (1.0 + 0.06 * sin(_bump * PI))
	for i in 16:
		var a := TAU * i / 16.0
		draw_circle(c + Vector2(cos(a), sin(a)) * (rad + 4 * gk), 9 * gk, Palette.BRASS_DARK if i % 2 else Palette.BRASS)
	draw_circle(c, rad + 2, Palette.INK)
	draw_circle(c, rad, Palette.PAPER_LIGHT)
	var frac := clampf(shown / 100.0, 0.0, 1.0)
	var col := _score_col(int(round(shown)))
	draw_arc(c, rad - 8 * gk, -PI * 0.5, -PI * 0.5 + TAU, 48, Color(Palette.INK, 0.1), 9 * gk, true)
	if frac > 0.001:
		draw_arc(c, rad - 8 * gk, -PI * 0.5, -PI * 0.5 + TAU * frac, 48, col, 9 * gk, true)
	draw_string(Palette.font_title_black, c + Vector2(-50, 9 if tight else 14), str(int(round(shown))), HORIZONTAL_ALIGNMENT_CENTER, 100, 25 if tight else 38, Palette.INK)
	draw_string(Palette.font_title_italic, Vector2(0, 132 if tight else 172), BL.appeal_word(int(data.get("score", 0))), HORIZONTAL_ALIGNMENT_CENTER, size.x, 21 if tight else 24, col.darkened(0.25))

## The card's freshness rows: [[label, points, colour], ...] ("4 new" "+8"; "3 stale" "−8").
static func fresh_chips(fr: Dictionary) -> Array:
	var out: Array = []
	if int(fr.get("fresh", 0)) > 0:
		out.append(["%d new arrival%s" % [int(fr.fresh), "" if int(fr.fresh) == 1 else "s"], "+%d" % int(fr.get("bonus", 0)), Palette.TEAL])
	if int(fr.get("stale", 0)) > 0:
		out.append(["%d stale piece%s" % [int(fr.stale), "" if int(fr.stale) == 1 else "s"], "−%d" % int(fr.get("penalty", 0)), STALE_COL])
	return out

const STALE_COL := Color("#8a6f5c")

static func _score_col(s: int) -> Color:
	if s >= 70:
		return Palette.MONEY
	if s >= 45:
		return Palette.BRASS_DARK
	return Palette.ROSE
