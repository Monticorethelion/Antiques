class_name PIcons
extends RefCounted
## Procedural line icons, drawn with anti-aliased strokes so they stay crisp at any size.
##   PIcons.draw(canvas_item, "history", center, size, colour[, stroke])
## Names: back, close, history, auto, skip, eye, eye_off, gear, check, coin, star, clock, calendar,
##        home, bag, note, plus, minus, info, search, tag, speech, sound, play, rent, menu, sparkle,
##        stow (an arrow down into a box: "put it away in the stockroom"),
##        trend (a zigzag rising to an arrowhead over a baseline: the notebook's Market tab, rw4),
##        people (two heads and shoulders, one behind the other: the notebook's People tab, rw12),
##        gift (a parcel tied with string and a bow: a piece set aside for a friend, rw14)

const NAMES := ["back", "close", "history", "auto", "skip", "eye", "eye_off", "gear", "check", "coin", "star",
	"clock", "calendar", "home", "bag", "note", "plus", "minus", "info", "search", "tag", "speech", "sound",
	"play", "rent", "menu", "sparkle", "stow", "trend", "people", "gift"]

static func _arc(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, col: Color, w: float) -> void:
	ci.draw_arc(c, r, a0, a1, 32, col, w, true)

static func _pl(ci: CanvasItem, pts: Array, col: Color, w: float, s: float, c: Vector2) -> void:
	var p := PackedVector2Array()
	for v in pts:
		p.append(c + Vector2(v) * s)
	ci.draw_polyline(p, col, w, true)

static func _poly(ci: CanvasItem, pts: Array, col: Color, s: float, c: Vector2) -> void:
	if s < 0.75 or pts.size() < 3 or col.a <= 0.0:
		return
	var p := PackedVector2Array()
	for v in pts:
		p.append(c + Vector2(v) * s)
	ci.draw_colored_polygon(p, col)
	p.append(p[0])
	ci.draw_polyline(p, col, 1.2, true)

