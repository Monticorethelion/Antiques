extends "res://tools/test_base.gd"
## Rework step 9: Vivian hunts on her own clock, and the ways back from her (autoload/vivian_hunt.gd).
## - the clock races both ways: you get there first (she never has it) / she does (a purchase, LK.move);
##   it often loses to the holder's own move, so chains still play out (Lucía, the city buyer, June);
##   the morning's "Vivian was seen asking" word and the notebook's countdown; the authored races (cake
##   stand on the hill, Unit 31C) get a line and a countdown but no second script; Marisol's promise holds;
##   an old save re-planned on load starts her clock that day
## - her price: climbs weekly while she holds a piece, dips for a week or so after she pays out for
##   another piece (the Gazette), always within LC.ceiling and at least 1.2x what you sold it for
## - letting her take a piece always costs more than beating her to it (her price, the wager's deal at
##   what she paid plus her trouble, plus stakes lost), across holders and seeds
## - the wager: a stake (cash or stock) and a figure picked from Gus's four brackets, informed by the loupe;
##   win rates by care; she loosens after losses
## - proof told quietly (free) or in front of the gate (her cost, colder); her own genuine creamer
## - the sketchbook is a keepsake: no shop, Dot, Swapline or collector sells it; never free
## - a careless player (~$1.7k at week 12, every piece lost) completes the set in continue mode
## - save/load; old saves; the scenes and the table's menu

