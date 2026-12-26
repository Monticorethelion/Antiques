extends "res://tests/lib/visits.gd"
## Looking at the same listing, ticket or tag again notes its price once; a new price is noted.
## Run: tools/test.sh tests/price_notes_test.gd

func run() -> void:
	# Swapline: from Sunday evening's listings into Monday
	day(28, 1100)
	await goto("venue_online", {"skip_intro": true})
	await wait(3.0)
	await until("the feed", func(): return scene().get("app") != null and not VN.active)
	var app = scene().app
	var l: Dictionary = app.listings[0]
	var id := str(l.shown_id)
	var look := func():
		app.open_listing(l)
		app.open_feed()
	await _looks("a listing", id, look, l)
	GameState.day = 29
	GameState.minute = 600
	look.call()
	eq(_n(id), 2, "a listing: still there in the morning, the same price")
	# June's shop
	await goto("hub", {"skip_flow": true})
	day(23, 660)
	await goto("venue_antique", {"no_travel": true})
	var s = scene()
	await until("June's shop", func(): return s.busy == false and not VN.active)
	var e: Dictionary = s.stock.case[0]
	look = func():
		s._on_item(e, null)
		await until("the ticket put down", func(): return not s.busy)
	await _looks("June's ticket", str(e.inst.id), look, e)
	GameState.day = 24
	await look.call()
	eq(_n(str(e.inst.id)), 2, "June's ticket: the same the next day")
	# the estate sale, by hand and at the table
	await goto("hub", {"skip_flow": true})
	day(12)
	await goto("venue_estate", {"no_travel": true})
	s = scene()
	await until("the doors", func(): return s._browsing)
	s.snatch_enabled = false
	e = s._free_entries()[0]
	look = func():
		s._on_item_tapped(e)
		await until("the tag put down", func(): return tree.get_nodes_in_group("patina_modal").is_empty())
	await _looks("Marisol's tag", str(e.inst.id), look, e)
	s._put_in_basket(e)
	s.checkout()
	await frames(3)
	eq(_n(str(e.inst.id)), 2, "Marisol's tag: known at the table")
	Engine.time_scale = 1.0
	print("price_notes_test done, failures=", failures)

func _n(id: String) -> int:
	return (GameState.notebook.get(id, {}).get("seen_prices", []) as Array).size()

func _looks(what: String, id: String, look: Callable, tag: Dictionary) -> void:
	GameState.notebook.erase(id)
	for i in 3:
		await look.call()
	eq(_n(id), 1, what + " looked at three times")
	# the game closed and opened again
	GameState.notebook = JSON.parse_string(JSON.stringify(GameState.notebook))
	await look.call()
	eq(_n(id), 1, what + " after a break")
	tag.price = int(tag.price) + 7
	for i in 2:
		await look.call()
	eq(_n(id), 2, what + " with a new price")
	eq(int(GameState.notebook[id].seen_prices[-1]), int(tag.price), what + ": the new one's noted")
