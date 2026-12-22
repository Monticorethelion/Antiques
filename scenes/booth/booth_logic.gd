extends RefCounted
## Booth rules (P7): slots, booth appeal, customers & their traits, negotiation maths, requests,
## sales bookkeeping. Pure static helpers so they can be unit-tested headless (tests/p7_booth_test.gd).
##   const BL := preload("res://scenes/booth/booth_logic.gd")

# =============================================================================================
# Slots (art/backgrounds/README.md booth placement rects). Every slot is a FOOTPRINT, not a point:
# x = centre, y = bottom of the footprint (the surface line items stand on; for pegs the lowest a
# hanging piece may reach), w/h = footprint size. Footprints never overlap within a row, every row
# keeps clear of the Stockroom drawer (x >= 1010) and of the set-card lanes under each shelf lip
# (264..288, 420..444, 608..632). booth_item.gd scales each piece to FIT its footprint (contain) and
# ties its price tag inside the same footprint ("tag": "r"/"l"; shelves and table keep one steady
# rhythm, the hooks alternate).
# Order = unlock order: the first `capacity()` slots are open. A starting booth (booth_size 8 -> 15
# open spots) dresses every zone: the middle shelf, the table, three spots on the top shelf and two
# of the five peg hooks. Each expansion opens the next one in this list.
#   peg        hangs from the background's brass hooks (x 368/488/628/768/908, hook y 118)
#   shelf_top  stands on the top board (surface 262), six even spots; the footprint stops at y 174
#              so hanging pieces above can only graze a tall piece's top corner
#   shelf_mid  stands on the middle board (surface 418), headroom up to the top lip's card lane
#   table      the display table (surface 606), clear of the drawer
# =============================================================================================
## rw10: Mall Standing (visitors, walk-ins)
const MS := preload("res://autoload/mall_standing.gd")
const RG := preload("res://autoload/regulars.gd")
const FRs := preload("res://autoload/friendship.gd")
## 2026-12-22: matching pieces stacked on one spot, sold one at a time or as a lot
const ST := preload("res://scenes/booth/stacks.gd")
const HOOK_Y := 118.0
const SLOTS := [
	{"kind": "shelf_mid", "x": 358, "y": 418, "w": 132, "h": 126, "tag": "r", "layer": 2},
	{"kind": "shelf_mid", "x": 499, "y": 418, "w": 132, "h": 126, "tag": "r", "layer": 2},
	{"kind": "shelf_mid", "x": 640, "y": 418, "w": 132, "h": 126, "tag": "r", "layer": 2},
	{"kind": "shelf_mid", "x": 781, "y": 418, "w": 132, "h": 126, "tag": "r", "layer": 2},
	{"kind": "shelf_mid", "x": 922, "y": 418, "w": 132, "h": 126, "tag": "r", "layer": 2},
	{"kind": "table", "x": 305, "y": 606, "w": 146, "h": 158, "tag": "r", "layer": 3},
	{"kind": "table", "x": 461, "y": 606, "w": 146, "h": 158, "tag": "r", "layer": 3},
	{"kind": "table", "x": 617, "y": 606, "w": 146, "h": 158, "tag": "r", "layer": 3},
	{"kind": "table", "x": 773, "y": 606, "w": 146, "h": 158, "tag": "r", "layer": 3},
	{"kind": "table", "x": 929, "y": 606, "w": 146, "h": 158, "tag": "r", "layer": 3},
	{"kind": "shelf_top", "x": 465, "y": 262, "w": 110, "h": 88, "tag": "r", "layer": 1},
	{"kind": "shelf_top", "x": 701, "y": 262, "w": 110, "h": 88, "tag": "r", "layer": 1},
	{"kind": "shelf_top", "x": 583, "y": 262, "w": 110, "h": 88, "tag": "r", "layer": 1},
	{"kind": "peg", "x": 488, "y": 190, "w": 92, "h": 72, "tag": "r", "layer": 0},
	{"kind": "peg", "x": 768, "y": 190, "w": 92, "h": 72, "tag": "r", "layer": 0},
	# --- expansions ---
	{"kind": "peg", "x": 628, "y": 190, "w": 92, "h": 72, "tag": "l", "layer": 0},
	{"kind": "shelf_top", "x": 819, "y": 262, "w": 110, "h": 88, "tag": "r", "layer": 1},
	{"kind": "peg", "x": 368, "y": 190, "w": 92, "h": 72, "tag": "l", "layer": 0},
	{"kind": "shelf_top", "x": 347, "y": 262, "w": 110, "h": 88, "tag": "r", "layer": 1},
	{"kind": "peg", "x": 908, "y": 190, "w": 92, "h": 72, "tag": "r", "layer": 0},
	{"kind": "shelf_top", "x": 937, "y": 262, "w": 110, "h": 88, "tag": "r", "layer": 1},
]
const MAX_SLOTS := 21
## Open display spots = GameState.booth_size (starts at 8, +1 per expansion) + this.
const CAPACITY_BONUS := 7
## Set-card lanes under each shelf lip (one card per set group, never over stock).
const CARD_LANE_Y := {"shelf_top": 264.0, "shelf_mid": 420.0, "table": 608.0}
const CARD_LANE_X := Vector2(292.0, 1002.0)
## Left edge of the Stockroom drawer: nothing on display may reach past it.
const DISPLAY_RIGHT := 1008.0
const HANG_CATS := ["clothing", "jewelry", "art", "tools_signs", "books_paper"]
const SHIFT_MINUTES := 120

const TRAITS := {
	"knows_worth": {"name": "Knows Their Worth", "icon": "search", "desc": "Won't pay more than about 10% over what a piece is really worth."},
	"the_one": {"name": "Looking for The One", "icon": "eye", "desc": "Only buys one particular kind of piece, in top condition and spotless — then pays a premium."},
	"bargain_hunter": {"name": "Bargain Hunter", "icon": "tag", "desc": "Values everything low, but snaps up anything priced under market."},
	"impulse": {"name": "Impulse Buyer", "icon": "sparkle", "desc": "Decides fast and may pay the tag without haggling. Little patience."},
	"collector": {"name": "Collector", "icon": "star", "desc": "Pays a premium for set pieces they collect — and big money for a complete set."},
	"decorator": {"name": "Decorator", "icon": "home", "desc": "Cares how the booth looks: a beautiful display makes them generous."},
	"haggler": {"name": "Haggler", "icon": "speech", "desc": "Always haggles, opens low, but has patience for a long back-and-forth."},
	"nostalgic": {"name": "Nostalgic", "icon": "history", "desc": "Buys things that remind them of someone. Let them tell the story."},
}

const WEEKDAYS := ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

static var _defs: Dictionary = {}

# =============================================================================================
# Customer data
# =============================================================================================
static func defs() -> Dictionary:
	if _defs.is_empty():
		var p := "res://data/customers.json"
		if FileAccess.file_exists(p):
			var d = JSON.parse_string(FileAccess.get_file_as_string(p))
			if typeof(d) == TYPE_DICTIONARY:
				_defs = d.get("customers", {})
	return _defs

static func cdef(cid: String) -> Dictionary:
	if is_walkin(cid):
		return walkin_def(cid)
	return defs().get(cid, {})

# =============================================================================================
# Walk-ins (tracker #29): one-off shoppers with a fresh name and personality each day. They browse,
# buy and haggle like anyone else, but never make requests, never become regulars and aren't
# remembered in the notebook. Each portrait slot (art/customers/walkin_*) has a matching name pool.
# =============================================================================================
const WALKIN_SLOTS := {
	"walkin_a": {"names": [["Jada", "Jada Brooks"], ["Imani", "Imani Cole"], ["Tasha", "Tasha Reid"]], "age": [20, 26]},
	"walkin_b": {"names": [["Gerald", "Gerald Pike"], ["Sal", "Sal Moretti"], ["Howard", "Howard Lund"]], "age": [68, 78]},
	"walkin_c": {"names": [["Rosa", "Rosa Delgado"], ["Leila", "Leila Haddad"], ["Carmen", "Carmen Ruiz"]], "age": [48, 56]},
	"walkin_d": {"names": [["Cody", "Cody Brandt"], ["Sam", "Sam Whitlock"], ["Jesse", "Jesse Olsen"]], "age": [26, 34]},
	"walkin_e": {"names": [["Malik", "Malik Johnson"], ["Andre", "Andre Wells"], ["Curtis", "Curtis Hale"]], "age": [40, 50]},
	"walkin_f": {"names": [["Agnes", "Agnes Holm"], ["Ruth", "Ruth Winter"], ["Ida", "Ida Fairley"]], "age": [60, 68]},
	"walkin_g": {"names": [["Ravi", "Ravi Menon"], ["Luis", "Luis Romero"], ["Marcus", "Marcus Bell"]], "age": [22, 30]},
	"walkin_h": {"names": [["Nia", "Nia Carter"], ["Yolanda", "Yolanda Price"], ["Simone", "Simone Grant"]], "age": [36, 44]},
}
const WALKIN_WHO := ["just passing through", "here for the flea market", "redoing a spare room", "killing time before a movie",
	"looking for a birthday present", "new in town", "visiting family for the week", "on a road trip",
	"furnishing a first apartment", "waiting on a car repair next door", "a friend of a friend of Benny's", "stopped in out of the rain"]
const WALKIN_TRAITS := ["haggler", "impulse", "decorator", "bargain_hunter", "knows_worth"]
const WALKIN_COLORS := ["#7a6a8a", "#5a7a6a", "#8a6a50", "#4f6a8a", "#8a5a6a", "#6a7a4a", "#5a6a7a", "#8a7a4a"]
static var _walkin_cache: Dictionary = {}
static var _walkin_state: Dictionary = {}

static func is_walkin(cid: String) -> bool:
	return cid.begins_with("walkin_")

static func walkin_ids() -> Array:
	return WALKIN_SLOTS.keys()

## Today's persona for a walk-in portrait slot (stable for the whole day).
static func walkin_def(cid: String) -> Dictionary:
	var key := "%s@%d" % [cid, GameState.day]
	if _walkin_cache.has(key):
		return _walkin_cache[key]
	if _walkin_cache.size() > 64:
		_walkin_cache.clear()
		_walkin_state.clear()
	var slot: Dictionary = WALKIN_SLOTS.get(cid, WALKIN_SLOTS.walkin_a)
	var r := RandomNumberGenerator.new()
	r.seed = hash(key)
	var nm: Array = slot.names[r.randi() % slot.names.size()]
	var cats: Array = ItemDB.categories()
	var favs: Array = []
	for k in r.randi_range(1, 3):
		var c = cats[r.randi() % cats.size()]
		if not favs.has(c):
			favs.append(c)
	var traits: Array = []
	for k in r.randi_range(1, 2):
		var t = WALKIN_TRAITS[r.randi() % WALKIN_TRAITS.size()]
		if not traits.has(t):
			traits.append(t)
	var styl: Array = []
	var labels: Array = (ItemDB._styles.get("labels", {}) as Dictionary).keys()
	for k in r.randi_range(1, 2):
		if not labels.is_empty():
			var st = labels[r.randi() % labels.size()]
			if not styl.has(st):
				styl.append(st)
	var budget_max := int([90, 140, 220, 320, 480][r.randi() % 5])
	# (same dice order as before rw10: age, colour, who)
	var age := r.randi_range(int(slot.age[0]), int(slot.age[1]))
	var colr: String = WALKIN_COLORS[r.randi() % WALKIN_COLORS.size()]
	var who: String = WALKIN_WHO[r.randi() % WALKIN_WHO.size()]
	# rw10: a few of them Ike sent over from Second Chances (the mall's talked about)
	if MS.ike_sent(key):
		who = "sent over by Ike from Second Chances"
	var d := {"name": nm[0], "full_name": nm[1], "age": age,
		"color": colr, "who": who,
		"favourites": favs, "traits": traits, "styles": styl, "budget": 1 if budget_max < 200 else 2,
		"budget_max": budget_max, "patience": r.randi_range(3, 6), "walkin": true,
		"note": "A walk-in. Never seen them before."}
	_walkin_cache[key] = d
	if Palette.cast.has(cid):
		Palette.cast[cid].name = nm[0]
		Palette.cast[cid].full_name = nm[1]
		Palette.cast[cid].color = d.color
	else:
		Palette.cast[cid] = {"name": nm[0], "full_name": nm[1], "color": d.color, "head": [165, 150, 290, 290],
			"portrait_dir": "res://art/customers/%s/" % cid, "customer": true,
			"expressions": ["neutral", "smile", "laugh", "worried", "annoyed", "surprised", "thinking"]}
	return d

## A customer's style taste: walk-ins roll their own, the regular cast's live in data/styles.json.
static func styles_for(cid: String) -> Array:
	var d := cdef(cid)
	if d.has("styles"):
		return d.styles
	return ItemDB.customer_styles(cid)

## Is this regular customer in town yet? (Some only appear after a story beat: requires_flag.)
static func available(cid: String) -> bool:
	var f := str(cdef(cid).get("requires_flag", ""))
	return f == "" or VNParser._truthy(GameState.flag(f))

static func cname(cid: String) -> String:
	return str(cdef(cid).get("name", cid.capitalize()))

