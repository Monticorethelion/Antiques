extends PModal
## Price sheet for one piece: art, condition, what you know it's worth, the notebook's observed prices,
## and the hanging price tag you set with −/+ and quick buttons (Market, +10%, −10%).
## closed(result) -> {"action": "done"|"take_down"|"display"|"swapline"|"aside"|"unset"|"", "price": int, "auto": bool}
## (rw14: "aside" = "Set aside…" for a friend, booth.gd opens the picker; a piece already set aside shows
## a plum band "Set aside for June" instead of display / Swapline, and "Back in stock" = "unset")
## ("auto": the tag is this week's market, from the Market button or an untouched auto tag, so Monday's
## re-tag may move it; rw4)

const BL := preload("res://scenes/booth/booth_logic.gd")
const BE := preload("res://scenes/booth/beauty.gd")
const SA := preload("res://scenes/booth/stock_age.gd")

var inst: Dictionary = {}
var on_display := false
var can_display := true
var price := 0
## rw4: the tag on the sheet is the market's (Market button / untouched auto tag), not one set by hand
var _auto := false
var _tag: PriceTag
var _profit: Label
var _ratio: Label
## rw17: the favour buttons (Benny's page, Vivian's second opinion) and the "what you know" text
var _know: RichTextLabel
var _benny_b: BrassButton
var _viv_b: BrassButton

func _init() -> void:
	super()
	panel_size = Vector2(960, 0)
	dismiss_result = {"action": "done", "price": -1}

