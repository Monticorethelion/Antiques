extends PModal
const WS := preload("res://scenes/workshop/ws_common.gd")
## The written-up appraisal: estimate counting up on a valuation slip, findings, and a rubber stamp.

var inst: Dictionary = {}
var res: Dictionary = {}       # ItemDB.appraise() result
var game: Dictionary = {}      # minigame result
var _est: Label
var _stamp: Control
var _spread := 0.0

static func show_card(i: Dictionary, r: Dictionary, g: Dictionary) -> void:
	var m = load("res://scenes/workshop/ws_appraisal_card.gd").new()
	m.inst = i
	m.res = r
	m.game = g
	m.dismissable = false
	PModal.root_add(m)
	await m.closed

func _build() -> void:
	panel_size = Vector2(780, 0)
	panel.custom_minimum_size = panel_size
	panel.look = "card"
	body.add_child(heading("Valuation", 34))
	body.add_child(ornament())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	body.add_child(row)
	var left := Control.new()
	left.custom_minimum_size = Vector2(220, 240)
	row.add_child(left)
	var tr := preload("res://scenes/workshop/ws_common.gd").art_rect(inst, 210, 256)
	tr.position = Vector2(5, 10)
	left.add_child(tr)
	_stamp = Control.new()
	_stamp.custom_minimum_size = Vector2(220, 240)
	_stamp.size = Vector2(220, 240)
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.draw.connect(_draw_stamp)
	_stamp.modulate.a = 0.0
	left.add_child(_stamp)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.custom_minimum_size = Vector2(470, 0)
	row.add_child(right)
	var nm := Palette.label(ItemDB.display_name(inst), Palette.font_title_bold, 26, Palette.INK)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size.x = 470
	right.add_child(nm)
	var def := ItemDB.get_def(str(inst.id))
	var rar := ItemDB.rarity_label(int(def.get("rarity", 1)))
	if res.get("repro_detected", false):
		rar = "a copy of %s piece" % load("res://scenes/booth/booth_logic.gd").a_an(rar.to_lower())
	var meta := Palette.label("%s · %s · %s" % [str(def.get("maker", "")), str(def.get("era", "")), rar], Palette.font_ui_semibold, 16, Palette.INK_SOFT)
	meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta.custom_minimum_size.x = 470
	right.add_child(meta)
	var cap := Palette.label("ESTIMATED VALUE", Palette.font_ui_black, 16, Palette.INK_SOFT)
	right.add_child(cap)
	_est = Palette.label("$0–$0", Palette.font_title_black, 46, Palette.ink(Palette.MONEY))
	right.add_child(_est)
	var lo := int(res.get("low", 0))
	var hi := int(res.get("high", 0))
	var mid := maxf(1.0, (lo + hi) * 0.5)
	_spread = (hi - lo) * 0.5 / mid
	var conf := "Tight estimate" if _spread < 0.2 else ("Fair estimate" if _spread < 0.38 else "Rough guess")
	var sub := Palette.label("%s (±%d%%)  ·  as it stands: %s, %s" % [conf, int(round(_spread * 100)), WS.cond_word(float(inst.condition)).to_lower(), WS.dirt_word(float(inst.dirt)).to_lower()], Palette.font_ui_semibold, 16, Palette.INK_SOFT)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size.x = 470
	right.add_child(sub)
	var fl := RichTextLabel.new()
	fl.bbcode_enabled = true
	fl.fit_content = true
	fl.scroll_active = false
	fl.custom_minimum_size = Vector2(470, 0)
	fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.add_theme_font_override("normal_font", Palette.font_hand)
	fl.add_theme_font_size_override("normal_font_size", 20)
	fl.add_theme_constant_override("line_separation", -2)
	fl.add_theme_color_override("default_color", Color("#3d3a5c"))
	var found: Array = game.get("found", [])
	var lines := PackedStringArray()
	for i in mini(found.size(), 4):
		lines.append("• " + str(found[i]))
	if found.size() > 4:
		lines.append("• …and %d more in the notebook" % (found.size() - 4))
	if found.is_empty():
		lines.append("• Not much to go on. A closer look would tighten this up.")
	fl.text = "\n".join(lines)
	right.add_child(fl)
	if res.get("repro_detected", false):
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		var bust := preload("res://scenes/workshop/ws_common.gd").portrait_bust("dot", "surprised", 74)
		hb.add_child(bust)
		var t := Palette.label("Dot: \"A copy, love. A good one, but a copy. Better we learn it here than a customer learns it at the till.\"", Palette.font_body_italic, 17, Palette.INK)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 380
		hb.add_child(t)
		right.add_child(hb)
	var br := HBoxContainer.new()
	br.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(br)
	var b := BrassButton.make("Note it down", "plum", 280)
	b.icon_name = "note"
	b.pressed.connect(func(): close(true))
	br.add_child(b)
	_animate(lo, hi)

func _animate(lo: int, hi: int) -> void:
	await get_tree().create_timer(0.35).timeout
	var tw := create_tween()
	tw.tween_method(func(x: float):
		_est.text = "%s–%s" % [Palette.money_str(int(lo * x)), Palette.money_str(int(hi * x))]
		if int(x * 20) != int((x - 0.02) * 20):
			PSfx.play("blip", 1.4 + x * 0.6, -16.0), 0.0, 1.0, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished
	_est.text = "%s–%s" % [Palette.money_str(lo), Palette.money_str(hi)]
	_stamp.scale = Vector2(1.6, 1.6)
	_stamp.pivot_offset = Vector2(110, 140)
	var tw2 := create_tween().set_parallel(true)
	tw2.tween_property(_stamp, "modulate:a", 1.0, 0.12)
	tw2.tween_property(_stamp, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw2.finished
	PSfx.play("error" if res.get("repro_detected", false) else "pop", 0.7, -2.0)

func _draw_stamp() -> void:
	var fake := bool(res.get("repro_detected", false))
	var col := Color("#b84a3a", 0.85) if fake else Color("#4a5f8a", 0.8)
	var txt := "REPRODUCTION" if fake else ("APPRAISED" if _spread >= 0.2 else "VERIFIED")
	var c := Vector2(110, 196)
	_stamp.draw_set_transform(c, -0.2, Vector2.ONE)
	var f: Font = Palette.font_ui_black
	var fs := 22 if fake else 26
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r := Rect2(-w * 0.5 - 14, -24, w + 28, 46)
	_stamp.draw_rect(r, col, false, 4.0)
	_stamp.draw_rect(r.grow(-6), col, false, 1.5)
	_stamp.draw_string(f, Vector2(-w * 0.5, 9), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	_stamp.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
