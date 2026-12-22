extends PModal
## What it says on the sign over your booth. closed(String): the new name, "" for Rosalind's, or null to leave it.

const STY := preload("res://scenes/booth/booth_style.gd")
var edit: LineEdit

func _init() -> void:
	super()
	panel_size = Vector2(640, 0)

func _build() -> void:
	var h := Palette.label("What should the sign say?", Palette.font_title_bold, 30, Palette.INK)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(h)
	edit = LineEdit.new()
	edit.max_length = STY.SIGN_MAX
	edit.text = STY.sign_name()
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.custom_minimum_size = Vector2(570, 70)
	edit.add_theme_font_size_override("font_size", 32)
	edit.select_all_on_focus = true
	edit.text_submitted.connect(func(_t): _done())
	body.add_child(edit)
	var c := HBoxContainer.new()
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", 16)
	var b := BrassButton.make("Rosalind's", "paper", 200, 66)
	b.pressed.connect(func(): close(""))
	c.add_child(b)
	var ok := BrassButton.make("Paint it", "teal", 200, 66)
	ok.icon_name = "check"
	ok.pressed.connect(_done)
	c.add_child(ok)
	body.add_child(c)

func _done() -> void:
	var t := edit.text.strip_edges()
	close("" if t == STY.SIGN_NAME else t)
