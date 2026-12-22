extends RefCounted
## Word of mouth (2026-12-22): someone who only looked, but liked how the booth looks, tells a person who'd love what
## they saw ("Not for me, but my mom would love this booth"). That person turns up within the week, keen to look, and
## says who sent them. One a day at most, and never a promise to buy. Works while Dot minds the booth too.
##
## GameState.flags["word"] = {due: [{day, slot, from, rel, cat, styles, came}], n: how many have come}
## No shared dice: everything here is worked out from the day and the names, so nobody else's luck changes.

const KEY := "word"
## Chance that a looker passes it on, by hearts (beauty.gd).
const TELL := [0.0, 0.0, 0.0, 0.05, 0.09, 0.13]
const LATEST := 6
## They'll still come if the booth was shut on their day, up to this many days late.
const GRACE := 4
const MAX_DUE := 4
## The walk-in portraits who can be sent: roughly how old, and what they'd be to someone 20 years younger, older, or near enough.
const WHO := {
	"walkin_a": [23, "", "daughter", "roommate"], "walkin_b": [73, "dad", "", "neighbor"], "walkin_c": [52, "mom", "daughter", "sister"],
	"walkin_d": [30, "", "son", "best friend"], "walkin_e": [45, "dad", "son", "brother"], "walkin_f": [64, "mom", "", "neighbor"],
	"walkin_g": [26, "", "grandson", "roommate"], "walkin_h": [40, "aunt", "daughter", "sister"],
}
## The people you know by name have stories of their own, so nobody makes up a family for them: they send somebody from
## their working life. [what they are to them, the portraits it could be]. Anyone not listed sends "a friend".
const CIRCLE := {
	"mabel": ["old student", ["walkin_a", "walkin_d", "walkin_g", "walkin_h", "walkin_e"]],
	"priya": ["client", ["walkin_c", "walkin_e", "walkin_h"]],
	"theo": ["coworker", ["walkin_a", "walkin_d", "walkin_g"]],
	"hank": ["old crewmate", ["walkin_b"]],
	"celeste": ["stage manager", ["walkin_c", "walkin_d", "walkin_h"]],
	"walt": ["neighbor", ["walkin_c", "walkin_f", "walkin_b"]],
	"dez": ["colleague", ["walkin_c", "walkin_e", "walkin_h"]],
	"lou": ["best customer", ["walkin_b", "walkin_e", "walkin_f"]],
	"kenji": ["client", ["walkin_c", "walkin_e", "walkin_f"]],
	"birdie": ["classmate", ["walkin_a", "walkin_g"]],
	"ambrose": ["acquaintance", ["walkin_b", "walkin_f"]],
}
const SAYS := [
	"Not for me, but my {rel} would love this booth.",
	"My {rel} loves {things}. I'll pass it on.",
	"Oh, my {rel} has to see this.",
	"I'm not one for {things}, but my {rel} is. Pretty booth.",
	"This is so nice. I'm telling my {rel}.",
]
## ...and when the last of it has sold before they got here.
const HELLO_GONE := [
	"{from} told me about your {things}. Don't tell me they've all gone?",
	"{from} said I had to see this booth. I can see why.",
]
const HELLO := [
	"{from} told me about your {things}. I had to see for myself.",
	"You're the one {from} won't stop talking about! Show me the {things}.",
	"{from} said, \"Go and look, you'll love it.\" So here I am.",
	"{from} was right. This is a lovely booth.",
]

static func data() -> Dictionary:
	var d = GameState.flags.get(KEY, null)
	if typeof(d) != TYPE_DICTIONARY:
		d = {"due": [], "n": 0}
		GameState.flags[KEY] = d
	return d

static func BL() -> GDScript:
	return load("res://scenes/booth/booth_logic.gd")

static func BE() -> GDScript:
	return load("res://scenes/booth/beauty.gd")

static func _roll(key: String) -> float:
	return float(absi(hash("%s:%d:%d" % [key, GameState.day, int(GameState.market.get("seed", 0)) if GameState.market is Dictionary else 0])) % 10000) / 10000.0

