extends PModal
## "While you were out" (rw2): Dot's ledger card for the time she minded the booth.
## When it shows:
##   - arriving at the hub or the booth (arrive()): only a toast ("Dot sold 2, +$87 · tap for her
##     ledger"); the card itself only if someone walked out over a tag (so you can act on it), or
##     when you tap the toast;
##   - at lock-up (the hub's night, present("night")): the whole day's card.
## Then the log is cleared. Tapping outside the card closes it.
## Left: Dot's portrait with her name ribbon, the totals (takings, her cut, net) and the buttons.
## Right: her line, the ledger page of what sold, to whom and for how much, and a row for each piece
## somebody balked at (art, the tag with a BALKED stamp, what they'd have paid, and "Lower to $X").
##   await DotLedger.arrive("hub", go_booth)   # toast or card; go_booth runs on "Go to booth"
##   await DotLedger.present("night")          # the card (if there's news); returns "", "ok" or "booth"

const BL := preload("res://scenes/booth/booth_logic.gd")
const SA := preload("res://scenes/booth/stock_age.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
## rw10 round 2: Mall Standing (Pearl helps Dot from Destination)
const MS := preload("res://autoload/mall_standing.gd")
const PEARL_FROM := 780
const RB := preload("res://scenes/booth/requests_board.gd")
const StockDrawer := preload("res://scenes/booth/stock_drawer.gd")

const ROW_H := 50.0
const WALK_H := 70.0
const WALK_ROWS := 2

var lg: Dictionary = {}
## rw6: Dot's mark-down plan (DM.markdown_plan), offered as one tap.
var plan: Array = []
## "hub" | "booth" | "night": where the card was opened (the hub offers "Go to booth").
var where := "hub"

## Shows the card if Dot has news (catching up first). Returns "" if nothing was shown, else how it
## was closed: "ok" or "booth" (the player asked to go to the booth).
static func present(at := "hub") -> String:
	GameState.dot_catch_up(true)
	var l: Dictionary = DM.take_log()
	var plan: Array = DM.markdown_plan()
	if l.is_empty():
		# rw6: no news, but at lock-up Dot still offers her mark-downs (once for each new plan)
		if at != "night" or plan.is_empty() or not DM.is_on() or str(GameState.flags.get("dot_md_seen", "")) == plan_key(plan):
			return ""
		l = DM.summary({"sales": [], "walkouts": [], "visitors": 0, "from_day": GameState.day, "to_day": GameState.day,
			"from": GameState.DAY_START, "to": GameState.DAY_END, "quiet": true})
	if not plan.is_empty():
		GameState.flags["dot_md_seen"] = plan_key(plan)
	var m = load("res://scenes/booth/dot_ledger.gd").new()
	m.lg = l
	m.plan = plan
	m.where = at
	PModal.root_add(m)
	var r = await m.closed
	if GameState.autosave_enabled:
		GameState.autosave("dot_ledger")
	return str(r) if r != null else "ok"

## On arrival at the hub or the booth: a toast with what's new (tap it for the ledger), or the card
## straight away if someone walked out over a tag. Returns what that card's present() returned, or ""
## (toast or nothing). `go_booth` runs if "Go to booth" is pressed on a card opened from the toast.
static func arrive(at: String, go_booth: Callable = Callable()) -> String:
	GameState.dot_catch_up(true)
	if not DM.has_news():
		return ""
	var n := DM.arrival_news()
	if int(n.walked) > 0:
		# the caller acts on "booth" itself
		return await present(at)
	var txt := DM.toast_text(n)
	DM.mark_told()
	if txt == "":
		return ""
	var t := Toast.show_toast(txt, "money", "coin", 6.0, "dot_news")
	t.tapped.connect(func():
		var r2 := await present(at)
		if r2 == "booth" and go_booth.is_valid():
			go_booth.call())
	return ""

static func plan_key(p: Array) -> String:
	var bits: Array = []
	for e in p:
		bits.append("%s>%d" % [str(e.uid), int(e.to)])
	return ",".join(bits)

func _init() -> void:
	super()
	panel_size = Vector2(1020, 0)
	dismissable = true
	dismiss_result = "ok"

func _span() -> String:
	var fd := int(lg.get("from_day", GameState.day))
	var td := int(lg.get("to_day", GameState.day))
	var a := Palette.time_str(int(lg.get("from", GameState.DAY_START)))
	var b := Palette.time_str(int(lg.get("to", GameState.minute)))
	if fd == td:
		var wd := "Today" if td == GameState.day else Palette.weekday(td)
		return "%s, %s – %s" % [wd, a, b]
	return "%s %s – %s %s" % [Palette.weekday_short(fd), a, Palette.weekday_short(td), b]

## Walk-outs grouped by piece, biggest tag first: [{uid, id, ask, names, offer}].
func _balked() -> Array:
	var by := {}
	var order: Array = []
	for w in lg.get("walkouts", []):
		var k := str(w.get("uid", w.id))
		if not by.has(k):
			by[k] = {"uid": str(w.get("uid", "")), "id": str(w.id), "ask": int(w.ask), "names": [], "offer": 0}
			order.append(k)
		var e: Dictionary = by[k]
		if not (e.names as Array).has(str(w.name)):
			(e.names as Array).append(str(w.name))
		e["offer"] = maxi(int(e.offer), int(w.get("offer", 0)))
		e["ask"] = maxi(int(e.ask), int(w.ask))
	var out: Array = []
	for k in order:
		out.append(by[k])
	out.sort_custom(func(a, b): return int(a.ask) > int(b.ask))
	return out

func _build() -> void:
	panel.padding = 26
	body.add_theme_constant_override("separation", 10)
	var sales: Array = (lg.get("sales", []) as Array).duplicate()
	# the biggest sales head the page
	sales.sort_custom(func(a, b): return int(a.price) > int(b.price))
	var balked := _balked()
	var said: Array = DM.dot_line(lg)
	# a loaded table she sold: the mall's stands in for it (layout.gd)
	for n in BL.LY.data().get("news", []):
		if sales.any(func(e): return str(e.id) == str(n.id)):
			said = [str(said[0]) + " I've put one of the mall's tables under your things.", said[1]]
			break
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 0)
	head.add_child(heading("While you were out", 34))
	# rw10 round 2: from Destination, Pearl Ashby has the till in the afternoons
	var sub := Palette.label("%s minded the booth  ·  %s" % ["Dot and Pearl" if MS.pearl_helps() else "Dot", _span()], Palette.font_title_italic, 19, Palette.INK_SOFT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(sub)
	body.add_child(head)
	body.add_child(ornament())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	body.add_child(row)
	# --- left: Dot, totals, buttons -----------------------------------------------------------------
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	row.add_child(left)
	left.add_child(_portrait(str(said[1])))
	left.add_child(_totals())
	var ok := BrassButton.make("Thanks, Dot", "plum", 250, 66)
	ok.icon_name = "check"
	ok.pressed.connect(func(): close("ok"))
	left.add_child(ok)
	if where == "hub" and not balked.is_empty() and GameState.minutes_left_today() > 0:
		var go := BrassButton.make("Go to booth", "teal", 250, 66)
		go.icon_name = "tag"
		go.pressed.connect(func(): close("booth"))
		left.add_child(go)
	# --- right: her line, the ledger page, the walk-outs -------------------------------------------
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)
	right.add_child(_bubble(str(said[0])))
	var rows := 5
	if not balked.is_empty():
		rows = 3 if balked.size() >= 2 else 4
	var walk_rows := WALK_ROWS
	if not plan.is_empty():
		# the mark-down strip takes a ledger line (or a walk-out row)
		if balked.size() >= 2:
			walk_rows = 1
		else:
			rows -= 1
	right.add_child(_page(sales, rows))
	if balked.is_empty():
		right.add_child(_quiet_note())
	else:
		right.add_child(_walk_head(balked, walk_rows))
		for e in balked.slice(0, walk_rows):
			right.add_child(_walk_row(e))
		var asked := _asked_text()
		if asked != "":
			right.add_child(_small(asked))
	if not plan.is_empty():
		right.add_child(_markdown_row())

