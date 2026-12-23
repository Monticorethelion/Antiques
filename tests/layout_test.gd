extends "res://tools/test_base.gd"
## The realistic booth's rules (scenes/booth/layout.gd): real sizes, where pieces may stand, room, the mall's
## stand-in tables, old saves, sold tickets, undo.
const BL := preload("res://scenes/booth/booth_logic.gd")
const LY := preload("res://scenes/booth/layout.gd")
const ST := preload("res://scenes/booth/stacks.gd")
const StackArt := preload("res://scenes/booth/stack_art.gd")


var rng := RandomNumberGenerator.new()

func fresh(ft := 10) -> void:
	GameState.new_game()
	GameState.booth_size = 8 + ft - 10
	GameState.inventory.clear()
	GameState.booth.clear()
	GameState.flags.erase("layout")
	GameState.flags.erase("stacks")
	BL.ensure_booth()

func give(id: String) -> Dictionary:
	var it: Dictionary = ItemDB.make_instance(id, "thrift", rng)
	it["condition"] = 90
	it["authentic"] = true
	GameState.add_item(it)
	return it

func out(it: Dictionary) -> int:
	var s := BL.best_free_slot(it)
	if s >= 0:
		GameState.booth[s] = str(it.uid)
	return s

## Nothing shares room with anything it shouldn't, and everything's inside the booth.
func tidy(what: String) -> void:
	var W := LY.width()
	var by := {}
	for s in LY.live_slots():
		var p := LY.pos_of(s)
		var r := LY.rect_of(p)
		check(r.position.x > -0.1 and r.end.x < W + 0.1 and r.end.y <= LY.CEIL + 0.1, "%s: %s inside the booth %s" % [what, str(LY.ids_at(s)), str(r)])
		var key := "%s/%d" % [str(p.on), int(p.get("d", 0))]
		if not by.has(key):
			by[key] = []
		by[key].append([r, LY.ids_at(s)])
		if str(p.on).contains(":"):
			var h := LY.holder(str(p.on))
			check(not h.is_empty(), "%s: stands on something" % what)
			if float(h.sf[4]) > 0.0:
				check(r.size.y <= float(h.sf[4]) + 0.6, "%s: %s clears the shelf above" % [what, str(LY.ids_at(s))])
			check(float(p.x) - float(p.w) * 0.5 >= float(h.sf[2]) - 0.4 and float(p.x) + float(p.w) * 0.5 <= float(h.sf[3]) + 0.4, "%s: %s doesn't hang off the edge" % [what, str(LY.ids_at(s))])
	for k in by:
		for i in by[k].size():
			for j in range(i + 1, by[k].size()):
				check(LY._area((by[k][i][0] as Rect2).grow(-0.05), by[k][j][0]) < 0.2, "%s: %s and %s don't share room on %s" % [what, str(by[k][i][1]), str(by[k][j][1]), k])
	for i in GameState.booth.size():
		if str(GameState.booth[i]) != "":
			check(LY._live(i, LY.pos_of(i)), "%s: %s has a place" % [what, str(LY.ids_at(i))])

func test_sizes() -> void:
	for id in ItemDB.all_ids():
		check(LY.sizes().has(str(id)), "%s has a real size" % id)
		if not LY.sizes().has(str(id)):
			continue
		var b := LY.box_of(str(id))
		var a := StackArt.content_frac(str(id))
		check(absf(a.position.x - b.position.x) < 0.045 and absf(a.end.y - b.end.y) < 0.045 and absf(a.size.x - b.size.x) < 0.07 and absf(a.size.y - b.size.y) < 0.07, "%s: sizes.json box matches its art (%s vs %s)" % [id, str(a), str(b)])
		var s := LY.size_of(str(id))
		var st := (float(s.w) / float(s.h)) / (b.size.x / b.size.y)
		check(st > 0.75 and st < 1.3, "%s: not stretched out of shape (%.2f)" % [id, st])
	# everything there is can go on show in an empty booth
	for id in ItemDB.all_ids():
		fresh(16)
		check(out(give(str(id))) >= 0, "%s can go on show" % id)

func test_fill() -> void:
	for ft in [10, 13, 16]:
		fresh(ft)
		rng.seed = 5 + ft
		var ids: Array = ItemDB.all_ids()
		var n := 0
		for k in 90:
			if out(give(str(ids[rng.randi() % ids.size()]))) >= 0:
				n += 1
		tidy("full %d ft" % ft)
		print("  %d ft: %d of 90 pieces fit" % [ft, n])
		check(n >= 20, "a %d ft booth takes a fair few pieces (%d)" % [ft, n])
		var before := {}
		for s in LY.live_slots():
			before[s] = LY.rect_of_slot(s)
		out(give("thimble_wren"))
		for s in before:
			check(LY.rect_of_slot(s) == before[s], "putting one more out moves nothing")
		var snap := LY.snapshot()
		LY.rearrange()
		tidy("rearranged %d ft" % ft)
		LY.restore(snap)
		for s in before:
			check(LY.rect_of_slot(s) == before[s], "undo puts everything back")

