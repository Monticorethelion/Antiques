extends Control
## One thing in a storage unit's pile (P5): a cardboard box (maybe stacked on another), a sheet or tarp over
## something big, a lumpy tarp over a heap, a sheeted dresser with drawers, a plastic tub, a trash bag, a
## slatted crate, or a piece of bare junk. Containers hold 0..3 item instances you can't see until you open
## them. Drawn procedurally in the house style (warm ink outline, 2-3 tones per material).
## Used by the flashlight peek (look only) and by the uncover phase (tap to open, in layer order).
##   setup(obj_dict, item_instances:Array, interactive)
##   signal opened(node, insts)   the cover is off: these instances come out now (from reveal_rect())
##   signal blocked_tap(node)     tapped while something in front / on top still sits on it
##   signal note(node, text)      a little remark (empty box, empty drawer...)

signal opened(node, insts: Array)
signal blocked_tap(node)
signal note(node, text: String)

const INK := Color("#3b2a20")
const CARD := [Color("#c99b62"), Color("#a97c46"), Color("#e2bd86"), Color("#8a6236")]
const TAPE := Color("#d9c08a")
const SHEET := [Color("#ece5d6"), Color("#cfc5b1"), Color("#fbf7ee")]
const TARP := [Color("#4f7ea3"), Color("#3c6585"), Color("#77a3c4")]
const TUB := [Color("#9fb6c4"), Color("#7f98a8"), Color("#d4e2ea")]
const LID := [Color("#3d6f8e"), Color("#2c5670")]
const BAG := [Color("#2d3234"), Color("#1d2122"), Color("#6d7678")]
const CRATE := [Color("#b98a5a"), Color("#94693f"), Color("#d6ab78")]
const WOOD := [Color("#8a5a3b"), Color("#6e4529"), Color("#a8744e")]
const EMPTY_NOTES := ["Packing peanuts. Just packing peanuts.", "Old towels. Damp ones.", "Christmas lights, all one knot.",
	"Tax papers from 1998. Nope.", "Empty. Somebody already took the good stuff.", "Bubble wrap, mostly popped.",
	"Phone books. So many phone books.", "Wire hangers and regret."]
const DRAWER_NOTES := ["Empty drawer. Old receipts.", "Just a dead moth.", "Rubber bands and a single button."]

var o: Dictionary = {}
var items: Array = []           # instances inside
var kind := "box"
var interactive := false
var state := "closed"           # closed | opening | drawers | cleared
var blocked := false
var art: TextureRect            # the item itself, for bare junk and the thing under a sheet
var cover: Control
var drawers := 0
var drawer_i := 0
var _drawer_out: Array = [0.0, 0.0, 0.0]
var _pressed := false
var _press := Vector2.ZERO
var _drag_max := 0.0
var _cut := 0.0
var _open := 0.0
var _t := randf() * 10.0
var _wiggle := 0.0
var _dim := 0.0                 # 0 free .. 1 blocked (tweened)

func setup(obj: Dictionary, insts: Array, is_interactive: bool) -> void:
	o = obj
	items = insts
	kind = str(obj.get("kind", "box"))
	interactive = is_interactive
	var s := float(obj.get("s", 1.0))
	size = Vector2(float(obj.get("w", 150)) * s, float(obj.get("h", 130)) * s)
	position = Vector2(float(obj.get("x", 640)) - size.x * 0.5, float(obj.get("y", 600)) - size.y)
	pivot_offset = Vector2(size.x * 0.5, size.y)
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	if kind == "dresser":
		drawers = 3
	if kind in ["loose", "tarp"] and not items.is_empty():
		var px := minf(size.x, size.y) * (1.0 if kind == "loose" else 0.96)
		art = ItemDB.make_art(items[0], 256)
		art.custom_minimum_size = Vector2.ZERO
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.position = Vector2((size.x - px) * 0.5, size.y - px)
		add_child(art)
		art.size = Vector2(px, px)
		art.set_deferred("size", Vector2(px, px))
		if kind == "tarp":
			art.modulate.a = 0.0
	cover = Control.new()
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.size = size
	cover.draw.connect(_draw_cover)
	add_child(cover)

