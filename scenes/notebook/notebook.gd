extends Control
## Rosalind's Notebook (P3). An open leather notebook on the desk with four tabs:
##   Prices  — price journal: observed price history (GameState.notebook) + researched tells
##   Sets    — set checklists: owned pieces ticked, silhouettes for missing ones, set value
##   Folks   — customer notes (GameState.customers), placeholder entries when empty
##   Notes   — Rosalind's diary snippets about the Larkspur set (several spreads)
##   People  — (rw12) a page per main friend: friendship tier, likes, things they've mentioned (people_page.gd)
##   Market  — (rw4) this week's Gazette trend, the past weeks, your stock in the news (market_page.gd)
## Page-turn animation between tabs/spreads, drag-to-scroll lists, Back -> Router.goto("hub").
## Router params (optional): {"tab": "prices"|"sets"|"customers"|"people"|"notes"|"market", "item": id,
##   "set": set_id, "person": npc}
## rw12: six tabs (TAB_Y0 / TAB_STEP / TAB_H); on a wider screen the book sits in the middle (_layout).

const TouchScroll := preload("res://scenes/notebook/touch_scroll.gd")
const Diary := preload("res://scenes/notebook/diary.gd")
const Folks := preload("res://scenes/notebook/folks.gd")
const MarketPage := preload("res://scenes/notebook/market_page.gd")
const PeoplePage := preload("res://scenes/notebook/people_page.gd")
const RiverbankRules := preload("res://autoload/riverbank.gd")

const TABS := [
	{"key": "prices", "label": "Prices", "color": Color("#c46a5a")},
	{"key": "sets", "label": "Sets", "color": Color("#2f6f73")},
	{"key": "customers", "label": "Folks", "color": Color("#8fa58a")},
	{"key": "people", "label": "People", "color": Color("#b0683e")},
	{"key": "notes", "label": "Notes", "color": Color("#6b4a6e")},
	{"key": "market", "label": "Market", "color": Color("#9a7428")},
]
const TAB_ICONS := {"prices": "tag", "sets": "check", "customers": "speech", "people": "people", "notes": "note", "market": "trend"}
const TAB_Y0 := 50.0
const TAB_STEP := 104.0
const TAB_H := 96.0
const COVER := Rect2(92, 26, 1078, 672)
const LEFT := Rect2(116, 44, 520, 636)
const RIGHT := Rect2(640, 44, 512, 636)
const SPINE_X := 638.0
const LINE_GAP := 34.0
const PENCIL := Color("#5a4a40")
const RED_PEN := Color("#a8443a")
const BLUE_PEN := Color("#34527a")

var tab := 0
var sel_item := ""
var sel_set := ""
var sel_customer := ""
var sel_person := ""
var spread := 0

const STAGE_SCALE := 0.97
var stage: Control
var book: Control
var left_root: Control
var right_root: Control
var turner: Control
var _turn_t := -1.0
## Dev/screenshot hook: while true, a page turn stops after setup and waits for preview_turn() /
## release_turn() so shot scripts can capture exact phases of the curl (frame timing on CI is erratic).
var turn_freeze := false
signal _turn_released
signal turn_ready

func preview_turn(t: float) -> void:
	_turn_t = clampf(t, 0.0, 1.0)
	turner.queue_redraw()

func release_turn() -> void:
	_turn_released.emit()
var _turn_dir := 1
var _busy := false
var _tab_buttons: Array = []
var _left_scroll
var _right_scroll
var _cust_defs: Dictionary = {}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_customer_defs()
	var p: Dictionary = Router.params if Router.current_key == "notebook" else {}
	var tk := str(p.get("tab", "prices"))
	for i in TABS.size():
		if TABS[i].key == tk:
			tab = i
	sel_item = str(p.get("item", ""))
	sel_set = str(p.get("set", ""))
	sel_person = str(p.get("person", ""))
	# rw15: a visit's / chapter's toast is about a moment that's passed: the notebook shows it now
	Toast.clear_key("visit", true)
	Toast.clear_key("chapter", true)
	# The whole notebook sits on a slightly scaled "stage" so some desk (and its props) shows around it.
	stage = Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.size = Vector2(1280, 720)
	stage.pivot_offset = Vector2(640, 372)
	stage.scale = Vector2(STAGE_SCALE, STAGE_SCALE)
	add_child(stage)
	book = Control.new()
	book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book.set_anchors_preset(Control.PRESET_FULL_RECT)
	book.draw.connect(_draw_book)
	stage.add_child(book)
	_build_tabs()
	left_root = _page_root(LEFT)
	right_root = _page_root(RIGHT)
	turner = Control.new()
	turner.set_anchors_preset(Control.PRESET_FULL_RECT)
	turner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turner.draw.connect(_draw_turner)
	stage.add_child(turner)
	_build_back()
	_layout()
	get_viewport().size_changed.connect(_layout)
	_fill_pages()
	# open-the-book entrance
	book.modulate.a = 0.0
	left_root.modulate.a = 0.0
	right_root.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(book, "modulate:a", 1.0, 0.25)
	tw.tween_property(left_root, "modulate:a", 1.0, 0.35).set_delay(0.12)
	tw.tween_property(right_root, "modulate:a", 1.0, 0.35).set_delay(0.18)
	if GameState.has_signal("inventory_changed"):
		GameState.inventory_changed.connect(_refresh_soft)
	if ItemDB.has_signal("notebook_updated"):
		ItemDB.notebook_updated.connect(func(_id): _refresh_soft())

func _page_root(r: Rect2) -> Control:
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	stage.add_child(c)
	return c

