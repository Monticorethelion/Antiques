extends Control
## One piece on display in the booth: soft contact shadow, the item art with its condition look,
## a little manila price tag tied on, and states for browsing customers (gaze ring, lifted).
## The node covers its slot's footprint (BL.slot_rect); the piece is fitted inside it (contain)
## and the tag hangs in the same footprint, so nothing ever reaches into a neighbour.

const BL := preload("res://scenes/booth/booth_logic.gd")
const SA := preload("res://scenes/booth/stock_age.gd")
const StackArt := preload("res://scenes/booth/stack_art.gd")

var slot := -1
var uid := ""
var inst: Dictionary = {}
## Everything on the spot, bottom to top: more than one for a stack (stacks.gd), whose face is `inst`
var uids: Array = []
var whole := false          # the stack sells only as a set
var art: Control
var tag: PriceTag
var art_size := 100.0
var hanging := false
var riser := 0.0
var back_row := false
var gaze := 0.0            # 0..1 a customer is looking at this
var lifted := 0.0          # 0..1 picked up
var sold := false
## rw3: "new" (a NEW tag), "stale" (faded, dusty, a cobweb in the corner) or "" (stock_age.gd)
var age_state := ""
var _mark: Control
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
	uids = BL.ST.uids_at(slot_i)
	var insts: Array = uids.map(func(u): return GameState.get_item(str(u)))
	var stacked := insts.size() > 1
	whole = stacked and bool(BL.ST.at(slot_i).get("whole", false))
	frac = StackArt.box(insts) if stacked else content_frac(str(it.get("id", "")))
	# CONTAIN: the visible piece fits inside its footprint, leaving the tag's lane on one side
	var top_pad := 8.0 if hanging else 2.0
	# a hanging piece stops a little short of its footprint's foot: the peg footprints dip into the top
	# shelf's headroom, and a tall piece up there (a robot, a lamp) must not end up behind it
	var avail := Vector2(size.x - TAG_INSET - 4.0, size.y - top_pad - (12.0 if hanging else 0.0))
	var cap: float = SIZE_CAP.get(str(def.get("size", "m")), 140.0)
	for si in (insts if stacked else []):
		cap = maxf(cap, float(SIZE_CAP.get(str(ItemDB.get_def(str(si.id)).get("size", "m")), 140.0)))
	art_size = minf(cap, minf(avail.x / frac.size.x, avail.y / frac.size.y))
	var cs := frac.size * art_size
	var lane_l := 2.0 if tag_side == "r" else TAG_INSET + 2.0
	var cx := lane_l + avail.x * 0.5
	var cy := top_pad if hanging else size.y - cs.y
	content = Rect2(Vector2(cx - cs.x * 0.5, cy), cs)
	back_row = false
	riser = 0.0
	if stacked:
		art = StackArt.new()
		art.setup(insts, art_size)
	else:
		art = BL.art(it, art_size, 256)
	art.position = _art_pos()
	art.pivot_offset = Vector2(frac.get_center().x if stacked else 0.5, frac.end.y) * art_size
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
	_pill.draw.connect(_draw_count)
	add_child(_pill)
	# rw3: fresh / stale look, drawn over the piece (under nothing else)
	_mark = Control.new()
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.size = size
	_mark.draw.connect(_draw_age)
	add_child(_mark)
	move_child(_mark, art.get_index() + 1)
	set_age_state(SA.state_of(it))

func set_age_state(st: String) -> void:
	age_state = st
	if art:
		# a stale piece looks tired: a touch faded and dusty
		for a in (art.parts if uids.size() > 1 else [art]):
			a.self_modulate = Color(0.8, 0.74, 0.66) if st == "stale" else Color.WHITE
			# ...and greyed (the condition shader's `stale` wash)
			if a.material is ShaderMaterial:
				(a.material as ShaderMaterial).set_shader_parameter("stale", 1.0 if st == "stale" else 0.0)
	if _mark:
		_mark.queue_redraw()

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
	if _mark and age_state != "":
		_mark.queue_redraw()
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
	var paid := BL.paid_of(inst)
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

