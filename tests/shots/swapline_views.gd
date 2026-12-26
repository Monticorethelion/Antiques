extends "res://tools/shot_script_base.gd"
## A Swapline listing with a lot of views: the line under the price stays on the phone's screen.

const SW := preload("res://scenes/booth/swapline_market.gd")
const Phone := preload("res://scenes/booth/swapline_phone.gd")

func run() -> void:
	GameState.autosave_enabled = false
	GameState.load_preset("midgame")
	await goto("booth")
	var it := ItemDB.make_instance("crestline_oil_sign", "estate", RandomNumberGenerator.new())
	GameState.add_item(it)
	var l := SW.list_item(it, 180)
	var phone = Phone.new()
	tree.root.add_child(phone)
	await wait(0.8)
	phone.cur_listing = l
	for v in [[96, 1], [130, 12], [1306, 112]]:
		l.views = v[0]
		l.watchers = v[1]
		for page in ["listing", "selling"]:
			phone.show_page(page)
			await wait(0.4)
			await shot("%s_%d" % [page, v[0]])
			var ink := _ink_at_edge(phone)
			check(ink == 0, "%s, %d views, %d watching: the line runs into the edge (%d dots of ink there)" % [page, v[0], v[1], ink])

## Dots of text in the last strip before the phone screen's right edge.
func _ink_at_edge(phone) -> int:
	var img := tree.root.get_texture().get_image()
	var to: Transform2D = tree.root.get_final_transform() * phone._content.get_global_transform()
	var a := Vector2i(to * Vector2(Phone.SCREEN.size.x - 8, 8))
	var b := Vector2i(to * Vector2(Phone.SCREEN.size.x - 2, 190))
	var n := 0
	for y in range(a.y, b.y):
		for x in range(a.x, b.x):
			if img.get_pixel(x, y).get_luminance() < 0.65:
				n += 1
	return n
