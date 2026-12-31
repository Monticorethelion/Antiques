extends RefCounted
## Rework step 18: regulars become friends. Not an autoload: a static helper over each regular's
## customer record (GameState.customers[cid].rf, saved with the customers; old saves start at nothing and
## catch up from what they've already bought) and data/regulars.json.
##   const RG := preload("res://autoload/regulars.gd")
##
## The booth's regulars (customers.json; a regular after BL.regular_threshold() purchases) can become
## light friends, apart from the main cast's friendship (autoload/friendship.gd): no warmth, no tiers, no
## chats, no rel() of the cast moves, so the main cast's pacing is untouched. Three small beats, each played
## at your booth when they visit (data/story/rw18_regulars.vn <cid>_1 / _2 / _3; scenes/booth/booth.gd
## _regular_moment):
##   stage 1 "On first-name terms"  a regular with STAGE[1] purchases and requests filled: a vignette
##   stage 2 "Friendly"             STAGE[2] more, GAP days on, no open request: a little of their story
##                                  and one personal request (a particular piece, STORY_DAYS to find it,
##                                  at a fair price, never above their budget; asked again if it runs out,
##                                  ASK_AGAIN_DAYS later, ASK_LATE_DAYS once they've asked ASK_SOFTEN times;
##                                  ordinary requests carry on in between)
##   stage 3 "Friend"               you bring it (on a later visit than the one they asked on: one beat a
##                                  visit), and it's genuine: the payoff, and their small turn (perk):
##     word      their word in the right ears on their days: +WORD browsers (BL.mall_factor; the word days
##               never overlap, WORD_CAP is only a guard), and now and then a walk-in says who sent them
##     brings    every BRING_EVERY days they bring you a piece to buy, genuine, at BRING_SHARE of its street
##               value (you can say no)
##     standing  a standing order: on a visit, every STANDING_EVERY days, they'll take one fitting piece
##               from your stockroom at no more than its street value (your tag if it's lower)
## Each is small and bounded: the booth's own sales are worth far more (tests/rw18_regulars_vivian_test.gd).
## Round 2 (the critic's review):
##   * the story piece is theirs to wait for: until they're a friend nobody hands it to them by any other
##     door (withheld(): BL.pick_item, BL.make_request and the set offers skip it for that regular). A save
##     from before that rule where they already bought one: beat 2 tells the story and remembers the one
##     you sold them (flag rg_had while it plays), and they're a friend then and there (complete(cid, true)).
##   * the hand-over waits for a visit after the one they asked on (handover_ok), and wants the real thing:
##     a copy you didn't know about gets a line (data "copy"), is marked a known copy, no sale.
##   * nothing on a story or town day (CH.story_day()).
##   * the purchase counts in STAGE are met long before the requests are (any regular buys four or six
##     times in a few weeks): the requests filled are the real gate.
## The People page lists them under "Regulars" from stage 1 (scenes/notebook/regulars_page.gd); the
## season's ending names the friends (ending.vn "regulars", flags rg_<cid> = stage, rg_friends = count).

const DATA_PATH := "res://data/regulars.json"
const SCRIPT := "rw18_regulars"
## stage -> {purchases, requests[, gap]}; read from the data (these are the fallbacks)
const STAGE := {1: {"purchases": 4, "requests": 1}, 2: {"purchases": 6, "requests": 2, "gap": 5}}
const STORY_DAYS := 12
const ASK_AGAIN_DAYS := 3
## After ASK_SOFTEN asks they stop pressing: the next ask waits ASK_LATE_DAYS (ordinary requests meanwhile).
const ASK_SOFTEN := 3
const ASK_LATE_DAYS := 10
const WORD := 0.03
const WORD_CAP := 1.06
const BRING_EVERY := 14
const BRING_FIRST := 7
const BRING_SHARE := 0.85
const BRING_MIN := 30
const BRING_MAX := 220
const STANDING_EVERY := 7
## A walk-in names who sent them about one visit in four on a word day (hash: the booth's dice unchanged).
const REMARK_IN := 26

static var _defs: Dictionary = {}

