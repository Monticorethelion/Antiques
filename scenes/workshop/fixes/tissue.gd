extends "res://scenes/workshop/fixes/fix_job.gd"
## Better fix for paper: four strips of tissue along the tear, paste down the middle, then press it flat.

const STRIPS := 4
const HALF_W := 13.0

var phase := "lay"
var laid: Array = []          # offsets of the strips put down
var held := false
var at := Vector2.ZERO
var rest := Vector2.ZERO
var grab := Vector2.ZERO
var paste: Trace
var brush := Vector2.INF
var level := 0.0
var pressing := false
var clear := 0.0              # how far the dry tissue has vanished into the page

func setup() -> void:
	g._setup_mend()
	rest = corner(_mid(0))
	at = rest
	g._set_info("Strip 1 of %d: drag it onto the glowing stretch." % STRIPS)

func _span(i: int) -> Vector2:
	var l: float = g.tear_len / STRIPS
	return Vector2(maxf(0.0, l * i - 5.0), minf(g.tear_len, l * (i + 1) + 5.0))

func _line(i: int) -> PackedVector2Array:
	var s := _span(i)
	var out := PackedVector2Array()
	for k in 9:
		out.append(g._tear_point(lerpf(s.x, s.y, k / 8.0)))
	return out

func _mid(i: int) -> Vector2:
	return g._tear_point(g.tear_len * (i + 0.5) / STRIPS)

func _cut(i: int, open: float) -> void:
	var uv := PackedVector2Array()
	for p in _line(i):
		uv.append(g.screen_to_uv(p))
	g.wf.stroke(uv, (7.0 if open <= 0.0 else 3.0) / g.ITEM_PX, 1, open)

func tick(d: float) -> void:
	super.tick(d)
	if pressing:
		level = minf(1.4, level + d * 0.6)
	if phase == "done":
		clear = minf(1.0, clear + d * 1.6)

func press(p: Vector2) -> void:
	match phase:
		"lay":
			if p.distance_to(at) < 100.0:
				held = true
				grab = Vector2(0, -g.touch_lift) if g.touch_lift > 0.0 else at - p
				at = p + grab
				PSfx.play("page", 1.4, -14.0)
			else:
				g.float_text("Pick up a strip of tissue", p, Palette.PAPER, 20)
		"paste":
			brush = p + Vector2(0, -g.touch_lift)
			_brush()
		"press":
			pressing = true
			level = 0.0

func drag(p: Vector2, _rel: Vector2) -> void:
	if held:
		at = p + grab + wobble(Fix.tremble("tissue", g.ez))
	elif phase == "paste":
		brush = p + Vector2(0, -g.touch_lift)
		_brush()

func release(_p: Vector2) -> void:
	brush = Vector2.INF
	if held:
		held = false
		_drop()
	elif pressing:
		pressing = false
		_lift()

func _drop() -> void:
	var i := laid.size()
	var off := at - _mid(i)
	at = rest
	var tol := Fix.place_tol("tissue", g.ez)
	if off.length() > tol:
		if off.length() < tol * 3.0:
			g.float_text("Closer to the tear", _mid(i) + Vector2(0, -36), Palette.PAPER, 20)
		return
	laid.append(off * 0.4)
	_cut(i, 0.0)
	var v := Fix.score_place(off.length(), tol)
	g._score(v, "Dead straight" if v >= 0.85 else ("Good" if v >= 0.55 else "Crooked"), _mid(i))
	PSfx.play("pop", 1.3, -10.0)
	g.undo_fn = func():
		laid.pop_back()
		_cut(laid.size(), 1.0)
		phase = "lay"
		_say_strip()
	if laid.size() < STRIPS:
		_say_strip()
	else:
		_start_paste()

func _say_strip() -> void:
	g.set_note(str(WS.REPAIRS.tissue.blurb))
	g._set_info("Strip %d of %d: drag it onto the glowing stretch." % [laid.size() + 1, STRIPS])

func _start_paste() -> void:
	phase = "paste"
	paste = Trace.new(g.tear, Fix.trace_tol("tissue", g.ez))
	g.set_note("Now the paste. Start at the green dot and brush along the tear, keeping to the middle of the tissue.")
	g._set_info("Brush the paste along the tear.")

