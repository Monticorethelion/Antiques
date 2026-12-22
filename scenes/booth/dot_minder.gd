extends RefCounted
## Rework step 2: Dot minds the booth while you're away.
##
## When it's switched on ("Leave Dot in charge", in the booth), every stretch of opening hours that
## passes while you aren't running a shift yourself is a stretch Dot keeps the booth open. She:
##   - sells ONLY at the tag (ask_price). She never haggles: anyone whose limit is under the tag
##     walks out (bargain hunters, "knows their worth", lowballers), however close they were;
##   - takes her cut (rate(), 15%, rounded down) of every sale she makes, booked as its own ledger
##     line ("Dot's cut: ...");
##   - sells on TOP of your own shifts, not instead of them:
##       * her browsers are her own trickle (her regulars, the people she's told about you, folk
##         who pop in to chat): DOT_TRICKLE of the booth's pull per traffic-hour, following the
##         mall's curve, but they never use up the day's crowd (booth_logic.gd "Foot traffic"), so
##         the lunch and after-work rushes are all still there for you;
##       * she leaves NEW ARRIVALS for you: a piece shelved today (`shelved_day`, stamped by
##         stamp_shelf) waits for you to show it first; from tomorrow it's hers to sell too;
##   - makes no regulars, takes no requests and starts no story moments (those need you there).
##     A sale still goes in the buyer's history (`bought`, marked dot:true, and a `dot_bought` count)
##     so nobody asks you to find what they already own; it doesn't count toward becoming a regular
##     (`purchases`), add friendship or reputation;
##   - never sells a story piece (anything flagged story, or a Larkspur piece), a piece held back for a
##     regular's request, a piece listed on Swapline, or a piece of a complete set on show (she won't
##     break a set up for one buyer);
##   - isn't at the booth while a story scene has her elsewhere (AWAY: pie at the diner, the day she
##     shuts the mall early, the finale auction), or while she's out with you for the evening (rw13:
##     flag fr_dot_eve_at, from the minute you set off): those hours the booth is simply shut.
##
## Time: GameState.advance_time calls catch_up(); stretches are processed in batches by the hour from
## a cursor (GameState.dot_minding.upto), so time that jumps any other way is caught up on the next
## call (hub/booth arrival, end of day). While you run a shift yourself GameState.tending_booth is true
## and the cursor just follows the clock: no double counting. At night (GameState.end_day) she minds
## up to closing (21:00) before rent is collected, then the cursor moves to the next morning.
##
## What happened goes to a log (GameState.dot_minding.log). On arrival the hub or the booth shows a
## toast ("Dot sold 2, +$87 · tap for her ledger"; arrival_news / mark_told); the full "While you were
## out" card (dot_ledger.gd) comes at lock-up, when someone walked out over a tag, or on a tap, and
## then the log is cleared.
##   const DM := preload("res://scenes/booth/dot_minder.gd")

const BL := preload("res://scenes/booth/booth_logic.gd")
const SA := preload("res://scenes/booth/stock_age.gd")
const MT := preload("res://scenes/hub/market_trends.gd")

## Dot's cut of each sale she makes (favours in a later step lower it: GameState.dot_minding.rate).
const COMMISSION := 0.15
## Dot's own browsers per traffic-hour, as a share of the booth's pull for an ordinary hour
## (base_visitors / 2). They don't come out of the day's crowd.
const DOT_TRICKLE := 0.3
## A piece has to have been on the shelf this many days before Dot will sell it (new arrivals are
## yours to show first).
const NEW_DAYS := 1
## rw11 round 2: Founders' Day: her trickle times this (the town's at the Nest to see the case).
const DOT_EVENT := 2.5
## Short stretches are left on the cursor until this many minutes have built up (or a forced catch-up).
const MIN_BATCH := 30
## Story scenes that take Dot away from the booth, by beat id (story_director.gd stores when each
## played as flag "beat_<id>_at" = day * 1440 + minute): [from, to, why] on that day; from -1 = from
## when the scene played.
const AWAY := {
	"w2_dot_diner": [9 * 60, 10 * 60 + 30, "Pie at the diner with you"],
	"ch2_end": [16 * 60, 21 * 60, "Dot shut the mall early"],
	"finale": [-1, 21 * 60, "At the auction with you"],
}

