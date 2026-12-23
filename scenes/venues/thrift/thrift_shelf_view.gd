extends Control
## P6 thrift: the housewares gondola, up close. Three bays you swipe between (or tap the big arrows), two
## steel shelves per bay, about a dozen pieces per bay: today's real stock (Ike's colour-dot stickers) mixed
## in with junk — worn-out catalogue pieces and procedural filler with white cents dots. No filler sprite
## repeats inside a bay. Some junk is parked in front of the stock; tap it to shove it aside.
## A trained eye (keen_eye) sees a warm rim-light and the odd sparkle on pieces worth a second look.

signal item_tapped(entry: Dictionary, node: Control)

const Junk := preload("res://scenes/venues/thrift/thrift_junk.gd")
const TData := preload("res://scenes/venues/thrift/thrift_data.gd")
const ItemNode := preload("res://scenes/venues/thrift/p6_item.gd")
const Sticker := preload("res://scenes/venues/thrift/p6_sticker.gd")
const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")

const SURF := [352.0, 588.0]
const X0 := 104.0
const X1 := 1176.0
## One bay per screen: at least the 1280 a bay is built for, wider on a wide screen.
var bay_w := 1280.0
const N_BAYS := 3
const SLOTS := 6
const BAY_NAMES := ["HOUSEWARES", "KITCHEN & CHINA", "SMALLS & WHATNOT"]
const JUNK_PRICES := [25, 50, 50, 75, 100, 100, 200, 300]
const JUNK_QUIPS := {
	"mug": "Just a mug. Coffee ring inside.", "vase": "Glued twice. Gift-shop vase.", "plates": "Dinner plates. Chipped set, no mark.",
	"candle": "Half a candle. Smells like dust.", "vhs": "Workout tapes. Nobody's buying these.", "flowerpot": "Plastic pot, plastic flowers.",
	"glass": "Pressed glass from a gas-station promo.", "lamp": "A lamp with no shade. Cord's frayed.", "books": "Paperbacks, water-swollen.",
}
## Worn-out catalogue pieces Ike prices as junk. Same art style as the real stock, so you have to look.
const FILLER_IDS := {
	"paperback_bundle": "Swollen paperbacks, pages glued by damp.",
	"souvenir_mug": "A souvenir mug with a crack you can see light through.",
	"paint_by_number": "Paint-by-number, half the numbers still showing.",
	"ceramic_poodle": "A poodle with its nose glued back on. Badly.",
	"milking_stool": "Wobbly stool, one leg is a newer dowel.",
	"enamel_coffee_pot": "Enamel pot rusted through at the seam.",
	"box_camera": "Back's missing, lens is cracked.",
	"rotary_phone": "Dial's jammed and the cord's been cut.",
}

var entries: Array = []
var deal: Dictionary = {}
var keen := false
var nodes: Dictionary = {}       # key -> item node
var bays: Array = []             # Bay nodes
var bay := 0
var _strip: Control
var _seed := 0
var _day := 0
## rw5: a picked-over floor: the back of the shelves is half empty (dust rings where things stood)
var sparse := false
var _arrows: Array = []
var _quip := {}
var _qt := 0.0
var _qo: Control
# swipe
var _down := false
var _swiping := false
var _dp := Vector2.ZERO
var _strip_x0 := 0.0
var _last := Vector2.ZERO
var _vel := 0.0

func setup(list: Array, d: Dictionary, day: int) -> void:
	entries = list
	deal = d
	_day = day
	_seed = day * 31 + 7
	keen = GameState.has_perk("keen_eye")

static func _h(s: String) -> int:
	return absi(hash(s))

## Which bay / position a stock entry lives in: stable for the day even after other pieces are bought.
func _slot_of(e: Dictionary) -> Vector2i:
	var k := str(e.key)
	var idx := int(k.get_slice("_", k.get_slice_count("_") - 1)) if k.get_slice_count("_") > 1 else _h(k) % 9
	return Vector2i((idx + _day) % N_BAYS, idx / N_BAYS)

