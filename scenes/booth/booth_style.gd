extends RefCounted
## How the booth looks (2026-12-22): the wall, floor, rug, lamps and sign the player picks, and the mall's own
## furniture. Everything is drawn in inches (x from the booth's left wall, up is minus y), so it sits at the same
## scale as the pieces; booth_stage.gd owns the camera. How well it suits the stock is part of the booth's look (beauty.gd).

const LY := preload("res://scenes/booth/layout.gd")
const DC := preload("res://scenes/booth/deco.gd")
const DA := preload("res://scenes/booth/deco_art.gd")

## [id, name, main colour, second colour, how it's drawn]
const WALLS := [
	["pegboard", "Pegboard", "#d9b988", "#b9966a", "pegs"],
	["linen", "Cream", "#efe3c8", "#d3c19c", "shiplap"],
	["sage", "Sage panel", "#a9b89c", "#8a9c80", "panel"],
	["stripe", "Blue stripe", "#dfe5e0", "#b9cdd0", "stripe"],
	["rose", "Rose", "#ecd2c4", "#c98d7c", "flower"],
	["brick", "Old brick", "#b8735a", "#8f523f", "brick"],
	["teal", "Deep teal", "#2f5a5d", "#244649", "panel"],
	["plum", "Plum", "#6a4a66", "#83607e", "damask"],
]
const FLOORS := [
	["oak", "Oak boards", "#c39a6b", "#9d7648", "boards"],
	["walnut", "Dark boards", "#7d553b", "#5e3d29", "boards"],
	["grey", "Grey boards", "#b7b3a6", "#918d80", "boards"],
	["check", "Checkered", "#e9dfc8", "#5b5a58", "check"],
	["terracotta", "Terracotta", "#c4775a", "#9c5842", "tile"],
]
const RUGS := [
	["none", "No rug", "", "", ""],
	["braid", "Braided", "#7d9aa6", "#f4ead7", "oval"],
	["persian", "Red", "#8f3436", "#d8b05a", "rect"],
	["sage_rug", "Sage", "#6f8a6b", "#efe3c8", "rect"],
	["runner", "Striped", "#c46a5a", "#f4ead7", "stripes"],
]
const LAMPS := [
	["none", "None", ""],
	["bulbs", "Bulbs", ""],
	["lantern", "Lanterns", ""],
	["sconce", "Sconces", ""],
]
const SIGNS := [
	["teal", "Teal", "#2f6f73"], ["wood", "Wood", "#8a5a3b"], ["rose", "Rose", "#b4574a"], ["night", "Night", "#24303f"], ["none", "No sign", ""],
]
const CLOTHS := [
	["", "Bare wood", "#a8754f"], ["linen", "Linen", "#efe6d2"], ["blue", "Dusty blue", "#7d9aa6"], ["rose", "Rose", "#c9786a"],
	["green", "Moss green", "#6f8a5f"], ["plum", "Plum", "#6b4a6e"], ["mustard", "Mustard", "#d0a24a"],
]
const GARLANDS := [["none", "None", ""]]
const EDGES := [["none", "Bare", ""]]
const TAGS := [["plain", "Plain", "#f8f1e0"]]
const DEFAULTS := {"wall": "pegboard", "floor": "oak", "rug": "none", "lamps": "none", "garland": "none", "sign": "teal", "cloth": "linen", "edge": "none", "tags": "plain"}
## The free choices. What the player unlocks comes after them (deco.gd): see list().
const LISTS := {"wall": WALLS, "floor": FLOORS, "rug": RUGS, "lamps": LAMPS, "garland": GARLANDS, "sign": SIGNS, "cloth": CLOTHS, "edge": EDGES, "tags": TAGS}
const SIGN_NAME := "Rosalind's  ·  No. 12"
const SIGN_MAX := 24
## Height of the back wall, and how far the floor comes toward you.
const WALL_H := 94.0
const FLOOR_D := 30.0
## How far the side walls lean out toward you.
const SIDE := 15.0
const INKW := 0.42

## The colors of a wall, rug or cloth that things on show can pick up (data/colors.json names); "" plain ones.
const TINTS := {"wall": {"sage": ["green"], "stripe": ["blue"], "rose": ["pink"], "brick": ["red"], "teal": ["blue", "green"], "plum": ["purple"]},
	"rug": {"braid": ["blue"], "persian": ["red"], "sage_rug": ["green"], "runner": ["red", "pink"]},
	"cloth": {"blue": ["blue"], "rose": ["pink", "red"], "green": ["green"], "plum": ["purple"], "mustard": ["yellow"]}}

## Trying one on before it's yours (dress_panel.gd): {kind: id}. Never saved.
static var preview := {}
static var _lists := {}

