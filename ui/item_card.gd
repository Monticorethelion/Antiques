class_name ItemCard
extends PModal
## Modal card that presents one item instance (DESIGN.md §2.2): art pops in, name, era/maker,
## rarity, condition & dirt meters, appraisal estimate, provenance and optional price tag.
##   var choice: String = await ItemCard.present(inst, {"actions": ["List it", "Keep"]})
## Returns the chosen action text, or "" when closed. Options:
##   actions: Array[String]  (first one is the highlighted primary)  — default: ["Close"]
##   def: Dictionary          override/extra catalogue fields (name, category, era, maker, rarity)
##   title: String            small caption above the name, e.g. "New find!"
##   show_price: bool         show the hanging price tag when inst.ask_price > 0 (default true)
##   reveal_estimate: bool    show the estimate even if not appraised (default false)

var inst: Dictionary = {}
var opts: Dictionary = {}
var _art_holder: Control

static func present(instance: Dictionary, options: Dictionary = {}) -> String:
	PSfx.play("pop", 1.0, -3.0)
	var c := ItemCard.new()
	c.inst = instance
	c.opts = options
	c.dismiss_result = ""
	PModal.root_add(c)
	var r = await c.closed
	return str(r) if r != null else ""

func _def() -> Dictionary:
	var d: Dictionary = {}
	var id := str(inst.get("id", ""))
	if id != "" and ItemDB.has_method("get_def"):
		d = ItemDB.get_def(id).duplicate()
	for k in opts.get("def", {}):
		d[k] = opts.def[k]
	return d

