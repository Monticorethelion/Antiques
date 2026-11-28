class_name IconButton
extends FaceButton
## Round brass medallion with a PIcons glyph and an always-visible caption underneath
## (touch-first: no hover-only info). Tap target is the whole control (>= 72x72).
##   var b := IconButton.make("history", "Log"); b.pressed.connect(...)
## `text` holds the caption (so tests can find it via press_button("Log")).

@export var icon_name: String = "info":
	set(v):
		icon_name = v
		if _face:
			_face.queue_redraw()
@export var face_color: Color = Palette.WOOD
@export var glyph_color: Color = Palette.PAPER
@export var caption_color: Color = Palette.INK
@export var diameter: float = 60.0
@export var show_caption := true

static func make(icon: String, caption: String = "", dia: float = 60.0) -> IconButton:
	var b := IconButton.new()
	b.icon_name = icon
	b.text = caption
	b.diameter = dia
	b.show_caption = caption != ""
	b.custom_minimum_size = Vector2(maxf(72, dia + 16), dia + (30 if caption != "" else 12))
	return b

func _init() -> void:
	super._init()
	hide_text = true
	custom_minimum_size = Vector2(76, 90)

func _draw_face(f: Control, r: Rect2, state: String) -> void:
	var down := state == "pressed" or state == "toggled"
	var cap_h := 24.0 if show_caption and text != "" else 0.0
	var c := Vector2(r.size.x * 0.5, (r.size.y - cap_h) * 0.5 + (2.0 if down else 0.0))
	var rad := diameter * 0.5
	var fc := face_color
	if state == "disabled":
		fc = Color("#9c8f82")
	if state == "toggled":
		fc = Palette.TEAL
	f.draw_circle(c + Vector2(0, 4 if not down else 2), rad + 2, Color(Palette.INK, 0.28))
	f.draw_circle(c, rad + 2, Palette.INK)
	f.draw_circle(c, rad, Palette.BRASS_DARK)
	f.draw_circle(c - Vector2(0, 1.5), rad - 1.5, Palette.BRASS)
	f.draw_arc(c, rad - 2.5, PI * 1.1, PI * 1.9, 24, Color(Palette.BRASS_LIGHT, 0.9), 2.5, true)
	f.draw_circle(c, rad - 6.5, Color(Palette.INK, 0.5))
	f.draw_circle(c, rad - 7.5, fc.darkened(0.12) if down else fc)
	f.draw_arc(c, rad - 10, PI * 1.15, PI * 1.85, 24, Color(1, 1, 1, 0.16), 4.0, true)
	var gc := glyph_color if state != "disabled" else Color(glyph_color, 0.7)
	PIcons.draw(f, icon_name, c, rad * 0.95, gc)
	if state == "toggled":
		f.draw_circle(c + Vector2(rad * 0.66, -rad * 0.66), 6, Palette.GLOW)
		f.draw_arc(c + Vector2(rad * 0.66, -rad * 0.66), 6, 0, TAU, 16, Palette.INK, 1.5, true)
	if cap_h > 0.0:
		var font: Font = Palette.font_ui_black
		var fs := 15
		var tw := font.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		var y := r.size.y - 5.0
		f.draw_string(font, Vector2((r.size.x - tw) * 0.5, y), text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, caption_color)