static func data() -> Dictionary:
	if _defs.is_empty():
		_defs = Stored.json(DATA_PATH)
	return _defs

static func ids() -> Array:
	return data().get("order", (data().get("regulars", {}) as Dictionary).keys())

static func has(cid: String) -> bool:
	return (data().get("regulars", {}) as Dictionary).has(cid)

static func def(cid: String) -> Dictionary:
	return data().get("regulars", {}).get(cid, {})

static func _bl() -> GDScript:
	return load("res://scenes/booth/booth_logic.gd")

## The customer's record (never creates one: a regular always has a record).
static func cust(cid: String) -> Dictionary:
	var c = GameState.customers.get(cid, null)
	return c if typeof(c) == TYPE_DICTIONARY else {}

## The friendship's own record inside it: {s: stage, d1, d2, d3: days, ask: story deadline, asks: times
## asked, brought, stood: days}. Made on first use.
static func rec(cid: String) -> Dictionary:
	var c := cust(cid)
	if c.is_empty():
		return {}
	if typeof(c.get("rf", null)) != TYPE_DICTIONARY:
		c["rf"] = {"s": 0}
	return c.rf

static func _r(cid: String) -> Dictionary:
	var c := cust(cid)
	return c.get("rf", {}) if typeof(c.get("rf", null)) == TYPE_DICTIONARY else {}

static func is_regular(cid: String) -> bool:
	return bool(cust(cid).get("regular", false))

## 0 = a regular (or not yet), 1 on first-name terms, 2 friendly (their story told), 3 a friend.
static func stage(cid: String) -> int:
	return int(_r(cid).get("s", 0))

static func stage_name(cid: String, s := -1) -> String:
	if s < 0:
		s = stage(cid)
	var names: Array = data().get("names", ["Regular", "On first-name terms", "Friendly", "Friend"])
	return str(names[clampi(s, 0, names.size() - 1)])

static func is_friend(cid: String) -> bool:
	return stage(cid) >= 3

static func purchases(cid: String) -> int:
	return int(cust(cid).get("purchases", 0))

static func requests(cid: String) -> int:
	return int(cust(cid).get("requests_done", 0))

static func _need(s: int) -> Dictionary:
	var d = data().get("stages", {}).get(str(s), null)
	return d if typeof(d) == TYPE_DICTIONARY else STAGE[s]

static func open_request(cid: String) -> Dictionary:
	var q = cust(cid).get("request", null)
	return q if typeof(q) == TYPE_DICTIONARY and not q.is_empty() else {}

static func is_story_req(q: Variant) -> bool:
	return typeof(q) == TYPE_DICTIONARY and str(q.get("rg", "")) != ""

static func story_id(cid: String) -> String:
	return str(def(cid).get("story", {}).get("id", ""))

## The piece a regular is waiting for you to find them, held back from every other way to them (the booth's
## shelves, their ordinary requests, a set offer) until they're a friend: "" for anyone else / once a friend.
static func withheld(cid: String) -> String:
	if not has(cid) or stage(cid) >= 3:
		return ""
	return story_id(cid)

## The regular this piece is waiting for ("" when none).
static func waiting_for(item_id: String) -> String:
	for cid in ids():
		if item_id != "" and withheld(str(cid)) == item_id:
			return str(cid)
	return ""

## True when they already bought their story piece from you (a save from before withheld()).
static func had_story(cid: String) -> bool:
	var sid := story_id(cid)
	for b in cust(cid).get("bought", []):
		if typeof(b) == TYPE_DICTIONARY and str(b.get("id", "")) == sid:
			return true
	return false

## Not on a story or town day (CH.story_day: Founders' Day, the Window Walk, a big beat, the finale).
static func _quiet_day() -> bool:
	return str(load("res://autoload/chapters.gd").story_day()) == ""

## Whether the request can be handed over on this visit: a personal one not on the visit they asked it (or
## told a beat): one beat a visit.
static func handover_ok(cid: String, req: Variant) -> bool:
	if not is_story_req(req):
		return true
	return int(_r(cid).get("last", -1)) != GameState.day

