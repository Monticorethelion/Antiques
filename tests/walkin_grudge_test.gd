extends "res://tests/lib/visits.gd"
## A passer-by who storms off is a stranger again next time: only people you know remember.
## Run: tools/test.sh tests/walkin_grudge_test.gd

const BL := preload("res://scenes/booth/booth_logic.gd")

func run() -> void:
	day(44, 660)
	await goto("booth")
	var b = scene()
	var u := str(BL.booth_uids()[0])
	for cid in ["walkin_a", "theo"]:
		GameState.relationships.erase(cid)
		b.forced_picks = {cid: u}
		b.start_shift([cid])
		var hv := func(): return b.get_children().filter(func(c): return c.get_script() == b.HaggleView)
		await until("the haggle", func(): return not hv.call().is_empty())
		var h = hv.call()[0]
		h.finished.emit({"outcome": "walked", "price": 0})
		h.queue_free()
		await until("the shift's end", func(): return b.mode == "curate")
		eq(int(b.report.walkouts), 1, cid + " stormed off")
	eq(GameState.rel("walkin_a"), 0, "a passer-by leaves no grudge")
	eq(GameState.rel("theo"), -1, "somebody you know does")
	# a save from when they did
	GameState.relationships["walkin_b"] = -5
	GameState.save_game(7)
	GameState.load_game(7)
	check(not GameState.relationships.has("walkin_b"), "an old grudge is gone from a loaded game")
	eq(GameState.rel("theo"), -1, "...people you know keep theirs")
	Engine.time_scale = 1.0
