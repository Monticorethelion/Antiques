extends "res://tests/shots/p4_workshop.gd"
## Quick and better fixes: Dot's introduction, the choice card, the shop's second page, and the five newer jobs
## (iron, wax, rub, tissue, epoxy) with their how-to card, the guiding hand, a do-over and the finishing pass.
## W=1600 shoots at a phone's width; PART=intro|cloth|wood|paper|china takes one slice.

const Fix := preload("res://scenes/workshop/ws_fix.gd")
var ws

func until(cond: Callable, timeout := 6.0) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await tree.process_frame
		t += tree.root.get_process_delta_time()

func open_fix(id: String, cond: int, method: String):
	var it := give(id, cond, 6, "estate")
	ws._refresh_tray()
	ws.select(str(it.uid))
	await wait(0.4)
	ws.open_game("repair", method)
	await wait(1.0)
	return ws.last_overlay

func carry(from: Vector2, to: Vector2, mid := "") -> void:
	await mouse_down(from)
	var last := from
	for k in range(1, 15):
		var p := from.lerp(to, k / 14.0)
		await mouse_move(p, p - last)
		last = p
	await wait(0.3)
	if mid != "":
		await shot(mid)
	await mouse_up(to)
	await wait(0.5)

func finish_up(g, name: String) -> void:
	await wait(0.6)
	g._primary()
	await wait(3.2)
	await shot(name)
	for b in ["Put it on the bench", "Done"]:
		if find_button(b) != null:
			await press_button(b)
			break
	await wait(0.8)
	GameState.workshop_jobs.clear()
	ws._after_jobs_changed()

func run() -> void:
	var part := OS.get_environment("PART")
	if OS.get_environment("W") != "":
		tree.root.size = Vector2i(int(OS.get_environment("W")), 720)
	GameState.load_preset("midgame")
	GameState.set_flag("ws_intro_done")
	GameState.flags["ws_tools"] = {"loupe": 0, "clean": 0, "repair": 0}
	GameState.flags.erase("ws_fixes")
	GameState.minute = 9 * 60
	await goto("workshop")
	ws = scene()
	WS.tools()
	await wait(0.6)
	if part in ["", "intro"]:
		await _intro()
	if part in ["", "cloth"]:
		await _cloth()
	if part in ["", "wood"]:
		await _wood()
	if part in ["", "paper"]:
		await _paper()
	if part in ["", "china"]:
		await _china()

func _intro() -> void:
	var bear := give("teddy_bear", 42, 6, "estate")
	ws._refresh_tray()
	ws.select(str(bear.uid))
	await wait(0.6)
	await shot("bench")
	GameState.set_flag("ws_tut_force")
	await press_button("Repair")
	await wait(1.6)
	await shot("dot_intro")
	for i in 14:
		if find_button("Not now") != null:
			break
		await tap(Vector2(700, 620))
		await wait(0.7)
	await wait(0.8)
	await shot("choice_locked")
	await press_button("Get the tools")
	await wait(0.6)
	await shot("choice_bought")
	await press_button("Not now")
	await wait(0.6)
	var hv := give("bronze_heron", 36, 5, "auction")
	ws._refresh_tray()
	ws.select(str(hv.uid))
	await wait(0.4)
	await press_button("Repair")
	await wait(0.9)
	await shot("choice_restorer")
	await press_button("Wipe it over")
	await wait(1.4)
	await shot("howto_rub")
	await press_button("Got it")
	await wait(2.2)
	await shot("hand_rub")
	ws.last_overlay.cancel()
	await wait(0.8)
	await press_button("Tools")
	await wait(0.8)
	await shot("shop_tools")
	await press_button("Better fixes")
	await wait(0.5)
	await shot("shop_fixes")

func _cloth() -> void:
	var g = await open_fix("teddy_bear", 42, "iron")
	await wait(1.6)
	await shot("iron_start")
	await carry(g.job.at, g.job.home + Vector2(6, 4), "iron_carry")
	await mouse_down(g.job.home)
	await until(func(): return g.job.heat >= 0.6)
	await shot("iron_press")
	await until(func(): return g.job.heat >= 0.92)
	await mouse_up(g.job.home)
	await wait(0.6)
	await shot("iron_done")
	await finish_up(g, "iron_result")
	g = await open_fix("copper_jelly_mould", 42, "rub")
	var b := Rect2(g.uv_to_screen(g.item_bounds.position), g.item_bounds.size * g.ITEM_PX)
	var pts: Array = []
	var y := b.position.y + 30.0
	while y < b.end.y:
		var l2r := pts.size() % 4 == 0
		pts.append(Vector2(b.position.x + 20 if l2r else b.end.x - 20, y))
		pts.append(Vector2(b.end.x - 20 if l2r else b.position.x + 20, y))
		y += 70.0
	await path(pts.slice(0, 5), 14)
	await shot("rub_half")
	await path(pts.slice(4), 14)
	await wait(0.5)
	await shot("rub_done")
	await finish_up(g, "rub_result")

