extends "res://tools/shot_script_base.gd"
## Rework step 20: Hartwell's, the auction house in the city. At 1280 and 1560 wide (RW20_W=1280 / 1560 runs
## one; the shots need SHOT_WALL=1200 for both):
## - the hub's morning: the title card, Dot with the catalogue (the card for Rosalind), the pin on the map;
##   the trip card on a day without a sale; the pin's tag clear of the others
## - the venue: Pip's first-visit tour, the saleroom's card (three things to do, the clock, the foot)
## - the catalogue: the lots, a lot's page before and after a look, marked
## - the consignment desk: the picker, the reserve, Pip's estimate
## - the sale: the bid view (board, Pip's patter, the bidders, a tell, the premium on every button), won,
##   the results in the catalogue, the room after
## - Larkspur: a piece in the catalogue, Pip's and Vivian's scene, the lot in the bid view
## - closed: a day without a sale

const HW := preload("res://autoload/hartwells.gd")
const HS := preload("res://autoload/society.gd")
const MS := preload("res://autoload/mall_standing.gd")
const MT := preload("res://scenes/hub/market_trends.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const CH := preload("res://autoload/chapters.gd")
const LK := preload("res://autoload/larkspur.gd")
const HWCatalogue := preload("res://scenes/venues/hartwells/hw_catalogue.gd")
const HWConsign := preload("res://scenes/venues/hartwells/hw_consign.gd")

var W := 1280
var _line := ""

func _on_line(_who: String, text: String) -> void:
	_line = text

func _setup(open := true, d := 67, hh := 11) -> void:
	tree.root.size = Vector2i(W, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.day = d
	GameState.minute = hh * 60
	GameState.money = 16000
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.pending_events = []
	GameState.set_flag("dot_offer_seen", true)
	for bt in SD.beats():
		GameState.set_flag("beat_" + str(bt.id), true)
	GameState.flags["vivian_ally"] = true
	GameState.market = {"seed": 20261218}
	MT.mark_card_seen()
	MT.mark_rumour_seen()
	MS.data()["tier"] = 1
	MS.data().tier_day["1"] = 30
	MS.mark_scene(1)
	MS.snapshot()
	GameState.flags["vivian_booth"] = GameState.day - 3
	GameState.society = {}
	HS.open_now()
	GameState.hartwells = {}
	GameState.stats["run_id"] = "rw20_shots"
	if open:
		HW.open_now()
		HW.data()["intro"] = d
		HW.data()["toured"] = true
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false
		fc._queue.clear()
	Toast.clear_all(true)
	if not VN.line_shown.is_connected(_on_line):
		VN.line_shown.connect(_on_line)
	_give("mahogany_secretary", true, 600)
	_give("bronze_heron", true, 180)
	_give("club_armchair", true, 150)
	var f := _give("river_landscape", false, 90)
	f.erase("repro_known")

func _give(id: String, authentic := true, paid := 40) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	var inst := ItemDB.make_instance(id, "antique", r, 0.4)
	inst["uid"] = GameState.next_uid()
	inst["authentic"] = authentic
	inst["paid"] = paid
	inst["condition"] = 86
	inst["dirt"] = 4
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

## No two rects overlap (the shots' layout check), each name for the message.
func _no_overlap(rects: Dictionary, what: String) -> void:
	var ks := rects.keys()
	for i in ks.size():
		for j in range(i + 1, ks.size()):
			var a: Rect2 = rects[ks[i]]
			var b: Rect2 = rects[ks[j]]
			check(not a.intersects(b), "%d %s: %s and %s don't overlap (%s / %s)" % [W, what, ks[i], ks[j], str(a), str(b)])

# ---------------------------------------------------------------------------------------------
func _intro() -> void:
	var d := 59
	while CH.story_day(d) != "" or HW.sale_on(d):
		d += 1
	await _setup(false, d, 8)
	check(HW.intro_due(), "the catalogue's morning is due (day %d)" % d)
	await goto("hub")
	await wait(1.1)
	await shot("rw20_%d_intro_title" % W)
	await _at_line("Post for Rosalind")
	await shot("rw20_%d_intro_dot" % W)
	await _at_line("The card, in fountain pen")
	await shot("rw20_%d_intro_card" % W)
	await _at_line("dollar twenty")
	await shot("rw20_%d_intro_premium" % W)
	await _pump(func(): return HW.unlocked() and not VN.active, 40.0)
	await wait(1.5)
	check(HW.unlocked(), "Hartwell's is open after the intro")
	await shot("rw20_%d_hub_pin" % W)
	var hub = scene()
	check(hub.pins.has("hartwells"), "the hub has Hartwell's pin")
	if hub.pins.has("hartwells"):
		var rects := {}
		for k in hub.pins:
			var p = hub.pins[k]
			if p._tag:
				rects[k] = Rect2(p._tag.global_position, p._tag.size)
		_no_overlap(rects, "map tags")
		# ...and Hartwell's tag covers no other pin's head
		var ht: Rect2 = rects.get("hartwells", Rect2())
		for k in hub.pins:
			if k != "hartwells":
				var head := Rect2(hub.pins[k].global_position + Vector2(-16, -52), Vector2(32, 52))
				check(not ht.intersects(head), "%d Hartwell's tag clear of %s's pin (%s / %s)" % [W, k, str(ht), str(head)])
		# ...and its own pin and signpost sit on no other tag
		var hh := Rect2(hub.pins["hartwells"].global_position + Vector2(-16, -52), Vector2(40, 72))
		for k in rects:
			if k != "hartwells":
				check(not hh.intersects(rects[k]), "%d Hartwell's pin clear of %s's tag (%s / %s)" % [W, k, str(hh), str(rects[k])])
		var pin = hub.pins["hartwells"]
		check(pin.global_position.x < W - 10 and pin.global_position.y > 60, "%d the pin's on screen (%s)" % [W, str(pin.global_position)])
		await tap(pin.global_position)
		await wait(1.0)
		await shot("rw20_%d_trip_card_closed" % W)
		var tc = _modal(load("res://scenes/hub/trip_card.gd"))
		if tc:
			tc.close(false)
		await wait(0.6)

func _sale_day_hub() -> void:
	await _setup(true, 67, 9)
	await goto("hub")
	await wait(1.4)
	await shot("rw20_%d_hub_sale_day" % W)
	var hub = scene()
	if hub.pins.has("hartwells"):
		await tap(hub.pins["hartwells"].global_position)
		await wait(1.0)
		await shot("rw20_%d_trip_card_sale" % W)
		var tc = _modal(load("res://scenes/hub/trip_card.gd"))
		if tc:
			tc.close(false)
		await wait(0.6)

func _venue() -> void:
	await _setup(true, 67, 11)
	HW.data().erase("toured")
	await goto("venue_hartwells")
	await wait(1.0)
	await _at_line("Rosalind's catalogue under your arm")
	await shot("rw20_%d_first_pip" % W)
	await _at_line("twenty percent on top")
	await shot("rw20_%d_first_premium" % W)
	await _drain()
	await shot("rw20_%d_room" % W)
	var room = scene()
	# the catalogue
	room._do.call_deferred("catalogue")
	await _pump(func(): return _modal(HWCatalogue) != null, 10.0)
	await wait(0.9)
	await shot("rw20_%d_catalogue" % W)
	var cat = _modal(HWCatalogue)
	var lots := HW.catalogue(67)
	var star := {}
	var fine := {}
	for l in lots:
		if str(l.kind) == "star" and star.is_empty():
			star = l
		if str(l.kind) == "fine" and fine.is_empty():
			fine = l
	if cat:
		cat._show(int(star.n))
		await wait(0.6)
		await shot("rw20_%d_lot_page" % W)
		HW.view(star)
		HW.mark(star)
		cat._show(int(star.n))
		await wait(0.5)
		await shot("rw20_%d_lot_viewed_marked" % W)
		HW.view(fine)
		HW.mark(fine)
		cat._detail.visible = false
		cat._list.visible = true
		cat._fill()
		await wait(0.5)
		await shot("rw20_%d_catalogue_marked" % W)
		cat.close({})
	await _drain()
	# the desk
	room._do.call_deferred("desk")
	await _pump(func(): return _modal(HWConsign) != null, 10.0)
	await wait(0.9)
	await shot("rw20_%d_desk_pick" % W)
	var pk = _modal(HWConsign)
	var sec := {}
	for it in GameState.inventory:
		if str(it.get("id", "")) == "mahogany_secretary":
			sec = it
	if pk and not sec.is_empty():
		pk._reserve(str(sec.uid))
		await wait(0.6)
		await shot("rw20_%d_desk_reserve" % W)
		pk.close({"uid": str(sec.uid), "k": 0.8})
	await _at_line("in the catalogue")
	await shot("rw20_%d_desk_pip" % W)
	await _drain()
	await shot("rw20_%d_room_consigned" % W)
	# the copy at the desk
	var cp := {}
	for it in GameState.inventory:
		if str(it.get("id", "")) == "river_landscape":
			cp = it
	if not cp.is_empty():
		room._do.call_deferred("desk")
		await _pump(func(): return _modal(HWConsign) != null, 10.0)
		await wait(0.5)
		pk = _modal(HWConsign)
		if pk:
			pk.close({"uid": str(cp.uid), "k": 0.0})
		await _at_line("still a copy")
		await shot("rw20_%d_desk_copy" % W)
		await _drain()
	# the sale
	room._do.call_deferred("seat")
	await _pump(func(): return room.bid_view != null, 15.0)
	await wait(1.4)
	var bv = room.bid_view
	if bv:
		_no_overlap({"card": Rect2(bv._card.position, bv._card.size), "board": bv.board_rect(), "cards": bv.cards_rect(), "strip": Rect2(bv._strip.position, bv._strip.size),
			"rostrum": bv.rostrum_rect()}, "bid view")
		check(bv._strip.position.y + bv._strip.size.y <= 720 and bv._bid_btn.size.y >= 64, "%d the bid buttons are on screen and 64 px+" % W)
		await shot("rw20_%d_bid_open" % W)
		bv.auto_max = int(star.hi) * 2
		for i in 40:
			if bv.tell_showing() != "" and bv.bid > 0:
				break
			await wait(0.25)
		await shot("rw20_%d_bid_running" % W)
		bv.speed = 3.0
		await _pump(func(): return room.bid_view == null or room.bid_view.done, 40.0)
		await wait(0.3)
		await shot("rw20_%d_bid_sold" % W)
	# the second marked lot: drop out early
	await _pump(func(): return room.bid_view != null and room.bid_view != bv, 20.0)
	if room.bid_view:
		await wait(1.0)
		room.bid_view._on_drop()
		room.bid_view.speed = 4.0
	await _pump(func(): return _modal(HWCatalogue) != null, 60.0)
	await wait(0.9)
	await shot("rw20_%d_results" % W)
	var c2 = _modal(HWCatalogue)
	if c2:
		c2.close({})
	await _drain()
	await wait(0.5)
	await shot("rw20_%d_room_after_sale" % W)

func _larkspur() -> void:
	await _setup(true, 60, 9)
	LK.move("larkspur_creamer", "elsewhere", "hartwells", "test")
	var sd := HW.lark_sale(int(LK.entry("larkspur_creamer").get("since", 60)))
	GameState.day = sd
	GameState.minute = 11 * 60
	GameState.flags["vivian_ally"] = false
	GameState.flags["vivian_rival"] = true
	await goto("venue_hartwells")
	await wait(1.0)
	await _at_line("quite properly, with the receipts")
	await shot("rw20_%d_lark_pip" % W)
	await _at_line("I'm bidding, darling")
	await shot("rw20_%d_lark_vivian" % W)
	await _drain()
	await shot("rw20_%d_lark_room" % W)
	var room = scene()
	for l in HW.catalogue(sd):
		if str(l.kind) == "lark":
			HW.mark(l)
	room._do.call_deferred("seat")
	await _pump(func(): return room.bid_view != null, 15.0)
	await wait(2.2)
	await shot("rw20_%d_lark_bid" % W)
	if room.bid_view:
		room.bid_view.auto_max = 99999
		room.bid_view.speed = 3.0
	await _at_line("Sold, to the Nest", 80.0)
	await shot("rw20_%d_lark_won" % W)
	await _drain()
	var c2 = _modal(HWCatalogue)
	if c2:
		c2.close({})
	await wait(0.6)
	check(LK.state("larkspur_creamer") == "yours", "the creamer came home from Hartwell's")

## r2: the partner's Larkspur lot: you hold the bid under the reserve, and the Bid button meets it
func _lark_partner() -> void:
	await _setup(true, 60, 9)
	LK.move("larkspur_teapot", "elsewhere", "hartwells", "test")
	var sd := HW.lark_sale(int(LK.entry("larkspur_teapot").get("since", 60)))
	GameState.day = sd
	GameState.minute = 11 * 60
	GameState.flags["vivian_ally"] = true
	GameState.flags["vivian_rival"] = false
	await goto("venue_hartwells")
	await wait(1.0)
	await _at_line("Meet the reserve and it's yours")
	await shot("rw20_%d_lark_partner_pip" % W)
	await _drain()
	var room = scene()
	room._do.call_deferred("seat")
	await _pump(func(): return room.bid_view != null, 15.0)
	await wait(1.6)
	var bv = room.bid_view
	if bv:
		bv.speed = 0.0
		var lot: Dictionary = bv.lot
		bv.bid = int(lot.reserve) - HW.increment(int(lot.reserve))
		bv.leader = "you"
		bv.t = 0.0
		bv.call_stage = 1
		bv._schedule_all()
		bv._refresh_buttons()
		bv._say("%s, with you at the front. I can't sell under %s. Will you meet it?" % [Palette.money_str(bv.bid), Palette.money_str(int(lot.reserve))], "thinking")
		await wait(0.6)
		check(str(bv._bid_btn.text).begins_with("Meet the reserve") and not bv._bid_btn.disabled, "%d the Bid button meets the reserve (%s)" % [W, bv._bid_btn.text])
		await shot("rw20_%d_lark_meet_reserve" % W)
		bv._on_bid()
		bv.speed = 3.0
	await _at_line("Sold, to the Nest", 80.0)
	await shot("rw20_%d_lark_partner_won" % W)
	await _drain()
	var c2 = _modal(HWCatalogue)
	if c2:
		c2.close({})
	await wait(0.6)
	check(LK.state("larkspur_teapot") == "yours", "the partner's teapot came home from Hartwell's")

## r2: a star lot on your shelves, and a collector's call at the morning's hub
func _star_call() -> void:
	await _setup(true, 72, 8)
	var it := _give("dragonfly_lamp", true, 2900)
	it["hw_from"] = 67
	var BL = load("res://scenes/booth/booth_logic.gd")
	BL.ensure_booth()
	var s := int(BL.best_free_slot(it))
	if s >= 0:
		GameState.booth[s] = str(it.uid)
	it["shelved_day"] = 67
	check(HW.star_factor() > 1.0, "%d the star lot on the shelves draws browsers" % W)
	HW.data()["call"] = {"uid": str(it.uid), "id": "dragonfly_lamp", "price": 3600, "fee": 360, "who": "Mrs. Kaur", "d": 72}
	GameState.pending_events = [{"type": "hartwells_call"}]
	await goto("hub")
	var cd: Node = null
	for i in 40:
		for n in tree.get_nodes_in_group("patina_modal"):
			if n is ConfirmDialog:
				cd = n
		if cd:
			break
		await wait(0.25)
	await wait(0.8)
	check(cd != null, "%d the collector's call card shows" % W)
	await shot("rw20_%d_star_call" % W)
	if cd:
		cd.close(false)
	await wait(0.8)

## r2: the desk on day 81: the next sale is after the season, so it says why and takes nothing
func _desk_late() -> void:
	await _setup(true, 81, 11)
	await goto("venue_hartwells")
	await wait(1.0)
	await _drain()
	var room = scene()
	await shot("rw20_%d_room_day81" % W)
	room._do.call_deferred("desk")
	await _pump(func(): return _modal(HWConsign) != null, 10.0)
	await wait(0.9)
	await shot("rw20_%d_desk_after_season" % W)
	var pk = _modal(HWConsign)
	if pk:
		pk.close({})
	await _drain()

func _closed() -> void:
	await _setup(true, 68, 9)
	await goto("venue_hartwells")
	await _at_line("no sale today")
	await shot("rw20_%d_closed" % W)
	await _drain()
	await wait(1.0)

func run() -> void:
	var widths := [1280, 1560]
	if OS.get_environment("RW20_W") != "":
		widths = [int(OS.get_environment("RW20_W"))]
	for w in widths:
		W = w
		await _intro()
		await _sale_day_hub()
		await _venue()
		await _larkspur()
		await _lark_partner()
		await _star_call()
		await _desk_late()
		await _closed()
