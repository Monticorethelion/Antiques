extends "res://tools/test_base.gd"
## Rework step 10: Mall Standing (autoload/mall_standing.gd).
## - tiers: Sleepy -> Talked about (two pieces, or a strong first month) -> Destination (three pieces held
##   and an exhibition, or until step 11 a high standing: about four pieces and a good name) -> Landmark
##   (the whole set held and exhibited: step 11's hook); a tier once reached is kept
## - no farming: a piece counts from the first day it's yours; selling it and buying it back (again and
##   again) never adds points, and the exhibition hook counts each key once
## - effects: more browsers (weekends more), Benny's Swapline buyers, Ike's walk-ins, Dot's cut with
##   Pearl's help, new dealers; Sleepy changes nothing
## - scenes: one per tier, in order, the next morning
## - save/load; an old save works its standing out from the registry's history on load
## - a typical season: when careless / average / expert players reach each tier (real econ sims with
##   the story's Larkspur pieces arriving on their usual days)

const LK := preload("res://autoload/larkspur.gd")
const LC := preload("res://autoload/lark_chains.gd")
const MS := preload("res://autoload/mall_standing.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const SW := preload("res://scenes/booth/swapline_market.gd")
const Sim := preload("res://tests/lib/econ_sim.gd")

const RUN_ID := "rw10_fixed_run"

func run() -> void:
	BL.register_cast()
	thresholds()
	trading_alone()
	ratchet()
	no_farming()
	exhibit_hook()
	effects()
	scenes()
	save_load()
	old_saves()
	season()

func fresh(d: int, money := 100000) -> void:
	GameState.new_game()
	GameState.stats["run_id"] = RUN_ID
	GameState.day = d
	GameState.money = money

func give(id: String) -> Dictionary:
	return GameState.story_give(id, "estate", 0)

func thresholds() -> void:
	fresh(3)
	eq(MS.refresh(), 0, "a new game is Sleepy")
	eq(MS.tier_name(), "Sleepy", "named Sleepy")
	give("larkspur_sugar_bowl")
	eq(MS.points(), MS.PIECE_HELD, "Rosalind's sugar bowl counts")
	eq(MS.refresh(), 0, "one piece alone isn't talk of the town")
	GameState.day = 10
	give("larkspur_creamer")
	eq(MS.refresh(), 1, "two pieces held: Talked about (%d points)" % MS.points())
	eq(MS.tier_day(1), 10, "the day it was reached")
	GameState.day = 30
	give("larkspur_teapot")
	GameState.reputation = 90
	GameState.stats["best_rep"] = 90
	check(MS.points() >= MS.DEST, "three pieces and a top name pass Destination's points (%d)" % MS.points())
	eq(MS.refresh(), 1, "...but without an exhibition it needs the higher bar (%d < %d)" % [MS.points(), MS.DEST_ALT])
	GameState.stats["sold_total"] = 15000
	GameState.customers["mabel"] = {"purchases": 4, "regular": true, "request": null, "requests_done": 3}
	check(MS.points() >= MS.DEST_ALT, "plus sales and requests (%d)" % MS.points())
	eq(MS.refresh(), 2, "three pieces and a great name: Destination (pre-step-11 route)")
	# two pieces and the best name in town is not Destination
	fresh(3)
	give("larkspur_sugar_bowl")
	give("larkspur_creamer")
	GameState.reputation = 100
	GameState.stats["best_rep"] = 100
	GameState.stats["sold_total"] = 30000
	GameState.stats["sets_sold"] = 5
	GameState.customers["mabel"] = {"purchases": 9, "regular": true, "request": null, "requests_done": 9}
	check(MS.points() >= MS.DEST, "plenty of points (%d)" % MS.points())
	eq(MS.refresh(), 1, "...but Destination needs %d Larkspur pieces in your hands" % MS.DEST_MIN_PIECES)
	eq(str(MS.next_goal().name), "Destination", "the next goal is named")
	check(str(MS.next_goal().needs).contains("Larkspur"), "and says what's missing: %s" % str(MS.next_goal().needs))
	# Landmark: the whole set, exhibited (step 11's hook)
	for id in ["larkspur_teapot", "larkspur_cake_stand", "larkspur_vase"]:
		give(id)
	eq(MS.pieces_held(), 5, "the whole set held")
	eq(MS.refresh(), 2, "the whole set alone isn't a Landmark")
	MS.add_standing("exhibit", 20, MS.FULL_SET_KEY)
	eq(MS.refresh(), 3, "the whole set exhibited: Landmark")
	eq(MS.tier_name(), "Landmark", "named Landmark")
	eq(MS.next_goal(), {}, "nothing beyond Landmark")

func trading_alone() -> void:
	# a strong first month without a single piece: Talked about; never further
	fresh(28)
	GameState.reputation = 50
	GameState.stats["best_rep"] = 50
	GameState.stats["sold_total"] = 6000
	GameState.customers["mabel"] = {"purchases": 4, "regular": true, "request": null, "requests_done": 2}
	GameState.customers["walt"] = {"purchases": 4, "regular": true, "request": null, "requests_done": 1}
	eq(MS.refresh(), 0, "a decent month with no Larkspur: still Sleepy (%d)" % MS.points())
	GameState.reputation = 72
	GameState.stats["best_rep"] = 72
	GameState.stats["sets_sold"] = 1
	eq(MS.refresh(), 1, "a strong first month: Talked about without a piece (%d)" % MS.points())
	GameState.reputation = 100
	GameState.stats["best_rep"] = 100
	GameState.stats["sold_total"] = 50000
	GameState.stats["sets_sold"] = 9
	GameState.customers["mabel"]["requests_done"] = 20
	eq(MS.trading_points(), 24 + 12 + MS.REQ_CAP + MS.SET_CAP, "trading is capped (%d)" % MS.trading_points())
	eq(MS.refresh(), 1, "trading alone never makes a Destination: it takes the Larkspur pieces")

func ratchet() -> void:
	fresh(5)
	var a := give("larkspur_sugar_bowl")
	give("larkspur_creamer")
	eq(MS.refresh(), 1, "Talked about")
	BL.record_sale("mabel", a, 400)
	check(MS.points() < MS.TALKED, "a piece let go counts for less (%d)" % MS.points())
	eq(MS.points(), MS.PIECE_HELD + MS.PIECE_GONE, "held + let go")
	eq(MS.refresh(), 1, "...but word sticks: the tier stays")
	eq(MS.tier_for(), 0, "(what it earns today is lower)")

func no_farming() -> void:
	fresh(5)
	give("larkspur_sugar_bowl")
	var inst := give("larkspur_creamer")
	MS.refresh()
	var p0 := MS.points()
	var c0: Dictionary = MS.data().credit.duplicate()
	for k in 6:
		GameState.day += 3
		BL.record_sale("mabel", inst, 300 + 50 * k)
		MS.refresh()
		check(MS.points() < p0, "sold: fewer points")
		GameState.day += 1
		inst = LC.recover("larkspur_creamer", -1)
		check(not inst.is_empty(), "bought back (%d)" % k)
		MS.refresh()
		eq(MS.points(), p0, "bought back %d times: no more points than before the first sale" % (k + 1))
	eq(MS.data().credit, c0, "credit days are the first ones")
	eq(MS.tier(), 1, "the tier never climbs by farming")
	check(int(GameState.stats.get("lk_buybacks", 0)) >= 6, "(six real buy-backs)")
	# the same piece through a cashless route: still the first credit
	eq(int(MS.data().credit["larkspur_creamer"]), 5, "the creamer's first day")
	# an old lk_back_ flag on a piece never in the history still credits once (first recovery only)
	GameState.flags["lk_back_vase"] = 44
	MS.refresh()
	eq(int(MS.data().credit.get("larkspur_vase", -1)), 44, "lk_back_<piece> day is read")
	var pv := MS.points()
	GameState.flags["lk_back_vase"] = 60
	MS.refresh()
	eq(int(MS.data().credit["larkspur_vase"]), 44, "a later recovery doesn't move the first day")
	eq(MS.points(), pv, "nor add points")

func exhibit_hook() -> void:
	fresh(40)
	for id in ["larkspur_sugar_bowl", "larkspur_creamer", "larkspur_teapot"]:
		give(id)
	GameState.reputation = 50
	GameState.stats["best_rep"] = 50
	GameState.stats["sold_total"] = 5000
	var p := MS.points()
	check(p >= MS.DEST - 20 and p < MS.DEST_ALT, "three pieces and a fair name (%d)" % p)
	eq(MS.refresh(), 1, "no exhibition yet")
	GameState.add_standing("exhibit", 12, "founders_1")
	eq(MS.points(), p + 12, "the exhibition counts")
	GameState.add_standing("exhibit", 12, "founders_1")
	GameState.add_standing("exhibit", 8, "founders_1")
	eq(MS.points(), p + 12, "the same exhibition twice counts once, at its best")
	check(MS.has_exhibit(), "recorded as an exhibition")
	eq(MS.refresh(), 2, "three pieces + an exhibition: Destination (%d points)" % MS.points())
	# the VN hook
	fresh(40)
	GameState._on_vn_hook("standing", ["exhibit", "15", "founders_2"])
	eq(MS.extra_points(), 15, "call standing exhibit 15 founders_2")
	check(MS.has_exhibit("founders_2"), "by key")

func set_tier(t: int) -> void:
	MS.data()["tier"] = t

func effects() -> void:
	fresh(18)   # day 18: a Thursday
	GameState.reputation = 45
	BL.ensure_booth()
	var tue := 16
	var sat := 20
	eq(Palette.weekday_short(sat), "Sat", "(day 20 is a Saturday)")
	var base_wk := BL.expected_visitors(30, 660, 780, tue)
	var base_we := BL.expected_visitors(30, 660, 780, sat)
	var dot0 := DM.rate()
	eq(dot0, DM.COMMISSION, "Sleepy: Dot's usual cut")
	var walk0 := walkin_share(0)
	var swap0 := swap_threads()
	for t in [1, 2, 3]:
		set_tier(t)
		var wk := BL.expected_visitors(30, 660, 780, tue) / base_wk
		var we := BL.expected_visitors(30, 660, 780, sat) / base_we
		check(absf(wk - MS.VISIT[t]) < 0.001, "tier %d: weekday browsers x%.2f" % [t, wk])
		check(absf(we - MS.WEEKEND_VISIT[t]) < 0.001, "tier %d: weekend browsers x%.2f" % [t, we])
		check(we > wk, "weekends gain more")
		check(MS.VISIT[t] <= 1.12 and MS.WEEKEND_VISIT[t] <= 1.25, "modest boosts")
	set_tier(1)
	eq(DM.rate(), DM.COMMISSION, "Talked about: Dot's cut unchanged")
	var walk1 := walkin_share(1)
	check(walk1 > walk0 * 1.15, "Ike sends shoppers: more walk-ins (%.3f -> %.3f)" % [walk0, walk1])
	var ike := 0
	for k in 40:
		GameState.day = 18 + k
		BL._walkin_cache.clear()
		for cid in BL.walkin_ids():
			if str(BL.walkin_def(str(cid)).who).contains("Ike"):
				ike += 1
	check(ike >= 60 and ike <= 160, "about a third of walk-ins say Ike sent them (%d of 320)" % ike)
	set_tier(0)
	BL._walkin_cache.clear()
	var ike0 := 0
	for cid in BL.walkin_ids():
		if str(BL.walkin_def(str(cid)).who).contains("Ike"):
			ike0 += 1
	eq(ike0, 0, "Sleepy: Ike sends nobody")
	set_tier(2)
	check(absf(DM.rate() - (DM.COMMISSION - 0.02)) < 0.0001, "Destination: Pearl's help, Dot's cut %.2f" % DM.rate())
	eq(DM.cut_of(100), 13, "13% of $100")
	var swap2 := swap_threads()
	check(swap2 > swap0 * 1.08, "Benny's following: more Swapline buyers (%d -> %d)" % [swap0, swap2])
	set_tier(3)
	check(absf(DM.rate() - 0.12) < 0.0001, "Landmark: 12%")
	GameState.dot_minding["rate"] = 0.10
	check(absf(DM.rate() - 0.07) < 0.0001, "a favour's lower rate still gets Pearl's help (%.2f)" % DM.rate())
	GameState.dot_minding.erase("rate")
	eq(MS.dealers(0).size(), 0, "Sleepy: no new dealers")
	eq(MS.dealers(1).size(), 1, "Talked about: one")
	eq(MS.dealers(2).size(), 3, "Destination: three")
	eq(MS.dealers(3).size(), 5, "Landmark: every empty stall filled")
	for t in 4:
		check(MS.effect_lines(t).size() >= 2, "tier %d says what it brings" % t)
	check(str(MS.effect_lines(3)).contains("heritage"), "the heritage listing at Landmark")
	check(str(MS.effect_lines(2)).contains("13%"), "Dot's cut named at Destination: %s" % str(MS.effect_lines(2)))
	set_tier(0)

## Share of walk-ins among the booth's browsers over many draws at tier t.
func walkin_share(t: int) -> float:
	set_tier(t)
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	var n := 0
	var w := 0
	for k in 300:
		for cid in BL.draw_visitors(r, 4, 16):
			n += 1
			if BL.is_walkin(str(cid)):
				w += 1
	return float(w) / float(n)

## New Swapline buyer threads over two weeks of ticks on a fairly priced listing at the current tier.
func swap_threads() -> int:
	var tot := 0
	var inst: Dictionary = ItemDB.make_instance("hollis_bluebird_teacup", "thrift", RandomNumberGenerator.new())
	for s in 30:
		var l := {"uid": "x", "id": str(inst.id), "price": ItemDB.street_value(inst), "views": 0, "watchers": 0, "threads": [], "sold": false}
		var r := RandomNumberGenerator.new()
		r.seed = 900 + s
		for k in 300:
			SW._tick(l, inst, 2000 * 1440 + 600 + k * 30, r)
			for th in l.threads:
				th.state = "gone"
		tot += (l.threads as Array).size()
	return tot

func scenes() -> void:
	fresh(5)
	eq(MS.scene_due(), 0, "nothing to tell")
	give("larkspur_sugar_bowl")
	give("larkspur_creamer")
	GameState.end_day()
	eq(MS.tier(), 1, "the night works it out")
	eq(MS.scene_due(), 1, "Talked about's scene is due in the morning")
	MS.mark_scene(1)
	eq(MS.scene_due(), 0, "once")
	give("larkspur_teapot")
	GameState.add_standing("exhibit", 30, "founders_1")
	MS.add_standing("exhibit", 40, MS.FULL_SET_KEY)
	give("larkspur_cake_stand")
	give("larkspur_vase")
	GameState.end_day()
	eq(MS.tier(), 3, "straight to Landmark")
	eq(MS.scene_due(), 2, "Destination's scene first")
	MS.mark_scene(2)
	eq(MS.scene_due(), 3, "then Landmark's")
	MS.mark_scene(3)
	eq(MS.scene_due(), 0, "all told")
	for t in [1, 2, 3]:
		check(FileAccess.file_exists("res://data/story/rw10_standing.vn"), "the scenes' script exists")
	var txt := FileAccess.get_file_as_string("res://data/story/rw10_standing.vn")
	for lb in ["tier1", "tier2", "tier3"]:
		check(txt.contains("label " + lb), "scene %s" % lb)

func save_load() -> void:
	fresh(20)
	GameState.autosave_enabled = false
	give("larkspur_sugar_bowl")
	GameState.day = 22
	give("larkspur_creamer")
	GameState.add_standing("exhibit", 7, "window_show")
	MS.refresh()
	MS.mark_scene(1)
	var before := JSON.stringify(GameState.standing)
	var p := MS.points()
	GameState.save_game(7)
	GameState.new_game()
	eq(MS.tier(), 0, "(a new game in between)")
	check(GameState.load_game(7), "loads")
	eq(JSON.stringify(GameState.standing), before, "the standing survives")
	eq(MS.points(), p, "its points")
	eq(MS.tier(), 1, "its tier")
	eq(MS.scene_due(), 0, "the scene already told stays told")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))
	GameState.autosave_enabled = true

