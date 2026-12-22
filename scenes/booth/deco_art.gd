extends RefCounted
## Draws the decorations the player unlocks (deco.gd). Room pieces are in inches with up as minus y, like booth_style.gd
## (which calls these); price tags are in screen pixels.

static func _h(a: float, b := 0.0) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0)

static func _oval(c: Vector2, r: Vector2, n := 24, rot := 0.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		p.append(c + Vector2(cos(TAU * i / n) * r.x, sin(TAU * i / n) * r.y).rotated(rot))
	return p

static func _star(c: Vector2, r: float, rot := 0.0, inner := 0.45) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 10:
		p.append(c + Vector2.from_angle(-PI * 0.5 + rot + i * PI / 5.0) * (r if i % 2 == 0 else r * inner))
	return p

static func _fill(ci: CanvasItem, p: PackedVector2Array, col: Color, ink := 0.0) -> void:
	ci.draw_colored_polygon(p, col)
	if ink > 0.0:
		var q := p.duplicate()
		q.append(p[0])
		ci.draw_polyline(q, Palette.INK, ink, true)

static func _box(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, col: Color, ink := 0.4) -> void:
	_fill(ci, PackedVector2Array([Vector2(x0, -y0), Vector2(x1, -y0), Vector2(x1, -y1), Vector2(x0, -y1)]), col, ink)

static func _leaf(ci: CanvasItem, at: Vector2, dir: Vector2, w: float, col: Color, ink := 0.0) -> void:
	var n := dir.orthogonal().normalized() * w
	_fill(ci, PackedVector2Array([at, at + dir * 0.35 + n, at + dir * 0.7 + n * 0.7, at + dir, at + dir * 0.7 - n * 0.7, at + dir * 0.35 - n]), col, ink)

# ============================================================================================ walls
## Paper over a wall w wide and h high, its foot at y = 0. c: the entry's colors, the first already painted.
static func wall(ci: CanvasItem, how: String, c: Array, w: float, h: float) -> void:
	var a := Color(str(c[0]))
	var b := Color(str(c[1]))
	var row := 0
	match how:
		"gingham":
			var x := 0.0
			while x < w:
				ci.draw_rect(Rect2(x, -h, minf(3.0, w - x), h), Color(b, 0.45))
				x += 6.0
			var y := 0.0
			while y < h:
				ci.draw_rect(Rect2(0, -minf(h, y + 3.0), w, minf(3.0, h - y)), Color(b, 0.45))
				y += 6.0
		"fern":
			var y := 9.0
			while y < h - 6.0:
				var x := 6.0 + 8.0 * (row % 2)
				while x < w - 4.0:
					ci.draw_arc(Vector2(x + 14.0, -y), 15.3, PI - 0.4, PI + 0.4, 6, Color(str(c[2])), 0.45, true)
					for k in 6:
						var o := Vector2(x - 1.2 + 0.1 * k * (5 - k) * 0.25, -y + 4.4 - k * 1.9)
						var l := 4.0 - k * 0.5
						for s in [-1.0, 1.0]:
							_leaf(ci, o, Vector2(s * l, -l * 0.45), 0.62, b)
					x += 16.0
				y += 14.5
				row += 1
		"harlequin":
			var dw := w / maxf(1.0, roundf(w / 11.0))
			var dh := h / maxf(1.0, roundf(h / 18.0))
			var y := 0.0
			while y < h - 1.0:
				for i in int(roundf(w / dw)):
					var m := Vector2((i + 0.5) * dw, -y - dh * 0.5)
					var col := Color(str(c[1 + (i + row) % 2]), 0.42)
					ci.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -dh * 0.5), m + Vector2(dw * 0.5, 0), m + Vector2(0, dh * 0.5), m + Vector2(-dw * 0.5, 0)]), col)
					ci.draw_circle(m + Vector2(0, dh * 0.5), 0.5, Color("#b98f3c"))
				y += dh
				row += 1
		"cherry":
			var y := 8.0
			while y < h - 5.0:
				var x := 6.0 + 6.5 * (row % 2)
				while x < w - 4.0:
					var t := Vector2(x + 0.6, -y - 4.4)
					for s in [Vector2(-1.7, 0), Vector2(1.6, 0.8)]:
						ci.draw_line(t, Vector2(x, -y) + s, Color(str(c[2])), 0.4, true)
						ci.draw_circle(Vector2(x, -y) + s + Vector2(0, 1.0), 1.45, b)
						ci.draw_circle(Vector2(x, -y) + s + Vector2(-0.45, 0.6), 0.4, Color(1, 1, 1, 0.6))
					_leaf(ci, t, Vector2(3.4, -0.7), 0.8, Color(str(c[2])))
					x += 13.0
				y += 11.0
				row += 1
		"ship":
			var y := 11.0
			while y < h - 7.0:
				var x := 9.0 + 10.0 * (row % 2)
				while x < w - 7.0:
					var o := Vector2(x, -y)
					var c2 := Color(str(c[2]))
					_fill(ci, PackedVector2Array([o + Vector2(-5, 1), o + Vector2(5, 1), o + Vector2(3.8, 3.4), o + Vector2(-4, 3.4)]), b)
					ci.draw_rect(Rect2(o + Vector2(-3.4, -1.4), Vector2(6.4, 2.1)), c2)
					ci.draw_rect(Rect2(o + Vector2(-2.4, -3.0), Vector2(4.2, 1.3)), c2)
					for s in [-1.4, 0.8]:
						ci.draw_rect(Rect2(o + Vector2(s, -5.6), Vector2(0.8, 2.6)), b)
					ci.draw_arc(o + Vector2(5.2, 1.2), 1.7, 0, TAU, 12, b, 0.5, true)
					for k in 3:
						ci.draw_arc(o + Vector2(-4.0 + k * 4.0, 5.6), 2.0, PI * 1.15, PI * 1.85, 6, Color(c2, 0.8), 0.4, true)
					x += 20.0
				y += 15.0
				row += 1
		"barn":
			var x := 0.0
			while x < w:
				var pw := minf(5.0 + 2.6 * _h(row), w - x)
				ci.draw_rect(Rect2(x, -h, pw, h), a.lerp(b, _h(row, 3.0) * 0.7).lightened(0.12 * _h(row, 8.0)))
				for k in 3:
					var gx := x + pw * (0.2 + 0.3 * k)
					var gy := _h(row, k + 1.0) * h * 0.6
					ci.draw_line(Vector2(gx, -gy), Vector2(gx + 0.2, -minf(h, gy + h * 0.35)), Color(b.darkened(0.2), 0.45), 0.25)
				ci.draw_circle(Vector2(x + pw * 0.5, -h * (0.15 + 0.7 * _h(row, 5.0))), 0.6, Color(b.darkened(0.35), 0.7))
				ci.draw_line(Vector2(x, 0), Vector2(x, -h), Color(Palette.INK, 0.6), 0.35)
				x += pw
				row += 1
		"news":
			var cw := w / maxf(1.0, roundf(w / 17.0))
			var x := 0.0
			while x < w - 1.0:
				var y := 0.0
				while y < h - 0.5:
					var bh := minf(h - y, 15.0 + 9.0 * _h(row, 2.0))
					ci.draw_rect(Rect2(x + 0.15, -y - bh + 0.15, cw - 0.3, bh - 0.3), a.darkened(0.09 * _h(row)))
					ci.draw_rect(Rect2(x + 0.15, -y - bh + 0.15, cw - 0.3, bh - 0.3), Color(b, 0.45), false, 0.2)
					if bh > 6.0:
						ci.draw_rect(Rect2(x + 1.5, -y - bh + 1.6, cw - 3.0, 1.3), Color(b.darkened(0.35), 0.75))
						if row % 3 == 0 and bh > 12.0:
							ci.draw_rect(Rect2(x + 1.5, -y - bh + 4.0, cw * 0.42, 5.4), Color(b, 0.55))
						var ly := 4.4
						while ly < bh - 1.4:
							var x0 := x + 1.5 + (cw * 0.48 if row % 3 == 0 and bh > 12.0 and ly < 9.8 else 0.0)
							ci.draw_line(Vector2(x0, -y - bh + ly), Vector2(x + cw - 1.5 - 3.0 * _h(row, ly), -y - bh + ly), Color(b, 0.55), 0.3)
							ly += 1.2
					y += bh
					row += 1
				x += cw
		"toybox":
			var y := 7.0
			while y < h - 3.0:
				var x := 6.0 + 7.0 * (row % 2)
				var k := row
				while x < w - 3.0:
					var col := Color(str(c[1 + k % 4]))
					if k % 2 == 1:
						ci.draw_colored_polygon(_star(Vector2(x, -y), 2.7), col)
					else:
						ci.draw_circle(Vector2(x, -y), 1.8, col)
						ci.draw_circle(Vector2(x, -y), 0.75, a)
					x += 14.0
					k += 1
				y += 10.6
				row += 1
		"night":
			var y := 7.0
			while y < h - 4.0:
				var x := 5.0 + 8.0 * (row % 2)
				var k := row
				while x < w - 4.0:
					if k % 4 == 0:
						ci.draw_circle(Vector2(x, -y), 2.9, b)
						ci.draw_circle(Vector2(x + 1.3, -y - 0.8), 2.4, a)
					else:
						ci.draw_colored_polygon(_star(Vector2(x, -y), 1.9 if k % 2 else 1.2, k * 0.7, 0.38), b)
					if x + 6.0 < w - 1.0:
						ci.draw_circle(Vector2(x + 6.0, -y + 4.0), 0.35, b)
					x += 16.0
					k += 1
				y += 10.8
				row += 1
		"bird":
			var y := 9.0
			while y < h - 6.0:
				var x := 8.0 + 9.0 * (row % 2)
				while x < w - 6.0:
					var o := Vector2(x, -y)
					var s := 1.0 if row % 2 else -1.0
					ci.draw_line(o + Vector2(-5.5, 3.0), o + Vector2(5.5, 2.2), Color(str(c[2])), 0.4, true)
					for q in [-4.4, 3.4]:
						_leaf(ci, o + Vector2(q, 2.7), Vector2(1.6, 2.2), 0.6, Color(str(c[2])))
					_leaf(ci, o + Vector2(-2.0 * s, 0.4), Vector2(-4.0 * s, 1.0), 0.7, b.darkened(0.15))
					ci.draw_colored_polygon(_oval(o, Vector2(2.6, 1.9), 16, -0.35 * s), b)
					ci.draw_circle(o + Vector2(2.1 * s, -1.6), 1.35, b)
					ci.draw_colored_polygon(_oval(o + Vector2(1.0 * s, 0.7), Vector2(1.5, 1.0), 12), Color("#e8c9a0"))
					ci.draw_colored_polygon(PackedVector2Array([o + Vector2(3.3 * s, -1.9), o + Vector2(4.3 * s, -1.4), o + Vector2(3.3 * s, -1.1)]), Color("#b98f3c"))
					_leaf(ci, o + Vector2(0.6 * s, -0.8), Vector2(-3.4 * s, 0.9), 0.9, b.darkened(0.25))
					x += 18.0
				y += 13.0
				row += 1
		"rose":
			var g := Color(str(c[2]))
			var vx := 8.0
			while vx < w - 3.0:
				var y := 0.0
				while y < h - 4.0:
					var y2 := minf(h, y + 4.0)
					ci.draw_line(Vector2(vx + 2.4 * sin(y * 0.22 + row), -y), Vector2(vx + 2.4 * sin(y2 * 0.22 + row), -y2), Color(g, 0.9), 0.45, true)
					_leaf(ci, Vector2(vx + 2.4 * sin(y2 * 0.22 + row), -y2), Vector2(2.6 if int(y) % 8 == 0 else -2.6, -1.1), 0.75, g)
					y += 4.0
				y = 7.0 + 6.0 * (row % 2)
				while y < h - 3.5:
					var o := Vector2(vx + 2.4 * sin(y * 0.22 + row), -y)
					ci.draw_circle(o, 2.6, b)
					ci.draw_circle(o + Vector2(-0.35, -0.3), 1.8, b.lightened(0.18))
					ci.draw_circle(o + Vector2(0.15, 0.05), 0.9, b.darkened(0.12))
					y += 13.0
				vx += 14.5
				row += 1
		"deco":
			# overlapping fans, painted from the top row down
			var y := h - 6.0
			while y > -6.0:
				var x := 6.0 * (row % 2)
				while x <= w + 0.1:
					for q in [6.0, 4.4, 2.8]:
						var p := PackedVector2Array()
						for i in 13:
							var v: Vector2 = Vector2(x, -y) + Vector2.from_angle(PI + PI * i / 12.0) * q
							p.append(Vector2(clampf(v.x, 0.0, w), minf(v.y, 0.0)))
						if q == 6.0 and x > 0.0 and x < w and y > 0.5:
							ci.draw_colored_polygon(p, a.lightened(0.05 if row % 2 else 0.0))
						ci.draw_polyline(p, Color(b, 0.85), 0.38, true)
					x += 12.0
				y -= 6.0
				row += 1

