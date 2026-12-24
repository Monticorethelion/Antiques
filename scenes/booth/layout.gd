extends RefCounted
## Where things stand in the booth (2026-12-22, the realistic booth). Every piece has a real size in inches
## (data/sizes.json) and a real place: on the floor, in the low front row, on the wall, or on something that
## holds things (a table, a shelf, a chair's seat). Space is the only limit.
##
## GameState.booth stays a plain list of what's on show (one uid per display, "" for a spare entry; a stack is
## one display, see stacks.gd). This file keeps the place of each entry in GameState.flags["layout"]:
##   pos    {"<slot>": {on, x, y, d, flip, w, h, for, hold}}
##            on    "floor" | "front" | "wall" | "s<slot>:<level>" (on another piece) | "<fixture>:<level>"
##            x     centre: from the booth's left wall, or from the middle of what it stands on (so moving a
##                  table moves everything on it). y: a hanging piece's lower edge above the floor
##            d     0 stands at the back of its surface, 1 at the front (the two may overlap by up to half)
##            w, h  the size on show (a stack's, for a stack); for: the piece it was placed for;
##            hold  the item whose top and shelves others stand on (furniture)
##   fix    {"f1": {kind, on, x, y, w, h, surf, cloth, fill, day, id}}: the mall's own pieces. fill: a stand-in for
##            furniture that left with things on it: same height, same width, never for sale, goes back once empty
##   sold   [{on, x, y, h, price, id}]: a ticket where each sold piece stood, until it's tapped
##   style  {wall, floor, rug, lamps, garland, sign, edge, tags, name}: how the booth is dressed (booth_style.gd)
##   news   [{day, id}]: furniture that left while loaded, for Dot's ledger
## Heights are inches above the floor at the back wall; the front row stands DROP inches nearer (lower on screen).

const KEY := "layout"
const PATH := "res://data/sizes.json"
const DROP := 13.0
## The highest anything may reach.
const CEIL := 88.0
const START_FT := 10
const MAX_FT := 16
const EDGE := 2.0
## The front row: low pieces, on no more than this share of the booth's width.
const FRONT_H := 36.0
const FRONT_SHARE := 0.4
## Room left either side of a piece the game places itself.
const PAD := 0.7
## How far furniture may shift to fit in a place that was another piece's, or narrower.
const SHIFT := 30.0
## Pieces narrower than this get a little velvet pad, and that much room.
const TINY := 3.0
const MIN_SPOTS := 15
const SPARE := 5
const MAX_DISPLAYS := 90
## A piece this wide or tall counts as three displays toward a full booth.
const BIG_W := 28.0
const BIG_H := 40.0

## The mall's own pieces. surf: [back row height, front row height, left, right, headroom (0 = open), kind], inches.
const KINDS := {
	"table": {"name": "Mall table", "w": 44.0, "h": 29.0, "on": "floor", "max": 2,
		"surf": [[29.0, 27.4, -21.0, 21.0, 0.0, "top"], [0.6, 0.0, -18.0, 18.0, 21.0, "under"]]},
	"shelves": {"name": "Tall shelves", "w": 32.0, "h": 66.0, "on": "floor", "max": 2,
		"surf": [[66.0, 65.4, -15.0, 15.0, 0.0, "top"], [50.0, 49.4, -14.4, 14.4, 14.2, "shelf"], [34.0, 33.4, -14.4, 14.4, 14.2, "shelf"],
			[18.0, 17.4, -14.4, 14.4, 14.2, "shelf"], [3.0, 2.4, -14.4, 14.4, 13.2, "shelf"]]},
	"wallshelf": {"name": "Wall shelf", "w": 38.0, "h": 2.0, "on": "wall", "max": 3,
		"surf": [[2.0, 1.4, -18.4, 18.4, 16.0, "shelf"]]},
	"case": {"name": "Glass case", "w": 28.0, "h": 38.0, "on": "floor", "max": 1,
		"surf": [[38.0, 37.2, -13.4, 13.4, 0.0, "top"], [27.0, 25.4, -12.6, 12.6, 9.6, "glass"], [13.0, 12.0, -12.6, 12.6, 12.4, "glass"]]},
	"crate": {"name": "Apple crate", "w": 17.0, "h": 12.0, "on": "floor", "max": 3,
		"surf": [[12.0, 11.0, -8.0, 8.0, 0.0, "top"]]},
	"plinth": {"name": "Plinth", "w": 14.0, "h": 32.0, "on": "floor", "max": 2,
		"surf": [[32.0, 31.0, -6.4, 6.4, 0.0, "top"]]},
	# yours, for the look of it (deco.gd, drawn by deco_art.gd): nothing stands on them
	"prop_fern": {"name": "Potted fern", "w": 17.0, "h": 27.0, "on": "floor", "max": 1, "surf": []},
	"prop_sunflowers": {"name": "Sunflower can", "w": 15.0, "h": 36.0, "on": "floor", "max": 1, "surf": []},
	"prop_umbrella": {"name": "Umbrella stand", "w": 11.0, "h": 39.0, "on": "floor", "max": 1, "surf": []},
	"prop_mirror": {"name": "Standing mirror", "w": 23.0, "h": 64.0, "on": "floor", "max": 1, "surf": []},
	"prop_birdcage": {"name": "Birdcage of flowers", "w": 17.0, "h": 60.0, "on": "floor", "max": 1, "surf": []},
	"prop_lamp": {"name": "Fringed lamp", "w": 18.0, "h": 59.0, "on": "floor", "max": 1, "surf": []},
	"prop_chalkboard": {"name": "Chalkboard", "w": 20.0, "h": 42.0, "on": "floor", "max": 1, "surf": []},
	"prop_dressform": {"name": "Dress form", "w": 15.0, "h": 64.0, "on": "floor", "max": 1, "surf": []},
}

static var _sizes: Dictionary = {}
static var _st: GDScript

static func ST() -> GDScript:
	if _st == null:
		_st = load("res://scenes/booth/stacks.gd")
	return _st

# ============================================================================================ real sizes
static func sizes() -> Dictionary:
	if _sizes.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if typeof(d) == TYPE_DICTIONARY:
			_sizes = d.get("items", {})
	return _sizes

