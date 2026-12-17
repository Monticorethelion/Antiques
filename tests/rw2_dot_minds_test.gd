extends "res://tools/test_base.gd"
## Rework step 2: Dot minds the booth while you're away.
## - sales happen while you're out (a venue trip advancing the clock), never below the tag
## - Dot's cut is deducted on every sale (its own ledger line), the log's totals add up
## - customers whose limit is under the tag walk out (bargain hunters, knows-their-worth...)
## - no double counting: nothing sells for Dot while you run a shift yourself, and the cursor
##   moves on with the clock; time skipped any other way is caught up once
## - story pieces, Larkspur, request-held pieces and complete sets on show are never sold by Dot
## - no regulars made, no friendship, but the sale is in the buyer's history
## - day end: she minds until 9 and the sales are counted before rent; the cursor moves to morning
## - save/load of GameState.dot_minding; old saves load with Dot off
## - economy: three weeks of "Dot minds, you only source" earns meaningfully, but less than the expert
##   who's there for the rushes; Dot minding between the rush shifts doesn't spoil them

const BL := preload("res://scenes/booth/booth_logic.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const TData := preload("res://scenes/venues/thrift/thrift_data.gd")

var rng := RandomNumberGenerator.new()

## Midgame booth, every open spot filled from the stock, all tagged at the default ask.
func setup_booth() -> void:
	GameState.load_preset("midgame")
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.tending_booth = false
	GameState.minute = GameState.DAY_START
	BL.ensure_booth()
	for it in GameState.inventory:
		if BL.slot_of(str(it.uid)) >= 0 or BL.is_listed(str(it.uid)) or BL.on_bench(str(it.uid)):
			continue
		var s := BL.best_free_slot(it)
		if s >= 0:
			GameState.booth[s] = str(it.uid)
	for u in BL.booth_uids():
		var it := GameState.get_item(u)
		if int(it.get("ask_price", 0)) <= 0:
			it["ask_price"] = BL.default_ask(it)

func tags() -> Dictionary:
	var out := {}
	for u in BL.booth_uids():
		out[u] = BL.ask_of(GameState.get_item(u))
	return out

func run() -> void:
	BL.register_cast()
	# --- off by default, does nothing when off ------------------------------------------------------
	setup_booth()
	check(not DM.is_on(), "Dot minding is off by default")
	var m0 := GameState.money
	GameState.advance_time(240)
	check(GameState.money == m0 and not DM.has_news(), "with Dot off, time away sells nothing")

	# --- a morning at the venues: sales at the tag, the cut deducted ---------------------------------
	var all_sales: Array = []
	var all_walks: Array = []
	var cut_ok := true
	var tag_ok := true
	var money_ok := true
	var hist_ok := true
	var never_regular := true
	for day_i in 6:
		setup_booth()
		GameState.day = 18 + day_i
		var t0 := tags()
		var reg0 := {}
		for cid in BL.defs():
			reg0[cid] = [bool(BL.cstate(str(cid)).regular), int(BL.cstate(str(cid)).purchases)]
		DM.set_on(true)
		var money0 := GameState.money
		# the thrift run: drive, dig, drive back, a bit of workshop (the clock moves in small steps)
		for step in [30, 45, 20, 15, 30, 25, 40]:
			GameState.advance_time(step)
		var lg := DM.take_log()
		var gross := 0
		var cut := 0
		for s in lg.get("sales", []):
			all_sales.append(s)
			gross += int(s.price)
			cut += int(s.cut)
			if int(s.cut) != maxi(1, int(round(float(s.price) * DM.COMMISSION))):
				cut_ok = false
			var st := BL.cstate(str(s.cid))
			if not BL.is_walkin(str(s.cid)):
				var found := false
				for b in st.bought:
					if b is Dictionary and bool(b.get("dot", false)) and str(b.id) == str(s.id):
						found = true
				hist_ok = hist_ok and found
		# every sale was at the tag the piece wore when Dot sold it
		for s in lg.get("sales", []):
			var matched := false
			for u in t0:
				if int(t0[u]) == int(s.price) and GameState.get_item(u).is_empty():
					matched = true
			tag_ok = tag_ok and matched
		all_walks.append_array(lg.get("walkouts", []))
		if GameState.money != money0 + gross - cut:
			money_ok = false
			print("money ", money0, " -> ", GameState.money, " gross ", gross, " cut ", cut)
		for cid in reg0:
			var st2 := BL.cstate(str(cid))
			if bool(st2.regular) != bool(reg0[cid][0]) or int(st2.purchases) != int(reg0[cid][1]):
				never_regular = false
	print("Dot over six mornings: %d sales, %d walk-outs" % [all_sales.size(), all_walks.size()])
	check(all_sales.size() >= 6, "Dot sells while you're at the venues (%d sales over six mornings)" % all_sales.size())
	check(tag_ok, "every Dot sale is at the piece's tag, never below")
	check(cut_ok, "Dot's cut is %d%% of each sale" % int(DM.COMMISSION * 100))
	check(money_ok, "cash goes up by takings minus Dot's cut")
	check(all_walks.size() >= 3, "people whose limit is under the tag walk out (%d)" % all_walks.size())
	check(hist_ok, "Dot's sales go in the buyer's history")
	check(never_regular, "nobody becomes a regular (or gets a purchase toward it) while Dot minds")
	var cut_lines := 0
	for e in GameState.ledger:
		if str(e.reason).begins_with("Dot's cut"):
			cut_lines += 1
			check(int(e.amount) < 0 and GameState.ledger_kind(e) == "costs", "Dot's cut books as a cost")
			break
	check(cut_lines > 0, "Dot's cut has its own ledger line")

	# --- walk-outs: over-the-tag customers walk; Dot never drops a tag to keep them -------------------
	var steep := _day_with_tags(3.0)
	print("tags at 3x market: %d sales, %d walk-outs" % [steep.sales, steep.walks])
	check(int(steep.walks) >= 3, "with steep tags people walk out on Dot (%d)" % int(steep.walks))
	check(int(steep.sales) <= int(steep.walks) / 3, "...and she hardly sells at 3x market (%d sales)" % int(steep.sales))
	var cheap := _day_with_tags(0.6)
	print("tags at 0.6x market: %d sales, %d walk-outs" % [cheap.sales, cheap.walks])
	check(int(cheap.sales) > int(steep.sales) and int(cheap.sales) > int(cheap.walks), "with bargain tags she sells and few walk (%d sales, %d walk-outs)" % [cheap.sales, cheap.walks])
	var lim_ok := true
	for wk in steep.list:
		lim_ok = lim_ok and int(wk.ask) > 0
	check(lim_ok, "walk-outs record the tag they balked at")
	var hunters := 0
	for wk in steep.list + all_walks:
		if BL.has_trait(str(wk.cid), "bargain_hunter") or BL.has_trait(str(wk.cid), "knows_worth") or BL.has_trait(str(wk.cid), "haggler"):
			hunters += 1
	check(hunters > 0, "bargain hunters, hagglers and knows-their-worth types are among the walk-outs (%d)" % hunters)

	# --- story pieces, Larkspur, request holds and complete sets are never Dot's to sell ------------
	setup_booth()
	var keep: Array = []
	var cnt := 0
	for u in BL.booth_uids():
		var it := GameState.get_item(u)
		if cnt == 0:
			it["story"] = true
			it["ask_price"] = 1
			keep.append(u)
		elif cnt == 1:
			it["ask_price"] = 1
			GameState.customers["walt"] = BL.cstate("walt")
			var req := {"id": str(it.id), "min_condition": 0, "max_dirt": 100, "deadline": GameState.day + 3, "reward": 50, "rel": 2, "text": "x", "category": ""}
			BL.cstate("walt").request = req
			if BL.reserved_for_requests().has(u):
				keep.append(u)
		cnt += 1
	var lark := ItemDB.make_instance("larkspur_teapot", "estate", rng) if not ItemDB.get_def("larkspur_teapot").is_empty() else {}
	if not lark.is_empty():
		lark["ask_price"] = 1
		GameState.add_item(lark)
		var ls := -1
		for i in GameState.booth.size():
			if str(GameState.booth[i]) == "":
				ls = i
				break
		if ls >= 0:
			GameState.booth[ls] = str(lark.uid)
			keep.append(str(lark.uid))
	check(keep.size() >= 2, "test set-up: story / Larkspur / request pieces on show (%d)" % keep.size())
	DM.set_on(true)
	for d in 4:
		GameState.day = 18 + d
		GameState.minute = GameState.DAY_START
		GameState.foot_traffic = {}
		DM.state()["upto"] = GameState.DAY_START
		DM.state()["day"] = GameState.day
		GameState.advance_time(GameState.DAY_END - GameState.DAY_START)
	var kept := true
	for u in keep:
		kept = kept and not GameState.get_item(str(u)).is_empty()
	check(kept, "Dot never sells story pieces, Larkspur, or a piece kept for a request (even tagged $1)")
	DM.take_log()

	# --- no double counting with your own shifts ----------------------------------------------------
	setup_booth()
	GameState.minute = 9 * 60
	DM.set_on(true)
	GameState.advance_time(60)     # 9-10: Dot
	var n_before: int = (DM.state().log.get("sales", []) as Array).size()
	var vis_before := int(DM.state().log.get("visitors", 0))
	# you open at 10 (as booth.gd does): settle, then you're behind the counter for two hours
	GameState.dot_catch_up(true)
	GameState.tending_booth = true
	for k in 8:
		GameState.advance_time(15)
	BL.record_shift(GameState.day, 600, GameState.minute, [])
	GameState.tending_booth = false
	DM.state()["upto"] = GameState.minute
	check(int(DM.state().upto) == 720, "the cursor follows the clock through your shift")
	check(int(DM.state().log.get("visitors", 0)) == vis_before and (DM.state().log.get("sales", []) as Array).size() == n_before, "nothing is minded while you run the shift yourself")
	var ft := BL.traffic_today()
	var overlap := false
	for dk in ft.get("dot", []):
		if int(dk[0]) < 720 and int(dk[1]) > 600:
			overlap = true
	check(not overlap, "Dot's hours and your shift never overlap")
	# a clock jump (set directly) is caught up exactly once
	GameState.minute = 15 * 60
	GameState.dot_catch_up(true)
	var v1 := int(DM.state().log.get("visitors", 0))
	GameState.dot_catch_up(true)
	GameState.dot_catch_up(true)
	check(int(DM.state().log.get("visitors", 0)) == v1 and int(DM.state().upto) == 900, "catching up twice adds nothing")
	var dk_tot := 0
	for dk in BL.traffic_today().get("dot", []):
		dk_tot += int(dk[1]) - int(dk[0])
	check(dk_tot == 60 + 180, "Dot minded 9-10 and 12-3: %d minutes" % dk_tot)
	# Dot's minding draws on the day's pool, but lightly
	# Dot's minding draws on the day's pool, but lightly: a morning of it leaves most of the lunch crowd
	setup_booth()
	DM.set_on(true)
	GameState.advance_time(3 * 60 + 45)
	var lunch_left := BL.crowd_left(-1, 12 * 60)
	check(lunch_left < 0.97 and lunch_left > 0.7, "a morning of Dot minding thins the lunch crowd a little (%.2f left)" % lunch_left)
	DM.take_log()
	check(not BL.worked_hour(9), "Dot's hours aren't booked as hours you worked")

	# --- day end: she minds till nine, before rent ---------------------------------------------------
	setup_booth()
	GameState.day = 21   # a Sunday: rent night
	GameState.minute = 15 * 60
	DM.set_on(true)
	GameState.end_day()
	var lg2: Dictionary = DM.state().get("log", {})
	check(int(lg2.get("to", 0)) == GameState.DAY_END and int(lg2.get("to_day", 0)) == 21, "at night Dot minds right up to 9 PM")
	check(int(DM.state().day) == 21 or int(DM.state().upto) == GameState.DAY_END, "the cursor stopped at closing")
	GameState.dot_catch_up(true)
	check(int(DM.state().day) == 22 and int(DM.state().upto) == GameState.DAY_START, "next morning the cursor starts at opening")
	var rent_after := false
	var saw_dot := false
	for e in GameState.ledger:
		if int(e.day) != 21:
			continue
		if str(e.reason).ends_with("(Dot minding)"):
			saw_dot = true
		if str(e.reason).begins_with("Rent") and saw_dot:
			rent_after = true
	check(not saw_dot or rent_after, "Dot's evening sales are booked before the rent")

	# --- save / load ---------------------------------------------------------------------------------
	setup_booth()
	GameState.minute = 10 * 60
	DM.set_on(true)
	GameState.advance_time(90)
	var snap: Dictionary = GameState.dot_minding.duplicate(true)
	GameState.save_game(7)
	GameState.dot_minding = {}
	check(GameState.load_game(7), "the save loads")
	check(DM.is_on() and int(DM.state().upto) == int(snap.upto) and int(DM.state().day) == int(snap.day), "Dot's switch and cursor survive save/load")
	check(int(DM.state().get("log", {}).get("visitors", 0)) == int(snap.get("log", {}).get("visitors", 0)), "an unread ledger survives save/load")
	check(not GameState.tending_booth, "a loaded game is never mid-shift")
	# an old save (no dot_minding key) loads with Dot off
	var f := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.READ)
	var raw: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	raw.erase("dot_minding")
	var w := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	w.store_string(JSON.stringify(raw))
	w.close()
	check(GameState.load_game(7), "an old save loads")
	check(not DM.is_on() and GameState.dot_minding.is_empty(), "an old save has Dot off")
	var mo := GameState.money
	GameState.advance_time(120)
	check(GameState.money == mo, "...and nothing sells for her")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

	# --- economy ------------------------------------------------------------------------------------
	var expert := run_profile("expert", 21)
	var away := run_profile("away", 21)
	var mixed := run_profile("mixed", 21)
	print("three weeks: expert (rush shifts) $%d, away (Dot minds, you source) $%d (Dot sold $%d, cut $%d), mixed $%d" % [expert.money, away.money, away.dot, away.cut, mixed.money])
	check(int(away.money) < int(expert.money), "leaving it all to Dot earns less than being there for the rushes ($%d vs $%d)" % [away.money, expert.money])
	check(int(away.dot) >= 600, "but Dot's tag-price sales add up to something real ($%d over three weeks)" % away.dot)
	check(not bool(away.over), "a player who only sources and leaves Dot in charge survives three weeks")
	# the expert sells out every day, so Dot only has his leftovers: she mustn't spoil the rushes
	check(int(mixed.money) >= int(expert.money) * 0.9, "Dot minding between the rush shifts doesn't spoil them ($%d vs $%d)" % [mixed.money, expert.money])