const LK := preload("res://autoload/larkspur.gd")
const LC := preload("res://autoload/lark_chains.gd")
const VH := preload("res://autoload/vivian_hunt.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const SW := preload("res://scenes/booth/swapline_market.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")

const RUN_ID := "rw9_fixed_run"

func run() -> void:
	BL.register_cast()
	clock_you_first()
	clock_vivian_first()
	clock_variety()
	clock_news_and_notebook()
	story_races()
	promise_holds()
	price_bounds()
	dip_after_purchase()
	cashless_each()
	wager_deal()
	wager_rules()
	wager_rates()
	costs_more_than_beating_her()
	proof_branches()
	no_farming()
	sketchbook_keepsake()
	sketchbook_hunt()
	# (the wager is dice, and one careless player in many can lose it all the way to the end: fifteen of them)
	var done := 0
	for k in 15:
		done += 1 if careless_path(RUN_ID if k == 0 else "careless_%d" % k) > 0 else 0
	check(done >= 12, "careless players get the whole set by day 260, in continue mode (%d of 15)" % done)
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

## Plain stock for stakes: n pieces, roughly `each` dollars of book value apiece.
func give_stock(n: int, seed_v := 3) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var out: Array = []
	var guard := 0
	while out.size() < n and guard < 400:
		guard += 1
		var it := ItemDB.roll_item("estate", r, {"no_story": true, "min_value": 60, "min_rarity": 2})
		if it.is_empty() or LK.is_piece(str(it.id)):
			continue
		it["authentic"] = true
		GameState.add_item(it)
		out.append(it)
	return out

# =============================================================================================
# 1. The clock
# =============================================================================================
## A regular holds the creamer; her day is the sooner of her clock and the regular's own hold.
func _sold_to_regular(cid := "mabel") -> Dictionary:
	fresh(20)
	var inst := GameState.story_give("larkspur_creamer", "estate", 0)
	BL.record_sale(cid, inst, 300)
	return LK.entry("larkspur_creamer")

func clock_you_first() -> void:
	for cid in ["mabel", "hank", "theo", "priya", "walt", "celeste"]:
		var e := _sold_to_regular(cid)
		var vd := VH.clock_days("larkspur_creamer", "customer:" + cid, 0)
		check(vd >= 10 and vd <= 18, "%s: Vivian needs 10-18 days to reach a regular (%d)" % [cid, vd])
		eq(str(e.next), "vivian", "%s: the creamer's next stop is Vivian" % cid)
		var hold := LC.hold_days("larkspur_creamer", "customer:" + cid, 0)
		eq(int(e.next_at), 20 + mini(vd, hold), "%s: she gets there on the sooner of her clock and the regular's hold" % cid)
		eq(bool(e.get("v_beat", false)), vd < hold, "%s: v_beat says whether her clock beat the hold" % cid)
		# you get there first: the day before her day, buy it back from the regular
		var at := int(e.next_at)
		days_to(at - 1)
		eq(LK.holder("larkspur_creamer"), "customer:" + cid, "%s: still with the regular the day before" % cid)
		var got := LC.recover("larkspur_creamer")
		check(not got.is_empty() and LK.state("larkspur_creamer") == "yours", "%s: you got there first" % cid)
		days_to(at + 20)
		eq(LK.state("larkspur_creamer"), "yours", "%s: Vivian never has it" % cid)
		eq(genuine_count("larkspur_creamer"), 1, "%s: one genuine creamer" % cid)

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
	# June's back room: Vivian sometimes buys from June before June's own hold is up
	var cut := 0
	var seen := 0
	for k in 24:
		fresh(20)
		GameState.stats["run_id"] = "june_%d" % k
		var inst := GameState.story_give("larkspur_teapot", "estate", 0)
		GameState.remove_item(str(inst.uid))   # an unnamed sale -> June within days
		days_to(30)
		if LK.holder("larkspur_teapot") != "june":
			continue
		seen += 1
		var je := LK.entry("larkspur_teapot")
		eq(str(je.next), "vivian", "June's piece goes to Vivian next")
		var hold := LC.hold_days("larkspur_teapot", "june", int(je.moves))
		if int(je.next_at) < int(je.since) + hold:
			cut += 1
		days_to(int(je.next_at))
		eq(LK.holder("larkspur_teapot"), "vivian", "Vivian bought it from June's back room")
	check(cut >= 2 and cut < seen, "her clock cuts June's hold short in some saves, not all (%d of %d)" % [cut, seen])

## Her clock vs the holders' own moves, across holder kinds and seeds: she's a real deadline, but the
## chains still play out often (step 8's variety: Lucía, the city buyer, June's back room).
func clock_variety() -> void:
	var kinds := {"customer:mabel": "larkspur_creamer", "june": "larkspur_teapot", "reyes_family": "larkspur_creamer",
		"reyes_cousin": "larkspur_creamer", "swapline:jo_k": "larkspur_teapot", "city_buyer": "larkspur_teapot", "collector:x": "larkspur_vase"}
	var tot := 0
	var beat := 0
	var rows: Array = []
	for who in kinds:
		var b := 0
		for k in 30:
			fresh(30)
			GameState.stats["run_id"] = "var_%d" % k
			LK.move(str(kinds[who]), "elsewhere", str(who), "test")
			if bool(LK.entry(str(kinds[who])).get("v_beat", false)):
				b += 1
		rows.append("%s %d/30" % [who, b])
		tot += 30
		beat += b
	print("clock variety (her clock beats the holder's own move): ", rows, " overall %d%%" % int(100.0 * beat / tot))
	check(beat >= tot * 0.2 and beat <= tot * 0.5, "she beats the holder's own move in 20-50%% of chains (%d of %d)" % [beat, tot])
	# a chain that plays out: the Reyes family -> Lucía, Swapline -> the city buyer, in some seeds
	var cousin := 0
	var city := 0
	for k in 30:
		fresh(30)
		GameState.stats["run_id"] = "chain_%d" % k
		LK.move("larkspur_creamer", "elsewhere", "reyes_family", "test")
		LK.move("larkspur_teapot", "elsewhere", "swapline:jo_k", "test")
		days_to(70)
		for h in LK.entry("larkspur_creamer").history:
			if str(h.get("to", h.get("holder", ""))) == "reyes_cousin":
				cousin += 1
				break
		for h in LK.entry("larkspur_teapot").history:
			if str(h.get("to", h.get("holder", ""))) == "city_buyer":
				city += 1
				break
	print("chains that play out (of 30): Lucía %d, the city buyer %d" % [cousin, city])
	check(cousin >= 10 and city >= 10, "step 8's chains still play out often (Lucía %d, city buyer %d of 30)" % [cousin, city])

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
	# her own cake stand (w6): 900 (the week she bought it: no dip on that one), then +5% a week
	fresh(40)
	GameState.flags.merge({"beat_w6_vivian_june": true, "vivian_has_stand": 1})
	GameState.refresh_story_flags()
	var id := "larkspur_cake_stand"
	eq(VH.spent_day(), 40, "she paid out for it on day 40")
	check(VH.short_of_cash(), "short of cash after buying it")
	eq(VH.price_now(id), 900, "won in week six: 900 (no dip on the piece she just bought)")
	GameState.day = 47
	LC.tick()
	eq(VH.price_now(id), 950, "a week later: 950 (+5%)")
	eq(int(LC.route(id).price), 950, "the route reads it")
	check(not VH.dipped(id), "no dip on the piece she just bought")
	GameState.day = 51
	check(not VH.short_of_cash(), "her spending's dip is over after %d days" % VH.DIP_DAYS)
	# every piece, every day to 200: within [floor, ceiling]; it only falls while she's short of cash
	# (another piece reaches her every 40 days)
	for pid in LK.PIECES:
		for path in ["story", "sold_high"]:
			fresh(30)
			if path == "sold_high":
				GameState.story_give(pid, "estate", 0)
				GameState._on_vn_hook("sell_piece", [pid, str(int(LC.CEIL[pid]) + 300), "vivian"])
			else:
				to_vivian(pid, 30)
			var other := str(LK.PIECES[(LK.PIECES.find(pid) + 1) % LK.PIECES.size()])
			var sf := int(LK.entry(pid).get("sold_for", 0))
			var last := 0
			var bad := 0
			var dips := 0
			for d in range(30, 201):
				GameState.day = d
				if d % 40 == 0:
					# another piece reaches her: she's paid out (a purchase), short of cash for a while
					LK.move(other, "elsewhere", "customer:hank", "test")
					LK.move(other, "elsewhere", "vivian", "test")
				LC.tick()
				var p := int(LC.route(pid).price)
				if p > LC.ceiling(pid) or p < int(round(sf * 1.2 / 10.0)) * 10 or p < VH.floor_price(pid):
					bad += 1
					printerr("%s %s day %d: $%d outside [floor %d, %d]" % [pid, path, d, p, VH.floor_price(pid), LC.ceiling(pid)])
				if VH.dipped(pid):
					dips += 1
				elif p < last:
					bad += 1
					printerr("%s %s day %d: fell without a reason ($%d < $%d)" % [pid, path, d, p, last])
				if not VH.dipped(pid):
					last = p
			eq(bad, 0, "%s (%s): Vivian's price stays within [floor, ceiling] and only dips after she pays out" % [pid, path])
			check(dips >= VH.DIP_DAYS, "%s (%s): her spending dips it sometimes (%d days)" % [pid, path, dips])
	# a piece reached along a chain never gets cheaper on the move
	fresh(50)
	var inst2 := GameState.story_give("larkspur_vase", "estate", 0)
	BL.record_sale("hank", inst2, 900)
	var pre := int(LK.entry("larkspur_vase").price)
	days_to(int(LK.entry("larkspur_vase").next_at))
	check(int(LC.route("larkspur_vase").price) > pre, "moved to Vivian: dearer than before ($%d > $%d)" % [int(LC.route("larkspur_vase").price), pre])

## Her spending drives the dip: she buys the teapot, and the cake stand she already had is ~20% down for
## DIP_DAYS; the Gazette names what she bought; then it's back up.
func dip_after_purchase() -> void:
	fresh(40)
	GameState.flags.merge({"beat_w6_vivian_june": true, "vivian_has_stand": 1})
	GameState.refresh_story_flags()
	days_to(60)
	check(not VH.short_of_cash(), "day 60: flush")
	# a regular's teapot: her clock / the regular's hold brings it to her
	var t := GameState.story_give("larkspur_teapot", "estate", 0)
	BL.record_sale("priya", t, 500)
	var at := int(LK.entry("larkspur_teapot").next_at)
	days_to(at - 1)
	var before := VH.price_now("larkspur_cake_stand")
	var news := days_to(at)
	eq(LK.holder("larkspur_teapot"), "vivian", "she bought the teapot (day %d)" % at)
	eq(VH.spent_day(), at, "her spending is dated")
	check(news.any(func(l): return str(l).contains("quiet month") and str(l).contains("teapot")), "the Gazette: she's just paid out for the teapot (%s)" % str(news))
	var dip := VH.price_now("larkspur_cake_stand")
	print("dip: cake stand $%d -> $%d the morning she bought the teapot" % [before, dip])
	check(dip <= int(round(before * 0.85)) and dip >= VH.floor_price("larkspur_cake_stand"), "her other piece is ~20%% down ($%d -> $%d)" % [before, dip])
	check(not VH.dipped("larkspur_teapot"), "not the piece she just bought")
	check(str(VH.asks_lines("larkspur_cake_stand")[0]).contains("paid out"), "the notebook says why")
	check(VH.table_prompt().contains("paid out for the teapot"), "her table says so (%s)" % VH.table_prompt())
	eq(LC.morning_news([]).filter(func(l): return str(l).contains("quiet month")).size(), 0, "said once")
	days_to(at + VH.DIP_DAYS)
	check(not VH.short_of_cash() and VH.price_now("larkspur_cake_stand") > dip, "after %d days it's back up ($%d)" % [VH.DIP_DAYS, VH.price_now("larkspur_cake_stand")])

# =============================================================================================
# 3. The ways back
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
	# proof (quietly)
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

## The wager's stake and deal: a win doesn't hand it over free, it sells at what she paid plus her
## trouble (and never more than her price); pay now or later.
func wager_deal() -> void:
	fresh(40, 2000)
	to_vivian("larkspur_vase", 30)
	var p := VH.price_now("larkspur_vase")
	eq(VH.stake_cash("larkspur_vase"), int(round(p * 0.4 / 10.0)) * 10, "the cash stake: 40%% of her price ($%d)" % VH.stake_cash("larkspur_vase"))
	var w := LC.routes("larkspur_vase").filter(func(rt): return str(rt.kind) == "wager")
	check(w.size() == 1 and int(w[0].price) == VH.deal_quote("larkspur_vase"), "the wager route carries the deal price")
	var q := VH.deal_quote("larkspur_vase")
	eq(q, mini(int(round(VH.her_cost("larkspur_vase") * VH.WIN_MARKUP / 10.0)) * 10, p), "the deal: what she paid plus her trouble ($%d of $%d)" % [q, p])
	check(q < p, "a win is worth having (deal $%d < her price $%d)" % [q, p])
	var m0 := GameState.money
	var res := VH.wager_settle("larkspur_vase", true)
	check(bool(res.get("win", false)) and int(res.deal) == q, "a win sets the deal")
	eq(GameState.money, m0, "a win costs nothing yet (stake kept)")
	eq(LK.holder("larkspur_vase"), "vivian", "...and doesn't hand it over free")
	eq(VH.price_now("larkspur_vase"), q, "her price for it is now the deal")
	check(bool(GameState.flags.get("v9_deal_afford", false)), "you can pay it now")
	check(not VH.wager_open("larkspur_vase"), "no second wager on a piece with a deal")
	GameState.day += 7
	check(not VH.wager_pieces(false).has("larkspur_vase"), "not on next week's wager either")
	eq(VH.price_now("larkspur_vase"), q, "the deal holds next week")
	GameState.flags["v9_piece"] = "larkspur_vase"
	GameState._on_vn_hook("rw9", ["pay_deal"])
	eq(LK.state("larkspur_vase"), "yours", "call rw9 pay_deal buys it")
	eq(GameState.money, m0 - q, "for the deal price")
	eq(genuine_count("larkspur_vase"), 1, "the genuine vase")
	# short of money: the deal waits on her table; she keeps her word
	fresh(40, 100)
	to_vivian("larkspur_teapot", 30)
	give_stock(6)
	check(VH.can_stake("larkspur_teapot") and GameState.money < VH.stake_cash("larkspur_teapot"), "broke, but stock covers the stake")
	var st := VH.default_stake("larkspur_teapot")
	eq(str(st.kind), "stock", "staking stock")
	check(int(st.amount) >= VH.stake_cash("larkspur_teapot"), "stock worth the stake ($%d >= $%d)" % [int(st.amount), VH.stake_cash("larkspur_teapot")])
	VH.wager_settle("larkspur_teapot", true)
	check(not bool(GameState.flags.get("v9_deal_afford", false)), "can't pay the deal today")
	check(VH.pay_deal("larkspur_teapot").is_empty(), "pay_deal refuses without the money")
	GameState.money = 5000
	check(not VH.pay_deal("larkspur_teapot").is_empty(), "...and takes it later")
	# losing: she keeps the stake (cash), and the stock version
	fresh(40, 2000)
	to_vivian("larkspur_creamer", 30)
	var sc := VH.stake_cash("larkspur_creamer")
	res = VH.wager_settle("larkspur_creamer", false)
	eq(GameState.money, 2000 - sc, "lost: she keeps the cash stake ($%d)" % sc)
	eq(int(res.lost), sc, "the result says what went")
	fresh(40, 0)
	to_vivian("larkspur_creamer", 30)
	give_stock(6)
	var n0 := GameState.inventory.size()
	var stk := VH.default_stake("larkspur_creamer")
	VH.wager_settle("larkspur_creamer", false)
	eq(GameState.inventory.size(), n0 - (stk.uids as Array).size(), "lost: she keeps the staked stock")
	for u in stk.uids:
		check(GameState.get_item(str(u)).is_empty(), "staked piece gone")
	# nothing to stake: no wager
	fresh(40, 0)
	to_vivian("larkspur_creamer", 30)
	check(not VH.can_stake("larkspur_creamer"), "nothing to stake")
	check(VH.wager_settle("larkspur_creamer", true).is_empty(), "no stake, no wager")
	eq(VH.wager_pieces(), [], "no stakeable piece on her wager table")

func wager_rules() -> void:
	fresh(40)
	to_vivian("larkspur_vase", 30)
	var a := VH.wager_lot()
	var b := VH.wager_lot()
	eq(str(a.id), str(b.id), "the week's lot is fixed (no re-rolls)")
	check(not LK.is_piece(str(a.id)), "never a Larkspur piece")
	eq(VH.wager_judge(a, {"n_found": 2}), VH.wager_judge(a, {"n_found": 2}), "the judging is deterministic")
	# Gus's sheet: four brackets, rising, the paperwork inside them
	for w in range(6, 60):
		var lot := VH.wager_lot(w)
		var rd := VH.wager_read(lot, {"n_found": 2}, w)
		var br: Array = rd.brackets
		var ok := br.size() == 4 and int(rd.truth) >= int(br[0].lo) and int(rd.truth) <= int(br[3].hi)
		for i in 4:
			ok = ok and int(br[i].lo) < int(br[i].hi) and (i == 0 or int(br[i].lo) == int(br[i - 1].hi)) and int(br[i].mid) > int(br[i].lo) and int(br[i].mid) < int(br[i].hi)
		ok = ok and int(rd.lo) < int(rd.hi) and (rd.fits as Array).size() == 4
		if not ok:
			check(false, "week %d: Gus's sheet is four rising brackets around the paperwork (%s)" % [w, str(rd)])
	# picking a bracket matters: the one with the paperwork in it wins more than one that doesn't
	var right_w := 0
	var wrong_w := 0
	for w in range(6, 60):
		var lot := VH.wager_lot(w)
		var rd := VH.wager_read(lot, {"n_found": 2}, w)
		for i in 4:
			var inside: bool = int(rd.truth) >= int(rd.brackets[i].lo) and (int(rd.truth) < int(rd.brackets[i].hi) or i == 3)
			if bool(VH.wager_judge(lot, {"n_found": 2}, w, i).win):
				if inside:
					right_w += 1
				else:
					wrong_w += 1
	print("wager: the right bracket wins %d of 54 weeks; a wrong one wins %d of 162 tries" % [right_w, wrong_w])
	check(right_w >= 30 and wrong_w * 3 < right_w * 2, "your choice of bracket decides it (%d right / %d wrong)" % [right_w, wrong_w])
	# one wager a week; a loss loosens her
	GameState.money = 5000
	VH.wager_settle("larkspur_vase", false)
	check(not VH.wager_open("larkspur_vase"), "one wager a week")
	eq(VH.wager_settle("larkspur_vase", true), {}, "...even a winning one")
	eq(LK.holder("larkspur_vase"), "vivian", "she still has it")
	GameState.day += 7
	VH.wager_settle("larkspur_vase", false)
	eq(int(GameState.flags.v9_wager_losses), 2, "two losses in a row")

## Win rates by care (bot: writes the bracket its notes point to), with and without a losing streak.
func _rate(perf_for: Callable, losses: int, weeks := 120) -> float:
	var wins := 0
	for w in range(6, 6 + weeks):
		GameState.flags["v9_wager_losses"] = losses
		var lot := VH.wager_lot(w)
		if bool(VH.wager_judge(lot, perf_for.call(lot, w), w).win):
			wins += 1
	return float(wins) / weeks

func wager_rates() -> void:
	fresh(40)
	var careful := func(lot, _w): return {"n_found": 4, "used_uv": true, "used_books": true, "caught_fake": not bool(lot.get("authentic", true))}
	var average := func(lot, w): return {"n_found": 2, "used_uv": false, "caught_fake": not bool(lot.get("authentic", true)) and int(w) % 2 == 0}
	var careless := func(_lot, _w): return {"n_found": 0}
	var rc := _rate(careful, 0)
	var ra := _rate(average, 0)
	var rn := _rate(careless, 0)
	var rn3 := _rate(careless, 3)
	var rc2 := _rate(careful, 2)
	print("wager win rates (120 weeks): careful %d%%, average %d%%, careless %d%%; careless after 3 losses %d%%, careful after 2 %d%%" % [int(rc * 100), int(ra * 100), int(rn * 100), int(rn3 * 100), int(rc2 * 100)])
	check(rc > ra and ra > rn, "the loupe pays: careful > average > careless")
	check(rc >= 0.4 and rc <= 0.75, "a careful look: a fair contest, not a sure thing (%d%%)" % int(rc * 100))
	check(rn >= 0.08 and rn <= 0.4, "no look: long odds, not hopeless (%d%%)" % int(rn * 100))
	check(rn3 > rn + 0.1, "she loosens after losses (%d%% -> %d%%)" % [int(rn * 100), int(rn3 * 100)])
	# notes: a careful look narrows them (fewer brackets fit) and points at the right bracket more often
	var fit_c := 0
	var fit_n := 0
	var hit_c := 0
	var hit_n := 0
	for w in range(6, 126):
		var lot := VH.wager_lot(w)
		var c := VH.wager_read(lot, careful.call(lot, w), w)
		var n := VH.wager_read(lot, careless.call(lot, w), w)
		fit_c += (c.fits as Array).count(true)
		fit_n += (n.fits as Array).count(true)
		var t := int(c.truth)
		if t >= int(c.brackets[int(c.hunch)].lo) and t <= int(c.brackets[int(c.hunch)].hi):
			hit_c += 1
		if t >= int(n.brackets[int(n.hunch)].lo) and t <= int(n.brackets[int(n.hunch)].hi):
			hit_n += 1
	print("wager notes: brackets that fit, careful %.1f vs careless %.1f; notes point right %d vs %d of 120" % [fit_c / 120.0, fit_n / 120.0, hit_c, hit_n])
	check(fit_c < fit_n and hit_c > hit_n, "a careful look narrows the notes and points at the right bracket more")
	# a careless player with stock to stake wins within a few weeks (she loosens)
	fresh(40, 0)
	to_vivian("larkspur_creamer", 30)
	give_stock(12)
	var weeks := 0
	while not VH.has_deal("larkspur_creamer") and weeks < 20:
		var j := VH.wager_judge(VH.wager_lot(), {"n_found": 0})
		VH.wager_settle("larkspur_creamer", bool(j.win))
		GameState.day += 7
		weeks += 1
	print("careless wager: a win after %d weeks, $%d of stock staked and lost" % [weeks, int(GameState.stats.get("v9_stakes_lost", 0))])
	check(VH.has_deal("larkspur_creamer") and weeks <= 10, "even with no look, a win within 10 weeks (%d)" % weeks)

## Getting there first is always cheapest. For pieces lost in the story (no sale of yours: the wager is
## open) and pieces you sold, across holder kinds and seeds: the holder's price the day before she
## arrives vs every way back from her that costs money (her price, any day of the next 8 weeks including
## a dip; the wager's deal; the careful player's expected wager cost with stakes lost).
func costs_more_than_beating_her() -> void:
	var cases := [["larkspur_creamer", "reyes_family"], ["larkspur_creamer", "reyes_cousin"], ["larkspur_teapot", "city_buyer"],
		["larkspur_teapot", "swapline:jo_k"], ["larkspur_vase", "collector:x"], ["larkspur_sugar_bowl", "june"],
		["larkspur_cake_stand", "customer:hank"], ["larkspur_vase", "other_dealer"]]
	var rows: Array = []
	var bad := 0
	var careful := func(lot, _w): return {"n_found": 4, "used_uv": true, "used_books": true, "caught_fake": not bool(lot.get("authentic", true))}
	for c in cases:
		var id := str(c[0])
		var sum_h := 0.0
		var sum_wager := 0.0
		var sum_buy := 0.0
		var n := 0
		for k in 6:
			fresh(30, 100000)
			GameState.stats["run_id"] = "cost_%d" % k
			LK.move(id, "elsewhere", str(c[1]), "test")
			# follow the chain to the day before she has it
			var guard := 0
			while LK.holder(id) != "vivian" and guard < 6:
				guard += 1
				var e := LK.entry(id)
				if str(e.next) == "vivian":
					days_to(int(e.next_at) - 1)
					break
				days_to(int(e.next_at))
			if LK.holder(id) == "vivian":
				continue
			var h := int(LK.entry(id).price)   # what getting there first costs
			days_to(GameState.day + 1)
			if LK.holder(id) != "vivian":
				continue
			n += 1
			sum_h += h
			var lowest := 1 << 30
			var d0 := GameState.day
			# her price over the next 8 weeks, with another piece reaching her (a dip) on the way
			var other := "larkspur_teapot" if id != "larkspur_teapot" else "larkspur_creamer"
			for d in range(d0, d0 + 56):
				GameState.day = d
				if d == d0 + 9:
					LK.move(other, "elsewhere", "vivian", "test")
				LC.tick()
				lowest = mini(lowest, VH.price_now(id))
			GameState.day = d0
			LK.move(other, "unknown", "", "test")
			var q := VH.deal_quote(id)
			# a careful player's wager: cash stakes until a win, then the deal
			var spent := 0
			var wk := 0
			GameState.flags["v9_wager_losses"] = 0
			while wk < 30:
				var j := VH.wager_judge(VH.wager_lot(VH.week() + wk), careful.call(VH.wager_lot(VH.week() + wk), VH.week() + wk), VH.week() + wk)
				if bool(j.win):
					break
				spent += VH.stake_cash(id)
				GameState.flags["v9_wager_losses"] = int(GameState.flags.v9_wager_losses) + 1
				wk += 1
			GameState.flags["v9_wager_losses"] = 0
			sum_wager += spent + q
			sum_buy += lowest
			if lowest <= h or q <= h:
				bad += 1
				printerr("%s via %s seed %d: beating her $%d, her lowest price $%d, the wager's deal $%d" % [id, str(c[1]), k, h, lowest, q])
		if n > 0:
			rows.append("%s via %s: first $%d / her lowest $%d / careful wager $%d (n=%d)" % [id.trim_prefix("larkspur_"), str(c[1]), int(sum_h / n), int(sum_buy / n), int(sum_wager / n), n])
			check(sum_wager / n > sum_h / n, "%s via %s: the wager costs a careful player more than getting there first ($%d > $%d)" % [id, str(c[1]), int(sum_wager / n), int(sum_h / n)])
	print("letting her take it vs beating her: ", "\n  ".join(rows))
	eq(bad, 0, "every way back from Vivian that costs money costs more than beating her to it")
	check(rows.size() >= 6, "most cases reached her (%d of %d)" % [rows.size(), cases.size()])
	# a piece you sold: only her price, at least 1.2x your sale, more than the regular asked
	fresh(30, 100000)
	var inst := GameState.story_give("larkspur_creamer", "estate", 0)
	BL.record_sale("mabel", inst, 320)
	var hp := int(LK.entry("larkspur_creamer").price)
	days_to(int(LK.entry("larkspur_creamer").next_at))
	check(VH.price_now("larkspur_creamer") > hp, "sold, then hers: dearer than the regular's ask ($%d > $%d)" % [VH.price_now("larkspur_creamer"), hp])
	eq(LC.cashless_routes("larkspur_creamer"), [], "and no wager on it")

## Proof: quietly, free (and she warms to you); in front of the gate, her cost (and she cools). Her own
## genuine creamer gets a line.
func proof_branches() -> void:
	for public in [false, true]:
		fresh(40, 3000)
		to_vivian("larkspur_vase", 30)
		GameState.flags.merge({"lk_window_hint": 31, "lk_copy_caught": 1, "v9_piece": "larkspur_vase"})
		var r0 := GameState.rel("vivian")
		var m0 := GameState.money
		var q := VH.deal_quote("larkspur_vase")
		GameState._on_vn_hook("rw9", ["proof_public" if public else "proof"])
		check(GameState.flags.has("lk_proof_done"), "proof (%s): used up" % ("public" if public else "quiet"))
		if public:
			eq(LK.holder("larkspur_vase"), "vivian", "public: she doesn't hand it over")
			eq(VH.price_now("larkspur_vase"), q, "public: at what she paid ($%d)" % q)
			check(GameState.rel("vivian") <= r0 - 2, "public: she likes you less (%d -> %d)" % [r0, GameState.rel("vivian")])
			GameState._on_vn_hook("rw9", ["pay_deal"])
			eq(GameState.money, m0 - q, "public: you pay her cost")
			eq(LK.state("larkspur_vase"), "yours", "public: yours once paid")
		else:
			eq(LK.state("larkspur_vase"), "yours", "quiet: she lets it go")
			eq(GameState.money, m0, "quiet: free")
			check(GameState.rel("vivian") > r0, "quiet: she warms to you")
	# her own genuine creamer on the table: the proof still works, and the scene owns up to it
	var txt := FileAccess.get_file_as_string("res://data/story/rw9_vivian.vn")
	check(txt.contains("if flag:v9_has_creamer -> quiet_creamer") and txt.contains("if flag:v9_has_creamer -> plain_creamer"), "both proof branches have her-real-creamer lines")
	check(txt.count("give people ideas") + txt.count("gives them ideas") + txt.count("It gives them ideas") <= 1, "one 'gives them ideas' line, not two")
	check(txt.contains("label proof_plain") and txt.contains("Thank you, Augustin. That will do."), "the public branch: she reacts to being told in front of Gus")
	fresh(40, 0)
	to_vivian("larkspur_creamer", 30)
	to_vivian("larkspur_teapot", 31)
	GameState.flags.merge({"lk_window_hint": 31, "lk_copy_caught": 1})
	check(VH.can_prove("larkspur_teapot"), "she holds the real creamer: the proof is still open (with a line for it)")

# =============================================================================================
# 4. No farming
# =============================================================================================
func no_farming() -> void:
	fresh(40, 5000)
	to_vivian("larkspur_vase", 30)
	VH.wager_settle("larkspur_vase", true)
	VH.pay_deal("larkspur_vase")
	eq(LK.state("larkspur_vase"), "yours", "won the wager, paid the deal")
	# sell it to Vivian again: no wager or favour on a piece you sold, and buying it back is a loss
	GameState._on_vn_hook("sell_piece", ["larkspur_vase", "1200", "vivian"])
	eq(LK.holder("larkspur_vase"), "vivian", "sold to Vivian")
	GameState.day += 7
	eq(LC.cashless_routes("larkspur_vase"), [], "no other way back for a piece you sold")
	check(not VH.wager_pieces(false).has("larkspur_vase"), "not on her wager table")
	check(int(LC.route("larkspur_vase").price) >= 1440, "her price is at least 1.2x what she paid you ($%d)" % int(LC.route("larkspur_vase").price))
	# a piece you sold yourself: no favours (no sell-high, win-back loop), only her price
	fresh(30, 100000)
	var vi := GameState.story_give("larkspur_vase", "estate", 0)
	BL.record_sale("hank", vi, 1300)
	days_to(int(LK.entry("larkspur_vase").next_at))
	eq(LK.holder("larkspur_vase"), "vivian", "Hank sold your vase on to Vivian")
	eq(LC.cashless_routes("larkspur_vase"), [], "sold for money: no other way back")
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
	VH.give_sketchbook(25)
	check(not VH.trade("larkspur_sugar_bowl").is_empty(), "the sketchbook trades once")
	check(VH.give_sketchbook(25).is_empty(), "and there's only one sketchbook")
	eq(int(GameState.stats.get("lk_cashless", 0)), 3, "proof, partner, trade: each once")

## The sketchbook is a keepsake: never for sale anywhere, never free; no $25-and-sell loop.
func sketchbook_keepsake() -> void:
	fresh(30, 1000)
	GameState.flags["sk_stage"] = 2
	var sk := VH.give_sketchbook(25)
	check(GameState.is_keepsake(sk), "a keepsake (instance)")
	check(GameState.is_keepsake({"id": VH.SKETCHBOOK}), "a keepsake (the item itself, for any old instance)")
	# the booth won't take it
	var Booth = load("res://scenes/booth/booth.gd")
	var bo = Booth.new()
	check(not bo.place(str(sk.uid), 0), "the booth won't shelve it")
	bo.free()
	eq(BL.slot_of(str(sk.uid)), -1, "not on a shelf")
	# Swapline won't list it
	check(SW.can_list(sk) != "", "Swapline won't list it (%s)" % SW.can_list(sk))
	# a collector never asks for it (books_paper collectors included), Dot never sells it
	for i in 30:
		check(GameState._buyer_pick(["books_paper"]).get("uid", "") != sk.uid, "no collector picks it")
	GameState.booth[0] = str(sk.uid)   # forced onto a shelf (an odd save): Dot still won't touch it
	check(DM.held_back().has(str(sk.uid)), "Dot won't sell it")
	GameState.booth[0] = ""
	# an old save with it on a shelf: cleared on load
	GameState.autosave_enabled = false
	GameState.booth[1] = str(sk.uid)
	GameState.save_game(7)
	GameState.new_game()
	GameState.load_game(7)
	eq(BL.slot_of(str(VH.sketchbook().get("uid", "?"))), -1, "load takes it off the shelf")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))
	GameState.autosave_enabled = true
	# never free: short of money you owe Marisol, and pay when you have it
	fresh(30, 0)
	GameState.flags["sk_stage"] = 2
	VH.give_sketchbook(25)
	eq(int(GameState.flags.get("sk_owed", 0)), 25, "short: you owe the $25")
	check(VH.hunt_line().contains("owe Marisol"), "the notebook remembers")
	GameState.money = 200
	var news := VH.morning_news()
	eq(GameState.money, 175, "paid when you have it")
	check(news.any(func(l): return str(l).contains("settled up with Marisol")), "the morning says so")
	# the drop scene and find_kept don't give it away
	for sc in ["rw9_sketchbook_drop", "rw9_sketchbook"]:
		var txt := FileAccess.get_file_as_string("res://data/story/%s.vn" % sc)
		check(not txt.contains("sk_give 0") and not txt.contains("No charge") and not txt.contains("\"junk\""), "%s: never free" % sc)
	check(FileAccess.get_file_as_string("res://data/story/rw9_sketchbook_drop.vn").contains("The twenty-five can wait"), "the drop: the twenty-five can wait")
	# if it ever left your stock some other way (an old save): back on the hunt at a dealer's price
	fresh(30, 0)
	GameState.flags["sk_stage"] = 2
	var s2 := VH.give_sketchbook(25)
	GameState.inventory.erase(GameState.get_item(str(s2.uid)))
	GameState.flags.erase("sk_owed")
	VH.morning_news()
	eq(VH.sk_stage(), 2, "gone: back on the hunt")
	check(int(GameState.flags.get("sk_price", 0)) >= 160, "at a dealer's price, not $25 ($%d)" % int(GameState.flags.get("sk_price", 0)))
	check(not bool(GameState.flags.get("sk_drop_due", false)), "and no free drop")
	GameState.money = 1000
	VH.give_sketchbook(25)
	eq(GameState.money, 1000 - int(GameState.get_item(str(VH.sketchbook().uid)).get("paid", 0)), "paid the dealer's price")
	check(1000 - GameState.money >= 160, "for $%d" % (1000 - GameState.money))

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
	GameState.day = nb2 - 1
	check(not VH.bellweather_today(), "the day before: not the cottage")
	GameState.day = nb2
	check(VH.bellweather_today(), "sale day: the cottage")
	# turned down: Marisol keeps it back for the very next sale (any family's)
	GameState._on_vn_hook("rw9", ["sk_keep"])
	check(VH.sk_kept(), "turned down: kept back at once")
	check(VH.hunt_line().contains("keeping it back"), "Marisol's keeping it back (%s)" % VH.hunt_line())
	GameState._on_vn_hook("rw9", ["sk_give", "25"])
	check(not VH.sketchbook().is_empty() and VH.sk_stage() == 3, "found it")
	check(not GameState.flags.has("sk_kept"), "the keep-back is done")
	# fallbacks: missed sales -> Marisol keeps it back (any sale) -> drops it at the mall
	fresh(20)
	GameState.flags.merge({"sk_stage": 2, "sk_day": 20})
	GameState.day = 20 + VH.SK_KEPT
	check(VH.hunt_line().contains("keeping it back"), "after %d days: kept back at any sale" % VH.SK_KEPT)
	days_to(20 + VH.SK_DROP)
	check(bool(GameState.flags.get("sk_drop_due", false)), "after %d days: Marisol drops it at the mall" % VH.SK_DROP)
	GameState.money = 0
	GameState._on_vn_hook("rw9", ["sk_give", "25"])
	check(not VH.sketchbook().is_empty(), "always findable, even broke")
	eq(int(GameState.flags.get("sk_owed", 0)), 25, "...owing the $25")
	# the window hint, a week after she first holds a piece
	fresh(20)
	to_vivian("larkspur_vase", 20)
	days_to(28)
	check(bool(GameState.flags.get("lk_window_due", false)), "Dot's word on the window creamer is due")

