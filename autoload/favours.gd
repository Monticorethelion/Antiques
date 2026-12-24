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
## The seven (levels Friend / Close / Kindred; Gus's first level at Friendly, Vivian's levels one tier
## sooner, Friendly / Friend / Close, because you mostly see them at the sale), each kept clear of the
## step-13 visit perks:
##   dot      a friend's rate: 6 / 8 / 10 points off her cut (15% -> 9% / 7% / 5%; with Pearl's help at
##            Destination 7 / 5 / 5), never under 5%. The ledger says what it kept you, every day she sold
##            and in a Monday line for the week. The visit perk (no cut at all, that day) stands.
##   ike      donation calls: a Wednesday-morning call about a good piece in at the back door, held at the
##            till until closing tomorrow / picked with your eye and held three days / Saturdays too, and
##            dropped round to the Nest that night (no trip). At thrift sticker (half its worth at most).
##   benny    cross-listing: 1 / 2 / 3 booth pieces on his Swapline page too, at your tag, no fee; a nightly
##            chance a follower buys one, steeply less likely the further your tag sits over the street
##            price and none at all past 1.5x (Benny says so, once). Quicker at Kindred.
##   june     the finder: a request you place (a set piece you're missing, a regular's ask / anything in
##            your notebook / two at a time), found in 7 / 5 / 3 days, waiting at Albright's a week at
##            what it's worth plus her finder's fee (10%). For completing a set or a regular's ask, not
##            for flipping. Never Larkspur, never a story piece.
##   marisol  preview day: the day before a sale (no sale today, one tomorrow, not a story sale), the drive
##            and an hour round the house, 2 / 3 / 4 pieces held at 15% / 20% off the tag / her floor.
##            They're gone from the sale when it opens.
##   gus      a word before the sale: which two units, one of them hiding a standout (or that none does),
##            once a week (Friendly) / every sale (Close) / the one unit and what it is (Kindred). Read from the day's real units; after the sale he remembers it.
##   vivian   a second opinion: 1 / 3 / 6 pieces a week looked at from a photo (an expert's spread, and
##            she always knows a copy; she never calls anything "right" from a photo). Never Larkspur.
##            Only once you're not rivals (her tier counts).

const FR := preload("res://autoload/friendship.gd")
const DATA_PATH := "res://data/favours.json"
const SCRIPT := "rw17_favours"
## level -> the friendship tier it needs (Friend 2, Close 3, Kindred 4); a friend's favours.json `tiers`
## can shift it (Gus and Vivian: Friendly 1, Friend 2, Close 3)
const LV_TIER := [99, 2, 3, 4]
const LV_NAMES := ["", "Friend", "Close friend", "Kindred spirit"]

## Dot: points off her cut by level (subtracted from whatever her rate is, Pearl's help on top; floor 5%)
const DOT_OFF := [0.0, 0.06, 0.08, 0.10]
const DOT_FLOOR := 0.05
## Ike: weekdays he rings (Mon = 0), days he holds it at the till after the call (L3 drops it round).
const IKE_DAYS := [[], [2], [2], [2, 5]]
const IKE_HOLD := [0, 1, 3, 0]
const BENNY_SLOTS := [0, 1, 2, 3]
## Benny's page: a follower's chance a night to buy a piece tagged at its street value (a = 1), x a^3
## (a = street / tag), up to BENNY_P_MAX and with NO floor: past BENNY_OVER x street nobody buys at all
## (his followers know what things go for). Quicker at Kindred.
const BENNY_P := 0.15
const BENNY_P_MAX := 0.35
const BENNY_OVER := 1.5
const BENNY_KINDRED := 1.25
const JUNE_DAYS := [0, 7, 5, 3]
const JUNE_SLOTS := [0, 1, 1, 2]
## Days a found piece waits at Albright's before June puts it in her window.
const JUNE_KEEP := 7
## June's finder's fee on top of what the piece is worth (street value), never under her own ticket
const JUNE_FEE := 1.1
const PREVIEW_PICKS := [0, 2, 3, 4]
## Off the tag at Friend / Close (Kindred: her floor, which is lower still)
const PREVIEW_OFF := [0.0, 0.15, 0.20, 0.0]
const PREVIEW_MINS := 60
## the drive out to the sale house (the same as the sale day's: hub_venues estate travel)
const PREVIEW_DRIVE := 60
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
	var out := 0
	for l in range(1, 4):
		if t >= tier_for(npc, l):
			out = l
	return out

