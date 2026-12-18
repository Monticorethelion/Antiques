extends "res://tools/test_base.gd"
## Rework step 11: Founders' Day, endings by Mall Standing tier, Continue / Start over.
## - Founders' Day: the calendar (day 77, then every 84 days), Dot's notice, the standing it adds
##   (scaled by the Larkspur pieces in the case and the showcase), once a year
## - DEST_ALT is off: Destination needs an exhibition; the whole set on show (MS.FULL_SET_KEY) -> Landmark
## - a later exhibition: Dot's weekend offer once the set is whole (in the season and in continue mode)
## - the ending: variant by pieces and finale, the mall by tier, each friend's line, walked through the
##   real ending.vn with the VN parser's own conditions
## - continue mode runs to day 161 (Founders' Day year 2) with the rent at the week-12 level; the late
##   "set is whole" epilogue is due once; Start over resets; old saves past the season get the choice
## - reach days with DEST_ALT off: careless / average / expert econ sims with the story's pieces on their
##   usual days, the Window Walk on day 49, Founders' Day on day 77 and the whole set on show the weekend
##   after it's complete
## Round 2 (critic): the Window Walk (an earlier, smaller exhibition), themed showcase picks that beat
## expensive ones, shown pieces off the shelves for the day with a visitor's offer each, more browsers
## and Dot minding the booth on the town's days, tiers spread (expert Destination week 8, average week
## 9; Landmark expert at the season's end, average in the free-play year, careless at year 2's Founders'
## Day), the season's end folded into one ending (the whole set and a new Landmark told inside it), the
## late epilogue's plaque, old saves without end_pieces, week names and Start over's warning.

