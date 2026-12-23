extends Control
## P6 Albright's: one curated display, drawn close-up. kind = vitrine | wall | case | floor | back.
##   vitrine  mahogany breakfront with plum velvet backing, glass shelves and brass picture lights
##   wall     salon-hung damask wall with a picture rail, wires and little brass lamps
##   case     a glass jewelry counter seen from above: velvet trays under reflections
##   floor    the parlour: rug, wainscot and plinths for the big pieces
##   back     June's back room: dim, a single bulb, dust sheets, crates, the good stuff on a long table
## Every piece wears one of June's handwritten tickets (a cream card in plum ink).

signal item_tapped(entry: Dictionary, node: Control)

const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")
const ItemNode := preload("res://scenes/venues/thrift/p6_item.gd")

const JUNE_INK := Color("#5a2e5e")
const DAMASK := Color("#5e4466")

var kind := "vitrine"
var entries: Array = []
var nodes: Dictionary = {}
var tags: Dictionary = {}
var _t := 0.0
var _w := Rect2(0, 0, 1280, 720)   # the whole screen, in this display's coordinates
## Vitrine: the matched pair on the velvet riser (set id), or "".
var pair_set := ""

## Slots per display: [centre_x, base_y, max_w, max_h]
const SLOTS := {
	"vitrine": [[310, 318, 170, 150], [520, 318, 160, 150], [770, 318, 160, 150], [975, 318, 170, 150],
		[330, 474, 170, 130], [512, 474, 170, 130], [770, 506, 170, 150], [970, 506, 170, 150]],
	"wall": [[310, 330, 260, 250], [650, 300, 270, 230], [990, 350, 250, 270], [500, 560, 230, 150], [800, 560, 230, 150]],
	"case": [[341, 262, 170, 140], [639, 262, 170, 140], [937, 262, 170, 140], [341, 484, 170, 140], [639, 484, 170, 140], [937, 484, 170, 140]],
	"floor": [[330, 590, 330, 330], [700, 590, 300, 300], [1010, 590, 260, 280]],
	"back": [[300, 540, 210, 190], [560, 540, 210, 190], [820, 540, 210, 190], [1070, 540, 210, 190]],
}

func setup(k: String, list: Array) -> void:
	kind = k
	entries = list

func _ready() -> void:
	ScreenFit.centre(self)
	mouse_filter = Control.MOUSE_FILTER_PASS
	var slots: Array = SLOTS.get(kind, SLOTS.vitrine)
	# each piece keeps its own slot (from its stock key), so a sold piece leaves a gap, not a reshuffle
	var slot_of := {}
	var taken := {}
	for e in entries:
		var k := str(e.key)
		var si := int(k.get_slice("_", k.get_slice_count("_") - 1))
		if si >= 0 and si < slots.size() and not taken.has(si):
			slot_of[k] = si
			taken[si] = true
	for e in entries:
		if not slot_of.has(str(e.key)):
			for si in slots.size():
				if not taken.has(si):
					slot_of[str(e.key)] = si
					taken[si] = true
					break
	if kind == "vitrine":
		var sids := {}
		for e in entries:
			var si: int = slot_of.get(str(e.key), -1)
			if si == 4 or si == 5:
				sids[si] = str(ItemDB.get_def(str(e.inst.id)).get("set_id", ""))
		var s1: String = sids.get(4, "")
		var s2: String = sids.get(5, "")
		var ok1 := s1 != "" and s1 != "<null>"
		var ok2 := s2 != "" and s2 != "<null>"
		if ok1 and (s1 == s2 or not sids.has(5)):
			pair_set = s1
		elif ok2 and not sids.has(4):
			pair_set = s2
	for e in entries:
		if not slot_of.has(str(e.key)):
			continue
		var i: int = slot_of[str(e.key)]
		var sl: Array = slots[i]
		var px := Kit.fit_px(str(e.inst.id), sl[2], sl[3])
		var n = ItemNode.new()
		n.setup(e.inst, px, false)
		if kind == "case":
			var b: Rect2 = n.bounds
			n.position = Vector2(sl[0], sl[1]) - (b.position + b.size * 0.5) * px
		elif kind == "wall":
			# hang by the top of the piece
			n.position = Vector2(sl[0] - px * n.bounds.get_center().x, sl[1] - sl[3] * 0.5 - px * n.bounds.position.y)
			if sl[1] > 500:
				n.place(Vector2(sl[0], sl[1]))
		elif kind == "vitrine" and (i == 4 or i == 5) and pair_set == "":
			n.place(Vector2(sl[0], 506))
		else:
			n.place(Vector2(sl[0], sl[1]))
		n.tapped.connect(func(node): item_tapped.emit(e, node))
		add_child(n)
		nodes[e.key] = n
		var vr: Rect2 = n.visible_rect()
		var tag := PriceTag.make(int(e.price))
		tag.tag_color = Color("#f7f0e2")
		tag.ink = JUNE_INK
		tag.scale = Vector2(0.72, 0.72)
		tag.string_len = 26
		var anchor: Vector2 = n.position + Vector2(vr.end.x + 4, vr.position.y + vr.size.y * 0.2)
		if kind == "case":
			anchor = Vector2(sl[0] + 98, sl[1] - 92)
		if kind == "floor":
			anchor = n.position + Vector2(vr.end.x - 30, vr.position.y + vr.size.y * 0.2)
		tag.position = anchor - Vector2(56 * 0.72, 0)
		tag.tapped.connect(func(): item_tapped.emit(e, n))
		add_child(tag)
		tags[e.key] = tag
	if kind == "vitrine" or kind == "case":
		var glass := Control.new()
		glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Kit.full_rect(glass)
		glass.draw.connect(_draw_glass.bind(glass))
		add_child(glass)
		move_child(glass, get_child_count() - 1 - tags.size())
	set_process(true)

