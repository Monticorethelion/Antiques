extends RefCounted
## How the booth looks (2026-12-22, DESIGN.md §5.4): one to five hearts for how well things go together. Separate from
## booth appeal, which is about being stocked, clean and fairly priced. Four equal parts:
##   color        neighbours sharing a color, on a wall and cloth that suit them (data/colors.json)
##   theme        one kind of thing, or one style, running through the booth
##   arrangement  high and low, sets side by side, something big to catch the eye, room to breathe
##   dressing     the wall, floor, rug, lights, cloths, sign, price tags and props
## Display-only pieces count. There is no wrong taste: nothing here ever costs a plain booth a visitor.

const LY := preload("res://scenes/booth/layout.gd")
const ST := preload("res://scenes/booth/stacks.gd")
const STY := preload("res://scenes/booth/booth_style.gd")
const PATH := "res://data/colors.json"

const PARTS := ["color", "theme", "arrangement", "dressing"]
const NAMES := {"color": "Color", "theme": "Theme", "arrangement": "Arrangement", "dressing": "Dressing"}
const WORDS := ["Plain", "Plain", "Tidy", "Pretty", "Lovely", "A picture"]
## Score needed for two, three, four and five hearts.
const HEARTS := [32, 50, 68, 87]
## More browsers for a beautiful booth, by hearts. A plain booth has just what it always had.
const DRAW := [0.0, 0.0, 0.0, 0.04, 0.07, 0.10]
## Below this many displays a booth is too bare to have a look.
const ENOUGH := 8.0

## The kinds of things, said the way people say them.
const THINGS := {"furniture": "furniture", "art": "pictures", "glass_ceramics": "glass and china", "trinkets": "little curios", "jewelry": "jewelry",
	"clothing": "clothes", "toys": "toys", "books_paper": "books and paper", "clocks_tech": "clocks and gadgets", "kitchenware": "kitchen things", "tools_signs": "tools and signs",
	"cat": "cats", "dog": "dogs", "fish": "fish", "dragon": "dragons", "bug": "bugs", "bird": "birds", "winter": "wintry things", "folk_art": "folk art", "pop_art": "pop art",
	"spring": "springtime things", "summer": "summery things", "fall": "fall things", "childlike": "childhood things", "floral": "flowers", "beachy": "seaside things"}

static var _c: Dictionary = {}

# ============================================================================================ color tags
static func _colors() -> Dictionary:
	if _c.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_c = d if typeof(d) == TYPE_DICTIONARY else {"items": {}, "labels": {}, "neutral": []}
	return _c

## One or two color names, the one you notice first first.
static func colors_of(id: String) -> Array:
	return _colors().items.get(id, [])

static func is_neutral(c: String) -> bool:
	return (_colors().neutral as Array).has(c)

## The colors that have to be matched: wood, white, metal and black go with anything.
static func brights_of(id: String) -> Array:
	return colors_of(id).filter(func(c): return not is_neutral(str(c)))

static func color_name(c: String) -> String:
	return str((_colors().labels.get(c, [c.capitalize()]) as Array)[0])

static func color_hex(c: String) -> Color:
	return Color(str((_colors().labels.get(c, ["", "#999999"]) as Array)[1]))

## "Blue and white"
static func colors_text(id: String) -> String:
	return _cap(" and ".join(colors_of(id).map(func(c): return color_name(str(c)).to_lower())))

# ============================================================================================ what's on show
## One entry per display: {slot, ids, w (displays it counts as), group, brights, cat, styles, r (Rect2)}.
static func displays() -> Array:
	var out: Array = []
	for s in LY.live_slots():
		var ids: Array = ST.ids_of(ST.uids_at(s)).filter(func(i): return str(i) != "")
		if ids.is_empty():
			continue
		var br: Array = []
		for id in ids:
			for c in brights_of(str(id)):
				if not br.has(c):
					br.append(c)
		var r := LY.rect_of_slot(s)
		out.append({"slot": s, "ids": ids, "w": 1.0, "big": LY.is_big(r.size.x, r.size.y), "group": LY.group_of(s), "brights": br,
			"cat": str(ItemDB.get_def(str(ids[0])).get("category", "")), "styles": ItemDB.styles_of(str(ids[0])), "r": r, "on": str(LY.pos_of(s).on)})
	return out

