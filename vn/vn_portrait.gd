class_name VNPortrait
extends Control
## One person on the VN stage. Loads art/characters/<id>/<expr>.svg (see PersonArt). The control is the
## head-and-chest box the stage is laid out by; the drawing carries on past its sides and bottom.
##
## falls back to the neutral pose, then to a tasteful silhouette in the character's colour.
## Handles expression crossfades, idle bob/breathing and speaking focus (highlight vs dim).

const CANVAS := Vector2(600, 900)   # PersonArt.BUST: what the stage positions
## On-stage scale: at 0.76 the bust reads from the crown down to mid-chest above the dialogue
## box, so signature props (Dot's loupe, Benny's phone, Vivian's pearls) stay in view.
const DISPLAY_SCALE := 0.76

## Focus shader. Listeners are pushed back into the scene: ~20-25% darker (full multiply, only the
## very darkest outline tones are spared), lightly desaturated and shifted a touch blue-grey (a
## neutral "inactive" state, so skin tones stay true). The speaker gets full value plus a soft outer glow in their cast colour and a thin
## sunlit inner rim on the side facing stage centre (the back-glow behind them is a separate node).
const _SHADER = """
shader_type canvas_item;
uniform float desat : hint_range(0.0, 1.0) = 0.0;
uniform float dim : hint_range(0.0, 1.0) = 1.0;
uniform vec4 shade : source_color = vec4(1.0);
uniform vec4 shadow_col : source_color = vec4(0.36, 0.39, 0.47, 1.0);
uniform float shadow_mix : hint_range(0.0, 1.0) = 0.0;
uniform float rim : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.82, 0.5, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.82, 0.5, 1.0);
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec4 c = tex * COLOR;
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, vec3(l), desat);
	float k = mix(1.0, dim, smoothstep(0.0, 0.18, l));
	c.rgb *= k * shade.rgb;
	c.rgb = mix(c.rgb, shadow_col.rgb * (0.6 + l), shadow_mix);
	if (rim > 0.001) {
		// soft outer glow: two rings of samples, the outer one fainter
		float a1 = 0.0;
		float a2 = 0.0;
		for (int i = 0; i < 12; i++) {
			float ang = float(i) * 0.5236;
			vec2 dir = vec2(cos(ang), sin(ang));
			a1 = max(a1, texture(TEXTURE, UV + dir * TEXTURE_PIXEL_SIZE * 5.0).a);
			a2 = max(a2, texture(TEXTURE, UV + dir * TEXTURE_PIXEL_SIZE * 12.0).a);
		}
		float outer = clamp(max(a1, a2 * 0.45) - tex.a, 0.0, 1.0);
		// inner rim: a thin sunlit edge just inside the outline on the side facing stage centre
		// (+x in texture space is always toward centre, since right-side busts are mirrored)
		vec2 d = vec2(TEXTURE_PIXEL_SIZE.x * 11.0, -TEXTURE_PIXEL_SIZE.y * 5.0);
		float ahead = texture(TEXTURE, UV + d).a;
		float band = tex.a * (1.0 - ahead) * smoothstep(0.14, 0.32, l) * rim;
		c.rgb = mix(c.rgb, c.rgb * 0.55 + rim_color.rgb * 0.62, band * 0.75);
		float g = outer * rim * COLOR.a;
		float oa = c.a + g * (1.0 - c.a);
		if (oa > 0.0001) {
			c.rgb = (c.rgb * c.a + glow_color.rgb * g * (1.0 - c.a)) / oa;
		}
		c.a = oa;
	}
	COLOR = c;
}
"""
static var _shader_res: Shader

