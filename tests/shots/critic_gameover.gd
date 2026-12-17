extends "res://tests/shots/integration_playthrough.gd"
## Critic probe: owed rent past grace -> game over scene and end card; "Load last morning";
## midgame booth / requests / office decor glance.

func run() -> void:
	PatinaSettings.text_speed = 1.0
	VN.line_shown.connect(_on_line)
	GameState.load_preset("new")
	GameState.set_flag("intro_done")
	GameState.set_flag("met_dot"); GameState.set_flag("met_benny")
	# rw6: weeks 1-5 end in Dot's loan instead (RESCUE_WEEKS), so the game over is probed in week 7
	GameState.day = 44
	GameState.minute = 600
	GameState.money = 40
	GameState.rent_owed = 350
	GameState.rent_strikes = 1
	GameState.rent_grace_until = 45
	GameState.market["card_week"] = GameState.week()
	GameState.market["rumour_week"] = GameState.week()
	GameState.save_game(0)
	await goto("hub")
	await wait_hub()
	await shot("g_hub_owing")
	# day 44 -> 45, then day 45 ends at grace
	await end_day()
	plog("after d44: owed %d go=%s" % [GameState.rent_owed, str(GameState.flag("game_over"))])
	await btn("End day")
	await wait(0.7)
	if find_button("Skip to evening"):
		await btn("Skip to evening")
		await wait(0.8)
	await shot("g_ledger_grace_night")
	await btn("Lock up", 6.0)
	await wait(3.0)
	await shot("g_night_grace")
	var t := 0.0
	var shot_n := 0
	while t < 90.0 and find_button("Title screen") == null:
		if VN.active and shot_n < 3 and t > 2.0 * shot_n:
			shot_n += 1
			await shot("g_gameover_scene_%d" % shot_n)
		await pump(func(): return find_button("Title screen") != null, 2.0)
		t += 2.0
	await wait(1.5)
	await shot("g_end_card")
	plog("game over flag %s" % str(GameState.flag("game_over")))
	var reload := "Load last morning" if find_button("Load last morning") else "Load last save"
	check(find_button(reload) != null, "the game-over card offers a reload")
	if find_button(reload):
		await btn(reload)
		await wait(2.0)
		await wait_hub(20.0)
		await shot("g_after_load_last_morning")
		plog("after load: day %d owed %d go=%s" % [GameState.day, GameState.rent_owed, str(GameState.flag("game_over"))])
	# midgame glance
	GameState.load_preset("midgame")
	await goto("booth")
	await pump(func(): return not VN.active, 15.0)
	await wait(0.8)
	await shot("g_mid_booth")
	if await btn("Requests", 2.0):
		await wait(0.8)
		await shot("g_mid_requests")
	await goto("office")
	await pump(func(): return not VN.active, 15.0)
	if await btn("DECORATE", 1.0) or await btn("Decorate", 1.0):
		await wait(0.8)
		await shot("g_mid_decor")
	await goto("notebook")
	await wait(0.6)
	if await btn("Sets", 1.0):
		await wait(0.6)
	await shot("g_mid_notebook_sets")
	plog("done: %d shots, failures %d" % [shot_count, failures])