static func ccolor(cid: String) -> Color:
	return Color(str(cdef(cid).get("color", "#6b5a50")))

## Makes customers usable as VN speakers / VNPortrait ids (portraits live in art/customers/).
## Palette now registers data/customers.json at startup; this stays as a harmless lazy fallback.
static func register_cast() -> void:
	for cid in defs():
		if Palette.cast.has(cid):
			continue
		var d: Dictionary = defs()[cid]
		Palette.cast[cid] = {"name": d.get("name", cid), "full_name": d.get("full_name", ""), "color": d.get("color", "#6b5a50"),
			"head": [165, 150, 290, 290], "portrait_dir": "res://art/customers/%s/" % cid,
			"expressions": ["neutral", "smile", "laugh", "worried", "annoyed", "surprised", "thinking"]}

## A customer's line for `key`, with substitutions filled in and *emphasis* turned into BBCode italics.
## Item lines should use {the_item} / {The_item} / {an_item} (see item_words) — never "this {item}".
static func line(cid: String, key: String, rng: RandomNumberGenerator, subs: Dictionary = {}) -> String:
	var arr: Array = cdef(cid).get("lines", {}).get(key, [])
	if arr.is_empty():
		arr = GENERIC_LINES.get(key, [""])
	return fill(str(arr[rng.randi() % arr.size()]), subs)

## Every line variant for `key` (per-customer or generic) — used by the proofreading test.
static func lines_for(cid: String, key: String) -> Array:
	var arr: Array = cdef(cid).get("lines", {}).get(key, [])
	return arr if not arr.is_empty() else GENERIC_LINES.get(key, [])

static func fill(t: String, subs: Dictionary = {}) -> String:
	# longest keys first so {the_item} isn't clobbered by {item}
	var keys := subs.keys()
	keys.sort_custom(func(a, b): return str(a).length() > str(b).length())
	for k in keys:
		t = t.replace("{%s}" % k, str(subs[k]))
	return emph(t)

## *word* -> [i]word[/i] (the VN box renders BBCode); stray asterisks are dropped.
static func emph(t: String) -> String:
	var re := RegEx.create_from_string("\\*([^*\n]+)\\*")
	t = re.sub(t, "[i]$1[/i]", true)
	return t.replace("*", "")

## How a customer *says* an item's name, ready for any sentence position:
## {item} bare noun phrase, {the_item} / {The_item} with the article, {an_item} with a/an.
## Book titles become italic titles (no extra article); "Postcard: The Falls" becomes "the Falls postcard".
## item_words for what a shopper would be buying: "the set of 4 Harvest bowls" when it's a lot.
static func words_of(inst: Dictionary) -> Dictionary:
	var lot := ST.lot(str(inst.get("uid", "")))
	return item_words(str(inst.get("id", ""))) if lot.is_empty() else ST.words(lot)

static func item_words(id: String) -> Dictionary:
	var def: Dictionary = ItemDB.get_def(id)
	var name := str(def.get("name", "piece"))
	var sub := str(def.get("subcategory", ""))
	if sub == "first edition" or (str(def.get("category", "")) == "books_paper" and (name.begins_with("The ") or name.begins_with("A "))):
		var title := "[i]%s[/i]" % name
		return {"item": title, "the_item": title, "The_item": title, "an_item": "a copy of " + title, "An_item": "A copy of " + title}
	var bare := name
	if name.begins_with("Postcard: "):
		bare = name.substr(10)
		if bare.begins_with("The "):
			bare = bare.substr(4)
		bare += " postcard"
	elif name.begins_with("Bundle of "):
		bare = "bundle of " + name.substr(10).to_lower()
	var a := an(bare)
	return {"item": bare, "the_item": "the " + bare, "The_item": "The " + bare,
		"an_item": a.substr(0, 1).to_lower() + a.substr(1), "An_item": a}

## {set} / {the_set} / {The_set} for a set's display name ("The Larkspur Set" -> "the Larkspur Set").
static func set_words(sid: String) -> Dictionary:
	var name := str(ItemDB.get_set(sid).get("name", "set"))
	var bare := name.substr(4) if name.begins_with("The ") else name
	return {"set": bare, "the_set": "the " + bare, "The_set": "The " + bare}

## Substitutions for a request line: item words + {reward} {day} {cond_s}.
static func request_subs(req: Dictionary) -> Dictionary:
	var s := item_words(str(req.get("id", "")))
	s["reward"] = Palette.money_str(int(req.get("reward", 0)))
	s["day"] = Palette.weekday(int(req.get("deadline", GameState.day)))
	# rw18 round 2: a deadline more than a week off isn't "by Sunday" (this Sunday?): say how far
	var n := int(req.get("deadline", GameState.day)) - GameState.day
	if n >= 7:
		s["day"] = "%s, %d days from now" % [s.day, n]
	var minc := int(req.get("min_condition", 70))
	s["cond_s"] = "Nothing chipped or cracked, mind." if minc < 80 else ("It ought to be in really good condition." if minc < 88 else "It has to be near-perfect, I'm afraid.")
	return s

const GENERIC_LINES := {
	"greet": ["Hello! Just browsing."], "pick": ["Ooh, {the_item}..."], "open": ["Would you take {price}?"],
	"counter": ["How about {price}?"], "accept": ["Deal!"], "insult": ["No, thank you."], "walk": ["Maybe another time."],
	"nothing": ["Nothing for me today."], "not_the_one": ["Not quite right — {why}."],
	"set_offer": ["{The_set}, complete? I'll give you {price} for the lot."],
	"request": ["Could you keep an eye out for {an_item} for me? {cond_s} I'd pay {reward} if it turns up by {day}."],
	"request_yes": ["Wonderful. I knew I could count on you."],
	"request_no": ["Fair enough. If you come across one, though..."],
	"request_check": ["So... any luck finding {the_item}?"],
	"request_done": ["You found it! Oh, that's wonderful. Here — every penny, and then some."],
	"request_wait": ["Well, there's still time. I don't need it till {day}."],
	"request_remind": ["Still hoping you'll turn up {the_item} for me."],
	"set_done": ["Together at last. You've no idea how long I've looked."],
	"set_wait": ["I understand. Do think about it."],
	"new_regular": ["You know, I think this is my new favourite booth. I'll be back."],
	"stale_seen": ["Still got {the_item}, I see.", "Ah, {the_item}. We're old friends by now.",
		"{The_item}'s still here? I'd have thought somebody snapped it up."],
	"new_seen": ["Oh, {the_item} is new since I was in!", "New arrivals! I don't remember {the_item}.",
		"Something new. {The_item} wasn't here last time, was it?"],
}

## Ensures and returns GameState.customers[cid] with the shared shape.
## True if `cid` is one of your regulars. Reads without cstate(), so a browser who only looks (a
## walk-in above all) doesn't get a customer record made for them.
static func is_regular(cid: String) -> bool:
	if is_walkin(cid):
		return false
	var st = GameState.customers.get(cid, null)
	return typeof(st) == TYPE_DICTIONARY and bool(st.get("regular", false))

static func cstate(cid: String) -> Dictionary:
	if is_walkin(cid):
		var k := "%s@%d" % [cid, GameState.day]
		if not _walkin_state.has(k):
			_walkin_state[k] = {"purchases": 0, "visits": 0, "regular": false, "request": null, "bought": []}
		return _walkin_state[k]
	var st = GameState.customers.get(cid, null)
	if typeof(st) != TYPE_DICTIONARY:
		st = {}
		GameState.customers[cid] = st
	for k in ["purchases", "visits"]:
		if not st.has(k):
			st[k] = 0
	if not st.has("regular"):
		st["regular"] = false
	if not st.has("request"):
		st["request"] = null
	if not st.has("bought"):
		st["bought"] = []
	return st

static func has_trait(cid: String, t: String) -> bool:
	return (cdef(cid).get("traits", []) as Array).has(t)

static func regular_threshold() -> int:
	return 2 if GameState.has_perk("people_person") else 3

## Traits are revealed after the first visit (immediately with the people_person perk).
static func traits_known(cid: String) -> bool:
	return GameState.has_perk("people_person") or int(cstate(cid).visits) >= 2 or int(cstate(cid).purchases) >= 1

# =============================================================================================
# Slots
# =============================================================================================
static func capacity() -> int:
	return clampi(int(GameState.booth_size) + CAPACITY_BONUS, 1, MAX_SLOTS)

static func row_of(i: int) -> String:
	if i < 0 or i >= SLOTS.size():
		return "?"
	return str(SLOTS[i].kind)

## A slot's footprint in booth (screen) coordinates.
static func slot_rect(i: int) -> Rect2:
	var s: Dictionary = SLOTS[i]
	return Rect2(float(s.x) - float(s.w) * 0.5, float(s.y) - float(s.h), float(s.w), float(s.h))

static func ensure_booth() -> void:
	var n := capacity()
	if GameState.booth.size() < n:
		var old := GameState.booth.size()
		GameState.booth.resize(n)
		for i in range(old, n):
			GameState.booth[i] = ""
	# an older, longer slot list (saves from before the footprint layout): re-home the overflow
	var spill: Array = []
	if GameState.booth.size() > SLOTS.size():
		for i in range(SLOTS.size(), GameState.booth.size()):
			if GameState.booth[i] != null and str(GameState.booth[i]) != "":
				spill.append(str(GameState.booth[i]))
		GameState.booth.resize(SLOTS.size())
	for u in spill:
		var it: Dictionary = GameState.get_item(u)
		if it.is_empty():
			continue
		var j := best_free_slot(it)
		if j >= 0:
			GameState.booth[j] = u
	for i in GameState.booth.size():
		if GameState.booth[i] == null:
			GameState.booth[i] = ""
		elif str(GameState.booth[i]) != "" and GameState.get_item(str(GameState.booth[i])).is_empty():
			GameState.booth[i] = ""
	ST.heal()

static func slot_accepts(i: int, inst: Dictionary) -> bool:
	if i < 0 or i >= SLOTS.size() or inst.is_empty():
		return false
	var def: Dictionary = ItemDB.get_def(str(inst.get("id", "")))
	var size := str(def.get("size", "m"))
	match str(SLOTS[i].kind):
		"table":
			return true
		"shelf_mid", "shelf_top":
			return size != "l"
		"peg":
			return size != "l" and HANG_CATS.has(str(def.get("category", "")))
	return false

static func slot_reason(i: int, inst: Dictionary) -> String:
	var def: Dictionary = ItemDB.get_def(str(inst.get("id", "")))
	if str(def.get("size", "m")) == "l":
		return "Too big for a shelf — put it on the display table."
	if str(SLOTS[i].kind) == "peg":
		return "Only things that hang go on the pegboard (clothing, jewelry, art, signs, paper)."
	return ""

## True if this piece can go on top of what's on the spot (stacks.gd): they belong together, and the spot
## holds them. Nothing stacks on a peg hook.
static func can_stack(i: int, inst: Dictionary) -> bool:
	return i >= 0 and i < SLOTS.size() and str(SLOTS[i].kind) != "peg" and slot_accepts(i, inst) and ST.can_join(i, inst)

## A spot already showing something this piece stacks with, for "Fill the shelves" once the open spots run
## out: only stacks sold one at a time (a lot you've put together stays as you made it). -1 if there's none.
static func stack_slot(inst: Dictionary) -> int:
	if not ST.stackable(str(inst.get("id", ""))):
		return -1
	for i in mini(GameState.booth.size(), SLOTS.size()):
		if can_stack(i, inst) and not bool(ST.at(i).get("whole", false)):
			return i
	return -1

## The free, open spot that suits a piece best: things that hang go on the peg hooks, big pieces on
## the table's front row, set pieces next to their siblings on the same row. -1 if nothing fits.
static func best_free_slot(inst: Dictionary) -> int:
	var def: Dictionary = ItemDB.get_def(str(inst.get("id", "")))
	var size := str(def.get("size", "m"))
	# (what stacks is better off on a shelf, where more can go on top of it)
	var hang := HANG_CATS.has(str(def.get("category", ""))) and size != "l" and not ST.stackable(str(inst.get("id", "")))
	var sid := str(def.get("set_id", ""))
	var best := -1
	var bs := -1e9
	for i in mini(GameState.booth.size(), SLOTS.size()):
		if str(GameState.booth[i]) != "" or not slot_accepts(i, inst):
			continue
		var k := str(SLOTS[i].kind)
		var sc := -float(i) * 0.01
		if hang and k == "peg":
			sc += 5.0
		if size == "l":
			sc += 5.0 if k == "table" else 2.0
		elif size == "m" and k == "shelf_mid":
			sc += 1.0
		elif size == "s" and (k == "shelf_top" or k == "shelf_mid"):
			sc += 1.0
		if sid != "" and sid != "null":
			for j in mini(GameState.booth.size(), SLOTS.size()):
				var u := str(GameState.booth[j])
				if u == "" or row_of(j) != row_of(i):
					continue
				var o: Dictionary = GameState.get_item(u)
				if o.is_empty() or str(ItemDB.get_def(str(o.id)).get("set_id", "")) != sid:
					continue
				sc += 2.0
				if absf(float(SLOTS[j].x) - float(SLOTS[i].x)) < 180.0:
					sc += 2.0
		if sc > bs:
			bs = sc
			best = i
	return best

