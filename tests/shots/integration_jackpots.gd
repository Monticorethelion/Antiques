extends "res://tools/shot_script_base.gd"
## INTEGRATION (economy pass 2): the payoffs, on screen.
##   1. the jackpot curve: a guaranteed sleeper at the thrift / Swapline / estate (5-20x its price)
##   2. an auction standout: one piece worth more than the whole unit sold for, Gus making a show of it
##   3. Albright's: June's appraised provenance tickets and her finder service (a piece your set is missing)
##   4. the booth: auto tags never below cost (+margin pill on each tag) and the haggle card's loss warning
## Run: SHOT_WALL=600 SHOT_TIMEOUT=560 tools/shot.sh tests/shots/integration_jackpots.gd

const TData := preload("res://scenes/venues/thrift/thrift_data.gd")
const SData := preload("res://scenes/venues/online/swap_data.gd")
const EData := preload("res://scenes/venues/estate/estate_data.gd")
const AData := preload("res://scenes/venues/auction/auction_data.gd")
const JData := preload("res://scenes/venues/antique_store/antique_data.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")

func _pump(until: Callable, max_t := 20.0) -> bool:
	var t := 0.0
	while t < max_t:
		if until.call():
			return true
		if VN.active:
			await tap(Vector2(640, 640))
		await wait(0.25)
		t += 0.3
	return false

func run() -> void:
	GameState.load_preset("midgame")
	GameState.money = 3000
	VN.line_shown.connect(func(_s, t): _lines.append(str(t)))
	await _jackpot_curve()
	await _auction_standout()
	await _june()
	await _booth()
	await _game_over_card()

# ------------------------------------------------------------------------------------------ 5
## Game over offers this run's retry points: the last morning and the rent-day morning, with the numbers.
func _game_over_card() -> void:
	Router.goto("hub")
	await Router.scene_changed
	await wait(1.0)
	var d := GameState.day
	GameState.day = d - 3
	GameState.save_game(GameState.RENT_DAY_SLOT)
	GameState.day = d
	GameState.flags["game_over_short"] = 220
	GameState.save_game(GameState.MORNING_SLOT)
	var EC = load("res://scenes/hub/end_card.gd")
	EC.present("game_over")
	await wait(1.2)
	await shot("game_over_retry_points")
	check(find_button("Back to rent day") != null and find_button("Load last morning") != null, "game over offers both retry points")
	for m in tree.get_nodes_in_group("patina_modal"):
		m.queue_free()
	GameState.flags.erase("game_over_short")

# ------------------------------------------------------------------------------------------ 1
func _jackpot_curve() -> void:
	# the curve itself: trips 1..9 to the jackpot venues
	GameState.stats.erase("jackpot_day")
	GameState.stats["trips_since_jackpot"] = 0
	GameState.stats["jackpots"] = 0
	var d0 := GameState.day
	var got := 0
	for k in 9:
		GameState.day = d0 + k
		GameState.begin_trip(["thrift", "online", "estate"][k % 3])
		if int(GameState.stats.get("jackpot_day", -1)) == GameState.day:
			got += 1
	GameState.day = d0
	check(got >= 3, "a sleeper every 2-3 trips (%d in 9)" % got)
	# each venue's sleeper is worth 5-20x what it's tagged
	for v in ["thrift", "online", "estate"]:
		GameState.stats["jackpot_day"] = d0
		GameState.stats["jackpot_venue"] = v
		var found := false
		match v:
			"thrift":
				var stk: Dictionary = TData.stock(d0)
				for st in stk:
					for e in stk[st]:
						if bool(e.get("jackpot", false)):
							found = true
							_ratio(v, e.inst, int(e.price))
			"online":
				for l in SData.listings(d0):
					if bool(l.inst.get("jackpot", false)):
						found = true
						_ratio(v, l.inst, int(l.price))
			"estate":
				var stk2: Dictionary = EData.stock(d0, EData.family_for_day(d0))
				for e in stk2.all:
					if bool(e.get("jackpot", false)):
						found = true
						_ratio(v, e.inst, int(e.price))
		check(found, "%s stocks today's sleeper" % v)
	# and on the thrift floor it's just another sticker
	GameState.stats["jackpot_day"] = d0
	GameState.stats["jackpot_venue"] = "thrift"
	GameState.stats["trip_keys"] = ["%d:thrift" % d0]
	await goto("venue_thrift")
	await _pump(func(): return not VN.active, 15.0)
	await wait(0.6)
	await shot("thrift_jackpot_day")

func _ratio(v: String, inst: Dictionary, price: int) -> void:
	var mv := ItemDB.market_value(inst)
	print("JACKPOT %s: %s tagged $%d, worth $%d (x%.1f)" % [v, inst.id, price, mv, float(mv) / maxf(1.0, price)])
	check(mv >= price * 5, "%s sleeper is worth 5x+ its tag ($%d vs $%d)" % [v, mv, price])

