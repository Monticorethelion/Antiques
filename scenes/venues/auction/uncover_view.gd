extends Control
## The uncover phase (P5): the unit you won, door up, lights on, and a wall of stuff: boxes stacked two or
## three high, tarps over lumps, sheets over furniture, a sheeted dresser, tubs and bags, with the big
## leftovers leaning on the back wall. Nothing worth anything is out in the open.
## You dig in LAYERS: only what's on top / in front can be opened; clearing it frees what sits behind or
## under it. Big units have a back half ("Dig deeper"). Every find pops out of its container with a gut-value
## tag and flies into the FOUND tray; a real treasure gets the slow-motion moment (light rays, a value counter
## ticking up, Gus or Vivian reacting). Then LOAD THE TRUCK: capacity forces keep-or-dump choices (or pay for
## Walt's trailer).
##   setup(unit, price, vivian_here := false)   then await finished
##   -> {kept:[inst], dumped:[inst], cost:int, minutes:int, gut:{uid:int}}

signal finished(result: Dictionary)
signal _spot_free             # a treasure's moment is over

const PileObject := preload("res://scenes/venues/auction/pile_object.gd")
const AData := preload("res://scenes/venues/auction/auction_data.gd")
const PileBackdrop := preload("res://scenes/venues/auction/pile_backdrop.gd")
const Bubble := preload("res://scenes/venues/auction/bubble.gd")

const TRAILER_FEE := 35
const GUS_TREASURE := ["Well, butter my biscuit! Folks, come look at this!", "Now THAT is why we pay the rent on hope.",
	"Hoo! Somebody's gonna regret missin' those payments.", "Told ya. Every unit's somebody's secret."]
const VIV_TREASURE := ["...That should have been mine.", "Hm. Beginner's luck has a very particular smell.",
	"Don't get used to it, darling."]
const GUS_STANDOUT := ["Folks, gather round! That one piece just paid the whole %s, and the rest of the unit's gravy!",
	"Hoo-ee! You paid %s for the lot, and THAT alone covers it. Somebody write this down!",
	"Stop the truck! That right there is worth more than the %s you bid. I love this job."]
const VIV_STANDOUT := ["...I let that unit go. I will be thinking about that all week.", "Enjoy it, darling. Lightning rarely strikes twice.",
	"Hm. I should have trusted the glint."]
const GUS_DEEPER := ["Keep diggin'! The back half's where folks hide the good stuff.", "Don't stop now. Front's just the crust, friend.",
	"More behind it! There always is."]

var unit: Dictionary = {}
var price := 0
var vivian_here := false
var gut: Dictionary = {}           # uid -> gut value
var junked: Dictionary = {}        # uid -> true when marked as junk
var objs: Array = []
var wave := 0
var waves := 1
var found: Array = []
var found_val := 0
var opened_n := 0
var _shown_found := 0.0
var _pending := 0
var _slowmo := false
var _busy := false
var _done := false
var _pile: Control
var _fx: Control
var _hud: Control
var _fly: Control
var _dimmer: ColorRect
var _tray_grid: GridContainer
var _tray_scroll: ScrollContainer
var _tray_title: Label
var _rest_btn: BrassButton
var _deep_btn: BrassButton
var _load_btn: BrassButton
var _bubble
var _face: Control
var _floats: Array = []            # {pos, text, t, col}
var _bursts: Array = []
var _hint_text := ""
var _hint_a := 0.0
var _hint_warn_t := 0.0
var _t := 0.0
var _spot: Dictionary = {}         # slow-mo state {inst, art, val, shown, a}
var _load_panel: Control
var _bg: RoomArt

func setup(u: Dictionary, paid: int, viv := false) -> void:
	unit = u
	price = paid
	vivian_here = viv
	waves = int(u.get("waves", 1))
	for it in unit.items:
		gut[str(it.uid)] = AData.gut_value(it)
		if AData.is_junk(it):
			junked[str(it.uid)] = true

func _insts(ob: Dictionary) -> Array:
	var out: Array = []
	for i in ob.get("items", []):
		out.append(unit.items[int(i)])
	return out

func _ready() -> void:
	ScreenFit.centre(self, true)
	add_to_group("chat_quiet")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg = RoomArt.make("res://art/backgrounds/storage_unit.svg", 500.0)   # 500: the foot of the back wall
	add_child(_bg)
	_pile = Control.new()
	_pile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pile)
	var bd := PileBackdrop.new()
	bd.unit = unit
	_pile.add_child(bd)
	var list: Array = unit.objects.duplicate()
	# back half first (drawn behind), then back row to front row, bottom of a stack before its top
	list.sort_custom(func(a, b): return -int(a.wave) * 100 + int(a.row) * 10 + int(a.tier) < -int(b.wave) * 100 + int(b.row) * 10 + int(b.tier))
	for o in list:
		var p = PileObject.new()
		p.setup(o, _insts(o), true)
		p.opened.connect(_on_opened)
		p.blocked_tap.connect(_on_blocked_tap)
		p.note.connect(_on_note)
		_pile.add_child(p)
		objs.append(p)
		if int(o.wave) > 0:
			p.visible = false
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx = Control.new()
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	add_child(_hud)
	_build_tray()
	_rest_btn = BrassButton.make("Rip through this layer", "wood", 300, 70)
	_rest_btn.icon_name = "sparkle"
	_rest_btn.font_size = 20
	_rest_btn.position = Vector2(20, 636)
	_rest_btn.pressed.connect(open_all)
	add_child(_rest_btn)
	_deep_btn = BrassButton.make("Dig deeper", "teal", 260, 76)
	_deep_btn.icon_name = "search"
	_deep_btn.position = Vector2(418, 520)
	_deep_btn.pressed.connect(dig_deeper)
	_deep_btn.visible = false
	add_child(_deep_btn)
	_load_btn = BrassButton.make("Load the truck", "teal", 260, 70)
	_load_btn.icon_name = "bag"
	_load_btn.position = Vector2(1006, 636)
	_load_btn.pressed.connect(open_load)
	_load_btn.visible = false
	add_child(_load_btn)
	_dimmer = ColorRect.new()
	_dimmer.color = Color(0.05, 0.035, 0.03, 0.0)
	_dimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dimmer)
	_fly = Control.new()
	_fly.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fly.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fly.draw.connect(_draw_spot)
	add_child(_fly)
	_face = Control.new()
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.position = Vector2(24, 508)
	_face.size = Vector2(120, 120)
	_face.visible = false
	add_child(_face)
	_bubble = Bubble.new()
	_bubble.max_w = 380
	_bubble.font_size = 20
	_bubble.speed = 90.0
	add_child(_bubble)
	_fill_screen()
	get_viewport().size_changed.connect(_fill_screen)
	_refresh_blocked(false)
	_hint("Start on top and up front. Tap a box, a tarp, a bag to open it.")

