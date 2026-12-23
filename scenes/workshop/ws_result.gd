extends PModal
## The reveal after a clean or repair: the piece big on the felt, a brass wipe sweeping the "after"
## across the "before" (drag the handle to compare), a sparkle sting, the value ticking up, and Dot
## reacting to the workmanship. Then how long it sits on the bench.

const WS := preload("res://scenes/workshop/ws_common.gd")
const Look := preload("res://scenes/workshop/ws_look.gd")
const Fix := preload("res://scenes/workshop/ws_fix.gd")
const STAGE := Vector2(420, 350)
const ART_PX := 300.0
const GLEAM := preload("res://scenes/workshop/shaders/gleam.gdshader")

var before: Dictionary = {}
var after: Dictionary = {}
var res: Dictionary = {}
var minutes := 0
var mv_before := 0
var mv_after := 0

var stage: Control
var before_clip: Control
var before_art: TextureRect
var after_art: TextureRect
var sparkle: Control
var wipe_x := 0.0
var _dragging := false
var _sparks: Array = []
var _t := 0.0
var value_lbl: Label
var value_sub: RichTextLabel
var gleam_mat: ShaderMaterial   # on the clean "after" photo: seam cures, a specular gleam sweeps across

static func show_result(b: Dictionary, a: Dictionary, r: Dictionary, mins: int, mv0: int, mv1: int) -> void:
	var m = load("res://scenes/workshop/ws_result.gd").new()
	m.before = b
	m.after = a
	m.res = r
	m.minutes = mins
	m.mv_before = mv0
	m.mv_after = mv1
	m.dismissable = false
	PModal.root_add(m)
	await m.closed

func _quality_band() -> String:
	var kind := str(res.get("kind", ""))
	if kind == "clean":
		if int(res.get("damage", 0)) > 0:
			return "scuffed"
		return "great" if int(after.dirt) <= 10 else "good"
	if res.get("botched", false):
		return "botched"
	var q := float(res.get("quality", 0.0))
	if Fix.tier(str(res.get("method", ""))) == "quick":
		return "good"
	if q >= 0.9:
		return "superb"
	if q >= 0.72:
		return "great"
	return "good"

