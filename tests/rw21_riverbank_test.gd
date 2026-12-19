extends "res://tools/test_base.gd"
## Rework step 21: the riverbank dig, masterworks and Agnes Thorne's lost charger (autoload/riverbank.gd "RB",
## scenes/venues/riverbank/, scenes/workshop/ws_masterwork.gd, data/story/rw21_riverbank.vn). Checks:
##   data        the finds and masterworks (art, styles, loot false, no name starting "The"), the background, the
##               venue, the router, the hub's pin, the scene labels, the kiln book, the partner row, FD themes
##   unlock      Hazel's card: from day 60, only after Vivian's truce and the Society (spoiler order), a quiet
##               morning before eleven, not after the season unless playing on (Continue mode), once
##   river       the same every replay, the card's day low, never two high days running, rise_at after noon,
##               enter_reason (locked / night / finale / high / late), venue_open, the hub's status
##   digging     a sitting's grid (seeded, the same twice), signs lean the right way, the trowel's minutes and
##               chips, the brush never chips, shards make trays, one sitting a stretch a day, the water on a
##               rising day, diminishing returns (richness falls; floods and the new year put a little back,
##               never all of it), no reputation / warmth / standing
##   masterworks the urn at the kiln end's second sitting (once), three stages (costs, bench days, hands-on time,
##               the bench full, money short), job_done through the clock, honest vs invisible (Hartwell's x0.8,
##               the Society can't read an invisible one), a star piece; the restorer's lot at Hartwell's
##   charger     the trail end to end, through each branch (vivian / case / sold): the rim shard only after the
##               wage book, the kiln book in the Society's boxes, Vivian's morning (the story-day guard), the
##               pieces under the third window (at most two a sitting), the keepsake, restored, the payoff
##               morning; never failable (the payoff waits); Larkspur untouched (registry, set count, chains)
##   deduction   r2: the scatter in a dug square's walls points at whole finds; the probe (solid / gritty / soft,
##               PROBES a sitting, its minutes); the creeping water on a rising day (the bottom row, then over it);
##               a thinner stretch shows fewer glints
##   guards      r2: one guard (RB.in_pieces) for every outlet: not_for_sale, Hartwell's desk, Swapline, gifts,
##               Founders' Day; the charger on its stand never shown twice; no Repair after the finish; honest vs
##               invisible both worth choosing; the materials and the conservator
##   save_load   mid-sitting, mid-restoration and mid-trail through a save; r2: re-entering after a save / load the
##               same day resumes the same sitting (no fresh grid, no second copy of a find), and after a night the
##               sitting's over (the stretch's richness falls); an old save (no riverbank); Continue
##   venue       the scene headless: closed (high water), a sitting by taps, climbing out, the back button
##   scenes      every label plays; no warmth / rel / money moved by a scene (the charger's sale aside)
##   ending      the works_* ending labels, season_end's flags
##   (economy: tests/rw21_riverbank_econ_test.gd)
const RB := preload("res://autoload/riverbank.gd")
const HS := preload("res://autoload/society.gd")
const HW := preload("res://autoload/hartwells.gd")
const LK := preload("res://autoload/larkspur.gd")
const MS := preload("res://autoload/mall_standing.gd")
const CH := preload("res://autoload/chapters.gd")
const FR := preload("res://autoload/friendship.gd")
const FD := preload("res://scenes/hub/founders_day.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const HV := preload("res://scenes/hub/hub_venues.gd")
const WS := preload("res://scenes/workshop/ws_common.gd")

const NEW_ITEMS := ["lpw_test_tile", "lpw_jug", "lpw_bowl", "lpw_inkwell", "lpw_shard_tray", "flood_bottle", "flood_tin_boat", "works_urn", "agnes_charger"]

func run() -> void:
	GameState.autosave_enabled = false
	PatinaSettings.ensure_loaded()
	var speed := PatinaSettings.text_speed
	PatinaSettings.text_speed = 1.0
	BL.register_cast()
	data_ok()
	unlock()
	river()
	digging()
	returns()
	masterworks()
	wreck()
	await charger_trail("vivian")
	await charger_trail("case")
	await charger_trail("sold")
	charger_edges()
	deduction()
	guards()
	save_load()
	await resume_venue()
	await venue()
	await scenes()
	ending()
	PatinaSettings.text_speed = speed
	GameState.autosave_enabled = true
	print("rw21 riverbank: every section ran (%d failures)" % failures)

# =============================================================================================
func fresh(d := 62, hh := 9) -> void:
	GameState.new_game()
	GameState.stats["run_id"] = "rw21_test"
	GameState.day = d
	GameState.minute = hh * 60
	GameState.money = 20000
	for b in ["ch1_end", "w2_dot_diner", "w1_first_sunday", "ch2_marisol_sale", "w6_vivian_june", "w7_teapot_hunt", "w9_vivian_truce"]:
		GameState.flags["beat_" + b] = true
	MS.data()["tier"] = 1
	HS.open_now()
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false

func open_up(d := -1, hh := 9) -> void:
	fresh(62 if d < 0 else d, hh)
	if d < 0:
		GameState.day = low_day(62)
	RB.open_now()

## The first quiet low-water day from `from` (no story or town day).
func low_day(from: int, kind := "low") -> int:
	for k in 60:
		var d := from + k
		if RB.river(d) == kind and CH.story_day(d) == "":
			return d
	return from

func snapshot() -> Dictionary:
	var out := {}
	for npc in ["dot", "benny", "ike", "june", "marisol", "gus", "vivian", "hazel"]:
		out[npc] = [int(FR.entry(npc).get("warm", 0)), int(GameState.relationships.get(npc, 0))]
	return out

func lk_snap() -> String:
	return JSON.stringify(GameState.larkspur) + "|%d" % LK.count_yours()

## Digs every square of a sitting on `pid` with `tool` (no clock), returns the sitting's tally.
func dig_all(pid: String, tool := "brush") -> Dictionary:
	RB.sit_begin(pid)
	for i in RB.COLS * RB.ROWS:
		RB.dig(i, tool, false)
	return RB.sit_end()

# =============================================================================================
func data_ok() -> void:
	for id in NEW_ITEMS:
		var df := ItemDB.get_def(id)
		check(not df.is_empty(), "%s is an item" % id)
		check(df.get("loot", true) == false, "%s never in a loot roll" % id)
		check(not str(df.get("name", "")).begins_with("The"), "%s's name doesn't start with The" % id)
		check(ResourceLoader.exists("res://art/items/%s.svg" % id), "%s has art" % id)
		check(not str(id).begins_with("larkspur_"), "%s isn't a Larkspur piece" % id)
		var svg := FileAccess.get_file_as_string("res://art/items/%s.svg" % id)
		check(not svg.contains("<text"), "%s's art has no text element" % id)
	check(ResourceLoader.exists("res://art/backgrounds/riverbank.svg"), "the riverbank background")
	check(not FileAccess.get_file_as_string("res://art/backgrounds/riverbank.svg").contains("<text"), "...no text element")
	check(ResourceLoader.exists("res://scenes/venues/riverbank/riverbank.tscn"), "the venue scene")
	eq(str(Router.SCENES.get("venue_riverbank", "")), "res://scenes/venues/riverbank/riverbank.tscn", "Router knows venue_riverbank")
	check(HV.VENUES.has("riverbank") and bool(HV.VENUES.riverbank.get("painted", false)), "the hub has its pin")
	eq(int(HV.VENUES.riverbank.travel), RB.TRAVEL, "...the drive matches")
	var src := FileAccess.get_file_as_string("res://data/story/rw21_riverbank.vn")
	for l in ["intro", "first", "urn", "shard", "pieces", "charger_vivian", "charger_home"]:
		check(src.contains("label %s\n" % l), "scene label %s" % l)
	var bad := 0
	for ln in src.split("\n"):
		var s := ln.strip_edges()
		if s.begins_with("rel ") or s.begins_with("money ") or s.begins_with("warm") or s.begins_with("call rep") or s.begins_with("call friendship"):
			bad += 1
	eq(bad, 0, "the scenes move no rel, warmth or money")
	check(FileAccess.get_file_as_string("res://data/story/rw19_society.vn").contains("label file_kiln\n"), "the kiln book's scene")
	check(HS.FILES.has("kiln") and HS.FILE_TITLES.has("kiln"), "the kiln book is a Society file")
	check(MS.PARTNERS.has("charger"), "the charger's partner row")
	check(FD.THEME_AGNES.has("agnes_charger") and FD.THEME_AGNES.has("works_urn"), "Founders' Day: the pottery's story")
	check(FD.THEME_TOWN.has("lpw_jug") and FD.THEME_TOWN.has("flood_bottle"), "...and the town's")
	for id in ["works_urn", "agnes_charger"]:
		check(ItemDB.market_value({"id": id, "quality": 0.8, "condition": 85, "dirt": 0, "authentic": true}) >= 1000, "%s is a top-tier piece restored" % id)
	# the Inés years: 14 in 1945, after the war (rw9_sketchbook.vn), not the week before the flood
	var ms := FileAccess.get_file_as_string("res://data/story/ch2_marisol_sale.vn")
	check(not ms.contains("the week before the flood, one of the painters"), "Marisol's jug: no longer 'the week before the flood'")
	check(ms.contains("after the war"), "...after the war, like the sketchbook")
	check(not ms.contains("eighty-two years"), "...kept eighty years, not eighty-two")

# =============================================================================================
func unlock() -> void:
	fresh(59, 9)
	check(not RB.unlocked(), "not open on a new game")
	check(not RB.intro_due(), "day 59: too early")
	var d := 60
	while CH.story_day(d) != "":
		d += 1
	fresh(d, 9)
	check(RB.intro_due(), "day %d, after the truce, the Society open: Hazel's card" % d)
	GameState.flags.erase("beat_w9_vivian_truce")
	check(not RB.intro_due(), "...not before Vivian's truce (spoiler order)")
	GameState.flags["beat_w9_vivian_truce"] = true
	HS.data().erase("open")
	check(not RB.intro_due(), "...not before the Society's asked you up")
	HS.open_now()
	GameState.minute = RB.INTRO_BY + 15
	check(not RB.intro_due(), "...not after eleven")
	GameState.minute = GameState.DAY_END - 60
	check(not RB.intro_due(), "...not with under two hours left")
	GameState.minute = 9 * 60
	for sd in [77, 83]:
		fresh(sd, 9)
		check(CH.story_day() != "", "day %d is a story/town day" % sd)
		check(not RB.intro_due(), "...no card on day %d" % sd)
	fresh(86, 9)
	GameState.flags["season_over"] = true
	check(not RB.intro_due(), "after the season, not playing on: no")
	GameState.flags["free_play"] = true
	if CH.story_day() == "":
		check(RB.intro_due(), "Continue mode: the card comes")
	GameState.flags["game_over"] = true
	check(not RB.intro_due(), "game over: no")
	fresh(d, 9)
	RB.open_now()
	check(RB.unlocked(), "open_now unlocks")
	check(not RB.intro_due(), "...once")
	eq(RB.river(), "low", "the card's day is always low water")
	check(GameState.venue_open("riverbank"), "venue_open on the card's day")
	check(HV.order().has("riverbank"), "on the hub map")
	fresh(d, 9)
	check(not HV.order().has("riverbank"), "...not before")
	check(not RB.kiln_ready() and not HS.file_gate("kiln"), "no kiln book before the trail")

# =============================================================================================
func river() -> void:
	open_up()
	var counts := {"low": 0, "rising": 0, "high": 0}
	var prev := ""
	var two := 0
	for x in range(61, 61 + 400):
		var r := RB.river(x)
		eq(r, RB.river(x), "the river's the same twice")
		counts[r] = int(counts[r]) + 1
		if r == "high" and prev == "high":
			two += 1
		prev = r
		if r == "rising":
			var at := RB.rise_at(x)
			check(at >= RB.RISE_FROM and at <= RB.RISE_TO, "the water comes after noon (%d)" % at)
	eq(two, 0, "never two high days running")
	check(int(counts.high) > 20 and int(counts.high) < 90, "high water now and then (%d / 400)" % int(counts.high))
	check(int(counts.low) > 200, "mostly low (%d / 400)" % int(counts.low))
	# a different save, a different river
	var a: Array = []
	for x in range(61, 101):
		a.append(RB.river(x))
	GameState.stats["run_id"] = "other"
	var b: Array = []
	for x in range(61, 101):
		b.append(RB.river(x))
	check(a != b, "each save has its own river")
	GameState.stats["run_id"] = "rw21_test"
	# enter_reason
	open_up()
	eq(RB.enter_reason(), "", "low water, morning: in")
	GameState.minute = RB.LIGHT_END - RB.TRAVEL - 10
	eq(RB.enter_reason(), "late", "too late: under half an hour of light")
	GameState.minute = GameState.DAY_END
	eq(RB.enter_reason(), "night", "night")
	var hd := low_day(62, "high")
	fresh(hd, 9)
	RB.data()["open"] = 61
	eq(RB.river(), "high", "a high day")
	eq(RB.enter_reason(), "high", "...closed")
	check(not GameState.venue_open("riverbank"), "...venue_open false")
	check(RB.next_low(hd) > hd, "...the next low water is after it")
	check(str(HV.status("riverbank")[0]).contains("High"), "...the map says so")
	var rd := low_day(62, "rising")
	fresh(rd, 9)
	RB.data()["open"] = 61
	eq(RB.enter_reason(), "", "a rising day: in for the morning")
	check(str(HV.status("riverbank")[0]).contains("after noon"), "...the map: water after noon")
	GameState.minute = RB.rise_at() - 20
	eq(RB.enter_reason(), "", "r2: no oracle: twenty minutes before the water, the map still lets you go")
	check(str(HV.status("riverbank")[0]).contains("any time"), "...and says the water's due any time (%s)" % str(HV.status("riverbank")[0]))
	check(not RB.river_line().contains(Palette.time_str(RB.rise_at())), "...never the minute")
	GameState.minute = RB.rise_at() + 5
	check(RB.water_up(), "...the water's up after it (the venue climbs you out on arrival)")
	fresh(83, 9)
	RB.data()["open"] = 61
	eq(RB.enter_reason(), "finale", "the finale: not this weekend")
	fresh(62, 9)
	eq(RB.enter_reason(), "locked", "locked before the card")

# =============================================================================================
func digging() -> void:
	open_up()
	var d := GameState.day
	var rep := GameState.reputation
	var s0 := snapshot()
	var ms0 := MS.points()
	var s := RB.sit_begin("tip")
	eq((s.grid as Array).size(), RB.COLS * RB.ROWS, "a 6 x 3 grid")
	var g1 := JSON.stringify(s.grid)
	RB.sit_begin("tip")
	eq(JSON.stringify(RB.sitting().grid), g1, "the same grid twice (no reroll by walking away)")
	# the signs lean (across many sittings)
	var glint := {"under": 0, "n": 0}
	var plain := {"under": 0, "n": 0}
	for k in 60:
		GameState.day = d + k
		var ss := RB.sit_begin(RB.PLOT_ORDER[k % 4])
		for g in ss.grid:
			var good := str(g.c) != "silt"
			if str(g.sign) == "glint":
				glint.n += 1
				glint.under += 1 if good else 0
			elif str(g.sign) == "plain":
				plain.n += 1
				plain.under += 1 if good else 0
	var pg := float(glint.under) / maxf(1.0, float(glint.n))
	var pp := float(plain.under) / maxf(1.0, float(plain.n))
	check(pg > pp + 0.2, "a glint is usually something (%.2f vs plain %.2f)" % [pg, pp])
	check(pg < 0.97, "...but not always")
	RB.data().erase("sit")
	GameState.day = d
	# the clock
	GameState.minute = 9 * 60
	RB.sit_begin("tip")
	var m0 := GameState.minute
	RB.dig(0, "trowel")
	eq(GameState.minute - m0, RB.TROWEL_MIN, "the trowel's minutes")
	m0 = GameState.minute
	RB.dig(1, "brush")
	eq(GameState.minute - m0, RB.BRUSH_MIN, "the brush's minutes")
	eq(RB.dig_reason(0), "Already dug.", "a dug square stays dug")
	check(not bool(RB.dig(0).ok), "...and can't be dug again")
	var t := RB.sit_end()
	eq(int(t.dug), 2, "the tally counts the squares")
	check(RB.dug_today("tip"), "the stretch is dug today")
	check(RB.plot_reason("tip") != "", "...one sitting a stretch a day")
	eq(RB.plot_reason("kiln"), "", "...the others are open")
	# chips: the trowel can, the brush never
	var tro := 0
	var bru := 0
	for k in 30:
		GameState.stats["run_id"] = "chip%d" % k
		RB.data()["plots"] = {}
		GameState.day = d + 1 + k
		var a := dig_all(RB.PLOT_ORDER[k % 4], "trowel")
		tro += int(a.chips)
		var b := dig_all(RB.PLOT_ORDER[(k + 1) % 4], "brush")
		bru += int(b.chips)
	GameState.stats["run_id"] = "rw21_test"
	check(tro > 0, "the trowel chips a find now and then (%d)" % tro)
	eq(bru, 0, "the brush never does")
	# finds are genuine, muddy, from the bank
	var found := 0
	for it in GameState.inventory:
		if str(it.get("source", "")) == "riverbank" and not RB.is_mw(it):
			found += 1
			check(bool(it.authentic), "a find is genuine")
			check(int(it.paid) == 0, "...cost nothing but time")
			if str(it.id) != "lpw_shard_tray":
				check(int(it.dirt) >= RB.FIND_DIRT[0], "...and muddy")
	check(found > 5, "the bank gives finds (%d)" % found)
	check(int(RB.data().trays) > 0, "shards make trays (%d)" % int(RB.data().trays))
	check(int(RB.data().shards) < RB.SHARDS_PER_TRAY, "...the rest toward the next")
	eq(GameState.reputation, rep, "no reputation from digging")
	eq(snapshot(), s0, "no warmth or rel from digging")
	eq(MS.points(), ms0, "no standing from digging")
	# the water on a rising day
	var rd := low_day(d + 50, "rising")
	GameState.day = rd
	GameState.minute = RB.rise_at() - 15
	RB.sit_begin("race")
	var w := RB.dig(0, "brush")
	check(bool(w.get("water", false)), "the water comes while you brush")
	eq(GameState.minute, RB.rise_at(), "...at the minute it rises")
	check(RB.dig_reason(1) != "", "...and nothing more today")
	var wt := RB.sit_end()
	check(bool(wt.water), "...the tally says so")
	# light
	var ld := low_day(rd + 1)
	GameState.day = ld
	GameState.minute = RB.LIGHT_END - 5
	RB.sit_begin("steps")
	check(RB.dig_reason(0, "trowel") != "", "no digging after the light")
	RB.sit_end()

## Diminishing returns: what a sitting gives falls off with each one on the same stretch; floods and the new
## season-year put some back, never all.
func returns() -> void:
	var first := 0.0
	var fourth := 0.0
	var runs := 30
	for k in runs:
		open_up()
		GameState.stats["run_id"] = "ret%d" % k
		var d := GameState.day
		var vals: Array = []
		for n in 4:
			GameState.day = d + n
			var v0 := inv_value()
			var t := dig_all("tip")
			vals.append(inv_value() - v0)
		first += float(vals[0])
		fourth += float(vals[3])
	first /= runs
	fourth /= runs
	check(fourth < first * 0.6, "the fourth sitting in a row gives much less ($%d vs $%d)" % [int(fourth), int(first)])
	check(first > 30.0 and first < 400.0, "a fresh sitting's worth: modest ($%d as found)" % int(first))
	# richness
	open_up()
	var d0 := GameState.day
	check(is_equal_approx(RB.richness("kiln"), 1.0), "untouched: rich")
	dig_all("kiln")
	var r1 := RB.richness("kiln")
	check(r1 <= 0.7, "dug out: much less (%.2f)" % r1)
	GameState.day = d0 + 1
	dig_all("kiln")
	var r2 := RB.richness("kiln")
	check(r2 < r1, "again: less")
	# a flood puts some back (never above RICH_CAP)
	var hd := 90
	while RB.river(hd) != "high":
		hd += 1
	RB.plot("kiln")["last"] = hd - 1
	RB.plot("kiln")["rich"] = r2
	GameState.day = hd + 1
	var rf := RB.richness("kiln")
	check(rf > r2 and rf <= RB.RICH_CAP + 0.001, "after high water (day %d): a little back (%.2f -> %.2f)" % [hd, r2, rf])
	# a new season-year: the spring floods
	GameState.day = 84 * 2 + 3
	check(is_equal_approx(RB.richness("kiln"), RB.RICH_YEAR), "a new year's spring: %.2f" % RB.richness("kiln"))
	# r2: what a sitting takes is by value: three squares of silt take only the floor; whole finds far more
	open_up()
	var sr := RB.sit_begin("race")
	var silts: Array = []
	for i in (sr.grid as Array).size():
		if str(sr.grid[i].c) == "silt" and silts.size() < 3:
			silts.append(i)
	for i in silts:
		RB.dig(i, "brush", false)
	RB.sit_end()
	check(is_equal_approx(RB.richness("race"), 1.0 - RB.TAKE_FLOOR), "three squares of silt take only the floor (%.2f)" % RB.richness("race"))
	open_up()
	GameState.stats["run_id"] = "take3"
	var sp := RB.sit_begin("tip")
	var pcs := 0
	for i in (sp.grid as Array).size():
		if str(sp.grid[i].c) == "piece" and pcs < 3:
			RB.dig(i, "brush", false)
			pcs += 1
	RB.sit_end()
	if pcs >= 2:
		check(RB.richness("tip") < 1.0 - RB.TAKE_FLOOR - 0.05, "%d whole finds take more (%.2f)" % [pcs, RB.richness("tip")])
	GameState.stats["run_id"] = "rw21_test"
	# r2: the cherry-picker's farm: brushing only the glints, sitting after sitting, thins a stretch too (by value),
	# and a thinner stretch shows fewer glints
	var gl_first := 0.0
	var gl_fourth := 0.0
	for k in runs:
		open_up()
		GameState.stats["run_id"] = "glint%d" % k
		var d2 := GameState.day
		for n in 4:
			GameState.day = d2 + n
			var v0 := inv_value()
			var sg := RB.sit_begin("tip")
			for i in (sg.grid as Array).size():
				if str(sg.grid[i].sign) == "glint":
					RB.dig(i, "brush", false)
			RB.sit_end()
			if n == 0:
				gl_first += float(inv_value() - v0)
			elif n == 3:
				gl_fourth += float(inv_value() - v0)
	GameState.stats["run_id"] = "rw21_test"
	check(gl_fourth < gl_first * 0.75, "glints only: the fourth sitting gives much less too ($%d vs $%d)" % [int(gl_fourth / runs), int(gl_first / runs)])

func inv_value() -> int:
	var v := 0
	for it in GameState.inventory:
		if str(it.get("source", "")) == "riverbank" and not RB.is_mw(it):
			v += ItemDB.market_value(it)
	return v

# =============================================================================================
func masterworks() -> void:
	open_up()
	var d := GameState.day
	var t1 := dig_all("kiln")
	var urn_found := false
	for it in GameState.inventory:
		if str(it.id) == "works_urn":
			urn_found = true
	check(not urn_found, "no urn on the kiln end's first sitting")
	GameState.day = d + 1
	RB.sit_begin("kiln")
	var ui := -1
	for i in (RB.sitting().grid as Array).size():
		if str(RB.sitting().grid[i].c) == "urn":
			ui = i
	check(ui >= 0, "the urn on the second")
	check(RB.plot_note("kiln") != "", "...the kiln end's note hints at it")
	var out := RB.dig(ui, "brush", false)
	eq(str(out.c), "urn", "dug")
	RB.sit_end()
	var urn := {}
	for it in GameState.inventory:
		if str(it.id) == "works_urn":
			urn = it
	check(not urn.is_empty() and RB.is_mw(urn), "the urn: a masterwork in your stock")
	check(not GameState.is_keepsake(urn), "...yours to sell (not a keepsake)")
	GameState.day = d + 2
	RB.sit_begin("kiln")
	var again := false
	for g in RB.sitting().grid:
		if str(g.c) == "urn":
			again = true
	check(not again, "the urn is found once")
	RB.sit_end()
	# the stages
	var worth0 := ItemDB.market_value(urn)
	var rv := RB.restored_worth(urn)
	check(rv >= 1200, "restored it'd be worth $%d" % rv)
	check(worth0 < rv * 0.35, "as dug, a fraction ($%d)" % worth0)
	eq(RB.stage_opts(urn).size(), 1, "stage 1: wash")
	GameState.minute = 9 * 60
	var money0 := GameState.money
	var cost0 := int(RB.stage_opts(urn)[0].cost)
	var r := RB.mw_start(urn, "wash")
	check(bool(r.ok), "wash started")
	eq(GameState.money, money0 - cost0, "...materials paid")
	eq(GameState.minute, 9 * 60 + 45, "...45 hands-on minutes")
	check(GameState.is_on_bench(str(urn.uid)), "...on the bench")
	check(RB.mw_reason(urn, "") != "", "...no second stage while it's there")
	GameState.advance_time(60)
	eq(RB.mw_stage(urn), 0, "not done after an hour")
	GameState.day += 1
	GameState._check_jobs()
	eq(RB.mw_stage(urn), 1, "a day later: washed")
	eq(int(urn.dirt), 6, "...clean")
	eq(RB.stage_opts(urn).size(), 3, "stage 2: slow, quick, or the conservator")
	# the bench full
	var slots := WS.bench_slots()
	var fill: Array = []
	for k in slots:
		var fi := ItemDB.make_instance("lpw_jug", "riverbank", RandomNumberGenerator.new(), 0.0)
		fi["uid"] = "filler%d" % k
		GameState.add_item(fi)
		var j := {"uid": "filler%d" % k, "kind": "repair", "done_at_abs_minute": GameState.abs_minute() + 9999, "minutes": 9999}
		GameState.workshop_jobs.append(j)
		fill.append(j)
	check(RB.mw_reason(urn, "slow").contains("bench"), "the bench full: wait")
	for j in fill:
		GameState.workshop_jobs.erase(j)
		GameState.remove_item(str(j.uid))
	var keep := GameState.money
	GameState.money = 5
	check(RB.mw_reason(urn, "slow").contains("materials"), "money short: the materials")
	GameState.money = keep
	GameState.minute = 9 * 60
	check(bool(RB.mw_start(urn, "slow").ok), "rebuild, slow and sure")
	GameState.day += 1
	GameState._check_jobs()
	eq(RB.mw_stage(urn), 1, "...not after one day")
	GameState.day += 1
	GameState._check_jobs()
	eq(RB.mw_stage(urn), 2, "...after two")
	var twin := urn.duplicate(true)
	twin["uid"] = "twin"
	GameState.add_item(twin)
	GameState.minute = 9 * 60
	check(bool(RB.mw_start(urn, "honest").ok), "honest finish")
	GameState.day += 1
	GameState._check_jobs()
	check(RB.mw_done(urn), "restored")
	check(int(urn.condition) >= 70 and int(urn.condition) <= RB.MW_COND_MAX, "...condition %d" % int(urn.condition))
	check(RB.star_piece(urn), "...a star piece")
	check(HW.is_star(urn), "...Hartwell's treats it as one")
	check(str(urn.provenance).contains("honest"), "...its provenance says how")
	eq(RB.night().size(), 1, "the morning's news")
	eq(RB.night().size(), 0, "...once")
	var v_h := ItemDB.market_value(urn)
	check(v_h > worth0 * 4, "worth far more restored ($%d from $%d)" % [v_h, worth0])
	# invisible
	twin = GameState.get_item("twin")
	GameState.minute = 9 * 60
	check(bool(RB.mw_start(twin, "invisible").ok), "invisible finish")
	GameState.day += 1
	GameState._check_jobs()
	check(not RB.mw_done(twin), "...two days")
	GameState.day += 1
	GameState._check_jobs()
	check(RB.mw_done(twin), "...done")
	check(int(twin.condition) > int(urn.condition), "invisible: looks better (%d vs %d)" % [int(twin.condition), int(urn.condition)])
	check(is_equal_approx(RB.hw_factor(twin), RB.INVISIBLE_HW), "...the city marks it down")
	check(is_equal_approx(RB.hw_factor(urn), 1.0), "...not the honest one")
	check(HS.block_reason(twin, "research") != "", "the Society can't read an invisible one")
	check(int(RB.data().mws) == 2, "two masterworks done")
	GameState.remove_item("twin")
	# workshop: no clean / repair on a masterwork (the restore card instead)
	check(WS.kind_label("masterwork") != "", "the bench names it")

func wreck() -> void:
	open_up(70)
	HW.open_now()
	check(RB.wreck_sale(74), "a restorer's lot at the day-74 sale")
	check(not RB.wreck_sale(81), "...not every sale")
	check(RB.wreck_sale(74 + 84), "...once a season-year")
	check(HW.sale_on(74), "day 74 is a sale")
	var lots := HW.catalogue(74)
	eq(lots.size(), 6, "still six lots")
	var wl := {}
	for l in lots:
		if str(l.kind) == "wreck":
			wl = l
	check(not wl.is_empty(), "the wreck lot is in the catalogue")
	if wl.is_empty():
		return
	var it: Dictionary = wl.insts[0]
	check(RB.is_mw(it), "...a masterwork in the making")
	check(int(it.condition) < 25, "...in a sorry state")
	var stars := 0
	for l in lots:
		if str(l.kind) == "star" and str(l.id) == str(wl.id):
			stars += 1
	eq(stars, 0, "...never also a star lot that sale")
	check(int(wl.worth) <= RB.restored_worth(it) * 0.55, "the room bids about half its restored worth")
	check(str(wl.name).contains("restorer's lot"), "...named for what it is")
	eq(RB.wreck_id(74), RB.WRECK_IDS[0], "the first year's piece")
	eq(RB.wreck_id(158), RB.WRECK_IDS[1], "...the next year's")

# =============================================================================================
## The trail end to end, through branch `br`.
func charger_trail(br: String) -> void:
	open_up()
	GameState.flags["vivian_rival" if br == "sold" else "vivian_ally"] = 1
	var lk0 := lk_snap()
	var d := GameState.day
	# before the wage book: no shard
	var none := true
	for k in 5:
		GameState.day = d + k
		var s := RB.sit_begin("steps")
		for g in s.grid:
			if str(g.c) == "frag":
				none = false
		RB.sit_end()
		RB.plot("steps")["last"] = 0
	check(none, "[%s] no rim shard before the wage book (hs_agnes)" % br)
	# the wage book read
	HS.data().files["works"] = d
	HS.read_file("wages", false)
	check(GameState.flags.has("hs_agnes"), "[%s] the wage book: Agnes's name" % br)
	GameState.day = d + 6
	check(RB.plot_note("steps").contains("Agnes"), "[%s] the steps' note" % br)
	var s2 := RB.sit_begin("steps")
	var fi := -1
	for i in (s2.grid as Array).size():
		if str(s2.grid[i].c) == "frag":
			fi = i
	check(fi >= 0, "[%s] the rim shard is there now" % br)
	RB.dig(fi, "brush", false)
	RB.sit_end()
	eq(RB.cg_stage(), 1, "[%s] stage 1: the rim shard" % br)
	check(RB.trail_line().contains("orne"), "[%s] the trail line" % br)
	# the kiln book (after the other files the boxes have)
	check(HS.file_gate("kiln"), "[%s] the kiln book in the boxes" % br)
	for f in ["where", "nest", "room"]:
		if not HS.file_read(f) and HS.file_gate(f):
			HS.read_file(f, false)
	eq(HS.file_due(), "kiln", "[%s] ...due" % br)
	HS.read_file("kiln", false)
	eq(RB.cg_stage(), 2, "[%s] stage 2: the kiln book read" % br)
	check(not RB.vivian_due(), "[%s] Vivian not the same day" % br)
	# Vivian's morning: the next quiet morning
	GameState.day += 1
	while CH.story_day() != "":
		check(not RB.vivian_due(), "[%s] not on a story day" % br)
		GameState.day += 1
	GameState.minute = 9 * 60
	check(RB.vivian_due(), "[%s] Vivian's morning" % br)
	GameState.minute = RB.INTRO_BY + 30
	check(not RB.vivian_due(), "[%s] ...a morning thing" % br)
	GameState.minute = 9 * 60
	if br == "case":
		GameState.flags["sk_stage"] = 4
	var f0 := snapshot()
	var done := [false]
	var fn := func():
		await RB.present_vivian()
		done[0] = true
	fn.call()
	await _drive(done)
	check(done[0], "[%s] Vivian's scene played" % br)
	eq(RB.cg_stage(), 3, "[%s] stage 3: the third window" % br)
	eq(snapshot(), f0, "[%s] no warmth from Vivian's morning" % br)
	# the pieces, under the third window, all in the next sitting there (r2: a shorter trail)
	var sits := 0
	while RB.cg_stage() == 3 and sits < 10:
		GameState.day += 1
		var s3 := RB.sit_begin("steps")
		var n := 0
		for i in (s3.grid as Array).size():
			if str(s3.grid[i].c) == "frag":
				n += 1
				check(RB.WINDOW_COLS.has(i % RB.COLS), "[%s] a piece under the third window" % br)
		check(n >= 1 and n <= RB.FRAGS_PER_SITTING, "[%s] %d pieces this sitting" % [br, n])
		for i in (s3.grid as Array).size():
			if str(s3.grid[i].c) == "frag":
				RB.dig(i, "trowel" if br == "sold" else "brush", false)
		RB.sit_end()
		sits += 1
	eq(RB.cg_stage(), 4, "[%s] stage 4: all %d pieces (%d sittings)" % [br, RB.FRAGS, sits])
	eq(sits, 1, "[%s] ...in one sitting under the window" % br)
	check(RB.bg_name() == "riverbank_lit", "[%s] the third window's lit from here on" % br)
	var inst := RB.charger_inst()
	check(not inst.is_empty(), "[%s] the charger in your stock" % br)
	check(GameState.is_keepsake(inst), "[%s] ...a keepsake while it's mended" % br)
	check(not str(inst.id).begins_with("larkspur"), "[%s] ...not a Larkspur piece" % br)
	# restore it
	for k in ["wash", "slow", "honest" if br != "sold" else "invisible"]:
		GameState.minute = 9 * 60
		var r := RB.mw_start(inst, k)
		check(bool(r.ok), "[%s] stage %s started (%s)" % [br, k, str(r.why)])
		for dd in 3:
			if not RB.is_mw(inst) or not GameState.is_on_bench(str(inst.uid)):
				break
			GameState.day += 1
			GameState._check_jobs()
	eq(RB.cg_stage(), 5, "[%s] stage 5: restored" % br)
	check(not RB.payoff_due(), "[%s] the payoff the morning after" % br)
	GameState.day += 1
	while CH.story_day() != "":
		GameState.day += 1
	GameState.minute = 9 * 60
	check(RB.payoff_due(), "[%s] payoff due" % br)
	GameState.minute = 20 * 60
	check(not RB.payoff_due(), "[%s] ...a morning thing (not at 8 PM)" % br)
	GameState.minute = 9 * 60
	var m0 := GameState.money
	var pts0 := MS.partner_points()
	var price := RB.cg_price()
	check(price > 500, "[%s] what Vivian would pay: $%d" % [br, price])
	var f1 := snapshot()
	var ok := RB.charger(br)
	check(ok, "[%s] the charger's home" % br)
	eq(RB.cg_stage(), 6, "[%s] stage 6" % br)
	eq(str(GameState.flags.get("cg_to", "")), br, "[%s] flag cg_to" % br)
	match br:
		"vivian":
			check(RB.charger_inst().is_empty(), "[vivian] given: gone from your stock")
			eq(GameState.money, m0, "[vivian] ...no money")
		"sold":
			check(RB.charger_inst().is_empty(), "[sold] sold: gone from your stock")
			eq(GameState.money, m0 + price, "[sold] ...at the price, no haggling")
		"case":
			check(not RB.charger_inst().is_empty(), "[case] on its stand by the case")
			check(GameState.is_keepsake(RB.charger_inst()), "[case] ...a keepsake")
			eq(MS.partner_points() - pts0, RB.CASE_PTS, "[case] the Nest's name +%d" % RB.CASE_PTS)
			check(RB.on_stand(RB.charger_inst()), "[case] r2: on a stand of its own")
			check(not FD._showable(RB.charger_inst()), "[case] r2: Founders' Day can't count it again")
	eq(snapshot(), f1, "[%s] no warmth from the charger's home" % br)
	check(not RB.payoff_due(), "[%s] once" % br)
	check(not RB.charger("vivian"), "[%s] ...can't be done twice" % br)
	eq(lk_snap(), lk0, "[%s] Larkspur untouched (registry, set count)" % br)

func charger_edges() -> void:
	# the trail never fails: a payoff morning that's a story day waits; leaving the scene without a choice keeps
	# it for the next morning
	open_up()
	RB.cg()["stage"] = 5
	RB.cg()["mw_d"] = GameState.day - 1
	check(RB.payoff_due() == false, "no charger in stock: no payoff (safe)")
	# a sitting digging the shard with the trowel: chipped, never lost
	open_up()
	GameState.flags["hs_agnes"] = GameState.day
	var s := RB.sit_begin("steps")
	for i in (s.grid as Array).size():
		if str(s.grid[i].c) == "frag":
			RB.dig(i, "trowel", false)
	RB.sit_end()
	eq(RB.cg_stage(), 1, "a trowel can't lose the shard")
	# the urn and the charger are never in the Larkspur registry or the set's pieces
	var setdef := ItemDB.get_set("larkspur") if ItemDB.has_method("get_set") else {}
	for p in setdef.get("pieces", []):
		check(str(p) != "agnes_charger", "the charger isn't in the Larkspur set")


# =============================================================================================
## r2: the dig as a small deduction game.
func deduction() -> void:
	open_up()
	GameState.minute = 9 * 60
	var s := RB.sit_begin("tip")
	# the scatter: a dug square points at exactly its neighbours with a whole find in them
	var ok := true
	for i in (s.grid as Array).size():
		RB.dig(i, "brush", false)
		var want: Array = []
		for j in RB.neighbours(i):
			if str(s.grid[j].c) in ["piece", "frag", "urn"]:
				want.append(j)
		if RB.hints(i) != want:
			ok = false
	check(ok, "the scatter in a dug square's walls points at whole finds next door, and only those")
	eq(RB.neighbours(0), [1, RB.COLS], "a corner has two neighbours")
	eq(RB.neighbours(RB.COLS + 1).size(), 4, "a middle square has four")
	RB.sit_end()
	# the probe
	open_up()
	GameState.minute = 9 * 60
	s = RB.sit_begin("kiln")
	var m0 := GameState.minute
	var pr := RB.probe(0)
	check(bool(pr.ok), "the probe")
	eq(GameState.minute - m0, RB.PROBE_MIN, "...takes its minutes")
	check(not bool(s.grid[0].dug), "...and digs nothing")
	check(RB.dig_reason(0, "probe") != "", "...once a square")
	var right := true
	var n := 1
	for i in range(1, (s.grid as Array).size()):
		if n >= RB.PROBES:
			check(RB.dig_reason(i, "probe").contains("probes"), "%d probes a sitting" % RB.PROBES)
			break
		var p := RB.probe(i, false)
		n += 1
		var c := str(s.grid[i].c)
		var want := "solid" if c in ["piece", "frag", "urn"] else ("gritty" if c == "shard" else ("solid" if bool(s.grid[i].stone) else "soft"))
		if str(p.probe) != want:
			right = false
	check(right, "the probe says solid over a whole find (or a stone), gritty over shards, soft over silt")
	RB.sit_end()
	var stones := 0
	var silts := 0
	for k in 40:
		GameState.day += 1
		var ss := RB.sit_begin(RB.PLOT_ORDER[k % 4])
		for g in ss.grid:
			if str(g.c) == "silt":
				silts += 1
				stones += 1 if bool(g.stone) else 0
		RB.sit_end()
	check(stones > 0 and float(stones) / float(maxi(1, silts)) < 0.3, "a stone now and then fools the probe (%d of %d silt squares)" % [stones, silts])
	# the creeping water: nothing on a low day; on a rising day the bottom row goes under before the water comes
	open_up()
	eq(RB.creep(), 0.0, "a low day: no water creeping")
	var rd := low_day(GameState.day + 1, "rising")
	GameState.day = rd
	var ra := RB.rise_at()
	GameState.minute = ra - RB.CREEP_FROM - 5
	s = RB.sit_begin("race")
	eq(RB.creep(), 0.0, "an hour and more before the water: dry")
	GameState.minute = ra - RB.CREEP_FROM + 10
	check(RB.creep() > 0.0 and RB.creep() < 1.0, "...then the line creeps up the bottom row (%.2f)" % RB.creep())
	eq(RB.dig_reason((RB.ROWS - 1) * RB.COLS, "brush"), "", "...still diggable")
	GameState.minute = ra - RB.CREEP_ROW + 1
	eq(RB.creep(), 1.0, "...then it's over the bottom row")
	check(RB.row_under((RB.ROWS - 1) * RB.COLS) and RB.dig_reason((RB.ROWS - 1) * RB.COLS, "trowel").contains("over that row"), "...no digging there")
	eq(RB.dig_reason(0, "trowel"), "", "...the top row's still dry")
	check(not RB.row_under(0), "...")
	RB.sit_end()
	# a thinner stretch shows fewer glints over its finds
	var fresh_g := 0
	var fresh_n := 0
	var thin_g := 0
	var thin_n := 0
	for k in 80:
		for rr in [1.0, 0.35]:
			open_up()
			GameState.stats["run_id"] = "thin%d" % k
			RB.plot("tip")["rich"] = rr
			RB.plot("tip")["last"] = GameState.day - 1
			var a := RB.sit_begin("tip")
			for g in a.grid:
				if str(g.c) == "piece":
					if rr > 0.5:
						fresh_n += 1
						fresh_g += 1 if str(g.sign) == "glint" else 0
					else:
						thin_n += 1
						thin_g += 1 if str(g.sign) == "glint" else 0
			RB.sit_end()
	GameState.stats["run_id"] = "rw21_test"
	var fr := float(fresh_g) / maxf(1.0, float(fresh_n))
	var th := float(thin_g) / maxf(1.0, float(thin_n))
	check(th < fr - 0.15, "a picked-over stretch shows fewer glints over its finds (%.2f vs fresh %.2f)" % [th, fr])

# =============================================================================================
## r2: one guard for a masterwork in pieces, everywhere it could leave or be shown; the finish; the materials.
func guards() -> void:
	open_up()
	var u := RB._mint_mw("urn", "works_urn", 0)
	check(RB.in_pieces(u), "the urn as dug: in pieces")
	check(GameState.not_for_sale(u), "...not for sale (the booth, Dot, requests, standing orders, Vivian, favours)")
	check(HW.consign_reason(u) != "", "...not for Hartwell's desk (%s)" % HW.consign_reason(u))
	var SW = load("res://scenes/booth/swapline_market.gd")
	check(str(SW.can_list(u)) != "", "...not for Swapline (%s)" % str(SW.can_list(u)))
	var GF = load("res://autoload/gifts.gd")
	check(GF.block_reason(u) != "", "...not a gift")
	check(not FD._showable(u), "...not a Founders' Day piece")
	check(HS.block_reason(u, "research") != "", "...not for the Society's desk")
	var wr := {"id": "pemberton_sideboard", "uid": "wr1", "quality": 0.6, "condition": 16, "dirt": 70, "authentic": true, "mw": {"kind": "wreck", "stage": 1}}
	GameState.add_item(wr)
	check(RB.in_pieces(wr) and GameState.not_for_sale(wr) and HW.consign_reason(wr) != "", "a restorer's lot half done: the same")
	# finished: for sale (the urn), a star; no Repair after the finish
	for st in RB.STAGES.size():
		RB.mw_of(u)["stage"] = st
		RB.job_done({"uid": str(u.uid), "opt": str(RB.STAGES[st].opts[0].k)})
	check(RB.mw_done(u) and not RB.in_pieces(u), "restored: out of pieces")
	check(not GameState.not_for_sale(u), "...for sale")
	eq(HW.consign_reason(u), "", "...Hartwell's will take it")
	check(FD._showable(u), "...Founders' Day can show it")
	check(RB.repair_block(u) != "", "r2: the ordinary Repair won't touch it (%s)" % RB.repair_block(u))
	check(bool(u.get("repaired", false)), "...it counts as mended")
	eq(RB.repair_block({"id": "lpw_jug"}), "", "...an ordinary piece can be repaired")
	# r2: honest vs invisible: both worth choosing. Honest + Hazel's papers is the saleroom's best; invisible is the
	# best a private collector (Pip's calls) or the booth will pay without the paperwork; neither wins everywhere.
	var h := {"id": "works_urn", "quality": 0.72, "condition": 12 + 10 + 40 + 17, "dirt": 0, "authentic": true, "mw": {"kind": "urn", "stage": 3, "finish": "honest"}}
	var iv := {"id": "works_urn", "quality": 0.72, "condition": 12 + 10 + 40 + 30, "dirt": 0, "authentic": true, "mw": {"kind": "urn", "stage": 3, "finish": "invisible"}}
	var hd := h.duplicate(true)
	hd["hs_doc"] = {"copy": false}
	var h_sale := HW.value(hd)
	var i_sale := HW.value(iv)
	var h_call := HW.value(h, false)
	var i_call := HW.value(iv, false)
	var hd_call := HW.value(hd, false)
	print("  rw21 finish: honest $%d (documented $%d), invisible $%d to a collector; the saleroom: honest+papers $%d, invisible $%d" % [h_call, hd_call, i_call, h_sale, i_sale])
	check(h_sale > i_sale * 1.2, "the saleroom: honest with Hazel's papers well ahead ($%d vs $%d)" % [h_sale, i_sale])
	check(i_call > h_call * 1.1, "a collector's call or the booth, no papers: invisible ahead ($%d vs $%d)" % [i_call, h_call])
	check(absf(float(hd_call) / float(i_call) - 1.0) < 0.12, "...and the documented honest one within ~10%% of it ($%d vs $%d: the papers cost a Society sitting)" % [hd_call, i_call])
	# r2: the materials are a real sink: 17-20% of the restored worth over three stages; the conservator a third
	var rv := RB.restored_worth(u)
	var lo := 0.0
	var hi := 0.0
	var pro := 0.0
	for st in RB.STAGES.size():
		var costs: Array = []
		for o in RB.STAGES[st].opts:
			costs.append(float(o.cost))
			if str(o.k) == "pro":
				pro = float(o.cost)
		lo += costs.min()
		hi += costs.max() if st != 1 else float(RB.STAGES[st].opts[0].cost)
	check(lo >= 0.14 and hi <= 0.22, "the materials: %.0f%%..%.0f%% of the restored worth ($%d)" % [lo * 100.0, hi * 100.0, rv])
	check(pro >= 0.25, "...the conservator %.0f%% (a day, a quarter hour of yours)" % (pro * 100.0))

# =============================================================================================
func save_load() -> void:
	open_up()
	RB.sit_begin("tip")
	RB.dig(0, "brush", false)
	RB.dig(1, "brush", false)
	var g := JSON.stringify(RB.sitting().grid)
	GameState.flags["hs_agnes"] = GameState.day
	RB.cg()["stage"] = 3
	(RB.cg().frags as Array).append({"d": GameState.day, "chip": false})
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "a save with the riverbank loads")
	check(RB.unlocked(), "...open")
	eq(RB.cg_stage(), 3, "...the trail")
	eq((RB.cg().frags as Array).size(), 1, "...the pieces dug")
	check(not RB.sitting().is_empty(), "...the sitting")
	eq(int(RB.sitting().grid.size()), RB.COLS * RB.ROWS, "...its grid")
	check(bool(RB.sitting().grid[1].dug), "...what's dug")
	eq(RB.dig_reason(1), "Already dug.", "...stays dug")
	eq(RB.dig_reason(2), "", "...and the rest can be")
	var t := RB.sit_end()
	eq(int(t.dug), 2, "...and climbing out after a load")
	# r2: the save-scum dupe: a save mid-sitting, the app killed, the save loaded the same day: sit_begin resumes the
	# same sitting (the same grid, what's dug stays dug), never deals it fresh to dig the same find twice
	open_up()
	GameState.minute = 9 * 60
	var s1 := RB.sit_begin("tip")
	var pi := -1
	for i in (s1.grid as Array).size():
		if str(s1.grid[i].c) == "piece" and pi < 0:
			pi = i
	if pi >= 0:
		RB.dig(pi, "brush", false)
	var inv1 := GameState.inventory.size()
	var g1 := JSON.stringify(RB.sitting().grid)
	GameState.save_game(7)
	GameState.new_game()
	GameState.load_game(7)
	eq(GameState.inventory.size(), inv1, "a mid-sitting save: the find is in the save once")
	var s2 := RB.sit_begin("tip")
	eq(JSON.stringify(s2.grid), g1, "re-entering after the load: the same sitting, resumed")
	if pi >= 0:
		eq(RB.dig_reason(pi), "Already dug.", "...the find's square stays dug")
		check(not bool(RB.dig(pi, "brush", false).ok), "...and can't give the find twice")
	eq(GameState.inventory.size(), inv1, "...no second copy")
	RB.sit_end()
	check(RB.dug_today("tip"), "...climbed out: the stretch is done for the day")
	RB.sit_begin("kiln")
	RB.sit_end()
	check(RB.plot_reason("tip") != "", "...and stays done (no fresh grid by walking away and back)")
	# r2: the stale sitting: a sitting left open over a night is over, and the stretch's richness falls
	open_up()
	var dd := GameState.day
	var s4 := RB.sit_begin("kiln")
	for i in 6:
		RB.dig(i, "brush", false)
	var taken := RB.taken(s4)
	GameState.save_game(7)
	GameState.new_game()
	GameState.load_game(7)
	GameState.day = dd + 1
	RB.on_load()
	check(RB.sitting().is_empty() and not RB.data().has("sit"), "a sitting left open overnight is over by the morning")
	check(is_equal_approx(float(RB.plot("kiln").rich), snappedf(1.0 - taken, 0.001)), "...its richness fell by what it gave (%.3f)" % float(RB.plot("kiln").rich))
	eq(int(RB.plot("kiln").n), 1, "...counted as a sitting")
	var s5 := RB.sit_begin("kiln")
	check(int(s5.n) == 2, "...the next is a new sitting (n %d), not the old grid" % int(s5.n))
	RB.sit_end()
	# ...and through the night itself (end_day)
	open_up()
	RB.sit_begin("race")
	RB.dig(0, "brush", false)
	GameState.end_day()
	check(not RB.data().has("sit"), "the night closes an open sitting")
	check(float(RB.plot("race").rich) < 1.0, "...and counts what it took")
	# a masterwork on the bench through a save
	open_up()
	var u := RB._mint_mw("urn", "works_urn", 0)
	GameState.minute = 9 * 60
	RB.mw_start(u, "wash")
	GameState.save_game(7)
	GameState.new_game()
	GameState.load_game(7)
	var u2 := GameState.get_item(str(u.uid))
	check(RB.is_mw(u2), "a masterwork through a save")
	check(GameState.is_on_bench(str(u.uid)), "...still on the bench")
	GameState.day += 1
	GameState._check_jobs()
	eq(RB.mw_stage(GameState.get_item(str(u.uid))), 1, "...and comes off it")
	# an old save
	var d: Dictionary = GameState._to_dict()
	d.erase("riverbank")
	var f := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	GameState.new_game()
	check(GameState.load_game(7), "an old save (no riverbank) loads")
	check(not RB.unlocked(), "...nothing opened")
	eq(RB.night().size(), 0, "...a quiet night")
	eq(RB.enter_reason(), "locked", "...locked")
	eq(RB.cg_stage(), 0, "...no trail")
	check(GameState.riverbank.is_empty(), "...and nothing written by reading it")
	GameState.end_day()
	check(true, "...a night passes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))
	# Continue mode
	open_up(90)
	GameState.flags["season_over"] = true
	GameState.flags["free_play"] = true
	var cd := low_day(90)
	GameState.day = cd
	eq(RB.enter_reason(), "", "Continue mode: the bank's there")
	GameState.flags["free_play"] = false
	check(not RB.playing_on(), "season over, not playing on")

# =============================================================================================
func _drive(done: Array) -> void:
	for i in 1500:
		if done[0]:
			return
		if VN.active:
			if VN._choice.visible:
				VN._choice._on_pick(0)
			else:
				VN._advance()
		await wait(0.02)

func play(label: String) -> void:
	var out := [false]
	var f := func():
		await VN.play(RB.SCRIPT, label)
		out[0] = true
	f.call()
	await _drive(out)
	check(out[0], "scene %s played to the end" % label)

func venue() -> void:
	# high water: closed, back to the hub, no drive charged
	var hd := low_day(62, "high")
	fresh(hd, 9)
	RB.data()["open"] = 61
	Router.current_key = "venue_riverbank"
	Router.params = {"skip_arrival": true, "stay": true}
	var m0 := GameState.minute
	var v = load("res://scenes/venues/riverbank/riverbank.tscn").instantiate()
	tree.root.add_child(v)
	for i in 300:
		if VN.active:
			VN._advance()
		if v.left:
			break
		await wait(0.02)
	check(v.left, "high water: a line on the bridge and home")
	eq(GameState.minute, m0, "...no drive charged")
	if is_instance_valid(v):
		v.queue_free()
	await wait(0.1)
	# a low day: the drive, a sitting by taps
	open_up()
	GameState.minute = 7 * 60
	Router.current_key = "venue_riverbank"
	Router.params = {"skip_arrival": true, "stay": true}
	var v2 = load("res://scenes/venues/riverbank/riverbank.tscn").instantiate()
	tree.root.add_child(v2)
	await wait(0.1)
	eq(GameState.minute, RB.OPEN, "early: the drive, then wait for the light at eight")
	eq(int(RB.data().visits), 1, "a visit")
	v2._begin("tip")
	check(v2._dig.visible and not v2._panel.visible, "a sitting: the grid")
	var r0: Rect2 = v2._sq_rect(0)
	check(r0.size.x >= 64 and r0.size.y >= 64, "squares are 64 px+")
	for t in v2._tools:
		check((v2._tools[t] as Control).custom_minimum_size.y >= 64, "the %s toggle is 64 px+" % t)
	v2.tool = "brush"
	var mm := GameState.minute
	var dn := [false]
	var fn := func():
		await v2._dig_at(0)
		dn[0] = true
	fn.call()
	await _drive(dn)
	eq(GameState.minute - mm, RB.BRUSH_MIN, "a tap digs with the brush")
	check(bool(RB.sitting().grid[0].dug), "...the square's dug")
	check(str(v2._say_l.text) != "", "...and says what came up")
	v2._climb_out()
	check(not v2._dig.visible and v2._panel.visible, "climbing out: the bank again")
	check(RB.dug_today("tip"), "...the stretch done for the day")
	check(not bool(v2._card_info("tip").ok), "...its card says so")
	v2._begin("kiln")
	v2._on_back()
	check(RB.sitting().is_empty(), "back: the sitting ends")
	check(v2.left, "...and home")
	await wait(0.1)
	if is_instance_valid(v2):
		v2.queue_free()
	Router.params = {}
	await wait(0.1)

## r2: re-entering the venue after a save / load the same day (the sitting resumes from its card, the grid as it
## was) and after a night (the stretch done, the old sitting gone).
func resume_venue() -> void:
	open_up()
	GameState.minute = 9 * 60
	Router.current_key = "venue_riverbank"
	Router.params = {"skip_arrival": true, "stay": true, "no_travel": true}
	var v = load("res://scenes/venues/riverbank/riverbank.tscn").instantiate()
	tree.root.add_child(v)
	await wait(0.1)
	v._begin("tip")
	var s := RB.sitting()
	var pi := -1
	for i in (s.grid as Array).size():
		if str(s.grid[i].c) == "piece" and pi < 0:
			pi = i
	if pi < 0:
		pi = 0
	v.tool = "brush"
	var dn := [false]
	var fn := func():
		await v._dig_at(pi)
		dn[0] = true
	fn.call()
	await _drive(dn)
	var inv1 := GameState.inventory.size()
	var g1 := JSON.stringify(RB.sitting().grid)
	GameState.save_game(7)
	v.queue_free()
	await wait(0.1)
	GameState.new_game()
	GameState.load_game(7)
	var v2 = load("res://scenes/venues/riverbank/riverbank.tscn").instantiate()
	tree.root.add_child(v2)
	await wait(0.1)
	check(bool(v2._card_info("tip").ok), "after the load: the stretch's card offers the open sitting")
	check(str(v2._card_info("tip").line).contains("still open"), "...and says so (%s)" % str(v2._card_info("tip").line))
	v2._begin("tip")
	eq(JSON.stringify(RB.sitting().grid), g1, "...tapping it resumes the same grid")
	check(str(v2._say_l.text).contains("left off"), "...and says so")
	var dn2 := [false]
	var fn2 := func():
		await v2._dig_at(pi)
		dn2[0] = true
	fn2.call()
	await _drive(dn2)
	eq(GameState.inventory.size(), inv1, "...the dug square gives nothing twice")
	# the probe and the hints by taps
	var und := -1
	for i in (RB.sitting().grid as Array).size():
		if not bool(RB.sitting().grid[i].dug) and und < 0:
			und = i
	v2.tool = "probe"
	var m0 := GameState.minute
	var dn3 := [false]
	var fn3 := func():
		await v2._dig_at(und)
		dn3[0] = true
	fn3.call()
	await _drive(dn3)
	eq(GameState.minute - m0, RB.PROBE_MIN, "a probe by tap: its minutes")
	check(str(RB.sitting().grid[und].probe) != "" and not bool(RB.sitting().grid[und].dug), "...marked, not dug")
	check(str(v2._say_l.text).contains("rod"), "...and said")
	check((v2._tools.probe as Control).custom_minimum_size.y >= 64, "the probe toggle is 64 px+")
	v2._on_back()
	await wait(0.1)
	if is_instance_valid(v2):
		v2.queue_free()
	# after a night
	GameState.save_game(7)
	GameState.new_game()
	GameState.load_game(7)
	GameState.day += 1
	RB.on_load()
	var v3 = load("res://scenes/venues/riverbank/riverbank.tscn").instantiate()
	tree.root.add_child(v3)
	await wait(0.1)
	check(RB.sitting().is_empty(), "the next day: no old sitting")
	if RB.river() != "high":
		check(not str(v3._card_info("tip").line).contains("still open"), "...the card doesn't offer one")
		v3._begin("tip")
		check(int(RB.sitting().n) == 2, "...a new sitting (n %d)" % int(RB.sitting().get("n", 0)))
		v3._on_back()
	await wait(0.1)
	if is_instance_valid(v3):
		v3.queue_free()
	Router.params = {}
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))
	await wait(0.1)

