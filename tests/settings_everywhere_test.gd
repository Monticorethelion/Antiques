extends "res://tools/test_base.gd"
## Settings opens from every screen, and the screen under it stands still: open it with a tap, change
## something, wait, close it with Back, and everything is where it was.

const SD := preload("res://scenes/hub/story_director.gd")
const HS := preload("res://autoload/society.gd")
const HW := preload("res://autoload/hartwells.gd")
const RB := preload("res://autoload/riverbank.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const Fix := preload("res://scenes/workshop/ws_fix.gd")

func run() -> void:
	await tour()
	await _no_gear_against_the_clock()
	await _scene_change()
	await _bar_fits()
	print("settings everywhere: %d failures" % failures)

## Walks through every screen and calls on_screen(name, clock) on each. `clock` returns what runs there in
## real time. The pictures (tests/shots/settings_everywhere.gd) take the same walk.
func tour() -> void:
	var none := func(): return null
	await _fresh()
	await goto("hub", {"skip_flow": true})
	await on_screen("map", func(): return scene()._t)
	await goto("office", {"no_intro": true})
	check(gear() == null and find_button("Settings") != null, "the office has its own Settings button, and only that one")
	await goto("booth")
	await settle()
	await on_screen("booth", none)
	_sign_clear_of_the_bar()
	await _shift()
	await goto("workshop")
	await on_screen("workshop", func(): return scene()._t)
	await _bench()
	await goto("notebook")
	await wait(0.4)
	await on_screen("notebook", none)
	for v in ["thrift", "antique", "online"]:
		await _fresh()
		await goto("venue_" + v, {"no_travel": true})
		await settle()
		await on_screen(v, none)
	await _pickup()
	await _estate()
	await _auction()
	await _on_the_map()
	await _society()
	await _riverbank()
	await _hartwells()

func on_screen(name: String, clock: Callable) -> void:
	var g := gear()
	check(g != null, "%s: a gear" % name)
	if g == null:
		return
	var s := scene()
	var at := g.get_global_rect().get_center()
	# 84 x 84 units of it take a tap, all on the screen
	for d in [Vector2(1, 1), Vector2(83, 83)] if g.size.x >= 84.0 else [Vector2(-5, -5), Vector2(77, 77)]:
		check(g._has_point(d) and tree.root.get_visible_rect().has_point(g.global_position + d), "%s: a tap at %s counts" % [name, str(d)])
	var before := _state()
	await tap(at)
	var p := panel()
	check(p != null, "%s: a tap on the gear opens Settings" % name)
	if p == null:
		return
	eq(find_button("Title screen", p) != null, name == "map", "%s: only the map has a way out to the title" % name)
	var words := _words(s)
	var t = clock.call()
	var was := PatinaSettings.music_volume
	var v := 0.3 if was > 0.5 else 0.7
	(p.find_children("*", "HSlider", true, false)[2] as HSlider).value = v
	await wait(1.6)
	eq(clock.call(), t, "%s: its clock stands still" % name)
	eq(_words(s), words, "%s: nothing on it changes" % name)
	eq(_state(), before, "%s: the day is as it was" % name)
	eq(Router.handle_back(), "modal", "%s: Back closes Settings first" % name)
	await wait(0.4)
	check(panel() == null and not tree.paused, "%s: Settings is closed and the screen goes on" % name)
	check(scene() == s and is_instance_valid(g), "%s: still there" % name)
	var cf := ConfigFile.new()
	cf.load(PatinaSettings.PATH)
	check(is_equal_approx(float(cf.get_value("audio", "music", -1.0)), v), "%s: the change is kept" % name)

# ---------------------------------------------------------------------------------- the timed moments
func _shift() -> void:
	var b = scene()
	b.start_shift()
	await wait(0.5)
	await on_screen("booth, sign swinging down", func(): return [GameState.minute, _y_of(b.fx_layer)])
	b.close_early()
	for i in 200:
		if b.mode != "shift":
			break
		await _tap_on()
		await wait(0.05)
	eq(b.mode, "curate", "booth: the shift runs to its end")
	Toast.clear_all(true)
	b.start_shift([str(GameState.customers.keys()[0])])
	await _until(func(): return b._cust != null)
	await on_screen("booth, a customer walking in", func(): return [GameState.minute, b._cust.position])

func _y_of(layer: Node) -> Array:
	return layer.get_children().map(func(c): return c.position if c is Control else null)

func _bench() -> void:
	var s = scene()
	for kind in ["clean", "repair"]:
		for it in GameState.inventory:
			s.select(str(it.uid), false)
			if s.blocked_reason(kind) == "":
				break
		# (a repair would stop at the card that asks how to mend it)
		var g = s.open_game(kind, Fix.better_for(GameState.get_item(s.sel_uid)) if kind == "repair" else "")
		check(g != null, "workshop: a piece to %s" % kind)
		if g == null:
			continue
		await wait(1.4)
		await on_screen("workshop, " + kind, func(): return g.t)
		check(is_instance_valid(g) and s.last_overlay == g, "workshop: the piece is still in your hands")
		g.cancel()
		await wait(0.5)

func _estate() -> void:
	await _fresh()
	GameState.force_open("estate")
	await goto("venue_estate", {"no_travel": true})
	await settle(func(): return scene()._browsing)
	var s = scene()
	s._snatch_t = 1.0
	await on_screen("estate sale, a shopper about to reach", func(): return [s._snatch_t, s._clock_t, s.snatched.size()])

func _auction() -> void:
	await _fresh()
	GameState.force_open("auction")
	await goto("venue_auction", {"no_travel": true})
	await settle(func(): return scene().current_view != null)
	await on_screen("auction, run sheet", func(): return null)
	var s = scene()
	s._bid_current([])
	var bv = s.current_view
	await _until(func(): return bv.bid > 0 and bv.call_stage > 0)
	await on_screen("auction, going once", func(): return [bv.t, bv.bid, bv.leader, bv.call_stage])
	check(s.current_view == bv, "auction: the same lot is up")

## The sales staged on the map have a bar of their own.
func _on_the_map() -> void:
	await _fresh()
	await goto("hub", {"skip_flow": true})
	var layer := CanvasLayer.new()
	layer.layer = 30
	scene().add_child(layer)
	layer.add_child(load("res://scenes/hub/enc_reyes.gd").new())
	await wait(0.1)
	await on_screen("a sale staged on the map", func(): return null)

func _pickup() -> void:
	var s = scene()
	s.start_pickup(s.listings[0])
	await wait(1.2)
	await on_screen("Swapline pickup", func(): return null)

func _society() -> void:
	await _fresh()
	GameState.day = 60
	while not HS.open_day():
		GameState.day += 1
	GameState.minute = 660
	HS.open_now()
	HS.data()["toured"] = true
	await goto("venue_society", {"skip_arrival": true, "no_travel": true})
	await on_screen("Historical Society", func(): return null)

func _riverbank() -> void:
	await _fresh()
	GameState.day = 62
	GameState.minute = 600
	HS.open_now()
	RB.open_now()
	RB.data()["toured"] = true
	while RB.river() != "low":
		GameState.day += 1
	await goto("venue_riverbank", {"skip_arrival": true, "no_travel": true})
	await on_screen("riverbank", func(): return null)

func _hartwells() -> void:
	await _fresh()
	GameState.day = 67
	GameState.money = 16000
	HS.open_now()
	HW.open_now()
	while not HW.sale_on():
		GameState.day += 1
	GameState.minute = 780
	await goto("venue_hartwells", {"skip_arrival": true, "no_travel": true})
	await on_screen("Hartwell's", func(): return null)

# ---------------------------------------------------------------------------- where there's no gear
func _no_gear_against_the_clock() -> void:
	var hall = scene()
	var where := gear().get_global_rect().get_center()
	hall._bid(HW.catalogue(GameState.day)[0])
	await wait(1.0)
	await tap(where)
	check(panel() == null, "Hartwell's: the bidding covers the bar, gear and all")
	await _fresh()
	GameState.force_open("auction")
	await goto("venue_auction", {"no_travel": true})
	await settle(func(): return scene().current_view != null)
	scene().peek_current()
	await wait(0.8)
	check(gear() == null, "auction: no gear while the flashlight's on")

## Leaving takes the panel down with the screen: the next one mustn't stay frozen.
func _scene_change() -> void:
	await goto("workshop")
	gear().open()
	await wait(0.4)
	check(tree.paused, "paused under Settings")
	await goto("hub", {"skip_flow": true})
	check(not tree.paused and panel() == null, "a scene change lets go of the pause")

## The longest names and the widest chips, on the narrowest screen.
## The booth's "Next door" sign and the chips don't cover each other.
func _sign_clear_of_the_bar() -> void:
	var b = scene()
	for ch in [b.top_bar._money_chip, b.top_bar._rent_chip]:
		check(not b.neighbour_sign.get_global_rect().intersects(ch.get_global_rect()), "booth: the sign next door is clear of the chips")

## The widest it gets: rent due tomorrow and six figures of cash.
func _bar_fits() -> void:
	GameState.day = 62
	GameState.money = 128480
	for n in ["Historical Society", "The Riverbank", "Hartwell's", ""]:
		var b := TopBar.new()
		b.title = n
		b.show_back = true
		b.close_note = {"Historical Society": "Closes 3 PM", "The Riverbank": "Light till 6 PM", "Hartwell's": "Desk till 4:30"}.get(n, "")
		var host := Control.new()
		host.size = Vector2(1280, 720)
		tree.root.add_child(host)
		host.add_child(b)
		await frames(4)
		var end := b._rent_chip.position.x + b._rent_chip.size.x
		var row: Control = b._back.get_parent()
		check(row.get_global_rect().position.x + end <= 1280.0 - 13.0, "%s: the chips end on screen (%d)" % [n, end])
		var l := b._title_l
		# (a headless run makes up its line heights, so the height only counts in a window)
		var shown := l.get_line_count() if DisplayServer.get_name() == "headless" else l.get_visible_line_count()
		check(n == "" or (l.get_line_count() <= 2 and shown == l.get_line_count()), "%s: the whole name shows" % n)
		var fs := l.get_theme_font_size("font_size")
		for word in n.split(" ") if l.get_line_count() > 1 else PackedStringArray([n]):
			check(Palette.font_title_bold.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= l.size.x, "%s: '%s' isn't cut" % [n, word])
		print("bar '%s': %d line(s) of %d at size %d, chips end at %d" % [n, l.get_line_count(), l.get_line_height(0), fs, row.get_global_rect().position.x + end])
		host.free()

# --------------------------------------------------------------------------------------------- helpers
func _fresh() -> void:
	GameState.load_preset("midgame")
	GameState.money = 2600
	for b in SD.beats():
		GameState.set_flag("beat_" + str(b.id), true)
	for f in ["ws_intro_done", "office_intro_done", "dot_offer_seen"]:
		GameState.set_flag(f, true)
	GameState.pending_events = []
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false
	Toast.clear_all(true)

## The gear you could tap now.
func gear() -> SettingsGear:
	var found: SettingsGear = null
	for g in tree.root.find_children("*", "SettingsGear", true, false):
		if g.is_visible_in_tree() and (found == null or _layer_of(g) >= _layer_of(found)):
			found = g
	return found

func _layer_of(n: Node) -> int:
	while n != null and not n is CanvasLayer:
		n = n.get_parent()
	return n.layer if n else 0

func panel() -> SettingsPanel:
	for m in tree.get_nodes_in_group("patina_modal"):
		if m is SettingsPanel and not m.is_queued_for_deletion():
			return m
	return null

## The day as it would be saved.
func _state() -> String:
	var d: Dictionary = GameState._to_dict()
	d.erase("saved_at")
	return JSON.stringify(d)

func _words(n: Node) -> Array:
	var out := []
	for c in n.find_children("*", "Control", true, false):
		if "text" in c and c.is_visible_in_tree():
			out.append(str(c.text))
	return out

func _tap_on() -> void:
	if VN._choice.visible:
		VN._choice._on_pick(0)
	elif VN.active:
		VN._advance()
	for m in tree.get_nodes_in_group("patina_modal"):
		if m is PModal and not m._closing:
			m.close(m.dismiss_result)

func _until(ok: Callable) -> void:
	for i in 400:
		if ok.call():
			return
		await wait(0.05)
	check(false, "waited too long in %s" % str(scene().name))

## Past whatever is said on arrival.
func settle(ready := Callable()) -> void:
	await wait(1.0)
	var quiet := 0
	for i in 400:
		if VN.active or not tree.get_nodes_in_group("patina_modal").is_empty() or (ready.is_valid() and not ready.call()):
			quiet = 0
			_tap_on()
		else:
			quiet += 1
			if quiet > 12:
				break
		await wait(0.05)
	Toast.clear_all(true)
	await wait(0.3)

## Headless there's no window to click in, so the tap goes straight to the game.
func tap(pos: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = pos
		e.global_position = pos
		tree.root.push_input(e, true)
		await tree.process_frame
	await tree.process_frame
