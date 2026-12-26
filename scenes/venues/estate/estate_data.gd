extends RefCounted
## Estate sale data (P5): the families whose homes Marisol opens up, their stories (attached to items as
## provenance), the rooms and where things sit in them, and Marisol's haggling lines.

const LK := preload("res://autoload/larkspur.gd")

## Families. cats bias what's in the house; stories are provenance lines ({thing} = the item's kind).
const FAMILIES := [
	{"id": "hadley", "house": "the Hadley house on Orchard Lane", "first": "Eleanor", "pron": "her", "short": "the Hadley house",
		"details": ["She never once raised her voice at a student. She'd just close the lid on the keys, and they'd know.", "Every recital, she baked a lemon cake. The recipe's in a tin in the kitchen and the nephew is keeping that.", "Her husband Gerald built the bookshelves. She outlived him by thirty years and never moved a single book."], "who": "Eleanor Hadley", "years": "1931–2024",
		"life": "taught piano in that front room for fifty-two years. Half this town learned scales on her bench.",
		"heir": "Her nephew flew in from Portland. He cried over the metronome and then asked me to sell everything.",
		"cats": ["books_paper", "art", "glass_ceramics", "clocks_tech"],
		"stories": ["Eleanor kept this {thing} by the piano so her students had something to stare at besides her.",
			"A thank-you from a student who went on to play in Chicago. The card was still tucked underneath.",
			"Eleanor's mother brought this {thing} up from Savannah in 1938.",
			"It sat on the parlour sill for decades. You can see where the sun moved across it.",
			"Labelled in Eleanor's hand: 'Do not let Gerald sell this.' Gerald was her late husband.",
			"Eleanor wrapped this {thing} in a recital programme from 1967. The programme is still with it.",
			"Eleanor's students chipped in and gave her this {thing} for her seventieth. She pretended to hate the fuss.",
			"This {thing} sat on top of the piano until the piano tuner made her move it. She moved it six inches."]},
	{"id": "okafor", "house": "the Okafor place out on Mill Road", "first": "Samuel", "pron": "his", "short": "the Okafor place",
		"details": ["He had a workbench in the back bedroom. Grace made him put a sheet over it when the pastor came to dinner.", "The whole street brought him their clocks. He never charged, but he did accept pie.", "His daughters say he could hear a bad mainspring from across the room."], "who": "Samuel Okafor", "years": "1939–2025",
		"life": "drove freight on the river line for forty years and fixed every clock on the block for free.",
		"heir": "His daughters split the photos and asked me to find good homes for the rest.",
		"cats": ["clocks_tech", "tools_signs", "trinkets", "furniture"],
		"stories": ["Samuel fixed this {thing} at the kitchen table, his daughters say, more than once.",
			"Came home with him from the rail yard the year they closed the old depot.",
			"His wife Grace bought this {thing} at a church sale in 1971 for fifty cents. She haggled.",
			"Tagged in Samuel's workshop with a paper label: 'runs, mostly'.",
			"Every grandkid remembers this {thing}. Nobody could agree who should take it.",
			"Samuel's daughters found this {thing} in his workshop drawer, wrapped in a rail-yard rag.",
			"Grace kept this {thing} on the kitchen windowsill. Samuel fixed it twice and called it 'stubborn'.",
			"Samuel won this {thing} in a card game on the river line in 1962. Or so he always said."]},
	{"id": "bellweather", "house": "the Bellweather cottage by the falls", "first": "Ruth", "pron": "her", "short": "the Bellweather cottage",
		"details": ["Her sewing room is upstairs and you can still smell the pressing starch.", "She made every bride in town stand on the same little stool for the hem. The stool is not for sale. I asked.", "She kept a ledger of every dress she ever made. Eight hundred and twelve of them."], "who": "Ruth Bellweather", "years": "1928–2024",
		"life": "was the town seamstress. Wedding dresses, prom dresses, the high-school play's entire cast, every year.",
		"heir": "Her grandson is a pilot in Germany. He said, and I quote, 'Marisol, you know what to do.'",
		"cats": ["clothing", "jewelry", "trinkets", "glass_ceramics"],
		"stories": ["Ruth wore this {thing} to every wedding she ever sewed a dress for.",
			"Found in her sewing room, wrapped in tissue with a note: 'for best'.",
			"A gift from her sister in 1955. They didn't speak for ten years after, but she kept it.",
			"The family says this {thing} was the first thing she bought with her own money.",
			"Rosalind K. bought a button tin from Ruth in '98. Ruth wrote it down. She wrote everything down.",
			"Ruth kept this {thing} on her sewing-room shelf, right where she could see it from the machine.",
			"A bride from 1961 gave Ruth this {thing} as a thank-you. Her name is pencilled underneath.",
			"Ruth's grandson remembers this {thing} from every Christmas at the cottage."]},
	{"id": "lindqvist", "house": "the Lindqvist farmhouse on County 9", "first": "Arne and Birgit", "pron": "their", "short": "the Lindqvist farmhouse",
		"details": ["Birgit fed threshing crews of twenty at that table. Arne said grace in Swedish and nobody understood a word.", "They kept the good dishes in the attic and used the chipped ones every day. Sixty-three years of that.", "Their son still drives past every morning on the way to the fields. He waves at the porch."], "who": "Arne and Birgit Lindqvist", "years": "married 63 years",
		"life": "farmed the river bottom and fed half the county at harvest. Birgit's kitchen never closed.",
		"heir": "Their son's keeping the land. The house, he says, is 'too many memories to dust'.",
		"cats": ["kitchenware", "furniture", "tools_signs", "glass_ceramics"],
		"stories": ["Birgit's. She used this {thing} every Sunday for sixty years and it shows, lovingly.",
			"Arne made the shelf it sat on, and the shelf is staying with the family. This isn't.",
			"Brought over from Sweden in a steamer trunk by Arne's grandmother.",
			"There's a pencil mark inside with a date: 1952. The year their first boy was born.",
			"The family laughed when I tagged it. 'That old thing? Mom loved that old thing.'",
			"Birgit's {thing}. She kept it on the attic shelf with the Christmas things and brought it down every December.",
			"Arne bought this {thing} at a farm auction in 1958 because Birgit admired it. He paid two dollars.",
			"The Lindqvist grandkids all had a turn at this {thing}. There are tooth marks to prove it."]},
	{"id": "marchetti", "house": "the Marchetti house on Bridge Street", "first": "Paolo", "pron": "his", "short": "the Marchetti house",
		"details": ["He wrapped every sale in brown paper and string. Even a single marble. Even for me, when I was eight.", "After the shop closed he still put a toy in his front window every Christmas, just so the kids would stop.", "His niece says he kept the shop keys on his belt until the day he died. They're going in the bakery."], "who": "Paolo Marchetti", "years": "1934–2025",
		"life": "ran Marchetti's Toys & Notions on Main for thirty years. Every kid in Larkspur pressed their nose to his window.",
		"heir": "His niece runs a bakery in the city. She took the shop sign and left me the rest.",
		"cats": ["toys", "trinkets", "books_paper", "art"],
		"stories": ["Unsold stock from the shop's last Christmas, still in the window display box.",
			"Paolo kept this {thing} behind the counter and wouldn't sell it to anyone. Not for any price.",
			"A customer traded it for a train set in 1968. Paolo thought he got the better deal.",
			"Found in the back room with a price tag in lira. Nobody knows.",
			"His niece remembers playing with this {thing} on rainy Saturdays in the shop.",
			"Paolo brought this {thing} home from the shop the night it closed. He said it was the last thing he dusted.",
			"This {thing} sat in the shop window for a whole winter. Paolo said it 'drew a crowd'.",
			"Paolo's niece found this {thing} under his bed in a hatbox, with the shop's first price list."]},
]

