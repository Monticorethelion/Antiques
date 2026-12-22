extends "res://tools/test_base.gd"
## Rework step 4: weekly market trends (scenes/hub/market_trends.gd).
## - week 1 has no trend; from week 2 one category is UP and one DOWN, with a reason from data/trends.json
## - deterministic per save (seed + week), different saves get different runs, every category comes up
## - never the same hot (or cold) category two weeks running; hot != cold; percentages in range
## - what buyers pay moves with it (street value, booth valuation, auto tag, Swapline suggestion); dealers
##   who read the paper pass on 40% (June/Marisol tags); Ike's thrift and story pieces don't move
## - browsers pick up hot pieces more often, cold ones less
## - story weeks can force a trend (flags.trend_force / data "forced"), and the next week still won't repeat it
## - the card is due once a week; a matching specialty gets a word on the card
## - the trend, the card week and the seed survive save/load; a save from before rw4 loads with a trend
## Round 2:
## - market tags (auto tag, Swapline suggestion) are marked and move with Monday's re-tag in one tap;
##   hand-set tags stay put, and only off-market ones in a moved category are listed (one tap each)
## - Thursday's rumour names next week's hot category, right, once a week
## - Dot's batches sell at their own day's week; collector offers and picker prices follow the trend
## - raising a tag in a hot week and cutting it once stale isn't a mark-down (lowest shelf tag counts)
## - trends.json: three reasons per category and direction, none tied to a season

