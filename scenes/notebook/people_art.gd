extends RefCounted
## Rework step 12: drawing helpers shared by the People pages (people_page.gd) and the chat slip
## (scenes/hub/chat_slip.gd).
##   face(npc, expr) -> Texture2D             the portrait SVG (art/characters/<id>/<expr>.svg)
##   draw_cameo(ci, c, rx, ry, npc, expr, faded, bg, zoom)   the head (cast.json "head" box) in an oval brass
##                                            frame, mapped with UVs (no clipping needed)
##   draw_buttons(ci, origin, tier, progress, r, gap)  the friendship marks: five brass buttons sewn on
##                                            in red thread (Acquaintance = one ... Kindred spirit = five);
##                                            the places still to come are pencilled rings with two
##                                            pinholes; the thread runs on from the last button toward the
##                                            next, with a needle (progress). The rival band: the first
##                                            place pinned shut with crossed dressmaker's pins, a dashed
##                                            thread creeping toward it (progress).

const BRASS := Color("#c9a24a")
const BRASS_DARK := Color("#8f6d2a")
const BRASS_LIGHT := Color("#ecd08a")
const THREAD := Color("#a8344a")
const PENCIL := Color("#5a4a40")

static var _faces: Dictionary = {}

static func face(npc: String, expr := "smile") -> Texture2D:
	var k := npc + "/" + expr
	if _faces.has(k):
		return _faces[k]
	var p := "res://art/characters/%s/%s.svg" % [npc, expr]
	if not ResourceLoader.exists(p):
		p = "res://art/characters/%s/neutral.svg" % npc
	var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
	_faces[k] = t
	return t

## The head box on the portrait texture, in texture pixels.
static func head_rect(npc: String, t: Texture2D) -> Rect2:
	var k := float(t.get_width()) / 600.0
	var head: Array = Palette.cast_info(npc).get("head", [165, 150, 290, 290])
	return Rect2(float(head[0]) * k, float(head[1]) * k, float(head[2]) * k, float(head[3]) * k)

## An oval cameo: backing, the face mapped into the oval, a brass frame with a bead rim.
## zoom > 1 widens the view (more hair and hat: Ike's glasses sit up on his head, Gus's hat brim).
static func draw_cameo(ci: CanvasItem, c: Vector2, rx: float, ry: float, npc: String, expr := "smile", faded := false, bg := Color("#e9dcc4"), zoom := 1.0) -> void:
	var n := 40
	var frame := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		frame.append(c + Vector2(cos(a) * (rx + 7), sin(a) * (ry + 7)))
	ci.draw_colored_polygon(_shift(frame, Vector2(3, 4)), Color(0, 0, 0, 0.22))
	ci.draw_colored_polygon(frame, BRASS_DARK)
	var inner := PackedVector2Array()
	var uvs := PackedVector2Array()
	var t := face(npc, expr)
	var hr := head_rect(npc, t) if t else Rect2()
	# zoom out a little so the shoulders show under the chin in a taller oval
	var span := Vector2(hr.size.x * 1.05, hr.size.x * 1.05 * ry / rx) * zoom
	var hc := hr.get_center() + Vector2(0, hr.size.y * (0.06 - 0.22 * (zoom - 1.0)))
	for i in n:
		var a := TAU * i / n
		var d := Vector2(cos(a), sin(a))
		inner.append(c + Vector2(d.x * rx, d.y * ry))
		if t:
			uvs.append((hc + Vector2(d.x * span.x * 0.5, d.y * span.y * 0.5)) / Vector2(t.get_size()))
	ci.draw_colored_polygon(inner, bg)
	if t:
		var mod := Color(0.86, 0.84, 0.8, 0.85) if faded else Color.WHITE
		ci.draw_colored_polygon(inner, mod, uvs, t)
	var ring := inner.duplicate()
	ring.append(inner[0])
	ci.draw_polyline(ring, Palette.INK, 2.0, true)
	var outer := frame.duplicate()
	outer.append(frame[0])
	ci.draw_polyline(outer, Palette.INK, 2.0, true)
	# bead rim and a glint
	for i in 20:
		var a := TAU * i / 20.0
		ci.draw_circle(c + Vector2(cos(a) * (rx + 3.5), sin(a) * (ry + 3.5)), 1.6, BRASS_LIGHT)
	ci.draw_arc(c, maxf(rx, ry) + 4, PI * 1.08, PI * 1.42, 10, Color(1, 1, 1, 0.45), 2.0, true)

