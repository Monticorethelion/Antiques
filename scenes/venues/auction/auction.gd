extends Control
## STORAGE AUCTION (P5) — Router key "venue_auction".
## Gus Pellerin runs the day's sale: 3-4 units on his run sheet. For each unit: a timed flashlight PEEK from
## the doorway, then live BIDDING against the rope-line rivals (Vivian Thorne + regulars, each with a style,
## a budget and tells), then — if you win — the UNCOVER phase on the unit floor and loading the truck.
## Ends with a haul summary and back to the hub.
## Router params (optional): {"no_travel": true} skips the 60-minute drive (e.g. when the hub already charged it).
## Dev hooks for shot scripts: bid_speed, peek_seconds, current_view, units, results.

const VenueGate := preload("res://scenes/hub/venue_gate.gd")
const AData := preload("res://scenes/venues/auction/auction_data.gd")
const PeekView := preload("res://scenes/venues/auction/peek_view.gd")
const BidView := preload("res://scenes/venues/auction/bid_view.gd")
const UncoverView := preload("res://scenes/venues/auction/uncover_view.gd")
const HaulSummary := preload("res://scenes/venues/auction/haul_summary.gd")
const FR := preload("res://autoload/friendship.gd")
const FV := preload("res://autoload/favours.gd")
const FavourUI := preload("res://scenes/hub/favour_ui.gd")
## rw13: an hour on the tailgate with Gus (here, or Thursday at the Nest): at his next sale he holds each
## door up this much longer.
const GUS_TIP_SECS := 2.0

const TRAVEL_MIN := 60

var day_data: Dictionary = {}
var units: Array = []
var rivals: Array = []
var rival_state: Dictionary = {}
var results: Array = []            # per unit: {status, winner, price, note}
var cur := 0
var bid_speed := 0.7          # tracker #17: was 1.0; Gus now calls and rivals bid ~30% slower
var peek_seconds := 7.0       # tracker #17: was 4.5 seconds of flashlight per unit
var current_view: Control
var haul_items: Array = []
var haul_values: Dictionary = {}
var haul_paid := 0
var notes: Array = []
var start_abs := 0
var _bg: TextureRect
var _stage: Control
var _top: TopBar
var _sheet: Control
var _leaving := false

signal phase_changed(phase: String)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg = TextureRect.new()
	_bg.texture = load("res://art/backgrounds/storage_facility.svg")
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_top = TopBar.new()
	_top.title = ""
	_top.show_back = true
	_top.back_pressed.connect(_on_back)
	add_child(_top)
	if GameState.has_perk("keen_eye"):
		peek_seconds += 1.0
	if GameState.has_perk("early_bird"):
		peek_seconds += 1.0
	VenueGate.note_trip("auction")
	day_data = AData.make_day(GameState.day)
	units = day_data.units
	rivals = day_data.rivals
	for id in rivals:
		rival_state[id] = {"budget_left": int(AData.RIVALS[id].budget)}
	for u in units:
		results.append({"status": "pending", "winner": "", "price": 0, "note": ""})
	_pick_up_sale()
	start_abs = GameState.abs_minute()
	# closed (not an auction day / night / today's sheet is done) or the story's Unit 31C takes over
	if await VenueGate.gate(self, "auction"):
		return
	if not Router.params.get("no_travel", false):
		GameState.advance_time(TRAVEL_MIN)
		_top.refresh()
	_intro()

## The sale so far is kept in the save: back the same day (the app was closed in the middle of it), the units
## already called stay gone and it goes on with the next one.
func _pick_up_sale() -> void:
	var s = GameState.flags.get("p5_auction_sale", null)
	if not s is Dictionary or int(s.get("day", -1)) != GameState.day:
		s = {"day": GameState.day, "results": results, "rivals": rival_state}
		GameState.flags["p5_auction_sale"] = s
	results = s.results
	rival_state = s.rivals
	while cur < results.size() and str(results[cur].status) != "pending":
		cur += 1