func remove_entry(key: String) -> void:
	for d in [nodes, tags]:
		if d.has(key):
			var n: Control = d[key]
			d.erase(key)
			var tw := n.create_tween()
			tw.tween_property(n, "modulate:a", 0.0, 0.3)
			tw.tween_callback(n.queue_free)

func node_center(key: String) -> Vector2:
	if nodes.has(key):
		var n: Control = nodes[key]
		return n.position + n.visible_rect().get_center()
	return Vector2(640, 360)

func _process(delta: float) -> void:
	_t = PatinaSettings.loop_time(_t + delta)
	if kind == "back" or kind == "case":
		queue_redraw()

# ------------------------------------------------------------------------------------------ drawing
func _draw() -> void:
	# the display itself is built for 1280x720 and stands centred; its room runs out to every edge
	_w = ScreenFit.whole(self)
	match kind:
		"vitrine":
			_damask_wall(_w)
			_draw_vitrine()
		"wall":
			_damask_wall(_w)
			_draw_wall()
		"case":
			_draw_case()
		"floor":
			_damask_wall(Rect2(_w.position, Vector2(_w.size.x, 500 - _w.position.y)))
			_draw_floor()
		"back":
			_draw_back()

func _damask_wall(r: Rect2) -> void:
	draw_rect(r, DAMASK)
	var motif := DAMASK.lightened(0.1)
	var row := floori((r.position.y - 110) / 92.0)
	var y := 110.0 + row * 92
	while y < r.end.y:
		var x := 40.0 + (60.0 if posmod(row, 2) else 0.0) + floorf(r.position.x / 120.0) * 120.0
		while x < r.end.x + 60:
			_fleur(Vector2(x, y), motif)
			x += 120
		y += 92
		row += 1
	# warm light from the left window
	for i in 10:
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x - i * 110, r.size.y), Color(1, 0.85, 0.55, 0.012))

func _fleur(c: Vector2, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -26), c + Vector2(9, -8), c + Vector2(4, 10), c + Vector2(0, 22),
		c + Vector2(-4, 10), c + Vector2(-9, -8)]), col)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(-24, -14), c + Vector2(-20, 6), c + Vector2(-6, 10)]), col)
	draw_colored_polygon(PackedVector2Array([c + Vector2(6, 0), c + Vector2(24, -14), c + Vector2(20, 6), c + Vector2(6, 10)]), col)
	draw_circle(c + Vector2(0, 26), 3, col)

func _mahogany(r: Rect2, base := Color("#6a3a24")) -> void:
	draw_rect(r.grow(3), Palette.INK)
	draw_rect(r, base)
	var k := 0
	var y := r.position.y + 6
	while y < r.end.y:
		draw_line(Vector2(r.position.x + 4, y), Vector2(r.end.x - 4, y + sin(k * 1.7) * 3), Color(base.darkened(0.25), 0.5), 1.5)
		y += 9 + (k % 3) * 4
		k += 1
	draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), Color(1, 0.8, 0.55, 0.25))

