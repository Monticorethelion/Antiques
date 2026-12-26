extends Control
## Base for the workshop's hands-on overlays (appraise, clean, repair). Owner: P4.
## Lays out a felt work mat under the lamp with the item big in the middle, a tool rail on the left
## and a pinned instruction note on the right. Subclasses override the _virtual hooks and call
## finish(result) or cancel(). The overlay frees itself after emitting `done`.

signal done(result: Dictionary)
signal howto_asked()

const WS := preload("res://scenes/workshop/ws_common.gd")
const Look := preload("res://scenes/workshop/ws_look.gd")
const MASK_N := 192

const MAT := Rect2(296, 104, 688, 604)
const ITEM_C := Vector2(640, 392)
## Side of the square the item art is drawn in. Set per item in _ready so the piece itself
## (not its empty canvas) fills the mat: bigger targets for fingers on a phone.
var ITEM_PX := 400.0
const RAIL := Rect2(18, 104, 262, 604)
const NOTE := Rect2(1000, 104, 266, 604)

var inst: Dictionary = {}
var title_text := "Workbench"
var accent := Palette.TEAL
var item_rect := Rect2(ITEM_C - Vector2(ITEM_PX, ITEM_PX) * 0.5, Vector2(ITEM_PX, ITEM_PX))
var art: TextureRect
var fx: Control          # draws above the item (hotspots, cracks, scrub marks…)
var top_fx: Control      # draws above everything inside the overlay (lens frame, cursor)
var play: Control        # input surface over the mat
var rail: VBoxContainer
var note: PaperPanel
var note_box: VBoxContainer
var note_title: Label
var note_text: RichTextLabel
var note_extra: VBoxContainer
var btn_primary: BrassButton
var btn_cancel: BrassButton
var btn_help: BrassButton     # the how-to card again (workshop.gd shows it)
var alpha_img: Image
var item_bounds := Rect2(0.2, 0.2, 0.6, 0.6)
var t := 0.0
var _pressing := false
var _last_pos := Vector2.ZERO
var _closing := false
var _finishing := false      # the work is done and on its way to the result: Back no longer puts the piece down
var film := 0.0             # extra grime film on the art (cleaning view)
var wm                      # Look.WorkMask: ws_mask (R 1-tarnish, G grime, B wear, A keep)
var wf                      # Look.WorkMask: ws_fx (R sheen)
var look_mat: ShaderMaterial
var before_tex: Texture2D    # what the piece looked like on the mat before you touched it
var after_tex: Texture2D
var capturing := false       # true for the one frame we photograph the piece (hints hidden)
var dot_panel: PaperPanel
var dot_bust: Control
var dot_text: RichTextLabel

func setup(instance: Dictionary) -> void:
	inst = instance

