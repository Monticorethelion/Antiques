extends PModal
## End-of-venue summary card (P5, shared by the storage auction and the estate sale): what you got
## (thumbnails with gut-feel values), total paid, estimated value, the net, time spent and a few notes.
##   var r = await HaulSummary.present({title, subtitle, items:[inst], values:{uid:int}, paid:int,
##                                      notes:[String], minutes:int, button:"Back to town"})

var info: Dictionary = {}

static func present(data: Dictionary) -> String:
	var m = load("res://scenes/venues/auction/haul_summary.gd").new()
	m.info = data
	m.dismissable = false
	PModal.root_add(m)
	PSfx.play("page", 1.0, -4.0)
	var r = await m.closed
	return str(r) if r != null else ""

func _build() -> void:
	panel_size = Vector2(980, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 28
	panel.tape = true
	body.add_theme_constant_override("separation", 10)
	var cap := Palette.label(str(info.get("subtitle", "")).to_upper(), Palette.font_ui_black, 16, Palette.ink(Palette.ROSE))
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(cap)
	body.add_child(heading(str(info.get("title", "The haul")), 36))
	body.add_child(ornament())
	var items: Array = info.get("items", [])
	var values: Dictionary = info.get("values", {})
	var est := 0
	for it in items:
		est += int(values.get(str(it.uid), ItemDB.market_value(it)))
	if items.is_empty():
		var p := para("[center][i]You came home empty-handed. It happens to the best of us — and to Rosalind, she wrote, \"about twice a week.\"[/i][/center]", 21, 880)
		body.add_child(p)
	else:
		var grid := GridContainer.new()
		grid.columns = 7
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 8)
		var holder := CenterContainer.new()
		holder.add_child(grid)
		body.add_child(holder)
		var sorted := items.duplicate()
		sorted.sort_custom(func(a, b): return int(values.get(str(a.uid), 0)) > int(values.get(str(b.uid), 0)))
		var shown := 0
		for it in sorted:
			if shown >= 14:
				break
			grid.add_child(_cell(it, int(values.get(str(it.uid), ItemDB.market_value(it)))))
			shown += 1
		if items.size() > shown:
			var more := Palette.label("+%d more" % (items.size() - shown), Palette.font_hand, 22, Palette.INK_SOFT)
			more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			body.add_child(more)
	# stats
	var paid := int(info.get("paid", 0))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	row.add_child(_stat("PAID", Palette.money_str(paid), Palette.INK))
	row.add_child(_stat("EST. VALUE", "~" + Palette.money_str(est), Palette.MONEY.darkened(0.12)))
	var net := est - paid
	row.add_child(_stat("NET (GUT)", ("+" if net >= 0 else "−") + Palette.money_str(absi(net)), Palette.MONEY.darkened(0.15) if net >= 0 else Palette.DANGER))
	var mins := int(info.get("minutes", 0))
	row.add_child(_stat("TIME", ItemDB.duration_label(mins) if mins > 0 else "—", Palette.TEAL))
	var notes: Array = info.get("notes", [])
	if not notes.is_empty():
		var txt := "[center]"
		for i in notes.size():
			txt += ("" if i == 0 else "\n") + str(notes[i])
		txt += "[/center]"
		var np := para(txt, 18, 900)
		np.add_theme_color_override("default_color", Palette.INK_SOFT)
		np.add_theme_font_override("normal_font", Palette.font_body_italic)
		body.add_child(np)
	var foot := Palette.label("Values are gut feel until the workshop appraises them.", Palette.font_ui_semibold, 16, Palette.INK_SOFT)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(foot)
	var b := BrassButton.make(str(info.get("button", "Back to town")), "teal", 300, 72)
	b.icon_name = "home"
	b.pressed.connect(func(): close("done"))
	var bc := CenterContainer.new()
	bc.add_child(b)
	body.add_child(bc)

func _cell(it: Dictionary, v: int) -> Control:
	var c := Control.new()
	var f := Palette.font_ui_bold
	var nm := ItemDB.display_name(it)
	# a long name goes on two lines
	var long := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > 116
	c.custom_minimum_size = Vector2(122, 148 if long else 132)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var def := ItemDB.get_def(str(it.id))
	var rare := int(def.get("rarity", 1)) >= 4
	c.draw.connect(func():
		var r := Rect2(4, 2, 114, 100)
		Palette.draw_round_rect(c, Rect2(r.position + Vector2(0, 3), r.size), 8, Color(0, 0, 0, 0.12))
		Palette.draw_round_rect(c, r, 8, Palette.PAPER_LIGHT, Palette.BRASS if rare else Color(Palette.INK, 0.25), 2 if rare else 1)
		if long:
			var fs := 14
			while fs > 11 and f.get_multiline_string_size(nm, HORIZONTAL_ALIGNMENT_CENTER, 122, fs).y > f.get_height(fs) * 2.0 + 1.0:
				fs -= 1
			c.draw_multiline_string(f, Vector2(0, 118), nm, HORIZONTAL_ALIGNMENT_CENTER, 122, fs, 2, Palette.INK)
		else:
			c.draw_string(f, Vector2(0, 118), nm, HORIZONTAL_ALIGNMENT_CENTER, 122, ScreenFit.text_size(f, nm, 122, 16, 14), Palette.INK)
		var vs := "~" + Palette.money_str(v)
		var vw := Palette.font_hand.get_string_size(vs, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		c.draw_string(Palette.font_hand, Vector2(112 - vw, 98), vs, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.ink(Palette.MONEY)))
	var art := ItemDB.make_art(it, 96)
	art.custom_minimum_size = Vector2.ZERO
	art.position = Vector2(17, 2)
	art.size = Vector2(88, 88)
	c.add_child(art)
	art.set_deferred("size", Vector2(88, 88))
	return c

func _stat(cap: String, val: String, col: Color) -> Control:
	var p := PaperPanel.new()
	p.look = "plain"
	p.padding = 12
	p.paper_color = Palette.PAPER_LIGHT
	p.shadow = 0.5
	p.custom_minimum_size = Vector2(200, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	var c := Palette.label(cap, Palette.font_ui_black, 16, Palette.INK_SOFT)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(c)
	var l := Palette.label(val, Palette.font_title_bold, 30, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return p
