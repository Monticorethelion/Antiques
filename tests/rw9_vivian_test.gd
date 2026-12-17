extends "res://tools/test_base.gd"
## Rework step 9: Vivian hunts on her own clock, and the ways back from her (autoload/vivian_hunt.gd).
## - the clock races both ways: you get there first (she never has it) / she does (a purchase, LK.move);
##   the morning's "Vivian was seen asking" word and the notebook's countdown; the authored races (cake
##   stand on the hill, Unit 31C) get a line and a countdown but no second script; Marisol's promise holds
## - her price: climbs weekly while she holds a piece, dips in a quiet month, always within LC.ceiling and
##   at least 1.2x what you sold it for
## - every cashless route (trade / wager / proof / partner) recovers the genuine piece through LC.recover
## - a careless player (~$1.7k at week 12, every piece lost) completes the set in continue mode
## - no infinite farming; save/load; old saves; the scenes and the table's menu

const LK := preload("res://autoload/larkspur.gd")
const LC := preload("res://autoload/lark_chains.gd")
const VH := preload("res://autoload/vivian_hunt.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")

const RUN_ID := "rw9_fixed_run"

func run() -> void:
	BL.register_cast()
	clock_you_first()
	clock_vivian_first()
	clock_news_and_notebook()
	story_races()
	promise_holds()
	price_bounds()
	cashless_each()
	wager_rules()
	no_farming()
	sketchbook_hunt()
	careless_path()
	save_load()
	old_saves()
	scenes_and_table()

func fresh(d: int, money := 100000) -> void:
	GameState.new_game()
	GameState.stats["run_id"] = RUN_ID
	GameState.day = d
	GameState.money = money

func genuine_count(id: String) -> int:
	var n := 0
	for it in GameState.inventory:
		if str(it.get("id", "")) == id and LK.is_genuine(it):
			n += 1
	return n

func to_vivian(id: String, d := 30) -> void:
	GameState.day = d
	LK.move(id, "elsewhere", "vivian", "test")

func days_to(d: int) -> Array:
	var out: Array = []
	while GameState.day < d:
		GameState.day += 1
		out.append_array(LC.morning_news(LC.tick()))
	return out

# =============================================================================================
# 1. The clock
# =============================================================================================
## A regular holds the creamer; Vivian's clock beats the regular's own hold: her day is the next move.
func _sold_to_regular(cid := "mabel") -> Dictionary:
	fresh(20)
	var inst := GameState.story_give("larkspur_creamer", "estate", 0)
	BL.record_sale(cid, inst, 300)
	return LK.entry("larkspur_creamer")

func clock_you_first() -> void:
	var raced := 0
	for cid in ["mabel", "hank", "theo", "priya", "walt", "celeste"]:
		var e := _sold_to_regular(cid)
		var vd := VH.clock_days("larkspur_creamer", "customer:" + cid, 0)
		check(vd >= 8 and vd <= 12, "%s: Vivian needs 8-12 days to reach a regular (%d)" % [cid, vd])
		eq(str(e.next), "vivian", "%s: the creamer's next stop is Vivian" % cid)
		var hold := LC.hold_days("larkspur_creamer", "customer:" + cid, 0)
		eq(int(e.next_at), 20 + mini(vd, hold), "%s: she gets there on the sooner of her clock and the regular's hold" % cid)
		if vd < hold:
			raced += 1
			check(bool(e.v_clock), "%s: her clock beat the hold" % cid)
		# you get there first: the day before her day, buy it back from the regular
		var at := int(e.next_at)
		days_to(at - 1)
		eq(LK.holder("larkspur_creamer"), "customer:" + cid, "%s: still with the regular the day before" % cid)
		var got := LC.recover("larkspur_creamer")
		check(not got.is_empty() and LK.state("larkspur_creamer") == "yours", "%s: you got there first" % cid)
		days_to(at + 20)
		eq(LK.state("larkspur_creamer"), "yours", "%s: Vivian never has it" % cid)
		eq(genuine_count("larkspur_creamer"), 1, "%s: one genuine creamer" % cid)
	check(raced >= 2, "Vivian's clock beats a regular's own hold sometimes (%d of 6)" % raced)

