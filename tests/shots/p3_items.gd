extends "res://tools/shot_script_base.gd"
## P3: item art review. Contact sheets of every item (built in code) + 512px close-ups.

var layer: CanvasLayer

func _bg(root: Control) -> void:
	var bg := ColorRect.new()
	bg.color = Color("#efe3c8")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

func _fresh() -> Control:
	if layer:
		layer.queue_free()
	layer = CanvasLayer.new()
	layer.layer = 50
	tree.root.add_child(layer)
	var root := Control.new()
	root.size = Vector2(1280, 720)
	layer.add_child(root)
	_bg(root)
	return root

func _label(t: String, size: int, col := Color("#3b2a20"), font: Font = null) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font if font else Palette.font_hand)
	l.add_theme_font_size_override("font_size", size + 4)
	l.add_theme_constant_override("line_spacing", -4)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

## True when `t` wraps into at most two lines of width `w` at font size `fs` (no word wider than w).
func _fits(t: String, fs: int, w: float) -> bool:
	var f: Font = Palette.font_hand
	var lines := 1
	var cur := 0.0
	var space := f.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	for word in t.split(" "):
		var ww := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if ww > w:
			return false
		if cur == 0.0:
			cur = ww
		elif cur + space + ww <= w:
			cur += space + ww
		else:
			lines += 1
			cur = ww
	return lines <= 2

func run() -> void:
	GameState.load_preset("midgame")
	await wait(0.5)
	var ids: Array = ItemDB.all_ids()
	ids.sort_custom(func(a, b):
		var da: Dictionary = ItemDB.get_def(a)
		var db: Dictionary = ItemDB.get_def(b)
		if da.category != db.category: return ItemDB.CATEGORIES.find(da.category) < ItemDB.CATEGORIES.find(db.category)
		return str(a) < str(b))
	# --- contact sheets: 8 x 3 cells of 160 x 236 at 128 px art (the in-game list size) -----------
	var per := 24
	var page := 0
	while page * per < ids.size():
		var root := _fresh()
		for i in range(page * per, mini(ids.size(), (page + 1) * per)):
			var k := i - page * per
			var cell := Vector2((k % 8) * 160, (k / 8) * 236 + 10)
			var card := Panel.new()
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("#f8f0de")
			sb.border_color = Color(0.23, 0.16, 0.12, 0.25)
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(6)
			sb.shadow_color = Color(0.23, 0.16, 0.12, 0.12)
			sb.shadow_size = 3
			sb.shadow_offset = Vector2(1, 2)
			card.add_theme_stylebox_override("panel", sb)
			card.position = cell + Vector2(5, 0)
			card.size = Vector2(150, 222)
			card.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(card)
			var tr := TextureRect.new()
			tr.texture = ItemDB.art(ids[i])
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.position = cell + Vector2(16, 4)
			tr.size = Vector2(128, 128)
			root.add_child(tr)
			var d: Dictionary = ItemDB.get_def(ids[i])
			# name: padded inside the card and shrunk until it fits on two lines
			var nm := str(d.name)
			var fs := 18
			while fs > 13 and not _fits(nm, fs, 128.0):
				fs -= 1
			var l := _label(nm, fs - 4)
			l.position = cell + Vector2(16, 132)
			l.size = Vector2(128, 50)
			l.max_lines_visible = 2
			l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			root.add_child(l)
			var l2 := _label("$%d  %s" % [d.base_value, "★".repeat(d.rarity)], 11, Color("#4f8a4b"), Palette.font_ui_semibold)
			l2.autowrap_mode = TextServer.AUTOWRAP_OFF
			l2.position = cell + Vector2(14, 181)
			l2.size = Vector2(132, 20)
			root.add_child(l2)
			var l3 := _label(ItemDB.category_label(d.category), 9, Color("#8a7a6a"), Palette.font_title_italic)
			l3.autowrap_mode = TextServer.AUTOWRAP_OFF
			l3.position = cell + Vector2(14, 199)
			l3.size = Vector2(132, 20)
			root.add_child(l3)
		await wait(0.6)
		await shot("gallery_%d" % (page + 1))
		page += 1
	# --- small size check: everything at 64 px (list thumbnails in other parts) --------------------
	var root2 := _fresh()
	for i in ids.size():
		var tr := TextureRect.new()
		tr.texture = ItemDB.thumb(ids[i], 64)
		tr.position = Vector2(18 + (i % 18) * 70, 30 + (i / 18) * 130)
		tr.size = Vector2(64, 64)
		root2.add_child(tr)
	await wait(0.5)
	await shot("thumbs_64px")
	# --- close-ups at 512 px, two per frame -------------------------------------------------------
	var close := ["larkspur_teapot", "larkspur_vase", "hollis_bluebird_teapot", "tin_robot", "odette_atomiser",
		"mahogany_secretary", "pocket_watch", "marguerite_brooch", "tube_radio", "river_landscape",
		"ridgeway_jack_plane", "ridgeway_hand_drill", "typewriter", "duck_decoy", "cobbler_boot_sign", "schoolhouse_clock",
		"merriweather_vol2", "merriweather_vol3"]
	for j in range(0, close.size(), 2):
		var root3 := _fresh()
		for k in 2:
			var id: String = close[j + k]
			var tr := TextureRect.new()
			tr.texture = ItemDB.art(id)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.position = Vector2(64 + k * 640, 40)
			tr.size = Vector2(512, 512)
			root3.add_child(tr)
			var d: Dictionary = ItemDB.get_def(id)
			var l := _label("%s — %s, %s" % [d.name, d.maker, d.era], 20)
			l.position = Vector2(20 + k * 640, 600)
			l.size = Vector2(600, 80)
			root3.add_child(l)
		await wait(0.5)
		await shot("closeup_%s_%s" % [close[j], close[j + 1]])
	# --- every set laid out together ----------------------------------------------------------------
	var root4 := _fresh()
	var y := 6.0
	var sids: Array = ItemDB.sets().keys()
	for s in sids.size():
		var sd: Dictionary = ItemDB.get_set(sids[s])
		var col := s % 2
		var row := s / 2
		var x0 := 10.0 + col * 640
		var y0 := 8.0 + row * 142
		var l := _label("%s  ×%.1f" % [sd.name, sd.multiplier], 15)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.position = Vector2(x0, y0)
		l.size = Vector2(620, 24)
		root4.add_child(l)
		for p in sd.pieces.size():
			var tr := TextureRect.new()
			tr.texture = ItemDB.thumb(sd.pieces[p], 128)
			tr.position = Vector2(x0 + p * 118, y0 + 22)
			tr.size = Vector2(112, 112)
			root4.add_child(tr)
	await wait(0.5)
	await shot("all_sets")
	layer.queue_free()
