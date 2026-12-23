extends "res://tests/shots/integration_playthrough.gd"
## Critic probe: midgame preset -> persistence of booth/workshop/notebook through save+load, then
## week-7 teapot beat morning, a booth with lots of stock, and the late-season hub.

const MT := preload("res://scenes/hub/market_trends.gd")

## The week's Gazette card and Thursday's word would wait on the hub for a tap that never comes.
func _gazette_read() -> void:
	MT.mark_card_seen()
	MT.mark_rumour_seen()

## The pieces on show, slot by slot (loading pads the list with empty slots).
func _on_show() -> Array:
	return GameState.booth.filter(func(u): return str(u) != "")

func run() -> void:
	PatinaSettings.text_speed = 1.0
	VN.line_shown.connect(_on_line)
	GameState.load_preset("midgame")
	_gazette_read()
	await goto("hub")
	await pump(func(): return hub_ready(), 30.0)
	await wait(0.8)
	await shot("l_mid_hub")
	await dock("booth")
	await pump(func(): return not VN.active, 15.0)
	await _fill_booth()
	await wait(0.8)
	await shot("l_mid_booth")
	var booth_before := _on_show()
	var inv_before := GameState.inventory.size()
	var jobs_before := GameState.workshop_jobs.size()
	var nb_before := GameState.notebook.size()
	GameState.save_game(0)
	GameState.new_game()
	var ok := GameState.load_game(0)
	check(ok, "load ok")
	check(not booth_before.is_empty() and _on_show() == booth_before, "booth persists (%d pieces on show)" % booth_before.size())
	check(GameState.inventory.size() == inv_before, "inventory persists (%d vs %d)" % [GameState.inventory.size(), inv_before])
	check(GameState.workshop_jobs.size() == jobs_before, "jobs persist")
	check(GameState.notebook.size() == nb_before, "notebook persists")
	plog("persist: booth ok=%s inv %d jobs %d nb %d" % [str(_on_show() == booth_before), GameState.inventory.size(), GameState.workshop_jobs.size(), GameState.notebook.size()])
	await back_to_hub()
	# late season: money piles?
	GameState.day = 43
	GameState.minute = 480
	GameState.set_flag("chapter", 2)
	_gazette_read()
	await end_day("l_ledger_d43", "")
	await pump(func(): return hub_ready(), 40.0, [])
	await wait(0.8)
	await shot("l_d44_hub")
	await dock("booth")
	await pump(func(): return not VN.active, 15.0)
	await wait(0.6)
	await shot("l_d44_booth")
	await _shift("l_d44_shift", false)
	await back_to_hub()
	await shot("l_d44_after")
	await goto("office")
	await pump(func(): return not VN.active, 15.0)
	await wait(0.6)
	if await btn("DECORATE", 2.0) or await btn("Decorate", 1.0):
		await wait(0.8)
		await shot("l_decorate")
	plog("done: %d shots, failures %d" % [shot_count, failures])