# ---------------------------------------------------------------------------------------- state
## {on:bool, day:int, upto:int (minute processed up to on `day`), rate:float (optional), log:{...},
##  today:{day, sold, gross, net}}
static func state() -> Dictionary:
	var s = GameState.dot_minding
	if typeof(s) != TYPE_DICTIONARY:
		s = {}
		GameState.dot_minding = s
	return s

static func is_on() -> bool:
	return bool(state().get("on", false))

## Dot's commission rate (rw17: her favour lowers it, base_rate).
## rw10: from Destination, Mall Standing has Dot hire help (Pearl): her cut comes down a little.
## rw13: the day you sit with her an hour at the till, she waives it ("you kept me company").
static func rate() -> float:
	if load("res://autoload/friendship.gd").perk_today("dot"):
		return 0.0
	return clampf(base_rate() - float(load("res://autoload/mall_standing.gd").dot_rate_off()), 0.05, 0.5)

## Her rate before Pearl's help: the usual 15% (or a dev / old save's state.rate), less, rw17, her favour's
## points (a friend's rate: 3 / 5 / 7 off at Friend / Close / Kindred, once she's offered it; back to the
## usual while things are sore between you). Pearl's help comes off on top; rate() never goes under 5%.
static func base_rate() -> float:
	var base := clampf(float(state().get("rate", COMMISSION)), 0.0, 0.5)
	return maxf(0.0, base - float(load("res://autoload/favours.gd").dot_off()))

## rw17: her rate as it would be without the favour (for what the friend's rate kept you).
static func plain_rate() -> float:
	if load("res://autoload/friendship.gd").perk_today("dot"):
		return 0.0
	var base := clampf(float(state().get("rate", COMMISSION)), 0.0, 0.5)
	return clampf(base - float(load("res://autoload/mall_standing.gd").dot_rate_off()), 0.05, 0.5)

## Dot's cut of a sale: the rate, rounded down to the dollar (a $5 sale costs you nothing).
static func cut_of(price: int) -> int:
	if price <= 0:
		return 0
	return int(floor(float(price) * rate() + 0.0001))

## Switch Dot minding on or off. Turning it on starts from now (nothing retroactive); turning it off
## first settles what she's already minded.
static func set_on(v: bool) -> void:
	var s := state()
	if v == bool(s.get("on", false)):
		return
	if v:
		# what's on the shelf already (and never stamped) was there before she took over
		stamp_shelf(GameState.day - NEW_DAYS)
		s["on"] = true
		s["day"] = GameState.day
		s["upto"] = clampi(GameState.minute, GameState.DAY_START, GameState.DAY_END)
	else:
		catch_up(true)
		s["on"] = false

## What Dot has sold today: {sold:int, gross:int, net:int} (zeros on a new day).
static func today() -> Dictionary:
	var t = state().get("today", {})
	if typeof(t) != TYPE_DICTIONARY or int(t.get("day", -1)) != GameState.day:
		return {"day": GameState.day, "sold": 0, "gross": 0, "net": 0}
	return t

# ---------------------------------------------------------------------------------------- shelf days
## Stamps every piece on the shelves with the day it went up (`shelved_day`) and takes the stamp off
## anything that's come down. The stamp lives in stock_age.gd (rw3: fresh and stale stock, with the
## rest-in-the-stockroom rule); this is kept as the entry point GameState calls as the clock moves,
## and with yesterday for a loaded save or preset (what's on show was there already).
static func stamp_shelf(d: int) -> void:
	SA.stamp(d)

## Once per save: brings shelf stamps from before rw3 up to date (stock_age.gd migrate_save).
static func migrate_shelf_days() -> void:
	SA.migrate_save()

