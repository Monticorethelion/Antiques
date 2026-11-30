extends "res://tests/shots/p4_repair.gd"
## Tracker #14 / #8: on a touch screen the held shard floats above the finger, and the
## filler gauge is shown big above the gouge so the finger doesn't hide it.

func run():
	GameState.load_preset("midgame")
	GameState.set_flag("ws_intro_done")
	GameState.set_flag("ws_touch_force")
	GameState.flags["ws_bench_slots"] = 4
	GameState.minute = 9 * 60
	await goto("workshop")
	ws = scene()
	var g = await open_repair(find_uid("hollis_bluebird_teacup"))
	check(float(g.touch_lift) > 0.0, "touch lift is on")
	var pc: Dictionary = g.pieces[0]
	var finger: Vector2 = pc.target + Vector2(0, g.touch_lift)
	await mouse_down(pc.pos)
	var last: Vector2 = pc.pos
	for k in range(1, 19):
		var p: Vector2 = (pc.pos as Vector2).lerp(finger, float(k) / 18.0)
		await mouse_move(p, p - last)
		last = p
	await wait(0.4)
	await shot("shard_above_finger")
	check((pc.want as Vector2).y < finger.y - 60.0, "the shard sits above the finger")
	await mouse_up(finger)
	await wait(0.5)
	await shot("shard_dropped")
	return failures
