extends "res://tests/lib/visits.gd"
## The evening ledger's "Tomorrow is ..." names the sales the map has open tomorrow, the story's days too.
## Run: tools/test.sh tests/tomorrow_ledger_test.gd

const Evening := preload("res://scenes/hub/evening_summary.gd")
const SD := preload("res://scenes/hub/story_director.gd")

func run() -> void:
	day(28)
	for b in SD.beats():
		GameState.flags.erase("beat_" + str(b.id))
	for d in [83, 84]:
		GameState.add_venue_event("auction", d, "unit_31c")   # Gus told you
	# day 31: the Reyes house sale opens on a Thursday. Day 83: Unit 31C is left for Sunday
	for d in [28, 29, 30, 31, 32, 33, 34, 35, 81, 82, 83]:
		GameState.day = d
		GameState.minute = 1200
		for b in SD.beats():
			if SD._until(b) < d:
				GameState.set_flag("beat_" + str(b.id), true)
		SD.sync_events()
		var m = Evening.new()
		PModal.root_add(m)
		await frames(2)
		var said := ""
		for l in m.find_children("*", "RichTextLabel", true, false):
			if l.get_parsed_text().begins_with("Tomorrow is"):
				said = l.get_parsed_text()
		m.free()
		GameState.day = d + 1
		GameState.minute = 480
		SD.sync_events()
		check(said.begins_with("Tomorrow is " + Palette.weekday(d + 1)), "day %d: %s" % [d, said])
		eq("an estate sale" in said, GameState.venue_open("estate"), "day %d, an estate sale: %s" % [d, said])
		eq("a storage auction" in said, GameState.venue_open("auction"), "day %d, an auction: %s" % [d, said])
	Engine.time_scale = 1.0