## What shoppers see: one piece a spot (a stack counts as its face; see shown_uids for everything).
static func booth_uids() -> Array:
	return _forsale(GameState.booth)

## Every piece on the shelves, the ones under a stack's face too: for what's out (sets, shelf days, what Dot
## may touch), not for what a shopper picks up.
static func shown_uids() -> Array:
	if ST.all().is_empty():
		return booth_uids()
	var l: Array = []
	for i in GameState.booth.size():
		var on := ST.uids_at(i)
		on.reverse()
		l.append_array(on)
	return _forsale(l)

static func _forsale(uids: Array) -> Array:
	var out: Array = []
	for u in uids:
		if u == null or str(u) == "":
			continue
		var it: Dictionary = GameState.get_item(str(u))
		# rw14: a piece set aside as a gift is never on sale, even if a stale slot still names it (rw15: nor a
		# friend's object held for their chapter)
		if not it.is_empty() and not GameState.is_set_aside(it) and not GameState.is_chapter_held(it):
			out.append(str(u))
	return out

static func slot_of(uid: String) -> int:
	for i in GameState.booth.size():
		if str(GameState.booth[i]) == uid:
			return i
	return int(ST.of(uid).get("slot", -1)) if uid != "" else -1

static func is_listed(uid: String) -> bool:
	for l in GameState.listings:
		if str(l.get("uid", "")) == uid and not bool(l.get("sold", false)) and not bool(l.get("closed", false)):
			return true
	return false

static func on_bench(uid: String) -> bool:
	return GameState.is_on_bench(uid)

# =============================================================================================
# Prices the PLAYER can see
# =============================================================================================
## What you believe a piece is worth: the appraisal midpoint, otherwise the notebook guide range
## adjusted for visible condition & grime. {value, src:"appraised"|"guide", low, high}
static func known_value(inst: Dictionary) -> Dictionary:
	var id := str(inst.get("id", ""))
	if bool(inst.get("appraised", false)) and int(inst.get("est_high", 0)) > 0:
		var lo := int(inst.get("est_low", 0))
		var hi := int(inst.get("est_high", 0))
		return {"value": nice((lo + hi) * 0.5), "src": "appraised", "low": lo, "high": hi}
	var g: Vector2i = ItemDB.guide_range(id)
	var mid := (g.x + g.y) * 0.5 / 0.925
	mid *= ItemDB.condition_factor(float(inst.get("condition", 100))) / ItemDB.condition_factor(80.0)
	mid *= ItemDB.dirt_factor(float(inst.get("dirt", 0)))
	var v := nice(mid * 0.9)
	return {"value": maxi(1, v), "src": "guide", "low": nice(v * 0.6), "high": nice(v * 1.45)}

static func nice(v: float) -> int:
	if v < 20.0:
		return maxi(1, int(round(v)))
	if v < 200.0:
		return int(round(v / 5.0) * 5.0)
	return int(round(v / 10.0) * 10.0)

static func step_for(v: int) -> int:
	if v < 40:
		return 1
	if v < 200:
		return 5
	if v < 1000:
		return 10
	return 25

## The tag on what a shopper would be buying: the piece's own, or the lot's for the face of a stack sold only
## as a set.
static func ask_of(inst: Dictionary) -> int:
	var b := bundle(inst)
	return bundle_ask(b) if not b.is_empty() else piece_ask(inst)

static func piece_ask(inst: Dictionary) -> int:
	var a := int(inst.get("ask_price", 0))
	if a <= 0:
		a = default_ask(inst)
	return a

# ---- stacks sold as a lot (stacks.gd `whole`): everything a shopper, Dot or the haggle asks of one piece,
# ---- asked of the whole stack instead when the piece is that stack's face
## The pieces that go together when this one sells, bottom to top; [] for a piece that sells on its own.
static func bundle(inst: Dictionary) -> Array:
	var uids := ST.lot(str(inst.get("uid", "")))
	return uids.map(func(u): return GameState.get_item(str(u)))

## What being together adds: a complete set's multiplier, a part of one's smaller premium (the same as a
## customer's part-set offer), nothing for several of the same thing.
static func bundle_factor(insts: Array) -> float:
	var ids := {}
	var sid := str(ItemDB.get_def(str(insts[0].get("id", ""))).get("set_id", ""))
	for it in insts:
		if bool(it.get("repro_known", false)) or str(ItemDB.get_def(str(it.id)).get("set_id", "")) != sid:
			return 1.0
		ids[str(it.id)] = true
	var sd: Dictionary = ItemDB.get_set(sid)
	var of := (sd.get("pieces", []) as Array).size()
	if sid == "" or ids.size() < 2 or of < 2:
		return 1.0
	var m := float(sd.get("multiplier", 1.5))
	return m if ids.size() >= of else 1.0 + (m - 1.0) * PART_SET * float(ids.size() - 1) / float(of - 1)

const PART_SET := 0.35

## The lot's tag: the one you set, or what the pieces' tags come to with what being together adds.
static func bundle_ask(insts: Array) -> int:
	var st := ST.of(str(insts[0].uid))
	return int(st.ask) if int(st.get("ask", 0)) > 0 else bundle_auto_ask(insts)

static func bundle_auto_ask(insts: Array) -> int:
	var t := 0
	for it in insts:
		t += piece_ask(it)
	return maxi(1, nice(float(t) * bundle_factor(insts)))

## Sets the tag shoppers see for a piece: its own, or its lot's.
static func set_ask(inst: Dictionary, price: int) -> void:
	if bundle(inst).is_empty():
		inst["ask_price"] = price
	else:
		ST.of(str(inst.uid))["ask"] = price

## What buyers will pay this week for what a shopper would be buying.
static func street_of(inst: Dictionary) -> int:
	var b := bundle(inst)
	if b.is_empty():
		return ItemDB.street_value(inst)
	var t := 0
	for it in b:
		t += ItemDB.street_value(it)
	return maxi(1, nice(float(t) * bundle_factor(b)))

static func paid_of(inst: Dictionary) -> int:
	var b := bundle(inst)
	if b.is_empty():
		return int(inst.get("paid", 0))
	var t := 0
	for it in b:
		t += int(it.get("paid", 0))
	return t

## known_value for a whole lot: the sum of what you know, with what being together adds.
static func bundle_known(insts: Array) -> Dictionary:
	var t := {"value": 0.0, "low": 0.0, "high": 0.0}
	var src := "appraised"
	for it in insts:
		var kv := known_value(it)
		for k in t:
			t[k] += float(kv[k])
		if str(kv.src) != "appraised":
			src = "guide"
	var f := bundle_factor(insts)
	return {"value": nice(t.value * f), "low": nice(t.low * f), "high": nice(t.high * f), "src": src}

## Shares a price out over the pieces it was paid for, by what each is worth (they always add up).
static func split_price(insts: Array, price: int) -> Array:
	var tot := 0.0
	for it in insts:
		tot += float(ItemDB.market_value(it))
	var out: Array = []
	var left := price
	for k in insts.size():
		var share := left if k == insts.size() - 1 else mini(left, int(round(float(ItemDB.market_value(insts[k])) / maxf(1.0, tot) * price)))
		out.append(share)
		left -= share
	return out

## Never tag a piece below cost by default: what you paid plus this margin. (You can still tag lower by hand.)
const COST_MARGIN := 1.3

## The lowest tag that still makes money on a piece (0 if you paid nothing for it).
static func cost_floor(inst: Dictionary) -> int:
	return _floor_for(int(inst.get("paid", 0)))

## The same for what a shopper would be buying (a lot's floor is on everything you paid for it).
static func floor_of(inst: Dictionary) -> int:
	return _floor_for(paid_of(inst))

static func _floor_for(paid: int) -> int:
	if paid <= 0:
		return 0
	return maxi(paid + 1, nice(float(paid) * COST_MARGIN))

## The tag a piece gets when it's put out without one (Fill the shelves, drag from the stockroom):
## what you think it's worth, moved with this week's market trend (rw4), but never less than cost plus
## a margin.
static func default_ask(inst: Dictionary) -> int:
	var kv := int(known_value(inst).value)
	var f := ItemDB.trend_factor(inst)
	if not is_equal_approx(f, 1.0):
		kv = maxi(1, nice(float(kv) * f))
	return maxi(kv, cost_floor(inst))

## Gives an untagged piece its auto tag (default_ask) and marks the tag as the market's
## (`tag_auto`), so Monday's re-tag (scenes/booth/retag.gd) can move it with the week's trend. A tag
## you set by hand drops the mark and is left alone. Does nothing to a piece that already has a tag.
static func auto_tag(inst: Dictionary) -> void:
	if int(inst.get("ask_price", 0)) > 0:
		return
	inst["ask_price"] = default_ask(inst)
	inst["tag_auto"] = true

## Notebook hint for the price sheet: {low, high, n, last_booth}
static func seen_hint(id: String) -> Dictionary:
	var r: Vector2i = ItemDB.price_range(id)
	var n: int = (GameState.notebook.get(id, {}).get("seen_prices", []) as Array).size()
	var last := 0
	for o in ItemDB.price_log(id):
		if str(o.get("where", "")) == "booth":
			last = int(o.p)
	return {"low": r.x, "high": r.y, "n": n, "last_booth": last}

# =============================================================================================
# Booth appeal
# =============================================================================================
## {score 0..100, parts:{stocked, clean, condition, variety, sets, fairness} each 0..1, tips:[String]}
static func appeal() -> Dictionary:
	var uids := booth_uids()
	var n := uids.size()
	var parts := {"stocked": 0.0, "clean": 0.0, "condition": 0.0, "variety": 0.0, "sets": 0.0, "fairness": 0.0}
	var tips: Array = []
	var slots := maxi(1, capacity())
	parts.stocked = clampf(float(n) / float(slots), 0.0, 1.0)
	if n == 0:
		return {"score": 0, "parts": parts, "tips": ["Your shelves are empty — drag pieces from the stockroom onto them."], "n": 0,
			"fresh": {"n": 0, "fresh": 0, "stale": 0, "fresh_uids": [], "stale_uids": [], "bonus": 0, "penalty": 0}}
	var cats := {}
	var clean := 0.0
	var cond := 0.0
	var fair := 0.0
	var worst_dirty := ""
	var worst_price := ""
	var wd := -1.0
	var wp := 0.0
	for u in uids:
		var it: Dictionary = GameState.get_item(u)
		var def: Dictionary = ItemDB.get_def(str(it.id))
		cats[str(def.get("category", ""))] = true
		var dv := float(it.get("dirt", 0))
		clean += 1.0 - dv / 100.0
		cond += float(it.get("condition", 100)) / 100.0
		if dv > wd:
			wd = dv
			worst_dirty = str(def.get("name", ""))
		# rw4: a fair tag is fair by this week's market (a hot piece can carry a higher tag)
		var mv := float(maxi(1, street_of(it)))
		var r := float(ask_of(it)) / mv
		var f := 1.0 if r <= 1.12 else clampf(1.0 - (r - 1.12) / 0.9, 0.0, 1.0)
		fair += f
		if r > wp:
			wp = r
			worst_price = str(def.get("name", ""))
	parts.clean = clean / n
	parts.condition = cond / n
	parts.fairness = fair / n
	parts.variety = clampf(float(cats.size()) / float(mini(n, 5)), 0.0, 1.0) if n > 1 else 0.5
	# sets: pieces of the same set displayed side by side on the same shelf row
	var by_set := {}
	for i in GameState.booth.size():
		# (a stack brings each different piece in it, once)
		var kinds := {}
		for u in ST.uids_at(i):
			kinds[str(GameState.get_item(str(u)).get("id", ""))] = true
		for id in kinds:
			var sid := str(ItemDB.get_def(str(id)).get("set_id", ""))
			if sid == "" or sid == "null":
				continue
			if not by_set.has(sid):
				by_set[sid] = []
			by_set[sid].append(i)
	var set_pieces := 0
	var grouped := 0
	for sid in by_set:
		var idx: Array = by_set[sid]
		if idx.size() < 2:
			continue
		set_pieces += idx.size()
		var rows := {}
		for i in idx:
			rows[row_of(i)] = int(rows.get(row_of(i), 0)) + 1
		var best := 0
		for k in rows:
			best = maxi(best, int(rows[k]))
		grouped += best
	if set_pieces > 0:
		parts.sets = float(grouped) / float(set_pieces)
	else:
		parts.sets = 0.4
	var score: float = 100.0 * (0.17 * parts.stocked + 0.19 * parts.clean + 0.19 * parts.condition + 0.15 * parts.variety
		+ 0.1 * parts.sets + 0.2 * parts.fairness)
	# office decor / perks that dress the booth (travel poster, gramophone...): flat appeal points
	var deco := GameState.bonus("booth_appeal")
	if deco > 0.0:
		score = minf(100.0, score + deco)
	# rw3: new arrivals give the booth a lift, stock that's sat a week or more drags it down
	var fr: Dictionary = stock_age().summary()
	score = clampf(score + float(fr.bonus) - float(fr.penalty), 0.0, 100.0)
	if parts.stocked < 0.6:
		tips.append("Fill more of your shelves — a full booth draws people in.")
	if parts.clean < 0.7 and worst_dirty != "":
		tips.append("The %s could use a clean in the workshop." % worst_dirty)
	if parts.fairness < 0.8 and worst_price != "":
		tips.append("The %s looks overpriced — folks notice." % worst_price)
	if parts.variety < 0.6:
		tips.append("Mix in a few different kinds of things.")
	if set_pieces > 0 and parts.sets < 0.99:
		tips.append("Put matching set pieces side by side on one shelf.")
	if parts.condition < 0.6:
		tips.append("Damaged pieces drag the display down — repair the worst.")
	if int(fr.stale) > 0:
		var one := int(fr.stale) == 1
		var who := ("The %s has" % str(ItemDB.get_def(str(GameState.get_item(str(fr.stale_uids[0])).get("id", ""))).get("name", "piece"))) if one else ("%d pieces have" % int(fr.stale))
		var pr := "it" if one else "them"
		tips.append("%s sat a week or more. Mark %s down, list %s, or rest %s a few days." % [who, pr, pr, pr])
	elif int(fr.fresh) == 0 and n >= 4:
		tips.append("Nothing new on the shelves lately. A few new arrivals get people talking.")
	return {"score": int(round(score)), "parts": parts, "tips": tips, "n": n, "fresh": fr}

