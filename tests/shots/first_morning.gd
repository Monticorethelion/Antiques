extends "res://tools/shot_script_base.gd"
## The town map on a new game's first morning (what to do first), and after the first trip.

func run() -> void:
	GameState.new_game()
	for f in ["beat_ch1_intro", "intro_done", "met_dot", "met_benny", "met_vivian"]:
		GameState.set_flag(f)
	GameState.give_starter_stock()
	await goto("hub", {"skip_flow": true})
	await wait(0.8)
	await shot("first_morning")
	GameState.begin_trip("thrift")
	scene()._refresh_all()
	await wait(0.4)
	await shot("after_first_trip")
