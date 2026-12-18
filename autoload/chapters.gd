extends RefCounted
## Rework step 15: provenance chapters. Not an autoload: a static helper (CH) over data/chapters.json, the
## same way FR (friendship.gd) and GF (gifts.gd) are.
##   const CH := preload("res://autoload/chapters.gd")
##
## A friend's own story opens through objects: a short ordered chain of chapters, each started by a thing
## from their past (a menu card in a donated cookbook, a letter in a coat pocket, a clock left at the back
## step, the clock again once you've mended it). A chapter is a VN scene (data/story/rw15_chapters.vn) that
## takes the place of a visit with them: when the friend's next chapter is ready and you sit with them at a
## spot it lists (`at`: a day visit's spot or an evening spot), FR.visit_preview plays the chapter instead
## of the tier scene, and FR.commit_visit books it here (complete()): the visit's own warmth and perk as
## usual, plus the chapter's results.
##
## Ready (unmet() empty): the chapters before it are told, and tier / day / after (days since the last one)
## / seen (a visit scene first, so their own scenes keep their order) / flags / item (an object you bring:
## in your stock, mended if asked, off the workshop bench) all hold. The Story section of their People page
## (story_rows) lists the chapters told (their line, by the choices you made), the next one by title once
## you're close enough for it ("something's on his mind" + where, or what it waits on: a few days, the
## mending), and "(more to his story, once we're closer)" before that. FriendChat's cameo carries a little
## letter badge and the slip's visit button reads "Something's on Ike's mind" where it can play now; the
## evening ledger's button carries an "ON HIS MIND" tag.
##
## Results (complete()): warmth (FR.add, never rel), hints the story told (written in, never chatted again),
## an object to hold (inst.ch_hold = the chapter it's for: not for sale, not a gift, not on Swapline or the
## Founders' Day case until that chapter is told; GameState.not_for_sale / is_chapter_held, GF.block_reason),
## an object taken back, an object given (a keepsake), choice defaults (a skipped scene still has an outcome),
## a lasting About line (bio_lines) and the Story section's line. Done = flags.ch_<id> = the day (VN and
## people.json gates read it: `flag:ch_ike_4`). Nothing decays; a held object that went missing is handed
## back on load (heal), so a chapter can't become unreachable.

const FR := preload("res://autoload/friendship.gd")
const DATA_PATH := "res://data/chapters.json"
const SCRIPT := "rw15_chapters"

static var _data: Dictionary = {}

# ============================================================================================
# data
# ============================================================================================
static func defs() -> Dictionary:
	if _data.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
		_data = d if typeof(d) == TYPE_DICTIONARY else {"friends": {}}
	return _data

## Friends with an arc, in the People order.
static func friends() -> Array:
	var f: Dictionary = defs().get("friends", {})
	return FR.friends().filter(func(n): return f.has(str(n)))

static func has_arc(npc: String) -> bool:
	return defs().get("friends", {}).has(npc)

static func arc(npc: String) -> Dictionary:
	return defs().get("friends", {}).get(npc, {})

static func chapters(npc: String) -> Array:
	return arc(npc).get("chapters", [])

static func pron(npc: String) -> String:
	return str(arc(npc).get("pron", "their"))

## A chapter by id ({} if none), and whose it is.
static func find(id: String) -> Dictionary:
	for npc in defs().get("friends", {}).keys():
		for c in chapters(str(npc)):
			if str(c.get("id", "")) == id:
				return c
	return {}

static func npc_of(id: String) -> String:
	for npc in defs().get("friends", {}).keys():
		for c in chapters(str(npc)):
			if str(c.get("id", "")) == id:
				return str(npc)
	return ""

# ============================================================================================
# progress
# ============================================================================================
static func is_done(id: String) -> bool:
	return GameState.flags.has("ch_" + id)

static func done_day(id: String) -> int:
	return int(GameState.flags.get("ch_" + id, -1))

## How many of npc's chapters are told.
static func told(npc: String) -> int:
	var n := 0
	for c in chapters(npc):
		if is_done(str(c.id)):
			n += 1
	return n

static func finished(npc: String) -> bool:
	return has_arc(npc) and told(npc) >= chapters(npc).size()

## npc's next chapter ({} once the arc is told, or none written).
static func current(npc: String) -> Dictionary:
	for c in chapters(npc):
		if not is_done(str(c.id)):
			return c
	return {}

static func _prev(npc: String, ch: Dictionary) -> Dictionary:
	var last: Dictionary = {}
	for c in chapters(npc):
		if str(c.id) == str(ch.get("id", "")):
			return last
		last = c
	return {}

## The held object for chapter `id` in your stock ({} if none).
static func held_for(id: String) -> Dictionary:
	for it in GameState.inventory:
		if it is Dictionary and str(it.get("ch_hold", "")) == id:
			return it
	return {}

