extends "res://tools/test_base.gd"
## Rework step 22: the whole game together, through the free-play year. One average trader's run with every system
## on at once (the econ sim: sourcing, the booth, Dot, the favours at an average player's friendship pacing, the
## Historical Society, Hartwell's, the riverbank and the masterworks, the Window Walk and Founders' Day, the town's
## festivals; then Continue on the season's end morning, Dot's list paid for as the bank allows), the Larkspur story
## played by a timeline that loses three pieces into the chains in the season and buys them back in the free-play
## year, to day 176 (into year 3). Every morning it checks:
##   - no item is duplicated (one uid once; across your stock, the Society's case and Hartwell's saleroom) or orphaned
##     (a booth slot, a workshop job, a Swapline listing, a set-aside or a chapter's hold pointing at nothing)
##   - the Larkspur registry agrees with your stock (a piece "yours" is in it exactly once, genuine; a genuine piece in
##     it is "yours"), and every piece elsewhere has a way back (LC.routes) on every day of every year
##   - the clock and calendar hold (the day, the week name, the weekday maths) and the money's a number
## At points along the way (days 30, 84, 85, 120, 168, 176) it saves, loads into a fresh game and compares what came
## back (money, day, stock, the registry, the standing, flags, every system's state), then plays on from the loaded
## game. At the end: the season's ending resolved (its flags; ending.vn walks to its end), the set made whole in the
## free-play year plays the late epilogue once (ending.vn late_whole walks), the year's end came with its card's
## figures, the festivals came round in year 2, Founders' Day / the Window Walk in both years, rent flat after week 12.
## Round 2 (the critic: "the test overclaims"), so the run is honest:
##   - no money is ever put in: a piece bought back waits until the till can pay for it and still meet the rent
##   - the booth's regulars and their requests run (the sim's requests_on: asks, hand-overs, beats, friends' turns)
##   - the year's end and Dot's list go through YE.open_end / close_end / open_list, the state half of YE.present
##   - every festival is on a Saturday and every rent night a Sunday; all six festivals went (the sim's own count
##     and FS.went), and the Mall Standing's festival row is exactly the points the six attend() calls returned
##   - after each attend() (before its end scene would play) the game is saved and loaded, and the end scene takes
##     the same road through rw22_festivals.vn before and after; attend() again is a no-op
##   - every rent night was paid in full: an average trader never meets the new rule's game over
## (The economy bands are tests/rw22_econ_test.gd; the free-play year's systems one by one tests/rw22_free_play_test.gd.)

const Sim := preload("res://tests/lib/econ_sim.gd")
const LK := preload("res://autoload/larkspur.gd")
const LC := preload("res://autoload/lark_chains.gd")
const MS := preload("res://autoload/mall_standing.gd")
const FD := preload("res://scenes/hub/founders_day.gd")
const FS := preload("res://scenes/hub/festivals.gd")
const SE := preload("res://scenes/hub/season_end.gd")
const YE := preload("res://scenes/hub/year_end.gd")
const HS := preload("res://autoload/society.gd")
const HW := preload("res://autoload/hartwells.gd")
const RB := preload("res://autoload/riverbank.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const AVG_PLAN := {"dot": [[20, 2], [52, 3], [65, 4]], "benny": [[15, 2], [44, 3], [66, 4]], "ike": [[29, 1], [47, 2], [61, 3]],
	"june": [[25, 1], [38, 2], [71, 3]], "marisol": [[32, 2]], "gus": [[32, 1]], "vivian": [[58, 0], [78, 1]]}
const DAYS := 176
const SAVE_AT := [30, 84, 85, 120, 168, 176]
## The Larkspur story as a timeline: [day, piece, "in" | "out:<holder>" | "back"] ("back": bought back by its route).
const TL := [[1, "larkspur_sugar_bowl", "in"], [9, "larkspur_sugar_bowl", "out:vivian"], [33, "larkspur_creamer", "in"],
	[45, "larkspur_teapot", "in"], [52, "larkspur_teapot", "out:buyer"], [58, "larkspur_cake_stand", "in"],
	[71, "larkspur_cake_stand", "out:customer:walt"], [83, "larkspur_vase", "in"],
	[96, "larkspur_sugar_bowl", "back"], [110, "larkspur_teapot", "back"], [124, "larkspur_cake_stand", "back"]]

