extends "res://tools/test_base.gd"
## P7: headless logic tests for the booth (slots, appeal, customers, negotiation, requests, Swapline).
## Run: tools/test.sh tests/p7_booth_test.gd

const LY := preload("res://scenes/booth/layout.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const SW := preload("res://scenes/booth/swapline_market.gd")

func _give(id: String, r: RandomNumberGenerator, cond := 90, dirt := 5) -> Dictionary:
	var inst: Dictionary = ItemDB.make_instance(id, "estate", r)
	inst.condition = cond
	inst.dirt = dirt
	inst.authentic = true
	inst.paid = 10
	GameState.add_item(inst)
	return inst

func run() -> void:
	GameState.load_preset("midgame")
	var r := RandomNumberGenerator.new()
	r.seed = 7
	# --- customers data ----------------------------------------------------------------------
	var defs := BL.defs()
	check(defs.size() >= 10, "10 customers (%d)" % defs.size())
	for cid in defs:
		var d: Dictionary = defs[cid]
		check(d.has("name") and d.has("favourites") and d.has("traits") and d.has("budget_max"), "%s fields" % cid)
		for t in d.traits:
			check(BL.TRAITS.has(t), "%s trait %s known" % [cid, t])
		for f in d.favourites:
			check(ItemDB.CATEGORIES.has(f), "%s fav %s valid" % [cid, f])
		for e in ["neutral", "smile", "annoyed"]:
			check(ResourceLoader.exists("res://art/customers/%s/%s.svg" % [cid, e]), "%s %s portrait" % [cid, e])
	BL.register_cast()
	check(Palette.cast.has("mabel"), "customers registered as speakers")
	# --- booth & appeal ----------------------------------------------------------------------
	BL.ensure_booth()
	eq(GameState.booth.size(), BL.capacity(), "booth array sized")
	var ap := BL.appeal()
	check(ap.score > 0 and ap.score <= 100, "appeal in range %d" % ap.score)
	var chair := _give("rocking_chair", r)
	var floor_only: Array = ["floor", "front"]
	eq(LY.goes("rocking_chair", "top"), false, "a rocking chair stands on the floor, not a shelf")
	var where := LY.find(["rocking_chair"])
	check(where.is_empty() or floor_only.has(str(where.on)), "...and that's where it's put")
	var scarf := _give("silk_scarf", r)
	check(LY.goes(str(scarf.id), "wall"), "a scarf hangs on the wall")
	var cup := _give("hollis_bluebird_teacup", r)
	check(not LY.goes(str(cup.id), "wall") and not chair.is_empty(), "a teacup doesn't hang")
	# dirty booth scores lower
	for u in BL.booth_uids():
		GameState.get_item(u).dirt = 0
	var clean_score: int = BL.appeal().score
	for u in BL.booth_uids():
		GameState.get_item(u).dirt = 90
	var dirty_score: int = BL.appeal().score
	check(clean_score > dirty_score, "clean booth beats dirty (%d > %d)" % [clean_score, dirty_score])
	for u in BL.booth_uids():
		GameState.get_item(u).dirt = 5
	# --- valuation & traits ----------------------------------------------------------------------
	var lantern := _give("railway_lantern", r, 95, 2)
	var bad_lantern := _give("railway_lantern", r, 40, 60)
	var v1: Dictionary = BL.valuation("hank", lantern, 60)
	var v2: Dictionary = BL.valuation("hank", bad_lantern, 60)
	check((v1.notes as Array).has("the_one"), "pristine lantern is The One for Hank")
	check((v2.notes as Array).has("not_the_one"), "grotty lantern isn't")
	check(v1.max > v2.max * 2, "Hank pays far more for the right one")
	var mv := ItemDB.market_value(lantern)
	check(v1.max <= int(mv * 1.1) + 1, "Knows Their Worth caps at +10%% (%d vs %d)" % [v1.max, mv])
	# --- negotiation ------------------------------------------------------------------------------
	cup.ask_price = ItemDB.market_value(cup) * 3
	var won := 0
	var walked := 0
	for k in 40:
		var rr := RandomNumberGenerator.new()
		rr.seed = k
		var neg := BL.neg_start(["mabel", "priya", "walt", "celeste"][k % 4], cup, 60, rr)
		check(int(neg.offer) <= int(neg.max), "opening offer under max")
		var guard := 0
		var price := int(cup.ask_price)
		while str(neg.state) in ["open"] and guard < 12:
			guard += 1
			price = maxi(int(neg.offer) + 1, int(price * 0.85))
			var res := BL.neg_counter(neg, price, rr)
			if res.result == "accept":
				won += 1
				check(int(res.offer) <= int(neg.max) or int(res.offer) <= int(neg.offer), "accepted at or under max")
			elif res.result == "walk":
				walked += 1
			elif res.result == "final":
				check(int(res.offer) <= int(neg.max), "final offer under max")
		check(guard < 12, "negotiation terminates")
	print("haggles won: ", won, " walked: ", walked)
	check(walked >= 4 and won >= 10, "pushing a hard tag down slowly wins some, loses some to walk-outs (%d won, %d walked)" % [won, walked])
	# insult ends it for a Knows-Their-Worth buyer
	var rr2 := RandomNumberGenerator.new()
	rr2.seed = 3
	lantern.ask_price = ItemDB.market_value(lantern) * 5
	var neg2 := BL.neg_start("priya", lantern, 50, rr2)
	var res2 := BL.neg_counter(neg2, int(neg2.max * 3), rr2)
	eq(res2.result, "walk", "insulting counter makes Priya walk")
	# --- sale bookkeeping + regulars --------------------------------------------------------------
	var before := GameState.money
	var t1 := _give("tin_robot", r)
	BL.record_sale("theo", t1, 120)
	eq(GameState.money, before + 120, "money added")
	check(GameState.get_item(str(t1.uid)).is_empty(), "item removed")
	eq(int(BL.cstate("theo").purchases), 1, "purchase recorded")
	eq((BL.cstate("theo").bought as Array)[0].id, "tin_robot", "bought list")
	check(GameState.notebook.has("tin_robot"), "price recorded in notebook")
	BL.record_sale("theo", _give("tin_mouse", r), 30)
	BL.record_sale("theo", _give("teddy_bear", r), 60)
	check(bool(BL.cstate("theo").regular), "regular after 3 purchases")
	# --- requests ---------------------------------------------------------------------------------
	var req := BL.make_request("mabel", r)
	check(not req.is_empty() and req.has("id") and req.has("deadline") and int(req.reward) > 0, "request made %s" % str(req))
	BL.cstate("mabel").request = req
	var match_inst := _give(str(req.id), r, 99, 0)
	eq(BL.request_match_uid(req), str(match_inst.uid), "matching stock found")
	var fr := BL.fulfil_request("mabel", str(match_inst.uid))
	check(int(fr.reward) > 0 and BL.cstate("mabel").request == null, "request fulfilled")
	BL.cstate("mabel").request = {"id": "souvenir_mug", "deadline": GameState.day - 1, "reward": 5}
	var gone := BL.expire_requests()
	eq(gone.size(), 1, "expired request cleared")
	# --- visitors ---------------------------------------------------------------------------------
	# rw1: the count follows the hour and today's crowd (BL.expected_visitors), 1..12
	var expect := BL.expected_visitors(70, GameState.minute, GameState.minute + BL.SHIFT_MINUTES)
	var vis := BL.shift_visitors(r, 70)
	check(vis.size() >= 1 and vis.size() <= 12 and absf(vis.size() - expect) <= 3.0, "visitors near the expected %.1f (%d)" % [expect, vis.size()])
	# --- collector complete set -----------------------------------------------------------------
	GameState.booth.fill("")
	var i := 0
	for p in ItemDB.get_set("whirligig").pieces:
		var it := _give(p, r, 90, 5)
		GameState.booth[i] = it.uid
		i += 1
	var so := BL.collector_set_offer("dez", r)
	check(not so.is_empty() and int(so.price) > int(so.single), "Dez bids for the full set above singles (%s)" % str(so))
	# --- an offer never goes down by itself ---------------------------------------------------------
	var fell: Array = []
	for id in ItemDB.all_ids():
		var hi: Dictionary = ItemDB.make_instance(id, "estate", r)
		hi["ask_price"] = int(ItemDB.market_value(hi) * 1.3) + 1
		for cid in defs:
			var hn := BL.neg_start(cid, hi, 60, r)
			for q in 10:
				if str(hn.state) != "open":
					break
				var last := int(hn.offer)
				var res := BL.neg_counter(hn, last + 1 + q % 3, r)
				if str(res.result) in ["counter", "final"] and (int(res.offer) < last or int(res.offer) > int(hn.max)):
					fell.append("%s, %s: $%d, then %s $%d (limit $%d)" % [cid, id, last, res.result, int(res.offer), int(hn.max)])
	check(fell.is_empty(), "%d offers went down or past the limit, e.g. %s" % [fell.size(), str(fell.slice(0, 3))])
	# nor when "Point out the condition" backfires just before their last word
	fell.clear()
	for id in ["mantel_clock", "tin_robot", "music_box", "brass_telescope"]:
		for k in 5:
			var worn := _give(id, r, 65, 30)
			worn["ask_price"] = int(BL.default_ask(worn) * (1.0 + k * 0.05)) + 1
			for cid in defs:
				var hn := BL.neg_start(cid, worn, 60, r)
				while str(hn.state) == "open":
					var last := int(hn.offer)
					if int(hn.patience) <= 1 and BL.tactic_available(hn, "condition", worn) == "":
						BL.neg_tactic(hn, "condition", worn, r)
					var res := BL.neg_counter(hn, maxi(last + 1, (last + int(worn.ask_price)) / 2), r)
					if str(res.result) in ["counter", "final"] and int(res.offer) < last:
						fell.append("%s, %s: $%d, then %s $%d" % [cid, id, last, res.result, int(res.offer)])
			GameState.remove_item(str(worn.uid))
	check(fell.is_empty(), "%d offers went down after a failed tactic, e.g. %s" % [fell.size(), str(fell.slice(0, 3))])
	# --- Swapline ---------------------------------------------------------------------------------
	var item := _give("mantel_clock", r, 90, 5)
	var m0 := GameState.money
	var l := SW.list_item(item, SW.suggested(item))
	check(not l.is_empty(), "listed")
	eq(GameState.money, m0 - int(l.fee), "fee paid")
	check(BL.is_listed(str(item.uid)), "is_listed")
	GameState.advance_time(600)
	GameState.end_day()
	GameState.advance_time(300)
	var news := SW.catch_up()
	print("swapline news: ", news, " threads: ", (l.threads as Array).size())
	check((l.threads as Array).size() >= 1, "buyers wrote in over a day and a half")
	var offer_t: Dictionary = {}
	for t in l.threads:
		if int(t.amount) > 0 and str(t.state) == "open":
			offer_t = t
	if not offer_t.is_empty():
		var m1 := GameState.money
		var res := SW.accept(l, offer_t)
		eq(GameState.money, m1 + int(res.price), "Swapline sale paid")
		check(GameState.get_item(str(item.uid)).is_empty(), "sold item removed")
	print("P7 booth tests done, failures: ", failures)