const LK := preload("res://autoload/larkspur.gd")
const LC := preload("res://autoload/lark_chains.gd")
const MS := preload("res://autoload/mall_standing.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const FD := preload("res://scenes/hub/founders_day.gd")
const SE := preload("res://scenes/hub/season_end.gd")
const Sim := preload("res://tests/lib/econ_sim.gd")
const RG := preload("res://autoload/regulars.gd")

const RUN_ID := "rw11_fixed_run"

func run() -> void:
	BL.register_cast()
	calendar()
	window_walk()
	founders_standing()
	themed_showcase()
	on_show_and_offers()
	town_day_traffic()
	dest_needs_exhibit()
	landmark_full_set()
	later_exhibition()
	ending_variants()
	ending_walk()
	season_end_fold()
	late_ending()
	start_over()
	old_saves()
	rent_after_season()
	week_names()
	season_reach()
	average_continue()
	continue_mode()

func fresh(d: int, money := 100000) -> void:
	GameState.new_game()
	GameState.autosave_enabled = false
	GameState.stats["run_id"] = RUN_ID
	GameState.day = d
	GameState.money = money

func give(id: String) -> Dictionary:
	return GameState.story_give(id, "estate", 0)

func good_name() -> void:
	GameState.reputation = 60
	GameState.stats["best_rep"] = 60
	GameState.stats["sold_total"] = 8000

## An expert's year: the best name, a big year's trade, the Window Walk and Founders' Day both shown.
func big_year() -> void:
	GameState.reputation = 100
	GameState.stats["best_rep"] = 100
	GameState.stats["sold_total"] = 90000
	GameState.add_standing("exhibit", 25, "window_1")
	GameState.add_standing("exhibit", 30, "founders_1")

# =============================================================================================
func calendar() -> void:
	eq(FD.day_of(1), 77, "Founders' Day: the Sunday of week 11")
	eq(Palette.weekday_short(77), "Sun", "(a Sunday)")
	eq(FD.day_of(2), 161, "next year's: 84 days on")
	eq(Palette.weekday_short(161), "Sun", "(a Sunday too)")
	eq(FD.year_of(1), 1, "year 1 from day 1")
	eq(FD.year_of(77), 1, "...to Founders' Day")
	eq(FD.year_of(78), 2, "year 2 from the day after")
	eq(FD.next_day(80), 161, "after it, the next is next year's")
	eq(MS.founders_next(80), 161, "MS agrees")
	eq(MS.founders_next(10), 77, "MS agrees (year 1)")
	fresh(72)
	check(not FD.notice_due(), "no notice five days before")
	GameState.day = 73
	check(FD.notice_due(), "Dot's notice on the Wednesday before")
	GameState.flags["fd_notice_1"] = 73
	check(not FD.notice_due(), "once")
	GameState.day = 76
	check(not FD.due_today(), "not the day before")
	GameState.day = 77
	check(FD.due_today(), "due on day 77")
	check(not FD.notice_due(), "(no notice on the day)")
	FD.hold([])
	check(not FD.due_today(), "held once a year")
	GameState.day = 157
	check(FD.notice_due(), "next year's notice (day 157)")
	GameState.day = 161
	check(FD.due_today(), "next year's Founders' Day")
	GameState.flags["game_over"] = true
	check(not FD.due_today(), "never after a closing")

func founders_standing() -> void:
	# nothing in the case: the base and the showcase
	fresh(77)
	var p0 := MS.points()
	var r := FD.hold([])
	eq(int(r.points), FD.BASE_PTS, "an empty case still counts a little (%d)" % int(r.points))
	eq(MS.points(), p0 + FD.BASE_PTS, "added to the standing")
	check(MS.has_exhibit("founders_1"), "recorded under founders_1")
	eq(int(GameState.flags.get("fd_lark", -1)), 0, "flags: no Larkspur shown")
	# scaled by what's shown
	fresh(77)
	for id in ["larkspur_sugar_bowl", "larkspur_creamer", "larkspur_teapot"]:
		give(id)
	var fine := ItemDB.make_instance("hollis_bluebird_teapot", "antique", GameState.rng)
	if fine.is_empty():
		fine = ItemDB.make_instance(str(ItemDB.all_ids()[0]), "antique", GameState.rng)
	fine["condition"] = 100
	fine["dirt"] = 0
	fine["authentic"] = true
	GameState.add_item(fine)
	var cands := FD.showcase_candidates()
	check(not cands.is_empty(), "the showcase has candidates (%d)" % cands.size())
	var lk_in := false
	for c in cands:
		if LK.is_piece(str(c.id)):
			lk_in = true
	check(not lk_in, "Larkspur never in the showcase (it's in the case)")
	eq(FD.score(3, []), FD.BASE_PTS + 3 * FD.PIECE_PTS, "three pieces in the case")
	check(FD.score(3, cands.slice(0, 1)) > FD.score(3, []), "the showcase adds")
	check(FD.score(0, []) < FD.score(1, []) and FD.score(1, []) < FD.score(4, []), "more pieces, more standing")
	eq(FD.score(5, [{"pts": 4}, {"pts": 4}, {"pts": 4}, {"pts": 4}]), FD.CAP, "capped (%d)" % FD.CAP)
	eq(FD.score(0, [{"pts": 2}, {"pts": 2}, {"pts": 2}, {"pts": 2}]), FD.BASE_PTS + 6, "at most %d in the showcase" % FD.SHOWCASE_MAX)
	p0 = MS.points()
	r = FD.hold(cands.slice(0, 1))
	eq(int(r.lark), 3, "three Larkspur pieces in the case")
	eq(MS.points(), p0 + int(r.points), "the standing rises by the showing (%d)" % int(r.points))
	eq(int(GameState.flags.get("fd_show", 0)), 1, "one in the showcase")
	# the same year twice: once, at its best
	var p1 := MS.points()
	GameState.add_standing("exhibit", 2, FD.key(1))
	eq(MS.points(), p1, "the same Founders' Day can't count twice")
	check(not MS.has_exhibit(MS.FULL_SET_KEY), "four pieces short of the whole set")

func dest_needs_exhibit() -> void:
	check(not MS.DEST_ALT_ON, "the pre-step-11 route is off")
	fresh(60)
	for id in ["larkspur_sugar_bowl", "larkspur_creamer", "larkspur_teapot", "larkspur_cake_stand"]:
		give(id)
	GameState.reputation = 100
	GameState.stats["best_rep"] = 100
	GameState.stats["sold_total"] = 90000
	check(MS.points() >= MS.DEST, "plenty of points (%d)" % MS.points())
	eq(MS.refresh(), 1, "four pieces and a top name: still Talked about without an exhibition")
	check(MS.next_hint().contains("Founders' Day"), "the hint names Founders' Day: %s" % MS.next_hint())
	GameState.day = 77
	FD.hold(FD.auto_picks())
	eq(MS.refresh(), 2, "Founders' Day: Destination")
	eq(MS.tier_day(2), 77, "on the day")

func landmark_full_set() -> void:
	# all five at a Founders' Day (next year): both exhibitions at once
	fresh(161)
	good_name()
	for id in LK.PIECES:
		give(id)
	var r := FD.hold([])
	check(bool(r.whole), "all five in the case")
	check(MS.has_exhibit(MS.FULL_SET_KEY), "the whole set exhibited")
	check(MS.points() < MS.LANDMARK, "round 2: the whole set shown with a fair name isn't enough (%d < %d)" % [MS.points(), MS.LANDMARK])
	eq(MS.refresh(), 2, "...a Destination (%d points)" % MS.points())
	check(MS.next_hint().contains("to Landmark"), "the hint counts the points still to find: %s" % MS.next_hint())
	GameState.reputation = 100
	GameState.stats["best_rep"] = 100
	GameState.stats["sold_total"] = 90000
	GameState.add_standing("exhibit", 25, "window_2")
	eq(MS.refresh(), 3, "with the year's Window Walk and a big year's trade: Landmark (%d points)" % MS.points())
	eq(int(GameState.flags.get("fd_whole_day", -1)), 161, "the day it went on show")
	# all five but not shown: no Landmark
	fresh(100)
	big_year()
	for id in LK.PIECES:
		give(id)
	check(MS.points() + FD.WHOLE_PTS >= MS.LANDMARK, "points enough once they're shown (%d + %d)" % [MS.points(), FD.WHOLE_PTS])
	eq(MS.refresh(), 2, "five held, not shown together: Destination")
	check(MS.next_hint().contains("whole set on show"), "the hint says so: %s" % MS.next_hint())
	FD.show_whole()
	eq(MS.refresh(), 3, "shown: Landmark")

func later_exhibition() -> void:
	# continue mode: the set made whole on a Wednesday (day 108); Dot asks on the weekend
	fresh(108)
	big_year()
	GameState.flags["season_over"] = true
	GameState.flags["free_play"] = true
	for id in LK.PIECES:
		give(id)
	check(FD.whole_ready(), "whole and never shown")
	eq(Palette.weekday_short(108), "Wed", "(a Wednesday)")
	check(not FD.whole_due(), "Dot waits for the weekend")
	GameState.day = 111
	eq(Palette.weekday_short(111), "Sat", "(Saturday)")
	check(FD.whole_due(), "Saturday: Dot's offer")
	GameState.flags["fd_whole_ask"] = 111   # "Not this weekend"
	check(not FD.whole_due(), "turned down: not again today")
	GameState.day = 112
	check(FD.whole_due(), "asked again on Sunday")
	GameState.day = 113
	check(not FD.whole_due(), "not on a Monday")
	GameState.day = 118
	FD.show_whole()
	check(not FD.whole_due() and not FD.whole_ready(), "shown once")
	eq(MS.refresh(), 3, "Landmark after week 12 (day %d)" % GameState.day)
	# in the season: the finale's vase on Saturday (83) -> Dot asks on Sunday 84 (round 2: the finale's day
	# is the finale's; no second big moment on top of it)
	fresh(83)
	good_name()
	for id in LK.PIECES:
		give(id)
	eq(FD.whole_since(), 83, "made whole on the finale's Saturday")
	check(not FD.whole_due(), "not the day it was made whole")
	GameState.day = 84
	check(FD.whole_due(), "Dot asks on the season's last Sunday")
	# a later showing with all five (the Window Walk, year 2) keeps the first showing's day
	fresh(118)
	for id in LK.PIECES:
		give(id)
	FD.show_whole()
	GameState.day = 133
	var rw := FD.hold([], "window")
	check(bool(rw.whole), "all five in the window")
	eq(int(GameState.flags.get("fd_whole_day", -1)), 118, "the whole set's first showing day kept")
	# never on Founders' Day itself (the day shows them anyway)
	fresh(161)
	for id in LK.PIECES:
		give(id)
	check(FD.due_today() and not FD.whole_due(), "Founders' Day itself takes the whole set")

# =============================================================================================
func ending_variants() -> void:
	var cases := [
		[5, "", "complete"], [5, "won", "complete"], [5, "ally_won", "shared"], [4, "ally_won", "shared_partial"],
		[4, "lost_vivian", "close"], [3, "", "close"], [2, "lost_panama", "modest"], [0, "", "modest"],
	]
	for c in cases:
		fresh(85)
		for i in int(c[0]):
			give(str(LK.PIECES[i]))
		if str(c[1]) != "":
			GameState.flags["finale_result"] = str(c[1])
		eq(SE.variant(), str(c[2]), "%d pieces, finale '%s'" % [int(c[0]), str(c[1])])
	for t in 4:
		fresh(85)
		MS.data()["tier"] = t
		SE.prepare()
		eq(str(GameState.flags.get("end_mall", "")), SE.MALL[t], "the mall's ending by tier %d" % t)
		eq(int(GameState.flags.get("end_tier", -1)), t, "end_tier %d" % t)

## Walks data/story/ending.vn from a label the way VN.play would (VN conditions, set, call hooks;
## the first option of any choice). Returns {labels, speakers, lines}.
func walk(label := "start") -> Dictionary:
	var f := FileAccess.open("res://data/story/ending.vn", FileAccess.READ)
	var sc := VNParser.parse(f.get_as_text())
	eq(sc.errors, [], "ending.vn parses cleanly")
	var cmds: Array = sc.cmds
	var labels: Dictionary = sc.labels
	var pc := int(labels.get(label, -1))
	var out := {"labels": [], "speakers": [], "lines": []}
	var steps := 0
	while pc >= 0 and pc < cmds.size() and steps < 2000:
		steps += 1
		var c: Dictionary = cmds[pc]
		pc += 1
		match str(c.t):
			"label":
				out.labels.append(str(c.name))
			"jump":
				check(labels.has(str(c.target)), "jump target %s exists" % str(c.target))
				pc = int(labels.get(str(c.target), -1))
			"if":
				check(labels.has(str(c.target)), "if target %s exists" % str(c.target))
				if VNParser.eval_cond(str(c.cond)):
					pc = int(labels.get(str(c.target), -1))
			"set":
				GameState.set_flag(str(c.key), c.value)
			"call":
				GameState._on_vn_hook(str(c.name), c.args)
			"say":
				if str(c.who) != "":
					out.speakers.append(str(c.who))
				out.lines.append(str(c.text))
			"choice":
				var o: Dictionary = c.options[0]
				if str(o.get("target", "")) != "":
					pc = int(labels.get(str(o.target), -1))
			"end":
				break
	return out

func ending_walk() -> void:
	# a Landmark with all five
	fresh(85)
	for id in LK.PIECES:
		give(id)
	MS.data()["tier"] = 3
	var w := walk()
	check(w.labels.has("complete") and w.labels.has("mall_landmark"), "all five + Landmark: %s" % str(w.labels))
	for who in ["dot", "benny", "ike", "june", "marisol", "gus", "vivian"]:
		check((w.speakers as Array).has(who), "%s has an ending line" % who)
	check(w.labels.has("dot_hi") and w.labels.has("gus_hi") and w.labels.has("vivian_hi"), "friends' lines at their high")
	check(not w.labels.has("vivian_booth"), "Vivian shares only with a booth at the Nest")
	check(str(GameState.flags.get("ending_verdict", "")).contains("whole again"), "the verdict")
	# Destination, three pieces, finale lost to Vivian
	fresh(85)
	for id in ["larkspur_sugar_bowl", "larkspur_creamer", "larkspur_teapot"]:
		give(id)
	GameState.flags["finale_result"] = "lost_vivian"
	MS.data()["tier"] = 2
	w = walk()
	check(w.labels.has("close") and w.labels.has("viv_window") and w.labels.has("mall_destination"), "close + Vivian's window + Destination: %s" % str(w.labels))
	check(w.labels.has("benny_hi") and w.labels.has("june_hi"), "friends' lines at Destination")
	# Talked about, one piece
	fresh(85)
	give("larkspur_vase")
	MS.data()["tier"] = 1
	w = walk()
	check(w.labels.has("modest") and w.labels.has("mall_talked") and w.labels.has("dot_mid") and w.labels.has("ike_mid"), "modest + Talked about: %s" % str(w.labels))
	# Sleepy, nothing: quieter, never closed
	fresh(85)
	MS.data()["tier"] = 0
	w = walk()
	check(w.labels.has("modest") and w.labels.has("mall_sleepy") and w.labels.has("coda"), "modest + Sleepy, still the coda: %s" % str(w.labels))
	check(not " ".join(PackedStringArray(w.lines)).to_lower().contains("closed for good"), "a quiet mall, never a closed one")
	check(" ".join(PackedStringArray(w.lines)).contains("Quiet's not closed"), "Dot says so")
	# the partnership
	fresh(85)
	for id in ["larkspur_sugar_bowl", "larkspur_vase"]:
		give(id)
	GameState.flags["finale_result"] = "ally_won"
	MS.data()["tier"] = 1
	w = walk()
	check(w.labels.has("shared_partial"), "partnership with gaps: %s" % str(w.labels))
	# step 18's hook: Vivian with a booth shares in it
	fresh(85)
	MS.data()["tier"] = 2
	GameState.flags["vivian_booth"] = 1
	w = walk()
	check(w.labels.has("vivian_booth"), "flag vivian_booth: Vivian shares the mall's success")
	# every label in the file is reachable by some jump or if (no orphans but start / late_whole)
	var txt := FileAccess.open("res://data/story/ending.vn", FileAccess.READ).get_as_text()
	var sc := VNParser.parse(txt)
	for l in sc.labels:
		if str(l) in ["start", "late_whole"]:
			continue
		check(txt.contains("-> " + str(l)) or txt.contains("jump " + str(l)) or _falls_into(sc, str(l)), "label %s is reachable" % str(l))
	# the Founders' Day script parses too
	var fs := VNParser.parse(FileAccess.open("res://data/story/rw11_founders.vn", FileAccess.READ).get_as_text())
	eq(fs.errors, [], "rw11_founders.vn parses cleanly")
	for l in ["notice", "day", "whole_offer", "whole_show"]:
		check(fs.labels.has(l), "rw11_founders.vn has %s" % l)

## A label reached by falling through from the command before it (no jump/end in between).
func _falls_into(sc: Dictionary, l: String) -> bool:
	var i := int(sc.labels[l])
	if i <= 0:
		return false
	var prev: Dictionary = sc.cmds[i - 1]
	return not (str(prev.t) in ["jump", "end"])

func late_ending() -> void:
	# the season ended with two pieces; in continue mode the set is made whole and shown on day 111
	fresh(85)
	give("larkspur_sugar_bowl")
	give("larkspur_creamer")
	GameState.flags["season_over"] = true
	SE.prepare()
	SE.continue_year()
	eq(int(GameState.flags.end_pieces), 2, "the season ended with two")
	check(SE.in_free_play(), "continue mode")
	GameState.day = 111
	for id in ["larkspur_teapot", "larkspur_cake_stand", "larkspur_vase"]:
		give(id)
	check(not FD.late_due(), "not before the set is on show")
	FD.show_whole()
	check(not FD.late_due(), "not the same day (the night's Landmark scene comes first)")
	GameState.day = 112
	check(FD.late_due(), "the morning after: the late epilogue")
	GameState.flags["late_ending_seen"] = 112   # (FD.play_late)
	check(not FD.late_due(), "once")
	var w := walk("late_whole")
	check(w.labels.has("late_end") and str(GameState.flags.get("ending_verdict", "")).contains("whole at last"), "late_whole plays to its end: %s" % str(w.labels))
	# round 2: a Landmark whose scene already played (the hub defers the epilogue a morning): no county
	# man arriving with the plaque all over again
	MS.data()["tier"] = 3
	MS.data()["seen"] = 3
	w = walk("late_whole")
	var lt := " ".join(PackedStringArray(w.lines))
	check(w.labels.has("late_plaque") and lt.contains("Gus polishes it") and not lt.contains("man from the county"), "the plaque's already up: %s" % str(w.labels))
	# an old save that ended its season before step 11 (no end_pieces): no epilogue out of nowhere
	fresh(120)
	GameState.flags["season_over"] = true
	GameState.flags["free_play"] = true
	for id in LK.PIECES:
		give(id)
	GameState.day = 118
	FD.show_whole()
	GameState.day = 120
	check(not FD.late_due(), "no end_pieces: no late epilogue")
	save_and_load(7)
	eq(int(GameState.flags.get("end_pieces", -1)), 5, "on load: the pieces it holds now (5)")
	check(not FD.late_due(), "the season's whole already: never")
	fresh(120)
	GameState.flags["season_over"] = true
	GameState.flags["free_play"] = true
	give("larkspur_creamer")
	save_and_load(7)
	eq(int(GameState.flags.get("end_pieces", -1)), 1, "an old save with one piece: 1")
	for id in ["larkspur_sugar_bowl", "larkspur_teapot", "larkspur_cake_stand", "larkspur_vase"]:
		give(id)
	FD.show_whole()
	GameState.day = 121
	check(FD.late_due(), "finished later: the epilogue plays")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))
	# a season that ended whole never gets it
	fresh(85)
	for id in LK.PIECES:
		give(id)
	FD.show_whole()
	GameState.flags["season_over"] = true
	SE.prepare()
	GameState.day = 90
	check(not FD.late_due(), "the season's own ending was the whole set")

