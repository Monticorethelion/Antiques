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
##
## Step 15 round 2 (for steps 16-18): how a chapter can start (`how`, default ["visit"]):
##   "visit"  in place of a day or evening visit at a spot in `at` (FR.visit_preview / commit_visit);
##   "chat"   in place, from the chat slip, wherever they are right now if that spot is in `at` (no time to
##            sit needed: Ike at the till, Gus at the sale): in_place(); Visits.play_here(); the chapter's
##            own warmth only, `mins` of the clock (default 60);
##   "enter"  as soon as you arrive at a venue where they are at a spot in `at` (the venue settles, then it
##            plays before any chat: an auction's tailgate, Marisol at the door of a sale): entering().
##   "after"  rw16: once a sale where they are is over (the auction's wrap-up, before the haul: after_here()).
## rw16 round 2: `after_at` (spots where an "after" chapter plays only after the sale, never as a visit, and
## the only spots "after" plays at); a flag gate can read "name>=n"; the story-day guard (story_day(): the
## town's days, a set piece pending, a big beat played today, days 83-84 before free play) holds every
## friend's next chapter, Ike's too: "waiting", the Story row "Not today".
## rw16 (the rest of the cast): `flags` entries can be lists (any one of them), `give` can be a list with
## `if` (give_of), the cast's arcs live in data/story/rw16_chapters.vn (`script`).
## `seen` counts as met once their tier has passed the chapter's (tier >= tier + 1: those scenes are no
## longer offered). An object a chapter holds (results.hold.for) is only ever that instance (held_for):
## a copy you bought never stands in for it, and `take` only takes it. prep() clears a chapter's choice
## flags before it plays (a replay after a background autosave can't leave both set) and sets the scene's
## own flags (chap_eve, chap_spot, chi_* from the object: chi_mend_pro / chi_mend_rough / chi_mend_fine /
## chi_clean); unprep() clears them after. `wait` and `offer` texts can be [{t, if}] like `done`.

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
	if not it.is_empty() or is_held_for_chapter(str(ch.id)):
		# an object a chapter handed you: only that one counts (a copy you bought never stands in)
		return it
	for x in GameState.inventory:
		if x is Dictionary and str(x.get("id", "")) == str(need.get("id", "")) and str(x.get("ch_hold", "")) == "":
			return x
	return {}

## True when an earlier chapter's results hold an object for chapter `id` (so it must be that object).
static func is_held_for_chapter(id: String) -> bool:
	for npc in defs().get("friends", {}).keys():
		for c in chapters(str(npc)):
			if str(c.get("results", {}).get("hold", {}).get("for", "")) == id:
				return true
	return false

## How chapter `ch` can start: "visit" (in place of a visit), "chat" (in place, from the chat slip),
## "enter" (on arriving where they are).
static func ways(ch: Dictionary) -> Array:
	var h: Variant = ch.get("how", ["visit"])
	return h if typeof(h) == TYPE_ARRAY else [str(h)]

## Minutes of the clock a chapter takes when it plays in place (a visit takes the visit's hour).
static func mins(ch: Dictionary) -> int:
	return int(ch.get("mins", 60))

## What npc's chapter `ch` still waits on (empty = nothing): "order" (an earlier chapter's untold), "met",
## "tier", "day", "seen", "flags", "after", "item", "bench", and rw16 round 2 "story" (today belongs to the
## story: story_day()). Where you are isn't part of it (see ready()).
## With `quick` the list can come back short (never empty when it shouldn't be): story_day() walks every beat.
static func unmet(npc: String, ch: Dictionary, quick := false) -> Array:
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
	# their own scenes first, until their tier has passed the chapter's (then those scenes are never offered)
	if not seen_need.is_empty() and FR.tier(npc) < int(ch.get("tier", 0)) + 1:
		var seen: Dictionary = FR.entry(npc).get("vis_seen", {}) if typeof(FR.entry(npc).get("vis_seen", {})) == TYPE_DICTIONARY else {}
		if not seen_need.any(func(l): return seen.has(str(l))):
			out.append("seen")
	for f in ch.get("flags", []):
		# rw16: an entry can be a list: any one of them opens it (Vivian's: the truce or the sketchbook)
		if typeof(f) == TYPE_ARRAY:
			if not FR.gate_open(f):
				out.append("flags")
				break
			continue
		if not FR.gate_open(str(f)):
			out.append("flags")
			break
	if not p.is_empty() and is_done(str(p.id)):
		if int(ch.get("after", 0)) > 0 and GameState.day - done_day(str(p.id)) < int(ch.after):
			out.append("after")
		elif done_day(str(p.id)) == GameState.day:
			# never two of a friend's chapters on one day
			out.append("after")
	var need: Dictionary = ch.get("item", {})
	if not need.is_empty():
		var it := _item_of(ch)
		if it.is_empty() or (bool(need.get("repaired", false)) and not bool(it.get("repaired", false))):
			out.append("item")
		elif GameState.is_on_bench(str(it.get("uid", ""))):
			out.append("bench")
	if not (quick and not out.is_empty()) and story_day() != "":
		out.append("story")
	return out

