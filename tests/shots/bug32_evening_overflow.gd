extends "res://tools/shot_script_base.gd"
## Bug tracker #32: a very busy day must never push "Lock up & sleep" off the screen.

const EveningSummary := preload("res://scenes/hub/evening_summary.gd")

func run():
	GameState.load_preset("midgame")
	await goto("hub")
	await wait(0.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 32
	var ids: Array = ItemDB.all_ids()
	for i in 14:
		var inst := ItemDB.make_instance(str(ids[i % ids.size()]), "thrift", rng)
		inst.paid = 5 + i
		inst.spec_read = {"stamp": "ceramics"}
		GameState.add_item(inst)
	for i in 16:
		GameState.ledger.append({"day": GameState.day, "amount": 40 + i * 7, "reason": "Sold %s Victorian Walnut Tambour Mantel Clock No. %d on Swapline" % ["Exceptionally Lovely", i]})
	for i in 4:
		GameState.ledger.append({"day": GameState.day, "amount": -(12 + i), "reason": "Second Chances: Hand-painted Larkspur Falls Sugar Bowl %d" % i})
	GameState.rent_owed = 180
	GameState.minute = GameState.DAY_END
	EveningSummary.present()
	await wait(1.0)
	await shot("evening_busy_day")
	var b := find_button("Lock up")
	check(b != null, "sleep button exists")
	if b:
		var vp := tree.root.get_visible_rect()
		var r := b.get_global_rect()
		# account for the modal's fit scale
		var xf := b.get_global_transform_with_canvas()
		var rr := Rect2(xf.origin, r.size * xf.get_scale())
		print("sleep button rect: ", rr, " viewport: ", vp)
		check(vp.encloses(rr), "sleep button fully on screen (%s in %s)" % [rr, vp])
		await tap(rr.get_center())
		await wait(0.6)
		var m := tree.get_nodes_in_group("patina_modal")
		check(m.is_empty() or not (m[0] is EveningSummary), "tapping the button closed the ledger")
	return failures