func start_over() -> void:
	fresh(120)
	GameState.flags["season_over"] = true
	GameState.flags["free_play"] = true
	give("larkspur_creamer")
	GameState.add_standing("exhibit", 10, "founders_1")
	SE.start_over()
	eq(GameState.day, 1, "day 1")
	eq(GameState.money, 400, "$400")
	check(not GameState.flags.has("season_over") and not GameState.flags.has("free_play"), "no season flags")
	eq(MS.points(), 0, "standing reset")
	eq(MS.tier(), 0, "Sleepy")
	eq(LK.count_yours(), 0, "no pieces")

func save_and_load(slot: int) -> void:
	var d := GameState._to_dict()
	var fl := FileAccess.open(GameState.SAVE_PATH % slot, FileAccess.WRITE)
	fl.store_string(JSON.stringify(d))
	fl.close()
	GameState.new_game()
	check(GameState.load_game(slot), "save %d loads" % slot)

func old_saves() -> void:
	# quit at the end card: past the season, no choice made, nothing waiting
	fresh(86)
	GameState.flags["season_over"] = true
	GameState.pending_events = []
	save_and_load(7)
	var n := 0
	for e in GameState.pending_events:
		if str(e.get("type", "")) == "season_end":
			n += 1
	eq(n, 1, "an old save past the season gets the ending and the choice again")
	save_and_load(7)
	n = 0
	for e in GameState.pending_events:
		if str(e.get("type", "")) == "season_end":
			n += 1
	eq(n, 1, "...once (no duplicate after another load)")
	# a pre-step-11 "Keep trading" save is in continue mode already
	fresh(120)
	GameState.flags["season_over"] = true
	GameState.flags["free_play"] = true
	save_and_load(7)
	eq(GameState.pending_events.filter(func(e): return str(e.get("type", "")) == "season_end").size(), 0, "a Keep trading save just carries on")
	check(SE.in_free_play(), "in continue mode")
	# past day 84 with no season flag (a save from before it was flagged)
	fresh(95)
	save_and_load(7)
	check(bool(GameState.flags.get("season_over", false)), "flagged on load")
	eq(GameState.pending_events.filter(func(e): return str(e.get("type", "")) == "season_end").size(), 1, "and offered the choice")
	# in the season: nothing
	fresh(40)
	save_and_load(7)
	check(not GameState.flags.has("season_over") and GameState.pending_events.is_empty(), "mid-season saves untouched")
	# a closed booth: nothing
	fresh(90)
	GameState.flags["game_over"] = true
	save_and_load(7)
	check(GameState.pending_events.is_empty(), "a closed booth gets no season ending")
	# the season's flags survive save/load
	fresh(85)
	give("larkspur_teapot")
	GameState.flags["season_over"] = true
	SE.prepare()
	SE.continue_year()
	FD.hold([])
	save_and_load(7)
	eq(str(GameState.flags.get("end_variant", "")), "modest", "end_variant kept")
	check(SE.in_free_play() and int(GameState.flags.get("free_play_from", 0)) == 85, "continue mode kept")
	check(MS.has_exhibit("founders_2"), "next year's Founders' Day kept (day 85 is year 2)")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