func clock_vivian_first() -> void:
	# a regular: she arrives on her day
	var e := _sold_to_regular("hank")
	var at := int(e.next_at)
	var p0 := int(e.price)
	var news := days_to(at)
	eq(LK.holder("larkspur_creamer"), "vivian", "she got there first (day %d)" % at)
	eq(int(LK.entry("larkspur_creamer").since), at, "on her day")
	check(int(LK.entry("larkspur_creamer").price) > p0, "pricier with her ($%d > $%d)" % [int(LK.entry("larkspur_creamer").price), p0])
	check(news.any(func(l): return str(l).contains("to Vivian Thorne")), "the morning says she bought it")
	check(LK.entry("larkspur_creamer").history.back().note.contains("sold it to Vivian"), "a purchase in the history, no stealing")
	# June's back room: Vivian buys from June before June's own hold is up
	var cut := 0
	for k in 8:
		fresh(20)
		GameState.stats["run_id"] = "june_%d" % k
		var inst := GameState.story_give("larkspur_teapot", "estate", 0)
		GameState.remove_item(str(inst.uid))   # an unnamed sale -> June within days
		days_to(30)
		if LK.holder("larkspur_teapot") != "june":
			continue
		var je := LK.entry("larkspur_teapot")
		eq(str(je.next), "vivian", "June's piece goes to Vivian next")
		var hold := LC.hold_days("larkspur_teapot", "june", int(je.moves))
		if int(je.next_at) < int(je.since) + hold:
			cut += 1
		days_to(int(je.next_at))
		eq(LK.holder("larkspur_teapot"), "vivian", "Vivian bought it from June's back room")
	check(cut >= 2, "her clock cuts June's hold short in some saves (%d of 8)" % cut)
	# the Reyes cousin / city buyer: she can jump the chain (straight to Vivian, skipping a hop)
	var jumped := 0
	for k in 12:
		fresh(30)
		GameState.stats["run_id"] = "jump_%d" % k
		LK.move("larkspur_teapot", "elsewhere", "swapline:jo_k", "test")
		if str(LK.entry("larkspur_teapot").next) == "vivian":
			jumped += 1
	check(jumped >= 1, "she sometimes beats the city buyer to a Swapline buyer (%d of 12)" % jumped)

func clock_news_and_notebook() -> void:
	var e := _sold_to_regular("mabel")
	var at := int(e.next_at)
	var news: Array = LC.morning_news([])
	check(news.any(func(l): return str(l).contains("Vivian Thorne was seen asking") and str(l).contains("Mabel")), "the morning after: Vivian seen asking Mabel (%s)" % str(news))
	check(news.any(func(l): return str(l).contains("days") and str(l).contains("unless you get there first")), "with a countdown")
	eq(LC.morning_news([]).filter(func(l): return str(l).contains("seen asking")).size(), 0, "said once")
	var nl: Array = LC.notebook_lines("larkspur_creamer")
	check(str(nl[0]).contains("Vivian's been asking after it") and str(nl[0]).contains("days"), "the notebook's countdown (%s)" % nl[0])
	GameState.day = at - 2
	check(str(LC.notebook_lines("larkspur_creamer")[0]).contains("any day now"), "close to her day: any day now")
	# the real morning rollover queues it for the hub
	fresh(20)
	var inst := GameState.story_give("larkspur_vase", "estate", 0)
	BL.record_sale("theo", inst, 900)
	GameState.minute = 20 * 60
	GameState.autosave_enabled = false
	GameState.pending_events.clear()
	GameState.end_day()
	var lines: Array = []
	for ev in GameState.pending_events:
		if str(ev.get("type", "")) == "lark_news":
			lines.append_array(ev.lines)
	check(lines.any(func(l): return str(l).contains("seen asking")), "end_day queues the word for the hub (%s)" % str(lines))
	GameState.autosave_enabled = true

func story_races() -> void:
	# the cake stand on the hill: a line and a countdown, never a move (w6 decides)
	fresh(20)
	LK.rumour("larkspur_cake_stand")
	var news := days_to(21)
	check(news.any(func(l): return str(l).contains("up on the hill")), "the morning: Vivian seen up on the hill")
	check(str(LC.notebook_lines("larkspur_cake_stand")[0]).contains("week six"), "the notebook's countdown to week six")
	days_to(37)
	eq(LK.state("larkspur_cake_stand"), "rumoured", "no second script: the stand stays where the story put it")
	GameState.flags["beat_w6_vivian_june"] = true
	GameState.flags["vivian_has_stand"] = 1
	GameState.refresh_story_flags()
	eq(LK.holder("larkspur_cake_stand"), "vivian", "w6 decides (she won it)")
	eq(str(LC.notebook_lines("larkspur_cake_stand")[0]), "", "the race line is gone once it's hers")
	# Unit 31C: located -> her bid on the last Saturday
	fresh(76)
	GameState.flags["gus_preview"] = 1
	GameState.refresh_story_flags()
	eq(LK.state("larkspur_vase"), "located", "31C located")
	var n2 := days_to(77)
	check(n2.any(func(l): return str(l).contains("Unit 31C")), "word that Vivian means to bid")
	check(str(LC.notebook_lines("larkspur_vase")[0]).contains("last Saturday"), "the notebook's countdown to the finale")
	days_to(82)
	eq(LK.state("larkspur_vase"), "located", "the finale decides, not the clock")
	# no clock on the teapot / creamer races (their rivals aren't Vivian)
	check(VH.story_clock("larkspur_teapot").is_empty() and VH.story_clock("larkspur_creamer").is_empty(), "only Vivian's own races")

