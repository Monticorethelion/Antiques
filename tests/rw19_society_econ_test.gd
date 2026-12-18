extends "res://tools/test_base.gd"
## Rework step 19: what the Historical Society does to the economy (split out of tests/rw19_society_test.gd
## for the harness's time). The econ sim's average player, 84 days, four seeds:
##   plain     the rw6 guardrails' average player (~$21-22k): the Society never opens for it, nothing moves
##   hours     the same player, Society-engaged (tests/lib/econ_sim.gd society_on) WITHOUT the sinks: Tue / Thu
##             / Sat mornings at the Society once Hazel has asked (from day 50), research / a file / a loan;
##             the noon rush missed those days. The hours' trade-off alone.
##   society   the same, with the sinks: a year's membership past $6k, the plaque past $15k, the negatives
##             past $18k.
## Round 2 targets (the critic's "a trade-off, not a tax"): the hours' player roughly break-even to slightly
## ahead of plain (the papers sell, the case brings people down the hill), never dominant; the full Society
## player's worth + what they gave within the same band (the sinks are standing and story bought with money);
## the sinks get used; copies are caught at the desk, not shown.
const Sim := preload("res://tests/lib/econ_sim.gd")
const HS := preload("res://autoload/society.gd")
const SEEDS := [7, 2024, 31337, 99]

func run() -> void:
	GameState.autosave_enabled = false
	var rows := {"plain": [], "hours": [], "society": []}
	for sd in SEEDS:
		var a = Sim.new()
		rows.plain.append(a.play("average", 84, sd))
		check(GameState.society.is_empty() or not HS.unlocked(), "plain seed %d: the Society never opened" % sd)
		var h = Sim.new()
		h.society_on = true
		h.society_sinks = false
		rows.hours.append(h.play("average", 84, sd))
		var b = Sim.new()
		b.society_on = true
		rows.society.append(b.play("average", 84, sd))
		check(HS.unlocked(), "society seed %d: Hazel asked (day %d)" % [sd, int(HS.data().get("open", 0))])
		check(int(HS.data().get("rep", 0)) <= HS.REP_MAX, "society seed %d: the Society's reputation stays within %d (%d)" % [sd, HS.REP_MAX, int(HS.data().get("rep", 0))])
	var pw := _mean(rows.plain, "worth")
	var hw := _mean(rows.hours, "worth")
	var sw := _mean(rows.society, "worth")
	var sunk := _mean(rows.society, "hs_sunk")
	print("rw19 economy, the average player over 84 days (mean of %d seeds):" % SEEDS.size())
	print("  plain    money $%.0f  worth $%.0f  hours %.0f" % [_mean(rows.plain, "money"), pw, _mean(rows.plain, "hours")])
	print("  hours    money $%.0f  worth $%.0f  (%+.1f%% vs plain; no sinks)" % [_mean(rows.hours, "money"), hw, (hw / pw - 1.0) * 100.0])
	print("  society  money $%.0f  worth $%.0f  (%+.1f%% vs plain as it stands)  + $%.0f given = $%.0f (%+.1f%%)" % [
		_mean(rows.society, "money"), sw, (sw / pw - 1.0) * 100.0, sunk, sw + sunk, ((sw + sunk) / pw - 1.0) * 100.0])
	for p in ["hours", "society"]:
		for o in rows[p]:
			var sc: Dictionary = o.soc
			print("    %s seed: visits %d, researched %d (copies %d, lift $%d), lent %d (caught %d), files %d, leads %d, member %d, sunk $%d, %.1f h at the Society, rep %d" % [
				p, int(sc.visits), int(sc.docs), int(sc.copies), int(sc.lift), int(sc.lent), int(sc.caught), int(sc.files), int(sc.leads), int(sc.member), int(sc.sunk), float(sc.hours), int(o.rep)])
	for p in rows:
		for o in rows[p]:
			check(not bool(o.over), "%s: no game over" % p)
	check(pw >= 18000.0 and pw <= 26000.0, "the plain average player lands where rw6 has it ($%.0f)" % pw)
	check(hw >= pw * 0.98, "the hours' trade-off: roughly break-even or a little ahead of plain (%+.1f%%)" % ((hw / pw - 1.0) * 100.0))
	check(hw <= pw * 1.06, "...and never dominant (%+.1f%%)" % ((hw / pw - 1.0) * 100.0))
	var tot := sw + sunk
	check(tot >= pw * 0.98 and tot <= pw * 1.06, "the full Society player: worth + what they gave in the same band (%+.1f%%)" % ((tot / pw - 1.0) * 100.0))
	# (the plaque, the negatives and a year's membership, $5,800, are a quarter of an average season's bank:
	# standing and story bought with money, the player's choice; the hours' row above is the trade-off)
	check(sw >= pw * 0.70, "...and what the sinks cost stays a choice, not a ruin (%+.1f%% as it stands)" % ((sw / pw - 1.0) * 100.0))
	check(sunk >= float(HS.PLAQUE_COST), "the plaque gets paid for in an average season ($%.0f)" % sunk)
	var negs := 0
	for o in rows.society:
		if int(o.hs_sunk) >= HS.PLAQUE_COST + HS.NEG_COST:
			negs += 1
	check(negs >= 2, "the glass negatives are within an average season's reach (%d of %d seeds)" % [negs, SEEDS.size()])
	GameState.autosave_enabled = true

func _mean(rs: Array, k: String) -> float:
	var t := 0.0
	for o in rs:
		t += float(o.get(k, 0))
	return t / float(maxi(1, rs.size()))
