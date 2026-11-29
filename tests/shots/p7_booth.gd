extends "res://tools/shot_script_base.gd"
## P7: Booth curation — the booth with the midgame preset, dragging stock onto the shelves, the
## price sheet, appeal tips, slot expansion offer, requests board, and the drag of a big piece.

const BL := preload("res://scenes/booth/booth_logic.gd")
const Dress := preload("res://scenes/booth/booth_dressing.gd")

func _give(id: String, r: RandomNumberGenerator, cond := 88, dirt := 8, paid := 0) -> Dictionary:
	var inst: Dictionary = ItemDB.make_instance(id, "estate", r)
	inst.condition = cond
	inst.dirt = dirt
	inst.authentic = true
	inst.paid = paid if paid > 0 else maxi(2, int(ItemDB.market_value(inst) * 0.45))
	GameState.add_item(inst)
	return inst

func _setup() -> void:
	GameState.load_preset("midgame")
	var r := RandomNumberGenerator.new()
	r.seed = 77
	# a nicer spread of stock: some set pieces, a big chair, a scarf for the pegboard
	for id in ["hollis_bluebird_teacup", "hollis_bluebird_saucer", "hollis_bluebird_teapot", "silk_scarf", "rocking_chair",
			"tin_robot", "railway_lantern", "cloche_hat", "music_box", "hollis_bluebird_creamer", "crestline_oil_sign",
			"charm_bracelet", "river_landscape", "typewriter", "copper_jelly_mould", "tin_carousel"]:
		_give(id, r, 70 + r.randi() % 28, r.randi() % 30)
	ItemDB.record_price("hollis_bluebird_teapot", 95, "antique", 12)
	ItemDB.record_price("hollis_bluebird_teapot", 140, "estate", 15)
	ItemDB.record_price("hollis_bluebird_teapot", 120, "booth", 16)
	ItemDB.appraise(GameState.inventory[0], 0.6, 2)

func _find_uid(id: String) -> String:
	for it in GameState.inventory:
		if str(it.id) == id:
			return str(it.uid)
	return ""

func _tile_center(b, uid: String) -> Vector2:
	var n: Control = b.drawer.tile_node(uid)
	return n.global_position + n.size * 0.5

