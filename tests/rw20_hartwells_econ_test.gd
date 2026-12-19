extends "res://tools/test_base.gd"
## Rework step 20: what Hartwell's does to the economy (split out of tests/rw20_hartwells_test.gd for the
## harness's time). The econ sim's average player, 84 days, four seeds:
##   plain      the rw6 guardrails' average player (~$21-22k): Hartwell's never opens for it, nothing moves
##   hartwells  the same player, Hartwell's-engaged (tests/lib/econ_sim.gd hartwells_on): from the morning the
##              catalogue comes (day 59+), every sale day (67, 81) it can use: the city instead of the morning
##              and the lunch rush; views and bids on bargains, consigns its best pieces after the sale.
## Targets (the critics' "a trade-off, not a tax"; "not dominant"): an engaged Hartwell's player modestly ahead of
## plain (about +2-6%), never dominant; the dealer the same band; the trips get used; star lots get bought.
## r2: every row holds Founders' Day (econ_sim fd_on, both sides of each comparison): a star lot in the showcase
## draws a visitor's offer like any piece; weekly sales (67, 74, 81); star lots pay at home (the draw, the calls).
const Sim := preload("res://tests/lib/econ_sim.gd")
const HW := preload("res://autoload/hartwells.gd")
## Twelve seeds for the average player (one season's dice swing a few hundred dollars either way), six for the
## dealer.
const SEEDS := [7, 2024, 31337, 99, 4242, 1999, 11, 23, 555, 808, 1234, 4711]
const DEALER_SEEDS := [7, 2024, 31337, 99, 4242, 1999]

func run() -> void:
	GameState.autosave_enabled = false
	var rows := {"plain": [], "hartwells": [], "dealer": [], "dealer_hw": []}
	for sd in SEEDS:
		if DEALER_SEEDS.has(sd):
			var c = Sim.new()
			c.fd_on = true
			rows.dealer.append(c.play("mixed_june_gus", 84, sd))
			var e = Sim.new()
			e.fd_on = true
			e.hartwells_on = true
			rows.dealer_hw.append(e.play("mixed_june_gus", 84, sd))
		var a = Sim.new()
		a.fd_on = true
		rows.plain.append(a.play("average", 84, sd))
		check(not HW.unlocked(), "plain seed %d: Hartwell's never opened" % sd)
		var b = Sim.new()
		b.fd_on = true
		b.hartwells_on = true
		rows.hartwells.append(b.play("average", 84, sd))
		check(HW.unlocked(), "hartwells seed %d: the catalogue came (day %d)" % [sd, int(HW.data().get("open", 0))])
		check(int(HW.data().get("open", 0)) >= HW.FIRST_DAY, "...not before day %d" % HW.FIRST_DAY)
	var pw := _mean(rows.plain, "worth")
	var hw := _mean(rows.hartwells, "worth")
	print("rw20 economy, the average player over 84 days (mean of %d seeds):" % SEEDS.size())
	print("  plain      money $%.0f  worth $%.0f  hours %.0f" % [_mean(rows.plain, "money"), pw, _mean(rows.plain, "hours")])
	print("  hartwells  money $%.0f  worth $%.0f  (%+.1f%% vs plain)" % [_mean(rows.hartwells, "money"), hw, (hw / pw - 1.0) * 100.0])
	var dw := _mean(rows.dealer, "worth")
	var dh := _mean(rows.dealer_hw, "worth")
	print("  dealer     (June's and Gus's, no thrift) worth $%.0f" % dw)
	print("  dealer+HW  worth $%.0f  (%+.1f%% vs the same routine without)" % [dh, (dh / dw - 1.0) * 100.0])
	var visits := 0
	for o in rows.hartwells + rows.dealer_hw:
		var h: Dictionary = o.hw
		visits += int(h.visits)
		print("    seed: visits %d, viewed %d, bought %d ($%d all in, worth $%d), consigned %d (cost $%d, caught %d), sold %d (net $%d), fees $%d, %.1f h out; stars %d ($%d), calls %d (taken net $%d, kept %d)" % [
			int(h.visits), int(h.lots_viewed), int(h.bought), int(h.spent), int(h.worth_in), int(h.cons), int(h.cost), int(h.caught), int(h.sold), int(h.net), int(h.fees), float(h.hours),
			int(h.stars), int(h.star_spent), int(h.calls), int(h.calls_net), int(h.calls_kept)])
	for p in rows:
		for o in rows[p]:
			check(not bool(o.over), "%s: no game over" % p)
	check(pw >= 18000.0 and pw <= 26000.0, "the plain average player lands where rw6 has it ($%.0f)" % pw)
	check(visits >= SEEDS.size(), "the Hartwell's player goes (%d trips over %d seeds)" % [visits, SEEDS.size()])
	var stars := 0
	var calls := 0
	for o in rows.hartwells:
		stars += int(o.hw.stars)
		calls += int(o.hw.calls)
	print("  the average player's star lots: %d bought over %d seeds, %d collectors' calls" % [stars, SEEDS.size(), calls])
	check(stars >= SEEDS.size() / 2, "the engaged player buys star lots (%d)" % stars)
	check(hw >= pw * 1.015, "the trade-off pays an engaged player modestly (%+.1f%%, target about +2-6%%)" % ((hw / pw - 1.0) * 100.0))
	check(hw <= pw * 1.06, "...and never dominant (%+.1f%%)" % ((hw / pw - 1.0) * 100.0))
	check(dh >= dw * 0.98 and dh <= dw * 1.06, "the dealer's routine with Hartwell's: modest, not dominant (%+.1f%%)" % ((dh / dw - 1.0) * 100.0))
	GameState.autosave_enabled = true

func _mean(rs: Array, k: String) -> float:
	var t := 0.0
	for o in rs:
		t += float(o.get(k, 0))
	return t / float(maxi(1, rs.size()))
