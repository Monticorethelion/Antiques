extends "res://tools/test_base.gd"
## Rework step 10: Mall Standing (autoload/mall_standing.gd).
## - tiers: Sleepy -> Talked about (two pieces, or a few weeks' trading) -> Destination (three pieces held
##   and an exhibition: step 11's Founders' Day; MS.DEST_ALT_ON is off since step 11) -> Landmark
##   (the whole set held and exhibited: step 11's hook); a tier once reached is kept
## - no farming: a piece counts from the first day it's yours; selling it and buying it back (again and
##   again) never adds points, and the exhibition hook counts each key once
## - effects: more browsers (weekends more), Benny's Swapline buyers, Ike's walk-ins, Dot's cut with
##   Pearl's help, new dealers; Sleepy changes nothing
## - scenes: one per tier, in order, the next morning
## - save/load; an old save works its standing out from the registry's history on load (its Larkspur
##   sales kept out of the sales steps); a load never raises the tier mid-day
## - round 2: the nightly word (a toast with what moved it), the standing outside the card (the mall
##   pin's ribbon, the booth next door, customers' remarks, Pearl in Dot's ledger), the card's gauge and
##   foot line, the aisle's lore, the scenes' numbers read live
## - note: the econ sims never take regulars' requests or sell whole sets, so those rows stay 0 in the
##   season below: real players reach each tier a little sooner than these days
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
	nightly_word()
	seen_outside()
	card_and_words()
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
	# (step 11 round 2: DEST rose from 70 to 118: three pieces and a top name are no longer enough on
	# their own; it takes a big trade or an exhibition's points too: rw11 spreads the tiers out)
	check(MS.points() < MS.DEST, "three pieces and a top name: not yet Destination's points (%d < %d)" % [MS.points(), MS.DEST])
	eq(MS.refresh(), 1, "...and without an exhibition it isn't a Destination (%d points)" % MS.points())
	GameState.stats["sold_total"] = 60000
	GameState.customers["mabel"] = {"purchases": 4, "regular": true, "request": null, "requests_done": 3}
	check(MS.points() >= MS.DEST_ALT, "plus a big trade and requests (%d)" % MS.points())
	eq(MS.refresh(), 1, "step 11: however many points, Destination needs an exhibition (the old high-bar route is off)")
	check(str(MS.next_goal().needs[-1]).contains("the Window Walk, Sunday, day 49"), "and the card says when (the next of the town's days): %s" % str(MS.next_goal().needs[-1]))
	GameState.add_standing("exhibit", 12, "founders_1")
	check(MS.points() >= MS.DEST, "with the showing: Destination's points (%d)" % MS.points())
	eq(MS.refresh(), 2, "three pieces, a great name and Founders' Day: Destination")
	# two pieces and the best name in town is not Destination
	fresh(3)
	give("larkspur_sugar_bowl")
	give("larkspur_creamer")
	GameState.reputation = 100
	GameState.stats["best_rep"] = 100
	GameState.stats["sold_total"] = 90000
	GameState.stats["sets_sold"] = 5
	GameState.customers["mabel"] = {"purchases": 9, "regular": true, "request": null, "requests_done": 9}
	GameState.add_standing("exhibit", 30, "window_1")
	check(MS.points() >= MS.DEST, "plenty of points, and the Window Walk shown (%d)" % MS.points())
	eq(MS.refresh(), 1, "...but Destination needs %d Larkspur pieces in your hands" % MS.DEST_MIN_PIECES)
	eq(str(MS.next_goal().name), "Destination", "the next goal is named")
	check(str(MS.next_goal().needs).contains("Larkspur"), "and says what's missing: %s" % str(MS.next_goal().needs))
	# Landmark: the whole set, exhibited (step 11's hook)
	for id in ["larkspur_teapot", "larkspur_cake_stand", "larkspur_vase"]:
		give(id)
	eq(MS.pieces_held(), 5, "the whole set held")
	eq(MS.refresh(), 2, "the whole set (with the Window Walk) isn't a Landmark: a Destination")
	MS.add_standing("exhibit", 20, MS.FULL_SET_KEY)
	eq(MS.refresh(), 3, "the whole set exhibited, a big year: Landmark (%d)" % MS.points())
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
	# (step 11 round 2: the sales row has SALES_BIG steps on top; $50k reaches the first of them)
	eq(MS.trading_points(), 24 + 12 + MS.SALES_BIG_PTS + MS.REQ_CAP + MS.SET_CAP, "trading is capped (%d)" % MS.trading_points())
	GameState.stats["sold_total"] = 500000
	eq(MS.trading_points(), 24 + 12 + MS.SALES_BIG.size() * MS.SALES_BIG_PTS + MS.REQ_CAP + MS.SET_CAP, "...at every sales step (%d)" % MS.trading_points())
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
	# (step 11 round 2: DEST is 118: a top name and a big trade with three pieces, then a showing)
	GameState.reputation = 90
	GameState.stats["best_rep"] = 90
	GameState.stats["sold_total"] = 40000
	var p := MS.points()
	check(p >= MS.DEST - 30 and p < MS.DEST, "three pieces and a good name (%d)" % p)
	eq(MS.refresh(), 1, "no exhibition yet")
	GameState.add_standing("exhibit", 25, "window_1")
	eq(MS.points(), p + 25, "the exhibition counts")
	GameState.add_standing("exhibit", 25, "window_1")
	GameState.add_standing("exhibit", 8, "window_1")
	eq(MS.points(), p + 25, "the same exhibition twice counts once, at its best")
	check(MS.has_exhibit(), "recorded as an exhibition")
	eq(MS.refresh(), 2, "three pieces + an exhibition: Destination (%d points)" % MS.points())
	# the VN hook
	fresh(40)
	GameState._on_vn_hook("standing", ["exhibit", "15", "founders_2"])
	eq(MS.extra_points(), 15, "call standing exhibit 15 founders_2")
	check(MS.has_exhibit("founders_2"), "by key")

