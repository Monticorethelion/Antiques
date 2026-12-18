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
## - pacing: rw14's seasons (with the clock mended the day after) for Ike: devoted and greedy never Kindred
##   before day 42, devoted Ike Kindred in-season with every chapter told; nobody else moves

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

func run() -> void:
	GameState.autosave_enabled = false
	data_ok()
	gating()
	playing()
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
	eq(CH.friends(), ["ike"], "only Ike has an arc so far (the pilot)")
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
	for f in ["ike_c1_asked", "ike_c2_read", "ike_c3_nora", "ike_clock_fast", "ike_clock_true"]:
		check(later.count(f) >= 3, "the choice flag %s is read later (%d uses)" % [f, later.count(f)])
	# order of facts: the drugstore-clock evening (the galley clock "went with her") only before chapter 2
	for ev in ike.get("evenings", []):
		if str(ev.label) == "ike_e3":
			eq(str(ev.get("flag", "")), "!ch_ike_2", "ike_e3 waits for nothing and stops once chapter 2 tells where the clock went")
	var e3 := FileAccess.get_file_as_string("res://data/story/rw13_visits.vn")
	e3 = e3.substr(e3.find("label ike_e3"), 900)
	check(e3.find("four minutes fast") >= 0 and e3.find("ten minutes") < 0, "the evening's clock runs four minutes fast, as his chat says")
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
	var v := FR.visit_preview("ike", "venue_thrift")
	eq(str(v.get("chapter", "")), "", "the visit plays his tier scene, not the chapter")
	eq(str(v.get("label", "")), "ike_d2", "...ike_d2")
	seen("ike", "ike_d2")
	eq(CH.status("ike"), "ready", "after ike_d2: chapter 1 is ready")
	GameState.day = 5
	check(CH.unmet("ike", c1).has("day"), "never before day 8")
	GameState.day = day_on(10, ["Mon"])
	eq(CH.story_rows("ike")[0].state, "ready", "Story row: ready")
	check(str(CH.story_rows("ike")[0].text).begins_with("Something's on Ike's mind"), "Story row: something's on his mind")
	eq(CH.story_rows("ike")[0].title, "Christmas, for Forty", "...with its title")
	# where: out back (Mon pm) yes; at the till (a morning) no
	GameState.minute = 10 * 60
	check(not CH.ready_here("ike", "venue_thrift"), "in the morning he's at the till: no chapter (no visit)")
	GameState.minute = 15 * 60
	check(CH.ready_here("ike", "venue_thrift"), "Monday afternoon out back: ready here")
	check(FR.visit_note("ike").begins_with("a chapter of his story"), "the slip's visit note says so (%s)" % FR.visit_note("ike"))
	check(CH.ready_at("ike", "till").is_empty(), "never at the till")
	# a rack day (Tue / Fri) he's at the till all day: no visit, so no chapter there
	GameState.day = day_on(GameState.day, ["Tue"])
	check(not CH.ready_here("ike", "venue_thrift"), "rack day: no chapter at the thrift")
	eq(CH.status("ike"), "ready", "...though it's still waiting for you")
	# order: chapter 2 never before chapter 1, whatever else holds
	GameState.relationships["ike"] = 9
	seen("ike", "ike_d3")
	check(CH.unmet("ike", ch("ike_2")).has("order"), "chapter 2 waits for chapter 1")
	eq(str(CH.current("ike").id), "ike_1", "the current chapter is still 1")
	# the evening works too (Mon / Thu back room)
	next_eve(0)
	check(CH.ready_tonight("ike"), "tonight's soup can be chapter 1 too")
	var ev := FR.visit_preview("ike", "", true)
	eq(str(ev.get("chapter", "")), "ike_1", "the evening visit plays chapter 1")
	eq(str(ev.get("script", "")), "rw15_chapters", "...from rw15_chapters.vn")
	check(FR.visit_note("ike", true).begins_with("a chapter of his story"), "the evening note says so")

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
	# chapter 2: Close, after his galley scene, three days on
	eq(CH.status("ike"), "locked", "chapter 2: not Close yet")
	GameState.relationships["ike"] = 9
	check(CH.unmet("ike", ch("ike_2")).has("seen"), "Close, but his tier-3 scene first")
	seen("ike", "ike_e3")
	check(CH.unmet("ike", ch("ike_2")).has("after"), "a few days after chapter 1")
	eq(CH.story_rows("ike")[1].state, "waiting", "Story row 2 waits on the days")
	check(str(CH.story_rows("ike")[1].title) == "The Letter in the Pea Coat", "...under its title")
	next_back(3)
	eq(CH.status("ike"), "ready", "three days on: chapter 2 is ready")
	r = sit_back()
	eq(str(r.get("chapter", "")), "ike_2", "chapter 2 plays")
	check(FR.is_known("ike", {"id": "ike_clock"}), "the story told his galley-clock hint: written in")
	# the drugstore-clock evening never plays after the letter (even unseen, every other scene seen)
	var vs: Dictionary = FR.entry("ike")["vis_seen"]
	vs.erase("ike_e3")
	for l in ["ike_e0", "ike_e2"]:
		vs[l] = 1
	check(str(FR._pick_scene("ike", true, "backroom").get("label", "")) != "ike_e3", "after chapter 2, the evening never says the clock went with the ship")
	GameState.flags.erase("ch_ike_2")
	eq(str(FR._pick_scene("ike", true, "backroom").get("label", "")), "ike_e3", "(before it, that evening is still there)")
	GameState.flags["ch_ike_2"] = GameState.day
	# chapter 3: four days after 2 (the reply); the clock comes to you
	var d2 := GameState.day
	GameState.day = d2 + 2
	check(CH.unmet("ike", ch("ike_3")).has("after"), "chapter 3 waits for Nora's reply")
	check(str(CH.story_rows("ike")[2].text).find("Letters take a few days") >= 0, "...and the Story row says why")
	GameState.day = CH.done_day("ike_2") + 4
	next_back(0)
	r = sit_back()
	eq(str(r.get("chapter", "")), "ike_3", "chapter 3 plays")
	var clock := CH.held_for("ike_4")
	check(not clock.is_empty(), "the galley clock is in your stock")
	eq(str(clock.get("id", "")), "marguerite_clock", "...the Marguerite's clock")
	eq(int(clock.condition), 30, "...stopped (condition 30)")
	check(not bool(clock.get("repaired", false)), "...not mended")
	check(str(clock.get("provenance", "")).find("Nora") >= 0, "...with its provenance")
	check(bool(clock.get("story", false)), "...a story piece")
	# chapter 4: the clock, mended, at supper (evenings only)
	eq(CH.status("ike"), "waiting", "chapter 4 waits")
	check(CH.unmet("ike", ch("ike_4")).has("item"), "...for the clock to be mended")
	check(str(CH.story_rows("ike")[3].text).find("Repair") >= 0, "the Story row says: Repair, at the workshop bench")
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
	next_eve(0)
	check(CH.ready_tonight("ike"), "Monday / Thursday evening: it's tonight")
	var keep0 := GameState.inventory.filter(func(x): return GameState.is_keepsake(x)).size()
	r = eve()
	eq(str(r.get("chapter", "")), "ike_4", "chapter 4 plays as the evening")
	check(GameState._find_by_id("marguerite_clock").is_empty(), "the clock went back to Ike")
	var menu := GameState._find_by_id("marguerite_menu")
	check(not menu.is_empty(), "the framed menu is yours")
	check(GameState.is_keepsake(menu), "...a keepsake")
	check(GameState.not_for_sale(menu), "...not for sale")
	eq(GameState.inventory.filter(func(x): return GameState.is_keepsake(x)).size(), keep0 + 1, "one more keepsake")
	check(CH.finished("ike"), "Ike's story is told")
	eq(CH.status("ike"), "done", "status done")
	check(GameState.flag("ike_clock_fast"), "no choice (no VN): the clock runs four minutes fast")
	eq(CH.bio_lines("ike").size(), 1, "one lasting About line")
	check(str(CH.bio_lines("ike")[0]).find("four minutes fast") >= 0, "...the clock four minutes fast over his hotplate")
	GameState.flags.erase("ike_clock_fast")
	GameState.flags["ike_clock_true"] = 1
	check(str(CH.bio_lines("ike")[0]).find("right time") >= 0, "set true: the About line says the right time")
	eq(CH.story_rows("ike").size(), 4, "the Story section lists all four")
	check(CH.story_rows("ike").all(func(x): return str(x.state) == "done"), "...all told")
	check(str(CH.story_rows("ike")[3].text).find("right time") >= 0, "the last Story line follows your choice")
	# the evening after: a new quiet line about the clock can come up; nothing replays
	next_eve(1)
	var pv2 := FR.visit_preview("ike", "", true)
	eq(str(pv2.get("chapter", "")), "", "no chapter after the last")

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
	GameState.flags["ike_c3_nora"] = 1
	GameState.day = 30
	CH.complete("ike", "ike_3")
	var clock := CH.held_for("ike_4")
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "loads mid-arc")
	eq(CH.told("ike"), 3, "three chapters told")
	eq(CH.done_day("ike_2"), 26, "...with their days")
	check(GameState.flag("ike_c3_nora"), "the choices kept")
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

