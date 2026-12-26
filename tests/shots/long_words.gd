extends "res://tests/settings_everywhere_test.gd"
## Long words in small places: a tall pop-up after a fold, the longest names on the customer's card, and what
## Marisol says about a family piece.

func run() -> void:
	GameState.autosave_enabled = false
	var was := tree.root.size
	await _fresh()
	await goto("hub", {"skip_flow": true})
	scene()._on_pin("thrift")
	await wait(0.7)
	tree.root.size = Vector2i(1280, 1153) if was.y < 1000 else Vector2i(1280, 720)
	await wait(0.4)
	tree.root.size = was
	await wait(0.4)
	await shot("trip_card_after_a_fold")
	Router.handle_back()
	await goto("workshop")
	scene().open_shop()
	await wait(0.7)
	tree.root.size = Vector2i(1600, 720) if was.x < 1600 else Vector2i(1280, 720)
	await wait(0.4)
	tree.root.size = was
	await wait(0.4)
	await shot("tools_shop_after_a_fold")
	Router.handle_back()
	await wait(0.4)
	scene().open_shop()
	await wait(0.7)
	var buy: BrassButton = null
	for x in _shop_buttons():
		if x.text.begins_with("$") and not x.disabled:
			buy = x
	buy.pressed.emit()
	await wait(0.4)
	await shot("tools_shop_after_buying")
	Router.handle_back()
	await goto("booth")
	await settle()
	var b = scene()
	var cids: Array = BL.defs().keys()
	cids.sort_custom(func(x, y): return _name_w(x) > _name_w(y))
	print("longest: ", cids.slice(0, 5).map(func(c): return "%s %d" % [BL.cdef(c).get("full_name", ""), _name_w(c)]))
	var cards := []
	for i in 6:
		BL.cstate(cids[i / 2])["regular"] = i % 2 == 1
		BL.cstate(cids[i / 2])["visits"] = 9
		var c: Control = b._make_cust_card(cids[i / 2])
		c.position = Vector2(360 + (i % 2) * 280, 100 + (i / 2) * 200)
		b.fx_layer.add_child(c)
		await wait(0.05)
		cards.append(c)
	await wait(0.2)
	await shot("customer_cards")
	await _fresh()
	GameState.force_open("estate")
	await goto("venue_estate", {"no_travel": true})
	await settle(func(): return scene()._browsing)
	var s = scene()
	s.snatch_enabled = false
	s._put_in_basket(s._free_entries()[0])
	s.checkout()
	await wait(0.6)
	for t in ["Find some treasures? Let's see what you've got.",
			"The Ventriloquist's Owl is the one the family keeps asking me about. Paolo loved it. That one stays at its tag.",
			"Tell you what. Leave the Pressed-Flower Dictionary for the family to think on, and I'll do the other 6 for $1,480."]:
		s.haggle._say(t)
		await wait(1.6)
		await shot("marisol")
	await _fresh()
	GameState.force_open("auction")
	await goto("venue_auction", {"no_travel": true})
	await settle(func(): return scene().current_view != null)
	scene()._bid_current([])
	await wait(1.4)
	scene().current_view.set_process(false)   # nobody bids over him
	scene().current_view._gus_say("$1,250 from Dolores! $1,250 bid, $1,300-$1,300-$1,300, do I hear $1,300?", "smile")
	await wait(1.6)
	await shot("gus")
	print("long words: done")

func _name_w(cid) -> float:
	return Palette.font_title_bold.get_string_size(str(BL.cdef(cid).get("full_name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x

func _shop_buttons() -> Array:
	return tree.get_nodes_in_group("patina_modal")[0].find_children("*", "BrassButton", true, false)
