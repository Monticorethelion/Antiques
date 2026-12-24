extends Control
## The booth itself (2026-12-22): the room, the mall's furniture and every piece on show at its real size, seen
## straight on like a stage, from two distances: stepped back (the whole booth; tags on furniture only) and leaned in
## (one table, shelf or stretch of wall, every tag readable). layout.gd says where things are, booth_style.gd draws
## the room; booth.gd owns what taps mean.
##   rebuild()                  read the layout again and build the nodes
##   frame                      the part of the screen the booth may use (the rest is under panels)
##   step_back() / lean(view) / lean_to_slot(slot)
##   place_at(screen, ids, skip) -> a place for a piece near a point, or {}
## All positions here are inches (up is minus y); to_screen()/to_inches() convert.

const BL := preload("res://scenes/booth/booth_logic.gd")
const LY := preload("res://scenes/booth/layout.gd")
const STY := preload("res://scenes/booth/booth_style.gd")
const SA := preload("res://scenes/booth/stock_age.gd")
const Piece := preload("res://scenes/booth/booth_piece.gd")

signal view_changed

var items := {}                 # slot -> booth_piece
var views: Array = []           # [{who, rect (inches, y up is minus), name}]
var view := -1                  # -1: stepped back
var frame := Rect2(0, 92, 1280, 620)
var show_tags := true
## Zones that would take the piece being placed: [{where, rect}] in inches; ghost: the outline where it would land.
var zones: Array = []
## The mall's pieces that the one being placed could take the place of: their ids.
var swaps: Array = []
var ghost := Rect2()
var ghost_ok := true
var highlight := -1             # a slot to ring (Find a piece, or the one selected)
var highlight_fix := ""
var focus_fade := false

var world: Node2D
var _room: Node2D
var _stuff: Node2D
var _back: Node2D
var _lamps: Node2D
var _tags: Control
var _scale := 5.0
var _off := Vector2.ZERO
var _tw: Tween
var _t := 0.0
var _tag_rects := {}            # slot -> screen rect of its tag
var _ticket_rects: Array = []   # [[rect, index in layout.sold]]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	world = Node2D.new()
	add_child(world)
	_room = Node2D.new()
	_room.draw.connect(func(): STY.draw_room(_room, LY.width()))
	world.add_child(_room)
	_back = Node2D.new()
	_back.draw.connect(func(): STY.draw_back(_back, LY.width(), _t))
	world.add_child(_back)
	_stuff = Node2D.new()
	world.add_child(_stuff)
	_lamps = Node2D.new()
	_lamps.draw.connect(func(): STY.draw_lamps(_lamps, LY.width(), _t))
	world.add_child(_lamps)
	_tags = Control.new()
	_tags.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tags.draw.connect(_draw_tags)
	add_child(_tags)

func _process(delta: float) -> void:
	_t = PatinaSettings.loop_time(_t + delta)
	if STY.get_style("lamps") != "none" and Engine.get_process_frames() % 3 == 0:
		_lamps.queue_redraw()
		_back.queue_redraw()
	if not zones.is_empty() or not swaps.is_empty() or highlight >= 0 or highlight_fix != "" or (_tw != null and _tw.is_running()):
		_tags.queue_redraw()

# ============================================================================================ building
class Fixture extends Node2D:
	var f: Dictionary
	func _draw() -> void:
		load("res://scenes/booth/booth_style.gd").draw_fixture(self, f)

class Glass extends Node2D:
	var surf: Array
	func _draw() -> void:
		load("res://scenes/booth/booth_style.gd").draw_glass(self, surf)

