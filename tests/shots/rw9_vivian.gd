extends "res://tools/shot_script_base.gd"
## Rework step 9: Vivian's clock and the ways back from her. At 1280 and 1560 wide:
##   - the hub in the morning: "Word from Dot: Vivian Thorne was seen asking Mabel about the Larkspur
##     creamer. She'll have it in about N days, unless you get there first."
##   - Pellerin's: Vivian's table (the menu: buy / trade / wager / proof), her prices down after she paid out
##   - the dealer's wager: her terms and your stake (cash or stock), Gus's lot under your loupe (the
##     workshop's appraise game), the figure you write down (Gus's four brackets, your notes beside them),
##     the result card between them, and the deal (pay what she paid, now or later)
##   - the trade: Agnes Thorne's sketchbook on her table
##   - proof: told quietly (free) / in front of the gate (Gus hears; her cost, and she's cold about it)
##   - the sketchbook find at the Bellweather cottage's estate sale (and its note card)
##   - the notebook: "Where each piece is" with Vivian's countdown, her asks per piece, the hunt line

const LK := preload("res://autoload/larkspur.gd")
const LC := preload("res://autoload/lark_chains.gd")
const VH := preload("res://autoload/vivian_hunt.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")

func _clean() -> void:
	GameState.load_preset("midgame")
	GameState.money = 4000
	GameState.dot_minding = {}
	GameState.pending_events = []
	GameState.stats["run_id"] = "rw9_shots"
	GameState.autosave_enabled = false
	for it in GameState.inventory.duplicate():
		if LK.is_piece(str(it.id)) or str(it.id) == VH.SKETCHBOOK:
			GameState.inventory.erase(it)
	for i in GameState.booth.size():
		if not GameState.get_item(str(GameState.booth[i])).is_empty():
			continue
		GameState.booth[i] = ""
	GameState.larkspur = {}
	LK.data()
	# the hunt's own beats stay out of the way unless a shot wants them
	for b in ["rw9_sketchbook_dot", "rw9_sketchbook_june", "rw9_dot_window", "rw9_sketchbook_drop"]:
		GameState.flags["beat_" + b] = true
	GameState.market["card_week"] = GameState.week()
	GameState.market["rumour_week"] = GameState.week()

func _choice_open() -> bool:
	return VN._choice != null and VN._choice.visible and not VN._choice._cards.is_empty() and not VN._choice._busy

func _box_idle() -> bool:
	return VN.active and VN._box != null and VN._box.visible and not VN._box.typing

func _last_line() -> String:
	if VN.history.is_empty():
		return ""
	return str(VN.history.back().get("text", ""))

func _pump(until: Callable, max_t := 25.0) -> bool:
	var t := 0.0
	while t < max_t:
		if until.call():
			return true
		if VN.active and not _choice_open() and find_button("Write it up") == null:
			await tap(Vector2(640, 640))
		await wait(0.25)
		t += 0.3
	printerr("pump timed out")
	failures += 1
	return false

func _pick(text: String) -> void:
	await press_button(text)
	await wait(0.4)

## Finish Vivian's table the way a player would ("That's all"), so nothing waits on a choice afterwards.
func _leave_table() -> void:
	await _pump(func(): return (_choice_open() and find_button("That's all") != null) or not VN.active, 25.0)
	if _choice_open() and find_button("That's all") != null:
		await press_button("That's all")
	await _pump(func(): return not VN.active, 20.0)
	await wait(0.4)

func _reveal_up() -> bool:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n is CanvasLayer and "kind" in n and str(n.kind) == "sketchbook":
			return true
	return false

func _drop_vn() -> void:
	VN._hold = 0
	if VN._choice:
		VN._choice.visible = false
	VN.close()
	for n in tree.get_nodes_in_group("patina_modal"):
		n.queue_free()
	await wait(0.5)

## The morning after a sale to a regular: Vivian was seen asking about it (her clock), with a countdown.
func _morning(tag: String) -> void:
	_clean()
	GameState.day = 30
	var cr := GameState.story_give("larkspur_creamer", "estate", 0)
	BL.record_sale("mabel", cr, 300)
	print("%s creamer: next %s at day %d (v_clock %s)" % [tag, str(LK.entry("larkspur_creamer").next), int(LK.entry("larkspur_creamer").next_at), str(LK.entry("larkspur_creamer").get("v_clock"))])
	GameState.minute = 20 * 60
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
	await shot(tag + "_hub_vivian_seen_asking")
	Toast.clear_all(true)

## Vivian holds the cake stand (won in week six) and the teapot; you hold Agnes's sketchbook; Dot told you
## about the window creamer and you've had Larkspur under the loupe.
func _vivian_state(d: int) -> void:
	_clean()
	GameState.day = 40
	GameState.flags.merge({"beat_w6_vivian_june": true, "vivian_has_stand": 1})
	GameState.refresh_story_flags()
	GameState.day = 44
	LK.move("larkspur_teapot", "elsewhere", "vivian", "Someone from the city sold it to Vivian Thorne.")
	GameState.day = d
	LC.tick()
	GameState.flags.merge({"sk_stage": 2, "sk_day": 36, "lk_window_hint": 38, "lk_copy_caught": 1, "p5_met_gus": true})
	VH.give_sketchbook(25)
	GameState.money = 4000
	Toast.clear_all(true)

