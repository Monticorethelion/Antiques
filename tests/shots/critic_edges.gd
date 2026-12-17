extends "res://tests/shots/integration_playthrough.gd"
## Critic probe: new game -> edge cases (empty booth/workshop, broke at thrift, late-day trip card,
## save/continue round trip, mid-venue end of day) -> idle until rent fails -> game over screen.

func run() -> void:
	PatinaSettings.text_speed = 1.0
	VN.line_shown.connect(_on_line)
	await title_and_intro()
	plog("inv=%d booth=%s" % [GameState.inventory.size(), str(GameState.booth)])
	# --- empty-ish booth / workshop / notebook on day 1
	await dock("booth")
	await pump(func(): return not VN.active, 15.0)
	await wait(0.8)
	await shot("c_booth_day1_untouched")
	await back_to_hub()
	await dock("workshop")
	await pump(func(): return not VN.active, 15.0)
	await wait(0.8)
	await shot("c_workshop_day1")
	await back_to_hub()
	# --- broke at the thrift
	GameState.money = 3
	if await drive("thrift"):
		await pump(func(): return not VN.active, 20.0)
		var s = scene()
		var ents: Array = s._free("shelves")
		ents.sort_custom(func(a, b): return int(a.price) > int(b.price))
		if not ents.is_empty():
			s.add_to_basket(ents[0])
			await wait(0.4)
			await shot("c_thrift_basket_broke")
			s.checkout()
			for i in 30:
				if _choice_open():
					break
				if VN.active:
					await tap(Vector2(640, 660))
				await wait(0.3)
			await wait(0.6)
			await shot("c_thrift_short_of_money")
			await pump(func(): return not VN.active and find_button("Back inside") == null, 20.0)
		await wait(0.5)
		await shot("c_thrift_after_broke")
		# --- the day ends while inside the venue
		GameState.minute = 1255
		GameState.advance_time(10)
		await wait(1.5)
		await shot("c_thrift_past_closing")
		plog("past closing at thrift: key=%s minute=%d" % [Router.current_key, GameState.minute])
		await pump(func(): return not VN.active, 10.0)
		await wait(1.0)
		await shot("c_thrift_past_closing_2")
		await pump(func(): return at("hub"), 15.0)
		check(not at("venue_thrift"), "Ike closes up and sends you home at 9 PM (at %s)" % Router.current_key)
		s = scene()
		if at("venue_thrift"):
			s._on_back()
			await wait(0.6)
			if at("venue_thrift"):
				s._on_back()
	await back_to_hub()
	await shot("c_hub_after_closing")
	GameState.money = 400
	await end_day("c_ledger_day1")
	# --- late in the day trip card
	GameState.minute = 1235
	GameState.advance_time(1)
	await wait(0.6)
	await tap(HV.pin_screen("antique") + Vector2(0, -30))
	await wait(0.8)
	await shot("c_trip_card_too_late")
	for m in tree.get_nodes_in_group("patina_modal"):
		if m.has_method("close"):
			m.close(null)
	await wait(0.5)
	# --- save / continue round trip
	GameState.minute = 600
	GameState.advance_time(0)
	GameState.money = 777
	GameState.save_game(0)
	var saved_day := GameState.day
	var saved_inv := GameState.inventory.size()
	GameState.money = 1
	await goto("title")
	await wait(2.0)
	await shot("c_title_with_save")
	await btn("Continue")
	await Router.scene_changed
	await wait_hub()
	await shot("c_continued_hub")
	check(GameState.money == 777, "continue restored money (%d)" % GameState.money)
	check(GameState.day == saved_day, "continue restored day")
	check(GameState.inventory.size() == saved_inv, "continue restored inventory")
	plog("continue: day %d money %d inv %d" % [GameState.day, GameState.money, GameState.inventory.size()])
	# --- idle until rent fails: spend down, do nothing
	GameState.money = 120
	var guard := 0
	while not GameState.flag("game_over") and guard < 16:
		guard += 1
		var d := GameState.day
		# the weekly market cards (rw4: Monday's paper, Gus's rumour) wait for a tap
		for lbl in ["Good to know", "Got it"]:
			if find_button(lbl):
				await btn(lbl)
				await wait(0.6)
		var rent_night := GameState.rent_due_today()
		await end_day("c_rent_ledger_d%d" % d if rent_night else "", "c_rent_night_d%d" % d if rent_night else "")
		if rent_night or GameState.rent_owed > 0:
			await shot("c_morning_after_d%d" % d)
		plog("idle: owed %d strikes %d" % [GameState.rent_owed, GameState.rent_strikes])
		# detect the end card
		for i in 20:
			if find_button("title") or find_button("Title") or find_button("Load"):
				break
			await pump(func(): return hub_ready(), 1.0)
		if GameState.flag("game_over"):
			break
		# rw6: in weeks 1-5 Dot lends the rent instead of closing the stall. Once her loan night is
		# shot, skip quietly to week 6 (rent paid along the way) and go broke again from there.
		if int(GameState.flags.get("dot_loans", 0)) >= 1 and GameState.day < 6 * 7:
			await pump(func(): return hub_ready(), 6.0)
			await shot("c_after_dot_loan_d%d" % d)
			GameState.money = 100000
			while GameState.day < 6 * 7:
				GameState.end_day()
			GameState.money = 0
			# week 6's rent night is missed off-screen too; the shot picks up as the grace runs out
			for k in 10:
				if GameState.flag("game_over") or (GameState.rent_owed > 0 and GameState.day >= GameState.rent_grace_until):
					break
				GameState.end_day()
			GameState.market["card_week"] = GameState.week()
			GameState.market["rumour_week"] = GameState.week()
			await goto("hub", {"skip_flow": true})
			await wait(1.0)
	await wait(2.0)
	await shot("c_game_over")
	await pump(func(): return find_button("Title") != null or find_button("title") != null, 30.0)
	await wait(1.0)
	await shot("c_game_over_card")
	plog("done: %d shots, failures %d" % [shot_count, failures])
