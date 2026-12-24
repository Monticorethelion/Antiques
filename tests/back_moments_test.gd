extends "res://tests/settings_everywhere_test.gd"
## The phone's Back at awkward moments: on arriving, in a conversation, at night, over a question, on the card
## that asks your name. It never skips story, answers for you or leaves a talk hanging.

func run() -> void:
	GameState.autosave_enabled = false
	await _arrivals()
	await _night()
	await _hidden_text()
	await _talk()
	await _quit()
	await _name()
	print("back moments: every section ran (%d failures)" % failures)

func _up() -> Array:
	return tree.get_nodes_in_group("patina_modal").filter(func(m): return not m.is_queued_for_deletion())

func _names(up: Array) -> String:
	return str(up.map(func(m): return m.title_text if m is ConfirmDialog else str(m.get_script().resource_path).get_file()))

## Back as soon as a place has faded in, before anybody speaks. Whatever it asks: yes.
func _arrivals() -> void:
	for at in ["venue_auction", "venue_estate", "venue_auction, no sale", "venue_estate, no sale", "office"]:
		var key: String = at.get_slice(",", 0)
		var shut: bool = at != key
		await _fresh()
		if key == "office":
			GameState.flags.erase("office_intro_done")
		elif shut:
			while GameState.venue_open(key.trim_prefix("venue_")):
				GameState.day += 1
		else:
			GameState.force_open(key.trim_prefix("venue_"))
		await goto("hub", {"skip_flow": true})
		Router.goto(key, {"no_travel": true})
		await Router.scene_changed
		while Router._busy:
			await tree.process_frame
		check(not VN.active, "%s: nobody has spoken yet" % at)
		Router.handle_back()
		for i in 100:
			if VN.active:
				break
			await tree.process_frame
		await wait(0.8)
		for m in _up():
			m.close(true)
		var quiet := 0
		for i in 160:
			quiet = 0 if VN.active or not _up().is_empty() else quiet + 1
			if quiet > 15:
				break
			_tap_on()
			await wait(0.05)
		check(not VN.active and VN._hold == 0, "%s: the talk comes to its end" % at)
		check(not GameState.hold_saves, "%s: the day can be saved" % at)
		eq(Router.current_key, "hub" if shut else key, "%s: Back skipped nothing" % at)
		VN._hold = 0
		await VN.close()

## Back all through the night and the morning after it: nothing asks whether to close the game.
func _night() -> void:
	await _fresh()
	GameState.day = 23
	GameState.minute = GameState.DAY_END
	await goto("hub", {"skip_flow": true})
	var h = scene()
	h.skip_call = true
	h._night()
	var asked := []
	for i in 200:
		if not h.busy:
			break
		if Router.handle_back() == "blocked":
			_tap_on()
		for m in _up():
			if m is ConfirmDialog and m.title_text == "Close Patina?":
				asked.append("day %d" % GameState.day)
				m.close(false)
		await wait(0.2)
	eq(GameState.day, 24, "the night went by")
	check(not h.busy, "and the map is yours")
	eq(asked, [], "'Close Patina?' was asked behind the night")

## With Auto or Skip on, a line nobody can see waits.
func _hidden_text() -> void:
	await _fresh()
	await goto("hub", {"skip_flow": true})
	var pace := [PatinaSettings.auto_delay, PatinaSettings.text_speed]
	PatinaSettings.auto_delay = 0.0
	PatinaSettings.text_speed = 1.0
	for mode in ["Auto", "Skip"]:
		var said := []
		var note := func(_who: String, t: String): said.append(t)
		VN.line_shown.connect(note)
		_say_lines(12)
		await wait(0.3)
		VN.set_ui_hidden(true)
		if mode == "Auto":
			VN.set_auto(true)
		else:
			VN.set_skip(true)
		await wait(3.0)
		eq(said.size(), 1, "%s: lines gone by with the text hidden" % mode)
		await tap(tree.root.get_visible_rect().size * Vector2(0.5, 0.9))
		check(not VN.ui_hidden, "%s: a tap brings the text back" % mode)
		await _until(func(): return said.size() > 1)
		VN.line_shown.disconnect(note)
		VN.set_skip(true)
		await _until(func(): return not VN.active)
		await wait(0.4)
	PatinaSettings.auto_delay = pace[0]
	PatinaSettings.text_speed = pace[1]

func _say_lines(n: int) -> void:
	VN.begin()
	for i in n:
		await VN.say("dot", "Line %d." % (i + 1))
	await VN.finish()

## In a conversation Back closes the Log and brings hidden text back, and does no more than that.
func _talk() -> void:
	await _fresh()
	await goto("hub", {"skip_flow": true})
	_say_lines(1)
	await wait(1.0)
	var state := VN._state
	VN.open_history()
	await wait(0.4)
	Router.handle_back()
	await wait(0.4)
	check(not VN._history_panel.visible and not VN._modal, "Back closes the Log")
	VN.set_ui_hidden(true)
	await wait(0.3)
	Router.handle_back()
	check(not VN.ui_hidden, "Back brings the text back")
	eq(Router.handle_back(), "blocked", "and leaves the story alone")
	check(VN.active and VN._state == state, "the line is still up")
	VN._history_panel.visible = false
	VN._modal = false
	VN.set_ui_hidden(false)
	await settle()

## Back on "Close Patina?" keeps playing, as in any other question.
func _quit() -> void:
	await _fresh()
	await goto("hub", {"skip_flow": true})
	for i in 2:
		eq(Router.handle_back(), "quit?", "Back on the map asks first")
		await wait(0.5)
		Router.handle_back()
		await wait(0.4)
		eq(_names(_up()), "[]", "Back again means no")
		for m in _up():
			m.close(false)
		await wait(0.4)

## The card that asks your name has a Back button; the phone's does the same.
func _name() -> void:
	await goto("title")
	var card: PModal = scene().open_name_entry()
	await wait(0.6)
	card.edit.text = "Sam"
	card._begin()
	await wait(0.5)
	Router.handle_back()
	await wait(0.4)
	check(_up() == [card], "Back at 'Sign as Sam?' goes back to the card: %s" % _names(_up()))
	Router.handle_back()
	await wait(0.4)
	eq(_names(_up()), "[]", "and from the card to the title")
	eq(Router.current_key, "title", "where no game has begun")
	for m in _up():
		m.close(null)
	await wait(0.4)
