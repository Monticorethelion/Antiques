extends "res://tools/test_base.gd"
## Rework step 7: the Larkspur registry (autoload/larkspur.gd). The five Larkspur pieces are one-of-one.
## - random loot (ItemDB.roll_item / roll_lot / roll_jackpot and every venue's stock) never makes a genuine
##   piece; later copies (reproductions) still turn up as red herrings, flagged later_copy
## - June's back room offers the genuine piece only when the registry says she holds it; otherwise an
##   honestly ticketed later copy
## - story paths register the holder (sugar bowl to Vivian, creamer left with the Reyes family, Vivian's
##   cake stand, the teapot gone to the city, the vase to the Panama hat) and pieces you get become yours
## - selling records the buyer; losing a piece never deletes it; uniqueness invariant; save/load; old saves
## Round 2 (critic fixes):
## - the gate: a genuine piece the registry places elsewhere can't teleport into your stock (add_item,
##   give_item / buy_piece / story_give without the right `from`); it's demoted to a later copy
## - duplicates: the story's piece wins over a stray genuine one, in add_item and in the load-time dedupe
## - the picker and roll_item's fallback can't revive a copy; is_genuine never true for a later copy
## - migration: story facts first; the ledger alone never proves a sale; dedupe on every load; v1 moves
## - the w7 teapot left at "none" goes to the city once the window closes
## - set-piece decoys aren't later copies; venue lines keep a copy's tell
## - moves count only passes between other holders
## - the notebook / office board don't give authenticity away ("real?" for unchecked pieces)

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
	# round 2 (critic fixes)
	gate()
	story_piece_wins()
	no_revival()
	migration_cases()
	teapot_none()
	decoys_and_tells()
	moves_count()
	player_view()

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
	# how she names the pieces you're missing: the pattern's name keeps its capital
	var store = load("res://scenes/venues/antique_store/antique_store.gd")
	eq(store._piece_name("larkspur_teapot"), "'Falls' teapot", "June: the 'Falls' teapot")
	eq(store._piece_name("larkspur_cake_stand"), "'Falls' cake stand", "June: the 'Falls' cake stand")
	eq(store._piece_name("larkspur_vase"), "iris-neck vase", "June: the iris-neck vase")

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
	# w10: Marisol's parcel (the hook names who it comes from: the gate lets it in)
	GameState._on_vn_hook("give_item", ["larkspur_creamer", "estate", "0", "reyes_family"])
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
	GameState._on_vn_hook("buy_piece", ["larkspur_cake_stand", "900", "antique", "vivian"])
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

func _genuine_inst(id: String, src := "estate", seed := 1) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var inst: Dictionary = ItemDB.make_instance(id, src, r)
	inst["authentic"] = true
	return inst