# ============================================================================================
# rw16 round 2: the story-day guard (every friend's chapters, Ike's too)
# ============================================================================================
## Beats that make a day the story's own: the set pieces (an `event` on the map), the chapter cards and the
## season's last days. A chapter never shares a day with one of these.
const BIG_BEATS := ["ch1_end", "ch2_end", "w12_eve", "finale"]

static var _fs: GDScript = null

static func _sd() -> GDScript:
	return load("res://scenes/hub/story_director.gd")

static func _big(b: Dictionary) -> bool:
	return b.has("event") or b.has("chapter") or BIG_BEATS.has(str(b.get("id", "")))

## Why today belongs to the story, not a friend's chapter ("" = it doesn't): the town's day (the Window
## Walk, Founders' Day: "town"); a set piece still waiting in its window (the Reyes sale weekend, June's
## stand, the teapot listing: "beat"); a big beat played today (a chapter card, the end of a chapter:
## "beat"); the season's last two days, until you've chosen to play on ("finale").
## rw22: a festival (scenes/hub/festivals.gd: Porch Sale Saturday, the Harvest Social, Candle Boats) is a town day
## too while you can still go or once you went (FS.blocks_day; not once it's over unvisited or you've said no):
## with_fest false asks without it (the festival's own guard: a beat day has no festival).
static func story_day(d := -1, with_fest := true) -> String:
	if d < 0:
		d = GameState.day
	if GameState.MS.event_on(d) != "":
		return "town"
	var fp := bool(GameState.flags.get("free_play", false))
	if not fp and d >= 83 and d <= 84:
		return "finale"
	var SD := _sd()
	for b in SD.beats():
		if not _big(b):
			continue
		var at: Variant = GameState.flags.get("beat_%s_at" % str(b.id), null)
		if at != null and int(at) / 1440 == d:
			return "beat"
		if b.has("event") and not SD.seen(b) and d >= int(b.day) and d <= SD._until(b) and d == GameState.day and _cond_light(b):
			return "beat"
	if with_fest:
		if _fs == null:
			_fs = load("res://scenes/hub/festivals.gd")
		if _fs.on(d) != "" and _fs.blocks_day(d):
			return "town"
	return ""

## A beat's `if` without the story director's refresh (that reconciles the Larkspur registry: too heavy for a
## check the People page and the chat slip make every frame they're built).
static func _cond_light(b: Dictionary) -> bool:
	var c := str(b.get("if", ""))
	if c == "":
		return true
	for part in c.split("&&"):
		if not VNParser.eval_cond(part.strip_edges()):
			return false
	return true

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
		if not str(k) in ["after", "item", "bench", "story"]:
			return "locked"
	return "waiting"

## The chapter that would play with npc at spot `spot_k` now ({} if none): their next one, ready, set at
## that spot (`at`: day and evening spot keys) and able to start this way (`how`: "visit" by default).
static func ready_at(npc: String, spot_k: String, way := "visit") -> Dictionary:
	var ch := current(npc)
	if ch.is_empty() or not ways(ch).has(way) or not unmet(npc, ch, true).is_empty():
		return {}
	var at: Array = ch.get("at", [])
	if not at.is_empty() and not at.has(spot_k):
		return {}
	# rw16 round 2: a spot in `after_at` is the end of a sale there: the chapter plays only "after" at it
	# (Gus's loading dock is never an ordinary visit on the tailgate mid-sale), and "after" only plays there
	var aft: Array = ch.get("after_at", [])
	if way == "after":
		if not aft.is_empty() and not aft.has(spot_k):
			return {}
	elif aft.has(spot_k):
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

