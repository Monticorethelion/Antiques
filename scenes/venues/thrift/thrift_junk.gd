extends RefCounted
## P6: procedural thrift-store junk — shelf fillers (mugs, vases, plate stacks...) and dig-bin clutter
## (tangled cables, yarn, paperbacks, socks...). All drawn in the house style: flat fills, two tones,
## warm-ink outlines. Everything is drawn centred on the origin; callers set the transform.

const INK := Color("#3b2a20")
const OW := 3.0

const SHELF_KINDS := ["mug", "vase", "plates", "candle", "vhs", "flowerpot", "glass", "lamp", "books"]
const BIN_KINDS := ["cable", "yarn", "sweater", "paperback", "cup", "vhs", "sock", "spatula", "car", "lid", "frame", "bag", "puzzle", "tape"]
const JUNK_COLORS := ["#c46a5a", "#6f8a6a", "#2f6f73", "#d9b24a", "#8a5a3b", "#6b4a6e", "#e6d5b5", "#7fb2d9", "#e99ab0", "#9c8f82", "#4f6b8a", "#b85c38"]

static func bin_size(kind: String) -> Vector2:
	return {"cable": Vector2(150, 110), "yarn": Vector2(92, 92), "sweater": Vector2(190, 120), "paperback": Vector2(96, 132),
		"cup": Vector2(84, 84), "vhs": Vector2(132, 76), "sock": Vector2(120, 70), "spatula": Vector2(170, 46),
		"car": Vector2(104, 60), "lid": Vector2(110, 110), "frame": Vector2(130, 106), "bag": Vector2(170, 130),
		"puzzle": Vector2(150, 104), "tape": Vector2(98, 64)}.get(kind, Vector2(100, 80))

static func _poly(ci: CanvasItem, pts: PackedVector2Array, fill: Color, w := OW) -> void:
	ci.draw_colored_polygon(pts, fill)
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, INK, w, true)

static func _rect(ci: CanvasItem, r: Rect2, fill: Color, rad := 6.0) -> void:
	Palette.draw_round_rect(ci, r.grow(OW * 0.5), rad + 1.5, INK)
	Palette.draw_round_rect(ci, r.grow(-OW * 0.5), maxf(rad - 1.5, 1.0), fill)

static func _circ(ci: CanvasItem, c: Vector2, r: float, fill: Color) -> void:
	ci.draw_circle(c, r + OW * 0.5, INK)
	ci.draw_circle(c, r - OW * 0.5, fill)

static func _ellipse(c: Vector2, rx: float, ry: float, n := 28) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / n
		p.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return p

