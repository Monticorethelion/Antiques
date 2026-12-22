extends "res://tools/test_base.gd"
## How the booth looks (scenes/booth/beauty.gd): color tags, the four parts, hearts, one idea, and what it does to the
## crowd.

const BL := preload("res://scenes/booth/booth_logic.gd")
const BE := preload("res://scenes/booth/beauty.gd")
const LY := preload("res://scenes/booth/layout.gd")
const STY := preload("res://scenes/booth/booth_style.gd")

func _give(id: String, r: RandomNumberGenerator) -> Dictionary:
	var it: Dictionary = ItemDB.make_instance(id, "estate", r)
	it.condition = 90
	it.dirt = 0
	it.authentic = true
	GameState.add_item(it)
	return it

func _empty() -> void:
	GameState.new_game()
	GameState.inventory.clear()
	GameState.booth.clear()
	GameState.flags.erase("layout")
	GameState.flags.erase("stacks")
	BL.ensure_booth()

func _stock(ids: Array, r: RandomNumberGenerator) -> void:
	for id in ids:
		var it := _give(str(id), r)
		var s := BL.best_free_slot(it)
		if s >= 0:
			GameState.booth[s] = str(it.uid)
	BL.ensure_booth()

func run() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 4
	# every item has one or two colors the file knows
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/colors.json"))
	for id in ItemDB.all_ids():
		var cs := BE.colors_of(str(id))
		check(cs.size() in [1, 2], "%s has one or two colors" % id)
		for c in cs:
			check(d.labels.has(c), "%s: %s is a color" % [id, c])
	for id in d["items"]:
		check(not ItemDB.get_def(str(id)).is_empty(), "%s in colors.json exists" % id)
	eq(BE.colors_text("hollis_bluebird_creamer"), "White and blue", "said in words")
	# an empty booth: one heart, and a kind word
	_empty()
	var l := BE.look()
	eq(int(l.hearts), 1, "nothing out: one heart")
	check(str(l.idea) != "", "...and something to try")
	eq(BE.crowd(), 1.0, "a plain booth loses nothing")
	# the same sort of things together beat a scatter; dressing helps; more hearts never cost visitors
	var toys: Array = ItemDB.all_ids().filter(func(i): return str(ItemDB.get_def(str(i)).get("category", "")) == "toys").slice(0, 14)
	_stock(toys, r)
	var t := BE.look()
	print("toys, bare: ", t.score, " ", t.hearts, " ", t.parts, " | ", t.idea)
	check(float(t.parts.theme) > 0.95, "all toys: a clear theme (%.2f)" % float(t.parts.theme))
	eq(str(t.theme.cat), "toys", "...toys")
	var before := int(t.score)
	STY.set_style("wall", "teal")
	STY.set_style("rug", "persian")
	STY.set_style("lamps", "bulbs")
	var t2 := BE.look()
	print("toys, dressed: ", t2.score, " ", t2.hearts, " ", t2.parts, " | ", t2.idea)
	check(int(t2.score) > before, "dressing it lifts the look (%d > %d)" % [int(t2.score), before])
	check(float(BL.appeal().parts.variety) > 0.9, "a toy booth isn't marked down for being a toy booth")
	for k in BE.PARTS:
		check(float(t2.parts[k]) >= 0.0 and float(t2.parts[k]) <= 1.0, "%s within 0..1" % k)
		check(str(t2.notes[k]) != "", "%s has a word" % k)
	var plain := BL.base_visitors(60) / BE.crowd()
	check(BL.base_visitors(60) >= plain - 0.001, "more hearts, no fewer people")
	# a jumble
	var all := ItemDB.all_ids()
	for sd in 5:
		_empty()
		r.seed = 20 + sd
		var mix: Array = []
		for k in 16:
			mix.append(all[r.randi_range(0, all.size() - 1)])
		_stock(mix, r)
		l = BE.look()
		print("jumble: ", l.score, " ", l.hearts, " ", l.parts, " | ", l.notes.color, " | ", l.idea)
		check(int(l.hearts) <= 4, "a random jumble isn't a picture")
	# speed: this runs every time something moves
	var t0 := Time.get_ticks_usec()
	for k in 50:
		BE.look()
	print("look(): %.2f ms" % ((Time.get_ticks_usec() - t0) / 50000.0))