func _ready() -> void:
	ScreenFit.centre(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	alpha_img = WS.alpha_image(str(inst.get("id", "")))
	item_bounds = WS.bounds(alpha_img)
	_fit_item()
	_pre_build()
	var back := Control.new()
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.draw.connect(_draw_backdrop.bind(back))
	get_viewport().size_changed.connect(back.queue_redraw)
	add_child(back)
	art = TextureRect.new()
	art.texture = ItemDB.art(str(inst.get("id", "")))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.position = item_rect.position
	art.size = item_rect.size
	art.pivot_offset = item_rect.size * 0.5
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wm = Look.WorkMask.new(MASK_N, Color(1, 1, 1, 1))
	wf = Look.WorkMask.new(MASK_N, Color(0, 0, 0, 1))
	look_mat = Look.material(inst, film)
	look_mat.set_shader_parameter("ws_mask", wm.tex)
	look_mat.set_shader_parameter("ws_fx", wf.tex)
	art.material = look_mat
	add_child(art)
	_after_art()
	fx = Control.new()
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.draw.connect(_draw_fx)
	add_child(fx)
	play = Control.new()
	play.position = MAT.position
	play.size = MAT.size
	play.mouse_filter = Control.MOUSE_FILTER_STOP
	play.gui_input.connect(_on_play_input)
	add_child(play)
	_build_rail()
	_build_note()
	top_fx = Control.new()
	top_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_fx.draw.connect(_draw_top)
	add_child(top_fx)
	_build()
	# entrance
	modulate.a = 0.0
	art.scale = Vector2(0.8, 0.8)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.22)
	tw.tween_property(art, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	PSfx.play("whoosh", 1.1, -10.0)

## Scale the art so its visible bounds fill most of the mat, centred under the lamp.
func _fit_item() -> void:
	var bw := maxf(item_bounds.size.x, 0.05)
	var bh := maxf(item_bounds.size.y, 0.05)
	ITEM_PX = clampf(minf(540.0 / bw, 470.0 / bh), 400.0, 660.0)
	var centre := ITEM_C + Vector2(0, 12)
	var pos := centre - item_bounds.get_center() * ITEM_PX
	item_rect = Rect2(pos, Vector2(ITEM_PX, ITEM_PX))

## Nothing behind the work view takes a tap, wherever the screen's edges are.
func _has_point(p: Vector2) -> bool:
	return ScreenFit.whole(self).has_point(p)

func _process(delta: float) -> void:
	t += delta
	_tick(delta)
	wm.flush()
	wf.flush()
	fx.queue_redraw()
	top_fx.queue_redraw()

# ---- layout ---------------------------------------------------------------------------------
func _draw_backdrop(c: Control) -> void:
	# opaque: nothing of the workshop behind may ghost through the work view
	var w := ScreenFit.whole(self)
	c.draw_rect(w, Color(0.105, 0.078, 0.058))
	var y0 := 96.0
	while y0 - 70.0 > w.position.y:
		y0 -= 70.0
	while y0 < w.end.y:
		c.draw_line(Vector2(w.position.x, y0), Vector2(w.end.x, y0), Color(0, 0, 0, 0.18), 2.0)
		y0 += 70.0
	Palette.draw_glow(c, Vector2(150, 400), 260, Color(Palette.GLOW, 0.035), 6)
	Palette.draw_glow(c, Vector2(1130, 400), 260, Color(Palette.GLOW, 0.035), 6)
	Palette.draw_glow(c, ITEM_C + Vector2(0, -20), 520, Color(Palette.GLOW, 0.10), 12)
	# felt work mat with a stitched border and a printed cutting grid
	var m := MAT
	Palette.draw_round_rect(c, Rect2(m.position + Vector2(5, 8), m.size), 26, Color(0, 0, 0, 0.35))
	Palette.draw_round_rect(c, m, 26, Color("#2e4a3e"), Color("#1c2f27"), 3)
	var inner := m.grow(-14)
	for i in range(1, 12):
		var x := inner.position.x + inner.size.x * i / 12.0
		c.draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), Color(1, 1, 1, 0.045), 1.0)
	for i in range(1, 11):
		var y := inner.position.y + inner.size.y * i / 11.0
		c.draw_line(Vector2(inner.position.x, y), Vector2(inner.end.x, y), Color(1, 1, 1, 0.045), 1.0)
	_dashed_rect(c, m.grow(-8), Color(Palette.BRASS_LIGHT, 0.35), 10, 7)
	# ruler ticks along the top edge
	for i in range(0, 60):
		var x := m.position.x + 40 + i * 10.4
		var h := 10.0 if i % 5 == 0 else 5.0
		c.draw_line(Vector2(x, m.position.y + 12), Vector2(x, m.position.y + 12 + h), Color(1, 1, 1, 0.16), 1.0)
	Palette.draw_glow(c, ITEM_C + Vector2(0, 40), 300, Color(Palette.GLOW, 0.13), 10)
	# soft contact shadow under the piece
	var sb := item_rect.position + Vector2(item_bounds.get_center().x * ITEM_PX, item_bounds.end.y * ITEM_PX)
	_ellipse(c, sb + Vector2(0, -4), Vector2(item_bounds.size.x * ITEM_PX * 0.55, 16), Color(0, 0, 0, 0.32))
	# ribbon title on the mat
	var f: Font = Palette.font_ui_black
	var tt := title_text.to_upper()
	var tw := f.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 56
	var rr := Rect2(Vector2(ITEM_C.x - tw * 0.5, m.position.y - 14), Vector2(tw, 38))
	var tail := 16.0
	c.draw_colored_polygon(PackedVector2Array([rr.position + Vector2(-tail, 8), rr.position + Vector2(8, 8), rr.position + Vector2(8, 46), rr.position + Vector2(-tail, 46), rr.position + Vector2(-tail + 9, 27)]), accent.darkened(0.35))
	c.draw_colored_polygon(PackedVector2Array([Vector2(rr.end.x + tail, rr.position.y + 8), Vector2(rr.end.x - 8, rr.position.y + 8), Vector2(rr.end.x - 8, rr.position.y + 46), Vector2(rr.end.x + tail, rr.position.y + 46), Vector2(rr.end.x + tail - 9, rr.position.y + 27)]), accent.darkened(0.35))
	Palette.draw_round_rect(c, rr, 4, accent, Palette.INK, 2)
	c.draw_line(rr.position + Vector2(8, 6), Vector2(rr.end.x - 8, rr.position.y + 6), Color(1, 1, 1, 0.25), 1.5)
	c.draw_string(f, Vector2(rr.position.x + 28, rr.position.y + 26), tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.PAPER)