## rw3: fresh and stale stock (stock_age.gd), loaded lazily (it preloads this script).
static var _sa_script: GDScript
static func stock_age() -> GDScript:
	if _sa_script == null:
		_sa_script = load("res://scenes/booth/stock_age.gd")
	return _sa_script

static func appeal_word(score: int) -> String:
	if score >= 85:
		return "Stunning"
	if score >= 70:
		return "Inviting"
	if score >= 55:
		return "Pleasant"
	if score >= 35:
		return "Plain"
	if score > 0:
		return "Sparse"
	return "Empty"

# =============================================================================================
# What a customer thinks of a piece
# =============================================================================================
## The One check: "" if it's right, else the reason it isn't.
static func the_one_problem(cid: String, inst: Dictionary) -> String:
	var want: Dictionary = cdef(cid).get("want", {})
	if want.is_empty():
		return ""
	if not (want.get("ids", []) as Array).has(str(inst.get("id", ""))):
		return "not what I collect"
	if int(inst.get("condition", 100)) < int(want.get("min_condition", 85)):
		return "it's been knocked about"
	if int(inst.get("dirt", 0)) > int(want.get("max_dirt", 12)):
		return "it needs a proper clean"
	return ""

static func is_want(cid: String, inst: Dictionary) -> bool:
	return (cdef(cid).get("want", {}).get("ids", []) as Array).has(str(inst.get("id", "")))

static func remembers(cid: String, inst: Dictionary) -> bool:
	var mem: Dictionary = cdef(cid).get("memories", {})
	if mem.is_empty():
		return false
	if (mem.get("ids", []) as Array).has(str(inst.get("id", ""))):
		return true
	var cat := str(ItemDB.get_def(str(inst.get("id", ""))).get("category", ""))
	return (mem.get("categories", []) as Array).has(cat) and int(abs(str(inst.get("uid", "")).hash())) % 3 == 0

static func collects_piece(cid: String, inst: Dictionary) -> bool:
	var sid := str(ItemDB.get_def(str(inst.get("id", ""))).get("set_id", ""))
	return sid != "" and (cdef(cid).get("collects", []) as Array).has(sid)

static func style_matches(cid: String, inst: Dictionary) -> int:
	var likes: Array = styles_for(cid)
	var n := 0
	for s in ItemDB.styles_of(str(inst.get("id", ""))):
		if likes.has(s):
			n += 1
	return n

## Hidden reservation price + how interested they are. {max:int, interest:float, notes:[String]}
static func valuation(cid: String, inst: Dictionary, appeal_score: int) -> Dictionary:
	var d := cdef(cid)
	var def: Dictionary = ItemDB.get_def(str(inst.get("id", "")))
	# rw4: what people pay follows this week's market (the Gazette's hot and cold categories)
	# (the face of a stack sold as a lot stands for the lot)
	var lot := bundle(inst)
	var together := bundle_factor(lot) if not lot.is_empty() else 1.0
	var mv := float(maxi(1, street_of(inst)))
	var v := mv
	var interest := 0.35
	var notes: Array = []
	var favs: Array = d.get("favourites", [])
	var traits: Array = d.get("traits", [])
	if favs.has(str(def.get("category", ""))):
		v *= 1.15
		interest += 1.0
		notes.append("fav")
		# collectors pay properly for the things they collect (with the set-piece premium below,
		# a collector's own set can fetch close to double)
		if traits.has("collector"):
			v *= 1.3
			notes.append("collector_fav")
	# style taste (#33): each matching style nudges the price up and draws the eye
	var liked := style_matches(cid, inst)
	if liked > 0:
		v *= 1.0 + 0.06 * float(mini(liked, 2))
		interest += 0.55 * float(mini(liked, 2))
		notes.append("style")
	if traits.has("the_one"):
		if is_want(cid, inst):
			if the_one_problem(cid, inst) == "":
				v *= 1.35
				interest += 2.5
				notes.append("the_one")
			else:
				v *= 0.3
				interest += 0.6
				notes.append("not_the_one")
		else:
			v *= 0.75
			interest *= 0.5
	if traits.has("collector") and collects_piece(cid, inst):
		# (a lot that's a set, or part of one, already carries that premium in its worth)
		v *= 1.5 / clampf(together, 1.0, 1.5)
		interest += 1.4
		notes.append("set_piece")
	if traits.has("nostalgic"):
		if remembers(cid, inst):
			v *= 1.3
			interest += 1.6
			notes.append("memory")
		else:
			v *= 0.85
	if traits.has("bargain_hunter"):
		v *= 0.82
		if float(ask_of(inst)) <= mv * 0.8:
			interest += 1.5
			notes.append("bargain")
	if traits.has("impulse"):
		v *= 1.08
		interest += 0.4
	if traits.has("decorator"):
		v *= 0.8 + 0.45 * float(appeal_score) / 100.0
		interest += 0.6 * float(appeal_score) / 100.0
	if traits.has("haggler"):
		v *= 0.97
	if GameState.has_perk("silver_tongue"):
		v *= 1.08
	if is_regular(cid):
		v *= 1.06
	# a booth with a name: as your reputation grows, people trust your tags (up to +REP_PRICE at 100: +20%)
	v *= 1.0 + REP_PRICE * clampf(float(GameState.reputation) / 100.0, 0.0, 1.0)
	var affinity := int(GameState.relationships.get(cid, 0))
	v *= 1.0 + clampf(affinity * 0.01, -0.08, 0.08)
	if traits.has("knows_worth"):
		v = minf(v, mv * 1.10)
	# rw19 r2: a piece with its papers (the Historical Society's research) catches the eye: the note on the tag
	var hd: Variant = inst.get("hs_doc", null)
	if hd is Dictionary and not bool((hd as Dictionary).get("copy", false)):
		interest += float(_hs().PAPERS_EYE)
		notes.append("papers")
	# grime & damage put people off a little beyond the value maths
	interest *= 1.0 - 0.3 * float(inst.get("dirt", 0)) / 100.0
	var budget := float(d.get("budget_max", 200))
	# people stretch for a whole set (collector_set_offer stretches further: they came for it)
	if together >= 1.5:
		budget *= 2.0
	v = minf(v, budget)
	return {"max": maxi(1, int(round(v))), "interest": interest, "notes": notes, "market": int(mv)}

## rw6: what a booth with a name adds to what people will pay, at reputation 100 (was 0.25: with the
## name maxed by mid-season it made every late sale a quarter dearer for nothing new).
const REP_PRICE := 0.2

## rw6: the share of browsers who'd pick something up from a full, fresh, well-priced booth who actually do (the rest
## are only looking). The demand side of the economy: with a mix of venues you can buy more than two
## rush shifts sell, so the hours you spend selling (and Dot's) are what's scarce.
const BROWSE_KEEP := 0.7

## rw6: the town only buys so much. Each purchase from your booth (yours or Dot's) in the last
## SATED_DAYS days makes a named customer this much less likely to pick anything up today. Walk-ins are
## new faces every day. This is what keeps a flood of stock from selling twice as fast as a full booth:
## past a point, more pieces don't make more buyers.
const SATED_DAYS := 3
const SATED_KEEP := 0.55
## rw6 round 2: a regular is only half as sated (each recent purchase costs half as much of the chance):
## they come by more often (drawn 1.7x) and are the people friendships grow from, so they shouldn't be
## the ones who feel the town's limit most.
const SATED_KEEP_REGULAR := 0.775

static func recent_buys(cid: String, d: int = -1) -> int:
	if d < 0:
		d = GameState.day
	if is_walkin(cid) or not GameState.customers.has(cid):
		return 0
	var n := 0
	for b in cstate(cid).get("bought", []):
		if b is Dictionary and int(b.get("day", -99)) > d - SATED_DAYS and int(b.get("day", -99)) <= d and not bool(b.get("with", false)):
			n += 1
	return n

static func sated_keep(cid: String) -> float:
	return pow(SATED_KEEP_REGULAR if is_regular(cid) else SATED_KEEP, float(recent_buys(cid)))

## rw6 round 2: what a recently-sated customer says when nothing tempts them ("" if they haven't bought
## from you in the last SATED_DAYS days): the piece they got and when.
static func sated_line(cid: String, d: int = -1) -> String:
	if d < 0:
		d = GameState.day
	if recent_buys(cid, d) <= 0:
		return ""
	var last: Dictionary = {}
	for b in cstate(cid).get("bought", []):
		if b is Dictionary and int(b.get("day", -99)) > d - SATED_DAYS and int(b.get("day", -99)) <= d:
			if last.is_empty() or int(b.day) >= int(last.day):
				last = b
	var words := item_words(str(last.get("id", "")))
	var what: String = str(words.get("the_item", "the piece"))
	var bd := int(last.get("day", d))
	var when := "this morning" if bd == d else ("yesterday" if bd == d - 1 else "on " + Palette.weekday(bd))
	var opts := ["Still enjoying %s I got %s. Just looking today." % [what, when],
		"I'm still finding a spot for %s from %s. Nothing more just yet!" % [what, when],
		"Just saying hello. %s from %s is already the talk of my kitchen." % [str(words.get("The_item", what)), when]]
	return opts[absi(("%s%d" % [cid, d]).hash()) % opts.size()]

## Which booth piece a customer picks up (uid) or "" if nothing appeals. Weighted by interest
## and by how the tag compares to what they'd pay.
static func pick_item(cid: String, rng: RandomNumberGenerator, appeal_score: int, exclude: Array = []) -> String:
	var best: Array = []
	var total := 0.0
	var regular := is_regular(cid)
	# rw18 round 2: the piece a regular's waiting for you to find them isn't for them to pick off a shelf
	var wh := RG.withheld(cid)
	for u in booth_uids():
		if exclude.has(u):
			continue
		var it: Dictionary = GameState.get_item(u)
		if on_show(it) or (wh != "" and str(it.get("id", "")) == wh):
			continue
		# rw21 r2: a masterwork still in pieces is nobody's to pick (autoload/riverbank.gd in_pieces)
		if GameState.not_for_sale(it):
			continue
		# a lot with something in it that's spoken for waits too
		if bundle(it).any(func(p): return on_show(p) or exclude.has(str(p.uid)) or (wh != "" and str(p.id) == wh)):
			continue
		var val := valuation(cid, it, appeal_score)
		var ask := float(ask_of(it))
		# rw3: a new arrival catches the eye (a regular's most of all); a stale piece gets passed over
		var w: float = val.interest * float(stock_age().eye(it, regular))
		# rw4: this week's hot category draws the eye; the cold one gets passed over a little
		w *= ItemDB.trend_factor(it, "eye")
		var ratio := ask / float(maxi(1, val.max))
		if ratio > 1.9:
			w *= 0.15
		elif ratio > 1.3:
			w *= 0.5
		elif ratio < 0.9:
			w *= 1.3
		if ask > float(cdef(cid).get("budget_max", 200)) * 1.6:
			w *= 0.05
		if w <= 0.05:
			continue
		best.append([u, w])
		total += w
	if best.is_empty():
		return ""
	# a low-appeal booth sometimes loses people before they pick anything up
	var keep := 0.55 + 0.45 * clampf(total / 2.0, 0.0, 1.0)
	keep *= 0.75 + 0.25 * float(appeal_score) / 100.0
	# rw3: a booth where much of the stock has sat a week or more feels picked over: people leave
	# without picking anything up (on top of the stale pieces being passed over one by one)
	keep *= float(stock_age().keep_factor())
	# rw6: plenty of people only browse; and someone who's bought from you in the last few days has
	# spent their treat money for now (strangers off the street are always new)
	keep *= BROWSE_KEEP * sated_keep(cid)
	if rng.randf() > keep:
		return ""
	var r := rng.randf() * total
	for b in best:
		r -= float(b[1])
		if r <= 0.0:
			return str(b[0])
	return str(best[-1][0])

