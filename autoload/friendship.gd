extends RefCounted
## Rework step 12: visible friendship. Not an autoload: a static helper over GameState.friendship (saved)
## and GameState.relationships (the old whole-step ints, still the truth for rel()).
##   const FR := preload("res://autoload/friendship.gd")   (GameState wraps the common calls)
##
## Two pools, so the old perks keep their meaning:
##   * relationships[npc] (rel()): whole steps from the story (VN `rel`) and from things you do at a venue
##     (June's $60+ buys, Marisol's side door / full price, Gus's tips, Vivian's hunt outcomes). Every old
##     threshold reads it (June's back room and haggle patience, Marisol's floor, the cake stand margin,
##     `rel:` VN conditions, Vivian's rivalry). Chats and gifts never touch it.
##   * warmth (GameState.friendship[npc].warm): friendship points from the daily chat, shopping at Ike's
##     and (step 14) gifts. Small, weekly-limited, and only ever counted toward the friendship tier.
## points(npc) = story_rel(npc) * REL_PTS + warm. story_rel is rel() minus the steps that came from
## repeatable shopping (e.prel: June's buys, Marisol's sales; those count as warmth instead, weekly capped),
## so spending money doesn't sprint a friendship, but anything that writes relationships directly
## (presets, shot scripts, old saves) still moves the tier.
##
## Tiers (tier(npc)): -1 while story_rel < 0 (Vivian's "Rival", she starts there; anyone else "On the
## outs": only the story mends that, chats don't), then by points: 0 Acquaintance, 1 Friendly (50),
## 2 Friend (100 = rel 5, June's and Marisol's old "friend of the shop"), 3 Close friend (180 = rel 9),
## 4 Kindred spirit (260 = rel 13, or the story plus a season of visits).
## A tier above any reached before raises GameState.friendship_tier_up(npc, tier) (FriendChat celebrates it)
## and leaves a tier-up line for the next chat; a drop below that tier takes the line back. Nothing decays.
##
## Daily chat: a friend who's where you are today (here(), people.json "where") and that you've met
## (met_flag; a list = any of them, "a.b" reads a nested flag) waits for a tap on their cameo (FriendChat).
## chat_preview(npc) picks what they'd say without changing anything; commit_chat(c) books it once the slip
## has been read. A chat is the pending tier-up line, else the lowest unheard hint at or below their tier
## (story-gated by "flag"), never two hint chats running, else small talk for their band (lines can carry
## "if": a weekday "wd:Tue,Fri" or any VN condition; a line isn't said again within REPEAT_DAYS).
## Chat warmth: chat_pts for the first two chats in a week, half for the next two, nothing after (and
## nothing from a rival: she's keeping score, not making friends).
## Hints (hints(npc, kind)): known once heard in a chat.

const VNP := preload("res://vn/vn_parser.gd")

const REL_PTS := 20
const TIER_PTS := [0, 50, 100, 180, 260]
const TIER_NAMES := ["Acquaintance", "Friendly", "Friend", "Close friend", "Kindred spirit"]
const RIVAL_NAME := "On the outs"
## story_rel at which the rival band's progress bar starts (it fills toward 0).
const RIVAL_FLOOR := -4
## Chat warmth by the chat's place in the week (x chat_pts, rounded up); later chats are just company.
const CHAT_STEPS := [1.0, 1.0, 0.5, 0.5]
## Shopping warmth: points per shop day and how many count in a week ("shop" = June's buys, Marisol's
## sales; "thrift" = Ike's checkout).
const SMALL := {"shop": {"pts": 3, "per_week": 2}, "thrift": {"pts": 1, "per_week": 3}}
const REPEAT_DAYS := 7
const HIST_MAX := 30
const DATA_PATH := "res://data/people.json"
const WD := ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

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
## preset or an old save never celebrates tiers it already had).
static func entry(npc: String) -> Dictionary:
	var fs: Dictionary = GameState.friendship
	if not fs.has(npc) or typeof(fs[npc]) != TYPE_DICTIONARY:
		fs[npc] = {"warm": 0, "prel": 0, "best": -9, "tierup": -9, "chat_day": -1, "chat_i": 0, "last": "",
			"heard": [], "hist": [], "said": {}, "wk": -1, "wk_n": {}}
		fs[npc]["best"] = tier(npc)
	var e: Dictionary = fs[npc]
	# a save from the first cut of step 12 kept the points past whole steps as `bits`
	if e.has("bits"):
		e["warm"] = int(e.get("warm", 0)) + int(e["bits"])
		e.erase("bits")
	for k in [["warm", 0], ["prel", 0], ["said", {}], ["wk", -1], ["wk_n", {}], ["heard", []], ["hist", []]]:
		if not e.has(k[0]):
			e[k[0]] = k[1].duplicate() if k[1] is Dictionary or k[1] is Array else k[1]
	return e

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
	GameState.friendship["v"] = 2

