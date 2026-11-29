extends "res://tests/shots/integration_playthrough.gd"
## Critic probe: a "naive" player for ~3 weeks. Each day: thrift (buys the 3 cheapest things, no
## oracle knowledge), fill the shelves, a full shift, end the day. Shots of each morning, story beats,
## shift reports and rent nights. Logs money per day.

func run() -> void:
	PatinaSettings.text_speed = 1.0
	VN.line_shown.connect(_on_line)
	await title_and_intro()
	var log := []
	for d in 15:
		if GameState.flag("game_over"):
			break
		var day0 := GameState.day
		await pump(func(): return hub_ready(), 40.0)
		await shot("w_morning_d%02d" % day0)
		if await drive("thrift"):
			await pump(func(): return not VN.active, 20.0)
			var s = scene()
			var ents: Array = []
			for st in ["shelves", "rack", "bin"]:
				ents.append_array(s._free(st))
			ents.sort_custom(func(a, b): return int(a.price) < int(b.price))
			var got := 0
			for e in ents:
				if got >= 3 or GameState.money - int(e.price) < GameState.next_rent() * 0.5:
					break
				s.add_to_basket(e)
				got += 1
			if got > 0:
				s.checkout()
				await pump(func(): return find_button("Back inside") != null, 20.0)
				await btn("Back inside")
			s._on_back()
			await wait(0.4)
			if at("venue_thrift"):
				s._on_back()
			await back_to_hub()
		await dock("booth")
		await pump(func(): return not VN.active, 10.0)
		await btn("Fill the shelves", 2.0)
		await wait(0.5)
		if d % 4 == 0:
			await shot("w_booth_d%02d" % day0)
		await _shift("w_shift_d%02d" % day0, false)
		if at("booth"):
			await btn("Fill the shelves", 2.0)
			await _shift("w_shift2_d%02d" % day0, false)
		await back_to_hub()
		var rent := GameState.rent_due_today()
		await end_day("w_ledger_d%02d" % day0 if rent else "", "w_night_d%02d" % day0 if rent else "")
		log.append("d%d $%d inv %d rep %d owed %d" % [day0, GameState.money, GameState.inventory.size(), GameState.reputation, GameState.rent_owed])
		plog(log[-1])
	await shot("w_final_hub")
	await goto("office")
	await pump(func(): return not VN.active, 15.0)
	await wait(0.8)
	await shot("w_office")
	await goto("notebook")
	await wait(0.8)
	await shot("w_notebook")
	for l in log:
		print("CRITIC ", l)
	plog("done: %d shots, failures %d" % [shot_count, failures])