## The piece in your stock for a personal request: the genuine one first if you've two (the best condition
## among them), else whatever fits ("" if nothing).
static func story_match_uid(req: Variant) -> String:
	if typeof(req) != TYPE_DICTIONARY or req.is_empty():
		return ""
	var BL := _bl()
	var best := ""
	var bk := -1
	for it in GameState.inventory:
		var u := str(it.get("uid", ""))
		if not BL.request_matches(req, it) or BL.on_bench(u) or GameState.not_for_sale(it):
			continue
		var k := int(it.get("condition", 0)) + (1000 if bool(it.get("authentic", true)) else 0)
		if k > bk:
			best = u
			bk = k
	return best

## The beat that would play on their visit today: 1, 2 or 0 (nothing). One beat a day.
static func beat_due(cid: String) -> int:
	if not has(cid) or not is_regular(cid) or GameState.flag("game_over"):
		return 0
	var r := _r(cid)
	var s := int(r.get("s", 0))
	if int(r.get("last", -1)) == GameState.day or not _quiet_day():
		return 0
	if s == 0:
		var n := _need(1)
		if purchases(cid) >= int(n.purchases) and requests(cid) >= int(n.requests):
			return 1
	elif s == 1:
		var n2 := _need(2)
		if purchases(cid) >= int(n2.purchases) and requests(cid) >= int(n2.requests) \
				and GameState.day >= int(r.get("d1", 0)) + int(n2.get("gap", 5)) and open_request(cid).is_empty():
			return 2
	return 0

## What they'd say about it now: how far off the next beat is, for the People page.
static func next_text(cid: String) -> String:
	var s := stage(cid)
	if s >= 3:
		return ""
	var nm: String = _bl().cname(cid)
	if s == 2:
		var q := open_request(cid)
		if is_story_req(q):
			return "Looking for %s for %s · %s" % [story_short(cid), nm, _bl().deadline_text(q)]
		if had_story(cid):
			return "Next time %s's in, there's more to the story" % nm
		var at := int(_r(cid).get("ask", 0)) + ask_gap(cid)
		if GameState.day < at:
			return "%s will ask again about %s in %d day%s" % [nm, story_short(cid), at - GameState.day, "" if at - GameState.day == 1 else "s"]
		return "%s will ask again about %s next time they're in" % [nm, story_short(cid)]
	var n := _need(s + 1)
	var bits: Array = []
	var p := int(n.purchases) - purchases(cid)
	var q2 := int(n.requests) - requests(cid)
	if p > 0:
		bits.append("%d more sale%s to them" % [p, "" if p == 1 else "s"])
	if q2 > 0:
		bits.append("%d more request%s found for them" % [q2, "" if q2 == 1 else "s"])
	if bits.is_empty():
		return "Next time %s's in, there's more to the story" % nm
	return "Getting to know %s: %s" % [nm, " and ".join(bits)]

## Days after a lapsed personal request before they ask again: ASK_AGAIN_DAYS, ASK_LATE_DAYS once asked
## ASK_SOFTEN times.
static func ask_gap(cid: String) -> int:
	return ASK_LATE_DAYS if int(_r(cid).get("asks", 0)) >= ASK_SOFTEN else ASK_AGAIN_DAYS

static func story_short(cid: String) -> String:
	return str(def(cid).get("story", {}).get("short", "something"))

## Moves a regular to stage s (once; never back). Mirrors the stage in flags rg_<cid> for the ending.
static func set_stage(cid: String, s: int) -> void:
	var r := rec(cid)
	if r.is_empty() or s <= int(r.get("s", 0)):
		return
	r["s"] = s
	r["d%d" % s] = GameState.day
	r["last"] = GameState.day
	GameState.flags["rg_" + cid] = s
	if s >= 3:
		var n := 0
		for c in ids():
			if stage(str(c)) >= 3:
				n += 1
		GameState.flags["rg_friends"] = n

