extends "res://tools/shot_script_base.gd"
## Rework step 4: weekly market trends. At 1280 and 1560 wide:
## Monday morning at the hub: the Gazette's "What's hot" card opens by itself (once a week) with
## "Re-tag for this week (N)"; the re-tag sheet (market tags to move in one tap, hand-set tags off the
## market one tap each), after "Move them all", after one "Set $X"; the hub afterwards with the hot/cold
## chip on the map's left edge (tap: the card again); the card with a specialist's pencilled note;
## Thursday: Gus's / Benny's word about next week (the rumour card, by itself once a week), and the
## chip with next week's pencilled line; the notebook's Market page a few weeks in (this week's
## clipping, what it means, next week's word, past weeks, your stock in the news); at 1280 also the
## hub at week 6, a stale piece's price sheet in a hot week ("re-tag at market before you cut", the %
## against this week's market), and the Market page in week 1 (no column yet).

const MT := preload("res://scenes/hub/market_trends.gd")
const TrendCard := preload("res://scenes/hub/trend_card.gd")
const RumourCard := preload("res://scenes/hub/rumour_card.gd")
const RetagSheet := preload("res://scenes/booth/retag_sheet.gd")
const Retag := preload("res://scenes/booth/retag.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")

func _modal(script: Script) -> Node:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == script and not n._closing:
			return n
	return null

func _close(label: String) -> void:
	var ok := find_button(label)
	check(ok != null and ok.size.y >= 64.0, "the '%s' button is there and touch-sized" % label)
	await press_button(label)
	await wait(0.6)

