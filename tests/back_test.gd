extends "res://tools/test_base.gd"
## The system Back button in the middle of something: it never walks away from a unit you've paid for, a
## piece in your hands goes back on the bench, and no save is written with the money gone and nothing bought.

func run() -> void:
	await _toasts()
	await _auction()
	await _workshop()
	_saves()
	_inks()
	print("back: every section ran (%d failures)" % failures)

func _auction() -> void:
	GameState.load_preset("midgame")
	GameState.money = 2600
	GameState.set_flag("p5_met_gus")
	GameState.force_open("auction")
	await goto("venue_auction", {"no_travel": true})
	var s = scene()
	for i in 300:
		if not VN.active and s.current_view != null:
			break
		if VN._choice.visible:
			VN._choice._on_pick(0)
		elif VN.active:
			VN._advance()
		await wait(0.05)
	check(s.current_view != null, "the run sheet is up")
	s.results[s.cur] = {"status": "won", "winner": "you", "price": 100, "note": ""}
	GameState.hold_saves = true
	GameState.spend(100, "Storage unit")
	var had := GameState.inventory.size()
	s._uncover_current(100)
	await frames(3)
	eq(Router.handle_back(), "blocked", "Back while unpacking a unit you've paid for")
	await wait(0.6)
	check(scene() == s and is_instance_valid(s.current_view), "you're still at the unit")
	var kept: Array = s.units[s.cur].items.slice(0, 2)
	s.current_view.finished.emit({"kept": kept, "dumped": [], "cost": 0, "minutes": 15, "gut": {}})
	await frames(3)
	eq(GameState.inventory.size(), had + 2, "what you kept comes home")
	check(not GameState.hold_saves, "and the day can be saved again")
	s._swap(null)
	Toast.clear_all(true)

func _workshop() -> void:
	GameState.load_preset("midgame")
	GameState.set_flag("ws_intro_done")
	await goto("workshop")
	var s = scene()
	for it in GameState.inventory:
		if int(it.dirt) > 20:
			s.select(str(it.uid), false)
			if s.blocked_reason("clean") == "":
				break
	check(s.open_game("clean") != null, "a piece is on the mat")
	await wait(0.4)
	eq(Router.handle_back(), "scene", "Back with a piece in your hands")
	await wait(0.5)
	check(scene() == s and s.last_overlay == null and not s.busy, "puts it down and stays at the bench")
	eq(Router.handle_back(), "scene", "and Back again")
	await wait(1.2)
	check(scene() != s, "goes home")

func _toasts() -> void:
	Toast.clear_all(true)
	var up := Toast.show_toast("Up already", "info", "", 0.6)
	var own := load("res://scenes/booth/booth_logic.gd").note("The booth's own stack") as Toast
	await wait(0.2)
	var m := PModal.new()
	tree.root.add_child(m)
	await wait(0.8)
	check(is_instance_valid(up) and not up.visible and not own.visible, "a message steps aside for a pop-up, and keeps")
	m.close()
	await wait(0.4)
	check(is_instance_valid(up) and up.visible, "and is back when it closes")
	var clock := Node.new()
	clock.add_to_group("toasts_wait")
	tree.root.add_child(clock)
	var later := Toast.show_toast("Later", "info")
	var now := Toast.show_toast("Not enough cash.", "bad")
	await wait(0.2)
	check(not later.visible and now.visible, "against the clock only a warning shows")
	clock.free()
	await wait(0.3)
	check(later.visible, "the rest after it")
	VN._open()
	check(not later.visible, "off the face of someone who starts to speak")
	await VN.close()
	await wait(0.4)
	check(is_instance_valid(later) and later.visible, "and back when they're done")
	await wait(2.6)
	check(not is_instance_valid(later), "for the time it had left, not all over again")
	Toast.clear_all(true)
	var many: Array = range(3).map(func(i): return Toast.show_toast("Message %d" % i))
	var warn := Toast.show_toast("Not enough cash.", "bad")
	await wait(0.3)
	check(many[0].visible and many[1].visible and not many[2].visible, "two messages at a time")
	check(warn.visible, "but a warning doesn't queue")
	many[0].dismiss()
	await wait(0.5)
	check(many[2].visible, "the next one follows when one goes")
	Toast.clear_all(true)

func _saves() -> void:
	var path := ProjectSettings.globalize_path(GameState.SAVE_PATH % 7)
	GameState.money = 111
	GameState.save_game(7)
	GameState.money = 222
	GameState.save_game(7)
	check(GameState.has_save(7) and not FileAccess.file_exists(path + ".new"), "a save replaces the one before it, whole")
	eq(int(GameState.save_info(7).get("money", 0)), 222, "with today's money")
	DirAccess.remove_absolute(path)

func _inks() -> void:
	for c in [Palette.MONEY, Palette.ROSE, Palette.SAGE, Palette.BRASS_DARK, Palette.DANGER, Palette.TEAL]:
		check(Palette.contrast(Palette.ink(c), Palette.PAPER_DARK) >= 4.45, "%s reads as words on the darker paper" % c.to_html(false))
	eq(Palette.ink(Palette.INK), Palette.INK, "a colour that already reads stays as it is")