## True if a piece went on the shelf too recently for Dot to sell (it's yours to show first).
static func is_new_arrival(it: Dictionary, d: int = -1) -> bool:
	if d < 0:
		d = GameState.day
	return SA.shelf_day_of(it, d) > d - NEW_DAYS

# ---------------------------------------------------------------------------------------- away
## Stretches of day `d` when a story scene has Dot away from the booth: [[from, to, why], ...].
static func away_windows(d: int = -1) -> Array:
	if d < 0:
		d = GameState.day
	var out: Array = []
	for id in AWAY:
		var v = GameState.flag("beat_%s_at" % id)
		if v == null or typeof(v) == TYPE_BOOL:
			continue
		var at := int(v)
		if at / 1440 != d:
			continue
		var w: Array = AWAY[id]
		var from := int(w[0]) if int(w[0]) >= 0 else at % 1440
		if int(w[1]) > from:
			out.append([from, int(w[1]), str(w[2])])
	# rw13: an evening visit with Dot (pie at the diner, the office sherry): she shuts up shop as you go
	var ev = GameState.flag("fr_dot_eve_at")
	if ev != null and typeof(ev) != TYPE_BOOL and int(ev) / 1440 == d and int(ev) % 1440 < GameState.DAY_END:
		out.append([int(ev) % 1440, GameState.DAY_END, str(GameState.flags.get("fr_dot_eve_why", "Out for the evening with you"))])
	return out

## Why Dot's away right now ("" if she's about).
static func away_now() -> String:
	for w in away_windows():
		if GameState.minute >= int(w[0]) and GameState.minute < int(w[1]):
			return str(w[2])
	return ""

# ---------------------------------------------------------------------------------------- the clock
## Settles Dot's minding from the cursor up to now (or `to`, minute of today), in batches by the hour.
## `force` processes even a short stretch. Safe to call any time; does nothing when she's off.
static func catch_up(force := false, to: int = -1) -> void:
	var s := state()
	if not bool(s.get("on", false)):
		return
	stamp_shelf(GameState.day)
	var d := GameState.day
	if int(s.get("day", -1)) != d:
		# a new day (end_day already settled the old one) or an old save: start at opening time
		s["day"] = d
		s["upto"] = GameState.DAY_START
	var now := GameState.minute if to < 0 else to
	now = clampi(now, GameState.DAY_START, GameState.DAY_END)
	var from := clampi(int(s.get("upto", GameState.DAY_START)), GameState.DAY_START, GameState.DAY_END)
	if now <= from:
		return
	if GameState.tending_booth or bool(GameState.flags.get("game_over", false)):
		# you're at the booth yourself (or the run is over): nothing for Dot to do
		s["upto"] = now
		return
	if not force and now - from < MIN_BATCH:
		return
	var away := away_windows(d)
	var m := from
	while m < now:
		var nxt := mini(now, (m / 60 + 1) * 60)
		# a story scene has her elsewhere: the booth's shut for that bit
		var a := m
		for w in away:
			if a < int(w[1]) and nxt > int(w[0]):
				if a < int(w[0]):
					_mind(d, a, int(w[0]))
				a = maxi(a, int(w[1]))
				var lg := _log()
				lg["away"] = str(w[2])
		if a < nxt:
			_mind(d, a, nxt)
		m = nxt
	s["upto"] = now

## Before the night: Dot keeps the booth open until closing, then the cursor waits for the morning.
static func close_day() -> void:
	var s := state()
	if not bool(s.get("on", false)):
		return
	var was: bool = GameState.tending_booth
	GameState.tending_booth = false
	catch_up(true, GameState.DAY_END)
	GameState.tending_booth = was