# ============================================================================================
# points & tiers
# ============================================================================================
static func _e_or_empty(npc: String) -> Dictionary:
	var fs: Dictionary = GameState.friendship
	if fs.has(npc) and typeof(fs[npc]) == TYPE_DICTIONARY:
		return fs[npc]
	return {}

## The whole steps that came from the story and one-off moments (rel minus repeatable shopping steps).
static func story_rel(npc: String) -> int:
	return int(GameState.relationships.get(npc, 0)) - int(_e_or_empty(npc).get("prel", 0))

static func warmth(npc: String) -> int:
	var e := _e_or_empty(npc)
	return int(e.get("warm", 0)) + int(e.get("bits", 0))

static func points(npc: String) -> int:
	return story_rel(npc) * REL_PTS + warmth(npc)

static func tier_of(p: int) -> int:
	if p < 0:
		return -1
	var t := 0
	for i in TIER_PTS.size():
		if p >= TIER_PTS[i]:
			t = i
	return t

static func tier(npc: String) -> int:
	if story_rel(npc) < 0:
		return -1
	return tier_of(points(npc))

static func is_rival(npc: String) -> bool:
	return tier(npc) < 0

static func tier_name(npc: String, t := -99) -> String:
	if t == -99:
		t = tier(npc)
	if t < 0:
		return str(def(npc).get("rival_name", RIVAL_NAME))
	return TIER_NAMES[clampi(t, 0, TIER_NAMES.size() - 1)]

## Points needed for the next tier (or -1 at the top; 0 from the rival band).
static func next_at(npc: String) -> int:
	var t := tier(npc)
	if t + 1 >= TIER_PTS.size():
		return -1
	return TIER_PTS[maxi(t + 1, 0)]

## 0..1 through the current tier (1.0 at the top; the rival band fills from RIVAL_FLOOR toward 0).
static func progress(npc: String) -> float:
	var t := tier(npc)
	if t < 0:
		return clampf(float(story_rel(npc) - RIVAL_FLOOR) / float(-RIVAL_FLOOR), 0.0, 0.95)
	var p := points(npc)
	if t + 1 >= TIER_PTS.size():
		return 1.0
	return clampf(float(p - TIER_PTS[t]) / float(TIER_PTS[t + 1] - TIER_PTS[t]), 0.0, 1.0)

static func _week() -> int:
	return int((GameState.day - 1) / 7)

static func _hist(e: Dictionary, n: int, why: String) -> void:
	if n == 0 and not why.begins_with("story"):
		return
	var h: Array = e.get("hist", [])
	h.append({"d": GameState.day, "n": n, "why": why})
	while h.size() > HIST_MAX:
		h.pop_front()
	e["hist"] = h

## Whole steps (the old add_rel): moves rel(). kind "shop" = a repeatable purchase: the step still moves
## rel() (perks) but toward friendship it's shopping warmth, weekly capped.
static func add_rel(npc: String, d: int, why := "", kind := "") -> Dictionary:
	var e := entry(npc)
	var old := tier(npc)
	GameState.relationships[npc] = int(GameState.relationships.get(npc, 0)) + d
	if kind == "shop":
		e["prel"] = int(e.get("prel", 0)) + d
		if d > 0:
			return add_small(npc, "shop", why, old)
		# a sore moment at a sale: a little warmth lost
		e["warm"] = maxi(0, int(e.get("warm", 0)) + d * 3)
		_hist(e, d * 3, why)
		return _after(npc, old)
	_hist(e, d * REL_PTS, why)
	return _after(npc, old)

