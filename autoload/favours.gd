extends RefCounted
## Rework step 17: favours by friendship tier. Not an autoload: a static helper over GameState.favours
## (saved; old saves start empty) and the friendship tiers (autoload/friendship.gd).
##   const FV := preload("res://autoload/favours.gd")
##
## A friend's favour is the friendship's tangible return: it gives back time or opens an option, each in a
## different direction, so who you get close to shapes how you play. It unlocks at Friend (level 1) and
## improves at Close friend (2) and Kindred spirit (3). It starts working once they've OFFERED it: a short
## scene (data/story/rw17_favours.vn, `<npc>_f<level>`) the next time you're with them in person (the chat
## slip's "<Name> has a favour to offer", or at the end of a day or evening visit; scenes/hub/favour_ui.gd).
## level(npc) = the lower of what the tier allows now and what they've offered, so a friendship that
## slips (the story's sore moments, the rival band) PAUSES the favour; it comes back by itself, with no
## second scene. Nothing here adds warmth or moves rel(): favours are friendship's return, never its fuel,
## and never gift-driven (a gift only ever counts toward the tier).
## Text: data/favours.json (name, lines, toast, where, paused). People page: "What they'll do for you".
##
## The seven (levels Friend / Close / Kindred), each kept clear of the step-13 visit perks:
##   dot      a friend's rate: her cut 12% / 10% / 8% (was 15%; Mall Standing's Pearl still takes a bit
##            more off, never under 5%). The visit perk (no cut at all, the day you sit with her) stands.
##   ike      donation calls: a Wednesday-morning call about a good piece in at the back door, held at the
##            till until closing tomorrow / picked with your eye and held three days / Saturdays too, and
##            dropped round to the Nest (no trip). At thrift sticker (half its worth at most).
##   benny    cross-listing: 1 / 2 / 3 booth pieces on his Swapline page too, at your tag, no fee; a nightly
##            chance a follower buys one (quicker at Kindred). The piece stays on your shelf till then.
##   june     the finder: a request you place (a set piece you're missing, a regular's ask / anything in
##            your notebook / two at a time), found in 7 / 5 / 3 days, waiting at Albright's a week at her
##            ticket. Never Larkspur, never a story piece.
##   marisol  preview day: the day before a sale (no sale today, one tomorrow, not a story sale), an hour
##            round the house, 1 / 2 / 3 pieces held at the tag (Kindred: at her floor). They're gone from
##            the sale when it opens.
##   gus      a word before the sale: which unit hides a standout (or none), once a week / every sale /
##            and what it is. Read from the day's real units.
##   vivian   a second opinion: 1 / 3 / 6 pieces a week appraised from a photo (an expert's spread, copies
##            spotted; Kindred: always). Never Larkspur. Only once you're not rivals (her tier counts).

const FR := preload("res://autoload/friendship.gd")
const DATA_PATH := "res://data/favours.json"
const SCRIPT := "rw17_favours"
## level -> the friendship tier it needs (Friend 2, Close 3, Kindred 4)
const LV_TIER := [99, 2, 3, 4]
const LV_NAMES := ["", "Friend", "Close friend", "Kindred spirit"]

const DOT_RATE := [0.15, 0.12, 0.10, 0.08]
## Ike: weekdays he rings (Mon = 0), days he holds it at the till after the call (L3 drops it round).
const IKE_DAYS := [[], [2], [2], [2, 5]]
const IKE_HOLD := [0, 1, 3, 0]
const BENNY_SLOTS := [0, 1, 2, 3]
## Benny's page: a follower's chance a night to buy a piece tagged at its street value (a = 1), x a^2,
## clamped; his followers are quicker at Kindred.
const BENNY_P := 0.15
const BENNY_P_MIN := 0.03
const BENNY_P_MAX := 0.35
const BENNY_KINDRED := 1.25
const JUNE_DAYS := [0, 7, 5, 3]
const JUNE_SLOTS := [0, 1, 1, 2]
## Days a found piece waits at Albright's before June puts it in her window.
const JUNE_KEEP := 7
const PREVIEW_PICKS := [0, 1, 2, 3]
const PREVIEW_MINS := 60
const VIV_PER_WEEK := [0, 1, 3, 6]

static var _data: Dictionary = {}

