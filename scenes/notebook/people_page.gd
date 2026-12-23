extends RefCounted
## Rework step 12: the notebook's People tab (one page per main friend; data/people.json via
## autoload/friendship.gd).
##   Left page:  the friends, each with a cameo, their tier in red pen and the brass-button marks.
##   Right page: the selected friend: a cameo on a mount, name and role, the marks (five brass buttons sewn
##               on in red thread, a needle and thread running on toward the next), "Where to find them"
##               (rw13: written from their weekly schedule, evenings too),
##               "About" (the player's handwriting, filling in tier by tier and as the story allows),
##               "Likes" and "Things they've mentioned" (hint lines heard in chats; blanks for the ones still
##               to come: "(keep chatting)", "(once we're friends)", or "(in time)" while the story hasn't
##               got there), "Story" (rw15, under About: their provenance chapters: the ones told, the next one by title
##               once you're close enough, with where to find them or what it waits on), "Gifts" (rw14:
##               set aside for them, given, not for them) and
##               "Lately" (one line a day, story scenes by name, chat-only days folded).
##   A friend not met yet: a faded cameo, "not met yet" and a wax seal; their page stays sealed.
##   PeoplePage.left(nb, root) / PeoplePage.right(nb, root)   (nb = the notebook, for its pen helpers)
## The selection is nb.sel_person (Router param "person").

const FR := preload("res://autoload/friendship.gd")
const PA := preload("res://scenes/notebook/people_art.gd")
const GF := preload("res://autoload/gifts.gd")
const SetAside := preload("res://scenes/hub/set_aside.gd")
const CH := preload("res://autoload/chapters.gd")
const FV := preload("res://autoload/favours.gd")
const RegularsPage := preload("res://scenes/notebook/regulars_page.gd")
const VB := preload("res://scenes/hub/vivian_booth.gd")

## The People tab's selectable keys: the friends, then (rw18) the regulars on first-name terms ("reg:<cid>").
static func ids() -> Array:
	return FR.friends() + RegularsPage.keys()

static func left(nb, root: Control) -> void:
	nb._header(root, "People", "friends around town · tap one")
	var list := ids()
	if nb.sel_person == "" or not list.has(nb.sel_person):
		nb.sel_person = str(list[0]) if not list.is_empty() else ""
	nb._left_scroll = nb._scroller(root, Rect2(24, 106, 480, 514))
	for npc in FR.friends():
		nb._left_scroll.add_row(_row(nb, str(npc)), nb.select_person.bind(str(npc)))
	# rw18: the regulars who are becoming friends, in a section of their own
	RegularsPage.left_rows(nb, nb._left_scroll)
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
	if not met:
		var seal := Control.new()
		seal.position = Vector2(300, 22)
		seal.size = Vector2(60, 56)
		seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seal.draw.connect(func(): _seal(seal, Vector2(28, 28)))
		r.add_child(seal)
	if met:
		var marks := Control.new()
		marks.position = Vector2(270, 30)
		marks.size = Vector2(176, 40)
		marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marks.draw.connect(func(): PA.draw_buttons(marks, Vector2(16, 18), t, prog, 10.0, 36.0))
		r.add_child(marks)
	if met and CH.status(npc) == "ready":
		# rw15: their next chapter is ready: a red-pen note and a little letter
		var nl: Label = nb._hand("something's on %s mind" % CH.pron(npc), 20, nb.RED_PEN)
		nl.position = Vector2(268, 2)
		r.add_child(nl)
	elif FR.pending_tierup(npc) > -9:
		# a tier-up line is waiting for the next visit: a small red-pen note
		var nl: Label = nb._hand("has something to say", 20, nb.RED_PEN)
		nl.position = Vector2(286, 2)
		r.add_child(nl)
	return r

