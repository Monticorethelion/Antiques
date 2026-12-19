extends RefCounted
## Swapline selling (P7): listings, fees, buyers and their offers over game time.
## Listings live in GameState.listings:
##   {lid, uid, id, price, fee, listed_at (abs minute), last_check, views, watchers, sold, closed,
##    sold_price, sold_to, threads:[thread]}
## thread = {tid, buyer, handle, seed, kind:"ask"|"lowball"|"serious", amount (latest buyer offer),
##    limit (hidden most they'd pay), state:"open"|"countered"|"accepted"|"declined"|"gone"|"waiting_reply",
##    reply_at (abs min, for countered/asked), unread:bool, msgs:[{from:"them"|"you"|"sys", text, at, amount?}]}
## Offers arrive as game time passes: call catch_up() (the booth does on load and on GameState.time_changed).
## TODO(integration): the hub could also call catch_up() on time_changed and toast "New Swapline offer".

const BL := preload("res://scenes/booth/booth_logic.gd")

const FEE_RATE := 0.08
const FEE_RATE_PRO := 0.04
const STEP := 30            # minutes per simulation tick
const MAX_CATCHUP := 3 * 1440
## rw13: the day you give Benny a hand at the Nest, buyers write in this much more often.
const BENNY_PHOTOS := 1.4

const FIRST := ["Dana", "Marcus", "Ruth", "Iggy", "Sol", "Wendell", "Pia", "Corinne", "Abe", "Tamsin", "Hollis", "Ned",
	"Opal", "Rafael", "Greer", "Juniper", "Mo", "Lorna", "Vik", "Bea"]
const HANDLES := ["%s_finds", "%s.collects", "oldstuff_%s", "%s_vintage", "%s.r", "%s1972", "thatsmy%s", "%s_and_co",
	"%s.picks", "rustbelt_%s"]

const ASK_LINES := ["Hi, is this still available?", "Still have this?", "Is this available? Can pick up today",
	"hello is this item available", "Hey! Available still?"]
const LOW_LINES := ["Would you take %s? Cash in hand.", "%s and I'll come get it tonight.", "I can do %s. Firm.",
	"%s? I know it's low but times are tough", "best I can do is %s"]
const SERIOUS_LINES := ["Hi! I'd love this. Would you accept %s?", "Offering %s — can pick up tomorrow morning.",
	"Lovely piece. %s if that works for you?", "I'll pay %s, no fuss. Let me know!"]
const ACCEPT_LINES := ["Deal! On my way.", "Perfect, thank you!! Sending now.", "Great, I'll swing by the mall."]
const GHOST_LINES := ["(no reply)", "(seen)"]
const RAISE_LINES := ["Meet me at %s?", "Could you do %s? That's my max.", "%s and it's a deal."]

static func fee_rate() -> float:
	return FEE_RATE_PRO if GameState.has_perk("swapline_pro") else FEE_RATE

static func fee_for(price: int) -> int:
	return maxi(2, int(ceil(price * fee_rate())))

static func suggested(inst: Dictionary) -> int:
	# rw4: the suggested listing price follows this week's market like the booth's auto tag
	return BL.nice(float(BL.known_value(inst).value) * 0.95 * ItemDB.trend_factor(inst))

static func active() -> Array:
	var out: Array = []
	for l in GameState.listings:
		if not bool(l.get("sold", false)) and not bool(l.get("closed", false)):
			out.append(l)
	return out

static func listing_for(uid: String) -> Dictionary:
	for l in GameState.listings:
		if str(l.get("uid", "")) == uid and not bool(l.get("sold", false)) and not bool(l.get("closed", false)):
			return l
	return {}