func run() -> void:
	_setup()
	await goto("booth")
	await wait(0.8)
	await shot("booth_midgame")
	var b = scene()
	# drag the teapot from the stockroom onto the middle shelf, next to... the table
	var teapot := _find_uid("hollis_bluebird_teapot")
	b.drawer.refresh()
	b.drawer.scroll_to(teapot)
	await frames(2)
	var from: Vector2 = _tile_center(b, teapot)
	var free_slot := -1
	for i in GameState.booth.size():
		if str(GameState.booth[i]) == "":
			free_slot = i
			break
	var s: Dictionary = BL.SLOTS[free_slot]
	var to := Vector2(float(s.x), float(s.y) - float(s.h) * 0.5)
	# mid-drag screenshot
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = from
	down.global_position = from
	Input.parse_input_event(down)
	await frames(2)
	for k in range(1, 13):
		var mv := InputEventMouseMotion.new()
		var p := from.lerp(to, k / 12.0)
		mv.position = p
		mv.global_position = p
		mv.relative = (to - from) / 12.0
		mv.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(mv)
		await frames(1)
	await wait(0.2)
	await shot("drag_teapot_slot_glow")
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = to
	up.global_position = to
	Input.parse_input_event(up)
	await wait(0.6)
	check(BL.slot_of(teapot) == free_slot, "teapot placed by drag")
	await shot("teapot_placed")
	# place the rest of the set + other pieces via the API (tap-to-select + tap slot path)
	var cup := _find_uid("hollis_bluebird_teacup")
	b.select_stock(_find_uid("hollis_bluebird_saucer"))
	await wait(0.3)
	await shot("selected_stock_slots_glow")
	b._tap_empty_slot(BL.best_free_slot(GameState.get_item(b.selected_uid)))
	await wait(0.3)
	for id in ["hollis_bluebird_teacup", "hollis_bluebird_creamer", "silk_scarf", "cloche_hat", "rocking_chair", "tin_robot", "railway_lantern",
			"crestline_oil_sign", "copper_jelly_mould"]:
		var u := _find_uid(id)
		var it: Dictionary = GameState.get_item(u)
		var i := BL.best_free_slot(it)
		if i >= 0:
			b.place(u, i)
	await wait(0.5)
	await shot("booth_stocked")
	# clean every piece on show (as if back from the workshop): appeal climbs and the booth dresses
	# itself — lace edging on the shelves, string lights once it's "Inviting", a card under the set
	for u in BL.booth_uids():
		var it: Dictionary = GameState.get_item(u)
		it.dirt = mini(int(it.dirt), 4)
		it.condition = maxi(int(it.condition), 86)
		it.ask_price = ItemDB.market_value(it)
	b._refresh_all()
	await wait(0.6)
	check(bool(b.dress.get("lace", false)), "lace edging shows when the booth is clean")
	check((b.dress.get("sets", []) as Array).size() > 0, "set card for grouped pieces")
	await shot("booth_dressed")
	# price sheet for the teapot
	b.open_price(teapot)
	await wait(0.7)
	await shot("price_sheet_teapot")
	await press_button("+10%")
	await press_button("+10%")
	await wait(0.4)
	await shot("price_sheet_raised")
	await press_button("Done")
	await wait(0.5)
	# appeal tips
	b._show_appeal_tips()
	await wait(0.7)
	await shot("appeal_tips")
	await press_button("Got it")
	await wait(0.4)
	# scroll the stockroom
	await drag(Vector2(1140, 500), Vector2(1140, 260), 10)
	await wait(0.3)
	await shot("stockroom_scrolled")
	# expansion offer on the next locked slot
	b._offer_expand(GameState.booth.size())
	await wait(0.7)
	await shot("expand_offer")
	await press_button("Rent it")
	await wait(0.6)
	await shot("expanded_slot")
	_check_layout(b, "stocked")
	# requests board (with a couple of requests)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for cid in ["mabel", "hank", "dez"]:
		var st := BL.cstate(cid)
		st.purchases = 3
		st.regular = true
		st.request = BL.make_request(cid, r)
	_give(str(BL.cstate("mabel").request.id), r, 99, 0)
	b.open_requests()
	await wait(0.8)
	await shot("requests_board")
	await press_button("Close")
	await wait(0.4)
	# a few expansions later: more hooks, the table's back row; new stock in, "Fill the shelves"
	# dresses every open spot in one tap (hangables go on the hooks, set pieces side by side)
	GameState.booth_size += 6
	BL.ensure_booth()
	var r2 := RandomNumberGenerator.new()
	r2.seed = 9
	for id in ["charm_bracelet", "beaded_evening_bag", "felt_fedora", "oval_portrait", "typewriter", "enamel_coffee_pot",
			"meadowlark_tea", "meadowlark_coffee", "tube_radio", "dairy_enamel_sign"]:
		var it := _give(id, r2, 90, 5)
		it.ask_price = ItemDB.market_value(it)
	b._refresh_all()
	await wait(0.4)
	await shot("booth_expanded_before_fill")
	await press_button("Fill the shelves")
	await wait(1.0)
	await shot("booth_fill_toast")
	BL.clear_notes()
	await wait(0.5)
	check(b._fillable().is_empty(), "fill the shelves stocked every open spot that fits")
	await shot("booth_expanded_filled")
	_check_layout(b, "expanded")
	# MAX capacity: rent every remaining spot and stock it to the last hook — the footprint layout
	# must still hold: no piece, tag or set card on top of another, nothing under the Stockroom
	GameState.booth_size = 8 + BL.MAX_SLOTS - BL.CAPACITY_BONUS
	BL.ensure_booth()
	var r3 := RandomNumberGenerator.new()
	r3.seed = 21
	for id in ["needlework_sampler", "paint_by_number", "postcard_falls", "marguerite_necklace", "cameo_pendant",
			"pocket_watch", "souvenir_mug", "larkspur_vase", "teddy_bear", "mantel_clock", "steamer_trunk", "ridgeway_hand_drill",
			"hollis_bluebird_teapot", "silk_scarf", "odette_hand_mirror", "tin_rocket"]:
		var it := _give(id, r3, 92, 4)
		it.ask_price = ItemDB.market_value(it)
	b._refresh_all()
	await press_button("Fill the shelves")
	await wait(0.8)
	BL.clear_notes()
	await wait(0.4)
	var filled := 0
	for u in GameState.booth:
		if str(u) != "":
			filled += 1
	check(filled == BL.MAX_SLOTS, "every one of the %d spots stocked (%d)" % [BL.MAX_SLOTS, filled])
	check(not b.btn_expand.visible, "no expand plate once the booth is full size")
	await shot("booth_max_filled")
	_check_layout(b, "max")
	print("p7_booth done, failures: ", failures)

