extends PModal
## Rework step 22: the free-play year's card (scenes/hub/year_end.gd present):
##   "end"   the year in the ledger (left: a column of figures from YE.year_stats) beside Dot's list (right)
##   "list"  Dot's list on its own (the first morning you play on, and any day from the Office's books)
## Dot's list: a row per project (YE.PROJECTS): its name, Dot's line, what it does, the price and a Fund button
## (a brass DONE stamp once it's paid for; greyed with the reason when the till can't cover it). Funding asks
## first (ConfirmDialog), then the row stamps itself and the till on the card updates.
##   await YearCard.present("end", YE.year_stats(y))

const YE := preload("res://scenes/hub/year_end.gd")

var kind := "list"
var st: Dictionary = {}
var _rows := {}
var _till: Label

static func present(k: String, s: Dictionary) -> void:
	var m = load("res://scenes/hub/year_card.gd").new()
	m.kind = k
	m.st = s
	PModal.root_add(m)
	await m.closed

func _init() -> void:
	super()
	panel_size = Vector2(1080, 0)
	dismissable = false

func _build() -> void:
	panel.padding = 22
	body.add_theme_constant_override("separation", 8)
	var end := kind == "end"
	var kick := Palette.label(("YEAR %d AT THE MAGPIE'S NEST" % int(st.get("y", 2))) if end else "THE MAGPIE'S NEST  ·  A FREE-PLAY YEAR", Palette.font_ui_black, 16, Palette.ink(Palette.BRASS_DARK))
	kick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(kick)
	body.add_child(heading("The year in the ledger" if end else "Dot's list", 30))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(cols)
	if end:
		cols.add_child(_ledger())
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	cols.add_child(right)
	var lw := 680 if end else 980
	var y := YE.year_of()
	var lh := Palette.label("DOT'S LIST FOR YEAR %d  ·  things the Nest could use (every stall feels them)" % y, Palette.font_ui_black, 16, Palette.INK_SOFT)
	right.add_child(lh)
	# a scrolling column when last year's leftovers make it long (it never pushes the buttons off the card)
	var ids: Array = YE.list()
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(lw, mini(ids.size(), 3) * (_row_h(lw) + 6.0))
	right.add_child(sc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	sc.add_child(col)
	preload("res://ui/scroll_fade.gd").on(sc)
	for id in ids:
		var r := _project_row(str(id), lw - (Palette.SCROLL_W + 4 if ids.size() > 3 else 0))
		_rows[str(id)] = r
		col.add_child(r)
	var nf := YE.name_over()
	if nf > 0:
		var nl := Palette.label("The Nest's name past its tier (+%d): +%d%% browsers every day (+1%% per %d points, +%d%% at most)" % [nf, int(round((YE.name_factor() - 1.0) * 100.0)), YE.NAME_STEP, int(YE.NAME_CAP * 100)], Palette.font_ui_bold, 16, Palette.TEAL.darkened(0.2))
		right.add_child(nl)
	_till = Palette.label("", Palette.font_ui_bold, 17, Palette.INK_SOFT)
	_till.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_till)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(btns)
	var go := BrassButton.make("Back to the Nest", "teal", 300)
	go.pressed.connect(func(): close(true))
	btns.add_child(go)
	_refresh()

func _refresh() -> void:
	_till.text = "In the till: %s  ·  kept back for rent: %s" % [Palette.money_str(GameState.money), Palette.money_str(YE.keep_back())]
	for id in _rows:
		_rows[id].queue_redraw()
		var b: BrassButton = _rows[id].get_meta("btn")
		var why := YE.can_fund(id)
		b.visible = not YE.funded(id)
		b.disabled = why != ""

## The year's figures, a column on paper.
func _ledger() -> Control:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(300, 0)
	v.add_theme_constant_override("separation", 6)
	var rows := [
		["Sold over the counter", "%s  ·  %d pieces" % [Palette.money_str(int(st.get("sold", 0))), int(st.get("n", 0))]],
		["The best sale yet", ("%s, %s" % [str(st.get("best_name", "")), Palette.money_str(int(st.get("best", 0)))]) if int(st.get("best", 0)) > 0 else "Still to come"],
		["The Larkspur set", "%d of 5 home" % int(st.get("pieces", 0))],
		["The Nest's name", str(st.get("tier_name", ""))],
		["The town's festivals", "%d of 3 this year" % mini(3, int(st.get("fs", 0)))],
		["Dot's list", "%d done this year  ·  %s spent" % [int(st.get("proj_n", 0)), Palette.money_str(int(st.get("proj_spent", 0)))]],
		["Kindred spirits", str(int(st.get("kindred", 0)))],
		["Regulars become friends", str(int(st.get("regulars", 0)))],
	]
	for r in rows:
		var h := VBoxContainer.new()
		h.add_theme_constant_override("separation", 0)
		var a := Palette.label(str(r[0]).to_upper(), Palette.font_ui_black, 16, Palette.INK_SOFT)
		var b := Palette.label(str(r[1]), Palette.font_body_bold, 19, Palette.INK)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(300, 0)
		h.add_child(a)
		h.add_child(b)
		v.add_child(h)
	return v

