extends "res://tests/lib/visits.gd"
## The Reyes sale: Abuela's creamer left with the family at Marisol's table counts as left with them. The gift-shop
## copy has the same name and is a family piece too, but leaving that one doesn't.
## Run: tools/test.sh tests/reyes_creamer_left_test.gd

func run() -> void:
	var enc = await _sale()
	enc.real_e.examined = true
	enc.show_marisol(enc.real_e)
	await until("the fair price", func(): return str(enc.real_e.state) == "basket" and not VN.active, "fair price")
	await _leave_family_piece(enc)
	eq(enc.outcome, "kept", "the real one's left: the story knows")
	check(GameState.flag("creamer_left_with_family") != null, "...and so does Marisol")
	enc = await _sale()
	enc._into_basket(enc.fake_e)
	await _leave_family_piece(enc)
	eq(enc.outcome, "nothing", "only the copy's left: Abuela's creamer wasn't found")
	check(GameState.flag("creamer_left_with_family") == null, "...and nobody thinks it was")
	Engine.time_scale = 1.0

func _sale():
	day(33)
	var enc = await set_piece("res://scenes/hub/enc_reyes.gd", "ch2_marisol_sale")
	await until("the house", func(): return enc.browsing)
	return enc

func _leave_family_piece(enc) -> void:
	for e in enc.all.filter(func(x): return str(x.kind) == "other" and str(x.state) == "free").slice(0, 3):
		enc._into_basket(e)
	var had := GameState.inventory.size()
	enc.checkout()
	enc._haggle._maybe_offer_leave()
	enc._haggle.take_leave_deal()
	await until("the drive home", func(): return enc.outcome != "" and not VN.active)
	eq(GameState.inventory.size(), had + 3, "the other three are yours")