func rebuild() -> void:
	for c in _stuff.get_children():
		_stuff.remove_child(c)
		c.queue_free()
	items.clear()
	var d := LY.data()
	var todo: Array = []   # [order, x, node]
	for id in d.fix:
		var f: Dictionary = d.fix[id]
		var n := Fixture.new()
		n.f = f
		n.position = Vector2(float(f.x), -LY._base(str(f.on), float(f.get("y", 0.0))))
		todo.append([_order(str(f.on), false), float(f.x), n])
		_glass(todo, str(id), float(_order(str(f.on), false)))
	for s in LY.live_slots():
		var it: Dictionary = GameState.get_item(str(GameState.booth[s]))
		if it.is_empty():
			continue
		BL.auto_tag(it)
		var p := LY.pos_of(s)
		var r := LY.rect_of(p)
		var n := Piece.new()
		n.setup(s, it)
		n.position = Vector2(r.get_center().x, -r.position.y)
		items[s] = n
		var o := _piece_order(p)
		todo.append([o, r.get_center().x, n])
		if str(p.get("hold", "")) != "":
			_glass(todo, "s%d" % s, o)
	todo.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for e in todo:
		_stuff.add_child(e[2])
	_make_views()
	_fade_front(true)
	_room.queue_redraw()
	_lamps.queue_redraw()
	_back.queue_redraw()
	_tags.queue_redraw()

static func _order(on: String, _p: bool) -> float:
	return {"wall": 0.0, "floor": 10.0, "front": 20.0}.get(on, 10.0)

static func _piece_order(p: Dictionary) -> float:
	var on := str(p.on)
	if not on.contains(":"):
		return _order(on, true) + (0.0 if on != "wall" else -1.0)
	var h := LY.holder(on)
	if h.is_empty():
		return 15.0
	var base := _order(str(h.row), true) if str(h.row) != "up" else 14.0
	if str(h.sf[5]) == "under":
		return base - 0.5
	return base + (3.0 if int(p.get("d", 0)) == 1 else 2.0)

func _glass(todo: Array, who: String, order: float) -> void:
	var b := LY.body(who)
	if b.is_empty() or not (b.surf as Array).any(func(s): return str(s[5]) == "glass"):
		return
	var g := Glass.new()
	g.surf = b.surf
	g.position = Vector2(float(b.x), -float(b.base))
	todo.append([order + 4.0, float(b.x), g])

## The places worth leaning in to: each table top, each pair of shelves, each stretch of wall, left to right.
func _make_views() -> void:
	var keep: Dictionary = views[view] if view >= 0 and view < views.size() else {}
	views.clear()
	var d := LY.data()
	var whos: Array = d.fix.keys()
	for s in items:
		if str(LY.pos_of(s).get("hold", "")) != "":
			whos.append("s%d" % s)
	for who in whos:
		var b := LY.body(str(who))
		if b.is_empty() or (b.surf as Array).is_empty():
			continue
		var lv: Array = []
		for k in (b.surf as Array).size():
			lv.append(k)
		lv.sort_custom(func(x, y): return float(b.surf[x][0]) > float(b.surf[y][0]))
		var group: Array = []
		var top := 0.0
		for k in lv:
			var sf: Array = b.surf[k]
			var y0 := float(b.base) + float(sf[1])
			var y1 := y0 + _room_over(str(who), k, sf)
			if group.is_empty():
				top = y1
			elif top - y0 > 40.0:
				_add_view(b, group)
				group = []
				top = y1
			group.append([k, y0, y1])
		if not group.is_empty():
			_add_view(b, group)
	# the wall: what hangs, gathered into stretches of about five feet
	var hung: Array = []
	for s in items:
		if str(LY.pos_of(s).on) == "wall":
			hung.append(LY.rect_of_slot(s))
	hung.sort_custom(func(a, c): return a.position.x < c.position.x)
	var cur := Rect2()
	for r in hung:
		if cur.size != Vector2.ZERO and maxf(cur.end.x, r.end.x) - cur.position.x > 62.0:
			_wall_view(cur)
			cur = Rect2()
		cur = r if cur.size == Vector2.ZERO else cur.merge(r)
	if cur.size != Vector2.ZERO:
		_wall_view(cur)
	views.sort_custom(func(a, c): return a.rect.get_center().x < c.rect.get_center().x if absf(a.rect.get_center().x - c.rect.get_center().x) > 8.0 else a.rect.position.y < c.rect.position.y)
	view = -1 if keep.is_empty() else _same_view(keep)

