extends "res://tools/shot_script_base.gd"
## P7: arranging the realistic booth, by finger: dragging stock onto a sideboard, moving the sideboard with everything
## on it, leaning in, selling it (the mall's table takes its place at the same height and nothing moves), putting your own
## table there, undo; then a full booth, Find a piece, the Dress panel, the price sheet, the wider booth.
## At 1280 and at a phone's 1560 wide.

const BL := preload("res://scenes/booth/booth_logic.gd")
const LY := preload("res://scenes/booth/layout.gd")

var U := {}

func _give(id: String, r: RandomNumberGenerator) -> String:
	var it: Dictionary = ItemDB.make_instance(id, "estate", r)
	it.condition = 85
	it.dirt = 5
	it.authentic = true
	it.paid = maxi(2, int(ItemDB.market_value(it) * 0.45))
	GameState.add_item(it)
	U[id] = str(it.uid)
	return str(it.uid)

func _finger(p: Vector2, down) -> void:
	var e: InputEventMouse
	if down == null:
		e = InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
	e.position = p
	e.global_position = p
	Input.parse_input_event(e)
	await frames(2)

func _pull(a: Vector2, b: Vector2, name := "") -> void:
	await _finger(a, true)
	for k in range(1, 9):
		await _finger(a.lerp(b, k / 8.0), null)
	if name != "":
		await shot(name)
	await _finger(b, false)
	await wait(0.4)

func _touch(p: Vector2) -> void:
	await _finger(p, true)
	await _finger(p, false)
	await wait(0.6)

func _at(id: String) -> int:
	return BL.slot_of(str(U[id]))

func _fill_id() -> String:
	for f in LY.data().fix:
		if bool(LY.data().fix[f].get("fill", false)):
			return str(f)
	return ""

func run() -> void:
	for w in [1280, 1560]:
		tree.root.size = Vector2i(w, 720)
		await wait(0.2)
		await _day(w)
	print("p7_booth done, failures: ", failures)

