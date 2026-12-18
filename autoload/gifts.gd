extends RefCounted
## Rework step 14: "Set it aside". A gift is a piece you hold back from sale for a friend, then hand
## over the next time you chat with them or visit. Not an autoload: a static helper (GF).
##   const GF := preload("res://autoload/gifts.gd")
##
## Setting aside (set_aside / unset): from the booth's price sheet (a piece on a shelf or in the stockroom),
## or the "gift idea" note when you bring home a piece a friend you know would love. The piece carries
## inst.aside = <npc> (and aside_day), so it's saved with your stock. While it's set aside it is off the
## shelves and nobody sells it: not you (the booth won't take it), not Dot (dot_minder.held_back), not
## Swapline, not a collector's call, not Vivian's stake, not the Founders' Day case (GameState.not_for_sale).
## At most MAX_ASIDE pieces at once. Never giftable (block_reason): the Larkspur set and any copy of it
## (LK, the step 7-9 registry and its "prove a fake" evidence), the Quiet Lantern regalia (a story set),
## story pieces (inst.story), keepsakes (Agnes's sketchbook: the trade with Vivian), Benny's barn-find
## signs, a piece on the workshop bench (until the job's done), a Swapline listing (take it down first).
##
## Reactions (react(npc, inst), read-only): from people.json, the friend's likes (cats / makers / items
## / sets, each with its own "gift" line) and their "gift" block (dislikes, fond cats, special pieces,
## reaction lines):
##   loved    a like matched by its maker / set / a named item (whether or not you'd heard), or by its
##            category once you've heard that like in a chat; knew = you'd heard it ("I knew they'd like
##            it"). special (+SPECIAL_PTS) for a piece tied to their story (gift.special, from the tier
##            that like is told at) or one that goes with a set piece you gave them before.
##   liked    the category of a like you haven't heard yet, or a category they're fond of
##   neutral  nothing either way
##   kind     a dislike ("kind of you"); a known copy, or any copy for an eye like Dot's, June's or
##            Vivian's, drops one step; so does junk (a sub-$10 common piece) unless it's a named match
## A loved or liked piece of an unheard like at or below their tier writes that like into their People
## page; a dislike is written in once you've met it ("Not for them").
##
## Warmth (give): FR.add only (never rel()): PTS[reaction] + value (VALUE_STEPS: a little for a better
## piece, never for a mismatch) + special; half for a piece the same as one you've given them before
## (repeat, flagged before you give it); and only a friend's first gift of the week counts (the rest are
## just kind: gift_points 0, said before you give it). The piece leaves your stock (GameState.remove_item,
## to "gift:<npc>"), so a gift costs what it would have sold for: a $30 find they love (4+) beats a $300
## mismatch (1). (A visit is 5-10, a chat 2: a gift is a nudge, a story piece a real moment.) Each gift is remembered on the friend's entry (FR.entry(npc).gifts: {d, id, name, set,
## r, pts, knew, special, repeat}) and on their People page ("Gave: ... · loved it").

const FR := preload("res://autoload/friendship.gd")
const LK := preload("res://autoload/larkspur.gd")

const MAX_ASIDE := 3
const RANKS := ["kind", "neutral", "liked", "loved"]
const PTS := {"loved": 4, "liked": 3, "neutral": 2, "kind": 1}
const SPECIAL_PTS := 3
## [market value at least, extra warmth]: a better piece counts a little (not for a mismatch)
const VALUE_STEPS := [[150, 1]]
## a common piece with a catalogue value under this is a trinket, not a present
const JUNK_BASE := 10
## gifts a week that count toward friendship, per friend
const PER_WEEK := 1
## friends with a dealer's eye: they know a copy when they're handed one
const EYE := ["dot", "june", "vivian"]
const STORY_SETS := ["larkspur", "quiet_lantern"]
const PRONOUN := {"dot": "she", "benny": "he", "ike": "he", "june": "she", "marisol": "she", "gus": "he", "vivian": "she"}
const WORDS := {"loved": "loved it", "liked": "liked it", "neutral": "thanked you", "kind": "kind of you"}

# ============================================================================================
# set aside
# ============================================================================================
static func aside_npc(inst: Dictionary) -> String:
	return str(inst.get("aside", "")) if not inst.is_empty() else ""

static func is_aside(inst: Dictionary) -> bool:
	return aside_npc(inst) != ""

