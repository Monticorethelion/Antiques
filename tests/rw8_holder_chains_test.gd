extends "res://tools/test_base.gd"
## Rework step 8: holder chains (autoload/lark_chains.gd). No Larkspur piece is ever unrecoverable.
## - the guarantee: for every piece and every way of losing it (each story miss, each sale path, each
##   chain step), simulate day by day through the season (day 84) and into continue mode (to day 130):
##   a way back exists every day, its price is finite, and it rises with every move; the chain ends with
##   Vivian; and a recovery actually works (the registry's gate takes the piece in as the genuine one) on
##   sample days along the way
## - determinism (the same save replays the same schedule), save/load mid-chain, old saves
## - June's back room carries a piece she holds, at the chain price; the booth caller; story consistency
##   (Marisol's letter, w9's cake stand line, the finale's vase)

const LK := preload("res://autoload/larkspur.gd")
const LC := preload("res://autoload/lark_chains.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const AData := preload("res://scenes/venues/antique_store/antique_data.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const Sim := preload("res://tests/lib/econ_sim.gd")

const LAST_DAY := 130
## rw20 r2: the season's last ordinary day (the finale is 83-84); Hartwell's opens to you the morning after the
## truce (open_room), so the city buyer's hop to the saleroom is in every simulated season.
const SEASON_LAST := 82
const RUN_ID := "rw8_fixed_run"

var scenarios_run := 0
var recoveries := 0
var worst := {}   # piece -> the highest price any simulated loss reached

func run() -> void:
	guarantee()
	determinism()
	save_load()
	old_saves()
	end_day_moves()
	june_back_room()
	booth_caller()
	story_consistency()
	notebook_lines()
	# round 2 (critic fixes)
	morning_news()
	june_counter_and_ticket()
	w9_registry_price()
	no_profit_loop()
	pitches()
	vivian_table()
	cousin_story()
	affordability()
	print("rw8: %d loss scenarios simulated to day %d, %d recoveries made" % [scenarios_run, LAST_DAY, recoveries])

# =============================================================================================
# Setting up a loss
# =============================================================================================
func fresh(d: int) -> void:
	GameState.new_game()
	GameState.stats["run_id"] = RUN_ID
	GameState.day = d
	GameState.money = 100000

## rw20: Hartwell's opens the morning after the truce (as it would for a player Talked about by then).
func open_room(d: int) -> void:
	if d >= 59:
		var HW = load("res://autoload/hartwells.gd")
		if not HW.unlocked():
			HW.open_now()

func genuine_count(id: String) -> int:
	var n := 0
	for it in GameState.inventory:
		if str(it.get("id", "")) == id and LK.is_genuine(it):
			n += 1
	return n

func held(id: String) -> Dictionary:
	for it in GameState.inventory:
		if str(it.get("id", "")) == id and LK.is_genuine(it):
			return it
	return {}

## Every way a piece can end up out of your hands: [name, piece id, day, kind, arg].
func losses() -> Array:
	var out: Array = []
	# the story's misses
	out.append(["w2 sugar bowl sold to Vivian", "larkspur_sugar_bowl", 9, "story", "sugar_vivian"])
	out.append(["creamer left with the family", "larkspur_creamer", 34, "story", "creamer_kept"])
	out.append(["creamer: bought the fake", "larkspur_creamer", 34, "story", "creamer_fake"])
	out.append(["creamer: walked away", "larkspur_creamer", 33, "story", "creamer_walked"])
	out.append(["cake stand: Vivian outbid you", "larkspur_cake_stand", 40, "story", "stand_vivian"])
	out.append(["teapot lost to the city", "larkspur_teapot", 45, "story", "teapot_lost"])
	out.append(["teapot: only the fake", "larkspur_teapot", 46, "story", "teapot_fake"])
	out.append(["teapot hunt never answered", "larkspur_teapot", 47, "story", "teapot_none"])
	out.append(["vase: Vivian won 31C", "larkspur_vase", 83, "story", "vase_vivian"])
	out.append(["vase: the Panama hat won 31C", "larkspur_vase", 84, "story", "vase_panama"])
	out.append(["vase: allied and lost", "larkspur_vase", 84, "story", "vase_ally_lost"])
	# every sale path, for every piece, early and late (and the vase after the finale)
	for id in LK.PIECES:
		var days := [20, 60] if id != "larkspur_vase" else [86, 100]
		for d in days:
			for path in ["regular", "walkin", "dot", "swapline", "collector", "unnamed", "vn_vivian"]:
				out.append(["%s sold (%s) day %d" % [LK.SHORT[id], path, d], id, d, "sale", path])
	# every chain step as a starting point (a piece first heard of with that holder)
	for id in LK.PIECES:
		for who in ["buyer", "june", "customer:hank", "customer:walkin_c", "reyes_family", "reyes_cousin", "ines", "swapline:jo_k", "swapline_seller",
				"city_buyer", "collector:eye", "panama_dealer", "hill_estate", "vivian"]:
			out.append(["%s starts with %s" % [LK.SHORT[id], who], id, 30, "holder", who])
	return out

func lose(l: Array) -> void:
	var id: String = l[1]
	var kind: String = l[3]
	var arg: String = l[4]
	fresh(int(l[2]))
	var f := GameState.flags
	match kind:
		"story":
			match arg:
				"sugar_vivian":
					GameState.story_give(id, "estate", 0, "rosalind_hatbox")
					GameState._on_vn_hook("sell_piece", [id, "650", "vivian"])
					f["sold_bowl_to_vivian"] = 1
				"creamer_kept":
					f["june_creamer_hint"] = 1
					f["beat_ch2_marisol_sale"] = true
					f["reyes_outcome"] = "kept"
					f["creamer_left_with_family"] = 1
				"creamer_fake":
					f["beat_ch2_marisol_sale"] = true
					f["reyes_outcome"] = "bought_fake"
					f["creamer_missed"] = 1
				"creamer_walked":
					f["beat_ch2_marisol_sale"] = true
					f["reyes_outcome"] = "walked"
				"stand_vivian":
					f["beat_w6_vivian_june"] = true
					f["vivian_has_stand"] = 1
				"teapot_lost":
					f["beat_w7_teapot_hunt"] = true
					f["teapot_hunt"] = "x"
					f["teapot_lost"] = 1
				"teapot_fake":
					f["beat_w7_teapot_hunt"] = true
					f["teapot_hunt_result"] = "fake_only"
				"teapot_none":
					f["beat_w7_teapot_hunt"] = true
					f["teapot_hunt_result"] = "none"
				"vase_vivian":
					f["read_rosalind_letter"] = 1
					f["finale_done"] = 1
					f["finale_winner"] = "vivian"
					f["finale_result"] = "lost_vivian"
				"vase_panama", "vase_ally_lost":
					f["read_rosalind_letter"] = 1
					f["finale_done"] = 1
					f["finale_winner"] = "panama"
					f["finale_result"] = "lost_panama" if arg == "vase_panama" else "ally_lost"
			GameState.refresh_story_flags()
		"sale":
			var inst := GameState.story_give(id, "estate", 0)
			check(not inst.is_empty() and LK.state(id) == "yours", "%s: in your stock before the sale" % l[0])
			match arg:
				"regular": BL.record_sale("hank", inst, 500)
				"walkin": BL.record_sale("walkin_b", inst, 500)
				"dot": GameState.remove_item(str(inst.uid), "customer:mabel")
				"swapline": GameState.remove_item(str(inst.uid), "swapline:violetfan77")
				"collector": GameState.remove_item(str(inst.uid), "collector:eye")
				"unnamed": GameState.remove_item(str(inst.uid))
				"vn_vivian": GameState._on_vn_hook("sell_piece", [id, "650", "vivian"])
		"holder":
			LK.move(id, "elsewhere", arg, "test")
	check(LK.state(id) == "elsewhere", "%s: the piece is elsewhere (%s / %s)" % [l[0], LK.state(id), LK.holder(id)])

## Recovers the piece by its route today. Returns true when it came back as the genuine piece.
func recover_now(id: String, tag: String) -> bool:
	var r := LC.route(id)
	if r.is_empty():
		return false
	match str(r.kind):
		"buy":
			var price := int(r.price)
			var m0 := GameState.money
			var inst := LC.recover(id)
			check(not inst.is_empty(), "%s: buy-back works" % tag)
			eq(m0 - GameState.money, price, "%s: paid the route's price" % tag)
		"back_room":
			var found := {}
			for e in AData.stock(GameState.day).back:
				if str(e.inst.id) == id and LK.is_genuine(e.inst):
					found = e
			check(not found.is_empty(), "%s: the piece is on June's back-room table" % tag)
			if found.is_empty():
				return false
			eq(int(found.price), int(r.price), "%s: June's ticket is the chain price" % tag)
			GameState.add_item(found.inst)
		"lot":
			# rw20: a lot at Hartwell's: go to the sale, bid it to the top (never past the chain's price all in)
			var HW = load("res://autoload/hartwells.gd")
			GameState.day = int(r.sale)
			var lot := {}
			for l in HW.catalogue(int(r.sale)):
				if str(l.kind) == "lark" and str(l.id) == id:
					lot = l
			check(not lot.is_empty(), "%s: lot at Hartwell's on day %d" % [tag, int(r.sale)])
			if lot.is_empty():
				return false
			var res: Dictionary = HW.bid_auto(lot, 999999)
			eq(str(res.winner), "you", "%s: you take the Larkspur lot" % tag)
			var m1 := GameState.money
			HW.win(lot, int(res.hammer))
			check(m1 - GameState.money <= int(r.price), "%s: all in (%d) never above the chain's price (%d)" % [tag, m1 - GameState.money, int(r.price)])
		"promised":
			# Marisol's letter (w10): the VN gives it from the Reyes family
			check(GameState.day <= LC.LETTER_UNTIL, "%s: a promise only before the letter's window closes" % tag)
			GameState._on_vn_hook("give_item", [id, "estate", "0", "reyes_family"])
	var ok := LK.state(id) == "yours" and LK.holder(id) == "player" and genuine_count(id) == 1
	check(ok, "%s: back in your stock as the one genuine piece (%s / %s, %d genuine)" % [tag, LK.state(id), LK.holder(id), genuine_count(id)])
	if ok:
		recoveries += 1
	return ok

# =============================================================================================
# The guarantee
# =============================================================================================
func guarantee() -> void:
	var holders_seen := {}
	for l in losses():
		scenarios_run += 1
		var id: String = l[1]
		lose(l)
		var start := int(l[2])
		var prev_moves := int(LK.entry(id).get("moves", 0))
		var prev_price := int(LK.entry(id).get("price", 0))
		var move_days: Array = []
		var bad_days := 0
		var dead_in_season := 0
		for d in range(start, LAST_DAY + 1):
			GameState.day = d
			open_room(d)
			LC.tick()
			var e := LK.entry(id)
			holders_seen[LC.kind_of(str(e.holder))] = true
			var rs := LC.routes(id)
			if rs.is_empty() or LK.state(id) != "elsewhere":
				bad_days += 1
				if bad_days < 3:
					printerr("%s day %d: no way back (%s / %s)" % [l[0], d, LK.state(id), LK.holder(id)])
				continue
			# rw20 r2: in the season (to day 82, the finale is 83-84), a way back the season can use: never only a
			# Hartwell's lot after the season's last sale
			if d <= SEASON_LAST:
				var usable := false
				for r in rs:
					if str(r.kind) != "lot" or int(r.get("sale", 999)) <= SEASON_LAST:
						usable = true
				if not usable:
					dead_in_season += 1
					if dead_in_season < 3:
						printerr("%s day %d: only a lot after the season (%s)" % [l[0], d, str(rs)])
			for r in rs:
				var p := int(r.price)
				# rw9: the cashless ways back (trade / wager / proof / partner) cost nothing by design
				if not str(r.kind) in ["promised", "trade", "wager", "proof", "partner"] and (p <= 0 or p > LC.ceiling(id)):
					bad_days += 1
					printerr("%s day %d: price %d (ceiling %d)" % [l[0], d, p, LC.ceiling(id)])
				if LC.ceiling(id) == int(LC.CEIL[id]):
					worst[id] = maxi(int(worst.get(id, 0)), p)   # (a high sale of your own lifts the ceiling: not counted)
				if str(r.where) == "" or str(r.label) == "":
					bad_days += 1
			var mv := int(e.get("moves", 0))
			if mv > prev_moves:
				move_days.append(d)
				if int(e.price) <= prev_price and int(e.price) < LC.ceiling(id):
					bad_days += 1
					printerr("%s day %d: moved (%d -> %d) but the price didn't rise (%d -> %d)" % [l[0], d, prev_moves, mv, prev_price, int(e.price)])
			prev_moves = mv
			prev_price = int(e.price)
		eq(bad_days, 0, "%s: a way back every day to day %d, at most the ceiling, rising with moves (or at the ceiling)" % [l[0], LAST_DAY])
		eq(dead_in_season, 0, "%s: every in-season day has a way back the season can use (never only a lot after day %d)" % [l[0], SEASON_LAST])
		eq(LK.holder(id), "vivian", "%s: the chain ends with Vivian (%s)" % [l[0], LK.holder(id)])
		check(LC.next_of(id, "vivian") == "", "Vivian is the end of the line")
		# recover on sample days: the first day, a move day, a day before the season's end, after it
		var samples: Array = [start, start + 1, 84, 100, LAST_DAY]
		for md in move_days:
			samples.append(int(md))
			samples.append(int(md) - 1)
		for sd in samples:
			if int(sd) < start or int(sd) > LAST_DAY:
				continue
			lose(l)
			for d in range(start, int(sd) + 1):
				GameState.day = d
				open_room(d)
				LC.tick()
			recover_now(id, "%s, day %d (%s)" % [l[0], int(sd), LK.holder(id)])
	for k in ["customer", "buyer", "june", "reyes_family", "reyes_cousin", "swapline", "city_buyer", "collector", "panama_dealer", "vivian", "hartwells"]:
		check(holders_seen.has(k), "the sims passed through holder kind %s" % k)

# =============================================================================================
func timeline(run_id: String) -> Array:
	fresh(20)
	GameState.stats["run_id"] = run_id
	var out: Array = []
	for id in LK.PIECES:
		var inst := GameState.story_give(id, "estate", 0)
		GameState.remove_item(str(inst.uid), ["customer:theo", "swapline:bea", "", "collector:eye", "customer:walkin_a"][LK.PIECES.find(id)])
	for d in range(20, 90):
		GameState.day = d
		for m in LC.tick():
			out.append("%s %s>%s @%d" % [m.id, m.from, m.to, int(m.day)])
	return out

func determinism() -> void:
	var a := timeline("same_save")
	var b := timeline("same_save")
	eq(a, b, "the same save replays the same chain schedule")
	check(a.size() >= 7, "pieces moved on (%d moves)" % a.size())
	print("schedule: ", a)
	var c := timeline("another_save")
	print("another save's schedule: ", c)

func save_load() -> void:
	# straight through vs. saved and loaded mid-chain: the same moves on the same days
	var straight := timeline("sl_save")
	fresh(20)
	GameState.stats["run_id"] = "sl_save"
	for id in LK.PIECES:
		var inst := GameState.story_give(id, "estate", 0)
		GameState.remove_item(str(inst.uid), ["customer:theo", "swapline:bea", "", "collector:eye", "customer:walkin_a"][LK.PIECES.find(id)])
	var out: Array = []
	for d in range(20, 90):
		GameState.day = d
		for m in LC.tick():
			out.append("%s %s>%s @%d" % [m.id, m.from, m.to, int(m.day)])
		if d == 33:
			var before := JSON.stringify(GameState.larkspur)
			GameState.save_game(7)
			GameState.new_game()
			check(GameState.load_game(7), "load mid-chain")
			eq(JSON.stringify(GameState.larkspur), before, "the chain state survives save/load")
	eq(out, straight, "saved and loaded mid-chain: the same schedule")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

func old_saves() -> void:
	# a step-7 save: registry v2 without prices or next stops
	fresh(30)
	var inst := GameState.story_give("larkspur_teapot", "estate", 0)
	BL.record_sale("priya", inst, 480)
	GameState.set_flag("vivian_has_stand", 1)
	GameState.refresh_story_flags()
	for id in LK.PIECES:
		var e := LK.entry(id)
		for k in ["price", "next", "next_at", "heard", "plan_v", "declined"]:
			e.erase(k)
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "a step-7 save loads")
	eq(LK.holder("larkspur_teapot"), "customer:priya", "step-7 save: Priya still has the teapot")
	check(int(LK.entry("larkspur_teapot").get("price", 0)) > 0, "step-7 save: the teapot gets a price")
	eq(str(LK.entry("larkspur_teapot").get("next", "")), "vivian", "step-7 save: and a next stop")
	check(int(LK.entry("larkspur_teapot").get("next_at", 0)) > GameState.day, "step-7 save: in the future")
	check(int(LK.entry("larkspur_cake_stand").get("price", 0)) > 0, "step-7 save: Vivian's cake stand has her price")
	eq(int(LK.entry("larkspur_cake_stand").get("next_at", 0)), 0, "step-7 save: and stays with her")
	# a pre-rw7 save (no registry): the teapot found and sold, nobody wrote down to whom
	GameState.new_game()
	GameState.day = 50
	GameState.flags = {"intro_done": true, "teapot_found": 1}
	GameState.inventory = []
	var d := GameState._to_dict()
	d.erase("larkspur")
	var fl := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	fl.store_string(JSON.stringify(d))
	fl.close()
	GameState.new_game()
	check(GameState.load_game(7), "a pre-rw7 save loads")
	eq(LK.holder("larkspur_teapot"), "buyer", "pre-rw7: the teapot went to a buyer")
	check(not LC.routes("larkspur_teapot").is_empty(), "pre-rw7: and there's a way back (June's finder)")
	eq(str(LC.route("larkspur_teapot").get("where", "")), "antique", "pre-rw7: at Albright's")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