func _setup(w: int, d: int) -> void:
	tree.root.size = Vector2i(w, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.day = d
	GameState.minute = GameState.DAY_START
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.market = {"seed": 20261217}
	Toast.clear_all(true)

## Last week's tags: every other piece on show carries a market tag (Fill the shelves) at last week's
## (neutral) price; the rest keep the preset's hand-set tags.
func _last_weeks_tags() -> void:
	# this week: clocks & tech hot, glass & ceramics cold (the preset's booth shows a dear and a cheap piece of each)
	GameState.flags["trend_force"] = {"3": {"up": "clocks_tech", "down": "glass_ceramics", "up_reason": 1, "down_reason": 0}}
	GameState.market["weeks"] = {}
	# in the news: the priciest piece of each keeps its hand-set tag, the rest were Fill-the-shelves tags
	var top := {}
	for u in BL.booth_uids():
		var x: Dictionary = GameState.get_item(str(u))
		var hx := MT.heat(x)
		if hx != "" and (not top.has(hx) or ItemDB.market_value(x) > ItemDB.market_value(GameState.get_item(str(top[hx])))):
			top[hx] = str(u)
	var i := 0
	for u in BL.booth_uids():
		var it: Dictionary = GameState.get_item(str(u))
		if not MT.applies(it):
			continue
		var h := MT.heat(it)
		var auto := i % 2 == 0
		if h != "":
			auto = str(top[h]) != str(u)
		if auto:
			it["ask_price"] = maxi(int(BL.known_value(it).value), BL.cost_floor(it))
			it["tag_auto"] = true
		i += 1

func _states(w: int) -> void:
	# --- Monday of week 3: the card opens by itself, with the re-tag offer -------------------------------
	await _setup(w, 15)
	_last_weeks_tags()
	check(MT.card_due(), "Monday week 3: the Gazette card is due")
	var plan := Retag.plan()
	print("re-tag plan (%d): %d market tags, %d hand-set off market" % [w, plan.auto.size(), plan.hand.size()])
	check(plan.auto.size() >= 2 and plan.hand.size() >= 1, "set-up: tags to move and hand-set ones off the market")
	await goto("hub")
	await wait(2.2)
	check(_modal(TrendCard) != null, "the card opens by itself on Monday morning (%d)" % w)
	check(find_button("Re-tag for this week") != null, "the card offers to re-tag")
	await wait(0.6)
	await shot("rw4_%d_monday_card" % w)
	await press_button("Re-tag for this week")
	await wait(1.2)
	check(_modal(RetagSheet) != null, "the re-tag sheet opens")
	await shot("rw4_%d_retag_sheet" % w)
	var moved_uid := str(plan.auto[0].uid)
	await press_button("Move them all")
	await wait(0.8)
	var mit: Dictionary = GameState.get_item(moved_uid)
	check(int(mit.ask_price) == BL.default_ask(mit), "Move them all: the market tags are at this week's prices")
	check(Retag.plan().auto.is_empty(), "...all of them")
	await shot("rw4_%d_retag_moved" % w)
	if find_button("Set $") != null:
		var n_hand := (Retag.plan().hand as Array).size()
		await press_button("Set $")
		await wait(0.8)
		check((Retag.plan().hand as Array).size() == n_hand - 1, "one tap fixes a hand-set tag")
		await shot("rw4_%d_retag_set_one" % w)
	await _close("Done")
	await wait(0.8)
	check(_modal(TrendCard) == null and _modal(RetagSheet) == null and not MT.card_due(), "the card and the sheet close, not due again this week")
	Toast.clear_all(true)
	await wait(0.6)
	var hub = scene()
	check(hub.trend_chip.visible and hub.trend_chip.size.y >= 64.0, "the hub shows a touch-sized hot/cold chip")
	await shot("rw4_%d_hub_chip" % w)
	# --- tap the chip: the column again ---------------------------------------------------------------
	await tap(hub.trend_chip.get_global_rect().get_center())
	await wait(1.0)
	check(_modal(TrendCard) != null, "tapping the chip opens the column again")
	await _close("Got it")
	# --- a specialist's week ----------------------------------------------------------------------------
	var t := MT.current()
	GameState.perks.append("spec_" + str(t.up))
	TrendCard.present()
	await wait(1.0)
	await shot("rw4_%d_card_specialist" % w)
	await _close("Got it")
	GameState.perks.erase("spec_" + str(t.up))
	# --- Thursday: word about next week -------------------------------------------------------------------
	await _setup(w, 18)
	MT.mark_card_seen()
	check(MT.rumour_due(), "Thursday: the rumour is due")
	await goto("hub")
	await wait(2.2)
	check(_modal(RumourCard) != null, "the rumour card opens by itself on Thursday morning (%d)" % w)
	await wait(0.6)
	await shot("rw4_%d_thursday_rumour" % w)
	await _close("Good to know")
	check(not MT.rumour_due(), "...once a week")
	Toast.clear_all(true)
	await wait(0.6)
	hub = scene()
	await shot("rw4_%d_hub_chip_rumour" % w)
	# the pencilled line on the chip opens the rumour again
	var cr: Rect2 = hub.trend_chip.get_global_rect()
	await tap(Vector2(cr.get_center().x, cr.end.y - 18))
	await wait(1.0)
	check(_modal(RumourCard) != null, "tapping next week's line on the chip opens the word again")
	await _close("Good to know")
	# --- the notebook's Market page, a few weeks in (a Thursday: next week's word too) --------------------
	await _setup(w, 39)   # week 6, Thursday
	MT.mark_card_seen()
	MT.mark_rumour_seen()
	GameState.minute = 11 * 60
	await goto("notebook", {"tab": "market"})
	await wait(1.4)
	check(MT.history(6).size() == 4, "week 6: four past weeks in the notebook")
	await shot("rw4_%d_notebook_market" % w)
	if w == 1280:
		# the hub at week 6, mid-morning (the chip with this week's trend and next week's word)
		await goto("hub", {"skip_flow": true})
		await wait(1.0)
		await shot("rw4_%d_hub_week6" % w)
		# a stale piece in the hot category, tagged under the hot market: re-tag before you cut
		var hot_uid := ""
		for u in BL.booth_uids():
			if MT.heat(GameState.get_item(str(u))) == "up":
				hot_uid = str(u)
		check(hot_uid != "", "a hot piece is on show at week 6")
		if hot_uid != "":
			var hi: Dictionary = GameState.get_item(hot_uid)
			hi["shelved_day"] = GameState.day - 9
			hi["ask_price"] = int(BL.known_value(hi).value)
			Toast.clear_all(true)
			await goto("booth")
			await wait(1.6)
			for n in tree.get_nodes_in_group("patina_modal"):
				if n.has_method("close"):
					n.close(null)
			await wait(0.6)
			Toast.clear_all(true)
			scene().open_price(hot_uid)
			await wait(1.0)
			await shot("rw4_%d_price_sheet_hot_stale" % w)
			for n in tree.get_nodes_in_group("patina_modal"):
				if n.has_method("close"):
					n.close(null)
			await wait(0.6)
		# week 1: no column yet
		GameState.load_preset("new")
		GameState.set_flag("intro_done")
		await goto("notebook", {"tab": "market"})
		await wait(1.4)
		await shot("rw4_%d_notebook_week1" % w)
		await goto("hub", {"skip_flow": true})
		await wait(1.0)
		check(not scene().trend_chip.visible, "no chip in week 1 before Thursday")

func run() -> void:
	for w in [1280, 1560]:
		await _states(w)
