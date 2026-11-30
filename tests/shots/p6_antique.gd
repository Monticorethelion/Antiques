extends "res://tools/shot_script_base.gd"
## P6: Albright's Antiques — June's first-visit intro, the shop with hotspots, each curated display
## (vitrine, salon wall, jewelry case, parlour floor), the item card with June's ticket, asking June
## about a piece (set + Larkspur hints), haggling (talking points, counter, insult, final word, deal),
## the purchase, the back room unlocking and the back room itself, the locked back room.

func _skip_vn(max_taps := 12) -> void:
	for i in max_taps:
		if not VN.active:
			return
		await advance_dialogue(1, 0.45)

func run() -> void:
	GameState.load_preset("midgame")
	GameState.money = 4000
	GameState.flags.erase("p6_antique")
	GameState.flags.erase("p6_antique_cycle")
	GameState.relationships["june"] = 1
	await goto("venue_antique")
	await wait(1.3)
	await shot("june_intro")
	await _skip_vn()
	await wait(0.6)
	await shot("shop_room")
	var s = scene()
	for d in ["vitrine", "wall", "case", "floor"]:
		s.open_display(d)
		await wait(0.8)
		await shot("display_" + d)
	# locked back room
	s._back_locked()
	await wait(0.9)
	await shot("back_room_locked")
	await _skip_vn()
	# item card on the vitrine
	s.open_display("vitrine")
	await wait(0.6)
	var e: Dictionary = s.stock.vitrine[0]
	for x in s.stock.vitrine:
		if str(ItemDB.get_def(str(x.inst.id)).get("set_id", "")) != "":
			e = x
			break
	s._on_item(e, s.view.nodes[e.key])
	await wait(0.9)
	await shot("item_card_ticket")
	await press_button("Ask June")
	await wait(1.0)
	await shot("ask_june")
	await advance_dialogue(1, 0.8)
	await wait(0.4)
	await shot("ask_june_set_hint")
	await _skip_vn()
	await wait(0.8)
	await press_button("Haggle")
	await wait(1.2)
	await shot("haggle_open")
	var h = s.haggle_view
	h._talk("admire")
	await wait(1.6)
	await shot("haggle_admire")
	h.offer = h._clamp(int(h.ticket * 0.45))
	h._refresh()
	h.make_offer()
	await wait(1.6)
	await shot("haggle_insult")
	h.offer = h._clamp(int(h.floor_price * 0.9))
	h._refresh()
	h.make_offer()
	await wait(1.6)
	await shot("haggle_counter")
	h._talk("flaw")
	await wait(1.6)
	await shot("haggle_flaw")
	h.offer = h._clamp(h.floor_price)
	h._refresh()
	h.make_offer()
	await wait(1.6)
	await shot("haggle_deal")
	h._pay()
	await wait(1.2)
	await shot("purchase_june_line")
	await _skip_vn()
	await wait(0.6)
	await shot("vitrine_after_purchase")
	# final word: run patience out on another piece
	s.open_display("wall")
	await wait(0.5)
	var w: Dictionary = s.stock.wall[0]
	s.busy = false
	s.haggle(w)
	await wait(0.8)
	h = s.haggle_view
	for i in 3:
		h.offer = h._clamp(int(h.ticket * 0.4))
		h._refresh()
		h.make_offer()
		await wait(0.5)
	await wait(1.2)
	await shot("haggle_final_word")
	h._walk()
	await wait(2.0)
	await shot("walked_away")
	# buy enough to open the back room
	GameState.relationships["june"] = 4
	s.busy = false
	var f: Dictionary = s.stock.floor[0]
	s.open_display("floor")
	await wait(0.4)
	s.purchase(f, int(f.price))
	await wait(1.0)
	await advance_dialogue(1, 0.6)
	await wait(0.6)
	await shot("backroom_invite")
	await _skip_vn()
	await wait(0.5)
	s.busy = false
	s.open_display("shop")
	await wait(0.4)
	await shot("shop_backroom_unlocked")
	s.open_display("back")
	await wait(1.2)
	await shot("back_room_intro")
	await _skip_vn()
	await wait(0.6)
	await shot("back_room")
	s.busy = false
	s._talk_june()
	await wait(0.8)
	await shot("talk_june_menu")
	await press_button("Any set pieces")
	await wait(1.0)
	await shot("june_sets_talk")
	await _skip_vn()
	await wait(0.5)
	# following up the Larkspur hint
	s.busy = false
	s._talk_june()
	await wait(0.8)
	await shot("talk_june_menu_larkspur")
	await press_button("About the Larkspur set...")
	await wait(1.0)
	await advance_dialogue(2, 0.6)
	await wait(0.6)
	await shot("june_larkspur_lead")
	await _skip_vn()
	await wait(0.8)
	await shot("larkspur_lead_noted")
