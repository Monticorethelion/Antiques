extends RefCounted
## Rework step 4: the notebook's Market tab.
##   Left page:  this week's Gazette column, clipped and pasted in (hot and cold, with the reasons), and
##               a pencilled "what it means" (the booth, the dealers, Ike's thrift).
##   Right page: the past weeks' columns (newest first) and your own stock in this week's news.
## In week 1 the left page says the column starts next Monday.
##   MarketPage.left(nb, root) / MarketPage.right(nb, root)   (nb = the notebook, for its pen helpers)

const MT := preload("res://scenes/hub/market_trends.gd")
const TrendCard := preload("res://scenes/hub/trend_card.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
## Where the right page's writing has to end.
const PAGE_END := 624.0

static func left(nb, root: Control) -> void:
	var t := MT.current()
	nb._header(root, "Market", "the Gazette's column, clipped every Monday")
	if t.is_empty():
		nb._empty_note(root, "The Gazette's market column starts on the Monday of week 2. Dot says the whole county reads it, dealers first.", 130)
		return
	var w := MT.words(t)
	var clip := Control.new()
	clip.position = Vector2(34, 100)
	clip.size = Vector2(450, _clip_height(w, 450.0))
	clip.rotation = -0.012
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.draw.connect(_draw_clip.bind(clip, t, w))
	root.add_child(clip)
	# what it means, in pencil
	var up_c := MT.cat_name(str(t.up)).to_lower()
	var dn_c := MT.cat_name(str(t.down)).to_lower()
	var buy_up := roundi((MT.buy_factor(str(t.up)) - 1.0) * 100.0)
	var buy_dn := roundi((1.0 - MT.buy_factor(str(t.down))) * 100.0)
	var lines := [
		"Booth & Swapline: buyers pay about %d%% more for %s, %d%% less for %s." % [int(t.up_pct), up_c, int(t.down_pct), dn_c],
		"June, Marisol and the auction crowd: about +%d%% / -%d%% on their tags. Ike's thrift: same as ever." % [buy_up, buy_dn],
	]
	var y := 100.0 + clip.size.y + 16.0
	for ln in lines:
		var l: Label = nb._wrap_hand("· " + ln, 440, 22, nb.PENCIL)
		l.position = Vector2(40, y)
		root.add_child(l)
		y += l.get_minimum_size().y + 6
	var note := MT.perk_note(t)
	if note != "" and y < 590:
		var pl: Label = nb._wrap_hand(note, 440, 22, Palette.PLUM)
		pl.position = Vector2(40, y + 2)
		root.add_child(pl)

static func _clip_height(w: Dictionary, width: float) -> float:
	var h := 54.0
	for side in ["up", "down"]:
		h += 40.0 + 22.0 * _wrap(str(w.get(side + "_head", "")), Palette.font_body_bold, 18, width - 36).size()
		h += 20.0 * mini(3, _wrap(str(w.get(side + "_text", "")), Palette.font_body, 16, width - 36).size()) + 10.0
	return h + 6.0

## The pasted-in clipping: newsprint, tape, "MARKET WATCH · WEEK N", then the UP and DOWN halves.
static func _draw_clip(c: Control, t: Dictionary, w: Dictionary) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	Palette.draw_paper(c, r, 57, TrendCard.NEWSPRINT, {"amp": 3.5, "shadow": 1.0})
	for tx in [r.size.x * 0.18, r.size.x * 0.82]:
		c.draw_set_transform(Vector2(tx, 2), 0.08 if tx < 200 else -0.06, Vector2.ONE)
		c.draw_rect(Rect2(-34, -10, 68, 22), Color(Palette.MANILA, 0.8))
		c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	var ink := Palette.INK
	var f: Font = Palette.font_ui_black
	var kick := "MARKET WATCH  ·  %s" % str(load("res://scenes/hub/season_end.gd").week_name_of(int(t.week))).to_upper()
	var kw := f.get_string_size(kick, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	c.draw_line(Vector2(16, 18), Vector2(r.size.x - 16, 18), ink, 2.0)
	c.draw_string(f, Vector2((r.size.x - kw) * 0.5, 38), kick, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
	c.draw_line(Vector2(16, 46), Vector2(r.size.x - 16, 46), ink, 1.0)
	var y := 54.0
	for side in ["up", "down"]:
		var up: bool = side == "up"
		var col: Color = TrendCard.UP_COL if up else TrendCard.DOWN_COL
		var pct := int(t[side + "_pct"])
		# the stamp
		var stxt := ("UP %d%%" % pct) if up else ("DOWN %d%%" % pct)
		var sw := f.get_string_size(stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 40
		Palette.draw_round_rect(c, Rect2(16, y + 6, sw, 28), 6, col, ink, 1)
		TrendCard.draw_arrow(c, Vector2(30, y + 20), 8.5, up, Palette.PAPER_LIGHT)
		c.draw_string(f, Vector2(44, y + 26), stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
		c.draw_string(Palette.font_title_bold, Vector2(28 + sw, y + 29), MT.cat_name(str(t[side])), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - sw - 44, 24, ink)
		y += 40
		for ln in _wrap(str(w.get(side + "_head", "")), Palette.font_body_bold, 18, r.size.x - 36):
			c.draw_string(Palette.font_body_bold, Vector2(18, y + 16), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink)
			y += 22
		for ln in _wrap(str(w.get(side + "_text", "")), Palette.font_body, 16, r.size.x - 36).slice(0, 3):
			c.draw_string(Palette.font_body, Vector2(18, y + 16), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#3f3328"))
			y += 20
		y += 10
		if up:
			c.draw_line(Vector2(16, y - 3), Vector2(r.size.x - 16, y - 3), Color(ink, 0.5), 1.0)

static func right(nb, root: Control) -> void:
	nb._header(root, "Past weeks", "what the column said before")
	var y := 104.0
	# rw4 round 2: from Thursday, the word about next week, pencilled in above the old columns
	var rum := MT.rumour()
	if not rum.is_empty():
		var ic0 := Control.new()
		ic0.position = Vector2(44, y + 4)
		ic0.size = Vector2(28, 28)
		ic0.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic0.draw.connect(func(): TrendCard.draw_arrow(ic0, Vector2(13, 14), 10.0, true, Color("#2b4a7a")))
		root.add_child(ic0)
		var who := "Gus" if str(rum.who) == "gus" else "Benny"
		var rl: Label = nb._wrap_hand("Next week, %s says: %s will be wanted. Buy before Monday's paper!" % [who, MT.cat_name(str(rum.up)).to_lower()], 400, 23, Color("#2b4a7a"))
		rl.position = Vector2(76, y)
		root.add_child(rl)
		y += rl.get_minimum_size().y + 14
	# your own stock comes last, and as many past weeks as leave it room on the page
	var stock := Control.new()
	stock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stock)
	var stock_h := _stock(nb, stock)
	var hist := MT.history(clampi(int((PAGE_END - y - stock_h) / 60.0), 1, 6))
	if hist.is_empty():
		var l: Label = nb._wrap_hand("Nothing older yet. Each week's column will be noted here, so you can see what comes round again.", 430, 24, nb.PENCIL)
		l.position = Vector2(44, y)
		root.add_child(l)
		y += l.get_minimum_size().y + 20
	else:
		for t in hist:
			var row := Control.new()
			row.position = Vector2(30, y)
			row.size = Vector2(450, 58)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.draw.connect(_draw_hist_row.bind(row, t))
			root.add_child(row)
			y += 60
	stock.position.y = y

## "In my stock this week": your own pieces in this week's news, from the top of `root`. Returns its height.
static func _stock(nb, root: Control) -> float:
	var cur := MT.current()
	if cur.is_empty():
		return 0.0
	var y := 8.0
	var head: Label = nb._hand("In my stock this week", 28, nb.RED_PEN)
	head.position = Vector2(40, y)
	root.add_child(head)
	y += 40
	for side in ["up", "down"]:
		var cat := str(cur[side])
		var shown := 0
		var back := 0
		for it in GameState.inventory:
			if MT.cat_of(it) != cat or not MT.applies(it):
				continue
			if BL.slot_of(str(it.get("uid", ""))) >= 0:
				shown += 1
			else:
				back += 1
		var txt := ""
		if shown + back == 0:
			txt = "No %s. %s" % [MT.cat_name(cat).to_lower(), "Worth a look at June's?" if side == "up" else "Just as well."]
		else:
			txt = "%s: %d on show, %d in the stockroom." % [MT.cat_name(cat), shown, back]
			if side == "up" and back > 0:
				txt += " Put them out!"
			elif side == "down" and shown > 0:
				txt += " Maybe rest them a week."
		var l2: Label = nb._wrap_hand(txt, 400, 23, TrendCard.UP_COL if side == "up" else TrendCard.DOWN_COL)
		l2.position = Vector2(76, y)
		root.add_child(l2)
		var ic := Control.new()
		ic.position = Vector2(44, y + 4)
		ic.size = Vector2(28, 28)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var upb: bool = side == "up"
		ic.draw.connect(func(): TrendCard.draw_arrow(ic, Vector2(13, 14), 10.0, upb, TrendCard.UP_COL if upb else TrendCard.DOWN_COL))
		root.add_child(ic)
		y += l2.get_minimum_size().y + 10
	return y

## "Week 3", then the hot category with its arrow and %, and the cold one under it.
static func _draw_hist_row(c: Control, t: Dictionary) -> void:
	c.draw_string(Palette.font_hand, Vector2(10, 36), "Week %d" % int(t.week), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#5a4a40"))
	var x := 108.0
	var y := 24.0
	for side in ["up", "down"]:
		var up: bool = side == "up"
		var col: Color = TrendCard.UP_COL if up else TrendCard.DOWN_COL
		TrendCard.draw_arrow(c, Vector2(x + 8, y - 7), 8.0, up, col)
		var txt := "%s  %s%d%%" % [MT.cat_name(str(t[side])), "+" if up else "−", int(t[side + "_pct"])]
		c.draw_string(Palette.font_hand, Vector2(x + 24, y), txt, HORIZONTAL_ALIGNMENT_LEFT, c.size.x - x - 24, 23, col.darkened(0.15))
		y += 26
	c.draw_line(Vector2(8, c.size.y - 1), Vector2(c.size.x - 8, c.size.y - 1), Color(Palette.INK, 0.12), 1.5)

static func _wrap(text: String, fnt: Font, fs: int, width: float) -> Array:
	var out: Array = []
	var cur := ""
	for wd in text.split(" "):
		var tt := wd if cur == "" else cur + " " + wd
		if fnt.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and cur != "":
			out.append(cur)
			cur = wd
		else:
			cur = tt
	if cur != "":
		out.append(cur)
	return out
