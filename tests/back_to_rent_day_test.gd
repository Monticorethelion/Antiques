extends "res://tools/test_base.gd"
## "Back to rent day" on the end card: the rent day's morning starts over on the reloaded map, with all it had
## to show. The map that is left behind plays none of it.
## Run: tools/test.sh tests/back_to_rent_day_test.gd

const SD := preload("res://scenes/hub/story_director.gd")
const RentWarning := preload("res://scenes/hub/rent_warning.gd")
const EndCard := preload("res://scenes/hub/end_card.gd")
const FinaleAuction := preload("res://scenes/hub/finale_auction.gd")

func _modal(kind: Script) -> Node:
	for m in tree.get_nodes_in_group("patina_modal"):
		if m.get_script() == kind and not m.is_queued_for_deletion():
			return m
	return null

## The sale is staged on the map the player is looking at.
func _unit_31c() -> bool:
	return VN.active and VN.current_script == "finale" and scene().find_children("*", "Control", true, false).any(
		func(c): return c.get_script() == FinaleAuction)

func _until(cond: Callable) -> bool:
	for i in 200:
		if cond.call():
			return true
		await wait(0.05)
	return false

## A rent day's morning is saved; that night the till is short. Ends as the reloaded map opens.
func _back_to(day: int, money: int, waiting := "") -> void:
	GameState.load_preset("midgame")
	GameState.stats["run_id"] = "back_to_rent_day"
	GameState.day = day
	GameState.minute = GameState.DAY_START
	GameState.money = money
	for b in SD.beats():
		if str(b.id) != waiting:
			GameState.set_flag("beat_" + str(b.id), true)
	GameState.save_game(GameState.RENT_DAY_SLOT)
	GameState.set_flag("beat_" + waiting, true)
	GameState.set_flag("game_over", true)
	GameState.pending_events = [{"type": "game_over"}]
	await goto("hub")
	check(await _until(func():
		if VN.active:
			VN._advance()
		return _modal(EndCard) != null), "day %d: the end card comes up" % day)
	var left := scene()
	check(await press_button("Back to rent day"), "day %d: the way back" % day)
	await Router.scene_changed
	check(scene() != left, "day %d: the map is reloaded" % day)

func run() -> void:
	GameState.autosave_enabled = false
	Engine.time_scale = 3.0
	var path := GameState.SAVE_PATH % GameState.RENT_DAY_SLOT
	var kept := FileAccess.get_file_as_bytes(path)

	await _back_to(21, 20)
	check(await _until(func(): return _modal(RentWarning) != null), "Dot's rent note comes on the reloaded morning")
	await wait(1.0)
	var note := _modal(RentWarning)
	check(note != null, "Dot's rent note stays until it's read")
	if note:
		note.close(true)

	# Unit 31C, held over to Sunday morning
	await _back_to(84, 1000, "finale")
	check(not SD.seen({"id": "finale"}), "Unit 31C is still to come as the reloaded map opens")
	check(await _until(_unit_31c), "Unit 31C comes on the reloaded morning")
	await wait(1.0)
	check(_unit_31c(), "Unit 31C plays on")
	VN.close()

	Engine.time_scale = 1.0
	if kept.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	else:
		FileAccess.open(path, FileAccess.WRITE).store_buffer(kept)