func old_saves() -> void:
	# a step-9 save: sugar bowl from day 1, the creamer found on day 32, the teapot sold to a regular on
	# day 50 and bought back from Vivian on day 70; rep 70, $9k sold; no standing in the file
	fresh(1)
	GameState.autosave_enabled = false
	give("larkspur_sugar_bowl")
	GameState.day = 32
	give("larkspur_creamer")
	GameState.day = 45
	var tp := give("larkspur_teapot")
	GameState.day = 50
	BL.record_sale("priya", tp, 500)
	GameState.day = 70
	LK.move("larkspur_teapot", "elsewhere", "vivian", "sold on")
	LC.recover("larkspur_teapot", -1)
	GameState.day = 75
	GameState.reputation = 70
	GameState.stats["best_rep"] = 70
	GameState.stats["sold_total"] = 9000
	var d := GameState._to_dict()
	d.erase("standing")
	var fl := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	fl.store_string(JSON.stringify(d))
	fl.close()
	GameState.new_game()
	check(GameState.load_game(7), "an old save loads")
	var c: Dictionary = MS.data().credit
	eq(int(c.get("larkspur_sugar_bowl", -1)), 1, "sugar bowl credited from day 1")
	eq(int(c.get("larkspur_creamer", -1)), 32, "creamer from day 32")
	eq(int(c.get("larkspur_teapot", -1)), 45, "teapot from its first day (45), not the buy-back")
	eq(MS.points(), 3 * MS.PIECE_HELD + 18 + 8, "points from what it already did (%d)" % MS.points())
	eq(MS.tier(), 1, "Talked about (three pieces, no exhibition, under %d)" % MS.DEST_ALT)
	eq(MS.scene_due(), 1, "the current tier's scene plays once")
	eq(int(MS.data().get("migrated", -1)), 75, "migrated on load")
	# an even older save (no registry at all): the registry builds first, then the standing
	fresh(40)
	give("larkspur_sugar_bowl")
	give("larkspur_creamer")
	var d2 := GameState._to_dict()
	d2.erase("standing")
	d2.erase("larkspur")
	fl = FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	fl.store_string(JSON.stringify(d2))
	fl.close()
	GameState.new_game()
	check(GameState.load_game(7), "a pre-registry save loads")
	eq(MS.pieces_credited(), 2, "both pieces in hand credited")
	eq(MS.tier(), 1, "Talked about")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))
	GameState.autosave_enabled = true

