extends RefCounted
## Workshop look (P4): the item's condition shader (ItemDB / P3) extended for hands-on work.
##   const Look := preload("res://scenes/workshop/ws_look.gd")
##   var m := Look.material(inst, film)          ShaderMaterial = ItemDB's look + per-pixel work masks
##   var wm := Look.WorkMask.new(192, Color(1,1,1,1));  m.set_shader_parameter("ws_mask", wm.tex)
##
## The condition shader's code is loaded at runtime and patched (so it follows P3's look exactly):
##   ws_mask (default white)  R = 1 - tarnish (paint < 1 for patchy tarnish we polish off)
##                            G = local grime multiplier (1 = as found, 0 = wiped clean)
##                            B = local wear multiplier (chips / scratches / crazing)
##   ws_fx   (default black)  R = polish sheen (bright burnish where rubbed)
##                            G = cut (1 = cut out of the art: missing shard, open tear)
##   (the masks' own alpha is not used: some drivers drop it on ImageTexture.update)
##   ws_film  0..1            an extra patchy grime film for the cleaning view (wiped through ws_mask.G
##                            or a reveal), so scrubbing makes a big visible difference.

static var _shader: Shader = null
static var _patched_ok := false

static func shader() -> Shader:
	if _shader != null:
		return _shader
	var base: Shader = load(ItemDB.CONDITION_SHADER_PATH)
	var code := base.code
	var patched := _patch(code)
	_shader = Shader.new()
	if patched != "":
		_shader.code = patched
		_patched_ok = true
	else:
		_shader.code = code
	return _shader

static func patched() -> bool:
	shader()
	return _patched_ok

static func _patch(code: String) -> String:
	var head := "shader_type canvas_item;"
	var hi := code.find(head)
	var fi := code.find("void fragment()")
	if hi < 0 or fi < 0:
		return ""
	var open := code.find("{", fi)
	# matching close brace of fragment()
	var depth := 0
	var close := -1
	for i in range(open, code.length()):
		var ch := code[i]
		if ch == "{":
			depth += 1
		elif ch == "}":
			depth -= 1
			if depth == 0:
				close = i
				break
	if close < 0:
		return ""
	var body := code.substr(open + 1, close - open - 1)
	var re := RegEx.new()
	re.compile("\\bdirt\\b")
	body = re.sub(body, "ws_dirt", true)
	re.compile("\\bwear\\b")
	body = re.sub(body, "ws_wear", true)
	var tail := "COLOR = outc * vcol;"
	var ti := body.rfind(tail)
	if ti < 0:
		return ""
	var pre := "\n\tvec4 wsm = texture(ws_mask, UV);\n\tvec4 wsf = texture(ws_fx, UV);\n\tfloat ws_dirt = dirt * wsm.g;\n\tfloat ws_wear = wear * wsm.b;\n"
	var epi := """
	{
		float ws_inkd = 1.0 - smoothstep(0.07, 0.17, distance(outc.rgb, INK));
		float ws_body = smoothstep(0.55, 0.9, c.a) * (1.0 - ws_inkd);
		float ws_l = dot(outc.rgb, vec3(0.299, 0.587, 0.114));
		if (ws_film > 0.0 && ws_dirt > 0.0) {
			float fn = fbm(UV * 4.3 + vec2(seed * 0.31, seed * 0.17));
			float fn2 = fbm(UV * 11.0 + vec2(3.0, seed));
			float f = ws_dirt * ws_film * (0.35 + 0.7 * fn + 0.45 * smoothstep(0.35, 0.95, UV.y) + 0.2 * fn2);
			vec3 gm = clamp(grime_col.rgb * 1.55, vec3(0.0), vec3(1.0));
			outc.rgb = mix(outc.rgb, mix(vec3(ws_l), outc.rgb, 0.45) * gm, clamp(f, 0.0, 1.0) * 0.82 * ws_body);
		}
		float ws_t = (1.0 - wsm.r) * (0.6 + 0.55 * fbm(UV * 9.0 + vec2(seed)));
		vec3 tcol = mix(vec3(0.19, 0.2, 0.15), age_col.rgb * 0.55, 0.25) * (0.55 + 0.75 * ws_l);
		outc.rgb = mix(outc.rgb, tcol, clamp(ws_t, 0.0, 1.0) * ws_body);
		float sh = wsf.r * ws_body;
		// burnish: a warm lift that brightens the mid-tones but never blows highlights out to white
		vec3 lifted = outc.rgb + (vec3(1.0) - outc.rgb) * vec3(0.20, 0.16, 0.10) * (1.0 - smoothstep(0.55, 0.9, ws_l));
		outc.rgb = mix(outc.rgb, lifted * vec3(1.06, 1.03, 0.98), clamp(sh, 0.0, 1.0));
		float glint = smoothstep(0.7, 0.95, fbm(UV * 18.0 + vec2(seed * 2.0))) * sh;
		outc.rgb = mix(outc.rgb, mix(outc.rgb, ws_sheen_col.rgb, 0.5), glint * 0.35);
		outc.a *= (1.0 - wsf.g);
	}
	"""
	body = body.substr(0, ti) + epi + body.substr(ti)
	var uniforms := "\nuniform sampler2D ws_mask : hint_default_white, filter_linear;\nuniform sampler2D ws_fx : hint_default_black, filter_linear;\nuniform float ws_film = 0.0;\nuniform vec4 ws_sheen_col : source_color = vec4(1.0, 0.97, 0.86, 1.0);\n"
	var out := code.substr(0, hi + head.length()) + uniforms + code.substr(hi + head.length(), open + 1 - hi - head.length()) + pre + body + code.substr(close)
	return out

