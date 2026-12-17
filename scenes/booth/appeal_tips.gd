extends PModal
## Booth appeal breakdown: each factor with a meter and a word, Dot's handwritten tips, and what
## appeal does (more visitors, browsers more likely to pick something up, Decorators pay more).

const BL := preload("res://scenes/booth/booth_logic.gd")
const AppealCard := preload("res://scenes/booth/appeal_card.gd")
const Dress := preload("res://scenes/booth/booth_dressing.gd")

const INFO := {
	"stocked": ["Stocked", "How many display spots are filled."],
	"clean": ["Clean", "Grimy pieces put people off. Clean them in the workshop."],
	"condition": ["Condition", "Chips and cracks drag the whole display down."],
	"variety": ["Variety", "Different kinds of things catch different eyes."],
	"sets": ["Sets grouped", "Matching set pieces side by side on one shelf."],
	"fairness": ["Fair prices", "Tags close to what things are really worth."],
}

## rw3: offer the "rest the stale pieces" button (off while a shift is running)
var allow_rotate := true

func _init() -> void:
	super()
	panel_size = Vector2(1000, 0)

## "On show": the set dressing the booth has earned (and how to earn the rest).
func _dress_list(a: Dictionary) -> Control:
	var d := Dress.compute(a)
	var rows := [
		["Lace edging", bool(d.lace), "Clean 75%+"],
		["String lights", bool(d.lights), "Inviting & well stocked"],
		["Set cards", not (d.sets as Array).is_empty(), "Group set pieces"],
	]
	var c := Control.new()
	c.custom_minimum_size = Vector2(190, 176)
	c.draw.connect(func():
		Palette.draw_round_rect(c, Rect2(Vector2.ZERO, c.size), 8, Color("#fbf3dc"), Color(Palette.INK, 0.35), 1)
		c.draw_string(Palette.font_ui_black, Vector2(12, 24), "ON SHOW", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.INK_SOFT)
		var y := 52.0
		for r in rows:
			var on: bool = r[1]
			var cc := Vector2(22, y - 6)
			c.draw_circle(cc, 9, Palette.MONEY if on else Color(Palette.INK, 0.12))
			if on:
				PIcons.draw(c, "check", cc, 12, Palette.PAPER_LIGHT)
			c.draw_string(Palette.font_ui_bold, Vector2(38, y), str(r[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.INK if on else Palette.INK_SOFT)
			c.draw_string(Palette.font_hand, Vector2(38, y + 19), "showing" if on else str(r[2]), HORIZONTAL_ALIGNMENT_LEFT, 148, 17, Palette.MONEY.darkened(0.2) if on else Palette.INK_SOFT)
			y += 44.0)
	return c

func _build() -> void:
	var a := BL.appeal()
	var parts: Dictionary = a.parts
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 28)
	body.add_child(top)
	var gauge := AppealCard.new()
	gauge.compact = true
	gauge.custom_minimum_size = Vector2(190, 196)
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.add_child(gauge)
	left.add_child(_dress_list(a))
	top.add_child(left)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(col)
	var h := Palette.label("Booth appeal", Palette.font_title_bold, 34, Palette.INK)
	col.add_child(h)
	col.add_child(para("A good-looking booth brings [b]more visitors[/b] each shift, makes browsers more likely to [b]pick something up[/b], and loosens a [b]Decorator's[/b] purse strings.", 19, 700))
	for k in ["stocked", "clean", "condition", "variety", "sets", "fairness"]:
		var v := float(parts.get(k, 0.0))
		var row := Control.new()
		row.custom_minimum_size = Vector2(700, 30)
		var info: Array = INFO[k]
		row.draw.connect(func():
			row.draw_string(Palette.font_ui_bold, Vector2(0, 20), str(info[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK)
			var br := Rect2(130, 9, 180, 12)
			Palette.draw_round_rect(row, br, 6, Color(Palette.INK, 0.12), Color(Palette.INK, 0.4), 1.2)
			if v > 0.01:
				Palette.draw_round_rect(row, Rect2(br.position, Vector2(br.size.x * v, br.size.y)), 6, AppealCard._score_col(int(v * 100)))
			row.draw_multiline_string(Palette.font_ui_semibold, Vector2(324, 20), str(info[1]), HORIZONTAL_ALIGNMENT_LEFT, 390, 13, 2, Palette.INK_SOFT))
		col.add_child(row)
	# rw3: new arrivals and stale stock
	var fr: Dictionary = a.get("fresh", {})
	var frow := Control.new()
	frow.custom_minimum_size = Vector2(700, 48)
	var chips: Array = AppealCard.fresh_chips(fr)
	frow.draw.connect(func():
		frow.draw_string(Palette.font_ui_bold, Vector2(0, 22), "New & stale", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK)
		var x := 130.0
		if chips.is_empty():
			frow.draw_string(Palette.font_ui_semibold, Vector2(x, 22), "Nothing new, nothing stale", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.INK_SOFT)
		var yy := 6.0
		for ch in chips:
			var cr := Rect2(x, yy, 180, 20)
			Palette.draw_round_rect(frow, cr, 10, ch[2], Color(Palette.INK, 0.35), 1.2)
			frow.draw_string(Palette.font_ui_black, Vector2(cr.position.x + 10, cr.position.y + 15), str(ch[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.PAPER_LIGHT)
			frow.draw_string(Palette.font_ui_black, Vector2(cr.position.x, cr.position.y + 15), str(ch[1]), HORIZONTAL_ALIGNMENT_RIGHT, cr.size.x - 10, 14, Palette.PAPER_LIGHT)
			yy += 23.0
		frow.draw_multiline_string(Palette.font_ui_semibold, Vector2(324, 18), "Out 2 days or less: new, a lift.\nA week or more: stale, a drag.", HORIZONTAL_ALIGNMENT_LEFT, 390, 13, 2, Palette.INK_SOFT))
	col.add_child(frow)
	body.add_child(ornament())
	var tips: Array = a.tips
	var note := PaperPanel.new()
	note.look = "note"
	note.paper_color = Color("#fbf3dc")
	note.padding = 18
	note.tape = true
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 2)
	note.add_child(nv)
	nv.add_child(Palette.label("Dot's two cents", Palette.font_hand, 26, Palette.ROSE.darkened(0.2)))
	if tips.is_empty():
		tips = ["Honestly? I wouldn't change a thing. Rosalind would be jealous."]
	for t in tips:
		var l := Palette.label("•  " + str(t), Palette.font_hand, 24, Color("#2b4a7a"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 880
		nv.add_child(l)
	body.add_child(note)
	var ok := BrassButton.make("Got it", "teal", 200, 66)
	ok.icon_name = "check"
	ok.pressed.connect(func(): close(null))
	var c := HBoxContainer.new()
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", 16)
	if int(fr.get("stale", 0)) > 0 and allow_rotate:
		# rw3: take the stale pieces down to rest (booth.gd rotate_stale)
		var rb := BrassButton.make("Rest %d stale in the stockroom" % int(fr.stale) if int(fr.stale) > 1 else "Rest it in the stockroom", "paper", 360, 66)
		rb.icon_name = "stow"
		rb.font_size = 19
		rb.pressed.connect(func(): close("rotate"))
		c.add_child(rb)
	c.add_child(ok)
	body.add_child(c)
