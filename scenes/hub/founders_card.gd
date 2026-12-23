extends PModal
## Rework step 11: the case card for Founders' Day and the Window Walk (founders_day.gd present_day).
## Top: the glass case by the Nest's front door (the front window on the Window Walk) with the five
## Larkspur places (the pieces you hold are in it, the rest an empty stand: "still out there"). Below:
## the showcase (up to FD.SHOWCASE_MAX, tap to choose). Round 2: it starts with your three priciest;
## a piece that tells a story (FD.theme_of: Agnes Thorne and the pottery, Larkspur Falls history, a
## regular's story) carries a ribbon and scores more, so swapping is a real choice. What's shown is off
## the shelves all day and each piece draws a visitor's offer (said under the showcase). The foot says
## what the showing does for the mall's name, live. Closes with the chosen candidates.
##   var picks: Array = await FoundersCard.present(FD.showcase_candidates(), FD.larkspur_shown(), "founders")

const FD := preload("res://scenes/hub/founders_day.gd")
const LK := preload("res://autoload/larkspur.gd")
const MS := preload("res://autoload/mall_standing.gd")

var cands: Array = []
var lark: Array = []
var ev := "founders"
var chosen := {}       # index -> true
var _tiles: Array = []
var _foot: RichTextLabel
var _go: BrassButton

static func present(c: Array, l: Array, e := "founders") -> Array:
	var m = load("res://scenes/hub/founders_card.gd").new()
	m.cands = c
	m.lark = l
	m.ev = e
	PModal.root_add(m)
	var r = await m.closed
	return r if r is Array else []

func _init() -> void:
	super()
	panel_size = Vector2(980, 0)
	dismissable = false

func _build() -> void:
	panel.padding = 24
	body.add_theme_constant_override("separation", 8)
	for i in mini(FD.SHOWCASE_MAX, cands.size()):
		chosen[i] = true
	var win := ev == "window"
	var kick := Palette.label("THE WINDOW WALK  ·  THE NEST'S FRONT WINDOW" if win else "FOUNDERS' DAY  ·  THE CASE BY THE FRONT DOOR", Palette.font_ui_black, 16, Palette.ink(Palette.BRASS_DARK))
	kick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(kick)
	body.add_child(heading("What goes in the window" if win else "What goes on show", 30))
	var sub := para(("[center]After supper the town walks Main Street to look at the shop windows. Your Larkspur pieces go in the Nest's. Pick up to %d to stand beside them.[/center]" if win else
		"[center]The whole town walks Main Street today, and most of it comes through the Nest. Your Larkspur pieces go in the case. Pick up to %d for the showcase beside it.[/center]") % FD.SHOWCASE_MAX, 17, 900)
	body.add_child(sub)
	body.add_child(_case_row())
	var sh := Palette.label("THE SHOWCASE  ·  tap to choose (up to %d)  ·  a ribboned piece tells a story: it counts for more" % FD.SHOWCASE_MAX, Palette.font_ui_black, 16, Palette.INK_SOFT)
	body.add_child(sh)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	if cands.is_empty():
		var none := Palette.label("Nothing fine in the stockroom today. The case will do the talking.", Palette.font_body_italic, 18, Palette.INK_SOFT)
		row.add_child(none)
	for i in cands.size():
		var t := _tile(i)
		_tiles.append(t)
		row.add_child(t)
	var cost := para("[center][i]What's shown stays off the shelves all day, and each piece will draw a visitor's offer. Sell it or keep it, your call.[/i][/center]", 15, 900)
	body.add_child(cost)
	_foot = para("", 19, 900)
	body.add_child(_foot)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(btns)
	_go = BrassButton.make("Dress the window" if ev == "window" else "Open the case", "teal", 300)
	_go.pressed.connect(func(): close(picks()))
	btns.add_child(_go)
	_refresh()

func picks() -> Array:
	var out: Array = []
	for i in cands.size():
		if chosen.has(i):
			out.append(cands[i])
	return out

func _refresh() -> void:
	var pts := FD.score(lark.size(), picks(), ev)
	var whole := lark.size() >= 5
	var t := "[center][b]The Nest's name: +%d[/b]" % (pts + (FD.WHOLE_PTS if whole else 0))
	if whole:
		t += "  ·  all five together, for the first time since 1927"
	elif lark.size() >= MS.DEST_MIN_PIECES:
		t += "  ·  %d Larkspur pieces on show: people will drive in for that" % lark.size()
	elif lark.is_empty():
		t += "  ·  no Larkspur in the case this year: the showcase carries it"
	else:
		t += "  ·  %d Larkspur piece%s in the case" % [lark.size(), "" if lark.size() == 1 else "s"]
	t += "[/center]"
	_foot.text = t
	for tl in _tiles:
		tl.queue_redraw()

