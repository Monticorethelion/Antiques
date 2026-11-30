extends Control
## Drag-to-scroll list for touch screens, with inertia and a slim pencil-line indicator.
## Add rows with add_row(control, callback); a tap (press + release without dragging) on a row calls
## its callback. All row descendants are set to MOUSE_FILTER_IGNORE so the scroller sees every event.

signal scrolled(v: float)

var content: VBoxContainer
var scroll := 0.0
var _vel := 0.0
var _pressed := false
var _dragging := false
var _press_pos := Vector2.ZERO
var _last_y := 0.0
var _last_t := 0
var _rows: Array = []      # [control, callable]
var indicator_color := Color(0.23, 0.16, 0.12, 0.35)
## Soft paper-coloured fades at the top/bottom edges whenever there is more content that way.
var fade_color := Color("#f6ecd6")
var fade_px := 64.0
## Draw a small "more" chevron at the bottom edge while content continues below.
var show_more_hint := true
## Reserved strip at the page bottom: while content continues below it is solid paper (with a
## feathered fade above it) and holds the "more" chevron, so the hint never sits on live text.
## Overflowing lists get this much extra scroll room so their last row ends above the strip.
var hint_h := 34.0
var _fade: Control

func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 4)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	_fade = Control.new()
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.draw.connect(_draw_fade)
	add_child(_fade)
	resized.connect(_layout)

func _layout() -> void:
	content.position = Vector2(0, -scroll)
	content.size = Vector2(size.x - 10, content.get_combined_minimum_size().y)
	if _fade:
		_fade.position = Vector2.ZERO
		_fade.size = size
		move_child(_fade, get_child_count() - 1)
		_fade.queue_redraw()

func _draw_fade() -> void:
	var m := max_scroll()
	var w := size.x - 8.0
	var solid := fade_color
	var clear := Color(fade_color, 0.0)
	if scroll > 1.0:
		var a := clampf(scroll / 30.0, 0.0, 1.0)
		_fade.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, 22.0), Vector2(0, 22.0)]),
			PackedColorArray([Color(solid, a), Color(solid, a), clear, clear]))
	var band := _hint_band()
	if band > 0.0:
		# the reserved strip is opaque paper whenever the list overflows: rows scroll *under* the
		# page edge (at the very end only the empty padding sits there), never under the hint
		_fade.draw_rect(Rect2(0, size.y - band, w, band), solid)
	if scroll < m - 1.0:
		var b := clampf((m - scroll) / 30.0, 0.0, 1.0)
		var ys := size.y - maxf(band, 26.0)
		var y0 := ys - (fade_px - 26.0 if band <= 0.0 else 40.0)
		_fade.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, ys), Vector2(0, ys)]),
			PackedColorArray([clear, clear, Color(solid, b * 0.92), Color(solid, b * 0.92)]))
		if band <= 0.0:
			_fade.draw_rect(Rect2(0, ys, w, size.y - ys), Color(solid, b * 0.92))
		# "more below" affordance: a pencilled chevron + word, so overflow is obvious without a hover
		if band > 0.0:
			var col := Color(0.23, 0.16, 0.12, 0.7 * b)
			_fade.draw_line(Vector2(14, ys + 0.5), Vector2(w - 14, ys + 0.5), Color(0.23, 0.16, 0.12, 0.12 * b), 1.0)
			var cx := w * 0.5
			var by := ys + band * 0.5 + 4.0
			_fade.draw_polyline(PackedVector2Array([Vector2(cx - 60, by - 9), Vector2(cx - 50, by), Vector2(cx - 40, by - 9)]), col, 2.5, true)
			_fade.draw_string(Palette.font_hand, Vector2(cx - 34, by + 2), "more", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)
			_fade.draw_polyline(PackedVector2Array([Vector2(cx + 30, by - 9), Vector2(cx + 40, by), Vector2(cx + 50, by - 9)]), col, 2.5, true)

## Height of the reserved bottom strip (0 when the content fits or the hint is off).
func _hint_band() -> float:
	if not show_more_hint or content == null:
		return 0.0
	return hint_h if content.get_combined_minimum_size().y > size.y + 0.5 else 0.0

func add_row(c: Control, cb: Callable = Callable()) -> void:
	content.add_child(c)
	_ignore_mouse(c)
	if cb.is_valid():
		_rows.append([c, cb])
	_layout.call_deferred()

func add_spacer(h: float) -> void:
	var s := Control.new()
	s.custom_minimum_size = Vector2(1, h)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(s)

func clear() -> void:
	for c in content.get_children():
		c.queue_free()
	_rows.clear()
	scroll = 0.0

func _ignore_mouse(n: Node) -> void:
	if n is Control:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in n.get_children():
		_ignore_mouse(ch)

func max_scroll() -> float:
	return maxf(0.0, content.get_combined_minimum_size().y + _hint_band() - size.y)

func set_scroll(v: float) -> void:
	scroll = clampf(v, 0.0, max_scroll())
	content.position.y = -scroll
	queue_redraw()
	if _fade:
		_fade.queue_redraw()
	scrolled.emit(scroll)

## Scroll so the given row is visible.
func ensure_visible(c: Control) -> void:
	await get_tree().process_frame
	var top := c.position.y
	var bot := top + c.size.y
	if top < scroll:
		set_scroll(top - 8)
	elif bot > scroll + size.y - _hint_band():
		set_scroll(bot - size.y + _hint_band() + 8)

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_pressed = true
				_dragging = false
				_press_pos = mb.position
				_last_y = mb.position.y
				_last_t = Time.get_ticks_msec()
				_vel = 0.0
			else:
				if _pressed and not _dragging:
					_tap(mb.position)
				_pressed = false
				_dragging = false
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_scroll(scroll + 60)
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_scroll(scroll - 60)
			accept_event()
	elif ev is InputEventMouseMotion and _pressed:
		var mm := ev as InputEventMouseMotion
		if not _dragging and absf(mm.position.y - _press_pos.y) > 10.0:
			_dragging = true
			_last_y = mm.position.y
		if _dragging:
			var dy := mm.position.y - _last_y
			var now := Time.get_ticks_msec()
			var dt := maxf(1.0, float(now - _last_t)) / 1000.0
			_vel = lerpf(_vel, -dy / dt, 0.5)
			_last_y = mm.position.y
			_last_t = now
			set_scroll(scroll - dy)
		accept_event()

func _tap(p: Vector2) -> void:
	var gp := get_global_transform() * p
	for r in _rows:
		var c: Control = r[0]
		if is_instance_valid(c) and c.get_global_rect().has_point(gp):
			(r[1] as Callable).call()
			return

func _process(delta: float) -> void:
	if not _pressed and absf(_vel) > 5.0:
		set_scroll(scroll + _vel * delta)
		_vel *= pow(0.04, delta)
		if scroll <= 0.0 or scroll >= max_scroll():
			_vel = 0.0

func _draw() -> void:
	var m := max_scroll()
	if m <= 1.0:
		return
	var h := size.y * size.y / (size.y + m)
	var y := (size.y - h) * (scroll / m)
	draw_line(Vector2(size.x - 4, y + 4), Vector2(size.x - 4, y + h - 4), indicator_color, 4.0, true)
