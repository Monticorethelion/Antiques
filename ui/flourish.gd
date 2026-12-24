class_name Flourish
extends CanvasLayer
## Scene-transition flourish: a sheet of paper sweeps across, a brass rule draws itself and a
## title card appears ("Day 4" / "Thursday"), then the sheet sweeps away.
##   await Flourish.play("Day 4", "Thursday")            # full in-hold-out
##   var f := await Flourish.cover("Week 2", "Rent due")  # covers the screen and returns...
##   Router.goto("hub"); await f.reveal()                 # ...then uncovers when you're ready
## The layer (95) sits under the Router fade (100) but over everything else.

var title := ""
var subtitle := ""
var _in := 0.0
var _out := 0.0
var _orn := 0.0
var _txt := 0.0
var _stamp := 0.0
var _tear := 0.0
var _sweep := 0.0
var _canvas: Control
var _seed := randi() % 1000

static func play(t: String = "", sub: String = "", hold: float = 0.9) -> void:
	var f := await cover(t, sub)
	await f.get_tree().create_timer(hold).timeout
	await f.reveal()

static func cover(t: String = "", sub: String = "") -> Flourish:
	var f := Flourish.new()
	f.title = t
	f.subtitle = sub
	PModal.root_add(f)
	await f._animate_in()
	return f

func _init() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	PSfx.play("whoosh", 1.0, -6.0)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_canvas)
	add_child(_canvas)

func _tw_val(setter: Callable, from: float, to: float, dur: float, trans := Tween.TRANS_CUBIC, ez := Tween.EASE_IN_OUT) -> Tween:
	var tw := create_tween()
	tw.tween_method(func(x): setter.call(x); _canvas.queue_redraw(), from, to, dur).set_trans(trans).set_ease(ez)
	return tw

func _animate_in() -> void:
	if not is_node_ready():
		await ready
	await _tw_val(func(x): _in = x, 0.0, 1.0, 0.45).finished
	_tw_val(func(x): _orn = x, 0.0, 1.0, 0.5, Tween.TRANS_QUART, Tween.EASE_OUT)
	await _tw_val(func(x): _txt = x, 0.0, 1.0, 0.35, Tween.TRANS_SINE, Tween.EASE_OUT).finished
	# yesterday's calendar page tears off and tumbles away: time has passed
	PSfx.play("page", 0.9, -4.0)
	_tw_val(func(x): _sweep = x, 0.0, 1.0, 0.9, Tween.TRANS_SINE, Tween.EASE_OUT)
	await _tw_val(func(x): _tear = x, 0.0, 1.0, 0.75, Tween.TRANS_QUAD, Tween.EASE_IN).finished
	PSfx.play("click", 0.6, 0.0)
	await _tw_val(func(x): _stamp = x, 0.0, 1.0, 0.22, Tween.TRANS_BACK, Tween.EASE_OUT).finished

func reveal() -> void:
	_tw_val(func(x): _stamp = x, 1.0, 0.0, 0.18)
	await _tw_val(func(x): _txt = x, 1.0, 0.0, 0.18).finished
	await _tw_val(func(x): _out = x, 0.0, 1.0, 0.45).finished
	queue_free()