# ------------------------------------------------------------------------------------------- flow
func _intro() -> void:
	await get_tree().create_timer(0.5).timeout
	VN.begin()
	var n := units.size()
	if not GameState.flag("p5_met_gus"):
		GameState.set_flag("p5_met_gus")
		VN.show_char("gus", "smile", "right")
		await VN.say("gus", "Well, look who it is! Rosalind's kin, in the flesh. Augustin Pellerin. Call me Gus; everybody does, mostly to my face.", "laugh")
		await VN.say("gus", "Rules are simple. Door goes up, you get a look from the doorway. No stepping in, no touching. Then we bid, cash only, and the winner clears it out today.", "smile")
		if rivals.has("vivian"):
			VN.show_char("vivian", "smile", "left")
			await VN.say("vivian", "And do try not to bid on the first box of Christmas lights you see. Rosalind always said patience was the whole trick.", "smile")
		var c: int = await VN.ask("Gus looks at you over his clipboard.", ["Any tips, Gus?", "I was born ready."], "")
		if c == 0:
			await VN.say("gus", "Sure. Watch the folks, not the stuff. Everybody on that rope has a tell, and some of 'em lie with it.", "thinking")
			GameState.add_rel("gus", 1, "asked Gus for tips")
		else:
			await VN.say("gus", "Ha! That's what they all say. Then they buy forty pounds of National Geographic.", "laugh")
	else:
		VN.show_char("gus", "smile", "right")
		await VN.say("gus", "Mornin', folks! %d units on the sheet today, and every one of 'em is somebody's secret. Let's make some money!" % n, "laugh")
		if rivals.has("vivian") and randf() < 0.7:
			VN.show_char("vivian", "neutral", "left")
			var lines := ["Back again? How brave.", "I'd wish you luck, but I'd rather you didn't have any.", "Do try to keep up today."]
			await VN.say("vivian", lines[GameState.day % lines.size()], "smile")
	# rw17: Gus's favour: a word before the sale (which unit's doorway sells it short, or that none does)
	await FavourUI.gus_tip(units)
	# rw8: Gus passes on word from collectors and the Panama hat; once a week, Vivian's table (opt-in)
	await GameState.lark().chains().venue_offers("auction", self)
	await VN.finish()
	_show_sheet()

func _closed_today() -> void:
	await get_tree().create_timer(0.4).timeout
	VN.begin()
	VN.show_char("gus", "smile", "right")
	await VN.say("gus", "That's the whole sheet for today, friend. Come back next sale day. I'll save you a spot on the rope.", "smile")
	await VN.finish()
	Router.goto("hub")

func _swap(v: Control) -> void:
	if current_view and is_instance_valid(current_view):
		current_view.queue_free()
	current_view = v
	if v:
		_stage.add_child(v)

func _show_sheet() -> void:
	if GameState.minutes_left_today() <= 0 or cur >= units.size():
		_wrap_up()
		return
	_top.visible = true
	_top.show_back = true
	_top.refresh()
	var s := _build_sheet()
	_swap(s)
	phase_changed.emit("sheet")

func peek_current() -> void:
	if _leaving:
		return
	var u: Dictionary = units[cur]
	_top.visible = false
	var pv = PeekView.new()
	var extra := 0.0
	if FR.perk_today("gus") or FR.perk_next("gus"):
		FR.perk_use("gus")
		extra = GUS_TIP_SECS
	pv.setup(u, peek_seconds + extra)
	_swap(pv)
	phase_changed.emit("peek")
	var spotted: Array = await pv.finished
	if not is_instance_valid(self):
		return
	_bid_current(spotted)

func _bid_current(spotted: Array) -> void:
	var u: Dictionary = units[cur]
	_top.visible = true
	_top.show_back = false
	var bv = BidView.new()
	bv.speed = bid_speed
	bv.setup(u, rivals, rival_state, make_hint(u, spotted))
	_swap(bv)
	phase_changed.emit("bid")
	var res: Dictionary = await bv.finished
	GameState.advance_time(15)
	_top.refresh()
	var w := str(res.winner)
	var price := int(res.price)
	if w == "you":
		GameState.hold_saves = true   # till what's inside is in the truck
		GameState.spend(price, "Storage unit %s" % u.label)
		haul_paid += price
		results[cur] = {"status": "won", "winner": "you", "price": price, "note": ""}
		_uncover_current(price)
		return
	if w == "":
		results[cur] = {"status": "nosale", "winner": "", "price": 0, "note": "No takers."}
	else:
		rival_state[w].budget_left = maxi(0, int(rival_state[w].budget_left) - price)
		var tv := int(u.true_value)
		var verdict := ""
		if tv > price * 1.6:
			verdict = "Gus reckons that one was worth ~%s. Ouch." % Palette.money_str(AData.nice(tv))
		elif tv < price * 0.8:
			verdict = "Gus winces: \"Worth maybe %s. Somebody overpaid.\"" % Palette.money_str(AData.nice(tv))
		else:
			verdict = "Gus: \"About fair, ~%s inside.\"" % Palette.money_str(AData.nice(tv))
		results[cur] = {"status": "lost", "winner": w, "price": price, "note": verdict}
		notes.append("%s took unit %s for %s. %s" % [AData.RIVALS[w].short, u.label, Palette.money_str(price), verdict])
	cur += 1
	_show_sheet()

