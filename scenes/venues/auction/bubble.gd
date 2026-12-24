extends Control
## Paper speech bubble with a tail (P5). Text types out fast (auctioneer patter) and the bubble pops in.
##   var b := Bubble.new(); add_child(b); b.say("Sixty!", Vector2(tip_x, tip_y), 2.0, "down_left")
## The tip is the point the tail touches (the speaker's mouth / head). The bubble sits above it.

const TAIL_MIN := 14.0     # how much of the tail shows, at least

var text := ""
var shown := 0.0
var speed := 70.0          # characters per second
var max_w := 300.0
var min_x := 8.0
var min_y := 92.0
var font_size := 19
var tail := "down_left"    # down_left | down_right | right | left
var tip := Vector2.ZERO
var accent := Palette.INK
var hold := 2.5
var bold_first := false
var _life := 0.0
var _a := 0.0
var _rect := Rect2()
var _font: Font
var _lines: PackedStringArray = []

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = Palette.font_body_medium
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func say(t: String, at: Vector2, secs := 2.5, tail_dir := "down_left", col := Palette.INK) -> void:
	text = t
	tip = at
	hold = secs
	tail = tail_dir
	accent = col
	shown = 0.0
	_life = 0.0
	_layout()
	visible = true
	if _a < 0.5:
		_a = 0.0

## Hide at once (no fade), so a new speaker's bubble never overlaps a fading one.
func clear() -> void:
	_life = hold + 10.0
	_a = 0.0
	queue_redraw()

func _layout() -> void:
	var above := tail.begins_with("down")
	var row := max_w - 32
	_lines = _wrap(text, row)
	# too long for the room above the speaker: wider, to the left, instead of down over its own tail
	var widest := tip.x - min_x + (max_w - 26.0 if tail == "down_left" else 26.0)
	while above and min_y + _height() > tip.y - TAIL_MIN and row + 32 < widest:
		row += 10
		_lines = _wrap(text, row)
	var w := 0.0
	for l in _lines:
		w = maxf(w, _font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var h := _height()
	w += 32
	var pos := Vector2.ZERO
	match tail:
		"down_left":
			pos = tip + Vector2(-26 - maxf(0.0, w - max_w), -h - 22)
		"down_right":
			pos = tip + Vector2(-w + 26, -h - 22)
		"right":
			pos = tip + Vector2(-w - 22, -h * 0.5)
		_:
			pos = tip + Vector2(22, -h * 0.5)
	pos.x = clampf(pos.x, min_x, 1272 - w)
	pos.y = clampf(pos.y, min_y, 712 - h)
	_rect = Rect2(pos, Vector2(w, h))
	if above:
		tip.y = maxf(tip.y, _rect.end.y + TAIL_MIN)   # (Gus has no room to the left: his tail reaches lower)

func _height() -> float:
	return _lines.size() * (font_size + 6) + 22

func _wrap(t: String, width: float) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for word in t.split(" "):
		var trial := word if cur == "" else cur + " " + word
		if _font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = trial
	if cur != "":
		out.append(cur)
	return out

func _process(delta: float) -> void:
	_life += delta
	shown = minf(float(text.length()), shown + delta * speed)
	var target := 1.0 if _life < hold + text.length() / speed else 0.0
	_a = move_toward(_a, target, delta * (6.0 if target > 0.5 else 3.0))
	queue_redraw()

func _draw() -> void:
	if _a <= 0.01 or text == "":
		return
	var s := 0.85 + 0.15 * minf(1.0, _a * 1.6)
	var c := _rect.get_center()
	draw_set_transform(c, 0, Vector2(s, s))
	var r := Rect2(_rect.position - c, _rect.size)
	var col := Color(Palette.PAPER_LIGHT, _a)
	var ink := Color(accent, _a)
	# tail polygon
	var t := tip - c
	var base1 := Vector2.ZERO
	var base2 := Vector2.ZERO
	match tail:
		"down_left", "down_right":
			var bx := clampf(t.x, r.position.x + 18, r.end.x - 40)
			base1 = Vector2(bx, r.end.y - 2)
			base2 = Vector2(bx + 24, r.end.y - 2)
		"right":
			base1 = Vector2(r.end.x - 2, -10)
			base2 = Vector2(r.end.x - 2, 10)
		_:
			base1 = Vector2(r.position.x + 2, -10)
			base2 = Vector2(r.position.x + 2, 10)
	# shadow
	Palette.draw_round_rect(self, Rect2(r.position + Vector2(3, 5), r.size), 16, Color(0, 0, 0, 0.22 * _a))
	draw_colored_polygon(PackedVector2Array([base1 + Vector2(3, 5), base2 + Vector2(3, 5), t + Vector2(3, 5)]), Color(0, 0, 0, 0.22 * _a))
	Palette.draw_round_rect(self, r, 16, col, ink, 3)
	draw_colored_polygon(PackedVector2Array([base1, base2, t]), col)
	draw_line(base1, t, ink, 3.0, true)
	draw_line(base2, t, ink, 3.0, true)
	draw_line(base1 + Vector2(2, -1), base2 + Vector2(-2, -1), col, 5.0)
	# typed text
	var left := int(shown)
	var y := r.position.y + 13 + font_size
	for l in _lines:
		if left <= 0:
			break
		var part := l.substr(0, left)
		draw_string(_font, Vector2(r.position.x + 16, y), part, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(Palette.INK, _a))
		left -= l.length() + 1
		y += font_size + 6
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
