extends Control
## The parts drawer along the bottom of the workshop: your items as little cards with condition /
## grime / appraisal badges, drag to scroll, tap to put one on the workbench. Owner: P4.

signal picked(uid: String)

const WS := preload("res://scenes/workshop/ws_common.gd")
const CHP := preload("res://autoload/chapters.gd")
const CELL := Vector2(112, 104)
const GAP := 10.0

var items: Array = []          # instances
var selected_uid := "":
	set(v):
		selected_uid = v
		_repaint()
var scroll := 0.0
var _target := 0.0
var _arts: Dictionary = {}     # uid -> TextureRect
var _holder: Control
var _press := false
var _press_pos := Vector2.ZERO
var _moved := 0.0
var _vel := 0.0
var _last_x := 0.0
var filter := "all"
var _over: Control
var _filter_rect := Rect2()
var _drawn := Vector2(-1, -1)   # where it was scrolled to, and the clock, when it was last drawn

const FILTERS := [["all", "All"], ["value", "Most valuable"], ["dirty", "Needs a clean"], ["damaged", "Needs repair"], ["unappraised", "Unappraised"]]

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_clamp_scroll)
	add_to_group("patina_refit")
	_holder = Control.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.position = Vector2(0, 0)
	add_child(_holder)
	_over = Control.new()
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.draw.connect(_draw_over)
	add_child(_over)

func set_items(list: Array, sel: String) -> void:
	items = list
	selected_uid = sel
	for k in _arts:
		_arts[k].queue_free()
	_arts.clear()
	var vis := visible_items()
	for i in vis.size():
		var it: Dictionary = vis[i]
		var tr := WS.art_rect(it, 76)
		tr.position = _cell_pos(i) + Vector2((CELL.x - 76) * 0.5, 4)
		_holder.add_child(tr)
		if WS.on_bench(str(it.uid)):
			tr.modulate = Color(0.75, 0.72, 0.7, 0.75)
		_arts[str(it.uid)] = tr
	_clamp_scroll()
	_repaint()

func refit() -> void:
	set_items(items, selected_uid)

func _repaint() -> void:
	_drawn = Vector2(-1, -1)

func visible_items() -> Array:
	var out: Array = []
	for it in items:
		match filter:
			"dirty":
				if int(it.get("dirt", 0)) <= 25:
					continue
			"damaged":
				if int(it.get("condition", 100)) >= 82:
					continue
			"unappraised":
				if bool(it.get("appraised", false)):
					continue
		out.append(it)
	# tracker #18: each view puts the most urgent piece first (anything already on the bench goes last)
	var key := func(it: Dictionary) -> float:
		match filter:
			"dirty":
				return float(it.get("dirt", 0))
			"damaged":
				return 100.0 - float(it.get("condition", 100))
			"value", "unappraised":
				return float(ItemDB.market_value(it))
		return 0.0
	if filter != "all":
		out.sort_custom(func(a, b):
			var ba := WS.on_bench(str(a.uid))
			var bb := WS.on_bench(str(b.uid))
			if ba != bb:
				return bb
			return key.call(a) > key.call(b))
	return out

func _list_x0() -> float:
	return 168.0 + ScreenFit.safe_sides().x

func _cell_pos(i: int) -> Vector2:
	return Vector2(_list_x0() + 14 + i * (CELL.x + GAP), 8)

func _content_w() -> float:
	return _list_x0() + 14 + visible_items().size() * (CELL.x + GAP) + 10

func _clamp_scroll() -> void:
	var mx := maxf(0.0, _content_w() - size.x)
	_target = clampf(_target, 0.0, mx)
	scroll = clampf(scroll, 0.0, mx)

func scroll_to_uid(uid: String) -> void:
	var vis := visible_items()
	for i in vis.size():
		if str(vis[i].uid) == uid:
			var x := _cell_pos(i).x
			if x - _target < _list_x0() + 10 or x + CELL.x - _target > size.x - 10:
				_target = x - size.x * 0.5
				_clamp_scroll()
			return