static func can_list(inst: Dictionary) -> String:
	if inst.is_empty():
		return "nothing"
	var uid := str(inst.uid)
	if GameState.is_set_aside(inst):
		return "Set aside as a gift for %s." % Palette.cast_name(str(inst.aside))
	if BL.is_listed(uid):
		return "Already listed."
	if BL.slot_of(uid) >= 0:
		return "It's on display in your booth."
	if BL.on_bench(uid):
		return "It's on the workshop bench."
	if GameState.is_keepsake(inst):
		return "Not for sale: a keepsake."
	# rw21 r2: a masterwork still in pieces (autoload/riverbank.gd in_pieces)
	if load("res://autoload/riverbank.gd").in_pieces(inst):
		return "Half restored: finish it at the workshop first."
	if GameState.is_chapter_held(inst):
		return "Not for sale: it goes back to %s." % Palette.cast_name(load("res://autoload/chapters.gd").npc_of(str(inst.get("ch_hold", ""))))
	return ""

## Posts a listing and pays the fee. Returns the listing ({} if you can't afford the fee).
static func list_item(inst: Dictionary, price: int) -> Dictionary:
	var fee := fee_for(price)
	if not GameState.spend(fee, "Swapline listing fee"):
		return {}
	var now := GameState.abs_minute()
	var l := {"lid": "L%d_%s" % [now, str(inst.uid)], "uid": str(inst.uid), "id": str(inst.id), "price": price, "fee": fee,
		"listed_at": now, "last_check": now, "views": 0, "watchers": 0, "sold": false, "closed": false, "threads": [],
		"seed": absi(str(inst.uid).hash()) % 100000}
	# rw4: listed at the suggestion (or at the piece's market tag): Monday's re-tag may move it
	var auto := price == suggested(inst) or (bool(inst.get("tag_auto", false)) and price == int(inst.get("ask_price", 0)))
	if auto:
		l["auto"] = true
	inst["ask_price"] = price
	if auto:
		inst["tag_auto"] = true
	else:
		inst.erase("tag_auto")
	GameState.listings.append(l)
	return l

static func delist(l: Dictionary) -> void:
	l.closed = true

## `auto`: the new price is this week's suggestion (Monday's re-tag); otherwise it's yours from now on.
static func reprice(l: Dictionary, price: int, auto := false) -> void:
	l.price = price
	if auto:
		l["auto"] = true
	else:
		l.erase("auto")
	var it: Dictionary = GameState.get_item(str(l.uid))
	if not it.is_empty():
		it["ask_price"] = price
		if auto:
			it["tag_auto"] = true
		else:
			it.erase("tag_auto")

static func unread_count() -> int:
	var n := 0
	for l in active():
		for t in l.threads:
			if bool(t.get("unread", false)):
				n += 1
	return n

