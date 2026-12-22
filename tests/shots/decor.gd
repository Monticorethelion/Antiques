extends "res://tools/shot_script_base.gd"
## Every unlockable decoration on show, a few at a time, and the Dress panel's swatches, buying and the news card.

const BL := preload("res://scenes/booth/booth_logic.gd")
const LY := preload("res://scenes/booth/layout.gd")
const STY := preload("res://scenes/booth/booth_style.gd")
const DC := preload("res://scenes/booth/deco.gd")

func run() -> void:
	tree.root.size = Vector2i(1560, 720)
	await wait(0.2)
	GameState.load_preset("midgame")
	GameState.inventory.clear()
	GameState.booth.fill("")
	GameState.flags.erase("layout")
	GameState.flags.erase("stacks")
	GameState.money = 900
	GameState.booth_size = 12
	BL.ensure_booth()
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for id in ["hollis_bluebird_teapot", "hollis_bluebird_creamer", "tin_robot", "silk_scarf", "railway_lantern", "copper_jelly_mould", "flip_clock", "teddy_bear", "tin_mouse", "music_box"]:
		var it: Dictionary = ItemDB.make_instance(id, "estate", r)
		it.condition = 85
		it.dirt = 5
		it.paid = 10
		GameState.add_item(it)
		var s := BL.best_free_slot(it)
		if s >= 0:
			GameState.booth[s] = str(it.uid)
	for f in LY.data().fix:
		LY.data().fix[f]["cloth"] = "linen"
	await goto("booth")
	await wait(1.0)
	for m in tree.get_nodes_in_group("patina_modal"):
		m.close("")
	await wait(0.5)
	Toast.clear_all(true)
	var b = scene()
	b.open_panel("dress")
	var pick := func(k: String, i: int) -> String:
		var l := DC.of_kind(k)
		return str(l[i % l.size()].id)
	var props := DC.of_kind("prop")
	for i in 8:
		for k in ["wall", "floor", "rug", "lamps", "garland", "sign", "edge", "tags"]:
			STY.set_style(k, pick.call(k, i))
		for f in LY.data().fix.keys():
			if str(LY.data().fix[f].kind).begins_with("prop_"):
				LY.remove_fixture(f)
			elif str(LY.data().fix[f].kind) == "table":
				LY.data().fix[f]["cloth"] = pick.call("cloth", i)
		for k in 2:
			LY.add_fixture("prop_" + str(props[(i * 2 + k) % props.size()].id))
		b.dress_panel.section = ["wall", "floor", "rug", "lamps", "garland", "sign", "edge", "tags"][i % 8]
		b.dress_panel.refresh()
		b._on_dressed()
		await wait(0.4)
		await shot("room_%d" % i)
	for i in 3:
		STY.set_style("tags", pick.call("tags", i * 3 + 1))
		b.open_panel("")
		b.stage.lean(0)
		await wait(0.8)
		await shot("tags_%d" % i)
	b.stage.step_back()
	b.open_panel("dress")
	STY.set_style("lamps", "none")
	b.dress_panel.wanted = "wall:gingham"
	STY.preview["wall"] = "gingham"
	b.dress_panel.section = "wall"
	b.dress_panel.refresh()
	b._on_dressed()
	await wait(0.4)
	await shot("buy")
	b.dress_panel.tab = "things"
	b.dress_panel.put_back()
	b.dress_panel.refresh()
	b.dress_panel._scroll.scroll_vertical = 420
	await wait(0.4)
	b.dress_panel._scroll.scroll_vertical = 420
	await wait(0.2)
	await shot("things")
	DC.grant("wall:climbingroses")
	DC.grant("tags:tinstar")
	BL.KF.data().news.append("Word's getting round: you're the one with the toys.")
	b._something_new()
	await wait(0.8)
	await shot("news")
	for m in tree.get_nodes_in_group("patina_modal"):
		m.close("")
	await wait(0.4)
	b.dress_panel._name_it()
	await wait(0.6)
	await shot("sign_name")
