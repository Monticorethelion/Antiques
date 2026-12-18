extends "res://tools/shot_script_base.gd"
## Rework step 18: Vivian takes a stall. At 1280 and 1560 wide (RW18_W=1280 / 1560 runs one):
## - the hub's morning: the title card "Booth Nineteen", the scene (her mother's glass: the vivian_c3_nest
##   branch), the choice, the lease signed, then the Mall Standing card with her stall on the floor and the
##   "Thorne at the Nest" row
## - the booth on a Tuesday: Vivian's cameo waiting, her chat slip (booth small talk)
## - the People page: where to find her (booth nineteen), her About lines
## - the keep branch's opening (the glass stays in her window): round 2, she remembers your answer
## - round 2: before the stall, her People page's pencil signpost (what it still waits on); the Landmark
##   floor with booth nineteen still for lease (held for her)

const FR := preload("res://autoload/friendship.gd")
const MS := preload("res://autoload/mall_standing.gd")
const MT := preload("res://scenes/hub/market_trends.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const VB := preload("res://scenes/hub/vivian_booth.gd")
const StandingCard := preload("res://scenes/hub/standing_card.gd")

var W := 1280
var _line := ""

func _on_line(_who: String, text: String) -> void:
	_line = text

func _day_on(d: int, wd: int) -> int:
	for k in 14:
		if GameState.weekday_index(d + k) == wd and MS.event_on(d + k) == "":
			return d + k
	return d

func _setup(nest := true) -> void:
	tree.root.size = Vector2i(W, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.day = _day_on(62, 0)
	GameState.minute = GameState.DAY_START + 30
	GameState.money = 4000
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.pending_events = []
	GameState.set_flag("dot_offer_seen", true)
	for bt in SD.beats():
		GameState.set_flag("beat_" + str(bt.id), true)
	GameState.market = {"seed": 20261217}
	MT.mark_card_seen()
	MT.mark_rumour_seen()
	# a Destination since last week (its scene seen), Vivian a close friend after her story
	MS.data()["tier"] = 2
	MS.data().tier_day["1"] = 30
	MS.data().tier_day["2"] = GameState.day - 6
	MS.mark_scene(1)
	MS.mark_scene(2)
	MS.snapshot()
	GameState.flags["vivian_first"] = "polite"
	GameState.relationships["vivian"] = 2
	var e := FR.entry("vivian")
	e["warm"] = maxi(0, int(FR.TIER_PTS[3]) - FR.points("vivian") + 10)
	for k in ["ch_vivian_1", "ch_vivian_2", "ch_vivian_3"]:
		GameState.flags[k] = GameState.day - 12
	GameState.flags.erase("vivian_c3_nest")
	GameState.flags.erase("vivian_c3_keep")
	GameState.flags["vivian_c3_nest" if nest else "vivian_c3_keep"] = 1
	GameState.flags.erase("vivian_booth")
	MS.data().extra.erase("vivian_booth")
	FR.reset_best()
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false
		fc._queue.clear()
	Toast.clear_all(true)
	if not VN.line_shown.is_connected(_on_line):
		VN.line_shown.connect(_on_line)

func _choice_open() -> bool:
	return VN._choice != null and VN._choice.visible and not VN._choice._cards.is_empty() and not VN._choice._busy

func _pump(until: Callable, max_t := 30.0) -> bool:
	var t := 0.0
	while t < max_t:
		if until.call():
			return true
		if VN.active and not _choice_open():
			await tap(Vector2(W * 0.5, 640))
		await wait(0.25)
		t += 0.3
	printerr("pump timed out")
	return false

func _at_line(sub: String, max_t := 40.0) -> bool:
	var ok := await _pump(func(): return _line.find(sub) >= 0, max_t)
	for i in 40:
		if not VN._box.typing:
			break
		await wait(0.1)
	await wait(0.3)
	check(ok, "line: %s" % sub)
	return ok

func _card() -> Node:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == StandingCard:
			return n
	return null

func _hub_scene() -> void:
	check(VB.due(), "the stall is due this morning")
	await goto("hub")
	await wait(1.1)
	await shot("rw18_%d_vb_title" % W)
	await _at_line("measuring it with her umbrella")
	await shot("rw18_%d_vb_dot" % W)
	await _at_line("one by the window")
	await shot("rw18_%d_vb_window" % W)
	await _at_line("Four glass shelves")
	await shot("rw18_%d_vb_nest" % W)
	await _pump(func(): return _choice_open(), 40.0)
	await wait(0.6)
	await shot("rw18_%d_vb_choice" % W)
	VN._choice._on_pick(1)
	await _at_line("Thorne at the Nest. In a typeface")
	await shot("rw18_%d_vb_sign" % W)
	await _at_line("Do try not to borrow sugar")
	await shot("rw18_%d_vb_neighbours" % W)
	await _pump(func(): return _card() != null, 30.0)
	await wait(1.2)
	check(VB.taken(), "flags.vivian_booth set")
	await shot("rw18_%d_vb_card" % W)
	var c = _card()
	if c:
		c.close("ok")
	await wait(0.8)

func _booth_chat() -> void:
	GameState.day = _day_on(GameState.day + 1, 1)
	GameState.minute = 600
	var e := FR.entry("vivian")
	e["chat_day"] = -1
	e["last"] = "hint"
	e.erase("tierup")
	Toast.clear_all(true)
	var fc = GameState.friend_chat()
	fc.enabled = true
	await goto("booth")
	await wait(1.0)
	var ok := false
	for i in 40:
		if VN.active:
			await tap(Vector2(W * 0.5, 640))
		for lbl in ["Good to know", "Got it"]:
			if find_button(lbl):
				await press_button(lbl)
		if fc._prompts.has("vivian") and fc._prompts["vivian"].visible:
			ok = true
			break
		await wait(0.25)
	check(ok, "Vivian's cameo waits at the booth on a Tuesday")
	await wait(0.4)
	await shot("rw18_%d_booth_cameo" % W)
	if ok:
		await tap(fc._prompts["vivian"].get_global_rect().get_center())
		await wait(0.8)
		await shot("rw18_%d_booth_chat" % W)
		if not fc.shown.is_empty():
			print("%d chat vivian: %s" % [W, fc.shown[-1].text])
	fc.enabled = false
	await wait(1.0)

func _people() -> void:
	await goto("notebook", {"tab": "people", "person": "vivian"})
	await wait(1.0)
	var nb = scene()
	await shot("rw18_%d_people_vivian" % W)
	nb.scroll_right(1300)
	await wait(0.5)
	await shot("rw18_%d_people_vivian_where" % W)
	nb.scroll_right(99999)
	await wait(0.5)
	await shot("rw18_%d_people_vivian_about" % W)

func _keep_branch() -> void:
	await _setup(false)
	VN.play(VB.SCRIPT, "start")
	await _at_line("You told me to keep it")
	await shot("rw18_%d_vb_keep_told" % W)
	await _at_line("a window is a window")
	await shot("rw18_%d_vb_keep" % W)
	await _at_line("Agnes's brushes")
	await shot("rw18_%d_vb_keep_brushes" % W)
	VN.close()
	await wait(0.6)

## Round 2: the signpost on her People page (chapter 3 told, "keep", a Friend: it waits on a close friendship),
## and a Landmark floor with nineteen still for lease.
func _signpost() -> void:
	await _setup(false)
	var e := FR.entry("vivian")
	e["warm"] = 0
	e["warm"] = maxi(0, int(FR.TIER_PTS[2]) - FR.points("vivian") + 5)
	FR.reset_best()
	check(VB.hint().find("close friend") >= 0, "the signpost: %s" % VB.hint())
	await goto("notebook", {"tab": "people", "person": "vivian"})
	await wait(1.0)
	var nb = scene()
	nb.scroll_right(2400)
	await wait(0.5)
	await shot("rw18_%d_people_vivian_signpost" % W)
	nb.scroll_right(99999)
	await wait(0.5)
	await shot("rw18_%d_people_vivian_signpost_more" % W)
	MS.data()["tier"] = 3
	MS.data().tier_day["3"] = GameState.day - 1
	MS.mark_scene(3)
	StandingCard.present(0)
	await _pump(func(): return _card() != null, 10.0)
	await wait(1.0)
	await shot("rw18_%d_landmark_nineteen_for_lease" % W)
	var c = _card()
	if c:
		c.close("ok")
	await wait(0.6)

func run() -> void:
	var widths := [1280, 1560]
	if OS.get_environment("RW18_W") != "":
		widths = [int(OS.get_environment("RW18_W"))]
	for w in widths:
		W = w
		await _setup(true)
		await _hub_scene()
		await _booth_chat()
		await _people()
		await _keep_branch()
		await _signpost()
