extends "res://tools/shot_script_base.gd"
## Rework step 14: "Set it aside" gifts. At 1280 and 1560 wide:
## - the booth's price sheet for a stockroom piece with its "Set aside…" button
## - the picker: a card per friend you've met; June's "SHE'D LOVE IT" (you've heard she likes brooches),
##   a "GAVE ONE BEFORE" tag, a "THIS WEEK'S GIFT GIVEN" tag, Vivian greyed (still rivals)
## - the stockroom with the piece tied up and tagged "FOR JUNE"; dragging it to a shelf is refused (note)
## - the price sheet of a set-aside piece: the plum band and "Back in stock"
## - Albright's on a Tuesday afternoon: June's chat slip with "Give it to June", the hand-over (a brooch in a
##   small box, pinned on a card), her brooch line, the toast after ("loved it · +5 warmth · you knew she'd
##   love it")
## - the thrift in the morning with the day's chat already had: Ike's "A GIFT FOR" cameo and his hello slip
## - Second Chances on a Monday afternoon: Ike's slip with both the gift and the visit buttons (a dashed rule
##   between them), the visit's end asking "Give it now?" beside the pinned card, and his reaction
## - a gift idea: bringing home a pocket watch Dot would love (things that measure honestly), the tappable toast
## - June's People page: About with the Bluebird cup's lasting line; "Gifts" (given, set aside, not for her,
##   seemed pleased with)
## Weekly market cards are marked seen; probes dismiss any that show.

const FR := preload("res://autoload/friendship.gd")
const GF := preload("res://autoload/gifts.gd")
const MT := preload("res://scenes/hub/market_trends.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")

var W := 1280
var rng := RandomNumberGenerator.new()