func _build() -> void:
	panel_size = Vector2(900, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 30
	var d := _def()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	body.add_child(row)

	# --- art -----------------------------------------------------------------
	var frame := PaperPanel.new()
	frame.paper_color = Palette.PAPER_LIGHT
	frame.custom_minimum_size = Vector2(330, 330)
	frame.padding = 18
	frame.tape = true
	frame.rotation = -0.025
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(frame)
	_art_holder = Control.new()
	_art_holder.custom_minimum_size = Vector2(294, 294)
	_art_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_art_holder)
	var tex: Texture2D = null
	var id := str(inst.get("id", ""))
	if id != "":
		tex = ItemDB.art(id)
	if opts.has("texture"):
		tex = opts.texture
	var art_node: Control
	if tex:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art_node = tr
	else:
		art_node = Control.new()
		art_node.draw.connect(_draw_placeholder.bind(art_node, str(d.get("category", ""))))
	art_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	art_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_holder.add_child(art_node)
	# soft floor shadow under the item
	_art_holder.draw.connect(func():
		var c := Vector2(_art_holder.size.x * 0.5, _art_holder.size.y - 14)
		for i in 6:
			_art_holder.draw_set_transform(c, 0, Vector2(1.0, 0.22))
			_art_holder.draw_circle(Vector2.ZERO, 120 - i * 16, Color(Palette.INK, 0.035))
		_art_holder.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE))

	# --- details ---------------------------------------------------------------
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.custom_minimum_size = Vector2(480, 0)
	row.add_child(col)
	if opts.get("title", "") != "":
		var cap := Palette.label(str(opts.title).to_upper(), Palette.font_ui_black, 16, Palette.ink(Palette.ROSE))
		col.add_child(cap)
	var name_l := Palette.label(str(d.get("name", id.capitalize() if id != "" else "Mystery item")), Palette.font_title_bold, 34, Palette.INK)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.custom_minimum_size.x = 470
	col.add_child(name_l)
	var bits: Array = []
	for k in ["category", "era", "maker"]:
		var v := str(d.get(k, ""))
		if v != "":
			bits.append(Palette.category_name(v) if k == "category" else v)
	var sub := Palette.label("  ·  ".join(bits), Palette.font_ui_semibold, 17, Palette.INK_SOFT)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size.x = 470
	col.add_child(sub)
	var rarity := int(d.get("rarity", 0))
	if rarity > 0:
		var stars := Control.new()
		stars.custom_minimum_size = Vector2(200, 26)
		stars.draw.connect(func():
			for i in 5:
				PIcons.draw(stars, "star", Vector2(12 + i * 28, 13), 24, Palette.BRASS if i < rarity else Color(Palette.INK, 0.15))
			stars.draw_string(Palette.font_ui_bold, Vector2(152, 19), ["", "Common", "Uncommon", "Scarce", "Rare", "Legendary"][clampi(rarity, 0, 5)], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT))
		col.add_child(stars)
	col.add_child(_sep())
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 22)
	col.add_child(bars)
	var cb := StatBar.make("Condition", float(inst.get("condition", 100)), Palette.SAGE)
	cb.custom_minimum_size = Vector2(225, 46)
	bars.add_child(cb)
	var db := StatBar.make("Grime", float(inst.get("dirt", 0)), Palette.SAGE, true)
	db.custom_minimum_size = Vector2(225, 46)
	bars.add_child(db)
	# estimate
	var est := HBoxContainer.new()
	est.add_theme_constant_override("separation", 10)
	col.add_child(est)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(30, 34)
	ic.draw.connect(func(): PIcons.draw(ic, "search", Vector2(15, 17), 26, Palette.TEAL))
	est.add_child(ic)
	var appraised: bool = inst.get("appraised", false) or opts.get("reveal_estimate", false)
	var lo := int(inst.get("est_low", 0))
	var hi := int(inst.get("est_high", 0))
	var est_txt := "Estimate  "
	var est_l := Palette.label(est_txt, Palette.font_ui_bold, 19, Palette.INK_SOFT)
	est.add_child(est_l)
	var val: Label
	if appraised and hi > 0:
		val = Palette.label("%s – %s" % [Palette.money_str(lo), Palette.money_str(hi)], Palette.font_title_bold, 28, Palette.ink(Palette.MONEY))
	else:
		val = Palette.label("Not yet appraised", Palette.font_body_italic, 21, Palette.INK_SOFT)
	est.add_child(val)
	if not bool(inst.get("authentic", true)) and inst.get("appraised", false):
		var fk := Palette.label("Reproduction", Palette.font_ui_black, 16, Palette.ink(Palette.DANGER))
		est.add_child(fk)
	# a specialist's read (GameState perks): small plum stamp by the estimate + their note in hand
	var rd = inst.get("spec_read", null)
	if rd is Dictionary and not rd.is_empty():
		var stamp_txt := str(rd.get("stamp", "")).strip_edges().to_upper()
		if stamp_txt != "":
			est.add_child(_stamp(stamp_txt))
		var note := str(rd.get("note", "")).strip_edges()
		if note != "":
			var nl := Label.new()
			nl.text = note
			nl.add_theme_font_override("font", Palette.font_hand)
			nl.add_theme_font_size_override("font_size", 21)
			nl.add_theme_color_override("font_color", Palette.PLUM)
			nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nl.custom_minimum_size.x = 470
			col.add_child(nl)
	var prov := str(inst.get("provenance", ""))
	if prov != "":
		var pl := Label.new()
		pl.text = "“" + prov + "”"
		pl.add_theme_font_override("font", Palette.font_hand)
		pl.add_theme_font_size_override("font_size", 23)
		pl.add_theme_color_override("font_color", Palette.INK_SOFT)
		pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pl.custom_minimum_size.x = 470
		col.add_child(pl)
	# rw19: what the Historical Society's archive turned up (autoload/society.gd research / a loan to its case)
	var hs_doc: Variant = inst.get("hs_doc", null)
	if hs_doc is Dictionary or inst.has("hs_shown"):
		var hl := Label.new()
		var hs_bits: Array = []
		if hs_doc is Dictionary:
			hs_bits.append("Historical Society: " + str(hs_doc.get("note", "")))
		if inst.has("hs_shown"):
			hs_bits.append("Shown at the Historical Society.")
		hl.text = " ".join(hs_bits)
		hl.add_theme_font_override("font", Palette.font_hand)
		hl.add_theme_font_size_override("font_size", 21)
		hl.add_theme_color_override("font_color", Color("#7a3a2c"))
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hl.custom_minimum_size.x = 470
		col.add_child(hl)
	# a seller's note in red pen (rw8: why June's ticket on a Larkspur piece is over her estimate)
	var note_t := str(opts.get("note", ""))
	if note_t != "":
		var ntl := Label.new()
		ntl.text = note_t
		ntl.add_theme_font_override("font", Palette.font_hand)
		ntl.add_theme_font_size_override("font_size", 21)
		ntl.add_theme_color_override("font_color", Palette.ROSE.darkened(0.25))
		ntl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ntl.custom_minimum_size.x = 470
		col.add_child(ntl)
	var paid := int(inst.get("paid", 0))
	if paid > 0:
		col.add_child(Palette.label("You paid %s" % Palette.money_str(paid), Palette.font_ui_bold, 19, Palette.INK_SOFT.darkened(0.1)))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	# actions
	var acts: Array = opts.get("actions", ["Close"])
	var ar := HBoxContainer.new()
	ar.add_theme_constant_override("separation", 16)
	col.add_child(ar)
	for i in acts.size():
		var b := BrassButton.make(str(acts[i]), "teal" if i == 0 else "paper", 150)
		var a := str(acts[i])
		# a long label ("Ticket stands") steps its type down so it stays inside a 150 px button
		while b.font_size > 16 and Palette.font_ui_black.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, b.font_size).x > 132:
			b.font_size -= 1
		b.pressed.connect(func(): close(a))
		ar.add_child(b)
	# hanging price tag + close button sit outside the layout flow
	var close_b := IconButton.make("close", "", 52)
	close_b.custom_minimum_size = Vector2(72, 72)
	close_b.face_color = Palette.WOOD_DARK
	close_b.pressed.connect(func(): close(""))
	panel.add_child(close_b)
	close_b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_place_overlays.call_deferred(close_b)

