extends Control
## P6 Swapline: a seller's photo of a listing — imperfect on purpose. The real item's art on a cluttered
## background (carpet, car seat, floral tablecloth...), shot crooked, cropped oddly, out of focus, with
## bad light (tungsten yellow, fluorescent green), flash glare and sometimes a thumb over the lens.
## Scam listings use a suspiciously perfect "stock" photo with a faint watermark instead.
##   var p := SwapPhoto.new(); p.setup(listing, variant); p.size = Vector2(w, h)
## variant 0 = the listing photo; 1 = the extra photo a seller sends when asked (sharper, condition visible).

const BLUR_SHADER := """
shader_type canvas_item;
uniform float blur = 1.0;
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * blur * 5.0;
	vec4 acc = vec4(0.0);
	float wsum = 0.0;
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			float k = 1.0 - length(vec2(float(x), float(y))) / 3.6;
			acc += texture(TEXTURE, UV + vec2(float(x), float(y)) * px) * k;
			wsum += k;
		}
	}
	COLOR = (acc / wsum) * COLOR;
}
"""
static var _shader: Shader

var listing: Dictionary = {}
var variant := 0
var ph: Dictionary = {}
var _art: TextureRect
var _fx: Control

func setup(l: Dictionary, v := 0) -> void:
	listing = l
	variant = v
	ph = (l.photo as Dictionary).duplicate()
	if v == 1 and not bool(ph.stock):
		ph.blur = 0.08
		ph.rot = -float(ph.rot) * 0.4
		ph.zoom = 1.05
		ph.off = Vector2(0.02, 0.04)
		ph.dark = float(ph.dark) * 0.5
		ph.glare = false
		ph.thumb = false
		ph.flash = false
		ph.crop = false
		ph.clutter = 0
		ph.bg = "table" if str(ph.bg) != "table" else "counter"
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	_art = TextureRect.new()
	var id := str(listing.inst.id)
	_art.texture = ItemDB.thumb(id, 256)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if bool(ph.stock):
		pass
	elif float(ph.blur) > 0.2:
		if _shader == null:
			_shader = Shader.new()
			_shader.code = BLUR_SHADER
		var m := ShaderMaterial.new()
		m.shader = _shader
		m.set_shader_parameter("blur", float(ph.blur))
		_art.material = m
	else:
		ItemDB.apply_look(_art, listing.inst)
	add_child(_art)
	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	if _art == null:
		return
	var s := minf(size.x, size.y)
	var z := 1.0 if bool(ph.stock) else float(ph.zoom)
	var px := s * 1.05 * z
	_art.size = Vector2(px, px)
	_art.pivot_offset = _art.size * 0.5
	var off: Vector2 = Vector2.ZERO if bool(ph.stock) else ph.off
	_art.position = size * 0.5 - _art.size * 0.5 + off * size
	_art.rotation = 0.0 if bool(ph.stock) else float(ph.rot)
	_fx.size = size
	queue_redraw()
	_fx.queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var r := RandomNumberGenerator.new()
	r.seed = int(ph.get("seed", 1)) + variant * 17
	if bool(ph.stock):
		draw_rect(Rect2(0, 0, w, h), Color("#fbfbfa"))
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.2, h * 0.86), Vector2(w * 0.8, h * 0.86), Vector2(w * 0.7, h * 0.92), Vector2(w * 0.3, h * 0.92)]), Color(0, 0, 0, 0.05))
		return
	match str(ph.bg):
		"carpet":
			draw_rect(Rect2(0, 0, w, h), Color("#b39a78"))
			for i in 260:
				draw_rect(Rect2(r.randf() * w, r.randf() * h, 2, 2), Color("#8c7556", 0.6))
			for i in 30:
				var y := r.randf() * h
				draw_line(Vector2(0, y), Vector2(w, y + 20), Color("#c4ad8a", 0.25), 3)
		"table":
			draw_rect(Rect2(0, 0, w, h), Color("#9a6a42"))
			for i in 8:
				var y := i * h / 8.0
				draw_line(Vector2(0, y), Vector2(w, y + 6), Color("#6e4a2c", 0.6), 2)
				for k in 5:
					draw_line(Vector2(r.randf() * w, y + 6 + r.randf() * 20), Vector2(r.randf() * w, y + 8 + r.randf() * 20), Color("#b07c50", 0.4), 1.5)
			# out-of-focus mug in the corner
			draw_circle(Vector2(w * 0.9, h * 0.12), w * 0.12, Color("#e8735a", 0.55))
			draw_circle(Vector2(w * 0.9, h * 0.12), w * 0.08, Color("#3b2a20", 0.35))
		"floral":
			draw_rect(Rect2(0, 0, w, h), Color("#efe2cf"))
			for i in 40:
				var c := Vector2(r.randf() * w, r.randf() * h)
				var col := Color(["#d98a8a", "#8fb5ad", "#e8c44a"][i % 3])
				for k in 5:
					var a := TAU * k / 5.0
					draw_circle(c + Vector2(cos(a), sin(a)) * 6, 4.5, Color(col, 0.7))
				draw_circle(c, 3, Color("#c9a24a", 0.8))
		"carseat":
			draw_rect(Rect2(0, 0, w, h), Color("#5a5d63"))
			for i in 6:
				draw_line(Vector2(i * w / 5.0, 0), Vector2(i * w / 5.0 + 10, h), Color("#44474c"), 3)
			for i in 200:
				draw_rect(Rect2(r.randf() * w, r.randf() * h, 2, 2), Color("#6c7076", 0.6))
			draw_colored_polygon(PackedVector2Array([Vector2(w * 0.75, 0), Vector2(w * 0.88, 0), Vector2(w * 0.4, h), Vector2(w * 0.27, h)]), Color("#2a2c30", 0.85))
		"grass":
			draw_rect(Rect2(0, 0, w, h), Color("#6f9a4f"))
			for i in 300:
				var p := Vector2(r.randf() * w, r.randf() * h)
				draw_line(p, p + Vector2(r.randf_range(-3, 3), -8), Color("#8fbf63", 0.6), 1.5)
		"counter":
			draw_rect(Rect2(0, 0, w, h), Color("#d8d2c4"))
			for i in 220:
				draw_rect(Rect2(r.randf() * w, r.randf() * h, 2, 2), Color("#9c958a", 0.5))
			draw_rect(Rect2(0, 0, w, h * 0.22), Color("#9cc3c0"))
			for i in 8:
				draw_line(Vector2(i * w / 7.0, 0), Vector2(i * w / 7.0, h * 0.22), Color(1, 1, 1, 0.6), 2)
			draw_line(Vector2(0, h * 0.11), Vector2(w, h * 0.11), Color(1, 1, 1, 0.6), 2)
		"dark":
			# a dim back room: the flash only reaches the middle of the frame
			draw_rect(Rect2(0, 0, w, h), Color("#3a332c"))
			draw_rect(Rect2(0, h * 0.62, w, h * 0.38), Color("#4a3f34"))
			draw_line(Vector2(0, h * 0.62), Vector2(w, h * 0.6), Color("#2a241f"), 3)
			draw_rect(Rect2(w * 0.72, h * 0.08, w * 0.2, h * 0.4), Color("#2c2722"))
		"trunk":
			# car boot: grey felt, the bumper lip and a bit of the driveway
			draw_rect(Rect2(0, 0, w, h), Color("#55585e"))
			for i in 260:
				draw_rect(Rect2(r.randf() * w, r.randf() * h, 2, 2), Color("#6a6e75", 0.6))
			draw_rect(Rect2(0, h * 0.86, w, h * 0.14), Color("#2b2d31"))
			draw_rect(Rect2(0, h * 0.84, w, h * 0.03), Color("#9aa0a8"))
			draw_rect(Rect2(w * 0.05, h * 0.05, w * 0.18, h * 0.12), Color("#e6e2d8", 0.8))
		"garage":
			draw_rect(Rect2(0, 0, w, h), Color("#a9a59c"))
			for i in 160:
				draw_rect(Rect2(r.randf() * w, r.randf() * h, 3, 3), Color("#8b877e", 0.5))
			draw_circle(Vector2(w * 0.7, h * 0.7), w * 0.2, Color("#3a3630", 0.25))
			draw_line(Vector2(0, h * 0.4), Vector2(w, h * 0.45), Color("#7c786f", 0.7), 2)
		"tiles":
			# kitchen floor tiles, one cracked
			draw_rect(Rect2(0, 0, w, h), Color("#e9e3d2"))
			var q := w / 5.0
			for y in 8:
				for x in 7:
					if (x + y) % 2 == 0:
						draw_rect(Rect2(x * q - q * 0.5, y * q - q * 0.3, q, q), Color("#3c4a5a", 0.85))
			draw_line(Vector2(w * 0.1, h * 0.2), Vector2(w * 0.3, h * 0.35), Color("#5a5040", 0.6), 2)
		"porch":
			draw_rect(Rect2(0, 0, w, h), Color("#8f7a62"))
			for i in 9:
				var x := i * w / 8.0
				draw_line(Vector2(x, 0), Vector2(x - 20, h), Color("#6a5846"), 3)
			draw_rect(Rect2(0, 0, w, h), Color(1, 0.95, 0.8, 0.12))
		"bed":
			var cols := ["#c46a5a", "#e6d5b5", "#7fb2d9", "#d9b24a", "#8fa58a"]
			var q := w / 4.0
			for y in 6:
				for x in 5:
					draw_rect(Rect2(x * q, y * q, q, q), Color(cols[(x * 3 + y) % cols.size()]))
					draw_rect(Rect2(x * q, y * q, q, q), Color(1, 1, 1, 0.35), false, 2)

	_draw_clutter(r, w, h)