static func _count(ds: Array, what: Callable) -> Dictionary:
	var n := {}
	for d in ds:
		for k in what.call(d):
			n[k] = int(n.get(k, 0)) + 1
	return n

static func _top(n: Dictionary) -> Array:
	var ks := n.keys()
	ks.sort_custom(func(a, b): return int(n[a]) > int(n[b]) or (int(n[a]) == int(n[b]) and str(a) < str(b)))
	return ks

static func _ramp(x: float, a: float, b: float) -> float:
	return clampf((x - a) / (b - a), 0.0, 1.0)

## {cat, cat_n, style, style_n, n, score, name}: what the booth is mostly about. name: "toys", "Mid-Century"; "" if no one thing.
static func theme(ds: Array = displays()) -> Dictionary:
	var n := ds.size()
	var cats := _count(ds, func(d): return [d.cat])
	var sty := _count(ds, func(d): return d.styles)
	var ct := _top(cats)
	var stl := _top(sty)
	var out := {"cat": "", "cat_n": 0, "style": "", "style_n": 0, "n": n, "score": 0.0, "name": ""}
	if n == 0:
		return out
	out.cat = str(ct[0])
	out.cat_n = int(cats[ct[0]])
	var two: int = int(out.cat_n) + (int(cats[ct[1]]) if ct.size() > 1 else 0)
	if not stl.is_empty():
		out.style = str(stl[0])
		out.style_n = int(sty[stl[0]])
	var a := _ramp(float(out.cat_n) / n, 0.25, 0.7)
	var b := _ramp(float(out.style_n) / n, 0.3, 0.75)
	out.score = maxf(maxf(a, b), 0.8 * _ramp(float(two) / n, 0.45, 0.95))
	if maxf(a, b) >= 0.45:
		out.name = things(str(out.cat)) if a >= b else things(str(out.style))
	return out

# ============================================================================================ the score
## {score 0..100, hearts 1..5, parts {color, theme, arrangement, dressing} 0..1, notes {part: String}, idea, idea_uid, theme}
static func look() -> Dictionary:
	var ds := displays()
	var full := minf(1.0, (ds.size() + 2.0 * ds.filter(func(d): return d.big).size()) / ENOUGH)
	var th := theme(ds)
	var c := _color(ds)
	var a := _arrange(ds)
	var d := _dress(ds, th)
	var parts := {"color": float(c.v) * full, "theme": float(th.score) * full, "arrangement": float(a.v) * full, "dressing": float(d.v)}
	var score := 0.0
	for k in PARTS:
		score += 25.0 * float(parts[k])
	var h := 1
	for t in HEARTS:
		if score >= float(t):
			h += 1
	var out := {"score": int(round(score)), "hearts": h, "parts": parts, "theme": th, "idea": "", "idea_uid": "",
		"notes": {"color": c.note, "theme": _theme_note(th), "arrangement": a.note, "dressing": d.note}}
	if ds.is_empty():
		out.idea = "Put a few pieces out and see how they look together."
		return out
	# one idea, for whatever would lift the look the most
	var order := PARTS.duplicate()
	# (a jumble is a fair choice: going all in on one thing is suggested last)
	order.sort_custom(func(x, y): return float(parts[x]) + 0.4 * float(x == "theme") < float(parts[y]) + 0.4 * float(y == "theme"))
	for k in order:
		var i: Array = {"color": c.idea, "theme": _theme_idea(th), "arrangement": a.idea, "dressing": d.idea}[k]
		if str(i[0]) != "":
			out.idea = str(i[0])
			out.idea_uid = str(i[1])
			break
	return out

## A category or a style, said the way people say it: "toys", "elegant things".
static func things(cat: String) -> String:
	return str(THINGS.get(cat, cat.replace("_", " ") + " things"))

static func hearts() -> int:
	return int(look().hearts)

## What the look does to the number of people who stop: 1.0 to 1.1.
static func crowd() -> float:
	return 1.0 + float(DRAW[hearts()])