func end_day_moves() -> void:
	# the real morning rollover moves pieces (an unnamed sale goes to June within days)
	fresh(10)
	var inst := GameState.story_give("larkspur_creamer", "estate", 0)
	GameState.remove_item(str(inst.uid))
	var at := int(LK.entry("larkspur_creamer").next_at)
	check(at >= 12 and at <= 14, "an unnamed sale moves on within days (day %d)" % at)
	for i in 6:
		GameState.end_day()
	eq(LK.holder("larkspur_creamer"), "june", "...to June's back room")
	eq(LK.june_piece(), "larkspur_creamer", "June holds it")
	eq(int(LK.entry("larkspur_creamer").moves), 1, "one move")

func june_back_room() -> void:
	fresh(30)
	LK.move("larkspur_cake_stand", "elsewhere", "june", "test")
	var price := int(LC.route("larkspur_cake_stand").price)
	var n := 0
	for d in range(30, 42):
		GameState.day = d
		var found := 0
		for e in AData.stock(d).back:
			if LK.is_piece(str(e.inst.id)):
				check(LK.is_genuine(e.inst) and str(e.inst.id) == "larkspur_cake_stand", "day %d: June's back room shows her genuine piece only" % d)
				eq(int(e.price), price, "day %d: at the chain price" % d)
				found += 1
		eq(found, 1, "day %d: the piece she holds is on the table" % d)
		n += found
	# a second piece can't go to June while she holds one: it goes to Vivian
	var inst := GameState.story_give("larkspur_teapot", "estate", 0)
	GameState.remove_item(str(inst.uid))
	eq(LC.next_of("larkspur_teapot", "buyer"), "vivian", "June already holds a piece: the next stop is Vivian")