static func right(nb, root: Control) -> void:
	nb._right_scroll = null
	var npc: String = nb.sel_person
	if RegularsPage.is_key(npc):
		RegularsPage.right(nb, root, RegularsPage.cid_of(npc))
		return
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
	# --- story (rw15 round 2): first, once it has begun or is waiting for you (it's what the friendship
	# opens, and a chapter's toast sends you here); before that, a quiet line under About
	var story_top := CH.has_arc(npc) and (CH.told(npc) > 0 or CH.status(npc) in ["ready", "waiting"])
	if story_top:
		_story(nb, sc, npc)
	# --- rw17: what they'll do for you (their favour), near the top once it's begun -------------------
	var fav_top := FV.told(npc) > 0 or FV.pending(npc) > 0
	if fav_top:
		_favours(nb, sc, npc)
	# --- where to find them ----------------------------------------------------------------------
	sc.add_row(nb._section("Where to find them"))
	# rw13: written from their week: each spot and its days, "time to sit" where they've an hour for you,
	# evenings last (a moon); somewhere you can't drop in reads in pencil; where they are right now is ticked
	var now_place := str(FR.spot_now(npc).get("place", ""))
	for w in FR.where_lines(npc):
		var txt := str(w.place) + ("  ·  " + str(w.days) if str(w.days) != "" else "")
		if bool(w.visit) and not bool(w.eve) and t >= 0:
			txt += "  ·  time to sit"
		if not bool(w.eve) and str(w.place) == now_place:
			txt += "  (there now)"
		var col: Color = nb.PENCIL if bool(w.away) else Palette.INK
		sc.add_row(_bullet(nb, txt, col, Palette.NIGHT if bool(w.eve) else (Palette.PLUM if bool(w.visit) else nb.BLUE_PEN)))
	# --- about -----------------------------------------------------------------------------------
	sc.add_row(nb._section("About"))
	for b in FR.bio(npc):
		sc.add_row(_bullet(nb, str(b), Color("#3f3328"), Color(nb.PENCIL, 0.8)))
	# rw14: what a story piece you gave them left behind (a lasting line, in teal ink)
	for k in GF.keeps_lines(npc):
		sc.add_row(_bullet(nb, str(k), Palette.TEAL.darkened(0.3), Palette.TEAL))
	# rw15: what their story left behind (a lasting line, in plum ink)
	for k in CH.bio_lines(npc):
		sc.add_row(_bullet(nb, str(k), Palette.PLUM.darkened(0.25), Palette.PLUM))
	# rw18 round 2: Vivian's stall, in pencil, from her chapter 3 until she takes it (what it still waits on)
	if npc == "vivian" and VB.hint() != "":
		sc.add_row(_bullet(nb, VB.hint(), nb.PENCIL, Color(nb.PENCIL, 0.7)))
	if FR.bio_more(npc) > 0:
		var ml := Control.new()
		ml.custom_minimum_size = Vector2(470, 34)
		# a line we're close enough for but the story hasn't reached yet reads "in time"
		var waiting := false
		for b in FR.def(npc).get("bio", []):
			if int(b.get("tier", 0)) <= maxi(t, 0) and not FR.gate_open(b.get("flag", null)):
				waiting = true
		var mt: Label = nb._hand("(more to learn, in time)" if waiting else "(more to learn as we get closer)", 22, nb.PENCIL)
		mt.position = Vector2(30, 2)
		ml.add_child(mt)
		sc.add_row(ml)
	# --- story (rw15): under About until it begins ---------------------------------------------------
	if not story_top:
		_story(nb, sc, npc)
	# --- rw17: what friendship with them will bring, in pencil, until it's begun ------------------------
	if not fav_top:
		_favours(nb, sc, npc)
	# --- likes / things they've mentioned ----------------------------------------------------------
	sc.add_row(nb._section("Likes"))
	for h in FR.hints(npc, "likes"):
		sc.add_row(_hint_row(nb, npc, h))
	sc.add_row(nb._section("Things they've mentioned"))
	for h in FR.hints(npc, "mentions"):
		sc.add_row(_hint_row(nb, npc, h))
	# --- gifts (rw14) -------------------------------------------------------------------------------
	_gifts(nb, sc, npc, t)
	# --- lately ------------------------------------------------------------------------------------
	var hist: Array = FR.history(npc)
	if not hist.is_empty():
		sc.add_row(nb._section("Lately"))
		sc.add_row(_lately(nb, hist))
	sc.add_spacer(24)