## Their personal request (stage 2), the same shape as BL.make_request's, marked rg: a particular piece,
## STORY_DAYS to find it, at a fair price (the guide's middle x1.25 + 10, the low end of an ordinary
## request's 1.3-1.5) and never more than they'd spend in a visit.
static func story_request(cid: String) -> Dictionary:
	var st: Dictionary = def(cid).get("story", {})
	var id := str(st.get("id", ""))
	var idef: Dictionary = ItemDB.get_def(id)
	if idef.is_empty():
		return {}
	var BL := _bl()
	var minc := int(st.get("min_condition", 70))
	var maxd := int(st.get("max_dirt", 30))
	var want: Dictionary = BL.cdef(cid).get("want", {})
	if BL.has_trait(cid, "the_one"):
		minc = maxi(minc, int(want.get("min_condition", 85)))
		# (a story that names its own dirt keeps it: Kenji wants to see the earrings before you clean them)
		if not st.has("max_dirt"):
			maxd = mini(maxd, int(want.get("max_dirt", 12)))
	var g: Vector2i = ItemDB.guide_range(id)
	var reward: int = BL.nice((g.x + g.y) * 0.5 * 1.25 + 10.0)
	var cap := int(BL.cdef(cid).get("budget_max", 0))
	if cap > 0:
		reward = mini(reward, cap)
	var deadline := GameState.day + STORY_DAYS
	var cond_txt := "in good condition" if minc < 80 else ("in excellent condition" if minc < 88 else "in near-perfect condition")
	var name := str(idef.get("name", id))
	return {"id": id, "min_condition": minc, "max_dirt": maxd, "deadline": deadline, "made_day": GameState.day,
		"reward": reward, "rel": 2, "text": "%s, %s, within %d days." % [BL.an(name), cond_txt, STORY_DAYS],
		"category": str(idef.get("category", "")), "rg": cid}

## Pins their personal request (beat 2, or asked again). Returns it.
static func ask_story(cid: String) -> Dictionary:
	var q := story_request(cid)
	if q.is_empty():
		return {}
	var c := cust(cid)
	c["request"] = q
	var r := rec(cid)
	r["ask"] = int(q.deadline)
	r["asks"] = int(r.get("asks", 0)) + 1
	return q

## Their personal request ran out (BL.expire_requests cleared it): they ask again on a visit
## ASK_AGAIN_DAYS after, with a fresh deadline. Never lost.
static func ask_again_due(cid: String) -> bool:
	if stage(cid) != 2 or not open_request(cid).is_empty() or GameState.flag("game_over") or not _quiet_day():
		return false
	var r := _r(cid)
	return GameState.day >= int(r.get("ask", 0)) + ask_gap(cid) and int(r.get("last", -1)) != GameState.day

## What they say when they ask again (softer once they've asked ASK_SOFTEN times).
static func ask_again_line(cid: String) -> String:
	if int(_r(cid).get("asks", 0)) >= ASK_SOFTEN and str(def(cid).get("ask_soft", "")) != "":
		return str(def(cid).ask_soft)
	return str(def(cid).get("ask_again", ""))

## What they say over a copy: their own story piece (data "copy"), or a standing order's pick (perk "copy").
static func copy_line(cid: String, standing_id := "") -> String:
	if standing_id != "":
		return str(perk(cid).get("copy", "That one's a copy, I'm afraid. A good one. I'd mark it, if I were you."))
	return str(def(cid).get("copy", "Oh. Oh, no, dear. That's a copy. A good one, but a copy. Keep looking for me?"))

## The request just filled was their personal one: they're a friend now (the booth plays _3). had: they'd
## already bought one from you (beat 2's remembering branch): a friend without a request.
static func complete(cid: String, had := false) -> void:
	set_stage(cid, 3)
	if had:
		rec(cid)["had"] = GameState.day
	var r := rec(cid)
	r["brought"] = GameState.day - BRING_EVERY + BRING_FIRST
	r["stood"] = GameState.day

# ---------------------------------------------------------------------------------------------- perks
static func perk(cid: String) -> Dictionary:
	return def(cid).get("perk", {})

static func perk_kind(cid: String) -> String:
	return str(perk(cid).get("kind", ""))

