extends RefCounted
## P6 Second Chances thrift: the floor (rw5: new racks Tue/Fri, carry-over, picked over), sticker colours, Ike's deals and lines. Static helpers only.

const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")
const Clues := preload("res://scenes/venues/thrift/thrift_clues.gd")
const VR := preload("res://scenes/hub/venue_rhythm.gd")

const TAG_COLORS := {
	"yellow": Color("#f2c230"), "green": Color("#3e9e4f"), "blue": Color("#2f78c8"), "pink": Color("#e0508c"),
}
const TAG_ORDER := ["yellow", "green", "blue", "pink"]
const BAG_PRICE := 15
const BAG_SLOTS := 5

const STATIONS := ["shelves", "rack", "bin"]
const STATION_NAMES := {"floor": "Shop floor", "shelves": "Housewares", "rack": "Clothes rack", "bin": "Dig bin"}
const STATION_MIN := {"shelves": 10, "rack": 10, "bin": 15}

## What's on today: {kind: "color", color} | {kind: "bag"} | {kind: "none"}
static func deal_for_day(day: int) -> Dictionary:
	match day % 4:
		0:
			return {"kind": "bag"}
		1, 3:
			return {"kind": "color", "color": TAG_ORDER[(day / 2 + day) % 4]}
	return {"kind": "none"}

static func deal_text(deal: Dictionary) -> String:
	match str(deal.get("kind", "")):
		"color":
			return "%s TAGS HALF OFF" % str(deal.color).to_upper()
		"bag":
			return "FILL-A-BAG  $%d" % BAG_PRICE
	return "EVERY TAG, EVERY DAY"

## The floor on day d (rw5 venue rhythm): {shelves:[entry], rack:[entry], bin:[entry]};
## entry = {key, station, inst, price, color, sleeper, out_day, lure, hidden_tag, clues, flipped, jackpot?}
## New racks go out on Tuesdays and Fridays (VR.rack_day): the full rack, the best odds of the week. Other
## days it's what's left: other shoppers buy it down (the good pieces go first), you've taken what you
## bought (VR.taken, from earlier days; today's buys are filtered by floor_now), front-door donations
## trickle in (TRICKLE a day, now and then a better piece), and a floor you were on yesterday is picked over
## (VR.picked_over: the better pieces gone for good). The jackpot curve's sleepers (GameState.jackpot_at,
## VR.jackpot_days) are planted on the day they were found and stay on the floor until somebody buys them.
static func stock(day: int) -> Dictionary:
	var rd: int = VR.rack_day(day)
	var built := _rack(rd)
	var out: Dictionary = built.out
	var used: Array = built.used
	var tk: Dictionary = VR.taken() if VR.rack_day(GameState.day) == rd else {}
	# the sleepers found on this floor so far (each on its own day; a sleeper you left there stays one)
	var jdays: Array = VR.jackpot_days("thrift", rd, day)
	if GameState.jackpot_at("thrift", day) and not jdays.has(day):
		jdays.append(day)
	# day by day, so the floor of any day reads the same whichever later day you look from: that day's
	# donations, then the sleeper found that day
	for t in range(rd, day + 1):
		if t > rd:
			_trickle(t, out, used)
		if jdays.has(t):
			_plant_jackpot(t, out, used, tk)
	# what's gone by today: other shoppers, the pickers on a picked-over day, and what you bought before
	for st in STATIONS:
		var keep: Array = []
		for e in out[st]:
			if tk.has(e.key) and int(tk[e.key]) < day:
				continue
			if _gone(e, day):
				continue
			keep.append(e)
		out[st] = keep
	for st in out:
		for e in out[st]:
			# "lure": looks worth a second glance (keen_eye glints on these). Sleepers AND reproductions.
			e["lure"] = bool(e.sleeper) or not bool(e.inst.get("authentic", true))
			# some stickers are on the underside / inside the collar: you have to lift it to see the price
			var hr := _u(str(e.key), rd, 91)
			e["hidden_tag"] = hr < (0.3 if st == "rack" else 0.42)
			e["clues"] = Clues.read(e.inst)
			e["flipped"] = false
	return out

