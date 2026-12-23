class_name HubGlyphs
extends RefCounted
## Extra line glyphs for the hub/office (P8) in the same style as PIcons (-1..1 box, round caps).
##   HubGlyphs.draw(ci, "wrench", centre, size, colour)
## Names: wrench, book, moon, phone, van, door, sun, booth, perk, ledger, save, map, bell, music, lock, heart

static func _pl(ci: CanvasItem, pts: Array, col: Color, w: float, s: float, c: Vector2) -> void:
	var p := PackedVector2Array()
	for v in pts:
		p.append(c + Vector2(v) * s)
	ci.draw_polyline(p, col, w, true)

static func _poly(ci: CanvasItem, pts: Array, col: Color, s: float, c: Vector2) -> void:
	if s < 0.75 or pts.size() < 3 or col.a <= 0.0:
		return
	var p := PackedVector2Array()
	for v in pts:
		p.append(c + Vector2(v) * s)
	ci.draw_colored_polygon(p, col)

static func has(name: String) -> bool:
	return name in ["wrench", "book", "moon", "phone", "van", "door", "sun", "booth", "perk", "ledger", "save", "map", "bell", "music", "teacup", "chair", "ring", "frame", "lock", "heart"]

static func draw(ci: CanvasItem, name: String, c: Vector2, size: float, col: Color, w: float = -1.0) -> void:
	var s := size * 0.5
	if w < 0:
		w = maxf(2.0, size * 0.09)
	match name:
		"wrench":
			_pl(ci, [Vector2(-0.62, 0.62), Vector2(0.18, -0.18)], col, w * 1.5, s, c)
			ci.draw_arc(c + Vector2(0.36, -0.36) * s, 0.3 * s, PI * 0.95, PI * 2.55, 18, col, w, true)
		"book":
			_pl(ci, [Vector2(0, -0.6), Vector2(-0.75, -0.75), Vector2(-0.75, 0.55), Vector2(0, 0.7), Vector2(0.75, 0.55), Vector2(0.75, -0.75), Vector2(0, -0.6), Vector2(0, 0.7)], col, w, s, c)
			_pl(ci, [Vector2(-0.55, -0.4), Vector2(-0.18, -0.32)], col, w * 0.6, s, c)
			_pl(ci, [Vector2(-0.55, -0.1), Vector2(-0.18, -0.02)], col, w * 0.6, s, c)
		"moon":
			# crescent painted as a brush stroke along an arc (no polygon triangulation)
			var n := 28
			for i in n + 1:
				var t := float(i) / n
				var ang := lerpf(PI * 0.42, PI * 1.58, t)
				var thick := sin(t * PI) * 0.3 * s + 0.03 * s
				var p := c + Vector2(cos(ang), sin(ang)) * (0.72 * s - thick)
				ci.draw_circle(p, thick, col)
		"phone":
			Palette.draw_round_rect(ci, Rect2(c + Vector2(-0.45, -0.8) * s, Vector2(0.9, 1.6) * s), 0.16 * s, Color(0, 0, 0, 0), col, int(w))
			_pl(ci, [Vector2(-0.12, 0.6), Vector2(0.12, 0.6)], col, w, s, c)
		"van":
			_pl(ci, [Vector2(-0.85, 0.35), Vector2(-0.85, -0.45), Vector2(0.3, -0.45), Vector2(0.62, -0.05), Vector2(0.85, 0.0), Vector2(0.85, 0.35), Vector2(-0.85, 0.35)], col, w, s, c)
			ci.draw_circle(c + Vector2(-0.45, 0.42) * s, 0.17 * s, col)
			ci.draw_circle(c + Vector2(0.45, 0.42) * s, 0.17 * s, col)
		"door":
			_pl(ci, [Vector2(-0.5, 0.8), Vector2(-0.5, -0.8), Vector2(0.5, -0.8), Vector2(0.5, 0.8)], col, w, s, c)
			ci.draw_circle(c + Vector2(0.25, 0.05) * s, 0.09 * s, col)
		"sun":
			ci.draw_circle(c, 0.34 * s, col)
			for i in 8:
				var a := i * TAU / 8.0
				_pl(ci, [Vector2(cos(a), sin(a)) * 0.52, Vector2(cos(a), sin(a)) * 0.78], col, w, s, c)
		"booth":
			_pl(ci, [Vector2(-0.8, -0.2), Vector2(-0.65, -0.7), Vector2(0.65, -0.7), Vector2(0.8, -0.2), Vector2(-0.8, -0.2)], col, w, s, c)
			_pl(ci, [Vector2(-0.65, -0.2), Vector2(-0.65, 0.75), Vector2(0.65, 0.75), Vector2(0.65, -0.2)], col, w, s, c)
			_pl(ci, [Vector2(-0.65, 0.25), Vector2(0.65, 0.25)], col, w * 0.8, s, c)
			ci.draw_circle(c + Vector2(-0.3, 0.12) * s, 0.1 * s, col)
			ci.draw_circle(c + Vector2(0.2, 0.08) * s, 0.14 * s, col)
		"perk":
			var pts2: Array = []
			for i in 11:
				var a := -PI / 2 + i * TAU / 10.0
				var r := 0.8 if i % 2 == 0 else 0.36
				pts2.append(Vector2(cos(a), sin(a)) * r)
			_pl(ci, pts2, col, w, s, c)
			ci.draw_circle(c, 0.12 * s, col)
		"ledger":
			_pl(ci, [Vector2(-0.7, 0.75), Vector2(-0.7, -0.75), Vector2(0.7, -0.75), Vector2(0.7, 0.75), Vector2(-0.7, 0.75)], col, w, s, c)
			_pl(ci, [Vector2(-0.4, 0.45), Vector2(-0.4, 0.1)], col, w * 1.3, s, c)
			_pl(ci, [Vector2(0.0, 0.45), Vector2(0.0, -0.25)], col, w * 1.3, s, c)
			_pl(ci, [Vector2(0.4, 0.45), Vector2(0.4, -0.45)], col, w * 1.3, s, c)
		"save":
			_pl(ci, [Vector2(-0.7, -0.75), Vector2(0.45, -0.75), Vector2(0.75, -0.45), Vector2(0.75, 0.75), Vector2(-0.7, 0.75), Vector2(-0.7, -0.75)], col, w, s, c)
			_pl(ci, [Vector2(-0.4, -0.75), Vector2(-0.4, -0.3), Vector2(0.3, -0.3), Vector2(0.3, -0.75)], col, w * 0.8, s, c)
			ci.draw_rect(Rect2(c + Vector2(-0.42, 0.15) * s, Vector2(0.84, 0.45) * s), col, false, w * 0.8)
		"map":
			_pl(ci, [Vector2(-0.8, -0.55), Vector2(-0.28, -0.75), Vector2(0.28, -0.55), Vector2(0.8, -0.75), Vector2(0.8, 0.6), Vector2(0.28, 0.8), Vector2(-0.28, 0.6), Vector2(-0.8, 0.8), Vector2(-0.8, -0.55)], col, w, s, c)
			_pl(ci, [Vector2(-0.28, -0.75), Vector2(-0.28, 0.6)], col, w * 0.7, s, c)
			_pl(ci, [Vector2(0.28, -0.55), Vector2(0.28, 0.8)], col, w * 0.7, s, c)
		"bell":
			_pl(ci, [Vector2(-0.6, 0.45), Vector2(-0.5, -0.1), Vector2(-0.3, -0.45), Vector2(0, -0.55), Vector2(0.3, -0.45), Vector2(0.5, -0.1), Vector2(0.6, 0.45), Vector2(-0.6, 0.45)], col, w, s, c)
			_pl(ci, [Vector2(-0.85, 0.65), Vector2(0.85, 0.65)], col, w, s, c)
			ci.draw_circle(c + Vector2(0, -0.7) * s, 0.1 * s, col)
		"teacup":
			_pl(ci, [Vector2(-0.62, -0.3), Vector2(-0.52, 0.2), Vector2(-0.3, 0.45), Vector2(0.3, 0.45), Vector2(0.52, 0.2), Vector2(0.62, -0.3), Vector2(-0.62, -0.3)], col, w, s, c)
			ci.draw_arc(c + Vector2(0.72, -0.02) * s, 0.2 * s, -PI * 0.6, PI * 0.6, 12, col, w, true)
			_pl(ci, [Vector2(-0.8, 0.68), Vector2(0.8, 0.68)], col, w, s, c)
			_pl(ci, [Vector2(-0.15, -0.55), Vector2(-0.05, -0.75)], col, w * 0.7, s, c)
			_pl(ci, [Vector2(0.15, -0.55), Vector2(0.25, -0.75)], col, w * 0.7, s, c)
		"chair":
			_pl(ci, [Vector2(-0.45, -0.8), Vector2(-0.45, 0.8)], col, w, s, c)
			_pl(ci, [Vector2(-0.45, 0.05), Vector2(0.5, 0.05), Vector2(0.5, 0.8)], col, w, s, c)
			_pl(ci, [Vector2(-0.45, -0.75), Vector2(0.05, -0.75), Vector2(0.05, 0.05)], col, w, s, c)
		"ring":
			ci.draw_arc(c + Vector2(0, 0.2) * s, 0.5 * s, 0, TAU, 28, col, w, true)
			_poly(ci, [Vector2(-0.22, -0.32), Vector2(0, -0.72), Vector2(0.22, -0.32)], col, s, c)
		"frame":
			_pl(ci, [Vector2(-0.75, -0.6), Vector2(0.75, -0.6), Vector2(0.75, 0.6), Vector2(-0.75, 0.6), Vector2(-0.75, -0.6)], col, w, s, c)
			_pl(ci, [Vector2(-0.5, 0.35), Vector2(-0.15, -0.05), Vector2(0.1, 0.2), Vector2(0.3, 0.0), Vector2(0.5, 0.35)], col, w * 0.8, s, c)
			ci.draw_circle(c + Vector2(0.3, -0.3) * s, 0.1 * s, col)
		"lock":
			_pl(ci, [Vector2(-0.55, -0.05), Vector2(0.55, -0.05), Vector2(0.55, 0.7), Vector2(-0.55, 0.7), Vector2(-0.55, -0.05)], col, w, s, c)
			ci.draw_arc(c + Vector2(0, -0.1) * s, 0.36 * s, PI, TAU, 14, col, w, true)
			ci.draw_circle(c + Vector2(0, 0.3) * s, 0.1 * s, col)
		"heart":
			_poly(ci, [Vector2(0, 0.75), Vector2(-0.7, 0.0), Vector2(-0.72, -0.35), Vector2(-0.45, -0.62), Vector2(-0.15, -0.55), Vector2(0, -0.3), Vector2(0.15, -0.55), Vector2(0.45, -0.62), Vector2(0.72, -0.35), Vector2(0.7, 0.0)], col, s, c)
		"music":
			_pl(ci, [Vector2(-0.3, 0.5), Vector2(-0.3, -0.6), Vector2(0.6, -0.8), Vector2(0.6, 0.3)], col, w, s, c)
			ci.draw_circle(c + Vector2(-0.48, 0.52) * s, 0.2 * s, col)
			ci.draw_circle(c + Vector2(0.42, 0.32) * s, 0.2 * s, col)
		_:
			PIcons.draw(ci, name, c, size, col, w)