func booth_caller() -> void:
	fresh(20)
	var inst := GameState.story_give("larkspur_sugar_bowl", "estate", 0)
	BL.record_sale("celeste", inst, 600)
	eq(LC.booth_callers(), ["celeste"], "Celeste comes by the booth to offer the sugar bowl back")
	eq(LC.offers_at("booth", "celeste"), ["larkspur_sugar_bowl"], "her offer is the sugar bowl")
	eq(LC.offers_at("booth", "hank"), [], "nobody else offers it")
	LC.decline("larkspur_sugar_bowl")
	eq(LC.booth_callers(), [], "turned down today: she doesn't come by again today")
	GameState.day = 21
	eq(LC.booth_callers(), ["celeste"], "...but tomorrow she might")
	# a walk-in can't come back: June's finder service instead
	fresh(20)
	var i2 := GameState.story_give("larkspur_vase", "estate", 0)
	BL.record_sale("walkin_d", i2, 600)
	eq(str(LC.route("larkspur_vase").where), "antique", "a passing shopper's piece: ask June")
	eq(LC.booth_callers(), [], "a walk-in doesn't come back")

func story_consistency() -> void:
	# Marisol's letter (w10) still brings the creamer you left with the family, as the genuine piece
	fresh(34)
	GameState.flags.merge({"beat_ch2_marisol_sale": true, "reyes_outcome": "kept", "creamer_left_with_family": 1})
	GameState.refresh_story_flags()
	for d in range(34, 69):
		GameState.day = d
		LC.tick()
	eq(LK.holder("larkspur_creamer"), "reyes_family", "left with the family: still there on day 68")
	eq(str(LC.route("larkspur_creamer").kind), "promised", "the way back is Marisol's letter")
	var SD = load("res://scenes/hub/story_director.gd")
	var letter := {}
	for b in SD.beats():
		if str(b.id) == "w10_marisol_letter":
			letter = b
	check(SD._cond_ok(letter), "the letter's condition holds")
	GameState._on_vn_hook("give_item", ["larkspur_creamer", "estate", "0", "reyes_family"])
	eq(LK.state("larkspur_creamer"), "yours", "the letter's creamer is the genuine one")
	check(not SD._cond_ok(letter), "the letter doesn't play again once you hold the creamer")
	# w9: the cake stand reached Vivian along a chain (sold from your booth): she says she has it
	fresh(30)
	var st := GameState.story_give("larkspur_cake_stand", "antique", 0)
	GameState.set_flag("player_has_stand", 1)
	BL.record_sale("walt", st, 800)
	for d in range(30, 59):
		GameState.day = d
		LC.tick()
	eq(LK.holder("larkspur_cake_stand"), "vivian", "the stand reached Vivian by week 9")
	GameState.refresh_story_flags()
	eq(GameState.flag("lk_vivian_cake_stand"), 1, "w9 reads that Vivian has it")
	check(VNParser.eval_cond("flag:lk_vivian_cake_stand"), "w9's offer_stand condition")
	# ...and w9's "Sell me the cake stand." (buy_back at the registry's price) is accepted by the gate
	var wp := int(LC.route("larkspur_cake_stand").price)
	var wm := GameState.money
	GameState._on_vn_hook("buy_back", ["larkspur_cake_stand", "antique"])
	eq(LK.state("larkspur_cake_stand"), "yours", "w9's buy-back from Vivian still works")
	eq(wm - GameState.money, wp, "w9 charged the registry's price ($%d)" % wp)
	eq(genuine_count("larkspur_cake_stand"), 1, "one genuine cake stand")
	# the finale: Unit 31C's vase is still the genuine piece when you win it, after a chain-free season
	fresh(83)
	GameState.set_flag("read_rosalind_letter", 1)
	GameState.refresh_story_flags()
	eq(LK.state("larkspur_vase"), "located", "the vase is in Unit 31C before the finale")
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var vase := ItemDB.make_instance("larkspur_vase", "auction", r)
	vase["authentic"] = true
	LK.mark_from(vase, "kessler_unit")
	GameState.add_item(vase)
	eq(LK.state("larkspur_vase"), "yours", "the finale's vase comes home")
	for d in range(83, 120):
		GameState.day = d
		LC.tick()
	eq(LK.state("larkspur_vase"), "yours", "a piece you hold never moves on its own")
	# located / rumoured pieces have no chain (they're finds, not recoveries)
	eq(LC.routes("larkspur_teapot"), [], "an untraced piece has no buy-back route")

