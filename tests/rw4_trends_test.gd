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

const MT := preload("res://scenes/hub/market_trends.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const SW := preload("res://scenes/booth/swapline_market.gd")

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
