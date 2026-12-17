extends "res://tools/shot_script_base.gd"
## Rework step 2: Dot minds the booth. At 1280 and 1560 wide:
## Dot's offer the first time you're in the booth (her line, then the choice); the booth with the
## "Leave Dot in charge" switch on and off (with its live status line); back at the hub after a morning
## out: only a toast ("Dot sold 2, +$87 · tap for her ledger"); tapping it opens the "While you were
## out" card (closed by tapping outside it); the hub afterwards (mall pin, plum line on the planner);
## a steep-tag afternoon where people walked out: the card opens by itself with a row per balked
## piece ("Lower to $X", "Go to booth"); a big Saturday at lock-up (more sales than fit, "and N more");
## the booth's switch afterwards ("Sold N · +$X today").

const BL := preload("res://scenes/booth/booth_logic.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const DotLedger := preload("res://scenes/booth/dot_ledger.gd")
const DotToggle := preload("res://scenes/booth/dot_toggle.gd")

func _modal() -> Node:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == DotLedger:
			return n
	return null

func _toast() -> Toast:
	for t in tree.get_nodes_in_group(Toast.GROUP):
		if t is Toast and (t as Toast).key == "dot_news":
			return t
	return null

func _thanks(w: int) -> void:
	var ok := find_button("Thanks, Dot")
	check(ok != null and ok.size.y >= 64.0 and ok.size.x >= 64.0, "the ledger's button is touch-sized (%d)" % w)
	check(await press_button("Thanks, Dot"), "the ledger closes")
	await wait(0.5)
	check(not DM.has_news(), "the ledger is cleared once read")

func _states(w: int) -> void:
	tree.root.size = Vector2i(w, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.minute = 8 * 60 + 10
	BL.ensure_booth()
	# --- Dot's offer, the first time you're in the booth ----------------------------------------------
	GameState.set_flag("dot_offer_seen", false)
	Toast.clear_all(true)
	await goto("booth")
	await wait(2.4)
	check(VN.active, "Dot makes her offer the first time you're in the booth")
	await shot("rw2_%d_intro_line" % w)
	await advance_dialogue(1, 0.3)
	await wait(1.6)
	await advance_dialogue(1, 0.3)
	await wait(2.6)
	await advance_dialogue(1, 0.3)
	await wait(1.6)
	await shot("rw2_%d_intro_offer" % w)
	check(await press_button("Leave Dot in charge"), "the offer has a 'Leave Dot in charge' choice")
	await wait(1.4)
	for k in 8:
		if not VN.active:
			break
		await advance_dialogue(1, 0.6)
	await wait(0.8)
	check(not VN.active, "the offer scene ends")
	check(DM.is_on() and bool(GameState.flag("dot_offer_seen")), "saying yes leaves Dot in charge (and she only asks once)")
	Toast.clear_all(true)
	var b = scene()
	check(b.dot_toggle != null and b.dot_toggle.size.y >= 64.0 and b.dot_toggle.size.x >= 64.0, "the Dot switch is touch-sized")
	await shot("rw2_%d_booth_dot_on" % w)
	await tap(b.dot_toggle.get_global_rect().get_center())
	await wait(0.4)
	check(not DM.is_on() and str(DotToggle.status()[0]).begins_with("Off"), "tapping the switch takes Dot off ('%s')" % DotToggle.status()[0])
	Toast.clear_all(true)
	await shot("rw2_%d_booth_dot_off" % w)
	await tap(b.dot_toggle.get_global_rect().get_center())
	await wait(0.3)
	check(DM.is_on(), "and on again")
	Toast.clear_all(true)
	# --- off to the venues: tags a touch under market so people buy (8:10 to 12:40) -------------------
	for u in BL.booth_uids():
		var it := GameState.get_item(u)
		it["ask_price"] = maxi(1, int(ItemDB.market_value(it) * 0.9))
	for step in [30, 45, 30, 30, 45, 30, 30, 30]:
		GameState.advance_time(step)
	GameState.dot_catch_up(true)
	check(DM.has_news(), "Dot has news after a morning out")
	# the toast shot needs sales only: say any walk-outs were already told
	var lg: Dictionary = DM._log()
	lg["told_walks"] = (lg.get("walkouts", []) as Array).size()
	await goto("hub", {"skip_flow": true})
	await wait(0.6)
	Toast.clear_all(true)
	DotLedger.arrive("hub")
	await wait(0.7)
	var t := _toast()
	check(t != null and t.message.begins_with("Dot sold"), "arriving at the hub: a toast, not the card ('%s')" % (t.message if t else ""))
	check(_modal() == null, "no card on arrival when nobody walked out")
	await shot("rw2_%d_hub_arrival_toast" % w)
	if t:
		await tap(t.get_global_rect().get_center())
	await wait(0.9)
	check(_modal() != null, "tapping the toast opens Dot's ledger")
	await shot("rw2_%d_hub_while_you_were_out" % w)
	# tap outside the card to close it
	await tap(Vector2(30, 360))
	await wait(0.6)
	check(_modal() == null and not DM.has_news(), "tapping outside the card closes it (and the ledger is read)")
	Toast.clear_all(true)
	await wait(0.3)
	await shot("rw2_%d_hub_dot_minding" % w)
	# --- a steep-tag afternoon: people walk out, Dot won't budge; the card comes by itself ------------
	for u in BL.booth_uids():
		var it := GameState.get_item(u)
		it["ask_price"] = maxi(1, int(ItemDB.market_value(it) * 2.2))
	GameState.advance_time(150)
	# rw6: Dot's dice now follow the run's seed, so give the afternoon a little longer if nobody balked yet
	for k in 4:
		var lgw: Dictionary = DM._log()
		if (lgw.get("walkouts", []) as Array).size() > int(lgw.get("told_walks", 0)):
			break
		GameState.advance_time(45)
	Toast.clear_all(true)
	DotLedger.arrive("hub")
	await wait(0.9)
	check(_modal() != null, "someone walked out: the card opens on arrival")
	var go := find_button("Go to booth")
	check(go != null and go.size.y >= 64.0, "the hub's card offers 'Go to booth'")
	var low := find_button("Lower to")
	check(low != null and low.size.y >= 64.0, "each balked piece has a 'Lower to $X' button")
	await shot("rw2_%d_ledger_walkouts" % w)
	if low:
		var txt := str(low.text)
		low.pressed.emit()
		await wait(0.3)
		check(str(low.text).begins_with("Tagged") and low.disabled, "'%s' lowers the tag and says so ('%s')" % [txt, low.text])
	await _thanks(w)
	# --- a busy Saturday: lock-up shows the whole day ---------------------------------------------------
	GameState.load_preset("midgame")
	GameState.day = 20
	GameState.minute = GameState.DAY_START
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	BL.ensure_booth()
	for it in GameState.inventory:
		var s := BL.best_free_slot(it)
		if BL.slot_of(str(it.uid)) < 0 and s >= 0 and not bool(it.get("story", false)) and not str(it.id).begins_with("larkspur"):
			GameState.booth[s] = str(it.uid)
	for u in BL.booth_uids():
		var it2 := GameState.get_item(u)
		it2["ask_price"] = maxi(1, int(ItemDB.market_value(it2) * 0.85))
	DM.set_on(true)
	GameState.advance_time(9 * 60)
	await goto("hub", {"skip_flow": true})
	await wait(0.6)
	Toast.clear_all(true)
	DM.close_day()
	DotLedger.present("night")
	await wait(0.9)
	check(find_button("Go to booth") == null, "no 'Go to booth' at lock-up")
	await shot("rw2_%d_ledger_lockup_saturday" % w)
	await _thanks(w)
	# the switch's status line after a day of sales
	await goto("booth")
	await wait(0.8)
	Toast.clear_all(true)
	check(str(DotToggle.status()[0]).begins_with("Sold"), "the switch says what she sold today ('%s')" % DotToggle.status()[0])
	await shot("rw2_%d_booth_dot_sold_today" % w)

func run() -> void:
	await _states(1280)
	await _states(1560)