func rent_after_season() -> void:
	fresh(1)
	var r12 := GameState.rent_for_week(12)
	eq(r12, 600, "week 12's rent")
	for w in range(13, 40):
		eq(GameState.rent_for_week(w), r12, "week %d stays at the week-12 level" % w)
	eq(SE.week_label(84), "WEEK 12 of 12", "the planner in the season")
	eq(SE.week_label(85), "YEAR 2 · WEEK 1", "the planner in the free-play year")
	eq(SE.week_label(161), "YEAR 2 · WEEK 11", "year 2's Founders' Day week")

# =============================================================================================
# Round 2
# =============================================================================================
func window_walk() -> void:
	eq(FD.day_of(1, "window"), 49, "the Window Walk: the Sunday of week 7")
	eq(Palette.weekday_short(49), "Sun", "(a Sunday)")
	eq(FD.day_of(2, "window"), 133, "next year's: 84 days on")
	eq(MS.window_next(50), 133, "MS agrees")
	eq(MS.event_on(49), "window", "the town's day: the Window Walk")
	eq(MS.event_on(77), "founders", "the town's day: Founders' Day")
	eq(MS.event_on(161), "founders", "year 2's Founders' Day")
	eq(MS.event_on(50), "", "an ordinary Monday")
	fresh(44)
	check(not FD.notice_due("window"), "no notice five days before")
	GameState.day = 45
	eq(FD.notice_event(), "window", "Dot's notice on the Wednesday before")
	GameState.flags["fw_notice_1"] = 45
	eq(FD.notice_event(), "", "once")
	GameState.day = 49
	eq(FD.due_event(), "window", "due on day 49")
	check(not FD.due_today("founders"), "(not Founders' Day)")
	for id in ["larkspur_sugar_bowl", "larkspur_creamer", "larkspur_teapot"]:
		give(id)
	good_name()
	check(MS.next_hint().contains("Window Walk"), "the hint names the Window Walk first: %s" % MS.next_hint())
	var p0 := MS.points()
	var r := FD.hold([], "window")
	eq(int(r.points), FD.EV.window.base + 3 * FD.EV.window.piece, "three pieces in the window (%d)" % int(r.points))
	check(int(r.points) < FD.score(3, [], "founders"), "smaller than Founders' Day")
	eq(MS.points(), p0 + int(r.points), "added to the standing")
	check(MS.has_exhibit("window_1") and not MS.has_exhibit("founders_1"), "recorded under window_1")
	eq(int(GameState.flags.get("fw_lark", -1)), 3, "flags for the scene: fw_lark")
	eq(FD.due_event(), "", "held once a year")
	check(MS.refresh() >= 1, "and the Window Walk counts as an exhibition for Destination")
	check(MS.has_exhibit(), "an exhibition on record")
	# the scenes parse and have their labels
	var fs := VNParser.parse(FileAccess.open("res://data/story/rw11_founders.vn", FileAccess.READ).get_as_text())
	for l in ["window_notice", "window", "window_many", "window_story"]:
		check(fs.labels.has(l), "rw11_founders.vn has %s" % l)
	check(not fs.labels.has("whole_auto"), "no separate whole-set scene on the season's end morning")