func _wood() -> void:
	var g = await open_fix("music_box", 42, "wax")
	await wait(1.6)
	await shot("wax_start")
	for k in 14:
		if g.complete:
			break
		for gg in g.gouges:
			if not gg.done:
				var d: Vector2 = Vector2.from_angle(gg.a) * gg.len * 0.5
				await path([gg.c - d, gg.c + d, gg.c - d], 8)
				if k == 1:
					await mouse_down(gg.c)
					await shot("wax_mid")
					await mouse_up(gg.c)
				break
	await wait(0.6)
	await shot("wax_done")
	await finish_up(g, "wax_result")

func _paper() -> void:
	WS.set_tool_level("repair", 3)
	var g = await open_fix("merriweather_vol1", 42, "tissue")
	await wait(1.6)
	await shot("tissue_start")
	for i in 4:
		var off := Vector2(2, 1) if i != 1 else Vector2(30, 22)
		await carry(g.job.at, g.job._mid(g.job.laid.size()) + off, "tissue_carry" if i == 1 else "")
		if i == 1:
			await shot("tissue_crooked")
			await press_button("Do that over")
			await wait(0.4)
			await shot("tissue_doover")
			await carry(g.job.at, g.job._mid(g.job.laid.size()) + Vector2(1, 2))
	await wait(0.3)
	await shot("tissue_paste")
	var tp: Array = []
	for p in g.tear:
		tp.append(p)
	await path(tp.slice(0, int(tp.size() / 2) + 1), 12)
	await shot("tissue_paste_mid")
	await path(tp.slice(int(tp.size() / 2)), 12)
	await wait(0.6)
	await mouse_down(Vector2(640, 420))
	await until(func(): return g.job.level >= 0.6)
	await shot("tissue_press")
	await until(func(): return g.job.level >= 0.93)
	await mouse_up(Vector2(640, 420))
	await wait(1.2)
	await _pass(g, "tissue")
	await finish_up(g, "tissue_result")

func _pass(g, n: String) -> void:
	await shot(n + "_pass_start")
	await mouse_down(g._pass_point())
	var last: Vector2 = g._pass_point()
	while g.pass_on:
		var p: Vector2 = g._pass_point()
		await mouse_move(p, p - last)
		last = p
		if g.pass_t > 1.7 and not g.has_meta("ps"):
			g.set_meta("ps", 1)
			await shot(n + "_pass_mid")
	await mouse_up(last)
	await wait(0.9)
	await shot(n + "_pass_done")

func _china() -> void:
	WS.set_tool_level("repair", 3)
	var g = await open_fix("hollis_bluebird_teacup", 42, "epoxy")
	await wait(1.6)
	await shot("epoxy_start")
	for i in g.pieces.size():
		g.trem_amp = 1.0
		await carry(g.pieces[i].pos, g.pieces[i].target + Vector2(2, 1))
	await wait(1.4)
	await shot("epoxy_wipe")
	for i in g.job.blobs.size():
		var bl: Dictionary = g.job.blobs[i]
		if i == g.job.blobs.size() - 1:
			await shot("epoxy_wipe_mid")
		await path([bl.p + Vector2(-20, 0), bl.p + Vector2(20, 0), bl.p + Vector2(-20, 0), bl.p + Vector2(20, 0)], 5)
	await wait(1.2)
	await shot("epoxy_paint")
	var sp: Array = []
	for i in 25:
		sp.append(g.Seams.at(g.job.seam, g.Seams.length(g.job.seam) * i / 24.0))
	await path(sp.slice(0, 13), 8)
	await shot("epoxy_paint_mid")
	await path(sp.slice(12), 8)
	await wait(1.2)
	await _pass(g, "epoxy")
	await finish_up(g, "epoxy_result")
