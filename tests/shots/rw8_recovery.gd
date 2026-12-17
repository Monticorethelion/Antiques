extends "res://tools/shot_script_base.gd"
## Rework step 8: holder chains. At 1280 and 1560 wide:
##   - the booth: Mabel, who bought the Larkspur creamer from you, comes by during a shift and offers it
##     back (VN line + pinned card with her price, "Buy it back" / "Not today"), then the buy-back
##   - the notebook's "Where each piece is": last known holder, the next-hop hint (heard, or "who'd know")
##     and the way back with its price, for pieces with a customer, June, the city buyer, Vivian, the
##     Panama hat
##   - June's back room with the genuine piece she holds (a chain brought it to her), at the chain price
## Round 2 (critic fixes):
##   - the hub in the morning: the night's news of a move ("Word from Dot: Mabel sold the Larkspur
##     creamer to Vivian Thorne.") and of a piece about to move ("...any day now")
##   - the notebook's rough clock ("any day now", "another week or so") under each holder
##   - June's ticket on her held piece: "Ticket stands" instead of Haggle, her note on why it's over her
##     estimate, and her answer when you press it
##   - Pellerin's: the once-a-week "Vivian's table" topic, then her offer card

const LK := preload("res://autoload/larkspur.gd")
const LC := preload("res://autoload/lark_chains.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")

var b = null

func _clean() -> void:
	GameState.load_preset("midgame")
	GameState.money = 4000
	GameState.dot_minding = {}
	GameState.pending_events = []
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
	# the notebook's clock: Mabel could let the creamer go any day now
	GameState.day = int(LK.entry("larkspur_creamer").next_at) - 2
	GameState.relationships["june"] = 4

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
	# "Ticket stands": June won't haggle over Rosalind's set, and says why
	if await press_button("Ticket stands"):
		await _pump(func(): return _box_idle(), 10.0)
		await wait(0.8)
		await shot(tag + "_june_ticket_stands")
	await _skip_vn()
	await wait(0.6)
	for n in tree.get_nodes_in_group("patina_modal"):
		n.queue_free()
	VN.close()
	await wait(0.4)

## The morning after a move: the creamer Mabel had went to Vivian overnight, and the teapot Hank has is
## about to move. GameState.end_day queues the news; the hub shows it.
func _news(tag: String) -> void:
	_clean()
	GameState.day = 30
	var cr := GameState.story_give("larkspur_creamer", "estate", 0)
	BL.record_sale("mabel", cr, 300)
	var tp := GameState.story_give("larkspur_teapot", "estate", 0)
	BL.record_sale("hank", tp, 520)
	var at := int(LK.entry("larkspur_creamer").next_at)
	LK.entry("larkspur_teapot")["next_at"] = at + 2
	GameState.day = at - 1
	GameState.minute = 17 * 60
	GameState.autosave_enabled = false
	GameState.end_day()
	print("%s news: %s" % [tag, str(GameState.pending_events)])
	GameState.market["card_week"] = GameState.week()
	GameState.market["rumour_week"] = GameState.week()
	Router.goto("hub")
	await Router.scene_changed
	var h = scene()
	if h and "skip_call" in h:
		h.skip_call = true
	await _pump(func(): return not VN.active and not tree.get_nodes_in_group(Toast.GROUP).is_empty(), 25.0)
	await wait(1.6)
	await shot(tag + "_hub_morning_news")
	Toast.clear_all(true)

## Pellerin's on a sale day with Vivian holding the cake stand: the "Vivian's table" topic, then her card.
func _vivian(tag: String) -> void:
	_clean()
	GameState.money = 4000
	GameState.set_flag("p5_met_gus")
	GameState.minute = 9 * 60
	LK.move("larkspur_cake_stand", "elsewhere", "vivian", "test")
	GameState.force_open("auction")
	await goto("venue_auction")
	# rw9: her table is a menu now (buy / trade / wager / ...); "See what's for sale" is the buy-back
	await _pump(func(): return _choice_open() and find_button("See what's for sale") != null, 30.0)
	await wait(1.0)
	await shot(tag + "_vivian_table_topic")
	await press_button("See what's for sale")
	await _pump(func(): return _choice_open() and find_button("Not today") != null and find_button("Buy it back") != null, 25.0)
	await wait(1.2)
	await shot(tag + "_vivian_table_offer")
	await press_button("Not today")
	await _pump(func(): return (_choice_open() and find_button("That's all") != null) or not VN.active, 20.0)
	if _choice_open() and find_button("That's all") != null:
		await press_button("That's all")
	await _pump(func(): return not VN.active, 20.0)
	await wait(0.4)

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
		await _news("%d" % w)
		await _vivian("%d" % w)
