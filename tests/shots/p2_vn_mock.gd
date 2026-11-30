extends "res://tools/shot_script_base.gd"
## P2: mock VN compositions (background + two portraits + plain translucent dialogue box)
## to judge how cast and backgrounds read together. Portraits use the VN stage metrics
## (600x900 canvas at 0.8, base_y = +70); the right-hand speaker is mirrored to face centre.

var layer: CanvasLayer

## Fonts are read straight from the .ttf so this script works even when the fonts were not imported.
func _font(file: String) -> Font:
	var ff := FontFile.new()
	if ff.load_dynamic_font("res://fonts/" + file) == OK:
		return ff
	return ThemeDB.fallback_font

func _clear() -> void:
	if layer:
		layer.queue_free()
		await frames(1)
	layer = CanvasLayer.new()
	layer.layer = 100
	tree.root.add_child(layer)

func _tex(path: String) -> Texture2D:
	var t: Texture2D = load(path)
	check(t != null, "loads " + path)
	return t

## Scene lighting applied to portraits (suggested for the VN engine: tint portraits per background).
const LIGHT := {
	"golden": Color(1.0, 0.95, 0.86),
	"interior": Color(1.0, 0.97, 0.92),
	"night": Color(0.62, 0.68, 0.9),
}
var light := Color(1, 1, 1)

func _portrait(id: String, expr: String, cx: float, flip: bool, dim: bool) -> void:
	var t := TextureRect.new()
	t.texture = _tex("res://art/characters/%s/%s.svg" % [id, expr])
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.size = Vector2(480, 720)
	t.position = Vector2(cx - 240, 70)
	t.flip_h = flip
	t.modulate = light
	if dim:
		t.modulate = light * Color(0.84, 0.82, 0.86)
	layer.add_child(t)

func _box(speaker: String, text: String, col: Color) -> void:
	var box := ColorRect.new()
	box.color = Color(0.957, 0.918, 0.843, 0.95)
	box.position = Vector2(60, 520)
	box.size = Vector2(1160, 180)
	layer.add_child(box)
	var tab := ColorRect.new()
	tab.color = col
	tab.position = Vector2(90, 500)
	tab.size = Vector2(200, 40)
	layer.add_child(tab)
	var n := Label.new()
	n.text = speaker
	n.position = Vector2(106, 503)
	n.add_theme_font_override("font", _font("Nunito-Variable.ttf"))
	n.add_theme_font_size_override("font_size", 24)
	layer.add_child(n)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.position = Vector2(100, 556)
	l.size = Vector2(1080, 130)
	l.add_theme_font_override("font", _font("Lora-Variable.ttf"))
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", Color("#3b2a20"))
	layer.add_child(l)

func _scene(bg: String, a: Array, b: Array, speaker: String, text: String, col: Color, name: String) -> void:
	await _clear()
	light = LIGHT["night"] if bg.begins_with("night") else (LIGHT["golden"] if bg in ["mall_exterior", "storage_facility"] else LIGHT["interior"])
	var t := TextureRect.new()
	t.texture = _tex("res://art/backgrounds/%s.svg" % bg)
	t.size = Vector2(1280, 720)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	layer.add_child(t)
	_portrait(a[0], a[1], 1280 * 0.3, false, a[2])
	_portrait(b[0], b[1], 1280 * 0.7, true, b[2])
	_box(speaker, text, col)
	await frames(3)
	await shot(name)

func run() -> void:
	await _scene("mall_interior", ["dot", "smile", false], ["benny", "laugh", true], "Dot",
		"Rosalind kept that booth for thirty-one years. Don't let Benny talk you into selling the shelves.",
		Color("#8fa58a"), "vn_mall_dot_benny")
	await _scene("storage_facility", ["gus", "laugh", false], ["vivian", "annoyed", true], "Vivian",
		"Two hundred. And Gus, do try to keep the patter under a gallop this time.",
		Color("#c46a5a"), "vn_auction_gus_vivian")
	await _scene("estate_house", ["marisol", "smile", true], ["june", "thinking", false], "June",
		"Hm. Larkspur glaze, or a very good copy. Turn it over for me, would you, dear?",
		Color("#6b4a6e"), "vn_estate_marisol_june")
	await _scene("thrift_store", ["ike", "annoyed", false], ["benny", "surprised", true], "Ike",
		"Dig bin's a dollar a scoop. No, Benny, the scoop is not for sale.",
		Color("#2f6f73"), "vn_thrift_ike_benny")
	await _scene("night_street", ["dot", "worried", false], ["vivian", "neutral", true], "Vivian",
		"Working late? How very... earnest.",
		Color("#c46a5a"), "vn_night_dot_vivian")
	await _scene("diner", ["marisol", "laugh", false], ["gus", "thinking", true], "Marisol",
		"He swears the pie is better than his patter. I've heard both. Order the pie.",
		Color("#c46a5a"), "vn_diner_marisol_gus")
	await _scene("antique_store", ["june", "annoyed", false], ["benny", "worried", true], "June",
		"Young man, if you photograph that brooch for your little app, you will be buying it.",
		Color("#6b4a6e"), "vn_antique_june_benny")
	if layer:
		layer.queue_free()
