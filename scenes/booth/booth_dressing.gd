extends RefCounted
## Appeal-reactive set dressing for the booth (P7). The display visibly gets better as the appeal
## score rises: hand-made lace edging on the shelves when everything is clean, a string of warm
## bulbs across the header once the booth is "Inviting", and a hand-lettered shelf-talker card under
## every group of matching set pieces shown side by side ("Hollis Bluebird · 3 of 6").
##   const Dress := preload("res://scenes/booth/booth_dressing.gd")
##   var d := Dress.compute()            # {lace, lights, sets:[{name, n, of, x, row, complete}]}
##   Dress.layout_cards(d)               # [{g, rect}] set cards in the lanes under the shelf lips
##   Dress.draw_back(canvas, d, t) / Dress.draw_front(canvas, d, t)

const BL := preload("res://scenes/booth/booth_logic.gd")

const SHELF_Y := {"shelf_top": 262.0, "shelf_mid": 418.0}
const SHELF_X := Vector2(288.0, 992.0)
const LACE_MIN_CLEAN := 0.75
const LIGHTS_MIN_SCORE := 70

static func compute(ap: Dictionary = {}) -> Dictionary:
	if ap.is_empty():
		ap = BL.appeal()
	var parts: Dictionary = ap.get("parts", {})
	var n := int(ap.get("n", 0))
	var d := {"lace": n >= 3 and float(parts.get("clean", 0.0)) >= LACE_MIN_CLEAN,
		"lights": n >= 3 and float(parts.get("stocked", 0.0)) >= 0.6 and int(ap.get("score", 0)) >= LIGHTS_MIN_SCORE, "sets": [], "score": int(ap.get("score", 0))}
	# set pieces on show -> ONE card per set, in the card lane under the lip of the row that holds
	# most of them (centred under those pieces)
	var groups := {}
	for i in GameState.booth.size():
		if i >= BL.SLOTS.size():
			continue
		for u in BL.ST.uids_at(i):   # everything in a stack counts toward its set
			var it: Dictionary = GameState.get_item(str(u))
			if it.is_empty():
				continue
			var sid := str(ItemDB.get_def(str(it.id)).get("set_id", ""))
			if sid == "" or sid == "null":
				continue
			if not groups.has(sid):
				groups[sid] = {"rows": {}, "ids": {}}
			var row := BL.row_of(i)
			if row == "peg":
				row = "shelf_top"   # hung pieces are labelled on the top shelf's lip
			if not groups[sid].rows.has(row):
				groups[sid].rows[row] = []
			(groups[sid].rows[row] as Array).append(float(BL.SLOTS[i].x))
			groups[sid].ids[str(it.id)] = true
	for sid in groups:
		var g: Dictionary = groups[sid]
		var np := (g.ids as Dictionary).size()
		if np < 2:
			continue   # two of the same piece isn't a set on show
		var best_row := ""
		for row in g.rows:
			if best_row == "" or (g.rows[row] as Array).size() > (g.rows[best_row] as Array).size():
				best_row = row
		var xs: Array = g.rows[best_row]
		var sd: Dictionary = ItemDB.get_set(str(sid))
		var of := (sd.get("pieces", []) as Array).size()
		var sum := 0.0
		for x in xs:
			sum += float(x)
		var nm := str(sd.get("name", "Matching set")).trim_prefix("The ")
		(d.sets as Array).append({"name": nm, "n": np, "of": of, "x": sum / xs.size(),
			"row": best_row, "complete": of > 0 and np >= of})
	return d

## Where each set card goes: [{g, rect}] in booth coordinates. Cards sit in their row's lane under
## the shelf lip (BL.CARD_LANE_Y), never over stock, and are pushed apart so they never overlap.
static func layout_cards(d: Dictionary) -> Array:
	var out: Array = []
	var by_row := {}
	for g in d.get("sets", []):
		if not by_row.has(g.row):
			by_row[g.row] = []
		by_row[g.row].append(g)
	for row in by_row:
		var gs: Array = by_row[row]
		gs.sort_custom(func(a, b): return float(a.x) < float(b.x))
		var x_min: float = BL.CARD_LANE_X.x if row != "table" else 236.0
		var x_max: float = BL.CARD_LANE_X.y
		var right := x_min
		var placed: Array = []
		for g in gs:
			var w := _card_w(g)
			var x := maxf(clampf(float(g.x) - w * 0.5, x_min, x_max - w), right)
			right = x + w + 8.0
			placed.append({"g": g, "rect": Rect2(x, float(BL.CARD_LANE_Y.get(row, 420.0)), w, CARD_H)})
		# overflowed the right end: slide the whole lane back left
		if not placed.is_empty():
			var over: float = (placed[-1].rect as Rect2).end.x - x_max
			if over > 0.0:
				for p in placed:
					p.rect.position.x = maxf(x_min, p.rect.position.x - over)
		out.append_array(placed)
	return out