## ItemDB's condition look for `inst`, on the patched shader. `film` adds the heavy cleaning-view grime.
static func material(inst: Dictionary, film := 0.0) -> ShaderMaterial:
	var L := ItemDB.art_layers(inst)
	var m := ShaderMaterial.new()
	m.shader = shader()
	m.set_shader_parameter("dirt", L.dirt)
	m.set_shader_parameter("wear", L.wear)
	m.set_shader_parameter("style", L.style)
	m.set_shader_parameter("grime_col", L.grime)
	m.set_shader_parameter("age_col", L.age)
	m.set_shader_parameter("chip_col", L.chip)
	m.set_shader_parameter("shine", L.shine)
	m.set_shader_parameter("seed", L.seed)
	m.set_shader_parameter("ws_film", film)
	return m

## Colour of the illustration at uv (no condition look), from a 128 px thumb image.
static func art_color(img: Image, uv: Vector2) -> Color:
	if img == null:
		return Color("#8a5a3b")
	var p := Vector2i(clampi(int(uv.x * img.get_width()), 0, img.get_width() - 1), clampi(int(uv.y * img.get_height()), 0, img.get_height() - 1))
	return img.get_pixelv(p)

## Average illustration colour around uv (skips ink and transparent pixels).
static func art_color_avg(img: Image, uv: Vector2, r := 0.03) -> Color:
	var acc := Color(0, 0, 0, 0)
	var n := 0.0
	for k in 13:
		var o := Vector2.ZERO if k == 0 else Vector2.from_angle(k * TAU / 12.0) * r * (0.5 + 0.5 * (k % 2))
		var c := art_color(img, uv + o)
		if c.a < 0.8:
			continue
		if Vector3(c.r, c.g, c.b).distance_to(Vector3(0.231, 0.165, 0.125)) < 0.16:
			continue
		acc += c
		n += 1.0
	if n <= 0.0:
		return art_color(img, uv)
	return Color(acc.r / n, acc.g / n, acc.b / n, 1.0)


