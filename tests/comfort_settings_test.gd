extends "res://tools/test_base.gd"
## The comfort switches in Settings (ui/settings.gd): Less motion, Relaxed timers, Vibration. Checks:
##   saving      off by default (vibration on), kept in settings.cfg, an older settings file still loads
##   motion      the story camera and the portraits hold still; with the switch off they move
##   bidding     the same auction and the same Hartwell's lot, bid by bid, with and without Relaxed timers:
##               same rivals, same bids, same price, about 1.75 times as long
##   clocks      flashlight look, stitching ring, a shopper reaching at an estate sale
##   repairs     setting epoxy, the iron, the tissue press and the finishing pass; what pulses there holds still
##   vibration   one call in the whole game, and the Android export asks for the permission
const AData := preload("res://scenes/venues/auction/auction_data.gd")
const BidView := preload("res://scenes/venues/auction/bid_view.gd")
const PeekView := preload("res://scenes/venues/auction/peek_view.gd")
const HW := preload("res://autoload/hartwells.gd")
const HWBid := preload("res://scenes/venues/hartwells/hw_bid.gd")
const Repair := preload("res://scenes/workshop/ws_repair.gd")
const RoomView := preload("res://scenes/venues/estate/room_view.gd")
const EData := preload("res://scenes/venues/estate/estate_data.gd")
const WS := preload("res://scenes/workshop/ws_common.gd")
const STEP := 1.0 / 60.0

func run() -> void:
	GameState.autosave_enabled = false
	PatinaSettings.ensure_loaded()
	saving()
	await motion()
	await bidding()
	await hartwells()
	clocks()
	repairs()
	vibration()
	switches(false, false)

func switches(motion_on: bool, relaxed: bool) -> void:
	PatinaSettings.less_motion = motion_on
	PatinaSettings.relaxed_timers = relaxed
	PatinaSettings.apply()

func reload() -> void:
	PatinaSettings.less_motion = false
	PatinaSettings.relaxed_timers = false
	PatinaSettings.vibration = true
	PatinaSettings._loaded = false
	PatinaSettings.ensure_loaded()

func saving() -> void:
	var had := FileAccess.get_file_as_bytes(PatinaSettings.PATH) if FileAccess.file_exists(PatinaSettings.PATH) else PackedByteArray()
	# a settings file from before the switches existed
	var old := ConfigFile.new()
	old.set_value("text", "speed", 0.7)
	old.save(PatinaSettings.PATH)
	reload()
	eq([PatinaSettings.less_motion, PatinaSettings.relaxed_timers, PatinaSettings.vibration], [false, false, true], "an older settings file: motion and timers as they were, vibration on")
	PatinaSettings.less_motion = true
	PatinaSettings.relaxed_timers = true
	PatinaSettings.vibration = false
	PatinaSettings.save()
	reload()
	eq([PatinaSettings.less_motion, PatinaSettings.relaxed_timers, PatinaSettings.vibration], [true, true, false], "all three are kept")
	eq(PatinaSettings.text_speed, 0.7, "...next to the text speed")
	if had.is_empty():
		DirAccess.remove_absolute(PatinaSettings.PATH)
	else:
		FileAccess.open(PatinaSettings.PATH, FileAccess.WRITE).store_buffer(had)
	PatinaSettings.vibration = true
	switches(false, false)

# ---------------------------------------------------------------------------------------- motion
## How far the story camera and a portrait travel during a shake, a hop and a push-in.
func travel() -> Dictionary:
	var out := {"cam": 0.0, "zoom": 0.0, "who": 0.0}
	VN.shake("", 1.0)
	VN.shake("dot", 1.0)
	VN.hop("dot")
	VN.zoom(1.3, "dot", 0.2)
	var p = VN._chars["dot"]
	var at: Vector2 = p.position
	for i in 30:
		await tree.process_frame
		out.cam = maxf(out.cam, VN._cam.position.length())
		out.zoom = maxf(out.zoom, VN._cam.scale.x - 1.0)
		out.who = maxf(out.who, p.position.distance_to(at))
	VN.zoom(1.0, "", 0.05)
	await wait(0.2)
	return out