const MT := preload("res://scenes/hub/market_trends.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const SW := preload("res://scenes/booth/swapline_market.gd")
const SA := preload("res://scenes/booth/stock_age.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const Retag := preload("res://scenes/booth/retag.gd")

func run_weeks(s: int, n: int) -> Array:
	GameState.market = {"seed": s}
	var d0 := GameState.day
	GameState.day = 7 * n + 1   # so every week up to n is "read" and kept
	var out: Array = []
	for w in range(MT.FIRST_WEEK, n + 1):
		out.append(MT.week_trend(w).duplicate())
	GameState.day = d0
	return out

func force(w: int, up: String, down: String) -> void:
	GameState.market["weeks"] = {}
	GameState.flags["trend_force"] = {str(w): {"up": up, "down": down}}

func other_cats(avoid: Array) -> Array:
	return MT.CATS.filter(func(c): return not avoid.has(c))

func run() -> void:
	GameState.new_game()
	# --- week 1: no trend ------------------------------------------------------------------------------
	check(MT.current().is_empty(), "week 1 has no trend")
	check(not MT.card_due(), "no Gazette card in week 1")
	var inst0 := ItemDB.make_instance("mantel_clock", "estate", RandomNumberGenerator.new())
	eq(ItemDB.trend_factor(inst0), 1.0, "nothing moves in week 1")
	eq(ItemDB.street_value(inst0), ItemDB.market_value(inst0), "street value = market value in week 1")

	# --- determinism, variety, no back-to-back repeats --------------------------------------------------
	var a := run_weeks(4242, 30)
	var b := run_weeks(4242, 30)
	check(a == b, "the same save seed gives the same 29 weeks of trends")
	var c := run_weeks(777, 30)
	var diff := 0
	for i in a.size():
		if str(a[i].up) != str(c[i].up):
			diff += 1
	check(diff >= 15, "another save gets a different run (%d of 29 hot weeks differ)" % diff)
	var repeats := 0
	var cold_repeats := 0
	var same := 0
	var bad_pct := 0
	var no_words := 0
	var hot_seen := {}
	for s in [1, 2, 3, 99, 1234, 20261217, 5555, 31337]:
		var ws := run_weeks(s, 40)
		for i in ws.size():
			var t: Dictionary = ws[i]
			hot_seen[str(t.up)] = true
			if str(t.up) == str(t.down):
				same += 1
			if int(t.up_pct) < 25 or int(t.up_pct) > 40 or int(t.down_pct) < 15 or int(t.down_pct) > 25:
				bad_pct += 1
			var wd := MT.words(t)
			if str(wd.up_head) == "" or str(wd.down_text) == "":
				no_words += 1
			if i > 0 and str(t.up) == str(ws[i - 1].up):
				repeats += 1
			if i > 0 and str(t.down) == str(ws[i - 1].down):
				cold_repeats += 1
	eq(repeats, 0, "never the same hot category two weeks running (8 saves x 39 weeks)")
	eq(cold_repeats, 0, "never the same cold category two weeks running")
	eq(same, 0, "the hot and the cold category always differ")
	eq(bad_pct, 0, "hot +25..40%, cold -15..25%")
	eq(no_words, 0, "every trend has a headline and a story")
	eq(hot_seen.size(), MT.CATS.size(), "every category comes up hot sometime (%d of %d)" % [hot_seen.size(), MT.CATS.size()])

	# --- a week, once read, stays put -----------------------------------------------------------------
	GameState.load_preset("midgame")   # day 18, week 3
	GameState.market = {"seed": 99}
	var t3 := MT.current().duplicate()
	check(not t3.is_empty() and int(t3.week) == 3, "week 3 has a trend")
	GameState.market["seed"] = 100
	check(MT.current() == t3, "a week already read doesn't change under you")
	check(MT.week_trend(2) == run_weeks(99, 3)[0], "last week's column is kept too")
	GameState.market = {"seed": 99}

	# --- prices: hot, cold, neutral ---------------------------------------------------------------------
	BL.ensure_booth()
	var booth: Array = BL.booth_uids()
	var it: Dictionary = {}
	for u in booth:
		var x := GameState.get_item(str(u))
		if MT.applies(x) and ItemDB.market_value(x) >= 40 and ItemDB.market_value(x) <= 400:
			it = x
			break
	check(not it.is_empty(), "test set-up: a booth piece worth $40-400")
	var cat := MT.cat_of(it)
	var others := other_cats([cat])
	var cid := ""
	for k in BL.defs():
		if not BL.has_trait(str(k), "the_one") and float(BL.cdef(str(k)).get("budget_max", 0)) >= 900.0:
			cid = str(k)
			break
	if cid == "":
		cid = str(BL.defs().keys()[0])
	it.erase("ask_price")
	var ap: int = BL.appeal().score
	force(3, others[0], others[1])
	var mv := ItemDB.market_value(it)
	var v_n: int = BL.valuation(cid, it, ap).max
	var ask_n := BL.default_ask(it)
	var sug_n := SW.suggested(it)
	var june_n := ItemDB.suggested_price(it, "antique")
	var thrift_n := ItemDB.suggested_price(it, "thrift")
	eq(ItemDB.street_value(it), mv, "a piece outside the news sells at market value")
	force(3, cat, others[0])
	var t := MT.current()
	var hot := 1.0 + float(t.up_pct) / 100.0
	check(absf(float(ItemDB.street_value(it)) / float(mv) - hot) < 0.06, "hot: street value x%.2f (%d -> %d)" % [hot, mv, ItemDB.street_value(it)])
	var v_h: int = BL.valuation(cid, it, ap).max
	check(float(v_h) / float(v_n) > hot - 0.08, "hot: a customer will pay ~%d%% more (%d -> %d)" % [int(t.up_pct), v_n, v_h])
	check(BL.default_ask(it) > ask_n, "hot: the auto tag goes up (%d -> %d)" % [ask_n, BL.default_ask(it)])
	check(SW.suggested(it) > sug_n, "hot: the Swapline suggestion goes up (%d -> %d)" % [sug_n, SW.suggested(it)])
	var june_h := ItemDB.suggested_price(it, "antique")
	var jr := float(june_h) / float(june_n)
	check(jr > 1.0 and jr < hot - 0.08, "hot: dealers pass on part of it (June's price x%.2f, buyers x%.2f)" % [jr, hot])
	eq(ItemDB.suggested_price(it, "thrift"), thrift_n, "hot: Ike's thrift sticker doesn't move")
	force(3, others[0], cat)
	t = MT.current()
	var cold := 1.0 - float(t.down_pct) / 100.0
	check(absf(float(ItemDB.street_value(it)) / float(mv) - cold) < 0.06, "cold: street value x%.2f (%d -> %d)" % [cold, mv, ItemDB.street_value(it)])
	var v_c: int = BL.valuation(cid, it, ap).max
	check(v_c < v_n, "cold: customers pay less (%d -> %d)" % [v_n, v_c])
	check(ItemDB.suggested_price(it, "antique") < june_n, "cold: June's ticket comes down a little")
	# story pieces never move
	var lark: Dictionary = {}
	for x in GameState.inventory:
		if str(x.id).begins_with("larkspur_"):
			lark = x
	if not lark.is_empty():
		force(3, "glass_ceramics", others[0] if others[0] != "glass_ceramics" else others[1])
		eq(ItemDB.street_value(lark), ItemDB.market_value(lark), "a Larkspur piece doesn't follow the trend")

	# --- browsers favour the hot category -----------------------------------------------------------------
	var cat_n := 0
	for u in booth:
		if MT.cat_of(GameState.get_item(str(u))) == cat:
			cat_n += 1
	var counts := {}
	for mode in ["neutral", "hot", "cold"]:
		match mode:
			"neutral": force(3, others[0], others[1])
			"hot": force(3, cat, others[0])
			"cold": force(3, others[0], cat)
		var n := 0
		var r := RandomNumberGenerator.new()
		r.seed = 5
		var cids: Array = BL.defs().keys()
		for i in 3000:
			var pick := BL.pick_item(str(cids[i % cids.size()]), r, ap)
			if pick != "" and MT.cat_of(GameState.get_item(pick)) == cat:
				n += 1
		counts[mode] = n
	print("picks of %s (%d on show) over 3000 browsers: neutral %d, hot %d, cold %d" % [cat, cat_n, counts.neutral, counts.hot, counts.cold])
	check(int(counts.hot) > int(counts.neutral) * 1.1, "browsers pick up the hot category more often")
	check(int(counts.cold) < int(counts.neutral), "and the cold one less often")

	# --- forced story weeks ----------------------------------------------------------------------------
	GameState.flags.erase("trend_force")
	GameState.day = 29   # week 5
	GameState.market = {"seed": 99}
	GameState.flags["trend_force"] = {"4": {"up": "clocks_tech", "down": "furniture", "up_reason": 0}}
	var w4 := MT.week_trend(4)
	check(str(w4.up) == "clocks_tech" and str(w4.down) == "furniture" and int(w4.up_reason) == 0, "a story week can force its trend")
	check(str(MT.words(w4).up_head).find("detective") >= 0, "...with the reason it asks for")
	check(str(MT.week_trend(5).up) != "clocks_tech", "the week after a forced week still doesn't repeat it")
	eq(MT.history(6).size(), 3, "history at week 5: weeks 4, 3, 2")
	eq(int(MT.history(6)[0].week), 4, "...newest first")
	GameState.flags.erase("trend_force")

	# --- card once a week, specialty note --------------------------------------------------------------
	GameState.load_preset("midgame")
	check(MT.card_due(), "the Gazette card is due on the first morning of a week")
	MT.mark_card_seen()
	check(not MT.card_due(), "...and only once")
	GameState.day += 7
	check(MT.card_due(), "...until next week")
	GameState.day -= 7
	var tc := MT.current()
	GameState.perks.append("spec_" + str(tc.up))
	check(MT.perk_note(tc).find("Your week") >= 0, "a specialist in the hot category gets a word on the card")
	GameState.perks.erase("spec_" + str(tc.up))
	GameState.perks.append("spec_" + str(tc.down))
	check(MT.perk_note(tc).find("slump") >= 0, "...and in the cold one, a kinder word")
	GameState.perks.erase("spec_" + str(tc.down))
	if not GameState.has_perk("spec_" + str(tc.up)) and not GameState.has_perk("spec_" + str(tc.down)):
		eq(MT.perk_note(tc), "", "no specialty in the news, no note")
	check(MT.short_line(tc).begins_with("Hot: "), "a one-line summary for notes and toasts")

	# --- save / load -------------------------------------------------------------------------------------
	GameState.load_preset("midgame")
	GameState.market = {"seed": 4321}
	var before := MT.current().duplicate()
	MT.mark_card_seen()
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "the save loads")
	check(MT.current() == before, "this week's trend survives save/load")
	check(not MT.card_due(), "the card, once seen, stays seen after loading")
	eq(int(GameState.market.get("seed", 0)), 4321, "the save keeps its trend seed")
	# an old save: no market at all
	var f := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.READ)
	var raw: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	raw.erase("market")
	var wf := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	wf.store_string(JSON.stringify(raw))
	wf.close()
	GameState.new_game()
	check(GameState.load_game(7), "a save from before rw4 loads")
	var o1 := MT.current().duplicate()
	check(not o1.is_empty() and int(o1.week) == 3, "...with this week's trend")
	check(MT.card_due(), "...and this week's card to come")
	GameState.new_game()
	GameState.load_game(7)
	check(MT.current() == o1, "...the same trend every time it's loaded (seeded from its run id)")
	check(ItemDB.street_value(GameState.inventory[0]) > 0, "...and prices work")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))
	round2()

