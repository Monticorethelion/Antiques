extends "res://tools/shot_script_base.gd"
## Rework step 12: visible friendship. At 1280 and 1560 wide:
## - the notebook's People tab: Ike a Close friend (likes and mentions heard, his Lately by day), Dot a
##   Close friend whose Karl line waits for the postcard ("(in time)"), Vivian the Rival (pinned marks),
##   Gus not met yet (sealed), June Friendly with a tier-up line waiting, Benny with a skipped tier
## - the tier-up celebration card at the hub ("June & you · Friend"), and its tap opening June's page
##   (Back returns to the hub)
## - venues: the "Chat with ..." cameo waiting after the arrival's dialogue (thrift, Albright's, the booth,
##   Swapline), the chat slip opened by tapping it (pass-through, bottom-left above the nav bar; under
##   the top bar at the booth), and the chat booked only after it's been read
## Weekly market cards are marked seen so only this step's things show.

const FR := preload("res://autoload/friendship.gd")
const MT := preload("res://scenes/hub/market_trends.gd")
const SD := preload("res://scenes/hub/story_director.gd")

var W := 1280

func _setup(d := 23) -> void:
	tree.root.size = Vector2i(W, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.day = d
	GameState.minute = GameState.DAY_START + 60
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.pending_events = []
	GameState.set_flag("dot_offer_seen", true)
	for b in SD.beats():
		GameState.set_flag("beat_" + str(b.id), true)
	# Dot's Karl waits for the postcard: not seen yet in this save
	GameState.flags.erase("beat_w3_postcard")
	GameState.flags.erase("beat_w9_vivian_truce")
	GameState.flags.erase("beat_rw9_sketchbook_dot")
	GameState.flags["p6_met_ike"] = true
	GameState.flags["p6_antique"] = {"met": true, "backroom": true, "week_told": 4, "topup_told": 24, "find_told": 4}
	GameState.flags["p5_met_marisol_estate"] = true
	GameState.flags.erase("p5_met_gus")
	GameState.market = {"seed": 20261217}
	MT.mark_card_seen()
	MT.mark_rumour_seen()
	Toast.clear_all(true)
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false
	# a spread of friendships, each with what they've said so far
	GameState.relationships["ike"] = 2
	_talk("ike", 6, 14)
	GameState.day = d - 7
	GameState.add_rel("ike", 7, "story:w7_ike_cart")
	FR.add_small("ike", "thrift", "shopped at Second Chances")
	GameState.day = d
	_talk("ike", 5)
	GameState.relationships["dot"] = 9
	_talk("dot", 5)
	GameState.relationships["june"] = 2
	_talk("june", 2)
	GameState.relationships["vivian"] = -2
	GameState.relationships["benny"] = 6
	_talk("benny", 3)
	FR.reset_best()
	GameState.day = d
	if fc:
		fc._queue.clear()
	Toast.clear_all(true)

## n daily chats with npc ending `back` days before today (fills in hints and the history).
func _talk(npc: String, n: int, back := 0) -> void:
	var d0 := GameState.day
	for i in n:
		GameState.day = d0 - back - n + i
		FR.entry(npc)["chat_day"] = -1
		FR.chat(npc, "")
	GameState.day = d0
	FR.entry(npc)["chat_day"] = -1

func _skip_vn(max_taps := 14) -> void:
	for i in max_taps:
		if not VN.active:
			return
		await advance_dialogue(1, 0.45)

func _people(tag: String) -> void:
	await goto("notebook", {"tab": "people", "person": "ike"})
	await wait(1.0)
	var nb = scene()
	check(nb.TABS[nb.tab].key == "people", "the People tab is open")
	await shot("rw12_%d_%s_ike" % [W, tag])
	nb.scroll_right(560)
	await wait(0.5)
	await shot("rw12_%d_%s_ike_likes" % [W, tag])
	nb.scroll_right(5000)
	await wait(0.5)
	await shot("rw12_%d_%s_ike_lately" % [W, tag])
	for npc in ["dot", "vivian", "gus", "june", "benny"]:
		nb.select_person(npc)
		await wait(0.6)
		await shot("rw12_%d_%s_%s" % [W, tag, npc])
	nb.select_person("dot")
	await wait(0.4)
	nb.scroll_right(260)
	await wait(0.5)
	await shot("rw12_%d_%s_dot_in_time" % [W, tag])

func _celebrate() -> void:
	await goto("hub")
	await wait(1.2)
	for lbl in ["Good to know", "Got it", "Not now"]:
		if find_button(lbl):
			await press_button(lbl)
			await wait(0.5)
	Toast.clear_all(true)
	await wait(0.3)
	var fc = GameState.friend_chat()
	GameState.add_rel("june", 3, "story:w6_vivian_june")
	check(GameState.friend_tier("june") == 2, "June a Friend")
	var ok := false
	for i in 20:
		await wait(0.2)
		if fc.card() != null:
			ok = true
			break
	check(ok, "the celebration card shows at the hub")
	await wait(0.5)
	await shot("rw12_%d_tierup_card" % W)
	if ok:
		var c: Control = fc.card()
		await tap(c.get_global_rect().get_center())
		await Router.scene_changed
		await wait(1.0)
		check(Router.current_key == "notebook" and str(Router.params.get("person", "")) == "june", "the card opens June's page")
		await shot("rw12_%d_tierup_to_page" % W)
		await press_button("Back")
		await Router.scene_changed
		await wait(0.6)
		check(Router.current_key == "hub", "Back returns to the hub")

## Arrives at key, waits out the arrival's dialogue, shoots the waiting cameo, taps it, shoots the slip,
## and checks it's only booked after it's been read.
func _chat_at(key: String, npc: String, tag: String, params := {"no_travel": true}) -> void:
	var fc = GameState.friend_chat()
	fc.enabled = true
	await goto(key, params)
	await wait(1.0)
	await _skip_vn()
	for lbl in ["Good to know", "Got it"]:
		if find_button(lbl):
			await press_button(lbl)
	var ok := false
	for i in 40:
		if VN.active:
			await _skip_vn()
		if fc._prompts.has(npc) and fc._prompts[npc].visible:
			ok = true
			break
		await wait(0.25)
	check(ok, "%s's cameo waits at %s" % [npc, key])
	check(FR.can_chat(npc), "nothing booked before the tap")
	await wait(0.4)
	await shot("rw12_%d_prompt_%s" % [W, tag])
	if ok:
		var p: Control = fc._prompts[npc]
		await tap(p.get_global_rect().get_center())
		await wait(0.5)
		check(fc.slip_open(), "the tap opens %s's slip" % npc)
		check(FR.can_chat(npc), "not booked at once")
		await wait(0.3)
		await shot("rw12_%d_chat_%s" % [W, tag])
		await wait(1.0)
		check(not FR.can_chat(npc), "booked once read")
		if not fc.shown.is_empty():
			print("%d chat %s: [%s] %s" % [W, npc, fc.shown[-1].kind, fc.shown[-1].text])
	fc.enabled = false
	await wait(0.2)

func run() -> void:
	for w in [1280, 1560]:
		W = w
		await _setup(23)
		await _people("mixed")
		await _celebrate()
		# the next day (a Thursday): June's Friend line at her shop, Ike at the thrift, Dot at the booth,
		# Benny on Swapline
		GameState.day = 24
		GameState.minute = GameState.DAY_START + 60
		FR.entry("ike")["last"] = "hint"
		await _chat_at("venue_antique", "june", "june_tierup")
		await _chat_at("venue_thrift", "ike", "ike")
		await _chat_at("booth", "dot", "dot", {})
		await _chat_at("venue_online", "benny", "benny")
		await goto("notebook", {"tab": "people", "person": "june"})
		await wait(1.0)
		await shot("rw12_%d_after_june" % W)