func _picture_light(c: Vector2, w := 90.0, down := 220.0) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(-w * 0.4, 6), c + Vector2(w * 0.4, 6), c + Vector2(w * 1.1, down), c + Vector2(-w * 1.1, down)]),
		Color(1, 0.88, 0.6, 0.11))
	Palette.draw_round_rect(self, Rect2(c + Vector2(-w * 0.5, -8), Vector2(w, 16)), 7, Palette.INK)
	Palette.draw_round_rect(self, Rect2(c + Vector2(-w * 0.5 + 2, -6), Vector2(w - 4, 12)), 6, Palette.BRASS)
	draw_line(c + Vector2(-w * 0.4, -3), c + Vector2(w * 0.4, -3), Palette.BRASS_LIGHT, 2)

func _draw_vitrine() -> void:
	var outer := Rect2(170, 96, 940, 560)
	# shadow on the wall
	draw_rect(Rect2(outer.position + Vector2(22, 18), outer.size), Color(0.1, 0.05, 0.08, 0.35))
	_mahogany(outer)
	# crown moulding
	_mahogany(Rect2(150, 90, 980, 26), Color("#7a4630"))
	draw_rect(Rect2(150, 112, 980, 6), Color(Palette.BRASS, 0.8))
	# interior: velvet backing
	var inner := Rect2(200, 134, 880, 386)
	draw_rect(inner, Color("#3e2440"))
	for i in 12:
		draw_rect(Rect2(inner.position.x, inner.position.y + i * 32, inner.size.x, 32), Color(1, 0.8, 0.6, 0.012 * (12 - i)))
	draw_rect(inner, Palette.INK, false, 3)
	# center mullion
	# glass shelves
	for y in [318.0, 506.0]:
		draw_rect(Rect2(inner.position.x, y, inner.size.x, 8), Color(0.85, 0.95, 0.95, 0.55))
		draw_line(Vector2(inner.position.x, y), Vector2(inner.end.x, y), Color(1, 1, 1, 0.8), 2)
		draw_rect(Rect2(inner.position.x, y + 8, inner.size.x, 10), Color(0, 0, 0, 0.25))
	# lower cupboard with drawers
	var low := Rect2(200, 530, 880, 108)
	for i in 3:
		var dr := Rect2(low.position.x + 8 + i * 292, low.position.y + 8, 280, 92)
		draw_rect(dr, Color("#5a2f1d"))
		draw_rect(dr, Palette.INK, false, 2.5)
		draw_rect(dr.grow(-10), Color("#6a3a24"), false, 2)
		draw_circle(dr.get_center(), 9, Palette.INK)
		draw_circle(dr.get_center(), 7, Palette.BRASS)
		draw_circle(dr.get_center() - Vector2(2, 2), 3, Palette.BRASS_LIGHT)
	# picture lights inside the top
	for x in [310.0, 520.0, 770.0, 975.0]:
		_picture_light(Vector2(x, 144), 70, 170)
	if pair_set != "":
		_draw_pair_riser()
	# glass door frames + reflections (drawn later over the items by an overlay? keep subtle here)
	draw_rect(Rect2(636, 134, 8, 386), Color("#5a2f1d"))
	draw_rect(Rect2(636, 134, 8, 386), Palette.INK, false, 1.5)
	# feet
	for x in [190.0, 1060.0]:
		draw_rect(Rect2(x, 656, 30, 30), Palette.INK)
		draw_rect(Rect2(x + 3, 656, 24, 27), Color("#5a2f1d"))
	# floor
	draw_rect(Rect2(_w.position.x, 686, _w.size.x, _w.end.y - 686), Color("#5e3b26"))

