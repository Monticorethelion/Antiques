extends "res://tools/shot_script_base.gd"
## Bug tracker (30 Nov): the requests board must show every open request, not just the first 8.

const BL := preload("res://scenes/booth/booth_logic.gd")

func _fill(n: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var made := 0
	for cid in BL.defs():
		var st := BL.cstate(str(cid))
		st.request = {}
		if made < n:
			st.regular = true
			st.request = BL.make_request(str(cid), rng)
			if not st.request.is_empty():
				made += 1
	return made

func _open() -> Node:
	scene().open_requests()
	await wait(0.8)
	for m in tree.get_nodes_in_group("patina_modal"):
		if m.get("cards") != null:
			return m
	return null

func _shut(m: Node) -> void:
	m.close(null)
	await wait(0.4)

func _check_fits(m: Node, tag: String) -> void:
	var b := find_button("Close", m)
	check(b != null and tree.root.get_viewport().get_visible_rect().encloses(b.get_global_rect()), "%s: Close is on screen" % tag)

func run():
	GameState.load_preset("midgame")
	await goto("booth")
	await wait(0.8)
	for i in 10:
		if not VN.active:
			break
		await advance_dialogue(1, 0.4)
	for want in [0, 8, 9, 99]:
		var n := _fill(want)
		var tag := "%d requests" % n
		check(n == want or want == 99 and n > 9, "%s: wanted %d" % [tag, want])
		var m := await _open()
		check(m != null, "%s: board opened" % tag)
		check(m.cards.size() == n, "%s: %d cards" % [tag, m.cards.size()])
		_check_fits(m, tag)
		await shot("board_%02d" % n)
		var sc: ScrollContainer = m.scroll
		var bar := sc.get_v_scroll_bar()
		check((bar.max_value > bar.page) == (n > 8), "%s: scrolls only when it has to" % tag)
		if n > 8:
			# a finger drag that starts on a card
			var c := sc.get_global_rect().get_center() + Vector2(-60, 0)
			await drag(c + Vector2(0, 100), c - Vector2(0, 150), 20)
			await wait(0.5)
			check(sc.scroll_vertical > 0, "%s: a drag scrolls the board" % tag)
			await shot("board_%02d_dragged" % n)
			sc.scroll_vertical = int(bar.max_value)
			await wait(0.2)
			var last: Rect2 = m.cards[-1].get_global_rect()
			check(sc.get_global_rect().encloses(last), "%s: the last card can be read whole (%s in %s)" % [tag, last, sc.get_global_rect()])
			await shot("board_%02d_end" % n)
		await _shut(m)
	# the test phones
	tree.root.size = Vector2i(1600, 720)
	await wait(0.4)
	var m := await _open()
	_check_fits(m, "wide")
	await shot("board_wide")
	await _shut(m)
	return failures