## The floor as you'd find it today, minus what you've already bought today.
static func floor_now() -> Dictionary:
	var stk := stock(GameState.day)
	var tk := VR.taken()
	for st in STATIONS:
		var keep: Array = []
		for e in stk[st]:
			if not (tk.has(e.key) and int(tk[e.key]) == GameState.day):
				keep.append(e)
		stk[st] = keep
	return stk

## You bought this piece off the floor (keeps it off the racks for the rest of the cycle).
static func take(e: Dictionary) -> void:
	VR.note_taken(str(e.key), GameState.day)

## How many pieces are on day d's floor (for the hub).
static func floor_count(d: int) -> int:
	var stk := stock(d)
	var n := 0
	for st in STATIONS:
		n += (stk[st] as Array).size()
	return n

## A stable 0..1 number for (key, salt, k): the floor's dice, the same whenever you look.
static func _u(key: String, salt: int, k: int) -> float:
	# (String.hash is too smooth for nearby keys: the RNG's seeding mixes it properly)
	_urng.seed = hash("%s|%d|%d" % [key, salt, k])
	return _urng.randf()

static var _urng := RandomNumberGenerator.new()

## How much the other shoppers want a piece (0..1): sleepers and real value go first.
static func _desire(e: Dictionary) -> float:
	if bool(e.get("sleeper", false)):
		return 1.0
	var mv := float(ItemDB.market_value(e.inst)) if bool(e.inst.get("authentic", true)) else float(e.price) * 2.5
	return clampf((mv / maxf(1.0, float(e.price)) - 1.0) / 3.0, 0.0, 1.0)

## Gone from the floor by day d: bought by another shopper on some day after it went out, or taken by
## the pickers on a picked-over day.
static func _gone(e: Dictionary, d: int) -> bool:
	# (a planted sleeper is only a sleeper from the day it was found: the shoppers' dice run from then)
	var out_day := int(e.get("jackpot_day", e.out_day))
	var des := _desire(e)
	var p := OTHER_SHOPPERS + OTHER_SHOPPERS_KEEN * des
	for t in range(out_day + 1, d + 1):
		if _u(str(e.key), t, 1) < p:
			return true
	var n: int = VR.picked_days(d, out_day + 1)
	if n > 0:
		var pk := PICKERS + PICKERS_KEEN * des
		if _u(str(e.key), out_day, 2) < 1.0 - pow(1.0 - pk, n):
			return true
	return false

## Other shoppers: the chance a piece goes on any day after it's out (plus more for a wanted piece).
## (rw5 round 2: 0.12 -> 0.08, so a spaced Thursday or Sunday trip still finds a floor worth the drive)
const OTHER_SHOPPERS := 0.08
const OTHER_SHOPPERS_KEEN := 0.33
## The pickers on a picked-over day: the chance a piece is gone (plus more for a wanted one).
const PICKERS := 0.22
const PICKERS_KEEN := 0.7
## Front-door donations a day between rack days (rw5 round 2: 2 -> 4), and the chance each one is a
## better piece (scarce, priced fairly by Linda: never a sleeper).
const TRICKLE := 4
const TRICKLE_GOOD := 0.15