func _load_customer_defs() -> void:
	var path := "res://data/customers.json"
	if FileAccess.file_exists(path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(d) == TYPE_DICTIONARY:
			_cust_defs = d.get("customers", d)
		elif typeof(d) == TYPE_ARRAY:
			for c in d:
				if typeof(c) == TYPE_DICTIONARY and c.has("id"):
					_cust_defs[str(c.id)] = c

# ============================================================================================
# Public helpers (also used by the screenshot script)
# ============================================================================================
func open_tab(i: int) -> void:
	if i == tab or _busy:
		return
	var dir := 1 if i > tab else -1
	tab = i
	spread = 0
	_turn(dir)

func select_item(id: String) -> void:
	sel_item = id
	_swap_right()
	_highlight_rows()
	if _left_scroll:
		for c in _left_scroll.content.get_children():
			if c.get_meta("key", "") == id:
				_left_scroll.ensure_visible(c)

func select_set(id: String) -> void:
	sel_set = id
	_swap_right()
	_highlight_rows()

func select_person(id: String) -> void:
	sel_person = id
	_swap_right()
	_highlight_rows()

## rw12: on a screen wider (or, unfolded, taller) than 1280x720 the book (and its desk props) sit in the
## middle.
func _props_off() -> Vector2:
	return ScreenFit.margin(get_viewport_rect().size)

func _layout() -> void:
	if stage:
		stage.position = _props_off()
	queue_redraw()

func select_customer(id: String) -> void:
	sel_customer = id
	_swap_right()
	_highlight_rows()

func turn_spread(d: int) -> void:
	var n := Diary.SPREADS.size()
	var ns := clampi(spread + d, 0, n - 1)
	if ns == spread or _busy:
		return
	spread = ns
	_turn(d)

func scroll_left(v: float) -> void:
	if _left_scroll:
		_left_scroll.set_scroll(v)

func scroll_right(v: float) -> void:
	if _right_scroll:
		_right_scroll.set_scroll(v)

# ============================================================================================
# Building pages
# ============================================================================================
## Default selections must exist before either page is built (the right page reads them).
func _ensure_selection() -> void:
	match TABS[tab].key:
		"prices":
			var ids := _journal_ids()
			if sel_item == "" or not ids.has(sel_item):
				sel_item = ids[0] if not ids.is_empty() else ""
		"sets":
			var sids := _set_ids()
			if sel_set == "" or not sids.has(sel_set):
				sel_set = sids[0] if not sids.is_empty() else ""
		"customers":
			var list := _customer_list()
			if sel_customer == "" or not list.any(func(c): return c.id == sel_customer):
				sel_customer = list[0].id if not list.is_empty() else ""
		"people":
			var pl := PeoplePage.ids()
			if sel_person == "" or not pl.has(sel_person):
				sel_person = str(pl[0]) if not pl.is_empty() else ""

func _fill_pages() -> void:
	_ensure_selection()
	_clear(left_root)
	_clear(right_root)
	_build_left(left_root)
	_build_right(right_root)
	_update_tabs()

func _refresh_soft() -> void:
	if _busy:
		return
	_fill_pages()

func _clear(c: Control) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()

func _build_left(root: Control) -> void:
	match TABS[tab].key:
		"prices": _left_prices(root)
		"sets": _left_sets(root)
		"customers": _left_customers(root)
		"people": PeoplePage.left(self, root)
		"notes": _diary_page(root, 0)
		"market": MarketPage.left(self, root)

func _build_right(root: Control) -> void:
	match TABS[tab].key:
		"prices": _right_prices(root)
		"sets": _right_sets(root)
		"customers": _right_customers(root)
		"people": PeoplePage.right(self, root)
		"notes": _diary_page(root, 1)
		"market": MarketPage.right(self, root)

func _swap_right() -> void:
	var tw := create_tween()
	tw.tween_property(right_root, "modulate:a", 0.0, 0.12)
	tw.tween_callback(func():
		_clear(right_root)
		_build_right(right_root))
	tw.tween_property(right_root, "modulate:a", 1.0, 0.18)

# --- small builders ----------------------------------------------------------------------------
func _hand(text: String, size: int = 26, col: Color = Palette.INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Palette.font_hand)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _wrap_hand(text: String, w: float, size: int = 24, col: Color = Palette.INK) -> Label:
	var l := _hand(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = w
	return l

func _header(root: Control, title: String, sub: String = "") -> void:
	var t := _hand(title, 44, Palette.INK)
	t.position = Vector2(34, 6)
	root.add_child(t)
	if sub != "":
		var s := _hand(sub, 24, PENCIL)
		s.position = Vector2(38, 60)
		root.add_child(s)
	var u := Control.new()
	u.mouse_filter = Control.MOUSE_FILTER_IGNORE
	u.position = Vector2(30, 0)
	u.size = Vector2(440, 70)
	var w := minf(420.0, Palette.font_hand.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x + 16)
	u.draw.connect(func():
		var pts := PackedVector2Array()
		for i in 13:
			var x := w * i / 12.0
			pts.append(Vector2(x, 60 + sin(i * 1.7) * 1.6))
		u.draw_polyline(pts, Color(RED_PEN, 0.75), 3.0, true))
	root.add_child(u)

func _scroller(root: Control, rect: Rect2):
	var s = TouchScroll.new()
	s.position = rect.position
	s.size = rect.size
	root.add_child(s)
	return s

func _thumb(id: String, px: int, sz: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = ItemDB.thumb(id, px)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(sz, sz)
	tr.size = Vector2(sz, sz)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

## A list row: a Control that draws a pencil highlight when selected.
func _row(h: float, key: String) -> Control:
	var r := Control.new()
	r.custom_minimum_size = Vector2(440, h)
	r.set_meta("key", key)
	r.draw.connect(func():
		var selected := _row_selected(key)
		if selected:
			# highlighter swipe
			var pts := PackedVector2Array([Vector2(2, 8), Vector2(r.size.x - 6, 4), Vector2(r.size.x - 2, h - 6), Vector2(6, h - 3)])
			r.draw_colored_polygon(pts, Color(Palette.GLOW, 0.55))
		r.draw_line(Vector2(8, h - 1), Vector2(r.size.x - 8, h - 1), Color(Palette.INK, 0.12), 1.5))
	return r

func _row_selected(key: String) -> bool:
	match TABS[tab].key:
		"prices": return key == sel_item
		"sets": return key == sel_set
		"customers": return key == sel_customer
		"people": return key == sel_person
	return false

func _highlight_rows() -> void:
	if _left_scroll:
		for c in _left_scroll.content.get_children():
			c.queue_redraw()

func _empty_note(root: Control, text: String, y: float) -> void:
	var l := _wrap_hand(text, 420, 26, PENCIL)
	l.position = Vector2(48, y)
	root.add_child(l)

# ============================================================================================
# PRICES
# ============================================================================================
func _journal_ids() -> Array:
	var seen := {}
	for id in GameState.notebook.keys():
		if not ItemDB.get_def(str(id)).is_empty():
			seen[str(id)] = true
	for inst in GameState.inventory:
		var id := str(inst.get("id", ""))
		if not ItemDB.get_def(id).is_empty():
			seen[id] = true
	var arr := seen.keys()
	arr.sort_custom(func(a, b): return str(ItemDB.get_def(a).name).naturalnocasecmp_to(str(ItemDB.get_def(b).name)) < 0)
	return arr

func _left_prices(root: Control) -> void:
	var ids := _journal_ids()
	var priced := 0
	for pid in ids:
		if GameState.notebook.get(pid, {}).get("seen_prices", []).size() > 0:
			priced += 1
	var sub_t := "nothing noted yet"
	if not ids.is_empty():
		sub_t = "%d priced · %d more spotted · tap one" % [priced, ids.size() - priced] if priced < ids.size() else "%d pieces priced · tap one to look closer" % priced
	_header(root, "Price Journal", sub_t)
	if ids.is_empty():
		_empty_note(root, "Nothing written down yet. Every price you see at a sale, shop or listing gets noted here.", 130)
		return
	if sel_item == "" or not ids.has(sel_item):
		sel_item = ids[0]
	_left_scroll = _scroller(root, Rect2(24, 106, 480, 514))
	for id in ids:
		_left_scroll.add_row(_price_row(id), select_item.bind(id))
	for c in _left_scroll.content.get_children():
		if c.get_meta("key", "") == sel_item:
			_left_scroll.ensure_visible(c)

func _price_row(id: String) -> Control:
	var def := ItemDB.get_def(id)
	var r := _row(98, id)
	var th := _thumb(id, 128, 84)
	th.position = Vector2(4, 7)
	r.add_child(th)
	var nm := str(def.name)
	var fs := 28
	while fs > 22 and Palette.font_hand.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 300:
		fs -= 1
	var name_l := _hand(nm, fs)
	name_l.position = Vector2(98, 8 + (28 - fs) * 0.5)
	name_l.size = Vector2(308, 38)
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	r.add_child(name_l)
	var pr := ItemDB.price_range(id)
	var e: Dictionary = GameState.notebook.get(id, {})
	var n: int = e.get("seen_prices", []).size()
	var sub := ""
	if n > 0:
		sub = ("seen %s" % Palette.money_str(pr.x)) if pr.x == pr.y else "seen %s – %s" % [Palette.money_str(pr.x), Palette.money_str(pr.y)]
		sub += "  ·  %d×" % n
	else:
		sub = "no prices noted yet"
	var s := _hand(sub, 25, BLUE_PEN if n > 0 else PENCIL)
	s.position = Vector2(100, 50)
	r.add_child(s)
	if ItemDB.is_researched(id):
		var st := Control.new()
		st.position = Vector2(404, 26)
		st.size = Vector2(44, 44)
		st.draw.connect(func():
			st.draw_arc(Vector2(22, 22), 18, 0, TAU, 24, Color(Palette.MONEY, 0.8), 2.5, true)
			st.draw_polyline(PackedVector2Array([Vector2(12, 22), Vector2(20, 30), Vector2(33, 13)]), Palette.MONEY, 3.5, true))
		r.add_child(st)
	return r

## The owned copy of an item (best condition), or {}.
func _owned_inst(id: String) -> Dictionary:
	var best: Dictionary = {}
	for inst in GameState.inventory:
		if str(inst.get("id", "")) == id and (best.is_empty() or int(inst.get("condition", 0)) > int(best.get("condition", 0))):
			best = inst
	return best

func _right_prices(root: Control) -> void:
	_right_scroll = null
	if sel_item == "" or ItemDB.get_def(sel_item).is_empty():
		_empty_note(root, "Rosalind's rule: \"Write down every price. Memory is a liar with good manners.\"", 90)
		var sk := Control.new()
		sk.size = root.size
		sk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sk.draw.connect(Diary.draw_sketch.bind(sk, "cup", 200.0))
		root.add_child(sk)
		return
	var id := sel_item
	var def := ItemDB.get_def(id)
	var mine := _owned_inst(id)
	var sc = _scroller(root, Rect2(26, 8, 484, 620))
	_right_scroll = sc
	var top := Control.new()
	top.custom_minimum_size = Vector2(470, 280)
	# taped polaroid of the piece (your own copy, grime and all, when you have one)
	var pw := 228.0
	var ph := 262.0
	var photo := Control.new()
	photo.position = Vector2(12, 12)
	photo.size = Vector2(pw, ph)
	photo.pivot_offset = photo.size * 0.5
	photo.rotation = -0.03
	var cap := ""
	if not mine.is_empty():
		cap = "mine · " + ItemDB.condition_label(mine).to_lower()
	photo.draw.connect(func():
		photo.draw_rect(Rect2(5, 7, pw, ph), Color(Palette.INK, 0.2))
		photo.draw_rect(Rect2(0, 0, pw, ph), Color("#fdfaf2"))
		photo.draw_rect(Rect2(10, 10, pw - 20, pw - 20), Color("#efe6d2"))
		photo.draw_rect(Rect2(0, 0, pw, ph), Color(Palette.INK, 0.25), false, 1.5)
		if cap != "":
			photo.draw_string(Palette.font_hand, Vector2(0, ph - 12), cap, HORIZONTAL_ALIGNMENT_CENTER, pw, 22, BLUE_PEN)
		for p in [Vector2(-14, -8), Vector2(pw - 46, -10)]:
			photo.draw_set_transform(p + Vector2(30, 10), 0.5 if p.x < 0 else -0.45, Vector2.ONE)
			photo.draw_rect(Rect2(-32, -11, 64, 22), Color(0.95, 0.9, 0.75, 0.78))
			photo.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE))
	top.add_child(photo)
	var big := _thumb(id, 256, pw - 24)
	big.position = Vector2(12, 12)
	if not mine.is_empty():
		ItemDB.apply_look(big, mine)
	photo.add_child(big)
	var info := VBoxContainer.new()
	info.position = Vector2(254, 4)
	info.custom_minimum_size = Vector2(214, 260)
	info.add_theme_constant_override("separation", 0)
	top.add_child(info)
	var nm := str(def.name)
	info.add_child(_wrap_hand(nm, 214, 31 if nm.length() < 15 else 28, Palette.INK))
	info.add_child(_wrap_hand("%s, %s" % [def.maker, def.era], 214, 23, PENCIL))
	info.add_child(_wrap_hand(ItemDB.category_label(def.category), 214, 23, PENCIL))
	var stars := Control.new()
	stars.custom_minimum_size = Vector2(214, 34)
	var rar := int(def.rarity)
	stars.draw.connect(func():
		for i in 5:
			PIcons.draw(stars, "star", Vector2(12 + i * 23, 17), 20, Palette.BRASS if i < rar else Color(Palette.INK, 0.15))
		stars.draw_string(Palette.font_hand, Vector2(124, 26), ItemDB.rarity_label(rar), HORIZONTAL_ALIGNMENT_LEFT, -1, 23, PENCIL))
	info.add_child(stars)
	var sid := str(def.get("set_id", ""))
	if sid != "":
		var prog := _set_prog(sid)
		info.add_child(_wrap_hand(str(ItemDB.get_set(sid).name), 214, 23, Palette.TEAL))
		info.add_child(_hand("have %d of %d" % [prog.count, prog.total], 23, Palette.TEAL))
	sc.add_row(top)

	# --- price history: pencil ticks on a hand-drawn rule, then the dated ledger -------------------
	sc.add_row(_section("Prices I've seen"))
	var e: Dictionary = GameState.notebook.get(id, {})
	var seen: Array = e.get("seen_prices", [])
	var obs: Array = ItemDB.price_log(id)
	var researched := ItemDB.is_researched(id)
	if seen.is_empty() and not researched:
		sc.add_row(_wrap_hand("None yet. Check the shops, listings and sales — every price I see goes in here.", 450, 24, PENCIL))
	else:
		var chart := Control.new()
		chart.custom_minimum_size = Vector2(470, 112)
		chart.draw.connect(_draw_price_chart.bind(chart, id, obs, researched))
		sc.add_row(chart)
		if not obs.is_empty():
			sc.add_row(_price_ledger(obs))
			var tot := 0
			for p in seen:
				tot += int(p)
			var pr := ItemDB.price_range(id)
			sc.add_row(_wrap_hand("Low %s · High %s · Avg %s" % [Palette.money_str(pr.x), Palette.money_str(pr.y), Palette.money_str(tot / seen.size())], 450, 25, BLUE_PEN))
		if researched:
			var g := ItemDB.guide_range(id)
			sc.add_row(_wrap_hand("Price guide (green band): %s – %s for a decent one" % [Palette.money_str(g.x), Palette.money_str(g.y)], 450, 24, Color("#4f6a4a")))
	if not mine.is_empty():
		var where := ItemDB.where_label(str(mine.get("source", "")))
		var paid := int(mine.get("paid", 0))
		var line := ""
		if paid > 0:
			line = "Bought mine for %s%s." % [Palette.money_str(paid), (" at " + where) if where != "" else ""]
		else:
			line = "Mine turned up%s." % ((" at " + where) if where != "" else "")
		line += " Condition: %s, and %s." % [ItemDB.condition_label(mine).to_lower(), ItemDB.dirt_label(mine).to_lower()]
		sc.add_spacer(4)
		sc.add_row(_wrap_hand(line, 450, 25, RED_PEN))
	# --- notes & tells ---------------------------------------------------------------------------
	sc.add_row(_section("What to look for"))
	var tells: Array = def.get("tells", [])
	var known := tells.size() if researched else int(e.get("tells_known", 0))
	for i in tells.size():
		sc.add_row(_tell_row(str(tells[i]), i < known))
	if not researched:
		sc.add_row(_research_hint(tells.size() - known))
	var q := _wrap_hand("“" + str(def.get("flavour", "")) + "”", 450, 24, Color("#5e4a3c"))
	sc.add_spacer(6)
	sc.add_row(q)
	sc.add_spacer(20)

## A little pencilled box telling the player how to fill in the unknown tells.
func _research_hint(unknown: int) -> Control:
	var c := Control.new()
	var l := _wrap_hand("%d clue%s still blank. Appraise one at the workbench (loupe, blacklight, books) — or ask Dot — to fill them in." % [unknown, "" if unknown == 1 else "s"], 394, 23, Color(RED_PEN, 0.95))
	l.position = Vector2(56, 10)
	c.add_child(l)
	c.custom_minimum_size = Vector2(470, l.get_minimum_size().y + 22)
	c.draw.connect(func():
		var h := c.size.y - 4
		var pts := PackedVector2Array([Vector2(6, 4), Vector2(460, 2), Vector2(462, h), Vector2(8, h + 1), Vector2(6, 4)])
		c.draw_polyline(pts, Color(RED_PEN, 0.45), 1.8, true)
		PIcons.draw(c, "search", Vector2(30, 30), 30, Color(RED_PEN, 0.85)))
	return c

## Dated ledger of the latest observations: "Day 12 · $55 · an estate sale".
func _price_ledger(obs: Array) -> Control:
	var show := mini(obs.size(), 4)
	var c := Control.new()
	var rh := 32.0
	var extra := obs.size() - show
	c.custom_minimum_size = Vector2(470, show * rh + (30.0 if extra > 0 else 0.0) + 6.0)
	c.draw.connect(func():
		var fh: Font = Palette.font_hand
		for j in show:
			var o: Dictionary = obs[obs.size() - 1 - j]
			var y := 26.0 + j * rh
			var latest := j == 0
			var col := RED_PEN if latest else PENCIL
			var dtxt := ("day %d" % int(o.day)) if int(o.get("day", 0)) > 0 else "earlier"
			c.draw_string(fh, Vector2(14, y), dtxt, HORIZONTAL_ALIGNMENT_LEFT, 86, 24, col)
			c.draw_string(fh, Vector2(96, y), Palette.money_str(int(o.p)), HORIZONTAL_ALIGNMENT_RIGHT, 84, 25, RED_PEN if latest else BLUE_PEN)
			var wl := ItemDB.where_label(str(o.get("where", "")))
			c.draw_string(fh, Vector2(200, y), ("at " + wl) if wl != "" else "", HORIZONTAL_ALIGNMENT_LEFT, 270, 24, col)
			c.draw_line(Vector2(10, y + 6), Vector2(456, y + 6), Color(PENCIL, 0.18), 1.0)
		if extra > 0:
			c.draw_string(fh, Vector2(14, show * rh + 26), "+ %d older note%s" % [extra, "" if extra == 1 else "s"], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PENCIL))
	return c

func _section(t: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(470, 44)
	var l := _hand(t, 29, Palette.INK)
	l.position = Vector2(6, 6)
	c.add_child(l)
	var w := Palette.font_hand.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 29).x
	c.draw.connect(func():
		c.draw_line(Vector2(6, 40), Vector2(14 + w, 39), Color(Palette.INK, 0.45), 2.0, true))
	return c

func _tell_row(t: String, known: bool) -> Control:
	if known:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		var ic := Control.new()
		ic.custom_minimum_size = Vector2(36, 34)
		ic.draw.connect(func(): ic.draw_polyline(PackedVector2Array([Vector2(10, 18), Vector2(17, 25), Vector2(29, 9)]), Palette.MONEY, 3.0, true))
		hb.add_child(ic)
		hb.add_child(_wrap_hand(t, 424, 24, Palette.INK))
		return hb
	var c := Control.new()
	c.custom_minimum_size = Vector2(470, 36)
	c.draw.connect(func():
		if known:
			c.draw_polyline(PackedVector2Array([Vector2(12, 18), Vector2(19, 25), Vector2(31, 9)]), Palette.MONEY, 3.0, true)
		else:
			c.draw_string(Palette.font_hand, Vector2(14, 26), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, PENCIL)
			# scribbled-out unknown line
			var pts := PackedVector2Array()
			for i in 34:
				pts.append(Vector2(42 + i * 10, 18 + (6.0 if i % 2 else -5.0) + sin(i) * 2))
			c.draw_polyline(pts, Color(PENCIL, 0.45), 2.0, true))
	return c

func _draw_price_chart(c: Control, id: String, obs: Array, researched: bool) -> void:
	var guide := ItemDB.guide_range(id)
	var hi := float(guide.y) if researched else 0.0
	for o in obs:
		hi = maxf(hi, float(o.p))
	hi = maxf(10.0, hi * 1.15)
	var x0 := 26.0
	var x1 := 446.0
	var y := 66.0
	var sx := func(v: float) -> float: return x0 + (x1 - x0) * clampf(v / hi, 0, 1)
	if researched:
		var gx0: float = sx.call(float(guide.x))
		var gx1: float = sx.call(float(guide.y))
		c.draw_rect(Rect2(gx0, y - 34, gx1 - gx0, 46), Color(Palette.SAGE, 0.42))
		c.draw_rect(Rect2(gx0, y - 34, gx1 - gx0, 46), Color("#4f6a4a", 0.5), false, 1.5)
	# hand-drawn rule with a few pencilled values
	var pts := PackedVector2Array()
	for i in 21:
		pts.append(Vector2(x0 + (x1 - x0) * i / 20.0, y + sin(i * 2.3) * 0.8))
	c.draw_polyline(pts, Palette.INK, 2.5, true)
	for t in 5:
		var tx := x0 + (x1 - x0) * t / 4.0
		c.draw_line(Vector2(tx, y - 5), Vector2(tx, y + 7), Palette.INK, 2.0, true)
		if t % 2 == 0:
			var al := HORIZONTAL_ALIGNMENT_LEFT if t == 0 else (HORIZONTAL_ALIGNMENT_RIGHT if t == 4 else HORIZONTAL_ALIGNMENT_CENTER)
			var lx := tx - 8.0 if t == 0 else (tx - 92.0 if t == 4 else tx - 50.0)
			c.draw_string(Palette.font_hand, Vector2(lx, y + 34), Palette.money_str(int(round(hi * t / 4.0))), al, 100, 22, PENCIL)
	# each observation is a pencil tick; older ones fainter, the latest in red
	var n := obs.size()
	for i in n:
		var px: float = sx.call(float(obs[i].p))
		var latest := i == n - 1
		var age := float(i + 1) / n
		var col := RED_PEN if latest else Color(BLUE_PEN, 0.35 + 0.55 * age)
		var lean := float((i * 37) % 7 - 3) * 0.8
		c.draw_line(Vector2(px + lean, y - 34), Vector2(px, y - 2), col, 3.5 if latest else 3.0, true)
		c.draw_line(Vector2(px + lean - 4, y - 34), Vector2(px + lean + 4, y - 35), col, 2.0, true)
	# price labels above the ticks, newest first, skipping any that would collide
	var placed: Array = []
	for k in n:
		var i := n - 1 - k
		var px: float = sx.call(float(obs[i].p))
		var ok := true
		for q in placed:
			if absf(float(q) - px) < 62.0:
				ok = false
		if not ok:
			continue
		placed.append(px)
		var latest := i == n - 1
		var lx := clampf(px - 40.0, 0.0, c.size.x - 80.0)
		c.draw_string(Palette.font_hand, Vector2(lx, y - 42), Palette.money_str(int(obs[i].p)), HORIZONTAL_ALIGNMENT_CENTER, 80, 23, RED_PEN if latest else BLUE_PEN)

# ============================================================================================
# SETS
# ============================================================================================
## ItemDB.set_progress, except for the Larkspur set (rw7): owned = the pieces the player can call "Mine"
## (larkspur.gd player_view), check = pieces in stock nobody has looked at yet ("real?", genuine or copy).
func _set_prog(sid: String) -> Dictionary:
	var prog := ItemDB.set_progress(sid)
	if sid != "larkspur":
		return prog
	var LK = GameState.lark()
	var owned: Array = []
	var check: Array = []
	for pid in prog.owned + prog.missing:
		var m := str(LK.player_view(str(pid)).mark)
		if m == "mine":
			owned.append(pid)
		elif m == "real?":
			check.append(pid)
	var out := prog.duplicate()
	out["owned"] = owned
	out["check_ids"] = check
	out["check"] = check.size()
	out["count"] = owned.size()
	out["complete"] = owned.size() >= int(prog.total)
	return out

func _set_ids() -> Array:
	var ids: Array = ItemDB.sets().keys()
	ids.sort_custom(func(a, b):
		if a == "larkspur": return true
		if b == "larkspur": return false
		var pa: Dictionary = ItemDB.set_progress(a)
		var pb: Dictionary = ItemDB.set_progress(b)
		if pa.count != pb.count: return pa.count > pb.count
		return str(a) < str(b))
	return ids

func _left_sets(root: Control) -> void:
	var ids := _set_ids()
	var done := 0
	for s in ids:
		if _set_prog(s).complete:
			done += 1
	_header(root, "Sets & Collections", "%d of %d complete · whole sets sell for far more" % [done, ids.size()])
	if sel_set == "" or not ids.has(sel_set):
		sel_set = ids[0] if not ids.is_empty() else ""
	_left_scroll = _scroller(root, Rect2(24, 106, 480, 514))
	for sid in ids:
		_left_scroll.add_row(_set_row(sid), select_set.bind(sid))

func _set_row(sid: String) -> Control:
	var sd := ItemDB.get_set(sid)
	var prog := _set_prog(sid)
	var r := _row(88, sid)
	var star := sid == "larkspur"
	var nl := _hand(str(sd.name), 28, Palette.PLUM if star else Palette.INK)
	nl.position = Vector2(14 + (30 if star else 0), 4)
	r.add_child(nl)
	var pieces: Array = sd.pieces
	r.draw.connect(func():
		if star:
			PIcons.draw(r, "star", Vector2(24, 25), 24, Palette.BRASS)
		# progress pips: little boxes, ticked when owned
		for i in pieces.size():
			var bx := Vector2(16 + i * 36, 48)
			r.draw_rect(Rect2(bx, Vector2(27, 27)), Color(Palette.INK, 0.6), false, 2.0)
			if prog.owned.has(pieces[i]):
				r.draw_polyline(PackedVector2Array([bx + Vector2(4, 13), bx + Vector2(11, 21), bx + Vector2(25, 2)]), Palette.MONEY, 3.5, true)
			elif (prog.get("check_ids", []) as Array).has(pieces[i]):
				# rw7: in stock, not checked: a pencilled "?" instead of a tick
				r.draw_string(Palette.font_hand, bx + Vector2(0, 24), "?", HORIZONTAL_ALIGNMENT_CENTER, 27, 28, Palette.BRASS.darkened(0.3))
		var txt := "complete!" if prog.complete else "%d of %d" % [prog.count, prog.total]
		r.draw_string(Palette.font_hand, Vector2(26 + pieces.size() * 36, 71), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Palette.ink(Palette.MONEY) if prog.complete else PENCIL)
		r.draw_string(Palette.font_hand, Vector2(r.size.x - 110, 71), "×%.1f" % float(sd.multiplier), HORIZONTAL_ALIGNMENT_RIGHT, 100, 25, Palette.ink(Palette.TEAL)))
	return r

func _right_sets(root: Control) -> void:
	_right_scroll = null
	if sel_set == "":
		return
	var sd := ItemDB.get_set(sel_set)
	var prog := ItemDB.set_progress(sel_set)
	var sc = _scroller(root, Rect2(26, 8, 484, 620))
	_right_scroll = sc
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 0)
	head.add_child(_wrap_hand(str(sd.name), 470, 38, Palette.PLUM if sel_set == "larkspur" else Palette.INK))
	head.add_child(_wrap_hand("%s  ·  %d pieces" % [sd.maker, sd.pieces.size()], 470, 24, PENCIL))
	sc.add_row(head)
	sc.add_spacer(6)
	# the pieces, big: owned ones as they really are, missing ones as pencil silhouettes
	var pieces: Array = sd.pieces
	var row: HBoxContainer = null
	# rw7: the Larkspur boxes tick from the registry and what you can tell yourself: a piece in your
	# stock you haven't had looked at gets a "?", real or not (the notebook doesn't know better than you)
	var tally := _set_prog(sel_set)
	for i in pieces.size():
		if i % 3 == 0:
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			sc.add_row(row)
		if sel_set == "larkspur":
			var v: Dictionary = GameState.lark().player_view(str(pieces[i]))
			row.add_child(_piece_card(str(pieces[i]), str(v.mark) != "", i, v))
		else:
			row.add_child(_piece_card(str(pieces[i]), prog.owned.has(pieces[i]), i))
	var free := (3 - pieces.size() % 3) % 3
	if free > 0 and row != null:
		row.add_child(_set_tally(sd, tally, free * 158.0 - 8.0))
	sc.add_spacer(8)
	if sel_set == "larkspur":
		# rw7: the registry, piece by piece: where each one is, in Rosalind's pencil or your pen
		sc.add_row(_section("Where each piece is"))
		for pid in pieces:
			sc.add_row(_lark_row(str(pid)))
		# rw9: the side hunt for Agnes Thorne's sketchbook (Vivian would trade a piece for it)
		var hunt: String = LK_VH().hunt_line()
		if hunt != "":
			sc.add_row(_wrap_hand(hunt, 450, 21, Palette.PLUM))
		sc.add_row(_wrap_hand("Pencil: Rosalind's notes and hearsay.  Ink: what I've seen myself. One of each in the world.", 450, 21, PENCIL))
		# rw22: Agnes's charger, from the riverbank (autoload/riverbank.gd trail_line): the trail in a line once
		# it's begun, the way the bank's card and the trip card tell it; nothing before the first shard. Pencil while
		# it's a trail (hearsay, a diary, a kiln book), ink once you've had the charger in your hands (the legend above)
		var cg_line: String = RiverbankRules.trail_line()
		if cg_line != "":
			sc.add_row(_section("Agnes's charger"))
			sc.add_row(_wrap_hand(cg_line, 450, 22, PENCIL if RiverbankRules.cg_stage() < 6 else BLUE_PEN))
		sc.add_spacer(10)
	sc.add_row(_set_slip(sd, tally))
	# the set's story and where to look
	sc.add_row(_section("About the set"))
	sc.add_row(_wrap_hand(str(sd.get("blurb", "")), 450, 24, Color("#5e4a3c")))
	if str(sd.get("hint", "")) != "":
		sc.add_row(_section("Where to look"))
		sc.add_row(_wrap_hand(str(sd.hint), 450, 24, BLUE_PEN))
	# prices noted for individual pieces
	var lines: Array = []
	for pid in pieces:
		var pr := ItemDB.price_range(str(pid))
		if pr.y > 0:
			var nseen: int = GameState.notebook.get(pid, {}).get("seen_prices", []).size()
			var rng_t := Palette.money_str(pr.x) if pr.x == pr.y else "%s – %s" % [Palette.money_str(pr.x), Palette.money_str(pr.y)]
			lines.append("%s:  %s  (%d×)" % [_short_piece_name(str(pid)), rng_t, nseen])
	sc.add_row(_section("Prices I've noted"))
	if lines.is_empty():
		sc.add_row(_wrap_hand("Not one price yet for any piece. Ask around.", 450, 24, PENCIL))
	for l in lines:
		sc.add_row(_wrap_hand("•  " + l, 450, 24, Palette.INK))
	sc.add_spacer(30)

func LK_VH() -> GDScript:
	return GameState.lark().chains().vivian()

## One Larkspur piece in the registry (autoload/larkspur.gd): its name, a stamp for its state and the
## last known holder, in Rosalind's pencil (unknown / rumoured) or your blue pen (seen, yours, elsewhere).
func _lark_row(id: String) -> Control:
	var LK = GameState.lark()
	var st: String = LK.state(id)
	var rosalind: bool = LK.note_hand(id) == "rosalind"
	# what you can tell: "Mine" only for a piece the story or an appraisal vouches for; an unchecked piece in
	# your stock reads "real?" in pencil whether it's genuine or a copy
	var line: String = LK.note_line(id)
	var col := PENCIL if rosalind else BLUE_PEN
	var sl: String = LK.stamp_label(id)
	var stamp_col: Color = {"No trace": Color(PENCIL, 0.7), "Rumoured": Palette.BRASS.darkened(0.15), "Found it": Palette.TEAL,
		"Mine": Palette.MONEY, "Real?": Palette.BRASS.darkened(0.3), "Elsewhere": RED_PEN}.get(sl, PENCIL)
	var stamp: String = sl.to_upper()
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 0)
	c.custom_minimum_size = Vector2(470, 0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := Control.new()
	head.custom_minimum_size = Vector2(470, 36)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_l := _hand(str(LK.SHORT[id]), 27, Palette.INK)
	name_l.position = Vector2(10, 0)
	head.add_child(name_l)
	c.add_child(head)
	var mc := MarginContainer.new()
	mc.add_theme_constant_override("margin_left", 22)
	mc.add_theme_constant_override("margin_bottom", 10)
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# rw8: a piece held elsewhere: where it may go next (pencil, once someone's said) and the way back
	# (red pen, with what it costs now)
	var chain: Array = LK.chains().notebook_lines(id)
	# rw9: Vivian's asks for a piece she holds (her price, then trade / wager / proof / partners)
	var asks: Array = chain[2] if chain.size() > 2 and chain[2] is Array else []
	if str(chain[0]) == "" and str(chain[1]) == "" and asks.is_empty():
		mc.add_child(_wrap_hand(line, 430, 23, col))
	else:
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(_wrap_hand(line, 430, 23, col))
		if str(chain[0]) != "":
			vb.add_child(_wrap_hand(str(chain[0]), 430, 21, PENCIL))
		if str(chain[1]) != "":
			vb.add_child(_wrap_hand(str(chain[1]), 430, 21, RED_PEN))
		for i in asks.size():
			vb.add_child(_wrap_hand(("" if i == 0 else "–  ") + str(asks[i]), 416 if i > 0 else 430, 20, RED_PEN if i == 0 else BLUE_PEN))
		mc.add_child(vb)
	c.add_child(mc)
	var fu: Font = Palette.font_ui_bold
	head.draw.connect(func():
		# the state as a little rubber stamp, right of the name
		var tw := fu.get_string_size(stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var r := Rect2(Vector2(452 - tw - 18, 6), Vector2(tw + 18, 26))
		head.draw_rect(r, Color(stamp_col, 0.1))
		head.draw_rect(r, Color(stamp_col, 0.85), false, 2.0)
		head.draw_string(fu, r.position + Vector2(9, 19), stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, stamp_col))
	c.draw.connect(func():
		# a dotted leader under the row
		var y := c.size.y - 4
		var x := 10.0
		while x < 452.0:
			c.draw_line(Vector2(x, y), Vector2(x + 4, y), Color(Palette.INK, 0.18), 1.0)
			x += 9.0)
	return c

## Big pencilled tally that fills the empty end of the last row of piece tiles: "2 of 5 · ×2.5".
func _set_tally(sd: Dictionary, prog: Dictionary, w: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 196)
	var mult := float(sd.multiplier)
	c.draw.connect(func():
		var fh: Font = Palette.font_hand
		var cx := w * 0.5
		var col := Palette.MONEY if prog.complete else PENCIL
		var big := "complete!" if prog.complete else "%d of %d" % [prog.count, prog.total]
		c.draw_string(fh, Vector2(0, 78), big, HORIZONTAL_ALIGNMENT_CENTER, w, 44 if w > 200 else 38, col)
		# a hand-drawn ring around the tally
		var rr := Vector2(minf(cx - 6, 130), 50)
		var pts := PackedVector2Array()
		for k in 41:
			var a := TAU * k / 40.0 - 0.3
			pts.append(Vector2(cx, 66) + Vector2(cos(a) * rr.x * (1.0 + 0.04 * sin(a * 3)), sin(a) * rr.y))
		c.draw_polyline(pts, Color(col, 0.55), 2.2, true)
		var sub := "×%.1f as a set" % mult
		c.draw_string(fh, Vector2(0, 150), sub, HORIZONTAL_ALIGNMENT_CENTER, w, 25, Palette.ink(Palette.TEAL))
		if int(prog.get("check", 0)) > 0:
			c.draw_string(fh, Vector2(0, 180), "%d to check" % int(prog.check), HORIZONTAL_ALIGNMENT_CENTER, w, 23, Palette.BRASS.darkened(0.25))
		elif not prog.complete:
			c.draw_string(fh, Vector2(0, 180), "%d still out there" % (prog.total - prog.count), HORIZONTAL_ALIGNMENT_CENTER, w, 23, RED_PEN))
	return c

## Ledger slip: guide (mint) vs. my pieces, one by one vs. as a set.
func _set_slip(sd: Dictionary, prog: Dictionary) -> Control:
	var slip := Control.new()
	var mult := float(sd.multiplier)
	var as_set := ItemDB.set_value(sel_set, prog.uids.values()) if prog.complete else 0
	var note := ""
	if prog.count == 0:
		note = "None yet. Keep an eye out — see below for where."
	elif not prog.complete:
		note = "Find the rest: the whole lot sells for ×%.1f." % mult
	elif prog.value_single < prog.guide_single * 0.9:
		note = "Mine are grimy & worn: clean & repair them first."
	else:
		note = "Complete and in fine shape. Sell them together!"
	var nl := _wrap_hand(note, 390, 23, Color("#5e4a3c"))
	nl.position = Vector2(56, 124)
	slip.add_child(nl)
	var h := 124.0 + nl.get_minimum_size().y + 14.0
	slip.custom_minimum_size = Vector2(470, h + 8)
	slip.draw.connect(func():
		var r := Rect2(8, 4, 452, h)
		slip.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(Palette.INK, 0.12))
		slip.draw_rect(r, Color("#fbf3dc"))
		slip.draw_line(Vector2(r.position.x + 38, r.position.y), Vector2(r.position.x + 38, r.end.y), Color(RED_PEN, 0.45), 1.5)
		var fh: Font = Palette.font_hand
		var c1 := 216.0
		var c2 := 336.0
		var y0 := r.position.y + 30
		slip.draw_string(fh, Vector2(c1 - 10, y0), "one by one", HORIZONTAL_ALIGNMENT_RIGHT, 120, 22, PENCIL)
		slip.draw_string(fh, Vector2(c2 - 20, y0), "as a set ×%.1f" % mult, HORIZONTAL_ALIGNMENT_RIGHT, 130, 22, PENCIL)
		slip.draw_line(Vector2(56, y0 + 9), Vector2(452, y0 + 9), Color(Palette.INK, 0.2), 1.0)
		var y1 := y0 + 38
		slip.draw_string(fh, Vector2(56, y1), "Guide (mint)", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Palette.INK)
		slip.draw_string(fh, Vector2(c1, y1), Palette.money_str(prog.guide_single), HORIZONTAL_ALIGNMENT_RIGHT, 110, 26, Palette.INK)
		slip.draw_string(fh, Vector2(c2, y1), Palette.money_str(prog.value_complete), HORIZONTAL_ALIGNMENT_RIGHT, 110, 26, Palette.INK)
		var y2 := y1 + 36
		slip.draw_string(fh, Vector2(56, y2), "Mine (%d of %d)" % [prog.count, prog.total], HORIZONTAL_ALIGNMENT_LEFT, -1, 25, BLUE_PEN)
		slip.draw_string(fh, Vector2(c1, y2), Palette.money_str(prog.value_single) if prog.count > 0 else "—", HORIZONTAL_ALIGNMENT_RIGHT, 110, 26, BLUE_PEN)
		var set_txt := Palette.money_str(as_set) if prog.complete else "%d to find" % (prog.total - prog.count)
		slip.draw_string(fh, Vector2(c2, y2), set_txt, HORIZONTAL_ALIGNMENT_RIGHT, 110, 26 if prog.complete else 24, Palette.ink(Palette.MONEY) if prog.complete else PENCIL))
	return slip

func _short_piece_name(id: String) -> String:
	var short := str(ItemDB.get_def(id).name)
	for pre in ["Larkspur 'Falls' ", "Larkspur ", "Hollis Bluebird ", "Odette ", "Meadowlark ", "Marguerite ", "Ridgeway ", "Whirligig ", "Postcard: "]:
		short = short.trim_prefix(pre)
	return short

## view: a Larkspur piece's player_view (larkspur.gd): its instance and mark ("mine" ticks, "real?" gets a "?").
func _piece_card(id: String, owned: bool, i: int, view := {}) -> Control:
	var c := Control.new()
	var W := 150.0
	c.custom_minimum_size = Vector2(W, 196)
	var art := _thumb(id, 256, 124)
	art.position = Vector2((W - 124) * 0.5, 12)
	if not owned:
		# pencil silhouette of the missing piece
		art.modulate = Color(0.32, 0.25, 0.2, 0.3)
	else:
		# show the piece you actually own, grime, chips and all
		var uid := str(ItemDB.set_progress(sel_set).uids.get(id, ""))
		var inst: Dictionary = view.get("inst", {}) if not view.is_empty() else (GameState.get_item(uid) if uid != "" else {})
		if not inst.is_empty():
			ItemDB.apply_look(art, inst)
	c.add_child(art)
	var short := _short_piece_name(id)
	var fs := 23
	while fs > 20 and Palette.font_hand.get_string_size(short, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > W * 1.85:
		fs -= 1
	var nm := _wrap_hand(short, W - 4, fs, Palette.INK if owned else PENCIL)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.position = Vector2(2, 142)
	nm.size = Vector2(W - 4, 54)
	nm.add_theme_constant_override("line_spacing", -7)
	c.add_child(nm)
	var rot := (float((i * 37) % 7) - 3.0) * 0.006
	c.draw.connect(func():
		c.draw_set_transform(Vector2(W * 0.5, 74), rot, Vector2.ONE)
		var r := Rect2(-W * 0.5 + 4, -68, W - 8, 136)
		if owned:
			c.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(Palette.INK, 0.12))
			c.draw_rect(r, Color("#fdfaf2"))
			c.draw_rect(r, Color(Palette.INK, 0.35), false, 1.5)
		else:
			# dashed pencil outline
			var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
			for k in 4:
				var a: Vector2 = corners[k]
				var b: Vector2 = corners[(k + 1) % 4]
				c.draw_dashed_line(a, b, Color(PENCIL, 0.55), 2.0, 8.0)
		c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		if owned and str(view.get("mark", "mine")) == "real?":
			# in your stock, not checked: a pencilled question mark, not a tick
			c.draw_circle(Vector2(W - 14, 12), 15, Palette.PAPER_LIGHT)
			c.draw_arc(Vector2(W - 14, 12), 15, 0, TAU, 28, Palette.BRASS.darkened(0.25), 2.5, true)
			c.draw_string(Palette.font_ui_bold, Vector2(W - 29, 21), "?", HORIZONTAL_ALIGNMENT_CENTER, 30, 24, Palette.BRASS.darkened(0.3))
		elif owned:
			c.draw_circle(Vector2(W - 14, 12), 15, Palette.MONEY)
			c.draw_polyline(PackedVector2Array([Vector2(W - 21, 12), Vector2(W - 16, 18), Vector2(W - 6, 6)]), Palette.PAPER_LIGHT, 3.0, true)
		else:
			c.draw_string(Palette.font_hand, Vector2(W * 0.5 - 20, 92), "?", HORIZONTAL_ALIGNMENT_CENTER, 40, 52, Color(PENCIL, 0.75)))
	# the art sits above the card background
	c.move_child(art, -1)
	return c

# ============================================================================================
# CUSTOMERS ("Folks")
# ============================================================================================
const PLACEHOLDER_IDS := ["_ph1", "_ph2", "_ph3"]

func _customer_list() -> Array:
	var out: Array = []
	for cid in GameState.customers.keys():
		var st: Dictionary = GameState.customers[cid] if typeof(GameState.customers[cid]) == TYPE_DICTIONARY else {}
		var d: Dictionary = _cust_defs.get(str(cid), {})
		var pf: Dictionary = Folks.profile(str(cid))
		var favs = d.get("favorites", d.get("favourites", d.get("categories", pf.get("fav", []))))
		out.append({"id": str(cid), "name": str(d.get("name", pf.name)),
			"who": str(d.get("who", d.get("occupation", pf.get("who", "")))),
			"note": str(d.get("note", d.get("blurb", d.get("bio", pf.get("note", ""))))),
			"fav": favs if typeof(favs) == TYPE_ARRAY else [], "traits": d.get("traits", []),
			"look": d.get("look", pf.look), "budget": int(d.get("budget", pf.get("budget", 1))),
			"budget_txt": str(pf.get("budget_txt", "")), "seen": str(pf.get("seen", "")),
			"purchases": int(st.get("purchases", 0)), "visits": int(st.get("visits", 0)), "last_visit": int(st.get("last_visit", -1)),
			"bought": st.get("bought", st.get("history", [])),
			"regular": bool(st.get("regular", false)), "request": st.get("request", null), "placeholder": false})
		# Dot's sales aren't in those two counts (pieces sold together are one purchase)
		out[-1].purchases = maxi(out[-1].purchases, _sales(out[-1]).filter(func(b): return not bool(b.get("with", false))).size())
		out[-1].visits = maxi(out[-1].visits, _days_in(out[-1]).size())
	out.sort_custom(func(a, b):
		if a.regular != b.regular: return a.regular
		return a.purchases > b.purchases)
	if out.size() < 6:
		for pid in PLACEHOLDER_IDS:
			var pf: Dictionary = Folks.profile(pid)
			out.append({"id": pid, "name": pf.name, "who": pf.who, "note": pf.note, "fav": pf.fav, "traits": [],
				"look": pf.look, "budget": 0, "budget_txt": pf.budget_txt, "seen": pf.seen, "purchases": 0, "visits": 2,
				"bought": [], "regular": false, "request": null, "placeholder": true})
	return out

## Items a customer bought from the booth. Uses GameState.customers[cid].bought when the booth
## records it; otherwise the notebook "remembers" plausible pieces from their favourite categories.
func _bought_items(c: Dictionary) -> Array:
	var out: Array = []
	var b = c.get("bought", [])
	if typeof(b) == TYPE_ARRAY:
		for x in b:
			var id := str(x.get("id", "")) if typeof(x) == TYPE_DICTIONARY else str(x)
			if not ItemDB.get_def(id).is_empty():
				out.append({"id": id, "price": int(x.get("price", 0)) if typeof(x) == TYPE_DICTIONARY else 0,
					"day": int(x.get("day", 0)) if typeof(x) == TYPE_DICTIONARY else 0})
	if not out.is_empty() or c.get("placeholder", false):
		return out
	var pool: Array = []
	var owned := {}
	for it in GameState.inventory:
		owned[str(it.get("id", ""))] = true
	for f in c.get("fav", []):
		for id in ItemDB.ids_in_category(str(f)):
			# never "remember" selling a piece that is still on your shelves, or a Larkspur piece
			if owned.has(id) or str(ItemDB.get_def(id).get("set_id", "")) == "larkspur":
				continue
			if int(ItemDB.get_def(id).rarity) <= 2 + int(c.get("budget", 1)):
				pool.append(id)
	if pool.is_empty():
		return out
	var h: int = Folks._hash(str(c.id))
	for i in mini(int(c.purchases), 4):
		var id: String = pool[(h + i * 7919) % pool.size()]
		if out.any(func(o): return o.id == id):
			id = pool[(h + i * 7919 + 1) % pool.size()]
		var g := ItemDB.guide_range(id)
		out.append({"id": id, "price": int(round((g.x + g.y) * 0.5 / 5.0)) * 5})
	return out

## The days they bought something, the earliest first (pieces Dot sold them too).
func _days_bought(c: Dictionary) -> Array:
	var days: Array = []
	for b in _sales(c):
		var d := int(b.get("day", 0))
		if d > 0 and not days.has(d):
			days.append(d)
	days.sort()
	return days

## Every day we know they were in: those, and the last time they came by. (The other visits are only counted.)
func _days_in(c: Dictionary) -> Array:
	var days := _days_bought(c)
	var last := int(c.get("last_visit", -1))
	if last > 0 and not days.has(last):
		days.append(last)
		days.sort()
	return days

func _sales(c: Dictionary) -> Array:
	var b = c.get("bought", [])
	return b.filter(func(x): return typeof(x) == TYPE_DICTIONARY) if typeof(b) == TYPE_ARRAY else []

func _left_customers(root: Control) -> void:
	var list := _customer_list()
	var ph: bool = not list.is_empty() and list[0].get("placeholder", false)
	_header(root, "Folks & Regulars", "people I've sold to — and what they're after" if not ph else "nobody regular yet · faces I keep seeing")
	if sel_customer == "" or not list.any(func(c): return c.id == sel_customer):
		sel_customer = list[0].id if not list.is_empty() else ""
	_left_scroll = _scroller(root, Rect2(24, 106, 480, 514))
	var real := false
	for c in list:
		if c.get("placeholder", false) and real:
			real = false
			var sep := Control.new()
			sep.custom_minimum_size = Vector2(440, 46)
			var sl := _hand("~ faces I keep seeing ~", 24, PENCIL)
			sl.position = Vector2(120, 10)
			sep.add_child(sl)
			_left_scroll.add_row(sep)
		elif not c.get("placeholder", false):
			real = true
		_left_scroll.add_row(_customer_row(c), select_customer.bind(c.id))

func _portrait_photo(c: Dictionary, sz: float, rot: float, tape: bool) -> Control:
	## A taped-in instant photo (inked portrait) or a pencil sketch straight on the page (placeholder).
	var ph: bool = c.get("placeholder", false)
	var look: Dictionary = c.get("look", {})
	var pc := Control.new()
	var border := 0.0 if ph else sz * 0.06
	var w := sz + border * 2
	var h := sz + border * (2.0 if ph else 4.2)
	pc.custom_minimum_size = Vector2(w, h)
	pc.size = Vector2(w, h)
	pc.pivot_offset = Vector2(w, h) * 0.5
	pc.rotation = rot
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.draw.connect(func():
		if ph:
			# rough pencil frame, smudged corners
			var rr := Rect2(0, 0, w, h)
			for k in 2:
				var j := k * 1.6
				var pts := PackedVector2Array([rr.position + Vector2(-2 + j, j), Vector2(rr.end.x + 3 - j, j - 1), rr.end + Vector2(j - 1, 2 - j), Vector2(-1 + j, rr.end.y + 1 + j), rr.position + Vector2(-2 + j, j)])
				pc.draw_polyline(pts, Color(PENCIL, 0.45 - k * 0.15), 1.6, true)
			Folks.draw_portrait(pc, Rect2(Vector2.ZERO, Vector2(sz, sz)), look, true)
		else:
			pc.draw_rect(Rect2(4, 6, w, h), Color(Palette.INK, 0.22))
			pc.draw_rect(Rect2(0, 0, w, h), Color("#fdfaf2"))
			pc.draw_rect(Rect2(0, 0, w, h), Color(Palette.INK, 0.25), false, 1.2)
			Folks.draw_portrait(pc, Rect2(Vector2(border, border), Vector2(sz, sz)), look, false)
			pc.draw_rect(Rect2(Vector2(border, border), Vector2(sz, sz)), Color(Palette.INK, 0.55), false, 1.5)
		if tape:
			for p in [Vector2(w * 0.5, -4)]:
				pc.draw_set_transform(p, -0.06, Vector2.ONE)
				pc.draw_rect(Rect2(-34, -11, 68, 24), Color(0.96, 0.92, 0.76, 0.8))
				pc.draw_rect(Rect2(-34, -11, 68, 24), Color(0.6, 0.5, 0.3, 0.2), false, 1.0)
				pc.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE))
	return pc

