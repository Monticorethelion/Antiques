extends "res://tools/test_base.gd"
## Integration: three players over the whole twelve-week season (the rent ramp: $200, $275, $350, rising
## to $600 by week 12), on the rework's day shape: busy and quiet hours, Dot minding the booth, fresh and
## stale stock, weekly trends, the venue rhythm. Real venue stock, starter stock, the workshop's cleaning,
## the real booth customers, haggles and walk-outs, GameState's day loop with partial rent.
## The players live in tests/lib/econ_sim.gd (shared with tests/rw6_loop_guardrails_test.gd):
##   naive:   blind habits. The thrift every morning (picked over or not), the 3 cheapest pieces, never
##            cleans, two shifts straight after, whatever the hour. Never leaves Dot in charge.
##   average: some timing. The thrift unless the map says it's picked over (then the phone), June on her
##            Monday, judges by the notebook guide (+-30%), cleans, the lunch and after-work rushes. Says yes
##            to Dot when she offers and takes her "Lower to $X" on a balked piece; never rests stale stock
##            or re-tags for the week.
##   expert:  the planner. Reads true value. Re-tags on Monday, rests what's gone stale, thrifts on a floor
##            worth walking (new racks Tue / Fri, spaced trips), else the phone; the lunch rush; the
##            afternoon wherever's fresh (June Mon / Thu, Gus Wed / Sat, Marisol Fri); the after-work rush;
##            the evening Swapline batch. Dot minds every hour they're away.
## Targets (DESIGN §5): the expert ends week 3 with $800+, the naive player is still trading after week 3
## (strikes allowed), playing well beats playing carelessly. rw6, the rest of the season: the careless
## player feels the rent by mid-season, the average player's bank keeps growing but rent takes a real
## share, and the expert has real money for the late game without income running away from week 1.
const Sim := preload("res://tests/lib/econ_sim.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const SEED := 99

func run() -> void:
	BL.register_cast()
	var res := {}
	for p in ["naive", "average", "expert"]:
		var S = Sim.new()
		var r: Dictionary = S.play(p, GameState.SEASON_DAYS, SEED)
		res[p] = r
		print("=== %s: $%d (book worth $%d) at the end, strikes %d%s; %.0f active hours (%.0f selling, %.0f sourcing), book worth $%.0f/hour; shifts sold %d for $%d, Dot sold %d for $%d" % [
			p, r.money, r.worth, r.strikes, ", GAME OVER on day %d" % (int(r.day) - 1) if bool(r.over) else "", r.hours, r.shift_h, r.source_h, Sim.per_hour(r),
			r.sold, r.shift, r.dot_n, r.dot])
		print(Sim.table(r))
	# for reference (no targets): the expert's planner with the average player's eye (the notebook guide,
	# +-30%), the closest of these to a good human player who hasn't learned true values yet
	var R = Sim.new()
	var ref: Dictionary = R.play("planner_avg", GameState.SEASON_DAYS, SEED)
	print("=== reference, the planner with the guide eye: $%d (book worth $%d) at the end, strikes %d; %.0f active hours, $%.0f/hour" % [ref.money, ref.worth, ref.strikes, ref.hours, Sim.per_hour(ref)])
	print(Sim.table(ref))
	var wk := func(p: String, w: int) -> Dictionary:
		var ws: Array = res[p].weeks
		return ws[w - 1] if ws.size() >= w else {"money": 0, "worth": 0, "over": true, "strikes": 2}
	# --- the first three weeks (the old targets) ---------------------------------------------------------
	var e3: Dictionary = wk.call("expert", 3)
	var n3: Dictionary = wk.call("naive", 3)
	var a3: Dictionary = wk.call("average", 3)
	check(int(e3.money) >= 800, "the expert ends week 3 with $800+ ($%d)" % int(e3.money))
	check(not bool(n3.over), "the naive player survives three weeks (strikes allowed; $%d)" % int(n3.money))
	check(int(a3.money) > int(n3.money), "playing well beats playing carelessly ($%d vs $%d after week 3)" % [int(a3.money), int(n3.money)])
	check(int(e3.worth) > int(a3.worth), "...and the planner beats the average player ($%d vs $%d)" % [int(e3.worth), int(a3.worth)])
	# --- the season ----------------------------------------------------------------------------------------
	# the careless player can't coast: by mid-season (week 8) the rent has caught them (a missed rent, or
	# the booth gone) or left them with little to spare
	var n8: Dictionary = wk.call("naive", 8)
	check(bool(n8.over) or int(n8.strikes) > 0 or int(n8.money) < 600, "the careless player feels the rent by mid-season (week 8: $%d, strikes %d, closed %s)" % [int(n8.money), int(n8.strikes), str(n8.over)])
	# the average player gets through the season, but rent takes a real bite: the second half's weekly gain
	# (after rent) is well under the first three weeks'
	var a: Dictionary = res.average
	check(not bool(a.over), "the average player gets through all twelve weeks")
	var a_early := float(int(wk.call("average", 3).worth) - 400) / 3.0
	var a_late := float(int(wk.call("average", 12).worth) - int(wk.call("average", 6).worth)) / 6.0
	print("average: +$%.0f a week (book worth, after rent) in weeks 1-3, +$%.0f a week in weeks 7-12" % [a_early, a_late])
	check(a_late < a_early * 0.8, "...but the rent ramp bites: weeks 7-12 gain less a week than weeks 1-3 ($%.0f vs $%.0f)" % [a_late, a_early])
	check(a_late > 0.0, "...while a steady player still gets ahead ($%.0f a week)" % a_late)
	# the expert has real money to spend on the late game, but income doesn't run away after week 1:
	# weeks 9-12 earn no more than ~1.6x a week what weeks 2-4 did (was: the name maxed out in two weeks)
	var x: Dictionary = res.expert
	var x_early := float(int(wk.call("expert", 4).worth) - int(wk.call("expert", 1).worth)) / 3.0
	var x_late := float(int(wk.call("expert", 12).worth) - int(wk.call("expert", 8).worth)) / 4.0
	print("expert: +$%.0f a week in weeks 2-4, +$%.0f a week in weeks 9-12 (rent $%d-$%d)" % [x_early, x_late, GameState.rent_for_week(9), GameState.rent_for_week(12)])
	check(not bool(x.over) and int(x.money) >= 8000, "the expert ends the season with real money for the late game ($%d)" % int(x.money))
	check(x_late <= x_early * 1.6, "...but late-season income doesn't run away ($%.0f a week vs $%.0f)" % [x_late, x_early])
	check(int(x.worth) > int(a.worth) * 2, "skill pays over a season: the expert's book worth is over twice the average player's ($%d vs $%d)" % [int(x.worth), int(a.worth)])
