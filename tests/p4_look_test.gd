extends "res://tools/test_base.gd"
## P4: the condition shader is patched with the workshop's work masks (ws_mask / ws_fx / ws_film).
const Look := preload("res://scenes/workshop/ws_look.gd")
func run() -> void:
	check(Look.patched(), "shader patched")
	var code: String = Look.shader().code
	for k in ["ws_mask", "ws_fx", "ws_film", "ws_dirt", "ws_wear", "wsf.g"]:
		check(code.contains(k), "patched code has " + k)
	var m := Look.WorkMask.new(32, Color(1, 1, 1, 1))
	m.fill_poly(PackedVector2Array([Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.5, 0.8)]), 1, 0.0)
	check(m.img.get_pixel(16, 12).g < 0.01, "fill_poly paints inside")
	check(m.img.get_pixel(2, 30).g > 0.99, "fill_poly leaves outside")
	var ch := m.brush(Vector2(0.5, 0.5), 0.2, 0, 0.0, 1.0)
	check(ch > 0.0 and m.img.get_pixel(16, 16).r < 0.05, "brush paints")
