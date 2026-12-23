extends "res://tests/shots/p4_workshop.gd"
## Tracker #13 / #20: the first stitch job shows a how-to card; the needle waits for a ready tap.

func run():
	GameState.load_preset("midgame")
	GameState.set_flag("ws_intro_done")
	GameState.set_flag("ws_tut_force")
	await goto("workshop")
	await wait(1.0)
	var ws = scene()
	var inst: Dictionary = ItemDB.make_instance("needlework_sampler", "estate", RandomNumberGenerator.new())
	inst.condition = 40
	inst.dirt = 4
	GameState.add_item(inst)
	ws._refresh_tray()
	ws.select(str(inst.uid))
	await wait(0.6)
	await shot("bench_time_hint")
	ws.open_game("repair", "stitch")
	await wait(1.4)
	await shot("howto_stitch")
	check(find_button("Got it") != null, "how-to card shows the first time")
	await press_button("Got it")
	await wait(1.5)
	var g = ws.last_overlay
	check(g.ring_t < 0.0, "needle waits for the ready tap (ring_t %.2f)" % g.ring_t)
	await shot("stitch_waiting")
	check(GameState.flag("ws_tut_stitch"), "how-to is remembered")
	return failures
