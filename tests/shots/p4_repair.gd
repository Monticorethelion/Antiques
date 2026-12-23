extends "res://tests/shots/p4_workshop.gd"
## P4 Workshop — the five repair jobs: glue (ceramic), fill & sand (wood), polish (metal),
## mend (paper), stitch / re-string (fabric & beads), with result cards and a full bench.

var ws

func open_repair(uid: String):
	ws._refresh_tray()
	ws.select(uid)
	await wait(0.4)
	ws.open_game("repair", WS.repair_kind(GameState.get_item(uid)))   # (past the choice card: repair_fixes.gd shoots that)
	await wait(0.9)
	return ws.last_overlay

func until(cond: Callable, timeout := 5.0) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await tree.process_frame
		t += tree.root.get_process_delta_time()

## Carry shard i to its gap (plus an offset) and let go.
func glue_place(g, i: int, off := Vector2.ZERO, wobble := 2.0, hold_shot := "") -> void:
	g.trem_amp = wobble
	var pc: Dictionary = g.pieces[i]
	var from: Vector2 = pc.pos
	var to: Vector2 = pc.target + off
	await mouse_down(from)
	var last := from
	for k in range(1, 19):
		var p := from.lerp(to, float(k) / 18.0)
		await mouse_move(p, p - last)
		last = p
	await wait(0.15)
	if hold_shot != "":
		await shot(hold_shot)
	await mouse_up(to)
	await wait(0.3)

func cure_and_result(name: String, mid := false) -> void:
	await wait(0.8)
	if find_button("Set it to cure") != null:
		await press_button("Set it to cure")
	elif find_button("Leave it to set") != null:
		await press_button("Leave it to set")   # a quick fix
	else:
		await press_button("Finish")   # sewing / restringing: no cure time (#30)
	if mid:
		await wait(1.05)
		await shot(name + "_wipe")
		await wait(1.6)
	else:
		await wait(2.7)
	await shot(name)
	if find_button("Put it on the bench") != null:
		await press_button("Put it on the bench")
	else:
		await press_button("Done")
	await wait(0.8)

