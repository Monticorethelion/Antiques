extends "res://tools/shot_script_base.gd"
## Rework step 19: the Historical Society. At 1280 and 1560 wide (RW19_W=1280 / 1560 runs one; the shots
## need SHOT_WALL=1200 for both):
## - the hub's morning: the title card, Hazel at the Nest with Dot, the choice, the pin on the map
## - the trip card (hours, the case, the next file); the map pin and its tag beside the Estate Sale's
## - the venue: the first-visit tour, the reading room's card (four things to do, the clock, the foot)
## - research: the picker, the sitting, the result; the item card's Society line
## - the case: the picker (lend / give), a loan; the archive: the wage book; support: Hazel's ask
## - closed: a Wednesday (Hazel at the door)
## Round 2: the piece in the case drawn on the room; asking for it back; a copy caught at the desk; the
## membership in Hazel's ask; the trip card's wait-till-ten chip; the top bar's "Closes 3 PM".

const HS := preload("res://autoload/society.gd")
const MS := preload("res://autoload/mall_standing.gd")
const MT := preload("res://scenes/hub/market_trends.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const CH := preload("res://autoload/chapters.gd")
const SocietyPick := preload("res://scenes/venues/society/society_pick.gd")

var W := 1280
var _line := ""

func _on_line(_who: String, text: String) -> void:
	_line = text

func _day_on(d: int, wd: int) -> int:
	for k in 21:
		if GameState.weekday_index(d + k) == wd and MS.event_on(d + k) == "" and CH.story_day(d + k) == "":
			return d + k
	return d

func _setup(open := true) -> void:
	tree.root.size = Vector2i(W, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.day = _day_on(57, 1)
	GameState.minute = GameState.DAY_START + 30
	GameState.money = 16000
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.pending_events = []
	GameState.set_flag("dot_offer_seen", true)
	for bt in SD.beats():
		GameState.set_flag("beat_" + str(bt.id), true)
	GameState.market = {"seed": 20261217}
	MT.mark_card_seen()
	MT.mark_rumour_seen()
	MS.data()["tier"] = 1
	MS.data().tier_day["1"] = 30
	MS.mark_scene(1)
	MS.snapshot()
	# Vivian's stall already taken (its morning scene isn't this one's)
	GameState.flags["vivian_booth"] = GameState.day - 3
	GameState.society = {}
	if open:
		HS.open_now()
		HS.data()["toured"] = true
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false
		fc._queue.clear()
	Toast.clear_all(true)
	if not VN.line_shown.is_connected(_on_line):
		VN.line_shown.connect(_on_line)
	# pieces with a where-from: town history, a family's piece from an estate sale, a copy
	_give("railway_lantern")
	_give("parlor_violin")
	var h := _give("bronze_heron")
	h["source"] = "estate"
	h["provenance"] = "It stood on the hall table and everybody patted its head on the way out. (from the Bellweather cottage)"
	var f := _give("steamer_trunk", false)
	f.erase("repro_known")

func _give(id: String, authentic := true) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	var inst := ItemDB.make_instance(id, "antique", r, 0.4)
	inst["uid"] = GameState.next_uid()
	inst["authentic"] = authentic
	inst["paid"] = 40
	GameState.add_item(inst)
	return GameState.get_item(str(inst.uid))

func _choice_open() -> bool:
	return VN._choice != null and VN._choice.visible and not VN._choice._cards.is_empty() and not VN._choice._busy

func _pump(until: Callable, max_t := 30.0) -> bool:
	var t := 0.0
	while t < max_t:
		if until.call():
			return true
		if VN.active and not _choice_open():
			await tap(Vector2(W * 0.5, 640))
		await wait(0.25)
		t += 0.3
	printerr("pump timed out")
	return false

func _at_line(sub: String, max_t := 40.0) -> bool:
	var ok := await _pump(func(): return _line.find(sub) >= 0, max_t)
	for i in 40:
		if not VN._box.typing:
			break
		await wait(0.1)
	await wait(0.3)
	check(ok, "line: %s" % sub)
	return ok

func _modal(script: Script) -> Node:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == script:
			return n
	return null

func _first_ok(pk) -> String:
	if pk == null:
		return ""
	for uid in pk.cells:
		if HS.block_reason(GameState.get_item(str(uid)), pk._kind()) == "":
			return str(uid)
	return ""

## Until the scene's done and the room's free again (a card can't be tapped while it's busy).
func _drain() -> void:
	for i in 160:
		if not VN.active and not (scene() != null and "busy" in scene() and scene().busy):
			break
		if _choice_open():
			VN._choice._on_pick(0)
		elif VN.active:
			await tap(Vector2(W * 0.5, 640))
		await wait(0.25)
	await wait(0.4)

# ---------------------------------------------------------------------------------------------
func _intro() -> void:
	await _setup(false)
	check(HS.intro_due(), "Hazel's morning is due (day %d)" % GameState.day)
	await goto("hub")
	await wait(1.1)
	await shot("rw19_%d_intro_title" % W)
	await _at_line("correcting the dates in pencil")
	await shot("rw19_%d_intro_dot" % W)
	await _at_line("Hazel Kowalczyk")
	await shot("rw19_%d_intro_hazel" % W)
	await _pump(func(): return _choice_open(), 40.0)
	await wait(0.6)
	await shot("rw19_%d_intro_choice" % W)
	VN._choice._on_pick(0)
	await _pump(func(): return HS.unlocked() and not VN.active, 40.0)
	await wait(1.5)
	check(HS.unlocked(), "the Society is open after the intro")
	await shot("rw19_%d_hub_pin" % W)
	var hub = scene()
	check(hub.pins.has("society"), "the hub has the Society's pin")
	if hub.pins.has("society"):
		var pin = hub.pins["society"]
		var pr: Rect2 = pin.get_global_rect()
		print("%d society pin rect %s" % [W, str(pr)])
		await tap(pin.global_position)
		await wait(1.0)
		await shot("rw19_%d_trip_card" % W)
		var tc = _modal(load("res://scenes/hub/trip_card.gd"))
		if tc:
			tc.close(false)
		await wait(0.6)

func _venue() -> void:
	await _setup(true)
	HS.data().erase("toured")
	await goto("venue_society")
	await wait(1.0)
	await _at_line("Welcome to Number Two")
	await shot("rw19_%d_first_tour" % W)
	await _drain()
	await shot("rw19_%d_room" % W)
	# research: the picker, the sitting, the result
	var room = scene()
	room._do.call_deferred("research")
	await _pump(func(): return _modal(SocietyPick) != null, 10.0)
	await wait(0.8)
	await shot("rw19_%d_pick_research" % W)
	var pk = _modal(SocietyPick)
	var u0 := _first_ok(pk)
	check(u0 != "", "something to research")
	if u0 != "":
		pk._chosen(u0)
	await _pump(func(): return _line.find("worth about") >= 0 or _line.find("copy") >= 0, 40.0)
	await wait(0.6)
	await shot("rw19_%d_research_result" % W)
	await _drain()
	await wait(0.4)
	await shot("rw19_%d_room_after_research" % W)
	# the item card's line
	var doc := {}
	for it in GameState.inventory:
		if it.has("hs_doc"):
			doc = it
	if not doc.is_empty():
		ItemCard.present(doc)
		await wait(0.9)
		await shot("rw19_%d_item_card" % W)
		for n in tree.get_nodes_in_group("patina_modal"):
			if n.has_method("close"):
				n.close("Close")
		await wait(0.6)
	# the case
	room._do.call_deferred("case")
	await _pump(func(): return _modal(SocietyPick) != null, 10.0)
	await wait(0.8)
	await shot("rw19_%d_pick_case" % W)
	pk = _modal(SocietyPick)
	if pk:
		pk._set_give(true)
		await wait(0.5)
		await shot("rw19_%d_pick_give" % W)
		pk._set_give(false)
		await wait(0.3)
		var first := _first_ok(pk)
		check(first != "", "something to lend")
		if first != "":
			pk._chosen(first)
		else:
			pk.close({})
	await _pump(func(): return VN.active, 10.0)
	await _drain()
	await shot("rw19_%d_room_lent" % W)
	# r2: asking for it back
	room._do.call_deferred("case")
	await _pump(func(): return _choice_open(), 20.0)
	await wait(0.6)
	await shot("rw19_%d_case_recall_ask" % W)
	VN._choice._on_pick(0)
	await _at_line("fetch the key")
	await _drain()
	check(HS.on_loan().is_empty(), "recalled: the case is empty")
	await shot("rw19_%d_room_recalled" % W)
	# r2: a copy caught at the desk
	var cp := {}
	for it in GameState.inventory:
		if str(it.get("id", "")) == "steamer_trunk" and not bool(it.get("authentic", true)):
			cp = it
	if not cp.is_empty() and HS.left_today() >= HS.DESK_MIN:
		room._do.call_deferred("case")
		await _pump(func(): return _modal(SocietyPick) != null or _choice_open(), 10.0)
		if _choice_open():
			VN._choice._on_pick(1)
			await _pump(func(): return _modal(SocietyPick) != null, 10.0)
		await wait(0.6)
		pk = _modal(SocietyPick)
		if pk:
			pk._set_give(true)
			await wait(0.3)
			# give it straight (the confirm is the picker's; the desk check is what this shows)
			pk.close({"uid": str(cp.uid), "give": true})
		await _at_line("copy")
		await shot("rw19_%d_desk_copy" % W)
		await _drain()
		check(bool(cp.get("repro_known", false)), "the copy is a known copy now")
		await shot("rw19_%d_room_after_copy" % W)

func _archive_support() -> void:
	await _setup(true)
	GameState.day = _day_on(GameState.day + 1, 3)
	GameState.minute = 600
	GameState.flags["beat_rw9_sketchbook_dot"] = true
	HS.read_file("works", false)
	await goto("venue_society", {"skip_arrival": true, "no_travel": true})
	await wait(1.0)
	await shot("rw19_%d_room_thursday" % W)
	var room = scene()
	room._do.call_deferred("archive")
	await _at_line("A. Thorne. Painting room")
	await shot("rw19_%d_wagebook" % W)
	await _at_line("Two dollars extra")
	await shot("rw19_%d_wagebook_margin" % W)
	await _drain()
	await wait(0.5)
	await shot("rw19_%d_after_wagebook" % W)
	room._do.call_deferred("support")
	await _pump(func(): return _choice_open(), 20.0)
	await wait(0.6)
	await shot("rw19_%d_support_ask" % W)
	VN._choice._on_pick(0)
	await wait(1.0)
	await shot("rw19_%d_support_confirm" % W)
	if find_button("Pay it"):
		await press_button("Pay it")
	await _at_line("It'll read")
	await shot("rw19_%d_plaque_words" % W)
	await _drain()
	await wait(0.4)
	await shot("rw19_%d_room_sponsored" % W)

func _closed() -> void:
	await _setup(true)
	GameState.day = _day_on(GameState.day + 1, 2)
	GameState.minute = 600
	await goto("venue_society")
	await _at_line("We're shut today")
	await shot("rw19_%d_closed" % W)
	await _drain()
	await wait(1.0)

func run() -> void:
	var widths := [1280, 1560]
	if OS.get_environment("RW19_W") != "":
		widths = [int(OS.get_environment("RW19_W"))]
	for w in widths:
		W = w
		await _intro()
		await _venue()
		await _archive_support()
		await _closed()
