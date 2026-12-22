extends "res://tools/test_base.gd"
## Rework step 22: the economy bands with everything on, the season and the free-play year (the econ sim).
##   plain     the average player as rw6 defined it (no late game, no favours): the band the whole rework keeps,
##             about $21-22k of book worth at week 12
##   engaged   the same player with every system an average player meets: the favours at an average friendship
##             pacing, the Historical Society, Hartwell's, the riverbank and the masterworks, Founders' Day and the
##             town's festivals. The Society's sinks (membership, plaque, negatives: rw19) are standing bought with
##             money, so it is measured as fair worth + what the Society was given (rw19's "worth + what they gave"):
##             a few percent ahead of plain (the favours' +5-10% of rw17), never far above
##   devoted   engaged, devoted to the three friends whose favours pay most (Dot, Benny, June at rw14-16's devoted
##             pacing): the ceiling an attentive player reaches; never dominant
##   continue  engaged, choosing Continue and paying for Dot's list, to day 168 (the free-play year's end): the bank
##             stays in the $15-60k band the late game's sinks are priced for, the year's trade stays the same order
##             as the season's (rent flat, nothing runs away), and the standing reaches Landmark only with the set
## The 84-day runs are fair-worth (held stock at 60% of street: econ_sim fair_worth).

const Sim := preload("res://tests/lib/econ_sim.gd")
const MS := preload("res://autoload/mall_standing.gd")
const SEEDS := [7, 2024, 31337, 99, 4242, 1999]
const LONG_SEEDS := [7, 2024, 99]
const AVG_PLAN := {"dot": [[20, 2], [52, 3], [65, 4]], "benny": [[15, 2], [44, 3], [66, 4]], "ike": [[29, 1], [47, 2], [61, 3]],
	"june": [[25, 1], [38, 2], [71, 3]], "marisol": [[32, 2]], "gus": [[32, 1]], "vivian": [[58, 0], [78, 1]]}
const DEV := {"dot": [[2, 1], [12, 2], [31, 3], [52, 4]], "benny": [[1, 1], [15, 2], [29, 3], [46, 4]],
	"june": [[15, 1], [23, 2], [38, 3], [50, 4]]}

