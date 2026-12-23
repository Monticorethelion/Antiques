extends "res://tools/shot_script_base.gd"
## P6: Second Chances thrift — Ike's first-visit intro, today's deal, the shop floor with hotspots,
## the cluttered housewares gondola (shove clutter aside, keen-eye glints on sleepers AND repros), picking
## pieces up (no names: label, age, feel, wear, turn it over for the mark), a reproduction vs a genuine
## sleeper, a sticker hidden underneath, the post-purchase look-up (thrill + verdicts), the clothes rack
## (flicking through), the dig bin before/after digging, the basket, Ike's tip, checkout with the
## fill-a-bag deal, being short of cash, closing time.

func _skip_vn(max_taps := 12) -> void:
	for i in max_taps:
		if not VN.active:
			return
		await advance_dialogue(1, 0.45)

func run() -> void:
	GameState.load_preset("midgame")
	GameState.day = 17          # colour-tag day (17 % 4 == 1)
	GameState.flags.erase("p6_met_ike")
	GameState.flags.erase("p6_thrift")
	await goto("venue_thrift")
	await wait(1.3)
	await shot("ike_intro")
	await advance_dialogue(4, 0.7)
	await wait(0.6)
	await shot("ike_deal_line")
	await _skip_vn()
	await wait(0.6)
	await shot("shop_floor")
	var s = scene()
	# shelves: bay 1 of 3
	s.open_station("shelves")
	await wait(0.9)
	await shot("shelves")
	await tap(s.view.junk_point(0))
	await wait(0.5)
	await shot("shelves_poke_junk")
	# swipe to the next bay
	await drag(Vector2(900, 250), Vector2(380, 250), 12)
	await wait(0.7)
	await shot("shelves_bay2_swiped")
	await tap(Vector2(1234, 360))
	await wait(0.7)
	await shot("shelves_bay3_arrow")
	# the front of the shelf is cluttered: shove a piece aside to see what's behind it
	var fo: Dictionary = s.view.front_over_item()
	if not fo.is_empty():
		s.view.go_bay(fo.bay, true)
		await wait(0.4)
		var fr: Rect2 = s.view.bays[fo.bay].front_rect(fo.i)
		await shot("shelves_cluttered_front")
		await tap(fr.get_center())
		await wait(0.6)
		await shot("shelves_shoved_aside")
	# set up the gamble: one genuine sleeper and one convincing reproduction in the same bay
	var pair := _same_bay_pair(s)
	var sl: Dictionary = _force(s, pair[0], "tin_mouse", true)
	var fk: Dictionary = _force(s, pair[1], "hollis_bluebird_teapot", false)
	GameState.perks.append("keen_eye")
	s.open_station("floor")
	await wait(0.2)
	s.open_station("shelves")
	await wait(0.3)
	s.view.show_entry(sl.key)
	s.view.reset_front()
	await wait(0.6)
	await shot("shelves_keen_eye_cluttered")
	var by = s.view.bays[s.view.bay]
	for i in by.front.size():
		await tap(by.front_rect(i).get_center())
		await wait(0.35)
	await wait(0.5)
	await shot("shelves_keen_eye_glint")
	await wait(1.7)
	await shot("shelves_keen_eye_still")
	# the reproduction: looks the part, reads wrong underneath
	s._on_item_tapped(fk, s.view.nodes[fk.key])
	await wait(0.9)
	await shot("inspect_front_no_name")
	_modal()._flip()
	await wait(0.6)
	await shot("inspect_turned_over_mark")
	await press_button("Into basket")
	await wait(0.6)
	# the genuine sleeper: soft, sunk mark -> the in-store "...wait." hit
	s._on_item_tapped(sl, s.view.nodes[sl.key])
	await wait(0.9)
	await shot("inspect_sleeper_front")
	_modal()._flip()
	await wait(0.4)
	await shot("inspect_sleeper_heartbeat")
	await wait(1.6)
	await shot("inspect_sleeper_wait")
	await press_button("Into basket")
	await wait(0.6)
	# a piece whose sticker is underneath
	var hid: Dictionary = {}
	for e in s._free("shelves"):
		if e.hidden_tag:
			hid = e
			break
	if hid.is_empty():
		hid = s._free("shelves")[0]
		hid.hidden_tag = true
	s.view.show_entry(hid.key)
	s._on_item_tapped(hid, s.view.nodes[hid.key])
	await wait(0.9)
	await shot("inspect_hidden_sticker")
	await press_button("Put back")
	await wait(0.6)
	await shot("shelves_after_picks")
	# rack
	s.open_station("rack")
	await wait(0.9)
	await shot("rack")
	await drag(Vector2(900, 380), Vector2(500, 380), 14)
	await wait(1.2)
	await shot("rack_flicked")
	var r: Array = s._free("rack")
	if not r.is_empty():
		s.view.focus_entry(r[0].key)
		await wait(0.5)
		await shot("rack_real_piece")
		s._on_item_tapped(r[0], s.view.item_node(r[0].key))
		await wait(0.9)
		await shot("rack_item_card")
		await press_button("Into basket")
		await wait(0.5)
	# bin
	s.open_station("bin")
	await wait(1.0)
	await shot("dig_bin_full")
	# drag a few pieces out by hand, then clear over the first item
	for i in 4:
		var j = s.view.junk[s.view.junk.size() - 1]
		var c: Vector2 = j.position + j.size * 0.5
		await drag(c, Vector2(1240 if c.x > 640 else 40, c.y), 10)
		await wait(0.2)
	await wait(0.3)
	await shot("dig_bin_dragging")
	var b: Array = s._free("bin")
	for e in b.slice(0, 3):
		s.view.clear_over(e.key)
		await wait(0.4)
	await wait(0.8)
	await shot("dig_bin_uncovered")
	var open_e: Dictionary = {}
	for e in b:
		if s.view.is_open(e.key):
			open_e = e
			break
	if not open_e.is_empty():
		var n: Control = s.view.node_for(open_e.key)
		await tap(n.get_global_rect().get_center())
		await wait(1.6)
		await shot("bin_item_card")
		await press_button("Into basket")
		await wait(0.5)
	await shot("basket_tray")
	# Ike tip
	s.open_station("floor")
	await wait(0.6)
	s._talk_ike()
	await wait(0.9)
	await shot("talk_ike_menu")
	await press_button("Anything good come in?")
	await wait(0.6)
	await advance_dialogue(1, 0.8)
	await wait(0.4)
	await shot("ike_tip")
	await _skip_vn()
	await wait(0.5)
	# checkout
	s.checkout()
	await wait(1.0)
	await shot("checkout")
	await _skip_vn(6)
	await wait(0.5)
	await shot("lookup_thrill_push_in")
	await wait(1.3)
	await shot("lookup_thrill_value")
	await wait(2.2)
	await shot("lookup_verdicts")
	await press_button("Back inside")
	await wait(0.8)
	await shot("after_checkout")
	# fill-a-bag day + short on cash
	GameState.day = 20
	GameState.money = 6
	GameState.flags.erase("p6_thrift")
	await goto("venue_thrift", {"no_travel": true})
	await wait(0.8)
	await _skip_vn()
	await wait(0.4)
	s = scene()
	await shot("bag_day_floor")
	s.open_station("bin")
	await wait(0.6)
	# small pieces that come to more than the bag's flat price, or Ike has no reason to offer it
	var smalls: Array = s._free("bin").filter(func(e): return str(ItemDB.get_def(str(e.inst.id)).size) == "s")
	smalls.sort_custom(func(a, b): return int(a.price) > int(b.price))
	for e in smalls.slice(0, 5):
		s.add_to_basket(e)
	check(not (load("res://scenes/venues/thrift/thrift_data.gd").checkout_plan(s.basket, s.deal).bag as Array).is_empty(), "the bag saves money on this basket")
	await wait(0.6)
	await shot("bag_day_basket")
	s.checkout()
	await wait(1.0)
	await shot("bag_deal_offer")
	await press_button("Fill the bag")
	await wait(1.0)
	await shot("short_of_cash")
	await press_button("Put it all back")
	await wait(0.4)
	await _skip_vn()
	await wait(0.4)
	# closing time
	GameState.minute = 1255
	GameState.money = 500
	s.add_to_basket(s._free("bin")[0])
	GameState.advance_time(10)
	s._check_time()
	await wait(1.0)
	await shot("closing_time")
	await _skip_vn(8)
	await wait(1.0)
	await shot("closing_lookup")
	await press_button("Head home")
	await wait(3.0)
	await shot("back_to_hub")


