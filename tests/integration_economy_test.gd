extends "res://tools/test_base.gd"
## Integration: a headless simulation of four in-game weeks of "typical" play, using the real venue
## stock / pricing scripts, the real booth customer & valuation rules and GameState's day loop + rent.
## Goal: rent should be challenging but achievable, and every source should have its own risk/reward
## (thrift = cheap & noisy, antique = safe & thin, estate = good but not free, Swapline = risky bargains,
## auction = blind, high variance). Prints a per-venue report.
##
## The simulated player is deliberately average: they judge value with noise (+-30%), can't see fakes
## unless they're obvious, clean what they buy, tag at their estimate (+10%), run one booth shift a day
## and keep a rent reserve.

const TData := preload("res://scenes/venues/thrift/thrift_data.gd")
const AntData := preload("res://scenes/venues/antique_store/antique_data.gd")
const EData := preload("res://scenes/venues/estate/estate_data.gd")
const SData := preload("res://scenes/venues/online/swap_data.gd")
const AuData := preload("res://scenes/venues/auction/auction_data.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")

var rng := RandomNumberGenerator.new()
var report := {}   # venue -> {spent, value, n, fakes}
var standouts := 0
## auction units won without a standout in them: [spent, value] (the standouts are the jackpot,
## checked on their own below; one lucky standout shouldn't fail the "units pay on average" check)
var plain_units := [0, 0]
var june_bought := {}
## rw5 round 2: booth pieces still on show when the day's shift closes
var eod_stock: Array = []
## Pieces the player takes home from one thrift floor at most (the typical player: 5)
var thrift_cap := 5
## rw5 round 2: minutes spent on sourcing trips (the routine comparison)
var sourcing_min := 0

func _note(src: String, paid: int, inst: Dictionary) -> void:
	if not report.has(src):
		report[src] = {"spent": 0, "value": 0, "n": 0, "fakes": 0, "visits": 0}
	var r: Dictionary = report[src]
	r.spent += paid
	r.value += ItemDB.market_value(inst)
	r.n += 1
	if not bool(inst.get("authentic", true)):
		r.fakes += 1

## What our average player thinks a piece is worth: a fake reads as genuine half the time.
func perceived(inst: Dictionary) -> float:
	var g := inst.duplicate()
	if not bool(inst.get("authentic", true)) and rng.randf() < 0.5:
		g["authentic"] = true
	return float(ItemDB.market_value(g)) * rng.randf_range(0.7, 1.3)

func reserve() -> int:
	# keep enough for the coming rent, scaled by how close it is
	var r := GameState.rent_for_week(GameState.week())
	var d := GameState.days_until_rent()
	return int(r * clampf(1.0 - d / 7.0, 0.25, 1.0))

func budget() -> int:
	return maxi(0, GameState.money - reserve())

func acquire(inst: Dictionary, paid: int, src: String) -> void:
	if not GameState.spend(paid, "Sim: " + src):
		return
	inst["paid"] = paid
	inst["source"] = src
	inst.erase("ask_price")
	GameState.add_item(inst)
	_note(src, paid, inst)

func visit(src: String) -> void:
	var d0 := GameState.day
	var m0 := GameState.minute
	_visit(src)
	# (a trip that runs past closing counts up to closing)
	sourcing_min += (GameState.minute if GameState.day == d0 else GameState.DAY_END) - m0

