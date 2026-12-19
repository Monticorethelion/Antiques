extends "res://tools/test_base.gd"
## Rework step 22: the town's festivals (scenes/hub/festivals.gd, festival_card.gd, festival_flyer.gd,
## data/story/rw22_festivals.vn).
## - the calendar: Porch Sale Sunday day 21, the Harvest Social 63, Candle Boats 70, every 84 days (105/147/154);
##   all Sundays; none on a story beat's day (the season's set pieces and chapter days), never the finale weekend
## - held only in the season or when playing on; the story-day guard: a festival is a "town" day for chapters,
##   favours, Vivian's stall and the late game's mornings; CH.story_day(d, false) ignores it
## - the flyer: the day before (tomorrow), on the day (from its hour, until it's too late), once you went
## - each festival's twist: porch tables (priced off the real thing, nothing appraised, copies possible, never a
##   Larkspur piece, the same tables if you look twice), buying spends and adds each piece once; the raffle prize
##   leaves your stock and lifts the Nest's name by its worth (capped); the Candle Boats table (town / pottery
##   pieces only, two at most) and Hazel's write-up when the Society's open; once a year each (no farming)
## - the partner row "The town's festivals" in the Mall Standing; the night's news names it
## - the scenes: every branch walks to its end with the VN's own conditions; year 2 lines differ
## - save / load keeps what came of a festival
## - the festival-goer in the econ sim: worth going, never dominant (vs the plain average, 84 days)

