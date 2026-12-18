extends "res://tools/shot_script_base.gd"
## Rework step 16: the rest of the cast's provenance chapters (Dot, Benny, June, Marisol, Gus, Vivian).
## At 1280 and 1560 wide, for each arc, every chapter through the real VN with shots of its opening, its
## close-up card (chapter 1; Marisol's in chapter 3), its choice and a line after the choice:
## - Gus chapter 1 and Marisol chapter 1 start as you arrive (the auction gate, the estate sale's door: the
##   friend chat's "enter"); Marisol's wedding (chapter 3) is the Saturday porch evening; Gus chapter 3 after the sale (Visits.play_after, the auction's wrap-up hook)
## - the rest the way the season plays them (in place, a day visit, an evening)
## - after each arc: the People page (the Story section, the About line) and the keepsake at the workshop
## - a few ending lines (the partial-state and told lines) for Dot and Vivian
## Run one width at a time: RW16_W=1280 / RW16_W=1560 tools/shot.sh tests/shots/rw16_chapters.gd shots/rw16_<w>.
## Weekly market cards are marked seen. VN choices via VN._choice._on_pick (alternating per arc).

const FR := preload("res://autoload/friendship.gd")
const CH := preload("res://autoload/chapters.gd")
const MT := preload("res://scenes/hub/market_trends.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const Visits := preload("res://scenes/hub/visits.gd")

var W := 1280
var _n := 0

func _setup(npc: String, d: int, hh: int) -> void:
	tree.root.size = Vector2i(W, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.day = d
	GameState.minute = hh * 60
	GameState.money = 3000
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.pending_events = []
	GameState.set_flag("dot_offer_seen", true)
	GameState.set_flag("ws_intro_done", true)
	for b in SD.beats():
		GameState.set_flag("beat_" + str(b.id), true)
	GameState.flags["p6_met_ike"] = true
	GameState.flags["p6_antique"] = {"met": true, "backroom": true, "week_told": 4, "topup_told": 24, "find_told": 4}
	GameState.flags["p5_met_marisol_estate"] = true
	GameState.flags["p5_met_gus"] = true
	GameState.flags["vivian_first"] = "polite"
	GameState.market = {"seed": 20261218}
	MT.mark_card_seen()
	MT.mark_rumour_seen()
	for f in FR.friends():
		GameState.relationships[str(f)] = 1
	GameState.relationships["vivian"] = 0 if npc == "vivian" else -2
	# only this arc's chapters: everyone else's are told
	for a in CH.friends():
		if str(a) != npc:
			for c in CH.chapters(str(a)):
				GameState.flags["ch_" + str(c.id)] = 1
	FR.reset_best()
	for f in FR.friends():
		var e := FR.entry(str(f))
		e["chat_day"] = -1
		e["visit_day"] = -1
		e["vis_seen"] = {"%s_d2" % f: 1, "%s_d3" % f: 1}
	GameState.friendship.erase("eve")
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false
		fc._queue.clear()
	Toast.clear_all(true)

func _dismiss_cards() -> void:
	for lbl in ["Good to know", "Got it", "Not now"]:
		if find_button(lbl):
			await press_button(lbl)
			await wait(0.4)

func _day_on(d: int, wds: Array) -> int:
	for k in 14:
		if wds.has(FR.WD[GameState.weekday_index(d + k)]):
			return d + k
	return d

var _lines := 0
var _last := ""
func _on_line(_sp, t) -> void:
	_lines += 1
	_last = str(t)

## rw16 round 2: waits for the line on screen to finish typing (a shot never catches "Lot Nu"), then a beat.
func _line_done() -> void:
	for k in 100:
		if not VN.active or VN._state != 1:
			break
		await wait(0.1)
	await wait(0.35)

## Steps the VN to its end: shots of the 2nd line, a close-up, the choice and the 5th line after the choice
## (and Marisol's parish hall, the first line with it behind).
func _drive(tag: String, pick: int) -> void:
	_lines = 0
	var after_choice := -1
	var shot_open := false
	var shot_after := false
	var shot_hall := false
	for i in 400:
		for c in tree.root.get_children():
			if c.get_script() and str(c.get_script().resource_path).ends_with("piece_reveal.gd") and not c.closing:
				await wait(1.3)
				await shot("rw16_%d_%s_reveal_%s" % [W, tag, str(c.kind)])
				c._can_close = true
				c._close()
				await wait(0.5)
		if not VN.active:
			if i > 5:
				return
			await wait(0.2)
			continue
		if VN._choice.visible:
			await wait(0.7)
			await shot("rw16_%d_%s_choice" % [W, tag])
			VN._choice._on_pick(mini(pick, VN._choice._cards.size() - 1))
			after_choice = _lines
			for k in 10:
				await wait(0.1)
				if not VN._choice.visible:
					break
			continue
		if not shot_open and _lines >= 2:
			shot_open = true
			await _line_done()
			await shot("rw16_%d_%s_open" % [W, tag])
		if not shot_hall and VN._bg.current.begins_with("parish_hall") and _lines >= 2:
			shot_hall = true
			await wait(0.7)
			await _line_done()
			await shot("rw16_%d_%s_hall" % [W, tag])
		if after_choice >= 0 and not shot_after and _lines >= after_choice + 5:
			shot_after = true
			await _line_done()
			await shot("rw16_%d_%s_after" % [W, tag])
		await advance_dialogue(1, 0.25)

## Plays a chapter by way ("here" in place, "day" a visit, "eve" an evening, "after" the sale's end) and
## drives it.
func _play(npc: String, way: String, key: String, tag: String, pick: int) -> void:
	var done := [false]
	var run1 := func():
		match way:
			"here":
				await Visits.play_here(npc, key, "chat")
			"day":
				await Visits.play_day(npc, key)
			"eve":
				await Visits.play_evening(npc)
			"after":
				await Visits.play_after(key)
		done[0] = true
	run1.call()
	await _drive(tag, pick)
	for i in 20:
		if done[0]:
			break
		await wait(0.2)
	await wait(0.8)
	await shot("rw16_%d_%s_toast" % [W, tag])
	Toast.clear_all(true)

## Arrives at a venue with the friend chat on: the venue's own arrival scene (if any) is skipped, then the
## "enter" chapter starts by itself once the venue settles (CH.prep's chap_spot marks it).
func _arrive(key: String, tag: String, pick: int, id: String) -> void:
	var fc = GameState.friend_chat()
	fc.enabled = true
	await goto(key, {"no_travel": true})
	for i in 160:
		if CH.is_done(id):
			break
		if VN.active and GameState.flags.has("chap_spot"):
			await _drive(tag, pick)
			continue
		if VN.active:
			if VN._choice.visible:
				VN._choice._on_pick(0)
				await wait(0.3)
			else:
				await advance_dialogue(1, 0.2)
			continue
		await _dismiss_cards()
		await wait(0.25)
	check(CH.is_done(id), "%s: the chapter played on arrival" % tag)
	await wait(1.0)
	await shot("rw16_%d_%s_toast" % [W, tag])
	fc.enabled = false
	Toast.clear_all(true)

## Moves on to the next of these weekdays (gap days on at least) at hh:00 with npc at tier t at least.
func _next(npc: String, gap: int, wds: Array, hh: int, t: int) -> void:
	GameState.day = _day_on(GameState.day + gap, wds)
	GameState.minute = hh * 60
	_tier(npc, t)
	var e := FR.entry(npc)
	e["visit_day"] = -1
	e["chat_day"] = -1
	GameState.friendship.erase("eve")
	check(CH.status(npc) == "ready", "%s: the next chapter is ready on day %d (%s)" % [npc, GameState.day, str(CH.unmet(npc, CH.current(npc)))])

func _tier(npc: String, t: int) -> void:
	for i in 30:
		if FR.tier(npc) >= t:
			return
		GameState.relationships[npc] = int(GameState.relationships.get(npc, 0)) + 1

func _after_arc(npc: String, keep: String) -> void:
	await goto("notebook", {"tab": "people", "person": npc})
	await wait(1.0)
	await shot("rw16_%d_%s_people_top" % [W, npc])
	scene().scroll_right(420.0)
	await wait(0.5)
	await shot("rw16_%d_%s_people_more" % [W, npc])
	var k := GameState._find_by_id(keep)
	check(not k.is_empty(), "%s: the keepsake %s" % [npc, keep])
	if k.is_empty():
		return
	await goto("workshop")
	await wait(1.2)
	await _dismiss_cards()
	scene().select(str(k.uid), false)
	await wait(0.8)
	await shot("rw16_%d_%s_keepsake" % [W, npc])

## Lets a venue's own arrival scene (Gus's "Mornin', folks!", an estate's line) play out first.
func _settle() -> void:
	await wait(1.0)
	for i in 120:
		if VN.active:
			if VN._choice.visible:
				VN._choice._on_pick(0)
				await wait(0.3)
			else:
				await advance_dialogue(1, 0.2)
			continue
		if i > 8:
			break
		await _dismiss_cards()
		await wait(0.25)
	Toast.clear_all(true)

func _bg_hub() -> void:
	await goto("hub", {"skip_flow": true})
	await wait(0.8)
	await _dismiss_cards()
	Toast.clear_all(true)

# ---------------------------------------------------------------------------------------------------
func _dot() -> void:
	await _setup("dot", 22, 14)
	_tier("dot", 2)
	GameState.day = _day_on(22, ["Tue"])
	await goto("booth")
	await _settle()
	await _play("dot", "here", "booth", "dot_c1", 0)
	_next("dot", 4, ["Fri"], 14, 2)
	await _play("dot", "here", "booth", "dot_c2", 0)
	_next("dot", 4, ["Thu"], 17, 3)
	await _bg_hub()
	await _play("dot", "eve", "", "dot_c3", 1)
	await _after_arc("dot", "dot_first_ticket")

func _benny() -> void:
	await _setup("benny", 22, 15)
	_tier("benny", 2)
	GameState.day = _day_on(22, ["Tue"])
	await goto("booth")
	await _settle()
	await _play("benny", "day", "booth", "benny_c1", 0)
	_next("benny", 4, ["Wed"], 10, 2)
	await goto("venue_online")
	await _settle()
	await _play("benny", "here", "venue_online", "benny_c2", 1)
	# chapter 3 waits for day 45 (rw16 round 2 pacing)
	GameState.day = maxi(GameState.day, 45)
	_next("benny", 0, ["Mon", "Fri"], 17, 3)
	await _bg_hub()
	await _play("benny", "eve", "", "benny_c3", 1)
	await _after_arc("benny", "okafor_tags")

func _june() -> void:
	await _setup("june", 22, 11)
	_tier("june", 2)
	GameState.day = _day_on(22, ["Mon"])
	await goto("venue_antique", {"no_travel": true})
	await _settle()
	await _play("june", "here", "venue_antique", "june_c1", 1)
	_next("june", 4, ["Wed", "Sat"], 17, 2)
	await _bg_hub()
	await _play("june", "eve", "", "june_c2", 0)
	_next("june", 4, ["Tue", "Wed"], 15, 3)
	await goto("venue_antique", {"no_travel": true})
	await _settle()
	await _play("june", "day", "venue_antique", "june_c3", 1)
	await _after_arc("june", "admiral_jumper")

func _gus() -> void:
	await _setup("gus", 22, 10)
	GameState.day = _day_on(22, ["Wed"])
	await _arrive("venue_auction", "gus_c1", 0, "gus_1")
	_next("gus", 4, ["Thu"], 14, 1)
	await goto("booth")
	await _settle()
	await _play("gus", "here", "booth", "gus_c2", 1)
	_next("gus", 4, ["Sat"], 16, 2)
	await goto("venue_auction", {"no_travel": true})
	await _settle()
	await _play("gus", "after", "venue_auction", "gus_c3", 0)
	await _after_arc("gus", "clipboards_record")

func _marisol() -> void:
	# after the Reyes sale (the brothers are in her story), from day 35
	await _setup("marisol", 35, 10)
	_tier("marisol", 1)
	GameState.day = _day_on(35, ["Fri"])
	await _arrive("venue_estate", "marisol_c1", 1, "marisol_1")
	_next("marisol", 4, ["Wed"], 17, 2)
	await _bg_hub()
	await _play("marisol", "eve", "", "marisol_c2", 1)
	_next("marisol", 4, ["Sat"], 17, 3)
	await _bg_hub()
	await _play("marisol", "eve", "", "marisol_c3", 1)
	await _after_arc("marisol", "reyes_jar")

func _vivian() -> void:
	await _setup("vivian", 40, 10)
	GameState.flags["sk_stage"] = 4
	# (her auction-table "enter" is the same hook as Gus's and Marisol's; the shot takes her Monday window)
	GameState.day = _day_on(40, ["Mon"])
	GameState.minute = 17 * 60
	await _bg_hub()
	await _play("vivian", "eve", "", "vivian_c1", 0)
	_next("vivian", 5, ["Mon"], 17, 0)
	await _bg_hub()
	await _play("vivian", "eve", "", "vivian_c2", 1)
	_next("vivian", 5, ["Mon"], 17, 2)
	await _bg_hub()
	await _play("vivian", "eve", "", "vivian_c3", 0)
	await _after_arc("vivian", "celia_sorrel_dish")

## rw16 round 2: the story-day guard on the People page (Dot's chapter 1 ready, but it's the Window Walk).
func _guard() -> void:
	await _setup("dot", 49, 11)
	_tier("dot", 2)
	check(CH.unmet("dot", CH.current("dot")) == ["story"], "the Window Walk: only the story-day guard holds Dot's chapter (%s)" % str(CH.unmet("dot", CH.current("dot"))))
	await goto("notebook", {"tab": "people", "person": "dot"})
	await wait(1.0)
	await shot("rw16_%d_guard_people" % W)

## The ending's lines for Dot (told, the hen on your shelf, June at pie) and Vivian (the Nest).
func _ending() -> void:
	await _setup("dot", 84, 17)
	for k in ["ch_dot_1", "ch_dot_2", "ch_dot_3", "dot_c2_june", "dot_c3_take", "ch_vivian_1", "ch_vivian_2", "ch_vivian_3", "vivian_c3_nest"]:
		GameState.flags[k] = 1
	GameState.flags["end_tier"] = 1
	GameState.flags["end_friend_dot"] = 3
	await _bg_hub()
	VN.line_shown.connect(_on_line)
	var run1 := func(): await VN.play("ending", "friends")
	run1.call()
	var got := {}
	for i in 300:
		if not VN.active and i > 5:
			break
		for k in ["facing the door", "comes to pie", "charges for a stall"]:
			if _last.find(k) >= 0 and not got.has(k):
				got[k] = true
				await _line_done()
				await shot("rw16_%d_ending_%s" % [W, k.replace(" ", "_")])
		if VN._choice.visible:
			VN._choice._on_pick(0)
		await advance_dialogue(1, 0.2)
	VN.line_shown.disconnect(_on_line)
	check(got.size() == 3, "the ending's lines (%s)" % str(got.keys()))

## Both widths take longer than the shot runner's watchdog: RW16_W=1280 or RW16_W=1560 runs one.
func run() -> void:
	VN.line_shown.connect(_on_line)
	var widths := [1280, 1560]
	if OS.get_environment("RW16_W") != "":
		widths = [int(OS.get_environment("RW16_W"))]
	for w in widths:
		W = w
		await _dot()
		await _benny()
		await _june()
		await _gus()
		await _marisol()
		await _vivian()
		await _guard()
		VN.line_shown.disconnect(_on_line)
		await _ending()
		VN.line_shown.connect(_on_line)
	VN.line_shown.disconnect(_on_line)