func _build() -> void:
	panel_size = Vector2(960, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 28
	body.add_theme_constant_override("separation", 10)
	var kind := str(res.get("kind", ""))
	var band := _quality_band()
	var ttl := "All cleaned up"
	if res.get("pro", false):
		ttl = "Off to the restorer"
	elif kind == "repair":
		ttl = {"botched": "Repair botched…", "superb": "Like it never broke", "great": "Good as (nearly) new", "good": "Mended"}[band]
	elif band == "scuffed":
		ttl = "Cleaner… but scuffed"
	elif band == "great":
		ttl = "Look at that come up!"
	body.add_child(heading(ttl, 30))
	body.add_child(ornament())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	body.add_child(row)
	row.add_child(_build_stage())
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.custom_minimum_size = Vector2(460, 0)
	row.add_child(col)
	# meters: before -> after, on the same word scale as everywhere in the workshop
	var cb := WS.stat("Condition", float(before.condition))
	cb.custom_minimum_size = Vector2(460, 46)
	var gb := WS.stat("Grime", float(before.dirt), true)
	gb.custom_minimum_size = Vector2(460, 46)
	col.add_child(cb)
	col.add_child(gb)
	var tw2 := cb.create_tween().set_parallel(true)
	tw2.tween_property(cb, "value", float(after.condition), 1.0).set_delay(0.5).set_trans(Tween.TRANS_CUBIC)
	tw2.tween_property(gb, "value", float(after.dirt), 1.0).set_delay(0.5).set_trans(Tween.TRANS_CUBIC)
	col.add_child(_build_value())
	col.add_child(_build_dot(band))
	col.add_child(_build_slip())
	var br := HBoxContainer.new()
	br.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(br)
	var b := BrassButton.make("Send it off" if res.get("pro", false) else ("Put it on the bench" if minutes > 0 else "Done"), "money", 340)
	b.icon_name = "clock"
	b.pressed.connect(func(): close(true))
	br.add_child(b)
	PSfx.play("whoosh", 1.0, -10.0)

# ---- the before / after wipe ----------------------------------------------------------------
func _build_stage() -> Control:
	stage = Control.new()
	stage.custom_minimum_size = STAGE
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_STOP
	stage.gui_input.connect(_on_stage_input)
	stage.draw.connect(_draw_stage_bg)
	var pos := (STAGE - Vector2(ART_PX, ART_PX)) * 0.5 + Vector2(0, 6)
	after_art = _art(after, pos)
	var am: ShaderMaterial = after_art.material
	am.set_shader_parameter("shine", 1.0 if str(res.get("kind", "")) == "clean" or not res.get("botched", false) else 0.0)
	var snap2 = res.get("after_tex", null)
	if snap2 is Texture2D:
		# the work as you left it on the mat: seams, tape and stitches show as well (or badly) as you did them
		after_art.texture = snap2
		after_art.stretch_mode = TextureRect.STRETCH_SCALE
		var fm2 := ShaderMaterial.new()
		fm2.shader = GLEAM
		var fresh = res.get("after_fresh_tex", null)
		fm2.set_shader_parameter("fresh_tex", fresh if fresh is Texture2D else snap2)
		fm2.set_shader_parameter("cure_mix", 0.0 if fresh is Texture2D else 1.0)
		fm2.set_shader_parameter("sweep", -1.0)
		fm2.set_shader_parameter("strength", 0.0)
		after_art.material = fm2
		gleam_mat = fm2
	stage.add_child(after_art)
	before_clip = Control.new()
	before_clip.clip_contents = true
	before_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	before_clip.size = STAGE
	stage.add_child(before_clip)
	var bg2 := Control.new()
	bg2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg2.size = STAGE
	bg2.draw.connect(func(): _paint_felt(bg2, true))
	before_clip.add_child(bg2)
	before_art = _art(before, pos, 1.0 if str(res.get("kind", "")) == "clean" else 0.0)
	var snap = res.get("before_tex", null)
	if snap is Texture2D:
		# the photo of the piece as it lay on the mat, damage and all, feathered into the felt
		before_art.texture = snap
		before_art.stretch_mode = TextureRect.STRETCH_SCALE
		before_art.material = null
	before_clip.add_child(before_art)
	var over := Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.size = STAGE
	over.draw.connect(_draw_stage_over.bind(over))
	stage.add_child(over)
	sparkle = over
	_set_wipe(0.0)
	var tw := create_tween()
	tw.tween_interval(0.45)
	tw.tween_method(_set_wipe, 0.0, STAGE.x, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(_sting)
	return stage

func _art(inst: Dictionary, pos: Vector2, film := 0.0) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = ItemDB.art(str(inst.get("id", "")))
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size = Vector2(ART_PX, ART_PX)
	tr.position = pos
	tr.pivot_offset = Vector2(ART_PX, ART_PX) * 0.5
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.material = Look.material(inst, film)
	return tr

func _set_wipe(x: float) -> void:
	wipe_x = clampf(x, 0.0, STAGE.x)
	before_clip.position.x = wipe_x
	before_clip.size.x = STAGE.x - wipe_x
	for c in before_clip.get_children():
		c.position.x = (0.0 if c != before_art else (STAGE.x - ART_PX) * 0.5) - wipe_x
	sparkle.queue_redraw()

func _on_stage_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_dragging = e.pressed
		if e.pressed:
			_set_wipe(e.position.x)
	elif e is InputEventMouseMotion and (_dragging or e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_set_wipe(e.position.x)

func _paint_felt(c: Control, is_before: bool) -> void:
	var r := Rect2(Vector2.ZERO, STAGE)
	var base := Color("#2e4a3e")
	c.draw_rect(r, base)
	for i in range(1, 9):
		var x := STAGE.x * i / 9.0
		c.draw_line(Vector2(x, 0), Vector2(x, STAGE.y), Color(1, 1, 1, 0.04), 1.0)
	for i in range(1, 8):
		var y := STAGE.y * i / 8.0
		c.draw_line(Vector2(0, y), Vector2(STAGE.x, y), Color(1, 1, 1, 0.04), 1.0)
	Palette.draw_glow(c, Vector2(STAGE.x * 0.5, STAGE.y * 0.5), 240, Color(Palette.GLOW, 0.16 if not is_before else 0.08), 8)
	c.draw_set_transform(Vector2(STAGE.x * 0.5, STAGE.y * 0.5 + ART_PX * 0.43), 0, Vector2(1, 0.16))
	c.draw_circle(Vector2.ZERO, ART_PX * 0.36, Color(0, 0, 0, 0.3))
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_stage_bg() -> void:
	_paint_felt(stage, false)

func _draw_stage_over(c: Control) -> void:
	var f: Font = Palette.font_ui_black
	# corner tags
	var la := 1.0 if wipe_x > 90 else wipe_x / 90.0
	_tag(c, Vector2(14, 14), "AFTER", Palette.MONEY, la)
	var lb := 1.0 if wipe_x < STAGE.x - 100 else (STAGE.x - wipe_x) / 100.0
	if lb > 0.01:
		var w := f.get_string_size("BEFORE", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 22
		_tag(c, Vector2(STAGE.x - w - 14, 14), "BEFORE", Palette.INK_SOFT, lb)
	# brass divider with a grab handle
	var x := clampf(wipe_x, 3.0, STAGE.x - 3.0)
	c.draw_line(Vector2(x, 0), Vector2(x, STAGE.y), Color(0, 0, 0, 0.35), 6.0)
	c.draw_line(Vector2(x, 0), Vector2(x, STAGE.y), Palette.BRASS_LIGHT, 3.0)
	var hc := Vector2(clampf(x, 26.0, STAGE.x - 26.0), STAGE.y - 40)
	c.draw_circle(hc + Vector2(0, 3), 22, Color(0, 0, 0, 0.35))
	c.draw_circle(hc, 22, Palette.BRASS)
	c.draw_arc(hc, 22, 0, TAU, 32, Palette.BRASS_DARK, 2.5, true)
	for s in [-1.0, 1.0]:
		var tip := hc + Vector2(s * 12, 0)
		c.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-s * 7, -7), tip + Vector2(-s * 7, 7)]), Palette.INK)
	if wipe_x >= STAGE.x - 1.0:
		var hint := "drag to compare"
		var hw := Palette.font_hand.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		c.draw_string(Palette.font_hand, Vector2(STAGE.x - hw - 54, STAGE.y - 33), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(Palette.PAPER, 0.8))
	# sparkle sting
	for sp in _sparks:
		var a: float = clampf(sp.life, 0.0, 1.0)
		var s2: float = sp.size * (0.4 + 0.6 * sin(a * PI))
		PIcons.draw(c, "sparkle", sp.p, s2, Color(1, 0.96, 0.78, a))

