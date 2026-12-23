class_name VNHistory
extends Control
## Backlog panel: every line shown so far (speaker name in their colour) and the choices made.

signal closed()

var _list: VBoxContainer
var _scroll: ScrollContainer
var _panel: PaperPanel
var _fade: Control
var _last_scroll := -1
var _scroll_idle := 1.0
var _spacer: Control

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(Palette.NIGHT, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_panel = PaperPanel.new()
	_panel.look = "card"
	_panel.padding = 34
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.offset_left = 150
	_panel.offset_right = -150
	_panel.offset_top = 36
	_panel.offset_bottom = -36
	_panel.seed = 77
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := Palette.label("The Story So Far", Palette.font_title_bold, 34, Palette.INK)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close_b := IconButton.make("close", "Close", 54)
	close_b.pressed.connect(close)
	head.add_child(close_b)
	var rule := Control.new()
	rule.custom_minimum_size = Vector2(0, 6)
	rule.draw.connect(func(): rule.draw_line(Vector2(0, 3), Vector2(rule.size.x, 3), Palette.BRASS_DARK, 1.5))
	v.add_child(rule)
	var wrap := Control.new()
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.clip_contents = true
	v.add_child(wrap)
	_scroll = ScrollContainer.new()
	_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	wrap.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 14)
	_scroll.add_child(_list)
	# soft paper fade along the top edge, so older lines dissolve under the header instead of being cut
	var fade := Control.new()
	_fade = fade
	fade.modulate.a = 0.0
	fade.set_anchors_preset(Control.PRESET_TOP_WIDE)
	fade.offset_bottom = 34
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.draw.connect(func():
		var c0 := Color(_panel.paper_color.lightened(0.05), 1.0)
		var c1 := Color(_panel.paper_color.lightened(0.05), 0.0)
		fade.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(fade.size.x, 0), Vector2(fade.size.x, fade.size.y), Vector2(0, fade.size.y)]),
			PackedColorArray([c0, c0, c1, c1])))
	wrap.add_child(fade)

func open(entries: Array) -> void:
	for c in _list.get_children():
		c.queue_free()
	if entries.is_empty():
		_list.add_child(_entry("", Palette.INK, "[i]Nothing has been said yet.[/i]"))
	for e in entries.slice(maxi(0, entries.size() - 150)):
		if e.get("choice", false):
			_list.add_child(_choice_entry(str(e.text)))
		else:
			_list.add_child(_entry(e.get("name", ""), e.get("color", Palette.INK), e.text if e.get("name", "") != "" else "[i]" + e.text + "[/i]", str(e.get("who", ""))))
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)
	await get_tree().process_frame
	await get_tree().process_frame
	_snap_to_row()

## Scroll to the newest lines, but start the view exactly on a row boundary (padding the end of the
## list a little if needed) so the top row is never half-clipped under the header at rest.
func _snap_to_row() -> void:
	var view := _scroll.size.y
	var m := _list.size.y - view
	if m <= 0.0:
		_scroll.scroll_vertical = 0
		return
	var sep := float(_list.get_theme_constant("separation"))
	var y_r := -1.0
	for c in _list.get_children():
		var cy: float = c.position.y
		if cy >= m - 1.0 and (cy - m - sep >= 0.0 or cy - m < 1.0):
			y_r = cy
			break
	if y_r > m + 0.5:
		_spacer = Control.new()
		_spacer.custom_minimum_size = Vector2(0, y_r - m - sep)
		_list.add_child(_spacer)
		await get_tree().process_frame
	_scroll.scroll_vertical = int(round(maxf(y_r, m)))
	_last_scroll = _scroll.scroll_vertical
	_scroll_idle = 1.0

## The top paper fade only shows while the list is moving (never over a row at rest).
func _process(delta: float) -> void:
	if not visible or _fade == null:
		return
	if _scroll.scroll_vertical != _last_scroll:
		_last_scroll = _scroll.scroll_vertical
		_scroll_idle = 0.0
	else:
		_scroll_idle += delta
	var target := 1.0 if (_scroll_idle < 0.35 and _scroll.scroll_vertical > 0) else 0.0
	_fade.modulate.a = move_toward(_fade.modulate.a, target, delta * 6.0)

