extends Control
## P6 thrift: the dig bin. A big plywood crate seen from above, heaped with clutter (tangled cables,
## yarn, paperbacks, socks, a 1000-piece puzzle...). Today's bin stock is buried underneath. Drag junk
## out of the crate (or flick it with a tap) to uncover things; once a piece is mostly clear it pops and
## becomes tappable. Rummaging takes time: every few handfuls cost five minutes.

signal item_tapped(entry: Dictionary, node: Control)
signal time_spent(minutes: int)
signal uncovered(entry: Dictionary, node: Control)

const Junk := preload("res://scenes/venues/thrift/thrift_junk.gd")
const TData := preload("res://scenes/venues/thrift/thrift_data.gd")
const ItemNode := preload("res://scenes/venues/thrift/p6_item.gd")
const Sticker := preload("res://scenes/venues/thrift/p6_sticker.gd")

const OUTER := Rect2(176, 112, 928, 520)
const IN := Rect2(252, 176, 776, 392)

var entries: Array = []
var deal: Dictionary = {}
var keen := false
var items: Array = []        # [{entry, node, open:bool}]
var junk: Array = []         # junk piece nodes still in the bin
var tossed := 0
var _seed := 0
var _heap_n := [0, 0]
var _count_l: Label

func setup(list: Array, d: Dictionary, day: int) -> void:
	entries = list
	deal = d
	_seed = day * 53 + 29
	keen = GameState.has_perk("keen_eye")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	# items, spread over a jittered grid so they don't stack on each other
	var cells: Array = []
	for gy in 2:
		for gx in 4:
			cells.append(Vector2(IN.position.x + 110 + gx * 185, IN.position.y + 120 + gy * 170))
	for i in cells.size():
		var j := rng.randi_range(i, cells.size() - 1)
		var t = cells[i]
		cells[i] = cells[j]
		cells[j] = t
	for i in entries.size():
		var e: Dictionary = entries[i]
		var n = ItemNode.new()
		n.setup(e.inst, 136.0, keen and bool(e.get("lure", false)))
		n.tilt = rng.randf_range(-0.5, 0.5)
		n.rotation = n.tilt
		var c: Vector2 = cells[i % cells.size()] + Vector2(rng.randf_range(-30, 30), rng.randf_range(-24, 24))
		n.position = c - Vector2(68, 68)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.tapped.connect(func(node): item_tapped.emit(e, node))
		var st = Sticker.new()
		var sale := 0
		if TData.effective_price(e, deal) < int(e.price):
			sale = TData.effective_price(e, deal)
		st.setup(int(e.price), TData.TAG_COLORS[e.color], sale)
		st.glint = false
		st.visible = not bool(e.get("hidden_tag", false))
		st.position = Vector2(80, 76)
		n.add_child(st)
		add_child(n)
		items.append({"entry": e, "node": n, "open": false})
	# junk: a few right on top of each item, then a general heap
	var spots: Array = []
	for it in items:
		var n: Control = it.node
		for k in 2:
			spots.append(n.position + Vector2(68, 68) + Vector2(rng.randf_range(-36, 36), rng.randf_range(-30, 30)))
	for i in 18:
		spots.append(Vector2(rng.randf_range(IN.position.x + 40, IN.end.x - 40), rng.randf_range(IN.position.y + 30, IN.end.y - 30)))
	# shuffle so item-covering junk isn't always on top
	for i in spots.size():
		var j := rng.randi_range(i, spots.size() - 1)
		var t = spots[i]
		spots[i] = spots[j]
		spots[j] = t
	for p in spots:
		var kind: String = Junk.BIN_KINDS[rng.randi() % Junk.BIN_KINDS.size()]
		var jp := JunkPiece.new()
		jp.kind = kind
		jp.col = Color(Junk.JUNK_COLORS[rng.randi() % Junk.JUNK_COLORS.size()])
		jp.seed = rng.randi()
		jp.view = self
		var sz := Junk.bin_size(kind)
		jp.size = sz + Vector2(24, 24)
		jp.pivot_offset = jp.size * 0.5
		jp.position = p - jp.size * 0.5
		jp.rotation = rng.randf_range(-0.9, 0.9)
		add_child(jp)
		junk.append(jp)
	_count_l = Palette.label("", Palette.font_hand, 24, Palette.INK)
	_count_l.position = Vector2(196, 640)
	_refresh_cover(true)

func in_rect() -> Rect2:
	return IN

func remaining_junk() -> int:
	return junk.size()

## Coverage of an item by junk above it, 0..1 (approximate, axis-aligned).
func _coverage(it: Dictionary) -> float:
	var n: Control = it.node
	var ir := Rect2(n.position + Vector2(30, 30), Vector2(76, 76))
	var area := ir.get_area()
	var cov := 0.0
	for j in junk:
		if j.get_index() < n.get_index():
			continue
		var jr := Rect2(j.position + j.size * 0.18, j.size * 0.64)
		var x := ir.intersection(jr)
		cov += x.get_area()
	return clampf(cov / area, 0.0, 1.0)

