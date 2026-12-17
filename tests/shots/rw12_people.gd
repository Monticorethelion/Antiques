extends "res://tools/shot_script_base.gd"
## Rework step 12: visible friendship. At 1280 and 1560 wide:
## - the notebook's People tab: Ike as a Close friend (likes and mentions heard, his history), Dot a
##   Friend, Vivian the Rival, Gus an Acquaintance (blanks still to learn), June Friendly with a tier-up
##   line waiting; Ike's page scrolled to the likes / mentions / lately
## - the tier-up toast ("June: you're Friends now") at the hub
## - the daily chat slip arriving at the thrift (Ike's line, noted in People) and at Albright's (June's
##   tier-up line on the next encounter)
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
	GameState.market = {"seed": 20261217}
	MT.mark_card_seen()
	MT.mark_rumour_seen()
	Toast.clear_all(true)
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false
	# a spread of friendships, each with what they've said so far
	GameState.relationships["ike"] = 0
	_talk("ike", 9)
	GameState.add_friendship("ike", 104 - GameState.friend_points("ike"), "shopped at Second Chances")
	_talk("ike", 4)
	GameState.relationships["dot"] = 6
	_talk("dot", 3)
	GameState.relationships["june"] = 3
	_talk("june", 2)
	GameState.relationships["gus"] = 0
	_talk("gus", 1)
	GameState.relationships["vivian"] = -2
	GameState.relationships["benny"] = 4
	_talk("benny", 4)
	FR.reset_best()
	GameState.day = d
	Toast.clear_all(true)

## n daily chats with npc on the days before today (fills in hints and the history).
func _talk(npc: String, n: int) -> void:
	var d0 := GameState.day
	for i in n:
		GameState.day = d0 - n + i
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
	for npc in ["dot", "vivian", "gus", "june"]:
		nb.select_person(npc)
		await wait(0.6)
		await shot("rw12_%d_%s_%s" % [W, tag, npc])
	nb.select_person("gus")
	await wait(0.4)
	nb.scroll_right(330)
	await wait(0.5)
	await shot("rw12_%d_%s_gus_blanks" % [W, tag])

func _toast() -> void:
	await goto("hub")
	await wait(1.2)
	for lbl in ["Good to know", "Got it", "Not now"]:
		if find_button(lbl):
			await press_button(lbl)
			await wait(0.5)
	Toast.clear_all(true)
	await wait(0.3)
	var fc = GameState.friend_chat()
	GameState.add_friendship("june", 50 - GameState.friend_points("june"), "a good buy at Albright's")
	await wait(0.7)
	check(fc != null and str(fc.toasts[-1].text) == "June: you're Friends now", "the tier-up toast")
	await shot("rw12_%d_tierup_toast" % W)

func _chat_at(key: String, npc: String, tag: String) -> void:
	var fc = GameState.friend_chat()
	fc.enabled = true
	var n0: int = fc.shown.size()
	await goto(key, {"no_travel": true})
	await wait(1.0)
	await _skip_vn()
	for lbl in ["Good to know", "Got it"]:
		if find_button(lbl):
			await press_button(lbl)
	var ok := false
	for i in 30:
		if fc.shown.size() > n0:
			ok = true
			break
		if VN.active:
			await _skip_vn()
		await wait(0.25)
	check(ok, "%s chats at %s" % [npc, key])
	await wait(0.5)
	if ok:
		print("%d chat %s: [%s] %s" % [W, npc, fc.shown[-1].kind, fc.shown[-1].text])
	await shot("rw12_%d_chat_%s" % [W, tag])
	fc.enabled = false
	await wait(0.2)

func run() -> void:
	for w in [1280, 1560]:
		W = w
		await _setup(23)
		await _people("mixed")
		await _toast()
		# the next day: June's tier-up line at her shop, Ike's daily chat at the thrift (a hint)
		GameState.day = 24
		GameState.minute = GameState.DAY_START + 60
		GameState.flags["p6_met_ike"] = true
		GameState.flags["p6_antique"] = {"met": true, "backroom": true, "week_told": 4, "topup_told": 24, "find_told": 4}
		FR.entry("ike")["last"] = "chat"
		(FR.entry("ike").heard as Array).erase("ike_letters")
		await _chat_at("venue_antique", "june", "june_tierup")
		await _chat_at("venue_thrift", "ike", "ike_hint")
		await goto("notebook", {"tab": "people", "person": "june"})
		await wait(1.0)
		await shot("rw12_%d_after_june" % W)
