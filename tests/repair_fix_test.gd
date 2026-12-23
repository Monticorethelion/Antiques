extends "res://tools/test_base.gd"
## Quick and better fixes: the rules (ws_fix.gd), old saves, the choice card's gates, and every job played to its
## end the way a player would, a do-over and the finishing pass included.

const WS := preload("res://scenes/workshop/ws_common.gd")
const Fix := preload("res://scenes/workshop/ws_fix.gd")
const Repair := preload("res://scenes/workshop/ws_repair.gd")
const Workshop := preload("res://scenes/workshop/workshop.gd")
const PIECE := {"mend": "merriweather_vol1", "tissue": "merriweather_vol1", "iron": "teddy_bear", "stitch": "teddy_bear", "glue": "hollis_bluebird_teacup",
	"epoxy": "hollis_bluebird_teacup", "wax": "music_box", "fill": "music_box", "rub": "copper_jelly_mould", "polish": "copper_jelly_mould"}

func fresh(kit := 0) -> void:
	GameState.flags.erase("ws_tools")
	GameState.flags.erase("ws_fixes")
	WS.tools()
	WS.set_tool_level("repair", kit)

func run() -> void:
	GameState.load_preset("midgame")
	GameState.set_flag("ws_intro_done")
	GameState.autosave_enabled = false
	# PART=rules|play|pro|late|items|shop runs one slice (they don't depend on each other)
	var part := OS.get_environment("PART")
	if part in ["", "rules"]:
		_rules()
		_saves()
	if part in ["", "play"]:
		for id in PIECE:
			await _play(id, 0)
	if part in ["", "pro"]:
		for id in Fix.BETTER:
			await _play(id, 3)
	if part in ["", "late"]:
		for id in Fix.BETTER:
			await _late(id)
	if part in ["", "items"]:
		await _all_items()
	if part in ["", "damage"]:
		_damage_on_piece()
	if part in ["", "before"]:
		await _before()
	if part in ["", "shop"]:
		await _workshop()
	GameState.autosave_enabled = true

func _rules() -> void:
	fresh()
	for c0 in [10, 30, 50, 65]:
		var q: int = Fix.outcome("glue", c0, 1.0).cond
		eq(q, 72, "a perfect quick fix from %d stops at 72" % c0)
		check(int(Fix.outcome("glue", c0, 0.05).cond) > c0 and not Fix.outcome("glue", c0, 0.05).botched, "a careless quick fix from %d still helps" % c0)
	eq(int(Fix.outcome("epoxy", 50, 1.0).cond), 84, "starter kit: a perfect better fix reaches 84")
	check(int(Fix.outcome("epoxy", 50, 0.33).cond) >= 68, "a better fix that isn't botched is as good as a quick one")
	check(bool(Fix.outcome("epoxy", 50, 0.2).botched) and int(Fix.outcome("epoxy", 50, 0.2).cond) < 50, "a better fix can be botched")
	var last := 0
	for k in 4:
		fresh(k)
		var best: int = Fix.outcome("epoxy", 50, 1.0, 1.0).cond
		eq(best, [84, 87, 90, 94][k], "kit %d reaches %d" % [k, best])
		check(best > last and Fix.cap("epoxy") == best, "each kit goes further")
		last = best
		eq(Fix.cap("glue"), 72, "no kit lifts a quick fix")
	eq(int(Fix.outcome("epoxy", 50, 1.0, 0.0).cond), 90, "top kit without the finishing pass: 90")
	for c0 in range(0, 96, 5):
		for q in [0.33, 0.5, 0.8, 1.0]:
			for id in ["glue", "epoxy", "restring"]:
				check(int(Fix.outcome(id, c0, q, 0.5).cond) >= c0, "%s never makes a %d worse at %.2f" % [id, c0, q])
	check(Fix.recorded_quality("glue", 1.0) < 0.72 and Fix.recorded_quality("glue", 0.0) >= 0.32, "a quick fix counts as neither fine work nor a botch in friends' stories")
	# no creeping upward
	fresh()
	var it := {"id": "hollis_bluebird_teacup", "uid": "c1", "condition": 50}
	eq(Fix.blocked(it, "glue"), "", "a broken cup can be glued")
	it.condition = 68
	Fix.log_done(it, "glue")
	check(Fix.blocked(it, "glue") != "", "but not glued again")
	eq(Fix.blocked(it, "epoxy"), "", "a glued piece can be done better later")
	Fix.log_done(it, "epoxy")
	it.condition = 80
	check(Fix.blocked(it, "epoxy") != "", "the same better fix isn't repeated")
	check(not Fix.worth_mending(it), "nothing left to do with this kit, so the bench doesn't ask for a repair")
	WS.set_tool_level("repair", 2)
	eq(Fix.blocked(it, "epoxy"), "", "a better kit earns another go")
	check(Fix.worth_mending(it), "and the bench says so")

