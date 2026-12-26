extends Control
## OFFICE (P8, Router key "office"). Rosalind's back office: decorate five slots with decor bought from
## data/decor.json (some pieces give small buffs), open the perk tree ("Rosalind's Trade Manual"),
## the ledger & stats board, save the game and open settings.
## Tap "Decorate" to show the slots; in normal mode, tap pieces to play with them (bell, gramophone,
## radio, lamp...). The corkboard opens the books, the bookcase the trade manual.
## Router params (optional): {"panel": "perks"|"ledger"|"decorate"} opens straight into that view.

const DecorPicker := preload("res://scenes/office/decor_picker.gd")
const PerkTree := preload("res://scenes/office/perk_tree.gd")
const LedgerBoard := preload("res://scenes/office/ledger_board.gd")

## Placement per slot, in the room picture's own 1280x720 pixels (art/backgrounds/office.svg). On wide phones
## the picture is enlarged and loses its top and bottom, so every slot keeps inside y 146..634 (what a 21:9
## screen still shows below the top bar).
##   at: wall = the middle of the piece; elsewhere = the point on the surface its foot stands on.
##   light: how the room's light falls there (the art is drawn in full light).
##   shade: where its shadow lands on the wall behind it (away from the window); zero = none.
const SLOTS := {
	"wall_left": {"at": Vector2(430, 234), "on": "wall", "hit": Rect2(316, 142, 228, 186), "light": Color(0.84, 0.78, 0.7), "shade": Vector2(-6, 5)},
	"shelf_top": {"at": Vector2(1182, 261), "on": "shelf", "hit": Rect2(1098, 154, 168, 110), "light": Color(0.93, 0.87, 0.78), "shade": Vector2(9, -2)},
	"window_sill": {"at": Vector2(935, 357), "on": "sill", "hit": Rect2(806, 238, 258, 138), "light": Color(0.96, 0.9, 0.8), "shade": Vector2.ZERO},
	"desk_left": {"at": Vector2(446, 465), "on": "desk", "hit": Rect2(352, 330, 190, 142), "light": Color(0.86, 0.79, 0.71), "shade": Vector2(-12, -6)},
	"floor_right": {"at": Vector2(1164, 622), "on": "floor", "hit": Rect2(1050, 326, 226, 306), "light": Color(0.84, 0.76, 0.68), "shade": Vector2.ZERO},
}
const ROOM := Vector2(1280, 720)
## The left edge of the leftmost decor spot.
const DECOR_LEFT := 316.0
## The picture rail along the top of the wall: wall pieces with a wire hang from it.
const RAIL_Y := 82.0
const WIRED := ["travel_poster", "tool_rack"]

