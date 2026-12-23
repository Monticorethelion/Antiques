extends "res://scenes/workshop/ws_game.gd"
## APPRAISE: sweep the loupe over the piece to find its tells (maker's marks, construction details,
## old repairs, and — if you're lucky — the thing that gives a reproduction away). A blacklight
## reveals modern glue and new finishes; the reference shelf cross-checks what you found.
## Result: {kind:"appraise", found:[texts], caught_fake:bool, used_uv, used_books, minutes}

const ToolCard := preload("res://scenes/workshop/ws_tool_card.gd")
const LENS_SHADER := preload("res://scenes/workshop/shaders/lens.gdshader")
const UV_SHADER := preload("res://scenes/workshop/shaders/uv.gdshader")

var spots: Array = []        # {uv, text, kind:"tell"|"off"|"uvfake"|"uvrepair", need_uv, found, prog, missed}
var mode := "loupe"
var loupe_lvl := 0
var uv_lvl := 0
var books_lvl := 0
var lens_r := 74.0
var zoom := 1.8
var dwell := 1.1
var lens_pos := Vector2.ZERO
var lens: ColorRect
var uv_layer: ColorRect
var torch := Vector2(640, 400)
var used_uv := false
var used_books := false
var caught_fake := false
var uv_scan := {}            # grid cell -> true
var uv_cells := 0
var uv_done := false
var card_loupe
var card_uv
var card_books
var list_box: VBoxContainer
var scan_meter
var _found_order: Array = []
var _sparkle_t := 0.0

func _pre_build() -> void:
	title_text = "Appraisal"
	accent = Palette.PLUM

func _build() -> void:
	var tl := WS.tools()
	loupe_lvl = int(tl.loupe)
	uv_lvl = int(tl.blacklight)
	books_lvl = int(tl.books)
	lens_r = 72.0 + 12.0 * loupe_lvl
	zoom = 1.8 + 0.3 * loupe_lvl
	dwell = (1.15 - 0.2 * loupe_lvl) * (0.75 if GameState.has_perk("keen_eye") else 1.0)
	_make_spots()
	# lens (magnifies the screen beneath it)
	lens = ColorRect.new()
	lens.size = Vector2(lens_r, lens_r) * 2.0
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = LENS_SHADER
	lens.material = mat
	add_child(lens)
	move_child(lens, fx.get_index() + 1)
	# blacklight layer
	uv_layer = ColorRect.new()
	uv_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var um := ShaderMaterial.new()
	um.shader = UV_SHADER
	uv_layer.material = um
	uv_layer.visible = false
	add_child(uv_layer)
	move_child(uv_layer, fx.get_index())
	lens_pos = ITEM_C + Vector2(-250, 150)
	_place_lens()
	# rail
	rail_header("Tools")
	card_loupe = ToolCard.make("loupe", "Loupe", WS.tool_def("loupe").levels[loupe_lvl])
	card_loupe.selected = true
	card_loupe.badge = "%.1fx zoom" % zoom
	card_loupe.pressed.connect(func(): _set_mode("loupe"))
	rail.add_child(card_loupe)
	card_uv = ToolCard.make("uv", "Blacklight", "Glue & new paint glow" if uv_lvl > 0 else "Not owned — see Tools")
	card_uv.locked = uv_lvl <= 0
	card_uv.pressed.connect(func(): _set_mode("uv"))
	rail.add_child(card_uv)
	card_books = ToolCard.make("books", "Reference shelf", "Cross-check your finds (+15 min)" if books_lvl > 0 else "Not owned — see Tools")
	card_books.locked = books_lvl <= 0
	card_books.pressed.connect(_consult_books)
	rail.add_child(card_books)
	dot_tip("\"Go slow. Every piece tells you something if you let it. Undersides, rims, joins: the quiet places.\"", "thinking")
	# note
	set_note("Drag the loupe across the piece. Hold it still where something glints.")
	list_box = VBoxContainer.new()
	list_box.add_theme_constant_override("separation", 4)
	note_extra.add_child(list_box)
	scan_meter = add_meter("UV sweep", Color("#8a5ad0"))
	scan_meter.visible = false
	btn_primary.text = "Write it up"
	btn_primary.icon_name = "note"
	btn_primary.variant = "plum"
	_refresh_list()

