extends "res://tests/lib/visits.gd"
## Bag day at Second Chances: "$15 flat" is $15, whatever the stickers say, and everything in the bag is yours.
## Run: tools/test.sh tests/thrift_bag_day_test.gd

func run() -> void:
	for stickers in [[8, 8, 8, 8], [9, 7, 7], [10, 10, 5, 5, 5], [60, 1, 1, 1, 1]]:
		day(9)
		await goto("venue_thrift", {"no_travel": true})
		var s = scene()
		await until("Ike", func(): return not s.busy)
		s.deal = {"kind": "bag"}
		var bag: Array = []
		for st in s.stock:
			for e in s.stock[st]:
				if bag.size() < stickers.size() and str(ItemDB.get_def(str(e.inst.id)).size) == "s":
					e.price = stickers[bag.size()]
					bag.append(e)
		for e in bag:
			s.add_to_basket(e)
		GameState.money = 15
		var had := GameState.inventory.size()
		s.checkout()
		await until("the till", func(): return not s.busy, "Fill the bag")
		var paid: Array = bag.map(func(e): return int(e.inst.get("paid", 0)))
		eq(GameState.money, 0, "stickers %s: the till takes $15" % [stickers])
		eq(GameState.inventory.size() - had, stickers.size(), "stickers %s: the whole bag's yours" % [stickers])
		eq(paid.reduce(func(a, b): return a + b), 15, "stickers %s: what the pieces cost, %s, is $15 together" % [stickers, paid])
		check(paid.min() >= 1, "stickers %s: nothing was free: %s" % [stickers, paid])
	Engine.time_scale = 1.0