# =============================================================================================
# Foot traffic (rw1): busy and quiet hours, and a town that only has so many browsers a day.
# The one place the mall's crowd curve lives: the booth shift, the hub planner's chart and
# (step 2) Dot minding the booth all read it from here.
# =============================================================================================
## Relative foot traffic through the mall for each hour of the day (index = hour, 1.0 = an ordinary
## hour). Weekdays: lunch (11-2) and after-work (5-7) rushes, slow mornings and mid-afternoons, a
## quiet last hour. Weekends: busier all day, one long midday swell.
const TRAFFIC_WEEKDAY := [0, 0, 0, 0, 0, 0, 0.25, 0.3, 0.4, 0.55, 0.8, 1.45, 1.8, 1.55, 0.7, 0.5, 0.6, 1.45, 1.75, 1.0, 0.45, 0, 0, 0]
const TRAFFIC_WEEKEND := [0, 0, 0, 0, 0, 0, 0.3, 0.4, 0.6, 0.95, 1.4, 1.75, 2.0, 1.9, 1.5, 1.15, 1.1, 1.4, 1.5, 1.05, 0.5, 0, 0, 0]
## Rush labels for the planner chart: [first hour, last hour, text].
const RUSHES_WEEKDAY := [[11, 13, "Lunch rush"], [17, 18, "After work"]]
const RUSHES_WEEKEND := [[11, 14, "Weekend crowd"]]
## How the day's browsers get used up (rw1). The town has a pool of browsers each day, measured in
## traffic-hours (an ordinary hour = 1). Every hour your booth is open draws from what's left of it,
## so a long stretch of selling meets more and more people who've already been round. The pool
## refills between shifts as new people come into town (the lunch crowd isn't the after-work crowd).
## Weekends bring a bigger pool, so a busy Saturday isn't used up any faster than a Tuesday.
const POOL_HOURS := 4.5
const WEEKEND_POOL := 1.4
## Hours for the crowd to mostly refill after a shift (time constant: ~63% back after this long).
const REFILL_HOURS := 2.0
## The booth's own pull grows with appeal and reputation, but past this many browsers a shift word
## of mouth flattens out (each extra counts REACH_SLOPE), so the hour and the weekday still matter
## late in the game. A shift never brings more than MAX_VISITORS.
const REACH_KNEE := 5.0
const REACH_SLOPE := 0.3
const MAX_VISITORS := 16
## A visitor already seen today is this much less likely to wander back in.
const SEEN_TODAY_W := 0.3

static func is_weekend(d: int) -> bool:
	return Palette.weekday_short(d) in ["Sat", "Sun"]

## Traffic for each hour of day `d` (index = hour).
static func traffic_curve(d: int) -> Array:
	return TRAFFIC_WEEKEND if is_weekend(d) else TRAFFIC_WEEKDAY

static func traffic_rushes(d: int) -> Array:
	return RUSHES_WEEKEND if is_weekend(d) else RUSHES_WEEKDAY

## Traffic at minute-of-day `m` on day `d` (step per hour).
static func traffic_at(d: int, m: int) -> float:
	var c := traffic_curve(d)
	return float(c[clampi(m / 60, 0, 23)])

## Average traffic over [start, end) minutes on day `d` (time-weighted). 0 for an empty window.
static func window_traffic(d: int, start: int, end: int) -> float:
	if end <= start:
		return 0.0
	var c := traffic_curve(d)
	var tot := 0.0
	var m := start
	while m < end:
		var nxt := mini(end, (m / 60 + 1) * 60)
		tot += float(c[clampi(m / 60, 0, 23)]) * float(nxt - m)
		m = nxt
	return tot / float(end - start)

## Traffic-hours in [start, end): how much of the town walks past in that stretch.
static func window_hours(d: int, start: int, end: int) -> float:
	return window_traffic(d, start, end) * float(maxi(0, end - start)) / 60.0

## Size of day `d`'s browser pool, in traffic-hours.
static func pool_size(d: int) -> float:
	return POOL_HOURS * (WEEKEND_POOL if is_weekend(d) else 1.0)

## Today's draw so far: {day, left (share of the pool left when the last shift closed), last_end
## (minute), shifts, worked ([[start, end], ...]), seen (cids)}. A stale day reads as a fresh one.
static func traffic_today(d: int = -1) -> Dictionary:
	if d < 0:
		d = GameState.day
	var ft: Dictionary = GameState.foot_traffic
	if int(ft.get("day", -1)) != d:
		return {"day": d, "left": 1.0, "last_end": 0, "shifts": 0, "worked": [], "seen": []}
	if not ft.has("left"):
		# a save from before the pool model kept traffic-hours "used"
		ft["left"] = exp(-float(ft.get("used", 0.0)) / pool_size(d))
	return ft

## Share of day `d`'s browsers still about at minute `at` (default: now): 1.0 on a fresh morning,
## lower after a shift, creeping back up as new people come into town.
static func crowd_left(d: int = -1, at: int = -1) -> float:
	if d < 0:
		d = GameState.day
	if at < 0:
		at = GameState.minute
	var t := traffic_today(d)
	var left := clampf(float(t.get("left", 1.0)), 0.0, 1.0)
	if int(t.get("shifts", 0)) == 0:
		return 1.0
	var gap := float(maxi(0, at - int(t.get("last_end", at)))) / 60.0
	return 1.0 - (1.0 - left) * exp(-gap / REFILL_HOURS)

## Browsers drawn by selling [start, end) on day `d`, in traffic-hours, from the crowd left then.
## Inside a shift the crowd thins too: pool * left * (1 - e^(-hours/pool)).
static func crowd_draw(d: int, start: int, end: int) -> float:
	var p := pool_size(d)
	return p * crowd_left(d, start) * (1.0 - exp(-window_hours(d, start, end) / p))

## Books a stretch of selling [start, end) on day `d` against the day's crowd, plus who came in.
## The booth books the minutes actually worked and the people who actually came, at closing.
static func record_shift(d: int, start: int, end: int, cids: Array) -> void:
	end = maxi(end, start)
	var t := traffic_today(d).duplicate(true)
	var left := crowd_left(d, start) * exp(-window_hours(d, start, end) / pool_size(d))
	t["day"] = d
	t["left"] = left
	t.erase("used")
	t["last_end"] = end
	t["shifts"] = int(t.get("shifts", 0)) + 1
	var worked: Array = t.get("worked", [])
	worked.append([start, end])
	t["worked"] = worked
	var seen: Array = t.get("seen", [])
	for c in cids:
		if not seen.has(str(c)):
			seen.append(str(c))
	t["seen"] = seen
	GameState.foot_traffic = t

## Books a stretch Dot minded the booth (rw2) for the planner's plum line ("dot" list, "minded"
## count). It does NOT touch the day's crowd: Dot's browsers are her own trickle (her regulars, the
## people she's told about you), not the lunch or after-work crowd your shifts draw on, so nothing she
## does thins a rush (see dot_minder.gd). Kept apart from the hours you worked.
static func record_minding(d: int, start: int, end: int) -> void:
	end = maxi(end, start)
	var t := traffic_today(d).duplicate(true)
	t["day"] = d
	t["minded"] = int(t.get("minded", 0)) + 1
	var dot: Array = t.get("dot", [])
	if not dot.is_empty() and int(dot[-1][1]) == start:
		dot[-1] = [int(dot[-1][0]), end]
	else:
		dot.append([start, end])
	t["dot"] = dot
	for k in ["worked", "seen"]:
		if not t.has(k):
			t[k] = []
	if not t.has("shifts"):
		t["shifts"] = 0
	GameState.foot_traffic = t

## True if Dot minded the booth during part of hour `h` today.
static func minded_hour(h: int, d: int = -1) -> bool:
	for w in traffic_today(d).get("dot", []):
		if int(w[0]) < (h + 1) * 60 and int(w[1]) > h * 60:
			return true
	return false

## True if the booth was open during part of hour `h` today.
static func worked_hour(h: int, d: int = -1) -> bool:
	for w in traffic_today(d).get("worked", []):
		if int(w[0]) < (h + 1) * 60 and int(w[1]) > h * 60:
			return true
	return false

## The booth's own pull for an ordinary two hours: appeal, a known name, a full booth, decor. Past
## REACH_KNEE it grows more slowly.
static func base_visitors(appeal_score: int) -> float:
	# a well-dressed, well-stocked booth with a good name draws a crowd; word gets round
	# rw3: appeal counts continuously (every point helps; a stale booth's lost points cost browsers).
	# Offset so the overall level stays about where the old steps of 25 had it (appeal 10 + 25k gives
	# what 25k used to; integration_weeks / rw2 economy checks unchanged).
	var n := 3.0 + maxf(0.0, float(appeal_score) - 10.0) / 25.0 + float(GameState.reputation / 18)
	if booth_uids().size() >= 14:
		n += 1.0
	if GameState.bonus("booth_appeal") >= 6.0:
		n += 0.5
	if n > REACH_KNEE:
		n = REACH_KNEE + (n - REACH_KNEE) * REACH_SLOPE
	# rw3: "New arrivals!" gets about town
	n += float(stock_age().buzz_visitors())
	return n

## Expected browsers for a shift [start, end) on day `d` (no dice), from the crowd left at `start`.
## A fresh two-hour shift at an ordinary weekday hour draws base_visitors; the rushes about 1.45x
## that, a Saturday midday about 1.8x, the quiet hours under two thirds.
static func expected_visitors(appeal_score: int, start: int, end: int, d: int = -1) -> float:
	if d < 0:
		d = GameState.day
	var ordinary := POOL_HOURS * (1.0 - exp(-2.0 / POOL_HOURS))
	return minf(float(MAX_VISITORS), base_visitors(appeal_score) * mall_factor(d) * crowd_draw(d, start, end) / ordinary)

## rw10: the mall's standing brings more people through the doors (weekends more so): 1.0 when Sleepy.
## rw11 round 2: and the town's days bring more again (Founders' Day, the Window Walk: MS.event_factor).
## rw18: x a friend regular's word on their days (RG.word_factor: +3% each, +6% at most).
## Friends send you buyers (FR.send_factor: Close +1%, Kindred +3% each, +8% at most; Monti 2026-12-19).
## rw19 r2: x a piece of yours new to the Historical Society's case (HS.case_factor: +5% while it's in).
## rw20 r2: x a Hartwell's star lot on your shelves (HW.star_factor: people come to see it).
## rw22: x what's been done off Dot's list in the free-play year (scenes/hub/year_end.gd factor: new glass, the sign,
## the tea corner): every stall feels it.
## rw22 r2: x the week after the Harvest Social, when the hall talks about the Nest's prize (festivals.gd factor); and
## in a free-play year the Nest's name past its tier (year_end.gd name_factor, inside factor).
static var _ye_s: GDScript = null
static var _fs_s: GDScript = null
static func mall_factor(d: int = -1) -> float:
	if _ye_s == null:
		_ye_s = load("res://scenes/hub/year_end.gd")
	if _fs_s == null:
		_fs_s = load("res://scenes/hub/festivals.gd")
	return float(MS.visitor_factor(d)) * float(MS.event_factor(d)) * float(RG.word_factor(d)) * float(FRs.send_factor(d)) * float(_hs().case_factor(d)) * float(_hw().star_factor(d)) * float(_ye_s.factor(d)) * float(_fs_s.factor(d))

static func _hs() -> GDScript:
	return load("res://autoload/society.gd")

static var _hw_s: GDScript = null
static func _hw() -> GDScript:
	if _hw_s == null:
		_hw_s = load("res://autoload/hartwells.gd")
	return _hw_s

## rw11 round 2: a piece in the Founders' Day showcase (or the Window Walk's) is on show all that day:
## nobody can buy it off the shelf (founders_day.gd stamps `fd_show_day`).
static func on_show(it: Dictionary, d: int = -1) -> bool:
	if d < 0:
		d = GameState.day
	return int(it.get("fd_show_day", -1)) == d

## Expected browsers for a shift opened now (to SHIFT_MINUTES later, or closing).
static func expected_now(appeal_score: int) -> float:
	var s := GameState.minute
	return expected_visitors(appeal_score, s, maxi(mini(s + SHIFT_MINUTES, GameState.DAY_END), s + 30))

## Expected browsers for the best fresh-crowd two hours of day `d`, for comparison ("a lunch shift
## would bring ~N").
static func best_shift_visitors(appeal_score: int, d: int = -1) -> Array:
	if d < 0:
		d = GameState.day
	var best := [0.0, 0]
	for h in range(GameState.DAY_START / 60, GameState.DAY_END / 60 - 1):
		var ordinary := POOL_HOURS * (1.0 - exp(-2.0 / POOL_HOURS))
		var p := pool_size(d)
		var v := base_visitors(appeal_score) * mall_factor(d) * p * (1.0 - exp(-window_hours(d, h * 60, h * 60 + SHIFT_MINUTES) / p)) / ordinary
		if v > float(best[0]):
			best = [minf(v, float(MAX_VISITORS)), h * 60]
	return best

