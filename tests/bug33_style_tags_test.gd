extends "res://tools/test_base.gd"
## Tracker #33: style tags that customers can prefer.

const BL := preload("res://scenes/booth/booth_logic.gd")

func run() -> void:
	GameState.load_preset("midgame")
	var r := RandomNumberGenerator.new()
	r.seed = 33
	var untagged := 0
	for id in ItemDB.all_ids():
		if ItemDB.styles_of(str(id)).is_empty():
			untagged += 1
	check(untagged == 0, "every item has at least one style (%d missing)" % untagged)
	for cid in BL.defs():
		check(not ItemDB.customer_styles(str(cid)).is_empty(), "%s has a style taste" % cid)
	check(ItemDB.style_label("pop_art") == "Pop art", "labels read nicely")
	# Mabel likes floral + bird; Hollis Bluebird is bird. Compare against an untagged copy.
	var inst: Dictionary = ItemDB.make_instance("hollis_bluebird_teacup", "estate", r)
	inst.condition = 85
	inst.dirt = 5
	inst.authentic = true
	check(BL.style_matches("mabel", inst) >= 1, "Mabel's taste matches the bluebird cup")
	var with_style: Dictionary = BL.valuation("mabel", inst, 60)
	check((with_style.notes as Array).has("style"), "valuation notes the style match")
	# Kenji (regal, elegant) has no taste for a tin mouse
	var mouse: Dictionary = ItemDB.make_instance("tin_mouse", "estate", r)
	check(BL.style_matches("kenji", mouse) == 0, "Kenji has no taste for the tin mouse")
	check(not (BL.valuation("kenji", mouse, 60).notes as Array).has("style"), "no style note without a match")
	# bonus stays modest: at most +12% on price
	var saved = ItemDB._styles.get("customers", {}).get("mabel", [])
	ItemDB._styles.customers.mabel = []
	var without: Dictionary = BL.valuation("mabel", inst, 60)
	ItemDB._styles.customers.mabel = saved
	var ratio := float(with_style.max) / float(maxi(1, without.max))
	check(ratio > 1.0 and ratio <= 1.13, "style bonus is modest (x%.3f)" % ratio)
	check(float(with_style.interest) > float(without.interest), "style match raises interest")
	print("bug33 done, failures: ", failures)