## {w, h, box, go, surf} for an item id; something sensible by size class for one that isn't in the file.
static func size_of(id: String) -> Dictionary:
	if sizes().has(id):
		return _sizes[id]
	var s := str(ItemDB.get_def(id).get("size", "s"))
	var v: float = {"s": 7.0, "m": 13.0, "l": 30.0}.get(s, 9.0)
	return {"w": v, "h": v, "box": [0.1, 0.1, 0.8, 0.8], "go": ["floor"] if s == "l" else ["top"]}

static func box_of(id: String) -> Rect2:
	var b: Array = size_of(id).box
	return Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3]))

static func goes(id: String, where: String) -> bool:
	return (size_of(id).go as Array).has(where)

static func is_tiny(id: String) -> bool:
	var s := size_of(id)
	return maxf(float(s.w), float(s.h)) < TINY

static func is_big(w: float, h: float) -> bool:
	return w >= BIG_W or h >= BIG_H

## Inches per whole art square for a stack (its pieces are drawn at one scale): the bottom piece sets it.
static func stack_unit(ids: Array) -> float:
	var u := 0.0
	for id in ids:
		u = maxf(u, float(size_of(str(id)).w) / box_of(str(id)).size.x)
	return u

## Width and height on show of a piece, or of a stack (bottom to top).
static func dims(ids: Array) -> Vector2:
	if ids.is_empty():
		return Vector2(6, 6)
	var first := size_of(str(ids[0]))
	if ids.size() == 1:
		return Vector2(float(first.w), float(first.h))
	var g: Dictionary = ST().groups().get(ST().group_for(ids), {})
	var look := str(g.get("look", "pile"))
	var w := 0.0
	var h := 0.0
	for id in ids:
		w = maxf(w, float(size_of(str(id)).w))
		h = maxf(h, float(size_of(str(id)).h))
	if look == "tuck":
		return Vector2(w, h)
	if look == "row":
		var tiers := [0.0, 0.0]
		for k in ids.size():
			tiers[int(k / 2.0)] += float(size_of(str(ids[k])).w)
		return Vector2(maxf(tiers[0], tiers[1]), h * (1.85 if ids.size() > 2 else 1.0))
	var unit := stack_unit(ids)
	var its: Array = g.get("items", [])
	var rise = g.get("rise", 0.1)
	var y := 0.0
	var top := 0.0
	for k in ids.size():
		top = maxf(top, y + box_of(str(ids[k])).size.y * unit)
		y += unit * (float(rise[its.find(str(ids[k]))]) if rise is Array else float(rise))
	return Vector2(w, maxf(h, top))

## The item in a stack that others can stand on ("" for nothing that holds anything): the widest.
static func holder_id(ids: Array) -> String:
	var best := ""
	var bw := 0.0
	for id in ids:
		if size_of(str(id)).has("surf") and float(size_of(str(id)).w) > bw:
			best = str(id)
			bw = float(size_of(str(id)).w)
	return best

## An item's surfaces in inches from the middle of its foot, the same shape as KINDS' surf.
static func surfaces_of(id: String) -> Array:
	var s := size_of(id)
	var w := float(s.w)
	var h := float(s.h)
	return (s.get("surf", []) as Array).map(func(f):
		return [float(f[0]) * h, float(f[1]) * h, (float(f[2]) - 0.5) * w, (float(f[3]) - 0.5) * w, float(f[4]) * h, str(f[5])])

# ============================================================================================ the record
static func data() -> Dictionary:
	var d = GameState.flags.get(KEY, null)
	if typeof(d) != TYPE_DICTIONARY or not d.has("pos"):
		d = {"pos": {}, "fix": {}, "sold": [], "style": {}, "news": [], "seq": 0}
		GameState.flags[KEY] = d
		_start(d)
	return d

static func exists() -> bool:
	return typeof(GameState.flags.get(KEY, null)) == TYPE_DICTIONARY

## A new booth: the mall lends tall shelves, a table and a wall shelf.
static func _start(d: Dictionary) -> void:
	_add_fix(d, "shelves", 18.0)
	_add_fix(d, "table", 96.0)
	_add_fix(d, "wallshelf", 98.0, 57.0)

static func _add_fix(d: Dictionary, kind: String, x: float, y := 0.0) -> String:
	d["seq"] = int(d.get("seq", 0)) + 1
	var id := "f%d" % int(d.seq)
	var k: Dictionary = KINDS[kind]
	d.fix[id] = {"kind": kind, "on": str(k.on), "x": x, "y": y, "w": float(k.w), "h": float(k.h), "surf": (k.surf as Array).duplicate(true), "cloth": ""}
	return id

static func feet() -> int:
	return clampi(START_FT + int(GameState.booth_size) - 8, START_FT, MAX_FT)

static func width() -> float:
	return feet() * 12.0

static func pos_of(slot: int) -> Dictionary:
	return data().pos.get(str(slot), {})

static func flip(slot: int) -> void:
	var p := pos_of(slot)
	if not p.is_empty():
		p["flip"] = not bool(p.get("flip", false))

# ============================================================================================ looking things up
## What a holder key ("s4:0", "f2:1") stands for: {x, base, surf (one level, inches), w, h, row, key} or {}.
static func holder(on: String) -> Dictionary:
	var k := on.find(":")
	if k < 0:
		return {}
	var who := on.substr(0, k)
	var lv := int(on.substr(k + 1))
	var r := body(who)
	if r.is_empty() or lv < 0 or lv >= (r.surf as Array).size():
		return {}
	r["level"] = lv
	r["sf"] = r.surf[lv]
	r["key"] = on
	return r

## Something that stands or hangs in the booth and may hold things: {who, x, base, w, h, row, surf}. base: the height
## of its foot. {} if it isn't there.
static func body(who: String) -> Dictionary:
	var d := data()
	if who.begins_with("f"):
		var f: Dictionary = d.fix.get(who, {})
		if f.is_empty():
			return {}
		return {"who": who, "x": float(f.x), "base": _base(str(f.on), float(f.get("y", 0.0))), "w": float(f.w), "h": float(f.h), "row": str(f.on), "surf": f.surf}
	var p: Dictionary = d.pos.get(who.substr(1), {})
	if p.is_empty() or str(p.get("hold", "")) == "" or not _live(int(who.substr(1)), p):
		return {}
	var x := float(p.x)
	var base := _base(str(p.on), float(p.get("y", 0.0)))
	var row := str(p.on)
	if row.contains(":"):
		var up := holder(row)   # (a milking stool on a table)
		if up.is_empty():
			return {}
		x += float(up.x)
		base = float(up.base) + float(up.sf[1 if int(p.get("d", 0)) == 1 else 0])
		row = "up"
	return {"who": who, "x": x, "base": base, "w": float(p.w), "h": float(p.h), "row": row, "surf": surfaces_of(str(p.hold))}