## Footprint audit: every piece and tag stays inside its own slot, no tag touches another tag or any
## other piece, no set card touches stock or tags, pieces in a row never overlap (a hanging piece may
## only graze the corner of a top-shelf piece), nothing reaches under the Stockroom drawer.
func _check_layout(b, label: String) -> void:
	var nodes: Array = b.items.values()
	var bad := 0
	var drawer_x: float = b.drawer.position.x
	for n in nodes:
		var fr: Rect2 = BL.slot_rect(n.slot).grow(1.0)
		if not fr.encloses(n.content_rect()):
			bad += 1
			print("  %s: piece %s spills out of slot %d: %s vs %s" % [label, n.inst.id, n.slot, n.content_rect(), fr])
		if not fr.encloses(n.tag_rect()):
			bad += 1
			print("  %s: tag of %s spills out of slot %d" % [label, n.inst.id, n.slot])
		if n.content_rect().end.x > drawer_x or n.tag_rect().end.x > drawer_x:
			bad += 1
			print("  %s: %s reaches under the Stockroom" % [label, n.inst.id])
	for i in nodes.size():
		for j in range(i + 1, nodes.size()):
			var a = nodes[i]
			var c = nodes[j]
			if a.tag_rect().intersects(c.tag_rect()):
				bad += 1
				print("  %s: tags of %s and %s collide" % [label, a.inst.id, c.inst.id])
			if a.tag_rect().intersects(c.content_rect()) or c.tag_rect().intersects(a.content_rect()):
				bad += 1
				print("  %s: a tag sits on a neighbour (%s / %s)" % [label, a.inst.id, c.inst.id])
			var ra: Rect2 = a.content_rect()
			var rc: Rect2 = c.content_rect()
			if ra.intersects(rc):
				var ka := BL.row_of(a.slot)
				var kc := BL.row_of(c.slot)
				var ov := ra.intersection(rc).get_area()
				var smaller := minf(ra.get_area(), rc.get_area())
				var graze := (ka == "peg" and kc == "shelf_top") or (ka == "shelf_top" and kc == "peg")
				if not graze or ov > smaller * 0.12:
					bad += 1
					print("  %s: pieces %s and %s overlap (%.0f px²)" % [label, a.inst.id, c.inst.id, ov])
	var cards: Array = Dress.layout_cards(b.dress)
	for k in cards.size():
		var cr: Rect2 = cards[k].rect
		if cr.end.x > drawer_x:
			bad += 1
			print("  %s: set card under the Stockroom" % label)
		for k2 in range(k + 1, cards.size()):
			if cr.intersects(cards[k2].rect):
				bad += 1
				print("  %s: set cards collide" % label)
		for n in nodes:
			if cr.intersects(n.content_rect()) or cr.intersects(n.tag_rect()):
				bad += 1
				print("  %s: set card '%s' sits on %s" % [label, cards[k].g.name, n.inst.id])
	if b.btn_expand.visible:
		var er := Rect2(b.btn_expand.position, b.btn_expand.size)
		for n in nodes:
			if er.intersects(n.content_rect()) or er.intersects(n.tag_rect()):
				bad += 1
				print("  %s: expand plate covers %s" % [label, n.inst.id])
	check(bad == 0, "%s booth layout: %d pieces, %d set cards, %d collisions" % [label, nodes.size(), cards.size(), bad])