var editing := false
var _dot_coming := false   # she's about to speak: Back waits
var top: TopBar
## Everything that is part of the room (picture, decor, light, tap areas) lives in here and is enlarged together.
var _room: Control
var _bg: TextureRect
var _above := 0.0   # wall shown above the picture, in the picture's own pixels
var _outside: Control
var _shadows: Control
var _decor_layer: Control
var _fx: Control
var _slot_btns := {}
var _pieces := {}
var _hint: Label
var _edit_btn
var _tint: ColorRect
var _perk_btn
var _t := 0.0
var _bell_t := -1.0
var _music_on := false
var _lamp_on := true
var _radio_on := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	_room = Control.new()
	_room.size = ROOM
	_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_room)
	_bg = TextureRect.new()
	if ResourceLoader.exists("res://art/backgrounds/office.svg"):
		_bg.texture = load("res://art/backgrounds/office.svg")
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_add_to_room(_bg)
	_bg.draw.connect(_draw_ceiling)
	_outside = Control.new()
	_outside.draw.connect(_draw_outside)
	_add_to_room(_outside)
	_shadows = Control.new()
	_shadows.draw.connect(_draw_shadows)
	_add_to_room(_shadows)
	_decor_layer = Control.new()
	_add_to_room(_decor_layer)
	_tint = ColorRect.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_tint.material = mat
	_add_to_room(_tint)
	_fx = Control.new()
	_fx.draw.connect(_draw_fx)
	_add_to_room(_fx)
	_fit_room()
	resized.connect(_fit_room)
	_build_hotspots()
	_build_slots()
	_build_bar()
	# rw10: the Mall Standing plaque, left of the bar (tap: the Mall Standing card)
	var sc = load("res://scenes/hub/standing_chip.gd").new()
	sc.position = Vector2(maxf(56.0, ScreenFit.safe_sides().x + 10.0), 604)   # clear of a camera
	add_child(sc)
	ScreenFit.to_bottom(sc)
	top = TopBar.new()
	top.title = ""
	top.show_back = true
	top.back_pressed.connect(func():
		if not _dot_coming:
			Router.goto("hub"))
	add_child(top)
	top.gear.hide()   # Settings is on the row of buttons below
	GameState.decor_changed.connect(_rebuild_decor)
	_rebuild_decor()
	var p: Dictionary = Router.params if Router.current_key == "office" else {}
	match str(p.get("panel", "")):
		"perks":
			_open_perks.call_deferred()
		"ledger":
			_open_ledger.call_deferred()
		"decorate":
			_set_editing.call_deferred(true)
		_:
			if not GameState.flag("office_intro_done") and not p.get("no_intro", false):
				_intro.call_deferred()

func _add_to_room(c: Control) -> void:
	c.size = ROOM
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room.add_child(c)

## Fill the screen with the room, whatever its shape. A wide phone loses a little of the top and bottom; a
## squarer tablet loses the left (door and bookcase), because every decor spot is right of x 316. An open
## foldable is squarer still: the room stops growing there, before it would lose a spot, and stands on the
## bottom edge with more wall above it.
func _fit_room() -> void:
	var s := minf(maxf(size.x / ROOM.x, size.y / ROOM.y), size.x / (ROOM.x - DECOR_LEFT))
	_room.scale = Vector2(s, s)
	var spare := size.y - ROOM.y * s
	_room.position = Vector2(size.x - ROOM.x * s, spare * 0.5 if spare < 0.0 else spare)
	_above = maxf(0.0, spare) / s
	_tint.position.y = -_above
	_tint.size.y = ROOM.y + _above
	_bg.queue_redraw()

## The picture's top row carries on upward into shadow (as in RoomArt).
func _draw_ceiling() -> void:
	if _above <= 0.0 or _bg.texture == null:
		return
	_bg.draw_texture_rect_region(_bg.texture, Rect2(0, -_above, ROOM.x, _above + 1.0), Rect2(0, 0.5, _bg.texture.get_size().x, 1.0))
	var dark := Color(Palette.NIGHT, 0.45)
	_bg.draw_polygon(PackedVector2Array([Vector2(0, -_above), Vector2(ROOM.x, -_above), Vector2(ROOM.x, 1), Vector2(0, 1)]),
		PackedColorArray([dark, dark, Color(dark, 0.0), Color(dark, 0.0)]))

func _exit_tree() -> void:
	if _music_on:
		PSfx.music("")

## Time-of-day light over the room (multiply), like the hub map.
func _tint_color() -> Color:
	var m := float(GameState.minute)
	var keys := [[450.0, Color(0.92, 0.92, 0.98)], [540.0, Color(1.0, 0.97, 0.93)], [720.0, Color(1, 1, 1)], [960.0, Color(1, 0.96, 0.9)],
		[1080.0, Color(1.0, 0.82, 0.64)], [1170.0, Color(0.86, 0.66, 0.62)], [1230.0, Color(0.6, 0.55, 0.72)], [1300.0, Color(0.46, 0.46, 0.66)]]
	if m <= keys[0][0]:
		return keys[0][1]
	for i in keys.size() - 1:
		if m >= keys[i][0] and m <= keys[i + 1][0]:
			return (keys[i][1] as Color).lerp(keys[i + 1][1], (m - keys[i][0]) / (keys[i + 1][0] - keys[i][0]))
	return keys[keys.size() - 1][1]