## Warmth points (chats, gifts): friendship only, never rel(). Returns {tier, old, up}.
static func add(npc: String, n: int, why := "") -> Dictionary:
	var e := entry(npc)
	var old := tier(npc)
	e["warm"] = maxi(0, int(e.get("warm", 0)) + n)
	_hist(e, n, why)
	return _after(npc, old)

## A small repeatable kindness (SMALL[kind]): its points, at most per_week times a week. Returns {tier,
## old, up, pts}.
static func add_small(npc: String, kind: String, why := "", old := -99) -> Dictionary:
	var e := entry(npc)
	if old == -99:
		old = tier(npc)
	var cfg: Dictionary = SMALL.get(kind, {"pts": 1, "per_week": 1})
	var n := _wk_count(e, kind)
	var pts := int(cfg.pts) if n < int(cfg.per_week) else 0
	_wk_bump(e, kind)
	if pts > 0:
		e["warm"] = int(e.get("warm", 0)) + pts
		_hist(e, pts, why)
	var r := _after(npc, old)
	r["pts"] = pts
	return r

static func _wk_count(e: Dictionary, kind: String) -> int:
	if int(e.get("wk", -1)) != _week():
		return 0
	return int((e.get("wk_n", {}) as Dictionary).get(kind, 0))

static func _wk_bump(e: Dictionary, kind: String) -> void:
	if int(e.get("wk", -1)) != _week():
		e["wk"] = _week()
		e["wk_n"] = {}
	var wn: Dictionary = e["wk_n"]
	wn[kind] = int(wn.get(kind, 0)) + 1

## After any move: a new best tier celebrates once and leaves its line; a drop takes a waiting line back.
static func _after(npc: String, old: int) -> Dictionary:
	var e := entry(npc)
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
	elif int(e.get("tierup", -9)) > t:
		# fell back below the tier whose line was waiting: it isn't true any more
		e["tierup"] = -9
	return {"tier": t, "old": old, "up": up}

static func history(npc: String) -> Array:
	return entry(npc).get("hist", [])

## The tier waiting for its line on the next chat (or -9).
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
# gates: met, story flags, line conditions
# ============================================================================================
## A flag by name; "a.b" reads a nested dictionary (flags.p6_antique.met).
static func flag_on(f: String) -> bool:
	if f == "":
		return true
	var parts := f.split(".")
	var v: Variant = GameState.flags.get(parts[0], null)
	for i in range(1, parts.size()):
		if typeof(v) != TYPE_DICTIONARY:
			return false
		v = (v as Dictionary).get(parts[i], null)
	if v == null:
		return false
	if typeof(v) == TYPE_BOOL:
		return v
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return float(v) != 0.0
	return str(v) != "" and str(v) != "0"

## A gate: "" (open), a flag, or a list of flags (any one opens it).
static func gate_open(g: Variant) -> bool:
	if g == null:
		return true
	if typeof(g) == TYPE_ARRAY:
		if (g as Array).is_empty():
			return true
		for f in g:
			if flag_on(str(f)):
				return true
		return false
	return flag_on(str(g))

static func met(npc: String) -> bool:
	return gate_open(def(npc).get("met_flag", null))

## A line's "if": one condition or a list (all must hold). "wd:Tue,Fri" = today's weekday; anything else
## is a VN condition (flag:x, !flag:x, day>=20, friend:ike>=3).
static func cond_ok(c: Variant) -> bool:
	if c == null:
		return true
	if typeof(c) == TYPE_ARRAY:
		for x in c:
			if not cond_ok(x):
				return false
		return true
	var s := str(c).strip_edges()
	if s == "":
		return true
	var neg := s.begins_with("!wd:")
	if s.begins_with("wd:") or neg:
		var days := s.substr(4 if neg else 3).split(",")
		var today: String = WD[GameState.weekday_index()]
		var hit := false
		for d in days:
			if d.strip_edges() == today:
				hit = true
		return hit != neg
	return VNP.eval_cond(s)

## An entry (bio / hint) is open when its "flag" gate is.
static func _open(h: Dictionary) -> bool:
	return gate_open(h.get("flag", null))

# ============================================================================================
# where they are, and the daily chat
# ============================================================================================
## True when npc is at this scene (Router key: booth, venue_thrift, ...) today.
static func here(npc: String, scene_key: String) -> bool:
	for w in def(npc).get("where", []):
		if str(w.get("venue", "")) != scene_key:
			continue
		var days = w.get("days", "every")
		if typeof(days) == TYPE_ARRAY:
			if days.has(WD[GameState.weekday_index()]):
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
	return is_friend(npc) and met(npc) and int(entry(npc).get("chat_day", -1)) != GameState.day