func _visit(src: String) -> void:
	if not report.has(src):
		report[src] = {"spent": 0, "value": 0, "n": 0, "fakes": 0, "visits": 0}
	report[src].visits += 1
	var d := GameState.day
	GameState.begin_trip(src)   # the jackpot curve counts trips, exactly as VenueGate.note_trip does
	match src:
		"thrift":
			GameState.advance_time(30 + 90)
			var deal := TData.deal_for_day(d)
			var stk: Dictionary = TData.floor_now()
			var cands: Array = []
			for st in ["shelves", "rack", "bin"]:
				for e in stk[st]:
					var p := TData.effective_price(e, deal)
					var pv := perceived(e.inst)
					if pv >= p * 2.2 and pv >= 8:
						cands.append([pv / maxf(1.0, p), e, p])
			cands.sort_custom(func(a, b): return a[0] > b[0])
			for c in cands.slice(0, thrift_cap):
				if int(c[2]) <= budget():
					acquire(c[1].inst, int(c[2]), "thrift")
					TData.take(c[1])
		"antique":
			GameState.advance_time(30 + 60)
			var stk: Dictionary = AntData.stock(d)
			var best: Array = []
			for k in stk:
				for e in stk[k]:
					if june_bought.has(str(e.key)):
						continue   # rw5: June's shop turns over weekly; what you bought is gone
					var pv := perceived(e.inst)
					var pay := int(round(float(e.price) * lerpf(AntData.floor_frac(GameState.rel("june")), 1.0, 0.4)))
					if pv >= pay * 1.15:
						best.append([pv - pay, e, pay])
			best.sort_custom(func(a, b): return a[0] > b[0])
			for c in best.slice(0, 2):
				if int(c[2]) <= budget():
					acquire(c[1].inst, int(c[2]), "antique")
					june_bought[str(c[1].key)] = true
		"estate":
			GameState.advance_time(60 + 120)
			var fam := EData.family_for_day(d)
			var stk: Dictionary = EData.stock(d, fam)
			var cands: Array = []
			for e in stk.all:
				var pv := perceived(e.inst)
				if pv >= float(e.price) * 1.3:
					cands.append([pv / float(e.price), e])
			cands.sort_custom(func(a, b): return a[0] > b[0])
			var basket: Array = []
			for c in cands.slice(0, 5):
				basket.append(c[1])
			while not basket.is_empty():
				# haggle lands a little above Marisol's floor
				var pay := int(lerpf(EData.basket_floor(basket), EData.basket_ask(basket), 0.35))
				if pay <= budget():
					var tot_tag := 0
					for e in basket:
						tot_tag += int(e.price)
					for e in basket:
						acquire(e.inst, int(round(pay * float(e.price) / float(maxi(1, tot_tag)))), "estate")
					break
				basket.pop_back()
		"online":
			var ls: Array = SData.listings(d)
			var bought := 0
			for l in ls:
				if bought >= 2:
					break
				var inst: Dictionary = l.inst
				var pv := perceived(inst)
				var pay := int(lerpf(SData.floor_price(l), int(l.price), 0.3))
				if pv >= pay * 1.4 and pay <= budget():
					GameState.advance_time(45 + 20)
					if str(l.persona) == "flaky" and rng.randf() < 0.35:
						continue   # ghosted / no-show
					if str(l.persona) == "scammer" and rng.randf() < 0.5:
						continue   # spotted the scam, walked away
					acquire(inst, pay, "online")
					bought += 1
		"auction":
			GameState.advance_time(60 + 120)
			var day_d: Dictionary = AuData.make_day(d)
			var bid_left := budget()
			for u in day_d.units:
				var tv := float(u.get("visible_value", u.true_value))
				# the strongest rival's ceiling (as bid_view.gd works it out)
				var top := 0.0
				for id in day_d.rivals:
					var rd: Dictionary = AuData.RIVALS[id]
					var like := 1.15 if (rd.likes as Array).has(u.theme) else 0.85
					top = maxf(top, minf(tv * rng.randf_range(0.38, 0.64) * like, float(rd.budget)))
				var win := AuData.nice(top) + AuData.increment(AuData.nice(top))
				# the player only sees the doorway: their read of the unit is very noisy
				var guess := tv * rng.randf_range(0.5, 1.4)
				tv = float(u.true_value)
				if win <= guess * 0.6 and win <= bid_left:
					GameState.spend(win, "Sim: auction unit")
					var share := float(win) / maxf(1.0, tv)
					var has_so := false
					for it in u.items:
						if bool(it.get("standout", false)):
							standouts += 1
							has_so = true
					for it in u.items:
						var p := int(round(ItemDB.market_value(it) * share))
						it["paid"] = p
						it["source"] = "auction"
						GameState.add_item(it)
						_note("auction", p, it)
						if not has_so:
							plain_units[0] += p
							plain_units[1] += ItemDB.market_value(it)
					bid_left -= win
					break

