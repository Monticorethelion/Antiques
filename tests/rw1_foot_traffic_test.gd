extends "res://tools/test_base.gd"
## Rework step 1: busy and quiet hours. Foot traffic follows the hour and the weekday, and the town's
## browsers get used up: a third shift on the same day draws fewer people than a well-timed rush shift,
## and the crowd comes back between shifts. Checked at midgame (rep 45) and late game (rep 90).

const BL := preload("res://scenes/booth/booth_logic.gd")
const SEEDS := 300
const AP := 60
const THU := 18
const SAT := 20

## Average visitors for a day of shifts starting at `starts` on day `d`; returns one average per shift.
func avg_day(d: int, starts: Array) -> Array:
	var tot: Array = []
	tot.resize(starts.size())
	tot.fill(0.0)
	var r := RandomNumberGenerator.new()
	for s in SEEDS:
		r.seed = 1000 + s
		GameState.day = d
		GameState.foot_traffic = {}
		for i in starts.size():
			GameState.minute = int(starts[i])
			tot[i] = float(tot[i]) + BL.shift_visitors(r, AP).size()
	var out: Array = []
	for t in tot:
		out.append(float(t) / SEEDS)
	return out

func run() -> void:
	GameState.load_preset("midgame")
	check(Palette.weekday_short(THU) == "Thu" and Palette.weekday_short(SAT) == "Sat", "day 18 is a Thursday, day 20 a Saturday")
	# --- the curve itself
	check(BL.traffic_at(THU, 12 * 60 + 30) > BL.traffic_at(THU, 9 * 60) * 2.0, "lunch is much busier than a weekday morning")
	check(BL.traffic_at(THU, 18 * 60) > BL.traffic_at(THU, 15 * 60) * 2.0, "after work is much busier than mid-afternoon")
	check(BL.traffic_at(THU, 20 * 60 + 30) < 0.6, "the last hour is quiet")
	var wk := 0.0
	var we := 0.0
	for h in range(8, 21):
		wk += BL.traffic_at(THU, h * 60)
		we += BL.traffic_at(SAT, h * 60)
	check(we > wk * 1.15, "weekends are busier overall (%.1f vs %.1f)" % [we, wk])
	check(is_equal_approx(BL.window_traffic(THU, 660, 780), (1.45 + 1.8) / 2.0), "window traffic is the time-weighted mean")
	# --- fresh shifts: quiet vs peak
	var quiet: float = avg_day(THU, [8 * 60 + 30])[0]
	var peak: float = avg_day(THU, [12 * 60])[0]
	var afternoon: float = avg_day(THU, [14 * 60 + 30])[0]
	var sat_peak: float = avg_day(SAT, [12 * 60])[0]
	print("midgame fresh shift visitors: Thu 8:30 %.2f, Thu 12:00 %.2f, Thu 14:30 %.2f, Sat 12:00 %.2f" % [quiet, peak, afternoon, sat_peak])
	check(peak > quiet * 2.0, "a lunch shift draws over twice a quiet morning's crowd (%.1f vs %.1f)" % [peak, quiet])
	check(peak > afternoon * 1.6, "a lunch shift beats the mid-afternoon lull (%.1f vs %.1f)" % [peak, afternoon])
	check(sat_peak > peak * 1.12, "Saturday's midday clearly beats Thursday's lunch (%.1f vs %.1f)" % [sat_peak, peak])
	var sat_day := avg_day(SAT, [10 * 60, 14 * 60])
	var thu_day := avg_day(THU, [10 * 60, 14 * 60])
	check(sat_day[0] + sat_day[1] > (thu_day[0] + thu_day[1]) * 1.2, "the same two shifts draw more on a Saturday (%.1f vs %.1f)" % [sat_day[0] + sat_day[1], thu_day[0] + thu_day[1]])
	var sat_timed := avg_day(SAT, [12 * 60, 17 * 60])
	var thu_timed := avg_day(THU, [12 * 60, 17 * 60])
	check(sat_timed[0] + sat_timed[1] > (thu_timed[0] + thu_timed[1]) * 1.12, "a busy Saturday isn't used up faster: two shifts still beat Thursday's (%.1f vs %.1f)" % [sat_timed[0] + sat_timed[1], thu_timed[0] + thu_timed[1]])
	# --- back-to-back shifts thin out
	var b2b := avg_day(THU, [10 * 60 + 30, 12 * 60 + 30, 14 * 60 + 30, 16 * 60 + 30])
	print("back-to-back from 10:30: ", b2b)
	check(float(b2b[2]) < peak * 0.6, "a 3rd same-day shift draws clearly fewer than a peak shift (%.1f vs %.1f)" % [b2b[2], peak])
	check(float(b2b[3]) < peak * 0.6, "so does a 4th, even into the after-work rush (%.1f vs %.1f)" % [b2b[3], peak])
	# a third shift after a rest gets some of the crowd back, but not a fresh rush
	var rested := avg_day(THU, [11 * 60, 13 * 60, 17 * 60])
	var no_rest := avg_day(THU, [13 * 60, 15 * 60, 17 * 60])
	print("11, 1, 5pm: ", rested, "  1, 3, 5pm: ", no_rest)
	check(float(rested[2]) < peak * 0.85, "a 3rd shift at the after-work rush is still below a fresh lunch (%.1f vs %.1f)" % [rested[2], peak])
	check(float(rested[2]) > float(no_rest[2]) * 1.2, "two hours off lets the crowd come back (%.1f vs %.1f straight on)" % [rested[2], no_rest[2]])
	# --- timing pays: two well-timed shifts against blind ones and against a whole day at the booth
	var timed := avg_day(THU, [12 * 60, 17 * 60])
	var timed_tot: float = timed[0] + timed[1]
	var blind2 := avg_day(THU, [10 * 60 + 30, 12 * 60 + 30])
	var blind2_tot: float = blind2[0] + blind2[1]
	var blind_tot: float = b2b[0] + b2b[1] + b2b[2]
	var full := avg_day(THU, [9 * 60, 11 * 60, 13 * 60, 15 * 60, 17 * 60, 19 * 60])
	var full_tot := 0.0
	for v in full:
		full_tot += float(v)
	print("two timed: %.2f + %.2f = %.2f; blind 10:30+12:30: %.2f; three blind: %.2f; 9-9 (12 hours): %.2f %s" % [timed[0], timed[1], timed_tot, blind2_tot, blind_tot, full_tot, str(full)])
	check(timed_tot >= blind2_tot * 1.2, "two timed shifts clearly beat two blind back-to-back ones (%.1f vs %.1f)" % [timed_tot, blind2_tot])
	check(timed_tot >= blind_tot * 1.1, "two timed shifts beat three blind ones (%.1f vs %.1f)" % [timed_tot, blind_tot])
	check(full_tot <= timed_tot * 1.1, "standing there 9 to 9 (12 hours) draws no more than two timed shifts (4 hours) (%.1f vs %.1f)" % [full_tot, timed_tot])
	check(timed[1] > b2b[2], "the second well-timed shift beats a blind third (%.1f vs %.1f)" % [timed[1], b2b[2]])
	# --- late game (rep 90): the hour and the weekday still matter, the cap doesn't flatten them
	GameState.load_preset("rich")
	var l_quiet: float = avg_day(THU, [8 * 60 + 30])[0]
	var l_ord: float = avg_day(THU, [19 * 60])[0]
	var l_peak: float = avg_day(THU, [12 * 60])[0]
	var l_sat: float = avg_day(SAT, [12 * 60])[0]
	var l_b2b := avg_day(THU, [10 * 60 + 30, 12 * 60 + 30, 14 * 60 + 30])
	print("late game (rep %d): Thu 8:30 %.2f, Thu 7pm %.2f, Thu noon %.2f, Sat noon %.2f, b2b %s" % [GameState.reputation, l_quiet, l_ord, l_peak, l_sat, str(l_b2b)])
	check(l_peak > l_quiet * 1.8, "late game: lunch still far busier than a quiet morning (%.1f vs %.1f)" % [l_peak, l_quiet])
	check(l_sat > l_peak * 1.1, "late game: Saturday still beats a weekday lunch (%.1f vs %.1f)" % [l_sat, l_peak])
	check(l_sat < float(BL.MAX_VISITORS) - 0.5, "late game: a Saturday rush isn't pinned at the cap (%.1f)" % l_sat)
	check(float(l_b2b[2]) < l_peak * 0.5, "late game: a 3rd back-to-back shift is still thin (%.1f vs %.1f)" % [l_b2b[2], l_peak])
	check(float(l_b2b[2]) < 5.0, "late game: a tired-crowd shift stays small whatever the reputation (%.1f)" % l_b2b[2])
	GameState.load_preset("midgame")
	# --- booking what was worked: closing early leaves the rest of the crowd
	GameState.day = THU
	GameState.foot_traffic = {}
	BL.record_shift(THU, 12 * 60, 12 * 60 + 30, [])
	var after_short := BL.crowd_left(THU, 12 * 60 + 30)
	GameState.foot_traffic = {}
	BL.record_shift(THU, 12 * 60, 14 * 60, [])
	var after_full := BL.crowd_left(THU, 14 * 60)
	check(after_short > after_full + 0.2, "half an hour open uses far less of the crowd than two hours (%.2f vs %.2f left)" % [after_short, after_full])
	check(BL.crowd_left(THU, 17 * 60) > after_full + 0.2, "the crowd fills back up by the evening (%.2f at 5pm)" % BL.crowd_left(THU, 17 * 60))
	check(BL.worked_hour(13, THU) and not BL.worked_hour(14, THU) and not BL.worked_hour(11, THU), "the hours worked are remembered for the chart")
	var best: Array = BL.best_shift_visitors(AP, THU)
	check(int(best[1]) >= 11 * 60 and int(best[1]) <= 13 * 60, "the day's best two hours are at lunch (%s)" % Palette.time_str(int(best[1])))
	# --- the same faces don't come twice
	var r := RandomNumberGenerator.new()
	var repeats := 0
	var fresh_repeats := 0
	for s in 200:
		r.seed = 5000 + s
		GameState.foot_traffic = {}
		GameState.minute = 12 * 60
		var a := BL.shift_visitors(r, AP)
		GameState.minute = 17 * 60
		var b := BL.shift_visitors(r, AP)
		for c in b:
			if a.has(c):
				repeats += 1
		# control: the same two shifts with nobody remembered
		GameState.foot_traffic = {}
		GameState.minute = 12 * 60
		var a2 := BL.shift_visitors(r, AP, false)
		GameState.minute = 17 * 60
		var b2 := BL.shift_visitors(r, AP, false)
		for c in b2:
			if a2.has(c):
				fresh_repeats += 1
	check(repeats < fresh_repeats * 0.7, "customers seen today are less likely to come back (%d vs %d)" % [repeats, fresh_repeats])
	# --- state: a new day is fresh; record=false books nothing; save/load keeps it
	GameState.foot_traffic = {}
	GameState.minute = 12 * 60
	BL.shift_visitors(r, AP, false)
	check(int(BL.traffic_today().shifts) == 0 and BL.crowd_left() == 1.0, "a what-if shift books nothing")
	BL.shift_visitors(r, AP)
	check(int(BL.traffic_today().shifts) == 1 and BL.crowd_left() < 1.0, "a shift is booked against today")
	check(BL.crowd_left(THU + 1) == 1.0, "tomorrow's crowd is fresh")
	GameState.autosave_enabled = false
	GameState.save_game(7)
	var left := float(BL.traffic_today().left)
	GameState.foot_traffic = {}
	GameState.load_game(7)
	check(is_equal_approx(float(BL.traffic_today().left), left) and int(BL.traffic_today().shifts) == 1, "today's crowd survives save/load")
	# a save from the first cut of this step (traffic-hours "used") still reads
	GameState.foot_traffic = {"day": THU, "used": 3.0, "shifts": 1, "seen": []}
	check(BL.crowd_left(THU, GameState.minute) < 1.0 and BL.crowd_left(THU, GameState.minute) > 0.2, "an older save's crowd still reads")
	# opening day: never an empty first shift, whatever the hour
	GameState.new_game()
	GameState.give_starter_stock()
	BL.ensure_booth()
	var low := 99
	for s in 50:
		r.seed = 77 + s
		GameState.foot_traffic = {}
		GameState.minute = 8 * 60
		low = mini(low, BL.shift_visitors(r, 20).size())
	check(low >= 3, "day 1's first shift brings at least 3 browsers (%d)" % low)
	# crowd notes
	GameState.day = THU
	GameState.foot_traffic = {}
	check(str(BL.crowd_note(12 * 60, 14 * 60)[1]) == "good", "lunch reads as a busy hour")
	check(str(BL.crowd_note(15 * 60, 17 * 60)[1]) == "bad", "mid-afternoon reads as quiet")
	BL.record_shift(THU, 660, 780, [])
	BL.record_shift(THU, 780, 900, [])
	check(str(BL.crowd_note(15 * 60, 17 * 60)[0]).contains("already"), "straight after two shifts the note says the crowd's thin")
	check(str(BL.crowd_note(18 * 60, 20 * 60)[1]) == "good", "three hours on, the after-work rush is busy again")
