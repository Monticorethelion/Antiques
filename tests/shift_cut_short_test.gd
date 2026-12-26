extends "res://tests/lib/visits.gd"
## A shift the phone closes in the middle: the people who came in are booked against the day, like after closing early.
## Run: tools/test.sh tests/shift_cut_short_test.gd

const BL := preload("res://scenes/booth/booth_logic.gd")

func run() -> void:
	day(44, 720)
	GameState.foot_traffic = {}
	GameState.dot_minding["on"] = false
	await goto("booth")
	var b = scene()
	# too dear for anybody: they look round and leave
	for u in BL.booth_uids():
		GameState.get_item(u)["ask_price"] = 99999
	b.start_shift(["celeste", "theo", "birdie", "walt", "lou", "priya"])
	await until("four visitors", func(): return b.report.get("visitors", []).size() >= 4)
	var came: Array = b.report.visitors.duplicate()
	var now := GameState.minute
	# what closing early would have booked
	var live := GameState.foot_traffic
	GameState.foot_traffic = {}
	BL.record_shift(44, 720, now, came)
	var want := GameState.foot_traffic
	GameState.foot_traffic = live
	GameState.save_game(7)
	GameState.load_game(7)
	eq(GameState.minute, now, "the time that passed is kept")
	eq(BL.traffic_today().seen, came, "...and who came in")
	eq(int(BL.traffic_today().shifts), 1, "...as one shift")
	eq(BL.traffic_today().worked, want.worked, "...with its hours")
	check(is_equal_approx(BL.crowd_left(), clampf(float(want.left), 0.0, 1.0)), "...and the crowd's as thin as after closing early (%.2f, %.2f)" % [BL.crowd_left(), float(want.left)])
	# the same shift, played to its end: booked once
	b.close_early()
	await until("the shift's end", func(): return b.mode == "curate")
	eq(int(BL.traffic_today().shifts), 1, "closed: still one shift")
	eq((BL.traffic_today().worked as Array).size(), 1, "...one stretch of hours")
	eq(int(BL.traffic_today().worked[0][0]), 720, "...from when you opened")
	eq(BL.traffic_today().seen, b.report.visitors, "...and everyone who came")
	# a second one the same day comes on top
	b.start_shift(["dez"])
	await until("one visitor", func(): return b.report.get("visitors", []).size() >= 1)
	b.close_early()
	await until("the second shift's end", func(): return b.mode == "curate")
	eq(int(BL.traffic_today().shifts), 2, "two shifts")
	check((BL.traffic_today().seen as Array).has("dez") and (BL.traffic_today().seen as Array).has(came[0]), "everyone from both")
	Engine.time_scale = 1.0
