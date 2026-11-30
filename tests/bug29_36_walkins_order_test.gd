extends "res://tools/test_base.gd"
## Tracker #29 (walk-in shoppers), #34 (new item kinds) and #36 (the Order of the Quiet Lantern).

const BL := preload("res://scenes/booth/booth_logic.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const WS := preload("res://scenes/workshop/ws_common.gd")

func run() -> void:
	GameState.load_preset("midgame")
	var r := RandomNumberGenerator.new()
	r.seed = 29
	# --- walk-ins
	var d := BL.cdef("walkin_c")
	check(str(d.get("name", "")) != "", "walk-in has a name")
	check(not (d.get("favourites", []) as Array).is_empty(), "walk-in has favourite categories")
	check(not (d.get("traits", []) as Array).is_empty(), "walk-in has a personality")
	check(BL.cdef("walkin_c") == d, "walk-in persona is stable for the day")
	var seen_walkin := 0
	var seen_ambrose := 0
	for k in 40:
		for cid in BL.shift_visitors(r, 60):
			if BL.is_walkin(str(cid)):
				seen_walkin += 1
			if str(cid) == "ambrose":
				seen_ambrose += 1
	check(seen_walkin > 10, "walk-ins visit the booth (%d)" % seen_walkin)
	check(seen_ambrose == 0, "Ambrose stays away until the story introduces him")
	var inst: Dictionary = ItemDB.make_instance("tin_robot", "estate", r)
	GameState.add_item(inst)
	var rels_before := GameState.relationships.size()
	for k in 5:
		var i2: Dictionary = ItemDB.make_instance("tin_mouse", "estate", r)
		GameState.add_item(i2)
		BL.record_sale("walkin_c", i2, 20)
	check(not bool(BL.cstate("walkin_c").regular), "walk-ins never become regulars")
	check(not GameState.customers.has("walkin_c"), "walk-ins aren't saved to the notebook")
	check(GameState.relationships.size() == rels_before, "walk-ins don't add relationships")
	var v := BL.valuation("walkin_c", inst, 60)
	check(int(v.max) > 0, "walk-ins value items")
	# --- new item kinds
	for id in ["stand_mixer", "record_player", "bankers_lamp", "patchwork_quilt", "baseball_glove", "board_game",
			"stamp_album", "silver_dollar_set", "pocket_knife", "jazz_records", "parlor_violin"]:
		check(not ItemDB.get_def(id).is_empty(), "item exists: " + id)
		check(not ItemDB.styles_of(id).is_empty(), "item has styles: " + id)
	check(WS.material({"id": "patchwork_quilt"}) == "textile", "quilt mends like textile")
	check(ItemDB.category_label("toys") == "Toys & Games", "toys label covers games and sports")
	# --- the Order
	check(ItemDB.get_set("quiet_lantern").get("pieces", []).size() == 6, "six regalia pieces")
	GameState.set_flag("beat_w4_lantern_find", 1)
	for it in GameState.inventory.duplicate():
		if str(it.get("id", "")).begins_with("lantern_"):
			GameState.remove_item(str(it.uid))
	GameState.day = 31
	var envoy := false
	for b in SD.morning_beats():
		if str(b.id) == "w5_lantern_envoy":
			envoy = true
	check(not envoy, "envoy waits for a lantern piece")
	GameState.add_item(ItemDB.make_instance("lantern_gavel", "estate", r))
	for b in SD.morning_beats():
		if str(b.id) == "w5_lantern_envoy":
			envoy = true
	check(envoy, "envoy arrives once you hold a lantern piece")
	GameState.set_flag("lantern_met", 1)
	check(BL.available("ambrose"), "Ambrose shops once met")
	var gav: Dictionary = ItemDB.make_instance("lantern_ring", "estate", r)
	check((BL.valuation("ambrose", gav, 60).notes as Array).has("set_piece"), "Ambrose pays a collector's premium for regalia")
	for s in ["w4_lantern_find", "w5_lantern_envoy", "lantern_minutes"]:
		var parsed: Dictionary = VNParser.parse(FileAccess.get_file_as_string("res://data/story/%s.vn" % s))
		check((parsed.get("errors", []) as Array).is_empty(), "script parses: %s %s" % [s, parsed.get("errors", [])])
	print("bug29_36 done, failures: ", failures)