## The friendship tier level `lvl` needs for this friend (favours.json `tiers`, else LV_TIER).
static func tier_for(npc: String, lvl: int) -> int:
	var ts = def(npc).get("tiers", null)
	if typeof(ts) == TYPE_ARRAY and (ts as Array).size() == 3 and lvl >= 1 and lvl <= 3:
		return int(ts[lvl - 1])
	return int(LV_TIER[clampi(lvl, 0, 3)])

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
		if pending(n) > 0 and FR.here(n, scene_key) and not (def(n).get("not_at", []) as Array).has(scene_key):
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
## Points off Dot's cut from her favour now (0 while it's off or paused).
static func dot_off() -> float:
	return float(DOT_OFF[level("dot")])

## Her cut with the favour at `lvl` (default: as it is now), whole percent, at the Mall Standing as it is:
## what the scenes ({dot_fav:<lvl>}) and the ledger say. Without the favour: dot_pct(0).
static func dot_pct(lvl := -1) -> int:
	var DM = load("res://scenes/booth/dot_minder.gd")
	var base := clampf(float(DM.state().get("rate", DM.COMMISSION)), 0.0, 0.5)
	var off := float(DOT_OFF[clampi(level("dot") if lvl < 0 else lvl, 0, 3)])
	var pearl := float(load("res://autoload/mall_standing.gd").dot_rate_off())
	return int(round(clampf(base - off - pearl, DOT_FLOOR, 0.5) * 100.0))

## What the friend's rate kept in your till: today, the week so far ({today, week, wk}).
static func dot_saved_add(n: int) -> void:
	if n <= 0:
		return
	var e := ent("dot")
	if int(e.get("s_day", -1)) != GameState.day:
		e["s_day"] = GameState.day
		e["s_today"] = 0
	if int(e.get("s_wk", -1)) != _week():
		e["s_wk"] = _week()
		e["s_week"] = 0
	e["s_today"] = int(e.get("s_today", 0)) + n
	e["s_week"] = int(e.get("s_week", 0)) + n
	GameState.stats["dot_saved"] = int(GameState.stats.get("dot_saved", 0)) + n

static func dot_saved_today() -> int:
	var e := _e("dot")
	return int(e.get("s_today", 0)) if int(e.get("s_day", -1)) == GameState.day else 0

## Monday morning: last week's savings, said once in Dot's words ("" if nothing).
static func dot_week_line() -> String:
	var e := _e("dot")
	if e.is_empty() or GameState.weekday_index() != 0 or int(e.get("s_wk", -1)) != _week() - 1:
		return ""
	var n := int(e.get("s_week", 0))
	if n <= 0 or int(e.get("s_said", -1)) == _week():
		return ""
	e["s_said"] = _week()
	var q: Array = ["Put it toward the rent.", "Don't spend it all at June's.", "Don't thank me. Sell more.", "That's the friend's rate working. Mind you keep it."]
	return "Dot's friend's rate kept %s in your till last week. \"%s\"" % [Palette.money_str(n), q[_week() % q.size()]]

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
	var f := {"min_value": 45, "max_rarity": 3, "no_story": true, "quality_bias": 0.2}
	if lv >= 2:
		f = {"min_value": 60, "min_rarity": 2, "max_rarity": 4, "no_story": true, "quality_bias": 0.3}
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
## Kindred: he drops it round on his way home tonight, paid now (if the till covers it): it's in your
## stockroom in the morning. Returns what happened: "held" | "sent" | "short" (can't pay for a drop-off) |
## "declined".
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
		GameState.spend(int(c.price), "Ike's call (he'll drop it round)")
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

## Tonight (Kindred): what Ike said he'd drop round is in your stockroom by morning. Lines for the news.
static func ike_drop() -> Array:
	var c: Dictionary = _e("ike").get("call", {}) if typeof(_e("ike").get("call", {})) == TYPE_DICTIONARY else {}
	if c.is_empty() or str(c.get("state", "")) != "sent":
		return []
	var inst := _hand_over(c, "Ike's call (dropped round)", "thrift", false)
	c["state"] = "taken"
	if inst.is_empty():
		return []
	return ["Ike dropped the %s round last night on his way home: it's in your stockroom. A note on it says \"Sticker's on the back. I.\"" % str(ItemDB.get_def(str(inst.id)).get("name", "piece"))]