# ------------------------------------------------------------------------------------------ shelf
## Shelf filler standing on y = 0 (its base), centred on x = 0. Returns nothing.
static func draw_shelf(ci: CanvasItem, kind: String, col: Color, s := 1.0) -> void:
	var hi := col.lightened(0.25)
	var lo := col.darkened(0.22)
	ci.draw_colored_polygon(_ellipse(Vector2(0, -2), 40 * s, 7 * s), Color(INK, 0.22))
	match kind:
		"mug":
			_rect(ci, Rect2(-24 * s, -58 * s, 48 * s, 56 * s), col, 7)
			ci.draw_arc(Vector2(26 * s, -32 * s), 13 * s, -PI / 2, PI / 2, 12, INK, 7 * s)
			ci.draw_arc(Vector2(26 * s, -32 * s), 13 * s, -PI / 2, PI / 2, 12, col, 3 * s)
			ci.draw_rect(Rect2(-18 * s, -52 * s, 8 * s, 44 * s), Color(hi, 0.6))
			ci.draw_string(Palette.font_ui_black, Vector2(-14 * s, -24 * s), "#1", HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * s), Color(Palette.PAPER, 0.85))
		"vase":
			var p := PackedVector2Array([Vector2(-14, -110), Vector2(14, -110), Vector2(12, -96), Vector2(30, -60), Vector2(26, -14),
				Vector2(16, 0), Vector2(-16, 0), Vector2(-26, -14), Vector2(-30, -60), Vector2(-12, -96)])
			for i in p.size():
				p[i] *= s
			_poly(ci, p, col)
			ci.draw_line(Vector2(-18, -66) * s, Vector2(-16, -20) * s, Color(hi, 0.7), 5 * s)
			ci.draw_line(Vector2(-27, -46) * s, Vector2(27, -46) * s, Color(lo, 0.8), 3 * s)
		"plates":
			for i in 5:
				var y := -6.0 - i * 9.0
				var e := _ellipse(Vector2(0, y * s), 44 * s, 9 * s, 24)
				_poly(ci, e, col.lightened(0.08 * (i % 2)), 2.5)
			ci.draw_arc(Vector2(0, -42 * s), 30 * s, 0, PI, 16, Color(lo, 0.6), 2.5)
		"candle":
			_rect(ci, Rect2(-10 * s, -78 * s, 20 * s, 76 * s), col, 4)
			ci.draw_line(Vector2(0, -78 * s), Vector2(0, -88 * s), INK, 3)
			_rect(ci, Rect2(-20 * s, -10 * s, 40 * s, 10 * s), Color("#c9a24a"), 3)
			ci.draw_rect(Rect2(-6 * s, -74 * s, 4 * s, 60 * s), Color(hi, 0.7))
		"vhs":
			for i in 3:
				var r := Rect2(-34 * s + i * 2, (-20 - i * 20) * s, 68 * s, 18 * s)
				_rect(ci, r, Color("#2a2a2e") if i != 1 else col, 3)
				ci.draw_rect(Rect2(r.position + Vector2(8 * s, 5 * s), Vector2(32 * s, 7 * s)), Color(Palette.PAPER, 0.85))
		"flowerpot":
			_poly(ci, PackedVector2Array([Vector2(-26, -40) * s, Vector2(26, -40) * s, Vector2(19, 0) * s, Vector2(-19, 0) * s]), Color("#b85c38"))
			for i in 5:
				var a := -PI / 2 + (i - 2) * 0.42
				var tip := Vector2(cos(a), sin(a)) * 62 * s + Vector2(0, -40 * s)
				ci.draw_line(Vector2(0, -40 * s), tip, Color("#4f7a56"), 4 * s)
				_circ(ci, tip, 11 * s, col if i % 2 == 0 else hi)
				ci.draw_circle(tip, 4 * s, Color("#e8c44a"))
		"glass":
			for i in 2:
				var x := (-18 + i * 30) * s
				var p := PackedVector2Array([Vector2(x - 14 * s, -64 * s), Vector2(x + 14 * s, -64 * s), Vector2(x + 10 * s, 0), Vector2(x - 10 * s, 0)])
				ci.draw_colored_polygon(p, Color(col.lightened(0.4), 0.55))
				var cl := p.duplicate()
				cl.append(p[0])
				ci.draw_polyline(cl, INK, 2.5, true)
				ci.draw_line(Vector2(x - 8 * s, -56 * s), Vector2(x - 6 * s, -10 * s), Color(1, 1, 1, 0.7), 3 * s)
		"lamp":
			ci.draw_line(Vector2(0, -8 * s), Vector2(0, -70 * s), INK, 6 * s)
			ci.draw_line(Vector2(0, -8 * s), Vector2(0, -70 * s), Color("#c9a24a"), 3 * s)
			_rect(ci, Rect2(-22 * s, -12 * s, 44 * s, 12 * s), Color("#c9a24a"), 4)
			_poly(ci, PackedVector2Array([Vector2(-20, -112) * s, Vector2(20, -112) * s, Vector2(36, -68) * s, Vector2(-36, -68) * s]), col)
			ci.draw_line(Vector2(-30, -74) * s, Vector2(30, -74) * s, Color(lo, 0.7), 3 * s)
		"books":
			var cols := [col, Color("#6b4a6e"), Color("#2f6f73"), Color("#d9b24a")]
			var x := -40.0
			for i in 4:
				var w := 14.0 + (i * 7) % 9
				var h := 64.0 + (i * 13) % 26
				_rect(ci, Rect2(x * s, -h * s, w * s, h * s), cols[i], 2)
				ci.draw_line(Vector2((x + 2) * s, -h * s + 10 * s), Vector2((x + w - 2) * s, -h * s + 10 * s), Color(Palette.PAPER, 0.6), 2)
				x += w + 1

