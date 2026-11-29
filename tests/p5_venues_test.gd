extends "res://tools/test_base.gd"
## Headless logic tests for P5: storage auction day generation and estate stock + Marisol's haggle rules.

const AData := preload("res://scenes/venues/auction/auction_data.gd")
const EData := preload("res://scenes/venues/estate/estate_data.gd")

func run() -> void:
	GameState.load_preset("midgame")
	# --- auction days are deterministic per day and well-formed
	for day in [3, 7, 12, 18, 25]:
		var d: Dictionary = AData.make_day(day)
		var d2: Dictionary = AData.make_day(day)
		check(d.units.size() >= 3 and d.units.size() <= 4, "3-4 units on day %d" % day)
		eq(d.units.size(), d2.units.size(), "same day, same sheet")
		check(d.rivals.size() >= 2 and d.rivals.size() <= 4, "2-4 rivals on day %d (%d)" % [day, d.rivals.size()])
		for u in d.units:
			check(not (u.items as Array).is_empty(), "unit %s has items" % u.label)
			check((u.objects as Array).size() >= 1, "unit %s has piles" % u.label)
			for it in u.items:
				check(ItemDB.get_def(str(it.id)).size() > 0, "auction item %s exists" % it.id)
			# the pile: dense, layered, everything of value hidden
			var mins := {"5x5": 6, "5x10": 9, "10x10": 12, "10x15": 15}   # DESIGN §5: 6-14 finds, bigger for 10x15
			check(u.items.size() >= int(mins[u.size]), "unit %s (%s) is crammed: %d items" % [u.label, u.size, u.items.size()])
			check(u.objects.size() > u.items.size() / 3, "unit %s has plenty of containers (%d)" % [u.label, u.objects.size()])
			var placed := {}
			var stacked := 0
			for o in u.objects:
				check(o.has("x") and o.has("y") and o.has("row") and o.has("wave"), "object laid out")
				if int(o.stack_on) >= 0:
					stacked += 1
				for i in o.items:
					placed[int(i)] = true
					var inst: Dictionary = u.items[int(i)]
					if str(o.kind) == "loose":
						check(AData.is_junk(inst), "only junk lies bare (%s)" % inst.id)
				var note: String = AData.peek_note(o, u.items)
				for i in o.items:
					var nm := str(ItemDB.get_def(str(u.items[int(i)].id)).name)
					if str(o.kind) != "loose":
						check(note.findn(nm) < 0, "peek clue never names the item (%s)" % note)
			eq(placed.size(), u.items.size(), "every item in unit %s sits somewhere" % u.label)
			print("  day %d unit %s %s: %d items, %d objects, %d stacked, waves %d, tv %d" % [day, u.label, u.size, u.items.size(), u.objects.size(), stacked, u.waves, u.true_value])
	# bid increments climb
	check(AData.increment(20) < AData.increment(300), "increments grow with the bid")
	check(AData.increment(2000) >= 100, "big bids move in hundreds")
	# truck capacity
	var cap := AData.truck_cap()
	GameState.perks.append("big_truck")
	check(AData.truck_cap() > cap, "big_truck raises capacity")
	GameState.perks.erase("big_truck")

	# --- estate stock
	for day in [4, 9, 18]:
		var fam: Dictionary = EData.family_for_day(day)
		var st: Dictionary = EData.stock(day, fam)
		check(st.all.size() >= 8, "estate day %d has stock (%d)" % [day, st.all.size()])
		var ids := {}
		var with_story := 0
		for e in st.all:
			check(int(e.price) > 0, "tag price > 0")
			check(not ids.has(str(e.inst.id)), "no duplicate item ids in one house")
			ids[str(e.inst.id)] = true
			if str(e.inst.get("provenance", "")) != "":
				with_story += 1
			check(EData.item_floor(e) <= int(e.price), "floor <= tag")
			if bool(e.attached):
				check(EData.item_floor(e) >= int(int(e.price) * 0.85), "family pieces have a high floor")
		check(with_story >= st.all.size() / 3, "most things carry family stories")
	# silver tongue lowers floors
	var e0 := {"price": 100, "attached": false}
	var f0 := EData.item_floor(e0)
	GameState.perks.append("silver_tongue")
	check(EData.item_floor(e0) < f0, "silver_tongue gives more room")
	GameState.perks.erase("silver_tongue")
	check(EData.bundle_factor(8) < EData.bundle_factor(4) and EData.bundle_factor(4) < EData.bundle_factor(1), "bundle discounts")
	# lines format with amounts
	var rng := RandomNumberGenerator.new()
	check(EData.line(rng, "final", 120).find("$120") >= 0, "final line names the price")