## Why npc can't sit down to a chapter in place here ("" = they can): met and not a rival, here at a spot
## the chapter lists, time left for it, not mid-shift. (rw16: "after" a sale it plays whatever the hour:
## the sale is over and the clock only runs on to the end of the day.)
static func _place_block(npc: String, scene_key: String, ch: Dictionary, way := "") -> String:
	if not FR.is_friend(npc) or not FR.met(npc) or FR.tier(npc) < 0:
		return "not_met"
	if not FR.here(npc, scene_key):
		return "not_here"
	if way != "after" and GameState.minutes_left_today() < mins(ch):
		return "late"
	if GameState.tending_booth:
		return "shift"
	return ""

## The chapter npc would tell in place here, from the chat slip ({} if none): "chat" in its `how`, ready,
## and their spot right now in its `at`.
static func in_place(npc: String, scene_key: String) -> Dictionary:
	var ch := ready_at(npc, FR.spot_key(npc), "chat")
	if ch.is_empty() or _place_block(npc, scene_key, ch) != "":
		return {}
	return ch

## Friends here with a chapter to tell in place ("chat").
static func in_place_at(scene_key: String) -> Array:
	return FR.friends().filter(func(n): return not in_place(str(n), scene_key).is_empty())

## The chapter that plays as you arrive at scene_key ({npc, ch}, or {}): "enter" in its `how`, the friend
## here at a spot it lists, ready.
static func entering(scene_key: String) -> Dictionary:
	for npc in FR.friends():
		var ch := ready_at(str(npc), FR.spot_key(str(npc)), "enter")
		if not ch.is_empty() and _place_block(str(npc), scene_key, ch) == "":
			return {"npc": str(npc), "ch": ch}
	return {}

## rw16: the chapter that plays once a sale here is over ({npc, ch}, or {}): "after" in its `how`, the friend
## here at a spot it lists, ready (the auction's wrap-up: Gus's loading dock once the last unit's sold).
static func after_here(scene_key: String) -> Dictionary:
	for npc in FR.friends():
		var ch := ready_at(str(npc), FR.spot_key(str(npc)), "after")
		if not ch.is_empty() and _place_block(str(npc), scene_key, ch, "after") == "":
			return {"npc": str(npc), "ch": ch}
	return {}

## Minutes a chapter takes in place, never past nine (an "after" chapter late in the day just ends it).
static func mins_now(ch: Dictionary) -> int:
	return clampi(mins(ch), 0, maxi(0, GameState.minutes_left_today()))

## Their line on the chat slip when chapter `ch` is ready ("" = their spot's usual offer).
static func offer(ch: Dictionary) -> String:
	return pick_text(ch.get("offer", ""))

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

## The flags a chapter's choices set (its `defaults` lists).
static func choice_flags(ch: Dictionary) -> Array:
	var out: Array = []
	for d in ch.get("results", {}).get("defaults", []):
		for k in range(0, (d as Array).size() - 1):
			if not out.has(str(d[k])):
				out.append(str(d[k]))
	return out

## The Story row on a day that belongs to the story (story_day()).
const STORY_WAIT := "Not today: the town's got other things on. Another day."

const SCENE_FLAGS := ["chap_eve", "chap_spot", "chi_mend_pro", "chi_mend_rough", "chi_mend_fine", "chi_clean"]

