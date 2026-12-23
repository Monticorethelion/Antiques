extends RefCounted
## Little hand-drawn workshop tool glyphs (P4). WSIcons.draw(canvas_item, name, centre, size)

const INK := Color("#3b2a20")

static func draw(ci: CanvasItem, name: String, c: Vector2, s: float, tint: Color = Color.WHITE) -> void:
	var k := s / 64.0
	var w := maxf(2.0, 3.0 * k)
	match name:
		"loupe":
			ci.draw_line(c + Vector2(8, 8) * k, c + Vector2(26, 26) * k, INK, 11 * k, true)
			ci.draw_line(c + Vector2(9, 9) * k, c + Vector2(25, 25) * k, Color("#6b4a3a"), 7 * k, true)
			ci.draw_circle(c + Vector2(-6, -6) * k, 20 * k, INK)
			ci.draw_circle(c + Vector2(-6, -6) * k, 17 * k, Color("#c9a24a"))
			ci.draw_circle(c + Vector2(-6, -6) * k, 12.5 * k, Color("#bfe0e2"))
			ci.draw_arc(c + Vector2(-9, -9) * k, 7 * k, PI * 1.05, PI * 1.6, 8, Color(1, 1, 1, 0.8), 2.5 * k)
		"uv":
			ci.draw_rect(Rect2(c + Vector2(-8, -2) * k, Vector2(16, 30) * k), INK)
			ci.draw_rect(Rect2(c + Vector2(-5.5, 0) * k, Vector2(11, 26) * k), Color("#3a3a46"))
			var head := PackedVector2Array([c + Vector2(-14, -22) * k, c + Vector2(14, -22) * k, c + Vector2(8, -2) * k, c + Vector2(-8, -2) * k])
			ci.draw_colored_polygon(head, INK)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-11, -20) * k, c + Vector2(11, -20) * k, c + Vector2(6, -4) * k, c + Vector2(-6, -4) * k]), Color("#55505e"))
			ci.draw_line(c + Vector2(-11, -21) * k, c + Vector2(11, -21) * k, Color("#b98cff"), 4 * k)
			for i in 3:
				var a := -PI * 0.5 + (i - 1) * 0.4
				ci.draw_line(c + Vector2(0, -26) * k + Vector2.from_angle(a) * 4 * k, c + Vector2(0, -26) * k + Vector2.from_angle(a) * 12 * k, Color("#c9a6ff"), 2.5 * k, true)
		"books":
			var cols := [Color("#6b4a6e"), Color("#2f6f73"), Color("#b84a3a")]
			for i in 3:
				var r := Rect2(c + Vector2(-22 + i * 14, -22 + (i % 2) * 4) * k, Vector2(12, 46 - (i % 2) * 4) * k)
				ci.draw_rect(r.grow(1.5 * k), INK)
				ci.draw_rect(r, cols[i])
				ci.draw_line(r.position + Vector2(0, 8 * k), r.position + Vector2(r.size.x, 8 * k), Color("#ecd07e"), 2 * k)
				ci.draw_line(r.position + Vector2(0, r.size.y - 8 * k), r.position + Vector2(r.size.x, r.size.y - 8 * k), Color("#ecd07e"), 2 * k)
		"brush":
			ci.draw_line(c + Vector2(-20, -20) * k, c + Vector2(4, 4) * k, INK, 10 * k, true)
			ci.draw_line(c + Vector2(-19, -19) * k, c + Vector2(3, 3) * k, Color("#a8754f"), 6 * k, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, 8) * k, c + Vector2(8, 0) * k, c + Vector2(26, 18) * k, c + Vector2(18, 26) * k]), INK)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(2, 8) * k, c + Vector2(8, 2) * k, c + Vector2(23, 17) * k, c + Vector2(17, 23) * k]), Color("#e3c48e"))
			ci.draw_line(c + Vector2(1, 1) * k, c + Vector2(9, 9) * k, Color("#c9a24a"), 4 * k)
		"soap":
			ci.draw_rect(Rect2(c + Vector2(-15, -12) * k, Vector2(30, 36) * k).grow(2 * k), INK)
			ci.draw_rect(Rect2(c + Vector2(-15, -12) * k, Vector2(30, 36) * k), Color("#5a9aa0"))
			ci.draw_rect(Rect2(c + Vector2(-9, -2) * k, Vector2(18, 14) * k), Color("#f4ead7"))
			ci.draw_rect(Rect2(c + Vector2(-5, -22) * k, Vector2(10, 10) * k), INK)
			ci.draw_line(c + Vector2(0, -22) * k, c + Vector2(14, -26) * k, INK, 4 * k)
			for b in [Vector2(14, -14), Vector2(20, -8), Vector2(22, -20)]:
				ci.draw_arc(c + b * k, 4 * k, 0, TAU, 12, Color("#bfe0e2"), 2 * k)
		"polish":
			ci.draw_rect(Rect2(c + Vector2(-20, -6) * k, Vector2(40, 24) * k).grow(2 * k), INK)
			ci.draw_rect(Rect2(c + Vector2(-20, -6) * k, Vector2(40, 24) * k), Color("#c9a24a"))
			ci.draw_rect(Rect2(c + Vector2(-22, -14) * k, Vector2(44, 9) * k).grow(1.5 * k), INK)
			ci.draw_rect(Rect2(c + Vector2(-22, -14) * k, Vector2(44, 9) * k), Color("#ecd07e"))
			ci.draw_rect(Rect2(c + Vector2(-12, 0) * k, Vector2(24, 11) * k), Color("#b84a3a"))
		"woodsoap":
			ci.draw_rect(Rect2(c + Vector2(-14, -16) * k, Vector2(28, 40) * k).grow(2 * k), INK)
			ci.draw_rect(Rect2(c + Vector2(-14, -16) * k, Vector2(28, 40) * k), Color("#8a5a3b"))
			ci.draw_rect(Rect2(c + Vector2(-10, -4) * k, Vector2(20, 16) * k), Color("#efdcae"))
			ci.draw_rect(Rect2(c + Vector2(-6, -24) * k, Vector2(12, 8) * k), INK)
			ci.draw_circle(c + Vector2(0, 4) * k, 4 * k, Color("#5e3b26"))
		"sponge":
			var r2 := Rect2(c + Vector2(-22, -14) * k, Vector2(44, 28) * k)
			Palette.draw_round_rect(ci, r2, 6 * k, Color("#d9a35a"), INK, int(w))
			for p in [Vector2(-12, -5), Vector2(4, -6), Vector2(12, 4), Vector2(-4, 5), Vector2(-15, 6)]:
				ci.draw_circle(c + p * k, 2.6 * k, Color("#a8753a"))
		"steam":
			ci.draw_rect(Rect2(c + Vector2(-16, -4) * k, Vector2(32, 26) * k).grow(2 * k), INK)
			ci.draw_rect(Rect2(c + Vector2(-16, -4) * k, Vector2(32, 26) * k), Color("#8fa58a"))
			ci.draw_rect(Rect2(c + Vector2(-20, -10) * k, Vector2(40, 8) * k), INK)
			for i in 3:
				var x := -10 + i * 10
				ci.draw_arc(c + Vector2(x, -18) * k, 5 * k, PI * 0.5, PI * 1.5, 8, Color(1, 1, 1, 0.85), 2.4 * k)
				ci.draw_arc(c + Vector2(x + 2, -27) * k, 5 * k, -PI * 0.5, PI * 0.5, 8, Color(1, 1, 1, 0.6), 2.4 * k)
		"glue":
			var body := PackedVector2Array([c + Vector2(-20, 14) * k, c + Vector2(10, -16) * k, c + Vector2(18, -8) * k, c + Vector2(-12, 22) * k])
			ci.draw_colored_polygon(body, INK)
			var body2 := PackedVector2Array([c + Vector2(-17, 14) * k, c + Vector2(10, -13) * k, c + Vector2(15, -8) * k, c + Vector2(-12, 19) * k])
			ci.draw_colored_polygon(body2, Color("#e6d5b5"))
			ci.draw_line(c + Vector2(14, -12) * k, c + Vector2(24, -22) * k, INK, 6 * k)
			ci.draw_circle(c + Vector2(26, -24) * k, 3 * k, Color("#ecd07e"))
		"filler":
			ci.draw_line(c + Vector2(-22, 20) * k, c + Vector2(-4, 2) * k, INK, 10 * k, true)
			ci.draw_line(c + Vector2(-21, 19) * k, c + Vector2(-5, 3) * k, Color("#a8754f"), 6 * k, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 0) * k, c + Vector2(16, -24) * k, c + Vector2(26, -14) * k, c + Vector2(2, 8) * k]), INK)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-3, 0) * k, c + Vector2(16, -20) * k, c + Vector2(22, -14) * k, c + Vector2(2, 5) * k]), Color("#c8ccd0"))
			ci.draw_circle(c + Vector2(18, -14) * k, 4 * k, Color("#d8b48a"))
		"polishcloth":
			var cl := PackedVector2Array([c + Vector2(-22, -10) * k, c + Vector2(6, -20) * k, c + Vector2(22, -4) * k, c + Vector2(14, 18) * k, c + Vector2(-16, 16) * k])
			ci.draw_colored_polygon(cl, INK)
			var cl2 := PackedVector2Array([c + Vector2(-18, -8) * k, c + Vector2(5, -16) * k, c + Vector2(18, -3) * k, c + Vector2(12, 14) * k, c + Vector2(-13, 13) * k])
			ci.draw_colored_polygon(cl2, Color("#c46a5a"))
			ci.draw_line(c + Vector2(-10, 0) * k, c + Vector2(10, -6) * k, Color(1, 1, 1, 0.4), 2 * k)
			PIcons.draw(ci, "sparkle", c + Vector2(22, -20) * k, 16 * k, Color("#ecd07e"))
		"tape":
			ci.draw_circle(c, 22 * k, INK)
			ci.draw_circle(c, 19 * k, Color("#efdcae"))
			ci.draw_circle(c, 9 * k, INK)
			ci.draw_circle(c, 7 * k, Color("#8a5a3b"))
			ci.draw_rect(Rect2(c + Vector2(10, 14) * k, Vector2(20, 9) * k), Color("#efdcae"))
		"needle":
			ci.draw_line(c + Vector2(-22, 22) * k, c + Vector2(20, -20) * k, INK, 5 * k, true)
			ci.draw_line(c + Vector2(-21, 21) * k, c + Vector2(19, -19) * k, Color("#c8ccd0"), 2.5 * k, true)
			ci.draw_arc(c + Vector2(16, -16) * k, 4 * k, 0, TAU, 10, INK, 2 * k)
			var thread := PackedVector2Array()
			for i in 12:
				var tt := i / 11.0
				thread.append(c + Vector2(16 - tt * 30, -16 + tt * 6 + sin(tt * 6.0) * 8) * k)
			ci.draw_polyline(thread, Color("#c46a5a"), 2.5 * k, true)
		"bench":
			ci.draw_rect(Rect2(c + Vector2(-26, -8) * k, Vector2(52, 10) * k).grow(2 * k), INK)
			ci.draw_rect(Rect2(c + Vector2(-26, -8) * k, Vector2(52, 10) * k), Color("#a8754f"))
			ci.draw_line(c + Vector2(-20, 2) * k, c + Vector2(-20, 24) * k, INK, 5 * k)
			ci.draw_line(c + Vector2(20, 2) * k, c + Vector2(20, 24) * k, INK, 5 * k)
			ci.draw_line(c + Vector2(-20, 14) * k, c + Vector2(20, 14) * k, INK, 3 * k)
		"iron":
			var sole := PackedVector2Array([c + Vector2(-26, 16) * k, c + Vector2(-20, -4) * k, c + Vector2(8, -8) * k, c + Vector2(24, 4) * k, c + Vector2(30, 16) * k])
			ci.draw_colored_polygon(sole, INK)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-22, 11) * k, c + Vector2(-17, -1) * k, c + Vector2(7, -5) * k, c + Vector2(21, 5) * k, c + Vector2(25, 11) * k]), Color("#c46a5a"))
			ci.draw_line(c + Vector2(-24, 15) * k, c + Vector2(28, 15) * k, Color("#c8ccd0"), 4 * k)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-14, -4) * k, c + Vector2(-12, -18) * k, c + Vector2(8, -20) * k, c + Vector2(12, -7) * k]), INK, 7 * k, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-14, -5) * k, c + Vector2(-12, -18) * k, c + Vector2(8, -20) * k, c + Vector2(12, -8) * k]), Color("#6b4a3a"), 3.5 * k, true)
		"wax":
			ci.draw_line(c + Vector2(-20, 20) * k, c + Vector2(16, -16) * k, INK, 18 * k, true)
			ci.draw_line(c + Vector2(-19, 19) * k, c + Vector2(15, -15) * k, Color("#b9824a"), 13 * k, true)
			ci.draw_line(c + Vector2(-6, 6) * k, c + Vector2(15, -15) * k, Color("#efdcae"), 13 * k, true)
			ci.draw_line(c + Vector2(-22, 13) * k, c + Vector2(-13, 22) * k, INK, 3 * k, true)
			ci.draw_line(c + Vector2(-22, 14) * k, c + Vector2(4, -12) * k, Color(1, 1, 1, 0.35), 2.5 * k, true)
		"tissue":
			for i in 3:
				var o := Vector2(-6 + i * 6, 8 - i * 8) * k
				var sheet := PackedVector2Array([c + o + Vector2(-20, -8) * k, c + o + Vector2(14, -12) * k, c + o + Vector2(20, 6) * k, c + o + Vector2(-14, 10) * k])
				ci.draw_colored_polygon(sheet, INK)
				var fill := PackedVector2Array([c + o + Vector2(-17, -6) * k, c + o + Vector2(12, -9.5) * k, c + o + Vector2(17, 4) * k, c + o + Vector2(-12, 7.5) * k])
				ci.draw_colored_polygon(fill, Color("#fbf3dc") if i == 2 else Color("#e6d5b5"))
		"epoxy":
			for i in 2:
				var x := -11.0 + i * 22.0
				Palette.draw_round_rect(ci, Rect2(c + Vector2(x - 8, -14) * k, Vector2(16, 34) * k), 4 * k, Color("#e6d5b5") if i == 0 else Color("#5a9aa0"), INK, int(w))
				ci.draw_line(c + Vector2(x, -14) * k, c + Vector2(x * 0.45, -24) * k, INK, 5 * k, true)
			ci.draw_circle(c + Vector2(0, -26) * k, 4.5 * k, INK)
			ci.draw_circle(c + Vector2(0, -26) * k, 3 * k, Color("#d9a648"))
		"weight":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-26, 20) * k, c + Vector2(-19, -8) * k, c + Vector2(19, -8) * k, c + Vector2(26, 20) * k]), INK)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-22, 17) * k, c + Vector2(-16.5, -5) * k, c + Vector2(16.5, -5) * k, c + Vector2(22, 17) * k]), Color("#6f7a80"))
			ci.draw_arc(c + Vector2(0, -12) * k, 8 * k, PI, TAU, 14, INK, 6 * k, true)
			ci.draw_line(c + Vector2(-15, 0) * k, c + Vector2(-19, 13) * k, Color(1, 1, 1, 0.35), 3 * k, true)
		"finger":
			# a pointing hand, its fingertip near the top left (the tutorial)
			var a := tint.a
			var ink := Color(INK, a)
			var skin := Color(Color("#f4dcc0"), a)
			ci.draw_line(c + Vector2(-9, -26) * k, c + Vector2(-9, 4) * k, ink, 14 * k, true)
			ci.draw_circle(c + Vector2(-9, -26) * k, 7 * k, ink)
			Palette.draw_round_rect(ci, Rect2(c + Vector2(-17, -4) * k, Vector2(38, 30) * k), 10 * k, skin, ink, int(w))
			ci.draw_line(c + Vector2(-9, -26) * k, c + Vector2(-9, 8) * k, skin, 9 * k, true)
			ci.draw_circle(c + Vector2(-9, -26) * k, 4.5 * k, skin)
			for i in 3:
				ci.draw_line(c + Vector2(-1 + i * 7.5, -3) * k, c + Vector2(-1 + i * 7.5, 7) * k, ink, 2.2 * k, true)
			ci.draw_line(c + Vector2(-15, 24) * k, c + Vector2(19, 24) * k, Color(Color("#2f6f73"), a), 7 * k, true)
		"lock":
			ci.draw_arc(c + Vector2(0, -6) * k, 10 * k, PI, TAU, 12, INK, 4 * k)
			Palette.draw_round_rect(ci, Rect2(c + Vector2(-14, -6) * k, Vector2(28, 22) * k), 4 * k, Color("#c9a24a"), INK, 2)
			ci.draw_circle(c + Vector2(0, 4) * k, 3 * k, INK)
		_:
			PIcons.draw(ci, name, c, s * 0.6, INK)