static func _dashed_rect(c: CanvasItem, r: Rect2, col: Color, dash: float, gap: float) -> void:
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var L := a.distance_to(b)
		var d := 0.0
		while d < L:
			c.draw_line(a.lerp(b, d / L), a.lerp(b, minf(d + dash, L) / L), col, 1.5)
			d += dash + gap

static func _ellipse(c: CanvasItem, ctr: Vector2, rad: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var a := i * TAU / 28.0
		pts.append(ctr + Vector2(cos(a) * rad.x, sin(a) * rad.y))
	c.draw_colored_polygon(pts, col)

func _build_note() -> void:
	note = PaperPanel.new()
	note.look = "note"
	note.pin = true
	note.seed = 41
	note.padding = 20
	note.position = NOTE.position
	note.custom_minimum_size = NOTE.size
	note.size = NOTE.size
	note.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(note)
	note_box = VBoxContainer.new()
	note_box.add_theme_constant_override("separation", 8)
	note.add_child(note_box)
	note_title = Palette.label(title_text, Palette.font_title_bold, 26, Palette.INK)
	note_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_title.custom_minimum_size.x = NOTE.size.x - 44 - 54
	note_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	note_box.add_child(head)
	head.add_child(note_title)
	btn_help = BrassButton.make("?", "paper", 48, 48)
	btn_help.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	btn_help.pressed.connect(func(): if not _closing: howto_asked.emit())
	head.add_child(btn_help)
	note_text = RichTextLabel.new()
	note_text.bbcode_enabled = true
	note_text.fit_content = true
	note_text.scroll_active = false
	note_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note_text.custom_minimum_size.x = NOTE.size.x - 44
	note_text.add_theme_font_override("normal_font", Palette.font_hand)
	note_text.add_theme_font_override("bold_font", Palette.font_hand)
	note_text.add_theme_font_size_override("normal_font_size", 21)
	note_text.add_theme_font_size_override("bold_font_size", 21)
	note_text.add_theme_color_override("default_color", Color("#3d3a5c"))
	note_text.add_theme_constant_override("line_separation", 2)
	note_box.add_child(note_text)
	note_extra = VBoxContainer.new()
	note_extra.add_theme_constant_override("separation", 6)
	note_extra.size_flags_vertical = Control.SIZE_EXPAND_FILL
	note_box.add_child(note_extra)
	btn_primary = BrassButton.make("Done", "money", NOTE.size.x - 44, 64)
	btn_primary.icon_name = "check"
	btn_primary.pressed.connect(_on_primary)
	note_box.add_child(btn_primary)
	btn_cancel = BrassButton.make("Put it down", "paper", NOTE.size.x - 44, 64)
	btn_cancel.icon_name = "back"
	btn_cancel.font_size = 19
	btn_cancel.pressed.connect(cancel)
	note_box.add_child(btn_cancel)

func _build_rail() -> void:
	rail = VBoxContainer.new()
	rail.position = RAIL.position
	rail.size = RAIL.size
	rail.add_theme_constant_override("separation", 10)
	add_child(rail)

func rail_header(txt: String) -> void:
	var l := Palette.label(txt.to_upper(), Palette.font_ui_black, 16, Palette.BRASS_LIGHT)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 2)
	rail.add_child(l)

