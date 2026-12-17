extends "res://tools/shot_script_base.gd"
## P7: Opening the booth — customer arrives (portrait + card), VN greeting, browsing gaze, the haggle
## screen (opening offer, counter, tactic, final, deal), an instant impulse buy, an insulted walk-out,
## "not The One", a regular's request being fulfilled, a new regular + request, a collector buying a
## complete set, and the end-of-shift report. Each scenario is its own short shift with a curated booth.

const BL := preload("res://scenes/booth/booth_logic.gd")

var b = null
var _shot_once := {}

func _give(id: String, cond := 88, dirt := 6, ask := 0, paid := -1) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = id.hash()
	var inst: Dictionary = ItemDB.make_instance(id, "estate", r)
	inst.condition = cond
	inst.dirt = dirt
	inst.authentic = true
	inst.paid = paid if paid >= 0 else maxi(2, int(ItemDB.market_value(inst) * 0.45))
	inst.ask_price = ask
	GameState.add_item(inst)
	return inst

## Clear the shelves, put these pieces out (the first one is what the visitor will pick up), then
## dress the rest of the booth from the stockroom so every scene shows a properly stocked stall.
func _stage(insts: Array, pick_for := "") -> void:
	for i in GameState.booth.size():
		GameState.booth[i] = ""
	for it in insts:
		var i := BL.best_free_slot(it)
		if i >= 0:
			GameState.booth[i] = str(it.uid)
	b.forced_picks.clear()
	if pick_for != "" and not insts.is_empty():
		b.forced_picks[pick_for] = str(insts[0].uid)
	b._refresh_all(true)
	var keep := 0
	# set pieces stay in the stockroom: a staged piece plus a dressed one would make a part-set offer
	# that hijacks the scene being shot
	var set_ids := {}
	for sid in ItemDB.sets():
		for pc in ItemDB.get_set(str(sid)).get("pieces", []):
			set_ids[str(pc)] = true
	for it in GameState.inventory:
		if BL.slot_of(str(it.uid)) >= 0 or BL.is_listed(str(it.uid)):
			continue
		if set_ids.has(str(it.id)):
			continue
		var j := BL.best_free_slot(it)
		if j >= 0 and keep < 9:
			it.dirt = mini(int(it.dirt), 12)
			GameState.booth[j] = str(it.uid)
			keep += 1
	b._refresh_all(true)
	await frames(3)

func _hv() -> Node:
	for c in b.get_children():
		if c.get_script() == b.HaggleView:
			return c
	return null

func _report() -> Node:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == b.ShiftReport:
			return n
	return null

func _choice_open() -> bool:
	return VN._choice != null and VN._choice.visible and not VN._choice._cards.is_empty() and not VN._choice._busy

## Tap through VN lines until `until` is true (or time out). Never taps over choices / haggle / report.
func _pump(until: Callable, max_t := 25.0) -> bool:
	var t := 0.0
	while t < max_t:
		if until.call():
			return true
		if VN.active and not _choice_open() and _hv() == null and _report() == null:
			await tap(Vector2(640, 640))
		await wait(0.25)
		t += 0.3
	printerr("pump timed out")
	return false

func _shot_when(name: String, cond: Callable) -> void:
	if not _shot_once.has(name) and cond.call():
		_shot_once[name] = true
		await shot(name)

func _hv_idle() -> bool:
	var h := _hv()
	return h != null and not h.busy

func _hv_done() -> bool:
	var h := _hv()
	return h != null and h._done

func _finish_haggle() -> void:
	await _pump(func(): return _hv_done())
	await wait(0.4)
	var h := _hv()
	if h:
		h._cont.pressed.emit()
	await wait(0.6)

func _close_report(name := "") -> void:
	await _pump(func(): return _report() != null, 40.0)
	await wait(0.9)
	if name != "":
		await shot(name)
	var r := _report()
	if r:
		r.close("booth")
	await wait(0.8)

func _reset_clock() -> void:
	GameState.minute = 600
	GameState.time_changed.emit(GameState.day, GameState.minute)