func notebook_lines() -> void:
	fresh(20)
	var inst := GameState.story_give("larkspur_creamer", "estate", 0)
	BL.record_sale("mabel", inst, 300)
	var nl: Array = LC.notebook_lines("larkspur_creamer")
	check(str(nl[0]).contains("would know"), "before anyone's said: who'd know where it goes next (%s)" % nl[0])
	check(str(nl[1]).contains("Mabel") and str(nl[1]).contains("$"), "the way back names Mabel and a price (%s)" % nl[1])
	LC.hear("larkspur_creamer")
	nl = LC.notebook_lines("larkspur_creamer")
	check(str(nl[0]).contains("Vivian has asked"), "heard: the next hop (%s)" % nl[0])
	# venue talk passes rumours on: Benny knows where a Swapline buyer sells
	var i2 := GameState.story_give("larkspur_teapot", "estate", 0)
	GameState.remove_item(str(i2.uid), "swapline:violetfan77")
	eq(LC.hear_at("benny"), ["larkspur_teapot"], "Benny tells you where the teapot's headed")
	check(str(LC.notebook_lines("larkspur_teapot")[0]).contains("city"), "...someone in the city")
	print("notebook lines: ", LC.notebook_lines("larkspur_creamer"), " | ", LC.notebook_lines("larkspur_teapot"))