func _day(w: int) -> void:
	GameState.load_preset("midgame")
	GameState.flags.erase(LY.KEY)
	GameState.booth.fill("")
	GameState.inventory.clear()
	GameState.booth_size = 12
	U.clear()
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for id in ["pemberton_sideboard", "hollis_bluebird_teacup", "hollis_bluebird_saucer", "hollis_bluebird_teapot", "tin_robot",
			"railway_lantern", "music_box", "hollis_bluebird_creamer", "river_landscape", "harrowgate_table_large"]:
		_give(id, r)
	await goto("booth")
	await wait(0.8)
	Toast.clear_all(true)
	var b = scene()
	var st = b.stage
	await shot("%d_empty" % w)
	b.open_panel("stock")
	await wait(0.5)
	check(b.place(U.pemberton_sideboard), "the sideboard goes in")
	await wait(0.4)
	var sb: Rect2 = st.slot_screen_rect(_at("pemberton_sideboard"))
	var x := 0.15
	var on_it := ["hollis_bluebird_teapot", "railway_lantern", "music_box", "tin_robot"]
	for id in on_it:
		b.drawer.scroll_to(U[id])
		await frames(2)
		var n: Control = b.drawer.tile_node(U[id])
		await _pull(n.global_position + Vector2(59, 60), sb.position + Vector2(sb.size.x * x, 10), "%d_drag" % w if id == "railway_lantern" else "")
		check(str(LY.pos_of(_at(id)).get("on", "")) == "s%d:0" % _at("pemberton_sideboard"), "%s dragged onto the sideboard" % id)
		x += 0.23
	await shot("%d_loaded" % w)
	# the sideboard moves with everything on it
	b.set_selected("")
	var x0 := float(LY.pos_of(_at("pemberton_sideboard")).x)
	var in0: Dictionary = LY.pos_of(_at("tin_robot")).duplicate()
	await _pull(Vector2(sb.get_center().x, sb.end.y - 20), Vector2(sb.get_center().x - 60, sb.end.y - 20))
	check(absf(float(LY.pos_of(_at("pemberton_sideboard")).x) - x0) > 0.5, "dragged along the floor")
	check(is_equal_approx(float(LY.pos_of(_at("tin_robot")).x), float(in0.x)), "what's on it came along")
	# lean in with a tap
	b.open_panel("")
	await wait(0.5)
	await _touch(st.slot_screen_rect(_at("tin_robot")).get_center())
	check(st.view >= 0, "a tap leans in")
	await shot("%d_leaned" % w)
	await _touch(st.slot_screen_rect(_at("tin_robot")).get_center())
	check(not tree.get_nodes_in_group("patina_modal").is_empty(), "a tap on a piece opens its price")
	await shot("%d_price" % w)
	for m in tree.get_nodes_in_group("patina_modal"):
		m.close("done")
	await wait(0.6)
	# it sells: the mall's table takes its place, the same height, and nothing moves
	st.step_back()
	await wait(0.6)
	var before := {}
	for id in on_it:
		before[id] = LY.rect_of_slot(_at(id))
	BL.record_sale("hank", GameState.get_item(U.pemberton_sideboard), 460)
	b._refresh_all()
	await wait(0.5)
	Toast.clear_all(true)
	check(_fill_id() != "", "the mall brings a table")
	for id in on_it:
		check(LY.rect_of_slot(_at(id)).is_equal_approx(before[id]), "%s hasn't moved" % id)
	check(b.btn_sold.visible, "the sold button's up")
	await shot("%d_mall_table" % w)
	# your own table in its place
	b.open_panel("stock")
	await wait(0.4)
	b.select_stock(U.harrowgate_table_large)
	await wait(0.3)
	var bd := LY.body(_fill_id())
	await _touch(st.rect_on_screen(Rect2(bd.x - bd.w * 0.5, -float(bd.h), bd.w, bd.h)).get_center())
	check(_fill_id() == "" and _at("harrowgate_table_large") >= 0, "your own table replaces the mall's")
	b.undo()
	await wait(0.4)
	check(_fill_id() != "" and _at("harrowgate_table_large") < 0, "undo brings it back")
	# fill it, and go round it
	for id in ["charm_bracelet", "felt_fedora", "oval_portrait", "typewriter", "enamel_coffee_pot", "meadowlark_tea", "tube_radio",
			"dairy_enamel_sign", "needlework_sampler", "postcard_falls", "pocket_watch", "souvenir_mug", "teddy_bear", "mantel_clock",
			"steamer_trunk", "ridgeway_hand_drill", "silk_scarf", "tin_rocket", "rocking_chair", "copper_jelly_mould"]:
		_give(id, r)
	b._refresh_all()
	b.fill_shelves()
	await wait(0.6)
	Toast.clear_all(true)
	BL.clear_notes()
	check(not b._any_fillable(), "everything that fits is out")
	for id in on_it:
		check(LY.rect_of_slot(_at(id)).is_equal_approx(before[id]), "putting out stock leaves %s where it was" % id)
	_check_layout()
	await wait(0.4)
	await shot("%d_filled" % w)
	b.open_panel("find")
	await wait(0.4)
	b.show_piece(U.pocket_watch)
	await wait(0.6)
	await shot("%d_find" % w)
	b.open_panel("dress")
	await wait(0.6)
	await shot("%d_dress" % w)
	b.dress_panel.select(str(LY.data().fix.keys()[0]))
	b._on_dressed()
	for e in [["wall", "sage"], ["floor", "check"], ["rug", "persian"], ["lamps", "bulbs"], ["sign", "rose"]]:
		b.dress_panel.STY.set_style(e[0], e[1])
	b._refresh_all()
	await wait(0.4)
	await shot("%d_dress_piece" % w)
	b._offer_expand()
	await wait(0.6)
	await shot("%d_wider" % w)
	await press_button("Rent it")
	await wait(0.6)
	check(GameState.booth_size == 13, "a foot wider")
	b.open_panel("")
	b._show_appeal_tips()
	await wait(0.7)
	await shot("%d_tips" % w)
	await press_button("Got it")
	await wait(0.4)

## Nothing overlaps on one surface by more than half, and everything's inside the booth.
func _check_layout() -> void:
	var sl := LY.live_slots()
	for i in sl.size():
		var a := LY.rect_of_slot(sl[i])
		check(a.position.x >= -0.1 and a.end.x <= LY.width() + 0.1, "slot %d is inside the booth" % sl[i])
		for j in range(i + 1, sl.size()):
			if str(LY.pos_of(sl[i]).on) == str(LY.pos_of(sl[j]).on) and str(LY.pos_of(sl[i]).on) != "wall":
				var c := LY.rect_of_slot(sl[j])
				var ov := minf(a.end.x, c.end.x) - maxf(a.position.x, c.position.x)
				check(ov <= 0.5 * minf(a.size.x, c.size.x) + 0.1, "slots %d and %d overlap" % [sl[i], sl[j]])
