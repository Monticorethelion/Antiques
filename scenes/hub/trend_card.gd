extends PModal
## Rework step 4: the Monday "What's hot" card. A clipping of the Larkspur Falls Gazette's market
## column: the masthead, then two columns, UP (the hot category, its percentage, a drawing of a typical
## piece and the reason) and DOWN (the cold one), a pencilled note if the player specialises in either,
## and a plain-English line on what it means at the booth and at the venues.
##   await TrendCard.present_if_due()   # the hub's morning flow: once a week (week 2 on)
##   await TrendCard.present()          # any time (the hub chip, the notebook)
## Round 2: when tags are out of step with the week, the footer offers "Re-tag for this week": the
## re-tag sheet (scenes/booth/retag_sheet.gd) moves market tags in one tap and lists hand-set ones.
## draw_arrow() is shared with the hub chip (trend_chip.gd) and the notebook's Market page.

const MT := preload("res://scenes/hub/market_trends.gd")

const NEWSPRINT := Color("#efe6cf")
const UP_COL := Color("#3f7a45")
const DOWN_COL := Color("#b0493a")

var t: Dictionary = {}

static func present_if_due() -> void:
	if not MT.card_due():
		return
	MT.mark_card_seen()
	await present()
	if GameState.autosave_enabled:
		GameState.autosave("trend_card")

static func present(tr: Dictionary = {}) -> void:
	if tr.is_empty():
		tr = MT.current()
	if tr.is_empty():
		return
	var m = load("res://scenes/hub/trend_card.gd").new()
	m.t = tr
	PModal.root_add(m)
	var res = await m.closed
	if str(res) == "retag":
		await load("res://scenes/booth/retag_sheet.gd").open()

## How many tags this week's re-tag would touch (market tags to move + hand-set ones off the market).
static func retag_count() -> int:
	var p: Dictionary = load("res://scenes/booth/retag.gd").plan()
	return (p.auto as Array).size() + (p.hand as Array).size()

func _init() -> void:
	super()
	panel_size = Vector2(1000, 0)
	dismissable = true
	dismiss_result = "ok"

func _build() -> void:
	panel.padding = 26
	panel.paper_color = NEWSPRINT
	panel.deckle = 7.0
	panel.look = "plain"
	body.add_theme_constant_override("separation", 10)
	var w := MT.words(t)
	body.add_child(_masthead())
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 0)
	body.add_child(cols)
	cols.add_child(_column("up", w))
	cols.add_child(_vrule())
	cols.add_child(_column("down", w))
	var note := MT.perk_note(t)
	if note != "":
		body.add_child(_pencil_note(note))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 18)
	body.add_child(foot)
	var n_retag := retag_count() if int(t.get("week", 0)) == GameState.week() else 0
	var info := Palette.label("All week, buyers pay more for %s and less for %s. June, Marisol and the auction crowd read the paper too; Ike's thrift doesn't. It's in your notebook under Market." % [MT.cat_name(str(t.up)).to_lower(), MT.cat_name(str(t.down)).to_lower()], Palette.font_ui_semibold, 16, Palette.INK_SOFT)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.custom_minimum_size.x = 640 if n_retag == 0 else 396
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(info)
	if n_retag > 0:
		var rt := BrassButton.make("Re-tag for this week (%d)" % n_retag, "sage", 300, 66)
		rt.icon_name = "tag"
		rt.font_size = 19
		rt.pressed.connect(func(): close("retag"))
		foot.add_child(rt)
	var ok := BrassButton.make("Got it", "wood", 220 if n_retag == 0 else 200, 66)
	ok.icon_name = "check"
	ok.pressed.connect(func(): close("ok"))
	foot.add_child(ok)