## Every choice of a kind, free ones first, all as [id, name, main colour, second colour, how it's drawn].
static func list(k: String) -> Array:
	if not _lists.has(k):
		_lists[k] = (LISTS[k] as Array) + DC.of_kind(k).map(func(e):
			return [e.id, e.name, e.colors[0], e.colors[1] if (e.colors as Array).size() > 1 else e.colors[0], e.how])
	return _lists[k]

static func sign_name() -> String:
	var n := str(LY.data().style.get("name", ""))
	return n if n != "" else SIGN_NAME

static func colors_of(k: String, id: String) -> Array:
	var e := DC.entry(k, id)
	if not e.is_empty():
		return e.tint
	return (TINTS.get(k, {}) as Dictionary).get(id, [])

## How much a choice does for the look, 0..1: nothing at all, as the mall left it, or picked by you.
static func worth(k: String, id: String) -> float:
	if id == "none" or id == "":
		return 0.0
	if id == str(DEFAULTS.get(k, "")) and k != "sign":
		return 0.35
	return 0.75 if DC.entry(k, id).is_empty() else 1.0

static func get_style(k: String) -> String:
	if preview.has(k):
		return str(preview[k])
	return str(LY.data().style.get(k, DEFAULTS.get(k, "")))

static func set_style(k: String, v: String) -> void:
	LY.data().style[k] = v

static func pick(k: String, id: String) -> Array:
	for e in list(k):
		if str(e[0]) == id:
			return e
	return LISTS[k][0]

static func cloth_col(id: String) -> Color:
	return Color(str(pick("cloth", id)[2]))

static func _r(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, col: Color, ink := INKW) -> void:
	var r := Rect2(x0, -y1, x1 - x0, y1 - y0)
	ci.draw_rect(r, col)
	if ink > 0.0:
		ci.draw_rect(r, Palette.INK, false, ink)

static func _poly(ci: CanvasItem, pts: Array, col: Color, ink := INKW) -> void:
	var p := PackedVector2Array(pts)
	ci.draw_colored_polygon(p, col)
	if ink > 0.0:
		p.append(p[0])
		ci.draw_polyline(p, Palette.INK, ink, true)

static func _oval(c: Vector2, r: Vector2, n := 40) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		pts.append(c + Vector2(cos(TAU * i / n) * r.x, sin(TAU * i / n) * r.y))
	return pts

# ============================================================================================ the room
static func draw_room(ci: CanvasItem, W: float) -> void:
	var wl := pick("wall", get_style("wall"))
	var a := Color(str(wl[2]))
	var b := Color(str(wl[3]))
	# the mall beyond: a dim aisle, a neighbour's partition either side
	# (well past the frame each way: a tall screen sees more of it)
	ci.draw_rect(Rect2(-260, -400, W + 520, 800), Color("#5c4636"))
	ci.draw_rect(Rect2(-260, 8, W + 520, 392), Color("#7a5f49"))
	for sx in [-1.0, 1.0]:
		var ex := -SIDE if sx < 0.0 else W + SIDE
		for k in 4:
			var x: float = ex + sx * (6.0 + k * 46.0)
			ci.draw_rect(Rect2(minf(x, x + sx * 40.0), -WALL_H + 4.0, 40.0, WALL_H + 4.0), Color("#6d5442") if k % 2 == 0 else Color("#644b3a"))
			ci.draw_rect(Rect2(minf(x, x + sx * 40.0), -WALL_H + 4.0, 40.0, WALL_H + 4.0), Color(Palette.INK, 0.55), false, 0.5)
			ci.draw_rect(Rect2(minf(x + sx * 5.0, x + sx * 35.0), -52.0, 30.0, 1.6), Color("#4e3a2c"))
	# floor
	var fl := pick("floor", get_style("floor"))
	_draw_floor(ci, W, Color(str(fl[2])), Color(str(fl[3])), str(fl[4]))
	# side walls, leaning out toward you
	var sh := a.darkened(0.2)
	for left in [true, false]:
		var x0 := 0.0 if left else W
		var x1 := -SIDE if left else W + SIDE
		_poly(ci, [Vector2(x0, -WALL_H), Vector2(x1, -WALL_H - 9.0), Vector2(x1, FLOOR_D * 0.72), Vector2(x0, 0)], sh, 0.5)
		_poly(ci, [Vector2(x0, -3.6), Vector2(x1, -2.6 + FLOOR_D * 0.55), Vector2(x1, FLOOR_D * 0.72), Vector2(x0, 0)], b.darkened(0.3), 0.35)
		_poly(ci, [Vector2(x1 - 1.4, -WALL_H - 9.5), Vector2(x1 + 1.4, -WALL_H - 9.5), Vector2(x1 + 1.4, FLOOR_D * 0.74), Vector2(x1 - 1.4, FLOOR_D * 0.74)], Palette.WOOD, 0.5)
	# back wall
	ci.draw_rect(Rect2(0, -WALL_H, W, WALL_H), a)
	_draw_wall(ci, W, a, b, str(wl[4]))
	# a soft fall of light from above, and the dark along the floor
	var g := PackedVector2Array([Vector2(0, -WALL_H), Vector2(W, -WALL_H), Vector2(W, -WALL_H * 0.45), Vector2(0, -WALL_H * 0.45)])
	ci.draw_polygon(g, PackedColorArray([Color(1, 0.95, 0.8, 0.2), Color(1, 0.95, 0.8, 0.2), Color(1, 0.95, 0.8, 0.0), Color(1, 0.95, 0.8, 0.0)]))
	var g2 := PackedVector2Array([Vector2(0, -26), Vector2(W, -26), Vector2(W, 0), Vector2(0, 0)])
	ci.draw_polygon(g2, PackedColorArray([Color(0.2, 0.12, 0.08, 0.0), Color(0.2, 0.12, 0.08, 0.0), Color(0.2, 0.12, 0.08, 0.16), Color(0.2, 0.12, 0.08, 0.16)]))
	_r(ci, 0, 0, W, 3.6, b.darkened(0.25), 0.35)
	ci.draw_line(Vector2(0, -3.1), Vector2(W, -3.1), Color(1, 1, 1, 0.18), 0.4)
	ci.draw_rect(Rect2(0, -WALL_H, W, WALL_H), Palette.INK, false, 0.5)
	# the header board across the front
	_r(ci, -SIDE - 1.4, WALL_H - 1.0, W + SIDE + 1.4, WALL_H + 11.0, Palette.WOOD, 0.5)
	ci.draw_line(Vector2(-SIDE, -WALL_H - 1.2), Vector2(W + SIDE, -WALL_H - 1.2), Color(Palette.WOOD_LIGHT, 0.8), 0.6)
	_draw_rug(ci, W)

