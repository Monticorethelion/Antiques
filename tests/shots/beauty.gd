extends "res://tools/shot_script_base.gd"
## The booth's look: the hearts card, "How it looks", color tags on the stock and the price sheet, hearts in Dress.

const BL := preload("res://scenes/booth/booth_logic.gd")
const LY := preload("res://scenes/booth/layout.gd")
const STY := preload("res://scenes/booth/booth_style.gd")

func _give(id: String, r: RandomNumberGenerator) -> void:
	var it: Dictionary = ItemDB.make_instance(id, "estate", r)
	it.condition = 85
	it.dirt = 5
	it.authentic = true
	it.paid = 10
	GameState.add_item(it)
	var s := BL.best_free_slot(it)
	if s >= 0:
		GameState.booth[s] = str(it.uid)

func _booth(ids: Array) -> void:
	GameState.load_preset("day1")
	GameState.inventory.clear()
	GameState.booth.clear()
	GameState.flags.erase("layout")
	GameState.flags.erase("stacks")
	GameState.flags["dot_minds_intro"] = true
	BL.ensure_booth()
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for id in ids:
		_give(str(id), r)

func run() -> void:
	for w in [1280, 1560]:
		tree.root.size = Vector2i(w, 720)
		await wait(0.2)
		_booth(["rocking_chair", "hollis_bluebird_teapot", "hollis_bluebird_creamer", "tin_robot", "silk_scarf", "railway_lantern", "copper_jelly_mould", "velvet_tiger", "flip_clock", "teddy_bear", "tin_mouse"])
		await goto("booth")
		await wait(1.2)
		Toast.clear_all(true)
		var b = scene()
		await shot("%d_booth" % w)
		await tap(b.looks_card.get_global_rect().get_center())
		await wait(0.8)
		await shot("%d_looks" % w)
		for m in tree.get_nodes_in_group("patina_modal"):
			m.close("")
		await wait(0.5)
		b.open_panel("stock")
		await wait(0.6)
		await shot("%d_stock" % w)
		b.open_price(str(GameState.booth[1]))
		await wait(0.8)
		await shot("%d_price" % w)
		for m in tree.get_nodes_in_group("patina_modal"):
			m.close({"action": "done", "price": -1})
		await wait(0.5)
		STY.set_style("wall", "teal")
		STY.set_style("rug", "persian")
		STY.set_style("lamps", "bulbs")
		b.open_panel("dress")
		b._on_dressed()
		await wait(0.8)
		await shot("%d_dress" % w)