func promise_holds() -> void:
	fresh(34)
	GameState.flags.merge({"june_creamer_hint": 1, "beat_ch2_marisol_sale": true, "reyes_outcome": "kept", "creamer_left_with_family": 1})
	GameState.refresh_story_flags()
	var e := LK.entry("larkspur_creamer")
	check(not bool(e.get("v_clock", false)) and str(e.next) == "reyes_cousin", "Marisol's promise: no Vivian clock")
	check(int(e.next_at) > LC.LETTER_UNTIL, "kept past the letter")
	days_to(LC.LETTER_UNTIL)
	eq(LK.holder("larkspur_creamer"), "reyes_family", "still with the family at the letter")

# =============================================================================================
# 2. Her price
# =============================================================================================
func price_bounds() -> void:
	# her own cake stand (w6): 900, then +5% a week, a quiet month in week 8, never over the ceiling
	fresh(40)
	GameState.flags.merge({"beat_w6_vivian_june": true, "vivian_has_stand": 1})
	GameState.refresh_story_flags()
	var id := "larkspur_cake_stand"
	eq(VH.price_now(id), 900, "won in week six: 900")
	GameState.day = 47
	LC.tick()
	eq(VH.price_now(id), 950, "a week later: 950 (+5%)")
	eq(int(LC.route(id).price), 950, "the route reads it")
	check(not VH.bad_month(), "week 7 is no quiet month")
	GameState.day = 50
	check(VH.bad_month(), "week 8: a quiet month")
	var dip := VH.price_now(id)
	check(dip < 950 and dip >= VH.floor_price(id), "it dips ($%d)" % dip)
	var news := LC.morning_news([])
	check(news.any(func(l): return str(l).contains("Thorne Fine Antiques had a quiet month")), "the Gazette says so")
	check(str(VH.asks_lines(id)[0]).contains("quiet month"), "the notebook says why")
	GameState.day = 57
	check(VH.price_now(id) > dip, "after the quiet month it's back up ($%d)" % VH.price_now(id))
	# every piece, every day to 200: within [floor, ceiling]; climbs outside quiet months
	for pid in LK.PIECES:
		for path in ["story", "sold_high"]:
			fresh(30)
			if path == "sold_high":
				var inst := GameState.story_give(pid, "estate", 0)
				GameState._on_vn_hook("sell_piece", [pid, str(int(LC.CEIL[pid]) + 300), "vivian"])
			else:
				to_vivian(pid, 30)
			var sf := int(LK.entry(pid).get("sold_for", 0))
			var last := 0
			var bad := 0
			for d in range(30, 201):
				GameState.day = d
				LC.tick()
				var p := int(LC.route(pid).price)
				if p > LC.ceiling(pid) or p < int(round(sf * 1.2 / 10.0)) * 10:
					bad += 1
					printerr("%s %s day %d: $%d outside [1.2x %d, %d]" % [pid, path, d, p, sf, LC.ceiling(pid)])
				if not VH.bad_month() and not VH.bad_month(VH.week() - 1) and p < last:
					bad += 1
					printerr("%s %s day %d: fell outside a quiet month ($%d < $%d)" % [pid, path, d, p, last])
				if not VH.bad_month():
					last = p
			eq(bad, 0, "%s (%s): Vivian's price stays within [1.2x sold_for, ceiling] and only dips in a quiet month" % [pid, path])
	# a piece reached along a chain never gets cheaper on the move, even in a quiet month
	fresh(50)
	var inst2 := GameState.story_give("larkspur_vase", "estate", 0)
	BL.record_sale("hank", inst2, 900)
	var pre := int(LK.entry("larkspur_vase").price)
	days_to(int(LK.entry("larkspur_vase").next_at))
	check(int(LC.route("larkspur_vase").price) > pre, "moved to Vivian: dearer than before ($%d > $%d)" % [int(LC.route("larkspur_vase").price), pre])

# =============================================================================================
# 3. Each cashless way back, through LC.recover
# =============================================================================================
func _check_back(id: String, kind: String, inst: Dictionary, m0: int) -> void:
	check(not inst.is_empty(), "%s: %s brings it back" % [kind, id])
	eq(LK.state(id), "yours", "%s: the registry says it's yours" % kind)
	eq(genuine_count(id), 1, "%s: one genuine %s" % [kind, id])
	check(LK.is_genuine(inst) and bool(inst.get("story", false)), "%s: the genuine piece (vouched for by Vivian)" % kind)
	eq(GameState.money, m0, "%s: no money changed hands" % kind)
	check(GameState.flags.has("lk_back_" + id.trim_prefix("larkspur_")), "%s: lk_back flag (LC.recover ran)" % kind)
	check(VH.free_used(id), "%s: marked as its one free way back" % kind)