## Pieces set aside (for npc, or anyone), oldest first.
static func asides(npc := "") -> Array:
	var out: Array = []
	for it in GameState.inventory:
		if it is Dictionary and is_aside(it) and (npc == "" or aside_npc(it) == npc):
			out.append(it)
	out.sort_custom(func(a, b): return int(a.get("aside_day", 0)) < int(b.get("aside_day", 0)))
	return out

static func count() -> int:
	return asides().size()

static func _set_id(id: String) -> String:
	var s = ItemDB.get_def(id).get("set_id", "")
	return "" if s == null else str(s)

## Why a piece can't be a gift at all ("" = it can): the quest pieces never, and a few states for now.
static func block_reason(inst: Dictionary) -> String:
	if inst.is_empty():
		return "It's gone."
	var id := str(inst.get("id", ""))
	if LK.is_piece(id) or id.begins_with("larkspur_") or _set_id(id) == "larkspur":
		return "Not this one. A Larkspur piece stays with the hunt for the set."
	if STORY_SETS.has(_set_id(id)):
		return "Not this one. It belongs with the Lantern story."
	if GameState.is_keepsake(inst):
		return "A keepsake. It stays in the office."
	if bool(inst.get("story", false)):
		return "Not this one. It's part of the story you're in."
	if inst.has("hustle"):
		return "Benny's barn-find signs aren't a present for anyone."
	var uid := str(inst.get("uid", ""))
	if GameState.is_on_bench(uid):
		return "It's on the workshop bench. Finish the job first."
	var BL = load("res://scenes/booth/booth_logic.gd")
	if BL.is_listed(uid):
		return "It's listed on Swapline. Take the listing down first."
	return ""

## Why npc can't be given things yet ("" = they can).
static func friend_block(npc: String) -> String:
	if not FR.is_friend(npc):
		return "?"
	if not FR.met(npc):
		return "not met yet"
	if FR.tier(npc) < 0:
		return "not taking gifts from you yet" if npc == "vivian" else "not on speaking terms"
	return ""

## Why this piece can't be set aside for npc right now ("" = it can).
static func can_set_aside(inst: Dictionary, npc: String) -> String:
	var b := block_reason(inst)
	if b != "":
		return b
	var fb := friend_block(npc)
	if fb != "":
		return "%s: %s." % [FR.name_of(npc), fb]
	if aside_npc(inst) == npc:
		return "Already set aside for %s." % FR.name_of(npc)
	if not is_aside(inst) and count() >= MAX_ASIDE:
		return "You've set aside %d already. Give one, or put one back in stock." % MAX_ASIDE
	return ""

## Sets a piece aside for npc: off the shelf, out of sale. Returns "" or why not.
static func set_aside(uid: String, npc: String) -> String:
	var inst := GameState.get_item(uid)
	var why := can_set_aside(inst, npc)
	if why != "":
		return why
	inst["aside"] = npc
	inst["aside_day"] = GameState.day
	for s in GameState.booth.size():
		if str(GameState.booth[s]) == uid:
			GameState.booth[s] = ""
	GameState.inventory_changed.emit()
	return ""

## Puts a set-aside piece back in stock (it can go on a shelf again). Returns true if it was set aside.
static func unset(uid: String) -> bool:
	var inst := GameState.get_item(uid)
	if not is_aside(inst):
		return false
	inst.erase("aside")
	inst.erase("aside_day")
	GameState.inventory_changed.emit()
	return true

# ============================================================================================
# taste
# ============================================================================================
static func gift_def(npc: String) -> Dictionary:
	return FR.def(npc).get("gift", {})

static func _likes(npc: String) -> Array:
	return (FR.def(npc).get("likes", []) as Array).filter(func(h): return FR.gate_open(h.get("flag", null)))

## How an entry (like / dislike / special) matches a piece: "items" | "makers" | "sets" | "cats" | "".
static func match_of(h: Dictionary, inst: Dictionary) -> String:
	var id := str(inst.get("id", ""))
	var def := ItemDB.get_def(id)
	if (h.get("items", []) as Array).has(id):
		return "items"
	if (h.get("makers", []) as Array).has(str(def.get("maker", ""))):
		return "makers"
	var sid := _set_id(id)
	if sid != "" and (h.get("sets", []) as Array).has(sid):
		return "sets"
	if (h.get("cats", []) as Array).has(str(def.get("category", ""))):
		return "cats"
	return ""

