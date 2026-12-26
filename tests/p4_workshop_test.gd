extends "res://tools/test_base.gd"
## P4 Workshop: rules & bookkeeping (materials, cleaners, bench jobs, estimates, scene smoke test).

const WS := preload("res://scenes/workshop/ws_common.gd")
const Fix := preload("res://scenes/workshop/ws_fix.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")

func run() -> void:
	GameState.load_preset("midgame")
	# every catalogue item maps to a material with a repair interaction
	var kinds := {}
	for id in ItemDB.all_ids():
		var inst := {"id": id, "uid": "t_" + id, "condition": 50, "dirt": 50}
		var m := WS.material(inst)
		check(WS.MATERIALS.has(m), "material for " + id)
		kinds[WS.repair_kind(inst)] = true
		# at least one cleaner can get this piece fully clean with the full kit
		var best := 0.0
		for c in WS.CLEANERS:
			best = maxf(best, WS.cleaner_eff(c, inst))
		check(best >= 0.99, "a perfect cleaner exists for " + id)
	check(kinds.size() >= 5, "five repair interactions in use: %s" % str(kinds.keys()))
	# gilt + polish is harmful
	var creamer := {"id": "larkspur_creamer", "uid": "x1", "condition": 80, "dirt": 60}
	check(WS.is_gilt(creamer), "creamer is gilt")
	check(WS.cleaner_fit(WS.CLEANERS[2], creamer) == "harmful", "polish on gilt is harmful")
	check(WS.cleaner_fit(WS.CLEANERS[1], creamer) == "best", "soap on ceramic is best")
	# tools default and upgrades
	GameState.flags.erase("ws_tools")
	var t := WS.tools()
	eq(int(t.loupe), 0, "loupe default")
	eq(WS.bench_slots(), 2, "two bench slots")
	eq(WS.cleaners_available().size(), 3, "starter kit has three cleaners")
	WS.set_tool_level("cleaning", 2)
	eq(WS.cleaners_available().size(), 6, "kit 2 has all cleaners")
	# bench jobs
	var inst: Dictionary = GameState.inventory[0]
	var mins := WS.bench_minutes(inst, "repair")
	check(mins >= 15, "bench time at least 15 min")
	var job := WS.add_job(inst, "repair", mins)
	check(WS.on_bench(inst.uid), "on bench after add_job")
	eq(WS.free_slots(), 1, "one free slot left")
	eq(WS.remaining(job), mins, "remaining == minutes at start")
	GameState.advance_time(mins)
	check(not WS.on_bench(inst.uid), "job done after advance_time")
	var fin := WS.pop_finished_log()
	eq(fin.size(), 1, "finished job reported once")
	eq(WS.pop_finished_log().size(), 0, "log cleared")
	# estimate rescales with value
	var it: Dictionary = GameState.inventory[1]
	it["appraised"] = true
	it["est_low"] = 80
	it["est_high"] = 120
	var mv0 := ItemDB.market_value(it)
	it["dirt"] = 0
	WS.rescale_estimate(it, mv0)
	check(int(it.est_low) >= 80, "estimate rises after cleaning")
	# scene loads directly and its buttons are wired
	var sc: PackedScene = load("res://scenes/workshop/workshop.tscn")
	GameState.set_flag("ws_intro_done")   # no first-visit scene: nothing left awaiting at exit
	var ws = sc.instantiate()
	tree.root.add_child(ws)
	await frames(3)
	check(ws.sel_uid != "", "workshop picked an item")
	check(ws.blocked_reason("appraise") == "", "can appraise at 10am")
	GameState.minute = GameState.DAY_END
	check(ws.blocked_reason("clean") != "", "lamp off after 9pm")
	# click through any first-visit lines so no coroutine is left waiting at exit (ObjectDB leak)
	for i in 60:
		if not VN.active:
			break
		VN._advance()
		await wait(0.1)
	GameState.minute = 10 * 60
	await _loupe(ws)
	await _copy(ws)
	await _specialist(ws)
	await _beads(ws)
	await _beads_paid_and_booked(ws)
	await _beads_mended(ws)
	await _back_after_done(ws)
	await _double_tap(ws)
	_copy_found_out()
	ws.queue_free()
	await frames(2)
	await wait(1.5)   # let the VN fade and the page sound finish before the test quits

## The glass shows what's under it on every screen, also when a phone is unfolded with the loupe in hand.
func _loupe(ws) -> void:
	var size0 := tree.root.size
	var g = ws.open_game("appraise")
	await frames(3)
	for res in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1280, 1153)]:
		tree.root.size = res
		await frames(3)
		var glass: Vector2 = g.lens.get_global_rect().get_center()
		var shown: Vector2 = g.lens.material.get_shader_parameter("center_uv") * tree.root.get_visible_rect().size
		check(glass.distance_to(shown) < 1.0, "%s: the loupe is at %s and shows %s" % [res, glass, shown])
	tree.root.size = size0
	g.cancel()
	await wait(0.4)