# ============================================================================================ floors
## fx(x, d): a floor point, as in booth_style.gd.
static func floor(ci: CanvasItem, how: String, a: Color, b: Color, w: float, fx: Callable) -> void:
	var rows := [0.0, 0.16, 0.34, 0.56, 0.82, 1.12, 1.4]
	match how:
		"hex":
			for r in 6:
				var x := -4.0 * (r % 2)
				var k := 0
				while x < w:
					var m := func(u: float, v: float) -> Vector2: return fx.call(clampf(x + u * 8.0, 0.0, w), lerpf(rows[r], rows[r + 1], v))
					if x + 8.0 > 0.0:
						var p := PackedVector2Array([m.call(0.0, 0.15), m.call(0.5, -0.15), m.call(1.0, 0.15), m.call(1.0, 0.85), m.call(0.5, 1.15), m.call(0.0, 0.85), m.call(0.0, 0.15)])
						if (k + r * 2) % 5 == 0 and x >= 0.0 and x + 8.0 <= w and r > 0 and r < 5:
							ci.draw_colored_polygon(p, Color(b, 0.75))
						ci.draw_polyline(p, Color(b.darkened(0.15), 0.8), 0.3, true)
					x += 8.0
					k += 1
		"herring":
			for r in 6:
				var x := 0.0
				var k := 0
				while x < w - 0.1:
					var x1 := minf(w, x + 7.0)
					var up := (k % 2) == 0
					var p := PackedVector2Array([fx.call(x, rows[r] if up else rows[r + 1]), fx.call(x1, rows[r + 1] if up else rows[r])])
					ci.draw_line(p[0], p[1], Color(b.darkened(0.25), 0.75), 0.35, true)
					var md: float = (rows[r] + rows[r + 1]) * 0.5
					ci.draw_line(fx.call(x, md if up else rows[r + 1]), fx.call((x + x1) * 0.5, rows[r + 1] if up else md), Color(b.darkened(0.25), 0.55), 0.3, true)
					ci.draw_line(fx.call((x + x1) * 0.5, rows[r] if up else md), fx.call(x1, md if up else rows[r]), Color(b.darkened(0.25), 0.55), 0.3, true)
					if up:
						ci.draw_colored_polygon(PackedVector2Array([fx.call(x, rows[r]), fx.call(x1, rows[r + 1]), fx.call(x, rows[r + 1])]), Color(b, 0.22))
					x += 7.0
					k += 1

