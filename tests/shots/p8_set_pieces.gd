extends "res://tools/shot_script_base.gd"
## P8: the Larkspur set pieces, played for real from the hub map. This script: the Reyes house.
## (p8_set_pieces_stand.gd / p8_set_pieces_teapot.gd extend it for the other two.)
##   1. The Reyes house (day 33): the map event pin, the rooms, Rosalind's sketch, examining the gift-shop
##      copy and telling Marisol, finding the real creamer in the attic, the family beat, Marisol's haggle.
##   2. Albright's (day 38): June's counter haggle with Vivian bidding live, a stalled offer, her raise, the win.
##   3. Swapline (day 44): Benny's goose alarm, the two teapot listings, asking both sellers for the base,
##      the pickup at Doreen's and the inspection, the payoff.

var choices: Array = []

func vn_through(max_taps := 90) -> void:
	for i in max_taps:
		if VN._choice.visible:
			await wait(0.3)
			var picked := false
			for k in choices:
				if find_button(k):
					await press_button(k)
					picked = true
					break
			if not picked:
				VN._choice._on_pick(0)
			await wait(0.5)
			continue
		if not VN.active:
			return
		await tap(Vector2(640, 660))
		await wait(0.12)

func vn_to_choice(max_taps := 80) -> void:
	for i in max_taps:
		if VN._choice.visible:
			await wait(0.7)
			return
		if not VN.active:
			return
		await tap(Vector2(640, 660))
		await wait(0.14)

func wait_vn_start(t := 4.0) -> void:
	var w := 0.0
	while not VN.active and w < t:
		await wait(0.1)
		w += 0.1
	await wait(0.6)

func find_script(root: Node, path: String) -> Node:
	for c in root.get_children():
		if c.get_script() and str(c.get_script().resource_path) == path:
			return c
		var r := find_script(c, path)
		if r:
			return r
	return null

func hub_at(d: int, money: int) -> void:
	GameState.load_preset("midgame")
	GameState.day = d
	GameState.minute = 540
	GameState.money = money
	for b in ["ch1_end", "w3_benny_hustle", "w3_june_creamer", "w3_postcard", "w4_pick_a_lane", "w5_benny_trouble"]:
		GameState.set_flag("beat_" + b, true)
	GameState.set_flag("chapter", 2)
	Router.goto("hub", {"skip_flow": true})
	await Router.scene_changed
	await wait(1.0)

func run() -> void:
	PatinaSettings.text_speed = 1.0
	var HV = load("res://scenes/hub/hub_venues.gd")

	# ------------------------------------------------------------------ 1. the Reyes house
	await hub_at(33, 900)
	await shot("reyes_map_event")
	await tap(HV.pin_screen("estate"))
	await wait(1.0)
	await shot("reyes_trip_card")
	await press_button("Drive there") if find_button("Drive there") else await press_button("Open Swapline")
	await wait_vn_start(6.0)
	await shot("reyes_intro_vn")
	await vn_through()
	await wait(0.8)
	var enc = find_script(tree.root, "res://scenes/hub/enc_reyes.gd")
	check(enc != null, "reyes encounter running")
	if enc:
		enc.set_process(true)
		await shot("reyes_parlour")
		# the pretty one in the china cabinet
		var rv = enc.rooms["parlour"]
		await tap(rv.entry_center(enc.fake_e))
		await wait(0.9)
		await shot("reyes_card_cabinet_creamer")
		await press_button("Examine it")
		await wait(1.0)
		await shot("reyes_examine_fake")
		await press_button("Put it down")
		await wait(0.8)
		await press_button("Tell Marisol")
		await wait_vn_start()
		await shot("reyes_tell_fake")
		await vn_through()
		await wait(0.6)
		await press_button("Leave it")
		await wait(0.6)
		# up to the attic
		await press_button("Attic")
		await wait(1.2)
		await shot("reyes_attic")
		await tap(enc.rooms["attic"].entry_center(enc.real_e))
		await wait(0.9)
		await press_button("Examine it")
		await wait(1.0)
		await shot("reyes_examine_real")
		await press_button("Put it down")
		await wait(0.8)
		await press_button("Show Marisol")
		await wait_vn_start()
		await shot("reyes_found_vn")
		choices = ["fair price"]
		await vn_to_choice()
		await shot("reyes_family_choice")
		await vn_through()
		await wait(0.8)
		await shot("reyes_basket")
		await press_button("Checkout")
		await wait(2.2)
		await shot("reyes_haggle")
		var hv = enc._haggle
		if hv:
			hv.set_offer(int(hv.ask * 0.9))
			await press_button("Offer")
			await wait(2.0)
			await shot("reyes_haggle_counter")
			await press_button("Pay")
			await wait(3.0)
		await wait_vn_start(6.0)
		await shot("reyes_payoff")
		await vn_through()
		await wait(1.5)
	check(GameState.larkspur_count() >= 2, "real creamer home (%d pieces)" % GameState.larkspur_count())
	check(GameState.flag("marisol_creamer_sold") != null, "marisol_creamer_sold set")
	await shot("reyes_back_at_hub")