## Out-of-focus junk at the edges of the frame: a cardboard box, a mug, a cat's tail, a sneaker, the TV remote.
func _draw_clutter(r: RandomNumberGenerator, w: float, h: float) -> void:
	var n := int(ph.get("clutter", 0))
	var kinds := ["box", "mug", "cat", "shoe", "remote", "plant"]
	for i in n:
		var k: String = kinds[(int(ph.get("seed", 1)) + i * 3) % kinds.size()]
		var corner: Vector2 = [Vector2(0.08, 0.1), Vector2(0.92, 0.12), Vector2(0.1, 0.9), Vector2(0.9, 0.88)][(int(ph.get("seed", 1)) + i) % 4]
		var c := Vector2(corner.x * w, corner.y * h)
		var u := w * 0.2
		match k:
			"box":
				draw_rect(Rect2(c - Vector2(u, u * 0.7), Vector2(u * 2.0, u * 1.4)), Color("#b98d5a", 0.85))
				draw_rect(Rect2(c - Vector2(u * 0.15, u * 0.7), Vector2(u * 0.3, u * 1.4)), Color("#d9c8a0", 0.7))
			"mug":
				draw_circle(c, u * 0.6, Color("#4f6b8a", 0.8))
				draw_circle(c, u * 0.42, Color("#2a2420", 0.7))
			"cat":
				for j in 8:
					draw_circle(c + Vector2(cos(j * 0.35) * u * 0.9, sin(j * 0.5) * u * 0.4 + j * u * 0.12), u * 0.22, Color("#e09a52", 0.85))
			"shoe":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-u, u * 0.3), c + Vector2(-u * 0.6, -u * 0.4), c + Vector2(u * 0.2, -u * 0.35),
					c + Vector2(u, u * 0.1), c + Vector2(u, u * 0.4)]), Color("#e8e8ee", 0.85))
				draw_rect(Rect2(c + Vector2(-u, u * 0.3), Vector2(u * 2.0, u * 0.18)), Color("#c46a5a", 0.8))
			"remote":
				draw_set_transform(c, 0.6, Vector2.ONE)
				Palette.draw_round_rect(self, Rect2(Vector2(-u * 0.25, -u * 0.8), Vector2(u * 0.5, u * 1.6)), 8, Color("#2a2a2e", 0.9))
				for j in 4:
					draw_circle(Vector2(0, -u * 0.5 + j * u * 0.3), u * 0.07, Color("#c46a5a", 0.8))
				draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			"plant":
				for j in 6:
					var a := -PI * 0.5 + (float(j) - 2.5) * 0.35
					draw_line(c, c + Vector2(cos(a), sin(a)) * u * 1.2, Color("#4f7a3e", 0.85), u * 0.22)

