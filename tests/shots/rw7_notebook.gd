extends "res://tools/shot_script_base.gd"
## Rework step 7: the notebook's Larkspur page reads the registry. Mixed states at 1280 and 1560 wide:
##   sugar bowl yours, creamer with the Reyes family, cake stand with Vivian, teapot rumoured (Benny's
##   Swapline talk, Rosalind's pencil), vase located (unit 31C), plus a variant where pieces were sold
##   (to a booth regular, on Swapline) and one where you hold an unchecked copy of a piece held elsewhere.

const LK := preload("res://autoload/larkspur.gd")

func _mixed() -> void:
	GameState.load_preset("midgame")
	GameState.set_flag("june_creamer_hint", 1)
	GameState.set_flag("beat_ch2_marisol_sale", true)
	GameState.set_flag("reyes_outcome", "kept")
	GameState.set_flag("creamer_left_with_family", 1)
	GameState.set_flag("beat_w6_vivian_june", true)
	GameState.set_flag("vivian_has_stand", 1)
	GameState.set_flag("beat_w7_benny_teapot", true)
	GameState.set_flag("read_rosalind_letter", 1)
	GameState.refresh_story_flags()

func _sold() -> void:
	GameState.load_preset("midgame")
	for id in ["larkspur_creamer", "larkspur_teapot"]:
		GameState.story_give(id, "estate", 0)
	var BL = load("res://scenes/booth/booth_logic.gd")
	for it in GameState.inventory.duplicate():
		if str(it.id) == "larkspur_creamer" and bool(it.authentic):
			BL.record_sale("mabel", it, 520)
		if str(it.id) == "larkspur_teapot" and bool(it.authentic):
			GameState.remove_item(str(it.uid), "swapline:violetfan77")
	# an unchecked copy of the cake stand in your stock, while Vivian has the real one
	GameState.set_flag("vivian_has_stand", 1)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	GameState.add_item(ItemDB.roll_item("estate", r, {"ids": ["larkspur_cake_stand"], "allow_story": true}))
	GameState.refresh_story_flags()

func _page(tag: String) -> void:
	await goto("notebook")
	await wait(0.6)
	await press_button("Sets")
	await wait(1.4)
	var nb = scene()
	nb.select_set("larkspur")
	await wait(0.5)
	await shot(tag + "_top")
	nb.scroll_right(520)
	await wait(0.5)
	await shot(tag + "_where")
	nb.scroll_right(820)
	await wait(0.5)
	await shot(tag + "_where_more")

func run() -> void:
	for w in [1280, 1560]:
		tree.root.size = Vector2i(w, 720)
		await wait(0.3)
		_mixed()
		for id in LK.PIECES:
			print("%d mixed %s: %s / %s / %s" % [w, id, LK.state(id), LK.holder(id), LK.note_line(id)])
		await _page("%d_mixed" % w)
		_sold()
		for id in LK.PIECES:
			print("%d sold %s: %s / %s / %s" % [w, id, LK.state(id), LK.holder(id), LK.note_line(id)])
		await _page("%d_sold" % w)
