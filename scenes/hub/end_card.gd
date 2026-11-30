extends PModal
## End-of-run card (P8): "Closed for good" after a second missed rent, or the season-end report.
## Closes with "title" | "load" | "load_rent" | "load_auto" | "continue".

var kind := "season"      # "season" | "game_over"
var verdict := ""

static func present(k: String, v: String = "") -> String:
	var m = load("res://scenes/hub/end_card.gd").new()
	m.kind = k
	m.verdict = v
	m.dismissable = false
	PModal.root_add(m)
	var r = await m.closed
	return str(r)

func _build() -> void:
	# its own closing scene, not a pop-up over the live hub: the mall at night (or at the season's last dusk)
	var bg := TextureRect.new()
	var bg_id := "night_street" if kind == "game_over" else "mall_exterior"
	if ResourceLoader.exists("res://art/backgrounds/%s.svg" % bg_id):
		bg.texture = load("res://art/backgrounds/%s.svg" % bg_id)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.55, 0.55, 0.75) if kind == "game_over" else Color(1.0, 0.78, 0.62)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	var base := ColorRect.new()
	base.color = Palette.NIGHT
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(base)
	move_child(base, 0)
	add_child(bg)
	move_child(bg, 1)
	panel_size = Vector2(760, 0)
	panel.custom_minimum_size = panel_size
	var over := kind == "game_over"
	body.add_child(heading("Closed for Good" if over else "The Season's End", 40))
	var sub := Palette.label(("The Magpie's Nest, after %d days" % GameState.day) if over else "Twelve weeks at The Magpie's Nest", Palette.font_title_italic, 22, Palette.INK_SOFT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(sub)
	body.add_child(ornament())
	if verdict != "":
		var v := para("[center]" + verdict + "[/center]", 22, 680)
		body.add_child(v)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)
	var st := GameState.stats
	var ls := GameState.larkspur_count()
	var cells := [
		["Cash on hand", Palette.money_str(GameState.money), Palette.MONEY],
		["Total sales", Palette.money_str(int(st.get("sold_total", 0))), Palette.MONEY],
		["Pieces sold", str(int(st.get("sold_count", 0))), Palette.TEAL],
		["Best sale", Palette.money_str(int(st.get("best_sale", 0))), Palette.PLUM],
		["Reputation", "%d · %s" % [GameState.reputation, GameState.reputation_title()], Palette.BRASS_DARK],
		["Larkspur Set", "%d of 5" % ls, Palette.ROSE if ls < 5 else Palette.MONEY],
	]
	for c in cells:
		grid.add_child(_cell(c[0], c[1], c[2]))
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 20)
	body.add_child(btns)
	var t := BrassButton.make("Title screen", "paper", 220)
	t.pressed.connect(func(): close("title"))
	btns.add_child(t)
	if over:
		# retry points from THIS run: the last morning, and the morning of the rent day you missed
		# (the last morning alone can be a dead end if the arrears can't be earned in one day)
		var rid := str(GameState.stats.get("run_id", ""))
		var morning := GameState.save_info(GameState.MORNING_SLOT)
		var rentday := GameState.save_info(GameState.RENT_DAY_SLOT)
		var has_m := not morning.is_empty() and str(morning.get("run_id", "")) == rid
		var has_r := not rentday.is_empty() and str(rentday.get("run_id", "")) == rid and int(rentday.get("day", 0)) < int(morning.get("day", 9999))
		# no morning autosave (e.g. a run that never slept through a night): fall back to the last save
		# of this run, the one Continue would load
		var auto := GameState.save_info(0)
		var has_a := not has_m and not auto.is_empty() and str(auto.get("run_id", "")) == rid
		if has_m or has_r or has_a:
			var hint := ""
			if has_m:
				hint = "Last morning (day %d): %s in hand, %s owed." % [int(morning.day), Palette.money_str(int(morning.money)), Palette.money_str(int(morning.get("rent_owed", 0)))]
			elif has_a:
				hint = "Last save (day %d): %s in hand, %s owed." % [int(auto.day), Palette.money_str(int(auto.money)), Palette.money_str(int(auto.get("rent_owed", 0)))]
			if has_r:
				hint += "  Rent day (day %d): %s in hand, before that rent fell due." % [int(rentday.day), Palette.money_str(int(rentday.money))]
			hint += "\n[i]Continue on the title screen also picks up from your last save.[/i]"
			var hl := para("[center]" + hint.strip_edges() + "[/center]", 18, 680)
			body.add_child(hl)
			body.move_child(hl, btns.get_index())
		else:
			var nl := para("[center][i]No save from this run to go back to. A new season starts from the title screen.[/i][/center]", 18, 680)
			body.add_child(nl)
			body.move_child(nl, btns.get_index())
		if has_r:
			btns.add_theme_constant_override("separation", 14)
			t.custom_minimum_size.x = 190
			var r := BrassButton.make("Back to rent day", "paper", 222)
			r.pressed.connect(func(): close("load_rent"))
			btns.add_child(r)
		if has_m:
			var l := BrassButton.make("Load last morning", "teal", 244)
			l.pressed.connect(func(): close("load"))
			btns.add_child(l)
		elif has_a:
			var la := BrassButton.make("Load last save", "teal", 236)
			la.pressed.connect(func(): close("load_auto"))
			btns.add_child(la)
	else:
		var k := BrassButton.make("Keep trading", "teal", 260)
		k.pressed.connect(func(): close("continue"))
		btns.add_child(k)

func _cell(cap: String, val: String, col: Color) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(222, 76)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		Palette.draw_round_rect(c, Rect2(Vector2.ZERO, c.size), 10, Color(col, 0.08), Color(col, 0.4), 2)
		c.draw_string(Palette.font_ui_bold, Vector2(14, 24), cap.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.INK_SOFT)
		c.draw_string(Palette.font_ui_black, Vector2(14, 58), val, HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 20, 22, col.darkened(0.1)))
	return c