## Round 2: the standing moves where you can see it between tier-ups: each night's change is a toast.
func nightly_word() -> void:
	GameState.new_game()
	GameState.stats["run_id"] = RUN_ID
	GameState.day = 1
	give("larkspur_sugar_bowl")
	GameState.end_day()
	var ev := standing_event()
	check(not ev.is_empty(), "the first night: word of the sugar bowl")
	eq(int(ev.get("delta", 0)), MS.PIECE_HELD, "+%d" % MS.PIECE_HELD)
	var ln := str(ev.get("line", ""))
	check(ln.begins_with("The Nest's name grows: +18") and ln.contains("Larkspur sugar bowl") and ln.contains("to Talked about"), "the toast says what and how far: \"%s\"" % ln)
	GameState.pending_events.clear()
	GameState.end_day()
	eq(standing_event(), {}, "a night with nothing new: no toast")
	# trading moves it too, in small steps
	GameState.reputation = 26
	GameState.stats["best_rep"] = 26
	GameState.stats["sold_total"] = 800
	GameState.pending_events.clear()
	GameState.end_day()
	ev = standing_event()
	eq(int(ev.get("delta", 0)), 2 * MS.REP_PTS + MS.SALES_PTS, "a good name and first sales: +%d" % int(ev.get("delta", 0)))
	check(str(ev.line).contains("your good name") and str(ev.line).contains("sales over the counter"), "named: %s" % str(ev.line))
	# a piece let go: the name slips (the tier, once reached, stays)
	GameState.day = 6
	var cr := give("larkspur_creamer")
	GameState.pending_events.clear()
	GameState.end_day()
	eq(MS.tier(), 1, "two pieces: Talked about")
	GameState.pending_events.clear()
	BL.record_sale("mabel", cr, 400)
	GameState.end_day()
	ev = standing_event()
	eq(int(ev.get("delta", 0)), MS.PIECE_GONE - MS.PIECE_HELD, "a piece let go: %d" % (MS.PIECE_GONE - MS.PIECE_HELD))
	check(int(ev.get("delta", 0)) < 0 and str(ev.line).begins_with("The Nest's name slips") and str(ev.line).contains("left your hands"), "selling a piece: the name slips: \"%s\"" % str(ev.get("line", "")))
	check(str(ev.line).contains("Destination needs 3 Larkspur pieces"), "and what Destination asks")
	# a save from before the nightly word: no flood of old points on the first night
	MS.data().erase("last")
	GameState.pending_events.clear()
	GameState.end_day()
	eq(standing_event(), {}, "no baseline yet: tonight sets it, quietly")
	GameState.pending_events.clear()

