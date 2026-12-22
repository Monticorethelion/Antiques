extends Control
## A little picture of one decoration, for the Dress panel and the "something new" card. Clips to its size.

const STY := preload("res://scenes/booth/booth_style.gd")
const LY := preload("res://scenes/booth/layout.gd")

var kind := ""
var id := ""

static func make(k: String, i: String, sz: Vector2) -> Control:
	var s = load("res://scenes/booth/deco_swatch.gd").new()
	s.kind = k
	s.id = i
	s.size = sz
	s.custom_minimum_size = sz
	s.clip_contents = true
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var e: Dictionary = STY.DC.entry(kind, id)
	if e.is_empty():
		return
	var how := str(e.how)
	var c: Array = e.colors
	var a := Color(str(c[0]))
	var b := Color(str(c[1])) if c.size() > 1 else a
	match kind:
		"wall":
			draw_rect(r, a)
			var k := size.x / (34.0 if how != "news" else 51.0)
			draw_set_transform(Vector2(0, size.y), 0.0, Vector2(k, k))
			STY.DA.wall(self, how, c, size.x / k, size.y / k)
		"floor":
			var k := size.x / 60.0
			draw_rect(r, a)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k * 1.5))
			STY._draw_floor(self, 60.0, a, b, how)
		"rug":
			draw_rect(r, Color("#c39a6b"))
			var k := size.x / 116.0
			draw_set_transform(Vector2(size.x * 0.5, size.y * 0.5 - 12.5 * k * 1.5), 0.0, Vector2(k, k * 1.5))
			if how in ["blooms", "star", "tiger"]:
				STY.DA.rug(self, how, a, b, 0.0, 54.0)
			elif how == "oval":
				for i in 5:
					draw_colored_polygon(STY._oval(Vector2(0, 12.5), Vector2(50.0 - i * 9.0, 9.0 - i * 1.7)), a if i % 2 == 0 else b)
			else:
				draw_rect(Rect2(-48, 4, 96, 17), a)
				draw_rect(Rect2(-43, 6, 86, 13), b, false, 1.0)
				for i in range(-2, 3):
					draw_colored_polygon(PackedVector2Array([Vector2(i * 16, 8), Vector2(i * 16 + 6, 12.5), Vector2(i * 16, 17), Vector2(i * 16 - 6, 12.5)]), b)
		"lamps", "garland":
			draw_rect(r, Color("#4c5a58") if kind == "lamps" else Color("#e6dcc4"))
			var k := size.x / 58.0 if how != "candle" else size.x / 74.0
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
			if kind == "lamps":
				STY.DA.lamps(self, how, c, size.x / k, 0.0, 0.6)
			else:
				STY.DA.garland(self, how, c, size.x / k, 0.0)
		"sign":
			draw_rect(r, Color("#8a5a3b"))
			var k := size.x / 40.0
			draw_set_transform(size * 0.5, 0.0, Vector2(k, k))
			var ink: Color = STY.DA.sign_board(self, how, c, Vector2.ZERO, 16.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_string(Palette.font_title_bold, Vector2(0, size.y * 0.5 + 5), "No. 12", HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, ink)
		"cloth":
			draw_rect(r, Color("#d9cbb0"))
			var k := size.x / 26.0
			draw_set_transform(Vector2(0, size.y - 2.0), 0.0, Vector2(k, k))
			STY._drape(self, 1.5, size.x / k - 1.5, 2.0, size.y / k, a, id)
		"edge":
			draw_rect(r, Color("#8f6a49"))
			var k := size.x / 18.0
			draw_set_transform(Vector2(0, size.y * 0.42), 0.0, Vector2(k, k))
			draw_rect(Rect2(0, -2.4, size.x / k, 2.6), Color("#b08a5e"))
			STY.DA.edge(self, how, c, 0.3, size.x / k - 0.3, 0.0)
		"tags":
			draw_rect(r, Color("#cdb893"))
			var k := minf(1.0, size.x / 104.0)
			draw_set_transform(size * 0.5, 0.0, Vector2(k, k))
			STY.DA.tag(self, how, c, Rect2(-27, -16, 54, 33))
			draw_string(Palette.font_hand, Vector2(-27, 10), "$24", HORIZONTAL_ALIGNMENT_CENTER, 54, 26, Color(str(c[1])) if how in ["slate", "star", "moon"] else Palette.INK)
		"prop":
			draw_rect(r, Color("#e6dcc4"))
			var h := float(LY.KINDS["prop_" + id].h) + 5.0
			var k := (size.y - 4.0) / h
			draw_set_transform(Vector2(size.x * 0.5, size.y - 3.0), 0.0, Vector2(k, k))
			STY.DA.prop(self, how)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(r, Color(Palette.INK, 0.6), false, 1.5)