## Friends whose word is out on day d (their perk's days).
static func word_today(d := -1) -> Array:
	if d < 0:
		d = GameState.day
	var wd: String = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][GameState.weekday_index(d)]
	var out: Array = []
	for cid in ids():
		var c := str(cid)
		if is_friend(c) and perk_kind(c) == "word" and (perk(c).get("days", []) as Array).has(wd):
			out.append(c)
	return out

## Browsers through the booth on day d from your friends' word (BL.mall_factor): +WORD each, at most WORD_CAP.
static func word_factor(d := -1) -> float:
	var n := word_today(d).size()
	if n <= 0:
		return 1.0
	return minf(WORD_CAP, 1.0 + WORD * float(n))

## Now and then (REMARK_IN in 100, hash-based) a walk-in on a word day says who sent them.
static func word_remark(walkin_key: String, d := -1) -> String:
	if d < 0:
		d = GameState.day
	var w := word_today(d)
	if w.is_empty():
		return ""
	var h := absi(hash("%s|%d|rgword" % [walkin_key, d]))
	if h % 100 >= REMARK_IN:
		return ""
	return str(perk(str(w[(h / 100) % w.size()])).get("remark", ""))

## True when a "brings" friend has a piece for you on this visit.
static func brings_due(cid: String) -> bool:
	if not is_friend(cid) or perk_kind(cid) != "brings" or GameState.flag("game_over") or not _quiet_day():
		return false
	var r := _r(cid)
	return GameState.day - int(r.get("brought", GameState.day)) >= BRING_EVERY and int(r.get("last", -1)) != GameState.day

static func _rng(cid: String, salt: String) -> RandomNumberGenerator:
	var rng := Make.rng(hash("%s|%s|%d|%s" % [str(GameState.stats.get("run_id", "")), cid, GameState.day, salt]))
	return rng

## The piece they've brought: {inst, price} (genuine, rarity 3 at most, worth BRING_MIN-BRING_MAX by the
## book, never a story piece), price = BRING_SHARE of its street value. {} if nothing fits.
static func bring_offer(cid: String) -> Dictionary:
	var rng := _rng(cid, "bring")
	var cats: Array = perk(cid).get("cats", [])
	for k in 6:
		var inst: Dictionary = ItemDB.roll_item("estate", rng, {"category": cats, "max_rarity": 3, "min_value": BRING_MIN, "max_value": BRING_MAX, "no_story": true})
		if inst.is_empty():
			continue
		var idef: Dictionary = ItemDB.get_def(str(inst.id))
		if str(idef.get("set_id", "")) == "larkspur" or bool(idef.get("keepsake", false)):
			continue
		inst["authentic"] = true
		inst["condition"] = maxi(int(inst.condition), 55)
		inst["from_regular"] = cid
		inst["provenance"] = "Brought in by %s." % str(_bl().cdef(cid).get("full_name", _bl().cname(cid)))
		var price: int = maxi(5, _bl().nice(float(ItemDB.street_value(inst)) * BRING_SHARE))
		return {"inst": inst, "price": price}
	return {}

## You bought what they brought. False if you can't pay.
static func buy_bring(cid: String, offer: Dictionary) -> bool:
	var price := int(offer.get("price", 0))
	if not GameState.spend(price, "Bought from %s" % _bl().cname(cid)):
		return false
	var inst: Dictionary = offer.inst
	inst["paid"] = price
	GameState.add_item(inst)
	var r := rec(cid)
	r["brought"] = GameState.day
	r["last"] = GameState.day
	r["bought_n"] = int(r.get("bought_n", 0)) + 1
	return true

static func decline_bring(cid: String) -> void:
	var r := rec(cid)
	r["brought"] = GameState.day
	r["last"] = GameState.day

