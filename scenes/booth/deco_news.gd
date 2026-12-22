extends PModal
## "Something for the booth": decorations that came to you since you were last here (deco.gd), and what the town has
## started to say about the booth (known_for.gd). closed("dress") opens the Dress panel.

const DC := preload("res://scenes/booth/deco.gd")
const Swatch := preload("res://scenes/booth/deco_swatch.gd")

var keys: Array = []
var said: Array = []

func _init() -> void:
	super()
	panel_size = Vector2(720, 0)
	dismiss_result = ""

func _build() -> void:
	var t := "Something for the booth" if not keys.is_empty() else "Word's getting round"
	var h := Palette.label(t, Palette.font_title_bold, 32, Palette.INK)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(h)
	for s in said:
		body.add_child(_line(str(s), Palette.font_hand, 26, Color("#2b4a7a"), 650, true))
	for key in keys.slice(0, 3):
		var e := DC.by_key(str(key))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		row.add_child(Swatch.make(str(e.kind), str(e.id), Vector2(150, 92)))
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		col.add_child(Palette.label(str(e.name), Palette.font_title_bold, 25, Palette.INK))
		col.add_child(Palette.label(str(DC.KIND_WORDS[str(e.kind)]).capitalize() if str(e.kind) != "prop" else "For the booth", Palette.font_ui_semibold, 16, Palette.INK_SOFT))
		col.add_child(_line(DC.from(e), Palette.font_hand, 22, Color("#2b4a7a"), 480, false))
		row.add_child(col)
		body.add_child(row)
	if keys.size() > 3:
		body.add_child(_line("And %d more, in Dress it up." % (keys.size() - 3), Palette.font_ui_semibold, 18, Palette.INK_SOFT, 650, true))
	var c := HBoxContainer.new()
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", 16)
	if not keys.is_empty():
		var db := BrassButton.make("Dress it up", "plum", 220, 66)
		db.icon_name = "home"
		db.pressed.connect(func(): close("dress"))
		c.add_child(db)
	var ok := BrassButton.make("Lovely", "teal", 180, 66)
	ok.icon_name = "check"
	ok.pressed.connect(func(): close(""))
	c.add_child(ok)
	body.add_child(c)

func _line(t: String, f: Font, sz: int, col: Color, w: float, mid: bool) -> Label:
	var l := Palette.label(t, f, sz, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = w
	if mid:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