func _customer_row(c: Dictionary) -> Control:
	var r := _row(84, c.id)
	var ph: bool = c.get("placeholder", false)
	var photo := _portrait_photo(c, 62, -0.05 + float(Folks._hash(str(c.id)) % 5) * 0.025, false)
	photo.position = Vector2(8, 4) if not ph else Vector2(12, 10)
	r.add_child(photo)
	var nl := _hand(str(c.name), 26, PENCIL if ph else Palette.INK)
	nl.position = Vector2(88, 6)
	nl.size = Vector2(310 if c.get("regular", false) else 360, 34)
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	r.add_child(nl)
	var sub := ""
	if ph:
		sub = str(c.get("who", "pencilled in · not a customer yet"))
	else:
		sub = "%d purchase%s" % [c.purchases, "" if c.purchases == 1 else "s"]
		if c.request != null and typeof(c.request) == TYPE_DICTIONARY:
			sub += "  ·  wants something!"
		elif str(c.get("who", "")) != "":
			sub += "  ·  " + str(c.who).get_slice(" ·", 0)
	var s := _hand(sub, 24, Color(RED_PEN, 0.9) if (not ph and c.request != null) else PENCIL)
	s.position = Vector2(90, 44)
	s.size = Vector2(350, 30)
	s.clip_text = true
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	r.add_child(s)
	if c.get("regular", false):
		r.draw.connect(func(): _draw_stamp(r, Vector2(412, 24), "REGULAR", 0.78))
	return r

