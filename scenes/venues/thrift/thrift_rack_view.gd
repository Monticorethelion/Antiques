extends Control
## P6 thrift: the clothes rack. A chrome rail packed with hangers; drag sideways to flick through them.
## Hangers fan open around the middle of the screen (the one in front of you is fully visible) and bunch
## up at the ends, like pushing coats along a real rail. Most of it is just old clothes; a few hangers
## carry real stock with a price sticker. Tap the one in front to look closer; tap another to slide to it.

signal item_tapped(entry: Dictionary, node: Control)

const TData := preload("res://scenes/venues/thrift/thrift_data.gd")
const ItemNode := preload("res://scenes/venues/thrift/p6_item.gd")
const Sticker := preload("res://scenes/venues/thrift/p6_sticker.gd")

const RAIL_Y := 168.0
const GAP := 92.0
const CX := 640.0

var entries: Array = []
var deal: Dictionary = {}
var keen := false
var hangers: Array = []          # [{node, u, real:bool, entry, desc}]
var offset := 0.0                # content position under the screen centre
var _vel := 0.0
var _dragging := false
var _moved := 0.0
var _target := -1.0
var _seed := 0
var _caption: Label
var _caption_sub: Label
var _focus: Dictionary = {}
var _card: Control
var _side := 0.0                 # screen left and right of the 1280 the rack is built for

const GARMENTS := ["shirt", "dress", "coat", "sweater", "blouse", "cardigan", "shirt", "coat"]
const FABRIC := ["#c46a5a", "#2f6f73", "#d9b24a", "#6b4a6e", "#8fa58a", "#e6d5b5", "#4f6b8a", "#b85c38", "#9c8f82", "#e99ab0", "#3f5a78", "#7a8a3a"]
const PATTERNS := ["plain", "plain", "stripes", "dots", "plaid", "plain"]
const DESC := {
	"shirt": ["Short-sleeve shirt, a little shiny at the elbows", "Bowling shirt, someone else's name on the pocket", "Work shirt, size XL, pressed within an inch of its life"],
	"dress": ["Polyester sundress. It crackles.", "Bridesmaid dress, worn exactly once", "Shift dress with a mystery stain"],
	"coat": ["Car coat, missing two buttons", "Rain mac that smells of mothballs", "Puffer vest, very 1994"],
	"sweater": ["Hand-knit sweater, one sleeve longer", "Holiday sweater with a reindeer. He looks tired.", "Acrylic turtleneck, static guaranteed"],
	"blouse": ["Pussy-bow blouse, office-party vintage", "Peasant blouse, faint lipstick on the collar"],
	"cardigan": ["Mustard cardigan, pilled but loved", "Grandpa cardigan, leather buttons"],
}

func setup(list: Array, d: Dictionary, day: int) -> void:
	entries = list
	deal = d
	_seed = day * 17 + 3
	keen = GameState.has_perk("keen_eye")

## Taps and swipes land anywhere on the wall, also beside and below the rack.
func _has_point(p: Vector2) -> bool:
	return ScreenFit.whole(self).has_point(p)