## Rooms. bg + optional flip/tint; spots: where items sit (x centre, y = surface the item stands on,
## max item size, perspective scale, kind of surface). "table" spots sit on the procedural sale table.
const ROOMS := {
	# the living room: things sit where the family left them (armchair, mantel, side table, cabinet, the
	# floor by the cartons) plus a small sale table in the middle where Marisol's put the overflow
	"parlour": {"name": "Living room", "bg": "estate_house", "flip": false, "tint": Color(1, 1, 1),
		"table": Rect2(440, 588, 400, 132), "cloth": Color("#efe6d2"),
		# the little paper slips painted into the background (books, sale-table odds and ends)
		"slips": [
			{"x": 388, "y": 266, "p": "$1", "rot": 0.08, "msg": "Paperbacks, a dollar each. Marisol's 'dollar shelf'."},
			{"x": 772, "y": 265, "p": "$1", "rot": -0.06, "msg": "Book-club hardbacks, a dollar each. Nothing rare: you checked."},
			{"x": 208, "y": 516, "p": "$40", "rot": 0.3, "msg": "The armchair itself: $40, but it won't fit in the truck today."},
			{"x": 517, "y": 463, "p": "$5", "rot": 0.12, "msg": "The little table lamp: $5. The shade's cracked."},
			{"x": 868, "y": 520, "p": "50¢", "rot": 0.1, "msg": "A saucer with no cup: fifty cents."},
			{"x": 938, "y": 520, "p": "$2", "rot": -0.1, "msg": "A box of mismatched spoons: $2."},
			{"x": 994, "y": 519, "p": "$3", "rot": 0.08, "msg": "Holiday napkins, still in the wrapper: $3."},
		],
		"spots": [
			{"x": 268, "y": 506, "max": "m", "s": 1.05, "on": "armchair"},
			{"x": 612, "y": 336, "max": "s", "s": 0.95, "on": "mantel"},
			{"x": 520, "y": 600, "max": "m", "s": 1.1, "on": "table"},
			{"x": 760, "y": 600, "max": "m", "s": 1.1, "on": "table"},
			{"x": 905, "y": 500, "max": "m", "s": 0.95, "on": "side table"},
			{"x": 975, "y": 358, "max": "s", "s": 0.85, "on": "cabinet"},
			{"x": 1168, "y": 600, "max": "l", "s": 0.8, "on": "floor"},
		]},
	"attic": {"name": "Attic", "bg": "estate_attic", "flip": false, "tint": Color(1, 1, 1),
		"table": Rect2(470, 604, 340, 116), "cloth": Color("#d9cdb4"),
		"spots": [
			{"x": 300, "y": 532, "max": "m", "s": 1.05, "on": "trunk"},
			{"x": 540, "y": 362, "max": "s", "s": 0.9, "on": "suitcases"},
			{"x": 545, "y": 616, "max": "m", "s": 1.1, "on": "table"},
			{"x": 735, "y": 616, "max": "m", "s": 1.1, "on": "table"},
			{"x": 912, "y": 410, "max": "s", "s": 0.95, "on": "dresser"},
			{"x": 98, "y": 470, "max": "s", "s": 0.9, "on": "crates"},
			{"x": 1080, "y": 600, "max": "l", "s": 0.85, "on": "floor"},
		]},
}
const ROOM_ORDER := ["parlour", "attic"]

