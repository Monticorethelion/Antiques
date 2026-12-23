extends PModal
## Morning phone call from a trade-network contact (P8). A tier-2 specialty brings a person, not a number:
## a collector who pays over market for a piece in their line, or a picker's lead on one delivered to
## the mall. Shown by the hub after the morning's story beats. Data: GameState.todays_call().
##   var took: bool = await ContactCall.present(GameState.todays_call())

var call_d: Dictionary = {}
var _t := 0.0
var _phone: Control
var _ring := 1.0

static func present(c: Dictionary) -> bool:
	var m = load("res://scenes/hub/contact_call.gd").new()
	m.call_d = c
	m.dismissable = false
	PModal.root_add(m)
	var r = await m.closed
	return r == true

func _network_perk(branch: String) -> String:
	for pk in GameState.perks:
		if str(GameState.perk_def(str(pk)).get("network", "")) == branch:
			return str(pk)
	return ""

func _build() -> void:
	panel_size = Vector2(980, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 30
	var br := str(call_d.get("branch", ""))
	var cd := GameState.contact_def(br)
	var col := Color(str(cd.get("color", "#2f6f73")))
	var buyer := str(call_d.get("kind", "")) == "buyer"
	var inst: Dictionary = GameState.get_item(str(call_d.get("uid", ""))) if buyer else call_d.get("inst", {})
	var def := ItemDB.get_def(str(inst.get("id", "")))
	var price := int(call_d.get("price", 0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	body.add_child(row)
	# --- left: the ringing phone and who's on the line -------------------------------------------
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(300, 0)
	left.add_theme_constant_override("separation", 4)
	row.add_child(left)
	_phone = Control.new()
	_phone.custom_minimum_size = Vector2(300, 220)
	_phone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone.draw.connect(_draw_phone.bind(col))
	left.add_child(_phone)
	var cap := Palette.label("MORNING CALL", Palette.font_ui_black, 16, col.darkened(0.2))
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(cap)
	var nm := Palette.label(str(cd.get("name", "A contact")), Palette.font_title_bold, 30, Palette.INK)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(nm)
	var tr := Palette.label(str(cd.get("trade", "")), Palette.font_body_italic, 19, Palette.INK_SOFT)
	tr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(tr)
	var stamp := Control.new()
	stamp.custom_minimum_size = Vector2(300, 52)
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pk := _network_perk(br)
	var st := GameState.specialist_stamp(pk) if pk != "" else "TRADE NETWORK"
	stamp.draw.connect(func():
		var fw := Palette.font_ui_black.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		stamp.draw_set_transform(Vector2(150, 28), -0.05, Vector2.ONE)
		var r := Rect2(-fw * 0.5 - 14, -18, fw + 28, 36)
		stamp.draw_rect(r, Color(col, 0.08))
		stamp.draw_rect(r, Color(col, 0.8), false, 3.0)
		stamp.draw_string(Palette.font_ui_black, Vector2(-fw * 0.5, 6), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col.darkened(0.15))
		stamp.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE))
	left.add_child(stamp)
	# --- right: what they said, the piece, the money ---------------------------------------------
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	var bubble := PanelContainer.new()
	var sb := Palette.sb_flat(Color("#fffaf0"), Color(col, 0.6), 2, 18)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	bubble.add_theme_stylebox_override("panel", sb)
	right.add_child(bubble)
	var said := Label.new()
	said.text = "“" + GameState.call_line(call_d) + "”"
	said.add_theme_font_override("font", Palette.font_hand)
	said.add_theme_font_size_override("font_size", 27)
	said.add_theme_color_override("font_color", Palette.INK)
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.custom_minimum_size.x = 560
	bubble.add_child(said)
	var item_row := HBoxContainer.new()
	item_row.add_theme_constant_override("separation", 18)
	right.add_child(item_row)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Palette.sb_flat(Color(Palette.PAPER_DARK, 0.7), Color(Palette.INK, 0.3), 2, 12))
	frame.custom_minimum_size = Vector2(170, 170)
	item_row.add_child(frame)
	if not inst.is_empty():
		var art := ItemDB.make_art(inst, 160)
		art.custom_minimum_size = Vector2(160, 160)
		frame.add_child(art)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_row.add_child(info)
	var iname := Palette.label(str(def.get("name", "A piece")), Palette.font_title_bold, 25, Palette.INK)
	iname.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	iname.custom_minimum_size.x = 380
	info.add_child(iname)
	var note := ""
	var rd = inst.get("spec_read", null)
	if typeof(rd) == TYPE_DICTIONARY:
		note = str(rd.get("note", ""))
	else:
		var pv := GameState.specialist_preview(inst)
		if not pv.is_empty():
			note = str(pv.note)
	if note != "":
		var nl := Label.new()
		nl.text = note
		nl.add_theme_font_override("font", Palette.font_hand)
		nl.add_theme_font_size_override("font_size", 22)
		nl.add_theme_color_override("font_color", col.darkened(0.25))
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.custom_minimum_size.x = 380
		info.add_child(nl)
	var mv := ItemDB.market_value(inst) if not inst.is_empty() else 0
	var lo := ItemDB._nice(mv * 0.9)
	var hi := maxi(lo + 2, ItemDB._nice(mv * 1.1))
	if buyer and bool(inst.get("appraised", false)):
		lo = int(inst.get("est_low", lo))
		hi = int(inst.get("est_high", hi))
	var money_l := para("", 19, 380)
	if buyer:
		money_l.text = "[b][color=#4f8a4b][font_size=28]Offer %s[/font_size][/color][/b]\nYour estimate: %s – %s. Collectors pay for the line they love." % [Palette.money_str(price), Palette.money_str(lo), Palette.money_str(hi)]
	else:
		money_l.text = "[b][color=#b84a3a][font_size=28]Asking %s[/font_size][/color][/b]\nYour read: worth %s – %s. Ray drops it at the mall (15 min)." % [Palette.money_str(price), Palette.money_str(lo), Palette.money_str(hi)]
	info.add_child(money_l)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_END
	btns.add_theme_constant_override("separation", 18)
	right.add_child(btns)
	var no := BrassButton.make("Keep it" if buyer else "Pass", "paper", 190, 70)
	no.pressed.connect(func():
		GameState.decline_call()
		close(false))
	btns.add_child(no)
	var yes := BrassButton.make(("Sell · %s" if buyer else "Buy · %s") % Palette.money_str(price), "teal", 260, 70)
	yes.icon_name = "coin"
	if not buyer and GameState.money < price:
		yes.disabled = true
		yes.text = "Short %s" % Palette.money_str(price - GameState.money)
	yes.pressed.connect(_accept)
	btns.add_child(yes)

func _accept() -> void:
	var nm := str(GameState.contact_def(str(call_d.get("branch", ""))).get("name", "your contact"))
	var buyer := str(call_d.get("kind", "")) == "buyer"
	var why := GameState.accept_call()
	if why != "":
		Toast.show_toast(why, "bad")
		return
	PSfx.play("coin", 1.0, -4.0)
	if buyer:
		Toast.show_toast("Sold to %s: +%s" % [nm, Palette.money_str(int(call_d.price))], "money", "coin", 3.5)
	close(true)

func _process(d: float) -> void:
	_t = PatinaSettings.loop_time(_t + d)
	_ring = maxf(0.0, 1.0 - fmod(_t, 2.2) / 1.1)
	if _phone:
		_phone.queue_redraw()

## A brass-and-black rotary desk phone, receiver lifted, ringing.
func _draw_phone(col: Color) -> void:
	var c := Vector2(150, 132)
	var wob := sin(_t * 40.0) * 2.0 * _ring
	_phone.draw_circle(c + Vector2(0, 66), 0, Color.TRANSPARENT)
	# shadow
	var sh := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		sh.append(c + Vector2(0, 74) + Vector2(cos(a) * 110, sin(a) * 14))
	_phone.draw_colored_polygon(sh, Color(0, 0, 0, 0.18))
	# body
	var base := PackedVector2Array([c + Vector2(-96 + wob, 70), c + Vector2(-70 + wob, -4), c + Vector2(70 + wob, -4), c + Vector2(96 + wob, 70)])
	_phone.draw_colored_polygon(base, Color("#2a2522"))
	var ol := base.duplicate()
	ol.append(base[0])
	_phone.draw_polyline(ol, Palette.INK, 3.0, true)
	_phone.draw_line(c + Vector2(-66 + wob, 4), c + Vector2(66 + wob, 4), Color(1, 1, 1, 0.18), 3.0)
	# dial
	var dc := c + Vector2(wob, 36)
	_phone.draw_circle(dc, 31, Palette.INK)
	_phone.draw_circle(dc, 29, Palette.BRASS)
	for i in 10:
		var a := -PI * 0.35 + i * (PI * 1.45 / 9.0)
		_phone.draw_circle(dc + Vector2(cos(a), sin(a)) * 20, 5, Color("#2a2522"))
	_phone.draw_circle(dc, 10, Palette.PAPER)
	_phone.draw_circle(dc, 10, Palette.INK, false, 1.5)
	# cradle forks
	for sx in [-1.0, 1.0]:
		_phone.draw_line(c + Vector2(sx * 46 + wob, -4), c + Vector2(sx * 54 + wob, -22), Palette.INK, 7.0, true)
		_phone.draw_line(c + Vector2(sx * 46 + wob, -4), c + Vector2(sx * 54 + wob, -22), Color("#2a2522"), 4.0, true)
	# lifted handset (tilted, hovering a little)
	var lift := -42.0 - 6.0 * _ring
	_phone.draw_set_transform(c + Vector2(wob * 1.5, lift), -0.16 + 0.05 * sin(_t * 30.0) * _ring, Vector2.ONE)
	var hs := PackedVector2Array([Vector2(-84, -6), Vector2(-60, -14), Vector2(60, -14), Vector2(84, -6), Vector2(84, 10), Vector2(60, 4), Vector2(-60, 4), Vector2(-84, 10)])
	_phone.draw_colored_polygon(hs, Color("#2a2522"))
	var hso := hs.duplicate()
	hso.append(hs[0])
	_phone.draw_polyline(hso, Palette.INK, 3.0, true)
	for sx in [-1.0, 1.0]:
		_phone.draw_circle(Vector2(sx * 80, 8), 15, Palette.INK)
		_phone.draw_circle(Vector2(sx * 80, 8), 13, Color("#2a2522"))
		_phone.draw_circle(Vector2(sx * 80, 8), 6, Color(1, 1, 1, 0.12))
	_phone.draw_line(Vector2(-56, -10), Vector2(56, -10), Color(1, 1, 1, 0.18), 2.0)
	_phone.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# curly cord
	var pts := PackedVector2Array()
	for i in 40:
		var t := i / 39.0
		var p := (c + Vector2(-84 + wob, 56)).lerp(c + Vector2(-70 + wob * 1.5, lift + 20), t)
		p += Vector2(cos(t * 30.0), sin(t * 30.0)) * 5.0 + Vector2(-26 * sin(t * PI), 0)
		pts.append(p)
	_phone.draw_polyline(pts, Color("#2a2522"), 2.5, true)
	# ring marks
	if _ring > 0.05:
		for sx in [-1.0, 1.0]:
			for k in 3:
				var a0 := (PI if sx < 0 else 0.0) - 0.5
				_phone.draw_arc(c + Vector2(sx * 6, lift - 4), 104 + k * 12, a0, a0 + 1.0, 10, Color(col, 0.75 * _ring * (1.0 - k * 0.25)), 3.0, true)