## In the narrow column what a project is runs to three lines.
func _row_h(w: int) -> float:
	return 118.0 if w > 700 else 128.0

func _project_row(id: String, w: int) -> Control:
	var p: Dictionary = YE.PROJECTS[id]
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, _row_h(w))
	c.draw.connect(func():
		var done := YE.funded(id)
		var r := Rect2(Vector2(0, 2), c.size - Vector2(0, 4))
		Palette.draw_round_rect(c, r, 10, Palette.PAPER_LIGHT if not done else Color(Palette.PAPER_DARK, 0.5), Color(Palette.INK, 0.2), 2)
		# the name shrinks to fit its column rather than being cut ("...the 1952 photograp")
		var nfs := 17
		while nfs > 12 and Palette.font_ui_black.get_string_size(str(p.name), HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > w - 220:
			nfs -= 1
		c.draw_string(Palette.font_ui_black, Vector2(16, 28), str(p.name), HORIZONTAL_ALIGNMENT_LEFT, w - 220, nfs, Palette.INK)
		c.draw_multiline_string(Palette.font_body, Vector2(16, 50), str(p.blurb), HORIZONTAL_ALIGNMENT_LEFT, w - 220, 16, 3, Palette.INK_SOFT)
		c.draw_string(Palette.font_ui_bold, Vector2(16, c.size.y - 10), "%s  ·  the Nest's name +%d" % [str(p.effect), int(p.pts)], HORIZONTAL_ALIGNMENT_LEFT, w - 220, ScreenFit.text_size(Palette.font_ui_bold, "%s  ·  the Nest's name +%d" % [str(p.effect), int(p.pts)], w - 220, 16), Palette.TEAL.darkened(0.2))
		c.draw_string(Palette.font_ui_black, Vector2(w - 196, 30), Palette.money_str(int(p.cost)) + ("" if str(p.lasts) == "always" else " / yr"), HORIZONTAL_ALIGNMENT_CENTER, 180, 20, Palette.ink(Palette.MONEY))
		if done:
			var sr := Rect2(Vector2(w - 180, 44), Vector2(150, 44))
			c.draw_rect(sr, Color(Palette.BRASS_DARK, 0.15))
			c.draw_rect(sr, Palette.BRASS_DARK, false, 2.0)
			c.draw_string(Palette.font_ui_black, sr.position + Vector2(0, 30), "DONE" if str(p.lasts) == "always" else "THIS YEAR", HORIZONTAL_ALIGNMENT_CENTER, sr.size.x, 20 if str(p.lasts) == "always" else 17, Palette.ink(Palette.BRASS_DARK))
		elif YE.can_fund(id) != "":
			c.draw_string(Palette.font_hand, Vector2(w - 196, 112), YE.can_fund(id), HORIZONTAL_ALIGNMENT_CENTER, 180, 16, Palette.ink(Palette.ROSE)))
	var b := BrassButton.make("Pay for it", "plum", 170)
	b.position = Vector2(w - 190, 38)
	b.custom_minimum_size = Vector2(170, 64)
	b.pressed.connect(func():
		var ok: bool = await ConfirmDialog.ask(str(p.name), "%s\n\nIt costs [b]%s[/b]: %s, and the Nest's name +%d. Every stall at the Nest feels it." % [str(p.blurb), Palette.money_str(int(p.cost)), str(p.effect).to_lower(), int(p.pts)], "Pay %s" % Palette.money_str(int(p.cost)), "Not yet", "plum")
		if ok and YE.fund(id):
			PSfx.play("coin", 1.0, -4.0)
			Toast.show_toast("Dot crossed it off her list: %s." % str(p.name).to_lower(), "good", "sparkle", 4.0)
		_refresh())
	c.add_child(b)
	c.set_meta("btn", b)
	return c
