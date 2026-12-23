class_name VNDialogueBox
extends Control
## Paper dialogue box with deckled edges, the speaker's name on a coloured ribbon tab,
## typewriter text (with little pauses at punctuation) and a bouncing continue mark.
## Compact (about 136 px of paper at 720p: room for three lines, no acres of blank paper) so the busts above it read down to mid-chest.
## `quick_bar` is a row along the paper's top-right edge where the VN runner puts its
## icon-only quick-menu buttons (Auto / Skip / Log / Hide / Options).

signal typing_finished()
## A line too long for the usual paper needs this many extra pixels of height (0 for most lines).
signal extra_changed(extra: float)

const PAPER_TOP := 20.0
const FONT_SIZE := 27
## Height of the whole box for an ordinary line, and the clear paper kept under the text.
const BASE_H := 156.0
const TEXT_FOOT := 4.0

var text_label: RichTextLabel
var quick_bar: HBoxContainer
var speaker_name := ""
## "AUTO" / "SKIP" while those modes run: drawn as a teal ribbon on the box's top edge.
var mode_tag := "":
	set(v):
		mode_tag = v
		queue_redraw()
var ribbon_color := Palette.WOOD_DARK
var typing := false
var show_continue := false
var _chars := 0.0
var _total := 0
var _plain := ""
var _pause := 0.0
var _t := 0.0
var _cont_a := 0.0
var _ribbon_a := 0.0:
	set(v):
		_ribbon_a = v
		queue_redraw()
var _ribbon_w := 0.0
var _seed := 4242
## What moves on the paper (the continue mark, the AUTO / SKIP chevrons): the paper itself is only drawn
## again when it changes.
var _moving: Control
var _moved := false
## Typewriter blip pitch (set per speaker by the VN runner); 0 = silent.
var blip_pitch := 1.0
var _blip_n := 0
## Height an ordinary line gets here (the booth's haggle box is a little taller).
var base_h := BASE_H
## Extra paper height for the line on show (see extra_changed).
var extra := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	_moving = Control.new()
	_moving.set_anchors_preset(Control.PRESET_FULL_RECT)
	_moving.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moving.draw.connect(_draw_moving)
	add_child(_moving)
	text_label = RichTextLabel.new()
	text_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING   # no word-jumping while typing
	text_label.bbcode_enabled = true
	text_label.scroll_active = false
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_size_text()
	Palette.settings_changed.connect(_size_text)
	text_label.add_theme_font_override("normal_font", Palette.font_body)
	text_label.add_theme_font_override("italics_font", Palette.font_body_italic)
	text_label.add_theme_font_override("bold_font", Palette.font_body_bold)
	text_label.add_theme_font_override("bold_italics_font", Palette.font_body_italic)
	text_label.add_theme_constant_override("line_separation", 2)
	text_label.add_theme_color_override("default_color", Palette.INK)
	text_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	text_label.offset_left = 48
	text_label.offset_right = -66
	text_label.offset_top = PAPER_TOP + 25
	text_label.offset_bottom = -4
	add_child(text_label)
	quick_bar = HBoxContainer.new()
	quick_bar.add_theme_constant_override("separation", 0)
	quick_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	quick_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	quick_bar.offset_right = -22
	quick_bar.offset_top = PAPER_TOP - 34
	quick_bar.offset_bottom = PAPER_TOP + 30
	add_child(quick_bar)
	quick_bar.item_rect_changed.connect(queue_redraw)   # the AUTO / SKIP ribbon sits beside it
	resized.connect(_on_resized)

## A new screen shape can wrap the line differently: measure it again, once the text has its new width.
func _on_resized() -> void:
	queue_redraw()
	if _plain != "":
		_center_text.call_deferred()

## cps <= 0 shows the whole line at once.
func show_line(name: String, col: Color, bbtext: String) -> void:
	speaker_name = name
	ribbon_color = col
	var f: Font = Palette.font_title_bold
	_ribbon_w = f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 52 if name != "" else 0.0
	text_label.text = bbtext
	_total = text_label.get_total_character_count()
	_plain = text_label.get_parsed_text()
	_chars = 0.0
	_pause = 0.0
	show_continue = false
	_cont_a = 0.0
	typing = true
	text_label.visible_characters = 0
	_center_text()
	if PatinaSettings.chars_per_second() <= 0.0:
		finish()
	if name != "":
		_ribbon_a = 0.0
		create_tween().tween_property(self, "_ribbon_a", 1.0, 0.18)
	queue_redraw()

## Short lines sit a little lower so one-liners don't hug the top edge above empty paper; a line that
## needs more room than the usual paper asks for it (extra_changed), so no text is ever cut off.
func _center_text() -> void:
	var top := PAPER_TOP + 25.0
	var h := float(text_label.get_content_height())
	var need := ceilf(h - (base_h - top - TEXT_FOOT))
	need = need + 8.0 if need > 0.0 else 0.0   # paper that grows keeps a margin under the last row
	if not is_equal_approx(need, extra):
		extra = need
		extra_changed.emit(extra)
	var avail := base_h + extra - top - TEXT_FOOT
	text_label.offset_top = top
	if h > 0.0 and h < avail * 0.7:
		text_label.offset_top = top + roundf((avail - h) * 0.42)