func _make_spots() -> void:
	var rng := WS.rng_for(inst, "appraise")
	var tells := WS.genuine_tells(inst)
	var n := mini(rng.randi_range(2, 4), tells.size())
	var n_total := n + 2
	var pts: Array = WS.scatter(alpha_img, rng, n_total, 0.2)
	for i in n:
		spots.append({"uv": pts[i], "text": tells[i], "kind": "tell", "need_uv": false, "found": false, "prog": 0.0, "missed": false})
	var fake := not bool(inst.get("authentic", true))
	if fake and n > 0:
		var k := rng.randi() % n
		spots[k].kind = "off"
		var rt := WS.repro_tell(inst)
		spots[k]["off_text"] = rt if rt != "" else "Too crisp, too even: the wear doesn't follow how it'd be handled"
	if fake and rng.randf() < 0.75:
		spots.append({"uv": pts[n], "text": "Fresh resin glows bright under UV: this finish is modern", "kind": "uvfake", "need_uv": true, "found": false, "prog": 0.0, "missed": false})
	if bool(inst.get("repaired", false)) or (int(inst.get("condition", 100)) < 72 and rng.randf() < 0.55):
		spots.append({"uv": pts[n + 1], "text": "Old glue line glows: someone's repaired this before", "kind": "uvrepair", "need_uv": true, "found": false, "prog": 0.0, "missed": false})
	if n == 0:
		spots.append({"uv": pts[0], "text": "Honest wear in all the right places", "kind": "tell", "need_uv": false, "found": false, "prog": 0.0, "missed": false})

func _set_mode(m: String) -> void:
	if m == "uv" and uv_lvl <= 0:
		WS.toast("No blacklight yet. Buy a UV torch in Tools.", "info", "info")
		return
	mode = m
	card_loupe.selected = m == "loupe"
	card_uv.selected = m == "uv"
	uv_layer.visible = m == "uv"
	lens.visible = m == "loupe"
	scan_meter.visible = m == "uv" or used_uv
	if m == "uv":
		used_uv = true
		torch = ITEM_C + Vector2(-230, 110)
		PSfx.play("blip", 0.6, -6.0)
		set_note("Sweep the UV torch over the whole piece. Modern glue and new finishes glow.")
	else:
		set_note("Drag the loupe across the piece. Hold it still where something glints.")

func _place_lens() -> void:
	lens.position = lens_pos - Vector2(lens_r, lens_r)
	var vs := get_viewport_rect().size
	var m: ShaderMaterial = lens.material
	m.set_shader_parameter("center_uv", (global_position + lens_pos) / vs)   # (of the whole screen: this view is centred on it)
	m.set_shader_parameter("zoom", zoom)

func _press(p: Vector2) -> void:
	_drag(p, Vector2.ZERO)

func _drag(p: Vector2, _rel: Vector2) -> void:
	if mode == "loupe":
		lens_pos = (p + Vector2(0, -70)).clamp(MAT.position + Vector2(20, 20), MAT.end - Vector2(20, 20))
		_place_lens()
	else:
		torch = (p + Vector2(0, -60)).clamp(MAT.position, MAT.end)
		_scan(torch)

func _scan(at: Vector2) -> void:
	# mark grid cells of the silhouette covered by the torch pool
	var r := 100.0
	for gy in 10:
		for gx in 10:
			var uv := Vector2((gx + 0.5) / 10.0, (gy + 0.5) / 10.0)
			if WS.alpha_at(alpha_img, uv) < 0.5:
				continue
			if uv_to_screen(uv).distance_to(at) < r * 0.8:
				uv_scan[Vector2i(gx, gy)] = true
	if uv_cells == 0:
		for gy in 10:
			for gx in 10:
				if WS.alpha_at(alpha_img, Vector2((gx + 0.5) / 10.0, (gy + 0.5) / 10.0)) >= 0.5:
					uv_cells += 1
	scan_meter.value = float(uv_scan.size()) / maxf(1.0, float(uv_cells))
	scan_meter.word = "%d%%" % int(scan_meter.value * 100)
	scan_meter.queue_redraw()
	if not uv_done and scan_meter.value >= 0.8:
		uv_done = true
		var any := false
		for s in spots:
			if s.need_uv and s.found:
				any = true
		if not any:
			var has_hidden := false
			for s in spots:
				if s.need_uv and not s.found:
					has_hidden = true
			if not has_hidden:
				_found_order.append({"text": "Even, aged surface under UV: no modern work", "kind": "uvclean"})
				PSfx.play("chime", 1.2, -8.0)
				_refresh_list()

