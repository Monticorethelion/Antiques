extends CanvasLayer
## Story close-ups (P8): a full-screen "CG" for the season's key objects, drawn over the VN stage.
## A warm spotlight on velvet, the piece (or the crate lid) large, a title, and a handwritten card.
##   await PieceReveal.present("vase")        # also: "sugar_bowl", "crate_lid", "creamer", "set", "sketchbook"
## From .vn scripts: `call show_piece <kind>` (GameState opens it; the VN line underneath waits for it).

signal closed

const KINDS := {
	"sugar_bowl": {"items": ["larkspur_sugar_bowl"], "cap": "IN ROSALIND'S HATBOX", "title": "Larkspur 'Falls' Sugar Bowl",
		"sub": "Larkspur Pottery Works, 1927. River-green glaze, painted larkspurs.",
		"note": "One down.\nFour to go.\nDon't let Thorne see it.\n— R."},
	"crate_lid": {"items": [], "cap": "FROM A PALLET AT SECOND CHANCES", "title": "A crate lid, stencilled",
		"sub": "Grey pine, nail holes, thirty years of garage dust.",
		"note": "Kessler... like Dot?\nPellerin Storage receipts.\nUnit 31C. Every month.\nThirty years."},
	"creamer": {"items": ["larkspur_creamer"], "cap": "THE REYES FAMILY CHINA CABINET", "title": "Larkspur 'Falls' Creamer",
		"sub": "Given to a fourteen-year-old girl for washing brushes all summer, 1945.",
		"note": "\"For when it's needed.\"\n— Abuela Reyes"},
	"vase": {"items": ["larkspur_vase"], "cap": "UNIT 31C · THE L.P.W. CRATE", "title": "Larkspur Iris-Neck Vase",
		"sub": "Under thirty years of newspaper. Not a chip on it.",
		"note": "FOR DOT.\nI WAS ALWAYS GOING\nTO GIVE IT BACK.\n— K."},
	# rw9: the side hunt's find (data/story/rw9_sketchbook.vn) and the trade (rw9_vivian.vn)
	"sketchbook": {"items": ["agnes_sketchbook"], "cap": "RUTH BELLWEATHER'S SEWING ROOM", "title": "Agnes Thorne's Sketchbook",
		"sub": "Pencil and watercolour, 1927 to 1945. The Larkspur shapes, a girl at a basin, violets in threes.",
		"note": "Inside the cover:\nA.T. 1927\nLast page: 1945", "note_pos": Vector2(706, 236), "note_w": 200.0},
	"set": {"items": ["larkspur_teapot", "larkspur_creamer", "larkspur_sugar_bowl", "larkspur_cake_stand", "larkspur_vase"],
		"cap": "ONE TABLE · FIRST TIME IN NINETY-SIX YEARS", "title": "The Larkspur Set",
		"sub": "Teapot, creamer, sugar bowl, cake stand, vase. Painted by Agnes Thorne.",
		"note": ""},
}

var kind := "vase"
var _t := 0.0
var _a := 0.0
var _can_close := false
var _root: Control
var _fx: Control
var _arts: Array = []
var closing := false
var _back: ColorRect

func _center_stage() -> void:
	var vp := get_viewport().get_visible_rect().size
	offset = ((vp - Vector2(1280, 720)) * 0.5).round()

static func present(k: String) -> void:
	if not KINDS.has(k):
		return
	var tree := Engine.get_main_loop() as SceneTree
	var pr = load("res://scenes/hub/piece_reveal.gd").new()
	pr.kind = k
	tree.root.add_child(pr)
	await pr.closed

func _init() -> void:
	layer = 75
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("patina_modal")

