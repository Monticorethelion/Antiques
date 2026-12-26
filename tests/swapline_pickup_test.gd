extends "res://tests/lib/visits.gd"
## At a Swapline seller's place.
## Run: tools/test.sh tests/swapline_pickup_test.gd

const Pickup := preload("res://scenes/venues/online/swap_pickup.gd")

func run() -> void:
	day(12, 600, 3)
	GameState.flags["p6_swap"] = {"intro": true}
	await goto("venue_online")
	var s = scene()
	await until("Swapline", func(): return not s._busy)
	await _ask_once()
	await _on_the_bench()
	await _tap_finishes_line()
	await _larger_text()
	await _quiet()
	Engine.time_scale = 1.0

## Out at an honest seller's place, with a price agreed.
func _at(kind := "porch", condition := 90) -> Control:
	var l: Dictionary = scene().listings.filter(func(x): return str(x.persona) == "savvy")[0]
	l.place_kind = kind
	l.inst.condition = condition
	var p = Pickup.new()
	p.setup(l, {"agreed": 200, "deposit": 0, "status": "agreed", "msgs": []})
	scene().add_child(p)
	return p

func _talk(p, what: String, ready: Callable) -> void:
	for i in 600:
		if ready.call():
			return
		if p._waiting:
			p._advance.emit()
		await wait(0.05)
	check(false, "waited too long for " + what)

## A crack is worth money off once, however often you look the piece over.
func _ask_once() -> void:
	var p = _at("porch", 40)
	await _look(p)
	p._ins.check(p._ins.spots[0])
	await _talk(p, "the first ring", func(): return find_button("Ask for less", p) != null)
	find_button("Ask for less", p).pressed.emit()
	await wait(0.3)
	var price: int = p.price
	check(price < 200, "money off for the crack: $%d" % price)
	find_button("Pay", p._ins).pressed.emit()   # with $3 on you
	await _look(p)
	p._ins.check(p._ins.spots[0])
	await _talk(p, "the first ring again", func(): return find_button("Pay", p._ins) != null)
	eq(find_button("Ask for less", p), null, "the same crack again: nothing more to ask for")
	eq(p.price, price, "...and the price stands")
	p.queue_free()

func _look(p) -> void:
	await _talk(p, "the choices", func(): return p._ins == null and p._choices.get_child_count() == 3)
	await wait(0.3)
	p._chosen.emit(0)
	await _talk(p, "the mat", func(): return p._ins != null)
	await wait(0.5)

## On a wide phone and an open foldable too, the piece stands on the bench (or in the open boot), all of it on screen,
## and the seller and the talk box are down at the bottom edge.
func _on_the_bench() -> void:
	var was := tree.root.size
	for vs in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1280, 1153)]:
		tree.root.size = vs
		await frames(3)
		for kind in ["porch", "lot", "lobby"]:
			var p = _at(kind)
			await frames(3)
			_stands(p, kind, Vector2(vs), "%s at %s" % [kind, vs])
			p.queue_free()
	# unfolded while you're there
	tree.root.size = Vector2i(1280, 720)
	await frames(3)
	var q = _at()
	await frames(3)
	tree.root.size = Vector2i(1280, 1153)
	await frames(3)
	_stands(q, "porch", Vector2(1280, 1153), "porch, unfolded there")
	q.queue_free()
	tree.root.size = was
	await frames(3)

func _stands(p, kind: String, vs: Vector2, what: String) -> void:
	var bench := ScreenFit.on_art(Pickup.STAND[kind], vs)
	var foot: Vector2 = p._item.base_point()
	var box: Rect2 = p._item.visible_rect()
	check(absf(foot.y - bench.y) < 4.0, "%s: the piece's foot is at %d, the bench at %d" % [what, foot.y, bench.y])
	check(absf(foot.x - bench.x) < 170.0, "%s: ...over the bench (%d, %d)" % [what, foot.x, bench.x])
	check(p._item.position.x + box.end.x <= vs.x, "%s: ...and not off the side" % what)
	check(p._bust.get_global_rect().end.y >= vs.y, "%s: the seller stands on the ground, not above it" % what)
	check(p._box.get_global_rect().end.y >= vs.y - 20.0, "%s: the talk box is at the bottom" % what)

## A tap while a line is appearing shows all of it, and doesn't skip it.
func _tap_finishes_line() -> void:
	Engine.time_scale = 1.0
	var speed := PatinaSettings.text_speed
	PatinaSettings.text_speed = 0.3
	var p = _at()
	for i in 300:
		if p._waiting and p._text.visible_ratio > 0.0:
			break
		await frames(1)
	check(p._text.visible_ratio < 0.5, "the line's still appearing")
	p._tap()
	await frames(5)
	check(p._text.visible_ratio >= 1.0, "a tap shows the whole line (%.2f of it)" % p._text.visible_ratio)
	check(p._waiting, "...and it waits for the next one")
	PatinaSettings.text_speed = speed
	Engine.time_scale = 5.0
	p.queue_free()

## Larger story text, switched on from the gear, is there at once.
func _larger_text() -> void:
	var p = _at()
	await frames(3)
	var was := PatinaSettings.large_text
	PatinaSettings.large_text = not was
	Palette.settings_changed.emit()
	eq(p._text.get_theme_font_size("normal_font_size"), PatinaSettings.story_size(26), "the text on show changes size")
	PatinaSettings.large_text = was
	Palette.settings_changed.emit()
	p.queue_free()

## No friend's "Chat with" over the seller's name while you're dealing.
func _quiet() -> void:
	var p = _at()
	await frames(2)
	check(GameState.friend_chat()._hands_full(), "your hands are full at a pickup")
	p.queue_free()
	await frames(2)
	check(not GameState.friend_chat()._hands_full(), "...and free again after it")
