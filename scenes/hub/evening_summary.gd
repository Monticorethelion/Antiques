extends PModal
## Evening ledger (P8): today's money in/out from GameState.ledger, what you bought and sold,
## rent countdown, workbench jobs and a peek at tomorrow. Closes with "sleep" or null.
## Rework step 13: a "This evening" strip above the buttons: tonight's evening visits, from four until six
## (a button per friend expecting you: their cameo, "Pie at the diner with Dot", "ends the day · +7
## warmth" or "just company this week"; closes with "visit:<npc>"), or a line saying why not (too early,
## too late: you set off by six; the rent first; nobody tonight, and who's expecting you next).

const CH := preload("res://autoload/chapters.gd")
const HV := preload("res://scenes/hub/hub_venues.gd")
const PA := preload("res://scenes/notebook/people_art.gd")
const Visits := preload("res://scenes/hub/visits.gd")
const FR := preload("res://autoload/friendship.gd")

var can_cancel := true

static func present() -> String:
	var m = load("res://scenes/hub/evening_summary.gd").new()
	m.can_cancel = GameState.minutes_left_today() > 0
	m.dismissable = m.can_cancel
	PModal.root_add(m)
	var r = await m.closed
	return str(r) if r != null else ""

func _build() -> void:
	panel_size = Vector2(1000, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 30
	var s := GameState.day_summary()
	var early := GameState.minute < 1020
	var title := Palette.label("The day so far" if early else "Evening ledger", Palette.font_title_bold, 34, Palette.INK)
	var sub_t := "%s, Day %d  ·  %s" % [Palette.weekday(GameState.day), GameState.day, Palette.time_str(mini(GameState.minute, 1440 - 1))]
	if early and can_cancel:
		sub_t += "  ·  locking up early skips the rest of today"
	var sub := Palette.label(sub_t, Palette.font_ui_bold, 16, Palette.ink(Palette.DANGER) if early else Palette.INK_SOFT)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hv.add_child(title)
	hv.add_child(sub)
	body.add_child(hv)
	body.add_child(ornament())
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 26)
	# A busy day can hold more than fits on screen: the ledger scrolls, the buttons below never move.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = false
	scroll.add_child(cols)
	preload("res://ui/scroll_fade.gd").on(scroll)
	body.add_child(scroll)
	var eve_opts: Array = Visits.evening_options()
	var eve_note := Visits.evening_note() if eve_opts.is_empty() else ""
	var foots: Array = eve_opts.slice(0, 3).map(func(o): return _foot(o, eve_opts.size()))
	var foot_n := 1   # the most lines any of the buttons needs
	for f in foots:
		foot_n = maxi(foot_n, f.size())
	var strip_h := 76.0 + 20.0 * foot_n if not eve_opts.is_empty() else (40.0 if eve_note != "" else 0.0)
	var refit := func():
		var max_h := maxf(200.0, get_viewport().get_visible_rect().size.y - 300.0 - strip_h)
		var want := cols.get_combined_minimum_size()
		scroll.custom_minimum_size = Vector2(want.x + (Palette.SCROLL_W + 4.0 if want.y > max_h else 0.0), minf(want.y, max_h))
	cols.minimum_size_changed.connect(refit)
	get_viewport().size_changed.connect(refit)
	# --- left: money -------------------------------------------------------------------------
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(440, 0)
	left.add_theme_constant_override("separation", 8)
	cols.add_child(left)
	var totals := HBoxContainer.new()
	totals.add_theme_constant_override("separation", 10)
	left.add_child(totals)
	totals.add_child(_stat("Money in", "+" + Palette.money_str(int(s.income)), Palette.MONEY))
	totals.add_child(_stat("Money out", "-" + Palette.money_str(int(s.expenses)), Palette.DANGER))
	var net := int(s.net)
	totals.add_child(_stat("Net today", ("+" if net >= 0 else "-") + Palette.money_str(absi(net)), Palette.MONEY if net >= 0 else Palette.DANGER))
	var lines := Control.new()
	var entries: Array = (s.entries as Array).duplicate()
	entries.reverse()
	var shown := entries.slice(0, 7)
	lines.custom_minimum_size = Vector2(440, maxf(60, 34 * shown.size() + 16))
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.draw.connect(func():
		var y := 8.0
		if shown.is_empty():
			lines.draw_string(Palette.font_hand, Vector2(6, 34), "Not a cent changed hands today.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Palette.INK_SOFT)
		for e in shown:
			var a := int(e.amount)
			var kind := GameState.ledger_kind(e)
			var ic: String = {"sale": "coin", "rent": "rent", "stock": "bag", "upgrade": "sparkle", "costs": "tag", "other_in": "plus"}.get(kind, "coin")
			var col := Palette.MONEY if a >= 0 else Palette.DANGER
			PIcons.draw(lines, ic, Vector2(14, y + 14), 18, col)
			var reason := str(e.reason)
			if reason == "":
				reason = "Miscellaneous"
			var maxw := lines.size.x - aw_of(a) - 60.0
			if reason.ends_with(" on Swapline") and Palette.font_ui_semibold.get_string_size(reason, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x > maxw:
				reason = reason.trim_suffix(" on Swapline").trim_prefix("Sold ") + " (Swapline)"
			if reason.find(": ") > 0 and Palette.font_ui_semibold.get_string_size(reason, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x > maxw:
				# "Second Chances: Walnut Tambour Mantel Clock" -> the piece's name is the useful part
				reason = reason.substr(reason.find(": ") + 2)
			while reason.length() > 6 and Palette.font_ui_semibold.get_string_size(reason, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x > maxw:
				reason = reason.substr(0, reason.length() - 2).strip_edges() + "…"
			lines.draw_string(Palette.font_ui_semibold, Vector2(32, y + 20), reason, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Palette.INK)
			var amt := ("+" if a >= 0 else "-") + Palette.money_str(absi(a))
			var aw := Palette.font_ui_black.get_string_size(amt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			lines.draw_string(Palette.font_ui_black, Vector2(lines.size.x - aw - 6, y + 20), amt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)
			# dotted leader
			var x0 := 40.0 + minf(maxw, Palette.font_ui_semibold.get_string_size(reason, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x)
			var x := x0 + 6
			while x < lines.size.x - aw - 14:
				lines.draw_circle(Vector2(x, y + 18), 1.0, Color(Palette.INK, 0.3))
				x += 7
			y += 34
		if entries.size() > shown.size():
			lines.draw_string(Palette.font_hand, Vector2(32, y + 16), "...and %d more in the office ledger" % (entries.size() - shown.size()), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.INK_SOFT))
	left.add_child(lines)
	# --- right: finds, rent, tomorrow ---------------------------------------------------------
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(470, 0)
	right.add_theme_constant_override("separation", 10)
	cols.add_child(right)
	right.add_child(_section("Today's finds"))
	var acq: Array = s.acquired
	if acq.is_empty():
		right.add_child(_hand("Nothing new came home today.", Palette.INK_SOFT))
	else:
		var spent := 0
		for a in acq:
			spent += int(a.paid)
		right.add_child(_hand("%d item%s came home, %s spent. Price paid under each:" % [acq.size(), "" if acq.size() == 1 else "s", Palette.money_str(spent)], Palette.INK_SOFT))
		var grid := HBoxContainer.new()
		grid.add_theme_constant_override("separation", 8)
		var nread := 0
		var nfake := 0
		var stamp := ""
		for a in acq:
			var it := GameState.get_item(str(a.get("uid", "")))
			if it.has("spec_read"):
				nread += 1
				stamp = str(it.spec_read.get("stamp", ""))
				if not bool(it.get("authentic", true)):
					nfake += 1
		for a in acq.slice(0, 6):
			grid.add_child(_thumb(str(a.id), int(a.paid), GameState.get_item(str(a.get("uid", "")))))
		right.add_child(grid)
		if nread > 0:
			var rl := _hand("[b]%s[/b] read %s on sight%s" % [stamp.capitalize() if nread == 1 else "Your specialties", "it" if acq.size() == 1 else ("%d of them" % nread), (": %d fake caught before it reached a shelf." % nfake) if nfake > 0 else ", estimates already pencilled in."], Palette.PLUM)
			right.add_child(rl)
		if acq.size() > 6:
			right.add_child(_hand("+%d more in the stockroom" % (acq.size() - 6), Palette.INK_SOFT))
	var sold: Array = s.sold
	right.add_child(_section("Sold"))
	if sold.is_empty():
		right.add_child(_hand("No sales today. Tomorrow's another shelf.", Palette.INK_SOFT))
	else:
		var names: Array = []
		for x in sold.slice(0, 4):
			names.append("%s (%s)" % [str(x.name), Palette.money_str(int(x.amount))])
		var more := "" if sold.size() <= 4 else ", +%d more" % (sold.size() - 4)
		right.add_child(_hand(", ".join(names) + more, Palette.MONEY.darkened(0.2)))
	right.add_child(_section("Coming up"))
	var dl := GameState.days_until_rent()
	var w := (GameState.day - 1) / 7 + 1
	var rent := GameState.rent_for_week(w)
	# Benny's loan is taken with the rent, but only the rent can end the lease
	var debt := GameState.debt_due(w)
	if dl == 0:
		var ok := GameState.money >= rent
		var how := "You're %s short, and a rent the till can't cover ends the lease." % Palette.money_str(rent - GameState.money)
		if ok:
			how = "You're covered."
			if debt > 0:
				how = ("You're covered, and Benny's %s goes back to him with it." if GameState.money >= rent + debt else "You're covered. Benny's %s waits till you can pay both.") % Palette.money_str(debt)
		right.add_child(_hand("Rent is due TONIGHT: %s. %s" % [Palette.money_str(rent), how], Palette.MONEY.darkened(0.2) if ok else Palette.DANGER))
	else:
		right.add_child(_hand("Rent %s%s due in %d day%s (you have %s)." % [Palette.money_str(rent), "" if debt <= 0 else " and Benny's %s" % Palette.money_str(debt), dl, "" if dl == 1 else "s", Palette.money_str(GameState.money)], Palette.INK))
	var jobs := 0
	var tomorrow_abs := (GameState.day + 1) * 1440 + GameState.day_start_minute()
	for j in GameState.workshop_jobs:
		if int(j.get("done_at_abs_minute", 0)) <= tomorrow_abs:
			jobs += 1
	if jobs > 0:
		right.add_child(_hand("%d workbench job%s will be done by morning." % [jobs, "" if jobs == 1 else "s"], Palette.WOOD_DARK))
	var tm := GameState.day + 1
	var bits: Array = []
	if GameState.venue_open("estate", tm):
		bits.append("an estate sale")
	if GameState.venue_open("auction", tm):
		bits.append("a storage auction")
	right.add_child(_hand("Tomorrow is %s%s." % [Palette.weekday(tm), (": " + " and ".join(bits)) if not bits.is_empty() else ""], Palette.PLUM))
	refit.call()
	# rw13: this evening
	if not eve_opts.is_empty():
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 12)
		var cap := Palette.label("THIS EVENING\n(one visit)", Palette.font_ui_black, 16, Palette.PLUM)
		cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(cap)
		for i in foots.size():
			row.add_child(_visit_btn(eve_opts[i], eve_opts.size(), foots[i], foot_n))
		body.add_child(row)
	elif eve_note != "":
		var nl := _hand(eve_note, Palette.PLUM)
		nl.custom_minimum_size.x = 900
		body.add_child(nl)
	# buttons
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 22)
	body.add_child(btns)
	if can_cancel:
		var no := BrassButton.make("Not yet", "paper", 200)
		no.pressed.connect(func(): close(null))
		btns.add_child(no)
	var go := BrassButton.make("Lock up & sleep", "night", 300)
	go.icon_name = "play"
	go.pressed.connect(func(): close("sleep"))
	btns.add_child(go)

## The words under a visit, line by line: "ends the day", what it brings, and the gift that goes along. The
## first line has the moon in front of it. A line may go down to size 16 to fit. (rw15: a chapter is the whole evening: no gift is given in it.)
func _foot(o: Dictionary, n: int) -> Array:
	var npc := str(o.npc)
	var t := "ends the day · " + FR.visit_note(npc, true) + Visits.gift_note(npc, true)
	if not CH.ready_at(npc, str(o.get("spot", ""))).is_empty():
		t = "ends the day · a chapter of %s story" % CH.pron(npc)
	var out: Array = []
	for part in t.split(" · "):
		var tryl: String = part if out.is_empty() else str(out[-1]) + " · " + part
		if out.is_empty() or Palette.font_hand.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > _foot_w(n, out.size() - 1):
			out.append(part)
		else:
			out[-1] = tryl
	return out

func _foot_w(n: int, line: int) -> float:
	return _btn_w(n) - (108.0 if line == 0 else 84.0)

func _btn_w(n: int) -> float:
	return 380.0 if n <= 2 else 270.0

## A tonight's-visit button: their cameo, the visit ("Pie at the diner with Dot") and the words under it
## (`foot`); as tall as the row's longest needs (`foot_n` lines).
func _visit_btn(o: Dictionary, n: int, foot: Array, foot_n: int) -> Control:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, empty)
	var w := _btn_w(n)
	b.custom_minimum_size = Vector2(w, 62 + 20 * foot_n)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var npc := str(o.npc)
	var lbl := str(o.get("label", "Visit " + str(o.name)))
	# rw15: tonight is their chapter
	var story := not CH.ready_at(npc, str(o.get("spot", ""))).is_empty()
	b.set_meta("npc", npc)
	b.set_meta("story", story)
	b.set_meta("foot", foot)
	b.tooltip_text = lbl
	b.draw.connect(func():
		var r := Rect2(Vector2(2, 2), b.size - Vector2(4, 4))
		var down := b.button_pressed
		Palette.draw_round_rect(b, r, 12, Color("#2c3550") if not down else Color("#3a4566"), Palette.BRASS, 2)
		PA.draw_cameo(b, Vector2(40, r.get_center().y), 22, 27, npc, "smile", false, Color("#d9cfe6"), 1.15)
		var fs := 17
		var tw := w - 92.0
		var lines := _wrap2(lbl, tw, fs)
		var up := 10.0 * (foot_n - foot.size())   # fewer lines than the row's longest: in the middle
		var y := up + (34.0 if lines.size() > 1 else 44.0)
		for ln in lines:
			b.draw_string(Palette.font_ui_black, Vector2(76, y), str(ln), HORIZONTAL_ALIGNMENT_LEFT, tw, fs, Palette.PAPER_LIGHT)
			y += 21.0
		var fy := r.end.y - 8.0 - up - 20.0 * (foot.size() - 1)
		HubGlyphs.draw(b, "moon", Vector2(87, fy - 7), 24, Palette.BRASS_LIGHT)
		if story:
			# rw15: their chapter plays tonight: a rose tag on the button's corner, and the foot says so
			var tg := "ON %s MIND" % CH.pron(npc).to_upper()
			var tw2 := Palette.font_ui_black.get_string_size(tg, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 18.0
			var tr := Rect2(r.end.x - tw2 - 6.0, r.position.y - 8.0, tw2, 22.0)
			Palette.draw_round_rect(b, tr, 6, Color("#a8443a"), Palette.PAPER_LIGHT, 1)
			b.draw_string(Palette.font_ui_black, Vector2(tr.position.x + 9, tr.position.y + 16), tg, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
		for i in foot.size():
			b.draw_string(Palette.font_hand, Vector2(100 if i == 0 else 76, fy + 20.0 * i), str(foot[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, ScreenFit.text_size(Palette.font_hand, str(foot[i]), _foot_w(n, i), 18, 16), Palette.BRASS_LIGHT))
	b.button_down.connect(func(): b.queue_redraw())
	b.button_up.connect(func(): b.queue_redraw())
	b.pressed.connect(func(): close("visit:" + npc))
	return b

## Wraps t to at most two lines of width w.
func _wrap2(t: String, w: float, fs: int) -> Array:
	var out: Array = []
	var cur := ""
	for word in t.split(" "):
		var tryl := word if cur == "" else cur + " " + word
		if Palette.font_ui_black.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = tryl
	if cur != "":
		out.append(cur)
	return out.slice(0, 2)

func _stat(cap: String, val: String, col: Color) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(140, 74)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.size)
		Palette.draw_round_rect(c, r, 10, Color(col, 0.08), Color(col, 0.35), 2)
		c.draw_string(Palette.font_ui_bold, Vector2(12, 24), cap.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
		c.draw_string(Palette.font_ui_black, Vector2(12, 58), val, HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 16, 26, col))
	return c

func _section(t: String) -> Control:
	var l := Palette.label(t.to_upper(), Palette.font_ui_black, 16, Palette.ink(Palette.TEAL))
	return l

func _hand(t: String, col: Color) -> RichTextLabel:
	var r := para(t, 21, 470)
	r.add_theme_font_override("normal_font", Palette.font_hand)
	r.add_theme_color_override("default_color", col)
	return r

func _thumb(id: String, paid: int, inst: Dictionary = {}) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(72, 90)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex: Texture2D = ItemDB.thumb(id, 128) if ItemDB.has_method("thumb") else null
	c.draw.connect(func():
		var r := Rect2(Vector2(0, 0), Vector2(72, 72))
		Palette.draw_round_rect(c, r, 8, Palette.PAPER_DARK, Color(Palette.INK, 0.4), 1)
		if tex:
			c.draw_texture_rect(tex, r.grow(-6), false)
		var t := Palette.money_str(paid) if paid > 0 else "a gift"
		var tw := Palette.font_hand.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		c.draw_string(Palette.font_hand, Vector2(36 - tw * 0.5, 91), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Palette.INK)
		if inst.has("spec_read"):
			# the specialist's seal: READ (or FAKE) stamped on the corner
			var fake := not bool(inst.get("authentic", true))
			var sc := Palette.DANGER if fake else Palette.PLUM
			var lab := "FAKE" if fake else "READ"
			c.draw_set_transform(Vector2(47, 14), 0.2, Vector2.ONE)
			var lw := Palette.font_ui_black.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			c.draw_rect(Rect2(-lw * 0.5 - 5, -9, lw + 10, 18), Color(Palette.PAPER, 0.92))
			c.draw_rect(Rect2(-lw * 0.5 - 5, -9, lw + 10, 18), sc, false, 2.0)
			c.draw_string(Palette.font_ui_black, Vector2(-lw * 0.5, 5), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, sc)
			c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE))
	return c

func aw_of(a: int) -> float:
	var amt := ("+" if a >= 0 else "-") + Palette.money_str(absi(a))
	return Palette.font_ui_black.get_string_size(amt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
