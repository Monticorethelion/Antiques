extends "res://tools/test_base.gd"
## P3: headless logic tests for ItemDB (catalogue integrity, loot tables, value math, sets, appraisal).
## Run with: tools/test.sh tests/p3_itemdb_test.gd   (needs the project's autoloads, so running this file
## directly with `godot -s` fails: ItemDB/GameState/Router aren't loaded in that mode).

func run() -> void:
	GameState.new_game()
	var ids: Array = ItemDB.all_ids()
	check(ids.size() >= 55, "catalogue has ~60 items (%d)" % ids.size())
	# --- catalogue integrity -----------------------------------------------------------
	var cats := {}
	for id in ids:
		var d: Dictionary = ItemDB.get_def(id)
		cats[d.category] = int(cats.get(d.category, 0)) + 1
		check(ItemDB.CATEGORIES.has(d.category), "%s has a valid category" % id)
		check(d.rarity >= 1 and d.rarity <= 5, "%s rarity" % id)
		check(["s", "m", "l"].has(d.size), "%s size" % id)
		check(d.tells.size() >= 2 and d.tells.size() <= 4, "%s tells" % id)
		check(d.base_value > 0, "%s base value" % id)
		check(ItemDB.art(id) != null, "%s has art" % id)
	for c in ItemDB.CATEGORIES:
		check(int(cats.get(c, 0)) >= 4, "category %s has >= 4 items" % c)
	var sets: Dictionary = ItemDB.sets()
	check(sets.size() >= 8, "at least 8 sets")
	check(sets.has("larkspur"), "larkspur set exists")
	for sid in sets:
		var s: Dictionary = sets[sid]
		check(s.pieces.size() >= 3 and s.pieces.size() <= 6, "%s has 3..6 pieces" % sid)
		check(s.multiplier >= 1.6 and s.multiplier <= 2.5, "%s multiplier in range" % sid)
		for p in s.pieces:
			eq(ItemDB.get_def(p).set_id, sid, "piece %s points back to its set" % p)
			eq(ItemDB.sets_for(p), [sid], "sets_for(%s)" % p)

	# --- value math ------------------------------------------------------------------------
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var base := ItemDB.make_instance("larkspur_teapot", "estate", rng)
	base.quality = 0.6; base.condition = 90; base.dirt = 10; base.authentic = true
	var v0 := ItemDB.market_value(base)
	check(v0 > 200 and v0 < 1200, "teapot value sane (%d)" % v0)
	var dirty_i := base.duplicate(); dirty_i.dirt = 90
	check(ItemDB.market_value(dirty_i) < v0, "dirt lowers value")
	var broken := base.duplicate(); broken.condition = 20
	check(ItemDB.market_value(broken) < v0 * 0.5, "damage lowers value a lot")
	var fake := base.duplicate(); fake.authentic = false
	check(ItemDB.market_value(fake) < v0 * 0.2, "fakes are worth little")
	var good := base.duplicate(); good.quality = 1.0
	check(ItemDB.market_value(good) > v0, "quality raises value")
	GameState.perks.append("spec_glass_ceramics")
	var vp := ItemDB.market_value(base)
	check(vp >= int(v0 * 1.05) and vp <= int(v0 * 1.16), "perk gives ~+10%% (%d -> %d)" % [v0, vp])
	GameState.perks.clear()
	# every item: sane value spread
	for id in ids:
		var inst := ItemDB.make_instance(id, "antique", rng)
		var mv := ItemDB.market_value(inst)
		check(mv >= 1 and mv <= 4000, "%s value in sane bounds (%d)" % [id, mv])

	# --- loot tables -------------------------------------------------------------------------
	var stats := {}
	for src in ItemDB.SOURCES:
		var r := RandomNumberGenerator.new()
		r.seed = 99
		var tot := 0.0; var junk := 0; var rare := 0; var fakes := 0; var q := 0.0; var cond := 0.0; var prov := 0; var setp := 0
		# (a big enough sample that a bound is never the dice: how widely two sources vary is set by a few big finds)
		var n := 6000
		var sq := 0.0
		var tot_ns := 0.0
		var n_ns := 0
		for i in n:
			var it := ItemDB.roll_item(src, r)
			var d: Dictionary = ItemDB.get_def(it.id)
			var mv0 := float(ItemDB.market_value(it))
			tot += mv0
			sq += mv0 * mv0
			# rw7: Larkspur rolls are always later copies now (one-of-one registry); the value shape of a
			# source is compared without them
			if str(d.set_id) != "larkspur":
				tot_ns += mv0
				n_ns += 1
			if d.base_value <= 15: junk += 1
			if d.rarity >= 4: rare += 1
			if not it.authentic: fakes += 1
			if it.provenance != "": prov += 1
			if d.set_id != "": setp += 1
			q += it.quality
			cond += it.condition
		stats[src] = {"avg": tot / n, "junk": float(junk) / n, "rare": float(rare) / n, "fake": float(fakes) / n,
			"q": q / n, "cond": cond / n, "prov": float(prov) / n, "set": float(setp) / n,
			"cv": sqrt(maxf(sq / n - (tot / n) * (tot / n), 0.0)) / maxf(tot / n, 1.0), "avg_ns": tot_ns / maxf(1.0, float(n_ns))}
		print(src, " ", stats[src])
	check(stats.thrift.avg < stats.estate.avg, "thrift cheaper than estate")
	check(stats.estate.avg < stats.antique.avg, "estate cheaper than antique store")
	check(stats.thrift.junk > 0.35, "thrift is mostly junk")
	check(stats.antique.junk < 0.05, "antique store has very little junk")
	check(stats.thrift.rare > 0.005 and stats.thrift.rare < 0.08, "thrift has rare sleepers, but rarely")
	check(stats.antique.rare > stats.thrift.rare * 4.0, "antique store has far better rare odds")
	check(stats.antique.q > stats.thrift.q + 0.2, "antique store has best hidden quality")
	check(stats.online.fake > stats.antique.fake * 2.5, "online has more fakes")
	check(stats.antique.fake < stats.thrift.fake * 0.6, "antique store sells far fewer fakes than thrift")
	check(stats.estate.prov > 0.9, "estate items carry provenance")
	check(stats.estate.set > stats.thrift.set * 2.0, "estates favour set pieces")
	check(stats.thrift.set < 0.25, "set pieces are uncommon in thrift bins (%.2f)" % stats.thrift.set)
	check(stats.antique.rare > stats.estate.rare * 1.25, "antique store has the best rare odds (%.2f vs estate %.2f)" % [stats.antique.rare, stats.estate.rare])
	check(stats.auction.cond < stats.antique.cond, "auction lots are rougher")
	# rw7: estates no longer roll genuine Larkspur pieces ($220-560 each), so their average sits ~13% lower
	# than before (0.60 -> ~0.51 of June's); still mid-to-high value
	check(stats.estate.avg_ns > stats.antique.avg_ns * 0.48, "estates are mid-to-high value (%d vs %d, Larkspur copies aside)" % [int(stats.estate.avg_ns), int(stats.antique.avg_ns)])
	check(stats.estate.avg > stats.auction.avg * 2.0, "estates beat random auction lots on value")
	check(stats.online.cv > stats.auction.cv * 1.1 and stats.online.rare > stats.auction.rare * 2.5, "online listings vary more widely than auction lots")
	check(stats.online.avg > stats.auction.avg * 1.2, "online averages above auction junk")
	# filters
	var fr := RandomNumberGenerator.new(); fr.seed = 3
	for i in 50:
		var it := ItemDB.roll_item("estate", fr, {"category": "toys"})
		eq(ItemDB.get_def(it.id).category, "toys", "category filter")
	for i in 50:
		var it := ItemDB.roll_item("auction", fr, {"max_value": 30})
		check(ItemDB.get_def(it.id).base_value <= 30, "max_value filter")
	eq(ItemDB.roll_lot("auction", fr, 10).size(), 10, "roll_lot count")
	var misd := 0
	for i in 400:
		if ItemDB.roll_item("online", fr).get("misdescribed", false): misd += 1
	check(misd > 20, "online has misdescribed listings (%d)" % misd)

	# --- sets ------------------------------------------------------------------------------------
	GameState.new_game()
	var sr := RandomNumberGenerator.new(); sr.seed = 5
	var uids: Array = []
	for p in ItemDB.get_set("meadowlark").pieces:
		var it := ItemDB.make_instance(p, "estate", sr)
		it.authentic = true
		GameState.add_item(it)
		uids.append(it.uid)
	eq(ItemDB.set_bonus("meadowlark", uids.slice(0, 1)), 1.0, "single piece: no bonus")
	var partial := ItemDB.set_bonus("meadowlark", uids.slice(0, 3))
	check(partial > 1.0 and partial < 1.7, "partial set: small bonus (%f)" % partial)
	eq(ItemDB.set_bonus("meadowlark", uids), 1.7, "complete set: full multiplier")
	var prog := ItemDB.set_progress("meadowlark")
	check(prog.complete and prog.count == 4, "set_progress complete")
	var sum := 0
	for u in uids: sum += ItemDB.market_value(GameState.get_item(u))
	var sv := ItemDB.set_value("meadowlark", uids)
	check(sv > sum * 1.6, "set value beats selling singly (%d vs %d)" % [sv, sum])
	check(ItemDB.market_value(GameState.get_item(uids[0]), true) > ItemDB.market_value(GameState.get_item(uids[0])), "with_set raises value")
	GameState.remove_item(uids[3])
	prog = ItemDB.set_progress("meadowlark")
	check(not prog.complete and prog.missing.size() == 1, "set_progress missing piece")

	# --- appraisal -----------------------------------------------------------------------------
	for skill in [0.0, 0.5, 1.0]:
		var ar := RandomNumberGenerator.new(); ar.seed = 11
		var inside := 0; var width := 0.0; var n := 400
		for i in n:
			var it := ItemDB.roll_item("antique", ar)
			it.authentic = true
			var res := ItemDB.appraise(it, skill, 1, ar)
			var mv := ItemDB.market_value(it)
			if mv >= it.est_low and mv <= it.est_high: inside += 1
			width += float(it.est_high - it.est_low) / maxf(1.0, mv)
		print("appraise skill ", skill, " inside ", float(inside) / n, " width ", width / n)
		check(float(inside) / n > 0.85, "appraisal contains the true value most of the time (skill %s)" % skill)
		check(float(inside) / n < 0.995, "appraisal can still miss now and then (skill %s)" % skill)
		stats["w%d" % int(skill * 10)] = width / n
	check(stats["w10"] < stats["w0"] * 0.45, "range shrinks with skill")
	# fake detection
	var dr := RandomNumberGenerator.new(); dr.seed = 2
	var det := 0
	for i in 200:
		var it := ItemDB.make_instance("tin_robot", "online", dr)
		it.authentic = false
		if ItemDB.appraise(it, 1.0, 2, dr).repro_detected: det += 1
	check(det > 150, "experts usually spot fakes (%d/200)" % det)

	# --- labels, workshop, notebook ---------------------------------------------------------------
	eq(ItemDB.condition_label({"condition": 100}), "Mint", "condition label")
	eq(ItemDB.dirt_label({"dirt": 90}), "Filthy", "dirt label")
	eq(ItemDB.category_label("books_paper"), "Books & Paper", "category label")
	var small := {"id": "postcard_falls", "condition": 95, "dirt": 10}
	var big := {"id": "mahogany_secretary", "condition": 30, "dirt": 70}
	eq(ItemDB.workshop_minutes(small, "clean"), 15, "small common clean = 15 min")
	check(ItemDB.workshop_minutes(big, "restore") >= 2880, "big rare restore takes days (%d)" % ItemDB.workshop_minutes(big, "restore"))
	print("durations ", ItemDB.duration_label(15), " ", ItemDB.duration_label(150), " ", ItemDB.duration_label(4320))
	GameState.new_game()
	ItemDB.record_price("tin_robot", 120)
	ItemDB.record_price("tin_robot", 95, "estate", 4)
	var plog: Array = ItemDB.price_log("tin_robot")
	eq(plog.size(), 2, "price log keeps every observation")
	eq(int(plog[-1].day), 4, "price log records the day")
	eq(str(plog[-1].where), "estate", "price log records where")
	eq(ItemDB.price_range("tin_robot"), Vector2i(95, 120), "price range from notebook")
	check(not ItemDB.is_researched("tin_robot"), "not researched yet")
	ItemDB.research("tin_robot")
	check(ItemDB.is_researched("tin_robot"), "researched")
	ItemDB.record_price("nope_not_real", 5)
	check(not GameState.notebook.has("nope_not_real"), "unknown ids ignored")
	var th := ItemDB.thumb("tin_robot", 96)
	check(th != null and th.get_width() == 96, "thumb is resized")
	# condition / dirt presentation layer
	var grimy_i := {"uid": "t1", "id": "larkspur_vase", "condition": 20, "dirt": 90}
	var clean_i := {"uid": "t2", "id": "larkspur_vase", "condition": 100, "dirt": 0}
	var la := ItemDB.art_layers(grimy_i)
	var lb := ItemDB.art_layers(clean_i)
	check(la.dirt > 0.85 and la.wear > 0.75 and la.shine == 0.0, "grimy_i layers")
	check(lb.dirt == 0.0 and lb.wear == 0.0 and lb.shine > 0.0, "clean layers shine")
	eq(ItemDB.art_layers({"id": "postcard_mill"}).style, 2, "paper style for books_paper")
	var m := ItemDB.condition_material(grimy_i)
	check(m != null and m.shader != null, "condition material has shader")
	check(absf(float(m.get_shader_parameter("dirt")) - 0.9) < 0.01, "dirt param passed")
	var tr := ItemDB.make_art(grimy_i, 96)
	check(tr.texture != null and tr.material != null, "make_art gives textured rect with look")
	tr.free()
	print("P3 itemdb test done, failures=", failures)