## What a lovely booth adds to what people are happy to pay in it: 1.0 to 1.06. Asked for every piece and every browser,
## so it's worked out once for each arrangement of the booth.
const FOND := [0.0, 0.0, 0.0, 0.02, 0.04, 0.06]
static var _fond_key := 0
static var _fond := 1.0
static func fondness() -> float:
	var key := hash([GameState.booth, LY.data(), GameState.flags.get("stacks"), GameState.day])
	if key != _fond_key:
		_fond_key = key
		_fond = 1.0 + float(FOND[hearts()])
	return _fond

static func word(h: int) -> String:
	return WORDS[clampi(h, 0, 5)]

static func _the(d: Dictionary) -> String:
	return "the " + str(ItemDB.get_def(str(d.ids[0])).get("name", "piece"))

static func _uid(d: Dictionary) -> String:
	return str(GameState.booth[int(d.slot)])

## "on the tall shelves": where a display is.
static func _where(d: Dictionary) -> String:
	return LY.where_words(int(d.slot))

# ---- color
static func _room_colors() -> Array:
	var out: Array = []
	for k in ["wall", "rug"]:
		out += STY.colors_of(k, STY.get_style(k))
	for f in LY.data().fix:
		out += STY.colors_of("cloth", str(LY.data().fix[f].get("cloth", "")))
	return out.filter(func(c): return not is_neutral(str(c)))

static func _color(ds: Array) -> Dictionary:
	if ds.is_empty():
		return {"v": 0.0, "note": "Nothing out yet.", "idea": ["", ""]}
	var all := _count(ds, func(d): return d.brights)
	var lead := _top(all).slice(0, 2)
	var by := {}
	for d in ds:
		if not by.has(d.group):
			by[d.group] = _count(ds.filter(func(e): return e.group == d.group), func(e): return e.brights)
	var sum := 0.0
	var odd := {}
	for d in ds:
		var v := 0.7   # wood, white, metal: goes with anything
		if not (d.brights as Array).is_empty():
			v = 0.15
			for c in d.brights:
				if int(by[d.group][c]) > 1:
					v = 1.0
				elif lead.has(c) and int(all[c]) > 2:
					v = maxf(v, 0.6)
			if v < 0.5:
				# someone across the booth it would go with?
				for e in ds:
					if e.slot != d.slot and e.group != d.group and (e.brights as Array).has(d.brights[0]) and (odd.is_empty() or not odd.has("to")):
						odd = {"d": d, "to": e, "c": str(d.brights[0])}
				if odd.is_empty():
					odd = {"d": d}
		sum += v
	var near := sum / ds.size()
	var room := _room_colors()
	var suits := 0.4
	var hit := ""
	for c in room:
		if lead.has(c):
			hit = str(c)
	if hit != "":
		suits = 1.0
	elif room.is_empty():
		suits = 0.55   # a plain wall never clashes
	var v := clampf((0.75 * near + 0.25 * suits - 0.3) / 0.6, 0.0, 1.0)
	var note := "Lots of colors, each on its own."
	if hit != "":
		note = "The room's %s picks up the %s things on show." % [color_name(hit).to_lower(), color_name(hit).to_lower()]
	elif near >= 0.8 and not lead.is_empty():
		note = "%s things sit together nicely." % color_name(str(lead[0]))
	elif lead.is_empty() or int(all[lead[0]]) * 5 < ds.size():
		note = "Quiet woods, whites and metals. Easy on the eye."
	elif near >= 0.55:
		note = "Some colors have found each other."
	var idea := ["", ""]
	if odd.has("to"):
		idea = ["%s might like it better %s, by the other %s things." % [_cap(_the(odd.d)), _where(odd.to), color_name(str(odd.c)).to_lower()], _uid(odd.d)]
	elif hit == "" and not lead.is_empty() and int(all[lead[0]]) >= 3:
		idea = ["A %s cloth or wall would pick up the %s things on show." % [color_name(str(lead[0])).to_lower(), color_name(str(lead[0])).to_lower()], ""]
	return {"v": v, "note": note, "idea": idea}

static func _cap(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)

