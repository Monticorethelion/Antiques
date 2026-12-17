extends RefCounted
## Rework step 12: the notebook's People tab (one page per main friend; data/people.json via
## autoload/friendship.gd).
##   Left page:  the friends, each with a cameo, their tier in red pen and the brass-button marks.
##   Right page: the selected friend: a cameo on a mount, name and role, the marks (five brass buttons sewn
##               on in red thread, a needle and thread running on toward the next), "Where to find them",
##               "About" (the player's handwriting, filling in tier by tier), "Likes" and "Things they've
##               mentioned" (hint lines heard in daily chats; blanks for the ones still to come, with the
##               tier they come at) and "Lately" (the last few things that moved the friendship).
##   PeoplePage.left(nb, root) / PeoplePage.right(nb, root)   (nb = the notebook, for its pen helpers)
## The selection is nb.sel_person (Router param "person").

const FR := preload("res://autoload/friendship.gd")
const PA := preload("res://scenes/notebook/people_art.gd")

static func ids() -> Array:
	return FR.friends()

static func left(nb, root: Control) -> void:
	nb._header(root, "People", "friends around town · tap one")
	var list := ids()
	if nb.sel_person == "" or not list.has(nb.sel_person):
		nb.sel_person = str(list[0]) if not list.is_empty() else ""
	nb._left_scroll = nb._scroller(root, Rect2(24, 106, 480, 514))
	for npc in list:
		nb._left_scroll.add_row(_row(nb, str(npc)), nb.select_person.bind(str(npc)))
	for c in nb._left_scroll.content.get_children():
		if c.get_meta("key", "") == nb.sel_person:
			nb._left_scroll.ensure_visible(c)

static func _row(nb, npc: String) -> Control:
	var r: Control = nb._row(96, npc)
	var met := FR.met(npc)
	var t := FR.tier(npc)
	var prog := FR.progress(npc)
	var cam := Control.new()
	cam.position = Vector2(8, 6)
	cam.size = Vector2(76, 84)
	cam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cam.draw.connect(func(): PA.draw_cameo(cam, Vector2(38, 42), 28, 34, npc, "smile", not met))
	r.add_child(cam)
	var nm: Label = nb._hand(FR.name_of(npc), 29, Palette.INK if met else nb.PENCIL)
	nm.position = Vector2(96, 4)
	r.add_child(nm)
	var sub := FR.tier_name(npc) if met else "not met yet"
	var sl: Label = nb._hand(sub, 23, (nb.RED_PEN if t >= 0 else Palette.DANGER) if met else nb.PENCIL)
	sl.position = Vector2(98, 48)
	r.add_child(sl)
	if met:
		var marks := Control.new()
		marks.position = Vector2(270, 30)
		marks.size = Vector2(176, 40)
		marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marks.draw.connect(func(): PA.draw_buttons(marks, Vector2(16, 18), t, prog, 10.0, 36.0))
		r.add_child(marks)
	if FR.pending_tierup(npc) > -9:
		# a tier-up line is waiting for the next visit: a small red-pen note
		var nl: Label = nb._hand("has something to say", 20, nb.RED_PEN)
		nl.position = Vector2(286, 2)
		r.add_child(nl)
	return r

