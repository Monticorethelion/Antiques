extends "res://tools/shot_script_base.gd"
## Rework step 3: fresh and stale stock. At 1280 and 1560 wide:
## the booth with NEW tags on fresh pieces and dusty, cobwebbed stale ones, with the appeal card's
## "N new arrivals +X" / "N stale pieces −Y" rows and the stockroom's "Rest N stale" button; the appeal
## breakdown (New & stale row, Dot's tip, "Rest 3 stale in the stockroom"); a stale piece's price sheet
## ("Stale · on the shelf 9 days"); a returning customer's remark ("Still got the ..., I see"); the
## booth after resting the stale stock (toast, the "Fill N gaps: new stock" offer, REST cards in the
## stockroom) and after taking the offer (the gaps filled with NEW pieces).

const BL := preload("res://scenes/booth/booth_logic.gd")
const SA := preload("res://scenes/booth/stock_age.gd")

func _age(uids: Array, days: int) -> void:
	for u in uids:
		var it := GameState.get_item(str(u))
		it["shelved_day"] = GameState.day - days

func _close_modals() -> void:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.has_method("close"):
			n.close(null)
	await wait(0.6)

func _states(w: int) -> void:
	tree.root.size = Vector2i(w, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.minute = 10 * 60
	BL.ensure_booth()
	var uids: Array = BL.booth_uids()
	# sort by slot so the marks land across the shelves
	uids.sort_custom(func(a, b): return BL.slot_of(str(a)) < BL.slot_of(str(b)))
	_age(uids, 4)
	var stale: Array = [uids[1], uids[5], uids[9]]
	var fresh: Array = [uids[0], uids[3], uids[7], uids[11 % uids.size()]]
	_age(stale, 9)
	_age(fresh, 0)
	Toast.clear_all(true)
	await goto("booth")
	await wait(1.6)
	Toast.clear_all(true)
	var b = scene()
	var sm := SA.summary()
	check(int(sm.fresh) == 4 and int(sm.stale) == 3, "the booth has 4 new and 3 stale pieces (%d, %d)" % [int(sm.fresh), int(sm.stale)])
	b.open_panel("stock")
	await wait(0.6)
	check(b.drawer.rotate_btn.visible and b.drawer.rotate_btn.size.y >= 64.0, "the stockroom offers a touch-sized 'Rest 3 stale' button")
	var marks := 0
	for k in b.items:
		if b.items[k].age_state != "":
			marks += 1
	check(marks == 7, "7 pieces on the shelves carry a NEW tag or a stale look (%d)" % marks)
	await shot("rw3_%d_booth" % w)
	# --- the appeal breakdown -----------------------------------------------------------------------
	b.open_panel("")
	await wait(0.6)
	await tap(b.appeal_card.get_global_rect().get_center())
	await wait(1.2)
	check(find_button("Rest 3 stale in the stockroom") != null, "the appeal breakdown offers to rest the stale pieces")
	await shot("rw3_%d_appeal_tips" % w)
	await _close_modals()
	# --- a stale piece's price sheet ----------------------------------------------------------------
	b.open_price(str(stale[0]))
	await wait(0.8)
	await shot("rw3_%d_price_stale" % w)
	await _close_modals()
	# --- a returning customer remarks -------------------------------------------------------------
	var cid := str(BL.defs().keys()[0])
	var words := BL.item_words(str(GameState.get_item(str(stale[0])).id))
	VN.begin()
	b._vn(cid, BL.fill(str(BL.GENERIC_LINES.stale_seen[0]), words), "thinking")
	await wait(1.6)
	await shot("rw3_%d_remark" % w)
	await advance_dialogue(1, 0.3)
	VN.finish()
	await wait(0.8)
	# --- rest the stale stock -----------------------------------------------------------------------
	Toast.clear_all(true)
	b.open_panel("stock")
	await wait(0.5)
	await tap(b.drawer.rotate_btn.get_global_rect().get_center())
	await wait(0.8)
	check(int(SA.summary().stale) == 0 and BL.booth_uids().size() == uids.size() - 3, "'Rest 3 stale' takes the stale pieces down")
	check(not b.drawer.rotate_btn.visible, "the button goes once nothing is stale")
	# right after resting, the same spot offers to fill the gaps with new stock (one tap)
	check(b.drawer.refill_btn.visible and b.drawer.refill_btn.size.y >= 64.0, "after resting, the stockroom offers a touch-sized one-tap refill (%s)" % b.drawer.refill_btn.text)
	var gaps: int = b.drawer.refill_n
	check(gaps > 0, "...for %d gaps" % gaps)
	await shot("rw3_%d_rested" % w)
	b.drawer.scroll_to(str(stale[0]))
	await wait(0.3)
	await shot("rw3_%d_rested_cards" % w)
	Toast.clear_all(true)
	var before := BL.booth_uids().size()
	await tap(b.drawer.refill_btn.get_global_rect().get_center())
	await wait(1.0)
	var s2 := SA.summary()
	check(BL.booth_uids().size() == before + gaps, "the refill puts out %d pieces (%d -> %d)" % [gaps, before, BL.booth_uids().size()])
	check(int(s2.stale) == 0 and int(s2.fresh) > 4, "...as new arrivals (%d new on show)" % int(s2.fresh))
	check(not b.drawer.refill_btn.visible, "the refill offer goes once it's taken")
	await shot("rw3_%d_refilled" % w)

func run() -> void:
	for w in [1280, 1560]:
		await _states(w)