## Into your stock as bought (the price paid, the source). pay false: paid already.
static func _hand_over(c: Dictionary, why: String, src: String, pay := true) -> Dictionary:
	var inst: Dictionary = (c.get("inst", {}) as Dictionary).duplicate(true)
	if inst.is_empty():
		return {}
	var price := int(c.get("price", 0))
	if pay:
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
	if bool(BL.ST.of(uid).get("whole", false)):
		return "It's in a stack you sell only as a set."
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

## The pieces on Benny's page now (still on your shelf, still his to sell), oldest first, never more than
## his slots allow now: anything that's left the shelf drops off his page, and if the friendship slips a
## level (fewer slots) the newest come off (and stay off: put them back when it's mended).
static func crossed() -> Array:
	var e := _e("benny")
	var xs: Array = e.get("x", []) if typeof(e.get("x", [])) == TYPE_ARRAY else []
	var out: Array = []
	for u in xs:
		var it := GameState.get_item(str(u))
		if not it.is_empty() and cross_block(it) == "":
			out.append(str(u))
	var n := benny_slots()
	if out.size() > n:
		out = out.slice(0, n)
	# (a drop to fewer slots trims the list for good, newest off; on the outs altogether (no slots) the page
	# just waits, and comes back as it was when it's mended)
	if n > 0 and out.size() != xs.size() and not e.is_empty():
		e["x"] = out.duplicate()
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

## Tonight's chance a follower buys this piece off Benny's page: 0.15 x (street / tag)^3, up to 0.35, no
## floor; nobody at all once the tag's past 1.5x the street price (his followers know what things go for,
## the way your booth's customers do: a copy tagged as the real thing just sits there).
static func benny_p(inst: Dictionary, d := -1) -> float:
	if benny_over(inst):
		return 0.0
	var BL = load("res://scenes/booth/booth_logic.gd")
	var ask := maxi(1, int(BL.ask_of(inst)))
	var a := float(maxi(1, ItemDB.street_value(inst))) / float(ask)
	var p := minf(BENNY_P * a * a * a, BENNY_P_MAX)
	p *= float(load("res://autoload/mall_standing.gd").swapline_factor())
	if level("benny") >= 3:
		p *= BENNY_KINDRED
	return clampf(p, 0.0, 0.6)

## True when the tag sits past what his followers would ever pay (BENNY_OVER x the street price). seen:
## judged on what you can see (a copy you haven't spotted counts as the real thing), for anything said to
## you, so Benny's page never gives a copy away.
static func benny_over(inst: Dictionary, seen := false) -> bool:
	var BL = load("res://scenes/booth/booth_logic.gd")
	var st := benny_street(inst) if seen else maxi(1, ItemDB.street_value(inst))
	return float(BL.ask_of(inst)) > float(st) * BENNY_OVER

## The street price as you can see it: a copy nobody's spotted looks like the real thing.
static func benny_street(inst: Dictionary) -> int:
	if not bool(inst.get("authentic", true)) and not bool(inst.get("repro_known", false)):
		return maxi(1, ItemDB.street_value(ItemDB._as_genuine(inst)))
	return maxi(1, ItemDB.street_value(inst))

## Benny's word on a piece's tag for his page ("" when it's fine by what you can see): the price sheet
## shows it, and the morning news says it once a piece has sat on his page three nights without a nibble.
static func benny_word(inst: Dictionary) -> String:
	if inst.is_empty() or not benny_over(inst, true):
		return ""
	return "Benny: \"Nobody on my page pays %s for that. Street's about %s.\"" % [Palette.money_str(int(load("res://scenes/booth/booth_logic.gd").ask_of(inst))), Palette.money_str(benny_street(inst))]