var S
var log := {"fd": [], "fw": [], "fest": [], "fest_pts": 0, "fest_trips": 0, "pending_back": [], "whole": -1, "late": -1, "saves": [], "routes_ok": 0, "elsewhere_days": 0, "back": {}, "end": {}, "year_end": {}}
var _bad_days := {}

func run() -> void:
	BL.register_cast()
	GameState.autosave_enabled = false
	S = Sim.new()
	S.fd_on = false   # the hook holds both town days every year (the sim's own fd_on is day 77 only)
	S.society_on = true
	S.hartwells_on = true
	S.dig_on = true
	S.favours_on = true
	S.friends_plan = AVG_PLAN
	S.fest_on = true
	S.continue_on = true
	S.proj_on = true
	S.requests_on = true
	S.day_hook = _hook
	S.fest_after = _fest_after
	var t0 := Time.get_ticks_msec()
	var r: Dictionary = S.play("average", DAYS, 7)
	print("rw22 integration: %d days in %.1f s; money $%d, worth $%d, fair $%d; %s" % [DAYS, (Time.get_ticks_msec() - t0) / 1000.0, int(r.money), int(r.worth), int(r.fair), str(r.fest)])
	print("rw22 integration: regulars %s" % str(r.rg))
	print("rw22 integration: standing %d (%s, Landmark day %d): %s" % [MS.points(), MS.tier_name(), MS.tier_day(3), str(MS.breakdown())])
	print("rw22 integration: saves %s; elsewhere-days %d (all with a way back: %d); town days %s / %s; festivals %s; whole %d, late %d; end %s; year end %s" % [
		str(log.saves), int(log.elsewhere_days), int(log.routes_ok), str(log.fw), str(log.fd), str(log.fest), int(log.whole), int(log.late), str(log.end), str(log.year_end)])
	check(not bool(r.over), "no game over")
	eq(GameState.day, DAYS + 1, "played through to day %d" % (DAYS + 1))
	check(_bad_days.is_empty(), "no integrity problem on any day: %s" % str(_bad_days).substr(0, 600))
	eq(int(log.routes_ok), int(log.elsewhere_days), "every day a piece was elsewhere it had a way back")
	check(int(log.elsewhere_days) > 60, "...and the chains were exercised (%d piece-days elsewhere)" % int(log.elsewhere_days))
	eq((log.saves as Array).size(), SAVE_AT.size(), "saved and loaded at each point")
	# the season's end
	var end: Dictionary = log.end
	eq(str(end.get("variant", "")), "modest", "the season ended with two of five held: 'modest' (%s)" % str(end))
	eq(int(end.get("pieces", -1)), 2, "...two pieces held at the end")
	check(bool(end.get("walked", false)), "...and ending.vn walked to its end")
	check(SE.in_free_play(), "Continue chosen")
	# both town days both years, the festivals both years
	eq((log.fw as Array).size(), 2, "the Window Walk in both years (%s)" % str(log.fw))
	eq((log.fd as Array).size(), 2, "Founders' Day in both years (%s)" % str(log.fd))
	eq(log.fest, [20, 62, 69, 104, 146, 153], "the festivals, both years (%s)" % str(log.fest))
	for fd in log.fest:
		eq(Palette.weekday(int(fd)), "Saturday", "festival day %d is a Saturday" % int(fd))
	eq(int(r.fest.went), 6, "the trader went to all six festivals (the sim's count)")
	for k in ["porch", "social", "boats"]:
		for y in [1, 2]:
			check(FS.went(k, y), "FS.went(%s, year %d)" % [k, y])
	eq(int(log.fest_trips), 6, "six save/load round trips between attend() and the end scene")
	var frow := 0
	for row in MS.breakdown():
		if str(row[0]) == str(MS.PARTNERS.festivals):
			frow = int(row[1])
	eq(frow, int(log.fest_pts), "the Mall Standing's festival row is the points attend() gave (%d)" % int(log.fest_pts))
	check(frow > 0, "...and it's something")
	# the rent: every Sunday paid in full, never a game over
	var nights := 0
	for e in GameState.rent_log:
		nights += 1
		check(bool(e.get("paid", false)) and not bool(e.get("loan", false)), "week %d rent paid" % int(e.get("week", 0)))
	eq(nights, DAYS / 7, "a rent night every week (%d)" % nights)
	check(not bool(GameState.flags.get("game_over", false)), "the average trader never missed a rent")
	check((log.pending_back as Array).is_empty(), "every piece bought back with the trader's own money (%s)" % str(log.pending_back))
	# the booth's regulars ran
	# (2026-12-22, 13 seasons: 1-3 filled a season with the realistic booth, 1-4 before it: this one run only shows it works)
	check(int(r.rg.asked) >= 5 and int(r.rg.filled) >= 1, "regulars asked and had requests filled (%s)" % str(r.rg))
	# the set made whole in the free-play year: on show, the late epilogue once
	eq(LK.count_yours(), 5, "all five home by the end")
	check(int(log.whole) > GameState.SEASON_DAYS, "the whole set on show after the season (day %d)" % int(log.whole))
	check(int(log.late) > int(log.whole), "the late epilogue the morning after (day %d)" % int(log.late))
	check(bool(GameState.flags.get("late_ending_seen", false)), "...seen once")
	check(not FD.late_due(), "...and not again")
	check(bool(log.get("late_walked", false)), "ending.vn late_whole walked to its end")
	eq(str(GameState.flags.get("late_variant", "")), "complete", "the late ending's variant: complete")
	# the year's end (year 2 ended on day 168: its card on day 169)
	check(not (log.year_end as Dictionary).is_empty(), "year 2's end came (%s)" % str(log.year_end))
	check(int(log.year_end.get("sold", 0)) > 5000, "...its card counts the year's own sales ($%d)" % int(log.year_end.get("sold", 0)))
	check(int(log.year_end.get("fs", 0)) == 3, "...and the year's three festivals (%d)" % int(log.year_end.get("fs", 0)))
	# rent after week 12
	var late_rents: Array = []
	for e in GameState.rent_log:
		if int(e.get("week", 0)) > 12:
			late_rents.append(int(e.get("amount", 0)))
	check(late_rents.size() >= 12, "rent nights after week 12 (%d)" % late_rents.size())
	for a in late_rents:
		eq(a, GameState.rent_for_week(12), "rent flat at the week-12 level")
	# the late game kept cycling into the free-play year
	for hd in [88, 95, 158, 165]:
		check(HW.sale_on(hd) and not HW.catalogue(hd).is_empty(), "Hartwell's sells every Thursday of the free-play year (day %d)" % hd)
	check(int(r.rb.sittings) >= 6, "the riverbank kept on through the year (%d sittings)" % int(r.rb.sittings))
	check(int(r.soc.visits) >= 6, "the Society kept on (%d visits)" % int(r.soc.visits))
	check(int(r.fest.proj) >= 1, "Dot's list got used (%d projects, $%d)" % [int(r.fest.proj), int(r.fest.proj_spent)])
	GameState.autosave_enabled = true

