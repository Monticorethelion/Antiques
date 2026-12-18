extends "res://tools/test_base.gd"
## Rework step 15: provenance chapters (autoload/chapters.gd, data/chapters.json, data/story/rw15_chapters.vn),
## piloted with Ike's "Four Minutes Fast".
## - data: every chapter has an id, a title, an object, a scene that exists, parses, moves no rel, has a real
##   choice and some length; spots are Ike's; held / given items exist (with art); the scenes the gates
##   name exist; the evening scene with the drugstore clock waits for nothing it contradicts
## - gating: met, tier, the visit scene first (seen), order (an earlier chapter untold), days after the last
##   one, the object (held, mended, off the bench), the spot (day visit out back vs the evening back room);
##   status (locked / waiting / ready / done) and the People page's Story rows for each
## - playing: a ready chapter takes the visit's place (FR.visit_preview), its warmth on top of the visit's
##   (FR.add, never rel), the scene isn't booked as a visit scene, "Lately" names it, choice defaults
## - results: hints the story told (never chatted again), the clock into your stock for chapter 4 (stopped,
##   grimy), the clock back to Ike, the framed menu a keepsake, the About line by your choice
## - the provenance object: not for sale or gifting (booth, Dot, Swapline, Founders' Day, Vivian's stake,
##   collector calls, set aside), but the workshop can mend it
## - save / load mid-arc, a lost clock comes back on load, old saves (step 14) load with nothing told
## - end to end: all four chapters through the real VN (choices picked), the slip's / ledger's wording, the
##   toast, the Story page; the ending's line about the clock
## - pacing: rw14's seasons (with the clock mended the day after; chapters taken in place and in the evening
##   when their letter / tag shows) for Ike: average, devoted and greedy; nobody Kindred before day 42; an
##   average player hears all four chapters in the season (weeks 10-12)
## Round 2 (review r1): the spine (Emil alive at Linden Court, no death / spring / shame / unposted letter;
## the glasses line agrees with w7), the engine for steps 16-18 (how: visit / chat in place / enter on
## arrival; seen met once the tier has passed it; the held object strictly by held_for, a bought copy never
## stands in or gets taken; choice flags cleared before a replay; the scene's chi_* flags from the mend),
## a keepsake comes clean and appraised, a chapter visit asks no gift, partial ending lines, the close-up
## cards pin only physical facts, the c3 "alone" branch has its own supper (the phone)