func _uncover_current(price: int) -> void:
	var u: Dictionary = units[cur]
	_top.show_back = false
	var uv = UncoverView.new()
	uv.setup(u, price, rivals.has("vivian"))
	_swap(uv)
	phase_changed.emit("uncover")
	var r: Dictionary = await uv.finished
	var cost := int(r.cost)
	if cost > 0:
		cost = mini(cost, GameState.money)
		if cost > 0:
			GameState.spend(cost, "Hauling, unit %s" % u.label)
			haul_paid += cost
	_add_items(r.kept, price, r.gut)
	GameState.advance_time(int(r.minutes))
	GameState.hold_saves = false
	GameState.autosave("auction haul")
	_top.refresh()
	var dumped: Array = r.dumped
	var kept: Array = r.kept
	var note := "Unit %s: %d keeper%s" % [u.label, kept.size(), "" if kept.size() == 1 else "s"]
	if not dumped.is_empty():
		note += ", %d to the dump" % dumped.size()
	notes.append(note + ".")
	results[cur].note = note
	Toast.show_toast("%d item%s loaded into the truck." % [kept.size(), "" if kept.size() == 1 else "s"], "good", "bag")
	cur += 1
	_show_sheet()

func _add_items(kept: Array, price: int, gut: Dictionary) -> void:
	var tot := 0
	for it in kept:
		tot += maxi(1, int(gut.get(str(it.uid), 1)))
	var left := price
	for i in kept.size():
		var it: Dictionary = kept[i]
		var share := price * maxi(1, int(gut.get(str(it.uid), 1))) / maxi(1, tot)
		if i == kept.size() - 1:
			share = left
		left -= share
		it["paid"] = maxi(0, share)
		it["source"] = "auction"
		GameState.add_item(it)
		haul_items.append(it)
		haul_values[str(it.uid)] = int(gut.get(str(it.uid), ItemDB.market_value(it)))

## The hint card: unit facts + flashlight notes + a gut range that is only as good as what you saw.
## spotted: container indices (unit.objects[].ci) the beam rested on.
func make_hint(u: Dictionary, spotted: Array) -> Dictionary:
	var lo := 0.0
	var hi := 0.0
	var nts: Array = []
	var unseen := 0
	for o in u.objects:
		var its: Array = o.get("items", [])
		var seen := spotted.has(int(o.ci))
		if seen:
			nts.append(AData.peek_note(o, u.items))
		else:
			unseen += 1
		for i in its:
			var g := float(AData.gut_value(u.items[int(i)]))
			if seen:
				# you saw the container, not what's in it: a label or a shape narrows it a little
				var sharp := 0.15 if GameState.has_perk("keen_eye") else 0.0
				# rw13: coffee with Vivian today: she reads the room for you
				if FR.perk_today("vivian"):
					sharp += 0.1
				lo += g * (0.4 + sharp) + 2.0
				hi += g * (1.7 - sharp) + 10.0
			else:
				lo += minf(g, 6.0)
				hi += 26.0 + g * 0.3
	return {"notes": nts, "total": u.objects.size(), "gut_lo": AData.nice(lo), "gut_hi": AData.nice(hi), "unseen": unseen}

func skip_current() -> void:
	results[cur] = {"status": "skipped", "winner": "", "price": 0, "note": "You sat this one out."}
	GameState.advance_time(10)
	cur += 1
	_show_sheet()

