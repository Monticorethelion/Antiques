extends "res://tools/test_base.gd"
## Rework step 7: the Larkspur registry (autoload/larkspur.gd). The five Larkspur pieces are one-of-one.
## - random loot (ItemDB.roll_item / roll_lot / roll_jackpot and every venue's stock) never makes a genuine
##   piece; later copies (reproductions) still turn up as red herrings, flagged later_copy
## - June's back room offers the genuine piece only when the registry says she holds it; otherwise an
##   honestly ticketed later copy
## - story paths register the holder (sugar bowl to Vivian, creamer left with the Reyes family, Vivian's
##   cake stand, the teapot gone to the city, the vase to the Panama hat) and pieces you get become yours
## - selling records the buyer; losing a piece never deletes it; uniqueness invariant; save/load; old saves

const LK := preload("res://autoload/larkspur.gd")
const AData := preload("res://scenes/venues/antique_store/antique_data.gd")
const TData := preload("res://scenes/venues/thrift/thrift_data.gd")
const EData := preload("res://scenes/venues/estate/estate_data.gd")
const UData := preload("res://scenes/venues/auction/auction_data.gd")
const SData := preload("res://scenes/venues/online/swap_data.gd")
const SP := preload("res://scenes/hub/set_pieces.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const SM := preload("res://scenes/booth/swapline_market.gd")

var genuine_seen := 0
var copies_seen := 0
var scanned := 0

## Walks any venue structure for item instances (dicts with an id and a uid).
func scan(v: Variant, where: String) -> void:
	if v is Dictionary:
		if v.has("id") and v.has("uid") and ItemDB.get_def(str(v.id)).size() > 0:
			scanned += 1
			if LK.is_piece(str(v.id)):
				if bool(v.get("authentic", true)):
					genuine_seen += 1
					printerr("genuine Larkspur from ", where, ": ", v.id)
				else:
					copies_seen += 1
					check(bool(v.get("later_copy", false)), "a Larkspur copy from %s is flagged later_copy" % where)
			return
		for k in v:
			scan(v[k], where)
	elif v is Array:
		for x in v:
			scan(x, where)

func genuine_count(id: String) -> int:
	var n := 0
	for it in GameState.inventory:
		if str(it.get("id", "")) == id and bool(it.get("authentic", true)):
			n += 1
	return n

func run() -> void:
	random_loot()
	june_back_room()
	story_paths()
	selling()
	uniqueness()
	save_load()
	old_save()

func random_loot() -> void:
	GameState.new_game()
	var rng := RandomNumberGenerator.new()
	rng.seed = 707
	var copies_by_src := {}
	# 10,000 plain rolls across every source, plus rolls that ask for Larkspur outright
	for i in 10000:
		var src: String = ItemDB.SOURCES[i % ItemDB.SOURCES.size()]
		var inst := ItemDB.roll_item(src, rng, {})
		scan(inst, "roll_item " + src)
		if LK.is_piece(str(inst.get("id", ""))):
			copies_by_src[src] = int(copies_by_src.get(src, 0)) + 1
	var asked := 0
	for i in 1000:
		var src2: String = ItemDB.SOURCES[i % ItemDB.SOURCES.size()]
		var f := {"set_id": "larkspur", "allow_story": true} if i % 2 == 0 else {"ids": [LK.PIECES[i % 5]], "allow_story": true}
		var inst2 := ItemDB.roll_item(src2, rng, f)
		scan(inst2, "roll_item larkspur filter")
		if LK.is_piece(str(inst2.get("id", ""))):
			asked += 1
	eq(asked, 1000, "asking for Larkspur still rolls a Larkspur piece (a copy)")
	for i in 400:
		scan(ItemDB.roll_lot(ItemDB.SOURCES[i % 5], rng, 6), "roll_lot")
		scan(ItemDB.roll_jackpot(ItemDB.SOURCES[i % 5], rng, {}), "roll_jackpot")
	print("plain rolls: Larkspur copies by source %s" % str(copies_by_src))
	# every venue's stock, day after day
	for d in range(1, 113):
		GameState.day = d
		scan(AData.stock(d), "June day %d" % d)
		scan(TData.stock(d), "thrift day %d" % d)
		scan(EData.stock(d, EData.family_for_day(d)), "estate day %d" % d)
		scan(UData.make_day(d), "auction day %d" % d)
		scan(SData.listings(d), "Swapline day %d" % d)
		var call := GameState.todays_call()
		scan(call.get("inst", {}), "picker call")
	print("scanned %d instances: %d Larkspur copies, %d genuine" % [scanned, copies_seen, genuine_seen])
	eq(genuine_seen, 0, "random loot never makes a genuine Larkspur piece")
	check(copies_seen >= 20, "later copies still turn up as red herrings (%d)" % copies_seen)
	check(int(copies_by_src.get("thrift", 0)) + int(copies_by_src.get("online", 0)) > 0, "copies at the thrift / on Swapline too")
	# a later copy is easier to catch than an ordinary fake
	var caught := 0
	var r2 := RandomNumberGenerator.new()
	r2.seed = 4
	for i in 200:
		var c := ItemDB.roll_item("online", r2, {"ids": ["larkspur_teapot"], "allow_story": true})
		check(not bool(c.authentic) and str(c.provenance) != "", "the copy carries a tell in its notes")
		if bool(ItemDB.appraise(c, 0.2, 1, r2).repro_detected):
			caught += 1
	print("a novice's appraisal catches %d of 200 later copies" % caught)
	check(caught >= 120, "appraisal catches most later copies even at low skill (%d of 200)" % caught)

func june_back_room() -> void:
	GameState.new_game()
	var lark_weeks := 0
	for c in 40:
		var d := c * 7 + 4   # Thursday: Monday's back room plus the top-up's look
		GameState.day = d
		for e in AData.stock(d).back:
			if LK.is_piece(str(e.inst.id)):
				lark_weeks += 1
				check(not bool(e.inst.authentic) and bool(e.inst.repro_known), "June's back-room Larkspur is a labelled copy (%s)" % e.inst.id)
				check(str(e.inst.provenance).contains("LATER COPY"), "her ticket says LATER COPY")
				check(int(e.price) < 120, "and it's priced as a copy ($%d)" % int(e.price))
	check(lark_weeks >= 10, "her back room still shows Larkspur (copies) in some weeks (%d)" % lark_weeks)
	# the registry says June holds the teapot: the back room's Larkspur place is the real thing
	LK.move("larkspur_teapot", "elsewhere", "june", "test")
	eq(LK.june_piece(), "larkspur_teapot", "June holds the teapot")
	var real_n := 0
	for c in 20:
		var d := c * 7 + 1
		GameState.day = d
		for e in AData.stock(d).back:
			if LK.is_piece(str(e.inst.id)):
				eq(str(e.inst.id), "larkspur_teapot", "the piece she holds")
				check(bool(e.inst.authentic) and not e.inst.has("later_copy"), "...genuine")
				real_n += 1
	check(real_n >= 5, "June offers the genuine teapot in her back room (%d of 20 weeks)" % real_n)
	# buying it makes it yours, and the back room goes back to copies
	var inst: Dictionary = {}
	for e in AData.stock(1).back:
		if LK.is_piece(str(e.inst.id)):
			inst = e.inst
	if inst.is_empty():
		for c in 20:
			for e in AData.stock(c * 7 + 1).back:
				if LK.is_piece(str(e.inst.id)):
					inst = e.inst
	check(not inst.is_empty(), "found her teapot")
	GameState.add_item(inst)
	eq(LK.state("larkspur_teapot"), "yours", "bought from June: yours")
	eq(LK.june_piece(), "", "June no longer holds it")

func story_paths() -> void:
	GameState.new_game()
	GameState.refresh_story_flags()
	for id in LK.PIECES:
		eq(LK.state(id), "unknown", "a new game knows nothing of %s" % id)
	# ch1: Rosalind's sugar bowl
	GameState._on_vn_hook("give_item", ["larkspur_sugar_bowl", "estate", "0"])
	eq(LK.state("larkspur_sugar_bowl"), "yours", "the hatbox sugar bowl is yours")
	eq(GameState.larkspur_count(), 1, "count 1")
	eq(int(GameState.flags.get("has_sugar_bowl", 0)), 1, "has_sugar_bowl flag")
	# w2: sold to Vivian
	GameState._on_vn_hook("sell_piece", ["larkspur_sugar_bowl", "650", "vivian"])
	eq(LK.state("larkspur_sugar_bowl"), "elsewhere", "sold: elsewhere")
	eq(LK.holder("larkspur_sugar_bowl"), "vivian", "...with Vivian")
	eq(int(GameState.flags.get("has_sugar_bowl", 1)), 0, "has_sugar_bowl cleared")
	eq(GameState.larkspur_count(), 0, "count 0")
	# w3: June's hint, then the Reyes sale: left with the family
	GameState.set_flag("june_creamer_hint", 1)
	GameState.refresh_story_flags()
	eq(LK.state("larkspur_creamer"), "rumoured", "June's hint: rumoured")
	GameState.set_flag("beat_ch2_marisol_sale", true)
	GameState.refresh_story_flags()
	eq(LK.state("larkspur_creamer"), "located", "the Reyes sale: located")
	GameState.set_flag("reyes_outcome", "kept")
	GameState.set_flag("creamer_left_with_family", 1)
	GameState.refresh_story_flags()
	eq(LK.state("larkspur_creamer"), "elsewhere", "left with the family: elsewhere")
	eq(LK.holder("larkspur_creamer"), "reyes_family", "...the Reyes family")
	check(LK.note_line("larkspur_creamer").contains("Reyes"), "the notebook says so: " + LK.note_line("larkspur_creamer"))
	# w10: Marisol's parcel
	GameState._on_vn_hook("give_item", ["larkspur_creamer", "estate", "0"])
	eq(LK.state("larkspur_creamer"), "yours", "Marisol's gift: yours")
	eq(LK.holder("larkspur_creamer"), "player", "...held by you")
	# w6: Vivian wins the cake stand
	GameState.set_flag("beat_w6_vivian_june", true)
	GameState.refresh_story_flags()
	eq(LK.state("larkspur_cake_stand"), "located", "the cake stand at June's: located")
	eq(LK.holder("larkspur_cake_stand"), "june", "...June has it")
	eq(LK.june_piece(), "", "(the set piece runs it, not her back room)")
	GameState.set_flag("vivian_has_stand", 1)
	GameState.refresh_story_flags()
	eq(LK.state("larkspur_cake_stand"), "elsewhere", "Vivian won it: elsewhere")
	eq(LK.holder("larkspur_cake_stand"), "vivian", "...Vivian")
	# w9: buy it from her
	GameState.money = 5000
	GameState._on_vn_hook("buy_piece", ["larkspur_cake_stand", "900", "antique"])
	eq(LK.state("larkspur_cake_stand"), "yours", "bought back from Vivian: yours")
	# w7: the decoy teapot only
	var decoy := SP.story_inst("larkspur_teapot", "online", 440117, false)
	SP.buy(decoy, 180, "online", "Swapline: decoy")
	GameState.set_flag("teapot_fake_bought", 1)
	GameState.set_flag("teapot_hunt_result", "fake_only")
	GameState.refresh_story_flags()
	eq(LK.state("larkspur_teapot"), "elsewhere", "the decoy bought: the real teapot is elsewhere")
	eq(LK.holder("larkspur_teapot"), "city_buyer", "...gone to the city")
	eq(GameState.larkspur_count(), 2, "the decoy doesn't count (creamer + cake stand)")
	# the real teapot through the encounter on another run
	var real := SP.story_inst("larkspur_teapot", "online", 440118, true)
	check(bool(real.authentic) and not real.has("later_copy"), "the story's teapot is genuine")
	# finale: the Panama hat takes 31C
	GameState.set_flag("read_rosalind_letter", 1)
	GameState.refresh_story_flags()
	eq(LK.state("larkspur_vase"), "located", "Rosalind's letter: the vase located")
	GameState.set_flag("finale_done", 1)
	GameState.set_flag("finale_winner", "panama")
	GameState.refresh_story_flags()
	eq(LK.holder("larkspur_vase"), "panama_dealer", "the vase went with the Panama hat")
	# finale won: the unit's vase is yours
	GameState.new_game()
	var FA = load("res://scenes/hub/finale_auction.gd")
	var u: Dictionary = FA.make_unit_31c()
	for it in u.items:
		if str(it.id) == "larkspur_vase":
			check(bool(it.authentic), "31C's vase is genuine")
			GameState.add_item(it)
	eq(LK.state("larkspur_vase"), "yours", "won 31C: the vase is yours")
	check(u.items.filter(func(x): return LK.is_piece(str(x.id)) and str(x.id) != "larkspur_vase" and bool(x.authentic)).is_empty(), "nothing else in 31C is a genuine piece")
	# the Reyes encounter's two creamers: the cabinet one is a copy, the attic one genuine
	var cab := SP.story_inst("larkspur_creamer", "estate", 77031, false)
	var att := SP.story_inst("larkspur_creamer", "estate", 77032, true)
	check(not bool(cab.authentic) and bool(att.authentic), "Reyes: cabinet copy, attic genuine")

func selling() -> void:
	GameState.new_game()
	var bowl := GameState.story_give("larkspur_sugar_bowl", "estate", 0)
	BL.record_sale("mabel", bowl, 480)
	eq(LK.state("larkspur_sugar_bowl"), "elsewhere", "sold at the booth: elsewhere")
	eq(LK.holder("larkspur_sugar_bowl"), "customer:mabel", "...to Mabel")
	check(LK.note_line("larkspur_sugar_bowl").contains("Mabel"), "notebook: " + LK.note_line("larkspur_sugar_bowl"))
	var cream := GameState.story_give("larkspur_creamer", "estate", 0)
	DM.sell("theo", cream, 300)
	eq(LK.holder("larkspur_creamer"), "customer:theo", "sold while Dot minded: to Theo")
	# Swapline
	var tea := GameState.story_give("larkspur_teapot", "online", 0)
	var t := {"amount": 700, "msgs": [], "seed": 3, "handle": "violetfan77", "state": "open"}
	var l := {"uid": tea.uid, "id": tea.id, "threads": [t]}
	SM.accept(l, t)
	eq(LK.holder("larkspur_teapot"), "swapline:violetfan77", "sold on Swapline: the buyer's handle")
	# a removal nobody names still keeps the piece in the registry
	var stand := GameState.story_give("larkspur_cake_stand", "antique", 0)
	GameState.remove_item(str(stand.uid))
	eq(LK.state("larkspur_cake_stand"), "elsewhere", "lost without a buyer: still in the registry")
	eq(LK.holder("larkspur_cake_stand"), "buyer", "...with whoever took it")
	eq(LK.data().pieces.size(), 5, "five pieces, always")
	check((LK.entry("larkspur_cake_stand").history as Array).size() >= 2, "a history log per piece")
	eq(GameState.larkspur_count(), 0, "none of them yours now")

func uniqueness() -> void:
	GameState.new_game()
	var a := GameState.story_give("larkspur_vase", "auction", 0)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var b: Dictionary = ItemDB.make_instance("larkspur_vase", "estate", r)
	b["authentic"] = true
	GameState.add_item(b)
	eq(genuine_count("larkspur_vase"), 1, "a second genuine vase can't exist")
	check(bool(b.get("later_copy", false)) and not bool(b.authentic), "the stray became a later copy")
	eq(str(LK.entry("larkspur_vase").uid), str(a.uid), "the registry keeps the first one")
	# random loot never collides either: invariant across all five after a long run of story gives
	for id in LK.PIECES:
		GameState.story_give(id, "estate", 0)
		GameState.story_give(id, "estate", 0)
	for id in LK.PIECES:
		eq(genuine_count(id), 1, "one genuine %s" % id)
		eq(LK.state(id), "yours", "%s yours" % id)
	eq(GameState.larkspur_count(), 5, "all five")

func save_load() -> void:
	GameState.new_game()
	GameState.story_give("larkspur_sugar_bowl", "estate", 0)
	GameState.set_flag("vivian_has_stand", 1)
	GameState.set_flag("june_creamer_hint", 1)
	GameState.refresh_story_flags()
	var before := JSON.stringify(GameState.larkspur)
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "load")
	eq(JSON.stringify(GameState.larkspur), before, "the registry survives save/load")
	eq(LK.holder("larkspur_cake_stand"), "vivian", "Vivian still has the cake stand")
	eq(LK.state("larkspur_creamer"), "rumoured", "the creamer still rumoured")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