## The matched pair sits together on a velvet riser under its own little light, with a brass plaque.
func _draw_pair_riser() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(380, 330), Vector2(460, 330), Vector2(620, 474), Vector2(220, 474)]), Color(1, 0.9, 0.62, 0.10))
	var top := Rect2(232, 474, 380, 12)
	var front := Rect2(232, 486, 380, 20)
	Palette.draw_round_rect(self, top.grow(2), 4, Palette.INK)
	draw_rect(top, Color("#7a3f6e"))
	draw_rect(Rect2(top.position, Vector2(top.size.x, 3)), Color(1, 0.8, 0.9, 0.3))
	draw_rect(front.grow(1), Palette.INK)
	draw_rect(front, Color("#5e2c55"))
	var setn := str(ItemDB.get_set(pair_set).get("name", "A matched pair"))
	var t := "A MATCHED PAIR · %s" % setn.to_upper()
	var f := Palette.font_ui_black
	var fs := 16
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pl := Rect2(422 - w * 0.5 - 12, 484, w + 24, 22)
	Palette.draw_round_rect(self, pl.grow(1.5), 5, Palette.INK)
	Palette.draw_round_rect(self, pl, 4, Palette.BRASS)
	draw_rect(Rect2(pl.position + Vector2(2, 2), Vector2(pl.size.x - 4, 3)), Color(Palette.BRASS_LIGHT, 0.8))
	draw_string(f, Vector2(pl.position.x + 12, pl.position.y + 16), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.INK)
	for x in [pl.position.x + 5, pl.end.x - 5]:
		draw_circle(Vector2(x, pl.position.y + 11), 2, Palette.INK)

func _draw_wall() -> void:
	# picture rail + wainscot
	var x0 := _w.position.x
	var ww := _w.size.x
	draw_rect(Rect2(x0, 120, ww, 12), Color("#7a4630"))
	draw_rect(Rect2(x0 - 4, 120, ww + 8, 12), Palette.INK, false, 2)
	draw_rect(Rect2(x0, 124, ww, 3), Color(Palette.BRASS, 0.7))
	draw_rect(Rect2(x0, 540, ww, _w.end.y - 540), Color("#5a2f1d"))
	draw_rect(Rect2(x0, 536, ww, 10), Color("#7a4630"))
	for i in range(floori(x0 / 180.0) - 1, ceili(_w.end.x / 180.0)):
		draw_rect(Rect2(30 + i * 180, 560, 160, 120), Color("#6a3a24"), false, 3)
	# wires from the rail to each hung piece
	var slots: Array = SLOTS.wall
	for i in mini(entries.size(), slots.size()):
		var sl: Array = slots[i]
		if sl[1] > 500:
			continue
		var top := Vector2(sl[0], sl[1] - sl[3] * 0.5)
		draw_line(Vector2(sl[0] - 30, 130), top + Vector2(-40, 8), Color("#2a1e18", 0.8), 1.5)
		draw_line(Vector2(sl[0] + 30, 130), top + Vector2(40, 8), Color("#2a1e18", 0.8), 1.5)
		draw_circle(Vector2(sl[0] - 30, 130), 4, Palette.BRASS)
		draw_circle(Vector2(sl[0] + 30, 130), 4, Palette.BRASS)
		_picture_light(top + Vector2(0, -24), 70, 200)
	# console table for the lower pieces
	if entries.size() > 3:
		_mahogany(Rect2(360, 562, 620, 20), Color("#7a4630"))
		for x in [380.0, 940.0]:
			draw_rect(Rect2(x, 582, 16, 100), Palette.INK)
			draw_rect(Rect2(x + 3, 582, 10, 98), Color("#5a2f1d"))

