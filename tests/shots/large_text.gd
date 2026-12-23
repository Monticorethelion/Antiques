extends "res://tools/shot_script_base.gd"
## "Larger story text" on: Settings from the title and from inside a conversation, a long line, choices, the
## Log, a haggle, a friend's chat slip and a pop-up. Run it at 1280x720, 1600x720 and 1280x1153 (--resolution).

const BL := preload("res://scenes/booth/booth_logic.gd")

func large(on: bool) -> void:
	PatinaSettings.large_text = on
	PatinaSettings.apply()

func close_modal() -> void:
	tree.get_nodes_in_group("patina_modal")[-1].close()
	await wait(0.4)

func run() -> void:
	PatinaSettings.ensure_loaded()
	PatinaSettings.text_speed = 1.0
	large(false)
	await goto("title")
	await wait(0.6)
	SettingsPanel.open()
	await wait(0.6)
	await shot("title_settings_off")
	find_button("Larger story text").button_pressed = true
	await wait(0.5)
	await shot("title_settings_on")
	await close_modal()
	GameState.load_preset("midgame")
	GameState.player_name = "Robin"
	VN.begin()
	VN.set_bg("mall_interior")
	VN.show_char("ike", "smile", "left")
	VN.show_char("dot", "neutral", "right")
	VN.say("ike", "Welcome to Second Chances.")
	await wait(1.2)
	await shot("short_line")
	VN._advance()
	VN.say("dot", "Rules are simple. Door goes up, you get a look from the doorway. No stepping in, no touching. Then we bid, and whoever is left standing owns the lot, mice and all, and has it out of there by Sunday night.", "thinking")
	await wait(0.8)
	await shot("long_line")
	VN._open_options()
	await wait(0.6)
	await shot("settings_in_conversation")
	await close_modal()
	VN._advance()
	VN.ask("So what do you say? I can hold it until Friday, but after that it goes out on the floor with everything else, and I can't promise anybody anything.",
		["Hold it until Friday, please", "Can I pay half now and half when the rent's done?", "Let it go"], "ike")
	await wait(1.2)
	await shot("choices")
	VN._choice._on_pick(1)
	await wait(1.4)
	VN.open_history()
	await wait(0.6)
	await shot("history")
	VN._history_panel.close()
	await wait(0.4)
	for i in 14:
		VN.history.append({"who": ["dot", "ike", "you", ""][i % 4], "name": ["Dot", "Ike", "Robin", ""][i % 4], "color": Palette.cast_color("dot"),
			"text": "Every line said so far is in here, one below the other, and a long one takes a second row or even a third when it has to."})
	VN.open_history()
	await wait(0.6)
	await shot("history_long")
	VN._history_panel.close()
	await wait(0.4)
	VN.show_char("benny", "smile", "center")
	VN.ask("", ["Sit with them a while", "Not today", "Ask about the clock", "Leave"])
	await wait(1.2)
	await shot("four_choices")
	VN._choice._on_pick(3)
	await wait(1.0)
	await VN.finish()
	await wait(0.6)
	ConfirmDialog.ask("A wider booth?", "Dot can move the partition along a foot for a one-off [b]$450[/b]: 12 feet of booth instead of 11. Nothing you've put out has to move.", "Rent it", "Not now", "money")
	await wait(0.6)
	await shot("pop_up")
	await close_modal()
	await goto("booth")
	await wait(0.6)
	var slip = load("res://scenes/hub/chat_slip.gd").make({"npc": "ike", "name": "Ike", "kind": "hint",
		"text": "Tuesday's the day. The truck comes before nine and nobody's awake enough to look under the coats."})
	slip.visit_txt = "Sit with Ike a while"
	slip.visit_note = "+5 warmth"
	slip.grow_up = true
	slip.position = Vector2(16, tree.root.get_visible_rect().size.y - 90)
	tree.root.add_child(slip)
	await wait(0.6)
	await shot("chat_slip")
	slip.free()
	var h = load("res://scenes/booth/haggle_view.gd").new()
	var it: Dictionary = GameState.inventory[0]
	it["ask_price"] = 60
	h.setup(BL.defs().keys()[0], it, BL.neg_start(BL.defs().keys()[0], it, 60, RandomNumberGenerator.new()), 5)
	tree.root.add_child(h)
	await wait(1.0)
	h._box.show_line("Mabel", Color("#7a6a8a"), "My grandmother had the very same one on her dresser, next to the good brush, and she never once let me touch it. Would you take forty for it, if I promise to?")
	await wait(0.4)
	await shot("haggle")
	h.queue_free()
	large(false)