# ============================================================================================ rugs
static func rug(ci: CanvasItem, how: String, a: Color, b: Color, cx: float, half: float) -> void:
	var o := Vector2(cx, 12.5)
	match how:
		"blooms":
			_fill(ci, _oval(o, Vector2(half * 0.82, 8.0), 44), a.lightened(0.45), 0.45)
			_fill(ci, _oval(o, Vector2(half * 0.82 - 2.2, 6.9), 44), a, 0.3)
			for i in 9:
				var u := (i - 4) / 4.0
				var p := o + Vector2(u * half * 0.62, 2.6 * sin(i * 2.1) * (1.0 - absf(u) * 0.5))
				for s in [-1.0, 1.0]:
					_leaf(ci, p, Vector2(4.6 * s, 0.9 * s), 0.8, Color("#8ba583"))
				var c := [b, Color("#e6c27a"), Color("#efe3c8")][i % 3] as Color
				for k in 6:
					ci.draw_colored_polygon(_oval(p + Vector2(cos(TAU * k / 6.0) * 2.1, sin(TAU * k / 6.0) * 1.0), Vector2(1.35, 0.72), 10), c)
				ci.draw_colored_polygon(_oval(p, Vector2(1.2, 0.6), 10), Color("#9c4a36"))
		"star":
			_fill(ci, _oval(o, Vector2(half * 0.7, 8.2), 44), a, 0.45)
			ci.draw_polyline(_ring(_oval(o, Vector2(half * 0.7 - 2.4, 7.0), 44)), Color(b, 0.9), 0.5, true)
			var s := PackedVector2Array()
			for v in _star(Vector2.ZERO, 1.0):
				s.append(o + Vector2(v.x * half * 0.42, v.y * 5.8 + 0.3))
			_fill(ci, s, b, 0.35)
			for k in [-1.0, 1.0]:
				for q in [0.5, 0.58]:
					ci.draw_circle(o + Vector2(k * half * q, 2.0 if q < 0.55 else -1.8), 0.7, b)
		"tiger":
			# a cheerful rug in the shape of a tiger, face toward you
			for s in [-1.0, 1.0]:
				for q in [0.62, -0.42]:
					_fill(ci, _oval(o + Vector2(half * q, 5.2 * s), Vector2(6.6, 2.4), 18, 0.25 * s * signf(q)), a, 0.4)
			var tail := PackedVector2Array([o + Vector2(-half * 0.7, 0), o + Vector2(-half * 0.86, -1.6), o + Vector2(-half * 0.98, 0.6), o + Vector2(-half * 1.05, -0.8)])
			ci.draw_polyline(tail, Palette.INK, 3.0, true)
			ci.draw_polyline(tail, a, 2.2, true)
			_fill(ci, _oval(o, Vector2(half * 0.74, 5.6), 40), a, 0.45)
			for i in 7:
				var x := lerpf(-0.6, 0.3, i / 6.0) * half
				var hh := 5.6 * sqrt(1.0 - pow(x / (half * 0.74), 2.0))
				for s in [-1.0, 1.0]:
					ci.draw_colored_polygon(PackedVector2Array([o + Vector2(x - 1.3, s * hh * 0.96), o + Vector2(x + 1.3, s * hh * 0.96), o + Vector2(x + 0.3, s * hh * 0.28)]), b)
			var f := o + Vector2(half * 0.66, 0.6)
			for s in [-1.0, 1.0]:
				_fill(ci, _oval(f + Vector2(5.2 * s, -3.9), Vector2(2.2, 1.5), 14), a, 0.35)
			_fill(ci, _oval(f, Vector2(8.4, 5.0), 30), a.lightened(0.06), 0.45)
			_fill(ci, _oval(f + Vector2(0, 2.0), Vector2(4.0, 2.0), 20), Color("#f4ead7"))
			for s in [-1.0, 1.0]:
				ci.draw_circle(f + Vector2(3.0 * s, -0.8), 0.75, Palette.INK)
				for k in 2:
					ci.draw_line(f + Vector2(7.6 * s, -1.0 + k * 1.6), f + Vector2(5.4 * s, -0.6 + k * 1.2), b, 0.6, true)
			ci.draw_line(f + Vector2(0, -4.6), f + Vector2(0, -2.8), b, 0.7, true)
			_fill(ci, PackedVector2Array([f + Vector2(-1.1, 0.7), f + Vector2(1.1, 0.7), f + Vector2(0, 1.7)]), Color("#b4574a"))
			ci.draw_arc(f + Vector2(-0.9, 1.9), 0.9, 0.1, PI - 0.4, 8, Palette.INK, 0.3, true)
			ci.draw_arc(f + Vector2(0.9, 1.9), 0.9, 0.4, PI - 0.1, 8, Palette.INK, 0.3, true)

static func _ring(p: PackedVector2Array) -> PackedVector2Array:
	p.append(p[0])
	return p

# ============================================================================================ lights and garlands
## Points of a string hung in `n` swags across w, at height y (inches down from the wall's top): [[point, u in swag, swag]].
static func _swag(w: float, n: int, y: float, sag: float, per: int) -> Array:
	var out: Array = []
	for k in n:
		for i in per:
			var u := (i + 0.5) / per
			out.append([Vector2((k + u) * w / n, y + sag * 4.0 * u * (1.0 - u)), u, k])
	return out

static func _string(ci: CanvasItem, w: float, n: int, y: float, sag: float, col: Color, wd := 0.35) -> void:
	var p := PackedVector2Array()
	for i in n * 12 + 1:
		var u := fposmod(i / 12.0, 1.0)
		p.append(Vector2(i * w / (n * 12.0), y + sag * 4.0 * u * (1.0 - u)))
	ci.draw_polyline(p, col, wd, true)

static func _glow(ci: CanvasItem, c: Vector2, r: float, col: Color, a := 0.16) -> void:
	ci.draw_circle(c, r, Color(col, a * 0.6))
	ci.draw_circle(c, r * 0.6, Color(col, a))