func add(id: String, cond := 100) -> Dictionary:
	var it := ItemDB.make_instance(id, "antique", GameState.rng)
	it["condition"] = cond
	it["dirt"] = 0
	it["authentic"] = true
	it.erase("repro_known")
	GameState.add_item(it)
	return it

func themed_showcase() -> void:
	fresh(77)
	for id in ["bronze_heron", "club_armchair", "piecrust_table", "postcard_mill", "railway_lantern", "paint_by_number"]:
		add(id)
	eq(str(FD.theme_of("postcard_mill").kind), "agnes", "the pottery's waterwheel: Agnes Thorne & the pottery")
	eq(str(FD.theme_of("railway_lantern").kind), "town", "the last train out: Larkspur Falls history")
	check(FD.theme_of("club_armchair").is_empty(), "a fine armchair tells no story")
	var cands := FD.showcase_candidates()
	eq(cands.size(), FD.CANDIDATES, "five candidates")
	var auto := FD.auto_picks()
	var names: Array = []
	for c in auto:
		names.append(str(c.id))
	names.sort()
	eq(names, ["bronze_heron", "club_armchair", "piecrust_table"], "the card starts with the three priciest")
	var has_themed := 0
	for c in cands:
		if not (c.theme as Dictionary).is_empty():
			has_themed += 1
	eq(has_themed, 2, "and offers the two that tell a story beside them")
	var best := FD.best_picks()
	check(FD.score(3, best) > FD.score(3, auto), "the themed showcase beats the priciest (%d > %d)" % [FD.score(3, best), FD.score(3, auto)])
	check(FD.score(3, best) - FD.score(3, auto) >= 4, "by a margin worth choosing for (+%d)" % (FD.score(3, best) - FD.score(3, auto)))
	check(FD.score(4, best) < FD.CAP, "not hidden by the cap with four Larkspur pieces (%d < %d)" % [FD.score(4, best), FD.CAP])
	# a regular's story: Hank hunts railway and workshop pieces
	GameState.customers["hank"] = {"purchases": 4, "regular": true, "request": null}
	var th := FD.theme_of("ridgeway_jack_plane")
	eq(str(th.get("kind", "")), "regular", "a piece a regular is hunting: a regular's story")
	check(str(th.get("label", "")).contains("Hank"), "named for him: %s" % str(th.get("label", "")))
	GameState.customers.erase("hank")
	check(FD.theme_of("ridgeway_jack_plane").is_empty(), "not once he's no regular")
	# the sketchbook (a keepsake) can be shown, never sold
	var sk := add("agnes_sketchbook")
	sk["keepsake"] = true
	var kc: Dictionary = {}
	for c in FD.showcase_candidates(8):
		if str(c.id) == "agnes_sketchbook":
			kc = c
	check(not kc.is_empty() and bool(kc.keep), "Agnes's sketchbook can go on show (a keepsake)")
	eq(FD.offers([kc]).size(), 0, "...and draws no offer")

