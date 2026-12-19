extends PModal
## Rework step 22: a festival's twist, one card for all three (scenes/hub/festivals.gd go()):
##   porch   the tables on the hill road: one piece each with its porch price (tap to buy; as many as you like and
##           can pay for). Nothing's appraised: you see what's on the table, grime and all.
##   social  the Harvest Social's raffle: give one piece as the top prize, or none (the default).
##   boats   the Candle Boats table: up to FS.BOATS_MAX pieces of the town's or the pottery's past.
## The foot says, live, what it comes to (cost, or the Nest's name). Closes with the pick for FS.attend():
## porch -> table indexes; social -> [] or [candidate]; boats -> candidates.
##   var pick: Array = await FestivalCard.present("social")

const FS := preload("res://scenes/hub/festivals.gd")

var k := "porch"
var cands: Array = []
var chosen := {}
var _tiles: Array = []
var _foot: RichTextLabel
var _go: BrassButton

static func present(kind: String) -> Array:
	var m = load("res://scenes/hub/festival_card.gd").new()
	m.k = kind
	PModal.root_add(m)
	var r = await m.closed
	return r if r is Array else []

func _init() -> void:
	super()
	panel_size = Vector2(1000, 0)
	dismissable = false

func _max_pick() -> int:
	match k:
		"porch":
			return FS.PORCH_TABLES
		"social":
			return 1
	return FS.BOATS_MAX

func _build() -> void:
	panel.padding = 24
	body.add_theme_constant_override("separation", 8)
	var y := FS.year_of(GameState.day, k)
	match k:
		"porch":
			cands = FS.porch_tables(y)
		"social":
			cands = FS.prize_candidates()
		"boats":
			cands = FS.table_candidates()
	var kicks := {"porch": "PORCH SALE SUNDAY  ·  THE HILL ROAD", "social": "THE HARVEST SOCIAL  ·  ST. BRIGID'S HALL", "boats": "CANDLE BOATS  ·  THE OLD WORKS LANDING"}
	var heads := {"porch": "Five tables worth the walk", "social": "The raffle for the roof", "boats": "Things the river gave back"}
	var subs := {"porch": "[center]One piece on each, priced by people who want their porch back. Nothing's been looked at properly: what you see is what's on the table. Tap to buy.[/center]",
		"social": "[center]A ham, a quilt, a haircut voucher. Give a piece from your stock as the top prize and the whole hall hears the Nest's name. Or just come for the dance.[/center]",
		"boats": "[center]The table by the landing shows pieces of the town's own past while the boats go down. Put up to %d of yours on it.%s[/center]" % [FS.BOATS_MAX,
			" Hazel's there with her notebook: she'll write up the first one she can." if load("res://autoload/society.gd").unlocked() else ""]}
	var kick := Palette.label(str(kicks[k]), Palette.font_ui_black, 16, Palette.BRASS_DARK)
	kick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(kick)
	body.add_child(heading(str(heads[k]), 30))
	body.add_child(para(str(subs[k]), 17, 920))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	if cands.is_empty():
		var none_t := {"porch": "The tables are bare this year. Somebody got here at six.",
			"social": "Nothing in your stock that would do for a top prize today.",
			"boats": "Nothing of the town's past in your stock this year. The riverbank gives things up, and so do the porches."}
		var none := Palette.label(str(none_t[k]), Palette.font_body_italic, 18, Palette.INK_SOFT)
		row.add_child(none)
	for i in cands.size():
		var t := _tile(i)
		_tiles.append(t)
		row.add_child(t)
	_foot = para("", 19, 920)
	body.add_child(_foot)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(btns)
	_go = BrassButton.make("", "teal", 340)
	_go.pressed.connect(func(): close(picks()))
	btns.add_child(_go)
	_refresh()

func picks() -> Array:
	var out: Array = []
	for i in cands.size():
		if chosen.has(i):
			out.append(int(cands[i].i) if k == "porch" else cands[i])
	return out

func _cost() -> int:
	var c := 0
	if k == "porch":
		for i in chosen:
			c += int(cands[i].price)
	return c

