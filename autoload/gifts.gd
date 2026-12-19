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
## Reactions (react(npc, inst), read-only): from people.json, the friend's likes and their "gift" block.
## A like names the THING (items / makers / sets / subs = item subcategories / words in the name: its own
## "gift" line, which describes every one of them) inside a broader FIELD (cats: its "near" line, a near
## miss that names the like and never the object). Taste is a dealer's skill: a brooch for June, not any
## jewelry; a Ridgeway plane for Ike, not any tool.
##   loved    a like's thing (heard or not; knew = you'd heard it: "You knew she'd love it"), or their
##            story piece (gift.special, from the tier that like is told at: +SPECIAL_PTS, and a lasting
##            "keeps" line on their People page and on later visits)
##   liked    a like's field but not the thing (near), or a field they're fond of (gift.fond; remembered
##            on their page once a gift shows it)
##   neutral  nothing either way
##   kind     a dislike. A dislike that names the piece (a mug for Dot) comes before any like; a dislike's
##            field comes before a like's field. Never hidden: met once, it's on their page and the picker.
##   A second piece of a set you gave them before adds SET_PTS (once per set). A trinket (a common piece
##   under JUNK_BASE) that isn't the thing itself drops one step; so does a copy (always with Dot, June or
##   Vivian; with anyone once you know it's a copy). The step-downs clear the special.
## A loved or liked piece of an unheard like at or below their tier writes that like into their People page.
##
## Warmth (give): FR.add only (never rel()): PTS[reaction], + VALUE_STEPS on a loved piece only (a fine
## piece they love costs real money and counts for it: $50 +1, $150 +2; a near miss or a mismatch earns
## nothing for its price), + special; half for a piece the same as one you've given them before (repeat,
## flagged before you give it); and only a friend's first gift of the week counts (the rest are just
## kind: gift_points 0, said before you give it). The piece leaves your stock (GameState.remove_item, to
## "gift:<npc>"), so a gift costs what it would have sold for. (A visit is 5-10, a chat 2: a gift is a
## nudge, a story piece a real moment.) Each gift is remembered on the friend's entry (FR.entry(npc).gifts:
## {d, id, name, set, r, pts, knew, special, sw (story | set), setb, repeat, value, m (a later visit
## mentioned it)}), on their People page ("Gave: ... · loved it") and on later visits (remembered()).

const FR := preload("res://autoload/friendship.gd")
const LK := preload("res://autoload/larkspur.gd")

const MAX_ASIDE := 3
const RANKS := ["kind", "neutral", "liked", "loved"]
## loved = a like's very thing; liked = its field (a near miss) or a fond field; neutral; kind = a dislike
const PTS := {"loved": 3, "liked": 2, "neutral": 1, "kind": 0}
## their story piece
const SPECIAL_PTS := 3
## the second piece of a set you gave them before (once per set)
const SET_PTS := 1
## [market value at least, extra warmth], highest first: a fine piece they love counts for what it cost
## you (only on loved: a near miss or a mismatch earns nothing for its price)
const VALUE_STEPS := [[150, 2], [50, 1]]
## a common piece with a catalogue value under this is a trinket, not a present (unless it's the thing)
const JUNK_BASE := 25
## the precise matches: the piece is the thing the like names
const EXACT := ["items", "makers", "sets", "subs", "words"]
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
	# rw21 r2: a masterwork still in pieces (autoload/riverbank.gd in_pieces)
	if load("res://autoload/riverbank.gd").in_pieces(inst):
		return "Half restored: finish it at the workshop first."
	# rw15: a friend's provenance object, held for their chapter (the Marguerite's clock goes back to Ike)
	var chb: String = load("res://autoload/chapters.gd").block_reason(inst)
	if chb != "":
		return chb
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

## How an entry (like / dislike / special) matches a piece: "items" | "makers" | "sets" | "subs" |
## "words" (the precise matches: the thing itself) | "cats" (the broad field) | "".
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
	if (h.get("subs", []) as Array).has(str(def.get("subcategory", ""))):
		return "subs"
	var nm := str(def.get("name", "")).to_lower()
	for w in h.get("words", []):
		if nm.find(str(w).to_lower()) >= 0:
			return "words"
	if (h.get("cats", []) as Array).has(str(def.get("category", ""))):
		return "cats"
	return ""

## True for a precise match (the piece is the thing the like or dislike names).
static func is_exact(m: String) -> bool:
	return m in EXACT