func _saves() -> void:
	fresh()
	check(not Fix.owns("stitch") and Fix.owns("iron"), "a new game starts with the quick fixes only")
	WS.set_tool_level("repair", 1)
	check(not Fix.owns("stitch"), "buying a kit doesn't unlock them")
	GameState.money = 500
	check(Fix.buy("stitch") and Fix.owns("stitch") and GameState.money == 500 - Fix.price("stitch"), "bought one at a time")
	check(not Fix.owns("fill"), "...only that one")
	GameState.money = 10
	check(not Fix.buy("fill") and not Fix.owns("fill"), "no money, no tools")
	GameState.money = 1850
	GameState.flags.erase("ws_fixes")
	GameState.flags["ws_tools"] = {"repair": 1}
	WS.tools()
	for id in Fix.BETTER:
		check(Fix.owns(id), "an old save with a repair kit owns " + id)
	GameState.flags.erase("ws_fixes")
	GameState.flags["ws_tools"] = {"repair": 0}
	WS.tools()
	check(not Fix.owns("stitch"), "an old save without one starts with the quick fixes")

func _open(id: String, piece := "", cond := 45):
	var g = Repair.new()
	g.method = id
	g.setup({"id": piece if piece != "" else str(PIECE[id]), "uid": "t_%s_%s" % [id, piece], "condition": cond, "dirt": 0})
	tree.root.add_child(g)
	await frames(2)
	g.touch_lift = 0.0
	return g

func _carry(g, from: Vector2, to: Vector2) -> void:
	g._press(from)
	g._drag(to, to - from)
	if g.job != null and "at" in g.job:
		g.job.at = to
	if g.drag_i >= 0:
		g.pieces[g.drag_i].pos = to
	g._release(to)

func _along(g, line: PackedVector2Array) -> void:
	var l: float = g.Seams.length(line)
	var s := 0.0
	var last: Vector2 = line[0]
	g._press(last)
	while s < l:
		s += 8.0
		var p: Vector2 = g.Seams.at(line, minf(s, l))
		g._drag(p, p - last)
		last = p
	g._release(last)

## The job's next step, done well.
func _step(g) -> void:
	var j = g.job
	match g.method:
		"mend":
			_along(g, g.tear)
		"iron":
			if j.phase == "place":
				_carry(g, j.at, j.home)
			else:
				g._press(j.home)
				j.heat = 0.95
				g._release(j.home)
		"wax":
			var d: Dictionary = g._demo()
			for k in 12:
				if not g.complete:
					_along(g, d.path)
		"rub":
			var b := Rect2(g.uv_to_screen(g.item_bounds.position), g.item_bounds.size * g.ITEM_PX)
			var rows := PackedVector2Array()
			var y := b.position.y + 30.0
			while y < b.end.y:
				rows.append(Vector2(b.position.x if rows.size() % 4 == 0 else b.end.x, y))
				rows.append(Vector2(b.end.x if rows.size() % 4 == 1 else b.position.x, y))
				y += 66.0
			_along(g, rows)
		"glue", "epoxy":
			if j == null or j.phase == "fit":
				for pc in g.pieces:
					if not pc.placed:
						_carry(g, pc.pos, pc.target)
						return
			elif j.phase == "wipe":
				for b in j.blobs:
					_along(g, PackedVector2Array([b.p + Vector2(-22, 0), b.p + Vector2(22, 0), b.p + Vector2(-22, 0), b.p + Vector2(22, 0), b.p + Vector2(-22, 0)]))
			else:
				_along(g, j.seam)
		"tissue":
			if j.phase == "lay":
				_carry(g, j.at, j._mid(j.laid.size()))
			elif j.phase == "paste":
				_along(g, g.tear)
			else:
				g._press(Vector2(640, 400))
				j.level = 0.95
				g._release(Vector2(640, 400))
		"stitch":
			g._press(Vector2(640, 300))
			g.ring_t = 1.0
			g._press(g.stitch_pts[g.stitch_idx])
		"fill":
			if not g.sand_phase:
				for gg in g.gouges:
					if not gg.done:
						g._press(gg.c)
						gg.fill = 1.03
						g._release(gg.c)
						return
			for gg in g.gouges:
				for k in 400:
					if not g.complete:
						await frames(1)
						g._drag(gg.c + Vector2(20.0 * (k % 2), 0), Vector2(minf(60.0, 1700.0 * g.get_process_delta_time()), 0))
		"polish":
			for s in g.spots:
				if not s.done:
					var a := 0.0
					g._press(s.c + Vector2(s.r * 0.6, 0))
					var guard := 0
					while not s.done and guard < 500:
						guard += 1
						await tree.create_timer(0.02).timeout
						a += 0.11
						g._drag(s.c + Vector2.from_angle(a) * s.r * 0.6, Vector2.ZERO)
					g._release(s.c)
					return