func _draw_stamp(ci: CanvasItem, c: Vector2, text: String, s: float) -> void:
	ci.draw_set_transform(c, -0.14, Vector2(s, s))
	var w := Palette.font_ui_black.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 20
	var col := Color(RED_PEN, 0.8)
	ci.draw_rect(Rect2(-w / 2, -16, w, 32), col, false, 3.0)
	ci.draw_rect(Rect2(-w / 2 + 4, -12, w - 8, 24), Color(col, 0.4), false, 1.0)
	ci.draw_string(Palette.font_ui_black, Vector2(-w / 2 + 10, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
	ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _right_customers(root: Control) -> void:
	_right_scroll = null
	var list := _customer_list()
	var c: Dictionary = {}
	for x in list:
		if x.id == sel_customer:
			c = x
	if c.is_empty():
		return
	var sc = _scroller(root, Rect2(26, 10, 484, 616))
	_right_scroll = sc
	var ph: bool = c.get("placeholder", false)
	# --- header: photo + name ----------------------------------------------------------------------
	var top := Control.new()
	top.custom_minimum_size = Vector2(470, 204)
	var photo := _portrait_photo(c, 160 if not ph else 176, -0.04 if not ph else 0.0, not ph)
	photo.position = Vector2(12, 14) if not ph else Vector2(14, 10)
	top.add_child(photo)
	var col := VBoxContainer.new()
	col.position = Vector2(206, 8)
	col.add_theme_constant_override("separation", 0)
	col.add_child(_wrap_hand(str(c.name), 262, 34 if str(c.name).length() < 16 else 29, PENCIL if ph else Palette.INK))
	if str(c.get("who", "")) != "":
		col.add_child(_wrap_hand(str(c.who), 262, 24, PENCIL))
	var meta := "sketched from memory" if ph else "%d purchase%s · %d visit%s" % [c.purchases, "" if c.purchases == 1 else "s", c.visits, "" if c.visits == 1 else "s"]
	col.add_child(_wrap_hand(meta, 262, 24, BLUE_PEN if not ph else PENCIL))
	top.add_child(col)
	if c.get("regular", false):
		top.draw.connect(func(): _draw_stamp(top, Vector2(392, 176), "REGULAR", 1.15))
	sc.add_row(top)
	# --- request: a sticky note --------------------------------------------------------------------
	var req = c.get("request", null)
	if req != null and typeof(req) == TYPE_DICTIONARY and not req.is_empty():
		sc.add_row(_sticky_request(req))
	if not ph and not _days_in(c).is_empty():
		sc.add_row(_section("Visits  (the days I noted)"))
		sc.add_row(_visits_row(_days_in(c).slice(-8), _days_bought(c)))
	# --- likes + budget ----------------------------------------------------------------------------
	sc.add_row(_section("Likes" if not ph else "Seemed to like"))
	var favs: Array = c.get("fav", [])
	var chips := HFlowContainer.new()
	chips.custom_minimum_size = Vector2(460, 0)
	chips.add_theme_constant_override("h_separation", 10)
	chips.add_theme_constant_override("v_separation", 8)
	for f in favs:
		chips.add_child(_chip(ItemDB.category_label(str(f)) + ("?" if ph else "")))
	if favs.is_empty():
		chips.add_child(_chip("still finding out"))
	sc.add_row(chips)
	if str(c.get("seen", "")) != "":
		sc.add_row(_wrap_hand("Eyes on: " + str(c.seen), 450, 24, Color("#5e4a3c")))
	sc.add_row(_budget_row(int(c.get("budget", 0)), str(c.get("budget_txt", ""))))
	# --- visits -----------------------------------------------------------------------------------
	if not ph:
		var bought := _bought_items(c)
		if not bought.is_empty():
			sc.add_row(_section("Bought from me"))
			sc.add_row(_bought_block(c, bought))
	# --- notes -------------------------------------------------------------------------------------
	var note := str(c.get("note", ""))
	if note != "":
		sc.add_row(_section("Notes"))
		sc.add_row(_wrap_hand(note, 450, 25, Color("#5e4a3c")))
	var traits: Array = c.get("traits", [])
	for t in traits:
		var tt := str(t)
		if typeof(t) == TYPE_DICTIONARY:
			tt = str(t.get("name", t.get("id", "")))
		sc.add_row(_tell_row(tt.replace("_", " ").capitalize() if tt == tt.to_lower() else tt, true))
	if ph:
		sc.add_spacer(6)
		sc.add_row(_wrap_hand("Sell to someone a couple of times and they'll start coming back. Their likes and requests get written here.", 450, 24, PENCIL))
	sc.add_spacer(20)

func _sticky_request(req: Dictionary) -> Control:
	var rtxt := str(req.get("text", req.get("desc", "")))
	if rtxt == "":
		var bits: Array = []
		if req.has("id"):
			bits.append(str(ItemDB.get_def(str(req.id)).get("name", req.id)))
		if req.has("category"):
			bits.append(ItemDB.category_label(str(req.category)))
		if req.has("min_condition"):
			bits.append("condition %d+" % int(req.min_condition))
		rtxt = ", ".join(bits)
	var reward := int(req.get("reward", 0))
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(470, 124)
	var note := Control.new()
	note.position = Vector2(24, 6)
	note.size = Vector2(420, 112)
	note.pivot_offset = note.size * 0.5
	note.rotation = 0.018
	note.draw.connect(func():
		note.draw_rect(Rect2(5, 7, 420, 112), Color(Palette.INK, 0.18))
		note.draw_rect(Rect2(0, 0, 420, 112), Color("#f7e08a"))
		note.draw_rect(Rect2(0, 0, 420, 30), Color("#efd26e"))
		note.draw_string(Palette.font_hand, Vector2(16, 23), "LOOKING FOR", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(RED_PEN, 0.9))
		if reward > 0:
			note.draw_string(Palette.font_hand, Vector2(220, 23), "will pay %s" % Palette.money_str(reward), HORIZONTAL_ALIGNMENT_RIGHT, 190, 23, Palette.ink(Palette.MONEY)))
	var l := _wrap_hand(rtxt, 390, 27, Palette.INK)
	l.position = Vector2(16, 36)
	note.add_child(l)
	holder.add_child(note)
	return holder

func _budget_row(level: int, txt: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(470, 40)
	var l := _wrap_hand(txt if txt != "" else "Haven't seen them spend yet.", 326, 23, PENCIL)
	l.position = Vector2(136, 4)
	c.add_child(l)
	c.custom_minimum_size.y = maxf(42.0, l.get_minimum_size().y + 10)
	c.draw.connect(func():
		c.draw_string(Palette.font_hand, Vector2(6, 28), "Spends", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Palette.INK)
		for i in 3:
			var on := i < level
			c.draw_string(Palette.font_hand, Vector2(74 + i * 17, 29), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Palette.ink(Palette.MONEY) if on else Color(PENCIL, 0.3)))
	return c

func _visits_row(days: Array, days_bought: Array) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(470, 100)
	c.draw.connect(func():
		var n := days.size()
		for i in n:
			var p := Vector2(8 + i * 57, 4)
			var bought := days_bought.has(days[i])
			# little torn calendar leaf
			c.draw_rect(Rect2(p + Vector2(2, 3), Vector2(50, 56)), Color(Palette.INK, 0.12))
			c.draw_rect(Rect2(p, Vector2(50, 56)), Color("#fdfaf2"))
			c.draw_rect(Rect2(p, Vector2(50, 10)), Color(RED_PEN, 0.6))
			c.draw_rect(Rect2(p, Vector2(50, 56)), Color(Palette.INK, 0.5), false, 1.5)
			c.draw_string(Palette.font_hand, p + Vector2(0, 45), str(days[i]), HORIZONTAL_ALIGNMENT_CENTER, 50, 28, Palette.INK)
			if bought:
				c.draw_arc(p + Vector2(25, 34), 25, 0, TAU, 22, Color(Palette.MONEY, 0.85), 2.6, true)
		c.draw_arc(Vector2(18, 84), 9, 0, TAU, 14, Color(Palette.MONEY, 0.85), 2.2, true)
		c.draw_string(Palette.font_hand, Vector2(34, 92), "= bought something that day", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PENCIL))
	return c

func _bought_block(c: Dictionary, bought: Array) -> Control:
	var blk := Control.new()
	var cols := 4
	var rows := int(ceil(bought.size() / float(cols)))
	var lines := mini(bought.size(), 6)
	var rh := 150.0 + lines * 30.0
	var gy := rows * 112.0 + 14.0
	blk.custom_minimum_size = Vector2(470, gy + rh + 16.0)
	for i in bought.size():
		var cell := Control.new()
		cell.position = Vector2(4 + (i % cols) * 112, 4 + (i / cols) * 112)
		cell.size = Vector2(104, 104)
		cell.draw.connect(func():
			cell.draw_rect(Rect2(0, 0, 104, 104), Color(1, 1, 1, 0.4))
			cell.draw_rect(Rect2(0, 0, 104, 104), Color(Palette.INK, 0.3), false, 1.2))
		var th := _thumb(str(bought[i].id), 128, 86)
		th.position = Vector2(9, 4)
		cell.add_child(th)
		var pl := _hand(Palette.money_str(int(bought[i].price)) if int(bought[i].price) > 0 else "", 22, BLUE_PEN)
		pl.position = Vector2(6, 74)
		cell.add_child(pl)
		blk.add_child(cell)
	# taped-in receipt for the latest sales
	var rc := Control.new()
	rc.position = Vector2(44, gy)
	rc.size = Vector2(384, rh)
	rc.pivot_offset = rc.size * 0.5
	rc.rotation = -0.025
	var days := bought.slice(-lines).map(func(b): return int(b.get("day", 0))).filter(func(d): return d > 0)
	var when := ""
	if not days.is_empty():
		when = "  ·  Day %d" % days[-1] if days[0] == days[-1] else "  ·  Days %d – %d" % [days[0], days[-1]]
	rc.draw.connect(func():
		var w := 384.0
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(w, 0)])
		var k := 0
		var x := w
		while x > 0:
			x -= 10.0
			pts.append(Vector2(maxf(x, 0.0), rh - (6.0 if k % 2 == 0 else 0.0)))
			k += 1
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + Vector2(4, 5))
		rc.draw_colored_polygon(sh, Color(Palette.INK, 0.16))
		rc.draw_colored_polygon(pts, Color("#fcfaf3"))
		var f: Font = Palette.font_ui_bold
		rc.draw_string(f, Vector2(0, 26), "THE MAGPIE'S NEST", HORIZONTAL_ALIGNMENT_CENTER, w, 20, Palette.INK_SOFT)
		rc.draw_string(Palette.font_ui, Vector2(0, 48), "Booth 14" + when, HORIZONTAL_ALIGNMENT_CENTER, w, 18, Palette.INK_SOFT)
		rc.draw_dashed_line(Vector2(12, 62), Vector2(w - 12, 62), Color(Palette.INK, 0.35), 1.2, 4.0)
		var total := 0
		var y := 90.0
		for j in lines:
			var it: Dictionary = bought[bought.size() - 1 - j]
			var nm := str(ItemDB.get_def(str(it.id)).name)
			var fs := 19
			while fs > 16 and Palette.font_ui.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 280.0:
				fs -= 1
			rc.draw_string(Palette.font_ui, Vector2(12, y), nm, HORIZONTAL_ALIGNMENT_LEFT, 284, fs, Palette.INK)
			rc.draw_string(Palette.font_ui, Vector2(w - 84, y), Palette.money_str(int(it.price)), HORIZONTAL_ALIGNMENT_RIGHT, 72, 19, Palette.INK)
			total += int(it.price)
			y += 30.0
		rc.draw_dashed_line(Vector2(12, y - 14), Vector2(w - 12, y - 14), Color(Palette.INK, 0.35), 1.2, 4.0)
		rc.draw_string(f, Vector2(12, y + 10), "TOTAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Palette.INK)
		rc.draw_string(f, Vector2(w - 104, y + 10), Palette.money_str(total), HORIZONTAL_ALIGNMENT_RIGHT, 92, 21, Palette.INK)
		rc.draw_string(Palette.font_hand, Vector2(0, y + 46), "thank you, %s!" % str(c.name), HORIZONTAL_ALIGNMENT_CENTER, w, 23, BLUE_PEN)
		# tape
		rc.draw_set_transform(Vector2(w * 0.5, -2), -0.09, Vector2.ONE)
		rc.draw_rect(Rect2(-36, -11, 72, 24), Color(0.96, 0.92, 0.76, 0.8))
		rc.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE))
	blk.add_child(rc)
	return blk

