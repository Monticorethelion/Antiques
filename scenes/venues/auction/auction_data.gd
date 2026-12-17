extends RefCounted
## Storage auction data & generation (P5). Pure logic, no nodes: the day's units, their contents,
## the rival bidders (personality, budget, tells), Gus's patter and the rivals' banter.
## Everything is seeded from the game day so a day's auction is stable if you leave and come back.

const RIVAL_DIR := "res://scenes/venues/auction/rivals/%s_%s.svg"

## Rival bidders. style: "steady" (small, regular raises), "aggressive" (fast, jumps), "sniper" (waits for
## "going twice"), "poised" (measured, deep pockets). likes: unit themes they pay extra for.
## tell_near: the physical tic when they are close to their limit. tell_bluff: what a bluff looks like.
const RIVALS := {
	"vivian": {"name": "Vivian Thorne", "short": "Vivian", "cast": true, "budget": 1500, "style": "poised",
		"likes": ["parlour", "grandma", "collector"], "bluff": 0.35, "jump": 0.3, "acc": 0.12,
		"tell_near": "twists a pearl earring", "tell_bluff": "smiles, slow and sure",
		"icon": "pearl", "color": Color("#a3383a")},
	"hank": {"name": "Hank Dobrowski", "short": "Hank", "budget": 300, "style": "steady",
		"likes": ["kitchen", "workshop", "grandma"], "bluff": 0.0, "jump": 0.04, "acc": 0.22,
		"tell_near": "taps his cane twice on the asphalt", "tell_bluff": "",
		"icon": "cane", "color": Color("#5f7f9e")},
	"rico": {"name": "Rico Salas", "short": "Rico", "budget": 720, "style": "aggressive",
		"likes": ["collector", "college", "mystery"], "bluff": 0.5, "jump": 0.55, "acc": 0.3,
		"tell_near": "thumbs his phone, doing sums", "tell_bluff": "grins and pockets the phone",
		"icon": "phone", "color": Color("#c99a2e")},
	"dolores": {"name": "Dolores Pike", "short": "Dolores", "budget": 420, "style": "sniper",
		"likes": ["grandma", "kitchen", "college"], "bluff": 0.15, "jump": 0.1, "acc": 0.2,
		"tell_near": "grips her coffee with both hands", "tell_bluff": "sips her coffee, unbothered",
		"icon": "cup", "color": Color("#5d8a6a")},
	"walt": {"name": "Walt Brannigan", "short": "Walt", "budget": 950, "style": "volume",
		"likes": ["workshop", "parlour", "mystery"], "bluff": 0.2, "jump": 0.25, "acc": 0.28,
		"tell_near": "tugs his cap brim down", "tell_bluff": "cracks his knuckles",
		"icon": "cap", "color": Color("#a8463a")},
}

## Unit themes: what kind of life got boxed up. cats bias the loot; labels are marker-pen box labels.
const THEMES := {
	"kitchen": {"cats": ["kitchenware", "glass_ceramics"], "labels": ["KITCHEN", "DISHES", "POTS", "FRAGILE!!", "PANTRY"],
		"gus": ["Somebody's whole kitchen, boxed up proper. Smell that? Neither can I. Good sign.",
			"Dishes, folks. Dishes as far as the eye can see."]},
	"workshop": {"cats": ["tools_signs", "clocks_tech"], "labels": ["GARAGE", "TOOLS", "SHOP", "BOLTS ETC", "DAD'S"],
		"gus": ["Smells like motor oil and good decisions in there.", "Fella was handy. Or wanted to be."]},
	"grandma": {"cats": ["glass_ceramics", "trinkets", "jewelry", "clothing"], "labels": ["MOM'S", "GOOD CHINA", "XMAS", "LINENS", "KEEP"],
		"gus": ["Doilies. I can smell the doilies from here, and I mean that kindly.",
			"Grandma's things. Somebody's going to regret not paying this rent."]},
	"collector": {"cats": ["toys", "trinkets", "books_paper"], "labels": ["COLLECTION", "DO NOT OPEN", "MINT??", "SHELF 3", "MISC"],
		"gus": ["Fella had a thing for shelves. And what goes on shelves.", "Collector's unit. Could be gold, could be Beanie-somethings."]},
	"college": {"cats": ["books_paper", "clothing", "toys"], "labels": ["BOOKS", "CLOTHES", "STUFF", "DORM", "MISC"],
		"gus": ["Looks like a dorm room exploded in there.", "Books and laundry, mostly. Mostly."]},
	"parlour": {"cats": ["furniture", "art", "clocks_tech"], "labels": ["LIVING RM", "FRAMES", "LAMP", "FRAGILE", "DEN"],
		"gus": ["Real furniture back there. Under the sheets. I peeked. Don't tell.",
			"Somebody's front room, sheets and all."]},
	"mystery": {"cats": [], "labels": ["?", "MISC", "STUFF", "MISC 2", "BOX"],
		"gus": ["Can't tell you a thing about this one. Padlock was rusted shut.", "Mystery unit! My favourite kind. Yours too, in a minute."]},
}

