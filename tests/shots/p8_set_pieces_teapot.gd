extends "res://tests/shots/p8_set_pieces.gd"
## P8 set piece 3: the Larkspur teapot on Swapline (day 44). Benny's goose alarm, the phone glowing on the
## map, the two listings, asking both sellers about the base, the offer, Benny's loan, the pickup and
## inspection at Doreen's, the payoff.

func run() -> void:
	PatinaSettings.text_speed = 1.0
	var HV = load("res://scenes/hub/hub_venues.gd")

	# ------------------------------------------------------------------ 3. Swapline: the teapot
	await hub_at(44, 80)
	GameState.set_flag("beat_w6_vivian_june", true)
	GameState.flags.erase("player_has_stand")
	GameState.minute = 480
	Router.goto("hub")
	await Router.scene_changed
	await wait_vn_start(6.0)
	await shot("teapot_goose_alarm")
	await vn_through()
	await wait(1.5)
	await shot("teapot_map_phone_event")
	var h = scene()
	h.busy = false
	# the phone on the map (rw22: called directly; the widget's tap target moved with the hub's later chips)
	h._on_pin("online")
	await wait(1.0)
	await shot("teapot_trip_card")
	await press_button("Drive there") if find_button("Drive there") else await press_button("Open Swapline")
	await wait_vn_start(6.0)
	await vn_through()
	await wait(1.2)
	var tp = find_script(tree.root, "res://scenes/hub/enc_teapot.gd")
	check(tp != null, "teapot encounter running")
	if tp:
		await shot("teapot_feed")
		tp.app.open_listing(tp.decoy)
		await wait(1.0)
		await shot("teapot_decoy_listing")
		tp.app.open_chat(tp.decoy)
		await wait(0.5)
		await tp.app.send("photo")
		await wait(1.2)
		await tp.app.send("damage")
		await wait(1.4)
		await shot("teapot_decoy_chat")
		tp.app.open_chat(tp.real)
		await wait(0.5)
		await tp.app.send("photo")
		await wait(1.4)
		await tp.app.send("damage")
		await wait(1.4)
		await shot("teapot_real_chat")
		await tp.app.send("offer", 110)
		await wait(1.6)
		await shot("teapot_real_offer")
		var ch: Dictionary = tp.app.chat_for(tp.real)
		if str(ch.status) != "agreed":
			await tp.app.send("full")
			await wait(1.4)
		tp._pickup(tp.real)
		await wait_vn_start(4.0)
		await shot("teapot_benny_loan")
		choices = ["Take the loan"]
		await vn_through(30)
		await wait(2.5)
		var pk = find_script(tree.root, "res://scenes/venues/online/swap_pickup.gd")
		for i in 16:
			if pk == null or pk._ins != null:
				break
			if find_button("Look it over"):
				await press_button("Look it over")
				await wait(1.2)
				break
			await tap(Vector2(640, 600))
			await wait(0.7)
		await shot("teapot_pickup_inspect")
		if pk and pk._ins:
			for sp in pk._ins.spots:
				pk._ins.check(sp)
				await wait(1.4)
			await shot("teapot_inspected")
			pk._ins.action.emit("pay")
			await wait(1.0)
		for i in 10:
			if VN.active or tp.outcome != "":
				break
			await tap(Vector2(640, 600))
			await wait(0.6)
		await wait_vn_start(6.0)
		await shot("teapot_payoff")
		await vn_through()
		await wait(1.5)
	check(GameState.flag("teapot_found") != null, "real teapot found")
	check(int(GameState.flags.get("benny_debt", 0)) > 0, "Benny's loan recorded")
	await shot("teapot_back_at_hub")
