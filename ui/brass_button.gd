class_name BrassButton
extends FaceButton
## Brass-rimmed button with a coloured enamel face and a squash on press.
##   var b := BrassButton.make("Buy", "teal", 220); b.pressed.connect(...)
## variant: "wood" (default) | "teal" | "rose" | "sage" | "plum" | "money" | "danger" | "paper"

const FACES := {
	"wood": Color("#8a5a3b"), "teal": Color("#2f6f73"), "rose": Color("#c46a5a"), "sage": Color("#6f8a6a"),
	"plum": Color("#6b4a6e"), "money": Color("#4f8a4b"), "danger": Color("#b84a3a"), "paper": Color("#f4ead7"),
	"night": Color("#24303f"),
}

@export var variant: String = "wood":
	set(v):
		variant = v
		_apply_variant()
@export var icon_name: String = ""     # optional PIcons glyph drawn left of the text
@export var font_size: int = 22:
	set(v):
		font_size = v
		add_theme_font_size_override("font_size", v)

static func make(txt: String, var_name: String = "wood", min_w: float = 220.0, h: float = 68.0) -> BrassButton:
	var b := BrassButton.new()
	b.text = txt
	b.variant = var_name
	b.custom_minimum_size = Vector2(min_w, h)
	return b

func _init() -> void:
	super._init()
	custom_minimum_size = Vector2(200, 68)
	add_theme_font_override("font", Palette.font_ui_black)
	add_theme_font_size_override("font_size", font_size)
	add_theme_constant_override("outline_size", 0)
	add_theme_constant_override("shadow_offset_x", 0)
	add_theme_constant_override("shadow_offset_y", 2)
	_apply_variant()

func _ready() -> void:
	if icon_name != "":
		# leave room for the glyph
		var pad := StyleBoxEmpty.new()
		pad.content_margin_left = 48
		pad.content_margin_right = 18
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(s, pad)

func _apply_variant() -> void:
	var txt := Palette.PAPER
	var sh := Color(Palette.INK, 0.55)
	if variant == "paper":
		txt = Palette.INK
		sh = Color(1, 1, 1, 0.5)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(k, txt)
	add_theme_color_override("font_disabled_color", Color(txt, 0.75))
	add_theme_color_override("font_shadow_color", sh)
	if _face:
		_face.queue_redraw()

func _draw_face(f: Control, r: Rect2, state: String) -> void:
	var face: Color = FACES.get(variant, FACES.wood)
	var rim := Palette.BRASS
	var rim_hi := Palette.BRASS_LIGHT
	var rim_lo := Palette.BRASS_DARK
	var down := state == "pressed" or state == "toggled"
	if state == "disabled":
		face = Color("#9c8f82")
		rim = Color("#b3a68e")
		rim_hi = Color("#cfc3aa")
		rim_lo = Color("#857a66")
	var rad := minf(16.0, r.size.y * 0.3)
	var lift := 0.0 if down else 3.0
	var body := Rect2(r.position + Vector2(0, 3.0 - lift), r.size - Vector2(0, 4))
	# drop shadow
	Palette.draw_round_rect(f, Rect2(body.position + Vector2(0, lift + 2), body.size), rad + 2, Color(Palette.INK, 0.28))
	# ink outline + brass rim (light top, dark bottom)
	Palette.draw_round_rect(f, body, rad + 2, Palette.INK)
	Palette.draw_round_rect(f, body.grow(-2), rad, rim_lo)
	Palette.draw_round_rect(f, Rect2(body.position + Vector2(2, 2), body.size - Vector2(4, 6)), rad, rim)
	Palette.draw_round_rect(f, Rect2(body.position + Vector2(4, 3), Vector2(body.size.x - 8, 5)), 3, Color(rim_hi, 0.8))
	# enamel face
	var fr := body.grow(-7)
	fr.size.y -= 1
	var fc := face.darkened(0.12) if down else face
	Palette.draw_round_rect(f, fr, maxf(rad - 6, 4), Color(Palette.INK, 0.55))
	Palette.draw_round_rect(f, fr.grow(-1.5), maxf(rad - 7, 3), fc)
	# glossy top band + soft bottom shade
	var gloss := Rect2(fr.position + Vector2(5, 3), Vector2(fr.size.x - 10, fr.size.y * 0.36))
	Palette.draw_round_rect(f, gloss, maxf(rad - 9, 3), Color(1, 1, 1, 0.12 if variant != "paper" else 0.4))
	f.draw_line(fr.position + Vector2(8, fr.size.y - 3), fr.end - Vector2(8, 3), Color(0, 0, 0, 0.14), 2.0, true)
	# rivets
	for p in [body.position + Vector2(9, body.size.y * 0.5), Vector2(body.end.x - 9, body.position.y + body.size.y * 0.5)]:
		f.draw_circle(p, 2.6, rim_lo)
		f.draw_circle(p - Vector2(0.6, 0.6), 1.6, rim_hi)
	if icon_name != "":
		var ic := Palette.INK if variant == "paper" else Palette.PAPER
		if state == "disabled":
			ic = Color(ic, 0.7)
		PIcons.draw(f, icon_name, Vector2(fr.position.x + 26, fr.get_center().y), 24, ic)
