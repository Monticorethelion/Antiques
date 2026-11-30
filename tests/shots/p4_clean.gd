extends "res://tests/shots/p4_workshop.gd"
## P4 Workshop — cleaning: choosing a cleaner, scrubbing grime off (it lifts where you scrub),
## the wrong cleaner on gilt, the right one, the before/after card and the bench afterwards.

func card_pos(i: int) -> Vector2:
	return Vector2(148, 178 + 94 * i)

func scrub(g, passes: int, rows := 7, speed := 5) -> void:
	var b: Rect2 = g.item_bounds
	var r := Rect2(g.uv_to_screen(b.position), b.size * g.ITEM_PX).grow(-14)
	for p in passes:
		var pts: Array = []
		for i in rows:
			var y := r.position.y + r.size.y * (i + 0.5) / rows
			var xa := r.position.x if i % 2 == 0 else r.end.x
			var xb := r.end.x if i % 2 == 0 else r.position.x
			pts.append(Vector2(xa, y))
			pts.append(Vector2(xb, y))
		await path(pts, speed)

## A few strokes over part of the piece (fractions of its bounding box), to show the grime lifting locally.
func scrub_part(g, fr: Rect2, rows: int, speed := 5) -> void:
	var b: Rect2 = g.item_bounds
	var r0 := Rect2(g.uv_to_screen(b.position), b.size * g.ITEM_PX)
	var r := Rect2(r0.position + r0.size * fr.position, r0.size * fr.size)
	var pts: Array = []
	for i in rows:
		var y := r.position.y + r.size.y * (i + 0.5) / rows
		pts.append(Vector2(r.position.x if i % 2 == 0 else r.end.x, y))
		pts.append(Vector2(r.end.x if i % 2 == 0 else r.position.x, y))
	await path(pts, speed)

func run() -> void:
	GameState.load_preset("midgame")
	GameState.set_flag("ws_intro_done")
	GameState.minute = 11 * 60
	var cr := give("larkspur_creamer", 86, 84, "estate")
	await goto("workshop")
	var ws = scene()
	ws._refresh_tray()
	ws.select(cr.uid)
	await wait(0.6)
	await shot("filthy_creamer_on_bench")
	await press_button("Clean")
	await wait(0.9)
	var g = ws.last_overlay
	await shot("clean_choose_cleaner")
	# wrong: metal polish on gilt
	await tap(card_pos(2))
	await wait(0.2)
	await scrub_part(g, Rect2(0.15, 0.12, 0.6, 0.22), 3, 4)
	await scrub_part(g, Rect2(0.2, 0.1, 0.5, 0.25), 3, 4)
	await wait(0.25)
	await shot("clean_polish_scratches_gilt")
	# right: soapy water
	await tap(card_pos(1))
	await wait(0.2)
	await scrub_part(g, Rect2(0.1, 0.45, 0.45, 0.5), 3, 4)
	await wait(0.2)
	await shot("clean_soap_half_scrubbed")
	await scrub(g, 3, 8, 4)
	await wait(0.3)
	await shot("clean_soap_scrubbed")
	await press_button("Done")
	await wait(1.9)
	await shot("clean_result_wipe")
	await wait(1.6)
	await shot("clean_result_card")
	await press_button("Put it on the bench")
	await wait(1.2)
	await shot("clean_on_bench_drying")
	# a paper piece with the better kit: crumb sponge is the right call
	WS.set_tool_level("cleaning", 2)
	var bk := give("merriweather_vol2", 80, 70, "thrift")
	ws._refresh_tray()
	ws.select(bk.uid)
	await wait(0.5)
	await press_button("Clean")
	await wait(0.8)
	g = ws.last_overlay
	await tap(card_pos(4))
	await wait(0.2)
	await scrub(g, 2, 7, 4)
	await wait(0.3)
	await shot("clean_book_crumb_sponge_kit2")
	await press_button("Done")
	await wait(3.6)
	await shot("clean_book_result")
	await press_button("Put it on the bench")
	await wait(0.8)
	await shot("bench_full_two_jobs")
	# an APPRAISED piece: the reveal shows your own estimate moving, band and all
	GameState.workshop_jobs.clear()
	ws._after_jobs_changed()
	var tin := give("enamel_coffee_pot", 82, 78, "estate")
	ItemDB.appraise(tin, 0.7, 2)
	ws._refresh_tray()
	ws.select(tin.uid)
	await wait(0.5)
	await press_button("Clean")
	await wait(0.8)
	g = ws.last_overlay
	await tap(card_pos(1))
	await wait(0.2)
	await scrub(g, 3, 8, 4)
	await wait(0.3)
	await press_button("Done")
	await wait(2.2)
	await shot("clean_appraised_counter_rolling")
	await wait(1.4)
	await shot("clean_appraised_result")
	await press_button("Put it on the bench")
	await wait(0.6)
