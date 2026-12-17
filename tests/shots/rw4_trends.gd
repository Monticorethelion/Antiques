extends "res://tools/shot_script_base.gd"
## Rework step 4: weekly market trends. At 1280 and 1560 wide:
## Monday morning at the hub: the Gazette's "What's hot" card opens by itself (once a week); the card
## with a specialist's pencilled note; the hub afterwards with the hot/cold chip on the map's corner
## (tap: the card again); the notebook's Market page a few weeks in (this week's clipping, what it
## means, past weeks, your stock in the news); and, at 1280, the Market page in week 1 (no column yet).

const MT := preload("res://scenes/hub/market_trends.gd")
const TrendCard := preload("res://scenes/hub/trend_card.gd")

func _card() -> Node:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == TrendCard:
			return n
	return null

func _close_card() -> void:
	var ok := find_button("Got it")
	check(ok != null and ok.size.y >= 64.0, "the card's button is touch-sized")
	await press_button("Got it")
	await wait(0.6)

func _monday(w: int, d: int) -> void:
	tree.root.size = Vector2i(w, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.day = d
	GameState.minute = GameState.DAY_START
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.market = {"seed": 20261217}
	Toast.clear_all(true)

func _states(w: int) -> void:
	# --- Monday of week 3: the card opens by itself in the morning flow ------------------------------
	await _monday(w, 15)
	check(MT.card_due(), "Monday week 3: the Gazette card is due")
	await goto("hub")
	await wait(2.2)
	check(_card() != null, "the card opens by itself on Monday morning (%d)" % w)
	await wait(0.6)
	await shot("rw4_%d_monday_card" % w)
	await _close_card()
	check(_card() == null and not MT.card_due(), "the card closes and isn't due again this week")
	Toast.clear_all(true)
	await wait(0.6)
	var hub = scene()
	check(hub.trend_chip.visible and hub.trend_chip.size.y >= 64.0, "the hub shows a touch-sized hot/cold chip")
	await shot("rw4_%d_hub_chip" % w)
	# --- tap the chip: the column again ---------------------------------------------------------------
	await tap(hub.trend_chip.get_global_rect().get_center())
	await wait(1.0)
	check(_card() != null, "tapping the chip opens the column again")
	await _close_card()
	# --- a specialist's week ----------------------------------------------------------------------------
	var t := MT.current()
	GameState.perks.append("spec_" + str(t.up))
	TrendCard.present()
	await wait(1.0)
	await shot("rw4_%d_card_specialist" % w)
	await _close_card()
	GameState.perks.erase("spec_" + str(t.up))
	# --- the notebook's Market page, a few weeks in -----------------------------------------------------
	await _monday(w, 36)   # week 6
	MT.mark_card_seen()
	GameState.minute = 11 * 60
	await goto("notebook", {"tab": "market"})
	await wait(1.4)
	check(MT.history(6).size() == 4, "week 6: four past weeks in the notebook")
	await shot("rw4_%d_notebook_market" % w)
	if w == 1280:
		# the hub at week 6, mid-morning (the chip with this week's trend)
		await goto("hub", {"skip_flow": true})
		await wait(1.0)
		await shot("rw4_%d_hub_week6" % w)
		# a hot piece's price sheet in the booth ("Hot this week")
		var BL = load("res://scenes/booth/booth_logic.gd")
		var hot_uid := ""
		for u in BL.booth_uids():
			if MT.heat(GameState.get_item(str(u))) == "up":
				hot_uid = str(u)
		check(hot_uid != "", "a hot piece is on show at week 6")
		if hot_uid != "":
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
			await shot("rw4_%d_price_sheet_hot" % w)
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
		check(not scene().trend_chip.visible, "no chip in week 1")

func run() -> void:
	for w in [1280, 1560]:
		await _states(w)
