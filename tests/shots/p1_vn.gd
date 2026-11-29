extends "res://tools/shot_script_base.gd"
## P1 VN demo walkthrough (data/story/_p1_demo.vn): narration, one speaker, 2-3 characters,
## typewriter mid-line, choice menu, history panel, hidden UI, options, inline say/ask API.

var lines := 0

func _count(_s, _t) -> void:
	lines += 1

## Advance to the next line (completing the current one first), then let it settle.
func next(settle: float = 0.6) -> void:
	var before := lines
	if VN._state == 1:
		await tap(Vector2(640, 660))
		await wait(0.08)
	await tap(Vector2(640, 660))
	for i in 40:
		if lines != before or not VN.active or VN._choice.visible:
			break
		await wait(0.1)
	await wait(settle)

func run() -> void:
	GameState.new_game()
	GameState.player_name = "Robin"
	VN.line_shown.connect(_count)
	PatinaSettings.text_speed = 1.0
	VN.play("_p1_demo")
	await wait(1.6)
	await shot("narration_exterior")
	await next(1.4)
	await shot("one_speaker_dot")
	await next()
	await next(0.9)
	await shot("two_characters_benny_speaks")
	await next()
	await shot("two_characters_dot_speaks")
	await next()
	await next(0.9)
	await shot("three_characters_vivian")
	PatinaSettings.text_speed = 0.22
	await next(0.0)
	await wait(0.5)
	await shot("typewriter_mid_line")
	PatinaSettings.text_speed = 1.0
	await next()
	await next()
	await next()
	await next(1.3)
	await shot("punch_in_name_a_price")
	await next(1.2)
	await shot("choice_menu")
	VN.open_history()
	await wait(0.6)
	await shot("history_panel")
	await press_button("Close")
	await wait(0.4)
	await press_button("Not for sale")
	await wait(0.2)
	await shot("choice_picked")
	await wait(0.8)
	await shot("after_choice")
	VN.open_history()
	await wait(0.6)
	await shot("history_with_choice")
	await press_button("Close")
	await wait(0.4)
	await press_button("Hide")
	await wait(0.5)
	await shot("hidden_ui")
	await tap(Vector2(640, 400))
	await wait(0.4)
	await press_button("Options")
	await wait(0.9)
	await shot("vn_options")
	await press_button("Done")
	await wait(0.4)
	VN.set_auto(true)
	await wait(0.2)
	await shot("auto_mode_on")
	VN.set_auto(false)
	for i in 12:
		if not VN.active:
			break
		await next(0.3)
	await wait(1.0)
	check(GameState.flag("refused_vivian") == 1, "choice effect set flag")
	check(int(GameState.relationships.get("dot", 0)) >= 2, "rel applied")
	check(GameState.flag("demo_seen") == 1, "set flag after choice")
	# inline API used by gameplay code, over a busy live gameplay scene (mock booth, see p1_vn_inline.gd)
	var mk = load("res://tests/shots/p1_vn_inline.gd").new()
	mk.tree = tree
	mk._build_mock()
	await wait(0.8)
	VN.show_char("ike", "neutral", "left")
	VN.show_char("benny", "smile", "right")
	VN.say("benny", "Inline [b]VN.say()[/b] from gameplay code works too — no script file needed.")
	await wait(1.2)
	await shot("inline_say_over_scene")
	await tap(Vector2(640, 640))
	await wait(0.3)
	await wait(0.6)
	VN.show_char("benny", "thinking", "right")
	VN.show_char("mystery_customer", "thinking", "left")   # no art: silhouette placeholder
	VN.say("mystery_customer", "No portrait drawn for me yet, so I get the tasteful silhouette.")
	await wait(1.2)
	await shot("placeholder_silhouette")
	await tap(Vector2(640, 640))
	await wait(0.3)
	var res := [-1]
	VN.show_char("benny", "smile", "right")
	var f := func(): res[0] = await VN.ask("So, partner — what's first?", ["Hit the thrift store", "Check the booth", "Coffee. Obviously."], "benny")
	f.call()
	await wait(1.0)
	await shot("inline_ask")
	await press_button("Coffee")
	await wait(1.2)
	check(res[0] == 2, "ask returned index")
	await wait(0.5)
	check(not VN.active, "VN closed after inline lines")
