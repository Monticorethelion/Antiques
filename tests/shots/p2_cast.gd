extends "res://tools/shot_script_base.gd"
## P2: cast lineup (all neutral, true relative scale/baseline) and one expression sheet per character.

const CAST := ["dot", "benny", "vivian", "gus", "marisol", "ike", "june"]
const EXPRS := ["neutral", "smile", "laugh", "worried", "annoyed", "surprised", "thinking"]

var layer: CanvasLayer

## Fonts are read straight from the .ttf so this script works even when the fonts were not imported.
func _font(file: String) -> Font:
	var ff := FontFile.new()
	if ff.load_dynamic_font("res://fonts/" + file) == OK:
		return ff
	return ThemeDB.fallback_font

func _clear(col := Color("#e9dcc4")) -> void:
	if layer:
		layer.queue_free()
		await frames(1)
	layer = CanvasLayer.new()
	layer.layer = 100
	tree.root.add_child(layer)
	var bg := ColorRect.new()
	bg.color = col
	bg.size = Vector2(1280, 720)
	layer.add_child(bg)

func _label(text: String, pos: Vector2, sz := 22) -> void:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_override("font", _font("Nunito-Variable.ttf"))
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", Color("#3b2a20"))
	layer.add_child(l)

func _portrait(id: String, expr: String, pos: Vector2, sc: float, region := Rect2()) -> void:
	var tex: Texture2D = load("res://art/characters/%s/%s.svg" % [id, expr])
	check(tex != null, "portrait loads: %s/%s" % [id, expr])
	if tex == null:
		return
	check(tex.get_width() == 900 and tex.get_height() == 1400, "portrait 900x1400: %s/%s" % [id, expr])
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	if region.size.x > 0:
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = region
		t.texture = at
		t.size = region.size * sc
	else:
		t.texture = tex
		t.size = PersonArt.CANVAS * sc
	t.position = pos
	layer.add_child(t)
	t.size = (region.size if region.size.x > 0 else PersonArt.CANVAS) * sc

func run() -> void:
	# (a) lineup, bottoms aligned at the screen bottom like the VN stage
	await _clear()
	var sc := 0.52
	for i in CAST.size():
		_portrait(CAST[i], "neutral", Vector2(-98 + i * 178, 720 - 900 * sc + 30), sc)
	await frames(3)
	await shot("lineup_neutral")
	# lineup at VN display scale (0.8), two rows of overlap for head-size/baseline check
	await _clear(Color("#cdb48e"))
	for i in CAST.size():
		_portrait(CAST[i], "neutral", Vector2(-240 + i * 190, 720 - 720 + 70), 0.8)
	await frames(3)
	await shot("lineup_vn_scale")
	# (b2) lineup in each character's signature gesture (round 4 pose rig)
	await _clear()
	var sig := {"dot": "thinking", "benny": "smile", "vivian": "annoyed", "gus": "smile", "marisol": "worried", "ike": "thinking", "june": "thinking"}
	for i in CAST.size():
		_portrait(CAST[i], sig[CAST[i]], Vector2(-98 + i * 178, 720 - 900 * sc + 30), sc)
	await frames(3)
	await shot("lineup_gestures")
	# (c) expression sheets: head-to-waist crop (round 4: gestures/arms live in the torso too), 4 + 3 grid
	for id in CAST:
		await _clear()
		for j in EXPRS.size():
			var col := j % 4
			var row := j / 4
			var x := 8 + col * 318 + (159 if row == 1 else 0)
			var y := 6 + row * 357
			# round 5 framing: crown ~y110, chin ~y410, gestures above y560 -> show the VN-visible zone
			_portrait(id, EXPRS[j], Vector2(x + 14, y), 0.5, Rect2(160, 50, 580, 620))
			_label(EXPRS[j], Vector2(x + 18, y + 306), 20)
		_label(id.to_upper(), Vector2(1110, 660), 30)
		await frames(3)
		await shot("expr_" + id)
	if layer:
		layer.queue_free()
