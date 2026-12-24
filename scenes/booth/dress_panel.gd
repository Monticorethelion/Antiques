extends Control
## "Dress it up" (2026-12-22): the wall, floor, rug, lamps and sign, and the mall's own furniture (move it, change its
## cloth, borrow another, send it back). The hearts at the top (beauty.gd) move as you go.
##   changed()  more_space()  done()  remove(id)   selected: the mall piece picked ("f1") or ""

const BL := preload("res://scenes/booth/booth_logic.gd")
const LY := preload("res://scenes/booth/layout.gd")
const STY := preload("res://scenes/booth/booth_style.gd")
const BE := preload("res://scenes/booth/beauty.gd")

signal changed
signal more_space
signal done
## Send this mall piece back (booth.gd does it, so it can be undone).
signal remove(id: String)

const Swatch := preload("res://scenes/booth/deco_swatch.gd")
const SignName := preload("res://scenes/booth/sign_name.gd")
const DC := preload("res://scenes/booth/deco.gd")
const ROOM := [["wall", "Wall"], ["floor", "Floor"], ["rug", "Rug"], ["lamps", "Lights"], ["garland", "Garland"], ["sign", "Sign"], ["edge", "Shelves"], ["tags", "Tags"]]
const HEADS := {"wall": "Wallpaper", "floor": "Floor", "rug": "Rug", "lamps": "Lights", "garland": "Strung across the top", "sign": "Sign", "edge": "Edging for the mall's shelves", "tags": "Price tags"}
const PIECES := ["table", "shelves", "wallshelf", "case", "crate", "plinth"]
const CLOTHED := ["table", "stand", "plinth", "crate"]
var tab := "room"
var selected := ""
var hearts := 1
var section := "wall"
## The one you're trying on that isn't yours yet ("wall:gingham"): how to get it shows above Done.
var wanted := ""
var _foot: Control
var _buy: BrassButton
## Pinned over Done while a mall piece is picked, so it never scrolls out of sight.
var remove_btn: BrassButton
const REMOVE_H := 70.0
const FOOT_H := 118.0
var _list: VBoxContainer
var _scroll: ScrollContainer
var _tabs: Array = []
var _done: BrassButton

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var hw := (size.x - 26.0) * 0.5
	var i := 0
	for t in [["room", "The room"], ["things", "Furniture"]]:
		var tb := BrassButton.make(str(t[1]), "paper", hw, 58)
		tb.font_size = 18
		tb.position = Vector2(10 + i * (hw + 6), 46)
		tb.pressed.connect(func():
			tab = str(t[0])
			selected = ""
			put_back()
			_scroll.scroll_vertical = 0
			refresh()
			changed.emit())
		add_child(tb)
		_tabs.append([tb, str(t[0])])
		i += 1
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(12, 112)
	_scroll.size.x = size.x - 24
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	preload("res://ui/scroll_fade.gd").on(_scroll, Palette.WOOD_DARK)
	_foot = Control.new()
	_foot.size = Vector2(size.x - 20, FOOT_H)
	_foot.mouse_filter = Control.MOUSE_FILTER_STOP
	_foot.visible = false
	_foot.draw.connect(_draw_foot)
	add_child(_foot)
	_buy = BrassButton.make("Buy it", "money", size.x - 40, 60)
	_buy.icon_name = "coin"
	_buy.position = Vector2(10, FOOT_H - 66)
	_buy.pressed.connect(_buy_it)
	_foot.add_child(_buy)
	remove_btn = BrassButton.make("Remove", "rose", size.x - 20, 62)
	remove_btn.icon_name = "stow"
	remove_btn.font_size = 19
	remove_btn.visible = false
	remove_btn.pressed.connect(func(): remove.emit(selected))
	add_child(remove_btn)
	_done = BrassButton.make("Done", "money", size.x - 20, 64)
	_done.icon_name = "check"
	_done.pressed.connect(func(): done.emit())
	add_child(_done)
	resized.connect(_place)
	_place()

## The list gets whatever height the screen has, less the buttons under it.
func _place() -> void:
	var up := REMOVE_H if remove_btn.visible else 0.0
	_foot.position = Vector2(10, size.y - 82.0 - FOOT_H - up)
	remove_btn.position = Vector2(10, size.y - 82.0 - 62.0)
	_done.position = Vector2(10, size.y - 74)
	_scroll.size.y = size.y - 112 - 82 - up - (FOOT_H + 4.0 if _foot.visible else 0.0)
	queue_redraw()

func select(fid: String) -> void:
	selected = fid
	if fid != "":
		tab = "things"
	refresh()