## A painted per-pixel work mask in item-art UV space.
class WorkMask extends RefCounted:
	var n := 192
	var img: Image
	var tex: ImageTexture
	var dirty := false

	func _init(px := 192, fill := Color(1, 1, 1, 1)) -> void:
		n = px
		img = Image.create(n, n, false, Image.FORMAT_RGBA8)
		img.fill(fill)
		tex = ImageTexture.create_from_image(img)

	func flush() -> void:
		if dirty:
			dirty = false
			tex.update(img)

	func fill_channel(ch: int, v: float, inside: PackedByteArray = PackedByteArray()) -> void:
		for y in n:
			for x in n:
				if not inside.is_empty() and inside[y * n + x] == 0:
					continue
				var c := img.get_pixel(x, y)
				c[ch] = v
				img.set_pixel(x, y, c)
		dirty = true

	## Move channel `ch` toward `target` by up to `rate` (soft round brush). Returns the summed change.
	func brush(uv: Vector2, r_uv: float, ch: int, target: float, rate: float, inside: PackedByteArray = PackedByteArray()) -> float:
		var cx := uv.x * n
		var cy := uv.y * n
		var r := r_uv * n
		var total := 0.0
		for y in range(maxi(0, int(cy - r)), mini(n - 1, int(cy + r)) + 1):
			for x in range(maxi(0, int(cx - r)), mini(n - 1, int(cx + r)) + 1):
				var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length() / r
				if d > 1.0:
					continue
				if not inside.is_empty() and inside[y * n + x] == 0:
					continue
				var c := img.get_pixel(x, y)
				var v: float = c[ch]
				if is_equal_approx(v, target):
					continue
				var step := rate * (1.0 - d * d)
				var nv := move_toward(v, target, step)
				c[ch] = nv
				img.set_pixel(x, y, c)
				total += absf(nv - v)
		if total > 0.0:
			dirty = true
		return total

	## Set channel to v inside a polygon given in UV.
	func fill_poly(poly: PackedVector2Array, ch: int, v: float) -> void:
		var mn := Vector2(1, 1)
		var mx := Vector2(0, 0)
		for p in poly:
			mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
			mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))
		for y in range(maxi(0, int(mn.y * n) - 1), mini(n - 1, int(mx.y * n) + 1) + 1):
			for x in range(maxi(0, int(mn.x * n) - 1), mini(n - 1, int(mx.x * n) + 1) + 1):
				var uv := Vector2((x + 0.5) / n, (y + 0.5) / n)
				if Geometry2D.is_point_in_polygon(uv, poly):
					var c := img.get_pixel(x, y)
					c[ch] = v
					img.set_pixel(x, y, c)
		dirty = true

	## Set channel to v within `half_w` (UV) of a polyline given in UV.
	func stroke(path: PackedVector2Array, half_w: float, ch: int, v: float) -> void:
		if path.size() < 2:
			return
		for i in range(1, path.size()):
			var a := path[i - 1]
			var b := path[i]
			var mn := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(half_w, half_w)
			var mx := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(half_w, half_w)
			for y in range(maxi(0, int(mn.y * n)), mini(n - 1, int(mx.y * n) + 1) + 1):
				for x in range(maxi(0, int(mn.x * n)), mini(n - 1, int(mx.x * n) + 1) + 1):
					var uv := Vector2((x + 0.5) / n, (y + 0.5) / n)
					var q := Geometry2D.get_closest_point_to_segment(uv, a, b)
					if uv.distance_to(q) <= half_w:
						var c := img.get_pixel(x, y)
						c[ch] = v
						img.set_pixel(x, y, c)
		dirty = true

	## Mean of channel over the texels flagged in `inside` (1 = counted).
	func mean(ch: int, inside: PackedByteArray) -> float:
		var s := 0.0
		var k := 0
		for i in inside.size():
			if inside[i] == 0:
				continue
			s += img.get_pixel(i % n, i / n)[ch]
			k += 1
		return s / maxf(1.0, float(k))

## 1 where the item silhouette is (alpha > 0.5), in an n x n grid.
static func silhouette(img: Image, n: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(n * n)
	for y in n:
		for x in n:
			var uv := Vector2((x + 0.5) / n, (y + 0.5) / n)
			var a := 0.0
			if img != null:
				a = img.get_pixel(clampi(int(uv.x * img.get_width()), 0, img.get_width() - 1), clampi(int(uv.y * img.get_height()), 0, img.get_height() - 1)).a
			out[y * n + x] = 1 if a > 0.5 else 0
	return out
