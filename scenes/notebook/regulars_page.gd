extends RefCounted
## Rework step 18: the People tab's "Regulars" section (autoload/regulars.gd "RG"). Under the main friends on
## the left page, once a regular is on first-name terms (stage 1): a sketched portrait (the Folks tab's), their
## name, how well you know them in red pen, three small marks (their thread's beats). The right page, for the
## selected regular (selection key "reg:<cid>"): portrait, name and who they are, the stage; "Where to find
## them" (at your booth, their usual day); "About" (what they've told you, in your handwriting); "Their story"
## (the beats told, the next one in pencil, their personal request while it's open); "What they do for you"
## (their perk, in pencil until they're a friend); "Lately" (sales and requests).
##   RegularsPage.left_rows(nb, scroller)   RegularsPage.right(nb, root, cid)

const RG := preload("res://autoload/regulars.gd")
const Folks := preload("res://scenes/notebook/folks.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")

const PREFIX := "reg:"

static func key(cid: String) -> String:
	return PREFIX + cid

static func is_key(k: String) -> bool:
	return k.begins_with(PREFIX)

static func cid_of(k: String) -> String:
	return k.substr(PREFIX.length())

static func keys() -> Array:
	return RG.on_page().map(func(c): return key(str(c)))

## The left page's section: a heading row and a row a regular (nothing until one's on first-name terms).
static func left_rows(nb, sc) -> void:
	var list := RG.on_page()
	if list.is_empty():
		return
	sc.add_spacer(6)
	var hd: Control = nb._section("Regulars")
	sc.add_row(hd)
	for cid in list:
		sc.add_row(_row(nb, str(cid)), nb.select_person.bind(key(str(cid))))

static func _look(cid: String) -> Dictionary:
	var lk = BL.cdef(cid).get("look", null)
	return lk if typeof(lk) == TYPE_DICTIONARY else Folks.profile(cid).look

static func _row(nb, cid: String) -> Control:
	var r: Control = nb._row(88, key(cid))
	var s := RG.stage(cid)
	var look := _look(cid)
	var cam := Control.new()
	cam.position = Vector2(12, 6)
	cam.size = Vector2(72, 76)
	cam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cam.draw.connect(func():
		cam.draw_rect(Rect2(3, 4, 68, 72), Color(Palette.INK, 0.18))
		cam.draw_rect(Rect2(0, 0, 68, 72), Color("#fdfaf2"))
		Folks.draw_portrait(cam, Rect2(4, 4, 60, 64), look, false)
		cam.draw_rect(Rect2(0, 0, 68, 72), Color(Palette.INK, 0.35), false, 1.2))
	r.add_child(cam)
	var nm: Label = nb._hand(str(BL.cdef(cid).get("full_name", BL.cname(cid))).replace("\"", "'"), 27, Palette.INK)
	nm.position = Vector2(96, 2)
	r.add_child(nm)
	var sl: Label = nb._hand(RG.stage_name(cid), 22, nb.RED_PEN)
	sl.position = Vector2(98, 44)
	r.add_child(sl)
	var marks := Control.new()
	marks.position = Vector2(330, 46)
	marks.size = Vector2(110, 30)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(func(): _marks(marks, Vector2(14, 14), s, 30.0))
	r.add_child(marks)
	return r

## Three small ink stars for the thread's beats (filled once told).
static func _marks(ci: CanvasItem, at: Vector2, s: int, step: float) -> void:
	for i in 3:
		var c := at + Vector2(i * step, 0)
		var pts := PackedVector2Array()
		for k in 10:
			var a := -PI / 2 + TAU * k / 10.0
			var rr := 10.0 if k % 2 == 0 else 4.4
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		if i < s:
			ci.draw_colored_polygon(pts, Color(Palette.BRASS, 0.9))
		pts.append(pts[0])
		ci.draw_polyline(pts, Color(Palette.INK, 0.6 if i < s else 0.28), 1.4, true)

