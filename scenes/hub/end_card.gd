extends PModal
## End-of-run card (P8): "The Lease Ends" when a rent night's till can't cover the rent (rw22: that ends the run;
## Start over, back to rent day / the last morning, or the title), or the season-end report.
## Closes with "title" | "load" | "load_rent" | "load_auto" | "continue" | "start_over".
## rw11: the season's end offers Continue (a free-play year on this save) or Start over (a new season);
## "late" is the card after the set is made whole in continue mode (Keep trading / Start over). Both show
## the Mall Standing's tier and a line on what the mall has become (season_end.gd mall_line).

const MS := preload("res://autoload/mall_standing.gd")
const SE := preload("res://scenes/hub/season_end.gd")

var kind := "season"      # "season" | "late" | "game_over"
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
	var late := kind == "late"
	body.add_child(heading("The Lease Ends" if over else ("The Set is Whole" if late else "The Season's End"), 40))
	var sub := Palette.label(("The Magpie's Nest, after %d days" % (int(GameState.flags.get("game_over_day", GameState.day)) if over else GameState.day)) if (over or late) else "Twelve weeks at The Magpie's Nest", Palette.font_title_italic, 22, Palette.INK_SOFT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(sub)
	body.add_child(ornament())
	if over and verdict == "":
		var sh := int(GameState.flags.get("game_over_short", 0))
		verdict = "Rent night came and the till was %s short. Dot closed the book on booth fourteen and a half, gently." % Palette.money_str(sh) if sh > 0 else "Rent night came and the till couldn't cover it."
	if verdict != "":
		var v := para("[center]" + verdict + "[/center]", 21, 680)
		body.add_child(v)
	if not over:
		var ml := para("[center][i]" + SE.mall_line() + "[/i][/center]", 18, 680)
		body.add_child(ml)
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
		["Best sale", Palette.money_str(int(st.get("best_sale", 0))), Palette.PLUM],
		["Mall Standing", MS.tier_name(), [Color("#9a8a74"), Palette.BRASS_DARK, Palette.TEAL, Palette.PLUM][MS.tier()]],
		["Reputation", "%d · %s" % [GameState.reputation, GameState.reputation_title()], Palette.BRASS_DARK],
		["Larkspur Set", "%d of 5" % ls, Palette.ROSE if ls < 5 else Palette.MONEY],
	]
	for c in cells:
		grid.add_child(_cell(c[0], c[1], c[2]))
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 20)
	body.add_child(btns)
	if over:
		# rw22 (missing rent ends the game): kind and clear. What happened, then the ways back in: the morning of the
		# rent day (the best retry: a whole day to sell), the last morning, or a new season from day one.
		var rid := str(GameState.stats.get("run_id", ""))
		var morning := GameState.save_info(GameState.MORNING_SLOT)
		var rentday := GameState.save_info(GameState.RENT_DAY_SLOT)
		var has_m := not morning.is_empty() and str(morning.get("run_id", "")) == rid
		var has_r := not rentday.is_empty() and str(rentday.get("run_id", "")) == rid
		# no morning autosave (e.g. a run that never slept through a night): fall back to the last save of this run
		var auto := GameState.save_info(0)
		var has_a := not has_m and not has_r and not auto.is_empty() and str(auto.get("run_id", "")) == rid
		var hint := ""
		if has_r:
			hint = "[b]Back to rent day[/b] (day %d, %s in the till): the whole day again to sell before closing." % [int(rentday.day), Palette.money_str(int(rentday.money))]
		elif has_m:
			hint = "[b]Load last morning[/b] (day %d, %s in the till)." % [int(morning.day), Palette.money_str(int(morning.money))]
		elif has_a:
			hint = "[b]Load last save[/b] (day %d, %s in the till)." % [int(auto.day), Palette.money_str(int(auto.money))]
		else:
			hint = "[i]No save from this run to go back to.[/i]"
		hint += "  [b]Start over[/b]: a new season from day one. Your notebook's lessons are yours either way."
		var hl := para("[center]" + hint + "[/center]", 18, 680)
		body.add_child(hl)
		body.move_child(hl, btns.get_index())
		btns.add_theme_constant_override("separation", 14)
		var so := BrassButton.make("Start over", "paper", 200)
		so.pressed.connect(func(): close("start_over"))
		btns.add_child(so)
		if has_r:
			var r := BrassButton.make("Back to rent day", "teal", 250)
			r.pressed.connect(func(): close("load_rent"))
			btns.add_child(r)
		elif has_m:
			var l := BrassButton.make("Load last morning", "teal", 250)
			l.pressed.connect(func(): close("load"))
			btns.add_child(l)
		elif has_a:
			var la := BrassButton.make("Load last save", "teal", 236)
			la.pressed.connect(func(): close("load_auto"))
			btns.add_child(la)
		var t := BrassButton.make("Title screen", "paper", 190)
		t.pressed.connect(func(): close("title"))
		btns.add_child(t)
	else:
		# rw11: Continue (a free-play year on this save) or Start over (a new season)
		var missing := 5 - GameState.larkspur_count()
		var what := "Continue: this booth, a free-play year. Rent stays at %s a week" % Palette.money_str(GameState.rent_for_week(12))
		if missing > 0:
			what += ", the %d missing Larkspur piece%s %s still out there" % [missing, "" if missing == 1 else "s", "is" if missing == 1 else "are"]
		what += ", and Founders' Day comes round again."
		if late:
			what = "The year goes on: the Nest, the regulars, the rent at %s, Founders' Day in its season." % Palette.money_str(GameState.rent_for_week(12))
		var wl := para("[center][i]" + what + "  Start over: a new season from day one.[/i][/center]", 16, 680)
		body.add_child(wl)
		body.move_child(wl, btns.get_index())
		var so := BrassButton.make("Start over", "paper", 220)
		so.pressed.connect(func(): close("start_over"))
		btns.add_child(so)
		var k := BrassButton.make("Keep trading" if late else "Continue", "teal", 260)
		k.pressed.connect(func(): close("continue"))
		btns.add_child(k)

func _cell(cap: String, val: String, col: Color) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(222, 76)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		Palette.draw_round_rect(c, Rect2(Vector2.ZERO, c.size), 10, Color(col, 0.08), Color(col, 0.4), 2)
		c.draw_string(Palette.font_ui_bold, Vector2(14, 24), cap.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
		c.draw_string(Palette.font_ui_black, Vector2(14, 58), val, HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 20, 22, col.darkened(0.1)))
	return c