## The racks as they went out on rack day rd: {out, used}.
static func _rack(rd: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = rd * 7331 + 12   # (every game sees these floors: with a changed catalogue, check a novice still makes the first three rents, tests/integration_weeks_test.gd)
	var out := {"shelves": [], "rack": [], "bin": []}
	var used: Array = []
	var plan := {"shelves": [9, {"size": ["s", "m"]}], "rack": [4, {"category": "clothing"}], "bin": [7, {"size": "s"}]}
	for st in ["shelves", "rack", "bin"]:
		var n: int = plan[st][0]
		var f: Dictionary = plan[st][1].duplicate()
		for i in n:
			f["exclude"] = used.duplicate()
			if st == "shelves":
				# the clothes live on the rack
				f["category"] = SHELF_CATS
			var inst := ItemDB.roll_item("thrift", rng, f)
			if inst.is_empty():
				continue
			used.append(inst.id)
			var price := ItemDB.suggested_price(inst, "thrift")
			price = clampi(price, 1, 60)
			if price > 12:
				price = int(round(price / 2.0) * 2)
			var col: String = TAG_ORDER[rng.randi() % 4]
			out[st].append({"key": "r%d_%s_%d" % [rd, st, i], "station": st, "inst": inst, "price": price, "color": col,
				"sleeper": Kit.is_sleeper(inst, price), "out_day": rd})
	# new racks: the bin's worth digging (one small piece with real value), and often the shelves too
	for pass_i in 2:
		var st2: String = "bin" if pass_i == 0 else "shelves"
		var chance := RACK_BIN_FIND if pass_i == 0 else RACK_SHELF_FIND
		if rng.randf() < chance and not out[st2].is_empty():
			var bf := {"size": "s" if st2 == "bin" else ["s", "m"], "min_rarity": 3, "exclude": used.duplicate()}
			if st2 == "shelves":
				bf["category"] = SHELF_CATS
			var inst := ItemDB.roll_item("thrift", rng, bf)
			if not inst.is_empty():
				used.append(inst.id)
				var e: Dictionary = out[st2][rng.randi() % out[st2].size()]
				e.inst = inst
				e.price = clampi(ItemDB.suggested_price(inst, "thrift"), 3, 30)
				e.sleeper = Kit.is_sleeper(inst, e.price)
	# reproductions: a convincing copy of something desirable, stickered like the real thing. Buying on a
	# hunch can lose money; the base, the weight and the wear give them away to a careful reader.
	var n_fakes := 1 if rng.randf() < 0.55 else 0
	if rd % 5 == 2:
		n_fakes += 1
	var hosts: Array = ["shelves", "bin", "shelves", "rack"]
	for k in n_fakes:
		var st: String = hosts[(rd + k) % hosts.size()]
		if out[st].is_empty():
			continue
		var f := {"min_value": 40, "exclude": used}
		if st == "rack":
			f["category"] = "clothing"
		elif st == "bin":
			f["size"] = "s"
		else:
			f["size"] = ["s", "m"]
		var fake := ItemDB.roll_item("thrift", rng, f)
		if fake.is_empty() or float(ItemDB.get_def(str(fake.id)).get("repro_chance", 0.0)) <= 0.0:
			continue
		used.append(fake.id)
		Clues.make_fake(fake)
		var victim_i: int = rng.randi() % (out[st] as Array).size()
		var e2: Dictionary = out[st][victim_i]
		if e2.sleeper:
			victim_i = (victim_i + 1) % out[st].size()
			e2 = out[st][victim_i]
		e2.inst = fake
		e2.price = clampi(ItemDB.suggested_price(fake, "thrift"), 3, 40)
		e2.sleeper = false
	return {"out": out, "used": used}

const SHELF_CATS := ["glass_ceramics", "trinkets", "toys", "books_paper", "kitchenware", "tools_signs", "clocks_tech", "art", "jewelry", "furniture"]
## New racks: the chance of a real find planted in the dig bin / on the shelves.
const RACK_BIN_FIND := 0.95
const RACK_SHELF_FIND := 1.0

## Front-door donations on an ordinary day t: TRICKLE pieces, mostly plain; now and then (TRICKLE_GOOD) a
## better one that Linda priced fairly: worth taking home, never a sleeper.
static func _trickle(t: int, out: Dictionary, used: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = t * 4241 + 29
	for i in TRICKLE:
		var st: String = ["shelves", "bin", "shelves", "rack", "bin"][(t + i) % 5]
		var good := rng.randf() < TRICKLE_GOOD
		var f := {"exclude": used.duplicate(), "max_rarity": 2, "quality_bias": -0.1}
		if good:
			f = {"exclude": used.duplicate(), "min_rarity": 3, "max_rarity": 3, "no_story": true}
		if st == "shelves":
			f["category"] = SHELF_CATS
			f["size"] = ["s", "m"]
		elif st == "bin":
			f["size"] = "s"
		else:
			f["category"] = "clothing"
		var inst := ItemDB.roll_item("thrift", rng, f)
		if inst.is_empty():
			continue
		used.append(inst.id)
		var price := clampi(ItemDB.suggested_price(inst, "thrift"), 1, 40)
		if price > 12:
			price = int(round(price / 2.0) * 2)
		if Kit.is_sleeper(inst, price):
			# Linda knows a good piece when it comes through the front door: priced to sell, not given away
			price = int(ceil(float(ItemDB.market_value(inst)) / 3.5 / 2.0)) * 2
		# (the shelf view places a piece by the key's last number: rack pieces use 0-8, donations 9-17;
		# it moves a piece along if two donations share a spot)
		out[st].append({"key": "t%d_%s_%d" % [t, st, 9 + (t * TRICKLE + i) % 9], "station": st, "inst": inst, "price": price,
			"color": TAG_ORDER[rng.randi() % 4], "sleeper": Kit.is_sleeper(inst, price), "out_day": t, "trickle": true})

## The jackpot curve (GameState.begin_trip): on a good day one real sleeper hides in what's on the floor,
## stickered like the junk around it. Its marks, weight and wear read true for anyone who looks. Planted
## on day jd (the trip that found it) among the ordinary pieces still out then; it stays a sleeper on
## later days until you or another shopper buys it.
static func _plant_jackpot(jd: int, out: Dictionary, used: Array, tk: Dictionary = {}) -> void:
	var jr := RandomNumberGenerator.new()
	jr.seed = jd * 9157 + 5
	var cands: Array = []
	var jst := ""
	# the dig bin most days, the shelves every third; whichever still has an ordinary piece to swap
	for st in (["bin", "shelves"] if jd % 3 != 1 else ["shelves", "bin"]):
		cands = []
		for e in out[st]:
			if int(e.out_day) > jd or not bool(e.inst.get("authentic", true)) or bool(e.sleeper):
				continue
			if (tk.has(e.key) and int(tk[e.key]) < jd) or _gone(e, jd):
				continue
			cands.append(e)
		if not cands.is_empty():
			jst = st
			break
	if cands.is_empty():
		return
	var jf := {"exclude": used, "size": "s" if jst == "bin" else ["s", "m"]}
	if jst == "shelves":
		jf["category"] = ["glass_ceramics", "trinkets", "toys", "books_paper", "kitchenware", "tools_signs", "clocks_tech", "art", "jewelry"]
	var jinst := ItemDB.roll_jackpot("thrift", jr, jf)
	if jinst.is_empty():
		return
	used.append(jinst.id)
	var je: Dictionary = cands[jr.randi() % cands.size()]
	je.inst = jinst
	je.price = ItemDB.jackpot_price(jinst, jr, 3, 40)
	je.sleeper = true
	je["jackpot"] = true
	je["jackpot_day"] = jd

static func effective_price(e: Dictionary, deal: Dictionary) -> int:
	if str(deal.get("kind", "")) == "color" and str(e.color) == str(deal.color):
		return maxi(1, int(ceil(float(e.price) * 0.5)))
	return int(e.price)

## Best checkout for a basket: {total, plain_total, bag:[entries in the bag], rest_total}
static func checkout_plan(basket: Array, deal: Dictionary) -> Dictionary:
	var plain := 0
	for e in basket:
		plain += effective_price(e, deal)
	var res := {"total": plain, "plain_total": plain, "bag": [], "rest_total": plain, "bag_saves": 0}
	if str(deal.get("kind", "")) != "bag":
		return res
	var smalls: Array = []
	for e in basket:
		if str(ItemDB.get_def(str(e.inst.id)).get("size", "m")) == "s":
			smalls.append(e)
	smalls.sort_custom(func(a, b): return int(a.price) > int(b.price))
	var bag: Array = smalls.slice(0, BAG_SLOTS)
	var bag_sum := 0
	for e in bag:
		bag_sum += int(e.price)
	if bag.size() >= 2 and bag_sum > BAG_PRICE:
		res.bag = bag
		res.rest_total = plain - bag_sum
		res.total = res.rest_total + BAG_PRICE
		res.bag_saves = bag_sum - BAG_PRICE
	return res

# ------------------------------------------------------------------------------------------ Ike
const GREET := [
	["Back again. Coffee's burnt, bins are full. Help yourself.", "neutral"],
	["Mornin'. Mind the dolly by the door, I keep telling Linda to move it.", "smile"],
	["Oh, it's you. Good. Somebody who actually looks at things.", "smile"],
	["Don't let the smell scare you. That's just the paperbacks.", "laugh"],
	["You again. Fine. Wipe your feet.", "annoyed"],
]
const DEAL_LINES := {
	"color": "Today's %s tags. Half off, no arguing. The till does the math, not me.",
	"bag": "It's bag day. Anything small you can fit in one of these, fifteen bucks. Don't stretch the bag.",
	"none": "No specials today. Stickers are the price. I don't haggle, I've got a bad back.",
}
const TIPS := [
	"Dig bin gets the stuff nobody sorted. That's where I'd look, if I had your eyes.",
	"People hang the good coats behind the ugly ones. Flick all the way down the rack.",
	"If it's heavy for its size, it's usually real. Brass, crystal, old cast iron.",
	"Turn things over. Makers' marks live on the bottom. Like me, most days.",
	"Donations get sorted Monday and Thursday nights. New racks hit the floor Tuesday and Friday mornings.",
	"Never buy a clock because it ticks. Buy it because the case is good. Ticks can be fixed.",
	"Glass that glows funny under a black light? Grab it. Don't ask me why people like that.",
	"Old marks are soft. Sunk in the glaze, a bit rubbed. A stamp that looks printed yesterday probably was.",
	"Fakers copy the famous bit. Nobody fakes the boring stuff: the weight, the wear, the spelling.",
	"Gold sticker says GENUINE ANTIQUE? Nothing genuine ever needed a sticker to say so.",
	"Wear goes where hands go. If it's scuffed evenly all over, somebody tumbled it in a cement mixer.",
	"Lift things up. Half my volunteers stick the price on the bottom. Drives me nuts.",
]
const CHECKOUT_LINES := [
	["That's the lot? Bag or no bag. Kidding, it's always a bag.", "smile"],
	["Huh. Didn't even notice that one come in.", "thinking"],
	["Rosalind used to buy things like this. Then she'd sell 'em back to me at Christmas.", "smile"],
	["Cash is fine. Card's fine. Rings up the same.", "neutral"],
]
const SLEEPER_LINES := [
	"...Huh. Somebody priced that in a hurry.",
	"Don't tell me what it's worth. I don't want to know.",
	"I'd have kept that one for myself. Too late now.",
]
## Ike on the floor's rhythm (rw5): [line, expr] for a rhythm kind (VR.status), or [] to say nothing.
static func rhythm_line(kind: String, day: int, rng: RandomNumberGenerator) -> Array:
	var nr: int = VR.next_rack_day(day)
	var when := "tomorrow" if nr == day + 1 else Palette.weekday(nr)
	match kind:
		"rack":
			if day <= 1:
				return []
			return [["New racks this morning. Donations came in the back, Linda priced 'em, they're out. Go on before the regulars wake up.", "smile"],
				["Rack day. Everything on the floor is fresh in. Best you'll see it all week.", "smile"]][rng.randi() % 2]
		"picked":
			return [["Floor's picked over, friend. Same pickers as yesterday, and they had first go. Give it a couple of days, or come %s when the new racks go out." % when, "annoyed"],
				["Back already? You and the early birds had the good stuff yesterday. What's left is picked over. New racks %s." % when, "thinking"]][rng.randi() % 2]
		"settled":
			if rng.randf() < 0.5:
				return ["Racks went out %s, and the front door's been busy since. Linda's put the donations out as they came. New racks %s." % [Palette.weekday(VR.rack_day(day)), when], "neutral"]
	return []

const CLOSING := "Lights are going off in five. Bring it up or put it back, friend."

## A real tip derived from today's stock (points at a sleeper about half the time).
static func stock_tip(stk: Dictionary, rng: RandomNumberGenerator) -> String:
	var sleepers: Array = []
	for st in STATIONS:
		for e in stk[st]:
			if e.get("lure", e.sleeper):
				sleepers.append(e)
	if sleepers.is_empty() or rng.randf() < 0.3:
		return str(TIPS[rng.randi() % TIPS.size()])
	var e: Dictionary = sleepers[rng.randi() % sleepers.size()]
	var cat := ItemDB.category_label(str(ItemDB.get_def(str(e.inst.id)).get("category", ""))).to_lower()
	match str(e.station):
		"bin":
			return "Lady dropped off a whole box of %s this morning. Linda dumped it straight in the dig bin. Didn't even look." % cat
		"rack":
			return "Somebody's late uncle's closet came in yesterday. It's all on the rack. Smelled like pipe tobacco."
	return "Got some %s in from a house clear-out. Priced it fast, put it on the shelves. You didn't hear it from me." % cat
