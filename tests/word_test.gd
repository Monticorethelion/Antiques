extends "res://tools/test_base.gd"
## Word of mouth (scenes/booth/word.gd): who tells whom, when they come, and what they say.

const BL := preload("res://scenes/booth/booth_logic.gd")
const WD := preload("res://scenes/booth/word.gd")
const BE := preload("res://scenes/booth/beauty.gd")
const STY := preload("res://scenes/booth/booth_style.gd")

func run() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	GameState.new_game()
	GameState.inventory.clear()
	GameState.booth.clear()
	for k in ["layout", "stacks", "word", "known"]:
		GameState.flags.erase(k)
	BL.ensure_booth()
	for id in ItemDB.all_ids().filter(func(i): return str(ItemDB.get_def(str(i)).get("category", "")) == "toys").slice(0, 13):
		var it: Dictionary = ItemDB.make_instance(str(id), "estate", r)
		it.condition = 90
		it.dirt = 0
		GameState.add_item(it)
		var s := BL.best_free_slot(it)
		if s >= 0:
			GameState.booth[s] = str(it.uid)
	BL.ensure_booth()
	STY.set_style("lamps", "bulbs")
	STY.set_style("rug", "persian")
	check(BE.hearts() >= 4, "a lovely toy booth (%d hearts)" % BE.hearts())
	# every pairing of portrait and age gives a sensible word or none
	for slot in WD.WHO:
		check(BL.WALKIN_SLOTS.has(slot), "%s is a portrait" % slot)
		for age in [22, 40, 60, 81]:
			var rel := WD._rel(str(slot), age)
			var gap := int(WD.WHO[slot][0]) - int(age)
			check(not (gap < 0 and rel in ["mom", "dad", "aunt", "grandma", "grandpa"]), "%s for a %d-year-old: %s" % [slot, age, rel])
			check(not (gap > 0 and rel in ["son", "daughter", "grandson", "granddaughter"]), "%s for a %d-year-old: %s" % [slot, age, rel])
	# the people with stories of their own never get a made-up family
	for cid in BL.defs():
		check(WD.CIRCLE.has(cid), "%s has somebody to send" % cid)
		for sl in WD.CIRCLE.get(cid, ["", []])[1]:
			check(BL.WALKIN_SLOTS.has(sl), "%s: %s is a portrait" % [cid, sl])
	# a season of lookers
	var told := 0
	var came := {}
	var asked := 0
	for d in range(1, 85):
		GameState.day = d
		for k in 3:
			GameState.minute = 600 + k * 120
			for cid in ["mabel", "walkin_d", "hank"]:
				asked += 1
				var e := WD.tell(cid)
				if not e.is_empty():
					told += 1
					check(not str(e.text).contains("{") and str(e.text).length() < 70, str(e.text))
					check(str(e.slot) != cid, "nobody sends themselves")
					check(not (BL.cdef(cid).favourites as Array).has(str(e.cat)), "they tell of what isn't for them")
					check(not WD.promise(e).contains("{"), WD.promise(e))
					if not BL.is_walkin(cid):
						eq(str(e.rel), str(WD.CIRCLE[cid][0]), "%s sends somebody from their own circle" % cid)
					if told <= 4:
						print("  ", e.from, ": ", e.text, "  /  ", WD.promise(e))
			var vis := BL.draw_visitors(r, 3, d)
			var n := 0
			for cid in vis:
				eq(vis.count(cid), 1, "nobody twice")
				var h := WD.hello(str(cid))
				if h != "":
					n += 1
					if not came.has(d):
						came[d] = true
						eq((BL.cdef(str(cid)).favourites as Array).size(), 1, "they come for what they heard about")
						check(WD.came_line(str(cid)).ends_with("came by to see the toys."), WD.came_line(str(cid)))
						# sold out before they got here: they don't ask to be shown it
						var was := GameState.booth.duplicate()
						GameState.booth.fill("")
						check(not WD.hello(str(cid)).contains("Show me") and not WD.hello(str(cid)).contains("{"), WD.hello(str(cid)))
						GameState.booth = was
						if came.size() <= 4:
							print("    day ", d, " ", BL.cdef(str(cid)).who, ": ", h)
			check(n <= 1, "one sent guest at a time")
		check((WD.data().due as Array).size() <= WD.MAX_DUE, "never more than a few expected")
		GameState.day = d + 1
		WD.night()
	print("told %d of %d, came on %d days of 84" % [told, asked, came.size()])
	check(came.size() >= told - 4, "nearly everyone who's told comes")
	check(came.size() >= 15 and came.size() <= 70, "often enough to notice, not every day")
	# a plain booth: nobody says a word
	GameState.booth.fill("")
	BL.ensure_booth()
	for d in 40:
		GameState.day = 100 + d
		eq(WD.tell("mabel"), {}, "nothing to talk about")