func _play(id: String, kit: int) -> void:
	fresh(kit)
	Fix.unlock(id)
	var g = await _open(id)
	check(not g._demo().is_empty(), id + ": the tutorial hand has something to show")
	check(g.btn_primary.disabled, id + ": can't finish before it's done")
	var steps := 0
	var redo := false
	while not g.complete and steps < 40:
		steps += 1
		await _step(g)
		await frames(1)
		if kit >= Fix.DO_OVER_KIT and not redo and g.undo_fn.is_valid() and steps >= 2:
			redo = true
			var n: int = g.scores.size()
			g.do_over()
			eq(g.scores.size(), n - 1, id + ": a do-over takes the last step back")
			check(g.do_over_used and not g.complete, id + ": one only")
	check(g.complete, "%s (kit %d) can be finished (%d steps)" % [id, kit, steps])
	check(g._quality() >= 0.85, "%s: done well scores well (%.2f of %s)" % [id, g._quality(), str(g.scores)])
	eq(redo, kit >= Fix.DO_OVER_KIT, id + ": do-over offered from kit 2 only")
	eq(g.pass_on, kit >= Fix.PASS_KIT, id + ": finishing pass at the top kit only")
	if g.pass_on:
		g._press(g._pass_point())
		for k in 80:
			g._drag(g._pass_point(), Vector2.ZERO)
			g._pass_tick(0.05)
			if not g.pass_on:
				break
		check(g.pass_q > 0.95, "%s: following the gleam earns the finish (%.2f)" % [id, g.pass_q])
		# a do-over after the end, on another go
	var got := {}
	g.done.connect(func(r): got.merge(r))
	g._primary()
	await wait(0.4)
	eq(str(got.get("method", "")), id, id + ": hands back its result")
	var want: int = 72 if Fix.tier(id) == "quick" else [84, 87, 90, 94][kit]
	check(int(got.get("cond_new", 0)) >= want - 5 and int(got.get("cond_new", 0)) <= want, "%s kit %d: condition %d of %d" % [id, kit, int(got.get("cond_new", 0)), want])

## Top kit: a do-over of the very last step, after the job is finished and the finishing pass done.
func _late(id: String) -> void:
	fresh(3)
	var g = await _open(id)
	var steps := 0
	while not g.complete and steps < 40:
		steps += 1
		await _step(g)
		await frames(1)
	g.scores[-1] = 0.4   # (it went badly)
	g.pass_hit = g.PASS_SEC
	g._end_pass()
	await frames(2)
	check(not g.btn_over.disabled, id + ": the last step can still be done over after the finishing pass")
	g.btn_over.pressed.emit()
	await frames(2)
	check(not g.complete and g.btn_primary.disabled, id + ": it's open again")
	await wait(0.7)
	eq(g.fx.modulate.a, 1.0, id + ": and the work shows as clearly as before the finishing pass")
	while not g.complete and steps < 80:
		steps += 1
		await _step(g)
		await frames(1)
	check(g.complete and g.pass_on and g.scores[-1] > 0.8, "%s: finished again, and the finishing pass comes back (%s)" % [id, str(g.scores)])
	check(g.btn_over.disabled, id + ": no third go")
	g.queue_free()
	await frames(1)

## Every piece in the catalogue opens under both its fixes with its work on the item.
func _all_items() -> void:
	fresh(0)
	for iid in ItemDB.all_ids():
		var inst := {"id": iid, "uid": "a", "condition": 45}
		if WS.is_beads(inst):
			continue
		for id in [Fix.quick_for(inst), Fix.better_for(inst)]:
			if id in ["mend", "glue", "fill", "polish", "stitch"]:
				continue
			var g = await _open(id, str(iid))
			var line: PackedVector2Array = g.job.mend_line()
			if id in ["tissue", "epoxy"]:
				check(g.Seams.length(line) > 60.0, "%s on %s has a line to follow (%d px)" % [id, iid, int(g.Seams.length(line))])
			if id == "epoxy":
				var worst := 0.0
				for i in range(1, line.size()):
					worst = maxf(worst, line[i].distance_to(line[i - 1]))
				check(worst < 180.0, "%s: the seam doesn't leap across %s (%d px)" % [id, iid, int(worst)])
			if id == "rub":
				check(g.job.total > 20, "rub on %s has metal to wipe" % iid)
			g.queue_free()
	await frames(2)