func _brush() -> void:
	if not paste.follow(brush):
		g._set_info("Pasted %d%%" % int(paste.prog / paste.length * 100.0))
		return
	var v := paste.score()
	g._score(v, "Smooth" if v >= 0.8 else ("Even enough" if v >= 0.5 else "Blotchy"), paste.head())
	g.undo_fn = _start_paste
	_start_press()

func _start_press() -> void:
	phase = "press"
	level = 0.0
	g.set_note("Last, press it flat. Hold anywhere on the page, and let go when the weight is in the green.")
	g._set_info("Hold to press. Let go in the green.")

func _lift() -> void:
	var band := Fix.press_band(g.ez)
	if level < 0.3:
		g.float_text("Longer than that", _mid(1), Palette.PAPER, 20)
		return
	var v := Fix.score_hold(level, band.x, band.y)
	phase = "done"
	g._score(v, "Flat as new" if v >= 1.0 else ("Still a ripple" if level < band.x else "Pressed too hard"), _mid(1))
	g.undo_fn = func():
		clear = 0.0
		_start_press()
	g._complete("Pasted and pressed. It dries under weights on the bench.")

func draw() -> void:
	g._draw_fibres(g.tear_len * laid.size() / STRIPS)
	var fx: Control = g.fx
	var gone := clear * lerpf(0.35, 0.92, clampf(g._quality(), 0.0, 1.0))
	if g.capturing and phase == "done":
		gone = lerpf(0.35, 0.92, clampf(g._quality(), 0.0, 1.0))
	for i in laid.size():
		_strip(_line(i), laid[i], 0.72 * (1.0 - gone))
	if paste != null and phase != "lay" and paste.prog > 0.0:
		var wet := paste.done_line()
		if wet.size() > 1:
			fx.draw_polyline(wet, Color(1, 1, 1, 0.34 * (1.0 - gone)), 9.0, true)
	if g.capturing or phase == "done":
		return
	match phase:
		"lay":
			var i := laid.size()
			fx.draw_polyline(_line(i), Color(Palette.GLOW, 0.5 + 0.3 * sin(g._pulse_t * 5.0)), 5.0, true)
			if held:
				fx.draw_arc(_mid(i), Fix.place_tol("tissue", g.ez), 0, TAU, 36, Color(Palette.GLOW, 0.5), 2.0, true)
			else:
				for k in range(STRIPS - i - 1, 0, -1):
					_strip(_line(i), rest - _mid(i) + Vector2(3, -4) * k, 0.8)
				fx.draw_arc(rest, 56 + 4 * sin(g._pulse_t * 4.0), 0, TAU, 36, Color(Palette.GLOW, 0.35), 2.0, true)
			_strip(_line(i), at - _mid(i), 0.9)
		"paste":
			draw_trace_head(paste)
			if brush != Vector2.INF:
				WSIcons.draw(fx, "brush", brush + Vector2(-22, -22), 60)
		"press":
			WSIcons.draw(fx, "weight", _mid(1).lerp(_mid(2), 0.5) + Vector2(0, -8.0 if pressing else -46.0), 92)
			if pressing:
				gauge(_mid(1), level, Fix.press_band(g.ez), ["Let go in the green", "NOW!", "Too much"])

func _strip(line: PackedVector2Array, off: Vector2, a: float) -> void:
	var moved := PackedVector2Array()
	for p in line:
		moved.append(p + off)
	var poly := ribbon(moved, HALF_W)
	g.fx.draw_colored_polygon(poly, Color("#fbf3dc", a))
	poly.append(poly[0])
	g.fx.draw_polyline(poly, Color("#b79f6e", a * 0.7), 1.2, true)

func demo() -> Dictionary:
	match phase:
		"lay":
			return {"path": PackedVector2Array([rest, _mid(laid.size())]), "hold": false}
		"paste":
			return {"path": g.tear, "hold": false}
		"press":
			return {"path": PackedVector2Array([_mid(1).lerp(_mid(2), 0.5)]), "hold": true}
	return {}

func mend_line() -> PackedVector2Array:
	return g.tear
