extends PModal
## Ledger & stats board (P8): the season so far — totals, a 7-day in/out chart, rent history and the
## Larkspur Set's progress, laid out like a page from Dot's account book.

static func present() -> void:
	var m = load("res://scenes/office/ledger_board.gd").new()
	PModal.root_add(m)
	await m.closed

func _build() -> void:
	panel_size = Vector2(1160, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 26
	body.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	body.add_child(head)
	var t := Palette.label("The Books", Palette.font_title_bold, 32, Palette.INK)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var sub := Palette.label((("Day %d of 84" % GameState.day) if GameState.day <= GameState.SEASON_DAYS else ("Day %d  ·  free-play year" % GameState.day)) + ("  ·  %s  ·  %s" % [Palette.weekday(GameState.day), load("res://scenes/hub/season_end.gd").week_name()]), Palette.font_ui_bold, 16, Palette.INK_SOFT)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sub)
	# rw22: Dot's list (the free-play years' projects), always open from the books while you play on
	var YE = load("res://scenes/hub/year_end.gd")
	if YE.playing_on():
		var n: int = YE.open_count()
		var lb := BrassButton.make("Dot's list" + (" (%d)" % n if n > 0 else ""), "plum", 220, 64)
		lb.pressed.connect(func():
			await YE.present("open")
			close(null))
		head.add_child(lb)
	var close_b := IconButton.make("close", "", 52)
	close_b.custom_minimum_size = Vector2(72, 66)
	close_b.pressed.connect(func(): close(null))
	head.add_child(close_b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	body.add_child(row)
	# --- stats grid -----------------------------------------------------------------------
	var st := GameState.stats
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	row.add_child(grid)
	var cells := [
		["Cash on hand", Palette.money_str(GameState.money), Palette.MONEY],
		["Total sales", Palette.money_str(int(st.get("sold_total", 0))), Palette.MONEY],
		["Pieces sold", str(int(st.get("sold_count", 0))), Palette.TEAL],
		["Best sale", Palette.money_str(int(st.get("best_sale", 0))), Palette.PLUM],
		["Pieces bought", str(int(st.get("bought_count", 0))), Palette.WOOD],
		["Spent on stock", Palette.money_str(int(st.get("spent_items", 0))), Palette.ROSE],
		["Rent paid", Palette.money_str(int(st.get("rent_paid", 0))), Palette.DANGER],
		["Reputation", "%d · %s" % [GameState.reputation, GameState.reputation_title()], Palette.BRASS_DARK],
	]
	for c in cells:
		grid.add_child(_cell(c[0], c[1], c[2], str(st.get("best_sale_name", "")) if c[0] == "Best sale" else ""))
	# --- right column ----------------------------------------------------------------------
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)
	right.add_child(_chart())
	var lower := HBoxContainer.new()
	lower.add_theme_constant_override("separation", 14)
	right.add_child(lower)
	lower.add_child(_rent_card())
	lower.add_child(_larkspur_card())

func _cell(cap: String, val: String, col: Color, note: String = "") -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(206, 104)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		Palette.draw_round_rect(c, Rect2(Vector2.ZERO, c.size), 10, Color(col, 0.08), Color(col, 0.4), 2)
		c.draw_string(Palette.font_ui_bold, Vector2(14, 26), cap.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
		c.draw_string(Palette.font_ui_black, Vector2(14, 64), val, HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 22, 24 if val.length() < 12 else 18, col.darkened(0.1))
		if note != "":
			c.draw_string(Palette.font_hand, Vector2(14, 92), note, HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 22, 18, Palette.INK_SOFT))
	return c