## How many are stacked here, at the foot on the side away from the tag: "×4", or "SET ×4" on a stack that
## sells only as a set.
func _draw_count() -> void:
	if uids.size() < 2 or sold:
		return
	var f: Font = Palette.font_ui_black
	var txt := ("SET ×%d" if whole else "×%d") % uids.size()
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 14.0
	var left := tag_side == "r"
	var x := clampf(content.position.x - 4.0 if left else content.end.x + 4.0 - w, 0.0, maxf(0.0, size.x - w))
	var r := Rect2(x, size.y - COUNT_H - 1.0 - 26.0 * lifted, w, COUNT_H)
	Palette.draw_round_rect(_pill, r, 11, Palette.PLUM if whole else Palette.WOOD_DARK, Palette.PAPER_LIGHT, 1.5)
	_pill.draw_string(f, Vector2(r.position.x + 7.0, r.position.y + 16.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)

const COUNT_H := 22.0

## rw3: a NEW ribbon by a fresh piece's top corner; a stale one is washed out (set_age_state), dusty,
## with a filled cobweb in its top corner and a small "9d" dust chip at its foot. All on the side away
## from the price tag.
func _draw_age() -> void:
	if age_state == "" or sold:
		return
	var lift := 26.0 * lifted
	var c := content
	c.position.y -= lift
	var left := tag_side == "r"
	if age_state == "new":
		var f: Font = Palette.font_ui_black
		var txt := "NEW"
		var fs := 17
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 16.0
		var h := 24.0
		# hung off the art's outer top corner: mostly clear of the piece itself
		var px := c.position.x - w * 0.55 if left else c.end.x - w * 0.45
		px = clampf(px, 0.0, maxf(0.0, size.x - w))
		var py := c.position.y - h + 8.0
		py = clampf(py, 0.0, maxf(0.0, size.y - h))
		var rot := -0.12 if left else 0.12
		var ctr := Vector2(px + w * 0.5, py + h * 0.5)
		_mark.draw_set_transform(ctr, rot, Vector2.ONE)
		var r := Rect2(-w * 0.5, -h * 0.5, w, h)
		_mark.draw_rect(Rect2(r.position + Vector2(1.5, 2.5), r.size), Color(Palette.INK, 0.3))
		_mark.draw_rect(r, Palette.TEAL)
		_mark.draw_rect(r, Palette.PAPER_LIGHT, false, 1.5)
		_mark.draw_string(f, Vector2(r.position.x + 8, 6.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.PAPER_LIGHT)
		_mark.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	# stale: a dusting along the top
	var dust := Color(0.93, 0.9, 0.84, 0.8)
	var seed_i := absi(uid.hash())
	for k in 12:
		var fx := float((seed_i >> (k * 2)) % 97) / 97.0
		var p := Vector2(c.position.x + c.size.x * (0.1 + 0.8 * fx), c.position.y + 3.0 + float(k % 3) * 2.5)
		_mark.draw_circle(p, 1.7 + float(k % 2) * 0.7, dust)
	# a cobweb across the corner, filled with a gauzy veil
	var corner := Vector2(c.position.x - 2.0, c.position.y - 4.0) if left else Vector2(c.end.x + 2.0, c.position.y - 4.0)
	corner.x = clampf(corner.x, 1.0, size.x - 1.0)
	corner.y = maxf(1.0, corner.y)
	var sx := 1.0 if left else -1.0
	var web := Color(0.97, 0.96, 0.93, 0.95)
	var shadow := Color(Palette.INK, 0.4)
	var rad := 44.0
	var spokes: Array = []
	for i in 6:
		var a := (PI * 0.5) * float(i) / 5.0
		spokes.append(Vector2(cos(a) * sx, sin(a)))
	var veil := PackedVector2Array([corner])
	for d in spokes:
		veil.append(corner + (d as Vector2) * rad)
	_mark.draw_colored_polygon(veil, Color(0.96, 0.95, 0.92, 0.32))
	for pass_i in 2:
		var col := shadow if pass_i == 0 else web
		var off := Vector2(0.8, 1.2) if pass_i == 0 else Vector2.ZERO
		var wdt := 2.4 if pass_i == 0 else 1.5
		for d in spokes:
			_mark.draw_line(corner + off, corner + off + d * rad, col, wdt, true)
		for ring in [0.3, 0.55, 0.78, 1.0]:
			var pts := PackedVector2Array()
			for d in spokes:
				pts.append(corner + off + d * rad * ring)
			# threads sag a little between spokes
			var sag := PackedVector2Array()
			for i in pts.size() - 1:
				sag.append(pts[i])
				sag.append((pts[i] + pts[i + 1]) * 0.5 - (pts[i] + pts[i + 1] - corner * 2.0).normalized() * 3.0 * ring)
			sag.append(pts[pts.size() - 1])
			_mark.draw_polyline(sag, col, wdt, true)
	# a tiny spider, for character
	var sp: Vector2 = corner + spokes[3] * rad * 0.82
	_mark.draw_line(sp, corner + (spokes[3] as Vector2) * rad * 0.5, Color(Palette.INK, 0.6), 1.0, true)
	_mark.draw_circle(sp, 3.0, Palette.INK)
	# a dust chip with its days on the shelf, at the piece's foot (away from the tag)
	var f2: Font = Palette.font_ui_black
	var dtxt := "%dd" % SA.age(GameState.get_item(uid))
	var fs2 := 14
	var w2 := f2.get_string_size(dtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x + 14.0
	var h2 := 20.0
	var cx := c.position.x + 2.0 if left else c.end.x - w2 - 2.0
	cx = clampf(cx, 0.0, maxf(0.0, size.x - w2))
	# (above a stack's count)
	var cy := clampf(c.end.y - h2 - 4.0 - (COUNT_H if uids.size() > 1 else 0.0), 0.0, maxf(0.0, size.y - h2))
	var cr := Rect2(cx, cy, w2, h2)
	_mark.draw_rect(Rect2(cr.position + Vector2(1, 2), cr.size), Color(Palette.INK, 0.3))
	_mark.draw_rect(cr, Color("#8a7d6c"))
	_mark.draw_rect(cr, Color(0.93, 0.9, 0.84, 0.9), false, 1.5)
	_mark.draw_string(f2, Vector2(cr.position.x + 7, cr.position.y + 15.0), dtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Palette.PAPER_LIGHT)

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
