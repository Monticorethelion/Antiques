extends "res://tools/shot_script_base.gd"
## Stacks (scenes/booth/stacks.gd): every look side by side, a booth with stacks on the shelves, the stack
## sheet in both ways of selling, dragging the top piece off, and the haggle over a whole set.

const BL := preload("res://scenes/booth/booth_logic.gd")
const ST := preload("res://scenes/booth/stacks.gd")
const StackArt := preload("res://scenes/booth/stack_art.gd")

var r := RandomNumberGenerator.new()

func _give(id: String, cond := 88, dirt := 6) -> String:
	var inst: Dictionary = ItemDB.make_instance(id, "estate", r)
	inst.condition = cond
	inst.dirt = dirt
	inst.authentic = true
	inst.paid = maxi(2, int(ItemDB.market_value(inst) * 0.45))
	GameState.add_item(inst)
	return str(inst.uid)

func _sheet(list: Array, per: int, cell: float, name: String) -> void:
	var bg := ColorRect.new()
	bg.color = Color("#d9c7a4")
	bg.size = Vector2(1600, 720)
	bg.z_index = 100
	tree.root.add_child(bg)
	for k in list.size():
		var ids: Array = list[k]
		var insts := ids.map(func(i): return {"id": i, "uid": "x%s" % i, "condition": 95, "dirt": 0})
		var c: Control = StackArt.fit(insts, cell - 14) if ids.size() > 1 else BL.art(insts[0], cell - 14, 256)
		c.position = Vector2(k % per * cell + 7, int(k / float(per)) * cell + 7)
		bg.add_child(c)
	await frames(4)
	await shot(name)
	bg.queue_free()

func run() -> void:
	r.seed = 5
	GameState.load_preset("midgame")
	var looks: Array = []
	for gid in ST.groups():
		var g: Dictionary = ST.groups()[gid]
		var ids: Array = []
		for k in int(g.max):
			ids.append(g.items[0] if str(g.kind) == "same" else g.items[k % (g.items as Array).size()])
		looks.append(ids)
	looks.append(["harvest_bowl_yellow", "harvest_bowl_red"])
	looks.append(["hollis_bluebird_saucer", "hollis_bluebird_saucer"])
	await _sheet(looks, 7, 180.0, "looks")
	var added: Array = []
	for id in ItemDB.defs:
		if int(ItemDB.defs[id].get("added", 0)) == 22:
			added.append([id])
	await _sheet(added.slice(0, 40), 10, 128.0, "new_items_a")
	await _sheet(added.slice(40), 10, 128.0, "new_items_b")

	for i in GameState.booth.size():
		GameState.booth[i] = ""
	GameState.booth_size = 14
	BL.ensure_booth()
	var want := [["hollis_bluebird_saucer", "hollis_bluebird_teacup"], ["harvest_bowl_yellow", "harvest_bowl_green", "harvest_bowl_red", "harvest_bowl_blue"],
		["hollis_bluebird_saucer", "hollis_bluebird_saucer", "hollis_bluebird_saucer", "hollis_bluebird_saucer"],
		["harrowgate_table_large", "harrowgate_table_middle", "harrowgate_table_small"],
		["dovecote_hatbox_large", "dovecote_hatbox_medium", "dovecote_hatbox_small"], ["merriweather_vol1", "merriweather_vol2", "merriweather_vol3"],
		["river_valley_locomotive", "river_valley_tender", "river_valley_coach", "river_valley_caboose"], ["lpw_bowl", "lpw_bowl", "lpw_bowl"],
		["alphabet_block", "alphabet_block", "alphabet_block"], ["felt_fedora", "felt_fedora"]]
	var slots := {}
	for ids in want:
		var s := -1
		for k in ids.size():
			var u := _give(ids[k], 70 + (k * 9) % 28, k * 8)
			if k == 0:
				s = BL.best_free_slot(GameState.get_item(u))
				if s < 0:
					print("no slot for ", ids[0])
					break
				GameState.booth[s] = u
				slots[ids[0] + str(ids.size())] = s
			else:
				ST.add(s, u)
	var bowls := int(slots["harvest_bowl_yellow4"])
	ST.set_whole(bowls, true)
	for x in ST.uids_at(int(slots["hollis_bluebird_saucer4"])):
		GameState.get_item(x)["shelved_day"] = GameState.day - 9
	await goto("booth")
	await wait(0.8)
	await shot("booth")
	var b = scene()
	b._open_stack(bowls)
	await wait(0.7)
	await shot("sheet_set")
	await press_button("Sell one at a time")
	await wait(0.3)
	await shot("sheet_single")
	await press_button("Sell as a set only")
	await press_button("Done")
	await wait(0.6)
	b._open_stack(int(slots["hollis_bluebird_saucer4"]))
	await wait(0.7)
	await shot("sheet_saucers")
	await press_button("Done")
	await wait(0.6)
	# six in a stack on a wide phone
	for k in 2:
		ST.add(int(slots["hollis_bluebird_saucer4"]), _give("hollis_bluebird_saucer"))
	b.open_panel("stock")
	await wait(0.6)
	var from: Vector2 = b.stage.slot_screen_rect(bowls).get_center()
	b._on_down(from)
	b._on_move(from + Vector2(40, 20), Vector2(40, 20))
	b._on_move(from + Vector2(140, 40), Vector2(100, 20))
	await wait(0.3)
	await shot("drag_whole")
	b._on_up(from)
	await frames(2)
	b._open_stack(int(slots["hollis_bluebird_saucer4"]))
	await wait(0.7)
	await shot("sheet_six")
	await press_button("Done")
	await wait(0.6)
	var face: Dictionary = GameState.get_item(str(GameState.booth[bowls]))
	var hv = load("res://scenes/booth/haggle_view.gd").new()
	hv.setup("mabel", face, BL.neg_start("mabel", face, 70, r), 3)
	b.add_child(hv)
	await wait(2.5)
	await shot("haggle_set")
	hv.queue_free()
	VN.finish()
	await wait(0.4)
	# a loose saucer selected: the stack it would go on lights up, dropped by finger
	DisplayServer.window_set_size(Vector2i(1560, 720))
	tree.root.size = Vector2i(1560, 720)
	await goto("booth")
	await wait(0.8)
	b = scene()
	await shot("booth_1560")
	var cup: String = str(GameState.booth[int(slots["hollis_bluebird_saucer2"])])
	b.show_piece(cup)
	await wait(0.6)
	b.open_panel("stock")
	await wait(0.6)
	var at: Vector2 = b.stage.slot_screen_rect(int(slots["hollis_bluebird_saucer2"])).get_center()
	b._on_down(at)
	b._on_move(at + Vector2(40, 20), Vector2(40, 20))
	b._on_move(at + Vector2(140, 60), Vector2(100, 40))
	await wait(0.3)
	await shot("drag_cup")
	b._on_up(at)
	await frames(2)
	b.open_price(cup)
	await wait(0.7)
	await shot("sheet_pair_1560")
