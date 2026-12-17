extends "res://tools/test_base.gd"
## Rework step 6: loop guardrails. Hours are the scarce resource and no single repetitive routine runs
## away with the game. Several distinct routines over four weeks from a new game, each averaged over
## eight seeds (each seed has its own dice and its own run of weekly trends), with the shared simulator
## (tests/lib/econ_sim.gd: the real venues, booth customers, Dot, rent; no perfect information outside
## the expert eye's read of value), played twice: with the expert's eye (true value) and with the guide
## eye (the notebook guide +-30%, half the reproductions spotted: a good human).
##   old_loop:       the pre-rework habit: the thrift every morning, then back-to-back shifts until closing
##   june_only:      Albright's every morning, the lunch and after-work rushes, Dot minds the rest
##   swap_only:      Swapline only: the morning look, the rushes, the evening batch
##   dot_only:       never behind the counter: two buying trips a day, Dot minds the booth all day
##   mixed:          the planner (integration_weeks' expert): rack days, rush shifts, the afternoon
##                   wherever's fresh, the evening batch, Dot, resting stale stock, Monday re-tags
##   mixed_racks:    another plan: the thrift on rack days only (Tue, Fri), Marisol's estate sales at the
##                   weekend, the phone other mornings; the rushes; Dot; resting and re-tags
##   mixed_june_gus: and another: June (Mon, Thu) and Gus's auctions (Wed, Sat), the phone other mornings,
##                   the rushes, the evening batch; Dot; resting and re-tags
##   trip:           rw2's one evening shift with the lunch hours on a second buying trip, Dot on vs off
## Measures: book worth gained (cash + stock at cost, over the $400 start) and that per active hour
## (hours actually spent sourcing, selling and in the workshop: the player's real effort).
## Checks, for each eye:
##   - the old loop is clearly worse per hour of effort than the planner (and in total)
##   - no single-venue routine beats the planner by more than a small margin
##   - leaving it all to Dot earns real money but clearly less than the planner
##   - there's more than one good way to play: the two best routines per active hour are within 25%
##   - hours are scarce: the planner's booth still has stock on show after the last shift, and Dot
##     sells a real share of it
## and (expert eye) rw2's Dot benefit holds on every seed, within measured bounds.
const Sim := preload("res://tests/lib/econ_sim.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const SEEDS := [7, 2024, 31337, 11, 404, 8675, 99, 5150]
const DAYS := 28
const ROUTINES := ["old_loop", "june_only", "swap_only", "dot_only", "mixed", "mixed_racks", "mixed_june_gus"]
const EYES := ["expert", "average"]

func avg(rows: Array, k: String) -> float:
	var t := 0.0
	for r in rows:
		t += float(r[k])
	return t / maxf(1.0, float(rows.size()))

func run() -> void:
	BL.register_cast()
	for eye in EYES:
		guardrails(eye)
	dot_benefit()

func guardrails(eye: String) -> void:
	var res := {}
	for r in ROUTINES:
		var rows: Array = []
		for sd in SEEDS:
			var S = Sim.new()
			S.eye_override = eye
			var o: Dictionary = S.play(r, DAYS, sd)
			o["gain"] = int(o.worth) - 400
			o["ph"] = Sim.per_hour(o)
			rows.append(o)
		res[r] = {"gain": avg(rows, "gain"), "hours": avg(rows, "hours"), "ph": avg(rows, "ph"), "eod": avg(rows, "eod"),
			"shift": avg(rows, "shift"), "dot": avg(rows, "dot"), "sold": avg(rows, "sold"), "dot_n": avg(rows, "dot_n"),
			"bought": avg(rows, "bought"), "over": avg(rows, "over"), "money": avg(rows, "money")}
	var who := "the expert's eye (true value)" if eye == "expert" else "the guide eye (notebook guide +-30%, half the fakes spotted)"
	print("four weeks with %s, average of %d seeds:" % [who, SEEDS.size()])
	print("  routine          worth gained  active h  $/hour  on show after last shift  shifts sold ($)   Dot sold ($)   bought  closed")
	for r in ROUTINES:
		var x: Dictionary = res[r]
		print("  %-15s  %10.0f  %8.0f  %6.1f  %10.1f                %5.0f ($%5.0f)  %4.0f ($%5.0f)  %5.0f   %.2f" % [r, x.gain, x.hours, x.ph, x.eod,
			x.sold, x.shift, x.dot_n, x.dot, x.bought, x.over])
	var m: Dictionary = res.mixed
	var tag := "[%s eye] " % eye
	# (a) the old loop: thrift every morning, shifts all day
	var a: Dictionary = res.old_loop
	check(float(m.ph) >= float(a.ph) * 2.0, tag + "the old loop (thrift every morning, shifts all day) earns under half as much per hour of effort as the planner ($%.1f vs $%.1f)" % [a.ph, m.ph])
	check(float(m.gain) > float(a.gain) * 1.5, tag + "...and clearly less in total ($%.0f vs $%.0f)" % [a.gain, m.gain])
	# (b), (c) single-venue routines
	for r in ["june_only", "swap_only"]:
		var x: Dictionary = res[r]
		check(float(x.gain) <= float(m.gain) * 1.05, tag + "%s doesn't beat the planner by more than a small margin ($%.0f vs $%.0f)" % [r, x.gain, m.gain])
		check(float(x.ph) <= float(m.ph) * 1.25, tag + "...nor per hour of effort by much ($%.1f vs $%.1f)" % [x.ph, m.ph])
	# (d) Dot only
	var d: Dictionary = res.dot_only
	check(float(d.over) == 0.0 and float(d.dot) >= 1500.0, tag + "leaving it all to Dot earns real money (she sold $%.0f; closed on %.0f%% of seeds)" % [d.dot, float(d.over) * 100.0])
	check(float(d.gain) <= float(m.gain) * 0.6, tag + "...but clearly less than the planner ($%.0f vs $%.0f)" % [d.gain, m.gain])
	# (e) more than one good way to play: the best two routines per active hour are close
	var by_ph: Array = ROUTINES.duplicate()
	by_ph.sort_custom(func(p, q): return float(res[p].ph) > float(res[q].ph))
	var p1: Dictionary = res[by_ph[0]]
	var p2: Dictionary = res[by_ph[1]]
	print("  best per active hour: %s $%.1f, then %s $%.1f (%.0f%% apart)" % [by_ph[0], p1.ph, by_ph[1], p2.ph, (float(p1.ph) / maxf(0.01, float(p2.ph)) - 1.0) * 100.0])
	check(float(p2.ph) >= float(p1.ph) / 1.25, tag + "no one plan dominates: the two best per active hour (%s, %s) are within 25%% ($%.1f vs $%.1f)" % [by_ph[0], by_ph[1], p1.ph, p2.ph])
	# hours are scarce: the planner buys more than its two rush shifts sell, and Dot's hours matter
	check(float(m.eod) >= 6.0, tag + "the planner's booth still has 6+ pieces on show after the evening rush (%.1f)" % m.eod)
	var dot_share := float(m.dot_n) / maxf(1.0, float(m.dot_n) + float(m.sold))
	check(dot_share >= 0.12, tag + "Dot sells a real share of the planner's pieces while they're away (%d%%)" % int(round(dot_share * 100)))

## rw2's Dot benefit: one evening shift + a second buying trip, with Dot and without, seed by seed.
func dot_benefit() -> void:
	var gains: Array = []
	var won := 0
	var on_t := 0.0
	var off_t := 0.0
	for sd in SEEDS:
		var S1 = Sim.new()
		S1.dot_override = 0
		var off: Dictionary = S1.play("trip", 21, sd)
		var S2 = Sim.new()
		S2.dot_override = 1
		var on: Dictionary = S2.play("trip", 21, sd)
		var g := float(on.worth) / maxf(1.0, float(off.worth)) - 1.0
		gains.append(g)
		on_t += float(on.worth)
		off_t += float(off.worth)
		if g > 0.03:
			won += 1
		print("  trip, seed %5d: Dot off worth $%d, on $%d (%+.0f%%; she sold $%d)" % [sd, off.worth, on.worth, g * 100.0, on.dot])
	var mean := on_t / maxf(1.0, off_t) - 1.0
	gains.sort()
	print("one shift + a second trip, Dot on vs off: %+.0f%% book worth over three weeks (worst seed %+.0f%%, best %+.0f%%)" % [mean * 100.0, float(gains[0]) * 100.0, float(gains[-1]) * 100.0])
	# bounds = measured +- margin (rw6 round 2): measured +46% over eight seeds (worst seed +14%, best +70%).
	# Lower bound 30% (measured -16pp: the freed lunch hours must clearly pay for her 15%); upper 60%
	# (measured +14pp: her hours sell about a tenth of yours, so she stays a help, not the game). Every
	# seed must gain 3%+ (the worst measured +14%).
	check(mean >= 0.3, "with the freed hours spent buying, one shift + Dot beats one shift alone by 30%%+ on average (%+.0f%%)" % [mean * 100.0])
	check(won == SEEDS.size(), "...by more than 3%% on every seed (%d of %d; worst %+.0f%%)" % [won, SEEDS.size(), float(gains[0]) * 100.0])
	check(mean <= 0.6, "...but she's a help, not the whole game (%+.0f%%)" % [mean * 100.0])