func _tag(c: Control, at: Vector2, txt: String, col: Color, a: float) -> void:
	var f: Font = Palette.font_ui_black
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 22
	Palette.draw_round_rect(c, Rect2(at, Vector2(w, 26)), 13, Color(col, 0.92 * a), Color(Palette.INK, a), 2)
	c.draw_string(f, at + Vector2(11, 18.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Palette.PAPER, a))

func _sting() -> void:
	if _quality_band() == "botched":
		PSfx.play("error", 0.9, -6.0)
		if PatinaSettings.less_motion:
			return
		var tw := after_art.create_tween()
		for i in 4:
			tw.tween_property(after_art, "rotation", 0.04 * (1 if i % 2 == 0 else -1), 0.05)
		tw.tween_property(after_art, "rotation", 0.0, 0.06)
		return
	PSfx.play("chime", 1.15, -4.0)
	_gleam()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(after.get("uid", "")))
	for i in 14:
		_sparks.append({"p": STAGE * 0.5 + Vector2(rng.randf_range(-130, 130), rng.randf_range(-120, 110)), "size": rng.randf_range(18, 38), "life": 1.0 + rng.randf_range(0.0, 0.8)})
	var tw2 := after_art.create_tween()
	tw2.tween_property(after_art, "scale", Vector2(1.07, 1.07), 0.1)
	tw2.tween_property(after_art, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

## The finished piece catches the light: glue lines clear as they cure, a gleam rolls across the body
## (brightest on polished metal), and it keeps a soft glow.
func _gleam() -> void:
	if gleam_mat == null:
		return
	var m := str(res.get("method", ""))
	var band := _quality_band()
	var st := 0.55
	if m == "polish" or (str(res.get("kind", "")) == "clean" and WS.material(after) == "metal"):
		st = 1.0
	elif band == "good" or band == "scuffed":
		st = 0.4
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(x): gleam_mat.set_shader_parameter("cure_mix", x), 0.0, 1.0, 1.6).set_trans(Tween.TRANS_SINE)
	gleam_mat.set_shader_parameter("strength", st)
	tw.tween_method(func(x): gleam_mat.set_shader_parameter("sweep", x), -0.3, 1.3, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(x): gleam_mat.set_shader_parameter("glow", x), 0.0, 0.55 if m == "polish" else 0.25, 0.8)
	var tw2 := create_tween()
	tw2.tween_interval(2.6)
	tw2.tween_method(func(x): gleam_mat.set_shader_parameter("sweep", x), -0.3, 1.3, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _process(delta: float) -> void:
	_t += delta
	if not _coins.is_empty():
		for cn in _coins:
			cn.v.y += 1100.0 * delta
			cn.p += cn.v * delta
			cn.spin = PatinaSettings.loop_time(cn.spin + delta * 9.0)
			cn.life -= delta
		_coins = _coins.filter(func(cn): return cn.life > 0.0)
		if coin_layer:
			coin_layer.queue_redraw()
	if _sparks.is_empty():
		return
	for sp in _sparks:
		sp.life -= delta * 0.9
	_sparks = _sparks.filter(func(sp): return sp.life > 0.0)
	sparkle.queue_redraw()

# ---- value -----------------------------------------------------------------------------------
## The figures the player is shown for this piece, before and after the work:
##   appraised  -> the middle of their estimate band (which follows market_value through the work)
##   otherwise  -> Dot's eyeball: what a genuine one of this kind fetches in this state (catalogue-level,
##                 so it never gives away whether this one is real or how good it truly is)
func _figures() -> Dictionary:
	if bool(after.get("appraised", false)):
		var lo0 := int(before.get("est_low", 0))
		var hi0 := int(before.get("est_high", 0))
		var lo1 := int(after.get("est_low", 0))
		var hi1 := int(after.get("est_high", 0))
		return {"v0": WS._nice((lo0 + hi0) * 0.5), "v1": WS._nice((lo1 + hi1) * 0.5), "lo0": lo0, "hi0": hi0, "lo1": lo1, "hi1": hi1, "eye": false}
	var e0 := WS.eyeball_value(before)
	var e1 := WS.eyeball_value(after)
	return {"v0": e0, "v1": e1, "lo0": WS._nice(e0 * 0.7), "hi0": WS._nice(e0 * 1.35), "lo1": WS._nice(e1 * 0.7), "hi1": WS._nice(e1 * 1.35), "eye": true}

var _fig: Dictionary = {}
var from_lbl: Label
var arrow_lbl: Label
var delta_pill: Label
var coin_layer: Control
var _coins: Array = []

func _build_value() -> Control:
	var p := PaperPanel.new()
	p.look = "plain"
	p.padding = 12
	p.seed = 21
	p.paper_color = Palette.PAPER_LIGHT
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	_fig = _figures()
	var v0 := int(_fig.v0)
	var v1 := int(_fig.v1)
	var d := v1 - v0
	var head := HBoxContainer.new()
	v.add_child(head)
	var cap := Palette.label("YOUR ESTIMATE" if not _fig.eye else "WHAT IT'S WORTH  ·  BY EYE", Palette.font_ui_black, 16, Palette.INK_SOFT)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(cap)
	delta_pill = Palette.label("", Palette.font_ui_black, 17, Palette.PAPER)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.MONEY if d > 0 else (Palette.DANGER if d < 0 else Palette.INK_SOFT)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	sb.border_color = Palette.INK
	sb.set_border_width_all(2)
	delta_pill.add_theme_stylebox_override("normal", sb)
	delta_pill.modulate.a = 0.0
	head.add_child(delta_pill)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	v.add_child(hb)
	var pre := ""
	from_lbl = Palette.label(pre + Palette.money_str(v0), Palette.font_title_black, 28, Color(Palette.INK_SOFT, 0.8))
	from_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(from_lbl)
	arrow_lbl = Palette.label("→", Palette.font_ui_black, 28, Palette.ink(Palette.BRASS_DARK))
	arrow_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(arrow_lbl)
	value_lbl = Palette.label(pre + Palette.money_str(v0), Palette.font_title_black, 44, Palette.ink(Palette.MONEY))
	hb.add_child(value_lbl)
	if d < 0:
		value_lbl.add_theme_color_override("font_color", Palette.ink(Palette.DANGER))
	elif d == 0:
		value_lbl.add_theme_color_override("font_color", Palette.INK)
	value_sub = RichTextLabel.new()
	value_sub.bbcode_enabled = true
	value_sub.fit_content = true
	value_sub.scroll_active = false
	value_sub.custom_minimum_size.x = 430
	value_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value_sub.add_theme_font_size_override("normal_font_size", 16)
	value_sub.add_theme_font_size_override("bold_font_size", 16)
	value_sub.add_theme_font_size_override("italics_font_size", 16)
	value_sub.add_theme_color_override("default_color", Palette.INK_SOFT)
	v.add_child(value_sub)
	value_sub.text = _value_note(d)
	# the ticker: the "after" figure rolls up from the old one once the wipe has revealed the work
	var tw := value_lbl.create_tween()
	tw.tween_interval(0.7)
	tw.tween_method(func(k: float):
		var n := int(round(lerpf(float(v0), float(v1), k)))
		value_lbl.text = pre + Palette.money_str(n)
		_set_pill(n - v0)
		if delta_pill.modulate.a < 1.0 and n != v0:
			delta_pill.modulate.a = 1.0, 0.0, 1.0, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		value_lbl.text = pre + Palette.money_str(v1)
		_set_pill(d)
		delta_pill.modulate.a = 1.0
		_land(d))
	return p

func _set_pill(d: int) -> void:
	if d > 0:
		delta_pill.text = "+%s" % Palette.money_str(d)
	elif d < 0:
		delta_pill.text = "−%s" % Palette.money_str(-d)
	else:
		delta_pill.text = "no change"

func _value_note(d: int) -> String:
	var bits := PackedStringArray()
	var pct := WS.pct_change(int(_fig.v0), int(_fig.v1))
	var pc := ""
	if pct != 0:
		pc = "[b][color=%s]%s%d%%[/color][/b]  " % ["#4f8a4b" if pct > 0 else "#b84a3a", "+" if pct > 0 else "−", absi(pct)]
	if not _fig.eye:
		bits.append("%sRange [s]%s[/s] → [b]%s[/b]" % [pc, _rng(int(_fig.lo0), int(_fig.hi0)), _rng(int(_fig.lo1), int(_fig.hi1))])
	else:
		bits.append("%sA genuine one in this state fetches about [b]%s[/b]." % [pc, _rng(int(_fig.lo1), int(_fig.hi1))])
		bits.append("[i]Not appraised: Dot's eyeball. Appraise it to pin this one down.[/i]")
	if d == 0:
		bits.append("[i]%s[/i]" % _no_change_reason())
	elif d < 0 and res.get("botched", false):
		bits.append("[i]That botch cost you.[/i]")
	return "\n".join(bits)

static func _rng(lo: int, hi: int) -> String:
	return "%s–%s" % [Palette.money_str(lo), Palette.money_str(hi)]

func _no_change_reason() -> String:
	if res.get("botched", false):
		return "Lucky: on a piece this cheap, the botch barely moves the price."
	if int(after.condition) == int(before.condition) and int(after.dirt) == int(before.dirt):
		return "It was already as good as your kit can make it."
	if str(res.get("kind", "")) == "repair" and int(after.condition) >= int(res.get("cap", 100)):
		if Fix.tier(str(res.get("method", ""))) == "quick":
			return "That's as far as a quick fix goes. The better one can take it further."
		return "Your kit's limit: a better repair kit gets closer to mint."
	return "The change is too small to move a buyer on a piece at this price."

func _land(d: int) -> void:
	value_lbl.pivot_offset = value_lbl.size * 0.5
	var tw := value_lbl.create_tween()
	tw.tween_property(value_lbl, "scale", Vector2(1.16, 1.16), 0.08)
	tw.tween_property(value_lbl, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK)
	delta_pill.pivot_offset = delta_pill.size * 0.5
	var tw2 := delta_pill.create_tween()
	tw2.tween_property(delta_pill, "scale", Vector2(1.25, 1.25), 0.08)
	tw2.tween_property(delta_pill, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK)
	if d <= 0:
		return
	PSfx.play("coin", 1.1, -4.0)
	# coin burst out of the figure
	var c := delta_pill.get_global_rect().get_center()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(after.get("uid", ""))) + 7
	var n := clampi(5 + d / 8, 7, 14)
	for i in n:
		var ang := rng.randf_range(-PI * 0.85, -PI * 0.15)
		var sp := rng.randf_range(300.0, 560.0)
		_coins.append({"p": c + Vector2(rng.randf_range(-20, 20), rng.randf_range(-6, 6)), "v": Vector2.from_angle(ang) * sp,
			"s": rng.randf_range(28.0, 40.0), "life": rng.randf_range(0.5, 0.8), "spin": rng.randf_range(0, TAU)})
	_ensure_coin_layer()

