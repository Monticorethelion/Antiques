extends RefCounted
## Rework step 12: visible friendship. Not an autoload: a static helper over GameState.friendship (saved)
## and GameState.relationships (the old whole-step ints, still the truth for rel()).
##   const FR := preload("res://autoload/friendship.gd")   (GameState wraps the common calls)
##
## Points: 10 friendship points = one old `rel` step. points(npc) = relationships[npc] * 10 + bits, where
## `bits` (0..9) is the remainder kept in GameState.friendship[npc]. So every old threshold keeps its
## meaning (June's and Marisol's >= 5 = 50 points = the Friend tier; ending/story checks on rel: too), and
## anything that writes relationships directly (presets, shot scripts) moves the points with it.
## add(npc, n, why) moves points (GameState.add_rel(npc, d) is add(npc, d * 10) for the main friends) and
## keeps a short history [{d, n, why}].
##
## Tiers (tier_of(points)): -1 below 0 (Vivian's "Rival"; anyone else "On the outs"), then
##   0 Acquaintance, 1 Friendly (20), 2 Friend (50), 3 Close friend (100), 4 Kindred spirit (160).
## A tier above any reached before raises GameState.friendship_tier_up(npc, tier) (the hub's FriendChat
## toasts it) and leaves that person a tier-up line for the next encounter. Nothing decays; a story
## choice that costs friendship can drop the tier, and climbing back doesn't toast twice.
##
## Daily chat (chat(npc)): once a day per person when you visit where they are (here(npc, scene_key),
## from data/people.json "where"): the pending tier-up line first, else a hint line (likes / mentions)
## not yet heard at or below their tier (it's written into the People page), else rotating small talk;
## each chat is worth that person's chat_pts (3-5 points).
## Hints (hints(npc, "likes"|"mentions")): known once heard in a chat, or once you're a tier past it.
## Step 14 gift tastes read likes' cats / items / makers / sets; step 13 extends "where".

const TIER_PTS := [0, 20, 50, 100, 160]
const TIER_NAMES := ["Acquaintance", "Friendly", "Friend", "Close friend", "Kindred spirit"]
const RIVAL_NAME := "On the outs"
const HIST_MAX := 24
const DATA_PATH := "res://data/people.json"

static var _data: Dictionary = {}

# ============================================================================================
# data
# ============================================================================================
static func defs() -> Dictionary:
	if _data.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
		_data = d if typeof(d) == TYPE_DICTIONARY else {"order": [], "people": {}}
	return _data

static func friends() -> Array:
	return defs().get("order", [])

static func is_friend(npc: String) -> bool:
	return defs().get("people", {}).has(npc)

static func def(npc: String) -> Dictionary:
	return defs().get("people", {}).get(npc, {})

static func name_of(npc: String) -> String:
	return str(cast_def(npc).get("name", npc.capitalize()))

static var _cast_cache: Dictionary = {}
static func _cast() -> Dictionary:
	if _cast_cache.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/cast.json"))
		_cast_cache = d if typeof(d) == TYPE_DICTIONARY else {}
	return _cast_cache

static func cast_def(npc: String) -> Dictionary:
	return _cast().get(npc, {})

## The saved state for one friend (created on first use; `best` starts at the tier they're at now, so a
## preset or an old save never toasts for tiers it already had).
static func entry(npc: String) -> Dictionary:
	var fs: Dictionary = GameState.friendship
	if not fs.has(npc) or typeof(fs[npc]) != TYPE_DICTIONARY:
		fs[npc] = {"bits": 0, "best": tier_of(int(GameState.relationships.get(npc, 0)) * 10), "tierup": -9,
			"chat_day": -1, "chat_i": 0, "last": "", "heard": [], "hist": []}
	return fs[npc]

## After something set relationships wholesale (a dev preset): what they're at now isn't news.
static func reset_best() -> void:
	for npc in friends():
		var e := entry(str(npc))
		e["best"] = tier(str(npc))
		e["tierup"] = -9

## A save from before step 12 (or a new game): an entry for every friend, at the tier they're at.
static func migrate() -> void:
	if typeof(GameState.friendship) != TYPE_DICTIONARY:
		GameState.friendship = {}
	for npc in friends():
		entry(str(npc))
	GameState.friendship["v"] = 1

# ============================================================================================
# points & tiers
# ============================================================================================
static func points(npc: String) -> int:
	var b := 0
	if GameState.friendship.has(npc) and typeof(GameState.friendship[npc]) == TYPE_DICTIONARY:
		b = int(GameState.friendship[npc].get("bits", 0))
	return int(GameState.relationships.get(npc, 0)) * 10 + b

