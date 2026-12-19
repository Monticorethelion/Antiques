extends "res://tools/test_base.gd"
## Rework step 21: what the riverbank and the masterworks do to the economy (split out of
## tests/rw21_riverbank_test.gd for the harness's time). The econ sim's average player, 84 days, with the
## Society, Hartwell's and Founders' Day on (both sides of every comparison: the late game as rw19/rw20 have it):
##   base      that player (the riverbank never opens for it)
##   dig       the same player digging (tests/lib/econ_sim.gd dig_on): the bank instead of the lunch rush when a
##             stretch is worth it, the masterworks restored and sold, a restorer's lot at Hartwell's, the
##             charger's trail to the Nest's case
##   every     the farmer: to the bank every low-water day, whatever it holds (dig_mode "every")
## Targets (the brief's "an engaged player about break-even to modestly positive, never dominant; the dig not
## farmable"): dig within about -2% .. +5% of base; every never ahead of dig; the bank gets used, finds and
## masterworks happen, the charger's trail gets somewhere in a season.
const Sim := preload("res://tests/lib/econ_sim.gd")
const RB := preload("res://autoload/riverbank.gd")
const SEEDS := [7, 2024, 31337, 99, 4242, 1999, 11, 23]
const EVERY_SEEDS := [7, 2024, 31337, 99]

func run() -> void:
	GameState.autosave_enabled = false
	var rows := {"base": [], "dig": [], "every": []}
	for sd in SEEDS:
		rows.base.append(_play(sd, false, ""))
		check(not RB.unlocked(), "base seed %d: the riverbank never opened" % sd)
		rows.dig.append(_play(sd, true, "thorough"))
		check(RB.unlocked(), "dig seed %d: Hazel's card came (day %d)" % [sd, int(RB.data().get("open", 0))])
		check(int(RB.data().get("open", 0)) >= RB.FIRST_DAY, "...not before day %d" % RB.FIRST_DAY)
		if EVERY_SEEDS.has(sd):
			rows.every.append(_play(sd, true, "every"))
	var bw := _mean(rows.base, "worth")
	var dw := _mean(rows.dig, "worth")
	var ew := _mean(rows.every, "worth")
	var bwe := 0.0
	for i in EVERY_SEEDS.size():
		bwe += float(rows.base[SEEDS.find(EVERY_SEEDS[i])].worth)
	bwe /= float(EVERY_SEEDS.size())
	var dwe := 0.0
	for i in EVERY_SEEDS.size():
		dwe += float(rows.dig[SEEDS.find(EVERY_SEEDS[i])].worth)
	dwe /= float(EVERY_SEEDS.size())
	print("rw21 economy, the average player with the Society, Hartwell's and Founders' Day, 84 days (mean of %d seeds):" % SEEDS.size())
	print("  base   money $%.0f  worth $%.0f  hours %.0f" % [_mean(rows.base, "money"), bw, _mean(rows.base, "hours")])
	print("  dig    money $%.0f  worth $%.0f  hours %.0f  (%+.1f%% vs base)" % [_mean(rows.dig, "money"), dw, _mean(rows.dig, "hours"), (dw / bw - 1.0) * 100.0])
	print("  every  worth $%.0f  (%+.1f%% vs base on its %d seeds; dig on them %+.1f%%)" % [ew, (ew / bwe - 1.0) * 100.0, EVERY_SEEDS.size(), (dwe / bwe - 1.0) * 100.0])
	var visits := 0
	var finds := 0
	var mws := 0
	var cg := 0
	for p in ["dig", "every"]:
		for o in rows[p]:
			var r: Dictionary = o.rb
			if p == "dig":
				visits += int(r.visits)
				finds += int(r.finds)
				mws += int(r.mws)
				cg += 1 if int(r.cg) > 0 or int(r.cgst) >= 3 else 0
			print("    %s: visits %d, sittings %d, squares %d, finds %d ($%d as found), trays %d, %.1f h out; urn %d, wreck %d ($%d), masterworks %d (materials $%d, %.1f h, held at the end $%d), charger stage %d%s; hw sold %d net $%d" % [
				p, int(r.visits), int(r.sittings), int(r.squares), int(r.finds), int(r.found), int(r.trays), float(r.hours), int(r.urn), int(r.wreck), int(r.wreck_spent),
				int(r.mws), int(r.mat), float(r.mw_hours), int(r.mw_held), int(r.cgst), " (in the case)" if int(r.cg) > 0 else "", int(o.hw.sold), int(o.hw.net)])
	for p in rows:
		for o in rows[p]:
			check(not bool(o.over), "%s: no game over" % p)
	check(visits >= SEEDS.size() * 2, "the digging player goes (%d trips over %d seeds)" % [visits, SEEDS.size()])
	check(finds >= SEEDS.size() * 2, "...and finds things (%d)" % finds)
	check(mws >= SEEDS.size() / 2, "masterworks get restored (%d)" % mws)
	check(cg >= SEEDS.size() / 2, "the charger's trail gets past Vivian in a season for a thorough player (%d of %d)" % [cg, SEEDS.size()])
	check(dw >= bw * 0.98, "digging is about break-even or better (%+.1f%%)" % ((dw / bw - 1.0) * 100.0))
	check(dw <= bw * 1.05, "...and never dominant (%+.1f%%, at most +5%%)" % ((dw / bw - 1.0) * 100.0))
	check(ew <= dwe * 1.01, "farming the bank every day is no better than digging when it's worth it (%+.1f%% vs %+.1f%%)" % [(ew / bwe - 1.0) * 100.0, (dwe / bwe - 1.0) * 100.0])
	GameState.autosave_enabled = true

func _play(sd: int, dig: bool, mode: String) -> Dictionary:
	var s = Sim.new()
	s.fd_on = true
	s.society_on = true
	s.hartwells_on = true
	s.dig_on = dig
	if mode != "":
		s.dig_mode = mode
	var r: Dictionary = s.play("average", 84, sd)
	r.rb["cgst"] = RB.cg_stage()
	return r

func _mean(rs: Array, k: String) -> float:
	var t := 0.0
	for o in rs:
		t += float(o.get(k, 0))
	return t / float(maxi(1, rs.size()))