static func _base(on: String, y: float) -> float:
	return y if on == "wall" else (-DROP if on == "front" else 0.0)

## A slot's place counts while its piece is still the one it was placed for.
static func _live(slot: int, p: Dictionary) -> bool:
	return slot >= 0 and slot < GameState.booth.size() and str(GameState.booth[slot]) != "" and str(GameState.booth[slot]) == str(p.get("for", ""))

## Where a place is in the booth: x from the left wall, y the height of its foot (Rect2: position = lower left).
static func rect_of(p: Dictionary) -> Rect2:
	var on := str(p.get("on", ""))
	var x := float(p.get("x", 0.0))
	var y := _base(on, float(p.get("y", 0.0)))
	if on.contains(":"):
		var h := holder(on)
		if h.is_empty():
			return Rect2()
		x += float(h.x)
		y = float(h.base) + float(h.sf[1 if int(p.get("d", 0)) == 1 else 0])
	return Rect2(x - float(p.w) * 0.5, y, float(p.w), float(p.h))

static func rect_of_slot(slot: int) -> Rect2:
	var p := pos_of(slot)
	return rect_of(p) if not p.is_empty() else Rect2()

static func live_slots() -> Array:
	var out: Array = []
	var pos: Dictionary = data().pos
	for k in pos:
		if _live(int(k), pos[k]):
			out.append(int(k))
	return out

## Everything standing on one body, any level.
static func on_body(who: String) -> Array:
	var out: Array = []
	var pos: Dictionary = data().pos
	for k in pos:
		if str(pos[k].on).begins_with(who + ":") and _live(int(k), pos[k]):
			out.append(int(k))
	return out

## Which display group a slot belongs to, for "matching pieces side by side": the piece of furniture it's on, or
## its stretch of wall or floor.
static func group_of(slot: int) -> String:
	var p := pos_of(slot)
	if p.is_empty() or not _live(slot, p):
		return "?"
	var on := str(p.on)
	if on.contains(":"):
		return on.substr(0, on.find(":"))
	return "%s@%d" % ["wall" if on == "wall" else "floor", int(float(p.x) / 48.0)]

## Displays toward a full booth: a big piece of furniture counts as three.
static func weight_shown() -> int:
	var n := 0
	var pos := data().pos as Dictionary
	for i in GameState.booth.size():
		if str(GameState.booth[i]) == "":
			continue
		var it: Dictionary = GameState.get_item(str(GameState.booth[i]))
		if it.is_empty() or bool(it.get("display_only", false)) or GameState.not_for_sale(it):
			continue
		var s := size_of(str(it.id))
		n += 3 if is_big(float(s.w), float(s.h)) else 1
	return n

# ============================================================================================ does it fit
## A picture of what's where, built once per question: {bodies: [body], occ: {on: [[x0, x1, d, slot, h]]}, wall:
## [Rect2], front: [Rect2], stock: [Rect2 of everything on a back-row body]}. `skip`: slots to leave out.
static func scene(skip: Array = [], skip_fix: Array = []) -> Dictionary:
	var d := data()
	var sc := {"bodies": [], "occ": {}, "wall": [], "front": [], "stock": [], "W": width()}
	for id in d.fix:
		if skip_fix.has(id):
			continue
		var b := body(id)
		sc.bodies.append(b)
		_add_body(sc, b, id)
	for k in d.pos:
		var s := int(k)
		var p: Dictionary = d.pos[k]
		if skip.has(s) or not _live(s, p):
			continue
		var on := str(p.on)
		if on.contains(":") and (skip.has(int(on.substr(1, on.find(":") - 1))) and on.begins_with("s")):
			continue
		if str(p.get("hold", "")) != "":
			var b := body("s" + str(k))
			if not b.is_empty():
				sc.bodies.append(b)
		var r := rect_of(p)
		if on == "wall":
			sc.wall.append(r)
		elif on == "front":
			sc.front.append(r)
		elif on.contains(":"):
			sc.stock.append(r)
		if not sc.occ.has(on):
			sc.occ[on] = []
		sc.occ[on].append([float(p.x) - float(p.w) * 0.5, float(p.x) + float(p.w) * 0.5, int(p.get("d", 0)), s, float(p.h)])
	return sc

static func _add_body(sc: Dictionary, b: Dictionary, _id: String) -> void:
	var r := Rect2(float(b.x) - float(b.w) * 0.5, float(b.base), float(b.w), float(b.h))
	if str(b.row) == "wall":
		# a wall shelf keeps a hand's height clear above it for what stands there
		sc.wall.append(Rect2(r.position, Vector2(r.size.x, 14.0)))
		return
	if str(b.row) == "front":
		sc.front.append(r)
	if not sc.occ.has(str(b.row)):
		sc.occ[str(b.row)] = []
	sc.occ[str(b.row)].append([r.position.x, r.end.x, 0, -1, r.size.y])

static func _overlap(a0: float, a1: float, b0: float, b1: float) -> float:
	return maxf(0.0, minf(a1, b1) - maxf(a0, b0))

static func _area(a: Rect2, b: Rect2) -> float:
	return _overlap(a.position.x, a.end.x, b.position.x, b.end.x) * _overlap(a.position.y, a.end.y, b.position.y, b.end.y)

## Would a low piece in the front row stand in front of this?
static func _hidden(sc: Dictionary, r: Rect2) -> bool:
	for f in sc.front:
		if _area(f, r) > r.get_area() * 0.35:
			return true
	return false

## How a piece `w` wide sits among what's already on one surface or row: the free x nearest `want`, or NAN.
## `pad`: room to leave either side.
static func _gap(occ: Array, x0: float, x1: float, w: float, want: float, pad: float) -> float:
	var l: Array = []
	for o in occ:
		l.append([float(o[0]) - pad, float(o[1]) + pad])
	l.sort_custom(func(a, b): return a[0] < b[0])
	var best := NAN
	var at := x0
	l.append([x1 + 0.001, x1 + 0.001])
	for o in l:
		if float(o[0]) - at >= w - 0.01:
			var c := clampf(want, at + w * 0.5, maxf(at + w * 0.5, float(o[0]) - w * 0.5))
			if is_nan(best) or absf(c - want) < absf(best - want):
				best = c
		at = maxf(at, float(o[1]))
	return best

