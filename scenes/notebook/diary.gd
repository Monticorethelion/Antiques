extends RefCounted
## Rosalind's diary pages for the notebook "Notes" tab, plus the pencil sketches drawn beside them.
## Each spread = [left page, right page]; a page has optional title, entries [{date, text}], sketch.

const SPREADS := [
	[
		{"title": "Rosalind's Notes", "entries": [
			{"date": "March 3rd", "text": "Saw a celadon creamer at Albright's. June wanted $400 and wouldn't budge an inch. The spur mark was pressed in, not printed. It's real. Didn't have the money. Kicked myself all the way home."},
		], "sketch": "flower"},
		{"entries": [
			{"date": "April 19th", "text": "Pop always said the Larkspur works fired one last service the week before the flood of '27. Teapot, creamer, sugar bowl, cake stand and the tall iris vase. Five pieces. Old Mr Ashby gave them away. But to whom?"},
		], "sketch": "mark"},
	],
	[
		{"entries": [
			{"date": "June 2nd", "text": "Found the SUGAR BOWL at an estate on Orchard Lane. $18, in a box of kitchen junk! Dot says I danced. I did not dance."},
			{"date": "June 9th", "text": "Vivian Thorne asked after 'Rosalind's little obsession' today. Smiled like a cat with a canary. She's looking too."},
		], "sketch": "tag"},
		{"entries": [
			{"date": "July 14th", "text": "The teapot: the lid knob is a closed bud. Fakes get the bud wrong. Too fat, too shiny, glaze too even."},
		], "sketch": "teapot"},
	],
	[
		{"entries": [
			{"date": "Sept. 30th", "text": "The postcards! The Riverbend mill card shows the waterwheel AND the delivery cart outside. Same crates as in the Ashby photos. Follow the cart, follow the pieces."},
			{"date": "Oct. 12th", "text": "Hands aren't what they were. The booth has to go to somebody."},
		], "sketch": "cart"},
		{"entries": [
			{"text": "If you're reading this, kiddo: the vase is the keystone. Don't let Vivian have it. And don't let anybody rush you on a price.\n\n                                    — R."},
		], "sketch": "map"},
	],
]

const PEN := Color("#5a4a40")
const VIO := Color("#6c5fa8")

static func _j(i: float, seed: float) -> float:
	return fposmod(sin(i * 12.9898 + seed * 78.233) * 43758.5453, 1.0) - 0.5

## Pencil stroke: two slightly offset passes (the second lighter), ends overshooting a touch,
## so every sketch reads as Rosalind's own hand rather than a vector shape.
static func _pl(ci: CanvasItem, pts: Array, col: Color = PEN, w: float = 2.2) -> void:
	if pts.size() < 2:
		return
	var seed := float(pts[0].x * 0.13 + pts[0].y * 0.07)
	for pass_i in 2:
		var out := PackedVector2Array()
		var amp := 1.1 if pass_i == 0 else 1.8
		for i in pts.size():
			var p: Vector2 = pts[i]
			out.append(p + Vector2(_j(i, seed + pass_i), _j(i + 0.5, seed + pass_i * 3.0)) * amp)
		if pass_i == 1:
			var d0: Vector2 = (out[0] - out[1]).normalized() * 3.0
			var d1: Vector2 = (out[out.size() - 1] - out[out.size() - 2]).normalized() * 3.0
			out[0] += d0
			out[out.size() - 1] += d1
		ci.draw_polyline(out, Color(col, col.a * (0.9 if pass_i == 0 else 0.4)), w * (1.0 if pass_i == 0 else 0.7), true)

## Pencil hatching inside a rough rectangle, at an angle.
static func _hatch(ci: CanvasItem, r: Rect2, gap: float = 7.0, col: Color = PEN, slope: float = 0.6) -> void:
	var x := r.position.x - r.size.y * slope
	var k := 0
	while x < r.end.x:
		var a := Vector2(x, r.end.y)
		var b := Vector2(x + r.size.y * slope, r.position.y)
		# clip to the rect horizontally
		if a.x < r.position.x:
			a = a.lerp(b, (r.position.x - a.x) / maxf(0.01, b.x - a.x))
		if b.x > r.end.x:
			b = b.lerp(a, (b.x - r.end.x) / maxf(0.01, b.x - a.x))
		ci.draw_line(a, b, Color(col, 0.28 + 0.08 * (k % 2)), 1.3, true)
		x += gap
		k += 1