func cashless_each() -> void:
	# trade
	fresh(40, 50)
	to_vivian("larkspur_sugar_bowl", 30)
	check(not LC.routes("larkspur_sugar_bowl").any(func(rt): return str(rt.kind) == "trade"), "no sketchbook: no trade route")
	GameState.flags["sk_stage"] = 2
	VH.give_sketchbook(25)
	eq(GameState.money, 25, "the box cost $25")
	check(LC.routes("larkspur_sugar_bowl").any(func(rt): return str(rt.kind) == "trade" and int(rt.price) == 0), "the trade is a way back (price 0)")
	var b0 := int(GameState.stats.get("lk_buybacks", 0))
	var m0 := GameState.money
	var inst := VH.trade("larkspur_sugar_bowl")
	_check_back("larkspur_sugar_bowl", "trade", inst, m0)
	eq(int(GameState.stats.get("lk_buybacks", 0)), b0 + 1, "trade: counted by LC.recover")
	check(VH.sketchbook().is_empty(), "trade: the sketchbook went to Vivian")
	eq(int(GameState.flags.sk_stage), 4, "trade: hunt done")
	# wager
	fresh(40, 0)
	to_vivian("larkspur_vase", 30)
	check(LC.routes("larkspur_vase").any(func(rt): return str(rt.kind) == "wager"), "a wager way back this week")
	m0 = GameState.money
	inst = VH.wager_settle("larkspur_vase", true)
	_check_back("larkspur_vase", "wager", inst, m0)
	# proof
	fresh(40, 0)
	to_vivian("larkspur_teapot", 30)
	GameState.flags["lk_window_hint"] = 33
	check(not VH.can_prove("larkspur_teapot"), "no evidence yet: can't prove it")
	var bowl := ItemDB.make_instance("larkspur_sugar_bowl", "estate", RandomNumberGenerator.new())
	var r := RandomNumberGenerator.new()
	r.seed = 5
	ItemDB.appraise(bowl, 0.3, 1, r)   # a Larkspur piece under your loupe
	check(VH.evidence(), "appraisal evidence")
	check(LC.routes("larkspur_teapot").any(func(x): return str(x.kind) == "proof"), "a proof way back")
	m0 = GameState.money
	inst = VH.prove("larkspur_teapot")
	_check_back("larkspur_teapot", "proof", inst, m0)
	check(GameState.flags.has("lk_proof_done"), "proof: once")
	# partner
	fresh(60, 0)
	to_vivian("larkspur_cake_stand", 40)
	check(not VH.can_partner("larkspur_cake_stand"), "not partners: no partner route")
	GameState.flags["vivian_ally"] = 1
	m0 = GameState.money
	inst = VH.partner("larkspur_cake_stand")
	_check_back("larkspur_cake_stand", "partner", inst, m0)
	# the VN hooks do the same
	fresh(40, 0)
	to_vivian("larkspur_creamer", 30)
	GameState.flags["v9_piece"] = "larkspur_creamer"
	GameState._on_vn_hook("rw9", ["wager_win"])
	eq(LK.state("larkspur_creamer"), "yours", "call rw9 wager_win hands it over")