static func _rank_down(r: String) -> String:
	return RANKS[maxi(0, RANKS.find(r) - 1)]

## How npc would take this piece (nothing changes): {r: loved|liked|neutral|kind, like (id), knew,
## special, special_why ("story" | "set"), dislike (id), line, copy, junk, learn (a like the gift would
## write into their page), repeat, value}.
static func react(npc: String, inst: Dictionary) -> Dictionary:
	var g := gift_def(npc)
	var id := str(inst.get("id", ""))
	var def := ItemDB.get_def(id)
	var t := maxi(FR.tier(npc), 0)
	var out := {"r": "neutral", "like": "", "knew": false, "special": false, "special_why": "", "dislike": "",
		"line": "", "copy": false, "junk": false, "learn": "", "repeat": gave_before(npc, id), "value": ItemDB.market_value(inst)}
	var specific := false
	# a piece tied to their story (from the tier that like is told at)
	for sp in g.get("special", []):
		if (sp.get("items", []) as Array).has(id) and t >= int(sp.get("tier", 0)) and FR.gate_open(sp.get("flag", null)):
			out.r = "loved"
			out.special = true
			out.special_why = "story"
			out.line = str(sp.get("line", ""))
			out.like = str(sp.get("like", ""))
			specific = true
			break
	var likes := _likes(npc)
	# a like matched by name, maker or set: loved, heard or not
	if out.r != "loved":
		for h in likes:
			var m := match_of(h, inst)
			if m in ["items", "makers", "sets"]:
				out.r = "loved"
				out.like = str(h.id)
				out.line = str(h.get("gift", ""))
				specific = true
				break
	# a like you've heard, by its category: loved (you knew)
	if out.r != "loved":
		for h in likes:
			if match_of(h, inst) == "cats" and FR.is_known(npc, h):
				out.r = "loved"
				out.like = str(h.id)
				out.line = str(h.get("gift", ""))
				break
	if out.like != "":
		for h in FR.def(npc).get("likes", []):
			if str(h.get("id", "")) == str(out.like):
				out.knew = FR.is_known(npc, h)
				if not out.knew and int(h.get("tier", 0)) <= t and FR.gate_open(h.get("flag", null)):
					out.learn = str(h.id)
	if out.r != "loved":
		# a dislike: kind of you
		for dl in g.get("dislikes", []):
			if match_of(dl, inst) != "":
				out.r = "kind"
				out.dislike = str(dl.get("id", ""))
				out.line = str(dl.get("line", ""))
				break
	if out.r == "neutral":
		# a like you haven't heard yet, by its category: liked (and now you know)
		for h in likes:
			if match_of(h, inst) == "cats":
				out.r = "liked"
				out.like = str(h.id)
				if int(h.get("tier", 0)) <= t:
					out.learn = str(h.id)
				break
	if out.r == "neutral" and (g.get("fond", []) as Array).has(str(def.get("category", ""))):
		out.r = "liked"
	# goes with a set piece you gave them before (another piece of the same set)
	var sid := _set_id(id)
	if sid != "" and not bool(out.special) and out.r in ["loved", "liked"]:
		for pg in gifts(npc):
			if str(pg.get("set", "")) == sid and str(pg.get("id", "")) != id:
				out.special = true
				out.special_why = "set"
				break
	# junk: a common trinket under JUNK_BASE isn't much of a present, unless it's the very thing
	if not specific and int(def.get("base_value", 0)) < JUNK_BASE and int(def.get("rarity", 1)) <= 1 and out.r != "kind":
		out.junk = true
		out.r = "neutral" if out.r in ["loved", "liked"] else "kind"
		out.special = false
	# a copy: they know (and so do you, if you've spotted it)
	if not bool(inst.get("authentic", true)) and (bool(inst.get("repro_known", false)) or EYE.has(npc)):
		out.copy = true
		out.r = _rank_down(str(out.r))
		if out.r != "loved":
			out.special = false
	out.line = _pick_line(npc, out)
	return out

## The words they say: the matched like's own line, the special line, the dislike's, or the tier's pool
## (rotating with the gifts you've given them); a copy or a repeat has its own line first.
static func _pick_line(npc: String, r: Dictionary) -> String:
	var g := gift_def(npc)
	if bool(r.copy) and str(g.get("copy", "")) != "":
		return str(g.copy)
	if bool(r.repeat) and str(g.get("again", "")) != "":
		return str(g.again)
	if str(r.special_why) == "set" and str(g.get("set", "")) != "":
		return str(g.set)
	if str(r.r) == "loved" and str(r.line) != "" and not bool(r.junk):
		return str(r.line)
	if str(r.r) == "kind" and str(r.line) != "":
		return str(r.line)
	var pool: Array = g.get(str(r.r), [])
	if pool.is_empty():
		return "Thank you."
	return str(pool[gifts(npc).size() % pool.size()])

