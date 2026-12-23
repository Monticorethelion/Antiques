extends PModal
## "Plan a trip" card for a venue on the hub map (P8). Shows the place (a crop of its background art
## with the owner's photo pinned on), today's teaser, travel time, arrival time and opening days.
## Closes with true when the player sets off.

const HV := preload("res://scenes/hub/hub_venues.gd")
const VR := preload("res://scenes/hub/venue_rhythm.gd")

var key := ""
var _listings: Array = []

static func open_for(k: String) -> bool:
	var c = load("res://scenes/hub/trip_card.gd").new()
	c.key = k
	c.dismiss_result = false
	PModal.root_add(c)
	var r = await c.closed
	# rw17: "Preview with Marisol" (the estate card on a preview day): the walk round plays from here
	if c.preview:
		await load("res://scenes/hub/favour_ui.gd").marisol_preview()
		return false
	return r == true

## rw17: the card closed on "Preview with Marisol"
var preview := false

func _build() -> void:
	var v: Dictionary = HV.VENUES[key]
	panel_size = Vector2(660, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 26
	var open := GameState.venue_open(key)
	if key == "online":
		var sd := HV._try("res://scenes/venues/online/swap_data.gd")
		if sd:
			var l = sd.call("listings", GameState.day)
			if typeof(l) == TYPE_ARRAY:
				_listings = (l as Array).slice(0, 4)
	var travel := int(v.travel)
	var arrive := GameState.minute + travel
	var late := arrive >= GameState.DAY_END - 15
	# rw19: the Historical Society closes at three (the volunteers go home for their tea)
	var HS = load("res://autoload/society.gd")
	if key == "society":
		late = str(HS.enter_reason(arrive)) == "late"
	# rw20: Hartwell's doors close when the first lot's called (two)
	var HW = load("res://autoload/hartwells.gd")
	if key == "hartwells":
		late = str(HW.enter_reason(arrive)) == "late"
	# rw21: the riverbank: the light goes at six, or the water comes up after noon
	var RB = load("res://autoload/riverbank.gd")
	if key == "riverbank":
		late = str(RB.enter_reason(arrive)) == "late"
	# header picture
	var head := Control.new()
	head.custom_minimum_size = Vector2(608, 200)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(head)
	var bgid := str(v.bg)
	var tex: Texture2D = null
	if bgid != "" and ResourceLoader.exists("res://art/backgrounds/%s.svg" % bgid):
		tex = load("res://art/backgrounds/%s.svg" % bgid)
	var owner := str(v.owner)
	var face: Texture2D = null
	var fp := "res://art/characters/%s/smile.svg" % owner
	if ResourceLoader.exists(fp):
		var at := AtlasTexture.new()
		at.atlas = load(fp)
		var hb: Array = Palette.cast_info(owner).get("head", [160, 150, 280, 280])
		var sc := float(at.atlas.get_width()) / 600.0
		at.region = Rect2(float(hb[0]) * sc, float(hb[1]) * sc, float(hb[2]) * sc, float(hb[3]) * sc)
		face = at
	head.draw.connect(func():
		var r := Rect2(Vector2(4, 4), head.size - Vector2(8, 8))
		head.draw_rect(r.grow(4), Palette.INK)
		if tex:
			# crop the middle band of the 1280x720 background
			var src := Rect2(160, 150, 960, 960.0 * r.size.y / r.size.x)
			head.draw_texture_rect_region(tex, r, Rect2(src.position * (tex.get_width() / 1280.0), src.size * (tex.get_width() / 1280.0)))
		else:
			_draw_phone_header(head, r)
		if not open:
			head.draw_rect(r, Color(Palette.NIGHT, 0.45))
		# gradient at the bottom for the caption
		var g := PackedVector2Array([r.position + Vector2(0, r.size.y - 60), r.end - Vector2(r.size.x, 0) + Vector2(r.size.x, -60), r.end, Vector2(r.position.x, r.end.y)])
		head.draw_polygon(g, PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.1, 0.07, 0.05, 0.75), Color(0.1, 0.07, 0.05, 0.75)]))
		head.draw_string(Palette.font_title_bold, r.position + Vector2(18, r.size.y - 18), str(v.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Palette.PAPER)
		# owner photo pinned in the corner
		if face:
			var pr := Rect2(r.end.x - 132, r.position.y + 12, 112, 124)
			head.draw_set_transform(pr.get_center(), 0.06, Vector2.ONE)
			var lr := Rect2(-pr.size * 0.5, pr.size)
			head.draw_rect(Rect2(lr.position + Vector2(3, 4), lr.size), Color(0, 0, 0, 0.3))
			head.draw_rect(lr, Color("#fbf5e8"))
			var img := Rect2(lr.position + Vector2(8, 8), Vector2(lr.size.x - 16, lr.size.x - 16))
			head.draw_rect(img, Palette.cast_color(owner).lightened(0.55))
			head.draw_texture_rect(face, img, false)
			head.draw_rect(img, Color(Palette.INK, 0.5), false, 1.0)
			var nm := Palette.cast_name(owner)
			var nw := Palette.font_hand.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			head.draw_string(Palette.font_hand, Vector2(-nw * 0.5, lr.end.y - 4), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.INK)
			head.draw_circle(Vector2(0, lr.position.y + 2), 5, Palette.ROSE)
			head.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		if not open:
			head.draw_set_transform(r.get_center() + Vector2(-60, -10), -0.12, Vector2.ONE)
			var st := "CLOSED TODAY"
			var sw := Palette.font_ui_black.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
			head.draw_rect(Rect2(-sw * 0.5 - 14, -30, sw + 28, 46), Color(Palette.DANGER, 0.9), false, 4.0)
			head.draw_string(Palette.font_ui_black, Vector2(-sw * 0.5, 6), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(Palette.PAPER, 0.95))
			head.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE))
	# kind line
	var kind := Palette.label("%s  ·  %s" % [str(v.kind).to_upper(), GameState.venue_days(key).to_upper()], Palette.font_ui_black, 16, Palette.INK_SOFT)
	body.add_child(kind)
	# teaser
	var tz := HV.teaser(key)
	if tz != "":
		var tl := para("[color=#6b4a6e][font_size=24]%s[/font_size][/color]" % tz, 22, 600)
		tl.add_theme_font_override("normal_font", Palette.font_hand)
		body.add_child(tl)
	body.add_child(para(str(v.blurb), 19, 600))
	# rw19: the Society's hours, and what's waiting there
	if key == "society":
		var lines: Array = ["[b]%s.[/b]" % str(HS.hours_text())]
		if open and arrive < int(HS.OPEN):
			lines.append("You'd be there at %s and wait %d minutes on the step: Hazel unlocks at ten sharp." % [Palette.time_str(arrive), int(HS.OPEN) - arrive])
		var ln: Dictionary = HS.on_loan()
		if not ln.is_empty():
			lines.append("In the case: the %s, back %s." % [str(ItemDB.get_def(str(ln.inst.get("id", ""))).get("name", "piece")), str(HS.day_text(int(ln.back)))])
		var fd := str(HS.file_due())
		if fd != "":
			lines.append("In the boxes: [i]%s[/i]." % str(HS.FILE_TITLES[fd]))
		body.add_child(para("[color=#6e3226]%s[/color]" % " ".join(lines), 18, 600))
	# rw20: Hartwell's: the sale, a Larkspur lot, your consignments
	if key == "hartwells":
		var hl: Array = ["[b]%s.[/b]" % str(HW.hours_text())]
		var nx: int = HW.next_trip(arrive)
		if open and not late and arrive < int(HW.DOORS):
			hl.append("You'd be there at %s and wait for the doors at half past twelve." % Palette.time_str(arrive))
		for l in HW.catalogue(nx):
			if str(l.kind) == "lark":
				hl.append("Lot %d %s is Rosalind's Larkspur. Not won, it goes to Vivian Thorne." % [int(l.n), "today" if nx == GameState.day else HW.day_text(nx)])
		var rl: String = HW.record_line()
		if rl != "":
			hl.append(rl)
		var why: String = str(HW.enter_reason(arrive))
		if why == "":
			hl.append("A day out: back about %s at the earliest." % Palette.time_str(maxi(arrive, int(HW.SALE_AT)) + int(HW.LOT_MIN) * 7 + int(HW.RETURN)))
		elif why == "day":
			hl.append("No sale today: the next is %s." % HW.day_text(HW.next_sale()))
		body.add_child(para("[color=#2c3a5c]%s[/color]" % " ".join(hl), 18, 600))
	# rw21: the riverbank: the river today, what the bank's given, the charger's trail
	if key == "riverbank":
		var rl2: Array = ["[b]%s[/b]" % str(RB.river_line())]
		if open and arrive < int(RB.OPEN):
			rl2.append("You'd be there at %s and wait for the light till eight." % Palette.time_str(arrive))
		var tl2: String = RB.trail_line()
		if tl2 != "" and int(RB.cg_stage()) < 5:
			rl2.append(tl2)
		var rec: String = RB.record_line()
		if rec != "":
			rl2.append(rec.substr(0, 1).to_upper() + rec.substr(1) + ".")
		if not open:
			rl2.append("Next low water: %s." % Palette.weekday(int(RB.next_low(GameState.day + 1))))
		body.add_child(para("[color=#3e5a3a]%s[/color]" % " ".join(rl2), 18, 600))
	# rw5: the thrift's week at a glance (new racks Tue / Fri, your visits, today)
	if key == "thrift":
		body.add_child(_rack_week())
		# rw5 round 2: what today's trip costs tomorrow
		if open and not HV.done_today(key) and not VR.is_rack_day(GameState.day + 1):
			var nr := VR.next_rack_day(GameState.day)
			var w := para("[color=#9a3f4f]Go today and tomorrow's floor will be picked over. Next new racks: %s.[/color]" % Palette.weekday(nr), 18, 600)
			body.add_child(w)
	# info chips
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	if travel > 0:
		row.add_child(_chip("van", "%d min drive" % travel if key != "online" else "Pickups: %d min" % travel, Palette.TEAL))
		if key == "society" and open and arrive < int(HS.OPEN):
			# rw19 r2: early, you wait on the step: the chip says what that costs
			row.add_child(_chip("clock", "Wait till 10 (+%d min)" % (int(HS.OPEN) - arrive), Palette.DANGER))
		elif key == "hartwells" and str(HW.enter_reason(arrive)) in ["day", "done", "night", "locked"]:
			pass   # rw20 r2: no sale to drive to: no arrival time
		elif key != "online":
			row.add_child(_chip("clock", "Arrive %s" % Palette.time_str(arrive), Palette.DANGER if late else Palette.PLUM))
	if key in ["thrift", "antique"]:
		var lv := VR.last_visit_text(key)
		var picked := key == "thrift" and VR.picked_over("thrift", GameState.day)
		row.add_child(_chip("calendar", lv, Palette.ROSE if picked else Palette.WOOD))
	var done := HV.done_today(key)
	if done:
		row.add_child(_chip("check", "Done today", Palette.INK_SOFT))
	elif open:
		row.add_child(_chip("check", "Open today", Palette.MONEY))
	elif key == "hartwells":
		row.add_child(_chip("calendar", "Next sale %s" % HW.day_text(HW.next_sale(GameState.day + 1)), Palette.ROSE))
	else:
		var n := GameState.days_until_open(key)
		row.add_child(_chip("calendar", "Opens %s" % Palette.weekday(GameState.day + n), Palette.ROSE))
	# a heads-up before a wasted drive: the till can't cover what's usually for sale there
	var floor_cash := {"thrift": 6, "antique": 60, "estate": 30, "auction": 40}
	if open and not done and floor_cash.has(key) and GameState.money < int(floor_cash[key]):
		var warn := para("[color=#b84a3a]You've only got [b]%s[/b] in the till, hardly enough for anything there. The drive still costs time.[/color]" % Palette.money_str(GameState.money), 18, 600)
		body.add_child(warn)
	_add_odds()
	# buttons
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 20)
	body.add_child(btns)
	var no := BrassButton.make("Not now", "paper", 200)
	no.pressed.connect(func(): close(false))
	btns.add_child(no)
	var go_txt := "Open Swapline" if key == "online" else "Drive there"
	if done:
		go_txt = "Done today"
	elif not open:
		go_txt = "Closed today"
	elif late and key != "online":
		go_txt = "Too late today"
	# rw17: Marisol's preview day (her favour): the day before a sale, an hour round the house with her
	var pv: Dictionary = load("res://autoload/favours.gd").preview_today() if key == "estate" else {}
	if not pv.is_empty():
		var FVp = load("res://autoload/favours.gd")
		var how: String = ["", "15% off the ticket", "20% off the ticket", "at her lowest price"][clampi(int(FVp.level("marisol")), 0, 3)]
		var pn := para("[color=#6b4a6e][b]Preview day.[/b] Marisol's setting up %s's sale. The drive out and an hour round the house with her, and she'll hold %s for you, %s, before the doors open.[/color]" % [Palette.weekday(int(pv.sale_day)), "one piece" if int(pv.picks) == 1 else "%d pieces" % int(pv.picks), how], 18, 600)
		body.add_child(pn)
		body.move_child(pn, btns.get_index())
		var pb := BrassButton.make("Preview with Marisol · %d h" % int(round(FVp.preview_cost() / 60.0)), "plum", 330)
		pb.icon_name = "eye"
		pb.pressed.connect(func():
			preview = true
			close(false))
		btns.add_child(pb)
		return
	var go := BrassButton.make(go_txt, "teal", 260)
	go.icon_name = "play"
	go.disabled = done or not open or (late and key != "online") or GameState.minutes_left_today() <= 0
	go.pressed.connect(func(): close(true))
	btns.add_child(go)