## "Larger story text" was switched: the line on show changes size where it stands.
func _size_text() -> void:
	var fs := PatinaSettings.story_size(FONT_SIZE)
	if text_label.get_theme_font_size("normal_font_size") == fs:
		return
	for k in ["normal_font_size", "italics_font_size", "bold_font_size", "bold_italics_font_size"]:
		text_label.add_theme_font_size_override(k, fs)
	if extra > 0.0:
		extra = 0.0
		extra_changed.emit(extra)
	if _plain != "":
		_center_text()

func finish() -> void:
	text_label.visible_characters = -1
	if typing:
		typing = false
		typing_finished.emit()

func _process(delta: float) -> void:
	_t = PatinaSettings.loop_time(_t + delta)
	if typing:
		var cps := PatinaSettings.chars_per_second()
		if cps <= 0.0:
			finish()
		elif _pause > 0.0:
			_pause -= delta
		else:
			var before := int(_chars)
			_chars += cps * delta
			var now := int(_chars)
			if now > before and now <= _plain.length():
				var ch := _plain[now - 1]
				var nxt := _plain[now] if now < _plain.length() else " "
				if nxt == " " or nxt == "\n":
					if ch in [".", "!", "?"]:
						_pause = 7.0 / cps
						_chars = float(now)
					elif ch in [",", ";", ":", "—"]:
						_pause = 3.0 / cps
						_chars = float(now)
			if now > before and blip_pitch > 0.0:
				_blip_n += now - before
				if _blip_n >= 3:
					_blip_n = 0
					PSfx.play("blip", blip_pitch * randf_range(0.94, 1.06), -14.0)
			if now >= _total:
				finish()
			else:
				text_label.visible_characters = now
	if show_continue:
		_cont_a = minf(1.0, _cont_a + delta * 5.0)
	var moves := show_continue or mode_tag != ""
	if moves or _moved:
		_moving.queue_redraw()
	_moved = moves

func _draw() -> void:
	var r := Rect2(Vector2(0, PAPER_TOP), Vector2(size.x, size.y - PAPER_TOP))
	Palette.draw_paper(self, r, _seed, Palette.PAPER, {"amp": 4.0, "alpha": 0.97, "shadow": 1.6, "shadow_scale": 1.6})
	var inner := r.grow(-10)
	# speaker-tinted edge: a soft wash under the top edge + coloured rule, fading in with the ribbon
	var tint := Color(ribbon_color, 0.0) if speaker_name == "" else ribbon_color
	var ta := _ribbon_a if speaker_name != "" else 0.0
	if ta > 0.0:
		var top := r.position.y + 4
		draw_polygon(PackedVector2Array([Vector2(8, top), Vector2(size.x - 8, top), Vector2(size.x - 8, top + 34), Vector2(8, top + 34)]),
			PackedColorArray([Color(tint, 0.16 * ta), Color(tint, 0.16 * ta), Color(tint, 0.0), Color(tint, 0.0)]))
		draw_line(Vector2(inner.position.x, inner.position.y), Vector2(inner.end.x, inner.position.y), Color(tint, 0.75 * ta), 3.0)
	draw_rect(inner, Color(Palette.PAPER_SHADE, 0.5), false, 1.5)
	for c in [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]:
		draw_circle(c, 3.0, Color(Palette.BRASS_DARK, 0.6))
	if speaker_name != "" and _ribbon_a > 0.0:
		_draw_ribbon()
	if mode_tag != "":
		_draw_mode_tag()

func _draw_moving() -> void:
	if mode_tag != "":
		_draw_chevrons()
	if show_continue:
		var b := absf(sin(_t * 4.0)) * 6.0
		var p := Vector2(size.x - 40, size.y - 26 - b)
		var a := _cont_a
		var pts := PackedVector2Array([p + Vector2(-10, -7), p + Vector2(10, -7), p + Vector2(0, 7)])
		_moving.draw_colored_polygon(PackedVector2Array([pts[0] + Vector2(1, 3), pts[1] + Vector2(1, 3), pts[2] + Vector2(1, 3)]), Color(Palette.INK, 0.25 * a))
		_moving.draw_colored_polygon(pts, Color(Palette.BRASS, a))
		pts.append(pts[0])
		_moving.draw_polyline(pts, Color(Palette.BRASS_DARK, a), 2.0, true)
		_moving.draw_line(Vector2(size.x - 51, size.y - 16), Vector2(size.x - 29, size.y - 16), Color(Palette.INK, 0.18 * a * (1.0 - b / 8.0)), 3.0, true)

const TAG_FS := 19

func _mode_tag_rect() -> Rect2:
	var w := Palette.font_ui_black.get_string_size(mode_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FS).x + 74.0
	var right := (quick_bar.position.x if quick_bar and quick_bar.size.x > 0 else size.x - 360.0) - 14.0
	return Rect2(right - w, PAPER_TOP - 15.0, w, 34.0)