func _build() -> void:
	price = BL.piece_ask(inst)
	_auto = bool(inst.get("tag_auto", false)) or int(inst.get("ask_price", 0)) <= 0
	var def: Dictionary = ItemDB.get_def(str(inst.id))
	var kv: Dictionary = BL.known_value(inst)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 26)
	body.add_child(top)
	# --- art on a little display card ---------------------------------------------------------
	var artbox := Control.new()
	artbox.custom_minimum_size = Vector2(220, 230)
	artbox.draw.connect(func():
		var r := Rect2(Vector2(4, 4), Vector2(212, 222))
		artbox.draw_rect(Rect2(r.position + Vector2(3, 5), r.size), Color(Palette.INK, 0.2))
		Palette.draw_round_rect(artbox, r, 12, Palette.PAPER_DARK, Color(Palette.INK, 0.5), 2.0)
		Palette.draw_glow(artbox, Vector2(110, 110), 100, Color(Palette.GLOW, 0.35)))
	var art := BL.art(inst, 190, 256)
	art.position = Vector2(15, 18)
	artbox.add_child(art)
	top.add_child(artbox)
	# --- facts ------------------------------------------------------------------------------------
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(col)
	var nm := Palette.label(ItemDB.display_name(inst), Palette.font_title_bold, 32, Palette.INK)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size.x = 560
	col.add_child(nm)
	var sub := "%s · %s · %s" % [ItemDB.category_label(str(def.get("category", ""))), str(def.get("era", "")), str(def.get("maker", ""))]
	col.add_child(Palette.label(sub, Palette.font_ui_semibold, 17, Palette.INK_SOFT))
	if ItemDB.styles_text(str(inst.id)) != "":
		var look := HBoxContainer.new()
		look.add_theme_constant_override("separation", 10)
		look.add_child(Palette.label("Style: " + ItemDB.styles_text(str(inst.id)), Palette.font_ui_semibold, 16, Palette.TEAL.darkened(0.2)))
		look.add_child(Palette.label("·  Color: " + BE.colors_text(str(inst.id)), Palette.font_ui_semibold, 16, Palette.TEAL.darkened(0.2)))
		var dots := Control.new()
		dots.custom_minimum_size = Vector2(32, 20)
		dots.draw.connect(func(): BE.draw_dots(dots, str(inst.id), 14.0 * BE.colors_of(str(inst.id)).size() + 1.0, 11.0))
		look.add_child(dots)
		col.add_child(look)
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 18)
	var cb := StatBar.make("Condition", float(inst.get("condition", 100)), Palette.SAGE)
	cb.custom_minimum_size = Vector2(270, 54)
	var db := StatBar.make("Grime", float(inst.get("dirt", 0)), Palette.WOOD_LIGHT, true)
	db.custom_minimum_size = Vector2(270, 54)
	bars.add_child(cb)
	bars.add_child(db)
	col.add_child(bars)
	# what you know
	var know := RichTextLabel.new()
	know.bbcode_enabled = true
	know.fit_content = true
	know.scroll_active = false
	know.custom_minimum_size = Vector2(560, 0)
	know.add_theme_font_size_override("normal_font_size", 19)
	know.add_theme_font_size_override("bold_font_size", 19)
	var paid := int(inst.get("paid", 0))
	var t := ""
	if str(kv.src) == "appraised":
		t = "[b]Appraised[/b] %s – %s" % [Palette.money_str(int(kv.low)), Palette.money_str(int(kv.high))]
	else:
		t = "[b]Price guide[/b] ≈ %s [color=#7a6658](not appraised — rough)[/color]" % Palette.money_str(int(kv.value))
	if paid > 0:
		t += "   ·   You paid [b]%s[/b]" % Palette.money_str(paid)
	var age_t := shelf_note(inst, on_display)
	if age_t != "":
		t += "\n" + age_t
	var tr_t := trend_note(inst)
	# a stale piece in a hot week already says so on its shelf line
	if tr_t != "" and age_t.find("hot this week") < 0 and age_t.find("Hot this week") < 0:
		t += "\n" + tr_t
	know.text = t
	col.add_child(know)
	_know = know
	# notebook hint (handwritten slip)
	var hint: Dictionary = BL.seen_hint(str(inst.id))
	var slip := Control.new()
	slip.custom_minimum_size = Vector2(560, 58)
	var htxt := ""
	if int(hint.n) > 0:
		htxt = "Notebook: seen %s – %s (%d×)" % [Palette.money_str(int(hint.low)), Palette.money_str(int(hint.high)), int(hint.n)]
		if int(hint.last_booth) > 0:
			htxt += " · last sold here %s" % Palette.money_str(int(hint.last_booth))
	else:
		htxt = "Notebook: no prices jotted down for these yet."
	slip.draw.connect(func():
		var r := Rect2(Vector2(2, 4), Vector2(556, 50))
		slip.draw_set_transform(Vector2.ZERO, -0.008, Vector2.ONE)
		slip.draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(Palette.INK, 0.15))
		slip.draw_rect(r, Color("#fbf3dc"))
		slip.draw_line(Vector2(36, 4), Vector2(36, 54), Color(Palette.ROSE, 0.45), 1.5)
		for k in 2:
			slip.draw_line(Vector2(4, 22 + k * 18), Vector2(556, 22 + k * 18), Color(Palette.TEAL, 0.12), 1.0)
		PIcons.draw(slip, "note", Vector2(20, 29), 20, Palette.INK_SOFT)
		slip.draw_string(Palette.font_hand, Vector2(46, 37), htxt, HORIZONTAL_ALIGNMENT_LEFT, 504, 23, Color("#2b4a7a"))
		slip.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE))
	col.add_child(slip)
	body.add_child(ornament())
	# --- pricing row --------------------------------------------------------------------------------
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 14)
	prow.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(prow)
	var minus := IconButton.make("minus", "Less", 64)
	minus.pressed.connect(func(): _set_price(price - BL.step_for(price)))
	prow.add_child(minus)
	var tagbox := Control.new()
	tagbox.custom_minimum_size = Vector2(150, 140)
	_tag = PriceTag.make(price)
	_tag.position = Vector2(19, 0)
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tagbox.add_child(_tag)
	prow.add_child(tagbox)
	var plus := IconButton.make("plus", "More", 64)
	plus.pressed.connect(func(): _set_price(price + BL.step_for(price)))
	prow.add_child(plus)
	var quick := VBoxContainer.new()
	quick.add_theme_constant_override("separation", 8)
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 8)
	var bm := BrassButton.make("Market", "sage", 136, 64)
	bm.font_size = 19
	# rw4: "Market" means this week's market (the Gazette's hot / cold categories move it)
	bm.pressed.connect(func(): _set_price(week_market(inst, int(BL.known_value(inst).value)), true))
	var bp := BrassButton.make("+10%", "paper", 104, 64)
	bp.font_size = 19
	bp.pressed.connect(func(): _set_price(BL.nice(price * 1.1)))
	var bmn := BrassButton.make("−10%", "paper", 104, 64)
	bmn.font_size = 19
	# rounds down, so it's always a real 10%+ cut (what a stale piece's "Reduced!" needs; rw3)
	bmn.pressed.connect(func(): _set_price(SA.markdown_price(price)))
	qrow.add_child(bm)
	qrow.add_child(bp)
	qrow.add_child(bmn)
	quick.add_child(qrow)
	_ratio = Palette.label("", Palette.font_ui_semibold, 17, Palette.INK_SOFT)
	quick.add_child(_ratio)
	_profit = Palette.label("", Palette.font_ui_bold, 18, Palette.ink(Palette.MONEY))
	quick.add_child(_profit)
	prow.add_child(quick)
	# --- actions ----------------------------------------------------------------------------------
	# (rw17 round 2: a friend's favour buttons share this row, so the sheet doesn't grow a row and run off
	# the bottom of a 720 px screen; everything in the row goes a little narrower then)
	var FV0 = load("res://autoload/favours.gd")
	_fav_b = int(FV0.level("benny")) > 0 and on_display and not GameState.is_set_aside(inst)
	_fav_v = int(FV0.level("vivian")) > 0 and not FV0.LK_is(inst) and str(inst.get("appraised_by", "")) != "vivian"
	var nf := (1 if _fav_b else 0) + (1 if _fav_v else 0)
	var wk := 1.0 if nf == 0 else (0.82 if nf == 1 else 0.7)
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 14)
	arow.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(arow)
	var GF = load("res://autoload/gifts.gd")
	if GF.is_aside(inst):
		# rw14: set aside as a gift: a band saying who for, and the way back into stock
		var npc := str(GF.aside_npc(inst))
		var band := Control.new()
		band.custom_minimum_size = Vector2(880, 46)
		var who := "Set aside for %s · give it the next time you chat or visit" % Palette.cast_name(npc)
		band.draw.connect(func():
			Palette.draw_round_rect(band, Rect2(Vector2(0, 2), Vector2(880, 42)), 10, Color(Palette.PLUM, 0.16), Color(Palette.PLUM, 0.6), 2.0)
			PIcons.draw(band, "gift", Vector2(28, 23), 26, Palette.PLUM)
			band.draw_string(Palette.font_ui_bold, Vector2(52, 30), who, HORIZONTAL_ALIGNMENT_LEFT, 810, 19, Palette.PLUM.darkened(0.3)))
		body.add_child(band)
		body.move_child(band, body.get_child_count() - 2)
		var us := BrassButton.make("Back in stock", "wood", int(240 * wk), 66)
		us.icon_name = "stow"
		us.pressed.connect(func(): close(_res("unset")))
		arow.add_child(us)
	elif on_display:
		var td := BrassButton.make("Take down", "wood", int(200 * wk), 66)
		td.icon_name = "back"
		td.pressed.connect(func(): close(_res("take_down")))
		arow.add_child(td)
	else:
		if can_display:
			var dp := BrassButton.make("Put on display", "sage", int(240 * wk), 66)
			dp.icon_name = "home"
			dp.pressed.connect(func(): close(_res("display")))
			arow.add_child(dp)
		var sw := BrassButton.make("List on Swapline", "rose", int(250 * wk), 66)
		sw.icon_name = "tag"
		sw.pressed.connect(func(): close(_res("swapline")))
		arow.add_child(sw)
	if not GF.is_aside(inst) and GF.block_reason(inst) == "":
		# rw14: hold it back as a gift for a friend
		var ga := BrassButton.make("Set aside…", "plum", int(200 * wk), 66)
		ga.icon_name = "gift"
		ga.pressed.connect(func(): close(_res("aside")))
		arow.add_child(ga)
	var ok := BrassButton.make("Done", "teal", int(150 * wk), 66)
	ok.icon_name = "check"
	ok.pressed.connect(func(): close(_res("done")))
	_favour_row(arow, nf)
	arow.add_child(ok)
	if nf > 0:
		for b in arow.get_children():
			if b is BrassButton and b != _benny_b and b != _viv_b:
				b.font_size = mini(b.font_size, 18)
	_set_price(price, _auto)

