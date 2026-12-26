extends "res://tools/test_base.gd"
## The app closed while a Swapline seller says goodbye: the piece is paid for and yours, and the chat knows it, so
## it can't be collected and paid for again.
## Run: tools/test.sh tests/swapline_pickup_paid_test.gd

const Pickup := preload("res://scenes/venues/online/swap_pickup.gd")

func _until(what: String, ready: Callable, play: Callable) -> void:
	for i in 600:
		if ready.call():
			return
		if VN._choice.visible:
			VN._choice._on_pick(0)
		elif VN.active:
			VN._advance()
		else:
			play.call()
		await wait(0.05)
	check(false, "waited too long for " + what)

func run() -> void:
	GameState.load_preset("midgame")
	for b in load("res://scenes/hub/story_director.gd").beats():
		GameState.set_flag("beat_" + str(b.id), true)
	GameState.autosave_enabled = true
	GameState.day = 20
	GameState.minute = 600
	GameState.money = 4000
	Engine.time_scale = 5.0
	await goto("venue_online")
	var s = scene()
	await _until("the phone", func(): return not s._busy, func(): pass)
	var l: Dictionary = s.listings.filter(func(x): return not str(x.persona) in ["scammer", "flaky"])[0]
	var chat: Dictionary = s.app.chat_for(l)
	chat.status = "agreed"
	chat.agreed = 40
	var id := str(l.inst.id)
	var had := GameState.inventory.size()
	s.start_pickup(l)
	await _until("the money", func(): return GameState.money == 3960, func():
		for p in s.get_children():
			if p.get_script() == Pickup:
				if p._waiting:
					p._advance.emit()
				elif p._choices.get_child_count() > 0:
					p._chosen.emit(1))
	# closed here, and opened again
	Router.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	GameState.autosave_enabled = false
	GameState.new_game()
	check(GameState.load_game(0), "there's a day to continue")
	eq([GameState.money, GameState.inventory.size()], [3960, had + 1], "paid for and yours")
	await goto("venue_online")
	s = scene()
	check(s.listings.any(func(x): return str(x.id) == str(l.id) and str(x.inst.id) == id), "the same listings")
	eq(s.app.status_of(l), "done", "the chat knows it's bought")
	eq(int(s.app.chat_for(l).agreed), 40, "...and for how much")
	check(str(s.app.chat_for(l).msgs).contains("Picked up · paid $40"), "...and says so")
	Engine.time_scale = 1.0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 0))
