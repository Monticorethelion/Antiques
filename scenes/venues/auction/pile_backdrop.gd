extends Control
## Big leftovers stacked against the back wall of a unit (P5): a mattress, a rolled rug, stacked chairs, a
## floor lamp, a bike. Pure scenery behind the pile so the unit reads as crammed wall to wall. Seeded per unit.

const INK := Color("#3b2a20")
var unit: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(unit.get("seed", 7)) + 31
	var big := str(unit.get("size", "5x5")) in ["10x10", "10x15"]
	var props := ["mattress", "rug", "chairs", "lamp", "boards"]
	for i in range(props.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = props[i]
		props[i] = props[j]
		props[j] = t
	var n := 4 if big else 3
	var xs := [250.0, 420.0, 700.0, 880.0]
	for i in n:
		_prop(str(props[i]), float(xs[i]) + rng.randf_range(-20, 20), 500.0, rng)

func _ol(pts: PackedVector2Array, col: Color, w := 2.6) -> void:
	draw_colored_polygon(pts, col)
	var p2 := pts.duplicate()
	p2.append(pts[0])
	draw_polyline(p2, INK, w, true)

func _prop(kind: String, x: float, base: float, rng: RandomNumberGenerator) -> void:
	match kind:
		"mattress":
			# leaning against the wall, striped ticking
			var pts := PackedVector2Array([Vector2(x - 70, base), Vector2(x - 40, base - 250), Vector2(x + 70, base - 244), Vector2(x + 60, base)])
			_ol(pts, Color("#d8cdb6"))
			for k in 7:
				var t := (k + 1) / 8.0
				draw_line(Vector2(lerpf(x - 70, x + 60, t) + 0, base), Vector2(lerpf(x - 40, x + 70, t), base - 247), Color("#8fa5b8", 0.6), 4.0)
			for k in 3:
				draw_circle(Vector2(x + 10 - k * 6, base - 60 - k * 70), 3.0, Color(INK, 0.4))
		"rug":
			# rolled rug standing on end
			var r := Rect2(x - 26, base - 290, 52, 290)
			draw_rect(r, Color("#8c3b32"))
			for k in 9:
				draw_line(Vector2(r.position.x, r.position.y + 20 + k * 30), Vector2(r.end.x, r.position.y + 30 + k * 30), Color("#d9b45a", 0.55), 3.0)
			draw_rect(r, INK, false, 2.6)
			draw_set_transform(Vector2(x, base - 290), 0, Vector2(1, 0.35))
			draw_circle(Vector2.ZERO, 26, Color("#6e2a24"))
			draw_arc(Vector2.ZERO, 16, 0, TAU, 20, Color("#d9b45a", 0.6), 3.0)
			draw_arc(Vector2.ZERO, 26, 0, TAU, 24, INK, 2.6)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		"chairs":
			# stacked bentwood chairs, upside down on top of each other
			for k in 3:
				var y := base - k * 62
				var col := Color("#6e4529").lightened(k * 0.05)
				_ol(PackedVector2Array([Vector2(x - 50, y - 70), Vector2(x + 50, y - 70), Vector2(x + 50, y - 58), Vector2(x - 50, y - 58)]), col)
				for lx in [-44.0, 38.0]:
					_ol(PackedVector2Array([Vector2(x + lx, y - 58), Vector2(x + lx + 6, y - 58), Vector2(x + lx + 6, y), Vector2(x + lx, y)]), col.darkened(0.1), 2.0)
				_ol(PackedVector2Array([Vector2(x - 46, y - 70), Vector2(x - 40, y - 70), Vector2(x - 40, y - 120), Vector2(x - 46, y - 120)]), col, 2.0)
		"lamp":
			draw_line(Vector2(x, base), Vector2(x, base - 260), INK, 6.0)
			draw_line(Vector2(x, base), Vector2(x, base - 260), Color("#b08d4a"), 3.0)
			_ol(PackedVector2Array([Vector2(x - 40, base - 250), Vector2(x + 40, base - 250), Vector2(x + 26, base - 310), Vector2(x - 26, base - 310)]), Color("#e6cf9e"))
			for k in 4:
				draw_line(Vector2(x - 30 + k * 20, base - 250), Vector2(x - 20 + k * 13, base - 308), Color("#c9a873", 0.6), 2.0)
			draw_set_transform(Vector2(x, base), 0, Vector2(1, 0.3))
			draw_circle(Vector2.ZERO, 30, Color("#5e3b26"))
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		"boards":
			# old doors / boards leaning
			for k in 3:
				var off := k * 26.0
				var pts := PackedVector2Array([Vector2(x - 40 + off, base), Vector2(x - 20 + off, base - 230 + k * 14), Vector2(x + 10 + off, base - 230 + k * 14), Vector2(x - 10 + off, base)])
				_ol(pts, Color("#9a6a44").darkened(k * 0.08))
				draw_line(pts[0].lerp(pts[3], 0.5), pts[1].lerp(pts[2], 0.5), Color("#6e4529", 0.6), 2.0)