# =============================================================================================
func _hook(d: int) -> void:
	_story(d)
	_town_days(d)
	_check(d)
	if d == GameState.SEASON_DAYS:
		# the ending as the hub plays it on day 85's morning: flags now (they're set again then), ending.vn walked
		pass
	if d == GameState.SEASON_DAYS + 1:
		var f := GameState.flags
		log.end = {"variant": str(f.get("end_variant", "")), "tier": int(f.get("end_tier", -1)), "pieces": int(f.get("end_pieces", -1))}
		log.end["walked"] = _walk_ending("start")
	if d % 7 == 0:
		check(Palette.weekday(d) == "Sunday" and GameState.days_until_rent() == 0, "day %d: rent night is a Sunday" % d)
	if YE.due() == "end":
		# the hub's year-end morning: YE.present's own state calls around its scene and card
		var st := YE.open_end()
		log.year_end = st
		check(_walk("res://data/story/rw22_festivals.vn", "ye_end")[0], "day %d: the year's-end scene walks to its end" % d)
		YE.close_end(st)
		check(YE.due() == "", "day %d: the year's end isn't due again" % d)
	elif YE.due() == "list":
		YE.open_list()
		check(YE.due() == "", "day %d: Dot's list isn't due again" % d)
	if SAVE_AT.has(d):
		_round_trip(d)

