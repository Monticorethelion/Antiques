extends "res://tools/shot_script_base.gd"
## P4 Workshop — main screen, tray, tool shop, the full appraisal flow (loupe, blacklight,
## reference books, valuation card, Dot), a caught fake, bench timers and "work through it",
## and the end-of-day state. Other p4 shot scripts extend this one for its helpers.

const WS := preload("res://scenes/workshop/ws_common.gd")

## Where the bench view's own top left corner is on the screen (it stands centred on a wide phone).
var aim := Vector2.ZERO

func mouse_down(p: Vector2) -> void:
	p += aim
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = p
	ev.global_position = p
	Input.parse_input_event(ev)
	await tree.process_frame

func mouse_up(p: Vector2) -> void:
	p += aim
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = false
	ev.position = p
	ev.global_position = p
	Input.parse_input_event(ev)
	await tree.process_frame

func mouse_move(p: Vector2, rel: Vector2 = Vector2.ZERO) -> void:
	p += aim
	var mv := InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	mv.relative = rel
	mv.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(mv)
	await tree.process_frame

## Drag through a list of points, one motion event per frame, `sub` interpolated steps per leg.
func path(pts: Array, sub: int = 4, release := true) -> void:
	if pts.is_empty():
		push_warning("path(): no points")
		return
	await mouse_down(pts[0])
	var last: Vector2 = pts[0]
	for i in range(1, pts.size()):
		for k in range(1, sub + 1):
			var p: Vector2 = (pts[i - 1] as Vector2).lerp(pts[i], float(k) / sub)
			await mouse_move(p, p - last)
			last = p
	if release:
		await mouse_up(last)

func give(id: String, cond: int, dirt: int, src := "estate", fake := false) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	var inst: Dictionary = ItemDB.make_instance(id, src, r)
	inst.condition = cond
	inst.dirt = dirt
	inst.authentic = not fake
	inst.paid = int(ItemDB.get_def(id).base_value * 0.3)
	GameState.add_item(inst)
	return inst

func find_uid(id: String) -> String:
	for it in GameState.inventory:
		if it.id == id:
			return it.uid
	return ""

## Hold the loupe over each undiscovered (non-UV) hotspot of an appraisal overlay.
func sweep_spots(g, max_n := 9, shoot_first := "", shoot_fake := "") -> void:
	var n := 0
	var was_caught: bool = g.caught_fake
	for s in g.spots:
		if s.found or s.need_uv:
			continue
		var at: Vector2 = g.uv_to_screen(s.uv) + Vector2(0, 70)
		await path([g.lens_pos + Vector2(0, 70), at], 8)
		await wait(g.dwell + 0.5)
		n += 1
		if shoot_fake != "" and g.caught_fake and not was_caught:
			was_caught = true
			await wait(0.1)
			await shot(shoot_fake)
		if n == 1 and shoot_first != "":
			await shot(shoot_first)
		if n >= max_n:
			return

## Taps through what Dot has to say (however long) until the bench is free for the next job.
func finish_job(ws) -> void:
	for i in 40:
		await wait(0.4)
		if not ws.busy and not VN.active:
			break
		if VN.active:
			await advance_dialogue(1, 0.4)
	check(not ws.busy, "the bench is free again")