func refresh() -> void:
	if selected != "" and not LY.data().fix.has(selected):
		selected = ""
	# a cloth is tried on a table: without one there's nothing to buy it for
	if wanted.begins_with("cloth:") and (selected == "" or not CLOTHED.has(str(LY.data().fix[selected].kind))):
		put_back()
	for c in _list.get_children():
		c.queue_free()
	for t in _tabs:
		(t[0] as BrassButton).variant = "teal" if t[1] == tab else "paper"
		(t[0] as BrassButton).queue_redraw()
	if tab == "room":
		_sections()
		_head(str(HEADS[section]))
		if section == "sign":
			_wide("“%s”" % STY.sign_name(), "paper", "note", _name_it)
		_swatches(section, str(LY.data().style.get(section, STY.DEFAULTS[section])), func(id):
			STY.set_style(section, id)
			changed.emit())
	else:
		_things()
	var e := DC.by_key(wanted)
	_foot.visible = not e.is_empty()
	remove_btn.visible = tab == "things" and selected != ""
	if remove_btn.visible:
		var t := "Remove %s" % LY.mall_noun(selected)
		# (a button grows to its text and stays so: empty while the size changes, then a size that fits beside the icon)
		remove_btn.text = ""
		remove_btn.font_size = ScreenFit.text_size(Palette.font_ui_black, t, remove_btn.custom_minimum_size.x - 66.0, 19)
		remove_btn.text = t
	_place()
	if _foot.visible:
		var cost := int((e["get"] as Dictionary).get("buy", 0))
		_buy.visible = cost > 0
		_buy.text = "Buy it, %s" % Palette.money_str(cost)
		_buy.disabled = GameState.money < cost
		_foot.queue_redraw()
	queue_redraw()

## The eight parts of the room, as little tabs.
func _sections() -> void:
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 5)
	g.add_theme_constant_override("v_separation", 5)
	_list.add_child(g)
	for sec in ROOM:
		var b := _bare(Vector2((size.x - 26.0 - 15.0) / 4.0, 64))
		var on := section == str(sec[0])
		b.draw.connect(func():
			Palette.draw_round_rect(b, Rect2(Vector2(1, 1), b.size - Vector2(2, 2)), 8, Palette.TEAL if on else Palette.PAPER_DARK, Palette.GLOW if on else Palette.INK, 2)
			b.draw_string(Palette.font_ui_black, Vector2(0, 38), str(sec[1]), HORIZONTAL_ALIGNMENT_CENTER, b.size.x, ScreenFit.text_size(Palette.font_ui_black, str(sec[1]), b.size.x - 12.0, 15), Palette.PAPER_LIGHT if on else Palette.INK))
		b.pressed.connect(func():
			PSfx.play("click", 1.1, -6)
			section = str(sec[0])
			_scroll.scroll_vertical = 0
			var had := put_back()
			refresh()
			if had:
				changed.emit())
		g.add_child(b)

func _bare(sz: Vector2) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size = sz
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	return b

## Takes down whatever was only being tried on. True if there was something.
func put_back() -> bool:
	var had := not STY.preview.is_empty() or wanted != ""
	STY.preview.clear()
	wanted = ""
	return had

func _exit_tree() -> void:
	STY.preview.clear()

func _draw_foot() -> void:
	var e := DC.by_key(wanted)
	if e.is_empty():
		return
	Palette.draw_round_rect(_foot, Rect2(Vector2.ZERO, _foot.size), 8, Palette.PAPER, Palette.INK, 2)
	var way := DC.way(e)
	var g: Dictionary = e["get"]
	if g.has("buy"):
		way = "From %s." % str(g.at)
	_foot.draw_string(Palette.font_title_bold, Vector2(12, 26), str(e.name), HORIZONTAL_ALIGNMENT_LEFT, _foot.size.x - 24, 20, Palette.INK)
	_foot.draw_multiline_string(Palette.font_hand, Vector2(12, 47), way, HORIZONTAL_ALIGNMENT_LEFT, _foot.size.x - 24, 20, 3, Color("#2b4a7a"))

func _buy_it() -> void:
	var key := wanted
	var e := DC.by_key(key)
	if not DC.buy(key):
		PSfx.play("error")
		return
	PSfx.play("coin")
	put_back()
	BL.note("%s is yours." % str(e.name), "good", "check")
	if str(e.kind) == "prop":
		_set_prop(str(e.id))
	elif str(e.kind) == "cloth":
		if selected != "":
			LY.data().fix[selected]["cloth"] = str(e.id)
	else:
		STY.set_style(str(e.kind), str(e.id))
	refresh()
	changed.emit()

func _name_it() -> void:
	var m := SignName.new()
	PModal.root_add(m)
	var res = await m.closed
	if typeof(res) != TYPE_STRING or not is_inside_tree():
		return
	LY.data().style["name"] = res
	if STY.get_style("sign") == "none":
		STY.set_style("sign", "teal")
	refresh()
	changed.emit()