func _draw_case() -> void:
	# counter top in mahogany, glass lid over velvet trays, seen from above
	draw_rect(_w, Color("#3b2418"))
	for i in range(floori((_w.position.y - 90) / 32.0), ceili((_w.end.y - 90) / 32.0)):
		draw_line(Vector2(_w.position.x, 90 + i * 32), Vector2(_w.end.x, 96 + i * 32), Color(0, 0, 0, 0.18), 2)
	var frame := Rect2(150, 110, 980, 520)
	draw_rect(Rect2(frame.position + Vector2(16, 18), frame.size), Color(0, 0, 0, 0.4))
	_mahogany(frame, Color("#6a3a24"))
	var vel := frame.grow(-34)
	draw_rect(vel, Color("#22485a"))
	for i in 16:
		draw_rect(Rect2(vel.position.x, vel.position.y + i * vel.size.y / 16.0, vel.size.x, vel.size.y / 16.0), Color(1, 1, 1, 0.01 * (i % 3)))
	# tray dividers (two rows of three)
	for row in 2:
		for col in 3:
			var cell := Rect2(vel.position.x + 18 + col * 298, vel.position.y + 16 + row * 222, 278, 196)
			Palette.draw_round_rect(self, cell, 12, Color("#1b3a49"))
			Palette.draw_round_rect(self, cell.grow(-4), 10, Color("#28566a"))
			draw_rect(Rect2(cell.position + Vector2(10, 8), Vector2(cell.size.x - 20, 4)), Color(1, 1, 1, 0.08))
	draw_rect(vel, Palette.INK, false, 3)
	# little hand-lettered card
	# on the frame, clear of June's own card at the bottom
	var cr := Rect2(868, 94, 236, 44)
	draw_rect(Rect2(cr.position + Vector2(3, 4), cr.size), Color(0, 0, 0, 0.35))
	draw_rect(cr, Color("#f7f0e2"))
	draw_string(Palette.font_hand, cr.position + Vector2(0, 30), "Please ask to handle - J.A.", HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 22, JUNE_INK)

## Reflections on the glass, drawn over the pieces (under June's tickets).
func _draw_glass(g: Control) -> void:
	var r := Rect2(200, 134, 880, 386) if kind == "vitrine" else Rect2(184, 144, 912, 452)
	for k in 3:
		var x0 := r.position.x + 90 + k * 300
		var w := 70.0 - k * 18
		var pts := PackedVector2Array([Vector2(x0, r.position.y), Vector2(x0 + w, r.position.y), Vector2(x0 + w - 160, r.end.y), Vector2(x0 - 160, r.end.y)])
		g.draw_colored_polygon(pts, Color(1, 1, 1, 0.07))
	g.draw_line(r.position + Vector2(6, 6), Vector2(r.end.x - 6, r.position.y + 6), Color(1, 1, 1, 0.25), 2)

func _draw_floor() -> void:
	# wainscot, floorboards, rug in perspective, plinths
	var x0 := _w.position.x
	var ww := _w.size.x
	draw_rect(Rect2(x0, 380, ww, 120), Color("#5a2f1d"))
	for i in range(floori(x0 / 180.0) - 1, ceili(_w.end.x / 180.0)):
		draw_rect(Rect2(30 + i * 180, 396, 160, 90), Color("#6a3a24"), false, 3)
	draw_rect(Rect2(x0, 376, ww, 8), Color("#7a4630"))
	draw_rect(Rect2(x0, 500, ww, _w.end.y - 500), Color("#8a5a3b"))
	for i in 13:
		var y := 500.0 + i * i * 3.2
		if y < _w.end.y:
			draw_line(Vector2(x0, y), Vector2(_w.end.x, y), Color(0, 0, 0, 0.2), 2)
	var rug := PackedVector2Array([Vector2(240, 520), Vector2(1040, 520), Vector2(1220, 712), Vector2(60, 712)])
	draw_colored_polygon(rug, Color("#8e2f36"))
	var rug2 := PackedVector2Array([Vector2(280, 536), Vector2(1000, 536), Vector2(1150, 694), Vector2(130, 694)])
	draw_polyline(rug2 + PackedVector2Array([rug2[0]]), Color(Palette.BRASS, 0.9), 5, true)
	var rug3 := PackedVector2Array([Vector2(330, 556), Vector2(950, 556), Vector2(1060, 676), Vector2(220, 676)])
	draw_polyline(rug3 + PackedVector2Array([rug3[0]]), Color("#24303f", 0.8), 4, true)
	draw_colored_polygon(PackedVector2Array([Vector2(640, 570), Vector2(760, 616), Vector2(640, 664), Vector2(520, 616)]), Color("#24303f", 0.8))
	draw_colored_polygon(PackedVector2Array([Vector2(640, 590), Vector2(710, 616), Vector2(640, 644), Vector2(570, 616)]), Color(Palette.BRASS, 0.85))
	draw_polyline(rug + PackedVector2Array([rug[0]]), Palette.INK, 3, true)
	# window light falling across
	draw_colored_polygon(PackedVector2Array([Vector2(x0, 80), Vector2(260, 80), Vector2(760, 720), Vector2(x0, 720)]), Color(1, 0.9, 0.62, 0.07))