func _ready() -> void:
	ScreenFit.centre(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_strip = Control.new()
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_strip)
	# a fixed shuffle of the filler catalogue for the day, dealt 3/3/2 to the bays (stable when stock sells)
	var used_ids: Array = []
	for e in entries:
		used_ids.append(str(e.inst.id))
	var fill_pool: Array = FILLER_IDS.keys()
	var prng := RandomNumberGenerator.new()
	prng.seed = _seed * 13 + 5
	_shuffle(fill_pool, prng)
	var per_bay: Array = [[], [], []]
	for e in entries:
		var s := _slot_of(e)
		per_bay[s.x].append([s.y, e])
	for b in N_BAYS:
		var by := Bay.new()
		by.view = self
		by.idx = b
		by.size = ScreenFit.BASE
		_strip.add_child(by)
		bays.append(by)
		var fills: Array = []
		for i in range(b * 3, mini(b * 3 + 3, fill_pool.size())):
			var fid: String = fill_pool[i]
			if not used_ids.has(fid) and not ItemDB.get_def(fid).is_empty():
				fills.append(fid)
		_build_bay(by, per_bay[b], fills)
	_qo = Control.new()
	_qo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_qo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_qo.z_index = 5
	_qo.draw.connect(_draw_quip)
	add_child(_qo)
	for side in [-1, 1]:
		var a := BayArrow.new()
		a.dir = side
		a.pressed_cb = func(): go_bay(bay + side)
		add_child(a)
		_arrows.append(a)
	_refresh_arrows()
	_fit_bays()
	get_viewport().size_changed.connect(_fit_bays)

## The bays stand a screen apart and the arrows sit at its edges, whatever its width.
func _fit_bays() -> void:
	var w := ScreenFit.whole(self)
	bay_w = maxf(ScreenFit.BASE.x, w.size.x)
	for b in bays.size():
		bays[b].position.x = b * bay_w
	_strip.size = Vector2(bay_w * N_BAYS, ScreenFit.BASE.y)
	_strip.position.x = -bay * bay_w
	_arrows[0].position = Vector2(w.position.x + 6, 300)
	_arrows[1].position = Vector2(w.end.x - 86, 300)

## Taps and swipes land anywhere on the shop wall, also beside and below the shelves.
func _has_point(p: Vector2) -> bool:
	return ScreenFit.whole(self).has_point(p)

func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