func run() -> void:
	GameState.load_preset("midgame")
	GameState.perks.erase("people_person")
	await goto("booth")
	await wait(0.6)
	b = scene()
	b.rng.seed = 11

	# ---------------- 1) Theo, impulse buyer, a toy under market -> instant buy ----------------
	var robot := _give("tin_robot", 84, 4, 0)
	robot.ask_price = BL.nice(BL.known_value(robot).value * 0.8)
	var mouse := _give("tin_mouse", 80, 10, 0)
	await _stage([robot, mouse, _give("teddy_bear", 72, 12)], "theo")
	b.start_shift(["theo"])
	await wait(1.0)
	await shot("open_sign")
	await _pump(func(): return b._cust != null and b._cust_card != null and b._cust_card.modulate.a > 0.9)
	await wait(0.2)
	await shot("customer_enters")
	await _pump(func(): return VN.active and VN._box != null and VN._box.visible and not VN._box.typing)
	await wait(0.3)
	await shot("customer_greeting")
	await _pump(func(): return not VN.active)
	await wait(0.9)
	await shot("browsing_gaze")
	await _pump(func(): return _hv_idle())
	await wait(0.5)
	var h = _hv()
	check(h != null, "theo reached the haggle screen")
	if h:
		await shot("haggle_instant" if str(h.neg.state) == "instant" else "haggle_open_theo")
		h._on_accept()
		await _finish_haggle()
	await _close_report()

	# ---------------- 2) Lou, haggler: open, counter, tactic, final, deal -> new regular + request ----
	_reset_clock()
	var st := BL.cstate("lou")
	st.purchases = BL.regular_threshold() - 1
	st.visits = 2
	var pot := _give("enamel_coffee_pot", 86, 6, 0)
	pot.ask_price = BL.nice(BL.known_value(pot).value * 1.25)
	await _stage([pot, _give("cast_iron_skillet", 78, 10), _give("copper_jelly_mould", 90, 3)], "lou")
	b.rng.seed = 23
	b.start_shift(["lou"])
	await _pump(func(): return _hv_idle(), 40.0)
	await wait(0.4)
	h = _hv()
	check(h != null, "lou reached the haggle screen")
	if h:
		await shot("haggle_open")
		if str(h.neg.state) != "instant":
			# drag the counter on the track a bit towards the ask
			h._set_counter(BL.round_offer(lerpf(float(h.neg.offer), float(h.neg.ask), 0.8)))
			await wait(0.2)
			h._on_counter()
			await _pump(func(): return _hv_idle() or _hv_done())
			await wait(0.3)
			await shot("haggle_countered")
			if not h._done:
				var tac := ""
				for t in ["story", "condition", "rival"]:
					if BL.tactic_available(h.neg, t, h.inst) == "":
						tac = t
						break
				if tac != "":
					h._on_tactic(tac)
					await _pump(func(): return _hv_idle() or _hv_done())
					await wait(0.3)
					await shot("haggle_tactic")
				if not h._done and BL.tactic_available(h.neg, "read", h.inst) == "":
					# read them: their tell, in their own habits, and a band on the track
					h._on_tactic("read")
					await _pump(func(): return _hv_idle() or _hv_done())
					await wait(0.3)
					check(h.neg.has("read"), "reading lou shows a band")
					await shot("haggle_read_tell")
			var guard := 0
			while not h._done and guard < 4:
				guard += 1
				h._set_counter(maxi(int(h.neg.offer) + BL.step_for(int(h.neg.offer)), int(lerpf(float(h.neg.offer), float(h.counter), 0.5))))
				h._on_counter()
				await _pump(func(): return _hv_idle() or _hv_done())
				await wait(0.2)
				if str(h.neg.get("state", "")) == "final" and not h._done:
					await shot("haggle_final_offer")
					h._on_accept()
					break
		else:
			h._on_accept()
		await _pump(func(): return _hv_done())
		await wait(0.5)
		await shot("haggle_deal")
		h._cont.pressed.emit()
		await wait(0.8)
	# new regular moment + their first request (a choice)
	await _pump(func(): return _choice_open() or _report() != null, 30.0)
	await wait(0.6)
	await _shot_when("new_regular_request_choice", func(): return _choice_open())
	if _choice_open():
		VN._choice._on_pick(0)
	await _close_report()
	check(bool(BL.cstate("lou").regular), "lou became a regular")

	# ---------------- 3) Birdie: counter far too high -> insulted walk-out ----------------
	_reset_clock()
	var bear := _give("teddy_bear", 80, 8, 0)
	var scarf := _give("silk_scarf", 85, 4, 0)
	await _stage([bear, scarf], "birdie")
	b.rng.seed = 5
	b.start_shift(["birdie"])
	await _pump(func(): return _hv_idle(), 40.0)
	h = _hv()
	if h:
		if str(h.neg.state) == "instant":
			h._on_walk()
		else:
			var g2 := 0
			while not h._done and g2 < 6:
				g2 += 1
				if str(h.neg.state) == "final":
					h._on_walk()
					break
				h._set_counter(int(h.neg.ask) * 3)
				h._on_counter()
				await _pump(func(): return _hv_idle() or _hv_done())
		await _pump(func(): return _hv_done())
		await wait(0.5)
		await shot("haggle_walkout")
		h._cont.pressed.emit()
		await wait(0.6)
	await _close_report()

	# ---------------- 4) Hank, Looking for The One: right piece, wrong condition ----------------
	_reset_clock()
	BL.cstate("hank").visits = 1
	var lantern := _give("railway_lantern", 52, 40, 0)
	await _stage([lantern], "hank")
	b.rng.seed = 9
	b.start_shift(["hank"])
	# wait for the "not the one" line: lantern lifted + VN speaking again after browse
	await _pump(func(): return b.items.has(BL.slot_of(lantern.uid)) and b.items[BL.slot_of(lantern.uid)].lifted > 0.9 and VN.active and not VN._box.typing, 40.0)
	await wait(0.4)
	await shot("not_the_one")
	await _close_report()

	# ---------------- 5) Mabel, a regular, collects her request ----------------
	_reset_clock()
	var ms := BL.cstate("mabel")
	ms.purchases = 3
	ms.regular = true
	ms.visits = 4
	var rr := RandomNumberGenerator.new()
	rr.seed = 3
	ms.request = BL.make_request("mabel", rr)
	var req_item := _give(str(ms.request.id), 96, 0, 0)
	await _stage([req_item, _give("cast_iron_skillet", 70, 20)])
	b.rng.seed = 2
	b.start_shift(["mabel"])
	await _pump(func(): return _choice_open(), 40.0)
	await wait(0.5)
	await shot("request_fulfil_choice")
	VN._choice._on_pick(0)
	await wait(1.4)
	await _pump(func(): return VN.active and not VN._box.typing and not _choice_open(), 10.0)
	await wait(0.3)
	await shot("request_fulfilled")
	await _close_report()

	# ---------------- 6) Dez, collector, the complete Whirligig set ----------------
	_reset_clock()
	BL.cstate("dez").visits = 2
	var set_items: Array = []
	for id in ItemDB.get_set("whirligig").pieces:
		set_items.append(_give(str(id), 88, 4, 0))
	await _stage(set_items)
	b.rng.seed = 4
	b.start_shift(["dez"])
	await _pump(func(): return _choice_open(), 40.0)
	await wait(0.5)
	await shot("collector_set_offer")
	VN._choice._on_pick(0)
	await wait(1.2)
	await shot("collector_set_sold")
	await _close_report()

	# ---------------- 6b) Walt, nostalgic: telling the piece's story moves him ----------------
	_reset_clock()
	var wst := BL.cstate("walt")
	wst.visits = 3
	wst.purchases = 1
	var mbox := _give("tube_radio", 90, 4, 0)
	mbox.ask_price = BL.nice(BL.known_value(mbox).value * 1.3)
	await _stage([mbox], "walt")
	b.rng.seed = 31
	b.start_shift(["walt"])
	await _pump(func(): return _hv_idle(), 40.0)
	h = _hv()
	if h:
		if str(h.neg.state) == "open" and BL.tactic_available(h.neg, "story", h.inst) == "":
			h._on_tactic("story")
			# shoot the moment his memory comes out
			var tw0 := 0.0
			while tw0 < 20.0 and h.busy:
				if not h._box.typing and h._box.speaker_name == BL.cname("walt") and h._box.text_label.get_parsed_text().find("takes me back") >= 0:
					await _shot_when("haggle_story_walt", func(): return true)
				await wait(0.2)
				tw0 += 0.2
			await _shot_when("haggle_story_walt", func(): return true)
		if not h._done:
			h._on_accept()
		await _pump(func(): return _hv_done())
		await wait(0.4)
		h._cont.pressed.emit()
		await wait(0.6)
	await _close_report()

	# ---------------- 7) A busy shift with several visitors -> report ----------------
	_reset_clock()
	var mix: Array = []
	for id in ["hollis_bluebird_teacup", "tin_rocket", "mantel_clock", "pocket_watch", "silk_scarf", "cloche_hat", "merriweather_vol1", "postcard_falls"]:
		var it := _give(id, 75 + randi() % 22, randi() % 15, 0)
		mix.append(it)
	await _stage(mix)
	b.rng.seed = 77
	b.start_shift(["priya", "celeste", "walt", "kenji"])
	var tt := 0.0
	while _report() == null and tt < 120.0:
		var hh = _hv()
		if hh != null and hh.busy and not hh._done and hh._box.text_label.text != "" and not hh._box.typing and hh.history.size() <= 1:
			# the pick line: the customer names the piece they picked up
			await wait(0.25)
			await _shot_when("pick_" + str(hh.cid), func(): return true)
		if hh != null and not hh.busy and not hh._done:
			await _shot_when("haggle_" + str(hh.cid), func(): return true)
			if str(hh.neg.state) == "instant" or int(hh.neg.rounds) >= 1:
				hh._on_accept()
			else:
				hh._set_counter(BL.round_offer(lerpf(float(hh.neg.offer), float(hh.neg.ask), 0.6)))
				hh._on_counter()
		elif hh != null and hh._done:
			await wait(0.3)
			hh._cont.pressed.emit()
		elif _choice_open():
			await _shot_when("busy_choice", func(): return true)
			VN._choice._on_pick(0)
		elif VN.active:
			await tap(Vector2(640, 640))
		await wait(0.3)
		tt += 0.35
	check(_report() != null, "busy shift reached the report")
	await _close_report("shift_report")
	await wait(0.4)
	await shot("booth_after_shift")
	print("p7_shift done, failures: ", failures)
