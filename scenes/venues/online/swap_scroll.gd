extends Control
## P6 Swapline: touch scroll area for the phone screens. Drag to scroll (with a little fling); a tap that
## doesn't move is routed to the topmost registered hit area (add_hit(control, callable)).
## Put content inside `content` (its children should ignore the mouse).

var content: Control
var content_h := 0.0
var scroll := 0.0
var _down := false
var _moved := 0.0
var _vel := 0.0
var _hits: Array = []

func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	content = Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)

func add_hit(c: Control, cb: Callable) -> void:
	_hits.append([c, cb])

func clear() -> void:
	for c in content.get_children():
		c.queue_free()
	_hits.clear()
	scroll = 0.0
	content.position.y = 0.0

func max_scroll() -> float:
	return maxf(0.0, content_h - size.y)

func scroll_to_end() -> void:
	scroll = max_scroll()
	content.position.y = -scroll

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = true
			_moved = 0.0
			_vel = 0.0
		else:
			_down = false
			if _moved < 12.0:
				_tap(e.global_position)
	elif e is InputEventMouseButton and e.pressed and (e.button_index == MOUSE_BUTTON_WHEEL_DOWN or e.button_index == MOUSE_BUTTON_WHEEL_UP):
		scroll = clampf(scroll + (60.0 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -60.0), 0.0, max_scroll())
		content.position.y = -scroll
	elif e is InputEventMouseMotion and _down:
		var dy: float = e.relative.y
		_moved += absf(dy) + absf(e.relative.x)
		scroll = clampf(scroll - dy, -30.0, max_scroll() + 30.0)
		_vel = -dy / maxf(get_process_delta_time(), 0.008)
		content.position.y = -scroll

func _tap(gp: Vector2) -> void:
	for i in range(_hits.size() - 1, -1, -1):
		var h: Array = _hits[i]
		var c: Control = h[0]
		if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(gp):
			PSfx.play("click", 1.3, -8.0)
			(h[1] as Callable).call()
			return

func _process(delta: float) -> void:
	if _down:
		return
	if scroll < 0.0 or scroll > max_scroll():
		scroll = lerpf(scroll, clampf(scroll, 0.0, max_scroll()), minf(1.0, delta * 12.0))
		content.position.y = -scroll
	elif absf(_vel) > 10.0:
		scroll = clampf(scroll + _vel * delta, 0.0, max_scroll())
		_vel *= pow(0.05, delta)
		content.position.y = -scroll