func _draw_back() -> void:
	draw_rect(_w, Color("#2c2a30"))
	# brick back wall, out to both edges and up to the ceiling
	for row in range(floori((_w.position.y - 80) / 28.0), 16):
		var y := 80.0 + row * 28
		var off := 0.0 if posmod(row, 2) == 0 else 40.0
		var x := floorf(_w.position.x / 80.0) * 80.0 - off
		while x < _w.end.x:
			draw_rect(Rect2(x + 2, y + 2, 76, 24), Color("#4a3a38") if posmod(int(x / 80) + row, 3) else Color("#54403c"))
			x += 80
	# shelving with dust sheets
	for sx in [40.0, 1000.0]:
		draw_rect(Rect2(sx, 120, 240, 330), Color("#3a2a22"))
		for k in 4:
			draw_rect(Rect2(sx, 140 + k * 100, 240, 10), Color("#6a4a32"))
		var sheet := PackedVector2Array([Vector2(sx + 10, 150), Vector2(sx + 230, 150), Vector2(sx + 238, 320), Vector2(sx + 180, 300),
			Vector2(sx + 120, 330), Vector2(sx + 60, 302), Vector2(sx + 2, 326)])
		draw_colored_polygon(sheet, Color("#d8d0c0"))
		draw_polyline(sheet + PackedVector2Array([sheet[0]]), Palette.INK, 2.5, true)
		for k in 4:
			draw_line(Vector2(sx + 40 + k * 50, 160), Vector2(sx + 30 + k * 52, 300), Color(0, 0, 0, 0.12), 3)
	# crates
	for c in [[300.0, 330.0], [880.0, 350.0]]:
		draw_rect(Rect2(c[0], c[1], 110, 90), Palette.INK)
		draw_rect(Rect2(c[0] + 3, c[1] + 3, 104, 84), Color("#9a7048"))
		draw_line(Vector2(c[0] + 6, c[1] + 30), Vector2(c[0] + 104, c[1] + 30), Color(0, 0, 0, 0.3), 2)
		draw_line(Vector2(c[0] + 6, c[1] + 60), Vector2(c[0] + 104, c[1] + 60), Color(0, 0, 0, 0.3), 2)
		draw_string(Palette.font_hand, Vector2(c[0] + 12, c[1] + 54), "FRAGILE", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#5a2e1e"))
	# long table with a cloth
	draw_rect(Rect2(150, 550, 1000, 16), Palette.INK)
	draw_rect(Rect2(152, 552, 996, 12), Color("#7a4630"))
	var cloth := PackedVector2Array([Vector2(170, 548), Vector2(1130, 548), Vector2(1110, 640), Vector2(190, 640)])
	draw_colored_polygon(cloth, Color("#e9dfcc"))
	draw_polyline(cloth + PackedVector2Array([cloth[0]]), Palette.INK, 2.5, true)
	for k in 9:
		draw_line(Vector2(240 + k * 100, 560), Vector2(236 + k * 100, 636), Color(0, 0, 0, 0.08), 3)
	for x in [190.0, 1090.0]:
		draw_rect(Rect2(x, 640, 20, 70), Palette.INK)
		draw_rect(Rect2(x + 3, 640, 14, 68), Color("#5a2f1d"))
	# the bulb and its cone of light, gently swinging
	var sw := sin(_t * 0.9) * 0.05
	var bulb := Vector2(640, 150) + Vector2(sin(sw) * 70, 0)
	draw_line(Vector2(640, _w.position.y), bulb, Palette.INK, 2)
	draw_colored_polygon(PackedVector2Array([bulb, bulb + Vector2(-560, 560).rotated(sw), bulb + Vector2(560, 560).rotated(sw)]),
		Color(1, 0.88, 0.55, 0.1))
	Palette.draw_glow(self, bulb, 90, Color(1, 0.85, 0.5, 0.25))
	draw_circle(bulb, 14, Palette.INK)
	draw_circle(bulb, 11, Color("#fff2c8"))
	# dust motes
	for i in 22:
		var p := Vector2(fmod(i * 97.0 + _t * (6 + i % 5), 900.0) + 190.0, fmod(i * 53.0 + _t * (4 + i % 3), 400.0) + 180.0)
		draw_circle(p, 1.6 + (i % 3) * 0.6, Color(1, 0.95, 0.8, 0.35))
