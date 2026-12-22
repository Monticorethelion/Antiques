extends Control
## Draws a stack (stacks.gd): each piece's own art with its own condition look, arranged the way data/stacks.json
## says. Pieces inside others are drawn whole and then the outer piece's front is laid over them (its art again,
## cut along the mouth's front edge).
##   var a := StackArt.new(); a.setup(insts, unit)     unit: the size one piece's full art square is drawn at
##   StackArt.box(insts) -> Rect2                      where the visible stack sits, in units of that square
##   StackArt.fit(insts, size, cap) -> Control         a stack fitted into a square, for cards and sheets

const ST := preload("res://scenes/booth/stacks.gd")
const TEX := 256

var parts: Array = []       # TextureRects, in drawing order

static var _tex := {}
static var _frac := {}

# ---------------------------------------------------------------------------------------- layout
## [{inst, art, front, pos (top left, in units), rim}] in drawing order.
static func layout(insts: Array) -> Array:
	var g: Dictionary = ST.groups().get(ST.group_for(insts.map(func(i): return str(i.id))), {})
	var its: Array = g.get("items", [])
	var arts: Dictionary = g.get("art", {})
	var rise = g.get("rise", 0.0)
	var look := str(g.get("look", "pile"))
	var out: Array = []
	var y := 0.0
	var lanes := {0: 0.0, 1: 0.0}
	for k in insts.size():
		var id := str(insts[k].id)
		var art := str(arts.get(id, id))
		var f := content_frac(art)
		var p := {"inst": insts[k], "art": art, "front": false, "rim": (g.get("rim", {}) as Dictionary).get(id, [])}
		if look == "row":
			# coupled cars: two to a tier, the engine's tier in front
			var tier := int(k / 2.0)
			p["tier"] = tier
			p["pos"] = Vector2(float(lanes[tier]) - f.position.x, -float(tier) * 0.56 - f.end.y)
			lanes[tier] = float(lanes[tier]) + f.size.x - 0.03
		else:
			p["pos"] = Vector2(-0.5 if look == "nest" else -f.get_center().x, -y - f.end.y)
		out.append(p)
		y += float(rise[its.find(id)]) if rise is Array else float(rise)
	match look:
		"tuck":
			out.reverse()
		"row":
			# centre the tiers on each other, back tier first
			for p in out:
				p.pos.x -= float(lanes[int(p.tier)]) * 0.5
			out = out.slice(2) + out.slice(0, 2)
		"nest":
			for k in range(insts.size() - 2, -1, -1):
				var fr: Dictionary = out[k].duplicate()
				fr["front"] = true
				out.append(fr)
	return out

static func box(insts: Array) -> Rect2:
	var r := Rect2()
	for p in layout(insts):
		var f := content_frac(str(p.art))
		var b := Rect2(p.pos + f.position, f.size)
		r = b if r.size == Vector2.ZERO else r.merge(b)
	return r

func setup(insts: Array, unit: float) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for p in layout(insts):
		var tr := TextureRect.new()
		tr.texture = texture(str(p.art), p.rim if bool(p.front) else [])
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size = Vector2(unit, unit)
		tr.position = (p.pos as Vector2) * unit
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ItemDB.apply_look(tr, p.inst)
		add_child(tr)
		parts.append(tr)

## The whole stack inside a square `sz` wide; `cap` keeps small pieces from being blown up.
static func fit(insts: Array, sz: float, cap := 1.0) -> Control:
	var b := box(insts)
	var unit := minf(sz * cap, minf(sz * 0.96 / b.size.x, sz * 0.96 / b.size.y))
	var holder := Control.new()
	holder.size = Vector2(sz, sz)
	holder.custom_minimum_size = Vector2(sz, sz)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var a = load("res://scenes/booth/stack_art.gd").new()
	a.setup(insts, unit)
	a.position = Vector2(sz * 0.5 - b.get_center().x * unit, sz * 0.5 - b.get_center().y * unit)
	holder.add_child(a)
	return holder

# ---------------------------------------------------------------------------------------- textures
static func _image(art: String) -> Image:
	var t: Texture2D = ItemDB.art(art)
	if t == null:
		return null
	var img := t.get_image()
	if img == null:
		return null
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img

## A piece's art without its ground shadow (it's standing on another piece, not the floor); with `rim`
## (cx, cy, rx, ry, tilt) only the part in front of the mouth's opening. Cached.
static func texture(art: String, rim: Array = []) -> Texture2D:
	var key := art + ("|front" if not rim.is_empty() else "")
	if _tex.has(key):
		return _tex[key]
	var img := _image(art)
	if img == null:
		return null
	img.resize(TEX, TEX, Image.INTERPOLATE_LANCZOS)
	var d := img.get_data()
	# the shadow is never more than a third opaque; the art is solid but for its smoothed edge
	for i in range(3, d.size(), 4):
		if d[i] < 255:
			d[i] = clampi(int((float(d[i]) - 96.0) * 1.61), 0, 255)
	if rim.size() >= 4:
		var c := Vector2(float(rim[0]), float(rim[1])) * TEX
		var rx := float(rim[2]) * TEX * 0.965
		var ry := float(rim[3]) * TEX * 0.9
		var t := tan(deg_to_rad(float(rim[4]) if rim.size() > 4 else 0.0))
		for x in TEX:
			var dx := float(x) + 0.5 - c.x
			var u := 1.0 - (dx / rx) * (dx / rx)
			# the front lip's inner edge in this column (level with the mouth's middle outside it)
			var cut := c.y + dx * t + (ry * sqrt(u) if u > 0.0 else 0.0)
			for y in mini(TEX, int(ceil(cut)) + 1):
				var a := clampf(float(y) + 1.0 - cut, 0.0, 1.0)
				var i := (y * TEX + x) * 4 + 3
				d[i] = int(float(d[i]) * a)
	var tex := ImageTexture.create_from_image(Image.create_from_data(TEX, TEX, false, Image.FORMAT_RGBA8, d))
	_tex[key] = tex
	return tex

## The part of the art square a piece's solid drawing covers (cached), so pieces are fitted by what you
## see and not by the padded box.
static func content_frac(art: String) -> Rect2:
	if _frac.has(art):
		return _frac[art]
	var r := Rect2(0.1, 0.1, 0.8, 0.78)
	var img := _image(art)
	if img != null:
		img.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		var x0 := 128
		var y0 := 128
		var x1 := -1
		var y1 := -1
		for y in range(0, 128, 2):
			for x in range(0, 128, 2):
				if img.get_pixel(x, y).a > 0.5:
					x0 = mini(x0, x)
					x1 = maxi(x1, x)
					y0 = mini(y0, y)
					y1 = maxi(y1, y)
		if x1 > x0 and y1 > y0:
			r = Rect2(x0 / 128.0, y0 / 128.0, (x1 - x0 + 2) / 128.0, (y1 - y0 + 2) / 128.0)
	_frac[art] = r
	return r

static func clear_caches() -> void:
	_tex.clear()