func _tick(d: float) -> void:
	_sparkle_t = PatinaSettings.loop_time(_sparkle_t + d)
	_place_lens()   # the phone may have been unfolded
	if mode == "uv":
		var um: ShaderMaterial = uv_layer.material
		var r := ScreenFit.whole(self)   # the dark reaches the edges of a wide or tall screen
		uv_layer.position = r.position
		uv_layer.size = r.size
		um.set_shader_parameter("torch", torch - r.position)
		um.set_shader_parameter("rect_size", r.size)
		um.set_shader_parameter("radius", 120.0)
	for s in spots:
		if s.found:
			continue
		var sp := uv_to_screen(s.uv)
		var near := false
		if s.need_uv:
			near = mode == "uv" and sp.distance_to(torch) < 70.0
		else:
			near = mode == "loupe" and sp.distance_to(lens_pos) < 26.0 + lens_r * 0.22
		if near:
			s.prog += d / (dwell * (0.6 if s.need_uv else 1.0))
			if s.prog >= 1.0:
				_discover(s)
		else:
			s.prog = maxf(0.0, s.prog - d * 0.6)

func _discover(s: Dictionary) -> void:
	s.found = true
	s.prog = 1.0
	var at := uv_to_screen(s.uv)
	match s.kind:
		"off":
			var p := 0.45 + 0.15 * loupe_lvl + (0.25 if GameState.has_perk("keen_eye") else 0.0)
			var r := WS.rng_for(inst, "offspot")
			if r.randf() < p:
				caught_fake = true
				s.kind = "fake"
				var ot := str(s.off_text)
				s.text = "Red flag: " + ot.substr(0, 1).to_lower() + ot.substr(1)
				PSfx.play("error", 0.9, -4.0)
				shake_art(7.0)
				flash(Palette.DANGER)
				dot_tip("\"Hold on. Look at that. That's not right at all…\"", "surprised")
				_slam("NOT RIGHT")
			else:
				s.missed = true
				PSfx.play("chime", 1.0, -6.0)
				float_text("Found it", at + Vector2(0, -40), Palette.BRASS_LIGHT)
		"uvfake":
			caught_fake = true
			PSfx.play("error", 0.8, -4.0)
			flash(Palette.DANGER)
			dot_tip("\"Modern glue doesn't lie under UV. Somebody's been clever.\"", "annoyed")
			float_text("It glows!", at + Vector2(0, -40), Color("#d8ff8a"))
			_slam("MODERN GLUE")
		"uvrepair":
			PSfx.play("chime", 0.9, -6.0)
			float_text("Old repair", at + Vector2(0, -40), Color("#ffc58a"))
		_:
			PSfx.play("chime", 1.0 + 0.1 * _found_order.size(), -6.0)
			float_text("Found it", at + Vector2(0, -40), Palette.BRASS_LIGHT)
	_found_order.append(s)
	_refresh_list()

