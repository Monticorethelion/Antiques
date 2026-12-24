extends "res://tools/test_base.gd"
## The title card's second line keeps clear of the calendar page and the OPEN stamp, with all its words, at a
## size that reads easily: every morning of two years, with and without Benny's loan, and every scene's card.
## Run: tools/test.sh tests/title_card_text_test.gd

const SD := preload("res://scenes/hub/story_director.gd")
const SS := preload("res://scenes/hub/standing_scenes.gd")
const FS := preload("res://scenes/hub/festivals.gd")
const FD := preload("res://scenes/hub/founders_day.gd")
const EASY := 22   # as small as the handwriting on the calendar page

func run() -> void:
	GameState.load_preset("midgame")
	GameState.autosave_enabled = false
	for b in SD.beats():
		GameState.set_flag("beat_" + str(b.id), true)
	GameState.flags["venue_events"] = {}
	await goto("hub", {"skip_flow": true})
	var hub = scene()
	var subs := {}
	for d in range(1, GameState.SEASON_DAYS * 2 + 1):
		GameState.day = d
		for debt in [0, 180]:
			GameState.flags["benny_debt"] = debt
			subs[hub.morning_headline()] = true
	GameState.day = 146   # a Wednesday, the longest name, in the second year's week 9
	for e in GameState.STORY_EVENTS.values():
		subs["%s  ·  Y2 · Week 9  ·  %s" % [Palette.weekday(146), e.title]] = true
	for b in SD.beats():
		if str(b.get("subtitle", "")) != "":
			subs["%s  ·  %s" % [Palette.weekday(146), b.subtitle]] = true
	for t in SS.SUBS:
		subs[SS.subtitle(t)] = true
	for f in FS.FEST.values():
		subs["%s  ·  %s" % [Palette.weekday(146), f.place]] = true
	for e in FD.EV.values():
		subs["%s  ·  %s" % [Palette.weekday(146), e.sub]] = true
	check(subs.has("Sunday  ·  Week 10  ·  Rent of %s and Benny's $180 due tonight" % Palette.money_str(GameState.rent_for_week(10))), "the rent with Benny's loan is among them")
	var font: Font = Palette.font_body_italic
	var two := 0
	for wide in [1280.0, 1600.0]:
		var room: float = wide - 744.0
		for t in subs:
			var rows := Flourish.sub_rows(t, room)
			var fs := Flourish.sub_size(rows, room)
			var at := "%s at %d wide" % [t, wide]
			eq("  ·  ".join(rows), t, "all its words")
			check(fs >= EASY and fs <= 28, "%s: size %d" % [at, fs])
			check(rows.size() <= 2, at + ": two rows at most")
			two += int(rows.size() == 2)
			for r in rows:
				var w := font.get_string_size(r, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				check(w <= room, "%s: '%s' is %d wide in %d" % [at, r, w, room])
	print("title_card_text_test done: %d lines, %d on two rows, failures=%d" % [subs.size(), two, failures])