# =============================================================================================
# 6. The careless player: every piece lost, ~$1.7k at week 12, the set by continue mode
# =============================================================================================
## Careless but trying: broke through the season, $1,700 at week 12 and ~$150 a week after (continue
## mode: rent stays at week 12), a little junk stock to stake, Pellerin's on Saturdays, the odd estate
## sale. Free ways first (trade, a quiet proof) on her dearest pieces; the wager (no look at all) on the
## rest, staking stock when it can; pays a deal or buys back the piece it sold when the bank allows.
## Returns the day the set was complete (0: not by day 260).
func careless_path(run_id: String) -> int:
	fresh(1, 1700)
	GameState.stats["run_id"] = run_id
	var f := GameState.flags
	GameState.story_give("larkspur_sugar_bowl", "estate", 0, "rosalind_hatbox")
	# the careless player did put Rosalind's sugar bowl under the loupe once (evidence for later)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	ItemDB.appraise(GameState.inventory.back(), GameState.appraisal_skill(), 0, r)
	GameState.day = 9
	GameState._on_vn_hook("sell_piece", ["larkspur_sugar_bowl", "650", "vivian"])
	f["sold_bowl_to_vivian"] = 1
	give_stock(5, 21)
	var losses := {34: {"june_creamer_hint": 1, "beat_ch2_marisol_sale": true, "reyes_outcome": "walked"},
		40: {"beat_w6_vivian_june": true, "vivian_has_stand": 1},
		46: {"beat_w7_teapot_hunt": true, "teapot_hunt": "x", "teapot_lost": 1},
		58: {"vivian_rival": 1},
		83: {"read_rosalind_letter": 1, "finale_done": 1, "finale_winner": "vivian", "finale_result": "lost_vivian"}}
	var log: Array = []
	var done_day := 0
	var paid := 0
	GameState.money = 0
	for d in range(10, 261):
		GameState.day = d
		LC.morning_news(LC.tick())
		var wd := (d - 1) % 7
		if d == 84:
			GameState.money = 1700   # the careless player's week-12 bank
		elif d > 84 and wd == 0:
			GameState.money += 150   # continue mode: a careless week's takings after rent
			if (d / 7) % 2 == 0:
				give_stock(1, d)       # and a bit of junk from the thrift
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
					"rw9_sketchbook_drop": GameState._on_vn_hook("rw9", ["sk_give", "25"])
				log.append("d%d beat %s" % [d, bid])
		# a careless player goes to an estate sale now and then (Saturdays)
		if wd == 5 and VH.sk_stage() == 2 and (VH.bellweather_today() or VH.sk_kept()):
			GameState._on_vn_hook("rw9", ["sk_give", "25"])
			log.append("d%d sketchbook found" % d)
		# Pellerin's on Saturdays: Vivian's table
		if wd == 5 and int(f.get("lk_vtable_week", 0)) != VH.week():
			f["lk_vtable_week"] = VH.week()
			var el := VH.eligible_pieces()
			el.sort_custom(func(a, b): return VH.price_now(str(a)) > VH.price_now(str(b)))
			var acted := false
			for id in el:
				if VH.can_trade(str(id)):
					VH.trade(str(id))
					log.append("d%d trade %s" % [d, id])
					acted = true
					break
				if VH.can_prove(str(id)):
					VH.prove(str(id))
					log.append("d%d proof %s" % [d, id])
					acted = true
					break
			if not acted and VH.wager_open():
				var wp := VH.wager_pieces()
				wp.sort_custom(func(a, b): return VH.price_now(str(a)) < VH.price_now(str(b)))
				if not wp.is_empty():
					var id := str(wp[0])
					var st := VH.stake_stock(id)
					var stake := VH.stock_stake(st) if not st.is_empty() else {}
					var j := VH.wager_judge(VH.wager_lot(), {"n_found": 0})
					var res := VH.wager_settle(id, bool(j.win), stake)
					log.append("d%d wager %s %s" % [d, id.trim_prefix("larkspur_"), ("won (deal $%d)" % int(res.deal)) if bool(j.win) else ("lost $%d" % int(res.get("lost", 0)))])
			# pay what it can: a deal, else the piece it sold
			for id in LK.PIECES:
				if VH.vivian_holds(id) and (VH.has_deal(id) or VH.sold_by_you(id)) and GameState.money >= VH.price_now(id):
					var p := VH.price_now(id)
					var got := VH.pay_deal(id)
					if not got.is_empty():
						paid += p
						log.append("d%d bought %s $%d" % [d, id.trim_prefix("larkspur_"), p])
		if LK.count_yours() == 5 and done_day == 0:
			done_day = d
	print("careless path: ", log)
	print("careless path: set complete on day %d (week %d), $%d paid to Vivian, $%d of stock staked and lost, $%d left" % [done_day, (done_day - 1) / 7 + 1, paid, int(GameState.stats.get("v9_stakes_lost", 0)), GameState.money])
	check(done_day == 0 or done_day > 84, "in continue mode (day %d)" % done_day)
	check(int(GameState.stats.get("lk_cashless", 0)) >= 2, "free ways back used (%d)" % int(GameState.stats.get("lk_cashless", 0)))
	check(paid > 0, "and some money paid to Vivian ($%d)" % paid)
	for id in LK.PIECES:
		eq(genuine_count(id), 1 if LK.state(id) == "yours" else 0, "careless: one genuine %s" % id)
	return done_day

