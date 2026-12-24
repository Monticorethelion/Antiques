extends "res://tools/test_base.gd"
## For tests that go to a sale, a shop or a pickup: sets the day up, and taps through what's said on the way.

func day(d: int, minute := 600, money := 4000) -> void:
	GameState.autosave_enabled = false
	GameState.load_preset("midgame")
	for b in load("res://scenes/hub/story_director.gd").beats():
		GameState.set_flag("beat_" + str(b.id), true)
	GameState.day = d
	GameState.minute = minute
	GameState.money = money
	GameState.friend_chat().enabled = false
	Engine.time_scale = 5.0

## Also when the game is on its way somewhere by itself.
func goto(key: String, params: Dictionary = {}) -> void:
	while Router._busy:
		await wait(0.05)
	Router.goto(key, params)
	while Router._busy:
		await wait(0.05)
	await wait(0.3)

## Taps through what's said until `ready`. At a choice it takes the answer with `pick` in it, else the first.
func until(what: String, ready: Callable, pick := "") -> void:
	for i in 1500:
		if ready.call():
			return
		if VN._choice.visible:
			var n := 0
			for c in VN._choice._cards:
				if pick != "" and pick in str(c.text):
					n = VN._choice._cards.find(c)
			VN._choice._on_pick(n)
		elif VN.active:
			VN._advance()
		else:
			for m in tree.get_nodes_in_group("patina_modal"):
				if m is PModal and not m._closing:
					m.close(m.dismiss_result)
		await wait(0.05)
	check(false, "waited too long for " + what)

## A set piece of the story's, opened over the hub. Await until its own `ready`.
func set_piece(path: String, script_id: String) -> Control:
	await goto("hub", {"skip_flow": true})
	var layer := CanvasLayer.new()
	scene().add_child(layer)
	var enc = load(path).new()
	enc.script_id = script_id
	layer.add_child(enc)
	enc.play(0)
	return enc
