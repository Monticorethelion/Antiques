extends RefCounted
## Rework step 6: one economy simulator for the whole-season tests (tests/integration_weeks_test.gd,
## tests/rw6_loop_guardrails_test.gd). Not a test itself. It plays GameState's real day loop with the
## real venue stock (thrift racks and floors, June's week, Swapline waves, Gus's units, Marisol's sales),
## the real booth customers and haggles, Dot minding the booth and rent, and counts the hours a routine
## actually spends doing things (sourcing, shifts, the workshop), so routines can be compared per hour.
##
##   var S := preload("res://tests/lib/econ_sim.gd").new()
##   var r := S.play("mixed", 21, 7)   # routine, days, seed -> {money, worth, weeks: [...], hours, ...}
##
## Routines (ROUTINES): the three integration players (naive, average, expert) and the guardrail set
## (old_loop, june_only, swap_only, dot_only, mixed). "expert" and "mixed" are the same planner.
## The eye decides how a player reads value: naive (the cheapest things), average (the notebook guide,
## +-30% by feel), expert (true value). Each step rolls its own dice from (seed, day, minute, step), so
## two routines meeting the same browser at the same hour see the same whims.

const BL := preload("res://scenes/booth/booth_logic.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const SA := preload("res://scenes/booth/stock_age.gd")
const RT := preload("res://scenes/booth/retag.gd")
const TData := preload("res://scenes/venues/thrift/thrift_data.gd")
const AntData := preload("res://scenes/venues/antique_store/antique_data.gd")
const VR := preload("res://scenes/hub/venue_rhythm.gd")
const SData := preload("res://scenes/venues/online/swap_data.gd")
const AuData := preload("res://scenes/venues/auction/auction_data.gd")
const EData := preload("res://scenes/venues/estate/estate_data.gd")

const ROUTINES := ["naive", "average", "expert", "old_loop", "june_only", "swap_only", "dot_only", "mixed", "planner_avg", "trip"]

var rng := RandomNumberGenerator.new()
var sim_seed := 99
var routine := "mixed"
## How the player reads value: "naive" | "average" | "expert".
var eye := "expert"
var clean := true
## Most pieces taken home from one thrift floor / from any other trip.
var thrift_cap := 8
var trip_cap := 9
## A sensible player stops buying with this many unsold pieces waiting in the stockroom.
var max_backlog := 10
## Keeps a reserve of this share of the next rent when buying.
var reserve := 0.5

# --- tallies ---------------------------------------------------------------------------------------
var hours := {"source": 0.0, "shift": 0.0, "workshop": 0.0}
var shift_takings := 0
var shift_sold := 0
## Browsers, pieces picked up, walk-outs over all your shifts.
var shift_vis := 0
var shift_picks := 0
var shift_walks := 0
var bought := 0
var spent := 0
var eod_stock := 0
var eod_days := 0
var weeks: Array = []
var bought_keys: Dictionary = {}
## Your shifts' sales by where the piece came from: {src: [n, takings, profit]} (diagnostics).
var by_src: Dictionary = {}
var _week_mark := {}

# =============================================================================================
func dice(step: String) -> void:
	rng.seed = hash("%d|%d|%d|%s" % [sim_seed, GameState.day, GameState.minute, step])

## Moves the clock `m` minutes, booked as `kind` ("source", "shift", "workshop" or "" for idle).
func go(m: int, kind: String = "") -> void:
	if m <= 0:
		return
	GameState.advance_time(m)
	if kind != "":
		hours[kind] = float(hours[kind]) + float(m) / 60.0

func wait_until(at: int) -> void:
	if GameState.minute < at:
		go(at - GameState.minute)

func backlog() -> int:
	return GameState.inventory.size() - BL.booth_uids().size()

func full() -> bool:
	return backlog() >= max_backlog

func can_pay(p: int) -> bool:
	return GameState.money - p >= GameState.next_rent() * reserve

## What this player thinks a piece is worth (expert: true value cleaned up; average: the guide by feel).
func value_of(inst: Dictionary) -> float:
	if eye == "expert":
		var c: Dictionary = inst.duplicate()
		if clean:
			c["dirt"] = mini(int(c.get("dirt", 0)), 8)
		return float(ItemDB.market_value(c))
	return float(BL.known_value(inst).value) * rng.randf_range(0.75, 1.3)

func take_home(inst0: Dictionary, paid: int, why: String) -> void:
	GameState.spend(paid, why)
	spent += paid
	bought += 1
	var inst: Dictionary = inst0.duplicate(true)
	inst["paid"] = paid
	inst["sim_src"] = why
	GameState.add_item(inst)

# =============================================================================================
# Venues
# =============================================================================================
## Second Chances: drive, walk the floor, drive back.
func thrift(skip_picked: bool = true) -> bool:
	var d := GameState.day
	if skip_picked and VR.picked_over("thrift", d):
		return false
	dice("thrift")
	GameState.begin_trip("thrift")
	go(30 + 45, "source")
	var deal := TData.deal_for_day(d)
	var stk: Dictionary = TData.floor_now()
	var ents: Array = []
	for st in ["shelves", "rack", "bin"]:
		for e in stk[st]:
			ents.append(e)
	var picks: Array = []
	if eye == "naive":
		ents.sort_custom(func(a, b): return int(a.price) < int(b.price))
		picks = ents.slice(0, 3)
	elif not full():
		var sc: Array = []
		for e in ents:
			var p := TData.effective_price(e, deal)
			var v := value_of(e.inst)
			if v >= p * 1.8 and v - p >= 6:
				sc.append([v / p, e])
		sc.sort_custom(func(a, b): return a[0] > b[0])
		for s in sc.slice(0, thrift_cap):
			picks.append(s[1])
	for e in picks:
		var p := TData.effective_price(e, deal)
		if not can_pay(p):
			break
		TData.take(e)
		take_home(e.inst, p, "Bought at thrift")
	go(30, "source")
	return true

## Albright's: June's best deals (what you've bought off her week stays bought).
func antique(cap: int = -1) -> void:
	dice("antique")
	GameState.begin_trip("antique")
	go(30 + 60, "source")
	if not full():
		var stk: Dictionary = AntData.stock(GameState.day)
		var best: Array = []
		for k in stk:
			for e in stk[k]:
				if bought_keys.has("a:" + str(e.key)):
					continue
				var v := value_of(e.inst)
				var pay := int(round(float(e.price) * lerpf(AntData.floor_frac(GameState.rel("june")), 1.0, 0.4)))
				if v >= pay * 1.3:
					best.append([v - pay, e, pay])
		best.sort_custom(func(a, b): return a[0] > b[0])
		for c in best.slice(0, trip_cap if cap < 0 else cap):
			if not can_pay(int(c[2])):
				break
			bought_keys["a:" + str(c[1].key)] = true
			take_home(c[1].inst, int(c[2]), "Bought at Albright's")
	go(30, "source")

## Swapline: pickups from the latest batch (walks from scammers; a flaky seller sometimes no-shows).
## Looking costs a quarter hour; each pickup its drive.
func swapline(cap: int = -1) -> void:
	dice("swapline")
	GameState.begin_trip("online")
	go(15, "source")
	if full():
		return
	var n := 0
	for l in SData.listings(GameState.day):
		if n >= (trip_cap if cap < 0 else cap):
			break
		if str(l.persona) == "scammer" or bought_keys.has("s:" + str(l.id)):
			continue
		var pay := int(lerpf(SData.floor_price(l), int(l.price), 0.3))
		var v := value_of(l.inst)
		if v < pay * 1.3 or not can_pay(pay):
			continue
		bought_keys["s:" + str(l.id)] = true
		go(SData.PICKUP_MIN, "source")
		if str(l.persona) == "flaky" and rng.randf() < 0.35:
			continue
		take_home(l.inst, pay, "Swapline pickup")
		n += 1

## Gus's storage auction (Wed, Sat): one unit, when the read of the doorway says it pays.
func auction() -> void:
	dice("auction")
	GameState.begin_trip("auction")
	go(60 + 120, "source")
	if full():
		return
	var day_d: Dictionary = AuData.make_day(GameState.day)
	for u in day_d.units:
		var tv := float(u.get("visible_value", u.true_value))
		var top := 0.0
		for id in day_d.rivals:
			var rd: Dictionary = AuData.RIVALS[id]
			var like := 1.15 if (rd.likes as Array).has(u.theme) else 0.85
			top = maxf(top, minf(tv * rng.randf_range(0.38, 0.64) * like, float(rd.budget)))
		var win := AuData.nice(top) + AuData.increment(AuData.nice(top))
		var guess := tv * rng.randf_range(0.8, 1.2)
		if win > guess * 0.65 or not can_pay(win):
			continue
		GameState.spend(win, "Won a storage unit")
		spent += win
		var share := float(win) / maxf(1.0, float(u.true_value))
		for it in u.items:
			# what's worth carrying home goes on the truck; the rest goes to the dump
			if value_of(it) < 12.0:
				continue
			var inst: Dictionary = it.duplicate(true)
			inst["paid"] = int(round(ItemDB.market_value(inst) * share))
			inst["source"] = "auction"
			GameState.add_item(inst)
			bought += 1
		break

## Marisol's estate sale (Fri, Sat): a basket of the best deals, haggled a little above her floor.
func estate() -> void:
	dice("estate")
	GameState.begin_trip("estate")
	go(60 + 90, "source")
	if full():
		return
	var d := GameState.day
	var stk: Dictionary = EData.stock(d, EData.family_for_day(d))
	var cands: Array = []
	for e in stk.all:
		if bool(e.attached) or bought_keys.has("e:%d:%s" % [d, str(e.get("key", e.inst.get("uid", "")))]):
			continue
		var v := value_of(e.inst)
		if v >= float(e.price) * 1.3:
			cands.append([v / float(e.price), e])
	cands.sort_custom(func(a, b): return a[0] > b[0])
	var basket: Array = []
	for c in cands.slice(0, trip_cap + 1):
		basket.append(c[1])
	while not basket.is_empty():
		var pay := int(lerpf(EData.basket_floor(basket), EData.basket_ask(basket), 0.3))
		if can_pay(pay):
			var tot := 0
			for e in basket:
				tot += int(e.price)
			GameState.spend(pay, "Bought at the estate sale")
			spent += pay
			for e in basket:
				bought_keys["e:%d:%s" % [d, str(e.get("key", e.inst.get("uid", "")))]] = true
				var inst: Dictionary = e.inst.duplicate(true)
				inst["paid"] = int(round(pay * float(e.price) / float(maxi(1, tot))))
				GameState.add_item(inst)
				bought += 1
			break
		basket.pop_back()

## The second trip of a planner's day: wherever the stock is fresh today (not `skip`).
func fresh_outing(skip: String) -> String:
	var wd := GameState.weekday_index()
	if skip != "antique" and (wd == 0 or wd == AntData.TOPUP_WEEKDAY):
		antique()
		return "antique"
	if skip != "auction" and GameState.venue_open("auction"):
		auction()
		return "auction"
	if skip != "estate" and GameState.venue_open("estate"):
		estate()
		return "estate"
	swapline()
	return "online"

# =============================================================================================
# The booth
# =============================================================================================
func workshop() -> void:
	if not clean:
		return
	var n := 0
	for it in GameState.inventory:
		if int(it.get("dirt", 0)) > 25 and n < 6:
			it["dirt"] = 8
			n += 1
	go(20 * n, "workshop")

## Fill the open spots, best value first, never a piece that would go back up stale.
func stock() -> void:
	BL.ensure_booth()
	var cand: Array = []
	for it in GameState.inventory:
		var u := str(it.uid)
		if BL.slot_of(u) >= 0 or BL.is_listed(u) or BL.on_bench(u) or bool(it.get("story", false)):
			continue
		if not SA.would_be_new(it) and int(it.get("was_shelved_day", -1)) >= 0 and SA.rest_left(it) > 0:
			continue
		cand.append([float(BL.known_value(it).value), it])
	cand.sort_custom(func(a, b): return a[0] > b[0])
	for c in cand:
		var it: Dictionary = c[1]
		var s := BL.best_free_slot(it)
		if s < 0:
			continue
		if int(it.get("ask_price", 0)) <= 0:
			BL.auto_tag(it)
		GameState.booth[s] = str(it.uid)

## Monday morning (re-tag for the week) and any morning (rest what's gone stale): the expert's chores.
func chores(retag: bool, rotate: bool) -> void:
	if retag and GameState.weekday_index() == 0:
		RT.apply_auto()
	if rotate:
		SA.rotate_stale()

## A two-hour shift starting now: the real browsers, haggled the way this player haggles.
func shift() -> void:
	dice("shift")
	GameState.dot_catch_up(true)
	GameState.tending_booth = true
	if BL.booth_uids().is_empty():
		go(BL.SHIFT_MINUTES, "shift")
		GameState.tending_booth = false
		return
	var ap := int(BL.appeal().score)
	var vis: Array = BL.shift_visitors(rng, ap)
	shift_vis += vis.size()
	for vi in vis.size():
		var cid = vis[vi]
		dice("shift%d" % vi)
		var u := BL.pick_item(str(cid), rng, ap)
		if u == "":
			continue
		shift_picks += 1
		var it := GameState.get_item(u)
		var neg := BL.neg_start(str(cid), it, ap, rng)
		var price := 0
		if str(neg.state) == "instant":
			price = int(neg.offer)
		elif int(neg.offer) >= int(neg.ask) * 0.85:
			price = int(neg.offer)
		else:
			var r := BL.neg_counter(neg, BL.round_offer(lerpf(float(neg.offer), float(neg.ask), 0.6)), rng)
			if str(r.result) != "walk":
				price = int(r.offer)
			else:
				shift_walks += 1
		if price > 0:
			var src := str(it.get("sim_src", it.get("source", "?")))
			if not by_src.has(src):
				by_src[src] = [0, 0, 0]
			by_src[src][0] += 1
			by_src[src][1] += price
			by_src[src][2] += price - int(it.get("paid", 0))
			BL.record_sale(str(cid), it, price)
			shift_takings += price
			shift_sold += 1
	go(mini(BL.SHIFT_MINUTES, GameState.DAY_END - GameState.minute), "shift")
	GameState.tending_booth = false
	if DM.is_on():
		DM.state()["upto"] = clampi(GameState.minute, GameState.DAY_START, GameState.DAY_END)

## A shift at `at` (minutes) if the day still has it.
func rush(at: int) -> void:
	wait_until(at)
	if GameState.minute + 60 > GameState.DAY_END:
		return
	stock()
	shift()

## The morning read of Dot's "While you were out" card: the average and the expert take her "Lower to
## $X" on a balked piece when it still covers what they paid (the naive player never reads it).
func read_ledger() -> void:
	var lg := DM.take_log()
	if eye == "naive" or lg.is_empty():
		return
	for wk in lg.get("walkouts", []):
		var it := GameState.get_item(str(wk.get("uid", "")))
		if it.is_empty() or BL.slot_of(str(it.uid)) < 0:
			continue
		var x := int(wk.get("offer", 0))
		if x >= int(it.get("paid", 0)) and x < BL.ask_of(it):
			var was := BL.ask_of(it)
			it["ask_price"] = x
			it.erase("tag_auto")
			SA.note_price_change(it, was, x)

func close_shop() -> void:
	eod_stock += BL.booth_uids().size()
	eod_days += 1

# =============================================================================================
# Routines: one day each
# =============================================================================================
func day_plan() -> void:
	var wd := GameState.weekday_index()
	match routine:
		"naive":
			# blind habits: the thrift every morning, two shifts straight after, never cleans, no Dot
			thrift(false)
			stock()
			shift()
			stock()
			shift()
			close_shop()
		"average":
			# some timing: the thrift unless the map says it's picked over (then the phone), June on her
			# new-stock Monday, lunch and after-work shifts; leaves Dot in charge when she offers
			if VR.picked_over("thrift", GameState.day):
				swapline()
			else:
				thrift()
			if wd == 0:
				antique(4)
			workshop()
			rush(12 * 60)
			rush(17 * 60)
			close_shop()
		"old_loop":
			# the pre-rework habit: thrift every morning, then back-to-back shifts until closing
			thrift(false)
			workshop()
			while GameState.minute + 60 <= GameState.DAY_END:
				stock()
				shift()
			close_shop()
		"june_only":
			# June's every morning she has something, then the rushes
			antique()
			workshop()
			rush(12 * 60)
			rush(17 * 60)
			close_shop()
		"swap_only":
			# the phone: the morning look (last night's batch, Saturday / Sunday's 8 AM one), the rushes,
			# and the evening batch on the way home
			swapline()
			workshop()
			rush(12 * 60)
			rush(17 * 60)
			close_shop()
			wait_until(VR.WAVE_EVENING + 120)
			swapline()
		"dot_only":
			# never behind the counter: two buying trips a day, Dot minds the booth from opening to close
			chores(true, true)
			var first := "thrift"
			if not thrift():
				antique(4)
				first = "antique"
			workshop()
			fresh_outing(first)
			workshop()
			stock()
			close_shop()
		"trip":
			# rw2's "one shift + a second buying trip": the thrift (or June's on a picked-over morning), the
			# lunch hours on a second trip where it's fresh, the after-work rush, the evening batch
			var first := "thrift"
			if not thrift():
				antique(3)
				first = "antique"
			workshop()
			wait_until(11 * 60)
			fresh_outing(first)
			workshop()
			rush(17 * 60)
			close_shop()
			if not full():
				wait_until(VR.WAVE_EVENING + 120)
				swapline(3)
			stock()
		"expert", "mixed", "planner_avg":
			# the planner: Monday re-tag, rest what's gone stale, thrift on a floor worth walking (else
			# June / the phone), the lunch rush, the afternoon on wherever's fresh today (June Mon / Thu,
			# Gus Wed / Sat, Marisol Fri), the after-work rush, the evening Swapline batch. Dot minds the rest.
			chores(true, true)
			var first := "thrift"
			if not thrift():
				first = "online"
				swapline()
			workshop()
			rush(12 * 60)
			fresh_outing(first)
			workshop()
			rush(17 * 60)
			close_shop()
			if not full():
				wait_until(VR.WAVE_EVENING + 120)
				swapline(3)
			stock()

func configure(r: String) -> void:
	routine = r
	eye = "expert"
	clean = true
	thrift_cap = 8
	trip_cap = 9
	max_backlog = 10
	match r:
		"naive":
			eye = "naive"
			clean = false
		"average":
			eye = "average"
			thrift_cap = 5
			trip_cap = 4
			max_backlog = 14
		"planner_avg":
			eye = "average"

## -1: the routine decides whether Dot minds the booth (dot_for); 0: never; 1: always.
var dot_override := -1

func dot_for(r: String) -> bool:
	if dot_override >= 0:
		return dot_override == 1
	return r in ["average", "june_only", "swap_only", "dot_only", "mixed", "expert", "planner_avg", "trip"]

## Plays routine `r` for `days` from a new game. Returns the end state and a row per week.
func play(r: String, days: int, seed_i: int = 99) -> Dictionary:
	configure(r)
	sim_seed = seed_i
	rng.seed = seed_i
	GameState.new_game()
	GameState.market = {"seed": 20261217 + seed_i * 7919}
	GameState.give_starter_stock()
	hours = {"source": 0.0, "shift": 0.0, "workshop": 0.0}
	shift_takings = 0
	shift_sold = 0
	shift_vis = 0
	shift_picks = 0
	shift_walks = 0
	bought = 0
	spent = 0
	eod_stock = 0
	eod_days = 0
	weeks = []
	bought_keys = {}
	by_src = {}
	_week_mark = _mark()
	for d in range(1, days + 1):
		if GameState.flag("game_over"):
			break
		if dot_for(r) and (d >= 2 or r == "dot_only") and not DM.is_on():
			DM.set_on(true)
		read_ledger()
		day_plan()
		GameState.end_day()
		if d % 7 == 0:
			_week_row(d / 7)
	return result()

func _mark() -> Dictionary:
	return {"shift": shift_takings, "dot": int(GameState.stats.get("dot_takings", 0)), "bought": bought,
		"eod": eod_stock, "eod_d": eod_days, "hours": active_hours(), "sold": shift_sold, "vis": shift_vis, "picks": shift_picks,
		"dot_n": int(GameState.stats.get("dot_sales", 0))}

func _week_row(w: int) -> void:
	var m := _mark()
	weeks.append({"week": w, "money": GameState.money, "worth": GameState.book_worth(), "rent": GameState.rent_for_week(w),
		"strikes": GameState.rent_strikes, "over": GameState.flag("game_over") == true, "rep": GameState.reputation,
		"shift": int(m.shift) - int(_week_mark.shift), "dot": int(m.dot) - int(_week_mark.dot),
		"sold": int(m.sold) - int(_week_mark.sold), "vis": int(m.vis) - int(_week_mark.vis), "picks": int(m.picks) - int(_week_mark.picks), "dot_n": int(m.dot_n) - int(_week_mark.dot_n),
		"bought": int(m.bought) - int(_week_mark.bought), "hours": float(m.hours) - float(_week_mark.hours),
		"eod": float(int(m.eod) - int(_week_mark.eod)) / maxf(1.0, float(int(m.eod_d) - int(_week_mark.eod_d))),
		"stock": GameState.inventory.size()})
	_week_mark = m

func active_hours() -> float:
	return float(hours.source) + float(hours.shift) + float(hours.workshop)

func result() -> Dictionary:
	return {"routine": routine, "money": GameState.money, "worth": GameState.book_worth(), "over": GameState.flag("game_over") == true,
		"strikes": GameState.rent_strikes, "weeks": weeks, "hours": active_hours(), "shift_h": float(hours.shift),
		"source_h": float(hours.source), "shift": shift_takings, "sold": shift_sold, "vis": shift_vis, "picks": shift_picks, "walks": shift_walks, "bought": bought, "spent": spent,
		"dot": int(GameState.stats.get("dot_takings", 0)), "dot_n": int(GameState.stats.get("dot_sales", 0)),
		"cut": int(GameState.stats.get("dot_cut", 0)), "eod": float(eod_stock) / maxf(1.0, float(eod_days)),
		"inv": GameState.inventory.size(), "rep": GameState.reputation, "day": GameState.day}

## Book worth gained per active hour (worth over the $400 start, the starter stock counted at nothing).
static func per_hour(r: Dictionary) -> float:
	return float(int(r.worth) - 400) / maxf(1.0, float(r.hours))

## One printable line per week of `r`.
static func table(r: Dictionary) -> String:
	var out := ["  wk  rent   cash  worth  shifts$ sold/picks/browsers   Dot$ dotN  bought  onshow  stock  hours  rep  strikes"]
	for w in r.weeks:
		out.append("  %2d  %4d  %5d  %5d   %5d  %3d/%3d/%3d  %5d  %3d    %3d    %4.1f    %3d   %4.1f  %3d  %d%s" % [int(w.week), int(w.rent),
			int(w.money), int(w.worth), int(w.shift), int(w.sold), int(w.picks), int(w.vis), int(w.dot), int(w.dot_n), int(w.bought), float(w.eod), int(w.stock),
			float(w.hours), int(w.rep), int(w.strikes), " GAME OVER" if bool(w.over) else ""])
	return "\n".join(out)
