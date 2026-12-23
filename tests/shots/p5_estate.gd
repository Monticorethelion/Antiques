extends "res://tools/shot_script_base.gd"
## P5: pop-up estate sale — Marisol's intro about the family, the early-bird choice, each room, a shopper
## snatching something (eyed tag, then SOLD), grabbing an eyed piece first, the item card, asking Marisol
## for an item's story, the basket, haggling (counter, insult, final offer, deal), the summary, the hub.

func run() -> void:
	GameState.load_preset("midgame")
	GameState.money = 1800
	if not GameState.perks.has("early_bird"):
		GameState.perks.append("early_bird")
	GameState.flags.erase("p5_met_marisol_estate")
	GameState.flags.erase("p5_estate_done_day")
	GameState.force_open("estate")   # the midgame preset is a Thursday: no sale on the schedule
	await goto("venue_estate")
	await wait(1.4)
	await shot("intro_marisol")
	await advance_dialogue(1, 0.9)
	await wait(0.8)
	await shot("intro_family")
	# rw22: Marisol's intro grew a line or two since p5: tap on to the choice, then on into the house
	for i in 10:
		if find_button("Knock on the side door"):
			break
		await advance_dialogue(1, 0.9)
		await wait(0.4)
	await wait(0.8)
	await shot("intro_early_bird_choice")
	await _until("Knock on the side door")
	await press_button("Knock on the side door")
	await wait(1.2)
	for i in 10:
		if not VN.active:
			break
		await advance_dialogue(1, 0.9)
		await wait(0.4)
	await wait(1.4)
	var s = scene()
	s.snatch_enabled = false
	await shot("room_parlour")
	# item card + ask Marisol
	var rv = s.room_views[s.current_room]
	var free: Array = s._free_entries(s.current_room)
	var ask_e: Dictionary = free[0]
	for e in free:
		if str(e.inst.get("provenance", "")) != "":
			ask_e = e
			break
	await tap(rv.entry_center(ask_e))
	await wait(0.8)
	await shot("item_card")
	var said: Array = []
	var hear := func(_who: String, line: String): said.append(line)
	VN.line_shown.connect(hear)
	await press_button(s.story_button())
	await wait(1.2)
	VN.line_shown.disconnect(hear)
	var nm := ItemDB.display_name(ask_e.inst)
	check(said.any(func(l): return str(l).contains(nm)), "Marisol names the piece as it's written: %s (%s)" % [nm, said])
	await advance_dialogue(1, 0.9)
	await wait(0.6)
	await shot("ask_marisol_story")
	await advance_dialogue(1, 0.9)
	await wait(0.6)
	await shot("ask_marisol_family_detail")
	for i in 6:
		if find_button("Into basket"):
			break
		await advance_dialogue(1, 0.9)
	await wait(1.0)
	await shot("item_card_with_story")
	await _until("Into basket")
	await press_button("Into basket")
	await wait(0.8)
	# a shopper goes for something in this room: they walk over, "!" + ring on the tag, carry it out
	free = s._free_entries(s.current_room)
	if free.size() >= 2:
		var tgt: Dictionary = free[0]
		for e in free:
			if str(e.spot.on) == "table":
				tgt = e
				break
		s.snatch(tgt)
		await wait(0.5)
		await shot("shopper_heads_for_it")
		var g0 := 0
		while g0 < 60 and _reach(rv) < 0.5:
			g0 += 1
			await wait(0.1)
		await shot("shopper_reaching_ring")
		await wait(2.2)
		await shot("shopper_carries_it_off")
		await wait(1.5)
		# and another — this time we tap the tag mid-reach and beat them to it
		free = s._free_entries(s.current_room)
		if not free.is_empty():
			var t2: Dictionary = free[free.size() - 1]
			s.snatch(t2)
			var g1 := 0
			while g1 < 60 and _reach(rv) < 0.35:
				g1 += 1
				await wait(0.1)
			await tap(rv.tag_center(t2) + Vector2(0, 6))
			await wait(0.5)
			await shot("tapped_tag_first")
			await wait(1.4)
	# the crowd builds: meter near full, pulsing, the doorway filling up
	s.snatch_enabled = true
	s.snatch_speed = 0.0
	s._snatch_t = s._snatch_max * 0.08
	s.snatched.append({})
	s.snatched.append({})
	await wait(2.5)
	await shot("crowd_frenzy")
	s.snatched.resize(s.snatched.size() - 2)
	s.snatch_enabled = false
	s.snatch_speed = 1.0
	await wait(0.6)
	# other rooms
	for rid in s.rooms:
		if rid == s.current_room:
			continue
		s.go_room(rid)
		await wait(1.0)
		await shot("room_" + rid)
		var fe: Array = s._free_entries(rid)
		for i in mini(2, fe.size()):
			s._put_in_basket(fe[i])
		await wait(0.3)
	var has_fam := false
	for e in s.basket:
		if bool(e.attached):
			has_fam = true
	if not has_fam and not s.basket.is_empty():
		s.basket[s.basket.size() - 1].attached = true
	await wait(0.5)
	await shot("basket_full")
	# --- haggle
	await _until("Checkout")
	await press_button("Checkout")
	await wait(1.6)
	await shot("haggle_open")
	var hv = s.haggle
	# lowball by voice: insult
	await _until("Cheeky offer")
	await press_button("Cheeky offer")
	await wait(1.8)
	await shot("haggle_insulted")
	# a reasonable offer: counter, and her "leave the family piece" bundle counter
	hv.set_offer(int(hv.floor_total * 0.97))
	await _until("Offer")
	await press_button("Offer")
	await wait(2.0)
	await shot("haggle_counter_leave_it")
	await _until("Deal: leave it")
	await press_button("Deal: leave it")
	await wait(1.0)
	await shot("haggle_deal")
	await wait(2.4)
	await shot("after_checkout")
	# leave
	await _until("Back")
	await press_button("Back")
	await wait(0.7)
	await shot("confirm_leave")
	await _until("Head home")
	await press_button("Head home")
	await wait(1.2)
	await shot("marisol_goodbye")
	await advance_dialogue(1, 0.9)
	await wait(1.2)
	await shot("summary")
	await _until("Back to town")
	await press_button("Back to town")
	await wait(1.2)
	await shot("back_at_hub")
	# second scenario: strolling in late, a direct second-checkout path with a good offer
	GameState.flags.erase("p5_estate_done_day")
	await goto("venue_estate", {"no_travel": true})
	await wait(1.4)
	await advance_dialogue(3, 0.7)
	await wait(0.6)
	await _until("Stroll in")
	await press_button("Stroll in")
	await wait(1.0)
	await advance_dialogue(1, 0.8)
	await wait(1.2)
	await shot("stroll_in_sold_tags")
	s = scene()
	s.snatch_enabled = false
	var fe2: Array = s._free_entries()
	if not fe2.is_empty():
		s._put_in_basket(fe2[0])
		await _until("Checkout")
		await press_button("Checkout")
		await wait(1.4)
		hv = s.haggle
		hv.set_offer(int(hv.ask * 0.9))
		await _until("Offer")
		await press_button("Offer")
		await wait(1.0)
		await shot("haggle_quick_deal")
		await wait(3.0)


func _reach(rv) -> float:
	return rv.reach_progress()

## rw22: the VN lines before a button grew since p5: tap the dialogue on (if any is up) until the button shows.
func _until(label: String) -> void:
	for i in 14:
		if find_button(label) or not VN.active:
			return
		await advance_dialogue(1, 0.8)
		await wait(0.3)
