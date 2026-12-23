extends Control
## P6: one item standing in a display (thrift shelf, dig bin, Albright's cabinet...).
## Shows the item art with its condition look, a soft contact shadow, an optional keen-eye glint,
## and emits `tapped(self)`. place(bottom_centre) stands it on a surface line.

signal tapped(node: Control)

var inst: Dictionary = {}
var key := ""
var px := 150.0
var glint := false
var shadow := true
var tilt := 0.0
var art: TextureRect
var bounds := Rect2(0.12, 0.12, 0.76, 0.76)
var _t := 0.0
var _pop := 0.0
var _fx: Control
var _under: Control
var _rim: TextureRect
## Optional: a node with swipe_begin/swipe_move/swipe_end(global_pos). When set, a press that turns
## into a drag is handed to it (so you can swipe a crowded shelf), and a tap fires on release instead.
var swipe_to: Object = null
var _down := false
var _swiping := false
var _dp := Vector2.ZERO
static var _rim_shader: Shader

func setup(i: Dictionary, size_px: float, with_glint := false) -> void:
	inst = i
	px = size_px
	glint = with_glint
	bounds = load("res://scenes/venues/thrift/p6_kit.gd").art_bounds(str(i.get("id", "")))
	_t = randf() * 6.0
	custom_minimum_size = Vector2(px, px)
	size = Vector2(px, px)
	pivot_offset = Vector2(px * bounds.get_center().x, px * bounds.end.y)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if glint:
		_build_rim()
	art = TextureRect.new()
	art.texture = ItemDB.thumb(str(inst.get("id", "")), 256 if px > 120 else 128)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ItemDB.apply_look(art, inst)
	add_child(art)
	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.size = Vector2(px, px)
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	rotation = tilt

## Stand the item with the bottom of its visible art on `p`.
func place(p: Vector2) -> void:
	position = p - Vector2(px * bounds.get_center().x, px * (bounds.end.y - 0.01))

func base_point() -> Vector2:
	return position + Vector2(px * bounds.get_center().x, px * bounds.end.y)

## Visible art rect in local coordinates.
func visible_rect() -> Rect2:
	return Rect2(bounds.position * px, bounds.size * px)

func refresh_look() -> void:
	ItemDB.apply_look(art, inst)

func _has_point(p: Vector2) -> bool:
	var r := visible_rect()
	r = r.grow_individual(maxf(0.0, (72.0 - r.size.x) * 0.5), maxf(0.0, (72.0 - r.size.y) * 0.5), maxf(0.0, (72.0 - r.size.x) * 0.5), maxf(0.0, (72.0 - r.size.y) * 0.5))
	return r.has_point(p)

func _gui_input(e: InputEvent) -> void:
	if swipe_to != null:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if e.pressed:
				_down = true
				_swiping = false
				_dp = e.global_position
			elif _down:
				_down = false
				if _swiping:
					swipe_to.swipe_end(e.global_position)
				else:
					pop()
					tapped.emit(self)
		elif e is InputEventMouseMotion and _down:
			accept_event()
			if not _swiping and e.global_position.distance_to(_dp) > 22.0:
				_swiping = true
				swipe_to.swipe_begin(_dp)
			if _swiping:
				swipe_to.swipe_move(e.global_position)
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pop()
		tapped.emit(self)

## keen_eye rim-light: a warm gold outline hugging the piece's silhouette plus a soft halo behind it,
## so the "something about this one" read survives a still frame.
func _build_rim() -> void:
	if _rim_shader == null:
		_rim_shader = Shader.new()
		_rim_shader.code = """shader_type canvas_item;
uniform vec4 rim : source_color = vec4(1.0, 0.8, 0.35, 1.0);
uniform float w = 0.022;
uniform float k = 1.0;
void fragment() {
	float a = 0.0;
	float b = 0.0;
	for (int i = 0; i < 16; i++) {
		float an = float(i) * 0.392699;
		vec2 d = vec2(cos(an), sin(an));
		a = max(a, texture(TEXTURE, UV + d * w).a);
		b = max(b, texture(TEXTURE, UV + d * w * 2.2).a);
	}
	COLOR = vec4(rim.rgb, clamp(a * 0.95 + b * 0.35, 0.0, 1.0) * rim.a * k);
}"""
	_under = Control.new()
	_under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_under.size = Vector2(px, px)
	_under.draw.connect(func():
		var vr := visible_rect()
		var br := 0.5 + 0.5 * sin(_t * 2.2)
		Palette.draw_glow(_under, vr.get_center() + Vector2(0, vr.size.y * 0.08), maxf(vr.size.x, vr.size.y) * 0.62, Color(1.0, 0.86, 0.5, 0.3 + 0.12 * br)))
	add_child(_under)
	_rim = TextureRect.new()
	_rim.texture = ItemDB.thumb(str(inst.get("id", "")), 256 if px > 120 else 128)
	_rim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rim.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = _rim_shader
	m.set_shader_parameter("w", clampf(5.0 / px, 0.012, 0.04))
	_rim.material = m
	add_child(_rim)

func pop() -> void:
	var tw := create_tween()
	scale = Vector2(1.08, 0.94)
	tw.tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	if glint:
		_t = PatinaSettings.loop_time(_t + delta)
		_fx.queue_redraw()
		if _under:
			_under.queue_redraw()
		if _rim:
			(_rim.material as ShaderMaterial).set_shader_parameter("k", 0.72 + 0.28 * sin(_t * 2.2))

func _draw_fx() -> void:
	if not glint:
		return
	# keen eye: two little resting twinkles that never go out (so a still frame shows it), and every ~3.4 s
	# a bright burst: a star flares on the piece's shoulder and sparks fly off it.
	var vr := visible_rect()
	var r := maxf(24.0, px * 0.16)
	var p := vr.position + Vector2(vr.size.x * 0.8, vr.size.y * 0.18)
	var breathe := 0.5 + 0.5 * sin(_t * 3.0)
	_twinkle(p, r * (0.5 + 0.12 * breathe), Color(1, 0.97, 0.82, 0.85))
	_fx.draw_circle(p, r * 0.1, Color(1, 1, 1, 0.9))
	var p2 := vr.position + Vector2(vr.size.x * 0.22, vr.size.y * 0.62)
	_twinkle(p2, r * (0.3 + 0.1 * (1.0 - breathe)), Color(1, 0.95, 0.75, 0.75))
	var cyc := fmod(_t, 3.4)
	if cyc < 0.9:
		var k := cyc / 0.9
		var a := 1.0 - k
		Palette.draw_glow(_fx, p, r * (1.2 + 1.6 * k), Color(1.0, 0.88, 0.5, 0.55 * a))
		_twinkle(p, r * (1.0 + 0.8 * sin(k * PI)), Color(1.0, 0.98, 0.86, a))
		for i in 7:
			var an := float(i) / 7.0 * TAU + 0.4
			var q := p + Vector2(cos(an), sin(an)) * r * (0.6 + 2.6 * k)
			_twinkle(q, r * 0.22 * a, Color(1, 0.95, 0.7, a))

func _twinkle(c: Vector2, r: float, col: Color) -> void:
	if r <= 0.5:
		return
	var w := r * 0.18
	_fx.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(w, -w), c + Vector2(r, 0), c + Vector2(w, w),
		c + Vector2(0, r), c + Vector2(-w, w), c + Vector2(-r, 0), c + Vector2(-w, -w)]), col)