## top: y of the wall's top edge. t: seconds (they breathe).
static func lamps(ci: CanvasItem, how: String, c: Array, w: float, top: float, t: float) -> void:
	var n := maxi(2, roundi(w / 42.0))
	match how:
		"bulbs2":
			_string(ci, w, n, top + 1.5, 6.0, Color("#2f2a26"))
			var i := 0
			for e in _swag(w, n, top + 1.5, 6.0, 6):
				var p: Vector2 = e[0]
				var col := Color(str(c[i % c.size()]))
				var a := 0.75 + 0.25 * sin(t * 1.6 + i * 1.9)
				_glow(ci, p + Vector2(0, 2.2), 5.2, col.lightened(0.2), 0.24 * a)
				ci.draw_rect(Rect2(p + Vector2(-0.55, 0), Vector2(1.1, 1.0)), Palette.BRASS_DARK)
				_fill(ci, _oval(p + Vector2(0, 2.4), Vector2(1.25, 1.65), 16), col.lightened(0.18 + 0.12 * a), 0.25)
				ci.draw_circle(p + Vector2(-0.4, 1.9), 0.35, Color(1, 1, 1, 0.8))
				i += 1
		"curtain":
			ci.draw_line(Vector2(0, top + 1.2), Vector2(w, top + 1.2), Color("#6d5442"), 0.4)
			var m := int(w / 5.0)
			for k in m:
				var x := (k + 0.5) * w / m
				var ln := 20.0 + 20.0 * _h(k, 4.0)
				ci.draw_line(Vector2(x, top + 1.2), Vector2(x, top + ln), Color("#f4e2b8", 0.35), 0.18)
				var y := 4.0 + 3.0 * _h(k)
				var j := 0
				while y < ln:
					var a := 0.55 + 0.45 * sin(t * (1.1 + _h(k, j)) + k * 2.3 + j * 1.7)
					ci.draw_circle(Vector2(x, top + y), 1.3, Color(1, 0.85, 0.5, 0.2 * a))
					ci.draw_circle(Vector2(x, top + y), 0.45, Color(1, 0.93, 0.72, 0.45 + 0.55 * a))
					y += 4.6
					j += 1
		"candle":
			for k in maxi(3, int(w / 30.0)):
				var mm := maxi(3, int(w / 30.0))
				var x := (k + 0.5) * w / mm
				var o := Vector2(x, top + 6.0 + 4.0 * (k % 2))
				var a := 0.85 + 0.15 * sin(t * 5.0 + k * 2.0) * sin(t * 2.3 + k)
				ci.draw_line(Vector2(x, top), o, Palette.INK, 0.25)
				_glow(ci, o + Vector2(0, 5.0), 12.0, Color("#ffd98a"), 0.2 * a)
				_fill(ci, PackedVector2Array([o + Vector2(0, -0.6), o + Vector2(3.2, 1.8), o + Vector2(-3.2, 1.8)]), Color("#5b4632"), 0.35)
				_fill(ci, PackedVector2Array([o + Vector2(-2.7, 1.8), o + Vector2(2.7, 1.8), o + Vector2(3.0, 8.8), o + Vector2(-3.0, 8.8)]), Color(1, 0.93, 0.74, 0.6), 0.35)
				ci.draw_rect(Rect2(o + Vector2(-0.9, 5.4), Vector2(1.8, 3.2)), Color("#fbf3dc"))
				ci.draw_colored_polygon(_oval(o + Vector2(0.1 * sin(t * 4.0 + k), 4.2), Vector2(0.65, 1.3 * a), 12), Color("#ffb347"))
				ci.draw_line(o + Vector2(0, 1.8), o + Vector2(0, 3.0), Color(Palette.INK, 0.4), 0.2)
				for s in [-1.3, 1.3]:
					ci.draw_line(o + Vector2(s, 1.8), o + Vector2(s * 1.1, 8.8), Color("#5b4632"), 0.35)
				_fill(ci, PackedVector2Array([o + Vector2(-3.4, 8.8), o + Vector2(3.4, 8.8), o + Vector2(3.0, 10.0), o + Vector2(-3.0, 10.0)]), Color("#5b4632"), 0.35)
		"globes":
			var m := maxi(3, int(w / 26.0))
			for k in m:
				var x := (k + 0.5) * w / m
				var o := Vector2(x, top + [8.0, 13.0, 10.0][k % 3])
				var r := [4.2, 3.2, 3.7][k % 3] as float
				ci.draw_line(Vector2(x, top), o, Palette.BRASS_DARK, 0.4)
				_glow(ci, o, r * 3.0, Color("#fff0cc"), 0.16 + 0.02 * sin(t * 1.3 + k))
				ci.draw_rect(Rect2(o + Vector2(-1.0, -r - 1.0), Vector2(2.0, 1.4)), Palette.BRASS)
				_fill(ci, _oval(o, Vector2(r, r), 28), Color(1.0, 0.98, 0.9, 0.92), 0.35)
				ci.draw_circle(o, r * 0.55, Color(1.0, 0.92, 0.68, 0.7))
				ci.draw_arc(o, r * 0.75, PI * 1.05, PI * 1.45, 8, Color(1, 1, 1, 0.95), 0.6, true)
		"edison":
			var m := maxi(4, int(w / 20.0))
			ci.draw_line(Vector2(3, top + 2.4), Vector2(w - 3, top + 2.4), Palette.INK, 1.5)
			ci.draw_line(Vector2(3, top + 2.4), Vector2(w - 3, top + 2.4), Color("#7c7a72"), 0.8)
			for k in m:
				var x := (k + 0.5) * w / m
				var o := Vector2(x, top + 9.0 + 2.5 * (k % 2))
				var a := 0.85 + 0.15 * sin(t * 1.9 + k * 1.4)
				ci.draw_line(Vector2(x, top + 2.6), o + Vector2(0, -2.6), Color("#2f2a26"), 0.4)
				_glow(ci, o, 7.5, Color("#ffb950"), 0.24 * a)
				ci.draw_rect(Rect2(o + Vector2(-0.8, -3.2), Vector2(1.6, 1.6)), Color("#3a342c"))
				_fill(ci, PackedVector2Array([o + Vector2(-0.8, -1.7), o + Vector2(0.8, -1.7), o + Vector2(1.9, 0.6), o + Vector2(1.4, 2.0), o + Vector2(0, 2.7), o + Vector2(-1.4, 2.0), o + Vector2(-1.9, 0.6)]), Color(1.0, 0.86, 0.55, 0.75), 0.25)
				ci.draw_polyline(PackedVector2Array([o + Vector2(-0.6, -1.0), o + Vector2(-0.8, 1.4), o + Vector2(0, -0.6), o + Vector2(0.8, 1.4), o + Vector2(0.6, -1.0)]), Color("#ff8a2a"), 0.3, true)

static func garland(ci: CanvasItem, how: String, c: Array, w: float, top: float) -> void:
	var n := maxi(2, roundi(w / 48.0))
	var y := top + 3.0
	match how:
		"chain":
			var i := 0
			for e in _swag(w, n, y, 6.0, 15):
				var p: Vector2 = e[0]
				ci.draw_arc(p, 1.55, 0, TAU, 16, Palette.INK, 1.05, true)
				ci.draw_arc(p, 1.55, 0, TAU, 16, Color(str(c[i % c.size()])), 0.7, true)
				i += 1
		"bunting":
			var i := 0
			for e in _swag(w, n, y, 5.5, 7):
				var p: Vector2 = e[0]
				var dx := w / n / 7.0 * 0.44
				var tilt := (float(e[1]) - 0.5) * -4.0 * 5.5 / (w / n) * 2.0
				var col := Color(str(c[i % c.size()]))
				_fill(ci, PackedVector2Array([p + Vector2(-dx, -tilt * dx * -0.5), p + Vector2(dx, -tilt * dx * 0.5), p + Vector2(0, 6.4)]), col, 0.3)
				if i % 2 == 1:
					for q in [Vector2(-0.9, 1.4), Vector2(0.9, 1.4), Vector2(0, 3.2)]:
						ci.draw_circle(p + q, 0.38, Color(str(c[(i + 1) % c.size()])))
				i += 1
			_string(ci, w, n, y, 5.5, Palette.INK, 0.4)
		"leaves":
			_string(ci, w, n, y, 6.0, Color("#6d5138"), 0.45)
			var i := 0
			for e in _swag(w, n, y, 6.0, 20):
				var p: Vector2 = e[0]
				var a := PI * 0.5 + (_h(i) - 0.5) * 2.4
				_leaf(ci, p, Vector2.from_angle(a) * (3.2 + 1.4 * _h(i, 3.0)), 1.05, Color(str(c[i % c.size()])), 0.18)
				if i % 7 == 3:
					ci.draw_circle(p + Vector2(0, 1.0), 0.6, Color("#a8302c"))
				i += 1
		"dried":
			_string(ci, w, n, y, 1.0, Color("#b98f5a"), 0.35)
			var i := 0
			for e in _swag(w, n, y, 1.0, 4):
				var p: Vector2 = e[0]
				for k in 7:
					var d := Vector2.from_angle(PI * 0.5 + (k - 3) * 0.17) * (7.0 + 1.8 * _h(k, i))
					ci.draw_line(p, p + d, Color(str(c[2])), 0.28, true)
					var fc := Color(str(c[i % 2])).lightened(0.12 * _h(k, 9.0))
					ci.draw_circle(p + d, 0.95, fc)
					ci.draw_circle(p + d * 0.84, 0.6, fc.darkened(0.12))
				ci.draw_rect(Rect2(p + Vector2(-0.8, 1.4), Vector2(1.6, 0.9)), Color("#b98f5a"))
				i += 1
		"stars":
			_string(ci, w, n, y, 6.0, Color("#8f7030"), 0.25)
			var i := 0
			for e in _swag(w, n, y, 6.0, 7):
				var p: Vector2 = (e[0] as Vector2) + Vector2(0, 1.2 + 1.6 * (i % 2))
				ci.draw_line(e[0], p, Color("#8f7030"), 0.25)
				_fill(ci, _star(p + Vector2(0, 1.8), 2.3 if i % 2 else 1.7, 0.2 * (_h(i) - 0.5)), Color(str(c[0])).lightened(0.12 * (i % 2)), 0.25)
				i += 1