static func _wheel(ci: CanvasItem, c: Vector2, r: float) -> void:
	_ell(ci, c, r, r, PEN, 2.4)
	_ell(ci, c, r - 5, r - 5, Color(PEN, 0.5), 1.4)
	for k in 8:
		var a := k * TAU / 8.0 + 0.2
		_pl(ci, [c + Vector2(cos(a), sin(a)) * 4, c + Vector2(cos(a), sin(a)) * (r - 4)], PEN, 1.6)
	ci.draw_circle(c, 4, Color(PEN, 0.8))

static func _ell(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color = PEN, w: float = 2.2, a0: float = 0.0, a1: float = TAU) -> void:
	var pts: Array = []
	for i in 33:
		var a := a0 + (a1 - a0) * i / 32.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	_pl(ci, pts, col, w)

static func draw_sketch(ci: Control, kind: String, y: float) -> void:
	var w := ci.size.x
	match kind:
		"flower":
			# a pressed larkspur sprig taped to the page
			var base := Vector2(w * 0.5 - 40, minf(y + 200, ci.size.y - 70))
			var top := base + Vector2(60, -200)
			_pl(ci, [base, base.lerp(top, 0.5) + Vector2(-8, 0), top], Color("#4f7a4a"), 4.0)
			for i in 9:
				var t := 0.3 + 0.7 * i / 8.0
				var p: Vector2 = base.lerp(top, t) + Vector2((i % 2) * 14 - 7, 0)
				var r := 13.0 - 6.0 * t
				ci.draw_circle(p, r, Color(VIO, 0.8) if i % 2 else Color(Color("#9b8fd3"), 0.85))
			for s in [-1, 1]:
				var lp := base + Vector2(0, -30)
				ci.draw_colored_polygon(PackedVector2Array([lp, lp + Vector2(s * 40, -24), lp + Vector2(s * 50, -16), lp + Vector2(s * 6, 4)]), Color("#5f8a57", 0.8))
			for p in [base + Vector2(-30, 10), top + Vector2(-20, -16)]:
				ci.draw_set_transform(p, 0.4, Vector2.ONE)
				ci.draw_rect(Rect2(-34, -11, 68, 22), Color(0.96, 0.92, 0.78, 0.7))
				ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			ci.draw_string(Palette.font_hand, base + Vector2(60, -42), "larkspur, from the", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, PEN)
			ci.draw_string(Palette.font_hand, base + Vector2(60, -16), "riverbank by the mill", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, PEN)
		"mark":
			# the impressed spur mark, drawn large
			var c := Vector2(w * 0.5, minf(y + 120, ci.size.y - 170))
			_ell(ci, c, 92, 92, PEN, 2.5)
			_ell(ci, c, 84, 84, Color(PEN, 0.4), 1.5)
			for k in 3:
				var a := -PI / 2 + (k - 1) * 0.55
				var tip := c + Vector2(cos(a), sin(a)) * 64 + Vector2(0, 10)
				var root := c + Vector2(0, 10)
				var n := Vector2(-sin(a), cos(a)) * 14
				_pl(ci, [root, root.lerp(tip, 0.5) + n, tip, root.lerp(tip, 0.5) - n, root], PEN, 2.5)
			ci.draw_string(Palette.font_title_bold, c + Vector2(-38, 52), "LPW", HORIZONTAL_ALIGNMENT_CENTER, 76, 26, PEN)
			ci.draw_string(Palette.font_hand, c + Vector2(-140, 128), "PRESSED in, never printed!", HORIZONTAL_ALIGNMENT_CENTER, 280, 24, Color("#a8443a"))
			_pl(ci, [c + Vector2(-100, 136), c + Vector2(100, 134)], Color("#a8443a"), 2.0)
		"teapot":
			var c := Vector2(w * 0.5, minf(y + 150, ci.size.y - 140))
			_ell(ci, c, 100, 78, PEN, 2.6)
			_pl(ci, [c + Vector2(-96, -10), c + Vector2(-150, -40), c + Vector2(-172, -96), c + Vector2(-156, -98), c + Vector2(-130, -54), c + Vector2(-96, -34)], PEN, 2.6)
			_ell(ci, c + Vector2(100, -6), 44, 46, PEN, 2.6, -1.3, 1.3)
			_ell(ci, c + Vector2(0, -74), 62, 12, PEN, 2.4)
			_pl(ci, [c + Vector2(-12, -84), c + Vector2(-14, -108), c + Vector2(0, -126), c + Vector2(14, -108), c + Vector2(12, -84)], PEN, 2.6)
			for i in 6:
				_pl(ci, [c + Vector2(40 + i * 9, 60 - i * 4), c + Vector2(70 + i * 5, 10 - i * 6)], Color(PEN, 0.3), 1.5)
			_pl(ci, [c + Vector2(40, -120), c + Vector2(110, -150)], Color("#a8443a"), 2.0)
			ci.draw_string(Palette.font_hand, c + Vector2(110, -150), "bud!", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#a8443a"))
			ci.draw_circle(c + Vector2(-30, 10), 10, Color(VIO, 0.5))
			ci.draw_circle(c + Vector2(-24, -8), 8, Color(VIO, 0.5))
			ci.draw_circle(c + Vector2(-32, -24), 6, Color(VIO, 0.5))
		"tag":
			# the $18 thrift tag, stuck in like a trophy
			var c := Vector2(w * 0.5 + 40, minf(y + 90, ci.size.y - 150))
			ci.draw_set_transform(c, -0.18, Vector2.ONE)
			var pts := PackedVector2Array([Vector2(-70, -40), Vector2(50, -40), Vector2(80, 0), Vector2(50, 40), Vector2(-70, 40)])
			ci.draw_colored_polygon(pts, Color("#efdcae"))
			var ol := pts.duplicate()
			ol.append(pts[0])
			ci.draw_polyline(ol, PEN, 2.0, true)
			ci.draw_circle(Vector2(52, 0), 7, Color("#f6ecd6"))
			ci.draw_arc(Vector2(52, 0), 7, 0, TAU, 16, PEN, 1.5, true)
			ci.draw_string(Palette.font_hand, Vector2(-60, 14), "$18", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color("#a8443a"))
			ci.draw_line(Vector2(59, 0), Vector2(120, -50), PEN, 1.5, true)
			ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			ci.draw_string(Palette.font_hand, c + Vector2(-120, 80), "(worth $260, easy!)", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PEN)
		"cup":
			# doodle: a teacup with a blank price tag
			var c := Vector2(w * 0.5 - 30, y + 150)
			_ell(ci, c + Vector2(0, -60), 90, 18, PEN, 2.6)
			_pl(ci, [c + Vector2(-90, -60), c + Vector2(-76, 0), c + Vector2(-40, 34), c + Vector2(40, 34), c + Vector2(76, 0), c + Vector2(90, -60)], PEN, 2.6)
			_ell(ci, c + Vector2(98, -24), 26, 26, PEN, 2.6, -1.4, 1.6)
			_ell(ci, c + Vector2(0, 46), 130, 20, PEN, 2.4)
			for k in 3:
				_pl(ci, [c + Vector2(-30 + k * 30, -100), c + Vector2(-38 + k * 30, -130), c + Vector2(-26 + k * 30, -160)], Color(PEN, 0.45), 2.0)
			var tg := c + Vector2(150, 40)
			_pl(ci, [c + Vector2(110, -20), tg + Vector2(-30, -10)], PEN, 1.6)
			var pts := [tg + Vector2(-36, -24), tg + Vector2(50, -24), tg + Vector2(50, 24), tg + Vector2(-36, 24), tg + Vector2(-54, 0), tg + Vector2(-36, -24)]
			ci.draw_colored_polygon(PackedVector2Array(pts.slice(0, 5)), Color("#efdcae"))
			_pl(ci, pts, PEN, 2.0)
			ci.draw_string(Palette.font_hand, tg + Vector2(-20, 14), "$ ?", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color("#a8443a"))
		"cart":
			# the Ashby delivery wagon from the mill postcard, drawn from memory
			var c := Vector2(w * 0.5, minf(y + 150, ci.size.y - 100))
			# wagon bed: planks, side boards
			var bed := Rect2(c + Vector2(-130, -30), Vector2(200, 44))
			_pl(ci, [bed.position, Vector2(bed.end.x, bed.position.y), bed.end, Vector2(bed.position.x, bed.end.y), bed.position], PEN, 2.4)
			for k in 3:
				_pl(ci, [bed.position + Vector2(4, 11 + k * 11), Vector2(bed.end.x - 4, bed.position.y + 11 + k * 11)], Color(PEN, 0.45), 1.3)
			_hatch(ci, Rect2(bed.position + Vector2(0, 30), Vector2(200, 14)), 6.0)
			# crates stacked on the bed, stencilled LPW, one with straw poking out
			var crates := [Rect2(c + Vector2(-124, -82), Vector2(58, 52)), Rect2(c + Vector2(-60, -76), Vector2(54, 46)), Rect2(c + Vector2(-2, -66), Vector2(50, 36)), Rect2(c + Vector2(-98, -122), Vector2(50, 40))]
			for cr in crates:
				_pl(ci, [cr.position, Vector2(cr.end.x, cr.position.y), cr.end, Vector2(cr.position.x, cr.end.y), cr.position], PEN, 2.2)
				_pl(ci, [cr.position + Vector2(0, 6), Vector2(cr.end.x, cr.end.y - 6)], Color(PEN, 0.5), 1.4)
				ci.draw_string(Palette.font_hand, cr.position + Vector2(6, cr.size.y * 0.5 + 14), "LPW", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(PEN, 0.85))
			for k in 5:
				_pl(ci, [c + Vector2(-90 + k * 6, -122), c + Vector2(-96 + k * 9, -136 - (k % 2) * 6)], Color("#a08040"), 1.4)
			# spoked wheels
			_wheel(ci, c + Vector2(-96, 30), 30)
			_wheel(ci, c + Vector2(40, 30), 30)
			# shafts reaching out to where the horse would be
			_pl(ci, [c + Vector2(70, -4), c + Vector2(150, -18), c + Vector2(168, -18)], PEN, 2.4)
			_pl(ci, [c + Vector2(70, 8), c + Vector2(150, -6)], Color(PEN, 0.6), 1.8)
			# ground line + note
			_pl(ci, [c + Vector2(-170, 62), c + Vector2(-60, 60), c + Vector2(80, 62), c + Vector2(170, 59)], Color(PEN, 0.5), 1.6)
			ci.draw_string(Palette.font_hand, c + Vector2(80, -60), "same crates", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color("#a8443a"))
			ci.draw_string(Palette.font_hand, c + Vector2(80, -38), "as the photos!", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color("#a8443a"))
			_pl(ci, [c + Vector2(76, -52), c + Vector2(40, -60), c + Vector2(20, -58)], Color("#a8443a"), 1.8)
			_pl(ci, [c + Vector2(20, -58), c + Vector2(30, -66)], Color("#a8443a"), 1.8)
			_pl(ci, [c + Vector2(20, -58), c + Vector2(31, -51)], Color("#a8443a"), 1.8)
		"map":
			# a pencil map of town: river with both banks, the mill, the mall, a dotted route and the X
			var c := Vector2(w * 0.5, minf(y + 140, ci.size.y - 140))
			var r := Rect2(c + Vector2(-175, -105), Vector2(350, 215))
			# folded scrap of paper with soft creases
			ci.draw_colored_polygon(PackedVector2Array([r.position + Vector2(4, 2), Vector2(r.end.x - 2, r.position.y + 6), r.end - Vector2(6, 0), Vector2(r.position.x, r.end.y - 4)]), Color(0.93, 0.86, 0.68, 0.55))
			_pl(ci, [r.position + Vector2(4, 2), Vector2(r.end.x - 2, r.position.y + 6), r.end - Vector2(6, 0), Vector2(r.position.x, r.end.y - 4), r.position + Vector2(4, 2)], Color(PEN, 0.7), 1.6)
			_pl(ci, [Vector2(c.x, r.position.y + 4), Vector2(c.x + 2, r.end.y - 2)], Color(PEN, 0.18), 1.2)
			_pl(ci, [Vector2(r.position.x + 2, c.y), Vector2(r.end.x - 4, c.y + 3)], Color(PEN, 0.18), 1.2)
			# river: two banks + flow strokes
			var bank := [Vector2(10, 40), Vector2(80, 64), Vector2(130, 110), Vector2(170, 160), Vector2(250, 182), Vector2(345, 196)]
			var b1: Array = []
			var b2: Array = []
			for p in bank:
				b1.append(r.position + p + Vector2(0, -10))
				b2.append(r.position + p + Vector2(0, 12))
			_pl(ci, b1, Color("#4a6a8a"), 2.0)
			_pl(ci, b2, Color("#4a6a8a"), 2.0)
			for i in range(1, bank.size() - 1):
				var p: Vector2 = r.position + bank[i]
				_pl(ci, [p + Vector2(-8, 0), p + Vector2(4, 2)], Color("#4a6a8a", 0.6), 1.3)
			# bridge
			var bp := r.position + Vector2(200, 172)
			_pl(ci, [bp + Vector2(-4, -22), bp + Vector2(10, 22)], PEN, 2.0)
			_pl(ci, [bp + Vector2(10, -24), bp + Vector2(24, 20)], PEN, 2.0)
			# the mill with its waterwheel on the bank
			var mill := r.position + Vector2(108, 92)
			_pl(ci, [mill + Vector2(-26, 0), mill + Vector2(-26, -26), mill + Vector2(-13, -40), mill + Vector2(0, -26), mill + Vector2(0, 0), mill + Vector2(-26, 0)], PEN, 2.0)
			_hatch(ci, Rect2(mill + Vector2(-26, -26), Vector2(26, 26)), 5.0)
			_wheel(ci, mill + Vector2(10, -6), 11)
			# town blocks by the mall
			for i in 5:
				var bpos := r.position + Vector2(232 + (i % 3) * 30, 34 + (i / 3) * 30)
				var br := Rect2(bpos, Vector2(22, 18))
				_pl(ci, [br.position, Vector2(br.end.x, br.position.y), br.end, Vector2(br.position.x, br.end.y), br.position], PEN, 1.6)
				_hatch(ci, br, 5.0, PEN, 0.9)
			ci.draw_string(Palette.font_hand, r.position + Vector2(232, 112), "the Mall", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PEN)
			# little scribbled trees
			for tp in [Vector2(40, 150), Vector2(64, 170), Vector2(30, 182), Vector2(300, 150)]:
				_ell(ci, r.position + tp, 8, 7, Color("#4f7a4a", 0.8), 1.6)
				_pl(ci, [r.position + tp + Vector2(0, 7), r.position + tp + Vector2(0, 15)], PEN, 1.4)
			# dotted route from the mill, and the X with a question
			var route := [mill + Vector2(-30, 8), mill + Vector2(-60, 40), mill + Vector2(-40, 70), mill + Vector2(-70, 96)]
			for i in route.size() - 1:
				ci.draw_dashed_line(route[i], route[i + 1], Color("#a8443a", 0.8), 2.0, 6.0)
			var xp: Vector2 = route[-1]
			_pl(ci, [xp + Vector2(-10, -10), xp + Vector2(10, 10)], Color("#a8443a"), 3.4)
			_pl(ci, [xp + Vector2(10, -10), xp + Vector2(-10, 10)], Color("#a8443a"), 3.4)
			ci.draw_string(Palette.font_hand, mill + Vector2(-60, -50), "old mill", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PEN)
			ci.draw_string(Palette.font_hand, xp + Vector2(16, 6), "Ashby place?", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#a8443a"))
			# compass
			var cp := r.end + Vector2(-26, -30)
			_pl(ci, [cp + Vector2(0, 14), cp + Vector2(0, -16)], PEN, 1.8)
			_pl(ci, [cp + Vector2(-5, -9), cp + Vector2(0, -16), cp + Vector2(5, -9)], PEN, 1.8)
			ci.draw_string(Palette.font_hand, cp + Vector2(-5, -20), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PEN)