func gate() -> void:
	GameState.new_game()
	GameState.money = 50000
	# Vivian has the cake stand
	GameState.set_flag("beat_w6_vivian_june", true)
	GameState.set_flag("vivian_has_stand", 1)
	GameState.refresh_story_flags()
	eq(LK.holder("larkspur_cake_stand"), "vivian", "gate: Vivian has the cake stand")
	# a stray add_item of a genuine cake stand: rejected
	var stray := _genuine_inst("larkspur_cake_stand")
	GameState.add_item(stray)
	check(bool(stray.later_copy) and not bool(stray.authentic), "gate: add_item of a piece Vivian holds becomes a later copy")
	eq(LK.holder("larkspur_cake_stand"), "vivian", "gate: ...and Vivian still has it")
	eq(genuine_count("larkspur_cake_stand"), 0, "gate: no genuine cake stand in stock")
	# give_item / buy_piece / story_give without the right `from`: rejected
	GameState._on_vn_hook("give_item", ["larkspur_cake_stand", "antique", "0"])
	GameState._on_vn_hook("buy_piece", ["larkspur_cake_stand", "900", "antique", "reyes_family"])
	GameState.story_give("larkspur_cake_stand", "antique", 0)
	eq(genuine_count("larkspur_cake_stand"), 0, "gate: give_item / buy_piece (wrong from) / story_give can't teleport it")
	eq(LK.state("larkspur_cake_stand"), "elsewhere", "gate: still elsewhere")
	# the real way back: from Vivian
	GameState._on_vn_hook("buy_piece", ["larkspur_cake_stand", "900", "antique", "vivian"])
	eq(genuine_count("larkspur_cake_stand"), 1, "gate: bought from Vivian (from=vivian): genuine")
	eq(LK.state("larkspur_cake_stand"), "yours", "gate: ...and yours")
	# a piece sold at the booth: only a recover path (mark_from the buyer) brings it back
	var bowl := GameState.story_give("larkspur_sugar_bowl", "estate", 0)
	BL.record_sale("mabel", bowl, 480)
	GameState.story_give("larkspur_sugar_bowl", "estate", 0)
	var r := RandomNumberGenerator.new()
	r.seed = 2
	GameState.add_item(_genuine_inst("larkspur_sugar_bowl", "online", 3))
	eq(genuine_count("larkspur_sugar_bowl"), 0, "gate: a sold piece can't come back by story_give / add_item")
	eq(LK.holder("larkspur_sugar_bowl"), "customer:mabel", "gate: Mabel still has the sugar bowl")
	var back := LK.mark_from(_genuine_inst("larkspur_sugar_bowl", "online", 4), "customer:mabel")
	GameState.add_item(back)
	check(bool(back.authentic) and not back.has("lk_from"), "gate: bought back from Mabel (mark_from): genuine, the voucher used up")
	eq(LK.state("larkspur_sugar_bowl"), "yours", "gate: the sugar bowl is yours again")
	# early states let a find in (story finds of untraced pieces)
	GameState.set_flag("read_rosalind_letter", 1)
	GameState.refresh_story_flags()
	eq(LK.state("larkspur_vase"), "located", "gate: the vase located")
	var v := _genuine_inst("larkspur_vase", "auction", 5)
	GameState.add_item(v)
	check(bool(v.authentic), "gate: a located piece can be found")

func story_piece_wins() -> void:
	# the critic's case: June's back-room genuine teapot (old save, no story mark) and then Doreen's in w7
	GameState.new_game()
	GameState.money = 5000
	var june := _genuine_inst("larkspur_teapot", "antique", 11)
	GameState.add_item(june)
	eq(LK.state("larkspur_teapot"), "yours", "wins: June's old genuine teapot is yours")
	var doreen := SP.story_inst("larkspur_teapot", "online", 440118, true)
	SP.buy(doreen, 120, "online", "Swapline: Doreen P.")
	check(bool(doreen.authentic) and not bool(doreen.get("later_copy", false)), "wins: Doreen's (the story's) teapot stays genuine")
	check(bool(june.get("later_copy", false)) and not bool(june.authentic), "wins: the stray became the later copy")
	eq(str(LK.entry("larkspur_teapot").uid), str(doreen.uid), "wins: the registry holds Doreen's")
	eq(genuine_count("larkspur_teapot"), 1, "wins: one genuine teapot")
	# a stray after the story piece: the stray loses
	GameState.add_item(_genuine_inst("larkspur_teapot", "estate", 12))
	eq(str(LK.entry("larkspur_teapot").uid), str(doreen.uid), "wins: a later stray doesn't displace it")
	eq(genuine_count("larkspur_teapot"), 1, "wins: still one")
	# the load-time dedupe: non-story first in the stock, story second: the story piece stays
	GameState.new_game()
	var a := _genuine_inst("larkspur_creamer", "antique", 21)
	var b := _genuine_inst("larkspur_creamer", "estate", 22)
	b["story"] = true
	a["uid"] = GameState.next_uid()
	b["uid"] = GameState.next_uid()
	GameState.inventory = [a, b]
	LK.sync()
	check(bool(b.authentic) and not bool(b.get("later_copy", false)), "dedupe: the story creamer stays genuine (second in stock)")
	check(bool(a.get("later_copy", false)), "dedupe: the stray first one is demoted")
	eq(str(LK.entry("larkspur_creamer").uid), str(b.uid), "dedupe: the registry follows the story piece")

