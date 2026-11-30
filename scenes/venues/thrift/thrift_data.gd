extends RefCounted
## P6 Second Chances thrift: daily stock, sticker colours, Ike's deals and lines. Static helpers only.

const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")
const Clues := preload("res://scenes/venues/thrift/thrift_clues.gd")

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

## Today's stock: {shelves:[entry], rack:[entry], bin:[entry]}; entry = {key, station, inst, price, color, sleeper}
static func stock(day: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 7331 + 11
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
				f["category"] = ["glass_ceramics", "trinkets", "toys", "books_paper", "kitchenware", "tools_signs", "clocks_tech", "art", "jewelry", "furniture"]
			var inst := ItemDB.roll_item("thrift", rng, f)
			if inst.is_empty():
				continue
			used.append(inst.id)
			var price := ItemDB.suggested_price(inst, "thrift")
			price = clampi(price, 1, 60)
			if price > 12:
				price = int(round(price / 2.0) * 2)
			var col: String = TAG_ORDER[rng.randi() % 4]
			out[st].append({"key": "%s_%d" % [st, i], "station": st, "inst": inst, "price": price, "color": col,
				"sleeper": Kit.is_sleeper(inst, price)})
	# guarantee the bin is worth digging most days: one small piece with real value
	if rng.randf() < 0.55 and not out.bin.is_empty():
		var inst := ItemDB.roll_item("thrift", rng, {"size": "s", "min_rarity": 3, "exclude": used})
		if not inst.is_empty():
			var e: Dictionary = out.bin[rng.randi() % out.bin.size()]
			e.inst = inst
			e.price = clampi(ItemDB.suggested_price(inst, "thrift"), 3, 30)
			e.sleeper = Kit.is_sleeper(inst, e.price)
	# reproductions: a convincing copy of something desirable, stickered like the real thing. Buying on a
	# hunch can lose money; the base, the weight and the wear give them away to a careful reader.
	var n_fakes := 1 if rng.randf() < 0.55 else 0
	if day % 5 == 2:
		n_fakes += 1
	var hosts: Array = ["shelves", "bin", "shelves", "rack"]
	for k in n_fakes:
		var st: String = hosts[(day + k) % hosts.size()]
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
	# the jackpot curve (GameState.begin_trip): every 2-3 trips one real sleeper hides in today's stock,
	# stickered like the junk around it. Its marks, weight and wear read true for anyone who looks.
	if GameState.jackpot_at("thrift", day):
		var jr := RandomNumberGenerator.new()
		jr.seed = day * 9157 + 5
		var jst: String = "bin" if day % 3 != 1 else "shelves"
		if (out[jst] as Array).is_empty():
			jst = "shelves"
		var cands: Array = []
		for e in out[jst]:
			if bool(e.inst.get("authentic", true)) and not bool(e.sleeper):
				cands.append(e)
		if not cands.is_empty():
			var jf := {"exclude": used, "size": "s" if jst == "bin" else ["s", "m"]}
			if jst == "shelves":
				jf["category"] = ["glass_ceramics", "trinkets", "toys", "books_paper", "kitchenware", "tools_signs", "clocks_tech", "art", "jewelry"]
			var jinst := ItemDB.roll_jackpot("thrift", jr, jf)
			if not jinst.is_empty():
				var je: Dictionary = cands[jr.randi() % cands.size()]
				je.inst = jinst
				je.price = ItemDB.jackpot_price(jinst, jr, 3, 40)
				je.sleeper = true
				je["jackpot"] = true
	for st in out:
		for e in out[st]:
			# "lure": looks worth a second glance (keen_eye glints on these). Sleepers AND reproductions.
			e["lure"] = bool(e.sleeper) or not bool(e.inst.get("authentic", true))
			# some stickers are on the underside / inside the collar: you have to lift it to see the price
			e["hidden_tag"] = rng.randf() < (0.3 if st == "rack" else 0.42)
			e["clues"] = Clues.read(e.inst)
			e["flipped"] = false
	return out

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
	"Donations come in the back door Tuesdays and Fridays. Stuff hits the floor next morning.",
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
