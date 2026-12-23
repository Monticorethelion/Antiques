extends Control
## P6: Ike's colour-dot price sticker. Built to read on a phone: a solid, saturated colour ring that also
## carries a pattern (yellow plain, green stripes, blue dots, pink rays) so colour-tag days work for every
## eye, and a white centre with the price in bold marker (20 px+). When the colour is on sale today the old
## price is struck through and the half price sits in a red-ringed bubble beside it.
## Also: draw_junk_dot() — the plain white cents sticker Ike slaps on worthless filler.

const TData := preload("res://scenes/venues/thrift/thrift_data.gd")
const R_OUT := 34.0
const R_IN := 22.0

var price := 0
var sale_price := 0
var col := Color("#f2c230")
var pattern := "yellow"
var tilt := 0.0
## keen_eye: a periodic sparkle sweep across this sticker (a sleeper is hiding under it).
var glint := false
var _t := 0.0

func setup(p: int, c: Color, sale := 0) -> void:
	price = p
	col = c
	sale_price = sale
	pattern = pattern_for(c)
	custom_minimum_size = Vector2(76, 76)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	tilt = randf_range(-0.22, 0.22)
	queue_redraw()

static func pattern_for(c: Color) -> String:
	for k in TData.TAG_COLORS:
		if (TData.TAG_COLORS[k] as Color).is_equal_approx(c):
			return k
	return "yellow"

func _process(delta: float) -> void:
	if glint:
		_t = PatinaSettings.loop_time(_t + delta)
		queue_redraw()

## The coloured dot itself (ring + pattern + white centre), centred on c. Used by the inspect panel too.
static func draw_dot(ci: CanvasItem, c: Vector2, r: float, color: Color, pat: String, with_centre := true) -> void:
	var ink := Color("#2a1e18")
	ci.draw_circle(c + Vector2(2, 3), r + 1.5, Color(0.23, 0.16, 0.12, 0.3))
	ci.draw_circle(c, r + 1.5, ink)
	ci.draw_circle(c, r, color)
	var dark := color.darkened(0.42)
	match pat:
		"green":
			var dir := Vector2(1, 1).normalized()
			var tan := Vector2(-1, 1).normalized()
			var o := -r
			while o <= r:
				var L := sqrt(maxf(r * r - o * o, 0.0))
				ci.draw_line(c + dir * o - tan * L, c + dir * o + tan * L, dark, r * 0.11)
				o += r * 0.3
		"blue":
			var n := 10
			for i in n:
				var a := TAU * float(i) / n
				ci.draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.82, r * 0.085, Color(1, 1, 1, 0.95))
		"pink":
			for i in 12:
				var a := TAU * float(i) / 12.0
				var d := Vector2(cos(a), sin(a))
				ci.draw_line(c + d * r * 0.68, c + d * r * 0.97, dark, r * 0.1)
		_:
			ci.draw_arc(c, r * 0.84, PI * 1.05, PI * 1.6, 10, Color(1, 1, 1, 0.5), r * 0.08)
	if with_centre:
		var ri := r * (R_IN / R_OUT)
		ci.draw_circle(c, ri + 1.2, Color(ink, 0.55))
		ci.draw_circle(c, ri, Color("#fbf7ee"))

## Ike's plain white cents sticker for junk ("50¢", "$2").
static func draw_junk_dot(ci: CanvasItem, c: Vector2, cents: int, r := 24.0) -> void:
	ci.draw_circle(c + Vector2(1.5, 2.5), r + 1, Color(0.23, 0.16, 0.12, 0.25))
	ci.draw_circle(c, r + 1.2, Color("#8c8274"))
	ci.draw_circle(c, r, Color("#f7f3ea"))
	var lab := "%d¢" % cents if cents < 100 else ("$%d" % (cents / 100) if cents % 100 == 0 else "$%.2f" % (cents / 100.0))
	var fs := int(r * (0.95 if lab.length() <= 3 else 0.8))
	var f := Palette.font_hand
	var w := f.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(f, c + Vector2(-w * 0.5, fs * 0.36), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#3b2f26"))

func _draw() -> void:
	var c := size * 0.5
	draw_set_transform(c, tilt, Vector2.ONE)
	draw_dot(self, Vector2.ZERO, R_OUT, col, pattern)
	# curled edge
	draw_colored_polygon(PackedVector2Array([Vector2(20, 22), Vector2(31, 12), Vector2(27, 27)]), col.lightened(0.4))
	var f := Palette.font_ui_black
	var t := "$%d" % price
	var fs := 24 if t.length() <= 2 else (21 if t.length() == 3 else 17)
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2(-w * 0.5, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#1e1610"))
	if sale_price > 0:
		draw_line(Vector2(-w * 0.5 - 4, 5), Vector2(w * 0.5 + 4, -6), Color("#c0392b"), 3.5)
		draw_set_transform(c + Vector2(36, -30), -0.18, Vector2.ONE)
		var s := "$%d" % sale_price
		var sw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var br := Rect2(Vector2(-sw * 0.5 - 9, -22), Vector2(sw + 18, 32))
		Palette.draw_round_rect(self, br.grow(2.5), 10, Color("#c0392b"))
		Palette.draw_round_rect(self, br, 8, Color("#fffaf0"))
		draw_string(f, Vector2(-sw * 0.5, 3), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#c0392b"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if glint:
		_draw_glint(c)

## A bright band sweeps diagonally across the sticker, then a four-point star flares on its rim.
func _draw_glint(c: Vector2) -> void:
	var cyc := fmod(_t, 1.6)
	var R := R_OUT
	var br := 0.5 + 0.5 * sin(_t * 4.0)
	draw_arc(c, R + 4.0, 0, TAU, 40, Color(1.0, 0.84, 0.35, 0.35 + 0.35 * br), 2.5 + br * 1.5)
	if cyc < 0.6:
		var k := cyc / 0.6
		var off := lerpf(-R - 8, R + 8, k)
		var dir := Vector2(1, 1).normalized()
		var tan := Vector2(-1, 1).normalized()
		var t := -7.0
		while t <= 7.0:
			var o := off + t
			if absf(o) < R:
				var L := sqrt(R * R - o * o)
				var a := (1.0 - absf(t) / 7.0) * 0.85
				draw_line(c + dir * o - tan * L, c + dir * o + tan * L, Color(1, 1, 0.92, a), 1.6)
			t += 1.5