const FR := preload("res://autoload/friendship.gd")
const CH := preload("res://autoload/chapters.gd")
const GF := preload("res://autoload/gifts.gd")
const VNP := preload("res://vn/vn_parser.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const SW := preload("res://scenes/booth/swapline_market.gd")
const VH := preload("res://autoload/vivian_hunt.gd")
const FD := preload("res://scenes/hub/founders_day.gd")
const Visits := preload("res://scenes/hub/visits.gd")
const RW14 := preload("res://tests/rw14_gifts_test.gd")

## Story close-ups seen while driving the VN (piece_reveal kinds).
var reveals: Array = []
var rng := RandomNumberGenerator.new()

func run() -> void:
	GameState.autosave_enabled = false
	data_ok()
	gating()
	playing()
	engine()
	held_object()
	save_load()
	old_saves()
	await end_to_end()
	pacing()
	GameState.autosave_enabled = true

## A fresh game on day d at hh:00, Ike met, at story rel `rel` (tier: rel 5 = Friend, 9 = Close).
func fresh(d := 10, hh := 15, rel := 5) -> void:
	GameState.new_game()
	GameState.day = d
	GameState.minute = hh * 60
	GameState.flags["p6_met_ike"] = true
	# rw16 round 2: the story's set pieces are behind us (the story-day guard would hold a chapter on a day
	# one of them is still waiting; story_guard() in rw16_cast_chapters_test.gd covers that)
	for b in ["ch2_marisol_sale", "w6_vivian_june", "w7_teapot_hunt"]:
		GameState.flags["beat_" + b] = true
	GameState.relationships["ike"] = rel
	FR.reset_best()
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false

## The first day >= d that's one of these weekdays ("Mon".."Sun").
func day_on(d: int, wds: Array) -> int:
	for k in 14:
		if wds.has(FR.WD[GameState.weekday_index(d + k)]):
			return d + k
	return d

func seen(npc: String, label: String) -> void:
	var e := FR.entry(npc)
	if typeof(e.get("vis_seen", null)) != TYPE_DICTIONARY:
		e["vis_seen"] = {}
	(e["vis_seen"] as Dictionary)[label] = GameState.day

func ch(id: String) -> Dictionary:
	return CH.find(id)

## Mark Ike's chapters up to n told (on day d).
func told_to(n: int, d := 20) -> void:
	for i in range(1, n + 1):
		GameState.flags["ch_ike_%d" % i] = d

## Sit with Ike out back (a day visit at the thrift) and book it, without the VN. Returns the commit.
func sit_back() -> Dictionary:
	var v := FR.visit_preview("ike", "venue_thrift")
	if v.is_empty():
		return {}
	var r := FR.commit_visit(v)
	r.merge(v)
	return r

func eve() -> Dictionary:
	var v := FR.visit_preview("ike", "", true)
	if v.is_empty():
		return {}
	var r := FR.commit_visit(v)
	r.merge(v)
	return r

## Moves to the next afternoon Ike's sorting out back (Mon/Wed/Thu/Sat/Sun), at least `gap` days on.
func next_back(gap := 1) -> void:
	GameState.day = day_on(GameState.day + gap, ["Mon", "Wed", "Thu", "Sat", "Sun"])
	GameState.minute = 15 * 60
	FR.entry("ike")["visit_day"] = -1
	GameState.friendship.erase("eve")

## Moves to the next Monday or Thursday at 5 PM (Ike's evenings), at least `gap` days on.
func next_eve(gap := 1) -> void:
	GameState.day = day_on(GameState.day + gap, ["Mon", "Thu"])
	GameState.minute = FR.EVE_FROM + 30
	GameState.money = 5000
	GameState.friendship.erase("eve")

# =============================================================================================
func data_ok() -> void:
	var d := CH.defs()
	check(d.get("friends", {}).has("ike"), "chapters.json has Ike's arc")
	check(CH.friends().has("ike") and CH.friends().size() == 7, "Ike's arc and, since step 16, everyone else's")
	var parsed: Dictionary = VNP.parse(FileAccess.get_file_as_string("res://data/story/rw15_chapters.vn"))
	eq((parsed.get("errors", []) as Array).size(), 0, "rw15_chapters.vn parses clean %s" % str(parsed.get("errors", [])))
	for c in parsed.cmds:
		check(str(c.get("t", "")) != "rel", "chapter scenes never move rel (warmth is CH.complete's)")
	var src := FileAccess.get_file_as_string("res://data/story/rw15_chapters.vn")
	var ids: Array = []
	var ike := FR.def("ike")
	var spots: Array = (ike.get("spots", {}) as Dictionary).keys()
	for ev in ike.get("evening", []):
		spots.append(str(ev.spot))
	var labels13: Dictionary = VNP.parse(FileAccess.get_file_as_string("res://data/story/rw13_visits.vn")).labels
	var n := 0
	for c in CH.chapters("ike"):
		n += 1
		check(not ids.has(str(c.id)), "chapter ids are unique (%s)" % c.id)
		ids.append(str(c.id))
		eq(int(c.n), n, "%s is chapter %d" % [c.id, n])
		for k in ["title", "object", "label", "where"]:
			check(str(c.get(k, "")) != "", "%s has a %s" % [c.id, k])
		check(parsed.labels.has(str(c.label)), "%s: scene %s exists" % [c.id, c.label])
		for s in c.get("at", []):
			check(spots.has(str(s)), "%s plays at one of Ike's spots (%s)" % [c.id, s])
		for l in c.get("seen", []):
			check(labels13.has(str(l)), "%s waits for a visit scene that exists (%s)" % [c.id, l])
		var res: Dictionary = c.get("results", {})
		check(int(res.get("warm", 0)) > 0 and int(res.get("warm", 0)) <= 10, "%s: a little warmth (%d)" % [c.id, int(res.get("warm", 0))])
		check(CH.pick_text(res.get("done", "")) != "", "%s: a Story line once told" % c.id)
		for k in ["hold", "give"]:
			if res.has(k):
				var iid := str(res[k].id)
				check(not ItemDB.get_def(iid).is_empty(), "%s: %s item %s exists" % [c.id, k, iid])
				check(ItemDB.art(iid) != null, "%s: %s has art" % [c.id, iid])
				check(ItemDB.get_def(iid).get("loot", true) == false, "%s never rolls as loot" % iid)
		# a real choice and some length: count lines and choices from its label to the next chapter's
		var from := src.find("label %s\n" % c.label)
		var to := src.find("\nlabel ike_c", from + 10)
		var body := src.substr(from, (to - from) if to > 0 else -1)
		var says := 0
		for ln in body.split("\n"):
			var t := ln.strip_edges()
			if t.begins_with("\"") or t.begins_with("ike") or t.begins_with("you:"):
				says += 1
		check(body.find("\nchoice ") >= 0, "%s has a choice" % c.id)
		check(says >= 30, "%s is a scene of some length (%d lines)" % [c.id, says])
	eq(n, 4, "Ike's arc is four chapters")
	var PR = load("res://scenes/hub/piece_reveal.gd")
	for c in parsed.cmds:
		if str(c.get("t", "")) == "call" and str(c.get("name", "")) == "show_piece":
			check(PR.KINDS.has(str(c.args[0])), "close-up %s exists" % str(c.args[0]))
	# the choices matter: each sets a flag that a later chapter, the Story line, the About line or the ending reads
	var later := src + FileAccess.get_file_as_string("res://data/chapters.json") + FileAccess.get_file_as_string("res://data/story/ending.vn")
	for f in ["ike_c1_asked", "ike_c2_his", "ike_c3_supper", "ike_clock_fast", "ike_clock_true"]:
		check(later.count(f) >= 3, "the choice flag %s is read later (%d uses)" % [f, later.count(f)])
	# order of facts: the drugstore-clock evening (the galley clock "went with her") only before chapter 3
	# (when Emil brings it)
	for ev in ike.get("evenings", []):
		if str(ev.label) == "ike_e3":
			eq(str(ev.get("flag", "")), "!ch_ike_3", "ike_e3 waits for nothing and stops once Emil brings the clock (chapter 3)")
	# the spine (review 1): Emil is alive and moved; nothing here mirrors Kessler / Rosalind (an old man
	# dead in the spring, a clearance, a thing kept out of shame, a letter from the dead)
	var low := ""
	for ln in src.split("\n"):
		if not ln.strip_edges().begins_with("#"):
			low += ln.to_lower() + "\n"
	for w in ["died", "in the spring", "ashamed", "shame", "letter", "funeral", "passed away", "estate", "clearance", "gone now"]:
		var rx := RegEx.create_from_string("\\b%s\\b" % w)
		check(rx.search(low) == null, "the arc's scenes never say '%s'" % w)
	check(src.find("Linden Court") >= 0 and src.find("emil:") >= 0, "Emil is alive: at Linden Court, and he speaks")
	check(src.find("emil:") > src.find("label ike_c3") and src.find("emil:") < src.find("label ike_c4"), "...first in chapter 3, in person")
	check(src.find("never once seen him") < 0, "chapter 1 doesn't claim Ike never puts his glasses on (w7 has him do it)")
	check(src.find("the way he does for small print") >= 0, "...it agrees with w7 (glasses down for small print)")
	# narrator restraint (review 15): no summing-up lines; "the best it could be" once, in chapter 4
	for w in ["He doesn't have to.", "Most things that matter", "it turns out", "you suspect"]:
		check(src.find(w) < 0, "no over-reaching narrator line (%s)" % w)
	eq(src.count("the best it could be"), 1, "'the best it could be' once")
	check(src.find("the best it could be") > src.find("label ike_c4"), "...in chapter 4")
	for k in ["Christmas, for forty", "Card's the thing that remembers it", "properly. Once.", "pillowcase", "gimbals", "Four minutes fast", "ruler line"]:
		check(src.to_lower().find(k.to_lower()) >= 0, "kept: %s" % k)
	check(Palette.cast.has("emil") and Palette.cast.has("nora"), "Emil and Nora are in the cast (they speak)")
	# the close-up cards pin only what's on the object (review 7)
	var PRK: Dictionary = load("res://scenes/hub/piece_reveal.gd").KINDS
	for k in ["ike_menu", "ike_photo", "ike_clock", "ike_menu_framed"]:
		var card := str(PRK[k].note) + " " + str(PRK[k].sub) + " " + str(PRK[k].title)
		for w in ["Best Christmas", "His hand", "— E.", "— Nora", "— Ike", "Marguerite's Galley", "wound this", "properly"]:
			check(card.find(w) < 0, "%s's card doesn't tell the scene's lines first (%s)" % [k, w])
	var e3 := FileAccess.get_file_as_string("res://data/story/rw13_visits.vn")
	e3 = e3.substr(e3.find("label ike_e3"), 900)
	check(e3.find("four minutes fast") >= 0 and e3.find("ten minutes") < 0, "the evening's clock runs four minutes fast, as his chat says")
	# the "alone" branch has its own supper (review 3): chapter 4's opening and the phone, the offer and wait
	var c4 := src.substr(src.find("label ike_c4"))
	check(c4.find("if flag:ike_c3_supper -> c4_table") >= 0, "chapter 4 opens by chapter 3's choice")
	check(c4.find("Linden Court? Room nine") >= 0, "...alone: he phones Emil and holds the receiver to the clock")
	check(c4.find("if flag:chi_mend_rough") >= 0 and c4.find("if flag:chi_mend_pro") >= 0 and c4.find("if flag:chi_clean") >= 0, "chapter 4 tells how the clock was mended and cleaned (review 8)")
	check(CH.pick_text(ch("ike_4").offer).find("Emil") < 0, "the offer for the alone branch doesn't promise Emil")
	check(not GameState.is_keepsake({"id": "marguerite_clock"}), "the clock isn't a keepsake (it goes back to him)")
	check(GameState.is_keepsake({"id": "marguerite_menu"}), "the menu is a keepsake")

# =============================================================================================
func gating() -> void:
	fresh(10, 15, 3)
	GameState.day = day_on(10, ["Mon"])
	var c1 := ch("ike_1")
	eq(CH.status("ike"), "locked", "Friendly: chapter 1 isn't close yet")
	check(CH.unmet("ike", c1).has("tier"), "...it wants Friend")
	eq(CH.story_rows("ike")[0].title, "", "the Story section hides the title until we're close")
	check(str(CH.story_rows("ike")[0].text).find("once we're closer") >= 0, "...and says so")
	GameState.flags.erase("p6_met_ike")
	check(CH.unmet("ike", c1).has("met"), "not met: not ready")
	GameState.flags["p6_met_ike"] = true
	GameState.relationships["ike"] = 5
	eq(FR.tier("ike"), 2, "story rel 5: Friend")
	check(CH.unmet("ike", c1).has("seen"), "Friend, but his tier-2 visit scene comes first")
	eq(CH.status("ike"), "locked", "...still locked")
	check(str(CH.story_rows("ike")[0].text).find("next time we sit") >= 0, "...and the Story row says so, not 'once we're closer' (%s)" % CH.story_rows("ike")[0].text)
	var v := FR.visit_preview("ike", "venue_thrift")
	eq(str(v.get("chapter", "")), "", "the visit plays his tier scene, not the chapter")
	eq(str(v.get("label", "")), "ike_d2", "...ike_d2")
	# review 4: seen counts as met once his tier has passed the chapter's (those scenes aren't offered then)
	GameState.relationships["ike"] = 9
	eq(FR.tier("ike"), 3, "Close")
	check(not CH.unmet("ike", c1).has("seen"), "Close: chapter 1 no longer waits for a Friend scene he'll never offer")
	eq(CH.status("ike"), "ready", "...it's ready")
	GameState.relationships["ike"] = 5
	seen("ike", "ike_d2")
	eq(CH.status("ike"), "ready", "after ike_d2: chapter 1 is ready")
	check(not c1.has("day"), "no day gate (review 18: it was a no-op)")
	eq(CH.story_rows("ike")[0].state, "ready", "Story row: ready")
	check(str(CH.story_rows("ike")[0].text).begins_with("Something's on Ike's mind"), "Story row: something's on his mind")
	eq(CH.story_rows("ike")[0].title, "Christmas, for Forty", "...with its title")
	# where: out back (Mon pm) as a visit; at the till (a morning) in place, from the chat slip
	GameState.minute = 10 * 60
	check(not CH.ready_here("ike", "venue_thrift"), "in the morning he's at the till: no visit")
	eq(str(CH.in_place("ike", "venue_thrift").get("id", "")), "ike_1", "...but chapter 1 can be told in place, at the till")
	eq(CH.in_place_at("venue_thrift"), ["ike"], "in_place_at lists him")
	check(CH.in_place("ike", "venue_antique").is_empty(), "never where he isn't")
	GameState.minute = 15 * 60
	check(CH.ready_here("ike", "venue_thrift"), "Monday afternoon out back: ready as a visit")
	check(FR.visit_note("ike").begins_with("a chapter of his story"), "the slip's visit note says so (%s)" % FR.visit_note("ike"))
	# a rack day (Tue / Fri) he's at the till all day: no visit, but in place
	GameState.day = day_on(GameState.day, ["Tue"])
	check(not CH.ready_here("ike", "venue_thrift"), "rack day: no visit")
	check(not CH.in_place("ike", "venue_thrift").is_empty(), "...but the till works in place")
	GameState.minute = GameState.DAY_END - 30
	check(CH.in_place("ike", "venue_thrift").is_empty(), "not with no time left today")
	GameState.minute = 15 * 60
	# order: chapter 2 never before chapter 1, whatever else holds
	GameState.relationships["ike"] = 9
	check(CH.unmet("ike", ch("ike_2")).has("order"), "chapter 2 waits for chapter 1")
	eq(str(CH.current("ike").id), "ike_1", "the current chapter is still 1")
	check(ch("ike_4").get("how", []) == ["visit"] and ch("ike_4").at == ["backroom"], "chapter 4 is supper: an evening visit only")
	# the evening works too (Mon / Thu back room)
	next_eve(0)
	check(CH.ready_tonight("ike"), "tonight's soup can be chapter 1 too")
	var ev := FR.visit_preview("ike", "", true)
	eq(str(ev.get("chapter", "")), "ike_1", "the evening visit plays chapter 1")
	eq(str(ev.get("script", "")), "rw15_chapters", "...from rw15_chapters.vn")
	check(FR.visit_note("ike", true).begins_with("a chapter of his story"), "the evening note says so")
	# never two of his chapters on one day
	CH.complete("ike", "ike_1")
	var c2 := ch("ike_2")
	c2["after"] = 0
	check(CH.unmet("ike", c2).has("after"), "never two chapters on one day, even with no wait")
	c2["after"] = 3

# =============================================================================================
func playing() -> void:
	fresh(10, 15, 5)
	seen("ike", "ike_d2")
	next_back(0)
	var rel0 := int(GameState.relationships.get("ike", 0))
	var w0 := FR.warmth("ike")
	var r := sit_back()
	eq(str(r.get("chapter", "")), "ike_1", "a ready chapter takes the visit's place")
	check(CH.is_done("ike_1"), "chapter 1 is told")
	eq(CH.done_day("ike_1"), GameState.day, "flags.ch_ike_1 = the day")
	eq(int(GameState.relationships.get("ike", 0)), rel0, "rel() never moves")
	var vp := int(FR.def("ike").visit_pts)
	eq(FR.warmth("ike") - w0, vp + 4, "the visit's warmth plus the chapter's 4")
	eq(int(r.points), vp + 4, "commit_visit reports both")
	check(not (FR.entry("ike").get("vis_seen", {}) as Dictionary).has("ike_c1"), "a chapter isn't booked as a visit scene")
	check(FR.perk_today("ike"), "his small turn still stands")
	check(GameState.flag("ike_c1_quiet"), "no choice made (no VN): the default outcome")
	var h: Dictionary = FR.history("ike")[-1]
	eq(FR.why_label(h), "Christmas, for Forty", "Lately names the chapter")
	eq(CH.complete("ike", "ike_1"), {}, "a chapter is told once")
	eq(CH.complete("dot", "ike_2"), {}, "never someone else's")
	# chapter 2: Close, three days on (no visit scene to wait for: it can come at the till)
	eq(CH.status("ike"), "locked", "chapter 2: not Close yet")
	GameState.relationships["ike"] = 9
	check(CH.unmet("ike", ch("ike_2")).has("after"), "a few days after chapter 1")
	eq(CH.story_rows("ike")[1].state, "waiting", "Story row 2 waits on the days")
	eq(str(CH.story_rows("ike")[1].title), "The Coat with Anchor Buttons", "...under its title")
	next_back(3)
	eq(CH.status("ike"), "ready", "three days on: chapter 2 is ready")
	r = sit_back()
	eq(str(r.get("chapter", "")), "ike_2", "chapter 2 plays")
	check(FR.is_known("ike", {"id": "ike_clock"}), "the story told his galley-clock hint: written in")
	# the drugstore-clock evening ("went with her") still plays until Emil brings the clock (chapter 3)
	var vs: Dictionary = FR.entry("ike")["vis_seen"]
	vs.erase("ike_e3")
	for l in ["ike_e0", "ike_e2"]:
		vs[l] = 1
	eq(str(FR._pick_scene("ike", true, "backroom").get("label", "")), "ike_e3", "after chapter 2 the drugstore-clock evening can still come (he doesn't know yet)")
	GameState.flags["ch_ike_3"] = GameState.day
	check(str(FR._pick_scene("ike", true, "backroom").get("label", "")) != "ike_e3", "after chapter 3, never 'the clock went with her'")
	GameState.flags.erase("ch_ike_3")
	# chapter 3: three days after 2; Emil brings the clock
	var d2 := GameState.day
	GameState.day = d2 + 2
	check(CH.unmet("ike", ch("ike_3")).has("after"), "chapter 3 waits a few days")
	check(str(CH.story_rows("ike")[2].text).find("Two till four") >= 0, "...and the Story row says why (%s)" % CH.story_rows("ike")[2].text)
	GameState.day = CH.done_day("ike_2") + 3
	next_back(0)
	r = sit_back()
	eq(str(r.get("chapter", "")), "ike_3", "chapter 3 plays")
	var clock := CH.held_for("ike_4")
	check(not clock.is_empty(), "the galley clock is in your stock")
	eq(str(clock.get("id", "")), "marguerite_clock", "...the Marguerite's clock")
	eq(int(clock.condition), 30, "...stopped (condition 30)")
	check(not bool(clock.get("repaired", false)), "...not mended")
	check(str(clock.get("provenance", "")).find("Linden Court") >= 0, "...with its provenance (the move to Linden Court)")
	check(bool(clock.get("story", false)), "...a story piece")
	# chapter 4: the clock, mended, at supper (evenings only)
	eq(CH.status("ike"), "waiting", "chapter 4 waits")
	check(CH.unmet("ike", ch("ike_4")).has("item"), "...for the clock to be mended")
	check(str(CH.story_rows("ike")[3].text).find("Repair") >= 0, "the Story row says: Repair, at the workshop bench")
	# review 13: a copy you bought never stands in for the clock Emil brought
	var copy := ItemDB.make_instance("marguerite_clock", "thrift", rng, 0.3)
	copy["repaired"] = true
	copy["condition"] = 95
	GameState.add_item(copy)
	check(CH.unmet("ike", ch("ike_4")).has("item"), "a mended copy doesn't stand in (held_for only)")
	clock["repaired"] = true
	clock["condition"] = 88
	GameState.workshop_jobs.append({"uid": str(clock.uid), "kind": "repair", "done_at_abs_minute": GameState.abs_minute() + 600})
	check(CH.unmet("ike", ch("ike_4")).has("bench"), "mended but curing on the bench: not yet")
	check(str(CH.story_rows("ike")[3].text).find("bench") >= 0, "...the Story row says it's on the bench")
	GameState.workshop_jobs.clear()
	next_back(1)
	eq(CH.status("ike"), "ready", "off the bench: chapter 4 is ready")
	var dv := FR.visit_preview("ike", "venue_thrift")
	eq(str(dv.get("chapter", "")), "", "but not on a day visit out back: it's supper")
	check(not CH.ready_here("ike", "venue_thrift"), "...no letter on his cameo there")
	check(CH.in_place("ike", "venue_thrift").is_empty(), "...nor in place")
	next_eve(0)
	check(CH.ready_tonight("ike"), "Monday / Thursday evening: it's tonight")
	var keep0 := GameState.inventory.filter(func(x): return GameState.is_keepsake(x)).size()
	r = eve()
	eq(str(r.get("chapter", "")), "ike_4", "chapter 4 plays as the evening")
	check(GameState.get_item(str(clock.uid)).is_empty(), "the clock Emil brought went back to Ike")
	check(not GameState.get_item(str(copy.uid)).is_empty(), "...and the copy you bought is still yours (review 13)")
	var menu := GameState._find_by_id("marguerite_menu")
	check(not menu.is_empty(), "the framed menu is yours")
	check(GameState.is_keepsake(menu), "...a keepsake")
	check(GameState.not_for_sale(menu), "...not for sale")
	# review 9: it comes as he gives it: clean, whole, appraised
	eq(int(menu.get("dirt", -1)), 0, "...clean")
	check(int(menu.get("condition", 0)) >= 95, "...whole (%d)" % int(menu.get("condition", 0)))
	check(bool(menu.get("appraised", false)) and int(menu.get("est_high", 0)) > 0, "...appraised")
	eq(GameState.inventory.filter(func(x): return GameState.is_keepsake(x)).size(), keep0 + 1, "one more keepsake")
	check(CH.finished("ike"), "Ike's story is told")
	eq(CH.status("ike"), "done", "status done")
	check(GameState.flag("ike_clock_fast"), "no choice (no VN): the clock runs four minutes fast")
	eq(CH.bio_lines("ike").size(), 2, "two lasting About lines (Emil, the clock)")
	check(str(CH.bio_lines("ike")[0]).find("Linden Court") >= 0, "...Emil: Sundays at Linden Court (alone, the default) (%s)" % CH.bio_lines("ike")[0])
	check(str(CH.bio_lines("ike")[1]).find("four minutes fast") >= 0, "...the clock four minutes fast over his hotplate")
	GameState.flags.erase("ike_clock_fast")
	GameState.flags["ike_clock_true"] = 1
	check(str(CH.bio_lines("ike")[1]).find("right time") >= 0, "set true: the About line says the right time")
	eq(CH.story_rows("ike").size(), 4, "the Story section lists all four")
	check(CH.story_rows("ike").all(func(x): return str(x.state) == "done"), "...all told")
	check(str(CH.story_rows("ike")[3].text).find("right time") >= 0, "the last Story line follows your choice")
	check(str(CH.story_rows("ike")[3].text).find("phone") >= 0, "...and chapter 3's: alone, he phoned Emil")
	next_eve(1)
	var pv2 := FR.visit_preview("ike", "", true)
	eq(str(pv2.get("chapter", "")), "", "no chapter after the last")

# =============================================================================================
## Round 2 engine (for steps 16-18): prep / unprep, the chi_* mend flags, strict take, an "enter" chapter.
func engine() -> void:
	fresh(30, 15, 9)
	told_to(3, 26)
	GameState.flags["ike_c3_supper"] = 1
	var c4 := ch("ike_4")
	var clock := CH._hold(ch("ike_3").results.hold)
	# review 11: a background autosave mid-scene, then a replay: both answers set -> cleared before it plays
	GameState.flags["ike_clock_fast"] = 1
	GameState.flags["ike_clock_true"] = 1
	CH.prep("ike", c4, true, "backroom")
	check(not GameState.flags.has("ike_clock_fast") and not GameState.flags.has("ike_clock_true"), "prep clears the chapter's own choice flags")
	check(GameState.flag("ike_c3_supper"), "...not an earlier chapter's")
	eq(int(GameState.flags.get("chap_eve", -1)), 1, "chap_eve set for an evening")
	eq(str(GameState.flags.get("chap_spot", "")), "backroom", "chap_spot set")
	eq(int(GameState.flags.get("chi_mend_rough", -1)), 0, "an unmended clock isn't a rough job")
	CH.unprep()
	for f in CH.SCENE_FLAGS:
		check(not GameState.flags.has(f), "unprep clears %s" % f)
	# review 8: how it was mended, for the scene
	clock["repaired"] = true
	clock["repair_quality"] = 0.2
	clock["repair_botched"] = true
	clock["dirt"] = 40
	CH.prep("ike", c4, true, "backroom")
	check(GameState.flag("chi_mend_rough") and not GameState.flag("chi_mend_pro") and not GameState.flag("chi_clean"), "a botch, still grimy: rough, not clean")
	clock["repair_botched"] = false
	clock["repair_quality"] = 0.93
	clock["repair_pro"] = true
	clock["dirt"] = 4
	CH.prep("ike", c4, true, "backroom")
	check(GameState.flag("chi_mend_pro") and GameState.flag("chi_mend_fine") and GameState.flag("chi_clean") and not GameState.flag("chi_mend_rough"), "the restorer's job, cleaned: pro, fine, clean")
	clock["repair_pro"] = false
	clock["repair_quality"] = 0.8
	CH.prep("ike", c4, true, "backroom")
	check(GameState.flag("chi_mend_fine") and not GameState.flag("chi_mend_pro"), "your own good job: fine")
	CH.unprep()
	# the workshop records how it went
	var src := FileAccess.get_file_as_string("res://scenes/workshop/workshop.gd")
	check(src.find("inst[\"repair_pro\"]") >= 0 and src.find("inst[\"repair_botched\"]") >= 0, "the workshop records a restorer's job and a botch on the piece")
	# review 13: take only the held instance (a copy stays)
	var copy := ItemDB.make_instance("marguerite_clock", "thrift", rng, 0.3)
	GameState.add_item(copy)
	CH.complete("ike", "ike_4")
	check(GameState.get_item(str(clock.uid)).is_empty(), "the held clock went back")
	check(not GameState.get_item(str(copy.uid)).is_empty(), "the copy stayed")
	# an "enter" chapter (steps 16-18: Gus at the auction): a test arc injected for the run
	var saved: Dictionary = CH.defs().duplicate(true)
	CH.defs().friends["gus"] = {"arc": "Test", "pron": "his", "chapters": [{"id": "gus_t1", "n": 1, "title": "Test", "label": "ike_c1",
		"at": [], "how": ["enter"], "tier": 0, "mins": 30, "results": {"warm": 3, "toast": "t"}}]}
	GameState.flags["p5_met_gus"] = true
	GameState.relationships["gus"] = 1
	var auct_day := -1
	for k in 14:
		GameState.day = 40 + k
		GameState.minute = 10 * 60
		if FR.here("gus", "venue_auction") and CH.story_day() == "":
			auct_day = GameState.day
			break
	check(auct_day > 0, "a day Gus is at the auction (%d)" % auct_day)
	var en := CH.entering("venue_auction")
	eq(str(en.get("npc", "")), "gus", "an 'enter' chapter is found where he is, as you arrive")
	check(CH.in_place("gus", "venue_auction").is_empty(), "...it isn't a chat-slip chapter")
	eq(str(FR.visit_preview("gus", "venue_auction").get("chapter", "")), "", "...nor a visit")
	check(CH.entering("venue_thrift").is_empty(), "not where he isn't")
	var w0 := FR.warmth("gus")
	var m0 := GameState.minute
	CH.complete("gus", "gus_t1")
	eq(FR.warmth("gus") - w0, 3, "its warmth via FR.add")
	check(CH.entering("venue_auction").is_empty(), "told once")
	CH._data = saved
	check(not CH.arc("gus").chapters.any(func(c): return str(c.id) == "gus_t1"), "(test arc removed)")
	GameState.minute = m0

# =============================================================================================
func held_object() -> void:
	fresh(30, 15, 9)
	for id in ["ike_1", "ike_2"]:
		GameState.flags["ch_" + id] = 20
	seen("ike", "ike_d3")
	GameState.day = 30
	var c := CH.complete("ike", "ike_3")
	var clock: Dictionary = c.get("hold", {})
	check(not clock.is_empty(), "chapter 3 hands you the clock")
	clock = GameState.get_item(str(clock.uid))
	check(GameState.is_chapter_held(clock), "held for chapter 4")
	check(GameState.not_for_sale(clock), "not for sale")
	check(GF.block_reason(clock).find("goes back to him") >= 0, "not a gift: %s" % GF.block_reason(clock))
	check(GF.can_set_aside(clock, "dot") != "", "can't be set aside for anyone")
	check(SW.can_list(clock).find("goes back to") >= 0, "Swapline won't list it (%s)" % SW.can_list(clock))
	check(not FD._showable(clock), "not in the Founders' Day case")
	check(not VH.stake_candidates().has(clock), "not a stake for Vivian")
	check(DM.held_back().has(str(clock.uid)) or not DM.sellable().has(str(clock.uid)), "Dot won't sell it")
	BL.ensure_booth()
	GameState.booth[0] = str(clock.uid)
	check(not BL.booth_uids().has(str(clock.uid)), "a stale slot naming it never puts it on sale")
	var bp: Dictionary = GameState._buyer_pick(ItemDB.CATEGORIES.duplicate())
	check(str(bp.get("uid", "")) != str(clock.uid), "a collector's call never picks it")
	GameState.save_game(7)
	check(GameState.load_game(7), "loads")
	check(BL.slot_of(str(clock.uid)) < 0, "a loaded game takes it off the shelf")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))
	# the workshop can mend it (the repair isn't blocked for a story piece)
	var WSc = load("res://scenes/workshop/ws_common.gd")
	eq(str(WSc.material(GameState.get_item(str(clock.uid)))), "metal", "a brass clock: metal at the bench")
	check(int(GameState.get_item(str(clock.uid)).condition) < 95, "there's something to repair")
	# once told, the menu is a keepsake and the clock is gone: nothing held any more
	GameState.get_item(str(clock.uid))["repaired"] = true
	GameState.day = 32
	CH.complete("ike", "ike_4")
	check(GameState.inventory.all(func(x): return not GameState.is_chapter_held(x)), "nothing held once the arc is told")