func _ready() -> void:
	ScreenFit.centre(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var total := 20
	var real_slots: Array = []
	var cand: Array = []
	for i in range(2, total - 1):
		cand.append(i)
	for i in cand.size():
		var j := rng.randi_range(i, cand.size() - 1)
		var tmp = cand[i]
		cand[i] = cand[j]
		cand[j] = tmp
	for i in mini(entries.size(), 4):
		real_slots.append(cand[i])
	real_slots.sort()
	var ri := 0
	for i in total:
		var h := Control.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.size = Vector2(240, 460)
		var rec := {"node": h, "u": i * GAP, "real": false, "entry": {}, "desc": ""}
		if real_slots.has(i) and ri < entries.size():
			var e: Dictionary = entries[ri]
			ri += 1
			rec.real = true
			rec.entry = e
			var it = ItemNode.new()
			var px: float = load("res://scenes/venues/thrift/p6_kit.gd").fit_px(str(e.inst.id), 200.0, 240.0)
			it.setup(e.inst, px, keen and bool(e.get("lure", false)))
			it.position = Vector2(120 - px * it.bounds.get_center().x, 62 - px * it.bounds.position.y)
			it.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(it)
			rec["item"] = it
			var st = Sticker.new()
			var sale := 0
			if TData.effective_price(e, deal) < int(e.price):
				sale = TData.effective_price(e, deal)
			st.setup(int(e.price), TData.TAG_COLORS[e.color], sale)
			st.glint = false
			st.visible = not bool(e.get("hidden_tag", false))
			st.position = Vector2(150, 56)
			h.add_child(st)
			h.draw.connect(_draw_clip_hanger.bind(h))
			rec.desc = str(e.get("clues", {}).get("label", "something")).capitalize()
		else:
			var kind: String = GARMENTS[rng.randi() % GARMENTS.size()]
			var col := Color(FABRIC[rng.randi() % FABRIC.size()])
			var pat: String = PATTERNS[rng.randi() % PATTERNS.size()]
			var lst: Array = DESC[kind]
			rec.desc = str(lst[rng.randi() % lst.size()])
			h.draw.connect(_draw_garment.bind(h, kind, col, pat, rng.randf_range(0.92, 1.08)))
		add_child(h)
		hangers.append(rec)
	offset = 3 * GAP
	_build_caption()
	_layout()

func _build_caption() -> void:
	var card := PaperPanel.new()
	card.look = "note"
	card.padding = 14
	card.position = Vector2(390, 526)
	card.custom_minimum_size = Vector2(500, 70)
	card.size = card.custom_minimum_size
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	_card = card
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	card.add_child(v)
	_caption = Palette.label("", Palette.font_hand, 26, Palette.INK)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.custom_minimum_size.x = 470
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_caption)
	_caption_sub = Palette.label("Drag to flick through the hangers", Palette.font_ui_bold, 16, Palette.INK_SOFT)
	_caption_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_caption_sub)

func max_offset() -> float:
	return (hangers.size() - 1) * GAP

## Screen x for a content coordinate: hangers fan open near the centre and bunch at the ends.
func _map(d: float) -> float:
	var a := absf(d)
	var s := signf(d)
	if a <= 70.0:
		return s * a * 2.0
	return s * (140.0 + (a - 70.0) * 0.42)

func _layout() -> void:
	var order: Array = []
	for r in hangers:
		var d: float = float(r.u) - offset
		var sx := CX + _map(d)
		var n: Control = r.node
		var near := clampf(1.0 - absf(d) / 260.0, 0.0, 1.0)
		var sc := 0.84 + 0.16 * near
		n.scale = Vector2(sc, sc)
		n.position = Vector2(sx - 120 * sc, RAIL_Y - 14)
		n.rotation = clampf(-d * 0.0006, -0.06, 0.06) + clampf(_vel * 0.00002, -0.05, 0.05)
		n.modulate = Color(1, 1, 1).darkened(0.32 * (1.0 - near))
		n.visible = sx > -200 - _side and sx < 1480 + _side
		order.append([absf(d), n])
	order.sort_custom(func(a, b): return a[0] > b[0])
	for i in order.size():
		move_child(order[i][1], i)
	# caption follows the hanger in front
	var best: Dictionary = {}
	var bd := 1e9
	for r in hangers:
		var d := absf(float(r.u) - offset)
		if d < bd:
			bd = d
			best = r
	if best != _focus and _caption:
		_focus = best
		if best.real:
			var e: Dictionary = best.entry
			_caption.text = "%s  ·  $%d" % [best.desc, TData.effective_price(e, deal)]
			_caption_sub.text = "Tap it to look closer"
			_caption_sub.add_theme_color_override("font_color", Palette.ink(Palette.TEAL))
		else:
			_caption.text = best.desc
			_caption_sub.text = "Drag to flick through the hangers"
			_caption_sub.add_theme_color_override("font_color", Palette.INK_SOFT)
	if _card:
		move_child(_card, -1)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_dragging = true
			_moved = 0.0
			_vel = 0.0
			_target = -1.0
		else:
			_dragging = false
			if _moved < 14.0:
				_tap(e.position)
	elif e is InputEventMouseMotion and _dragging:
		var dx: float = e.relative.x
		_moved += absf(dx)
		offset = clampf(offset - dx * 0.9, -40.0, max_offset() + 40.0)
		_vel = -dx * 0.9 / maxf(get_process_delta_time(), 0.008)
		_layout()

