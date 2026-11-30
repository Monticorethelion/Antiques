extends RefCounted
## Folks (customer) profiles + procedural head-and-shoulders portraits for Rosalind's Notebook.
## Portraits are drawn in a 200x200 box (draw_portrait(ci, rect, look, sketch)):
##   inked (brown outline, 2-3 tone fills) for real customers, graphite pencil sketches for
##   placeholder "faces I keep seeing". Unknown customer ids get a stable look derived from the id.
## TODO(integration): when data/customers.json (P7) exists, `portrait`/`look` keys there override these.

const INK := Color("#3b2a20")
const GRAPHITE := Color(0.29, 0.26, 0.25)

const SKINS := [Color("#f2d0b5"), Color("#e8b995"), Color("#c98d63"), Color("#9a6440"), Color("#6e4529"), Color("#f5dcc8")]
const HAIRS := [Color("#2b1d16"), Color("#5a3a24"), Color("#8a5a30"), Color("#b5743a"), Color("#d8c9b0"), Color("#a9a39a"), Color("#3c2a22")]
const TOPS := [Color("#2f6f73"), Color("#c46a5a"), Color("#6b4a6e"), Color("#8fa58a"), Color("#c9a24a"), Color("#456a8a"), Color("#8a5a3b")]
const STYLES := ["short", "bob", "bun", "curly", "long", "buzz"]
const HATS := ["", "", "", "flatcap", "beanie", "beret"]

## Known regulars (keyed by customer id). Everything here is the notebook's handwriting.
const PROFILES := {
	"mabel": {"name": "Mabel", "who": "retired schoolteacher · comes Tuesdays",
		"look": {"skin": 0, "hair": 5, "style": "bun", "top": Color("#c46a5a"), "collar": "cardigan", "glasses": true, "prop": "pearls", "bg": Color("#e9c7b8")},
		"fav": ["glass_ceramics", "kitchenware"], "budget": 2, "budget_txt": "$20 – $120, more for blue china",
		"note": "Turns every cup over before she even looks at the front. Hums when she likes something. Haggles politely and always wins.",
		"seen": "Hollis Bluebird, anything with a bird on it."},
	"priya": {"name": "Priya", "who": "architect · doing up a 1920s bungalow",
		"look": {"skin": 2, "hair": 0, "style": "long", "top": Color("#c9a24a"), "collar": "shirt", "glasses": true, "earrings": true, "bg": Color("#c9d6c4")},
		"fav": ["furniture", "clocks_tech", "art"], "budget": 3, "budget_txt": "$80 – $600 if it's the right piece",
		"note": "Measures everything with a little brass tape. Wants honest wear, not shiny refinishing. Pays fast.",
		"seen": "Mission oak, mantel clocks, anything for the sun porch."},
	"theo": {"name": "Theo", "who": "barista at the Falls Café · saving up",
		"look": {"skin": 4, "hair": 0, "style": "curly", "hat": "beanie", "hat_col": Color("#2f6f73"), "top": Color("#456a8a"), "collar": "jacket", "prop": "pencil", "bg": Color("#d8cfe4")},
		"fav": ["toys", "books_paper"], "budget": 1, "budget_txt": "$5 – $40, on payday a bit more",
		"note": "Reads the backs of every paperback. Knows all the tin-toy makers by heart. Brings me coffee.",
		"seen": "Whirligig tin toys, pulp mysteries."},
	"_ph1": {"name": "Lady in the green hat", "who": "Saturdays, before the rush",
		"look": {"skin": 5, "hair": 3, "style": "bob", "hat": "cloche", "hat_col": Color("#4f7a4a"), "top": Color("#6b4a6e"), "collar": "round", "earrings": true},
		"fav": ["glass_ceramics"], "budget": 0, "budget_txt": "Didn't say. Looked at the $40 shelf.",
		"note": "Asked about teacups twice. Didn't buy. Will be back, I think.", "seen": "Teacups, saucers."},
	"_ph2": {"name": "Tall fellow, paint on his boots", "who": "late afternoons, in a hurry",
		"look": {"skin": 2, "hair": 1, "style": "short", "hat": "flatcap", "hat_col": Color("#7a6a50"), "top": Color("#456a8a"), "collar": "overalls", "beard": true, "prop": "paint"},
		"fav": ["furniture", "tools_signs"], "budget": 0, "budget_txt": "Cash in his top pocket, I'd guess $50.",
		"note": "Turned every chair upside down to look at the joints.", "seen": "Chairs, old planes."},
	"_ph3": {"name": "Girl with the camera", "who": "the weekend market crowd",
		"look": {"skin": 1, "hair": 0, "style": "bob", "hat": "beret", "hat_col": Color("#c46a5a"), "top": Color("#8fa58a"), "collar": "round", "prop": "camera"},
		"fav": ["toys"], "budget": 0, "budget_txt": "Students' money. Small and careful.",
		"note": "Bought nothing, photographed everything. Loved the tin toys.", "seen": "Tin toys, postcards."},
}

