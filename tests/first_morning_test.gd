extends "res://tools/test_base.gd"
## The first morning's guidance on the town map: Second Chances pulses and what can wait is in the shade until
## the first trip out. Everything still opens, the words stay readable, and no later or older save shows it.
## Run: tools/test.sh tests/first_morning_test.gd

const HV := preload("res://scenes/hub/hub_venues.gd")
const SLOT := 7

## Day 1 as the opening leaves it: the cast met, Rosalind's sugar bowl and her odds and ends in the stockroom.
func _after_the_opening() -> void:
	GameState.new_game()
	for f in ["beat_ch1_intro", "intro_done", "met_dot", "met_benny", "met_vivian"]:
		GameState.set_flag(f)
	GameState.story_give("larkspur_sugar_bowl", "estate", 0, "rosalind_hatbox")
	GameState.give_starter_stock()

func _hub() -> void:
	VN.close()   # a place's own first-visit scene
	await goto("hub", {"skip_flow": true})
	await frames(3)

func _guided(on: bool, what: String) -> void:
	var h = scene()
	h._refresh_all()
	eq(HV.first_morning(), on, what)
	for k in h.pins:
		eq(h.pins[k].guide, on and k == "thrift", "%s: pulse at %s" % [what, k])
		eq(h.pins[k].quiet, on and k in ["estate", "antique", "auction"], "%s: %s in the shade" % [what, k])
		eq(h.pins[k]._tag.modulate, HV.QUIET if h.pins[k].quiet else Color.WHITE, "%s: %s's tag" % [what, k])
	for c in [h.phone, h.standing_chip, h.around_chip]:
		eq(c.modulate, HV.QUIET if on else Color.WHITE, "%s: phone and slips" % what)

func _middle(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)

## A real tap: it goes through the viewport, so anything lying over the control would take it. (The base's
## tap() needs a window; this one works headless too.)
func _touch(c: Control) -> void:
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = _middle(c)
		ev.global_position = ev.position
		tree.root.push_input(ev, true)
		await tree.process_frame

func _modal() -> Node:
	var ms := tree.get_nodes_in_group("patina_modal")
	return null if ms.is_empty() else ms[-1]

func _opens_a_card(c: Control, what: String) -> Node:
	await _touch(c)
	await wait(0.5)
	var m := _modal()
	check(m != null, "%s opens" % what)
	return m

func _goes_to(c: Control, key: String) -> void:
	await _touch(c)
	for i in 100:
		if Router.current_key == key:
			break
		await wait(0.1)
	eq(Router.current_key, key, "%s opens" % key)
	await wait(0.8)

func _close(m: Node) -> void:
	if m:
		m.close(false)
		await m.tree_exited
		await frames(3)

func _everything_opens() -> void:
	var h = scene()
	for k in ["estate", "thrift", "antique", "auction"]:
		var m = await _opens_a_card(h.pins[k]._tag, k)
		check(m != null and m.get("key") == k, "%s: its own trip card" % k)
		await _close(m)
	var sw = await _opens_a_card(h.phone, "Swapline")
	check(sw != null and sw.get("key") == "online", "Swapline: its own trip card")
	await _close(sw)
	await _close(await _opens_a_card(h.standing_chip, "Mall Standing"))
	await _close(await _opens_a_card(h.around_chip, "who's around"))
	for k in ["booth", "workshop", "notebook", "office"]:
		await _goes_to(scene().dock[k], k)
		await _hub()
	await _goes_to(scene().pins["mall"]._tag, "booth")

func _lum(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b

func _readable() -> void:
	var slip := Palette.PAPER_LIGHT
	var pencil: Color = load("res://scenes/notebook/people_art.gd").PENCIL
	for w in [["a closed tag", Palette.INK, Palette.PAPER_DARK], ["an open tag", Palette.INK, Palette.PAPER],
			["a tag's third line", Palette.PLUM.darkened(0.1), Palette.PAPER], ["a slip's heading", Palette.INK_SOFT, slip],
			["tonight's line", Color("#34527a"), slip], ["a friend who's away", slip.lerp(pencil, 0.85), slip],
			["the phone's header", Color.WHITE, Color("#1f5f63")]]:
		var a := _lum(w[1] * HV.QUIET) + 0.05
		var b := _lum(w[2] * HV.QUIET) + 0.05
		check(maxf(a, b) / minf(a, b) >= 4.5, "%s in the shade: %.2f to 1" % [w[0], maxf(a, b) / minf(a, b)])
	# the phone's name stands on the desk, which stays lit: its lightest plank
	check((_lum(Palette.PAPER * HV.QUIET) + 0.05) / (_lum(Color("#6a4630")) + 0.05) >= 4.5, "SWAPLINE on the desk")

func _reload(change := Callable()) -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState._to_dict()))
	if change.is_valid():
		change.call(d)
	var f := FileAccess.open(GameState.SAVE_PATH % SLOT, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	check(GameState.load_game(SLOT), "the save loads")

func run() -> void:
	_readable()
	_after_the_opening()
	await _hub()
	_guided(true, "first morning")
	await _everything_opens()

	await _hub()
	_reload()
	_guided(true, "first morning, loaded")
	GameState.begin_trip("online")
	_guided(true, "after a look at Swapline")
	GameState.story_give("tin_mouse", "online", 5)
	_guided(false, "after buying on Swapline")

	for v in ["thrift", "antique"]:
		_after_the_opening()
		_guided(true, "a new game")
		GameState.begin_trip(v)
		_guided(false, "after a trip to %s" % v)
		_reload()
		_guided(false, "after a trip to %s, loaded" % v)

	_after_the_opening()
	GameState.minute = GameState.DAY_END
	_guided(false, "the first night")
	GameState.end_day()
	_guided(false, "day 2, no trip yet")

	# saves from before the game kept a list of trips
	GameState.load_preset("midgame")
	_reload(func(d): d.stats.erase("trip_keys"); d.stats.erase("trips"); d.erase("acquired_log"))
	_guided(false, "an old save, later on")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % SLOT))
