extends Button
## "Leave Dot in charge" (rw2): a paper card under the booth appeal card with Dot's face, a big ON/OFF
## switch and a live status line ("Sold 2 · +$87 today", "Off · shut while you're out"). Tapping it
## flips GameState.dot_minding.on (dot_minder.gd). One touch target, 196 x 112.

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
	custom_minimum_size = Vector2(196, 112)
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

## The status line under the switch: [text, colour].
static func status() -> Array:
	if not DM.is_on():
		return ["Off · shut while you're out", Palette.INK_SOFT]
	var away := DM.away_now()
	if away != "":
		return ["Out today · booth shut", Palette.DANGER]
	var t := DM.today()
	if int(t.sold) > 0:
		return ["Sold %d · +%s today" % [int(t.sold), Palette.money_str(int(t.net))], Palette.MONEY.darkened(0.2)]
	return ["On · tag price, %d%% cut" % int(round(DM.rate() * 100.0)), Palette.INK_SOFT]

func _draw() -> void:
	var on := DM.is_on()
	var r := Rect2(Vector2.ZERO, size)
	if _press > 0.0:
		r = r.grow(-2)
	Palette.draw_paper(self, r, 57, Palette.PAPER if on else Palette.PAPER_DARK, {"amp": 1.6})
	# Dot's face in a brass ring
	var fc := r.position + Vector2(36, 38)
	draw_circle(fc, 30, Palette.BRASS_DARK)
	draw_circle(fc, 27.5, Color("#e9dcc4"))
	if _face:
		draw_texture_rect(_face, Rect2(fc - Vector2(26, 26), Vector2(52, 52)), false, Color.WHITE if on else Color(0.82, 0.8, 0.78))
	draw_arc(fc, 28, 0, TAU, 40, Palette.INK, 2.0, true)
	# the title, two lines
	var tx := r.position.x + 74
	draw_string(Palette.font_ui_black, Vector2(tx, r.position.y + 25), "LEAVE DOT", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Palette.INK)
	draw_string(Palette.font_ui_black, Vector2(tx, r.position.y + 45), "IN CHARGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Palette.INK)
	# the switch: a wide pill
	var sw := Rect2(Vector2(tx, r.position.y + 54), Vector2(r.end.x - 12 - tx, 22))
	var col := Palette.MONEY if on else Color(Palette.INK, 0.28)
	Palette.draw_round_rect(self, sw, 11, col, Palette.INK, 2)
	var knob_x := sw.end.x - 11 if on else sw.position.x + 11
	draw_circle(Vector2(knob_x, sw.get_center().y), 13, Palette.PAPER_LIGHT)
	draw_arc(Vector2(knob_x, sw.get_center().y), 13, 0, TAU, 24, Palette.INK, 2.0, true)
	var lab := "ON" if on else "OFF"
	var lw := Palette.font_ui_black.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var lx := sw.position.x + 28 if on else sw.end.x - 28 - lw
	draw_string(Palette.font_ui_black, Vector2(lx, sw.position.y + 17), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.PAPER_LIGHT if on else Palette.INK)
	# live status along the bottom
	draw_line(Vector2(r.position.x + 10, r.position.y + 84), Vector2(r.end.x - 10, r.position.y + 84), Color(Palette.INK, 0.25), 1.2)
	var st := status()
	var fs := 19
	while fs > 15 and Palette.font_hand.get_string_size(str(st[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x - 16:
		fs -= 1
	draw_string(Palette.font_hand, Vector2(r.position.x + 8, r.position.y + 104), str(st[0]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 16, fs, st[1])