func old_save() -> void:
	# a save from before rw7: no "larkspur" key; stock and story flags say what happened
	GameState.new_game()
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var c: Dictionary = ItemDB.make_instance("larkspur_creamer", "estate", r)
	c["authentic"] = true
	c["story"] = true
	var s1: Dictionary = ItemDB.make_instance("larkspur_sugar_bowl", "estate", r)
	s1["authentic"] = true
	s1["story"] = true
	var s2: Dictionary = ItemDB.make_instance("larkspur_sugar_bowl", "antique", r)
	s2["authentic"] = true   # an old June back-room roll: a duplicate genuine
	GameState.inventory = [c, s1, s2]
	GameState.flags = {"intro_done": true, "vivian_has_stand": 1, "teapot_found": 1, "reyes_outcome": "bought_real", "beat_w6_vivian_june": true}
	GameState.ledger = [{"day": 46, "amount": 520, "reason": "Sold Larkspur 'Falls' Teapot"}]
	var d := GameState._to_dict()
	d.erase("larkspur")
	var f := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	GameState.new_game()
	check(GameState.load_game(7), "an old save loads")
	eq(LK.state("larkspur_creamer"), "yours", "old save: the creamer in stock is yours")
	eq(LK.state("larkspur_sugar_bowl"), "yours", "old save: the sugar bowl is yours")
	eq(genuine_count("larkspur_sugar_bowl"), 1, "old save: the duplicate sugar bowl became a later copy")
	eq(LK.holder("larkspur_cake_stand"), "vivian", "old save: Vivian has the cake stand")
	eq(LK.state("larkspur_teapot"), "elsewhere", "old save: the teapot was found and sold")
	eq(LK.holder("larkspur_teapot"), "buyer", "...to a buyer nobody wrote down")
	eq(LK.state("larkspur_vase"), "unknown", "old save: the vase not yet traced")
	eq(GameState.larkspur_count(), 2, "old save: count 2")
	check(GameState.larkspur.has("pieces"), "the registry is built and will be saved")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))
