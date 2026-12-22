extends RefCounted
## Decorations the player unlocks for the booth (data/decorations.json, 2026-12-22): wallpaper, floors, rugs, lights,
## garlands, signs, cloths, shelf edging, price tags and props. What was free before them stays free.
## Four ways to get one: buy it (from the Dress panel), find it tucked in with something you bought, earn it (known for
## a kind of thing, a set sold whole, a big sale) or be given it (a friend, a festival).
##
## GameState.flags["deco"] = {have: {"wall:gingham": day}, news: ["wall:gingham"], sets: [set ids sold whole], top: best sale,
##   rolled: day of the last search}. news: unlocked but not shown to the player yet (deco_news.gd, on arriving at the booth).

const PATH := "res://data/decorations.json"
const KF := preload("res://scenes/booth/known_for.gd")
const FR := preload("res://autoload/friendship.gd")
## Chance that a day's buying at a thrift shop, an estate or an auction turns something up.
const FIND := {"thrift": 0.14, "estate": 0.3, "auction": 0.45}
const FIND_WORDS := {"thrift": "Found it at the bottom of a box at Second Chances.", "estate": "Found it in an estate's linen closet.", "auction": "It came with one of Gus's units."}
const FEST_NAMES := {"porch": "Porch Sale Saturday", "social": "the Harvest Social", "boats": "Candle Boats"}
## Said with a gift.
const GIFTS := {
	"wall:climbingroses": "Marisol: \"Hung in my dressing room for years. It wants somebody to look at it.\"",
	"tags:lace": "Marisol: \"Every price is kinder on lace.\"",
	"wall:decofans": "June: \"I ordered too much in 1998. Don't tell anyone I ever over-order.\"",
	"tags:ticket": "Gus: \"Got a whole roll of these. Lot numbers on the back. Ignore those.\"",
	"sign:slate": "Benny: \"Old specials board. Still smells like meatloaf if it rains.\"",
	"prop:chalkboard": "Benny: \"You write something nice on it, people read it. Works for pie.\"",
}

static var _d: Array = []
static var _by: Dictionary = {}

static func all() -> Array:
	if _d.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_d = j.get("items", []) if typeof(j) == TYPE_DICTIONARY else []
		for e in _d:
			_by["%s:%s" % [e.kind, e.id]] = e
	return _d

## The entry, or {} for one of the free choices.
static func entry(kind: String, id: String) -> Dictionary:
	all()
	return _by.get("%s:%s" % [kind, id], {})

static func by_key(key: String) -> Dictionary:
	all()
	return _by.get(key, {})

static func of_kind(kind: String) -> Array:
	return all().filter(func(e): return str(e.kind) == kind)

static func data() -> Dictionary:
	var f = GameState.flags.get("deco", null)
	if typeof(f) != TYPE_DICTIONARY:
		f = {"have": {}, "news": [], "sets": [], "top": 0, "rolled": 0}
		GameState.flags["deco"] = f
	return f

## Free choices are always yours.
static func has(kind: String, id: String) -> bool:
	return entry(kind, id).is_empty() or (data().have as Dictionary).has("%s:%s" % [kind, id])

static func count() -> int:
	return (data().have as Dictionary).size()

static func grant(key: String, news := true) -> bool:
	if by_key(key).is_empty() or (data().have as Dictionary).has(key):
		return false
	data().have[key] = GameState.day
	if news:
		(data().news as Array).append(key)
	return true

## Buys one: false if there isn't the money.
static func buy(key: String) -> bool:
	var e := by_key(key)
	var cost := int((e.get("get", {}) as Dictionary).get("buy", 0))
	if cost <= 0 or (data().have as Dictionary).has(key) or not GameState.spend(cost, "Booth decor: %s" % str(e.name)):
		return false
	return grant(key, false)