func wager_rules() -> void:
	fresh(40)
	to_vivian("larkspur_vase", 30)
	var a := VH.wager_lot()
	var b := VH.wager_lot()
	eq(str(a.id), str(b.id), "the week's lot is fixed (no re-rolls)")
	check(not LK.is_piece(str(a.id)), "never a Larkspur piece")
	eq(VH.wager_judge(a, {"n_found": 2}), VH.wager_judge(a, {"n_found": 2}), "the judging is deterministic")
	# a careful look does better than none, across weeks
	var wins_care := 0
	var wins_none := 0
	for w in range(6, 40):
		var lot := VH.wager_lot(w)
		if bool(VH.wager_judge(lot, {"n_found": 4, "used_uv": true, "caught_fake": not bool(lot.get("authentic", true))}, w).win):
			wins_care += 1
		if bool(VH.wager_judge(lot, {"n_found": 0}, w).win):
			wins_none += 1
	print("wager: careful look wins %d of 34 weeks, no look %d" % [wins_care, wins_none])
	check(wins_care >= wins_none, "the loupe helps (%d vs %d)" % [wins_care, wins_none])
	check(wins_care >= 8 and wins_care <= 30, "a fair contest, not a sure thing (%d of 34)" % wins_care)
	# losing: coffee, a week's wait, and she gets careless
	GameState.money = 100
	VH.wager_settle("larkspur_vase", false)
	eq(GameState.money, 80, "losing costs the room's coffee")
	check(not VH.wager_open("larkspur_vase"), "one wager a week")
	eq(VH.wager_settle("larkspur_vase", true), {}, "...even a winning one")
	eq(LK.holder("larkspur_vase"), "vivian", "she still has it")
	GameState.money = 5
	GameState.day += 7
	VH.wager_settle("larkspur_vase", false)
	eq(GameState.money, 5, "no coffee money: just pride")
	eq(int(GameState.flags.v9_wager_losses), 2, "two losses in a row")
	# she loosens with each loss: a careless player with no look wins within a few weeks
	fresh(40)
	to_vivian("larkspur_vase", 30)
	var weeks := 0
	while LK.state("larkspur_vase") != "yours" and weeks < 20:
		var j := VH.wager_judge(VH.wager_lot(), {"n_found": 0})
		VH.wager_settle("larkspur_vase", bool(j.win))
		GameState.day += 7
		weeks += 1
	check(LK.state("larkspur_vase") == "yours" and weeks <= 8, "even with no look, a win within 8 weeks (%d)" % weeks)

# =============================================================================================
# 4. No farming
# =============================================================================================
func no_farming() -> void:
	fresh(40, 0)
	to_vivian("larkspur_vase", 30)
	VH.wager_settle("larkspur_vase", true)
	eq(LK.state("larkspur_vase"), "yours", "won it back")
	# sell it to Vivian again: no second free way back for this piece, and buying it back is a loss
	GameState._on_vn_hook("sell_piece", ["larkspur_vase", "1200", "vivian"])
	eq(LK.holder("larkspur_vase"), "vivian", "sold to Vivian")
	GameState.day += 7
	eq(LC.cashless_routes("larkspur_vase"), [], "no cashless route for a piece that came back free once")
	check(not VH.eligible_pieces().has("larkspur_vase"), "not on her wager table")
	check(int(LC.route("larkspur_vase").price) >= 1440, "her price is at least 1.2x what she paid you ($%d)" % int(LC.route("larkspur_vase").price))
	# a piece you sold yourself: no favours (no sell-high, win-back-free loop), only her price
	fresh(30, 100000)
	var vi := GameState.story_give("larkspur_vase", "estate", 0)
	BL.record_sale("hank", vi, 1300)
	days_to(int(LK.entry("larkspur_vase").next_at))
	eq(LK.holder("larkspur_vase"), "vivian", "Hank sold your vase on to Vivian")
	eq(LC.cashless_routes("larkspur_vase"), [], "sold for money: no cashless way back")
	check(VH.wager_settle("larkspur_vase", true).is_empty() and VH.prove("larkspur_vase").is_empty(), "no wager or proof on it either")
	check(str(VH.asks_lines("larkspur_vase")[1]).contains("No favours"), "the notebook says why")
	check(int(LC.route("larkspur_vase").price) >= 1560, "her price: at least 1.2x your sale")
	# one-shot routes stay one-shot
	to_vivian("larkspur_teapot", GameState.day)
	to_vivian("larkspur_creamer", GameState.day)
	GameState.flags["lk_window_hint"] = 1
	GameState.flags["lk_copy_caught"] = 1
	check(not VH.prove("larkspur_teapot").is_empty(), "proof once")
	check(VH.prove("larkspur_creamer").is_empty(), "...not twice")
	GameState.flags["vivian_ally"] = 1
	to_vivian("larkspur_sugar_bowl", GameState.day)
	check(not VH.partner("larkspur_creamer").is_empty(), "partner once")
	check(VH.partner("larkspur_sugar_bowl").is_empty(), "...not twice")
	check(VH.trade("larkspur_sugar_bowl").is_empty(), "no sketchbook: no trade")
	GameState.flags["sk_stage"] = 2
	VH.give_sketchbook(0)
	check(not VH.trade("larkspur_sugar_bowl").is_empty(), "the sketchbook trades once")
	check(VH.give_sketchbook(0).is_empty(), "and there's only one sketchbook")
	eq(int(GameState.stats.get("lk_cashless", 0)), 3, "proof, partner, trade: each once")

