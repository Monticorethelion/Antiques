class_name VNBackground
extends Control
## Background stage layer with crossfades. set_bg(id) loads res://art/backgrounds/<id>.svg,
## or paints a soft procedural interior if that art doesn't exist yet. "none" fades to clear.

var current := ""
var _layer: Control

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

static func bg_path(id: String) -> String:
	return "res://art/backgrounds/%s.svg" % id.trim_suffix(EVE)

## Rework step 13: "<id>_eve" is <id> at dusk (the evening visits): the same art under a blue-violet
## evening tint, with a warm lamp glow low on the left so it reads as lit from inside.
const EVE := "_eve"
const EVE_TINT := Color(0.66, 0.6, 0.82)

func set_bg(id: String, time: float = 0.6) -> void:
	if id == current:
		return
	current = id
	var old := _layer
	var n: Control = null
	if id != "none" and id != "":
		var p := bg_path(id)
		if ResourceLoader.exists(p):
			var tr := TextureRect.new()
			tr.texture = load(p)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			n = tr
			if id.ends_with(EVE):
				tr.self_modulate = EVE_TINT
				var glow := _Lamp.new()
				glow.set_anchors_preset(Control.PRESET_FULL_RECT)
				glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
				tr.add_child(glow)
		else:
			var f := _Fallback.new()
			f.bg_id = id
			n = f
		n.set_anchors_preset(Control.PRESET_FULL_RECT)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(n)
	_layer = n
	if time <= 0.0:
		if old:
			old.queue_free()
		return
	if n:
		n.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(n, "modulate:a", 1.0, time).set_trans(Tween.TRANS_SINE)
		if old:
			tw.tween_callback(old.queue_free)
	elif old:
		var tw2 := create_tween()
		tw2.tween_property(old, "modulate:a", 0.0, time)
		tw2.tween_callback(old.queue_free)

func clear() -> void:
	for c in get_children():
		c.queue_free()
	_layer = null
	current = ""


## Warm, soft-focus interior painted procedurally (placeholder until the real background exists).
class _Fallback extends Control:
	var bg_id := ""
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var outdoor := bg_id.contains("exterior") or bg_id.contains("street") or bg_id.contains("town")
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(bg_id)
		var top := Color("#d9b48a") if not outdoor else Color("#f2b880")
		var mid := Color("#c99a6e") if not outdoor else Color("#e8a070")
		var floor_c := Color("#8a5a3b")
		if outdoor:
			_vgrad(Rect2(0, 0, w, h * 0.7), Color("#5b5f86"), top)
			_vgrad(Rect2(0, h * 0.7, w, h * 0.3), Color("#9a6a52"), Color("#6b4a3e"))
			Palette.draw_glow(self, Vector2(w * 0.25, h * 0.62), 300, Color(Palette.GLOW, 0.7))
			for i in 9:
				var bx := rng.randf_range(0, w)
				var bw := rng.randf_range(120, 260)
				var bh := rng.randf_range(160, 330)
				draw_rect(Rect2(bx, h * 0.7 - bh, bw, bh), Color("#7a4d45").lerp(Color("#5e3b40"), rng.randf()))
				for k in 6:
					draw_rect(Rect2(bx + 16 + (k % 3) * (bw - 40) / 3.0, h * 0.7 - bh + 30 + (k / 3) * 70, 24, 36), Color(Palette.GLOW, 0.6))
		else:
			_vgrad(Rect2(0, 0, w, h * 0.68), top, mid)
			_vgrad(Rect2(0, h * 0.68, w, h * 0.32), floor_c, floor_c.darkened(0.35))
			# window light
			var win := Rect2(w * 0.08, h * 0.12, w * 0.2, h * 0.42)
			draw_rect(win, Color("#ffe6b0"))
			draw_rect(win, Palette.WOOD_DARK, false, 8)
			draw_line(Vector2(win.get_center().x, win.position.y), Vector2(win.get_center().x, win.end.y), Palette.WOOD_DARK, 6)
			draw_line(Vector2(win.position.x, win.get_center().y), Vector2(win.end.x, win.get_center().y), Palette.WOOD_DARK, 6)
			var beam := PackedVector2Array([win.position, Vector2(win.end.x, win.position.y), Vector2(win.end.x + w * 0.35, h), Vector2(win.position.x + w * 0.12, h)])
			draw_colored_polygon(beam, Color(1.0, 0.92, 0.7, 0.12))
			# shelves with blurry wares
			for s in 3:
				var sx := w * (0.36 + s * 0.22)
				var sy := h * 0.18
				draw_rect(Rect2(sx, sy, w * 0.18, h * 0.5), Color(Palette.WOOD_DARK, 0.85))
				for row in 3:
					var ry := sy + 30 + row * h * 0.15
					draw_rect(Rect2(sx + 8, ry + h * 0.1, w * 0.18 - 16, 8), Palette.WOOD_LIGHT)
					for k in 4:
						var col: Color = [Palette.TEAL, Palette.ROSE, Palette.BRASS, Palette.SAGE, Palette.PLUM, Palette.PAPER_DARK][rng.randi() % 6]
						var ww := rng.randf_range(16, 34)
						var hh := rng.randf_range(20, h * 0.08)
						draw_rect(Rect2(sx + 16 + k * (w * 0.18 - 30) / 4.0, ry + h * 0.1 - hh, ww, hh), Color(col, 0.8))
			for i in 30:
				draw_circle(Vector2(rng.randf_range(0, w), rng.randf_range(0, h * 0.7)), rng.randf_range(1, 3), Color(1, 0.95, 0.8, 0.25))
		# vignette
		for i in 8:
			var a := 0.05
			draw_rect(Rect2(0, 0, w, h).grow(-i * 22), Color(Palette.INK, a), false, 24)

	func _vgrad(r: Rect2, a: Color, b: Color) -> void:
		draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([a, a, b, b]))


## The evening tint's lamp: a soft warm pool of light (rw13 "_eve" backgrounds).
class _Lamp extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		Palette.draw_glow(self, Vector2(w * 0.3, h * 0.55), w * 0.4, Color(1.0, 0.78, 0.45, 0.28), 24)
		draw_rect(Rect2(0, 0, w, h * 0.25), Color(0.12, 0.14, 0.3, 0.18))