func no_revival() -> void:
	GameState.new_game()
	var r := RandomNumberGenerator.new()
	r.seed = 77
	# a later copy someone sets authentic on again is still not genuine
	var c := ItemDB.roll_item("estate", r, {"ids": ["larkspur_vase"], "allow_story": true})
	c["authentic"] = true
	check(not LK.is_genuine(c), "revive: authentic=true on a later copy doesn't make it genuine")
	GameState.add_item(c)
	eq(LK.state("larkspur_vase"), "unknown", "revive: the registry ignores it")
	eq(GameState.larkspur_count(), 0, "revive: count 0")
	# roll_item's fallback (filters nothing matches) never reaches for a story piece
	var hit := 0
	for i in 3000:
		var src: String = ItemDB.SOURCES[i % 5]
		var inst := ItemDB.roll_item(src, r, {"category": "no_such_category", "no_story": true})
		if LK.is_piece(str(inst.get("id", ""))):
			hit += 1
		var inst2 := ItemDB.roll_item(src, r, {"ids": ["no_such_item"]})
		if LK.is_piece(str(inst2.get("id", ""))):
			hit += 1
	eq(hit, 0, "revive: the fallback roll never makes a Larkspur piece (copy or not)")
	# the picker's call (authentic=true on what it offers) over a long run with every network
	GameState.perks = ["spec_books_paper", "spec_tools_signs", "spec_jewelry", "spec_toys", "spec_kitchenware", "clock_network"]
	var picks := 0
	for d in range(1, 400):
		GameState.day = d
		GameState.flags.erase("call")
		var call := GameState.todays_call()
		if str(call.get("kind", "")) == "picker":
			picks += 1
			check(not LK.is_piece(str(call.inst.id)), "revive: the picker never offers a Larkspur piece")
	check(picks > 50, "revive: the picker called (%d times)" % picks)

func _old_save(inv: Array, flags: Dictionary, ledger: Array, keep_registry := false) -> void:
	GameState.inventory = inv
	GameState.flags = flags
	GameState.ledger = ledger
	var d := GameState._to_dict()
	if not keep_registry:
		d.erase("larkspur")
	var f := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	GameState.new_game()
	check(GameState.load_game(7), "migration: loads")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

