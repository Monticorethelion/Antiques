extends Control
## Day planner card on the right of the hub (P8): weekday, day/week, a sun dial that tracks the clock
## from 8 AM to 9 PM, rent countdown and today's notes (events, story teasers, radio tip).

const HV := preload("res://scenes/hub/hub_venues.gd")
const SD := preload("res://scenes/hub/story_director.gd")

var notes: Array = []   # [{text, col, icon}]
var _seed := 77

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	GameState.time_changed.connect(_on_time)

func _on_time(_d: int, _m: int) -> void:
	queue_redraw()

func rebuild() -> void:
	notes = []
	if GameState.rent_owed > 0:
		notes.append({"text": "OWE %s rent! Pay by %s" % [Palette.money_str(GameState.rent_owed), Palette.weekday(GameState.rent_grace_until)], "col": Palette.DANGER, "icon": "rent"})
	elif GameState.rent_strikes > 0:
		var left := GameState.STRIKE_CLEAR_WEEKS - int(GameState.flags.get("clean_weeks", 0))
		notes.append({"text": "Late mark: %d more on-time week%s clears it" % [left, "" if left == 1 else "s"], "col": Palette.DANGER, "icon": "rent"})
	for t in SD.teasers():
		notes.append({"text": str(t.text), "col": Palette.PLUM, "icon": "sparkle"})
	var c := GameState.todays_call()
	if str(c.get("kind", "")) != "" and bool(c.get("accepted", false)):
		notes.append({"text": "Took %s's call" % str(GameState.contact_def(str(c.branch)).get("name", "a contact")).get_slice(" ", 0), "col": Palette.PLUM, "icon": "speech"})
	if GameState.venue_open("estate"):
		if HV.done_today("estate"):
			notes.append({"text": "Estate sale: been and gone", "col": Palette.INK_SOFT, "icon": "home"})
		else:
			notes.append({"text": "Estate sale today", "col": Color("#4f7a56"), "icon": "home"})
	if GameState.venue_open("auction"):
		if HV.done_today("auction"):
			notes.append({"text": "Auction's over for today", "col": Palette.INK_SOFT, "icon": "tag"})
		else:
			notes.append({"text": "Storage auction, 10 AM", "col": Palette.TEAL, "icon": "tag"})
	if GameState.decor_bonus("radio_tips") > 0:
		notes.append({"text": HV.radio_tip(), "col": Palette.WOOD, "icon": "sound"})
	var jobs := GameState.workshop_jobs.size()
	if jobs > 0:
		notes.append({"text": "%d job%s on the workbench" % [jobs, "" if jobs == 1 else "s"], "col": Palette.WOOD_DARK, "icon": "clock"})
	# open requests and half-finished sets: the reasons to go out hunting today
	if notes.size() < 4:
		var BLg = load("res://scenes/booth/booth_logic.gd")
		var reqs: Array = BLg.active_requests() if BLg else []
		if not reqs.is_empty():
			var r0: Dictionary = reqs[0]
			var nm := str(ItemDB.get_def(str(r0.req.get("id", ""))).get("name", "something"))
			notes.append({"text": "%s wants: %s (%s)" % [BLg.cname(str(r0.cid)), nm, BLg.deadline_text(r0.req)], "col": Palette.ROSE.darkened(0.2), "icon": "note"})
	if notes.size() < 4:
		for sid in ItemDB.sets():
			if str(sid) == "larkspur":
				continue
			var prog := ItemDB.set_progress(str(sid))
			if int(prog.count) > 0 and not bool(prog.complete):
				notes.append({"text": "%s: %d of %d. June hunts the rest" % [str(ItemDB.get_set(str(sid)).get("name", "Set")).trim_prefix("The "), int(prog.count), int(prog.total)], "col": Palette.TEAL.darkened(0.1), "icon": "star"})
				break
	if notes.is_empty():
		notes.append({"text": "A quiet day. Good for digging.", "col": Palette.INK_SOFT, "icon": "note"})
	queue_redraw()

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	Palette.draw_paper(self, r, _seed, Palette.PAPER, {"amp": 3.0, "shadow": 1.4})
	# binder rings
	for x in [r.size.x * 0.3, r.size.x * 0.7]:
		draw_rect(Rect2(x - 9, -8, 18, 20), Color(Palette.INK, 0.25))
		draw_arc(Vector2(x, 2), 8, PI, TAU, 16, Palette.BRASS_DARK, 4.0, true)
		draw_arc(Vector2(x, 2), 8, PI * 1.1, PI * 1.6, 8, Palette.BRASS_LIGHT, 1.5, true)
	var ink := Palette.INK
	var wd := Palette.weekday(GameState.day)
	draw_string(Palette.font_title_bold, Vector2(18, 48), wd, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, ink)
	draw_string(Palette.font_ui_bold, Vector2(19, 72), ("DAY %d  ·  WEEK %d of 12" % [GameState.day, GameState.week()]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.INK_SOFT)
	# sun dial
	var dial_c := Vector2(size.x * 0.5, 142)
	var rad := 60.0
	var t := clampf(float(GameState.minute - GameState.DAY_START) / float(GameState.DAY_END - GameState.DAY_START), 0.0, 1.0)
	var arc_pts := PackedVector2Array()
	for i in 33:
		var a := PI + PI * i / 32.0
		arc_pts.append(dial_c + Vector2(cos(a), sin(a)) * rad)
	draw_polyline(arc_pts, Color(Palette.INK, 0.25), 2.0, true)
	# elapsed part
	var el := PackedVector2Array()
	for i in int(32 * t) + 1:
		var a := PI + PI * i / 32.0
		el.append(dial_c + Vector2(cos(a), sin(a)) * rad)
	if el.size() > 1:
		draw_polyline(el, Palette.BRASS, 4.0, true)
	for k in 14:
		var a := PI + PI * k / 13.0
		var p := dial_c + Vector2(cos(a), sin(a)) * rad
		draw_line(p, p + Vector2(cos(a), sin(a)) * (7 if k % 4 == 0 else 4), Color(Palette.INK, 0.45), 1.5, true)
	draw_line(dial_c + Vector2(-rad - 10, 0), dial_c + Vector2(rad + 10, 0), Color(Palette.INK, 0.35), 1.5)
	var sa := PI + PI * t
	var sp := dial_c + Vector2(cos(sa), sin(sa)) * rad
	var evening := t > 0.82
	if evening:
		Palette.draw_glow(self, sp, 22, Color("#8fa0d8", 0.5))
		HubGlyphs.draw(self, "moon", sp, 26, Palette.NIGHT)
	else:
		Palette.draw_glow(self, sp, 26, Color(Palette.GLOW, 0.7))
		draw_circle(sp, 11, Palette.INK)
		draw_circle(sp, 9.5, Color("#f2b84a"))
		draw_circle(sp + Vector2(-3, -3), 3.5, Color(1, 1, 1, 0.6))
	var ts := Palette.time_str(GameState.minute)
	var fw := Palette.font_ui_black.get_string_size(ts, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(Palette.font_ui_black, dial_c + Vector2(-fw * 0.5, -8), ts, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ink)
	var left := GameState.minutes_left_today()
	var lt := ("%dh %02dm of daylight left" % [left / 60, left % 60]) if left > 0 else "Day's over: head home"
	var lw := Palette.font_hand.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	draw_string(Palette.font_hand, dial_c + Vector2(-lw * 0.5, 20), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.ROSE.darkened(0.2) if left < 120 else Palette.INK_SOFT)
	# rent line
	var y := 174.0
	draw_line(Vector2(14, y), Vector2(size.x - 14, y), Color(Palette.TEAL, 0.2), 1.0)
	var dl := GameState.days_until_rent()
	var rent_txt := "Rent %s %s" % [Palette.money_str(GameState.next_rent()), "due TONIGHT" if dl == 0 else ("due tomorrow" if dl == 1 else "in %d days" % dl)]
	PIcons.draw(self, "rent", Vector2(28, y + 21), 20, Palette.DANGER if dl <= 1 else Palette.ROSE)
	draw_string(Palette.font_ui_bold, Vector2(44, y + 27), rent_txt, HORIZONTAL_ALIGNMENT_LEFT, size.x - 52, 15, Palette.DANGER if dl <= 1 else ink)
	# the pace line: where this week is heading, so falling behind shows before rent night
	var fnt: Font = Palette.font_hand
	var pc := pace_text()
	y += 34
	var pcol: Color = pc[1]
	for ln in _wrap(str(pc[0]), fnt, 18, size.x - 54):
		draw_string(fnt, Vector2(44, y + 12), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, pcol)
		y += 20
	# notes: only whole notes are drawn (a note that won't fit is left for the notebook, never cut mid-word)
	y += 6
	draw_line(Vector2(14, y - 6), Vector2(size.x - 14, y - 6), Color(Palette.TEAL, 0.2), 1.0)
	var bottom := size.y - 8
	for n in notes:
		var lines := _wrap(str(n.text), fnt, 19, size.x - 54)
		if y + lines.size() * 23 > bottom:
			if n == notes[0]:
				# the most urgent note always shows: squeeze it into what's left, ending on a whole word
				var room := maxi(1, int((bottom - y) / 23.0))
				if lines.size() > room:
					lines = lines.slice(0, room)
					lines[-1] = str(lines[-1]) + "…"
			else:
				continue
		PIcons.draw(self, str(n.icon), Vector2(28, y + 12), 16, n.col)
		for ln in lines:
			draw_string(fnt, Vector2(44, y + 19), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, n.col.darkened(0.1))
			y += 23
		y += 6

## ["At this pace: +$X by Sunday, rent covered", colour]
func pace_text() -> Array:
	var p := GameState.pace()
	var rent := int(p.rent)
	if GameState.rent_owed > 0:
		if GameState.money >= GameState.rent_owed:
			return ["Cash covers the back rent: keep it till %s" % Palette.weekday_short(GameState.rent_grace_until), Palette.WOOD_DARK]
		return ["Back rent first: %s short" % Palette.money_str(GameState.rent_owed - GameState.money), Palette.DANGER]
	if not bool(p.known):
		if GameState.money >= rent:
			return ["Cash covers rent, %s to spare" % Palette.money_str(GameState.money - rent), Color("#4f7a56")]
		return ["Rent needs %s more by Sunday" % Palette.money_str(rent - GameState.money), Palette.ROSE.darkened(0.2)]
	var gain := int(p.to_rent)
	var sign := "+" if gain >= 0 else "-"
	var head := "At this pace: %s%s by Sunday" % [sign, Palette.money_str(absi(gain))]
	if int(p.short) > 0:
		return [head + ", %s short" % Palette.money_str(int(p.short)), Palette.DANGER]
	var spare := int(p.cash_at_rent) - rent
	return [head + ", %s spare" % Palette.money_str(spare), Color("#4f7a56") if spare >= rent * 0.25 else Palette.WOOD_DARK]

func _wrap(text: String, fnt: Font, fs: int, width: float) -> Array:
	var out: Array = []
	var cur := ""
	for w in text.split(" "):
		var t := w if cur == "" else cur + " " + w
		if fnt.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and cur != "":
			out.append(cur)
			cur = w
		else:
			cur = t
	if cur != "":
		out.append(cur)
	return out