func ci() -> int:
	return int(o.get("ci", -1))

## Screen rect of this object (for blocking tests and the peek).
func grect() -> Rect2:
	return Rect2(position, size)

## Where the contents appear when opened (local to the parent).
func reveal_rect() -> Rect2:
	if kind in ["tarp", "loose"] and art:
		return Rect2(position + art.position, art.size)
	var px := clampf(minf(size.x, size.y) * 0.9, 84.0, 150.0)
	var top := size.y * (0.22 if kind != "dresser" else 0.5)
	return Rect2(position + Vector2((size.x - px) * 0.5, top - px * 0.7), Vector2(px, px))

func art_center_global() -> Vector2:
	return global_position + Vector2(size.x * 0.5, size.y * 0.55)

func set_blocked(b: bool, animate := true) -> void:
	if b == blocked and animate:
		return
	var was := blocked
	blocked = b
	if not interactive:
		return
	if not animate:
		_dim = 1.0 if b else 0.0
		_apply_dim()
		return
	var tw := create_tween()
	tw.tween_method(func(v): _dim = v; _apply_dim(), _dim, 1.0 if b else 0.0, 0.3)
	if was and not b:
		# freed up: a little settle hop
		var tw2 := create_tween()
		tw2.tween_property(self, "scale", Vector2(1.04, 0.96), 0.1)
		tw2.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK)

func _apply_dim() -> void:
	var k := 1.0 - 0.34 * _dim
	modulate = Color(k, k * 0.98, k * 0.96, modulate.a)

func _process(delta: float) -> void:
	_t = PatinaSettings.loop_time(_t + delta)
	if _wiggle > 0.0:
		_wiggle = maxf(0.0, _wiggle - delta * 2.5)
		rotation = sin(_t * 40.0) * 0.035 * _wiggle
	if interactive and state in ["closed", "drawers"] and not blocked:
		cover.queue_redraw()

func wiggle() -> void:
	_wiggle = 1.0

# ------------------------------------------------------------------------------------------ input
func _gui_input(e: InputEvent) -> void:
	if not interactive or state in ["opening", "cleared"]:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_pressed = true
			_press = e.position
			_drag_max = 0.0
			accept_event()
		elif _pressed:
			_pressed = false
			accept_event()
			if blocked:
				_wiggle = 0.6
				blocked_tap.emit(self)
				return
			open()
	elif e is InputEventMouseMotion and _pressed and state == "closed" and not blocked:
		_drag_max = maxf(_drag_max, (e.position - _press).length())
		if kind == "box" and _cut < 1.0 and absf(e.relative.x) > 0.5:
			_cut = minf(1.0, _cut + absf(e.relative.x) / (size.x * 0.55))
			cover.queue_redraw()
			if _cut >= 1.0:
				_pressed = false
				open()

func _set_cut(v: float) -> void:
	_cut = v
	cover.queue_redraw()

func _set_open(v: float) -> void:
	_open = v
	cover.queue_redraw()

