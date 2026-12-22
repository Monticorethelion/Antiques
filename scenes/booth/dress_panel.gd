extends Control
## "Dress it up" (2026-12-22): the wall, floor, rug, lamps and sign, and the mall's own furniture (move it, change its
## cloth, borrow another, send it back). The hearts at the top (beauty.gd) move as you go.
##   changed()  more_space()  done()   selected: the mall piece picked ("f1") or ""

const BL := preload("res://scenes/booth/booth_logic.gd")
const LY := preload("res://scenes/booth/layout.gd")
const STY := preload("res://scenes/booth/booth_style.gd")
const BE := preload("res://scenes/booth/beauty.gd")

signal changed
signal more_space
signal done

const ROOM := [["wall", "Wall"], ["floor", "Floor"], ["rug", "Rug"], ["lamps", "Lights"], ["sign", "Sign"]]
const PIECES := ["table", "shelves", "wallshelf", "case", "crate", "plinth"]
var tab := "room"
var selected := ""
var hearts := 1
var _list: VBoxContainer
var _scroll: ScrollContainer
var _tabs: Array = []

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
			_scroll.scroll_vertical = 0
			refresh()
			changed.emit())
		add_child(tb)
		_tabs.append([tb, str(t[0])])
		i += 1
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(12, 112)
	_scroll.size = Vector2(size.x - 24, size.y - 112 - 82)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	var b := BrassButton.make("Done", "money", size.x - 20, 64)
	b.icon_name = "check"
	b.position = Vector2(10, size.y - 74)
	b.pressed.connect(func(): done.emit())
	add_child(b)

func select(fid: String) -> void:
	selected = fid
	if fid != "":
		tab = "things"
	refresh()

func refresh() -> void:
	if selected != "" and not LY.data().fix.has(selected):
		selected = ""
	for c in _list.get_children():
		c.queue_free()
	for t in _tabs:
		(t[0] as BrassButton).variant = "teal" if t[1] == tab else "paper"
		(t[0] as BrassButton).queue_redraw()
	if tab == "room":
		for sec in ROOM:
			_head(str(sec[1]))
			_swatches(str(sec[0]), STY.get_style(str(sec[0])), func(id):
				STY.set_style(str(sec[0]), id)
				changed.emit())
	else:
		_things()
	queue_redraw()

func _head(t: String) -> void:
	_list.add_child(Palette.label(t, Palette.font_ui_black, 16, Palette.PAPER))

func _say(t: String) -> void:
	var l := Palette.label(t, Palette.font_ui_semibold, 15, Color(Palette.PAPER, 0.85))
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
			_say("Here until your things find a new home. Put your own table in its place, or clear it and the mall takes it back.")
		if ["table", "stand", "plinth", "crate"].has(str(f.kind)):
			_say("Cloth")
			_swatches("cloth", str(f.get("cloth", "")), func(id):
				LY.data().fix[selected]["cloth"] = id
				changed.emit())
		if not fill:
			_wide("Send it back", "paper", "stow", _send_back)
		_wide("Choose another", "paper", "back", func():
			select("")
			changed.emit())
		return
	_say("Tap one of the mall's pieces in the booth to change its cloth. Drag it to move it.")
	_head("Borrow from the mall")
	for k in PIECES:
		var kd: Dictionary = LY.KINDS[k]
		var n := LY.count_kind(k)
		var b := _wide("%s  %d of %d" % [str(kd.name), n, int(kd.max)], "wood", "plus", func(): _borrow(k))
		b.disabled = n >= int(kd.max)
	_head("Room")
	if LY.feet() < LY.MAX_FT:
		_wide("%d feet wide. A foot more?" % LY.feet(), "money", "rent", func(): more_space.emit())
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

func _send_back() -> void:
	var back := LY.remove_fixture(selected)
	selected = ""
	PSfx.play("page")
	if not back.is_empty():
		BL.note("%d piece%s went to the stockroom." % [back.size(), "" if back.size() == 1 else "s"], "info", "stow")
	refresh()
	changed.emit()

func _swatches(kind: String, cur: String, what: Callable) -> void:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	_list.add_child(g)
	var w := (size.x - 26.0 - 12.0) / 3.0
	for e in STY.LISTS[kind]:
		var id := str(e[0])
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.custom_minimum_size = Vector2(w, 76)
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.draw.connect(func():
			var on := cur == id
			Palette.draw_round_rect(b, Rect2(1, 1, w - 2, 74), 8, Palette.PAPER_LIGHT, Palette.GLOW if on else Palette.INK, 4.0 if on else 1.5)
			_paint(b, Rect2(7, 7, w - 14, 40), kind, e)
			b.draw_string(Palette.font_ui_bold, Vector2(3, 65), str(e[1]), HORIZONTAL_ALIGNMENT_CENTER, w - 6, 13, Palette.INK))
		b.pressed.connect(func():
			PSfx.play("click", 1.1, -6)
			what.call(id)
			refresh())
		g.add_child(b)

func _paint(b: Control, r: Rect2, kind: String, e: Array) -> void:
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
