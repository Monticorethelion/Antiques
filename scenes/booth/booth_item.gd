extends Control
## One piece on display in the booth: soft contact shadow, the item art with its condition look,
## a little manila price tag tied on, and states for browsing customers (gaze ring, lifted).
## The node covers its slot's footprint (BL.slot_rect); the piece is fitted inside it (contain)
## and the tag hangs in the same footprint, so nothing ever reaches into a neighbour.

const BL := preload("res://scenes/booth/booth_logic.gd")

var slot := -1
var uid := ""
var inst: Dictionary = {}
var art: TextureRect
var tag: PriceTag
var art_size := 100.0
var hanging := false
var riser := 0.0
var back_row := false
var gaze := 0.0            # 0..1 a customer is looking at this
var lifted := 0.0          # 0..1 picked up
var sold := false
var dim := false:
	set(v):
		dim = v
		modulate = Color(1, 1, 1, 0.35) if v else Color.WHITE
var _t := randf() * 10.0
var _pop := 0.0

## Fraction of the 128px thumb that the piece's opaque art actually covers (cached per item id),
## so pieces are fitted by what you see, not by the padded square art box.
static var _bbox_cache := {}

static func content_frac(id: String) -> Rect2:
	if _bbox_cache.has(id):
		return _bbox_cache[id]
	var r := Rect2(0.1, 0.1, 0.8, 0.78)
	var t: Texture2D = ItemDB.thumb(id, 128)
	if t != null:
		var img := t.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			var x0 := 128
			var y0 := 128
			var x1 := -1
			var y1 := -1
			var w := img.get_width()
			var h := img.get_height()
			for y in range(0, h, 2):
				for x in range(0, w, 2):
					if img.get_pixel(x, y).a > 0.5:
						x0 = mini(x0, x)
						x1 = maxi(x1, x)
						y0 = mini(y0, y)
						y1 = maxi(y1, y)
			if x1 > x0 and y1 > y0:
				r = Rect2(float(x0) / w, float(y0) / h, float(x1 - x0 + 2) / w, float(y1 - y0 + 2) / h)
	_bbox_cache[id] = r
	return r

## Paper part of a PriceTag (112x128 at string_len 30) at TAG_SCALE, relative to the tag's position.
const TAG_SCALE := 0.46
const TAG_STRING := 26.0
const TAG_PAPER := Rect2(8.0 * TAG_SCALE, 0.0, 96.0 * TAG_SCALE, (128.0 - 14.0) * TAG_SCALE)
## How far a tag reaches into its own piece (the rest of the slot width is the piece's).
const TAG_INSET := 20.0
const SIZE_CAP := {"s": 118.0, "m": 151.0, "l": 208.0}

var frac := Rect2()        # content_frac() of this piece
var content := Rect2()     # where the opaque art sits, in this node's coords (at rest)
var tag_side := "r"

func setup(slot_i: int, it: Dictionary) -> void:
	slot = slot_i
	inst = it
	uid = str(it.get("uid", ""))
	var s: Dictionary = BL.SLOTS[slot_i]
	hanging = str(s.kind) == "peg"
	tag_side = str(s.get("tag", "r"))
	var fr := BL.slot_rect(slot_i)
	size = fr.size
	position = fr.position
	pivot_offset = Vector2(size.x * 0.5, size.y)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var def: Dictionary = ItemDB.get_def(str(it.get("id", "")))
	frac = content_frac(str(it.get("id", "")))
	# CONTAIN: the visible piece fits inside its footprint, leaving the tag's lane on one side
	var top_pad := 8.0 if hanging else 2.0
	# a hanging piece stops a little short of its footprint's foot: the peg footprints dip into the top
	# shelf's headroom, and a tall piece up there (a robot, a lamp) must not end up behind it
	var avail := Vector2(size.x - TAG_INSET - 4.0, size.y - top_pad - (12.0 if hanging else 0.0))
	var cap: float = SIZE_CAP.get(str(def.get("size", "m")), 140.0)
	art_size = minf(cap, minf(avail.x / frac.size.x, avail.y / frac.size.y))
	var cs := frac.size * art_size
	var lane_l := 2.0 if tag_side == "r" else TAG_INSET + 2.0
	var cx := lane_l + avail.x * 0.5
	var cy := top_pad if hanging else size.y - cs.y
	content = Rect2(Vector2(cx - cs.x * 0.5, cy), cs)
	back_row = false
	riser = 0.0
	art = BL.art(it, art_size, 256)
	art.position = _art_pos()
	art.pivot_offset = Vector2(art_size * 0.5, art_size * (frac.end.y))
	add_child(art)
	tag = PriceTag.make(BL.ask_of(it))
	tag.scale = Vector2(TAG_SCALE, TAG_SCALE)
	tag.string_len = TAG_STRING
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper_h := (128.0 - TAG_STRING - 14.0) * TAG_SCALE
	var px := size.x - 2.0 - TAG_PAPER.size.x if tag_side == "r" else 2.0
	var py: float
	if hanging:
		py = 0.0   # up by the hook, clear of the top shelf below
	else:
		py = size.y - 4.0 - (TAG_STRING * TAG_SCALE + paper_h)
	tag.position = Vector2(px - TAG_PAPER.position.x, py)
	tag.rotation = -0.04 if tag_side == "r" else 0.04
	add_child(tag)
	_pill = Control.new()
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill.draw.connect(_draw_margin)
	add_child(_pill)

func _art_pos() -> Vector2:
	return content.position - frac.position * art_size