static func tier_of(p: int) -> int:
	if p < 0:
		return -1
	var t := 0
	for i in TIER_PTS.size():
		if p >= TIER_PTS[i]:
			t = i
	return t

static func tier(npc: String) -> int:
	return tier_of(points(npc))

static func tier_name(npc: String, t := -99) -> String:
	if t == -99:
		t = tier(npc)
	if t < 0:
		return str(def(npc).get("rival_name", RIVAL_NAME))
	return TIER_NAMES[clampi(t, 0, TIER_NAMES.size() - 1)]

## Points needed for the next tier (or -1 at the top).
static func next_at(npc: String) -> int:
	var t := tier(npc)
	if t + 1 >= TIER_PTS.size():
		return -1
	return TIER_PTS[maxi(t + 1, 0)]

## 0..1 through the current tier (1.0 at the top; the rival band fills toward 0 points).
static func progress(npc: String) -> float:
	var p := points(npc)
	var t := tier(npc)
	if t < 0:
		return clampf(1.0 + float(p) / 40.0, 0.0, 0.95)
	if t + 1 >= TIER_PTS.size():
		return 1.0
	return clampf(float(p - TIER_PTS[t]) / float(TIER_PTS[t + 1] - TIER_PTS[t]), 0.0, 1.0)

## Moves npc's friendship by n points (10 = one old rel step). Returns {tier, old, up:bool}.
static func add(npc: String, n: int, why := "") -> Dictionary:
	var e := entry(npc)
	var old := tier(npc)
	var total := points(npc) + n
	GameState.relationships[npc] = floori(total / 10.0)
	e["bits"] = posmod(total, 10)
	if n != 0:
		var h: Array = e.get("hist", [])
		h.append({"d": GameState.day, "n": n, "why": why})
		while h.size() > HIST_MAX:
			h.pop_front()
		e["hist"] = h
	var t := tier(npc)
	var up := t > old and t > int(e.get("best", -9))
	# out of the rival band: news once, even if they were an acquaintance before they fell out
	if t > old and old < 0 and t >= 0 and not bool(e.get("unrivalled", false)):
		up = true
	if t >= 0 and old < 0:
		e["unrivalled"] = true
	if t > int(e.get("best", -9)):
		e["best"] = t
	if up:
		e["tierup"] = t
		GameState.friendship_tier_up.emit(npc, t)
	return {"tier": t, "old": old, "up": up}

static func history(npc: String) -> Array:
	return entry(npc).get("hist", [])

## The tier waiting for its line on the next encounter (or -9).
static func pending_tierup(npc: String) -> int:
	return int(entry(npc).get("tierup", -9))

static func toast_text(npc: String, t: int) -> String:
	var nm := name_of(npc)
	match t:
		0: return "%s: not rivals any more" % nm
		1: return "%s: you're on friendly terms now" % nm
		2: return "%s: you're Friends now" % nm
		3: return "%s: you're Close friends now" % nm
		4: return "%s: kindred spirits now" % nm
	return "%s: %s" % [nm, tier_name(npc, t)]

# ============================================================================================
# where they are, and the daily chat
# ============================================================================================
static func met(npc: String) -> bool:
	var f := str(def(npc).get("met_flag", ""))
	return f == "" or bool(GameState.flags.get(f, false))

## True when npc is at this scene (Router key: booth, venue_thrift, ...) today.
static func here(npc: String, scene_key: String) -> bool:
	for w in def(npc).get("where", []):
		if str(w.get("venue", "")) != scene_key:
			continue
		var days = w.get("days", "every")
		if typeof(days) == TYPE_ARRAY:
			var wd: String = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][GameState.weekday_index()]
			if days.has(wd):
				return true
		elif str(days) == "open":
			if GameState.venue_open(scene_key):
				return true
		else:
			return true
	return false

## Friends you can chat with at this scene right now (met, here, not chatted with today).
static func friends_at(scene_key: String) -> Array:
	var out: Array = []
	for npc in friends():
		if here(str(npc), scene_key) and met(str(npc)) and can_chat(str(npc)):
			out.append(str(npc))
	return out

static func can_chat(npc: String) -> bool:
	return int(entry(npc).get("chat_day", -1)) != GameState.day

static func band(t: int) -> String:
	if t < 0:
		return "rival"
	if t <= 1:
		return "low"
	if t == 2:
		return "mid"
	return "high"