func _ready() -> void:
	var d: Dictionary = KINDS[kind]
	# Tracker #7: the close-up is composed on a 1280x720 stage. On wider (or taller) phone screens it
	# used to sit left-aligned with the scene behind it peeking out. Centre the stage and fill the
	# whole screen behind it with the same dark velvet.
	var back := ColorRect.new()
	back.color = Color("#120e15")
	back.position = Vector2(-2000, -2000)
	back.size = Vector2(5280, 4720)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	back.gui_input.connect(_on_input)
	back.modulate.a = 0.0
	add_child(back)
	_back = back
	_root = Control.new()
	_root.position = Vector2.ZERO
	_root.size = Vector2(1280, 720)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_input)
	_root.modulate.a = 0.0
	add_child(_root)
	_fx = Control.new()
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	_root.add_child(_fx)
	var ids: Array = d.items
	var n := ids.size()
	var centre_x := 520.0 if str(d.note) != "" else 640.0
	if n == 1:
		_add_art(str(ids[0]), Vector2(centre_x, 330), 400.0)
	elif n > 1:
		var sizes := [250.0, 170.0, 190.0, 240.0, 300.0]
		var xs := [260.0, 450.0, 640.0, 830.0, 1030.0]
		for i in n:
			_add_art(str(ids[i]), Vector2(xs[i], 360 - (sizes[i] - 170.0) * 0.4), sizes[i])
	var cap := Palette.label(str(d.cap), Palette.font_ui_black, 16, Palette.BRASS_LIGHT)
	cap.position = Vector2(0, 556)
	cap.size = Vector2(1280 if str(d.note) == "" else 1040, 24)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(cap)
	var title := Palette.label(str(d.title), Palette.font_title_bold, 46, Palette.PAPER_LIGHT)
	title.position = Vector2(0, 580)
	title.size = cap.size + Vector2(0, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("shadow_offset_y", 3)
	_root.add_child(title)
	var sub := Palette.label(str(d.sub), Palette.font_body_italic, 20, Color(Palette.PAPER, 0.85))
	sub.position = Vector2(0, 640)
	sub.size = cap.size
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(sub)
	if str(d.note) != "":
		var note := PaperPanel.new()
		note.look = "note"
		note.pin = true
		note.padding = 22
		note.seed = 31
		note.position = d.get("note_pos", Vector2(930, 170))
		note.custom_minimum_size = Vector2(float(d.get("note_w", 290.0)), 0)
		note.rotation = 0.05 if not d.has("note_pos") else 0.08
		_root.add_child(note)
		var nl := Label.new()
		nl.text = str(d.note)
		nl.add_theme_font_override("font", Palette.font_hand)
		nl.add_theme_font_size_override("font_size", 30 if kind == "vase" else (22 if d.has("note_w") else 26))
		nl.add_theme_color_override("font_color", Color("#2c2a3a") if kind == "vase" else Color("#3a2c22"))
		note.add_child(nl)
	var pill := Palette.label("Tap to continue", Palette.font_ui_bold, 16, Color(Palette.PAPER, 0.7))
	pill.position = Vector2(0, 686)
	pill.size = Vector2(1280, 24)
	pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(pill)
	PSfx.play("chime", 0.9, -4.0)
	_center_stage()
	get_viewport().size_changed.connect(_center_stage)
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, 0.45)
	tw.parallel().tween_property(_back, "modulate:a", 1.0, 0.45)
	for i in _arts.size():
		var a: TextureRect = _arts[i]
		var t2 := create_tween()
		t2.tween_interval(0.25 + i * 0.14)
		t2.tween_property(a, "modulate:a", 1.0, 0.35)
		t2.parallel().tween_property(a, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	get_tree().create_timer(0.8).timeout.connect(func(): _can_close = true)

func _add_art(id: String, centre: Vector2, px: float) -> void:
	var tr := TextureRect.new()
	if kind != "crate_lid":
		tr.texture = ItemDB.art(id)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size = Vector2(px, px)
	tr.position = centre - tr.size * 0.5
	tr.pivot_offset = tr.size * 0.5
	tr.scale = Vector2(0.86, 0.86)
	tr.modulate.a = 0.0
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(tr)
	_arts.append(tr)

func _process(d: float) -> void:
	_t += d
	_fx.queue_redraw()

func _draw_fx() -> void:
	var ci := _fx
	# velvet-dark room
	ci.draw_rect(Rect2(0, 0, 1280, 720), Color("#16121a"))
	var top := PackedColorArray([Color("#2a1e26"), Color("#2a1e26"), Color("#0e0b10"), Color("#0e0b10")])
	ci.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(1280, 0), Vector2(1280, 720), Vector2(0, 720)]), top)
	var d: Dictionary = KINDS[kind]
	var cx := 520.0 if str(d.note) != "" else 640.0
	# god-ray cone from above
	var sway := sin(_t * 0.6) * 10.0
	ci.draw_polygon(PackedVector2Array([Vector2(cx - 70 + sway, -10), Vector2(cx + 70 + sway, -10), Vector2(cx + 330, 560), Vector2(cx - 330, 560)]),
		PackedColorArray([Color(1, 0.86, 0.6, 0.16), Color(1, 0.86, 0.6, 0.16), Color(1, 0.86, 0.6, 0.0), Color(1, 0.86, 0.6, 0.0)]))
	Palette.draw_glow(ci, Vector2(cx, 360), 380, Color(1.0, 0.82, 0.5, 0.26), 40)
	# a cloth / table edge the piece sits on
	var ty := 500.0
	ci.draw_colored_polygon(PackedVector2Array([Vector2(cx - 470, ty), Vector2(cx + 470, ty), Vector2(cx + 560, 560), Vector2(cx - 560, 560)]),
		Color("#5a2c34") if kind != "crate_lid" else Color("#4a3426"))
	ci.draw_line(Vector2(cx - 470, ty), Vector2(cx + 470, ty), Color(1, 0.85, 0.6, 0.35), 2.0)
	Palette.draw_glow(ci, Vector2(cx, ty + 4), 300, Color(0, 0, 0, 0.35), 6)
	if kind == "crate_lid":
		_draw_lid(ci, Vector2(cx, 340))
	elif kind == "vase":
		# crumpled newspaper and the crate rim behind the vase
		for i in 7:
			var a := float(i) / 7.0 * PI + 0.2
			var p := Vector2(cx, 470) + Vector2(cos(a) * 170, -abs(sin(a)) * 40)
			ci.draw_circle(p, 34 + (i % 3) * 6, Color("#cfc6b0"))
			ci.draw_arc(p, 34 + (i % 3) * 6, 0, TAU, 20, Color(Palette.INK, 0.4), 2.0)
			ci.draw_line(p + Vector2(-16, -6), p + Vector2(14, -2), Color(Palette.INK, 0.25), 2.0)
		var cr := Rect2(cx - 230, 456, 460, 60)
		ci.draw_rect(cr, Color("#8a6a48"))
		ci.draw_rect(cr, Palette.INK, false, 3.0)
		ci.draw_string(Palette.font_ui_black, Vector2(cx - 214, 500), "L.P.W.", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("#1e1a18", 0.75))
		ci.draw_string(Palette.font_ui_black, Vector2(cx + 96, 498), "FRAGILE", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#1e1a18", 0.6))
	elif kind == "sugar_bowl":
		# hatbox and tissue
		var hb := Rect2(cx - 220, 430, 440, 90)
		ci.draw_rect(hb, Color("#c46a5a"))
		ci.draw_rect(Rect2(hb.position, Vector2(hb.size.x, 16)), Color("#e08a78"))
		ci.draw_rect(hb, Palette.INK, false, 3.0)
		for i in 6:
			var p := Vector2(cx - 180 + i * 72, 440)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-30, 0), p + Vector2(0, -40 - (i % 2) * 14), p + Vector2(34, 0)]), Color("#f4ead7", 0.9))
	elif kind == "set":
		# a glass-case shelf line
		ci.draw_rect(Rect2(140, 470, 1000, 14), Color("#c9a24a"))
		ci.draw_rect(Rect2(140, 470, 1000, 14), Palette.INK, false, 2.0)
		var card := Rect2(560, 492, 160, 44)
		ci.draw_rect(card, Palette.PAPER)
		ci.draw_rect(card, Palette.INK, false, 2.0)
		ci.draw_string(Palette.font_hand, Vector2(574, 522), "Agnes Thorne, 1927", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Palette.INK)
	# dust motes in the beam
	for i in 22:
		var s := float(i) * 12.9898
		var px := cx + sin(s) * 260.0 + sin(_t * 0.3 + s) * 30.0
		var py := fmod(500.0 - _t * (8.0 + float(i % 5) * 3.0) + float(i) * 37.0, 520.0)
		ci.draw_circle(Vector2(px, py), 1.6 + float(i % 3) * 0.6, Color(1, 0.9, 0.7, 0.35))
	# vignette
	for k in 6:
		var w := 60.0 + k * 22.0
		ci.draw_rect(Rect2(-w + 60, -w + 60, 1280 + 2 * w - 120, 720 + 2 * w - 120), Color(0, 0, 0, 0.07), false, w * 0.5)

