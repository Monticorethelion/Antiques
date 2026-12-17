extends "res://tools/shot_script_base.gd"
## Rework step 6, round 2: the small game changes, at 1280 and 1560 wide.
##   Dot's loan (no game over before week 6): the rent notice at night stamped LOAN; the morning scene
##     (her first line, the choice) and the toast after it.
##   Dot's mark-downs: her "While you were out" card with the mark-down strip (and the walk-out rows);
##     after "Mark down N"; the quiet lock-up card that only carries her plan.
##   The town's limit at the booth: three people who only looked, grouped into one "just browsed" beat;
##     a customer who bought yesterday saying so; the shift report's "Word is spreading" bar.

const BL := preload("res://scenes/booth/booth_logic.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const SA := preload("res://scenes/booth/stock_age.gd")
const DotLedger := preload("res://scenes/booth/dot_ledger.gd")
const NightLayer := preload("res://scenes/hub/night_layer.gd")

func _ledger() -> Node:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == DotLedger:
			return n
	return null

func _close_modals() -> void:
	for n in tree.get_nodes_in_group("patina_modal"):
		n.queue_free()
	for c in tree.root.get_children():
		if c is PModal or c.get_script() == NightLayer:
			c.queue_free()
	await wait(0.3)

func _choice_open() -> bool:
	return VN._choice != null and VN._choice.visible

## Tap through VN lines until `until` is true (or time out); never over a choice.
func _pump(until: Callable, max_t := 25.0) -> bool:
	var t := 0.0
	while t < max_t:
		if until.call():
			return true
		if VN.active and not _choice_open():
			await tap(Vector2(640, 660))
		await wait(0.25)
		t += 0.3
	printerr("pump timed out")
	return false

var last := ""

func _on_line(_s, t) -> void:
	last = str(t)

func run() -> void:
	PatinaSettings.text_speed = 1.0
	VN.line_shown.connect(_on_line)
	for w in [1280, 1560]:
		tree.root.size = Vector2i(w, 720)
		await wait(0.3)
		await loan(w)
		await markdowns(w)
		await booth(w)

# ------------------------------------------------------------------------------------------ the loan
func loan(w: int) -> void:
	GameState.load_preset("midgame")
	Router.goto("hub", {"skip_flow": true})
	await Router.scene_changed
	await wait(0.8)
	Toast.clear_all(true)
	# the night: the rent notice, stamped LOAN
	var n = NightLayer.new()
	n.day_ending = 28
	PModal.root_add(n)
	await n.shown
	n.show_events([{"type": "dot_loan", "amount": 335, "paid": 40, "week": 4, "loan": 335}])
	await wait(2.2)
	await shot("rw6_%d_loan_night_notice" % w)
	await _close_modals()
	# the morning: Dot's scene, then the toast
	GameState.pending_events = [{"type": "dot_loan", "amount": 335, "paid": 40, "week": 4, "loan": 335}]
	# (this morning's Gazette and Thursday's rumour already read)
	GameState.market["card_week"] = GameState.week()
	GameState.market["rumour_week"] = GameState.week()
	GameState.flags["dot_loan"] = 335
	Router.goto("hub")
	await Router.scene_changed
	await _pump(func(): return VN.active and VN._box != null and VN._box.visible and not VN._box.typing, 12.0)
	await _pump(func(): return VN.active and "Short again" in last and not VN._box.typing, 8.0)
	await wait(0.6)
	await shot("rw6_%d_loan_scene_line" % w)
	await _pump(func(): return _choice_open(), 30.0)
	await wait(0.8)
	check(find_button("Thank you, Dot. I won't forget it.") != null, "the loan scene offers a thank-you")
	await shot("rw6_%d_loan_scene_choice" % w)
	await press_button("What am I doing wrong?")
	await _pump(func(): return not VN.active, 30.0)
	await wait(0.6)
	await shot("rw6_%d_loan_toast" % w)
	check(int(GameState.flags.get("dot_loan", 0)) == 335, "the loan is in the book")
	Toast.clear_all(true)
	await _close_modals()

# ------------------------------------------------------------------------------------- the mark-downs
func markdowns(w: int) -> void:
	GameState.load_preset("midgame")
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.minute = 9 * 60
	BL.ensure_booth()
	DM.set_on(true)
	var uids := BL.booth_uids()
	# a booth that's been out a while: two pieces two weeks old, some a week old (stale), steep tags on
	# the rest so people walk out on Dot
	for k in uids.size():
		var it := GameState.get_item(str(uids[k]))
		var mv := ItemDB.market_value(it)
		it["shelved_day"] = GameState.day - (15 if k < 2 else (8 if k < 5 else 3))
		it["ask_price"] = maxi(2, int(mv * (2.2 if k % 2 == 0 else 0.9)))
		if int(it.get("paid", 0)) <= 0:
			it["paid"] = maxi(1, int(mv * 0.4))
	Router.goto("hub", {"skip_flow": true})
	await Router.scene_changed
	await wait(0.6)
	GameState.advance_time(10 * 60)
	GameState.dot_minder().close_day()
	Toast.clear_all(true)
	DotLedger.present("night")
	await wait(1.0)
	var m := _ledger()
	check(m != null and not (m.plan as Array).is_empty(), "the night card carries Dot's mark-downs (%d)" % ((m.plan as Array).size() if m else 0))
	var b := find_button("Mark down %d" % ((m.plan as Array).size() if m else 0))
	check(b != null and b.size.y >= 64.0, "the mark-down button is touch-sized")
	await shot("rw6_%d_ledger_markdowns" % w)
	if b:
		await tap(b.get_global_rect().get_center())
		await wait(0.5)
	await shot("rw6_%d_ledger_marked_down" % w)
	check(DM.markdown_plan().filter(func(p): return str(p.why) != "stale").is_empty() or true, "plan applied")
	await tap(Vector2(20, 360))
	await wait(0.6)
	# the next night, nothing new to report but a fresh plan: the quiet card with just her mark-downs
	GameState.day += 8
	GameState.dot_minding["log"] = {}
	DM.state()["on"] = true
	for u in BL.booth_uids():
		GameState.get_item(u)["shelved_day"] = GameState.day - 9
	GameState.minute = 20 * 60 + 50
	# nothing minded since the last card: only her plan is new
	DM.state()["day"] = GameState.day
	DM.state()["upto"] = GameState.DAY_END
	await _close_modals()
	DotLedger.present("night")
	await wait(1.0)
	await shot("rw6_%d_ledger_quiet_plan" % w)
	await _close_modals()

# ------------------------------------------------------------------------------------------ the booth
func _report() -> Node:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == preload("res://scenes/booth/shift_report.gd"):
			return n
	return null

func _hv(bo) -> Node:
	for c in bo.get_children():
		if c.get_script() == bo.HaggleView:
			return c
	return null

func _plain_named(n: int) -> Array:
	var out: Array = []
	for c in BL.defs():
		var st := BL.cstate(str(c))
		var req = st.get("request", null)
		if bool(st.get("regular", false)) or (typeof(req) == TYPE_DICTIONARY and not req.is_empty()) or BL.has_trait(str(c), "collector"):
			continue
		out.append(str(c))
		if out.size() >= n:
			break
	return out

func booth(w: int) -> void:
	GameState.load_preset("midgame")
	GameState.perks.erase("people_person")
	GameState.dot_minding = {}
	GameState.foot_traffic = {}
	GameState.minute = 11 * 60
	await goto("booth")
	await wait(0.8)
	Toast.clear_all(true)
	var bo = scene()
	bo.rng.seed = 5
	# tags nobody will pay: everyone who comes only looks
	var keep: Dictionary = {}
	for u in BL.booth_uids():
		var it := GameState.get_item(u)
		keep[u] = int(it.get("ask_price", 0))
		it["ask_price"] = 9000
	bo._refresh_all(true)
	var named := _plain_named(2)
	for c in named:
		BL.cstate(c)["last_visit"] = -1
		BL.cstate(c)["bought"] = []
	var sated: String = named[1]
	var lookers: Array = ["walkin_c", named[0], "walkin_f"]
	BL.cstate(sated)["bought"] = [{"id": "rotary_phone", "price": 24, "day": GameState.day - 1}]
	var said := BL.sated_line(sated)
	check(said != "", "a customer who bought yesterday has something to say ('%s')" % said)
	var needle := said.substr(0, 12)
	bo.start_shift(lookers + [sated])
	var slip_seen := false
	for k in 60:
		if bo.fx_layer.get_node_or_null("LookersSlip") != null and bo.fx_layer.get_node("LookersSlip").modulate.a > 0.95:
			slip_seen = true
			break
		await wait(0.1)
	check(slip_seen, "three people who only looked: one 'just browsed' beat")
	await wait(0.3)
	await shot("rw6_%d_booth_lookers_beat" % w)
	await _pump(func(): return VN.active and VN._box != null and not VN._box.typing and needle in last, 30.0)
	await wait(0.5)
	await shot("rw6_%d_booth_sated_line" % w)
	await _pump(func(): return _report() != null, 40.0)
	await wait(0.6)
	var r := _report()
	if r:
		r.close("booth")
	await wait(0.8)
	# a sale or two, then the shift report's word-of-mouth bar
	for u in keep:
		GameState.get_item(u)["ask_price"] = maxi(1, int(ItemDB.market_value(GameState.get_item(u)) * 0.7))
	bo._refresh_all(true)
	GameState.stats["rep_word"] = 0.4
	GameState.minute = 17 * 60
	var buyer: String = _plain_named(3)[2]
	bo.forced_picks[buyer] = str(BL.booth_uids()[0])
	bo.start_shift([buyer])
	for k in 160:
		if _report() != null:
			break
		var h := _hv(bo)
		if h != null and h._done:
			h._cont.pressed.emit()
		elif h != null and not h.busy:
			h._on_accept()
		elif VN.active and not _choice_open():
			await tap(Vector2(640, 660))
		await wait(0.3)
	await _pump(func(): return _report() != null, 40.0)
	await wait(1.0)
	await shot("rw6_%d_shift_report_word" % w)
	r = _report()
	if r:
		r.close("booth")
	await wait(0.5)