func _tap(p: Vector2) -> void:
	# topmost hanger whose garment area contains p
	for i in range(get_child_count() - 1, -1, -1):
		var n := get_child(i)
		for r in hangers:
			if r.node == n:
				var loc: Vector2 = (p - n.position) / n.scale.x
				if Rect2(30, 10, 180, 420).has_point(loc):
					var d: float = float(r.u) - offset
					if absf(d) < GAP * 0.5 and r.real:
						var it: Control = r.item
						PSfx.play("click", 1.2, -6.0)
						item_tapped.emit(r.entry, it)
					else:
						slide_to(float(r.u))
					return

func slide_to(u: float) -> void:
	_target = clampf(u, 0.0, max_offset())
	PSfx.play("page", 1.3, -10.0)

func focus_entry(key: String) -> void:
	for r in hangers:
		if r.real and str(r.entry.key) == key:
			offset = float(r.u)
			_vel = 0.0
			_target = -1.0
			_layout()

func remove_entry(key: String) -> void:
	for r in hangers:
		if r.real and str(r.entry.key) == key:
			var it: Control = r.item
			var tw := it.create_tween()
			tw.tween_property(it, "modulate:a", 0.0, 0.25)
			r.real = false
			r.desc = "An empty hanger, still swinging"
			for c in r.node.get_children():
				if c != it:
					c.queue_free()
			_focus = {}
			_layout()

func item_node(key: String) -> Control:
	for r in hangers:
		if r.real and str(r.entry.key) == key:
			return r.item
	return self

func node_center(_key: String) -> Vector2:
	return Vector2(CX, 330)

func _process(delta: float) -> void:
	if _dragging:
		return
	if _target >= 0.0:
		offset = lerpf(offset, _target, minf(1.0, delta * 9.0))
		if absf(offset - _target) < 0.5:
			offset = _target
			_target = -1.0
		_layout()
	elif absf(_vel) > 5.0:
		offset = clampf(offset + _vel * delta, 0.0, max_offset())
		_vel *= pow(0.04, delta)
		if absf(_vel) <= 5.0:
			_target = round(offset / GAP) * GAP
		_layout()
	elif fmod(absf(offset), GAP) > 0.5 and fmod(absf(offset), GAP) < GAP - 0.5:
		_target = clampf(round(offset / GAP) * GAP, 0.0, max_offset())