func _refresh() -> void:
	var t := ""
	match k:
		"porch":
			var c := _cost()
			t = "[center][b]%s[/b]  ·  %s in the till[/center]" % [("Buying %d for %s" % [chosen.size(), Palette.money_str(c)]) if not chosen.is_empty() else "Just looking", Palette.money_str(GameState.money)]
			_go.set_text("Buy and walk on" if not chosen.is_empty() else "Walk on")
		"social":
			var pr: Dictionary = cands[chosen.keys()[0]] if not chosen.is_empty() else {}
			t = "[center][b]The Nest's name: +%d[/b]  ·  %s[/center]" % [FS.social_points(pr), ("the %s goes to the raffle (worth about %s)" % [str(pr.name), Palette.money_str(int(pr.value))]) if not pr.is_empty() else "for being there"]
			_go.set_text("Give it to the raffle" if not pr.is_empty() else "Just come for the dance")
		"boats":
			var sh := picks()
			t = "[center][b]The Nest's name: +%d[/b]  ·  %s[/center]" % [FS.boats_points(sh), ("%d on the table" % sh.size()) if not sh.is_empty() else "for being there"]
			_go.set_text("Put them on the table" if not sh.is_empty() else "Just watch the boats")
	_foot.text = t
	for tl in _tiles:
		tl.queue_redraw()

func _tile(i: int) -> Control:
	var cd: Dictionary = cands[i]
	var inst: Dictionary = cd.get("inst", GameState.get_item(str(cd.get("ref", ""))))
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(172, 206 if k == "porch" else 180)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func():
		if chosen.has(i):
			chosen.erase(i)
		elif k == "social":
			chosen.clear()
			chosen[i] = true
		elif chosen.size() >= _max_pick():
			Toast.show_toast("The table holds %d. Tap one to take it off first." % _max_pick(), "info", "", 2.5)
			return
		elif k == "porch" and _cost() + int(cd.price) > GameState.money:
			Toast.show_toast("Not enough in the till for that one too.", "bad", "coin", 2.5)
			return
		else:
			chosen[i] = true
		PSfx.play("click", 1.1, -6.0)
		_refresh())
	b.draw.connect(func():
		var on := chosen.has(i)
		var r := Rect2(Vector2(2, 2), b.size - Vector2(4, 4))
		Palette.draw_round_rect(b, r, 10, Palette.PAPER_LIGHT if on else Color(Palette.PAPER_DARK, 0.6), Palette.TEAL if on else Color(Palette.INK, 0.25), 3 if on else 2)
		var y0 := 10.0
		if k == "porch":
			b.draw_string(Palette.font_hand, Vector2(8, 26), str(cd.who), HORIZONTAL_ALIGNMENT_CENTER, b.size.x - 16, 18, Palette.PLUM.darkened(0.1))
			y0 = 32.0
		var tex := ItemDB.thumb(str(inst.get("id", cd.get("id", ""))), 128)
		if tex:
			var s := 90.0
			b.draw_texture_rect(tex, Rect2(Vector2((b.size.x - s) * 0.5, y0), Vector2(s, s)), false, Color(1, 1, 1, 1.0 if on else 0.6))
		var nm := ItemDB.display_name(inst) if not inst.is_empty() else str(cd.get("name", ""))
		b.draw_multiline_string(Palette.font_ui_bold, Vector2(8, y0 + 108), nm, HORIZONTAL_ALIGNMENT_CENTER, b.size.x - 16, 14, 2, Palette.INK if on else Palette.INK_SOFT)
		var foot := ""
		if k == "porch":
			foot = "%s  ·  %s" % [Palette.money_str(int(cd.price)), str(ItemDB.condition_label(inst)).to_lower()]
		elif k == "social":
			foot = "worth %s  ·  +%d" % [Palette.money_str(int(cd.value)), int(cd.pts)]
		else:
			foot = "+%d%s" % [int(cd.pts), "  ·  keepsake" if bool(cd.get("keep", false)) else ""]
		b.draw_string(Palette.font_ui_black, Vector2(8, b.size.y - 12), foot, HORIZONTAL_ALIGNMENT_CENTER, b.size.x - 16, 15, Palette.MONEY if on else Palette.INK_SOFT)
		var th: Dictionary = cd.get("theme", {})
		if not th.is_empty():
			var rr := Rect2(Vector2(6, y0 + 70), Vector2(b.size.x - 12, 22))
			b.draw_rect(rr, Palette.PLUM if on else Color(Palette.PLUM, 0.6))
			b.draw_string(Palette.font_ui_black, rr.position + Vector2(0, 16), str(th.get("short", th.get("label", ""))).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, 12, Palette.PAPER_LIGHT)
		if on:
			var cc := Vector2(b.size.x - 20, 20)
			b.draw_circle(cc, 13, Palette.TEAL)
			b.draw_polyline(PackedVector2Array([cc + Vector2(-6, 0), cc + Vector2(-1, 5), cc + Vector2(7, -5)]), Palette.PAPER_LIGHT, 3, true))
	return b