# ---------------------------------------------------------------------------------------- season
## The story's Larkspur pieces on their usual days, by player: [day, id, "in" | "out:<holder>"].
## expert:   keeps the sugar bowl, the Reyes creamer (ch2 sale, day 32), the cake stand on the hill (w6),
##           the teapot hunt (w7), the vase at the finale (day 83).
## average:  keeps the sugar bowl, gets the creamer and the teapot, misses the cake stand on the hill and
##           buys it back from Vivian at w9's truce (day 58); the vase at the finale.
## careless: sells the sugar bowl to Vivian in w2, walks away from the creamer, loses the cake stand and
##           the teapot; wins the vase at the finale (the rest come back in continue mode: rw9).
const TIMELINE := {
	"expert": [[1, "larkspur_sugar_bowl", "in"], [32, "larkspur_creamer", "in"], [39, "larkspur_cake_stand", "in"], [45, "larkspur_teapot", "in"], [83, "larkspur_vase", "in"]],
	"average": [[1, "larkspur_sugar_bowl", "in"], [33, "larkspur_creamer", "in"], [45, "larkspur_teapot", "in"], [58, "larkspur_cake_stand", "in"], [83, "larkspur_vase", "in"]],
	"careless": [[1, "larkspur_sugar_bowl", "in"], [9, "larkspur_sugar_bowl", "out:vivian"], [83, "larkspur_vase", "in"]],
}
const SEASON_SEEDS := [99, 7]

