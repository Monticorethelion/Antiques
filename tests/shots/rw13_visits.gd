extends "res://tools/shot_script_base.gd"
## Rework step 13: where people are, visits, the evening visit. At 1280 and 1560 wide:
## - the hub map's "who's around" slip in the morning (Ike at the till, Benny on the phone, Gus at his
##   books) and the afternoon (Ike sorting out back with a mug: time to sit), its tonight line
## - the week card ("Who's where this week") from a tap on the slip
## - the thrift on an afternoon: the chat slip with the "Sit with Ike a while · 1 h" button; the visit
##   scene; after it, the cameo gone, the clock an hour on; the "SIT WITH" cameo and offer slip when the
##   chat was already had
## - the evening ledger on a Thursday at 6:30 PM with tonight's visits; the evening scene (the diner at
##   dusk); the next morning; the ledger after eight ("too late")
## - Ike's People page: "Where to find them" from his week
## Weekly market cards are marked seen so only this step's things show.

const FR := preload("res://autoload/friendship.gd")
const MT := preload("res://scenes/hub/market_trends.gd")
const SD := preload("res://scenes/hub/story_director.gd")

var W := 1280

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
	GameState.friendship.erase("eve")
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false
		fc._queue.clear()
	Toast.clear_all(true)

func _dismiss_cards() -> void:
	for lbl in ["Good to know", "Got it", "Not now"]:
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

func _hub(tag: String) -> void:
	await goto("hub", {"skip_flow": true})
	await wait(1.0)
	await _dismiss_cards()
	Toast.clear_all(true)
	await wait(0.3)
	var hub = scene()
	check(hub.around_chip != null and hub.around_chip.visible, "the who's-around slip is on the map")
	await shot("rw13_%d_hub_%s" % [W, tag])

func _week_card() -> void:
	var hub = scene()
	await tap(hub.around_chip.get_global_rect().get_center())
	await wait(0.8)
	check(find_button("Got it") != null, "the week card opens")
	await shot("rw13_%d_week_card" % W)
	await press_button("Got it")
	await wait(0.5)

## Waits for npc's cameo at the current venue, returns it (or null).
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

func _thrift_visit() -> void:
	var fc = GameState.friend_chat()
	fc.enabled = true
	await goto("venue_thrift", {"no_travel": true})
	await wait(1.0)
	var p := await _cameo("ike")
	check(p != null, "Ike's cameo waits on a Monday afternoon")
	if p == null:
		fc.enabled = false
		return
	await tap(p.get_global_rect().get_center())
	await wait(0.6)
	check(fc.slip_open() and str(fc._slip.visit_txt) != "", "the slip has the visit button")
	await shot("rw13_%d_thrift_slip_visit" % W)
	var m0 := GameState.minute
	var btn: BaseButton = find_button("Sit with Ike a while · 1 h")
	check(btn != null, "the visit button")
	if btn:
		await tap(btn.get_global_rect().get_center())
	await wait(1.6)
	check(VN.active, "the visit scene plays")
	await advance_dialogue(1, 0.6)
	await shot("rw13_%d_thrift_visit_scene" % W)
	await _skip_vn()
	await wait(0.8)
	eq_print(GameState.minute - m0, 60, "an hour went by")
	await shot("rw13_%d_thrift_after_visit" % W)
	fc.enabled = false

## The SIT WITH cameo: today's chat already had, an hour still free (June at her bench, a Tuesday).
func _june_offer() -> void:
	var fc = GameState.friend_chat()
	FR.chat("june", "venue_antique")
	fc.enabled = true
	await goto("venue_antique", {"no_travel": true})
	await wait(1.0)
	var p := await _cameo("june")
	check(p != null and str(p.get_meta("mode")) == "sit", "June's cameo waits to sit (chat already had)")
	await wait(0.3)
	await shot("rw13_%d_antique_sit_cameo" % W)
	if p:
		await tap(p.get_global_rect().get_center())
		await wait(0.6)
		await shot("rw13_%d_antique_offer_slip" % W)
	fc.enabled = false

func _evening() -> void:
	await goto("hub", {"skip_flow": true})
	await wait(1.0)
	await _dismiss_cards()
	Toast.clear_all(true)
	await shot("rw13_%d_hub_evening" % W)
	var hub = scene()
	hub._on_end_day()
	await wait(1.2)
	await shot("rw13_%d_ledger_evening" % W)
	var b: BaseButton = null
	for n in tree.root.find_children("*", "Button", true, false):
		if n.has_meta("npc") and str(n.get_meta("npc")) == "dot" and n.is_visible_in_tree():
			b = n
	check(b != null, "Dot's pie night button")
	if b == null:
		return
	await tap(b.get_global_rect().get_center())
	for i in 30:
		await wait(0.2)
		if VN.active:
			break
	await wait(1.2)
	await advance_dialogue(1, 0.6)
	await shot("rw13_%d_evening_scene" % W)
	await _skip_vn()
	for i in 40:
		await wait(0.25)
		if GameState.day == 26 and not VN.active:
			break
	await wait(2.5)
	await _dismiss_cards()
	check(GameState.day == 26, "the evening ended the day")
	await shot("rw13_%d_next_morning" % W)

func _late_ledger() -> void:
	await goto("hub", {"skip_flow": true})
	await wait(1.0)
	await _dismiss_cards()
	var hub = scene()
	hub._on_end_day()
	await wait(1.2)
	await shot("rw13_%d_ledger_too_late" % W)
	if find_button("Not yet"):
		await press_button("Not yet")
	await wait(0.4)

func eq_print(a, b, msg: String) -> void:
	check(a == b, "%s (%s vs %s)" % [msg, str(a), str(b)])

func run() -> void:
	for w in [1280, 1560]:
		W = w
		# day 22 is a Monday
		await _setup(22, 9, 10)
		await _hub("morning")
		await _week_card()
		await _setup(22, 14, 0)
		await _hub("afternoon")
		await _thrift_visit()
		await _setup(23, 14, 0)
		await _june_offer()
		# Thursday evening: pie night with Dot
		await _setup(25, 18, 30)
		await _evening()
		await _setup(25, 20, 30)
		await _late_ledger()
		await _setup(22, 14, 0)
		await goto("notebook", {"tab": "people", "person": "ike"})
		await wait(1.0)
		scene().scroll_right(200)
		await wait(0.5)
		await shot("rw13_%d_people_where" % W)