## A plain-English word on the crowd for a shift [start, end) today: [text, kind]. kind "bad" means
## a thin crowd (the booth asks before opening); "" text for an ordinary hour.
static func crowd_note(start: int, end: int, d: int = -1) -> Array:
	if d < 0:
		d = GameState.day
	var t := window_traffic(d, start, end)
	var left := crowd_left(d, start)
	if left < 0.6:
		return ["Most of today's browsers have been round already. Thin crowd.", "bad"]
	if t >= 1.35:
		return ["Busy hour: the mall's filling up!" if left > 0.85 else "Busy hour, though plenty have looked already.", "good"]
	if t < 0.75:
		return ["Quiet hour: only a few browsers about.", "bad"]
	return ["", ""]

# =============================================================================================
# Shift: who comes in
# =============================================================================================
## Who browses the booth on a shift starting now (to SHIFT_MINUTES later, or closing). The count
## follows the hour and what's left of today's crowd. `record` books the whole planned shift against
## the day: the booth passes false and books what was actually worked at closing (record_shift);
## the simulations pass true.
static func shift_visitors(rng: RandomNumberGenerator, appeal_score: int, record: bool = true) -> Array:
	var d := GameState.day
	var start := GameState.minute
	var end := mini(start + SHIFT_MINUTES, GameState.DAY_END)
	var expect := expected_visitors(appeal_score, start, maxi(end, start + 30), d)
	var n := int(round(expect * rng.randf_range(0.85, 1.15))) + rng.randi_range(-1, 1)
	n = clampi(n, 1, MAX_VISITORS)
	if d == 1 and int(traffic_today(d).get("shifts", 0)) == 0:
		# opening day: Dot has told her regulars, whatever the hour
		n = maxi(n, 3)
	var out := draw_visitors(rng, n, d)
	if record:
		record_shift(d, start, end, out)
	return out

## Picks `n` different browsers for the booth on day `d` (regulars, walk-ins, people with requests,
## collectors drawn by a complete set), less likely someone already seen today. Shared by the
## booth's own shifts and Dot minding the booth (dot_minder.gd).
static func draw_visitors(rng: RandomNumberGenerator, n: int, d: int) -> Array:
	var seen_today: Array = traffic_today(d).get("seen", [])
	var pool: Array = []
	for cid in defs():
		if available(str(cid)):
			pool.append(cid)
	# walk-ins (#29): a few strangers drift in each shift; more on weekends
	var walk_w := 0.5 if is_weekend(d) else 0.35
	# rw10: with the mall talked about, Ike sends shoppers over from Second Chances
	walk_w *= float(MS.walkin_weight())
	pool.append_array(walkin_ids())
	# a complete set on show is talked about: the collectors who want it come running
	var whole := whole_sets_shown()
	var out: Array = []
	var cats := {}
	for u in booth_uids():
		cats[str(ItemDB.get_def(str(GameState.get_item(u).id)).get("category", ""))] = int(cats.get(str(ItemDB.get_def(str(GameState.get_item(u).id)).get("category", "")), 0)) + 1
	for k in n:
		var tot := 0.0
		var ws: Array = []
		for cid in pool:
			if out.has(cid):
				continue
			var st := cstate(str(cid))
			var w := 1.0
			if is_walkin(str(cid)):
				w = walk_w
			if bool(st.regular):
				w *= 1.7
			if seen_today.has(str(cid)):
				# they've had a look round already today
				w *= SEEN_TODAY_W
			var req = st.get("request", null)
			if typeof(req) == TYPE_DICTIONARY and not req.is_empty():
				w *= 1.5
				if not request_match_uid(req).is_empty():
					w *= 2.5
			for f in cdef(str(cid)).get("favourites", []):
				w *= 1.0 + 0.25 * int(cats.get(str(f), 0))
			for sid in whole:
				if (cdef(str(cid)).get("collects", []) as Array).has(sid):
					w *= 6.0
			ws.append([cid, w])
			tot += w
		if ws.is_empty():
			break
		var r := rng.randf() * tot
		for e in ws:
			r -= float(e[1])
			if r <= 0.0:
				out.append(e[0])
				break
		if out.size() <= k:
			out.append(ws[-1][0])
	return out

# =============================================================================================
# Negotiation
# =============================================================================================
## Starts a haggle over `inst` (on the booth with tag `ask`). Returns the negotiation state.
static func neg_start(cid: String, inst: Dictionary, appeal_score: int, rng: RandomNumberGenerator) -> Dictionary:
	var val := valuation(cid, inst, appeal_score)
	var d := cdef(cid)
	var traits: Array = d.get("traits", [])
	var ask := ask_of(inst)
	var mx: int = val.max
	var pat := int(d.get("patience", 3))
	if GameState.has_perk("silver_tongue"):
		pat += 1
	pat += int(GameState.bonus("haggle_patience"))
	if (val.notes as Array).has("the_one"):
		pat += 1
	var open_frac := 0.75
	if traits.has("haggler"):
		open_frac = 0.58
	elif traits.has("bargain_hunter"):
		open_frac = 0.64
	elif traits.has("knows_worth"):
		open_frac = 0.86
	elif traits.has("impulse"):
		open_frac = 0.82
	open_frac += rng.randf_range(-0.04, 0.04)
	var conc := 0.45
	if traits.has("haggler"):
		conc = 0.3
	if traits.has("impulse"):
		conc = 0.6
	if traits.has("knows_worth"):
		conc = 0.55
	if GameState.has_perk("silver_tongue"):
		conc += 0.08
	var neg := {"cid": cid, "uid": str(inst.get("uid", "")), "ask": ask, "max": mx, "market": int(val.market),
		"offer": 0, "patience": pat, "max_patience": pat, "rounds": 0, "concession": conc, "tactics": [],
		"notes": val.notes, "mood": 0.6, "state": "open", "min_rounds": 2 if traits.has("haggler") else 0,
		"last_counter": ask}
	# instant yes at the tag?
	var instant := false
	if ask <= mx:
		if traits.has("impulse") and rng.randf() < 0.75:
			instant = true
		elif not traits.has("haggler") and float(ask) <= float(mx) * 0.85 and rng.randf() < 0.6:
			instant = true
		elif (val.notes as Array).has("bargain") and rng.randf() < 0.8:
			instant = true
	if instant:
		neg.offer = ask
		neg.state = "instant"
		neg.mood = 0.9
		return neg
	var first := mini(int(round(mx * open_frac)), ask)
	if traits.has("knows_worth") and ask > int(val.market * 1.1):
		first = mini(first, int(round(val.market * rng.randf_range(0.86, 0.95))))
	neg.offer = mini(maxi(1, round_offer(first)), ask)
	if int(neg.offer) >= ask:
		# their opening offer already meets your tag: that's a sale, not a haggle
		neg.offer = ask
		neg.state = "instant"
		neg.mood = 0.85
		return neg
	if ask > mx * 2.2:
		neg.mood = 0.25
		neg.patience = maxi(1, pat - 1)
	return neg

static func round_offer(v: float) -> int:
	if v < 20:
		return maxi(1, int(round(v)))
	if v < 100:
		return int(round(v / 5.0) * 5)
	if v < 1000:
		return int(round(v / 10.0) * 10)
	return int(round(v / 25.0) * 25)

## The player counters with `price`. Returns {result:"accept"|"counter"|"final"|"walk", offer, key, expr}.
static func neg_counter(neg: Dictionary, price: int, rng: RandomNumberGenerator) -> Dictionary:
	var cid := str(neg.cid)
	var mx := int(neg.max)
	var traits: Array = cdef(cid).get("traits", [])
	neg.rounds = int(neg.rounds) + 1
	neg.last_counter = price
	var offer := int(neg.offer)
	if price <= offer:
		neg.offer = price
		neg.state = "done"
		return {"result": "accept", "offer": price, "key": "accept", "expr": "laugh"}
	# insulting: way past what they'd ever pay
	var insult_line := float(mx) * (1.45 if traits.has("knows_worth") else 1.8)
	if float(price) > insult_line and int(neg.rounds) >= 1:
		neg.patience = int(neg.patience) - 2
		neg.mood = maxf(0.0, float(neg.mood) - 0.35)
		if int(neg.patience) <= 0 or traits.has("knows_worth") or traits.has("impulse"):
			neg.state = "walked"
			return {"result": "walk", "offer": offer, "key": "insult", "expr": "annoyed"}
	if price <= mx and int(neg.rounds) > int(neg.min_rounds):
		# within reach: the closer to their limit the less likely they say yes straight away
		var room := float(mx - price) / float(maxi(1, mx - offer))
		var p_yes := 0.55 + 0.45 * room
		if traits.has("impulse"):
			p_yes += 0.2
		if traits.has("haggler"):
			p_yes -= 0.15
		p_yes += 0.1 * float(neg.mood - 0.5)
		if rng.randf() < p_yes or int(neg.patience) <= 1:
			neg.offer = price
			neg.state = "done"
			neg.mood = minf(1.0, float(neg.mood) + 0.1)
			return {"result": "accept", "offer": price, "key": "accept", "expr": "smile"}
	# pushing past their limit sours them; a sour customer with nothing left to give just leaves
	var over := float(price - mx) / float(maxi(1, mx))
	if over > 0.0:
		neg.mood = maxf(0.0, float(neg.mood) - (0.1 + 0.25 * minf(over, 1.0)))
		var p_leave := 0.0
		if float(neg.mood) < 0.2:
			p_leave = 0.55
		elif float(neg.mood) < 0.35 and over > 0.3:
			p_leave = 0.3
		if traits.has("haggler"):
			p_leave *= 0.5
		if rng.randf() < p_leave:
			neg.state = "walked"
			return {"result": "walk", "offer": offer, "key": "walk", "expr": "annoyed"}
	# they move toward you, but never past their limit
	neg.patience = int(neg.patience) - 1
	var target := mini(price, mx)
	var step := float(target - offer) * float(neg.concession) * rng.randf_range(0.8, 1.15)
	var nxt := round_offer(offer + maxf(step, 1.0))
	nxt = clampi(nxt, offer + 1, maxi(offer + 1, mini(mx, price - 1)))
	if nxt >= price:
		nxt = price
	neg.offer = nxt
	var gap := float(price - nxt) / float(maxi(1, price))
	neg.mood = clampf(float(neg.mood) - (0.12 if gap > 0.25 else 0.05), 0.0, 1.0)
	if int(neg.patience) <= 0:
		# out of patience. Still miles apart and fed up: they walk. Otherwise a final offer.
		if gap > 0.2 and float(neg.mood) < 0.45 and not traits.has("haggler"):
			neg.state = "walked"
			return {"result": "walk", "offer": offer, "key": "walk", "expr": "annoyed"}
		# last word: a final offer, take it or leave it
		neg.state = "final"
		neg.offer = mini(mx, round_offer(nxt + (mx - nxt) * 0.5))
		return {"result": "final", "offer": int(neg.offer), "key": "final", "expr": "annoyed" if gap > 0.3 else "thinking"}
	var expr := "thinking"
	if gap > 0.4:
		expr = "worried"
	elif gap < 0.12:
		expr = "smile"
	var res := {"result": "counter", "offer": nxt, "key": "counter", "expr": expr}
	# the tell before they go: one more push past their limit and they're out the door
	if int(neg.patience) == 1 and (price > mx or float(neg.mood) < 0.35):
		var arr: Array = WALK_TELLS
		res["tell"] = fill(str(arr[rng.randi() % arr.size()]), {"name": cname(cid)})
	return res

## Shown when a customer is one push from leaving (neg_counter's "tell").
const WALK_TELLS := [
	"{name} glances at the door. One more push and they're gone.",
	"{name} sets it down and checks the time. Patience is nearly out.",
	"{name}'s smile has gone thin. They're close to walking.",
]

## Conversation moves. Returns {ok:bool, line:String (player), reply_key, expr, delta:int}
const TACTICS := {
	"story": {"label": "Tell its story", "short": "Its story", "icon": "note"},
	"condition": {"label": "Point out the condition", "short": "Condition", "icon": "search"},
	"rival": {"label": "\"Someone else asked\"", "short": "Rival", "icon": "speech"},
	"read": {"label": "Read them", "short": "Read", "icon": "eye"},
}

static func tactic_available(neg: Dictionary, t: String, inst: Dictionary) -> String:
	if (neg.tactics as Array).has(t):
		return "used"
	match t:
		"story":
			if story_pitch(inst).begins_with("It's got a history") and not (neg.notes as Array).has("memory"):
				return "no story"
	return ""

