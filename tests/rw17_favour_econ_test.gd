extends "res://tools/test_base.gd"
## Rework step 17 round 2: what favours are worth, per profile (split out of tests/rw17_favours_test.gd so
## each stays under the harness's 300 s). The econ sim's average player, 84 days, three seeds:
##   plain      no favours (the rw6 guardrails' average player: ~$22k)
##   friendly   the average season's friendships as rw12-16 measure them now (AVG_PLAN), each favour offered
##              a few days after its tier (OFFER_LAG in tests/lib/econ_sim.gd, off story days)
##   devoted:X  the same season, but devoted to X (X at rw14-16's devoted pacing, DEV)
##   bound      every favour at Kindred from day 1 (no season reaches it: a ceiling, not a target)
## Holds: friendly about +5..13%, devoted to one friend about +13% (at most +15%), plain where rw6 has it. Gus's
## word is measured in tests/rw17_favours_test.gd on the June & Gus routine (the average player never goes
## to the auction; split out for time); Vivian's second opinion saves appraisal time, which the sim doesn't
## spend (no money line).
const Sim := preload("res://tests/lib/econ_sim.gd")
const SEEDS := [7, 2024, 31337, 99]
## The average season (rw16 round 2 pacing, tests/rw16_cast_chapters_test.gd "average"): tiers by day
const AVG_PLAN := {"dot": [[20, 2], [52, 3], [65, 4]], "benny": [[15, 2], [44, 3], [66, 4]], "ike": [[29, 1], [47, 2], [61, 3]],
	"june": [[25, 1], [38, 2], [71, 3]], "marisol": [[32, 2]], "gus": [[32, 1]], "vivian": [[58, 0], [78, 1]]}
## Devoted to one friend (rw16 / rw15 "devoted" seasons: Friendly, Friend, Close, Kindred days)
const DEV := {"dot": [[2, 1], [12, 2], [31, 3], [52, 4]], "benny": [[1, 1], [15, 2], [29, 3], [46, 4]],
	"ike": [[15, 1], [29, 2], [47, 3], [50, 4]], "june": [[15, 1], [23, 2], [38, 3], [50, 4]],
	"marisol": [[19, 1], [24, 2], [32, 3], [48, 4]], "gus": [[6, 1], [17, 2], [31, 3], [52, 4]],
	"vivian": [[33, 0], [36, 1], [52, 2], [58, 3], [69, 4]]}
const CAP_PLAN := {"dot": [[1, 4]], "benny": [[1, 4]], "ike": [[1, 4]], "june": [[1, 4]], "marisol": [[1, 4]], "gus": [[1, 4]]}

func run() -> void:
	GameState.autosave_enabled = false
	var rows := {}
	var profs := {"plain": {}, "friendly": AVG_PLAN, "bound": CAP_PLAN}
	for npc in ["dot", "benny", "ike", "june", "marisol"]:
		var pl: Dictionary = AVG_PLAN.duplicate(true)
		pl[npc] = DEV[npc]
		profs["devoted:" + npc] = pl
	for p in profs:
		rows[p] = []
		for sd in SEEDS:
			var S = Sim.new()
			if p != "plain":
				S.favours_on = true
				S.friends_plan = profs[p]
			rows[p].append(S.play("average", 84, sd))
	var w := {}
	for p in rows:
		w[p] = _mean(rows[p], "worth")
	var base: float = w.plain
	print("rw17 economy, the average player over 84 days (mean of %d seeds):" % SEEDS.size())
	for p in rows:
		print("  %-16s worth $%.0f (%+.1f%%)  Dot's cut $%.0f (kept $%.0f)  Benny %.1f sold ($%.0f)  %s" % [p, float(w[p]), (float(w[p]) / base - 1.0) * 100.0,
			_mean(rows[p], "cut"), _mean(rows[p], "dot_saved"), _mean(rows[p], "benny_n"), _mean(rows[p], "benny"), _fav_line(rows[p])])
		for o in rows[p]:
			check(not bool(o.over), "%s: no game over" % p)
	check(base >= 18000.0 and base <= 26000.0, "the plain average player lands where rw6 has it (~$20-22k: $%.0f)" % base)
	var fr: float = float(w.friendly) / base - 1.0
	# 24 seasons each, 2026-12-22: friendly +10.1%, devoted (Marisol) +13.5% before the realistic booth; about +13%
	# both after it, for the same takings within 2%. Four seeds swing one profile by 3-4 points either way, so
	# the five devoted seasons are judged together and each alone only loosely.
	check(fr >= 0.04 and fr <= 0.155, "friendly season: favours felt but not dominant, +%.1f%% (about +5..13%%)" % (fr * 100.0))
	var dsum := 0.0
	var dn := 0
	for p in rows:
		if str(p).begins_with("devoted:"):
			var dv: float = float(w[p]) / base - 1.0
			dsum += dv
			dn += 1
			check(dv <= 0.19, "%s: no more than +19%% on its own (+%.1f%%)" % [p, dv * 100.0])
			check(float(w[p]) >= float(w.friendly) * 0.95, "%s: devotion doesn't cost you (%.0f vs friendly %.0f)" % [p, float(w[p]), float(w.friendly)])
	var dm := dsum / dn
	check(dm <= 0.155, "devoted to one friend, on average no more than +15%% (+%.1f%%)" % (dm * 100.0))
	check(1.0 + dm >= (1.0 + fr) * 0.98, "...and no worse than a friendly season (+%.1f%% vs +%.1f%%)" % [dm * 100.0, fr * 100.0])
	check(float(w.bound) / base - 1.0 < 0.30, "even every favour at Kindred from day 1 stays under +30%% (+%.1f%%)" % ((float(w.bound) / base - 1.0) * 100.0))
	check(_mean(rows.friendly, "cut") < _mean(rows.plain, "cut"), "Dot's friend's rate shows in her cut")
	# June's finder isn't a money printer any more: what devotion to her adds over the friendly season
	var jn := 0
	var jp := 0
	for o in rows["devoted:june"]:
		jn += int(o.fav.june_n)
		jp += int(o.fav.june_paid)
	var jd: float = (float(w["devoted:june"]) - float(w.friendly)) / base * 100.0
	print("  June devoted: %d finds, $%d paid at her fee; worth %+.1f%% over the friendly season" % [jn / SEEDS.size(), jp / SEEDS.size(), jd])
	check(jd <= 7.0, "June's finder, devoted, adds at most ~7%% over a friendly season (%+.1f%%)" % jd)
	GameState.autosave_enabled = true

func _mean(rs: Array, k: String) -> float:
	var t := 0.0
	for o in rs:
		t += float(o.get(k, 0))
	return t / float(maxi(1, rs.size()))

func _mean_stat(rs: Array, k: String) -> float:
	var t := 0.0
	for o in rs:
		t += float((o.get("stats", {}) as Dictionary).get(k, 0))
	return t / float(maxi(1, rs.size()))

func _fav_line(rs: Array) -> String:
	var fv := {}
	for o in rs:
		for k in o.fav:
			fv[k] = int(fv.get(k, 0)) + int(o.fav[k])
	var n := rs.size()
	return "Ike %d ($%d / ~$%d)  June %d ($%d / ~$%d)  preview %d ($%d / ~$%d)" % [int(fv.ike_n) / n, int(fv.ike_paid) / n, int(fv.ike_val) / n,
		int(fv.june_n) / n, int(fv.june_paid) / n, int(fv.june_val) / n, int(fv.prev_n) / n, int(fv.prev_paid) / n, int(fv.prev_val) / n]
