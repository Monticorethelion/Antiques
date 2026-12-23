extends PModal
## Rework step 21: a masterwork's next stage (autoload/riverbank.gd "RB": STAGES, stage_opts, mw_start). The
## workshop's Restore button opens it for a piece too far gone for the repair bench: the works' urn from the bank,
## a restorer's lot from Hartwell's, Agnes Thorne's charger. Three pips (the stages, done ones ticked), the stage's
## name, and its options as big cards (64 px+): what it takes (bench days, your hands-on time, materials) and what
## it does. Closes with the option's key ("" = not now).
##   var k: String = await MasterworkCard.open(inst)

const RB := preload("res://autoload/riverbank.gd")

var inst: Dictionary = {}

static func open(it: Dictionary) -> String:
	var c = load("res://scenes/workshop/ws_masterwork.gd").new()
	c.inst = it
	c.dismiss_result = ""
	PModal.root_add(c)
	var r = await c.closed
	return str(r) if r != null else ""

func _build() -> void:
	panel_size = Vector2(760, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 28
	var st := RB.mw_stage(inst)
	body.add_child(Palette.label("MASTERWORK  ·  STAGE %d OF %d" % [mini(st + 1, RB.STAGES.size()), RB.STAGES.size()], Palette.font_ui_black, 16, Palette.ink(Palette.ROSE)))
	body.add_child(heading("%s: %s" % [RB.stage_title(inst), RB._name(inst)], 28))
	body.add_child(_pips(st))
	var opts := RB.stage_opts(inst)
	for o in opts:
		body.add_child(_opt_card(o))
	var foot := para("[color=#5a4a3a]It sits on the bench for its days and takes a bench slot. You can do other things meanwhile.[/color]", 18, 700)
	body.add_child(foot)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var nb := BrassButton.make("Not now", "paper", 220)
	nb.pressed.connect(func(): close(""))
	row.add_child(nb)
	body.add_child(row)

func _pips(st: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(700, 40)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var n := RB.STAGES.size()
		var w := 700.0 / float(n)
		for i in n:
			var cx := w * (i + 0.5)
			var col := Palette.MONEY if i < st else (Palette.ROSE if i == st else Color("#b9ab92"))
			if i > 0:
				c.draw_line(Vector2(cx - w + 16, 14), Vector2(cx - 16, 14), Color(Palette.INK, 0.3), 2.0)
			c.draw_circle(Vector2(cx, 14), 12, col)
			if i < st:
				PIcons.draw(c, "check", Vector2(cx, 14), 16, Palette.PAPER)
			c.draw_string(Palette.font_ui_bold, Vector2(cx - w * 0.5, 38), str(RB.STAGES[i].title), HORIZONTAL_ALIGNMENT_CENTER, w, ScreenFit.text_size(Palette.font_ui_bold, str(RB.STAGES[i].title), w, 16), Palette.INK if i == st else Palette.INK_SOFT))
	return c

func _opt_card(o: Dictionary) -> Control:
	var why := RB.mw_reason(inst, str(o.k))
	var ok := why == ""
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(700, 104)
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(s, empty)
	b.draw.connect(func():
		var r := Rect2(Vector2.ZERO, b.size)
		Palette.draw_round_rect(b, Rect2(r.position + Vector2(2, 4), r.size), 12, Color(Palette.INK, 0.16))
		Palette.draw_round_rect(b, r, 12, Palette.PAPER_LIGHT if ok else Palette.PAPER_DARK, Color(Palette.INK, 0.5), 2.0)
		b.draw_rect(Rect2(0, 8, 6, r.size.y - 16), Color("#a8503c") if ok else Color("#a8503c", 0.35))
		b.draw_string(Palette.font_ui_black, Vector2(22, 32), str(o.label), HORIZONTAL_ALIGNMENT_LEFT, 430, 21, Palette.INK if ok else Palette.INK_SOFT)
		var where := "away (its slot kept)" if str(o.k) == "pro" else "on the bench"
		var bits := "%s %s  ·  %d min of yours  ·  %s" % [ItemDB.duration_label(GameState.bench_time(inst, int(o.days) * 1440)), where, int(o.hands), Palette.money_str(int(o.cost))]
		b.draw_string(Palette.font_ui_bold, Vector2(22, 58), bits, HORIZONTAL_ALIGNMENT_LEFT, 660, 16, Palette.TEAL.darkened(0.2) if ok else Palette.INK_SOFT)
		var line := str(o.line) if ok else why
		b.draw_string(Palette.font_hand, Vector2(22, 88), line, HORIZONTAL_ALIGNMENT_LEFT, 660, 19, Color("#34527a") if ok else Palette.ink(Palette.DANGER))
		# the pick chip
		var cr := Rect2(Vector2(r.size.x - 150, 14), Vector2(132, 36))
		Palette.draw_round_rect(b, cr, 18, Color("#2f6f73") if ok else Color("#8a7d6c"))
		b.draw_string(Palette.font_ui_black, cr.position + Vector2(0, 24), "Do this", HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 17, Palette.PAPER_LIGHT))
	b.pressed.connect(func():
		if not ok:
			PSfx.play("error", 1.0, -8.0)
			Toast.show_toast(why, "info", "info", 3.0)
			return
		PSfx.play("click")
		close(str(o.k)))
	return b