static func right(nb, root: Control) -> void:
	nb._right_scroll = null
	var npc: String = nb.sel_person
	if npc == "" or not FR.is_friend(npc):
		return
	var met := FR.met(npc)
	var t := FR.tier(npc)
	var sc = nb._scroller(root, Rect2(26, 10, 484, 616))
	nb._right_scroll = sc
	sc.add_row(_top(nb, npc, met, t))
	if not met:
		sc.add_row(nb._wrap_hand("Haven't properly met yet. Dot says I will soon enough, whether I like it or not.", 450, 24, nb.PENCIL))
		sc.add_spacer(20)
		return
	# --- where to find them ----------------------------------------------------------------------
	sc.add_row(nb._section("Where to find them"))
	for w in FR.where_lines(npc):
		var txt := str(w.place) + ("  ·  " + str(w.days) if str(w.days) != "" else "")
		sc.add_row(_bullet(nb, txt, Palette.INK, nb.BLUE_PEN))
	# --- about -----------------------------------------------------------------------------------
	sc.add_row(nb._section("About"))
	for b in FR.bio(npc):
		sc.add_row(_bullet(nb, str(b), Color("#3f3328"), Color(nb.PENCIL, 0.8)))
	var more := 0
	for b in FR.def(npc).get("bio", []):
		if int(b.get("tier", 0)) > maxi(t, 0):
			more += 1
	if more > 0:
		var ml := Control.new()
		ml.custom_minimum_size = Vector2(470, 34)
		var mt: Label = nb._hand("(more to learn as we get closer)", 22, nb.PENCIL)
		mt.position = Vector2(30, 2)
		ml.add_child(mt)
		sc.add_row(ml)
	# --- likes / things they've mentioned ----------------------------------------------------------
	sc.add_row(nb._section("Likes"))
	for h in FR.hints(npc, "likes"):
		sc.add_row(_hint_row(nb, npc, h))
	sc.add_row(nb._section("Things they've mentioned"))
	for h in FR.hints(npc, "mentions"):
		sc.add_row(_hint_row(nb, npc, h))
	# --- lately ------------------------------------------------------------------------------------
	var hist: Array = FR.history(npc)
	if not hist.is_empty():
		sc.add_row(nb._section("Lately"))
		sc.add_row(_lately(nb, hist))
	sc.add_spacer(24)

static func _top(nb, npc: String, met: bool, t: int) -> Control:
	var top := Control.new()
	top.custom_minimum_size = Vector2(470, 262)
	var prog := FR.progress(npc)
	var nxt := FR.next_at(npc)
	top.draw.connect(func():
		# an oval mount, taped in
		var c := Vector2(104, 128)
		var mount := PackedVector2Array()
		for i in 36:
			var a := TAU * i / 36.0
			mount.append(c + Vector2(cos(a) * 94, sin(a) * 116))
		top.draw_colored_polygon(PA._shift(mount, Vector2(4, 6)), Color(Palette.INK, 0.18))
		top.draw_colored_polygon(mount, Color("#fdfaf2"))
		var ol := mount.duplicate()
		ol.append(mount[0])
		top.draw_polyline(ol, Color(Palette.INK, 0.3), 1.2, true)
		PA.draw_cameo(top, c, 74, 94, npc, "smile", not met)
		for p in [Vector2(30, 24), Vector2(178, 232)]:
			top.draw_set_transform(p, -0.7 if p.x < 100 else -0.7, Vector2.ONE)
			top.draw_rect(Rect2(-30, -10, 60, 22), Color(0.96, 0.92, 0.76, 0.8))
			top.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		if met:
			PA.draw_buttons(top, Vector2(232, 206), t, prog, 13.0, 40.0))
	var col := VBoxContainer.new()
	col.position = Vector2(214, 2)
	col.add_theme_constant_override("separation", 0)
	var cd := FR.cast_def(npc)
	col.add_child(nb._wrap_hand(FR.name_of(npc), 250, 38, Palette.INK))
	col.add_child(nb._wrap_hand(str(cd.get("full_name", "")).replace("\"", "'"), 250, 22, nb.PENCIL))
	col.add_child(nb._wrap_hand(str(FR.def(npc).get("role_hand", "")), 250, 22, Color("#5e4a3c")))
	top.add_child(col)
	if met:
		var tl: Label = nb._hand(FR.tier_name(npc), 30, nb.RED_PEN if t >= 0 else Palette.DANGER)
		tl.position = Vector2(216, 148)
		top.add_child(tl)
		var nt := ""
		if t < 0:
			nt = "rivals, for now"
		elif nxt > 0:
			nt = "next: " + FR.tier_name(npc, t + 1)
		else:
			nt = "as close as it gets"
		var nl: Label = nb._hand(nt, 21, nb.PENCIL)
		nl.position = Vector2(218, 230)
		top.add_child(nl)
	return top

## A bullet line in handwriting.
static func _bullet(nb, txt: String, col: Color, dot: Color) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(26, 32)
	ic.draw.connect(func(): ic.draw_circle(Vector2(13, 17), 3.2, dot))
	hb.add_child(ic)
	hb.add_child(nb._wrap_hand(txt, 432, 24, col))
	return hb