# ---------------------------------------------------------------------------------------------
# behind the stock: string lights across the header
# ---------------------------------------------------------------------------------------------
static func draw_back(c: CanvasItem, d: Dictionary, t: float) -> void:
	if not bool(d.get("lights", false)):
		return
	var pins := [262.0, 430.0, 640.0, 850.0, 1000.0]
	var y0 := 96.0
	var bulb_cols := [Color("#ffd27a"), Color("#ffb36b"), Color("#fff0b8"), Color("#ffc58a")]
	var k := 0
	for p in range(pins.size() - 1):
		var a := Vector2(pins[p], y0)
		var b := Vector2(pins[p + 1], y0)
		var sag := 16.0
		var pts := PackedVector2Array()
		for j in 25:
			var f := j / 24.0
			pts.append(a.lerp(b, f) + Vector2(0, sag * 4.0 * f * (1.0 - f)))
		c.draw_polyline(pts, Color(Palette.INK, 0.7), 1.6, true)
		c.draw_circle(a, 3.0, Palette.BRASS_DARK)
		var nb := int((b.x - a.x) / 34.0)
		for j in range(1, nb):
			var f := float(j) / nb
			var q := a.lerp(b, f) + Vector2(0, sag * 4.0 * f * (1.0 - f))
			var col: Color = bulb_cols[k % bulb_cols.size()]
			var tw := 0.75 + 0.25 * sin(t * 2.2 + k * 1.7)
			Palette.draw_glow(c, q + Vector2(0, 7), 15.0, Color(col, 0.38 * tw))
			c.draw_rect(Rect2(q + Vector2(-2.5, 0), Vector2(5, 4)), Palette.INK)
			var bp := PackedVector2Array([q + Vector2(-4, 4), q + Vector2(4, 4), q + Vector2(3.5, 10), q + Vector2(0, 13), q + Vector2(-3.5, 10)])
			c.draw_colored_polygon(bp, col.lerp(Color.WHITE, 0.3 * tw))
			k += 1
	c.draw_circle(Vector2(pins[-1], y0), 3.0, Palette.BRASS_DARK)

# ---------------------------------------------------------------------------------------------
# in front of the stock: lace edging on the shelf fronts, set cards
# ---------------------------------------------------------------------------------------------
static func draw_front(c: CanvasItem, d: Dictionary, _t: float) -> void:
	if bool(d.get("lace", false)):
		for row in SHELF_Y:
			_lace(c, SHELF_X.x, SHELF_X.y, float(SHELF_Y[row]) + 1.0)
	for p in layout_cards(d):
		_set_card(c, p.g, p.rect)

static func _lace(c: CanvasItem, x0: float, x1: float, y: float) -> void:
	var lace := Color("#fbf6ea")
	var shade := Color("#e2d6bd")
	var h := 13.0
	var sc := 14.0
	var n := int((x1 - x0) / sc)
	sc = (x1 - x0) / n
	# solid band with a scalloped lower edge
	var poly := PackedVector2Array([Vector2(x0, y), Vector2(x1, y)])
	for j in range(n, -1, -1):
		var cx := x0 + j * sc
		poly.append(Vector2(cx, y + h))
		if j > 0:
			for s in range(1, 6):
				var a := PI * s / 6.0
				poly.append(Vector2(cx - sc * 0.5 + cos(a) * sc * 0.5, y + h + sin(a) * 6.0))
	c.draw_colored_polygon(poly, Color(lace, 0.96))
	c.draw_line(Vector2(x0, y + 0.5), Vector2(x1, y + 0.5), Color(shade, 1.0), 1.5)
	c.draw_line(Vector2(x0, y + 4.5), Vector2(x1, y + 4.5), Color(shade, 0.9), 1.0)
	# eyelets & scallop outline
	for j in n:
		var cx := x0 + (j + 0.5) * sc
		c.draw_circle(Vector2(cx, y + 9.0), 2.0, Color(shade.darkened(0.15), 0.95))
		c.draw_arc(Vector2(cx, y + h), sc * 0.5, 0.0, PI, 7, Color(Palette.INK, 0.28), 1.0, true)
	c.draw_polyline(PackedVector2Array([Vector2(x0, y), Vector2(x0, y + h)]), Color(Palette.INK, 0.25), 1.0)

static func _card_text(g: Dictionary) -> String:
	return "%s · %s" % [str(g.name), "complete set!" if bool(g.complete) else "%d of %d" % [int(g.n), int(g.of)]]

const CARD_H := 24.0
const CARD_FS := 16

static func _card_w(g: Dictionary) -> float:
	return Palette.font_hand.get_string_size(_card_text(g), HORIZONTAL_ALIGNMENT_LEFT, -1, CARD_FS).x + 38.0

static func _set_card(c: CanvasItem, g: Dictionary, rc: Rect2) -> void:
	var row := str(g.row)
	var complete := bool(g.complete)
	var txt := _card_text(g)
	var w := rc.size.x
	var hh := rc.size.y
	var rot := -0.012 if row == "table" else 0.012
	var paper := Color("#fff7df") if not complete else Color("#fbe9b7")
	c.draw_set_transform(Vector2(rc.position.x + w * 0.5, rc.position.y), rot, Vector2.ONE)
	var r := Rect2(-w * 0.5, 0, w, hh)
	c.draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0.16, 0.09, 0.05, 0.28))
	Palette.draw_round_rect(c, r, 3.0, paper, Color(Palette.INK, 0.8), 1.6)
	c.draw_line(Vector2(-w * 0.5 + 6, hh - 5), Vector2(w * 0.5 - 6, hh - 5), Color(Palette.ROSE, 0.35), 1.0)
	PIcons.draw(c, "star", Vector2(-w * 0.5 + 14, hh * 0.5), 11, Palette.BRASS_DARK if not complete else Palette.ROSE)
	c.draw_string(Palette.font_hand, Vector2(-w * 0.5 + 26, hh * 0.5 + 6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, CARD_FS, Palette.INK)
	if row != "table":
		# little brass clips holding it to the shelf edge
		for sx in [-w * 0.5 + 10.0, w * 0.5 - 10.0]:
			Palette.draw_round_rect(c, Rect2(sx - 5, -3, 10, 7), 2.0, Palette.BRASS, Color(Palette.INK, 0.8), 1.2)
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