# =============================================================================================
func save_load() -> void:
	fresh(30, 15, 9)
	GameState.flags["ch_ike_1"] = 22
	GameState.flags["ch_ike_2"] = 26
	GameState.flags["ike_c3_supper"] = 1
	GameState.day = 30
	CH.complete("ike", "ike_3")
	var clock := CH.held_for("ike_4")
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "loads mid-arc")
	eq(CH.told("ike"), 3, "three chapters told")
	eq(CH.done_day("ike_2"), 26, "...with their days")
	check(GameState.flag("ike_c3_supper"), "the choices kept")
	var c2 := CH.held_for("ike_4")
	eq(str(c2.get("uid", "")), str(clock.uid), "the same clock, still held")
	check(GameState.is_chapter_held(c2), "...still not for sale")
	# a lost clock (a dev preset, a hand-edited save) comes back on load: the chapter can't be stranded
	GameState.remove_item(str(c2.uid))
	check(CH.held_for("ike_4").is_empty(), "test set-up: the clock is gone")
	GameState.save_game(7)
	check(GameState.load_game(7), "loads")
	check(not CH.held_for("ike_4").is_empty(), "the clock is handed back on load")
	eq(GameState.inventory.filter(func(x): return str(x.get("id", "")) == "marguerite_clock").size(), 1, "...once")
	check(GameState.load_game(7), "loads again")
	eq(GameState.inventory.filter(func(x): return str(x.get("id", "")) == "marguerite_clock").size(), 1, "never twice")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