## The glass case: five places on velvet, the pieces you hold standing in them.
func _case_row() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(900, 156)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var r := Rect2(Vector2(40, 4), Vector2(c.size.x - 80, c.size.y - 8))
		# wood frame, velvet back, glass sheen
		Palette.draw_round_rect(c, r, 10, Palette.WOOD_DARK, Palette.INK, 3)
		var inner := r.grow(-10)
		Palette.draw_round_rect(c, inner, 6, Color("#4a2f3f"), Color(Palette.BRASS, 0.7), 2)
		var w := inner.size.x / 5.0
		for i in 5:
			var id := str(LK.PIECES[i])
			var cx := inner.position.x + w * (i + 0.5)
			var base := inner.position.y + inner.size.y - 30
			# a little brass stand
			c.draw_line(Vector2(cx - 40, base + 4), Vector2(cx + 40, base + 4), Palette.BRASS, 3, true)
			var held := lark.has(id)
			if held:
				var tex := ItemDB.thumb(id, 128)
				if tex:
					var s := 92.0
					c.draw_texture_rect(tex, Rect2(Vector2(cx - s * 0.5, base - s + 2), Vector2(s, s)), false)
			else:
				# an empty place: a pencilled outline
				var pr := Rect2(Vector2(cx - 30, base - 70), Vector2(60, 70))
				for k in 8:
					var a := pr.position + Vector2(pr.size.x * k / 8.0, 0)
					c.draw_line(a, a + Vector2(pr.size.x / 16.0, 0), Color(Palette.PAPER, 0.45), 2)
					var b := pr.position + Vector2(pr.size.x * k / 8.0, pr.size.y)
					c.draw_line(b, b + Vector2(pr.size.x / 16.0, 0), Color(Palette.PAPER, 0.45), 2)
				c.draw_string(Palette.font_hand, Vector2(cx - 50, base - 30), "still out there", HORIZONTAL_ALIGNMENT_CENTER, 100, 16, Color(Palette.PAPER, 0.75))
			c.draw_string(Palette.font_ui_bold, Vector2(cx - 70, base + 22), str(LK.SHORT.get(id, id)).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 140, 16, Palette.BRASS_LIGHT if held else Color(Palette.PAPER, 0.5))
		# glass sheen
		c.draw_colored_polygon(PackedVector2Array([r.position + Vector2(40, 10), r.position + Vector2(110, 10), r.position + Vector2(50, r.size.y - 10), r.position + Vector2(-20 + 40, r.size.y - 10)]), Color(1, 1, 1, 0.06)))
	return c

func _tile(i: int) -> Control:
	var cd: Dictionary = cands[i]
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(164, 170)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func():
		if chosen.has(i):
			chosen.erase(i)
		elif chosen.size() < FD.SHOWCASE_MAX:
			chosen[i] = true
		else:
			Toast.show_toast("The showcase holds %d. Tap one to take it out first." % FD.SHOWCASE_MAX, "info", "", 2.5)
			return
		PSfx.play("click", 1.1, -6.0)
		_refresh())
	b.draw.connect(func():
		var on := chosen.has(i)
		var r := Rect2(Vector2(2, 2), b.size - Vector2(4, 4))
		Palette.draw_round_rect(b, r, 10, Palette.PAPER_LIGHT if on else Color(Palette.PAPER_DARK, 0.6), Palette.TEAL if on else Color(Palette.INK, 0.25), 3 if on else 2)
		var tex := ItemDB.thumb(str(cd.id), 128)
		if tex:
			var s := 92.0
			b.draw_texture_rect(tex, Rect2(Vector2((b.size.x - s) * 0.5, 10), Vector2(s, s)), false, Color(1, 1, 1, 1.0 if on else 0.55))
		var nm := str(cd.name)
		b.draw_multiline_string(Palette.font_ui_bold, Vector2(8, 118), nm, HORIZONTAL_ALIGNMENT_CENTER, b.size.x - 16, 16, 2, Palette.INK if on else Palette.INK_SOFT)
		b.draw_string(Palette.font_ui_black, Vector2(8, b.size.y - 12), "%s  ·  +%d" % [Palette.money_str(int(cd.value)), int(cd.pts)], HORIZONTAL_ALIGNMENT_CENTER, b.size.x - 16, ScreenFit.text_size(Palette.font_ui_black, "%s  ·  +%d" % [Palette.money_str(int(cd.value)), int(cd.pts)], b.size.x - 16, 16), Palette.ink(Palette.MONEY) if on else Palette.INK_SOFT)
		if str(cd.kind) == "set":
			b.draw_string(Palette.font_ui_black, Vector2(10, 22), "SET", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PLUM)
		# round 2: a piece that tells a story wears a ribbon across the top of its picture
		var th: Dictionary = cd.get("theme", {})
		if not th.is_empty():
			var rr := Rect2(Vector2(6, 78), Vector2(b.size.x - 12, 22))
			b.draw_rect(rr, Palette.PLUM if on else Color(Palette.PLUM, 0.6))
			b.draw_string(Palette.font_ui_black, rr.position + Vector2(0, 16), str(th.get("short", th.label)).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, ScreenFit.text_size(Palette.font_ui_black, str(th.get("short", th.label)).to_upper(), rr.size.x, 16), Palette.PAPER_LIGHT)
		if bool(cd.get("keep", false)):
			b.draw_string(Palette.font_ui_black, Vector2(10, 38), "KEEPSAKE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.ink(Palette.BRASS_DARK))
		if on:
			var cc := Vector2(b.size.x - 20, 20)
			b.draw_circle(cc, 13, Palette.TEAL)
			b.draw_polyline(PackedVector2Array([cc + Vector2(-6, 0), cc + Vector2(-1, 5), cc + Vector2(7, -5)]), Palette.PAPER_LIGHT, 3, true))
	return b
