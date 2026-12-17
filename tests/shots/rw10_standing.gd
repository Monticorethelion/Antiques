extends "res://tools/shot_script_base.gd"
## Rework step 10: Mall Standing. At 1280 and 1560 wide:
## the hub with the Mall Standing chip (Sleepy) and its card (gauge, the mall floor with five FOR LEASE
## stalls, what's next, where the points come from); then each tier-up the next morning at the hub: the
## title card and the tier's scene with the mall cast, the card with the new dealers lit up, the hub
## with the mall pin's ribbon; at Destination the Gazette's feature; at Landmark the heritage plaque and
## every stall let; the office with its standing plaque.

const MS := preload("res://autoload/mall_standing.gd")
const MT := preload("res://scenes/hub/market_trends.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const StandingCard := preload("res://scenes/hub/standing_card.gd")
const StandingFeature := preload("res://scenes/hub/standing_feature.gd")

var W := 1280

func _modal(script: Script) -> Node:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == script and not n._closing:
			return n
	return null

func _close(label: String) -> void:
	var ok := find_button(label)
	check(ok != null and ok.size.y >= 64.0, "the '%s' button is there and touch-sized" % label)
	await press_button(label)
	await wait(0.6)

func _quiet_morning() -> void:
	GameState.minute = GameState.DAY_START
	GameState.pending_events = []
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	for b in SD.beats():
		GameState.set_flag("beat_" + str(b.id), true)
	# the week's Gazette and Thursday's word were read already (only this step's cards show)
	MT.mark_card_seen()
	MT.mark_rumour_seen()
	Toast.clear_all(true)

func _setup() -> void:
	GameState.load_preset("midgame")
	GameState.autosave_enabled = false
	GameState.day = 24
	_quiet_morning()

## The morning flow at the hub plays tier t's scene: shoot the title card, the scene's opening, then tap
## through to the card.
func _tier_morning(t: int) -> void:
	_quiet_morning()
	MS.refresh()
	check(MS.scene_due() == t, "tier %d's scene is due (due %d)" % [t, MS.scene_due()])
	await goto("hub")
	await wait(1.2)
	await shot("%d_tier%d_title_card" % [W, t])
	await wait(1.6)
	await shot("%d_tier%d_scene" % [W, t])
	var n := 0
	while _modal(StandingCard) == null and n < 60:
		await advance_dialogue(1, 0.3)
		n += 1
		if n == 6:
			await shot("%d_tier%d_scene_later" % [W, t])
	await wait(1.0)
	check(_modal(StandingCard) != null, "the card follows tier %d's scene" % t)
	await shot("%d_tier%d_card" % [W, t])
	await _close("Wonderful")
	if t == 2:
		await wait(0.6)
		check(_modal(StandingFeature) != null, "the Gazette's feature at Destination")
		await shot("%d_tier2_gazette_feature" % W)
		await _close("Got it")
	await wait(1.0)
	await shot("%d_tier%d_hub_after" % [W, t])

func _states() -> void:
	tree.root.size = Vector2i(W, 720)
	await wait(0.3)
	_setup()
	check(MS.tier() == 0, "midgame preset: Sleepy (%d points)" % MS.points())
	await goto("hub", {"skip_flow": true})
	await wait(0.8)
	await shot("%d_hub_sleepy_chip" % W)
	var chip = scene().standing_chip
	check(chip != null and chip.size.y >= 64.0, "the chip is touch-sized")
	chip.pressed.emit()
	await wait(0.8)
	check(_modal(StandingCard) != null, "tap the chip: the card")
	await shot("%d_card_sleepy" % W)
	await _close("Good to know")
	# --- Talked about: the creamer comes home ----------------------------------------------------
	GameState.story_give("larkspur_creamer", "estate", 0)
	GameState.day = 25
	await _tier_morning(1)
	# --- Destination: the teapot, a good name, good sales -----------------------------------------
	GameState.story_give("larkspur_teapot", "estate", 0)
	GameState.reputation = 90
	GameState.stats["best_rep"] = 90
	GameState.stats["sold_total"] = 16000
	GameState.customers["mabel"] = {"purchases": 5, "regular": true, "request": null, "requests_done": 3}
	GameState.day = 46
	await _tier_morning(2)
	# --- Landmark: the whole set, exhibited (step 11's hook) ------------------------------------
	GameState.story_give("larkspur_cake_stand", "estate", 0)
	GameState.story_give("larkspur_vase", "estate", 0)
	GameState.add_standing("exhibit", 25, MS.FULL_SET_KEY)
	GameState.day = 84
	await _tier_morning(3)
	# the card from the chip at Landmark
	scene().standing_chip.pressed.emit()
	await wait(0.8)
	await shot("%d_card_landmark_from_chip" % W)
	await _close("Good to know")
	# the office plaque
	GameState.set_flag("office_intro_done")
	await goto("office")
	await wait(0.8)
	await shot("%d_office_plaque" % W)

func run() -> void:
	for w in [1280, 1560]:
		W = w
		await _states()
	tree.root.size = Vector2i(1280, 720)