func on_show_and_offers() -> void:
	fresh(77)
	GameState.minute = 600
	var a := add("hollis_bluebird_teapot")
	var b := add("hollis_bluebird_teapot")
	if GameState.booth.size() < 2:
		GameState.booth.resize(2)
	GameState.booth[0] = str(a.uid)
	GameState.booth[1] = str(b.uid)
	var pick := {}
	for c in FD.showcase_candidates(8):
		if str(c.ref) == str(a.uid):
			pick = c
	check(not pick.is_empty(), "the teapot is a candidate")
	var r := FD.hold([pick])
	check(BL.on_show(GameState.get_item(str(a.uid))), "shown: off the shelves today")
	check(not BL.on_show(GameState.get_item(str(b.uid))), "the other one isn't")
	check(DM.held_back().has(str(a.uid)), "Dot won't sell it today")
	var got_a := 0
	var got_b := 0
	var rng := RandomNumberGenerator.new()
	# rw18 round 2: the bluebird teapot is Mabel's story piece, withheld from her until she's a friend
	BL.cstate("mabel")
	RG.set_stage("mabel", 3)
	for i in 400:
		rng.seed = 1000 + i
		var u := BL.pick_item("mabel", rng, 80)
		if u == str(a.uid):
			got_a += 1
		elif u == str(b.uid):
			got_b += 1
	eq(got_a, 0, "no customer picks up the shown teapot today")
	check(got_b > 0, "they pick up the other (%d times in 400)" % got_b)
	GameState.day = 78
	check(not BL.on_show(GameState.get_item(str(a.uid))), "back on sale tomorrow")
	check(not DM.held_back().has(str(a.uid)), "Dot too")
	GameState.day = 77
	# the visitor's offer
	var offs: Array = r.offers
	eq(offs.size(), 1, "one offer for the one piece")
	var o: Dictionary = offs[0]
	check(int(o.price) >= int(round(float(o.value) * FD.OFFER_LO)) - 5 and int(o.price) <= int(round(float(o.value) * FD.OFFER_HI)) + 5,
		"above its value: %s for %s" % [Palette.money_str(int(o.price)), Palette.money_str(int(o.value))])
	var m0 := GameState.money
	var s0 := int(GameState.stats.get("sold_total", 0))
	check(FD.accept_offer(o), "sold to the visitor")
	eq(GameState.money, m0 + int(o.price), "the money in")
	eq(int(GameState.stats.get("sold_total", 0)), s0 + int(o.price), "booked as a sale")
	check(GameState.get_item(str(a.uid)).is_empty(), "the teapot's gone")
	check(not FD.accept_offer(o), "can't sell it twice")

func town_day_traffic() -> void:
	fresh(77)
	eq(Palette.weekday_short(70), Palette.weekday_short(77), "(day 70 is a Sunday too)")
	check(absf(BL.mall_factor(77) / BL.mall_factor(70) - MS.EVENT_VISIT.founders) < 0.001, "Founders' Day: more browsers (x%.2f)" % (BL.mall_factor(77) / BL.mall_factor(70)))
	check(absf(BL.mall_factor(49) - BL.mall_factor(42)) < 0.001, "the Window Walk's crowd stays at the windows (the mall's shut by then)")
	var ap := 80
	var e77 := DM.expected(ap, 77, 600, 780)
	var e70 := DM.expected(ap, 70, 600, 780)
	check(absf(e77 / e70 - MS.EVENT_VISIT.founders) < 0.01, "Dot's trickle on Founders' Day: the busier mall (%.1f vs %.1f)" % [e77, e70])
	GameState.flags["fd_minding"] = "founders"
	var e77c := DM.expected(ap, 77, 600, 780)
	GameState.flags.erase("fd_minding")
	check(e77c >= 3.0 * e70, "...and while you're at the case, the town at the booths (%.1f vs %.1f)" % [e77c, e70])
	# Dot minds the booth while you're at the case, even if she wasn't minding it
	GameState.give_starter_stock()
	var n := 0
	for it in GameState.inventory:
		if n >= GameState.booth.size():
			break
		if not LK.is_piece(str(it.id)):
			GameState.booth[n] = str(it.uid)
			n += 1
	check(n >= 3, "a stocked booth (%d)" % n)
	GameState.minute = 600
	GameState.dot_minding = {}
	check(not DM.is_on(), "Dot isn't minding")
	FD.mind_exhibition(180, "founders")
	eq(GameState.minute, 780, "the showing took three hours")
	check(not DM.is_on(), "and she's off again after")
	var lg: Dictionary = DM.state().get("log", {})
	eq(str(lg.get("event", "")), "founders", "her log knows it was Founders' Day")
	check(int(lg.get("visitors", 0)) >= 5, "half the town came through (%d browsers)" % int(lg.get("visitors", 0)))
	var line: Array = DM.dot_line(DM.summary(lg))
	check(str(line[0]).contains("Half the town"), "Dot's ledger line says so: %s" % str(line[0]))