# ============================================================================================ the sign
## The board behind the name, centred at c (its middle), hw half width. Returns the ink for the name.
static func sign_board(ci: CanvasItem, how: String, cols: Array, c: Vector2, hw: float) -> Color:
	var a := Color(str(cols[0]))
	var b := Color(str(cols[1]))
	var H := 3.4
	match how:
		"oval":
			var o := _oval(c, Vector2(hw + 1.5, H + 0.7), 48)
			_fill(ci, o, a, 0.55)
			ci.draw_polyline(_ring(_oval(c, Vector2(hw + 0.3, H - 0.2), 48)), Color(Palette.BRASS_LIGHT, 0.9), 0.35, true)
		"arrow":
			_fill(ci, PackedVector2Array([c + Vector2(-hw, -H), c + Vector2(hw - 3.0, -H), c + Vector2(hw + 3.0, 0), c + Vector2(hw - 3.0, H), c + Vector2(-hw, H), c + Vector2(-hw + 2.2, 0)]), a, 0.55)
			for k in 9:
				for s in [-1.0, 1.0]:
					ci.draw_circle(c + Vector2(lerpf(-hw + 1.6, hw - 3.6, k / 8.0), s * (H - 0.7)), 0.4, Color("#ffe6a6"))
		"neon":
			_box(ci, c.x - hw, -c.y - H, c.x + hw, -c.y + H, a, 0.5)
			for g in [[1.6, 0.18], [0.9, 0.35], [0.4, 1.0]]:
				ci.draw_rect(Rect2(c.x - hw + 0.9, c.y - H + 0.9, hw * 2.0 - 1.8, H * 2.0 - 1.8), Color("#7fe0e0", float(g[1])), false, float(g[0]))
		"plank":
			var p := PackedVector2Array([c + Vector2(-hw - 0.6, -H + 0.5), c + Vector2(-hw * 0.4, -H - 0.1), c + Vector2(hw * 0.5, -H + 0.3), c + Vector2(hw + 0.5, -H), c + Vector2(hw - 0.2, 0.3), c + Vector2(hw + 0.7, H - 0.2), c + Vector2(hw * 0.2, H + 0.1), c + Vector2(-hw * 0.6, H - 0.3), c + Vector2(-hw - 0.2, H)])
			_fill(ci, p, a, 0.55)
			for k in 4:
				ci.draw_line(c + Vector2(-hw * (0.95 - 0.1 * k), -H * 0.6 + k * 1.3), c + Vector2(hw * (0.6 + 0.08 * k), -H * 0.55 + k * 1.3), Color(b, 0.22), 0.25, true)
			for s in [-1.0, 1.0]:
				ci.draw_circle(c + Vector2(s * (hw - 1.4), -H + 1.4), 0.45, Color("#4d4a44"))
		"enamel":
			_box(ci, c.x - hw, -c.y - H, c.x + hw, -c.y + H, b, 0.55)
			ci.draw_rect(Rect2(c.x - hw + 0.8, c.y - H + 0.8, hw * 2.0 - 1.6, H * 2.0 - 1.6), a)
			ci.draw_circle(c + Vector2(hw - 1.2, H - 1.2), 0.8, Color("#8a4a32"))
			ci.draw_circle(c + Vector2(-hw + 0.9, -H + 1.0), 0.6, Color("#8a4a32"))
			return b
		"gilt":
			_box(ci, c.x - hw - 0.8, -c.y - H - 0.4, c.x + hw + 0.8, -c.y + H + 0.4, b, 0.55)
			ci.draw_rect(Rect2(c.x - hw + 0.9, c.y - H + 1.0, hw * 2.0 - 1.8, H * 2.0 - 2.0), a)
			for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				_fill(ci, _oval(c + Vector2(s.x * hw, s.y * (H - 0.2)), Vector2(1.5, 1.2), 12), b.lightened(0.15), 0.3)
			for k in 12:
				for s in [-1.0, 1.0]:
					ci.draw_circle(c + Vector2(lerpf(-hw + 2.4, hw - 2.4, k / 11.0), s * (H - 0.1)), 0.3, b.darkened(0.3))
			return b.lightened(0.25)
		"slate":
			_box(ci, c.x - hw, -c.y - H, c.x + hw, -c.y + H, Color("#a8754f"), 0.55)
			ci.draw_rect(Rect2(c.x - hw + 1.0, c.y - H + 1.0, hw * 2.0 - 2.0, H * 2.0 - 2.0), a)
			ci.draw_line(c + Vector2(-hw * 0.7, H - 1.6), c + Vector2(hw * 0.2, H - 1.9), Color(1, 1, 1, 0.12), 0.9, true)
	return b

# ============================================================================================ cloths and edging
## The pattern on a hanging cloth, inside its straight part (x0..x1, y0 foot, y1 top edge).
static func cloth(ci: CanvasItem, how: String, c: Array, x0: float, x1: float, y0: float, y1: float) -> void:
	var b := Color(str(c[1]))
	match how:
		"gingham":
			var x := x0 + 0.8
			while x < x1 - 1.6:
				ci.draw_rect(Rect2(x, -y1, 1.6, y1 - y0), Color(b, 0.5))
				x += 3.2
			var y := y0 + 0.4
			while y < y1 - 1.2:
				ci.draw_rect(Rect2(x0, -y - 1.5, x1 - x0, 1.5), Color(b, 0.45))
				y += 3.0
		"velvet":
			for k in int((x1 - x0) / 5.0):
				var x := x0 + 2.0 + k * 5.0
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x, -y1), Vector2(x + 1.8, -y1), Vector2(x + 1.2, -y0), Vector2(x + 0.4, -y0)]), Color(1, 1, 1, 0.1))
			ci.draw_line(Vector2(x0, -y0 - 0.9), Vector2(x1, -y0 - 0.9), b, 0.7)
			var x := x0 + 0.5
			while x < x1:
				ci.draw_line(Vector2(x, -y0 - 0.8), Vector2(x, -y0 + 0.8), b, 0.3)
				x += 1.0
		"patch":
			var n := maxi(4, int((x1 - x0) / 4.4))
			var s := (x1 - x0) / n
			var rows := maxi(1, int((y1 - y0) / 4.0))
			var rh := (y1 - y0) / rows
			for r in rows:
				for k in n:
					var q := Rect2(x0 + k * s, -y1 + r * rh, s, rh)
					ci.draw_rect(q, Color(str(c[(k + r * 2 + int(_h(k, r) * 2.0)) % c.size()])))
					if (k + r) % 3 == 0:
						ci.draw_circle(q.get_center(), minf(s, rh) * 0.2, Color(1, 1, 1, 0.55))
					ci.draw_rect(q, Color(Palette.INK, 0.3), false, 0.18)
		"dots":
			var r := 0
			var y := y0 + 1.4
			while y < y1 - 0.8:
				var x := x0 + 1.6 + 1.6 * (r % 2)
				while x < x1 - 0.8:
					ci.draw_circle(Vector2(x, -y), 0.62, b)
					x += 3.2
				y += 2.2
				r += 1