# ------------------------------------------------------------------------------------------ drawing
func _draw() -> void:
	# teal wall with a window glow, baseboard, checker floor: out to every edge of the screen
	var w := ScreenFit.whole(self)
	_side = -w.position.x
	draw_rect(w, Color("#8fb5ad"))
	for i in 6:
		draw_rect(Rect2(w.position.x, 88 + i * 70, w.size.x, 70), Color(1, 1, 1, 0.025 * (6 - i)))
	draw_colored_polygon(PackedVector2Array([Vector2(w.position.x, 90), Vector2(380, 90), Vector2(120, 640), Vector2(w.position.x, 640)]), Color(1, 0.93, 0.7, 0.16))
	draw_rect(Rect2(w.position.x, 596, w.size.x, w.end.y - 596), Color("#c2ccb6"))
	for i in range(floori(w.position.x / 96.0), ceili(w.end.x / 96.0) + 1):
		draw_rect(Rect2(i * 96.0 + (48.0 if posmod(i, 2) else 0.0), 596, 48, w.end.y - 596), Color("#a6b59f", 0.55))
	draw_rect(Rect2(w.position.x, 588, w.size.x, 12), Color("#6e5a44"))
	# size divider discs hung on the rail ends
	# rail + uprights
	for x in [52.0, 1228.0]:
		draw_rect(Rect2(x - 8, RAIL_Y - 6, 16, 440), Palette.INK)
		draw_rect(Rect2(x - 5, RAIL_Y - 4, 10, 436), Color("#c5cacc"))
		draw_rect(Rect2(x - 3, RAIL_Y - 4, 3, 436), Color("#eef0f1"))
		draw_rect(Rect2(x - 40, RAIL_Y + 426, 80, 10), Palette.INK)
		draw_circle(Vector2(x - 32, RAIL_Y + 444), 9, Palette.INK)
		draw_circle(Vector2(x + 32, RAIL_Y + 444), 9, Palette.INK)
	draw_rect(Rect2(40, RAIL_Y - 7, 1200, 14), Palette.INK)
	draw_rect(Rect2(42, RAIL_Y - 4, 1196, 8), Color("#c5cacc"))
	draw_rect(Rect2(42, RAIL_Y - 4, 1196, 3), Color("#f3f5f6"))
	# sign
	var r := Rect2(70, 98, 250, 44)
	draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(Palette.INK, 0.25))
	draw_rect(r, Palette.INK)
	draw_rect(r.grow(-3), Color("#f4ead7"))
	draw_string(Palette.font_ui_black, Vector2(88, 128), "CLOTHING  ·  ALL SIZES", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#c46a5a"))

func _hanger(c: Control, top: float) -> void:
	var hx := 120.0
	c.draw_arc(Vector2(hx, 8), 9, PI, TAU * 0.98, 12, Palette.INK, 5)
	c.draw_arc(Vector2(hx, 8), 9, PI, TAU * 0.98, 12, Color("#c5cacc"), 2.5)
	c.draw_line(Vector2(hx, 16), Vector2(hx, 24), Palette.INK, 4)
	var pts := PackedVector2Array([Vector2(hx, 22), Vector2(hx + 86, top), Vector2(hx - 86, top), Vector2(hx, 22)])
	c.draw_polyline(pts, Palette.INK, 7, true)
	c.draw_polyline(pts, Color("#8a5a3b"), 4, true)

func _draw_clip_hanger(c: Control) -> void:
	_hanger(c, 52)
	for x in [72.0, 168.0]:
		c.draw_rect(Rect2(x - 7, 48, 14, 22), Palette.INK)
		c.draw_rect(Rect2(x - 5, 50, 10, 18), Color("#c5cacc"))

func _draw_garment(c: Control, kind: String, col: Color, pat: String, k: float) -> void:
	var lo := col.darkened(0.2)
	var hi := col.lightened(0.18)
	var w := 150.0 * k
	var cx := 120.0
	var top := 46.0
	var length: float = {"shirt": 240.0, "dress": 360.0, "coat": 380.0, "sweater": 220.0, "blouse": 230.0, "cardigan": 250.0}.get(kind, 260.0)
	var sl := 0.0 if kind == "dress" else 1.0
	var body := PackedVector2Array([
		Vector2(cx - 22, top - 6), Vector2(cx - w * 0.5, top + 8), Vector2(cx - w * 0.5 - 30 * sl, top + 110 * sl + 20),
		Vector2(cx - w * 0.5 - 6 * sl, top + 124 * sl + 26), Vector2(cx - w * 0.5 + 10, top + 70),
		Vector2(cx - w * (0.5 if kind != "dress" else 0.62), top + length), Vector2(cx + w * (0.5 if kind != "dress" else 0.62), top + length),
		Vector2(cx + w * 0.5 - 10, top + 70), Vector2(cx + w * 0.5 + 6 * sl, top + 124 * sl + 26), Vector2(cx + w * 0.5 + 30 * sl, top + 110 * sl + 20),
		Vector2(cx + w * 0.5, top + 8), Vector2(cx + 22, top - 6)])
	# soft shadow on the wall
	var sh := body.duplicate()
	for i in sh.size():
		sh[i] += Vector2(10, 8)
	c.draw_colored_polygon(sh, Color(0.23, 0.16, 0.12, 0.18))
	c.draw_colored_polygon(body, col)
	match pat:
		"stripes":
			for y in range(int(top + 20), int(top + length), 22):
				c.draw_line(Vector2(cx - w * 0.5 + 12, y), Vector2(cx + w * 0.5 - 12, y), Color(hi, 0.8), 6)
		"dots":
			for y in range(int(top + 30), int(top + length - 10), 28):
				for x in range(int(cx - w * 0.5 + 20), int(cx + w * 0.5 - 10), 28):
					c.draw_circle(Vector2(x + (y % 56) * 0.25, y), 4, Color(Palette.PAPER, 0.75))
		"plaid":
			for y in range(int(top + 24), int(top + length), 34):
				c.draw_line(Vector2(cx - w * 0.5 + 10, y), Vector2(cx + w * 0.5 - 10, y), Color(lo, 0.8), 5)
			for x in range(int(cx - w * 0.5 + 18), int(cx + w * 0.5 - 10), 34):
				c.draw_line(Vector2(x, top + 20), Vector2(x, top + length - 4), Color(hi, 0.5), 4)
	# shading: shadowed side + highlight
	c.draw_colored_polygon(PackedVector2Array([Vector2(cx + w * 0.22, top + 60), Vector2(cx + w * 0.5 - 10, top + 70),
		Vector2(cx + w * (0.5 if kind != "dress" else 0.62), top + length), Vector2(cx + w * 0.3, top + length)]), Color(lo, 0.45))
	var cl := body.duplicate()
	cl.append(body[0])
	c.draw_polyline(cl, Palette.INK, 3.5, true)
	# details
	match kind:
		"shirt", "blouse":
			c.draw_colored_polygon(PackedVector2Array([Vector2(cx - 24, top - 4), Vector2(cx, top + 26), Vector2(cx - 8, top + 6)]), hi)
			c.draw_colored_polygon(PackedVector2Array([Vector2(cx + 24, top - 4), Vector2(cx, top + 26), Vector2(cx + 8, top + 6)]), hi)
			c.draw_line(Vector2(cx, top + 26), Vector2(cx, top + length - 6), Color(Palette.INK, 0.5), 2)
			for i in 5:
				c.draw_circle(Vector2(cx + 7, top + 44 + i * 36), 3.5, Color(Palette.PAPER, 0.9))
		"coat", "cardigan":
			c.draw_line(Vector2(cx - 22, top - 4), Vector2(cx + 4, top + 120), Palette.INK, 3)
			c.draw_line(Vector2(cx + 22, top - 4), Vector2(cx + 4, top + 120), Palette.INK, 3)
			c.draw_line(Vector2(cx + 4, top + 120), Vector2(cx + 4, top + length - 4), Color(Palette.INK, 0.6), 2.5)
			for i in 4:
				c.draw_circle(Vector2(cx - 8, top + 140 + i * 46), 5, Color("#5e3b26"))
			c.draw_rect(Rect2(cx - w * 0.5 + 14, top + length * 0.62, 36, 30), Color(lo, 0.7))
		"sweater":
			for i in 4:
				c.draw_line(Vector2(cx - w * 0.5 + 12, top + length - 6 - i * 6), Vector2(cx + w * 0.5 - 12, top + length - 6 - i * 6), Color(lo, 0.8), 2)
			c.draw_arc(Vector2(cx, top - 2), 22, 0.1, PI - 0.1, 10, Color(lo, 0.9), 6)
		"dress":
			c.draw_line(Vector2(cx - w * 0.42, top + 120), Vector2(cx + w * 0.42, top + 120), Color(lo, 0.9), 5)
	_hanger(c, top + 4)