## The workshop: clean everything grimy, repair the worst damage (time, not money).
func workshop() -> void:
	var n := 0
	for it in GameState.inventory:
		if n >= 4:
			break
		if int(it.get("dirt", 0)) > 25:
			it["dirt"] = rng.randi_range(4, 12)
			it["cleaned"] = true
			n += 1
		elif int(it.get("condition", 100)) < 60 and not bool(it.get("repaired", false)):
			it["condition"] = mini(95, int(it.condition) + rng.randi_range(12, 25))
			it["repaired"] = true
			n += 1
	GameState.advance_time(30 * n)

## Stock the booth (best free slot for each piece), tag at the player's estimate +10%.
func stock_booth() -> void:
	BL.ensure_booth()
	for it in GameState.inventory:
		if BL.slot_of(str(it.uid)) >= 0 or GameState.is_on_bench(str(it.uid)):
			continue
		var s := BL.best_free_slot(it)
		if s < 0:
			continue
		if not it.has("est"):
			it["est"] = perceived(it)
		it["ask_price"] = maxi(3, BL.nice(float(it.est) * 1.1))
		GameState.booth[s] = str(it.uid)

## One afternoon shift with the real customers: pick, valuation, haggle to their limit. (`hold`:
## minutes the player stays behind the counter.)
func shift(hold: int = 240) -> Dictionary:
	var ap := int(BL.appeal().score)
	var visitors: Array = BL.shift_visitors(rng, ap)
	var sold := 0
	var take := 0
	for cid in visitors:
		var u := BL.pick_item(str(cid), rng, ap)
		if u == "":
			continue
		var it := GameState.get_item(u)
		var val := BL.valuation(str(cid), it, ap)
		var ask := BL.ask_of(it)
		var price := 0
		if ask <= int(val.max):
			price = ask
		elif int(val.max) >= int(ask * 0.8):
			price = BL.round_offer(float(val.max) * 0.97)
		if price > 0:
			BL.record_sale(str(cid), it, price)
			sold += 1
			take += price
		else:
			# a priced-out piece gets marked down a notch for tomorrow
			it["ask_price"] = maxi(3, BL.nice(float(ask) * 0.92))
	GameState.advance_time(hold)
	return {"sold": sold, "take": take, "visitors": visitors.size(), "appeal": ap}

## rw6 round 2: extra seeds for the bounds that one seed's dice decided (week-4 growth, the routine
## comparison): each its own dice and its own run of weekly trends.
const EXTRA_SEEDS := [1, 2, 3, 4, 5]

## Four weeks of the typical player from a new game with dice `sd` (0 = the main run: the harness's
## market seed). Returns the money at the end of each week; `log` gets a line per day.
func season(sd: int, log: Array) -> Array:
	GameState.new_game()
	rng.seed = 20261129 + sd
	if sd != 0:
		GameState.market = {"seed": 20261217 + sd * 7919}
	june_bought = {}
	eod_stock = []
	var weekly_money := []
	for day in range(1, 29):
		var wd := GameState.weekday_index()
		var src := ""
		if wd in [4, 5] and (wd == 4 or rng.randf() < 0.5):
			src = "estate"
		elif wd in [2, 5]:
			src = "auction"
		else:
			src = ["thrift", "online", "antique", "thrift", "online"][day % 5]
		if budget() > 30:
			visit(src)
		workshop()
		stock_booth()
		var sh := shift()
		var left_on_show := BL.booth_uids().size()
		eod_stock.append(left_on_show)
		log.append("day %2d %-8s money %5d  sold %d for %4d (%d visitors, appeal %d, %d items held, %d left on show)" % [day, src, GameState.money, sh.sold, sh.take, sh.visitors, sh.appeal, GameState.inventory.size(), left_on_show])
		GameState.end_day()
		if day % 7 == 0:
			weekly_money.append(GameState.money)
		if GameState.flag("game_over"):
			break
	return weekly_money