func _ensure_coin_layer() -> void:
	if coin_layer != null:
		return
	coin_layer = Control.new()
	coin_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	coin_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_layer.draw.connect(func():
		for cn in _coins:
			var a: float = clampf(cn.life * 2.0, 0.0, 1.0)
			var sx: float = absf(cos(cn.spin))
			coin_layer.draw_set_transform(cn.p, 0.0, Vector2(0.6 + 0.4 * sx, 1.0))
			coin_layer.draw_circle(Vector2(1.5, 2.5), cn.s * 0.5, Color(0, 0, 0, 0.25 * a))
			PIcons.draw(coin_layer, "coin", Vector2.ZERO, cn.s, Color(Palette.BRASS, a))
		coin_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE))
	add_child(coin_layer)

# ---- Dot's reaction ------------------------------------------------------------------------
func _build_dot(band: String) -> Control:
	var kind := str(res.get("kind", ""))
	var lines := {
		"superb": ["laugh", "Ha! I can't find the join, and I know exactly where it is."],
		"great": ["smile", "Tidy work. A collector would have to hunt for that." if kind == "repair" else "Look at that colour come up. Grime hides everything, love."],
		"good": ["neutral", "Serviceable. It'll sell, just not to a fusspot." if kind == "repair" else "Better. There's still a film on it, but it'll do for the shelf."],
		"botched": ["worried", "Ooh. That'll show under a lamp. Price it honest, and we'll call it tuition."],
		"scuffed": ["annoyed", "You took some of the finish off with the grime. Wrong cleaner for that, love."],
	}
	var m := str(res.get("method", ""))
	if band == "superb" and m == "polish":
		lines["superb"] = ["laugh", "Ha! You could check your lipstick in that."]
	elif band == "superb" and m == "stitch":
		lines["superb"] = ["laugh", "Ha! Small, even stitches. That seam'll outlast the pair of us."]
	elif band == "superb" and m == "restring":
		lines["superb"] = ["laugh", "Every pearl sitting pretty, every knot snug. Rosalind's own hands."]
	elif band == "superb" and m == "mend":
		lines["superb"] = ["laugh", "Ha! You'd need a lamp and a grudge to find that tear."]
	elif band == "superb" and m == "tissue":
		lines["superb"] = ["laugh", "Ha! I've read that page twice and I still can't tell you where it tore."]
	if band == "good" and Fix.tier(m) == "quick":
		lines["good"] = ["neutral", {"mend": "Taped is taped. It'll sell, just not to a fusspot.", "iron": "It covers the hole. Somebody'll call it character.",
			"glue": "It holds water, near enough. Turn the seam to the wall.", "wax": "From across the booth? Lovely. From up close? Stay across the booth.",
			"rub": "Brighter. Still a few shadows in it, but it looks cared for."}.get(m, "Serviceable. It'll sell, just not to a fusspot.")]
	if m == "pro":
		lines[band] = ["smile", "Money well spent on a piece like that. Fenwick's never sent me back a bad job."]
	var pick: Array = lines.get(band, lines["good"])
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	var bust := WS.portrait_bust("dot", str(pick[0]), 92)
	hb.add_child(bust)
	var bubble := PaperPanel.new()
	bubble.look = "note"
	bubble.padding = 12
	bubble.seed = 33
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = true
	t.scroll_active = false
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.custom_minimum_size.x = 320
	t.add_theme_font_override("normal_font", Palette.font_body_italic)
	t.add_theme_font_size_override("normal_font_size", 18)
	t.add_theme_color_override("default_color", Palette.INK)
	var line := str(pick[1])
	var d := int(_fig.get("v1", 0)) - int(_fig.get("v0", 0))
	if band != "botched" and band != "scuffed" and d >= 5:
		line += (" That's another %s on the tag." if not _fig.get("eye", false) else " Call it %s more, give or take.") % Palette.money_str(d)
	t.text = "[color=#6b4a6e][b]Dot:[/b][/color] " + line
	bubble.add_child(t)
	hb.add_child(bubble)
	bust.pivot_offset = Vector2(46, 92)
	bust.scale = Vector2(0.8, 0.8)
	bust.modulate.a = 0.0
	var tw := bust.create_tween().set_parallel(true)
	tw.tween_property(bust, "modulate:a", 1.0, 0.25).set_delay(2.0)
	tw.tween_property(bust, "scale", Vector2.ONE, 0.35).set_delay(2.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bubble.modulate.a = 0.0
	bubble.create_tween().tween_property(bubble, "modulate:a", 1.0, 0.3).set_delay(2.15)
	return hb

# ---- bench slip ------------------------------------------------------------------------------
func _build_slip() -> Control:
	var slip := PaperPanel.new()
	slip.look = "plain"
	slip.paper_color = Palette.MANILA
	slip.padding = 10
	slip.seed = 5
	var sl := RichTextLabel.new()
	sl.bbcode_enabled = true
	sl.fit_content = true
	sl.scroll_active = false
	sl.custom_minimum_size = Vector2(430, 0)
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sl.add_theme_font_override("normal_font", Palette.font_hand)
	sl.add_theme_font_size_override("normal_font_size", 20)
	sl.add_theme_constant_override("line_separation", -3)
	var kind := str(res.get("kind", ""))
	var why := "the glue to cure"
	match str(res.get("method", "")):
		"fill":
			why = "the filler and finish to harden"
		"polish":
			why = "the wax to set"
		"mend":
			why = "the tape to bed down"
		"tissue":
			why = "the paste to dry under weights"
		"iron":
			why = "the patch to cool flat"
		"wax":
			why = "the wax to go hard"
		"rub":
			why = "the polish to haze off"
		"epoxy":
			why = "the epoxy to cure in its clamps"
		"stitch":
			why = "the thread to settle"
		"restring":
			why = "the silk to relax"
		"pro":
			why = "the restorer to send it back"
	if kind == "clean":
		why = "it to dry properly"
	var done_at := GameState.abs_minute() + minutes
	var when := "today at %s" % Palette.time_str(done_at % 1440) if done_at / 1440 == GameState.day else ("tomorrow at %s" % Palette.time_str(done_at % 1440) if done_at / 1440 == GameState.day + 1 else "on %s" % Palette.weekday(done_at / 1440))
	var booth := ""
	if res.get("off_booth", false):
		booth = " It came off your booth shelf for this: put it back once it's done."
	sl.text = "On the bench for [b]%s[/b] while waiting for %s. Ready %s.%s" % [ItemDB.duration_label(minutes), why, when, booth]
	if minutes <= 0:
		sl.text = "Nothing to dry or cure: it's ready to go back on a shelf now.%s" % booth
	if res.get("pro", false):
		sl.text = "Away at the restorer for [b]%s[/b] (paid %s). It takes a bench slot until it's back, %s.%s" % [ItemDB.duration_label(minutes), Palette.money_str(int(res.get("cost", 0))), when, booth]
	slip.add_child(sl)
	return slip