func _draw_canvas() -> void:
	var vs := _canvas.size
	var w := vs.x + 120.0
	var x := lerpf(-w, -60.0, _in) + (w) * _out
	var r := Rect2(Vector2(x, -20), Vector2(w, vs.y + 40))
	Palette.draw_paper(_canvas, r, _seed, Palette.PAPER, {"amp": 14.0, "shadow": 2.0, "shadow_scale": 3.0})
	# a band of golden light sweeps across the card as the day turns over
	if _sweep > 0.0 and _sweep < 1.0:
		var sx := lerpf(-300.0, vs.x + 300.0, _sweep) + x + 60
		var sa := sin(_sweep * PI) * 0.22
		var g0 := Color(1.0, 0.86, 0.55, 0.0)
		var g1 := Color(1.0, 0.86, 0.55, sa)
		_canvas.draw_polygon(PackedVector2Array([Vector2(sx - 220, 0), Vector2(sx, 0), Vector2(sx - 120, vs.y), Vector2(sx - 340, vs.y)]), PackedColorArray([g0, g1, g1, g0]))
		_canvas.draw_polygon(PackedVector2Array([Vector2(sx, 0), Vector2(sx + 160, 0), Vector2(sx + 40, vs.y), Vector2(sx - 120, vs.y)]), PackedColorArray([g1, g0, g0, g1]))
	# streaks trailing the sheet's leading edge while it moves
	var moving := (_in > 0.02 and _in < 0.98) or (_out > 0.02 and _out < 0.98)
	if moving:
		var edge := x + w if _out < 0.02 else x
		for i in 7:
			var yy := 60.0 + i * (vs.y - 120.0) / 6.0 + sin(i * 2.3) * 30.0
			var ln := 120.0 + 80.0 * absf(sin(i * 1.7))
			var dir := -1.0 if _out < 0.02 else 1.0
			_canvas.draw_line(Vector2(edge + dir * 30.0, yy), Vector2(edge + dir * (30.0 + ln), yy), Color(Palette.PAPER_LIGHT, 0.55), 3.0, true)
	# printed border with corner ornaments, moving with the sheet
	var c := Vector2(x + 60 + vs.x * 0.5, vs.y * 0.5)
	var fr := Rect2(Vector2(x + 60 + 34, 34), vs - Vector2(68, 68))
	_canvas.draw_rect(fr, Color(Palette.BRASS_DARK, 0.45), false, 2.0)
	_canvas.draw_rect(fr.grow(-7), Color(Palette.BRASS_DARK, 0.25), false, 1.0)
	for k in 4:
		var p: Vector2 = [fr.position, Vector2(fr.end.x, fr.position.y), fr.end, Vector2(fr.position.x, fr.end.y)][k]
		_canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -9), p + Vector2(9, 0), p + Vector2(0, 9), p + Vector2(-9, 0)]), Palette.BRASS)
		_canvas.draw_circle(p, 2.5, Palette.BRASS_DARK)
	var cap := "THE MAGPIE'S NEST  ·  LARKSPUR FALLS"
	var cf: Font = Palette.font_ui_black
	var cw := cf.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	_canvas.draw_string(cf, Vector2(c.x - cw * 0.5, fr.end.y - 22), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Palette.INK_SOFT, 0.7))
	if _orn > 0.0:
		var half := 260.0 * _orn
		var y := c.y + 6
		_canvas.draw_line(Vector2(c.x - half, y), Vector2(c.x - 16, y), Palette.BRASS_DARK, 2.0, true)
		_canvas.draw_line(Vector2(c.x + 16, y), Vector2(c.x + half, y), Palette.BRASS_DARK, 2.0, true)
		_canvas.draw_line(Vector2(c.x - half * 0.7, y + 7), Vector2(c.x - 24, y + 7), Color(Palette.BRASS_DARK, 0.5), 1.0, true)
		_canvas.draw_line(Vector2(c.x + 24, y + 7), Vector2(c.x + half * 0.7, y + 7), Color(Palette.BRASS_DARK, 0.5), 1.0, true)
		var d := 9.0 * _orn
		if d > 0.5:
			_canvas.draw_colored_polygon(PackedVector2Array([Vector2(c.x, y - d), Vector2(c.x + d, y), Vector2(c.x, y + d), Vector2(c.x - d, y)]), Palette.BRASS)
		for s in [-1, 1]:
			_canvas.draw_circle(Vector2(c.x + s * (half + 6), y), 3.0 * _orn, Palette.BRASS_DARK)
	if _txt > 0.0 and title != "":
		var f: Font = Palette.font_title_black
		# a long title shrinks to the room between the calendar page and the stamp
		var fs := ScreenFit.text_size(f, title, vs.x - 744.0, 64, 34)
		var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var a := _txt
		_canvas.draw_string(f, Vector2(c.x - tw * 0.5, c.y - 28 + (1.0 - a) * 10), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Palette.INK, a))
		if subtitle != "":
			var f2: Font = Palette.font_body_italic
			var rows := sub_rows(subtitle, vs.x - 744.0)
			var fs2 := sub_size(rows, vs.x - 744.0)
			for i in rows.size():
				var sw := f2.get_string_size(rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
				_canvas.draw_string(f2, Vector2(c.x - sw * 0.5, c.y + 58 + i * 34 + (1.0 - a) * 6), rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(Palette.INK_SOFT, a))

	_draw_calendar(Vector2(x + 60 + 250, c.y))
	if _stamp > 0.0:
		_draw_stamp(Vector2(x + 60 + vs.x - 250, c.y + 10))

## The rows the second line is drawn in, for that much room between the calendar page and the stamp.
## Two when it would need letters under 22 to fit on one.
static func sub_rows(t: String, room: float) -> Array:
	var cut := t.rfind("  ·  ")
	if cut < 0 or Palette.font_body_italic.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x <= room:
		return [t]
	return [t.left(cut), t.substr(cut + 5)]

static func sub_size(rows: Array, room: float) -> int:
	return rows.map(func(r): return ScreenFit.text_size(Palette.font_body_italic, r, room, 28)).min()

## Tear-off desk-calendar page: ring binding, red header with the weekday, big day number.
## While `_tear` runs, the previous day's page rips off the binding and tumbles away.
func _draw_calendar(p: Vector2) -> void:
	var num := ""
	var parts := title.split(" ")
	if parts.size() > 1 and parts[-1].is_valid_int():
		num = parts[-1]
	var head := subtitle.substr(0, 3).to_upper() if subtitle != "" else "DAY"
	var prev := str(int(num) - 1) if num != "" and int(num) > 1 else ""
	_canvas.draw_set_transform(p, deg_to_rad(-5.0), Vector2.ONE)
	var r := Rect2(Vector2(-92, -110), Vector2(184, 214))
	# a second page peeking out behind
	_canvas.draw_rect(Rect2(r.position + Vector2(7, 8), r.size), Color(Palette.INK, 0.18))
	_canvas.draw_rect(Rect2(r.position + Vector2(4, 4), r.size), Palette.PAPER_DARK)
	# today's number only shows once yesterday's page has peeled clear of it, so the two numbers
	# never overlap (it used to read "2221" mid-tear)
	var num_a := 1.0 if prev == "" else smoothstep(0.45, 0.95, _tear)
	_draw_page(r, head, num, 1.0, false, num_a)
	# binding rings
	for bx in [-50.0, 0.0, 50.0]:
		_canvas.draw_circle(Vector2(bx, r.position.y + 10), 6, Palette.INK)
		_canvas.draw_arc(Vector2(bx, r.position.y + 2), 10, PI * 1.05, PI * 1.95, 12, Palette.BRASS_DARK, 4.0, true)
	_canvas.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if prev != "" and _tear < 1.0:
		var t := _tear
		var off := Vector2(t * 300.0, -t * 90.0 + t * t * 420.0)
		var rot := deg_to_rad(-5.0 + t * 48.0)
		# the torn page stays opaque paper (it hides what's under it) and only fades at the end
		var a := 1.0 - smoothstep(0.6, 1.0, t)
		_canvas.draw_set_transform(p + off, rot, Vector2.ONE)
		_draw_page(r, "", prev, a, true)
		_canvas.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_page(r: Rect2, head: String, num: String, a: float, torn: bool, num_a := 1.0) -> void:
	if torn:
		_canvas.draw_rect(Rect2(r.position + Vector2(5, 9), r.size), Color(Palette.INK, 0.16 * a))
	_canvas.draw_rect(r, Color(Palette.PAPER_LIGHT, a))
	if not torn:
		_canvas.draw_rect(r, Palette.INK_SOFT, false, 2.0)
	var hr := Rect2(r.position, Vector2(r.size.x, 52))
	_canvas.draw_rect(hr, Color(Palette.ROSE if not torn else Palette.ROSE.darkened(0.12), a))
	_canvas.draw_rect(Rect2(hr.position + Vector2(0, hr.size.y - 4), Vector2(hr.size.x, 4)), Color(0, 0, 0, 0.15 * a))
	if torn:
		# ragged tear along the top where it came off the rings
		var pts := PackedVector2Array()
		var n := 18
		for i in n + 1:
			pts.append(Vector2(r.position.x + r.size.x * i / n, r.position.y + (6.0 if i % 2 == 0 else 1.0)))
		for i in n:
			_canvas.draw_line(pts[i], pts[i + 1], Color(Palette.PAPER_LIGHT, a), 2.0)
	var hf: Font = Palette.font_ui_black
	if head != "":
		var hw := hf.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		_canvas.draw_string(hf, Vector2(-hw * 0.5, hr.position.y + 38), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(Palette.PAPER_LIGHT, a))
	if num != "":
		var nf: Font = Palette.font_title_black
		var nw := nf.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 104).x
		if num_a > 0.0:
			_canvas.draw_string(nf, Vector2(-nw * 0.5, r.end.y - 44), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 104, Color(Palette.INK, a * num_a))
	else:
		PIcons.draw(_canvas, "calendar", Vector2(0, 20), 70, Color(Palette.INK, a))
	if not torn:
		var hf2: Font = Palette.font_hand
		var note := "open 8 – 9"
		var nw2 := hf2.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		_canvas.draw_string(hf2, Vector2(-nw2 * 0.5, r.end.y - 14), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(Palette.ink(Palette.ROSE), 0.9))
	else:
		# a scribbled cross-out: yesterday is done
		_canvas.draw_line(r.position + Vector2(30, 80), r.end - Vector2(30, 30), Color(Palette.ROSE.darkened(0.2), 0.7 * a), 4.0, true)