## Stands one of your own things in the booth, or puts it away.
func _set_prop(id: String) -> void:
	for f in LY.data().fix:
		if str(LY.data().fix[f].kind) == "prop_" + id:
			LY.remove_fixture(f)
			PSfx.play("page")
			return
	if LY.add_fixture("prop_" + id) == "":
		PSfx.play("error")
		BL.note("There's no room for it. Move or put away something first.", "info")
	else:
		PSfx.play("pop", 0.9, -4)

func _head(t: String) -> void:
	_list.add_child(Palette.label(t, Palette.font_ui_black, 16, Palette.PAPER))

func _say(t: String) -> void:
	var l := Palette.label(t, Palette.font_ui_semibold, 16, Color(Palette.PAPER, 0.85))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = size.x - 26
	_list.add_child(l)

func _wide(t: String, variant: String, icon: String, what: Callable) -> BrassButton:
	var b := BrassButton.make(t, variant, size.x - 26, 62)
	b.font_size = 18
	b.icon_name = icon
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(what)
	_list.add_child(b)
	return b

func _things() -> void:
	var fix: Dictionary = LY.data().fix
	if selected != "":
		var f: Dictionary = fix[selected]
		var fill := bool(f.get("fill", false))
		_head("The mall's stand-in" if fill else str(LY.KINDS[str(f.kind)].name))
		if fill:
			_say("Lent when your own piece left with things on it. Remove it, or put yours in its place from Stock.")
		if CLOTHED.has(str(f.kind)):
			_say("Cloth")
			_swatches("cloth", str(f.get("cloth", "")), func(id):
				LY.data().fix[selected]["cloth"] = id
				changed.emit())
		_wide("Choose another", "paper", "back", func():
			select("")
			changed.emit())
		return
	_say("Tap one of the mall's pieces in the booth to change its cloth or remove it. Drag it to move it.")
	_head("Borrow from the mall")
	for k in PIECES:
		var kd: Dictionary = LY.KINDS[k]
		var n := LY.count_kind(k)
		var b := _wide("%s  %d of %d" % [str(kd.name), n, int(kd.max)], "wood", "plus", func(): _borrow(k))
		b.disabled = n >= int(kd.max)
	_head("Yours, just for show")
	var out := []
	for f in fix:
		if str(fix[f].kind).begins_with("prop_"):
			out.append(str(fix[f].kind).substr(5))
	_swatches("prop", "", func(id):
		_set_prop(id)
		changed.emit(), out)
	_head("Room")
	if LY.feet() < LY.MAX_FT:
		_wide("%d ft. A foot more?" % LY.feet(), "money", "rent", func(): more_space.emit())
	else:
		_say("Your booth is %d feet wide, as big as they come." % LY.feet())

func _borrow(k: String) -> void:
	var id := LY.add_fixture(k)
	if id == "":
		PSfx.play("error")
		BL.note("There's no room for it. Move or put away something first.", "info")
		return
	PSfx.play("pop", 0.9, -4)
	select(id)
	changed.emit()

