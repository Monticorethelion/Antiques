extends "res://tools/shot_script_base.gd"
## P8: the hub / day loop. Midgame map at different times of day, trip cards (open, closed, Swapline),
## evening ledger, night transition with the rent receipt, and the next morning.

func _close_modals() -> void:
	for m in tree.get_nodes_in_group("patina_modal"):
		if m.has_method("close"):
			m.close(null)
	await wait(0.4)

func run() -> void:
	GameState.load_preset("midgame")
	GameState.minute = 560
	await goto("hub", {"skip_flow": true})
	await wait(0.8)
	await shot("hub_morning_thursday")
	# ending the day at 9:20 AM asks first
	press_button("End day")
	await wait(0.8)
	await shot("end_day_early_warning")
	press_button("Keep going")
	await wait(0.5)
	# trip card: thrift (open)
	await tap(Vector2(14, 100) + Vector2(300, 428) * 0.79 + Vector2(0, -30))
	await wait(0.7)
	await shot("trip_thrift")
	await _close_modals()
	# estate (closed on Thursday)
	await tap(Vector2(14, 100) + Vector2(330, 128) * 0.79 + Vector2(0, -30))
	await wait(0.7)
	await shot("trip_estate_closed")
	await _close_modals()
	# Swapline phone
	await tap(Vector2(84, 630))
	await wait(0.7)
	await shot("trip_swapline")
	await _close_modals()
	# Saturday afternoon: estate + auction open, golden light
	GameState.day = 20
	GameState.minute = 1050
	scene()._refresh_all()
	await wait(0.6)
	await shot("hub_saturday_golden_hour")
	await tap(Vector2(14, 100) + Vector2(1060, 480) * 0.79 + Vector2(0, -30))
	await wait(0.7)
	await shot("trip_auction_open")
	await _close_modals()
	# dusk
	GameState.minute = 1230
	scene()._refresh_all()
	await wait(0.4)
	await shot("hub_dusk")
	# evening summary on a rent night (day 21 = Sunday)
	GameState.day = 21
	GameState.minute = 1180
	GameState.ledger.append({"day": 21, "amount": 145, "reason": "Sold Tin Wind-up Robot"})
	GameState.ledger.append({"day": 21, "amount": 62, "reason": "Sold Bakelite Mantel Clock on Swapline"})
	GameState.ledger.append({"day": 21, "amount": -15, "reason": "Swapline listing fee"})
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for id in ["mantel_clock", "hollis_bluebird_teacup", "tin_robot"]:
		var inst: Dictionary = ItemDB.make_instance(id, "thrift", r)
		if not inst.is_empty():
			inst.paid = 12 + r.randi() % 40
			inst.source = "thrift"
			# bought for real: the ledger's "money out" and the finds line agree
			GameState.spend(int(inst.paid), "Second Chances: " + str(ItemDB.get_def(id).get("name", id)))
			GameState.add_item(inst)
	scene()._refresh_all()
	await wait(0.3)
	press_button("End day")
	await wait(1.0)
	await shot("evening_ledger_rent_night")
	press_button("Lock up")
	await wait(2.2)
	await shot("night_scene")
	await wait(1.4)
	await shot("night_rent_receipt")
	for i in 80:
		var fl = null
		for c in tree.root.get_children():
			if c is Flourish:
				fl = c
		if fl and fl._txt >= 0.99:
			break
		await wait(0.1)
	await wait(0.2)
	await shot("next_morning_title_card")
	# the morning's story beat (if any) fades in over the map: shoot it once it has fully arrived
	for i in 60:
		if VN.active:
			break
		await wait(0.1)
	await wait(1.6)
	await shot("next_morning_hub")
	check(GameState.day == 22, "rolled over to day 22 (got %d)" % GameState.day)
	check(GameState.rent_log.size() >= 3, "rent collected")
