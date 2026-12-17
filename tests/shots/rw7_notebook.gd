extends "res://tools/shot_script_base.gd"
## Rework step 7: the notebook's Larkspur page reads the registry. Mixed states at 1280 and 1560 wide:
##   sugar bowl yours, creamer with the Reyes family, cake stand with Vivian, teapot rumoured (Benny's
##   Swapline talk, Rosalind's pencil), vase located (unit 31C), plus a variant where pieces were sold
##   (to a booth regular, on Swapline) and one where you hold an unchecked copy of a piece held elsewhere.
## Round 2: the "real?" state (unchecked pieces in your stock read the same, genuine or copy: pencil
##   "In my stock – real?" and a "?" on the set box instead of a tick), the office ledger board with the
##   same stock, and June's back room showing her honestly ticketed LATER COPY (intro line + item card).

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

## Sugar bowl (the story's, Mine), an unchecked copy teapot while the teapot is only rumoured, and an
## unchecked copy creamer: both read "real?".
func _check() -> void:
	GameState.load_preset("midgame")
	for it in GameState.inventory.duplicate():
		if LK.is_piece(str(it.id)):
			GameState.inventory.erase(it)
	GameState.larkspur = {}
	LK.data()
	GameState.story_give("larkspur_sugar_bowl", "estate", 0)
	GameState.set_flag("beat_w7_benny_teapot", true)
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for id in ["larkspur_teapot", "larkspur_creamer"]:
		var c := ItemDB.roll_item("online", r, {"ids": [id], "allow_story": true})
		c["appraised"] = false
		c["repro_known"] = false
		GameState.add_item(c)
		c["appraised"] = false
	GameState.refresh_story_flags()

func _office(tag: String) -> void:
	GameState.set_flag("office_intro_done")
	await goto("office")
	await wait(0.8)
	VN.close()
	press_button("Ledger")
	await wait(1.0)
	await shot(tag + "_office_ledger")
	for m in tree.get_nodes_in_group("patina_modal"):
		if m.has_method("close"):
			m.close(null)
	await wait(0.4)

func _skip_vn(max_taps := 14) -> void:
	for i in max_taps:
		if not VN.active:
			return
		await advance_dialogue(1, 0.45)

## June's back room on a day it shows a Larkspur LATER COPY (nobody's told the registry she holds one).
func _june(tag: String) -> void:
	GameState.load_preset("midgame")
	GameState.money = 4000
	var AData = load("res://scenes/venues/antique_store/antique_data.gd")
	var day := GameState.day
	for d in range(GameState.day, GameState.day + 120):
		GameState.day = d   # her stock reads today's cycle (June's finds), so look as of that day
		var has := false
		for e in AData.stock(d).back:
			if LK.is_piece(str(e.inst.id)):
				has = true
		if has:
			day = d
			break
	GameState.day = day
	var cyc: int = AData.cycle(day)
	GameState.flags.erase("p6_antique_cycle")
	GameState.flags["p6_antique"] = {"met": true, "backroom": true, "week_told": cyc, "topup_told": day, "find_told": cyc}
	GameState.relationships["june"] = 4
	await goto("venue_antique")
	await wait(1.2)
	await _skip_vn()
	await wait(0.4)
	var s = scene()
	s.busy = false
	s.open_display("back")
	await wait(2.6)
	# past "Mind the step..." (typed out by now) to her line about the Larkspur on the table
	await advance_dialogue(1, 0.4)
	await wait(2.6)
	await shot(tag + "_june_back_intro")
	await _skip_vn()
	await wait(0.6)
	await shot(tag + "_june_back_room")
	s.busy = false
	for e in s.stock.back:
		if LK.is_piece(str(e.inst.id)):
			print("%s June's back room day %d: %s authentic=%s ticket=%s price=%d" % [tag, day, e.inst.id, e.inst.authentic, e.inst.provenance, int(e.price)])
			s._on_item(e, s.view.nodes[e.key])
			break
	await wait(1.0)
	await shot(tag + "_june_copy_ticket")
	await _skip_vn()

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
		await _office("%d_sold" % w)
		_check()
		for id in LK.PIECES:
			print("%d check %s: %s / %s / %s [%s]" % [w, id, LK.state(id), LK.stamp_label(id), LK.note_line(id), LK.note_hand(id)])
		await _page("%d_check" % w)
		await _office("%d_check" % w)
		await _june("%d" % w)