# =============================================================================================
# Round 2 (critic fixes)
# =============================================================================================
## 1. The chase is visible: overnight moves and "any day now" come to the hub as morning news, the
## notebook and the offer card carry a rough clock.
func morning_news() -> void:
	fresh(20)
	GameState.money = 5000
	var inst := GameState.story_give("larkspur_creamer", "estate", 0)
	BL.record_sale("mabel", inst, 300)
	var at := int(LK.entry("larkspur_creamer").next_at)
	check(at >= 30 and at <= 36, "Mabel keeps it 10-16 days (moves day %d)" % at)
	eq(LC.clock_word("larkspur_creamer"), "a couple of weeks yet", "the clock right after the sale")
	# rw9: when Vivian's racing you to it, the clock is her countdown
	var cl0 := str(LC.notebook_lines("larkspur_creamer")[0])
	check(cl0.contains("couple of weeks") or (cl0.contains("Vivian's been asking") and cl0.contains("days")), "the notebook carries the clock (%s)" % cl0)
	var warned := 0
	var moved := 0
	var lines: Array = []
	GameState.pending_events.clear()
	while GameState.day < at:
		GameState.end_day()
		for ev in GameState.pending_events:
			if str(ev.get("type", "")) == "lark_news":
				for l in ev.lines:
					lines.append(str(l))
					if str(l).contains("any day now"):
						warned += 1
						eq(at - GameState.day, 3, "the warning comes three days ahead (%s)" % l)
					if str(l).contains("sold the Larkspur creamer to Vivian"):
						moved += 1
						eq(GameState.day, at, "the move's news comes the morning it happens")
		GameState.pending_events.clear()
		if at - GameState.day <= 3 and at - GameState.day > 0:
			eq(LC.clock_word("larkspur_creamer"), "any day now", "day %d: any day now" % GameState.day)
			check(str(LC.notebook_lines("larkspur_creamer")[0]).contains("any day now"), "day %d: the notebook says any day now" % GameState.day)
		elif at - GameState.day > 3 and at - GameState.day <= 9:
			eq(LC.clock_word("larkspur_creamer"), "another week or so", "day %d: another week or so" % GameState.day)
	eq(warned, 1, "one 'any day now' warning per scheduled move")
	eq(moved, 1, "one move in the news")
	print("morning news: ", lines)
	check(lines.has("Word from Dot: Mabel sold the Larkspur creamer to Vivian Thorne."), "the move reads as Dot's news (%s)" % str(lines))
	eq(LC.clock_word("larkspur_creamer"), "", "with Vivian: no clock (she keeps it)")
	# news for each kind of hop reads right
	eq(LC.news_line("larkspur_teapot", "buyer", "june"), "Word from June: she's bought the Larkspur teapot off whoever bought it. It's in her back room now.", "June's news")
	eq(LC.news_line("larkspur_creamer", "reyes_family", "reyes_cousin"), "Word from Marisol: the family gave Abuela's creamer to her cousin Lucía.", "Marisol's news")
	check(LC.news_line("larkspur_vase", "swapline:bea", "city_buyer").begins_with("Word from Benny:"), "Benny's news")
	check(LC.news_line("larkspur_vase", "june", "vivian").contains("let the Larkspur iris vase go to Vivian"), "June letting one go")
	# the hub shows the news (lark_news events are handled, not dropped)
	var hub_src := FileAccess.get_file_as_string("res://scenes/hub/hub.gd")
	check(hub_src.contains("\"lark_news\":"), "the hub handles lark_news")