func _refresh_list() -> void:
	for c in list_box.get_children():
		c.queue_free()
	var total := 0
	for s in spots:
		if not s.need_uv:
			total += 1
	var found_tells := 0
	for s in spots:
		if s.found and not s.need_uv:
			found_tells += 1
	var hdr := Palette.label(("Findings  (%d)" % found_tells) if found_tells > 0 else "Findings: nothing yet", Palette.font_ui_black, 16, Palette.INK_SOFT)
	list_box.add_child(hdr)
	var i := 0
	for s in _found_order:
		i += 1
		var row := RichTextLabel.new()
		row.bbcode_enabled = true
		row.fit_content = true
		row.scroll_active = false
		row.custom_minimum_size.x = NOTE.size.x - 44
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_font_override("normal_font", Palette.font_hand)
		row.add_theme_font_size_override("normal_font_size", 18)
		row.add_theme_constant_override("line_separation", -2)
		var col := "#3d3a5c"
		var kind := str(s.get("kind", ""))
		if kind == "fake" or kind == "uvfake":
			col = "#a8443a"
		elif kind == "uvrepair":
			col = "#9a5a20"
		elif kind == "uvclean":
			col = "#4f6a4b"
		var num := "" if kind == "uvclean" else "%d. " % i
		row.text = "[color=%s]%s%s[/color]" % [col, num, str(s.text)]
		list_box.add_child(row)

func _consult_books() -> void:
	if books_lvl <= 0:
		WS.toast("No reference books yet. Pick some up in Tools.", "info", "info")
		return
	if used_books:
		WS.toast("You've already been through the books for this one.", "info", "note")
		return
	used_books = true
	card_books.selected = true
	card_books.sub = "Checked (+15 min)"
	card_books.queue_redraw()
	PSfx.play("page", 1.0, -4.0)
	var def := ItemDB.get_def(str(inst.id))
	var lines: Array = []
	lines.append("[b]%s[/b] · %s · %s" % [str(def.get("maker", "Unknown maker")), str(def.get("era", "")), ItemDB.category_label(str(def.get("category", "")))])
	var g := ItemDB.guide_range(str(inst.id))
	lines.append("Price guide, decent example: [b]%s–%s[/b]" % [Palette.money_str(g.x), Palette.money_str(g.y)])
	var fake := not bool(inst.get("authentic", true))
	var flagged := false
	for s in _found_order:
		var k := str(s.get("kind", ""))
		if k == "tell":
			lines.append("[color=#4f6a4b]✓[/color] " + str(s.text))
		elif k == "off":
			# a missed fake detail: the book may still catch it
			if WS.rng_for(inst, "books").randf() < 0.3 * books_lvl:
				flagged = true
				caught_fake = true
				s.kind = "fake"
				s.text = "Book says otherwise: " + str(s.get("off_text", ""))
				lines.append("[color=#a8443a]✗ " + str(s.get("off_text", "")) + "[/color]")
			else:
				lines.append("[color=#4f6a4b]✓[/color] " + str(s.text))
		elif k == "fake" or k == "uvfake":
			lines.append("[color=#a8443a]✗ Doesn't match the references.[/color]")
	if _found_order.is_empty():
		lines.append("[i]You haven't found anything to compare yet.[/i]")
	var rt := WS.repro_tell(inst)
	if rt != "" and books_lvl >= 2:
		lines.append("[i]Watch for:[/i] " + rt)
	if fake and not caught_fake and books_lvl >= 3 and WS.rng_for(inst, "books3").randf() < 0.5:
		caught_fake = true
		flagged = true
		_found_order.append({"text": "Rosalind's margin note: 'beware the copies — check the weight'. It's too light.", "kind": "fake"})
		lines.append("[color=#a8443a]Rosalind's margin note doesn't match this piece.[/color]")
	_refresh_list()
	var body := "\n".join(PackedStringArray(lines))
	await ConfirmDialog.ask("Reference shelf", body, "Close", "", "plum")
	if flagged:
		shake_art(5.0)

func _primary() -> void:
	var found: Array = []
	for s in _found_order:
		found.append(str(s.text))
	var n_found := 0
	for s in spots:
		if s.found and not s.need_uv:
			n_found += 1
	finish({"kind": "appraise", "found": found, "n_found": n_found, "caught_fake": caught_fake,
		"used_uv": used_uv, "used_books": used_books, "minutes": 15 + (15 if used_books else 0)})

