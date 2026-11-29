extends RefCounted
## P6 shared helpers (thrift, antique store, Swapline). Static only; preload this file:
##   const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")

## Full-screen background TextureRect.
static func bg(path: String, tint: Color = Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	if ResourceLoader.exists(path):
		t.texture = load(path)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.modulate = tint
	return t

static func full_rect(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

## Display size (px) of an item's 512 canvas at "shop" scale.
static func item_px(id: String, base := 1.0) -> float:
	var s := str(ItemDB.get_def(id).get("size", "m"))
	return {"s": 132.0, "m": 168.0, "l": 220.0}.get(s, 150.0) * base

static var _bounds := {}

## Opaque bounds of an item's art, normalised to its 512 canvas (ignores the soft drop-shadow).
static func art_bounds(id: String) -> Rect2:
	if _bounds.has(id):
		return _bounds[id]
	var r := Rect2(0.12, 0.12, 0.76, 0.76)
	var t := ItemDB.thumb(id, 96)
	if t:
		var img := t.get_image()
		if img:
			if img.is_compressed():
				img.decompress()
			var w := img.get_width()
			var h := img.get_height()
			var x0 := w
			var y0 := h
			var x1 := -1
			var y1 := -1
			for y in h:
				for x in w:
					if img.get_pixel(x, y).a > 0.6:
						x0 = mini(x0, x)
						y0 = mini(y0, y)
						x1 = maxi(x1, x)
						y1 = maxi(y1, y)
			if x1 > x0 and y1 > y0:
				r = Rect2(float(x0) / w, float(y0) / h, float(x1 - x0 + 1) / w, float(y1 - y0 + 1) / h)
	_bounds[id] = r
	return r

## Canvas size (px) so the visible piece fits inside max_w x max_h.
static func fit_px(id: String, max_w: float, max_h: float) -> float:
	var b := art_bounds(id)
	return minf(max_w / maxf(b.size.x, 0.05), max_h / maxf(b.size.y, 0.05))

## A "sleeper": worth far more than the asking price. (Only true pieces count.)
static func is_sleeper(inst: Dictionary, price: int) -> bool:
	if not bool(inst.get("authentic", true)):
		return false
	var mv := ItemDB.market_value(inst)
	return mv >= maxi(40, price * 4)

static func nice(v: float) -> int:
	if v < 20.0:
		return maxi(1, int(round(v)))
	if v < 200.0:
		return int(round(v / 5.0) * 5.0)
	if v < 1000.0:
		return int(round(v / 10.0) * 10.0)
	return int(round(v / 25.0) * 25.0)

static func step_for(v: int) -> int:
	if v < 40:
		return 1
	if v < 200:
		return 5
	if v < 1000:
		return 10
	return 25

## Player's eye for authenticity/quality: 0..1 (perks + workshop tools).
static func eye_skill() -> float:
	var s := 0.15
	if GameState.has_perk("keen_eye"):
		s += 0.35
	var tools = GameState.flags.get("ws_tools", {})
	if tools is Dictionary:
		s += 0.06 * float(tools.get("loupe", 0)) + 0.04 * float(tools.get("books", 0))
	return clampf(s, 0.0, 0.95)

static func tool_level() -> int:
	var tools = GameState.flags.get("ws_tools", {})
	if tools is Dictionary:
		return clampi(int(tools.get("loupe", 0)), 0, 3)
	return 0

## Persistent per-venue state dict inside GameState.flags.
static func state(key: String) -> Dictionary:
	var d = GameState.flags.get(key, null)
	if not (d is Dictionary):
		d = {}
		GameState.flags[key] = d
	return d

## Buy an instance: spend, tag, add to inventory, log price. Returns false if you can't afford it.
static func buy(inst: Dictionary, price: int, source: String, reason: String) -> bool:
	if not GameState.spend(price, reason):
		return false
	inst["paid"] = price
	inst["source"] = source
	inst["ask_price"] = 0
	GameState.add_item(inst)
	ItemDB.record_price(str(inst.id), price, source)
	return true

## Draw a 5-point star.
static func star_points(c: Vector2, r_out: float, r_in: float, rot := -PI / 2.0, n := 5) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n * 2:
		var r := r_out if i % 2 == 0 else r_in
		var a := rot + PI * float(i) / float(n)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts

## A four-point twinkle (used for glints).
static func draw_twinkle(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	if r <= 0.5:
		return
	var w := r * 0.18
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(w, -w), c + Vector2(r, 0), c + Vector2(w, w),
		c + Vector2(0, r), c + Vector2(-w, w), c + Vector2(-r, 0), c + Vector2(-w, -w)]), col)
	ci.draw_circle(c, w * 1.4, Color(1, 1, 1, col.a))

## Simple word wrap for _draw() text.
static func wrap(font: Font, text: String, size: int, width: float) -> PackedStringArray:
	var out := PackedStringArray()
	for para in text.split("\n"):
		var line := ""
		for w in para.split(" "):
			var t := w if line == "" else line + " " + w
			if font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and line != "":
				out.append(line)
				line = w
			else:
				line = t
		out.append(line)
	return out

static func pick(rng: RandomNumberGenerator, arr: Array):
	if arr.is_empty():
		return null
	return arr[rng.randi() % arr.size()]

## Small label helper with optional outline.
static func lbl(text: String, font: Font, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Palette.label(text, font, size, col)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func rich(text: String, size := 20, width := 0.0, col := Palette.INK) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = text
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_color_override("default_color", col)
	for k in ["normal_font_size", "bold_font_size", "italics_font_size"]:
		r.add_theme_font_size_override(k, size)
	if width > 0:
		r.custom_minimum_size.x = width
	return r

## Dismiss every toast on screen (so a note doesn't follow you into another view or cover a face).
static func clear_toasts() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for n in ["PatinaToasts", "PatinaToastsLow"]:
		var layer = tree.root.get_node_or_null(n)
		if layer == null:
			continue
		for box in layer.get_children():
			for t in box.get_children():
				if t.has_method("dismiss"):
					t.dismiss()