func _on_back() -> void:
	if _leaving or current_view == null:   # (Gus is about to speak)
		return
	if await ConfirmDialog.ask("Call it a day?", "Gus still has units on the sheet. You can't come back to this sale today.", "Head home", "Stay", "rose"):
		_wrap_up(false)

## finished: the sale really ran to its end (the last unit called, or the sun went down on it). Leaving early
## isn't the end of the sale: a chapter that waits for the end (CH "after") doesn't play then.
func _wrap_up(finished := true) -> void:
	if _leaving:
		return
	_leaving = true
	_top.show_back = false
	GameState.set_flag("p5_auction_done_day", GameState.day)
	_swap(null)
	await get_tree().create_timer(0.3).timeout
	VN.begin()
	VN.show_char("gus", "smile", "right")
	if GameState.minutes_left_today() <= 0:
		await VN.say("gus", "Sun's down, folks! That's a wrap. Drive safe and don't open anything on the highway.", "laugh")
	elif not results.any(func(r): return str(r.winner) == "you"):
		await VN.say("gus", "Nothing today? No shame in that. The best bid is sometimes the one you didn't make.", "smile")
	else:
		await VN.say("gus", "Pleasure doin' business! Mind your tailgate on the way out.", "laugh")
	# rw17: his word before the sale, remembered after it (his favour as a moment, not a number)
	var gl := FavourUI.gus_after(results)
	if gl.size() == 2:
		await VN.say("gus", str(gl[0]), str(gl[1]))
	await VN.finish()
	var mins := GameState.abs_minute() - start_abs
	# rw16: a friend's chapter that waits for the end of the sale (Gus's loading dock: Visits.play_after),
	# only when you stayed to the end (rw16 round 2: not when you head home early)
	if finished:
		await load("res://scenes/hub/visits.gd").play_after("venue_auction")
	await HaulSummary.present({"title": "Auction day haul", "subtitle": "Pellerin Storage Auctions · Day %d" % GameState.day,
		"items": haul_items, "values": haul_values, "paid": haul_paid, "notes": notes, "minutes": mins})
	Router.goto("hub")

# ------------------------------------------------------------------------------------------- run sheet
func _build_sheet() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := ColorRect.new()
	dim.color = Color(Palette.NIGHT, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	var desk := Control.new()   # the sheet and the note stay together, in the middle of any screen
	desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(desk)
	ScreenFit.centre(desk)
	var card := PaperPanel.new()
	card.look = "card"
	card.tape = true
	card.padding = 26
	card.seed = 21
	card.position = Vector2(150, 98)
	card.custom_minimum_size = Vector2(760, 600)
	card.size = card.custom_minimum_size
	card.rotation = -0.008
	desk.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3 if units.size() > 3 else 8)   # four lots still end above the edge
	card.add_child(v)
	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var tcol := VBoxContainer.new()
	tcol.add_theme_constant_override("separation", -2)
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(tcol)
	tcol.add_child(Palette.label("PELLERIN STORAGE AUCTIONS · %s" % Palette.weekday(GameState.day).to_upper(), Palette.font_ui_black, 16, Palette.ink(Palette.ROSE)))
	tcol.add_child(Palette.label("Gus's run sheet", Palette.font_title_bold, 36, Palette.INK))
	# who's on the rope today
	var rope := VBoxContainer.new()
	rope.add_theme_constant_override("separation", 4)
	hdr.add_child(rope)
	rope.add_child(Palette.label("ON THE ROPE TODAY", Palette.font_ui_black, 16, Palette.INK_SOFT))
	var faces := HBoxContainer.new()
	faces.add_theme_constant_override("separation", 6)
	rope.add_child(faces)
	for id in rivals:
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(52, 52)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var med := AData.face_medallion(str(id), 48)
		med.position = Vector2(2, 2)
		holder.add_child(med)
		holder.draw.connect(func(): holder.draw_arc(Vector2(26, 26), 25, 0, TAU, 32, Palette.INK, 2.5, true))
		var ring := Control.new()
		ring.size = Vector2(52, 52)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.draw.connect(func(): ring.draw_arc(Vector2(26, 26), 25, 0, TAU, 32, Palette.INK, 2.5, true))
		holder.add_child(ring)
		faces.add_child(holder)
	for i in units.size():
		v.add_child(_sheet_row(i))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	v.add_child(_truck_strip())
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	var u: Dictionary = units[cur]
	var home := BrassButton.make("Call it a day", "rose", 210, 72)
	home.icon_name = "home"
	home.pressed.connect(_on_back)
	row.add_child(home)
	var skip := BrassButton.make("Sit this one out", "paper", 230, 72)
	skip.pressed.connect(skip_current)
	row.add_child(skip)
	var go := BrassButton.make("Peek at %s" % u.label, "teal", 250, 72)
	go.icon_name = "eye"
	go.pressed.connect(peek_current)
	row.add_child(go)
	# side note: Rosalind-style pencil tip
	var note := PaperPanel.new()
	note.look = "note"
	note.pin = true
	note.padding = 18
	note.seed = 3
	note.position = Vector2(934, 170)
	note.custom_minimum_size = Vector2(300, 0)
	note.rotation = 0.03
	desk.add_child(note)
	var nl := Label.new()
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.custom_minimum_size = Vector2(262, 0)
	nl.add_theme_font_override("font", Palette.font_hand)
	nl.add_theme_font_size_override("font_size", 21)
	nl.add_theme_color_override("font_color", Color("#3a2c22"))
	nl.text = _tip()
	note.add_child(nl)
	return root