func _story(d: int) -> void:
	# a piece waiting to be bought back: when the till can pay its route's price and still meet the next rent
	for id in (log.pending_back as Array).duplicate():
		var rs := LC.routes(str(id))
		if rs.is_empty():
			continue
		var price := int(rs[0].get("price", 0))
		if GameState.money < price + GameState.next_rent():
			continue
		var holder := str(rs[0].get("holder", ""))
		var got := LC.recover(str(id), price)
		check(not got.is_empty() and LK.state(str(id)) == "yours", "day %d: %s bought back from %s for $%d (the till's own money)" % [d, id, holder, price])
		log.back[id] = [d, price]
		(log.pending_back as Array).erase(id)
	for ev in TL:
		if int(ev[0]) != d:
			continue
		var id := str(ev[1])
		var what := str(ev[2])
		if what == "in":
			GameState.story_give(id, "estate", 0)
			check(LK.state(id) == "yours", "day %d: %s came in" % [d, id])
		elif what == "back":
			var rs := LC.routes(id)
			check(not rs.is_empty(), "day %d: a way back for %s (%s)" % [d, id, LK.holder(id)])
			(log.pending_back as Array).append(id)
		else:
			for it in GameState.inventory.duplicate():
				if str(it.id) == id and LK.is_genuine(it):
					it["sold_for"] = 650
					GameState.remove_item(str(it.uid), what.trim_prefix("out:"))
					GameState.add_money(650, "Sold " + str(ItemDB.get_def(id).name))
			check(LK.state(id) == "elsewhere", "day %d: %s let go (%s)" % [d, id, LK.holder(id)])

## rw22 r2: right after a festival's attend(), before its end scene: the end scene's road through the script, then a
## save and a load into a fresh game, the same road again, attend() again a no-op, the result's points logged.
func _fest_after(k: String, r: Dictionary) -> void:
	var d := GameState.day
	var y := FS.year_of(d, k)
	log.fest_pts = int(log.fest_pts) + int(r.get("pts", 0))
	if not log.fest.has(d):
		log.fest.append(d)
	var before: Array = _walk("res://data/story/rw22_festivals.vn", k + "_end")
	var fp := _fingerprint()
	var dd := GameState._to_dict()
	var fl := FileAccess.open(GameState.SAVE_PATH % 6, FileAccess.WRITE)
	fl.store_string(JSON.stringify(dd))
	fl.close()
	GameState.new_game()
	check(GameState.load_game(6), "day %d %s: the save between attend() and the end scene loads" % [d, k])
	var after: Array = _walk("res://data/story/rw22_festivals.vn", k + "_end")
	check(bool(before[0]) and bool(after[0]), "day %d %s: the end scene walks to its end" % [d, k])
	eq(str(after[1]), str(before[1]), "day %d %s: the end scene takes the same road after the load" % [d, k])
	var fp2 := _fingerprint()
	for key in ["money", "uids", "flags", "points", "factor"]:
		eq(str(fp2[key]), str(fp[key]), "day %d %s: %s survives the load" % [d, k, key])
	check(FS.went(k, y), "day %d %s: went, after the load" % [d, k])
	var again := FS.attend(k, [])
	check(bool(again.get("again", false)) and int(again.pts) == 0, "day %d %s: attend() again changes nothing" % [d, k])
	log.fest_trips = int(log.fest_trips) + 1

