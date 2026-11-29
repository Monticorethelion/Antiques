extends "res://tools/shot_script_base.gd"
## Visits every routed scene with the midgame preset and screenshots it.

func run() -> void:
	GameState.load_preset("midgame")
	for key in Router.SCENES.keys():
		await goto(key)
		await wait(0.6)
		await shot(key)
