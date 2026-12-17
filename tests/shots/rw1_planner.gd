extends "res://tools/shot_script_base.gd"
## Rework step 1: busy and quiet hours, at 1280 and 1560 wide.
## Hub planner states: a weekday morning, a weekday lunch rush, straight after two back-to-back shifts
## (thin crowd, rose line under the hours worked), the same evening once the crowd has come back, the
## chart tapped, a Saturday, and a late-game (rep 90) weekday lunch.
## Booth: the "Thin crowd ... Open anyway?" question on a quiet afternoon after two shifts.

const BL := preload("res://scenes/booth/booth_logic.gd")

func _hub(day: int, minute: int, label: String) -> void:
	Toast.clear_all(true)
	GameState.day = day
	GameState.minute = minute
	await goto("hub", {"skip_flow": true})
	await wait(0.9)
	await shot(label)

func _states(w: int) -> void:
	tree.root.size = Vector2i(w, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.foot_traffic = {}
	# day 18 is a Thursday
	await _hub(18, 560, "rw1_%d_thursday_morning" % w)
	await _hub(18, 735, "rw1_%d_thursday_lunch" % w)
	# two shifts back to back, 11 to 3: the town's browsers are thin for a while
	BL.record_shift(18, 660, 780, [])
	BL.record_shift(18, 780, 900, [])
	await _hub(18, 905, "rw1_%d_thursday_after_two_shifts" % w)
	check(BL.crowd_left(18, 905) < 0.6, "straight after two shifts the crowd is thin")
	# tapping the chart explains it
	var pl = scene().planner
	await tap(pl.global_position + Vector2(116, 140))
	await wait(0.6)
	await shot("rw1_%d_chart_tapped" % w)
	check(pl.chart_btn.size.y >= 64.0 and pl.chart_btn.size.x >= 64.0, "chart tap target is touch-sized")
	# the booth asks before opening into a thin crowd
	Toast.clear_all(true)
	await goto("booth")
	await wait(1.0)
	Toast.clear_all(true)
	var b = scene()
	check(not b.open_question().is_empty(), "a thin crowd gets the open-anyway question")
	b.open_up()
	await wait(0.8)
	await shot("rw1_%d_booth_open_anyway" % w)
	check(await press_button("Not now"), "the question can be turned down")
	await wait(0.5)
	check(str(b.mode) == "curate", "turning it down leaves the booth shut")
	# by the after-work rush the crowd has mostly come back
	await _hub(18, 1010, "rw1_%d_thursday_evening_refilled" % w)
	GameState.foot_traffic = {}
	await _hub(20, 600, "rw1_%d_saturday" % w)
	# late game: a well-known booth (rep 90) on a weekday lunch
	GameState.load_preset("rich")
	GameState.foot_traffic = {}
	await _hub(18, 700, "rw1_%d_late_game_lunch" % w)

func run() -> void:
	await _states(1280)
	await _states(1560)