func _build_bay(by: Control, stock: Array, fills: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed * 101 + by.idx * 977
	# 12 positions (2 shelves x 6 slots), a fixed shuffle per bay: stock rank r always takes perm[r]
	var perm: Array = []
	for i in SLOTS * 2:
		perm.append(i)
	_shuffle(perm, rng)
	var xs: Array = []
	for i in SLOTS * 2:
		var j := i % SLOTS
		xs.append(X0 + (j + 0.5) * (X1 - X0) / SLOTS + rng.randf_range(-20, 20))
	var taken := {}
	var stock_pos: Array = []
	for pair in stock:
		var r0 := mini(int(pair[0]), perm.size() - 1)
		var pos: int = perm[r0]
		# (rw5 round 2: two donations can share a rank over a long weekend: the later one moves along)
		var tries := 0
		while taken.has(pos) and tries < perm.size():
			r0 = (r0 + 1) % perm.size()
			pos = perm[r0]
			tries += 1
		taken[pos] = true
		stock_pos.append([pos, pair[1]])
	# reserve the stock positions even for pieces already bought (an empty gap where it stood)
	for r in 3:
		taken[perm[r]] = true
	var free: Array = []
	for i in SLOTS * 2:
		if not taken.has(i):
			free.append(i)
	_shuffle(free, rng)
	if sparse:
		# the pickers have been through: most of the spots stand empty, a clean ring in the dust, and
		# even the junk's thinned out (rw5 round 2: no worn-out catalogue filler, two bits of junk at most)
		var keep_n := mini(2, free.size())
		while free.size() > keep_n:
			var gp: int = free.pop_back()
			by.gaps.append({"sh": gp / SLOTS, "x": xs[gp] + rng.randf_range(-10, 10), "w": rng.randf_range(44, 70)})
		fills = []
	var kinds: Array = Junk.SHELF_KINDS.duplicate()
	_shuffle(kinds, rng)
	# catalogue filler first (worn-out pieces), then procedural junk; no kind twice in a bay
	for id in fills:
		if free.is_empty():
			break
		var pos: int = free.pop_back()
		_add_filler_item(by, id, Vector2(xs[pos], SURF[pos / SLOTS]), rng)
	while not free.is_empty() and kinds.size() > 2:
		var pos: int = free.pop_back()
		var k: String = kinds.pop_back()
		var sc := rng.randf_range(1.6, 1.85)
		if k in ["vase", "lamp", "candle"]:
			sc = rng.randf_range(1.45, 1.6)
		by.fillers.append({"sh": pos / SLOTS, "x": xs[pos] + rng.randf_range(-14, 14), "kind": k,
			"col": Color(Junk.JUNK_COLORS[rng.randi() % Junk.JUNK_COLORS.size()]), "s": sc,
			"cents": JUNK_PRICES[rng.randi() % JUNK_PRICES.size()], "wob": -1.0})
	# real stock
	for sp in stock_pos:
		var irng := RandomNumberGenerator.new()
		irng.seed = _seed + _h(str(sp[1].key))
		_add_item(by, sp[1], Vector2(xs[sp[0]], SURF[sp[0] / SLOTS]), irng)
	# front clutter parked in front of some of the stock (kinds not used at the back of this bay)
	var n_front := 0
	for sp in stock_pos:
		if kinds.is_empty() or n_front >= (1 if sparse else 2):
			break
		if rng.randf() < 0.7:
			var k: String = kinds.pop_back()
			by.front.append({"sh": sp[0] / SLOTS, "x": clampf(xs[sp[0]] + rng.randf_range(-40, 40), X0 + 60, X1 - 60), "kind": k,
				"col": Color(Junk.JUNK_COLORS[rng.randi() % Junk.JUNK_COLORS.size()]), "s": rng.randf_range(1.4, 1.55), "off": 0.0,
				"dir": 1.0 if rng.randf() < 0.5 else -1.0, "cents": JUNK_PRICES[rng.randi() % JUNK_PRICES.size()]})
			n_front += 1
	var fl := FrontLayer.new()
	fl.view = self
	fl.by = by
	by.front_layer = fl
	by.add_child(fl)

func _add_filler_item(by: Control, id: String, base: Vector2, rng: RandomNumberGenerator) -> void:
	var inst := ItemDB.make_instance(id, "thrift", rng, -0.5)
	inst["condition"] = rng.randi_range(8, 22)
	inst["dirt"] = rng.randi_range(60, 90)
	var px: float = Kit.fit_px(id, 165.0, 170.0)
	var n = ItemNode.new()
	n.tilt = rng.randf_range(-0.12, 0.12)
	n.setup(inst, px, false)
	n.place(base)
	n.swipe_to = self
	var cents: int = JUNK_PRICES[rng.randi() % JUNK_PRICES.size()]
	n.tapped.connect(func(node): _say_quip(by.position + _strip.position + node.position + Vector2(node.px * 0.5, node.px * 0.1), str(FILLER_IDS[id])))
	by.add_child(n)
	var dot := JunkDot.new()
	dot.cents = cents
	var vr: Rect2 = n.visible_rect()
	dot.position = Vector2(vr.get_center().x + rng.randf_range(-20, 20), vr.end.y - rng.randf_range(30, 52))
	n.add_child(dot)

func _add_item(by: Control, e: Dictionary, base: Vector2, rng: RandomNumberGenerator) -> void:
	var big := str(ItemDB.get_def(str(e.inst.id)).get("size", "m")) != "s"
	var px: float = Kit.fit_px(str(e.inst.id), 200.0 if big else 176.0, 208.0 if big else 184.0)
	var n = ItemNode.new()
	n.tilt = rng.randf_range(-0.07, 0.07)
	n.setup(e.inst, px, keen and bool(e.get("lure", false)))
	n.key = str(e.key)
	n.place(base)
	n.swipe_to = self
	n.tapped.connect(func(node): item_tapped.emit(e, node))
	by.add_child(n)
	nodes[e.key] = n
	if bool(e.get("hidden_tag", false)):
		return
	var st = Sticker.new()
	var sale := 0
	if TData.effective_price(e, deal) < int(e.price):
		sale = TData.effective_price(e, deal)
	st.setup(int(e.price), TData.TAG_COLORS[e.color], sale)
	var vr: Rect2 = n.visible_rect()
	# wherever the volunteer's thumb landed: low on the piece, to one side
	var side := rng.randf()
	st.position = Vector2(lerpf(vr.position.x - 14, vr.end.x - 62, side), vr.end.y - rng.randf_range(62, 84))
	n.add_child(st)

# ------------------------------------------------------------------------------------------ bays
func go_bay(i: int, instant := false) -> void:
	i = clampi(i, 0, N_BAYS - 1)
	var changed := i != bay
	bay = i
	var tx := -bay * bay_w
	if instant:
		_strip.position.x = tx
	else:
		var tw := create_tween()
		tw.tween_property(_strip, "position:x", tx, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if changed:
			PSfx.play("whoosh", 1.35, -14.0)
	_quip = {}
	if _qo:
		_qo.queue_redraw()
	_refresh_arrows()

func bay_of(key: String) -> int:
	for e in entries:
		if str(e.key) == key:
			return _slot_of(e).x
	return 0

## Scroll so this entry's bay is showing.
func show_entry(key: String, instant := true) -> void:
	go_bay(bay_of(key), instant)

func _refresh_arrows() -> void:
	if _arrows.size() == 2:
		_arrows[0].visible = bay > 0
		_arrows[1].visible = bay < N_BAYS - 1
		for a in _arrows:
			a.queue_redraw()

func swipe_begin(gp: Vector2) -> void:
	_swiping = true
	_dp = gp
	_last = gp
	_vel = 0.0
	_strip_x0 = _strip.position.x

func swipe_move(gp: Vector2) -> void:
	var dx := gp.x - _dp.x
	var x := _strip_x0 + dx
	var lo := -(N_BAYS - 1) * bay_w
	if x > 0.0:
		x *= 0.35
	elif x < lo:
		x = lo + (x - lo) * 0.35
	_vel = lerpf(_vel, gp.x - _last.x, 0.5)
	_last = gp
	_strip.position.x = x

func swipe_end(gp: Vector2) -> void:
	_swiping = false
	var dx := gp.x - _dp.x
	var target := bay
	if dx < -140.0 or _vel < -14.0:
		target = bay + 1
	elif dx > 140.0 or _vel > 14.0:
		target = bay - 1
	go_bay(target)

func remove_entry(key: String) -> void:
	if nodes.has(key):
		var n: Control = nodes[key]
		nodes.erase(key)
		var tw := n.create_tween().set_parallel(true)
		tw.tween_property(n, "modulate:a", 0.0, 0.25)
		tw.tween_property(n, "position:y", n.position.y - 30, 0.25)
		tw.chain().tween_callback(n.queue_free)

func node_center(key: String) -> Vector2:
	if nodes.has(key):
		var n: Control = nodes[key]
		return n.get_parent().position + _strip.position + n.position + n.size * 0.5
	return Vector2(640, 360)

## Screen point of a procedural junk piece in the current bay (for pokes / tests).
func junk_point(i := 0) -> Vector2:
	var by: Bay = bays[bay]
	if by.fillers.is_empty():
		return Vector2(640, 300)
	var f: Dictionary = by.fillers[i % by.fillers.size()]
	return Vector2(f.x, SURF[f.sh] - 40.0 * f.s)

## {bay, i} of a piece of front clutter that sits over a real item, or {}.
func front_over_item() -> Dictionary:
	for b in N_BAYS:
		var by: Bay = bays[b]
		for i in by.front.size():
			var r: Rect2 = by.front_rect(i)
			for k in nodes:
				var n: Control = nodes[k]
				if n.get_parent() == by and Rect2(n.position + n.visible_rect().position, n.visible_rect().size).intersects(r):
					return {"bay": b, "i": i}
	return {}

func reset_front() -> void:
	for by in bays:
		for f in by.front:
			f.off = 0.0
		by.front_layer.queue_redraw()

# ------------------------------------------------------------------------------------------ input
func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_down = true
			_swiping = false
			_dp = ev.global_position
		elif _down:
			_down = false
			if _swiping:
				swipe_end(ev.global_position)
			else:
				_poke(ev.position)
		accept_event()
	elif ev is InputEventMouseMotion and _down:
		if not _swiping and ev.global_position.distance_to(_dp) > 18.0:
			swipe_begin(_dp)
		if _swiping:
			swipe_move(ev.global_position)

## Poking at the junk: it wobbles, Ike's white dot is checked, and a quick note says why it's not worth it.
func _poke(p: Vector2) -> void:
	var by: Bay = bays[bay]
	var best := -1
	var bd := 1e9
	for i in by.fillers.size():
		var f: Dictionary = by.fillers[i]
		var c := Vector2(f.x, SURF[f.sh] - 50.0 * f.s)
		var d := c.distance_to(p)
		if d < 80.0 and d < bd:
			bd = d
			best = i
	if best < 0:
		return
	var f: Dictionary = by.fillers[best]
	if not PatinaSettings.less_motion:
		f.wob = 0.0
	_say_quip(Vector2(f.x, SURF[f.sh] - 110.0 * f.s), str(JUNK_QUIPS.get(f.kind, "Junk.")))

func _say_quip(at: Vector2, text: String) -> void:
	_quip = {"at": at, "text": text}
	_qt = 0.0
	PSfx.play("click", 0.8, -8.0)

func _process(delta: float) -> void:
	for by in bays:
		var dirty := false
		for f in by.fillers:
			if f.wob >= 0.0:
				f.wob += delta
				if f.wob > 0.9:
					f.wob = -1.0
				dirty = true
		if dirty:
			by.queue_redraw()
	if not _quip.is_empty():
		_qt += delta
		if _qt > 2.6:
			_quip = {}
		_qo.queue_redraw()

func _draw_quip() -> void:
	if _quip.is_empty():
		return
	var a := clampf(_qt * 6.0, 0, 1) * (1.0 - clampf((_qt - 2.2) / 0.4, 0, 1))
	var t: String = _quip.text
	var fs := 24
	var w := Palette.font_hand.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 32
	var at: Vector2 = _quip.at - Vector2(0, 10.0 * _qt)
	var r := Rect2(at - Vector2(w * 0.5, 24), Vector2(w, 46))
	r.position.x = clampf(r.position.x, 100, 1180 - w)
	r.position.y = maxf(r.position.y, 150)
	Palette.draw_paper(_qo, r, 17, Palette.PAPER_LIGHT, {"amp": 2.0, "alpha": 0.97 * a, "shadow": 1.0})
	_qo.draw_string(Palette.font_hand, r.position + Vector2(16, 32), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Palette.INK, a))

func _draw() -> void:
	# pegboard back wall (doesn't scroll)
	var w := ScreenFit.whole(self)
	draw_rect(w, Color("#d9a877"))
	for y in range(100 - 26 * ceili((w.position.y * -1.0) / 26.0), 640, 26):
		for x in range(10 - 26 * ceili((w.position.x * -1.0) / 26.0), int(w.end.x), 26):
			draw_circle(Vector2(x + (13 if posmod(floori(y / 26.0), 2) else 0), y), 3.2, Color("#9c6a42", 0.55))
	for i in 8:
		draw_rect(Rect2(w.position.x, w.position.y + 88 + i * 10, w.size.x, 10), Color(1, 0.95, 0.8, 0.08 - i * 0.01))
	draw_rect(Rect2(w.position.x, 640, w.size.x, w.end.y - 640), Color("#b9c4ae"))
	for i in range(floori(w.position.x / 128.0), ceili(w.end.x / 128.0) + 1):
		var x := i * 128.0 + (0.0 if posmod(i, 2) else 64.0)
		draw_rect(Rect2(x - 64, 640, 64, w.end.y - 640), Color("#9fb09a", 0.6))
	draw_rect(Rect2(w.position.x, 636, w.size.x, 8), Color("#7a6a55"))


class Bay extends Control:
	## One bay of the gondola: uprights, a header sign with bay pips, two shelves and the junk drawn on them.
	var view: Control
	var idx := 0
	var fillers: Array = []      # {sh, x, kind, col, s, cents, wob}
	var gaps: Array = []         # rw5 picked over: {sh, x, w} dust rings where something stood
	var front: Array = []        # {sh, x, kind, col, s, off, dir, cents}
	var front_layer: Control
	const Jk := preload("res://scenes/venues/thrift/thrift_junk.gd")
	const St := preload("res://scenes/venues/thrift/p6_sticker.gd")

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func front_rect(i: int) -> Rect2:
		var f: Dictionary = front[i]
		var s: float = f.s
		var h := 104.0 if f.kind in ["vase", "lamp", "candle"] else 76.0
		return Rect2(Vector2(f.x + f.off - 46.0 * s, view.SURF[f.sh] - h * s), Vector2(92.0 * s, h * s + 8))

	func nudge_front(i: int) -> void:
		var f: Dictionary = front[i]
		var target: float = 0.0 if absf(f.off) > 1.0 else f.dir * 140.0
		if f.x + target > view.X1 - 50 or f.x + target < view.X0 + 50:
			target = -target
		var tw := create_tween()
		tw.tween_method(func(v): f.off = v; front_layer.queue_redraw(), f.off, target, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		PSfx.play("click", 0.7 + randf() * 0.2, -8.0)

	func _draw() -> void:
		var X0: float = view.X0
		var X1: float = view.X1
		draw_rect(Rect2(X0 - 10, 110, X1 - X0 + 20, 530), Color(0.23, 0.16, 0.12, 0.12))
		for x in [X0 - 18, X1]:
			draw_rect(Rect2(x, 100, 18, 548), Palette.INK)
			draw_rect(Rect2(x + 3, 102, 12, 544), Color("#b7bcbf"))
			draw_rect(Rect2(x + 4, 102, 4, 544), Color("#dfe3e4"))
			for y in range(120, 640, 18):
				draw_rect(Rect2(x + 9, y, 3, 8), Color("#6e7478"))
		# header sign with bay pips
		var t: String = view.BAY_NAMES[idx]
		var fw := Palette.font_ui_black.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var sw := fw + 40 + 70
		var sign_r := Rect2(640 - sw * 0.5, 92, sw, 46)
		draw_rect(Rect2(sign_r.position + Vector2(4, 5), sign_r.size), Color(Palette.INK, 0.25))
		draw_rect(sign_r, Palette.INK)
		draw_rect(sign_r.grow(-3), Color("#f4ead7"))
		draw_string(Palette.font_ui_black, Vector2(sign_r.position.x + 20, 124), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#2f6f73"))
		for p in view.N_BAYS:
			var c := Vector2(sign_r.end.x - 58 + p * 20, 115)
			if p == idx:
				draw_circle(c, 7, Color("#2f6f73"))
			else:
				draw_arc(c, 6, 0, TAU, 16, Color("#2f6f73"), 2)
		draw_rect(Rect2(sign_r.position.x + 24, 86, 40, 12), Color(1, 1, 1, 0.55))
		draw_rect(Rect2(sign_r.end.x - 64, 86, 40, 12), Color(1, 1, 1, 0.55))
		# procedural junk at the back
		for f in fillers:
			var wob := 0.0
			if f.wob >= 0.0:
				wob = sin(f.wob * 28.0) * 0.1 * exp(-f.wob * 5.0)
			draw_set_transform(Vector2(f.x, view.SURF[f.sh]), wob, Vector2.ONE)
			Jk.draw_shelf(self, f.kind, f.col, f.s)
			St.draw_junk_dot(self, Vector2(16, -30) * f.s, f.cents)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		for y in view.SURF:
			draw_rect(Rect2(X0, y - 6, X1 - X0, 8), Color("#d6dadb"))
			draw_rect(Rect2(X0, y + 2, X1 - X0, 24), Palette.INK)
			draw_rect(Rect2(X0 + 2, y + 4, X1 - X0 - 4, 20), Color("#c3c8ca"))
			draw_rect(Rect2(X0 + 2, y + 4, X1 - X0 - 4, 5), Color("#e8ebec"))
			draw_rect(Rect2(X0, y + 26, X1 - X0, 10), Color(Palette.INK, 0.18))
			for i in 6:
				draw_rect(Rect2(X0 + 70 + i * 180.0, y + 10, 50, 11), Color(1, 1, 1, 0.5))
		# rw5: empty spots on a picked-over shelf: a clean ring in the dust where something stood
		for g in gaps:
			var gy: float = view.SURF[g.sh] - 2.0
			draw_set_transform(Vector2(g.x, gy), 0.0, Vector2(1.0, 0.16))
			draw_arc(Vector2.ZERO, g.w * 0.5, 0, TAU, 32, Color(0.42, 0.33, 0.25, 0.55), 10.0, true)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


class FrontLayer extends Control:
	## Junk parked at the front of a bay's shelves, drawn over the stock. Only its own shapes take taps;
	## a tap slides the piece aside so you can see (and reach) what's behind it.
	var view: Control
	var by: Control
	const Jk := preload("res://scenes/venues/thrift/thrift_junk.gd")
	const St := preload("res://scenes/venues/thrift/p6_sticker.gd")

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _has_point(p: Vector2) -> bool:
		for i in by.front.size():
			if by.front_rect(i).has_point(p):
				return true
		return false

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			for i in range(by.front.size() - 1, -1, -1):
				if by.front_rect(i).has_point(ev.position):
					by.nudge_front(i)
					accept_event()
					return

	func _draw() -> void:
		for f in by.front:
			draw_set_transform(Vector2(f.x + f.off, view.SURF[f.sh] + 6), 0.0, Vector2.ONE)
			Jk.draw_shelf(self, f.kind, f.col, f.s)
			St.draw_junk_dot(self, Vector2(-14, -26) * f.s, f.cents)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


class JunkDot extends Control:
	var cents := 50
	const St := preload("res://scenes/venues/thrift/p6_sticker.gd")
	func _init() -> void:
		size = Vector2(52, 52)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		St.draw_junk_dot(self, Vector2(26, 26), cents)


class BayArrow extends Control:
	## Big chevron disc at the screen edge: next / previous bay. 80x120 tap target.
	var dir := 1
	var pressed_cb: Callable
	var _p := 0.0
	func _init() -> void:
		size = Vector2(80, 120)
		mouse_filter = Control.MOUSE_FILTER_STOP
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			PSfx.play("click", 1.1, -6.0)
			pressed_cb.call()
	func _process(delta: float) -> void:
		_p = PatinaSettings.loop_time(_p + delta)
		queue_redraw()
	func _draw() -> void:
		var nudge := sin(_p * 3.0) * 3.0 * dir
		var c := Vector2(40 + nudge, 60)
		draw_circle(c + Vector2(2, 4), 34, Color(Palette.INK, 0.3))
		draw_circle(c, 34, Palette.INK)
		draw_circle(c, 31, Color("#2f6f73"))
		draw_arc(c, 26, PI * 1.1, PI * 1.6, 10, Color(1, 1, 1, 0.3), 3)
		var d := float(dir)
		draw_polyline(PackedVector2Array([c + Vector2(-8 * d, -14), c + Vector2(8 * d, 0), c + Vector2(-8 * d, 14)]), Palette.PAPER, 7, true)