static func _hash(s: String) -> int:
	var h := 7
	for ch in s.to_utf8_buffer():
		h = (h * 31 + ch) % 1000003
	return h

static func profile(cid: String) -> Dictionary:
	if PROFILES.has(cid):
		return PROFILES[cid]
	var h := _hash(cid)
	return {"name": cid.replace("_", " ").capitalize(), "who": "",
		"look": {"skin": h % SKINS.size(), "hair": (h / 7) % HAIRS.size(), "style": STYLES[(h / 13) % STYLES.size()],
			"hat": HATS[(h / 17) % HATS.size()], "hat_col": TOPS[(h / 3) % TOPS.size()], "top": TOPS[(h / 23) % TOPS.size()],
			"collar": ["round", "shirt", "cardigan", "jacket"][(h / 29) % 4], "glasses": (h / 31) % 3 == 0,
			"earrings": (h / 37) % 3 == 0, "beard": (h / 41) % 4 == 0},
		"fav": [], "budget": 1 + h % 3, "budget_txt": "", "note": "", "seen": ""}

# ============================================================================================
# geometry helpers
# ============================================================================================
static func _ell(c: Vector2, rx: float, ry: float, n: int = 28, a0: float = 0.0, a1: float = TAU) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		p.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return p

static func _shape(ci: CanvasItem, pts: PackedVector2Array, col: Color, sk: bool, w: float = 3.0, hatch: float = 0.0) -> void:
	if pts.size() < 3:
		return
	if sk:
		ci.draw_colored_polygon(pts, Color("#f6efe0"))
		if hatch > 0.0:
			_hatch(ci, pts, hatch)
		var ol := pts.duplicate()
		ol.append(pts[0])
		ci.draw_polyline(ol, Color(GRAPHITE, 0.75), 1.8, true)
		# second, slightly offset pass = hand-sketched double line
		var ol2 := PackedVector2Array()
		for i in ol.size():
			ol2.append(ol[i] + Vector2(sin(i * 1.9) * 1.2, cos(i * 2.3) * 1.2))
		ci.draw_polyline(ol2, Color(GRAPHITE, 0.3), 1.2, true)
	else:
		ci.draw_colored_polygon(pts, col)
		var ol := pts.duplicate()
		ol.append(pts[0])
		ci.draw_polyline(ol, INK, w, true)

static func _hatch(ci: CanvasItem, poly: PackedVector2Array, density: float) -> void:
	var gap := 9.0 / density
	var x := -200.0
	while x < 260.0:
		var seg := PackedVector2Array([Vector2(x, 200), Vector2(x + 200, 0)])
		for piece in Geometry2D.intersect_polyline_with_polygon(seg, poly):
			ci.draw_polyline(piece, Color(GRAPHITE, 0.28), 1.1, true)
		x += gap

