extends "res://tools/test_base.gd"
## Integration: three players over the first three weeks (the rent ramp), using the real thrift stock,
## the starter stock, the workshop's cleaning, the real booth customers, haggles and walk-outs, and
## GameState's day loop with partial rent. Each day: one thrift trip (rw5: the expert skips a picked-over
## floor), the workshop, shifts.
##   naive:   buys the 3 cheapest pieces, never cleans, 2 shifts a day
##   average: judges pieces by the notebook guide (+-30%), buys up to 5 that look like 1.8x, cleans, 3 shifts
##   expert:  reads true value, buys up to 8, cleans, 2 shifts timed for the lunch and after-work rushes
## (rw1: visitors follow the hour and thin out over back-to-back shifts; naive and average shift blind)
## Targets (DESIGN §5): the expert ends week 3 with $800+, the naive player is still trading (strikes allowed).
const TData := preload("res://scenes/venues/thrift/thrift_data.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const VR := preload("res://scenes/hub/venue_rhythm.gd")
var rng := RandomNumberGenerator.new()
var profile := "naive"
var shift_log := []

func thrift() -> void:
	var d := GameState.day
	# rw5: the expert knows a floor they were on yesterday is picked over (new racks Tue / Fri) and gives
	# it a day; the naive and average players go every morning regardless
	if profile == "expert" and VR.picked_over("thrift", d):
		return
	GameState.begin_trip("thrift")
	GameState.advance_time(30 + 45)
	var deal := TData.deal_for_day(d)
	var stk: Dictionary = TData.floor_now()
	var ents: Array = []
	for st in ["shelves","rack","bin"]:
		for e in stk[st]:
			ents.append(e)
	var picks: Array = []
	if profile == "naive":
		ents.sort_custom(func(a, b): return int(a.price) < int(b.price))
		picks = ents.slice(0, 3)
	else:
		var sc: Array = []
		for e in ents:
			var p := TData.effective_price(e, deal)
			var v := 0.0
			if profile == "expert":
				var c: Dictionary = e.inst.duplicate(); c["dirt"] = 8
				v = ItemDB.market_value(c)
			else:
				v = float(BL.known_value(e.inst).value) * rng.randf_range(0.75, 1.3)
			if v >= p * 1.8 and v - p >= 6:
				sc.append([v / p, e])
		sc.sort_custom(func(a, b): return a[0] > b[0])
		for s in sc.slice(0, 8 if profile == "expert" else 5):
			picks.append(s[1])
	for e in picks:
		var p := TData.effective_price(e, deal)
		if GameState.money - p < GameState.next_rent() * 0.5:
			break
		GameState.spend(p, "Bought at thrift")
		TData.take(e)
		var inst: Dictionary = e.inst.duplicate(true)
		inst["paid"] = p
		GameState.add_item(inst)

func workshop() -> void:
	if profile == "naive":
		return
	var n := 0
	for it in GameState.inventory:
		if int(it.get("dirt", 0)) > 25 and n < 6:
			it["dirt"] = 8
			n += 1
	GameState.advance_time(20 * n)

func stock() -> void:
	BL.ensure_booth()
	for it in GameState.inventory:
		if BL.slot_of(str(it.uid)) >= 0:
			continue
		var s := BL.best_free_slot(it)
		if s < 0:
			continue
		it["ask_price"] = BL.default_ask(it)
		GameState.booth[s] = str(it.uid)

func shift() -> void:
	if BL.booth_uids().is_empty():
		GameState.advance_time(120)
		return
	var ap := int(BL.appeal().score)
	var vis: Array = BL.shift_visitors(rng, ap)
	var take := 0; var prof := 0; var walked := 0; var sold := 0
	for cid in vis:
		var u := BL.pick_item(str(cid), rng, ap)
		if u == "":
			continue
		var it := GameState.get_item(u)
		var neg := BL.neg_start(str(cid), it, ap, rng)
		var price := 0
		if str(neg.state) == "instant":
			price = int(neg.offer)
		elif int(neg.offer) >= int(neg.ask) * 0.85:
			price = int(neg.offer)
		else:
			var r := BL.neg_counter(neg, BL.round_offer(lerpf(float(neg.offer), float(neg.ask), 0.6)), rng)
			if str(r.result) == "walk":
				walked += 1
			else:
				price = int(r.offer)
		if price > 0:
			var res := BL.record_sale(str(cid), it, price)
			take += price; prof += int(res.profit); sold += 1
	shift_log.append("%d/%d/%d" % [take, prof, walked])
	GameState.advance_time(120)

func run_profile(p: String, days: int) -> String:
	profile = p
	GameState.new_game()
	GameState.give_starter_stock()
	rng.seed = 99
	var out := []
	for d in range(1, days + 1):
		if GameState.flag("game_over"):
			out.append("GAMEOVER")
			break
		shift_log = []
		thrift()
		workshop()
		stock()
		if p == "expert":
			# rw1: the expert times the booth for the lunch and after-work rushes (and has the
			# hours between for anything else) instead of standing there all afternoon
			for at in [12 * 60, 17 * 60]:
				GameState.minute = maxi(GameState.minute, at)
				stock()
				shift()
		else:
			var nsh := 2 if p == "naive" else 3
			for k in nsh:
				stock()
				shift()
		var m0 := GameState.money
		GameState.end_day()
		out.append("d%d $%d(%d) inv%d rep%d %s" % [d, m0, GameState.money, GameState.inventory.size(), GameState.reputation, ",".join(shift_log)])
	return "\n".join(out)

func run() -> void:
	var end := {}
	for p in ["naive", "average", "expert"]:
		print("=== ", p)
		print(run_profile(p, 21))
		end[p] = {"money": GameState.money, "over": GameState.flag("game_over") == true, "strikes": GameState.rent_strikes}
		print("%s: $%d after week 3 rent, strikes %d, game over %s" % [p, GameState.money, GameState.rent_strikes, str(GameState.flag("game_over"))])
	check(int(end.expert.money) >= 800, "the expert ends week 3 with $800+ ($%d)" % int(end.expert.money))
	check(not bool(end.naive.over), "the naive player survives three weeks (strikes allowed)")
	check(int(end.average.money) > int(end.naive.money), "playing well beats playing carelessly")
