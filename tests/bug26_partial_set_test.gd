extends "res://tools/test_base.gd"
## Tracker #26: two or more pieces of a set on show sell together at a premium.

const BL := preload("res://scenes/booth/booth_logic.gd")

func run() -> void:
	GameState.load_preset("midgame")
	var r := RandomNumberGenerator.new()
	r.seed = 26
	for i in GameState.booth.size():
		GameState.booth[i] = ""
	var uids := []
	for id in ["hollis_bluebird_teapot", "hollis_bluebird_teacup"]:
		var inst: Dictionary = ItemDB.make_instance(id, "estate", r)
		inst.condition = 90
		inst.dirt = 3
		inst.authentic = true
		GameState.add_item(inst)
		var slot := BL.best_free_slot(inst)
		GameState.booth[slot] = str(inst.uid)
		uids.append(str(inst.uid))
	# find a collector of this set (or anyone who loves ceramics)
	var found := {}
	for cid in BL.defs():
		for k in 6:
			var o := BL.partial_set_offer(cid, r)
			if not o.is_empty():
				found = o
				break
		if not found.is_empty():
			break
	check(not found.is_empty(), "someone offers for the two Hollis pieces")
	if not found.is_empty():
		check(bool(found.partial), "offer is marked partial")
		check(int(found.price) > int(found.single), "partial offer beats selling singly (%d vs %d)" % [found.price, found.single])
		check((found.uids as Array).size() == 2, "both pieces in the offer")
	print("bug26 done, failures: ", failures)
