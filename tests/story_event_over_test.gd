extends "res://tools/test_base.gd"
## A story's event at a venue is news until you've played it: after that the map, the trip card and the morning's
## headline go back to the venue's own words, while the venue stays open.
## Run: tools/test.sh tests/story_event_over_test.gd

const SD := preload("res://scenes/hub/story_director.gd")
const HV := preload("res://scenes/hub/hub_venues.gd")

func run() -> void:
	for c in [["ch2_marisol_sale", "estate", 32, 34], ["w6_vivian_june", "antique", 38, 41], ["w7_teapot_hunt", "online", 44, 46]]:
		GameState.load_preset("midgame")
		GameState.autosave_enabled = false
		GameState.day = c[2]
		GameState.minute = 480
		GameState.set_flag("teapot_alert", true)
		var beat := {}
		for b in SD.beats():
			if str(b.id) == c[0]:
				beat = b
			else:
				GameState.set_flag("beat_" + str(b.id), true)
		await goto("hub", {"skip_flow": true})
		var hub = scene()
		var title := str(GameState.STORY_EVENTS[beat.event].title)
		var words := str(GameState.STORY_EVENTS[beat.event].teaser)
		check(HV.pin_teaser(c[1]) == title and HV.teaser(c[1]) == words and hub.morning_headline().contains(title), "%s: news before it's played" % c[0])
		SD.mark(beat)
		for d in range(int(c[2]), int(c[3]) + 1):
			GameState.day = d
			hub._refresh_all()
			var at := "%s, day %d: " % [c[0], d]
			check(HV.pin_teaser(c[1]) != title, at + "the map")
			check(HV.teaser(c[1]) != words and HV.teaser(c[1]) != "", at + "the trip card (%s)" % HV.teaser(c[1]))
			check(not hub.morning_headline().contains(title), at + "the morning's headline")
			check(c[1] != "antique" or not hub.pins[c[1]].highlight, at + "the pin's glow")
			check(GameState.venue_open(c[1]), at + "still open")
		# the teapot hunt can be put down and taken up again
		GameState.day = c[2]
		GameState.flags.erase("beat_" + str(c[0]))
		eq(HV.pin_teaser(c[1]), title, "%s: to play again, news again" % c[0])