func _refresh_cover(silent := false) -> void:
	for it in items:
		if it.open or not is_instance_valid(it.node):
			continue
		if _coverage(it) < 0.3:
			it.open = true
			var n: Control = it.node
			n.mouse_filter = Control.MOUSE_FILTER_STOP
			if not silent:
				n.pop()
				PSfx.play("pop", 1.1, -6.0)
				uncovered.emit(it.entry, n)
				_sparkle(n.position + Vector2(68, 60))

func is_open(key: String) -> bool:
	for it in items:
		if str(it.entry.key) == key:
			return it.open
	return false

func node_for(key: String) -> Control:
	for it in items:
		if str(it.entry.key) == key and is_instance_valid(it.node):
			return it.node
	return null

func node_center(key: String) -> Vector2:
	var n := node_for(key)
	return n.position + Vector2(68, 68) if n else Vector2(640, 360)

func remove_entry(key: String) -> void:
	for it in items:
		if str(it.entry.key) == key and is_instance_valid(it.node):
			var n: Control = it.node
			var tw := n.create_tween().set_parallel(true)
			tw.tween_property(n, "modulate:a", 0.0, 0.25)
			tw.tween_property(n, "scale", Vector2(1.2, 1.2), 0.25)
			tw.chain().tween_callback(n.queue_free)
			items.erase(it)
			return

## Dig out everything covering one entry (used by shot scripts / tests).
func clear_over(key: String) -> void:
	var n := node_for(key)
	if n == null:
		return
	var ir := Rect2(n.position, n.size)
	for j in junk.duplicate():
		if Rect2(j.position, j.size).intersects(ir) and j.get_index() > n.get_index():
			toss(j)

func toss(j) -> void:
	if not junk.has(j):
		return
	junk.erase(j)
	j.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var side := 0 if j.position.x + j.size.x * 0.5 < 640 else 1
	var k: int = _heap_n[side]
	_heap_n[side] += 1
	var target := Vector2(30 + (k % 2) * 40 + randf_range(-8, 8), 470 - (k / 2) * 26 + randf_range(-8, 8))
	if side == 1:
		target.x = 1250 - (k % 2) * 40 + randf_range(-8, 8)
	var tw: Tween = j.create_tween().set_parallel(true)
	tw.tween_property(j, "position", target - j.size * 0.5, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(j, "scale", Vector2(0.62, 0.62), 0.35)
	tw.tween_property(j, "rotation", j.rotation + randf_range(-1.5, 1.5), 0.35)
	j.z_index = 0
	move_child(j, 0)
	PSfx.play("whoosh", 1.4 + randf() * 0.3, -14.0)
	tossed += 1
	if tossed % 6 == 0:
		time_spent.emit(5)
	_refresh_cover()

func _sparkle(p: Vector2) -> void:
	var s := Control.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.position = p
	add_child(s)
	var t := [0.0]
	s.draw.connect(func():
		for i in 8:
			var a := TAU * i / 8.0
			var r: float = 20 + t[0] * 90.0
			var sz: float = 9.0 * (1.0 - t[0])
			var c := Vector2(cos(a), sin(a)) * r
			var w := sz * 0.2
			if sz > 0.5:
				s.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -sz), c + Vector2(w, -w), c + Vector2(sz, 0), c + Vector2(w, w),
					c + Vector2(0, sz), c + Vector2(-w, w), c + Vector2(-sz, 0), c + Vector2(-w, -w)]), Color(1, 0.92, 0.6, 1.0 - t[0])))
	var tw := s.create_tween()
	tw.tween_method(func(v):
		t[0] = v
		s.queue_redraw(), 0.0, 1.0, 0.6)
	tw.tween_callback(s.queue_free)