# =============================================================================================
# 5. The sketchbook hunt (Dot -> June -> the Gazette -> a Bellweather sale; fallbacks)
# =============================================================================================
func sketchbook_hunt() -> void:
	check(ItemDB.get_def("agnes_sketchbook").size() > 0 and ItemDB.art("agnes_sketchbook") != null, "the sketchbook: item + art")
	var r := RandomNumberGenerator.new()
	var hits := 0
	for i in 4000:
		for src in ["thrift", "estate", "antique", "auction", "online"]:
			if str(ItemDB.roll_item(src, r).get("id", "")) == "agnes_sketchbook":
				hits += 1
	eq(hits, 0, "never in random loot")
	check(not ItemDB.ids_in_category("books_paper").has("agnes_sketchbook"), "never a customer request")
	# Bellweather sale days: Fri/Sat, the family rotation, every few weeks
	var bw: Array = []
	var d := 1
	while d < 120:
		var nb := VH.next_bellweather(d)
		if nb <= 0:
			break
		bw.append(nb)
		d = nb + 1
	print("Bellweather sale days: ", bw)
	check(bw.size() >= 5, "the Bellweather cottage comes round (%s)" % str(bw))
	for x in bw:
		check(int(x - 1) % 7 in [4, 5], "a Friday or Saturday (%d)" % int(x))
	# the stages, the way the hub's beats play them
	fresh(9)
	GameState.story_give("larkspur_sugar_bowl", "estate", 0, "rosalind_hatbox")
	GameState._on_vn_hook("sell_piece", ["larkspur_sugar_bowl", "650", "vivian"])
	days_to(11)
	check(bool(GameState.flags.get("sk_dot_due", false)), "Vivian holds a piece: Dot's word is due")
	var SD = load("res://scenes/hub/story_director.gd")
	var due: Array = SD.morning_beats().map(func(b): return str(b.id))
	check(due.has("rw9_sketchbook_dot"), "the hub plays Dot's beat (%s)" % str(due))
	GameState._on_vn_hook("rw9", ["sk_stage", "1"])
	SD.mark({"id": "rw9_sketchbook_dot"})
	days_to(13)
	check(bool(GameState.flags.get("sk_june_due", false)), "two days on: June's note")
	GameState._on_vn_hook("rw9", ["sk_stage", "2"])
	eq(VH.sk_stage(), 2, "stage 2: the Bellweather cottage")
	check(VH.hunt_line().contains("Bellweather"), "the notebook names the cottage (%s)" % VH.hunt_line())
	var nb2 := VH.next_bellweather(GameState.day)
	var gz := days_to(nb2 - 1)
	check(gz.any(func(l): return str(l).contains("Bellweather cottage")), "the Gazette names the sale")
	# not a Bellweather day: nothing at an ordinary sale (yet)
	GameState.day = nb2 - 1
	check(not VH.bellweather_today(), "the day before: not the cottage")
	GameState.day = nb2
	check(VH.bellweather_today(), "sale day: the cottage")
	GameState._on_vn_hook("rw9", ["sk_give", "25"])
	check(not VH.sketchbook().is_empty() and VH.sk_stage() == 3, "found it")
	# sold by mistake: Marisol finds it again (the trade can't be lost)
	GameState.remove_item(str(VH.sketchbook().uid), "customer:hank")
	days_to(GameState.day + 1)
	eq(VH.sk_stage(), 2, "sold by mistake: back to the hunt")
	check(VH.hunt_line().contains("keeping it back"), "Marisol's keeping it back (%s)" % VH.hunt_line())
	# fallbacks: missed sales -> Marisol keeps it back (any sale) -> drops it at the mall
	fresh(20)
	GameState.flags.merge({"sk_stage": 2, "sk_day": 20})
	GameState.day = 20 + VH.SK_KEPT
	check(VH.hunt_line().contains("keeping it back"), "after %d days: kept back at any sale" % VH.SK_KEPT)
	days_to(20 + VH.SK_DROP)
	check(bool(GameState.flags.get("sk_drop_due", false)), "after %d days: Marisol drops it at the mall" % VH.SK_DROP)
	GameState.money = 0
	GameState._on_vn_hook("rw9", ["sk_give", "0"])
	check(not VH.sketchbook().is_empty(), "always findable, even broke")
	# the window hint, a week after she first holds a piece
	fresh(20)
	to_vivian("larkspur_vase", 20)
	days_to(28)
	check(bool(GameState.flags.get("lk_window_due", false)), "Dot's word on the window creamer is due")

