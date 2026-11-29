extends "res://tools/test_base.gd"
## P7: proofreading pass over every customer line. Renders each line of data/customers.json (and the
## generic fallbacks) through every substitution path with EVERY item in the catalogue, every set and
## every request condition, and rejects broken output: leftover {placeholders}, literal asterisks,
## doubled/clashing articles ("this The ...", "the The ...", "a A ..."), unbalanced BBCode, and
## system text ("Request:", "reward", "·") in a character's mouth.
## Run: tools/test.sh tests/p7_lines_test.gd

const BL := preload("res://scenes/booth/booth_logic.gd")

## case-sensitive: an article/demonstrative in front of a name that brings its own ("this The Key...")
const BAD := ["this The ", "the The ", "The The ", "a The ", "an The ", "a A ", "an A ", "A A ",
	"the the ", "the a ", "proper the ", "this [i]The ", "the [i]The ", "the [i]A ", "this [i]A ", "a [i]The", "a [i]A ",
	"  ", " .", " ,", "..,", "·", "Request:", " reward, by "]

var _n := 0
var _fails := 0

func _check_text(where: String, t: String) -> void:
	_n += 1
	var bad := ""
	if t.find("{") >= 0 or t.find("}") >= 0:
		bad = "placeholder left"
	elif t.find("*") >= 0:
		bad = "literal asterisk"
	elif t.count("[i]") != t.count("[/i]") or t.count("[b]") != t.count("[/b]"):
		bad = "unbalanced bbcode"
	elif t.strip_edges() == "":
		bad = "empty"
	else:
		for b in BAD:
			if t.find(b) >= 0:
				bad = "contains '%s'" % b
				break
	if bad != "":
		_fails += 1
		if _fails <= 25:
			check(false, "%s: %s -> %s" % [where, bad, t])

func run() -> void:
	GameState.load_preset("midgame")
	var rng := RandomNumberGenerator.new()
	var ids: Array = ItemDB.all_ids()
	# the longest names first, so they always get exercised
	ids.sort_custom(func(a, b): return str(ItemDB.get_def(a).get("name", "")).length() > str(ItemDB.get_def(b).get("name", "")).length())
	var keys := {}
	for k in BL.GENERIC_LINES:
		keys[k] = true
	for cid in BL.defs():
		for k in BL.cdef(cid).get("lines", {}):
			keys[k] = true
	for cid in BL.defs():
		for key in keys:
			for raw in BL.lines_for(str(cid), str(key)):
				var t0 := str(raw)
				check(t0.find("this {item}") < 0 and t0.find("the {item}") < 0 and t0.find("a {item}") < 0, "%s.%s avoids bare {item} after a determiner" % [cid, key])
				for id in ids:
					var s := BL.item_words(str(id))
					s["price"] = "$1,250"
					s["why"] = "it's been knocked about"
					for sid in ItemDB.sets():
						var sw := BL.set_words(str(sid))
						for k in sw:
							s[k] = sw[k]
						if t0.find("set}") < 0:
							break
						_check_text("%s.%s[%s/%s]" % [cid, key, id, sid], BL.fill(t0, s))
					if t0.find("set}") >= 0:
						continue
					for minc in [70, 82, 92]:
						var rs := BL.request_subs({"id": str(id), "reward": 145, "deadline": GameState.day + 3, "min_condition": minc})
						for k in rs:
							s[k] = rs[k]
						_check_text("%s.%s[%s]" % [cid, key, id], BL.fill(t0, s))
						if t0.find("cond_s") < 0:
							break
	# every haggle story / tactic reply is plain prose
	for cid in BL.defs():
		for k in BL.cdef(cid).get("stories", {}):
			_check_text("%s.story.%s" % [cid, k], BL.emph(str(BL.cdef(cid).stories[k])))
	# "read them" tells (per customer + generic) and every story pitch the player can make
	for cid in BL.defs():
		var tl: Dictionary = BL.cdef(cid).get("tells", {})
		for kind in ["high", "room", "tight"]:
			check(tl.has(kind), "%s has a '%s' tell" % [cid, kind])
			for raw in (tl.get(kind, []) as Array) + (BL.GENERIC_TELLS[kind] as Array):
				for id in ids:
					var s := BL.item_words(str(id))
					s["name"] = BL.cname(str(cid))
					_check_text("%s.tell.%s[%s]" % [cid, kind, id], BL.fill(str(raw), s))
	for id in ids:
		_check_text("pitch[%s]" % id, BL.story_pitch({"id": id}))
	# emphasis renders as BBCode, never as literal asterisks
	eq(BL.emph("Now *that* is nice"), "Now [i]that[/i] is nice", "emphasis -> italics")
	eq(BL.item_words("merriweather_vol1").the_item, "[i]The Key Beneath the Moon[/i]", "book titles keep their own article")
	eq(BL.item_words("postcard_falls").the_item, "the Falls postcard", "postcards are said naturally")
	eq(BL.item_words("enamel_coffee_pot").an_item, "a Speckled Enamel Coffee Pot", "a/an")
	eq(BL.item_words("oval_portrait").an_item, "an Oval Portrait of a Lady", "an before vowels")
	eq(BL.set_words("larkspur").the_set, "the Larkspur Set", "set names don't double 'the'")
	print("proofread %d rendered lines, %d problems" % [_n, _fails])
	check(_fails == 0, "no broken lines (%d of %d)" % [_fails, _n])
	check(_n > 5000, "rendered a lot of lines (%d)" % _n)
