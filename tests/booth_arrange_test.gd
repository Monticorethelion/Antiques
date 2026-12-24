extends "res://tools/test_base.gd"
## Arranging the booth: what Undo brings back, stacks that need more room, and the mall's tables taken out,
## swapped and dressed. Every test_ function runs, on the real booth.
## Run: tools/test.sh tests/booth_arrange_test.gd

const BL := preload("res://scenes/booth/booth_logic.gd")
const LY := preload("res://scenes/booth/layout.gd")
const ST := preload("res://scenes/booth/stacks.gd")
const SW := preload("res://scenes/booth/swapline_market.gd")
const GF := preload("res://autoload/gifts.gd")

var rng := RandomNumberGenerator.new()
var b
var U := {}

func run() -> void:
	GameState.autosave_enabled = false
	for m in get_method_list():
		if str(m.name).begins_with("test_"):
			print("- ", m.name)
			await call(m.name)
	print("booth_arrange_test: %d failed" % failures)

## The booth with nothing on show, the mall's first furniture, and these in the stockroom.
func fresh(ids: Array, ft := 12) -> void:
	GameState.load_preset("midgame")
	GameState.flags["dot_offer_seen"] = true
	GameState.flags.erase(LY.KEY)
	GameState.flags.erase(ST.KEY)
	GameState.booth.fill("")
	GameState.inventory.clear()
	GameState.listings.clear()
	GameState.workshop_jobs.clear()
	GameState.booth_size = 8 + ft - 10
	rng.seed = 5
	U.clear()
	for id in ids:
		var it: Dictionary = ItemDB.make_instance(id, "estate", rng)
		it.condition = 90
		it.authentic = true
		GameState.add_item(it)
		U[id] = str(it.uid)
	BL.DC.check()
	BL.DC.data().news.clear()
	BL.KF.data().news.clear()
	await goto("booth")
	b = scene()
	check(not b._blocked(), "nothing is open over the booth")

## Leaned in, what stands in front of the shelf stays see-through whatever changes behind it.
func test_front_see_through() -> void:
	GameState.load_preset("midgame")
	await goto("booth")
	b = scene()
	var st = b.stage
	var v := -1
	for i in st.views.size():
		if v < 0 and str(st.views[i].who).begins_with("f"):
			v = i
	var s := -1
	for k in st.items:
		if not str(LY.pos_of(k).on).begins_with(str(st.views[v].who)) and (s < 0 or st.items[k].h > st.items[s].h):
			s = k
	var p: Dictionary = LY.pos_of(s)
	p["on"] = "front"
	p["y"] = 0.0
	p["x"] = st.views[v].rect.get_center().x
	b._refresh_all()
	var faded := 0
	for i in st.views.size():
		st.lean(i)
		await wait(0.4)
		var a: float = st.items[s].modulate.a
		faded += int(a < 0.3)
		b._refresh_all()
		check(absf(st.items[s].modulate.a - a) < 0.02, "view %d: %.2f, right after a change %.2f" % [i, a, st.items[s].modulate.a])
		await wait(0.4)
		check(absf(st.items[s].modulate.a - a) < 0.02, "view %d: %.2f, later %.2f" % [i, a, st.items[s].modulate.a])
	check(faded > 0, "it stood before %d views" % faded)
	st.step_back()
	await wait(0.4)
	b._refresh_all()
	check(is_equal_approx(st.items[s].modulate.a, 1.0), "solid again from further back")

func at(id: String) -> int:
	return BL.slot_of(U[id])

func on(id: String) -> String:
	return str(LY.pos_of(at(id)).get("on", ""))

func turned(id: String) -> bool:
	return bool(LY.pos_of(at(id)).get("flip", false))

func mall(kind: String) -> String:
	for f in LY.data().fix:
		if str(LY.data().fix[f].kind) == kind:
			return str(f)
	return ""

func stand_ins() -> Array:
	return LY.data().fix.keys().filter(func(f): return bool(LY.data().fix[f].get("fill", false)))