## Dot's bust in a wooden frame with her name on a plum ribbon.
func _portrait(expr: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(250, 214)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := "res://art/characters/dot/%s.svg" % expr
	if not ResourceLoader.exists(p):
		p = "res://art/characters/dot/neutral.svg"
	var tex: Texture2D = load(p) if ResourceLoader.exists(p) else null
	var bust: Texture2D = null
	if tex:
		var a := AtlasTexture.new()
		a.atlas = tex
		var fr := PersonArt.face_rect("dot", tex)
		a.region = Rect2(fr.get_center() - fr.size * Vector2(0.64, 0.68), fr.size * Vector2(1.31, 1.22))
		bust = a
	c.draw.connect(func():
		var fr := Rect2(Vector2(6, 2), Vector2(238, 180))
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
		var rb := Rect2(Vector2(22, 166), Vector2(206, 40))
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
	# rw17: her favour (a friend's rate): a pencilled line under the sums says so
	var fav := ""
	var FV = load("res://autoload/favours.gd")
	if int(FV.level("dot")) > 0 and not load("res://autoload/friendship.gd").perk_today("dot"):
		# (what her rate would be without the favour, at today's Mall Standing; and what it kept you today)
		var kept := 0
		for sl in lg.get("sales", []):
			kept += maxi(0, int(floor(float(sl.get("price", 0)) * float(FV.dot_pct(0)) / 100.0 + 0.0001)) - int(sl.get("cut", 0)))
		fav = "%s · not %d%%" % ["The family rate" if int(FV.level("dot")) >= 3 else "A friend's rate", int(FV.dot_pct(0))]
		if kept > 0:
			fav += "\nkept you %s" % Palette.money_str(kept)
	c.custom_minimum_size = Vector2(250, 140 if fav == "" else (166 if not fav.contains("\n") else 184))
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gross := int(lg.get("gross", 0))
	var cut := int(lg.get("cut", 0))
	var net := int(lg.get("net", 0))
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.custom_minimum_size)
		Palette.draw_round_rect(c, r, 12, Palette.PAPER_DARK, Color(Palette.INK, 0.4), 2)
		var y := 30.0
		for e in [["TAKINGS", Palette.money_str(gross), Palette.INK], ["DOT'S CUT (%d%%)" % int(round(DM.rate() * 100.0)), ("−" if cut > 0 else "") + Palette.money_str(cut), Palette.DANGER if cut > 0 else Palette.INK_SOFT]]:
			c.draw_string(Palette.font_ui_black, Vector2(16, y), str(e[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
			var vw := Palette.font_hand.get_string_size(str(e[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
			c.draw_string(Palette.font_hand, Vector2(r.size.x - 16 - vw, y + 2), str(e[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, e[2])
			y += 34.0
		c.draw_line(Vector2(14, y - 18), Vector2(r.size.x - 14, y - 18), Color(Palette.INK, 0.5), 1.5)
		c.draw_string(Palette.font_ui_black, Vector2(16, y + 14), "NET TO YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK)
		var nt := ("+" if net > 0 else ("−" if net < 0 else "")) + Palette.money_str(absi(net))
		var nw := Palette.font_title_black.get_string_size(nt, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		c.draw_string(Palette.font_title_black, Vector2(r.size.x - 16 - nw, y + 20), nt, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Palette.ink(Palette.MONEY) if net > 0 else Palette.INK_SOFT)
		if fav != "":
			var fl: PackedStringArray = fav.split("\n")
			for k in fl.size():
				c.draw_string(Palette.font_hand, Vector2(16, r.size.y - 10 - 22 * (fl.size() - 1 - k)), fl[k], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 20, Palette.PLUM.darkened(0.2)))
	c.set_meta("fav", fav)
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

## The ledger page: what sold, to whom, at what tag, and Dot's cut on each (up to `rows` lines).
func _page(sales: Array, rows: int) -> Control:
	var page := Control.new()
	var shown := sales.size() if sales.size() <= rows else rows - 1
	var h := 38.0 + maxf(1.0, float(mini(sales.size(), rows))) * ROW_H + 6.0
	page.custom_minimum_size = Vector2(690, h)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.draw.connect(func():
		var r := Rect2(Vector2.ZERO, page.custom_minimum_size)
		page.draw_rect(Rect2(r.position + Vector2(3, 5), r.size), Color(Palette.INK, 0.15))
		page.draw_rect(r, Color("#fbf6e6"))
		page.draw_line(Vector2(0, 36), Vector2(r.size.x, 36), Color(Palette.ROSE, 0.6), 1.5)
		page.draw_line(Vector2(500, 0), Vector2(500, r.size.y), Color(Palette.ROSE, 0.35), 1.2)
		page.draw_line(Vector2(596, 0), Vector2(596, r.size.y), Color(Palette.ROSE, 0.35), 1.2)
		for k in range(1, maxi(1, mini(sales.size(), rows))):
			page.draw_line(Vector2(0, 38 + k * ROW_H), Vector2(r.size.x, 38 + k * ROW_H), Color(Palette.TEAL, 0.15), 1.0)
		page.draw_string(Palette.font_ui_black, Vector2(14, 25), "SOLD AT THE TAG", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
		page.draw_string(Palette.font_ui_black, Vector2(500, 25), "PRICE", HORIZONTAL_ALIGNMENT_CENTER, 96, 16, Palette.INK_SOFT)
		page.draw_string(Palette.font_ui_black, Vector2(596, 25), "DOT'S CUT", HORIZONTAL_ALIGNMENT_CENTER, 94, 16, Palette.INK_SOFT)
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
			line.draw_string(Palette.font_ui_bold, Vector2(62, 22), _fit_t(nm, 17, 384), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Palette.INK)
			line.draw_string(Palette.font_hand, Vector2(62, 44), "to %s%s" % [str(s.get("name", BL.cname(str(s.cid)))), "  ·  Pearl rang it up" if pearl_sale(s) else ""], HORIZONTAL_ALIGNMENT_LEFT, 384, 21, Color("#2b4a7a"))
			line.draw_string(Palette.font_hand, Vector2(500, 34), Palette.money_str(int(s.price)), HORIZONTAL_ALIGNMENT_CENTER, 96, 25, Palette.INK)
			var ct := int(s.get("cut", 0))
			line.draw_string(Palette.font_hand, Vector2(596, 34), ("−" + Palette.money_str(ct)) if ct > 0 else "—", HORIZONTAL_ALIGNMENT_CENTER, 94, 25, Palette.ink(Palette.DANGER) if ct > 0 else Palette.INK_SOFT))
		page.add_child(line)
	if sales.size() > shown:
		var rest := 0
		for s in sales.slice(shown):
			rest += int(s.price)
		var more := Palette.label("… and %d more (%s)" % [sales.size() - shown, Palette.money_str(rest)], Palette.font_hand, 22, Palette.INK_SOFT)
		more.position = Vector2(62, 38 + shown * ROW_H + 10)
		page.add_child(more)
	return page

## rw10 round 2: a sale Pearl Ashby rang up (from Destination; she has the till from 1 PM).
static func pearl_sale(s: Dictionary) -> bool:
	return MS.pearl_helps() and int(s.get("minute", 0)) >= PEARL_FROM

func _asked_text() -> String:
	var asked: Array = lg.get("asked", [])
	# (with no message to pass on: who came because they'd been told about the booth, or who's been told: word.gd)
	if asked.is_empty():
		var word: Array = lg.get("word", [])
		if str(lg.get("came", "")) != "":
			return str(lg.came)
		return "" if word.is_empty() else BL.WD.promise(word[-1])
	var names: Array = []
	for cid in asked:
		names.append(BL.cname(str(cid)))
	return "%s asked after %s request; Dot said you'd be back." % [" and ".join(names), "their" if names.size() > 1 else "a"]

func _small(txt: String) -> RichTextLabel:
	var r := para(txt, 17, 690)
	r.add_theme_font_override("normal_font", Palette.font_ui_semibold)
	r.add_theme_font_override("bold_font", Palette.font_ui_black)
	r.add_theme_color_override("default_color", Palette.INK)
	return r

## No walk-outs: who came by, and any messages.
func _quiet_note() -> Control:
	var vis := int(lg.get("visitors", 0))
	var txt := "%d browser%s came by. Nobody walked out over a tag." % [vis, "" if vis == 1 else "s"]
	if bool(lg.get("quiet", false)):
		txt = "Nothing new since you looked. Dot has a few tags she'd like a word about."
	var asked := _asked_text()
	if asked != "":
		txt += " " + asked
	if str(lg.get("away", "")) != "":
		txt += " [i](Booth shut for a while: %s.)[/i]" % str(lg.away).to_lower()
	return _small(txt)

## "WALKED OUT OVER THE TAG" header with the count.
func _walk_head(balked: Array, shown: int = WALK_ROWS) -> Control:
	var n := (lg.get("walkouts", []) as Array).size()
	var vis := int(lg.get("visitors", 0))
	var more := balked.size() - shown
	var c := Control.new()
	c.custom_minimum_size = Vector2(690, 26)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		c.draw_string(Palette.font_ui_black, Vector2(2, 19), "WALKED OUT OVER THE TAG  (%d)" % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.ink(Palette.DANGER))
		var r := "Dot doesn't haggle  ·  %d browser%s in all%s" % [vis, "" if vis == 1 else "s", ("  ·  +%d more piece%s" % [more, "" if more == 1 else "s"]) if more > 0 else ""]
		var w := Palette.font_ui_semibold.get_string_size(r, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		c.draw_string(Palette.font_ui_semibold, Vector2(688 - w, 19), r, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT))
	return c

## The price a "Lower" button sets: what they'd have paid, but never below cost plus the margin.
static func lower_to(e: Dictionary) -> int:
	var it: Dictionary = GameState.get_item(str(e.get("uid", "")))
	return maxi(int(e.get("offer", 0)), BL.floor_of(it))

## One piece somebody balked at: art, name, who and what they'd pay, the tag with a BALKED stamp,
## and a button to lower the tag to their offer (or a note if it's gone since).
func _walk_row(e: Dictionary) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(690, WALK_H)
	var nm := str(ItemDB.get_def(str(e.id)).get("name", e.id))
	var names: Array = e.names
	var who := str(names[0]) if names.size() == 1 else ("%s and %s" % [names[0], names[1]] if names.size() == 2 else "%s and %d others" % [names[0], names.size() - 1])
	var offer := int(e.offer)
	var it: Dictionary = GameState.get_item(str(e.uid))
	var on_show := not it.is_empty() and BL.slot_of(str(e.uid)) >= 0
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.size)
		Palette.draw_round_rect(c, r.grow(-1), 8, Color("#fbf6e6"), Color(Palette.INK, 0.25), 1)
		c.draw_string(Palette.font_ui_bold, Vector2(72, 28), _fit_t(nm, 17, 300), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Palette.INK)
		var sub := "%s balked · would pay %s" % [who, Palette.money_str(offer)] if offer > 0 else "%s balked" % who
		c.draw_string(Palette.font_hand, Vector2(72, 54), sub, HORIZONTAL_ALIGNMENT_LEFT, 310, 20, Color("#2b4a7a"))
		# the tag they balked at, with a small red BALKED stamp tucked under it
		var tg := Rect2(Vector2(392, 6), Vector2(96, 38))
		Palette.draw_round_rect(c, tg, 6, Palette.PAPER_LIGHT, Color(Palette.INK, 0.5), 2)
		c.draw_circle(tg.position + Vector2(12, tg.size.y * 0.5), 4, Color(Palette.INK, 0.5))
		c.draw_string(Palette.font_hand, Vector2(tg.position.x + 18, tg.position.y + 29), Palette.money_str(int(e.ask)), HORIZONTAL_ALIGNMENT_CENTER, tg.size.x - 20, 26, Palette.INK)
		c.draw_set_transform(Vector2(tg.get_center().x, 56), -0.06, Vector2.ONE)
		var st := Rect2(Vector2(-38, -10), Vector2(76, 20))
		c.draw_rect(st, Color(Palette.DANGER, 0.1))
		c.draw_rect(st, Color(Palette.DANGER, 0.85), false, 1.6)
		c.draw_string(Palette.font_ui_black, Vector2(-38, 6), "BALKED", HORIZONTAL_ALIGNMENT_CENTER, 76, 16, Color(Palette.DANGER, 0.95))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE))
	var art := BL.art({"id": str(e.id), "uid": "walk_" + str(e.uid), "condition": 90, "dirt": 0}, 54)
	art.position = Vector2(10, 8)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(art)
	if on_show:
		var to := lower_to(e)
		var cur := BL.ask_of(it)
		var b := BrassButton.make("Lower to %s" % Palette.money_str(to), "teal", 184, 64)
		b.font_size = 18
		b.position = Vector2(500, 3)
		if to >= cur:
			b.text = "Tagged %s" % Palette.money_str(cur)
			b.disabled = true
		b.pressed.connect(func():
			var i2: Dictionary = GameState.get_item(str(e.uid))
			if i2.is_empty():
				return
			var was := BL.ask_of(i2)
			BL.set_ask(i2, to)
			if BL.bundle(i2).is_empty():
				i2.erase("tag_auto")   # rw4: a tag you chose: Monday's re-tag leaves it alone
			i2.erase("balk_offer")
			i2.erase("balk_n")
			# rw3: a real cut on a stale tag buys it another week, the same as on the price sheet
			if BL.slot_of(str(e.uid)) >= 0:
				SA.note_price_change(i2, was, to)
			GameState.inventory_changed.emit()
			b.text = "Tagged %s" % Palette.money_str(to)
			b.disabled = true
			PSfx.play("click", 1.0, -6.0))
		c.add_child(b)
	else:
		var gone := Palette.label("Sold since" if it.is_empty() else "Off the shelf", Palette.font_hand, 22, Palette.INK_SOFT)
		gone.position = Vector2(520, 20)
		c.add_child(gone)
	return c

## rw6: Dot's mark-downs in one strip: the pieces and the new tags in her hand, and one button that
## takes them all (DM.apply_markdowns).
func _markdown_row() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(690, WALK_H + 12)
	var bits: Array = []
	var why := {"offer": 0, "stale": 0, "clear": 0}
	for e in plan:
		why[str(e.why)] = int(why[str(e.why)]) + 1
	for e in plan.slice(0, 3):
		bits.append("%s %s→%s" % [_short_name(str(e.id)), Palette.money_str(int(e.from)), Palette.money_str(int(e.to))])
	var more := plan.size() - 3
	var line := ", ".join(bits) + ("  +%d more" % more if more > 0 else "")
	var reasons: Array = []
	if int(why.offer) > 0:
		reasons.append("%d to offers" % int(why.offer))
	if int(why.stale) > 0:
		reasons.append("%d stale −10%%" % int(why.stale))
	if int(why.clear) > 0:
		reasons.append("%d two weeks: let go" % int(why.clear))
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.size)
		Palette.draw_round_rect(c, r.grow(-1), 8, Color("#eef3e4"), Color(Palette.TEAL, 0.55), 1.5)
		var head := "DOT'S MARK-DOWNS"
		c.draw_string(Palette.font_ui_black, Vector2(14, 24), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.TEAL.darkened(0.25))
		var hx := 14.0 + Palette.font_ui_black.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 10.0
		c.draw_string(Palette.font_ui_semibold, Vector2(hx, 24), " · ".join(reasons), HORIZONTAL_ALIGNMENT_LEFT, 484.0 - hx, ScreenFit.text_size(Palette.font_ui_semibold, " · ".join(reasons), 484.0 - hx, 16), Palette.INK_SOFT)
		var lines := StockDrawer.wrap2(Palette.font_hand, line, 19, 470)
		c.draw_string(Palette.font_hand, Vector2(14, 52), str(lines[0]), HORIZONTAL_ALIGNMENT_LEFT, 480, 19, Color("#2b4a7a"))
		if lines.size() > 1:
			c.draw_string(Palette.font_hand, Vector2(14, 72), str(lines[1]), HORIZONTAL_ALIGNMENT_LEFT, 480, 19, Color("#2b4a7a")))
	var b := BrassButton.make("Mark down %d" % plan.size(), "teal", 184, 64)
	b.font_size = 18
	b.position = Vector2(500, 7)
	b.pressed.connect(func():
		var n := DM.apply_markdowns(plan)
		b.text = "Done: %d" % n if n > 0 else "Already done"
		b.disabled = true
		PSfx.play("click", 1.0, -6.0))
	c.add_child(b)
	return c

func _short_name(id: String) -> String:
	var nm := str(ItemDB.get_def(id).get("name", id))
	for pre in ["The ", "A ", "An "]:
		if nm.begins_with(pre):
			nm = nm.substr(pre.length())
	return nm

func _fit_t(t: String, fs: int, w: float) -> String:
	var f: Font = Palette.font_ui_bold
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return t
	while t.length() > 1 and f.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		t = t.substr(0, t.length() - 1)
	return t + "…"