func season() -> void:
	var reach := {}
	for p in ["careless", "average", "expert"]:
		reach[p] = []
		for sd in SEASON_SEEDS:
			var S = Sim.new()
			var tl: Array = TIMELINE[p]
			S.day_hook = func(d: int):
				for ev in tl:
					if int(ev[0]) != d:
						continue
					if str(ev[2]) == "in":
						GameState.story_give(str(ev[1]), "estate", 0)
					else:
						for it in GameState.inventory.duplicate():
							if str(it.id) == str(ev[1]) and LK.is_genuine(it):
								it["sold_for"] = 650
								GameState.remove_item(str(it.uid), str(ev[2]).trim_prefix("out:"))
								GameState.add_money(650, "Sold " + str(ItemDB.get_def(str(ev[1])).name))
			var r: Dictionary = S.play(p, GameState.SEASON_DAYS, sd)
			var days := [MS.tier_day(1), MS.tier_day(2), MS.tier_day(3)]
			reach[p].append(days)
			print("rw10 %s seed %d: Talked about day %d, Destination day %d, Landmark day %d; %d points at the end (%s); rep %d, sold $%d, $%d at the end%s" % [
				p, sd, days[0], days[1], days[2], MS.points(), str(MS.breakdown()), GameState.reputation, int(GameState.stats.get("sold_total", 0)), int(r.money),
				", closed" if bool(r.over) else ""])
	for sd_i in SEASON_SEEDS.size():
		var ex: Array = reach.expert[sd_i]
		var av: Array = reach.average[sd_i]
		var ca: Array = reach.careless[sd_i]
		check(int(ex[0]) > 0 and int(ex[0]) <= 35, "expert: Talked about within the first five weeks (day %d)" % int(ex[0]))
		check(int(ex[0]) >= 10, "...but not in the first week and a half (day %d)" % int(ex[0]))
		check(int(av[0]) > 0 and int(av[0]) <= 45, "average: Talked about by mid-season (day %d)" % int(av[0]))
		check(int(ex[1]) > 0 and int(ex[1]) <= 60, "expert: Destination in the season (day %d)" % int(ex[1]))
		check(int(av[1]) > 0 and int(av[1]) <= GameState.SEASON_DAYS, "average: Destination by the season's end (day %d)" % int(av[1]))
		check(int(av[1]) >= int(ex[1]), "the expert gets there first")
		check(int(ca[1]) < 0, "careless: no Destination in the season (missing pieces, quieter mall)")
		check(int(ex[2]) < 0 and int(av[2]) < 0, "Landmark waits for the exhibition (step 11)")
	# and after the season: the careless player completes the set in continue mode (rw9) and gets there
	fresh(132)
	GameState.reputation = 40
	GameState.stats["best_rep"] = 40
	GameState.stats["sold_total"] = 6000
	for id in LK.PIECES:
		give(id)
	check(MS.refresh() >= 2, "the careless player's late set still makes a Destination (%d points)" % MS.points())