func _draw_fx() -> void:
	var w := size.x
	var h := size.y
	if bool(ph.stock):
		# a faint watermark: the giveaway
		_fx.draw_set_transform(Vector2(w * 0.5, h * 0.5), -0.5, Vector2.ONE)
		for k in 3:
			_fx.draw_string(Palette.font_ui_black, Vector2(-w * 0.55, -h * 0.3 + k * h * 0.3), "stockpix  stockpix", HORIZONTAL_ALIGNMENT_LEFT, -1, int(w * 0.1), Color(0.5, 0.5, 0.5, 0.14))
		_fx.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		return
	var tint: Color = [Color(0, 0, 0, 0), Color(1.0, 0.75, 0.3, 0.2), Color(0.4, 0.6, 1.0, 0.16), Color(0.55, 0.9, 0.4, 0.14)][int(ph.tint)]
	if tint.a > 0:
		_fx.draw_rect(Rect2(0, 0, w, h), tint)
	if float(ph.dark) > 0.0:
		_fx.draw_rect(Rect2(0, 0, w, h), Color(0.05, 0.04, 0.03, float(ph.dark) * 0.6))
	# vignette
	for i in 8:
		var k := float(i) / 8.0
		_fx.draw_rect(Rect2(0, 0, w, h).grow(-k * w * 0.12), Color(0, 0, 0, 0.0), false)
	for i in 6:
		var d := float(i) * 4.0
		_fx.draw_rect(Rect2(d, d, w - d * 2, h - d * 2), Color(0, 0, 0, 0.06), false, 4.0)
	if bool(ph.glare):
		var c := Vector2(w * 0.62, h * 0.36)
		for i in 10:
			_fx.draw_circle(c, w * (0.22 - i * 0.02), Color(1, 1, 0.95, 0.07 + i * 0.03))
	if bool(ph.get("flash", false)):
		# on-camera flash: hot white blob, blown-out centre falling off into gloom
		var fc := Vector2(w * 0.48, h * 0.42)
		for i in 10:
			var k := float(i) / 10.0
			_fx.draw_rect(Rect2(0, 0, w, h).grow(-k * w * 0.32), Color(0, 0, 0, 0.0), false)
		for i in 7:
			var d := float(i) * 7.0
			_fx.draw_rect(Rect2(d, d, w - d * 2, h - d * 2), Color(0, 0, 0, 0.09), false, 7.0)
		for i in 8:
			_fx.draw_circle(fc + Vector2(w * 0.08, -h * 0.06), w * (0.12 - i * 0.013), Color(1, 1, 1, 0.08 + i * 0.07))
		_fx.draw_circle(fc + Vector2(-w * 0.2, h * 0.15), w * 0.02, Color(0.6, 1, 0.9, 0.35))
		_fx.draw_circle(fc + Vector2(-w * 0.28, h * 0.24), w * 0.035, Color(1, 0.7, 0.9, 0.2))
	if bool(ph.get("stamp", false)):
		var ts := "%02d %02d '%02d" % [1 + int(ph.seed) % 12, 1 + int(ph.seed) % 28, 3 + int(ph.seed) % 20]
		var fs := int(maxf(10.0, w * 0.06))
		_fx.draw_string(Palette.font_ui_black, Vector2(w * 0.6, h * 0.94), ts, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.55, 0.15, 0.9))
	if bool(ph.thumb):
		var c := Vector2(w * 0.04, h * 1.02)
		_fx.draw_circle(c, w * 0.3, Color("#d99a86", 0.85))
		_fx.draw_circle(c + Vector2(w * 0.05, -h * 0.05), w * 0.22, Color("#e8b09c", 0.6))
