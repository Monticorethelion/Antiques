extends "res://tools/shot_script_base.gd"
## P8: specialisation that changes play. The trade manual's specialty cards (what each one changes, the
## tighter point economy, chapter-gated capstones), then each payoff where it fires: the Specialist's
## Read toast on acquisition, the trip card's "read on sight" stamp, a contact's morning call (buyer
## and picker), the clocks bench-time cut, READ/FAKE seals on the evening ledger, and the garment rail
## in the booth.

func _close_modals() -> void:
	for m in tree.get_nodes_in_group("patina_modal"):
		if m.has_method("close"):
			m.close(null)
	await wait(0.45)

func _tree_modal():
	for m in tree.get_nodes_in_group("patina_modal"):
		if m.has_method("_set_tab"):
			return m
	return null

func _modal_of(script_path: String):
	for m in tree.get_nodes_in_group("patina_modal"):
		if m.get_script() and str(m.get_script().resource_path) == script_path:
			return m
	return null

func _clear_toasts() -> void:
	Toast.clear_all(true)
	await wait(0.1)

var last := ""

func _choice_wait() -> void:
	for i in 80:
		if VN._choice.visible:
			await wait(0.7)
			return
		if not VN.active:
			return
		await tap(Vector2(640, 660))
		await wait(0.15)

func _until(needle: String) -> void:
	for i in 60:
		if needle in last:
			await wait(0.5)
			return
		await tap(Vector2(640, 660))
		await wait(0.15)

func run() -> void:
	# Dot's "pick a lane" beat (week 4) points the player at the specialties
	GameState.load_preset("midgame")
	GameState.day = 22
	VN.line_shown.connect(func(_s, t): last = str(t))
	await goto("hub", {"skip_flow": true})
	await wait(0.4)
	VN.play("w4_pick_a_lane")
	await _choice_wait()
	VN._choice._on_pick(1)
	await wait(1.2)
	await _choice_wait()
	await shot("dot_pick_a_lane")
	press_button("Anything that ticks.")
	await _until("heartbeat")
	await shot("dot_lane_clocks")
	await _until("Choosing is the whole job")
	await shot("dot_choosing_is_the_job")
	for i in 6:
		if not VN.active:
			break
		await tap(Vector2(640, 660))
		await wait(0.3)
	if VN.active:
		VN.close()
	await wait(0.5)
	GameState.load_preset("midgame")
	GameState.set_flag("office_intro_done")
	GameState.set_flag("ws_intro_done")
	await goto("office")
	await wait(0.6)
	press_button("Perks")
	await wait(0.9)
	var pt = _tree_modal()
	pt._set_tab("specialties")
	pt.sel = "spec_art"
	pt._refresh()
	await wait(0.5)
	await shot("manual_art_specialist")
	press_button("Learn")
	await wait(0.6)
	# a few weeks on: sales and reputation milestones have paid out more points
	GameState.stats["perk_bonus"] = 3
	pt.sel = "spec_books_paper"
	pt._refresh()
	await wait(0.4)
	await shot("manual_print_room_network")
	press_button("Learn")
	await wait(0.4)
	GameState.stats["perk_bonus"] = 5
	pt.sel = "spec_clothing"
	pt._refresh()
	await wait(0.4)
	await shot("manual_rag_trade")
	press_button("Learn")
	await wait(0.5)
	await shot("learned_rag_trade_toast")
	pt.sel = "spec_clocks_tech"
	pt._refresh()
	await wait(0.3)
	await shot("manual_clocks_bench")
	# capstones wait for their chapter
	pt._set_tab("skills")
	GameState.perks.append_array(["early_bird", "auction_nerve"])
	pt.sel = "dawn_patrol"
	pt._refresh()
	await wait(0.4)
	await shot("manual_capstone_chapter_gate")
	GameState.perks.erase("early_bird")
	GameState.perks.erase("auction_nerve")
	await _close_modals()
	GameState.perks.append("spec_clocks_tech")
	# --- the read fires on acquisition (a painting bought at June's, a fake print) -----------------
	await goto("hub", {"skip_flow": true})
	await wait(0.6)
	await _clear_toasts()
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var paint: Dictionary = ItemDB.make_instance("river_landscape", "antique", r)
	paint["authentic"] = true
	paint["paid"] = 240
	GameState.add_item(paint)
	await wait(0.8)
	await shot("read_toast_genuine_painting")
	await _clear_toasts()
	var fake: Dictionary = ItemDB.make_instance("oval_portrait", "online", r)
	fake["authentic"] = false
	fake["paid"] = 85
	GameState.add_item(fake)
	await wait(0.8)
	await shot("read_toast_fake_exposed")
	await _clear_toasts()
	# --- trip card: how much of June's stock you read on sight ------------------------------------
	await tap(Vector2(14, 100) + Vector2(930, 198) * 0.79 + Vector2(0, -30))
	await wait(0.8)
	await shot("trip_card_read_on_sight")
	await _close_modals()
	# --- a contact calls: Cordelia wants the painting ---------------------------------------------
	GameState.flags.erase("call")
	GameState.flags["network_first"] = true
	await goto("hub")
	await wait(2.4)
	await shot("call_cordelia_buyer")
	var cc = _modal_of("res://scenes/hub/contact_call.gd")
	if cc:
		cc._accept()
	await wait(0.8)
	await shot("call_sold_toast")
	await _close_modals()
	# --- the picker's lead, next morning ----------------------------------------------------------
	GameState.day += 1
	GameState.minute = 520
	var pr := RandomNumberGenerator.new()
	pr.seed = 3
	var pinst: Dictionary = ItemDB.roll_item("estate", pr, {"category": ["art", "books_paper"], "no_story": true, "min_rarity": 2, "min_value": 40})
	pinst["authentic"] = true
	pinst["dirt"] = 30
	GameState.flags["call"] = {"day": GameState.day, "kind": "picker", "branch": "g_art", "inst": pinst, "price": ItemDB._nice(ItemDB.market_value(pinst) * 0.68), "done": false}
	await goto("hub")
	await wait(2.4)
	await shot("call_picker_lead")
	cc = _modal_of("res://scenes/hub/contact_call.gd")
	if cc:
		cc._accept()
	await wait(0.9)
	await shot("picker_bought_and_read")
	await _close_modals()
	# --- clocks: a repair job on the bench is cut in half ------------------------------------------
	await _clear_toasts()
	var clock: Dictionary = ItemDB.make_instance("mantel_clock", "thrift", r)
	clock["authentic"] = true
	GameState.add_item(clock)
	await wait(0.3)
	await _clear_toasts()
	var now := GameState.abs_minute()
	GameState.workshop_jobs.append({"uid": clock.uid, "kind": "repair", "done_at_abs_minute": now + 360, "started_at": now, "minutes": 360, "name": "Mantel Clock"})
	await goto("workshop")
	await wait(1.4)
	await shot("workshop_clock_bench_halved")
	# --- evening: READ / FAKE seals on today's finds -----------------------------------------------
	GameState.minute = 1150
	var f2: Dictionary = ItemDB.make_instance("needlework_sampler", "online", r)
	f2["authentic"] = false
	f2["paid"] = 60
	GameState.add_item(f2)
	await goto("hub", {"skip_flow": true})
	await wait(0.2)
	await _clear_toasts()
	await wait(0.5)
	scene()._refresh_all()
	press_button("End day")
	await wait(0.9)
	await shot("evening_ledger_read_seals")
	await _close_modals()
	# --- the garment rail: one more spot in the booth ----------------------------------------------
	GameState.minute = 700
	await goto("booth")
	await wait(1.4)
	await shot("booth_stock_read_on_sight")