## The warmth this reaction would bring now: PTS + value + special, half for a repeat, and nothing past
## the week's PER_WEEK gift (or from a rival).
static func gift_points(npc: String, r: Dictionary) -> int:
	if FR.tier(npc) < 0 or week_used(npc):
		return 0
	var rr := str(r.get("r", "neutral"))
	var p := int(PTS.get(rr, 1))
	if rr != "kind":
		for st in VALUE_STEPS:
			if int(r.get("value", 0)) >= int(st[0]):
				p += int(st[1])
				break
	if bool(r.get("special", false)):
		p += SPECIAL_PTS
	if bool(r.get("repeat", false)):
		p = maxi(1, p / 2)
	return p

## True once npc's counted gift this week has been given.
static func week_used(npc: String) -> bool:
	return FR._wk_count(FR.entry(npc), "gift") >= PER_WEEK

# ============================================================================================
# giving
# ============================================================================================
## Gifts given to npc, oldest first.
static func gifts(npc: String) -> Array:
	var e := FR._e_or_empty(npc)
	var g = e.get("gifts", [])
	return g if typeof(g) == TYPE_ARRAY else []

static func gave_before(npc: String, id: String) -> bool:
	for g in gifts(npc):
		if str(g.get("id", "")) == id:
			return true
	return false

## The piece waiting for npc (the oldest set aside for them), or {}.
static func waiting_for(npc: String) -> Dictionary:
	var a := asides(npc)
	for it in a:
		if not GameState.is_on_bench(str(it.uid)):
			return it
	return {}

## True when you could hand npc their piece here, now: met, not a rival, a piece waiting, in person
## (they're at this scene; not over the phone), not already given today.
static func can_give(npc: String, scene_key: String) -> bool:
	if friend_block(npc) != "" or waiting_for(npc).is_empty():
		return false
	if scene_key == "" or scene_key == "venue_online" or not FR.here(npc, scene_key):
		return false
	return int(FR.entry(npc).get("gift_day", -1)) != GameState.day

## Friends here who have a piece waiting.
static func giftable_at(scene_key: String) -> Array:
	var out: Array = []
	for npc in FR.friends():
		if can_give(str(npc), scene_key):
			out.append(str(npc))
	return out

## Gives npc the piece (uid; default the one waiting). The piece leaves your stock, the reaction is
## recorded, the warmth goes in through FR.add. Returns react()'s result plus {npc, uid, id, name, pts,
## tier, up, learned (the like's People-page words, or "")}; {} if it couldn't happen.
static func give(npc: String, uid := "") -> Dictionary:
	var inst: Dictionary = GameState.get_item(uid) if uid != "" else waiting_for(npc)
	if inst.is_empty() or friend_block(npc) != "" or block_reason(inst) != "":
		return {}
	uid = str(inst.uid)
	var r := react(npc, inst)
	var pts := gift_points(npc, r)
	var e := FR.entry(npc)
	FR._wk_bump(e, "gift")
	var nm := str(ItemDB.get_def(str(inst.id)).get("name", "piece"))
	if typeof(e.get("gifts", null)) != TYPE_ARRAY:
		e["gifts"] = []
	(e["gifts"] as Array).append({"d": GameState.day, "id": str(inst.id), "name": nm, "set": _set_id(str(inst.id)),
		"r": str(r.r), "pts": pts, "knew": bool(r.knew), "special": bool(r.special), "repeat": bool(r.repeat),
		"value": int(r.value)})
	e["gift_day"] = GameState.day
	var learned := ""
	if str(r.learn) != "":
		var heard: Array = e.get("heard", [])
		if not heard.has(str(r.learn)):
			heard.append(str(r.learn))
			e["heard"] = heard
			for h in FR.def(npc).get("likes", []):
				if str(h.get("id", "")) == str(r.learn):
					learned = str(h.get("text", ""))
	if str(r.dislike) != "":
		var dk: Array = e.get("dislikes_known", [])
		if not dk.has(str(r.dislike)):
			dk.append(str(r.dislike))
		e["dislikes_known"] = dk
	inst.erase("aside")
	inst.erase("aside_day")
	GameState.stats["gifts_given"] = int(GameState.stats.get("gifts_given", 0)) + 1
	GameState.stats["gifts_value"] = int(GameState.stats.get("gifts_value", 0)) + int(r.value)
	GameState.remove_item(uid, "gift:" + npc, "A gift for " + FR.name_of(npc))
	var why := "gift:the %s (%s)" % [nm, word(str(r.r))]
	var res: Dictionary
	if pts > 0:
		res = FR.add(npc, pts, why)
	else:
		FR._hist(e, 0, "")
		res = FR._after(npc, FR.tier(npc))
	var out := r.duplicate()
	out.merge({"npc": npc, "uid": uid, "id": str(inst.id), "name": nm, "pts": pts, "tier": res.tier, "up": res.up,
		"learned": learned, "line": FR._text(npc, str(r.line).replace("{item}", nm))})
	return out