func old_saves() -> void:
	fresh(40, 15, 9)
	seen("ike", "ike_e3")
	GameState.save_game(7)
	var f := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.READ)
	var raw: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	# a step 14 save: no ch_ flags, nothing held
	for k in raw.flags.keys():
		if str(k).begins_with("ch_"):
			raw.flags.erase(k)
	var w := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	w.store_string(JSON.stringify(raw))
	w.close()
	check(GameState.load_game(7), "a step 14 save loads")
	eq(CH.told("ike"), 0, "nothing told")
	check(GameState.inventory.all(func(x): return not GameState.is_chapter_held(x)), "nothing held")
	eq(str(CH.current("ike").get("id", "")), "ike_1", "Ike's story starts at chapter 1")
	check(CH.status("ike") in ["ready", "locked"], "a status (%s)" % CH.status("ike"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

# =============================================================================================
## Taps through a VN (choice `pick` at every choice) until `done[0]`.
func _drive_vn(done: Array, pick := 0, max_steps := 500) -> void:
	for i in max_steps:
		if done[0]:
			return
		# a story close-up (call show_piece): note it, close it
		for c in tree.root.get_children():
			if c.get_script() and str(c.get_script().resource_path).ends_with("piece_reveal.gd") and not c.closing:
				if not reveals.has(str(c.kind)):
					reveals.append(str(c.kind))
				c._can_close = true
				c._close()
		if VN.active:
			if VN._choice.visible:
				VN._choice._on_pick(mini(pick, VN._choice._cards.size() - 1))
			else:
				VN._advance()
		await wait(0.04)

func _play_day(pick: int, lines: Array) -> Dictionary:
	var out := [false, {}]
	var run1 := func():
		out[1] = await Visits.play_day("ike", "venue_thrift")
		out[0] = true
	run1.call()
	await _drive_vn(out, pick)
	return out[1]

func _play_here(pick: int) -> Dictionary:
	var out := [false, {}]
	var run1 := func():
		out[1] = await Visits.play_here("ike", "venue_thrift")
		out[0] = true
	run1.call()
	await _drive_vn(out, pick)
	return out[1]

func _play_eve(pick: int) -> Dictionary:
	var out := [false, {}]
	var run1 := func():
		out[1] = await Visits.play_evening("ike")
		out[0] = true
	run1.call()
	await _drive_vn(out, pick)
	return out[1]

func _ending(lines: Array) -> void:
	GameState.flags["end_tier"] = 1
	GameState.flags["end_friend_ike"] = FR.tier("ike")
	lines.clear()
	var done := [false]
	var run_end := func():
		await VN.play("ending", "ike")
		done[0] = true
	run_end.call()
	await _drive_vn(done, 0, 400)

func end_to_end() -> void:
	fresh(8, 10, 5)
	seen("ike", "ike_d2")
	GameState.day = day_on(15, ["Tue"])
	GameState.minute = 10 * 60
	var lines: Array = []
	var cb := func(_sp, t): lines.append(str(t))
	VN.line_shown.connect(cb)
	# chapter 1, in place at the till on a rack morning (no time to sit), asking "For forty?"
	var w0 := FR.warmth("ike")
	var m0 := GameState.minute
	# (two answers left over from a replay: prep clears them before it plays)
	GameState.flags["ike_c1_asked"] = 1
	GameState.flags["ike_c1_quiet"] = 1
	var r := await _play_here(0)
	eq(str(r.get("chapter", "")), "ike_1", "chapter 1 in place at the till")
	check(GameState.flag("ike_c1_asked") and not GameState.flag("ike_c1_quiet"), "you asked: ike_c1_asked (and only that)")
	eq(FR.warmth("ike") - w0, 4, "in place: the chapter's own warmth only")
	eq(GameState.minute - m0, 60, "...and its hour")
	check(lines.any(func(t): return t.find("Linda. Till.") >= 0), "the till opening: Linda takes over")
	check(lines.any(func(t): return t.find("FOR FORTY") >= 0), "the menu card is read out")
	check(lines.any(func(t): return t.find("not today") >= 0), "his answer to the question")
	check(lines.size() >= 25, "a scene of some length (%d lines)" % lines.size())
	check(reveals.has("ike_menu"), "the menu card in close-up (its object)")
	check(str(CH.story_rows("ike")[0].text).find("I asked") >= 0, "the Story line remembers you asked")
	for f in CH.SCENE_FLAGS:
		check(not GameState.flags.has(f), "scene flag %s cleared after" % f)
	# chapter 2, a day visit out back, letting him read it himself; with a gift set aside for him, the
	# chapter has the last word (no gift asked, review 10)
	GameState.relationships["ike"] = 9
	next_back(3)
	var gift := ItemDB.make_instance("enamel_coffee_pot", "thrift", rng, 0.3)
	GameState.add_item(gift)
	GameState.get_item(str(gift.uid))["aside"] = "ike"
	lines.clear()
	r = await _play_day(1, lines)
	eq(str(r.get("chapter", "")), "ike_2", "chapter 2 through the VN")
	check(GameState.flag("ike_c2_his"), "he read it himself")
	check(lines.any(func(t): return t.find("You asked who the forty were") >= 0), "chapter 2 remembers chapter 1's question")
	check(lines.any(func(t): return t.find("WE ATE ALL OF IT") >= 0 or t.find("We ate all of it") >= 0), "the back of the photo lands")
	check(lines.any(func(t): return t.find("You're Mendel") >= 0), "Nora comes for the coat and knows him")
	check(lines.any(func(t): return t.find("Linden Court") >= 0), "...Emil's alive, at Linden Court")
	check(lines.any(func(t): return t.find("four minutes fast") >= 0), "the clock's set up in chapter 2 itself (review 16)")
	check(reveals.has("ike_photo"), "the photograph in close-up")
	check(r.get("gift", {}).is_empty() and GameState.is_set_aside(GameState.get_item(str(gift.uid))), "no gift asked after a chapter: it's still set aside")
	GameState.get_item(str(gift.uid)).erase("aside")
	# chapter 3, at the evening: asking them to supper
	GameState.day = CH.done_day("ike_2") + 3
	next_eve(0)
	lines.clear()
	r = await _play_eve(0)
	eq(str(r.get("chapter", "")), "ike_3", "chapter 3 through the evening")
	check(lines.any(func(t): return t.find("After closing") >= 0), "the evening opening")
	check(lines.any(func(t): return t.find("You got older") >= 0), "Emil, at the back door, alive")
	check(lines.any(func(t): return t.find("Read the back. Laughed") >= 0), "chapter 3 remembers he read it himself")
	check(GameState.flag("ike_c3_supper"), "Emil and Nora are coming to supper")
	check(reveals.has("ike_clock"), "the stopped clock in close-up")
	var clock := CH.held_for("ike_4")
	check(not clock.is_empty(), "the clock's in your stock")
	# mend it roughly (a botch, still grimy), then supper
	clock["repaired"] = true
	clock["condition"] = 60
	clock["repair_quality"] = 0.25
	clock["repair_botched"] = true
	next_eve(1)
	lines.clear()
	r = await _play_eve(1)
	eq(str(r.get("chapter", "")), "ike_4", "chapter 4 through the evening")
	check(lines.any(func(t): return t.find("Five places") >= 0), "the table set for five")
	check(lines.any(func(t): return t.find("Four minutes fast?") >= 0), "Emil at the table, hearing the tick")
	check(lines.any(func(t): return t.find("pale scar") >= 0), "the botched mend shows (review 8)")
	check(not lines.any(func(t): return t.find("New glass") >= 0), "...no 'new glass'")
	check(lines.any(func(t): return t.find("dull with twenty years") >= 0), "...and the uncleaned brass")
	check(lines.any(func(t): return t.find("the best it could be") >= 0), "'the best it could be', once, here")
	check(GameState.flag("ike_clock_true"), "you set it to the right time")
	check(reveals.has("ike_menu_framed"), "the framed menu in close-up")
	check(lines.any(func(t): return t.find("Right time") >= 0), "...and he says so")
	check(lines.any(func(t): return t.find("Card's the thing that remembers it") >= 0), "the card's line")
	check(not GameState._find_by_id("marguerite_menu").is_empty(), "the menu is yours")
	check(str(CH.bio_lines("ike")[1]).find("right time") >= 0, "the About line follows")
	check(str(CH.bio_lines("ike")[0]).find("Thursday supper") >= 0, "...and Emil comes to supper")
	# the ending: his line about the clock and Emil
	await _ending(lines)
	check(lines.any(func(t): return t.find("keeps the right time now") >= 0), "the ending: the clock keeps the right time")
	check(lines.any(func(t): return t.find("Emil comes down Thursdays") >= 0), "the ending: Emil comes to supper")
	eq(lines.filter(func(t): return t.find("Don't make a thing of it") >= 0).size(), 0, "the story lines don't say 'Don't make a thing of it' (review 14)")
	# the other supper: chapter 3 "alone", the restorer's mend, cleaned: the phone held up to the clock
	fresh(40, 17, 9)
	told_to(3, 30)
	GameState.flags["ike_c3_alone"] = 1
	var c2 := CH._hold(ch("ike_3").results.hold)
	c2["repaired"] = true
	c2["repair_pro"] = true
	c2["repair_quality"] = 0.93
	c2["condition"] = 93
	c2["dirt"] = 2
	next_eve(1)
	lines.clear()
	r = await _play_eve(0)
	eq(str(r.get("chapter", "")), "ike_4", "chapter 4, the alone branch")
	check(lines.any(func(t): return t.find("set for two") >= 0), "the table set for two")
	check(not lines.any(func(t): return t.find("Five places") >= 0 or t.find("Nora comes in") >= 0), "...no full table for the alone branch (review 3)")
	check(lines.any(func(t): return t.find("Fenwick & Vale") >= 0), "the restorer's mend")
	check(lines.any(func(t): return t.find("colour of honey") >= 0), "...cleaned")
	check(lines.any(func(t): return t.find("Linden Court? Room nine") >= 0), "he phones Emil")
	check(lines.any(func(t): return t.find("I'll bring soup") >= 0), "...and he'll go up on Sunday")
	await _ending(lines)
	check(lines.any(func(t): return t.find("Linden Court Sundays") >= 0), "the ending: Sundays at Linden Court")
	# partial states have ending lines (review 2)
	for n in [3, 2, 1, 0]:
		fresh(80, 17, 9)
		told_to(n, 60)
		await _ending(lines)
		var want: String = {3: "still with you", 2: "Two till four", 1: "still in my apron pocket", 0: ""}[n]
		if want != "":
			check(lines.any(func(t): return t.find(want) >= 0), "the ending after chapter %d: '%s'" % [n, want])
		else:
			check(not lines.any(func(t): return t.find("Emil") >= 0 or t.find("menu card") >= 0), "no story line before chapter 1")
	VN.line_shown.disconnect(cb)
	await wait(0.3)

# =============================================================================================
func pacing() -> void:
	var sim = RW14.new()
	var avg: Dictionary = sim.season("average")
	var avg_told := CH.chapters("ike").filter(func(c): return CH.is_done(str(c.id))).map(func(c): return "%s d%d" % [c.id, CH.done_day(str(c.id))])
	print("rw15 pacing average: ike reached %s, chapters told %d (%s)" % [str(avg.reached.ike), CH.told("ike"), ", ".join(avg_told)])
	for n in FR.friends():
		var kd := int(avg.reached[n][4])
		check(kd < 0 or kd > 42, "average: %s not Kindred by mid-season (day %d)" % [n, kd])
	check(CH.finished("ike"), "an average player hears all four of Ike's chapters in the season (%d)" % CH.told("ike"))
	check(CH.done_day("ike_4") >= 57 and CH.done_day("ike_4") <= 84, "...the last in weeks 9-12 (day %d)" % CH.done_day("ike_4"))
	check(CH.done_day("ike_1") >= 29, "...the first not before week 5 (day %d)" % CH.done_day("ike_1"))
	for kind in ["devoted", "greedy"]:
		var s: Dictionary = sim.season(kind + ":ike")
		var kd := int(s.reached.ike[4])
		var told := CH.chapters("ike").map(func(c): return "%s d%d" % [c.id, CH.done_day(str(c.id))])
		print("rw15 pacing %s:ike  ike reached %s  chapters %s" % [kind, str(s.reached.ike), ", ".join(told)])
		check(kd < 0 or kd >= 42, "%s:ike: not Kindred before day 42 (day %d)" % [kind, kd])
		for n in FR.friends():
			var k2 := int(s.reached[n][4])
			check(k2 < 0 or k2 >= 42, "%s:ike: %s not Kindred before day 42 (day %d)" % [kind, n, k2])
		check(kd > 0 and kd <= 84, "%s:ike: Kindred inside the season (day %d)" % [kind, kd])
		check(CH.finished("ike"), "%s:ike: all four chapters told in-season" % kind)
		check(CH.done_day("ike_4") <= 84, "...the last by day %d" % CH.done_day("ike_4"))