func migration_cases() -> void:
	# a ledger "Sold" line alone isn't proof: it may have been a copy
	GameState.new_game()
	_old_save([], {"intro_done": true}, [{"day": 20, "amount": 60, "reason": "Sold Larkspur 'Falls' Teapot"},
		{"day": 21, "amount": 40, "reason": "Sold " + str(ItemDB.get_def("larkspur_vase").name)}])
	eq(LK.state("larkspur_teapot"), "unknown", "migration: a ledger sale without teapot_found doesn't place the teapot")
	eq(LK.state("larkspur_vase"), "unknown", "migration: nor the vase")
	eq(LK.holder("larkspur_sugar_bowl"), "buyer", "migration: intro_done and no bowl in stock: sold")
	# the creamer left with the family, then Marisol's w10 parcel, then sold: a buyer has it, not the Reyes
	GameState.new_game()
	_old_save([], {"intro_done": true, "sold_bowl_to_vivian": 1, "reyes_outcome": "kept", "creamer_left_with_family": 1, "creamer_gift": 1}, [])
	eq(LK.holder("larkspur_creamer"), "buyer", "migration: the gift creamer sold: with a buyer, not the Reyes family")
	eq(LK.holder("larkspur_sugar_bowl"), "vivian", "migration: the bowl sold to Vivian (story fact)")
	# bought the real creamer at the sale, then sold it
	GameState.new_game()
	_old_save([], {"reyes_outcome": "bought_real"}, [{"day": 40, "amount": 600, "reason": "Sold Larkspur Creamer"}])
	eq(LK.state("larkspur_creamer"), "elsewhere", "migration: bought_real then sold: elsewhere")
	eq(LK.holder("larkspur_creamer"), "buyer", "migration: ...with a buyer, not the Reyes family")
	# walked away from the sale: the creamer is still in the Reyes house
	GameState.new_game()
	_old_save([], {"reyes_outcome": "walked"}, [])
	eq(LK.holder("larkspur_creamer"), "reyes_family", "migration: walked: the Reyes family has it")
	# bought the cake stand back from Vivian (w9), then sold it
	GameState.new_game()
	_old_save([], {"vivian_has_stand": 1, "promised_agnes": 1, "vivian_rival": 1}, [])
	eq(LK.holder("larkspur_cake_stand"), "buyer", "migration: the stand bought from Vivian and sold: a buyer")
	GameState.new_game()
	_old_save([], {"vivian_has_stand": 1, "vivian_ally": 1, "promised_agnes": 1}, [])
	eq(LK.holder("larkspur_cake_stand"), "vivian", "migration: allies, she kept it: Vivian")
	# June's non-story genuine teapot first, the story's second: the story piece stays genuine
	GameState.new_game()
	var j := _genuine_inst("larkspur_teapot", "antique", 31)
	j["uid"] = "old_j"
	var st := _genuine_inst("larkspur_teapot", "online", 32)
	st["uid"] = "old_s"
	st["story"] = true
	_old_save([j, st], {"teapot_found": 1}, [])
	eq(str(LK.entry("larkspur_teapot").uid), "old_s", "migration: the story teapot is the registered one")
	eq(genuine_count("larkspur_teapot"), 1, "migration: one genuine teapot")
	for it in GameState.inventory:
		if str(it.uid) == "old_j":
			check(bool(it.get("later_copy", false)), "migration: June's old roll became a later copy")
	# a save that already has a registry (v1) with a duplicate: deduped on load, v1 moves recounted
	GameState.new_game()
	var s1 := _genuine_inst("larkspur_vase", "auction", 41)
	s1["uid"] = "v_a"
	s1["story"] = true
	var s2 := _genuine_inst("larkspur_vase", "auction", 42)
	s2["uid"] = "v_b"
	LK.data()
	GameState.larkspur["v"] = 1
	var e: Dictionary = GameState.larkspur.pieces["larkspur_sugar_bowl"]
	e["state"] = "elsewhere"
	e["holder"] = "customer:mabel"
	e["moves"] = 3
	e["history"] = [{"day": 1, "state": "yours", "holder": "player", "note": ""}, {"day": 2, "state": "elsewhere", "holder": "customer:mabel", "note": ""},
		{"day": 3, "state": "yours", "holder": "player", "note": ""}, {"day": 4, "state": "elsewhere", "holder": "customer:mabel", "note": ""}]
	GameState.larkspur.pieces["larkspur_vase"].merge({"state": "yours", "holder": "player", "uid": "v_b"}, true)
	_old_save([s2, s1], {}, [], true)
	eq(genuine_count("larkspur_vase"), 1, "migration (v1 registry): the duplicate vase demoted on load")
	eq(str(LK.entry("larkspur_vase").uid), "v_a", "migration (v1 registry): the story vase kept, registry follows it")
	eq(int(LK.entry("larkspur_sugar_bowl").moves), 0, "migration (v1 registry): your own sales no longer count as moves")
	eq(int(GameState.larkspur.v), 2, "migration: registry v2")

func teapot_none() -> void:
	GameState.new_game()
	GameState.day = 45
	GameState.set_flag("beat_w7_teapot_hunt", true)
	GameState.flags["teapot_hunt"] = {"intro": true}
	GameState.set_flag("teapot_hunt_result", "none")
	GameState.refresh_story_flags()
	eq(LK.state("larkspur_teapot"), "located", "teapot none, window open: still at Doreen's")
	GameState.day = 46
	GameState.refresh_story_flags()
	eq(LK.state("larkspur_teapot"), "located", "teapot none, last day: still at Doreen's")
	GameState.day = 47
	GameState.refresh_story_flags()
	eq(LK.state("larkspur_teapot"), "elsewhere", "teapot none, window closed: elsewhere")
	eq(LK.holder("larkspur_teapot"), "city_buyer", "...gone to the city")
	check(LK.note_line("larkspur_teapot").contains("city"), "notebook: " + LK.note_line("larkspur_teapot"))
	# found it after all on the last day: never sent to the city
	GameState.new_game()
	GameState.day = 46
	GameState.flags["teapot_hunt"] = {"intro": true}
	GameState.set_flag("teapot_hunt_result", "none")
	GameState._on_vn_hook("buy_piece", ["larkspur_teapot", "160", "online", "swapline_seller"])
	GameState.set_flag("teapot_found", 1)
	GameState.day = 50
	GameState.refresh_story_flags()
	eq(LK.state("larkspur_teapot"), "yours", "the fallback buy on the last day: yours, not the city's")

