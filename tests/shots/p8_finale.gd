extends "res://tools/shot_script_base.gd"
## P8: the season finale as a REAL storage auction. Three runs:
##  A) rival route (vivian_rival, Auction Nerve, Benny's loan + Dot's sherry money), four pieces already home:
##     hub pin teaser -> trip card -> crowd VN with the cash injection -> war chest card -> flashlight peek ->
##     live bidding vs Vivian / the Panama hat / Hank (tells, going once) -> won -> vase close-up -> crate ->
##     full set close-up -> ending "complete" -> season card
##  B) partnership route (vivian_ally): Vivian's stake on the war chest, bidding vs the Panama hat, ally_won,
##     ending "shared_partial" (set still incomplete) -> season card
##  C) rival route, you drop out at $700: Vivian takes it (lost_vivian)

var last := ""

func _on_line(_s, t) -> void:
	last = str(t)

func hub_node():
	return scene()

func fa():
	var h = hub_node()
	if h == null:
		return null
	for c in h.get_children():
		if c is CanvasLayer:
			for k in c.get_children():
				if "unit" in k and "mode" in k:
					return k
	return null

func adv_until(cond: Callable, max_steps: int = 160) -> bool:
	for i in max_steps:
		if cond.call():
			return true
		if VN.active and VN._choice.visible:
			await wait(0.3)
			VN._choice._on_pick(0)
			await wait(0.4)
			continue
		if VN.active:
			await tap(Vector2(640, 660))
		elif reveal_open() and reveal_age() > 1.2:
			await tap(Vector2(640, 360))
		await wait(0.16)
	printerr("adv_until: condition not reached")
	return false

func vn_line(needle: String) -> Callable:
	return func(): return VN.active and needle in last and VN._state != 1

func phase_is(p: String) -> Callable:
	return func():
		var f = fa()
		return f != null and f.current_view != null and is_instance_valid(f.current_view) and p == _phase(f)

func _phase(f) -> String:
	var v = f.current_view
	if v == null or not is_instance_valid(v):
		return ""
	if "leader" in v:
		return "bid"
	if "spotted" in v:
		return "peek"
	return "?"

func reveal_open() -> bool:
	for c in tree.root.get_children():
		if c.get_script() and str(c.get_script().resource_path).ends_with("piece_reveal.gd") and not c.closing:
			return true
	return false

func reveal_age() -> float:
	for c in tree.root.get_children():
		if c.get_script() and str(c.get_script().resource_path).ends_with("piece_reveal.gd"):
			return c._t
	return 0.0

func setup_day(mode: String, pieces: Array, money: int) -> void:
	GameState.load_preset("midgame")
	GameState.day = 83
	GameState.minute = 9 * 60 + 20
	for k in ["vivian_ally", "vivian_rival", "benny_loan", "finale_done", "finale_result", "larkspur_complete", "beat_finale", "p5_auction_done_day"]:
		GameState.flags.erase(k)
	GameState.set_flag("vivian_" + mode, true)
	GameState.set_flag("benny_loan", true)
	GameState.relationships["dot"] = 12
	for b in ["ch1_intro", "w12_eve", "w11_gus_preview"]:
		GameState.set_flag("beat_" + b, true)
	# every other beat is long past
	var SD = load("res://scenes/hub/story_director.gd")
	for b in SD.beats():
		if str(b.id) != "finale":
			GameState.set_flag("beat_" + str(b.id), true)
	GameState.add_venue_event("auction", 83, "unit_31c")
	GameState.add_venue_event("auction", 84, "unit_31c")
	# Larkspur pieces held going in
	var keep: Array = []
	for it in GameState.inventory:
		if not str(it.id).begins_with("larkspur_"):
			keep.append(it)
	GameState.inventory = keep
	# rw22: a fresh registry (the midgame preset's has the sugar bowl sold on day 83, and since rw7 there's one
	# of each in the world: a second one given here would be a later copy)
	GameState.larkspur = {}
	# the story's own flags for each piece held (rw7's registry vouches for a piece only by them)
	var how := {"sugar_bowl": ["intro_done", true], "creamer": ["reyes_outcome", "bought_real"], "teapot": ["teapot_found", 1],
		"cake_stand": ["player_has_stand", true]}
	for p in pieces:
		GameState.story_give("larkspur_" + p, "estate", 0)
		if how.has(p):
			GameState.flags[str(how[p][0])] = how[p][1]
	GameState.money = money
	GameState.refresh_story_flags()