## Someone looked round and left with nothing. {rel, cat, slot, from, text} if they'll tell somebody, or {}.
static func tell(cid: String, on := -1) -> Dictionary:
	var day := GameState.day if on < 0 else on
	var due: Array = data().due
	if due.size() >= MAX_DUE:
		return {}
	var h: int = BE().hearts()
	if _roll("tell" + cid + str(GameState.minute / 60)) >= float(TELL[h]):
		return {}
	var me: Dictionary = BL().cdef(cid)
	# what they saw: more of it, more likely; not what they'd have wanted themselves
	var ds: Array = BE().displays().filter(func(d): return not (me.get("favourites", []) as Array).has(str(d.cat)))
	if ds.is_empty():
		return {}
	var seen: Dictionary = ds[int(_roll("saw" + cid) * ds.size()) % ds.size()]
	var free: Array = []
	for k in range(1, LATEST + 1):
		if not due.any(func(e): return int(e.day) == day + k):
			free.append(day + k)
	if free.is_empty():
		return {}
	var known: bool = not BL().is_walkin(cid)
	var circle: Array = CIRCLE.get(cid, ["friend", WHO.keys()])
	var fits: Array = circle[1] if known else WHO.keys().filter(func(s): return str(s) != cid and _rel(str(s), int(me.get("age", 40))) != "")
	var slot := str(fits[int(_roll("who" + cid) * fits.size()) % fits.size()])
	var e := {"day": int(free[int(_roll("day" + cid) * free.size()) % free.size()]), "slot": slot, "from": str(BL().cname(cid)),
		"rel": str(circle[0]) if known else _rel(slot, int(me.get("age", 40))), "cat": str(seen.cat), "styles": (seen.styles as Array).slice(0, 2)}
	due.append(e)
	var out := e.duplicate()
	out["cid"] = cid
	out["text"] = _fill(str(SAYS[int(_roll("says" + cid) * SAYS.size()) % SAYS.size()]), e)
	return out

static func _rel(slot: String, age: int) -> String:
	var w: Array = WHO[slot]
	var gap := int(w[0]) - age
	if gap >= 18:
		return str(w[1]) if gap <= 45 else ("grandpa" if slot == "walkin_b" else ("grandma" if slot == "walkin_f" else ""))
	if gap <= -18:
		return str(w[2]) if gap >= -45 else ("grandson" if slot in ["walkin_g", "walkin_d"] else ("granddaughter" if slot == "walkin_a" else ""))
	return str(w[3])

static func _fill(t: String, e: Dictionary) -> String:
	return t.replace("{rel}", str(e.rel)).replace("{from}", str(e.from)).replace("{things}", str(BE().things(str(e.cat))))

## Who's been sent and is due by day d: their entry, or {}. The day they come is fixed by the first shift that sees them.
static func guest(d: int) -> Dictionary:
	for e in data().due:
		if int(e.day) <= d and d <= int(e.day) + GRACE and (not e.has("came") or int(e.came) == d):
			return e
	return {}

## The entry for a walk-in portrait if it's a sent guest today, else {}.
static func guest_as(cid: String) -> Dictionary:
	var e := guest(GameState.day)
	return e if not e.is_empty() and str(e.slot) == cid and e.has("came") else {}

## draw_visitors asks: is somebody due? Marks them as here today and returns their portrait, or "".
static func arrive(d: int, seen: Array) -> String:
	var e := guest(d)
	if e.is_empty() or e.has("came") or seen.has(str(e.slot)):
		return ""
	e["came"] = d
	data()["n"] = int(data().n) + 1
	BL().forget_walkin(str(e.slot))
	return str(e.slot)

## Overnight: people who came, or who never will now, drop off the list.
static func night() -> void:
	data()["due"] = (data().due as Array).filter(func(e): return not e.has("came") and int(e.day) + GRACE >= GameState.day)

## What a sent guest says on the way in, or "".
static func hello(cid: String) -> String:
	var e := guest_as(cid)
	if e.is_empty():
		return ""
	var says: Array = HELLO if BE().displays().any(func(d): return str(d.cat) == str(e.cat)) else HELLO_GONE
	return _fill(str(says[int(_roll("hello" + cid) * says.size()) % says.size()]), e)

## "Theo's mom may stop by this week. Loves glass and china."
static func promise(e: Dictionary) -> String:
	return "%s may stop by this week. Loves %s." % [who(e), str(BE().things(str(e.cat)))]

## For Dot's ledger, when they came while she was minding: "Theo's coworker came by to see the toys."
static func came_line(cid: String) -> String:
	var e := guest_as(cid)
	return "" if e.is_empty() else "%s came by to see the %s." % [who(e), str(BE().things(str(e.cat)))]

## "Theo's coworker"
static func who(e: Dictionary) -> String:
	return "%s's %s" % [str(e.from), str(e.rel)]