## rw17: "What they'll do for you": their favour by name, each level they've offered in ink (paused in
## pencil while the friendship's slipped below it, with their line about it), one they've still to offer
## in red pen ("next time you see her"), the next level up in pencil with the tier it needs; where you'll
## meet it in play (blue pen); and the favour's own state: June's requests and the button to ask her, Ike's
## piece at the till, Benny's page, Vivian's looks left, Marisol's next preview day, Gus's tip.
static func _favours(nb, sc, npc: String) -> void:
	if not FV.has_favour(npc):
		return
	sc.add_row(nb._section("What %s'll do for you" % SetAside.pronoun(npc)))
	var nm := FV.fav_name(npc)
	sc.add_row(nb._wrap_hand("\"%s\"" % nm, 450, 26, Palette.PLUM.darkened(0.2) if FV.level(npc) > 0 else nb.PENCIL))
	for r in FV.page_rows(npc):
		var lvl := int(r.lvl)
		var t := str(r.t)
		match str(r.state):
			"on":
				sc.add_row(_bullet(nb, t, Palette.INK, Palette.BRASS_DARK))
			"paused":
				sc.add_row(_bullet(nb, t + "  (on hold)", nb.PENCIL, Color(nb.PENCIL, 0.6)))
			"offer":
				sc.add_row(_bullet(nb, "%s · %s has a favour to offer: next time you see %s." % [t, FR.name_of(npc), SetAside._obj(npc)], nb.RED_PEN, nb.RED_PEN))
			"next":
				var need: String = ["", "once we're friendly", "once we're friends", "once we're close", "once we're kindred spirits"][clampi(FV.tier_for(npc, lvl), 1, 4)]
				sc.add_row(_bullet(nb, "(%s) %s" % [need, t], nb.PENCIL, Color(nb.PENCIL, 0.5)))
	# a Close friend or Kindred spirit sends people to your booth (FR.send_factor; Monti 2026-12-19)
	var snd := FR.send_line(npc)
	if snd != "":
		sc.add_row(_bullet(nb, snd, Palette.INK, Palette.BRASS_DARK))
	elif FR.tier(npc) >= 0:
		sc.add_row(_bullet(nb, "(once we're close) Sends people to your booth", nb.PENCIL, Color(nb.PENCIL, 0.5)))
	if FV.paused(npc):
		sc.add_row(nb._wrap_hand(str(FV.def(npc).get("paused", "")), 450, 22, nb.PENCIL))
	if FV.level(npc) <= 0:
		return
	sc.add_row(nb._wrap_hand(str(FV.def(npc).get("where", "")), 450, 22, nb.BLUE_PEN))
	for ln in _favour_state(npc):
		sc.add_row(_bullet(nb, str(ln), Color("#34527a"), nb.BLUE_PEN))
	if npc == "june" and FV.june_free() > 0:
		var b := BrassButton.make("Ask June to find something", "plum", 440, 64)
		b.icon_name = "search"
		b.font_size = 19
		sc.add_row(b, func():
			if await load("res://scenes/hub/favour_ui.gd").june_request():
				nb.select_person(npc))