## Rubber-stamp look: plum double border, tilted, uppercase UI font that shrinks to fit.
func _stamp(txt: String) -> Control:
	var st := Control.new()
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f: Font = Palette.font_ui_black
	var fs := 16
	while fs > 10 and f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 150:
		fs -= 1
	var tw := minf(f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, 150.0)
	st.custom_minimum_size = Vector2(tw + 22, 34)
	st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	st.draw.connect(func():
		var r := Rect2(Vector2(4, 5), st.size - Vector2(8, 10))
		st.draw_set_transform(st.size * 0.5, -0.06, Vector2.ONE)
		r.position -= st.size * 0.5
		var c := Color(Palette.PLUM, 0.88)
		st.draw_rect(r, Color(Palette.PLUM, 0.07))
		st.draw_rect(r, c, false, 2.0)
		st.draw_rect(r.grow(-3), Color(c, 0.55), false, 1.0)
		var asc := f.get_ascent(fs)
		st.draw_string(f, Vector2(r.position.x + 7, r.get_center().y + asc * 0.5 - 2), txt,
			HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 12, fs, c)
		st.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE))
	return st

func _place_overlays(close_b: Control) -> void:
	# MarginContainer would stretch these, so re-parent them onto the wrapper.
	await get_tree().process_frame
	await get_tree().process_frame
	close_b.reparent(_wrap)
	close_b.position = Vector2(_wrap.custom_minimum_size.x - 56, -20)
	close_b.size = Vector2(72, 72)
	var ask := int(inst.get("ask_price", 0))
	if ask > 0 and opts.get("show_price", true):
		var tag := PriceTag.make(ask)
		_wrap.add_child(tag)
		tag.position = Vector2(270, -18)
	# item "pop"
	_art_holder.pivot_offset = _art_holder.size * 0.5
	_art_holder.scale = Vector2(0.55, 0.55)
	_art_holder.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_art_holder, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.1)
	tw.tween_property(_art_holder, "modulate:a", 1.0, 0.2).set_delay(0.1)

func _sep() -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, 8)
	s.draw.connect(func(): s.draw_line(Vector2(0, 4), Vector2(s.size.x, 4), Color(Palette.INK, 0.2), 1.0))
	return s