func set_note(txt: String) -> void:
	note_text.text = txt

# ---- coordinates ----------------------------------------------------------------------------
func uv_to_screen(uv: Vector2) -> Vector2:
	return item_rect.position + uv * ITEM_PX

func screen_to_uv(p: Vector2) -> Vector2:
	return (p - item_rect.position) / ITEM_PX

func on_item(p: Vector2, min_alpha := 0.4) -> bool:
	return WS.alpha_at(alpha_img, screen_to_uv(p)) >= min_alpha

# ---- input ----------------------------------------------------------------------------------
func _on_play_input(e: InputEvent) -> void:
	if _closing:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = e.position + play.position
		if e.pressed:
			_pressing = true
			_last_pos = p
			_press(p)
		elif _pressing:
			_pressing = false
			_release(p)
	elif e is InputEventMouseMotion:
		var p2: Vector2 = e.position + play.position
		if _pressing or (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_drag(p2, p2 - _last_pos)
		else:
			_hover(p2)
		_last_pos = p2
	elif e is InputEventScreenTouch:
		pass

# ---- flow -----------------------------------------------------------------------------------
## Photograph the piece as it lies on the mat (damage and all, no hints) for the before/after reveal.
func capture_before() -> void:
	if before_tex != null:
		return
	var tex := await _snap()
	if tex != null and before_tex == null:
		before_tex = tex

## Photograph the finished work (seams, tape, thread, shine: what you actually did).
func capture_after() -> void:
	var tex := await _snap()
	if tex != null:
		after_tex = tex

## A clean studio photo of the piece: rendered offscreen in its own transparent SubViewport with only
## the item art (its live work-mask look), the work drawn under/over it (seams, filler, tape, thread,
## shards) and nothing else: no mat, no banner, no clock, no hints.
func _snap() -> Texture2D:
	if _closing or not is_inside_tree():
		return null
	# no frames are drawn headless (tests): don't leave a coroutine waiting on frame_post_draw forever
	if DisplayServer.get_name() == "headless":
		return null
	# frame the piece itself (its visible bounds plus a little air), not the empty canvas around it
	var side := clampf(maxf(item_bounds.size.x, item_bounds.size.y) * 1.16, 0.3, 1.0)
	var uv0 := item_bounds.get_center() - Vector2(side, side) * 0.5
	var side_px := side * ITEM_PX
	var n := int(clampf(side_px, 64.0, 720.0))
	var vp := SubViewport.new()
	vp.size = Vector2i(n, n)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	var root := Node2D.new()
	root.scale = Vector2.ONE * (float(n) / side_px)
	vp.add_child(root)
	var inner := Node2D.new()
	inner.position = -(item_rect.position + uv0 * ITEM_PX)
	root.add_child(inner)
	var under := Control.new()
	under.size = Vector2(1280, 720)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.draw.connect(func(): _snap_draw_under(under))
	inner.add_child(under)
	var a2 := TextureRect.new()
	a2.texture = art.texture
	a2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	a2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	a2.position = item_rect.position
	a2.size = item_rect.size
	a2.material = look_mat
	a2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(a2)
	_snap_extra(inner)
	var over := Control.new()
	over.size = Vector2(1280, 720)
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.draw.connect(func(): _snap_draw_fx(over))
	inner.add_child(over)
	capturing = true
	wm.flush()
	wf.flush()
	add_child(vp)
	await RenderingServer.frame_post_draw
	capturing = false
	if not is_instance_valid(vp):
		return null
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.get_width() < 8:
		return null
	return ImageTexture.create_from_image(img)

## Draw the overlay's "over the item" work (seams, scratches…) onto the snapshot's canvas.
func _snap_draw_fx(c: Control) -> void:
	var keep := fx
	fx = c
	_draw_fx()
	fx = keep

## Subclasses draw their "under the item" work here (repair: the fresh break edge).
func _snap_draw_under(_c: Control) -> void:
	pass

## Subclasses add copies of extra nodes (repair: the glued shards) to the snapshot.
func _snap_extra(_parent: Node) -> void:
	pass

## `now`: the result counts at once, before the fade (when it's paid for).
func finish(result: Dictionary, now := false) -> void:
	if _closing:
		return
	if before_tex != null and not result.is_empty():
		result["before_tex"] = before_tex
	if after_tex != null and not result.is_empty():
		result["after_tex"] = after_tex
	_closing = true
	if now:
		done.emit(result)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.22)
	await tw.finished
	if not now:
		done.emit(result)
	queue_free()