## rw17: what friends do for you with this piece: Benny's page (a piece on your shelf; 1-3 at a time, at
## your tag, no fee) and Vivian's second opinion (a few a week). Only once they've offered it. In the
## actions row (round 2), before "Done".
var _fav_b := false
var _fav_v := false
func _favour_row(row: HBoxContainer, nf: int) -> void:
	if nf <= 0:
		return
	var w := 230 if nf == 1 else 196
	if _fav_b:
		_benny_b = BrassButton.make("", "rose", w, 66)
		_benny_b.icon_name = "tag"
		_benny_b.font_size = 17
		_benny_b.pressed.connect(_on_benny)
		row.add_child(_benny_b)
	if _fav_v:
		_viv_b = BrassButton.make("", "plum", w, 66)
		_viv_b.icon_name = "eye"
		_viv_b.font_size = 17
		_viv_b.pressed.connect(_on_viv)
		row.add_child(_viv_b)
	_favour_labels()

func _favour_labels() -> void:
	var FV = load("res://autoload/favours.gd")
	if _benny_b:
		var on: bool = FV.is_crossed(str(inst.uid))
		var used: int = (FV.crossed() as Array).size()
		_benny_b.text = ("Off Benny's page" if on else "Benny's page · %d/%d" % [used, int(FV.benny_slots())])
		_benny_b.disabled = not on and (used >= int(FV.benny_slots()) or FV.cross_block(inst) != "")
	if _viv_b:
		var left: int = FV.viv_left()
		_viv_b.text = "Ask Vivian · %d left" % left if str(inst.get("appraised_by", "")) != "vivian" else "Vivian's looked"
		_viv_b.disabled = FV.viv_block(inst) != ""

