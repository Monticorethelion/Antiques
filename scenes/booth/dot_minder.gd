extends RefCounted
## Rework step 2: Dot minds the booth while you're away.
##
## When it's switched on ("Leave Dot in charge", in the booth), every stretch of opening hours that
## passes while you aren't running a shift yourself is a stretch Dot keeps the booth open. She:
##   - sells ONLY at the tag (ask_price). She never haggles: anyone whose limit is under the tag
##     walks out (bargain hunters, "knows their worth", lowballers), however close they were;
##   - takes COMMISSION of every sale she makes (booked as its own ledger line, "Dot's cut: ...");
##   - draws browsers from the same foot-traffic curve and daily pool as your own shifts
##     (booth_logic.gd "Foot traffic"), but only DOT_REACH of the people walking past stop at a booth
##     she's minding, and she uses up that much less of the pool;
##   - makes no regulars, takes no requests and starts no story moments (those need you there).
##     A sale still goes in the buyer's history (`bought`, marked dot:true, and a `dot_bought` count)
##     so nobody asks you to find what they already own; it doesn't count toward becoming a regular
##     (`purchases`), add friendship or reputation;
##   - never sells a story piece (anything flagged story, or a Larkspur piece), a piece held back for a
##     regular's request, a piece listed on Swapline, or a piece of a complete set on show (she won't
##     break a set up for one buyer).
##
## Time: GameState.advance_time calls catch_up(); stretches are processed in batches by the hour from
## a cursor (GameState.dot_minding.upto), so time that jumps any other way is caught up on the next
## call (hub/booth arrival, end of day). While you run a shift yourself GameState.tending_booth is true
## and the cursor just follows the clock: no double counting. At night (GameState.end_day) she minds
## up to closing (21:00) before rent is collected, then the cursor moves to the next morning.
##
## What happened goes to a log (GameState.dot_minding.log) that the hub or the booth shows as the
## "While you were out" ledger card (dot_ledger.gd) and then clears.
##   const DM := preload("res://scenes/booth/dot_minder.gd")

const BL := preload("res://scenes/booth/booth_logic.gd")

## Dot's cut of each sale she makes (favours in a later step lower it: GameState.dot_minding.rate).
const COMMISSION := 0.15
## Share of passers-by who stop at a booth Dot's minding.
const DOT_REACH := 0.6
## How much of the day's browser pool her hours use up, per traffic-hour (your own shifts: 1.0). Most
## of the people who glance in while she's minding are passing through; the lunch and after-work
## crowds still come round for you.
const DOT_DRAIN := 0.3
## Short stretches are left on the cursor until this many minutes have built up (or a forced catch-up).
const MIN_BATCH := 30

# ---------------------------------------------------------------------------------------- state
## {on:bool, day:int, upto:int (minute processed up to on `day`), rate:float (optional), log:{...}}
static func state() -> Dictionary:
	var s = GameState.dot_minding
	if typeof(s) != TYPE_DICTIONARY:
		s = {}
		GameState.dot_minding = s
	return s

static func is_on() -> bool:
	return bool(state().get("on", false))

## Dot's commission rate (a favour later can lower it).
static func rate() -> float:
	return clampf(float(state().get("rate", COMMISSION)), 0.0, 0.5)

static func cut_of(price: int) -> int:
	if price <= 0:
		return 0
	return maxi(1, int(round(float(price) * rate())))

## Switch Dot minding on or off. Turning it on starts from now (nothing retroactive); turning it off
## first settles what she's already minded.
static func set_on(v: bool) -> void:
	var s := state()
	if v == bool(s.get("on", false)):
		return
	if v:
		s["on"] = true
		s["day"] = GameState.day
		s["upto"] = clampi(GameState.minute, GameState.DAY_START, GameState.DAY_END)
	else:
		catch_up(true)
		s["on"] = false

# ---------------------------------------------------------------------------------------- the clock
## Settles Dot's minding from the cursor up to now (or `to`, minute of today), in batches by the hour.
## `force` processes even a short stretch. Safe to call any time; does nothing when she's off.
static func catch_up(force := false, to: int = -1) -> void:
	var s := state()
	if not bool(s.get("on", false)):
		return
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
	var m := from
	while m < now:
		var nxt := mini(now, (m / 60 + 1) * 60)
		_mind(d, m, nxt)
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
## Pieces Dot won't sell: story pieces, Larkspur, pieces held back for a request, Swapline listings,
## pieces of a complete set on show.
static func held_back() -> Array:
	var out: Array = []
	var held := BL.reserved_for_requests()
	var whole := BL.whole_sets_shown()
	for u in BL.booth_uids():
		var it: Dictionary = GameState.get_item(u)
		var id := str(it.get("id", ""))
		var sid := str(ItemDB.get_def(id).get("set_id", ""))
		if bool(it.get("story", false)) or id.begins_with("larkspur_") or sid == "larkspur" \
				or held.has(u) or BL.is_listed(u) or BL.on_bench(u) or whole.has(sid):
			out.append(u)
	return out