## The unit and the slow-motion dimmer reach every edge of the screen; the pile and the tray keep their places.
func _fill_screen() -> void:
	var w := ScreenFit.whole(self)
	for c in [_bg, _dimmer]:
		c.set_anchors_preset(Control.PRESET_TOP_LEFT)
		c.position = w.position
		c.size = w.size

func _process(delta: float) -> void:
	_t = PatinaSettings.loop_time(_t + delta)
	var kv := float(keeper_val())
	_shown_found = move_toward(_shown_found, kv, maxf(1.0, absf(kv - _shown_found)) * delta * 4.0)
	if _hint_warn_t > 0.0:
		# a "can't reach it" warning is momentary: it fades right out instead of lingering
		_hint_warn_t -= delta
		if _hint_warn_t <= 0.0:
			_hint_a = 0.0
	elif _hint_a > 0.0 and not _slowmo:
		_hint_a = move_toward(_hint_a, 0.35, delta * 0.12)
	var keep: Array = []
	for b in _bursts:
		b.t += delta
		if b.t < 1.0:
			keep.append(b)
	_bursts = keep
	var kf: Array = []
	for f in _floats:
		f.t += delta
		if f.t < float(f.get("life", 1.8)):
			kf.append(f)
	_floats = kf
	_fx.queue_redraw()
	_hud.queue_redraw()
	if not _spot.is_empty():
		_fly.queue_redraw()

func _hint(t: String, warn := false) -> void:
	_hint_text = t
	_hint_a = 1.0
	_hint_warn_t = 2.2 if warn else 0.0

# ------------------------------------------------------------------------------------------- layers
func _live(p) -> bool:
	return p.state != "cleared" and int(p.o.wave) == wave

func _covers(a, b) -> bool:
	var ra: Rect2 = a.grect()
	var rb: Rect2 = b.grect()
	var ox := minf(ra.end.x, rb.end.x) - maxf(ra.position.x, rb.position.x)
	if ox < rb.size.x * 0.3:
		return false
	return rb.end.y > ra.position.y + 10.0

func blockers_of(b) -> Array:
	var out: Array = []
	for a in objs:
		if a == b or not _live(a):
			continue
		if int(a.o.stack_on) == b.ci():
			out.append(a)
		elif int(a.o.row) > int(b.o.row) and _covers(a, b):
			out.append(a)
	return out

func _refresh_blocked(animate := true) -> void:
	for b in objs:
		if not _live(b):
			continue
		b.set_blocked(not blockers_of(b).is_empty(), animate)

func free_objects() -> Array:
	var out: Array = []
	for p in objs:
		if _live(p) and not p.blocked and p.state in ["closed", "drawers"]:
			out.append(p)
	out.sort_custom(func(a, b): return int(a.o.row) * 10 + int(a.o.tier) > int(b.o.row) * 10 + int(b.o.tier))
	return out

func left_in_wave() -> int:
	var n := 0
	for p in objs:
		if _live(p):
			n += 1
	return n

func _after_change() -> void:
	await get_tree().create_timer(0.42).timeout
	if not is_instance_valid(self):
		return
	_refresh_blocked(true)
	if left_in_wave() == 0 and _pending == 0:
		if wave + 1 < waves:
			_deep_btn.visible = true
			_deep_btn.bump()
			_rest_btn.visible = false
			_hint("That's the front cleared. There's a whole back half behind it!")
		elif not _load_btn.visible:
			_rest_btn.visible = false
			_load_btn.visible = true
			_load_btn.bump()
			_hint("Floor's clear! Tap a find in the tray to look closer, then load the truck.")

