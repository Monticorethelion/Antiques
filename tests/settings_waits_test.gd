extends "res://tests/settings_everywhere_test.gd"
## Settings opened from the gear while something is on its way: it comes once Settings is closed.

const TrendCard := preload("res://scenes/hub/trend_card.gd")
const EveningSummary := preload("res://scenes/hub/evening_summary.gd")

func run() -> void:
	GameState.autosave_enabled = false
	await _friends()
	await _morning()
	await _day_over()
	await _how_to()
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

## Monday, the Gazette due, news overnight: the gear is tapped as the map comes up.
func _morning() -> void:
	await _fresh()
	while (GameState.day - 1) % 7 != 0:
		GameState.day += 1
	GameState.minute = 480
	GameState.pending_events = [{"type": "favour_news", "lines": ["Benny's page sold the lamp.", "June found what you asked for."]}]
	await goto("hub")
	await tap(gear().get_global_rect().get_center())
	await wait(3.0)
	check(_up().size() == 1 and panel() != null and not VN.active, "the morning waits for Settings: %s" % _names(_up()))
	Router.handle_back()
	await _until(func(): return _up().any(func(m): return m is TrendCard))
	check(panel() == null, "then the Gazette comes")
	await settle(func(): return not scene().busy)

## On the map with the day already over, the evening ledger is about to open.
func _day_over() -> void:
	for by in ["gear", "Back"]:
		await _fresh()
		GameState.minute = GameState.DAY_END
		await goto("hub")
		scene().skip_call = true
		await _until(func(): return tree.get_nodes_in_group("patina_toast").any(func(t): return t.message.begins_with("The day is over")))
		if by == "gear":
			gear().open()
			await wait(1.5)
			check(_up().size() == 1 and panel() != null, "the evening waits for Settings: %s" % _names(_up()))
		Router.handle_back()
		await _until(func(): return _up().any(func(m): return m is EveningSummary))
		check(_up().size() == 1, "%s: then the ledger comes, by itself: %s" % [by, _names(_up())])
		for m in _up():
			m.close(null)
		await wait(0.4)

## The card on how a job is done, the first time.
func _how_to() -> void:
	await _fresh()
	GameState.set_flag("ws_tut_force")
	await goto("workshop")
	scene()._first_time_howto("clean")
	gear().open()
	await wait(1.0)
	check(_up().size() == 1 and panel() != null, "the how-to waits for Settings: %s" % _names(_up()))
	Router.handle_back()
	await wait(1.0)
	check(_up().size() == 1 and panel() == null, "then it comes: %s" % _names(_up()))
	Router.handle_back()
	await wait(0.4)