## Walks a .vn label to its end the way the player would (first choice; flags read, sets applied to a scratch
## copy only). Returns [reached the end, the labels it went through].
func _walk(path: String, label: String) -> Array:
	var sc := VNParser.parse(FileAccess.get_file_as_string(path))
	var pc := int(sc.labels.get(label, -1))
	var road: Array = [label]
	var steps := 0
	while pc >= 0 and pc < sc.cmds.size() and steps < 3000:
		steps += 1
		var c: Dictionary = sc.cmds[pc]
		pc += 1
		match str(c.t):
			"jump":
				road.append(str(c.target))
				pc = int(sc.labels.get(str(c.target), -1))
			"if":
				if VNParser.eval_cond(str(c.cond)):
					road.append(str(c.target))
					pc = int(sc.labels.get(str(c.target), -1))
			"choice":
				var o: Dictionary = c.options[0]
				if str(o.get("target", "")) != "":
					road.append(str(o.target))
					pc = int(sc.labels.get(str(o.target), -1))
			"end":
				return [true, road]
	return [false, road]

## The town's two exhibition days every year (the hub's morning), Dot's weekend offer to show the whole set, the
## late epilogue.
func _town_days(d: int) -> void:
	var ev := FD.due_event()
	if ev != "":
		var r := FD.hold(FD.auto_picks(), ev)
		for o in r.offers:
			if int(o.price) > int(o.value) * 1.3:
				FD.accept_offer(o)
		(log.fd if ev == "founders" else log.fw).append(d)
	elif FD.whole_due():
		FD.show_whole()
		log.whole = d
	if FD.late_due():
		SE.prepare(true)
		GameState.flags["late_ending_seen"] = d
		log.late = d
		log["late_walked"] = _walk_ending("late_whole")

func _walk_ending(label: String) -> bool:
	var sc := VNParser.parse(FileAccess.get_file_as_string("res://data/story/ending.vn"))
	var pc := int(sc.labels.get(label, -1))
	var steps := 0
	while pc >= 0 and pc < sc.cmds.size() and steps < 3000:
		steps += 1
		var c: Dictionary = sc.cmds[pc]
		pc += 1
		match str(c.t):
			"jump":
				pc = int(sc.labels.get(str(c.target), -1))
			"if":
				if VNParser.eval_cond(str(c.cond)):
					pc = int(sc.labels.get(str(c.target), -1))
			"call":
				GameState._on_vn_hook(str(c.name), c.args)
			"choice":
				var o: Dictionary = c.options[0]
				if str(o.get("target", "")) != "":
					pc = int(sc.labels.get(str(o.target), -1))
			"end":
				return true
	return false