## The night's sales on Benny's page (GameState.end_day, before the day turns): at the tag, no fee, the
## money in the till by morning. Returns the lines for the morning's news.
static func benny_night() -> Array:
	var out: Array = []
	if level("benny") <= 0:
		return out
	var e0 := ent("benny")
	var nights: Dictionary = e0.get("nights", {}) if typeof(e0.get("nights", {})) == TYPE_DICTIONARY else {}
	var keep := {}
	for u in crossed():
		var it := GameState.get_item(u)
		var r := _rng("benny_%d_%s" % [GameState.day, u])
		if r.randf() >= benny_p(it):
			# three nights on his page with the tag past what his followers pay: Benny says so (once a piece)
			var nn := int(nights.get(u, 0)) + 1
			keep[u] = nn
			if nn == 3 and benny_over(it, true):
				out.append(benny_word(it) + " (the %s, on his page)" % str(ItemDB.get_def(str(it.id)).get("name", "piece")))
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
		out.append("Benny's page sold your %s overnight to %s: +%s, no fee." % [nm, str(lg[-1].who), Palette.money_str(price)])
	e0["nights"] = keep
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
		# (by name: she isn't a price list, and at her fee a dear one is no better a bet than a cheap one)
		ids.sort_custom(func(a, b): return str(ItemDB.get_def(a).get("name", a)) < str(ItemDB.get_def(b).get("name", b)))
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
					q["price"] = june_price(inst)
					q["state"] = "found"
					q["found"] = GameState.day
					out.append("June rang: she's found the %s you asked for. It's waiting at Albright's (%s)." % [str(ItemDB.get_def(str(q.id)).get("name", "piece")), Palette.money_str(int(q.price))])
			"found":
				if GameState.day > int(q.get("found", 0)) + JUNE_KEEP:
					q["state"] = "lapsed"
					out.append("June put the %s in her window: you didn't come for it." % str(ItemDB.get_def(str(q.id)).get("name", "piece")))
	return out

## June's price for a find: what it's worth on the street plus her finder's fee (JUNE_FEE), never under
## her own ticket. A find is for finishing a set or a regular's ask, not for flipping. (rw22: rounded up to the
## $5, so the fee is never rounded away: a $20 piece was $20)
static func june_price(inst: Dictionary) -> int:
	var AD = load("res://scenes/venues/antique_store/antique_data.gd")
	var v := float(ItemDB.street_value(inst)) * JUNE_FEE
	var p := maxi(int(AD.price_for(inst)), int(ceil(v / 5.0 - 0.001)) * 5 if v >= 20.0 else int(ceil(v)))
	return maxi(5, p)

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
	if int(_e("marisol").get("prev_day", -1)) == d or GameState.minutes_left_today() < preview_cost() + 30:
		return {}
	if not story_quiet():
		return {}
	return {"sale_day": d + 1, "picks": int(PREVIEW_PICKS[lv])}

## The clock a preview costs: the drive out and the hour round the house.
static func preview_cost() -> int:
	return PREVIEW_MINS + PREVIEW_DRIVE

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
## (they wait for the day), the day's sleeper and anything you've already had held. Each entry gets
## `fav_price` (15% / 20% off the tag at Friend / Close; Kindred: her floor).
static func preview_stock(sale_day: int) -> Array:
	var ED = load("res://scenes/venues/estate/estate_data.gd")
	# (the sale's own stock, from its own day's dice: the same pieces you'll find when it opens)
	var stk: Dictionary = ED.stock(sale_day, ED.family_for_day(sale_day))
	var took: Array = _took(sale_day)
	var lv := level("marisol")
	var out: Array = []
	for e in stk.all:
		# (the sleeper, the jackpot curve's treasure among the knick-knacks, is the sale day's luck: Marisol
		# doesn't know it's there and it isn't offered on preview)
		if bool(e.get("attached", false)) or bool(e.get("jackpot", false)) or took.has(int(e.eid)) or LK_is(e.inst):
			continue
		e["fav_price"] = int(ED.item_floor(e)) if lv >= 3 else maxi(1, int(round(float(e.price) * (1.0 - float(PREVIEW_OFF[lv])))))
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
	# (the sale's sleeper is never on preview: preview_stock leaves it out, so nothing you held can be it,
	# and nothing on the floor is moved or overwritten to make room for it)
	stk["all"] = (stk.get("all", []) as Array).filter(func(x): return not took.has(int(x.eid)))
	var rooms: Dictionary = stk.get("rooms", {})
	for rid in rooms:
		rooms[rid] = (rooms[rid] as Array).filter(func(x): return not took.has(int(x.eid)))

