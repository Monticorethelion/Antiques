extends "res://tools/shot_script_base.gd"
## Review sheet for the round-3 item art: the 23 new pieces at 128 px (in-game list size), next to a row
## of existing items for comparison, then a few 512 px close-ups and the Quiet Lantern set together.

const NEW_IDS := ["stand_mixer", "chrome_toaster", "desk_fan", "transistor_radio", "record_player", "jazz_records",
	"parlor_violin", "bankers_lamp", "hurricane_lamp", "patchwork_quilt", "lace_tablecloth", "baseball_glove",
	"tennis_racket", "board_game", "stamp_album", "silver_dollar_set", "pocket_knife",
	"lantern_gavel", "lantern_apron", "lantern_ring", "lantern_cipher", "lantern_lamp", "lantern_minutes"]
const COMPARE := ["railway_lantern", "tube_radio", "typewriter", "signet_ring", "leather_satchel", "mantel_clock",
	"cast_iron_skillet", "teddy_bear"]
const CLOSE := ["stand_mixer", "desk_fan", "parlor_violin", "tennis_racket", "lantern_cipher", "lantern_minutes",
	"lantern_lamp", "lantern_ring"]

var layer: CanvasLayer

func _fresh() -> Control:
	if layer:
		layer.queue_free()
	layer = CanvasLayer.new()
	layer.layer = 50
	tree.root.add_child(layer)
	var root := Control.new()
	root.size = Vector2(1280, 720)
	layer.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color("#efe3c8")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	return root

func _label(t: String, size: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", Palette.font_hand)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color("#3b2a20"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.max_lines_visible = 2
	return l

func _cell(root: Control, id: String, pos: Vector2, faded := false) -> void:
	var card := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#e6dcc4") if faded else Color("#f8f0de")
	sb.border_color = Color(0.23, 0.16, 0.12, 0.25)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	card.add_theme_stylebox_override("panel", sb)
	card.position = pos + Vector2(5, 0)
	card.size = Vector2(150, 180)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card)
	var tr := TextureRect.new()
	tr.texture = ItemDB.art(id)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.position = pos + Vector2(16, 4)
	tr.size = Vector2(128, 128)
	root.add_child(tr)
	var d: Dictionary = ItemDB.get_def(id)
	var l := _label(str(d.get("name", id)), 14)
	l.position = pos + Vector2(12, 134)
	l.size = Vector2(136, 44)
	root.add_child(l)

func run() -> void:
	await wait(0.5)
	# --- page 1 + 2: the new items at 128 px (8 x 3 grid of 160 x 190 cells) ----------------------
	var pages := [NEW_IDS.slice(0, 16), NEW_IDS.slice(16) + COMPARE]
	for p in pages.size():
		var root := _fresh()
		var ids: Array = pages[p]
		for i in ids.size():
			_cell(root, ids[i], Vector2((i % 8) * 160, (i / 8) * 190 + 8), not NEW_IDS.has(ids[i]))
		await wait(0.6)
		await shot("new_items_128px_%d" % (p + 1))
	# --- close-ups at 512 px, two per frame --------------------------------------------------------
	for j in range(0, CLOSE.size(), 2):
		var root3 := _fresh()
		for k in 2:
			var id: String = CLOSE[j + k]
			var tr := TextureRect.new()
			tr.texture = ItemDB.art(id)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.position = Vector2(64 + k * 640, 40)
			tr.size = Vector2(512, 512)
			root3.add_child(tr)
			var d: Dictionary = ItemDB.get_def(id)
			var l := _label("%s — %s" % [d.get("name", id), d.get("era", "")], 20)
			l.position = Vector2(20 + k * 640, 600)
			l.size = Vector2(600, 80)
			root3.add_child(l)
		await wait(0.5)
		await shot("closeup_%s_%s" % [CLOSE[j], CLOSE[j + 1]])
	# --- the Quiet Lantern regalia as a set, at 160 px -----------------------------------------------
	var root4 := _fresh()
	var lan := NEW_IDS.slice(17)
	for i in lan.size():
		var tr := TextureRect.new()
		tr.texture = ItemDB.thumb(lan[i], 160)
		tr.position = Vector2(60 + i * 196, 200)
		tr.size = Vector2(160, 160)
		root4.add_child(tr)
	var t := _label("The Order of the Quiet Lantern", 28)
	t.position = Vector2(0, 120)
	t.size = Vector2(1280, 50)
	root4.add_child(t)
	await wait(0.5)
	await shot("quiet_lantern_set")
	layer.queue_free()