## A common piece worth little (catalogue value under JUNK_BASE): a trinket, not a present, unless it's
## the very thing they like.
static func is_trinket(inst: Dictionary) -> bool:
	var def := ItemDB.get_def(str(inst.get("id", "")))
	return int(def.get("base_value", 0)) < JUNK_BASE and int(def.get("rarity", 1)) <= 1

static func _rank_down(r: String) -> String:
	return RANKS[maxi(0, RANKS.find(r) - 1)]

## How npc would take this piece (nothing changes): {r: loved|liked|neutral|kind, like (id), knew,
## exact (the piece is the thing a like names), near (a like's field but not the thing), special,
## special_why ("story" | "set"), dislike (id), line, copy, junk, learn (a like the gift would write
## into their page), fond (a fond category it'd write in), repeat, value}.
## Order: their story piece; a dislike that names the piece; a like that names it (loved, its own line,
## heard or not); a dislike by field; a like by field (liked, the like's "near" line); a fond field
## (liked); else neutral. Then a second piece of a set (once per set), a trinket and a copy step down.
static func react(npc: String, inst: Dictionary) -> Dictionary:
	var g := gift_def(npc)
	var id := str(inst.get("id", ""))
	var def := ItemDB.get_def(id)
	var t := maxi(FR.tier(npc), 0)
	var out := {"r": "neutral", "like": "", "knew": false, "exact": false, "near": false, "special": false, "special_why": "",
		"dislike": "", "line": "", "copy": false, "junk": false, "learn": "", "fond": "", "repeat": gave_before(npc, id),
		"value": ItemDB.market_value(inst)}
	var done := false
	# a piece tied to their story (from the tier that like is told at)
	for sp in g.get("special", []):
		if (sp.get("items", []) as Array).has(id) and t >= int(sp.get("tier", 0)) and FR.gate_open(sp.get("flag", null)):
			out.r = "loved"
			out.exact = true
			out.special = true
			out.special_why = "story"
			out.line = str(sp.get("line", ""))
			out.like = str(sp.get("like", ""))
			done = true
			break
	# a dislike that names the piece (a mug for Dot): before any like
	if not done:
		for dl in g.get("dislikes", []):
			if is_exact(match_of(dl, inst)):
				_dislike(out, dl)
				done = true
				break
	var likes := _likes(npc)
	# a like that names the piece (by item, maker, set, kind or name): loved, heard or not
	if not done:
		for h in likes:
			if is_exact(match_of(h, inst)):
				out.r = "loved"
				out.exact = true
				out.like = str(h.id)
				out.line = str(h.get("gift", ""))
				done = true
				break
	# a dislike by field (toys for June)
	if not done:
		for dl in g.get("dislikes", []):
			if match_of(dl, inst) == "cats":
				_dislike(out, dl)
				done = true
				break
	# a like's field but not the thing: liked, and they say what they do like
	if not done:
		for h in likes:
			if match_of(h, inst) == "cats":
				out.r = "liked"
				out.near = true
				out.like = str(h.id)
				out.line = str(h.get("near", ""))
				done = true
				break
	if not done and (g.get("fond", []) as Array).has(str(def.get("category", ""))):
		out.r = "liked"
		out.fond = str(def.get("category", ""))
	if out.like != "":
		for h in FR.def(npc).get("likes", []):
			if str(h.get("id", "")) == str(out.like):
				out.knew = FR.is_known(npc, h)
				if not out.knew and int(h.get("tier", 0)) <= t and FR.gate_open(h.get("flag", null)):
					out.learn = str(h.id)
	# goes with a set piece you gave them before (another piece of the same set): once per set
	var sid := _set_id(id)
	if sid != "" and not bool(out.special) and out.r in ["loved", "liked"] and not set_bonus_had(npc, sid):
		for pg in gifts(npc):
			if str(pg.get("set", "")) == sid and str(pg.get("id", "")) != id:
				out.special = true
				out.special_why = "set"
				break
	# a trinket isn't much of a present, unless it's the very thing
	if not bool(out.exact) and is_trinket(inst) and out.r != "kind":
		out.junk = true
		out.r = "neutral" if out.r in ["loved", "liked"] else "kind"
		out.special = false
		out.special_why = ""
		out.near = false
		out.fond = ""
	# a copy: they know (and so do you, if you've spotted it)
	if not bool(inst.get("authentic", true)) and (bool(inst.get("repro_known", false)) or EYE.has(npc)):
		out.copy = true
		out.r = _rank_down(str(out.r))
		if out.r != "loved":
			out.special = false
			out.special_why = ""
	out.line = _pick_line(npc, out)
	return out

