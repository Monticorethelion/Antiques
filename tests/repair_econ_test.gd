extends "res://tools/test_base.gd"
## Quick and better repairs (Monti 23 Dec 2026): harder at first, bigger upgrades, and nobody who is trying misses
## rent over it. The econ sim's players learn to repair (tests/lib/econ_sim.gd repair_rules) and play the same
## seasons under the old one-way repairs and today's.
##   rent     careful, average and clumsy hands make every rent, buying tools steadily or as early as they can
##   income   a season earns within INCOME_TOL of what it did under the old repairs
##   payback  a better fix earns its price back, over the quick fix, within about PAYBACK_DAYS
## Slow: about 25 minutes on one core. PART=<i>/<n> plays every n-th seed only and prints its sums; the limits are
## judged on the whole set, so run it whole or add the parts up.
const Sim := preload("res://tests/lib/econ_sim.gd")
const Fix := preload("res://scenes/workshop/ws_fix.gd")
const SEEDS := [7, 2024, 31337, 99, 4242, 1999, 11, 23, 57, 101, 202, 303, 404, 505, 606, 707, 811, 822, 833, 844, 855, 866, 877, 888]
const DAYS := 84
const INCOME_TOL := 0.05
const PAYBACK_DAYS := 14.0
## [label, routine, hand, buys, counts toward the income check]
const PLAYERS := [["careful", "average", "careful", "steady", true], ["average", "average", "average", "steady", true],
	["clumsy", "careless", "clumsy", "steady", true], ["clumsy, buys early", "careless", "clumsy", "eager", false]]

func run() -> void:
	GameState.autosave_enabled = false
	var part := OS.get_environment("PART").split("/")
	var seeds: Array = []
	for i in SEEDS.size():
		if part.size() < 2 or i % int(part[1]) == int(part[0]):
			seeds.append(SEEDS[i])
	var whole := seeds.size() == SEEDS.size()
	var pay := {}
	for p in PLAYERS:
		var sums := {"old": 0.0, "new": 0.0}
		var diffs: Array = []
		for sd in seeds:
			var w := {}
			for rules in ["old", "new"]:
				if rules == "old" and not p[4]:
					continue
				var s = Sim.new()
				s.repair_rules = rules
				s.repair_hand = p[2]
				s.fix_buys = p[3]
				var r: Dictionary = s.play(p[1], DAYS, sd)
				w[rules] = float(r.worth)
				sums[rules] += float(r.worth)
				var low := 999999
				for wk in r.weeks:
					low = mini(low, int(wk.money))
				var rp: Dictionary = r.repair
				print("RUN|%s|%s|%d|worth=%d|over=%s|low=%d|quick=%d|better=%d|botched=%d|gain=%d|q=%.2f|spent=%d|h=%.1f|bought=%s" % [p[0], rules, sd, int(r.worth), r.over, low, rp.quick, rp.better, rp.botched, int(rp.gain), float(rp.q) / maxf(1.0, int(rp.quick) + int(rp.better)), rp.spent, float(rp.hours), str(rp.bought).replace("\n", "")])
				if rules == "new":
					check(not bool(r.over), "%s hands, seed %d: every rent made (lowest till after a rent night $%d)" % [p[0], sd, low])
					if p[2] != "clumsy":
						for id in rp.better_gain:
							var first := int(rp.bought.get(id, 0))
							var g := 0.0
							for e in rp.better_gain[id]:
								if int(e[0]) - first < PAYBACK_DAYS:
									g += float(e[1])
							if not pay.has(id):
								pay[id] = []
							pay[id].append(g)
			if w.has("old"):
				diffs.append(w.new / w.old - 1.0)
		if p[4]:
			var d: float = sums.new / sums.old - 1.0
			print("repair econ: %-20s old $%.0f, new $%.0f a season (%+.1f%%), %d seeds" % [p[0], sums.old / seeds.size(), sums.new / seeds.size(), d * 100.0, seeds.size()])
			if whole:
				check(absf(d) <= INCOME_TOL, "%s: a season earns what it did, within %d%% (%+.1f%%)" % [p[0], int(INCOME_TOL * 100), d * 100.0])
	for id in Fix.BETTER:
		var a: Array = pay.get(id, [])
		a.sort()
		var med: float = a[a.size() / 2] if not a.is_empty() else 0.0
		print("PAY|%s|price=%d|median first %d days=$%d|n=%d" % [id, Fix.price(id), int(PAYBACK_DAYS), int(med), a.size()])
		if whole:
			check(med >= Fix.price(id), "%s pays for itself in two weeks: $%d on $%d" % [id, int(med), Fix.price(id)])
	GameState.autosave_enabled = true