func _chip(t: String) -> Control:
	var c := Control.new()
	var w := Palette.font_hand.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 28
	c.custom_minimum_size = Vector2(w, 38)
	c.draw.connect(func():
		var pts := PackedVector2Array([Vector2(2, 4), Vector2(w - 3, 2), Vector2(w - 1, 34), Vector2(4, 36)])
		c.draw_colored_polygon(pts, Color(Palette.SAGE, 0.35))
		pts.append(pts[0])
		c.draw_polyline(pts, Color(Palette.INK, 0.5), 1.5, true)
		c.draw_string(Palette.font_hand, Vector2(14, 27), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Palette.INK))
	return c

# ============================================================================================
# NOTES (Rosalind's diary)
# ============================================================================================
func _diary_page(root: Control, side: int) -> void:
	var page: Dictionary = Diary.SPREADS[spread][side]
	var holder := Control.new()
	holder.size = root.size
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(holder)
	var y := 22.0
	if page.has("title"):
		var t := _hand(str(page.title), 40, Palette.PLUM)
		t.position = Vector2(36, 8)
		holder.add_child(t)
		y = 70.0
	for e in page.get("entries", []):
		if e.has("date"):
			var d := _hand(str(e.date), 26, RED_PEN)
			d.position = Vector2(40, y)
			holder.add_child(d)
			y += 34
		var body := _wrap_hand(str(e.text), 430, 25, Color("#3f3328"))
		body.position = Vector2(44, y)
		body.add_theme_constant_override("line_spacing", 4)
		holder.add_child(body)
		y += body.get_minimum_size().y + 18
	if page.has("sketch"):
		var sk := Control.new()
		sk.position = Vector2(0, 0)
		sk.size = root.size
		sk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sk.draw.connect(Diary.draw_sketch.bind(sk, str(page.sketch), maxf(y, 330.0)))
		holder.add_child(sk)
	# page number
	var pn := _hand(str(spread * 2 + side + 1), 22, PENCIL)
	pn.position = Vector2(root.size.x * 0.5 - 6, root.size.y - 40)
	holder.add_child(pn)
	# corner turn buttons
	if side == 1 and spread < Diary.SPREADS.size() - 1:
		_corner_button(root, "Next page", Vector2(root.size.x - 132, root.size.y - 96), 1)
	if side == 0 and spread > 0:
		_corner_button(root, "Previous page", Vector2(14, root.size.y - 96), -1)

