extends PModal
## What's sold since you last looked (2026-12-22): one line a piece, from the green tickets in the booth. Closes with
## "clear" (tickets put away), "stock" (put away, and go and fill the gaps) or null (leave the tickets up).

const LY := preload("res://scenes/booth/layout.gd")

func _init() -> void:
	super()
	panel_size = Vector2(620, 0)

func _build() -> void:
	panel.padding = 26
	var l: Array = LY.data().sold
	var tot := 0
	for t in l:
		tot += int(t.price)
	body.add_child(heading("Sold: %s" % Palette.money_str(tot)))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(560, minf(360.0, l.size() * 62.0))
	body.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	preload("res://ui/scroll_fade.gd").on(sc)
	for k in range(l.size() - 1, -1, -1):
		var t: Dictionary = l[k]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		h.mouse_filter = Control.MOUSE_FILTER_PASS
		var a := TextureRect.new()
		a.texture = ItemDB.thumb(str(t.id), 128)
		a.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		a.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		a.custom_minimum_size = Vector2(56, 56)
		h.add_child(a)
		var n := int(t.get("n", 1))
		var nm := Palette.label(str(ItemDB.get_def(str(t.id)).get("name", "")) + (" and %d more" % (n - 1) if n > 1 else ""), Palette.font_ui_bold, 20, Palette.INK)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(nm)
		var p := Palette.label(Palette.money_str(int(t.price)), Palette.font_hand, 28, Palette.ink(Palette.MONEY))
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(p)
		v.add_child(h)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	var ok := BrassButton.make("Clear the tickets", "paper", 240, 66)
	ok.font_size = 20
	ok.pressed.connect(func(): close("clear"))
	row.add_child(ok)
	var st := BrassButton.make("Fill the gaps", "teal", 240, 66)
	st.icon_name = "bag"
	st.font_size = 20
	st.pressed.connect(func(): close("stock"))
	row.add_child(st)
	body.add_child(row)