func _swatches(kind: String, cur: String, what: Callable, many: Array = []) -> void:
	var g := GridContainer.new()
	g.columns = 3 if size.x >= 380.0 else 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	_list.add_child(g)
	var w := (size.x - 26.0 - 6.0 * (g.columns - 1)) / g.columns
	var l: Array = STY.list(kind) if kind != "prop" else DC.of_kind("prop").map(func(e): return [e.id, e.name])
	# yours first, then the ones still to get
	for e in l.filter(func(x): return DC.has(kind, str(x[0]))) + l.filter(func(x): return not DC.has(kind, str(x[0]))):
		var id := str(e[0])
		var key := "%s:%s" % [kind, id]
		var mine := DC.has(kind, id)
		var own := DC.entry(kind, id)
		var b := _bare(Vector2(w, 78))
		if not own.is_empty():
			var sw := Swatch.make(kind, id, Vector2(w - 14, 42))
			sw.position = Vector2(7, 7)
			if not mine:
				sw.modulate = Color(1, 1, 1, 0.72)
			b.add_child(sw)
		var on := (cur == id or many.has(id)) and wanted == "" or wanted == key
		b.draw.connect(func():
			Palette.draw_round_rect(b, Rect2(1, 1, w - 2, 76), 8, Palette.PAPER_LIGHT if mine else Palette.PAPER_DARK, Palette.GLOW if on else Palette.INK, 4 if on else 1)
			if own.is_empty():
				_paint(b, Rect2(7, 7, w - 14, 42), kind, e)
			var nm := str(own.get("short", e[1]))
			var fs := ScreenFit.text_size(Palette.font_ui_bold, nm, w - 6, 16)
			b.draw_string(Palette.font_ui_bold, Vector2(3, 67), nm, HORIZONTAL_ALIGNMENT_CENTER, w - 6, fs, Palette.INK if mine else Palette.INK_SOFT))
		if not mine:
			var tick := Control.new()
			tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var cost := int((own["get"] as Dictionary).get("buy", 0))
			tick.draw.connect(func():
				if cost > 0:
					var t := Palette.money_str(cost)
					var tw := Palette.font_ui_black.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 12.0
					Palette.draw_round_rect(tick, Rect2(w - tw - 3, 3, tw, 23), 11, Palette.MONEY.darkened(0.15), Palette.PAPER_LIGHT, 1)
					tick.draw_string(Palette.font_ui_black, Vector2(w - tw + 3, 20), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
				else:
					tick.draw_circle(Vector2(w - 14, 14), 11, Palette.WOOD_DARK)
					tick.draw_arc(Vector2(w - 14, 11), 3.6, PI, TAU, 10, Palette.BRASS_LIGHT, 2.0, true)
					tick.draw_rect(Rect2(w - 19, 11, 10, 8), Palette.BRASS_LIGHT))
			b.add_child(tick)
		b.pressed.connect(func():
			PSfx.play("click", 1.1, -6)
			put_back()
			if mine:
				what.call(id)
			else:
				# try it on, and see how to get it
				wanted = key
				if STY.LISTS.has(kind) and kind != "cloth":
					STY.preview[kind] = id
				changed.emit()
			refresh())
		g.add_child(b)

func _paint(b: Control, r: Rect2, kind: String, e: Array) -> void:
	if kind == "tags":
		b.draw_rect(r, Color("#cdb893"))
		var c := r.get_center()
		b.draw_colored_polygon(PackedVector2Array([c + Vector2(-20, -8), c + Vector2(-15, -13), c + Vector2(15, -13), c + Vector2(20, -8), c + Vector2(20, 13), c + Vector2(-20, 13)]), Palette.PAPER_LIGHT)
		b.draw_string(Palette.font_hand, c + Vector2(-20, 8), "$24", HORIZONTAL_ALIGNMENT_CENTER, 40, 20, Palette.INK)
		return
	if str(e[2]) == "":
		if kind == "lamps" and str(e[0]) != "none":
			b.draw_rect(r, Color("#5b4632"))
			for i in 4:
				var c := Vector2(r.position.x + r.size.x * (i + 0.5) / 4.0, r.position.y + 18.0 + (4.0 if i in [1, 2] else 0.0))
				b.draw_circle(c, 9.0 if str(e[0]) == "lantern" else 5.0, Palette.GLOW)
		else:
			b.draw_rect(r, Palette.PAPER_DARK)
			b.draw_line(r.position + Vector2(8, 32), r.end - Vector2(8, 32), Color(Palette.INK, 0.35), 2.0, true)
		return
	b.draw_rect(r, Color(str(e[2])))
	if e.size() > 3 and str(e[3]) != "":
		var c2 := Color(str(e[3]))
		match str(e[4]):
			"check":
				for i in 6:
					for j in 3:
						if (i + j) % 2 == 0:
							b.draw_rect(Rect2(r.position + Vector2(i * r.size.x / 6.0, j * r.size.y / 3.0), Vector2(r.size.x / 6.0, r.size.y / 3.0)), c2)
			"stripe", "stripes", "panel":
				for i in 4:
					b.draw_rect(Rect2(r.position.x + (i + 0.25) * r.size.x / 4.0, r.position.y, r.size.x / 9.0, r.size.y), c2)
			"pegs", "flower", "damask":
				for i in 6:
					for j in 3:
						b.draw_circle(r.position + Vector2((i + 0.5 + 0.5 * (j % 2)) * r.size.x / 6.5, (j + 0.5) * r.size.y / 3.0), 2.0 if str(e[4]) == "pegs" else 3.5, c2)
			_:
				for j in 3:
					b.draw_rect(Rect2(r.position.x, r.position.y + (j + 0.9) * r.size.y / 3.0, r.size.x, 2.0), c2)
	b.draw_rect(r, Color(Palette.INK, 0.6), false, 1.5)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(Rect2(r.position + Vector2(-4, 6), r.size), Color(0, 0, 0, 0.25))
	Palette.draw_round_rect(self, r, 12, Palette.WOOD_DARK, Palette.INK, 3.0)
	draw_string(Palette.font_title_bold, Vector2(16, 34), "Dress it up", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Palette.PAPER)
	Palette.draw_round_rect(self, Rect2(size.x - 126.0, 11, 116, 28), 14, Palette.PAPER)
	BE.draw_hearts(self, size.x - 120.0, 25.0, 19.0, hearts)
