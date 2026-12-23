extends CanvasLayer
## P6: "Wait a second..." — the thrill of spotting a sleeper, anchored on the piece itself.
## The shop dims to a spotlight, the camera pushes in: the piece lifts off the shelf and swells to centre stage
## on a burst of rays, two heartbeats thump (with a short phone buzz on handhelds), then the value flashes:
## the thrift sticker gets scribbled out and a handwritten "price guide" figure slams in beside it.
## Tap to skip. Frees itself and emits `done`.
##   var th = Thrill.play(get_tree(), rect_on_screen, inst, sticker_price); await th.done

signal done()

var at := Vector2(640, 360)
var from_rect := Rect2()
var inst: Dictionary = {}
var price := 0
var _t := 0.0
var _c: Control
var _o: Control
var _art: TextureRect
var _sparks: Array = []
var _finished := false
var _guide := Vector2i.ZERO
const DUR := 2.6

static func play(tree: SceneTree, rect: Rect2, item: Dictionary = {}, sticker := 0):
	var s = load("res://scenes/venues/thrift/p6_thrill.gd").new()
	s.from_rect = rect
	s.at = rect.get_center()
	s.inst = item
	s.price = sticker
	tree.root.add_child(s)
	return s

func _ready() -> void:
	layer = 69
	_c = Control.new()
	_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_STOP
	_c.draw.connect(_draw_fx)
	_c.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and _t > 0.5:
			_t = maxf(_t, DUR - 0.3))
	add_child(_c)
	if not inst.is_empty():
		_art = TextureRect.new()
		_art.texture = ItemDB.thumb(str(inst.id), 256)
		_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ItemDB.apply_look(_art, inst)
		add_child(_art)
		_guide = ItemDB.guide_range(str(inst.id))
	_o = Control.new()
	_o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_o.draw.connect(_draw_over)
	add_child(_o)
	for i in 30:
		var a := randf() * TAU
		_sparks.append({"a": a, "v": randf_range(240, 560), "r": randf_range(6, 15)})
	PatinaSettings.vibrate(60)
	PSfx.play("pop", 0.55, -2.0)
	await get_tree().create_timer(0.26).timeout
	PSfx.play("pop", 0.5, -5.0)
	PatinaSettings.vibrate(40)
	await get_tree().create_timer(0.3).timeout
	PSfx.play("chime", 1.25, -4.0)
	await get_tree().create_timer(0.55).timeout
	PSfx.play("coin", 0.9, -6.0)

## Centre stage, a little above the middle of the screen.
func _middle() -> Vector2:
	return _c.size * 0.5 - Vector2(0, 30)

func _push() -> float:
	# 0 -> 1 camera push-in over 0.15 .. 0.75 s, held, released at the end
	var k := clampf((_t - 0.12) / 0.6, 0.0, 1.0)
	k = 1.0 - pow(1.0 - k, 3.0)
	var out := clampf((_t - (DUR - 0.35)) / 0.35, 0.0, 1.0)
	return k * (1.0 - out)

## Where the piece is on its way up to you. With Less motion it's there from the start and only fades.
func _zoom() -> float:
	return 1.0 if PatinaSettings.less_motion else _push()

func _process(delta: float) -> void:
	_t += delta
	var k := _zoom()
	if _art:
		var src := from_rect if from_rect.size.x > 4 else Rect2(at - Vector2(80, 80), Vector2(160, 160))
		var side := maxf(src.size.x, src.size.y)
		var big := 360.0
		var s := lerpf(side, big, k)
		var c := src.get_center().lerp(_middle(), k)
		c.y += -10.0 * sin(PatinaSettings.loop_time(_t) * 2.2) * k
		_art.size = Vector2(s, s)
		_art.position = c - _art.size * 0.5
		_art.modulate.a = clampf(_t * 8.0, 0.0, 1.0) * (1.0 - clampf((_t - (DUR - 0.25)) / 0.25, 0.0, 1.0))
	_c.queue_redraw()
	_o.queue_redraw()
	if _t > DUR and not _finished:
		_finished = true
		done.emit()
		queue_free()