## Edging along the front of a shelf whose front edge is at height y.
static func edge(ci: CanvasItem, how: String, c: Array, x0: float, x1: float, y: float) -> void:
	var a := Color(str(c[0]))
	var n := maxi(4, roundi((x1 - x0) / (2.6 if how != "fringe" else 1.0)))
	var s := (x1 - x0) / n
	if how == "fringe":
		for i in n + 1:
			ci.draw_line(Vector2(x0 + i * s, -y), Vector2(x0 + i * s, -y + 2.6), a.darkened(0.15 * (i % 2)), 0.42)
		_box(ci, x0, y - 0.2, x1, y + 0.8, a.darkened(0.1), 0.2)
		return
	for i in n:
		var p := PackedVector2Array([Vector2(x0 + i * s, -y - 0.6)])
		for k in 9:
			p.append(Vector2(x0 + (i + 1) * s, -y + 0.8) + Vector2(-s * 0.5 + cos(PI * k / 8.0) * s * 0.5, sin(PI * k / 8.0) * 1.7))
		p.insert(1, Vector2(x0 + (i + 1) * s, -y - 0.6))
		_fill(ci, p, a, 0.16)
		var m := Vector2(x0 + (i + 0.5) * s, -y + 1.1)
		if how == "lace":
			for q in [Vector2(0, 0.3), Vector2(-0.6, -0.4), Vector2(0.6, -0.4)]:
				ci.draw_circle(m + q, 0.24, Color(Palette.INK, 0.4))
		else:
			ci.draw_arc(Vector2(x0 + (i + 0.5) * s, -y + 0.8), 0.95, 0.2, PI - 0.2, 8, Color(1, 1, 1, 0.75), 0.25, true)
			ci.draw_circle(m + Vector2(0, -0.7), 0.3, Color(1, 1, 1, 0.75))

# ============================================================================================ price tags (pixels)
## The tag behind a price. r: where the words go. dim: it's been out a while.
static func tag(ci: CanvasItem, how: String, c: Array, r: Rect2, dim := false) -> void:
	var a := Color(str(c[0]))
	if dim:
		a = a.lerp(Color("#b8ab94"), 0.4)
	var m := r.get_center()
	var hw := r.size.x * 0.5
	var hh := r.size.y * 0.5
	var sh := Color(Palette.INK, 0.3)
	var off := Vector2(2, 3)
	match how:
		"kraft":
			for s in [-1.0, 1.0]:
				ci.draw_arc(Vector2(m.x + 6.0 * s, r.position.y - 3.0), 6.0, PI * (0.9 if s > 0 else -0.3), PI * (2.3 if s > 0 else 1.1), 12, Color("#e6d3ac"), 2.4, true)
			var p := PackedVector2Array([Vector2(m.x - hw + 10, r.position.y - 3), Vector2(m.x + hw - 10, r.position.y - 3), Vector2(m.x + hw, r.position.y + 7), r.end, Vector2(r.position.x, r.end.y), Vector2(m.x - hw, r.position.y + 7)])
			_shadow(ci, p, off, sh)
			_fill(ci, p, a, 2.0)
			ci.draw_circle(Vector2(m.x, r.position.y + 2.0), 3.0, Palette.PAPER_LIGHT)
			ci.draw_arc(Vector2(m.x, r.position.y + 2.0), 3.0, 0, TAU, 12, Palette.INK, 1.2, true)
		"leaf":
			var p := PackedVector2Array()
			for k in 25:
				var u := k / 24.0
				p.append(Vector2(lerpf(m.x - hw - 11, m.x + hw + 11, u), m.y - (hh + 4.0) * pow(sin(PI * u), 0.62)))
			for k in range(1, 24):
				var u := 1.0 - k / 24.0
				p.append(Vector2(lerpf(m.x - hw - 11, m.x + hw + 11, u), m.y + (hh + 4.0) * pow(sin(PI * u), 0.62)))
			_shadow(ci, p, off, sh)
			_fill(ci, p, a, 2.0)
			ci.draw_line(Vector2(m.x - hw - 18, m.y + 2), Vector2(m.x - hw - 9, m.y), Color("#5f7d5a"), 3.0, true)
			for s in [-1.0, 1.0]:
				ci.draw_line(Vector2(m.x + s * hw * 0.98, m.y), Vector2(m.x + s * hw * 0.8, m.y - 7), Color("#5f7d5a", 0.6), 1.5, true)
				ci.draw_line(Vector2(m.x + s * hw * 0.98, m.y), Vector2(m.x + s * hw * 0.8, m.y + 7), Color("#5f7d5a", 0.6), 1.5, true)
		"slate":
			ci.draw_rect(Rect2(r.position + off, r.size), sh)
			Palette.draw_round_rect(ci, r.grow(2), 4, Color("#a8754f"), Palette.INK, 2)
			ci.draw_rect(r.grow(-3), a)
			ci.draw_line(r.position + Vector2(8, r.size.y - 8), r.position + Vector2(r.size.x * 0.5, r.size.y - 10), Color(1, 1, 1, 0.12), 4.0, true)
		"label":
			ci.draw_rect(Rect2(r.position + off, r.size), sh)
			Palette.draw_round_rect(ci, r, 6, a, Palette.INK, 2)
			Palette.draw_round_rect(ci, r.grow(-3.5), 4, Color(0, 0, 0, 0), Color(str(c[1])), 2)
			for q in [r.position + Vector2(4, 4), Vector2(r.end.x - 4, r.position.y + 4), r.end - Vector2(4, 4), Vector2(r.position.x + 4, r.end.y - 4)]:
				ci.draw_circle(q, 3.6, Color(str(c[1])))
		"star":
			var p := PackedVector2Array()
			for v in _star(Vector2.ZERO, 1.0, 0.0, 0.62):
				p.append(m + Vector2(v.x * (hw + 17.0), v.y * (hh + 15.0) + 2.0))
			_shadow(ci, p, off, sh)
			_fill(ci, p, a, 2.0)
			for k in 5:
				ci.draw_circle(m + Vector2.from_angle(-PI * 0.5 + TAU * k / 5.0) * Vector2(hw + 7.0, hh + 7.0) + Vector2(0, 2), 2.0, Color(1, 1, 1, 0.7))
		"brass":
			ci.draw_rect(Rect2(r.position + off, r.size), sh)
			Palette.draw_round_rect(ci, r.grow(3), 8, a, Palette.INK, 2)
			ci.draw_line(r.position + Vector2(4, 0), Vector2(r.end.x - 4, r.position.y), Palette.BRASS_LIGHT, 2.0)
			Palette.draw_round_rect(ci, r.grow(-3), 4, Color(str(c[1])).lerp(Color("#b8ab94"), 0.4 if dim else 0.0), Palette.BRASS_DARK, 1)
			for s in [-1.0, 1.0]:
				ci.draw_circle(Vector2(m.x + s * (hw + 0.5), m.y), 2.2, Palette.BRASS_DARK)
		"moon":
			var p := _oval(m, Vector2(hw + 7, hh + 6), 36)
			_shadow(ci, p, off, sh)
			_fill(ci, p, a, 2.0)
			ci.draw_polyline(_ring(_oval(m, Vector2(hw + 3, hh + 2), 36)), Color("#d9b45c"), 1.8, true)
			ci.draw_colored_polygon(_star(m + Vector2(-hw * 0.5, -hh + 1), 4.0, 0.3), Color("#d9b45c"))
			ci.draw_colored_polygon(_star(m + Vector2(hw * 0.55, hh - 2), 3.4, 0.1), Color("#d9b45c"))
		"lace":
			var k := 0
			for q in _oval(m, Vector2(hw + 4, hh + 2), 18):
				ci.draw_circle(q + off, 6.0, Color(sh, 0.12))
			for q in _oval(m, Vector2(hw + 4, hh + 2), 18):
				ci.draw_circle(q, 6.6, Palette.INK)
				ci.draw_circle(q, 5.2, a)
			ci.draw_colored_polygon(_oval(m, Vector2(hw + 5, hh + 3), 36), a)
			for q in _oval(m, Vector2(hw + 3, hh + 1), 18):
				ci.draw_circle(q, 1.5, Color(str(c[1])) if k % 2 else Color(Palette.INK, 0.35))
				k += 1
		"ticket":
			var p := PackedVector2Array([r.position + Vector2(-5, 0), Vector2(r.end.x + 5, r.position.y)])
			for i in 7:
				p.append(Vector2(r.end.x + 5, m.y) + Vector2(-sin(PI * i / 6.0) * 6.0, -cos(PI * i / 6.0) * 6.0))
			p.append(r.end + Vector2(5, 0))
			p.append(Vector2(r.position.x - 5, r.end.y))
			for i in 7:
				p.append(Vector2(r.position.x - 5, m.y) + Vector2(sin(PI * i / 6.0) * 6.0, cos(PI * i / 6.0) * 6.0))
			_shadow(ci, p, off, sh)
			_fill(ci, p, a, 2.0)
			for s in [r.position.x + 4.0, r.end.x - 4.0]:
				var y := r.position.y + 4.0
				while y < r.end.y - 4.0:
					ci.draw_line(Vector2(s, y), Vector2(s, y + 3.0), Color(Palette.INK, 0.45), 1.3)
					y += 6.0