func _play_eve(pick: int) -> Dictionary:
	var out := [false, {}]
	var run1 := func():
		out[1] = await Visits.play_evening("ike")
		out[0] = true
	run1.call()
	await _drive_vn(out, pick)
	return out[1]

func end_to_end() -> void:
	fresh(8, 15, 5)
	seen("ike", "ike_d2")
	GameState.day = day_on(15, ["Mon"])
	GameState.minute = 15 * 60
	var lines: Array = []
	var cb := func(_sp, t): lines.append(str(t))
	VN.line_shown.connect(cb)
	# chapter 1, asking "For forty?"
	var r := await _play_day(0, lines)
	eq(str(r.get("chapter", "")), "ike_1", "chapter 1 through the VN")
	check(GameState.flag("ike_c1_asked") and not GameState.flag("ike_c1_quiet"), "you asked: ike_c1_asked")
	check(lines.any(func(t): return t.find("FOR FORTY") >= 0), "the menu card is read out")
	check(lines.any(func(t): return t.find("not today") >= 0), "his answer to the question")
	check(lines.size() >= 25, "a scene of some length (%d lines)" % lines.size())
	check(reveals.has("ike_menu"), "the menu card in close-up (its object)")
	check(str(CH.story_rows("ike")[0].text).find("I asked") >= 0, "the Story line remembers you asked")
	# chapter 2, letting him read it himself
	GameState.relationships["ike"] = 9
	seen("ike", "ike_d3")
	next_back(3)
	lines.clear()
	r = await _play_day(1, lines)
	eq(str(r.get("chapter", "")), "ike_2", "chapter 2 through the VN")
	check(GameState.flag("ike_c2_his"), "he read it himself")
	check(lines.any(func(t): return t.find("You asked who the forty were") >= 0), "chapter 2 remembers chapter 1's question")
	check(lines.any(func(t): return t.find("We ate all of it") >= 0), "the P.S. lands either way")
	check(not lines.any(func(t): return t.find("Saw your name in the Gazette") >= 0), "...but you didn't read him the letter")
	check(reveals.has("ike_letter"), "the letter in close-up")
	# chapter 3, at the evening: asking Nora to supper
	GameState.day = CH.done_day("ike_2") + 4
	next_eve(0)
	lines.clear()
	r = await _play_eve(0)
	eq(str(r.get("chapter", "")), "ike_3", "chapter 3 through the evening")
	check(lines.any(func(t): return t.find("After closing") >= 0), "the evening opening")
	check(GameState.flag("ike_c3_nora"), "Nora's coming to supper")
	check(reveals.has("ike_clock"), "the stopped clock in close-up")
	var clock := CH.held_for("ike_4")
	check(not clock.is_empty(), "the clock's in your stock")
	# mend it, then supper
	clock["repaired"] = true
	clock["condition"] = 92
	next_eve(1)
	lines.clear()
	r = await _play_eve(1)
	eq(str(r.get("chapter", "")), "ike_4", "chapter 4 through the evening")
	check(lines.any(func(t): return t.find("Nora Strand comes in") >= 0), "Nora at the table (chapter 3's choice)")
	check(GameState.flag("ike_clock_true"), "you set it to the right time")
	check(reveals.has("ike_menu_framed"), "the framed menu in close-up")
	check(lines.any(func(t): return t.find("Right time") >= 0), "...and he says so")
	check(not GameState._find_by_id("marguerite_menu").is_empty(), "the menu is yours")
	check(str(CH.bio_lines("ike")[0]).find("right time") >= 0, "the About line follows")
	# the ending: his line about the clock and Nora
	GameState.flags["end_tier"] = 1
	GameState.flags["end_friend_ike"] = FR.tier("ike")
	lines.clear()
	var done := [false]
	var run_end := func():
		await VN.play("ending", "ike")
		done[0] = true
	run_end.call()
	await _drive_vn(done, 0, 400)
	check(lines.any(func(t): return t.find("keeps the right time now") >= 0), "the ending: the clock keeps the right time")
	check(lines.any(func(t): return t.find("Nora Strand comes to supper") >= 0), "the ending: Nora comes to supper")
	VN.line_shown.disconnect(cb)
	await wait(0.3)