static func _item_of(ch: Dictionary) -> Dictionary:
	var need: Dictionary = ch.get("item", {})
	if need.is_empty():
		return {}
	var it := held_for(str(ch.id))
	if it.is_empty():
		for x in GameState.inventory:
			if x is Dictionary and str(x.get("id", "")) == str(need.get("id", "")):
				return x
	return it

## What npc's chapter `ch` still waits on (empty = nothing): "order" (an earlier chapter's untold), "met",
## "tier", "day", "seen", "flags", "after", "item", "bench". Where you are isn't part of it (see ready()).
static func unmet(npc: String, ch: Dictionary) -> Array:
	var out: Array = []
	if ch.is_empty():
		return ["none"]
	var p := _prev(npc, ch)
	if not p.is_empty() and not is_done(str(p.id)):
		out.append("order")
	if not FR.met(npc):
		out.append("met")
	if FR.tier(npc) < int(ch.get("tier", 0)):
		out.append("tier")
	if GameState.day < int(ch.get("day", 0)):
		out.append("day")
	var seen_need: Array = ch.get("seen", [])
	if not seen_need.is_empty():
		var seen: Dictionary = FR.entry(npc).get("vis_seen", {}) if typeof(FR.entry(npc).get("vis_seen", {})) == TYPE_DICTIONARY else {}
		if not seen_need.any(func(l): return seen.has(str(l))):
			out.append("seen")
	for f in ch.get("flags", []):
		var s := str(f)
		var on := FR.flag_on(s.substr(1) if s.begins_with("!") else s)
		if on == s.begins_with("!"):
			out.append("flags")
			break
	if int(ch.get("after", 0)) > 0 and not p.is_empty() and is_done(str(p.id)):
		if GameState.day - done_day(str(p.id)) < int(ch.after):
			out.append("after")
	var need: Dictionary = ch.get("item", {})
	if not need.is_empty():
		var it := _item_of(ch)
		if it.is_empty() or (bool(need.get("repaired", false)) and not bool(it.get("repaired", false))):
			out.append("item")
		elif GameState.is_on_bench(str(it.get("uid", ""))):
			out.append("bench")
	return out

## "done" (arc told / none), "ready" (it can play now, at one of its spots), "waiting" (close enough, but
## a few days / an object still to bring), "locked" (not close enough yet, or their own scenes come first).
static func status(npc: String) -> String:
	var ch := current(npc)
	if ch.is_empty():
		return "done"
	var u := unmet(npc, ch)
	if u.is_empty():
		return "ready"
	for k in u:
		if not str(k) in ["after", "item", "bench"]:
			return "locked"
	return "waiting"

## The chapter that would play on a visit with npc at spot `spot_k` now ({} if none): their next one, ready,
## and set at that spot (`at` lists day and evening spot keys).
static func ready_at(npc: String, spot_k: String) -> Dictionary:
	var ch := current(npc)
	if ch.is_empty() or not unmet(npc, ch).is_empty():
		return {}
	var at: Array = ch.get("at", [])
	if not at.is_empty() and not at.has(spot_k):
		return {}
	return ch

## True when a visit with npc where they are right now (a day visit at scene_key) would be their chapter.
static func ready_here(npc: String, scene_key: String) -> bool:
	if not FR.can_visit(npc, scene_key):
		return false
	return not ready_at(npc, FR.spot_key(npc)).is_empty()

## True when tonight's evening visit with npc would be their chapter.
static func ready_tonight(npc: String) -> bool:
	for o in FR.evening_options():
		if str(o.npc) == npc:
			return not ready_at(npc, str(o.get("spot", ""))).is_empty()
	return false

## "Something's on Ike's mind" (the slip's button, the People page, the list row).
static func on_mind(npc: String) -> String:
	return "Something's on %s mind" % (FR.name_of(npc) + "'s")

# ============================================================================================
# telling a chapter
# ============================================================================================
## A line or a list of {t, if} (the first whose `if` holds; FR.cond_ok: one condition or all of a list).
static func pick_text(v: Variant) -> String:
	if typeof(v) == TYPE_ARRAY:
		for x in v:
			if typeof(x) == TYPE_DICTIONARY:
				if FR.cond_ok(x.get("if", null)):
					return str(x.get("t", ""))
			else:
				return str(x)
		return ""
	return "" if v == null else str(v)