func _intro() -> void:
	GameState.set_flag("office_intro_done")
	_dot_coming = true
	await get_tree().create_timer(0.4).timeout
	_dot_coming = false
	VN.begin()
	# a proper scene (the office itself as the backdrop), not a blurred room with the HUD showing through
	VN.set_bg("office")
	VN.show_char("dot", "smile", "center")
	await VN.say("dot", "Rosalind's office. She ran forty years of business from that desk and never once threw out a receipt.", "smile")
	await VN.say("dot", "Make it yours. A plant, a lamp, a radio... a good room makes for good work. Some of it even helps, if you believe in that sort of thing. I do.", "thinking")
	await VN.say("dot", "Her trade manuals are on the shelf: everything she learned, chapter by chapter. Every time your name goes up in this town, you'll have something new to learn.", "neutral")
	await VN.say("dot", "And the books are on the corkboard. Look at them. Daily. Ignorance isn't bliss, it's a late fee.", "annoyed")
	await VN.finish()

# ------------------------------------------------------------------------------------------ build
func _build_hotspots() -> void:
	# bookcase -> perks, corkboard -> ledger. Real buttons (also in the bottom bar).
	for h in [[Rect2(160, 40, 140, 520), "perks"], [Rect2(556, 86, 228, 178), "ledger"]]:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		var empty := StyleBoxEmpty.new()
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(s, empty)
		b.position = h[0].position
		b.size = h[0].size
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var what: String = h[1]
		b.pressed.connect(func():
			if editing:
				return
			if what == "perks":
				_open_perks()
			else:
				_open_ledger())
		_room.add_child(b)

func _build_slots() -> void:
	for s in SLOTS:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(st, empty)
		var r: Rect2 = SLOTS[s].hit
		b.position = r.position
		b.size = r.size
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var slot: String = s
		b.pressed.connect(func(): _on_slot(slot))
		_room.add_child(b)
		_slot_btns[s] = b

func _build_bar() -> void:
	var bar := HBoxContainer.new()
	bar.position = Vector2(330, 586)
	bar.add_theme_constant_override("separation", 6)
	bar.size = Vector2(614, 96)
	add_child(bar)
	ScreenFit.to_bottom(bar)
	ScreenFit.to_middle(bar)
	var defs := [["decorate", "home", "Decorate", Palette.SAGE.darkened(0.15)], ["perks", "perk", "Perks", Palette.PLUM],
		["ledger", "ledger", "Ledger", Palette.TEAL], ["save", "save", "Save", Palette.WOOD], ["settings", "gear", "Settings", Palette.WOOD_DARK]]
	for d in defs:
		var b := HubGlyphs.GlyphButton.mk(d[1], d[2], 60)
		b.face_color = d[3]
		b.caption_color = Palette.PAPER
		b.custom_minimum_size = Vector2(118, 96)
		var key: String = d[0]
		b.pressed.connect(func(): _on_bar(key))
		bar.add_child(b)
		if key == "perks":
			b.badge = GameState.perk_points()
			_perk_btn = b
			GameState.perks_changed.connect(_on_perks_changed)
		if key == "decorate":
			b.toggle_mode = true
			_edit_btn = b
	# caption plate behind the bar for legibility
	var plate := Control.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.position = Vector2(318, 578)
	plate.size = Vector2(642, 116)
	plate.show_behind_parent = false
	plate.draw.connect(func():
		Palette.draw_round_rect(plate, Rect2(Vector2.ZERO, plate.size), 22, Color(0.16, 0.1, 0.07, 0.62)))
	add_child(plate)
	ScreenFit.to_bottom(plate)
	ScreenFit.to_middle(plate)
	move_child(plate, bar.get_index())
	_hint = Palette.label("", Palette.font_hand, 22, Palette.PAPER)
	_hint.position = Vector2(318, 548)
	_hint.size = Vector2(642, 30)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_hint.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_hint)
	ScreenFit.to_bottom(_hint)
	ScreenFit.to_middle(_hint)
	_update_hint()

