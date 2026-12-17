extends CanvasLayer
## Night transition (P8): the mall at night fades in over the hub, stars twinkle, the window lights go
## out one by one, and the night's paperwork (rent receipt or an unpaid notice) slides up.
##   var n := NightLayer.new(); n.day_ending = GameState.day; PModal.root_add(n); await n.shown
##   GameState.end_day(); await n.show_events(GameState.pending_events); ... n.dismiss()

signal shown

var day_ending := 1
var _root: Control
var _bg: TextureRect
var _fx: Control
var _slip_c: Control
var _t := 0.0
var _stars: Array = []
var _caption := ""
var _caption_a := 0.0
var _slip: Dictionary = {}
var _slip_t := 0.0
var _stamp_t := 0.0

func _init() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.modulate.a = 0.0
	add_child(_root)
	var base := ColorRect.new()
	base.color = Palette.NIGHT
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(base)
	_bg = TextureRect.new()
	if ResourceLoader.exists("res://art/backgrounds/night_street.svg"):
		_bg.texture = load("res://art/backgrounds/night_street.svg")
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_root.add_child(_bg)
	_fx = Control.new()
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	_root.add_child(_fx)
	_slip_c = Control.new()
	_slip_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slip_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slip_c.draw.connect(_draw_slip)
	_slip_c.modulate.a = 0.0
	_root.add_child(_slip_c)
	var rng := RandomNumberGenerator.new()
	rng.seed = day_ending * 13 + 5
	for i in 46:
		_stars.append({"p": Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 230)), "r": rng.randf_range(0.8, 2.2), "ph": rng.randf() * TAU, "sp": rng.randf_range(1.0, 3.0)})
	_caption = "Day %d ends. The Magpie's Nest goes quiet." % day_ending
	PSfx.play("chime", 0.6, -10.0)
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(x): _caption_a = x, 0.0, 1.0, 0.6)
	tw.tween_interval(0.5)
	tw.tween_callback(func(): shown.emit())

func _process(d: float) -> void:
	_t += d
	_fx.queue_redraw()
	if not _slip.is_empty():
		_slip_c.modulate.a = clampf(_slip_t * 2.5, 0.0, 1.0)
		_slip_c.queue_redraw()

## Shows a receipt for the night's rent, if any. Await it.
func show_events(events: Array) -> void:
	var debt := 0
	for e in events:
		if str(e.get("type", "")) == "debt_paid":
			debt = int(e.get("amount", 0))
	for e in events:
		match str(e.get("type", "")):
			"rent_paid":
				_slip = {"title": "RENT RECEIPT", "lines": ["Week %d  ·  The Magpie's Nest" % int(e.week), "Booth 14 & 14½", "Received with thanks, D.K." if debt <= 0 else "+ %s to Benny (teapot loan)" % Palette.money_str(debt)], "amount": Palette.money_str(int(e.amount)), "stamp": "PAID", "col": Palette.MONEY}
			"rent_missed":
				var part := int(e.get("paid", 0))
				var l2 := "Amount due, unpaid." if part <= 0 else "Paid %s of %s." % [Palette.money_str(part), Palette.money_str(int(e.amount))]
				_slip = {"title": "RENT NOTICE", "lines": ["Week %d  ·  The Magpie's Nest" % int(e.week), l2, "Owed: %s in 3 days. — D.K." % Palette.money_str(int(e.get("owed", e.amount)))], "amount": Palette.money_str(int(e.get("owed", e.amount))), "stamp": "SHORT" if part > 0 else "UNPAID", "col": Palette.DANGER}
			"dot_loan":
				var part2 := int(e.get("paid", 0))
				var l3 := "Till short, rent unpaid." if part2 <= 0 else "Till paid %s." % Palette.money_str(part2)
				_slip = {"title": "RENT NOTICE", "lines": ["Week %d  ·  The Magpie's Nest" % int(e.week), l3, "The rest's on me. Later. — D.K."], "amount": Palette.money_str(int(e.amount)), "stamp": "LOAN", "col": Palette.PLUM}
			"game_over":
				_slip = {"title": "FINAL NOTICE", "lines": ["Arrears outstanding", "Lease terminated.", "I'm sorry, kiddo. — D.K."], "amount": Palette.money_str(int(e.get("owed", 0))), "stamp": "CLOSED", "col": Palette.DANGER}
			_:
				continue
		PSfx.play("page", 0.9, -4.0)
		var tw := create_tween()
		tw.tween_method(func(x): _slip_t = x, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		await tw.finished
		await get_tree().create_timer(0.3).timeout
		PSfx.play("pop", 0.7, -2.0)
		var tw2 := create_tween()
		tw2.tween_method(func(x): _stamp_t = x, 0.0, 1.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await tw2.finished
		await get_tree().create_timer(1.3).timeout
		break

func dismiss() -> void:
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.25)
	await tw.finished
	queue_free()

func _draw_fx() -> void:
	# deepen the night a little more as it goes
	_fx.draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.07, 0.14, clampf(_t * 0.08, 0.0, 0.25)))
	for s in _stars:
		var a := 0.45 + 0.45 * sin(_t * s.sp + s.ph)
		_fx.draw_circle(s.p, s.r, Color(1, 0.97, 0.85, a))
		if s.r > 1.9:
			_fx.draw_line(s.p - Vector2(5, 0), s.p + Vector2(5, 0), Color(1, 0.97, 0.85, a * 0.5), 1.0)
			_fx.draw_line(s.p - Vector2(0, 5), s.p + Vector2(0, 5), Color(1, 0.97, 0.85, a * 0.5), 1.0)
	# a soft ground shadow: keeps the street's foreground clutter quiet behind the paperwork
	var sh := Color(0.04, 0.05, 0.1, 0.0)
	var sh2 := Color(0.04, 0.05, 0.1, 0.9)
	_fx.draw_polygon(PackedVector2Array([Vector2(0, 590), Vector2(1280, 590), Vector2(1280, 720), Vector2(0, 720)]), PackedColorArray([sh, sh, sh2, sh2]))
	# the planter corner (bottom right) sinks into shadow
	_fx.draw_polygon(PackedVector2Array([Vector2(840, 610), Vector2(1280, 610), Vector2(1280, 720), Vector2(840, 720)]), PackedColorArray([sh, Color(sh2, 0.5), Color(sh2, 0.85), sh]))
	# fireflies by the planter
	for i in 7:
		var p := Vector2(160 + i * 140 + sin(_t * 0.7 + i) * 30, 560 + cos(_t * 0.9 + i * 1.7) * 26)
		var a := 0.3 + 0.3 * sin(_t * 2.2 + i * 2.0)
		Palette.draw_glow(_fx, p, 10, Color(1, 0.9, 0.5, a))
	# caption
	if _caption_a > 0.0:
		var f: Font = Palette.font_title_italic
		var fs := 34
		var w := f.get_string_size(_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var c := Vector2(640, 80)
		_fx.draw_rect(Rect2(c.x - w * 0.5 - 30, c.y - 38, w + 60, 58), Color(0.05, 0.06, 0.1, 0.45 * _caption_a))
		_fx.draw_string(f, Vector2(c.x - w * 0.5, c.y + 2), _caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.95, 0.85, _caption_a))