## The favour's own state, a line or two in blue pen.
static func _favour_state(npc: String) -> Array:
	var out: Array = []
	match npc:
		"june":
			for q in FV.june_reqs():
				var nm := str(ItemDB.get_def(str(q.id)).get("name", "piece"))
				match str(q.get("state", "")):
					"looking":
						out.append("Looking for: the %s (she'll ring %s)" % [nm, "tomorrow" if int(q.ready) == GameState.day + 1 else ("today" if int(q.ready) <= GameState.day else Palette.weekday(int(q.ready)))])
					"found":
						out.append("Found: the %s, waiting at Albright's (%s)" % [nm, Palette.money_str(int(q.get("price", 0)))])
		"ike":
			var c := FV.ike_waiting()
			var cc: Dictionary = FV.ike_call(false)
			if str(cc.get("state", "")) == "sent":
				out.append("Coming round tonight: the %s (paid)" % str(ItemDB.get_def(str(cc.inst.id)).get("name", "piece")))
			if not c.is_empty():
				out.append("At the till for you: the %s (%s)" % [str(ItemDB.get_def(str(c.inst.id)).get("name", "piece")), Palette.money_str(int(c.price))])
		"benny":
			var xs: Array = FV.crossed()
			out.append("On his page: %s" % (", ".join(xs.map(func(u): return str(ItemDB.get_def(str(GameState.get_item(str(u)).get("id", ""))).get("name", "")))) if not xs.is_empty() else "nothing yet (%d free)" % FV.benny_slots()))
		"vivian":
			out.append("This week: %d more look%s" % [FV.viv_left(), "" if FV.viv_left() == 1 else "s"])
		"dot":
			var de: Dictionary = FV._e("dot")
			var wk_s := int(de.get("s_week", 0)) if int(de.get("s_wk", -1)) == FV._week() else 0
			out.append("Her cut: %d%% (it'd be %d%%). Kept you %s this week, %s all told." % [FV.dot_pct(), FV.dot_pct(0), Palette.money_str(wk_s), Palette.money_str(int(GameState.stats.get("dot_saved", 0)))])
		"marisol":
			# (today only if it can still happen today: time enough, not a big story day, not done already)
			for i in 8:
				if (i == 0 and not FV.preview_today().is_empty()) or (i > 0 and FV.preview_on(GameState.day + i)):
					out.append("Next preview day: %s" % ("today" if i == 0 else ("tomorrow" if i == 1 else Palette.weekday(GameState.day + i))))
					break
		"gus":
			var e: Dictionary = FV.ent("gus")
			if int(e.get("tip_day", -1)) == GameState.day:
				var tp: Dictionary = e.get("tip", {})
				var lbs: Array = tp.get("labels", []) if typeof(tp.get("labels", [])) == TYPE_ARRAY else []
				out.append("Today's word: %s" % ("nothing hiding" if int(tp.get("i", -1)) < 0 else ("Unit %s or Unit %s, one of the two" % [str(lbs[0]), str(lbs[1])] if lbs.size() == 2 else "Unit " + str(tp.get("label", "")))))
			elif FV.level("gus") == 1 and int(e.get("tip_wk", -1)) == FV._week():
				out.append("This week's word is said; another next week.")
	return out

## rw15: "Story": their provenance chapters (CH.story_rows): each one told, numbered, with its title and
## what happened (by the choices made); the next one by title once it's close (red pen and a little letter
## when it's ready: "Something's on Ike's mind" and where to find him; pencil while it waits on a few days
## or an object to mend); "(more to his story, once we're closer)" before that; a closing line once told.
static func _story(nb, sc, npc: String) -> void:
	if not CH.has_arc(npc):
		return
	sc.add_row(nb._section("Story"))
	var rows := CH.story_rows(npc)
	for r in rows:
		sc.add_row(_story_row(nb, r))
	if CH.finished(npc):
		sc.add_row(nb._wrap_hand("(%s story, told: \"%s\")" % [CH.pron(npc), str(CH.arc(npc).get("arc", ""))], 450, 21, nb.PENCIL))

static func _story_row(nb, r: Dictionary) -> Control:
	var st := str(r.state)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(30, 36)
	ic.draw.connect(func():
		if st == "done":
			# a numbered ink circle
			ic.draw_circle(Vector2(15, 18), 11, Color(Palette.PLUM, 0.16))
			ic.draw_arc(Vector2(15, 18), 11, 0, TAU, 20, Palette.PLUM, 1.6, true)
			ic.draw_string(Palette.font_ui_black, Vector2(4, 24), str(r.n), HORIZONTAL_ALIGNMENT_CENTER, 22, 16, Palette.PLUM)
		elif st == "ready":
			_letter(ic, Vector2(15, 18), nb.RED_PEN)
		else:
			ic.draw_string(Palette.font_hand, Vector2(8, 26), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, nb.PENCIL))
	hb.add_child(ic)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	if str(r.title) != "":
		var tcol: Color = Palette.PLUM.darkened(0.2) if st == "done" else (nb.RED_PEN if st == "ready" else nb.PENCIL)
		col.add_child(nb._wrap_hand(("%d · %s" % [int(r.n), str(r.title)]), 428, 26, tcol))
	var bcol: Color = Palette.INK if st == "done" else (nb.RED_PEN if st == "ready" else nb.PENCIL)
	col.add_child(nb._wrap_hand(str(r.text), 428, 22 if st != "done" else 23, bcol))
	hb.add_child(col)
	return hb

## A little folded letter (a chapter waiting).
static func _letter(ci: CanvasItem, c: Vector2, col: Color) -> void:
	var r := Rect2(c - Vector2(12, 8), Vector2(24, 17))
	ci.draw_rect(r, Palette.PAPER_LIGHT)
	ci.draw_rect(r, col, false, 1.8)
	ci.draw_polyline(PackedVector2Array([r.position, c + Vector2(0, 2), Vector2(r.end.x, r.position.y)]), col, 1.8, true)
	ci.draw_circle(c + Vector2(0, 3), 3.2, col)