# ------------------------------------------------------------------------------------------ bin
## Dig-bin clutter, drawn centred on the origin within bin_size(kind).
static func draw_bin(ci: CanvasItem, kind: String, col: Color, seed := 0) -> void:
	var sz := bin_size(kind)
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var hi := col.lightened(0.25)
	var lo := col.darkened(0.25)
	match kind:
		"cable":
			var r := RandomNumberGenerator.new()
			r.seed = seed
			var pts := PackedVector2Array()
			for i in 26:
				pts.append(Vector2(r.randf_range(-hx + 10, hx - 10), r.randf_range(-hy + 10, hy - 10)))
			var curve := PackedVector2Array()
			for i in pts.size() - 1:
				for k in 6:
					curve.append(pts[i].lerp(pts[i + 1], k / 6.0) + Vector2(sin(k * 1.3 + i) * 6, cos(k * 1.1 + i) * 6))
			ci.draw_polyline(curve, INK, 8, true)
			ci.draw_polyline(curve, Color("#2a2a2e") if col.v > 0.5 else col, 4.5, true)
			_rect(ci, Rect2(pts[0] - Vector2(10, 7), Vector2(22, 14)), Color("#e6d5b5"), 2)
		"yarn":
			_circ(ci, Vector2.ZERO, hx - 4, col)
			for i in 6:
				var a := float(i) * 0.6
				ci.draw_arc(Vector2(cos(a) * 8, sin(a) * 6), hx - 14 - i * 3, a, a + 2.4, 14, lo, 2.5)
			ci.draw_line(Vector2(hx - 10, 8), Vector2(hx + 30, 30), INK, 4)
			ci.draw_line(Vector2(hx - 10, 8), Vector2(hx + 30, 30), col, 2)
		"sweater":
			var p := PackedVector2Array([Vector2(-hx, -hy + 22), Vector2(-hx + 40, -hy), Vector2(-14, -hy + 6), Vector2(14, -hy + 6),
				Vector2(hx - 40, -hy), Vector2(hx, -hy + 22), Vector2(hx - 18, hy - 30), Vector2(hx - 44, -4), Vector2(hx - 40, hy),
				Vector2(-hx + 40, hy), Vector2(-hx + 44, -4), Vector2(-hx + 18, hy - 30)])
			_poly(ci, p, col)
			for i in 4:
				ci.draw_line(Vector2(-hx + 46, hy - 6 - i * 5), Vector2(hx - 46, hy - 6 - i * 5), Color(lo, 0.7), 2)
			for i in 5:
				var y := -hy + 26 + i * 15
				ci.draw_line(Vector2(-hx + 50, y), Vector2(hx - 50, y), Color(hi, 0.5), 3)
		"paperback":
			_rect(ci, Rect2(-hx, -hy, sz.x, sz.y), col, 4)
			ci.draw_rect(Rect2(-hx + 10, -hy + 14, sz.x - 20, 34), Color(Palette.PAPER, 0.88))
			ci.draw_line(Vector2(-hx + 16, -hy + 24), Vector2(hx - 18, -hy + 24), Color(INK, 0.6), 3)
			ci.draw_line(Vector2(-hx + 16, -hy + 36), Vector2(hx - 34, -hy + 36), Color(INK, 0.45), 2)
			_circ(ci, Vector2(0, 22), 20, hi)
			ci.draw_line(Vector2(-hx + 4, -hy), Vector2(-hx + 4, hy), Color(lo, 0.8), 4)
		"cup":
			_poly(ci, PackedVector2Array([Vector2(-hx + 4, -hy + 8), Vector2(hx - 4, -hy + 8), Vector2(hx - 16, hy - 2), Vector2(-hx + 16, hy - 2)]), col)
			ci.draw_colored_polygon(_ellipse(Vector2(0, -hy + 8), hx - 4, 10), lo)
			ci.draw_polyline(_ellipse(Vector2(0, -hy + 8), hx - 4, 10, 24) + PackedVector2Array([Vector2(hx - 4, -hy + 8)]), INK, 2.5)
			ci.draw_line(Vector2(-hx + 14, -hy + 22), Vector2(-hx + 22, hy - 10), Color(hi, 0.8), 4)
		"vhs":
			_rect(ci, Rect2(-hx, -hy, sz.x, sz.y), Color("#26262b"), 5)
			ci.draw_rect(Rect2(-hx + 14, -hy + 10, sz.x - 28, 22), Color(Palette.PAPER, 0.9))
			ci.draw_rect(Rect2(-hx + 14, -hy + 10, 18, 22), col)
			_circ(ci, Vector2(-26, 14), 12, Color("#55555c"))
			_circ(ci, Vector2(26, 14), 12, Color("#55555c"))
		"sock":
			var p := PackedVector2Array([Vector2(-hx, -hy), Vector2(-hx + 50, -hy), Vector2(-hx + 56, 0), Vector2(hx - 20, -4),
				Vector2(hx, 10), Vector2(hx - 14, hy), Vector2(-hx + 30, hy), Vector2(-hx + 4, 6)])
			_poly(ci, p, col)
			ci.draw_rect(Rect2(-hx + 2, -hy + 4, 52, 10), Color(hi, 0.9))
			ci.draw_line(Vector2(-hx + 4, -hy + 22), Vector2(-hx + 54, -hy + 22), Color(lo, 0.7), 3)
		"spatula":
			_rect(ci, Rect2(-hx, -7, sz.x - 56, 14), Color("#8a5a3b"), 6)
			_rect(ci, Rect2(hx - 62, -hy + 2, 60, sz.y - 4), col, 6)
			for i in 3:
				ci.draw_line(Vector2(hx - 48 + i * 16, -hy + 10), Vector2(hx - 48 + i * 16, hy - 10), Color(lo, 0.9), 3)
		"car":
			_rect(ci, Rect2(-hx, -6, sz.x, 26), col, 8)
			_poly(ci, PackedVector2Array([Vector2(-hx + 22, -6), Vector2(-hx + 36, -hy + 4), Vector2(hx - 34, -hy + 4), Vector2(hx - 18, -6)]), hi)
			ci.draw_rect(Rect2(-hx + 38, -hy + 10, 22, 14), Color("#bfe0ea"))
			ci.draw_rect(Rect2(4, -hy + 10, 22, 14), Color("#bfe0ea"))
			_circ(ci, Vector2(-hx + 26, 22), 10, Color("#2a2a2e"))
			_circ(ci, Vector2(hx - 26, 22), 10, Color("#2a2a2e"))
		"lid":
			_circ(ci, Vector2.ZERO, hx - 4, col)
			ci.draw_arc(Vector2.ZERO, hx - 18, 0, TAU, 32, Color(lo, 0.7), 3)
			_rect(ci, Rect2(-18, -8, 36, 16), lo, 6)
			ci.draw_arc(Vector2(-6, -8), hx - 12, PI * 1.1, PI * 1.45, 10, Color(1, 1, 1, 0.5), 4)
		"frame":
			_rect(ci, Rect2(-hx, -hy, sz.x, sz.y), Color("#c9a24a"), 3)
			ci.draw_rect(Rect2(-hx + 14, -hy + 14, sz.x - 28, sz.y - 28), Color("#d8e2e0"))
			ci.draw_rect(Rect2(-hx + 14, -hy + 14, sz.x - 28, sz.y - 28), INK, false, 2)
			ci.draw_line(Vector2(-hx + 20, hy - 20), Vector2(hx - 20, -hy + 20), Color(1, 1, 1, 0.7), 3)
			ci.draw_line(Vector2(-hx + 40, hy - 20), Vector2(hx - 20, -hy + 40), Color(1, 1, 1, 0.5), 2)
		"bag":
			var p := PackedVector2Array([Vector2(-hx + 10, -hy + 30), Vector2(-hx + 30, -hy + 4), Vector2(-hx + 50, -hy + 26),
				Vector2(hx - 50, -hy + 26), Vector2(hx - 30, -hy + 4), Vector2(hx - 10, -hy + 30), Vector2(hx - 4, hy - 8), Vector2(-hx + 4, hy - 8)])
			ci.draw_colored_polygon(p, Color(1, 1, 1, 0.75))
			var cl := p.duplicate()
			cl.append(p[0])
			ci.draw_polyline(cl, INK, 2.5, true)
			ci.draw_string(Palette.font_ui_black, Vector2(-34, 22), "THANK", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(col, 0.9))
			ci.draw_string(Palette.font_ui_black, Vector2(-24, 42), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(col, 0.9))
			for i in 3:
				ci.draw_line(Vector2(-hx + 20 + i * 40, -hy + 40), Vector2(-hx + 30 + i * 44, hy - 14), Color(INK, 0.15), 2)
		"puzzle":
			_rect(ci, Rect2(-hx, -hy, sz.x, sz.y), col, 5)
			ci.draw_rect(Rect2(-hx + 10, -hy + 10, sz.x - 20, sz.y - 34), Color("#9cc3d6"))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-hx + 10, hy - 24), Vector2(-20, -10), Vector2(10, hy - 24)]), Color("#6f8a6a"))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-20, hy - 24), Vector2(30, -20), Vector2(hx - 10, hy - 24)]), Color("#4f7a56"))
			ci.draw_string(Palette.font_ui_black, Vector2(-hx + 12, hy - 7), "1000 PCS", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.PAPER)
		"tape":
			_rect(ci, Rect2(-hx, -hy, sz.x, sz.y), Color("#e6d5b5"), 4)
			ci.draw_rect(Rect2(-hx + 8, -hy + 8, sz.x - 16, 14), col)
			_circ(ci, Vector2(-20, 10), 10, Color("#2a2a2e"))
			_circ(ci, Vector2(20, 10), 10, Color("#2a2a2e"))
			ci.draw_rect(Rect2(-12, 4, 24, 12), Color("#55555c"))
