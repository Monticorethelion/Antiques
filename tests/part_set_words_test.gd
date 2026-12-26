extends "res://tests/lib/visits.gd"
## Some of a set sold together is called a part set, never a whole one.
## Run: tools/test.sh tests/part_set_words_test.gd

const BL := preload("res://scenes/booth/booth_logic.gd")
const PinCard := preload("res://scenes/booth/pin_card.gd")
const LY := preload("res://scenes/booth/layout.gd")
const ST := preload("res://scenes/booth/stacks.gd")

func run() -> void:
	for c in [["mabel", "harvest_bowls", 3], ["dez", "whirligig", 2], ["mabel", "harvest_bowls", 4]]:
		var pieces: Array = ItemDB.get_set(c[1]).pieces
		var whole: bool = c[2] == pieces.size()
		var at := "%s, %d of %d: " % [c[1], c[2], pieces.size()]
		day(44, 660)
		for i in GameState.booth.size():
			GameState.booth[i] = ""
		GameState.flags.erase(ST.KEY)
		GameState.flags.erase(LY.KEY)
		await goto("booth")
		var b = scene()
		for id in pieces.slice(0, c[2]):
			var it: Dictionary = ItemDB.make_instance(id, "estate", GameState.rng)
			it.merge({"condition": 90, "dirt": 0, "authentic": true, "paid": 5}, true)
			GameState.add_item(it)
			GameState.booth[BL.best_free_slot(it)] = str(it.uid)
		LY.settle()
		b._refresh_all(true)
		var sets := int(GameState.stats.get("sets_sold", 0))
		b.start_shift([c[0]])
		var card: Array = []
		await until("the report", func():
			if card.is_empty() and VN._choice.visible:
				for n in tree.root.find_children("*", "CanvasLayer", true, false):
					if n.get_script() == PinCard:
						card.append(str(n.spec.foot))
			return tree.get_nodes_in_group("patina_modal").any(func(m): return m.get_script() == b.ShiftReport), "Sell the")
		eq(b.report.sales.size(), c[2], at + "sold together")
		eq(card.any(func(t): return "whole" in t), whole, at + "the offer's card says " + str(card))
		eq(BL.visit_summary(b.report), "1 visitor · 1 sale (%s of %d)" % ["set" if whole else "part set", c[2]], at + "the count")
		for s in b.report.sales:
			eq(bool(s.get("part", false)), not whole, at + "the report's line")
		eq(int(GameState.stats.get("sets_sold", 0)) - sets, int(whole), at + "counted as a set sold")
		await until("the shift's end", func(): return b.mode == "curate")
	Engine.time_scale = 1.0
