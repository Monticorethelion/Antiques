extends "res://tools/test_base.gd"
## P8: every P8 script compiles and every story script parses.
## Run: tools/test.sh tests/p8_lint.gd

func run() -> void:
	for dir in ["res://scenes/hub/", "res://scenes/office/"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				var s = load(dir + f)
				check(s != null and s.can_instantiate(), "compiles: " + dir + f)
	for f in DirAccess.get_files_at("res://data/story/"):
		if f.ends_with(".vn") and not f.begins_with("_"):
			var txt := FileAccess.get_file_as_string("res://data/story/" + f)
			var d := VNParser.parse(txt)
			check((d.errors as Array).is_empty(), "%s parses: %s" % [f, str(d.errors)])
			# every jump/choice target exists
			for c in d.cmds:
				var tgt := ""
				if c.t in ["jump", "if"]:
					tgt = str(c.target)
					check(d.labels.has(tgt), "%s: unknown label %s (line %d)" % [f, tgt, int(c.line)])
				if c.t == "choice":
					for o in c.options:
						if str(o.target) != "":
							check(d.labels.has(str(o.target)), "%s: unknown option label %s (line %d)" % [f, str(o.target), int(c.line)])
				if c.t == "show" or c.t == "say":
					var who := str(c.get("id", c.get("who", "")))
					if who != "" and who != "you":
						check(Palette.cast.has(who), "%s: unknown cast id %s (line %d)" % [f, who, int(c.line)])
				if c.t == "bg":
					# rw13: "<id>_eve" is <id> under the evening tint (VNBackground.bg_path resolves it)
					check(ResourceLoader.exists(VNBackground.bg_path(str(c.id))), "%s: bg %s exists" % [f, str(c.id)])
				if c.t == "call":
					check(str(c.name) in ["give_item", "buy_piece", "buy_back", "rep", "perk_point", "force_open", "lose_piece", "sell_piece", "larkspur_count", "check_pieces", "time", "war_chest", "show_piece", "event", "hustle_list", "give_kessler", "spotlight", "starter_stock", "rw9", "standing", "ending_state", "society", "hartwells", "riverbank"], "%s: hook %s known" % [f, str(c.name)])
	# beats reference real scripts
	var SD = load("res://scenes/hub/story_director.gd")
	for b in SD.beats():
		check(FileAccess.file_exists("res://data/story/%s.vn" % str(b.script)), "beat script exists: " + str(b.script))
		if str(b.get("encounter", "")) != "":
			# set pieces play labels around the encounter: every one the encounter can ask for must exist
			var need: Array = {"reyes": ["start", "found", "fake_told", "bought_real", "sleeper", "bought_fake", "kept", "walked", "nothing"],
				"stand": ["start", "won", "won_asking", "let", "cant_match"],
				"teapot": ["start", "again", "loan", "got_real", "got_both", "fake_only", "none"]}.get(str(b.encounter), [])
			var src := FileAccess.get_file_as_string("res://data/story/%s.vn" % str(b.script))
			for l in need + ["last_call", "fallback"]:
				check(src.find("label %s\n" % l) >= 0, "%s: label %s" % [str(b.script), l])
	# perks / decor data
	for p in GameState.perk_defs():
		for r in p.get("requires", []):
			check(not GameState.perk_def(str(r)).is_empty(), "perk %s requires known %s" % [p.id, r])
	for need in ["keen_eye", "silver_tongue", "elbow_grease", "steady_hands", "early_bird", "auction_nerve", "swapline_pro", "people_person", "big_truck"]:
		check(not GameState.perk_def(need).is_empty(), "perk defined: " + need)
	for cat in ItemDB.CATEGORIES:
		check(not GameState.perk_def("spec_" + cat).is_empty(), "spec perk for " + cat)
	check(GameState.decor_defs().size() >= 15, "15 decor items")
	for d in GameState.decor_defs():
		check(ResourceLoader.exists("res://scenes/office/art/%s.svg" % d.id), "decor art " + str(d.id))