static func _rng_for(l: Dictionary, tick: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = int(l.get("seed", 1)) * 7919 + tick * 104729 + int(GameState.rng.seed)
	return r

## Simulates buyer activity on every active listing up to now. Returns the number of new messages.
static func catch_up() -> int:
	var now := GameState.abs_minute()
	var news := 0
	for l in active():
		var it: Dictionary = GameState.get_item(str(l.uid))
		if it.is_empty():
			l.closed = true
			continue
		var t0 := maxi(int(l.last_check), now - MAX_CATCHUP)
		var tick := int(t0 / STEP)
		var tend := int(now / STEP)
		while tick < tend:
			tick += 1
			news += _tick(l, it, tick * STEP, _rng_for(l, tick))
			if bool(l.sold) or bool(l.closed):
				break
		l.last_check = now
	return news

static func _attract(l: Dictionary, it: Dictionary) -> float:
	var mv := float(maxi(1, ItemDB.street_value(it)))
	return clampf(mv / float(maxi(1, int(l.price))), 0.25, 1.8)

static func _tick(l: Dictionary, it: Dictionary, at: int, r: RandomNumberGenerator) -> int:
	var news := 0
	var a := _attract(l, it)
	var pro := 1.35 if GameState.has_perk("swapline_pro") else 1.0
	# overnight (22:00-07:00) is quieter
	var mod := at % 1440
	var night := mod < 420 or mod >= 1320
	var busy := 0.45 if night else 1.0
	l.views = int(l.views) + r.randi_range(0, int(3 * a * busy) + 1)
	if r.randf() < 0.05 * a:
		l.watchers = int(l.watchers) + 1
	# replies on existing threads
	for t in l.threads:
		if str(t.state) in ["countered", "asked"] and int(t.get("reply_at", 0)) <= at:
			news += _buyer_reply(l, it, t, at, r)
			if bool(l.sold):
				return news
	# new buyers
	var open_threads := 0
	for t in l.threads:
		if str(t.state) in ["open", "countered", "asked", "new_ask"]:
			open_threads += 1
	# rw10: Benny's Swapline following grows with the mall's standing
	var p := 0.12 * a * a * pro * busy * float(load("res://autoload/mall_standing.gd").swapline_factor())
	# rw13: the day you gave Benny a hand shooting listings, he reshoots yours too: more buyers write in
	if load("res://autoload/friendship.gd").perk_on("benny", at / 1440):
		p *= BENNY_PHOTOS
	if open_threads >= 3:
		p *= 0.3
	if r.randf() < p:
		_new_thread(l, it, at, r, a)
		news += 1
	# stale offers expire after a day
	for t in l.threads:
		if str(t.state) == "open" and at - int(t.msgs[-1].at) > 1440:
			t.state = "gone"
			t.msgs.append({"from": "sys", "text": "Offer expired", "at": at})
	return news

static func _new_thread(l: Dictionary, it: Dictionary, at: int, r: RandomNumberGenerator, a: float) -> void:
	var mv := float(maxi(1, ItemDB.street_value(it)))
	var price := float(l.price)
	var w_ask := 0.28
	var w_low := 0.36 * clampf(price / mv, 0.6, 1.6)
	var w_ser := 0.36 * a
	var x := r.randf() * (w_ask + w_low + w_ser)
	var kind := "serious"
	if x < w_ask:
		kind = "ask"
	elif x < w_ask + w_low:
		kind = "lowball"
	var name: String = FIRST[r.randi() % FIRST.size()]
	var handle: String = HANDLES[r.randi() % HANDLES.size()] % name.to_lower()
	var t := {"tid": "T%d_%d" % [at, r.randi() % 1000], "buyer": name, "handle": handle, "seed": r.randi() % 1000,
		"kind": kind, "amount": 0, "limit": 0, "state": "open", "unread": true, "msgs": []}
	match kind:
		"ask":
			t.state = "new_ask"
			t.msgs.append({"from": "them", "text": ASK_LINES[r.randi() % ASK_LINES.size()], "at": at})
		"lowball":
			var amt := BL.round_offer(mv * r.randf_range(0.36, 0.6))
			amt = mini(amt, int(price * 0.7))
			t.amount = maxi(1, amt)
			t.limit = BL.round_offer(amt * r.randf_range(1.1, 1.35))
			t.msgs.append({"from": "them", "text": LOW_LINES[r.randi() % LOW_LINES.size()] % Palette.money_str(t.amount), "at": at, "amount": t.amount})
		"serious":
			var amt2 := BL.round_offer(minf(price, mv * r.randf_range(0.8, 0.96)))
			amt2 = mini(amt2, int(price))
			t.amount = maxi(1, amt2)
			t.limit = mini(int(price), BL.round_offer(maxf(amt2, mv * r.randf_range(0.9, 1.05))))
			t.msgs.append({"from": "them", "text": SERIOUS_LINES[r.randi() % SERIOUS_LINES.size()] % Palette.money_str(t.amount), "at": at, "amount": t.amount})
			ItemDB.record_price(str(l.id), int(t.amount), "online")
	l.threads.append(t)

## Player replies "yes, it's available" to an ask: they follow up with an offer later.
static func answer_ask(l: Dictionary, t: Dictionary) -> void:
	var at := GameState.abs_minute()
	t.msgs.append({"from": "you", "text": "Yes, still available!", "at": at})
	t.state = "asked"
	var r := _rng_for(l, int(at / 7) + int(t.seed))
	t.reply_at = at + r.randi_range(20, 120)

static func accept(l: Dictionary, t: Dictionary) -> Dictionary:
	var at := GameState.abs_minute()
	var inst: Dictionary = GameState.get_item(str(l.uid))
	if inst.is_empty() or GameState.is_on_bench(str(l.uid)):
		return {}
	var amt := int(t.amount)
	t.msgs.append({"from": "you", "text": "Deal — it's yours!", "at": at})
	t.msgs.append({"from": "them", "text": ACCEPT_LINES[int(t.seed) % ACCEPT_LINES.size()], "at": at})
	t.state = "accepted"
	l.sold = true
	l.sold_price = amt
	l.sold_to = str(t.handle)
	l.sold_at = at
	for o in l.threads:
		if not is_same(o, t) and str(o.state) in ["open", "countered", "asked", "new_ask"]:
			o.state = "gone"
	var paid := int(inst.get("paid", 0))
	inst["sold_for"] = amt   # rw8: a Larkspur piece's holder remembers what they paid
	GameState.remove_item(str(l.uid), "swapline:" + str(t.handle))
	GameState.add_money(amt, "Swapline sale")
	ItemDB.record_price(str(l.id), amt, "online")
	return {"price": amt, "profit": amt - paid - int(l.get("fee", 0))}

static func decline(l: Dictionary, t: Dictionary) -> void:
	t.msgs.append({"from": "you", "text": "Sorry, I'll pass.", "at": GameState.abs_minute()})
	t.state = "declined"
	t.unread = false

static func counter(l: Dictionary, t: Dictionary, amount: int) -> void:
	var at := GameState.abs_minute()
	t.msgs.append({"from": "you", "text": "Could you do %s?" % Palette.money_str(amount), "at": at, "amount": amount})
	t.counter = amount
	t.state = "countered"
	var r := _rng_for(l, int(at / 3) + int(t.seed) * 11)
	t.reply_at = at + r.randi_range(15, 90)
	t.unread = false

static func _buyer_reply(l: Dictionary, it: Dictionary, t: Dictionary, at: int, r: RandomNumberGenerator) -> int:
	if str(t.state) == "asked":
		# they make an offer now
		var mv := float(maxi(1, ItemDB.street_value(it)))
		var serious := r.randf() < 0.6
		var amt := BL.round_offer(minf(float(l.price), mv * (r.randf_range(0.78, 0.95) if serious else r.randf_range(0.4, 0.62))))
		t.amount = maxi(1, amt)
		t.limit = mini(int(l.price), BL.round_offer(amt * r.randf_range(1.05, 1.25)))
		t.kind = "serious" if serious else "lowball"
		var lines: Array = SERIOUS_LINES if serious else LOW_LINES
		t.msgs.append({"from": "them", "text": lines[r.randi() % lines.size()] % Palette.money_str(t.amount), "at": at, "amount": t.amount})
		t.state = "open"
		t.unread = true
		return 1
	# countered
	var c := int(t.get("counter", 0))
	var lim := int(t.get("limit", 0))
	if c <= lim:
		t.amount = c
		t.msgs.append({"from": "them", "text": "Okay, %s works. Deal?" % Palette.money_str(c), "at": at, "amount": c})
		t.state = "open"
		t.agreed = true
	elif r.randf() < 0.55 and lim > int(t.amount):
		t.amount = lim
		t.msgs.append({"from": "them", "text": RAISE_LINES[r.randi() % RAISE_LINES.size()] % Palette.money_str(lim), "at": at, "amount": lim})
		t.state = "open"
	else:
		t.msgs.append({"from": "them", "text": "Too rich for me, sorry. Good luck!", "at": at})
		t.state = "gone"
	t.unread = true
	return 1

static func time_ago(at: int) -> String:
	var d := GameState.abs_minute() - at
	if d < 2:
		return "now"
	if d < 60:
		return "%dm" % d
	if d < 1440:
		return "%dh" % int(d / 60)
	return "%dd" % int(d / 1440)