func _setup(d: int, hh: int, mm := 0) -> void:
	tree.root.size = Vector2i(W, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.day = d
	GameState.minute = hh * 60 + mm
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.pending_events = []
	GameState.set_flag("dot_offer_seen", true)
	for b in SD.beats():
		GameState.set_flag("beat_" + str(b.id), true)
	GameState.flags.erase("beat_w9_vivian_truce")
	GameState.flags.erase("beat_rw9_sketchbook_dot")
	GameState.flags.erase("beat_w12_eve")
	GameState.flags["p6_met_ike"] = true
	GameState.flags["p6_antique"] = {"met": true, "backroom": true, "week_told": 4, "topup_told": 24, "find_told": 4}
	GameState.flags["p5_met_marisol_estate"] = true
	GameState.flags["p5_met_gus"] = true
	GameState.flags["gift_idea_day"] = -1
	GameState.market = {"seed": 20261217}
	MT.mark_card_seen()
	MT.mark_rumour_seen()
	GameState.relationships["ike"] = 3
	GameState.relationships["dot"] = 6
	GameState.relationships["benny"] = 5
	GameState.relationships["june"] = 3
	GameState.relationships["vivian"] = -2
	FR.reset_best()
	for npc in FR.friends():
		var e := FR.entry(str(npc))
		e["chat_day"] = -1
		e["visit_day"] = -1
		e["vis_seen"] = {}
	_hear("june", "june_brooches")
	_hear("dot", "dot_loupes")
	GameState.friendship.erase("eve")
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false
		fc._queue.clear()
	Toast.clear_all(true)

func _hear(npc: String, id: String) -> void:
	var h: Array = FR.entry(npc).get("heard", [])
	if not h.has(id):
		h.append(id)
	FR.entry(npc)["heard"] = h

func _piece(id: String) -> Dictionary:
	var inst: Dictionary = ItemDB.make_instance(id, "thrift", rng)
	inst["authentic"] = true
	inst["condition"] = 88
	inst["dirt"] = 8
	inst["paid"] = 18
	inst.erase("repro_known")
	GameState.add_item(inst)
	return GameState.get_item(str(inst.uid))

func _dismiss_cards() -> void:
	for lbl in ["Good to know", "Got it"]:
		if find_button(lbl):
			await press_button(lbl)
			await wait(0.4)

func _skip_vn(max_taps := 30) -> void:
	for i in max_taps:
		if not VN.active:
			return
		if VN._choice.visible:
			VN._choice._on_pick(0)
			await wait(0.4)
		else:
			await advance_dialogue(1, 0.3)

func _cameo(npc: String) -> Control:
	var fc = GameState.friend_chat()
	for i in 40:
		if VN.active:
			await _skip_vn()
		await _dismiss_cards()
		if fc._prompts.has(npc) and fc._prompts[npc].visible:
			return fc._prompts[npc]
		await wait(0.25)
	return null

## The booth: price sheet -> Set aside… -> the picker -> June; the stockroom card; the refused shelf; the
## sheet of a set-aside piece.
func _booth() -> void:
	# a gift already given to Dot this week, and a repeat for Ike, so the picker shows both tags
	GF.give("dot", str(_piece("pocket_knife").uid))
	GF.give("ike", str(_piece("marguerite_brooch").uid))
	GameState.day += 7
	GF.give("dot", str(_piece("ridgeway_hand_drill").uid))
	var br := _piece("marguerite_brooch")
	await goto("booth")
	await wait(1.0)
	await _dismiss_cards()
	Toast.clear_all(true)
	var bo = scene()
	bo.drawer.scroll_to(str(br.uid))
	bo.open_price(str(br.uid))
	await wait(0.9)
	check(find_button("Set aside…") != null, "the price sheet offers Set aside…")
	await shot("rw14_%d_price_sheet" % W)
	await press_button("Set aside…")
	await wait(1.0)
	var pk: Node = null
	for n in tree.root.get_children():
		if n.get_script() == load("res://scenes/hub/set_aside.gd"):
			pk = n
	check(pk != null, "the picker opens")
	await shot("rw14_%d_picker" % W)
	if pk == null:
		return
	check(pk.cells.has("june") and pk.cells.has("ike") and pk.cells.has("vivian"), "friends you've met are listed")
	check(pk.cells["vivian"].mouse_filter == Control.MOUSE_FILTER_IGNORE, "Vivian (a rival) can't be picked")
	await tap(pk.cells["june"].get_global_rect().get_center())
	await wait(1.0)
	check(GF.aside_npc(br) == "june", "set aside for June")
	bo.drawer.scroll_to(str(br.uid))
	bo.set_selected(str(br.uid))
	await wait(0.4)
	await shot("rw14_%d_stockroom_for_june" % W)
	# the booth won't shelve it
	var slot := BL.best_free_slot(br)
	if slot < 0:
		slot = 0
	check(not bo.place(str(br.uid), slot), "a set-aside piece can't go on a shelf")
	await wait(0.4)
	await shot("rw14_%d_shelf_refused" % W)
	bo.set_selected("")
	bo.open_price(str(br.uid))
	await wait(0.9)
	check(find_button("Back in stock") != null, "the set-aside sheet offers Back in stock")
	await shot("rw14_%d_price_sheet_aside" % W)
	await press_button("Done")
	await wait(0.5)

## Albright's, Tuesday afternoon: June at her bench, a brooch waiting (the very thing she likes).
func _june_gift() -> void:
	var br := _piece("marguerite_brooch")
	GF.set_aside(str(br.uid), "june")
	var fc = GameState.friend_chat()
	fc.enabled = true
	await goto("venue_antique", {"no_travel": true})
	await wait(1.0)
	var p := await _cameo("june")
	check(p != null, "June's cameo waits")
	if p == null:
		fc.enabled = false
		return
	await tap(p.get_global_rect().get_center())
	await wait(0.7)
	check(fc.slip_open() and str(fc._slip.gift_txt) == "Give it to June", "the slip has the gift button")
	await shot("rw14_%d_slip_gift" % W)
	var w0 := FR.warmth("june")
	var said: Array = []
	var cb := func(sp, t): said.append([str(sp), str(t)])
	VN.line_shown.connect(cb)
	var b := find_button("Give it to June")
	check(b != null, "the gift button")
	if b:
		await tap(b.get_global_rect().get_center())
	await wait(1.4)
	check(VN.active, "her reaction plays")
	check(_card_on(), "the brooch is pinned on a card beside her")
	await shot("rw14_%d_gift_handover" % W)
	await _until_said(said, "june")
	await shot("rw14_%d_gift_reaction" % W)
	await _skip_vn()
	await wait(0.5)
	check(GameState.get_item(str(br.uid)).is_empty(), "the brooch is June's now")
	var gl := GF.gifts("june")
	check(not gl.is_empty() and str(gl[-1].r) == "loved", "June loved the brooch")
	VN.line_shown.disconnect(cb)
	check(said.any(func(x): return x[0] == "june" and str(x[1]).find("A brooch.") >= 0), "her line is about a brooch, and it was one (%s)" % str(said))
	check(said.any(func(x): return str(x[1]).find("small box") >= 0), "handed over in a small box")
	check(FR.warmth("june") > w0, "warmer after")
	await shot("rw14_%d_gift_toast" % W)
	fc.enabled = false

## The thrift on a Tuesday morning (Ike at the till: no time to sit), today's chat had: the gift cameo.
func _ike_gift_cameo() -> void:
	var pl := _piece("ridgeway_jack_plane")
	GF.set_aside(str(pl.uid), "ike")
	FR.chat("ike", "venue_thrift")
	var fc = GameState.friend_chat()
	fc.enabled = true
	await goto("venue_thrift", {"no_travel": true})
	await wait(1.0)
	var p := await _cameo("ike")
	check(p != null and str(p.get_meta("mode")) == "gift", "Ike's cameo waits for the gift (chat already had)")
	await wait(0.3)
	await shot("rw14_%d_thrift_gift_cameo" % W)
	if p:
		await tap(p.get_global_rect().get_center())
		await wait(0.7)
		check(fc.slip_open() and str(fc._slip.data.get("kind", "")) == "gift", "his hello slip")
		await shot("rw14_%d_thrift_gift_slip" % W)
	# a gift idea: you buy something Dot would love (she's said she likes things that measure honestly)
	if fc.slip_open():
		fc._slip.dismiss()
	fc.enabled = false
	GameState.flags["gift_idea_day"] = -1
	Toast.clear_all(true)
	var it: Dictionary = ItemDB.make_instance("pocket_watch", "thrift", rng)
	it["paid"] = 6
	it["authentic"] = true
	GameState.add_item(it)
	await wait(0.8)
	await shot("rw14_%d_gift_idea_toast" % W)
	var toast: Node = null
	for n in tree.root.find_children("*", "", true, false):
		if n is Toast and str(n.get("key")) == "gift_idea":
			toast = n
	check(toast != null, "the gift idea note shows")
	if toast:
		toast.tapped.emit()
		await wait(0.5)
		check(GF.aside_npc(GameState.get_item(str(it.uid))) == "dot", "tapping the idea sets it aside for Dot")
		await shot("rw14_%d_gift_idea_set" % W)

func _people() -> void:
	GF.give("june", str(_piece("hollis_bluebird_creamer").uid))
	GameState.day += 7
	GF.give("june", str(_piece("tin_robot").uid))
	GameState.day += 7
	GF.give("june", str(_piece("duck_decoy").uid))
	GameState.day += 7
	FR.add("june", 60, "test")
	var fc = GameState.friend_chat()
	if fc:
		fc._queue.clear()
	var sp := GF.give("june", str(_piece("hollis_bluebird_teacup").uid))
	check(str(sp.get("keeps", "")) != "", "the Bluebird cup leaves a lasting line")
	GF.set_aside(str(_piece("marguerite_earrings").uid), "june")
	await goto("notebook", {"tab": "people", "person": "june"})
	await wait(1.0)
	scene().scroll_right(520)
	await wait(0.6)
	await shot("rw14_%d_people_about" % W)
	scene().scroll_right(1500)
	await wait(0.6)
	await shot("rw14_%d_people_gifts" % W)

## Taps on until npc speaks, then lets the line type out.
func _until_said(said: Array, npc: String) -> void:
	for i in 12:
		if said.any(func(x): return x[0] == npc):
			break
		await advance_dialogue(1, 0.5)
	await wait(2.2)

func _card_on() -> bool:
	for n in tree.root.get_children():
		if n.get_script() == load("res://scenes/booth/pin_card.gd"):
			return true
	return false

## Second Chances, Monday afternoon: Ike has time to sit, a spirit level waits for him. The slip with
## both buttons (the dashed rule between them); then the visit, and at its end the question.
func _ike_visit() -> void:
	var lv := _piece("ridgeway_spirit_level")
	GF.set_aside(str(lv.uid), "ike")
	var fc = GameState.friend_chat()
	fc.enabled = true
	await goto("venue_thrift", {"no_travel": true})
	await wait(1.0)
	var p := await _cameo("ike")
	check(p != null, "Ike's cameo waits")
	if p == null:
		fc.enabled = false
		return
	await tap(p.get_global_rect().get_center())
	await wait(0.7)
	check(fc.slip_open() and str(fc._slip.gift_txt) != "" and str(fc._slip.visit_txt) != "", "the slip has the gift button and the visit button")
	await shot("rw14_%d_slip_gift_and_visit" % W)
	var b := find_button(str(fc._slip.visit_txt)) if fc.slip_open() else null
	if b:
		await tap(b.get_global_rect().get_center())
	await wait(1.0)
	var asked := false
	for i in 80:
		if VN.active and VN._choice.visible:
			asked = true
			break
		if VN.active:
			await advance_dialogue(1, 0.25)
		else:
			await wait(0.25)
	check(asked, "the visit's end asks whether to give the spirit level now")
	await wait(0.6)
	await shot("rw14_%d_visit_ask" % W)
	if asked:
		var said: Array = []
		var cb := func(sp, t): said.append([str(sp), str(t)])
		VN.line_shown.connect(cb)
		VN._choice._on_pick(0)
		await wait(0.8)
		await _until_said(said, "ike")
		await shot("rw14_%d_visit_reaction" % W)
		VN.line_shown.disconnect(cb)
		check(said.any(func(x): return x[0] == "ike" and str(x[1]).find("used this right") >= 0), "Ike's line is his hand-tools line, for a spirit level (%s)" % str(said))
	await _skip_vn()
	await wait(0.6)
	check(GameState.get_item(str(lv.uid)).is_empty(), "the spirit level is Ike's now")
	fc.enabled = false

func run() -> void:
	rng.seed = 1414
	for w in [1280, 1560]:
		W = w
		await _setup(23, 10, 0)
		await _booth()
		await _setup(23, 14, 0)   # Tuesday afternoon
		await _june_gift()
		await _setup(23, 10, 30)
		await _ike_gift_cameo()
		await _setup(22, 14, 0)   # Monday afternoon
		await _ike_visit()
		await _setup(23, 12, 0)
		await _people()
