extends PModal
## End-of-shift report: a ledger page of the shift's sales (piece, buyer, price, profit), the totals,
## who came in, new regulars and new requests. closed("booth"|"hub")

const BE := preload("res://scenes/booth/beauty.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const RB := preload("res://scenes/booth/requests_board.gd")

var report: Dictionary = {}
## The totals box (takings, profit, who came, appeal, word of mouth).
const TOT_H := 204

func _init() -> void:
	super()
	panel_size = Vector2(1040, 0)
	dismissable = false

func _build() -> void:
	var sales: Array = report.get("sales", [])
	var takings := 0
	var profit := 0
	for s in sales:
		takings += int(s.price)
		profit += int(s.price) - int(s.get("paid", 0))
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 0)
	head.add_child(heading("Shift report", 36))
	var sub := Palette.label("%s · %s – %s" % [Palette.weekday(int(report.get("day", GameState.day))), Palette.time_str(int(report.get("start", 0))), Palette.time_str(int(report.get("end", 0)))], Palette.font_title_italic, 20, Palette.INK_SOFT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(sub)
	body.add_child(head)
	body.add_child(ornament())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	body.add_child(row)
	# --- ledger -------------------------------------------------------------------------------------
	var ledger := Control.new()
	ledger.custom_minimum_size = Vector2(600, 380)
	ledger.draw.connect(func():
		var r := Rect2(Vector2.ZERO, ledger.custom_minimum_size)
		ledger.draw_rect(Rect2(r.position + Vector2(3, 5), r.size), Color(Palette.INK, 0.15))
		ledger.draw_rect(r, Color("#fbf6e6"))
		ledger.draw_line(Vector2(0, 40), Vector2(r.size.x, 40), Color(Palette.ROSE, 0.6), 1.5)
		ledger.draw_line(Vector2(438, 0), Vector2(438, r.size.y), Color(Palette.ROSE, 0.35), 1.2)
		ledger.draw_line(Vector2(516, 0), Vector2(516, r.size.y), Color(Palette.ROSE, 0.35), 1.2)
		for k in 6:
			ledger.draw_line(Vector2(0, 98 + k * 56), Vector2(r.size.x, 98 + k * 56), Color(Palette.TEAL, 0.15), 1.0)
		ledger.draw_string(Palette.font_ui_black, Vector2(14, 27), "SOLD", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
		ledger.draw_string(Palette.font_ui_black, Vector2(438, 27), "PRICE", HORIZONTAL_ALIGNMENT_CENTER, 78, 16, Palette.INK_SOFT)
		ledger.draw_string(Palette.font_ui_black, Vector2(516, 27), "PROFIT", HORIZONTAL_ALIGNMENT_CENTER, 84, 16, Palette.INK_SOFT)
		ledger.draw_rect(r, Color(Palette.INK, 0.35), false, 1.2)
		if sales.is_empty():
			ledger.draw_string(Palette.font_hand, Vector2(30, 120), "No sales this time. Browsers aren't buyers —", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Palette.INK_SOFT)
			ledger.draw_string(Palette.font_hand, Vector2(30, 156), "try fairer tags, cleaner pieces, or their favourites.", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Palette.INK_SOFT))
	row.add_child(ledger)
	var shown := sales.size() if sales.size() <= 6 else 5   # the 6th row says "and N more"
	for k in shown:
		var s: Dictionary = sales[k]
		var y := 44.0 + k * 56.0
		var art := BL.art({"id": str(s.id), "uid": "rep%d" % k, "condition": 90, "dirt": 0}, 50)
		art.position = Vector2(10, y + 2)
		ledger.add_child(art)
		var face := TextureRect.new()
		face.texture = RB.face_texture(str(s.cid))
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		face.size = Vector2(34, 34)
		face.position = Vector2(394, y + 10)
		ledger.add_child(face)
		var nm := str(ItemDB.get_def(str(s.id)).get("name", s.id))
		var tag := ""
		if s.get("request", false):
			tag = "  · request"
		elif str(s.get("set", "")) != "":
			tag = "  · sold as a stack" if str(s.set) == "stack" else ("  · part set" if s.get("part", false) else "  · full set")
		var pr := int(s.price) - int(s.get("paid", 0))
		var line := Control.new()
		line.position = Vector2(0, y)
		line.size = Vector2(600, 56)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.draw.connect(func():
			line.draw_string(Palette.font_ui_bold, Vector2(70, 24), _fit_t(nm, 16, 316), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK)
			line.draw_string(Palette.font_hand, Vector2(70, 46), "to %s%s" % [BL.cname(str(s.cid)), tag], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#2b4a7a"))
			line.draw_string(Palette.font_hand, Vector2(438, 36), Palette.money_str(int(s.price)), HORIZONTAL_ALIGNMENT_CENTER, 78, 24, Palette.INK)
			line.draw_string(Palette.font_hand, Vector2(516, 36), ("+" if pr >= 0 else "−") + Palette.money_str(absi(pr)), HORIZONTAL_ALIGNMENT_CENTER, 84, 24, Palette.ink(Palette.MONEY) if pr >= 0 else Palette.ink(Palette.DANGER)))
		ledger.add_child(line)
	if sales.size() > shown:
		var more := Palette.label("… and %d more" % (sales.size() - shown), Palette.font_hand, 22, Palette.INK_SOFT)
		more.position = Vector2(70, 44 + 5 * 56 + 14)
		ledger.add_child(more)
	# --- totals -------------------------------------------------------------------------------------
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.custom_minimum_size.x = 340
	row.add_child(col)
	var tot := Control.new()
	tot.custom_minimum_size = Vector2(340, TOT_H)
	var wom := BL.word_of_mouth()
	tot.draw.connect(func():
		Palette.draw_round_rect(tot, Rect2(Vector2.ZERO, tot.custom_minimum_size), 12, Palette.PAPER_DARK, Color(Palette.INK, 0.4), 1.5)
		tot.draw_string(Palette.font_ui_black, Vector2(18, 30), "TAKINGS", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
		tot.draw_string(Palette.font_title_black, Vector2(18, 76), Palette.money_str(takings), HORIZONTAL_ALIGNMENT_LEFT, -1, 42, Palette.ink(Palette.MONEY))
		tot.draw_string(Palette.font_ui_black, Vector2(190, 30), "PROFIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
		tot.draw_string(Palette.font_title_bold, Vector2(190, 72), ("+" if profit >= 0 else "−") + Palette.money_str(absi(profit)), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Palette.ink(Palette.MONEY) if profit >= 0 else Palette.ink(Palette.DANGER))
		var vis: Array = report.get("visitors", [])
		var walk := int(report.get("walkouts", 0))
		var t2 := BL.visit_summary(report)
		if walk > 0:
			t2 += " · %d stormed off" % walk
		tot.draw_string(Palette.font_ui_semibold, Vector2(18, 112), t2, HORIZONTAL_ALIGNMENT_LEFT, 310, ScreenFit.text_size(Palette.font_ui_semibold, t2, 310, 16), Palette.INK)
		tot.draw_string(Palette.font_ui_semibold, Vector2(18, 134), "Booth appeal %d · %s" % [int(report.get("appeal", 0)), BL.appeal_word(int(report.get("appeal", 0)))], HORIZONTAL_ALIGNMENT_LEFT, 310, ScreenFit.text_size(Palette.font_ui_semibold, "Booth appeal %d · %s" % [int(report.get("appeal", 0)), BL.appeal_word(int(report.get("appeal", 0)))], 310, 16), Palette.INK_SOFT)
		# rw6: word of mouth: happy sales toward the next reputation point (slower as the name grows)
		tot.draw_line(Vector2(14, 148), Vector2(326, 148), Color(Palette.INK, 0.2), 1.0)
		tot.draw_string(Palette.font_ui_black, Vector2(18, 172), "WORD IS SPREADING", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.ink(Palette.BRASS_DARK))
		var bx := 28.0 + Palette.font_ui_black.get_string_size("WORD IS SPREADING", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var br := Rect2(bx, 161, 322.0 - bx, 12)
		Palette.draw_round_rect(tot, br, 6, Palette.PAPER_LIGHT, Color(Palette.INK, 0.45), 1.2)
		if float(wom.progress) > 0.0:
			Palette.draw_round_rect(tot, Rect2(br.position + Vector2(2, 2), Vector2((br.size.x - 4) * float(wom.progress), br.size.y - 4)), 4, Palette.BRASS)
		var wt := str(wom.text)
		if Palette.font_ui_semibold.get_string_size(wt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > 310.0:
			wt = wt.split(" · ")[0]
		tot.draw_string(Palette.font_ui_semibold, Vector2(18, 194), wt, HORIZONTAL_ALIGNMENT_LEFT, 310, ScreenFit.text_size(Palette.font_ui_semibold, wt, 310, 16), Palette.INK_SOFT))
	col.add_child(tot)
	# who came in
	col.add_child(Palette.label("WHO CAME IN", Palette.font_ui_black, 16, Palette.INK_SOFT))
	var faces := HFlowContainer.new()
	faces.add_theme_constant_override("h_separation", 8)
	faces.add_theme_constant_override("v_separation", 8)
	var buyers := {}
	for s in sales:
		buyers[str(s.cid)] = true
	var vis_list: Array = report.get("visitors", [])
	var compact := vis_list.size() > 5
	if compact:
		faces.add_theme_constant_override("h_separation", 6)
		faces.add_theme_constant_override("v_separation", 4)
	for cid in vis_list:
		faces.add_child(_face_chip(str(cid), buyers.has(str(cid)), (report.get("new_regulars", []) as Array).has(cid), compact))
	col.add_child(faces)
	var per_row := 6 if compact else 5
	var rows := maxi(1, int(ceil(float(vis_list.size()) / float(per_row))))
	var used := TOT_H + 10 + 18 + 10 + rows * (68 if compact else 84) + 10
	var nr: Array = report.get("new_regulars", [])
	var rq: Array = report.get("requests", [])
	var news := ""
	for cid in nr:
		news += "★ %s is a regular now.\n" % BL.cname(str(cid))
	for e in rq:
		news += "✎ %s wants %s\n" % [BL.cname(str(e.cid)), str(ItemDB.get_def(str(e.req.id)).get("name", ""))]
	for e in report.get("fulfilled", []):
		news += "✓ Filled %s's request (+%s)\n" % [BL.cname(str(e.cid)), Palette.money_str(int(e.price))]
	if news != "":
		# the notes scroll inside what's left of the column, so the card never outgrows the screen
		var nl := Palette.label(news.strip_edges(), Palette.font_hand, 20, Color("#2b4a7a"))
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.custom_minimum_size.x = 334 - Palette.SCROLL_W
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size = Vector2(334, clampi(380 - used, 44, 200))
		sc.add_child(nl)
		preload("res://ui/scroll_fade.gd").on(sc)
		col.add_child(sc)
	# --- buttons -------------------------------------------------------------------------------------
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 16)
	body.add_child(brow)
	var told: Array = report.get("word", [])
	if not told.is_empty():
		brow.add_child(_word_note(told))
	if GameState.minutes_left_today() > 0:
		var b1 := BrassButton.make("Back to the booth", "teal", 270, 68)
		b1.icon_name = "home"
		b1.pressed.connect(func(): close("booth"))
		brow.add_child(b1)
		var b2 := BrassButton.make("Head out", "wood", 220, 68)
		b2.icon_name = "back"
		b2.pressed.connect(func(): close("hub"))
		brow.add_child(b2)
	else:
		var b3 := BrassButton.make("Call it a day", "plum", 280, 68)
		b3.icon_name = "home"
		b3.pressed.connect(func(): close("hub"))
		brow.add_child(b3)

## "Word gets round": who's been told about the booth by somebody who only looked (word.gd).
func _word_note(told: Array) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(400, 68)
	var t: String = BL.WD.promise(told[0])
	if told.size() > 1:
		t = "%s and %s may stop by this week." % [BL.WD.who(told[0]), BL.WD.who(told[1])]
	var fs := 22
	while fs > 16 and Palette.font_hand.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, 330, fs).y > Palette.font_hand.get_height(fs) * 2.2:
		fs -= 1
	c.draw.connect(func():
		c.draw_rect(Rect2(3, 4, 396, 68), Color(0, 0, 0, 0.16))
		c.draw_rect(Rect2(0, 0, 396, 68), Color("#fbf3dc"))
		c.draw_rect(Rect2(0, 0, 396, 68), Color(Palette.INK, 0.35), false, 1.2)
		BE.draw_heart(c, Vector2(30, 34), 30.0)
		c.draw_multiline_string(Palette.font_hand, Vector2(58, 28), t, HORIZONTAL_ALIGNMENT_LEFT, 330, fs, 2, Color("#2b4a7a")))
	return c

func _fit_t(t: String, fs: int, w: float) -> String:
	var f: Font = Palette.font_ui_bold
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return t
	while t.length() > 1 and f.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		t = t.substr(0, t.length() - 1)
	return t + "…"

func _face_chip(cid: String, bought: bool, newreg: bool, compact := false) -> Control:
	var c := Control.new()
	var w := 50.0 if compact else 60.0
	var fs := 42.0 if compact else 52.0
	c.custom_minimum_size = Vector2(w, 64 if compact else 76)
	var face := TextureRect.new()
	face.texture = RB.face_texture(cid)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.size = Vector2(fs, fs)
	face.position = Vector2(4, 2)
	if not bought:
		face.modulate = Color(0.75, 0.72, 0.7)
	c.add_child(face)
	c.draw.connect(func():
		c.draw_rect(Rect2(3, 1, fs + 2, fs + 2), Palette.MONEY if bought else Color(Palette.INK, 0.4), false, 2.5 if bought else 1.5)
		c.draw_string(Palette.font_ui_bold, Vector2(0, fs + 20), BL.cname(cid), HORIZONTAL_ALIGNMENT_CENTER, w, ScreenFit.text_size(Palette.font_ui_bold, BL.cname(cid), w, 16), Palette.INK)
		if newreg:
			c.draw_circle(Vector2(fs, 6), 10, Palette.BRASS)
			PIcons.draw(c, "star", Vector2(fs, 6), 12, Palette.PAPER_LIGHT))
	return c