func dig_deeper() -> void:
	if _busy or wave + 1 >= waves:
		return
	_deep_btn.visible = false
	wave += 1
	PSfx.play("whoosh", 0.6, -2.0)
	_bursts.append({"at": Vector2(548, 520), "t": 0.0, "parts": _dust_parts(40, 260.0), "gold": false})
	var k := 0
	for p in objs:
		if int(p.o.wave) != wave:
			continue
		p.visible = true
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		p.modulate.a = 0.0
		var y0: float = p.position.y
		p.position.y = y0 - 26.0
		var tw := create_tween()
		tw.tween_interval(0.04 * k)
		tw.tween_property(p, "modulate:a", 1.0, 0.3)
		tw.parallel().tween_property(p, "position:y", y0, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		k += 1
	_refresh_blocked(false)
	_rest_btn.visible = true
	_say("gus", GUS_DEEPER[(opened_n + wave) % GUS_DEEPER.size()], 3.0)
	_hint("Layer %d of %d: the back of the unit." % [wave + 1, waves])

# ------------------------------------------------------------------------------------------- events
func _on_note(p, text: String) -> void:
	_floats.append({"pos": p.position + Vector2(p.size.x * 0.5, 0), "text": text, "t": 0.0, "col": Palette.PAPER_LIGHT, "life": 2.4, "hand": true})

func _on_blocked_tap(p) -> void:
	for a in blockers_of(p):
		a.wiggle()
	var under := false
	for a in blockers_of(p):
		if int(a.o.stack_on) == p.ci():
			under = true
	_hint("There's a box stacked on it. Top one first." if under else "Can't reach it yet. Clear what's in front first.", true)
	PSfx.play("error", 1.2, -12.0)

func _on_opened(p, insts: Array) -> void:
	opened_n += 1
	if p.kind != "dresser" or p.drawer_i >= p.drawers:
		_after_change()
	if insts.is_empty():
		return
	_pending += insts.size()
	var rr: Rect2 = p.reveal_rect()
	for k in insts.size():
		_reveal(insts[k], rr, k, insts.size())
		await get_tree().create_timer(0.22).timeout

func _reveal(inst: Dictionary, rr: Rect2, k: int, n: int) -> void:
	var uid := str(inst.uid)
	var g := int(gut.get(uid, 0))
	var mv := ItemDB.market_value(inst)
	var treasure := int(ItemDB.get_def(str(inst.id)).get("rarity", 1)) >= 4 or mv >= 250 or bool(inst.get("standout", false))
	var art := ItemDB.make_art(inst, 256)
	art.custom_minimum_size = Vector2.ZERO
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var px := rr.size.x
	var start := rr.position + Vector2((k - (n - 1) * 0.5) * px * 0.45, 0)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.position = start
	art.pivot_offset = Vector2(px, px) * 0.5
	_fly.add_child(art)
	art.size = Vector2(px, px)
	var cell := _add_cell(inst)
	if treasure:
		await _spotlight(inst, art)
	else:
		art.scale = Vector2(0.4, 0.4)
		art.modulate.a = 0.0
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(art, "modulate:a", 1.0, 0.12)
		tw.tween_property(art, "scale", Vector2(1.12, 1.12), 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(art, "position:y", start.y - 44.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		var good := g >= 80
		PSfx.play("pop", 0.9 + randf() * 0.25, -4.0)
		if good:
			PSfx.play("chime", 1.3, -8.0)
		_bursts.append({"at": rr.get_center(), "t": 0.0, "parts": _dust_parts(16, 120.0), "gold": good})
		var junk := junked.has(uid)
		_floats.append({"pos": rr.get_center() + Vector2(0, -px * 0.75), "text": "junk" if junk else "~" + Palette.money_str(g),
			"t": 0.0, "col": Color("#c9c2b4") if junk else (Palette.GLOW if good else Palette.MANILA), "life": 1.5})
		await tw.finished
		await get_tree().create_timer(0.35).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	# fly into the tray
	await get_tree().process_frame
	_tray_scroll.scroll_vertical = int(_tray_scroll.get_v_scroll_bar().max_value)
	await get_tree().process_frame
	var target: Vector2 = cell.global_position - global_position + Vector2(5, 4)
	var sr := Rect2(_tray_scroll.global_position - global_position, _tray_scroll.size)
	target.y = clampf(target.y, sr.position.y, sr.end.y - 64.0)
	var tw2 := create_tween()
	tw2.set_parallel(true)
	art.scale = Vector2.ONE
	tw2.tween_property(art, "position", target, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw2.tween_property(art, "size", Vector2(64, 64), 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw2.finished
	art.queue_free()
	cell.modulate.a = 1.0
	PSfx.play("blip", 1.6, -12.0)
	found.append(inst)
	found_val += g
	_tray_title.text = "FOUND · %d" % found.size()
	_pending -= 1
	if _pending == 0:
		_after_change()

## The slow-motion moment for a real treasure.
## One at a time: the next waits, out of sight, until the light is free.
func _spotlight(inst: Dictionary, art: TextureRect) -> void:
	art.visible = false
	while _slowmo:
		await _spot_free
	art.visible = true
	_slowmo = true
	var g := int(gut.get(str(inst.uid), 0))
	_spot = {"inst": inst, "val": g, "shown": 0.0, "a": 0.0, "t": 0.0}
	var center := Vector2(500, 330)
	var big := 300.0
	PSfx.play("chime", 0.8, 0.0)
	var tw := create_tween()
	tw.set_parallel(true)
	if PatinaSettings.less_motion:
		# it fades in under the light instead of growing toward you
		art.size = Vector2(big, big)
		art.position = center - art.size * 0.5
		art.modulate.a = 0.0
		tw.tween_property(art, "modulate:a", 1.0, 0.6)
	tw.tween_property(_dimmer, "color:a", 0.74, 0.6)
	tw.tween_method(func(v): _spot.a = v, 0.0, 1.0, 0.8)
	tw.tween_property(art, "position", center - Vector2(big, big) * 0.5, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(art, "size", Vector2(big, big), 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	# the tally ticks up
	var tw2 := create_tween()
	tw2.tween_method(func(v): _spot.shown = v, 0.0, float(g), 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for i in 8:
		PSfx.play("blip", 1.2 + i * 0.08, -10.0)
		await get_tree().create_timer(0.14).timeout
	if tw2.is_running():
		await tw2.finished
	_spot.shown = float(g)
	PSfx.play("coin", 1.0, -2.0)
	if bool(inst.get("standout", false)) and g > 0:
		# the standout: one piece worth more than the whole unit went for. Gus makes a show of it,
		# and whoever was bidding against you hears about it.
		_say("gus", GUS_STANDOUT[opened_n % GUS_STANDOUT.size()] % Palette.money_str(price), 3.4, "surprised")
		await get_tree().create_timer(3.2).timeout
		if not is_instance_valid(self):
			return
		if vivian_here:
			_say("vivian", VIV_STANDOUT[opened_n % VIV_STANDOUT.size()], 3.0, "annoyed")
			await get_tree().create_timer(2.8).timeout
	else:
		var who := "vivian" if vivian_here and (opened_n % 2 == 1) else "gus"
		var lines: Array = VIV_TREASURE if who == "vivian" else GUS_TREASURE
		_say(who, str(lines[opened_n % lines.size()]), 3.2, "annoyed" if who == "vivian" else "surprised")
		await get_tree().create_timer(2.8).timeout
	if not is_instance_valid(self):
		return
	var tw3 := create_tween()
	tw3.set_parallel(true)
	tw3.tween_property(_dimmer, "color:a", 0.0, 0.4)
	tw3.tween_method(func(v): _spot.a = v, 1.0, 0.0, 0.4)
	tw3.tween_property(art, "size", Vector2(150, 150), 0.4)
	tw3.tween_property(art, "position", center - Vector2(75, 75), 0.4)
	await tw3.finished
	_spot = {}
	_slowmo = false
	_fly.queue_redraw()
	_spot_free.emit()

func _say(who: String, text: String, secs: float, expr := "smile") -> void:
	for c in _face.get_children():
		c.queue_free()
	_face.add_child(_medallion(who, expr, 112))
	_face.visible = true
	_face.modulate.a = 1.0
	_face.scale = Vector2(0.6, 0.6)
	_face.pivot_offset = Vector2(56, 56)
	var tw := create_tween()
	tw.tween_property(_face, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(secs + 1.0)
	tw.tween_property(_face, "modulate:a", 0.0, 0.3)
	_bubble.say(text, Vector2(134, 526), secs, "down_left", Palette.cast_color(who))

func _medallion(id: String, expr: String, d: float) -> Control:
	var m := Control.new()
	m.size = Vector2(d, d)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var col := Palette.cast_color(id)
	m.draw.connect(func(): m.draw_circle(Vector2(d, d) * 0.5, d * 0.5, col.lightened(0.35)))
	var p := "res://art/characters/%s/%s.svg" % [id, expr]
	if not ResourceLoader.exists(p):
		p = "res://art/characters/%s/neutral.svg" % id
	var tr := TextureRect.new()
	tr.texture = PersonArt.face(id, load(p))
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.size = Vector2(d, d)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(tr)
	var holder := Control.new()
	holder.size = Vector2(d, d)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(m)
	var ring := Control.new()
	ring.size = Vector2(d, d)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.draw.connect(func():
		ring.draw_arc(Vector2(d, d) * 0.5, d * 0.5 - 2, 0, TAU, 40, Palette.BRASS, 5.0, true)
		ring.draw_arc(Vector2(d, d) * 0.5, d * 0.5, 0, TAU, 40, Palette.INK, 2.0, true))
	holder.add_child(ring)
	return holder

func _dust_parts(n: int, spread: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_t * 1000.0) + n
	var parts: Array = []
	for i in n:
		var a := rng.randf() * TAU
		parts.append([Vector2(cos(a), sin(a) * 0.55) * rng.randf_range(spread * 0.3, spread), rng.randf_range(3, 9)])
	return parts

## Open everything reachable in this layer, top/front first, until the layer is empty.
func open_all() -> void:
	if _busy:
		return
	_busy = true
	_rest_btn.disabled = true
	var guard := 0
	while is_instance_valid(self) and guard < 120:
		guard += 1
		var fr := free_objects()
		if fr.is_empty():
			if left_in_wave() == 0 or _pending == 0:
				await get_tree().create_timer(0.5).timeout
				_refresh_blocked(true)
				if free_objects().is_empty():
					break
			else:
				await get_tree().create_timer(0.15).timeout
			continue
		var p = fr[0]
		await p.open()
		while _slowmo:
			await get_tree().create_timer(0.1).timeout
		await get_tree().create_timer(0.16).timeout
	while _pending > 0 and is_instance_valid(self):
		await get_tree().create_timer(0.1).timeout
	_busy = false
	_rest_btn.disabled = false

# ------------------------------------------------------------------------------------------- tray
func _build_tray() -> void:
	var tp := PaperPanel.new()
	tp.look = "plain"
	tp.padding = 10
	tp.seed = 14
	tp.position = Vector2(1008, 262)
	tp.custom_minimum_size = Vector2(258, 362)
	tp.size = tp.custom_minimum_size
	add_child(tp)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	tp.add_child(v)
	_tray_title = Palette.label("FOUND · 0", Palette.font_ui_black, 16, Palette.ink(Palette.TEAL))
	v.add_child(_tray_title)
	_tray_scroll = ScrollContainer.new()
	_tray_scroll.custom_minimum_size = Vector2(238, 312)
	_tray_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_tray_scroll)
	_tray_grid = GridContainer.new()
	_tray_grid.columns = 3
	_tray_grid.add_theme_constant_override("h_separation", 4)
	_tray_grid.add_theme_constant_override("v_separation", 4)
	_tray_scroll.add_child(_tray_grid)
	preload("res://ui/scroll_fade.gd").on(_tray_scroll)

func _add_cell(inst: Dictionary) -> Control:
	var uid := str(inst.uid)
	var c := Control.new()
	c.custom_minimum_size = Vector2(74, 92)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.modulate.a = 0.0
	var a := ItemDB.make_art(inst, 128)
	a.custom_minimum_size = Vector2.ZERO
	a.position = Vector2(5, 4)
	a.size = Vector2(64, 64)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(a)
	a.set_deferred("size", Vector2(64, 64))
	c.draw.connect(func():
		var j := junked.has(uid)
		var mv := ItemDB.market_value(inst)
		var tre := int(ItemDB.get_def(str(inst.id)).get("rarity", 1)) >= 4 or mv >= 250
		Palette.draw_round_rect(c, Rect2(1, 1, 72, 90), 8, Color(Palette.GLOW, 0.35) if tre else Color(Palette.PAPER_DARK, 0.55), Palette.BRASS if tre else Color(Palette.INK, 0.25), 2 if tre else 1)
		var txt := "junk" if j else "~" + Palette.money_str(int(gut.get(uid, 0)))
		var fs := 17
		var w := Palette.font_hand.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(Palette.font_hand, Vector2(37 - w * 0.5, 86), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.INK_SOFT if j else Palette.ink(Palette.MONEY))
		if j:
			c.draw_line(Vector2(10, 10), Vector2(64, 64), Color(Palette.DANGER, 0.5), 3.0))
	c.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			_inspect(inst, c))
	_tray_grid.add_child(c)
	return c

func _inspect(inst: Dictionary, cell: Control) -> void:
	if _done or _slowmo:
		return
	var uid := str(inst.uid)
	var is_j := junked.has(uid)
	var acts: Array = ["Keep it", "Un-junk"] if is_j else ["Keep it", "Junk it"]
	GameState.specialist_peek(inst)
	var act: String = await ItemCard.present(inst.duplicate(), {"title": "Unit %s · gut says ~%s" % [unit.label, Palette.money_str(int(gut.get(uid, 0)))],
		"actions": acts, "show_price": false})
	if act == "Junk it":
		junked[uid] = true
	elif act == "Un-junk":
		junked.erase(uid)
	if is_instance_valid(cell):
		cell.queue_redraw()

# ------------------------------------------------------------------------------------------- load the truck
func open_load() -> void:
	if _done or _load_panel:
		return
	_load_panel = LoadPanel.new()
	_load_panel.view = self
	add_child(_load_panel)

func finish_load(truck: Array, trailer: bool) -> void:
	if _done:
		return
	_done = true
	var kept: Array = []
	var dumped: Array = []
	for it in unit.items:
		if truck.has(str(it.uid)):
			kept.append(it)
		else:
			dumped.append(it)
	var cost := (TRAILER_FEE if trailer else 0) + (dump_fee(dumped.size()) if not dumped.is_empty() else 0)
	var minutes := 15 + objs.size() * 2 + (15 if not dumped.is_empty() else 0) + (20 if trailer else 0)
	finished.emit({"kept": kept, "dumped": dumped, "cost": cost, "minutes": minutes, "gut": gut})

## Gut value of the finds so far that are going in the truck (junk-stamped ones are left out).
func keeper_val() -> int:
	var v := 0
	for it in found:
		if not junked.has(str(it.uid)):
			v += int(gut.get(str(it.uid), 0))
	return v

## What dumping the junk found so far would cost.
func dump_fee_so_far() -> int:
	var n := 0
	for it in found:
		if junked.has(str(it.uid)):
			n += 1
	return dump_fee(n) if n > 0 else 0

func dump_fee(n: int) -> int:
	return maxi(5, n * 2)

## Every item's load: s 1, m 2, l 5.
func load_sum(uids: Array) -> int:
	var n := 0
	for it in unit.items:
		if uids.has(str(it.uid)):
			n += AData.load_of(it)
	return n

# ------------------------------------------------------------------------------------------- drawing
func _draw_fx() -> void:
	for b in _bursts:
		var k := float(b.t)
		for pr in b.parts:
			var p: Vector2 = b.at + pr[0] * (1.0 - pow(1.0 - k, 2.0)) * 0.9 + Vector2(0, 40 * k * k)
			var col := Color(1.0, 0.86, 0.45, 0.8 * (1.0 - k)) if b.gold else Color(0.86, 0.8, 0.7, 0.5 * (1.0 - k))
			_fx.draw_circle(p, float(pr[1]) * (1.0 - k * 0.5), col)
	for f in _floats:
		var k := float(f.t)
		var life := float(f.get("life", 1.8))
		var a := clampf(minf(k * 6.0, (life - k) * 3.0), 0.0, 1.0)
		var hand := bool(f.get("hand", false))
		var fs := 19 if hand else 20
		var txt: String = f.text
		var font: Font = Palette.font_hand
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 24
		var pos: Vector2 = f.pos + Vector2(0, -k * 18.0)
		pos.x = clampf(pos.x, w * 0.5 + 8, 996 - w * 0.5)
		pos.y = maxf(pos.y, 150.0)
		var r := Rect2(pos.x - w * 0.5, pos.y - 30, w, 30)
		_fx.draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.3 * a))
		_fx.draw_rect(r, Color(f.col, a))
		_fx.draw_rect(r, Color(Palette.INK, a), false, 1.5)
		_fx.draw_string(font, r.position + Vector2(12, 22), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Palette.INK, a))

func _draw_spot() -> void:
	if _spot.is_empty():
		return
	var a := float(_spot.a)
	var c := Vector2(500, 330)
	var n := 18
	for i in n:
		var ang := _t * 0.35 + TAU * i / n
		var r1 := 420.0
		var pts := PackedVector2Array([c, c + Vector2(cos(ang - 0.07), sin(ang - 0.07)) * r1, c + Vector2(cos(ang + 0.07), sin(ang + 0.07)) * r1])
		_fly.draw_colored_polygon(pts, Color(1.0, 0.85, 0.45, 0.13 * a))
	Palette.draw_glow(_fly, c, 230, Color(1.0, 0.86, 0.5, 0.4 * a), 8)
	# caption card under the item
	var inst: Dictionary = _spot.inst
	var def := ItemDB.get_def(str(inst.id))
	var r := Rect2(c.x - 250, c.y + 168, 500, 120)
	Palette.draw_paper(_fly, r, 61, Color(Palette.PAPER_LIGHT, a), {"amp": 2.5, "shadow": a, "alpha": a})
	Palette.draw_round_rect(_fly, r.grow(-6), 6, Color(0, 0, 0, 0), Color(Palette.BRASS, a), 3)
	var cap := "TREASURE  ·  " + str(def.get("era", ""))
	var cw := Palette.font_ui_black.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	_fly.draw_string(Palette.font_ui_black, Vector2(c.x - cw * 0.5, r.position.y + 28), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Palette.ink(Palette.BRASS_DARK), a))
	var nm := ItemDB.display_name(inst)
	var nfs := 30
	while nfs > 18 and Palette.font_title_bold.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > 300:
		nfs -= 1
	_fly.draw_string(Palette.font_title_bold, Vector2(r.position.x + 22, r.position.y + 70), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, Color(Palette.INK, a))
	var stars := int(def.get("rarity", 1))
	for i in 5:
		PIcons.draw(_fly, "star", Vector2(r.position.x + 32 + i * 22, r.position.y + 96), 18, Color(Palette.BRASS if i < stars else Color(Palette.INK, 0.18), a))
	var v := "~" + Palette.money_str(int(_spot.shown))
	var vw := Palette.font_title_bold.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	_fly.draw_string(Palette.font_title_bold, Vector2(r.end.x - vw - 22, r.position.y + 96), v, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(Palette.ink(Palette.MONEY), a))

func _draw_hud() -> void:
	# tally card, top right
	var r := Rect2(1008, 94, 258, 162)
	Palette.draw_paper(_hud, r, 12, Palette.PAPER, {"amp": 2.0, "shadow": 1.0})
	var x := r.position.x + 16
	var rx := r.end.x - 16
	var y := r.position.y + 26
	_hud.draw_string(Palette.font_ui_black, Vector2(x, y), "UNIT %s · TALLY" % unit.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.ink(Palette.ROSE))
	# the same sums the haul summary uses: keepers only (junk goes to the dump), and the dump fee
	# counts against you, so the NET here is the NET you'll see when you drive off
	y += 22
	_hud.draw_string(Palette.font_ui_bold, Vector2(x, y), "You paid", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
	_rtext(Palette.money_str(price), rx, y, Palette.font_ui_black, 17, Palette.INK)
	y += 21
	_hud.draw_string(Palette.font_ui_bold, Vector2(x, y), "Keepers (gut)", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
	_rtext("~" + Palette.money_str(int(_shown_found)), rx, y, Palette.font_ui_black, 17, Palette.MONEY.darkened(0.1))
	var fee := dump_fee_so_far()
	y += 21
	_hud.draw_string(Palette.font_ui_bold, Vector2(x, y), "Dump fee", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
	_rtext(("−" + Palette.money_str(fee)) if fee > 0 else "$0", rx, y, Palette.font_ui_black, 17, Palette.DANGER if fee > 0 else Palette.INK_SOFT)
	y += 9
	_hud.draw_line(Vector2(x, y), Vector2(rx, y), Color(Palette.BRASS_DARK, 0.6), 1.5)
	y += 25
	var net := int(_shown_found) - price - fee
	var net_s := ("+" if net >= 0 else "−") + Palette.money_str(absi(net))
	_hud.draw_string(Palette.font_ui_black, Vector2(x, y), "NET", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
	_rtext(net_s, rx, y + 2, Palette.font_title_bold, 26, Palette.MONEY.darkened(0.15) if net >= 0 else Palette.DANGER)
	y += 23
	var load_n := 0
	for it in found:
		if not junked.has(str(it.uid)):
			load_n += AData.load_of(it)
	var cap := AData.truck_cap()
	_hud.draw_string(Palette.font_ui_bold, Vector2(x, y), "Truck load (keepers)", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
	_rtext("%d/%d" % [load_n, cap], rx, y, Palette.font_ui_black, 15, Palette.DANGER if load_n > cap else Palette.INK)
	# layer card, top left
	var lr := Rect2(16, 94, 300, 64)
	Palette.draw_paper(_hud, lr, 5, Palette.PAPER, {"amp": 2.0, "shadow": 1.0})
	var lt := "LAYER %d OF %d" % [wave + 1, waves] if waves > 1 else "THE PILE"
	_hud.draw_string(Palette.font_ui_black, lr.position + Vector2(16, 26), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
	var left := left_in_wave()
	var tot := 0
	for p in objs:
		if int(p.o.wave) == wave:
			tot += 1
	var ls := "%d thing%s left to open" % [left, "" if left == 1 else "s"] if left > 0 else "All clear!"
	_hud.draw_string(Palette.font_ui_bold, lr.position + Vector2(16, 50), ls, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.INK)
	var bar := Rect2(lr.position + Vector2(190, 15), Vector2(94, 12))
	Palette.draw_round_rect(_hud, bar, 6, Palette.PAPER_DARK, Palette.INK, 1)
	var frac := 1.0 - float(left) / maxf(1.0, float(tot))
	if frac > 0.0:
		Palette.draw_round_rect(_hud, Rect2(bar.position, Vector2(maxf(12.0, bar.size.x * frac), bar.size.y)), 6, Palette.TEAL)
	# hint strip
	if _hint_a > 0.01 and not _slowmo and _load_panel == null:
		var fs := 18
		var w := Palette.font_ui_bold.get_string_size(_hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 40
		var hr := Rect2(548 - w * 0.5, 168, w, 40)
		hr.position.x = clampf(hr.position.x, 330, 1000 - w)
		Palette.draw_round_rect(_hud, hr, 20, Color(Palette.NIGHT, 0.8 * _hint_a))
		_hud.draw_string(Palette.font_ui_bold, hr.position + Vector2(20, 27), _hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Palette.PAPER, _hint_a))

func _rtext(s: String, right: float, y: float, f: Font, fs: int, col: Color) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_hud.draw_string(f, Vector2(right - w, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

# ------------------------------------------------------------------------------------------- load panel
## Every find as a card you tap to put in the truck or leave for the dump. The truck has a capacity
## (big_truck perk: more); over it, you either leave things behind or pay for Walt's trailer.
class LoadPanel extends Control:
	const AD := preload("res://scenes/venues/auction/auction_data.gd")
	const FEE := 35
	var view
	var truck: Array = []          # uids going home
	var trailer := false
	var _cards: Dictionary = {}
	var _meter: Control
	var _status: RichTextLabel
	var _go: BrassButton
	var _trail_btn: BrassButton

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		for it in view.unit.items:
			if not view.junked.has(str(it.uid)):
				truck.append(str(it.uid))
		var dim := ColorRect.new()
		dim.color = Color(Palette.NIGHT, 0.55)
		add_child(dim)
		var fill := func():
			var w := ScreenFit.whole(view)
			dim.position = w.position
			dim.size = w.size
		fill.call()
		get_viewport().size_changed.connect(fill)
		var card := PaperPanel.new()
		card.look = "card"
		card.padding = 20
		card.seed = 33
		card.position = Vector2(46, 96)
		card.custom_minimum_size = Vector2(1188, 612)
		card.size = card.custom_minimum_size
		add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		card.add_child(v)
		var hdr := HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 18)
		v.add_child(hdr)
		var tcol := VBoxContainer.new()
		tcol.add_theme_constant_override("separation", -2)
		hdr.add_child(tcol)
		tcol.add_child(Palette.label("UNIT %s · %d FINDS" % [view.unit.label, view.unit.items.size()], Palette.font_ui_black, 16, Palette.ink(Palette.ROSE)))
		tcol.add_child(Palette.label("Load the truck", Palette.font_title_bold, 34, Palette.INK))
		tcol.add_child(Palette.label("Tap a card: truck or dump pile.", Palette.font_ui_semibold, 16, Palette.INK_SOFT))
		_meter = Control.new()
		_meter.custom_minimum_size = Vector2(560, 96)
		_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_meter.draw.connect(_draw_meter)
		hdr.add_child(_meter)
		var sc := ScrollContainer.new()
		sc.custom_minimum_size = Vector2(1140, 364)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		v.add_child(sc)
		var grid := GridContainer.new()
		grid.columns = 7
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		sc.add_child(grid)
		preload("res://ui/scroll_fade.gd").on(sc)
		var sorted: Array = view.unit.items.duplicate()
		sorted.sort_custom(func(a, b): return int(view.gut.get(str(a.uid), 0)) > int(view.gut.get(str(b.uid), 0)))
		for it in sorted:
			grid.add_child(_card(it))
		var foot := HBoxContainer.new()
		foot.add_theme_constant_override("separation", 14)
		v.add_child(foot)
		_status = RichTextLabel.new()
		_status.bbcode_enabled = true
		_status.fit_content = true
		_status.scroll_active = false
		_status.custom_minimum_size = Vector2(500, 0)
		_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_status.add_theme_font_override("normal_font", Palette.font_ui_semibold)
		_status.add_theme_font_override("bold_font", Palette.font_ui_black)
		_status.add_theme_font_size_override("normal_font_size", 17)
		_status.add_theme_font_size_override("bold_font_size", 17)
		_status.add_theme_color_override("default_color", Palette.INK)
		_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
		foot.add_child(_status)
		_trail_btn = BrassButton.make("Walt's trailer +$%d" % FEE, "paper", 270, 72)
		_trail_btn.font_size = 19
		_trail_btn.pressed.connect(func():
			trailer = not trailer
			_refresh())
		foot.add_child(_trail_btn)
		_go = BrassButton.make("Drive off", "teal", 300, 72)
		_go.icon_name = "bag"
		_go.font_size = 20
		_go.pressed.connect(func(): view.finish_load(truck, trailer))
		foot.add_child(_go)
		_refresh()

	func cap() -> int:
		return AD.truck_cap() * (2 if trailer else 1)

	func toggle(uid: String) -> void:
		if truck.has(uid):
			truck.erase(uid)
		else:
			truck.append(uid)
		PSfx.play("blip", 1.3 if truck.has(uid) else 0.9, -8.0)
		_refresh()

	func _refresh() -> void:
		var ld: int = view.load_sum(truck)
		var over := ld - cap()
		var dumped: int = view.unit.items.size() - truck.size()
		var fee: int = view.dump_fee(dumped) if dumped > 0 else 0
		var cost := fee + (FEE if trailer else 0)
		_go.disabled = over > 0
		_go.text = ("Drive off · %s" % Palette.money_str(cost)) if cost > 0 else "Drive off"
		_trail_btn.variant = "sage" if trailer else "paper"
		_trail_btn.text = ("Trailer hitched ✓" if trailer else "Walt's trailer +$%d" % FEE)
		var s := "[b]%d[/b] in the truck · [b]%d[/b] to the dump%s" % [truck.size(), dumped, (" ([color=#b84a3a]%s fee[/color])" % Palette.money_str(fee)) if fee > 0 else ""]
		if over > 0:
			s += "\n[color=#b84a3a][b]Over by %d load.[/b] Leave something, or hitch Walt's trailer.[/color]" % over
		else:
			var kv := 0
			for it in view.unit.items:
				if truck.has(str(it.uid)):
					kv += int(view.gut.get(str(it.uid), 0))
			s += "\n[color=#4f8a4b]Going home: ~%s by your gut.[/color]" % Palette.money_str(kv)
		_status.text = s
		for uid in _cards:
			_cards[uid].queue_redraw()
		_meter.queue_redraw()

	func _card(it: Dictionary) -> Control:
		var uid := str(it.uid)
		var c := Control.new()
		c.custom_minimum_size = Vector2(154, 174)
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		var a := ItemDB.make_art(it, 128)
		a.custom_minimum_size = Vector2.ZERO
		a.position = Vector2(31, 10)
		a.size = Vector2(92, 92)
		a.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(a)
		a.set_deferred("size", Vector2(92, 92))
		_cards[uid] = c
		var nm := ItemDB.display_name(it)
		var ld := AD.load_of(it)
		var szl := str({1: "S", 2: "M", 5: "L"}.get(ld, "M"))
		c.draw.connect(func():
			var on := truck.has(uid)
			a.modulate = Color.WHITE if on else Color(0.7, 0.66, 0.62, 0.75)
			Palette.draw_round_rect(c, Rect2(2, 2, 150, 170), 10, Palette.PAPER_LIGHT if on else Color(Palette.PAPER_DARK, 0.8), Palette.TEAL if on else Color(Palette.INK, 0.3), 3 if on else 1)
			var f := Palette.font_ui_bold
			if f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x <= 140:
				c.draw_string(f, Vector2(7, 128), nm, HORIZONTAL_ALIGNMENT_CENTER, 140, 16, Palette.INK)
			else:   # a long name goes on two lines
				c.draw_multiline_string(f, Vector2(7, 115), nm, HORIZONTAL_ALIGNMENT_CENTER, 140, 15, 2, Palette.INK)
			var j: bool = view.junked.has(uid)
			var gs: String = "junk" if j else "~" + Palette.money_str(int(view.gut.get(uid, 0)))
			c.draw_string(Palette.font_hand, Vector2(12, 163), gs, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.INK_SOFT if j else Palette.ink(Palette.MONEY))
			var badge := Rect2(104, 146, 40, 23)
			Palette.draw_round_rect(c, badge, 12, Palette.WOOD if ld >= 5 else (Palette.BRASS if ld == 2 else Palette.SAGE), Palette.INK, 1)
			var bs := "%s·%d" % [szl, ld]
			var bw := Palette.font_ui_black.get_string_size(bs, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			c.draw_string(Palette.font_ui_black, Vector2(badge.get_center().x - bw * 0.5, badge.position.y + 17), bs, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
			# stamp
			var st := "TRUCK" if on else "DUMP"
			var col := Palette.TEAL if on else Palette.DANGER
			c.draw_set_transform(Vector2(118, 22), 0.18 if on else -0.18, Vector2.ONE)
			var sw := Palette.font_ui_black.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			c.draw_rect(Rect2(-sw * 0.5 - 6, -12, sw + 12, 22), Color(Palette.PAPER_LIGHT, 0.85))
			c.draw_rect(Rect2(-sw * 0.5 - 6, -12, sw + 12, 22), col, false, 2.0)
			c.draw_string(Palette.font_ui_black, Vector2(-sw * 0.5, 4), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
			c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE))
		c.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
				toggle(uid))
		return c

	func _draw_meter() -> void:
		# a pickup bed seen from the side, filling up with crates; a trailer behind it when hitched
		var m := _meter
		var ld: int = view.load_sum(truck)
		var base_cap := AD.truck_cap()
		var c := cap()
		var x0 := 20.0
		var bed := Rect2(x0 + 150, 24, 300 if not trailer else 190, 44)
		# cab
		var cab := PackedVector2Array([Vector2(x0, 68), Vector2(x0, 40), Vector2(x0 + 40, 14), Vector2(x0 + 140, 14), Vector2(x0 + 150, 40), Vector2(x0 + 150, 68)])
		m.draw_colored_polygon(cab, Color("#2f6f73"))
		m.draw_polyline(cab + PackedVector2Array([cab[0]]), Palette.INK, 2.5)
		m.draw_colored_polygon(PackedVector2Array([Vector2(x0 + 48, 22), Vector2(x0 + 104, 22), Vector2(x0 + 104, 40), Vector2(x0 + 30, 40)]), Color("#cfe3e4"))
		var full := clampf(float(ld) / float(base_cap), 0.0, 1.0)
		m.draw_rect(bed, Color("#e6d5b5"))
		m.draw_rect(Rect2(bed.position, Vector2(bed.size.x * full, bed.size.y)), Palette.SAGE if ld <= c else Palette.DANGER)
		m.draw_rect(bed, Palette.INK, false, 2.5)
		if trailer:
			var tr := Rect2(bed.end.x + 18, 30, 150, 38)
			m.draw_line(Vector2(bed.end.x, 60), Vector2(tr.position.x, 60), Palette.INK, 3.0)
			var tf := clampf(float(ld - base_cap) / float(base_cap), 0.0, 1.0)
			m.draw_rect(tr, Color("#e6d5b5"))
			m.draw_rect(Rect2(tr.position, Vector2(tr.size.x * tf, tr.size.y)), Palette.SAGE)
			m.draw_rect(tr, Palette.INK, false, 2.5)
			m.draw_circle(Vector2(tr.get_center().x, 74), 11, Color("#2b2b2b"))
		for wx in [x0 + 44, bed.end.x - 40]:
			m.draw_circle(Vector2(wx, 74), 14, Color("#2b2b2b"))
			m.draw_circle(Vector2(wx, 74), 6, Color("#9aa0a6"))
		var txt := "%d / %d load" % [ld, c]
		var fs := 22
		var col := Palette.DANGER if ld > c else Palette.INK
		m.draw_string(Palette.font_ui_black, Vector2(bed.position.x + 10, 54), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		var note := "BIG TRUCK" if GameState.has_perk("big_truck") else "S=1 · M=2 · L=5"
		m.draw_string(Palette.font_ui_black, Vector2(x0 + 150, 16), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
