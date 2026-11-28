extends Control
## UI kit gallery — every widget in one place (used by tests/shots/p1_ui_kit.gd and for review).
## Open directly: res://ui/gallery/gallery.tscn

var top_bar: TopBar

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := _Desk.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	top_bar = TopBar.new()
	top_bar.title = "UI Kit"
	top_bar.show_back = true
	top_bar.back_pressed.connect(func(): Toast.show_toast("Back pressed", "info", "back"))
	add_child(top_bar)

	# --- column 1: paper panels ---------------------------------------------
	var p1 := PaperPanel.new()
	p1.position = Vector2(36, 112)
	p1.size = Vector2(380, 170)
	p1.seed = 3
	var v1 := VBoxContainer.new()
	p1.add_child(v1)
	v1.add_child(Palette.label("PaperPanel · plain", Palette.font_title_bold, 26))
	var t1 := RichTextLabel.new()
	t1.bbcode_enabled = true
	t1.fit_content = true
	t1.text = "Deckled edges, soft shadow and a little paper grain. Lora body text, [i]with italics[/i] and [b]bold[/b]."
	t1.add_theme_font_size_override("normal_font_size", 19)
	v1.add_child(t1)
	add_child(p1)

	var p2 := PaperPanel.new()
	p2.look = "card"
	p2.tape = true
	p2.position = Vector2(36, 304)
	p2.size = Vector2(380, 160)
	p2.seed = 9
	p2.rotation = -0.012
	var v2 := VBoxContainer.new()
	p2.add_child(v2)
	v2.add_child(Palette.label("look = \"card\", tape", Palette.font_title_bold, 24))
	v2.add_child(Palette.label("Printed inner rule for formal cards:\ndeeds, receipts, item cards.", Palette.font_ui_semibold, 18, Palette.INK_SOFT))
	add_child(p2)

	var p3 := PaperPanel.new()
	p3.look = "note"
	p3.pin = true
	p3.paper_color = Color("#f8f0d8")
	p3.position = Vector2(46, 488)
	p3.size = Vector2(360, 200)
	p3.seed = 21
	p3.rotation = 0.015
	p3.padding = 30
	var v3 := VBoxContainer.new()
	v3.add_theme_constant_override("separation", 0)
	p3.add_child(v3)
	var hand := Palette.label("look = \"note\", pin\nHollis Bluebird teacup — saw\none at June's for $38. Chip\non the rim = half that.", Palette.font_hand, 25, Palette.INK)
	hand.add_theme_constant_override("line_spacing", 1)
	v3.add_child(hand)
	add_child(p3)

	# --- column 2: brass buttons ------------------------------------------
	var col2 := VBoxContainer.new()
	col2.position = Vector2(452, 112)
	col2.add_theme_constant_override("separation", 12)
	add_child(col2)
	col2.add_child(_cap("BrassButton"))
	var variants := [["Buy it", "teal", "bag"], ["Haggle", "wood", "speech"], ["Sell", "money", "coin"], ["Walk away", "rose", ""], ["Appraise", "plum", "search"], ["Paper", "paper", ""]]
	for v in variants:
		var b := BrassButton.make(v[0], v[1], 250, 64)
		b.icon_name = v[2]
		col2.add_child(b)
	var dis := BrassButton.make("Disabled", "wood", 250, 64)
	dis.disabled = true
	col2.add_child(dis)

	# --- column 3: icons, tags, meters, inputs ------------------------------
	var sheet := PaperPanel.new()
	sheet.look = "card"
	sheet.position = Vector2(730, 104)
	sheet.size = Vector2(524, 596)
	sheet.padding = 22
	sheet.seed = 31
	add_child(sheet)
	var col3 := VBoxContainer.new()
	col3.add_theme_constant_override("separation", 6)
	sheet.add_child(col3)
	col3.add_child(_cap("IconButton", true))
	var icons := HBoxContainer.new()
	icons.add_theme_constant_override("separation", 4)
	col3.add_child(icons)
	for pair in [["history", "Log"], ["auto", "Auto"], ["skip", "Skip"], ["gear", "Options"], ["search", "Inspect"], ["home", "Hub"]]:
		var ib := IconButton.make(pair[0], pair[1], 54)
		icons.add_child(ib)
	var tg := icons.get_child(1) as IconButton
	tg.toggle_mode = true
	tg.button_pressed = true
	col3.add_child(_cap("PriceTag", true))
	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 8)
	tags.custom_minimum_size = Vector2(0, 132)
	col3.add_child(tags)
	var pt1 := PriceTag.make(45)
	tags.add_child(pt1)
	var pt2 := PriceTag.make(120)
	pt2.old_price = 160
	tags.add_child(pt2)
	var pt3 := PriceTag.make(0, "SOLD")
	pt3.tag_color = Color("#f3c9b8")
	pt3.ink = Palette.DANGER
	tags.add_child(pt3)
	var pt4 := PriceTag.make(1250)
	tags.add_child(pt4)
	col3.add_child(_cap("StatBar · HSlider · LineEdit", true))
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 20)
	col3.add_child(bars)
	var sb1 := StatBar.make("Condition", 72, Palette.SAGE)
	sb1.custom_minimum_size = Vector2(225, 46)
	bars.add_child(sb1)
	var sb2 := StatBar.make("Grime", 40, Palette.SAGE, true)
	sb2.custom_minimum_size = Vector2(225, 46)
	bars.add_child(sb2)
	var sl := HSlider.new()
	sl.value = 60
	sl.custom_minimum_size = Vector2(470, 44)
	col3.add_child(sl)
	var le := LineEdit.new()
	le.text = "Handwritten input"
	le.custom_minimum_size = Vector2(470, 60)
	col3.add_child(le)

func _cap(t: String, on_paper := false) -> Label:
	return Palette.label(t.to_upper(), Palette.font_ui_black, 14, Palette.ROSE.darkened(0.2) if on_paper else Palette.PAPER_LIGHT)

## Wooden desk backdrop for the gallery.
class _Desk extends Control:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Palette.WOOD)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 60:
			var y := rng.randf_range(0, size.y)
			var pts := PackedVector2Array()
			var ph := rng.randf() * TAU
			for k in 41:
				var x := size.x * k / 40.0
				pts.append(Vector2(x, y + sin(ph + x * 0.008) * 6.0))
			draw_polyline(pts, Color(Palette.WOOD_DARK, rng.randf_range(0.15, 0.4)), rng.randf_range(1, 3), true)
		for i in 10:
			draw_rect(Rect2(Vector2.ZERO, size).grow(-i * 18), Color(Palette.INK, 0.035), false, 18)