# =============================================================================================
func pacing() -> void:
	var sim = RW14.new()
	var avg: Dictionary = sim.season("average")
	print("rw15 pacing average: ike reached %s, chapters told %d (%s)" % [str(avg.reached.ike), CH.told("ike"),
		", ".join(CH.chapters("ike").filter(func(c): return CH.is_done(str(c.id))).map(func(c): return "%s d%d" % [c.id, CH.done_day(str(c.id))]))])
	for n in FR.friends():
		var kd := int(avg.reached[n][4])
		check(kd < 0 or kd > 42, "average: %s not Kindred by mid-season (day %d)" % [n, kd])
	check(CH.told("ike") >= 1, "an average player hears at least the start of Ike's story (%d)" % CH.told("ike"))
	for kind in ["devoted", "greedy"]:
		var s: Dictionary = sim.season(kind + ":ike")
		var kd := int(s.reached.ike[4])
		var told := CH.chapters("ike").map(func(c): return "%s d%d" % [c.id, CH.done_day(str(c.id))])
		print("rw15 pacing %s:ike  ike reached %s  chapters %s" % [kind, str(s.reached.ike), ", ".join(told)])
		check(kd < 0 or kd >= 42, "%s:ike: not Kindred before day 42 (day %d)" % [kind, kd])
		for n in FR.friends():
			var k2 := int(s.reached[n][4])
			check(k2 < 0 or k2 >= 42, "%s:ike: %s not Kindred before day 42 (day %d)" % [kind, n, k2])
		if kind == "devoted":
			check(kd > 0 and kd <= 84, "devoted:ike: Kindred inside the season (day %d)" % kd)
			check(CH.finished("ike"), "devoted:ike: all four chapters told in-season")
			check(CH.done_day("ike_4") <= 84, "...the last by day %d" % CH.done_day("ike_4"))
