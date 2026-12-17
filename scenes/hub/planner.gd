extends Control
## Day planner card on the right of the hub (P8): weekday, day/week, today's foot-traffic chart (rw1:
## busy and quiet hours, the clock marked on it), rent countdown and today's notes (events, story
## teasers, radio tip).

const HV := preload("res://scenes/hub/hub_venues.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")

var notes: Array = []   # [{text, col, icon}]
var _seed := 77

var chart_btn: Button

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	GameState.time_changed.connect(_on_time)
	# tap the chart for a word on how the crowd works (touch: nothing hides behind hover)
	chart_btn = Button.new()
	chart_btn.flat = true
	chart_btn.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		chart_btn.add_theme_stylebox_override(st, empty)
	chart_btn.position = Vector2(8, 80)
	chart_btn.size = Vector2(216, 104)
	chart_btn.pressed.connect(explain_traffic)
	add_child(chart_btn)

## Toast: what the chart means and what's left of today's crowd.
func explain_traffic() -> void:
	var t := "Weekend: busy from late morning on." if BL.is_weekend(GameState.day) else "Busiest at lunch (11-2) and after work (5-7); quiet mornings and mid-afternoon."
	var sh := int(BL.traffic_today().get("shifts", 0))
	if sh > 0:
		t += " You've had %d shift%s today: about %d%% of the crowd is left." % [sh, "" if sh == 1 else "s", int(round(BL.crowd_left() * 100.0))]
	else:
		t += " Every shift you work today thins the crowd for the next."
	Toast.show_toast(t, "info", "clock", 4.5)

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
	var tn := traffic_note()
	if not tn.is_empty():
		notes.append(tn)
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
	# today's foot traffic (rw1): the clock and the crowd in one chart
	_draw_traffic(Rect2(14, 80, size.x - 28, 102))
	# rent line
	var y := 186.0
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