func _chart() -> Control:
	var days: Array = GameState.recent_days(7)
	var c := Control.new()
	c.custom_minimum_size = Vector2(650, 236)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.size)
		Palette.draw_round_rect(c, r, 12, Color("#f7efdc"), Color(Palette.INK, 0.25), 2)
		c.draw_string(Palette.font_ui_black, Vector2(16, 28), "THE LAST SEVEN DAYS", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK)
		c.draw_circle(Vector2(r.size.x - 200, 22), 6, Palette.MONEY)
		c.draw_string(Palette.font_ui_bold, Vector2(r.size.x - 188, 27), "Money in", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
		c.draw_circle(Vector2(r.size.x - 100, 22), 6, Palette.ROSE)
		c.draw_string(Palette.font_ui_bold, Vector2(r.size.x - 88, 27), "Money out", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
		var top := 0
		for d in days:
			top = maxi(top, maxi(int(d.in), int(d.out)))
		top = maxi(top, 50)
		var base_y := r.size.y - 40.0
		var h := base_y - 52.0
		# grid lines
		for k in 4:
			var gy := base_y - h * k / 3.0
			c.draw_line(Vector2(56, gy), Vector2(r.size.x - 16, gy), Color(Palette.INK, 0.08 if k > 0 else 0.4), 1.0)
			var lab := Palette.money_str(int(top * k / 3.0))
			c.draw_string(Palette.font_ui_semibold, Vector2(8, gy + 5), lab, HORIZONTAL_ALIGNMENT_LEFT, 48, 14, Palette.INK_SOFT)
		var n := maxi(days.size(), 1)
		var slot := (r.size.x - 80.0) / n
		for i in days.size():
			var d: Dictionary = days[i]
			var x := 64.0 + slot * i + slot * 0.5
			var bw := minf(26.0, slot * 0.3)
			var hi := h * float(d.in) / top
			var ho := h * float(d.out) / top
			if hi > 0:
				Palette.draw_round_rect(c, Rect2(x - bw - 2, base_y - hi, bw, hi), 4, Palette.MONEY)
			if ho > 0:
				Palette.draw_round_rect(c, Rect2(x + 2, base_y - ho, bw, ho), 4, Palette.ROSE)
			var today := int(d.day) == GameState.day
			var lab := ("Today" if today else Palette.weekday_short(int(d.day)))
			var lw := Palette.font_ui_bold.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			c.draw_string(Palette.font_ui_bold, Vector2(x - lw * 0.5, base_y + 20), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PLUM if today else Palette.INK_SOFT)
			var net := int(d.in) - int(d.out)
			var ns := ("+" if net >= 0 else "-") + Palette.money_str(absi(net))
			var nw := Palette.font_hand.get_string_size(ns, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			c.draw_string(Palette.font_hand, Vector2(x - nw * 0.5, base_y + 36), ns, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.ink(Palette.MONEY) if net >= 0 else Palette.ink(Palette.DANGER)))
	return c

func _rent_card() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(320, 214)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.size)
		Palette.draw_round_rect(c, r, 12, Color("#f7efdc"), Color(Palette.INK, 0.25), 2)
		c.draw_string(Palette.font_ui_black, Vector2(16, 28), "RENT BOOK", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK)
		var y := 52.0
		var rlog: Array = GameState.rent_log
		var shown := rlog.slice(maxi(0, rlog.size() - 4))
		for e in shown:
			var paid := bool(e.get("paid", false))
			c.draw_string(Palette.font_hand, Vector2(18, y + 6), "Week %d" % int(e.week), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Palette.INK)
			c.draw_string(Palette.font_hand, Vector2(110, y + 6), Palette.money_str(int(e.amount)), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Palette.INK)
			var stc := Palette.MONEY if paid and not bool(e.get("late", false)) else (Palette.BRASS_DARK if paid else Palette.DANGER)
			var stt := "PAID" if paid and not bool(e.get("late", false)) else ("LATE" if paid else "OWED")
			c.draw_set_transform(Vector2(252, y), -0.12, Vector2.ONE)
			c.draw_rect(Rect2(-34, -14, 68, 24), stc, false, 2.5)
			c.draw_string(Palette.font_ui_black, Vector2(-26 if stt != "OWED" else -28, 5), stt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, stc)
			c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			y += 34
		if shown.is_empty():
			c.draw_string(Palette.font_hand, Vector2(18, y + 6), "No rent nights yet.", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Palette.INK_SOFT)
			y += 34
		c.draw_line(Vector2(14, r.size.y - 44), Vector2(r.size.x - 14, r.size.y - 44), Color(Palette.INK, 0.2), 1.0)
		var dl := GameState.days_until_rent()
		var w := (GameState.day - 1) / 7 + 1
		var debt := GameState.debt_due(w)
		var nt := "Next: %s%s %s" % [Palette.money_str(GameState.rent_for_week(w)), "" if debt <= 0 else " and Benny's %s" % Palette.money_str(debt), "tonight" if dl == 0 else ("in %d day%s" % [dl, "" if dl == 1 else "s"])]
		c.draw_string(Palette.font_ui_bold, Vector2(16, r.size.y - 16), nt, HORIZONTAL_ALIGNMENT_LEFT, -1, ScreenFit.text_size(Palette.font_ui_bold, nt, r.size.x - 32, 16), Palette.ink(Palette.DANGER) if dl <= 1 else Palette.INK))
	return c