func decoys_and_tells() -> void:
	GameState.new_game()
	for pair in [["larkspur_teapot", "online", 440117], ["larkspur_creamer", "estate", 77031]]:
		var dcy := SP.story_inst(str(pair[0]), str(pair[1]), int(pair[2]), false)
		check(not bool(dcy.authentic) and not dcy.has("later_copy"), "decoy %s: a fake, not a later copy (difficulty as tuned)" % pair[0])
		var real := SP.story_inst(str(pair[0]), str(pair[1]), int(pair[2]) + 1, true)
		check(bool(real.authentic) and not real.has("later_copy") and bool(real.story), "story %s: genuine" % pair[0])
	# a decoy's appraisal is as hard as before (no later-copy bonus)
	var r := RandomNumberGenerator.new()
	r.seed = 8
	var caught := 0
	for i in 400:
		var dcy2 := SP.story_inst("larkspur_teapot", "online", 440117, false)
		if bool(ItemDB.appraise(dcy2, 0.2, 1, r).repro_detected):
			caught += 1
	print("a novice catches %d of 400 decoy teapots" % caught)
	check(caught < 260, "decoys aren't easier than tuned (%d of 400)" % caught)
	# venues keep a copy's tell: estate family lines and Swapline listing lines are added after it
	var est_n := 0
	var swp_n := 0
	for d in range(1, 113):
		GameState.day = d
		for v in _instances(EData.stock(d, EData.family_for_day(d))):
			if LK.is_piece(str(v.id)):
				est_n += 1
				check(_has_tell(str(v.provenance)) and str(v.provenance).contains("(from "), "estate copy keeps its tell + family: " + str(v.provenance))
		for v in _instances(SData.listings(d)):
			if LK.is_piece(str(v.id)):
				swp_n += 1
				check(_has_tell(str(v.provenance)) and str(v.provenance).contains("Swapline listing"), "Swapline copy keeps its tell + listing: " + str(v.provenance))
	print("estate copies %d, Swapline copies %d (Swapline listings roll no_story)" % [est_n, swp_n])
	check(est_n > 0, "copies seen at estates")
	# the Swapline line (and any venue's) goes after a copy's tell; a plain piece just gets the line
	var cp := ItemDB.roll_item("online", r, {"ids": ["larkspur_teapot"], "allow_story": true})
	var tell := str(cp.provenance)
	var line := LK.with_tell(cp, "From a Swapline listing by Al B.: \"green teapot\".")
	check(line.begins_with(tell) and line.contains("Swapline listing"), "with_tell keeps the tell first: " + line)
	var plain := ItemDB.roll_item("online", r, {"no_story": true})
	eq(LK.with_tell(plain, "From a listing."), "From a listing.", "with_tell: a plain piece gets the line")

func _has_tell(p: String) -> bool:
	for t in LK.COPY_NOTES:
		if p.contains(str(t)):
			return true
	return false

func _instances(v: Variant) -> Array:
	var out: Array = []
	if v is Dictionary:
		if v.has("id") and v.has("uid") and ItemDB.get_def(str(v.id)).size() > 0:
			return [v]
		for k in v:
			out.append_array(_instances(v[k]))
	elif v is Array:
		for x in v:
			out.append_array(_instances(x))
	return out