func _corner_button(root: Control, txt: String, pos: Vector2, d: int) -> void:
	var b := Button.new()
	b.text = txt
	b.flat = true
	b.position = pos
	b.size = Vector2(118, 86)
	for s in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, Color(0, 0, 0, 0))
	b.draw.connect(func():
		# dog-eared corner with a hand-drawn arrow
		var w := b.size
		var fold: PackedVector2Array
		if d > 0:
			fold = PackedVector2Array([Vector2(w.x, w.y - 70), Vector2(w.x, w.y), Vector2(w.x - 70, w.y)])
		else:
			fold = PackedVector2Array([Vector2(0, w.y - 70), Vector2(70, w.y), Vector2(0, w.y)])
		b.draw_colored_polygon(fold, Palette.PAPER_DARK)
		var ol := fold.duplicate()
		ol.append(fold[0])
		b.draw_polyline(ol, Color(Palette.INK, 0.4), 1.5, true)
		var ax := w.x - 60.0 if d > 0 else 60.0
		var label := "more" if d > 0 else "back"
		b.draw_string(Palette.font_hand, Vector2(ax - 60 if d > 0 else ax - 40, w.y - 52), label, HORIZONTAL_ALIGNMENT_CENTER, 100, 22, PENCIL)
		var a0 := Vector2(ax - 24 * d, w.y - 36)
		var a1 := Vector2(ax + 18 * d, w.y - 36)
		b.draw_line(a0, a1, PENCIL, 3.0, true)
		b.draw_polyline(PackedVector2Array([a1 + Vector2(-10 * d, -8), a1, a1 + Vector2(-10 * d, 8)]), PENCIL, 3.0, true))
	b.pressed.connect(turn_spread.bind(d))
	root.add_child(b)

# ============================================================================================
# Tabs & back button
# ============================================================================================
func _build_tabs() -> void:
	for i in TABS.size():
		var b := Button.new()
		b.text = TABS[i].label
		b.flat = true
		b.position = Vector2(COVER.end.x - 14, TAB_Y0 + i * TAB_STEP)
		b.size = Vector2(100, TAB_H)
		for s in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(k, Color(0, 0, 0, 0))
		b.pressed.connect(open_tab.bind(i))
		stage.add_child(b)
		_tab_buttons.append(b)

func _update_tabs() -> void:
	book.queue_redraw()

## The system Back: as the Back button (rw12: back to the booth when that's where the notebook came from).
func on_back_request() -> bool:
	if Router.current_key == "notebook" and str(Router.params.get("back", "")) == "booth":
		Router.goto("booth")
		return true
	return false

func _build_back() -> void:
	var b := IconButton.make("back", "Back", 58)
	b.position = Vector2(8, 14)
	b.face_color = Palette.WOOD_DARK
	b.caption_color = Palette.PAPER
	# Settings stands under Back and moves with it
	var gear := SettingsGear.new()
	gear.position = Vector2(-5, 96)
	gear.custom_minimum_size = Vector2(84, 88)
	gear.show_caption = true
	gear.diameter = 58
	gear.face_color = Palette.WOOD_DARK
	gear.caption_color = Palette.PAPER
	b.add_child(gear)
	# rw12: opened from a friend's celebration card: Back returns there (the hub, or the booth)
	var back := "hub"
	if Router.current_key == "notebook" and str(Router.params.get("back", "")) in ["hub", "booth"]:
		back = str(Router.params.get("back"))
	b.pressed.connect(func(): Router.goto(back))
	add_child(b)
	ScreenFit.to_left(b)