# ---------------------------------------------------------------------------------------- selling
## Pieces Dot won't sell: story pieces, keepsakes and gifts set aside (rw14), Larkspur, pieces held back for a request, Swapline listings,
## pieces of a complete set on show.
static func held_back() -> Array:
	var out: Array = []
	var held := BL.reserved_for_requests()
	var whole := BL.whole_sets_shown()
	for u in BL.shown_uids():
		var it: Dictionary = GameState.get_item(u)
		var id := str(it.get("id", ""))
		var sid := str(ItemDB.get_def(id).get("set_id", ""))
		if bool(it.get("story", false)) or GameState.not_for_sale(it) or id.begins_with("larkspur_") or sid == "larkspur" \
				or held.has(u) or BL.is_listed(u) or BL.on_bench(u) or (whole.has(sid) and not _set_in_one(u, sid)) or BL.on_show(it):
			out.append(u)
	return out

## A whole set stacked on one spot and marked "sell as a set only": Dot can sell that, since it stays together.
static func _set_in_one(uid: String, sid: String) -> bool:
	var st := BL.ST.of(uid)
	if not bool(st.get("whole", false)):
		return false
	var ids: Array = BL.ST.ids_of(st.uids)
	return (ItemDB.get_set(sid).get("pieces", []) as Array).all(func(p): return ids.has(str(p)))

## Pieces Dot won't sell right now: held_back() plus today's new arrivals (yours to show first).
static func not_hers(d: int = -1) -> Array:
	var out := held_back()
	for u in BL.shown_uids():
		if not out.has(u) and is_new_arrival(GameState.get_item(u), d):
			out.append(u)
	return out

static func sellable(d: int = -1) -> Array:
	var hb := not_hers(d)
	var out: Array = []
	for u in BL.booth_uids():
		if not hb.has(u):
			out.append(u)
	return out

## Expected browsers for a stretch [start, end) of day `d` with Dot minding (no dice): her own
## trickle, DOT_TRICKLE of the booth's hourly pull per traffic-hour. Doesn't depend on (or use up)
## the day's crowd.
## rw11 round 2: while you're at the case on Founders' Day (founders_day.gd mind_exhibition sets
## flags.fd_minding for those hours), the people who came to see it wander on to the booths: her trickle
## is a stream (DOT_EVENT times).
static func expected(appeal_score: int, d: int, start: int, end: int) -> float:
	var ev := DOT_EVENT if str(GameState.flags.get("fd_minding", "")) == "founders" and d == GameState.day else 1.0
	return BL.base_visitors(appeal_score) * BL.mall_factor(d) * 0.5 * DOT_TRICKLE * BL.window_hours(d, start, end) * ev

## One batch: [start, end) of day `d`.
static func _mind(d: int, start: int, end: int) -> void:
	if end <= start:
		return
	# rw4: the batch sells at its own day's market (the week's hot / cold categories), whenever it's settled
	MT.at_day(d)
	_mind_at(d, start, end)
	MT.at_day(-1)

