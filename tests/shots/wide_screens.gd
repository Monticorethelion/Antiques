extends "res://tools/shot_script_base.gd"
## Tracker #9: every main screen at the test phones' aspect (Pixel 6 / Galaxy S24 ~ 1560-1600 x 720).

func run():
	GameState.load_preset("midgame")
	tree.root.size = Vector2i(1600, 720)
	await wait(0.3)
	for k in (["hub"] if OS.get_environment("WIDE_ONLY") == "hub" else ["title", "hub", "booth", "workshop", "office", "notebook", "venue_thrift", "venue_auction"]):
		await goto(k)
		await wait(1.0)
		for i in 8:
			if not VN.active:
				break
			await advance_dialogue(1, 0.3)
		await wait(0.4)
		await shot("wide_" + k)
	return failures