func _draw_lid(ci: CanvasItem, c: Vector2) -> void:
	ci.draw_set_transform(c, -0.05, Vector2.ONE)
	var r := Rect2(-300, -130, 600, 260)
	ci.draw_rect(Rect2(r.position + Vector2(10, 14), r.size), Color(0, 0, 0, 0.4))
	ci.draw_rect(r, Color("#9c8c74"))
	for i in 4:
		var pr := Rect2(r.position.x, r.position.y + i * 65, r.size.x, 65)
		ci.draw_rect(pr, Color("#a8987e") if i % 2 == 0 else Color("#958569"))
		ci.draw_line(pr.position + Vector2(0, 65), pr.position + Vector2(600, 65), Color(Palette.INK, 0.5), 2.0)
		for k in 3:
			var gy := pr.position.y + 16 + k * 16
			ci.draw_line(Vector2(r.position.x + 20 + k * 30, gy), Vector2(r.end.x - 40 - k * 50, gy + 3), Color(Palette.INK, 0.12), 1.5)
	for p in [Vector2(-280, -110), Vector2(280, -110), Vector2(-280, 110), Vector2(280, 110), Vector2(0, -110), Vector2(0, 110)]:
		ci.draw_circle(p, 5, Color("#4a4440"))
	ci.draw_rect(r, Palette.INK, false, 4.0)
	var ink := Color("#1e1a18", 0.78)
	ci.draw_string(Palette.font_title_black, Vector2(-170, -20), "L.P.W.", HORIZONTAL_ALIGNMENT_LEFT, -1, 84, ink)
	ci.draw_string(Palette.font_ui_black, Vector2(-170, 30), "FRAGILE  ·  THIS SIDE UP", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, ink)
	ci.draw_string(Palette.font_ui_black, Vector2(-170, 76), "DELIVER K. KESSLER, RIDGE RD.", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ink)
	ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _on_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _can_close:
		_close()

## Taps anywhere close the close-up (checked before the GUI, so nothing underneath can swallow them).
func _input(e: InputEvent) -> void:
	var tap: bool = (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed) or e.is_action_pressed("ui_accept")
	if tap:
		get_viewport().set_input_as_handled()
		if _can_close:
			_close()

func close_now() -> void:
	_can_close = true
	_close()

func _close() -> void:
	if not _can_close or closing:
		return
	_can_close = false
	closing = true
	_a = 1.0
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(_back, "modulate:a", 0.0, 0.3)
	await tw.finished
	closed.emit()
	queue_free()
