class_name StatBar
extends Control
## A small labelled meter drawn as an inked pill, e.g. condition / dirt. Value 0..100.
##   var b := StatBar.make("Condition", 72, Palette.SAGE); b.invert_good = false
## invert_good = true means "low is good" (dirt): the colour runs green->brown as value rises.

@export var caption: String = "Condition"
@export var value: float = 50.0:
	set(v):
		value = clampf(v, 0, 100)
		queue_redraw()
@export var bar_color: Color = Palette.SAGE
@export var invert_good := false
@export var show_number := true
var _shown := 0.0

static func make(cap: String, v: float, col: Color = Palette.SAGE, invert := false) -> StatBar:
	var b := StatBar.new()
	b.caption = cap
	b.value = v
	b.bar_color = col
	b.invert_good = invert
	return b

func _init() -> void:
	custom_minimum_size = Vector2(240, 46)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	var tw := create_tween()
	tw.tween_method(func(x): _shown = x; queue_redraw(), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.12)

## The same words (and thresholds) as ItemDB.condition_label / dirt_label, so a meter never
## disagrees with a tray badge, a tag or a customer line.
func word() -> String:
	if invert_good:
		return ItemDB.dirt_label({"dirt": int(round(value))})
	return ItemDB.condition_label({"condition": int(round(value))})

func tier_color() -> Color:
	if invert_good:
		return ItemDB.dirt_color({"dirt": int(round(value))})
	return ItemDB.condition_color({"condition": int(round(value))})

func _draw() -> void:
	var f: Font = Palette.font_ui_bold
	draw_string(f, Vector2(0, 16), caption.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.INK_SOFT)
	var wtxt := word()
	if show_number:
		wtxt += "  %d" % int(round(value))
	var ww := f.get_string_size(wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(f, Vector2(size.x - ww, 16), wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, tier_color().darkened(0.15))
	var r := Rect2(0, 24, size.x, 16)
	Palette.draw_round_rect(self, r, 8, Palette.PAPER_DARK, Palette.INK, 2)
	var t := value / 100.0 * _shown
	if t > 0.01:
		var col := tier_color()
		var fr := Rect2(r.position + Vector2(3, 3), Vector2(maxf((r.size.x - 6) * t, 10), r.size.y - 6))
		Palette.draw_round_rect(self, fr, 5, col)
		draw_line(fr.position + Vector2(4, 2), Vector2(fr.end.x - 4, fr.position.y + 2), Color(1, 1, 1, 0.3), 2.0)
	for i in range(1, 4):
		var x := r.position.x + r.size.x * i / 4.0
		draw_line(Vector2(x, r.position.y + 3), Vector2(x, r.position.y + 7), Color(Palette.INK, 0.35), 1.0)