static func _draw_wall(ci: CanvasItem, W: float, a: Color, b: Color, how: String) -> void:
	var own := DC.entry("wall", get_style("wall"))
	if not own.is_empty():
		DA.wall(ci, how, own.colors, W, WALL_H)
		return
	match how:
		"pegs":
			var y := 9.0
			while y < WALL_H - 3.0:
				var x := 4.0
				while x < W - 2.0:
					ci.draw_circle(Vector2(x, -y), 0.42, Color(b, 0.75))
					x += 6.0
				y += 6.0
			var px := 48.0
			while px < W - 4.0:
				ci.draw_line(Vector2(px, 0), Vector2(px, -WALL_H), Color(b, 0.8), 0.4)
				px += 48.0
		"shiplap":
			var y2 := 3.6
			while y2 < WALL_H:
				ci.draw_line(Vector2(0, -y2), Vector2(W, -y2), Color(b, 0.9), 0.35)
				ci.draw_line(Vector2(0, -y2 + 0.4), Vector2(W, -y2 + 0.4), Color(1, 1, 1, 0.35), 0.3)
				var off := fmod(y2 * 13.7, 50.0)
				while off < W:
					ci.draw_line(Vector2(off, -y2), Vector2(off, -y2 - 7.5), Color(b, 0.6), 0.3)
					off += 62.0
				y2 += 7.5
		"stripe":
			var x3 := 2.0
			while x3 < W - 2.0:
				ci.draw_rect(Rect2(x3, -WALL_H, 3.2, WALL_H), Color(b, 0.75))
				ci.draw_rect(Rect2(x3 + 4.2, -WALL_H, 0.4, WALL_H), Color(b, 0.75))
				x3 += 8.0
		"flower":
			var row := 0
			var y4 := 8.0
			while y4 < WALL_H:
				var x4 := 5.0 + (5.0 if row % 2 else 0.0)
				while x4 < W - 2.0:
					var c := Vector2(x4, -y4)
					for k in 5:
						ci.draw_circle(c + Vector2(cos(TAU * k / 5.0), sin(TAU * k / 5.0)) * 0.95, 0.75, Color(b, 0.55))
					ci.draw_circle(c, 0.55, Color("#f1dca0"))
					ci.draw_line(c + Vector2(0.4, 1.6), c + Vector2(1.6, 3.6), Color("#8fa58a", 0.8), 0.35)
					x4 += 10.0
				row += 1
				y4 += 8.5
		"brick":
			var r := 0
			var y5 := 0.0
			while y5 < WALL_H:
				ci.draw_line(Vector2(0, -y5), Vector2(W, -y5), Color("#d8b39b", 0.6), 0.4)
				var x5 := 0.0 if r % 2 else 4.2
				while x5 < W:
					ci.draw_line(Vector2(x5, -y5), Vector2(x5, -y5 - 3.4), Color("#d8b39b", 0.6), 0.4)
					if int(x5 * 7.0 + y5 * 13.0) % 5 == 0:
						ci.draw_rect(Rect2(x5 + 0.2, -y5 - 3.2, minf(8.0, W - x5), 3.0), Color(b, 0.35))
					x5 += 8.4
				r += 1
				y5 += 3.4
		"panel":
			var n := maxi(3, int(W / 26.0))
			var pw := W / n
			for i in n:
				for yy in [[7.0, 30.0], [38.0, WALL_H - 5.0]]:
					var pr := Rect2(i * pw + 3.0, -float(yy[1]), pw - 6.0, float(yy[1]) - float(yy[0]))
					ci.draw_rect(pr, Color(b, 0.55))
					ci.draw_rect(pr, Color(Palette.INK, 0.28), false, 0.35)
					ci.draw_rect(pr.grow(-1.2), Color(1, 1, 1, 0.12), false, 0.35)
			_r(ci, 0, 33.0, W, 35.4, a.lightened(0.1), 0.3)
		"damask":
			var r6 := 0
			var y6 := 9.0
			while y6 < WALL_H:
				var x6 := 7.0 + (7.0 if r6 % 2 else 0.0)
				while x6 < W - 3.0:
					var c6 := Vector2(x6, -y6)
					ci.draw_colored_polygon(PackedVector2Array([c6 + Vector2(0, -4.6), c6 + Vector2(1.6, -1.4), c6 + Vector2(3.2, 0.6), c6 + Vector2(1.2, 1.2), c6 + Vector2(0, 3.6), c6 + Vector2(-1.2, 1.2), c6 + Vector2(-3.2, 0.6), c6 + Vector2(-1.6, -1.4)]), Color(b, 0.75))
					x6 += 14.0
				r6 += 1
				y6 += 9.0