static func _dislike(out: Dictionary, dl: Dictionary) -> void:
	out.r = "kind"
	out.dislike = str(dl.get("id", ""))
	out.line = str(dl.get("line", ""))

## True once npc has had the "goes with the other one" bonus for set sid.
static func set_bonus_had(npc: String, sid: String) -> bool:
	for pg in gifts(npc):
		if str(pg.get("set", "")) == sid and bool(pg.get("setb", false)):
			return true
	return false

## The words they say: a copy's or a repeat's line first, then the set line, the special / matched like's
## own line (loved), a like's near-miss line, a dislike's; else the reaction's pool (rotating with the
## gifts you've given them). Pool lines never describe the piece.
static func _pick_line(npc: String, r: Dictionary) -> String:
	var g := gift_def(npc)
	if bool(r.copy) and str(g.get("copy", "")) != "":
		return str(g.copy)
	if bool(r.repeat) and str(g.get("again", "")) != "":
		return str(g.again)
	if str(r.special_why) == "set" and str(g.get("set", "")) != "":
		return str(g.set)
	if str(r.r) == "loved" and bool(r.exact) and str(r.line) != "":
		return str(r.line)
	if str(r.r) == "liked" and bool(r.near) and str(r.line) != "":
		return str(r.line)
	if str(r.r) == "kind" and str(r.dislike) != "" and str(r.line) != "":
		return str(r.line)
	var pool: Array = g.get(str(r.r), [])
	if pool.is_empty():
		return "Thank you."
	return str(pool[gifts(npc).size() % pool.size()])

## The warmth this reaction would bring now: PTS, + VALUE_STEPS for a piece they love (a fine piece
## costs real money and counts for it; nothing extra for a near miss or a mismatch), + SPECIAL_PTS for
## their story piece or SET_PTS for the second piece of a set (once a set), half for a repeat, and nothing
## past the week's PER_WEEK gift (or from a rival).
static func gift_points(npc: String, r: Dictionary) -> int:
	if FR.tier(npc) < 0 or week_used(npc):
		return 0
	var rr := str(r.get("r", "neutral"))
	var p := int(PTS.get(rr, 0))
	if rr == "loved":
		p += value_bonus(int(r.get("value", 0)))
	if bool(r.get("special", false)):
		p += SPECIAL_PTS if str(r.get("special_why", "story")) == "story" else SET_PTS
	if bool(r.get("repeat", false)) and p > 0:
		p = maxi(1, p / 2)
	return p

## Extra warmth for a loved piece worth this much (VALUE_STEPS, the highest step met).
static func value_bonus(v: int) -> int:
	for st in VALUE_STEPS:
		if v >= int(st[0]):
			return int(st[1])
	return 0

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
## tier, up, learned (the like's People-page words, or ""), fond_learned (a category label, or ""),
## keeps (the lasting About line a story piece leaves, or "")}; {} if it couldn't happen.
static func give(npc: String, uid := "") -> Dictionary:
	var inst: Dictionary = GameState.get_item(uid) if uid != "" else waiting_for(npc)
	if inst.is_empty() or friend_block(npc) != "" or block_reason(inst) != "":
		return {}
	uid = str(inst.uid)
	var r := react(npc, inst)
	var pts := gift_points(npc, r)
	var was_week := week_used(npc)
	var e := FR.entry(npc)
	FR._wk_bump(e, "gift")
	var nm := str(ItemDB.get_def(str(inst.id)).get("name", "piece"))
	if typeof(e.get("gifts", null)) != TYPE_ARRAY:
		e["gifts"] = []
	(e["gifts"] as Array).append({"d": GameState.day, "id": str(inst.id), "name": nm, "set": _set_id(str(inst.id)),
		"r": str(r.r), "pts": pts, "knew": bool(r.knew), "special": bool(r.special), "sw": str(r.special_why),
		"setb": str(r.special_why) == "set" and pts > 0, "repeat": bool(r.repeat), "value": int(r.value)})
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
	var fond_learned := ""
	if str(r.fond) != "":
		var fk: Array = e.get("fond_known", [])
		if not fk.has(str(r.fond)):
			fk.append(str(r.fond))
			fond_learned = cat_label(str(r.fond))
		e["fond_known"] = fk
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
	out.merge({"npc": npc, "uid": uid, "id": str(inst.id), "name": nm, "pts": pts, "tier": res.tier, "up": res.up, "week": was_week,
		"learned": learned, "fond_learned": fond_learned, "keeps": _keeps_for(npc, str(inst.id)) if str(r.special_why) == "story" else "",
		"line": FR._text(npc, str(r.line).replace("{item}", nm))})
	return out