# =============================================================================================
# 6. The careless player: every piece lost, ~$1.7k, the set by continue mode
# =============================================================================================
func careless_path() -> void:
	fresh(1, 1700)
	var f := GameState.flags
	GameState.story_give("larkspur_sugar_bowl", "estate", 0, "rosalind_hatbox")
	# the careless player did put Rosalind's sugar bowl under the loupe once (evidence for later)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	ItemDB.appraise(GameState.inventory.back(), GameState.appraisal_skill(), 0, r)
	GameState.day = 9
	GameState._on_vn_hook("sell_piece", ["larkspur_sugar_bowl", "650", "vivian"])
	f["sold_bowl_to_vivian"] = 1
	var losses := {34: {"june_creamer_hint": 1, "beat_ch2_marisol_sale": true, "reyes_outcome": "walked"},
		40: {"beat_w6_vivian_june": true, "vivian_has_stand": 1},
		46: {"beat_w7_teapot_hunt": true, "teapot_hunt": "x", "teapot_lost": 1},
		58: {"vivian_rival": 1},
		83: {"read_rosalind_letter": 1, "finale_done": 1, "finale_winner": "vivian", "finale_result": "lost_vivian"}}
	var log: Array = []
	var bought := false
	var done_day := 0
	GameState.money = 0
	for d in range(10, 161):
		GameState.day = d
		LC.morning_news(LC.tick())
		if d == 84:
			GameState.money = 1700   # the careless player's week-12 bank
		if losses.has(d):
			f.merge(losses[d])
			GameState.refresh_story_flags()
		# the hub's beats
		var SD = load("res://scenes/hub/story_director.gd")
		for b in SD.morning_beats():
			var bid := str(b.id)
			if bid.begins_with("rw9_"):
				SD.mark(b)
				match bid:
					"rw9_sketchbook_dot": GameState._on_vn_hook("rw9", ["sk_stage", "1"])
					"rw9_sketchbook_june": GameState._on_vn_hook("rw9", ["sk_stage", "2"])
					"rw9_dot_window": GameState._on_vn_hook("rw9", ["window_hint"])
					"rw9_sketchbook_drop": GameState._on_vn_hook("rw9", ["sk_give", "0"])
				log.append("d%d beat %s" % [d, bid])
		var wd := (d - 1) % 7
		# a careless player goes to an estate sale now and then (Saturdays)
		if wd == 5 and VH.sk_stage() == 2 and (VH.bellweather_today() or d >= int(f.get("sk_day", 0)) + VH.SK_KEPT):
			GameState._on_vn_hook("rw9", ["sk_give", "25"])
			log.append("d%d sketchbook found" % d)
		# Pellerin's on Saturdays: Vivian's table
		if wd == 5 and VH.table_due():
			f["lk_vtable_week"] = VH.week()
			var el := VH.eligible_pieces()
			if not el.is_empty():
				var id := str(el[0])
				if VH.can_trade(id):
					VH.trade(id)
					log.append("d%d trade %s" % [d, id])
				elif VH.can_prove(id):
					VH.prove(id)
					log.append("d%d proof %s" % [d, id])
				elif VH.wager_open(id):
					var j := VH.wager_judge(VH.wager_lot(), {"n_found": 1})
					VH.wager_settle(id, bool(j.win))
					log.append("d%d wager %s %s" % [d, id, "won" if bool(j.win) else "lost"])
			# and one piece bought outright, once, when the bank allows
			if not bought:
				for id in LK.PIECES:
					if VH.vivian_holds(id) and GameState.money >= int(LC.route(id).price):
						LC.recover(id)
						bought = true
						log.append("d%d bought %s" % [d, id])
						break
		if LK.count_yours() == 5 and done_day == 0:
			done_day = d
	print("careless path: ", log)
	print("careless path: set complete on day %d, $%d left" % [done_day, GameState.money])
	eq(LK.count_yours(), 5, "the careless player has the whole set by day 160")
	check(done_day >= 83 and done_day <= 160, "in continue mode (day %d)" % done_day)
	check(int(GameState.stats.get("lk_cashless", 0)) >= 3, "mostly by cashless routes (%d)" % int(GameState.stats.get("lk_cashless", 0)))
	for id in LK.PIECES:
		eq(genuine_count(id), 1, "careless: one genuine %s" % id)

# =============================================================================================
# 7. Save / load, old saves
# =============================================================================================
func save_load() -> void:
	fresh(40)
	GameState.autosave_enabled = false
	to_vivian("larkspur_vase", 30)
	var inst := GameState.story_give("larkspur_creamer", "estate", 0)
	BL.record_sale("mabel", inst, 300)
	GameState.flags.merge({"sk_stage": 2, "sk_day": 35, "v9_wager_week": 6, "v9_wager_losses": 1, "lk_window_hint": 36})
	VH.give_sketchbook(25)
	LC.morning_news(LC.tick())
	var before := JSON.stringify(GameState.larkspur)
	var p0 := VH.price_now("larkspur_vase")
	var asks := VH.asks_lines("larkspur_vase")
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "loads")
	eq(JSON.stringify(GameState.larkspur), before, "the registry (clock, her base price) survives")
	eq(VH.price_now("larkspur_vase"), p0, "her price survives")
	eq(VH.asks_lines("larkspur_vase"), asks, "her asks survive")
	eq(VH.sk_stage(), 3, "the hunt survives")
	check(not VH.sketchbook().is_empty(), "the sketchbook survives")
	eq(int(GameState.flags.get("v9_wager_losses", 0)), 1, "her streak survives")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))
	GameState.autosave_enabled = true