func run() -> void:
	var log := []
	var weekly_money := season(0, log)
	for l in log:
		print(l)
	print("money at the end of each week: ", weekly_money)
	for k in report:
		var r: Dictionary = report[k]
		print("%-8s visits %d  bought %2d  spent %5d  market value %5d  ratio %.2f  fakes %d" % [k, r.visits, r.n, r.spent, r.value, float(r.value) / maxf(1.0, r.spent), r.fakes])
	var paid := 0
	for r in GameState.rent_log:
		if bool(r.get("paid", false)):
			paid += 1
	check(GameState.flag("game_over") != true, "the average player survives four weeks of rent")
	check(paid >= 3, "rent paid on time most weeks (%d of 4)" % paid)
	check(GameState.money < 12000, "but it's not a cakewalk: money stays modest after four weeks ($%d)" % GameState.money)
	# the jackpot curve: a guaranteed sleeper every 2-3 trips to the thrift / Swapline / estates
	var jtrips := 0
	for k in ["thrift", "online", "estate"]:
		if report.has(k):
			jtrips += int(report[k].visits)
	print("jackpots offered: %d over %d thrift/Swapline/estate trips; auction standouts won: %d" % [int(GameState.stats.get("jackpots", 0)), jtrips, standouts])
	check(int(GameState.stats.get("jackpots", 0)) * 3 >= jtrips - 2, "a sleeper turns up at least every third trip")
	# storage units pay on average (contents ~1.5-2x the hammer), most finds are keepers, and about one
	# unit in four hides a standout
	if report.has("auction") and int(report.auction.n) > 0:
		var rau := float(report.auction.value) / float(maxi(1, report.auction.spent))
		if int(plain_units[0]) > 0:
			# judged on the ordinary units: a won standout is a jackpot on top (see the unit count below)
			rau = float(plain_units[1]) / float(plain_units[0])
		print("auction units without a standout: spent %d, market value %d, ratio %.2f" % [plain_units[0], plain_units[1], rau])
		check(rau > 1.4 and rau < 2.9, "auction units pay ~1.5-2x what they hammer for (%.2f)" % rau)
	var units := 0
	var so_units := 0
	var n_items := 0
	var n_junk := 0
	for d in range(3, 80, 7):
		for u in AuData.make_day(d).units:
			units += 1
			if bool(u.get("jackpot", false)):
				so_units += 1
			for it in u.items:
				n_items += 1
				if AuData.is_junk(it):
					n_junk += 1
	print("auction units: %d, with a standout: %d, junk %d of %d finds" % [units, so_units, n_junk, n_items])
	check(so_units * 6 >= units and so_units * 2 <= units, "about one unit in four hides a standout (%d of %d)" % [so_units, units])
	check(n_junk * 2 < n_items, "most auction finds are worth carrying home (%d junk of %d)" % [n_junk, n_items])
	# venue identities (value bought per dollar)
	if report.has("antique") and int(report.antique.n) > 0:
		var ra := float(report.antique.value) / float(report.antique.spent)
		check(ra > 1.5 and ra < 2.3, "the antique store is the safe premium flip, ~1.6-2x (%.2f)" % ra)
	if report.has("estate") and int(report.estate.n) > 0:
		var re := float(report.estate.value) / float(report.estate.spent)
		check(re > 1.1 and re < 2.6, "estate sales pay, but not absurdly (%.2f)" % re)
	if report.has("thrift") and int(report.thrift.n) > 0:
		check(float(report.thrift.spent) / float(report.thrift.n) < 40.0, "thrift buys are cheap")
	# the estate tag is now well above ItemDB's old 0.6 markup
	var fam := EData.family_for_day(5)
	var stk: Dictionary = EData.stock(5, fam)
	var tags := 0.0
	var mvs := 0.0
	for e in stk.all:
		if not bool(e.attached):
			tags += float(e.price)
			mvs += float(ItemDB.market_value(e.inst))
	check(tags / maxf(1.0, mvs) > 0.7, "Marisol tags near market (%.2f)" % (tags / maxf(1.0, mvs)))
	# takings grow with the booth's name: money keeps climbing past week 3 instead of levelling off.
	# rw6 round 2: averaged over six seeds (one seed's week 4 swung from +$216 to +$1,051 on a change of
	# Dot's dice alone). Measured: +$1,182 a week after rent (seeds from +$621 to +$2,105). Bound: +$500,
	# under the lowest seed and well under the mean: the name's slower growth and the rent ramp may take a
	# share, but the bank must still grow clearly in week 4.
	# 2026-12-22 (80 new items): 24 seeds, since six could swing the mean by $250 either way. Over the same 24 the
	# old catalogue measured +$388 and the new one +$543 (seeds from -$788 to +$1,801). Bound: +$250.
	var growth := [int(weekly_money[3]) - int(weekly_money[2]) if weekly_money.size() >= 4 else 0]
	for sd in range(101, 124):
		var wm := season(sd, [])
		growth.append(int(wm[3]) - int(wm[2]) if wm.size() >= 4 else -9999)
	var g_mean := 0.0
	for g in growth:
		g_mean += float(g) / float(growth.size())
	print("week 4 growth by seed: %s (mean %+.0f)" % [str(growth), g_mean])
	check(g_mean > 250.0, "week 4 still grows the bank (mean of %d seeds %+.0f, bound +$250)" % [growth.size(), g_mean])
	# --- rw5 round 2: a mixed, active routine vs a thrift-every-day habit ---------------------------------
	routines()