var id := ""
var expr := "neutral"
var color := Palette.INK_SOFT
var focus := "neutral"       # "speaking" | "dim" | "neutral"
var _cur: Control
var _glow: TextureRect
var _phase := randf() * TAU
var _t := 0.0
var _focus_scale := 1.0
var _focus_dy := 0.0
var _focus_dx := 0.0
var _pop := 0.0
var _desat := 0.0
var _dim := 1.0
var _rim := 0.0
var _smix := 0.0
var _shade := Color(1, 1, 1)
var _focus_tw: Tween
var _pop_tw: Tween
var bob := true
var base_y := 0.0
## Stage x (left edge) set by the VN runner. When NAN, position.x is left alone (e.g. title key art).
var base_x := NAN
## 1 = as drawn (facing right), -1 = mirrored (used on the right half so everyone faces centre).
var facing := 1.0
var _turn_to := 1.0          # the side being turned to; `facing` gets there with the tween
var _turn_tw: Tween
## Extra uniform scale for using a portrait outside the VN stage (e.g. title key art).
var stage_scale := 1.0
## Stage depth: "" (normal), "close" (stepped toward the camera), "far" (further back).
var depth := ""
var _depth_scale := 1.0
var _depth_dy := 0.0
## Stage-direction offsets (shake / hop / lean), all tweened back to zero.
var _shake := 0.0
var _hop := 0.0
var _lean := 0.0
var _mat: ShaderMaterial

func setup(char_id: String, e: String) -> void:
	id = char_id
	color = Palette.cast_color(id) if Palette.cast.has(id) else Color("#8a7690")
	size = CANVAS * DISPLAY_SCALE
	pivot_offset = Vector2(size.x * 0.5, size.y)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _shader_res == null:
		_shader_res = Shader.new()
		_shader_res.code = _SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = _shader_res
	_mat.set_shader_parameter("glow_color", color.lightened(0.25))
	material = _mat
	_glow = TextureRect.new()
	_glow.texture = _glow_texture()
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.position = Vector2(-0.12, 0.02) * size
	_glow.size = Vector2(1.24, 0.78) * size
	_glow.modulate = Color(color.lightened(0.1), 0.0)
	add_child(_glow)
	_cur = _make_layer(e if e != "" else "neutral")
	expr = e if e != "" else "neutral"
	add_child(_cur)

static var _glow_tex: Texture2D
## Soft radial back-glow (white; tinted per character via modulate). Not affected by the focus shader.
static func _glow_texture() -> Texture2D:
	if _glow_tex:
		return _glow_tex
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.32), Color(1, 1, 1, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.42)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 128
	gt.height = 128
	_glow_tex = gt
	return gt

static func portrait_path(char_id: String, e: String) -> String:
	var dir := str(Palette.cast_info(char_id).get("portrait_dir", "res://art/characters/%s/" % char_id))
	if dir == "":
		dir = "res://art/characters/%s/" % char_id
	if not dir.ends_with("/"):
		dir += "/"
	return dir + e + ".svg"

static func find_texture(char_id: String, e: String) -> Texture2D:
	for ex in [e, "neutral"]:
		var p := portrait_path(char_id, ex)
		if ResourceLoader.exists(p):
			var t = load(p)
			if t is Texture2D:
				return t
	return null

func has_art() -> bool:
	return _cur is TextureRect

func _make_layer(e: String) -> Control:
	var tex := find_texture(id, e)
	var n: Control
	if tex:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		n = tr
	else:
		var s := _Silhouette.new()
		s.char_id = id
		s.color = color
		s.expr = e
		n = s
	n.use_parent_material = true
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.set_anchors_preset(Control.PRESET_FULL_RECT)
	if tex:
		var r := PersonArt.figure_rect(Vector2.ZERO, DISPLAY_SCALE)
		n.set_anchors_preset(Control.PRESET_TOP_LEFT)
		n.position = r.position
		n.size = r.size
	return n

## Changes expression with a crossfade. Unless `react` is false, the new expression also plays its
## default stage reaction: laugh -> hop, surprised -> pop + small shake, annoyed -> small lean back,
## worried -> small shrink back; anything else -> a tiny nod.
func set_expr(e: String, instant := false, react := true) -> void:
	if e == "" or e == expr:
		return
	expr = e
	var nxt := _make_layer(e)
	add_child(nxt)
	if instant:
		_cur.queue_free()
		_cur = nxt
		return
	nxt.modulate.a = 0.0
	var old := _cur
	_cur = nxt
	var tw := create_tween()
	tw.tween_property(nxt, "modulate:a", 1.0, 0.16)
	tw.tween_callback(old.queue_free)
	if react:
		react_to(e)

