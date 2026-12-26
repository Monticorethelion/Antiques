extends "res://tools/test_base.gd"
## The app closed in the middle of a story scene (Android does it to an app in the background): the save has the
## day as it was before the scene, so the scene plays again whole. Once it's over, the save has it and what it gave.

const SD := preload("res://scenes/hub/story_director.gd")
const VenueGate := preload("res://scenes/hub/venue_gate.gd")

var _over := false

func run() -> void:
	GameState.autosave_enabled = true
	Engine.time_scale = 5.0
	await sections()
	Engine.time_scale = 1.0
	GameState.autosave_enabled = false
	drop_save()
	print("story saves: every section ran (%d failures)" % failures)

func sections() -> void:
	await _opening()
	print("the opening: done")
	_lost_opening()
	await _evening()
	print("the evening: done")
	await _set_piece()

func leave_app() -> Dictionary:
	Router.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var d = JSON.parse_string(FileAccess.get_file_as_string(GameState.SAVE_PATH % 0))
	return d if d is Dictionary else {}

func drop_save() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 0))

## Starts `play` without waiting for it: _over turns true when it ends.
func start(play: Callable) -> void:
	_over = false
	await play.call()
	_over = true

## Taps through whatever is up: a line, a choice (the first), a card.
func tap_on() -> void:
	if VN._choice.visible:
		VN._choice._on_pick(0)
	elif VN.active:
		VN._advance()   # the line in full
		VN._advance()   # and the next one
	for m in tree.get_nodes_in_group("patina_modal"):
		if m is ConfirmDialog:
			m.close(true)
		elif m is PModal:
			m.close(m.dismiss_result)
		elif m.has_method("close"):
			m.close()
	await wait(0.04)

func to_a_line() -> bool:
	for i in 600:
		if VN.active and VN._state > 0:
			return true
		await tap_on()
	return false

## Reads the scene that's up to its end.
func read_on() -> void:
	for i in 3000:
		if not VN.active:
			return
		VN.set_skip(true)
		await tap_on()
	check(false, "the scene never ends")

func play_out() -> void:
	for i in 3000:
		if _over:
			return
		VN.set_skip(VN.active)
		await tap_on()

## `play` is left in the middle, then played to its end. seen(save) = the save has the scene behind it.
func kept_whole(what: String, play: Callable, seen: Callable) -> void:
	var cash := GameState.money + 77   # made earlier today, not saved yet
	GameState.money = cash
	drop_save()
	var t0 := Time.get_ticks_msec()
	start(play)
	check(await to_a_line(), what + ": the scene plays")
	var mid := leave_app()
	eq(int(mid.get("money", -1)), cash, what + ": closed in the middle, the day before it is saved")
	check(not mid.is_empty() and not seen.call(mid), what + ": closed in the middle, it plays again")
	await play_out()
	check(_over, what + ": plays to its end")
	check(not GameState.hold_saves, what + ": the day can be saved again")
	check(seen.call(leave_app()), what + ": over, it stays behind you")
	Toast.clear_all(true)
	print("%s: %d ms" % [what, Time.get_ticks_msec() - t0])

func _bowls() -> int:
	return GameState.inventory.filter(func(it): return str(it.id) == "larkspur_sugar_bowl").size()

func _opening() -> void:
	GameState.new_game()
	drop_save()
	await goto("hub")
	check(await to_a_line(), "the opening plays")
	for i in 12:
		await tap_on()
	leave_app()
	check(GameState.load_game(), "there's a day to continue")
	await read_on()
	GameState.load_game()
	await goto("title")
	await goto("hub")
	check(await to_a_line() and VN.current_script == "ch1_intro", "Continue: the opening plays again")
	await read_on()
	await wait(1.0)
	eq(_bowls(), 1, "one sugar bowl from it")
	eq(GameState.inventory.size(), 1 + GameState.STARTER_STOCK.size(), "and Rosalind's odds and ends, once")
	check(not GameState.hold_saves, "the opening over, the day can be saved")
	leave_app()
	GameState.load_game()
	eq(_bowls(), 1, "the bowl is in the save")
	check(SD.seen(SD.beats()[0]), "and the opening stays behind you")

## A save from before this: the opening marked as seen, a few lines in, and nothing given.
func _lost_opening() -> void:
	GameState.new_game()
	GameState.player_name = "Zach"
	var bare := [GameState.rel("dot"), GameState.rel("vivian"), GameState.friend_points("dot"), GameState.friend_points("vivian")]
	SD.mark(SD.beats()[0])
	GameState.add_rel("dot", 1, "story:ch1_intro")
	GameState.add_rel("vivian", 1, "story:ch1_intro")
	GameState.set_flag("vow_stay", 1)
	GameState.money = 365
	GameState.save_game(0)
	GameState.load_game()
	check(SD.morning_beats().any(func(b): return str(b.id) == "ch1_intro"), "a lost opening plays on Continue")
	eq([GameState.rel("dot"), GameState.rel("vivian"), GameState.friend_points("dot"), GameState.friend_points("vivian")], bare, "its first impressions count once")
	eq([GameState.player_name, GameState.money], ["Zach", 365], "the name and the till stay")
	for later in ["rosalind_sugar_bowl", "starter_stock", "day two"]:
		GameState.new_game()
		SD.mark(SD.beats()[0])
		if later == "day two":
			GameState.day = 2
		else:
			GameState.set_flag(later, 1)
		GameState.save_game(0)
		GameState.load_game()
		check(SD.seen(SD.beats()[0]), "the opening doesn't play twice (%s)" % later)

func _day(d: int, m := 600) -> void:
	GameState.load_preset("midgame")
	GameState.day = d
	GameState.minute = m

func _evening() -> void:
	GameState.new_game()
	GameState.day = 7
	GameState.minute = 1080
	GameState.money = 5000
	for f in ["met_dot", "beat_ch1_intro", "beat_w1_first_sunday"]:
		GameState.set_flag(f)
	await goto("hub", {"skip_flow": true})
	var hub = scene()
	drop_save()
	start(func(): await hub._night("dot"))
	check(await to_a_line(), "the evening with Dot plays")
	eq(int(leave_app().get("minute", -1)), 1080, "closed in the middle of the evening: it's still six, and she's still expecting you")
	for i in 1500:
		if GameState.day == 8:
			break
		await tap_on()
	eq(GameState.day, 8, "the night goes on")
	eq(int(GameState.save_info(0).get("day", 0)), 8, "and the new morning is saved")
	await goto("title")
	await read_on()

## A set piece met at the venue's own door: the app closed inside it, the sale starts over.
func _set_piece() -> void:
	_day(32, 540)
	await goto("hub", {"skip_flow": true})
	var b := SD.arrival_beat("estate")
	eq(str(b.get("encounter", "")), "reyes", "the Reyes sale is today")
	drop_save()
	start(func(): await VenueGate.gate(scene(), "estate"))
	check(await to_a_line(), "the Reyes sale plays")
	var s := leave_app()
	check(not s.is_empty() and not s.flags.has("beat_" + str(b.id)), "closed in the middle, the Reyes sale is still to come")
	await goto("title")
	check(not GameState.hold_saves, "left behind, the day can be saved again")