## "In the truck" strip on the run sheet: what you've won so far today and what it cost.
func _truck_strip() -> Control:
	var p := PaperPanel.new()
	p.look = "plain"
	p.padding = 10
	p.paper_color = Palette.PAPER_DARK
	p.shadow = 0.4
	p.seed = 9
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(40, 56)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func(): PIcons.draw(ic, "bag", Vector2(20, 28), 30, Palette.WOOD_DARK))
	h.add_child(ic)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -2)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(col)
	col.add_child(Palette.label("IN THE TRUCK", Palette.font_ui_black, 16, Palette.INK_SOFT))
	if haul_items.is_empty():
		col.add_child(Palette.label("Nothing yet. Cash in pocket: %s" % Palette.money_str(GameState.money), Palette.font_ui_bold, 17, Palette.INK))
		return p
	col.add_child(Palette.label("%d item%s · spent %s" % [haul_items.size(), "" if haul_items.size() == 1 else "s", Palette.money_str(haul_paid)], Palette.font_ui_bold, 17, Palette.INK))
	var sorted := haul_items.duplicate()
	sorted.sort_custom(func(a, b): return int(haul_values.get(str(a.uid), 0)) > int(haul_values.get(str(b.uid), 0)))
	for it in sorted.slice(0, 7):
		var a := ItemDB.make_art(it, 64)
		a.custom_minimum_size = Vector2(52, 52)
		h.add_child(a)
	return p

func _tip() -> String:
	var tips := [
		"Rule one: decide your number BEFORE Gus starts talking. Rule two: stick to it. - R.",
		"Hank never bluffs. Hank never has.\nThe flashy ones? Watch their hands, not their faces.",
		"Labels lie. \"KITCHEN\" box once held a mink stole. Glints don't lie.",
		"Big unit, big truck. Junk costs money to dump. Count the boxes, not just the treasure.",
	]
	if GameState.has_perk("auction_nerve"):
		tips.append("Nerves of steel now. I can read 'em like a menu.")
	# rw17: what Gus said before the sale, pencilled
	var e: Dictionary = FV.ent("gus") if FV.level("gus") > 0 else {}
	if int(e.get("tip_day", -1)) == GameState.day:
		var tp: Dictionary = e.get("tip", {})
		if int(tp.get("i", -1)) < 0:
			return "Gus says nothing's hiding today. Bid on the doorway, not a dollar past it."
		var lbs: Array = tp.get("labels", []) if typeof(tp.get("labels", [])) == TYPE_ARRAY else []
		if lbs.size() == 2:
			return "Gus's word: Unit %s or Unit %s, one of the two. Which one? That's your read. Decide your number first." % [str(lbs[0]), str(lbs[1])]
		return "Gus's nod: Unit %s.%s Still: decide your number first." % [str(tp.get("label", "")), (" Some good %s at the back." % str(tp.get("what", ""))) if str(tp.get("what", "")) != "" else ""]
	return str(tips[(GameState.day + cur) % tips.size()])