func react_to(e: String) -> void:
	match e:
		"laugh":
			hop(1.0)
		"surprised":
			pop(1.6)
			shake(0.6)
		"annoyed":
			lean(-0.7)
		"worried":
			lean(-0.35)
		_:
			hop(0.35)

## Stage directions -----------------------------------------------------------------------------

## A springy vertical hop. strength 1 ~ 22 px (two bounces).
func hop(strength := 1.0) -> void:
	if PatinaSettings.less_motion:
		return
	var tw := create_tween()
	tw.tween_property(self, "_hop", strength, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_hop", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if strength >= 0.9:
		tw.tween_property(self, "_hop", strength * 0.45, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "_hop", 0.0, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

## Horizontal shake that decays. strength 1 ~ 14 px.
func shake(strength := 1.0) -> void:
	_shake = strength

## Lean toward (+) or away from (-) stage centre, then settle back. amount 1 ~ 3.5 degrees + 26 px.
## hold > 0 keeps the lean for that many seconds before easing back.
func lean(amount := 1.0, hold := 0.5) -> void:
	var tw := create_tween()
	tw.tween_property(self, "_lean", amount, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(self, "_lean", 0.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## Step toward the camera ("close"), back ("far") or to the normal mark ("").
func set_depth(d: String, instant := false) -> void:
	depth = d
	var sc := 1.0
	var dy := 0.0
	match d:
		"close":
			sc = 1.16
			dy = 70.0
		"far":
			sc = 0.86
			dy = -30.0
	if instant or PatinaSettings.less_motion:
		_depth_scale = sc
		_depth_dy = dy
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "_depth_scale", sc, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_depth_dy", dy, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## Turn to face left (-1) or right (1), with a quick squash so it reads as a turn.
func set_facing(f: float, instant := false) -> void:
	if is_equal_approx(f, _turn_to) and not instant:
		return
	_turn_to = f
	if _turn_tw:
		_turn_tw.kill()
	if instant or is_equal_approx(f, facing):
		facing = f
		return
	_turn_tw = create_tween()
	_turn_tw.tween_property(self, "facing", 0.0, 0.1).set_trans(Tween.TRANS_SINE)
	_turn_tw.tween_property(self, "facing", f, 0.12).set_trans(Tween.TRANS_SINE)

## Focus states. "speaking": full value, scale 1, cast-colour back-glow and rim.
## "dim" (listening): ~22% darker, lightly desaturated, slight blue-grey shift, scale 0.95, 14 px down and nudged
## back toward the screen edge. "neutral" (narration / nobody on stage talking): nearly full.
func set_focus(f: String, instant := false) -> void:
	if f == focus and not instant:
		return
	var was := focus
	focus = f
	var sh := Color(1, 1, 1)
	var sc := 1.0
	var dy := 0.0
	var dx := 0.0
	var ds := 0.0
	var dm := 1.0
	var rm := 0.0
	var sm := 0.0
	match f:
		"speaking":
			rm = 1.0
		"dim":
			# neutral 'inactive': lower value with a slight blue-grey shift (no brown multiply, so skin
			# tones stay true)
			dm = 0.78
			sh = Color(0.94, 0.96, 1.0)
			sc = 0.95
			dy = 14.0
			dx = -14.0
			ds = 0.14
			sm = 0.12
		_:
			dm = 0.95
			sc = 0.98
			dy = 4.0
	if _focus_tw:
		_focus_tw.kill()
	if instant:
		_shade = sh
		_focus_scale = sc
		_focus_dy = dy
		_focus_dx = dx
		_desat = ds
		_dim = dm
		_rim = rm
		_smix = sm
		return
	_focus_tw = create_tween().set_parallel(true)
	_focus_tw.tween_property(self, "_shade", sh, 0.24)
	_focus_tw.tween_property(self, "_desat", ds, 0.24)
	_focus_tw.tween_property(self, "_dim", dm, 0.24)
	_focus_tw.tween_property(self, "_smix", sm, 0.24)
	_focus_tw.tween_property(self, "_rim", rm, 0.28)
	_focus_tw.tween_property(self, "_focus_scale", sc, 0.3).set_trans(Tween.TRANS_SINE)
	_focus_tw.tween_property(self, "_focus_dy", dy, 0.3).set_trans(Tween.TRANS_SINE)
	_focus_tw.tween_property(self, "_focus_dx", dx, 0.3).set_trans(Tween.TRANS_SINE)
	if f == "speaking" and was != "speaking":
		pop()

## A small forward hop + scale pop: "this person is talking now".
func pop(strength := 1.0) -> void:
	if PatinaSettings.less_motion:
		return
	if _pop_tw:
		_pop_tw.kill()
	_pop_tw = create_tween()
	_pop_tw.tween_property(self, "_pop", strength, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pop_tw.tween_property(self, "_pop", 0.0, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	_t = PatinaSettings.loop_time(_t + delta)
	var breathe := sin(_t * 1.7 + _phase) if bob else 0.0
	var s := _focus_scale * _depth_scale * (1.0 + _pop * 0.025) * stage_scale
	var fx := facing if absf(facing) > 0.02 else 0.02
	var side := signf(facing) if facing != 0.0 else 1.0
	scale = Vector2(s * fx * (1.0 - breathe * 0.002), s * (1.0 + breathe * 0.005))
	rotation = deg_to_rad(_lean * 3.5) * side
	position.y = base_y + _focus_dy + _depth_dy + (sin(_t * 0.9 + _phase) * 2.5 if bob else 0.0) - _hop * 22.0 - _pop * 7.0 + absf(_lean) * 4.0
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 2.2)
	if not is_nan(base_x):
		var sx := sin(_t * 70.0) * 14.0 * _shake
		# "back" for a listener = toward their own screen edge; lean moves toward centre
		position.x = base_x + (_focus_dx - 0.0) * side + _lean * 26.0 * side + sx
	if _glow:
		_glow.modulate.a = _rim * 0.8
	if _mat:
		_mat.set_shader_parameter("desat", _desat)
		_mat.set_shader_parameter("shade", _shade)
		_mat.set_shader_parameter("dim", _dim)
		_mat.set_shader_parameter("rim", _rim)
		_mat.set_shader_parameter("shadow_mix", _smix)


## Placeholder silhouette (used until the real portrait art lands): a soft, gradient-shaded bust
## in the character's colour with a golden rim light, the character's signature prop shapes and a
## "?" badge. No face is drawn.
class _Silhouette extends Control:
	var char_id := ""
	var color := Color.GRAY
	var expr := "neutral"
	var _flip_sign := 1.0

	func _process(_d: float) -> void:
		var p := get_parent()
		var f := 1.0
		if p and "facing" in p:
			f = signf(p.facing) if p.facing != 0.0 else 1.0
		if f != _flip_sign:
			_flip_sign = f
			queue_redraw()

	func _grad_poly(pts: PackedVector2Array, top: Color, bottom: Color, y0: float, y1: float) -> void:
		var cols := PackedColorArray()
		for q in pts:
			cols.append(top.lerp(bottom, clampf((q.y - y0) / (y1 - y0), 0.0, 1.0)))
		draw_polygon(pts, cols)

	func _ell_pts(c: Vector2, r: Vector2, n := 56) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in n:
			var a := TAU * i / n
			pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
		return pts

	func _draw() -> void:
		var k := size.x / 600.0
		draw_set_transform(Vector2.ZERO, 0, Vector2(k, k))
		# backlit "stranger in the doorway" treatment: deep cast-coloured shape, bright rim light
		var hi := color.darkened(0.3)
		var mid := color.darkened(0.48)
		var lo := color.darkened(0.7)
		var out := Color(color.darkened(0.78), 0.9)
		var rim := Color(Palette.GLOW, 0.9)
		# soft ground halo so the shape doesn't read as a cut-out
		for i in 6:
			var rr := 250.0 + i * 22.0
			draw_circle(Vector2(300, 560), rr, Color(color.lightened(0.4), 0.025))
		# torso: rounded shoulders, gradient top->bottom
		var torso := PackedVector2Array()
		var steps := 32
		for i in steps + 1:
			var t := float(i) / steps
			var x := lerpf(46, 554, t)
			var e := pow(absf(t - 0.5) * 2.0, 2.2)
			torso.append(Vector2(x, 560 + e * 120.0 - (1.0 - e) * 30.0))
		torso.append(Vector2(572, 900))
		torso.append(Vector2(28, 900))
		_grad_poly(torso, mid.lightened(0.1), lo, 520, 900)
		var tl := torso.duplicate()
		tl.append(torso[0])
		draw_polyline(tl, out, 4, true)
		# neck
		var neck := PackedVector2Array([Vector2(250, 400), Vector2(350, 400), Vector2(366, 548), Vector2(234, 548)])
		_grad_poly(neck, mid.darkened(0.15), lo.lightened(0.05), 430, 545)
		# collar V
		var v := PackedVector2Array([Vector2(232, 540), Vector2(300, 650), Vector2(368, 540), Vector2(345, 532), Vector2(300, 600), Vector2(255, 532)])
		draw_colored_polygon(v, lo.darkened(0.15))
		# head
		var head := _ell_pts(Vector2(300, 300), Vector2(110, 138))
		_grad_poly(head, hi, mid.darkened(0.1), 160, 440)
		var hl := head.duplicate()
		hl.append(head[0])
		draw_polyline(hl, out, 4, true)
		_props(hi, mid, lo, out)
		# golden-hour rim light down the near side (head, neck, shoulder)
		# outer outline to trace: the hair mass for generic customers, else the head ellipse
		var known := char_id in ["dot", "benny", "vivian", "gus", "marisol", "ike", "june"]
		var rc := Vector2(300, 300) if known else Vector2(300, 292)
		var rr := Vector2(110, 138) if known else Vector2(124, 148)
		var hr := PackedVector2Array()
		var hr2 := PackedVector2Array()
		for i in 25:
			var a := lerpf(PI * 0.66, PI * 1.36, i / 24.0)
			# traces the head outline itself (head ellipse is 110 x 138), with a soft bloom just outside
			hr.append(rc + Vector2(cos(a) * rr.x, sin(a) * rr.y))
			hr2.append(rc + Vector2(cos(a) * (rr.x + 6), sin(a) * (rr.y + 6)))
		draw_polyline(hr2, Color(Palette.GLOW, 0.3), 9, true)
		draw_polyline(hr, rim, 5, true)
		var sr := PackedVector2Array()
		for i in range(1, 12):
			sr.append(torso[i] + Vector2(3, 5))
		draw_polyline(sr, rim, 5, true)
		# soft highlight on the crown
		for i in 5:
			draw_circle(Vector2(262, 236), 34.0 - i * 6.0, Color(1, 1, 1, 0.05))
		# "?" badge, kept fully inside the canvas and never mirrored
		var bc := Vector2(452, 742)
		draw_set_transform(bc * k, 0, Vector2(k * _flip_sign, k))
		draw_circle(Vector2(3, 5), 44, Color(Palette.INK, 0.22))
		draw_circle(Vector2.ZERO, 44, Palette.PAPER_LIGHT)
		draw_arc(Vector2.ZERO, 44, 0, TAU, 40, color.darkened(0.35), 4, true)
		draw_arc(Vector2.ZERO, 36, 0, TAU, 40, Color(color, 0.35), 2, true)
		var f: Font = Palette.font_title_black
		var w := f.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, 56).x
		draw_string(f, Vector2(-w * 0.5, 20), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 56, color.darkened(0.3))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

	func _ellipse(c: Vector2, r: Vector2, fill: Color, out: Color, a0 := 0.0, a1 := TAU, w := 4.0) -> void:
		var pts := PackedVector2Array()
		for i in 49:
			var a := lerpf(a0, a1, i / 48.0)
			pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
		draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		draw_polyline(pts, out, w, true)

	func _props(hi: Color, mid: Color, lo: Color, out: Color) -> void:
		match char_id:
			"dot":
				_ellipse(Vector2(300, 270), Vector2(136, 146), Color("#cfcacd"), out, PI * 0.95, PI * 2.05)
				draw_polyline(PackedVector2Array([Vector2(255, 545), Vector2(280, 690), Vector2(300, 720)]), Palette.BRASS, 4, true)
				draw_circle(Vector2(305, 745), 24, Palette.BRASS_DARK)
				draw_circle(Vector2(305, 745), 16, Color("#cfe3e6"))
			"benny":
				_ellipse(Vector2(300, 215), Vector2(120, 78), hi.darkened(0.1), out, PI, TAU)
				draw_colored_polygon(PackedVector2Array([Vector2(178, 215), Vector2(422, 215), Vector2(470, 240), Vector2(300, 238)]), mid.darkened(0.2))
			"vivian":
				_ellipse(Vector2(300, 255), Vector2(122, 118), Color("#4a2e26"), out, PI * 0.9, PI * 2.1)
				draw_circle(Vector2(194, 340), 9, Color("#f4efe6"))
				draw_colored_polygon(PackedVector2Array([Vector2(120, 600), Vector2(250, 540), Vector2(290, 760)]), Color("#c19a6b"))
				draw_colored_polygon(PackedVector2Array([Vector2(480, 600), Vector2(350, 540), Vector2(310, 760)]), Color("#c19a6b"))
			"gus":
				_ellipse(Vector2(300, 195), Vector2(206, 32), hi.darkened(0.15), out)
				_ellipse(Vector2(300, 165), Vector2(108, 68), hi, out, PI, TAU)
				draw_polyline(PackedVector2Array([Vector2(300, 545), Vector2(300, 680)]), Palette.INK, 4, true)
				draw_circle(Vector2(300, 560), 13, Palette.TEAL)
			"marisol":
				_ellipse(Vector2(300, 250), Vector2(126, 118), Color("#d9a54a"), out, PI * 0.95, PI * 2.05)
				draw_polyline(PackedVector2Array([Vector2(250, 545), Vector2(300, 740), Vector2(350, 545)]), Palette.ROSE, 5, true)
			"ike":
				draw_arc(Vector2(255, 185), 24, 0, TAU, 24, out, 5, true)
				draw_arc(Vector2(345, 185), 24, 0, TAU, 24, out, 5, true)
				draw_colored_polygon(PackedVector2Array([Vector2(190, 640), Vector2(410, 640), Vector2(430, 900), Vector2(170, 900)]), Color("#e6d5b5"))
			"june":
				draw_polyline(PackedVector2Array([Vector2(215, 300), Vector2(280, 292), Vector2(285, 320), Vector2(230, 330), Vector2(205, 290)]), out, 5, true)
				draw_polyline(PackedVector2Array([Vector2(385, 300), Vector2(320, 292), Vector2(315, 320), Vector2(370, 330), Vector2(395, 290)]), out, 5, true)
				draw_circle(Vector2(410, 640), 18, Palette.BRASS)
				draw_circle(Vector2(410, 640), 9, Palette.ROSE)
			_:
				# generic soft hair mass + ears so the head isn't a bare egg
				_ellipse(Vector2(190, 312), Vector2(16, 30), mid.darkened(0.05), out)
				_ellipse(Vector2(410, 312), Vector2(16, 30), mid.darkened(0.05), out)
				var hair := PackedVector2Array()
				for i in 33:
					var a := lerpf(PI * 0.93, PI * 2.07, i / 32.0)
					hair.append(Vector2(300, 292) + Vector2(cos(a) * 124, sin(a) * 148))
				hair.append(Vector2(380, 222))
				hair.append(Vector2(300, 205))
				hair.append(Vector2(215, 236))
				_grad_poly(hair, lo.lightened(0.15), lo.darkened(0.1), 140, 300)
				var hl2 := hair.duplicate()
				hl2.append(hair[0])
				draw_polyline(hl2, out, 4, true)