## Puts a piece out: on "floor", "front", or a holder, `x` inches from the booth's left wall or the holder's middle.
func put(id: String, where: String, x := 0.0) -> void:
	var h := LY.holder(where)
	var p := LY.snap(LY.scene(), [id], where, x + (float(h.x) if not h.is_empty() else 0.0))
	check(not p.is_empty() and b.place(U[id], p), "%s goes on %s" % [id, where])

func tap_stage(p: Vector2) -> void:
	b._on_down(p)
	b._on_up(p)

## Someone you've met, who can be given things.
func _friend() -> String:
	return str(GameState.FR.friends().filter(func(n): return GF.friend_block(n) == "")[0])

func on_fixture(f: String) -> Vector2:
	var r: Rect2 = b.stage._fixture_rect(f)
	return Vector2(r.get_center().x, r.end.y - r.size.y * 0.25)

# ---------------------------------------------------------------------------------------- Undo and pieces that left
func test_undo_leaves_what_is_no_longer_for_sale() -> void:
	var ways := {
		"listed on Swapline": func(u): SW.list_item(GameState.get_item(u), 20),
		"on the bench": func(u): GameState.workshop_jobs.append({"uid": u, "kind": "clean"}),
		"set aside as a gift": func(u): eq(GF.set_aside(u, _friend()), "", "set aside"),
		"sold or given away": func(u): GameState.remove_item(u),
	}
	for way in ways:
		await fresh(["tin_robot", "music_box"])
		b.open_panel("stock")
		put("tin_robot", mall("table") + ":0", -10.0)
		put("music_box", mall("table") + ":0", 10.0)
		b.take_down(U.music_box)
		b.take_down(U.tin_robot)
		ways[way].call(U.tin_robot)
		b._refresh_all()
		b.undo()
		eq(at("tin_robot"), -1, "%s: Undo doesn't put it back on show" % way)
		b.undo()
		check(at("music_box") >= 0, "%s: Undo still brings back the other one" % way)
		eq(at("tin_robot"), -1, "%s: nor does the next Undo" % way)

func test_undo_of_a_listed_table_keeps_what_stood_on_it() -> void:
	await fresh(["pemberton_sideboard", "tin_robot"], 16)
	b.open_panel("stock")
	put("pemberton_sideboard", "floor", 100.0)
	put("tin_robot", "s%d:0" % at("pemberton_sideboard"))
	var was := LY.rect_of_slot(at("tin_robot"))
	b.take_down(U.pemberton_sideboard)
	SW.list_item(GameState.get_item(U.pemberton_sideboard), 200)
	b.undo()
	eq(at("pemberton_sideboard"), -1, "the listed sideboard stays off show")
	check(LY.rect_of_slot(at("tin_robot")).is_equal_approx(was), "the robot stands where it stood")

# ---------------------------------------------------------------------------------------- trying on a cloth
func test_no_cloth_for_sale_without_a_table_to_put_it_on() -> void:
	var ways := {
		"table removed": func(f): b.remove_mall(f),
		"Choose another": func(_f): find_button("Choose another", b.dress_panel).pressed.emit(),
		"tap on the shelves": func(_f): tap_stage(on_fixture(mall("shelves"))),
		"tap beside everything": func(_f): tap_stage(b.stage.to_screen(Vector2(60.0, 8.0))),
	}
	for way in ways:
		await fresh([])
		b.open_panel("dress")
		b.stage.aim(true)
		var dp = b.dress_panel
		var f := mall("table")
		tap_stage(on_fixture(f))
		eq(dp.selected, f, "the table is picked")
		for e in dp.STY.list("cloth"):
			if not dp.DC.has("cloth", str(e[0])) and int((dp.DC.entry("cloth", str(e[0]))["get"] as Dictionary).get("buy", 0)) > 0:
				dp.wanted = "cloth:" + str(e[0])
				break
		dp.refresh()
		check(find_button("Buy it", dp) != null, "a cloth can be bought for the table")
		ways[way].call(f)
		await frames(2)
		check(dp.selected != f, "%s: the table isn't picked any more" % way)
		check(find_button("Buy it", dp) == null, "%s: no cloth is offered" % way)