# ============================================================================================
# data & state
# ============================================================================================
static func defs() -> Dictionary:
	if _data.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
		_data = d if typeof(d) == TYPE_DICTIONARY else {}
	return _data

static func def(npc: String) -> Dictionary:
	var d = defs().get(npc, {})
	return d if typeof(d) == TYPE_DICTIONARY else {}

static func has_favour(npc: String) -> bool:
	return not def(npc).is_empty()

static func friends() -> Array:
	return FR.friends().filter(func(n): return has_favour(str(n)))

## GameState.favours (made on first use; a save from before step 17 has none: nothing offered yet).
static func st() -> Dictionary:
	if typeof(GameState.favours) != TYPE_DICTIONARY:
		GameState.favours = {}
	return GameState.favours

static func ent(npc: String) -> Dictionary:
	var s := st()
	if not s.has(npc) or typeof(s[npc]) != TYPE_DICTIONARY:
		s[npc] = {"told": 0}
	return s[npc]

static func _e(npc: String) -> Dictionary:
	var s := st()
	return s[npc] if s.has(npc) and typeof(s[npc]) == TYPE_DICTIONARY else {}

static func _week(d := -1) -> int:
	return int(((GameState.day if d < 0 else d) - 1) / 7)

static func _rng(salt: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s|%d|%s" % [str(GameState.stats.get("run_id", "")), int(GameState.market.get("seed", 0)) if GameState.market is Dictionary else 0, salt])
	return r

# ============================================================================================
# levels: unlocked by the tier, working once offered, paused while the friendship has slipped
# ============================================================================================
## The level the friendship allows right now (0..3): Friend 1, Close 2, Kindred 3; 0 while not met or in the
## rival band / below Friend.
static func unlocked(npc: String) -> int:
	if not has_favour(npc) or not FR.met(npc):
		return 0
	var t := FR.tier(npc)
	if t < 2:
		return 0
	return clampi(t - 1, 0, 3)

## The highest level they've offered you (their scene played).
static func told(npc: String) -> int:
	return int(_e(npc).get("told", 0))

## The level working now: offered, and still allowed by the tier.
static func level(npc: String) -> int:
	return mini(unlocked(npc), told(npc))

## Offered before, but the friendship has slipped below it (on the outs, a sore moment): it waits.
static func paused(npc: String) -> bool:
	return told(npc) > 0 and unlocked(npc) < told(npc)

## The next level they'd like to offer (0 = nothing to offer).
static func pending(npc: String) -> int:
	var u := unlocked(npc)
	var t := told(npc)
	return t + 1 if u > t else 0

## Not on a big story day (the town's event, a set piece, the finale): favours wait a day like chapters.
static func story_quiet() -> bool:
	return load("res://autoload/chapters.gd").story_day() == ""

## Friends here (at this Router scene) with a favour to offer now, and an in-person moment for it.
static func offer_at(scene_key: String) -> Array:
	var out: Array = []
	if not story_quiet():
		return out
	for npc in friends():
		var n := str(npc)
		if pending(n) > 0 and FR.here(n, scene_key):
			out.append(n)
	return out

## Marks levels up to `lvl` offered (the scene played). Never warmth, never rel.
static func tell(npc: String, lvl: int) -> void:
	var e := ent(npc)
	if lvl > int(e.get("told", 0)):
		e["told"] = clampi(lvl, 0, 3)
		e["told_d"] = GameState.day

static func label_for(npc: String, lvl: int) -> String:
	return "%s_f%d" % [npc, clampi(lvl, 1, 3)]

static func fav_name(npc: String) -> String:
	return str(def(npc).get("name", "A favour"))

static func line(npc: String, lvl: int) -> String:
	var ls: Array = def(npc).get("lines", [])
	return str(ls[lvl]) if lvl >= 0 and lvl < ls.size() else ""

static func toast_line(npc: String, lvl: int) -> String:
	var ls: Array = def(npc).get("toast", [])
	return str(ls[lvl]) if lvl >= 0 and lvl < ls.size() else ""

## The People page's "What they'll do for you": [{t, state: "on"|"paused"|"offer"|"next"|"later", lvl}].
## Levels they've offered in ink ("paused" in pencil while it waits), one still to be offered in red pen,
## the next one up in pencil with the tier it needs.
static func page_rows(npc: String) -> Array:
	var out: Array = []
	if not has_favour(npc):
		return out
	var lv := level(npc)
	var tl := told(npc)
	var un := unlocked(npc)
	for l in range(1, 4):
		var st_: String
		if l <= lv:
			st_ = "on"
		elif l <= tl:
			st_ = "paused"
		elif l <= un:
			st_ = "offer"
		elif l == maxi(tl, un) + 1:
			st_ = "next"
		else:
			continue
		out.append({"t": line(npc, l), "state": st_, "lvl": l})
	return out

# ============================================================================================
# Dot: a friend's rate
# ============================================================================================
static func dot_rate() -> float:
	return float(DOT_RATE[level("dot")])

# ============================================================================================
# Ike: donation calls
# ============================================================================================
## Today's call from Ike ({} if none): {day, inst, price, state: "offer"|"held"|"taken"|"declined"|
## "lapsed"|"sent", until, lvl}. Made the first time it's asked for on a call morning.
static func ike_call(make := true) -> Dictionary:
	var e := _e("ike")
	var c: Dictionary = e.get("call", {}) if typeof(e.get("call", {})) == TYPE_DICTIONARY else {}
	if not c.is_empty() and int(c.get("day", -1)) == GameState.day:
		return c
	if not make or not ike_due():
		return {}
	c = _ike_make()
	if c.is_empty():
		return {}
	ent("ike")["call"] = c
	return c

## A call morning: the favour's on, one of his days, nothing waiting at the till from the last call,
## not on a big story day, the day not over.
static func ike_due() -> bool:
	var lv := level("ike")
	if lv <= 0 or GameState.flag("game_over") or GameState.minutes_left_today() <= 0 or not story_quiet():
		return false
	if not (IKE_DAYS[lv] as Array).has(GameState.weekday_index()):
		return false
	var c: Dictionary = _e("ike").get("call", {}) if typeof(_e("ike").get("call", {})) == TYPE_DICTIONARY else {}
	if not c.is_empty() and int(c.get("day", -1)) == GameState.day:
		return false
	return ike_waiting().is_empty()

static func _ike_make() -> Dictionary:
	var lv := level("ike")
	var r := _rng("ike_call_%d" % GameState.day)
	var f := {"min_value": 35, "max_rarity": 3, "no_story": true, "quality_bias": 0.1}
	if lv >= 2:
		f = {"min_value": 45, "min_rarity": 2, "max_rarity": 4, "no_story": true, "quality_bias": 0.2}
		var cats: Array = []
		for c in ItemDB.categories():
			if GameState.specialist_for(str(c)) != "":
				cats.append(str(c))
		if not cats.is_empty():
			f["category"] = cats
	var inst := ItemDB.roll_item("thrift", r, f)
	if inst.is_empty():
		f.erase("category")
		inst = ItemDB.roll_item("thrift", r, f)
	if inst.is_empty() or LK_is(inst):
		return {}
	# Ike's honest: what he rings about is the real thing (he checked the base); not appraised
	inst["authentic"] = true
	inst["repro_known"] = false
	inst["source"] = "thrift"
	inst["provenance"] = "Ike rang about it: in at the back door of Second Chances, %s." % ["in a box of kitchen things", "under a pile of coats", "with a note that said \"for whoever\"", "in a laundry basket", "wrapped in a church bulletin"][r.randi() % 5]
	var price := clampi(ItemDB.suggested_price(inst, "thrift"), 3, 60)
	if price > 12:
		price = int(round(price / 2.0) * 2)
	return {"day": GameState.day, "inst": inst, "price": price, "state": "offer", "lvl": lv, "until": -1}

static func LK_is(inst: Dictionary) -> bool:
	var id := str(inst.get("id", ""))
	return id.begins_with("larkspur_") or str(ItemDB.get_def(id).get("set_id", "")) == "larkspur"

## Your answer on the phone. yes: Friend / Close: he holds it at the till (until closing in IKE_HOLD days);
## Kindred: he drops it round, paid now (if the till covers it). Returns what happened: "held" | "sent" |
## "short" (can't pay for a drop-off) | "declined".
static func ike_answer(yes: bool) -> String:
	var c := ike_call(false)
	if c.is_empty() or str(c.get("state", "")) != "offer":
		return ""
	if not yes:
		c["state"] = "declined"
		return "declined"
	var lv := int(c.get("lvl", level("ike")))
	if lv >= 3:
		if GameState.money < int(c.price):
			return "short"
		_hand_over(c, "Ike's call (dropped round)", "thrift")
		c["state"] = "sent"
		return "sent"
	c["state"] = "held"
	c["until"] = GameState.day + int(IKE_HOLD[lv])
	return "held"

## The piece waiting at the till for you ({} if none, or the hold has run out).
static func ike_waiting() -> Dictionary:
	var c: Dictionary = _e("ike").get("call", {}) if typeof(_e("ike").get("call", {})) == TYPE_DICTIONARY else {}
	if c.is_empty() or str(c.get("state", "")) != "held":
		return {}
	if GameState.day > int(c.get("until", -1)):
		c["state"] = "lapsed"
		return {}
	return c

## Collect it at the till (pay the sticker). False if there's nothing waiting or you can't pay.
static func ike_collect() -> bool:
	var c := ike_waiting()
	if c.is_empty() or GameState.money < int(c.price):
		return false
	_hand_over(c, "Ike's call", "thrift")
	c["state"] = "taken"
	return true

## Into your stock as bought (the price paid, the source).
static func _hand_over(c: Dictionary, why: String, src: String) -> Dictionary:
	var inst: Dictionary = (c.get("inst", {}) as Dictionary).duplicate(true)
	if inst.is_empty():
		return {}
	var price := int(c.get("price", 0))
	GameState.spend(price, why)
	inst["uid"] = GameState.next_uid()
	inst["paid"] = price
	inst["source"] = src
	inst["ask_price"] = 0
	inst["fav"] = why
	GameState.add_item(inst)
	return inst

# ============================================================================================
# Benny: cross-listing
# ============================================================================================
static func benny_slots() -> int:
	return int(BENNY_SLOTS[level("benny")])

## Why this piece can't go on Benny's page ("" = it can): it has to be on your shelf, and anything Dot
## won't sell he won't either (story, Larkspur, keepsakes, gifts, a request's piece, a listing, a whole set).
static func cross_block(inst: Dictionary) -> String:
	if inst.is_empty():
		return "nothing"
	if level("benny") <= 0:
		return "off"
	var BL = load("res://scenes/booth/booth_logic.gd")
	var uid := str(inst.get("uid", ""))
	if BL.slot_of(uid) < 0:
		return "Only pieces on your shelf."
	if LK_is(inst) or bool(inst.get("story", false)):
		return "Not that one: it's part of the story."
	if GameState.not_for_sale(inst):
		return "Not for sale."
	if BL.is_listed(uid):
		return "Already on Swapline."
	var DM = load("res://scenes/booth/dot_minder.gd")
	if (DM.held_back() as Array).has(uid):
		return "Kept back (a request, or a whole set on show)."
	return ""

## The pieces on Benny's page now (still on your shelf, still his to sell), oldest first; anything that's
## left the shelf drops off his page.
static func crossed() -> Array:
	var e := _e("benny")
	var xs: Array = e.get("x", []) if typeof(e.get("x", [])) == TYPE_ARRAY else []
	var out: Array = []
	for u in xs:
		var it := GameState.get_item(str(u))
		if not it.is_empty() and cross_block(it) == "":
			out.append(str(u))
	return out

static func is_crossed(uid: String) -> bool:
	return crossed().has(uid)

## Puts a piece on Benny's page (or takes it off). Returns "" or why not ("full" when every slot's used).
static func set_cross(uid: String, on: bool) -> String:
	var e := ent("benny")
	var xs: Array = crossed()
	if not on:
		xs.erase(uid)
		e["x"] = xs
		return ""
	var why := cross_block(GameState.get_item(uid))
	if why != "":
		return why
	if xs.has(uid):
		return ""
	if xs.size() >= benny_slots():
		return "full"
	xs.append(uid)
	e["x"] = xs
	return ""

## Tonight's chance a follower buys this piece off Benny's page.
static func benny_p(inst: Dictionary, d := -1) -> float:
	var BL = load("res://scenes/booth/booth_logic.gd")
	var ask := maxi(1, int(BL.ask_of(inst)))
	var a := clampf(float(maxi(1, ItemDB.street_value(inst))) / float(ask), 0.25, 1.8)
	var p := clampf(BENNY_P * a * a, BENNY_P_MIN, BENNY_P_MAX)
	p *= float(load("res://autoload/mall_standing.gd").swapline_factor())
	if level("benny") >= 3:
		p *= BENNY_KINDRED
	return clampf(p, 0.0, 0.6)

## The night's sales on Benny's page (GameState.end_day, before the day turns): at the tag, no fee, the
## money in the till by morning. Returns the lines for the morning's news.
static func benny_night() -> Array:
	var out: Array = []
	if level("benny") <= 0:
		return out
	for u in crossed():
		var it := GameState.get_item(u)
		var r := _rng("benny_%d_%s" % [GameState.day, u])
		if r.randf() >= benny_p(it):
			continue
		var BL = load("res://scenes/booth/booth_logic.gd")
		var price := int(BL.ask_of(it))
		var nm := str(ItemDB.get_def(str(it.id)).get("name", "piece"))
		it["sold_for"] = price
		GameState.remove_item(u, "benny:page")
		GameState.add_money(price, "Sold on Benny's page: %s" % nm)
		ItemDB.record_price(str(it.id), price, "online")
		GameState.stats["benny_sales"] = int(GameState.stats.get("benny_sales", 0)) + 1
		GameState.stats["benny_takings"] = int(GameState.stats.get("benny_takings", 0)) + price
		var e := ent("benny")
		var lg: Array = e.get("sold", []) if typeof(e.get("sold", [])) == TYPE_ARRAY else []
		lg.append({"d": GameState.day, "id": str(it.id), "price": price, "who": ["@larkfalls_finds", "@riverbend.r", "@oldstuff_june", "@mo_and_co", "@tamsin.collects"][r.randi() % 5]})
		while lg.size() > 12:
			lg.pop_front()
		e["sold"] = lg
		var xs: Array = e.get("x", [])
		xs.erase(u)
		out.append("Benny's page sold your %s overnight: +%s, no fee." % [nm, Palette.money_str(price)])
	return out

# ============================================================================================
# June: the finder
# ============================================================================================
static func june_slots() -> int:
	return int(JUNE_SLOTS[level("june")])

static func june_reqs() -> Array:
	var e := _e("june")
	var rs = e.get("reqs", [])
	return rs if typeof(rs) == TYPE_ARRAY else []

## Requests still open (looking or found and waiting).
static func june_open() -> Array:
	return june_reqs().filter(func(q): return str(q.get("state", "")) in ["looking", "found"])

static func june_free() -> int:
	return maxi(0, june_slots() - june_open().size())

## What you can ask June for now: [{id, why}] (a set you've started, a regular's request; from Close, the
## notebook). Never Larkspur, a story-only find or something she's already looking for.
static func june_options() -> Array:
	var lv := level("june")
	var out: Array = []
	if lv <= 0:
		return out
	var seen := {}
	for q in june_open():
		seen[str(q.id)] = true
	var add := func(id: String, why: String):
		if seen.has(id) or id == "":
			return
		var d := ItemDB.get_def(id)
		if d.is_empty() or d.get("loot", true) == false or str(d.get("set_id", "")) == "larkspur" or id.begins_with("larkspur_"):
			return
		if bool(ItemDB.get_set(str(d.get("set_id", ""))).get("story", false)):
			return
		seen[id] = true
		out.append({"id": id, "why": why})
	# sets you've started
	var started: Array = []
	for it in GameState.inventory:
		var sid := str(ItemDB.get_def(str(it.get("id", ""))).get("set_id", ""))
		if sid != "" and sid != "larkspur" and bool(it.get("authentic", true)) and not started.has(sid):
			started.append(sid)
	started.sort()
	for sid in started:
		var prog := ItemDB.set_progress(sid)
		if bool(prog.get("complete", false)):
			continue
		for m in prog.get("missing", []):
			add.call(str(m), "for your %s" % str(ItemDB.get_set(sid).get("name", "set")))
	# what your regulars have asked you for
	var BL = load("res://scenes/booth/booth_logic.gd")
	for r in BL.active_requests():
		add.call(str(r.req.get("id", "")), "%s asked for one" % str(BL.cname(str(r.cid))))
	if lv >= 2:
		var ids: Array = []
		for id in GameState.notebook.keys():
			var d := ItemDB.get_def(str(id))
			if not d.is_empty() and int(d.get("rarity", 1)) <= 4 and int(d.get("base_value", 0)) >= 20:
				ids.append(str(id))
		ids.sort_custom(func(a, b): return int(ItemDB.get_def(a).get("base_value", 0)) > int(ItemDB.get_def(b).get("base_value", 0)))
		for id in ids:
			add.call(str(id), "in your notebook")
	return out

## Ask June to find `id`. Returns the request ({} if no slot / not allowed).
static func june_place(id: String) -> Dictionary:
	if june_free() <= 0:
		return {}
	var ok := false
	for o in june_options():
		if str(o.id) == id:
			ok = true
	if not ok:
		return {}
	var lv := level("june")
	var q := {"id": id, "placed": GameState.day, "ready": GameState.day + int(JUNE_DAYS[lv]), "state": "looking", "lvl": lv}
	var e := ent("june")
	var rs: Array = june_reqs()
	rs.append(q)
	while rs.size() > 10 and not ["looking", "found"].has(str(rs[0].get("state", ""))):
		rs.pop_front()
	e["reqs"] = rs
	return q

## Mornings (GameState.end_day, the new day): a request whose day has come is found (her ticket, her
## certificate); a find left a week goes in her window. Returns lines for the morning's news.
static func june_tick() -> Array:
	var out: Array = []
	for q in june_reqs():
		match str(q.get("state", "")):
			"looking":
				if GameState.day >= int(q.get("ready", 0)):
					var r := _rng("june_find_%s_%d" % [str(q.id), int(q.placed)])
					var inst := ItemDB.make_instance(str(q.id), "antique", r, 0.2)
					if inst.is_empty():
						q["state"] = "lapsed"
						continue
					var AD = load("res://scenes/venues/antique_store/antique_data.gd")
					AD._certify(inst, r, false)
					inst["provenance"] = "June found it for you: \"You asked. I looked. I always find what I'm looking for, eventually.\""
					q["inst"] = inst
					q["price"] = int(AD.price_for(inst))
					q["state"] = "found"
					q["found"] = GameState.day
					out.append("June rang: she's found the %s you asked for. It's waiting at Albright's (%s)." % [str(ItemDB.get_def(str(q.id)).get("name", "piece")), Palette.money_str(int(q.price))])
			"found":
				if GameState.day > int(q.get("found", 0)) + JUNE_KEEP:
					q["state"] = "lapsed"
					out.append("June put the %s in her window: you didn't come for it." % str(ItemDB.get_def(str(q.id)).get("name", "piece")))
	return out

static func june_found() -> Array:
	return june_reqs().filter(func(q): return str(q.get("state", "")) == "found")

## Collect a found piece at Albright's (pay her ticket). False if you can't pay.
static func june_collect(q: Dictionary) -> bool:
	if str(q.get("state", "")) != "found" or GameState.money < int(q.get("price", 0)):
		return false
	_hand_over(q, "June found it", "antique")
	q["state"] = "taken"
	return true

static func june_cancel(q: Dictionary) -> void:
	if str(q.get("state", "")) == "looking":
		q["state"] = "cancelled"

# ============================================================================================
# Marisol: preview day
# ============================================================================================
## Today's preview, if there is one: {sale_day, picks}. The favour's on; no sale today and one tomorrow
## (her usual Friday, not a story sale like the Reyes house); not a big story day; not already done for
## that sale; an hour left in the day.
static func preview_today() -> Dictionary:
	var lv := level("marisol")
	if lv <= 0 or GameState.flag("game_over"):
		return {}
	var d := GameState.day
	if not preview_on(d):
		return {}
	if int(_e("marisol").get("prev_day", -1)) == d or GameState.minutes_left_today() < PREVIEW_MINS + 60:
		return {}
	if not story_quiet():
		return {}
	return {"sale_day": d + 1, "picks": int(PREVIEW_PICKS[lv])}

## True when day d is a preview day (the favour on; no sale on d, an ordinary sale on d + 1). The week card
## reads it for every day of the week.
static func preview_on(d: int) -> bool:
	if level("marisol") <= 0:
		return false
	if FR._open_on("estate", d) or not FR._open_on("estate", d + 1):
		return false
	if not GameState.venue_event("estate", d + 1).is_empty():
		return false
	if d + 1 >= 83 and not bool(GameState.flags.get("free_play", false)) and d + 1 <= 84:
		return false
	if GameState.MS.event_on(d + 1) != "":
		return false
	return true

## The pieces she'd show you for the sale on `sale_day`: the sale's own stock, minus the family pieces
## (they wait for the day) and anything you've already had held. Each entry gets `fav_price`.
static func preview_stock(sale_day: int) -> Array:
	var ED = load("res://scenes/venues/estate/estate_data.gd")
	# (the sale's own stock, from its own day's dice: the same pieces you'll find when it opens)
	var stk: Dictionary = ED.stock(sale_day, ED.family_for_day(sale_day))
	var took: Array = _took(sale_day)
	var lv := level("marisol")
	var out: Array = []
	for e in stk.all:
		if bool(e.get("attached", false)) or took.has(int(e.eid)) or LK_is(e.inst):
			continue
		e["fav_price"] = int(ED.item_floor(e)) if lv >= 3 else int(e.price)
		out.append(e)
	return out

static func _took(sale_day: int) -> Array:
	var t = _e("marisol").get("took", {})
	if typeof(t) != TYPE_DICTIONARY:
		return []
	var a = t.get(str(sale_day), [])
	return a if typeof(a) == TYPE_ARRAY else []

## You've had the walk round: these entries are held for you (paid now, taken home: she'll have them in
## the van). Returns the instances. The hour is the caller's to spend (preview_spend).
static func preview_take(sale_day: int, entries: Array) -> Array:
	var e := ent("marisol")
	e["prev_day"] = GameState.day
	var t: Dictionary = e.get("took", {}) if typeof(e.get("took", {})) == TYPE_DICTIONARY else {}
	var took: Array = _took(sale_day).duplicate()
	var got: Array = []
	for x in entries.slice(0, int(PREVIEW_PICKS[level("marisol")])):
		var price := int(x.get("fav_price", x.get("price", 0)))
		if GameState.money < price:
			break
		var inst := _hand_over({"inst": x.inst, "price": price}, "Marisol's preview day", "estate")
		took.append(int(x.eid))
		got.append(inst)
	t[str(sale_day)] = took
	# keep only the last few sales
	var ks: Array = t.keys()
	ks.sort_custom(func(a, b): return int(a) < int(b))
	while ks.size() > 4:
		t.erase(ks.pop_front())
	e["took"] = t
	return got

## The sale itself (scenes/venues/estate/estate.gd, after it stocks the house): what you had held on
## preview day isn't out on the floor.
static func estate_filter(stk: Dictionary, sale_day: int) -> void:
	var took := _took(sale_day)
	if took.is_empty():
		return
	# the sale's sleeper (the jackpot curve plants it on the day) never hides in a piece you had held:
	# it moves to the next piece still out
	for x in stk.get("all", []):
		if took.has(int(x.eid)) and bool(x.get("jackpot", false)):
			for y in stk.get("all", []):
				if not took.has(int(y.eid)) and not bool(y.get("attached", false)) and not bool(y.get("jackpot", false)):
					y.inst = x.inst
					y.price = x.price
					y["jackpot"] = true
					break
	stk["all"] = (stk.get("all", []) as Array).filter(func(x): return not took.has(int(x.eid)))
	var rooms: Dictionary = stk.get("rooms", {})
	for rid in rooms:
		rooms[rid] = (rooms[rid] as Array).filter(func(x): return not took.has(int(x.eid)))

# ============================================================================================
# Gus: a word before the sale
# ============================================================================================
## Gus's tip for today's units (auction_data.make_day's `units`), if he'll give one now: {i (unit index,
## -1 = nothing hiding), label, what (Kindred: the kind of thing), lvl}. Friend: once a week; Close and up:
## every sale. Doesn't mark it given (gus_tip_given does, when it's been said).
static func gus_tip(units: Array) -> Dictionary:
	var lv := level("gus")
	if lv <= 0:
		return {}
	var e := _e("gus")
	if int(e.get("tip_day", -1)) == GameState.day:
		return e.get("tip", {})
	if lv == 1 and int(e.get("tip_wk", -1)) == _week():
		return {}
	var out := {"i": -1, "label": "", "what": "", "lvl": lv}
	for i in units.size():
		var u: Dictionary = units[i]
		if not bool(u.get("jackpot", false)):
			continue
		for it in u.get("items", []):
			if bool(it.get("standout", false)):
				out.i = i
				out.label = str(u.get("label", ""))
				if lv >= 3:
					out.what = ItemDB.category_label(str(ItemDB.get_def(str(it.id)).get("category", ""))).to_lower()
				break
		if int(out.i) >= 0:
			break
	return out

static func gus_tip_given(tip: Dictionary) -> void:
	var e := ent("gus")
	e["tip_day"] = GameState.day
	e["tip_wk"] = _week()
	e["tip"] = tip

## The unit index Gus nodded at today (-1 if none / no tip today).
static func gus_nod() -> int:
	var e := _e("gus")
	if int(e.get("tip_day", -1)) != GameState.day:
		return -1
	return int((e.get("tip", {}) as Dictionary).get("i", -1))

# ============================================================================================
# Vivian: a second opinion
# ============================================================================================
static func viv_left() -> int:
	var lv := level("vivian")
	if lv <= 0:
		return 0
	var e := _e("vivian")
	var used := int(e.get("n", 0)) if int(e.get("wk", -1)) == _week() else 0
	return maxi(0, int(VIV_PER_WEEK[lv]) - used)

## Why she won't look at this one ("" = she will).
static func viv_block(inst: Dictionary) -> String:
	if level("vivian") <= 0:
		return "off"
	if inst.is_empty():
		return "nothing"
	if LK_is(inst):
		return "Not Larkspur. \"I'd hardly be impartial, darling.\""
	if bool(inst.get("appraised", false)) and str(inst.get("appraised_by", "")) == "vivian":
		return "She's already looked at it."
	if viv_left() <= 0:
		return "She's looked at this week's already."
	return ""

## Her opinion from a photo: an appraisal at an expert's spread (copies spotted; Kindred: always). Uses one
## of the week's looks. Returns ItemDB.appraise's result plus {line} ({} if she won't).
static func viv_opinion(inst: Dictionary) -> Dictionary:
	if viv_block(inst) != "":
		return {}
	var lv := level("vivian")
	var r := _rng("viv_%d_%s" % [GameState.day, str(inst.get("uid", ""))])
	if lv >= 3 and not bool(inst.get("authentic", true)):
		inst["repro_known"] = true
	var res: Dictionary = ItemDB.appraise(inst, 0.9 if lv < 3 else 1.0, 3, r)
	inst["appraised_by"] = "vivian"
	var e := ent("vivian")
	if int(e.get("wk", -1)) != _week():
		e["wk"] = _week()
		e["n"] = 0
	e["n"] = int(e.get("n", 0)) + 1
	var nm := str(ItemDB.get_def(str(inst.id)).get("name", "piece"))
	if bool(res.get("repro_detected", false)) or bool(inst.get("repro_known", false)):
		res["line"] = "A copy. A good one, which is the worst kind. %s to %s, as what it is." % [Palette.money_str(int(res.low)), Palette.money_str(int(res.high))]
	else:
		res["line"] = "Your %s is right. %s to %s, and don't let anyone tell you otherwise." % [nm, Palette.money_str(int(res.low)), Palette.money_str(int(res.high))]
	return res

# ============================================================================================
# the day turning over (GameState.end_day): Benny's page at night, June's finds in the morning
# ============================================================================================
## Before the day turns (the night): Benny's followers. Lines for the morning.
static func night() -> Array:
	return benny_night()

## After the day turns (the morning): June's finds; Ike's held piece runs out. Lines for the morning.
static func morning() -> Array:
	ike_waiting()
	return june_tick()

## One line per working favour for a probe / the sim report.
static func summary() -> Dictionary:
	var out := {}
	for npc in friends():
		out[str(npc)] = {"level": level(str(npc)), "told": told(str(npc)), "unlocked": unlocked(str(npc)), "paused": paused(str(npc))}
	return out
