class_name VNStageFloor
extends Control
## Inline-mode staging behind the busts: a warm light pool behind each character's upper body and a
## soft dark floor pool where the bust meets the dialogue box, so the characters sit *in a space*
## instead of floating on the paused gameplay scene. Lives inside the VN camera (zooms with it).
## Only drawn while the stage scrim is up (`strength` follows the scrim).

var strength := 0.0:
	set(v):
		strength = v
		visible = v > 0.002
		queue_redraw()
## Returns the on-stage portraits (Array of Control).
var portraits: Callable
## y of the floor line (the top of the dialogue paper) in stage space.
var floor_y := 560.0

static var _radial: Texture2D

static func _radial_tex() -> Texture2D:
	if _radial:
		return _radial
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 128
	gt.height = 128
	_radial = gt
	return gt

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false

func _process(_d: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	if strength <= 0.002 or not portraits.is_valid():
		return
	var tex := _radial_tex()
	var ps: Array = portraits.call()
	# one shared floor band across the stage so solo and group shots both feel grounded
	var band_c := Color(0.07, 0.05, 0.04, 0.42 * strength)
	draw_texture_rect(tex, Rect2(Vector2(-200, floor_y - 170), Vector2(size.x + 400, 340)), false, band_c)
	for p in ps:
		if not is_instance_valid(p) or p.modulate.a < 0.01:
			continue
		var a: float = p.modulate.a * strength
		var cx: float = p.position.x + p.size.x * 0.5
		var w: float = p.size.x * absf(p.scale.y)
		var top: float = p.position.y + p.get_parent().position.y + p.size.y * (1.0 - absf(p.scale.y))
		var c: Color = p.color if "color" in p else Palette.BRASS
		# warm back-light behind head & shoulders (a whisper of the cast colour in it)
		var lc := Color(Palette.GLOW.lerp(c.lightened(0.3), 0.25), 0.26 * a)
		draw_texture_rect(tex, Rect2(Vector2(cx - w * 0.85, top - 40), Vector2(w * 1.7, w * 1.45)), false, lc)
		# contact shadow pool where the bust meets the floor line
		var sc := Color(0.05, 0.035, 0.03, 0.62 * a)
		draw_texture_rect(tex, Rect2(Vector2(cx - w * 0.72, floor_y - 95), Vector2(w * 1.44, 190)), false, sc)