func scenes() -> void:
	open_up()
	RB.data().erase("open")
	var s0 := snapshot()
	var m0 := GameState.money
	var r0 := GameState.reputation
	await play("intro")
	check(RB.unlocked(), "the intro's `call riverbank open` opens it")
	for l in ["first", "urn", "shard", "pieces"]:
		await play(l)
	GameState.flags["rb_plaque"] = 1
	await play("first")
	for fl in [["vivian_rival", 1], ["vivian_ally", 1], ["cg_sk", 1]]:
		GameState.flags[fl[0]] = fl[1]
		RB.cg()["stage"] = 2
		await play("charger_vivian")
		eq(RB.cg_stage(), 3, "Vivian's scene (%s): the third window" % fl[0])
		GameState.flags.erase(fl[0])
	eq(snapshot(), s0, "no warmth or rel moved by any scene")
	eq(GameState.money, m0, "...nor money")
	eq(GameState.reputation, r0, "...nor reputation")
	# the payoff scene: the first choice (give)
	RB.cg()["stage"] = 3
	RB.cg()["frags"] = []
	for k in RB.FRAGS:
		RB._got_frag(false)
	var inst := RB.charger_inst()
	for st in RB.STAGES.size():
		var m := RB.mw_of(inst)
		m["stage"] = st
		RB.job_done({"uid": str(inst.uid), "opt": str(RB.STAGES[st].opts[0].k)})
	eq(RB.cg_stage(), 5, "restored")
	GameState.day += 1
	var dn := [false]
	var fn := func():
		await RB.present_payoff()
		dn[0] = true
	fn.call()
	await _drive(dn)
	eq(RB.cg_stage(), 6, "the payoff scene's first choice: given")
	eq(str(GameState.flags.get("cg_to", "")), "vivian", "...to Vivian")
	eq(snapshot(), s0, "...no warmth")

func ending() -> void:
	var src := FileAccess.get_file_as_string("res://data/story/ending.vn")
	for l in ["works_end", "works_case", "works_case_whole", "works_viv", "works_viv_booth", "works_mw", "works_bench"]:
		check(src.contains("label %s\n" % l), "ending label %s" % l)
	var se := FileAccess.get_file_as_string("res://scenes/hub/season_end.gd")
	check(se.contains("end_cg") and se.contains("end_mws"), "season_end sets the ending's flags")