func motion() -> void:
	VN.show_char("dot", "smile", "center")
	await wait(1.2)
	var off: Dictionary = await travel()
	check(off.zoom > 0.1 and off.who > 3.0, "switch off: the camera pushes in and the portrait shakes (%s)" % str(off))
	switches(true, false)
	await wait(1.2)
	var on: Dictionary = await travel()
	check(on.cam < 0.01 and on.zoom < 0.001 and on.who < 0.5, "Less motion: camera and portrait hold still (%s)" % str(on))
	switches(false, false)
	VN.hide_char("dot")
	VN.close()

# ---------------------------------------------------------------------------------------- bidding
## Plays one auction frame by frame. The player answers one second (of the call) after every rival's bid, up to `limit`.
func play(v, limit: int) -> Dictionary:
	tree.root.add_child(v)
	v.set_process(false)
	var history := []
	var frames_run := 0
	var asked := false
	await wait(0.8)   # both views open the bidding by themselves
	while not v.done and frames_run < 60000:
		v._process(STEP)
		frames_run += 1
		if v.bid > 0 and (history.is_empty() or history[-1] != [v.leader, v.bid]):
			history.append([v.leader, v.bid])
			asked = false
		if not v.done and not v._you_out and v.leader != "you" and v.leader != "" and v.t >= 1.0 and not asked:
			asked = true
			if v._next_amount() <= limit:
				v._place_bid("you", v._next_amount())
	var res := {"history": history, "winner": v.leader, "price": v.bid, "secs": frames_run * STEP}
	v.queue_free()
	return res

func compare(what: String, off: Dictionary, on: Dictionary) -> void:
	check(off.history.size() > 0, "%s: somebody bid" % what)
	eq(on.history, off.history, "%s: the same bids in the same order" % what)
	eq([on.winner, on.price], [off.winner, off.price], "%s: the same winner and price" % what)
	var k: float = on.secs / off.secs
	check(absf(k - PatinaSettings.RELAXED) < 0.06, "%s: %.1f s becomes %.1f s (x%.2f)" % [what, off.secs, on.secs, k])
	print("%s: %d bids, %s at $%d, %.1f s -> %.1f s" % [what, off.history.size(), off.winner, off.price, off.secs, on.secs])

func bidding() -> void:
	GameState.load_preset("midgame")
	GameState.money = 5000
	for s in 8:
		var limit: int = [0, 5000][s % 2]
		var got := []
		for relaxed in [false, true]:
			switches(false, relaxed)
			var rng := RandomNumberGenerator.new()
			rng.seed = 900 + s
			var u: Dictionary = AData.make_unit(rng, "%dA" % (100 + s), "10x10", "parlour")
			var ids: Array = AData.RIVALS.keys()
			var v = BidView.new()
			v.setup(u, ids, {}, {})
			got.append(await play(v, limit))
		compare("storage unit %d" % s, got[0], got[1])
	switches(false, false)

func hartwells() -> void:
	GameState.new_game()
	GameState.day = 67
	GameState.money = 9000
	HW.open_now()
	var lots: Array = HW.catalogue(67)
	for i in mini(4, lots.size()):
		var got := []
		for relaxed in [false, true]:
			switches(false, relaxed)
			var v = HWBid.new()
			v.setup(lots[i])
			got.append(await play(v, [0, 2000][i % 2]))
		compare("Hartwell's lot %d" % (i + 1), got[0], got[1])
	switches(false, false)

# ---------------------------------------------------------------------------------------- clocks
func near(k: float, msg: String) -> void:
	check(absf(k - PatinaSettings.RELAXED) < 0.05, "%s (x%.3f)" % [msg, k])

