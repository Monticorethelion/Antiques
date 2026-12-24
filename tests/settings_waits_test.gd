extends "res://tests/settings_everywhere_test.gd"
## Settings opened from the gear while something is on its way: it comes once Settings is closed.

func run() -> void:
	GameState.autosave_enabled = false
	await _friends()
	print("settings waits: every section ran (%d failures)" % failures)

func _up() -> Array:
	return tree.get_nodes_in_group("patina_modal").filter(func(m): return not m.is_queued_for_deletion())

func _names(up: Array) -> String:
	return str(up.map(func(m): return m.title_text if m is ConfirmDialog else str(m.get_script().resource_path).get_file()))

## What a friend says, and the card for a new tier, have their time once Settings is closed.
func _friends() -> void:
	await _fresh()
	await goto("booth")
	await settle()
	var fc = GameState.friend_chat()
	fc.enabled = true
	for npc in ["ike", "dot", "june", "benny", "marisol"]:
		if not fc.open_chat(npc).is_empty():
			break
	await wait(0.4)
	var slip = fc._slip
	check(slip != null, "a friend has something to say")
	slip._t = (slip.VISIT_SECS if slip.visit_txt != "" or slip.gift_txt != "" else slip.SECS) * PatinaSettings.extra_time() - 0.5
	gear().open()
	await wait(1.5)
	check(is_instance_valid(slip) and not slip._gone, "what they say waits for Settings to close")
	Router.handle_back()
	await wait(1.2)
	check(not is_instance_valid(slip), "and goes by itself afterwards")
	await goto("hub", {"skip_flow": true})
	await wait(0.8)
	GameState.friendship_tier_up.emit("dot", 2)
	await _until(func(): return fc.card() != null)
	fc._card_t = fc.CARD_SECS * PatinaSettings.extra_time() - 0.5
	gear().open()
	await wait(1.5)
	check(fc.card() != null, "so does the card for closer friends")
	Router.handle_back()
	await wait(1.0)
	check(fc.card() == null, "and it goes by itself too")
	fc.enabled = false