func _room_over(who: String, k: int, sf: Array) -> float:
	var tall := 0.0
	for s in items:
		var p := LY.pos_of(s)
		if str(p.on) == "%s:%d" % [who, k]:
			tall = maxf(tall, float(p.h))
	return clampf(tall + 2.0, 9.0, float(sf[4]) if float(sf[4]) > 0.0 else 40.0)

func _add_view(b: Dictionary, group: Array) -> void:
	var lo := 1e9
	var hi := -1e9
	var x0 := 1e9
	var x1 := -1e9
	var lv: Array = []
	for g in group:
		lo = minf(lo, g[1])
		hi = maxf(hi, g[2])
		var sf: Array = b.surf[g[0]]
		x0 = minf(x0, float(b.x) + float(sf[2]))
		x1 = maxf(x1, float(b.x) + float(sf[3]))
		lv.append(g[0])
	views.append({"who": str(b.who), "levels": lv, "rect": Rect2(x0 - 2.0, -hi - 1.0, x1 - x0 + 4.0, hi - lo + 5.0)})

func _wall_view(r: Rect2) -> void:
	views.append({"who": "wall", "levels": [], "rect": Rect2(r.position.x - 3.0, -r.end.y - 3.0, r.size.x + 6.0, r.size.y + 8.0)})

func _same_view(v: Dictionary) -> int:
	var best := -1
	var bd := 40.0
	for i in views.size():
		if str(views[i].who) != str(v.who):
			continue
		var dd: float = views[i].rect.get_center().distance_to(v.rect.get_center())
		if dd < bd:
			bd = dd
			best = i
	return best

func view_of_slot(slot: int) -> int:
	var p := LY.pos_of(slot)
	if p.is_empty():
		return -1
	var on := str(p.on)
	var r := LY.rect_of(p)
	var c := Vector2(r.get_center().x, -r.get_center().y)
	for i in views.size():
		var v: Dictionary = views[i]
		if on == "wall":
			if str(v.who) == "wall" and (v.rect as Rect2).has_point(c):
				return i
		elif on.contains(":") and str(v.who) == on.substr(0, on.find(":")) and (v.levels as Array).has(int(on.substr(on.find(":") + 1))):
			return i
	return -1

# ============================================================================================ camera
func to_screen(p: Vector2) -> Vector2:
	return _off + p * _scale

func to_inches(p: Vector2) -> Vector2:
	return (p - _off) / _scale

func rect_on_screen(r: Rect2) -> Rect2:
	return Rect2(to_screen(r.position), r.size * _scale)

func slot_screen_rect(s: int) -> Rect2:
	var r := LY.rect_of_slot(s)
	return rect_on_screen(Rect2(r.position.x, -r.end.y, r.size.x, r.size.y))

## Where the camera goes for a view: [scale, offset].
func _cam(i: int) -> Array:
	var r := Rect2(-STY.SIDE - 2.0, -STY.WALL_H - 1.0, LY.width() + 2.0 * STY.SIDE + 4.0, STY.WALL_H + 19.0)
	if i >= 0 and i < views.size():
		r = views[i].rect
	var s := minf(frame.size.x / r.size.x, frame.size.y / r.size.y)
	if i >= 0:
		s = clampf(s, 6.0, 30.0)
	return [s, frame.get_center() - r.get_center() * s]

