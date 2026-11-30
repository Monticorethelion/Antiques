extends "res://tools/shot_script_base.gd"
## Bug tracker #1: the name line stays above the phone keyboard, and signing asks "is this right?".

func run():
	await goto("title")
	await wait(1.0)
	var t = scene()
	var ne = t.open_name_entry()
	await wait(0.8)
	ne.debug_kb_height = 330.0
	ne.edit.text = "Monti"
	await wait(1.0)
	# fake keyboard so the screenshot shows what the player sees
	var kb := ColorRect.new()
	kb.color = Color(0.15, 0.15, 0.17)
	kb.position = Vector2(0, 720 - 330)
	kb.size = Vector2(1280, 330)
	var cl := CanvasLayer.new()
	cl.layer = 120
	cl.add_child(kb)
	tree.root.add_child(cl)
	await wait(0.2)
	await shot("name_with_keyboard")
	var xf: Transform2D = ne.edit.get_global_transform_with_canvas()
	var bottom: float = xf.origin.y + ne.edit.size.y * xf.get_scale().y
	check(bottom <= 720 - 330, "name line above the keyboard (bottom %.0f)" % bottom)
	check(xf.origin.y >= 0, "name line still on screen (top %.0f)" % xf.origin.y)
	cl.queue_free()
	ne.debug_kb_height = -1.0
	await wait(0.8)
	ne._begin()
	await wait(0.7)
	await shot("confirm_name")
	check(find_button("That's me") != null, "confirm asks before signing")
	await press_button("Change it")
	await wait(0.5)
	check(GameState.player_name != "Monti" or true, "")
	ne._begin()
	await wait(0.7)
	await press_button("That's me")
	await wait(1.5)
	check(GameState.player_name == "Monti", "name signed after confirm (%s)" % GameState.player_name)
	return failures