# ============================================================================================
# Gus: a word before the sale
# ============================================================================================
## Gus's tip for today's units (auction_data.make_day's `units`), if he'll give one now: {i (unit index,
## -1 = nothing hiding), label, pair ([i] once he names the unit; below level 3 two units, i and another, in
## row order: "one of these two"), labels, what (level 3: the kind of thing), lvl}. Level 1: once a week,
## narrowed to two doors; level 2: every sale, two doors; level 3: the one door and what's at the back.
## Doesn't mark it given (gus_tip_given does, when it's been said).
static func gus_tip(units: Array) -> Dictionary:
	var lv := level("gus")
	if lv <= 0:
		return {}
	var e := _e("gus")
	if int(e.get("tip_day", -1)) == GameState.day:
		return e.get("tip", {})
	if lv == 1 and int(e.get("tip_wk", -1)) == _week():
		return {}
	var out := {"i": -1, "label": "", "pair": [], "labels": [], "what": "", "lvl": lv}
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
	if int(out.i) >= 0:
		var pair: Array = [int(out.i)]
		if lv <= 2 and units.size() > 1:
			# (a doorway he can't call between: the other unit is one of the day's others, by the day's dice)
			var r := _rng("gus_pair_%d" % GameState.day)
			var j := r.randi() % (units.size() - 1)
			if j >= int(out.i):
				j += 1
			pair.append(j)
			pair.sort()
		out.pair = pair
		out.labels = pair.map(func(k): return str((units[int(k)] as Dictionary).get("label", "")))
	return out

static func gus_tip_given(tip: Dictionary) -> void:
	var e := ent("gus")
	e["tip_day"] = GameState.day
	e["tip_wk"] = _week()
	e["tip"] = tip

## The unit Gus named today (-1 if none, no tip today, or he only narrowed it to two: see gus_nods).
static func gus_nod() -> int:
	var ns := gus_nods()
	return int(ns[0]) if ns.size() == 1 else -1

## The units Gus's word pointed at today: [] (none / nothing hiding), [i], or two at level 1.
static func gus_nods() -> Array:
	var e := _e("gus")
	if int(e.get("tip_day", -1)) != GameState.day:
		return []
	var tp: Dictionary = e.get("tip", {})
	if int(tp.get("i", -1)) < 0:
		return []
	var pr = tp.get("pair", [])
	if typeof(pr) != TYPE_ARRAY or (pr as Array).is_empty():
		return [int(tp.i)]
	return (pr as Array).map(func(k): return int(k))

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

## Her opinion from a photo: an appraisal at an expert's spread, and a copy is always called a copy (she's
## right about copies, at every level: the levels differ only in how many she'll look at). She never
## vouches for a piece from a photo: the most she says is that she can't see anything wrong. Uses one of
## the week's looks. Returns ItemDB.appraise's result plus {line, copy} ({} if she won't).
static func viv_opinion(inst: Dictionary) -> Dictionary:
	if viv_block(inst) != "":
		return {}
	var r := _rng("viv_%d_%s" % [GameState.day, str(inst.get("uid", ""))])
	var copy := not bool(inst.get("authentic", true))
	if copy:
		inst["repro_known"] = true
	var res: Dictionary = ItemDB.appraise(inst, 1.0, 3, r)
	if copy:
		load("res://scenes/booth/booth_logic.gd").copy_found_out(inst)   # (its tag; the estimate is hers)
	inst["appraised_by"] = "vivian"
	var e := ent("vivian")
	if int(e.get("wk", -1)) != _week():
		e["wk"] = _week()
		e["n"] = 0
	e["n"] = int(e.get("n", 0)) + 1
	var nm := str(ItemDB.get_def(str(inst.id)).get("name", "piece"))
	res["copy"] = copy
	if copy:
		res["line"] = "A copy, darling. A good one, which is the worst kind. %s to %s, as what it is." % [Palette.money_str(int(res.low)), Palette.money_str(int(res.high))]
	else:
		res["line"] = "Nothing wrong I can see from a photograph, which isn't the same as a hand on it. %s to %s for the %s, if it's what it looks like." % [Palette.money_str(int(res.low)), Palette.money_str(int(res.high)), nm]
	return res

# ============================================================================================
# the day turning over (GameState.end_day): Benny's page at night, June's finds in the morning
# ============================================================================================
## Before the day turns (the night): Benny's followers; what Ike said he'd drop round. Lines for the morning.
static func night() -> Array:
	var out := benny_night()
	out.append_array(ike_drop())
	return out

## After the day turns (the morning): June's finds; Ike's held piece runs out; on Mondays, what Dot's rate
## kept you last week. Lines for the morning.
static func morning() -> Array:
	ike_waiting()
	var out := june_tick()
	var dl := dot_week_line()
	if dl != "":
		out.push_front(dl)
	return out

## One line per working favour for a probe / the sim report.
static func summary() -> Dictionary:
	var out := {}
	for npc in friends():
		out[str(npc)] = {"level": level(str(npc)), "told": told(str(npc)), "unlocked": unlocked(str(npc)), "paused": paused(str(npc))}
	return out