## A copy keeps a copy's price when it's appraised again, whatever you find the second time.
func _copy(ws) -> void:
	var cup := _piece("hollis_bluebird_teacup", 80)
	cup.authentic = false
	cup.repro_known = false
	ws.select(str(cup.uid))
	var real := cup.duplicate(true)
	real.authentic = true
	var mv := ItemDB.market_value(real)
	cup.merge({"ask_price": BL.default_ask(real), "tag_auto": true}, true)
	for caught in [true, false]:
		ws._finish_appraise(cup, {"found": [], "n_found": 0, "caught_fake": caught, "minutes": 15})
		await _close_cards()
		check(cup.repro_known and int(cup.est_high) < mv, "a known copy (red flag found: %s) is $%d-%d, the real thing $%d" % [caught, cup.est_low, cup.est_high, mv])
		eq(int(cup.ask_price), BL.default_ask(cup), "...and the booth's own tag comes down with it")
	cup.erase("tag_auto")
	cup.ask_price = mv
	ws._finish_appraise(cup, {"found": [], "n_found": 0, "caught_fake": true, "minutes": 15})
	await _close_cards()
	eq(int(cup.ask_price), mv, "...while a tag you wrote stays")
	cup.repro_known = false
	ws._finish_appraise(cup, {"found": [], "n_found": 0, "caught_fake": false, "minutes": 15})
	await _close_cards()
	check(not cup.repro_known and int(cup.est_high) > mv / 2, "one you've never caught still passes for the real thing")