# ---- drawing --------------------------------------------------------------------------------
func _draw_fx() -> void:
	# sparkles: faint glints near undiscovered loupe spots (strong only when the lens is close)
	for s in spots:
		var sp := uv_to_screen(s.uv)
		if s.found:
			continue
		if s.need_uv:
			continue
		var d := sp.distance_to(lens_pos) if mode == "loupe" else 9999.0
		var near := clampf(1.0 - d / (lens_r * 2.6 + 30.0 * loupe_lvl), 0.0, 1.0)
		var tw := 0.5 + 0.5 * sin(_sparkle_t * 3.0 + s.uv.x * 20.0)
		var a := 0.22 + 0.7 * near * tw
		if GameState.has_perk("keen_eye"):
			a += 0.15
		Palette.draw_glow(fx, sp, 16 + 14 * near, Color(1, 0.9, 0.6, 0.25 * a), 5)
		PIcons.draw(fx, "sparkle", sp, 16 + 10 * near, Color(1, 0.96, 0.8, minf(1.0, a)))
	# found pins
	var i := 0
	for s in _found_order:
		i += 1
		if not s.has("uv"):
			continue
		var sp2 := uv_to_screen(s.uv)
		var k := str(s.get("kind", ""))
		var col := Palette.BRASS
		if k == "fake" or k == "uvfake":
			col = Palette.DANGER
		elif k == "uvrepair":
			col = Color("#d9873a")
		# a chalk ring round the find, and a little push-pin stuck beside it
		var bad := k == "fake" or k == "uvfake"
		var ring_col := Color(1, 0.55, 0.45, 0.85) if bad else Color(1, 0.96, 0.82, 0.7)
		var rr := 22.0 if not bad else 26.0
		var pts := PackedVector2Array()
		for q in 25:
			var a := q * TAU / 24.0 + 0.3
			pts.append(sp2 + Vector2(cos(a) * rr * (1.0 + 0.06 * sin(a * 3.0 + i)), sin(a) * rr * 0.86))
		fx.draw_polyline(pts, ring_col, 2.4 if not bad else 3.2, true)
		var head := sp2 + Vector2(rr * 0.78, -rr * 0.78)
		fx.draw_line(head, head + Vector2(-7, 9), Color(0.75, 0.75, 0.78), 2.0, true)
		fx.draw_circle(head + Vector2(1, 2), 9, Color(0, 0, 0, 0.35))
		fx.draw_circle(head, 9, Palette.INK)
		fx.draw_circle(head, 7.2, col)
		fx.draw_circle(head + Vector2(-2.5, -2.5), 2.4, Color(1, 1, 1, 0.6))
		if bad:
			fx.draw_line(head + Vector2(0, -4), head + Vector2(0, 1.5), Palette.PAPER, 2.2)
			fx.draw_circle(head + Vector2(0, 4), 1.2, Palette.PAPER)

