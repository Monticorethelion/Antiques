extends "res://tests/story_saves_test.gd"
## The same for the scenes that mark themselves as seen before they play, at the hub and in the shops.

const FD := preload("res://scenes/hub/founders_day.gd")
const FS := preload("res://scenes/hub/festivals.gd")
const YE := preload("res://scenes/hub/year_end.gd")
const Standing := preload("res://scenes/hub/standing_scenes.gd")
const VH := preload("res://autoload/vivian_hunt.gd")
const SE := preload("res://scenes/hub/season_end.gd")
const RG := preload("res://autoload/regulars.gd")

func sections() -> void:
	await _hub_scenes()
	await _venues()
	await _ways_out()

func _hub_scenes() -> void:
	_day(18)
	await goto("hub", {"skip_flow": true})
	var hub = scene()
	await kept_whole("a morning's beat", func(): await SD.play({"id": "t", "script": "w10_marisol_letter"}),
		func(s): return bool(s.flags.get("beat_t", false)))
	GameState.flags.erase("seen_rent_first")
	GameState.pending_events = [{"type": "rent_paid", "amount": 200, "week": 1}]
	await kept_whole("the first rent", func(): await hub._present_events(),
		func(s): return (s.pending_events as Array).is_empty() and s.flags.has("seen_rent_first"))
	GameState.standing["tier"] = 1
	GameState.standing["seen"] = 0
	await kept_whole("the mall's new standing", func(): await Standing.present_if_due(),
		func(s): return int(s.standing.seen) >= 1)
	await kept_whole("the whole set's late ending", func(): await FD.play_late(),
		func(s): return s.flags.has("late_ending_seen"))
	await kept_whole("Dot's list for the year", func(): await YE.present("list"),
		func(s): return s.flags.has("ye_list"))
	await kept_whole("the year's end", func(): await YE.present("end"),
		func(s): return s.flags.keys().any(func(k): return str(k).begins_with("ye_end_")))
	await kept_whole("word of Founders' Day", func(): await FD.present_notice(),
		func(s): return s.flags.keys().any(func(k): return str(k).contains("notice_")))
	GameState.flags["sk_stage"] = 2
	GameState.flags["sk_kept"] = true
	await kept_whole("the sketchbook at the sale", func(): await VH.estate_find(),
		func(s): return s.flags.has("sk_seen_day"))
	_day(20, 540)
	eq(FS.today(), "porch", "porch sale day")
	await kept_whole("the porch sale", func(): await FS.go(),
		func(s): return int(s.stats.get("fs_went", 0)) > 0)

func _venues() -> void:
	GameState.load_preset("midgame")
	GameState.day = 23
	GameState.minute = 610
	GameState.HS().open_now()
	await kept_whole("the first time at the Society", func():
		await goto("venue_society", {"no_travel": true})
		while scene().busy:
			await wait(0.1),
		func(s): return bool(s.society.get("toured", false)))
	await goto("booth")
	var booth = scene()
	RG.set_stage("theo", 0)
	GameState.customers["theo"] = {"purchases": 9, "requests_done": 9, "regular": true}
	await kept_whole("a regular's story", func():
		await booth._regular_moment("theo")
		await VN.close(),
		func(s): return int(s.flags.get("rg_theo", 0)) >= 1)

## A screen left (and freed) in the middle of its scene never gets to the scene's end: the day can be saved again
## all the same, whichever way you left.
func _ways_out() -> void:
	await _left("to the title", "hub", func(h): await h._present_events(),
		func(): await goto("title"))
	await _left("back to rent day", "hub", func(h): await h._night("dot"),
		func():
			GameState.load_game(GameState.RENT_DAY_SLOT)
			await goto("hub", {"skip_flow": true}))
	await _left("starting over", "hub", func(h): await h._season_end(),
		func():
			SE.start_over()
			await goto("title", {"new_game": true}))
	await _left("into the next place", "booth", func(b): await b._regular_moment("theo"),
		func(): await goto("hub", {"skip_flow": true}))

func _left(how: String, where: String, play: Callable, leave: Callable) -> void:
	_day(7, 1080)
	GameState.money = 5000
	GameState.flags.erase("seen_rent_first")
	GameState.pending_events = [{"type": "rent_paid", "amount": 200, "week": 1}]
	GameState.customers["theo"] = {"purchases": 9, "requests_done": 9, "regular": true}
	GameState.save_game(GameState.RENT_DAY_SLOT)
	await goto(where, {"skip_flow": true})
	start(play.bind(scene()))
	check(await to_a_line() and GameState.hold_saves, how + ": a scene is playing")
	await leave.call()
	check(not GameState.hold_saves, how + ": the day can be saved again")
	await read_on()
	check(not GameState.hold_saves, how + ": and stays that way")
	GameState.money = 4321
	eq(int(leave_app().get("money", -1)), 4321 if Router.current_key != "title" else 5000, how + ": what comes after is saved")
	print("left %s: done" % how)
	for i in 3:
		await tap_on()
