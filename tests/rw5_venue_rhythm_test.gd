extends "res://tools/test_base.gd"
## Rework step 5: venue rhythm (scenes/hub/venue_rhythm.gd, thrift_data.gd stock, swap_data waves, June weekly).
## - Second Chances' new racks (Tue, Fri, and day 1) carry the best odds; other days are what's left
## - back the very next day (not a rack day): a picked-over floor, fewer and poorer pieces
## - spacing visits pays (value per trip), carry-over: what you bought stays bought, others buy it down
## - the jackpot curve follows the rhythm (rack days, spaced trips, never picked over), week one generous
## - deterministic; survives save/load; a save from before rw5 loads with nothing picked over
## - Swapline posts in waves (evenings, weekend mornings); June turns over weekly, on Mondays

const TData := preload("res://scenes/venues/thrift/thrift_data.gd")
const VR := preload("res://scenes/hub/venue_rhythm.gd")
const SData := preload("res://scenes/venues/online/swap_data.gd")
const AData := preload("res://scenes/venues/antique_store/antique_data.gd")

## What an expert sees on a floor: [pieces, margin of the genuine finds (value - sticker, 2x+ pieces),
## sleepers, worthwhile pieces (genuine, 2x+ and at least $6 in it)]
func read_floor(stk: Dictionary) -> Array:
	var n := 0
	var margin := 0
	var sl := 0
	var good := 0
	for st in TData.STATIONS:
		for e in stk[st]:
			n += 1
			if not bool(e.inst.get("authentic", true)):
				continue
			var mv := ItemDB.market_value(e.inst)
			if mv >= int(e.price) * 2:
				margin += mv - int(e.price)
				if mv - int(e.price) >= 6:
					good += 1
			if bool(e.sleeper):
				sl += 1
	return [n, margin, sl, good]

func fresh() -> void:
	GameState.new_game()
	GameState.venue_log = {}

func keys_of(stk: Dictionary) -> Array:
	var out: Array = []
	for st in TData.STATIONS:
		for e in stk[st]:
			out.append("%s:%s:%d" % [e.key, e.inst.id, int(e.price)])
	out.sort()
	return out

## A thrift trip as the game makes it: begin_trip, read the floor, buy the 2x+ genuine pieces.
func trip(budget_n: int = 8) -> Dictionary:
	GameState.begin_trip("thrift")
	var stk := TData.floor_now()
	var cand: Array = []
	for st in TData.STATIONS:
		for e in stk[st]:
			if not bool(e.inst.get("authentic", true)):
				continue
			var mv := ItemDB.market_value(e.inst)
			if mv >= int(e.price) * 2:
				cand.append([mv - int(e.price), e])
	cand.sort_custom(func(a, b): return a[0] > b[0])
	var got := 0
	var jack := false
	for c in cand.slice(0, budget_n):
		TData.take(c[1])
		got += int(c[0])
		jack = jack or bool(c[1].get("jackpot", false))
	return {"margin": got, "jackpot": jack, "n": cand.size()}

