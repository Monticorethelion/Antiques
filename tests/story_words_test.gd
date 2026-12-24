extends "res://tools/test_base.gd"
## What the story says matches the game: names, the weeks and days left, and money that was really lent.
## Run: tools/test.sh tests/story_words_test.gd

const SD := preload("res://scenes/hub/story_director.gd")
const WEEKS := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]

func _said(id: String, label: String) -> Array[String]:
	var out: Array[String] = []
	var note := func(who: String, t: String): out.append(who + ": " + t)
	VN.line_shown.connect(note)
	var over := [false]
	VN.finished.connect(func(_s): over[0] = true, CONNECT_ONE_SHOT)
	VN.play(id, label)
	for i in 3000:
		if over[0]:
			break
		VN._advance()
		await frames(1)
	VN.line_shown.disconnect(note)
	check(over[0], "%s, %s plays to its end" % [id, label])
	return out

func run() -> void:
	GameState.autosave_enabled = false
	Engine.time_scale = 6.0
	# a lost final auction: Dot hands back Benny's envelope only if he lent it
	for c in [["ally_lost", "Here's your stake back, Vivian.", " And yours, Benny."], ["lost_vivian", "That's all an auction is.", " Here. Give Benny his goose back."]]:
		for lent in [false, true]:
			GameState.new_game()
			if lent:
				GameState.set_flag("benny_loan", 1)
			var said: Array[String] = await _said("finale", c[0])
			check(said.size() >= 4, "%s: the scene is whole (%d lines)" % [c[0], said.size()])
			var last := said[-1]
			check(last.begins_with("dot: ") and last.ends_with(c[1] + (c[2] if lent else "")), "%s, lent=%s: %s" % [c[0], lent, last])
	Engine.time_scale = 1.0

	# the slips are nowhere in the story or on the first screen
	var files: Array = Array(DirAccess.get_files_at("res://data/story")).map(func(n): return "res://data/story/" + n)
	files.append_array(["res://data/people.json", "res://scenes/title/name_entry.gd"])
	for p in files:
		var t := FileAccess.get_file_as_string(p).to_lower()
		for w in ["rosalind march", "benjamin", "saturday week"]:
			check(not t.contains(w), "%s says \"%s\"" % [p, w])

	# week 4: the weeks Dot counts are the weeks left
	var beat: Dictionary = SD.beats().filter(func(b): return str(b.id) == "w4_pick_a_lane")[0]
	var left: String = WEEKS[(GameState.SEASON_DAYS + 1 - int(beat.day)) / 7] + " weeks"
	var w4 := FileAccess.get_file_as_string("res://data/story/w4_pick_a_lane.vn")
	eq(w4.count(" weeks"), 2, "both answers name the weeks")
	eq(w4.count(left), 2, "both say " + left)
