extends "res://tools/test_base.gd"
## Rework step 13: where people are (weekly schedules), visits that cost time, one evening visit a day.
## - data: every friend's week (a morning and an afternoon spot for all seven days), spots on real Router
##   venues (or "" for somewhere you can't drop in), a spot with time to sit, evening spots on real nights,
##   every visit / evening scene label present in data/story/rw13_visits.vn (which parses clean, moves no
##   rel and keeps each scene short); quiet one-line visits for after the scenes run out
## - schedules: FR.here / friends_at by weekday and time of day (Ike at the till mornings, sorting out back
##   afternoons but not on rack days; Benny on the phone mornings, at the Nest Tue / Thu / Sat afternoons,
##   at church Sunday morning; Gus and Vivian at Pellerin's on auction days and story days, nowhere you can
##   reach otherwise; Marisol at her sales); the People page's lines come from the week
## - cameo presence: FriendChat only waits where and when the friend is, and stays for a visit after the
##   chat ("SIT WITH"); the slip carries the visit button only where they've time
## - day visits: an hour of the clock, warmth via FR.add only (rel() never moves), once a day per friend,
##   not with a rival, not without an hour left, not while you're tending the booth; the week's first visit
##   in full, the next two half, then nothing; scenes by tier (the closest unseen first), story-gated
##   scenes wait, then quiet one-liners that don't repeat within a week
## - the evening visit: tonight's options by weekday, met, not rivals, story flag; one a day; you set off
##   between four and six (too early before, too late after: the after-work rush is the cost); not on a
##   story evening (w12_eve); Dot's Sunday office sherry only once the till covers the rent (rent night
##   order: the scene says the rent's done, and the night then collects it without a miss); an evening
##   with Dot shuts the booth from the minute you leave (she's not in two places), and Dot reads "away"
##   while a story scene has her out; the hub's night with a visit ends the day as usual
## - the zero-warmth label: the slip's note and the evening buttons say "just company this week" once a
##   friend's week of visits is spent; a friend's small turn (perk) still stands
## - perks: Dot's cut waived today, Ike's sorted box means tomorrow's floor isn't picked over, June's
##   friend's price today, Marisol's side door / Gus's tip next time (used once), Benny / Vivian today
## - quiet lines that fit the spot (Dot's diner and office, Marisol's porch and kitchen, Gus at the Nest)
## - save / load and old saves (no schedule state: nothing owed, visits open)
## - pacing: the step 12 season with visits (an average player sits with someone about two days in five
##   and takes an evening visit about two nights in five there is one, warmest friends most): the day
##   each friend reaches each tier; Kindred for one or two friends in weeks 9-12, nobody maxed by
##   mid-season; and for every friend, a devoted player (goes where they are, every visit and evening
##   with them) reaches Close and Kindred inside the season (Gus and Vivian too), but not by day 42