# ---- theme
static func _theme_note(th: Dictionary) -> String:
	if int(th.n) == 0:
		return "Nothing out yet."
	if float(th.score) >= 0.85:
		return "You can tell at a glance: %s." % (str(th.name) if str(th.name) != "" else "two kinds of things, side by side")
	if str(th.name) != "":
		return "There's a leaning toward %s." % str(th.name)
	return "A happy jumble, a bit of everything."

static func _theme_idea(th: Dictionary) -> Array:
	if int(th.n) < 4 or float(th.score) >= 0.85:
		return ["", ""]
	return ["Mostly %s would give the booth a story. You're partway there." % things(str(th.cat)), ""]

# ---- arrangement
static func _arrange(ds: Array) -> Dictionary:
	if ds.is_empty():
		return {"v": 0.0, "note": "Nothing out yet.", "idea": ["", ""]}
	var big := false
	var high := false
	var low := false
	var wall := false
	for d in ds:
		var r: Rect2 = d.r
		big = big or bool(d.big)
		high = high or r.position.y + r.size.y >= 58.0
		low = low or r.position.y < 14.0
		wall = wall or str(d.on) == "wall"
	# matching pieces side by side
	var by := {}
	for d in ds:
		var sid := str(ItemDB.get_def(str(d.ids[0])).get("set_id", ""))
		if sid != "" and sid != "<null>" and sid != "null":
			if not by.has(sid):
				by[sid] = []
			by[sid].append(d)
	var pieces := 0
	var near := 0
	var stray := {}
	for sid in by:
		if (by[sid] as Array).size() < 2:
			continue
		var g := _count(by[sid], func(d): return [d.group])
		var home: String = _top(g)[0]
		pieces += (by[sid] as Array).size()
		near += int(g[home])
		for d in by[sid]:
			if str(d.group) != home and stray.is_empty():
				stray = {"d": d, "to": (by[sid] as Array).filter(func(e): return str(e.group) == home)[0]}
	var sets := 0.5 if pieces == 0 else (float(near) / pieces if near > by.size() else 0.0)
	# a surface packed edge to edge reads as a storeroom
	var used := {}
	for d in ds:
		if str(d.on).contains(":"):
			used[d.on] = float(used.get(d.on, 0.0)) + (d.r as Rect2).size.x
	var tight := ""
	var crowded := 0
	for on in used:
		var h := LY.holder(str(on))
		if not h.is_empty() and float(used[on]) > (float(h.sf[3]) - float(h.sf[2])) * 1.02:
			crowded += 1
			tight = str(on)
	var air := 1.0 if used.is_empty() else 1.0 - float(crowded) / used.size()
	var v := 0.2 * float(big) + 0.2 * float(high and low) + 0.15 * float(wall) + 0.2 * sets + 0.25 * air
	var note := "Everything's at one height."
	if v >= 0.85:
		note = "High and low, with room to breathe."
	elif pieces > 0 and sets >= 0.99:
		note = "Sets are together, where they belong."
	elif air < 0.5:
		note = "Packed in tight. Good things get lost."
	elif high and low:
		note = "Something to see high and low."
	var idea := ["", ""]
	if not stray.is_empty():
		idea = ["Put %s %s, with the rest of its set." % [_the(stray.d), _where(stray.to)], _uid(stray.d)]
	elif crowded * 2 >= maxi(1, used.size()):
		var on_it: Array = ds.filter(func(d): return str(d.on) == tight)
		idea = ["It's a squeeze %s. Take one piece away and the rest will show better." % _where(on_it[0]), _uid(on_it[0])]
	elif not wall:
		idea = ["Hang something on the wall. It draws the eye up.", ""]
	elif not big:
		idea = ["One big piece, a dresser or a tall clock, would give the eye a place to land.", ""]
	elif not (high and low):
		idea = ["Put something down low, and something up high.", ""]
	return {"v": v, "note": note, "idea": idea}

# ---- dressing
const DRESS := {"wall": 0.2, "floor": 0.08, "rug": 0.14, "lamps": 0.17, "garland": 0.08, "sign": 0.07, "cloth": 0.1, "edge": 0.03, "tags": 0.07, "prop": 0.06}

