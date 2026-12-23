class_name VNTab
extends FaceButton
## Icon-only quick-menu button pinned along the dialogue box's top-right edge
## (Auto / Skip / Log / Hide / Options). `text` is kept as the accessible name (not drawn).
## The visible paper disc is 42 px, its place in the row 84x64 (a finger's 48 dp across; FaceButton lets it
## reach as far up and down). Toggle buttons glow teal when on.

var icon_name := "auto"
var seed := 0

func _init() -> void:
	super._init()
	hide_text = true
	custom_minimum_size = Vector2(FaceButton.TOUCH, 64)

func _draw_face(f: Control, r: Rect2, state: String) -> void:
	# Quiet by default: a small paper disc with a faint brass hairline and a soft ink glyph, so the
	# row never competes with the speaker ribbon. Pressed = brass, toggled on = teal.
	var on := state == "toggled"
	var down := state == "pressed"
	var c := r.size * 0.5 + Vector2(0, 4)
	var rad := 20.0
	var face_col := Palette.PAPER_LIGHT
	var ring := Color(Palette.BRASS_DARK, 0.55)
	var glyph := Color(Palette.INK_SOFT, 0.78)
	if on:
		face_col = Palette.TEAL
		ring = Palette.TEAL.darkened(0.35)
		glyph = Palette.PAPER_LIGHT
	if down:
		face_col = Palette.BRASS
		ring = Palette.BRASS_DARK
		glyph = Palette.INK
	f.draw_circle(c + Vector2(0, 2), rad + 1, Color(Palette.INK, 0.16))
	f.draw_circle(c, rad + 1.5, ring)
	f.draw_circle(c, rad, face_col)
	PIcons.draw(f, icon_name, c, 20, glyph)
	if on:
		f.draw_arc(c, rad + 4, 0, TAU, 32, Color(Palette.GLOW, 0.7), 2.0, true)