# ------------------------------------------------------------------------------------------ 2
func _auction_standout() -> void:
	# the share of units with a standout, and that it beats what the rivals would pay
	var n := 0
	var so := 0
	var beats := 0
	for d in range(1, 41):
		var dd: Dictionary = AData.make_day(d)
		for u in dd.units:
			n += 1
			for it in u.items:
				if bool(it.get("standout", false)):
					so += 1
					if ItemDB.market_value(it) > int(u.visible_value) * 0.72:
						beats += 1
	print("AUCTION standouts: %d of %d units, %d worth more than a top rival bid" % [so, n, beats])
	check(so * 6 >= n and so * 2 <= n, "about one unit in four has a standout (%d/%d)" % [so, n])
	check(beats * 10 >= so * 8, "a standout beats the whole unit's price (%d/%d)" % [beats, so])
	# the moment itself
	GameState.set_flag("p5_met_gus")
	GameState.force_open("auction")
	await goto("venue_auction")
	await _pump(func(): return scene() and "current_view" in scene() and scene().current_view != null and not VN.active, 20.0)
	await wait(0.8)
	var s = scene()
	var u: Dictionary = {}
	for seed in range(1, 400):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var cand: Dictionary = AData.make_unit(rng, "12B", "5x5", "grandma")
		if bool(cand.jackpot):
			u = cand
			break
	check(not u.is_empty(), "found a unit with a standout")
	if u.is_empty():
		return
	var price := AData.nice(float(u.visible_value) * 0.62)
	s.units[0] = u
	s.cur = 0
	s._uncover_current(price)
	await wait(1.5)
	var uv = s.current_view
	uv.open_all()
	var shot_done := false
	for i in 400:
		if uv == null or not is_instance_valid(uv):
			break
		var sp: Dictionary = uv._spot
		if not sp.is_empty() and bool(sp.get("inst", {}).get("standout", false)):
			await wait(4.6)
			await shot("auction_standout_gus")
			shot_done = true
			break
		await wait(0.1)
	check(shot_done, "the standout got its spotlight")
	await wait(4.0)
	Router.goto("hub")
	await Router.scene_changed
	await wait(0.6)

# ------------------------------------------------------------------------------------------ 3
func _june() -> void:
	# start a set (one Hollis Bluebird cup), clear the cycle's pick, visit June
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var cup := ItemDB.make_instance("hollis_bluebird_teacup", "estate", rng)
	cup.authentic = true
	GameState.add_item(cup)
	GameState.stats.erase("june_find_%d" % JData.cycle(GameState.day))
	var stk: Dictionary = JData.stock(GameState.day)
	var find := {}
	var tot_mv := 0
	var tot_p := 0
	for d in stk:
		for e in stk[d]:
			tot_mv += ItemDB.market_value(e.inst)
			tot_p += int(e.price)
			check(bool(e.inst.get("appraised", false)) and str(e.inst.get("provenance", "")) != "", "June's %s comes appraised with provenance" % e.inst.id)
			if bool(e.get("find", false)):
				find = e
	print("JUNE: tickets $%d for $%d of market (x%.2f before haggling)" % [tot_p, tot_mv, float(tot_mv) / maxf(1.0, tot_p)])
	check(not find.is_empty() and str(ItemDB.get_def(str(find.inst.id)).get("set_id", "")) == "hollis_bluebird", "June found a Hollis Bluebird piece for the set")
	var ff := JData.floor_frac(0)
	check(ff <= 0.85 and ff >= 0.75, "a haggle wins back 15-25%% (floor %.2f)" % ff)
	await goto("venue_antique")
	var told := false
	for i in 80:
		if VN.active and _vn_has("put something by"):
			told = true
			await wait(0.8)
			await shot("june_finder_line")
			break
		if VN.active:
			await tap(Vector2(640, 640))
		await wait(0.3)
	check(told, "June tells you about the piece she kept back")
	await _pump(func(): return not VN.active, 10.0)
	await wait(0.6)
	await shot("antique_floor_appraised")
	var a = scene()
	if a.has_method("open_display"):
		a.open_display("vitrine")
		await wait(1.0)
		await shot("antique_vitrine_find")

var _lines: Array = []
func _vn_has(s: String) -> bool:
	for l in _lines:
		if s in str(l):
			return true
	return false

# ------------------------------------------------------------------------------------------ 4
func _booth() -> void:
	for i in GameState.booth.size():
		GameState.booth[i] = ""
	# three fresh buys at a loss vs. the guide, untagged
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var loss: Dictionary = {}
	for id in ["meadowlark_flour", "tin_robot", "mantel_clock"]:
		var inst := ItemDB.make_instance(id, "online", rng)
		inst.authentic = true
		inst.paid = int(BL.known_value(inst).value * 1.4) + 5
		inst.ask_price = 0
		GameState.add_item(inst)
		if loss.is_empty():
			loss = inst
	await goto("booth")
	await _pump(func(): return not VN.active, 15.0)
	var b = scene()
	b.fill_shelves()
	await wait(1.2)
	await shot("booth_tags_with_margins")
	for u in BL.booth_uids():
		var it: Dictionary = GameState.get_item(u)
		check(BL.ask_of(it) >= int(it.get("paid", 0)), "Fill the shelves tags %s at or above cost" % it.id)
	# tag one below cost by hand: the haggle card warns before the sale books a loss
	loss.ask_price = maxi(1, int(loss.paid) - 7)
	b._refresh_all(true)
	await wait(0.5)
	await shot("booth_hand_tag_below_cost")
	b.forced_picks = {"theo": str(loss.uid)}
	b.start_shift(["theo"])
	for i in 120:
		var hv = null
		for c in b.get_children():
			if c.get_script() == b.HaggleView:
				hv = c
		if hv and not hv.busy:
			await wait(0.4)
			await shot("haggle_loss_warning")
			check(hv._paid_l != null and "LOSE" in hv._paid_l.text, "the haggle card warns the sale loses money")
			hv._on_walk()
			break
		if VN.active and not (VN._choice != null and VN._choice.visible):
			await tap(Vector2(640, 640))
		elif VN._choice != null and VN._choice.visible:
			VN._choice._on_pick(0)
		await wait(0.3)
	await wait(2.0)