func old_saves() -> void:
	# a step-8 save: plan_v 2, no Vivian fields
	fresh(40)
	GameState.autosave_enabled = false
	to_vivian("larkspur_cake_stand", 35)
	GameState.day = 40
	var inst := GameState.story_give("larkspur_teapot", "estate", 0)
	BL.record_sale("priya", inst, 480)
	for id in LK.PIECES:
		var e := LK.entry(id)
		e["plan_v"] = 2
		for k in ["v_clock", "v_base", "v_told", "free_back"]:
			e.erase(k)
	var old_price := int(LK.entry("larkspur_teapot").price)
	var d := GameState._to_dict()
	var fl := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	fl.store_string(JSON.stringify(d))
	fl.close()
	GameState.new_game()
	check(GameState.load_game(7), "a step-8 save loads")
	eq(int(LK.entry("larkspur_teapot").plan_v), LC.PLAN_V, "re-planned with Vivian's clock")
	check(int(LK.entry("larkspur_teapot").price) >= old_price, "never cheaper for it ($%d >= $%d)" % [int(LK.entry("larkspur_teapot").price), old_price])
	eq(str(LK.entry("larkspur_teapot").next), "vivian", "Priya's teapot: Vivian next")
	check(int(LK.entry("larkspur_teapot").next_at) > GameState.day, "in the future")
	check(VH.price_now("larkspur_cake_stand") >= 900, "Vivian's cake stand keeps her price")
	eq(VH.sk_stage(), 0, "no hunt yet")
	check(not VH.free_used("larkspur_cake_stand"), "no free way back used")
	eq(VH.asks_lines("larkspur_teapot"), [], "no asks for Priya's piece")
	check(not VH.asks_lines("larkspur_cake_stand").is_empty(), "asks for Vivian's")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))
	GameState.autosave_enabled = true

# =============================================================================================
# 8. Scenes and the table's menu
# =============================================================================================
func scenes_and_table() -> void:
	for sc in ["rw9_vivian", "rw9_sketchbook", "rw9_sketchbook_dot", "rw9_sketchbook_june", "rw9_sketchbook_drop", "rw9_dot_window"]:
		var d := VNParser.parse(FileAccess.get_file_as_string("res://data/story/%s.vn" % sc))
		check((d.errors as Array).is_empty(), "%s parses" % sc)
		if sc == "rw9_vivian":
			for l in ["table_open", "table_quiet", "trade", "wager_intro", "wager_win", "wager_lose", "proof", "partner"]:
				check(d.labels.has(l), "rw9_vivian: label %s" % l)
		if sc == "rw9_sketchbook":
			for l in ["find_bellweather", "find_kept"]:
				check(d.labels.has(l), "rw9_sketchbook: label %s" % l)
	GameState.flags["v9_piece"] = "larkspur_cake_stand"
	eq(VN._interp("The {v_piece}. Take it."), "The cake stand. Take it.", "{v_piece} names the piece")
	# the table's menu
	fresh(40, 0)
	to_vivian("larkspur_cake_stand", 30)
	var labels: Array = VH.table_options().map(func(o): return str(o[1]))
	check(VH.table_due(), "broke, but a wager is open: her table is due")
	eq(labels, ["wager", "done"], "broke: wager only")
	GameState.money = 5000
	GameState.flags.merge({"sk_stage": 2, "lk_window_hint": 1, "lk_copy_caught": 1, "vivian_ally": 1})
	VH.give_sketchbook(25)
	labels = VH.table_options().map(func(o): return str(o[1]))
	eq(labels, ["buy", "trade", "wager", "proof", "partner", "done"], "everything on the table")
	GameState.flags["lk_vtable_week"] = VH.week()
	check(not VH.table_due(), "once a week")
	# the notebook's asks
	var asks := VH.asks_lines("larkspur_cake_stand")
	print("asks: ", asks)
	check(str(asks[0]).begins_with("Her price: $"), "her price first")
	for want in ["Trade:", "Wager:", "Proof:", "Partners:"]:
		check(asks.any(func(l): return str(l).begins_with(want)), "asks list %s" % want)
	var nl: Array = LC.notebook_lines("larkspur_cake_stand")
	check(nl.size() == 3 and str(nl[1]).contains("Vivian's table"), "notebook: the way back + asks (%s)" % str(nl))