static func _dress(_ds: Array, th: Dictionary) -> Dictionary:
	var v := 0.0
	var plain: Array = []
	var bits: Array = []
	var suits := 0
	for k in DRESS:
		var x := 0.0
		var ids: Array = []
		if k == "cloth" or k == "prop":
			var n := 0
			for f in LY.data().fix:
				var fx: Dictionary = LY.data().fix[f]
				if k == "prop" and str(fx.kind).begins_with("prop_"):
					x += 0.6
					ids.append(str(fx.kind).substr(5))
				elif k == "cloth" and ["table", "stand", "plinth", "crate"].has(str(fx.kind)):
					n += 1
					x += 0.0 if str(fx.get("cloth", "")) == "" else (0.8 if STY.DC.entry("cloth", str(fx.cloth)).is_empty() else 1.0)
					ids.append(str(fx.get("cloth", "")))
			x = minf(1.0, x / maxi(1, n))
		else:
			ids = [STY.get_style(k)]
			x = STY.worth(k, STY.get_style(k))
		for i in ids:
			for f in STY.DC.entry(k, str(i)).get("fits", []):
				if str(f) == str(th.cat) and float(th.cat_n) >= 0.3 * int(th.n) or str(f) == str(th.style) and float(th.style_n) >= 0.35 * int(th.n):
					suits += 1
					break
		v += float(DRESS[k]) * x
		if x < 0.5:
			plain.append(k)
		elif k in ["wall", "rug", "lamps", "garland"]:
			bits.append(k)
	# things that suit what you sell
	v += 0.05 * mini(3, suits)
	var note := "Just as the mall left it."
	if v >= 0.8:
		note = "You could spend an hour in here."
	elif suits >= 2:
		note = "The room suits what you sell."
	elif bits.size() >= 2:
		note = "%s set the mood." % _cap(" and ".join(bits.slice(0, 2).map(func(k): return {"wall": "the walls", "rug": "the rug", "lamps": "the lights", "garland": "the garland"}[k])))
	elif bits.size() == 1:
		note = "%s helps." % _cap(str({"wall": "the wall", "rug": "the rug", "lamps": "the glow of the lights", "garland": "the garland"}[bits[0]]))
	var idea := ["", ""]
	for k in ["lamps", "rug", "wall", "cloth", "sign", "garland", "tags", "prop", "floor"]:
		if plain.has(k):
			idea = [{"lamps": "Some lights would warm it up in here.", "rug": "A rug would make it feel like a room.", "wall": "The wall could use some color.",
				"cloth": "A cloth on the mall's table would hide the scratches.", "sign": "Hang your sign, so they know whose booth it is.",
				"garland": "Something strung across the top would be cheerful.", "tags": "Nicer price tags would be a small, good touch.", "prop": "A fern or a mirror would fill a bare corner.",
				"floor": "A different floor would set it off."}[k], ""]
			break
	return {"v": clampf(v, 0.0, 1.0), "note": note, "idea": idea}

# ============================================================================================ drawing
## A heart `s` across, filled `f` (0..1) from the left.
static func draw_heart(ci: CanvasItem, c: Vector2, s: float, f := 1.0) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var t := TAU * i / 28.0
		pts.append(c + Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * s / 34.0)
	ci.draw_colored_polygon(pts, Color(Palette.INK, 0.12) if f <= 0.0 else Palette.ROSE)
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(Palette.INK, 0.85 if f > 0.0 else 0.4), maxf(1.2, s * 0.07), true)
	if f > 0.0:
		ci.draw_circle(c + Vector2(-0.22, -0.16) * s, s * 0.09, Color(1, 1, 1, 0.55))

static func draw_hearts(ci: CanvasItem, x: float, y: float, s: float, h: int, gap := 1.12) -> void:
	for i in 5:
		draw_heart(ci, Vector2(x + s * 0.5 + i * s * gap, y), s, 1.0 if i < h else 0.0)

## A little dot (or two) for a piece's color tags, right-aligned to x.
static func draw_dots(ci: CanvasItem, id: String, x: float, y: float, r := 6.0) -> void:
	var cs := colors_of(id)
	for i in cs.size():
		var c := Vector2(x - r - (cs.size() - 1 - i) * r * 2.3, y)
		ci.draw_circle(c, r, color_hex(str(cs[i])))
		ci.draw_arc(c, r, 0, TAU, 16, Palette.INK, 1.3, true)