static func _mind_at(d: int, start: int, end: int) -> void:
	BL.record_minding(d, start, end)
	var avail := sellable(d)
	if avail.is_empty():
		# nothing she's allowed to sell yet: she keeps the booth tidy and waits
		return
	var rng := RandomNumberGenerator.new()
	# rw6: the run's own dice (the market seed: random per new game, fixed per seed in the sims), so two
	# runs don't meet the same browsers at the same hour
	rng.seed = hash("dot:%d:%d:%d:%d:%d" % [run_seed(), d, start, end, avail.size()])
	var ap := int(BL.appeal().score)
	var expect := expected(ap, d, start, end)
	var n := int(floor(expect + rng.randf()))
	var who: Array = BL.draw_visitors(rng, n, d) if n > 0 else []
	var lg := _log()
	if not lg.has("from"):
		lg["from_day"] = d
		lg["from"] = start
	lg["to_day"] = d
	lg["to"] = end
	lg["visitors"] = int(lg.get("visitors", 0)) + who.size()
	var hb := not_hers(d)
	for cid in who:
		cid = str(cid)
		var st := BL.cstate(cid)
		var req = st.get("request", null)
		if typeof(req) == TYPE_DICTIONARY and not req.is_empty():
			# they came about their request: Dot takes a message (requests need you)
			var asked: Array = lg.get("asked", [])
			if not asked.has(cid):
				asked.append(cid)
			lg["asked"] = asked
		# somebody who was told about the booth (word.gd)
		var came: String = BL.WD.came_line(cid)
		if came != "":
			lg["came"] = came
		var u := BL.pick_item(cid, rng, ap, hb)
		if u == "":
			# they liked the look of it all the same, and tell somebody who'd love it (word.gd)
			var w: Dictionary = BL.WD.tell(cid, d)
			if not w.is_empty():
				if not lg.has("word"):
					lg["word"] = []
				(lg["word"] as Array).append(w)
			continue
		var inst: Dictionary = GameState.get_item(u)
		var ask := BL.ask_of(inst)
		var lim := int(BL.valuation(cid, inst, ap).max)
		if lim < ask:
			# over the tag: Dot doesn't haggle, so they walk (she notes what they'd have paid)
			var wk: Array = lg.get("walkouts", [])
			wk.append({"cid": cid, "name": BL.cname(cid), "id": str(inst.get("id", "")), "uid": u, "ask": ask,
				"offer": clampi(BL.round_offer(float(lim) * 0.95), 1, maxi(1, ask - 1)), "minute": start})
			lg["walkouts"] = wk
			# rw6: the piece remembers the best offer anyone made over its tag (Dot's mark-down plan)
			inst["balk_offer"] = maxi(int(inst.get("balk_offer", 0)), int((wk[-1] as Dictionary).offer))
			inst["balk_n"] = int(inst.get("balk_n", 0)) + 1
			continue
		# a stack sold only as a set goes at its one tag, noted piece by piece
		var lot := BL.bundle(inst)
		if lot.is_empty():
			lot = [inst]
		elif BL.bundle_factor(lot) >= 1.5:
			GameState.stats["sets_sold"] = int(GameState.stats.get("sets_sold", 0)) + 1
		if lot.size() > 1:
			BL.DC.sold(lot.map(func(i): return str(i.id)), ask)
		var shares := BL.split_price(lot, ask)
		for k in lot.size():
			var sale := sell(cid, lot[k], int(shares[k]) if lot.size() > 1 else ask, k > 0)
			sale["minute"] = start
			(lg["sales"] as Array).append(sale)
			hb.append(str(lot[k].uid))

## Dot sells `inst` to `cid` at the tag `price`: the sale, then her cut as its own ledger line.
## History, not friendship: see the header. Returns the sale entry for the log.
static func sell(cid: String, inst: Dictionary, price: int, with_last := false) -> Dictionary:
	var uid := str(inst.get("uid", ""))
	var id := str(inst.get("id", ""))
	var nm := str(ItemDB.get_def(id).get("name", id))
	var paid := int(inst.get("paid", 0))
	inst["sold_for"] = price   # rw8: a Larkspur piece's holder remembers what they paid
	BL.LY.ticket(uid, price)
	GameState.remove_item(uid, "customer:" + cid)
	GameState.add_money(price, "Sold %s (Dot minding)" % nm)
	var cut := cut_of(price)
	if cut > 0:
		GameState.add_money(-cut, "Dot's cut: %s" % nm)
	# rw17: what her friend's rate kept you on this sale (said on her ledger, and on Mondays for the week)
	load("res://autoload/favours.gd").dot_saved_add(int(floor(float(price) * plain_rate() + 0.0001)) - cut)
	ItemDB.record_price(id, price, "booth")
	var st := BL.cstate(cid)
	(st.bought as Array).append({"id": id, "price": price, "day": GameState.day, "dot": true})
	if with_last:
		(st.bought as Array)[-1]["with"] = true   # one purchase, several pieces (booth_logic.gd recent_buys)
	st["dot_bought"] = int(st.get("dot_bought", 0)) + 1
	GameState.stats["dot_sales"] = int(GameState.stats.get("dot_sales", 0)) + 1
	GameState.stats["dot_takings"] = int(GameState.stats.get("dot_takings", 0)) + price
	GameState.stats["dot_cut"] = int(GameState.stats.get("dot_cut", 0)) + cut
	var td := today()
	td["day"] = GameState.day
	td["sold"] = int(td.sold) + 1
	td["gross"] = int(td.gross) + price
	td["net"] = int(td.net) + price - cut
	state()["today"] = td
	return {"cid": cid, "name": BL.cname(cid), "id": id, "price": price, "cut": cut, "paid": paid, "day": GameState.day}

