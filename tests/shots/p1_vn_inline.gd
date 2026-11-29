extends "res://tools/shot_script_base.gd"
## P1 inline VN overlay (VN.say / VN.ask / VN.show_char with no VN background) composited over a
## busy, live gameplay scene: booth backdrop, TopBar HUD, brass action buttons, price tags.
## Checks that the stage scrim pauses the scene (blur + ink gradient), busts sit on floor pools, and
## no underlying button competes with the dialogue box or the choice cards.

var mock: Control

func _build_mock() -> void:
	if tree.current_scene:
		tree.current_scene.queue_free()
	mock = Control.new()
	mock.set_anchors_preset(Control.PRESET_FULL_RECT)
	mock.size = Vector2(1280, 720)
	tree.root.add_child(mock)
	tree.current_scene = mock
	var bg := TextureRect.new()
	if ResourceLoader.exists("res://art/backgrounds/booth.svg"):
		bg.texture = load("res://art/backgrounds/booth.svg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	mock.add_child(bg)
	var bar := TopBar.new()
	bar.title = "Your Booth"
	bar.show_back = true
	mock.add_child(bar)
	var col := VBoxContainer.new()
	col.position = Vector2(40, 140)
	col.add_theme_constant_override("separation", 14)
	mock.add_child(col)
	for v in [["Open booth", "money"], ["Rearrange", "teal"], ["Reprice all", "wood"], ["Swapline", "plum"]]:
		col.add_child(BrassButton.make(v[0], v[1], 240))
	var xs := [430, 600, 770, 940, 1110]
	var prices := [18, 45, 120, 9, 275]
	for i in xs.size():
		var t := PriceTag.make(prices[i])
		t.position = Vector2(xs[i] - 56, 330 + (i % 2) * 60)
		mock.add_child(t)
	var row := HBoxContainer.new()
	row.position = Vector2(780, 610)
	row.add_theme_constant_override("separation", 16)
	mock.add_child(row)
	row.add_child(BrassButton.make("End day", "danger", 200))
	row.add_child(BrassButton.make("Workshop", "sage", 200))

func run() -> void:
	GameState.new_game()
	GameState.player_name = "Robin"
	PatinaSettings.text_speed = 1.0
	_build_mock()
	await wait(1.0)
	await shot("booth_scene_bare")
	# one speaker
	VN.show_char("ike", "neutral", "left")
	VN.say("ike", "You're putting a [b]$275[/b] tag on that? Bold. I like bold.")
	await wait(1.3)
	await shot("inline_say_one_speaker")
	await tap(Vector2(640, 660))
	await wait(0.2)
	# two on stage
	VN.show_char("ike", "smile", "left")
	VN.show_char("benny", "smile", "right")
	VN.say("benny", "Inline [b]VN.say()[/b] from gameplay code — the booth waits politely behind us.")
	await wait(1.3)
	await shot("inline_say_two_characters")
	await tap(Vector2(640, 660))
	await wait(0.15)
	VN.say("ike", "Hmph. Polite. That's new for this place.", "annoyed")
	await wait(1.3)
	await shot("inline_listener_dimmed")
	await tap(Vector2(640, 660))
	await wait(0.2)
	# ask with a speaker portrait
	var res := [-1]
	VN.show_char("benny", "thinking", "right")
	var f := func(): res[0] = await VN.ask("So, partner — what's first?", ["Hit the thrift store", "Check the booth", "Coffee. Obviously."], "benny")
	f.call()
	await wait(1.2)
	await shot("inline_ask_with_portrait")
	await press_button("Coffee")
	await wait(1.0)
	check(res[0] == 2, "ask returned index")
	await wait(0.6)
	check(not VN.active, "VN closed after inline lines")
	await shot("scene_restored")
	# choice-only ask (no prompt, no portrait): lighter scrim
	var r2 := [-1]
	var g := func(): r2[0] = await VN.ask("", ["Accept $40", "Counter at $55", "Walk away"])
	g.call()
	await wait(1.0)
	await shot("inline_choice_only_light")
	await press_button("Counter")
	await wait(1.0)
	check(r2[0] == 1, "choice-only ask returned index")
	# narration-only line
	VN.say("", "A bell over the booth door jingles. Someone's browsing the teacups.")
	await wait(1.2)
	await shot("inline_narration_only")
	await tap(Vector2(640, 660))
	await wait(0.6)
	# silhouette placeholder over the live scene
	VN.show_char("mystery_customer", "thinking", "center")
	VN.say("mystery_customer", "Is this the one with the bluebird teacups? I've been looking for weeks.")
	await wait(1.3)
	await shot("inline_placeholder_customer")
	await tap(Vector2(640, 660))
	await wait(1.0)