func standing_event() -> Dictionary:
	for e in GameState.pending_events:
		if str(e.get("type", "")) == "standing_news":
			return e
	return {}

## Round 2: the standing outside the card: the mall pin, the booth next door, customers' lines, Pearl.
func seen_outside() -> void:
	fresh(18)
	eq(MS.pin_badge(), "", "Sleepy: no ribbon on the mall pin")
	eq(str(MS.next_door().name), "For lease", "Sleepy: booth 16 next door is for lease")
	var said := 0
	for k in 200:
		if MS.mall_remark("walkin_%d" % k, "", true, 30) != "":
			said += 1
	eq(said, 0, "Sleepy: nobody remarks on the mall")
	set_tier(1)
	eq(MS.pin_badge(), "TALKED ABOUT · 1 NEW DEALER", "the pin names the tier and the dealers")
	check(str(MS.next_door().name).contains("Tomczak") and str(MS.next_door().line).begins_with("Railroad"), "the Tomczaks next door: %s" % str(MS.next_door()))
	var w := 0
	var r := 0
	for k in 300:
		if MS.mall_remark("walkin_%d" % k, "", true, 30) != "":
			w += 1
		if MS.mall_remark("cust_%d" % k, "", false, 30) != "":
			r += 1
	check(w >= 70 and w <= 140, "about a third of walk-ins remark on the mall (%d of 300)" % w)
	check(r >= 20 and r <= 70 and r < w, "known faces less often (%d of 300)" % r)
	var ik := ""
	for k in 60:
		ik = MS.mall_remark("walkin_%d" % k, "sent over by Ike from Second Chances", true, 31)
		if ik != "":
			break
	check(ik.contains("Ike"), "Ike's walk-ins say so: %s" % ik)
	eq(MS.mall_remark("walkin_3", "", true, 30), MS.mall_remark("walkin_3", "", true, 30), "stable per customer and day")
	check(not MS.pearl_helps(), "Talked about: no Pearl yet")
	set_tier(2)
	eq(MS.pin_badge(), "DESTINATION · 3 NEW DEALERS", "Destination's ribbon")
	check(str(MS.next_door().line).contains("+2 more"), "the sign counts the rest of the aisle: %s" % str(MS.next_door().line))
	check(str(MS.next_door().tip).contains("Odalys Fuentes"), "tap: who's come")
	check(MS.pearl_helps(), "Destination: Pearl helps Dot")
	check(DM.toast_text({"sales": 2, "net": 100, "walked": 0, "asked": 0}).begins_with("Dot and Pearl sold 2"), "Dot's toast names Pearl")
	var DL = load("res://scenes/booth/dot_ledger.gd")
	check(DL.pearl_sale({"minute": 840}) and not DL.pearl_sale({"minute": 600}), "Pearl rang up the afternoon's sales in the ledger")
	var lg := {"sales": [{"id": "hollis_bluebird_teacup", "price": 40, "name": "Mabel", "cid": "mabel"}], "walked": 0, "visitors": 3, "net": 35, "from": 600, "to_day": 18}
	var any_pearl := false
	for k in 6:
		lg["from"] = 600 + k * 60
		if str(DM.dot_line(lg)[0]).contains("Pearl"):
			any_pearl = true
	check(any_pearl, "Dot mentions Pearl in her ledger line")
	set_tier(0)
	check(DM.toast_text({"sales": 2, "net": 100, "walked": 0, "asked": 0}).begins_with("Dot sold 2"), "Sleepy: Dot alone")