static func run_seed() -> int:
	var m = GameState.market
	return int(m.get("seed", 0)) if m is Dictionary else 0

# ---------------------------------------------------------------------------------------- mark-downs
## rw6: Dot's mark-down plan, offered on her ledger card as one tap ("Take Dot's mark-downs"). For each
## piece on show that she'd sell (not held back), at most one suggestion:
##   - someone walked out over the tag: lower it to the best offer she heard, but not below cost plus
##     the margin (BL.cost_floor) unless the piece has sat CLEAR_DAYS on the shelf ("let it go");
##   - stale (7+ days without a sale or a mark-down): the price sheet's -10% (SA.markdown_price), again
##     not below cost unless it has sat CLEAR_DAYS, when she says halve it.
## She judges by what happened at the booth (walk-outs, days on the shelf), never by what a piece is
## really worth. [{uid, id, from, to, why ("offer"|"stale"|"clear"), days}], biggest tag first.
const CLEAR_DAYS := 14
const CLEAR_CUT := 0.5

static func markdown_plan(d: int = -1) -> Array:
	if d < 0:
		d = GameState.day
	var out: Array = []
	var hb := held_back()
	for u in BL.booth_uids():
		if hb.has(u):
			continue
		var it: Dictionary = GameState.get_item(u)
		var tag := BL.ask_of(it)
		var days := d - SA.shelf_day_of(it, d)
		var floor_p := BL.floor_of(it)
		var clear := days >= CLEAR_DAYS
		var to := tag
		var why := ""
		var offer := int(it.get("balk_offer", 0))
		if offer > 0 and offer < tag:
			to = offer if clear else maxi(offer, floor_p)
			why = "clear" if clear and offer < floor_p else "offer"
		if to >= tag and SA.is_stale(it, d):
			if clear:
				to = mini(SA.markdown_price(tag), BL.nice(float(tag) * CLEAR_CUT))
				why = "clear"
			else:
				to = maxi(SA.markdown_price(tag), floor_p)
				why = "stale"
		if to < tag and to >= 1:
			out.append({"uid": u, "id": str(it.get("id", "")), "from": tag, "to": to, "why": why, "days": days})
	out.sort_custom(func(a, b): return int(a.from) > int(b.from))
	return out

## Applies a mark-down plan (all of it): new tags, hand-set (Monday's re-tag leaves them alone), each
## counted as a mark-down on a stale piece the same as the price sheet's. Returns how many changed.
static func apply_markdowns(plan: Array) -> int:
	var n := 0
	for p in plan:
		var it: Dictionary = GameState.get_item(str(p.uid))
		if it.is_empty() or BL.slot_of(str(p.uid)) < 0:
			continue
		var was := BL.ask_of(it)
		var to := int(p.to)
		if to >= was:
			continue
		BL.set_ask(it, to)
		if BL.bundle(it).is_empty():
			it.erase("tag_auto")
		it.erase("balk_offer")
		it.erase("balk_n")
		SA.note_price_change(it, was, to)
		n += 1
	if n > 0:
		GameState.inventory_changed.emit()
	return n

# ---------------------------------------------------------------------------------------- the log
static func _log() -> Dictionary:
	var s := state()
	var lg = s.get("log", null)
	if typeof(lg) != TYPE_DICTIONARY:
		lg = {}
		s["log"] = lg
	if not lg.has("sales"):
		lg["sales"] = []
	return lg