func _table(tag: String) -> void:
	_vivian_state(52)   # a Wednesday in week 8: her quiet month
	GameState.minute = 9 * 60
	GameState.force_open("auction")
	await goto("venue_auction")
	await _pump(func(): return _choice_open() and find_button("Take her wager") != null, 30.0)
	await wait(1.2)
	await shot(tag + "_vivian_table")
	# the wager: put up the cake stand
	await _pick("Take her wager")
	await _pump(func(): return _choice_open() and find_button("The cake stand") != null, 15.0)
	await wait(0.6)
	await shot(tag + "_wager_pick")
	await _pick("The cake stand")
	await _pump(func(): return _box_idle() and _last_line().contains("I keep your stake"), 25.0)
	await wait(0.6)
	await shot(tag + "_wager_terms")
	await _pump(func(): return _choice_open() and find_button("Stake $") != null, 25.0)
	await wait(0.8)
	await shot(tag + "_wager_stake")
	await _pick("Stake $")
	await _pump(func(): return find_button("Write it up") != null, 25.0)
	await wait(1.2)
	# a slow sweep of the loupe over the lot, like a player would
	for y in [300, 360, 420]:
		await drag(Vector2(470, y), Vector2(800, y + 20), 24)
		await wait(0.4)
	await wait(1.0)
	await shot(tag + "_wager_loupe")
	await press_button("Write it up")
	await _pump(func(): return _choice_open() and find_button(" to $") != null, 25.0)
	await wait(0.8)
	await shot(tag + "_wager_bracket")
	# write down the bracket with Gus's paperwork in it (what a careful look should have told you)
	var rd := VH.wager_read(VH.wager_lot(), {})
	var right := 0
	for i in 4:
		if int(rd.truth) >= int(rd.brackets[i].lo) and int(rd.truth) <= int(rd.brackets[i].hi):
			right = i
			break
	print("%s wager sheet: truth $%d, brackets %s, her $%d" % [tag, int(rd.truth), str(rd.brackets), int(rd.her)])
	await _pick("%s to %s" % [Palette.money_str(int(rd.brackets[right].lo)), Palette.money_str(int(rd.brackets[right].hi))])
	await _pump(func(): return _box_idle() and (_last_line().contains("Closest figure")), 25.0)
	await wait(1.0)
	await shot(tag + "_wager_result")
	await _pump(func(): return (_choice_open() and find_button("Pay her") != null) or (_choice_open() and find_button("Show her Agnes") != null), 25.0)
	if find_button("Pay her") != null:
		await wait(0.6)
		await shot(tag + "_wager_deal")
		await _pick("Pay her")
	print("%s wager: stand %s / %s, money %d, losses %s" % [tag, LK.state("larkspur_cake_stand"), LK.holder("larkspur_cake_stand"), GameState.money, str(GameState.flags.get("v9_wager_losses"))])
	# the trade: Agnes's sketchbook for the teapot (or what's left)
	await _pump(func(): return _choice_open() and find_button("Show her Agnes's sketchbook") != null, 25.0)
	await wait(0.6)
	await shot(tag + "_table_again")
	await _pick("Show her Agnes's sketchbook")
	await _pump(func(): return (_choice_open() and find_button("The teapot") != null) or (_box_idle() and _last_line().contains("green sketchbook")), 15.0)
	if _choice_open() and find_button("The teapot") != null:
		await _pick("The teapot")
	await _pump(func(): return _box_idle() and _last_line().contains("I never thought I'd see her face"), 25.0)
	await wait(0.8)
	await shot(tag + "_trade_sketchbook")
	await _pump(func(): return _choice_open() and find_button("It's hers") != null, 15.0)
	await wait(0.8)
	await shot(tag + "_trade_choice")
	await _pick("It's hers")
	await _pump(func(): return _box_idle() and _last_line().contains("Annoyingly"), 20.0)
	await wait(0.8)
	await shot(tag + "_trade_done")
	print("%s trade: teapot %s, sketchbook stage %d" % [tag, LK.state("larkspur_teapot"), VH.sk_stage()])
	await _leave_table()

