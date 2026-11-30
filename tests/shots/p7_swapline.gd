extends "res://tools/shot_script_base.gd"
## P7: Swapline selling phone — empty Selling tab, the List-item grid, composing a listing (photo,
## price, fee), the posted listing, offers arriving as game time passes (inbox), a chat with a
## lowball and the counter sheet, the buyer's reply, accepting a serious offer -> sold, Benny's note.

const BL := preload("res://scenes/booth/booth_logic.gd")
const SW := preload("res://scenes/booth/swapline_market.gd")

func _give(id: String, cond := 86, dirt := 5) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = id.hash()
	var inst: Dictionary = ItemDB.make_instance(id, "estate", r)
	inst.condition = cond
	inst.dirt = dirt
	inst.authentic = true
	inst.paid = maxi(2, int(ItemDB.market_value(inst) * 0.45))
	GameState.add_item(inst)
	return inst

func _phone():
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == scene().SwaplinePhone:
			return n
	return null

func run() -> void:
	GameState.load_preset("midgame")
	GameState.listings.clear()
	await goto("booth")
	await wait(0.6)
	var b = scene()
	# a stocked booth first (Fill the shelves), then three fresh pieces that stay in the stockroom
	b.fill_shelves()
	var clock := _give("mantel_clock", 82, 6)
	var cam := _give("box_camera", 90, 2)
	var hat := _give("cloche_hat", 76, 12)
	b._refresh_all(true)
	BL.clear_notes()
	await wait(0.4)
	b.open_swapline()
	await wait(0.9)
	await shot("phone_empty_selling")
	var ph = _phone()
	check(ph != null, "phone opened")
	ph.show_page("list")
	await wait(0.5)
	await shot("list_item_grid")
	ph._open_compose(str(clock.uid))
	await wait(0.5)
	await shot("compose_listing")
	await press_button("Post listing")
	await wait(0.8)
	await shot("listing_posted")
	check(SW.active().size() == 1, "one active listing")
	# list two more straight through the market API, then let time pass
	SW.list_item(cam, SW.suggested(cam))
	SW.list_item(hat, BL.nice(SW.suggested(hat) * 1.3))
	for k in 40:
		GameState.advance_time(30)
		SW.catch_up()
		var n_open := 0
		for l in SW.active():
			for t in l.threads:
				if str(t.state) == "open":
					n_open += 1
		if k >= 10 and n_open >= 2:
			break
	ph.refresh()
	await wait(2.6)
	ph.show_page("selling")
	await wait(0.5)
	await shot("selling_with_offers")
	ph.show_page("inbox")
	await wait(0.5)
	await shot("inbox")
	# open a lowball (or any open offer) chat
	var low_l: Dictionary = {}
	var low_t: Dictionary = {}
	var ser_l: Dictionary = {}
	var ser_t: Dictionary = {}
	var ask_l: Dictionary = {}
	var ask_t: Dictionary = {}
	for l in SW.active():
		for t in l.threads:
			if str(t.state) == "open" and str(t.kind) == "lowball" and low_t.is_empty():
				low_l = l
				low_t = t
			elif str(t.state) == "open" and str(t.kind) == "serious" and ser_t.is_empty():
				ser_l = l
				ser_t = t
			elif str(t.state) == "new_ask" and ask_t.is_empty():
				ask_l = l
				ask_t = t
	check(not (low_t.is_empty() and ser_t.is_empty()), "some offers arrived")
	if not ask_t.is_empty():
		ph.cur_listing = ask_l
		ph.cur_thread = ask_t
		ph.show_page("chat")
		await wait(0.5)
		await shot("chat_still_available")
		await press_button("Yes, it's available")
		await wait(0.5)
	if low_t.is_empty():
		# nobody lowballed yet: seed one onto a listing that isn't the serious buyer's
		for l in SW.active():
			if is_same(l, ser_l):
				continue
			var it: Dictionary = GameState.get_item(str(l.uid))
			for sd in 60:
				var r := RandomNumberGenerator.new()
				r.seed = 1000 + sd
				SW._new_thread(l, it, GameState.abs_minute() - 40, r, 1.0)
				var nt: Dictionary = l.threads[-1]
				if str(nt.kind) == "lowball":
					low_l = l
					low_t = nt
					break
				l.threads.pop_back()
			if not low_t.is_empty():
				break
	if not low_t.is_empty():
		ph.cur_listing = low_l
		ph.cur_thread = low_t
		ph.show_page("chat")
		await wait(0.5)
		await shot("chat_lowball")
		ph._open_counter(low_l, low_t)
		await wait(0.5)
		await shot("counter_sheet")
		await press_button("Send counter")
		await wait(0.5)
		for k in 4:
			GameState.advance_time(30)
			SW.catch_up()
		ph.refresh()
		ph.show_page("chat")
		await wait(0.5)
		await shot("chat_buyer_replied")
	if not ser_t.is_empty() and str(ser_l.get("sold", false)) != "true":
		ph.cur_listing = ser_l
		ph.cur_thread = ser_t
		ph.show_page("chat")
		await wait(0.5)
		await shot("chat_serious_offer")
		var m0 := GameState.money
		ph._accept(ser_l, ser_t)
		await wait(0.9)
		await shot("offer_accepted_sold")
		check(GameState.money > m0, "money went up after accepting")
		ph.show_page("selling")
		await wait(0.5)
		await shot("selling_after_sale")
	ph.close()
	await wait(0.6)
	await shot("booth_after_phone")
	print("p7_swapline done, failures: ", failures)