## Rubber stamp that thumps down once the title is in: "OPEN · THE MAGPIE'S NEST · EST. 1952".
func _draw_stamp(p: Vector2) -> void:
	var a := clampf(_stamp, 0.0, 1.0)
	var sc := lerpf(1.5, 1.0, _stamp)
	var ink := Color(Palette.ROSE.darkened(0.1), 0.78 * a)
	_canvas.draw_set_transform(p, deg_to_rad(9.0), Vector2(sc, sc))
	_canvas.draw_arc(Vector2.ZERO, 98, 0, TAU, 64, ink, 5.0, true)
	_canvas.draw_arc(Vector2.ZERO, 88, 0, TAU, 64, ink, 2.0, true)
	_canvas.draw_arc(Vector2.ZERO, 58, 0, TAU, 48, Color(ink, ink.a * 0.7), 1.5, true)
	var f: Font = Palette.font_ui_black
	for row in [["THE MAGPIE'S NEST", 11, -58.0], ["OPEN", 40, 15.0], ["EST. 1952", 12, 70.0]]:
		var t: String = row[0]
		var fs: int = row[1]
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if t == "OPEN":
			_canvas.draw_rect(Rect2(-104, -22, 208, 50), Palette.PAPER)
			_canvas.draw_rect(Rect2(-104, -22, 208, 50), ink, false, 3.0)
		_canvas.draw_string(f, Vector2(-w * 0.5, float(row[2])), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	for s in [-1.0, 1.0]:
		_canvas.draw_circle(Vector2(s * 74, -2), 4, ink)
	_canvas.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