## Category-aware stand-in drawn when an item has no art yet (a clock for clocks, a frame for
## art...), falling back to a neutral packing crate. A small "?" tag marks it as a placeholder.
func _draw_placeholder(n: Control, category: String = "") -> void:
	var c := n.size * 0.5
	var ink := Color(Palette.INK, 0.55)
	var fill := Palette.PAPER_DARK
	var fill2 := Palette.PAPER_SHADE
	var w := 3.0
	match category:
		"clocks_tech":
			# carriage/mantel clock: case, dial, hands, handle
			var body := Rect2(c + Vector2(-78, -70), Vector2(156, 170))
			Palette.draw_round_rect(n, body, 14, fill, ink, int(w))
			n.draw_rect(Rect2(c + Vector2(-92, 96), Vector2(184, 16)), fill2)
			n.draw_rect(Rect2(c + Vector2(-92, 96), Vector2(184, 16)), ink, false, w)
			n.draw_arc(c + Vector2(0, -78), 34, PI, TAU, 20, ink, w + 1, true)
			n.draw_circle(c + Vector2(0, 10), 56, Palette.PAPER_LIGHT)
			n.draw_arc(c + Vector2(0, 10), 56, 0, TAU, 40, ink, w, true)
			for i in 12:
				var a := TAU * i / 12.0
				n.draw_line(c + Vector2(0, 10) + Vector2(cos(a), sin(a)) * 46, c + Vector2(0, 10) + Vector2(cos(a), sin(a)) * 52, ink, 2.0)
			n.draw_line(c + Vector2(0, 10), c + Vector2(0, -26), ink, 4.0)
			n.draw_line(c + Vector2(0, 10), c + Vector2(26, 22), ink, 4.0)
		"art", "books_paper":
			var outer := Rect2(c + Vector2(-100, -120), Vector2(200, 240))
			n.draw_rect(outer, fill2)
			n.draw_rect(outer, ink, false, w)
			var inner := outer.grow(-22)
			n.draw_rect(inner, Palette.PAPER_LIGHT)
			n.draw_rect(inner, ink, false, 2.0)
			n.draw_colored_polygon(PackedVector2Array([inner.position + Vector2(0, inner.size.y), inner.position + Vector2(inner.size.x * 0.4, inner.size.y * 0.45), inner.position + Vector2(inner.size.x * 0.65, inner.size.y * 0.7), inner.position + Vector2(inner.size.x * 0.8, inner.size.y * 0.55), inner.end]), Color(Palette.SAGE, 0.6))
			n.draw_circle(inner.position + Vector2(inner.size.x * 0.72, 40), 14, Color(Palette.BRASS, 0.6))
		"furniture":
			n.draw_rect(Rect2(c + Vector2(-70, -120), Vector2(140, 110)), fill)
			n.draw_rect(Rect2(c + Vector2(-70, -120), Vector2(140, 110)), ink, false, w)
			n.draw_rect(Rect2(c + Vector2(-86, -10), Vector2(172, 26)), fill2)
			n.draw_rect(Rect2(c + Vector2(-86, -10), Vector2(172, 26)), ink, false, w)
			for x in [-76, 62]:
				n.draw_rect(Rect2(c + Vector2(x, 16), Vector2(14, 104)), fill2)
				n.draw_rect(Rect2(c + Vector2(x, 16), Vector2(14, 104)), ink, false, w)
		"jewelry":
			n.draw_arc(c + Vector2(0, 20), 62, 0, TAU, 48, Palette.BRASS, 16, true)
			n.draw_arc(c + Vector2(0, 20), 70, 0, TAU, 48, ink, 2.5, true)
			n.draw_arc(c + Vector2(0, 20), 54, 0, TAU, 48, ink, 2.5, true)
			var g := PackedVector2Array([c + Vector2(-30, -48), c + Vector2(30, -48), c + Vector2(40, -64), c + Vector2(0, -100), c + Vector2(-40, -64)])
			n.draw_colored_polygon(g, Color(Palette.TEAL, 0.55))
			g.append(g[0])
			n.draw_polyline(g, ink, w, true)
		"clothing":
			var sh := PackedVector2Array([c + Vector2(-40, -110), c + Vector2(-110, -70), c + Vector2(-85, -20), c + Vector2(-62, -34), c + Vector2(-62, 110), c + Vector2(62, 110), c + Vector2(62, -34), c + Vector2(85, -20), c + Vector2(110, -70), c + Vector2(40, -110), c + Vector2(0, -84)])
			n.draw_colored_polygon(sh, fill)
			sh.append(sh[0])
			n.draw_polyline(sh, ink, w, true)
		"kitchenware":
			Palette.draw_round_rect(n, Rect2(c + Vector2(-90, -40), Vector2(180, 120)), 26, fill, ink, int(w))
			n.draw_rect(Rect2(c + Vector2(-100, -56), Vector2(200, 18)), fill2)
			n.draw_rect(Rect2(c + Vector2(-100, -56), Vector2(200, 18)), ink, false, w)
			n.draw_arc(c + Vector2(0, -60), 18, PI, TAU, 12, ink, w + 1, true)
			n.draw_line(c + Vector2(90, -10), c + Vector2(126, -20), ink, 6.0)
		"glass_ceramics":
			var pts := PackedVector2Array()
			for i in 41:
				var t := float(i) / 40.0
				pts.append(c + Vector2(30 + 50 * sin(t * PI * 1.1) + (14 if t < 0.12 else 0), lerpf(-110, 110, t)))
			for i in 41:
				var t := 1.0 - float(i) / 40.0
				pts.append(c + Vector2(-(30 + 50 * sin(t * PI * 1.1) + (14 if t < 0.12 else 0)), lerpf(-110, 110, t)))
			n.draw_colored_polygon(pts, fill)
			pts.append(pts[0])
			n.draw_polyline(pts, ink, w, true)
		"toys":
			n.draw_circle(c + Vector2(0, 30), 74, fill)
			n.draw_arc(c + Vector2(0, 30), 74, 0, TAU, 40, ink, w, true)
			for x in [-50, 50]:
				n.draw_circle(c + Vector2(x, -56), 26, fill2)
				n.draw_arc(c + Vector2(x, -56), 26, 0, TAU, 24, ink, w, true)
			n.draw_circle(c + Vector2(0, -34), 52, fill)
			n.draw_arc(c + Vector2(0, -34), 52, 0, TAU, 32, ink, w, true)
		"tools_signs":
			var r := Rect2(c + Vector2(-110, -60), Vector2(220, 110))
			Palette.draw_round_rect(n, r, 10, fill, ink, int(w))
			n.draw_line(c + Vector2(-60, -60), c + Vector2(-30, -110), ink, w)
			n.draw_line(c + Vector2(60, -60), c + Vector2(30, -110), ink, w)
			n.draw_circle(c + Vector2(0, -112), 6, ink)
			for i in 3:
				n.draw_line(c + Vector2(-80, -30 + i * 28), c + Vector2(80 - i * 30, -30 + i * 28), Color(Palette.INK, 0.3), 6.0)
		_:
			# neutral packing crate
			var r := Rect2(c + Vector2(-100, -80), Vector2(200, 170))
			n.draw_rect(r, fill)
			n.draw_rect(r, ink, false, w)
			for i in range(1, 4):
				n.draw_line(Vector2(r.position.x, r.position.y + r.size.y * i / 4.0), Vector2(r.end.x, r.position.y + r.size.y * i / 4.0), Color(Palette.INK, 0.25), 2.0)
			n.draw_line(r.position, r.end, Color(Palette.INK, 0.35), 5.0)
			n.draw_rect(Rect2(r.position - Vector2(6, 22), Vector2(r.size.x + 12, 24)), fill2)
			n.draw_rect(Rect2(r.position - Vector2(6, 22), Vector2(r.size.x + 12, 24)), ink, false, w)
	# small "no picture yet" tag in the corner
	var tc := Vector2(n.size.x - 34, 34)
	n.draw_circle(tc, 22, Palette.PAPER_LIGHT)
	n.draw_arc(tc, 22, 0, TAU, 28, Color(Palette.INK, 0.4), 2.0, true)
	var f: Font = Palette.font_title_bold
	var sw := f.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	n.draw_string(f, tc + Vector2(-sw * 0.5, 11), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(Palette.INK, 0.5))