# ============================================================================================
# Drawing: desk, cover, pages, tabs
# ============================================================================================
func _draw() -> void:
	# desk: warm walnut planks
	var vp := get_viewport_rect().size
	var r := Rect2(Vector2(-200, 0), Vector2(vp.x + 400, vp.y))
	draw_rect(r, Color("#5a3622"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var plank := 0
	var y := -20.0
	while y < vp.y:
		var h := 150.0 + rng.randf() * 40.0
		var col := Color("#6a4029") if plank % 2 == 0 else Color("#62391f")
		draw_rect(Rect2(-200, y, vp.x + 400, h), col)
		for g in 9:
			var gy := y + 10 + rng.randf() * (h - 20)
			var pts := PackedVector2Array()
			var ph := rng.randf() * TAU
			for k in 33:
				var x := -200.0 + (vp.x + 400.0) * k / 32.0
				pts.append(Vector2(x, gy + sin(ph + k * 0.45) * 3.0))
			draw_polyline(pts, Color(0.18, 0.1, 0.05, 0.18 + rng.randf() * 0.12), 1.5 + rng.randf() * 1.5, true)
		draw_line(Vector2(-200, y), Vector2(vp.x + 200, y), Color(0.12, 0.07, 0.04, 0.6), 3.0)
		y += h
		plank += 1
	# warm lamp pool and vignette
	Palette.draw_glow(self, Vector2(640, 330) + _props_off(), 760, Color(1.0, 0.82, 0.5, 0.16), 14)
	for i in 6:
		var a := 0.07 * (6 - i) / 6.0
		draw_rect(Rect2(-200, vp.y - 40 + i * 7, vp.x + 400, 8), Color(0, 0, 0, a))
	_draw_props()

## Desk props around the book (root space, unscaled): teacup, loupe, pencil, postcard, key, price tag.
func _draw_props() -> void:
	var po := _props_off()
	draw_set_transform(po, 0, Vector2.ONE)
	var ink := Palette.INK
	# postcard tucked under the bottom-right of the book
	draw_set_transform(Vector2(1010, 700) + po, -0.08, Vector2.ONE)
	draw_rect(Rect2(-86, -62, 180, 116), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(-90, -66, 180, 116), Color("#efe2c4"))
	draw_rect(Rect2(-82, -58, 164, 100), Color("#8fb0b8"))
	draw_colored_polygon(PackedVector2Array([Vector2(-82, 42), Vector2(-82, 10), Vector2(-30, -20), Vector2(10, 8), Vector2(50, -14), Vector2(82, 10), Vector2(82, 42)]), Color("#6f8f6a"))
	draw_rect(Rect2(-90, -66, 180, 116), ink, false, 2.5)
	draw_set_transform(po, 0, Vector2.ONE)
	# brass key along the top edge
	draw_set_transform(Vector2(330, 30) + po, 0.12, Vector2.ONE)
	draw_rect(Rect2(-2, -5, 92, 10), Color(0, 0, 0, 0.25))
	draw_circle(Vector2(-14, 4), 19, Color(0, 0, 0, 0.25))
	draw_rect(Rect2(-6, -8, 94, 10), Palette.BRASS)
	draw_rect(Rect2(64, 2, 8, 12), Palette.BRASS)
	draw_rect(Rect2(78, 2, 8, 9), Palette.BRASS)
	draw_rect(Rect2(-6, -8, 94, 10), ink, false, 2.0)
	draw_circle(Vector2(-18, -3), 18, Palette.BRASS)
	draw_arc(Vector2(-18, -3), 18, 0, TAU, 28, ink, 2.5, true)
	draw_circle(Vector2(-18, -3), 7, Color("#5a3622"))
	draw_arc(Vector2(-18, -3), 7, 0, TAU, 16, ink, 2.0, true)
	draw_arc(Vector2(-22, -7), 12, PI * 1.1, PI * 1.6, 8, Palette.BRASS_LIGHT, 3.0, true)
	draw_set_transform(po, 0, Vector2.ONE)
	# teacup & saucer, seen from above, with an old coffee ring beside it
	var cc := Vector2(48, 612)
	draw_circle(cc + Vector2(6, 9), 58, Color(0, 0, 0, 0.28))
	draw_circle(cc, 58, Color("#f4efe4"))
	draw_arc(cc, 58, 0, TAU, 48, ink, 3.0, true)
	draw_arc(cc, 50, 0, TAU, 48, Color("#2f6f73"), 3.0, true)
	draw_circle(cc + Vector2(3, 4), 40, Color(0, 0, 0, 0.18))
	# handle
	draw_set_transform(cc + po, -0.6, Vector2.ONE)
	draw_rect(Rect2(34, -10, 24, 20), Color("#f4efe4"))
	draw_rect(Rect2(34, -10, 24, 20), ink, false, 2.5)
	draw_set_transform(po, 0, Vector2.ONE)
	draw_circle(cc, 40, Color("#fbf8f0"))
	draw_arc(cc, 40, 0, TAU, 40, ink, 3.0, true)
	draw_circle(cc, 31, Color("#6b3d1f"))
	draw_circle(cc + Vector2(-3, -3), 26, Color("#7f4a26"))
	draw_arc(cc + Vector2(-8, -9), 14, PI, PI * 1.5, 8, Color(1, 0.9, 0.7, 0.45), 3.0, true)
	draw_arc(cc, 36, PI * 0.9, PI * 1.5, 16, Color("#2f6f73"), 2.0, true)
	# brass loupe
	var lc := Vector2(62, 330)
	draw_set_transform(lc + po, 0.25, Vector2.ONE)
	draw_rect(Rect2(-7, 34, 14, 78), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(-9, 30, 18, 76), Color("#3a2418"))
	draw_rect(Rect2(-9, 30, 18, 76), ink, false, 2.0)
	draw_rect(Rect2(-5, 34, 4, 68), Color(1, 1, 1, 0.15))
	draw_set_transform(po, 0, Vector2.ONE)
	draw_circle(lc + Vector2(5, 7), 40, Color(0, 0, 0, 0.28))
	draw_circle(lc, 40, Palette.BRASS)
	draw_circle(lc, 30, Color("#cfe3e0"))
	draw_circle(lc + Vector2(4, 4), 24, Color("#b6d1ce"))
	draw_arc(lc + Vector2(-6, -6), 18, PI * 1.05, PI * 1.55, 10, Color(1, 1, 1, 0.85), 4.0, true)
	draw_arc(lc, 40, 0, TAU, 40, ink, 3.0, true)
	draw_arc(lc, 30, 0, TAU, 40, ink, 2.5, true)
	draw_arc(lc, 35, PI * 1.0, PI * 1.6, 12, Palette.BRASS_LIGHT, 3.0, true)
	# pencil along the bottom edge
	draw_set_transform(Vector2(208, 700) + po, -0.04, Vector2.ONE)
	draw_rect(Rect2(4, -3, 180, 14), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(0, -7, 170, 14), Color("#e0a63e"))
	draw_rect(Rect2(0, -7, 170, 4), Color("#f0c060"))
	draw_rect(Rect2(170, -7, 16, 14), Color("#c9a24a"))
	draw_rect(Rect2(186, -7, 16, 14), Color("#d88a8a"))
	draw_rect(Rect2(0, -7, 202, 14), ink, false, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -7), Vector2(-28, 0), Vector2(0, 7)]), Color("#e8c9a0"))
	draw_polyline(PackedVector2Array([Vector2(0, -7), Vector2(-28, 0), Vector2(0, 7)]), ink, 2.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(-18, -2.5), Vector2(-28, 0), Vector2(-18, 2.5)]), ink)
	draw_set_transform(po, 0, Vector2.ONE)
	# price tag on a string, hanging off the right edge
	draw_set_transform(Vector2(1262, 688) + po, 0.35, Vector2.ONE)   # rw4 / rw12: low, clear of the tabs
	draw_line(Vector2(0, -60), Vector2(0, -22), Color("#efe2c4"), 2.0, true)
	var tag := PackedVector2Array([Vector2(-18, -16), Vector2(0, -28), Vector2(18, -16), Vector2(18, 40), Vector2(-18, 40)])
	draw_colored_polygon(tag, Palette.MANILA)
	var tol := tag.duplicate()
	tol.append(tag[0])
	draw_polyline(tol, ink, 2.0, true)
	draw_circle(Vector2(0, -16), 4, Color("#5a3622"))
	draw_string(Palette.font_hand, Vector2(-18, 18), "$5", HORIZONTAL_ALIGNMENT_CENTER, 36, 20, Color("#a8443a"))
	draw_set_transform(po, 0, Vector2.ONE)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_book(ci: CanvasItem = null) -> void:
	if ci == null:
		ci = book
	# tabs (behind the cover, poking out on the right)
	for i in TABS.size():
		var active := i == tab
		var ty := TAB_Y0 + i * TAB_STEP
		var x0 := COVER.end.x - 30
		var w := 124.0 if active else 108.0
		var col: Color = TABS[i].color
		var tr := Rect2(x0, ty, w, TAB_H)
		ci.draw_rect(Rect2(tr.position + Vector2(4, 5), tr.size), Color(0, 0, 0, 0.25))
		Palette.draw_round_rect(ci, tr, 10, col if active else col.darkened(0.18), Palette.INK, 3)
		ci.draw_rect(Rect2(x0 + 6, ty + 8, 10, TAB_H - 16), Color(1, 1, 1, 0.12))
		var label: String = TABS[i].label
		var icon: String = TAB_ICONS.get(str(TABS[i].key), "note")
		PIcons.draw(ci, icon, Vector2(x0 + 30 + w * 0.5 - 2, ty + 34), 30, Palette.PAPER_LIGHT)
		ci.draw_string(Palette.font_hand, Vector2(x0 + 33, ty + 80), label, HORIZONTAL_ALIGNMENT_CENTER, w - 37, 24, Palette.PAPER_LIGHT)
	# leather cover
	ci.draw_rect(Rect2(COVER.position + Vector2(8, 12), COVER.size), Color(0, 0, 0, 0.35))
	Palette.draw_round_rect(ci, COVER, 22, Color("#6e3f28"), Color("#2e1a10"), 3)
	Palette.draw_round_rect(ci, COVER.grow(-8), 16, Color("#7a4730"))
	# stitching
	var st := COVER.grow(-14)
	for side in 4:
		var a: Vector2 = [st.position, Vector2(st.end.x, st.position.y), st.end, Vector2(st.position.x, st.end.y)][side]
		var b: Vector2 = [Vector2(st.end.x, st.position.y), st.end, Vector2(st.position.x, st.end.y), st.position][side]
		ci.draw_dashed_line(a, b, Color("#d8b98a", 0.7), 2.0, 9.0)
	# page stack edges (bottom) to show thickness
	for k in 4:
		var off := 4.0 - k
		_page_shape(ci, LEFT.grow(0).grow_individual(0, 0, 0, 0), true, Color("#d9c49e").darkened(0.05 * k), Vector2(-off * 1.5, off * 2.2))
		_page_shape(ci, RIGHT, false, Color("#d9c49e").darkened(0.05 * k), Vector2(off * 1.5, off * 2.2))
	_page_shape(ci, LEFT, true, Color("#f6ecd6"), Vector2.ZERO)
	_page_shape(ci, RIGHT, false, Color("#f6ecd6"), Vector2.ZERO)
	_rules(ci, LEFT, true)
	_rules(ci, RIGHT, false)
	# spine shading
	for i in 14:
		var t := float(i) / 14.0
		ci.draw_rect(Rect2(SPINE_X - 30 + t * 30, LEFT.position.y, 2.2, LEFT.size.y), Color(0.25, 0.15, 0.08, 0.012 + 0.03 * t * t))
		ci.draw_rect(Rect2(SPINE_X + 28 - t * 30, LEFT.position.y, 2.2, LEFT.size.y), Color(0.25, 0.15, 0.08, 0.012 + 0.03 * t * t))
	ci.draw_line(Vector2(SPINE_X, LEFT.position.y), Vector2(SPINE_X, LEFT.end.y), Color(0.25, 0.15, 0.08, 0.45), 2.0)
	# ribbon bookmark
	var rx := SPINE_X + 26
	var rb := COVER.end.y + 22
	ci.draw_colored_polygon(PackedVector2Array([Vector2(rx, LEFT.end.y - 6), Vector2(rx + 22, LEFT.end.y - 6), Vector2(rx + 26, rb), Vector2(rx + 15, rb - 10), Vector2(rx + 4, rb)]), Color("#a8344a"))
	ci.draw_line(Vector2(rx + 7, LEFT.end.y - 4), Vector2(rx + 9, rb - 6), Color(1, 1, 1, 0.18), 2.0)

func _page_shape(ci: CanvasItem, r: Rect2, left: bool, col: Color, off: Vector2) -> void:
	var pts := PackedVector2Array()
	var n := 18
	# slight curl: the outer edge bows, the top and bottom dip toward the spine
	for i in n + 1:
		var t := float(i) / n
		var x := r.position.x + r.size.x * t
		var dip := 6.0 * pow(t if left else 1.0 - t, 3.0)
		pts.append(Vector2(x, r.position.y + dip) + off)
	for i in n + 1:
		var t := 1.0 - float(i) / n
		var x := r.position.x + r.size.x * t
		var dip := 4.0 * pow(t if left else 1.0 - t, 3.0)
		pts.append(Vector2(x, r.end.y - dip) + off)
	ci.draw_colored_polygon(pts, col)
	var ol := pts.duplicate()
	ol.append(pts[0])
	ci.draw_polyline(ol, Color(0.3, 0.2, 0.12, 0.35), 1.2, true)