static func band(t: int) -> String:
	if t < 0:
		return "rival"
	if t <= 1:
		return "low"
	if t == 2:
		return "mid"
	return "high"

## The warmth today's chat would bring (CHAT_STEPS by its place in the week; 0 from a rival).
static func chat_points(npc: String) -> int:
	if tier(npc) < 0:
		return 0
	var n := _wk_count(entry(npc), "chat")
	if n >= CHAT_STEPS.size():
		return 0
	return int(ceil(float(def(npc).get("chat_pts", 2)) * float(CHAT_STEPS[n])))

static func _text(npc: String, t: String) -> String:
	return t.replace("{name}", str(GameState.player_name))

## A tier-up line: a string, or {"t", "flag", "alt"} (alt while the story hasn't got there).
static func _tierup_line(npc: String, t: int) -> String:
	var v = def(npc).get("tierup", {}).get(str(t), "")
	if typeof(v) == TYPE_DICTIONARY:
		return str(v.get("t", "")) if gate_open(v.get("flag", null)) else str(v.get("alt", ""))
	return str(v)

## What npc would say today, without changing anything: {npc, name, text, kind: "tierup"|"hint"|"chat",
## hint_id, hint_kind, line, points, tier}; {} when you can't chat with them today.
static func chat_preview(npc: String, where := "") -> Dictionary:
	if not can_chat(npc):
		return {}
	var e := entry(npc)
	var d := def(npc)
	var t := tier(npc)
	var out := {"npc": npc, "name": name_of(npc), "text": "", "kind": "chat", "hint_id": "", "hint_kind": "",
		"line": "", "tier": t, "where": where, "day": GameState.day}
	var pend := int(e.get("tierup", -9))
	if pend > -9 and pend <= t:
		out.text = _tierup_line(npc, pend)
		out.kind = "tierup"
		out.tier = pend
	if out.text == "" and str(e.get("last", "")) != "hint":
		var h := _next_hint(npc, int(e.get("chat_i", 0)))
		if not h.is_empty():
			out.text = str(h.said)
			out.kind = "hint"
			out.hint_id = str(h.id)
			out.hint_kind = str(h.kind)
	if out.text == "":
		var ln := _small_talk(npc, t)
		out.text = str(ln.get("t", "Hello."))
		out.line = str(ln.get("key", ""))
		out.kind = "chat"
	out.text = _text(npc, str(out.text))
	out["points"] = chat_points(npc)
	return out

## Books a previewed chat (once its slip has been read): today's chat is used, a hint is written in, the
## tier-up line is said, the line is remembered, the warmth is added. Returns the chat with {tier, up}.
static func commit_chat(c: Dictionary) -> Dictionary:
	var npc := str(c.get("npc", ""))
	if c.is_empty() or not can_chat(npc):
		return {}
	var e := entry(npc)
	var old := tier(npc)
	e["chat_day"] = GameState.day
	match str(c.get("kind", "")):
		"tierup":
			e["tierup"] = -9
		"hint":
			var heard: Array = e.get("heard", [])
			if not heard.has(str(c.hint_id)):
				heard.append(str(c.hint_id))
	if str(c.get("line", "")) != "":
		(e["said"] as Dictionary)[str(c.line)] = GameState.day
	e["chat_i"] = int(e.get("chat_i", 0)) + 1
	e["last"] = str(c.get("kind", "chat"))
	var pts := chat_points(npc)
	_wk_bump(e, "chat")
	var out := c.duplicate()
	out["points"] = pts
	var where := str(c.get("where", ""))
	var r: Dictionary
	if pts > 0:
		r = add(npc, pts, "chat" + (":" + where if where != "" else ""))
	else:
		_hist(e, 0, "")
		r = _after(npc, old)
	out["up"] = r.up
	out["tier"] = r.tier if str(c.get("kind", "")) != "tierup" else int(c.get("tier", r.tier))
	return out

## Preview and commit at once (tests, probes).
static func chat(npc: String, where := "") -> Dictionary:
	var c := chat_preview(npc, where)
	if c.is_empty():
		return {}
	return commit_chat(c)