static func sellable() -> Array:
	var hb := held_back()
	var out: Array = []
	for u in BL.booth_uids():
		if not hb.has(u):
			out.append(u)
	return out

## Expected browsers for a stretch [start, end) of day `d` with Dot minding (no dice).
static func expected(appeal_score: int, d: int, start: int, end: int) -> float:
	var p := BL.pool_size(d)
	var draw := p * BL.crowd_left(d, start) * (1.0 - exp(-DOT_REACH * BL.window_hours(d, start, end) / p))
	var ordinary := BL.POOL_HOURS * (1.0 - exp(-2.0 / BL.POOL_HOURS))
	return minf(float(BL.MAX_VISITORS), BL.base_visitors(appeal_score) * draw / ordinary)

## One batch: [start, end) of day `d`.
static func _mind(d: int, start: int, end: int) -> void:
	if end <= start:
		return
	var avail := sellable()
	if avail.is_empty():
		# nothing she's allowed to sell: the booth's as good as shut, the crowd goes elsewhere
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("dot:%d:%d:%d:%d" % [d, start, end, avail.size()])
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
	var hb := held_back()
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
		var u := BL.pick_item(cid, rng, ap, hb)
		if u == "":
			continue
		var inst: Dictionary = GameState.get_item(u)
		var ask := BL.ask_of(inst)
		var lim := int(BL.valuation(cid, inst, ap).max)
		if lim < ask:
			# over the tag: Dot doesn't haggle, so they walk
			var wk: Array = lg.get("walkouts", [])
			wk.append({"cid": cid, "name": BL.cname(cid), "id": str(inst.get("id", "")), "ask": ask})
			lg["walkouts"] = wk
			continue
		var sale := sell(cid, inst, ask)
		sale["minute"] = start
		(lg["sales"] as Array).append(sale)
		hb.append(u)
	BL.record_minding(d, start, end, who, DOT_DRAIN)

## Dot sells `inst` to `cid` at the tag `price`: the sale, then her cut as its own ledger line.
## History, not friendship: see the header. Returns the sale entry for the log.
static func sell(cid: String, inst: Dictionary, price: int) -> Dictionary:
	var uid := str(inst.get("uid", ""))
	var id := str(inst.get("id", ""))
	var nm := str(ItemDB.get_def(id).get("name", id))
	var paid := int(inst.get("paid", 0))
	GameState.remove_item(uid)
	GameState.add_money(price, "Sold %s (Dot minding)" % nm)
	var cut := cut_of(price)
	if cut > 0:
		GameState.add_money(-cut, "Dot's cut: %s" % nm)
	ItemDB.record_price(id, price, "booth")
	var st := BL.cstate(cid)
	(st.bought as Array).append({"id": id, "price": price, "day": GameState.day, "dot": true})
	st["dot_bought"] = int(st.get("dot_bought", 0)) + 1
	GameState.stats["dot_sales"] = int(GameState.stats.get("dot_sales", 0)) + 1
	GameState.stats["dot_takings"] = int(GameState.stats.get("dot_takings", 0)) + price
	GameState.stats["dot_cut"] = int(GameState.stats.get("dot_cut", 0)) + cut
	return {"cid": cid, "name": BL.cname(cid), "id": id, "price": price, "cut": cut, "paid": paid, "day": GameState.day}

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

## Something to tell you: anyone came by since you last read the ledger.
static func has_news() -> bool:
	var lg = state().get("log", null)
	if typeof(lg) != TYPE_DICTIONARY:
		return false
	return int(lg.get("visitors", 0)) > 0 or not (lg.get("sales", []) as Array).is_empty()

## The unread log with its totals filled in, then cleared. {} if there's nothing.
static func take_log() -> Dictionary:
	if not has_news():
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
	if walked >= 3 and not sales.is_empty() and sales.size() < 4 and pick % 2 == 0:
		lines = ["%d walked out over the tag. I don't haggle, and I'm not starting now." % walked]
		expr = "thinking"
	return [str(lines[absi(pick) % lines.size()]), expr]

static func _item_name(id: String) -> String:
	if id == "":
		return "a piece"
	var nm := str(ItemDB.get_def(id).get("name", id))
	if nm.begins_with("The ") or nm.begins_with("A "):
		return nm.substr(0, 1).to_lower() + nm.substr(1)
	return "the " + nm