func _entry(name: String, col: Color, bb: String, who: String = "") -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var av := _Avatar.new()
	av.who = who
	av.col = col
	av.custom_minimum_size = Vector2(54, 54)
	av.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(av)
	var n := Palette.label(name, Palette.font_title_bold, 21, col.darkened(0.1))
	n.custom_minimum_size = Vector2(96, 0)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	n.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	n.add_theme_constant_override("line_spacing", -4)
	n.custom_minimum_size.y = 34
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(n)
	var bar := ColorRect.new()
	bar.color = Color(col, 0.5) if name != "" else Color(0, 0, 0, 0)
	bar.custom_minimum_size = Vector2(3, 0)
	row.add_child(bar)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = bb
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	r.add_theme_font_size_override("normal_font_size", PatinaSettings.story_size(21))
	r.add_theme_font_size_override("italics_font_size", PatinaSettings.story_size(21))
	r.add_theme_color_override("default_color", Palette.INK if name != "" else Palette.INK_SOFT)
	row.add_child(r)
	return row

## A choice the player made: a teal-washed slip with a check mark, clearly not dialogue.
func _choice_entry(text: String) -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 58)
	var slip := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Palette.TEAL, 0.12)
	sb.border_color = Color(Palette.TEAL, 0.6)
	sb.border_width_left = 4
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_right = 6
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	slip.add_theme_stylebox_override("panel", sb)
	m.add_child(slip)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	slip.add_child(h)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(28, 28)
	ic.draw.connect(func():
		ic.draw_circle(Vector2(14, 14), 13, Palette.TEAL)
		PIcons.draw(ic, "check", Vector2(14, 14), 16, Palette.PAPER_LIGHT))
	h.add_child(ic)
	var l := Palette.label("YOU CHOSE", Palette.font_ui_black, 14, Palette.TEAL)
	h.add_child(l)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = "“%s”" % text
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	r.add_theme_font_override("normal_font", Palette.font_body_medium)
	r.add_theme_font_size_override("normal_font_size", PatinaSettings.story_size(21))
	r.add_theme_color_override("default_color", Palette.TEAL.darkened(0.35))
	h.add_child(r)
	return m

## Round head-and-shoulders thumbnail cut from the character's neutral portrait (or a coloured
## initial / quill for the player and narration).
class _Avatar extends Control:
	var who := ""
	var col := Palette.INK
	var _has_tex := false
	func _ready() -> void:
		var tex: Texture2D = VNPortrait.find_texture(who, "neutral") if who not in ["", "you", "narrator"] else null
		if tex == null:
			return
		_has_tex = true
		# circular mask: this control's own drawing (a disc) clips the face crop drawn by its child
		var mask := Control.new()
		mask.set_anchors_preset(Control.PRESET_FULL_RECT)
		mask.offset_left = 2
		mask.offset_top = 2
		mask.offset_right = -2
		mask.offset_bottom = -2
		mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mask.draw.connect(func(): mask.draw_circle(mask.size * 0.5, mask.size.x * 0.5, Color.WHITE))
		add_child(mask)
		var at := AtlasTexture.new()
		at.atlas = tex
		var ts := tex.get_size()
		var k := ts.x / 600.0
		# face crop: per-character head box from data/cast.json ("head": [x, y, w, h] on the
		# 600x900 canvas), so hands / props near the face never fill the thumbnail
		var hb: Array = Palette.cast_info(who).get("head", [160, 150, 280, 280])
		at.region = Rect2(Vector2(float(hb[0]), float(hb[1])) * k, Vector2(float(hb[2]), float(hb[3])) * k)
		var tr := TextureRect.new()
		tr.texture = at
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mask.add_child(tr)
		var ring := Control.new()
		ring.set_anchors_preset(Control.PRESET_FULL_RECT)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.draw.connect(func(): ring.draw_arc(ring.size * 0.5, ring.size.x * 0.5 - 2.0, 0, TAU, 40, col.darkened(0.25), 2.5, true))
		add_child(ring)
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		if who == "" or who == "narrator":
			draw_circle(c, r * 0.62, Color(Palette.INK_SOFT, 0.12))
			PIcons.draw(self, "note", c, 18, Color(Palette.INK_SOFT, 0.55))
			return
		draw_circle(c + Vector2(0, 2), r + 2, Color(Palette.INK, 0.2))
		draw_circle(c, r + 2, col.darkened(0.25))
		draw_circle(c, r, Palette.PAPER_DARK)
		if _has_tex:
			return
		var f: Font = Palette.font_title_bold
		var s := "You" if who == "you" else Palette.cast_name(who).substr(0, 1)
		var fs := 15 if who == "you" else 22
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_circle(c, r, col)
		draw_string(f, c + Vector2(-w * 0.5, fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.PAPER_LIGHT)
		draw_arc(c, r, 0, TAU, 40, col.darkened(0.25), 2.5, true)

func close() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.15)
	await tw.finished
	visible = false
	closed.emit()