func _process(delta: float) -> void:
	if not _press:
		if absf(_vel) > 5.0:
			_target -= _vel * delta
			_vel *= pow(0.02, delta)
			_clamp_scroll()
		scroll = lerpf(scroll, _target, clampf(delta * 14.0, 0, 1))
	else:
		scroll = _target
	if absf(scroll - _target) < 0.1:
		scroll = _target
	_holder.position.x = -scroll
	# only when something moved: the drawer is a lot of drawing to repeat 60 times a second
	var now := Vector2(scroll, GameState.abs_minute())
	if now != _drawn:
		_drawn = now
		queue_redraw()
		_over.queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press = true
			_press_pos = e.position
			_last_x = e.position.x
			_moved = 0.0
			_vel = 0.0
		else:
			_press = false
			if _moved < 14.0:
				_tap(e.position)
		accept_event()
	elif e is InputEventMouseMotion and _press:
		var dx: float = e.position.x - _last_x
		_last_x = e.position.x
		_moved += absf(dx)
		_target -= dx
		_vel = dx / maxf(get_process_delta_time(), 0.001)
		_clamp_scroll()
		accept_event()

func _tap(p: Vector2) -> void:
	if p.x < _list_x0():
		# filter plate: tap cycles through the filters
		var idx := 0
		for i in FILTERS.size():
			if FILTERS[i][0] == filter:
				idx = i
		filter = FILTERS[(idx + 1) % FILTERS.size()][0]
		PSfx.play("click", 1.1, -6.0)
		_target = 0.0
		set_items(items, selected_uid)
		return
	var vis := visible_items()
	for i in vis.size():
		var r := Rect2(_cell_pos(i) - Vector2(scroll, 0), CELL)
		if r.has_point(p):
			picked.emit(str(vis[i].uid))
			return

func _draw() -> void:
	# drawer: dark wood box with a felt lining
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color("#3e2718"))
	draw_rect(Rect2(0, 0, size.x, 6), Color("#6e4630"))
	draw_rect(Rect2(0, 6, size.x, 2), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(4, 10, size.x - 8, size.y - 14), Color("#2c3d34"))
	for i in range(0, int(size.x), 6):
		draw_line(Vector2(i, 12), Vector2(i + 4, size.y - 6), Color(1, 1, 1, 0.015), 1.0)
	# cells
	var vis := visible_items()
	for i in vis.size():
		var it: Dictionary = vis[i]
		var cp := _cell_pos(i) - Vector2(scroll, 0)
		if cp.x > size.x or cp.x + CELL.x < _list_x0() - 20:
			continue
		var cr := Rect2(cp, CELL)
		var sel := str(it.uid) == selected_uid
		if sel:
			Palette.draw_glow(self, cr.get_center(), 80, Color(Palette.GLOW, 0.35), 6)
		Palette.draw_round_rect(self, cr, 10, Color("#f1e4c8") if not sel else Palette.PAPER_LIGHT, Palette.BRASS if sel else Color("#1c140e"), 4 if sel else 2)
	if vis.is_empty():
		draw_string(Palette.font_hand, Vector2(_list_x0() + 30, size.y * 0.5 + 8), "Nothing here. Go find some treasures!" if filter == "all" else "Nothing matches this filter.", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(Palette.PAPER, 0.7))