func _on_benny() -> void:
	var FV = load("res://autoload/favours.gd")
	var uid := str(inst.uid)
	var on: bool = FV.is_crossed(uid)
	var why: String = FV.set_cross(uid, not on)
	if why == "":
		var bw: String = FV.benny_word(inst) if not on else ""
		if bw != "":
			# (his followers know what things go for: past 1.5x the street price nobody on his page buys)
			Toast.show_toast("On Benny's page, at your tag. %s" % bw, "info", "people", 5.0)
		else:
			Toast.show_toast(("Benny's put the %s on his page: your tag, no fee. It stays on your shelf till it sells." if not on else "Off Benny's page: the %s is just yours to sell again.") % ItemDB.display_name(inst), "good", "people", 3.5)
	elif why == "full":
		Toast.show_toast("Benny's page is full (%d). Take one off first." % int(FV.benny_slots()), "info", "people", 3.0)
	else:
		Toast.show_toast(why, "info", "people", 3.0)
	_favour_labels()

func _on_viv() -> void:
	var res: Dictionary = await load("res://scenes/hub/favour_ui.gd").viv_look(inst)
	if not res.is_empty() and _know:
		var kv: Dictionary = BL.known_value(inst)
		_know.text = "[b]Vivian's opinion[/b] %s – %s%s" % [Palette.money_str(int(kv.low)), Palette.money_str(int(kv.high)), "   ·   [color=#b0493a][b]a copy[/b][/color]" if bool(inst.get("repro_known", false)) else "   ·   [color=#5a5148]nothing wrong she can see from a photo[/color]"]
		_set_price(BL.default_ask(inst) if _auto and bool(inst.get("repro_known", false)) else price, _auto)   # (a copy: the booth's own tag comes down)
	_favour_labels()

func _res(action: String) -> Dictionary:
	return {"action": action, "price": price, "auto": _auto}

