extends Control
## Rework step 19: the Larkspur Falls Historical Society, a late-game place (rules: autoload/society.gd "HS";
## scenes: data/story/rw19_society.vn; host: Hazel Kowalczyk, data/cast.json "hazel").
## The reading room of the old Number Two schoolhouse (art/backgrounds/society_room.svg), Hazel on the left, and
## on the right the room's card: the clock to three, and four things to do, each with what it costs in hours
## and what it would do now (a 64 px+ card, greyed with the reason when it can't):
##   Research a piece (HS.research, 2 h; 90 min on Saturdays with Dez), Lend or give to the case (HS.lend /
##   HS.give, 30 min), Read in the archive (a story file + the Larkspur file's leads, 2 h; HS.read_file,
##   HS.leads), Support the Society (the plaque / the glass negatives, HS.sponsor).
## The foot: what's in the case, and the Society's share of the Nest's name.
## Arrival: the drive (HS.TRAVEL, unless Router.params.no_travel), waiting on the step until ten if early;
## closed (not its day, after three, the night): Hazel at the door, back to the hub, no drive charged.
## Back (or three o'clock) returns to the hub.

const HS := preload("res://autoload/society.gd")
const MS := preload("res://autoload/mall_standing.gd")
const LK := preload("res://autoload/larkspur.gd")
const SocietyPick := preload("res://scenes/venues/society/society_pick.gd")
const CARD := Vector2(560, 92)

var busy := false
var _top: TopBar
var _bg: TextureRect
var _hazel: TextureRect
var _panel: PaperPanel
var _clock_l: Label
var _foot_l: RichTextLabel
var _cards: Dictionary = {}
## r2: the Society's case, drawn in the room's open floor between Hazel and the card (the painted one by the
## window sits behind the card at both widths): what you've lent is in it
var _case_view: Control
const CASE_SIZE := Vector2(204, 178)
## r2: what just happened at the table, in a line at the card's foot (instead of a toast over the next card)
var _last := ""
## shots / tests: {"skip_arrival": true} skips the greeting
var opts: Dictionary = {}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg = TextureRect.new()
	_bg.texture = load("res://art/backgrounds/%s.svg" % HS.BG)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_hazel = TextureRect.new()
	_hazel.texture = load("res://art/characters/hazel/smile.svg")
	_hazel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hazel.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_hazel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hazel.anchor_top = 1.0
	_hazel.anchor_bottom = 1.0
	var fr := PersonArt.figure_rect(Vector2(24, -630), 0.7)
	_hazel.offset_left = fr.position.x
	_hazel.offset_right = fr.end.x
	_hazel.offset_top = fr.position.y
	_hazel.offset_bottom = fr.end.y
	add_child(_hazel)
	_case_view = Control.new()
	_case_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_case_view.size = CASE_SIZE
	_case_view.draw.connect(_draw_case)
	add_child(_case_view)
	resized.connect(_place_case)
	_build_panel()
	_top = TopBar.new()
	_top.title = "Historical Society"
	_top.show_back = true
	# r2: the bar's clock says this place's hours, not the mall's
	_top.close_note = "Closes 3 PM"
	_top.back_pressed.connect(_on_back)
	add_child(_top)
	var p: Dictionary = Router.params if Router.current_key == "venue_society" else {}
	opts = p
	var arrive := GameState.minute + (0 if bool(p.get("no_travel", false)) else HS.TRAVEL)
	var why := HS.enter_reason(arrive)
	if why != "":
		_refresh()
		_closed(why)
		return
	if not bool(p.get("no_travel", false)):
		GameState.advance_time(HS.TRAVEL)
	if GameState.minute < HS.OPEN:
		# early: you wait on the step till ten
		GameState.advance_time(HS.OPEN - GameState.minute)
	HS.data()["visits"] = int(HS.data().visits) + 1
	_refresh()
	if not bool(p.get("skip_arrival", false)):
		_arrive.call_deferred()

