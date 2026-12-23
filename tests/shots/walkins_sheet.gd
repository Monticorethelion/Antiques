extends "res://tools/shot_script_base.gd"
## Walk-in shoppers + Mr. Ambrose Pell: a neutral lineup beside two existing customers for scale,
## then expression sheets for ambrose and two walk-ins. Portraits come from art/customers/_src/gen_walkins.py.

const NEW := ["walkin_a", "walkin_b", "walkin_c", "walkin_d", "walkin_e", "walkin_f", "walkin_g", "walkin_h", "ambrose"]
const REF := ["mabel", "kenji"]
const EXPRS := ["neutral", "smile", "laugh", "worried", "annoyed", "surprised", "thinking"]

var layer: CanvasLayer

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
	var tex: Texture2D = load("res://art/customers/%s/%s.svg" % [id, expr])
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
	else:
		t.texture = tex
	t.position = pos
	layer.add_child(t)
	t.size = (region.size if region.size.x > 0 else PersonArt.CANVAS) * sc

func run() -> void:
	# (a) neutral lineup in two rows, true relative scale: mabel + kenji (existing) bracket the nine new
	# portraits; each row's feet are cropped at the same baseline so head sizes compare directly
	await _clear()
	var ids: Array = [REF[0]] + NEW + [REF[1]]
	var sc := 0.4
	for i in ids.size():
		var row := 0 if i < 6 else 1
		var k := i if i < 6 else i - 6
		var x := -20 + k * 212 + (106 if row == 1 else 0)
		_portrait(ids[i], "neutral", Vector2(x, row * 356), sc, Rect2(150, 70, 600, 760))
		_label(ids[i], Vector2(x + 90, 300 + row * 356), 18)
	await frames(3)
	await shot("lineup_neutral")
	# (b) at VN display scale (0.8): a few new faces against existing customers for head size / line weight
	await _clear(Color("#cdb48e"))
	var vn := ["hank", "walkin_b", "ambrose", "walkin_e", "priya", "walkin_h"]
	for i in vn.size():
		_portrait(vn[i], "neutral", Vector2(-250 + i * 225, 0), 0.8)
	await frames(3)
	await shot("lineup_vn_scale")
	# (c) expression sheets, head-to-waist crop, 4 + 3 grid
	for id in ["ambrose", "walkin_a", "walkin_h"]:
		await _clear()
		for j in EXPRS.size():
			var col := j % 4
			var row := j / 4
			var x := 8 + col * 318 + (159 if row == 1 else 0)
			var y := 6 + row * 357
			_portrait(id, EXPRS[j], Vector2(x + 14, y), 0.5, Rect2(160, 50, 580, 620))
			_label(EXPRS[j], Vector2(x + 18, y + 306), 20)
		_label(id.to_upper(), Vector2(1060, 660), 30)
		await frames(3)
		await shot("expr_" + id)
	if layer:
		layer.queue_free()