static func _fx(x: float, d: float, W: float) -> Vector2:
	# a floor point: x along the back wall, d (0..1) of the way toward you
	var c := W * 0.5
	return Vector2(c + (x - c) * (1.0 + d * (SIDE / c)), d * FLOOR_D * 0.72)

static func _draw_floor(ci: CanvasItem, W: float, a: Color, b: Color, how: String) -> void:
	_poly(ci, [_fx(0, 0, W), _fx(W, 0, W), _fx(W, 1.4, W), _fx(0, 1.4, W)], a, 0.0)
	match how:
		"boards":
			var x := 0.0
			var i := 0
			while x < W:
				if i % 3 == 1:
					ci.draw_colored_polygon(PackedVector2Array([_fx(x, 0, W), _fx(minf(W, x + 7.0), 0, W), _fx(minf(W, x + 7.0), 1.4, W), _fx(x, 1.4, W)]), Color(b, 0.28))
				ci.draw_line(_fx(x, 0, W), _fx(x, 1.4, W), Color(b.darkened(0.2), 0.8), 0.35, true)
				var j := fmod(x * 3.7, 1.2)
				ci.draw_line(_fx(x, j, W), _fx(minf(W, x + 7.0), j, W), Color(b.darkened(0.2), 0.7), 0.35, true)
				x += 7.0
				i += 1
		"hex", "herring":
			DA.floor(ci, how, a, b, W, func(x, d): return _fx(x, d, W))
		"check", "tile":
			var cell := 12.0 if how == "check" else 10.0
			var rows := [0.0, 0.2, 0.46, 0.8, 1.4]
			for r in 4:
				var k := 0
				var x2 := 0.0
				while x2 < W:
					var q := PackedVector2Array([_fx(x2, rows[r], W), _fx(minf(W, x2 + cell), rows[r], W), _fx(minf(W, x2 + cell), rows[r + 1], W), _fx(x2, rows[r + 1], W)])
					if how == "check":
						if (k + r) % 2 == 0:
							ci.draw_colored_polygon(q, b)
					else:
						if (k * 7 + r * 3) % 4 == 0:
							ci.draw_colored_polygon(q, Color(b, 0.3))
						ci.draw_polyline(q, Color("#ecd3bd", 0.7), 0.4, true)
					x2 += cell
					k += 1