# ---------------------------------------------------------------------------------------- the card
func _build_panel() -> void:
	_panel = PaperPanel.new()
	_panel.look = "card"
	_panel.padding = 20
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -24 - 604
	_panel.offset_right = -24
	_panel.offset_top = 92
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)
	var kick := Palette.label("THE HISTORICAL SOCIETY  ·  THE OLD NUMBER TWO SCHOOLHOUSE", Palette.font_ui_black, 16, Palette.ink(Palette.BRASS_DARK))
	v.add_child(kick)
	var hrow := HBoxContainer.new()
	var h := Palette.label("The reading room", Palette.font_title_bold, 30, Palette.INK)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(h)
	_clock_l = Palette.label("", Palette.font_hand, 22, Color("#6e3226"))
	_clock_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hrow.add_child(_clock_l)
	v.add_child(hrow)
	for k in ["research", "case", "archive", "support"]:
		var c := _card(k)
		_cards[k] = c
		v.add_child(c)
	_foot_l = RichTextLabel.new()
	_foot_l.bbcode_enabled = true
	_foot_l.fit_content = true
	_foot_l.scroll_active = false
	_foot_l.custom_minimum_size = Vector2(CARD.x, 0)
	_foot_l.add_theme_font_override("normal_font", Palette.font_hand)
	_foot_l.add_theme_font_size_override("normal_font_size", 20)
	_foot_l.add_theme_color_override("default_color", Color("#34527a"))
	_foot_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_foot_l)

## One of the room's four things to do: {title, cost, line, ok, icon}.
func _card_info(k: String) -> Dictionary:
	var left := HS.left_today()
	match k:
		"research":
			var m := HS.research_minutes()
			var n := 0
			for it in HS.candidates("research"):
				if HS.block_reason(it, "research") == "":
					n += 1
			var line := "%d %s with a where-from in your stock. A real one comes back worth more." % [n, "piece" if n == 1 else "pieces"]
			if HS.dez_in():
				line += " Dez is in: quicker on a Saturday."
			var ok := n > 0 and left >= m
			if n == 0:
				line = "Nothing in your stock with a where-from: a piece of town history, or a family's piece from an estate sale."
			elif left < m:
				line = "Not enough time before three: a sitting takes %s." % _dur(m)
			return {"title": "Research a piece", "cost": _dur(m), "line": line, "ok": ok, "icon": "search"}
		"case":
			var l := HS.on_loan()
			var line2 := ""
			if not l.is_empty():
				line2 = "In the case: the %s, home %s. Ask for it back, or give a piece for good." % [HS._name(l.inst), HS.day_text(int(l.back))]
			else:
				line2 = "Lend a piece for two weeks, or give one for good: the Nest's name, not money."
			var any := false
			for it in HS.candidates("lend"):
				if HS.block_reason(it, "give") == "":
					any = true
					break
			if not any and l.is_empty():
				line2 = "Nothing ready for the case yet: town history, or a piece you've had looked up."
			return {"title": "Lend or give to the case", "cost": _dur(HS.DESK_MIN), "line": line2, "ok": (any or not l.is_empty()) and left >= HS.DESK_MIN, "icon": "gift"}
		"archive":
			var fd := HS.file_due()
			var why := HS.archive_reason()
			var m2 := HS.file_minutes() if fd != "" else HS.LEADS_MIN
			var line3 := ""
			if why != "":
				line3 = why
			elif fd != "":
				line3 = "The boxes: \"%s\". Then Rosalind's Larkspur file, brought up to date." % str(HS.FILE_TITLES[fd])
			else:
				var n2 := HS.leads_waiting().size()
				line3 = "Rosalind's Larkspur file: a lead on where the next piece goes (%d waiting)." % n2
			if why == "" and left < m2:
				line3 = "Not enough time before three: that's %s." % _dur(m2)
			return {"title": "Read in the archive", "cost": _dur(m2), "line": line3, "ok": why == "" and left >= m2, "icon": "note"}
		"support":
			var bits: Array = []
			for kind in ["plaque", "neg"]:
				if HS.sponsored(kind):
					bits.append(("the plaque: paid" if kind == "plaque" else "the negatives: paid"))
				else:
					bits.append(("the plaque %s" if kind == "plaque" else "the glass negatives %s") % Palette.money_str(HS.sponsor_cost(kind)))
			bits.append("a member this year" if HS.member() else "a year's membership %s" % Palette.money_str(HS.MEMBER_COST))
			var ok4 := HS.file_read("works") and left >= HS.DESK_MIN and not (HS.sponsored("plaque") and HS.sponsored("neg") and HS.member())
			var line4 := "  ·  ".join(bits) + ". No money back."
			if not HS.file_read("works"):
				line4 = "Read the works' file in the archive first: then you'll know what it's for."
			return {"title": "Support the Society", "cost": _dur(HS.DESK_MIN), "line": line4, "ok": ok4, "icon": "coin"}
	return {}

