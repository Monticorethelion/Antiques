extends "res://tools/shot_script_base.gd"
## Rework step 10 (round 2): Mall Standing. At 1280 and 1560 wide:
## - Sleepy: the hub's Mall Standing chip and its card; the booth's neighbour sign (booth 16 FOR LEASE)
## - a quiet night's word: the morning toast ("The Nest's name grows: +N (...) · N to Talked about")
## - each tier-up the next morning at the hub: the title card, the tier's scene (its real opening lines,
##   not the title card), a later line, the card with the new dealers lit up, the hub with the mall pin's
##   ribbon (tier and dealers); at Destination the Gazette's feature, and the week's Gazette card waits
##   for the next hub visit (never on a tier morning)
## - the booth next door at Talked about (the Tomczaks) and at Landmark; a walk-in remarking on the mall
## - at Destination, Dot's toast and ledger with Pearl
## - at Landmark the card from the chip and the office plaque

const MS := preload("res://autoload/mall_standing.gd")
const MT := preload("res://scenes/hub/market_trends.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const DotLedger := preload("res://scenes/booth/dot_ledger.gd")
const StandingCard := preload("res://scenes/hub/standing_card.gd")
const StandingFeature := preload("res://scenes/hub/standing_feature.gd")
const TrendCard := preload("res://scenes/hub/trend_card.gd")
const HS := preload("res://autoload/society.gd")
const HW := preload("res://autoload/hartwells.gd")
const RB := preload("res://autoload/riverbank.gd")

var W := 1280

func _modal(script: Script) -> Node:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == script and not n._closing:
			return n
	return null

func _flourish_up() -> bool:
	for n in tree.root.get_children():
		if n is Flourish:
			return true
	return false

func _toast_text(prefix: String) -> String:
	for n in tree.get_nodes_in_group(Toast.GROUP):
		if n is Toast and str((n as Toast).message).begins_with(prefix):
			return str((n as Toast).message)
	return ""

func _close(label: String) -> void:
	var ok := find_button(label)
	check(ok != null and ok.size.y >= 64.0, "the '%s' button is there and touch-sized" % label)
	await press_button(label)
	await wait(0.6)

func _quiet_morning(keep_cards := false) -> void:
	GameState.minute = GameState.DAY_START
	GameState.pending_events = []
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.set_flag("dot_offer_seen", true)
	for b in SD.beats():
		GameState.set_flag("beat_" + str(b.id), true)
	# these came later (steps 19-21), each with a morning scene of its own: already open, so none plays over ours
	for venue in [HS, HW, RB]:
		venue.open_now()
	HW.data()["intro"] = GameState.day
	# the week's Gazette and Thursday's word were read already (only this step's cards show)
	if not keep_cards:
		MT.mark_card_seen()
		MT.mark_rumour_seen()
	Toast.clear_all(true)

func _setup() -> void:
	GameState.load_preset("midgame")
	GameState.autosave_enabled = false
	GameState.day = 23
	# (the midgame preset trades well enough to be talked about already: start it a quieter trader, Sleepy)
	GameState.reputation = 20
	GameState.stats["best_rep"] = 20
	GameState.stats["sold_total"] = 1000
	GameState.standing = {}
	MS.refresh()
	MS.snapshot()
	_quiet_morning()

## The booth with its neighbour sign (and the sign's toast when tapped).
func _booth(tag: String, tap_sign := false) -> void:
	_quiet_morning()
	GameState.minute = 600
	await goto("booth")
	await wait(1.0)
	Toast.clear_all(true)
	var b = scene()
	check(b.neighbour_sign != null and b.neighbour_sign.size.y >= 64.0 and b.neighbour_sign.size.x >= 64.0, "the neighbour sign is touch-sized")
	var vr: Rect2 = b.get_viewport_rect()
	check(b.neighbour_sign.get_global_rect().end.x <= vr.end.x + 1.0, "the sign stays on screen")
	if tap_sign:
		await tap(b.neighbour_sign.get_global_rect().get_center())
		await wait(0.6)
		check(_toast_text("") != "", "tapping the sign says who's next door")
	await shot("%d_booth_%s" % [W, tag])

## A walk-in remarks on the mall's name (the line booth.gd says after their greeting).
func _remark_shot() -> void:
	var b = scene()
	var cid := ""
	var line := ""
	for d in range(GameState.day, GameState.day + 14):
		for w in BL.walkin_ids():
			var who := str(BL.walkin_def(str(w)).get("who", ""))
			var l := MS.mall_remark(str(w), who, true, d)
			if l != "":
				cid = str(w)
				line = l
				break
		if cid != "":
			break
	check(line != "", "a walk-in has something to say about the mall")
	Toast.clear_all(true)
	VN.begin()
	b._vn(cid, line, "smile")
	await wait(1.6)
	await shot("%d_booth_walkin_remark" % W)
	await VN.finish()
	await wait(0.4)

## A quiet night: trading moves the standing; the morning's toast says so.
func _night_toast() -> void:
	_quiet_morning()
	GameState.reputation = 26
	GameState.stats["best_rep"] = 26
	GameState.end_day()
	var keep: Array = []
	for e in GameState.pending_events:
		if str(e.get("type", "")) == "standing_news":
			keep.append(e)
	check(keep.size() == 1, "the night queued the standing's word")
	_quiet_morning()
	GameState.pending_events = keep
	await goto("hub")
	var n := 0
	while _toast_text("The Nest's name") == "" and n < 30:
		await wait(0.2)
		n += 1
	var tt := _toast_text("The Nest's name")
	check(tt.contains("to Talked about"), "the morning toast: '%s'" % tt)
	await wait(0.5)
	await shot("%d_hub_morning_standing_toast" % W)

## The morning flow at the hub plays tier t's scene: shoot the title card, the scene's real opening
## lines, a later line, then tap through to the card.
func _tier_morning(t: int, trend_due := false) -> void:
	_quiet_morning(trend_due)
	if trend_due:
		GameState.market["card_week"] = GameState.week() - 1
		check(MT.card_due(), "(this week's Gazette card is due)")
	MS.refresh()
	check(MS.scene_due() == t, "tier %d's scene is due (due %d)" % [t, MS.scene_due()])
	await goto("hub")
	await wait(1.2)
	await shot("%d_tier%d_title_card" % [W, t])
	var n := 0
	while (_flourish_up() or not VN.active) and n < 50:
		await wait(0.2)
		n += 1
	await wait(1.6)
	check(VN.active and not _flourish_up(), "tier %d's scene is on screen (not the title card)" % t)
	await shot("%d_tier%d_scene" % [W, t])
	n = 0
	while _modal(StandingCard) == null and n < 60:
		await advance_dialogue(1, 0.3)
		n += 1
		if n == 7:
			await wait(1.0)
			await shot("%d_tier%d_scene_later" % [W, t])
	await wait(1.0)
	check(_modal(StandingCard) != null, "the card follows tier %d's scene" % t)
	await shot("%d_tier%d_card" % [W, t])
	await _close("Wonderful")
	if t == 2:
		await wait(0.6)
		check(_modal(StandingFeature) != null, "the Gazette's feature at Destination")
		await shot("%d_tier2_gazette_feature" % W)
		await _close("Got it")
	await wait(1.2)
	if trend_due:
		check(_modal(TrendCard) == null, "no Gazette trend card on a tier morning")
		check(MT.card_due(), "...it waits for the next hub visit")
	await shot("%d_tier%d_hub_after" % [W, t])
	if trend_due:
		await goto("hub")
		var k := 0
		while _modal(TrendCard) == null and k < 30:
			await wait(0.2)
			k += 1
		check(_modal(TrendCard) != null, "the next hub visit shows the week's Gazette card")
		await wait(1.2)
		await shot("%d_tier%d_next_visit_trend_card" % [W, t])
		MT.mark_card_seen()
		for lb in ["Good to know", "Got it", "Leave tags"]:
			if find_button(lb) != null:
				await press_button(lb)
				break
		await wait(0.6)

## Destination: Dot minds the booth with Pearl on the afternoon till; her toast and ledger name Pearl.
func _pearl_ledger() -> void:
	var pearl_rows := 0
	# most afternoons sell something, not every one: give her up to a week
	for d in 7:
		_quiet_morning()
		GameState.minute = 480
		DM.set_on(true)
		for u in BL.booth_uids():
			var it := GameState.get_item(u)
			it["ask_price"] = maxi(1, int(ItemDB.market_value(it) * 0.85))
		for k in 18:
			GameState.advance_time(30)
		GameState.dot_catch_up(true)
		pearl_rows = (DM._log().get("sales", []) as Array).filter(DotLedger.pearl_sale).size()
		if pearl_rows > 0:
			break
		GameState.day += 1
	check(DM.has_news(), "Dot (and Pearl) have news after a day out")
	var lg: Dictionary = DM._log()
	lg["told_walks"] = (lg.get("walkouts", []) as Array).size()
	check(pearl_rows > 0, "some sales were Pearl's, in the afternoon (%d)" % pearl_rows)
	await goto("hub", {"skip_flow": true})
	await wait(0.6)
	Toast.clear_all(true)
	DotLedger.arrive("hub")
	await wait(0.7)
	var tt := _toast_text("Dot and Pearl sold")
	check(tt != "", "the arrival toast names Pearl")
	await shot("%d_hub_dot_and_pearl_toast" % W)
	Toast.clear_all(true)
	DotLedger.present("hub")
	await wait(1.0)
	await shot("%d_ledger_with_pearl" % W)
	await tap(Vector2(30, 360))
	await wait(0.6)
	DM.set_on(false)

func _states() -> void:
	tree.root.size = Vector2i(W, 720)
	await wait(0.3)
	_setup()
	check(MS.tier() == 0, "midgame preset: Sleepy (%d points)" % MS.points())
	await goto("hub", {"skip_flow": true})
	await wait(0.8)
	await shot("%d_hub_sleepy_chip" % W)
	var chip = scene().standing_chip
	check(chip != null and chip.size.y >= 64.0, "the chip is touch-sized")
	chip.pressed.emit()
	await wait(0.8)
	check(_modal(StandingCard) != null, "tap the chip: the card")
	await shot("%d_card_sleepy" % W)
	await _close("Good to know")
	await _booth("sleepy_next_door_for_lease")
	# --- a quiet night: the standing moves without a tier-up ----------------------------------------
	await _night_toast()
	# --- Talked about: the creamer comes home ----------------------------------------------------
	GameState.story_give("larkspur_creamer", "estate", 0)
	GameState.day = 25
	await _tier_morning(1)
	await _booth("talked_about_next_door", true)
	await _remark_shot()
	# --- Destination: the teapot, a good name, good sales -----------------------------------------
	GameState.story_give("larkspur_teapot", "estate", 0)
	GameState.reputation = 90
	GameState.stats["best_rep"] = 90
	GameState.stats["sold_total"] = 26000
	GameState.customers["mabel"] = {"purchases": 5, "regular": true, "request": null, "requests_done": 3}
	# (step 11: Destination needs an exhibition; round 2: DEST is 118: the Window Walk with three pieces)
	GameState.add_standing("exhibit", 24, "window_1")
	GameState.day = 50
	await _tier_morning(2, true)
	await _pearl_ledger()
	# --- Landmark: the whole set, exhibited (step 11's hook) ------------------------------------
	GameState.story_give("larkspur_cake_stand", "estate", 0)
	GameState.story_give("larkspur_vase", "estate", 0)
	GameState.add_standing("exhibit", 25, MS.FULL_SET_KEY)
	# (step 11 round 2: Landmark at 208 takes the year's exhibitions and a big year's trade too)
	GameState.add_standing("exhibit", 30, "founders_1")
	GameState.stats["sold_total"] = 90000
	GameState.reputation = 100
	GameState.stats["best_rep"] = 100
	GameState.day = 84
	await _tier_morning(3)
	# the card from the chip at Landmark
	scene().standing_chip.pressed.emit()
	await wait(0.8)
	await shot("%d_card_landmark_from_chip" % W)
	await _close("Good to know")
	await _booth("landmark_next_door")
	# the office plaque
	GameState.set_flag("office_intro_done")
	await goto("office")
	await wait(0.8)
	await shot("%d_office_plaque" % W)

func run() -> void:
	for w in [1280, 1560]:
		W = w
		await _states()
	tree.root.size = Vector2i(1280, 720)
