extends "res://tools/shot_script_base.gd"
## P8: key story scenes played straight from the hub with the state they expect:
## Vivian's first offer, Marisol's estate sale (creamer close-up), Ike's crate lid (close-up), the truce,
## an ending variant (vase lost to the city dealer), a missed rent night and the game-over card.

var last := ""
var choices: Array = []   # substrings of option texts to prefer, in order

func _on_line(_s, t) -> void:
	last = str(t)

func until(needle: String, max_taps: int = 70) -> void:
	for i in max_taps:
		if needle != "" and needle in last and VN._state != 1:
			await wait(0.45)
			return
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
			if needle != "":
				printerr("until: script ended before: ", needle)
			return
		await tap(Vector2(640, 660))
		await wait(0.12)
	if needle != "":
		printerr("until: not reached: ", needle)

func choice_wait() -> void:
	for i in 70:
		if VN._choice.visible:
			await wait(0.7)
			return
		if not VN.active:
			printerr("choice_wait: script ended")
			return
		await tap(Vector2(640, 660))
		await wait(0.15)

func finish() -> void:
	await until("", 120)
	await wait(0.6)

func hub(preset: String) -> void:
	GameState.load_preset(preset)
	Router.goto("hub", {"skip_flow": true})
	await Router.scene_changed
	await wait(1.0)

func run() -> void:
	PatinaSettings.text_speed = 1.0
	VN.line_shown.connect(_on_line)

	# --- Week 2: Vivian's offer for the sugar bowl
	await hub("midgame")
	set_day(9)
	GameState.set_flag("refused_vivian", null)
	VN.play("w2_vivian_offer")
	await wait(1.2)
	await shot("w2_vivian_arrives")
	await choice_wait()
	await shot("w2_vivian_choice")
	choices = ["No"]
	await finish()

	# --- Week 5: Marisol's estate sale. The sale itself is a real set piece (tests/shots/p8_set_pieces.gd);
	# here: the "found" beat on its own and the "keep it in the family" branch
	set_day(33)
	GameState.money = 900
	VN.play("ch2_marisol_sale", "found")
	await wait(1.2)
	await shot("ch2_marisol_found")
	await choice_wait()
	await shot("ch2_marisol_choice")
	choices = ["Keep it in the family"]
	await finish()
	check(GameState.flag("creamer_left_with_family") != null, "creamer left with the family")

	# --- Week 7: Ike's cart at the thrift store
	VN.play("w7_ike_cart")
	await wait(1.2)
	await shot("w7_ike_cart")
	choices = []
	await finish()

	# --- Week 9: Vivian's truce
	set_day(58)
	VN.play("w9_vivian_truce")
	await wait(1.2)
	await choice_wait()
	await shot("w9_truce_choice")
	choices = ["together", "partner", "Together", "Partner", "deal"]
	await finish()

	# --- (the finale itself is a real auction: see tests/shots/p8_finale.gd)
	# Ending after losing the vase to the city dealer, three pieces home
	await hub("rich")
	set_day(84)
	GameState.set_flag("finale_result", "lost_panama")
	GameState.set_flag("finale_done", 1)
	GameState.refresh_story_flags()
	# --- Ending (variant chosen by the flags the finale left)
	VN.play("ending")
	await wait(1.4)
	await shot("ending_open")
	await until("", 12)
	await shot("ending_mid")
	await finish()
	var verdict := str(GameState.flag("ending_verdict"))
	check(verdict != "" and verdict != "<null>", "ending verdict set: " + verdict)
	EndCard_present("season", verdict)
	await wait(1.6)
	await shot("end_card_season")
	_close_modals()
	await wait(0.4)

	# --- Missed rent, then the game-over card
	await hub("midgame")
	VN.play("rent_scenes", "missed")
	await wait(1.2)
	await shot("rent_missed_dot")
	await finish()
	VN.play("rent_scenes", "gameover")
	await wait(1.2)
	await shot("rent_gameover_dot")
	await finish()
	EndCard_present("game_over", "")
	await wait(1.6)
	await shot("end_card_gameover")

func EndCard_present(k: String, v: String) -> void:
	var EC = load("res://scenes/hub/end_card.gd")
	EC.present(k, v)

func _close_modals() -> void:
	for c in (Engine.get_main_loop() as SceneTree).root.get_children():
		if c is PModal:
			c.queue_free()

func set_day(d: int) -> void:
	GameState.day = d
	GameState.time_changed.emit(d, GameState.minute)
	GameState.day_started.emit(d)