## 2 + 6. June doesn't haggle over a Larkspur piece she holds; her ticket says why it's over her estimate;
## buying it goes through LC.recover; with her back room still closed she offers it at the counter.
func june_counter_and_ticket() -> void:
	fresh(30)
	GameState.money = 5000
	GameState.flags["p6_antique"] = {"met": true, "backroom": false}
	var inst := GameState.story_give("larkspur_sugar_bowl", "estate", 0)
	GameState.remove_item(str(inst.uid))
	for d in range(30, 36):
		GameState.day = d
		LC.tick()
	eq(LK.holder("larkspur_sugar_bowl"), "june", "the unnamed sale went to June")
	var r := LC.route("larkspur_sugar_bowl")
	eq(str(r.kind), "buy", "back room closed: a counter offer, not the back-room table")
	eq(str(r.where), "antique", "...at Albright's")
	eq(str(r.who), "june", "...from June")
	eq(LC.offers_at("antique", "", false), ["larkspur_sugar_bowl"], "June's Larkspur talk offers it")
	check(LC.offers_at("estate").is_empty() and LC.offers_at("auction").is_empty(), "nobody else does")
	GameState.flags["p6_antique"]["backroom"] = true
	eq(str(LC.route("larkspur_sugar_bowl").kind), "back_room", "back room open: on her table")
	var e := {}
	for x in AData.stock(GameState.day).back:
		if str(x.inst.id) == "larkspur_sugar_bowl":
			e = x
	check(bool(e.get("lark", false)), "the table entry is marked as June's held Larkspur")
	check(int(e.price) > int(e.inst.est_high), "the chain price is over June's estimate ($%d > $%d)" % [int(e.price), int(e.inst.est_high)])
	var note := LC.ticket_note("larkspur_sugar_bowl")
	check(note.contains("Over my estimate") and note.contains("whoever bought it"), "the ticket says why, and who had it (%s)" % note)
	var src := FileAccess.get_file_as_string("res://scenes/venues/antique_store/antique_store.gd")
	check(src.contains("not locked and not lark else \"Ticket stands\""), "the ticket card offers 'Ticket stands', not Haggle")
	check(src.contains("chains().recover(str(e.inst.id), price, \"antique\", e.inst)"), "paying June goes through LC.recover")
	var m0 := GameState.money
	var got := LC.recover("larkspur_sugar_bowl", int(e.price), "antique", e.inst)
	check(not got.is_empty(), "bought from June's table")
	eq(m0 - GameState.money, int(e.price), "paid her ticket")
	eq(LK.state("larkspur_sugar_bowl"), "yours", "the genuine piece is yours")
	eq(genuine_count("larkspur_sugar_bowl"), 1, "one genuine sugar bowl")
	eq(int(GameState.flags.get("lk_back_sugar_bowl", -1)), GameState.day, "lk_back_sugar_bowl set")
	check(str(got.get("provenance", "")).contains("June's ticket"), "her ticket stays with the piece")
	# a booth caller's piece comes back with source "booth", not "estate"
	fresh(20)
	var i2 := GameState.story_give("larkspur_vase", "estate", 0)
	BL.record_sale("hank", i2, 700)
	var back := LC.recover("larkspur_vase")
	eq(str(back.get("source", "")), "booth", "bought back from a regular: source booth")

