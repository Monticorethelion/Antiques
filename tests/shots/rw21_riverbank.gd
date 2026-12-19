extends "res://tools/shot_script_base.gd"
## Rework step 21: the riverbank dig, masterworks and Agnes Thorne's charger. At 1280 and 1560 wide (RW21_W=1280 /
## 1560 runs one; the shots need SHOT_WALL=1200 for both):
## - the hub's morning: the title card, Dot with Hazel's card; the pin at the falls (its tag clear of the others);
##   the trip card (low water) and a high-water day's
## - the venue: the first visit's scene, the bank's card (four stretches, the river, the clock, the foot); a
##   sitting (the grid, its signs, the tools, a few squares dug, the line under the grid); climbing out
## - the trail: the steps under the third window (the window's columns marked), the last piece's scene; Vivian's
##   morning with the diary; the payoff morning's choice
## - the workshop: a masterwork selected (the Restore button, its line), the stage card
## - closed: high water, a line on the bridge
## r2: the deduction game (a probe's tags, the scatter's chevrons after a few squares), a rising day's creeping
## water over the bottom row, the lit third window from the trail's third stage, the payoff's stand with its pencil
## card, the workshop's stage toast (never over the stage card)

const RB := preload("res://autoload/riverbank.gd")
const HS := preload("res://autoload/society.gd")
const HW := preload("res://autoload/hartwells.gd")
const MS := preload("res://autoload/mall_standing.gd")
const MT := preload("res://scenes/hub/market_trends.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const CH := preload("res://autoload/chapters.gd")
const MasterworkCard := preload("res://scenes/workshop/ws_masterwork.gd")

var W := 1280
var _line := ""

func _on_line(_who: String, text: String) -> void:
	_line = text

func _setup(open := true, d := 62, hh := 9) -> void:
	tree.root.size = Vector2i(W, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.day = d
	GameState.minute = hh * 60
	GameState.money = 16000
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.pending_events = []
	GameState.set_flag("dot_offer_seen", true)
	GameState.set_flag("ws_intro_done")
	for bt in SD.beats():
		GameState.set_flag("beat_" + str(bt.id), true)
	GameState.flags["vivian_ally"] = true
	GameState.market = {"seed": 20261219}
	MT.mark_card_seen()
	MT.mark_rumour_seen()
	MS.data()["tier"] = 1
	MS.data().tier_day["1"] = 30
	MS.mark_scene(1)
	MS.snapshot()
	GameState.society = {}
	HS.open_now()
	HS.data()["intro"] = 50
	GameState.hartwells = {}
	HW.open_now()
	HW.data()["intro"] = 59
	GameState.riverbank = {}
	GameState.stats["run_id"] = "rw21_shots"
	if open:
		RB.open_now()
		RB.data()["open"] = 61
		RB.data()["toured"] = true
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false
		fc._queue.clear()
	Toast.clear_all(true)
	if not VN.line_shown.is_connected(_on_line):
		VN.line_shown.connect(_on_line)

func _set_day(d: int) -> void:
	GameState.day = d
	MT.mark_card_seen()
	MT.mark_rumour_seen()

## A quiet low-water day from `from` (or high / rising).
func _day(from: int, kind := "low") -> int:
	var save: String = str(GameState.stats.get("run_id", ""))
	GameState.stats["run_id"] = "rw21_shots"
	for k in 80:
		var d := from + k
		if RB.river(d) == kind and CH.story_day(d) == "" and not HW.sale_on(d):
			GameState.stats["run_id"] = save
			return d
	GameState.stats["run_id"] = save
	return from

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

func _modal(script: Script) -> Node:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == script:
			return n
	return null

func _drain() -> void:
	for i in 160:
		if not VN.active and not (scene() != null and "busy" in scene() and scene().busy):
			break
		if _choice_open():
			VN._choice._on_pick(0)
		elif VN.active:
			await tap(Vector2(W * 0.5, 640))
		await wait(0.25)
	await wait(0.4)

func _no_overlap(rects: Dictionary, what: String) -> void:
	var ks := rects.keys()
	for i in ks.size():
		for j in range(i + 1, ks.size()):
			var a: Rect2 = rects[ks[i]]
			var b: Rect2 = rects[ks[j]]
			check(not a.intersects(b), "%d %s: %s and %s don't overlap (%s / %s)" % [W, what, ks[i], ks[j], str(a), str(b)])

## A control's global rect is inside the screen.
func _on_screen(c: Control, what: String) -> void:
	var r := Rect2(c.global_position, c.size)
	check(r.position.x >= 0 and r.position.y >= 0 and r.end.x <= W + 1 and r.end.y <= 721, "%d %s on screen (%s)" % [W, what, str(r)])

# ---------------------------------------------------------------------------------------------
func _intro() -> void:
	await _setup(false, 62, 8)
	var d := 60
	while CH.story_day(d) != "" or HW.sale_on(d):
		d += 1
	GameState.day = d
	check(RB.intro_due(), "Hazel's card is due (day %d)" % d)
	await goto("hub")
	await wait(1.1)
	await shot("rw21_%d_intro_title" % W)
	await _at_line("Hazel Kowalczyk left this")
	await shot("rw21_%d_intro_dot" % W)
	await _at_line("cellophane sleeve")
	await shot("rw21_%d_intro_card" % W)
	await _pump(func(): return RB.unlocked() and not VN.active, 40.0)
	await wait(1.5)
	check(RB.unlocked(), "the riverbank is open after the intro")
	await shot("rw21_%d_hub_pin" % W)
	var hub = scene()
	check(hub.pins.has("riverbank"), "the hub has the riverbank's pin")
	if hub.pins.has("riverbank"):
		_tag_check(hub, "intro day")
		await tap(hub.pins["riverbank"].global_position)
		await wait(1.0)
		await shot("rw21_%d_trip_card" % W)
		var tc = _modal(load("res://scenes/hub/trip_card.gd"))
		if tc:
			tc.close(false)
		await wait(0.6)

## r2: the map's tags clear of each other and of every pin's head (the Estate Sale's tag with a long teaser too).
func _tag_check(hub, what: String) -> void:
	var rects := {}
	for k in hub.pins:
		var p = hub.pins[k]
		if p._tag:
			rects[k] = Rect2(p._tag.global_position, p._tag.size)
	_no_overlap(rects, "map tags (%s)" % what)
	for k in rects:
		for k2 in hub.pins:
			if k2 == k:
				continue
			var head := Rect2(hub.pins[k2].global_position + Vector2(-17, -60), Vector2(34, 60))
			if k2 == "riverbank" or k == "riverbank" or k == "estate":
				check(not (rects[k] as Rect2).intersects(head), "%d %s: %s's tag clear of %s's pin (%s / %s)" % [W, what, k, k2, str(rects[k]), str(head)])

func _hub_day(kind := "high") -> void:
	await _setup(true, 62, 9)
	_set_day(_day(62, kind))
	await goto("hub")
	await wait(1.4)
	await _drain()
	await shot("rw21_%d_hub_%s" % [W, kind])
	var hub = scene()
	_tag_check(hub, "%s day" % kind)
	if hub.pins.has("riverbank"):
		await tap(hub.pins["riverbank"].global_position)
		await wait(1.0)
		await shot("rw21_%d_trip_card_%s" % [W, kind])
		var tc = _modal(load("res://scenes/hub/trip_card.gd"))
		if tc:
			tc.close(false)
		await wait(0.6)

func _venue() -> void:
	await _setup(true, 62, 8)
	_set_day(_day(62))
	RB.data().erase("toured")
	HS.data()["plaque"] = 60
	await goto("venue_riverbank")
	await wait(1.0)
	await _at_line("Below the falls")
	await shot("rw21_%d_first" % W)
	await _drain()
	await shot("rw21_%d_bank" % W)
	var v = scene()
	_on_screen(v._panel, "the bank's card")
	v._begin("tip")
	await wait(0.6)
	await shot("rw21_%d_sitting" % W)
	_on_screen(v._dig, "the sitting's panel")
	# a few squares: the glints with the brush, then a couple with the trowel
	var s := RB.sitting()
	var n := 0
	for i in (s.grid as Array).size():
		if str(s.grid[i].sign) == "glint" and n < 3:
			v.tool = "brush"
			await v._dig_at(i)
			await _drain()
			n += 1
	v.tool = "trowel"
	v._refresh()
	for i in (s.grid as Array).size():
		if not bool(s.grid[i].dug) and n < 6:
			await v._dig_at(i)
			await _drain()
			n += 1
	await wait(0.5)
	await shot("rw21_%d_sitting_dug" % W)
	# r2: the probe on two squares still to dig
	v.tool = "probe"
	v._refresh()
	var pn := 0
	for i in (s.grid as Array).size():
		if not bool(s.grid[i].dug) and pn < 3:
			await v._dig_at(i)
			await _drain()
			pn += 1
	await wait(0.5)
	await shot("rw21_%d_sitting_probe" % W)
	_on_screen(v._dig, "the sitting's panel with the probe")
	for t in v._tools:
		_on_screen(v._tools[t], "the %s toggle" % t)
	_on_screen(v._out_btn, "Climb out")
	v._climb_out()
	await wait(0.5)
	await shot("rw21_%d_bank_after" % W)

func _trail() -> void:
	await _setup(true, 62, 9)
	_set_day(_day(64))
	GameState.flags["hs_agnes"] = 55
	RB.cg()["stage"] = 3
	RB.cg()["window_d"] = GameState.day - 1
	RB.cg()["frags"] = [{"d": 60, "chip": false}]
	await goto("venue_riverbank", {"skip_arrival": true})
	await wait(1.0)
	await shot("rw21_%d_bank_trail" % W)
	var v = scene()
	v._begin("steps")
	await wait(0.6)
	await shot("rw21_%d_steps_window" % W)
	var s := RB.sitting()
	var frags: Array = []
	for i in (s.grid as Array).size():
		if str(s.grid[i].c) == "frag":
			frags.append(i)
	check(frags.size() == RB.FRAGS - 1, "the rest of the pieces under the window, one sitting (%d)" % frags.size())
	v.tool = "brush"
	for k in frags.size() - 1:
		await v._dig_at(frags[k])
		await _drain()
	await wait(0.4)
	await shot("rw21_%d_steps_two" % W)
	if frags.size() > 0:
		v._dig_at.call_deferred(frags[-1])
		await _at_line("The last piece comes up")
		await shot("rw21_%d_pieces_scene" % W)
		await _drain()
	await wait(0.4)
	await shot("rw21_%d_steps_done" % W)
	check(RB.cg_stage() == 4, "all five pieces: the charger in pieces")

func _vivian() -> void:
	await _setup(true, 62, 9)
	_set_day(_day(66))
	GameState.flags["hs_agnes"] = 55
	GameState.flags["sk_stage"] = 4
	RB.cg()["stage"] = 2
	RB.cg()["kiln_d"] = GameState.day - 1
	check(RB.vivian_due(), "Vivian's morning is due")
	await goto("hub")
	await wait(1.0)
	await _at_line("Her diary, 1927")
	await shot("rw21_%d_vivian_diary" % W)
	await _at_line("Third from the door")
	await shot("rw21_%d_vivian_window" % W)
	await _drain()
	await wait(1.0)
	check(RB.cg_stage() == 3, "the third window")

func _workshop() -> void:
	await _setup(true, 62, 10)
	_set_day(_day(66))
	var u := RB._mint_mw("urn", "works_urn", 1)
	await goto("workshop")
	await wait(1.0)
	var ws = scene()
	ws.select(str(u.uid), false)
	await wait(0.6)
	await shot("rw21_%d_workshop_urn" % W)
	ws._masterwork.call_deferred(GameState.get_item(str(u.uid)))
	await _pump(func(): return _modal(MasterworkCard) != null, 10.0)
	await wait(0.8)
	await shot("rw21_%d_stage_card" % W)
	var mc = _modal(MasterworkCard)
	if mc:
		mc.close("wash")
	await wait(1.0)
	await shot("rw21_%d_workshop_on_bench" % W)
	# the rebuild's two ways
	GameState.day += 1
	GameState._check_jobs()
	ws.select(str(u.uid), false)
	await wait(0.5)
	await shot("rw21_%d_workshop_stage_done" % W)
	ws._masterwork.call_deferred(GameState.get_item(str(u.uid)))
	await _pump(func(): return _modal(MasterworkCard) != null, 10.0)
	await wait(0.8)
	await shot("rw21_%d_stage_card_rebuild" % W)
	mc = _modal(MasterworkCard)
	if mc:
		mc.close("")
	await wait(0.6)

func _payoff() -> void:
	await _setup(true, 62, 9)
	_set_day(_day(70))
	RB.cg()["stage"] = 3
	RB.cg()["frags"] = []
	for k in RB.FRAGS:
		RB._got_frag(false)
	var inst := RB.charger_inst()
	for st in RB.STAGES.size():
		RB.mw_of(inst)["stage"] = st
		RB.job_done({"uid": str(inst.uid), "opt": str(RB.STAGES[st].opts[0].k)})
	RB.cg()["mw_d"] = GameState.day - 1
	RB.data()["news"] = []
	check(RB.payoff_due(), "the payoff morning is due")
	await goto("hub")
	await wait(1.0)
	await _at_line("stands on the bench")
	await shot("rw21_%d_payoff_bench" % W)
	await _pump(func(): return _choice_open(), 40.0)
	await wait(0.8)
	await shot("rw21_%d_payoff_choice" % W)
	VN._choice._on_pick(1)
	await _at_line("Card to follow")
	await shot("rw21_%d_payoff_case" % W)
	await _drain()
	check(str(GameState.flags.get("cg_to", "")) == "case", "the case")

## r2: a rising day, late morning: the water creeping up the bottom row, then over it.
func _rising() -> void:
	await _setup(true, 62, 9)
	_set_day(_day(62, "rising"))
	GameState.minute = RB.rise_at() - RB.CREEP_FROM + 12
	await goto("venue_riverbank", {"skip_arrival": true, "no_travel": true})
	await wait(1.0)
	var v = scene()
	await shot("rw21_%d_bank_rising" % W)
	v._begin("race")
	await wait(0.6)
	await shot("rw21_%d_sitting_creep" % W)
	GameState.minute = RB.rise_at() - RB.CREEP_ROW + 2
	v._refresh()
	await wait(0.4)
	await shot("rw21_%d_sitting_row_under" % W)
	v._climb_out()
	await wait(0.4)

func _closed() -> void:
	await _setup(true, 62, 9)
	_set_day(_day(62, "high"))
	await goto("venue_riverbank")
	await wait(1.0)
	await _at_line("From the bridge")
	await shot("rw21_%d_closed_high" % W)
	await _drain()
	await wait(1.0)

func run() -> void:
	var widths := [1280, 1560]
	if OS.get_environment("RW21_W") != "":
		widths = [int(OS.get_environment("RW21_W"))]
	for w in widths:
		W = w
		await _intro()
		await _hub_day("low")
		await _hub_day("high")
		await _venue()
		await _trail()
		await _vivian()
		await _workshop()
		await _payoff()
		await _rising()
		await _closed()
