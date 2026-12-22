extends RefCounted
## Stacks (2026-12-22): matching pieces share one display spot: saucers on saucers, a teacup on its saucer,
## bowls inside bowls, tables under tables, a train coupled up. Which pieces go together is data/stacks.json;
## the drawing is stack_art.gd, the sheet you manage one from is stack_sheet.gd.
##
## A stack is ONE display to shoppers: GameState.booth[slot] still names a single piece, the stack's face (the
## top one, and the one that sells next). The rest wait under it. Pieces keep their own tag, condition and
## grime. How a stack sells is up to the player, stack by stack:
##   whole = false  one at a time, from the top, each at its own tag (how every stack starts)
##   whole = true   only as a lot, at one tag for everything (booth_logic.gd bundle / ask_of / sell_bundle)
##
## Kept in GameState.flags["stacks"]: [{slot, uids: [bottom..top], whole, ask}] (ask: the lot's tag set by hand,
## 0 = follow the pieces). A save from before stacks simply has none. Every way a piece can leave the shelf goes
## through remove(), so the next one down comes to the top.

const KEY := "stacks"
const PATH := "res://data/stacks.json"

static var _groups: Dictionary = {}

static func groups() -> Dictionary:
	if _groups.is_empty() and FileAccess.file_exists(PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if typeof(d) == TYPE_DICTIONARY:
			_groups = d.get("groups", {})
	return _groups

# ---------------------------------------------------------------------------------------- what goes together
## The group these item ids can form together ("" if they can't): the first that fits in stacks.json.
static func group_for(ids: Array) -> String:
	if ids.size() < 2:
		return ""
	for gid in groups():
		var g: Dictionary = groups()[gid]
		var its: Array = g.get("items", [])
		if ids.size() > int(g.get("max", 2)) or not ids.all(func(i): return its.has(i)):
			continue
		var kinds := {}
		for i in ids:
			kinds[i] = true
		match str(g.get("kind", "same")):
			"same":
				if kinds.size() == 1:
					return str(gid)
			"set":
				if kinds.size() == ids.size():
					return str(gid)
			_:
				return str(gid)
	return ""

## True if a piece stacks with anything at all.
static func stackable(id: String) -> bool:
	for gid in groups():
		if (groups()[gid].get("items", []) as Array).has(id):
			return true
	return false

static func group_of(st: Dictionary) -> Dictionary:
	return groups().get(group_for(ids_of(st.get("uids", []))), {})

static func ids_of(uids: Array) -> Array:
	return uids.map(func(u): return str(GameState.get_item(str(u)).get("id", "")))

# ---------------------------------------------------------------------------------------- the stacks on show
static func all() -> Array:
	var l = GameState.flags.get(KEY, null)
	return l if typeof(l) == TYPE_ARRAY else []

## The stack a piece is in, or {}.
static func of(uid: String) -> Dictionary:
	for st in all():
		if (st.uids as Array).has(uid):
			return st
	return {}

static func at(slot: int) -> Dictionary:
	for st in all():
		if int(st.slot) == slot:
			return st
	return {}

## Everything standing on a spot, bottom to top (one uid for a piece on its own, [] for an empty spot).
static func uids_at(slot: int) -> Array:
	var st := at(slot)
	if not st.is_empty():
		return (st.uids as Array).duplicate()
	if slot < 0 or slot >= GameState.booth.size() or GameState.booth[slot] == null or str(GameState.booth[slot]) == "":
		return []
	return [str(GameState.booth[slot])]

## The pieces that sell together with this one: the whole stack, if `uid` is the face of one sold only as a
## lot. [] for anything that sells on its own.
static func lot(uid: String) -> Array:
	var l := all()
	if l.is_empty():
		return []
	for st in l:
		if bool(st.get("whole", false)) and str((st.uids as Array)[-1]) == uid:
			return (st.uids as Array).duplicate()
	return []

## Would `inst` join what's on this spot? (What the spot itself can hold is booth_logic.gd's business.)
static func can_join(slot: int, inst: Dictionary) -> bool:
	var uids := uids_at(slot)
	if uids.is_empty() or inst.is_empty() or uids.has(str(inst.get("uid", ""))):
		return false
	return group_for(ids_of(uids) + [str(inst.get("id", ""))]) != ""

## Adds a piece to whatever's on the spot. In a set the order is fixed (the big bowl stays outside), so the
## new piece finds its own place. A lot's hand-set tag was for the old lot: it's forgotten.
static func add(slot: int, uid: String) -> bool:
	var inst: Dictionary = GameState.get_item(uid)
	if not can_join(slot, inst):
		return false
	remove(uid)
	var uids := uids_at(slot)
	uids.append(uid)
	var g: Dictionary = groups()[group_for(ids_of(uids))]
	if str(g.kind) == "set":
		var order: Array = g.items
		uids.sort_custom(func(a, b): return order.find(str(GameState.get_item(a).id)) < order.find(str(GameState.get_item(b).id)))
	var st := at(slot)
	if st.is_empty():
		st = {"slot": slot, "uids": uids, "whole": false, "ask": 0}
		if typeof(GameState.flags.get(KEY, null)) != TYPE_ARRAY:
			GameState.flags[KEY] = []
		(GameState.flags[KEY] as Array).append(st)
	st["uids"] = uids
	st["ask"] = 0
	GameState.booth[slot] = str(uids[-1])
	return true

## Takes one piece off the shelves, wherever it is in a stack; the next one down becomes the face. Returns the
## spot it was on, or -1. A stack of one is just a piece again.
static func remove(uid: String) -> int:
	var st := of(uid)
	if st.is_empty():
		var at_slot := -1
		for i in GameState.booth.size():
			if str(GameState.booth[i]) == uid:
				GameState.booth[i] = ""
				at_slot = i
		return at_slot
	var slot := int(st.slot)
	(st.uids as Array).erase(uid)
	st["ask"] = 0
	GameState.booth[slot] = str((st.uids as Array)[-1]) if not (st.uids as Array).is_empty() else ""
	if (st.uids as Array).size() < 2:
		all().erase(st)
	return slot

## Clears a spot: everything on it comes down. Returns what did.
static func clear(slot: int) -> Array:
	var out := uids_at(slot)
	var st := at(slot)
	if not st.is_empty():
		all().erase(st)
	if slot >= 0 and slot < GameState.booth.size():
		GameState.booth[slot] = ""
	return out

## Swaps what's on two spots (either may be empty), stacks and all.
static func swap(a: int, b: int) -> void:
	var sa := at(a)
	var sb := at(b)
	if not sa.is_empty():
		sa["slot"] = b
	if not sb.is_empty():
		sb["slot"] = a
	var t = GameState.booth[a]
	GameState.booth[a] = GameState.booth[b]
	GameState.booth[b] = t

## True if a piece is the kind that goes on this stack, but there's no room (or the set has that one already).
static func full_for(uids: Array, inst: Dictionary) -> bool:
	return (groups().get(group_for(ids_of(uids)), {}).get("items", []) as Array).has(str(inst.get("id", "")))

## Puts back a copy of all() (booth.gd tries out "Fill the shelves" and then undoes it).
static func restore(l: Array) -> void:
	if l.is_empty():
		GameState.flags.erase(KEY)
	else:
		GameState.flags[KEY] = l

static func set_whole(slot: int, on: bool) -> void:
	var st := at(slot)
	if not st.is_empty():
		st["whole"] = on
		st["ask"] = 0

## Puts the record straight with the shelves and the stock: pieces that are gone, on the bench, listed or held
## back drop out, a stack whose spot now shows something else is forgotten.
static func heal() -> void:
	var l := all()
	if l.is_empty():
		return
	var seen := {}
	for st in l.duplicate():
		if typeof(st) != TYPE_DICTIONARY or typeof(st.get("uids", null)) != TYPE_ARRAY:
			l.erase(st)
			continue
		var slot := int(st.get("slot", -1))
		var ok := slot >= 0 and slot < GameState.booth.size() and not seen.has(slot)
		var uids: Array = (st.uids as Array).map(func(u): return str(u))
		st["uids"] = uids
		if not ok or not (str(GameState.booth[slot]) == "" or uids.has(str(GameState.booth[slot]))):
			l.erase(st)
			continue
		seen[slot] = true
		var keep := uids.filter(func(u):
			var it: Dictionary = GameState.get_item(u)
			return not it.is_empty() and not GameState.not_for_sale(it) and not GameState.is_on_bench(u) and not _elsewhere(u, slot))
		if keep.size() != uids.size():
			st["uids"] = keep
			st["ask"] = 0
		GameState.booth[slot] = str(keep[-1]) if not keep.is_empty() else ""
		if keep.size() < 2 or group_for(ids_of(keep)) == "":
			l.erase(st)

## On show at another spot, or for sale on Swapline.
static func _elsewhere(uid: String, slot: int) -> bool:
	for i in GameState.booth.size():
		if i != slot and str(GameState.booth[i]) == uid:
			return true
	for li in GameState.listings:
		if str(li.get("uid", "")) == uid and not bool(li.get("sold", false)) and not bool(li.get("closed", false)):
			return true
	return false

# ---------------------------------------------------------------------------------------- words
## "4 Bluebird saucers", "Harvest bowls, set of 4", "Bluebird teacup and saucer".
static func title(uids: Array) -> String:
	var g: Dictionary = groups().get(group_for(ids_of(uids)), {})
	var noun := str(g.get("noun", "pieces"))
	noun = noun.substr(0, 1).to_upper() + noun.substr(1)
	if bool(g.get("one", false)):
		return noun
	if str(g.get("kind", "")) == "set":
		return "%s, set of %d" % [noun, uids.size()] if uids.size() == (g.items as Array).size() else "%s, %d of %d" % [noun, uids.size(), (g.items as Array).size()]
	return "%s, stack of %d" % [noun, uids.size()]

## How a customer says it: the same keys as booth_logic.gd item_words.
static func words(uids: Array) -> Dictionary:
	var g: Dictionary = groups().get(group_for(ids_of(uids)), {})
	var noun := str(g.get("noun", "pieces"))
	var bare := noun if bool(g.get("one", false)) else "%s of %d %s" % ["set" if str(g.get("kind", "")) == "set" else "stack", uids.size(), noun]
	return {"item": bare, "the_item": "the " + bare, "The_item": "The " + bare, "an_item": "a " + bare, "An_item": "A " + bare}