func _card(k: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = CARD
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.draw.connect(func():
		var inf := _card_info(k)
		var ok := bool(inf.get("ok", false)) and not busy
		var r := Rect2(Vector2.ZERO, CARD)
		Palette.draw_round_rect(c, Rect2(r.position + Vector2(2, 4), r.size), 12, Color(Palette.INK, 0.18))
		Palette.draw_round_rect(c, r, 12, Palette.PAPER_LIGHT if ok else Palette.PAPER_DARK, Color(Palette.INK, 0.5), 2.0)
		c.draw_rect(Rect2(0, 8, 6, CARD.y - 16), Color("#a8503c") if ok else Color("#a8503c", 0.35))
		var ic := Vector2(40, CARD.y * 0.5)
		c.draw_circle(ic, 24, Color("#a8503c") if ok else Color("#a8503c", 0.4))
		PIcons.draw(c, str(inf.get("icon", "note")), ic, 26, Palette.PAPER_LIGHT)
		var x := 76.0
		c.draw_string(Palette.font_ui_black, Vector2(x, 30), str(inf.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, CARD.x - x - 110, 20, Palette.INK if ok else Palette.INK_SOFT)
		# the cost, as a clock chip on the right
		var cost := str(inf.get("cost", ""))
		var cw := Palette.font_ui_black.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 40
		var cr := Rect2(Vector2(CARD.x - cw - 12, 12), Vector2(cw, 26))
		Palette.draw_round_rect(c, cr, 13, Color("#2f6f73") if ok else Color("#8a7d6c"))
		PIcons.draw(c, "clock", cr.position + Vector2(15, 13), 16, Palette.PAPER_LIGHT)
		c.draw_string(Palette.font_ui_black, cr.position + Vector2(28, 19), cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
		var lines := _wrap(str(inf.get("line", "")), CARD.x - x - 16, 19)
		var y := 56.0
		for ln in lines:
			c.draw_string(Palette.font_hand, Vector2(x, y), str(ln), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#34527a") if ok else Palette.INK_SOFT)
			y += 21.0)
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			c.accept_event()
			if busy or VN.active:
				return
			var inf := _card_info(k)
			if not bool(inf.get("ok", false)):
				PSfx.play("click", 0.7, -8.0)
				Toast.show_toast(str(inf.get("line", "")), "info", "info", 3.0)
				return
			PSfx.play("click")
			_do(k))
	return c

static func _wrap(t: String, w: float, fs: int) -> Array:
	var out: Array = []
	var cur := ""
	for word in t.split(" "):
		var tryl := word if cur == "" else cur + " " + word
		if Palette.font_hand.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = tryl
	if cur != "":
		out.append(cur)
	return out.slice(0, 2)

static func _dur(m: int) -> String:
	if m < 60:
		return "%d min" % m
	if m % 60 == 0:
		return "%d h" % (m / 60)
	return "%d h %02d" % [m / 60, m % 60]

## The case sits centred in the floor between Hazel (to x 444) and the card (604 + 24 from the right).
func _place_case() -> void:
	if _case_view == null:
		return
	var gap := size.x - 628.0 - 444.0
	_case_view.position = Vector2(444.0 + maxf(0.0, (gap - CASE_SIZE.x) * 0.5), size.y - CASE_SIZE.y - 14.0)

func _draw_case() -> void:
	var c := _case_view
	var ink := Palette.INK
	var wood := Color("#6a4229")
	# the glass box on a plinth, on four legs
	var box := Rect2(6, 26, CASE_SIZE.x - 12, 96)
	c.draw_rect(Rect2(box.position + Vector2(6, 8), box.size + Vector2(0, 48)), Color(0, 0, 0, 0.18))
	for lx in [box.position.x + 10.0, box.end.x - 18.0]:
		c.draw_rect(Rect2(lx, box.end.y + 16, 8, CASE_SIZE.y - box.end.y - 18), wood)
		c.draw_rect(Rect2(lx, box.end.y + 16, 8, CASE_SIZE.y - box.end.y - 18), ink, false, 1.5)
	c.draw_rect(Rect2(box.position.x + 14, CASE_SIZE.y - 26, box.size.x - 28, 5), wood.darkened(0.2))
	c.draw_rect(Rect2(box.position.x - 4, box.end.y, box.size.x + 8, 18), wood)
	c.draw_rect(Rect2(box.position.x - 4, box.end.y, box.size.x + 8, 18), ink, false, 2.0)
	c.draw_rect(box, Color("#3f2a3a"))
	c.draw_rect(Rect2(box.position + Vector2(4, box.size.y - 18), Vector2(box.size.x - 8, 14)), Color("#5a3a4e"))
	var l := HS.on_loan()
	if not l.is_empty():
		var id := str((l.inst as Dictionary).get("id", ""))
		var tex: Texture2D = ItemDB.thumb(id, 128) if ItemDB.has_method("thumb") else ItemDB.art(id)
		if tex:
			c.draw_texture_rect(tex, Rect2(box.get_center() - Vector2(44, 48), Vector2(88, 88)), false)
		# the little tent card
		var cr := Rect2(box.end.x - 64, box.end.y - 30, 54, 22)
		c.draw_rect(cr, Color("#fbf5e8"))
		c.draw_rect(cr, Color(ink, 0.5), false, 1.0)
		c.draw_string(Palette.font_hand, cr.position + Vector2(4, 16), "the Nest", HORIZONTAL_ALIGNMENT_LEFT, cr.size.x - 6, 13, ink)
	else:
		c.draw_string(Palette.font_hand, Vector2(box.position.x, box.get_center().y + 6), "empty", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 20, Color("#f4ead7", 0.6))
	# glass: a pale wash and two highlights, a brass frame
	c.draw_rect(box, Color("#eaf4f2", 0.16))
	c.draw_line(box.position + Vector2(18, 8), box.position + Vector2(52, box.size.y - 8), Color(1, 1, 1, 0.35), 4.0)
	c.draw_line(box.position + Vector2(64, 8), box.position + Vector2(80, 44), Color(1, 1, 1, 0.25), 2.5)
	c.draw_rect(box, Color("#c9a24a"), false, 3.0)
	c.draw_rect(box, ink, false, 1.2)
	# a label under it
	var t := "In the case: the %s" % HS._name(l.inst) if not l.is_empty() else "The Society's case"
	var fs := 18
	while fs > 13 and Palette.font_hand.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > CASE_SIZE.x:
		fs -= 1
	var lw := Palette.font_hand.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 16
	Palette.draw_round_rect(c, Rect2((CASE_SIZE.x - lw) * 0.5, 0, lw, 22), 8, Color("#fbf5e8", 0.92), Color(ink, 0.4), 1.0)
	c.draw_string(Palette.font_hand, Vector2(0, 17), t, HORIZONTAL_ALIGNMENT_CENTER, CASE_SIZE.x, fs, Color("#34527a"))

func _refresh() -> void:
	_place_case()
	if _case_view:
		_case_view.queue_redraw()
	var left := HS.left_today()
	_clock_l.text = ("Closes at 3  ·  %s left" % _dur(left)) if left > 0 else "Closing up"
	for k in _cards:
		(_cards[k] as Control).queue_redraw()
	var bits: Array = []
	if _last != "":
		bits.append(_last)
	var rl := HS.record_line()
	if rl != "":
		bits.append(rl)
	var pts := HS.points()
	bits.append("The Nest's name: +%d from the Society (of %d)" % [pts, HS.SOCIETY_MAX] if pts > 0 else "Lend to the case, give or sponsor: it all counts toward the Nest's name.")
	_foot_l.text = "\n".join(bits)
	if _top:
		_top.refresh()

# ---------------------------------------------------------------------------------------- talk
func _say(lines: Array, who := "hazel", expr := "smile") -> void:
	_hazel.visible = false
	VN.begin()
	VN.show_char(who, expr, "center")
	for l in lines:
		if l is Array:
			await VN.say(str(l[0]), str(l[1]), str(l[2]) if (l as Array).size() > 2 else "")
		else:
			await VN.say(who, str(l), expr)
	await VN.finish()
	_hazel.visible = true

func _play(label: String) -> void:
	_hazel.visible = false
	await VN.play(HS.SCRIPT, label)
	_hazel.visible = true

const HELLO := [
	"Gloves are by the door. The kettle's a lie: we don't have one. There's a flask.",
	"Back again. The boxes have missed you. I have not, particularly. Sit down.",
	"Mind the third floorboard. It's original, and it wants you to know it.",
	"You've the look of someone with a where-from in the van.",
	"Good. I was about to start on the obituaries alone, and that's no way to spend a morning.",
]

func _arrive() -> void:
	busy = true
	_refresh()
	await get_tree().create_timer(0.35).timeout
	var d := HS.data()
	var held := GameState.begin_scene()
	if not bool(d.get("toured", false)):
		d["toured"] = true
		await _play("first")
	elif GameState.minute <= HS.OPEN + 5 and int(GameState.flags.get("hs_step_day", -1)) != GameState.day and opts.get("no_travel", false) == false and int(d.visits) > 1:
		GameState.flags["hs_step_day"] = GameState.day
		await _say(["Ten o'clock. You were on the step. I saw you through the window and made you wait till ten anyway. Rules.", HELLO[GameState.day % HELLO.size()]])
	else:
		await _say([HELLO[GameState.day % HELLO.size()]])
	# Saturdays: Dez Achebe volunteers (said once)
	if HS.dez_in() and not bool(d.get("dez_met", false)):
		d["dez_met"] = true
		var c = GameState.customers.get("dez", {})
		GameState.flags["hs_dez_known"] = 1 if (typeof(c) == TYPE_DICTIONARY and int(c.get("purchases", 0)) > 0) else 0
		await _play("dez")
	GameState.end_scene(held)
	busy = false
	_refresh()

func _closed(why: String) -> void:
	busy = true
	# Hazel at the door: no room's card behind her
	_panel.visible = false
	await get_tree().create_timer(0.4).timeout
	var t := ""
	match why:
		"day":
			t = "We're shut today, I'm afraid: Tuesdays, Thursdays and Saturdays, ten till three. Come %s." % Palette.weekday(HS.next_open())
		"late":
			t = "It's gone three. I'm a private citizen after three, and this private citizen is going home for her tea. %s, ten o'clock." % Palette.weekday(HS.next_open(GameState.day + 1))
		"night":
			t = "It's dark, and the schoolhouse has no lights worth the name. Another day."
		_:
			t = "The door's locked. There's a card in the window: ring Hazel Kowalczyk."
	await _say([t], "hazel", "neutral")
	busy = false
	Router.goto("hub")

func _on_back() -> void:
	if busy or VN.active:
		return
	Router.goto("hub")

# ---------------------------------------------------------------------------------------- doing things
func _do(k: String) -> void:
	busy = true
	_refresh()
	match k:
		"research":
			await _research()
		"case":
			await _case()
		"archive":
			await _archive()
		"support":
			await _support()
	busy = false
	_refresh()
	await _three_check()

func _research() -> void:
	var r: Dictionary = await SocietyPick.pick("research")
	if r.is_empty():
		return
	var it := GameState.get_item(str(r.uid))
	if it.is_empty():
		return
	var nm := HS._name(it)
	var res := HS.research(it)
	if not bool(res.ok):
		Toast.show_toast(str(res.why), "info", "info", 3.0)
		return
	var lines: Array = []
	if HS.dez_in():
		lines.append(["hazel", "Desmond, the %s. Small ads and the donor files; I'll take the directories." % nm, "thinking"])
	else:
		lines.append(["hazel", "The %s. Leave it with me and pass me that box. No, the other one." % nm, "thinking"])
	lines.append(["", "%s pass over the long table: index cards, a street directory, the Gazette's bound back numbers, the slow scratch of Hazel's pencil." % {60: "An hour", 90: "An hour and a half"}.get(HS.research_minutes(), "Two hours"), ""])
	if bool(res.copy):
		lines.append(["", str(res.note), ""])
		lines.append(["hazel", "I'm sorry. Better you hear it from me than from a customer with a magnifying glass.", "neutral"])
	else:
		# (the archive's note is the card's text: read as narration, not in Hazel's mouth)
		lines.append(["", str(res.note), ""])
		if int(res.get("retag", 0)) > 0:
			lines.append(["hazel", "With its papers, it's worth about %s. I've written you a new tag: %s, and where it's from underneath." % [Palette.money_str(int(res.after)), Palette.money_str(int(res.retag))], "smile"])
		else:
			lines.append(["hazel", "With its papers, it's worth about %s. Write that on the tag, and write where it's from underneath." % Palette.money_str(int(res.after)), "smile"])
	await _say(lines)
	# r2: the result stays on the card's foot (a toast here sat over the next thing you opened)
	if bool(res.copy):
		_last = "Just now: the %s is a later copy (marked a known copy)." % nm
	else:
		_last = "Just now: the %s documented, worth about %s (+%s)%s." % [nm, Palette.money_str(int(res.after)), Palette.money_str(int(res.after) - int(res.before)),
			(", re-tagged %s" % Palette.money_str(int(res.retag))) if int(res.get("retag", 0)) > 0 else ""]

func _case() -> void:
	# r2: with a piece in the case, you can ask for it back (or give another piece for good)
	var ln := HS.on_loan()
	if not ln.is_empty():
		var lnm := HS._name(ln.inst)
		_hazel.visible = false
		VN.begin()
		VN.show_char("hazel", "neutral", "center")
		var i: int = await VN.ask("The %s is in the case till %s. Home early, the Nest keeps its points; the loan's reputation stays here." % [lnm, HS.day_text(int(ln.back))],
			["Ask for it back (30 min)", "Give a piece for good", "Not now"], "hazel")
		await VN.finish()
		_hazel.visible = true
		if i == 0:
			var back := HS.recall()
			if not back.is_empty():
				await _say([["hazel", "Founders' Day, or a buyer with a gleam in their eye? Don't tell me. I'll fetch the key.", "smile"],
					["hazel", "There. It's been somewhere. The card stays in my drawer for next time.", "smile"]])
				_last = "Just now: the %s is back from the case." % lnm
			return
		if i != 1:
			return
	var r: Dictionary = await SocietyPick.pick("case")
	if r.is_empty():
		return
	var it := GameState.get_item(str(r.uid))
	if it.is_empty():
		return
	var nm := HS._name(it)
	var res: Dictionary = HS.give(it) if bool(r.get("give", false)) else HS.lend(it)
	if bool(res.get("copy", false)):
		# r2: Hazel checks every piece at the desk: a copy is found out and goes home with you
		await _say([["hazel", "The %s. Let me just..." % nm, "thinking"],
			["", str(res.note), ""],
			["hazel", "I can't put it in the case. Not with a card that says what it isn't. I'm sorry.", "neutral"]])
		_last = "Just now: Hazel found the %s out at the desk: a later copy." % nm
		return
	if not bool(res.ok):
		Toast.show_toast(str(res.why), "info", "info", 3.0)
		return
	if bool(r.get("give", false)):
		await _say([["hazel", "The %s. For good?" % nm, "surprised"],
			["hazel", "Then it goes in the accession register, in ink, with your name in the donor column. Nobody in this town will ever lose track of it again.", "smile"]])
		_last = "Just now: the %s given to the Society.%s%s" % [nm, ("  The Nest's name +%d." % int(res.pts)) if int(res.pts) > 0 else "",
			("  Reputation +%d." % int(res.rep)) if int(res.get("rep", 0)) > 0 else ""]
	else:
		await _say([["hazel", "The %s, in the case by the window, with a card: lent by the Magpie's Nest." % nm, "smile"],
			["hazel", "The town walks up the hill for less, and then down it to see what else you've got. You'll have it back %s." % HS.day_text(int(res.back)), "smile"]])
		_last = "Just now: the %s lent to the case.%s" % [nm, ("  The Nest's name +%d." % int(res.pts)) if int(res.pts) > 0 else ""]

func _archive() -> void:
	var fd := HS.file_due()
	if fd != "":
		HS.prep_file(fd)
		await _play("file_" + fd)
		HS.read_file(fd)
	else:
		await _say([["", "Rosalind's Larkspur file: a fat buff folder tied with tape, sixty years of the Gazette's small ads. Hazel reads you the newest cuttings.", ""]])
		GameState.advance_time(HS.LEADS_MIN)
	var got := HS.leads()
	if not got.is_empty():
		var names: Array = []
		for id in got:
			names.append(str(LK.SHORT.get(str(id), "piece")).to_lower())
		_last = "Just now: %sRosalind's Larkspur file says where the %s %s next (in your notebook)." % [("\"%s\", then " % str(HS.FILE_TITLES[fd])) if fd != "" else "", _and(names), "goes" if names.size() == 1 else "go"]
	elif fd != "":
		_last = "Just now: read \"%s\" in the archive." % str(HS.FILE_TITLES[fd])

static func _and(a: Array) -> String:
	if a.size() <= 1:
		return "".join(a)
	return ", ".join(a.slice(0, a.size() - 1)) + " and " + str(a[-1])

func _support() -> void:
	var opts_l: Array = []
	var kinds: Array = []
	for kind in ["plaque", "neg", "member"]:
		if HS.sponsored(kind):
			continue
		var why := HS.sponsor_reason(kind)
		var t := ""
		match kind:
			"plaque":
				t = "A plaque at the works by the falls · %s · the Nest's name +%d" % [Palette.money_str(HS.PLAQUE_COST), HS.PLAQUE_PTS]
			"neg":
				t = "Save the Gazette's glass negatives · %s · the Nest's name +%d" % [Palette.money_str(HS.NEG_COST), HS.NEG_PTS]
			_:
				t = "Join for the year · %s · sittings half an hour shorter" % Palette.money_str(HS.MEMBER_COST)
		if why != "":
			t += " (%s)" % why.trim_suffix(".")
		opts_l.append(t)
		kinds.append(kind)
	opts_l.append("Not today")
	_hazel.visible = false
	VN.begin()
	VN.show_char("hazel", "thinking", "center")
	# r2: the purchase fund (Vivian's "the Historical Society would have paid you very nicely" for Agnes's
	# sketchbook, rw9_vivian.vn) buys the town's own papers and nothing else
	var i: int = await VN.ask("We've a purchase fund for the town's own papers, and we may spend it on nothing else. Everything else runs on jumble sales and stubbornness.", opts_l, "hazel")
	await VN.finish()
	_hazel.visible = true
	if i < 0 or i >= kinds.size():
		return
	var kind := str(kinds[i])
	if HS.sponsor_reason(kind) != "":
		Toast.show_toast(HS.sponsor_reason(kind), "info", "coin", 3.0)
		return
	var body := ""
	match kind:
		"plaque":
			body = "A bronze plaque on the old wall by the falls where the works stood. [b]%s[/b], no money back: the Nest's name +%d and reputation +%d." % [Palette.money_str(HS.PLAQUE_COST), HS.PLAQUE_PTS, HS.REP_SPONSOR]
		"neg":
			body = "A conservator for the Gazette's 1920s glass-plate negatives, before the mould takes them. [b]%s[/b], no money back: the Nest's name +%d and reputation +%d, and what's on them in a week or so." % [Palette.money_str(HS.NEG_COST), HS.NEG_PTS, HS.REP_SPONSOR]
		_:
			body = "A year's membership, [b]%s[/b], to day %d: your research and archive sittings are half an hour shorter (members take the index cards home overnight). Renew it each year." % [Palette.money_str(HS.MEMBER_COST), HS.year_of() * 84]
	var ok: bool = await ConfirmDialog.ask("Support the Society?", body, "Pay it", "Not today", "plum")
	if not ok or not HS.sponsor(kind):
		return
	match kind:
		"plaque":
			await _say([["hazel", "Bronze. The foundry in the county seat does them. Three weeks, they say, which means four.", "smile"],
				["hazel", "It'll read: \"%s\"" % HS.plaque_words(), "thinking"],
				["hazel", "And on the back, where nobody looks, who paid for it. I'll know. That's enough for most people.", "smile"]])
			_last = "Just now: the plaque at the works is ordered, up in about three weeks. The Nest's name +%d." % HS.PLAQUE_PTS
		"neg":
			await _say([["hazel", "Three hundred glass plates, nineteen-twenties, the Gazette's own. Half of them are growing a fur coat.", "worried"],
				["hazel", "There's a woman in the city who cleans them one at a time with a brush finer than an eyelash. A week, she says. I'll ring you. Well. I'll leave it in the boxes for you.", "smile"]])
			_last = "Just now: the glass negatives go to the conservator, a week or so. The Nest's name +%d." % HS.NEG_PTS
		_:
			await _say([["hazel", "A member. You get a card, a vote at the meeting nobody comes to, and the index cards overnight. Don't spill anything on them.", "smile"]])
			_last = "Just now: a member of the Society till day %d. Sittings half an hour shorter." % (HS.year_of() * 84)

## Three o'clock: Hazel locks up and you head home.
func _three_check() -> void:
	if HS.left_today() >= HS.DESK_MIN and GameState.minutes_left_today() > 0:
		return
	busy = true
	await _say(["That's three. I'm locking up. Take your coat; the schoolhouse gets cold the minute I leave it."], "hazel", "smile")
	busy = false
	Router.goto("hub")