func _sheet_row(i: int) -> Control:
	var u: Dictionary = units[i]
	var res: Dictionary = results[i]
	var row := Control.new()
	row.custom_minimum_size = Vector2(700, 80)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var is_cur := i == cur
	row.draw.connect(func():
		var r := Rect2(0, 2, row.size.x, row.size.y - 4)
		if is_cur:
			Palette.draw_round_rect(row, r, 10, Color(Palette.GLOW, 0.35), Palette.BRASS, 2)
		else:
			row.draw_line(Vector2(0, r.end.y), Vector2(r.end.x, r.end.y), Color(Palette.INK, 0.12), 1.0)
		# little roll-up door icon
		var door_cols := [Color("#b3473a"), Color("#c99a2e"), Color("#2f6f73"), Color("#b3473a")]
		var dc: Color = door_cols[i % door_cols.size()]
		var d := Rect2(14, 12, 64, 56)
		row.draw_rect(d, dc)
		for k in 6:
			row.draw_line(Vector2(d.position.x, d.position.y + 8 + k * 8), Vector2(d.end.x, d.position.y + 8 + k * 8), Color(Palette.INK, 0.35), 1.5)
		row.draw_rect(d, Palette.INK, false, 2.5)
		row.draw_rect(Rect2(d.position.x - 4, d.position.y - 6, d.size.x + 8, 8), Color("#c9c2b4"))
		row.draw_rect(Rect2(d.position.x - 4, d.position.y - 6, d.size.x + 8, 8), Palette.INK, false, 2.0)
		row.draw_string(Palette.font_title_bold, Vector2(96, 38), "Unit %s" % u.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Palette.INK)
		# rw17: Gus's nod (his favour's tip): a plum tag by the unit he meant
		# (round 2: at his first level he narrows it to two doors: "ONE OF TWO" on both)
		var nods: Array = FV.gus_nods()
		if nods.has(i):
			var ntx := "GUS'S NOD" if nods.size() == 1 else "ONE OF TWO"
			var ux := 96.0 + Palette.font_title_bold.get_string_size("Unit %s" % u.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 14.0
			var nw := Palette.font_ui_black.get_string_size(ntx, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 24.0
			Palette.draw_round_rect(row, Rect2(ux, 14, nw, 28), 14, Color(Palette.PLUM, 0.9), Palette.INK, 1.5)
			row.draw_string(Palette.font_ui_black, Vector2(ux + 12, 34), ntx, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
		var sub := "%s  ·  rent unpaid since %s" % [u.size_label, u.paid_month]
		if str(res.status) == "lost":
			sub = str(res.note)
		row.draw_string(Palette.font_ui_bold, Vector2(96, 62), sub, HORIZONTAL_ALIGNMENT_LEFT, 440, ScreenFit.text_size(Palette.font_ui_bold, sub, 440, 16), Palette.INK_SOFT)
		var st := ""
		var col := Palette.INK_SOFT
		match str(res.status):
			"won":
				st = "YOURS · %s" % Palette.money_str(int(res.price))
				col = Palette.MONEY.darkened(0.1)
			"lost":
				st = "%s · %s" % [str(AData.RIVALS[res.winner].short).to_upper(), Palette.money_str(int(res.price))]
				col = Palette.DANGER
			"nosale":
				st = "NO SALE"
			"skipped":
				st = "SKIPPED"
			_:
				st = "UP NEXT" if is_cur else "LATER"
				col = Palette.TEAL if is_cur else Palette.INK_SOFT
		if str(res.status) in ["won", "lost", "nosale", "skipped"]:
			row.draw_set_transform(Vector2(row.size.x - 120, 40), -0.06, Vector2.ONE)
			var tw := Palette.font_ui_black.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			var sr := Rect2(-tw * 0.5 - 12, -18, tw + 24, 34)
			row.draw_rect(sr, Color(col, 0.9), false, 3.0)
			row.draw_string(Palette.font_ui_black, Vector2(-tw * 0.5, 7), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)
			row.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		else:
			var tw2 := Palette.font_ui_black.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			row.draw_string(Palette.font_ui_black, Vector2(row.size.x - 120 - tw2 * 0.5, 46), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
		)
	return row
