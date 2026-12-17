extends Button
## "Leave Dot in charge" (rw2): a paper card under the booth appeal card with Dot's face and a big
## ON/OFF switch. Tapping it flips GameState.dot_minding.on (dot_minder.gd). One touch target, 184 x 100.

const DM := preload("res://scenes/booth/dot_minder.gd")

signal toggled_dot(on: bool)

var _face: Texture2D
var _press := 0.0

static func dot_face(expr := "smile") -> Texture2D:
	var p := "res://art/characters/dot/%s.svg" % expr
	if not ResourceLoader.exists(p):
		p = "res://art/characters/dot/neutral.svg"
	if not ResourceLoader.exists(p):
		return null
	var t: Texture2D = load(p)
	var k := float(t.get_width()) / 600.0
	var head: Array = Palette.cast_info("dot").get("head", [170, 156, 280, 280])
	var a := AtlasTexture.new()
	a.atlas = t
	a.region = Rect2(float(head[0]) * k, float(head[1]) * k, float(head[2]) * k, float(head[3]) * k)
	return a

func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(184, 100)
	size = custom_minimum_size
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, empty)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_face = dot_face("smile")
	pressed.connect(_on_pressed)
	button_down.connect(func(): _press = 1.0; queue_redraw())
	button_up.connect(func(): _press = 0.0; queue_redraw())

func _on_pressed() -> void:
	var on := not DM.is_on()
	DM.set_on(on)
	PSfx.play("click" if on else "blip", 1.1, -6.0)
	queue_redraw()
	toggled_dot.emit(on)

func _draw() -> void:
	var on := DM.is_on()
	var r := Rect2(Vector2.ZERO, size)
	if _press > 0.0:
		r = r.grow(-2)
	Palette.draw_paper(self, r, 57, Palette.PAPER if on else Palette.PAPER_DARK, {"amp": 1.6})
	# Dot's face in a brass ring
	var fc := r.position + Vector2(36, 38)
	draw_circle(fc, 29, Palette.BRASS_DARK)
	draw_circle(fc, 26.5, Color("#e9dcc4"))
	if _face:
		draw_texture_rect(_face, Rect2(fc - Vector2(25, 25), Vector2(50, 50)), false, Color.WHITE if on else Color(0.82, 0.8, 0.78))
	draw_arc(fc, 27, 0, TAU, 40, Palette.INK, 2.0, true)
	# two lines of text
	var tx := r.position.x + 72
	draw_string(Palette.font_ui_black, Vector2(tx, r.position.y + 30), "LEAVE DOT", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.INK)
	draw_string(Palette.font_ui_black, Vector2(tx, r.position.y + 48), "IN CHARGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.INK)
	draw_string(Palette.font_hand, Vector2(tx, r.position.y + 68), "%d%% cut, tag price" % int(round(DM.rate() * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 76, 16, Palette.INK_SOFT)
	# the switch: a wide pill along the bottom
	var sw := Rect2(r.position + Vector2(12, 74), Vector2(r.size.x - 24, 20))
	sw = Rect2(Vector2(r.position.x + 72, r.position.y + 74), Vector2(r.size.x - 84, 20))
	var col := Palette.MONEY if on else Color(Palette.INK, 0.28)
	Palette.draw_round_rect(self, sw, 10, col, Palette.INK, 2)
	var knob_x := sw.end.x - 10 if on else sw.position.x + 10
	draw_circle(Vector2(knob_x, sw.get_center().y), 12, Palette.PAPER_LIGHT)
	draw_arc(Vector2(knob_x, sw.get_center().y), 12, 0, TAU, 24, Palette.INK, 2.0, true)
	var lab := "ON" if on else "OFF"
	var lx := sw.position.x + 26 if on else sw.end.x - 26 - Palette.font_ui_black.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(Palette.font_ui_black, Vector2(lx, sw.position.y + 15), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.PAPER_LIGHT if on else Palette.INK)