# ============================================================================================ earning them
## Everything whose condition is met now becomes yours. Cheap; runs on arriving at the booth and overnight.
static func check() -> Array:
	var out: Array = []
	var d := data()
	for e in all():
		var key := "%s:%s" % [e.kind, e.id]
		if (d.have as Dictionary).has(key):
			continue
		var g: Dictionary = e["get"]
		var ok := false
		if g.has("known"):
			ok = KF.level(str(g.known)) >= KF.KNOWN
		elif g.has("set"):
			ok = (d.sets as Array).has(str(g.set))
		elif g.has("sale"):
			ok = maxi(int(d.top), int(GameState.stats.get("best_sale", 0))) >= int(g.sale)
		elif g.has("friend"):
			ok = FR.met(str(g.friend)) and FR.tier(str(g.friend)) >= int(g.tier)
		elif g.has("fest"):
			for f in GameState.flags:
				if str(f).begins_with("fs_%s_" % str(g.fest)) and typeof(GameState.flags[f]) == TYPE_DICTIONARY:
					ok = true
		if ok and grant(key):
			out.append(key)
	return out

## A booth sale: remembers the biggest, and a set that sold whole. `ids`: everything that went together.
static func sold(ids: Array, price: int) -> void:
	var d := data()
	d["top"] = maxi(int(d.top), price)
	var sets := {}
	for id in ids:
		var sid := str(ItemDB.get_def(str(id)).get("set_id", ""))
		if sid == "":
			continue
		if not sets.has(sid):
			sets[sid] = {}
		sets[sid][str(id)] = true
	for sid in sets:
		if (sets[sid] as Dictionary).size() >= (ItemDB.get_set(sid).get("pieces", []) as Array).size() and not (d.sets as Array).has(sid):
			(d.sets as Array).append(sid)

## After buying at `source`: once a day there's a chance something was tucked in with it. Its key, or "". Uses its own dice.
static func search(source: String) -> String:
	if not FIND.has(source):
		return ""
	var d := data()
	if int(d.rolled) == GameState.day:
		return ""
	d["rolled"] = GameState.day
	var r := RandomNumberGenerator.new()
	r.seed = hash("deco%d:%d:%s" % [GameState.day, int(GameState.market.get("seed", 0)) if GameState.market is Dictionary else 0, source])
	var left := all().filter(func(e): return str((e["get"] as Dictionary).get("find", "")) == source and not (d.have as Dictionary).has("%s:%s" % [e.kind, e.id]))
	if left.is_empty() or r.randf() >= float(FIND[source]):
		return ""
	var e: Dictionary = left[r.randi() % left.size()]
	var key := "%s:%s" % [e.kind, e.id]
	grant(key)
	return key

# ============================================================================================ words
const KIND_WORDS := {"wall": "wallpaper", "floor": "floor", "rug": "rug", "lamps": "lights", "garland": "garland", "sign": "sign", "cloth": "tablecloth", "edge": "shelf edging", "tags": "price tags", "prop": "for the booth"}

## How to get one, before you have it.
static func way(e: Dictionary) -> String:
	var g: Dictionary = e["get"]
	if g.has("buy"):
		return "$%d at %s" % [int(g.buy), str(g.at)]
	if g.has("find"):
		return {"thrift": "Turns up at Second Chances now and then.", "estate": "Turns up at estate sales now and then.", "auction": "Turns up in Gus's units now and then."}[str(g.find)]
	if g.has("known"):
		return "Be known for %s." % KF.words(str(g.known))
	if g.has("set"):
		return "Sell %s as a whole set." % _the(str(ItemDB.get_set(str(g.set)).get("name", "a set")))
	if g.has("sale"):
		return "Make a sale of $1,000 or more."
	if g.has("friend"):
		return "%s might part with it, for a friend." % FR.name_of(str(g.friend))
	return "Go to %s." % str(FEST_NAMES.get(str(g.get("fest", "")), "the festival"))

static func _the(n: String) -> String:
	return n if n.begins_with("The ") else "the " + n

## Where it came from, once you have it.
static func from(e: Dictionary) -> String:
	var key := "%s:%s" % [e.kind, e.id]
	if GIFTS.has(key):
		return GIFTS[key]
	var g: Dictionary = e["get"]
	if g.has("find"):
		return FIND_WORDS[str(g.find)]
	if g.has("known"):
		return "Because you're known for %s." % KF.words(str(g.known))
	if g.has("set"):
		return "For sending %s off together." % _the(str(ItemDB.get_set(str(g.set)).get("name", "the set")))
	if g.has("sale"):
		return "For a thousand-dollar sale. Dot had it framed."
	if g.has("fest"):
		return "Yours to keep, from %s." % str(FEST_NAMES.get(str(g.fest), "the festival"))
	return ""