# ---------------------------------------------------------------------------------------- stacks that need more room
## Everything stands inside the booth, or on its surface, and shares its row or surface with nothing.
func roomy(what: String) -> void:
	var rows := {}
	for f in LY.data().fix:
		var body := LY.body(f)
		if str(body.row) != "wall":
			rows.get_or_add(str(body.row), []).append([float(body.x) - float(body.w) * 0.5, float(body.x) + float(body.w) * 0.5])
	for s in LY.live_slots():
		var p := LY.pos_of(s)
		var h := LY.holder(str(p.on))
		var edge := [0.0, LY.width()] if h.is_empty() else [float(h.sf[2]), float(h.sf[3])]
		var x0 := float(p.x) - float(p.w) * 0.5
		var x1 := float(p.x) + float(p.w) * 0.5
		check(x0 >= edge[0] - 0.1 and x1 <= edge[1] + 0.1, "%s: %s stands inside %s (%.1f to %.1f)" % [what, LY.ids_at(s), edge, x0, x1])
		for o in rows.get(str(p.on), []):
			check(LY._overlap(x0, x1, o[0], o[1]) < 0.1, "%s: %s has its place to itself (%.1f to %.1f, %s)" % [what, LY.ids_at(s), x0, x1, o])
		rows.get_or_add(str(p.on), []).append([x0, x1])

const NEST := ["harrowgate_table_small", "harrowgate_table_middle", "harrowgate_table_large"]

func test_bigger_table_joins_beside_the_wall() -> void:
	await fresh(NEST + ["tin_robot"])
	b.open_panel("stock")
	for f in LY.data().fix.keys():
		LY.remove_fixture(f)
	put(NEST[0], "floor", 200.0)
	put("tin_robot", "s%d:0" % at(NEST[0]))
	var x := float(LY.pos_of(at(NEST[0])).x)
	check(b.place(U[NEST[2]], {"join": at(NEST[0])}), "the large one joins")
	eq(at(NEST[2]), at(NEST[0]), "they share a place")
	roomy("large on small by the wall")
	check(absf(float(LY.pos_of(at(NEST[0])).x) - x) < 15.0, "only as far as it must")
	eq(on("tin_robot"), "s%d:0" % at(NEST[0]), "what stood on the small one stands on them")
	eq(stand_ins(), [], "nothing of the mall's comes in")

func test_bigger_table_is_not_offered_without_room() -> void:
	await fresh(NEST)
	b.open_panel("stock")
	for f in LY.data().fix.keys():
		LY.remove_fixture(f)
	put(NEST[0], "floor", 60.0)
	var i := at(NEST[0])
	var w := LY.width()
	var fix: Dictionary = LY.data().fix
	for side in [[2.0, 50.0], [70.0, w - 2.0]]:
		var f := LY._add_fix(LY.data(), "table", (side[0] + side[1]) * 0.5)
		fix[f]["w"] = side[1] - side[0]
	b._refresh_all()
	b.stage.aim(true)
	var p: Vector2 = b.stage.slot_screen_rect(i).get_center()
	for id in [NEST[1], NEST[2]]:
		check(not b._target_at(p, U[id]).has("join"), "%s isn't offered the small one's place" % id)
	b.fill_shelves()
	roomy("Put out new stock")
	# the two bigger ones, kept as a set, as one
	var s := LY.blank_slot()
	GameState.booth[s] = U[NEST[1]]
	LY.write(s, {"on": "front", "x": 30.0, "y": 0.0, "d": 0}, U[NEST[1]], [NEST[1]])
	check(ST.add(s, U[NEST[2]]), "large and middle together")
	ST.set_whole(s, true)
	check(not b._target_at(p, U[NEST[1]]).has("join"), "nor is a set of two")