func test_filler() -> void:
	fresh(12)
	LY.data().fix.clear()
	var board := give("pemberton_sideboard")
	var bs := out(board)
	check(bs >= 0 and str(LY.pos_of(bs).on) == "floor", "the sideboard stands on the floor")
	var cups: Array = []
	for id in ["hollis_bluebird_teacup", "tube_radio", "larkspur_vase", "fire_bucket"]:
		var it := give(id)
		out(it)
		cups.append(it)
	var rects := {}
	for it in cups:
		var s := BL.slot_of(str(it.uid))
		check(LY.pos_of(s).on.begins_with("s%d:" % bs), "%s stands on the sideboard (%s)" % [it.id, str(LY.pos_of(s).on)])
		rects[s] = LY.rect_of_slot(s)
	BL.record_sale("theo", board, 900)
	check(BL.slot_of(str(board.uid)) < 0, "the sideboard's gone")
	var fills: Array = LY.data().fix.keys().filter(func(k): return bool(LY.data().fix[k].get("fill", false)))
	check(fills.size() == 1, "the mall's table came")
	for s in rects:
		check(LY.rect_of_slot(s).is_equal_approx(rects[s]), "nothing on it moved")
	check((LY.data().news as Array).size() == 1, "noted for Dot")
	check(LY.collect_fillers(true) == 0, "a loaded stand-in stays")
	GameState.pad_booth()
	BL.ensure_booth()
	tidy("stand-in")
	# saved and loaded, it's all still there
	var d = GameState._intify(JSON.parse_string(JSON.stringify(GameState.flags.layout)))
	GameState.flags["layout"] = d
	for s in rects:
		check(LY.rect_of_slot(s).is_equal_approx(rects[s]), "a save keeps every place")
	# your own chest takes its place
	var chest := give("apothecary_chest")
	var cs := LY.blank_slot()
	GameState.booth[cs] = str(chest.uid)
	var res := LY.replace_filler(str(fills[0]), cs)
	check(bool(res.ok), "the chest takes the mall table's place")
	check(not LY.data().fix.has(fills[0]), "the mall's table went back")
	var total := 1 + (res.back as Array).size()
	for it in cups:
		if BL.slot_of(str(it.uid)) >= 0:
			total += 1
	check(total == 5, "every piece is on show or in the stockroom")
	tidy("chest in")
	# empty stand-ins go back at closing
	BL.record_sale("theo", chest, 400)
	for it in cups:
		if BL.slot_of(str(it.uid)) >= 0:
			ST.remove(str(it.uid))
	check(LY.collect_fillers(true) >= 1 and LY.data().fix.is_empty(), "an empty stand-in goes back")

## Every kind of mall piece can be sent back or swapped for one of yours, loaded or not, and nothing goes missing.
func test_mall_pieces() -> void:
	var small := ["tin_robot", "music_box", "railway_lantern", "pocket_watch", "souvenir_mug", "teddy_bear", "hollis_bluebird_teapot"]
	for kind in LY.KINDS:
		fresh(16)
		LY.data().fix.clear()
		var fid := LY.add_fixture(kind)
		check(fid != "", "%s: borrowed" % kind)
		check(LY.mall_noun(fid) != "", "%s has a name" % kind)
		for id in small:
			var it := give(id)
			# (only on this piece: nothing else is lent, so what doesn't fit stays in the stockroom)
			var p := LY.find([id])
			if str(p.get("on", "")).begins_with(fid + ":"):
				var s := LY.blank_slot()
				GameState.booth[s] = str(it.uid)
				LY.write(s, p, str(it.uid), [id])
		var on := LY.on_body(fid).size()
		check(on > 0 or (LY.KINDS[kind].surf as Array).is_empty(), "%s: holds things (%d)" % [kind, on])
		var was := BL.booth_uids().size()
		var snap := LY.snapshot()
		var back := LY.remove_fixture(fid)
		check(not LY.data().fix.has(fid), "%s: removed" % kind)
		check(BL.booth_uids().size() + back.size() == was, "%s: every piece is on show or in the stockroom" % kind)
		tidy("without the " + kind)
		LY.restore(snap)
		check(LY.data().fix.has(fid) and LY.on_body(fid).size() == on, "%s: undo brings it back as it was" % kind)
		tidy("%s back again" % kind)
		# your own table in its place
		var t := give("harrowgate_table_large")
		var sp := LY.swap_place(fid, ["harrowgate_table_large"])
		if str(LY.KINDS[kind].on) == "wall" or (LY.KINDS[kind].surf as Array).is_empty():
			check(sp.is_empty(), "%s: nothing to swap" % kind)
			continue
		check(not sp.is_empty(), "%s: a table could stand there" % kind)
		var ts := LY.blank_slot()
		GameState.booth[ts] = str(t.uid)
		var res := LY.replace_filler(fid, ts)
		check(bool(res.ok) and not LY.data().fix.has(fid), "%s: swapped" % kind)
		check(BL.booth_uids().size() + (res.back as Array).size() == was + 1, "%s: nothing lost in the swap" % kind)
		tidy("swapped the " + kind)

