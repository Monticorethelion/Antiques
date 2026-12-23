extends "res://tools/shot_script_base.gd"
## P2b backgrounds polish: every background full screen at 1280x720, then the placement overlays
## (booth slots, storage-unit floor rect, office decor slots, town-map pins, workshop bench line)
## to prove the README coordinates still sit on the art, then real VN compositions (VN autoload:
## set_bg + two portraits + dialogue box) over the hero backgrounds.

const BGS := ["mall_interior", "booth", "storage_facility", "storage_unit", "thrift_store", "antique_store",
	"estate_house", "workshop", "town_map", "office", "estate_attic", "mall_exterior", "night_street", "diner"]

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

func _rect(r: Rect2, col: Color) -> void:
	var c := ReferenceRect.new()
	c.position = r.position
	c.size = r.size
	c.border_color = col
	c.border_width = 3.0
	c.editor_only = false
	layer.add_child(c)

func _line(y: float, x0: float, x1: float, col: Color) -> void:
	var l := ColorRect.new()
	l.color = col
	l.position = Vector2(x0, y - 2)
	l.size = Vector2(x1 - x0, 4)
	layer.add_child(l)

func _dot(p: Vector2, col: Color) -> void:
	var c := ColorRect.new()
	c.color = col
	c.position = p - Vector2(5, 5)
	c.size = Vector2(10, 10)
	layer.add_child(c)
	_rect(Rect2(p - Vector2(32, 32), Vector2(64, 64)), col)

func run() -> void:
	# ---- 1. every background, full screen
	for id in BGS:
		await _clear()
		_bg(id)
		await frames(3)
		await shot("bg_" + id)
	# ---- 2. placement overlays (README coordinates on the new art)
	var cyan := Color(0.2, 0.95, 1.0, 0.95)
	var pink := Color(1.0, 0.3, 0.6, 0.95)
	await _clear()
	_bg("booth")
	_line(262, 290, 990, cyan); _line(418, 290, 990, cyan); _line(600, 210, 1070, cyan)
	_rect(Rect2(280, 130, 720, 120), pink)
	for x in [360, 480, 620, 760, 900]:
		_dot(Vector2(x + 7, 116), pink)
	await frames(3)
	await shot("overlay_booth_slots")
	await _clear()
	_bg("storage_unit")
	_rect(Rect2(220, 480, 840, 220), cyan)
	await frames(3)
	await shot("overlay_storage_unit_floor")
	await _clear()
	_bg("office")
	_rect(Rect2(316, 142, 228, 186), cyan)
	_line(261, 1100, 1264, pink)
	_line(357, 806, 1064, pink)
	_rect(Rect2(1050, 326, 226, 306), cyan)
	_line(465, 352, 542, pink)
	await frames(3)
	await shot("overlay_office_decor_slots")
	await _clear()
	_bg("town_map")
	for p in [Vector2(640, 312), Vector2(300, 428), Vector2(930, 198), Vector2(330, 128), Vector2(1060, 480)]:
		_dot(p, pink)
	await frames(3)
	await shot("overlay_town_map_pins")
	await _clear()
	_bg("workshop")
	_line(460, 300, 880, cyan)
	await frames(3)
	await shot("overlay_workshop_bench")
	if layer:
		layer.queue_free()
		layer = null
	await frames(2)
	# ---- 3. VN compositions with the real VN overlay
	GameState.new_game()
	VN.begin()
	VN.set_bg("mall_interior", 0.1)
	VN.show_char("dot", "smile", "left")
	VN.show_char("benny", "laugh", "right")
	VN.say("dot", "Rosalind kept that booth for thirty-one years. Don't let Benny talk you into selling the shelves.")
	await wait(1.6)
	await shot("vn_mall_interior_dot_benny")
	await tap(Vector2(640, 660))
	await wait(0.3)
	VN.set_bg("storage_facility", 0.1)
	VN.hide_char("dot")
	VN.hide_char("benny")
	VN.show_char("gus", "laugh", "left")
	VN.show_char("vivian", "annoyed", "right")
	VN.say("vivian", "Two hundred. And Gus, do try to keep the patter under a gallop this time.")
	await wait(1.6)
	await shot("vn_storage_facility_gus_vivian")
	await tap(Vector2(640, 660))
	await wait(0.3)
	VN.set_bg("thrift_store", 0.1)
	VN.hide_char("gus")
	VN.hide_char("vivian")
	VN.show_char("ike", "annoyed", "left")
	VN.show_char("benny", "surprised", "right")
	VN.say("ike", "Dig bin's a dollar a scoop. No, Benny, the scoop is not for sale.")
	await wait(1.6)
	await shot("vn_thrift_store_ike_benny")
	await tap(Vector2(640, 660))
	await wait(0.3)
	VN.set_bg("estate_house", 0.1)
	VN.hide_char("ike")
	VN.hide_char("benny")
	VN.show_char("marisol", "smile", "left")
	VN.show_char("june", "thinking", "right")
	VN.say("june", "Hm. Larkspur glaze, or a very good copy. Turn it over for me, would you, dear?")
	await wait(1.6)
	await shot("vn_estate_house_marisol_june")
	await tap(Vector2(640, 660))
	await wait(0.3)
	VN.set_bg("booth", 0.1)
	VN.hide_char("marisol")
	VN.hide_char("june")
	VN.show_char("dot", "neutral", "center")
	VN.say("dot", "Empty shelves are an invitation. Let's give the regulars something to talk about.")
	await wait(1.6)
	await shot("vn_booth_dot")
	await tap(Vector2(640, 660))
	await wait(0.3)
	VN.finish()
	await wait(0.8)
