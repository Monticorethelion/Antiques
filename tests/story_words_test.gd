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
	await _pieces_owned()
	await _small_words()

## What's said about the Larkspur pieces you have, with one piece and with two.
func _pieces_owned() -> void:
	Engine.time_scale = 6.0
	for c in [["w6_vivian_june", "won", "larkspur_cake_stand", "You've got two."], ["w6_vivian_june", "won_asking", "larkspur_cake_stand", "You've got two."],
			["w7_teapot_hunt", "got_real", "larkspur_teapot", "next to the other pieces"]]:
		for more in [false, true]:
			GameState.new_game()
			GameState.day = 45
			if more:
				GameState.story_give("larkspur_creamer", "estate", 0)
			GameState.add_item(ItemDB.make_instance(c[2], "estate", RandomNumberGenerator.new()).merged({"authentic": true}, true))
			eq(GameState.larkspur_count(), 2 if more else 1, "the pieces you have")
			GameState.flags["larkspur_count"] = 0   # as it stood before the piece came home
			var said: Array[String] = await _said(c[0], c[1])
			check(said.any(func(t): return t.contains(c[3])) == more, "%s, %s, with %s: %s" % [c[0], c[1], "two pieces" if more else "one piece", " / ".join(said)])
	Engine.time_scale = 1.0

## The little words around a name or a number the game fills in.
func _small_words() -> void:
	GameState.load_preset("midgame")
	var names := RegEx.create_from_string("\\b[Aa] ([AEIOUaeiou]|The )|\\ban? [A-Z][^.,]*(Earrings|Boots)\\b")
	var said: Array[String] = []
	# the Gazette names your specialty
	for p in GameState.perk_defs():
		if str(p.id).begins_with("spec_"):
			GameState.perks = [str(p.id)]
			var g: String = load("res://scenes/hub/market_trends.gd").perk_note({"up": str(p.id).trim_prefix("spec_"), "down": "none"})
			check(g != "" and not g.contains("as a "), g)
	# a piece's name at Second Chances, on the phone, on a copy's appraisal card
	var look = load("res://scenes/venues/thrift/thrift_inspect.gd").new()
	for id in ItemDB.all_ids():
		var it := ItemDB.make_instance(str(id), "thrift", RandomNumberGenerator.new())
		look.e = {"inst": it}
		GameState.notebook.erase(str(id))
		ItemDB.record_price(str(id), 40, "thrift")
		said.append(look._notebook_line())
		ItemDB.research(str(id))
		said.append(look._notebook_line())
		for p in GameState.perk_defs():
			if str(p.id).begins_with("spec_"):
				said.append(GameState.call_line({"kind": "picker", "branch": str(p.id).trim_prefix("spec_"), "inst": it, "price": 40}))
	look.free()
	for cat in ItemDB.categories():
		said.append(load("res://scenes/venues/auction/auction_data.gd").peek_note({"kind": "heap", "glint": true, "items": [0]}, [{"id": ItemDB.ids_in_category(str(cat))[0]}]))
	var wrong := said.filter(func(t): return names.search(t) != null)
	check(said.size() > 500 and wrong.is_empty(), "%d of %d lines read wrong, such as: %s" % [wrong.size(), said.size(), wrong.slice(0, 3)])
	# the days left to Vivian's races
	var VH = load("res://autoload/vivian_hunt.gd")
	for id in ["larkspur_cake_stand", "larkspur_vase"]:
		for d in range(1, 85):
			GameState.day = d
			VH.LK.entry(id)["state"] = "located"
			var l := str(VH.story_clock(id).get("line", ""))
			check(not l.contains(" 1 days") and not (d == 84 and l.contains("Saturday")), "day %d: %s" % [d, l])
	# restringing needs no time on the bench
	var g = load("res://scenes/workshop/ws_repair.gd").new()
	g.method = "restring"
	g.setup({"id": "marguerite_necklace", "uid": "n", "condition": 45, "dirt": 0})
	tree.root.add_child(g)
	await frames(2)
	g.rs_next = g.stitch_pts.size() - 1
	g.rs_phase = "knot"
	g.tension_on = true
	g.tension = 0.8
	g._rs_release(Vector2.ZERO)
	check(g.complete and not g.note_text.text.contains("on the bench"), g.note_text.text)
	await wait(1.3)
	g.queue_free()
