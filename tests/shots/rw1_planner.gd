extends "res://tools/shot_script_base.gd"
## Rework step 1: the hub planner's foot-traffic chart (busy and quiet hours), at 1280 and 1560 wide.
## States: a weekday morning, a weekday lunch rush, a weekday evening after two shifts (thinner crowd),
## and a Saturday.

const BL := preload("res://scenes/booth/booth_logic.gd")

func _hub(day: int, minute: int, label: String) -> void:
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
	# two shifts already worked today: the town's browsers are thinning out
	BL.record_shift(18, 660, 780, [])
	BL.record_shift(18, 780, 900, [])
	await _hub(18, 1000, "rw1_%d_thursday_after_two_shifts" % w)
	# tapping the chart explains it
	var pl = scene().planner
	await tap(pl.global_position + Vector2(116, 130))
	await wait(0.6)
	await shot("rw1_%d_chart_tapped" % w)
	check(pl.chart_btn.size.y >= 64.0 and pl.chart_btn.size.x >= 64.0, "chart tap target is touch-sized")
	GameState.foot_traffic = {}
	await _hub(20, 600, "rw1_%d_saturday" % w)

func run() -> void:
	await _states(1280)
	await _states(1560)
