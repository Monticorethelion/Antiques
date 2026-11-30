extends "res://tests/shots/p8_set_pieces.gd"
## P8 set piece 2: the Larkspur cake stand at Albright's (day 38). June's real counter haggle with Vivian
## bidding live: the opening, a stalled offer and Vivian's raise, a talking point that warms June, the deal.

func run() -> void:
	PatinaSettings.text_speed = 1.0
	var HV = load("res://scenes/hub/hub_venues.gd")

	# ------------------------------------------------------------------ 2. Albright's: the cake stand
	await hub_at(38, 1400)
	GameState.set_flag("beat_ch2_marisol_sale", true)
	await tap(HV.pin_screen("antique"))
	await wait(1.0)
	await press_button("Drive there") if find_button("Drive there") else await press_button("Open Swapline")
	await wait_vn_start(6.0)
	await shot("stand_intro_vn")
	await vn_through()
	await wait(1.2)
	var st = find_script(tree.root, "res://scenes/hub/enc_stand.gd")
	check(st != null, "stand encounter running")
	if st and st.hv:
		await shot("stand_haggle_open")
		st.hv.offer = 700
		st.hv._refresh_offer()
		await press_button("Offer")
		await wait(2.4)
		await shot("stand_vivian_raises")
		await press_button("Mention Rosalind")
		await wait(1.6)
		await shot("stand_june_warms")
		st.hv.offer = mini(int(st.hv.ask), st.viv_bid + st.margin + 10)
		st.hv._refresh_offer()
		await press_button("Offer")
		await wait(1.6)
		await shot("stand_deal")
		await press_button("Shake on")
		await wait(0.6)
		if is_instance_valid(st.hv) and str(st.hv.state) != "done":
			await press_button("Pay")
		await wait_vn_start(6.0)
		await shot("stand_payoff")
		await vn_through()
		await wait(2.5)
	check(GameState.flag("player_has_stand") != null, "cake stand bought")
	await shot("stand_then_albrights")