## A likes / mentions line: written in (blue pen, a pressed-flower sprig) once known; a blank with the
## tier it comes at while not.
static func _hint_row(nb, npc: String, h: Dictionary) -> Control:
	if h.known:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		var ic := Control.new()
		ic.custom_minimum_size = Vector2(30, 34)
		ic.draw.connect(func(): _sprig(ic, Vector2(15, 18)))
		hb.add_child(ic)
		hb.add_child(nb._wrap_hand(str(h.text), 428, 24, nb.BLUE_PEN))
		return hb
	var c := Control.new()
	c.custom_minimum_size = Vector2(470, 38)
	var ht := int(h.get("tier", 0))
	# at their tier already: it'll come up in a chat; above it: when you're that close
	var need := "(keep chatting)"
	if ht > FR.tier(npc):
		need = "(once %s)" % ["we're closer", "we're friendly", "we're friends", "we're close", "we're kindred"][clampi(ht, 0, 4)]
	c.draw.connect(func():
		c.draw_string(Palette.font_hand, Vector2(10, 26), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, nb.PENCIL)
		c.draw_dashed_line(Vector2(36, 28), Vector2(256, 28), Color(nb.PENCIL, 0.4), 1.6, 6.0)
		c.draw_string(Palette.font_hand, Vector2(266, 27), need, HORIZONTAL_ALIGNMENT_LEFT, 200, 21, Color(nb.PENCIL, 0.75)))
	return c

## A little pressed sprig: a stem with leaves and a lilac-blue head.
static func _sprig(ci: CanvasItem, c: Vector2) -> void:
	ci.draw_line(c + Vector2(-7, 10), c + Vector2(5, -6), Color("#6f8a5a"), 2.0, true)
	for k in 3:
		var p := c + Vector2(-5 + k * 4, 7 - k * 5)
		ci.draw_circle(p + Vector2(-3, 0), 2.4, Color("#8fa58a"))
	for a in 5:
		var d := Vector2(cos(TAU * a / 5.0), sin(TAU * a / 5.0)) * 3.6
		ci.draw_circle(c + Vector2(6, -8) + d, 2.6, Color("#7d7fb8"))
	ci.draw_circle(c + Vector2(6, -8), 1.8, Color("#e8c24a"))

## The last few things that moved the friendship, newest first: "day 23 · shopped at Second Chances"
## with a + or a -; a run of the same thing reads as one line ("days 19-22 · 4 chats").
static func _lately(nb, hist: Array) -> Control:
	var groups: Array = []
	for i in range(hist.size() - 1, -1, -1):
		var h: Dictionary = hist[i]
		var lbl := FR.why_label(h)
		var up := int(h.get("n", 0)) > 0
		if not groups.is_empty() and groups[-1].lbl == lbl and groups[-1].up == up:
			groups[-1].n += 1
			groups[-1].d0 = int(h.get("d", 0))
		else:
			groups.append({"lbl": lbl, "up": up, "n": 1, "d0": int(h.get("d", 0)), "d1": int(h.get("d", 0))})
	var show := mini(groups.size(), 4)
	var c := Control.new()
	c.custom_minimum_size = Vector2(470, show * 32.0 + 8.0)
	c.draw.connect(func():
		for j in show:
			var g: Dictionary = groups[j]
			var y := 26.0 + j * 32.0
			var dtxt := ("day %d" % g.d1) if g.d0 == g.d1 else ("days %d-%d" % [g.d0, g.d1])
			var what: String = g.lbl
			if g.n > 1:
				what = ("%d chats" % g.n) if g.lbl == "a chat" else "%s (x%d)" % [g.lbl, g.n]
			c.draw_string(Palette.font_hand, Vector2(14, y), dtxt, HORIZONTAL_ALIGNMENT_LEFT, 110, 23, nb.PENCIL)
			c.draw_string(Palette.font_hand, Vector2(126, y), what, HORIZONTAL_ALIGNMENT_LEFT, 300, 23, Palette.INK)
			c.draw_string(Palette.font_hand, Vector2(436, y + 1), "+" if g.up else "-", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Palette.MONEY if g.up else Palette.DANGER)
			c.draw_line(Vector2(10, y + 6), Vector2(456, y + 6), Color(nb.PENCIL, 0.16), 1.0))
	return c