## Round 2: the card's words and gauge, the lore, the scenes' numbers.
func card_and_words() -> void:
	var SC = load("res://scenes/hub/standing_card.gd")
	fresh(30)
	give("larkspur_sugar_bowl")
	give("larkspur_creamer")
	GameState.reputation = 100
	GameState.stats["best_rep"] = 100
	GameState.stats["sold_total"] = 30000
	MS.refresh()
	eq(MS.tier(), 1, "Talked about with plenty of points")
	check(SC.gauge_frac(1) <= 0.5, "the gauge stops at half while a piece is missing (%.2f)" % SC.gauge_frac(1))
	give("larkspur_teapot")
	check(SC.gauge_frac(1) <= 0.5, "step 11: with the third piece it still waits at half for an exhibition (%.2f)" % SC.gauge_frac(1))
	GameState.add_standing("exhibit", 10, "founders_1")
	check(SC.gauge_frac(1) > 0.5, "after Founders' Day it fills on (%.2f)" % SC.gauge_frac(1))
	check(SC.foot_text(1).contains("Missing pieces"), "missing pieces named while missing")
	for id in ["larkspur_cake_stand", "larkspur_vase"]:
		give(id)
	# (step 11 round 2: Landmark takes a big year too: the Window Walk and the top sales steps)
	GameState.stats["sold_total"] = 90000
	GameState.add_standing("exhibit", 40, "window_1")
	MS.add_standing("exhibit", 20, MS.FULL_SET_KEY)
	MS.refresh()
	eq(MS.tier(), 3, "Landmark")
	check(not SC.foot_text(3).contains("Missing"), "Landmark with all five: no 'missing pieces' (%s)" % SC.foot_text(3))
	check(not str(MS.effect_lines(0)).contains("(soon)") and not str(MS.effect_lines(0)).to_lower().contains("exhibition"), "Sleepy's card has no developer-speak: %s" % str(MS.effect_lines(0)))
	# lore: the drawn floor is one aisle of the Nest's 42 booths (ch1: "Forty-two booths. Thirty-one tenants.")
	var MV = load("res://scenes/hub/mall_view.gd")
	var empties := 0
	for k in MV.LAYOUT:
		if str(k).begins_with("new:") or str(k) == "viv":
			empties += 1
	# (rw18 round 2: four of the dealers take stalls here, the fifth goes out front; booth nineteen is Vivian's)
	eq(empties, MS.AISLE_DEALERS + 1, "the aisle's empty stalls: the dealers' four and booth nineteen")
	eq(MS.DEALERS.size(), MS.AISLE_DEALERS + 1, "...and one dealer on the front aisle")
	eq(MV.LAYOUT.find("viv"), 6, "booth nineteen is the aisle's seventh stall (12, 13, 14-15, 16, 17, 18, 19)")
	check(42 - 31 >= empties, "no more empty stalls on the aisle than empty booths in the building")
	check(str(MS.effect_lines(0)).contains("Five empty stalls on the river-side aisle"), "Sleepy's line says which aisle")
	eq(MV.LAYOUT[MV.LAYOUT.find("you") + 1], "new:0", "the first new dealer takes booth 16, next to yours")
	var vn := FileAccess.get_file_as_string("res://data/story/rw10_standing.vn")
	var feat := FileAccess.get_file_as_string("res://scenes/hub/standing_feature.gd")
	for bad in ["thirteen percent", "Twelve percent", "twelve percent", "stall six", "Every stall's let"]:
		check(not vn.contains(bad), "the scenes don't hard-code '%s'" % bad)
	check(vn.contains("{dot_cut:2}") and vn.contains("{dot_cut:3}"), "Dot's cut is read at each tier")
	check(not feat.contains("more empty stalls than dealers"), "the Gazette's count fits the 42-booth mall")
	check(not feat.contains("loved it enough"), "Rosalind's line is said once (Dot, at Landmark), not in the paper too")
	var t3 := vn.substr(vn.find("label tier3"))
	check(t3.find("bg mall_interior") >= 0 and t3.find("bg mall_interior") < t3.find("Come outside") and t3.find("bg mall_exterior") > t3.find("Come outside"), "'Come outside' is said inside")
	fresh(30)
	eq(VN._interp("down to {dot_cut:2} percent"), "down to %d percent" % (int(round(DM.COMMISSION * 100)) - 2), "{dot_cut:2}")
	GameState.dot_minding["rate"] = 0.10
	eq(VN._interp("{dot_cut:3}"), "7", "a favour's lower rate reads through")
	GameState.dot_minding.erase("rate")
	var SS = load("res://scenes/hub/standing_scenes.gd")
	for t in [1, 2, 3]:
		check(str(SS.subtitle(t)).length() <= 34 and str(SS.subtitle(t)).begins_with(Palette.weekday(GameState.day)), "a short title-card subtitle, weekday first (the calendar page): %s" % SS.subtitle(t))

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
	check(str(MS.effect_lines(3)).to_lower().contains("heritage"), "the heritage listing at Landmark")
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
	# (step 11 round 2: and a big year's name and trade, for Landmark's points)
	GameState.reputation = 100
	GameState.stats["best_rep"] = 100
	GameState.stats["sold_total"] = 90000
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
	# a tier only rises overnight: a save carrying a fresh piece loads at its tier, the night raises it
	fresh(20)
	give("larkspur_sugar_bowl")
	MS.refresh()
	GameState.day = 21
	GameState.minute = 700
	give("larkspur_creamer")
	check(MS.tier_for() == 1 and MS.tier() == 0, "(mid-day: the points are there, the tier waits)")
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "loads mid-day")
	eq(MS.tier(), 0, "load doesn't raise the tier in the middle of a day")
	eq(MS.scene_due(), 0, "...so no scene springs on the next hub visit")
	GameState.end_day()
	eq(MS.tier(), 1, "the night does")
	eq(MS.scene_due(), 1, "and the morning tells it")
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
	# (a step-9 save never booked its Larkspur sales apart: rebuilt from the registry on load)
	(d.stats as Dictionary).erase("lk_sold_total")
	var fl := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	fl.store_string(JSON.stringify(d))
	fl.close()
	GameState.new_game()
	check(GameState.load_game(7), "an old save loads")
	eq(int(GameState.stats.get("lk_sold_total", -1)), 500, "its Larkspur sale ($500) is kept out of the sales steps")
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
		check(int(ex[0]) > 0 and int(ex[0]) <= 14, "expert: Talked about within two weeks (day %d)" % int(ex[0]))
		check(int(ex[0]) >= 5, "...but not in the first few days (day %d)" % int(ex[0]))
		check(int(av[0]) > 0 and int(av[0]) <= 21, "average: Talked about in weeks 2-3 (day %d)" % int(av[0]))
		check(int(ca[0]) > 0 and int(ca[0]) <= 42, "careless: Talked about by week 6, on trading and one piece let go (day %d)" % int(ca[0]))
		# (step 11: Destination and Landmark need an exhibition: Founders' Day and the whole set on show,
		# simulated with these timelines in tests/rw11_endings_test.gd; none here)
		check(int(ex[1]) < 0 and int(av[1]) < 0 and int(ca[1]) < 0, "no Destination without an exhibition")
		check(int(ex[2]) < 0 and int(av[2]) < 0, "Landmark waits for the exhibition (step 11)")
	# and after the season: the careless player completes the set in continue mode (rw9) and gets there
	fresh(132)
	GameState.reputation = 40
	GameState.stats["best_rep"] = 40
	GameState.stats["sold_total"] = 6000
	for id in LK.PIECES:
		give(id)
	GameState.add_standing("exhibit", 4, "founders_1")
	# (step 11 round 2: DEST is 118; the next year's Window Walk (day 133) with all five in the window is
	# what carries the careless player there: rw11 continue_mode runs it for real)
	GameState.add_standing("exhibit", 24, "window_2")
	check(MS.refresh() >= 2, "the careless player's late set still makes a Destination (%d points)" % MS.points())