## The visible piece in booth coordinates (at rest).
func content_rect() -> Rect2:
	return Rect2(position + content.position, content.size)

## The price tag's paper in booth coordinates (string and nail excluded).
func tag_rect() -> Rect2:
	var paper_h := (128.0 - TAG_STRING - 14.0) * TAG_SCALE
	return Rect2(position + tag.position + Vector2(TAG_PAPER.position.x, TAG_STRING * TAG_SCALE), Vector2(TAG_PAPER.size.x, paper_h))

## Top of the art box (kept for callers that animate it).
func _art_y() -> float:
	return _art_pos().y

func refresh_price() -> void:
	if tag:
		tag.price = BL.ask_of(inst)
		tag.text = ""
		_pop = 1.0

func set_sold() -> void:
	sold = true
	if tag:
		tag.text = "SOLD"
		tag.tag_color = Color("#f3d9cf")
		tag.ink = Palette.DANGER

func pop() -> void:
	_pop = 1.0

func _process(delta: float) -> void:
	_t += delta
	_pop = maxf(0.0, _pop - delta * 3.0)
	var s := 1.0 + 0.06 * sin(_pop * PI) + 0.08 * lifted
	if art:
		art.scale = Vector2(s, s)
		art.position = _art_pos() - Vector2(0, 26.0 * lifted + sin(_t * 3.0) * 3.0 * lifted)
		if hanging:
			art.rotation = sin(_t * 1.1 + float(slot)) * 0.025
	queue_redraw()

func _draw() -> void:
	var cx := content.get_center().x
	var lift := 26.0 * lifted
	if hanging:
		# twine from the brass hook down to the piece
		var hk := Vector2(float(BL.SLOTS[slot].x) - position.x, BL.HOOK_Y - position.y)
		var top := content.position.y + content.size.y * 0.08 - lift
		var sw := sin(_t * 1.1 + float(slot)) * 2.0
		draw_line(hk + Vector2(0, 3), Vector2(cx + sw - 7, top), Color(Palette.INK, 0.7), 1.8, true)
		draw_line(hk + Vector2(0, 3), Vector2(cx + sw + 7, top), Color(Palette.INK, 0.7), 1.8, true)
		draw_arc(hk + Vector2(0, 2), 4.5, 0, PI, 8, Palette.INK, 2.4, true)
		# soft cast shadow on the pegboard
		_ellipse(Vector2(cx + 6, content.end.y - 2), Vector2(content.size.x * 0.36, 4.0), Color(0.16, 0.09, 0.05, 0.12))
	else:
		var w := content.size.x * (0.9 - 0.2 * lifted)
		var sh := Color(0.16, 0.09, 0.05, 0.28 * (1.0 - 0.5 * lifted))
		_ellipse(Vector2(cx + 4, size.y - 2), Vector2(w * 0.5, 6.0), sh)
		_ellipse(Vector2(cx + 2, size.y - 1), Vector2(w * 0.34, 3.5), Color(sh, sh.a * 1.3))
	if _pill:
		_pill.queue_redraw()
	if gaze > 0.01:
		var c := content.get_center() - Vector2(0, lift)
		var r := maxf(content.size.x, content.size.y) * 0.56 + sin(_t * 5.0) * 3.0
		draw_arc(c, r + 3, 0, TAU, 48, Color(Palette.GLOW, 0.35 * gaze), 9.0, true)
		draw_arc(c, r, 0, TAU, 48, Color(Palette.BRASS_LIGHT, 0.95 * gaze), 3.0, true)
		for i in 4:
			var a := _t * 1.6 + i * TAU / 4.0
			draw_circle(c + Vector2(cos(a), sin(a)) * (r + 1), 3.2, Color(Palette.PAPER_LIGHT, gaze))

## A little pill under the tag: what this tag makes over what you paid (+$9 green, -$7 red).
## Only you see it; it vanishes once the piece is sold.
var show_margin := true
var _pill: Control
func _draw_margin() -> void:
	if not show_margin or sold or tag == null:
		return
	var paid := int(inst.get("paid", 0))
	if paid <= 0:
		return
	var d := BL.ask_of(inst) - paid
	var txt := ("+" if d >= 0 else "-") + Palette.money_str(absi(d))
	var f: Font = Palette.font_ui_black
	var fs := 15
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 12.0
	var tr := tag_rect()
	# just above the tag's paper (over its string): shelf banners and set ribbons sit below tags
	var c := Vector2(tr.get_center().x - position.x, tr.position.y - position.y - 21.0)
	var r := Rect2(c.x - w * 0.5, c.y, w, 20.0)
	r.position.x = clampf(r.position.x, 0.0, maxf(0.0, size.x - w))
	var col := Palette.MONEY.darkened(0.1) if d >= 0 else Palette.DANGER
	_pill.draw_rect(r, Color(col, 0.95))
	_pill.draw_rect(r, Color(Palette.PAPER_LIGHT, 0.85), false, 1.5)
	_pill.draw_string(f, Vector2(r.position.x + 6, r.position.y + 15.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.PAPER_LIGHT)

func _ellipse(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, col)

## Rect in the booth's coordinates where a tap counts as touching this item (>= 72 px), kept
## inside its own footprint so neighbours never steal each other's taps.
func hit_rect() -> Rect2:
	var c := content_rect()
	var r := c.grow_individual(maxf(0.0, (72.0 - c.size.x) * 0.5), maxf(0.0, (72.0 - c.size.y) * 0.5), maxf(0.0, (72.0 - c.size.x) * 0.5), maxf(0.0, (72.0 - c.size.y) * 0.5))
	return r.merge(tag_rect())