func test_old_save() -> void:
	fresh(10)
	rng.seed = 9
	GameState.booth_size = 8
	var uids: Array = []
	for id in ["tin_robot", "pemberton_sideboard", "club_armchair", "carousel_horse", "typewriter", "silk_scarf", "river_landscape", "hollis_bluebird_teacup",
			"mantel_clock", "tube_radio", "duck_decoy", "steamer_trunk", "stand_mixer", "western_boots", "signet_ring"]:
		uids.append(str(give(id).uid))
	GameState.booth = uids.duplicate()
	GameState.flags.erase("layout")
	BL.ensure_booth()
	tidy("old save")
	var on := uids.filter(func(u): return BL.slot_of(u) >= 0)
	var spill: Array = LY.data().get("spill", [])
	check(on.size() + spill.size() == uids.size(), "an old save's pieces are all on show or in the stockroom (%d + %d)" % [on.size(), spill.size()])
	check(on.size() >= 10, "most of them stay out (%d)" % on.size())
	for u in uids:
		check(not GameState.get_item(u).is_empty(), "nothing lost")

func test_manual() -> void:
	fresh(10)
	var cup := give("hollis_bluebird_teacup")
	var sc := LY.scene()
	var tb := ""
	for k in LY.data().fix:
		if str(LY.data().fix[k].kind) == "table":
			tb = k
	var p := LY.snap(sc, ["hollis_bluebird_teacup"], tb + ":0", 95.0)
	check(not p.is_empty() and absf(float(p.x) + 96.0 - 95.0) < 1.5, "a cup goes where you tap")
	check(LY.snap(sc, ["hollis_bluebird_teacup"], "wall", 50.0).is_empty(), "a cup doesn't hang")
	check(LY.snap(sc, ["club_armchair"], tb + ":0", 95.0).is_empty(), "an armchair doesn't stand on a table")
	check(LY.snap(sc, ["mahogany_secretary"], "front", 50.0).is_empty(), "a tall secretary doesn't stand in the front row")
	var w := LY.snap(sc, ["oval_portrait"], "wall", 50.0, 60.0)
	check(not w.is_empty() and absf(float(w.x) - 50.0) < 4.0, "a portrait hangs where you tap (%s)" % str(w))
	# room runs out
	var n := 0
	for k in 60:
		if out(give("typewriter")) < 0:
			break
		n += 1
	check(n > 5 and n < 30, "space runs out (%d typewriters)" % n)
	tidy("typewriters")
	var s := BL.slot_of(str(GameState.inventory[1].uid))
	var was := BL.booth_uids().size()
	GameState.inventory[1]["display_only"] = true
	check(BL.booth_uids().size() == was - 1 and BL.out_uids().size() == was, "display only: out, but nobody buys it")
	GameState.inventory[1].erase("display_only")
	LY.ticket(str(GameState.booth[s]), 45)
	check((LY.data().sold as Array).size() == 1 and int(LY.data().sold[0].price) == 45, "a sold ticket stands where it was")
	check(cup.id != "", "")

func test_speed() -> void:
	fresh(16)
	rng.seed = 3
	var ids: Array = ItemDB.all_ids()
	for k in 120:
		give(str(ids[rng.randi() % ids.size()]))
	var t := Time.get_ticks_msec()
	for it in GameState.inventory.duplicate():
		out(it)
	var ms := Time.get_ticks_msec() - t
	print("  120 pieces tried in %d ms, %d out" % [ms, BL.booth_uids().size()])
	check(ms < 6000, "finding places is quick (%d ms)" % ms)

func run() -> void:
	rng.seed = 1
	for t in ["test_sizes", "test_fill", "test_filler", "test_mall_pieces", "test_old_save", "test_manual", "test_speed"]:
		print("- ", t)
		call(t)
	print("layout_test: %d failed" % failures)
