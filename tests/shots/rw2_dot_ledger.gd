extends "res://tools/shot_script_base.gd"
## Rework step 2: Dot minds the booth. At 1280 and 1560 wide:
## the booth with the "Leave Dot in charge" switch off, then on; a morning out at the venues; the hub's
## "While you were out" ledger (sales, walk-outs, Dot's cut, her line); the hub afterwards (the mall pin
## says Dot's minding, a plum line under her hours on the planner chart); a steep-tag afternoon where
## nobody pays the tag (all walk-outs); and a big Saturday (more sales than fit, "and N more").

const BL := preload("res://scenes/booth/booth_logic.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const DotLedger := preload("res://scenes/booth/dot_ledger.gd")

func _ledger(label: String) -> void:
	Toast.clear_all(true)
	DotLedger.present()
	await wait(0.9)
	await shot(label)
	var ok := find_button("Thanks, Dot")
	check(ok != null and ok.size.y >= 64.0 and ok.size.x >= 64.0, "the ledger's button is touch-sized")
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
	Toast.clear_all(true)
	await goto("booth")
	await wait(0.8)
	Toast.clear_all(true)
	var b = scene()
	check(b.dot_toggle != null and b.dot_toggle.size.y >= 64.0 and b.dot_toggle.size.x >= 64.0, "the Dot switch is touch-sized")
	await shot("rw2_%d_booth_dot_off" % w)
	await tap(b.dot_toggle.get_global_rect().get_center())
	await wait(0.5)
	check(DM.is_on(), "tapping the switch leaves Dot in charge")
	await shot("rw2_%d_booth_dot_on" % w)
	# off to the venues: the thrift and the antique store, a bit of workshop (8:10 to 12:40)
	for step in [30, 45, 30, 30, 45, 30, 30, 30]:
		GameState.advance_time(step)
	check(DM.has_news(), "Dot has news after a morning out")
	await goto("hub", {"skip_flow": true})
	await wait(0.6)
	await _ledger("rw2_%d_hub_while_you_were_out" % w)
	Toast.clear_all(true)
	await wait(0.4)
	await shot("rw2_%d_hub_dot_minding" % w)
	# a steep-tag afternoon: everyone balks at the tags, Dot won't budge
	for u in BL.booth_uids():
		var it := GameState.get_item(u)
		it["ask_price"] = maxi(1, int(ItemDB.market_value(it) * 3))
	GameState.advance_time(150)
	await _ledger("rw2_%d_ledger_all_walkouts" % w)
	# a busy Saturday out: more sales than the page has rows for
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
		it2["ask_price"] = maxi(1, int(ItemDB.market_value(it2) * 0.95))
	DM.set_on(true)
	GameState.advance_time(9 * 60)
	await goto("hub", {"skip_flow": true})
	await wait(0.6)
	await _ledger("rw2_%d_ledger_big_saturday" % w)

func run() -> void:
	await _states(1280)
	await _states(1560)