func _modal() -> Node:
	var ms: Array = (Engine.get_main_loop() as SceneTree).get_nodes_in_group("patina_modal")
	return ms[-1]

## Two free shelf entries that share a bay (indices into s._free("shelves")).
func _same_bay_pair(s) -> Array:
	var fr: Array = s._free("shelves")
	for a in fr.size():
		for b in range(a + 1, fr.size()):
			if s.view.bay_of(fr[a].key) == s.view.bay_of(fr[b].key):
				return [a, b]
	return [0, 1]

## Make shelf entry #idx a specific piece, genuine sleeper or reproduction (for a deterministic shot run).
func _force(s, idx: int, id: String, genuine: bool) -> Dictionary:
	var e: Dictionary = s._free("shelves")[idx]
	var rng := RandomNumberGenerator.new()
	rng.seed = 99 + idx
	var inst := ItemDB.make_instance(id, "thrift", rng, 0.2)
	inst.authentic = genuine
	inst.condition = 74
	inst.dirt = 55
	e.inst = inst
	e.price = 8 if genuine else 12
	e.sleeper = genuine
	e.lure = true
	e.hidden_tag = false
	e.clues = load("res://scenes/venues/thrift/thrift_clues.gd").read(inst)
	if genuine:
		e.clues.mark.style = "soft"
	else:
		e.clues.mark.style = "misspelt"
		var C = load("res://scenes/venues/thrift/thrift_clues.gd")
		e.clues.mark.text = C.misspell(C.stamp_name(str(ItemDB.get_def(id).maker)), 3)
		e.clues.mark.note = "A stamp: a little bird, \"%s\"" % e.clues.mark.text
	return e
