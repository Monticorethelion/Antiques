extends "res://tools/shot_script_base.gd"
## Rework step 18: regulars become friends. At 1280 and 1560 wide (RW18_W=1280 / 1560 runs one):
## - the booth: Mabel's first beat (on first-name terms), her second (her story, then her personal request
##   pinned with the card and the choice), her third when you bring the Bluebird teapot (a friend);
##   Hank bringing a piece (card + choice); Kenji's standing order (card + choice)
## Round 2: Mabel's handed a copy of the teapot first (her line, no sale), the real one on a later visit;
##   Kenji's standing order catches a copy in your stockroom; Walt (an old save: he'd already bought a
##   music box) remembers it in his beat 2 and is a friend then and there; Theo's new first beat
## - the notebook's People tab: the Regulars section under the friends; Mabel's page (a friend, perk in
##   ink); Walt's page (Friendly, his request open, perk in pencil)
## Weekly market cards are marked seen so only this step's things show.

const BL := preload("res://scenes/booth/booth_logic.gd")
const RG := preload("res://autoload/regulars.gd")
const MT := preload("res://scenes/hub/market_trends.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const CH := preload("res://autoload/chapters.gd")

var W := 1280
var b = null
var _line := ""

func _on_line(_who: String, text: String) -> void:
	_line = text

func _setup() -> void:
	tree.root.size = Vector2i(W, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.day = 40
	GameState.minute = 600
	GameState.money = 4000
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.pending_events = []
	GameState.set_flag("dot_offer_seen", true)
	GameState.perks.erase("people_person")
	for bt in SD.beats():
		GameState.set_flag("beat_" + str(bt.id), true)
	GameState.market = {"seed": 20261217}
	MT.mark_card_seen()
	MT.mark_rumour_seen()
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false
	Toast.clear_all(true)
	if not VN.line_shown.is_connected(_on_line):
		VN.line_shown.connect(_on_line)

func _give(id: String, cond := 90, dirt := 4, ask := 0) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = id.hash()
	var inst: Dictionary = ItemDB.make_instance(id, "estate", r)
	inst.condition = cond
	inst.dirt = dirt
	inst.authentic = true
	inst.paid = maxi(2, int(ItemDB.market_value(inst) * 0.45))
	inst.ask_price = ask
	GameState.add_item(inst)
	return inst

func _stage() -> void:
	for i in GameState.booth.size():
		GameState.booth[i] = ""
	var keep := 0
	for it in GameState.inventory:
		if keep >= 8 or BL.is_listed(str(it.uid)) or GameState.not_for_sale(it):
			continue
		if str(ItemDB.get_def(str(it.id)).get("set_id", "")) != "":
			continue
		var j := BL.best_free_slot(it)
		if j >= 0:
			it.dirt = mini(int(it.dirt), 12)
			GameState.booth[j] = str(it.uid)
			keep += 1
	b.forced_picks.clear()
	b._refresh_all(true)
	await frames(3)

func _choice_open() -> bool:
	return VN._choice != null and VN._choice.visible and not VN._choice._cards.is_empty() and not VN._choice._busy

func _hv() -> Node:
	for c in b.get_children():
		if c.get_script() == b.HaggleView:
			return c
	return null

func _report() -> Node:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == b.ShiftReport:
			return n
	return null

## Taps through lines until `until` (never over a choice, the haggle or the report).
func _pump(until: Callable, max_t := 30.0) -> bool:
	var t := 0.0
	while t < max_t:
		if until.call():
			return true
		if VN.active and not _choice_open() and _hv() == null and _report() == null:
			await tap(Vector2(W * 0.5, 640))
		await wait(0.25)
		t += 0.3
	printerr("pump timed out")
	return false

## Waits for a line containing `sub`, fully typed.
func _at_line(sub: String, max_t := 30.0) -> bool:
	var ok := await _pump(func(): return _line.find(sub) >= 0, max_t)
	for i in 40:
		if not VN._box.typing:
			break
		await wait(0.1)
	await wait(0.3)
	check(ok, "line: %s" % sub)
	return ok

## Ends the shift: walks it out to the report and closes it.
func _end_shift() -> void:
	b._close_req = true
	var t := 0.0
	while t < 60.0:
		if _report() != null:
			break
		if VN.active and not _choice_open() and _hv() == null:
			await tap(Vector2(W * 0.5, 640))
		elif _choice_open():
			VN._choice._on_pick(VN._choice._cards.size() - 1)
		elif _hv() != null:
			var hv = _hv()
			if not bool(hv.get("_finishing")):
				hv._done = true
				hv._result = {"outcome": "no_sale"}
				hv._finish()
		await wait(0.25)
		t += 0.3
	await wait(0.6)
	var r := _report()
	if r:
		r.close("booth")
	await wait(0.6)

func _visit(cid: String) -> void:
	# (round 2: no beats or perks on a story / town day: the Window Walk is day 49)
	while CH.story_day() != "":
		GameState.day += 1
	GameState.minute = 600
	GameState.time_changed.emit(GameState.day, GameState.minute)
	await _stage()
	b.rng.seed = 3
	b.start_shift([cid])

func _booth() -> void:
	await goto("booth")
	await wait(0.8)
	b = scene()
	# Mabel: a regular, four buys and a request found: her first beat
	var ms: Dictionary = BL.cstate("mabel")
	ms.purchases = 4
	ms.regular = true
	ms.visits = 6
	ms.requests_done = 1
	await _visit("mabel")
	await _at_line("Was I humming")
	await shot("rw18_%d_mabel_1" % W)
	await _at_line("Call me Mabel")
	await shot("rw18_%d_mabel_1_name" % W)
	await _end_shift()
	check(RG.stage("mabel") == 1, "Mabel on first-name terms")
	# a week on: her story and her request
	GameState.day += 6
	ms.purchases = 6
	ms.requests_done = 2
	ms.request = null
	await _visit("mabel")
	await _at_line("Every Tuesday I pour")
	await shot("rw18_%d_mabel_2" % W)
	await _pump(func(): return _choice_open(), 30.0)
	await wait(0.5)
	await shot("rw18_%d_mabel_2_request" % W)
	VN._choice._on_pick(0)
	await wait(0.8)
	await _end_shift()
	check(RG.stage("mabel") == 2 and RG.is_story_req(ms.request), "her personal request is pinned")
	# round 2: a copy of the teapot first (you didn't spot it): she does
	GameState.day += 2
	for it in GameState.inventory.duplicate():
		if str(it.id) == "hollis_bluebird_teapot":
			GameState.remove_item(str(it.uid))
	var fakepot := _give("hollis_bluebird_teapot", 97, 0)
	fakepot.authentic = false
	await _visit("mabel")
	await _pump(func(): return _choice_open(), 30.0)
	VN._choice._on_pick(0)
	await _at_line("strainer holes")
	await shot("rw18_%d_mabel_copy" % W)
	await _end_shift()
	check(RG.stage("mabel") == 2 and bool(fakepot.get("repro_known", false)), "the copy caught, marked; still Friendly")
	# the teapot: her third beat
	GameState.day += 1
	var pot := _give("hollis_bluebird_teapot", 94, 0)
	await _visit("mabel")
	await _pump(func(): return _choice_open(), 30.0)
	await wait(0.4)
	await shot("rw18_%d_mabel_3_handover" % W)
	VN._choice._on_pick(0)
	await _at_line("Forty-six years")
	await shot("rw18_%d_mabel_3" % W)
	await _at_line("I've told the girls")
	await shot("rw18_%d_mabel_3_word" % W)
	await _end_shift()
	check(RG.is_friend("mabel"), "Mabel a friend")
	check(GameState.get_item(str(pot.uid)).is_empty(), "the teapot went to her")
	# Hank, a friend, brings a piece
	var hs: Dictionary = BL.cstate("hank")
	hs.purchases = 7
	hs.regular = true
	hs.visits = 9
	hs.requests_done = 3
	hs["rf"] = {"s": 3, "d3": GameState.day - 20, "brought": GameState.day - 15, "stood": GameState.day - 20}
	GameState.flags["rg_hank"] = 3
	await _visit("hank")
	await _pump(func(): return _choice_open(), 30.0)
	await wait(0.5)
	await shot("rw18_%d_hank_brings" % W)
	VN._choice._on_pick(0)
	await wait(0.8)
	await _end_shift()
	# Kenji's standing order: a watch in the back room
	var ks: Dictionary = BL.cstate("kenji")
	ks.purchases = 7
	ks.regular = true
	ks.visits = 9
	ks.requests_done = 3
	ks["rf"] = {"s": 3, "d3": GameState.day - 20, "brought": 0, "stood": GameState.day - 10}
	# round 2: an unknown copy in the back room first: he names it
	var fakew := _give("mantel_clock", 95, 2, 0)
	fakew.authentic = false
	# (the preset's own back-room clocks and jewellery out of his way, so the copy is his pick)
	for it in GameState.inventory:
		if str(it.uid) != str(fakew.uid) and ["clocks_tech", "jewelry"].has(str(ItemDB.get_def(str(it.id)).get("category", ""))):
			it.condition = mini(int(it.condition), 40)
	while CH.story_day() != "":
		GameState.day += 1
	check(str(RG.standing_pick("kenji").get("uid", "")) == str(fakew.uid), "Kenji's pick is the copy")
	await _visit("kenji")
	await _at_line("Not that one")
	await shot("rw18_%d_kenji_standing_copy" % W)
	await _end_shift()
	check(bool(fakew.get("repro_known", false)), "Kenji's caught copy is marked")
	GameState.day += RG.STANDING_EVERY
	ks["rf"]["last"] = -1
	var watch := _give("pocket_watch", 92, 2, 0)
	await _visit("kenji")
	await _pump(func(): return _choice_open(), 30.0)
	await wait(0.5)
	await shot("rw18_%d_kenji_standing" % W)
	VN._choice._on_pick(0)
	await wait(0.8)
	await _end_shift()
	check(GameState.get_item(str(watch.uid)).is_empty(), "the watch went to Kenji")
	# Walt, from an old save: he'd already bought a music box from you (before the story piece was held
	# back): his beat 2 remembers it, and he's a friend then and there
	var wl: Dictionary = BL.cstate("walt")
	wl.purchases = 7
	wl.regular = true
	wl.visits = 9
	wl.requests_done = 2
	wl.request = null
	(wl.bought as Array).append({"id": "music_box", "price": 150, "day": GameState.day - 20})
	wl["rf"] = {"s": 1, "d1": GameState.day - 10}
	await _visit("walt")
	await _at_line("you sold me one")
	await shot("rw18_%d_walt_had" % W)
	await _end_shift()
	check(RG.is_friend("walt") and RG.open_request("walt").is_empty(), "Walt a friend, no request pinned")
	# the new first beat: Theo's paperback from his own pocket
	for cid in ["theo"]:
		var cs: Dictionary = BL.cstate(cid)
		cs.purchases = 4
		cs.regular = true
		cs.requests_done = 1
		cs.request = null
		cs["rf"] = {"s": 0}
	await _visit("theo")
	await _at_line("apron pocket")
	await shot("rw18_%d_theo_1" % W)
	await _end_shift()

func _people() -> void:
	# Celeste, Friendly, her request open; Theo on first-name terms
	var ws: Dictionary = BL.cstate("celeste")
	ws.purchases = 6
	ws.regular = true
	ws.requests_done = 2
	ws.request = null
	ws["rf"] = {"s": 1, "d1": GameState.day - 9}
	RG.set_stage("celeste", 2)
	RG.ask_story("celeste")
	RG.set_stage("theo", 1)
	await goto("notebook", {"tab": "people", "person": "reg:mabel"})
	await wait(1.0)
	var nb = scene()
	nb._left_scroll.set_scroll(5000)
	await wait(0.5)
	await shot("rw18_%d_people_regulars" % W)
	nb.scroll_right(420)
	await wait(0.5)
	await shot("rw18_%d_people_mabel_more" % W)
	nb.select_person("reg:celeste")
	await wait(0.7)
	await shot("rw18_%d_people_celeste" % W)
	nb.scroll_right(420)
	await wait(0.5)
	await shot("rw18_%d_people_celeste_more" % W)
	nb.select_person("reg:walt")
	await wait(0.7)
	await shot("rw18_%d_people_walt_friend" % W)

func run() -> void:
	var widths := [1280, 1560]
	if OS.get_environment("RW18_W") != "":
		widths = [int(OS.get_environment("RW18_W"))]
	for w in widths:
		W = w
		await _setup()
		await _booth()
		await _people()
