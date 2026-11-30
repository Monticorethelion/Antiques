extends "res://tools/shot_script_base.gd"
## P2: every background full screen (1280x720), plus each with a dialogue-box overlay
## to judge lower-third readability.

const BGS := ["mall_exterior", "mall_interior", "booth", "workshop", "office", "town_map",
	"thrift_store", "antique_store", "estate_house", "estate_attic", "storage_facility",
	"storage_unit", "night_street", "diner"]

var layer: CanvasLayer

func _clear() -> void:
	if layer:
		layer.queue_free()
		await frames(1)
	layer = CanvasLayer.new()
	layer.layer = 100
	tree.root.add_child(layer)

func _bg(id: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://art/backgrounds/%s.svg" % id)
	check(t.texture != null, "background loads: " + id)
	t.position = Vector2.ZERO
	t.size = Vector2(1280, 720)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	layer.add_child(t)
	if t.texture:
		check(t.texture.get_width() == 1280 and t.texture.get_height() == 720, "bg is 1280x720: " + id)
	return t

func run() -> void:
	for id in BGS:
		await _clear()
		_bg(id)
		await frames(3)
		await shot("bg_" + id)
	if layer:
		layer.queue_free()
