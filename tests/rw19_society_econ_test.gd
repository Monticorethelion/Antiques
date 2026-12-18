extends "res://tools/test_base.gd"
## Rework step 19: what the Historical Society does to the economy (split out of tests/rw19_society_test.gd
## for the harness's time). The econ sim's average player, 84 days, four seeds:
##   plain     the rw6 guardrails' average player (~$21-22k): the Society never opens for it, nothing moves
##   society   the same player, Society-engaged (tests/lib/econ_sim.gd society_on): Tue / Thu / Sat mornings at
##             the Society once Hazel has asked (from day 50), research / a file / a loan, the plaque and the
##             negatives once the bank's past $15k / $22k; the noon rush missed those days
## Holds: plain where rw6 has it; the Society player's cash + what they gave the Society within ~15% of plain
## (the hours cost something, the lift pays a little back), never a money machine; the sinks get used.
const Sim := preload("res://tests/lib/econ_sim.gd")
const HS := preload("res://autoload/society.gd")
const SEEDS := [7, 2024, 31337, 99]

func run() -> void:
	GameState.autosave_enabled = false
	var rows := {"plain": [], "society": []}
	for sd in SEEDS:
		var a = Sim.new()
		rows.plain.append(a.play("average", 84, sd))
		check(GameState.society.is_empty() or not HS.unlocked(), "plain seed %d: the Society never opened" % sd)
		var b = Sim.new()
		b.society_on = true
		rows.society.append(b.play("average", 84, sd))
		check(HS.unlocked(), "society seed %d: Hazel asked (day %d)" % [sd, int(HS.data().get("open", 0))])
	var pm := _mean(rows.plain, "money")
	var pw := _mean(rows.plain, "worth")
	var sm := _mean(rows.society, "money")
	var sw := _mean(rows.society, "worth")
	var sunk := _mean(rows.society, "hs_sunk")
	print("rw19 economy, the average player over 84 days (mean of %d seeds):" % SEEDS.size())
	print("  plain    money $%.0f  worth $%.0f  hours %.0f" % [pm, pw, _mean(rows.plain, "hours")])
	print("  society  money $%.0f  worth $%.0f  hours %.0f  (+ $%.0f given to the Society)" % [sm, sw, _mean(rows.society, "hours"), sunk])
	for o in rows.society:
		var sc: Dictionary = o.soc
		print("    seed: visits %d, researched %d (copies %d, lift $%d), lent %d, files %d, leads %d, sponsored $%d, %.1f h at the Society, rep %d" % [
			int(sc.visits), int(sc.docs), int(sc.copies), int(sc.lift), int(sc.lent), int(sc.files), int(sc.leads), int(sc.sunk), float(sc.hours), int(o.rep)])
	for p in rows:
		for o in rows[p]:
			check(not bool(o.over), "%s: no game over" % p)
	check(pw >= 18000.0 and pw <= 26000.0, "the plain average player lands where rw6 has it ($%.0f)" % pw)
	var tot := sw + sunk
	check(tot >= pw * 0.85, "the Society player: worth + what they gave within 15%% of plain (%.0f vs %.0f, %+.1f%%)" % [tot, pw, (tot / pw - 1.0) * 100.0])
	check(tot <= pw * 1.06, "...and no money machine (%+.1f%%)" % ((tot / pw - 1.0) * 100.0))
	check(sunk > 0.0, "the plaque / the negatives get paid for in an average season ($%.0f)" % sunk)
	GameState.autosave_enabled = true

func _mean(rs: Array, k: String) -> float:
	var t := 0.0
	for o in rs:
		t += float(o.get(k, 0))
	return t / float(maxi(1, rs.size()))