func _on_perks_changed() -> void:
	if _perk_btn:
		_perk_btn.badge = GameState.perk_points()
		_perk_btn.queue_redraw()
	_update_hint()

func _update_hint() -> void:
	if editing:
		_hint.text = "Tap a glowing spot to buy or place decor."
	else:
		var n := GameState.perk_points()
		_hint.text = ("You have %d perk point%s to spend." % [n, "" if n == 1 else "s"]) if n > 0 else "Tap your things. They like the attention."

func _rebuild_decor() -> void:
	for c in _decor_layer.get_children():
		c.queue_free()
	_pieces = {}
	for s in SLOTS:
		var id := str(GameState.decor.get(s, ""))
		if id == "":
			continue
		var d := GameState.decor_def(id)
		var ap := "res://scenes/office/art/%s.svg" % id
		if d.is_empty() or not ResourceLoader.exists(ap):
			continue
		var tr := TextureRect.new()
		tr.texture = load(ap)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		var sz := Vector2(d.size[0], d.size[1])
		var slot: Dictionary = SLOTS[s]
		var foot := sz.y if slot.on != "wall" else sz.y * 0.5
		tr.size = sz
		if d.has("stand"):
			foot = float(d.stand[2]) * _art_scale(tr)
		tr.position = (slot.at as Vector2) - Vector2(sz.x * 0.5, foot)
		tr.pivot_offset = Vector2(sz.x * 0.5, foot)
		tr.modulate = slot.light
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_decor_layer.add_child(tr)
		_pieces[s] = tr
	_outside.queue_redraw()
	_shadows.queue_redraw()
	_fx.queue_redraw()
	_update_hint()

## Placed size over the size it was drawn at (the svgs are exported at 2x).
func _art_scale(p: TextureRect) -> float:
	return p.size.x * 2.0 / maxf(1.0, p.texture.get_width())

# ------------------------------------------------------------------------------------------ input
func _on_bar(key: String) -> void:
	match key:
		"decorate":
			_set_editing(not editing)
		"perks":
			_open_perks()
		"ledger":
			_open_ledger()
		"save":
			GameState.save_game(0)
			PSfx.play("chime", 1.2, -6.0)
			Toast.show_toast("Saved. Day %d, %s." % [GameState.day, Palette.time_str(GameState.minute)], "good", "check", 2.5)
		"settings":
			await _settings()

func _settings() -> void:
	await SettingsPanel.open_in_game()

func _set_editing(on: bool) -> void:
	editing = on
	if _edit_btn:
		_edit_btn.set_pressed_no_signal(on)
		_edit_btn.queue_redraw()
	_update_hint()
	_fx.queue_redraw()

func _on_slot(slot: String) -> void:
	if VN.active:
		return
	if editing or not _pieces.has(slot):
		if not editing and not _pieces.has(slot):
			# tapping an empty spot outside edit mode starts decorating
			_set_editing(true)
		var changed := await DecorPicker.present(slot)
		if changed:
			_pop(slot)
			var placed := GameState.decor_def(str(GameState.decor.get(slot, "")))
			if not placed.is_empty():
				await get_tree().create_timer(0.3).timeout
				Toast.show_toast("%s: %s" % [str(placed.name), str(placed.get("buff_text", "placed"))], "good", "home", 2.5)
		return
	_play_with(slot)