func test_a_wider_bowl_joins_at_the_edge_of_a_shelf() -> void:
	await fresh(["harvest_bowl_blue", "harvest_bowl_yellow", "harvest_bowl_green"])
	b.open_panel("stock")
	put("harvest_bowl_blue", mall("table") + ":0", 40.0)
	check(b.place(U.harvest_bowl_yellow, {"join": at("harvest_bowl_blue")}), "the big bowl goes under the small one")
	roomy("bowls at the edge")
	check(b.place(U.harvest_bowl_green, {"join": at("harvest_bowl_blue")}), "and the middle one between")
	eq(ST.uids_at(at("harvest_bowl_blue")).size(), 3, "all three")
	roomy("three bowls at the edge")

func test_a_table_joins_the_one_next_to_it() -> void:
	await fresh(NEST)
	b.open_panel("stock")
	for f in LY.data().fix.keys():
		LY.remove_fixture(f)
	put(NEST[2], "floor", 0.0)
	put(NEST[0], "floor", 41.0)
	var f := LY._add_fix(LY.data(), "table", 0.0)
	LY.data().fix[f]["x"] = LY.rect_of_slot(at(NEST[0])).end.x + 23.0
	b._refresh_all()
	b.stage.aim(true)
	var t: Dictionary = b._target_at(b.stage.slot_screen_rect(at(NEST[0])).get_center(), U[NEST[2]])
	check(t.has("join"), "the large one leaves room enough behind it")
	b.place(U[NEST[2]], t)
	eq(at(NEST[2]), at(NEST[0]), "they share a place")
	roomy("large off its place beside the small one")

# ---------------------------------------------------------------------------------------- the mall's stand-in
func test_a_stand_in_in_front_can_be_swapped() -> void:
	await fresh(["harrowgate_table_middle", "steamer_trunk", "tin_robot"])
	b.open_panel("stock")
	put("harrowgate_table_middle", "front", 60.0)
	put("tin_robot", "s%d:0" % at("harrowgate_table_middle"))
	BL.record_sale("priya", GameState.get_item(U.harrowgate_table_middle), 90)
	b._refresh_all()
	b.stage.aim(true)
	var f := str(stand_ins()[0])
	eq(str(LY.data().fix[f].on), "front", "the mall's stand-in is in the front row")
	b.set_selected(U.steamer_trunk)
	check(b.stage.swaps.has(f), "it lights up for the trunk")
	b._press_slot = -1
	b._tap_stocking(on_fixture(f))
	check(not LY.data().fix.has(f), "a tap sends the stand-in back")
	eq(on("steamer_trunk"), "front", "the trunk has its place")
	roomy("trunk in front")
	check(at("tin_robot") >= 0, "the robot is still out")

# ---------------------------------------------------------------------------------------- turned pieces
func test_a_turned_piece_stays_turned() -> void:
	var ids := ["tin_robot", "music_box", "harrowgate_table_large", "milking_stool", "hollis_bluebird_teacup"]
	await fresh(ids, 16)
	b.open_panel("stock")
	var f := mall("table")
	put("tin_robot", f + ":0", -14.0)
	put("music_box", f + ":0", -4.0)
	b.turn(U.tin_robot)
	put("milking_stool", f + ":0", 12.0)
	put("hollis_bluebird_teacup", "s%d:0" % at("milking_stool"))
	b.turn(U.hollis_bluebird_teacup)
	b.remove_mall(f)
	check(on("tin_robot") != "" and turned("tin_robot"), "table removed: the robot still faces the way you turned it")
	check(not turned("music_box"), "table removed: the music box, never turned, doesn't")
	check(turned("hollis_bluebird_teacup"), "table removed: nor does the cup on the stool turn back")
	b.undo()
	check(turned("tin_robot"), "and after Undo")
	b.take_down(U.milking_stool)
	check(at("hollis_bluebird_teacup") >= 0 and turned("hollis_bluebird_teacup"), "stool put away: the cup finds a place, still turned")
	put("harrowgate_table_large", "floor", 60.0)
	b.turn(U.harrowgate_table_large)
	b.stage.aim(true)
	b.place(U.harrowgate_table_large, b._target_at(on_fixture(f), U.harrowgate_table_large))
	check(not LY.data().fix.has(f), "your table is in the mall's place")
	check(turned("harrowgate_table_large"), "table swapped: yours still faces the way you turned it")
	check(on("tin_robot").begins_with("s") and turned("tin_robot"), "table swapped: so does the robot, on it")
	check(not turned("music_box"), "table swapped: the music box doesn't")

