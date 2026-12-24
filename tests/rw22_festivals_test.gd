extends "res://tools/test_base.gd"
## Rework step 22: the town's festivals (scenes/hub/festivals.gd, festival_card.gd, festival_flyer.gd,
## data/story/rw22_festivals.vn).
## - the calendar: Porch Sale Saturday day 20, the Harvest Social 62, Candle Boats 69, every 84 days (104/146/153);
##   all Saturdays (r2: never a rent night); none on a story beat's day (the season's set pieces and chapter days),
##   never the finale weekend
## - held only in the season or when playing on; the story-day guard: a festival is a "town" day for chapters,
##   favours, Vivian's stall and the late game's mornings while you can still go or once you went (not once it's
##   over unvisited, or you said no); CH.story_day(d, false) ignores it
## - rent the night after (r2): the confirm and the card say it; porch picks never leave the till short of it
## - the flyer: the day before (tomorrow), on the day (from its hour, until it's too late), once you went
## - each festival's twist: porch tables (priced off the real thing, nothing appraised, copies possible, never a
##   Larkspur piece, the same tables if you look twice), buying spends and adds each piece once; the raffle prize
##   leaves your stock and lifts the Nest's name by its worth (capped); the Candle Boats table (town / pottery
##   pieces only, two at most, scored by link strength) and Hazel's write-up of the FIRST piece when the Society's
##   open; once a year each (no farming). r2: the raffle shows and sorts by what you know (never a copy's secret),
##   settles by the real worth; the good porch table (rare, half price, a real chance of a copy); the hall's week
##   of browsers
## - the partner row "The town's festivals" in the Mall Standing; the night's news names it
## - the scenes: every branch walks to its end with the VN's own conditions; year 2 and year 3 lines differ; Walt's
##   first-time lines once
## - save / load keeps what came of a festival
## (the festival-goer in the econ sim: tests/rw22_festival_econ_test.gd)