static func family_for_day(day: int) -> Dictionary:
	return FAMILIES[(day * 7 + 3) % FAMILIES.size()]

static func thing_word(inst: Dictionary) -> String:
	var def := ItemDB.get_def(str(inst.get("id", "")))
	var sub := str(def.get("subcategory", "")).replace("_", " ")
	if sub == "":
		sub = "piece"
	return sub

## Stock the house. Returns {rooms: {room_id: [ {inst, spot, attached, price} ]}, all:[...] }.
static func stock(day: int, fam: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + day * 1931
	var rooms := {}
	var all: Array = []
	var stories: Array = fam.stories.duplicate()
	var srng := RandomNumberGenerator.new()
	srng.seed = day * 31 + 7
	for i in range(stories.size() - 1, 0, -1):
		var j := srng.randi() % (i + 1)
		var tmp = stories[i]
		stories[i] = stories[j]
		stories[j] = tmp
	var used_ids: Array = []
	var k := 0
	for rid in ROOM_ORDER:
		var r: Dictionary = ROOMS[rid]
		var list: Array = []
		for sp in r.spots:
			if rng.randf() < 0.1 and list.size() >= 4:
				continue
			var filters := {"size": _sizes_up_to(str(sp.max)), "exclude": used_ids.duplicate()}
			var roll := rng.randf()
			if roll < 0.3:
				filters["set_only"] = true
			elif roll < 0.8:
				filters["category"] = fam.cats
			var inst: Dictionary = ItemDB.roll_item("estate", rng, filters)
			if inst.is_empty():
				inst = ItemDB.roll_item("estate", rng, {"size": _sizes_up_to(str(sp.max))})
			if inst.is_empty():
				continue
			used_ids.append(str(inst.id))
			# every piece carries a line of family provenance (shown on its card without asking)
			var st: String = stories[k % stories.size()]
			var story := st.replace("{thing}", thing_word(inst))
			# rw7: a later Larkspur copy keeps its tell, with the family's line after it
			inst["provenance"] = LK.with_tell(inst, story + " (from %s)" % str(fam.short))
			k += 1
			var attached := rng.randf() < 0.22 or story.find("wouldn't sell") >= 0 or story.find("not for sale") >= 0
			# Integration economy pass: ItemDB's estate markup (0.6 of market) made estates a sure thing next to
			# the other venues. Marisol tags near 0.85 of market; her floor, the bundle discount and haggling
			# still bring a good basket to ~0.6 of market, so estates pay well but aren't free money.
			var price := tag_price(ItemDB.suggested_price(inst, "estate"))
			if attached:
				# the family priced the pieces they love: the tag already leans high
				price = int(round(price * 1.25 / 5.0)) * 5
			inst["ask_price"] = price
			var e := {"eid": all.size(), "inst": inst, "spot": sp, "attached": attached, "price": price, "room": rid, "state": "free",
				"story": story, "detail": str(fam.details[k % fam.details.size()]), "who": str(fam.first)}
			list.append(e)
			all.append(e)
		rooms[rid] = list
	# the jackpot curve (GameState.begin_trip): the family priced one real treasure as a knick-knack
	if GameState.jackpot_at("estate", day):
		var jr := RandomNumberGenerator.new()
		jr.seed = day * 5303 + 9
		# (not a piece you had held on Marisol's preview day: that one isn't at the sale)
		var held: Array = load("res://autoload/favours.gd")._took(day)
		var cands: Array = []
		for e in all:
			if not bool(e.attached) and not held.has(int(e.eid)):
				cands.append(e)
		if not cands.is_empty():
			var je: Dictionary = cands[jr.randi() % cands.size()]
			var ji := ItemDB.roll_jackpot("estate", jr, {"size": _sizes_up_to(str(je.spot.max)), "exclude": used_ids.duplicate()})
			if not ji.is_empty():
				ji["provenance"] = "The family thought it was a reproduction and priced it with the knick-knacks. (from %s)" % str(fam.short)
				je.inst = ji
				je.price = ItemDB.jackpot_price(ji, jr, 5, 60)
				ji["ask_price"] = je.price
				je["jackpot"] = true
	return {"rooms": rooms, "all": all}

## Marisol's tag from ItemDB's estate suggestion (see stock()).
const TAG_MARKUP := 1.3
static func tag_price(suggested: int) -> int:
	var v := float(suggested) * TAG_MARKUP
	if v < 20.0:
		return maxi(1, int(round(v)))
	return int(round(v / 5.0)) * 5

static func _sizes_up_to(m: String) -> Array:
	match m:
		"s":
			return ["s"]
		"m":
			return ["s", "m"]
		_:
			return ["m", "l"]

## Marisol's floor for one item: what she'd take at the very lowest.
static func item_floor(e: Dictionary) -> int:
	var k := 0.97 if bool(e.attached) else 0.8
	if GameState.has_perk("silver_tongue"):
		k -= 0.06
	if int(GameState.relationships.get("marisol", 0)) >= 5:
		k -= 0.03
	return int(round(float(e.price) * k))

## Bundle discount by number of (non-family) pieces: big enough to see and to plan a basket around.
## Integration economy pass 3: the ladder runs to 8+ pieces so clearing a room is the deal (Marisol
## wants the house empty by Sunday), not two careful picks.
const BUNDLE_STEPS := [[2, 0.06], [4, 0.14], [6, 0.22], [8, 0.30]]

static func bundle_off(n: int) -> float:
	var off := 0.0
	for st in BUNDLE_STEPS:
		if n >= int(st[0]):
			off = float(st[1])
	return off

static func bundle_factor(n: int) -> float:
	return 1.0 - bundle_off(n)

## What the basket costs before haggling: family pieces at their tag, the rest with the bundle discount.
static func basket_ask(list: Array) -> int:
	var fam_t := 0
	var rest_t := 0
	var n := 0
	for e in list:
		if bool(e.attached):
			fam_t += int(e.price)
		else:
			rest_t += int(e.price)
			n += 1
	return fam_t + int(round(rest_t * bundle_factor(n)))

static func basket_floor(list: Array) -> int:
	var fam_f := 0
	var rest_f := 0
	var n := 0
	for e in list:
		if bool(e.attached):
			fam_f += item_floor(e)
		else:
			rest_f += item_floor(e)
			n += 1
	return fam_f + int(round(rest_f * bundle_factor(n)))

# ------------------------------------------------------------------------------------------ haggle lines
const LINES := {
	"open": ["Find some treasures? Let's see what you've got.", "Oh, good eye. Let me add this up.",
		"Everything in this house has a story. I'll give you a few for free."],
	"counter": ["Mm. Meet me at %s?", "I could do %s. The family would be happy with that.", "How about %s, hon?",
		"I can't quite go there. %s?"],
	"close": ["Ooh, you're close. %s and we shake on it.", "You're squeezing me. %s, final-ish."],
	"insult": ["Oh, sweetheart, no. Those were somebody's things.", "That's... not a number I can say to the family with a straight face.",
		"I'm going to pretend you didn't say that."],
	"attached": ["Not the {piece}, hon. {story} I promised the family I wouldn't let it go cheap.",
		"The {piece} is the one the family keeps asking me about. {story} That one stays at its tag.",
		"Careful with the {piece}. {story} I can bend on the rest, not on that."],
	"leave": ["Tell you what. Leave the {piece} for the family to think on, and I'll do the other {n} for {amt}.",
		"Here's a thought: the {piece} stays with me, and the rest is yours for {amt}. Everybody's happy."],
	"bundle": ["You're taking a few, so I'll knock a little off.", "Bundle price, since you're giving these a home."],
	"accept": ["Deal. Let me wrap these in newspaper.", "Done! They're going somewhere good, I can tell.",
		"Sold. I think the family would have liked you."],
	"accept_full": ["You're a sweetheart. The family thanks you.", "Paying the tags? Bless you. Take a lemon bar."],
	"final": ["Okay, I'm done dancing. %s, take it or leave it.", "Last word, hon: %s."],
	"walk": ["No hard feelings. The door's always open.", "Maybe next time."],
}

static func line(rng: RandomNumberGenerator, kind: String, amt := -1) -> String:
	var arr: Array = LINES.get(kind, [""])
	var s: String = arr[rng.randi() % arr.size()]
	if amt >= 0 and s.find("%s") >= 0:
		s = s % Palette.money_str(amt)
	return s
