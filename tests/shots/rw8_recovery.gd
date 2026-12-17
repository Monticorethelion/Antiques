extends "res://tools/shot_script_base.gd"
## Rework step 8: holder chains. At 1280 and 1560 wide:
##   - the booth: Mabel, who bought the Larkspur creamer from you, comes by during a shift and offers it
##     back (VN line + pinned card with her price, "Buy it back" / "Not today"), then the buy-back
##   - the notebook's "Where each piece is": last known holder, the next-hop hint (heard, or "who'd know")
##     and the way back with its price, for pieces with a customer, June, the city buyer, Vivian, the
##     Panama hat
##   - June's back room with the genuine piece she holds (a chain brought it to her), at the chain price

const LK := preload("res://autoload/larkspur.gd")
const LC := preload("res://autoload/lark_chains.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")

var b = null

func _clean() -> void:
	GameState.load_preset("midgame")
	GameState.money = 4000
	GameState.stats["run_id"] = "rw8_shots"
	for it in GameState.inventory.duplicate():
		if LK.is_piece(str(it.id)):
			GameState.inventory.erase(it)
	for i in GameState.booth.size():
		if not GameState.get_item(str(GameState.booth[i])).is_empty():
			continue
		GameState.booth[i] = ""
	GameState.larkspur = {}
	LK.data()

func _choice_open() -> bool:
	return VN._choice != null and VN._choice.visible and not VN._choice._cards.is_empty() and not VN._choice._busy

func _pump(until: Callable, max_t := 25.0) -> bool:
	var t := 0.0
	while t < max_t:
		if until.call():
			return true
		if VN.active and not _choice_open():
			await tap(Vector2(640, 640))
		await wait(0.25)
		t += 0.3
	printerr("pump timed out")
	return false

func _box_idle() -> bool:
	return VN.active and VN._box != null and VN._box.visible and not VN._box.typing

func _booth(tag: String) -> void:
	_clean()
	var inst := GameState.story_give("larkspur_creamer", "estate", 0)
	BL.record_sale("mabel", inst, 300)
	print("%s creamer: %s, price %d, route %s" % [tag, LK.holder("larkspur_creamer"), int(LK.entry("larkspur_creamer").price), str(LC.route("larkspur_creamer"))])
	GameState.minute = 660
	GameState.set_flag("dot_offer_seen", true)
	await goto("booth")
	await wait(0.8)
	VN.close()
	b = scene()
	b.rng.seed = 5
	b.forced_picks.clear()
	b.start_shift(["mabel"])
	# past the open sign and her greeting to the offer
	await _pump(func(): return _choice_open(), 25.0)
	await wait(1.2)
	await shot(tag + "_booth_offer")
	VN._choice._on_pick(0)
	await _pump(func(): return _box_idle() and LK.state("larkspur_creamer") == "yours", 15.0)
	await wait(0.8)
	await shot(tag + "_booth_bought_back")
	print("%s after: %s / %s, money %d" % [tag, LK.state("larkspur_creamer"), LK.holder("larkspur_creamer"), GameState.money])
	# the rest of her visit isn't this shot's business: drop the conversation and leave the booth
	VN._hold = 0
	if VN._choice:
		VN._choice.visible = false
	VN.close()
	await wait(0.6)

## Pieces spread along their chains: the creamer with Mabel (heard: Vivian's asked), the sugar bowl with
## June (moved on from an unnamed sale), the teapot with the city buyer (via a Swapline buyer, heard), the
## cake stand with Vivian, the vase with the Panama hat after Unit 31C.
func _spread() -> void:
	_clean()
	GameState.day = 30
	var cr := GameState.story_give("larkspur_creamer", "estate", 0)
	BL.record_sale("mabel", cr, 300)
	LC.hear("larkspur_creamer")
	var sb := GameState.story_give("larkspur_sugar_bowl", "estate", 0)
	GameState.remove_item(str(sb.uid))
	var tp := GameState.story_give("larkspur_teapot", "online", 0)
	GameState.remove_item(str(tp.uid), "swapline:violetfan77")
	GameState.set_flag("vivian_has_stand", 1)
	GameState.set_flag("beat_w6_vivian_june", true)
	GameState.refresh_story_flags()
	for d in range(30, 41):
		GameState.day = d
		LC.tick()
	LC.hear_at("benny")
	LK.move("larkspur_vase", "elsewhere", "panama_dealer", "Unit 31C went to the man in the Panama hat.")
	GameState.refresh_story_flags()

func _page(tag: String) -> void:
	await goto("notebook")
	await wait(0.6)
	await press_button("Sets")
	await wait(1.4)
	var nb = scene()
	nb.select_set("larkspur")
	await wait(0.5)
	nb.scroll_right(520)
	await wait(0.5)
	await shot(tag + "_where")
	nb.scroll_right(820)
	await wait(0.5)
	await shot(tag + "_where_more")

func _skip_vn(max_taps := 14) -> void:
	for i in max_taps:
		if not VN.active:
			return
		if _choice_open():
			VN._choice._on_pick(VN._choice._cards.size() - 1)
			await wait(0.6)
			continue
		await advance_dialogue(1, 0.45)

func _june(tag: String) -> void:
	var day := GameState.day
	var AData = load("res://scenes/venues/antique_store/antique_data.gd")
	var cyc: int = AData.cycle(day)
	GameState.flags.erase("p6_antique_cycle")
	GameState.flags["p6_antique"] = {"met": true, "backroom": true, "week_told": cyc, "topup_told": day, "find_told": cyc}
	GameState.relationships["june"] = 4
	GameState.minute = 660
	await goto("venue_antique")
	await wait(1.2)
	await _skip_vn()
	await wait(0.4)
	var s = scene()
	s.busy = false
	s.open_display("back")
	await wait(2.6)
	await _skip_vn()
	await wait(0.6)
	await shot(tag + "_june_back_room")
	s.busy = false
	for e in s.stock.back:
		if LK.is_piece(str(e.inst.id)):
			print("%s June's back room: %s authentic=%s price=%d route price=%d" % [tag, e.inst.id, e.inst.authentic, int(e.price), int(LC.route(str(e.inst.id)).get("price", 0))])
			s._on_item(e, s.view.nodes[e.key])
			break
	await wait(1.0)
	await shot(tag + "_june_ticket")
	await _skip_vn()

func run() -> void:
	for w in [1280, 1560]:
		tree.root.size = Vector2i(w, 720)
		await wait(0.3)
		await _booth("%d" % w)
		_spread()
		for id in LK.PIECES:
			print("%d %s: %s | %s" % [w, id, LK.note_line(id), " | ".join(LC.notebook_lines(id))])
		await _page("%d" % w)
		await _june("%d" % w)