## Foot traffic, drawn into `r`: one bar per opening hour (rushes in brass, quiet hours pale), the hours
## gone faded, what's left of today's crowd filled in under a ghost of the full bar, a "now" line with
## the sun on it, the rushes labelled and the clock + daylight left on top.
func _draw_traffic(r: Rect2) -> void:
	var ink := Palette.INK
	var d := GameState.day
	var now := GameState.minute
	# clock + daylight left
	var ts := Palette.time_str(now)
	draw_string(Palette.font_ui_black, Vector2(r.position.x + 4, r.position.y + 18), ts, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, ink)
	var left := GameState.minutes_left_today()
	var lt := ("%dh %02dm left" % [left / 60, left % 60]) if left > 0 else "Day's over"
	var lw := Palette.font_hand.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	draw_string(Palette.font_hand, Vector2(r.end.x - lw - 2, r.position.y + 18), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.ROSE.darkened(0.2) if left < 120 else Palette.INK_SOFT)
	var curve := BL.traffic_curve(d)
	var h0 := GameState.day_start_minute() / 60
	var h1 := GameState.DAY_END / 60   # exclusive
	var nb := h1 - h0
	var base_y := r.end.y - 20.0
	var top_y := r.position.y + 44.0
	var max_h := base_y - top_y
	var slot := r.size.x / float(nb)
	var crowd := BL.crowd_left(d)
	var vmax := 2.0
	# soft panel behind the chart
	Palette.draw_round_rect(self, Rect2(r.position.x, r.position.y + 26, r.size.x, base_y - r.position.y - 26 + 2), 6, Color(Palette.PAPER_DARK, 0.55))
	for i in nb:
		var h := h0 + i
		var v := float(curve[h])
		var x := r.position.x + slot * i + 1.5
		var w := slot - 3.0
		var full := clampf(v / vmax, 0.05, 1.0) * max_h
		var col := Palette.SAGE.darkened(0.05)
		if v >= 1.3:
			col = Palette.BRASS
		elif v < 0.75:
			col = Palette.PAPER_SHADE.darkened(0.12)
		var past := (h + 1) * 60 <= now
		if past:
			col = Color(col, 0.3)
			draw_rect(Rect2(x, base_y - full, w, full), col)
			continue
		var fill := full * crowd
		if crowd < 0.98:
			# the full crowd as a ghost, what's left of it filled in
			draw_rect(Rect2(x, base_y - full, w, full), Color(Palette.INK, 0.25), false, 1.0)
		draw_rect(Rect2(x, base_y - fill, w, fill), col)
		draw_rect(Rect2(x, base_y - fill, w, 2.0), col.lightened(0.3))
	draw_line(Vector2(r.position.x, base_y + 1), Vector2(r.end.x, base_y + 1), Color(Palette.INK, 0.55), 1.5)
	# now: a line through the bars with the sun sitting on the base line
	var nx := -100.0
	if now < GameState.DAY_END:
		nx = r.position.x + slot * (float(now) / 60.0 - h0)
		draw_line(Vector2(nx, top_y - 4), Vector2(nx, base_y), Palette.ROSE.darkened(0.15), 2.5, true)
	# rush labels over their bars, on a scrap of paper so the now line never cuts through them
	for ru in BL.traffic_rushes(d):
		var a := int(ru[0])
		var b := int(ru[1])
		if b < h0:
			continue
		var cx := r.position.x + slot * (float(maxi(a, h0) - h0) + float(b - maxi(a, h0) + 1) * 0.5)
		var peak := 0.0
		for h in range(maxi(a, h0), b + 1):
			peak = maxf(peak, float(curve[h]))
		var ly := base_y - clampf(peak / vmax, 0.05, 1.0) * max_h - 5.0
		var txt := str(ru[2])
		var gone := (b + 1) * 60 <= now
		var col2 := Color(Palette.INK_SOFT, 0.7) if gone else Palette.BRASS_DARK
		var tw := Palette.font_hand.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var tx := clampf(cx - tw * 0.5, r.position.x + 2, r.end.x - tw - 2)
		if nx > tx - 4 and nx < tx + tw + 4:
			draw_rect(Rect2(tx - 3, ly - 14, tw + 6, 18), Color(Palette.PAPER, 0.92))
		draw_string(Palette.font_hand, Vector2(tx, ly), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col2)
	# hour marks under the base line (the one under the sun steps aside)
	for h: int in [9, 12, 15, 18]:
		if h < h0 or h >= h1:
			continue
		var hx := r.position.x + slot * (h - h0)
		var lab := _hr(h * 60)
		var hw := Palette.font_ui_bold.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_line(Vector2(hx, base_y + 1), Vector2(hx, base_y + 5), Color(Palette.INK, 0.5), 1.0)
		if absf(hx - nx) < hw * 0.5 + 9:
			continue
		draw_string(Palette.font_ui_bold, Vector2(hx - hw * 0.5, base_y + 18), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.INK_SOFT)
	if nx > 0:
		var sp := Vector2(nx, base_y + 6)
		Palette.draw_glow(self, sp, 16, Color(Palette.GLOW, 0.7))
		draw_circle(sp, 8, Palette.INK)
		draw_circle(sp, 6.5, Color("#f2b84a"))
		draw_circle(sp + Vector2(-2, -2), 2.5, Color(1, 1, 1, 0.6))

## The planner's word on the crowd: thinning after shifts, else the next rush still ahead ({} = none).
func traffic_note() -> Dictionary:
	if GameState.minutes_left_today() <= 0:
		return {}
	var t := BL.traffic_today()
	var sh := int(t.get("shifts", 0))
	if BL.crowd_left() < 0.85 and sh > 0:
		return {"text": "%d shift%s in: the crowd's thinning" % [sh, "" if sh == 1 else "s"], "col": Palette.INK_SOFT, "icon": "clock"}
	var hr := GameState.minute / 60
	for ru in BL.traffic_rushes(GameState.day):
		if int(ru[1]) >= hr:
			var a := int(ru[0]) * 60
			var b := (int(ru[1]) + 1) * 60
			var when := ("on till " + _hr(b)) if a <= GameState.minute else (_hr(a) + "-" + _hr(b))
			return {"text": "%s %s" % [str(ru[2]), when], "col": Palette.BRASS_DARK, "icon": "clock"}
	return {}

## 11am, noon, 5pm
static func _hr(m: int) -> String:
	var h := (m / 60) % 24
	if h == 12:
		return "noon"
	return "%d%s" % [12 if h % 12 == 0 else h % 12, "am" if h < 12 else "pm"]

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