func _rules(ci: CanvasItem, r: Rect2, left: bool) -> void:
	var y := r.position.y + 104.0
	while y < r.end.y - 20:
		ci.draw_line(Vector2(r.position.x + 18, y), Vector2(r.end.x - 18, y), Color(0.42, 0.55, 0.68, 0.22), 1.2)
		y += LINE_GAP
	var mx := r.position.x + 30.0 if left else r.position.x + 30.0
	ci.draw_line(Vector2(mx, r.position.y + 8), Vector2(mx, r.end.y - 8), Color(0.75, 0.35, 0.3, 0.28), 1.5)
	# paper specks
	var rng := RandomNumberGenerator.new()
	rng.seed = 5 if left else 9
	for i in 70:
		var p := Vector2(rng.randf_range(r.position.x + 10, r.end.x - 10), rng.randf_range(r.position.y + 10, r.end.y - 10))
		ci.draw_rect(Rect2(p, Vector2(1.6, 1.6)), Color(0.45, 0.32, 0.2, 0.12))

# ============================================================================================
# Page turn — a real curl.
# The outgoing spread is snapshotted from the screen (A), the incoming spread is rendered once in an
# off-screen SubViewport (B). The turning sheet is then drawn as textured polygons: the flat part
# still carries A, the part beyond a moving, slanted fold line is wrapped around a cylinder (front
# shows A, the far side of the curl and the flipped-over flap show B's facing page) with gradient
# shading on the curl, a soft shadow on the page beneath, and a paper-flip sound.
# ============================================================================================
const TURN_TIME := 0.72
var _snap_a: Texture2D
var _snap_b: Texture2D
var _snap_xf := Transform2D.IDENTITY
var _sfx: AudioStreamPlayer
static var _flip_stream: AudioStreamWAV

func _turn(dir: int) -> void:
	_busy = true
	_turn_dir = dir
	_snap_a = null
	_snap_b = null
	if DisplayServer.get_name() != "headless":
		var img := get_viewport().get_texture().get_image()
		if img != null and not img.is_empty():
			_snap_a = ImageTexture.create_from_image(img)
			_snap_xf = get_viewport().get_final_transform() * turner.get_global_transform_with_canvas()
	_ensure_selection()
	_update_tabs()
	if _snap_a != null:
		_snap_b = await _render_offscreen()
	# swap the real pages now; the turning sheet covers them until it lands
	_turn_t = 0.0
	turner.queue_redraw()
	_clear(left_root)
	_clear(right_root)
	_build_left(left_root)
	_build_right(right_root)
	_play_flip()
	if _snap_a != null and _snap_b != null and turn_freeze:
		turn_ready.emit()
		await _turn_released
	elif _snap_a != null and _snap_b != null:
		var tw := create_tween()
		tw.tween_method(func(v: float):
			_turn_t = v
			turner.queue_redraw(), 0.0, 1.0, TURN_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw.finished
	else:
		# no snapshots (headless): quick cross-fade instead
		left_root.modulate.a = 0.0
		right_root.modulate.a = 0.0
		var tf := create_tween().set_parallel(true)
		tf.tween_property(left_root, "modulate:a", 1.0, 0.25)
		tf.tween_property(right_root, "modulate:a", 1.0, 0.25)
		await tf.finished
	_turn_t = -1.0
	_snap_a = null
	_snap_b = null
	turner.queue_redraw()
	_busy = false

## Renders the (already selected) incoming spread into an off-screen viewport and returns it.
func _render_offscreen() -> Texture2D:
	var sv := SubViewport.new()
	sv.size = Vector2i(1280, 720)
	sv.disable_3d = true
	sv.gui_disable_input = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var bk := Control.new()
	bk.size = Vector2(1280, 720)
	bk.draw.connect(_draw_book.bind(bk))
	sv.add_child(bk)
	var roots: Array = []
	for r in [LEFT, RIGHT]:
		var c := Control.new()
		c.position = r.position
		c.size = r.size
		c.clip_contents = true
		sv.add_child(c)
		roots.append(c)
	var ls = _left_scroll
	var rs = _right_scroll
	_build_left(roots[0])
	_build_right(roots[1])
	_left_scroll = ls
	_right_scroll = rs
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := sv.get_texture().get_image()
	sv.queue_free()
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)

func _play_flip() -> void:
	if _flip_stream == null:
		_flip_stream = _make_flip_sound()
	if _sfx == null:
		_sfx = AudioStreamPlayer.new()
		if AudioServer.get_bus_index("SFX") >= 0:
			_sfx.bus = "SFX"
		_sfx.volume_db = -6.0
		add_child(_sfx)
	_sfx.stream = _flip_stream
	_sfx.pitch_scale = randf_range(0.92, 1.08)
	_sfx.play()

## Procedural paper flip: a band-passed noise rustle that swells, then a soft slap as the page lands.
static func _make_flip_sound() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.55)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / rate
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.35
		lp2 += (lp - lp2) * 0.08
		var band := lp - lp2
		var swell := pow(sin(clampf(t / 0.42, 0.0, 1.0) * PI), 1.6) * (0.75 + 0.25 * sin(t * 90.0))
		var slap := exp(-maxf(0.0, t - 0.4) * 60.0) * (1.0 if t >= 0.4 else 0.0)
		var v := band * (swell * 1.6 + slap * 2.6)
		var sv := int(clampf(v, -1.0, 1.0) * 26000.0)
		data.encode_s16(i * 2, sv)
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = rate
	st.stereo = false
	st.data = data
	return st

# --- curl geometry (forward space: the sheet turns from the right page onto the left) -------------
func _mirror(p: Vector2) -> Vector2:
	return Vector2(2.0 * SPINE_X - p.x, p.y)

func _to_screen(p: Vector2) -> Vector2:
	return p if _turn_dir > 0 else _mirror(p)

func _uv_a(p: Vector2) -> Vector2:
	return (_snap_xf * p) / Vector2(_snap_a.get_size())

func _uv_b(p: Vector2) -> Vector2:
	return p / Vector2(1280, 720)

## Clip a convex polygon to the band d0 <= (p - f)·n <= d1.
func _clip_band(poly: PackedVector2Array, f: Vector2, n: Vector2, d0: float, d1: float) -> PackedVector2Array:
	var out := poly
	for side in 2:
		var src := out
		out = PackedVector2Array()
		if src.is_empty():
			break
		for i in src.size():
			var a: Vector2 = src[i]
			var b: Vector2 = src[(i + 1) % src.size()]
			var da := (a - f).dot(n)
			var db := (b - f).dot(n)
			var ia := da >= d0 if side == 0 else da <= d1
			var ib := db >= d0 if side == 0 else db <= d1
			if ia:
				out.append(a)
			if ia != ib:
				var lim := d0 if side == 0 else d1
				out.append(a.lerp(b, (lim - da) / (db - da)))
	return out

func _poly_area(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size():
		s += p[i].cross(p[(i + 1) % p.size()])
	return absf(s) * 0.5

## Draw `poly` (forward-space sheet coordinates) mapped through the curl, textured from A or B.
func _curl_poly(poly: PackedVector2Array, f: Vector2, n: Vector2, rad: float, back: bool, shade: Callable) -> void:
	if poly.size() < 3 or _poly_area(poly) < 0.5:
		return
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	for p in poly:
		var d := (p - f).dot(n)
		var foot := p - n * d
		var q := p
		if d > 0.0:
			if rad > 0.5 and d <= PI * rad:
				q = foot + n * rad * sin(d / rad)
			else:
				q = foot - n * (d - PI * rad)
		pts.append(_to_screen(q))
		if back:
			uvs.append(_uv_b(_to_screen(_mirror(p))))
		else:
			uvs.append(_uv_a(_to_screen(p)))
		cols.append(shade.call(d))
	turner.draw_polygon(pts, cols, uvs, _snap_b if back else _snap_a)

func _flat(poly: PackedVector2Array, tex: Texture2D, b: bool, col: Color = Color.WHITE) -> void:
	# draw a forward-space polygon unmoved, textured from A (b=false) or B (b=true)
	if poly.size() < 3 or _poly_area(poly) < 0.5:
		return
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for p in poly:
		var sp := _to_screen(p)
		pts.append(sp)
		uvs.append(_uv_b(sp) if b else _uv_a(sp))
	turner.draw_polygon(pts, PackedColorArray([col]), uvs, tex)

func _draw_turner() -> void:
	if _turn_t < 0.0 or _snap_a == null or _snap_b == null:
		return
	var t := clampf(_turn_t, 0.0, 1.0)
	var top := LEFT.position.y
	var bot := LEFT.end.y
	var xe := RIGHT.end.x if _turn_dir > 0 else _mirror(Vector2(LEFT.position.x, 0)).x
	var x0 := SPINE_X + 1.0
	var sheet := PackedVector2Array([Vector2(x0, top), Vector2(xe, top), Vector2(xe, bot), Vector2(x0, bot)])
	var stat_l := PackedVector2Array([Vector2(2.0 * SPINE_X - xe, top), Vector2(SPINE_X - 1.0, top), Vector2(SPINE_X - 1.0, bot), Vector2(2.0 * SPINE_X - xe, bot)])
	# fold line: the bottom corner leads (the thumb lifts it), the top follows
	var span := xe - SPINE_X
	var eb := ease(clampf(t * 1.12, 0.0, 1.0), -1.8)
	var et := ease(clampf((t - 0.1) / 0.9, 0.0, 1.0), -1.8)
	var fb := Vector2(xe - span * eb, bot)
	var ft := Vector2(xe - span * et, top)
	var along := (ft - fb).normalized()
	var n := Vector2(along.y, -along.x)
	if n.x < 0.0:
		n = -n
	var f := fb
	var rad := 30.0 * sin(PI * t) + 0.01
	var lift := sin(PI * t)
	# 1) the static page and the still-flat part of the sheet: outgoing spread
	_flat(stat_l, _snap_a, false)
	_flat(_clip_band(sheet, f, n, -INF, -26.0), _snap_a, false)
	# the sheet just before the fold starts to bow up: darken toward the fold
	_curl_poly(_clip_band(sheet, f, n, -26.0, 0.0), f, n, rad, false, func(d: float) -> Color:
		var k := clampf(1.0 + d / 26.0, 0.0, 1.0)
		return Color(1, 1, 1).darkened(0.12 * k * lift))
	# 2) exposed part of the next page under the lifted sheet, plus the curl's shadow on it
	_flat(_clip_band(sheet, f, n, 0.0, INF), _snap_b, true)
	var sw := rad + 46.0 * lift
	for k in 6:
		var d0 := sw * k / 6.0
		var band := _clip_band(sheet, f, n, d0, d0 + sw / 6.0)
		if band.size() >= 3:
			var pts := PackedVector2Array()
			for p in band:
				pts.append(_to_screen(p))
			turner.draw_colored_polygon(pts, Color(0.18, 0.1, 0.04, 0.34 * lift * pow(1.0 - k / 6.0, 1.5)))
	# 3) shadow of the flipped flap cast onto the pages beneath
	var flap := _clip_band(sheet, f, n, PI * rad, INF)
	if flap.size() >= 3:
		var sh := PackedVector2Array()
		for p in flap:
			var d := (p - f).dot(n)
			var q := p - n * d - n * (d - PI * rad)
			sh.append(_to_screen(q) + Vector2(7.0, 12.0) * lift)
		if _poly_area(sh) > 1.0:
			turner.draw_colored_polygon(sh, Color(0.12, 0.06, 0.02, 0.22 * lift))
	# 4) curl: front face going up and over (outgoing page), shaded as it turns away from the light
	var steps := 7
	var q1 := PI * rad * 0.5
	for k in steps:
		var d0 := q1 * k / steps
		_curl_poly(_clip_band(sheet, f, n, d0, d0 + q1 / steps), f, n, rad, false, func(d: float) -> Color:
			var a := clampf(d / maxf(q1, 0.01), 0.0, 1.0)
			return Color(1, 1, 1).darkened(0.12 + 0.3 * a * a))
	# 5) back of the curl and the flipped-over flap: the incoming facing page
	for k in steps:
		var d0 := q1 + q1 * k / steps
		_curl_poly(_clip_band(sheet, f, n, d0, d0 + q1 / steps), f, n, rad, true, func(d: float) -> Color:
			var a := clampf((d - q1) / maxf(q1, 0.01), 0.0, 1.0)
			return Color(1, 1, 1).darkened(0.02 + 0.2 * a))
	var g := 60.0
	for k in 4:
		var d0 := PI * rad + g * k / 4.0
		var d1 := d0 + g / 4.0 if k < 3 else INF
		_curl_poly(_clip_band(sheet, f, n, d0, d1), f, n, rad, true, func(d: float) -> Color:
			var a := clampf((d - PI * rad) / g, 0.0, 1.0)
			return Color(1, 1, 1).darkened(lerpf(0.22, 0.05, a) * lift))
	# 6) crisp outline of the flipped flap
	if flap.size() >= 3:
		var ol := PackedVector2Array()
		for p in flap:
			var d := (p - f).dot(n)
			ol.append(_to_screen(p - n * d - n * (d - PI * rad)))
		ol.append(ol[0])
		turner.draw_polyline(ol, Color(0.3, 0.2, 0.12, 0.5 * lift), 1.5, true)