# ---------------------------------------------------------------------------------------- Sold tickets
func test_undo_leaves_tickets_put_away() -> void:
	for how in ["Clear the tickets", "a tap on one"]:
		await fresh(["tin_robot", "music_box", "railway_lantern"])
		b.open_panel("stock")
		put("tin_robot", mall("shelves") + ":1", -5.0)
		put("music_box", mall("shelves") + ":2", 5.0)
		put("railway_lantern", mall("table") + ":0")
		b.open_panel("")
		for id in ["tin_robot", "music_box"]:
			LY.ticket(U[id], 40)
			GameState.remove_item(U[id])
		b._refresh_all()
		b.stage.aim(true)
		await frames(3)
		eq((LY.data().sold as Array).size(), 2, "two tickets")
		var f := mall("table")
		b.remove_mall(f)
		b.stage.aim(true)
		await frames(3)
		var left := 0
		if how == "a tap on one":
			left = 1
			tap_stage((b.stage._ticket_rects[0][0] as Rect2).get_center())
		else:
			b.btn_sold.pressed.emit()
			await wait(0.4)
			find_button(how).pressed.emit()
			await wait(0.4)
		eq((LY.data().sold as Array).size(), left, "%s: put away" % how)
		var stay := str(LY.data().sold)
		check(b.btn_undo.is_visible_in_tree(), "%s: the table can still come back" % how)
		b.undo()
		check(LY.data().fix.has(f) and on("railway_lantern") == f + ":0", "%s: the table is back, with the lantern on it" % how)
		eq(str(LY.data().sold), stay, "%s: the tickets aren't" % how)

# ---------------------------------------------------------------------------------------- the Remove button
func test_remove_fits_its_panel() -> void:
	var large := PatinaSettings.large_text
	for big in [false, true]:
		PatinaSettings.large_text = big
		await fresh([], 16)
		LY.data().fix.clear()
		b.open_panel("dress")
		var dp = b.dress_panel
		var sizes := {}
		for kind in ["table"] + LY.KINDS.keys().filter(func(k): return str(k).begins_with("prop_")) + LY.KINDS.keys():
			var f := LY.add_fixture(kind)
			dp.select(f)
			b._on_dressed()
			await frames(3)
			var btn: BrassButton = dp.remove_btn
			check(btn.is_visible_in_tree() and btn.text == "Remove " + LY.mall_noun(f), "%s: %s" % [kind, btn.text])
			eq(btn.size.x, dp.size.x - 20.0, "%s: as wide as the panel's other buttons" % btn.text)
			check(dp.get_global_rect().encloses(btn.get_global_rect()), "%s: inside the panel" % btn.text)
			if sizes.has(kind):
				eq(btn.font_size, sizes[kind], "%s: the same size of text whatever was picked before" % btn.text)
			sizes[kind] = btn.font_size
			if not (LY.KINDS[kind].surf as Array).is_empty():
				b.open_panel("")
				b.stage.lean(0, true)
				await frames(3)
				check(b.btn_remove.is_visible_in_tree(), "%s: leaned in" % kind)
				eq(b.btn_remove.size.x, 276.0, "%s: the button leaned in keeps its width" % b.btn_remove.text)
				b.open_panel("dress")
			LY.data().fix.erase(f)
	PatinaSettings.large_text = large
