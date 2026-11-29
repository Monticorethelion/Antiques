extends "res://tools/shot_script_base.gd"
## Integration: walk every routed scene (midgame preset), then list orphan nodes (nodes created but never
## put in the tree or freed: each Label among them leaks a TextServer ShapedText at exit).

func run() -> void:
	GameState.load_preset("midgame")
	for key in Router.SCENES.keys():
		await goto(key)
		await wait(0.8)
	await goto("hub")
	await wait(1.0)
	await shot("hub_after_tour")
	print("ORPHANS BEGIN")
	Node.print_orphan_nodes()
	print("ORPHANS END")
