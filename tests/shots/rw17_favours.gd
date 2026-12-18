extends "res://tools/shot_script_base.gd"
## Rework step 17: favours by friendship tier. At 1280 and 1560 wide (one at a time: RW17_W=1280 or
## RW17_W=1560; SHOT_TIMEOUT=1200):
## - the booth: Dot's cameo with a favour to offer, the slip ("Dot has a favour to offer"), the scene, the toast
## - Dot's ledger card with her friend's rate pencilled on the slip
## - a piece's price sheet: "Benny's page" and "Ask Vivian" in the actions row; Benny's word on a silly tag
## - the Swapline phone's selling page: ON BENNY'S PAGE (with Benny's note on the silly tag)
## - the week card: Marisol's PREVIEW day
## - the estate trip card on preview day, the walk round, the picker
## - Ike's morning call (the card), and June's finder (the card)
## - the auction: Gus's word before the sale and GUS'S NOD on the run sheet (Kindred), and his two doors,
##   ONE OF TWO, at Friendly
## - the People page: "What she'll do for you" (Dot, June with "Ask June to find something", Ike paused)

const FR := preload("res://autoload/friendship.gd")
const FV := preload("res://autoload/favours.gd")
const FavourUI := preload("res://scenes/hub/favour_ui.gd")
const MT := preload("res://scenes/hub/market_trends.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const DotLedger := preload("res://scenes/booth/dot_ledger.gd")
const PriceSheet := preload("res://scenes/booth/price_sheet.gd")
const WeekCard := preload("res://scenes/hub/week_card.gd")
const TripCard := preload("res://scenes/hub/trip_card.gd")
const AData := preload("res://scenes/venues/auction/auction_data.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")

var W := 1280

func _setup(d: int, hh: int) -> void:
	tree.root.size = Vector2i(W, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.day = d
	GameState.minute = hh * 60
	GameState.money = 3000
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.pending_events = []
	GameState.set_flag("dot_offer_seen", true)
	GameState.set_flag("ws_intro_done", true)
	for b in SD.beats():
		GameState.set_flag("beat_" + str(b.id), true)
	for b in ["w12_eve", "finale"]:
		GameState.flags.erase("beat_" + b)
	for k in GameState.flags.keys():
		if str(k).begins_with("beat_") and str(k).ends_with("_at"):
			GameState.flags.erase(k)
	GameState.flags["p6_met_ike"] = true
	GameState.flags["p6_antique"] = {"met": true, "backroom": true, "week_told": 4, "topup_told": 24, "find_told": 4}
	GameState.flags["p5_met_marisol_estate"] = true
	GameState.flags["p5_met_gus"] = true
	GameState.flags["vivian_first"] = "polite"
	GameState.market = {"seed": 20261218}
	MT.mark_card_seen()
	MT.mark_rumour_seen()
	for f in FR.friends():
		GameState.relationships[str(f)] = 1
	GameState.relationships["vivian"] = 0
	# every chapter told (no chapter buttons in the way)
	var CH = load("res://autoload/chapters.gd")
	for a in CH.friends():
		for c in CH.chapters(str(a)):
			GameState.flags["ch_" + str(c.id)] = 1
	FR.reset_best()
	for f in FR.friends():
		var e := FR.entry(str(f))
		e["chat_day"] = -1
		e["visit_day"] = -1
	GameState.friendship.erase("eve")
	GameState.favours = {}
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false
		fc._queue.clear()
	Toast.clear_all(true)

func _tier(npc: String, t: int, told := -1) -> void:
	var e := FR.entry(npc)
	e["warm"] = maxi(0, int(e.get("warm", 0)) + int(FR.TIER_PTS[t]) - FR.points(npc))
	FR.reset_best()
	FV.tell(npc, FV.unlocked(npc) if told < 0 else told)

func _dismiss_cards() -> void:
	for lbl in ["Good to know", "Got it", "Not now"]:
		if find_button(lbl):
			await press_button(lbl)
			await wait(0.4)

func _day_on(d: int, wd: int) -> int:
	for k in 14:
		if GameState.weekday_index(d + k) == wd and GameState.MS.event_on(d + k) == "":
			return d + k
	return d

func _btn_prefix(pfx: String, under: Node = null) -> BaseButton:
	var stack: Array = [under if under else tree.root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is BaseButton and n.is_visible_in_tree() and "text" in n and str(n.text).begins_with(pfx):
			return n
		stack.append_array(n.get_children())
	return null

func _modal(script) -> Node:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == script:
			return n
	for c in tree.root.get_children():
		if c.get_script() == script:
			return c
	return null

func _skip_vn(pick := 0, max_taps := 80, shot_at := -1, tag := "") -> void:
	var n := 0
	for i in max_taps:
		if not VN.active:
			await wait(0.2)
			if not VN.active:
				return
		if VN._choice.visible:
			VN._choice._on_pick(pick)
			await wait(0.4)
			continue
		n += 1
		if n == shot_at:
			await wait(0.9)
			await shot(tag)
		await advance_dialogue(1, 0.25)

## The hub, settled: any morning scene played through, cards dismissed, toasts cleared.
func _hub() -> void:
	await goto("hub", {"skip_flow": true})
	await wait(1.0)
	for k in 3:
		await _skip_vn(0, 60)
		await _dismiss_cards()
		await wait(0.4)
	Toast.clear_all(true)

func _wait_for(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		await wait(0.1)
		t += 0.1
	return false

# ---------------------------------------------------------------------------------------------------
## The booth, a Tuesday afternoon: Dot (Close, the favour not yet offered) with a favour; the slip, the
## scene, the toast.
func _offer() -> void:
	await _setup(_day_on(36, 1), 14)
	_tier("dot", 3, 0)
	var fc = GameState.friend_chat()
	fc.enabled = true
	await goto("booth")
	await wait(1.0)
	await _dismiss_cards()
	Toast.clear_all(true)
	var p: Control = null
	for i in 40:
		if fc._prompts.has("dot") and fc._prompts["dot"].visible:
			p = fc._prompts["dot"]
			break
		await wait(0.25)
	check(p != null, "Dot's cameo (%s)" % (str(p.get_meta("mode", "")) if p else "none"))
	await wait(0.6)
	await shot("rw17_%d_booth_cameo_favour" % W)
	if p == null:
		fc.enabled = false
		return
	await tap(p.get_global_rect().get_center())
	await wait(0.8)
	check(fc.slip_open() and (str(fc._slip.visit_txt) + str(fc._slip.visit_note)).contains("favour"), "the slip offers the favour (%s / %s)" % ([str(fc._slip.visit_txt), str(fc._slip.visit_note)] if fc.slip_open() else ["no slip", ""]))
	await shot("rw17_%d_booth_slip_favour" % W)
	var b: BaseButton = null
	if fc.slip_open():
		b = find_button(str(fc._slip.visit_txt))
	if b:
		await tap(b.get_global_rect().get_center())
		check(await _wait_for(func(): return VN.active, 4.0), "the visit plays")
		check(_modal(PriceSheet) == null, "...and the tap didn't open the shelf's price sheet under the slip")
		await _skip_vn(0, 120, 3, "rw17_%d_booth_dot_scene" % W)
		await wait(0.6)
		await shot("rw17_%d_booth_dot_toast" % W)
	check(FV.level("dot") == 2, "Dot's favour now at level 2 (%d)" % FV.level("dot"))
	fc.enabled = false

## Dot's ledger after an afternoon away: her friend's rate on the slip.
func _ledger() -> void:
	await _setup(_day_on(36, 1), 10)
	_tier("dot", 4)
	DM.set_on(true)
	await _hub()
	for i in 14:
		GameState.advance_time(30)
		GameState.dot_catch_up(true)
	if DM.has_news():
		DotLedger.present("hub")
		if await _wait_for(func(): return _modal(DotLedger) != null, 4.0):
			await wait(1.0)
			await shot("rw17_%d_dot_ledger_family_rate" % W)
			_modal(DotLedger).close("ok")
			await wait(0.5)
	else:
		check(false, "Dot had news to show")

## A booth piece's price sheet (Benny's page, Vivian's look) and the Swapline phone's selling page.
func _booth_sheet() -> void:
	await _setup(_day_on(36, 1), 11)
	_tier("benny", 3)
	_tier("vivian", 3)
	await goto("booth")
	await wait(1.0)
	await _dismiss_cards()
	Toast.clear_all(true)
	var us := BL.booth_uids()
	check(us.size() >= 3, "pieces on the shelves")
	if us.size() >= 2:
		FV.set_cross(str(us[1]), true)
	if us.is_empty():
		return
	PriceSheet.open(GameState.get_item(str(us[0])), true)
	await wait(1.0)
	await shot("rw17_%d_price_sheet_benny_vivian" % W)
	var b: BaseButton = _btn_prefix("Ask Vivian")
	check(b != null, "the Ask Vivian button")
	if b:
		await tap(b.get_global_rect().get_center())
		await wait(0.8)
		await shot("rw17_%d_price_sheet_vivian_said" % W)
	var b2: BaseButton = _btn_prefix("Benny's page")
	check(b2 != null, "the Benny button")
	if b2:
		await tap(b2.get_global_rect().get_center())
		await wait(0.6)
		await shot("rw17_%d_price_sheet_on_bennys_page" % W)
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.has_method("close"):
			n.close({})
	await wait(0.5)
	Toast.clear_all(true)
	# a silly tag (four times the street price): on his page, Benny says nobody will pay it
	if us.size() >= 3:
		FV.set_cross(str(us[0]), false)
		var it2 := GameState.get_item(str(us[2]))
		it2["ask_price"] = FV.benny_street(it2) * 4
		it2.erase("tag_auto")
		PriceSheet.open(it2, true)
		await wait(1.0)
		var b3: BaseButton = _btn_prefix("Benny's page")
		if b3:
			await tap(b3.get_global_rect().get_center())
			await wait(0.6)
			check(FV.benny_word(it2) != "", "Benny's word on a silly tag")
			await shot("rw17_%d_price_sheet_benny_silly_tag" % W)
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.has_method("close"):
			n.close({})
	await wait(0.5)
	# a sale on his page last night, for the log
	var e := FV.ent("benny")
	e["sold"] = [{"d": GameState.day - 1, "id": str(GameState.get_item(str(us[0])).get("id", "")), "price": 48, "who": "@riverbend.r"}]
	Toast.clear_all(true)
	var bo = scene()
	if bo and bo.has_method("open_swapline"):
		bo.open_swapline()
		await wait(1.2)
		var ph = null
		for n in tree.get_nodes_in_group("swapline_phone"):
			ph = n
		if ph:
			ph.show_page("selling")
			await wait(0.8)
			await shot("rw17_%d_swapline_bennys_page" % W)
			if "scroll" in ph and ph.scroll:
				ph.scroll.scroll_vertical = 2000
				await wait(0.4)
				await shot("rw17_%d_swapline_bennys_page_end" % W)
			ph.queue_free()
			await wait(0.4)

## The hub: the week card with Marisol's PREVIEW; the estate trip card on preview day; the walk round and
## the picker.
func _preview() -> void:
	await _setup(_day_on(36, 0), 9)
	_tier("marisol", 4)
	await _hub()
	WeekCard.present()
	await wait(1.0)
	await shot("rw17_%d_week_card_preview" % W)
	var wc := _modal(WeekCard)
	if wc:
		wc.close(null)
	await wait(0.5)
	GameState.day = _day_on(GameState.day, 3)
	GameState.minute = 9 * 60
	# (round 2: back to the hub so its top bar shows the preview day, not the Monday before)
	await _hub()
	check(not FV.preview_today().is_empty(), "a preview day (day %d)" % GameState.day)
	TripCard.open_for("estate")
	await wait(1.0)
	await shot("rw17_%d_trip_card_preview" % W)
	var b: BaseButton = _btn_prefix("Preview with Marisol")
	check(b != null, "the trip card's Preview button")
	if b == null:
		return
	await tap(b.get_global_rect().get_center())
	await wait(0.8)
	await _skip_vn(0, 20, 1, "rw17_%d_preview_walk_round" % W)
	await wait(1.0)
	await shot("rw17_%d_preview_picker" % W)
	var pk := _modal(load("res://scenes/hub/favour_pick.gd"))
	check(pk != null, "the picker")
	if pk:
		pk.toggle(0)
		pk.toggle(1)
		await wait(0.4)
		await shot("rw17_%d_preview_picker_two" % W)
		var ok: BaseButton = find_button("Hold these", pk)
		if ok:
			await tap(ok.get_global_rect().get_center())
		await wait(0.8)
		await shot("rw17_%d_preview_toast" % W)

## Ike's Wednesday call (Close), and June's finder from her People page.
func _calls() -> void:
	await _setup(_day_on(36, 2), 8)
	_tier("ike", 3)
	await _hub()
	FavourUI.ike_call_flow()
	await wait(1.2)
	await shot("rw17_%d_ike_call" % W)
	var b: BaseButton = find_button("Hold it for me")
	check(b != null, "Ike's card: Hold it for me")
	if b:
		await tap(b.get_global_rect().get_center())
		await wait(0.8)
		await shot("rw17_%d_ike_call_held" % W)
	# Kindred: Saturday's call, dropped round (in your stockroom by morning)
	await _setup(_day_on(36, 5), 8)
	_tier("ike", 4)
	await _hub()
	FavourUI.ike_call_flow()
	await wait(1.2)
	await shot("rw17_%d_ike_call_kindred" % W)
	var kb: BaseButton = _btn_prefix("Drop it round")
	if kb:
		await tap(kb.get_global_rect().get_center())
		await wait(0.8)
		await shot("rw17_%d_ike_call_kindred_toast" % W)
	# June (Close): her People page, then the finder card
	_tier("june", 3)
	await goto("notebook", {"tab": "people", "person": "june"})
	await wait(1.0)
	await shot("rw17_%d_people_june" % W)
	var nb = scene()
	if nb and nb.has_method("scroll_right"):
		Toast.clear_all(true)
		for y in [700.0, 1050.0, 1400.0]:
			nb.scroll_right(y)
			await wait(0.5)
			await shot("rw17_%d_people_june_%d" % [W, int(y)])
	FavourUI.june_request()
	await wait(1.0)
	await shot("rw17_%d_june_finder" % W)
	var pk := _modal(load("res://scenes/hub/favour_pick.gd"))
	if pk:
		pk.toggle(0)
		await wait(0.3)
		var ok: BaseButton = find_button("Ask June", pk)
		if ok:
			await tap(ok.get_global_rect().get_center())
		await wait(0.8)
		await shot("rw17_%d_june_asked" % W)

## The auction: Gus's word (Close) and his nod on the run sheet. A sale day with something hiding.
func _auction(tier := 4, from := 30) -> void:
	await _setup(from, 9)
	var d := from
	for k in 60:
		var dd := from + k
		if not [2, 5].has(GameState.weekday_index(dd)) or GameState.MS.event_on(dd) != "" or dd == 33 or dd == 34:
			continue
		GameState.day = dd
		var u: Array = AData.make_day(dd).get("units", [])
		if u.any(func(x): return bool(x.get("jackpot", false))):
			d = dd
			break
	GameState.day = d
	_tier("gus", tier)
	await goto("venue_auction", {"no_travel": true})
	await wait(1.0)
	var said := false
	for i in 60:
		if not VN.active:
			if said or i > 20:
				break
			await wait(0.3)
			continue
		if VN._choice.visible:
			VN._choice._on_pick(0)
			await wait(0.4)
			continue
		var t := str(VN._box.text if "_box" in VN and VN._box and "text" in VN._box else "")
		if not FV.gus_nods().is_empty() and not said:
			said = true
			await wait(1.0)
			await shot("rw17_%d_auction_gus_word_t%d" % [W, tier])
		await advance_dialogue(1, 0.3)
	await wait(1.0)
	check(FV.gus_nods().size() == (1 if tier >= 4 else 2), "Gus's word at tier %d: %d door(s) (day %d)" % [tier, FV.gus_nods().size(), d])
	await shot("rw17_%d_auction_run_sheet_t%d" % [W, tier])

## The People page: Dot (Kindred, all three), Ike paused (on the outs), Benny's offer in red pen.
func _people() -> void:
	await _setup(_day_on(36, 1), 11)
	_tier("dot", 4)
	_tier("ike", 3)
	_tier("benny", 3, 1)
	GameState.relationships["ike"] = -1
	await goto("notebook", {"tab": "people", "person": "dot"})
	await wait(1.0)
	Toast.clear_all(true)
	var nb = scene()
	_tier("gus", 1)
	for npc in ["dot", "ike", "benny", "gus", "marisol"]:
		nb.select_person(npc)
		await wait(0.8)
		await shot("rw17_%d_people_%s" % [W, npc])
		for y in [700.0, 1050.0, 1400.0]:
			nb.scroll_right(y)
			await wait(0.6)
			await shot("rw17_%d_people_%s_%d" % [W, npc, int(y)])

func run() -> void:
	var widths := [1280, 1560]
	if OS.get_environment("RW17_W") != "":
		widths = [int(OS.get_environment("RW17_W"))]
	PatinaSettings.ensure_loaded()
	for w in widths:
		W = w
		await _offer()
		await _ledger()
		await _booth_sheet()
		await _preview()
		await _calls()
		await _auction(4, 30)
		await _auction(1, 44)
		await _people()
	tree.root.size = Vector2i(1280, 720)