func _draw_top() -> void:
	if mode == "uv":
		# glowing finds inside the torch pool
		for s in spots:
			if not s.need_uv:
				continue
			var sp := uv_to_screen(s.uv)
			var d := sp.distance_to(torch)
			var vis := clampf(1.0 - d / 120.0, 0.0, 1.0)
			if s.found:
				vis = maxf(vis, 0.35)
			if vis <= 0.0:
				continue
			var gc := Color("#c8ff6a") if s.kind == "uvfake" else Color("#ffb86a")
			if s.kind == "uvfake":
				for k in 3:
					var p := sp + Vector2(-26 + k * 18, sin(k * 1.7) * 8)
					Palette.draw_glow(top_fx, p, 22, Color(gc, 0.5 * vis), 6)
					top_fx.draw_circle(p, 6, Color(gc, 0.9 * vis))
			else:
				var pts := PackedVector2Array()
				for k in 9:
					pts.append(sp + Vector2(-34 + k * 8.5, sin(k * 1.3) * 5 + k * 1.5))
				Palette.draw_glow(top_fx, sp, 40, Color(gc, 0.35 * vis), 6)
				top_fx.draw_polyline(pts, Color(gc, vis), 4.0, true)
			if s.prog > 0.0 and not s.found:
				top_fx.draw_arc(sp, 30, -PI * 0.5, -PI * 0.5 + TAU * s.prog, 32, Color(1, 1, 1, 0.9), 4.0, true)
		# the torch itself
		var hp := torch + Vector2(0, 60)
		top_fx.draw_line(hp, hp + Vector2(0, 70), Palette.INK, 22)
		top_fx.draw_line(hp, hp + Vector2(0, 68), Color("#3a3a46"), 16)
		top_fx.draw_rect(Rect2(hp + Vector2(-17, -12), Vector2(34, 14)), Palette.INK)
		top_fx.draw_rect(Rect2(hp + Vector2(-14, -10), Vector2(28, 8)), Color("#b98cff"))
		return
	# loupe frame and handle
	var c := lens_pos
	var hand_dir := Vector2(0.35, 1).normalized()
	var h0 := c + hand_dir * (lens_r + 6)
	var h1 := c + hand_dir * (lens_r + 74)
	top_fx.draw_line(h0, h1, Palette.INK, 22, true)
	top_fx.draw_line(h0, h1, Color("#5e3b26"), 16, true)
	top_fx.draw_line(h0 + Vector2(-3, 0), h1 + Vector2(-3, 0), Color(1, 1, 1, 0.15), 3, true)
	top_fx.draw_arc(c, lens_r + 5, 0, TAU, 64, Palette.INK, 12, true)
	top_fx.draw_arc(c, lens_r + 5, 0, TAU, 64, Palette.BRASS, 8, true)
	top_fx.draw_arc(c, lens_r + 7, PI * 1.1, PI * 1.6, 20, Palette.BRASS_LIGHT, 3, true)
	top_fx.draw_arc(c, lens_r + 1, 0, TAU, 64, Color(Palette.INK, 0.6), 2, true)
	# examine progress ring
	var best := 0.0
	for s in spots:
		if not s.found and not s.need_uv:
			best = maxf(best, s.prog)
	if best > 0.02:
		top_fx.draw_arc(c, lens_r + 15, -PI * 0.5, -PI * 0.5 + TAU * best, 48, Palette.GLOW, 5, true)
	# crosshair
	top_fx.draw_line(c + Vector2(-8, 0), c + Vector2(8, 0), Color(Palette.INK, 0.35), 1.5)
	top_fx.draw_line(c + Vector2(0, -8), c + Vector2(0, 8), Color(Palette.INK, 0.35), 1.5)

## The moment a fake gives itself away: a red rubber stamp slams down across the piece.
func _slam(txt: String) -> void:
	var st := Control.new()
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.add_to_group("ws_float")
	var f: Font = Palette.font_ui_black
	var fs := 46
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 60
	st.size = Vector2(w, 92)
	st.position = ITEM_C - st.size * 0.5 + Vector2(0, -20)
	st.pivot_offset = st.size * 0.5
	st.rotation = -0.16
	var red := Color("#c0392b")
	st.draw.connect(func():
		var r := Rect2(Vector2(6, 6), st.size - Vector2(12, 12))
		Palette.draw_round_rect(st, r.grow(4), 10, Color(1, 0.95, 0.9, 0.35))
		Palette.draw_round_rect(st, r, 8, Color(0, 0, 0, 0), red, 5)
		Palette.draw_round_rect(st, r.grow(-7), 5, Color(0, 0, 0, 0), Color(red, 0.8), 2)
		st.draw_string(f, Vector2(30, st.size.y * 0.5 + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, red)
		# ink speckle where the stamp didn't take
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		for k in 26:
			st.draw_circle(Vector2(rng.randf_range(14, st.size.x - 14), rng.randf_range(14, st.size.y - 14)), rng.randf_range(1.0, 3.0), Color(1, 0.97, 0.92, 0.55)))
	add_child(st)
	st.scale = Vector2(2.4, 2.4)
	st.modulate.a = 0.0
	var tw := st.create_tween()
	tw.set_parallel(true)
	tw.tween_property(st, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(st, "modulate:a", 1.0, 0.1)
	tw.set_parallel(false)
	tw.tween_callback(func():
		shake_art(9.0)
		PSfx.play("pop", 0.6, -2.0))
	tw.tween_interval(1.9)
	tw.tween_property(st, "modulate:a", 0.0, 0.4)
	tw.tween_callback(st.queue_free)