## The same average eye, three weeks, Dot minding whenever you're away, one evening shift (5-7):
##   mixed:  the venue rhythm. Mornings: new racks (Tue, Fri), a spaced thrift trip (Thu, Sun), June's new
##           stock (Mon), Gus's units (Wed), Marisol's sale (Sat). Over lunch: June's Thursday top-up,
##           Marisol's Friday sale, else last night's Swapline batch. After closing: the evening batch.
##   thrift: Second Chances every morning, picked over or not; nothing else.
## Checks (six seeds): the mixed player's booth still has 6+ pieces on show when the shift closes (supply
## outruns one shift's sales, so Dot sells real extra), and the rhythm gains clearly more than the daily
## habit for about the same return per sourcing hour.
func routines() -> void:
	var rows := {"mixed": [], "thrift": []}
	for sd in [0] + EXTRA_SEEDS:
		var one := routines_seed(sd)
		for r in one:
			rows[r].append(one[r])
	var res := {}
	for r in rows:
		var t := {"eod": 0.0, "gain": 0.0, "hours": 0.0, "over": false}
		for o in rows[r]:
			t.eod += float(o.eod) / float(rows[r].size())
			t.gain += float(o.gain) / float(rows[r].size())
			t.hours += float(o.hours) / float(rows[r].size())
			t.over = bool(t.over) or bool(o.over)
		res[r] = t
	print("routines, mean of %d seeds: mixed $%.0f over %.0f h ($%.0f/hour), %.1f on show; thrift $%.0f over %.0f h ($%.0f/hour)" % [rows.mixed.size(),
		res.mixed.gain, res.mixed.hours, res.mixed.gain / maxf(1.0, res.mixed.hours), res.mixed.eod, res.thrift.gain, res.thrift.hours, res.thrift.gain / maxf(1.0, res.thrift.hours)])
	check(not bool(res.mixed.over) and not bool(res.thrift.over), "both routines survive three weeks")
	check(float(res.mixed.eod) >= 6.0, "the mixed routine's booth still has 6+ pieces on show when the evening shift closes (%.1f)" % float(res.mixed.eod))
	var ph_m := float(res.mixed.gain) / maxf(1.0, res.mixed.hours)
	var ph_t := float(res.thrift.gain) / maxf(1.0, res.thrift.hours)
	# rw6 round 2: six seeds. Round 1's single seed read +55% per sourcing hour for the rhythm ($110 vs
	# $71); over six seeds the two are level per sourcing hour (measured $74 vs $80: thrift-every-day buys
	# 10 a trip and one evening shift sells out either way), and the rhythm gains +35% more in total
	# ($4,556 vs $3,381) for 20 more hours out. Per hour of ALL effort (shifts included), the old loop earns
	# a third of what the planner does (tests/rw6_loop_guardrails_test.gd). Bounds: the rhythm gains 20%+
	# more in total (measured -15pp) and isn't more than 15% worse per sourcing hour (measured 0.93x).
	check(float(res.mixed.gain) >= float(res.thrift.gain) * 1.2, "the venue rhythm gains clearly more than thrift-every-day with the same one shift ($%.0f vs $%.0f)" % [res.mixed.gain, res.thrift.gain])
	check(ph_m >= ph_t * 0.85, "...for about the same return per sourcing hour ($%.0f vs $%.0f)" % [ph_m, ph_t])