## Small talk for their band: lines whose "if" holds, not said within REPEAT_DAYS (else the one said
## longest ago), rotating. A line is a string or {"t", "if"}. Returns {t, key}.
static func _small_talk(npc: String, t: int) -> Dictionary:
	var lines: Dictionary = def(npc).get("chat", {})
	var b := band(t)
	var pool: Array = lines.get(b, [])
	if pool.is_empty():
		pool = lines.get("low", [])
	if pool.is_empty():
		return {"t": "Hello.", "key": ""}
	var said: Dictionary = entry(npc).get("said", {})
	var ok: Array = []
	var stale: Array = []
	for i in pool.size():
		var ln = pool[i]
		var txt := str(ln) if typeof(ln) != TYPE_DICTIONARY else str(ln.get("t", ""))
		if typeof(ln) == TYPE_DICTIONARY and not cond_ok(ln.get("if", null)):
			continue
		var key := "%s.%d" % [b, i]
		var last := int(said.get(key, -999))
		var item := {"t": txt, "key": key, "last": last, "cond": typeof(ln) == TYPE_DICTIONARY and ln.has("if")}
		if GameState.day - last >= REPEAT_DAYS:
			ok.append(item)
		stale.append(item)
	if ok.is_empty():
		if stale.is_empty():
			return {"t": "Hello.", "key": ""}
		stale.sort_custom(func(a, c): return int(a.last) < int(c.last))
		return stale[0]
	# a line made for today (a weekday, a story moment) comes first; otherwise rotate
	for it in ok:
		if bool(it.cond):
			return it
	return ok[int(entry(npc).get("chat_i", 0)) % ok.size()]

## The next hint worth saying: the lowest-tier one not heard yet, at or below their tier and open by the
## story (so a skipped tier's hints still come up); likes and mentions take turns.
static func _next_hint(npc: String, i: int) -> Dictionary:
	var t := tier(npc)
	var heard: Array = entry(npc).get("heard", [])
	var kinds := ["likes", "mentions"] if i % 2 == 0 else ["mentions", "likes"]
	var best: Dictionary = {}
	for k in kinds:
		for h in def(npc).get(k, []):
			if int(h.get("tier", 0)) > maxi(t, 0) or heard.has(str(h.get("id", ""))) or not _open(h):
				continue
			if t < 0 and int(h.get("tier", 0)) > 0:
				continue
			if best.is_empty() or int(h.get("tier", 0)) < int(best.get("tier", 0)):
				best = h.duplicate()
				best["kind"] = k
	return best

# ============================================================================================
# what the People page shows
# ============================================================================================
## Bio lines in the player's handwriting, up to the current tier and open by the story (a rival's own
## line stays: how you met).
static func bio(npc: String) -> Array:
	var t := tier(npc)
	var out: Array = []
	for b in def(npc).get("bio", []):
		if int(b.get("tier", 0)) <= maxi(t, 0) and _open(b):
			out.append(_text(npc, str(b.get("text", ""))))
	return out

## Bio lines still to come (a later tier, or one the story hasn't opened yet).
static func bio_more(npc: String) -> int:
	return def(npc).get("bio", []).size() - bio(npc).size()

static func is_known(npc: String, h: Dictionary) -> bool:
	return (entry(npc).get("heard", []) as Array).has(str(h.get("id", "")))

## Every hint of a kind ("likes" | "mentions") with known:bool and open:bool (the story has got there),
## in data order.
static func hints(npc: String, kind: String) -> Array:
	var out: Array = []
	for h in def(npc).get(kind, []):
		var x: Dictionary = h.duplicate()
		x["known"] = is_known(npc, h)
		x["open"] = _open(h)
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

## A history entry in plain words for the People page: the story scene's name (people.json "scenes"),
## "a chat", or the reason given.
static func why_label(h: Dictionary) -> String:
	var why := str(h.get("why", ""))
	var n := int(h.get("n", 0))
	if why.begins_with("chat"):
		return "a chat"
	if why.begins_with("story:"):
		var sc := why.substr(6)
		var lbl := str(defs().get("scenes", {}).get(sc, ""))
		if lbl != "":
			return lbl
		return "a good talk" if n > 0 else "a sore moment"
	if why == "":
		return "a good talk" if n > 0 else "a sore moment"
	return why