func season_end_fold() -> void:
	# the expert's end: the whole set never shown (Dot's Sunday offer declined), a big year
	fresh(85)
	big_year()
	for id in LK.PIECES:
		give(id)
	MS.refresh()
	MS.data()["seen"] = MS.tier()
	eq(MS.tier(), 2, "a Destination going into the end")
	GameState.flags["season_over"] = true
	SE.begin_end()
	check(bool(GameState.flags.get("end_case_today", false)), "the whole set went in the case this morning")
	check(MS.has_exhibit(MS.FULL_SET_KEY), "exhibited")
	eq(MS.tier(), 3, "Landmark that morning (%d points)" % MS.points())
	eq(MS.tier_day(3), 85, "on the end morning")
	check(SE.fold_landmark(), "the Landmark is told inside the ending")
	eq(MS.scene_due(), 0, "no separate Landmark scene before it")
	var w := walk()
	check(w.labels.has("complete_today") and w.labels.has("mall_landmark_news"), "the ending tells both: %s" % str(w.labels))
	var txt := " ".join(PackedStringArray(w.lines))
	check(txt.contains("met last night") and not txt.contains("brass plaque by the front door now"), "the plaque is news, said once")
	# shown on Sunday (day 84), Landmark that night: the case line is the ordinary one, the news folded
	fresh(85)
	big_year()
	for id in LK.PIECES:
		give(id)
	GameState.day = 84
	FD.show_whole()
	GameState.day = 85
	MS.refresh()
	MS.data()["seen"] = 2
	GameState.flags["season_over"] = true
	SE.begin_end()
	check(not GameState.flags.has("end_case_today"), "already shown on Sunday")
	check(SE.fold_landmark(), "the night's Landmark folded in")
	w = walk()
	check(not w.labels.has("complete_today") and w.labels.has("mall_landmark_news"), "%s" % str(w.labels))
	# a Destination reached overnight still gets its own scene (Pearl, the Gazette); nothing to fold
	fresh(85)
	for id in ["larkspur_sugar_bowl", "larkspur_creamer", "larkspur_teapot", "larkspur_cake_stand"]:
		give(id)
	big_year()
	MS.refresh()
	MS.data()["seen"] = 1
	SE.begin_end()
	eq(MS.scene_due(), 2, "Destination's scene is due")
	check(not SE.fold_landmark(), "not folded")
	# a Landmark from long ago (continue mode, a later season end can't happen; the ending says "a plaque")
	fresh(85)
	for id in LK.PIECES:
		give(id)
	MS.data()["tier"] = 3
	MS.data()["seen"] = 3
	GameState.flags.erase("end_landmark_new")
	w = walk()
	check(w.labels.has("mall_landmark") and not w.labels.has("mall_landmark_news"), "an old Landmark: the plain line")
	# Start over's warning says what it overwrites
	fresh(85)
	GameState.flags["season_over"] = true
	check(SE.start_over_text().contains("replaces this save") and not SE.start_over_text().contains("free-play"), "Start over at the season's end: %s" % SE.start_over_text())
	SE.continue_year()
	check(SE.start_over_text().contains("free-play year ends here"), "...and in the free-play year: %s" % SE.start_over_text())

func week_names() -> void:
	eq(SE.week_name(84), "Week 12", "the season's last week")
	eq(SE.week_name(85), "Y2 · Week 1", "the free-play year, as the top bar says it")
	eq(SE.week_name_of(13), "Y2 · Week 1", "GameState.week() 13 (the Gazette's week)")
	eq(SE.week_name_of(3), "Week 3", "week 3")
	var chip := FileAccess.open("res://scenes/hub/trend_chip.gd", FileAccess.READ).get_as_text()
	check(chip.contains("week_name()") and not chip.contains("WEEK %d"), "the Gazette chip names the week the same way")

# =============================================================================================
# The season with DEST_ALT off (rw10's timelines + Founders' Day + the whole set on show)
# =============================================================================================
const TIMELINE := {
	"expert": [[1, "larkspur_sugar_bowl", "in"], [32, "larkspur_creamer", "in"], [39, "larkspur_cake_stand", "in"], [45, "larkspur_teapot", "in"], [83, "larkspur_vase", "in"]],
	"average": [[1, "larkspur_sugar_bowl", "in"], [33, "larkspur_creamer", "in"], [45, "larkspur_teapot", "in"], [58, "larkspur_cake_stand", "in"], [83, "larkspur_vase", "in"]],
	"careless": [[1, "larkspur_sugar_bowl", "in"], [9, "larkspur_sugar_bowl", "out:vivian"], [83, "larkspur_vase", "in"]],
	# (continue mode: the careless player's missing pieces back by Vivian's ways and the chains, rw9: ~week 19)
	"careless_late": [[1, "larkspur_sugar_bowl", "in"], [9, "larkspur_sugar_bowl", "out:vivian"], [83, "larkspur_vase", "in"],
		[98, "larkspur_creamer", "in"], [112, "larkspur_sugar_bowl", "in"], [119, "larkspur_cake_stand", "in"], [131, "larkspur_teapot", "in"]],
}
const SEASON_SEEDS := [99, 7]

## The story's pieces on their days, the Window Walk and Founders' Day (an expert reads the themes:
## FD.best_picks; the others show their priciest: FD.auto_picks), Dot's weekend offer taken, the hub's
## season end (begin_end: a whole set never shown goes in the case that morning).
func season_hook(tl: Array, log: Dictionary, picker := "auto") -> Callable:
	return func(d: int):
		# the hub's morning: a tier scene due plays (the season's end morning folds a Landmark instead)
		if d != GameState.SEASON_DAYS + 1:
			while MS.scene_due() > 0:
				MS.mark_scene(MS.scene_due())
		for ev in tl:
			if int(ev[0]) != d:
				continue
			var id := str(ev[1])
			if str(ev[2]) == "in":
				if LK.state(id) == "elsewhere":
					LC.recover(id, 0)
				else:
					GameState.story_give(id, "estate", 0)
			else:
				for it in GameState.inventory.duplicate():
					if str(it.id) == id and LK.is_genuine(it):
						it["sold_for"] = 650
						GameState.remove_item(str(it.uid), str(ev[2]).trim_prefix("out:"))
						GameState.add_money(650, "Sold " + str(ItemDB.get_def(id).name))
		if d == GameState.SEASON_DAYS + 1:
			# the hub's season end (the morning of day 85): continue
			SE.begin_end()
			while MS.scene_due() > 0 and MS.scene_due() < 3:
				MS.mark_scene(MS.scene_due())
			SE.fold_landmark()
			SE.prepare()
			SE.continue_year()
			log["end"] = {"variant": str(GameState.flags.end_variant), "tier": int(GameState.flags.end_tier), "case_today": GameState.flags.has("end_case_today"),
				"landmark_new": GameState.flags.has("end_landmark_new")}
		var ev := FD.due_event()
		if ev != "":
			var r := FD.hold(FD.best_picks() if picker == "best" else FD.auto_picks(), ev)
			log["%s_%d" % ["fd" if ev == "founders" else "fw", int(r.year)]] = r
		elif FD.whole_due():
			FD.show_whole()
			log["whole"] = d
		if FD.late_due():
			GameState.flags["late_ending_seen"] = d
			log["late"] = d