func _draw_over() -> void:
	var vis := visible_items()
	for i in vis.size():
		var it: Dictionary = vis[i]
		var cp := _cell_pos(i) - Vector2(scroll, 0)
		if cp.x > size.x or cp.x + CELL.x < _list_x0() - 20:
			continue
		var cr := Rect2(cp, CELL)
		# badges
		var by := cr.end.y - 24
		var ccol := ItemDB.condition_color(it)
		var cw := str({"Excellent": "Fine"}.get(ItemDB.condition_label(it), ItemDB.condition_label(it)))
		var dw := ItemDB.dirt_label(it) if int(it.get("dirt", 0)) > 5 else ""
		# two long words ("Broken", "Grubby") share the tile: a touch smaller, and snug
		var snug := Palette.font_ui_black.get_string_size(cw + dw, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > CELL.x - 30.0
		_badge(Rect2(cr.position.x + 3, by, 40, 20), cw, ccol, false, snug)
		if dw != "":
			_badge(Rect2(cr.end.x - 43, by, 40, 20), dw, ItemDB.dirt_color(it), true, snug)
		if bool(it.get("appraised", false)):
			var ar := Rect2(cr.end.x - 26, cr.position.y + 4, 22, 22)
			_over.draw_circle(ar.get_center(), 11, Palette.PLUM)
			PIcons.draw(_over, "check", ar.get_center(), 14, Palette.PAPER)
		else:
			var ar2 := Rect2(cr.end.x - 26, cr.position.y + 4, 22, 22)
			_over.draw_circle(ar2.get_center(), 11, Color(Palette.INK, 0.25))
			_over.draw_string(Palette.font_ui_black, ar2.position + Vector2(7, 17), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER)
		if bool(it.get("repro_known", false)):
			_badge(Rect2(cr.position.x + 4, cr.position.y + 4, 46, 18), "REPRO", Palette.DANGER)
		if WS.on_bench(str(it.uid)):
			var c := cr.get_center() + Vector2(0, -8)
			_over.draw_circle(c, 22, Color(Palette.NIGHT, 0.8))
			var j := WS.job_for(str(it.uid))
			_over.draw_arc(c, 18, -PI * 0.5, -PI * 0.5 + TAU * WS.progress(j), 32, Palette.GLOW, 4, true)
			PIcons.draw(_over, "clock", c, 20, Palette.PAPER)
		elif load("res://scenes/booth/booth_logic.gd").slot_of(str(it.uid)) >= 0:
			_badge(Rect2(cr.position.x + 4, cr.position.y + 4, 48, 18), "BOOTH", Palette.TEAL)
		elif GameState.is_chapter_held(it):
			# rw15 round 2: a friend's object, held for their chapter ("FOR IKE")
			var hn := Palette.cast_name(CHP.npc_of(str(it.get("ch_hold", "")))).to_upper()
			_badge(Rect2(cr.position.x + 4, cr.position.y + 4, 48, 18), "FOR " + hn, Color("#a8443a"))
		elif GameState.is_keepsake(it):
			_badge(Rect2(cr.position.x + 4, cr.position.y + 4, 74, 18), "KEEPSAKE", Palette.PLUM)
	var lr := Rect2(0, 6, _list_x0(), size.y - 6)
	_over.draw_rect(lr, Color("#4a2f1e"))
	_over.draw_line(Vector2(lr.end.x, 6), Vector2(lr.end.x, size.y), Color(0, 0, 0, 0.5), 3)
	var pr := Rect2(_list_x0() - 158.0, 14, 148, size.y - 26)
	_filter_rect = pr
	Palette.draw_round_rect(_over, pr, 12, Color("#2c1d13"), Palette.BRASS_DARK, 2)
	_over.draw_string(Palette.font_ui_black, pr.position + Vector2(12, 24), "YOUR THINGS", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Palette.BRASS_LIGHT, 0.9))
	var name := ""
	for f in FILTERS:
		if f[0] == filter:
			name = f[1]
	var fs := 22 if name.length() <= 8 else 16
	_over.draw_string(Palette.font_title_bold, pr.position + Vector2(12, 54), name, HORIZONTAL_ALIGNMENT_LEFT, pr.size.x - 20, fs, Palette.PAPER if filter == "all" else Palette.BRASS_LIGHT)
	if filter == "all":
		_over.draw_string(Palette.font_ui_bold, pr.position + Vector2(12, 78), "%d items  ·  tap ▸" % vis.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(Palette.PAPER, 0.65))
	else:
		_over.draw_string(Palette.font_ui_bold, pr.position + Vector2(12, 78), "%d of %d  ·  tap ▸" % [vis.size(), items.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.BRASS_LIGHT)

## A little pill as wide as its word; `right` keeps its right end where it was put.
func _badge(r: Rect2, txt: String, col: Color, right := false, snug := false) -> void:
	var fs := 14 if snug else 15
	var w := 1000.0
	while w > 66.0 and fs > 12:   # leaves room for the mark in the tile's other corner
		fs -= 1
		w = Palette.font_ui_black.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x1 := r.end.x
	r.size.x = maxf(r.size.x, w + (6.0 if snug else 10.0))
	if right:
		r.position.x = x1 - r.size.x
	Palette.draw_round_rect(_over, r, 9, col, Palette.INK, 1)
	_over.draw_string(Palette.font_ui_black, Vector2(r.get_center().x - w * 0.5, r.position.y + r.size.y * 0.5 + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.PAPER)
