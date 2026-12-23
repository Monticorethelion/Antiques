extends "res://tools/shot_script_base.gd"
## Rework step 11: Founders' Day, endings by Mall Standing tier, Continue / Start over. At 1280 and 1560:
## - Dot's notice of Founders' Day (Wednesday before), the day's title card, the case card (Larkspur in
##   the case, the showcase), the staged scene, the hub after it (the standing toast)
## - the whole set made whole on the finale's Saturday: Dot's offer (the choice) and the showing
## - the season's end at each tier: the mall's key frame (sleepy / talked / destination / landmark), a
##   friend's line, the end card with Continue / Start over (and Start over's confirm), the hub in the
##   free-play year
## - the late "set is whole" epilogue in continue mode and its card
## Round 2: the Window Walk (day 49: notice, the window card with themed picks, the scene, the offers),
## the themed showcase choice on Founders' Day, Dot's Founders' Day ledger, the reworked end: the
## whole-set offer on Sunday 84 (not the finale's Saturday) and the end morning with the set put in the
## case and the Landmark told inside the ending; Start over's plain warning

const MS := preload("res://autoload/mall_standing.gd")
const MT := preload("res://scenes/hub/market_trends.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const LK := preload("res://autoload/larkspur.gd")
const FD := preload("res://scenes/hub/founders_day.gd")
const FoundersCard := preload("res://scenes/hub/founders_card.gd")
const FoundersOffers := preload("res://scenes/hub/founders_offers.gd")
const DotLedger := preload("res://scenes/booth/dot_ledger.gd")
const EndCard := preload("res://scenes/hub/end_card.gd")
const HS := preload("res://autoload/society.gd")
const HW := preload("res://autoload/hartwells.gd")
const RB := preload("res://autoload/riverbank.gd")

var W := 1280
var _last := ""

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

func _on_line(_who: String, text: String) -> void:
	_last = text

## Taps through the VN until the shown line contains `phrase` (or a button `option` is up). Never taps
## while no scene is playing (a stray tap would land on the hub's map). phrase and option both "":
## taps until the scene ends.
func _until(phrase: String, option := "", max_n := 90) -> bool:
	var n := 0
	var idle := 0
	while n < max_n:
		if phrase != "" and _last.contains(phrase):
			await wait(2.6)
			return true
		if option != "" and find_button(option) != null:
			await wait(0.8)
			return true
		if not VN.active:
			if phrase == "" and option == "" and n > 0:
				await wait(0.5)
				return true
			idle += 1
			if idle > 25:
				return false
			await wait(0.3)
			continue
		await advance_dialogue(1, 0.3)
		n += 1
	return false

func _wait_for(pred: Callable, secs := 12.0) -> bool:
	var t := 0.0
	while t < secs:
		if pred.call():
			return true
		await wait(0.2)
		t += 0.2
	return false

func _quiet_morning() -> void:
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
	MT.mark_card_seen()
	MT.mark_rumour_seen()
	Toast.clear_all(true)

func _setup(d: int, pieces: Array, tier := -1) -> void:
	GameState.load_preset("midgame")
	GameState.autosave_enabled = false
	GameState.day = d
	GameState.reputation = 20
	GameState.stats["best_rep"] = 20
	GameState.stats["sold_total"] = 1000
	for it in GameState.inventory.duplicate():
		if LK.is_piece(str(it.id)) and not pieces.has(str(it.id)):
			GameState.remove_item(str(it.uid), "vivian")
	for id in pieces:
		if LK.state(str(id)) != "yours":
			if LK.state(str(id)) == "elsewhere":
				LK.chains().recover(str(id), 0)
			else:
				GameState.story_give(str(id), "estate", 0)
	GameState.standing = {}
	MS.refresh()
	if tier >= 0:
		MS.data()["tier"] = tier
		MS.data()["seen"] = tier
	MS.data()["seen"] = MS.tier()
	MS.snapshot()
	_quiet_morning()

func _add(id: String) -> void:
	var it := ItemDB.make_instance(id, "antique", GameState.rng)
	it["condition"] = 96
	it["dirt"] = 0
	it["authentic"] = true
	it.erase("repro_known")
	GameState.add_item(it)

func _themed_stock() -> void:
	for id in ["postcard_mill", "railway_lantern", "bronze_heron", "club_armchair"]:
		_add(id)

## Taps the first ribboned tile not chosen (and takes out the cheapest chosen one first).
func _swap_in_theme(card) -> void:
	var out_i := -1
	for i in card.cands.size():
		if card.chosen.has(i) and (card.cands[i].theme as Dictionary).is_empty():
			if out_i < 0 or int(card.cands[i].value) < int(card.cands[out_i].value):
				out_i = i
	var in_i := -1
	for i in card.cands.size():
		if not card.chosen.has(i) and not (card.cands[i].theme as Dictionary).is_empty():
			in_i = i
			break
	if out_i >= 0 and in_i >= 0:
		card._tiles[out_i].pressed.emit()
		await wait(0.2)
		card._tiles[in_i].pressed.emit()
		await wait(0.4)

# =============================================================================================
func _window() -> void:
	_setup(45, ["larkspur_sugar_bowl", "larkspur_creamer", "larkspur_teapot"])
	GameState.reputation = 70
	GameState.stats["best_rep"] = 70
	check(FD.notice_event() == "window", "Dot's Window Walk notice is due on Wednesday")
	await goto("hub")
	check(await _until("Window Walk again"), "the notice plays at the hub")
	await shot("%d_window_notice" % W)
	await _until("", "", 40)
	await wait(1.0)
	GameState.day = 49
	_quiet_morning()
	_themed_stock()
	check(FD.due_event() == "window", "the Window Walk is due on day 49")
	await goto("hub")
	await wait(0.9)
	await shot("%d_window_title_card" % W)
	check(await _wait_for(func(): return _modal(FoundersCard) != null), "the window card")
	await wait(1.0)
	var card = _modal(FoundersCard)
	await shot("%d_window_card_priciest" % W)
	if card:
		await _swap_in_theme(card)
		await shot("%d_window_card_themed" % W)
	await press_button("Dress the window")
	check(await _until("streetlights come on"), "the Window Walk scene")
	await shot("%d_window_scene" % W)
	await _until("lawnmowers")
	await shot("%d_window_scene_end" % W)
	await _until("", "", 40)
	if await _wait_for(func(): return _modal(DotLedger) != null, 4.0):
		await wait(0.8)
		await shot("%d_window_dot_ledger" % W)
		_modal(DotLedger).close("ok")
		await wait(0.6)
	check(await _wait_for(func(): return _modal(FoundersOffers) != null), "the visitors' offers")
	await wait(0.8)
	await shot("%d_window_offers" % W)
	await press_button("Done")
	check(await _wait_for(func(): return _toast_text("The Window Walk") != ""), "the standing toast after the walk")
	await wait(0.5)
	await shot("%d_window_hub_after" % W)
	check(MS.has_exhibit("window_1"), "recorded")

func _founders() -> void:
	_setup(73, ["larkspur_sugar_bowl", "larkspur_creamer", "larkspur_teapot"])
	GameState.reputation = 50
	GameState.stats["best_rep"] = 50
	check(FD.notice_due(), "Dot's notice is due on Wednesday")
	await goto("hub")
	check(await _until("FOUNDERS' DAY"), "the notice plays at the hub")
	await shot("%d_founders_notice" % W)
	await _until("A tasteful sign")
	await shot("%d_founders_notice_later" % W)
	await _until("", "", 40)
	await wait(1.0)
	# --- the day itself ---------------------------------------------------------------------
	GameState.day = 77
	_quiet_morning()
	_themed_stock()
	# Dot minds the booth while you're at the case: a stocked booth, so the ledger has something to say
	GameState.minute = 9 * 60
	check(FD.due_today(), "Founders' Day is due on day 77")
	await goto("hub")
	await wait(0.9)
	await shot("%d_founders_title_card" % W)
	check(await _wait_for(func(): return _modal(FoundersCard) != null), "the case card")
	await wait(1.0)
	var card = _modal(FoundersCard)
	check(card != null and card._tiles.size() > 0, "the showcase has candidates")
	await shot("%d_founders_case_card" % W)
	# the themed showcase: swap a pricey plain piece for one that tells a story
	if card:
		await _swap_in_theme(card)
		await shot("%d_founders_case_card_themed" % W)
	var ob := find_button("Open the case")
	check(ob != null and ob.size.y >= 64.0, "'Open the case' is touch-sized")
	await press_button("Open the case")
	check(await _until("Founders' Day. Bunting"), "the day's scene")
	await shot("%d_founders_scene_opening" % W)
	check(await _until("painted larkspurs on cream"), "three pieces: the case line")
	await shot("%d_founders_scene_case" % W)
	await _until("reading the cards")
	await shot("%d_founders_scene_story" % W)
	await _until("lit it from the left")
	await shot("%d_founders_scene_vivian" % W)
	await _until("", "", 40)
	check(await _wait_for(func(): return _modal(DotLedger) != null, 6.0), "Dot's Founders' Day ledger")
	await wait(1.0)
	await shot("%d_founders_dot_ledger" % W)
	if _modal(DotLedger):
		_modal(DotLedger).close("ok")
		await wait(0.6)
	check(await _wait_for(func(): return _modal(FoundersOffers) != null), "the visitors' offers")
	await wait(0.8)
	var oc = _modal(FoundersOffers)
	if oc:
		var sb := find_button("Sell ")
		if sb:
			sb.pressed.emit()
			await wait(0.4)
	await shot("%d_founders_offers" % W)
	await press_button("Done")
	check(await _wait_for(func(): return _toast_text("Founders' Day") != ""), "the standing toast after the day")
	await wait(0.6)
	await shot("%d_founders_hub_after" % W)
	check(MS.has_exhibit("founders_1"), "recorded")

func _big_year() -> void:
	GameState.reputation = 100
	GameState.stats["best_rep"] = 100
	GameState.stats["sold_total"] = 90000
	GameState.add_standing("exhibit", 25, "window_1")
	GameState.add_standing("exhibit", 30, "founders_1")
	for k in ["fd_notice_1", "fw_notice_1"]:
		GameState.flags[k] = 1
	GameState.flags["fd_done_1"] = 30
	GameState.flags["fw_done_1"] = 25

func _whole_offer() -> void:
	# the finale's vase came home on Saturday (83): Dot's offer waits for Sunday (84)
	_setup(83, LK.PIECES.duplicate())
	_big_year()
	MS.refresh()
	MS.data()["seen"] = MS.tier()
	check(not FD.whole_due(), "not on the finale's Saturday")
	GameState.day = 84
	_quiet_morning()
	check(FD.whole_due(), "Sunday with all five: Dot's offer")
	await goto("hub")
	check(await _until("", "Open the case. All five"), "Dot's offer, as a choice")
	await shot("%d_whole_offer_choice" % W)
	await press_button("Open the case. All five")
	check(await _until("together in one case"), "the showing")
	await shot("%d_whole_show" % W)
	await _until("photograph")
	await shot("%d_whole_show_marisol" % W)
	await _until("", "", 40)
	check(MS.has_exhibit(MS.FULL_SET_KEY), "the whole set exhibited")

## The season's end morning (day 85) when the set never went on show (Dot's Sunday offer turned down):
## the set goes in the case inside the ending, and the Landmark it brings is told there too.
func _end_morning() -> void:
	_setup(83, LK.PIECES.duplicate())
	_big_year()
	MS.refresh()
	MS.data()["seen"] = MS.tier()
	GameState.day = 85
	_quiet_morning()
	GameState.flags["season_over"] = true
	GameState.flags["fd_whole_ask"] = 84
	GameState.pending_events = [{"type": "season_end"}]
	check(MS.tier() == 2 and FD.whole_ready(), "a Destination with the whole set never shown")
	await goto("hub")
	check(await _until("Dot came in at six"), "the set goes in the case inside the ending")
	await shot("%d_end_morning_case" % W)
	check(await _until("met last night"), "the Landmark, told inside the ending")
	await shot("%d_end_morning_landmark_news" % W)
	check(MS.tier() == 3 and MS.data().seen == 3, "Landmark, its scene folded in")
	check(await _until("", "Same time tomorrow."), "the coda's choice")
	await press_button("Same time tomorrow.")
	await _until("", "Continue", 40)
	check(await _wait_for(func(): return _modal(EndCard) != null), "the end card")
	await wait(1.2)
	await shot("%d_end_morning_card" % W)
	await press_button("Continue")
	await wait(1.2)

# =============================================================================================
const MALL_PHRASE := ["still a quiet mall", "hum in the aisles", "license plates", "brass plaque by the front door"]
const FRIEND_PHRASE := ["Same stool", "second stool", "featured seller", "Folding chairs"]

func _season_end(t: int, end_card := false) -> void:
	var pieces: Array = [[], ["larkspur_vase"], ["larkspur_sugar_bowl", "larkspur_creamer", "larkspur_teapot"], LK.PIECES.duplicate()][t]
	_setup(85, pieces, t)
	GameState.flags["season_over"] = true
	if t >= 2:
		GameState.add_standing("exhibit", 20, "founders_1")
	if t == 3:
		FD.show_whole()
	if t == 2:
		GameState.flags["finale_result"] = "lost_vivian"
	MS.data()["tier"] = t
	MS.data()["seen"] = t
	GameState.pending_events = [{"type": "season_end"}]
	await goto("hub")
	check(await _until(MALL_PHRASE[t]), "tier %d: the mall's ending" % t)
	await shot("%d_ending_tier%d_%s" % [W, t, MS.TIER_IDS[t]])
	check(await _until(FRIEND_PHRASE[t]), "tier %d: a friend's line" % t)
	await shot("%d_ending_tier%d_friend" % [W, t])
	check(await _until("", "Same time tomorrow."), "the coda's choice")
	await press_button("Same time tomorrow.")
	await _until("", "Continue", 40)
	check(await _wait_for(func(): return _modal(EndCard) != null), "the end card")
	await wait(1.2)
	if end_card:
		await shot("%d_end_card_tier%d" % [W, t])
		var so := find_button("Start over")
		var co := find_button("Continue")
		check(so != null and co != null and so.size.y >= 64.0 and co.size.y >= 64.0, "Continue / Start over, touch-sized")
		if t == 0:
			await press_button("Start over")
			await wait(1.0)
			await shot("%d_start_over_confirm" % W)
			await press_button("Keep this booth")
			await _wait_for(func(): return _modal(EndCard) != null)
			await wait(1.0)
	await press_button("Continue")
	await wait(1.5)
	check(bool(GameState.flags.get("free_play", false)), "Continue: the free-play year")
	if end_card and t == 3:
		Toast.clear_all(true)
		await shot("%d_hub_free_play_year" % W)

func _late() -> void:
	_setup(133, LK.PIECES.duplicate())
	GameState.flags["season_over"] = true
	GameState.flags["free_play"] = true
	GameState.flags["end_pieces"] = 2
	GameState.flags["end_variant"] = "modest"
	GameState.add_standing("exhibit", 8, "founders_1")
	GameState.day = 132
	FD.show_whole()
	GameState.day = 133
	GameState.reputation = 60
	GameState.stats["best_rep"] = 60
	GameState.stats["lk_cashless"] = 2
	MS.refresh()
	MS.data()["seen"] = MS.tier()
	check(FD.late_due(), "the late epilogue is due")
	await goto("hub")
	await wait(0.9)
	await shot("%d_late_title_card" % W)
	check(await _until("holds all five"), "the late epilogue")
	await shot("%d_late_epilogue" % W)
	await _until("way of my shop")
	await shot("%d_late_epilogue_vivian" % W)
	await _until("", "Keep trading", 30)
	check(await _wait_for(func(): return _modal(EndCard) != null), "the late card")
	await wait(1.2)
	await shot("%d_late_card" % W)
	await press_button("Keep trading")
	await wait(1.0)
	check(not FD.late_due(), "once")

func _states() -> void:
	tree.root.size = Vector2i(W, 720)
	await wait(0.3)
	await _window()
	await _founders()
	await _whole_offer()
	await _end_morning()
	for t in 4:
		await _season_end(t, t == 0 or t == 3)
	await _late()

func run() -> void:
	VN.line_shown.connect(_on_line)
	for w in [1280, 1560]:
		W = w
		await _states()
	tree.root.size = Vector2i(1280, 720)