const FS := preload("res://scenes/hub/festivals.gd")
const FD := preload("res://scenes/hub/founders_day.gd")
const MS := preload("res://autoload/mall_standing.gd")
const CH := preload("res://autoload/chapters.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const HS := preload("res://autoload/society.gd")
const LK := preload("res://autoload/larkspur.gd")
const SE := preload("res://scenes/hub/season_end.gd")
const Sim := preload("res://tests/lib/econ_sim.gd")
const SEEDS := [7, 2024, 31337, 99]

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
	econ()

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
	eq(FS.on(21), "porch", "Porch Sale Sunday, day 21")
	eq(FS.on(63), "social", "the Harvest Social, day 63")
	eq(FS.on(70), "boats", "Candle Boats, day 70")
	eq([FS.on(105), FS.on(147), FS.on(154), FS.on(189)], ["porch", "social", "boats", "porch"], "every 84 days")
	for k in FS.ORDER:
		eq(Palette.weekday(FS.day_of(k, 1)), "Sunday", "%s is a Sunday" % k)
		eq(FS.year_of(FS.day_of(k, 2), k), 2, "%s: year 2 on day %d" % [k, FS.day_of(k, 2)])
		eq(FS.year_of(FS.day_of(k, 2) - 1, k), 2, "...and the days before it count to year 2")
		# never on the Window Walk or Founders' Day, nor a big story beat's window
		var d := FS.day_of(k, 1)
		eq(MS.event_on(d), "", "%s isn't a town exhibition day" % k)
		for b in SD.beats():
			# (a long catch-up window, like chapter one's card, plays on its first morning)
			if (b.has("event") or b.has("chapter") or CH.BIG_BEATS.has(str(b.id))) and SD._until(b) < 90:
				check(d < int(b.day) or d > SD._until(b), "%s (day %d) clear of %s (%d-%d)" % [k, d, str(b.id), int(b.day), SD._until(b)])
	var nx := FS.next_from(64)
	eq([str(nx.k), int(nx.day)], ["boats", 70], "next after 63: Candle Boats on 70")
	eq(FS.on(22), "", "nothing on day 22")

func held_and_guard() -> void:
	fresh(21)
	check(FS.held_on(21), "held in the season")
	eq(FS.today(), "porch", "today: the porch sale")
	eq(CH.story_day(21), "town", "a festival is a town day for the story-day guard")
	eq(CH.story_day(21, false), "", "...and the festival's own guard doesn't count itself")
	eq(CH.story_day(22), "", "an ordinary day after it")
	# the season over and not playing on: no festivals
	fresh(105)
	GameState.flags["season_over"] = true
	check(not FS.held_on(105), "after the season's end without Continue: none")
	eq(CH.story_day(105), "", "...and no town day either")
	SE.continue_year()
	check(FS.held_on(105), "playing on: year 2's porch sale")
	# a beat's day owns it: a big beat played today
	fresh(63)
	GameState.flags["beat_ch2_end_at"] = 63 * 1440 + 500
	check(not FS.held_on(63), "a big beat played today: no festival")
	GameState.flags.erase("beat_ch2_end_at")
	check(FS.held_on(63), "...without it, the Social")
	GameState.flags["game_over"] = true
	check(not FS.held_on(63), "game over: none")

func flyer() -> void:
	fresh(20)
	GameState.minute = 600
	var f := FS.flyer()
	check(bool(f.get("tomorrow", false)) and str(f.k) == "porch", "the day before: tomorrow's flyer")
	check(not bool(f.can), "...you can't go yet")
	var line := FS.morning_line()
	check(line.begins_with("Tomorrow: Porch Sale Sunday"), "the morning's word: %s" % line)
	eq(FS.morning_line(), "", "once a day")
	fresh(70)
	GameState.minute = 600
	eq(FS.enter_reason("boats"), "early", "Candle Boats: too early at 10 AM")
	check(str(FS.flyer().status).begins_with("From 5:00 PM"), "flyer: %s" % str(FS.flyer().status))
	GameState.minute = 1020
	eq(FS.enter_reason("boats"), "", "from 5 PM")
	check(bool(FS.flyer().can), "...the flyer goes")
	GameState.minute = 1200
	eq(FS.enter_reason("boats"), "late", "too late at 8 PM")
	fresh(21)
	GameState.minute = 760
	eq(FS.enter_reason("porch"), "late", "porches packing up after 12")
	fresh(22)
	check(FS.flyer().is_empty(), "no flyer the day after")
	fresh(62)
	GameState.minute = 600
	check(bool(FS.flyer().get("tomorrow", false)) and str(FS.flyer().k) == "social", "the day before the Social")

func porch() -> void:
	fresh(21, 3000)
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
		var g: Dictionary = it.duplicate()
		g["authentic"] = true
		var basis := ItemDB.market_value(g)
		check(int(t.price) <= maxi(2, int(ceil(basis * FS.PORCH_HI)) + 5) and int(t.price) >= 2, "priced off the real thing: $%d for a $%d piece" % [int(t.price), basis])
		if FD.THEME_TOWN.has(str(it.id)):
			town = true
	check(town, "one table has the town's own past on it")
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
	var r := FS.attend("porch", [0, 3], false)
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
	fresh(21, 50)
	var m := GameState.minute
	var r3 := FS.attend("porch", [0, 1, 2, 3, 4])
	eq(GameState.minute - m, 150, "two and a half hours")
	check(GameState.money >= 0, "never spends what's not in the till ($%d, bought %d)" % [GameState.money, int(r3.n)])

func social() -> void:
	fresh(63)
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
	var want := mini(FS.SOCIAL_CAP, FS.SOCIAL_GO + FS.prize_points(int(best.value), best.theme))
	var p0 := MS.points()
	var r := FS.attend("social", [best], false)
	eq(int(r.pts), want, "the prize by its worth ($%d): +%d" % [int(best.value), want])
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
	# year 2: the same again, on its own key
	fresh(147)
	GameState.flags["free_play"] = true
	GameState.flags["season_over"] = true
	var r3 := FS.attend("social", [], false)
	eq(int(r3.y), 2, "year 2's Social")
	check(FS.went("social", 2) and not FS.went("social", 1), "kept by year")

func boats() -> void:
	fresh(70)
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
	eq(FS.boats_points([1, 2, 3]), mini(FS.BOATS_CAP, FS.BOATS_GO + FS.BOATS_PIECE * FS.BOATS_MAX), "two pieces at most count")
	# Hazel writes one up when the Society's open
	HS.open_now()
	var lamp_v0 := ItemDB.market_value(lamp)
	var r := FS.attend("boats", c.slice(0, 2), false)
	eq(int(r.pts), FS.BOATS_GO + FS.BOATS_PIECE * 2, "two on the table")
	check(str(r.hazel) != "", "Hazel wrote one up (%s)" % str(r.hazel))
	var documented := 0
	for it in [mug, lamp]:
		if it.has("hs_doc"):
			documented += 1
	eq(documented, 1, "one piece written up, not two")
	check(GameState.get_item(str(lamp.uid)).size() > 0 and GameState.get_item(str(mug.uid)).size() > 0, "the pieces come home (shown, not given)")
	check(ItemDB.market_value(lamp) >= lamp_v0, "...worth no less")
	eq(int(GameState.flags.get("fs_hazel", 0)), 1, "the scene's flag: written up")
	# the Society closed to you: no write-up
	fresh(70)
	var mug2 := add("souvenir_mug")
	var r2 := FS.attend("boats", FS.table_candidates(), false)
	eq(str(r2.hazel), "", "no Society, no write-up")
	check(not mug2.has("hs_doc"), "...nothing documented")
	# a copy she finds out at the table
	fresh(70)
	HS.open_now()
	var fake := add("railway_lantern", false)
	var r3 := FS.attend("boats", FS.table_candidates(), false)
	check(bool(r3.copy) and bool(fake.get("repro_known", false)), "Hazel finds out a copy (and says so)")
	eq(int(GameState.flags.get("fs_hazel", 0)), 2, "the scene's flag: a copy")

func standing_news() -> void:
	fresh(63)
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
	fresh(63)
	var seen := {}
	for y in [1, 2]:
		GameState.flags["fs_year"] = y
		for k in FS.ORDER:
			var w := walk("rw22_festivals", k)
			check(bool(w.ended) and (w.lines as Array).size() >= 3, "%s year %d plays to its end (%d lines)" % [k, y, (w.lines as Array).size()])
			check(not seen.has(str(w.lines[0])), "%s year %d opens with its own line" % [k, y])
			seen[str(w.lines[0])] = true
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
	check(" ".join(fw2.lines).contains("Two years running"), "the Window Walk year 2")
	check(not " ".join(fw2.lines).contains("I had to see it for myself"), "...without June's first-time line")
	GameState.flags["fd_year"] = 1
	GameState.flags["fw_year"] = 1
	check(not (walk("rw11_founders", "day").lines[0] as String).contains("again"), "year 1 as it was")

func save_load() -> void:
	fresh(70)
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

func econ() -> void:
	GameState.autosave_enabled = false
	var base := []
	var fest := []
	var pts := 0
	var went := 0
	for sd in SEEDS:
		var a = Sim.new()
		base.append(a.play("average", 84, sd))
		var b = Sim.new()
		b.fest_on = true
		var r: Dictionary = b.play("average", 84, sd)
		fest.append(r)
		pts += int(r.fest.pts)
		went += int(r.fest.went)
		print("rw22 festivals seed %d: plain $%d / fair $%d; festival-goer $%d / fair $%d; %s" % [sd, int(base[-1].worth), int(base[-1].fair), int(r.worth), int(r.fair), str(r.fest)])
	var bw := _mean(base, "fair")
	var fw := _mean(fest, "fair")
	print("rw22 festivals: plain fair $%.0f, festival-goer fair $%.0f (%+.1f%%), %d festivals, %d standing points over %d seeds" % [bw, fw, (fw / bw - 1.0) * 100.0, went, pts, SEEDS.size()])
	eq(went, 3 * SEEDS.size(), "the festival-goer goes to all three each season")
	check(fw >= bw * 0.97, "worth attending: no more than 3%% behind the plain player (%+.1f%%)" % ((fw / bw - 1.0) * 100.0))
	check(fw <= bw * 1.04, "never dominant: at most +4%% (%+.1f%%)" % ((fw / bw - 1.0) * 100.0))
	check(pts >= SEEDS.size() * 4, "and the Nest's name gains from it (%d points)" % pts)

func _mean(rs: Array, k: String) -> float:
	var t := 0.0
	for o in rs:
		t += float(o.get(k, 0))
	return t / float(maxi(1, rs.size()))