const FR := preload("res://autoload/friendship.gd")
const Visits := preload("res://scenes/hub/visits.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const VNP := preload("res://vn/vn_parser.gd")
const RW12 := preload("res://tests/rw12_friendship_test.gd")

const MSRef := preload("res://autoload/mall_standing.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const VR := preload("res://scenes/hub/venue_rhythm.gd")
const VENUES := ["", "booth", "venue_thrift", "venue_antique", "venue_estate", "venue_auction", "venue_online"]

func run() -> void:
	GameState.autosave_enabled = false
	data_ok()
	schedules()
	where_text()
	await cameo_presence()
	day_visits()
	await visit_plays()
	scene_choice()
	evening()
	rent_night()
	dot_away()
	await evening_night()
	dot_diner_night()
	zero_warmth()
	perks()
	quiet_spots()
	save_load()
	old_saves()
	pacing()
	GameState.autosave_enabled = true

## Day d at hh:mm (day 1 is a Monday).
func at(d: int, hh: int, mm := 0) -> void:
	GameState.day = d
	GameState.minute = hh * 60 + mm

func fresh(d := 1, hh := 9) -> void:
	GameState.new_game()
	at(d, hh)
	GameState.flags["p6_met_ike"] = true
	GameState.flags["p6_antique"] = {"met": true}
	GameState.flags["p5_met_gus"] = true
	GameState.flags["p5_met_marisol_estate"] = true
	GameState.flags["vivian_first"] = "polite"
	# Dot's evening spots open with the story: the diner after w2_dot_diner, the office after the first rent
	GameState.flags["beat_w2_dot_diner"] = true
	GameState.flags["beat_w1_first_sunday"] = true

# =============================================================================================
func data_ok() -> void:
	var parsed: Dictionary = VNP.parse(FileAccess.get_file_as_string("res://data/story/rw13_visits.vn"))
	eq((parsed.get("errors", []) as Array).size(), 0, "rw13_visits.vn parses clean %s" % str(parsed.get("errors", [])))
	var labels: Dictionary = parsed.get("labels", {})
	var cmds: Array = parsed.get("cmds", [])
	for c in cmds:
		check(str(c.get("t", "")) != "rel", "visit scenes never move rel (warmth is FR.add's)")
	# each scene short: an active day stays ~10 real minutes (a visit ~30-60 s of reading)
	var longest := 0
	var n := 0
	for c in cmds:
		if str(c.t) == "say":
			n += 1
			longest = maxi(longest, n)
		if str(c.t) == "end":
			n = 0
	check(longest <= 10, "every visit scene is short (longest run %d lines)" % longest)
	for npc in FR.friends():
		var d := FR.def(str(npc))
		var wk: Dictionary = d.get("week", {})
		eq(wk.size(), 7, "%s: a week of seven days" % npc)
		var sits := 0
		for day in FR.WD:
			var pair: Array = wk.get(day, [])
			eq(pair.size(), 2, "%s %s: a morning and an afternoon" % [npc, day])
			for k in pair:
				var s := FR.spot(str(npc), str(k))
				check(not s.is_empty(), "%s %s: spot %s defined" % [npc, day, k])
				check(VENUES.has(str(s.get("venue", "?"))), "%s: spot %s on a real venue" % [npc, k])
				check(str(s.get("short", "")) != "" and str(s.get("place", "")) != "", "%s: spot %s has words" % [npc, k])
				if bool(s.get("visit", false)):
					sits += 1
					check(str(s.get("venue", "")) != "", "%s: you can only sit with them somewhere you can go" % npc)
		check(sits > 0, "%s: somewhere with time to sit" % npc)
		if d.has("follows"):
			check(d.get("spots", {}).has(str(d.follow_spot)), "%s: follows into a real spot" % npc)
		check(not (d.get("evening", []) as Array).is_empty(), "%s: an evening spot" % npc)
		for ev in d.get("evening", []):
			for x in ev.get("days", []):
				check(FR.WD.has(str(x)), "%s: evening on a real night (%s)" % [npc, x])
			check(str(ev.get("label", "")) != "" and str(ev.get("short", "")) != "" and str(ev.get("lately", "")) != "", "%s: evening words" % npc)
		for kind in ["visits", "evenings"]:
			var tiers: Array = []
			for v in d.get(kind, []):
				check(labels.has(str(v.label)), "%s: scene %s is in rw13_visits.vn" % [npc, v.label])
				tiers.append(int(v.tier))
			check(tiers.has(0), "%s: a %s scene from the start" % [npc, kind])
			check(tiers.has(4), "%s: a Kindred %s scene" % [npc, kind])
		check((d.get("visit_quiet", []) as Array).size() >= 4, "%s: quiet visits for after the scenes" % npc)
		check((d.get("eve_quiet", []) as Array).size() >= 4, "%s: quiet evenings" % npc)
		check(str(d.get("visit_txt", "")) != "", "%s: the visit button's words" % npc)
	# spoilers wait for the story: Dot's Karl evening, Vivian's Agnes, Marisol's abuela and brothers
	var gated := {"dot_e3": "beat_ch2_end", "vivian_e2": "beat_w9_vivian_truce", "vivian_d2": "beat_w9_vivian_truce",
		"marisol_d1": "beat_ch1_end", "marisol_e3": "beat_ch2_marisol_sale"}
	for lbl in gated:
		var npc := str(lbl).get_slice("_", 0)
		var found := false
		for kind in ["visits", "evenings"]:
			for v in FR.def(npc).get(kind, []):
				if str(v.label) == lbl:
					found = true
					var f = v.get("flag", null)
					check(f != null and (str(f) == gated[lbl] or (typeof(f) == TYPE_ARRAY and (f as Array).has(gated[lbl]))), "%s waits for %s" % [lbl, gated[lbl]])
		check(found, "%s listed" % lbl)
	# the kitchen evening (Abuela's photo on the wall) waits for ch1_end
	var mk: Array = FR.def("marisol").evening.filter(func(e): return str(e.spot) == "kitchen")
	check(not mk.is_empty() and str(mk[0].get("flag", "")) == "beat_ch1_end", "Marisol's kitchen evening waits for ch1_end")

# =============================================================================================
func schedules() -> void:
	fresh(1, 9)   # Monday morning
	check(FR.here("ike", "venue_thrift"), "Ike at Second Chances on a Monday morning")
	eq(str(FR.spot_now("ike").key), "till", "...at the till")
	check(FR.here("dot", "booth"), "Dot at the till")
	check(FR.here("benny", "venue_online"), "Benny on the phone in the morning")
	check(not FR.here("benny", "booth"), "Benny not at the Nest on a Monday")
	check(not FR.here("gus", "venue_auction"), "no Gus at Pellerin's on a Monday")
	eq(str(FR.spot_now("gus").key), "office", "Gus doing the books")
	check(not FR.here("marisol", "venue_estate"), "no Marisol at a sale on a Monday")
	at(1, 14)
	eq(str(FR.spot_now("ike").key), "back", "Monday afternoon: Ike sorting out back")
	check(FR.here("ike", "venue_thrift"), "still at the thrift")
	at(2, 14)   # Tuesday: rack day
	eq(str(FR.spot_now("ike").key), "till", "rack-day afternoon: Ike's at the till")
	check(FR.here("benny", "booth") and not FR.here("benny", "venue_online"), "Tuesday afternoon: Benny shooting listings at the Nest")
	eq(FR.friends_at("booth"), ["dot", "benny"], "the booth: Dot and Benny")
	at(3, 9)    # Wednesday: auction day
	check(FR.here("gus", "venue_auction") and FR.here("vivian", "venue_auction"), "auction day: Gus and Vivian at Pellerin's")
	at(3, 15)
	check(FR.here("gus", "venue_auction"), "...all day")
	at(5, 10)   # Friday: a sale
	check(FR.here("marisol", "venue_estate"), "Friday: Marisol at her sale")
	at(7, 9)    # Sunday morning
	check(not FR.here("benny", "venue_online") and str(FR.spot_now("benny").key) == "church", "Sunday morning: Benny at church with his mum")
	at(7, 14)
	check(FR.here("benny", "venue_online"), "Sunday afternoon: back on the phone")
	eq(str(FR.spot_now("gus").key), "river", "Sunday: Gus fishing below the dam")
	# Thursdays Gus brings the sale sheet to the Nest (somewhere to sit with him on a weekday)
	at(4, 10)
	check(FR.here("gus", "booth"), "Thursday: Gus at the Nest")
	check(bool(FR.spot_now("gus").get("visit", false)), "...with time to sit")
	# a town day (the Window Walk, day 49, a Sunday): Benny's at the Nest, not church
	at(49, 9)
	check(MSRef.event_on(49) != "", "day 49 is a town day")
	eq(str(FR.spot_now("benny").get("key", "")), "nest", "the Window Walk: Benny at the Nest all morning")
	at(42, 9)
	eq(str(FR.spot_now("benny").get("key", "")), "church", "an ordinary Sunday: church with his mum")
	# a story day opens a venue: they follow it (the Reyes sale, the last auction)
	at(9, 11)   # a Tuesday
	check(not FR.here("marisol", "venue_estate"), "no sale on an ordinary Tuesday")
	GameState.force_open("estate", 9)
	check(FR.here("marisol", "venue_estate"), "the story's sale day: Marisol's there")
	GameState.add_venue_event("auction", 9, "unit_31c")
	check(FR.here("gus", "venue_auction"), "a story auction: Gus calls it")
	# blocks
	eq(FR.block(780 - 1), "am", "12:59 is morning")
	eq(FR.block(780), "pm", "1 PM is afternoon")
	# who's around (met only)
	GameState.flags.erase("p5_met_gus")
	at(1, 9)
	var ar: Array = FR.around()
	check(not ar.any(func(x): return str(x.npc) == "gus"), "who's around leaves out friends you haven't met")
	var ik: Array = ar.filter(func(x): return str(x.npc) == "ike")
	check(not ik.is_empty() and str(ik[0].venue) == "venue_thrift" and not bool(ik[0].visit), "Ike: at the thrift, no time to sit this morning")
	at(1, 14)
	ik = FR.around().filter(func(x): return str(x.npc) == "ike")
	check(bool(ik[0].visit), "...time to sit this afternoon")
	eq(FR.around("am").filter(func(x): return str(x.npc) == "ike")[0].key, "till", "around() for another block")

func where_text() -> void:
	fresh(1, 9)
	eq(FR.days_text([0, 1, 2, 3, 4, 5, 6]), "every day", "every day")
	eq(FR.days_text([0, 1, 2, 3, 4, 5]), "Mon-Sat", "a run")
	eq(FR.days_text([2, 5]), "Wed & Sat", "two days")
	eq(FR.days_text([1, 3, 5]), "Tue, Thu & Sat", "three apart")
	var ike: Array = FR.where_lines("ike")
	eq(str(ike[0].days), "every morning and Tue & Fri afternoons", "Ike at the till: every morning, and rack-day afternoons")
	eq(str(ike[1].days), "Mon, Wed, Thu, Sat & Sun afternoons", "Ike sorting out back: the other afternoons")
	check(bool(ike[1].visit) and not bool(ike[0].visit), "time to sit only out back")
	check(bool(ike[-1].eve) and str(ike[-1].days) == "Mon & Thu evenings", "Ike's evenings last, the nights before rack mornings (%s)" % str(ike[-1].days))
	var dot: Array = FR.where_lines("dot")
	eq(str(dot[0].days), "every day", "Dot at the till all day, every day")
	var gus: Array = FR.where_lines("gus")
	check(gus.any(func(w): return str(w.days).contains("Wed & Sat") and str(w.days).contains("special day")), "Gus: auction days and any special day")
	check(gus.any(func(w): return bool(w.away)), "somewhere you can't drop in reads as away")
	var mar: Array = FR.where_lines("marisol")
	check(not mar.any(func(w): return str(w.place).contains("kitchen")), "Marisol's kitchen evening hidden before ch1_end")
	GameState.set_flag("beat_ch1_end", true)
	mar = FR.where_lines("marisol")
	check(mar.any(func(w): return str(w.place).contains("kitchen")), "...shown after")

# =============================================================================================
func cameo_presence() -> void:
	fresh(1, 9)
	var fc = GameState.friend_chat()
	check(fc != null, "FriendChat installed")
	if fc == null:
		return
	fc._on_scene("venue_thrift")
	fc._since = 5.0
	fc._calm = 5.0
	fc._poll = 0.0
	fc._tick_prompts(0.1, true)
	eq(fc.waiting(), ["ike"], "Ike's cameo waits at the thrift in the morning")
	eq(str(fc._prompts["ike"].get_meta("mode")), "chat", "...to chat")
	# a chat, read: no visit in the morning (he's at the till), so the cameo goes
	FR.chat("ike", "venue_thrift")
	fc._poll = 0.0
	fc._tick_prompts(0.1, true)
	eq(fc.waiting(), [], "after the chat, at the till: nothing more")
	# the afternoon: he's sorting out back, so the cameo comes back to sit with him
	at(1, 14)
	fc._poll = 0.0
	fc._tick_prompts(0.1, true)
	eq(fc.waiting(), ["ike"], "afternoon: Ike's cameo is back, to sit with him")
	eq(str(fc._prompts["ike"].get_meta("mode")), "sit", "...tagged SIT WITH")
	var c: Dictionary = fc.open_chat("ike")
	eq(str(c.get("kind", "")), "offer", "the slip is his offer (the chat's been had)")
	check(fc._slip != null and str(fc._slip.visit_txt).begins_with("Sit with Ike a while"), "with the visit button (%s)" % (str(fc._slip.visit_txt) if fc._slip else ""))
	fc._slip.dismiss()
	await wait(0.5)
	# Benny on the phone: chat, but no visit button (you can't sit with a phone)
	fc._on_scene("venue_online")
	var cb: Dictionary = fc.open_chat("benny")
	check(not cb.is_empty() and fc._slip != null and str(fc._slip.visit_txt) == "", "Benny on Swapline: a chat, no visit")
	fc._slip.dismiss()
	await wait(0.5)
	# Gus on a Monday: no cameo at the auction (he isn't there)
	fc._on_scene("venue_auction")
	fc._since = 5.0
	fc._calm = 5.0
	fc._poll = 0.0
	fc._tick_prompts(0.1, true)
	eq(fc.waiting(), [], "no cameo where nobody is")
	at(3, 11)
	fc._poll = 0.0
	fc._tick_prompts(0.1, true)
	check(fc.waiting().has("gus") and fc.waiting().has("vivian"), "auction day: Gus's and Vivian's cameos (%s)" % str(fc.waiting()))
	fc._on_scene("hub")

# =============================================================================================
func day_visits() -> void:
	fresh(1, 14)
	eq(FR.visit_block("ike", "venue_thrift"), "", "Monday afternoon: you can sit with Ike")
	eq(FR.visit_block("ike", "booth"), "not_here", "not from the booth")
	at(1, 9)
	eq(FR.visit_block("ike", "venue_thrift"), "busy", "mornings he's at the till")
	at(2, 14)
	eq(FR.visit_block("ike", "venue_thrift"), "busy", "rack-day afternoons too")
	at(3, 15)
	eq(FR.visit_block("vivian", "venue_auction"), "rival", "no sitting with a rival")
	at(1, 20, 30)
	eq(FR.visit_block("ike", "venue_thrift"), "late", "half an hour left: no time for a proper sit")
	at(1, 14)
	GameState.tending_booth = true
	eq(FR.visit_block("dot", "booth"), "shift", "not in the middle of a shift")
	GameState.tending_booth = false
	GameState.flags.erase("p6_met_ike")
	eq(FR.visit_block("ike", "venue_thrift"), "not_met", "not before you've met")
	GameState.flags["p6_met_ike"] = true
	# warmth only, rel untouched, weekly steps 6 / 3 / 3 / 0
	var rel0 := GameState.rel("ike")
	var pts: Array = []
	for d in [1, 3, 4, 6]:
		at(d, 14)
		var v := FR.visit_preview("ike", "venue_thrift")
		check(not v.is_empty(), "a visit on day %d" % d)
		var w0 := FR.warmth("ike")
		var r := FR.commit_visit(v)
		pts.append(int(r.points))
		eq(FR.warmth("ike") - w0, int(r.points), "the visit's points go to warmth")
		eq(FR.visit_block("ike", "venue_thrift"), "done", "one visit a day")
	eq(pts, [5, 3, 3, 0], "the week's first visit in full, the next two half, then just company")
	eq(GameState.rel("ike"), rel0, "visits never move rel()")
	at(8, 14)
	eq(FR.visit_points("ike"), 5, "a new week starts full again")
	eq(FR.visit_points("dot"), 3, "Dot's smaller (she's in every day)")
	eq(FR.visit_points("ike", true), 7, "an evening is worth more")
	# a bigger gain than a chat
	check(FR.visit_points("ike") > FR.chat_points("ike"), "a visit beats a chat (%d vs %d)" % [FR.visit_points("ike"), FR.chat_points("ike")])
	# the history reads in words
	var h: Array = FR.history("ike")
	eq(FR.why_label(h[-1]) if not h.is_empty() else "", "an hour sorting out back", "Lately: what you did")

func visit_plays() -> void:
	fresh(1, 14)
	var m0 := GameState.minute
	var w0 := FR.warmth("ike")
	var done := [false]
	var res := [{}]
	var run := func():
		res[0] = await Visits.play_day("ike", "venue_thrift")
		done[0] = true
	run.call()
	await _drive_vn(done)
	check(done[0], "the visit played to the end")
	eq(GameState.minute - m0, FR.VISIT_MINS, "a visit costs an hour of the clock")
	eq(str(res[0].get("label", "")), "ike_d0", "his first-tier scene")
	check(FR.warmth("ike") > w0, "warmer after")
	check(FR.entry("ike").vis_seen.has("ike_d0"), "the scene is remembered")
	await wait(0.4)

## Taps through a VN (first choice at every choice) until `done[0]`.
func _drive_vn(done: Array, max_steps := 300) -> void:
	for i in max_steps:
		if done[0]:
			return
		if VN.active:
			if VN._choice.visible:
				VN._choice._on_pick(0)
			else:
				VN._advance()
		await wait(0.05)

func scene_choice() -> void:
	fresh(1, 14)
	# tier 0: d0 first, then d1 can't come (tier 1), so quiet one-liners
	var v := FR.visit_preview("ike", "venue_thrift")
	eq(str(v.label), "ike_d0", "Acquaintance: the first scene")
	FR.entry("ike")["vis_seen"] = {"ike_d0": 1}
	v = FR.visit_preview("ike", "venue_thrift")
	eq(str(v.label), "", "seen it: a quiet visit")
	check(str(v.quiet) != "", "...one line")
	FR.commit_visit(v)
	at(2, 14)
	FR.entry("ike")["visit_day"] = -1
	at(3, 14)
	var v2 := FR.visit_preview("ike", "venue_thrift")
	check(str(v2.quiet) != str(v.quiet), "no quiet line twice in a week")
	# a Close friend: the Close scene first, then the Friend one, never the first-week one
	# (rw15 round 2: a Close Ike's first story chapter would take this visit; his story is set aside here)
	for i in range(1, 5):
		GameState.flags["ch_ike_%d" % i] = 1
	GameState.relationships["ike"] = 9
	FR.entry("ike")["vis_seen"] = {}
	eq(str(FR.visit_preview("ike", "venue_thrift").label), "ike_d3", "Close friend: the Close scene first")
	FR.entry("ike")["vis_seen"] = {"ike_d3": 3}
	eq(str(FR.visit_preview("ike", "venue_thrift").label), "ike_d2", "...then the tier below")
	FR.entry("ike")["vis_seen"] = {"ike_d3": 3, "ike_d2": 3}
	check(str(FR.visit_preview("ike", "venue_thrift").label) == "", "...not a first-week scene years in")
	# story gates: Marisol's abuela scene waits for ch1_end
	# (rw16: her first story chapter, which also waits for ch1_end, would take this visit; set aside here)
	for i in range(1, 4):
		GameState.flags["ch_marisol_%d" % i] = 1
	at(5, 11)
	GameState.relationships["marisol"] = 3
	FR.entry("marisol")["vis_seen"] = {"marisol_d0": 1}
	GameState.flags.erase("beat_ch1_end")
	eq(str(FR.visit_preview("marisol", "venue_estate").label), "", "her abuela's scene waits for the story")
	GameState.set_flag("beat_ch1_end", true)
	eq(str(FR.visit_preview("marisol", "venue_estate").label), "marisol_d1", "...and comes once it's there")
	# evening scenes fit the spot (Dot's Sunday office, not the diner)
	GameState.relationships["dot"] = 5
	at(7, 18, 30)
	var ev := FR.visit_preview("dot", "", true)
	eq(str(ev.spot), "office", "Sunday: Dot's office")
	check(str(ev.label) != "dot_e2", "the diner scene isn't played in the office (%s)" % ev.label)

# =============================================================================================
func evening() -> void:
	fresh(4, 17)   # Thursday, 5 PM
	var opts: Array = FR.evening_options()
	check(opts.any(func(o): return str(o.npc) == "dot" and str(o.spot) == "diner"), "Thursday: pie with Dot at the diner")
	check(not opts.any(func(o): return str(o.npc) == "vivian"), "no evening with a rival")
	GameState.flags.erase("beat_w2_dot_diner")
	check(not FR.evening_options().any(func(o): return str(o.npc) == "dot"), "no pie night before Dot first takes you to the diner")
	GameState.flags["beat_w2_dot_diner"] = true
	eq(Visits.evening_block(), "", "an evening visit is open at five")
	# the evening hour gate: from four until six (the after-work rush is what it costs)
	at(4, 9)
	eq(Visits.evening_block(), "early", "ending the day at nine in the morning: no evening visit")
	eq(Visits.evening_options(), [], "...no buttons on the ledger")
	check(Visits.evening_note().contains("four"), "...the ledger says from four (%s)" % Visits.evening_note())
	at(4, 15, 59)
	eq(Visits.evening_block(), "early", "3:59 PM: still too early")
	at(4, 16)
	eq(Visits.evening_block(), "", "4 PM: you can set off")
	at(4, 18)
	eq(Visits.evening_block(), "", "6 PM: the last moment to set off")
	at(4, 18, 5)
	eq(Visits.evening_block(), "late", "after six: too late")
	check(Visits.evening_note().contains("six"), "the ledger says why (%s)" % Visits.evening_note())
	check(not Visits.evening_note().contains("eight"), "nothing about eight any more")
	# one a day
	at(4, 17)
	var v := FR.visit_preview("dot", "", true)
	FR.commit_visit(v)
	eq(Visits.evening_block(), "done", "one evening visit a day")
	at(5, 17)
	check(Visits.evening_block() != "done", "a new day, a new evening")
	# Ike's nights are the nights before the racks go out (Mon / Thu; racks Tue / Fri mornings)
	at(4, 17)
	check(FR.evening_options().any(func(o): return str(o.npc) == "ike"), "Thursday: soup with Ike before Friday's racks")
	at(5, 17)
	check(not FR.evening_options().any(func(o): return str(o.npc) == "ike"), "...not Friday, the racks are out")
	# Benny's nights (Mon / Fri), Vivian after the truce on Mondays
	at(8, 17)
	check(FR.evening_options().any(func(o): return str(o.npc) == "benny"), "Monday: Benny's flat")
	GameState.relationships["vivian"] = 1
	check(FR.evening_options().any(func(o): return str(o.npc) == "vivian"), "after the truce: Vivian's window on Mondays")
	# met gate: no evening with Gus before you've met him
	GameState.flags.erase("p5_met_gus")
	at(10, 17)
	check(not FR.evening_options().any(func(o): return str(o.npc) == "gus"), "not before you've met Gus")
	# a story evening (w12_eve, day 82) has the night
	fresh(82, 17)
	for b in SD.beats():
		if str(b.id) != "w12_eve":
			GameState.set_flag("beat_" + str(b.id), true)
	eq(Visits.evening_block(), "story", "the night before the auction belongs to the story")
	eq(Visits.evening_options(), [], "no buttons")
	# the next evening text
	fresh(1, 17)
	check(Visits.next_evening_text() != "", "who's expecting you next (%s)" % Visits.next_evening_text())

## Rent night order: Dot's Sunday office sherry says the rent's done, so it's only offered when the till
## covers the rent (and any arrears) before the night collects it.
func rent_night() -> void:
	fresh(7, 17)   # Sunday, rent night
	var rent := GameState.next_rent()
	GameState.money = rent - 1
	check(not FR.evening_options().any(func(o): return str(o.npc) == "dot"), "short of the rent: no sherry in the office")
	eq(Visits.evening_block(), "rent", "...the ledger says the rent comes first")
	check(Visits.evening_note().contains("rent"), "...in words (%s)" % Visits.evening_note())
	GameState.money = rent
	check(FR.evening_options().any(func(o): return str(o.npc) == "dot" and str(o.spot) == "office"), "the till covers it: the office sherry's on")
	GameState.rent_owed = 40
	check(not FR.evening_options().any(func(o): return str(o.npc) == "dot"), "...not with arrears still owing on top")
	GameState.money = rent + 40
	check(FR.evening_options().any(func(o): return str(o.npc) == "dot"), "...until the till covers both")
	GameState.rent_owed = 0
	# a future Sunday still shows on the week (the money's not known yet)
	at(1, 17)
	check(FR.evening_options(7).any(func(o): return str(o.npc) == "dot"), "the week ahead still shows Sunday's sherry")
	# the scene's words say the till covered it
	var src := FileAccess.get_file_as_string("res://data/story/rw13_visits.vn")
	check(src.contains("the till covered it") and src.contains("the till's covered it"), "the office scenes say the till covered the rent")

## Dot isn't in two places: "away" while a story scene has her out of the Nest (her ledger's AWAY), and
## from the minute you set off for an evening with her.
func dot_away() -> void:
	fresh(12, 9)
	at(12, 9, 30)
	GameState.flags["beat_w2_dot_diner_at"] = 12 * 1440 + 9 * 60
	eq(GameState.dot_minder().away_now() != "", true, "w2_dot_diner: Dot's at the diner")
	eq(str(FR.spot_now("dot").get("key", "")), "away", "...so she's away from the till")
	check(not FR.here("dot", "booth"), "...no Dot cameo at the booth")
	eq(FR.visit_block("dot", "booth"), "not_here", "...no sitting with her at the till")
	check(FR.around().any(func(x): return str(x.npc) == "dot" and str(x.short) == "Away"), "who's around: Dot away")
	at(12, 11)
	eq(str(FR.spot_now("dot").get("key", "")), "till", "back at the till by eleven")
	# the week card's other days aren't touched by today's away
	eq(FR.spot_key("dot", 13, "am"), "till", "tomorrow morning: the till")
	# setting off for pie: the booth shuts from now
	fresh(4, 17)
	GameState.dot_minding = {"on": true}
	Visits.set_off("dot")
	var w: Array = GameState.dot_minder().away_windows()
	check(w.any(func(x): return int(x[0]) == 17 * 60 and int(x[1]) == GameState.DAY_END), "an away window from five to closing (%s)" % str(w))
	check(str(w[-1][2]).contains("diner"), "...saying why: %s" % str(w[-1][2]))
	eq(str(FR.spot_now("dot").get("key", "")), "away", "Dot's out with you")

## The hub's night with a visit: the clock runs to nine, Dot's minding settles, the visit plays, the
## day ends (and on a Sunday the rent is collected) exactly as without one.
func evening_night() -> void:
	fresh(7, 18)
	GameState.money = 5000
	GameState.dot_minding = {"on": true}
	await goto("hub", {"skip_flow": true})
	await wait(0.5)
	var hub = scene()
	var done := [false]
	var run := func():
		await hub._night("dot")
		done[0] = true
	run.call()
	# Dot's ledger (if any), the visit, the night layer and the morning card
	for i in 400:
		if done[0]:
			break
		if VN.active:
			if VN._choice.visible:
				VN._choice._on_pick(0)
			else:
				VN._advance()
		for lbl in ["Close", "Got it", "Good to know", "Not now", "Lock up", "Done"]:
			if find_button(lbl):
				await press_button(lbl)
		await wait(0.05)
	await wait(0.5)
	eq(GameState.day, 8, "the evening visit ended the day")
	check(GameState.rent_log.any(func(r): return int(r.get("week", 0)) == 1 and bool(r.get("paid", false)) and not bool(r.get("late", false))),
		"Sunday's rent was collected after the office sherry, paid and on time (%s)" % str(GameState.rent_log))
	eq(GameState.rent_strikes, 0, "...no missed rent after a scene that said it was done")
	check(not bool(GameState.flags.get("game_over", false)) and int(GameState.flags.get("dot_loan", 0)) == 0, "...no loan, no game over")
	eq(str(GameState.flags.get("fr_eve_spot", "")), "office", "the office scene, on a Sunday")
	eq(int(GameState.friendship.get("eve", {}).get("day", -1)), 7, "the evening is booked on its day")
	check(FR.history("dot").any(func(h): return str(h.why).begins_with("evening:")), "Dot's Lately has the evening")
	await goto("title")
	await wait(0.3)

## Pie at the diner with Dot shuts the booth from the minute you leave: she sells nothing after five.
func dot_diner_night() -> void:
	var runs := {}
	for go in [false, true]:
		GameState.load_preset("midgame")
		GameState.foot_traffic = {}
		GameState.tending_booth = false
		GameState.day = 25   # a Thursday
		GameState.minute = GameState.DAY_START
		GameState.flags["beat_w2_dot_diner"] = true
		BL.ensure_booth()
		for it in GameState.inventory:
			if BL.slot_of(str(it.uid)) >= 0 or BL.is_listed(str(it.uid)) or BL.on_bench(str(it.uid)):
				continue
			var sl := BL.best_free_slot(it)
			if sl >= 0:
				GameState.booth[sl] = str(it.uid)
		for u in BL.booth_uids():
			var it := GameState.get_item(u)
			if int(it.get("ask_price", 0)) <= 0:
				it["ask_price"] = BL.default_ask(it)
		GameState.dot_minder().stamp_shelf(GameState.day - 1)
		GameState.dot_minding = {}
		GameState.dot_minder().set_on(true)
		GameState.advance_time(17 * 60 - GameState.minute)
		if go:
			check(FR.evening_options().any(func(o): return str(o.npc) == "dot" and str(o.spot) == "diner"), "Thursday five o'clock: pie with Dot is on")
			Visits.set_off("dot")
		GameState.advance_time(GameState.DAY_END - GameState.minute)
		GameState.dot_minder().close_day()
		runs[go] = (GameState.dot_minding.get("log", {}) as Dictionary).duplicate(true)
	var lg: Dictionary = runs[true]
	var late: Array = (lg.get("sales", []) as Array).filter(func(x): return int(x.get("minute", 0)) >= 17 * 60)
	eq(late.size(), 0, "no sales by Dot after you both left for the diner")
	check(int(lg.get("to", 0)) <= 17 * 60, "Dot minded up to five, not to nine (to %d)" % int(lg.get("to", 0)))
	check(str(lg.get("away", "")).contains("diner"), "her ledger says why the booth shut (%s)" % str(lg.get("away", "")))
	check(int(runs[false].get("to", 0)) == GameState.DAY_END, "an evening without Dot: she minds to nine as ever")

## The zero-warmth label: once a friend's week of visits is spent, the slip and the evening ledger say
## "just company this week" (and a day visit's perk still stands).
func zero_warmth() -> void:
	fresh(1, 14)
	check(FR.visit_note("ike").begins_with("+5 warmth"), "a fresh week: +5 warmth (%s)" % FR.visit_note("ike"))
	check(FR.visit_note("ike").contains(FR.perk_text("ike")), "...and Ike's small turn")
	for d in [1, 3, 4]:
		at(d, 14)
		FR.commit_visit(FR.visit_preview("ike", "venue_thrift"))
	at(6, 14)
	eq(FR.visit_points("ike"), 0, "the fourth visit of the week is just company")
	check(FR.visit_note("ike").begins_with("just company this week"), "the slip says so before you spend the hour (%s)" % FR.visit_note("ike"))
	check(FR.visit_note("ike").contains(FR.perk_text("ike")), "...the perk still stands")
	var fc = GameState.friend_chat()
	if fc:
		fc._on_scene("venue_thrift")
		var c: Dictionary = fc.open_chat("ike")
		check(not c.is_empty() and fc._slip != null and str(fc._slip.visit_note).begins_with("just company"), "the slip's pencilled note: %s" % (str(fc._slip.visit_note) if fc._slip else "-"))
		if fc._slip:
			fc._slip.dismiss()
		fc._on_scene("hub")
	# the evening ledger's buttons carry the points too: Thursday, Ike's soup night, after three visits
	at(4, 17)
	var io: Array = FR.evening_options().filter(func(o): return str(o.npc) == "ike")
	check(not io.is_empty() and int(io[0].points) == 0, "Ike's evening tonight: 0 points (the week's visits are spent)")
	check(FR.visit_note("ike", true) == "just company this week", "...the evening button says so (%s)" % FR.visit_note("ike", true))
	var bo: Array = FR.evening_options().filter(func(o): return str(o.npc) == "dot")
	check(not bo.is_empty() and int(bo[0].points) > 0, "Dot's pie tonight still counts (+%d)" % (int(bo[0].points) if not bo.is_empty() else -1))

## Perks: the friend's small turn after a day visit.
func perks() -> void:
	fresh(1, 14)
	var DM = GameState.dot_minder()
	var r0: float = DM.rate()
	check(r0 > 0.0, "Dot takes her cut on an ordinary day")
	FR.commit_visit(FR.visit_preview("dot", "booth"))
	check(FR.perk_today("dot"), "sat with Dot today")
	eq(DM.rate(), 0.0, "...she waives her cut for the rest of today")
	at(2, 14)
	eq(DM.rate(), r0, "...and takes it again tomorrow")
	# Ike: sorting out back on Monday, the floor isn't picked over Tuesday... (a rack day anyway) so Wed -> Thu
	at(3, 9)
	VR.record_visit("thrift", 3)
	check(VR.picked_over("thrift", 4), "in Wednesday, back Thursday: picked over")
	at(3, 14)
	FR.commit_visit(FR.visit_preview("ike", "venue_thrift"))
	check(not VR.picked_over("thrift", 4), "...unless you sorted Ike's box out back on Wednesday")
	check(VR.picked_over("thrift", 5) == false, "(Friday's a rack day anyway)")
	# Marisol / Gus: next time, used once
	fresh(5, 11)   # Friday, her sale
	FR.commit_visit(FR.visit_preview("marisol", "venue_estate"))
	check(FR.perk_today("marisol") and not FR.perk_next("marisol"), "the side door is for her next sale, not today's")
	at(6, 9)
	check(FR.perk_next("marisol"), "Saturday's sale: the side door's yours")
	FR.perk_use("marisol")
	check(FR.perk_next("marisol"), "...all through the day it's used")
	at(12, 9)
	check(not FR.perk_next("marisol"), "...and only once")
	# June: the friend's price today, never on Larkspur
	fresh(2, 14)
	FR.commit_visit(FR.visit_preview("june", "venue_antique"))
	var AS = load("res://scenes/venues/antique_store/antique_store.gd")
	var shop = AS.new()
	eq(shop.friend_price({"price": 100}), 90, "June's friend's price: 10% off today")
	eq(shop.friend_price({"price": 600, "lark": true}), 600, "...not on a Larkspur piece")
	shop.free()
	at(3, 14)
	shop = AS.new()
	eq(shop.friend_price({"price": 100}), 100, "...and tomorrow it's the ticket again")
	shop.free()
	# old saves: no perk keys, nothing owed
	var e := FR.entry("benny")
	e.erase("perk_day")
	check(not FR.perk_today("benny") and not FR.perk_next("benny"), "no perk on an entry without one")
	# every friend has words for theirs
	for npc in FR.friends():
		check(FR.perk_text(str(npc)) != "", "%s: a perk in words" % npc)

## Quiet lines that fit the place: Dot's diner lines at the diner, office lines in the office; Marisol's
## porch and kitchen; Gus's tailgate lines at the sale, Nest lines on a Thursday.
func quiet_spots() -> void:
	fresh(4, 17)   # Thursday: the diner
	GameState.relationships["dot"] = 5
	var all_seen := {}
	for v in FR.def("dot").evenings:
		all_seen[str(v.label)] = 1
	FR.entry("dot")["vis_seen"] = all_seen
	var pool: Array = FR.def("dot").eve_quiet
	var diner: Array = pool.filter(func(q): return typeof(q) == TYPE_DICTIONARY and str(q.spot) == "diner").map(func(q): return str(q.t))
	var office: Array = pool.filter(func(q): return typeof(q) == TYPE_DICTIONARY and str(q.spot) == "office").map(func(q): return str(q.t))
	check(diner.size() >= 2 and office.size() >= 2, "Dot: diner and office lines")
	for i in 6:
		var v := FR.visit_preview("dot", "", true)
		check(diner.has(str(v.quiet)), "Thursday at the diner: a diner line (%s)" % str(v.quiet).left(40))
		FR.entry("dot")["said"][str(v.qkey)] = GameState.day
	at(7, 17)   # Sunday: the office
	GameState.money = 99999
	for i in 4:
		var v := FR.visit_preview("dot", "", true)
		check(office.has(str(v.quiet)), "Sunday in the office: an office line (%s)" % str(v.quiet).left(40))
		FR.entry("dot")["said"][str(v.qkey)] = GameState.day
	# Marisol: Wednesday kitchen, Saturday porch
	GameState.set_flag("beat_ch1_end", true)
	GameState.set_flag("beat_ch2_marisol_sale", true)
	GameState.relationships["marisol"] = 13
	var ms := {}
	for v in FR.def("marisol").evenings:
		ms[str(v.label)] = 1
	FR.entry("marisol")["vis_seen"] = ms
	var mpool: Array = FR.def("marisol").eve_quiet
	at(10, 17)   # Wednesday
	var mv := FR.visit_preview("marisol", "", true)
	eq(str(mv.spot), "kitchen", "Wednesday: her kitchen")
	check(mpool.any(func(q): return typeof(q) == TYPE_DICTIONARY and str(q.spot) == "kitchen" and str(q.t) == str(mv.quiet)), "...a kitchen line")
	at(13, 17)   # Saturday
	mv = FR.visit_preview("marisol", "", true)
	eq(str(mv.spot), "porch", "Saturday: the sale porch")
	check(mpool.any(func(q): return typeof(q) == TYPE_DICTIONARY and str(q.spot) == "porch" and str(q.t) == str(mv.quiet)), "...a porch line")
	# Gus: Thursday at the Nest (quiet lines only there: the tailgate scenes are for the sale)
	at(11, 10)   # Thursday morning
	eq(str(FR.spot_now("gus").get("key", "")), "nest", "Thursday: Gus at the Nest")
	var gv := FR.visit_preview("gus", "booth")
	check(not gv.is_empty() and str(gv.label) == "" and str(gv.quiet).contains("Dot"), "...a Nest line, not a tailgate scene (%s)" % str(gv.quiet).left(40))

# =============================================================================================
func save_load() -> void:
	fresh(1, 14)
	var v := FR.visit_preview("ike", "venue_thrift")
	FR.commit_visit(v)
	at(1, 18)
	GameState.friendship["eve"] = {"day": 1, "npc": "benny", "spot": "flat"}
	var w := FR.warmth("ike")
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "loads")
	eq(FR.warmth("ike"), w, "visit warmth kept")
	eq(FR.visit_block("ike", "venue_thrift"), "done", "today's visit stays used")
	check(FR.evening_done(), "today's evening stays used")
	check(FR.entry("ike").vis_seen.has("ike_d0"), "seen scenes kept")
	eq(typeof(FR.entry("ike").visit_day), TYPE_INT, "ints after JSON")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

func old_saves() -> void:
	fresh(30, 14)
	GameState.relationships = {"dot": 7, "benny": 4, "vivian": -2}
	var d := GameState._to_dict()
	# a step 12 save: friendship entries with none of this step's keys, no "eve"
	d["friendship"] = {"v": 2, "ike": {"warm": 12, "prel": 0, "best": 0, "tierup": -9, "chat_day": 29, "chat_i": 3, "last": "chat", "heard": [], "hist": [], "said": {}, "wk": 4, "wk_n": {"chat": 2}}}
	var fl := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	fl.store_string(JSON.stringify(d))
	fl.close()
	GameState.new_game()
	check(GameState.load_game(7), "a step 12 save loads")
	at(29, 14)   # a Monday afternoon
	eq(FR.visit_block("ike", "venue_thrift"), "", "visits open on an old save")
	check(not FR.evening_done(), "no evening owed")
	eq(FR.visit_points("ike"), 5, "a full first visit")
	var v := FR.visit_preview("ike", "venue_thrift")
	check(not v.is_empty() and str(v.label) == "ike_d0", "the first scene")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

# =============================================================================================
# Pacing: the step 12 season with visits
# =============================================================================================
## routine "average": step 12's average season (story, shopping, two chats in three), plus a day visit
## about two days in five with whoever has time to sit today (the warmest friends most: weight 1 + tier),
## and an evening visit about two nights in five there is one (an evening now costs the after-work rush).
## routine "devoted:<npc>": the same, but they go where that friend is whenever they can (so they meet
## them early and chat every time), and every day visit and every evening it can is with them. A player
## devoted to Vivian also makes peace early the way the story allows: the sketchbook trade (rw9, +2 and
## the warm word +1) in week 5.
## Returns {reached: {npc: [day per tier]}, end: {npc: tier}, visits, evenings}.
func season(routine: String) -> Dictionary:
	GameState.new_game()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1313
	var fav := routine.get_slice(":", 1) if routine.begins_with("devoted") else ""
	var reached := {}
	for npc in FR.friends():
		reached[npc] = [-1, -1, -1, -1, -1]
	var story: Dictionary = {}
	var st: Array = RW12.AVG_STORY.duplicate()
	if fav == "vivian":
		st.append([33, "vivian", 3, "rw9_sketchbook_dot"])
	for s in st:
		if not story.has(int(s[0])):
			story[int(s[0])] = []
		story[int(s[0])].append(s)
	GameState.flags["vivian_first"] = "polite"
	var nv := 0
	var ne := 0
	for d in range(1, 85):
		GameState.day = d
		GameState.minute = GameState.DAY_START
		var wd := GameState.weekday_index()
		for s in story.get(d, []):
			FR.add_rel(str(s[1]), int(s[2]), "story:" + str(s[3]))
			GameState.set_flag("beat_" + str(s[3]), true)
		# the first rent Sunday (no rel, but it opens Dot's office sherry)
		if d == 7:
			GameState.set_flag("beat_w1_first_sunday", true)
		# the day's venues and when (morning trips, the booth after lunch, the phone at night)
		var plan: Array = [["booth", 14], ["venue_online", 10]]
		if rng.randf() < 0.72:
			plan.append(["venue_thrift", 9])
		if wd == 0 or (wd == 3 and rng.randf() < 0.5):
			plan.append(["venue_antique", 11])
		var wk := int((d - 1) / 7)
		if GameState.venue_open("estate") and wd == 4 and wk % 2 == 0:
			plan.append(["venue_estate", 10])
		if GameState.venue_open("auction") and wd == 5 and wk % 2 == 1:
			plan.append(["venue_auction", 10])
		if fav != "":
			# devoted: wherever they are today, morning or afternoon
			for b in ["am", "pm"]:
				var fs := FR.spot(fav, FR.spot_key(fav, d, b))
				var fv := str(fs.get("venue", ""))
				if fv != "" and not plan.any(func(x): return str(x[0]) == fv):
					plan.append([fv, 9 if b == "am" else 15])
		for p in plan:
			var v := str(p[0])
			GameState.minute = int(p[1]) * 60
			match v:
				"venue_thrift":
					GameState.flags["p6_met_ike"] = true
					FR.add_small("ike", "thrift", "shopped at Second Chances")
				"venue_antique":
					GameState.flags["p6_antique"] = {"met": true}
					if rng.randf() < 0.5:
						FR.add_rel("june", 1, "a good buy at Albright's", "shop")
				"venue_estate":
					GameState.flags["p5_met_marisol_estate"] = true
					if rng.randf() < 0.5:
						FR.add_rel("marisol", 1, "knocked at the side door", "shop")
				"venue_auction":
					if not GameState.flags.has("p5_met_gus") and rng.randf() < 0.5:
						FR.add_rel("gus", 1, "asked Gus for tips")
					GameState.flags["p5_met_gus"] = true
			for npc in FR.friends_at(v):
				if rng.randf() < 0.66 or str(npc) == fav:
					FR.chat(str(npc), v)
		# a day visit: whoever has time to sit today (an afternoon trip if need be)
		var cands: Array = []
		for npc in FR.friends():
			var n := str(npc)
			if not FR.met(n) or FR.tier(n) < 0:
				continue
			for b in ["am", "pm"]:
				var s := FR.spot(n, FR.spot_key(n, d, b))
				if bool(s.get("visit", false)):
					cands.append([n, b, str(s.venue)])
					break
		var want_day := rng.randf() < 0.4 if fav == "" else true
		if want_day and not cands.is_empty():
			var pick: Array = _weighted(cands, rng, fav)
			if not pick.is_empty():
				GameState.minute = 9 * 60 if pick[1] == "am" else 15 * 60
				var vp := FR.visit_preview(str(pick[0]), str(pick[2]))
				if not vp.is_empty():
					FR.commit_visit(vp)
					nv += 1
		# the evening (set off between four and six: the after-work rush goes)
		GameState.minute = FR.EVE_FROM + 60
		GameState.money = 100000
		var opts: Array = FR.evening_options()
		var want_eve := rng.randf() < 0.4 if fav == "" else true
		if want_eve and not opts.is_empty():
			var ec: Array = opts.map(func(o): return [str(o.npc), "eve", ""])
			var ep: Array = _weighted(ec, rng, fav)
			if not ep.is_empty():
				var ev := FR.visit_preview(str(ep[0]), "", true)
				if not ev.is_empty():
					FR.commit_visit(ev)
					ne += 1
		for npc in FR.friends():
			var t := FR.tier(str(npc))
			for k in range(0, t + 1):
				if reached[npc][k] < 0:
					reached[npc][k] = d
	var end := {}
	for npc in FR.friends():
		end[npc] = FR.tier(str(npc))
	return {"reached": reached, "end": end, "visits": nv, "evenings": ne}

## Picks from [[npc, ...]] weighted 1 + tier (the warmer, the likelier); a devoted player only ever picks
## their friend ([] if they're not there).
func _weighted(c: Array, rng: RandomNumberGenerator, fav: String) -> Array:
	if fav != "":
		for x in c:
			if str(x[0]) == fav:
				return x
		return []
	var tot := 0.0
	for x in c:
		tot += 1.0 + maxf(0.0, FR.tier(str(x[0])))
	var r := rng.randf() * tot
	for x in c:
		r -= 1.0 + maxf(0.0, FR.tier(str(x[0])))
		if r <= 0.0:
			return x
	return c[-1]

func _print(title: String, s: Dictionary) -> void:
	print(title + " (%d day visits, %d evenings)" % [int(s.visits), int(s.evenings)])
	for npc in FR.friends():
		print("  %-8s %s  -> %s (%d pts)" % [npc, str(s.reached[npc]), FR.tier_name(str(npc), int(s.end[npc])), FR.points(str(npc))])

func pacing() -> void:
	var avg := season("average")
	_print("rw13 pacing (average season with visits): day each tier is reached [Acq, Friendly, Friend, Close, Kindred]", avg)
	var kindred: Array = FR.friends().filter(func(n): return int(avg.end[n]) >= 4)
	check(kindred.size() >= 1 and kindred.size() <= 2, "one or two Kindred spirits by the end of the season (%s)" % str(kindred))
	for n in kindred:
		var kd := int(avg.reached[n][4])
		check(kd >= 57 and kd <= 84, "%s Kindred in weeks 9-12 (day %d)" % [n, kd])
	for n in FR.friends():
		check(int(avg.reached[n][4]) < 0 or int(avg.reached[n][4]) > 42, "%s: nobody maxed by mid-season" % n)
		var fd := int(avg.reached[n][2])
		check(fd < 0 or fd >= 15, "%s: no one's a Friend in the first two weeks (day %d)" % [n, fd])
	var at_friend: Array = FR.friends().filter(func(n): return int(avg.end[n]) >= 2)
	check(at_friend.size() >= 4, "most friends at Friend or closer by the end (%s)" % str(at_friend))
	check(int(avg.visits) >= 25 and int(avg.evenings) >= 12, "the average player does visit (%d / %d)" % [int(avg.visits), int(avg.evenings)])
	# every friend's Close and Kindred scenes are there for a player devoted to them, inside the season,
	# and devotion still takes most of it (not Kindred by mid-season)
	for fav in FR.friends():
		var dv := season("devoted:" + str(fav))
		print("rw13 pacing devoted:%-8s %s reached %s  (%d day visits, %d evenings; others end %s)" % [fav, fav, str(dv.reached[fav]),
			int(dv.visits), int(dv.evenings), ", ".join(FR.friends().filter(func(n): return n != fav).map(func(n): return "%s %d" % [n, int(dv.end[n])]))])
		var cd := int(dv.reached[fav][3])
		var kd := int(dv.reached[fav][4])
		check(cd > 0, "devoted:%s: Close friend inside the season (day %d)" % [fav, cd])
		check(kd > 0 and kd <= 80, "devoted:%s: Kindred inside the season, with days to spare for its scenes (day %d)" % [fav, kd])
		check(kd < 0 or kd > 42, "devoted:%s: even devoted, not Kindred by mid-season (day %d)" % [fav, kd])