static func word(r: String) -> String:
	return str(WORDS.get(r, r))

static func pronoun(npc: String) -> String:
	return str(PRONOUN.get(npc, "they"))

static func cat_label(c: String) -> String:
	return str(ItemDB.CATEGORY_LABELS.get(c, c.capitalize()))

## A People-page line for a gift: "Gave: Hollis Bluebird Teacup · loved it (you knew she'd love it)".
static func gift_line(g: Dictionary, npc := "") -> String:
	var t := "Gave: %s · %s" % [str(g.get("name", "?")), word(str(g.get("r", "")))]
	if bool(g.get("special", false)) and str(g.get("sw", "story")) == "story":
		t += " (a special one)"
	elif bool(g.get("knew", false)) and str(g.get("r", "")) == "loved":
		t += " (you knew %s'd love it)" % pronoun(npc)
	elif bool(g.get("special", false)):
		t += " (it goes with the other one)"
	return t

## The dislikes you've met with npc, as People-page words.
static func known_dislikes(npc: String) -> Array:
	var dk: Array = FR._e_or_empty(npc).get("dislikes_known", [])
	var out: Array = []
	for dl in gift_def(npc).get("dislikes", []):
		if dk.has(str(dl.get("id", ""))):
			out.append(str(dl.get("text", "")))
	return out

## Fields a gift showed they're fond of (no hint ever says so), as category labels.
static func known_fond(npc: String) -> Array:
	var out: Array = []
	for c in FR._e_or_empty(npc).get("fond_known", []):
		out.append(cat_label(str(c)))
	return out

# ============================================================================================
# what stays: a story piece's lasting line, and past gifts mentioned on later visits
# ============================================================================================
static func _keeps_for(npc: String, id: String) -> String:
	for sp in gift_def(npc).get("special", []):
		if (sp.get("items", []) as Array).has(id):
			return str(sp.get("keeps", ""))
	return ""

## The lasting lines the story pieces you've given npc left (their People page's About).
static func keeps_lines(npc: String) -> Array:
	var out: Array = []
	for g in gifts(npc):
		if bool(g.get("special", false)) and str(g.get("sw", "story")) == "story":
			var k := _keeps_for(npc, str(g.get("id", "")))
			if k != "" and not out.has(k):
				out.append(k)
	return out

## On a later visit: where a past gift lives now ({i: its index in gifts(npc), text}), the oldest one not
## mentioned yet, given before today, that didn't go down as "kind of you"; {} if none.
static func remembered(npc: String) -> Dictionary:
	var gl := gifts(npc)
	var sh: Array = gift_def(npc).get("shown", [])
	if sh.is_empty():
		return {}
	for i in gl.size():
		var g: Dictionary = gl[i]
		if bool(g.get("m", false)) or int(g.get("d", 0)) >= GameState.day or str(g.get("r", "")) == "kind":
			continue
		var k := _keeps_for(npc, str(g.get("id", ""))) if bool(g.get("special", false)) and str(g.get("sw", "story")) == "story" else ""
		var t := str(sh[0] if str(g.get("r", "")) == "loved" or sh.size() < 2 else sh[1])
		if k != "":
			t = "%s %s" % [FR.name_of(npc), k.substr(0, 1).to_lower() + k.substr(1)]
		return {"i": i, "text": t.replace("{item}", str(g.get("name", "piece")))}
	return {}

## Marks gifts(npc)[i] as mentioned (a visit said where it lives).
static func mark_remembered(npc: String, i: int) -> void:
	var gl := gifts(npc)
	if i >= 0 and i < gl.size():
		(gl[i] as Dictionary)["m"] = true