func routines_seed(sd: int) -> Dictionary:
	var DM = load("res://scenes/booth/dot_minder.gd")
	var res := {}
	for r in ["mixed", "thrift"]:
		GameState.new_game()
		rng.seed = 20261129 + sd
		if sd != 0:
			GameState.market = {"seed": 20261217 + sd * 7919}
		report = {}
		june_bought = {}
		eod_stock = []
		sourcing_min = 0
		thrift_cap = 10
		DM.set_on(true)
		var w0 := GameState.book_worth()
		for day in range(1, 22):
			var wd := GameState.weekday_index()
			GameState.minute = maxi(GameState.minute, 9 * 60)
			if r == "thrift":
				visit("thrift")
			else:
				# (a sensible player skips a trip with a stockroom already backed up)
				var am: String = ["antique", "thrift", "auction", "thrift", "thrift", "estate", "thrift"][wd]
				if backlog() <= 10:
					visit(am)
				workshop()
				var pm := "online"
				if wd == 3:
					pm = "antique"
				elif wd == 4:
					pm = "estate"
				if GameState.minute < 15 * 60 and backlog() <= 6:
					visit(pm)
			workshop()
			stock_booth()
			if GameState.minute < 17 * 60:
				GameState.advance_time(17 * 60 - GameState.minute)
			stock_booth()
			GameState.dot_catch_up(true)
			GameState.tending_booth = true
			shift(120)
			GameState.tending_booth = false
			DM.state()["upto"] = clampi(GameState.minute, GameState.DAY_START, GameState.DAY_END)
			eod_stock.append(BL.booth_uids().size())
			if r == "mixed" and backlog() <= 6 and GameState.minute <= 19 * 60 + 30:
				visit("online")
			GameState.end_day()
			DM.take_log()
			if GameState.flag("game_over"):
				break
		var tot := 0
		for n in eod_stock:
			tot += int(n)
		var gain := GameState.book_worth() - w0
		res[r] = {"eod": float(tot) / maxf(1.0, eod_stock.size()), "gain": gain, "hours": float(sourcing_min) / 60.0,
			"bought": _bought(), "dot": int(GameState.stats.get("dot_takings", 0)), "over": GameState.flag("game_over") == true}
		print("seed %d, %-6s routine: on show after the shift %.1f, worth gained $%d over %.0f sourcing hours ($%.0f/hour), bought %d, Dot sold $%d" % [
			sd, r, res[r].eod, gain, res[r].hours, float(gain) / maxf(1.0, res[r].hours), res[r].bought, res[r].dot])
	thrift_cap = 5
	return res

## Unsold pieces waiting in the stockroom.
func backlog() -> int:
	# (a full table of small things isn't a reason to keep shopping: past this many out, the rest counts as waiting)
	return GameState.inventory.size() - mini(BL.booth_uids().size(), GameState.booth_size + 7)

func _bought() -> int:
	var n := 0
	for k in report:
		n += int(report[k].n)
	return n