## The night's paperwork: rises a short way while it fades in, so it is never seen cut off at the edge.
func _draw_slip() -> void:
	if not _slip.is_empty():
		var y := lerpf(380, 300, _slip_t)
		var r := Rect2(640 - 180, y, 360, 300)
		_slip_c.draw_set_transform(r.get_center(), -0.04, Vector2.ONE)
		var lr := Rect2(-r.size * 0.5, r.size)
		Palette.draw_paper(_slip_c, lr, 51, Color("#f6eedb"), {"amp": 3.0, "shadow": 2.0})
		var f2: Font = Palette.font_ui_black
		var tw := f2.get_string_size(_slip.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		_slip_c.draw_string(f2, Vector2(-tw * 0.5, lr.position.y + 44), _slip.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Palette.INK)
		_slip_c.draw_line(Vector2(lr.position.x + 24, lr.position.y + 58), Vector2(lr.end.x - 24, lr.position.y + 58), Color(Palette.INK, 0.4), 1.5)
		var yy := lr.position.y + 92
		for ln in _slip.lines:
			_slip_c.draw_string(Palette.font_hand, Vector2(lr.position.x + 28, yy), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Palette.INK_SOFT)
			yy += 30
		var am: String = _slip.amount
		var aw := Palette.font_hand.get_string_size(am, HORIZONTAL_ALIGNMENT_LEFT, -1, 52).x
		_slip_c.draw_string(Palette.font_hand, Vector2(-aw * 0.5, lr.end.y - 40), am, HORIZONTAL_ALIGNMENT_LEFT, -1, 52, Palette.INK)
		if _stamp_t > 0.0:
			var sc := lerpf(2.2, 1.0, _stamp_t)
			_slip_c.draw_set_transform(r.get_center() + Vector2(70, 40), -0.32, Vector2(sc, sc))
			var st: String = _slip.stamp
			var sw := f2.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
			var col: Color = _slip.col
			col.a = 0.85 * clampf(_stamp_t * 1.5, 0, 1)
			_slip_c.draw_rect(Rect2(-sw * 0.5 - 14, -36, sw + 28, 52), col, false, 5.0)
			_slip_c.draw_string(f2, Vector2(-sw * 0.5, 4), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, col)
		_slip_c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
