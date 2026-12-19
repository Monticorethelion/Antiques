extends "res://tools/shot_script_base.gd"

const AData := preload("res://scenes/venues/auction/auction_data.gd")
## P5: storage auction — intro with Gus, run sheet, flashlight peek, live bidding (tells, banter, going
## once/twice), winning, uncovering the pile (sheet pull, tape slit, reveals, treasure), item card, loading
## the truck, a unit lost to a rival, and the end-of-day haul summary.

func _bid_view():
	var s = scene()
	return s.current_view if s and "current_view" in s else null

## Wait until the auction's current view is the bidding screen.
func _wait_bid():
	for i in 200:
		var v = _bid_view()
		if v and is_instance_valid(v) and "leader" in v:
			return v
		await wait(0.1)
	return null

func run() -> void:
	GameState.load_preset("midgame")
	GameState.money = 2600
	GameState.perks.append("auction_nerve")
	GameState.flags.erase("p5_met_gus")
	GameState.force_open("auction")   # the midgame preset is a Thursday: no auction on the schedule
	await goto("venue_auction")
	await wait(1.4)
	await shot("intro_gus")
	await advance_dialogue(1, 0.9)
	await wait(0.8)
	await shot("intro_rules")
	await advance_dialogue(1, 0.9)
	await wait(0.9)
	await shot("intro_vivian")
	await advance_dialogue(1, 0.9)
	await wait(0.6)
	# rw22: the intro grew a line or two since p5 (Gus's rules, Vivian's aside): tap on to the choice
	for i in 8:
		if find_button("Any tips"):
			break
		await advance_dialogue(1, 0.9)
		await wait(0.4)
	await shot("intro_choice")
	await _until("Any tips")
	await press_button("Any tips")
	await wait(1.2)
	for i in 12:
		if not VN.active:
			break
		await advance_dialogue(1, 0.9)
		await wait(0.3)
	await wait(1.2)
	# unit 1: a big two-layer 10 x 10 with a treasure buried in a back-row container (so the shot run shows
	# the layered dig, "Dig deeper" and the slow-motion reveal every time)
	var s = scene()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var lab: String = s.units[0].label
	var u: Dictionary = AData.make_unit(rng, lab, "10x10", "parlour")
	var rare := ""
	for id in ItemDB.all_ids():
		var d: Dictionary = ItemDB.get_def(id)
		if int(d.rarity) >= 4 and str(d.size) == "s" and rare == "":
			rare = id
	for o in u.objects:
		if int(o.wave) == 1 and str(o.kind) in ["box", "tub"] and not (o.items as Array).is_empty():
			var k := int(o.items[0])
			var t: Dictionary = ItemDB.make_instance(rare, "auction", rng, 0.3)
			t["uid"] = u.items[k].uid
			t["condition"] = 82
			t["dirt"] = 40
			u.items[k] = t
			o["glint"] = true
			break
	var tv := 0
	for it in u.items:
		tv += ItemDB.market_value(it)
	u["true_value"] = tv
	s.units[0] = u
	s._show_sheet()
	await wait(0.6)
	await shot("run_sheet")
	# --- unit 1: peek (a normal left-to-right sweep: it does NOT catch everything)
	s.peek_current()
	await wait(0.6)
	await shot("peek_door_rising")
	await wait(0.75)
	var pv = s.current_view
	var objs: Array = pv._objs.duplicate()
	objs.sort_custom(func(a, b): return a.art_center_global().x < b.art_center_global().x)
	var nk := 0
	for p in objs:
		pv.aim(p.art_center_global())
		await wait(0.4)
		nk += 1
		if nk == 4:
			await shot("peek_flashlight")
		if nk == 7:
			await shot("peek_note_flies")
		if not pv.running:
			break
	# hold the light on something at the back
	for p in objs:
		if int(p.o.row) == 0 and not pv.spotted.has(int(p.o.ci)) and pv.running:
			pv.aim(p.art_center_global())
			await wait(0.32)
			await shot("peek_hold_focus")
			break
	var g0 := 0
	while pv.running and g0 < 60:
		g0 += 1
		await wait(0.1)
	await wait(0.2)
	await shot("peek_times_up")
	print("P5 peek: spotted %d of %d" % [pv.spotted.size(), pv.total])
	# --- bidding
	var bv = await _wait_bid()
	# make sure the strongest rival has the appetite for a real two-way war (so the war beat is always shown)
	var top_id := ""
	for id in bv.R:
		if top_id == "" or int(bv.R[id].max) > int(bv.R[top_id].max):
			top_id = id
	if top_id != "":
		bv.R[top_id].max = AData.nice(float(bv.R[top_id].max) * 1.3 + 60.0)
	await wait(0.9)
	await shot("bid_opening")
	await wait(2.0)
	await shot("bid_rivals_bidding")
	# bid like a person (a beat of hesitation before each raise) until we win; shots of a rival's tell,
	# a two-way war with the clock reset, going once / twice
	var mine := 0
	var tell_shots := 0
	var once_shot := 0
	var war_shot := false
	var guard := 0
	while bv and is_instance_valid(bv) and not bv.done and guard < 900:
		guard += 1
		if tell_shots < 2 and mine >= 1 and bv.tell_showing() != "":
			await wait(0.45)
			if bv.tell_showing() != "":
				await shot("bid_battle_tells" if tell_shots == 0 else "bid_war_tells")
				tell_shots += 1
		if not war_shot and mine >= 2 and bv._parties() <= 3 and bv._reset_a > 0.25 and bv.leader != "you":
			await shot("bid_war_clock_reset")
			war_shot = true
		if once_shot == 0 and bv.call_stage >= 1:
			await shot("bid_going_once")
			once_shot = 1
		if once_shot == 1 and bv.call_stage >= 2:
			await shot("bid_going_twice")
			once_shot = 2
		if bv.leader != "you" and not bv._you_out and bv.bid > 0 or (bv.bid == 0 and mine == 0 and bv.t > 1.2):
			# in a two-way war you let Gus get into his call before answering
			await wait(2.2 if bv._parties() <= 3 else 0.8)
			if not war_shot and bv._parties() <= 3 and bv.call_stage >= 1 and bv.tell_showing() != "":
				await shot("bid_war_going_once")
			var b = find_button("Bid $")
			if b and not b.disabled and not bv.done and bv.leader != "you":
				b.pressed.emit()
				mine += 1
				await frames(2)
				if mine == 1:
					await wait(0.15)
					await shot("bid_you_hold")
		await wait(0.1)
	print("P5 bid: you bid %d times, tell shots %d, war shot %s" % [mine, tell_shots, war_shot])
	await wait(0.4)
	await shot("bid_sold_to_you")
	await wait(3.0)
	# --- uncover: a wall of stuff, opened layer by layer
	var uv = scene().current_view
	await wait(0.5)
	await shot("uncover_pile")
	# tap something buried at the back: it's blocked
	var back = null
	for p in uv.objs:
		if p.visible and p.blocked and int(p.o.row) == 0:
			back = p
			break
	if back:
		await tap(back.global_position + back.size * 0.5 - Vector2(0, back.size.y * 0.15))
		await wait(0.3)
		await shot("uncover_blocked")
	# open the top / front things one by one
	var fr: Array = uv.free_objects()
	var box = null
	for p in fr:
		if p.kind == "box" and int(p.o.tier) > 0:
			box = p
			break
	if box == null and not fr.is_empty():
		box = fr[0]
	if box:
		await tap(box.global_position + box.size * 0.5)
		await wait(0.45)
		await shot("uncover_slit_box")
		await wait(0.5)
		await shot("uncover_first_find")
		await wait(1.6)
	fr = uv.free_objects()
	for p in fr.slice(0, 2):
		await tap(p.global_position + p.size * 0.5)
		await wait(0.9)
	await shot("uncover_digging_in")
	uv.open_all()
	await wait(2.2)
	await shot("uncover_ripping_through")
	var g := 0
	while uv._busy and g < 400:
		g += 1
		await wait(0.1)
	await wait(0.8)
	await shot("uncover_layer_cleared")
	await _until("Dig deeper")
	await press_button("Dig deeper")
	await wait(1.4)
	await shot("uncover_back_half")
	uv.open_all()
	var spot_shot := false
	g = 0
	while uv._busy and g < 600:
		g += 1
		if uv._slowmo and not spot_shot and uv._spot.has("shown") and float(uv._spot.shown) > 0.0:
			await wait(1.9)
			await shot("uncover_treasure_slowmo")
			spot_shot = true
		await wait(0.1)
	await wait(1.2)
	await shot("uncover_all_clear")
	# look closer at the best find in the tray
	var best = null
	var bi := 0
	for i in uv.found.size():
		var it: Dictionary = uv.found[i]
		if best == null or int(uv.gut.get(str(it.uid), 0)) > int(uv.gut.get(str(best.uid), 0)):
			best = it
			bi = i
	uv._inspect(best, uv._tray_grid.get_child(bi))
	await wait(0.8)
	await shot("uncover_item_card")
	await _until("Keep it")
	await press_button("Keep it")
	await wait(0.6)
	await _until("Load the truck")
	await press_button("Load the truck")
	await wait(0.8)
	await shot("load_truck")
	var lp = uv._load_panel
	# over capacity? first leave a couple of low-value things behind, then hitch the trailer if still over
	if lp.view.load_sum(lp.truck) > lp.cap():
		await shot("load_truck_over")
		var keys: Array = lp.truck.duplicate()
		keys.sort_custom(func(a, b): return int(uv.gut.get(a, 0)) < int(uv.gut.get(b, 0)))
		for k in keys.slice(0, 3):
			lp.toggle(k)
		await wait(0.3)
		if lp.view.load_sum(lp.truck) > lp.cap():
			await _until("Walt's trailer")
			await press_button("Walt's trailer")
			await wait(0.3)
	else:
		var keys2: Array = lp.truck.duplicate()
		keys2.sort_custom(func(a, b): return int(uv.gut.get(a, 0)) < int(uv.gut.get(b, 0)))
		for k in keys2.slice(0, 2):
			lp.toggle(k)
		await wait(0.3)
	await shot("load_truck_choices")
	await _until("Drive off")
	await press_button("Drive off")
	await wait(1.6)
	await shot("run_sheet_after_win")
	# --- unit 2: peek quickly, then drop out and watch a rival take it
	s = scene()
	s.peek_seconds = 2.0
	s.peek_current()
	bv = await _wait_bid()
	await wait(1.8)
	await _until("Drop out")
	await press_button("Drop out")
	await wait(0.6)
	var g2 := 0
	while bv and is_instance_valid(bv) and not bv.done and g2 < 900:
		g2 += 1
		await wait(0.1)
	await wait(0.3)
	await shot("bid_rival_wins")
	await wait(3.2)
	await shot("run_sheet_after_loss")
	# --- leave: Gus wraps up, summary card
	await _until("Call it a day")
	await press_button("Call it a day")
	await wait(0.7)
	await shot("confirm_leave")
	await _until("Head home")
	await press_button("Head home")
	await wait(1.2)
	await shot("gus_wrapup")
	await advance_dialogue(1, 0.9)
	await wait(1.2)
	for i in 6:
		if find_button("Back to town"):
			break
		await advance_dialogue(1, 0.9)
		await wait(0.6)
	await shot("summary")
	await _until("Back to town")
	await press_button("Back to town")
	await wait(1.2)
	await shot("back_at_hub")

## rw22: the VN lines before a button grew since p5: tap the dialogue on (if any is up) until the button shows.
func _until(label: String) -> void:
	for i in 14:
		if find_button(label) or not VN.active:
			return
		await advance_dialogue(1, 0.8)
		await wait(0.3)
