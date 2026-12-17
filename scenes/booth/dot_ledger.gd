extends PModal
## "While you were out" (rw2): Dot's ledger card for the time she minded the booth. Shown by the hub
## (or the booth, whichever you reach first) when dot_minder.gd has news, then the log is cleared.
## Left: Dot's portrait with her name ribbon and the totals (takings, her cut, net). Right: her line,
## the ledger page of what sold, to whom and for how much, and who walked out over the tag.
##   await DotLedger.present()        # does nothing when there's no news

const BL := preload("res://scenes/booth/booth_logic.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const RB := preload("res://scenes/booth/requests_board.gd")

const ROWS := 4
const ROW_H := 50.0

var lg: Dictionary = {}

## Shows the card if Dot has news (catching up first). Returns true if a card was shown.
static func present() -> bool:
	GameState.dot_catch_up(true)
	var l: Dictionary = DM.take_log()
	if l.is_empty():
		return false
	var m = load("res://scenes/booth/dot_ledger.gd").new()
	m.lg = l
	PModal.root_add(m)
	await m.closed
	if GameState.autosave_enabled:
		GameState.autosave("dot_ledger")
	return true

func _init() -> void:
	super()
	panel_size = Vector2(1020, 0)
	dismissable = false

func _span() -> String:
	var fd := int(lg.get("from_day", GameState.day))
	var td := int(lg.get("to_day", GameState.day))
	var a := Palette.time_str(int(lg.get("from", GameState.DAY_START)))
	var b := Palette.time_str(int(lg.get("to", GameState.minute)))
	if fd == td:
		var wd := "Today" if td == GameState.day else Palette.weekday(td)
		return "%s, %s – %s" % [wd, a, b]
	return "%s %s – %s %s" % [Palette.weekday_short(fd), a, Palette.weekday_short(td), b]

func _build() -> void:
	panel.padding = 28
	var sales: Array = (lg.get("sales", []) as Array).duplicate()
	# the biggest sales head the page
	sales.sort_custom(func(a, b): return int(a.price) > int(b.price))
	var walks: Array = lg.get("walkouts", [])
	var said: Array = DM.dot_line(lg)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 0)
	head.add_child(heading("While you were out", 34))
	var sub := Palette.label("Dot minded the booth  ·  %s" % _span(), Palette.font_title_italic, 19, Palette.INK_SOFT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(sub)
	body.add_child(head)
	body.add_child(ornament())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	body.add_child(row)
	# --- left: Dot + totals -----------------------------------------------------------------------
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	row.add_child(left)
	left.add_child(_portrait(str(said[1])))
	left.add_child(_totals())
	# --- right: her line, the ledger page, the walk-outs -------------------------------------------
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)
	right.add_child(_bubble(str(said[0])))
	right.add_child(_page(sales))
	right.add_child(_walkouts(walks))
	# --- button ------------------------------------------------------------------------------------
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(brow)
	var ok := BrassButton.make("Thanks, Dot", "plum", 260, 68)
	ok.icon_name = "check"
	ok.pressed.connect(func(): close("ok"))
	brow.add_child(ok)

