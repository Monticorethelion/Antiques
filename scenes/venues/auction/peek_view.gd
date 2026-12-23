extends Control
## The doorway peek (P5): Gus rolls the door up for a few seconds, the unit is dark, and you sweep a
## flashlight beam (drag) across the pile. Whatever the beam rests on gets "spotted": a pencil note pops
## up over it (box labels, shapes under sheets, a glint of something good) and drops into "what you saw".
## Scarcity is the point: a narrow beam, a few seconds, and things at the back only resolve if the light
## LINGERS on them (a focus ring fills). A normal sweep catches half to two-thirds; the back layer of a
## big unit is out of reach entirely and counts as "never got the light on".
##   setup(unit, seconds)   then await finished -> Array of spotted object indices (into unit.objects)

signal finished(spotted: Array)

const PileObject := preload("res://scenes/venues/auction/pile_object.gd")
const AData := preload("res://scenes/venues/auction/auction_data.gd")
const PileBackdrop := preload("res://scenes/venues/auction/pile_backdrop.gd")

const DARK_SHADER := """
shader_type canvas_item;
// The unit in the dark: everything stays dimly there (~10% brightness), the torch cuts a soft warm pool,
// a faint cone runs back from the pool to the lens, and the corners fall off into a vignette.
uniform vec2 rect_size = vec2(1280.0, 720.0);
uniform vec2 light = vec2(640.0, 560.0);
uniform vec2 origin = vec2(640.0, 760.0);
uniform float radius = 110.0;
uniform float ambient = 0.022;
uniform float strength = 1.0;
void fragment() {
	vec2 p = UV * rect_size;
	float d = length((p - light) * vec2(1.0, 1.25));
	float spot = 1.0 - smoothstep(radius * 0.25, radius, d);
	float halo = (1.0 - smoothstep(radius, radius * 2.1, d)) * 0.16;
	vec2 ab = light - origin;
	float t = clamp(dot(p - origin, ab) / max(dot(ab, ab), 1.0), 0.0, 1.0);
	float cd = length(p - (origin + ab * t));
	float cw = mix(radius * 0.12, radius * 0.7, t);
	float cone = (1.0 - smoothstep(cw * 0.3, cw, cd)) * 0.13 * t;
	float lit = clamp(spot + cone + halo, 0.0, 1.0);
	vec2 q = UV - vec2(0.5, 0.55);
	float vig = smoothstep(0.35, 0.85, length(q * vec2(1.0, 1.3)));
	float a = mix(1.0 - ambient, 1.0, vig * 0.85) * (1.0 - lit);
	// the darkness is cold blue-black; the rim of the pool goes warm amber
	vec3 col = mix(vec3(0.01, 0.015, 0.03), vec3(0.32, 0.18, 0.05), clamp(spot * (1.0 - spot) * 2.6, 0.0, 1.0));
	COLOR = vec4(col, clamp(a + spot * (1.0 - spot) * 0.12, 0.0, 1.0) * strength);
}
"""
var unit: Dictionary = {}
var seconds := 4.5
var time_left := 4.5
var running := false
var spotted: Array = []
var total := 0                  # every container in the unit, including a back layer the light can't reach
var _expo: Dictionary = {}
var _objs: Array = []
var _light := Vector2(640, 600)
var _target := Vector2(640, 600)
var _dragging := false
var _idle_t := 0.0
var _mat: ShaderMaterial
var _fx: Control
var _bg: RoomArt
var _dark: ColorRect
var _w := Rect2(0, 0, 1280, 720)   # the whole screen, in this view's coordinates
var _hud: Control
var _door: Control
var _door_y := 0.0          # 0 = closed (covers the doorway), 1 = fully up
var _t := 0.0
var _motes: Array = []
var _notes: Array = []      # {pos, text, t, age, glint}
var _flash := 0.0
var _ended := false
var _focus: Object = null       # the object the beam is resolving right now
var _focus_k := 0.0
var _flicker := 1.0

const BEAM_R := 108.0

func setup(u: Dictionary, secs: float) -> void:
	unit = u
	seconds = secs * PatinaSettings.extra_time()
	time_left = seconds

