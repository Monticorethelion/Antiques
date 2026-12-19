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
##     and (step 14) gifts (autoload/gifts.gd: a piece set aside and handed over, one a week counting). Small, weekly-limited, and only ever counted toward the friendship tier.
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
##
## Rework step 13 (bottom of the file): where they are by the week (people.json spots / week / follows:
## a morning and an afternoon spot per weekday; here() and friends_at() read it, so a cameo only waits
## where and when they really are; Dot is "away" while a story scene or your evening has her out of the
## Nest; on a town day Benny's at the Nest), visits that cost an hour (visit_block / visit_preview /
## commit_visit: a scene by tier from data/story/rw13_visits.vn, warmth via add() on a weekly VISIT_STEPS
## scale, and the friend's small turn: perk_today / perk_next, read by the venues) and one evening visit
## a day to a friend's evening spot (evening_options / evening_block: you go between four and six, so it
## costs the after-work rush; it ends the day, scenes/hub/visits.gd plays it from the evening ledger).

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

## A gate: "" (open), a flag, or a list of flags (any one opens it). rw15: "!flag" opens while the flag
## is off (Ike's drugstore-clock evening, only before his chapter tells where the galley clock went).
static func gate_open(g: Variant) -> bool:
	if g == null:
		return true
	if typeof(g) == TYPE_ARRAY:
		if (g as Array).is_empty():
			return true
		for f in g:
			if gate_open(str(f)):
				return true
		return false
	var gs := str(g)
	if gs.begins_with("!"):
		return not flag_on(gs.substr(1))
	# rw16 round 2: "name>=n" (a stage reached: Vivian's chapter 1 opens at sk_stage>=4, the sketchbook traded)
	if gs.contains(">="):
		var v: Variant = GameState.flags.get(gs.get_slice(">=", 0).strip_edges(), null)
		return (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and float(v) >= gs.get_slice(">=", 1).to_float()
	return flag_on(gs)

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
## True when npc is at this scene (Router key: booth, venue_thrift, ...) right now: their spot for today's
## weekday and time block (rw13 schedules; see where_at()).
static func here(npc: String, scene_key: String) -> bool:
	return scene_key != "" and str(spot_now(npc).get("venue", "")) == scene_key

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
	# rw18: a spot of their own can have its own small talk (chat "at_<spot>": Vivian at her booth at the
	# Nest), from Friendly up (a rival's word stays a rival's)
	var sk := spot_key(npc)
	if t >= 1 and sk != "" and lines.has("at_" + sk):
		b = "at_" + sk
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
	# rw16: a line gated "!flag" is the before-the-story version of a later one: once the story has moved
	# on it's gone for good, not "more to learn"
	var n := 0
	var t := tier(npc)
	for b in def(npc).get("bio", []):
		if int(b.get("tier", 0)) <= maxi(t, 0) and _open(b):
			continue
		if typeof(b.get("flag", null)) == TYPE_STRING and str(b.flag).begins_with("!"):
			continue
		n += 1
	return n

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

## A history entry in plain words for the People page: the story scene's name (people.json "scenes"),
## "a chat", or the reason given.
static func why_label(h: Dictionary) -> String:
	var why := str(h.get("why", ""))
	var n := int(h.get("n", 0))
	if why.begins_with("chat"):
		return "a chat"
	# rw13: "visit:<what>" / "evening:<what>" carry their own words
	if why.begins_with("visit:") or why.begins_with("evening:"):
		return why.substr(why.find(":") + 1)
	# rw14: "gift:the Brass Compass (loved it)"
	if why.begins_with("gift:"):
		return "gave " + why.substr(5)
	# rw15: "chapter:<title>": a chapter of their story, by name
	if why.begins_with("chapter:"):
		return why.substr(8)
	if why.begins_with("story:"):
		var sc := why.substr(6)
		var lbl := str(defs().get("scenes", {}).get(sc, ""))
		if lbl != "":
			return lbl
		return "a good talk" if n > 0 else "a sore moment"
	if why == "":
		return "a good talk" if n > 0 else "a sore moment"
	return why

# ============================================================================================
# rw13: where they are by the week, visits that cost time, one evening visit a day
# ============================================================================================
## Mornings run until 1 PM; afternoons until the day ends (the venues keep the game's hours, to nine).
const BLOCK_PM := 780
## The evening visit: you set off between four and six (supper's at six; you're out for the evening),
## so it costs the after-work rush at the booth (5-7 PM); the clock runs on to nine while you're out and
## the day ends. Before four it's too early (nobody's home yet), after six too late.
const EVE_FROM := 960
const EVE_LAST := 1080
## A day visit: an hour of the clock.
const VISIT_MINS := 60
## Visit warmth by the visit's place in the friend's week (day and evening visits share the count), x
## visit_pts / eve_pts, rounded up: the week's first two visits count in full, the next two half, then
## it's just company (the friend's small turn, perk, still stands).
const VISIT_STEPS := [1.0, 0.5, 0.5]
const BLOCKS := ["am", "pm"]
const MSRef := preload("res://autoload/mall_standing.gd")

static func block(m := -1) -> String:
	if m < 0:
		m = GameState.minute
	return "am" if m < BLOCK_PM else "pm"

static func block_name(b: String) -> String:
	return {"am": "morning", "pm": "afternoon", "eve": "evening"}.get(b, b)

## A venue's open day `d` (GameState.venue_open reads today, so look at that day for a moment).
static func _open_on(venue: String, d: int) -> bool:
	if d == GameState.day:
		return GameState.venue_open(venue)
	var saved := GameState.day
	GameState.day = d
	var o := GameState.venue_open(venue)
	GameState.day = saved
	return o

## The key of npc's spot on day d (default today) in block "am" / "pm" (default now): their `week`, or
## all day at `follow_spot` when the venue they follow is open (Marisol's sales, Gus's and Vivian's
## auctions, the story's special days too), or all day at `town_spot` on a town day (the Window Walk,
## Founders' Day: Benny's at the Nest, not church). Right now, `away_spot` while Dot's away from the Nest
## (a story scene has her elsewhere, or she's out with you for the evening: dot_minder.away_now()).
static func spot_key(npc: String, d := -1, b := "") -> String:
	var now := d < 0 and b == ""
	if d < 0:
		d = GameState.day
	if b == "":
		b = block()
	var df := def(npc)
	if df.has("away_spot") and (now or (d == GameState.day and b == block())) and GameState.dot_minder().away_now() != "":
		return str(df.away_spot)
	if df.has("town_spot") and MSRef.event_on(d) != "":
		return str(df.town_spot)
	# rw20 r2: Vivian's Thursdays in the city at Hartwell's sale (HW.vivian_away): not at her shop
	if df.has("hartwells_spot") and _hw().vivian_away(d):
		return str(df.hartwells_spot)
	var fo := str(df.get("follows", ""))
	if fo != "" and _open_on(fo, d):
		return str(df.get("follow_spot", ""))
	var wk: Array = week_of(npc).get(WD[GameState.weekday_index(d)], [])
	if wk.size() < 2:
		return ""
	return str(wk[0 if b == "am" else 1])

## rw18: their week: people.json `week`, or `week_alt.week` once its `flag` gate opens (Vivian's booth at the
## Nest on some days after she takes a stall: flags.vivian_booth).
static var _hw_s: GDScript = null
static func _hw() -> GDScript:
	if _hw_s == null:
		_hw_s = load("res://autoload/hartwells.gd")
	return _hw_s

static func week_of(npc: String) -> Dictionary:
	var df := def(npc)
	var alt = df.get("week_alt", null)
	if typeof(alt) == TYPE_DICTIONARY and gate_open(alt.get("flag", null)):
		return alt.get("week", {})
	return df.get("week", {})

static func spot(npc: String, key: String) -> Dictionary:
	return def(npc).get("spots", {}).get(key, {})

## Where npc is right now: their spot ({venue, place, short, doing, visit, offer} + key), {} if none.
static func spot_now(npc: String) -> Dictionary:
	var k := spot_key(npc)
	var s := spot(npc, k).duplicate()
	if not s.is_empty():
		s["key"] = k
	return s

## Who's around in a block (default now): every friend you've met, where they are, and whether you can
## chat / sit with them there. [{npc, name, key, venue, place, short, doing, visit, chat}]
static func around(b := "") -> Array:
	var out: Array = []
	for npc in friends():
		var n := str(npc)
		if not met(n):
			continue
		var k := spot_key(n, -1, b)
		var s := spot(n, k)
		var cur := b == "" or b == block()
		out.append({"npc": n, "name": name_of(n), "key": k, "venue": str(s.get("venue", "")), "place": str(s.get("place", "")),
			"short": str(s.get("short", "")), "doing": str(s.get("doing", "")),
			"visit": (visit_block(n, str(s.get("venue", ""))) == "") if cur else (bool(s.get("visit", false)) and tier(n) >= 0),
			"chat": can_chat(n)})
	return out

## "every day", "Mon-Sat", "Wed & Sat", "Tue, Thu & Sat" for a set of weekday indices.
static func days_text(idx: Array) -> String:
	var ds: Array = idx.duplicate()
	ds.sort()
	if ds.size() == 7:
		return "every day"
	if ds.is_empty():
		return ""
	# one run of three or more days in a row (Mon-Sat)
	if ds.size() >= 3 and int(ds[-1]) - int(ds[0]) == ds.size() - 1:
		return "%s-%s" % [WD[int(ds[0])], WD[int(ds[-1])]]
	var names: Array = ds.map(func(i): return WD[int(i)])
	if names.size() == 1:
		return str(names[0])
	return "%s & %s" % [", ".join(names.slice(0, names.size() - 1)), names[-1]]

## Where to find them, written from their week: [{place, days, visit, eve}] in the notebook's words. A
## spot they keep mornings and afternoons on the same days reads "all day"; a spot you can't drop in on
## still shows (so you know where they are); evenings last, with a story-gated one hidden until then.
static func where_lines(npc: String) -> Array:
	var df := def(npc)
	var order: Array = []
	var by: Dictionary = {}   # spot -> {"am": [days], "pm": [days]}
	for i in 7:
		var wk: Array = week_of(npc).get(WD[i], [])
		for j in mini(2, wk.size()):
			var k := str(wk[j])
			if not by.has(k):
				by[k] = {"am": [], "pm": []}
				order.append(k)
			(by[k][BLOCKS[j]] as Array).append(i)
	var out: Array = []
	for k in order:
		var s := spot(npc, k)
		var am: Array = by[k].am
		var pm: Array = by[k].pm
		var parts: Array = []
		if am == pm:
			parts.append(days_text(am) + ("" if am.size() == 7 else ", all day"))
		else:
			if not am.is_empty():
				parts.append("every morning" if am.size() == 7 else days_text(am) + " mornings")
			if not pm.is_empty():
				parts.append("every afternoon" if pm.size() == 7 else days_text(pm) + " afternoons")
		var dt := " and ".join(parts)
		if str(df.get("follow_spot", "")) == k:
			dt += " (and any special day)"
		out.append({"place": str(s.get("place", k)), "days": dt, "visit": bool(s.get("visit", false)), "eve": false,
			"away": str(s.get("venue", "")) == ""})
	for ev in df.get("evening", []):
		if not gate_open(ev.get("flag", null)):
			continue
		var idx: Array = (ev.get("days", []) as Array).map(func(x): return WD.find(str(x)))
		out.append({"place": str(ev.get("place", "")), "days": days_text(idx) + " evenings", "visit": true, "eve": true, "away": false})
	return out

# --------------------------------------------------------------------------------------------
# day visits: an hour with a friend where they are
# --------------------------------------------------------------------------------------------
## Why you can't sit with npc at this scene right now ("" = you can): not_met, rival, not_here, busy (they
## have no time in this spot: Ike at the till on a rack day), done (sat with them today), late (less than
## an hour left), shift (you're tending the booth).
static func visit_block(npc: String, scene_key: String) -> String:
	if not is_friend(npc) or not met(npc):
		return "not_met"
	if tier(npc) < 0:
		return "rival"
	if not here(npc, scene_key):
		return "not_here"
	if not bool(spot_now(npc).get("visit", false)):
		return "busy"
	if int(entry(npc).get("visit_day", -1)) == GameState.day:
		return "done"
	if GameState.minutes_left_today() < VISIT_MINS:
		return "late"
	if GameState.tending_booth:
		return "shift"
	return ""

static func can_visit(npc: String, scene_key: String) -> bool:
	return visit_block(npc, scene_key) == ""

## Friends you could sit with at this scene right now.
static func visitable_at(scene_key: String) -> Array:
	var out: Array = []
	for npc in friends():
		if can_visit(str(npc), scene_key):
			out.append(str(npc))
	return out

## The warmth a visit would bring now (VISIT_STEPS by its place in their week; 0 from a rival).
static func visit_points(npc: String, evening := false) -> int:
	if tier(npc) < 0:
		return 0
	var n := _wk_count(entry(npc), "visit")
	if n >= VISIT_STEPS.size():
		return 0
	var base := float(def(npc).get("eve_pts" if evening else "visit_pts", 9 if evening else 6))
	return int(ceil(base * float(VISIT_STEPS[n])))

## The button's words: "Sit with Ike a while".
static func visit_text(npc: String) -> String:
	return str(def(npc).get("visit_txt", "Spend time with " + name_of(npc)))

## What an hour would bring, in a line under the button: "+5 warmth · she waives her cut today", or
## "just company this week · ..." once their week's visits are spent (so a visit never quietly counts
## for nothing).
static func visit_note(npc: String, evening := false) -> String:
	var p := visit_points(npc, evening)
	var w := ("+%d warmth" % p) if p > 0 else "just company this week"
	# rw15: their chapter would play: say so first (its warmth is on top)
	var chk := ""
	if evening:
		for o in evening_options():
			if str(o.npc) == npc:
				chk = str(o.get("spot", ""))
	else:
		chk = spot_key(npc)
	if chk != "" and not _ch().ready_at(npc, chk).is_empty():
		w = "a chapter of %s story · %s" % [_ch().pron(npc), w]
	var pk := "" if evening else perk_text(npc)
	return w if pk == "" else "%s · %s" % [w, pk]

## rw15: the chapter engine (autoload/chapters.gd), loaded on use (it preloads this script).
static func _ch() -> GDScript:
	return load("res://autoload/chapters.gd")

# --------------------------------------------------------------------------------------------
# the friend's small turn: a day visit leaves each friend doing you a small, concrete favour (people.json
# "perk": {txt}), read by the venue it touches. Kept small (an hour at the booth is worth more on a good
# day): Dot waives her cut for the rest of the day (dot_minder.rate), Benny's photos draw Swapline buyers
# today (swapline_market), Ike puts the box you sorted out on the floor so tomorrow's trip isn't picked
# over (venue_rhythm.picked_over), June's friend's price today (10% off her tickets, not Larkspur), the
# side door at Marisol's next sale (an hour of queueing back), two more seconds of flashlight at Gus's
# next sale, and Vivian reading the room (sharper gut ranges at today's auction).
# --------------------------------------------------------------------------------------------
static func perk_text(npc: String) -> String:
	return str(def(npc).get("perk", {}).get("txt", ""))

## True on the day you sat with npc.
static func perk_today(npc: String) -> bool:
	return perk_on(npc, GameState.day)

## True if you sat with npc on day d.
static func perk_on(npc: String, d: int) -> bool:
	var e := _e_or_empty(npc)
	return not e.is_empty() and int(e.get("perk_day", -1)) == d

## True from the day after a visit until the favour's been used (and all through the day it's used).
static func perk_next(npc: String) -> bool:
	var e := _e_or_empty(npc)
	if e.is_empty():
		return false
	var pd := int(e.get("perk_day", -1))
	var used := int(e.get("perk_used", -1))
	return pd >= 0 and pd < GameState.day and (used < 0 or used == GameState.day)

## Marks a next-time favour used today.
static func perk_use(npc: String) -> void:
	if perk_next(npc):
		entry(npc)["perk_used"] = GameState.day

## A visit scene for npc now: the unseen scene (data "visits" / "evenings") nearest their tier (their tier
## or the one below, open by the story, fitting tonight's spot), else a one-line visit from the quiet
## pool not said this week. {label, quiet}.
static func _pick_scene(npc: String, evening: bool, spot_k := "") -> Dictionary:
	var e := entry(npc)
	var t := maxi(tier(npc), 0)
	var seen: Dictionary = e.get("vis_seen", {})
	var cands: Array = []
	for v in def(npc).get("evenings" if evening else "visits", []):
		var vt := int(v.get("tier", 0))
		if vt > t or not gate_open(v.get("flag", null)):
			continue
		if v.has("spot") and str(v.spot) != spot_k:
			continue
		cands.append(v)
	# the closest tiers first: their own, then the one below (a first-week scene reads oddly years in)
	var top := -1
	for v in cands:
		top = maxi(top, int(v.tier))
	for v in cands:
		if int(v.tier) >= top - 1 and not seen.has(str(v.label)):
			if int(v.tier) == top:
				return {"label": str(v.label), "quiet": ""}
	for v in cands:
		if int(v.tier) >= top - 1 and not seen.has(str(v.label)):
			return {"label": str(v.label), "quiet": ""}
	# all seen: a quiet visit (one line), not one said in the last REPEAT_DAYS. A line is a string or
	# {t, spot}: one set in a place (Dot's diner, her office) is only said there.
	var pool: Array = def(npc).get("eve_quiet" if evening else "visit_quiet", [])
	var said: Dictionary = e.get("said", {})
	var pre := "eq." if evening else "vq."
	var best := -1
	var best_last := 1 << 30
	for i in pool.size():
		if typeof(pool[i]) == TYPE_DICTIONARY and str(pool[i].get("spot", spot_k)) != spot_k:
			continue
		# rw15: a quiet line can wait for the story (Ike's clock over the hotplate, once it's back)
		if typeof(pool[i]) == TYPE_DICTIONARY and not gate_open(pool[i].get("flag", null)):
			continue
		var last := int(said.get(pre + str(i), -999))
		if GameState.day - last >= REPEAT_DAYS:
			return {"label": "", "quiet": quiet_text(pool[i]), "qkey": pre + str(i)}
		if last < best_last:
			best_last = last
			best = i
	if best >= 0:
		return {"label": "", "quiet": quiet_text(pool[best]), "qkey": pre + str(best)}
	# nothing written: the newest scene again
	if not cands.is_empty():
		return {"label": str(cands[-1].label), "quiet": ""}
	return {"label": "", "quiet": "You spend a while together. It's good company."}

## A quiet line's words (a string, or {t, spot}).
static func quiet_text(q: Variant) -> String:
	return str(q.get("t", "")) if typeof(q) == TYPE_DICTIONARY else str(q)

## What a visit would be, without changing anything: {npc, name, evening, spot, label (VN label in
## rw13_visits) or quiet (one line), points, tier, why}. {} when it can't happen.
static func visit_preview(npc: String, scene_key := "", evening := false, eve := {}) -> Dictionary:
	if evening:
		if eve.is_empty():
			for o in evening_options():
				if str(o.npc) == npc:
					eve = o
		if eve.is_empty():
			return {}
	elif not can_visit(npc, scene_key):
		return {}
	var sk := str(eve.get("spot", "")) if evening else spot_key(npc)
	var sc := _pick_scene(npc, evening, sk)
	var what := str(eve.get("lately", "an evening together")) if evening else str(spot(npc, sk).get("lately", "an hour together"))
	var out := {"npc": npc, "name": name_of(npc), "evening": evening, "spot": sk, "label": str(sc.get("label", "")),
		"quiet": _text(npc, str(sc.get("quiet", ""))), "qkey": str(sc.get("qkey", "")), "points": visit_points(npc, evening),
		"tier": tier(npc), "why": ("evening:" if evening else "visit:") + what, "bg": str(eve.get("bg", "")), "where": scene_key,
		"perk": "" if evening else perk_text(npc), "chapter": "", "script": ""}
	# rw15: their next chapter, ready and set here, takes the visit's place (the visit's warmth and perk stand)
	var ch: Dictionary = _ch().ready_at(npc, sk)
	if not ch.is_empty():
		out["chapter"] = str(ch.id)
		out["label"] = str(ch.get("label", ""))
		out["script"] = str(ch.get("script", "rw15_chapters"))
		out["quiet"] = ""
		out["qkey"] = ""
		out["title"] = str(ch.get("title", ""))
		out["why"] = "chapter:" + str(ch.get("title", ""))
	return out

## Books a visit once it's been played: the day's visit (or the day's evening visit) is used, the scene
## is remembered, the week's visit count goes up, the warmth goes in. Returns {points, tier, up}.
static func commit_visit(v: Dictionary) -> Dictionary:
	var npc := str(v.get("npc", ""))
	if v.is_empty() or not is_friend(npc):
		return {}
	var e := entry(npc)
	var old := tier(npc)
	if bool(v.get("evening", false)):
		GameState.friendship["eve"] = {"day": GameState.day, "npc": npc, "spot": str(v.get("spot", ""))}
		e["eve_n"] = int(e.get("eve_n", 0)) + 1
	else:
		e["visit_day"] = GameState.day
		e["visit_n"] = int(e.get("visit_n", 0)) + 1
		# their small turn (perk): today, or their next sale / your next trip
		e["perk_day"] = GameState.day
		e["perk_used"] = -1
	if str(v.get("label", "")) != "" and str(v.get("chapter", "")) == "":
		if typeof(e.get("vis_seen", null)) != TYPE_DICTIONARY:
			e["vis_seen"] = {}
		(e["vis_seen"] as Dictionary)[str(v.label)] = GameState.day
	if str(v.get("qkey", "")) != "":
		(e["said"] as Dictionary)[str(v.qkey)] = GameState.day
	var pts := visit_points(npc, bool(v.get("evening", false)))
	_wk_bump(e, "visit")
	var r: Dictionary
	if pts > 0:
		r = add(npc, pts, str(v.get("why", "visit:time together")))
	else:
		_hist(e, 0, "")
		r = _after(npc, old)
	var out := {"points": pts, "tier": r.tier, "up": r.up}
	# rw15: a chapter told: its results (warmth on top, objects, lines)
	if str(v.get("chapter", "")) != "":
		var c: Dictionary = _ch().complete(npc, str(v.chapter))
		if not c.is_empty():
			out["ch"] = c
			out["points"] = pts + int(c.get("warm", 0))
			out["tier"] = int(c.get("tier", r.tier))
			out["up"] = bool(r.up) or bool(c.get("up", false))
	return out

# --------------------------------------------------------------------------------------------
# the evening visit: one a day, setting off between four and six, to a friend's evening spot; it ends the day
# --------------------------------------------------------------------------------------------
## Tonight's evening spots (friends met, not rivals, on their night, open by the story): [{npc, name, spot,
## place, short, label, lately, bg, points}]. An evening marked `rent` (Dot's sherry after the rent's
## counted) is only on tonight when the till already covers the rent, so the scene's
## "the rent's done" is true when the night collects it.
static func evening_options(d := -1) -> Array:
	if d < 0:
		d = GameState.day
	var wd: String = WD[GameState.weekday_index(d)]
	var out: Array = []
	for npc in friends():
		var n := str(npc)
		if not met(n) or tier(n) < 0:
			continue
		for ev in def(n).get("evening", []):
			if not (ev.get("days", []) as Array).has(wd) or not gate_open(ev.get("flag", null)):
				continue
			if bool(ev.get("rent", false)) and d == GameState.day and rent_short():
				continue
			var o: Dictionary = ev.duplicate()
			o["npc"] = n
			o["name"] = name_of(n)
			o["points"] = visit_points(n, true)
			out.append(o)
			break
	return out

## True once today's evening visit is spent.
static func evening_done() -> bool:
	var ev = GameState.friendship.get("eve", {})
	return typeof(ev) == TYPE_DICTIONARY and int(ev.get("day", -1)) == GameState.day

## True when the till doesn't yet cover tonight's rent (with arrears and Benny's loan, if due).
static func rent_short() -> bool:
	if GameState.days_until_rent() != 0:
		return false
	return GameState.rent_short_tonight() > 0

## Can you make an evening visit now? "" yes, else: done (one a day), early (before four: nobody's home
## yet), late (after six: supper's started without you), rent (the only evening tonight waits for the
## rent to be covered), none (nobody's expecting you tonight). Story nights are the hub's to check
## (scenes/hub/visits.gd).
static func evening_block() -> String:
	if evening_done():
		return "done"
	if evening_options().is_empty():
		if rent_short() and _rent_evening_tonight():
			return "rent"
		return "none"
	if GameState.minute < EVE_FROM:
		return "early"
	if GameState.minute > EVE_LAST:
		return "late"
	return ""

static func _rent_evening_tonight() -> bool:
	var wd: String = WD[GameState.weekday_index()]
	for npc in friends():
		if not met(str(npc)) or tier(str(npc)) < 0:
			continue
		for ev in def(str(npc)).get("evening", []):
			if bool(ev.get("rent", false)) and (ev.get("days", []) as Array).has(wd) and gate_open(ev.get("flag", null)):
				return true
	return false

# --- Friends send you buyers (Monti 2026-12-19: devotion pays a little) -----------------------------------
## A Close friend or a Kindred spirit sends people to your booth: +SEND_CLOSE / +SEND_KINDRED browsers each
## (BL.mall_factor), at most SEND_CAP in all. Depth counts more than breadth, so a player who goes deep with a
## few friends earns a little more than one who keeps everyone at Friend, never enough to beat good trading.
## A rival sends nobody. Now and then (SEND_REMARK_IN in 100, hash-based: the booth's dice are untouched) a
## walk-in says who sent them (people.json `sends`).
const SEND_CLOSE := 0.01
const SEND_KINDRED := 0.03
const SEND_CAP := 1.08
const SEND_REMARK_IN := 20
## Tests only: false turns the friends' word off (to measure what it adds).
static var send_on := true

## The friends sending people today: [[npc, tier], ...] (tier 3 Close friend, 4 Kindred spirit).
static func senders() -> Array:
	var out := []
	for npc in friends():
		var t := tier(str(npc))
		if t >= 3:
			out.append([str(npc), t])
	return out

static func send_factor(_d := -1) -> float:
	if not send_on:
		return 1.0
	var f := 1.0
	for s in senders():
		f += SEND_KINDRED if int(s[1]) >= 4 else SEND_CLOSE
	return minf(SEND_CAP, f)

## What a walk-in says when a friend sent them, or "" (most of the time).
static func send_remark(walkin_key: String, d := -1) -> String:
	if d < 0:
		d = GameState.day
	var s := senders()
	if s.is_empty():
		return ""
	var h := absi(hash("%s|%d|frsend" % [walkin_key, d]))
	if h % 100 >= SEND_REMARK_IN:
		return ""
	return str(def(str(s[(h / 100) % s.size()][0])).get("sends", ""))

## The People page's line for what a friend's word does now, or "".
static func send_line(npc: String) -> String:
	var t := tier(npc)
	if t >= 4:
		return "Sends people to your booth (+%d%% browsers), and now and then a buyer for something you hold" % int(round(SEND_KINDRED * 100.0))
	if t == 3:
		return "Sends people to your booth (+%d%% browsers), and now and then a buyer for something you hold" % int(round(SEND_CLOSE * 100.0))
	return ""

## A buyer a friend sends for one piece you hold (the hub's morning card: sell it, or keep it). At most one offer
## open and one a week (BUYER_EVERY); each night the chance is BUYER_CHANCE_CLOSE per Close friend and
## BUYER_CHANCE_KINDRED per Kindred spirit (at most BUYER_CHANCE_CAP). The offer is street value x BUYER_CLOSE or
## BUYER_KINDRED (the warmest sender's), for a genuine piece worth BUYER_MIN+ that's free to sell (not Larkspur,
## a keepsake, a gift, a story piece, on the bench, listed, in a showcase or put by for a request). They take
## your friend's word for it, so they only come for a piece the house would vouch for: never a copy.
## State: flags.fr_buyer (the open offer) and flags.fr_buyer_next (the first day another may come).
const BUYER_EVERY := 7
const BUYER_MIN := 40
const BUYER_CHANCE_CLOSE := 0.12
const BUYER_CHANCE_KINDRED := 0.3
const BUYER_CHANCE_CAP := 0.6
const BUYER_CLOSE := [1.15, 1.25]
const BUYER_KINDRED := [1.25, 1.4]

static func _buyer_rng(salt: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s|%d|frbuyer|%s" % [str(GameState.stats.get("run_id", "")), GameState.day, salt])
	return r

## Can a sent buyer ask for this piece? "" = yes, else why not.
static func buyer_block(inst: Dictionary) -> String:
	if inst.is_empty():
		return "gone"
	if _hw().is_lark(inst) or GameState.is_keepsake(inst) or GameState.not_for_sale(inst):
		return "not for sale"
	if bool(inst.get("story", false)) or inst.has("hustle") or not bool(inst.get("authentic", true)) or bool(inst.get("repro_known", false)):
		return "not this one"
	var uid := str(inst.get("uid", ""))
	var BLs = load("res://scenes/booth/booth_logic.gd")
	if GameState.is_on_bench(uid) or BLs.is_listed(uid) or BLs.on_show(inst) or BLs.reserved_for_requests().has(uid):
		return "busy"
	var RGs = load("res://autoload/regulars.gd")
	for cid in RGs.ids():
		if RGs.withheld(str(cid)) != "" and RGs.withheld(str(cid)) == str(inst.get("id", "")):
			return "kept for a regular"
	if ItemDB.street_value(inst) < BUYER_MIN:
		return "too small"
	return ""

## Tonight's offer ({} = none): called by GameState.end_day after the day has turned.
static func buyer_night() -> Dictionary:
	if bool(GameState.flags.get("game_over", false)) or not send_on:
		return {}
	if not buyer_open().is_empty() or GameState.day < int(GameState.flags.get("fr_buyer_next", 0)):
		return {}
	var snd := senders()
	if snd.is_empty():
		return {}
	var chance := 0.0
	var best: Array = snd[0]
	for x in snd:
		chance += BUYER_CHANCE_KINDRED if int(x[1]) >= 4 else BUYER_CHANCE_CLOSE
		if int(x[1]) > int(best[1]):
			best = x
	var r := _buyer_rng("roll")
	if r.randf() >= minf(BUYER_CHANCE_CAP, chance):
		return {}
	var cand: Array = []
	for it in GameState.inventory:
		if buyer_block(it) == "":
			cand.append([ItemDB.street_value(it), it])
	if cand.is_empty():
		return {}
	cand.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
	var pick: Array = cand[r.randi() % mini(3, cand.size())]
	var rg: Array = BUYER_KINDRED if int(best[1]) >= 4 else BUYER_CLOSE
	var price := int(_hw()._nice(float(pick[0]) * r.randf_range(float(rg[0]), float(rg[1]))))
	var who := str(best[0])
	var offer := {"npc": who, "uid": str(pick[1].uid), "id": str(pick[1].id), "price": price, "street": int(pick[0]), "d": GameState.day}
	GameState.flags["fr_buyer"] = offer
	return offer

## The open offer ({} = none, or the piece is gone or no longer free to sell).
static func buyer_open() -> Dictionary:
	var o = GameState.flags.get("fr_buyer", {})
	if typeof(o) != TYPE_DICTIONARY or (o as Dictionary).is_empty():
		return {}
	if buyer_block(GameState.get_item(str(o.get("uid", "")))) != "":
		GameState.flags["fr_buyer"] = {}
		return {}
	return o

static func buyer_line(o: Dictionary) -> String:
	return "%s sent a buyer your way. They've heard about your %s and would pay %s for it (it would fetch about %s at the booth)." % [
		name_of(str(o.npc)), str(ItemDB.get_def(str(o.id)).get("name", "piece")), Palette.money_str(int(o.price)), Palette.money_str(int(o.street))]

## Sell to the sent buyer. False if the piece is gone.
static func buyer_take() -> bool:
	var o := buyer_open()
	if o.is_empty():
		return false
	var it := GameState.get_item(str(o.uid))
	GameState.remove_item(str(o.uid), "customer:friend_buyer", "sold to a buyer %s sent" % name_of(str(o.npc)))
	GameState.add_money(int(o.price), "Sold %s to a buyer %s sent" % [str(ItemDB.get_def(str(o.id)).get("name", "a piece")), name_of(str(o.npc))])
	ItemDB.record_price(str(o.id), int(o.price), "booth")
	GameState.stats["fr_buyers"] = int(GameState.stats.get("fr_buyers", 0)) + 1
	GameState.stats["fr_buyers_profit"] = int(GameState.stats.get("fr_buyers_profit", 0)) + int(o.price) - int(it.get("paid", 0))
	GameState.flags["fr_buyer"] = {}
	GameState.flags["fr_buyer_next"] = GameState.day + BUYER_EVERY
	return true

static func buyer_decline() -> void:
	GameState.flags["fr_buyer"] = {}
	GameState.flags["fr_buyer_next"] = GameState.day + BUYER_EVERY