## Dot's bust in a wooden frame with her name on a plum ribbon.
func _portrait(expr: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(250, 236)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := "res://art/characters/dot/%s.svg" % expr
	if not ResourceLoader.exists(p):
		p = "res://art/characters/dot/neutral.svg"
	var tex: Texture2D = load(p) if ResourceLoader.exists(p) else null
	var bust: Texture2D = null
	if tex:
		var k := float(tex.get_width()) / 600.0
		var a := AtlasTexture.new()
		a.atlas = tex
		a.region = Rect2(95 * k, 95 * k, 430 * k, 400 * k)
		bust = a
	c.draw.connect(func():
		var fr := Rect2(Vector2(6, 4), Vector2(238, 196))
		c.draw_rect(Rect2(fr.position + Vector2(4, 6), fr.size), Color(0, 0, 0, 0.18))
		Palette.draw_round_rect(c, fr, 10, Palette.WOOD, Palette.WOOD_DARK, 3)
		var inner := fr.grow(-9)
		# a warm booth-light backdrop behind her
		c.draw_rect(inner, Color("#e9d6b4"))
		Palette.draw_glow(c, inner.get_center() + Vector2(0, -20), 120, Color(1.0, 0.88, 0.55, 0.12), 8)
		c.draw_rect(Rect2(inner.position + Vector2(0, inner.size.y - 30), Vector2(inner.size.x, 30)), Color("#c9ad84"))
		if bust:
			c.draw_texture_rect(bust, Rect2(inner.position + Vector2(10, 0), Vector2(inner.size.x - 20, inner.size.y)), false)
		c.draw_rect(inner, Palette.INK, false, 2.0)
		# name ribbon across the bottom of the frame
		var rb := Rect2(Vector2(22, 182), Vector2(206, 40))
		var tail := 14.0
		for sgn in [-1.0, 1.0]:
			var x0 := rb.position.x if sgn < 0 else rb.end.x
			var pts := PackedVector2Array([Vector2(x0, rb.position.y + 8), Vector2(x0 + sgn * tail * 1.6, rb.position.y + 8),
				Vector2(x0 + sgn * tail, rb.position.y + 26), Vector2(x0 + sgn * tail * 1.6, rb.end.y + 4), Vector2(x0, rb.end.y + 4)])
			c.draw_colored_polygon(pts, Palette.PLUM.darkened(0.3))
		Palette.draw_round_rect(c, rb, 4, Palette.PLUM, Palette.INK, 2)
		c.draw_string(Palette.font_title_bold, Vector2(rb.position.x, rb.position.y + 29), "Dot", HORIZONTAL_ALIGNMENT_CENTER, rb.size.x, 24, Palette.PAPER_LIGHT))
	return c

## Takings, Dot's cut, net, on a paper slip.
func _totals() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(250, 150)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gross := int(lg.get("gross", 0))
	var cut := int(lg.get("cut", 0))
	var net := int(lg.get("net", 0))
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.custom_minimum_size)
		Palette.draw_round_rect(c, r, 12, Palette.PAPER_DARK, Color(Palette.INK, 0.4), 2)
		var y := 34.0
		for e in [["TAKINGS", Palette.money_str(gross), Palette.INK], ["DOT'S CUT (%d%%)" % int(round(DM.rate() * 100.0)), ("−" if cut > 0 else "") + Palette.money_str(cut), Palette.DANGER if cut > 0 else Palette.INK_SOFT]]:
			c.draw_string(Palette.font_ui_black, Vector2(16, y), str(e[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.INK_SOFT)
			var vw := Palette.font_hand.get_string_size(str(e[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
			c.draw_string(Palette.font_hand, Vector2(r.size.x - 16 - vw, y + 2), str(e[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, e[2])
			y += 36.0
		c.draw_line(Vector2(14, y - 18), Vector2(r.size.x - 14, y - 18), Color(Palette.INK, 0.5), 1.5)
		c.draw_string(Palette.font_ui_black, Vector2(16, y + 14), "NET TO YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.INK)
		var nt := ("+" if net > 0 else ("−" if net < 0 else "")) + Palette.money_str(absi(net))
		var nw := Palette.font_title_black.get_string_size(nt, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		c.draw_string(Palette.font_title_black, Vector2(r.size.x - 16 - nw, y + 20), nt, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Palette.MONEY if net > 0 else Palette.INK_SOFT))
	return c

## Dot's line in a speech bubble pointing back at her.
func _bubble(txt: String) -> Control:
	var wrap := MarginContainer.new()
	wrap.add_theme_constant_override("margin_left", 22)
	wrap.add_theme_constant_override("margin_right", 18)
	wrap.add_theme_constant_override("margin_top", 12)
	wrap.add_theme_constant_override("margin_bottom", 12)
	wrap.custom_minimum_size.x = 690
	var l := para("“%s”" % txt, 20, 640)
	l.add_theme_font_override("normal_font", Palette.font_body_italic)
	l.add_theme_color_override("default_color", Palette.INK)
	wrap.add_child(l)
	wrap.draw.connect(func():
		var r := Rect2(Vector2(10, 0), wrap.size - Vector2(10, 0))
		var tail := PackedVector2Array([Vector2(12, 22), Vector2(-4, 34), Vector2(12, 40)])
		Palette.draw_round_rect(wrap, r, 14, Palette.PAPER_LIGHT, Palette.PLUM, 2)
		wrap.draw_colored_polygon(tail, Palette.PAPER_LIGHT)
		wrap.draw_polyline(PackedVector2Array([tail[0], tail[1], tail[2]]), Palette.PLUM, 2.0, true))
	return wrap

## The ledger page: what sold, to whom, at what tag, and Dot's cut on each.
func _page(sales: Array) -> Control:
	var page := Control.new()
	var shown := sales.size() if sales.size() <= ROWS else ROWS - 1
	var h := 38.0 + maxf(1.0, float(mini(sales.size(), ROWS))) * ROW_H + 6.0
	page.custom_minimum_size = Vector2(690, h)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.draw.connect(func():
		var r := Rect2(Vector2.ZERO, page.custom_minimum_size)
		page.draw_rect(Rect2(r.position + Vector2(3, 5), r.size), Color(Palette.INK, 0.15))
		page.draw_rect(r, Color("#fbf6e6"))
		page.draw_line(Vector2(0, 36), Vector2(r.size.x, 36), Color(Palette.ROSE, 0.6), 1.5)
		page.draw_line(Vector2(500, 0), Vector2(500, r.size.y), Color(Palette.ROSE, 0.35), 1.2)
		page.draw_line(Vector2(596, 0), Vector2(596, r.size.y), Color(Palette.ROSE, 0.35), 1.2)
		for k in range(1, maxi(1, mini(sales.size(), ROWS))):
			page.draw_line(Vector2(0, 38 + k * ROW_H), Vector2(r.size.x, 38 + k * ROW_H), Color(Palette.TEAL, 0.15), 1.0)
		page.draw_string(Palette.font_ui_black, Vector2(14, 25), "SOLD AT THE TAG", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.INK_SOFT)
		page.draw_string(Palette.font_ui_black, Vector2(500, 25), "PRICE", HORIZONTAL_ALIGNMENT_CENTER, 96, 13, Palette.INK_SOFT)
		page.draw_string(Palette.font_ui_black, Vector2(596, 25), "DOT'S CUT", HORIZONTAL_ALIGNMENT_CENTER, 94, 13, Palette.INK_SOFT)
		page.draw_rect(r, Color(Palette.INK, 0.35), false, 1.2)
		if sales.is_empty():
			page.draw_string(Palette.font_hand, Vector2(24, 38 + 34), "Nothing sold. Nobody would pay the tag.", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Palette.INK_SOFT))
	for k in shown:
		var s: Dictionary = sales[k]
		var y := 38.0 + k * ROW_H
		var art := BL.art({"id": str(s.id), "uid": "dot%d" % k, "condition": 90, "dirt": 0}, 42)
		art.position = Vector2(10, y + 4)
		page.add_child(art)
		var face := TextureRect.new()
		face.texture = RB.face_texture(str(s.cid))
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		face.size = Vector2(34, 34)
		face.position = Vector2(456, y + 8)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(face)
		var nm := str(ItemDB.get_def(str(s.id)).get("name", s.id))
		var line := Control.new()
		line.position = Vector2(0, y)
		line.size = Vector2(690, ROW_H)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.draw.connect(func():
			line.draw_string(Palette.font_ui_bold, Vector2(62, 22), _fit_t(nm, 16, 384), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK)
			line.draw_string(Palette.font_hand, Vector2(62, 44), "to %s" % str(s.get("name", BL.cname(str(s.cid)))), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("#2b4a7a"))
			line.draw_string(Palette.font_hand, Vector2(500, 34), Palette.money_str(int(s.price)), HORIZONTAL_ALIGNMENT_CENTER, 96, 25, Palette.INK)
			line.draw_string(Palette.font_hand, Vector2(596, 34), "−" + Palette.money_str(int(s.get("cut", 0))), HORIZONTAL_ALIGNMENT_CENTER, 94, 25, Palette.DANGER))
		page.add_child(line)
	if sales.size() > shown:
		var rest := 0
		for s in sales.slice(shown):
			rest += int(s.price)
		var more := Palette.label("… and %d more (%s)" % [sales.size() - shown, Palette.money_str(rest)], Palette.font_hand, 22, Palette.INK_SOFT)
		more.position = Vector2(62, 38 + shown * ROW_H + 10)
		page.add_child(more)
	return page

## "3 walked out over the tag: ..." with who, what and the tag they balked at.
func _walkouts(walks: Array) -> Control:
	var vis := int(lg.get("visitors", 0))
	var txt := ""
	if walks.is_empty():
		txt = "%d browser%s came by. Nobody walked out over a tag." % [vis, "" if vis == 1 else "s"]
	else:
		var bits: Array = []
		for w in walks.slice(0, 3):
			bits.append("%s balked at %s for %s" % [str(w.name), Palette.money_str(int(w.ask)), DM._item_name(str(w.id))])
		txt = "[b]%s over the tag[/b] (Dot doesn't haggle): %s%s." % ["%d walked out" % walks.size() if walks.size() > 1 else "One walked out", "; ".join(bits), ("; +%d more" % (walks.size() - 3)) if walks.size() > 3 else ""]
		txt += " %d browser%s in all." % [vis, "" if vis == 1 else "s"]
	var asked: Array = lg.get("asked", [])
	if not asked.is_empty():
		var names: Array = []
		for cid in asked:
			names.append(BL.cname(str(cid)))
		txt += " %s asked after %s request; Dot said you'd be back." % [" and ".join(names), "their" if names.size() > 1 else "a"]
	var r := para(txt, 18, 690)
	r.add_theme_font_override("normal_font", Palette.font_ui_semibold)
	r.add_theme_font_override("bold_font", Palette.font_ui_black)
	r.add_theme_color_override("default_color", Palette.INK)
	return r

func _fit_t(t: String, fs: int, w: float) -> String:
	var f: Font = Palette.font_ui_bold
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return t
	while t.length() > 1 and f.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		t = t.substr(0, t.length() - 1)
	return t + "…"