func run() -> void:
	# --- rack days -------------------------------------------------------------------------------------
	fresh()
	check(VR.is_rack_day(1), "day 1 (the first morning) is a rack day")
	check(VR.is_rack_day(2) and VR.is_rack_day(5) and VR.is_rack_day(9) and VR.is_rack_day(12), "Tuesdays and Fridays are rack days")
	check(not VR.is_rack_day(3) and not VR.is_rack_day(7) and not VR.is_rack_day(8), "other days aren't")
	eq(VR.rack_day(8), 5, "Monday's floor is Friday's racks")
	eq(VR.next_rack_day(10), 12, "after Wednesday, the next racks are Friday")
	var rack := [0, 0, 0, 0]
	var other := [0, 0, 0, 0]
	for d in range(8, 64):
		GameState.day = d
		var r := read_floor(TData.stock(d))
		var acc: Array = rack if VR.is_rack_day(d) else other
		acc[0] += r[0]; acc[1] += r[1]; acc[2] += r[2]; acc[3] += 1
	var rack_m: float = float(rack[1]) / float(rack[3])
	var other_m: float = float(other[1]) / float(other[3])
	print("rack days: %.1f pieces, $%.0f margin, %.2f sleepers; other days: %.1f pieces, $%.0f margin, %.2f sleepers" % [
		float(rack[0]) / rack[3], rack_m, float(rack[2]) / rack[3], float(other[0]) / other[3], other_m, float(other[2]) / other[3]])
	check(rack_m > other_m * 1.4, "new racks have the best odds: more margin on the floor ($%.0f vs $%.0f)" % [rack_m, other_m])
	check(float(rack[2]) / rack[3] > float(other[2]) / other[3] * 1.4, "...and more sleepers")
	check(float(other[0]) / other[3] >= 10.0, "an ordinary day still has a floor worth walking (%.1f pieces)" % (float(other[0]) / other[3]))

	# --- carry-over and depletion ------------------------------------------------------------------------
	fresh()
	GameState.day = 9   # Tuesday: new racks
	var tue := TData.stock(9)
	var tue_keys: Array = []
	for st in TData.STATIONS:
		for e in tue[st]:
			tue_keys.append(str(e.key))
			check(str(e.key).begins_with("r9_"), "a rack day's floor is all fresh racks (%s)" % e.key)
	var taken_e: Dictionary = tue.shelves[0]
	TData.take(taken_e)
	check(not keys_of(TData.floor_now()).has("%s:%s:%d" % [taken_e.key, taken_e.inst.id, int(taken_e.price)]), "a piece you bought leaves today's floor")
	GameState.day = 10
	var wed := TData.stock(10)
	var carried := 0
	var trickled := 0
	for st in TData.STATIONS:
		for e in wed[st]:
			if str(e.key).begins_with("r9_"):
				carried += 1
				check(tue_keys.has(str(e.key)), "Wednesday's rack pieces were out on Tuesday")
			elif str(e.key).begins_with("t10_"):
				trickled += 1
			check(str(e.key) != str(taken_e.key), "what you bought on Tuesday isn't back on Wednesday")
	check(carried > 0 and carried < tue_keys.size(), "the racks carry over, bought down by other shoppers (%d of %d left)" % [carried, tue_keys.size()])
	check(trickled > 0 and trickled <= TData.TRICKLE, "a few front-door donations trickle in (%d)" % trickled)
	# the good stuff goes first
	var kept_sleepers := 0
	var tue_sleepers := 0
	var kept_plain := 0
	var tue_plain := 0
	for d0 in [2, 5, 9, 12, 16, 19, 23, 26, 30, 33, 37, 40, 44, 47, 51, 54, 58, 61, 65, 68, 72, 75, 79, 82]:
		GameState.day = d0
		var s0 := TData.stock(d0)
		GameState.day = d0 + 2
		var s2k := keys_of(TData.stock(d0 + 2))
		for st in TData.STATIONS:
			for e in s0[st]:
				var k := "%s:%s:%d" % [e.key, e.inst.id, int(e.price)]
				if bool(e.sleeper):
					tue_sleepers += 1
					kept_sleepers += 1 if s2k.has(k) else 0
				else:
					tue_plain += 1
					kept_plain += 1 if s2k.has(k) else 0
	print("two days after the racks: %d of %d sleepers left, %d of %d plain pieces" % [kept_sleepers, tue_sleepers, kept_plain, tue_plain])
	check(float(kept_sleepers) / maxf(1, tue_sleepers) < float(kept_plain) / maxf(1, tue_plain) * 0.75, "other shoppers take the sleepers first")
	# new racks wipe the slate
	fresh()
	GameState.day = 11
	TData.take(TData.stock(11).bin[0])
	GameState.day = 12
	check(VR.taken().is_empty(), "Friday's new racks: what you bought off Tuesday's is history")

	# --- picked over --------------------------------------------------------------------------------------
	var po := [0, 0, 0]
	var sp := [0, 0, 0]
	var thu_sun := [0, 0]
	for d in range(8, 64):
		if VR.is_rack_day(d):
			continue
		fresh()
		GameState.day = d
		VR.record_visit("thrift", d - 2)
		check(not VR.picked_over("thrift", d), "two days on isn't picked over (day %d)" % d)
		var a := read_floor(TData.stock(d))
		fresh()
		GameState.day = d
		VR.record_visit("thrift", d - 1)
		check(VR.picked_over("thrift", d), "back the next day (not a rack day): picked over (day %d)" % d)
		var b := read_floor(TData.stock(d))
		sp[0] += a[0]; sp[1] += a[1]; sp[2] += 1
		po[0] += b[0]; po[1] += b[1]; po[2] += 1
		if GameState.weekday_index(d) in [3, 6]:
			thu_sun[0] += a[3]; thu_sun[1] += 1
	print("spaced floor: %.1f pieces, $%.0f margin; picked over: %.1f pieces, $%.0f margin" % [float(sp[0]) / sp[2], float(sp[1]) / sp[2], float(po[0]) / po[2], float(po[1]) / po[2]])
	check(po[0] < sp[0] * 0.85, "a picked-over floor has fewer pieces")
	check(po[1] < sp[1] * 0.6, "...and poorer ones (margin $%d vs $%d)" % [po[1], sp[1]])
	# rw5 round 2: a spaced trip between the racks is worth the drive (the donations trickle in, fewer
	# other shoppers): a Thursday or Sunday two days after your last visit has 6-8 pieces worth taking
	var ts := float(thu_sun[0]) / maxf(1.0, thu_sun[1])
	print("spaced Thursday / Sunday: %.1f pieces worth taking (2x+, $6+ in it)" % ts)
	check(ts >= 6.0 and ts <= 10.0, "a spaced Thursday or Sunday trip finds 6-8 pieces worth taking (%.1f)" % ts)
	fresh()
	VR.record_visit("thrift", 8)
	check(not VR.picked_over("thrift", 9), "new racks are never picked over, even the day after a visit")
	check(str(VR.status("thrift", 9).kind) == "rack" and str(VR.status("thrift", 9).badge) == "NEW RACKS TODAY", "the rhythm says so: new racks")
	# the day planner agrees with the map's ribbon, on day 1 too
	var pl = load("res://scenes/hub/planner.gd").new()
	fresh()
	for d in [1, 9]:
		GameState.day = d
		eq(str(VR.status("thrift", d).badge), "NEW RACKS TODAY", "day %d: the map says new racks today" % d)
		eq(str(pl.rhythm_note().get("text", "")), "New racks at Second Chances today", "day %d: the planner says so too" % d)
	GameState.day = 1
	VR.record_visit("thrift", 1)
	eq(str(pl.rhythm_note().get("text", "")), "New racks at Second Chances tomorrow", "day 1, once you've been: the next racks")
	pl.free()
	fresh()
	VR.record_visit("thrift", 8)
	VR.record_visit("thrift", 9)
	GameState.day = 10
	check(str(VR.status("thrift", 10).badge) == "PICKED OVER", "...and picked over the day after")
	check(TData.rhythm_line("picked", 10, RandomNumberGenerator.new()).size() == 2, "Ike has a line for a picked-over floor")
	check(str(TData.rhythm_line("picked", 10, RandomNumberGenerator.new())[0]).contains("Friday"), "...that says when the new racks go out")

	# --- spacing pays: a daily thrift habit vs rack days + a spaced trip ---------------------------------
	var daily := sim_plan(func(d): return true)
	var spaced := sim_plan(func(d): return VR.is_rack_day(d))
	var every3 := sim_plan(func(d): return d % 3 == 0)
	print("weeks 2-5 thrift: daily %d trips $%d margin ($%d/trip, %d jackpots); rack days %d trips $%d ($%d/trip, %d jackpots); every 3rd day %d trips $%d ($%d/trip, %d jackpots)" % [
		daily.trips, daily.margin, daily.margin / daily.trips, daily.jack, spaced.trips, spaced.margin, spaced.margin / spaced.trips, spaced.jack,
		every3.trips, every3.margin, every3.margin / every3.trips, every3.jack])
	check(float(spaced.margin) / spaced.trips > float(daily.margin) / daily.trips * 1.5, "a rack-day trip is worth far more than a daily one")
	check(float(every3.margin) / every3.trips > float(daily.margin) / daily.trips * 1.3, "spaced trips beat daily ones per trip")
	check(daily.margin < spaced.margin * 1.6, "going every day doesn't pay much more than going on rack days, for 3.5x the trips")

	# --- jackpot cadence ------------------------------------------------------------------------------------
	fresh()
	var wk1 := 0
	var wk1_trips := 0
	var late_hits: Array = []
	for d in range(1, 29):
		GameState.day = d
		GameState.minute = 540
		var picked := VR.picked_over("thrift", d)
		GameState.begin_trip("thrift")
		var hit := GameState.jackpot_at("thrift", d)
		if d <= 7:
			wk1 += 1 if hit else 0
			wk1_trips += 1
		else:
			if picked:
				check(not hit, "never a jackpot on a picked-over floor (day %d)" % d)
			if VR.is_rack_day(d):
				check(hit, "a rack day hides a sleeper (day %d)" % d)
			if hit:
				late_hits.append(d)
	print("week one daily: %d jackpots in %d trips; weeks 2-4 daily: %s" % [wk1, wk1_trips, str(late_hits)])
	check(wk1 >= 5, "week one is generous: a daily thrift habit still finds 5+ sleepers (%d)" % wk1)
	eq(late_hits.size(), 6, "after week one, a daily habit gets only the rack days' sleepers")
	fresh()
	var hits := 0
	for d in [9, 13, 17, 21, 25]:   # every 4th day: well spaced
		GameState.day = d
		GameState.begin_trip("thrift")
		hits += 1 if GameState.jackpot_at("thrift", d) else 0
	eq(hits, 3, "well-spaced trips: rack days, and every other trip between (%d of 5)" % hits)
	fresh()
	hits = 0
	for d in [10, 12, 14, 16, 18, 20]:   # every other day
		GameState.day = d
		GameState.begin_trip("thrift")
		hits += 1 if GameState.jackpot_at("thrift", d) else 0
	check(hits >= 3 and hits <= 4, "every other day: a sleeper on rack days and every other trip between (%d of 6)" % hits)
	# week one: the very first trip always pays
	fresh()
	GameState.begin_trip("thrift")
	check(GameState.jackpot_at("thrift", 1), "the first ever thrift trip hides a sleeper")
	var jfound := false
	for st in TData.STATIONS:
		for e in TData.stock(1)[st]:
			jfound = jfound or bool(e.get("jackpot", false))
	check(jfound, "...and it's on the floor")

	# --- rw5 round 2: one sleeper per venue per day ---------------------------------------------------------
	# a Swapline sleeper this morning doesn't use up the thrift's rack-day sleeper (and the other way round)
	fresh()
	GameState.day = 9   # Tuesday: new racks
	GameState.minute = 8 * 60 + 30
	GameState.begin_trip("online")
	check(GameState.jackpot_at("online", 9, VR.wave_now()), "test set-up: the phone's first look at a wave finds a sleeper")
	GameState.minute = 10 * 60
	GameState.begin_trip("thrift")
	check(GameState.jackpot_at("thrift", 9), "...and the rack day still plants the thrift's own sleeper")
	check(GameState.jackpot_at("online", 9, VR.wave_key(9, 8 * 60 + 30)), "...without taking the Swapline one away")
	var jk := false
	for st in TData.STATIONS:
		for e in TData.floor_now()[st]:
			jk = jk or bool(e.get("jackpot", false))
	check(jk, "...and it's on the floor")
	# a sleeper you leave on the floor stays one (until somebody buys it)
	fresh()
	GameState.day = 9
	GameState.begin_trip("thrift")
	var sleeper_e := {}
	for st in TData.STATIONS:
		for e in TData.floor_now()[st]:
			if bool(e.get("jackpot", false)):
				sleeper_e = e
	check(not sleeper_e.is_empty(), "test set-up: Tuesday's rack hides a sleeper")
	var kept_days := 0
	var reverted := false
	for dd in [10, 11]:
		GameState.day = dd
		for st in TData.STATIONS:
			for e in TData.stock(dd)[st]:
				if str(e.key) == str(sleeper_e.get("key", "")):
					kept_days += 1
					if str(e.inst.id) != str(sleeper_e.inst.id) or not bool(e.sleeper):
						reverted = true
	check(not reverted, "a sleeper left on the floor doesn't turn back into junk the next day")
	# over many trips: whenever a sleeper you left is still on the floor on a later day of the same racks,
	# it's the same sleeper (the pickers who follow you in the next day usually find it first)
	var present_n := 0
	var same_n := 0
	var tries := 0
	for jd0 in [12, 14, 16, 19, 21, 23, 26, 28, 30, 33, 35, 37, 40, 42, 44, 47]:
		fresh()
		GameState.day = jd0
		VR.record_visit("thrift", jd0 - 3)
		GameState.begin_trip("thrift")
		var sk := ""
		var sid := ""
		for st in TData.STATIONS:
			for e in TData.floor_now()[st]:
				if bool(e.get("jackpot", false)):
					sk = str(e.key)
					sid = str(e.inst.id)
		if sk == "":
			continue
		tries += 1
		# (you don't go back the next day: the floor isn't picked over, only the other shoppers browse)
		for dd in [jd0 + 2, jd0 + 3]:
			if VR.rack_day(dd) != VR.rack_day(jd0):
				break
			GameState.day = dd
			for st in TData.STATIONS:
				for e in TData.stock(dd)[st]:
					if str(e.key) == sk:
						present_n += 1
						if str(e.inst.id) == sid and bool(e.sleeper) and bool(e.get("jackpot", false)):
							same_n += 1
	print("a sleeper left on the floor: %d trips found one; on a later day it was still out %d times, the same sleeper %d" % [tries, present_n, same_n])
	check(tries >= 10, "test set-up: rack days and spaced trips find sleepers (%d)" % tries)
	check(present_n >= 1 and same_n == present_n, "a sleeper left on the floor stays that sleeper on later days (%d of %d)" % [same_n, present_n])
	# front-door donations: now and then a better piece, but Linda never gives one away
	var good_n := 0
	var trickle_sleepers := 0
	var trickle_n := 0
	for dd in range(8, 64):
		if VR.is_rack_day(dd):
			continue
		var outd := {"shelves": [], "rack": [], "bin": []}
		TData._trickle(dd, outd, [])
		for st in TData.STATIONS:
			for e in outd[st]:
				trickle_n += 1
				if int(ItemDB.get_def(str(e.inst.id)).get("rarity", 1)) >= 3:
					good_n += 1
				if bool(e.sleeper):
					trickle_sleepers += 1
	print("donations: %d pieces, %d scarce, %d sleepers" % [trickle_n, good_n, trickle_sleepers])
	check(trickle_n >= TData.TRICKLE * 30, "%d donations a day between the racks (%d)" % [TData.TRICKLE, trickle_n])
	check(good_n * 100 >= trickle_n * 8 and good_n * 100 <= trickle_n * 25, "about one donation in seven is a better piece (%d of %d)" % [good_n, trickle_n])
	eq(trickle_sleepers, 0, "a donation is never a sleeper")
	# Ike on a picked-over floor you were on yesterday: no blaming the early birds for what you bought
	for k in 8:
		var rr := RandomNumberGenerator.new()
		rr.seed = k
		var ln := str(TData.rhythm_line("picked", 10, rr)[0])
		check(not ln.contains("cleaned me out"), "Ike's picked-over line knows you were in yesterday (%s)" % ln)

	# --- determinism -----------------------------------------------------------------------------------------
	fresh()
	GameState.day = 17
	VR.record_visit("thrift", 16)
	var k1 := keys_of(TData.stock(17))
	var k2 := keys_of(TData.stock(17))
	eq(k1, k2, "the same floor every time you look")
	fresh()
	GameState.day = 17
	VR.record_visit("thrift", 16)
	eq(keys_of(TData.stock(17)), k1, "...and in a new game with the same visits")

	# --- save / load -----------------------------------------------------------------------------------------
	fresh()
	GameState.day = 16
	GameState.begin_trip("thrift")
	var b16 := TData.floor_now()
	TData.take(b16.bin[0])
	GameState.day = 17
	var before := keys_of(TData.floor_now())
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "the save loads")
	check(VR.visited_on("thrift", 16), "visits survive save/load")
	check(VR.picked_over("thrift", 17), "...so a picked-over floor stays picked over")
	eq(keys_of(TData.floor_now()), before, "...and the floor is the same after loading")
	GameState.begin_trip("thrift")
	check(VR.visited_on("thrift", 17) and VR.visits("thrift").size() == 2, "a loaded save keeps recording visits")
	# an old save: no venue_log
	var f := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.READ)
	var raw: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	raw.erase("venue_log")
	var wf := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	wf.store_string(JSON.stringify(raw))
	wf.close()
	GameState.new_game()
	check(GameState.load_game(7), "a save from before rw5 loads")
	check(not VR.picked_over("thrift", GameState.day), "...with nothing picked over")
	check(TData.floor_count(GameState.day) > 5, "...and a floor to walk")
	GameState.begin_trip("thrift")
	check(VR.visited_on("thrift", GameState.day), "...and the rhythm starts from there")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

	# --- Swapline waves --------------------------------------------------------------------------------------
	fresh()
	GameState.day = 10   # Wednesday
	GameState.minute = 9 * 60
	var morning := ids(SData.listings(10))
	GameState.minute = 16 * 60
	eq(ids(SData.listings(10)), morning, "Swapline: a weekday shows last night's listings until the evening")
	GameState.minute = 18 * 60
	var evening := ids(SData.listings(10))
	check(evening != morning, "...and a new batch from 5 PM")
	GameState.day = 11
	GameState.minute = 9 * 60
	eq(ids(SData.listings(11)), evening, "...which is still the feed next morning")
	GameState.day = 13   # Saturday
	GameState.minute = 9 * 60
	var sat_m := ids(SData.listings(13))
	GameState.day = 12
	GameState.minute = 19 * 60
	check(sat_m != ids(SData.listings(12)), "weekends get a morning batch too")
	fresh()
	GameState.day = 10
	GameState.minute = 18 * 60
	GameState.begin_trip("online")
	check(GameState.jackpot_at("online", 10, VR.wave_now()), "a fresh Swapline wave can hide a sleeper (first look)")
	var jl := false
	for l in SData.listings(10):
		jl = jl or bool(l.inst.get("jackpot", false))
	check(jl, "...listed by a clueless seller")
	check(not VR.wave_unseen(), "...and the wave is now seen")
	GameState.day = 11
	GameState.minute = 9 * 60
	var j0 := int(GameState.stats.get("jackpots", 0))
	GameState.begin_trip("online")
	eq(int(GameState.stats.get("jackpots", 0)), j0, "looking at the same wave again finds nothing new")
	check(str(VR.status("online").kind) == "seen", "...and the hub says nothing's new yet")

	# --- June: weekly, on Mondays ------------------------------------------------------------------------------
	fresh()
	eq(AData.cycle(8), AData.cycle(14), "Albright's keeps the same stock Monday to Sunday")
	check(AData.cycle(15) != AData.cycle(14), "...and turns it over on Monday")
	GameState.day = 9
	var a9 := june_keys(9)
	GameState.day = 10
	eq(june_keys(10), a9, "the shop on Wednesday is Tuesday's")
	GameState.day = 12
	eq(june_keys(12, ["vitrine", "wall"]), june_keys(9, ["vitrine", "wall"]), "the vitrine and the wall on Friday are Tuesday's")
	# rw5 round 2: Thursday's top-up: 3-4 new pieces in the case and on the floor, the back room re-looked
	GameState.day = 11
	var thu := june_keys(11)
	var new_front := 0
	var new_back := 0
	for k in thu:
		if not a9.has(k):
			if str(k).begins_with("back"):
				new_back += 1
			else:
				new_front += 1
			check(str(k).begins_with("case") or str(k).begins_with("floor") or str(k).begins_with("back"), "the top-up is in the case, on the floor or in the back room (%s)" % k)
	check(new_front >= 3 and new_front <= 4, "Thursday: June tops up the case and the floor with 3-4 new pieces (%d)" % new_front)
	check(new_back <= 1, "...and has another look in the back room (%d new)" % new_back)
	eq(june_keys(12), thu, "Friday's shop is Thursday's")
	check(VR.june_topup_today(11) and not VR.june_topup_today(12), "the hub knows Thursday is top-up day")
	check(str(VR.status("antique", 11).badge) == "TOP-UP TODAY", "the map says so")
	# the top-up brings the back room's Larkspur odds back to about twice a week (one chance in two)
	var lark := 0
	for c in range(0, 40):
		var dd := c * 7 + 4   # each week's Thursday
		GameState.day = dd
		for e in AData.stock(dd).back:
			if str(e.key).contains("t_") and str(ItemDB.get_def(str(e.inst.id)).get("set_id", "")) == "larkspur":
				lark += 1
	print("Thursday back room: a Larkspur piece in %d of 40 weeks" % lark)
	check(lark >= 8 and lark <= 32, "Thursday's back-room look turns up Larkspur in some weeks (%d of 40)" % lark)
	check(VR.june_new_today(15) and not VR.june_new_today(16), "the hub knows Monday is June's new-stock day")
	# not an every-day source: the same week's shop has less to offer each day you go back
	june_week()

