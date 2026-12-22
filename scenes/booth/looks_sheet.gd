extends PModal
## "How it looks" in full: the hearts, what people notice about the color, theme, arrangement and dressing, and one
## idea; and what the town knows the booth for (known_for.gd). closed(result) -> a piece's uid (show it), "dress" (open the Dress panel) or "".

const BE := preload("res://scenes/booth/beauty.gd")
const KF := preload("res://scenes/booth/known_for.gd")

func _init() -> void:
	super()
	panel_size = Vector2(860, 0)
	dismiss_result = ""

func _build() -> void:
	var l := BE.look()
	var h := int(l.hearts)
	var head := Control.new()
	head.custom_minimum_size = Vector2(790, 54)
	head.draw.connect(func():
		head.draw_string(Palette.font_title_bold, Vector2(0, 38), "How it looks", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Palette.INK)
		BE.draw_hearts(head, 268.0, 27.0, 32.0, h)
		head.draw_string(Palette.font_title_italic, Vector2(0, 38), BE.word(h), HORIZONTAL_ALIGNMENT_RIGHT, 790, 30, Palette.ROSE.darkened(0.3)))
	body.add_child(head)
	var perk := "A booth that goes together makes people stop. Pretty and up, [b]more of them do[/b], and they'll pay a little more."
	if h >= 3:
		perk = "[b]%d%% more people stop[/b] at a booth like this, and they'll pay about [b]%d%% more[/b]. Your tags can ask for it." % [roundi(float(BE.DRAW[h]) * 100.0), roundi(float(BE.FOND[h]) * 100.0)]
	body.add_child(para(perk, 19, 790))
	for k in BE.PARTS:
		var row := Control.new()
		row.custom_minimum_size = Vector2(790, 40)
		var v := float(l.parts[k])
		row.draw.connect(func():
			row.draw_string(Palette.font_ui_bold, Vector2(0, 26), str(BE.NAMES[k]), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.INK)
			var br := Rect2(134, 13, 190, 14)
			Palette.draw_round_rect(row, br, 7, Color(Palette.INK, 0.12), Color(Palette.INK, 0.4), 1.2)
			if v > 0.04:
				Palette.draw_round_rect(row, Rect2(br.position, Vector2(br.size.x * v, br.size.y)), 7, Palette.ROSE)
			row.draw_string(Palette.font_hand, Vector2(344, 28), str(l.notes[k]), HORIZONTAL_ALIGNMENT_LEFT, 446, 23, Palette.INK))
		body.add_child(row)
	var kf: String = KF.line()
	if kf != "":
		var row := Control.new()
		row.custom_minimum_size = Vector2(790, 40)
		var lv := float(KF.top()[0][1])
		row.draw.connect(func():
			row.draw_string(Palette.font_ui_bold, Vector2(0, 26), "In town", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.INK)
			var br := Rect2(134, 13, 190, 14)
			Palette.draw_round_rect(row, br, 7, Color(Palette.INK, 0.12), Color(Palette.INK, 0.4), 1.2)
			Palette.draw_round_rect(row, Rect2(br.position, Vector2(maxf(14.0, br.size.x * lv), br.size.y)), 7, Palette.TEAL)
			row.draw_string(Palette.font_hand, Vector2(344, 28), kf, HORIZONTAL_ALIGNMENT_LEFT, 446, 23, Palette.TEAL.darkened(0.25)))
		body.add_child(row)
	var idea := str(l.idea)
	if idea == "":
		idea = "I wouldn't move a thing."
	var note := PaperPanel.new()
	note.look = "note"
	note.paper_color = Color("#fbf3dc")
	note.padding = 16
	note.tape = true
	var t := Palette.label(idea, Palette.font_hand, 26, Color("#2b4a7a"))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 750
	note.add_child(t)
	body.add_child(note)
	var c := HBoxContainer.new()
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", 16)
	if str(l.idea_uid) != "":
		var sb := BrassButton.make("Show me", "paper", 200, 66)
		sb.icon_name = "search"
		sb.pressed.connect(func(): close(str(l.idea_uid)))
		c.add_child(sb)
	else:
		var db := BrassButton.make("Dress it up", "plum", 220, 66)
		db.icon_name = "home"
		db.pressed.connect(func(): close("dress"))
		c.add_child(db)
	var ok := BrassButton.make("Done", "teal", 180, 66)
	ok.icon_name = "check"
	ok.pressed.connect(func(): close(""))
	c.add_child(ok)
	body.add_child(c)