## What turns up here, from the real loot tables, and how your specialties fare at this venue.
func _add_odds() -> void:
	var src: String = {"estate": "estate", "thrift": "thrift", "antique": "antique", "auction": "auction", "online": "online"}.get(key, "")
	if src == "":
		return
	var w: Dictionary = ItemDB.loot_weights(src, {"no_story": true})
	var by := {}
	var tot := 0.0
	for id in w:
		var cat := str(ItemDB.get_def(str(id)).get("category", ""))
		by[cat] = float(by.get(cat, 0.0)) + float(w[id])
		tot += float(w[id])
	if tot <= 0.0:
		return
	var cats: Array = by.keys()
	cats.sort_custom(func(a, b): return float(by[a]) > float(by[b]))
	var top: Array = []
	for c in cats.slice(0, 3):
		top.append(ItemDB.category_label(str(c)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	var l := Palette.label("Turns up most: " + ", ".join(top), Palette.font_ui_bold, 17, Palette.INK_SOFT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	# your specialties: odds of a piece you read on sight
	var mine := 0.0
	var stamps: Array = []
	for c in by:
		var pk := GameState.specialist_for(str(c))
		if pk != "":
			mine += float(by[c])
			var stp := GameState.specialist_stamp(pk)
			if not stamps.has(stp):
				stamps.append(stp)
	if stamps.is_empty():
		return
	var pct := int(round(100.0 * mine / tot))
	var txt := "%s · about 1 find in %d here you read on sight" % [" + ".join(stamps), maxi(1, int(round(100.0 / maxf(1.0, pct))))] if pct < 50 else "%s · most finds here you read on sight" % " + ".join(stamps)
	# with many specialties the list is what gets shortened, never the odds after it
	var names := " + ".join(stamps)
	var tail := txt.substr(names.length())
	var tail_w := Palette.font_ui_black.get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	txt = preload("res://scenes/booth/stock_drawer.gd").fit(Palette.font_ui_black, names, 16, 552.0 - tail_w) + tail
	var st := Control.new()
	var fw := Palette.font_ui_black.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	st.custom_minimum_size = Vector2(minf(600, fw + 56), 42)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.draw.connect(func():
		var r := Rect2(Vector2(2, 3), st.size - Vector2(4, 6))
		st.draw_rect(r, Color(Palette.PLUM, 0.1))
		st.draw_rect(r, Color(Palette.PLUM, 0.75), false, 2.5)
		HubGlyphs.draw(st, "search", Vector2(22, st.size.y * 0.5), 20, Palette.PLUM)
		st.draw_string(Palette.font_ui_black, Vector2(40, st.size.y * 0.5 + 6), txt, HORIZONTAL_ALIGNMENT_LEFT, st.size.x - 46, 16, Palette.PLUM.darkened(0.2)))
	body.add_child(st)

## rw5: Monday to Sunday of this week at Second Chances: NEW RACKS on Tuesday and Friday, a tick on the
## days you went, today ringed, a picked-over day hatched.
func _rack_week() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(608, 100)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mon := GameState.day - GameState.weekday_index()
	c.draw.connect(func():
		var cw := c.size.x / 7.0
		for i in 7:
			var d := mon + i
			var r := Rect2(Vector2(i * cw + 3, 4), Vector2(cw - 6, 92))
			var rack := VR.is_rack_day(d) and d >= 1
			var fill := Color(Palette.TEAL, 0.16) if rack else Color(Palette.PAPER_DARK, 0.55)
			var edge := Color(Palette.TEAL, 0.7) if rack else Color(Palette.INK, 0.18)
			Palette.draw_round_rect(c, r, 8, fill, edge, 2)
			if d < 1:
				continue
			var today := d == GameState.day
			if today:
				Palette.draw_round_rect(c, r.grow(2), 10, Color(0, 0, 0, 0), Palette.BRASS_DARK, 3)
			var wd := Palette.weekday_short(d).to_upper()
			c.draw_string(Palette.font_ui_black, Vector2(r.position.x, r.position.y + 21), wd, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, Palette.INK if today else Palette.INK_SOFT)
			var sub := ""
			var sc := Palette.INK_SOFT
			if rack:
				sub = "NEW RACKS"
				sc = Palette.TEAL.darkened(0.2)
			elif d <= GameState.day and VR.picked_over("thrift", d):
				sub = "picked over"
				sc = Palette.ROSE.darkened(0.15)
			if rack:
				# (two lines at 15 px: readable on a phone)
				c.draw_string(Palette.font_ui_black, Vector2(r.position.x, r.position.y + 41), "NEW", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, sc)
				c.draw_string(Palette.font_ui_black, Vector2(r.position.x, r.position.y + 57), "RACKS", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, sc)
			elif sub != "":
				c.draw_string(Palette.font_hand, Vector2(r.position.x, r.position.y + 46), sub, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 17, sc)
			if VR.visited_on("thrift", d):
				HubGlyphs.draw(c, "check", Vector2(r.get_center().x, r.end.y - 14), 18, Palette.MONEY.darkened(0.1))
			elif today:
				c.draw_string(Palette.font_hand, Vector2(r.position.x, r.end.y - 7), "today", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, Palette.ink(Palette.BRASS_DARK)))
	return c

func _chip(icon: String, txt: String, col: Color) -> Control:
	var c := Control.new()
	var fw := Palette.font_ui_bold.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	c.custom_minimum_size = Vector2(fw + 50, 40)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var r := Rect2(Vector2(0, 2), c.size - Vector2(0, 4))
		Palette.draw_round_rect(c, r, 18, Color(col, 0.12), Color(col, 0.55), 2)
		HubGlyphs.draw(c, icon, Vector2(21, c.size.y * 0.5), 20, col)
		c.draw_string(Palette.font_ui_bold, Vector2(38, c.size.y * 0.5 + 6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col.darkened(0.25)))
	return c

func _draw_phone_header(ci: Control, r: Rect2) -> void:
	ci.draw_rect(r, Color("#2f6f73"))
	for i in 9:
		ci.draw_circle(r.position + Vector2(40 + i * 70, 40 + (i % 3) * 50), 40 + (i % 2) * 20, Color(1, 1, 1, 0.05))
	# today's real listings: photo thumb, title, price
	for i in 4:
		var cr := Rect2(r.position + Vector2(24 + i * 146, 16), Vector2(130, 114))
		Palette.draw_round_rect(ci, Rect2(cr.position + Vector2(2, 4), cr.size), 10, Color(0, 0, 0, 0.25))
		Palette.draw_round_rect(ci, cr, 10, Color("#f4ead7"))
		var ph := Rect2(cr.position + Vector2(8, 8), Vector2(114, 60))
		ci.draw_rect(ph, Color("#d9ccb0"))
		if i < _listings.size():
			var l: Dictionary = _listings[i]
			var id := str(l.get("shown_id", l.get("inst", {}).get("id", "")))
			var tex := ItemDB.thumb(id, 128)
			if tex:
				var s := minf(ph.size.x / tex.get_width(), ph.size.y / tex.get_height()) * 0.92
				var ts := Vector2(tex.get_width(), tex.get_height()) * s
				ci.draw_texture_rect(tex, Rect2(ph.get_center() - ts * 0.5, ts), false)
			var t := str(l.get("title", ""))
			ci.draw_string(Palette.font_ui_bold, cr.position + Vector2(8, 84), load("res://scenes/booth/stock_drawer.gd").fit(Palette.font_ui_bold, t, 15, 114), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.INK)
			ci.draw_string(Palette.font_ui_black, cr.position + Vector2(8, 104), Palette.money_str(int(l.get("price", 0))), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.ink(Palette.MONEY))
			ci.draw_string(Palette.font_ui_semibold, cr.position + Vector2(64, 104), "%.1f mi" % float(l.get("dist", 1.0)), HORIZONTAL_ALIGNMENT_LEFT, 60, 16, Palette.INK_SOFT)
		ci.draw_rect(ph, Color(Palette.INK, 0.3), false, 1.0)
