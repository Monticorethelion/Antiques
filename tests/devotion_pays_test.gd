extends "res://tools/test_base.gd"
## Friends send you buyers (Monti 2026-12-19: devotion should pay a little, never become the best money).
## The rw22 econ sim's engaged and devoted players over 84 days, with the friends' word on and off, paired by
## seed: what the word adds to each, and the devoted player's lead over the engaged one.
## 32 seeds (2026-12-22): with 16 the gains carry about +-2 points of noise, too much for the limits below.
## Slow: 128 seasons, about 20 minutes on its own.

const Sim := preload("res://tests/lib/econ_sim.gd")
const FRs := preload("res://autoload/friendship.gd")
const E := preload("res://tests/rw22_econ_test.gd")
const SEEDS := [7, 2024, 31337, 99, 4242, 1999, 11, 23, 57, 101, 202, 303, 404, 505, 606, 707,
	811, 822, 833, 844, 855, 866, 877, 888, 911, 922, 933, 944, 955, 966, 977, 988]

var _buyers := 0

func run() -> void:
	GameState.autosave_enabled = false
	var t := {}
	for on in [false, true]:
		FRs.send_on = on
		for prof in ["engaged", "devoted"]:
			var tot := 0.0
			for sd in SEEDS:
				tot += _worth(sd, prof)
			t["%s_%s" % [prof, "on" if on else "off"]] = tot / float(SEEDS.size())
	FRs.send_on = true
	print("devotion: buyers taken (on, all runs) %d" % _buyers)
	print("devotion: engaged off $%.0f on $%.0f (%+.1f%%) · devoted off $%.0f on $%.0f (%+.1f%%)" % [t.engaged_off, t.engaged_on, (t.engaged_on / t.engaged_off - 1.0) * 100.0, t.devoted_off, t.devoted_on, (t.devoted_on / t.devoted_off - 1.0) * 100.0])
	print("devotion: devoted vs engaged, word off %+.1f%%, word on %+.1f%%" % [(t.devoted_off / t.engaged_off - 1.0) * 100.0, (t.devoted_on / t.engaged_on - 1.0) * 100.0])
	var eg: float = t.engaged_on / t.engaged_off - 1.0
	var dg: float = t.devoted_on / t.devoted_off - 1.0
	check(_buyers > 0, "friends send buyers (%d taken)" % _buyers)
	check(dg > eg, "devotion gains more from friends' word than breadth does (%+.1f%% vs %+.1f%%)" % [dg * 100.0, eg * 100.0])
	check(dg > 0.0 and dg <= 0.10, "...a modest gain for the devoted player, not a new best route (%+.1f%%)" % (dg * 100.0))
	check(t.devoted_on >= t.engaged_on * 0.98, "devotion never costs: within 2%% of engaged (%+.1f%%)" % ((t.devoted_on / t.engaged_on - 1.0) * 100.0))
	check(eg >= -0.03 and eg <= 0.06, "the engaged player's gain stays small (%+.1f%%)" % (eg * 100.0))
	GameState.autosave_enabled = true

func _worth(sd: int, prof: String) -> float:
	var s = Sim.new()
	s.fd_on = true
	s.society_on = true
	s.hartwells_on = true
	s.dig_on = true
	s.favours_on = true
	s.fest_on = true
	var plan: Dictionary = E.AVG_PLAN.duplicate(true)
	if prof == "devoted":
		for k in E.DEV:
			plan[k] = E.DEV[k]
	s.friends_plan = plan
	var r: Dictionary = s.play("average", 84, sd)
	_buyers += s.fr_buyers
	return float(r.fair) + float(r.get("hs_sunk", 0)) + float(r.fest.given)
