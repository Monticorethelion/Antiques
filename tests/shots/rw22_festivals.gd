extends "res://tools/shot_script_base.gd"
## Rework step 22: the town's festivals, the free-play year and the small gaps. At 1280 and 1560 wide (RW22_W=1280 /
## 1560 runs one; the shots need SHOT_WALL=1200 for both):
## - the hub: the festival flyer the day before (TOMORROW) and on the day (TODAY, the morning's line), clear of the
##   map's pins and chips
## - Porch Sale Saturday (the day before rent): the confirm and the card with the rent line, a line of the scene, the
##   five tables (one bought; the good table marked; picks that would touch the rent greyed), the scene's end
## - r2, missing rent ends the game: Dot's rent card the morning before rent night, the planner's red line, rent night
##   with the till short (the lock-up warning, the evening summary, the FINAL NOTICE, Dot's scene, the end card with
##   Start over / Back to rent day), then Back to rent day
## - the Harvest Social: the raffle card with a prize chosen; the Candle Boats table with two pieces and Hazel
## - the free-play year: Dot's list (the improvements), one paid for; the year's end at the diner and its ledger
## - the small gaps: Gus's People page (the tier clear of his role), the Larkspur page's charger trail

const FS := preload("res://scenes/hub/festivals.gd")
const YE := preload("res://scenes/hub/year_end.gd")
const SE := preload("res://scenes/hub/season_end.gd")
const FC := preload("res://scenes/hub/festival_card.gd")
const YC := preload("res://scenes/hub/year_card.gd")
const RB := preload("res://autoload/riverbank.gd")
const HS := preload("res://autoload/society.gd")
const HW := preload("res://autoload/hartwells.gd")
const MS := preload("res://autoload/mall_standing.gd")
const MT := preload("res://scenes/hub/market_trends.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const RW := preload("res://scenes/hub/rent_warning.gd")

var W := 1280
var _line := ""

func _on_line(_who: String, text: String) -> void:
	_line = text

func _setup(d: int, hh := 8) -> void:
	tree.root.size = Vector2i(W, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.autosave_enabled = false
	GameState.day = d
	GameState.minute = hh * 60
	GameState.money = 16000
	GameState.foot_traffic = {}
	GameState.pending_events = []
	GameState.set_flag("dot_offer_seen", true)
	GameState.set_flag("ws_intro_done")
	for bt in SD.beats():
		GameState.set_flag("beat_" + str(bt.id), true)
	GameState.market = {"seed": 20261219}
	MT.mark_card_seen()
	MT.mark_rumour_seen()
	GameState.stats["run_id"] = "rw22_shots"
	GameState.society = {}
	HS.open_now()
	HS.data()["intro"] = 40
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false
		fc._queue.clear()
	Toast.clear_all(true)
	if not VN.line_shown.is_connected(_on_line):
		VN.line_shown.connect(_on_line)

func _add(id: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var it := ItemDB.make_instance(id, "estate", rng)
	it["authentic"] = true
	it["condition"] = 90
	it["dirt"] = 5
	GameState.add_item(it)
	return it

func _choice_open() -> bool:
	return VN._choice != null and VN._choice.visible and not VN._choice._cards.is_empty() and not VN._choice._busy

func _modal(script: Script) -> Node:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == script:
			return n
	return null

## Tap the VN on until `until` holds (a choice takes its first card).
func _pump(until: Callable, max_t := 40.0) -> bool:
	var t := 0.0
	while t < max_t:
		if until.call():
			return true
		if _choice_open():
			VN._choice._on_pick(0)
		elif VN.active:
			await tap(Vector2(W * 0.5, 640))
		await wait(0.25)
		t += 0.3
	printerr("pump timed out")
	return false

func _settle_text() -> void:
	for i in 40:
		if VN._box == null or not VN._box.typing:
			break
		await wait(0.1)
	await wait(0.3)

func _hub_clear() -> void:
	# the morning's own cards (a trend, a toast) out of the way
	# (a morning's scene can start a second or two after the hub: wait for three quiet looks in a row)
	var quiet := 0
	for i in 60:
		if VN.active:
			quiet = 0
			await _pump(func(): return not VN.active, 20.0)
		var dismissed := false
		for lbl in ["Good to know", "Got it", "Not now", "Lovely"]:
			if find_button(lbl):
				await press_button(lbl)
				dismissed = true
				await wait(0.4)
		var h = scene()
		var busy: bool = h != null and "busy" in h and bool(h.busy)
		if dismissed or VN.active or busy:
			quiet = 0
		else:
			quiet += 1
			if quiet >= 3:
				break
		await wait(0.6)
	await wait(0.4)

func _in_screen(c: Control, what: String) -> void:
	var r := c.get_global_rect()
	check(r.position.x >= 0 and r.position.y >= 0 and r.end.x <= W and r.end.y <= 720, "%d %s on screen (%s)" % [W, what, str(r)])

func _flyer_clear(h) -> void:
	var fr: Rect2 = h.fest_flyer.get_global_rect()
	_in_screen(h.fest_flyer, "the flyer")
	for nm in ["trend_chip", "standing_chip", "around_chip"]:
		if nm in h and h.get(nm) is Control and h.get(nm).visible:
			check(not fr.intersects(h.get(nm).get_global_rect()), "%d the flyer clear of the %s" % [W, nm])
	# the map's pins (their buttons): none under the flyer
	var hits := []
	for b in _buttons(h.map_root):
		if b.is_visible_in_tree() and fr.intersects(b.get_global_rect()):
			hits.append(b.name)
	check(hits.is_empty(), "%d the flyer covers no pin (%s)" % [W, str(hits)])

func _buttons(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is BaseButton:
			out.append(c)
		out.append_array(_buttons(c))
	return out

## Hub on day `d` at `hh`, tap the flyer, Go, play the scene to the card; shot what's on the way.
func _festival(k: String, d: int, hh: int, tag: String, pick_n: int, money := 16000) -> void:
	await _setup(d, hh)
	GameState.money = money
	if k == "boats":
		_add("souvenir_mug")
		_add("railway_lantern")
		_add("postcard_falls")
	if k == "social":
		_add("mantel_clock")
	await goto("hub")
	await wait(1.0)
	await _hub_clear()
	var h = scene()
	check(h.fest_flyer.visible, "%d %s: the flyer's up" % [W, k])
	await shot("rw22_%d_%s_hub" % [W, tag])
	h.fest_flyer.go.emit()
	await wait(0.8)
	await shot("rw22_%d_%s_confirm" % [W, tag])
	await press_button("Go")
	await wait(2.0)
	# a line or two into the scene
	await _pump(func(): return VN.active and VN._box != null, 10.0)
	for i in 3:
		await tap(Vector2(W * 0.5, 640))
		await wait(0.5)
	await _settle_text()
	await shot("rw22_%d_%s_scene" % [W, tag])
	var ok := await _pump(func(): return _modal(FC) != null, 60.0)
	check(ok, "%d %s: the festival's card" % [W, k])
	await wait(0.8)
	var m = _modal(FC)
	if m == null:
		return
	await shot("rw22_%d_%s_card" % [W, tag])
	for i in mini(pick_n, m._tiles.size()):
		m._tiles[i].pressed.emit()
		await wait(0.3)
	await wait(0.4)
	await shot("rw22_%d_%s_card_picked" % [W, tag])
	m._go.pressed.emit()
	await wait(1.0)
	await _pump(func(): return VN.active, 6.0)
	for i in 2:
		await tap(Vector2(W * 0.5, 640))
		await wait(0.5)
	await _settle_text()
	await shot("rw22_%d_%s_end" % [W, tag])
	await _pump(func(): return not VN.active, 40.0)
	await wait(1.2)
	await shot("rw22_%d_%s_after" % [W, tag])
	check(FS.went(k, FS.year_of(d, k)), "%d %s: attended" % [W, k])

func _flyer_days() -> void:
	await _setup(19, 8)
	await goto("hub")
	await wait(1.0)
	await _hub_clear()
	var h = scene()
	check(h.fest_flyer.visible, "%d the day before: the flyer's up" % W)
	_flyer_clear(h)
	await shot("rw22_%d_flyer_tomorrow" % W)
	await _setup(59, 8)
	await goto("hub")
	await wait(1.0)
	await _hub_clear()
	check(not scene().fest_flyer.visible, "%d three days out: no flyer" % W)

## r2: missing rent ends the game. The morning before rent night with the till short, then rent night itself.
func _rent() -> void:
	await _setup(27, 9)
	GameState.money = 180
	GameState.stats["run_id"] = "rw22_rent_%d" % W
	await goto("hub")
	var ok := await _pump(func(): return _modal(RW) != null, 30.0)
	check(ok, "%d the morning before rent night, till short: Dot's rent card" % W)
	await wait(0.8)
	await shot("rw22_%d_rent_warning_card" % W)
	if find_button("I'll find it"):
		await press_button("I'll find it")
	await wait(0.8)
	await _hub_clear()
	var h = scene()
	var pc: Array = h.planner.pace_text()
	check(str(pc[0]).contains("short right now"), "%d the planner's red rent line (%s)" % [W, str(pc[0])])
	await shot("rw22_%d_rent_planner" % W)
	# rent night: the morning's save is the rent day's (what Back to rent day loads)
	await _setup(28, 15)
	GameState.money = 180
	GameState.stats["run_id"] = "rw22_rent_%d" % W
	GameState.flags["rent_warn_28"] = 1
	GameState.save_game(GameState.RENT_DAY_SLOT)
	GameState.save_game(GameState.MORNING_SLOT)
	GameState.save_game(0)
	await goto("hub")
	await wait(1.0)
	await _hub_clear()
	await press_button("End day")
	await wait(0.8)
	check(find_button("Lock up anyway") != null, "%d rent night, short: the lock-up warning" % W)
	await shot("rw22_%d_rent_lockup_warning" % W)
	await press_button("Lock up anyway")
	await wait(1.0)
	await shot("rw22_%d_rent_evening_summary" % W)
	await press_button("Lock up & sleep")
	await wait(3.2)
	await shot("rw22_%d_rent_final_notice" % W)
	ok = await _pump(func(): return VN.active and VN._box != null and "lease ends" in _line, 40.0)
	await _settle_text()
	await shot("rw22_%d_rent_gameover_scene" % W)
	ok = await _pump(func(): return find_button("Start over") != null, 60.0)
	check(ok, "%d the end card" % W)
	await wait(1.6)
	check(find_button("Back to rent day") != null, "%d the end card offers Back to rent day" % W)
	await shot("rw22_%d_rent_end_card" % W)
	await press_button("Back to rent day")
	await wait(2.0)
	await _pump(func(): return GameState.day == 28 and scene() != null and scene().name.to_lower().contains("hub") and not VN.active, 30.0)
	await wait(1.0)
	check(GameState.day == 28 and GameState.flag("game_over") != true, "%d back to rent day: day %d, still trading" % [W, GameState.day])
	await shot("rw22_%d_rent_back_to_rent_day" % W)

func _year() -> void:
	await _setup(85, 8)
	# a coherent ledger: the season's sales, then a year's worth on top (r2 #11: "$58,000 · 0 pieces" with a best
	# sale of $160 read as a broken fixture)
	GameState.stats["sold_total"] = 61000
	GameState.stats["sold_count"] = 412
	GameState.stats["best_sale"] = 2400
	GameState.stats["best_sale_name"] = "Walnut Tall-Case Clock"
	GameState.stats["fs_went"] = 3
	SE.continue_year()
	GameState.day = 86
	GameState.minute = 480
	GameState.money = 16000
	check(YE.due() == "list", "%d day 86: Dot's list is due" % W)
	await goto("hub")
	var ok := await _pump(func(): return _modal(YC) != null, 60.0)
	check(ok, "%d Dot's list" % W)
	await wait(0.8)
	await shot("rw22_%d_year_list" % W)
	if ok and find_button("Pay for it"):
		await press_button("Pay for it")
		await wait(0.8)
		await shot("rw22_%d_year_list_confirm" % W)
		await press_button("Pay $")
		await wait(0.8)
		await shot("rw22_%d_year_list_paid" % W)
	if find_button("Back to the Nest"):
		await press_button("Back to the Nest")
	await wait(1.0)
	await _hub_clear()
	# the end of the free-play year: breakfast at the diner, the ledger
	GameState.day = 169
	GameState.minute = 480
	GameState.stats["sold_total"] = 61000 + 58000
	GameState.stats["sold_count"] = 412 + 236
	GameState.stats["best_sale"] = 3150
	GameState.stats["best_sale_name"] = "Larkspur Pottery Charger"
	GameState.stats["fs_went"] = 3 + 2
	check(YE.due() == "end", "%d day 169: the year's end is due" % W)
	await goto("notebook", {"tab": "people", "person": "dot"})
	await goto("hub")
	ok = await _pump(func(): return VN.active and VN._box != null, 20.0)
	await wait(1.5)
	for i in 2:
		await tap(Vector2(W * 0.5, 640))
		await wait(0.5)
	await _settle_text()
	await shot("rw22_%d_year_end_scene" % W)
	ok = await _pump(func(): return _modal(YC) != null, 60.0)
	check(ok, "%d the year's ledger" % W)
	await wait(0.8)
	await shot("rw22_%d_year_end_card" % W)
	if find_button("Back to the Nest"):
		await press_button("Back to the Nest")
	await wait(1.0)

func _gaps() -> void:
	await _setup(70, 9)
	GameState.add_rel("gus", 6, "shot")
	GameState.set_flag("p5_met_gus", true)
	await goto("notebook", {"tab": "people", "person": "gus"})
	await wait(1.2)
	await shot("rw22_%d_people_gus" % W)
	GameState.riverbank = {}
	RB.open_now()
	RB.cg()["stage"] = 3
	(RB.cg()["frags"] as Array).append({"d": 60, "chip": false})
	(RB.cg()["frags"] as Array).append({"d": 62, "chip": false})
	await goto("notebook", {"tab": "sets", "set": "larkspur"})
	await wait(1.2)
	var nb = scene()
	if nb.has_method("select_set"):
		nb.select_set("larkspur")
		await wait(0.6)
	nb.scroll_right(900)
	await wait(0.6)
	await shot("rw22_%d_notebook_charger" % W)

func run() -> void:
	var widths := [1280, 1560]
	if OS.get_environment("RW22_W") != "":
		widths = [int(OS.get_environment("RW22_W"))]
	for w in widths:
		W = w
		await _flyer_days()
		await _rent()
		await _festival("porch", 20, 9, "porch", 3, 450)
		await _festival("social", 62, 13, "social", 1)
		await _festival("boats", 69, 17, "boats", 2)
		await _year()
		await _gaps()