## 3. w9: Vivian's cake stand price is the registry's; the choice is gated on it.
func w9_registry_price() -> void:
	fresh(30)
	var st := GameState.story_give("larkspur_cake_stand", "antique", 0)
	BL.record_sale("walt", st, 800)
	for d in range(30, 59):
		GameState.day = d
		LC.tick()
	eq(LK.holder("larkspur_cake_stand"), "vivian", "the stand reached Vivian")
	var p := int(LC.route("larkspur_cake_stand").price)
	check(p > 900, "via a chain it costs more than w9's old 900 ($%d)" % p)
	check(p >= 960, "at least 1.2x what Walt paid ($%d)" % p)
	var txt := FileAccess.get_file_as_string("res://data/story/w9_vivian_truce.vn")
	check(txt.contains("[if lk_afford:larkspur_cake_stand]") and not txt.contains("money>=900"), "the choice is gated on the registry price")
	check(txt.contains("call buy_back larkspur_cake_stand") and not txt.contains("buy_piece larkspur_cake_stand 900"), "and pays it")
	eq(VN._interp("Sell me the cake stand. {lk_price:larkspur_cake_stand}."), "Sell me the cake stand. %s." % Palette.money_str(p), "the choice names the price")
	GameState.money = p - 1
	check(not VNParser.eval_cond("lk_afford:larkspur_cake_stand"), "a dollar short: no buy option")
	GameState.money = p
	check(VNParser.eval_cond("lk_afford:larkspur_cake_stand"), "enough: the option shows")
	# won in week 6 (no chain): her price is still the story's 900
	fresh(40)
	GameState.flags.merge({"beat_w6_vivian_june": true, "vivian_has_stand": 1})
	GameState.refresh_story_flags()
	eq(int(LC.route("larkspur_cake_stand").price), 900, "Vivian's own cake stand: 900, as the story says")

## 4. Selling high and buying back is never a profit; lk_back flags can't be farmed.
func no_profit_loop() -> void:
	for id in LK.PIECES:
		for path in ["regular", "dot", "vn", "collector_set"]:
			fresh(20)
			GameState.money = 20000
			var inst := GameState.story_give(id, "estate", 0)
			var sale := 2400   # a whole-set share at 4x a collector's budget
			var m0 := GameState.money
			match path:
				"regular", "collector_set": BL.record_sale("celeste" if path == "regular" else "priya", inst, sale)
				"dot": DM.sell("mabel", inst, sale)
				"vn": GameState._on_vn_hook("sell_piece", [id, str(sale), "collector:eye"])
			var got := GameState.money - m0
			var p := int(LC.route(id).price)
			check(p >= int(round(sale * 1.2)), "%s via %s: the holder wants at least 1.2x what they paid ($%d vs $%d)" % [id, path, p, sale])
			# every later hop is pricier still
			for d in range(20, 60):
				GameState.day = d
				LC.tick()
				check(int(LC.route(id).price) >= p, "%s via %s day %d: never cheaper than the first holder's price" % [id, path, d])
			LC.recover(id)
			check(GameState.money - m0 < 0, "%s via %s: sold for $%d, bought back: a loss of $%d" % [id, path, got, m0 - GameState.money])
	# lk_back keeps the first recovery's day only
	fresh(20)
	GameState.money = 20000
	var a := GameState.story_give("larkspur_teapot", "estate", 0)
	BL.record_sale("hank", a, 500)
	LC.recover("larkspur_teapot")
	eq(int(GameState.flags.lk_back_teapot), 20, "first recovery on day 20")
	GameState.day = 25
	BL.record_sale("hank", held("larkspur_teapot"), 600)
	LC.recover("larkspur_teapot")
	eq(int(GameState.flags.lk_back_teapot), 20, "a second sell-and-buy-back doesn't move lk_back_teapot")
	eq(int(GameState.stats.get("lk_buybacks", 0)), 2, "(both buy-backs are counted in stats, for the record)")

## 5. Unasked pitches: a regular comes by twice per hold, then June asks for you; an offer you can't pay
## isn't pitched unasked.
func pitches() -> void:
	fresh(20)
	GameState.money = 5000
	var inst := GameState.story_give("larkspur_creamer", "estate", 0)
	BL.record_sale("celeste", inst, 300)
	for n in 2:
		eq(LC.booth_callers(), ["celeste"], "visit %d: Celeste comes by" % (n + 1))
		LK.entry("larkspur_creamer")["pitched"] = n + 1   # offer_scene counts each booth pitch
		GameState.day += 1
	eq(LC.booth_callers(), [], "after two pitches she doesn't come by about it again")
	eq(str(LC.route("larkspur_creamer").where), "antique", "June asks her for you instead")
	eq(LC.offers_at("antique", "", false), ["larkspur_creamer"], "in June's Larkspur talk")
	check(not LC.routes("larkspur_creamer").is_empty(), "still a way back")
	var src := FileAccess.get_file_as_string("res://autoload/lark_chains.gd")
	check(src.contains("e[\"pitched\"] = int(e.get(\"pitched\", 0)) + 1"), "offer_scene counts booth pitches")
	# can't pay: not pitched unasked
	fresh(20)
	GameState.money = 50
	var i2 := GameState.story_give("larkspur_creamer", "estate", 0)
	BL.record_sale("celeste", i2, 300)
	GameState.money = 50
	eq(LC.booth_callers(), [], "money short: the regular doesn't come by to pitch it")
	LK.move("larkspur_teapot", "elsewhere", "collector:eye", "test")
	eq(LC.offers_at("auction"), [], "money short: Gus doesn't pitch it")
	eq(LC.offers_at("auction", "", false), ["larkspur_teapot"], "(asked, it's still there)")
	# the dead closed-today hooks are gone
	for f in ["res://scenes/venues/auction/auction.gd", "res://scenes/venues/estate/estate.gd"]:
		var t := FileAccess.get_file_as_string(f)
		var at := t.find("func _closed_today")
		check(at < 0 or not t.substr(at, 600).contains("venue_offers"), "%s: no offers in the dead _closed_today" % f)