func _draw_fx() -> void:
	var k := _push()
	var W := _c.size.x
	var H := _c.size.y
	var centre := at.lerp(_middle(), _zoom())
	# the shop dims to a spotlight on the piece
	_c.draw_rect(Rect2(0, 0, W, H), Color(0.08, 0.05, 0.03, 0.62 * k))
	Palette.draw_glow(_c, centre, 330.0 * maxf(k, 0.2), Color(1.0, 0.86, 0.5, 0.35 * k + 0.1))
	# heartbeat edge pulse (two beats)
	var beat := 0.0 if PatinaSettings.less_motion else maxf(exp(-pow((_t - 0.05) * 9.0, 2.0)), 0.8 * exp(-pow((_t - 0.33) * 9.0, 2.0)))
	var edge := Color(1.0, 0.72, 0.3, 0.42 * beat)
	for i in 10:
		var d := float(i) * 10.0
		var col := Color(edge, edge.a * (1.0 - float(i) / 10.0) * 0.5)
		_c.draw_rect(Rect2(0, d, W, 10), col)
		_c.draw_rect(Rect2(0, H - d - 10, W, 10), col)
		_c.draw_rect(Rect2(d, 0, 10, H), col)
		_c.draw_rect(Rect2(W - d - 10, 0, 10, H), col)
	# rays behind the piece
	var ray_a := clampf(_t * 4.0, 0.0, 1.0) * 0.34 * maxf(k, 0.3)
	for i in 16:
		var a := float(i) / 16.0 * TAU + PatinaSettings.loop_time(_t) * 0.35
		var p1 := centre + Vector2(cos(a - 0.06), sin(a - 0.06)) * 640.0
		var p2 := centre + Vector2(cos(a + 0.06), sin(a + 0.06)) * 640.0
		_c.draw_polygon(PackedVector2Array([centre, p1, p2]), PackedColorArray([Color(1, 0.9, 0.6, ray_a), Color(1, 0.9, 0.6, 0), Color(1, 0.9, 0.6, 0)]))
	# sparks fly off the piece
	for s in ([] if PatinaSettings.less_motion else _sparks):
		var kk := 1.0 - exp(-_t * 3.0)
		var p: Vector2 = centre + Vector2(cos(s.a), sin(s.a)) * s.v * kk + Vector2(0, 50.0 * _t * _t)
		var r: float = s.r * (1.0 - clampf(_t / DUR, 0, 1))
		_twinkle(p, r, Color(1.0, 0.93, 0.62, 1.0 - clampf((_t - 1.6) / 1.0, 0, 1)))

func _draw_over() -> void:
	var k := _push()
	var centre := at.lerp(_middle(), _zoom())
	# value flash: sticker price scribbled out, guide figure slammed in (handwritten)
	var va := clampf((_t - 0.95) * 5.0, 0.0, 1.0) * k
	if va > 0.0 and price > 0:
		var base := _middle() + Vector2(0, 230)
		var pt := "$%d" % price
		var f := Palette.font_hand
		var w1 := f.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
		Palette.draw_paper(_o, Rect2(base + Vector2(-300, -64), Vector2(600, 112)), 21, Palette.PAPER_LIGHT, {"amp": 3.0, "alpha": 0.96 * va, "shadow": 1.4})
		_o.draw_string(Palette.font_ui_black, base + Vector2(-276, -26), "YOU PAID", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(Palette.INK, 0.6 * va))
		_o.draw_string(f, base + Vector2(-276, 30), pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color(Palette.INK, va))
		var sk := clampf((_t - 1.15) * 6.0, 0.0, 1.0)
		if sk > 0.0:
			_o.draw_line(base + Vector2(-282, 8), base + Vector2(-282 + (w1 + 14) * sk, -4), Color("#b84a3a", va), 6.0)
		var ga := clampf((_t - 1.3) * 6.0, 0.0, 1.0) * va
		if ga > 0.0:
			var guide := "$%d+" % maxi(_guide.x, price * 4) if _guide.x > 0 else "$$$"
			var sc := 1.0 + 0.6 * exp(-(_t - 1.3) * 10.0)
			_o.draw_string(Palette.font_ui_black, base + Vector2(-60, -26), "PRICE GUIDE SAYS", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(Palette.MONEY, ga))
			_o.draw_set_transform(base + Vector2(-60, 34), -0.06, Vector2(sc, sc))
			_o.draw_string(f, Vector2(2, 3), guide, HORIZONTAL_ALIGNMENT_LEFT, -1, 76, Color(0, 0, 0, 0.25 * ga))
			_o.draw_string(f, Vector2.ZERO, guide, HORIZONTAL_ALIGNMENT_LEFT, -1, 76, Color(Palette.MONEY.darkened(0.1), ga))
			_o.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# handwritten "!?" next to the piece
	var ex_a := clampf(_t * 6.0, 0.0, 1.0) * (1.0 - clampf((_t - (DUR - 0.3)) / 0.3, 0, 1))
	var sc2 := 1.0 + 0.4 * exp(-_t * 8.0)
	_o.draw_set_transform(centre + Vector2(150, -150) * maxf(k, 0.5), -0.15, Vector2(sc2, sc2))
	_o.draw_string(Palette.font_hand, Vector2(-24, 30), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 110, Color(Palette.ROSE.darkened(0.1), ex_a))
	_o.draw_string(Palette.font_hand, Vector2(8, 30), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 84, Color(Palette.BRASS_DARK, ex_a * 0.9))
	_o.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _twinkle(c: Vector2, r: float, col: Color) -> void:
	if r <= 0.5:
		return
	var w := r * 0.2
	_c.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(w, -w), c + Vector2(r, 0), c + Vector2(w, w),
		c + Vector2(0, r), c + Vector2(-w, w), c + Vector2(-r, 0), c + Vector2(-w, -w)]), col)
