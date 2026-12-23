extends Button
## P6: brass medallion with a pulsing ring and a paper caption, marking a spot you can visit in a venue.
## Set `caption` and `glyph` (a PIcons name). `locked` greys it and shows a small padlock.

var locked := false
var caption := ""
var glyph := "search"
var _t := randf() * 3.0

func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	size = Vector2(160, 118)
	custom_minimum_size = size
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, empty)
	button_down.connect(func():
		PSfx.play("click", 1.0, -4.0)
		scale = Vector2(0.94, 0.94))
	button_up.connect(func(): create_tween().tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK))
	pivot_offset = Vector2(80, 40)

func _process(delta: float) -> void:
	_t = PatinaSettings.loop_time(_t + delta)
	queue_redraw()

func _draw() -> void:
	var c := Vector2(80, 40)
	var k := fmod(_t, 1.8) / 1.8
	if not locked:
		draw_arc(c, 36 + k * 22, 0, TAU, 40, Color(1, 0.92, 0.65, 0.65 * (1.0 - k)), 3.0, true)
	draw_circle(c + Vector2(2, 4), 34, Color(0.23, 0.16, 0.12, 0.35))
	draw_circle(c, 34, Palette.INK)
	var rim := Palette.BRASS if not locked else Color("#9c8f82")
	draw_circle(c, 31, rim.darkened(0.25))
	draw_circle(c, 28, rim)
	draw_circle(c - Vector2(0, 2), 24, rim.lightened(0.2))
	PIcons.draw(self, glyph, c, 30, Palette.INK if not locked else Color(Palette.INK, 0.55))
	if locked:
		var lc := c + Vector2(24, 20)
		draw_circle(lc, 14, Palette.INK)
		draw_circle(lc, 12, Palette.PAPER_LIGHT)
		draw_arc(lc + Vector2(0, -3), 5, PI, TAU, 10, Palette.INK, 2.5)
		draw_rect(Rect2(lc + Vector2(-6, -2), Vector2(12, 9)), Palette.INK)
	var f := Palette.font_ui_black
	var w := f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 22
	var r := Rect2(80 - w * 0.5, 82, w, 30)
	Palette.draw_round_rect(self, Rect2(r.position + Vector2(2, 3), r.size), 8, Color(0.23, 0.16, 0.12, 0.3))
	Palette.draw_round_rect(self, r, 8, Palette.INK)
	Palette.draw_round_rect(self, r.grow(-2), 7, Palette.PAPER_LIGHT)
	draw_string(f, r.position + Vector2(11, 22), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Palette.INK)

func _has_point(p: Vector2) -> bool:
	return p.distance_to(Vector2(80, 40)) < 46 or Rect2(0, 78, 160, 38).has_point(p)