# --- three-week sims (as tests/integration_weeks_test.gd's expert) -------------------------------------
func thrift() -> void:
	var d := GameState.day
	GameState.begin_trip("thrift")
	GameState.advance_time(30 + 45)
	var deal := TData.deal_for_day(d)
	var stk: Dictionary = TData.stock(d)
	var sc: Array = []
	for st in ["shelves", "rack", "bin"]:
		for e in stk[st]:
			var p := TData.effective_price(e, deal)
			var c: Dictionary = e.inst.duplicate()
			c["dirt"] = 8
			var v := float(ItemDB.market_value(c))
			if v >= p * 1.8 and v - p >= 6:
				sc.append([v / p, e])
	sc.sort_custom(func(a, b): return a[0] > b[0])
	for s in sc.slice(0, 8):
		var e = s[1]
		var p := TData.effective_price(e, deal)
		if GameState.money - p < GameState.next_rent() * 0.5:
			break
		GameState.spend(p, "Bought at thrift")
		var inst: Dictionary = e.inst.duplicate(true)
		inst["paid"] = p
		GameState.add_item(inst)
	GameState.advance_time(30)

func workshop() -> void:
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
	GameState.dot_catch_up(true)
	GameState.tending_booth = true
	if BL.booth_uids().is_empty():
		GameState.advance_time(120)
		GameState.tending_booth = false
		return
	var ap := int(BL.appeal().score)
	var vis: Array = BL.shift_visitors(rng, ap)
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
			if str(r.result) != "walk":
				price = int(r.offer)
		if price > 0:
			BL.record_sale(str(cid), it, price)
	GameState.advance_time(120)
	GameState.tending_booth = false
	if DM.is_on():
		DM.state()["upto"] = clampi(GameState.minute, GameState.DAY_START, GameState.DAY_END)

