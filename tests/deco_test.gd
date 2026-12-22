extends "res://tools/test_base.gd"
## Decorations to unlock (scenes/booth/deco.gd) and what the booth gets known for (known_for.gd).

const BL := preload("res://scenes/booth/booth_logic.gd")
const DC := preload("res://scenes/booth/deco.gd")
const KF := preload("res://scenes/booth/known_for.gd")
const LY := preload("res://scenes/booth/layout.gd")
const STY := preload("res://scenes/booth/booth_style.gd")

var r := RandomNumberGenerator.new()

func _fresh() -> void:
	GameState.new_game()
	GameState.inventory.clear()
	GameState.booth.clear()
	for k in ["layout", "stacks", "deco", "known"]:
		GameState.flags.erase(k)
	BL.ensure_booth()

func _stock(ids: Array) -> void:
	for id in ids:
		var it: Dictionary = ItemDB.make_instance(str(id), "estate", r)
		it.condition = 90
		it.dirt = 0
		GameState.add_item(it)
		var s := BL.best_free_slot(it)
		if s >= 0:
			GameState.booth[s] = str(it.uid)
	BL.ensure_booth()

## Share of a day's browsers who love `cat`.
func _share(cat: String) -> float:
	var n := 0
	var hit := 0
	var day0 := GameState.day
	for d in 60:
		GameState.day = day0 + d
		for cid in BL.draw_visitors(r, 5, GameState.day):
			n += 1
			hit += int((BL.cdef(str(cid)).get("favourites", []) as Array).has(cat))
	GameState.day = day0
	return float(hit) / n

func run() -> void:
	r.seed = 11
	_fresh()
	# the catalogue
	var ways := {}
	var FR = DC.FR
	for e in DC.all():
		var g: Dictionary = e["get"]
		eq(g.keys().filter(func(k): return k in ["buy", "find", "known", "set", "sale", "friend", "fest"]).size(), 1, "%s has one way to get it" % e.id)
		ways[g.keys()[0]] = true
		check(DC.way(e).length() > 6 and DC.way(e).length() < 75, "%s says how: %s" % [e.id, DC.way(e)])
		if g.has("known"):
			check(ItemDB.categories().has(str(g.known)), "%s: a real category" % e.id)
		if g.has("set"):
			check(not ItemDB.get_set(str(g.set)).is_empty(), "%s: a real set" % e.id)
		if g.has("friend"):
			check(FR.is_friend(str(g.friend)), "%s: a real friend" % e.id)
			check(DC.GIFTS.has("%s:%s" % [e.kind, e.id]), "%s: comes with a word" % e.id)
		if str(e.kind) == "prop":
			check(LY.KINDS.has("prop_" + str(e.id)), "%s can stand in the booth" % e.id)
		else:
			check(STY.list(str(e.kind)).any(func(x): return str(x[0]) == str(e.id)), "%s is in the Dress panel" % e.id)
	check(DC.all().size() >= 60 and ways.size() == 7, "%d decorations, %d ways" % [DC.all().size(), ways.size()])
	# free things are yours, the rest aren't yet
	check(DC.has("wall", "brick") and not DC.has("wall", "gingham"), "free stays free")
	eq(DC.check(), [], "nothing earned on day one")
	# buying
	GameState.money = 50
	check(DC.buy("wall:gingham") and GameState.money == 25 and DC.has("wall", "gingham"), "bought")
	check(not DC.buy("wall:gingham") and not DC.buy("wall:ferns") and not DC.buy("wall:decofans"), "not twice, not without the money, not what isn't for sale")
	eq(GameState.money, 25, "...and nothing charged")
	# trying one on isn't having it
	STY.preview["rug"] = "tiger"
	eq(STY.get_style("rug"), "tiger", "tried on")
	STY.preview.clear()
	eq(STY.get_style("rug"), "none", "and put back")
	# a set sold whole; a big sale
	var set_ids: Array = ItemDB.get_set("nightjar_suite").pieces
	DC.sold(set_ids.slice(1), 100)
	check(not DC.check().has("wall:moonstars"), "part of the set won't do")
	DC.sold(set_ids, 1000)
	var got := DC.check()
	check(got.has("wall:moonstars") and got.has("tags:brass"), "the whole set and a $1,000 sale: %s" % str(got))
	eq((DC.data().news as Array).size(), got.size(), "waiting to be shown")
	# a friend, a festival
	FR.entry("june")["pts"] = 0
	GameState.flags["fs_porch_1"] = {"d": 13, "pts": 1}
	check(DC.check().has("garland:bunting"), "went to the Porch Sale")
	# found while buying: about as often as it says, once a day
	var found := 0
	for d in 200:
		GameState.day = d + 1
		found += int(DC.search("thrift") != "")
		eq(DC.search("thrift"), "", "once a day")
	eq(found, DC.all().filter(func(e): return str(e["get"].get("find", "")) == "thrift").size(), "every thrift find turns up in the end, and no more")
	# saves keep it (JSON turns whole numbers to floats)
	GameState.flags["deco"] = JSON.parse_string(JSON.stringify(GameState.flags["deco"]))
	check(DC.has("wall", "moonstars") and DC.check() is Array, "still yours after loading")
	# ---- known for
	_fresh()
	_stock(ItemDB.all_ids().filter(func(i): return str(ItemDB.get_def(str(i)).get("category", "")) == "toys").slice(0, 13))
	var s0 := _share("toys")
	check(s0 > 0.18 and s0 < 0.33, "a new toy booth sees about the usual people (%.2f)" % s0)
	var at := [0.0, 0.0]
	for d in 30:
		KF.night()
		if d == 6:
			at[0] = KF.level("toys")
			at[1] = _share("toys")
	var s3 := _share("toys")
	print("toy lovers: at first %.2f, after a week %.2f (level %.2f), known all over %.2f; %s" % [s0, at[1], at[0], s3, KF.line()])
	check(s0 < at[1] and at[1] < s3, "toy people come more and more often")
	check(s3 > 0.42 and s3 < 0.65, "about half, at most")
	check(float(at[0]) > 0.2 and float(at[0]) < 0.6, "a week in, it's only starting (%.2f)" % float(at[0]))
	check(DC.check().has("wall:tinstars"), "known for toys: tin stars")
	check((KF.data().news as Array).size() >= 2, "people said so")
	check(KF.line().contains("toys"), KF.line())
	# fading: a few days empty costs little, a change of theme a couple of weeks
	var lv := KF.level("toys")
	GameState.booth.fill("")
	for d in 5:
		KF.night()
	check(KF.level("toys") > lv - 0.1, "sold out for five days: still known (%.2f)" % KF.level("toys"))
	GameState.inventory.clear()
	BL.ensure_booth()
	_stock(ItemDB.all_ids().filter(func(i): return str(ItemDB.get_def(str(i)).get("category", "")) == "jewelry").slice(0, 13))
	var days := 0
	while KF.level("toys") > 0.0 and days < 60:
		KF.night()
		days += 1
	check(days >= 10 and days <= 21, "toys forgotten after %d days of jewelry" % days)
	check(KF.top().size() <= 2, "two things at most")