func _find_row(rows: Array, uid: String) -> Dictionary:
	for r in rows:
		if str(r.uid) == uid:
			return r
	return {}

## A booth piece in a sellable category worth $40-400 whose category isn't in `avoid`.
func _booth_piece(avoid: Array = [], skip: Array = []) -> Dictionary:
	for u in BL.booth_uids():
		var x := GameState.get_item(str(u))
		if MT.applies(x) and not avoid.has(MT.cat_of(x)) and not skip.has(str(u)) \
				and ItemDB.market_value(x) >= 40 and ItemDB.market_value(x) <= 400:
			return x
	return {}

func round2() -> void:
	# --- data: three season-neutral reasons per category and direction -----------------------------------
	var bad_n := 0
	var seasonal: Array = []
	var re := RegEx.new()
	re.compile("(?i)summer|winter|spring|autumn|holiday|christmas|\\bprom\\b|season|school|heat wave|month")
	for side in ["up", "down"]:
		for c in MT.CATS:
			var arr: Array = MT.data().get(side, {}).get(c, [])
			if arr.size() < 3:
				bad_n += 1
			for e in arr:
				if re.search(str(e.head) + " " + str(e.text)):
					seasonal.append(str(e.head))
	eq(bad_n, 0, "three reasons for every category, up and down")
	eq(seasonal, [], "no reason is tied to a season")

	# --- market tags vs hand-set tags -------------------------------------------------------------------
	GameState.load_preset("midgame")   # week 3
	GameState.market = {"seed": 99}
	GameState.flags.erase("trend_force")
	BL.ensure_booth()
	var a := _booth_piece()
	check(not a.is_empty(), "set-up: a booth piece")
	var cat := MT.cat_of(a)
	var others := other_cats([cat])
	force(3, others[0], others[1])
	# last week's column moved some categories too: the hand-set check uses this week's and last week's
	var wk2 := MT.week_trend(2)
	var b := _booth_piece([], [str(a.uid)])
	for u in BL.booth_uids():
		var x := GameState.get_item(str(u))
		if str(u) != str(a.uid) and MT.cat_of(x) == cat and MT.applies(x) and ItemDB.market_value(x) >= 20:
			b = x
			break
	var quiet := ""
	for c2 in others.slice(2):
		if c2 != str(wk2.get("up", "")) and c2 != str(wk2.get("down", "")):
			quiet = c2
			break
	var cq := {}
	for u in BL.booth_uids():
		var x := GameState.get_item(str(u))
		if MT.cat_of(x) == quiet and MT.applies(x):
			cq = x
			break
	a.erase("ask_price")
	a.erase("tag_auto")
	BL.auto_tag(a)
	check(bool(a.get("tag_auto", false)) and int(a.ask_price) == BL.default_ask(a), "the auto tag marks itself as the market's")
	var a_neutral := int(a.ask_price)
	BL.auto_tag(a)
	eq(int(a.ask_price), a_neutral, "auto_tag leaves a tagged piece alone")
	var same_cat := MT.cat_of(b) == cat
	b["ask_price"] = BL.default_ask(b)
	b.erase("tag_auto")
	var b_tag := int(b.ask_price)
	if not cq.is_empty():
		cq["ask_price"] = BL.default_ask(cq) * 2
		cq.erase("tag_auto")
	check(_find_row(Retag.plan().auto, str(a.uid)).is_empty(), "a market tag already at this week's price isn't listed")
	# Monday: the piece's category is hot
	force(3, cat, others[0])
	var p := Retag.plan()
	var ra := _find_row(p.auto, str(a.uid))
	check(not ra.is_empty() and int(ra.to) > int(ra.from), "hot week: the market tag is due to go up (%s)" % str(ra))
	check(_find_row(p.auto, str(b.uid)).is_empty(), "a hand-set tag isn't moved with the market tags")
	if same_cat:
		var rb := _find_row(p.hand, str(b.uid))
		check(not rb.is_empty() and str(rb.off) == "under", "...but a hand-set tag now well under the hot market is listed (%s)" % str(rb))
	if not cq.is_empty():
		check(_find_row(p.hand, str(cq.uid)).is_empty(), "a hand-set tag in a category that didn't move isn't listed, however high")
	var n := Retag.apply_auto()
	check(n >= 1, "one tap moves the market tags (%d)" % n)
	eq(int(a.ask_price), BL.default_ask(a), "...to this week's tag")
	check(int(a.ask_price) > a_neutral, "...up, in a hot week (%d -> %d)" % [a_neutral, int(a.ask_price)])
	eq(int(b.ask_price), b_tag, "the hand-set tag stays as it was")
	eq(Retag.plan().auto.size(), 0, "nothing left to move after the one tap")
	if same_cat:
		var rb2 := _find_row(Retag.plan().hand, str(b.uid))
		check(Retag.apply(rb2), "a listed hand-set tag can be fixed with one tap")
		eq(int(b.ask_price), BL.default_ask(b), "...to this week's market")
		check(bool(b.get("tag_auto", false)), "...and from then on it follows the market")
	# the next Monday: back to normal, the market tag comes back down
	force(3, others[0], others[1])
	var rd := _find_row(Retag.plan().auto, str(a.uid))
	check(not rd.is_empty() and int(rd.to) < int(rd.from), "the week after: the market tag is due back down")
	Retag.apply_auto()
	eq(int(a.ask_price), a_neutral, "...to where it was")

	# --- Swapline: a listing at the suggestion follows; one priced by hand doesn't ------------------------
	for id in ["mantel_clock", "tube_radio", "railway_lantern"]:
		GameState.add_item(ItemDB.make_instance(id, "estate", RandomNumberGenerator.new()))
	var stock: Array = []
	for x in GameState.inventory:
		if BL.slot_of(str(x.uid)) < 0 and MT.applies(x) and not BL.is_listed(str(x.uid)) and not BL.on_bench(str(x.uid)) \
				and ItemDB.market_value(x) >= 30:
			stock.append(x)
	check(stock.size() >= 2, "set-up: two stockroom pieces to list")
	if stock.size() >= 2:
		GameState.money += 500
		var s1: Dictionary = stock[0]
		var s2: Dictionary = stock[1]
		force(3, others[0], others[1])
		var l1 := SW.list_item(s1, SW.suggested(s1))
		var l2 := SW.list_item(s2, SW.suggested(s2) + 37)
		check(bool(l1.get("auto", false)) and bool(s1.get("tag_auto", false)), "listed at the suggestion: a market price")
		check(not bool(l2.get("auto", false)) and not bool(s2.get("tag_auto", false)), "listed at your own price: yours")
		force(3, MT.cat_of(s1), MT.cat_of(s2) if MT.cat_of(s2) != MT.cat_of(s1) else others[0])
		var p2 := Retag.plan()
		var r1 := _find_row(p2.auto, str(s1.uid))
		check(not r1.is_empty() and str(r1.where) == "swapline", "Monday: the Swapline listing is due to follow the market")
		check(_find_row(p2.auto, str(s2.uid)).is_empty(), "...the hand-priced one isn't")
		Retag.apply_auto()
		eq(int(l1.price), SW.suggested(s1), "...and moves to this week's suggestion")
		eq(int(s1.ask_price), int(l1.price), "...with the piece's tag")
		SW.reprice(l1, int(l1.price) - 5)
		check(not bool(l1.get("auto", false)), "a hand re-price makes the listing yours")

	# --- Thursday's rumour ------------------------------------------------------------------------------
	GameState.load_preset("midgame")
	GameState.flags.erase("trend_force")
	GameState.market = {"seed": 4242}
	GameState.day = 15   # Monday, week 3
	check(MT.rumour().is_empty() and not MT.rumour_due(), "no word on Monday")
	GameState.day = 17
	check(MT.rumour().is_empty(), "...nor on Wednesday")
	GameState.day = 18   # Thursday
	var rm := MT.rumour()
	check(not rm.is_empty() and int(rm.week) == 4, "Thursday: word about next week")
	check(MT.rumour_due(), "...the rumour card is due")
	MT.mark_rumour_seen()
	check(not MT.rumour_due(), "...once a week")
	check(str(rm.line).find(MT.cat_name(str(rm.up)).to_lower()) >= 0 and str(rm.who) in MT.RUMOUR_WHO, "...said by Gus or Benny, naming the category")
	GameState.day = 22   # Monday, week 4
	eq(str(MT.current().up), str(rm.up), "the word was right: next Monday's paper names the same hot category")
	GameState.day = 25
	check(MT.rumour_due() and int(MT.rumour().week) == 5, "the next Thursday, word about the week after")
	GameState.load_preset("new")
	GameState.day = 4
	check(not MT.rumour().is_empty() and int(MT.rumour().week) == 2, "week 1 Thursday: word about the first column")

	# --- Dot's batches sell at their own day's market --------------------------------------------------
	GameState.load_preset("midgame")
	GameState.market = {"seed": 99}
	GameState.flags["trend_force"] = {"3": {"up": cat, "down": others[0]}, "4": {"up": others[1], "down": others[2]}}
	var it3 := _booth_piece()
	for u in BL.booth_uids():
		if MT.cat_of(GameState.get_item(str(u))) == cat:
			it3 = GameState.get_item(str(u))
	GameState.day = 22   # Monday, week 4
	eq(ItemDB.trend_factor(it3), 1.0, "week 4: the piece is out of the news")
	MT.at_day(21)   # Sunday, week 3
	check(ItemDB.trend_factor(it3) > 1.2, "a batch settled for Sunday sells at week 3's (hot) price")
	MT.at_day(-1)
	DM._mind(21, 600, 660)
	eq(int(MT.current().week), 4, "after a batch, prices read today's week again")
	GameState.flags.erase("trend_force")

	# --- collector offers and picker prices ----------------------------------------------------------------
	GameState.load_preset("midgame")
	GameState.market = {"seed": 99}
	GameState.perks.append("clock_network")
	var found := {}
	for dd in range(15, 40):
		GameState.day = dd
		var small := false
		for mode in ["neutral", "hot"]:
			GameState.flags.erase("call")
			GameState.market["weeks"] = {}
			var wk := {"up": "clocks_tech" if mode == "hot" else "furniture", "down": "toys"}
			GameState.flags["trend_force"] = {"3": wk, "4": wk, "5": wk, "6": wk}
			var c := GameState.todays_call()
			var k := str(c.get("kind", ""))
			# (a picker's price on a $30 piece rounds to the same tag either way: a dearer one shows the trend)
			small = small or (k == "picker" and int(c.price) < 60)
			if k != "" and not small:
				found["%s_%s" % [k, mode]] = int(c.price)
	print("calls (clocks): ", found)
	if found.has("buyer_neutral") and found.has("buyer_hot"):
		check(int(found.buyer_hot) > int(found.buyer_neutral) * 1.15, "a collector offers more for a hot piece")
	if found.has("picker_neutral") and found.has("picker_hot"):
		check(int(found.picker_hot) > int(found.picker_neutral), "a picker asks a little more for a hot piece")
	check(found.has("buyer_hot") or found.has("picker_hot"), "set-up: a collector's call came in")
	GameState.flags.erase("trend_force")

	# --- the mark-down exploit -----------------------------------------------------------------------------
	GameState.load_preset("midgame")
	GameState.market = {"seed": 99}
	BL.ensure_booth()
	var e := _booth_piece()
	e["ask_price"] = 100
	e.erase("marked_down_day")
	e.erase("marked_down_price")
	e.erase("shelf_low")
	SA.stamp(GameState.day)
	e["shelved_day"] = GameState.day - 9
	SA.stamp(GameState.day)
	check(SA.is_stale(e), "set-up: the piece is stale")
	# a hot week: raise it 30%, then 'cut' it 10%: still above where it was
	SA.note_price_change(e, 100, 130)
	e["ask_price"] = 130
	eq(int(e.get("shelf_low", 0)), 100, "a raise remembers the tag it was raised from")
	check(not SA.note_price_change(e, 130, 115), "raising a tag and cutting it back isn't a mark-down")
	e["ask_price"] = 115
	check(SA.is_stale(e), "...the piece is still stale")
	check(SA.note_price_change(e, 115, 90), "a real cut below its lowest tag still is")
	e["ask_price"] = 90
	check(not SA.is_stale(e), "...and buys it another week")
	# Monday's re-tag moving it up again doesn't undo the mark-down
	SA.note_retag(e, 90, 110)
	e["ask_price"] = 110
	check(not SA.is_stale(e), "the market moving a marked-down tag doesn't undo the mark-down")
	check(not SA.note_price_change(e, 110, 99), "...and a cut from the re-tag isn't a fresh mark-down")
