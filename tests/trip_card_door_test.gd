extends "res://tests/lib/visits.gd"
## The trip card says what the door says, for the three places with hours of their own.
## Run: tools/test.sh tests/trip_card_door_test.gd

const HV := preload("res://scenes/hub/hub_venues.gd")
const HS := preload("res://autoload/society.gd")
const HW := preload("res://autoload/hartwells.gd")
const RB := preload("res://autoload/riverbank.gd")
const CARD := preload("res://scenes/hub/trip_card.gd")

func run() -> void:
	day(60)
	HS.open_now()
	HW.open_now()
	RB.open_now()
	await goto("hub", {"skip_flow": true})
	for d in [67, 68, 69, 72, 81, 82, 83, 84, 85, 95]:
		GameState.day = d
		if d > 84:
			GameState.flags["free_play"] = true
		for m in [480, 720, 800, 851, 881, 1040, 1070, 1185]:
			GameState.minute = m
			for c in [["society", HS], ["hartwells", HW], ["riverbank", RB]]:
				var why: String = c[1].enter_reason()
				var card = CARD.new()
				card.key = c[0]
				PModal.root_add(card)
				var said := " | ".join(card.find_children("*", "Label", true, false).map(func(l): return l.text) + card.find_children("*", "RichTextLabel", true, false).map(func(l): return l.text))
				var go = card.find_children("*", "BrassButton", true, false)[-1]
				var at := "day %d %s, %s (%s): " % [d, Palette.time_str(m), c[0], why]
				eq(not go.disabled, why == "", at + "the button")
				eq(go.text, {"": "Drive there", "late": "Too late today", "done": "Done today"}.get(why, "Closed today"), at + "its words")
				check(why != "finale" or not ("Low water" in said or "Water rising" in said), at + "no digging hours on a day you can't go")
				card.free()
	# the finale's weekend is nobody's next open day
	GameState.flags.erase("free_play")
	for d in [80, 81, 82, 83]:
		GameState.day = d
		GameState.minute = 480
		check(not RB.next_low(d + 1) in [83, 84], "day %d: the next low water isn't the finale's weekend (%d)" % [d, RB.next_low(d + 1)])
		check(not d + GameState.days_until_open("riverbank") in [83, 84], "day %d: nor the next open day" % d)
	Engine.time_scale = 1.0
