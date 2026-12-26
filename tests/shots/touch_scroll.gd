extends "res://tools/shot_script_base.gd"
## A finger that lands anywhere on a long list scrolls it, a tap still picks, and the scroll bar is wide
## enough to hold (ui/touch_scroll.gd). Drives real touches over the thrift look-up, the auction's Load the
## truck and FOUND tray, and the favour cards.

const AData := preload("res://scenes/venues/auction/auction_data.gd")

func touch(pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.pressed = down
	e.position = pos
	Input.parse_input_event(e)
	await step()

## One tick with nothing drawn: a slow machine draws so few frames that a coasting list would have stopped
## before the next touch.
func step(n := 1) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n:
		await tree.physics_frame
		await tree.process_frame
	RenderingServer.render_loop_enabled = true

## A finger's drag; `hold` keeps it still at the end, so the list doesn't coast on.
func swipe(from: Vector2, by: Vector2, hold := true) -> void:
	await touch(from, true)
	for i in 10:
		var e := InputEventScreenDrag.new()
		e.index = 0
		e.position = from + by * (i + 1) / 10.0
		e.relative = by / 10.0
		Input.parse_input_event(e)
		await step()
	if hold:
		await wait(0.2)
	await touch(from + by, false)
	await step(3)

func finger_tap(pos: Vector2) -> void:
	await touch(pos, true)
	await step(2)
	await touch(pos, false)
	await step(3)

func list_in(n: Node) -> ScrollContainer:
	return n.find_children("*", "ScrollContainer", true, false)[0]

## Swipes up from the middle of `box`, then drags the bar back; says whether the list followed.
func try_list(what: String, sc: ScrollContainer, box: Control) -> void:
	var bar := sc.get_v_scroll_bar()
	sc.scroll_vertical = 0
	await wait(0.3)
	check(bar.visible, "%s: long enough to scroll" % what)
	check(bar.size.x >= 24.0, "%s: the bar is wide enough to hold (%d)" % [what, bar.size.x])
	var inside: Rect2 = (sc.get_child(0) as Control).get_global_rect()
	check(inside.end.x <= bar.get_global_rect().position.x + 1.0, "%s: nothing runs under the bar (%d, %d)" % [what, inside.end.x, bar.get_global_rect().position.x])
	await swipe(box.get_global_rect().get_center(), Vector2(0, -70))
	check(sc.scroll_vertical > 20, "%s: a swipe that starts on a box scrolls (%d)" % [what, sc.scroll_vertical])
	sc.scroll_vertical = 0
	await wait(0.2)
	var br := bar.get_global_rect()
	await swipe(Vector2(br.position.x + 4.0, br.position.y + 14.0), Vector2(0, 60))
	check(sc.scroll_vertical > 20, "%s: the bar's edge can be dragged (%d)" % [what, sc.scroll_vertical])

	await shot(what.replace(" ", "_"))
	sc.scroll_vertical = 0
	await wait(0.2)

func run() -> void:
	GameState.load_preset("midgame")
	GameState.money = 9000
	GameState.perks.append("big_truck")
	await goto("title")
	await wait(0.5)
	await _auction()
	await _favour()
	await _lookup()

func _auction() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var u: Dictionary = AData.make_unit(rng, "7", "10x15", "parlour")
	while u.items.size() < 24:
		u.items.append(ItemDB.make_instance("tin_robot", "auction", rng, 0.3))
	var uv = load("res://scenes/venues/auction/uncover_view.gd").new()
	uv.setup(u, 200)
	scene().add_child(uv)
	await wait(0.6)
	var cells: Array = []
	for it in u.items:
		uv.gut[str(it.uid)] = 40
		uv.found.append(it)
		var c: Control = uv._add_cell(it)
		c.modulate.a = 1.0
		cells.append(c)
	await wait(0.3)
	await try_list("found tray", uv._tray_scroll, cells[4])
	check(find_button("Keep it") == null, "found tray: a swipe opens no card")
	await finger_tap(cells[4].get_global_rect().get_center())
	await wait(0.7)
	check(find_button("Keep it") != null, "found tray: a tap opens the card")
	if find_button("Keep it"):
		await press_button("Keep it")
	await wait(0.5)
	uv.open_load()
	await wait(0.5)
	var lp = uv._load_panel
	var n: int = lp.truck.size()
	var card: Control = lp._cards.values()[8]
	await try_list("load the truck", list_in(lp), card)
	check(lp.truck.size() == n, "load the truck: a swipe moves nothing (%d, %d)" % [n, lp.truck.size()])
	await finger_tap(card.get_global_rect().get_center())
	check(absi(lp.truck.size() - n) == 1, "load the truck: a tap moves one piece")
	# a tap that stops a coasting list only stops it
	n = lp.truck.size()
	var sc := list_in(lp)
	await swipe(card.get_global_rect().get_center(), Vector2(0, -60), false)
	var at := sc.scroll_vertical
	await step(3)
	check(sc.scroll_vertical > at, "load the truck: a flick coasts on (%d, %d)" % [at, sc.scroll_vertical])
	await finger_tap(sc.get_global_rect().get_center())
	check(lp.truck.size() == n, "load the truck: stopping a coasting list moves nothing")
	uv.queue_free()
	await frames(3)

func _favour() -> void:
	var rng := RandomNumberGenerator.new()
	var entries: Array = []
	for id in ItemDB.all_ids().slice(0, 20):
		entries.append({"inst": ItemDB.make_instance(str(id), "thrift", rng), "price": 10})
	var m = load("res://scenes/hub/favour_pick.gd").new()
	m.o = {"npc": "ike", "title": "Put by for you", "line": "Have a look.", "entries": entries, "max": 3}
	PModal.root_add(m)
	await wait(0.7)
	await try_list("favour cards", list_in(m), m.cards[1])
	check(m.picked.is_empty(), "favour cards: a swipe picks nothing")
	await finger_tap(m.cards[1].get_global_rect().get_center())
	check(m.picked == [1], "favour cards: a tap picks")
	m.close([])
	await wait(0.5)

func _lookup() -> void:
	GameState.flags["p6_met_ike"] = true
	GameState.flags["p6_thrift"] = true
	await goto("venue_thrift")
	await wait(1.0)
	for i in 12:
		if not VN.active:
			break
		await advance_dialogue(1, 0.4)
	var s = scene()
	for e in (s._free("shelves") + s._free("rack")).slice(0, 12):
		s.add_to_basket(e)
	await wait(0.4)
	s.checkout()
	for i in 60:
		if find_button("Back inside") != null:
			break
		if VN.active:
			await advance_dialogue(1, 0.3)
		await wait(0.2)
	await wait(3.0)
	var sc: ScrollContainer = null
	for c in tree.root.find_children("*", "ScrollContainer", true, false):
		if c.is_visible_in_tree():
			sc = c
	check(sc != null, "look-up is open")
	if sc:
		await try_list("look-up", sc, sc.get_child(0).get_child(1))