static func _shade(ci: CanvasItem, poly: PackedVector2Array, off: Vector2, col: Color) -> void:
	# crescent = poly minus poly shifted -> lights from the upper-left, shade on the lower right
	var moved := PackedVector2Array()
	for p in poly:
		moved.append(p + off)
	for piece in Geometry2D.clip_polygons(poly, moved):
		ci.draw_colored_polygon(piece, col)

# ============================================================================================
# portrait
# ============================================================================================
## Draws a head-and-shoulders portrait filling `r` (designed in a 200x200 box). Caller clips.
static func draw_portrait(ci: CanvasItem, r: Rect2, look: Dictionary, sketch: bool) -> void:
	var s := minf(r.size.x, r.size.y) / 200.0
	ci.draw_set_transform(r.get_center() - Vector2(100, 100) * s, 0.0, Vector2(s, s))
	var sk := sketch
	var skin: Color = SKINS[int(look.get("skin", 0)) % SKINS.size()]
	var hair: Color = HAIRS[int(look.get("hair", 0)) % HAIRS.size()]
	var top: Color = look.get("top", TOPS[0])
	var bg: Color = look.get("bg", top.lerp(Color("#f4ead7"), 0.72))
	var style := str(look.get("style", "short"))
	var hat := str(look.get("hat", ""))
	var hat_col: Color = look.get("hat_col", Color("#4f7a4a"))
	var collar := str(look.get("collar", "round"))
	var prop := str(look.get("prop", ""))
	var skin_sh := skin.darkened(0.16)
	# background wash
	if not sk:
		ci.draw_rect(Rect2(0, 0, 200, 200), bg)
		ci.draw_circle(Vector2(80, 76), 62, Color(1, 1, 1, 0.18))
	var head_c := Vector2(100, 88)
	var head := _ell(head_c, 37, 45, 32)
	# --- back hair -------------------------------------------------------------------------------
	if style == "long":
		var bh := PackedVector2Array([Vector2(58, 80), Vector2(62, 40), Vector2(100, 30), Vector2(140, 42), Vector2(146, 90),
			Vector2(150, 150), Vector2(128, 162), Vector2(72, 162), Vector2(52, 150)])
		_shape(ci, bh, hair, sk, 3.0, 1.2)
	elif style == "bob":
		var bb := PackedVector2Array([Vector2(56, 82), Vector2(62, 42), Vector2(100, 34), Vector2(140, 44), Vector2(146, 84), Vector2(144, 128), Vector2(56, 128)])
		_shape(ci, bb, hair, sk, 3.0, 1.2)
	elif style == "bun":
		_shape(ci, _ell(Vector2(102, 38), 20, 16), hair, sk, 3.0, 1.0)
	# --- torso -------------------------------------------------------------------------------------
	var torso := PackedVector2Array([Vector2(12, 200), Vector2(18, 176), Vector2(40, 158), Vector2(82, 146), Vector2(118, 146),
		Vector2(160, 158), Vector2(182, 176), Vector2(188, 200)])
	_shape(ci, torso, top, sk, 3.0, 0.8)
	if not sk:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(140, 156), Vector2(160, 158), Vector2(182, 176), Vector2(188, 200), Vector2(150, 200)]), top.darkened(0.2))
	# neck
	var neck := PackedVector2Array([Vector2(86, 120), Vector2(114, 120), Vector2(116, 150), Vector2(100, 158), Vector2(84, 150)])
	_shape(ci, neck, skin_sh, sk, 2.5)
	_collar(ci, collar, top, sk)
	# --- ears + head -------------------------------------------------------------------------------
	for ex in [63.0, 137.0]:
		_shape(ci, _ell(Vector2(ex, 94), 7, 10, 14), skin, sk, 2.5)
	_shape(ci, head, skin, sk, 3.0)
	if not sk:
		_shade(ci, head, Vector2(-9, -4), Color(skin_sh, 0.85))
		var ol := head.duplicate()
		ci.draw_polyline(ol, INK, 3.0, true)
		ci.draw_circle(Vector2(80, 106), 7, Color("#e88a7a", 0.35))
		ci.draw_circle(Vector2(122, 106), 7, Color("#e88a7a", 0.35))
	if look.get("beard", false):
		var bd := PackedVector2Array([Vector2(64, 96), Vector2(72, 118), Vector2(88, 132), Vector2(100, 136), Vector2(112, 132), Vector2(128, 118), Vector2(136, 96),
			Vector2(128, 104), Vector2(116, 116), Vector2(100, 112), Vector2(84, 116), Vector2(72, 104)])
		_shape(ci, bd, hair, sk, 2.5, 1.4)
	# --- face --------------------------------------------------------------------------------------
	var lc := GRAPHITE if sk else INK
	for ex in [86.0, 114.0]:
		ci.draw_circle(Vector2(ex, 94), 4.2, lc)
		if not sk:
			ci.draw_circle(Vector2(ex + 1.4, 92.6), 1.4, Color(1, 1, 1, 0.9))
		ci.draw_line(Vector2(ex - 7, 83 - (1 if ex < 100 else 0)), Vector2(ex + 6, 82), Color(lc, 0.85), 2.6, true)
	ci.draw_polyline(PackedVector2Array([Vector2(101, 96), Vector2(97, 108), Vector2(103, 109)]), Color(lc, 0.7), 2.2, true)
	var smile := PackedVector2Array()
	for i in 9:
		var t := float(i) / 8.0
		smile.append(Vector2(lerpf(90, 112, t), 119 + sin(t * PI) * 4.5))
	ci.draw_polyline(smile, lc, 2.6, true)
	if look.get("glasses", false):
		for ex in [86.0, 114.0]:
			ci.draw_arc(Vector2(ex, 94), 10, 0, TAU, 22, Color(lc, 0.9), 2.2, true)
		ci.draw_line(Vector2(96, 93), Vector2(104, 93), lc, 2.0, true)
		ci.draw_line(Vector2(76, 92), Vector2(65, 90), lc, 2.0, true)
	if look.get("earrings", false):
		for ex in [63.0, 137.0]:
			ci.draw_circle(Vector2(ex, 110), 3.6, Color("#c9a24a") if not sk else Color(GRAPHITE, 0.5))
	# --- front hair --------------------------------------------------------------------------------
	match style:
		"short":
			var fh := PackedVector2Array([Vector2(62, 88), Vector2(62, 62), Vector2(78, 44), Vector2(104, 40), Vector2(128, 46), Vector2(140, 66), Vector2(139, 86),
				Vector2(132, 70), Vector2(116, 64), Vector2(96, 68), Vector2(78, 64), Vector2(70, 72)])
			_shape(ci, fh, hair, sk, 3.0, 1.2)
		"buzz":
			var fz := PackedVector2Array([Vector2(64, 80), Vector2(68, 58), Vector2(100, 43), Vector2(132, 58), Vector2(136, 80), Vector2(126, 66), Vector2(100, 60), Vector2(74, 66)])
			_shape(ci, fz, hair, sk, 2.5, 0.8)
		"curly":
			var pts := [Vector2(66, 76), Vector2(64, 60), Vector2(76, 46), Vector2(94, 40), Vector2(112, 40), Vector2(128, 48), Vector2(138, 62), Vector2(136, 78)]
			for i in pts.size():
				_shape(ci, _ell(pts[i], 13, 12, 16), hair, sk, 2.5, 1.0)
			if not sk:
				ci.draw_colored_polygon(PackedVector2Array([Vector2(68, 70), Vector2(100, 48), Vector2(132, 70), Vector2(100, 64)]), hair)
		"bob", "long":
			var fb := PackedVector2Array([Vector2(60, 100), Vector2(60, 64), Vector2(78, 44), Vector2(104, 40), Vector2(130, 46), Vector2(142, 66), Vector2(142, 100),
				Vector2(134, 78), Vector2(118, 64), Vector2(104, 72), Vector2(88, 66), Vector2(72, 74), Vector2(66, 98)])
			_shape(ci, fb, hair, sk, 3.0, 1.2)
		"bun":
			var fn := PackedVector2Array([Vector2(62, 86), Vector2(64, 62), Vector2(80, 46), Vector2(102, 42), Vector2(124, 46), Vector2(138, 62), Vector2(138, 86),
				Vector2(128, 66), Vector2(100, 58), Vector2(74, 66)])
			_shape(ci, fn, hair, sk, 3.0, 1.0)
			if not sk:
				ci.draw_polyline(PackedVector2Array([Vector2(80, 56), Vector2(100, 50), Vector2(122, 56)]), hair.lightened(0.3), 2.0, true)
	if not sk and style != "buzz":
		ci.draw_arc(Vector2(92, 60), 22, PI * 1.15, PI * 1.6, 10, hair.lightened(0.28), 3.0, true)
	# --- hats --------------------------------------------------------------------------------------
	match hat:
		"cloche":
			var dome := PackedVector2Array([Vector2(56, 80), Vector2(58, 52), Vector2(76, 32), Vector2(102, 26), Vector2(128, 32), Vector2(144, 52), Vector2(146, 80)])
			_shape(ci, dome, hat_col, sk, 3.0, 1.0)
			_shape(ci, PackedVector2Array([Vector2(46, 78), Vector2(154, 78), Vector2(150, 88), Vector2(100, 92), Vector2(50, 88)]), hat_col.darkened(0.15), sk, 3.0)
			if not sk:
				ci.draw_rect(Rect2(58, 64, 87, 9), hat_col.darkened(0.35))
			for k in 5:
				var a := TAU * k / 5.0
				_shape(ci, _ell(Vector2(132, 66) + Vector2(cos(a), sin(a)) * 6, 5, 5, 10), Color("#e8b0a0"), sk, 1.5)
		"flatcap":
			var cap := PackedVector2Array([Vector2(60, 72), Vector2(66, 48), Vector2(96, 34), Vector2(130, 40), Vector2(142, 62), Vector2(146, 70)])
			_shape(ci, cap, hat_col, sk, 3.0, 1.2)
			_shape(ci, PackedVector2Array([Vector2(100, 70), Vector2(150, 66), Vector2(160, 76), Vector2(110, 80)]), hat_col.darkened(0.2), sk, 3.0)
		"beanie":
			var bn := PackedVector2Array([Vector2(60, 74), Vector2(62, 48), Vector2(80, 30), Vector2(100, 26), Vector2(120, 30), Vector2(138, 48), Vector2(140, 74)])
			_shape(ci, bn, hat_col, sk, 3.0, 1.0)
			_shape(ci, PackedVector2Array([Vector2(58, 64), Vector2(142, 64), Vector2(142, 78), Vector2(58, 78)]), hat_col.darkened(0.18), sk, 3.0)
			if not sk:
				for k in 9:
					ci.draw_line(Vector2(64 + k * 9.5, 66), Vector2(64 + k * 9.5, 76), Color(INK, 0.3), 1.5)
		"beret":
			var bt := _ell(Vector2(94, 48), 44, 18, 26)
			_shape(ci, bt, hat_col, sk, 3.0, 1.0)
			ci.draw_line(Vector2(94, 30), Vector2(96, 22), lc, 3.0, true)
	# --- props -------------------------------------------------------------------------------------
	match prop:
		"pearls":
			for k in 11:
				var t := float(k) / 10.0
				var p := Vector2(lerpf(78, 122, t), 156 + sin(t * PI) * 12)
				ci.draw_circle(p, 3.6, Color("#fbf6ea") if not sk else Color("#f6efe0"))
				ci.draw_arc(p, 3.6, 0, TAU, 10, Color(lc, 0.6), 1.0, true)
		"camera":
			ci.draw_line(Vector2(80, 148), Vector2(84, 178), lc, 2.5, true)
			ci.draw_line(Vector2(122, 148), Vector2(118, 178), lc, 2.5, true)
			_shape(ci, PackedVector2Array([Vector2(68, 174), Vector2(134, 174), Vector2(134, 200), Vector2(68, 200)]), Color("#3c3a3a"), sk, 3.0)
			_shape(ci, PackedVector2Array([Vector2(72, 170), Vector2(92, 170), Vector2(92, 176), Vector2(72, 176)]), Color("#c0c0c0"), sk, 2.0)
			_shape(ci, _ell(Vector2(101, 190), 13, 13, 18), Color("#5a6470"), sk, 2.5)
			ci.draw_circle(Vector2(101, 190), 6, Color("#24303f") if not sk else Color(GRAPHITE, 0.4))
			if not sk:
				ci.draw_circle(Vector2(97, 186), 2.5, Color(1, 1, 1, 0.7))
		"pencil":
			ci.draw_set_transform(r.get_center() - Vector2(100, 100) * s + Vector2(140, 70) * s, -0.9, Vector2(s, s))
			_shape(ci, PackedVector2Array([Vector2(-18, -3.5), Vector2(18, -3.5), Vector2(18, 3.5), Vector2(-18, 3.5)]), Color("#e0a63e"), sk, 2.0)
			ci.draw_set_transform(r.get_center() - Vector2(100, 100) * s, 0.0, Vector2(s, s))
		"paint":
			for p in [Vector2(52, 186), Vector2(150, 180), Vector2(132, 198), Vector2(36, 200)]:
				ci.draw_circle(p, 5, Color("#e8c24a") if not sk else Color(GRAPHITE, 0.35))
				ci.draw_circle(p + Vector2(7, 3), 3, Color("#c46a5a") if not sk else Color(GRAPHITE, 0.35))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func _collar(ci: CanvasItem, collar: String, top: Color, sk: bool) -> void:
	match collar:
		"cardigan":
			_shape(ci, PackedVector2Array([Vector2(84, 148), Vector2(100, 180), Vector2(116, 148), Vector2(122, 150), Vector2(104, 200), Vector2(96, 200), Vector2(78, 150)]), Color("#f4ead7"), sk, 2.5)
			for y in [184.0, 200.0]:
				ci.draw_circle(Vector2(100 + (y - 180) * 0.1, y), 3, Color("#c9a24a") if not sk else Color(GRAPHITE, 0.5))
		"shirt":
			_shape(ci, PackedVector2Array([Vector2(82, 144), Vector2(100, 160), Vector2(92, 176), Vector2(76, 154)]), Color("#fbf6ea"), sk, 2.5)
			_shape(ci, PackedVector2Array([Vector2(118, 144), Vector2(100, 160), Vector2(108, 176), Vector2(124, 154)]), Color("#fbf6ea"), sk, 2.5)
		"jacket":
			_shape(ci, PackedVector2Array([Vector2(80, 146), Vector2(96, 200), Vector2(60, 200), Vector2(48, 164)]), top.darkened(0.12), sk, 2.5, 0.6)
			_shape(ci, PackedVector2Array([Vector2(120, 146), Vector2(104, 200), Vector2(140, 200), Vector2(152, 164)]), top.darkened(0.12), sk, 2.5, 0.6)
			_shape(ci, PackedVector2Array([Vector2(86, 150), Vector2(114, 150), Vector2(104, 200), Vector2(96, 200)]), Color("#e6d5b5"), sk, 2.0)
		"overalls":
			_shape(ci, PackedVector2Array([Vector2(66, 182), Vector2(134, 182), Vector2(138, 200), Vector2(62, 200)]), Color("#3f5f86"), sk, 2.5, 0.8)
			ci.draw_line(Vector2(72, 182), Vector2(64, 156), GRAPHITE if sk else INK, 4.0, true)
			ci.draw_line(Vector2(128, 182), Vector2(136, 156), GRAPHITE if sk else INK, 4.0, true)
		_:
			ci.draw_arc(Vector2(100, 146), 18, 0.15, PI - 0.15, 12, Color(GRAPHITE, 0.6) if sk else top.darkened(0.3), 3.0, true)
