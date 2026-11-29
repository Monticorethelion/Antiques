extends Control
## P6: a paper speech bubble with a tail that types its text out. Sits over a portrait.
##   var b := Bubble.new(); add_child(b); b.say("Hmph.", Vector2(330, 240), "down_left")
## `tip` is the point the tail touches (near the speaker's mouth). The bubble stays until replaced.

var text := ""
var shown := 0.0
var speed := 55.0
var max_w := 330.0
var font_size := 21
var tail := "down_left"   # down_left | down_right | left | right
var tip := Vector2.ZERO
var accent := Palette.INK
var _a := 0.0
var _rect := Rect2()
var _lines: PackedStringArray = []
var _font: Font
var _blip := 0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	_font = Palette.font_body_medium

func say(t: String, at: Vector2, tail_dir := "down_left", col: Color = Palette.INK) -> void:
	if _font == null:
		_font = Palette.font_body_medium
	text = t
	tip = at
	tail = tail_dir
	accent = col
	shown = 0.0
	_a = 0.0
	_layout()
	visible = true

func done() -> bool:
	return shown >= float(text.length())

func skip() -> void:
	shown = float(text.length())

func _layout() -> void:
	_lines = _wrap(text, max_w - 36)
	var w := 0.0
	for l in _lines:
		w = maxf(w, _font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var h := _lines.size() * (font_size + 7) + 26.0
	w += 36.0
	var pos := Vector2.ZERO
	match tail:
		"down_left":
			pos = tip + Vector2(-30, -h - 24)
		"down_right":
			pos = tip + Vector2(-w + 30, -h - 24)
		"left":
			pos = tip + Vector2(26, -h * 0.5)
		_:
			pos = tip + Vector2(-w - 26, -h * 0.5)
	pos.x = clampf(pos.x, 8, 1272 - w)
	pos.y = clampf(pos.y, 92, 712 - h)
	_rect = Rect2(pos, Vector2(w, h))

func _wrap(t: String, width: float) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for w in t.split(" "):
		var cand := w if line == "" else line + " " + w
		if _font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width and line != "":
			out.append(line)
			line = w
		else:
			line = cand
	out.append(line)
	return out

func _process(delta: float) -> void:
	if text == "":
		return
	_a = minf(1.0, _a + delta * 6.0)
	if shown < text.length():
		var before := int(shown)
		var cps := PatinaSettings.chars_per_second()
		if cps <= 0.0:
			shown = float(text.length())
		else:
			shown = minf(float(text.length()), shown + delta * maxf(speed, cps))
		if int(shown) / 3 != before / 3:
			_blip += 1
			if _blip % 2 == 0:
				PSfx.play("blip", 0.9 + randf() * 0.15, -14.0)
	queue_redraw()

func _draw() -> void:
	if text == "" or _a <= 0.0:
		return
	var s := 0.9 + 0.1 * ease(_a, -2.0)
	var c := _rect.get_center()
	draw_set_transform(c + (Vector2.ZERO), 0, Vector2(s, s))
	var r := Rect2(_rect.position - c, _rect.size)
	var t := tip - c
	var alpha := _a
	# tail
	var tb: Array
	match tail:
		"down_left":
			tb = [r.position + Vector2(26, r.size.y - 2), r.position + Vector2(56, r.size.y - 2)]
		"down_right":
			tb = [r.end - Vector2(56, 2), r.end - Vector2(26, 2)]
		"left":
			tb = [r.position + Vector2(2, r.size.y * 0.5 - 14), r.position + Vector2(2, r.size.y * 0.5 + 14)]
		_:
			tb = [Vector2(r.end.x - 2, r.position.y + r.size.y * 0.5 - 14), Vector2(r.end.x - 2, r.position.y + r.size.y * 0.5 + 14)]
	var shadow_off := Vector2(4, 5)
	Palette.draw_round_rect(self, Rect2(r.position + shadow_off, r.size), 18, Color(Palette.INK, 0.25 * alpha))
	draw_colored_polygon(PackedVector2Array([tb[0] + shadow_off, t + shadow_off, tb[1] + shadow_off]), Color(Palette.INK, 0.25 * alpha))
	Palette.draw_round_rect(self, r.grow(2.5), 20, Color(accent.darkened(0.25), alpha))
	draw_colored_polygon(PackedVector2Array([tb[0] + (tb[0] - t).normalized() * -0.0 + Vector2(-3, 0), t + (t - (tb[0] + tb[1]) * 0.5).normalized() * 3.0, tb[1] + Vector2(3, 0)]), Color(accent.darkened(0.25), alpha))
	Palette.draw_round_rect(self, r, 18, Color(Palette.PAPER_LIGHT, alpha))
	draw_colored_polygon(PackedVector2Array([tb[0], t, tb[1]]), Color(Palette.PAPER_LIGHT, alpha))
	# typed text
	var left := int(shown)
	var y := r.position.y + 13 + font_size
	for l in _lines:
		if left <= 0:
			break
		var part := l.substr(0, left)
		draw_string(_font, Vector2(r.position.x + 18, y), part, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(Palette.INK, alpha))
		left -= l.length() + 1
		y += font_size + 7
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