## rw14: "Gifts": a piece set aside for them (tap it to put it back in stock), what you've given them,
## newest first ("Gave: ... · loved it (I knew she'd like it)", a repeat marked), and the things you've
## learned aren't for them.
static func _gifts(nb, sc, npc: String, t: int) -> void:
	sc.add_row(nb._section("Gifts"))
	var waiting: Array = GF.asides(npc)
	for it in waiting:
		var nm := str(ItemDB.get_def(str(it.id)).get("name", "piece"))
		var row := _bullet(nb, "Set aside for %s: %s  (tap to put it back in stock)" % [SetAside._obj(npc), nm], Palette.PLUM.darkened(0.2), Palette.PLUM)
		row.custom_minimum_size.y = 64
		var uid := str(it.uid)
		sc.add_row(row, func():
			if await ConfirmDialog.ask("Back in stock?", "Put the [b]%s[/b] back in stock? It can go on a shelf again." % nm, "Back in stock", "Keep it aside"):
				GF.unset(uid)
				nb.select_person(npc))
	var given: Array = GF.gifts(npc)
	var lines: Array = []
	for i in range(given.size() - 1, -1, -1):
		var g: Dictionary = given[i]
		var txt := GF.gift_line(g, npc)
		if bool(g.get("repeat", false)):
			txt += " (another one)"
		lines.append(txt)
	for txt in lines.slice(0, 6):
		sc.add_row(_bullet(nb, txt, Palette.INK, Palette.TEAL))
	if lines.size() > 6:
		sc.add_row(nb._wrap_hand("(and %d more before that)" % (lines.size() - 6), 450, 21, nb.PENCIL))
	for dl in GF.known_dislikes(npc):
		sc.add_row(_bullet(nb, "Not for %s: %s" % [SetAside._obj(npc), str(dl)], Color("#7a4a3a"), Palette.DANGER))
	var fond := GF.known_fond(npc)
	if not fond.is_empty():
		sc.add_row(_bullet(nb, "Seemed pleased with: %s" % ", ".join(fond).to_lower(), Color("#34527a"), nb.BLUE_PEN))
	if waiting.is_empty() and given.is_empty():
		sc.add_row(nb._wrap_hand("(nothing yet. Tap a piece in your booth and \"Set aside…\" to keep it back for %s.)" % SetAside._obj(npc), 450, 21, nb.PENCIL))
	elif t >= 0:
		sc.add_row(nb._wrap_hand("(one gift a week counts; the very thing %s loves counts most, and a fine one more)" % SetAside.pronoun(npc), 450, 21, nb.PENCIL))

static func _top(nb, npc: String, met: bool, t: int) -> Control:
	var top := Control.new()
	top.custom_minimum_size = Vector2(470, 262)
	var prog := FR.progress(npc)
	var nxt := FR.next_at(npc)
	# rw22: how far the tier, its buttons and the "next" line sit lower when the name / role column wraps
	# long (Gus's at 1280 ran into his tier); set once the column has its size
	var drop := {"y": 0.0}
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
			PA.draw_buttons(top, Vector2(232, 206 + float(drop.y)), t, prog, 13.0, 40.0))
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
			nt = "rivals, for now" if FR.def(npc).has("rival_name") else "on the outs, for now"
		elif nxt > 0:
			nt = "next: " + FR.tier_name(npc, t + 1)
		else:
			nt = "as close as it gets"
		var nl: Label = nb._hand(nt, 21, nb.PENCIL)
		nl.position = Vector2(218, 230)
		top.add_child(nl)
		col.resized.connect(func():
			var dy := maxf(0.0, col.position.y + col.size.y + 2.0 - tl.position.y + float(drop.y))
			if absf(dy - float(drop.y)) < 0.5:
				return
			drop.y = dy
			tl.position.y = 148.0 + dy
			nl.position.y = 230.0 + dy
			top.custom_minimum_size.y = 262.0 + dy
			top.queue_redraw())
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
	elif not bool(h.get("open", true)):
		# the story hasn't got there yet
		need = "(in time)"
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

