extends "res://tests/shots/p7_booth.gd"
## Tracker, 23 Dec: taking the mall's furniture out of the booth, by finger. The Remove button when you lean in on a
## piece and in Dress it up, Undo, and your own table in place of any of the mall's. At 1280 and a phone's 1560 and 1600.

const SMALL := ["hollis_bluebird_teapot", "railway_lantern", "music_box", "tin_robot"]

func run() -> void:
	for w in [1280, 1560, 1600]:
		tree.root.size = Vector2i(w, 720)
		await wait(0.2)
		await _tables(w)
	print("mall_tables done, failures: ", failures)

func _tap(c: Control) -> void:
	check(c.is_visible_in_tree(), "%s can be tapped" % str(c.get("text")))
	await _touch(c.get_global_rect().get_center())

func _on_screen(c: Control, over: Array) -> void:
	var r := c.get_global_rect()
	check(c.is_visible_in_tree() and Rect2(0, 0, tree.root.size.x, 720).encloses(r), "%s is on the screen" % str(c.get("text")))
	for o in over:
		check(not o.is_visible_in_tree() or not r.intersects(o.get_global_rect()), "%s is clear of %s" % [str(c.get("text")), str(o.get("text"))])

func _tap_fix(st, f: String) -> void:
	var r: Rect2 = st._fixture_rect(f)
	await _touch(Vector2(r.get_center().x, r.end.y - r.size.y * 0.25))

func _state() -> String:
	return JSON.stringify(LY.snapshot())

func _of(kind: String) -> String:
	for f in LY.data().fix:
		if str(LY.data().fix[f].kind) == kind and not bool(LY.data().fix[f].get("fill", false)):
			return str(f)
	return ""

func _tables(w: int) -> void:
	GameState.load_preset("midgame")
	GameState.flags.erase(LY.KEY)
	GameState.booth.fill("")
	GameState.inventory.clear()
	GameState.booth_size = 12
	U.clear()
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for id in SMALL + ["pemberton_sideboard", "harrowgate_table_large", "milking_stool"]:
		_give(id, r)
	await goto("booth")
	await wait(1.4)
	for m in tree.get_nodes_in_group("patina_modal"):
		m.close("ok")
	await wait(0.6)
	var b = scene()
	var st = b.stage
	b.open_panel("stock")
	b.place(U.pemberton_sideboard)
	var sb := _at("pemberton_sideboard")
	for id in SMALL:
		b.place(U[id], LY.snap(LY.scene(), [id], "s%d:0" % sb, float(LY.pos_of(sb).x)))
	# your own loaded table goes: the mall's takes its place
	b.take_down(U.pemberton_sideboard, true)
	b.open_panel("")
	await _quiet()
	var f := _fill_id()
	check(f != "", "the mall's stand-in is there")
	# leaned in on it
	await _touch(st.slot_screen_rect(_at("music_box")).get_center())
	_on_screen(b.btn_remove, [b.btn_prev, b.btn_next, b.btn_back, b.btn_lean_stock])
	await shot("%d_leaned" % w)
	b.open_panel("stock")
	await wait(0.5)
	_on_screen(b.btn_remove, [b.btn_prev, b.btn_next, b.btn_back, b.drawer])
	await shot("%d_leaned_stock" % w)
	b.open_panel("")
	await wait(0.4)
	var was := _state()
	await _tap(b.btn_remove)
	check(not LY.data().fix.has(f) and st.view < 0, "removed, and stepped back")
	for id in SMALL:
		check(not str(LY.pos_of(_at(id)).get("on", "")).begins_with(f) if _at(id) >= 0 else true, "%s isn't left in the air" % id)
	_on_screen(b.btn_undo, [b.btn_sold, b.column])
	await shot("%d_removed" % w)
	await _tap(b.btn_undo)
	check(_state() == was, "undo puts everything back as it was")
	check(not b.btn_undo.visible, "undo is used up")
	# in Dress it up, tapping its legs
	b.open_panel("dress")
	await _quiet()
	await _tap_fix(st, f)
	var dp = b.dress_panel
	_on_screen(dp.remove_btn, [dp._scroll])
	await shot("%d_dress" % w)
	# trying on a cloth that isn't yours yet: Buy it and Remove both fit
	for e in dp.STY.list("cloth"):
		if not dp.DC.has("cloth", str(e[0])):
			dp.wanted = "cloth:" + str(e[0])
			break
	dp.refresh()
	await wait(0.2)
	_on_screen(dp.remove_btn, [dp._scroll, dp._foot])
	check(dp._foot.visible and not dp._foot.get_global_rect().intersects(dp._scroll.get_global_rect()), "the cloth's card is clear of the list")
	await shot("%d_dress_buy" % w)
	dp.put_back()
	dp.refresh()
	await _tap(dp.remove_btn)
	check(not LY.data().fix.has(f) and dp.selected == "" and not dp.remove_btn.visible, "removed from Dress it up")
	await shot("%d_dress_removed" % w)
	await _tap(b.btn_undo)
	check(LY.data().fix.has(f), "undo from Dress it up")
	# anything else you change puts the offer away
	await _tap_fix(st, f)
	await _tap(dp.remove_btn)
	b._on_dressed()
	check(not b.btn_undo.visible, "another change ends the offer")
	# every other piece of the mall's goes the same way
	for kind in ["crate", "plinth", "case", "shelves", "wallshelf", "prop_fern"]:
		var id: String = _of(kind) if _of(kind) != "" else LY.add_fixture(kind)
		if id == "":
			continue
		dp.select(id)
		b._on_dressed()
		await frames(3)
		check(dp.remove_btn.is_visible_in_tree() and dp.remove_btn.get_minimum_size().x <= dp.size.x, "Remove fits for %s: %s" % [kind, dp.remove_btn.text])
		b.remove_mall(id)
		check(not LY.data().fix.has(id), "%s removed" % kind)
	# your own table in place of an ordinary one
	b.open_panel("stock")
	await _quiet()
	var t := _of("table")
	check(t != "", "an ordinary mall table")
	b.select_stock(U.harrowgate_table_large)
	await wait(0.4)
	check(st.swaps.has(t), "it lights up")
	await shot("%d_swap" % w)
	var before := _state()
	await _tap_fix(st, t)
	check(not LY.data().fix.has(t) and _at("harrowgate_table_large") >= 0, "your table took its place")
	await shot("%d_swapped" % w)
	b.undo()
	check(_state() == before, "and undo gives the mall's back")
	# a milking stool goes on the mall's table, not in its place
	b.select_stock(U.milking_stool)
	await wait(0.3)
	check(not st.swaps.has(t), "a stool doesn't push a table out")
	await _touch(st._fixture_rect(t).position + Vector2(st._fixture_rect(t).size.x * 0.5, 4))
	check(LY.data().fix.has(t) and str(LY.pos_of(_at("milking_stool")).get("on", "")).begins_with(t + ":"), "the stool stands on it")

func _quiet() -> void:
	await wait(0.5)
	Toast.clear_all(true)
	BL.clear_notes()