## n: real finds rolled from the loot table, fill: cheap padding (filler & junk). waves: how many layers deep
## the pile goes (a big unit has a back half you only reach after you clear the front).
const SIZES := {
	"5x5": {"n": [5, 6], "fill": [1, 2], "w": 3.0, "label": "5 × 5 locker", "waves": 1, "empties": 2},
	"5x10": {"n": [7, 8], "fill": [2, 3], "w": 4.0, "label": "5 × 10 unit", "waves": 1, "empties": 4},
	"10x10": {"n": [9, 10], "fill": [3, 4], "w": 3.0, "label": "10 × 10 unit", "waves": 2, "empties": 6},
	"10x15": {"n": [11, 12], "fill": [4, 6], "w": 1.4, "label": "10 × 15 unit", "waves": 2, "empties": 7},
}
## Pile rows on the storage_unit floor: back (against the wall), middle, front. Baseline y, perspective scale,
## and the widest the row may spread (centred on CX, which keeps the pile left of the uncover side panel).
const ROWS := [
	{"y": 512.0, "s": 0.74, "span": 700.0},
	{"y": 608.0, "s": 0.87, "span": 800.0},
	{"y": 708.0, "s": 1.0, "span": 860.0},
]
const PILE_CX := 548.0
const PILE_SCALE := 1.28
## the narrowest a row may be (a 5x5 locker is a tight pile; bigger units go wall to wall)
const MIN_SPAN := {"5x5": 540.0, "5x10": 680.0, "10x10": 780.0, "10x15": 820.0}
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September",
	"October", "November", "December"]

const LOAD := {"s": 1, "m": 2, "l": 5}
const TRUCK_CAP := 22
const BIG_TRUCK_CAP := 40

## ---------------------------------------------------------------------------------------------
static func truck_cap() -> int:
	return BIG_TRUCK_CAP if GameState.has_perk("big_truck") else TRUCK_CAP

static func load_of(inst: Dictionary) -> int:
	return int(LOAD.get(str(ItemDB.get_def(str(inst.get("id", ""))).get("size", "m")), 2))

static func rival_tex(id: String, expr: String) -> Texture2D:
	if RIVALS.get(id, {}).get("cast", false):
		var e := expr
		var p := "res://art/characters/%s/%s.svg" % [id, e]
		if ResourceLoader.exists(p):
			return load(p)
		return load("res://art/characters/%s/neutral.svg" % id)
	var e2 := "smile" if expr == "laugh" else expr
	var p2 := RIVAL_DIR % [id, e2]
	if ResourceLoader.exists(p2):
		return load(p2)
	return load(RIVAL_DIR % [id, "neutral"])

static func increment(bid: int) -> int:
	if bid < 50:
		return 5
	if bid < 150:
		return 10
	if bid < 400:
		return 25
	if bid < 1000:
		return 50
	return 100