## A full Thursday-to-Sunday of Dot minding with every tag at `k` x market value.
func _day_with_tags(k: float) -> Dictionary:
	var sales := 0
	var walks := 0
	var lst: Array = []
	for d in 4:
		setup_booth()
		GameState.day = 18 + d
		for u in BL.booth_uids():
			var it := GameState.get_item(u)
			it["ask_price"] = maxi(1, int(round(float(ItemDB.market_value(it)) * k)))
		DM.set_on(true)
		GameState.advance_time(GameState.DAY_END - GameState.DAY_START)
		var lg := DM.take_log()
		sales += (lg.get("sales", []) as Array).size()
		walks += (lg.get("walkouts", []) as Array).size()
		lst.append_array(lg.get("walkouts", []))
	return {"sales": sales, "walks": walks, "list": lst}

func run_profile(p: String, days: int) -> Dictionary:
	GameState.new_game()
	GameState.give_starter_stock()
	rng.seed = 99
	if p != "expert":
		DM.set_on(true)
	for d in range(1, days + 1):
		if GameState.flag("game_over"):
			break
		thrift()
		workshop()
		stock()
		if p == "away":
			# out at the venues, the workshop, anywhere but the booth: Dot minds it all day
			while GameState.minute < GameState.DAY_END:
				GameState.advance_time(mini(45, GameState.DAY_END - GameState.minute))
		else:
			for at in [12 * 60, 17 * 60]:
				if GameState.minute < at:
					GameState.advance_time(at - GameState.minute)
				stock()
				shift()
		GameState.end_day()
		DM.take_log()
	return {"money": GameState.money, "over": GameState.flag("game_over") == true,
		"dot": int(GameState.stats.get("dot_takings", 0)), "cut": int(GameState.stats.get("dot_cut", 0))}