static func _draw_rug(ci: CanvasItem, W: float) -> void:
	var rg := pick("rug", get_style("rug"))
	if str(rg[4]) == "":
		return
	var a := Color(str(rg[2]))
	var b := Color(str(rg[3]))
	var half := minf(W * 0.38, 62.0)
	var c := W * 0.5
	if str(rg[4]) in ["blooms", "star", "tiger"]:
		DA.rug(ci, str(rg[4]), a, b, c, half)
		return
	if str(rg[4]) == "oval":
		var ctr := Vector2(c, 12.5)
		for k in 5:
			var p := _oval(ctr, Vector2(half - k * 8.0, 7.6 - k * 1.45))
			ci.draw_colored_polygon(p, a if k % 2 == 0 else b)
			p.append(p[0])
			ci.draw_polyline(p, Color(Palette.INK, 0.8 if k == 0 else 0.3), 0.4 if k == 0 else 0.25, true)
		return
	var tr := func(u: float, v: float) -> Vector2:
		var y := 5.0 + v * 15.0
		return Vector2(c + u * half * (1.0 + y / FLOOR_D * 0.16), y)
	_poly(ci, [tr.call(-1.0, 0.0), tr.call(1.0, 0.0), tr.call(1.0, 1.0), tr.call(-1.0, 1.0)], a, 0.45)
	if str(rg[4]) == "stripes":
		for k in range(0, 9):
			var v0 := k / 9.0
			if k % 2 == 1:
				_poly(ci, [tr.call(-1.0, v0), tr.call(1.0, v0), tr.call(1.0, v0 + 0.11), tr.call(-1.0, v0 + 0.11)], b, 0.0)
	else:
		for m in [0.06, 0.13]:
			var q := PackedVector2Array([tr.call(-1.0 + m, m * 1.8), tr.call(1.0 - m, m * 1.8), tr.call(1.0 - m, 1.0 - m * 1.8), tr.call(-1.0 + m, 1.0 - m * 1.8), tr.call(-1.0 + m, m * 1.8)])
			ci.draw_polyline(q, b, 0.5, true)
		for k in range(-3, 4):
			var o: Vector2 = tr.call(k * 0.25, 0.5)
			ci.draw_colored_polygon(PackedVector2Array([o + Vector2(0, -2.6), o + Vector2(4.2, 0), o + Vector2(0, 2.6), o + Vector2(-4.2, 0)]), Color(b, 0.85) if k % 2 == 0 else a.lightened(0.18))
	for sx in [-1.0, 1.0]:
		for k in 9:
			var e: Vector2 = tr.call(sx, (k + 0.5) / 9.0)
			ci.draw_line(e, e + Vector2(sx * 1.6, 0.2), b, 0.35, true)

static func _draw_sign(ci: CanvasItem, W: float) -> void:
	var s := pick("sign", get_style("sign"))
	if str(s[2]) == "":
		return
	var col := Color(str(s[2]))
	var c := W * 0.5
	# (it hangs above CEIL, so nothing on the wall ever covers it)
	var w := 34.0
	for x in [-w * 0.38, w * 0.38]:
		ci.draw_line(Vector2(c + x, -WALL_H - 6.0), Vector2(c + x, -WALL_H + 2.0), Palette.BRASS_DARK, 0.5)
	var own := DC.entry("sign", str(s[0]))
	if not own.is_empty():
		var ink := DA.sign_board(ci, str(own.how), own.colors, Vector2(c, -WALL_H + 2.8), w * 0.5)
		_text(ci, Palette.font_hand if str(own.how) in ["slate", "neon"] else Palette.font_title_bold, sign_name(), Vector2(c, -WALL_H + 4.0), w - (8.0 if str(own.how) in ["arrow", "oval"] else 5.0), 3.4, ink)
		return
	_r(ci, c - w * 0.5, WALL_H - 6.0, c + w * 0.5, WALL_H + 0.4, col, 0.55)
	ci.draw_rect(Rect2(c - w * 0.5 + 0.9, -WALL_H + 0.4, w - 1.8, 4.8), Color(Palette.BRASS_LIGHT, 0.8), false, 0.35)
	_text(ci, Palette.font_title_bold, sign_name(), Vector2(c, -WALL_H + 4.0), w - 4.0, 3.4, Palette.PAPER)