## A round medallion button (IconButton look) that can also show HubGlyphs names.
class GlyphButton extends IconButton:
	var glyph := ""
	var badge := 0
	var glow := false
	var _t := 0.0

	static func mk(g: String, caption: String, dia: float = 60.0) -> GlyphButton:
		var b := GlyphButton.new()
		b.glyph = g
		b.icon_name = "" if HubGlyphs.has(g) else g
		b.text = caption
		b.diameter = dia
		b.show_caption = caption != ""
		b.custom_minimum_size = Vector2(maxf(84, dia + 24), dia + (32 if caption != "" else 12))
		return b

	func _process(d: float) -> void:
		if glow:
			_t = PatinaSettings.loop_time(_t + d)
			if _face:
				_face.queue_redraw()

	func _draw_face(f: Control, r: Rect2, state: String) -> void:
		var cap_h := 24.0 if show_caption and text != "" else 0.0
		var c := Vector2(r.size.x * 0.5, (r.size.y - cap_h) * 0.5 + (2.0 if state == "pressed" else 0.0))
		if glow:
			var a := 0.35 + 0.25 * sin(_t * 3.0)
			f.draw_circle(c, diameter * 0.5 + 9 + 3 * sin(_t * 3.0), Color(Palette.GLOW, a * 0.5))
		super._draw_face(f, r, state)
		if HubGlyphs.has(glyph):
			var gc := glyph_color if state != "disabled" else Color(glyph_color, 0.7)
			HubGlyphs.draw(f, glyph, c, diameter * 0.5 * 0.95, gc)
		if badge > 0:
			var bc := c + Vector2(diameter * 0.36, -diameter * 0.36)
			f.draw_circle(bc, 12, Palette.INK)
			f.draw_circle(bc, 10.5, Palette.ROSE)
			var fnt: Font = Palette.font_ui_black
			var t := str(badge)
			var tw := fnt.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			f.draw_string(fnt, bc + Vector2(-tw * 0.5, 5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER)