## Every morning's integrity checks.
func _check(d: int) -> void:
	var bad: Array = []
	var seen := {}
	for it in GameState.inventory:
		var u := str(it.get("uid", ""))
		if u == "" or seen.has(u):
			bad.append("dup/empty uid %s" % u)
		seen[u] = "stock"
	for l in HS.data().get("loans", []):
		var u := str((l.get("inst", {}) as Dictionary).get("uid", ""))
		if seen.has(u):
			bad.append("loan %s also in %s" % [u, str(seen[u])])
		seen[u] = "society"
	for c in HW.data().get("cons", []):
		var u := str((c.get("inst", {}) as Dictionary).get("uid", ""))
		if seen.has(u):
			bad.append("consignment %s also in %s" % [u, str(seen[u])])
		seen[u] = "hartwells"
	for s in GameState.booth:
		if str(s) != "" and str(seen.get(str(s), "")) != "stock":
			bad.append("booth slot -> %s not in stock" % str(s))
	for j in GameState.workshop_jobs:
		var u := str(j.get("uid", ""))
		if u != "" and str(j.get("kind", "")) != "masterwork" and str(seen.get(u, "")) != "stock":
			bad.append("workshop job -> %s not in stock" % u)
	for l in GameState.listings:
		if not bool(l.get("sold", false)) and not bool(l.get("closed", false)) and str(seen.get(str(l.get("uid", "")), "")) != "stock":
			bad.append("listing -> %s not in stock" % str(l.get("uid", "")))
	# the registry and your stock agree
	for id in LK.PIECES:
		var n := 0
		for it in GameState.inventory:
			if LK.is_genuine(it) and str(it.id) == str(id):
				n += 1
		var st := LK.state(str(id))
		if st == "yours" and n != 1:
			bad.append("%s yours but %d genuine in stock" % [id, n])
		if st != "yours" and n > 0:
			bad.append("%s %s but %d genuine in stock" % [id, st, n])
		if st == "elsewhere":
			log.elsewhere_days = int(log.elsewhere_days) + 1
			if not LC.routes(str(id)).is_empty():
				log.routes_ok = int(log.routes_ok) + 1
			else:
				bad.append("%s elsewhere (%s) with no way back" % [id, LK.holder(str(id))])
	# the calendar
	if GameState.day != d:
		bad.append("day %d != %d" % [GameState.day, d])
	if SE.week_name(d) == "" or (d > 84 and not SE.week_name(d).begins_with("Y")):
		bad.append("week name %s" % SE.week_name(d))
	if typeof(GameState.money) != TYPE_INT:
		bad.append("money not an int")
	if not bad.is_empty():
		_bad_days[d] = bad

## Saves, loads into a fresh game, compares, plays on from what loaded.
func _round_trip(d: int) -> void:
	var before := _fingerprint()
	var dd := GameState._to_dict()
	var fl := FileAccess.open(GameState.SAVE_PATH % 6, FileAccess.WRITE)
	fl.store_string(JSON.stringify(dd))
	fl.close()
	GameState.new_game()
	check(GameState.load_game(6), "day %d: the save loads" % d)
	var after := _fingerprint()
	for k in before:
		eq(str(after.get(k, "")), str(before[k]), "day %d: %s round-trips" % [d, k])
	log.saves.append(d)

func _fingerprint() -> Dictionary:
	var uids: Array = []
	for it in GameState.inventory:
		uids.append(str(it.uid))
	uids.sort()
	var lk := {}
	for id in LK.PIECES:
		lk[id] = [LK.state(str(id)), LK.holder(str(id)), int(LK.entry(str(id)).get("next_at", 0))]
	var fs := {}
	for f in GameState.flags:
		if str(f).begins_with("fs_") or str(f).begins_with("proj_") or str(f).begins_with("ye_") or str(f) in ["free_play", "season_over", "end_variant", "late_ending_seen"]:
			fs[str(f)] = JSON.stringify(GameState.flags[f], "", true)
	return {"money": GameState.money, "day": GameState.day, "minute": GameState.minute, "uids": ",".join(uids), "lk": JSON.stringify(lk, "", true), "points": MS.points(),
		"tier": MS.tier(), "flags_n": GameState.flags.size(), "flags": JSON.stringify(fs, "", true), "rep": GameState.reputation, "booth": str(GameState.booth.filter(func(u): return str(u) != "")),
		"society": str(HS.data().get("loans", []).size()) + "/" + str(HS.data().get("docs", 0)), "hw": str(HW.data().get("cons", []).size()),
		"rb": JSON.stringify(RB.data().get("plots", {}), "", true), "friends": str(GameState.friendship.keys().size()), "jobs": GameState.workshop_jobs.size(),
		"factor": "%.3f" % BL.mall_factor(GameState.day), "standing": JSON.stringify(MS.breakdown(), "", true)}