## Something to tell you since you last read the ledger: a sale, a walk-out, or someone asking
## after their request. (Browsers who looked and left aren't news.)
static func has_news() -> bool:
	var lg = state().get("log", null)
	if typeof(lg) != TYPE_DICTIONARY:
		return false
	return not (lg.get("sales", []) as Array).is_empty() or not (lg.get("walkouts", []) as Array).is_empty() \
		or not (lg.get("asked", []) as Array).is_empty()

## What's new since the last arrival toast: {sales:int, net:int, walked:int, asked:int}.
static func arrival_news() -> Dictionary:
	var lg = state().get("log", null)
	if typeof(lg) != TYPE_DICTIONARY:
		return {"sales": 0, "net": 0, "walked": 0, "asked": 0}
	var sales: Array = lg.get("sales", [])
	var net := 0
	for k in range(int(lg.get("told_sales", 0)), sales.size()):
		net += int(sales[k].price) - int(sales[k].get("cut", 0))
	return {"sales": maxi(0, sales.size() - int(lg.get("told_sales", 0))), "net": net,
		"walked": maxi(0, (lg.get("walkouts", []) as Array).size() - int(lg.get("told_walks", 0))),
		"asked": maxi(0, (lg.get("asked", []) as Array).size() - int(lg.get("told_asked", 0)))}

## The arrival toast has told you about everything in the log so far.
static func mark_told() -> void:
	var lg := _log()
	lg["told_sales"] = (lg.get("sales", []) as Array).size()
	lg["told_walks"] = (lg.get("walkouts", []) as Array).size()
	lg["told_asked"] = (lg.get("asked", []) as Array).size()

## The arrival toast's text ("" when there's nothing new to say).
static func _ms() -> GDScript:
	return load("res://autoload/mall_standing.gd")

static func toast_text(n: Dictionary) -> String:
	var bits: Array = []
	if int(n.sales) > 0:
		# rw10 round 2: from Destination, Pearl Ashby helps at the till
		bits.append("%s sold %d, +%s" % ["Dot and Pearl" if _ms().pearl_helps() else "Dot", int(n.sales), Palette.money_str(int(n.net))])
	if int(n.walked) > 0:
		bits.append("%d walked out over a tag" % int(n.walked) if int(n.walked) > 1 else "1 walked out over a tag")
	if int(n.asked) > 0 and bits.is_empty():
		bits.append("Someone asked after a request")
	if bits.is_empty():
		return ""
	return "  ·  ".join(bits) + "  ·  tap for her ledger"

## The unread log with its totals filled in, then cleared. {} if there's nothing.
static func take_log() -> Dictionary:
	if not has_news():
		state()["log"] = {}
		return {}
	var lg: Dictionary = summary(state().log)
	state()["log"] = {}
	return lg

## Totals for a log: gross, cut, net, profit (net over cost), walked (count).
static func summary(lg: Dictionary) -> Dictionary:
	var out := lg.duplicate(true)
	var gross := 0
	var cut := 0
	var paid := 0
	for s in out.get("sales", []):
		gross += int(s.price)
		cut += int(s.get("cut", 0))
		paid += int(s.get("paid", 0))
	out["gross"] = gross
	out["cut"] = cut
	out["net"] = gross - cut
	out["profit"] = gross - cut - paid
	out["walked"] = (out.get("walkouts", []) as Array).size()
	return out