func run() -> void:
	GameState.load_preset("midgame")
	GameState.minute = 9 * 60 + 30
	# --- first visit: Dot's intro over the bench
	await goto("workshop")
	await wait(1.6)
	await shot("intro_dot")
	await advance_dialogue(2, 0.6)
	await wait(1.0)
	await shot("main_midgame")
	var ws = scene()
	# --- drawer filter
	await tap(Vector2(75, 662))
	await wait(0.4)
	await shot("tray_filter_grimy")
	for i in 3:
		await tap(Vector2(75, 662))
	await wait(0.3)
	# --- tool shop: buy a UV torch and a price guide
	await press_button("Tools & Upgrades")
	await wait(0.7)
	await shot("tools_shop")
	await press_button("$260")
	await wait(0.4)
	await press_button("$90")
	await wait(0.8)
	await shot("tools_shop_bought")
	await press_button("Done")
	await wait(0.5)
	# --- appraise the Hollis teapot
	ws.select(find_uid("hollis_bluebird_teapot"))
	await wait(0.6)
	await shot("teapot_selected")
	await press_button("Appraise")
	await wait(0.9)
	var g = ws.last_overlay
	await shot("appraise_start")
	await sweep_spots(g, 1, "")
	await shot("appraise_loupe_found_one")
	await sweep_spots(g)
	await wait(0.3)
	await shot("appraise_all_tells")
	# blacklight sweep
	g._set_mode("uv")
	await wait(0.3)
	var c: Vector2 = g.ITEM_C
	var pts: Array = []
	for row in 5:
		var y := c.y - 150 + row * 75 + 60
		pts.append(Vector2(c.x - 170, y) if row % 2 == 0 else Vector2(c.x + 170, y))
		pts.append(Vector2(c.x + 170, y) if row % 2 == 0 else Vector2(c.x - 170, y))
	await path(pts, 6, false)
	await wait(0.2)
	await mouse_move(c + Vector2(-20, 80))
	await wait(0.2)
	await shot("appraise_blacklight")
	await mouse_up(c + Vector2(-20, 80))
	g._set_mode("loupe")
	await wait(0.2)
	await tap(Vector2(148, 366))
	await wait(0.9)
	await shot("appraise_reference_books")
	await press_button("Close")
	await wait(0.5)
	await press_button("Write it up")
	await wait(2.6)
	await shot("valuation_card")
	await press_button("Note it down")
	await wait(1.4)
	await shot("dot_comment")
	await advance_dialogue(1, 0.8)
	await wait(0.6)
	await shot("after_appraisal_info")
	# --- a fake Larkspur teapot, with keen eyes and a good loupe
	GameState.perks.append("keen_eye")
	WS.set_tool_level("loupe", 3)
	WS.set_tool_level("books", 3)
	var fake := give("larkspur_teapot", 74, 22, "online", true)
	ws._refresh_tray()
	ws.select(fake.uid)
	await wait(0.5)
	await press_button("Appraise")
	await wait(0.8)
	g = ws.last_overlay
	await sweep_spots(g, 9, "", "appraise_fake_red_flag_stamp")
	await wait(0.5)
	await shot("appraise_fake_caught")
	await press_button("Write it up")
	await wait(2.6)
	await shot("valuation_reproduction")
	await press_button("Note it down")
	await finish_job(ws)
	# --- a fake that slips through: basic loupe, no keen eye, no price guide, and you stop
	# looking once you've seen the maker's mark. Nothing on the card says "copy".
	GameState.perks.erase("keen_eye")
	WS.set_tool_level("loupe", 0)
	WS.set_tool_level("books", 0)
	var sly := give("larkspur_vase", 82, 14, "online", true)
	ws._refresh_tray()
	ws.select(sly.uid)
	await wait(0.5)
	await press_button("Appraise")
	await wait(0.8)
	g = ws.last_overlay
	var only_good: Array = []
	for s2 in g.spots:
		if s2.kind == "tell" and not s2.need_uv:
			only_good.append(s2)
	if not only_good.is_empty():
		var s0: Dictionary = only_good[0]
		await path([g.lens_pos + Vector2(0, 70), g.uv_to_screen(s0.uv) + Vector2(0, 70)], 8)
		await wait(g.dwell + 0.5)
	await wait(0.3)
	await shot("appraise_fake_missed")
	await press_button("Write it up")
	await wait(2.6)
	await shot("valuation_fake_slipped_through")
	await press_button("Note it down")
	await finish_job(ws)
	WS.set_tool_level("loupe", 3)
	WS.set_tool_level("books", 3)
	# --- the bench: two jobs mid-way
	var box := GameState.get_item(find_uid("box_camera"))
	var trunk := GameState.get_item(find_uid("steamer_trunk"))
	box.dirt = 6   # it's been through the clean minigame already: this is the drying time
	var j1 := WS.add_job(box, "clean", 60)
	j1.started_at -= 35
	j1.done_at_abs_minute -= 35
	WS.add_job(trunk, "repair", 2880)
	ws._after_jobs_changed()
	ws.select(trunk.uid)
	await wait(0.8)
	await shot("bench_two_jobs_trunk_curing")
	await tap(Vector2(138, 199))
	await wait(0.8)
	await shot("wait_it_out_dialog")
	await press_button("Wait")
	await wait(1.2)
	await shot("job_finished_toast")
	await tap(Vector2(138, 199))
	await wait(0.7)
	await shot("long_job_cant_rush")
	# bench full -> clean blocked
	WS.add_job(GameState.get_item(find_uid("pocket_watch")), "repair", 180)
	ws._after_jobs_changed()
	ws.select(find_uid("music_box"))
	await wait(0.4)
	await press_button("Clean")
	await wait(0.6)
	await shot("bench_full_blocked")
	# --- end of the day
	GameState.minute = GameState.DAY_END
	GameState.advance_time(0)
	ws.select(find_uid("souvenir_mug"))
	await wait(0.4)
	await press_button("Repair")
	await wait(0.6)
	await shot("day_over_lamp_off")
	await press_button("Back")
	await wait(1.0)
	await shot("back_to_hub")
