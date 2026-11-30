extends "res://tools/shot_script_base.gd"
## P3: Rosalind's Notebook — every tab with the midgame preset plus injected notebook data.

func _give(id: String, r: RandomNumberGenerator, cond := -1, fake := false) -> Dictionary:
	var inst: Dictionary = ItemDB.make_instance(id, "estate", r)
	inst.authentic = not fake
	if cond >= 0:
		inst.condition = cond
	inst.paid = maxi(1, int(ItemDB.guide_range(id).x * 0.45))
	GameState.add_item(inst)
	return inst

func _inject() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 2024
	# set progress: Larkspur 2/5, Hollis 3/4, Meadowlark complete, Whirligig 1/4
	for id in ["larkspur_sugar_bowl", "larkspur_creamer", "hollis_bluebird_teacup", "hollis_bluebird_saucer",
			"hollis_bluebird_teapot", "meadowlark_flour", "meadowlark_sugar", "meadowlark_coffee", "meadowlark_tea", "tin_robot"]:
		_give(id, r, 80)
	# observed prices
	var seen := {
		"larkspur_creamer": [400, 360, 240], "larkspur_sugar_bowl": [18, 260], "hollis_bluebird_teacup": [6, 12, 25, 30, 22, 18],
		"tin_robot": [95, 140, 165, 120], "mantel_clock": [60, 120, 175], "cast_iron_skillet": [12, 35, 48, 62],
		"crestline_oil_sign": [90, 310], "pocket_watch": [150, 240], "postcard_mill": [3, 20], "teddy_bear": [40, 85],
		"merriweather_vol3": [55], "rocking_chair": [120, 180, 260], "souvenir_mug": [1, 2, 3],
	}
	var wheres := ["thrift", "estate", "online", "antique", "auction"]
	var k := 0
	for id in seen:
		var day := 2 + (k % 3)
		for p in seen[id]:
			ItemDB.record_price(id, p, wheres[(k + day) % wheres.size()], day)
			day += 2 + (k + day) % 4
		k += 1
	for id in ["tin_robot", "hollis_bluebird_teacup", "larkspur_creamer", "cast_iron_skillet", "mantel_clock"]:
		ItemDB.research(id)
	GameState.notebook["teddy_bear"]["tells_known"] = 2
	GameState.notebook["crestline_oil_sign"]["tells_known"] = 1

func run() -> void:
	GameState.load_preset("midgame")
	_inject()
	await goto("notebook")
	await wait(0.8)
	await shot("prices_default")
	var nb = scene()
	nb.select_item("larkspur_creamer")
	await wait(0.6)
	await shot("prices_larkspur_creamer_researched")
	nb.scroll_right(330)
	await wait(0.4)
	await shot("prices_larkspur_creamer_ledger")
	nb.select_item("crestline_oil_sign")
	await wait(0.6)
	await shot("prices_unresearched_sign")
	nb.select_item("tin_robot")
	await wait(0.5)
	nb.scroll_right(400)
	await wait(0.3)
	await shot("prices_robot_scrolled_detail")
	await drag(Vector2(380, 560), Vector2(380, 200), 14)
	await wait(0.6)
	await shot("prices_list_dragged")
	# tabs
	# the page turn, frozen at exact phases (nb.turn_freeze) so the curl is captured reliably
	nb.turn_freeze = true
	await press_button("Sets")
	await _await_turn(nb)
	for ph in [[0.16, "page_turn_early_curl"], [0.42, "page_turn_midflip"], [0.62, "page_turn_past_half"], [0.84, "page_turn_late"]]:
		nb.preview_turn(ph[0])
		await frames(3)
		await shot(ph[1])
	nb.release_turn()
	nb.turn_freeze = false
	await wait(0.8)
	await shot("sets_larkspur")
	nb.scroll_right(520)
	await wait(0.4)
	await shot("sets_larkspur_scrolled_where_to_look")
	nb.select_set("meadowlark")
	await wait(0.6)
	await shot("sets_meadowlark_complete")
	nb.select_set("hollis_bluebird")
	await wait(0.6)
	await shot("sets_hollis_partial")
	await press_button("Folks")
	await wait(1.0)
	await shot("customers_placeholder")
	nb.select_customer("_ph3")
	await wait(0.6)
	await shot("customers_placeholder_camera_girl")
	await press_button("Notes")
	await wait(1.0)
	await shot("notes_spread1")
	await press_button("Next page")
	await wait(1.0)
	await shot("notes_spread2")
	await press_button("Next page")
	await wait(1.0)
	await shot("notes_spread3")
	nb.turn_freeze = true
	await press_button("Prices")
	await _await_turn(nb)
	nb.preview_turn(0.45)
	await frames(3)
	await shot("page_turn_backwards")
	nb.release_turn()
	nb.turn_freeze = false
	await wait(0.8)
	# customers with real data
	GameState.customers = {
		"mabel": {"purchases": 4, "regular": true, "request": {"text": "A Hollis Bluebird teapot, no chips", "reward": 160}},
		"theo": {"purchases": 2, "regular": false, "request": null},
		"priya": {"purchases": 3, "regular": true, "request": null},
	}
	await press_button("Folks")
	await wait(1.0)
	nb.select_customer("mabel")
	await wait(0.5)
	await shot("customers_with_data")
	nb.scroll_right(420)
	await wait(0.4)
	await shot("customers_mabel_receipt")
	nb.scroll_right(900)
	await wait(0.4)
	await shot("customers_mabel_notes")
	nb.select_customer("priya")
	await wait(0.6)
	await shot("customers_priya")
	nb.select_customer("theo")
	await wait(0.6)
	await shot("customers_theo")
	nb.scroll_right(330)
	await wait(0.4)
	await shot("customers_theo_bought")
	# empty notebook (new game)
	GameState.load_preset("new")
	await goto("notebook")
	await wait(0.8)
	await shot("prices_empty_newgame")
	await press_button("Sets")
	await wait(1.0)
	await shot("sets_newgame")
	await press_button("Back")
	await wait(1.0)
	await shot("back_to_hub")

func _await_turn(nb) -> void:
	for i in 80:
		if nb._snap_b != null and nb._turn_t >= 0.0:
			return
		await wait(0.05)