## Open the next layer of this thing: slit the tape and fold back the flaps, pull the sheet, pop the lid,
## tear the bag, or (dresser) pull the sheet and then one drawer per tap. Awaitable.
func open() -> void:
	if state == "drawers":
		await _open_drawer()
		return
	if state != "closed" or blocked:
		return
	state = "opening"
	if kind == "box" and _cut < 1.0:
		PSfx.play("whoosh", 1.7, -9.0)
		var twc := create_tween()
		twc.tween_method(_set_cut, _cut, 1.0, 0.2)
		await twc.finished
	PSfx.play("page", 0.7 + randf() * 0.2, -6.0)
	var tw := create_tween()
	tw.set_parallel(true)
	var dur := 0.5 if kind in ["tarp", "heap", "dresser"] else 0.34
	tw.tween_method(_set_open, 0.0, 1.0, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if kind == "tarp" and art:
		tw.tween_property(art, "modulate:a", 1.0, dur * 0.8).set_delay(dur * 0.15)
	if kind == "loose":
		tw.tween_property(self, "scale", Vector2(1.08, 1.08), 0.12)
	await tw.finished
	if kind == "dresser":
		state = "drawers"
		cover.queue_redraw()
		note.emit(self, "Three drawers. Tap to pull them.")
		return
	_hand_over(items)
	if items.is_empty():
		note.emit(self, EMPTY_NOTES[int(o.get("seed", 0)) % EMPTY_NOTES.size()])
	await get_tree().create_timer(0.3).timeout
	clear_away()

func _open_drawer() -> void:
	if drawer_i >= drawers:
		return
	state = "opening"
	var d := drawer_i
	drawer_i += 1
	PSfx.play("whoosh", 1.2, -10.0)
	var tw := create_tween()
	tw.tween_method(func(v): _drawer_out[d] = v; cover.queue_redraw(), 0.0, 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	# drawers hold the dresser's items in order (top drawer first); the rest are empty
	if d < items.size():
		_hand_over([items[d]])
	else:
		note.emit(self, DRAWER_NOTES[(int(o.get("seed", 0)) + d) % DRAWER_NOTES.size()])
	if drawer_i >= drawers:
		await get_tree().create_timer(0.35).timeout
		clear_away()
	else:
		state = "drawers"

func _hand_over(insts: Array) -> void:
	if art and not insts.is_empty():
		art.visible = false
	opened.emit(self, insts)

## Haul the empty container out of the way (reveals what was behind it).
func clear_away() -> void:
	if state == "cleared":
		return
	state = "cleared"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "modulate:a", 0.0, 0.35)
	tw.tween_property(self, "position:y", position.y + 18.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "scale", Vector2(0.92, 0.92), 0.35)
	await tw.finished
	visible = false

## Instantly gone (skipping).
func set_cleared() -> void:
	state = "cleared"
	visible = false

# ------------------------------------------------------------------------------------------ drawing
func _draw() -> void:
	# floor contact shadow (only for things standing on the floor)
	if int(o.get("tier", 0)) > 0:
		return
	var c := Vector2(size.x * 0.5, size.y - 2)
	draw_set_transform(c, 0, Vector2(1.0, 0.2))
	for i in 5:
		draw_circle(Vector2.ZERO, size.x * (0.56 - i * 0.07), Color(0.1, 0.06, 0.04, 0.07))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_cover() -> void:
	match kind:
		"box":
			_draw_box()
		"tarp":
			_draw_tarp()
		"heap":
			_draw_heap()
		"dresser":
			_draw_dresser()
		"tub":
			_draw_tub()
		"bag":
			_draw_bag()
		"crate":
			_draw_crate()
		_:
			_draw_loose()

func _draw_heap() -> void:
	# a tarp thrown over several things: two or three humps, a corner of something poking out
	var w := size.x
	var h := size.y
	var blue: bool = float(o.get("tint", 0.0)) > 0.45
	var pal: Array = TARP if blue else SHEET
	var sd: int = int(o.get("seed", 1))
	var away := _open
	cover.draw_set_transform(Vector2(away * w * 0.7, -away * h * 0.3), away * 0.45, Vector2.ONE)
	var a := 1.0 - away * 0.6
	var pts := PackedVector2Array()
	var n := 22
	pts.append(Vector2(-6, h - 2))
	for i in n + 1:
		var t := float(i) / n
		var bump := 0.55 * sin(t * PI) + 0.32 * maxf(0.0, sin(t * PI * 2.6 + sd)) + 0.18 * maxf(0.0, sin(t * PI * 4.3 + sd * 0.7))
		pts.append(Vector2(lerpf(2, w - 2, t), h - h * clampf(bump, 0.08, 1.0)))
	pts.append(Vector2(w + 6, h - 2))
	cover.draw_colored_polygon(pts, Color(pal[0], a))
	for i in 5:
		var x := w * (0.12 + 0.18 * i) + sin(sd + i * 2.0) * 10.0
		cover.draw_line(Vector2(x, h * 0.45), Vector2(x + (i % 2 * 2 - 1) * w * 0.04, h - 4), Color(pal[1], 0.8 * a), 3.0)
	cover.draw_polyline(pts.slice(1, n + 2), Color(pal[2], 0.85 * a), 5.0)
	var p2 := pts.duplicate()
	p2.append(pts[0])
	cover.draw_polyline(p2, Color(INK, a), 2.6, true)
	if blue:
		for gx in [0.06, 0.5, 0.94]:
			cover.draw_circle(Vector2(w * gx, h - 9), 3.5, Color("#c9c4b6", a))
			cover.draw_arc(Vector2(w * gx, h - 9), 3.5, 0, TAU, 12, Color(INK, a), 1.4)
	cover.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_dresser() -> void:
	var w := size.x
	var h := size.y
	var top := h * 0.1
	var body := Rect2(w * 0.06, top, w * 0.88, h - top - h * 0.07)
	if state != "closed" or _open > 0.0:
		# the dresser itself: top board, three drawers, little feet
		var dk := Color(1, 1, 1, clampf(_open * 2.0, 0.0, 1.0))
		cover.draw_rect(Rect2(body.position.x + 6, body.end.y - 2, 12, h * 0.07), WOOD[1] * dk)
		cover.draw_rect(Rect2(body.end.x - 18, body.end.y - 2, 12, h * 0.07), WOOD[1] * dk)
		cover.draw_rect(body, WOOD[0] * dk)
		cover.draw_rect(Rect2(body.position.x - 6, top - 10, body.size.x + 12, 14), WOOD[2] * dk)
		cover.draw_rect(Rect2(body.position.x - 6, top - 10, body.size.x + 12, 14), INK * dk, false, 2.4)
		cover.draw_rect(body, INK * dk, false, 2.6)
		var dh := (body.size.y - 16) / 3.0
		for d in 3:
			var out := float(_drawer_out[d]) * dh * 0.55
			var r := Rect2(body.position.x + 8, body.position.y + 6 + d * (dh + 2) + out * 0.5, body.size.x - 16, dh - 4)
			if out > 0.0:
				cover.draw_rect(Rect2(r.position.x, r.position.y - out * 0.5, r.size.x, out * 0.7), Color("#2a1a10") * dk)
			cover.draw_rect(Rect2(r.position + Vector2(-out * 0.08, 0), r.size + Vector2(out * 0.16, out * 0.2)), (WOOD[2] if d % 2 == 0 else WOOD[2].darkened(0.06)) * dk)
			cover.draw_rect(Rect2(r.position + Vector2(-out * 0.08, 0), r.size + Vector2(out * 0.16, out * 0.2)), INK * dk, false, 2.0)
			var kc := r.get_center() + Vector2(0, out * 0.1)
			cover.draw_circle(kc, 5.5, Color("#d9b45a") * dk)
			cover.draw_arc(kc, 5.5, 0, TAU, 12, INK * dk, 1.6)
			if interactive and state == "drawers" and d == drawer_i and not blocked:
				var ga := 0.35 + 0.3 * sin(_t * 5.0)
				cover.draw_rect(r.grow(3), Color(Palette.GLOW, ga), false, 3.0)
	if _open < 1.0:
		# the dust sheet over it, sliding off to the right
		var away := _open
		cover.draw_set_transform(Vector2(away * w * 0.8, -away * h * 0.2), away * 0.4, Vector2.ONE)
		var a := 1.0 - away
		var pts := PackedVector2Array([Vector2(-6, h - 2), Vector2(0, top + 4), Vector2(w * 0.1, top - 8), Vector2(w * 0.9, top - 10),
			Vector2(w, top + 2), Vector2(w + 8, h - 2)])
		for i in range(10, -1, -1):
			pts.append(Vector2(lerpf(-6, w + 8, i / 10.0), h - 2 + (5.0 if i % 2 == 0 else 0.0)))
		cover.draw_colored_polygon(pts, Color(SHEET[0], a))
		for i in 4:
			var x := w * (0.18 + 0.22 * i)
			cover.draw_line(Vector2(x, top + 6), Vector2(x - 6 + i * 4, h - 4), Color(SHEET[1], 0.9 * a), 3.0)
		cover.draw_line(Vector2(w * 0.1, top - 6), Vector2(w * 0.9, top - 8), Color(SHEET[2], a), 4.0)
		var p2 := pts.duplicate()
		p2.append(pts[0])
		cover.draw_polyline(p2, Color(INK, a), 2.6, true)
		cover.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _ol(pts: PackedVector2Array, w := 2.6) -> void:
	var p2 := pts.duplicate()
	p2.append(pts[0])
	cover.draw_polyline(p2, INK, w, true)

func _poly(pts: PackedVector2Array, col: Color, w := 2.6) -> void:
	cover.draw_colored_polygon(pts, col)
	_ol(pts, w)

func _draw_box() -> void:
	var w := size.x
	var h := size.y
	var k: float = o.get("tint", 0.5)
	var body := CARD[0].lerp(CARD[2], 0.15 * k)
	var x1 := w * 0.78
	var top := h * 0.32
	var dep := h * 0.16
	var front := PackedVector2Array([Vector2(2, top), Vector2(x1, top), Vector2(x1, h - 2), Vector2(2, h - 2)])
	var side := PackedVector2Array([Vector2(x1, top), Vector2(w - 2, top - dep), Vector2(w - 2, h - 2 - dep), Vector2(x1, h - 2)])
	var lid := PackedVector2Array([Vector2(2, top), Vector2(x1, top), Vector2(w - 2, top - dep), Vector2(w * 0.22, top - dep)])
	_poly(side, CARD[1])
	_poly(front, body)
	# cardboard flute marks + a scuff
	cover.draw_line(Vector2(8, top + 10), Vector2(x1 - 8, top + 10), Color(CARD[1], 0.6), 1.5)
	cover.draw_line(Vector2(x1 * 0.15, h * 0.82), Vector2(x1 * 0.35, h * 0.86), Color(CARD[3], 0.4), 2.0)
	if _open <= 0.01:
		_poly(lid, CARD[2])
		# seam between the two top flaps
		var s0 := Vector2((2 + x1) * 0.5, top)
		var s1 := Vector2((w * 0.22 + w - 2) * 0.5, top - dep)
		cover.draw_line(s0, s1, Color(INK, 0.5), 1.5)
		# tape along the seam and down the front, cut progressively
		var tw := maxf(6.0, w * 0.09)
		var cut := _cut
		var tape_col := TAPE
		var nrm := Vector2(1, 0) * tw * 0.5
		var tp := PackedVector2Array([s0 - nrm, s1 - nrm, s1 + nrm, s0 + nrm])
		cover.draw_colored_polygon(tp, Color(tape_col, 0.95))
		var fr := PackedVector2Array([s0 - nrm, s0 + nrm, s0 + nrm + Vector2(0, h * 0.22), s0 - nrm + Vector2(0, h * 0.22)])
		cover.draw_colored_polygon(fr, Color(tape_col, 0.95))
		cover.draw_line(s0 - nrm + Vector2(0, h * 0.22), s0 + nrm + Vector2(0, h * 0.22), Color(INK, 0.4), 1.2)
		if cut > 0.0:
			# slit line along the tape
			cover.draw_line(s0, s0.lerp(s1, cut), INK, 2.0)
			cover.draw_line(s0, s0 + Vector2(0, h * 0.22 * cut), INK, 2.0)
		cover.draw_line(s0 + nrm * 0.4, s1 + nrm * 0.4, Color(1, 1, 1, 0.35), 1.2)
		if interactive and state == "closed" and cut < 1.0 and not blocked:
			# dotted "cut here" guide that breathes
			var a := 0.35 + 0.35 * sin(_t * 4.0)
			for i in 6:
				var p := Vector2(lerpf(-12, x1 + 8, i / 5.0), top - 14)
				cover.draw_circle(p, 2.2, Color(Palette.GLOW, a))
	else:
		# open flaps tilting outward + dark inside
		var inner := PackedVector2Array([Vector2(8, top), Vector2(x1 - 4, top), Vector2(w - 8, top - dep + 4), Vector2(w * 0.22 + 4, top - dep + 4)])
		cover.draw_colored_polygon(inner, Color("#3a2618"))
		var lift := _open * h * 0.3
		_poly(PackedVector2Array([Vector2(2, top), Vector2(x1, top), Vector2(x1 - 6, top + lift * 0.4 + 6), Vector2(-4, top + lift * 0.4 + 6)]), CARD[1])
		_poly(PackedVector2Array([Vector2(w * 0.22, top - dep), Vector2(w - 2, top - dep), Vector2(w - 10, top - dep - lift), Vector2(w * 0.22 + 8, top - dep - lift)]), CARD[2])
		_poly(PackedVector2Array([Vector2(2, top), Vector2(w * 0.22, top - dep), Vector2(w * 0.12 - lift * 0.6, top - dep - lift * 0.5), Vector2(-lift * 0.5, top - lift * 0.3)]), CARD[2].darkened(0.05))
	_ol(front)
	# marker label on the front
	var lab := str(o.get("label", ""))
	if lab != "":
		var fs := int(clampf(w * 0.15, 13, 26))
		var font := Palette.font_hand
		var tw2 := font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if tw2 > x1 - 16:
			fs = int(fs * (x1 - 16) / tw2)
			tw2 = font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		cover.draw_string(font, Vector2((x1 - tw2) * 0.5 + 2, top + (h - top) * 0.62), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#2a1d14", 0.88))

func _draw_tarp() -> void:
	var w := size.x
	var h := size.y
	var blue: bool = float(o.get("tint", 0.0)) > 0.62
	var pal: Array = TARP if blue else SHEET
	var sd: int = int(o.get("seed", 1))
	var away := _open
	cover.draw_set_transform(Vector2(away * w * 0.6, -away * h * 0.25), away * 0.5, Vector2.ONE)
	var pts := PackedVector2Array()
	var n := 14
	pts.append(Vector2(-4, h - 2))
	for i in n + 1:
		var t := float(i) / n
		var bump := sin(t * PI) * 0.82 + 0.1 * sin(t * 9.0 + sd) + 0.06 * sin(t * 17.0 + sd * 0.3)
		pts.append(Vector2(lerpf(4, w - 4, t), h - h * clampf(bump, 0.05, 1.0)))
	pts.append(Vector2(w + 4, h - 2))
	# hem with folds at the bottom
	for i in range(8, -1, -1):
		var t := float(i) / 8.0
		pts.append(Vector2(lerpf(-4, w + 4, t), h - 2 + (4.0 if i % 2 == 0 else 0.0)))
	cover.draw_colored_polygon(pts, pal[0])
	# folds: shaded pleats falling from the high points
	for i in 4:
		var x := w * (0.2 + 0.2 * i) + sin(sd + i) * 8.0
		var shade := PackedVector2Array([Vector2(x, h * 0.25), Vector2(x + w * 0.05, h * 0.3), Vector2(x + w * 0.08, h - 2), Vector2(x - w * 0.03, h - 2)])
		cover.draw_colored_polygon(shade, Color(pal[1], 0.7))
		cover.draw_line(Vector2(x, h * 0.28), Vector2(x - w * 0.02, h - 4), Color(INK, 0.35), 1.6)
	# lit top
	cover.draw_polyline(pts.slice(1, n + 2), Color(pal[2], 0.8), 5.0)
	var p2 := pts.duplicate()
	p2.append(pts[0])
	cover.draw_polyline(p2, INK, 2.6, true)
	if blue:
		for gx in [0.12, 0.88]:
			cover.draw_circle(Vector2(w * gx, h - 10), 3.5, Color("#c9c4b6"))
			cover.draw_arc(Vector2(w * gx, h - 10), 3.5, 0, TAU, 12, INK, 1.4)
	cover.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_tub() -> void:
	var w := size.x
	var h := size.y
	var top := h * 0.18
	var lid_off := _open * h * 0.6
	var body := PackedVector2Array([Vector2(6, top), Vector2(w - 6, top), Vector2(w - 14, h - 2), Vector2(14, h - 2)])
	# frosted plastic: you can make out vague coloured shapes inside, nothing more
	cover.draw_colored_polygon(body, Color("#55636b"))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(o.get("seed", 1))
	for i in mini(items.size() * 2 + 1, 5):
		var bc := Color.from_hsv(rng.randf(), 0.35, rng.randf_range(0.35, 0.6))
		cover.draw_circle(Vector2(rng.randf_range(w * 0.25, w * 0.75), rng.randf_range(top + h * 0.25, h - 18)), rng.randf_range(w * 0.08, w * 0.17), bc)
	cover.draw_colored_polygon(body, Color(TUB[0], 0.8))
	cover.draw_colored_polygon(PackedVector2Array([Vector2(w * 0.7, top), Vector2(w - 6, top), Vector2(w - 14, h - 2), Vector2(w * 0.74, h - 2)]), Color(TUB[1], 0.6))
	cover.draw_line(Vector2(18, top + 12), Vector2(22, h - 12), Color(TUB[2], 0.7), 4.0)
	for i in 3:
		var y := lerpf(top + 18, h - 10, i / 2.0)
		cover.draw_line(Vector2(12 + i, y), Vector2(w - 12 - i, y), Color(TUB[1], 0.5), 1.5)
	_ol(body)
	var lid := PackedVector2Array([Vector2(0, top - 10 - lid_off), Vector2(w, top - 10 - lid_off), Vector2(w - 2, top + 6 - lid_off), Vector2(2, top + 6 - lid_off)])
	cover.draw_set_transform(Vector2(_open * w * 0.4, 0), -_open * 0.35, Vector2.ONE)
	_poly(lid, LID[0])
	cover.draw_line(Vector2(6, top - 6 - lid_off), Vector2(w - 6, top - 6 - lid_off), Color(TUB[2], 0.5), 2.0)
	cover.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_bag() -> void:
	var w := size.x
	var h := size.y
	var sq := 1.0 + _open * 0.3
	var c := Vector2(w * 0.5, h * 0.6)
	var pts := PackedVector2Array()
	var n := 28
	var sd: int = int(o.get("seed", 1))
	for i in n:
		var a := TAU * i / n
		var r := Vector2(w * 0.46 * sq, h * 0.4 / sq) * (1.0 + 0.06 * sin(a * 5.0 + sd))
		var p := c + Vector2(cos(a) * r.x, sin(a) * r.y)
		p.y = minf(p.y, h - 2)
		pts.append(p)
	var green: bool = float(o.get("tint", 0.0)) > 0.7
	var base_c: Color = Color("#3e5a3a") if green else BAG[0]
	cover.draw_colored_polygon(pts, base_c)
	cover.draw_colored_polygon(PackedVector2Array([c + Vector2(w * 0.1, -h * 0.1), c + Vector2(w * 0.42, 0), c + Vector2(w * 0.3, h * 0.36), c + Vector2(w * 0.05, h * 0.38)]), Color(BAG[1], 0.6))
	# shine streaks
	cover.draw_arc(c + Vector2(-w * 0.12, -h * 0.06), w * 0.2, PI * 1.1, PI * 1.5, 10, Color(BAG[2], 0.8), 3.0)
	cover.draw_arc(c + Vector2(w * 0.1, h * 0.05), w * 0.12, PI * 1.2, PI * 1.45, 8, Color(BAG[2], 0.5), 2.0)
	var p2 := pts.duplicate()
	p2.append(pts[0])
	cover.draw_polyline(p2, INK, 2.6, true)
	# knot + ears
	var kt := Vector2(w * 0.5, h * 0.22)
	_poly(PackedVector2Array([kt + Vector2(-10, 4), kt + Vector2(-26, -18), kt + Vector2(-8, -10), kt + Vector2(0, -4)]), base_c, 2.2)
	_poly(PackedVector2Array([kt + Vector2(8, 4), kt + Vector2(24, -16), kt + Vector2(8, -10), kt + Vector2(0, -4)]), base_c, 2.2)
	cover.draw_circle(kt + Vector2(0, 2), 6, base_c)
	cover.draw_arc(kt + Vector2(0, 2), 6, 0, TAU, 12, INK, 2.0)
	if _open > 0.0:
		cover.draw_line(c + Vector2(-w * 0.2, -h * 0.1), c + Vector2(w * 0.15, h * 0.05), Color("#120f0e"), 6.0 * _open)

func _draw_crate() -> void:
	var w := size.x
	var h := size.y
	var top := h * 0.12
	var slat_h := (h - top) / 4.6
	# dark inside, seen between the slats
	cover.draw_rect(Rect2(6, top + (1.0 - _open) * 0.0, w - 12, h - top - 4), Color("#24170e"))
	for i in 4:
		var y := top + i * (slat_h * 1.18)
		var off := 0.0
		if i == 0:
			off = -_open * h * 0.5
		var r := Rect2(2, y + off, w - 4, slat_h)
		cover.draw_rect(r, CRATE[0] if i % 2 == 0 else CRATE[0].darkened(0.06))
		cover.draw_line(r.position + Vector2(4, 3), r.position + Vector2(r.size.x - 4, 3), Color(CRATE[2], 0.8), 2.0)
		cover.draw_rect(r, INK, false, 2.2)
		for nx in [10.0, w - 12.0]:
			cover.draw_circle(Vector2(nx, y + off + slat_h * 0.5), 2.2, Color("#5a4a40"))
	# corner posts
	for x in [2.0, w - 14.0]:
		var r2 := Rect2(x, top - 4, 12, h - top + 2)
		cover.draw_rect(r2, CRATE[1])
		cover.draw_rect(r2, INK, false, 2.2)
	if str(o.get("label", "")) != "":
		var fs2 := int(clampf(w * 0.1, 11, 18))
		cover.draw_string(Palette.font_ui_black, Vector2(w * 0.16, top + slat_h * 2.1), str(o.label), HORIZONTAL_ALIGNMENT_LEFT, w * 0.7, fs2, Color("#5a3020", 0.6))
	else:
		var stencil := "FRAGILE" if int(o.get("seed", 0)) % 2 == 0 else "THIS SIDE UP"
		var fs := int(clampf(w * 0.09, 10, 16))
		cover.draw_string(Palette.font_ui_black, Vector2(w * 0.2, top + slat_h * 2.0), stencil, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#5a3020", 0.55))

func _draw_loose() -> void:
	var w := size.x
	var h := size.y
	var a := 1.0 - _open
	# dusty film + cobweb draped across a corner
	var sd: int = int(o.get("seed", 3))
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for i in 26:
		var p := Vector2(rng.randf_range(w * 0.15, w * 0.85), rng.randf_range(h * 0.15, h * 0.95))
		cover.draw_circle(p, rng.randf_range(1.0, 2.6), Color(0.85, 0.8, 0.7, 0.35 * a))
	var cw := Vector2(w * 0.78, h * 0.1)
	for i in 5:
		var ang := PI * 0.5 + i * 0.32
		cover.draw_line(cw, cw + Vector2(cos(ang), sin(ang)) * w * 0.32, Color(1, 1, 1, 0.45 * a), 1.0)
	for r in [0.1, 0.18, 0.26]:
		cover.draw_arc(cw, w * r, PI * 0.5, PI * 1.8, 10, Color(1, 1, 1, 0.35 * a), 1.0)