## A standing order's piece on this visit: {uid, price, street[, copy]} or {}. One fitting piece from your
## stockroom (not on a shelf, listed, on the bench, held for a request, in today's showcase, set aside, a
## keepsake, a story piece or Larkspur, nor one you know is a copy), in good enough order and within what
## they'd spend (their budget), the one worth most by the book; price = the lower of your tag (or the tag it
## would get) and its street value. They judge what you show them: a copy you didn't know about can be the
## pick, and then they tell you (copy: true; the booth says their line and marks it a known copy).
static func standing_pick(cid: String) -> Dictionary:
	if not is_friend(cid) or perk_kind(cid) != "standing" or GameState.flag("game_over") or not _quiet_day():
		return {}
	var r := _r(cid)
	if GameState.day - int(r.get("stood", GameState.day)) < STANDING_EVERY or int(r.get("last", -1)) == GameState.day:
		return {}
	var BL := _bl()
	var p := perk(cid)
	var cats: Array = p.get("cats", [])
	var sets: Array = p.get("sets", [])
	var minc := int(p.get("min_condition", 60))
	var cap := int(BL.cdef(cid).get("budget_max", 0))
	var held: Dictionary = BL.reserved_for_requests()
	var best := {}
	var bv := -1
	for it in GameState.inventory:
		var u := str(it.get("uid", ""))
		var id := str(it.get("id", ""))
		var idef: Dictionary = ItemDB.get_def(id)
		var sid := str(idef.get("set_id", ""))
		if BL.slot_of(u) >= 0 or BL.is_listed(u) or BL.on_bench(u) or held.has(u) or GameState.not_for_sale(it) \
				or BL.on_show(it) or bool(it.get("story", false)) or sid == "larkspur" or id.begins_with("larkspur_"):
			continue
		if bool(it.get("repro_known", false)) or int(it.get("condition", 0)) < minc:
			continue
		if not (cats.has(str(idef.get("category", ""))) or (sid != "" and sets.has(sid))):
			continue
		var sv := int(ItemDB.street_value(it))
		if cap > 0 and sv > cap:
			continue
		if sv > bv:
			bv = sv
			best = it
	if best.is_empty():
		return {}
	var out := {"uid": str(best.uid), "price": maxi(1, mini(int(BL.ask_of(best)), bv)), "street": bv}
	if not bool(best.get("authentic", true)):
		out["copy"] = true
	return out

## They caught a copy in your stockroom (their standing order's pick): it's a known copy now, and the order
## waits a week.
static func standing_copy(cid: String, pick: Dictionary) -> void:
	var inst: Dictionary = GameState.get_item(str(pick.get("uid", "")))
	if not inst.is_empty():
		inst["repro_known"] = true
	decline_standing(cid)

static func sell_standing(cid: String, pick: Dictionary) -> bool:
	var inst: Dictionary = GameState.get_item(str(pick.get("uid", "")))
	if inst.is_empty():
		return false
	_bl().record_sale(cid, inst, int(pick.price))
	var r := rec(cid)
	r["stood"] = GameState.day
	r["last"] = GameState.day
	r["sold_n"] = int(r.get("sold_n", 0)) + 1
	return true

static func decline_standing(cid: String) -> void:
	var r := rec(cid)
	r["stood"] = GameState.day
	r["last"] = GameState.day

# ------------------------------------------------------------------------------------ People page
## The regulars on the People page: stage 1 and up, in the data's order.
static func on_page() -> Array:
	var out: Array = []
	for cid in ids():
		if stage(str(cid)) >= 1:
			out.append(str(cid))
	return out

## What they've told you, in your handwriting, up to their stage.
static func about(cid: String) -> Array:
	var out: Array = []
	var ab: Dictionary = def(cid).get("about", {})
	for s in range(1, stage(cid) + 1):
		if ab.has(str(s)):
			out.append(str(ab[str(s)]))
	return out

## Their thread: [{n, title, done}].
static func thread(cid: String) -> Array:
	var out: Array = []
	var th: Array = def(cid).get("thread", [])
	for i in th.size():
		out.append({"n": i + 1, "title": str(th[i]), "done": stage(cid) >= i + 1})
	return out

## Their perk, for the page: {txt, on, kind}.
static func perk_line(cid: String) -> Dictionary:
	var p := perk(cid)
	return {"txt": str(p.get("txt", "")), "short": str(p.get("short", "")), "on": is_friend(cid), "kind": str(p.get("kind", ""))}