func moves_count() -> void:
	GameState.new_game()
	var tea := GameState.story_give("larkspur_teapot", "online", 0)
	BL.record_sale("mabel", tea, 500)
	eq(int(LK.entry("larkspur_teapot").moves), 0, "moves: your own sale isn't a move")
	eq(int(LK.entry("larkspur_teapot").sold), 1, "moves: ...it's counted as sold")
	GameState.add_item(LK.mark_from(_genuine_inst("larkspur_teapot", "online", 51), "customer:mabel"))
	eq(int(LK.entry("larkspur_teapot").moves), 0, "moves: your buy-back isn't a move")
	var again: Dictionary = GameState.get_item(str(LK.entry("larkspur_teapot").uid))
	GameState.remove_item(str(again.uid), "customer:theo")
	LK.move("larkspur_teapot", "elsewhere", "vivian", "Theo sold it on")
	eq(int(LK.entry("larkspur_teapot").moves), 1, "moves: Theo to Vivian is a move")
	LK.move("larkspur_teapot", "elsewhere", "panama_dealer", "Vivian sold it on")
	eq(int(LK.entry("larkspur_teapot").moves), 2, "moves: Vivian to the Panama hat is another")
	eq(int(LK.entry("larkspur_teapot").sold), 2, "moves: sold twice by you")

func player_view() -> void:
	GameState.new_game()
	# an unappraised genuine piece (no story mark) and an unappraised copy read the same
	var g := _genuine_inst("larkspur_vase", "auction", 61)
	g["appraised"] = false
	GameState.add_item(g)
	g["appraised"] = false
	var r := RandomNumberGenerator.new()
	r.seed = 62
	var c := ItemDB.roll_item("estate", r, {"ids": ["larkspur_creamer"], "allow_story": true})
	c["appraised"] = false
	GameState.add_item(c)
	c["appraised"] = false
	eq(str(LK.player_view("larkspur_vase").mark), "real?", "view: unchecked genuine vase: real?")
	eq(str(LK.player_view("larkspur_creamer").mark), "real?", "view: unchecked copy creamer: real?")
	eq(LK.note_line("larkspur_vase"), LK.note_line("larkspur_creamer"), "view: same line for both: " + LK.note_line("larkspur_vase"))
	check(LK.note_line("larkspur_vase").contains("real?"), "view: 'In my stock – real?'")
	eq(LK.note_hand("larkspur_vase"), "rosalind", "view: in pencil (genuine)")
	eq(LK.note_hand("larkspur_creamer"), "rosalind", "view: in pencil (copy)")
	eq(LK.stamp_label("larkspur_vase"), LK.stamp_label("larkspur_creamer"), "view: same stamp")
	# appraised: the genuine one is Mine; the story's own piece is Mine at once
	g["appraised"] = true
	eq(str(LK.player_view("larkspur_vase").mark), "mine", "view: appraised genuine: mine")
	GameState.story_give("larkspur_sugar_bowl", "estate", 0)
	eq(str(LK.player_view("larkspur_sugar_bowl").mark), "mine", "view: the story's piece: mine")
	eq(LK.note_line("larkspur_sugar_bowl"), "Mine. In my stock, safe.", "view: Mine line")
	# a copy you hold while Vivian has the real one: "?", never a tick, and the row says which
	GameState.set_flag("beat_w6_vivian_june", true)
	GameState.set_flag("vivian_has_stand", 1)
	GameState.refresh_story_flags()
	var cs := ItemDB.roll_item("estate", r, {"ids": ["larkspur_cake_stand"], "allow_story": true})
	cs["appraised"] = true   # even an appraisal that missed it
	GameState.add_item(cs)
	eq(str(LK.player_view("larkspur_cake_stand").mark), "real?", "view: a stand in stock while Vivian has one: real?")
	check(LK.note_line("larkspur_cake_stand").contains("Vivian") and LK.note_line("larkspur_cake_stand").contains("which is the real one"), "view: " + LK.note_line("larkspur_cake_stand"))
	var vc := LK.view_counts()
	eq(int(vc.mine), 2, "view: ticks for vase + sugar bowl (the board's 'N OF 5')")
	eq(int(vc.check), 2, "view: creamer + stand to check")
	# a known reproduction isn't shown at all
	c["repro_known"] = true
	eq(str(LK.player_view("larkspur_creamer").mark), "", "view: a known copy doesn't count")