## A round face medallion cropped from a bust (rope line, run sheet, summaries).
static func face_medallion(id: String, d: float, expr := "neutral") -> Control:
	var m := Control.new()
	m.custom_minimum_size = Vector2(d, d)
	m.size = Vector2(d, d)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var col: Color = RIVALS.get(id, {}).get("color", Palette.WOOD)
	m.draw.connect(func(): m.draw_circle(Vector2(d, d) * 0.5, d * 0.5, col.lightened(0.25)))
	var hb: Array = [150, 150, 300, 300]
	if RIVALS.get(id, {}).get("cast", false):
		hb = Palette.cast_info(id).get("head", hb)
	var at := AtlasTexture.new()
	at.atlas = rival_tex(id, expr)
	at.region = Rect2(float(hb[0]), float(hb[1]), float(hb[2]), float(hb[3]))
	var tr := TextureRect.new()
	tr.texture = at
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.size = Vector2(d, d)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(tr)
	var ring := Control.new()
	ring.size = Vector2(d, d)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(ring)
	return m

static func nice(v: float) -> int:
	if v < 100.0:
		return int(maxf(5.0, round(v / 5.0) * 5.0))
	if v < 300.0:
		return int(round(v / 10.0) * 10.0)
	return int(round(v / 25.0) * 25.0)

