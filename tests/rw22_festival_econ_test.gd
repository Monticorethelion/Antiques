extends "res://tools/test_base.gd"
## Rework step 22: the festival-goer in the econ sim (split from rw22_festivals_test for the 300 s limit). The average
## player with fest_on (tests/lib/econ_sim.gd): Porch Sale Saturday first thing (buys what its eye reads at 1.4x the
## porch price, never the rent money), the Harvest Social instead of the lunch rush (gives the cheapest piece, as it
## knows it, that earns 3+ when the bank's comfortable, else 2+), Candle Boats instead of the after-work rush. Worth
## going, never dominant (vs the plain average, 84 days), and nobody misses a rent for it.

const Sim := preload("res://tests/lib/econ_sim.gd")
const SEEDS := [7, 2024, 31337, 99]

func run() -> void:
	GameState.autosave_enabled = false
	var base := []
	var fest := []
	var pts := 0
	var went := 0
	for sd in SEEDS:
		var a = Sim.new()
		base.append(a.play("average", 84, sd))
		var b = Sim.new()
		b.fest_on = true
		var r: Dictionary = b.play("average", 84, sd)
		fest.append(r)
		pts += int(r.fest.pts)
		went += int(r.fest.went)
		check(not bool(r.over), "seed %d: the festival-goer makes every rent" % sd)
		print("rw22 festivals seed %d: plain $%d / fair $%d; festival-goer $%d / fair $%d; %s" % [sd, int(base[-1].worth), int(base[-1].fair), int(r.worth), int(r.fair), str(r.fest)])
	var bw := _mean(base, "fair")
	var fw := _mean(fest, "fair")
	print("rw22 festivals: plain fair $%.0f, festival-goer fair $%.0f (%+.1f%%), %d festivals, %d standing points over %d seeds" % [bw, fw, (fw / bw - 1.0) * 100.0, went, pts, SEEDS.size()])
	eq(went, 3 * SEEDS.size(), "the festival-goer goes to all three each season")
	check(fw >= bw * 0.97, "worth attending: no more than 3%% behind the plain player (%+.1f%%)" % ((fw / bw - 1.0) * 100.0))
	check(fw <= bw * 1.04, "never dominant: at most +4%% (%+.1f%%)" % ((fw / bw - 1.0) * 100.0))
	check(pts >= SEEDS.size() * 4, "and the Nest's name gains from it (%d points)" % pts)
	GameState.autosave_enabled = true

func _mean(rs: Array, k: String) -> float:
	var t := 0.0
	for o in rs:
		t += float(o.get(k, 0))
	return t / float(maxi(1, rs.size()))