## `auto`: the new tag is this week's market (the Market button); any other change makes it yours.
func _set_price(p: int, auto := false) -> void:
	price = maxi(1, p)
	_auto = auto
	dismiss_result = _res("done")
	if _tag:
		_tag.price = price
		_tag._kick = 0.6
	var kv: Dictionary = BL.known_value(inst)
	var r := float(price) / float(maxi(1, int(kv.value)))
	# rw4: in a week the piece is in the news, the % and the word are against this week's market
	var tf := ItemDB.trend_factor(inst)
	var rw := r / tf
	var word := "about market"
	if rw > 1.45:
		word = "steep — folks will balk"
	elif rw > 1.15:
		word = "on the high side"
	elif rw < 0.75:
		word = "a real bargain"
	elif rw < 0.92:
		word = "a little under market"
	if _ratio:
		if is_equal_approx(tf, 1.0):
			_ratio.text = "%d%% of %s · %s" % [int(round(r * 100)), "estimate" if str(kv.src) == "appraised" else "guide", word]
		else:
			_ratio.text = "%d%% of this week's market (%s) · %s" % [int(round(rw * 100)), Palette.money_str(week_market(inst, int(kv.value))), word]
	var paid := int(inst.get("paid", 0))
	if _profit:
		if paid > 0:
			var pr := price - paid
			_profit.text = ("Profit if it sells: +%s" if pr >= 0 else "Loss if it sells: −%s") % Palette.money_str(absi(pr))
			_profit.add_theme_color_override("font_color", Palette.ink(Palette.MONEY) if pr >= 0 else Palette.ink(Palette.DANGER))
		else:
			_profit.text = ""

static func open(it: Dictionary, displayed: bool, displayable := true) -> Dictionary:
	var m = load("res://scenes/booth/price_sheet.gd").new()
	m.inst = it
	m.on_display = displayed
	m.can_display = displayable
	PModal.root_add(m)
	var res = await m.closed
	return res if typeof(res) == TYPE_DICTIONARY else {"action": "", "price": -1}

## rw4: what the guide / estimate comes to in this week's market.
static func week_market(it: Dictionary, kv_value: int) -> int:
	var f := ItemDB.trend_factor(it)
	return kv_value if is_equal_approx(f, 1.0) else maxi(1, BL.nice(float(kv_value) * f))

## rw4: this week's market trend for the piece, as a line for the sheet ("" if it's not in the news).
static func trend_note(it: Dictionary) -> String:
	var MT = load("res://scenes/hub/market_trends.gd")
	var t: Dictionary = MT.current()
	match str(MT.heat(it)):
		"up":
			return "[color=#3f7a45][b]Hot this week[/b] · the Gazette says buyers pay about %d%% more[/color]" % int(t.up_pct)
		"down":
			return "[color=#b0493a][b]Cold this week[/b] · buyers pay about %d%% less; it'll pass[/color]" % int(t.down_pct)
	return ""

## rw3: how long it's been on the shelf (or resting), as a line for the sheet ("" if nothing to say).
static func shelf_note(it: Dictionary, shown: bool) -> String:
	if shown:
		var a := SA.age(it)
		match SA.state_of(it):
			"new":
				return "[color=#2f6f73][b]New arrival[/b] · %s: catches the eye[/color]" % ("out today" if a == 0 else "out since yesterday")
			"stale":
				# rw4: in a hot week the market comes to you: re-tag at market before cutting
				var MT = load("res://scenes/hub/market_trends.gd")
				if str(MT.heat(it)) == "up":
					if BL.piece_ask(it) < BL.default_ask(it):
						return "[color=#7a5c48][b]Stale[/b] · on the shelf %d days. [color=#3f7a45][b]Hot this week:[/b] re-tag at market (the Market button) before you cut.[/color][/color]" % a
					return "[color=#7a5c48][b]Stale[/b] · on the shelf %d days, though it's hot this week and tagged at market: give it a day or two before you cut.[/color]" % a
				return "[color=#7a5c48][b]Stale[/b] · on the shelf %d days. Cut the tag 10%%+, list it, or rest it.[/color]" % a
		return "[color=#7a6658]On the shelf %d day%s · stale in %d[/color]" % [a, "" if a == 1 else "s", SA.days_to_stale(it)]
	var r := SA.rest_left(it)
	if r > 0 and SA.is_stale(it):
		return "[color=#7a5c48][b]Resting[/b] · back out in %d day%s and it counts as new[/color]" % [r, "" if r == 1 else "s"]
	return ""