func cancel() -> void:
	if not _finishing:
		finish({})

func _on_primary() -> void:
	_primary()

func shake_art(strength := 6.0) -> void:
	if PatinaSettings.less_motion:
		return
	var base := item_rect.position
	var tw := create_tween()
	for i in 5:
		tw.tween_property(art, "position", base + Vector2(randf_range(-1, 1), randf_range(-0.5, 0.5)) * strength, 0.035)
	tw.tween_property(art, "position", base, 0.05)

func pop_art() -> void:
	var tw := create_tween()
	tw.tween_property(art, "scale", Vector2(1.05, 1.05), 0.09)
	tw.tween_property(art, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

## A floating word above a point ("Perfect!", "-3 condition"…): bright text on a dark ink pill so it
## reads on any item colour.
func float_text(txt: String, at: Vector2, col: Color = Palette.PAPER, size := 26) -> void:
	var f: Font = Palette.font_ui_black
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 34
	var h := size + 18.0
	var pill := Control.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size = Vector2(w, h)
	pill.position = (at - pill.size * 0.5).clamp(MAT.position + Vector2(8, 8), MAT.end - pill.size - Vector2(8, 8))
	pill.pivot_offset = pill.size * 0.5
	pill.add_to_group("ws_float")
	var fg := col
	if fg.get_luminance() < 0.5:
		fg = fg.lightened(0.45)
	pill.draw.connect(func():
		Palette.draw_round_rect(pill, Rect2(Vector2(2, 4), pill.size), h * 0.5, Color(0, 0, 0, 0.35))
		Palette.draw_round_rect(pill, Rect2(Vector2.ZERO, pill.size), h * 0.5, Color("#2a1e17", 0.94), fg.darkened(0.1), 2.5)
		pill.draw_string(f, Vector2(17, h * 0.5 + size * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, fg))
	add_child(pill)
	pill.scale = Vector2(0.6, 0.6)
	var tw := pill.create_tween()
	tw.tween_property(pill, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(pill, "position:y", pill.position.y - 40, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(pill, "modulate:a", 0.0, 0.35).set_delay(0.5)
	tw.tween_callback(pill.queue_free)

## A quick full-screen colour pulse (a red sting when a fake gives itself away).
func flash(col: Color) -> void:
	var r := ColorRect.new()
	r.color = Color(col, 0.0)
	var w := ScreenFit.whole(self)
	r.position = w.position
	r.size = w.size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.32, 0.07)
	tw.tween_property(r, "color:a", 0.0, 0.5)
	tw.tween_callback(r.queue_free)

## Dot at your elbow: a framed bust that changes expression with a handwritten line beside it.
func dot_tip(txt: String, expr := "neutral") -> void:
	if dot_panel == null:
		dot_panel = PaperPanel.new()
		dot_panel.look = "plain"
		dot_panel.padding = 12
		dot_panel.seed = 9
		dot_panel.paper_color = Palette.MANILA
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		dot_panel.add_child(hb)
		dot_bust = WS.portrait_bust("dot", expr, 76)
		dot_bust.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		hb.add_child(dot_bust)
		dot_text = RichTextLabel.new()
		dot_text.bbcode_enabled = true
		dot_text.fit_content = true
		dot_text.scroll_active = false
		dot_text.custom_minimum_size.x = 140
		dot_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dot_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot_text.add_theme_font_override("normal_font", Palette.font_hand)
		dot_text.add_theme_font_size_override("normal_font_size", 19)
		dot_text.add_theme_color_override("default_color", Palette.INK)
		dot_text.add_theme_constant_override("line_separation", -3)
		hb.add_child(dot_text)
		rail.add_child(dot_panel)
	else:
		WS.set_bust_expr(dot_bust, expr)
		var tw := dot_panel.create_tween()
		dot_panel.pivot_offset = dot_panel.size * 0.5
		tw.tween_property(dot_panel, "scale", Vector2(1.04, 1.04), 0.08)
		tw.tween_property(dot_panel, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)
	dot_text.text = txt

## A labelled meter inside the note.
class Meter extends Control:
	var caption := ""
	var value := 0.0
	var col := Palette.TEAL
	var marks: Array = []      # [[from, to, Color]] bands drawn on the track
	var word := ""
	func _init() -> void:
		custom_minimum_size = Vector2(220, 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var f: Font = Palette.font_ui_bold
		draw_string(f, Vector2(0, 15), caption.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
		if word != "":
			var w := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string(f, Vector2(size.x - w, 15), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK)
		var r := Rect2(0, 22, size.x, 16)
		Palette.draw_round_rect(self, r, 8, Palette.PAPER_DARK, Palette.INK, 2)
		for m in marks:
			var a := r.position.x + 3 + (r.size.x - 6) * float(m[0])
			var b := r.position.x + 3 + (r.size.x - 6) * float(m[1])
			draw_rect(Rect2(a, r.position.y + 3, b - a, r.size.y - 6), m[2])
		var tt := clampf(value, 0, 1)
		if tt > 0.01:
			var fr := Rect2(r.position + Vector2(3, 3), Vector2(maxf((r.size.x - 6) * tt, 10), r.size.y - 6))
			Palette.draw_round_rect(self, fr, 5, col)
			draw_line(fr.position + Vector2(4, 2), Vector2(fr.end.x - 4, fr.position.y + 2), Color(1, 1, 1, 0.3), 2.0)

func add_meter(caption: String, col: Color) -> Meter:
	var m := Meter.new()
	m.caption = caption
	m.col = col
	note_extra.add_child(m)
	return m

# ---- virtual hooks --------------------------------------------------------------------------
func _pre_build() -> void:
	pass
func _after_art() -> void:
	pass
func _build() -> void:
	pass
func _tick(_d: float) -> void:
	pass
func _draw_fx() -> void:
	pass
func _draw_top() -> void:
	pass
func _press(_p: Vector2) -> void:
	pass
func _drag(_p: Vector2, _rel: Vector2) -> void:
	pass
func _release(_p: Vector2) -> void:
	pass
func _hover(_p: Vector2) -> void:
	pass
func _primary() -> void:
	finish({})