## Can this stand on that surface at all (kind, height, width)?
static func surface_takes(ids: Array, sz: Vector2, b: Dictionary, sf: Array) -> bool:
	var kind := str(sf[5])
	var id := str(ids[-1])
	if kind == "seat":
		if not goes(id, "seat"):
			return false
	elif not goes(id, "top") and not (kind == "under" and goes(id, "floor") and not size_of(id).has("surf")):
		return false
	if maxf(sz.x, TINY) > float(sf[3]) - float(sf[2]) + 0.01:
		return false
	var top := float(sf[4])
	var room := top if top > 0.0 else CEIL - float(b.base) - float(sf[0])
	if str(b.row) == "front" and top <= 0.0:
		room = minf(room, 22.0)
	return sz.y <= room + 0.01

## The nearest place to (x, y) for a piece in `where` ("floor", "front", "wall" or a holder key): a place
## {on, x, y, d} or {} if there's no room. x for a holder key is from the booth's left wall, like the rest.
## `loose`: the player is placing it, so it may stand in front of its neighbours by up to half.
static func snap(sc: Dictionary, ids: Array, where: String, x: float, y := 60.0, loose := true) -> Dictionary:
	var sz := dims(ids)
	var id := str(ids[-1])
	var w := maxf(sz.x, TINY + 0.4)
	match where:
		"floor", "front":
			# (a stack stands on its bottom piece)
			if not goes(str(ids[0]), "floor") or sz.y > (FRONT_H if where == "front" else CEIL):
				return {}
			var occ: Array = sc.occ.get(where, [])
			if where == "front":
				var used := w
				for o in occ:
					used += float(o[1]) - float(o[0])
				if used > float(sc.W) * FRONT_SHARE:
					return {}
			var c := _gap(occ + _blocks(sc, where, sz), EDGE, float(sc.W) - EDGE, w, x, 0.3 if loose else PAD)
			return {} if is_nan(c) else {"on": where, "x": c, "y": 0.0, "d": 0}
		"wall":
			if not goes(id, "wall"):
				return {}
			return _snap_wall(sc, sz, x, y, loose)
	for b in sc.bodies:
		if not where.begins_with(str(b.who) + ":"):
			continue
		var sf: Array = b.surf[int(where.substr(where.find(":") + 1))]
		if not surface_takes(ids, sz, b, sf):
			return {}
		var occ2: Array = sc.occ.get(where, [])
		var want := x - float(b.x)
		var c2 := _gap(occ2, float(sf[2]), float(sf[3]), w, want, 0.2 if loose else PAD)
		var d := 0
		if is_nan(c2) and loose:
			# no clear gap: stand it in front, over no more than half of anything behind
			var front := occ2.filter(func(o): return int(o[2]) == 1)
			c2 = _gap(front, float(sf[2]), float(sf[3]), w, want, 0.2)
			d = 1
			if not is_nan(c2):
				for o in occ2:
					if int(o[2]) == 0 and _overlap(c2 - w * 0.5, c2 + w * 0.5, o[0], o[1]) > 0.5 * (float(o[1]) - float(o[0])):
						return {}
		if is_nan(c2):
			return {}
		var r := Rect2(float(b.x) + c2 - w * 0.5, float(b.base) + float(sf[0]), w, sz.y)
		if str(b.row) != "front" and _hidden(sc, r):
			return {}
		if float(sf[4]) <= 0.0:
			for wr in sc.wall:
				if _area(wr, r) > (0.5 if loose else 0.02) * (wr as Rect2).get_area():
					return {}
		return {"on": where, "x": c2, "y": 0.0, "d": d}
	return {}

## What the floor rows can't have in front of or behind a new piece, as extra taken stretches.
static func _blocks(sc: Dictionary, where: String, sz: Vector2) -> Array:
	var out: Array = []
	if where == "floor":
		for r in sc.wall:
			if (r as Rect2).position.y < sz.y - 1.0:
				out.append([r.position.x, r.end.x])
	else:
		# a front piece may not hide stock standing low behind it
		for r in sc.stock:
			if (r as Rect2).position.y >= 0.0 and r.position.y + r.size.y * 0.4 < sz.y - DROP:
				out.append([r.position.x + r.size.x * 0.3, r.end.x - r.size.x * 0.3])
	return out

static func _wall_free(sc: Dictionary, r: Rect2, loose: bool) -> bool:
	if r.position.x < EDGE or r.end.x > float(sc.W) - EDGE or r.end.y > CEIL or r.position.y < 14.0:
		return false
	for o in sc.wall:
		if r.grow(0.3 if loose else 1.0).intersects(o):
			return false
	for b in sc.bodies:
		if str(b.row) == "wall" or str(b.row) == "up":
			continue
		if _area(Rect2(float(b.x) - float(b.w) * 0.5, float(b.base), float(b.w), float(b.h)), r) > r.get_area() * (0.12 if loose else 0.0):
			return false
	for o in sc.stock:
		if _area(o, r) > r.get_area() * (0.35 if loose else 0.03):
			return false
	for o in sc.occ.get("floor", []):
		if _overlap(o[0], o[1], r.position.x, r.end.x) > 0.5 and float(o[4]) > r.position.y + 1.0:
			return false
	return true

static func _snap_wall(sc: Dictionary, sz: Vector2, x: float, y: float, loose: bool) -> Dictionary:
	var best := {}
	var bd := 1e9
	var ys: Array = []
	if loose:
		ys.append(clampf(y - sz.y * 0.5, 14.0, CEIL - sz.y))
	var top := CEIL - sz.y
	var yy := top
	while yy >= (14.0 if loose else minf(34.0, top)):
		ys.append(yy)
		yy -= 5.0
	var xs := [clampf(x, EDGE + sz.x * 0.5, float(sc.W) - EDGE - sz.x * 0.5), EDGE + sz.x * 0.5, float(sc.W) - EDGE - sz.x * 0.5]
	for o in sc.wall:
		xs.append((o as Rect2).position.x - sz.x * 0.5 - 1.2)
		xs.append(o.end.x + sz.x * 0.5 + 1.2)
	for o in sc.occ.get("floor", []):
		xs.append(float(o[0]) - sz.x * 0.5 - 1.0)
		xs.append(float(o[1]) + sz.x * 0.5 + 1.0)
	for vy in ys:
		for vx in xs:
			var dd := absf(float(vx) - x) + absf(float(vy) + sz.y * 0.5 - y) * 1.3
			if dd < bd and _wall_free(sc, Rect2(float(vx) - sz.x * 0.5, float(vy), sz.x, sz.y), loose):
				bd = dd
				best = {"on": "wall", "x": float(vx), "y": float(vy), "d": 0}
	return best