func _larkspur_card() -> Control:
	var pieces := ["larkspur_teapot", "larkspur_creamer", "larkspur_sugar_bowl", "larkspur_cake_stand", "larkspur_vase"]
	# rw7: ticks from the registry and what you can tell (larkspur.gd player_view): "mine" ticks, a piece in
	# stock you haven't had looked at gets a "?" (real or copy alike), a copy of a piece someone else has too
	var LK = GameState.lark()
	var owned := {}
	var check := {}
	for p in pieces:
		var m := str(LK.player_view(p).mark)
		if m == "mine":
			owned[p] = true
		elif m == "real?":
			check[p] = true
	var c := Control.new()
	c.custom_minimum_size = Vector2(316, 214)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var texs := {}
	for p in pieces:
		texs[p] = ItemDB.thumb(p, 128)
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.size)
		Palette.draw_round_rect(c, r, 12, Color("#eef0e4"), Color(Palette.SAGE.darkened(0.3), 0.5), 2)
		var n := 0
		for p in pieces:
			if owned.has(p):
				n += 1
		c.draw_string(Palette.font_ui_black, Vector2(16, 28), "THE LARKSPUR SET  ·  %d OF 5" % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.TEAL.darkened(0.2))
		for i in pieces.size():
			var p: String = pieces[i]
			var cr := Rect2(14 + i * 60, 52, 56, 70)
			var has := owned.has(p) or check.has(p)
			Palette.draw_round_rect(c, cr, 8, Color(1, 1, 1, 0.5) if has else Color(Palette.INK, 0.06), Color(Palette.SAGE.darkened(0.3), 0.6 if has else 0.25), 1)
			var tex: Texture2D = texs[p]
			if tex:
				c.draw_texture_rect(tex, cr.grow(-4), false, Color(1, 1, 1) if has else Color(0.25, 0.2, 0.18, 0.28))
			if owned.has(p):
				c.draw_circle(cr.end - Vector2(8, 8), 8, Palette.MONEY)
				PIcons.draw(c, "check", cr.end - Vector2(8, 8), 11, Palette.PAPER)
			elif check.has(p):
				c.draw_circle(cr.end - Vector2(8, 8), 9, Palette.PAPER_LIGHT)
				c.draw_arc(cr.end - Vector2(8, 8), 9, 0, TAU, 20, Palette.BRASS.darkened(0.25), 2.0, true)
				c.draw_string(Palette.font_ui_bold, cr.end - Vector2(17, 2), "?", HORIZONTAL_ALIGNMENT_CENTER, 18, 16, Palette.BRASS.darkened(0.3))
		var line := "Rosalind's last ten years, five green pieces." if n < 5 else "Whole again, for the first time since 1927."
		if n < 5 and not check.is_empty():
			line = "%d in stock I haven't had checked. Real?" % check.size()
		c.draw_string(Palette.font_hand, Vector2(16, 152), line, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 22, 18, Palette.INK_SOFT)
		var hint := "Next lead: " + _lead()
		c.draw_string(Palette.font_hand, Vector2(16, 182), hint, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28, 19, Palette.PLUM))
	return c

func _lead() -> String:
	if GameState.flag("knows_unit_31c"):
		return "unit 31C at Pellerin's."
	if GameState.flag("postcard_clue"):
		return "follow the cart. K. Kess-?"
	if GameState.flag("marisol_called"):
		return "the Reyes house sale."
	return "the painters' families."