func aim(instant := false) -> void:
	var c := _cam(view)
	if _tw:
		_tw.kill()
	if instant or PatinaSettings.less_motion or not is_inside_tree():
		_set_cam(1.0, float(c[0]), c[1], float(c[0]), c[1])
		return
	_tw = create_tween()
	_tw.tween_method(_set_cam.bind(_scale, _off, float(c[0]), c[1]), 0.0, 1.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

func _set_cam(k: float, s0: float, o0: Vector2, s1: float, o1: Vector2) -> void:
	# (scale eases by ratio so a long lean doesn't rush at the end)
	_scale = s0 * pow(s1 / s0, k)
	var u := k if absf(s1 - s0) < 0.01 else (1.0 / _scale - 1.0 / s0) / (1.0 / s1 - 1.0 / s0)
	var c0 := (frame.get_center() - o0) / s0
	var c1 := (frame.get_center() - o1) / s1
	_off = frame.get_center() - c0.lerp(c1, clampf(u, 0.0, 1.0)) * _scale
	world.scale = Vector2(_scale, _scale)
	world.position = _off
	_tags.queue_redraw()

func step_back(instant := false) -> void:
	view = -1
	_fade_front()
	aim(instant)
	view_changed.emit()

func lean(i: int, instant := false) -> void:
	if i < 0 or i >= views.size():
		return
	view = i
	_fade_front()
	aim(instant)
	view_changed.emit()

func next_view(by: int) -> void:
	if views.is_empty():
		return
	lean(posmod(view + by, views.size()))

## Low pieces standing in front fade while you're leaning in to something behind them.
func _fade_front(instant := false) -> void:
	for s in items:
		var p := LY.pos_of(s)
		var on := str(p.get("on", ""))
		var h := LY.holder(on) if on.contains(":") else {}
		var front := on == "front" or (not h.is_empty() and str(h.row) == "front")
		var a := 1.0
		if front and view >= 0 and str(views[view].who) != "s%d" % s and (h.is_empty() or str(views[view].who) != str(h.who)):
			var r := Rect2(items[s].position.x - items[s].w * 0.5, items[s].position.y - items[s].h, items[s].w, items[s].h)
			if r.intersects(views[view].rect):
				a = 0.25
		if instant:
			items[s].modulate.a = a
		elif absf(items[s].modulate.a - a) > 0.01 and not items[s].dim:
			create_tween().tween_property(items[s], "modulate:a", a, 0.25)

# ============================================================================================ what's under a finger
## The slot under a point, or -1. Small things count for at least a finger's width while leaned in.
func slot_at(p: Vector2) -> int:
	for s in _tag_rects:
		if (_tag_rects[s] as Rect2).grow(6).has_point(p) and items.has(s):
			return s
	var best := -1
	var bs := 1e18
	for s in items:
		if view >= 0 and not in_view(s):
			continue
		var r := slot_screen_rect(s)
		var m := 76.0 if view >= 0 else 0.0
		var g := r.grow_individual(maxf(0.0, (m - r.size.x) * 0.5), maxf(0.0, (m - r.size.y) * 0.5), maxf(0.0, (m - r.size.x) * 0.5), maxf(0.0, (m - r.size.y) * 0.5))
		if not g.has_point(p):
			continue
		# the smallest thing there wins, but one you're squarely on beats one you're only near
		var sc := r.get_area() + (0.0 if r.has_point(p) else 20000.0)
		if view >= 0 and views[view].who == "s%d" % s:
			sc += 1e9
		if sc < bs:
			bs = sc
			best = s
	return best

## One of the mall's pieces under a point: its id, or "".
func fixture_at(p: Vector2) -> String:
	var q := to_inches(p)
	var best := ""
	var ba := 1e18
	for id in LY.data().fix:
		var f: Dictionary = LY.data().fix[id]
		var base := LY._base(str(f.on), float(f.get("y", 0.0)))
		var r := Rect2(float(f.x) - float(f.w) * 0.5, -base - float(f.h), float(f.w), float(f.h))
		if str(f.on) == "wall":
			r = r.grow(5.0)
		if r.has_point(q) and r.get_area() < ba:
			best = str(id)
			ba = r.get_area()
	return best

func in_view(s: int) -> bool:
	return view < 0 or view_of_slot(s) == view

## Where a step-back tap leads: the view that holds the point (or the nearest one on that piece of furniture).
func view_at(p: Vector2) -> int:
	var q := to_inches(p)
	var s := slot_at(p)
	if s >= 0:
		var v := view_of_slot(s)
		if v >= 0:
			return v
	var best := -1
	var bd := 1e9
	for i in views.size():
		var r: Rect2 = views[i].rect
		var dd := 0.0 if r.has_point(q) else r.get_center().distance_to(q)
		if str(views[i].who) == "wall":
			dd += 4.0
		if (r.grow(4.0).has_point(q)) and dd < bd:
			bd = dd
			best = i
	if best < 0:
		# a table's legs count as the table
		var fid := fixture_at(p)
		for i in views.size():
			if fid != "" and str(views[i].who) == fid:
				return i
	return best

func ticket_at(p: Vector2) -> int:
	for t in _ticket_rects:
		if (t[0] as Rect2).grow(10).has_point(p):
			return int(t[1])
	return -1

# ============================================================================================ placing
## Every place that would take this piece, for the green areas: [{where, rect}] in inches.
func find_zones(ids: Array, skip: Array = []) -> Array:
	var out: Array = []
	var sc := LY.scene(skip)
	var W := LY.width()
	var sz := LY.dims(ids)
	for b in sc.bodies:
		if skip.has(int(str(b.who).substr(1))) and str(b.who).begins_with("s"):
			continue
		for k in (b.surf as Array).size():
			var sf: Array = b.surf[k]
			var key := "%s:%d" % [str(b.who), k]
			if LY.snap(sc, ids, key, float(b.x)).is_empty():
				continue
			var hh := float(sf[4]) if float(sf[4]) > 0.0 else maxf(12.0, minf(sz.y + 2.0, 24.0))
			out.append({"where": key, "rect": Rect2(float(b.x) + float(sf[2]), -float(b.base) - float(sf[1]) - hh, float(sf[3]) - float(sf[2]), hh)})
	if view < 0 or str(views[view].who) == "wall":
		if not LY.snap(sc, ids, "wall", W * 0.5).is_empty():
			out.append({"where": "wall", "rect": Rect2(2.0, -LY.CEIL, W - 4.0, LY.CEIL - 16.0)})
	if view < 0:
		var c := W * 0.5
		if not LY.snap(sc, ids, "floor", c).is_empty():
			out.append({"where": "floor", "rect": Rect2(2.0, -minf(sz.y + 1.0, 20.0), W - 4.0, minf(sz.y + 1.0, 20.0) + 1.5)})
		if not LY.snap(sc, ids, "front", c).is_empty():
			out.append({"where": "front", "rect": Rect2(2.0, 2.0, W - 4.0, LY.DROP + 3.0)})
	return out

## The place nearest a point on the screen that takes this piece: {} if there's nothing near enough.
func place_at(p: Vector2, ids: Array, skip: Array = [], zs: Array = []) -> Dictionary:
	if zs.is_empty():
		zs = find_zones(ids, skip)
	var q := to_inches(p)
	var best := {}
	var bs := 1e9
	for z in zs:
		var r: Rect2 = z.rect
		var dx := maxf(0.0, maxf(r.position.x - q.x, q.x - r.end.x))
		var dy := maxf(0.0, maxf(r.position.y - q.y, q.y - r.end.y))
		var d := dx + dy + (0.0 if str(z.where).contains(":") else (0.6 if str(z.where) != "wall" else 1.2))
		if d < bs:
			bs = d
			best = z
	if best.is_empty() or bs > 30.0:
		return {}
	return LY.snap(LY.scene(skip), ids, str(best.where), q.x, -q.y)

func ghost_for(pl: Dictionary, ids: Array) -> Rect2:
	if not pl.has("on"):
		return Rect2()
	var sz := LY.dims(ids)
	var q := pl.duplicate()
	q["w"] = sz.x
	q["h"] = sz.y
	var r := LY.rect_of(q)
	return Rect2(r.position.x, -r.end.y, r.size.x, r.size.y)

# ============================================================================================ tags and marks
func redraw_tags() -> void:
	_tags.queue_redraw()

func _is_furniture(s: int) -> bool:
	var p := LY.pos_of(s)
	return ["floor", "front"].has(str(p.get("on", "")))

func _draw_tags() -> void:
	_tag_rects.clear()
	_ticket_rects.clear()
	var c := _tags
	for z in zones:
		var r := rect_on_screen(z.rect)
		if view >= 0 and not Rect2(Vector2.ZERO, size).intersects(r):
			continue
		var a := 0.26 + 0.08 * sin(_t * 4.0)
		var col := Color("#8fd08a")
		Palette.draw_round_rect(c, r, 10, Color(col, a * (0.5 if str(z.where) == "wall" else 1.0)), Color(Palette.PAPER_LIGHT, 0.75), 2.5)
	for fid in swaps:
		var sr := _fixture_rect(str(fid))
		if sr.has_area():
			Palette.draw_round_rect(c, sr, 10, Color("#8fd08a", 0.2 + 0.08 * sin(_t * 4.0)), Color(Palette.PAPER_LIGHT, 0.75), 2.5)
	if ghost.size.x > 0.0:
		var g := rect_on_screen(ghost).grow(3)
		var gc := Palette.MONEY.lightened(0.25) if ghost_ok else Palette.DANGER
		Palette.draw_round_rect(c, g, 8, Color(gc, 0.3), gc, 4.0)
	if highlight_fix != "":
		var fr := _fixture_rect(highlight_fix)
		if fr.has_area():
			Palette.draw_round_rect(c, fr, 10, Color(0, 0, 0, 0), Color(Palette.GLOW, 0.75 + 0.25 * sin(_t * 5.0)), 5.0)
	if highlight >= 0 and items.has(highlight):
		var hr := slot_screen_rect(highlight)
		var rad := maxf(34.0, hr.size.length() * 0.5 + 8.0)
		if rad > 170.0:
			Palette.draw_round_rect(c, hr.grow(8), 12, Color(0, 0, 0, 0), Color(Palette.GLOW, 0.8 + 0.2 * sin(_t * 5.0)), 6.0)
		else:
			c.draw_arc(hr.get_center(), rad + 3.0 * sin(_t * 5.0), 0, TAU, 56, Color(Palette.INK, 0.35), 9.0, true)
			c.draw_arc(hr.get_center(), rad + 3.0 * sin(_t * 5.0), 0, TAU, 56, Palette.GLOW, 6.0, true)
	if not show_tags:
		return
	_draw_tickets(c)
	var taken: Array = _ticket_rects.map(func(t): return t[0])
	var order: Array = items.keys()
	order.sort_custom(func(a, b): return items[a].position.x < items[b].position.x)
	if view >= 0 and _tw != null and _tw.is_running() and _scale < float(_cam(view)[0]) * 0.8:
		return   # (small tags wait till you're close enough to read them)
	for s in order:
		if view < 0:
			if _is_furniture(s):
				_big_tag(c, s, taken)
		elif in_view(s) and str(views[view].who) != "s%d" % s:
			_small_tag(c, s, taken)

## One of the mall's pieces on the screen, with a little room round it.
func _fixture_rect(fid: String) -> Rect2:
	var b := LY.body(fid)
	if b.is_empty():
		return Rect2()
	return rect_on_screen(Rect2(float(b.x) - float(b.w) * 0.5, -float(b.base) - float(b.h), float(b.w), float(b.h))).grow(6)

func _tag_paper(c: Control, r: Rect2, col: Color) -> void:
	var own := STY.DC.entry("tags", STY.get_style("tags"))
	if not own.is_empty():
		STY.DA.tag(c, str(own.how), own.colors, r, col == STALE_PAPER)
		return
	var cut := minf(10.0, r.size.y * 0.3)
	var pts := PackedVector2Array([r.position + Vector2(cut, 0), Vector2(r.end.x - cut, r.position.y), Vector2(r.end.x, r.position.y + cut), r.end, Vector2(r.position.x, r.end.y), r.position + Vector2(0, cut)])
	var sh := PackedVector2Array()
	for q in pts:
		sh.append(q + Vector2(2, 3))
	c.draw_colored_polygon(sh, Color(Palette.INK, 0.3))
	c.draw_colored_polygon(pts, col)
	pts.append(pts[0])
	c.draw_polyline(pts, Palette.INK, 2.0, true)

const STALE_PAPER := Color("#d8cdb8")

## The ink for a price on the tags you use: light on dark ones.
func _tag_ink(sold: bool) -> Color:
	var own := STY.DC.entry("tags", STY.get_style("tags"))
	if not own.is_empty() and str(own.how) in ["slate", "star", "moon"]:
		return Color("#ffb9a8") if sold and str(own.how) != "star" else Color(str(own.colors[1]))
	return Palette.DANGER if sold else Palette.INK

func _price_col(s: int) -> Color:
	return STALE_PAPER if items[s].age_state == "stale" else Palette.PAPER_LIGHT

func _is_display_only(s: int) -> bool:
	return bool(items[s].inst.get("display_only", false))

func _big_tag(c: Control, s: int, taken: Array) -> void:
	var r := slot_screen_rect(s)
	var t := "Display" if _is_display_only(s) else Palette.money_str(BL.ask_of(items[s].inst))
	if items[s].sold:
		t = "SOLD"
	var f: Font = Palette.font_hand
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 22.0
	var cy := r.position.y + r.size.y * 0.52
	var tr := Rect2(r.get_center().x - w * 0.5, cy, w, 36.0)
	for q in taken:
		if tr.intersects(q):
			tr.position.y = (q as Rect2).end.y + 4.0
	c.draw_line(Vector2(tr.get_center().x, tr.position.y - 14.0), tr.position + Vector2(w * 0.5, 4), Color("#7a5a44"), 2.0, true)
	_tag_paper(c, tr, _price_col(s))
	c.draw_string(f, tr.position + Vector2(0, 28), t, HORIZONTAL_ALIGNMENT_CENTER, w, 27, _tag_ink(items[s].sold))
	taken.append(tr)
	_tag_rects[s] = tr

func _small_tag(c: Control, s: int, taken: Array) -> void:
	var it: Node2D = items[s]
	var r := slot_screen_rect(s)
	r.position.y += it.art.position.y * _scale
	var f: Font = Palette.font_hand
	var only := _is_display_only(s)
	var t := "SOLD" if it.sold else ("Display" if only else Palette.money_str(BL.ask_of(it.inst)))
	var w := maxf(54.0, f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 18.0)
	var margin := ""
	var paid := BL.paid_of(it.inst)
	if paid > 0 and not only and not it.sold:
		var d := BL.ask_of(it.inst) - paid
		margin = ("+" if d >= 0 else "-") + Palette.money_str(absi(d))
	var foot: float = r.end.y - it.art.position.y * _scale
	var wall := str(it.place.on) == "wall"
	var tr := Rect2(r.get_center().x - w * 0.5, foot + (2.0 if not wall else -14.0), w, 33.0)
	tr.position.x = clampf(tr.position.x, 4.0, size.x - w - 4.0)
	for k in 3:
		for q in taken:
			if tr.intersects(q):
				tr.position.y = (q as Rect2).end.y + 2.0
	_tag_paper(c, tr, _price_col(s) if not only else Color("#dfe5e0"))
	c.draw_string(f, tr.position + Vector2(0, 26), t, HORIZONTAL_ALIGNMENT_CENTER, w, 26, _tag_ink(it.sold))
	taken.append(tr)
	_tag_rects[s] = tr
	var uf: Font = Palette.font_ui_black
	if margin != "":
		var mw := uf.get_string_size(margin, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 10.0
		var mr := Rect2(tr.get_center().x - mw * 0.5, tr.end.y - 1.0, mw, 19.0)
		c.draw_rect(mr, Color(Palette.MONEY.darkened(0.1) if margin.begins_with("+") else Palette.DANGER, 0.95))
		c.draw_string(uf, mr.position + Vector2(5, 14.5), margin, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
		taken.append(mr)
	if it.uids.size() > 1 and not it.sold:
		var ct := ("SET ×%d" if it.whole else "×%d") % it.uids.size()
		var cw := uf.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 14.0
		var cr := Rect2(r.position.x - cw * 0.6, r.end.y - 26.0, cw, 23.0)
		Palette.draw_round_rect(c, cr, 11, Palette.PLUM if it.whole else Palette.WOOD_DARK, Palette.PAPER_LIGHT, 1.5)
		c.draw_string(uf, cr.position + Vector2(7, 17), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
	if it.age_state == "new" and not it.sold:
		c.draw_set_transform(Vector2(r.position.x + minf(6.0, r.size.x * 0.2), r.position.y + 2.0), -0.14, Vector2.ONE)
		c.draw_rect(Rect2(-22, -11, 46, 22), Palette.TEAL)
		c.draw_rect(Rect2(-22, -11, 46, 22), Palette.PAPER_LIGHT, false, 1.5)
		c.draw_string(uf, Vector2(-22, 6), "NEW", HORIZONTAL_ALIGNMENT_CENTER, 46, 16, Palette.PAPER_LIGHT)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif it.age_state == "stale" and not it.sold:
		_cobweb(c, r)
		var dt := "%d days" % SA.age(it.inst)
		var dw := uf.get_string_size(dt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 12.0
		var dr := Rect2(r.end.x - dw * 0.5, r.position.y - 6.0, dw, 20.0)
		c.draw_rect(dr, Color("#8a7d6c"))
		c.draw_rect(dr, Palette.PAPER_LIGHT, false, 1.5)
		c.draw_string(uf, dr.position + Vector2(6, 15), dt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)

func _cobweb(c: Control, r: Rect2) -> void:
	var rad := clampf(minf(r.size.x, r.size.y) * 0.4, 18.0, 44.0)
	var o := r.position
	var spokes: Array = []
	for i in 5:
		var a := PI * 0.5 * i / 4.0
		spokes.append(Vector2(cos(a), sin(a)))
	for d in spokes:
		c.draw_line(o, o + d * rad, Color(0.97, 0.96, 0.93, 0.9), 1.5, true)
	for ring in [0.35, 0.65, 0.95]:
		var pts := PackedVector2Array()
		for d in spokes:
			pts.append(o + d * rad * ring)
		c.draw_polyline(pts, Color(0.97, 0.96, 0.93, 0.9), 1.4, true)

## A green ticket where each sold piece stood, till it's tapped.
func _draw_tickets(c: Control) -> void:
	var l: Array = LY.data().sold
	for i in l.size():
		var t: Dictionary = l[i]
		var on := str(t.on)
		if on.contains(":") and LY.holder(on).is_empty():
			continue
		var r := LY.rect_of(t)
		var at := to_screen(Vector2(r.get_center().x, -r.position.y - minf(r.size.y * 0.5, 8.0)))
		if not Rect2(Vector2.ZERO, size).has_point(at):
			continue
		if view >= 0 and not (views[view].rect as Rect2).grow(3.0).has_point(Vector2(r.get_center().x, -r.position.y - 1.0)):
			continue
		var fs := 22 if view < 0 else 28
		var txt := "Sold %s" % Palette.money_str(int(t.price))
		var w := Palette.font_hand.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 18.0
		var h := fs + 11.0
		var br := Rect2(at - Vector2(w, h) * 0.5, Vector2(w, h))
		for q in _ticket_rects:
			if br.intersects(q[0]):
				br.position.y = (q[0] as Rect2).position.y - h - 3.0
		c.draw_set_transform(br.get_center(), -0.07, Vector2.ONE)
		c.draw_rect(Rect2(-w * 0.5 + 2, -h * 0.5 + 3, w, h), Color(Palette.INK, 0.3))
		c.draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), Palette.MONEY)
		c.draw_rect(Rect2(-w * 0.5 + 3, -h * 0.5 + 3, w - 6, h - 6), Color(Palette.PAPER_LIGHT, 0.6), false, 1.5)
		c.draw_string(Palette.font_hand, Vector2(-w * 0.5, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Palette.PAPER_LIGHT)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_ticket_rects.append([br, i])