static func _shadow(ci: CanvasItem, p: PackedVector2Array, off: Vector2, col: Color) -> void:
	var q := PackedVector2Array()
	for v in p:
		q.append(v + off)
	ci.draw_colored_polygon(q, col)

# ============================================================================================ props
## Things for the look of it, foot at the origin (sizes in layout.gd KINDS "prop_…").
static func prop(ci: CanvasItem, how: String) -> void:
	var ink := 0.4
	match how:
		"fern":
			for i in 17:
				var a := lerpf(-PI + 0.12, -0.12, i / 16.0)
				var l := 10.0 + 5.0 * absf(sin(a)) + 2.0 * _h(i)
				var pr := Vector2(0, -12)
				for k in range(1, 9):
					var u := k / 8.0
					var p := Vector2(cos(a) * l * u, -12.0 + sin(a) * l * u + 7.0 * u * u)
					ci.draw_line(pr, p, Color("#4f6d48"), 0.35, true)
					for s in [-1.0, 1.0]:
						_leaf(ci, p, (p - pr).normalized().rotated(s * 1.05) * 2.4 * (1.15 - u * 0.7), 0.55, Color("#6f9a62").lerp(Color("#8fb37a"), _h(i, 2.0)))
					pr = p
			_fill(ci, PackedVector2Array([Vector2(-5, -11), Vector2(5, -11), Vector2(3.8, 0), Vector2(-3.8, 0)]), Color("#b8735a"), ink)
			_box(ci, -5.6, 10.4, 5.6, 12.8, Color("#c4826a"), ink)
		"sunflowers":
			for i in 5:
				var h := [27.0, 32.0, 29.0, 24.0, 23.0][i] as float
				var x := [-6.0, -0.5, 6.0, -9.0, 9.5][i] as float
				ci.draw_line(Vector2(x * 0.2, -15), Vector2(x, -h), Color("#5f7d4a"), 0.8, true)
				_leaf(ci, Vector2(x * 0.6, -lerpf(15, h, 0.5)), Vector2(3.6 * signf(x), -1.6), 1.2, Color("#7da060"), 0.2)
				var c := Vector2(x, -h)
				for k in 12:
					_leaf(ci, c, Vector2.from_angle(TAU * k / 12.0 + i) * 4.4, 0.85, Color("#e8b53c"), 0.18)
				_fill(ci, _oval(c, Vector2(1.9, 1.9), 16), Color("#5b3d26"), 0.25)
			_fill(ci, PackedVector2Array([Vector2(-5.4, 0), Vector2(5.4, 0), Vector2(5.4, -11), Vector2(3.2, -13.5), Vector2(3.2, -16), Vector2(-3.2, -16), Vector2(-3.2, -13.5), Vector2(-5.4, -11)]), Color("#a9afb2"), ink)
			_box(ci, -3.9, 15.4, 3.9, 16.8, Color("#c0c6c8"), 0.3)
			for y in [3.0, 9.5]:
				ci.draw_line(Vector2(-5.2, -y), Vector2(5.2, -y), Color(Palette.INK, 0.35), 0.4)
			ci.draw_line(Vector2(-3.6, -2), Vector2(-3.6, -10), Color(1, 1, 1, 0.45), 0.9)
		"umbrella":
			for e in [[-2.6, 34.0, "#2f5a5d", -0.09], [0.4, 37.0, "#a8443a", 0.02], [3.0, 33.0, "#3a342c", 0.1]]:
				var b := Vector2(float(e[0]) * 0.7, -12)
				var tp := b + Vector2(0, -(float(e[1]) - 12.0)).rotated(float(e[3]))
				var d := (tp - b)
				ci.draw_line(b, tp, Palette.INK, 1.3, true)
				ci.draw_line(b, tp, Color("#8a5a3b"), 0.8, true)
				var n := d.orthogonal().normalized()
				_fill(ci, PackedVector2Array([b + n * 1.7, b + d * 0.62 + n * 0.8, b + d * 0.62 - n * 0.8, b - n * 1.7]), Color(str(e[2])), 0.3)
				ci.draw_arc(tp + n * -1.4, 1.4, PI, TAU, 10, Palette.INK, 1.3, true)
				ci.draw_arc(tp + n * -1.4, 1.4, PI, TAU, 10, Color("#c49f70"), 0.8, true)
			_fill(ci, PackedVector2Array([Vector2(-4.6, 0), Vector2(4.6, 0), Vector2(5.2, -17), Vector2(-5.2, -17)]), Color("#dfe5e0"), ink)
			for y in [2.2, 14.8]:
				ci.draw_line(Vector2(-4.8, -y), Vector2(4.8, -y), Color("#4f83ad"), 0.8)
			for k in 3:
				var c := Vector2(0, -5.0 - k * 3.6)
				for s in 5:
					ci.draw_circle(c + Vector2.from_angle(TAU * s / 5.0) * 1.0, 0.6, Color("#4f83ad"))
		"mirror":
			for s in [-1.0, 1.0]:
				_box(ci, s * 8.6 - 0.7, 0.0, s * 8.6 + 0.7, 34.0, Color("#8a5a3b"), ink)
				_fill(ci, PackedVector2Array([Vector2(s * 8.6 - 3.0, 0), Vector2(s * 8.6 + 3.0, 0), Vector2(s * 8.6, -4)]), Color("#8a5a3b"), ink)
				ci.draw_circle(Vector2(s * 8.6, -35.0), 1.2, Palette.BRASS)
			_fill(ci, _oval(Vector2(0, -34), Vector2(8.6, 26), 44), Palette.BRASS, 0.5)
			_fill(ci, _oval(Vector2(0, -34), Vector2(7.0, 24.2), 44), Color("#cfe0e2"), 0.35)
			for k in 2:
				ci.draw_line(Vector2(-3.4 + k * 2.6, -20.0 + k * 1.0), Vector2(2.0 + k * 2.2, -46.0 + k * 3.0), Color(1, 1, 1, 0.55 - 0.2 * k), 1.5 - 0.6 * k, true)
			_fill(ci, _star(Vector2(0, -61), 2.6), Palette.BRASS_LIGHT, 0.35)
		"birdcage":
			_fill(ci, _oval(Vector2(0, -0.8), Vector2(6.4, 1.0), 20), Color("#8f7030"), 0.3)
			_box(ci, -0.7, 1.0, 0.7, 34.0, Palette.BRASS, 0.35)
			_box(ci, -8.0, 33.6, 8.0, 35.6, Palette.BRASS, ink)
			for i in 9:
				var p := Vector2(-6.0 + i * 1.5, -37.5 - 5.0 * _h(i))
				ci.draw_line(Vector2(p.x * 0.8, -35.6), p, Color("#6f8a5f"), 0.35, true)
				for s in [-1.0, 1.0]:
					_leaf(ci, p + Vector2(0, 1.6), Vector2(2.4 * s, -0.6), 0.6, Color("#7da07a"))
				ci.draw_circle(p, 1.5, [Color("#e2a0a4"), Color("#fbf3dc"), Color("#d98a86")][i % 3])
				ci.draw_circle(p, 0.6, Color("#b4574a"))
			for i in 9:
				var u := (i - 4) / 4.0
				var q := PackedVector2Array([Vector2(u * 7.4, -35.6), Vector2(u * 7.4, -49.0)])
				for k in range(1, 7):
					q.append(Vector2(u * 7.4 * cos(PI * 0.5 * k / 6.0), -49.0 - 7.4 * sin(PI * 0.5 * k / 6.0)))
				ci.draw_polyline(q, Color("#8f7030"), 0.34, true)
			for y in [42.0, 49.0]:
				ci.draw_line(Vector2(-7.4, -y), Vector2(7.4, -y), Color("#8f7030"), 0.4)
			ci.draw_arc(Vector2(0, -57.8), 1.4, 0, TAU, 14, Color("#8f7030"), 0.5, true)
			for i in 7:
				_leaf(ci, Vector2(-7.4, -36.0) + Vector2(-0.3 * i, 1.6 * i), Vector2(-1.4 if i % 2 else 1.6, 1.6), 0.6, Color("#7da07a"))
		"lamp":
			_glow(ci, Vector2(0, -52), 22.0, Color("#ffdf9e"), 0.2)
			_fill(ci, _oval(Vector2(0, -1.0), Vector2(6.4, 1.2), 20), Color("#8f7030"), ink)
			_box(ci, -0.7, 1.4, 0.7, 47.0, Palette.BRASS, 0.35)
			for y in [14.0, 30.0]:
				_fill(ci, _oval(Vector2(0, -y), Vector2(1.5, 1.1), 12), Palette.BRASS_LIGHT, 0.3)
			_fill(ci, PackedVector2Array([Vector2(-4.0, -59), Vector2(4.0, -59), Vector2(6.4, -53), Vector2(9.0, -47), Vector2(-9.0, -47), Vector2(-6.4, -53)]), Color("#f0c890"), ink)
			for k in 5:
				ci.draw_line(Vector2((k - 2) * 1.7, -58.6), Vector2((k - 2) * 3.8, -47.4), Color("#c9786a", 0.55), 0.35, true)
			for k in 19:
				var x := -9.0 + k
				ci.draw_line(Vector2(x, -47), Vector2(x, -44.2), Color("#c9786a"), 0.42)
			ci.draw_line(Vector2(-9.0, -47), Vector2(9.0, -47), Color("#a8443a"), 0.8)
		"easel":
			for s in [-1.0, 1.0]:
				_fill(ci, PackedVector2Array([Vector2(s * 9.4 - 0.7, 0), Vector2(s * 9.4 + 0.7, 0), Vector2(s * 7.8 + 0.7, -42), Vector2(s * 7.8 - 0.7, -42)]), Color("#a8754f"), ink)
			_box(ci, -9.6, 9.0, 9.6, 40.0, Color("#a8754f"), ink)
			_box(ci, -8.2, 10.4, 8.2, 38.6, Color("#33403c"), 0.3)
			ci.draw_colored_polygon(_star(Vector2(0, -33.4), 2.6), Color("#f3dc9a"))
			for l in [[26.0, 6.2, "#f4f0e2"], [22.6, 4.6, "#f4f0e2"], [18.4, 5.8, "#e2a0a4"]]:
				var p := PackedVector2Array()
				for k in 15:
					p.append(Vector2(lerpf(-float(l[1]), float(l[1]), k / 14.0), -float(l[0]) + 0.7 * sin(k * 2.1 + float(l[0]))))
				ci.draw_polyline(p, Color(str(l[2])), 0.45, true)
			ci.draw_line(Vector2(-4, -13.6), Vector2(4, -13.6), Color("#8fc0c0"), 0.4, true)
		"dressform":
			for s in [-1.0, 0.0, 1.0]:
				ci.draw_line(Vector2(0, -9), Vector2(s * 6.4, 0), Palette.INK, 1.7, true)
				ci.draw_line(Vector2(0, -9), Vector2(s * 6.4, 0), Color("#8a5a3b"), 1.1, true)
			_box(ci, -0.8, 8.0, 0.8, 32.0, Color("#8a5a3b"), 0.35)
			var p := PackedVector2Array()
			var half := [[31.0, 7.6], [36.0, 7.4], [41.0, 5.0], [45.0, 5.6], [50.0, 7.2], [54.0, 7.0], [56.5, 4.8], [58.0, 2.2], [60.5, 2.0]]
			for q in half:
				p.append(Vector2(float(q[1]), -float(q[0])))
			for i in range(half.size() - 1, -1, -1):
				p.append(Vector2(-float(half[i][1]), -float(half[i][0])))
			_fill(ci, p, Color("#dcc8a8"), 0.45)
			ci.draw_line(Vector2(0, -31.4), Vector2(0, -57.6), Color(Palette.INK, 0.3), 0.35)
			ci.draw_arc(Vector2(0, -38.0), 6.0, PI * 1.25, PI * 1.75, 10, Color(Palette.INK, 0.25), 0.35, true)
			_fill(ci, _oval(Vector2(0, -61.0), Vector2(2.3, 0.9), 14), Color("#8a5a3b"), 0.3)
			ci.draw_circle(Vector2(0, -62.6), 1.0, Color("#8a5a3b"))
			# a tape measure round its neck
			var tp := PackedVector2Array([Vector2(-4.6, -44), Vector2(-3.8, -52), Vector2(-1.6, -57), Vector2(1.6, -57), Vector2(3.8, -52), Vector2(4.4, -40)])
			ci.draw_polyline(tp, Palette.INK, 1.3, true)
			ci.draw_polyline(tp, Color("#e0b040"), 0.9, true)