func run() -> void:
	GameState.autosave_enabled = false
	var rows := {"plain": [], "engaged": [], "devoted": [], "continue": []}
	for sd in SEEDS:
		rows.plain.append(_play(sd, "plain", 84))
		rows.engaged.append(_play(sd, "engaged", 84))
		if LONG_SEEDS.has(sd):
			rows.devoted.append(_play(sd, "devoted", 84))
			print("  seed %d: engaged fair $%d + given $%d / devoted fair $%d + given $%d" % [sd, int(rows.engaged[-1].fair), int(rows.engaged[-1].hs_sunk) + int(rows.engaged[-1].fest_given), int(rows.devoted[-1].fair), int(rows.devoted[-1].hs_sunk) + int(rows.devoted[-1].fest_given)])
			rows.continue.append(_play(sd, "continue", 168))
	var pw := _mean(rows.plain, "worth")
	var pf := _mean(rows.plain, "fair")
	# (what's given away for the town's goodwill counts like the Society's gifts: the Harvest Social's raffle prize)
	var ef := _mean(rows.engaged, "fair") + _mean(rows.engaged, "hs_sunk") + _mean(rows.engaged, "fest_given")
	var df := _mean(rows.devoted, "fair") + _mean(rows.devoted, "hs_sunk") + _mean(rows.devoted, "fest_given")
	var pf_l := 0.0
	var ef_l := 0.0
	for sd in LONG_SEEDS:
		pf_l += float(rows.plain[SEEDS.find(sd)].fair)
		ef_l += float(rows.engaged[SEEDS.find(sd)].fair) + float(rows.engaged[SEEDS.find(sd)].hs_sunk) + float(rows.engaged[SEEDS.find(sd)].fest_given)
	pf_l /= LONG_SEEDS.size()
	ef_l /= LONG_SEEDS.size()
	print("rw22 economy, 84 days (mean of %d seeds):" % SEEDS.size())
	print("  plain     worth $%.0f  fair $%.0f  money $%.0f" % [pw, pf, _mean(rows.plain, "money")])
	print("  engaged   worth $%.0f  fair $%.0f + $%.0f given to the Society and the raffle = $%.0f (%+.1f%% vs plain)  standing %.0f" % [_mean(rows.engaged, "worth"), _mean(rows.engaged, "fair"), _mean(rows.engaged, "hs_sunk") + _mean(rows.engaged, "fest_given"), ef, (ef / pf - 1.0) * 100.0, _mean(rows.engaged, "pts")])
	print("  devoted   fair + given $%.0f (%+.1f%% vs plain on its %d seeds, engaged on them %+.1f%%)" % [df, (df / pf_l - 1.0) * 100.0, LONG_SEEDS.size(), (ef_l / pf_l - 1.0) * 100.0])
	for o in rows.continue:
		print("  continue  seed %d: day 84 money $%d, day 168 money $%d, worth $%d; year 1 trade $%d, year 2 trade $%d; projects %d ($%d); standing %d (%s) %s" % [
			int(o.seed), int(o.m84), int(o.money), int(o.worth), int(o.sold1), int(o.sold2), int(o.fest.proj), int(o.fest.proj_spent), int(o.pts), str(o.tier), str(o.fest)])
	for p in rows:
		for o in rows[p]:
			check(not bool(o.over), "%s seed %d: no game over" % [p, int(o.seed)])
	check(pw >= 20500 and pw <= 23000, "the plain average player lands about $21-22k at week 12 ($%.0f)" % pw)
	# (12 other seeds, 2026-12-22: +8.3% before the realistic booth, +12.5% with it; in dollars 24.5k and 25.0k)
	check(ef >= pf * 0.97 and ef <= pf * 1.14, "the engaged player, fair worth + what the Society was given, within a few percent of plain (%+.1f%%)" % ((ef / pf - 1.0) * 100.0))
	check(df <= pf_l * 1.18, "the devoted player never dominant: at most +18%% (%+.1f%%)" % ((df / pf_l - 1.0) * 100.0))
	# (Monti 2026-12-19: devotion pays a little: friends send buyers, FR.send_factor / buyer_night. On three seeds
	# the sim's noise is several percent either way, so this only guards against a real loss; the paired
	# 16-seed measure of what friends' word adds is tests/devotion_pays_test.gd.)
	check(df >= ef_l * 0.98, "...and devotion never costs: within 2%% of engaged (%+.1f%% vs engaged %+.1f%%)" % [(df / pf_l - 1.0) * 100.0, (ef_l / pf_l - 1.0) * 100.0])
	for o in rows.continue:
		check(int(o.money) >= 15000 and int(o.money) <= 60000, "seed %d: the free-play year's bank sits in the $15-60k band ($%d)" % [int(o.seed), int(o.money)])
		check(float(o.sold2) <= float(o.sold1) * 1.6, "seed %d: the year's trade stays the same order as the season's ($%d vs $%d)" % [int(o.seed), int(o.sold2), int(o.sold1)])
		check(float(o.sold2) >= float(o.sold1) * 0.7, "seed %d: ...and doesn't wither ($%d vs $%d)" % [int(o.seed), int(o.sold2), int(o.sold1)])
		check(int(o.fest.proj) >= 2, "seed %d: Dot's list gets used (%d)" % [int(o.seed), int(o.fest.proj)])
		check(int(o.tier) < 3, "seed %d: no Landmark without the Larkspur set (tier %d)" % [int(o.seed), int(o.tier)])
	GameState.autosave_enabled = true

var _sold84 := 0
var _m84 := 0

func _play(sd: int, prof: String, days: int) -> Dictionary:
	var s = Sim.new()
	if prof != "plain":
		s.fd_on = true
		s.society_on = true
		s.hartwells_on = true
		s.dig_on = true
		s.favours_on = true
		s.fest_on = true
		var plan: Dictionary = AVG_PLAN.duplicate(true)
		if prof == "devoted":
			for k in DEV:
				plan[k] = DEV[k]
		s.friends_plan = plan
	if prof == "continue":
		s.continue_on = true
		s.proj_on = true
		s.day_hook = func(d: int):
			if d == 84:
				_sold84 = int(GameState.stats.get("sold_total", 0))
				_m84 = GameState.money
	var r: Dictionary = s.play("average", days, sd)
	r["seed"] = sd
	r["fest_given"] = int(r.fest.given)
	r["pts"] = MS.points()
	r["tier"] = MS.tier()
	if prof == "continue":
		r["m84"] = _m84
		r["sold1"] = _sold84
		r["sold2"] = int(GameState.stats.get("sold_total", 0)) - _sold84
	return r

func _mean(rs: Array, k: String) -> float:
	var t := 0.0
	for o in rs:
		t += float(o.get(k, 0))
	return t / float(maxi(1, rs.size()))