## Proof: the window creamer, told quietly (free) or in front of the gate (her cost; she holds the real
## creamer too, and says so).
func _proof(tag: String, public := false) -> void:
	_vivian_state(55)
	if public:
		GameState.day = 50
		LK.move("larkspur_creamer", "elsewhere", "vivian", "Lucia sold it to Vivian Thorne.")
		GameState.day = 55
		LC.tick()
	GameState.flags["v9_wager_week"] = VH.week()
	for it in GameState.inventory.duplicate():
		if str(it.id) == VH.SKETCHBOOK:
			GameState.inventory.erase(it)
	GameState.flags["sk_stage"] = 4
	GameState.minute = 9 * 60
	GameState.force_open("auction")
	await goto("venue_auction")
	await _pump(func(): return _choice_open() and find_button("About the creamer") != null, 30.0)
	await _pick("About the creamer")
	await _pump(func(): return (_choice_open() and find_button("The teapot") != null), 15.0)
	await _pick("The teapot")
	await _pump(func(): return _choice_open() and find_button("somewhere quieter") != null, 20.0)
	await wait(0.8)
	if not public:
		await shot(tag + "_proof_choice")
		await _pick("somewhere quieter")
		await _pump(func(): return _box_idle() and _last_line().contains("Two to a spike"), 25.0)
		await wait(0.8)
		await shot(tag + "_proof_window_creamer")
	else:
		await _pick("later copy")
		await _pump(func(): return _box_idle() and _last_line().contains("Well, I'll be"), 25.0)
		await wait(0.8)
		await shot(tag + "_proof_public_gus")
		await _pump(func(): return _box_idle() and _last_line().contains("Half the gate"), 25.0)
		await wait(0.6)
		await shot(tag + "_proof_public_creamer")
		await _pump(func(): return _choice_open() and find_button("Pay her") != null, 25.0)
		await wait(0.6)
		await shot(tag + "_proof_public_pay")
		await _pick("Pay her")
	await _leave_table()
	print("%s proof (%s): teapot %s, money %d, rel %d" % [tag, "public" if public else "quiet", LK.state("larkspur_teapot"), GameState.money, GameState.rel("vivian")])

## The Bellweather cottage's estate sale: Ruth's box, Agnes Thorne's sketchbook.
func _find(tag: String) -> void:
	_clean()
	GameState.day = 47   # a Friday: the Bellweather cottage
	GameState.minute = 8 * 60 + 30
	GameState.flags.merge({"sk_stage": 2, "sk_day": 40, "p5_met_marisol_estate": true})
	print("%s bellweather today: %s" % [tag, str(VH.bellweather_today())])
	await goto("venue_estate", {"no_travel": true})
	await _pump(func(): return _reveal_up(), 30.0)
	await wait(1.6)
	await shot(tag + "_sketchbook_find")
	await _pump(func(): return _choice_open() and find_button("Twenty-five") != null, 15.0)
	await wait(0.8)
	await shot(tag + "_sketchbook_choice")
	await _pick("Twenty-five")
	await _pump(func(): return _box_idle() and _last_line().contains("After the war"), 15.0)
	await wait(1.0)
	await shot(tag + "_sketchbook_bought")
	print("%s sketchbook: stage %d, in stock %s" % [tag, VH.sk_stage(), str(not VH.sketchbook().is_empty())])
	await _pump(func(): return (_choice_open() and find_button("Stroll in") != null) or not VN.active, 20.0)
	if _choice_open() and find_button("Stroll in") != null:
		await press_button("Stroll in")
	await _pump(func(): return not VN.active, 15.0)
	await wait(0.6)

## The notebook: Vivian's countdown on Mabel's creamer, her asks on the cake stand and the vase you sold.
func _notebook(tag: String) -> void:
	_clean()
	GameState.day = 40
	GameState.flags.merge({"beat_w6_vivian_june": true, "vivian_has_stand": 1})
	GameState.refresh_story_flags()
	GameState.day = 44
	var cr := GameState.story_give("larkspur_creamer", "estate", 0)
	BL.record_sale("mabel", cr, 300)
	GameState.day = 45
	LK.move("larkspur_vase", "elsewhere", "vivian", "test")
	LK.entry("larkspur_vase")["sold_for"] = 1100
	LK.entry("larkspur_vase")["price"] = 1600
	GameState.day = 47
	LC.tick()
	GameState.flags.merge({"sk_stage": 2, "sk_day": 40, "lk_window_hint": 41, "v9_wager_week": VH.week()})
	for id in LK.PIECES:
		print("%s %s: %s | %s" % [tag, id, LK.note_line(id), str(LC.notebook_lines(id))])
	print("%s hunt: %s" % [tag, VH.hunt_line()])
	await goto("notebook")
	await wait(0.6)
	await press_button("Sets")
	await wait(1.4)
	var nb = scene()
	nb.select_set("larkspur")
	await wait(0.5)
	nb.scroll_right(520)
	await wait(0.5)
	await shot(tag + "_notebook_where")
	nb.scroll_right(860)
	await wait(0.5)
	await shot(tag + "_notebook_asks")
	nb.scroll_right(1200)
	await wait(0.5)
	await shot(tag + "_notebook_more")

func run() -> void:
	for w in [1280, 1560]:
		tree.root.size = Vector2i(w, 720)
		await wait(0.3)
		var tag := "%d" % w
		await _morning(tag)
		await _table(tag)
		await _proof(tag)
		await _proof(tag, true)
		await _find(tag)
		await _notebook(tag)