## Tarnish and gouges sit on the piece itself, however thin it is.
func _damage_on_piece() -> void:
	for iid in ItemDB.all_ids():
		var id := Fix.better_for({"id": iid})
		if id not in ["fill", "polish"]:
			continue
		var img := WS.alpha_image(iid)
		var off := 0
		for k in 6:
			var g = Repair.new()
			g.inst = {"id": iid, "uid": "i_%06d" % k, "condition": 45, "dirt": 0}
			g.alpha_img = img
			g.item_bounds = WS.bounds(img)
			g._fit_item()
			var spots: Array = WS.scatter(img, WS.rng_for(g.inst, "tarnish"), 3, 0.2, 0.05)
			if id == "fill":
				g.info_lbl = RichTextLabel.new()
				g._setup_fill()
				g.info_lbl.free()
				spots = g.gouges.map(func(x): return g.screen_to_uv(x.c))
				if str(iid).begins_with("harrowgate_table"):   # room for a gouge's whole length
					for x in g.gouges:
						for end in [-0.45, 0.45]:
							spots.append(g.screen_to_uv(x.c + Vector2(x.len * end, 0).rotated(x.a)))
			off += spots.filter(func(uv): return WS.alpha_at(img, uv) < 0.5).size()
			g.free()
		eq(off, 0, "%s: damage drawn beside the piece" % iid)

## Notes where the broken pieces are when the "before" picture is taken.
class Photo extends "res://scenes/workshop/ws_repair.gd":
	var taken := false
	var falling := 0
	func capture_before() -> void:
		taken = true
		falling = pieces.filter(func(pc): return pc.pos.distance_to(pc.rest) > 1.0).size()

func _before() -> void:
	fresh(0)
	for id in ["glue", "epoxy"]:
		var g := Photo.new()
		g.method = id
		g.setup({"id": PIECE[id], "uid": "b", "condition": 45, "dirt": 0})
		tree.root.add_child(g)
		await wait(1.5)
		check(g.taken and g.falling == 0, "%s: the pieces lie still for the before picture (%d falling)" % [id, g.falling])
		g.queue_free()
	await frames(1)

func _workshop() -> void:
	fresh(0)
	GameState.minute = 10 * 60
	GameState.workshop_jobs.clear()
	var ws = load("res://scenes/workshop/workshop.tscn").instantiate()
	tree.root.add_child(ws)
	await frames(3)
	for id in Fix.INFO:
		if id != "restring":
			check(Workshop.HOWTO.has(id), id + " has a how-to card")
			check(WS.REPAIRS.has(id), id + " has its instructions")
	var cup: Dictionary = {}
	for it in GameState.inventory:
		if str(it.id) == "hollis_bluebird_teacup":
			cup = it
	cup.condition = 50
	cup.erase("fix_log")
	ws.select(str(cup.uid))
	var t0: int = GameState.minute
	ws.open_game("repair")
	await wait(0.6)
	check(find("How will you mend it?") != null, "Repair asks how first")
	var b := btn("Glue it")
	check(b != null and btn("Epoxy it") == null and btn("Get the tools") != null, "the better fix is for sale on the card")
	b.pressed.emit()
	await wait(0.6)
	check(ws.last_overlay != null and ws.last_overlay.method == "glue", "the quick fix opens")
	if ws.last_overlay != null:
		ws.last_overlay.finish({"kind": "repair", "quality": 0.9, "cond_new": 70, "botched": false, "method": "glue", "cap": 72})
	await wait(1.0)
	eq(int(cup.condition), 70, "the cup is mended")
	eq(GameState.minute - t0, Fix.QUICK_WORK_MIN, "ten minutes of work")
	eq(WS.remaining(WS.job_for(str(cup.uid))), Fix.QUICK_BENCH_MIN, "half an hour on the bench")
	check(float(cup.repair_quality) < 0.72, "remembered as a quick fix")
	var close_b := btn("Put it on the bench")
	if close_b != null:
		close_b.pressed.emit()
	await wait(0.6)
	ws.queue_free()
	await wait(1.5)

func find(txt: String, root: Node = null) -> Node:
	if root == null:
		root = tree.root
	for c in root.get_children():
		if c is Label and txt in c.text:
			return c
		var r := find(txt, c)
		if r != null:
			return r
	return null

func btn(txt: String, root: Node = null) -> BaseButton:
	if root == null:
		root = tree.root
	for c in root.get_children():
		if c is BaseButton and c.is_visible_in_tree() and "text" in c and txt in str(c.text):
			return c
		var r := btn(txt, c)
		if r != null:
			return r
	return null