func _pop(slot: String) -> void:
	await get_tree().process_frame
	var p = _pieces.get(slot)
	if p:
		p.scale = Vector2(0.6, 0.6)
		var tw := create_tween()
		tw.tween_property(p, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _play_with(slot: String) -> void:
	var id := str(GameState.decor.get(slot, ""))
	var p = _pieces.get(slot)
	var tw := create_tween()
	if p:
		tw.tween_property(p, "scale", Vector2(1.06, 0.94), 0.08)
		tw.tween_property(p, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	match id:
		"brass_bell":
			PSfx.play("door_bell", 1.6, -2.0)
			_bell_t = 0.0
		"gramophone":
			_music_on = not _music_on
			PSfx.music("title" if _music_on else "")
			Toast.show_toast("The gramophone crackles into a waltz." if _music_on else "The record winds down.", "info", "sound", 2.0)
		"floor_lamp", "magnifier_lamp":
			_lamp_on = not _lamp_on
			PSfx.play("click", 0.7, -2.0)
		"radio":
			_radio_on = not _radio_on
			PSfx.play("blip", 0.6, -4.0)
			if _radio_on:
				var HV = load("res://scenes/hub/hub_venues.gd")
				Toast.show_toast(HV.radio_tip(), "info", "sound", 3.5)
		"cuckoo_clock":
			PSfx.play("blip", 1.8, -2.0)
			Toast.show_toast("Cuckoo! It's %s." % Palette.time_str(GameState.minute), "info", "clock", 2.0)
		_:
			var d := GameState.decor_def(id)
			Toast.show_toast("%s: %s" % [str(d.get("name", "")), str(d.get("buff_text", ""))], "info", "home", 2.5)

func _open_perks() -> void:
	if VN.active:
		return
	await PerkTree.present()
	_update_hint()

func _open_ledger() -> void:
	if VN.active:
		return
	await LedgerBoard.present()

# ------------------------------------------------------------------------------------------ fx
func _process(d: float) -> void:
	_t = PatinaSettings.loop_time(_t + d)
	if _tint:
		_tint.color = _tint_color()
		_outside.queue_redraw()
	if _bell_t >= 0.0:
		_bell_t += d
		if _bell_t > 1.2:
			_bell_t = -1.0
	_fx.queue_redraw()

## How dark it is: dusk and night 0..1, and how far the painted daylight beam has faded.
func _dusk() -> float:
	return clampf((float(GameState.minute) - 1050.0) / 120.0, 0.0, 1.0)

func _night() -> float:
	return clampf((float(GameState.minute) - 1170.0) / 90.0, 0.0, 1.0)

func _beam_off() -> float:
	var m := float(GameState.minute)
	return maxf(clampf((m - 1080.0) / 120.0, 0.0, 1.0), clampf((510.0 - m) / 60.0, 0.0, 1.0))

func _lamps_lit() -> bool:
	for sl in GameState.decor:
		if str(GameState.decor[sl]) in ["floor_lamp", "magnifier_lamp"]:
			return _lamp_on
	return true

## Behind the decor: the sunbeam fading out, and the window panes at dusk and night.
func _draw_outside() -> void:
	var dusk := _dusk()
	var night := _night()
	# the painted sunbeam (window -> desk -> floor) is daylight: it fades out through dusk, and early morning
	var beam_off := _beam_off()
	if beam_off > 0.01:
		var shaft := PackedVector2Array([Vector2(816, 96), Vector2(1062, 96), Vector2(1062, 362), Vector2(1280, 500), Vector2(1280, 720),
			Vector2(1100, 720), Vector2(900, 470), Vector2(816, 364)])
		for i in 4:
			var k := 1.0 + i * 0.03
			var c := Vector2(1000, 400)
			var pts := PackedVector2Array()
			for pt in shaft:
				pts.append(c + (pt - c) * k)
			_outside.draw_colored_polygon(pts, Color(0.1, 0.07, 0.13, 0.13 * beam_off))
	# the panes go amber, then blue-black with a few stars
	if dusk > 0.0:
		var wr := Rect2(828, 108, 214, 234)
		_outside.draw_rect(wr, Color(0.95, 0.45, 0.25, 0.18 * dusk * (1.0 - night)))
		_outside.draw_rect(wr, Color(0.07, 0.09, 0.2, 0.72 * night))
		if night > 0.2:
			for i in 9:
				var sp := wr.position + Vector2(fmod(i * 61.0, wr.size.x - 10) + 5, fmod(i * 37.0, 120.0) + 10)
				_outside.draw_circle(sp, 1.6, Color(1, 0.98, 0.9, night))

## Every piece's shadow, on the thing it stands on or hangs from.
func _draw_shadows() -> void:
	for s in _pieces:
		var p: TextureRect = _pieces[s]
		var d := GameState.decor_def(str(GameState.decor.get(s, "")))
		var slot: Dictionary = SLOTS[s]
		if slot.shade != Vector2.ZERO:
			_shadows.draw_texture_rect(p.texture, Rect2(p.position + slot.shade, p.size), false, Color(0.1, 0.06, 0.04, 0.3))
		if not d.has("stand"):
			continue
		var k := _art_scale(p)
		var x0 := p.position.x + float(d.stand[0]) * k
		var x1 := p.position.x + float(d.stand[1]) * k
		var half := (x1 - x0) * 0.5
		var c := Vector2(x0 + half, (slot.at as Vector2).y)
		if slot.on == "floor":
			# a wide soft pool on the boards, drawn out to the right (away from the window), and a dark core
			_blob(c + Vector2(half * 0.3, 2), Vector2(half * 1.5, 18), 0.6)
			_blob(c + Vector2(0, -2), Vector2(half * 1.1, 9), 0.8)
		else:
			_blob(c + Vector2(slot.shade.x * 0.5, 0), Vector2(half * 1.2, 6), 0.95)

func _blob(c: Vector2, r: Vector2, a: float) -> void:
	_shadows.draw_set_transform(c, 0.0, Vector2(1.0, r.y / r.x))
	Palette.draw_glow(_shadows, Vector2.ZERO, r.x, Color(0.1, 0.06, 0.04, a), 8)
	_shadows.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_fx() -> void:
	var m := float(GameState.minute)
	var dusk := _dusk()
	var beam_off := _beam_off()
	var lamps_lit := _lamps_lit()
	if not lamps_lit and dusk > 0.0:
		# lamp switched off after dark: the room drops to moonlight
		_fx.draw_rect(Rect2(Vector2.ZERO, ROOM), Color(0.04, 0.05, 0.12, 0.38 * dusk))
	# the painted desk lamp comes on at dusk (and goes off with the lamp switch)
	if dusk > 0.05 and lamps_lit:
		Palette.draw_glow(_fx, Vector2(948, 432), 220, Color(1.0, 0.78, 0.4, 0.32 * dusk), 24)
		Palette.draw_glow(_fx, Vector2(948, 418), 46, Color(1.0, 0.95, 0.7, 0.6 * dusk), 10)
	# evening: the window throws warm light; sun bottles cast colour across the desk
	var evening := clampf((m - 900.0) / 180.0, 0.0, 1.0) * (1.0 - beam_off)
	if GameState.decor.get("window_sill", "") == "sun_bottles" and evening > 0.05:
		for k in 3:
			var col: Color = [Color(0.2, 0.4, 0.95), Color(0.3, 0.8, 0.4), Color(1.0, 0.65, 0.2)][k]
			var c := Vector2(600 + k * 90, 462)
			_fx.draw_set_transform(c, 0.0, Vector2(1.0, 0.25))
			Palette.draw_glow(_fx, Vector2.ZERO, 80, Color(col, 0.8 * evening), 8)
			_fx.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for s in _pieces:
		var id := str(GameState.decor.get(s, ""))
		var p: TextureRect = _pieces[s]
		var r := Rect2(p.position, p.size)
		var k0 := _art_scale(p)   # the offsets below are in the art's own px
		if s == "wall_left":
			# framed things hang on a wire from a brass hook over the picture rail; the clock has its own nail
			if id in WIRED:
				var hook := Vector2(r.get_center().x, RAIL_Y)
				for fx in [0.2, 0.8]:
					_fx.draw_line(Vector2(r.position.x + r.size.x * fx, r.position.y + 2), hook, Color(Palette.INK, 0.75), 1.6, true)
				_fx.draw_line(hook + Vector2(0, -6), hook + Vector2(0, 2), Palette.BRASS_DARK, 4.0, true)
		match id:
			"floor_lamp":
				if _lamp_on:
					Palette.draw_glow(_fx, r.position + Vector2(r.size.x * 0.5, 64), 190, Color(1, 0.82, 0.45, 0.55), 14)
					Palette.draw_glow(_fx, r.position + Vector2(r.size.x * 0.5, 70), 70, Color(1, 0.95, 0.7, 0.6), 8)
			"magnifier_lamp":
				if _lamp_on:
					Palette.draw_glow(_fx, r.position + Vector2(100, 38) * k0, 46, Color(0.8, 0.95, 1.0, 0.3), 8)
			"percolator":
				for k in 3:
					var ph := fmod(_t * 0.5 + k * 0.33, 1.0)
					var sp := r.position + Vector2(10 + sin(_t * 2.0 + k) * 4, 26 - ph * 50)
					_fx.draw_circle(sp, 5 + ph * 8, Color(1, 1, 1, 0.22 * (1.0 - ph)))
			"radio":
				var glow_a := 0.55 if _radio_on else 0.18
				Palette.draw_glow(_fx, r.position + Vector2(75, 92) * k0, 30, Color(1, 0.8, 0.4, glow_a), 6)
				if _radio_on:
					_notes(r.position + Vector2(130, 20) * k0)
			"gramophone":
				if _music_on:
					_notes(r.position + Vector2(30, 20) * k0)
			"brass_bell":
				if _bell_t >= 0.0:
					var a := 1.0 - _bell_t / 1.2
					for k in 3:
						_fx.draw_arc(r.position + Vector2(37, 40) * k0, 30 + _bell_t * 40 + k * 10, -PI * 0.9, -PI * 0.1, 16, Color(Palette.GLOW, a * 0.6), 2.0, true)
			"geranium", "fern":
				pass
	# edit mode: show slots
	if editing:
		for s in SLOTS:
			var hr: Rect2 = SLOTS[s].hit
			var pulse := 0.5 + 0.5 * sin(_t * 3.0)
			Palette.draw_round_rect(_fx, hr, 14, Color(Palette.GLOW, 0.10 + 0.08 * pulse))
			_dashed_rect(hr, Color(Palette.GLOW, 0.75 + 0.25 * pulse))
			var c := hr.get_center() if not _pieces.has(s) else hr.position + Vector2(hr.size.x - 22, 22)
			_fx.draw_circle(c, 22, Palette.INK)
			_fx.draw_circle(c, 20, Palette.BRASS)
			_fx.draw_circle(c, 15, Palette.SAGE.darkened(0.2))
			PIcons.draw(_fx, "plus" if not _pieces.has(s) else "menu", c, 18, Palette.PAPER)

func _notes(at: Vector2) -> void:
	for k in 3:
		var ph := fmod(_t * 0.4 + k * 0.33, 1.0)
		var p := at + Vector2(sin(_t * 1.5 + k * 2.0) * 14 + k * 10, -ph * 70)
		HubGlyphs.draw(_fx, "music", p, 18, Color(Palette.INK, 0.7 * (1.0 - ph)))

func _dashed_rect(r: Rect2, col: Color) -> void:
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		_fx.draw_dashed_line(pts[i], pts[i + 1], col, 3.0, 10.0)