## THE LARKSPUR FALLS GAZETTE between double rules, a dateline, and the column's kicker.
func _masthead() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(948, 118)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wk := int(t.get("week", GameState.week()))
	c.draw.connect(func():
		var W := c.size.x
		var ink := Palette.INK
		c.draw_line(Vector2(0, 2), Vector2(W, 2), ink, 2.5)
		c.draw_line(Vector2(0, 7), Vector2(W, 7), ink, 1.0)
		var title := "The Larkspur Falls Gazette"
		var tw := Palette.font_title_black.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		c.draw_string(Palette.font_title_black, Vector2((W - tw) * 0.5, 50), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, ink)
		# a little magpie-and-falls flourish either side of the name
		for sx in [-1.0, 1.0]:
			var cx: float = W * 0.5 + sx * (tw * 0.5 + 34.0)
			_flourish(c, Vector2(cx, 36), sx)
		c.draw_line(Vector2(0, 62), Vector2(W, 62), ink, 1.0)
		var fs := 15
		var f: Font = Palette.font_ui_black
		c.draw_string(f, Vector2(4, 80), ("MONDAY, %s" % str(load("res://scenes/hub/season_end.gd").week_name_of(wk)).to_upper()) if wk == GameState.week() else str(load("res://scenes/hub/season_end.gd").week_name_of(wk)).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.INK_SOFT)
		var mid := "MARKET WATCH"
		var mw := f.get_string_size(mid, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(f, Vector2((W - mw) * 0.5, 80), mid, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.INK_SOFT)
		var rt := "FIVE CENTS"
		var rw := f.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(f, Vector2(W - rw - 4, 80), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.INK_SOFT)
		c.draw_line(Vector2(0, 88), Vector2(W, 88), ink, 1.0)
		c.draw_line(Vector2(0, 92), Vector2(W, 92), ink, 2.5)
		var k := "What's hot this week, and what's not"
		var kw := Palette.font_title_italic.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		c.draw_string(Palette.font_title_italic, Vector2((W - kw) * 0.5, 116), k, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink))
	return c

static func _flourish(ci: CanvasItem, c: Vector2, sx: float) -> void:
	# three falling lines (the falls) and a dot
	for i in 3:
		var x := c.x + sx * (i * 7.0)
		ci.draw_line(Vector2(x, c.y - 10 + i * 3), Vector2(x, c.y + 10 - i * 3), Color(Palette.INK, 0.7), 2.0, true)
	ci.draw_circle(Vector2(c.x + sx * 26.0, c.y), 3.0, Palette.INK)

func _vrule() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(28, 0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		c.draw_line(Vector2(14, 6), Vector2(14, c.size.y - 6), Color(Palette.INK, 0.6), 1.5))
	return c

## One column: illustration + arrow stamp + category, then the headline and the story.
func _column(side: String, w: Dictionary) -> Control:
	var up := side == "up"
	var cat := str(t[side])
	var pct := int(t.up_pct if up else t.down_pct)
	var col := UP_COL if up else DOWN_COL
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(460, 0)
	v.add_theme_constant_override("separation", 6)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	v.add_child(top)
	top.add_child(_illustration(cat, col))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tv)
	var stamp := Control.new()
	stamp.custom_minimum_size = Vector2(0, 46)
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.draw.connect(func():
		var txt := ("UP %d%%" % pct) if up else ("DOWN %d%%" % pct)
		var fw := Palette.font_ui_black.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var r := Rect2(0, 4, fw + 62, 40)
		Palette.draw_round_rect(stamp, r, 8, col, Palette.INK, 2)
		draw_arrow(stamp, Vector2(24, 24), 13.0, up, Palette.PAPER_LIGHT)
		stamp.draw_string(Palette.font_ui_black, Vector2(44, 32), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Palette.PAPER_LIGHT))
	tv.add_child(stamp)
	var name_l := Palette.label(MT.cat_name(cat), Palette.font_title_bold, 30, Palette.INK)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.custom_minimum_size.x = 300
	tv.add_child(name_l)
	var who := Palette.label("Buyers pay more" if up else "Buyers hold back", Palette.font_ui_bold, 16, col.darkened(0.1))
	tv.add_child(who)
	var head := Palette.label(str(w.get(side + "_head", "")), Palette.font_body_bold, 21, Palette.INK)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.custom_minimum_size.x = 460
	v.add_child(head)
	var txt := Palette.label(str(w.get(side + "_text", "")), Palette.font_body, 18, Color("#3f3328"))
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.custom_minimum_size.x = 460
	v.add_child(txt)
	return v

## A typical piece of the category in a printed oval, like a newspaper engraving.
func _illustration(cat: String, col: Color) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(132, 132)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var ctr := c.size * 0.5
		var pts := PackedVector2Array()
		for i in 48:
			var a := TAU * i / 48.0
			pts.append(ctr + Vector2(cos(a) * 62, sin(a) * 64))
		c.draw_colored_polygon(pts, Color("#e4d6b4"))
		# halftone dots, lightly, for the printed look
		for yy in range(int(ctr.y - 60), int(ctr.y + 60), 8):
			for xx in range(int(ctr.x - 58), int(ctr.x + 58), 8):
				var p := Vector2(xx + (4 if (yy / 8) % 2 == 0 else 0), yy)
				if ((p - ctr) / Vector2(58, 60)).length() < 1.0:
					c.draw_circle(p, 1.1, Color(col, 0.16))
		pts.append(pts[0])
		c.draw_polyline(pts, Palette.INK, 2.5, true)
		var pts2 := PackedVector2Array()
		for i in 49:
			var a2 := TAU * i / 48.0
			pts2.append(ctr + Vector2(cos(a2) * 56, sin(a2) * 58))
		c.draw_polyline(pts2, Color(Palette.INK, 0.45), 1.0, true))
	var id := MT.icon_id(cat)
	if id != "":
		var tr := TextureRect.new()
		tr.texture = ItemDB.thumb(id, 192)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.position = Vector2(20, 20)
		tr.size = Vector2(92, 92)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(tr)
	return c

func _pencil_note(txt: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(30, 30)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func(): PIcons.draw(ic, "star", Vector2(15, 17), 24, Palette.PLUM))
	h.add_child(ic)
	var l := Palette.label(txt, Palette.font_hand, 24, Palette.PLUM.darkened(0.1))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 900
	h.add_child(l)
	return h

## A filled arrow, pointing up (hot) or down (cold), centred on `c`.
static func draw_arrow(ci: CanvasItem, c: Vector2, s: float, up: bool, col: Color) -> void:
	var k := -1.0 if up else 1.0
	var pts := PackedVector2Array([
		c + Vector2(0, k * s), c + Vector2(s * 0.95, k * s * 0.05), c + Vector2(s * 0.36, k * s * 0.05),
		c + Vector2(s * 0.36, -k * s * 0.95), c + Vector2(-s * 0.36, -k * s * 0.95), c + Vector2(-s * 0.36, k * s * 0.05),
		c + Vector2(-s * 0.95, k * s * 0.05)])
	ci.draw_colored_polygon(pts, col)