## A wax seal on a page not opened yet (a friend not met).
static func _seal(ci: CanvasItem, c: Vector2) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		pts.append(c + Vector2(cos(a), sin(a)) * (20.0 + (3.0 if i % 2 == 0 else 0.0)))
	ci.draw_colored_polygon(PA._shift(pts, Vector2(2, 3)), Color(0, 0, 0, 0.2))
	ci.draw_colored_polygon(pts, Color("#9c2f2f"))
	ci.draw_circle(c, 14, Color("#b23a36"))
	ci.draw_arc(c, 14, 0, TAU, 24, Color("#7a2222"), 1.6, true)
	ci.draw_string(Palette.font_ui_black, c + Vector2(-8, 7), "?", HORIZONTAL_ALIGNMENT_CENTER, 16, 18, Color("#f3d9c8"))

## The last few days that moved the friendship, newest first, one line a day: "day 23 · a chat, a good
## buy at Albright's  +", story scenes by name (people.json "scenes"). Runs of days with only chats read as
## one line ("days 19-22 · 4 chats").
static func _lately(nb, hist: Array) -> Control:
	var days: Array = []   # [{d, whats: [label...], chats, n}]
	for i in range(hist.size() - 1, -1, -1):
		var h: Dictionary = hist[i]
		var d := int(h.get("d", 0))
		if days.is_empty() or int(days[-1].d) != d:
			days.append({"d": d, "whats": [], "chats": 0, "n": 0})
		var g: Dictionary = days[-1]
		g.n = int(g.n) + int(h.get("n", 0))
		var lbl := FR.why_label(h)
		if lbl == "a chat":
			g.chats = int(g.chats) + 1
		elif not (g.whats as Array).has(lbl):
			(g.whats as Array).append(lbl)
	# fold runs of chat-only days
	var rows: Array = []
	for g in days:
		var only_chat: bool = (g.whats as Array).is_empty()
		if only_chat and not rows.is_empty() and bool(rows[-1].only_chat):
			rows[-1].d0 = int(g.d)
			rows[-1].chats = int(rows[-1].chats) + int(g.chats)
			rows[-1].n = int(rows[-1].n) + int(g.n)
			continue
		rows.append({"d0": int(g.d), "d1": int(g.d), "whats": g.whats, "chats": int(g.chats), "n": int(g.n), "only_chat": only_chat})
	var show := mini(rows.size(), 5)
	var texts: Array = []
	for j in show:
		var g: Dictionary = rows[j]
		var parts: Array = (g.whats as Array).duplicate()
		if int(g.chats) > 0:
			parts.append("a chat" if int(g.chats) == 1 else "%d chats" % int(g.chats))
		texts.append(", ".join(parts))
	var c := Control.new()
	var ys: Array = []
	var y := 4.0
	for j in show:
		var lines := ceili(Palette.font_hand.get_string_size(str(texts[j]), HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x / 300.0)
		ys.append(y)
		y += 32.0 * maxi(1, lines)
	c.custom_minimum_size = Vector2(470, y + 6.0)
	c.draw.connect(func():
		for j in show:
			var g: Dictionary = rows[j]
			var yy: float = ys[j] + 22.0
			var dtxt := ("day %d" % g.d1) if g.d0 == g.d1 else ("days %d-%d" % [g.d0, g.d1])
			var n := int(g.n)
			c.draw_string(Palette.font_hand, Vector2(14, yy), dtxt, HORIZONTAL_ALIGNMENT_LEFT, 110, 23, nb.PENCIL)
			c.draw_multiline_string(Palette.font_hand, Vector2(126, yy), str(texts[j]), HORIZONTAL_ALIGNMENT_LEFT, 300, 23, -1, Palette.INK)
			var mark := "+" if n > 0 else ("-" if n < 0 else "·")
			c.draw_string(Palette.font_hand, Vector2(436, yy + 1), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Palette.ink(Palette.MONEY) if n > 0 else (Palette.ink(Palette.DANGER) if n < 0 else nb.PENCIL))
			var next_y: float = (ys[j + 1] if j + 1 < show else c.custom_minimum_size.y - 6.0)
			c.draw_line(Vector2(10, next_y - 4), Vector2(456, next_y - 4), Color(nb.PENCIL, 0.16), 1.0))
	return c