func _piece(id: String, cond: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var it := ItemDB.make_instance(id, "thrift", rng)
	it.merge({"condition": cond, "dirt": 0, "authentic": true}, true)
	GameState.add_item(it)
	return it

func _close_cards() -> void:
	for i in 60:
		await wait(0.1)
		for m in tree.get_nodes_in_group("patina_modal"):
			m.close(true)
		if VN.active:
			VN._advance()
		elif i > 4 and tree.get_nodes_in_group("patina_modal").is_empty():
			return

## With a specialist's faster bench, every card names the time the piece really spends there.
func _specialist(ws) -> void:
	GameState.perks.append("spec_furniture")
	WS.tools()
	GameState.flags["ws_fixes"] = {"fill": 1}
	for kind in ["clean", "repair", "pro"]:
		GameState.workshop_jobs.clear()
		GameState.minute = 10 * 60
		var it := _piece("harrowgate_table_large", 40)
		it.dirt = 60 if kind == "clean" else 0
		ws.select(str(it.uid))
		var before := ""
		if kind == "clean":
			before = WS.time_hint(it)
			ws._finish_clean(it, {"kind": "clean", "dirt_new": 0})
		else:
			ws.open_game("repair")
			await wait(0.5)
			if kind == "pro":
				find_button("Send to a restorer").pressed.emit()
				await wait(0.5)
			before = _words()
			ws.busy = false
			for m in tree.get_nodes_in_group("patina_modal"):
				m.close(false if kind == "pro" else "")
			await wait(0.5)
			var mins: int = load("res://scenes/workshop/ws_repair.gd").pro_minutes(it)
			ws._finish_repair(it, {"kind": "repair", "quality": 0.9, "cond_new": 80, "method": "pro" if kind == "pro" else "fill", "pro": kind == "pro", "minutes": mins, "cost": 50})
		await wait(0.5)
		var took := ItemDB.duration_label(WS.remaining(WS.job_for(str(it.uid))))
		check(took in before, "%s: %s on the bench, and beforehand it says so (%s)" % [kind, took, before])
		check(took in _words(), "%s: %s on the bench, and the result card says so" % [kind, took])
		await _close_cards()
	GameState.perks.erase("spec_furniture")
	GameState.workshop_jobs.clear()

## Everything the open cards say.
func _words() -> String:
	var out := ""
	for m in tree.get_nodes_in_group("patina_modal"):
		for c in m.find_children("*", "Label", true, false) + m.find_children("*", "RichTextLabel", true, false):
			out += c.text + " "
	return out

## Restringing needs no room on the bench, but sending the beads away does.
func _beads(ws) -> void:
	var others := GameState.inventory.slice(0, WS.bench_slots())
	var beads := _piece("marguerite_necklace", 45)
	ws.select(str(beads.uid))
	for full in [true, false]:
		GameState.workshop_jobs.clear()
		if full:
			for it in others:
				WS.add_job(it, "clean", 300)
		var g = ws.open_game("repair")
		await wait(0.3)
		check(g != null and find_button("Send to a restorer", g).disabled == full, "beads can go to the restorer only with a slot free (bench full: %s)" % full)
		g.cancel()
		await wait(0.4)
	GameState.workshop_jobs.clear()

## The restorer's money and the restorer's job come together: an app closed in between would lose the money.
func _beads_paid_and_booked(ws) -> void:
	GameState.money = 5000
	var beads := _piece("marguerite_necklace", 45)
	ws.select(str(beads.uid))
	ws.open_game("repair")
	await wait(0.3)
	find_button("Send to a restorer").pressed.emit()
	await wait(0.5)
	find_button("Send it (").pressed.emit()
	for i in 200:
		if GameState.money < 5000:
			break
		await tree.process_frame
	check(GameState.money < 5000, "the restorer is paid")
	check(int(beads.condition) >= 93 and not WS.job_for(str(beads.uid)).is_empty(), "paid, and booked in the same moment (condition %d, %d jobs)" % [beads.condition, WS.jobs().size()])
	await wait(0.5)
	await _close_cards()
	GameState.workshop_jobs.clear()

## Beads strung as well as the kit allows can still go to the restorer, like any other piece.
func _beads_mended(ws) -> void:
	var beads := _piece("marguerite_necklace", 70)
	beads["fix_log"] = {"restring": Fix.hand_level()}
	ws.select(str(beads.uid))
	ws.open_game("repair")
	await wait(0.6)
	var b := find_button("Send to a restorer")
	check(b != null and not b.disabled, "beads mended as well as the kit can: the restorer still takes them (%s)" % ws.blocked_reason("repair"))
	for m in tree.get_nodes_in_group("patina_modal"):
		m.close("")   # (not now)
	await wait(0.6)
	for it in GameState.inventory.slice(0, WS.bench_slots()):
		WS.add_job(it, "clean", 300)
	check(ws.blocked_reason("repair").begins_with("Bench is full"), "...not onto a full bench")
	GameState.workshop_jobs.clear()
	beads.condition = 94
	check(ws.blocked_reason("repair").begins_with("It's strung"), "...and not when the restorer couldn't better them")

## Back in the second after "Done" keeps the finished cleaning, as it does in a repair.
func _back_after_done(ws) -> void:
	var cup := _piece("hollis_bluebird_teacup", 80)
	cup.dirt = 70
	ws.select(str(cup.uid))
	var g = ws.open_game("clean")
	await wait(0.3)
	g.coverage = 0.95
	g.btn_primary.disabled = false
	g.btn_primary.pressed.emit()
	await wait(0.4)
	ws._leave()
	await wait(1.5)
	await _close_cards()
	check(int(cup.dirt) <= 2 and not WS.job_for(str(cup.uid)).is_empty(), "Back just after Done: the cup is clean and drying (grime %d)" % cup.dirt)
	GameState.workshop_jobs.clear()

## A double tap on a price in the tools shop buys once; a later tap on the next price buys again.
func _double_tap(ws) -> void:
	GameState.flags["ws_tools"] = {}
	GameState.flags["ws_fixes"] = {}
	GameState.flags["ws_bench_slots"] = 2
	WS.tools()
	ws.open_shop()
	await wait(0.5)
	for want in [["the loupe", 140, 320], ["bench space", 420, 950], ["tissue & paste", 60, 0]]:
		if want[0].begins_with("tissue"):
			find_button("Better fixes").pressed.emit()
			await wait(0.6)
		GameState.money = 5000
		var at: Vector2 = find_button("$%d" % want[1]).get_global_rect().get_center()
		_press_at(at)
		await wait(0.12)
		_press_at(at)
		await wait(0.13)
		_press_at(at)
		eq(5000 - GameState.money, want[1], "%s: a quick double tap pays for one" % want[0])
		await wait(0.6)
		_press_at(at)
		eq(5000 - GameState.money, want[1] + want[2], "%s: a tap a moment later buys the next" % want[0])
		await wait(0.6)
	await _close_cards()

func _press_at(at: Vector2) -> void:
	for m in tree.get_nodes_in_group("patina_modal"):
		for b in m.find_children("*", "BaseButton", true, false):
			if "text" in b and b.is_visible_in_tree() and not b.is_queued_for_deletion() and b.get_global_rect().has_point(at):
				if not b.disabled:
					b.pressed.emit()
				return

## A copy somebody else finds out is priced as a copy from then on: the estimate, the booth's guess, and a tag
## the booth wrote itself. A tag you wrote stays.
func _copy_found_out() -> void:
	var RG = load("res://autoload/regulars.gd")
	for appraised in [true, false]:
		for auto in [true, false]:
			var it := _piece("marguerite_brooch", 80)
			it.merge({"authentic": false, "repro_known": false, "paid": 0, "ask_price": 175}, true)
			if auto:
				it["tag_auto"] = true
			if appraised:
				it.merge({"appraised": true, "est_low": 115, "est_high": 270}, true)
			RG.standing_copy("mabel", {"uid": str(it.uid)})
			var worth := ItemDB.market_value(it)
			var kv: Dictionary = BL.known_value(it)
			check(bool(it.repro_known) and int(kv.low) <= worth and int(kv.high) < 60, "a copy found out (appraised: %s) is taken for $%d-%d; it's worth $%d" % [appraised, kv.low, kv.high, worth])
			if auto:
				check(int(it.ask_price) < 60, "...the booth's own tag comes down with it ($%d)" % it.ask_price)
			else:
				eq(int(it.ask_price), 175, "...your own tag stays")
			GameState.remove_item(str(it.uid))
