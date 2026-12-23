class_name PriceTag
extends Control
## A manila price tag hanging on a string, handwritten price, gentle sway.
## The string's top (the hook point) is at the top-centre of this control.
##   var t := PriceTag.make(45); t.old_price = 60   # shows a struck-out old price
## Set `text` instead of `price` for words ("SOLD", "Make offer").
## Tapping it emits `tapped` (it is a 64px+ target).

signal tapped()

@export var price: int = 0:
	set(v):
		price = v
		queue_redraw()
@export var old_price: int = 0:
	set(v):
		old_price = v
		queue_redraw()
@export var text: String = "":
	set(v):
		text = v
		queue_redraw()
@export var string_len: float = 34.0
@export var tag_color: Color = Palette.MANILA
@export var sway := true
@export var ink: Color = Palette.INK
var _t := randf() * 10.0
var _kick := 0.0

static func make(p: int, txt: String = "") -> PriceTag:
	var t := PriceTag.new()
	t.price = p
	t.text = txt
	return t

func _init() -> void:
	custom_minimum_size = Vector2(112, 128)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _process(delta: float) -> void:
	if sway or _kick > 0.001:
		_t = PatinaSettings.loop_time(_t + delta)
		_kick = lerpf(_kick, 0.0, delta * 2.2)
		queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_kick = 1.0
		tapped.emit()

func label_text() -> String:
	return text if text != "" else Palette.money_str(price)

func _draw() -> void:
	var hook := Vector2(size.x * 0.5, 4)
	var ang := (sin(_t * 1.3) * 0.035 if sway else 0.0) + sin(_t * 7.0) * 0.18 * _kick
	var tw := size.x - 16.0
	var th := size.y - string_len - 14.0
	# hook nail
	draw_circle(hook + Vector2(1, 2), 4.5, Color(Palette.INK, 0.3))
	draw_circle(hook, 4.5, Palette.BRASS_DARK)
	draw_circle(hook - Vector2(1, 1), 2.0, Palette.BRASS_LIGHT)
	draw_set_transform(hook, ang, Vector2.ONE)
	var hole := Vector2(0, string_len + 14)
	# string: two strands from hook to hole
	draw_line(Vector2(0, 0), hole + Vector2(-3, 0), Color("#7a5a44"), 1.6, true)
	draw_line(Vector2(0, 0), hole + Vector2(3, 0), Color("#9a7a5f"), 1.6, true)
	var top := string_len
	var pts := PackedVector2Array([
		Vector2(-tw * 0.5 + 16, top), Vector2(tw * 0.5 - 16, top), Vector2(tw * 0.5, top + 16),
		Vector2(tw * 0.5, top + th), Vector2(-tw * 0.5, top + th), Vector2(-tw * 0.5, top + 16)])
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(3, 4))
	draw_colored_polygon(shadow, Color(Palette.INK, 0.22))
	var cols := PackedColorArray()
	for p in pts:
		cols.append(tag_color.lightened(0.08).lerp(tag_color.darkened(0.05), (p.y - top) / th))
	draw_polygon(pts, cols)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, Color(Palette.INK, 0.85), 2.0, true)
	# reinforced hole
	draw_circle(hole, 7.5, tag_color.darkened(0.1))
	draw_arc(hole, 7.5, 0, TAU, 20, Color(Palette.INK, 0.6), 1.5, true)
	draw_circle(hole, 3.5, Color(Palette.INK, 0.75))
	# handwriting
	var f: Font = Palette.font_hand
	var s := label_text()
	var fs := 34 if s.length() <= 5 else (28 if s.length() <= 7 else 22)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base_y := top + th * 0.5 + 18.0
	if old_price > 0:
		var os := Palette.money_str(old_price)
		var ow := f.get_string_size(os, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(f, Vector2(-ow * 0.5, top + 36), os, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(ink, 0.6))
		draw_line(Vector2(-ow * 0.5 - 3, top + 30), Vector2(ow * 0.5 + 3, top + 26), Palette.DANGER, 2.2, true)
		base_y += 10
	draw_string(f, Vector2(-w * 0.5, base_y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