static func right(nb, root: Control, cid: String) -> void:
	var sc = nb._scroller(root, Rect2(26, 10, 484, 616))
	nb._right_scroll = sc
	var cd: Dictionary = BL.cdef(cid)
	var s := RG.stage(cid)
	sc.add_row(_top(nb, cid, cd, s))
	# --- where -------------------------------------------------------------------------------------
	sc.add_row(nb._section("Where to find them"))
	sc.add_row(_bullet(nb, str(RG.def(cid).get("where", "At my booth, when they come in")), Palette.INK, nb.BLUE_PEN))
	# --- about -------------------------------------------------------------------------------------
	sc.add_row(nb._section("About"))
	sc.add_row(_bullet(nb, str(cd.get("bio", "")), Color("#3f3328"), Color(nb.PENCIL, 0.8)))
	for a in RG.about(cid):
		sc.add_row(_bullet(nb, str(a), Palette.PLUM.darkened(0.25), Palette.PLUM))
	# --- their story -------------------------------------------------------------------------------
	sc.add_row(nb._section("Their story"))
	for b in RG.thread(cid):
		var done := bool(b.done)
		var col: Color = Palette.PLUM.darkened(0.2) if done else nb.PENCIL
		sc.add_row(_bullet(nb, ("%d · %s" % [int(b.n), str(b.title)]) if done else "%d · (in time)" % int(b.n), col, Palette.BRASS if done else Color(nb.PENCIL, 0.6)))
	var nt := RG.next_text(cid)
	if nt != "":
		sc.add_row(nb._wrap_hand(nt, 450, 22, nb.RED_PEN if s == 2 else nb.PENCIL))
	# --- what they do for you ----------------------------------------------------------------------
	sc.add_row(nb._section("What they do for you"))
	var pl := RG.perk_line(cid)
	var ptxt := str(pl.txt)
	if not bool(pl.on):
		ptxt += "  (once we're friends)"
	sc.add_row(_bullet(nb, ptxt, Palette.INK if bool(pl.on) else nb.PENCIL, Palette.TEAL if bool(pl.on) else Color(nb.PENCIL, 0.6)))
	# --- lately ------------------------------------------------------------------------------------
	sc.add_row(nb._section("Lately"))
	var c := RG.cust(cid)
	var lt := "Bought %d piece%s from me · %d request%s found for them" % [RG.purchases(cid), "" if RG.purchases(cid) == 1 else "s", RG.requests(cid), "" if RG.requests(cid) == 1 else "s"]
	var rf: Dictionary = c.get("rf", {}) if typeof(c.get("rf", null)) == TYPE_DICTIONARY else {}
	if int(rf.get("bought_n", 0)) > 0:
		lt += " · I bought %d they brought in" % int(rf.bought_n)
	if int(rf.get("sold_n", 0)) > 0:
		lt += " · %d from my back room" % int(rf.sold_n)
	sc.add_row(_bullet(nb, lt, Color("#5e4a3c"), Color(nb.PENCIL, 0.8)))
	sc.add_spacer(24)

static func _top(nb, cid: String, cd: Dictionary, s: int) -> Control:
	var top := Control.new()
	top.custom_minimum_size = Vector2(470, 224)
	var look := _look(cid)
	top.draw.connect(func():
		# a snapshot, taped in (draw_portrait sets its own transform, so the photo sits square)
		top.draw_rect(Rect2(16, 12, 180, 194), Color(Palette.INK, 0.2))
		top.draw_rect(Rect2(12, 8, 180, 194), Color("#fdfaf2"))
		Folks.draw_portrait(top, Rect2(24, 20, 156, 156), look, false)
		top.draw_rect(Rect2(24, 20, 156, 156), Color(Palette.INK, 0.5), false, 1.4)
		top.draw_set_transform(Vector2(102, 8), -0.05, Vector2.ONE)
		top.draw_rect(Rect2(-34, -10, 68, 22), Color(0.96, 0.92, 0.76, 0.85))
		top.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE))
	var col := VBoxContainer.new()
	col.position = Vector2(214, 2)
	col.add_theme_constant_override("separation", 0)
	col.add_child(nb._wrap_hand(BL.cname(cid), 250, 38, Palette.INK))
	col.add_child(nb._wrap_hand(str(cd.get("full_name", "")).replace("\"", "'"), 250, 22, nb.PENCIL))
	col.add_child(nb._wrap_hand(str(cd.get("who", "")), 250, 22, Color("#5e4a3c")))
	col.add_child(nb._hand(RG.stage_name(cid), 30, nb.RED_PEN))
	var marks := Control.new()
	marks.custom_minimum_size = Vector2(120, 30)
	marks.draw.connect(func(): _marks(marks, Vector2(16, 15), s, 34.0))
	col.add_child(marks)
	top.add_child(col)
	return top

static func _bullet(nb, txt: String, col: Color, dot: Color) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(26, 32)
	ic.draw.connect(func(): ic.draw_circle(Vector2(13, 17), 3.2, dot))
	hb.add_child(ic)
	hb.add_child(nb._wrap_hand(txt, 432, 24, col))
	return hb