func run() -> void:
	PatinaSettings.text_speed = 1.0
	VN.line_shown.connect(_on_line)

	# ================================================================ A) rival route, set completes
	setup_day("rival", ["teapot", "creamer", "sugar_bowl", "cake_stand"], 900)
	GameState.perks.append("auction_nerve")
	Router.goto("hub", {"skip_flow": true})
	await Router.scene_changed
	await wait(1.4)
	hub_node().finale_opts = {"bid_speed": 1.3}
	await shot("hub_day83_unit31c_pin")
	await tap(HubVenuesPin("auction") + Vector2(0, -30))
	await wait(1.0)
	await shot("trip_card_unit31c")
	await press_button("Drive there")
	await wait(2.6)
	await shot("vn_crowd_gathers")
	await adv_until(vn_line("goose"))
	await shot("vn_benny_goose_envelope")
	await adv_until(func(): return find_button("Take your place") != null)
	await wait(0.6)
	await shot("war_chest_rival")
	await press_button("Take your place")
	await adv_until(phase_is("peek"), 60)
	await wait(1.4)
	var pv = fa().current_view
	for i in range(pv._objs.size()):
		pv.aim(pv._objs[i].art_center_global())
		await wait(0.3)
	await shot("peek_lpw_crate")
	await adv_until(phase_is("bid"), 120)
	var bv = fa().current_view
	await wait(1.2)
	await shot("bid_opening_unit31c")
	var stage := 0
	var guard := 0
	while is_instance_valid(bv) and not bv.done and guard < 900:
		guard += 1
		if bv.leader != "you" and bv.leader != "" and not bv._you_out:
			if bv._next_amount() <= 1500:
				bv._on_bid()
			else:
				bv._on_drop()
		if stage == 0 and bv.bid >= 800 and bv.leader != "you":
			await wait(0.3)
			await shot("bid_battle_tells")
			stage = 1
		if stage == 1 and bv.call_stage >= 1 and bv.leader == "you":
			await shot("bid_going_once")
			stage = 2
		await wait(0.1)
	await wait(0.5)
	await shot("bid_sold")
	await adv_until(func(): return VN.active and fa() and fa().current_view == null, 80)
	await wait(1.2)
	await shot("result_won_vivian")
	await adv_until(reveal_open, 60)
	await wait(1.6)
	await shot("cg_vase_karl_note")
	await adv_until(vn_line("stupid"), 40)
	await shot("vn_crate_dot")
	await adv_until(reveal_open, 40)
	await wait(1.8)
	await shot("cg_full_set")
	await adv_until(vn_line("livestream"), 40)
	await shot("vn_set_complete")
	await adv_until(func(): return fa() == null and not VN.active, 60)
	await wait(1.0)
	await shot("hub_after_finale")
	check(str(GameState.flag("finale_result")) == "won", "finale won: %s" % str(GameState.flag("finale_result")))
	check(GameState.larkspur_count() == 5, "set complete: %d" % GameState.larkspur_count())
	VN.play("ending")
	await adv_until(vn_line("glass case"), 30)
	await shot("ending_complete")
	await adv_until(func(): return not VN.active, 80)
	EndCard_present("season", str(GameState.flag("ending_verdict")))
	await wait(1.6)
	await shot("end_card_complete")
	_close_modals()
	await wait(0.4)

	# ================================================================ B) partnership, set still incomplete
	setup_day("ally", ["sugar_bowl", "teapot"], 1300)
	Router.goto("hub", {"skip_flow": true})
	await Router.scene_changed
	await wait(1.2)
	hub_node().finale_opts = {"bid_speed": 1.6, "auto_play": true, "auto_cap": 1900}
	hub_node()._on_pin("auction")
	await wait(0.8)
	await press_button("Drive there")
	await adv_until(vn_line("glare"), 80)
	await shot("vn_vivian_partner_stake")
	await adv_until(func(): return find_button("Take your place") != null)
	await wait(0.6)
	await shot("war_chest_partnership")
	await press_button("Take your place")
	await adv_until(phase_is("bid"), 160)
	bv = fa().current_view
	await wait(3.5)
	await shot("bid_vs_panama_hat")
	while is_instance_valid(bv) and not bv.done:
		await wait(0.2)
	await adv_until(func(): return VN.active and fa() and fa().current_view == null, 80)
	await wait(1.2)
	await shot("result_ally_won")
	await adv_until(func(): return fa() == null and not VN.active, 120)
	check(str(GameState.flag("finale_result")) == "ally_won", "ally won: %s" % str(GameState.flag("finale_result")))
	VN.play("ending")
	await adv_until(vn_line("refuse to be gloomy"), 30)
	await shot("ending_partnership_incomplete")
	await adv_until(func(): return not VN.active, 80)
	EndCard_present("season", str(GameState.flag("ending_verdict")))
	await wait(1.6)
	await shot("end_card_partnership")
	_close_modals()
	await wait(0.4)

	# ================================================================ C) rival route, drop out at $700
	setup_day("rival", ["sugar_bowl", "creamer", "teapot"], 700)
	GameState.relationships["dot"] = 2
	Router.goto("hub", {"skip_flow": true})
	await Router.scene_changed
	await wait(1.2)
	hub_node().finale_opts = {"bid_speed": 2.0, "auto_play": true, "auto_cap": 700}
	hub_node()._on_pin("auction")
	await wait(0.8)
	await press_button("Drive there")
	await adv_until(func(): return find_button("Take your place") != null, 120)
	await press_button("Take your place")
	await adv_until(phase_is("bid"), 160)
	bv = fa().current_view
	while is_instance_valid(bv) and not bv.done:
		await wait(0.2)
	await wait(0.2)
	await shot("bid_lost_to_vivian")
	await adv_until(vn_line("My window"), 80)
	await shot("result_lost_vivian")
	await adv_until(func(): return fa() == null and not VN.active, 120)
	check(str(GameState.flag("finale_result")) == "lost_vivian", "lost to vivian: %s" % str(GameState.flag("finale_result")))
	VN.play("ending")
	await adv_until(vn_line("My window looks"), 40)
	await shot("ending_close_viv_window")
	await adv_until(func(): return not VN.active, 80)

func HubVenuesPin(k: String) -> Vector2:
	var HV = load("res://scenes/hub/hub_venues.gd")
	return HV.pin_screen(k)

func EndCard_present(k: String, v: String) -> void:
	var EC = load("res://scenes/hub/end_card.gd")
	EC.present(k, v)

func _close_modals() -> void:
	for c in tree.root.get_children():
		if c is PModal:
			c.queue_free()