static func _shift(p: PackedVector2Array, o: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in p:
		out.append(v + o)
	return out

## One brass button (sewn = true) or an empty pencilled place for one.
static func draw_button(ci: CanvasItem, c: Vector2, r: float, sewn: bool) -> void:
	if sewn:
		ci.draw_circle(c + Vector2(1.5, 2.5), r, Color(0, 0, 0, 0.25))
		ci.draw_circle(c, r, BRASS)
		ci.draw_circle(c + Vector2(r * 0.12, r * 0.15), r * 0.72, BRASS_DARK.lerp(BRASS, 0.55))
		ci.draw_circle(c, r * 0.66, BRASS)
		ci.draw_arc(c, r, 0, TAU, 28, Palette.INK, maxf(1.5, r * 0.11), true)
		ci.draw_arc(c, r * 0.68, 0, TAU, 24, Color(Palette.INK, 0.45), 1.2, true)
		ci.draw_arc(c, r * 0.84, PI * 1.1, PI * 1.55, 10, Color(BRASS_LIGHT, 0.95), maxf(1.5, r * 0.12), true)
		# four holes, sewn on with two parallel stitches of red thread
		var h := r * 0.25
		var w := maxf(1.8, r * 0.16)
		for x in [-h, h]:
			ci.draw_line(c + Vector2(x, -h), c + Vector2(x, h), THREAD, w, true)
		for o in [Vector2(-h, -h), Vector2(h, -h), Vector2(-h, h), Vector2(h, h)]:
			ci.draw_circle(c + o, maxf(1.2, r * 0.085), Color(Palette.INK, 0.85))
	else:
		ci.draw_arc(c, r, 0, TAU, 24, Color(PENCIL, 0.42), 1.5, true)
		ci.draw_arc(c + Vector2(0.8, -0.6), r * 0.96, 0.4, 2.6, 10, Color(PENCIL, 0.25), 1.0, true)
		var h := r * 0.22
		ci.draw_circle(c + Vector2(-h, 0), maxf(1.1, r * 0.08), Color(PENCIL, 0.5))
		ci.draw_circle(c + Vector2(h, 0), maxf(1.1, r * 0.08), Color(PENCIL, 0.5))

## The five marks in a row from `origin` (the first button's centre), `gap` apart. tier -1 = rival.
static func draw_buttons(ci: CanvasItem, origin: Vector2, t: int, progress: float, r := 14.0, gap := 38.0) -> void:
	if t < 0:
		# the rival band: the first button's place is pinned shut (crossed dressmaker's pins, a red-headed
		# pair); the other places are barely pencilled in. A dashed thread creeps toward it as the story
		# mends things (progress).
		for i in range(1, 5):
			ci.draw_arc(origin + Vector2(gap * i, 0), r, 0, TAU, 24, Color(PENCIL, 0.18), 1.2, true)
		draw_button(ci, origin, r, false)
		if progress > 0.02:
			var st := origin - Vector2(gap * 0.9, 0)
			ci.draw_dashed_line(st, st.lerp(origin - Vector2(r + 2, 0), progress), Color(THREAD, 0.8), 1.6, 4.0)
		_draw_pins(ci, origin, r * 1.5)
		return
	# the thread running from button to button, and on toward the next one
	var last := origin + Vector2(gap * t, 0)
	if t > 0:
		ci.draw_line(origin, last, Color(THREAD, 0.55), 1.6, true)
	if t < 4 and progress > 0.02:
		var end := last + Vector2(gap * progress, 0)
		var pts := PackedVector2Array()
		for k in 9:
			var f := float(k) / 8.0
			pts.append(last.lerp(end, f) + Vector2(0, sin(f * PI * 2.0) * 3.0))
		ci.draw_polyline(pts, THREAD, 1.8, true)
		# a needle at the thread's end
		ci.draw_line(end + Vector2(-2, 6), end + Vector2(5, -9), Color("#8d8f94"), 2.2, true)
		ci.draw_circle(end + Vector2(4.4, -8), 1.4, Color("#f4ead7"))
	for i in 5:
		draw_button(ci, origin + Vector2(gap * i, 0), r, i <= t)

static func _draw_pins(ci: CanvasItem, c: Vector2, s: float) -> void:
	for a in [-0.7, 0.7]:
		var d := Vector2(sin(a), -cos(a))
		var p0 := c - d * s
		var p1 := c + d * s
		ci.draw_line(p0, p1, Color("#7c7f86"), 2.2, true)
		ci.draw_circle(p0, 4.5, Color("#b84a3a"))
		ci.draw_arc(p0, 4.5, 0, TAU, 12, Palette.INK, 1.2, true)