# ============================================================================================ finding a place
## The place that suits a piece best among what's free, or {}: pictures and clothes hang, furniture stands, small
## things go on shelves and tables beside the rest of their set. Never moves anything.
static func find(ids: Array, sc: Dictionary = {}) -> Dictionary:
	if ids.is_empty():
		return {}
	if sc.is_empty():
		sc = scene()
	var id := str(ids[-1])
	var sz := dims(ids)
	if goes(id, "wall"):
		var p := snap(sc, ids, "wall", _sib_x(id, "wall", float(sc.W) * 0.5), 64.0, false)
		if not p.is_empty():
			return p
	var best := {}
	var bs := -1e9
	var sid := str(ItemDB.get_def(id).get("set_id", ""))
	var sibs := _siblings(sid)
	for b in sc.bodies:
		var who := str(b.who)
		for lv in (b.surf as Array).size():
			var sf: Array = b.surf[lv]
			if not surface_takes(ids, sz, b, sf):
				continue
			var top := float(sf[4])
			var sc_v := -absf(float(b.base) + float(sf[0]) - 40.0) * 0.02
			if top > 0.0:
				sc_v += 1.2 * sz.y / top
			match str(sf[5]):
				"under":
					sc_v -= 3.0 if not goes(id, "floor") else 0.0
				"glass":
					sc_v += 2.0 if maxf(sz.x, sz.y) < 8.0 else 0.0
				"seat":
					sc_v += 1.0
			if sibs.has(who):
				sc_v += 4.0
				if (sibs[who] as Array).has(lv):
					sc_v += 2.0
			if sc_v <= bs:
				continue
			var key := "%s:%d" % [who, lv]
			var want := float(b.x) + float(sf[2])
			var p2 := snap(sc, ids, key, want, 0.0, false)
			if p2.is_empty():
				continue
			bs = sc_v
			best = p2
	if goes(id, "floor") and (best.is_empty() or size_of(id).has("surf")):
		for row in ["floor", "front"]:
			var p3 := snap(sc, ids, row, float(sc.W) * (0.5 if row == "floor" else 0.4), 0.0, false)
			if not p3.is_empty():
				return p3
	return best

## {who: [levels]} where pieces of the same set stand.
static func _siblings(sid: String) -> Dictionary:
	var out := {}
	if sid == "" or sid == "null":
		return out
	var pos: Dictionary = data().pos
	for k in pos:
		var p: Dictionary = pos[k]
		if str(p.get("set", "")) != sid or not _live(int(k), p):
			continue
		var on := str(p.on)
		var c := on.find(":")
		if c > 0:
			var w := on.substr(0, c)
			if not out.has(w):
				out[w] = []
			out[w].append(int(on.substr(c + 1)))
	return out

static func _sib_x(id: String, on: String, other: float) -> float:
	var sid := str(ItemDB.get_def(id).get("set_id", ""))
	if sid == "" or sid == "null":
		return other
	for p in data().pos.values():
		if str(p.get("set", "")) == sid and str(p.on) == on:
			return float(p.x)
	return other

# ============================================================================================ putting things in place
static func ids_at(slot: int) -> Array:
	return ST().ids_of(ST().uids_at(slot))

## Writes a place down for a slot. `uid`: the piece it's for (the stack's face).
static func write(slot: int, p: Dictionary, uid: String, ids: Array) -> void:
	var sz := dims(ids)
	var q := p.duplicate()
	q["w"] = maxf(sz.x, 1.0)
	q["h"] = sz.y
	q["for"] = uid
	q["hold"] = holder_id(ids)
	var sid := str(ItemDB.get_def(str(ids[-1])).get("set_id", "")) if not ids.is_empty() else ""
	q["set"] = "" if sid == "null" else sid
	data().pos[str(slot)] = q
	_clear_tickets(q)

## The first spare entry in GameState.booth (the list grows as needed), or -1 with the booth absurdly full.
static func blank_slot() -> int:
	for i in GameState.booth.size():
		if GameState.booth[i] == null or str(GameState.booth[i]) == "":
			return i
	if GameState.booth.size() >= MAX_DISPLAYS:
		return -1
	GameState.booth.append("")
	return GameState.booth.size() - 1

## Finds the best free place for a piece and keeps it ready under the slot returned: put the piece's uid in
## GameState.booth[slot] and it stands there. -1 if there's no room for it.
static func reserve(inst: Dictionary) -> int:
	settle()
	var ids := [str(inst.get("id", ""))]
	var p := find(ids)
	if p.is_empty():
		p = _make_room(ids)
	if p.is_empty():
		return -1
	var s := blank_slot()
	if s < 0:
		return -1
	write(s, p, str(inst.get("uid", "")), ids)
	data().pos[str(s)]["new"] = true
	return s

## Could this go out right now? Nothing changes (the answer to reserve() without doing it).
static func room_for(inst: Dictionary) -> bool:
	var ids := [str(inst.get("id", ""))]
	if not find(ids).is_empty():
		return true
	var d := data()
	var fix: Dictionary = (d.fix as Dictionary).duplicate()
	var sold: Array = d.sold
	var ok := not _make_room(ids).is_empty()
	d["fix"] = fix
	d["sold"] = sold
	return ok