# =============================================================================================
# 7. Save / load, old saves
# =============================================================================================
func save_load() -> void:
	fresh(40)
	GameState.autosave_enabled = false
	to_vivian("larkspur_vase", 30)
	to_vivian("larkspur_teapot", 31)
	var inst := GameState.story_give("larkspur_creamer", "estate", 0)
	BL.record_sale("mabel", inst, 300)
	GameState.flags.merge({"sk_stage": 2, "sk_day": 35, "v9_wager_week": 6, "v9_wager_losses": 1, "lk_window_hint": 36})
	GameState.money = 0
	VH.give_sketchbook(25)
	GameState.money = 100000
	GameState.flags["v9_wager_week"] = 0
	VH.wager_settle("larkspur_teapot", true)
	GameState.money = 30
	LC.morning_news(LC.tick())
	var before := JSON.stringify(GameState.larkspur)
	var p0 := VH.price_now("larkspur_vase")
	var asks := VH.asks_lines("larkspur_vase")
	var deal := VH.price_now("larkspur_teapot")
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "loads")
	eq(JSON.stringify(GameState.larkspur), before, "the registry (clock, her base price, the deal) survives")
	eq(VH.price_now("larkspur_vase"), p0, "her price survives")
	eq(VH.price_now("larkspur_teapot"), deal, "the wager's deal survives")
	eq(VH.asks_lines("larkspur_vase"), asks, "her asks survive")
	eq(VH.sk_stage(), 3, "the hunt survives")
	check(not VH.sketchbook().is_empty(), "the sketchbook survives")
	eq(int(GameState.flags.get("sk_owed", 0)), 25, "what you owe Marisol survives")
	eq(VH.spent_day(), 31, "her spending survives")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))
	GameState.autosave_enabled = true

