extends PModal
## Perk tree (P8): "Rosalind's Trade Manual". Two tabs (Skills / Specialties), branches as columns of
## brass medallions joined by their prerequisites, and a detail card with the Learn button.
## Points come from reputation milestones, sales milestones and story beats (GameState.perk_points()).

const BOARD := Vector2(760, 500)

var tab := "skills"
var sel := ""
var _board: Control
var _detail: VBoxContainer
var _points_l: RichTextLabel
var _tab_btns := {}
var _nodes := {}
var _t := 0.0

static func present(start_tab: String = "skills") -> void:
	var m = load("res://scenes/office/perk_tree.gd").new()
	m.tab = start_tab
	PModal.root_add(m)
	await m.closed

class _Node extends FaceButton:
	var pid := ""
	var tree_ref
	var label_w := 104.0
	func _draw_face(f: Control, r: Rect2, state: String) -> void:
		var p: Dictionary = GameState.perk_def(pid)
		var br: Dictionary = tree_ref._branch(str(p.get("branch", "")))
		var col := Color(str(br.get("color", "#8a5a3b")))
		var owned := GameState.has_perk(pid)
		var avail := GameState.can_buy_perk(pid)
		var locked := not owned and not avail
		var c := Vector2(r.size.x * 0.5, 40 + (2.0 if state == "pressed" else 0.0))
		var rad := 34.0
		if tree_ref.sel == pid:
			f.draw_circle(c, rad + 12, Color(Palette.GLOW, 0.55))
		if avail:
			var ph: float = fmod(tree_ref._t * 0.8, 1.0)
			f.draw_arc(c, rad + 4 + ph * 12, 0, TAU, 40, Color(col, 0.7 * (1.0 - ph)), 3.0, true)
		f.draw_circle(c + Vector2(0, 4), rad + 2, Color(Palette.INK, 0.28))
		f.draw_circle(c, rad + 2, Palette.INK)
		f.draw_circle(c, rad, Palette.BRASS_DARK if not locked else Color("#857a66"))
		f.draw_circle(c - Vector2(0, 1.5), rad - 1.5, Palette.BRASS if not locked else Color("#b3a68e"))
		f.draw_circle(c, rad - 6.5, Color(Palette.INK, 0.5))
		var face := col if owned else (col.lerp(Palette.PAPER, 0.55) if avail else Color("#cfc5b4"))
		f.draw_circle(c, rad - 7.5, face)
		f.draw_arc(c, rad - 10, PI * 1.15, PI * 1.85, 24, Color(1, 1, 1, 0.2), 4.0, true)
		var glyph := str(br.get("icon", "star"))
		HubGlyphs.draw(f, glyph, c, rad * 0.95, Palette.PAPER if owned else (col.darkened(0.3) if avail else Color("#8f8576")))
		if owned:
			var bc := c + Vector2(rad * 0.72, rad * 0.62)
			f.draw_circle(bc, 11, Palette.INK)
			f.draw_circle(bc, 9.5, Palette.MONEY)
			PIcons.draw(f, "check", bc, 13, Palette.PAPER)
		elif locked:
			var bc := c + Vector2(rad * 0.72, rad * 0.62)
			f.draw_circle(bc, 11, Palette.INK)
			f.draw_circle(bc, 9.5, Color("#9c8f82") if int(p.get("chapter", 0)) <= GameState.story_chapter() else Palette.PLUM)
			f.draw_rect(Rect2(bc + Vector2(-5, -1), Vector2(10, 7)), Palette.PAPER)
			f.draw_arc(bc + Vector2(0, -2), 3.5, PI, TAU, 8, Palette.PAPER, 2.0, true)
		else:
			var cost := int(p.get("cost", 1))
			var bc := c + Vector2(rad * 0.72, rad * 0.62)
			f.draw_circle(bc, 12, Palette.INK)
			f.draw_circle(bc, 10.5, Palette.ROSE)
			var ts := str(cost)
			var tw := Palette.font_ui_black.get_string_size(ts, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			f.draw_string(Palette.font_ui_black, bc + Vector2(-tw * 0.5, 5), ts, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER)
		# name
		var nm := str(p.get("name", pid))
		var fnt: Font = Palette.font_ui_black
		var fs := 16
		var words := nm.split(" ")
		var lines: Array = []
		var cur := ""
		for w in words:
			var t := w if cur == "" else cur + " " + w
			if fnt.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > label_w and cur != "":
				lines.append(cur)
				cur = w
			else:
				cur = t
		lines.append(cur)
		var y := 94.0
		for ln in lines:
			var lw := fnt.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			f.draw_string(fnt, Vector2((r.size.x - lw) * 0.5, y), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.INK if not locked else Palette.INK_SOFT)
			y += 19

func _build() -> void:
	panel_size = Vector2(1200, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 26
	body.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	body.add_child(head)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", -4)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tv)
	tv.add_child(Palette.label("Rosalind's Trade Manual", Palette.font_title_bold, 32, Palette.INK))
	_points_l = para("", 17, 600)
	tv.add_child(_points_l)
	for t in [["skills", "Skills"], ["specialties", "Specialties"]]:
		var b := BrassButton.make(t[1], "paper", 170, 64)
		b.toggle_mode = false
		var key: String = t[0]
		b.pressed.connect(func(): _set_tab(key))
		head.add_child(b)
		_tab_btns[key] = b
	var close_b := IconButton.make("close", "", 52)
	close_b.custom_minimum_size = Vector2(72, 66)
	close_b.pressed.connect(func(): close(null))
	head.add_child(close_b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	body.add_child(row)
	_board = Control.new()
	_board.custom_minimum_size = BOARD
	_board.draw.connect(_draw_board)
	row.add_child(_board)
	var det := PanelContainer.new()
	var sb := Palette.sb_flat(Color(Palette.PAPER_DARK, 0.6), Color(Palette.INK, 0.3), 2, 14)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	det.add_theme_stylebox_override("panel", sb)
	det.custom_minimum_size = Vector2(370, BOARD.y)
	row.add_child(det)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 10)
	det.add_child(_detail)
	_set_tab(tab)

func _process(d: float) -> void:
	_t = PatinaSettings.loop_time(_t + d)
	for k in _nodes:
		_nodes[k]._face.queue_redraw()

func _branch(id: String) -> Dictionary:
	for b in GameState.perk_branches():
		if str(b.id) == id:
			return b
	return {}

var _toast = null

## The "Learned X" slip belongs to this page: it goes when you turn the page or close the manual.
func _clear_toast() -> void:
	if _toast != null and is_instance_valid(_toast):
		_toast.dismiss()
	_toast = null

func close(result: Variant = null) -> void:
	_clear_toast()
	super.close(result)

func _set_tab(t: String) -> void:
	_clear_toast()
	tab = t
	for k in _tab_btns:
		_tab_btns[k].variant = "teal" if k == t else "paper"
	for c in _board.get_children():
		c.queue_free()
	_nodes = {}
	var branches: Array = []
	for b in GameState.perk_branches():
		if str(b.get("tab", "")) == t:
			branches.append(b)
	var first := ""
	if t == "skills":
		var colw := BOARD.x / branches.size()
		for i in branches.size():
			var b: Dictionary = branches[i]
			var tiers := {}
			for p in GameState.perk_defs():
				if str(p.branch) == str(b.id):
					var tr := int(p.tier)
					if not tiers.has(tr):
						tiers[tr] = []
					tiers[tr].append(p)
			for tr in tiers:
				var arr: Array = tiers[tr]
				for j in arr.size():
					# siblings sit 110 apart (labels get 104 px each); a lone node gets the column's width
					var x := colw * (i + 0.5) + (j - (arr.size() - 1) * 0.5) * 110.0
					var y := 78.0 + int(tr) * 118.0
					_add_node(str(arr[j].id), Vector2(x, y), 104.0 if arr.size() > 1 else colw - 16.0)
					if first == "":
						first = str(arr[j].id)
	else:
		for i in branches.size():
			var b: Dictionary = branches[i]
			var gx := 20.0 + (i % 3) * (BOARD.x - 40) / 3.0
			var gy := 58.0 + (i / 3) * 214.0
			var j := 0
			for p in GameState.perk_defs():
				if str(p.branch) == str(b.id):
					_add_node(str(p.id), Vector2(gx + 64 + j * 106, gy + 52))
					if first == "":
						first = str(p.id)
					j += 1
	if sel == "" or GameState.perk_def(sel).is_empty() or _branch(str(GameState.perk_def(sel).branch)).get("tab", "") != t:
		sel = first
	_refresh()

func _add_node(id: String, centre: Vector2, label_w := 104.0) -> void:
	var n := _Node.new()
	n.pid = id
	n.tree_ref = self
	n.label_w = label_w
	n.clip_text = true
	var w := maxf(108.0, label_w + 8.0)
	n.size = Vector2(w, 112)
	n.custom_minimum_size = n.size
	n.position = centre - Vector2(w * 0.5, 40)
	n.text = str(GameState.perk_def(id).get("name", id))
	n.hide_text = true
	n.pressed.connect(func(): sel = id; _refresh())
	_board.add_child(n)
	_nodes[id] = n

func _node_c(id: String) -> Vector2:
	var n = _nodes.get(id)
	return n.position + Vector2(n.size.x * 0.5, 40) if n else Vector2.ZERO

## How far below a node's centre its name ends (one or two lines).
func _label_bottom(id: String) -> float:
	var n = _nodes.get(id)
	if n == null:
		return 44.0
	var nm := str(GameState.perk_def(id).get("name", id))
	var two: bool = Palette.font_ui_black.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > float(n.label_w)
	return 80.0 if two else 62.0

func _draw_board() -> void:
	var r := Rect2(Vector2.ZERO, BOARD)
	Palette.draw_round_rect(_board, r, 14, Color("#efe3c8"), Color(Palette.INK, 0.25), 2)
	# faint grid like graph paper
	var x := 20.0
	while x < r.size.x:
		_board.draw_line(Vector2(x, 6), Vector2(x, r.size.y - 6), Color(Palette.TEAL, 0.06), 1.0)
		x += 20.0
	var y := 20.0
	while y < r.size.y:
		_board.draw_line(Vector2(6, y), Vector2(r.size.x - 6, y), Color(Palette.TEAL, 0.06), 1.0)
		y += 20.0
	var branches: Array = []
	for b in GameState.perk_branches():
		if str(b.get("tab", "")) == tab:
			branches.append(b)
	if tab == "skills":
		var colw := BOARD.x / maxf(1, branches.size())
		for i in branches.size():
			var b: Dictionary = branches[i]
			var col := Color(str(b.color))
			var cx := colw * (i + 0.5)
			var nm := str(b.name).to_upper()
			var fw := Palette.font_ui_black.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			Palette.draw_round_rect(_board, Rect2(cx - fw * 0.5 - 12, 12, fw + 24, 26), 13, Color(col, 0.18))
			_board.draw_string(Palette.font_ui_black, Vector2(cx - fw * 0.5, 31), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col.darkened(0.25))
			if i > 0:
				_board.draw_line(Vector2(colw * i, 50), Vector2(colw * i, r.size.y - 16), Color(Palette.INK, 0.1), 1.5)
	else:
		for i in branches.size():
			var b: Dictionary = branches[i]
			var col := Color(str(b.color))
			var gx := 20.0 + (i % 3) * (BOARD.x - 40) / 3.0
			var gy := 18.0 + (i / 3) * 214.0
			var gr := Rect2(gx + 6, gy, (BOARD.x - 40) / 3.0 - 12, 200)
			Palette.draw_round_rect(_board, gr, 12, Color(col, 0.07), Color(col, 0.35), 2)
			_board.draw_string(Palette.font_ui_black, gr.position + Vector2(14, 26), str(b.name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, gr.size.x - 20, ScreenFit.text_size(Palette.font_ui_black, str(b.name).to_upper(), gr.size.x - 20, 16), col.darkened(0.25))
	# prerequisite lines
	for id in _nodes:
		var p := GameState.perk_def(id)
		for req in p.get("requires", []):
			if not _nodes.has(str(req)):
				continue
			var a := _node_c(str(req))
			var b2 := _node_c(id)
			var owned := GameState.has_perk(str(req))
			var col2 := Palette.BRASS_DARK if owned else Color(Palette.INK, 0.25)
			# from under the parent's name to the top of the child's medallion, so no label is crossed
			var p0 := a + Vector2(0, _label_bottom(str(req))) if b2.y > a.y + 20.0 else a + (b2 - a).normalized() * 44
			var d := (b2 - p0).normalized()
			var p1 := b2 - d * 42
			if owned:
				_board.draw_line(p0, p1, Color(Palette.INK, 0.5), 7.0, true)
				_board.draw_line(p0, p1, col2, 4.0, true)
			else:
				_board.draw_dashed_line(p0, p1, col2, 3.0, 8.0)
			# arrow head
			var n := d.orthogonal()
			_board.draw_colored_polygon(PackedVector2Array([p1, p1 - d * 10 + n * 6, p1 - d * 10 - n * 6]), col2)

func _refresh() -> void:
	var pts := GameState.perk_points()
	var nxt: Array = GameState.next_perk_milestones()
	var bits: Array = []
	for m in nxt:
		if m.kind == "rep":
			bits.append("reputation %d (now %d)" % [int(m.at), int(m.now)])
		else:
			bits.append("%s in sales (now %s)" % [Palette.money_str(int(m.at)), Palette.money_str(int(m.now))])
	# rw22: past the season's last milestone, the free-play year brings more (GameState.free_play_perk_points)
	var nxt_t := ("Next point at %s." % " or ".join(bits)) if not bits.is_empty() else ("More points come if you play on after the season." if not bool(GameState.flags.get("free_play", false)) else "Every point there is, earned.")
	_points_l.text = "[b][color=#b84a3a]%d perk point%s[/color][/b] to spend.  %s" % [pts, "" if pts == 1 else "s", nxt_t]
	_board.queue_redraw()
	for k in _nodes:
		_nodes[k]._face.queue_redraw()
	for c in _detail.get_children():
		c.queue_free()
	if sel == "":
		return
	var p := GameState.perk_def(sel)
	var br := _branch(str(p.branch))
	var col := Color(str(br.get("color", "#8a5a3b")))
	var cap := Palette.label(str(br.get("name", "")).to_upper() + "  ·  " + ("TIER %d" % (int(p.tier) + 1)), Palette.font_ui_black, 16, col.darkened(0.2))
	_detail.add_child(cap)
	var nl := Palette.label(str(p.name), Palette.font_title_bold, 30, Palette.INK)
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.custom_minimum_size.x = 330
	_detail.add_child(nl)
	var effects: Array = p.get("effects", [])
	var spec := str(br.get("tab", "")) == "specialties"
	_detail.add_child(para(str(p.desc), 17 if spec else 18, 330))
	if not effects.is_empty():
		_detail.add_child(_effects_box(effects, col))
	if GameState.has_perk(sel) and spec:
		var seen := _seen_line(sel)
		if seen != "":
			var sl := para("[i]%s[/i]" % seen, 16, 330)
			sl.add_theme_color_override("default_color", Palette.MONEY.darkened(0.2))
			_detail.add_child(sl)
	if str(p.get("quote", "")) != "" and (not spec or effects.size() < 4):
		var q := para("[i]" + str(p.quote) + "[/i]", 17, 330)
		q.add_theme_color_override("default_color", Palette.INK_SOFT)
		_detail.add_child(q)
	var reqs: Array = []
	for r in p.get("requires", []):
		reqs.append(str(GameState.perk_def(str(r)).get("name", r)))
	if not reqs.is_empty():
		_detail.add_child(Palette.label("Requires: " + ", ".join(reqs), Palette.font_ui_bold, 16, Palette.INK_SOFT))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(sp)
	var cost := int(p.get("cost", 1))
	if GameState.has_perk(sel):
		var l := Palette.label("Learned", Palette.font_hand, 30, Palette.ink(Palette.MONEY))
		_detail.add_child(l)
	else:
		var why := GameState.perk_block_reason(sel)
		var b := BrassButton.make("Learn  ·  %d pt%s" % [cost, "" if cost == 1 else "s"], "teal", 330, 70)
		b.disabled = why != ""
		b.pressed.connect(_buy)
		_detail.add_child(b)
		if why != "":
			var l := Palette.label(why, Palette.font_hand, 22, Palette.ink(Palette.DANGER))
			_detail.add_child(l)

## "What changes" rows: an icon and a plain sentence for each effect.
func _effects_box(effects: Array, col: Color) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	for e in effects:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var ic := Control.new()
		ic.custom_minimum_size = Vector2(26, 26)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var gname := str(e[0])
		ic.draw.connect(func():
			ic.draw_circle(Vector2(13, 13), 13, Color(col, 0.16))
			HubGlyphs.draw(ic, gname, Vector2(13, 13), 17, col.darkened(0.15)))
		row.add_child(ic)
		var l := Palette.label(str(e[1]), Palette.font_ui_semibold, 16, Palette.INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 296
		row.add_child(l)
		v.add_child(row)
	return v

## What a specialty has done for you so far (shown once it's learned).
func _seen_line(id: String) -> String:
	var p := GameState.perk_def(id)
	var bits: Array = []
	if p.has("reads"):
		var n := 0
		var f := 0
		for it in GameState.inventory:
			var rd = it.get("spec_read", null)
			if typeof(rd) == TYPE_DICTIONARY and str(rd.get("perk", "")) == id:
				n += 1
				if not bool(it.get("authentic", true)):
					f += 1
		if n > 0:
			bits.append("%d piece%s on your shelves read on sight%s" % [n, "" if n == 1 else "s", (", %d fake caught" % f) if f > 0 else ""])
	if p.has("network"):
		var c := GameState.contact_def(str(p.network))
		bits.append("%s takes your calls" % str(c.get("name", "Your contact")))
	if p.has("bench") and int(GameState.stats.get("spec_hours", 0)) > 0:
		bits.append("%s of bench time saved" % ItemDB.duration_label(int(GameState.stats.spec_hours)))
	return ". ".join(bits) + ("." if not bits.is_empty() else "")

func _buy() -> void:
	if GameState.buy_perk(sel):
		PSfx.play("chime", 1.1, -4.0)
		var short := str(GameState.perk_def(sel).get("short", ""))
		if short != "":
			_clear_toast()
			_toast = Toast.show_toast("Learned %s: %s" % [str(GameState.perk_def(sel).get("name", sel)), short], "story", "star", 3.5)
		_refresh()
