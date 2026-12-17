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
##   usual days, Founders' Day on day 77 and the whole set on show the weekend it's complete

const LK := preload("res://autoload/larkspur.gd")
const LC := preload("res://autoload/lark_chains.gd")
const MS := preload("res://autoload/mall_standing.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const FD := preload("res://scenes/hub/founders_day.gd")
const SE := preload("res://scenes/hub/season_end.gd")
const Sim := preload("res://tests/lib/econ_sim.gd")

const RUN_ID := "rw11_fixed_run"

func run() -> void:
	BL.register_cast()
	calendar()
	founders_standing()
	dest_needs_exhibit()
	landmark_full_set()
	later_exhibition()
	ending_variants()
	ending_walk()
	late_ending()
	start_over()
	old_saves()
	rent_after_season()
	season_reach()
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
	GameState.stats["sold_total"] = 30000
	check(MS.points() >= MS.DEST_ALT, "plenty of points (%d)" % MS.points())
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
	eq(MS.refresh(), 3, "Landmark (%d points)" % MS.points())
	eq(int(GameState.flags.get("fd_whole_day", -1)), 161, "the day it went on show")
	# all five but not shown: no Landmark
	fresh(100)
	good_name()
	for id in LK.PIECES:
		give(id)
	GameState.add_standing("exhibit", 10, "founders_1")
	check(MS.points() >= MS.LANDMARK, "points enough (%d)" % MS.points())
	eq(MS.refresh(), 2, "five held, not shown together: Destination")
	check(MS.next_hint().contains("whole set on show"), "the hint says so: %s" % MS.next_hint())
	FD.show_whole()
	eq(MS.refresh(), 3, "shown: Landmark")

func later_exhibition() -> void:
	# continue mode: the set made whole on a Wednesday (day 108); Dot asks on the weekend
	fresh(108)
	good_name()
	GameState.flags["season_over"] = true
	GameState.flags["free_play"] = true
	GameState.add_standing("exhibit", 8, "founders_1")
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
	# in the season: the finale's vase on Saturday (83) -> Sunday 84
	fresh(83)
	good_name()
	for id in LK.PIECES:
		give(id)
	check(FD.whole_due(), "the finale's Saturday: the whole set can go on show")
	GameState.day = 84
	check(FD.whole_due(), "or on the season's last Sunday")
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
	for l in ["notice", "day", "whole_offer", "whole_auto"]:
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

## The story's pieces on their days, Founders' Day, Dot's weekend offer taken, the hub's season end.
func season_hook(tl: Array, log: Dictionary) -> Callable:
	return func(d: int):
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
			SE.prepare()
			SE.continue_year()
			log["end"] = {"variant": str(GameState.flags.end_variant), "tier": int(GameState.flags.end_tier)}
		if FD.due_today():
			var r := FD.hold(FD.auto_picks())
			log["fd_%d" % int(r.year)] = r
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
			S.day_hook = season_hook(TIMELINE[p], log)
			var r: Dictionary = S.play(p, GameState.SEASON_DAYS, sd)
			var days := [MS.tier_day(1), MS.tier_day(2), MS.tier_day(3)]
			reach[p].append(days)
			print("rw11 %s seed %d: Talked about day %d, Destination day %d, Landmark day %d; Founders' Day +%d (%d Larkspur, %d in the showcase); %d points (%s); $%d%s" % [
				p, sd, days[0], days[1], days[2], int(log.get("fd_1", {}).get("points", 0)), int(log.get("fd_1", {}).get("lark", 0)),
				int(GameState.flags.get("fd_show", 0)), MS.points(), str(MS.breakdown()), int(r.money), ", closed" if bool(r.over) else ""])
	for i in SEASON_SEEDS.size():
		var ex: Array = reach.expert[i]
		var av: Array = reach.average[i]
		var ca: Array = reach.careless[i]
		eq(int(ex[1]), 78, "expert: Destination the night of Founders' Day (scene on Monday, day 78)")
		eq(int(av[1]), 78, "average: Destination via Founders' Day, in the season")
		check(int(ex[2]) > 0 and int(ex[2]) <= GameState.SEASON_DAYS + 1, "expert: Landmark the season's last night, the whole set shown on Sunday (day %d)" % int(ex[2]))
		check(int(av[2]) > 0 and int(av[2]) <= GameState.SEASON_DAYS + 1, "average: Landmark too, with the finale's vase (day %d)" % int(av[2]))
		check(int(ca[0]) > 0 and int(ca[1]) < 0 and int(ca[2]) < 0, "careless: Talked about, no Destination in the season (days %s)" % str(ca))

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
	eq(int(log.get("late", -1)), 133, "the late epilogue the morning after it went on show")
	print("rw11 continue: careless Talked about day %d, Destination day %d, Landmark day %d, $%d at day 161; rents after week 12 %s" % [
		MS.tier_day(1), MS.tier_day(2), MS.tier_day(3), int(r.money), str(late_rents)])