func _ready() -> void:
	ScreenFit.centre(self, true)
	add_to_group("chat_quiet")
	add_to_group("toasts_wait")   # eight seconds to look: nothing slides in over the clock
	Toast.make_way()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bg = RoomArt.make("res://art/backgrounds/storage_unit.svg", 500.0)   # 500: the foot of the back wall
	add_child(_bg)
	var pile := Control.new()
	pile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pile)
	var objs: Array = []
	for ob in unit.get("objects", []):
		if int(ob.get("wave", 0)) == 0:
			objs.append(ob)
	total = (unit.get("objects", []) as Array).size()
	objs.sort_custom(func(a, b): return int(a.row) * 10 + int(a.tier) < int(b.row) * 10 + int(b.tier))
	var bd := PileBackdrop.new()
	bd.unit = unit
	pile.add_child(bd)
	for ob in objs:
		var p := PileObject.new()
		p.setup(ob, _insts(ob), false)
		pile.add_child(p)
		_objs.append(p)
	var dark := ColorRect.new()
	_dark = dark
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = DARK_SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	dark.material = _mat
	add_child(dark)
	_fx = Control.new()
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	_door = Control.new()
	_door.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_door.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_door.draw.connect(_draw_door)
	add_child(_door)
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	add_child(_hud)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(unit.get("seed", 1))
	for i in 110:
		_motes.append([Vector2(rng.randf_range(0, 1280), rng.randf_range(120, 720)), rng.randf_range(0.6, 2.4), rng.randf() * TAU])
	_mat.set_shader_parameter("strength", 1.0)
	_fill_screen()
	get_viewport().size_changed.connect(_fill_screen)
	_run_intro()

## The unit, the dark and the door reach every edge; the pile and the notes keep their places.
func _fill_screen() -> void:
	_w = ScreenFit.whole(self)
	for c in [_bg, _dark]:
		c.set_anchors_preset(Control.PRESET_TOP_LEFT)
		c.position = _w.position
		c.size = _w.size

## The torch follows a finger anywhere on the screen, also beside the pile.
func _has_point(p: Vector2) -> bool:
	return _w.has_point(p)

func _insts(ob: Dictionary) -> Array:
	var out: Array = []
	for i in ob.get("items", []):
		out.append(unit.items[int(i)])
	return out