## No room as things stand: furniture, clothes and pictures may take the place of a mall table or shelves with nothing on them (they go
## back), and small things bring the mall's shelves or table in while there's floor for them. The place, or {}.
static func _make_room(ids: Array) -> Dictionary:
	var d := data()
	var hangs := goes(str(ids[-1]), "wall")
	if hangs or (goes(str(ids[-1]), "floor") and size_of(str(ids[-1])).w > 12.0):
		if hangs:
			# hung close: just over the edge of what stands below it, as people do
			var tight := snap(scene(), ids, "wall", width() * 0.5, 64.0, true)
			if not tight.is_empty():
				return tight
		var first := "wall" if hangs else "floor"
		var idle: Array = d.fix.keys().filter(func(k): return on_body(k).is_empty())
		idle.sort_custom(func(a, b): return str(d.fix[a].on) == first and str(d.fix[b].on) != first)
		for n in range(1, idle.size() + 1):
			var out := idle.slice(0, n)
			var kept := {}
			for k in out:
				kept[k] = d.fix[k]
				d.fix.erase(k)
			var p := find(ids)
			if not p.is_empty():
				d["sold"] = (d.sold as Array).filter(func(t): return not out.any(func(k): return str(t.on).begins_with(str(k) + ":")))
				return p
			for k in kept:
				d.fix[k] = kept[k]
		return {}
	if not goes(str(ids[-1]), "top"):
		return {}
	for kind in ["shelves", "table"]:
		var fid := add_fixture(kind)
		if fid == "":
			continue
		var p := find(ids)
		if not p.is_empty():
			return p
		d.fix.erase(fid)
	return {}

## Keeps a slot's record straight after its stack changed (a piece added, or one sold off the top).
static func on_changed(slot: int) -> void:
	if not exists():
		return
	var p := pos_of(slot)
	if p.is_empty():
		return
	var uid := str(GameState.booth[slot]) if slot < GameState.booth.size() else ""
	if uid == "":
		vacate(slot)
		return
	var ids := ids_at(slot)
	var hold := holder_id(ids)
	# (on a wider table that joins, what stands here has room as it is)
	if str(p.get("hold", "")) != "" and hold != str(p.hold) and (hold == "" or float(size_of(hold).w) < float(size_of(str(p.hold)).w)):
		_leave_filler(slot, p)
	var sz := dims(ids)
	var q := widened(slot, ids)
	if not q.is_empty():
		p["x"] = q.x
		p["d"] = q.get("d", 0)
	p["for"] = uid
	p["w"] = sz.x
	p["h"] = sz.y
	p["hold"] = hold

## Where a display stands once it holds all of `ids`: where it is, or the nearest place on the same row or surface
## that's wide enough. {} if there's none near. `skip`: slots about to be empty.
static func widened(slot: int, ids: Array, skip: Array = []) -> Dictionary:
	var p := pos_of(slot)
	if dims(ids).x <= float(p.w) + 0.5:
		return p
	var x := float(p.x)
	var q := snap(scene([slot] + skip), ids, str(p.on), rect_of(p).get_center().x, 0.0, false)
	return {} if q.is_empty() or absf(float(q.x) - x) > SHIFT else q

## A display has left its place. If things were standing on it, one of the mall's own pieces takes over: same
## height, same width, so nothing on it moves.
static func vacate(slot: int) -> void:
	if not exists():
		return
	var p := pos_of(slot)
	if p.is_empty():
		return
	if str(p.get("hold", "")) != "" and not bool(p.get("new", false)):
		_leave_filler(slot, p)
	data().pos.erase(str(slot))

static func _leave_filler(slot: int, p: Dictionary) -> void:
	var d := data()
	var who := "s%d" % slot
	var loaded := false
	for k in d.pos:
		if str(d.pos[k].on).begins_with(who + ":") and int(k) < GameState.booth.size() and str(GameState.booth[int(k)]) != "":
			loaded = true
			break
	if not loaded:
		# (a sold ticket on it has nothing to hang from any more)
		d["sold"] = (d.sold as Array).filter(func(t): return not str(t.on).begins_with(who + ":"))
		return
	var id := str(p.hold)
	var sf := surfaces_of(id)
	var on := str(p.on)
	var x := float(p.x)
	var y := float(p.get("y", 0.0))
	if on.contains(":"):
		return   # (a stool on a table: what stood on it finds a new place at the next settle)
	d["seq"] = int(d.get("seq", 0)) + 1
	var fid := "f%d" % int(d.seq)
	var levels := sf.filter(func(f): return str(f[5]) in ["shelf", "glass"]).size()
	var kind := "shelves" if levels > 0 else ("stand" if sf.all(func(f): return str(f[5]) == "seat") or float(p.w) < 20.0 else "table")
	d.fix[fid] = {"kind": kind, "on": on, "x": x, "y": y, "w": float(p.w), "h": float(size_of(id).h), "surf": sf, "cloth": str(d.style.get("cloth", "")), "fill": true, "day": GameState.day, "id": id}
	for k in d.pos:
		if str(d.pos[k].on).begins_with(who + ":"):
			d.pos[k]["on"] = fid + str(d.pos[k].on).substr(who.length())
	for t in d.sold:
		if str(t.on).begins_with(who + ":"):
			t["on"] = fid + str(t.on).substr(who.length())
	(d.news as Array).append({"day": GameState.day, "id": id})
	while (d.news as Array).size() > 12:
		(d.news as Array).pop_front()

## The mall takes back stand-ins with nothing left on them (`now`: at closing; otherwise only yesterday's).
static func collect_fillers(now := false) -> int:
	if not exists():
		return 0
	var d := data()
	var n := 0
	for id in d.fix.keys():
		var f: Dictionary = d.fix[id]
		if bool(f.get("fill", false)) and (now or int(f.get("day", 0)) < GameState.day) and on_body(id).is_empty():
			d.fix.erase(id)
			d["sold"] = (d.sold as Array).filter(func(t): return not str(t.on).begins_with(str(id) + ":"))
			n += 1
	return n

