extends "res://tools/test_base.gd"
## Rework step 22 (Monti's rule, 2026-12-19: missing rent ends the game): survival rates over many seeds with the
## shared econ sim (tests/lib/econ_sim.gd: the real venues, booth customers, Dot and GameState's rent night).
##   average            the integration average player (some timing, Dot minds the booth)
##   careless           careless but trying (the thrift every morning, two shifts straight after, skims the clues)
##   careless, no Dot   the same, never leaving Dot in charge (the switch left off)
##   naive              the blind player (never cleans, spends the rent money, ignores Dot's warnings): reported, and
##                      only ever closes on a night Dot's rent card was up for
## Weeks 1-5 over EARLY_SEEDS seeds, the whole season over SEASON_SEEDS. Every average and careless run must make
## every rent; the lowest cash left after a rent night is printed (the margin).
const Sim := preload("res://tests/lib/econ_sim.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const EARLY_SEEDS := 16
const SEASON_SEEDS := 6

func run() -> void:
	BL.register_cast()
	GameState.autosave_enabled = false
	var t0 := Time.get_ticks_msec()
	_rate("average", 35, EARLY_SEEDS, -1)
	_rate("careless", 35, EARLY_SEEDS, -1)
	_rate("careless", 35, EARLY_SEEDS / 2, 0)
	_rate("average", 84, SEASON_SEEDS, -1, 900)
	_rate("careless", 84, SEASON_SEEDS, -1, 900)
	var nv := _rate("naive", 35, 4, -1, 0, false)
	print("rw22 survival probe done in %.0fs" % ((Time.get_ticks_msec() - t0) / 1000.0))
	GameState.autosave_enabled = true

func _rate(p: String, days: int, n: int, dot: int, seed0 := 0, must := true) -> int:
	var dead := 0
	var lows: Array = []
	var unwarned := 0
	for i in n:
		var sd := 1000 + seed0 + i * 37
		var S = Sim.new()
		S.dot_override = dot
		var r: Dictionary = S.play(p, days, sd)
		var lo := 999999
		for w in r.weeks:
			lo = mini(lo, int(w.money))
		lows.append(lo)
		if bool(r.over):
			dead += 1
			if int(r.warned_last) < 1:
				unwarned += 1
	lows.sort()
	var label := "%s%s, %d days" % [p, ", no Dot" if dot == 0 else "", days]
	print("rw22 survival: %-26s %2d/%2d made every rent (%.0f%%); lowest cash after a rent night: worst $%d, median $%d" % [label, n - dead, n, 100.0 * float(n - dead) / float(n), int(lows[0]), int(lows[lows.size() / 2])])
	if must:
		eq(dead, 0, "%s: every seed makes every rent (%d of %d)" % [label, n - dead, n])
	check(unwarned == 0, "%s: nobody closes on a night Dot's rent card wasn't up (%d)" % [label, unwarned])
	return dead