func _run_intro() -> void:
	await get_tree().create_timer(0.35).timeout
	PSfx.play("whoosh", 0.6, -4.0)
	var tw := create_tween()
	tw.tween_property(self, "_door_y", 1.0, 0.9).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await tw.finished
	running = true

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_dragging = e.pressed
		if e.pressed:
			_target = e.position
		accept_event()
	elif e is InputEventMouseMotion and (_dragging or e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_target = e.position
		_idle_t = 0.0
		accept_event()

## How long the light has to rest on an object before you can make it out: the front row reads at a
## glance, the back row needs the beam held still.
func dwell_for(p) -> float:
	var row := int(p.o.get("row", 2))
	var d := 0.45 if row <= 0 else (0.26 if row == 1 else 0.15)
	if int(p.o.get("tier", 0)) > 0:
		d -= 0.06
	if GameState.has_perk("keen_eye"):
		d *= 0.8
	return d

func _process(delta: float) -> void:
	_t = PatinaSettings.loop_time(_t + delta)
	_idle_t += delta
	if _idle_t > 1.6 and not _dragging and running and not PatinaSettings.less_motion:
		# drift slowly so the beam never looks frozen
		_target += Vector2(sin(_t * 0.9) * 60.0, cos(_t * 0.7) * 20.0) * delta
	_target.x = clampf(_target.x, _w.position.x + 40.0, _w.end.x - 40.0)
	_target.y = clampf(_target.y, _w.position.y + 160.0, 715.0)
	_light = _light.lerp(_target, 1.0 - exp(-delta * 12.0))
	# the battery is going: the beam gets a little shaky and dim in the last second and a half
	_flicker = 1.0
	if running and time_left < 1.5:
		_flicker = 0.9 if PatinaSettings.less_motion else 0.82 + 0.18 * absf(sin(_t * 23.0) * sin(_t * 7.3))
	var rad := BEAM_R * _flicker + 2.0 * sin(_t * 9.0)
	_mat.set_shader_parameter("light", _light - _w.position)
	_mat.set_shader_parameter("radius", rad)
	_mat.set_shader_parameter("rect_size", _w.size)
	_mat.set_shader_parameter("origin", _lens_pos() - _w.position)
	if running:
		time_left = maxf(0.0, time_left - delta)
		var best: Object = null
		var best_d := 1e9
		for p in _objs:
			var c: Vector2 = p.art_center_global() - global_position
			var d := ((c - _light) * Vector2(1.0, 1.25)).length()
			if d < rad * 0.5 and not spotted.has(int(p.o.ci)):
				_expo[p] = float(_expo.get(p, 0.0)) + delta
				if d < best_d:
					best_d = d
					best = p
				if _expo[p] >= dwell_for(p):
					_spot(p)
			elif _expo.has(p) and not spotted.has(int(p.o.ci)):
				# looking away loses the focus quickly
				_expo[p] = maxf(0.0, float(_expo[p]) - delta * 1.5)
		_focus = best
		_focus_k = clampf(float(_expo.get(best, 0.0)) / dwell_for(best), 0.0, 1.0) if best else 0.0
		if time_left <= 0.0 and not _ended:
			_end()
	_fx.queue_redraw()
	_hud.queue_redraw()
	_door.queue_redraw()

func _spot(p) -> void:
	var c := int(p.o.ci)
	spotted.append(c)
	var note: String = AData.peek_note(p.o, unit.items)
	var top: Vector2 = p.position + Vector2(p.size.x * 0.5, -6)
	_notes.append({"pos": top, "text": note, "t": 0.0, "age": 0.0, "glint": bool(p.o.get("glint", false))})
	PSfx.play("blip", 1.4, -10.0)

func _end() -> void:
	_ended = true
	running = false
	for n in _notes:
		n.age = maxf(float(n.age), 2.0)
	_flash = 1.0
	_focus = null
	PSfx.play("whoosh", 0.5, -2.0)
	var tw := create_tween()
	tw.tween_property(self, "_door_y", 0.0, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await tw.finished
	await get_tree().create_timer(0.9).timeout
	finished.emit(spotted)

## Shot/test helper: point the torch somewhere (screen coordinates, like art_center_global()).
func aim(p: Vector2) -> void:
	p -= global_position
	_target = p
	_light = p
	_idle_t = 0.0

# ------------------------------------------------------------------------------------------- drawing
const HAND_BASE := Vector2(1090, 760)

func _lens_pos() -> Vector2:
	var dirv := (_light - HAND_BASE).normalized()
	return HAND_BASE + dirv * 214.0

func _beam_a(p: Vector2) -> float:
	var d := ((p - _light) * Vector2(1.0, 1.25)).length()
	return clampf(1.0 - (d - 30.0) / 80.0, 0.0, 1.0) * _flicker

func _list_slot(i: int) -> Vector2:
	return Vector2(1024, 118 + mini(i, 10) * 27)

func _draw_fx() -> void:
	var dt := get_process_delta_time()
	# dust motes drifting through the beam (and faintly along the cone back to the lens)
	var lens := _lens_pos()
	for m in _motes:
		var p: Vector2 = m[0] + Vector2(sin(_t * 0.4 + m[2]) * 14.0, fmod(_t * 6.0 * m[1], 60.0) - 30.0)
		var a := _beam_a(p)
		var seg := Geometry2D.get_closest_point_to_segment(p, lens, _light)
		var cone := clampf(1.0 - p.distance_to(seg) / 26.0, 0.0, 1.0) * 0.45
		a = maxf(a, cone)
		if a > 0.0:
			_fx.draw_circle(p, m[1], Color(1.0, 0.92, 0.7, 0.6 * a))
	# glints: something catches the light
	for p in _objs:
		if not bool(p.o.get("glint", false)):
			continue
		var c: Vector2 = p.art_center_global() - global_position + Vector2(p.size.x * 0.22, -p.size.y * 0.3)
		var a := _beam_a(c)
		if a <= 0.0:
			continue
		var tw := 0.5 + 0.5 * sin(_t * 7.0 + int(p.o.ci))
		var r := 10.0 + 8.0 * tw
		var col := Color(1.0, 0.95, 0.75, a * (0.5 + 0.5 * tw))
		_fx.draw_line(c - Vector2(r, 0), c + Vector2(r, 0), col, 2.0)
		_fx.draw_line(c - Vector2(0, r * 1.3), c + Vector2(0, r * 1.3), col, 2.0)
		_fx.draw_circle(c, 3.0, col)
	# focus ring: the beam is resolving something (fills while you hold still on it)
	if _focus and is_instance_valid(_focus) and _focus_k > 0.05 and running:
		var fc: Vector2 = _focus.art_center_global() - global_position
		var fr := 30.0
		_fx.draw_arc(fc, fr, 0, TAU, 40, Color(0, 0, 0, 0.35), 7.0, true)
		_fx.draw_arc(fc, fr, -PI * 0.5, -PI * 0.5 + TAU * _focus_k, 40, Color(Palette.GLOW, 0.95), 5.0, true)
		if int(_focus.o.get("row", 2)) <= 0:
			_fx.draw_string(Palette.font_ui_black, fc + Vector2(-34, fr + 22), "HOLD...", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Palette.GLOW, 0.9))
	# fresh notes pop over the object, then shrink and slide into the "what you saw" list (HUD)
	for i in _notes.size():
		var n: Dictionary = _notes[i]
		n.t = minf(1.0, float(n.t) + dt * 5.0)
		n.age = float(n.age) + dt
		var age := float(n.age)
		if age > 1.45:
			continue
		var txt: String = n.text
		var fs := 19
		var w := Palette.font_hand.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 22
		var pos: Vector2 = n.pos
		pos.x = clampf(pos.x, w * 0.5 + 8, 1000 - w * 0.5)
		pos.y = maxf(pos.y, 210.0)
		var home := Vector2(pos.x, pos.y - 19)
		var dest := _list_slot(i) + Vector2(w * 0.5 * 0.7, -6)
		var fly := clampf((age - 0.8) / 0.6, 0.0, 1.0)
		fly = fly * fly * (3.0 - 2.0 * fly)
		var c := home.lerp(dest, fly)
		var s := float(n.t) * lerpf(1.0, 0.7, fly)
		var a := 1.0 - clampf((age - 1.3) / 0.15, 0.0, 1.0)
		var rr := Rect2(Vector2(-w * 0.5, -15), Vector2(w, 30))
		_fx.draw_set_transform(c, (int(pos.x) % 7 - 3) * 0.012 * (1.0 - fly), Vector2(s, s))
		_fx.draw_rect(Rect2(rr.position + Vector2(2, 3), rr.size), Color(0, 0, 0, 0.3 * a))
		_fx.draw_rect(rr, Color(Palette.PAPER_LIGHT, a))
		_fx.draw_rect(rr, Color(Palette.INK, a), false, 1.5)
		_fx.draw_string(Palette.font_hand, Vector2(rr.position.x + 11, 7), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#3a2c22", a))
		if n.glint:
			PIcons.draw(_fx, "sparkle", Vector2(rr.end.x - 2, rr.position.y + 2), 16, Color(Palette.BRASS_DARK, a))
		_fx.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	_draw_torch()
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - dt * 2.0)

## Your hand and the flashlight, coming in from the bottom right, aimed at the beam.
func _draw_torch() -> void:
	var dirv := (_light - HAND_BASE).normalized()
	var ang := dirv.angle()
	var ci := _fx
	ci.draw_set_transform(HAND_BASE, ang, Vector2.ONE)
	# sleeve + wrist
	var sleeve := Color("#3f5a6b")
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-120, -46), Vector2(20, -38), Vector2(24, 40), Vector2(-120, 52)]), sleeve)
	ci.draw_polyline(PackedVector2Array([Vector2(-120, -46), Vector2(20, -38), Vector2(24, 40), Vector2(-120, 52)]), Palette.INK, 3.0)
	ci.draw_line(Vector2(6, -38), Vector2(10, 40), Color(0, 0, 0, 0.25), 6.0)
	# barrel (dark anodised tube with knurled grip)
	var body := Color("#2f3439")
	ci.draw_rect(Rect2(20, -19, 150, 38), body)
	for k in 9:
		ci.draw_line(Vector2(40 + k * 9, -19), Vector2(40 + k * 9, 19), Color(0, 0, 0, 0.35), 2.0)
	ci.draw_line(Vector2(22, -11), Vector2(168, -11), Color(1, 1, 1, 0.16), 4.0)
	ci.draw_rect(Rect2(20, -19, 150, 38), Palette.INK, false, 3.0)
	# head: flared bezel
	var head := PackedVector2Array([Vector2(170, -19), Vector2(200, -31), Vector2(212, -31), Vector2(212, 31), Vector2(200, 31), Vector2(170, 19)])
	ci.draw_colored_polygon(head, Color("#4a5056"))
	ci.draw_line(Vector2(176, -16), Vector2(204, -27), Color(1, 1, 1, 0.22), 3.0)
	var hp := head.duplicate()
	hp.append(head[0])
	ci.draw_polyline(hp, Palette.INK, 3.0)
	# lens glow
	var gl := Color(1.0, 0.92, 0.65, 0.9 * _flicker)
	Palette.draw_glow(ci, Vector2(214, 0), 70.0 * _flicker, Color(1.0, 0.85, 0.5, 0.32 * _flicker), 6)
	ci.draw_rect(Rect2(208, -29, 7, 58), gl)
	ci.draw_line(Vector2(212, -27), Vector2(212, 27), Color(1, 1, 1, 0.9 * _flicker), 3.0)
	# thumb on the switch
	ci.draw_rect(Rect2(118, -27, 22, 9), Color("#b84a3a"))
	ci.draw_rect(Rect2(118, -27, 22, 9), Palette.INK, false, 2.0)
	# fingers wrapped round the grip (four knuckles under the barrel) + thumb over the top
	var skin := Color("#d9a27c")
	var skin_d := Color("#b97f5c")
	for k in 4:
		var fc := Vector2(48 + k * 21, 20)
		ci.draw_circle(fc, 13, skin)
		ci.draw_arc(fc, 13, 0.1, PI - 0.1, 16, Palette.INK, 2.5, true)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(20, -24), Vector2(110, -26), Vector2(124, -14), Vector2(110, -4), Vector2(20, 26), Vector2(4, 0)]), skin)
	ci.draw_polyline(PackedVector2Array([Vector2(20, -24), Vector2(110, -26), Vector2(124, -14), Vector2(110, -4)]), Palette.INK, 2.5)
	ci.draw_line(Vector2(60, -20), Vector2(100, -20), skin_d, 2.0)
	ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_door() -> void:
	# roll-up door: corrugated steel, slides up into the header
	var x0 := _w.position.x
	var x1 := _w.end.x
	var top := _w.position.y
	var h := lerpf(720.0, top, _door_y)
	if h <= top + 1.0:
		return
	var col := Color("#b3473a")
	_door.draw_rect(Rect2(x0, top, x1 - x0, h - top), col.darkened(0.1))
	var y := h
	var i := 0
	while y > top:
		var band := Rect2(x0, y - 26, x1 - x0, 26)
		_door.draw_rect(band, col if i % 2 == 0 else col.darkened(0.12))
		_door.draw_line(Vector2(x0, y - 26), Vector2(x1, y - 26), Color(Palette.INK, 0.45), 2.0)
		_door.draw_line(Vector2(x0, y - 22), Vector2(x1, y - 22), Color(1, 0.85, 0.7, 0.18), 2.0)
		y -= 26
		i += 1
	# bottom bar + handle
	_door.draw_rect(Rect2(x0, h - 18, x1 - x0, 18), Color("#6b6460"))
	_door.draw_line(Vector2(x0, h - 18), Vector2(x1, h - 18), Palette.INK, 3.0)
	_door.draw_rect(Rect2(600, h - 52, 80, 24), Color("#9a948e"))
	_door.draw_rect(Rect2(600, h - 52, 80, 24), Palette.INK, false, 3.0)
	_door.draw_string(Palette.font_ui_black, Vector2(70, h - 66), "UNIT " + str(unit.get("label", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 0.95, 0.85, 0.5))

func _draw_hud() -> void:
	# timer: a flashlight battery ring at the top centre + caption
	var c := Vector2(640, 64)
	var frac := time_left / seconds if seconds > 0.0 else 0.0
	_hud.draw_circle(c, 44, Color(Palette.NIGHT, 0.85))
	_hud.draw_arc(c, 36, -PI * 0.5, -PI * 0.5 + TAU * frac, 48, Palette.GLOW if frac > 0.3 else Palette.DANGER.lightened(0.2), 8.0, true)
	_hud.draw_arc(c, 44, 0, TAU, 48, Palette.BRASS, 3.0, true)
	var s := "%.1f" % time_left if time_left < 3.0 and running else "%d" % ceili(time_left)
	var fs := 28
	var ts := Palette.font_ui_black.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	_hud.draw_string(Palette.font_ui_black, c + Vector2(-ts.x * 0.5, 10), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.PAPER if frac > 0.3 else Palette.DANGER.lightened(0.4))
	var cap := "Drag the light. Hold it still to make things out." if running or _door_y < 1.0 else "Door's coming down..."
	if _ended:
		cap = "Time's up — door's down!"
	var r := Rect2(c.x - 270, 118, 540, 40)
	Palette.draw_paper(_hud, r, 31, Palette.PAPER, {"amp": 2.0, "shadow": 0.6})
	var fs2 := 19
	var tw := Palette.font_ui_bold.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
	_hud.draw_string(Palette.font_ui_bold, Vector2(c.x - tw * 0.5, 145), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Palette.INK)
	# unit label (left)
	var lab := "Unit %s  ·  %s" % [unit.get("label", ""), unit.get("size_label", "")]
	Palette.draw_paper(_hud, Rect2(20, 26, 330, 50), 7, Palette.PAPER, {"amp": 2.0, "shadow": 0.6})
	_hud.draw_string(Palette.font_title_bold, Vector2(38, 60), lab, HORIZONTAL_ALIGNMENT_LEFT, 300, 24, Palette.INK)
	var back := total - _objs.size()
	if back > 0:
		var dr := Rect2(20, 92, 330, 64)
		Palette.draw_paper(_hud, dr, 17, Palette.PAPER, {"amp": 2.0, "shadow": 0.6})
		_hud.draw_string(Palette.font_hand, dr.position + Vector2(14, 27), "It goes back further than", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#3a2c22"))
		_hud.draw_string(Palette.font_hand, dr.position + Vector2(14, 52), "your light can reach... (%d more)" % back, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#3a2c22"))
	# the notebook on the right: spotted count + the list (a note joins it once its pop has flown in)
	var landed: Array = []
	for n in _notes:
		if float(n.age) >= 1.38:
			landed.append(n)
	var shown: Array = landed.slice(maxi(0, landed.size() - 11))
	var lr := Rect2(1010, 26, 250, 80 + maxi(1, shown.size()) * 27)
	Palette.draw_paper(_hud, lr, 23, Palette.PAPER_LIGHT, {"amp": 2.0, "shadow": 0.6})
	PIcons.draw(_hud, "eye", Vector2(lr.position.x + 30, lr.position.y + 26), 24, Palette.TEAL)
	_hud.draw_string(Palette.font_ui_black, lr.position + Vector2(52, 34), "Spotted %d / %d" % [spotted.size(), total], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Palette.INK)
	_hud.draw_line(lr.position + Vector2(14, 50), lr.position + Vector2(lr.size.x - 14, 50), Color(Palette.BRASS_DARK, 0.5), 1.5)
	_hud.draw_string(Palette.font_ui_black, lr.position + Vector2(14, 70), "WHAT YOU SAW", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.ink(Palette.TEAL))
	if shown.is_empty():
		_hud.draw_string(Palette.font_hand, Vector2(lr.position.x + 14, lr.position.y + 98), "nothing yet...", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.INK_SOFT)
	for i in shown.size():
		var nt: Dictionary = shown[i]
		var y := lr.position.y + 98 + i * 27
		_hud.draw_string(Palette.font_hand, Vector2(lr.position.x + 14, y), "• " + str(nt.text), HORIZONTAL_ALIGNMENT_LEFT, 214, 18, Color("#3a2c22"))
		if nt.glint:
			PIcons.draw(_hud, "sparkle", Vector2(lr.end.x - 12, y - 7), 13, Palette.BRASS_DARK)
