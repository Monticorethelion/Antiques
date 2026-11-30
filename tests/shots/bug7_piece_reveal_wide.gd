extends "res://tools/shot_script_base.gd"
## Bug tracker #7: the hatbox close-up fills a wide phone screen, centred, nothing peeking out.
const PieceReveal := preload("res://scenes/hub/piece_reveal.gd")

func run():
	GameState.load_preset("midgame")
	await goto("office")
	await wait(0.8)
	tree.root.size = Vector2i(1560, 720)
	await wait(0.5)
	print("viewport now: ", tree.root.get_visible_rect())
	PieceReveal.present("sugar_bowl")
	await wait(1.6)
	await shot("sugar_bowl_wide")
	tree.root.size = Vector2i(1280, 720)
	await wait(0.5)
	await shot("sugar_bowl_1280")
	return failures