## Puts the record straight with what's on show: gives a place to anything without one (an old save, or a uid
## written straight into GameState.booth), dearest first, and sends what doesn't fit to the stockroom.
## Returns the uids that had to go back.
static func settle() -> Array:
	var d := data()
	var lost: Array = []
	for k in d.pos.keys():
		var s := int(k)
		var p: Dictionary = d.pos[k]
		var u := str(GameState.booth[s]) if s < GameState.booth.size() and GameState.booth[s] != null else ""
		if u == "":
			if not bool(p.get("new", false)):
				vacate(s)
			continue
		p.erase("new")
		if u != str(p.get("for", "")):
			var up: Array = ST().uids_at(s)
			if up.has(str(p.get("for", ""))):
				on_changed(s)
			else:
				vacate(s)
	# a place on something that's gone is no place
	var turned: Array = []
	for k in d.pos.keys():
		var on := str(d.pos[k].on)
		if on.contains(":") and holder(on).is_empty():
			if bool(d.pos[k].get("flip", false)):
				turned.append(int(k))
			d.pos.erase(k)
	var homeless: Array = []
	for i in GameState.booth.size():
		var u2 := str(GameState.booth[i]) if GameState.booth[i] != null else ""
		if u2 != "" and not d.pos.has(str(i)):
			var it: Dictionary = GameState.get_item(u2)
			if not it.is_empty():
				homeless.append([i, it])
	if homeless.is_empty():
		return lost
	collect_fillers()
	homeless.sort_custom(func(a, b): return _rank(a[1]) > _rank(b[1]))
	var fresh := _used_surfaces()
	for h in homeless:
		var ids := ids_at(int(h[0]))
		var p2 := find(ids)
		if p2.is_empty():
			lost.append_array(ST().uids_at(int(h[0])))
			ST().clear(int(h[0]))
			continue
		p2["flip"] = turned.has(int(h[0]))
		write(int(h[0]), p2, str(h[1].uid), ids)
	spread(fresh)
	if not lost.is_empty():
		var l: Array = d.get("spill", [])
		l.append_array(lost)
		d["spill"] = l
	return lost

## Furniture finds its floor first (small things can stand on it), then by worth.
static func _rank(it: Dictionary) -> float:
	return float(ItemDB.market_value(it)) + (100000.0 if goes(str(it.id), "floor") and size_of(str(it.id)).has("surf") else 0.0)

static func _used_surfaces() -> Array:
	var used := {}
	for p in data().pos.values():
		used[str(p.on)] = true
	return used.keys()

## Evens out the gaps along every surface except those named in `keep` (they already had things on them).
static func spread(keep: Array = []) -> void:
	var d := data()
	var by := {}
	for k in d.pos:
		var on := str(d.pos[k].on)
		if on.contains(":") and not keep.has(on) and _live(int(k), d.pos[k]):
			if not by.has(on):
				by[on] = []
			by[on].append(d.pos[k])
	for on in by:
		var l: Array = by[on]
		var h := holder(on)
		if h.is_empty() or l.any(func(p): return int(p.get("d", 0)) == 1):
			continue
		l.sort_custom(func(a, b): return float(a.x) < float(b.x))
		var tot := 0.0
		for p in l:
			tot += maxf(float(p.w), TINY + 0.4)
		var gap := (float(h.sf[3]) - float(h.sf[2]) - tot) / float(l.size() + 1)
		if gap < 0.0:
			continue
		var x := float(h.sf[2]) + gap
		for p in l:
			var w := maxf(float(p.w), TINY + 0.4)
			p["x"] = x + w * 0.5
			x += w + gap

## Takes a copy of the whole display, and puts one back (Undo).
static func snapshot() -> Dictionary:
	return {"booth": GameState.booth.duplicate(), "stacks": ST().all().duplicate(true), "layout": data().duplicate(true)}

static func restore(s: Dictionary) -> void:
	GameState.booth = (s.booth as Array).duplicate()
	ST().restore((s.stacks as Array).duplicate(true))
	GameState.flags[KEY] = (s.layout as Dictionary).duplicate(true)

## "Rearrange everything": every display finds a new place from scratch. Returns what no longer fits.
static func rearrange() -> Array:
	var d := data()
	d.pos.clear()
	for id in d.fix.keys():
		if bool(d.fix[id].get("fill", false)):
			d.fix.erase(id)
	d["sold"] = []
	return settle()

## Puts a piece (or everything on `slot`, if it's already out) at a place from snap(). Whatever stands on it comes too.
static func move(slot: int, p: Dictionary) -> void:
	var old := pos_of(slot)
	var q := p.duplicate()
	q["flip"] = bool(old.get("flip", false))
	write(slot, q, str(GameState.booth[slot]), ids_at(slot))

# ============================================================================================ the mall's pieces
static func count_kind(kind: String) -> int:
	return data().fix.values().filter(func(f): return str(f.kind) == kind and not bool(f.get("fill", false))).size()

## Brings in one of the mall's pieces where there's room: its id, or "" (none left to lend, or no room).
static func add_fixture(kind: String) -> String:
	if not KINDS.has(kind) or count_kind(kind) >= int(KINDS[kind].max):
		return ""
	var k: Dictionary = KINDS[kind]
	var sc := scene()
	var x := NAN
	var y := 0.0
	if str(k.on) == "wall":
		var p := _snap_wall(sc, Vector2(float(k.w), 14.0), width() * 0.5, 62.0, true)
		if not p.is_empty():
			x = float(p.x)
			y = float(p.y)
	else:
		x = _gap(sc.occ.get("floor", []) + _blocks(sc, "floor", Vector2(float(k.w), float(k.h))), EDGE, width() - EDGE, float(k.w), width() * 0.5, 0.3)
	if is_nan(x) and kind.begins_with("prop_") and float(k.h) <= FRONT_H:
		# a fern or a can of flowers can stand in front instead
		x = _gap(sc.occ.get("front", []) + _blocks(sc, "front", Vector2(float(k.w), float(k.h))), EDGE, width() - EDGE, float(k.w), width() * 0.95, 0.3)
		if not is_nan(x):
			var id := _add_fix(data(), kind, x, y)
			data().fix[id]["on"] = "front"
			return id
	if is_nan(x):
		return ""
	return _add_fix(data(), kind, x, y)

## Where one of the mall's pieces can stand near x (and y, for a wall shelf): {x, y} or {}.
static func snap_fixture(id: String, x: float, y := 60.0) -> Dictionary:
	var f: Dictionary = data().fix.get(id, {})
	if f.is_empty():
		return {}
	var on_it := on_body(id)
	var sc := scene(on_it, [id])
	if str(f.on) == "wall":
		var p := _snap_wall(sc, Vector2(float(f.w), 14.0), x, y + 7.0, true)
		return {} if p.is_empty() else {"x": p.x, "y": p.y}
	var c := _gap(sc.occ.get(str(f.on), []) + _blocks(sc, str(f.on), Vector2(float(f.w), float(f.h))), EDGE, width() - EDGE, float(f.w), x, 0.3)
	return {} if is_nan(c) else {"x": c, "y": 0.0}