static func neg_tactic(neg: Dictionary, t: String, inst: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var cid := str(neg.cid)
	var traits: Array = cdef(cid).get("traits", [])
	(neg.tactics as Array).append(t)
	var mx := int(neg.max)
	var res := {"ok": true, "expr": "neutral", "reply": "", "player": "", "moved": false, "first": ""}
	var def: Dictionary = ItemDB.get_def(str(inst.get("id", "")))
	var subs := words_of(inst)
	match t:
		"story":
			res.player = story_pitch(inst)
			if traits.has("nostalgic") or traits.has("collector") or traits.has("decorator"):
				neg.max = int(mx * 1.1)
				neg.mood = minf(1.0, float(neg.mood) + 0.2)
				res.expr = "smile"
				res.reply = line(cid, "story_yes", rng, subs)
				if traits.has("nostalgic"):
					# it reminds them of someone: they tell you who, and they're a little teary
					var st: Dictionary = cdef(cid).get("stories", {})
					res.moved = true
					res.expr = "worried"
					if (neg.notes as Array).has("memory"):
						res.reply = line(cid, "story_yes", rng, subs)   # they already told you who
					else:
						res.first = line(cid, "story_yes", rng, subs)
						res.reply = str(st.get(str(inst.get("id", "")), st.get("_default", res.reply)))
					neg.max = int(mx * 1.16)
			elif traits.has("bargain_hunter") or traits.has("knows_worth"):
				res.ok = false
				res.expr = "neutral"
				res.reply = line(cid, "story_no", rng, subs)
			else:
				neg.max = int(mx * 1.04)
				res.expr = "smile"
				res.reply = line(cid, "story_yes", rng, subs)
		"condition":
			var c := int(inst.get("condition", 100))
			var dv := int(inst.get("dirt", 0))
			if c >= 80 and dv <= 20:
				res.player = "Look it over — no chips, no cracks, and it's clean as a whistle." if c >= 92 else "Have a proper look. It's sound, and it's clean."
				var k := 1.1 if (traits.has("knows_worth") or traits.has("the_one")) else 1.05
				neg.max = int(mx * k)
				neg.mood = minf(1.0, float(neg.mood) + 0.1)
				res.expr = "thinking"
				res.reply = line(cid, "cond_yes", rng, subs)
			else:
				res.ok = false
				res.player = "It's in... honest condition. Lots of character."
				neg.max = int(mx * 0.95)
				neg.mood = maxf(0.0, float(neg.mood) - 0.15)
				res.expr = "annoyed"
				res.reply = line(cid, "cond_no", rng, subs)
		"rival":
			res.player = "Someone was asking about this one earlier, just so you know."
			var p := 0.65 if traits.has("impulse") else (0.25 if traits.has("haggler") or traits.has("knows_worth") else 0.45)
			if rng.randf() < p:
				neg.max = int(mx * 1.12)
				neg.concession = float(neg.concession) + 0.15
				res.expr = "surprised"
				res.reply = line(cid, "rival_yes", rng, subs)
			else:
				res.ok = false
				neg.patience = int(neg.patience) - 1
				neg.mood = maxf(0.0, float(neg.mood) - 0.2)
				res.expr = "annoyed"
				res.reply = line(cid, "rival_no", rng, subs)
	neg.max = mini(int(neg.max), int(cdef(cid).get("budget_max", 9999)))
	if traits.has("knows_worth"):
		neg.max = mini(int(neg.max), int(int(neg.market) * 1.1 * (1.06 if t == "condition" and res.ok else 1.0)))
	return res

## What you actually say about the piece's past: its provenance if it came with one, otherwise
## its maker, era and the catalogue's little line about it, so every pitch is about *this* item.
static func story_pitch(inst: Dictionary) -> String:
	var def: Dictionary = ItemDB.get_def(str(inst.get("id", "")))
	var prov := str(inst.get("provenance", "")).strip_edges()
	if prov != "":
		return "This one came with a story. %s" % prov
	var bits: Array = []
	var maker := str(def.get("maker", "")).strip_edges()
	var era := str(def.get("era", "")).strip_edges()
	if maker != "" and maker != "null" and not ["unknown", "assorted", "various"].has(maker.to_lower()):
		bits.append("%s made it%s." % [maker, (", back in the %s" % era) if era != "" else ""])
	elif era != "":
		bits.append("It goes back to the %s." % era)
	var sid := str(def.get("set_id", ""))
	if sid != "" and sid != "null":
		bits.append("It's part of %s." % str(set_words(sid).the_set))
	var fl := str(def.get("flavour", "")).strip_edges()
	if fl != "":
		bits.append(fl)
	if bits.is_empty():
		return "It's got a history, this one. You can feel it when you pick it up."
	return " ".join(bits)

## "Read them": watch the customer for a moment. Returns their tell (in their own habits) and a
## band where their real limit probably sits; keen_eye, people_person and knowing them narrow it.
##   {tell: String, lo: int, hi: int, kind: "high"|"room"|"tight"}
static func neg_read(neg: Dictionary, inst: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var cid := str(neg.cid)
	(neg.tactics as Array).append("read")
	var mx := float(neg.max)
	var spread := 0.24
	if GameState.has_perk("keen_eye"):
		spread -= 0.07
	if GameState.has_perk("people_person"):
		spread -= 0.07
	if traits_known(cid):
		spread -= 0.05
	spread = maxf(0.05, spread)
	var lo := round_offer(mx * (1.0 - spread * rng.randf_range(0.35, 1.0)))
	var hi := round_offer(mx * (1.0 + spread * rng.randf_range(0.35, 1.0)))
	lo = maxi(lo, int(neg.offer))
	hi = maxi(hi, lo + 1)
	var kind := "tight"
	if mx >= float(neg.ask):
		kind = "high"
	elif mx >= float(neg.offer) * 1.15:
		kind = "room"
	var tl: Dictionary = cdef(cid).get("tells", {})
	var arr: Array = tl.get(kind, [])
	if arr.is_empty():
		arr = GENERIC_TELLS[kind]
	var subs := words_of(inst)
	subs["name"] = cname(cid)
	var res := {"tell": fill(str(arr[rng.randi() % arr.size()]), subs), "lo": lo, "hi": hi, "kind": kind}
	neg["read"] = res
	return res

const GENERIC_TELLS := {
	"high": ["{name} hasn't let go of {the_item} since picking it up. They'd pay your tag."],
	"room": ["{name} keeps glancing back at {the_item}. There's room above that offer."],
	"tight": ["{name} is counting under their breath. They're close to their limit."],
}

## "3 visitors · 2 sales (set of 4)": a whole-set sale counts once, its pieces noted in brackets.
static func visit_summary(report: Dictionary) -> String:
	var nv: int = (report.get("visitors", []) as Array).size()
	var ns := 0
	var sets_seen := {}
	var set_n := 0
	var piles := true
	for sl in report.get("sales", []):
		var sk := str(sl.get("set", ""))
		if sk != "":
			set_n += 1
			piles = piles and sk == "stack"
			if sets_seen.has(sk + str(sl.get("cid", ""))):
				continue
			sets_seen[sk + str(sl.get("cid", ""))] = true
		ns += 1
	var txt := "%d visitor%s · %d sale%s" % [nv, "" if nv == 1 else "s", ns, "" if ns == 1 else "s"]
	if set_n > 0:
		txt += (" (%s of %d)" % ["stack" if piles else "set", set_n]) if sets_seen.size() == 1 else (" (%d %s)" % [sets_seen.size(), "stacks" if piles else "sets"])
	return txt

static func mood_word(m: float) -> String:
	if m >= 0.8:
		return "Delighted"
	if m >= 0.6:
		return "Keen"
	if m >= 0.42:
		return "Weighing it up"
	if m >= 0.25:
		return "Wary"
	return "Losing patience"

# =============================================================================================
# Sales bookkeeping
# =============================================================================================
## Sells `inst` to customer `cid` for `price` at the booth. Returns {new_regular:bool}
## `with_last`: a further piece of the same lot (sell_bundle): one purchase, so it doesn't count again
## toward becoming a regular, how much they've bought lately, or word of mouth.
static func record_sale(cid: String, inst: Dictionary, price: int, where: String = "booth", with_last := false) -> Dictionary:
	var uid := str(inst.get("uid", ""))
	var id := str(inst.get("id", ""))
	inst["sold_for"] = price   # rw8: a Larkspur piece's holder remembers what they paid
	GameState.remove_item(uid, "customer:" + cid)
	GameState.add_money(price, "Sold %s" % str(ItemDB.get_def(id).get("name", id)))
	ItemDB.record_price(id, price, where)
	var st := cstate(cid)
	if with_last:
		(st.bought as Array).append({"id": id, "price": price, "day": GameState.day, "with": true})
		return {"new_regular": false, "profit": price - int(inst.get("paid", 0))}
	st.purchases = int(st.purchases) + 1
	(st.bought as Array).append({"id": id, "price": price, "day": GameState.day})
	if not is_walkin(cid):
		GameState.add_rel(cid, 1)
	var newreg := false
	if not bool(st.regular) and int(st.purchases) >= regular_threshold() and not is_walkin(cid):
		st.regular = true
		newreg = true
		GameState.add_reputation(1)
	var paid := int(inst.get("paid", 0))
	# word of mouth: happy customers nudge the booth's name up (more visitors, better prices). rw6: a new
	# name gets talked about fast (a point every 2 sales at 0), an established one slowly (every 4 at 50,
	# every 6 at 100), so "Local legend" is a season's work, not a fortnight's
	if where == "booth" and price >= paid:
		GameState.stats["rep_sales"] = int(GameState.stats.get("rep_sales", 0)) + 1
		var word := float(GameState.stats.get("rep_word", 0.0)) + 1.0 / rep_sales_per_point()
		if word >= 1.0:
			word -= 1.0
			GameState.add_reputation(1)
		GameState.stats["rep_word"] = word
	return {"new_regular": newreg, "profit": price - paid}

## Sells a stack as a lot: every piece goes, the price shared out by worth. Returns record_sale's answer plus
## {pieces: [{id, price, paid}]}.
static func sell_bundle(cid: String, insts: Array, price: int) -> Dictionary:
	var shares := split_price(insts, price)
	var whole := bundle_factor(insts) >= 1.5
	var out := {"new_regular": false, "profit": 0, "pieces": []}
	for k in insts.size():
		var it: Dictionary = insts[k]
		(out.pieces as Array).append({"id": str(it.id), "price": int(shares[k]), "paid": int(it.get("paid", 0))})
		var r := record_sale(cid, it, int(shares[k]), "booth", k > 0)
		out.new_regular = bool(out.new_regular) or bool(r.new_regular)
		out.profit += int(r.profit)
	if whole:
		GameState.stats["sets_sold"] = int(GameState.stats.get("sets_sold", 0)) + 1
	return out

## rw6: happy booth sales per reputation point from word of mouth, at the booth's current name:
## REP_WORD_BASE at 0, one more per REP_WORD_STEP points (2 at 0, 4 at 50, 6 at 100).
const REP_WORD_BASE := 2.0
const REP_WORD_STEP := 25.0
static func rep_sales_per_point() -> float:
	return REP_WORD_BASE + float(GameState.reputation) / REP_WORD_STEP

## rw6 round 2: the shift report's "Word is spreading" bar: {progress 0..1 toward the next reputation
## point, sales: happy sales still needed, text}.
static func word_of_mouth() -> Dictionary:
	if GameState.reputation >= 100:
		return {"progress": 1.0, "sales": 0, "text": "Everybody in town knows your name."}
	var per := rep_sales_per_point()
	var have := clampf(float(GameState.stats.get("rep_word", 0.0)), 0.0, 1.0)
	var need := maxi(1, int(ceil((1.0 - have) * per - 0.001)))
	var t := "%d more happy sale%s to reputation %d" % [need, "" if need == 1 else "s", GameState.reputation + 1]
	if GameState.reputation >= 25:
		# a known name takes more talking about (REP_WORD_STEP)
		t += " · slower as your name grows"
	return {"progress": have, "sales": need, "text": t}

# =============================================================================================
# Requests
# =============================================================================================
static func request_matches(req: Dictionary, inst: Dictionary) -> bool:
	if req.is_empty() or inst.is_empty():
		return false
	if str(inst.get("id", "")) != str(req.get("id", "")):
		return false
	if bool(inst.get("repro_known", false)):
		return false
	return int(inst.get("condition", 100)) >= int(req.get("min_condition", 0)) and int(inst.get("dirt", 0)) <= int(req.get("max_dirt", 100))

## A uid in your stock that satisfies the request (best condition first), or "".
static func request_match_uid(req) -> String:
	if typeof(req) != TYPE_DICTIONARY or req.is_empty():
		return ""
	var best := ""
	var bc := -1
	for it in GameState.inventory:
		if request_matches(req, it) and not on_bench(str(it.uid)) and not GameState.not_for_sale(it) and int(it.get("condition", 0)) > bc:
			best = str(it.uid)
			bc = int(it.get("condition", 0))
	return best

static func make_request(cid: String, rng: RandomNumberGenerator) -> Dictionary:
	var d := cdef(cid)
	var cands: Array = []
	var want: Dictionary = d.get("want", {})
	# what they already own (everything they've bought from you) is never asked for again
	var owned: Array = []
	for b in cstate(cid).get("bought", []):
		if b is Dictionary:
			owned.append(str(b.get("id", "")))
	for id in want.get("ids", []):
		cands.append(str(id))
	for sid in d.get("collects", []):
		var prog: Dictionary = ItemDB.set_progress(str(sid), owned)
		for p in prog.get("missing", []):
			if str(sid) != "larkspur":
				cands.append(str(p))
	if d.get("memories", {}).has("ids"):
		for id in d.memories.ids:
			cands.append(str(id))
	for f in d.get("favourites", []):
		for id in ItemDB.ids_in_category(str(f)):
			var def: Dictionary = ItemDB.get_def(id)
			if int(def.get("rarity", 1)) <= 4 and str(def.get("set_id", "")) != "larkspur" and float(def.get("base_value", 0)) <= float(d.get("budget_max", 200)) * 0.9:
				cands.append(id)
	# ...nor anything another regular is already waiting on, nor (if there's any choice) something
	# already sitting in your stockroom — a request should send you hunting, not be free money
	var taken: Array = owned.duplicate()
	# rw18 round 2: nor the piece that's their own story (they ask for that themselves, as a friend's ask)
	if RG.withheld(cid) != "":
		taken.append(RG.withheld(cid))
	for r in active_requests():
		taken.append(str(r.req.get("id", "")))
	var in_stock := {}
	for it in GameState.inventory:
		in_stock[str(it.get("id", ""))] = true
	var fresh: Array = []
	var fallback: Array = []
	for c in cands:
		if taken.has(c):
			continue
		fallback.append(c)
		if not in_stock.has(c):
			fresh.append(c)
	cands = fresh if not fresh.is_empty() else fallback
	if cands.is_empty():
		return {}
	var id: String = cands[rng.randi() % cands.size()]
	var def: Dictionary = ItemDB.get_def(id)
	var minc := 70
	var maxd := 30
	if has_trait(cid, "the_one"):
		minc = int(want.get("min_condition", 85))
		maxd = int(want.get("max_dirt", 12))
	elif rng.randf() < 0.4:
		minc = 80
		maxd = 20
	var days := rng.randi_range(3, 6)
	var deadline := int(GameState.day) + days
	var g: Vector2i = ItemDB.guide_range(id)
	# a fair premium for the hunt (finder's fee + the relationship bonus), not a jackpot
	var reward := nice((g.x + g.y) * 0.5 * rng.randf_range(1.3, 1.5) + 10.0)
	var cond_txt := "in good condition" if minc < 80 else ("in excellent condition" if minc < 88 else "in near-perfect condition")
	var name := str(def.get("name", id))
	var txt := "%s, %s, by %s." % [an(name), cond_txt, Palette.weekday(deadline)]
	return {"id": id, "min_condition": minc, "max_dirt": maxd, "deadline": deadline, "made_day": GameState.day,
		"reward": reward, "rel": 2, "text": txt, "category": str(def.get("category", ""))}

static func an(name: String) -> String:
	if name.begins_with("The ") or name.begins_with("A "):
		return name
	# rw18 round 2: a pair of earrings, not "a earrings"
	var last := name.get_slice(" ", name.get_slice_count(" ") - 1)
	if PLURAL_OF.has(last):
		return str(PLURAL_OF[last]) + name
	var v := ["A", "E", "I", "O", "U"]
	return ("An " if v.has(name.substr(0, 1).to_upper()) else "A ") + name

## Plural item names: how to say one of them ("A pair of Marguerite Pearl Drop Earrings").
const PLURAL_OF := {"Earrings": "A pair of ", "Boots": "A pair of ", "Bangles": "A set of ", "Tags": "A bundle of "}

static func days_left(req: Dictionary) -> int:
	return int(req.get("deadline", 0)) - int(GameState.day)

static func deadline_text(req: Dictionary) -> String:
	var n := days_left(req)
	if n < 0:
		return "expired"
	if n == 0:
		return "due today"
	if n == 1:
		return "by tomorrow"
	return "by %s · %d days" % [Palette.weekday_short(int(req.deadline)), n]

## uids held back for regulars' requests (tracker #19): per open request, the best piece of the
## wanted kind. "Fill the shelves" leaves these in the stockroom so a walk-in can't buy them first.
static func reserved_for_requests() -> Dictionary:
	var out := {}
	for e in active_requests():
		var want := str(e.req.get("id", ""))
		var u := request_match_uid(e.req)
		if u == "":
			var bc := -1
			for it in GameState.inventory:
				if str(it.get("id", "")) == want and not out.has(str(it.uid)) and not GameState.not_for_sale(it) and int(it.get("condition", 0)) > bc:
					u = str(it.uid)
					bc = int(it.get("condition", 0))
		if u != "":
			out[u] = str(e.cid)
	return out

static func active_requests() -> Array:
	var out: Array = []
	for cid in GameState.customers:
		var st = GameState.customers[cid]
		if typeof(st) != TYPE_DICTIONARY:
			continue
		var req = st.get("request", null)
		if typeof(req) == TYPE_DICTIONARY and not req.is_empty():
			out.append({"cid": str(cid), "req": req})
	out.sort_custom(func(a, b): return int(a.req.get("deadline", 0)) < int(b.req.get("deadline", 0)))
	return out

## Clears requests past their deadline (the customer is a little disappointed). Returns [{cid, req}].
static func expire_requests() -> Array:
	var gone: Array = []
	for e in active_requests():
		if days_left(e.req) < 0:
			gone.append(e)
			cstate(e.cid).request = null
			GameState.add_rel(e.cid, -1)
	return gone

static func fulfil_request(cid: String, uid: String) -> Dictionary:
	var st := cstate(cid)
	var req: Dictionary = st.request
	var inst: Dictionary = GameState.get_item(uid)
	var reward := int(req.get("reward", 0))
	var r := record_sale(cid, inst, reward, "booth")
	st.request = null
	st["requests_done"] = int(st.get("requests_done", 0)) + 1
	GameState.add_rel(cid, int(req.get("rel", 2)))
	GameState.add_reputation(2)
	r["reward"] = reward
	return r

# =============================================================================================
# Complete sets for collectors
# =============================================================================================
## A collector's whole-set bid if every piece of a set they collect is displayed in the booth:
## {set_id, uids:[...], price} or {}.
## Sets complete on display right now (every piece shown, none a known fake). Larkspur is the story's.
static func whole_sets_shown() -> Array:
	var out: Array = []
	var ids := {}
	for u in shown_uids():
		var it: Dictionary = GameState.get_item(u)
		if not bool(it.get("repro_known", false)):
			ids[str(it.get("id", ""))] = true
	for sid in ItemDB.sets():
		if str(sid) == "larkspur":
			continue
		var ok := true
		for p in ItemDB.get_set(str(sid)).get("pieces", []):
			if not ids.has(str(p)):
				ok = false
				break
		if ok:
			out.append(str(sid))
	return out

## Collectors bid on the sets they collect; anyone whose favourite category a complete set belongs to
## will make a (slightly lower) whole-set offer too, so finishing any set is a payday.
static func collector_set_offer(cid: String, rng: RandomNumberGenerator) -> Dictionary:
	var shown := _set_stock()
	var sids: Array = []
	if has_trait(cid, "collector"):
		sids.append_array(cdef(cid).get("collects", []))
	var favs: Array = cdef(cid).get("favourites", [])
	for sid in whole_sets_shown():
		if sids.has(sid):
			continue
		var first: String = str((ItemDB.get_set(sid).get("pieces", [""]) as Array)[0])
		if favs.has(str(ItemDB.get_def(first).get("category", ""))):
			sids.append(sid)
	var wh := RG.withheld(cid)
	for sid in sids:
		var collector := has_trait(cid, "collector") and (cdef(cid).get("collects", []) as Array).has(sid)
		var sd: Dictionary = ItemDB.get_set(str(sid))
		if sd.is_empty():
			continue
		# rw18 round 2: a whole set with the piece they're waiting for you to find them: not as a set
		if wh != "" and (sd.get("pieces", []) as Array).has(wh):
			continue
		var uids: Array = []
		for p in sd.get("pieces", []):
			for u in shown:
				var it: Dictionary = GameState.get_item(u)
				if str(it.id) == str(p) and not bool(it.get("repro_known", false)) and not uids.has(u):
					uids.append(u)
					break
		if uids.size() == (sd.pieces as Array).size() and not _splits_lot(uids):
			var v := ItemDB.set_value(str(sid), uids)
			var price := round_offer(v * (rng.randf_range(0.95, 1.08) if collector else rng.randf_range(0.82, 0.92)))
			# a whole set is the purchase people save up for: budgets stretch a long way for one
			price = mini(price, int(cdef(cid).get("budget_max", 9999)) * 4)
			if price <= _sum_market(uids):
				continue
			return {"set_id": str(sid), "uids": uids, "price": price, "single": _sum_market(uids)}
	return partial_set_offer(cid, rng)

## Tracker #26: two or more pieces of a set on show can sell together. The premium grows with how
## much of the set is there (a full set still pays best). Collectors of that set always ask; anyone
## who likes its category asks about half the time.
static func partial_set_offer(cid: String, rng: RandomNumberGenerator) -> Dictionary:
	var shown := _set_stock()
	var collects: Array = cdef(cid).get("collects", []) if has_trait(cid, "collector") else []
	var favs: Array = cdef(cid).get("favourites", [])
	var wh := RG.withheld(cid)
	for sid in ItemDB.sets():
		if str(sid) == "larkspur":
			continue
		var sd: Dictionary = ItemDB.get_set(str(sid))
		var pieces: Array = sd.get("pieces", [])
		if pieces.size() < 3:
			continue
		var collector := collects.has(str(sid))
		var fav := favs.has(str(ItemDB.get_def(str(pieces[0])).get("category", "")))
		if not collector and not (fav and rng.randf() < 0.5):
			continue
		var uids: Array = []
		for pc in pieces:
			if str(pc) == wh:
				continue
			for u in shown:
				var it: Dictionary = GameState.get_item(u)
				if str(it.id) == str(pc) and not bool(it.get("repro_known", false)) and not uids.has(u):
					uids.append(u)
					break
		var n := uids.size()
		if n < 2 or n >= pieces.size() or _splits_lot(uids):
			continue
		var single := _sum_market(uids)
		var bonus := (float(sd.get("multiplier", 1.5)) - 1.0) * 0.35 * float(n - 1) / float(pieces.size() - 1)
		var price := round_offer(single * (1.0 + bonus) * rng.randf_range(0.96, 1.04 if collector else 1.0))
		price = mini(price, int(cdef(cid).get("budget_max", 9999)) * 3)
		if price <= single:
			continue
		return {"set_id": str(sid), "uids": uids, "price": price, "single": single, "partial": true}
	return {}

## The pieces a set offer is made up from: everything on show, loose ones and stacks sold one at a time first.
static func _set_stock() -> Array:
	var loose: Array = []
	var lots: Array = []
	for u in shown_uids():
		if bool(ST.of(u).get("whole", false)):
			lots.append(u)
		else:
			loose.append(u)
	return loose + lots

## Would selling these break up a stack you've said sells only as a set?
static func _splits_lot(uids: Array) -> bool:
	for u in uids:
		var st := ST.of(str(u))
		if bool(st.get("whole", false)) and not (st.uids as Array).all(func(x): return uids.has(x)):
			return true
	return false

static func _sum_market(uids: Array) -> int:
	var t := 0
	for u in uids:
		t += ItemDB.market_value(GameState.get_item(str(u)))
	return t

## Item art (with its condition look) at an exact display size. (ItemDB.make_art pins a minimum size.)
static func art(inst: Dictionary, sz: float, px: int = 128) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = ItemDB.thumb(str(inst.get("id", "")), px)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size = Vector2(sz, sz)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ItemDB.apply_look(tr, inst)
	return tr

## A Toast slip in the booth's own top-centre stack (between the appeal card and the customer card),
## so notes never land on the bottom buttons, the customer card or an open sheet's Close button.
static func note(msg: String, k: String = "info", icon_name: String = "", secs: float = 2.8) -> Toast:
	var tree := Engine.get_main_loop() as SceneTree
	var layer: CanvasLayer = tree.root.get_node_or_null("BoothNotes")
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = "BoothNotes"
		layer.layer = 85
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		var box := VBoxContainer.new()
		box.name = "Stack"
		box.set_anchors_preset(Control.PRESET_CENTER_TOP)
		box.offset_top = 92
		box.offset_left = -50
		box.offset_right = -10
		box.grow_horizontal = Control.GROW_DIRECTION_BOTH
		box.alignment = BoxContainer.ALIGNMENT_BEGIN
		box.add_theme_constant_override("separation", 8)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(box)
		tree.root.add_child(layer)
	# while a customer is on the VN stage (centre), notes move to the free top-left corner
	var box: VBoxContainer = layer.get_node("Stack")
	if VN.active or not tree.get_nodes_in_group("patina_modal").is_empty() or not tree.get_nodes_in_group("swapline_phone").is_empty():
		box.set_anchors_preset(Control.PRESET_TOP_LEFT)
		box.grow_horizontal = Control.GROW_DIRECTION_END
		box.offset_left = 24
		box.offset_right = 24
	else:
		box.set_anchors_preset(Control.PRESET_CENTER_TOP)
		box.grow_horizontal = Control.GROW_DIRECTION_BOTH
		box.offset_left = -50
		box.offset_right = -10
	box.offset_top = 92
	var t := Toast.new()
	t.message = msg
	t.kind = k
	t.icon = icon_name
	t.duration = secs
	box.add_child(t)
	return t

## Clears any booth notes still showing (e.g. before a sheet opens over the booth).
static func clear_notes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var layer: CanvasLayer = tree.root.get_node_or_null("BoothNotes")
	if layer:
		for t in layer.get_node("Stack").get_children():
			t.dismiss()