const FS := preload("res://scenes/hub/festivals.gd")
const FD := preload("res://scenes/hub/founders_day.gd")
const MS := preload("res://autoload/mall_standing.gd")
const CH := preload("res://autoload/chapters.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const HS := preload("res://autoload/society.gd")
const LK := preload("res://autoload/larkspur.gd")
const SE := preload("res://scenes/hub/season_end.gd")

func run() -> void:
	calendar()
	held_and_guard()
	flyer()
	porch()
	social()
	boats()
	standing_news()
	scenes()
	save_load()

func fresh(d: int, money := 5000) -> void:
	GameState.new_game()
	GameState.autosave_enabled = false
	GameState.stats["run_id"] = "rw22_fest"
	GameState.day = d
	GameState.minute = 480
	GameState.money = money

func add(id: String, auth := true) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var it := ItemDB.make_instance(id, "estate", rng)
	it["authentic"] = auth
	it["condition"] = 90
	it["dirt"] = 5
	GameState.add_item(it)
	return it

func calendar() -> void:
	eq(FS.on(20), "porch", "Porch Sale Saturday, day 20")
	eq(FS.on(62), "social", "the Harvest Social, day 62")
	eq(FS.on(69), "boats", "Candle Boats, day 69")
	eq([FS.on(104), FS.on(146), FS.on(153), FS.on(188)], ["porch", "social", "boats", "porch"], "every 84 days")
	for k in FS.ORDER:
		for y in [1, 2, 3]:
			eq(Palette.weekday(FS.day_of(k, y)), "Saturday", "%s year %d is a Saturday" % [k, y])
			check(FS.day_of(k, y) % 7 != 0, "...never a rent night (day %d)" % FS.day_of(k, y))
		eq(FS.year_of(FS.day_of(k, 2), k), 2, "%s: year 2 on day %d" % [k, FS.day_of(k, 2)])
		eq(FS.year_of(FS.day_of(k, 2) - 1, k), 2, "...and the days before it count to year 2")
		# never on the Window Walk or Founders' Day, nor a big story beat's window
		var d := FS.day_of(k, 1)
		eq(MS.event_on(d), "", "%s isn't a town exhibition day" % k)
		for b in SD.beats():
			# (a long catch-up window, like chapter one's card, plays on its first morning)
			if (b.has("event") or b.has("chapter") or CH.BIG_BEATS.has(str(b.id))) and SD._until(b) < 90:
				check(d < int(b.day) or d > SD._until(b), "%s (day %d) clear of %s (%d-%d)" % [k, d, str(b.id), int(b.day), SD._until(b)])
	var nx := FS.next_from(63)
	eq([str(nx.k), int(nx.day)], ["boats", 69], "next after 62: Candle Boats on 69")
	eq(FS.on(21), "", "nothing on day 21")
	eq(FS.year_of(21, "porch"), 2, "the day after year 1's porch sale counts toward year 2's (year_of: today's or the next)")

func held_and_guard() -> void:
	fresh(20)
	check(FS.held_on(20), "held in the season")
	eq(FS.today(), "porch", "today: the porch sale")
	eq(CH.story_day(20), "town", "a festival is a town day for the story-day guard while you can still go")
	eq(CH.story_day(20, false), "", "...and the festival's own guard doesn't count itself")
	eq(CH.story_day(21), "", "an ordinary day after it")
	# r2: over and unvisited: the friends get the rest of the day back
	GameState.minute = 760
	eq(CH.story_day(20), "", "the porches packed up and you didn't go: not a town day any more")
	GameState.minute = 600
	GameState.flags["fs_skip_20"] = 1
	eq(CH.story_day(20), "", "...nor once you've said no")
	GameState.flags.erase("fs_skip_20")
	FS.attend("porch", [], false)
	eq(CH.story_day(20), "town", "...but it is once you went (the day's the town's)")
	# the Harvest Social's morning, before the hall opens: the morning's still the friends'
	fresh(62)
	GameState.minute = 9 * 60
	eq(CH.story_day(62), "", "the Harvest Social's morning, before it opens: not a town day yet")
	GameState.minute = 13 * 60
	eq(CH.story_day(62), "town", "...and a town day while the hall's open")
	fresh(19)
	eq(CH.story_day(20), "town", "tomorrow's festival is a town day ahead")
	# the season over and not playing on: no festivals
	fresh(104)
	GameState.flags["season_over"] = true
	check(not FS.held_on(104), "after the season's end without Continue: none")
	eq(CH.story_day(104), "", "...and no town day either")
	SE.continue_year()
	check(FS.held_on(104), "playing on: year 2's porch sale")
	# a beat's day owns it: a big beat played today
	fresh(62)
	GameState.flags["beat_ch2_end_at"] = 62 * 1440 + 500
	check(not FS.held_on(62), "a big beat played today: no festival")
	GameState.flags.erase("beat_ch2_end_at")
	check(FS.held_on(62), "...without it, the Social")
	GameState.flags["game_over"] = true
	check(not FS.held_on(62), "game over: none")
	# r2: held_on remembers its answer for the frame and the state of the day, and sees a change
	fresh(62)
	check(FS.held_on(62), "held")
	GameState.flags["game_over"] = true
	check(not FS.held_on(62), "...a flag change in the same frame is seen")

func flyer() -> void:
	fresh(19)
	GameState.minute = 600
	var f := FS.flyer()
	check(bool(f.get("tomorrow", false)) and str(f.k) == "porch", "the day before: tomorrow's flyer")
	check(not bool(f.can), "...you can't go yet")
	var line := FS.morning_line()
	check(line.begins_with("Tomorrow: Porch Sale Saturday"), "the morning's word: %s" % line)
	eq(FS.morning_line(), "", "once a day")
	# r2: the flyer's status fits its paper (short forms)
	fresh(20)
	eq(str(FS.flyer().status), "Tap to go · 2½ h", "short status: %s" % str(FS.flyer().status))
	FS.attend("porch", [], false)
	eq(str(FS.flyer().status), "You went this year", "went: %s" % str(FS.flyer().status))
	for st in ["Tap to go · 2½ h", "From 5:00 PM · 1½ h", "You went this year", "Too late to set off", "Over for this year", "Tomorrow, 8 AM till 1", "Tomorrow, 1 till 6"]:
		check(Palette.font_hand.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x <= 196 - 18, "'%s' fits the flyer at its smallest size" % st)
	# r2: rent the night after a festival, said and kept
	fresh(20, 300)
	var rl := FS.rent_line()
	check(rl.contains("tomorrow night") and rl.contains("short"), "the rent line the day before rent, till short: %s" % rl)
	eq(FS.rent_keep(), GameState.rent_for_week(3), "keeps week 3's rent")
	fresh(17, 300)
	eq(FS.rent_line(), "", "no rent line further off")
	fresh(69)
	GameState.minute = 600
	eq(FS.enter_reason("boats"), "early", "Candle Boats: too early at 10 AM")
	check(str(FS.flyer().status).begins_with("From 5:00 PM"), "flyer: %s" % str(FS.flyer().status))
	GameState.minute = 1020
	eq(FS.enter_reason("boats"), "", "from 5 PM")
	check(bool(FS.flyer().can), "...the flyer goes")
	GameState.minute = 1200
	eq(FS.enter_reason("boats"), "late", "too late at 8 PM")
	fresh(20)
	GameState.minute = 760
	eq(FS.enter_reason("porch"), "late", "porches packing up after 12")
	# too late to set off isn't over yet: that's when its own hours end
	for c in [[20, 720, 780], [62, 990, 1080], [69, 1170, 1260]]:
		fresh(c[0])
		for m in [[c[1], "Tap to go"], [c[1] + 1, "Too late to set off"], [c[2] - 1, "Too late to set off"], [c[2], "Over for this year"]]:
			GameState.minute = m[0]
			var fl := FS.flyer()
			check(str(fl.status).begins_with(m[1]), "%s, %s: %s" % [str(fl.title), Palette.time_str(m[0]), str(fl.status)])
			eq(bool(fl.can), m[1] == "Tap to go", "...and whether you can go")
	fresh(21)
	check(FS.flyer().is_empty(), "no flyer the day after")
	fresh(61)
	GameState.minute = 600
	check(bool(FS.flyer().get("tomorrow", false)) and str(FS.flyer().k) == "social", "the day before the Social")

func porch() -> void:
	fresh(20, 3000)
	var t1 := FS.porch_tables()
	var t2 := FS.porch_tables()
	eq(t1.size(), FS.PORCH_TABLES, "five tables")
	var ids1: Array = []
	var ids2: Array = []
	for t in t1:
		ids1.append([str(t.inst.id), int(t.price), str(t.who)])
	for t in t2:
		ids2.append([str(t.inst.id), int(t.price), str(t.who)])
	eq(ids1, ids2, "the same tables if you look twice")
	var town := false
	for t in t1:
		var it: Dictionary = t.inst
		check(not LK.is_piece(str(it.id)) and str(ItemDB.get_def(str(it.id)).get("set_id", "")) != "larkspur", "never a Larkspur piece (%s)" % str(it.id))
		check(not bool(it.get("appraised", false)), "nothing on a porch is appraised")
		var basis := FS.worth_as_real(it)
		check(int(t.price) <= maxi(2, int(ceil(basis * FS.PORCH_HI)) + 5) and int(t.price) >= 2, "priced off the real thing: $%d for a $%d piece" % [int(t.price), basis])
		if FD.THEME_TOWN.has(str(it.id)):
			town = true
		if bool(t.good):
			check(int(ItemDB.get_def(str(it.id)).get("rarity", 1)) >= 3, "the good table's piece is rare (%s)" % str(it.id))
			check(absf(float(t.price) / maxf(1.0, float(basis)) - FS.GOOD_FRAC) <= 0.1, "...at about half its worth as the real thing ($%d / $%d)" % [int(t.price), basis])
	check(town, "one table has the town's own past on it")
	eq(t1.filter(func(t): return bool(t.good)).size(), 1, "one good table")
	# the good table is a copy about GOOD_COPY of the time across saves (a real risk, not a sure thing)
	var copies := 0
	for i in 60:
		GameState.stats["run_id"] = "rw22_good_%d" % i
		for t in FS.porch_tables():
			if bool(t.good) and not bool(t.inst.get("authentic", true)):
				copies += 1
	check(copies >= 12 and copies <= 36, "the good table's piece is a copy in %d of 60 saves (about %d%%)" % [copies, int(FS.GOOD_COPY * 100)])
	GameState.stats["run_id"] = "rw22_fest"
	# another save, another year: other tables
	GameState.stats["run_id"] = "rw22_other"
	var t3 := FS.porch_tables()
	var ids3: Array = []
	for t in t3:
		ids3.append([str(t.inst.id), int(t.price), str(t.who)])
	check(ids3 != ids1, "another save rolls other tables")
	GameState.stats["run_id"] = "rw22_fest"
	var n0 := GameState.inventory.size()
	var m0 := GameState.money
	var cost := int(t1[0].price) + int(t1[3].price)
	var nb0 := (GameState.notebook.get(str(t1[0].inst.id), {}).get("seen_prices", []) as Array).size()
	var r := FS.attend("porch", [0, 3], false)
	eq((GameState.notebook.get(str(t1[0].inst.id), {}).get("seen_prices", []) as Array).size(), nb0, "porch prices stay out of the notebook's price range")
	eq(int(r.n), 2, "two bought")
	eq(GameState.money, m0 - cost, "paid what the tables asked ($%d)" % cost)
	eq(GameState.inventory.size(), n0 + 2, "two pieces home")
	var uids := {}
	for it in GameState.inventory:
		check(not uids.has(str(it.uid)), "no duplicate uid %s" % str(it.uid))
		uids[str(it.uid)] = true
		check(not str(it.uid).begins_with("porch_"), "a real uid, not the table's")
	eq(int(r.pts), 0, "the porch sale is sourcing: no standing")
	var r2 := FS.attend("porch", [1, 2], false)
	check(bool(r2.get("again", false)), "once a year: a second go does nothing")
	eq(GameState.inventory.size(), n0 + 2, "...and buys nothing")
	# time: 2.5 hours when it's played for real
	fresh(20, 50)
	var m := GameState.minute
	var r3 := FS.attend("porch", [0, 1, 2, 3, 4])
	eq(GameState.minute - m, 150, "two and a half hours")
	check(GameState.money >= 0, "never spends what's not in the till ($%d, bought %d)" % [GameState.money, int(r3.n)])
	# r2: the day before rent, the tables never take the rent money
	var rent := GameState.rent_for_week(3)
	fresh(20, rent + 40)
	var r4 := FS.attend("porch", [0, 1, 2, 3, 4], false)
	check(GameState.money >= rent, "the porch sale leaves tomorrow's rent in the till ($%d left, rent $%d, bought %d)" % [GameState.money, rent, int(r4.n)])
	fresh(20, rent + 40)
	check(not FS.porch_affordable(0, 41) and FS.porch_affordable(0, 40), "porch_affordable keeps the rent back")

func social() -> void:
	fresh(62)
	var cheap := add("souvenir_mug")
	var fine := add("mantel_clock")
	var lk := GameState.story_give("larkspur_creamer", "estate", 0)
	GameState.flags["keepsake_test"] = 1
	var c := FS.prize_candidates()
	var refs: Array = []
	for x in c:
		refs.append(str(x.ref))
	check(not refs.has(str(lk.get("uid", "x"))), "the Larkspur creamer is never a raffle prize")
	check(refs.has(str(fine.uid)), "your stock can be")
	eq(FS.social_points({}), FS.SOCIAL_GO, "just coming: +%d" % FS.SOCIAL_GO)
	var best: Dictionary = {}
	for x in c:
		if str(x.ref) == str(fine.uid):
			best = x
	var real := ItemDB.market_value(fine)
	var want := mini(FS.SOCIAL_CAP, FS.SOCIAL_GO + FS.prize_points(real, FD.theme_of(str(fine.id))))
	var p0 := MS.points()
	var r := FS.attend("social", [best], false)
	eq(int(r.pts), want, "the prize by its real worth ($%d): +%d" % [real, want])
	check(absf(FS.factor(63) - (1.0 + FS.social_boost(real))) < 0.001 and FS.social_boost(real) > 0.0, "the hall talks: +%d%% browsers the week after" % int(round(FS.social_boost(real) * 100.0)))
	eq(FS.factor(62 + FS.SOCIAL_BOOST_DAYS + 1), 1.0, "...for a week")
	check(GameState.get_item(str(fine.uid)).is_empty(), "the prize left your stock")
	eq(MS.points() - p0, want, "the Nest's name +%d" % want)
	eq(int(MS.data().extra.get("festivals", 0)), want, "on the festivals' partner row")
	var found := false
	for row in MS.breakdown():
		if str(row[0]) == "The town's festivals":
			found = true
	check(found, "the card lists The town's festivals")
	eq(int(GameState.stats.get("sold_total", 0)), 0, "a gift isn't a sale")
	var r2 := FS.attend("social", [], false)
	check(bool(r2.get("again", false)), "once a year")
	eq(MS.points() - p0, want, "...no more points")
	# the cap: the finest prize with friends among the regulars
	check(FS.social_points({"pts": 9}) <= FS.SOCIAL_CAP, "capped at %d" % FS.SOCIAL_CAP)
	# r2: points scale with worth; a story only counts on a prize worth giving
	check(FS.prize_points(20, {"kind": "town"}) == 1 and FS.prize_points(160, {}) == 3 and FS.prize_points(700, {}) == 5, "a $20 souvenir +1 even with a story; $160 +3; $700 +5")
	check(FS.prize_points(80, {"kind": "town"}) == 3, "a $80 piece with a story: +3")
	# r2: the card never tells a copy's secret; the hall settles by what it's really worth
	fresh(62)
	var fake := add("mantel_clock", false)
	var shown: Dictionary = {}
	for x in FS.prize_candidates():
		if str(x.ref) == str(fake.uid):
			shown = x
	check(not shown.is_empty(), "an uncaught copy is on the card")
	eq(int(shown.value), FS.worth_as_real(fake), "...at what it'd be worth as the real thing ($%d), not its copy price ($%d)" % [FS.worth_as_real(fake), ItemDB.market_value(fake)])
	var rf := FS.attend("social", [shown], false)
	eq(int(rf.pts), mini(FS.SOCIAL_CAP, FS.SOCIAL_GO + FS.prize_points(int(rf.value), {})), "...and earns a copy's points (+%d, not +%d)" % [int(rf.pts), FS.SOCIAL_GO + int(shown.pts)])
	check(int(rf.pts) < FS.SOCIAL_GO + int(shown.pts), "...fewer than the card guessed")
	fresh(62)
	var known := add("mantel_clock", false)
	known["repro_known"] = true
	for x in FS.prize_candidates():
		if str(x.ref) == str(known.uid):
			eq(int(x.value), ItemDB.market_value(known), "a copy you caught shows at its copy price")
	# year 2: the same again, on its own key
	fresh(146)
	GameState.flags["free_play"] = true
	GameState.flags["season_over"] = true
	var r3 := FS.attend("social", [], false)
	eq(int(r3.y), 2, "year 2's Social")
	check(FS.went("social", 2) and not FS.went("social", 1), "kept by year")

func boats() -> void:
	fresh(69)
	GameState.minute = 1020
	var mug := add("souvenir_mug")
	var lamp := add("railway_lantern")
	var plain := add("mantel_clock")
	var copy := add("postcard_falls", false)
	copy["repro_known"] = true
	var c := FS.table_candidates()
	var refs: Array = []
	for x in c:
		refs.append(str(x.ref))
	check(refs.has(str(mug.uid)) and refs.has(str(lamp.uid)), "the town's past goes on the table")
	check(not refs.has(str(plain.uid)), "a plain piece doesn't")
	check(not refs.has(str(copy.uid)), "a known copy stays home")
	eq(FS.boats_points([]), FS.BOATS_GO, "just watching: +%d" % FS.BOATS_GO)
	eq(FS.boats_points([{"pts": 2}, {"pts": 2}, {"pts": 2}]), FS.BOATS_GO + 4, "two pieces at most count")
	# r2: link strength: the town's 1, the river's own finds / the pottery's 2, +1 with papers
	eq(FS.boat_points(mug), 1, "a souvenir mug: the town's past, +1")
	var jug := add("lpw_jug")
	eq(FS.boat_points(jug), 2, "a works jug off the riverbank: +2")
	jug["hs_doc"] = {"day": 60}
	eq(FS.boat_points(jug), 3, "...with the Society's papers: +3")
	GameState.remove_item(str(jug.uid))
	# Hazel writes up the FIRST one you put out, when the Society's open
	HS.open_now()
	var lamp_v0 := ItemDB.market_value(lamp)
	var first: Dictionary = {}
	var second: Dictionary = {}
	for x in c:
		if str(x.ref) == str(mug.uid):
			first = x
		elif str(x.ref) == str(lamp.uid):
			second = x
	var want := FS.BOATS_GO + FS.boat_points(mug) + FS.boat_points(lamp)
	eq(HS.block_reason(lamp, "research"), "", "the lantern is one Hazel would look up")
	var r := FS.attend("boats", [second, first], false)
	eq(int(r.pts), want, "two on the table, by link strength")
	check(str(r.hazel) != "", "Hazel wrote one up (%s)" % str(r.hazel))
	check(lamp.has("hs_doc") and not mug.has("hs_doc"), "the first one out (the lantern), not the second")
	check(GameState.get_item(str(lamp.uid)).size() > 0 and GameState.get_item(str(mug.uid)).size() > 0, "the pieces come home (shown, not given)")
	check(ItemDB.market_value(lamp) >= lamp_v0, "...worth no less")
	eq(int(GameState.flags.get("fs_hazel", 0)), 1, "the scene's flag: written up")
	# the Society closed to you: no write-up
	fresh(69)
	var mug2 := add("souvenir_mug")
	var r2 := FS.attend("boats", FS.table_candidates(), false)
	eq(str(r2.hazel), "", "no Society, no write-up")
	check(not mug2.has("hs_doc"), "...nothing documented")
	# a copy she finds out at the table
	fresh(69)
	HS.open_now()
	var fake := add("railway_lantern", false)
	var r3 := FS.attend("boats", FS.table_candidates(), false)
	check(bool(r3.copy) and bool(fake.get("repro_known", false)), "Hazel finds out a copy (and says so)")
	eq(int(GameState.flags.get("fs_hazel", 0)), 2, "the scene's flag: a copy")

func standing_news() -> void:
	fresh(62)
	MS.snapshot()
	FS.attend("social", [], false)
	var n := MS.night_news()
	check(str(n.line).find("the town's festivals") >= 0, "the night's word names the festivals: %s" % str(n.line))

## Walks a label of a .vn with the VN parser's conditions (first option at a choice), returns the lines.
func walk(script: String, label: String) -> Dictionary:
	var sc := VNParser.parse(FileAccess.get_file_as_string("res://data/story/%s.vn" % script))
	eq(sc.errors, [], "%s parses" % script)
	var pc := int(sc.labels.get(label, -1))
	check(pc >= 0, "%s has %s" % [script, label])
	var out := {"lines": [], "speakers": [], "ended": false}
	var steps := 0
	while pc >= 0 and pc < sc.cmds.size() and steps < 500:
		steps += 1
		var cmd: Dictionary = sc.cmds[pc]
		pc += 1
		match str(cmd.t):
			"jump":
				pc = int(sc.labels.get(str(cmd.target), -1))
			"if":
				if VNParser.eval_cond(str(cmd.cond)):
					pc = int(sc.labels.get(str(cmd.target), -1))
			"say":
				out.lines.append(VN._interp(str(cmd.text)))
				if str(cmd.who) != "":
					out.speakers.append(str(cmd.who))
			"end":
				out.ended = true
				break
	return out

func scenes() -> void:
	fresh(62)
	var seen := {}
	for y in [1, 2, 3]:
		GameState.flags["fs_year"] = y
		for k in FS.ORDER:
			var w := walk("rw22_festivals", k)
			check(bool(w.ended) and (w.lines as Array).size() >= 3, "%s year %d plays to its end (%d lines)" % [k, y, (w.lines as Array).size()])
			var key := str(w.lines[0]) if y < 3 else " ".join(w.lines)
			check(not seen.has(key), "%s year %d has its own lines" % [k, y])
			seen[key] = true
			if y >= 3:
				var all := " ".join(w.lines)
				for stale in ["Second year back", "this year", "next year"]:
					check(not all.contains(stale), "%s year %d: no '%s'" % [k, y, stale])
	GameState.flags["fs_year"] = 1
	# every outcome branch
	for pz in [0, 1, 3]:
		GameState.flags["fs_prize"] = pz
		GameState.flags["fs_prize_name"] = "Mantel Clock"
		for st in [0, 1, 3]:
			GameState.flags["rg_walt"] = st
			var w := walk("rw22_festivals", "social_end")
			check(bool(w.ended), "social_end prize %d walt %d" % [pz, st])
			var txt := " ".join(w.lines)
			check(txt.find("{") < 0, "no token left: %s" % txt.substr(0, 80))
			if st == 0:
				check(not (w.speakers as Array).has("walt"), "Walt doesn't speak before you know him")
			else:
				check((w.speakers as Array).has("walt"), "Walt at the Social (stage %d)" % st)
				for again in [false, true]:
					GameState.flags["fs_walt%d_seen" % st] = 1 if again else 0
					var ww := walk("rw22_festivals", "social_end")
					var wt := " ".join(ww.lines)
					if again:
						check(not wt.contains("First Social I've come to without a partner") and not wt.contains("promised to learn it"), "Walt's first-time line only once (stage %d)" % st)
					else:
						check(wt.contains("First Social") if st == 1 else wt.contains("promised to learn it"), "Walt's first time (stage %d)" % st)
				GameState.flags.erase("fs_walt1_seen")
				GameState.flags.erase("fs_walt3_seen")
			if pz > 0:
				check(txt.find("Mantel Clock") >= 0, "the prize named")
	for n in [0, 1, 3]:
		GameState.flags["fs_porch_n"] = n
		check(bool(walk("rw22_festivals", "porch_end").ended), "porch_end %d" % n)
	for hz in [0, 1]:
		GameState.flags["fs_hazel_on"] = hz
		var w := walk("rw22_festivals", "boats")
		eq((w.speakers as Array).has("hazel"), hz == 1, "Hazel at the landing only once you know the Society (%d)" % hz)
	for sh in [0, 1]:
		for hz in [0, 1, 2]:
			GameState.flags["fs_shown"] = sh
			GameState.flags["fs_hazel"] = hz
			check(bool(walk("rw22_festivals", "boats_end").ended), "boats_end shown %d hazel %d" % [sh, hz])
	# spoiler check: nothing here names Agnes, Vivian's family or the charger
	var src := FileAccess.get_file_as_string("res://data/story/rw22_festivals.vn")
	for bad in ["Agnes", "grandmother", "charger", "Celia", "Sorrel", "Karl"]:
		check(src.find(bad) < 0, "the festivals' scenes don't name %s" % bad)
	# the Window Walk and Founders' Day in a free-play year have their own openings
	GameState.flags["fd_year"] = 2
	GameState.flags["fd_lark"] = 2
	var fd2 := walk("rw11_founders", "day")
	check(str(fd2.lines[0]).find("comes round again") >= 0, "Founders' Day year 2: %s" % str(fd2.lines[0]))
	check(not " ".join(fd2.lines).contains("I came to see if it was true"), "...without June's first-time line")
	GameState.flags["vivian_booth"] = 60
	check((walk("rw11_founders", "day").speakers as Array).has("vivian"), "...Vivian from booth nineteen")
	GameState.flags["fw_year"] = 2
	var fw2 := walk("rw11_founders", "window")
	check(" ".join(fw2.lines).contains("They always do lawnmowers"), "the Window Walk year 2")
	check(not " ".join(fw2.lines).contains("Two years running"), "...with no count of years in it")
	check(not " ".join(fw2.lines).contains("I had to see it for myself"), "...without June's first-time line")
	GameState.flags["fd_year"] = 1
	GameState.flags["fw_year"] = 1
	check(not (walk("rw11_founders", "day").lines[0] as String).contains("again"), "year 1 as it was")

func save_load() -> void:
	fresh(69)
	GameState.minute = 1020
	HS.open_now()
	add("railway_lantern")
	FS.attend("boats", FS.table_candidates(), false)
	var pts := MS.points()
	var d := GameState._to_dict()
	var fl := FileAccess.open(GameState.SAVE_PATH % 5, FileAccess.WRITE)
	fl.store_string(JSON.stringify(d))
	fl.close()
	GameState.new_game()
	check(GameState.load_game(5), "loads")
	check(FS.went("boats", 1), "the festival's kept")
	eq(MS.points(), pts, "and its standing")
	eq(FS.enter_reason("boats"), "done", "you can't go twice after a reload")

func _mean(rs: Array, k: String) -> float:
	var t := 0.0
	for o in rs:
		t += float(o.get(k, 0))
	return t / float(maxi(1, rs.size()))
