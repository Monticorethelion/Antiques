extends "res://tools/shot_script_base.gd"
## Bug tracker #10 (put pieces back from the basket) and #12 (look-up lists every purchase).

func run():
	GameState.load_preset("midgame")
	GameState.money = 5000
	GameState.flags["p6_met_ike"] = true
	GameState.flags["p6_thrift"] = true
	await goto("venue_thrift")
	await wait(1.0)
	for i in 12:
		if not VN.active:
			break
		await advance_dialogue(1, 0.4)
	var s = scene()
	var ents: Array = s._free("shelves") + s._free("rack")
	for e in ents.slice(0, 11):
		s.add_to_basket(e)
	await wait(0.6)
	await shot("basket_full")
	var n0: int = s.basket.size()
	# tap the first thumbnail in the tray
	var thumb: Control = null
	for c in s._tray_thumbs.get_children():
		if c is Control and c.visible and c.mouse_filter == Control.MOUSE_FILTER_STOP:
			thumb = c
			break
	check(thumb != null, "basket thumbnail is tappable")
	await tap(thumb.get_global_rect().get_center())
	await wait(0.6)
	await shot("put_back_confirm")
	await press_button("Put back")
	await wait(0.6)
	check(s.basket.size() == n0 - 1, "piece went back (%d -> %d)" % [n0, s.basket.size()])
	await shot("basket_after_put_back")
	s.checkout()
	for i in 40:
		if find_button("Back inside") != null:
			break
		if VN.choice_active() if VN.has_method("choice_active") else false:
			pass
		if find_button("Fill the bag") != null:
			await press_button("Fill the bag")
		elif VN.active:
			await tap(Vector2(640, 660))
		await wait(0.35)
	await wait(4.0)
	await shot("lookup_all_rows")
	var lk = tree.get_nodes_in_group("patina_modal")
	return failures