func season_reach() -> void:
	var reach := {}
	for p in ["careless", "average", "expert"]:
		reach[p] = []
		for sd in SEASON_SEEDS:
			var S = Sim.new()
			var log := {}
			S.day_hook = season_hook(TIMELINE[p], log, "best" if p == "expert" else "auto")
			# (one night past the season: the end morning's begin_end and the Landmark it may bring)
			var r: Dictionary = S.play(p, GameState.SEASON_DAYS + 1, sd)
			var days := [MS.tier_day(1), MS.tier_day(2), MS.tier_day(3)]
			reach[p].append(days)
			if p == "expert":
				check(bool(log.get("end", {}).get("landmark_new", false)), "expert: the Landmark told inside the ending, not as a scene before it")
				eq(int(log.get("end", {}).get("tier", -1)), 3, "expert: the ending at Landmark")
			if p == "average":
				eq(int(log.get("end", {}).get("tier", -1)), 2, "average: the ending at Destination")
			check(int(log.get("fw_1", {}).get("points", 0)) > 0, "%s: the Window Walk held" % p)
			print("rw11 %s seed %d: Talked about day %d, Destination day %d, Landmark day %d; Window Walk +%d (%d Larkspur, %d themed); Founders' Day +%d (%d Larkspur, %d themed); whole set shown day %d; end %s; %d points (%s); sold $%d, $%d%s" % [
				p, sd, days[0], days[1], days[2], int(log.get("fw_1", {}).get("points", 0)), int(log.get("fw_1", {}).get("lark", 0)), int(log.get("fw_1", {}).get("themed", 0)),
				int(log.get("fd_1", {}).get("points", 0)), int(log.get("fd_1", {}).get("lark", 0)), int(log.get("fd_1", {}).get("themed", 0)),
				int(log.get("whole", -1)), str(log.get("end", {})), MS.points(), str(MS.breakdown()), int(GameState.stats.get("sold_total", 0)), int(r.money), ", closed" if bool(r.over) else ""])
	for i in SEASON_SEEDS.size():
		var ex: Array = reach.expert[i]
		var av: Array = reach.average[i]
		var ca: Array = reach.careless[i]
		# round 2: the tiers spread out, and the expert and the average trader no longer arrive together
		check(int(ex[1]) >= 50 and int(ex[1]) <= 56, "expert: Destination in week 8, after the Window Walk (day %d)" % int(ex[1]))
		check(int(av[1]) >= 57 and int(av[1]) <= 63, "average: Destination in week 9, with a fourth piece (day %d)" % int(av[1]))
		check(int(av[1]) - int(ex[1]) >= 5, "the expert gets there a week or so sooner (%d vs %d)" % [int(ex[1]), int(av[1])])
		eq(int(ex[2]), GameState.SEASON_DAYS + 1, "expert: Landmark on the season's end morning (the whole set shown Sunday, a big year's trade)")
		check(int(av[2]) < 0, "average: no Landmark in the season (it comes in the free-play year: average_continue)")
		check(int(ca[0]) > 0 and int(ca[1]) < 0 and int(ca[2]) < 0, "careless: Talked about, no Destination in the season (days %s)" % str(ca))
		check(int(ex[1]) <= GameState.SEASON_DAYS - 28, "Destination lives four weeks or more of the season (from day %d)" % int(ex[1]))

## The average trader after the season: Landmark in the free-play year (the next Window Walk at the latest).
func average_continue() -> void:
	var S = Sim.new()
	var log := {}
	S.day_hook = season_hook(TIMELINE.average, log)
	S.play("average", 140, 99)
	check(MS.tier_day(3) > GameState.SEASON_DAYS + 1 and MS.tier_day(3) <= 140, "average: Landmark in the free-play year (day %d)" % MS.tier_day(3))
	print("rw11 average continue seed 99: Destination day %d, Landmark day %d, %d points (%s)" % [MS.tier_day(2), MS.tier_day(3), MS.points(), str(MS.breakdown())])

func continue_mode() -> void:
	var S = Sim.new()
	var log := {}
	S.day_hook = season_hook(TIMELINE.careless_late, log)
	var r: Dictionary = S.play("careless", 161, 99)
	eq(GameState.day, 162, "continue mode ran to Founders' Day year 2 (day 161) and through the night")
	check(not bool(r.over), "no closing")
	check(bool(GameState.flags.get("season_over", false)), "the season ended once")
	check(SE.in_free_play(), "and went on in continue mode")
	eq(str(log.get("end", {}).get("variant", "")), "modest", "the careless season ended modest")
	var late_rents: Array = []
	for e in GameState.rent_log:
		if int(e.get("week", 0)) > 12:
			late_rents.append(int(e.get("amount", 0)))
	eq(late_rents.size(), 11, "eleven rent nights after week 12 (weeks 13-23): %s" % str(late_rents))
	var flat := true
	for a in late_rents:
		if a != GameState.rent_for_week(12):
			flat = false
	check(flat, "every one at the week-12 level: %s" % str(late_rents))
	check(log.has("fd_1") and log.has("fd_2"), "Founders' Day in both years")
	eq(int(log.get("whole", -1)), 132, "the whole set on show the first weekend after it's whole (Sat day 132)")
	check(MS.tier() >= 2, "a Destination after the season (%s)" % MS.tier_name())
	eq(MS.tier(), 3, "and a Landmark after week 12 (day %d, %d points)" % [MS.tier_day(3), MS.points()])
	check(MS.tier_day(3) > GameState.SEASON_DAYS, "(after the season)")
	check(log.has("fw_2"), "year 2's Window Walk (day 133)")
	eq(int(log.get("late", -1)), 133, "the late epilogue the morning after it went on show")
	print("rw11 continue: careless Talked about day %d, Destination day %d, Landmark day %d, $%d at day 161; %d points (%s); rents after week 12 %s" % [
		MS.tier_day(1), MS.tier_day(2), MS.tier_day(3), int(r.money), MS.points(), str(MS.breakdown()), str(late_rents)])