## Before chapter `ch` plays: its choice flags cleared (a replay after a background autosave mid-scene
## can't leave both answers set), and the scene's own flags: chap_eve (an evening), chap_spot (the spot
## key it plays at), and from the object it wants (chi_*): mended by the restorer / a rough job (a botch:
## repair quality under a third) / a fine one (0.72+), and cleaned (dirt 15 or less).
static func prep(npc: String, ch: Dictionary, evening := false, spot_k := "") -> void:
	for f in choice_flags(ch):
		GameState.flags.erase(f)
	unprep()
	GameState.flags["chap_eve"] = 1 if evening else 0
	GameState.flags["chap_spot"] = spot_k
	var it := _item_of(ch)
	if not it.is_empty():
		var q := float(it.get("repair_quality", 0.6))
		GameState.flags["chi_mend_pro"] = 1 if bool(it.get("repair_pro", false)) else 0
		GameState.flags["chi_mend_rough"] = 1 if not bool(it.get("repair_pro", false)) and (bool(it.get("repair_botched", false)) or q < 0.32) else 0
		GameState.flags["chi_mend_fine"] = 1 if bool(it.get("repair_pro", false)) or q >= 0.72 else 0
		GameState.flags["chi_clean"] = 1 if int(it.get("dirt", 0)) <= 15 else 0

## After a chapter has played: the scene's own flags go (its choices stay).
static func unprep() -> void:
	for f in SCENE_FLAGS:
		GameState.flags.erase(f)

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
		if it.is_empty() and not is_held_for_chapter(id):
			it = _item_of(ch) if not ch.get("item", {}).is_empty() else GameState._find_by_id(str(res.take))
		if not it.is_empty():
			GameState.remove_item(str(it.uid), "chapter:" + npc, str(ch.get("title", "")))
			out["take"] = str(it.id)
	if res.has("hold"):
		out["hold"] = _hold(res.hold)
	var g: Dictionary = give_of(ch)
	if not g.is_empty():
		var inst := GameState.story_give(str(g.id), "thrift", 0)
		if not inst.is_empty():
			if bool(g.get("keepsake", false)):
				inst["keepsake"] = true
				# a keepsake comes to you as they give it: clean, whole, known (nothing for the bench to do)
				inst["dirt"] = 0
				inst["condition"] = maxi(int(inst.get("condition", 0)), 95)
				inst["repaired"] = true
				inst["cleaned"] = true
				var mv := ItemDB.market_value(inst)
				inst["appraised"] = true
				inst["est_low"] = maxi(1, int(round(mv * 0.9)))
				inst["est_high"] = maxi(int(inst.est_low) + 1, int(round(mv * 1.1)))
			if g.has("provenance"):
				inst["provenance"] = pick_text(g.provenance)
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

## rw16: what chapter `ch` gives: results.give is one {id, keepsake, provenance} or a list of them with
## `if` (the first that holds: Dot's hen if you took it, else her first ticket). provenance can be [{t, if}].
static func give_of(ch: Dictionary) -> Dictionary:
	var g: Variant = ch.get("results", {}).get("give", {})
	if typeof(g) == TYPE_ARRAY:
		for x in g:
			if typeof(x) == TYPE_DICTIONARY and FR.cond_ok(x.get("if", null)):
				return x
		return {}
	return g if typeof(g) == TYPE_DICTIONARY else {}

## Every item a chapter could give (for data checks): the one, or each of the list.
static func give_ids(ch: Dictionary) -> Array:
	var g: Variant = ch.get("results", {}).get("give", {})
	var out: Array = []
	for x in (g if typeof(g) == TYPE_ARRAY else [g]):
		if typeof(x) == TYPE_DICTIONARY and x.has("id"):
			out.append(str(x.id))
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
				row.text = "%s. %s" % [on_mind(npc), pick_text(c.get("where", ""))]
			"waiting":
				var wt: Dictionary = c.get("wait", {})
				var why := "item" if u.has("item") else ("bench" if u.has("bench") else "after")
				var wtxt := pick_text(wt.get(why, wt.get("after", "")))
				if u.size() == 1 and u[0] == "story":
					# only the story-day guard: a quiet word, not the chapter's own wait line
					wtxt = STORY_WAIT
				row.text = wtxt if wtxt != "" else "In a few days."
			_:
				row.title = ""
				if u.has("tier") or u.has("met"):
					row.text = "(more to %s story, once we're closer)" % pron(npc)
				elif u.has("seen"):
					row.text = "(more to %s story, next time we sit a while)" % pron(npc)
				else:
					row.text = "(more to %s story, in time)" % pron(npc)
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