## Books chapter `id` as told (once): its results. Returns {id, title, warm, hold, give, take, toast, tier,
## up} ({} if it was told already or isn't theirs).
static func complete(npc: String, id: String) -> Dictionary:
	var ch := find(id)
	if ch.is_empty() or npc_of(id) != npc or is_done(id):
		return {}
	var res: Dictionary = ch.get("results", {})
	GameState.flags["ch_" + id] = GameState.day
	# a skipped scene (or a sim) still has an outcome
	for d in res.get("defaults", []):
		var any := false
		for k in range(0, (d as Array).size() - 1):
			if FR.flag_on(str(d[k])):
				any = true
		if not any:
			GameState.flags[str(d[-1])] = 1
	var e := FR.entry(npc)
	for h in res.get("hear", []):
		var heard: Array = e.get("heard", [])
		if not heard.has(str(h)):
			heard.append(str(h))
	var out := {"id": id, "npc": npc, "title": str(ch.get("title", "")), "warm": 0, "toast": str(res.get("toast", ""))}
	if res.has("take"):
		var it := held_for(id)
		if it.is_empty():
			it = GameState._find_by_id(str(res.take))
		if not it.is_empty():
			GameState.remove_item(str(it.uid), "chapter:" + npc, str(ch.get("title", "")))
			out["take"] = str(it.id)
	if res.has("hold"):
		out["hold"] = _hold(res.hold)
	if res.has("give"):
		var g: Dictionary = res.give
		var inst := GameState.story_give(str(g.id), "thrift", 0)
		if not inst.is_empty():
			if bool(g.get("keepsake", false)):
				inst["keepsake"] = true
			if g.has("provenance"):
				inst["provenance"] = str(g.provenance)
			inst["from"] = npc
		out["give"] = inst
	var w := int(res.get("warm", 0))
	var r: Dictionary = {}
	if w > 0:
		r = FR.add(npc, w, "chapter:" + str(ch.get("title", "")))
		out["warm"] = w
	out["tier"] = int(r.get("tier", FR.tier(npc)))
	out["up"] = bool(r.get("up", false))
	return out

## Puts a held object into your stock: as it came to you (stopped, grimy), for the chapter ahead.
static func _hold(h: Dictionary) -> Dictionary:
	var inst := GameState.story_give(str(h.id), "thrift", 0)
	if inst.is_empty():
		return {}
	inst["condition"] = int(h.get("condition", inst.get("condition", 60)))
	inst["dirt"] = int(h.get("dirt", inst.get("dirt", 20)))
	inst["repaired"] = false
	inst["ch_hold"] = str(h.get("for", ""))
	if h.has("provenance"):
		inst["provenance"] = str(h.provenance)
	GameState.inventory_changed.emit()
	return inst

## On load: a held object that went missing (a dev preset, a hand-edited save) is handed back, so the chapter
## that needs it can still be told.
static func heal() -> void:
	for npc in defs().get("friends", {}).keys():
		for c in chapters(str(npc)):
			var h: Dictionary = c.get("results", {}).get("hold", {})
			if h.is_empty() or not is_done(str(c.id)):
				continue
			var fid := str(h.get("for", ""))
			if fid == "" or is_done(fid) or not held_for(fid).is_empty():
				continue
			_hold(h)

# ============================================================================================
# provenance objects
# ============================================================================================
## True while inst is held for a chapter not told yet (the clock until you bring it back).
static func is_held(inst: Dictionary) -> bool:
	if inst.is_empty():
		return false
	var f := str(inst.get("ch_hold", ""))
	return f != "" and not is_done(f)

## Why a held object can't be sold or given ("" = it isn't held).
static func block_reason(inst: Dictionary) -> String:
	if not is_held(inst):
		return ""
	var f := str(inst.get("ch_hold", ""))
	var npc := npc_of(f)
	return "Not this one. It's %s's: it goes back to %s." % [FR.name_of(npc), "him" if pron(npc) == "his" else ("her" if pron(npc) == "her" else "them")]

# ============================================================================================
# what the People page shows
# ============================================================================================
## The Story section: one row per chapter told ({n, title, state "done", text}), then the next one:
## "ready" (title + where to find them), "waiting" (title + what it waits on), or "locked" (no title: "more
## to his story, once we're closer"). [] for a friend with no arc.
static func story_rows(npc: String) -> Array:
	var out: Array = []
	if not has_arc(npc):
		return out
	for c in chapters(npc):
		var id := str(c.id)
		if is_done(id):
			out.append({"n": int(c.get("n", 0)), "title": str(c.title), "state": "done", "text": pick_text(c.get("results", {}).get("done", ""))})
			continue
		var st := status(npc)
		var u := unmet(npc, c)
		var row := {"n": int(c.get("n", 0)), "title": str(c.title), "state": st, "text": ""}
		match st:
			"ready":
				row.text = "%s. %s" % [on_mind(npc), str(c.get("where", ""))]
			"waiting":
				var wt: Dictionary = c.get("wait", {})
				var why := "item" if u.has("item") else ("bench" if u.has("bench") else "after")
				row.text = str(wt.get(why, wt.get("after", "In a few days.")))
			_:
				row.title = ""
				row.text = "(more to %s story, once we're closer)" % pron(npc)
		out.append(row)
		break
	return out

## Lasting About lines from the chapters told (by the choices made).
static func bio_lines(npc: String) -> Array:
	var out: Array = []
	for c in chapters(npc):
		if is_done(str(c.id)):
			var t := pick_text(c.get("results", {}).get("bio", ""))
			if t != "":
				out.append(t)
	return out