## Text in inches: drawn big and scaled down, so it stays crisp at every distance.
static func _text(ci: CanvasItem, f: Font, t: String, at: Vector2, w: float, h: float, col: Color) -> void:
	var fs := 64
	var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var k := minf(h / float(fs) * 1.25, w / tw)
	ci.draw_set_transform(at, 0.0, Vector2(k, k))
	ci.draw_string(f, Vector2(-tw * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Lights that hang down the wall, behind the stock.
static func draw_back(ci: CanvasItem, W: float, t: float) -> void:
	var lm := DC.entry("lamps", get_style("lamps"))
	if str(lm.get("how", "")) == "curtain":
		DA.lamps(ci, "curtain", lm.colors, W, -WALL_H, t)

## Lamps hang in front of the wall and over the stock; `t` in seconds (they breathe a little).
static func draw_lamps(ci: CanvasItem, W: float, t: float) -> void:
	var gr := DC.entry("garland", get_style("garland"))
	if not gr.is_empty():
		DA.garland(ci, str(gr.how), gr.colors, W, -WALL_H)
	var lm := DC.entry("lamps", get_style("lamps"))
	if lm.is_empty():
		_draw_lights(ci, W, t)
	elif str(lm.how) != "curtain":
		DA.lamps(ci, str(lm.how), lm.colors, W, -WALL_H, t)
	_draw_sign(ci, W)   # (in front of a string of bulbs, so the name can be read)

static func _draw_lights(ci: CanvasItem, W: float, t: float) -> void:
	match get_style("lamps"):
		"bulbs":
			var n := int(W / 9.0)
			var prev := Vector2(0, -WALL_H + 2.0)
			for i in range(1, n + 1):
				var x := W * i / n
				var p := Vector2(x, -WALL_H + 2.0 + 2.8 * absf(sin(x / 24.0 * PI)))
				ci.draw_line(prev, p, Color("#2f2a26"), 0.35, true)
				var gl := 0.75 + 0.25 * sin(t * 1.7 + i * 1.3)
				ci.draw_circle(p + Vector2(0, 1.9), 3.4, Color(1, 0.84, 0.5, 0.16 * gl))
				ci.draw_circle(p + Vector2(0, 1.6), 1.05, Color("#ffe6a6"))
				ci.draw_arc(p + Vector2(0, 1.6), 1.05, 0, TAU, 14, Palette.INK, 0.25, true)
				ci.draw_rect(Rect2(p.x - 0.4, p.y, 0.8, 0.8), Palette.BRASS_DARK)
				prev = p
		"lantern":
			var cols := ["#e8a46a", "#d9786a", "#efe0b8", "#8fb0a8"]
			var m := maxi(3, int(W / 34.0))
			for i in m:
				var x := W * (i + 0.5) / m
				var drop := 5.0 + 3.0 * float(i % 2)
				var c := Vector2(x + 0.3 * sin(t * 0.9 + i), -WALL_H + drop + 5.0)
				ci.draw_line(Vector2(x, -WALL_H), c, Palette.INK, 0.25)
				ci.draw_circle(c, 9.0, Color(1, 0.86, 0.55, 0.12))
				var ov := _oval(c, Vector2(5.0, 4.4), 28)
				ci.draw_colored_polygon(ov, Color(cols[i % 4]).lightened(0.12))
				for k in range(-2, 3):
					ci.draw_line(c + Vector2(-sqrt(1.0 - pow(k * 1.6 / 4.4, 2)) * 5.0, k * 1.6), c + Vector2(sqrt(1.0 - pow(k * 1.6 / 4.4, 2)) * 5.0, k * 1.6), Color(Palette.INK, 0.3), 0.25)
				ov.append(ov[0])
				ci.draw_polyline(ov, Palette.INK, 0.4, true)
		"sconce":
			for x in [7.0, W - 7.0]:
				var c := Vector2(x, -70.0)
				var gl := 0.85 + 0.15 * sin(t * 2.1 + x)
				ci.draw_circle(c, 17.0, Color(1, 0.85, 0.5, 0.12 * gl))
				ci.draw_circle(c, 10.0, Color(1, 0.87, 0.55, 0.16 * gl))
				_r(ci, x - 0.9, 62.0, x + 0.9, 69.0, Palette.BRASS, 0.35)
				_poly(ci, [c + Vector2(-2.2, 1.0), c + Vector2(2.2, 1.0), c + Vector2(3.6, -5.0), c + Vector2(-3.6, -5.0)], Color("#ffeec0"), 0.4)

# ============================================================================================ the mall's furniture
## A cloth over the front of a surface: from y0 (the drape's foot) up to the top's front edge y1.
static func _drape(ci: CanvasItem, x0: float, x1: float, y0: float, y1: float, col: Color, id := "") -> void:
	var w := x1 - x0
	var n := maxi(3, roundi(w / 4.2))
	var step := w / n
	var pts: Array = [Vector2(x0, -y1), Vector2(x1, -y1)]
	for i in n:
		var xr := x1 - i * step
		for k in range(0, 7):
			var u := k / 6.0
			pts.append(Vector2(xr - step * u, -y0 + sin(u * PI) * step * 0.3))
	_poly(ci, pts, col)
	var own := DC.entry("cloth", id)
	if not own.is_empty():
		DA.cloth(ci, str(own.how), own.colors, x0 + 0.2, x1 - 0.2, y0, y1 - 0.2)
	for i in range(1, n):
		var x := x0 + i * step
		ci.draw_line(Vector2(x, -y0), Vector2(x + (0.4 if i % 2 else -0.4), -lerpf(y0, y1, 0.8)), Color(Palette.INK, 0.22), 0.3, true)
	for i in n:
		var xm := x0 + (i + 0.5) * step
		ci.draw_circle(Vector2(xm, -y0 - 0.2), 0.32, Color(1, 1, 1, 0.55))
	ci.draw_line(Vector2(x0 + 0.4, -y0 - 1.3), Vector2(x1 - 0.4, -y0 - 1.3), Color(1, 1, 1, 0.35), 0.3)

static func _slab(ci: CanvasItem, x0: float, x1: float, yb: float, yf: float, col: Color, thick := 1.3) -> void:
	_poly(ci, [Vector2(x0 + 0.8, -yb), Vector2(x1 - 0.8, -yb), Vector2(x1, -yf), Vector2(x0, -yf)], col.lightened(0.1), 0.35)
	_r(ci, x0, yf - thick, x1, yf, col.darkened(0.08), 0.35)

## One of the mall's pieces with its foot at the origin.
static func draw_fixture(ci: CanvasItem, f: Dictionary) -> void:
	var w := float(f.w) * 0.5
	var h := float(f.h)
	var cl := str(f.get("cloth", ""))
	if cl == "" and bool(f.get("fill", false)):
		cl = get_style("cloth")
	var surf: Array = f.surf
	var wood := Color("#b08a5e")
	var grey := Color("#9a9488")
	if str(f.on) != "wall":
		ci.draw_colored_polygon(_oval(Vector2(0.6, 0.2), Vector2(w * 1.03, 1.3)), Color(0.16, 0.09, 0.05, 0.25))
	var eg := DC.entry("edge", get_style("edge"))
	if str(f.kind).begins_with("prop_"):
		DA.prop(ci, str(DC.entry("prop", str(f.kind).substr(5)).get("how", "")))
		return
	match str(f.kind):
		"table":
			var top: Array = surf[0]
			for x in [-w + 2.0, w - 3.6]:
				_r(ci, x, 0.0, x + 1.6, float(top[1]) - 1.0, grey, 0.35)
			ci.draw_line(Vector2(-w + 3.0, -3.0), Vector2(w - 3.0, -3.0), Palette.INK, 1.1)
			ci.draw_line(Vector2(-w + 3.0, -3.0), Vector2(w - 3.0, -3.0), grey, 0.5)
			var tc := cloth_col(cl) if cl != "" else wood
			_slab(ci, float(top[2]) - 1.0, float(top[3]) + 1.0, float(top[0]) + 0.3, float(top[1]) - 0.1, tc)
			if cl != "":
				_drape(ci, float(top[2]) - 1.0, float(top[3]) + 1.0, maxf(4.0, float(top[1]) - 8.0), float(top[1]) - 0.1, tc, cl)
		"shelves":
			_r(ci, -w, 0.0, w, h, Color("#7d5a3c"), 0.45)
			_r(ci, -w + 1.4, 1.4, w - 1.4, h - 1.0, Color("#8f6a49"), 0.3)
			for k in range(1, 5):
				ci.draw_line(Vector2(lerpf(-w, w, k / 5.0), -2), Vector2(lerpf(-w, w, k / 5.0), -h + 1), Color(Palette.INK, 0.14), 0.3)
			for sf in surf:
				_poly(ci, [Vector2(float(sf[2]) - 0.2, -float(sf[0]) - 0.2), Vector2(float(sf[3]) + 0.2, -float(sf[0]) - 0.2), Vector2(float(sf[3]) + 0.8, -float(sf[1])), Vector2(float(sf[2]) - 0.8, -float(sf[1]))], wood.lightened(0.12), 0.25)
				_r(ci, float(sf[2]) - 0.8, float(sf[1]) - 1.5, float(sf[3]) + 0.8, float(sf[1]), wood, 0.35)
				if not eg.is_empty():
					DA.edge(ci, str(eg.how), eg.colors, float(sf[2]) - 0.6, float(sf[3]) + 0.6, float(sf[1]) - 0.4)
				elif cl != "":
					_edging(ci, float(sf[2]) - 0.6, float(sf[3]) + 0.6, float(sf[1]) - 0.4, cloth_col(cl))
				ci.draw_rect(Rect2(float(sf[2]), -float(sf[1]) + 1.6, float(sf[3]) - float(sf[2]), 1.6), Color(0.15, 0.08, 0.05, 0.18))
			for x in [-w, w - 1.4]:
				_r(ci, x, 0.0, x + 1.4, h, wood.darkened(0.05), 0.35)
		"wallshelf":
			for x in [-w * 0.62, w * 0.62]:
				_poly(ci, [Vector2(x - 0.7, -0.6), Vector2(x + 0.7, -0.6), Vector2(x + 0.5, 4.2), Vector2(x - 0.5, 4.2)], Palette.BRASS_DARK, 0.3)
			ci.draw_rect(Rect2(-w + 0.6, 0.0, w * 2.0 - 1.2, 1.8), Color(0.15, 0.08, 0.05, 0.2))
			_slab(ci, -w, w, 2.0, 1.4, wood, 1.4)
			if not eg.is_empty():
				DA.edge(ci, str(eg.how), eg.colors, -w + 0.2, w - 0.2, 1.0)
			elif cl != "":
				_edging(ci, -w + 0.2, w - 0.2, 1.0, cloth_col(cl))
		"case":
			_r(ci, -w, 0.0, w, 4.5, Palette.WOOD, 0.45)
			_r(ci, -w, 4.5, w, h - 1.2, Color("#7f8f8c"), 0.45)
			_r(ci, -w + 1.4, 5.0, w - 1.4, h - 1.6, Color("#b9ccca"), 0.3)
			for sf in surf.slice(1):
				var vel := cloth_col(cl) if cl != "" else Color("#6b3a4a")
				_poly(ci, [Vector2(float(sf[2]) + 0.6, -float(sf[0])), Vector2(float(sf[3]) - 0.6, -float(sf[0])), Vector2(float(sf[3]), -float(sf[1])), Vector2(float(sf[2]), -float(sf[1]))], vel, 0.25)
				_r(ci, float(sf[2]), float(sf[1]) - 0.8, float(sf[3]), float(sf[1]), Color("#dfe9e6"), 0.25)
			_r(ci, -w - 0.3, h - 1.4, w + 0.3, h, Palette.WOOD_LIGHT, 0.4)
		"crate":
			_r(ci, -w, 0.0, w, h, Color("#8a6a48"), 0.4)
			for k in 3:
				_r(ci, -w, 0.5 + k * 3.9, w, 3.7 + k * 3.9, Color("#c49f70") if k != 1 else Color("#bb9464"), 0.3)
			for x in [-w, w - 1.6]:
				_r(ci, x, 0.0, x + 1.6, h, Color("#a98457"), 0.3)
			ci.draw_circle(Vector2(0, -6.2), 1.5, Color("#a8443a"))
			ci.draw_line(Vector2(0, -7.6), Vector2(0.6, -8.8), Color("#5f7d5a"), 0.4)
		"plinth":
			var c := cloth_col(cl) if cl != "" else Color("#e9dfc8")
			_r(ci, -w, 0.0, w, 2.6, c.darkened(0.08), 0.4)
			_r(ci, -w + 1.4, 2.6, w - 1.4, h - 2.4, c, 0.4)
			for x in [-w + 3.4, -w + 5.6, w - 5.6, w - 3.4]:
				ci.draw_line(Vector2(x, -4.4), Vector2(x, -h + 4.0), Color(Palette.INK, 0.2), 0.35)
			_slab(ci, -w, w, h, h - 1.0, c, 1.6)
		"stand":
			for sf in surf:
				if str(sf[5]) == "under":
					continue
				var c2 := cloth_col(cl) if cl != "" else wood
				var x0 := float(sf[2]) - 0.6
				var x1 := float(sf[3]) + 0.6
				_r(ci, x0 + 1.0, 0.0, x1 - 1.0, float(sf[1]) - 1.0, wood.darkened(0.15), 0.4)
				_slab(ci, x0, x1, float(sf[0]), float(sf[1]), c2)
				if cl != "":
					_drape(ci, x0, x1, maxf(2.0, float(sf[1]) - 9.0), float(sf[1]), c2, cl)

static func _edging(ci: CanvasItem, x0: float, x1: float, y: float, col: Color) -> void:
	var n := maxi(4, roundi((x1 - x0) / 2.0))
	var st := (x1 - x0) / n
	for i in n:
		var c := Vector2(x0 + (i + 0.5) * st, -y + 0.7)
		var p := PackedVector2Array([c + Vector2(-st * 0.5, -0.8), c + Vector2(st * 0.5, -0.8), c + Vector2(st * 0.36, 0.6), c + Vector2(0, 1.0), c + Vector2(-st * 0.36, 0.6)])
		ci.draw_colored_polygon(p, col)
		p.append(p[0])
		ci.draw_polyline(p, Color(Palette.INK, 0.5), 0.16, true)

## What goes over the stock: the glass of a case or a secretary's doors.
static func draw_glass(ci: CanvasItem, surf: Array) -> void:
	for sf in surf:
		if str(sf[5]) != "glass":
			continue
		var r := Rect2(float(sf[2]) - 0.3, -float(sf[1]) - float(sf[4]), float(sf[3]) - float(sf[2]) + 0.6, float(sf[4]))
		ci.draw_rect(r, Color(0.86, 0.95, 0.96, 0.14))
		for k in 2:
			var x := r.position.x + r.size.x * (0.14 + 0.1 * k)
			ci.draw_line(Vector2(x + r.size.y * 0.45, r.position.y + 0.8), Vector2(x, r.end.y - 0.8), Color(1, 1, 1, 0.4 - 0.15 * k), 0.8 - 0.3 * k, true)