## 5. Vivian's table: one opt-in topic, at most once a week, only with something you could buy.
func vivian_table() -> void:
	fresh(30)
	GameState.money = 800
	LK.move("larkspur_sugar_bowl", "elsewhere", "vivian", "test")
	LK.move("larkspur_vase", "elsewhere", "vivian", "test")
	eq(LC.offers_at("auction", "", false), [], "Vivian's pieces aren't pitched one by one")
	eq(LC.vivian_pieces(), ["larkspur_sugar_bowl", "larkspur_vase"], "both on her table")
	eq(LC.vivian_pieces(true), ["larkspur_sugar_bowl"], "only the sugar bowl is in reach ($800)")
	check(LC.vivian_table_due(), "her table is due this week")
	GameState.flags["lk_vtable_week"] = LC.week()
	check(not LC.vivian_table_due(), "once a week")
	GameState.day += 3
	check(not LC.vivian_table_due(), "...still this week (day %d)" % GameState.day)
	GameState.day += 7
	check(LC.vivian_table_due(), "next week again")
	GameState.money = 100
	GameState.flags["v9_wager_week"] = LC.week()   # rw9: this week's wager already played (no cashless way open)
	check(not LC.vivian_table_due(), "nothing in reach: no table")
	eq(str(LC.route("larkspur_vase").label).contains("once a week"), true, "the notebook says where and how often")

## Writing: Abuela is Inés Reyes (w9: Agnes gave her the creamer); the cousin is Lucía.
func cousin_story() -> void:
	eq(LC.kind_of("ines"), "reyes_cousin", "the round-1 id reads as the cousin")
	check(not LK.holder_label("reyes_cousin").contains("Inés"), "the cousin isn't another Inés")
	var w9 := FileAccess.get_file_as_string("res://data/story/w9_vivian_truce.vn")
	check(w9.contains("Marisol's grandmother, Inés Reyes"), "w9: Inés is Marisol's grandmother")
	var src := FileAccess.get_file_as_string("res://autoload/lark_chains.gd") + FileAccess.get_file_as_string("res://autoload/larkspur.gd")
	check(not src.contains("cousin Inés") and not src.contains("Named for Abuela"), "no cousin Inés left")

## 6. Affordability: the worst a piece can cost (its ceiling; what the 146 sims actually reached) against
## what a careless-but-trying player has at the end of the season, and the whole set against the
## average player.
func affordability() -> void:
	BL.register_cast()
	var total := 0
	for id in LK.PIECES:
		check(int(worst.get(id, 0)) <= int(LC.CEIL[id]), "%s: the sims never went over the ceiling ($%d <= $%d)" % [id, int(worst.get(id, 0)), int(LC.CEIL[id])])
		total += int(LC.CEIL[id])
	var rows: Array = []
	var min_cash := 1 << 30
	var min_worth := 1 << 30
	for sd in [99, 7, 2024, 31337]:
		var S = Sim.new()
		var r: Dictionary = S.play("careless", GameState.SEASON_DAYS, sd)
		rows.append("seed %d: cash $%d, book worth $%d" % [sd, int(r.money), int(r.worth)])
		min_cash = mini(min_cash, int(r.money))
		min_worth = mini(min_worth, int(r.worth))
	var A = Sim.new()
	var ra: Dictionary = A.play("average", GameState.SEASON_DAYS, 99)
	print("affordability: ceilings %s (whole set $%d); worst reached %s" % [str(LC.CEIL), total, str(worst)])
	print("affordability: careless player at week 12: %s; average (seed 99): cash $%d" % [", ".join(rows), int(ra.money)])
	var dearest := 0
	var cheapest := 1 << 30
	for id in LK.PIECES:
		dearest = maxi(dearest, int(LC.CEIL[id]))
		cheapest = mini(cheapest, int(LC.CEIL[id]))
	check(dearest <= min_worth, "careless player: even the dearest piece at its worst ($%d) is within the poorest seed's book worth ($%d)" % [dearest, min_worth])
	check(dearest <= min_cash, "careless player: ...and within the poorest seed's cash ($%d)" % min_cash)
	check(cheapest <= min_cash, "careless player: the cheapest piece at its worst ($%d) is within the poorest seed's cash ($%d)" % [cheapest, min_cash])
	check(total <= int(ra.money), "average player: the whole set at its worst ($%d) is within the week-12 bank ($%d)" % [total, int(ra.money)])