# ============================================================================================
# what you'd guess, before you give (the picker, the chat slip): only from what you know
# ============================================================================================
## Your read on how npc would take a piece, from what you know (heard likes, dislikes you've met, fields
## a gift showed they're fond of; never their hidden taste), in react()'s order:
## {sure (a like you've heard names the piece: "SHE'D LOVE IT"), near (a heard like's field, not the
## thing), fond, dislike (a dislike you've met), trinket, copy (you know it's a copy), text, short,
## repeat, week_used}. A known dislike is never hidden behind a like's field; a trinket or a known copy
## gets no ribbon; an eye for copies (Dot, June, Vivian) is noted on a piece that might be one.
static func forecast(npc: String, inst: Dictionary) -> Dictionary:
	var out := {"sure": false, "near": false, "fond": false, "dislike": false, "trinket": false, "copy": false, "text": "",
		"short": "", "repeat": gave_before(npc, str(inst.get("id", ""))), "week_used": week_used(npc)}
	var g := gift_def(npc)
	var dk: Array = FR._e_or_empty(npc).get("dislikes_known", [])
	var known_dl := (g.get("dislikes", []) as Array).filter(func(dl): return dk.has(str(dl.get("id", ""))))
	var heard := _likes(npc).filter(func(h): return FR.is_known(npc, h))
	var said := false
	for dl in known_dl:
		if is_exact(match_of(dl, inst)):
			_fc_dislike(out, npc, dl)
			said = true
			break
	if not said:
		for h in heard:
			if is_exact(match_of(h, inst)):
				out.sure = true
				out.short = _short(h)
				out.text = "you know: " + out.short
				said = true
				break
	if not said:
		for dl in known_dl:
			if match_of(dl, inst) == "cats":
				_fc_dislike(out, npc, dl)
				said = true
				break
	if not said:
		for h in heard:
			if match_of(h, inst) == "cats":
				out.near = true
				out.short = _short(h)
				out.text = "near what %s likes (%s), not quite it" % [pronoun(npc), out.short]
				said = true
				break
	if not said and (FR._e_or_empty(npc).get("fond_known", []) as Array).has(str(ItemDB.get_def(str(inst.get("id", ""))).get("category", ""))):
		out.fond = true
		out.text = "%s seemed pleased with %s before" % [pronoun(npc), cat_label(str(ItemDB.get_def(str(inst.get("id", ""))).get("category", ""))).to_lower()]
		said = true
	if not bool(out.sure) and not bool(out.dislike) and is_trinket(inst):
		out.trinket = true
		out.near = false
		out.fond = false
		out.text = "a trinket: not much of a present"
		said = true
	if not said:
		out.text = "no idea yet what %s'd make of it" % pronoun(npc)
	if bool(inst.get("repro_known", false)) and not bool(inst.get("authentic", true)):
		out.copy = true
		out.sure = false
		out.text += " · it's a copy, and %s'd know" % pronoun(npc)
	elif bool(out.sure) and EYE.has(npc) and float(ItemDB.get_def(str(inst.get("id", ""))).get("repro_chance", 0.0)) > 0.0 and not bool(inst.get("appraised", false)):
		out.text += " (if it's not a copy: %s'd spot one)" % pronoun(npc)
	return out

static func _fc_dislike(out: Dictionary, npc: String, dl: Dictionary) -> void:
	out.dislike = true
	out.short = _short(dl)
	out.text = "not for %s: %s" % [_obj(npc), out.short]

static func _obj(npc: String) -> String:
	return {"she": "her", "he": "him"}.get(pronoun(npc), "them")

## A like's or dislike's few words ("brooches", "Hollis & Wren china"), as written.
static func _short(h: Dictionary) -> String:
	var s := str(h.get("short", ""))
	if s != "":
		return s
	var t := str(h.get("text", "")).split(".")[0].split(":")[0]
	return t.substr(0, 1).to_lower() + t.substr(1)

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
const IDEA_RANK := {"items": 5, "makers": 4, "sets": 3, "subs": 2, "words": 2}

## The friend you know would love this piece most surely (a like you've heard names it: by the very
## item first, then its maker, its set, its kind), or "" (met, not a rival, nothing set aside for them).
static func idea_for(inst: Dictionary) -> String:
	if block_reason(inst) != "" or count() >= MAX_ASIDE:
		return ""
	var best := ""
	var best_rank := 0
	for npc in FR.friends():
		var n := str(npc)
		if friend_block(n) != "" or not asides(n).is_empty() or gave_before(n, str(inst.get("id", ""))):
			continue
		if not bool(forecast(n, inst).sure):
			continue
		for h in _likes(n):
			if FR.is_known(n, h):
				var rk := int(IDEA_RANK.get(match_of(h, inst), 0))
				if rk > best_rank:
					best_rank = rk
					best = n
	return best
