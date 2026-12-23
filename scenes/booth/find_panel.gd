extends Control
## "Find a piece" (2026-12-22): everything on show in one list, with where it is; tap one and the booth leans in to it
## and rings it. What a regular has asked for comes first, with a star.
##   picked(uid)  done()

const BL := preload("res://scenes/booth/booth_logic.gd")
const LY := preload("res://scenes/booth/layout.gd")
const StackArt := preload("res://scenes/booth/stack_art.gd")

signal picked(uid: String)
signal done

const ROW_H := 74.0
var _list: VBoxContainer
var _empty: Label
var _at := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var sc := ScrollContainer.new()
	sc.position = Vector2(8, 62)
	sc.size = Vector2(size.x - 16, size.y - 62 - 82)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(sc)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 5)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	preload("res://ui/scroll_fade.gd").on(sc, Palette.WOOD_DARK)
	var b := BrassButton.make("Done", "money", size.x - 20, 64)
	b.icon_name = "check"
	b.position = Vector2(10, size.y - 74)
	b.pressed.connect(func(): done.emit())
	add_child(b)
	# the list gets whatever height the screen has
	resized.connect(func():
		sc.size.y = size.y - 62 - 82
		b.position.y = size.y - 74
		queue_redraw())

## [[wanted (0/1), name, uid, slot]], what's been asked for first, then by name.
static func rows() -> Array:
	var wanted := {}
	for e in BL.active_requests():
		var u := BL.request_match_uid(e.req)
		if u != "":
			wanted[u] = str(e.cid)
	var out: Array = []
	for s in LY.live_slots():
		var on: Array = BL.ST.uids_at(s)
		var u := str(GameState.booth[s])
		var want := on.any(func(x): return wanted.has(str(x)))
		var nm := BL.ST.title(on) if on.size() > 1 else str(ItemDB.get_def(str(GameState.get_item(u).get("id", ""))).get("name", ""))
		out.append([0 if want else 1, nm, u, s])
	out.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and str(a[1]) < str(b[1])))
	return out

func refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	_at = ""
	for r in rows():
		_list.add_child(_row(r))
	queue_redraw()

func _row(r: Array) -> Control:
	var uid := str(r[2])
	var slot := int(r[3])
	var on: Array = BL.ST.uids_at(slot)
	var it: Dictionary = GameState.get_item(uid)
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size = Vector2(size.x - 16, ROW_H)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var art: Control = StackArt.fit(on.map(func(u): return GameState.get_item(str(u))), 58) if on.size() > 1 else BL.art(it, 58)
	art.position = Vector2(6, 8)
	b.add_child(art)
	var where := LY.where_words(slot)
	b.draw.connect(func():
		var w := b.size.x
		var sel := _at == uid
		Palette.draw_round_rect(b, Rect2(1, 1, w - 2, ROW_H - 2), 9, Palette.PAPER_LIGHT, Palette.BRASS_DARK if sel else Color(Palette.INK, 0.5), 4.0 if sel else 1.5)
		var x := 70.0
		var f: Font = Palette.font_ui_bold
		var nl: Array = load("res://scenes/booth/stock_drawer.gd").wrap2(f, str(r[1]), 16, w - x - (28.0 if int(r[0]) == 0 else 6.0))
		var y := 22.0 if nl.size() > 1 else 30.0
		for ln in nl:
			b.draw_string(f, Vector2(x, y), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK)
			y += 17.0
		b.draw_string(Palette.font_ui_semibold, Vector2(x, y + 3.0), load("res://scenes/booth/stock_drawer.gd").fit(Palette.font_ui_semibold, where, 16, w - x - 6.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
		if int(r[0]) == 0:
			PIcons.draw(b, "star", Vector2(w - 18, 18), 22, Palette.BRASS_DARK))
	b.pressed.connect(func():
		_at = uid
		for c in _list.get_children():
			c.queue_redraw()
		PSfx.play("click", 1.1, -6)
		picked.emit(uid))
	return b

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(Rect2(r.position + Vector2(-4, 6), r.size), Color(0, 0, 0, 0.25))
	Palette.draw_round_rect(self, r, 12, Palette.WOOD_DARK, Palette.INK, 3.0)
	draw_string(Palette.font_title_bold, Vector2(16, 34), "On show", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Palette.PAPER)
	var n := LY.live_slots().size()
	draw_string(Palette.font_ui_semibold, Vector2(17, 53), "Nothing out yet" if n == 0 else "Tap one to go to it. ★ asked for", HORIZONTAL_ALIGNMENT_LEFT, size.x - 24, 16, Color(Palette.PAPER, 0.75))