func ids(ls: Array) -> Array:
	var out: Array = []
	for l in ls:
		out.append(str(l.id))
	return out

func june_keys(d: int, only: Array = []) -> Array:
	var out: Array = []
	var stk := AData.stock(d)
	for k in stk:
		if not only.is_empty() and not only.has(k):
			continue
		for e in stk[k]:
			out.append(str(e.key))
	out.sort()
	return out

## A June habit: every day of week 3, buy the two best deals (value over a haggled price) on show.
func june_week() -> void:
	fresh()
	var bought: Array = []
	var per_day: Array = []
	for d in range(15, 22):
		GameState.day = d
		var stk := AData.stock(d)
		var best: Array = []
		for k in stk:
			if k == "back":
				continue
			for e in stk[k]:
				if bought.has(str(e.key)):
					continue
				var pay := int(round(float(e.price) * lerpf(AData.floor_frac(0), 1.0, 0.4)))
				var mv := ItemDB.market_value(e.inst)
				if mv >= pay * 1.15:
					best.append([mv - pay, e])
		best.sort_custom(func(a, b): return a[0] > b[0])
		var m := 0
		for c in best.slice(0, 2):
			bought.append(str(c[1].key))
			m += int(c[0])
		per_day.append(m)
	print("June every day of a week, margin per visit: ", per_day)
	var first2 := int(per_day[0]) + int(per_day[1])
	var last2 := int(per_day[5]) + int(per_day[6])
	check(last2 < first2 * 0.5, "June's isn't an every-day source: the week's last visits find far less ($%d vs $%d)" % [last2, first2])

func sim_plan(go: Callable) -> Dictionary:
	fresh()
	var res := {"trips": 0, "margin": 0, "jack": 0}
	for d in range(8, 36):
		GameState.day = d
		GameState.minute = 540
		if not go.call(d):
			continue
		var t := trip()
		res.trips += 1
		res.margin += int(t.margin)
		res.jack += 1 if bool(t.jackpot) else 0
	return res
