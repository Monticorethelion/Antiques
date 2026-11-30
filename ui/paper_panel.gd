class_name PaperPanel
extends MarginContainer
## A deckled-edge paper card. It's a MarginContainer: add children and they're laid out
## inside `padding`. Looks: "plain" | "card" (printed inner rule) | "note" (lined, handwritten feel)
##   var p := PaperPanel.new(); p.look = "card"; p.tape = true; p.add_child(vbox)

@export var paper_color: Color = Palette.PAPER:
	set(v):
		paper_color = v
		queue_redraw()
@export var look: String = "plain":
	set(v):
		look = v
		queue_redraw()
@export var deckle: float = 4.0
@export var seed: int = 1:
	set(v):
		seed = v
		queue_redraw()
@export var shadow: float = 1.0
@export var tape := false
@export var pin := false
@export var padding: int = 24:
	set(v):
		padding = v
		_apply_padding()
@export var paper_alpha: float = 1.0
## Ruled-line rhythm for look = "note" (match it to your handwriting line height).
@export var note_first_line: float = 66.0
@export var note_spacing: float = 36.0

func _init() -> void:
	seed = randi() % 9973
	_apply_padding()
	resized.connect(queue_redraw)

func _apply_padding() -> void:
	for side in ["left", "right", "top", "bottom"]:
		add_theme_constant_override("margin_" + side, padding)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	Palette.draw_paper(self, r, seed, paper_color, {"amp": deckle, "shadow": shadow, "rule": look == "card", "alpha": paper_alpha})
	if look == "note":
		var y := note_first_line
		while y < size.y - 16:
			draw_line(Vector2(14, y), Vector2(size.x - 14, y), Color(Palette.TEAL, 0.16), 1.0)
			y += note_spacing
		draw_line(Vector2(46, 8), Vector2(46, size.y - 8), Color(Palette.ROSE, 0.3), 1.2)
	if tape:
		_draw_tape(Vector2(size.x * 0.5, 2), -0.05)
	if pin:
		var p := Vector2(size.x * 0.5, 14)
		draw_circle(p + Vector2(2, 3), 9, Color(Palette.INK, 0.25))
		draw_circle(p, 9, Palette.ROSE.darkened(0.1))
		draw_circle(p - Vector2(3, 3), 3.2, Color(1, 1, 1, 0.55))

func _draw_tape(c: Vector2, ang: float) -> void:
	var w := 92.0
	var h := 26.0
	draw_set_transform(c, ang, Vector2.ONE)
	var pts := PackedVector2Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 5
	for i in 7:
		pts.append(Vector2(-w / 2 + w * i / 6.0, -h / 2 + rng.randf_range(-1.5, 1.5)))
	pts.append(Vector2(w / 2 + rng.randf_range(-2, 2), 0))
	for i in 7:
		pts.append(Vector2(w / 2 - w * i / 6.0, h / 2 + rng.randf_range(-1.5, 1.5)))
	pts.append(Vector2(-w / 2 + rng.randf_range(-2, 2), 0))
	draw_colored_polygon(pts, Color("#e9dcb0", 0.78))
	draw_line(Vector2(-w / 2 + 4, -h / 2 + 3), Vector2(w / 2 - 4, -h / 2 + 3), Color(1, 1, 1, 0.35), 2.0)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