func clocks() -> void:
	GameState.load_preset("midgame")
	var look := []
	var grab := []
	var ring := []
	for relaxed in [false, true]:
		switches(false, relaxed)
		# the flashlight look
		var pv = PeekView.new()
		pv.setup({}, 8.0)
		look.append(pv.time_left)
		pv.free()
		# another shopper walks over and takes a piece at an estate sale
		var stock: Dictionary = EData.stock(9, EData.family_for_day(9))
		var room := ""
		for rid in stock.rooms:
			if not (stock.rooms[rid] as Array).is_empty():
				room = rid
				break
		var rv = RoomView.new()
		rv.setup(room, stock.rooms[room], 1)
		tree.root.add_child(rv)
		rv.set_process(false)
		var e: Dictionary = stock.rooms[room][0]
		rv.send_snatcher(e)
		var n := 0
		while str(e.state) != "sold" and n < 6000:
			rv._process(STEP)
			n += 1
		grab.append(n)
		rv.queue_free()
		# the closing ring over a stitch, left alone until it's missed
		var g = Repair.new()
		var it: Dictionary = {}
		for x in GameState.inventory:
			if it.is_empty() and WS.repair_kind(x) == "stitch":
				it = x
		g.setup(it)
		tree.root.add_child(g)
		g.set_process(false)
		eq(g.method, "stitch", "a seam to stitch")
		g._stitch_press(Vector2.ZERO)
		g.ring_period = 1.5   # (every ring closes at its own speed)
		n = 0
		while g.stitch_res.is_empty() and n < 6000:
			g._tick(STEP)
			n += 1
		ring.append(n)
		g.queue_free()
	eq(look, [8.0, 14.0], "flashlight look: 8 s, 14 s relaxed")
	near(float(grab[1]) / grab[0], "estate sale: the time to get to a piece first")
	near(float(ring[1]) / ring[0], "stitching: the ring")
	print("estate grab %.1f s -> %.1f s, stitch ring %.1f s -> %.1f s" % [grab[0] * STEP, grab[1] * STEP, ring[0] * STEP, ring[1] * STEP])
	switches(false, false)

## One repair job with its clock running: how far it gets in half a second.
func job_speed(method: String, id: String, start: Callable, value: Callable) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var it := ItemDB.make_instance(id, "estate", rng)
	it.condition = 42
	var g = Repair.new()
	g.method = method
	g.setup(it)
	tree.root.add_child(g)
	g.set_process(false)
	start.call(g)
	var a: float = value.call(g)
	for i in 30:
		g._tick(STEP)
	var got := absf(float(value.call(g)) - a)
	g.queue_free()
	return got

func repairs() -> void:
	var start_pass := func(g):
		g._start_pass()
		g.pass_t = 0.01
	var pass_time := func(g): return g.pass_t
	var jobs := {
		"epoxy: until it sets": ["epoxy", "hollis_bluebird_teacup", func(g):
			g.job._start_wipe()
			g.job.running = true, func(g): return g.job.clock],
		"ironing: the heat": ["iron", "teddy_bear", func(g):
			g.job.phase = "iron"
			g.job.ironing = true, func(g): return g.job.heat],
		"tissue: the press": ["tissue", "merriweather_vol1", func(g):
			g.job.phase = "press"
			g.job.pressing = true, func(g): return g.job.level],
		"finishing pass on a sewn seam": ["stitch", "teddy_bear", start_pass, pass_time],
		"finishing pass on polished copper": ["polish", "copper_jelly_mould", start_pass, pass_time],
	}
	for what in jobs:
		var j: Array = jobs[what]
		var speed := []
		for relaxed in [false, true]:
			switches(false, relaxed)
			speed.append(job_speed(j[0], j[1], j[2], j[3]))
		check(speed[1] > 0.0, "%s: its clock runs" % what)
		near(speed[0] / maxf(speed[1], 0.0001), what)
	switches(false, false)
	# everything that pulses in them runs on the overlay's _pulse_t, which stands still with Less motion
	var own_clock := RegEx.create_from_string("fx\\.draw.*sin\\((t|_t2) ")
	for f in scripts_in("res://scenes/workshop/fixes") + ["res://scenes/workshop/ws_repair.gd"]:
		eq(own_clock.search(FileAccess.get_file_as_string(f)), null, "%s: pulses follow Less motion" % f.get_file())

# ---------------------------------------------------------------------------------------- vibration
func scripts_in(dir: String) -> Array:
	var out := []
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			out.append_array(scripts_in(dir.path_join(d)))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	return out

func vibration() -> void:
	var callers := []
	for top in ["autoload", "scenes", "ui", "vn"]:
		for f in scripts_in("res://" + top):
			if FileAccess.get_file_as_string(f).contains("vibrate_handheld"):
				callers.append(f)
	eq(callers, ["res://ui/settings.gd"], "every buzz goes through PatinaSettings.vibrate()")
	var preset := ConfigFile.new()
	eq(preset.load("res://export_presets.cfg"), OK, "export presets load")
	eq(preset.get_value("preset.0.options", "permissions/vibrate", false), true, "the Android build may vibrate")