static func word(r: String) -> String:
	return str(WORDS.get(r, r))

## A People-page line for a gift: "Gave: Hollis Bluebird Teacup · loved it".
static func gift_line(g: Dictionary) -> String:
	var t := "Gave: %s · %s" % [str(g.get("name", "?")), word(str(g.get("r", "")))]
	if bool(g.get("knew", false)) and str(g.get("r", "")) == "loved":
		t += " (I knew they'd like it)"
	elif bool(g.get("special", false)):
		t += " (a special one)"
	return t

## The dislikes you've met with npc, as People-page words.
static func known_dislikes(npc: String) -> Array:
	var dk: Array = FR._e_or_empty(npc).get("dislikes_known", [])
	var out: Array = []
	for dl in gift_def(npc).get("dislikes", []):
		if dk.has(str(dl.get("id", ""))):
			out.append(str(dl.get("text", "")))
	return out

# ============================================================================================
# what you'd guess, before you give (the picker, the chat slip): only from what you know
# ============================================================================================
## Your read on how npc would take a piece, from what you've heard (never their hidden taste):
## {sure: bool (a like you've heard matches it, or a special piece of a like you've heard), text,
## repeat, week_used, dislike (a dislike you've met matches it)}.
static func forecast(npc: String, inst: Dictionary) -> Dictionary:
	var out := {"sure": false, "text": "", "repeat": gave_before(npc, str(inst.get("id", ""))), "week_used": week_used(npc), "dislike": false}
	var g := gift_def(npc)
	for h in _likes(npc):
		if FR.is_known(npc, h) and match_of(h, inst) != "":
			out.sure = true
			out.text = "you know: " + _lc(str(h.get("text", "")))
			break
	if not out.sure:
		var dk: Array = FR._e_or_empty(npc).get("dislikes_known", [])
		for dl in g.get("dislikes", []):
			if dk.has(str(dl.get("id", ""))) and match_of(dl, inst) != "":
				out.dislike = true
				out.text = "not for them: " + _lc(str(dl.get("text", "")))
				break
	if out.text == "":
		out.text = "no idea yet what %s'd make of it" % str(PRONOUN.get(npc, "they"))
	return out

static func _lc(t: String) -> String:
	var s := t.split(".")[0].split(":")[0]
	return s.substr(0, 1).to_lower() + s.substr(1)

## The note under a friend's name in the picker / on the slip: what you know, a repeat, the week.
static func note_for(npc: String, inst: Dictionary) -> String:
	var f := forecast(npc, inst)
	var parts: Array = [str(f.text)]
	if bool(f.repeat):
		parts.append("you gave %s one of these already" % FR.name_of(npc))
	if bool(f.week_used):
		parts.append("this week's gift is given: this one would just be kind")
	return " · ".join(parts)

# ============================================================================================
# a gift idea: bringing home a piece a friend you know would love
# ============================================================================================
## The friend you know would love this piece (a like you've heard, a match), or "" (met, not a rival,
## nothing set aside for them yet).
static func idea_for(inst: Dictionary) -> String:
	if block_reason(inst) != "" or count() >= MAX_ASIDE:
		return ""
	for npc in FR.friends():
		var n := str(npc)
		if friend_block(n) != "" or not asides(n).is_empty():
			continue
		if bool(forecast(n, inst).sure) and not gave_before(n, str(inst.get("id", ""))):
			return n
	return ""