## Dot's word on how it went: dry, and it changes with the results. [text, expression]
static func dot_line(lg: Dictionary) -> Array:
	var sales: Array = lg.get("sales", [])
	var walked := int(lg.get("walked", (lg.get("walkouts", []) as Array).size()))
	var vis := int(lg.get("visitors", 0))
	var net := int(lg.get("net", 0))
	var pick := int(lg.get("from", 0)) / 60 + int(lg.get("to_day", GameState.day))
	var best: Dictionary = {}
	for s in sales:
		if best.is_empty() or int(s.price) > int(best.price):
			best = s
	var top_walk: Dictionary = {}
	for w in lg.get("walkouts", []):
		if top_walk.is_empty() or int(w.ask) > int(top_walk.ask):
			top_walk = w
	var lines: Array = []
	var expr := "smile"
	if sales.is_empty() and walked == 0:
		expr = "neutral"
		lines = ["%s. I finished the crossword. Twice." % ("Quiet as a church" if vis <= 1 else "Plenty of looking, not a lot of wanting"),
			"Nobody bought a thing. I dusted the clock instead. It didn't buy anything either.",
			"Folks came, folks looked, folks left. The booth and I had a nice chat."]
	elif sales.is_empty():
		expr = "annoyed"
		var w_it := _item_name(str(top_walk.get("id", "")))
		var who_w := str(top_walk.get("name", "Someone"))
		lines = ["%s wanted %s for less than %s. I said the price is on the tag, dear." % [who_w, w_it, Palette.money_str(int(top_walk.get("ask", 0)))],
			("Not a sale. They all wanted a deal, and I don't do deals. That's your department." if walked > 1 else
				"Not a sale. %s wanted a deal, and I don't do deals. That's your department." % who_w),
			("%d people tried to haggle with me. I'm seventy-one. I've outlasted better hagglers." % walked if walked > 1 else
				"%s tried to haggle with me. I'm seventy-one. I've outlasted better hagglers." % who_w)]
	elif net >= 150 or sales.size() >= 4:
		expr = "laugh"
		var b_it := _item_name(str(best.get("id", "")))
		lines = ["%d sold, full price, no fuss. Maybe you should stay out more." % sales.size(),
			"%s took %s at the tag without blinking. I nearly offered them tea." % [str(best.get("name", "Someone")), b_it],
			"Good day. I've taken my cut and I'm not apologising for it."]
	else:
		var b_it2 := _item_name(str(best.get("id", "")))
		lines = ["%s went to %s at the tag. As it should." % [b_it2.substr(0, 1).to_upper() + b_it2.substr(1), str(best.get("name", "someone"))],
			"Sold %d. Could've been more if your tags were friendlier, but I don't haggle." % sales.size() if walked > 0 else "Sold %d. Nobody argued. I like it when nobody argues." % sales.size(),
			"A steady trickle. I kept the till, the booth and my opinions to myself."]
	# rw10 round 2: with Pearl on the till (Destination on), one of Dot's lines is about her
	if not sales.is_empty() and _ms().pearl_helps():
		lines.append("Pearl rang up the afternoon. She writes a neater tag than either of us, and she knows it.")
	if walked >= 3 and not sales.is_empty() and sales.size() < 4 and pick % 2 == 0:
		lines = ["%d walked out over the tag. I don't haggle, and I'm not starting now." % walked]
		expr = "thinking"
	# rw11 round 2: she minded the booth while you were at the case on Founders' Day (or the Window Walk)
	var ev := str(lg.get("event", ""))
	if ev == "founders":
		return ["Half the town came through while you were at the case. %d browsers, and I counted every one. %s" % [vis,
			("Sold %d at the tag." % sales.size()) if not sales.is_empty() else "Lots of looking. It's a birthday, not a sale."], "laugh"]
	if ev == "window":
		return ["I had the booth while you dressed the window. %d browsers. %s" % [vis,
			("Sold %d at the tag." % sales.size()) if not sales.is_empty() else "Nobody bought. They're saving it for tonight's stroll."], "smile"]
	return [str(lines[absi(pick) % lines.size()]), expr]

static func _item_name(id: String) -> String:
	if id == "":
		return "a piece"
	var nm := str(ItemDB.get_def(id).get("name", id))
	if nm.begins_with("The ") or nm.begins_with("A "):
		return nm.substr(0, 1).to_lower() + nm.substr(1)
	return "the " + nm