func old_saves() -> void:
	# a step-8 save: plan_v 2, no Vivian fields; Priya bought the teapot long ago (day 20)
	fresh(20)
	GameState.autosave_enabled = false
	to_vivian("larkspur_cake_stand", 18)
	GameState.day = 20
	var inst := GameState.story_give("larkspur_teapot", "estate", 0)
	BL.record_sale("priya", inst, 480)
	GameState.day = 40
	for id in LK.PIECES:
		var e := LK.entry(id)
		e["plan_v"] = 2
		for k in ["v_clock", "v_base", "v_told", "free_back", "v_deal", "v_from"]:
			e.erase(k)
	var te := LK.entry("larkspur_teapot")
	te["next"] = "vivian"
	te["next_at"] = 60   # step 8's own plan: Priya sells it on in three weeks
	var old_price := int(te.price)
	var d := GameState._to_dict()
	var fl := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	fl.store_string(JSON.stringify(d))
	fl.close()
	GameState.new_game()
	check(GameState.load_game(7), "a step-8 save loads")
	eq(int(LK.entry("larkspur_teapot").plan_v), LC.PLAN_V, "re-planned with Vivian's clock")
	check(int(LK.entry("larkspur_teapot").price) >= old_price, "never cheaper for it ($%d >= $%d)" % [int(LK.entry("larkspur_teapot").price), old_price])
	eq(str(LK.entry("larkspur_teapot").next), "vivian", "Priya's teapot: Vivian next")
	var na := int(LK.entry("larkspur_teapot").next_at)
	var vd := VH.clock_days("larkspur_teapot", "customer:priya", 0)
	check(na > GameState.day, "in the future (day %d)" % na)
	var hold := LC.hold_days("larkspur_teapot", "customer:priya", 0)
	eq(na, maxi(41, mini(40 + vd, 20 + hold)), "her clock runs from the day the save loads (40 + %d), Priya's own hold from day 20 (+%d)" % [vd, hold])
	# her clock from the load day, not the holder's old day: a piece Lucía has had since day 10
	var ce := LK.entry("larkspur_creamer")
	ce["state"] = "elsewhere"
	ce["holder"] = "reyes_cousin"
	ce["since"] = 10
	ce["v_from"] = 40
	var fv: Array = VH.fold("larkspur_creamer", "reyes_cousin", 1, "vivian", 200)
	eq(int(fv[1]), 40 + VH.clock_days("larkspur_creamer", "reyes_cousin", 1), "fold: her clock starts at v_from (the load), not the holder's since")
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
		check((d.errors as Array).is_empty(), "%s parses %s" % [sc, str(d.errors)])
		if sc == "rw9_vivian":
			for l in ["table_open", "table_quiet", "trade", "wager_intro", "intro_again", "intro_streak", "wager_win", "win_pay", "wager_lose",
					"proof", "proof_quiet", "proof_plain", "plain_pay", "partner"]:
				check(d.labels.has(l), "rw9_vivian: label %s" % l)
		if sc == "rw9_sketchbook":
			for l in ["find_bellweather", "find_kept", "leave"]:
				check(d.labels.has(l), "rw9_sketchbook: label %s" % l)
	# the timeline: the sketchbook runs 1927 to 1945; Inés (1931-2025) is fourteen in 1945, not 1927
	var all := ""
	for sc in ["rw9_vivian", "rw9_sketchbook", "rw9_sketchbook_drop", "rw9_sketchbook_june"]:
		all += FileAccess.get_file_as_string("res://data/story/%s.vn" % sc)
	check(all.contains("1945") and not all.contains("Washing brushes, at fourteen."), "Inés at the basin is dated 1945")
	check(all.contains("the year Ruth was born"), "Ruth Bellweather (1928) was born the year Agnes moved out")
	check(not FileAccess.get_file_as_string("res://data/story/rw9_sketchbook_dot.vn").contains("That's the trouble."), "Dot's car line is about Karl's Buick now")
	check(not VH.VCLOCK.has("panama_dealer") and VH.clock_days("larkspur_vase", "panama_dealer", 0) == 0, "no Vivian clock on the Panama hat (Hartwell's, step 20)")
	GameState.flags["v9_piece"] = "larkspur_cake_stand"
	GameState.flags["v9_deal"] = 690
	GameState.flags["v9_stake_label"] = "$360"
	eq(VN._interp("The {v_piece}, {v_deal}. I'll take {v_stake}."), "The cake stand, $690. I'll take $360.", "{v_piece} {v_deal} {v_stake}")
	# the table's menu
	fresh(40, 0)
	to_vivian("larkspur_cake_stand", 30)
	check(not VH.table_due(), "broke, nothing to stake: her table isn't due")
	give_stock(6)
	var labels: Array = VH.table_options().map(func(o): return str(o[1]))
	check(VH.table_due(), "stock to stake: her table is due")
	eq(labels, ["wager", "done"], "broke with stock: wager only")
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
	check(asks.any(func(l): return str(l).begins_with("Wager:") and str(l).contains("Stake")), "the wager line names the stake")
	var nl: Array = LC.notebook_lines("larkspur_cake_stand")
	check(nl.size() == 3 and str(nl[1]).contains("Vivian's table"), "notebook: the way back + asks (%s)" % str(nl))