func _draw() -> void:
	# store floor (checker, slightly from above)
	# a wider screen (1560 x 720 phones): the background runs to the right edge
	var full_w := maxf(1280.0, size.x)
	draw_rect(Rect2(0, 0, full_w, 720), Color("#c2ccb6"))
	for y in 8:
		for x in int(full_w / 96.0) + 1:
			if (x + y) % 2 == 0:
				draw_rect(Rect2(x * 96.0, 88 + y * 96.0, 96, 96), Color("#a9b8a2", 0.7))
	draw_rect(Rect2(0, 0, full_w, 720), Color(0.23, 0.16, 0.12, 0.08))
	# crate shadow
	Palette.draw_round_rect(self, Rect2(OUTER.position + Vector2(16, 20), OUTER.size), 14, Color(0.23, 0.16, 0.12, 0.35))
	# outer rim
	Palette.draw_round_rect(self, OUTER.grow(4), 14, Palette.INK)
	Palette.draw_round_rect(self, OUTER, 12, Color("#b98a5a"))
	# inner walls (perspective)
	var o := OUTER.grow(-22)
	var walls := [
		[o.position, Vector2(o.end.x, o.position.y), Vector2(IN.end.x, IN.position.y), IN.position, Color("#7a5236")],
		[Vector2(o.position.x, o.end.y), o.end, IN.end, Vector2(IN.position.x, IN.end.y), Color("#a87a50")],
		[o.position, IN.position, Vector2(IN.position.x, IN.end.y), Vector2(o.position.x, o.end.y), Color("#8e6342")],
		[Vector2(o.end.x, o.position.y), o.end, IN.end, Vector2(IN.end.x, IN.position.y), Color("#966a46")],
	]
	for w in walls:
		draw_colored_polygon(PackedVector2Array([w[0], w[1], w[2], w[3]]), w[4])
		# plank seams
		for k in range(1, 4):
			var f := k / 4.0
			draw_line(w[0].lerp(w[3], f), w[1].lerp(w[2], f), Color(0.23, 0.16, 0.12, 0.35), 2)
	draw_rect(IN, Color("#4a3322"))
	for k in range(1, 6):
		draw_line(Vector2(IN.position.x, IN.position.y + IN.size.y * k / 6.0), Vector2(IN.end.x, IN.position.y + IN.size.y * k / 6.0), Color(0, 0, 0, 0.25), 2)
	draw_rect(o, Palette.INK, false, 3)
	draw_rect(IN, Palette.INK, false, 3)
	# rim highlight + corner brackets
	draw_line(OUTER.position + Vector2(14, 4), Vector2(OUTER.end.x - 14, OUTER.position.y + 4), Color(1, 0.9, 0.7, 0.5), 3)
	for c in [OUTER.position, Vector2(OUTER.end.x, OUTER.position.y), OUTER.end, Vector2(OUTER.position.x, OUTER.end.y)]:
		var d := Vector2(signf(640 - c.x), signf(370 - c.y))
		draw_rect(Rect2(c + Vector2(minf(0, d.x * 40), minf(0, d.y * 40)), Vector2(40, 40)), Color("#6e7478"))
		draw_circle(c + d * 12, 4, Color("#c5cacc"))
	# cardboard sign on the front rim
	var sr := Rect2(1000, 96, 230, 58)
	draw_set_transform(sr.get_center(), 0.05, Vector2.ONE)
	var r := Rect2(-sr.size * 0.5, sr.size)
	draw_rect(Rect2(r.position + Vector2(4, 5), r.size), Color(Palette.INK, 0.3))
	draw_rect(r, Color("#c9a26e"))
	draw_rect(r, Palette.INK, false, 2.5)
	draw_string(Palette.font_hand, r.position + Vector2(18, 38), "DIG BIN!  dig deep", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("#3b2a20"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

# ------------------------------------------------------------------------------------------ junk
class JunkPiece extends Control:
	const JunkLib := preload("res://scenes/venues/thrift/thrift_junk.gd")
	var kind := "cable"
	var col := Color.WHITE
	var seed := 0
	var view
	var _down := false
	var _moved := 0.0
	var _lift := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _has_point(p: Vector2) -> bool:
		return Rect2(size * 0.1, size * 0.8).has_point(p)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if e.pressed:
				_down = true
				_moved = 0.0
				get_parent().move_child(self, -1)
				_lift = 1.0
				queue_redraw()
				PSfx.play("page", 0.8 + randf() * 0.3, -12.0)
			else:
				_down = false
				_lift = 0.0
				queue_redraw()
				var c := position + size * 0.5
				if _moved < 12.0 or not view.in_rect().grow(30).has_point(c):
					view.toss(self)
				else:
					view._refresh_cover()
		elif e is InputEventMouseMotion and _down:
			accept_event()
			position += e.relative
			_moved += e.relative.length()

	func _draw() -> void:
		var c := size * 0.5
		if _lift > 0.0:
			draw_set_transform(c + Vector2(10, 14), 0, Vector2.ONE)
			var sz := JunkLib.bin_size(kind)
			Palette.draw_round_rect(self, Rect2(-sz * 0.5, sz), 12, Color(0, 0, 0, 0.3))
		else:
			draw_set_transform(c + Vector2(4, 6), 0, Vector2.ONE)
			var sz := JunkLib.bin_size(kind)
			Palette.draw_round_rect(self, Rect2(-sz * 0.45, sz * 0.9), 12, Color(0, 0, 0, 0.22))
		draw_set_transform(c, 0, Vector2.ONE * (1.06 if _lift > 0.0 else 1.0))
		JunkLib.draw_bin(self, kind, col, seed)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