## The day's auction. Returns {units:[...], rivals:[ids], seed}
static func make_day(day: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210 + day * 7919
	var big := GameState.has_perk("big_truck")
	var n_units := 3 if rng.randf() < 0.45 else 4
	# rivals: Vivian most days, plus two or three regulars
	var pool := ["hank", "rico", "dolores", "walt"]
	_shuffle(pool, rng)
	var rivals: Array = []
	if rng.randf() < 0.75 or day % 7 == 4:
		rivals.append("vivian")
	var extra := 3 if rivals.is_empty() else (2 if rng.randf() < 0.5 else 3)
	for i in extra:
		rivals.append(pool[i])
	var theme_keys := THEMES.keys()
	_shuffle(theme_keys, rng)
	var units: Array = []
	var had_big := false
	var used_nums := {}
	for i in n_units:
		var size_key := _pick_size(rng, had_big, big)
		if size_key == "10x15":
			had_big = true
		var num := rng.randi_range(2, 48)
		while used_nums.has(num):
			num = rng.randi_range(2, 48)
		used_nums[num] = true
		var u := make_unit(rng, "%d%s" % [num, ["A", "B", "C", "D"][rng.randi() % 4]], size_key, str(theme_keys[i % theme_keys.size()]))
		units.append(u)
	units.sort_custom(func(a, b): return int(a.label.to_int()) < int(b.label.to_int()))
	return {"units": units, "rivals": rivals, "seed": rng.seed}

static func _pick_size(rng: RandomNumberGenerator, had_big: bool, big_truck: bool) -> String:
	var tot := 0.0
	var opts: Array = []
	for k in SIZES:
		var w := float(SIZES[k].w)
		if k == "10x15":
			if had_big:
				continue
			if big_truck:
				w *= 2.2
		opts.append([k, w])
		tot += w
	var r := rng.randf() * tot
	for o in opts:
		r -= float(o[1])
		if r <= 0.0:
			return str(o[0])
	return "5x10"

static func make_unit(rng: RandomNumberGenerator, label: String, size_key: String, theme: String) -> Dictionary:
	var sz: Dictionary = SIZES[size_key]
	var count := rng.randi_range(int(sz.n[0]), int(sz.n[1]))
	var nfill := rng.randi_range(int(sz.fill[0]), int(sz.fill[1]))
	var th: Dictionary = THEMES[theme]
	var luck := rng.randf()
	# about one unit in four hides a standout: one piece worth more than the whole unit goes for
	var jackpot := rng.randf() < 0.18 + 0.14 * luck
	var srng := RandomNumberGenerator.new()
	srng.seed = rng.randi()
	var items: Array = []
	var themed := int(round(count * 0.62)) if not th.cats.is_empty() else 0
	# the real finds: things somebody kept on purpose (worth carrying home), themed by whose life it was
	if themed > 0:
		items.append_array(ItemDB.roll_lot("auction", rng, themed, {"category": th.cats, "min_value": 14}))
	if count > items.size():
		items.append_array(ItemDB.roll_lot("auction", rng, count - items.size(), {"min_value": 10}))
	# the padding every real unit has: cheap filler and outright junk
	items.append_array(ItemDB.roll_lot("auction", rng, nfill, {"max_value": 30, "max_rarity": 2}))
	var vis := 0
	for it in items:
		# rw4: the rivals read the Gazette too: a hot category in the doorway draws a few more dollars
		vis += int(round(float(ItemDB.market_value(it)) * ItemDB.trend_factor(it, "buy")))
	if jackpot:
		var so := standout(srng, vis, th.cats)
		if not so.is_empty():
			items.append(so)
	_shuffle(items, rng)
	# months behind on rent and how long they rented (older tenants -> older things, and a hint of luck)
	var behind := rng.randi_range(3, 11)
	var since := 2025 - int(lerpf(2.0, 34.0, luck * 0.7 + rng.randf() * 0.3))
	var paid_month: String = MONTHS[(GameState.day / 30 + 12 * 3 + 10 - behind) % 12]
	var objs := _pack(items, th, rng, size_key)
	var u := {
		"label": label, "size": size_key, "size_label": str(sz.label), "theme": theme, "items": items,
		"objects": objs, "waves": int(sz.waves), "behind": behind, "since": since, "paid_month": paid_month, "luck": luck,
		"jackpot": jackpot, "gus": _gus_remark(th, jackpot, rng), "seed": rng.randi(),
	}
	var tv := 0
	for it in items:
		tv += ItemDB.market_value(it)
	u["true_value"] = tv
	# what the doorway shows: the bidders (and Gus's opening ask) price the unit on this, not on
	# the standout boxed up at the back
	u["visible_value"] = vis
	return u

## The standout for a unit whose ordinary contents are worth `vis`: a genuine piece whose value alone
## beats what the unit should sell for (rivals top out near 0.55-0.75 of what they can see).
static func standout(rng: RandomNumberGenerator, vis: int, cats: Array) -> Dictionary:
	var need := float(vis) * 0.85 + 60.0
	var best: Array = []
	var top_id := ""
	var top_v := 0
	for c in ItemDB._candidates("auction", {"min_rarity": 3, "no_story": true}):
		var bv := int(ItemDB.get_def(str(c[0])).get("base_value", 0))
		if bv > top_v:
			top_v = bv
			top_id = str(c[0])
		if float(bv) * 0.95 >= need:
			var w := 2.0 if cats.has(str(ItemDB.get_def(str(c[0])).get("category", ""))) else 1.0
			best.append([str(c[0]), w / maxf(1.0, float(bv) / need)])
	var id := top_id
	if not best.is_empty():
		var tot := 0.0
		for b in best:
			tot += float(b[1])
		var r := rng.randf() * tot
		for b in best:
			r -= float(b[1])
			if r <= 0.0:
				id = str(b[0])
				break
	if id == "":
		return {}
	var inst := ItemDB.make_instance(id, "auction", rng, 0.3)
	inst["authentic"] = true
	inst["quality"] = maxf(float(inst.quality), rng.randf_range(0.82, 0.97))
	inst["condition"] = maxi(int(inst.condition), rng.randi_range(72, 94))
	inst["dirt"] = clampi(int(inst.dirt), 20, 55)
	inst["standout"] = true
	return inst

static func _gus_remark(th: Dictionary, jackpot: bool, rng: RandomNumberGenerator) -> String:
	var pool: Array = th.gus
	var s: String = pool[rng.randi() % pool.size()]
	if jackpot and rng.randf() < 0.55:
		s += " ...And I'll say no more, except bring your good checkbook."
	elif not jackpot and rng.randf() < 0.2:
		s += " Could be a sleeper. Could be a nap."
	return s

## Pack the unit: every item that is worth anything goes into a container or under a cover (boxes stacked
## two or three high, tubs, crates, trash bags, a lumpy tarp over a heap, sheets over the furniture, a
## sheeted dresser whose drawers hold the small things). Only obvious junk lies bare. Empty / worthless
## containers pad it out, then the whole lot is stacked in depth on the storage_unit floor.
## Object: {ci, kind, items:[item idx], w, h (px at scale 1), label, tint, seed, glint, x, y (bottom centre),
##          s (perspective scale), row (0 back .. 2 front), tier (0 floor, 1-2 stacked), stack_on (ci|-1), wave}
static func _pack(items: Array, th: Dictionary, rng: RandomNumberGenerator, size_key: String) -> Array:
	var objs: Array = []
	var small: Array = []
	var med: Array = []
	var loose: Array = []
	for i in items.size():
		var inst: Dictionary = items[i]
		var def := ItemDB.get_def(str(inst.id))
		var sz := str(def.get("size", "m"))
		if sz == "l":
			var tall := rng.randf() < 0.5
			objs.append(_mk("tarp", [i], rng, Vector2(232, 262) if tall else Vector2(300, 200)))
		elif is_junk(inst) and loose.size() < 2 and rng.randf() < 0.55:
			loose.append(i)
		elif sz == "m":
			med.append(i)
		else:
			small.append(i)
	_shuffle(small, rng)
	_shuffle(med, rng)
	if small.size() >= 3 and (size_key != "5x5" or rng.randf() < 0.45):
		var dr: Array = []
		for k in mini(small.size(), rng.randi_range(2, 3)):
			dr.append(small.pop_back())
		objs.append(_mk("dresser", dr, rng, Vector2(226, 262)))
	if med.size() >= 3 and rng.randf() < 0.65:
		objs.append(_mk("heap", [med.pop_back(), med.pop_back()], rng, Vector2(262, 170)))
	while not med.is_empty():
		var kind: String = ["box", "box", "tub", "crate"][rng.randi() % 4]
		var grp: Array = [med.pop_back()]
		if not med.is_empty() and rng.randf() < 0.35:
			grp.append(med.pop_back())
		objs.append(_mk(kind, grp, rng, _dim(kind, "m")))
	while not small.is_empty():
		var first: int = small.pop_back()
		var cat := str(ItemDB.get_def(str(items[first].id)).get("category", ""))
		var kind: String = ["box", "box", "box", "bag", "tub"][rng.randi() % 5]
		if cat == "clothing" and rng.randf() < 0.7:
			kind = "bag"
		var grp: Array = [first]
		for k in rng.randi_range(0, 2):
			if small.is_empty():
				break
			grp.append(small.pop_back())
		objs.append(_mk(kind, grp, rng, _dim(kind, "s" if grp.size() == 1 else "m")))
	for i in loose:
		objs.append(_mk("loose", [i], rng, Vector2(124, 124)))
	for k in int(SIZES[size_key].empties) + rng.randi_range(0, 1):
		var kind: String = ["box", "box", "bag", "tub", "box"][rng.randi() % 5]
		objs.append(_mk(kind, [], rng, _dim(kind, "s" if rng.randf() < 0.5 else "m")))
	var labels: Array = th.labels
	for ci in objs.size():
		var o: Dictionary = objs[ci]
		o["ci"] = ci
		var its: Array = o.items
		var glint := false
		for i in its:
			var inst: Dictionary = items[i]
			if int(ItemDB.get_def(str(inst.id)).get("rarity", 1)) >= 3 or ItemDB.market_value(inst) >= 120:
				glint = true
		o["glint"] = glint
		if o.kind in ["box", "crate"]:
			if not its.is_empty() and rng.randf() < 0.72:
				o["label"] = _honest_label(str(ItemDB.get_def(str(items[its[0]].id)).get("category", "")), rng)
			elif o.kind == "box":
				o["label"] = str(labels[rng.randi() % labels.size()])
	_layout(objs, rng, size_key)
	return objs

static func _mk(kind: String, its: Array, rng: RandomNumberGenerator, dim: Vector2) -> Dictionary:
	var j := rng.randf_range(0.94, 1.06) * PILE_SCALE
	dim.y *= PILE_SCALE
	return {"kind": kind, "items": its, "w": dim.x * j, "h": dim.y * rng.randf_range(0.95, 1.05), "label": "",
		"tint": rng.randf(), "seed": rng.randi() % 9999, "glint": false, "stack_on": -1, "tier": 0}

static func _dim(kind: String, s: String) -> Vector2:
	var big := s != "s"
	match kind:
		"tub":
			return Vector2(184, 126) if big else Vector2(150, 106)
		"crate":
			return Vector2(178, 128) if big else Vector2(148, 110)
		"bag":
			return Vector2(158, 138) if big else Vector2(134, 118)
	return Vector2(176, 142) if big else Vector2(136, 114)

static func _slot_h(st: Array) -> float:
	var h := 0.0
	for o in st:
		h += float(o.h) * 0.74
	return h

## Stack in depth: boxes/tubs/crates go two or three high, slots split into waves (big units) and rows
## (tallest at the back wall, low stuff in front), rows spread so neighbours overlap.
static func _layout(objs: Array, rng: RandomNumberGenerator, size_key: String) -> void:
	var slots: Array = []
	var stackable: Array = []
	for o in objs:
		if o.kind in ["box", "tub", "crate"]:
			stackable.append(o)
		else:
			slots.append([o])
	_shuffle(stackable, rng)
	stackable.sort_custom(func(a, b): return float(a.w) * float(a.h) > float(b.w) * float(b.h))
	var stacks: Array = []
	for o in stackable:
		var placed := false
		if rng.randf() < 0.68:
			for st in stacks:
				if st.size() < 3 and float(st[-1].w) >= float(o.w) * 0.82:
					o["stack_on"] = int(st[-1].ci)
					o["tier"] = st.size()
					st.append(o)
					placed = true
					break
		if not placed:
			stacks.append([o])
	slots.append_array(stacks)
	_shuffle(slots, rng)
	var waves := int(SIZES[size_key].waves)
	var by_wave: Array = [slots]
	if waves > 1:
		var n1 := int(slots.size() * 0.45)
		by_wave = [slots.slice(0, slots.size() - n1), slots.slice(slots.size() - n1)]
	for wi in by_wave.size():
		var ws: Array = by_wave[wi]
		ws.sort_custom(func(a, b): return _slot_h(a) > _slot_h(b))
		var n := ws.size()
		var nb := ceili(n / 3.0)
		var nm := ceili((n - nb) / 2.0)
		var rows: Array = [ws.slice(0, nb), ws.slice(nb, nb + nm), ws.slice(nb + nm)]
		for ri in 3:
			var row: Array = rows[ri]
			if row.is_empty():
				continue
			_shuffle(row, rng)
			var rp: Dictionary = ROWS[ri]
			var s := float(rp.s)
			var total := 0.0
			for st in row:
				total += float(st[0].w) * s
			var span := clampf(total * 0.8, minf(float(MIN_SPAN[size_key]) * (0.82 + 0.09 * ri), total * 1.05), float(rp.span))
			var k := span / maxf(1.0, total)
			var x := PILE_CX - span * 0.5
			for st in row:
				var w0 := float(st[0].w) * s
				var cx := x + w0 * k * 0.5 + rng.randf_range(-10, 10)
				x += w0 * k
				var by := float(rp.y) + rng.randf_range(-6, 6)
				for t in st.size():
					var o: Dictionary = st[t]
					o["x"] = cx + (rng.randf_range(-12, 12) if t > 0 else 0.0)
					o["y"] = by
					o["s"] = s
					o["row"] = ri
					o["wave"] = wi
					by -= float(o.h) * s * 0.7

static func _honest_label(cat: String, rng: RandomNumberGenerator) -> String:
	var m := {
		"kitchenware": ["KITCHEN", "POTS & PANS"], "glass_ceramics": ["DISHES", "FRAGILE!!", "GOOD CHINA"],
		"tools_signs": ["GARAGE", "TOOLS"], "clocks_tech": ["ELECTRONICS", "CLOCKS"], "books_paper": ["BOOKS", "PAPERS"],
		"toys": ["TOYS", "KIDS RM"], "jewelry": ["JEWELRY BOX", "MOM'S"], "clothing": ["CLOTHES", "WINTER"],
		"trinkets": ["KNICK-KNACKS", "SHELF STUFF"], "art": ["FRAMES", "PICTURES"], "furniture": ["DEN", "LIVING RM"],
	}
	var arr: Array = m.get(cat, ["MISC"])
	return str(arr[rng.randi() % arr.size()])

static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

## What the player can make out of an object in the flashlight beam: shapes, labels and materials, never the
## item's real name (only bare junk is plain to see). keen_eye adds a sharper guess.
const MATERIAL := {"furniture": "wooden", "art": "framed", "glass_ceramics": "china", "trinkets": "brass",
	"jewelry": "gold-ish", "clothing": "fabric", "toys": "painted tin", "books_paper": "papery",
	"clocks_tech": "brass", "kitchenware": "copper", "tools_signs": "enamel"}

static func peek_note(o: Dictionary, items: Array) -> String:
	var its: Array = o.get("items", [])
	var cat := ""
	var sub := ""
	if not its.is_empty():
		var def := ItemDB.get_def(str(items[int(its[0])].id))
		cat = str(def.get("category", ""))
		sub = str(def.get("subcategory", "")).replace("_", " ")
	var keen := GameState.has_perk("keen_eye")
	var glint := bool(o.get("glint", false))
	var mat := str(MATERIAL.get(cat, "something"))
	match str(o.kind):
		"box":
			var l := str(o.get("label", ""))
			return "a box marked %s" % l if l != "" else "an unmarked box"
		"crate":
			return "a crate%s" % ((", stencilled " + str(o.label)) if str(o.get("label", "")) != "" else "")
		"tarp":
			var shape := "tall" if float(o.h) > float(o.w) else "wide"
			if glint:
				return "something %s glints under a %s" % [mat, "tarp" if float(o.tint) > 0.62 else "sheet"]
			if keen and cat != "":
				return "%s, %s, under a sheet" % [shape.capitalize(), mat]
			return "something %s under a %s" % [shape, "tarp" if float(o.tint) > 0.62 else "sheet"]
		"heap":
			return "a lumpy tarp%s" % (" — a %s edge pokes out" % mat if glint or keen else ", several things")
		"dresser":
			return "a sheeted dresser, drawers too"
		"tub":
			if glint:
				return "a tub, something shiny in it"
			return "a plastic tub%s" % ((", %s inside?" % mat) if keen and cat != "" else "")
		"bag":
			if its.is_empty():
				return "a trash bag, squashy"
			return "a trash bag, soft" if cat == "clothing" else "a trash bag, lumpy"
		"loose":
			return "junk on top: %s" % (sub if sub != "" else "odds and ends")
	return "something"

## A gut-feel value for an item (what the player thinks it's worth before the workshop appraises it).
## Fakes fool the gut; keen_eye narrows the noise.
static func gut_value(inst: Dictionary) -> int:
	var g := inst.duplicate()
	g["authentic"] = true
	var mv := float(ItemDB.market_value(g))
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(str(inst.get("uid", "")).hash())
	var spread := 0.08 if GameState.has_perk("keen_eye") else 0.16
	return maxi(1, ItemDB._nice(mv * (1.0 + rng.randf_range(-spread, spread))))

static func is_junk(inst: Dictionary) -> bool:
	return ItemDB.market_value(inst) < 12

# --------------------------------------------------------------------------------- patter & banter
const GUS_CALL := [
	"%s! I got %s, now %s, who'll gimme %s?",
	"%s bid! %s-%s-%s, do I hear %s?",
	"I got %s over here, %s, now %s, %s anybody?",
	"%s! Thank you kindly. %s on the board, %s now, %s?",
]
const GUS_OPEN := [
	"Who'll start me at %s? %s to open, folks, %s!",
	"Let's open at %s. %s! Anybody? %s, it's a steal at %s!",
]

static func gus_call(rng: RandomNumberGenerator, bid: int, nxt: int, who: String) -> String:
	var b := Palette.money_str(bid)
	var n := Palette.money_str(nxt)
	var pre := ("%s from %s! " % [b, who]) if who != "" and rng.randf() < 0.5 else ""
	match rng.randi() % 4:
		0:
			return pre + "I got %s, now %s, who'll gimme %s?" % [b, n, n]
		1:
			return pre + "%s bid, %s-%s-%s, do I hear %s?" % [b, n, n, n, n]
		2:
			return pre + "I got %s over here, now %s, %s anybody?" % [b, n, n]
		_:
			return pre + "%s on the board! %s now, %s?" % [b, n, n]

static func gus_open(rng: RandomNumberGenerator, ask: int) -> String:
	var a := Palette.money_str(ask)
	if rng.randi() % 2 == 0:
		return "Who'll start me at %s? %s to open, folks!" % [a, a]
	return "Let's open at %s. %s! Anybody? It's a steal!" % [a, a]

const BANTER := {
	"vivian": {
		"bid": ["Mm. Yes.", "Do keep up, dear.", "I'll take that.", "Rosalind would have bid faster."],
		"out": ["It's all yours. Enjoy the mildew.", "I don't do lockers that smell of regret.", "Fine. Overpay, then."],
		"jump": ["Let's not waste the afternoon.", "Shall we skip ahead?"],
		"win": ["Thank you, Gus.", "Lovely. Have it wrapped."],
		"lose_to_you": ["Beginner's luck has a short shelf life."],
	},
	"hank": {
		"bid": ["Yep.", "Ten more.", "Mm-hm.", "Still here."],
		"out": ["Too rich for my blood.", "My wife'd kill me.", "Naw. I'm out."],
		"jump": ["Aw, heck. Here."],
		"win": ["Heh. Still got it."],
		"lose_to_you": ["Go on, kid. Have fun."],
	},
	"rico": {
		"bid": ["Easy money.", "Yeah, yeah.", "Bump it.", "Keep 'em coming."],
		"out": ["Whatever, it's junk anyway.", "Nah, numbers don't work.", "Pass. Big pass."],
		"jump": ["Let's GO.", "Make it interesting."],
		"win": ["Content, baby!", "That's going straight on Swapline."],
		"lose_to_you": ["Hope you like old towels."],
	},
	"dolores": {
		"bid": ["Mine.", "Oh, go on then.", "Hm."],
		"out": ["Not today, Gus.", "I've got enough mugs.", "Nope."],
		"jump": ["Fine!"],
		"win": ["Ha! Thank you, sweetheart."],
		"lose_to_you": ["Well, aren't you keen."],
	},
	"walt": {
		"bid": ["Yup.", "Truck's got room.", "Go on."],
		"out": ["Can't make it pencil.", "Not worth the diesel.", "I'll pass."],
		"jump": ["Let's move this along."],
		"win": ["Load 'er up!"],
		"lose_to_you": ["Hope you brought a dolly."],
	},
}

static func banter(rng: RandomNumberGenerator, id: String, kind: String) -> String:
	var arr: Array = BANTER.get(id, {}).get(kind, [])
	if arr.is_empty():
		return ""
	return str(arr[rng.randi() % arr.size()])
