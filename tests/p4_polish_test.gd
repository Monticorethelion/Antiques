extends "res://tools/test_base.gd"
## P4 regression: the polish minigame always finishes when you rub each patch in steady circles,
## even with patches close together (round-3 soft-lock), and "Set it to cure" unlocks.

func run() -> void:
	GameState.load_preset("midgame")
	GameState.set_flag("ws_intro_done")
	GameState.minute = 9 * 60
	var Rep := load("res://scenes/workshop/ws_repair.gd")
	var inst: Dictionary = {}
	for it in GameState.inventory:
		if it.id == "copper_jelly_mould":
			inst = it
	check(not inst.is_empty(), "midgame has the copper mould")
	var g = Rep.new()
	g.setup(inst)
	tree.root.add_child(g)
	await frames(3)
	eq(g.method, "polish", "copper mould is a polish job")
	for s in g.spots:
		var a := 0.0
		g._press(s.c + Vector2(s.r * 0.6, 0))
		var guard := 0
		while not s.done and guard < 400:
			guard += 1
			await tree.create_timer(0.02).timeout
			a += 0.16   # ~8 rad/s at 50 Hz: in the steady band
			g._drag(s.c + Vector2.from_angle(a) * s.r * 0.6, Vector2.ZERO)
		g._release(s.c)
		check(s.done, "patch at %s finished after %d strokes" % [str(s.c), guard])
	check(g.complete, "polish complete")
	check(not g.btn_primary.disabled, "Set it to cure enabled")
	g.queue_free()
	await frames(2)