## Today's chat with npc: {npc, name, text, kind: "tierup"|"hint"|"chat", hint_id, hint_kind, points,
## tier, up (the chat itself raised a tier)}; {} when you've already talked today.
static func chat(npc: String, where := "") -> Dictionary:
	if not is_friend(npc) or not can_chat(npc):
		return {}
	var e := entry(npc)
	var d := def(npc)
	e["chat_day"] = GameState.day
	var t := tier(npc)
	var out := {"npc": npc, "name": name_of(npc), "text": "", "kind": "chat", "hint_id": "", "hint_kind": "", "tier": t}
	var pend := int(e.get("tierup", -9))
	if pend > -9:
		var tl: Dictionary = d.get("tierup", {})
		out.text = str(tl.get(str(pend), ""))
		out.kind = "tierup"
		e["tierup"] = -9
	if out.text == "" and str(e.get("last", "")) != "hint":
		var h := _next_hint(npc, int(e.get("chat_i", 0)))
		if not h.is_empty():
			out.text = str(h.said)
			out.kind = "hint"
			out.hint_id = str(h.id)
			out.hint_kind = str(h.kind)
			(e["heard"] as Array).append(str(h.id))
	if out.text == "":
		var lines: Dictionary = d.get("chat", {})
		var pool: Array = lines.get(band(t), lines.get("low", []))
		if pool.is_empty():
			pool = lines.get("low", ["Hello."])
		var i := int(e.get("chat_i", 0))
		out.text = str(pool[i % pool.size()])
		out.kind = "chat"
	e["chat_i"] = int(e.get("chat_i", 0)) + 1
	e["last"] = out.kind
	var pts := int(d.get("chat_pts", 4))
	out["points"] = pts
	var r := add(npc, pts, "chat" + (":" + where if where != "" else ""))
	out["up"] = r.up
	out["tier"] = r.tier
	return out

## The next hint worth saying: one of their current tier not heard yet (the lower tiers' are written in
## already); likes and mentions take turns.
static func _next_hint(npc: String, i: int) -> Dictionary:
	var t := tier(npc)
	var heard: Array = entry(npc).get("heard", [])
	var kinds := ["likes", "mentions"] if i % 2 == 0 else ["mentions", "likes"]
	var best: Dictionary = {}
	for k in kinds:
		for h in def(npc).get(k, []):
			# not above their tier, not said before, and not already written in (a tier past it)
			if int(h.get("tier", 0)) > t or heard.has(str(h.get("id", ""))) or t > int(h.get("tier", 0)):
				continue
			if best.is_empty() or int(h.get("tier", 0)) < int(best.get("tier", 0)):
				best = h.duplicate()
				best["kind"] = k
	return best

# ============================================================================================
# what the People page shows
# ============================================================================================
## Bio lines in the player's handwriting, up to the current tier (a rival's own line stays: how you met).
static func bio(npc: String) -> Array:
	var t := tier(npc)
	var out: Array = []
	for b in def(npc).get("bio", []):
		if int(b.get("tier", 0)) <= maxi(t, 0):
			out.append(str(b.get("text", "")))
	return out

static func is_known(npc: String, h: Dictionary) -> bool:
	if (entry(npc).get("heard", []) as Array).has(str(h.get("id", ""))):
		return true
	return tier(npc) > int(h.get("tier", 0))

## Every hint of a kind ("likes" | "mentions") with known:bool, in data order.
static func hints(npc: String, kind: String) -> Array:
	var out: Array = []
	for h in def(npc).get(kind, []):
		var x: Dictionary = h.duplicate()
		x["known"] = is_known(npc, h)
		out.append(x)
	return out

static func known_hints(npc: String, kind: String) -> Array:
	return hints(npc, kind).filter(func(h): return h.known)

## Where to find them: [{place, days}] in the notebook's words.
static func where_lines(npc: String) -> Array:
	var out: Array = []
	for w in def(npc).get("where", []):
		out.append({"place": str(w.get("place", "")), "days": str(w.get("days_txt", ""))})
	return out

## A history entry in plain words for the People page ("Day 12 · chatted at the thrift +4").
static func why_label(h: Dictionary) -> String:
	var why := str(h.get("why", ""))
	var n := int(h.get("n", 0))
	if why.begins_with("chat"):
		return "a chat"
	if why.begins_with("story") or why == "":
		return "a good talk" if n > 0 else "a sore moment"
	return why