func _draw_mode_tag() -> void:
	var r := _mode_tag_rect()
	var w := r.size.x
	var h := r.size.y
	var x0 := r.position.x
	var y0 := r.position.y
	var col := Palette.TEAL if mode_tag == "AUTO" else Palette.PLUM
	var dark := col.darkened(0.35)
	# swallow-tail ends
	draw_colored_polygon(PackedVector2Array([Vector2(x0 - 14, y0 + 6), Vector2(x0 + 6, y0 + 6), Vector2(x0 + 6, y0 + h + 4), Vector2(x0 - 14, y0 + h + 4), Vector2(x0 - 6, y0 + 5 + h * 0.5)]), dark)
	draw_colored_polygon(PackedVector2Array([Vector2(x0 + w - 6, y0 + 6), Vector2(x0 + w + 14, y0 + 6), Vector2(x0 + w + 6, y0 + 5 + h * 0.5), Vector2(x0 + w + 14, y0 + h + 4), Vector2(x0 + w - 6, y0 + h + 4)]), dark)
	draw_rect(Rect2(x0 + 2, y0 + 3, w, h), Color(Palette.INK, 0.25))
	draw_rect(Rect2(x0, y0, w, h), col)
	draw_rect(Rect2(x0, y0, w, 5), Color(1, 1, 1, 0.16))
	draw_string(Palette.font_ui_black, Vector2(x0 + 16, y0 + 24), mode_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FS, Palette.PAPER_LIGHT)

## ">>" for auto, ">>>" racing for skip.
func _draw_chevrons() -> void:
	var r := _mode_tag_rect()
	var x0 := r.position.x
	var y0 := r.position.y
	var h := r.size.y
	var tw := r.size.x - 74.0
	var n := 2 if mode_tag == "AUTO" else 3
	var speed := 2.0 if mode_tag == "AUTO" else 5.0
	for i in n:
		var ph := fmod(_t * speed - i * 0.33, 1.0)
		var a := 1.0 if PatinaSettings.less_motion else 0.35 + 0.65 * (1.0 - absf(ph - 0.5) * 2.0)
		var cx := x0 + 16 + tw + 14 + i * 11.0
		var cy := y0 + h * 0.5
		_moving.draw_polyline(PackedVector2Array([Vector2(cx - 4, cy - 7), Vector2(cx + 3, cy), Vector2(cx - 4, cy + 7)]), Color(Palette.GLOW, a), 3.0, true)

func _draw_ribbon() -> void:
	var a := _ribbon_a
	var x0 := 30.0
	var y0 := 0.0
	var h := 40.0
	var w := _ribbon_w * (0.85 + 0.15 * a)
	var col := Color(ribbon_color, a)
	var dark := Color(ribbon_color.darkened(0.35), a)
	# folded tails tucked behind the ribbon
	draw_colored_polygon(PackedVector2Array([Vector2(x0 - 18, y0 + 12), Vector2(x0 + 8, y0 + 12), Vector2(x0 + 8, y0 + h + 6), Vector2(x0 - 18, y0 + h + 6), Vector2(x0 - 8, y0 + 12 + (h - 6) * 0.5)]), dark)
	draw_colored_polygon(PackedVector2Array([Vector2(x0 + w - 8, y0 + 12), Vector2(x0 + w + 18, y0 + 12), Vector2(x0 + w + 8, y0 + 12 + (h - 6) * 0.5), Vector2(x0 + w + 18, y0 + h + 6), Vector2(x0 + w - 8, y0 + h + 6)]), dark)
	draw_colored_polygon(PackedVector2Array([Vector2(x0, y0 + h), Vector2(x0 + 8, y0 + h + 6), Vector2(x0 + 8, y0 + h)]), Color(Palette.INK, 0.6 * a))
	draw_colored_polygon(PackedVector2Array([Vector2(x0 + w, y0 + h), Vector2(x0 + w - 8, y0 + h + 6), Vector2(x0 + w - 8, y0 + h)]), Color(Palette.INK, 0.6 * a))
	# shadow + main band
	draw_rect(Rect2(x0 + 3, y0 + 4, w, h), Color(Palette.INK, 0.25 * a))
	draw_rect(Rect2(x0, y0, w, h), col)
	draw_rect(Rect2(x0, y0, w, 6), Color(1, 1, 1, 0.14 * a))
	draw_rect(Rect2(x0, y0 + h - 5, w, 5), Color(0, 0, 0, 0.14 * a))
	# stitched edges
	var y1 := y0 + 6.0
	var y2 := y0 + h - 6.0
	var x := x0 + 8.0
	while x < x0 + w - 12:
		draw_line(Vector2(x, y1), Vector2(x + 6, y1), Color(1, 1, 1, 0.35 * a), 1.2)
		draw_line(Vector2(x, y2), Vector2(x + 6, y2), Color(1, 1, 1, 0.35 * a), 1.2)
		x += 11.0
	var f: Font = Palette.font_title_bold
	draw_string(f, Vector2(x0 + 27, y0 + 30), speaker_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(0, 0, 0, 0.3 * a))
	draw_string(f, Vector2(x0 + 26, y0 + 28), speaker_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(Palette.PAPER_LIGHT, a))