func run() -> void:
	GameState.load_preset("midgame")
	GameState.set_flag("ws_intro_done")
	GameState.flags["ws_bench_slots"] = 4
	GameState.minute = 9 * 60
	await goto("workshop")
	ws = scene()
	# --- GLUE: Hollis teacup
	var g = await open_repair(find_uid("hollis_bluebird_teacup"))
	await wait(0.2)
	await shot("glue_start")
	await glue_place(g, 0, Vector2(2, 1), 2.0, "glue_carrying_shard")
	await shot("glue_one_seated")
	await glue_place(g, 1, Vector2(-26, 14), 2.0)
	await shot("glue_one_crooked")
	await glue_place(g, 2, Vector2(1, -2), 2.0)
	await wait(0.6)
	await shot("glue_done")
	await cure_and_result("glue_result", true)
	# --- FILL & SAND: music box
	g = await open_repair(find_uid("music_box"))
	await shot("fill_start")
	var g0: Dictionary = g.gouges[0]
	await mouse_down(g0.c)
	await until(func(): return g0.fill >= 0.7)
	await shot("fill_packing_filler")
	await until(func(): return g0.fill >= 1.04)
	await mouse_up(g0.c)
	var g1: Dictionary = g.gouges[1]
	await mouse_down(g1.c)
	await until(func(): return g1.fill >= 1.32)
	await mouse_up(g1.c)
	await wait(0.4)
	await shot("fill_overfilled_second")
	for k in 12:
		if g.complete:
			break
		for gg in g.gouges:
			var dir := Vector2.from_angle(gg.a) * 60.0
			await path([gg.c - dir, gg.c + dir, gg.c - dir, gg.c + dir], 6)
		if k == 1:
			await shot("fill_sanding")
	await wait(0.4)
	await shot("fill_done")
	await cure_and_result("fill_result")
	# --- POLISH: copper jelly mould
	g = await open_repair(find_uid("copper_jelly_mould"))
	await shot("polish_start")
	var n := 0
	for s in g.spots:
		# rub at a steady ~7 rad/s whatever the frame rate (the game judges angular speed)
		var a := 0.0
		var p0: Vector2 = s.c + Vector2.from_angle(a) * s.r * 0.6
		await mouse_down(p0)
		var last := p0
		while a < TAU * 8.0 and not s.done:
			a += 7.0 * clampf(g.get_process_delta_time(), 0.01, 0.25)
			var p: Vector2 = s.c + Vector2.from_angle(a) * s.r * 0.6
			await mouse_move(p, p - last)
			last = p
			if n == 0 and s.left < 0.55 and not g.has_meta("shot"):
				g.set_meta("shot", true)
				await shot("polish_rubbing")
		await mouse_up(last)
		n += 1
	await wait(0.5)
	await shot("polish_done")
	await cure_and_result("polish_result")
	# --- MEND: Merriweather vol. 1
	g = await open_repair(find_uid("merriweather_vol1"))
	await shot("mend_start")
	var tp: Array = []
	for i in g.tear.size():
		tp.append(g.tear[i] + Vector2(0, 4 if i % 2 == 0 else -5))
	var half := int(tp.size() / 2) + 1
	await path(tp.slice(0, half), 10)
	await wait(0.2)
	await shot("mend_taping")
	await path(tp.slice(half - 1), 10)
	await wait(0.5)
	await shot("mend_done")
	await cure_and_result("mend_result")
	GameState.workshop_jobs.clear()
	ws._after_jobs_changed()
	# --- STITCH: needlework sampler
	g = await open_repair(find_uid("needlework_sampler"))
	await wait(0.3)
	await shot("stitch_start")
	await tap(Vector2(640, 300))   # #20: the needle waits for a ready tap
	for i in g.stitch_pts.size():
		var target: Vector2 = g.stitch_pts[i]
		if i == 2:
			await until(func(): return g.ring_t >= 0.55)
		else:
			await until(func(): return g.ring_t >= 0.97)
		await tap(target)
		if i == 3:
			await shot("stitch_mid")
	await wait(0.5)
	await shot("stitch_done")
	await cure_and_result("stitch_result")
	# --- RE-STRING & KNOT: pearl necklace (its own interaction: thread in order, knot to tension)
	var neck := give("marguerite_necklace", 38, 20, "estate")
	g = await open_repair(neck.uid)
	await wait(0.3)
	await shot("restring_start")
	for i in g.stitch_pts.size():
		var bi := -1
		for j in g.beads_loose.size():
			if not g.beads_loose[j].placed:
				bi = j
				break
		var from: Vector2 = g.beads_loose[bi].p
		var to: Vector2 = g.stitch_pts[i] + Vector2(3, 8)
		await mouse_down(from)
		var last := from
		for k in range(1, 13):
			var p := from.lerp(to, float(k) / 12.0)
			await mouse_move(p, p - last)
			last = p
		if i == 1:
			await shot("restring_carrying_bead")
		await mouse_up(to)
		await wait(0.25)
		await mouse_down(to)
		var want := 0.68 if i != 3 else 0.3
		await until(func(): return g.tension >= want)
		if i == 2:
			await shot("restring_knot_tension")
		await mouse_up(to)
		await wait(0.3)
	await wait(0.4)
	await shot("restring_done")
	await cure_and_result("restring_result")
	# --- a botched glue job
	var vase := give("larkspur_vase", 54, 18, "estate")
	g = await open_repair(vase.uid)
	await wait(0.3)
	for i in 3:
		await glue_place(g, i, Vector2(30, -18) if i % 2 == 0 else Vector2(-31, 16), 2.0)
	await wait(0.4)
	await shot("glue_botched")
	await cure_and_result("botched_result")
	await wait(0.8)
	await shot("bench_after_repairs")
	# --- a valuable piece: send it to a professional restorer instead of risking it
	GameState.workshop_jobs.clear()
	ws._after_jobs_changed()
	var heron := give("bronze_heron", 36, 22, "auction")
	ws._refresh_tray()
	ws.select(str(heron.uid))
	await wait(0.4)
	await press_button("Repair")
	await wait(0.9)
	await shot("pro_restorer_option")
	await press_button("Send to a restorer")
	await wait(0.6)
	await shot("pro_restorer_dialog")
	await press_button("Send it (")
	await wait(2.8)
	await shot("pro_restorer_result")
	await press_button("Send it off")
	await wait(0.8)
	await shot("pro_restorer_on_bench")