## `size` is the icon's full width in px; coordinates below are in a -1..1 box.
static func draw(ci: CanvasItem, name: String, c: Vector2, size: float, col: Color, w: float = -1.0) -> void:
	var s := size * 0.5
	if w < 0:
		w = maxf(2.0, size * 0.1)
	match name:
		"back":
			_pl(ci, [Vector2(0.15, -0.6), Vector2(-0.45, 0), Vector2(0.15, 0.6)], col, w, s, c)
			_pl(ci, [Vector2(-0.4, 0), Vector2(0.65, 0)], col, w, s, c)
		"close":
			_pl(ci, [Vector2(-0.55, -0.55), Vector2(0.55, 0.55)], col, w, s, c)
			_pl(ci, [Vector2(0.55, -0.55), Vector2(-0.55, 0.55)], col, w, s, c)
		"history":
			# scroll with lines
			_arc(ci, c + Vector2(-0.55, -0.55) * s, 0.18 * s, PI * 0.5, PI * 2.0, col, w * 0.8)
			_pl(ci, [Vector2(-0.55, -0.73), Vector2(0.5, -0.73), Vector2(0.5, 0.55)], col, w * 0.8, s, c)
			_pl(ci, [Vector2(-0.37, -0.55), Vector2(-0.37, 0.73), Vector2(0.68, 0.73)], col, w * 0.8, s, c)
			_arc(ci, c + Vector2(0.5, 0.55) * s, 0.18 * s, -PI * 0.5, PI, col, w * 0.8)
			for yy in [-0.3, 0.0, 0.3]:
				_pl(ci, [Vector2(-0.18, yy), Vector2(0.3, yy)], col, w * 0.6, s, c)
		"auto", "play":
			_poly(ci, [Vector2(-0.35, -0.55), Vector2(0.55, 0), Vector2(-0.35, 0.55)], col, s, c)
			if name == "auto":
				_arc(ci, c, 0.88 * s, -PI * 0.35, PI * 1.25, col, w * 0.6)
		"skip":
			_poly(ci, [Vector2(-0.7, -0.5), Vector2(0.0, 0), Vector2(-0.7, 0.5)], col, s, c)
			_poly(ci, [Vector2(-0.05, -0.5), Vector2(0.65, 0), Vector2(-0.05, 0.5)], col, s, c)
			_pl(ci, [Vector2(0.75, -0.5), Vector2(0.75, 0.5)], col, w * 0.8, s, c)
		"eye", "eye_off":
			var top := PackedVector2Array()
			var bot := PackedVector2Array()
			for i in 17:
				var t := float(i) / 16.0
				var x := lerpf(-0.8, 0.8, t)
				var y := 0.5 * sin(t * PI)
				top.append(c + Vector2(x, -y) * s)
				bot.append(c + Vector2(x, y) * s)
			ci.draw_polyline(top, col, w * 0.8, true)
			ci.draw_polyline(bot, col, w * 0.8, true)
			ci.draw_circle(c, 0.22 * s, col)
			if name == "eye_off":
				_pl(ci, [Vector2(-0.7, 0.7), Vector2(0.7, -0.7)], col, w, s, c)
		"gear":
			for i in 8:
				var a := TAU * i / 8.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * 0.45 * s, c + Vector2(cos(a), sin(a)) * 0.8 * s, col, w * 1.3, true)
			_arc(ci, c, 0.5 * s, 0, TAU, col, w)
			_arc(ci, c, 0.18 * s, 0, TAU, col, w * 0.7)
		"check":
			_pl(ci, [Vector2(-0.6, 0.0), Vector2(-0.15, 0.45), Vector2(0.65, -0.5)], col, w * 1.2, s, c)
		"coin":
			_arc(ci, c, 0.8 * s, 0, TAU, col, w * 0.8)
			var f: Font = Palette.font_ui_black
			var fs := int(size * 0.95)
			var tw := f.get_string_size("$", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			ci.draw_string(f, c + Vector2(-tw * 0.5, fs * 0.36), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		"star", "sparkle":
			var pts := []
			var n := 5 if name == "star" else 4
			for i in n * 2:
				var a := -PI / 2 + PI * i / n
				var r := 0.8 if i % 2 == 0 else (0.36 if name == "star" else 0.22)
				pts.append(Vector2(cos(a), sin(a)) * r)
			_poly(ci, pts, col, s, c)
		"clock":
			_arc(ci, c, 0.75 * s, 0, TAU, col, w)
			_pl(ci, [Vector2(0, -0.45), Vector2(0, 0), Vector2(0.32, 0.2)], col, w * 0.9, s, c)
		"calendar":
			ci.draw_rect(Rect2(c + Vector2(-0.7, -0.55) * s, Vector2(1.4, 1.25) * s), col, false, w * 0.8)
			ci.draw_rect(Rect2(c + Vector2(-0.7, -0.55) * s, Vector2(1.4, 0.35) * s), col)
			_pl(ci, [Vector2(-0.35, -0.8), Vector2(-0.35, -0.45)], col, w * 0.8, s, c)
			_pl(ci, [Vector2(0.35, -0.8), Vector2(0.35, -0.45)], col, w * 0.8, s, c)
			for yy in [0.15, 0.45]:
				for xx in [-0.38, 0.0, 0.38]:
					ci.draw_circle(c + Vector2(xx, yy) * s, 0.08 * s, col)
		"home":
			_pl(ci, [Vector2(-0.8, -0.05), Vector2(0, -0.75), Vector2(0.8, -0.05)], col, w, s, c)
			_pl(ci, [Vector2(-0.55, -0.25), Vector2(-0.55, 0.7), Vector2(0.55, 0.7), Vector2(0.55, -0.25)], col, w, s, c)
			_pl(ci, [Vector2(-0.15, 0.7), Vector2(-0.15, 0.25), Vector2(0.15, 0.25), Vector2(0.15, 0.7)], col, w * 0.8, s, c)
		"bag":
			_pl(ci, [Vector2(-0.65, -0.25), Vector2(-0.75, 0.75), Vector2(0.75, 0.75), Vector2(0.65, -0.25), Vector2(-0.65, -0.25)], col, w, s, c)
			_arc(ci, c + Vector2(0, -0.25) * s, 0.35 * s, PI, TAU, col, w * 0.8)
		"note":
			_pl(ci, [Vector2(-0.6, -0.75), Vector2(0.35, -0.75), Vector2(0.6, -0.5), Vector2(0.6, 0.75), Vector2(-0.6, 0.75), Vector2(-0.6, -0.75)], col, w * 0.8, s, c)
			for yy in [-0.3, 0.0, 0.3]:
				_pl(ci, [Vector2(-0.35, yy), Vector2(0.35, yy)], col, w * 0.6, s, c)
		"plus":
			_pl(ci, [Vector2(-0.6, 0), Vector2(0.6, 0)], col, w * 1.2, s, c)
			_pl(ci, [Vector2(0, -0.6), Vector2(0, 0.6)], col, w * 1.2, s, c)
		"minus":
			_pl(ci, [Vector2(-0.6, 0), Vector2(0.6, 0)], col, w * 1.2, s, c)
		"info":
			_arc(ci, c, 0.75 * s, 0, TAU, col, w * 0.8)
			ci.draw_circle(c + Vector2(0, -0.38) * s, 0.1 * s, col)
			_pl(ci, [Vector2(0, -0.12), Vector2(0, 0.45)], col, w, s, c)
		"search":
			_arc(ci, c + Vector2(-0.15, -0.15) * s, 0.45 * s, 0, TAU, col, w)
			_pl(ci, [Vector2(0.18, 0.18), Vector2(0.7, 0.7)], col, w * 1.3, s, c)
		"tag":
			_pl(ci, [Vector2(-0.75, -0.1), Vector2(-0.1, -0.75), Vector2(0.75, -0.75), Vector2(0.75, 0.1), Vector2(0.1, 0.75), Vector2(-0.75, -0.1)], col, w * 0.8, s, c)
			ci.draw_circle(c + Vector2(0.38, -0.38) * s, 0.12 * s, col)
		"speech":
			_pl(ci, [Vector2(-0.75, -0.6), Vector2(0.75, -0.6), Vector2(0.75, 0.3), Vector2(-0.1, 0.3), Vector2(-0.45, 0.7), Vector2(-0.4, 0.3), Vector2(-0.75, 0.3), Vector2(-0.75, -0.6)], col, w * 0.8, s, c)
		"sound":
			_poly(ci, [Vector2(-0.75, -0.25), Vector2(-0.4, -0.25), Vector2(0.0, -0.6), Vector2(0.0, 0.6), Vector2(-0.4, 0.25), Vector2(-0.75, 0.25)], col, s, c)
			_arc(ci, c + Vector2(0.05, 0) * s, 0.35 * s, -0.9, 0.9, col, w * 0.7)
			_arc(ci, c + Vector2(0.05, 0) * s, 0.65 * s, -0.9, 0.9, col, w * 0.7)
		"rent":
			_pl(ci, [Vector2(-0.75, 0.0), Vector2(0, -0.7), Vector2(0.75, 0.0)], col, w, s, c)
			_pl(ci, [Vector2(-0.55, -0.15), Vector2(-0.55, 0.7), Vector2(0.55, 0.7), Vector2(0.55, -0.15)], col, w * 0.8, s, c)
			_pl(ci, [Vector2(0.0, 0.0), Vector2(0.0, 0.5)], col, w * 0.7, s, c)
		"stow":
			# open box with an arrow dropping into it
			_pl(ci, [Vector2(-0.75, -0.05), Vector2(-0.75, 0.75), Vector2(0.75, 0.75), Vector2(0.75, -0.05)], col, w * 0.9, s, c)
			_pl(ci, [Vector2(-0.75, -0.05), Vector2(-0.95, -0.3)], col, w * 0.8, s, c)
			_pl(ci, [Vector2(0.75, -0.05), Vector2(0.95, -0.3)], col, w * 0.8, s, c)
			_pl(ci, [Vector2(0, -0.85), Vector2(0, 0.35)], col, w, s, c)
			_pl(ci, [Vector2(-0.32, 0.05), Vector2(0, 0.37), Vector2(0.32, 0.05)], col, w, s, c)
		"trend":
			# axes, then a line zigzagging up to an arrowhead
			_pl(ci, [Vector2(-0.8, -0.75), Vector2(-0.8, 0.75), Vector2(0.85, 0.75)], col, w * 0.7, s, c)
			_pl(ci, [Vector2(-0.6, 0.4), Vector2(-0.2, -0.05), Vector2(0.1, 0.2), Vector2(0.55, -0.4)], col, w, s, c)
			_poly(ci, [Vector2(0.75, -0.65), Vector2(0.72, -0.18), Vector2(0.32, -0.55)], col, s, c)
		"people":
			# a friend behind (smaller, to the right), then one in front
			_arc(ci, c + Vector2(0.38, -0.38) * s, 0.24 * s, 0, TAU, col, w * 0.75)
			_arc(ci, c + Vector2(0.38, 0.55) * s, 0.42 * s, PI * 1.08, PI * 1.62, col, w * 0.75)
			_arc(ci, c + Vector2(-0.22, -0.2) * s, 0.3 * s, 0, TAU, col, w * 0.85)
			_arc(ci, c + Vector2(-0.22, 0.85) * s, 0.6 * s, PI * 1.02, PI * 1.98, col, w * 0.85)
		"gift":
			# a parcel tied with string, a bow on top
			_pl(ci, [Vector2(-0.75, -0.25), Vector2(-0.75, 0.8), Vector2(0.75, 0.8), Vector2(0.75, -0.25), Vector2(-0.75, -0.25)], col, w * 0.85, s, c)
			_pl(ci, [Vector2(0.0, -0.25), Vector2(0.0, 0.8)], col, w * 0.7, s, c)
			_pl(ci, [Vector2(-0.75, 0.25), Vector2(0.75, 0.25)], col, w * 0.7, s, c)
			_arc(ci, c + Vector2(-0.28, -0.52) * s, 0.26 * s, 0, TAU, col, w * 0.7)
			_arc(ci, c + Vector2(0.28, -0.52) * s, 0.26 * s, 0, TAU, col, w * 0.7)
		"menu":
			for yy in [-0.5, 0.0, 0.5]:
				_pl(ci, [Vector2(-0.65, yy), Vector2(0.65, yy)], col, w, s, c)
		_:
			ci.draw_circle(c, 0.3 * s, col)
