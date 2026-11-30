extends "res://tools/shot_script_base.gd"
## P1 title screen: menu, settings, credits, name entry, and New Game -> hub.

func run() -> void:
	PatinaSettings.text_speed = 0.55
	if tree.current_scene == null or tree.current_scene.scene_file_path != "res://scenes/title/title.tscn":
		await goto("title")
	await wait(2.4)
	await shot("title")
	await wait(1.5)
	await shot("title_later")
	await press_button("Settings")
	await wait(1.1)
	await shot("settings")
	await press_button("Done")
	await wait(0.4)
	await press_button("Credits")
	await wait(0.8)
	await shot("credits")
	await press_button("Close")
	await wait(0.4)
	await press_button("New Game")
	await wait(0.8)
	# a save left by an earlier run brings up the overwrite confirm first
	if find_button("Start fresh") != null:
		await shot("new_game_confirm")
		await press_button("Start fresh")
		await wait(0.8)
	await shot("name_entry_empty")
	await press_button("Sign & Begin")
	await wait(0.5)
	await shot("name_entry_needs_name")
	await wait(2.0)
	await press_button("Robin")
	await wait(0.3)
	await shot("name_entry_filled")
	await press_button("Sign & Begin")
	await wait(0.7)
	await press_button("That's me")   # #1: name confirmation
	await wait(1.4)
	check(GameState.player_name == "Robin", "player name set")
	check(Router.current_key == "hub", "routed to hub")
	await shot("after_new_game_hub")