## Sends one of the mall's pieces back. What stood on it finds another place, or goes to the stockroom (returned).
static func remove_fixture(id: String) -> Array:
	var d := data()
	var on_it := on_body(id)
	d.fix.erase(id)
	d["sold"] = (d.sold as Array).filter(func(t): return not str(t.on).begins_with(id + ":"))
	return rehome(on_it, "")

## Finds places for displays that lost theirs, on `first` if it takes them (keeping their order along it), else
## anywhere. Returns the uids sent to the stockroom.
static func rehome(slots: Array, first: String, old_x: Dictionary = {}) -> Array:
	var back: Array = []
	var turned := slots.filter(func(s): return bool(pos_of(int(s)).get("flip", false)))
	for s in slots:
		data().pos.erase(str(s))
	slots = slots.duplicate()
	slots.sort_custom(func(a, b): return float(old_x.get(a, 0.0)) < float(old_x.get(b, 0.0)))
	for s in slots:
		var ids := ids_at(int(s))
		if ids.is_empty():
			continue
		var p := {}
		if first != "":
			var sc := scene()
			var b := body(first)
			for lv in (b.get("surf", []) as Array).size():
				p = snap(sc, ids, "%s:%d" % [first, lv], float(old_x.get(s, b.x)), 0.0, false)
				if not p.is_empty():
					break
		if p.is_empty():
			p = find(ids)
		if p.is_empty():
			back.append_array(ST().uids_at(int(s)))
			ST().clear(int(s))
		else:
			p["flip"] = turned.has(s)
			write(int(s), p, str(GameState.booth[int(s)]), ids)
	return back

## What to call one of the mall's pieces: "table", "wall shelf", "potted fern".
static func mall_noun(id: String) -> String:
	var k := str(data().fix.get(id, {}).get("kind", ""))
	return {"shelves": "shelves", "table": "table", "stand": "stand"}.get(k, str(KINDS.get(k, {}).get("name", "table")).to_lower())

## Where a piece of yours would stand if it took the place of one of the mall's: a place, or {} (it hangs on the wall,
## or yours is too wide). `skip`: the slot yours is in now, if it's out.
static func swap_place(fid: String, ids: Array, skip: Array = []) -> Dictionary:
	var f: Dictionary = data().fix.get(fid, {})
	if f.is_empty() or str(f.on) == "wall" or (f.surf as Array).is_empty():
		return {}
	var p := snap(scene(on_body(fid) + skip, [fid]), ids, str(f.on), float(f.x))
	return {} if p.is_empty() or absf(float(p.x) - float(f.x)) > SHIFT else p

## Your own piece takes the place of one of the mall's: that goes back and what stood on it moves across. `slot`'s piece
## must be in GameState.booth already. Returns {ok, back: [uids sent to the stockroom]}.
static func replace_filler(fid: String, slot: int) -> Dictionary:
	var d := data()
	var f: Dictionary = d.fix.get(fid, {})
	if f.is_empty():
		return {"ok": false, "back": []}
	var on_it := on_body(fid)
	var ids := ids_at(slot)
	var p := swap_place(fid, ids, [slot])
	if p.is_empty():
		return {"ok": false, "back": []}
	var xs := {}
	for s in on_it:
		xs[s] = rect_of_slot(int(s)).get_center().x
	d.fix.erase(fid)
	d["sold"] = (d.sold as Array).filter(func(t): return not str(t.on).begins_with(fid + ":"))
	p["flip"] = bool(pos_of(slot).get("flip", false))
	write(slot, p, str(GameState.booth[slot]), ids)
	return {"ok": true, "back": rehome(on_it, "s%d" % slot, xs)}

# ============================================================================================ sold tickets
## Leaves a "Sold" ticket where a piece on show stands: call just before it goes. Nothing if it isn't out.
static func ticket(uid: String, price: int) -> void:
	if not exists():
		return
	for i in GameState.booth.size():
		if str(GameState.booth[i]) != uid and not ST().uids_at(i).has(uid):
			continue
		var p := pos_of(i)
		if p.is_empty():
			return
		var l: Array = data().sold
		for t in l:
			if str(t.on) == str(p.on) and absf(float(t.x) - float(p.x)) < 1.0 and absf(float(t.get("y", 0.0)) - float(p.get("y", 0.0))) < 1.0 and int(t.day) == GameState.day:
				t["price"] = int(t.price) + price   # (a stack sold piece by piece shares one ticket)
				t["n"] = int(t.get("n", 1)) + 1
				return
		l.append({"on": str(p.on), "x": float(p.x), "y": float(p.get("y", 0.0)), "d": int(p.get("d", 0)), "w": float(p.w), "h": float(p.h), "price": price, "id": str(GameState.get_item(uid).get("id", "")), "day": GameState.day, "n": 1})
		while l.size() > 40:
			l.pop_front()
		return

static func _clear_tickets(p: Dictionary) -> void:
	var d := data()
	if (d.sold as Array).is_empty():
		return
	d["sold"] = (d.sold as Array).filter(func(t):
		return str(t.on) != str(p.on) or (str(p.on) == "wall" and absf(float(t.y) - float(p.y)) > 12.0) or _overlap(float(t.x) - float(t.w) * 0.5, float(t.x) + float(t.w) * 0.5, float(p.x) - float(p.w) * 0.5, float(p.x) + float(p.w) * 0.5) < 1.0)

# ============================================================================================ words
## "on the Pemberton sideboard", "on the tall shelves", "hanging on the wall": where a piece is, for Find a piece.
static func where_words(slot: int) -> String:
	var p := pos_of(slot)
	if p.is_empty():
		return ""
	var on := str(p.on)
	match on:
		"wall":
			return "on the wall"
		"floor", "front":
			return "on the floor"
	var h := holder(on)
	var what := "table"
	if on.begins_with("f"):
		var f: Dictionary = data().fix.get(on.substr(0, on.find(":")), {})
		what = {"table": "mall's table", "shelves": "mall's shelves", "wallshelf": "wall shelf", "case": "glass case", "crate": "crate", "plinth": "plinth", "stand": "mall's stand"}.get(str(f.get("kind", "")), "table")
	else:
		what = str(ItemDB.get_def(str(pos_of(int(on.substr(1, on.find(":") - 1))).get("hold", ""))).get("name", "table"))
	if not h.is_empty() and str(h.sf[5]) == "under":
		return "under the " + what
	return ("in the " if not h.is_empty() and str(h.sf[5]) == "glass" else "on the ") + what
